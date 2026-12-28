# Copyright 2022-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{12..15} )
inherit eapi9-ver flag-o-matic git-r3 optfeature python-any-r1
inherit readme.gentoo-r1 toolchain-funcs wine

WINE_GECKO=2.47.4
WINE_MONO=11.3.0

EGIT_REPO_URI="https://github.com/GloriousEggroll/proton-ge-custom.git"
EGIT_SUBMODULES=( wine wine-staging )

DESCRIPTION="Wine from GE-Proton, with all of its Wine patches (no Proton, DXVK or VKD3D)"
HOMEPAGE="https://github.com/GloriousEggroll/proton-ge-custom/"
S=${WORKDIR}/${P}/wine

LICENSE="
	LGPL-2.1+
	BSD BSD-2 IJG MIT OPENLDAP ZLIB gsm libpng2 libtiff public-domain
	|| ( WTFPL-2 public-domain )
"
SLOT="${PV}"
IUSE="
	+X +alsa crossdev-mingw +dbus +ffmpeg +fontconfig +gecko
	llvm-libunwind +mono nls perl pipewire pulseaudio +sdl selinux +ssl udev
	+unwind usb v4l wayland video_cards_amdgpu xinerama
"
# headless is not really supported here, and udev needs sdl due to Valve's
# changes (bug #959263), use normal wine instead if need to avoid these
REQUIRED_USE="
	|| ( X wayland )
	udev? ( sdl )
"

# tests are non-trivial to run, can hang easily, don't play well with
# sandbox, and several need real opengl/vulkan or network access
RESTRICT="test"

# `grep WINE_CHECK_SONAME configure.ac` + if not directly linked
WINE_DLOPEN_DEPEND="
	dev-libs/libgcrypt:=[${WINE_USEDEP}]
	media-libs/freetype[${WINE_USEDEP}]
	media-libs/libglvnd[X?,${WINE_USEDEP}]
	media-libs/vulkan-loader[X?,wayland?,${WINE_USEDEP}]
	X? (
		x11-libs/libXcomposite[${WINE_USEDEP}]
		x11-libs/libXcursor[${WINE_USEDEP}]
		x11-libs/libXfixes[${WINE_USEDEP}]
		x11-libs/libXi[${WINE_USEDEP}]
		x11-libs/libXrandr[${WINE_USEDEP}]
		x11-libs/libXrender[${WINE_USEDEP}]
		x11-libs/libXxf86vm[${WINE_USEDEP}]
		xinerama? ( x11-libs/libXinerama[${WINE_USEDEP}] )
	)
	dbus? ( sys-apps/dbus[${WINE_USEDEP}] )
	fontconfig? ( media-libs/fontconfig[${WINE_USEDEP}] )
	sdl? ( media-libs/libsdl2[haptic,joystick,${WINE_USEDEP}] )
	ssl? (
		dev-libs/gmp:=[${WINE_USEDEP}]
		net-libs/gnutls:=[${WINE_USEDEP}]
	)
	v4l? ( media-libs/libv4l[${WINE_USEDEP}] )
"
WINE_COMMON_DEPEND="
	${WINE_DLOPEN_DEPEND}
	X? (
		x11-libs/libX11[${WINE_USEDEP}]
		x11-libs/libXext[${WINE_USEDEP}]
	)
	alsa? ( media-libs/alsa-lib[${WINE_USEDEP}] )
	ffmpeg? ( media-video/ffmpeg:=[${WINE_USEDEP}] )
	pipewire? ( media-video/pipewire:=[${WINE_USEDEP}] )
	pulseaudio? ( media-libs/libpulse[${WINE_USEDEP}] )
	udev? ( virtual/libudev:=[${WINE_USEDEP}] )
	unwind? (
		llvm-libunwind? ( llvm-runtimes/libunwind[${WINE_USEDEP}] )
		!llvm-libunwind? ( sys-libs/libunwind:=[${WINE_USEDEP}] )
	)
	usb? ( dev-libs/libusb:1[${WINE_USEDEP}] )
	video_cards_amdgpu? ( x11-libs/libdrm[video_cards_amdgpu,${WINE_USEDEP}] )
	wayland? (
		dev-libs/wayland[${WINE_USEDEP}]
		x11-libs/libxkbcommon[${WINE_USEDEP}]
	)
