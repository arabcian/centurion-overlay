# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{12..14} )
# drstool_core/game_scan.py imports sqlite3 at module level (Lutris pga.db).
PYTHON_REQ_USE="sqlite"

inherit cmake desktop flag-o-matic git-r3 python-single-r1 systemd toolchain-funcs xdg

DESCRIPTION="GUI for DXVK-NVAPI/NVIDIA settings, with a frame pacing layer and game tuner"
HOMEPAGE="https://github.com/arabcian/DRSTool"
EGIT_REPO_URI="https://github.com/arabcian/DRSTool.git"
EGIT_BRANCH="experimental"

LICENSE="MIT"
SLOT="0"

# flip-meter  : build and install the vk_flip_meter Vulkan implicit layer (C++)
# lto         : build the layer with -flto (C++ side only)
# pgo         : two-pass profile-guided optimisation (C++ side only;
#               see pkg_postinst message for the workflow)
# lutris-tune : build and install the lutris-game-tune wrapper (C) + Bash
#               tuning script + default /etc/lutris-game-tune.conf
# polkit      : install the lutris-game-tune wrapper WITHOUT the setuid bit:
#               PRE/POST run through pkexec (polkit action, no password for the
#               active local session), RUN gets only CAP_SYS_NICE as a file
#               capability. Without this flag the wrapper is setuid root.
IUSE="+flip-meter lto pgo +lutris-tune polkit test"
REQUIRED_USE="${PYTHON_REQUIRED_USE}
	lto? ( flip-meter )
	pgo? ( flip-meter )
	polkit? ( lutris-tune )"
RESTRICT="!test? ( test )"

# dev-python/setproctitle: prevents the KDE Plasma Wayland panel/taskbar icon
# from falling back to a generic icon — patches argv[0] to 'drstool' so the
# python-exec2c wrapper stops showing the process as python3.14.
# Not mandatory (the code silently skips ImportError), but desirable.
RDEPEND="${PYTHON_DEPS}
	$(python_gen_cond_dep '
		dev-python/pyside:6[gui,widgets,${PYTHON_USEDEP}]
		dev-python/setproctitle[${PYTHON_USEDEP}]
		dev-python/pyyaml[${PYTHON_USEDEP}]
		dev-python/ruamel-yaml[${PYTHON_USEDEP}]
	')
	flip-meter? ( media-libs/vulkan-loader )
	lutris-tune? (
		app-shells/bash
		sys-apps/util-linux
		polkit? ( sys-auth/polkit )
	)"
# setcap runs in pkg_postinst (file capabilities cannot be set inside the image)
IDEPEND="lutris-tune? ( polkit? ( sys-libs/libcap ) )"
DEPEND="flip-meter? (
	dev-util/vulkan-headers
	media-libs/vulkan-loader
)"
BDEPEND="
	${PYTHON_DEPS}
	test? ( $(python_gen_cond_dep '
		dev-python/pyyaml[${PYTHON_USEDEP}]
		dev-python/ruamel-yaml[${PYTHON_USEDEP}]
	') )
"

# cmake_src_* helpers operate on this subdir for the flip-meter layer.
CMAKE_USE_DIR="${S}/vk-flip-meter-main"

# GCC .gcda profile collection directory.
# Must be 1777 (sticky) so games running as a normal user can write here. This
# means that any local user can influence what USE=pgo builds the layer with.
FLM_PGO_DIR="/var/lib/pgo/flm"

# lutris-game-tune installation paths. /usr/local is what the wrapper, the polkit
# action, the services, the GUI and existing Lutris configurations all hard-code.
LGT_LIB_DIR="/usr/local/lib/lutris-game-tune"
LGT_SCRIPT_DEST="${LGT_LIB_DIR}/lutris-game-tune.sh"
LGT_WRAPPER_DEST="/usr/local/bin/lutris-game-tune-wrapper"
LGT_CONF_DEST="/etc/lutris-game-tune.conf"
LGT_POLICY="org.drstool.lutris-game-tune.policy"

pkg_setup() {
	python-single-r1_pkg_setup

	if [[ ${MERGE_TYPE} != binary ]] && use pgo && ! tc-is-gcc; then
		die "USE=pgo is currently only supported with GCC (Clang requires llvm-profdata merge)"
	fi
}

src_prepare() {
	if use flip-meter; then
		# v2.6/FIX-61: the static manifest is gone; CMake now expands
		# manifest/VkLayer_cpu_flip_meter.json.in via configure_file().
		# The library path (FLM_LIB_PATH) is passed as a cmake argument
		# in src_configure — no sed patching required.
		cmake_src_prepare
	else
		default
	fi
}

# PGO phase selector: if profile data exists → USE phase, otherwise GENERATE.
flm_pgo_phase() {
	if [[ -n $(find "${EPREFIX}${FLM_PGO_DIR}" -name '*.gcda' -print -quit 2>/dev/null) ]]; then
		echo "use"
	else
		echo "generate"
	fi
}

src_configure() {
	use flip-meter || return

	if use lto; then
		# Clear Portage's own LTO flags; apply our coherent set.
		filter-lto
		if tc-is-clang; then
			append-flags -flto=thin
			append-ldflags -flto=thin -fuse-ld=lld
		else
			# fat-lto-objects: fallback when ar/ranlib can't handle IR.
			append-flags -flto=auto -ffat-lto-objects
			append-ldflags -flto=auto
		fi
	fi

	if use pgo; then
		local phase
		phase=$(flm_pgo_phase)
		if [[ ${phase} == use ]]; then
			einfo "PGO: profile data found under ${FLM_PGO_DIR} → -fprofile-use"
			# [IMPORTANT] The source compiled in -fprofile-use must be IDENTICAL
			# to the source that was compiled in -fprofile-generate.
			# git-r3 (9999) always pulls HEAD; if a new commit was pushed between
			# the two emerge invocations, the control-flow changes and GCC 12+
			# will hard-error on "coverage-mismatch" by default.
			# -fprofile-correction does NOT fix this (it only handles atomic-
			# counter noise, not real source differences).
			# The safe solution: do not push to the repo between the two emerges
			# (pin with EGIT_OVERRIDE_COMMIT_ARABCIAN_DRSTOOL via an env file in
			# /etc/portage/env/ if you need to lock a specific commit).
			# Safety net: allow building that function without profile data
			# (with a warning) rather than failing the entire build.
			append-flags \
				"-fprofile-use=${EPREFIX}${FLM_PGO_DIR}" \
				-fprofile-correction \
				-Wno-error=coverage-mismatch \
				-Wno-missing-profile
		else
			einfo "PGO: no profile data → instrumented build (-fprofile-generate)"
			# -fprofile-update=atomic: the layer is multi-threaded (present +
			# measurement) — mandatory to avoid counter races.
			# -DFLM_PGO_INSTRUMENTED: includes the manual-flush code path
			# (periodic + SIGUSR2) [FIX-34] — Steam/Proton usually kills the
			# process via _exit(), bypassing atexit(), so this is essential for
			# actually collecting profiles.
			append-cppflags -DFLM_PGO_INSTRUMENTED
			append-flags \
				"-fprofile-generate=${EPREFIX}${FLM_PGO_DIR}" \
				-fprofile-update=atomic
			append-ldflags \
				"-fprofile-generate=${EPREFIX}${FLM_PGO_DIR}"
		fi
	fi

	local mycmakeargs=(
		-DFLM_NATIVE_BUILD=OFF
		-DENABLE_ASAN=OFF
		-DENABLE_TSAN=OFF
		-DENABLE_UBSAN=OFF
		# v2.6/FIX-61: FLM_LIB_PATH is now a CACHE STRING so -D override
		# works correctly; pass the real libdir (get_libdir) so the manifest
		# template gets the right multilib path.
		-DFLM_LIB_PATH="${EPREFIX}/usr/$(get_libdir)/libvk_flip_meter.so"
	)
	cmake_src_configure
}

src_compile() {
	# ── vk_flip_meter (CMake) ────────────────────────────────────────────────
	use flip-meter && cmake_src_compile

	# ── lutris-game-tune wrapper (plain gcc) ─────────────────────────────────
	if use lutris-tune; then
		einfo "Building lutris-game-tune-wrapper..."
		$(tc-getCC) ${CPPFLAGS} ${CFLAGS} ${LDFLAGS} -Wall -Wextra \
			-o "${T}/lutris-game-tune-wrapper" \
			"${S}/lutris-game-tune-main/lutris-game-tune-wrapper.c" \
			|| die "Failed to build lutris-game-tune-wrapper"
	fi
}

src_test() {
	# Qt-free unit tests (share codes, shortcuts.vdf, game scan, DLL swapping)
	"${EPYTHON}" -m unittest discover -s tests -p 'test_core.py' -v || die "tests failed"
}

src_install() {
	# ── Python GUI ───────────────────────────────────────────────────────────
	# DRSTool.py (thin entry module) and the drstool_gui package are installed as modules
	# and byte-compiled by python_optimize below, so nothing is recompiled on every start.
	python_domodule DRSTool.py drstool_gui
	python_newscript drstool_launch.py drstool
	# Qt-free helper package imported by the GUI (catalog data in drstool_core/data/*.json,
	# share codes, Steam shortcuts, game / DLL scanning).
	python_domodule drstool_core
	python_optimize

	# Application icon: assets/drstool.png (1024×1024 source) installed into
	# the hicolor theme.  IMPORTANT: hicolor/index.theme's Directories= list
	# only declares specific sizes; an icon installed into an undeclared
	# directory (e.g. 1024×1024) will never be scanned by Qt/KDE icon lookup
	# and the icon will be missing in the KWin taskbar.  512×512 is the largest
	# integer size declared in the index (MaxSize=512) — doicon does not resize
	# the PNG, it just copies it, but the 512×512/apps directory is declared in
	# the index so KWin/Qt always scans it and scales as needed.
	doicon -s 512 assets/drstool.png
	make_desktop_entry drstool "DRSTool" "drstool" "Settings;Qt;"

	einstalldocs

	# ── vk_flip_meter Vulkan layer ───────────────────────────────────────────
	if use flip-meter; then
		cmake_src_install
		# cmake install() places the library under lib/lib64 and the manifest
		# under share/vulkan/implicit_layer.d.  FLM_LIB_PATH was set at
		# configure time so the manifest already contains the correct path.

		if use pgo && [[ $(flm_pgo_phase) == generate ]]; then
			keepdir "${FLM_PGO_DIR}"
			fperms 1777 "${FLM_PGO_DIR}"
		fi
	fi

	# ── lutris-game-tune ─────────────────────────────────────────────────────
	if use lutris-tune; then
		# Bash tuning script → lib dir (called by the wrapper; not in PATH)
		exeinto "${LGT_LIB_DIR}"
		doexe lutris-game-tune-main/lutris-game-tune.sh
		doexe lutris-game-tune-main/lgtune-recovery-service.sh
		doexe lutris-game-tune-main/lgtune-session.py

		# Crash recovery monitor is installed but never enabled automatically.
		newinitd lutris-game-tune-main/services/lutris-game-tune-recovery.openrc lutris-game-tune-recovery
		systemd_dounit lutris-game-tune-main/services/lutris-game-tune-recovery.service

		# uninstall.sh is kept in the lib dir so the DRSTool GUI can call it
		# (LgtuneWidget._on_uninstall uses LGTUNE_LIB_DIR / "uninstall.sh")
		insinto "${LGT_LIB_DIR}"
		doins lutris-game-tune-main/uninstall.sh
		fperms 0755 "${LGT_LIB_DIR}/uninstall.sh"

		# Wrapper → /usr/local/bin. polkit mode: plain 0755 + the polkit action;
		# the file capability is set in pkg_postinst.
		exeinto /usr/local/bin
		doexe "${T}/lutris-game-tune-wrapper"
		if ! use polkit; then
			fperms 4755 "${LGT_WRAPPER_DEST}"
		else
			insinto /usr/share/polkit-1/actions
			doins "lutris-game-tune-main/${LGT_POLICY}"
		fi

		# CONFIG_PROTECT keeps the user's edits.
		insinto /etc
		doins lutris-game-tune-main/lutris-game-tune.conf
	fi
}

pkg_postinst() {
	xdg_pkg_postinst

	# ── lutris-game-tune post-install ─────────────────────────────────────────
	if use lutris-tune; then
		if use polkit; then
			# No setuid. RUN only needs CAP_SYS_NICE (nice / ionice / sched).
			if ! setcap cap_sys_nice=ep "${EROOT}${LGT_WRAPPER_DEST}"; then
				ewarn "setcap failed (filesystem without xattrs?). PRE/POST work through pkexec;"
				ewarn "RUN starts games without the priority boost."
			fi
		fi

		elog ""
		elog "lutris-game-tune installed."
		elog ""
		elog "In Lutris (per-game: Configure -> System options, or"
		elog "globally: Preferences -> System options), set:"
		elog ""
		local supervisor_mode=""
		use polkit && supervisor_mode=" --polkit"
		elog "  Clear old Pre/Post hooks."
		elog "  Command prefix: ${LGT_LIB_DIR}/lgtune-session.py${supervisor_mode} --nice -5 --"
		elog "  Optional profile: --profile NAME before --"
		[[ -z ${ROOT} ]] && rm -f /run/lutris-game-tune.lock.removing
		elog ""
		elog "Status check:   ${LGT_WRAPPER_DEST} STATUS"
		elog "Configuration:  ${LGT_CONF_DEST}   (edit via DRSTool Extra Tools tab)"
		elog "Log file:       /var/log/lutris-game-tune.log"
		elog ""
		if use polkit; then
			elog "  mode: polkit (no setuid)"
			elog "  Lutris games configured with the setuid command need one more"
			elog "  Apply on DRSTool's Lutris tab to switch to 'pkexec …'."
		elif [[ -u "${EROOT}${LGT_WRAPPER_DEST}" ]]; then
			elog "  setuid bit: active"
		else
			ewarn "  setuid bit NOT set — PRE/POST will fail without root."
			ewarn "  Check that ${LGT_WRAPPER_DEST} is on a filesystem without nosuid."
		fi
	fi

	# ── vk_flip_meter PGO ─────────────────────────────────────────────────────
	if use pgo && use flip-meter; then
		if [[ -n $(find "${EROOT}${FLM_PGO_DIR}" -name '*.gcda' -print -quit 2>/dev/null) ]]; then
			elog ""
			elog "PGO PHASE 2/2 COMPLETE: layer was compiled with the collected profiles."
			elog "To reset profiles and start a new PGO cycle:"
			elog "  rm -rf ${EROOT}${FLM_PGO_DIR}/* && emerge --oneshot games-util/drstool"
		else
			elog ""
			elog "PGO PHASE 1/2: layer compiled with instrumentation (-fprofile-generate)."
			elog "Next steps:"
			elog ""
			elog "  1) Play a few game sessions with the layer active:"
			elog "     ENABLE_LAYER_cpu_flip_meter=1 FLM_MODE=present %command%"
			elog "     Profiles are written automatically every 60 s (FIX-34)."
			elog "     To flush immediately without closing the game:"
			elog "       kill -USR2 \$(pgrep -f <game_executable>)"
			elog "     (atexit() is not reliable — Steam/Proton usually calls"
			elog "      _exit(), which bypasses it; the periodic flush is essential)"
			elog ""
			elog "  2) Re-emerge with the same GCC version:"
			elog "     emerge --oneshot games-util/drstool"
			elog "     If profiles are found → -fprofile-use optimised final build."
			elog ""
			elog "WARNING: do NOT leave the instrumented layer in everyday use;"
			elog "  expect a performance penalty until Phase 2 is complete."
		fi
	fi
}

pkg_prerm() {
	# An upgrade must not forcibly restore an active game or delete its journal.
	[[ -n ${REPLACED_BY_VERSION} ]] && return
	if use lutris-tune && [[ -z ${ROOT} ]]; then
		(
			exec 9>/run/lutris-game-tune.lock
			flock -w 30 9 && bash "${EROOT}${LGT_SCRIPT_DEST}" REMOVE_CHECK
		) || die "Live or pending Game Tune state: close games and run safe recovery before unmerging."
	fi
}