"
RDEPEND="
	${WINE_COMMON_DEPEND}
	app-emulation/wine-desktop-common
	gecko? (
		app-emulation/wine-gecko:${WINE_GECKO}[${WINE_USEDEP}]
		wow64? ( app-emulation/wine-gecko[abi_x86_32] )
	)
	mono? ( app-emulation/wine-mono:${WINE_MONO} )
	perl? (
		dev-lang/perl
		dev-perl/XML-LibXML
	)
	selinux? ( sec-policy/selinux-wine )
"
DEPEND="
	${WINE_COMMON_DEPEND}
	>=sys-kernel/linux-headers-6.14
	X? ( x11-base/xorg-proto )
"
BDEPEND="
	${PYTHON_DEPS}
	dev-lang/perl
	sys-devel/binutils:*
	sys-devel/bison
	sys-devel/flex
	sys-devel/gcc:*
	virtual/pkgconfig
	nls? ( sys-devel/gettext )
	wayland? ( dev-util/wayland-scanner )
"

QA_CONFIG_IMPL_DECL_SKIP=(
	__clear_cache # unused on amd64+x86 (bug #900332)
	res_getservers # false positive
)
QA_TEXTRELS="usr/lib/*/wine/i386-unix/*.so" # uses -fno-PIC -Wl,-z,notext
# intentionally ignored: https://gitlab.winehq.org/wine/wine/-/commit/433c2f8c06
QA_FLAGS_IGNORED="usr/lib/.*/wine/.*-unix/wine.*-preloader"

PATCHES=(
	"${FILESDIR}"/${PN}-7.0.4-musl.patch
	"${FILESDIR}"/${PN}-7.0.4-noexecstack.patch
	"${FILESDIR}"/${PN}-8.0.1c-unwind.patch
	"${FILESDIR}"/${PN}-9.0-rpath.patch
	"${FILESDIR}"/${PN}-11.0.1-restore-menubuilder.patch
	"${FILESDIR}"/${PN}-11.0.3-match-mono-with-proton.patch
)

src_prepare() {
	# GE-Proton keeps its Wine changes as patches and applies them, and the
	# ones of wine-staging, with this script. Only run its section for Wine.
	local script=${WORKDIR}/${P}/patches/protonprep-valve-staging.sh
	sed -n '/^### (2) WINE PATCHING ###$/,/^### END WINE PATCHING ###$/p' \
		"${script}" > "${T}"/ge-wine.sh || die
	[[ $(tail -n 1 "${T}"/ge-wine.sh) == "### END WINE PATCHING ###" ]] ||
		die "the section for Wine was not found, ${script} has changed"

	# unlike upstream, stop at the first patch that does not apply
	cat > "${T}"/ge-prepare.sh <<-'EOF' || die
		set -e
		apply_patch() { patch -Np1 -i "${1}"; }
		apply_all_in_dir() {
			local patch
			for patch in "${1}"/*.patch; do
				apply_patch "${patch}"
			done
		}
		autoreconf() { :; } # done by wine_src_prepare
		cd "${1}"
		source "${2}"
	EOF
	einfo "Applying the patches of GE-Proton, see ${T}/ge-wine.log"
	if ! "${BASH}" "${T}"/ge-prepare.sh "${WORKDIR}/${P}" "${T}"/ge-wine.sh &> "${T}"/ge-wine.log; then
		tail -n 25 "${T}"/ge-wine.log
		die "applying the patches of GE-Proton failed"
	fi

	# similarly to staging, append to `wine --version` for identification
	sed -i "s/wine_build[^1]*1/& (GE-${EGIT_VERSION:0:10})/" configure.ac || die

	wine_src_prepare

	# proton variant also needs specfiles and vulkan
	tools/make_specfiles || die # perl
	dlls/winevulkan/make_vulkan -X video.xml -x vk.xml || die # python
}

src_configure() {
	# Valve does not really support anything but gcc+bfd, and some of
	# their modifications have been fragile and accumulating issues
	# that they seemingly have no interest in fixing (bug #977021)
	tc-is-gcc || unset AR AS CC CPP CXX LD NM OBJ{COPY,DUMP} RANLIB READELF STRIP
	tc-ld-is-bfd || append-ldflags -fuse-ld=bfd
	strip-unsupported-flags

	local wineconfargs=(
		# upstream (Valve) doesn't really support misc configurations (e.g.
		# adds vulkan code not always guarded by --with-vulkan), so force
		# some options that are typically needed by games either way
		--with-freetype
		--with-opengl
		--with-vulkan

		# ...and disable most options unimportant for games and unused by
		# Proton rather than expose as volatile USEs with little support
		--without-capi
		--without-cups
		--without-gphoto
		--without-gssapi
		--without-hwloc
		--without-krb5
		--without-netapi
		--without-opencl
		--without-pcap
		--without-pcsclite
		--without-sane
		ac_cv_header_bluetooth_bluetooth_h=no
		ac_cv_header_bluetooth_rfcomm_h=no
		ac_cv_lib_soname_odbc=

		$(use_enable gecko mshtml)
		$(use_enable mono mscoree)
		$(use_enable video_cards_amdgpu amd_ags_x64)
		--disable-tests

		$(use_with X x)
		$(use_with alsa)
		$(use_with dbus)
		$(use_with ffmpeg)
		$(use_with fontconfig)
		$(use_with nls gettext)
		--without-oss # media-sound/oss is not packaged (OSSv4)
		$(use_with pipewire)
		$(use_with pulseaudio pulse)
		$(use_with sdl)
		$(use_with ssl gnutls)
		$(use_with udev)
		$(use_with unwind)
		$(use_with usb)
		$(use_with v4l v4l2)
		$(use_with wayland)
		$(use_with xinerama)

		--without-piper # unpackaged, for tts but unusable without steam
		--without-vosk # unpackaged, file a bug if you need this
		--disable-wineopenxr # VR, needs the environment that Proton sets up
	)

	wine_src_configure
}

src_install() {
	use perl || local WINE_SKIP_INSTALL=(
		${WINE_DATADIR}/man/man1/wine{dump,maker}.1
		${WINE_PREFIX}/bin/{function_grep.pl,wine{dump,maker}}
	)

	wine_src_install

	# Valve's proton expects wine64{,-preloader} under i386-unix and
	# creates them using Proton's Makefile[1] rather than Wine's,
	# causes `could not load kernel32.dll` errors if missing (note
	# *also* needed for 64bit-only builds, so we skip 32bit checks)
	# [1] https://github.com/ValveSoftware/Proton/commit/e50807ac2e9d
	if use amd64; then
		dosym -r ${WINE_PREFIX}/wine/{x86_64,i386}-unix/wine64
		dosym -r ${WINE_PREFIX}/wine/{x86_64,i386}-unix/wine64-preloader
	fi

	dodoc ANNOUNCE* AUTHORS README* documentation/README*
	readme.gentoo_create_doc
}

pkg_preinst() {
	has_version ${CATEGORY}/${PN} && WINE_HAD_ANY_SLOT=
}

pkg_postinst() {
	wine_pkg_postinst

	[[ -v WINE_HAD_ANY_SLOT ]] || readme.gentoo_print_elog

	optfeature "/dev/hidraw* access used for *some* controllers (e.g. DualShock4)" \
		games-util/game-device-udev-rules

	ewarn
	ewarn "Warning: please consider ${PN} provided as-is without real"
	ewarn "support. Upstream does not want bug reports unless can reproduce"
	ewarn "with real Steam+Proton, and Gentoo is largely unable to help"
	ewarn "unless it is a build/packaging issue. So, if need support, try"
	ewarn "normal Wine or Proton instead."

	if ver_replacing -lt 11; then
		elog
		elog "Note that >=${PN}-11 now has ntsync support that can be used"
		elog "rather than setting WINEFSYNC=1. It is used by default if /dev/ntsync"
		elog "exists unless PROTON_NO_NTSYNC=1 is set. Requires CONFIG_NTSYNC in"
		elog "the kernel and, if built as a module, will need a file containing"
		elog "ntsync in ${EROOT}/etc/modules-load.d/ to be auto-loaded."
	fi
}
