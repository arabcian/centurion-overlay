# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{12..14} )
inherit flag-o-matic linux-info python-any-r1 toolchain-funcs wine

# Only Wine and Proton's own in-tree code are built here; every other
# submodule (dxvk, vkd3d-proton, gstreamer, ffmpeg, fonts, gecko, mono...)
# comes from Portage.
#
# Name of the Steam compat tool; independent of the package name (${PN})
TOOL_NAME="proton-cachyos"
PROTON_TAG="experimental-bleeding-edge-11.0-467735-20261107-pde7c9d-we893f5-d829e37-vdb5628"
# Commit of the "wine" submodule at PROTON_TAG.  The submodule URL (../wine)
# is not public; the same commit is in CachyOS/wine-cachyos.
WINE_COMMIT="e893f50187da44b919c6655e880905242076e283"
GECKO_PV="2.47.4"
MONO_PV="11.3.0"
XALIA_PV="0.5.0.1"

DESCRIPTION="CachyOS' Proton for Steam Play, built against the system libraries"
HOMEPAGE="https://github.com/CachyOS/proton-cachyos"
SRC_URI="
	https://github.com/CachyOS/proton-cachyos/archive/refs/tags/${PROTON_TAG}.tar.gz -> ${TOOL_NAME}-${PV}.tar.gz
	https://github.com/CachyOS/wine-cachyos/archive/${WINE_COMMIT}.tar.gz -> ${TOOL_NAME}-wine-${WINE_COMMIT:0:7}.tar.gz
	https://github.com/madewokherd/xalia/releases/download/xalia-${XALIA_PV}/xalia-${XALIA_PV}-net48-mono.zip
"
S="${WORKDIR}/wine-cachyos-${WINE_COMMIT}"
PROTON_S="${WORKDIR}/proton-cachyos-${PROTON_TAG}"
# versioned so that slots can be installed side by side
PROTON_DIR="/usr/share/steam/compatibilitytools.d/${TOOL_NAME}-${PV}"

LICENSE="BSD LGPL-2.1+ MIT OFL-1.1 unicode ZLIB"
# one slot per version, like the other wine-* packages
SLOT="${PV}"
KEYWORDS="-* ~amd64"

IUSE="vr"
# Proton is built as a wow64 Wine (no 32-bit unix libraries)
REQUIRED_USE="wow64"
RESTRICT="test"

WINE_DEPEND="
	dev-libs/glib:2
	dev-libs/gmp:=
	dev-libs/libgcrypt:=
	dev-libs/libusb:1
	dev-libs/wayland
	media-libs/alsa-lib
	media-libs/fontconfig
	media-libs/freetype
	media-libs/gst-plugins-base:1.0[opengl]
	media-libs/gstreamer:1.0
	media-libs/libglvnd[X]
	media-libs/libpulse
	media-libs/libsdl2[haptic,joystick]
	media-libs/vulkan-loader[X,wayland]
	media-video/ffmpeg-compat:4=
	net-libs/gnutls:=
	sys-apps/dbus
	sys-libs/libunwind:=
	virtual/libudev:=
	x11-libs/libX11
	x11-libs/libXcomposite
	x11-libs/libXcursor
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libXi
	x11-libs/libXrandr
	x11-libs/libXrender
	x11-libs/libXxf86vm
	x11-libs/libxkbcommon
	vr? ( media-libs/openxr-loader )
"
ADDONS_DEPEND="
	app-emulation/wine-gecko:${GECKO_PV}[abi_x86_32,abi_x86_64,shared]
	app-emulation/wine-mono:${MONO_PV}[shared]
"
RDEPEND="
	${WINE_DEPEND}
	${ADDONS_DEPEND}
	app-emulation/dxvk[abi_x86_32,abi_x86_64]
	app-emulation/vkd3d-proton[abi_x86_32,abi_x86_64]
	dev-lang/python:*
	media-libs/gst-plugins-bad:1.0
	media-libs/gst-plugins-good:1.0
	media-plugins/gst-plugins-libav:1.0
	media-plugins/gst-plugins-meta:1.0
"
DEPEND="
	${WINE_DEPEND}
	>=sys-kernel/linux-headers-6.14
	dev-util/vulkan-headers
	x11-base/xorg-proto
"
BDEPEND="
	${PYTHON_DEPS}
	$(python_gen_any_dep 'dev-python/fonttools[${PYTHON_USEDEP}]')
	app-arch/unzip
	dev-lang/perl
	dev-util/wayland-scanner
	media-fonts/liberation-fonts
	media-gfx/fontforge
	sys-devel/binutils:*
	sys-devel/bison
	sys-devel/flex
	sys-devel/gcc:*
	virtual/pkgconfig
"

CONFIG_CHECK="~NTSYNC"

QA_FLAGS_IGNORED="usr/lib/${P}/wine/.*-unix/wine.*-preloader"
QA_PREBUILT="
	usr/lib/${P}/wine/icu/*
	${PROTON_DIR#/}/files/share/xalia/*
"

python_check_deps() {
	python_has_version "dev-python/fonttools[${PYTHON_USEDEP}]"
}

pkg_setup() {
	linux-info_pkg_setup
	python-any-r1_pkg_setup
}

src_unpack() {
	unpack ${TOOL_NAME}-${PV}.tar.gz ${TOOL_NAME}-wine-${WINE_COMMIT:0:7}.tar.gz
}

src_prepare() {
	# Proton's own Wine modules, built in-tree instead of through
	# Proton's makedep rules (dir in wine:dir in proton)
	local mods=( dlls/lsteamclient:lsteamclient programs/steam_helper:steam_helper ) m
	use vr && mods+=( dlls/vrclient_x64:vrclient_x64 dlls/wineopenxr:wineopenxr )
	for m in "${mods[@]}"; do
		cp -r "${PROTON_S}/${m#*:}" "${m%:*}" || die
		sed -i "/^WINE_CONFIG_MAKEFILE(programs\/start)$/a WINE_CONFIG_MAKEFILE(${m%:*})" configure.ac || die
	done
	if use vr; then
		sed -i '/^IMPORTS/a UNIX_LIBS = -lopenxr_loader' dlls/wineopenxr/Makefile.in || die
		# Wine's makedep looks for the headers that are merged into these two
		# files, even though an #if skips their #include lines
		sed -i '/^#include "json\/json.h"/!{/^#include "/d}' \
			dlls/vrclient_x64/{jsoncpp.cpp,json/json.h} || die
		# its Windows half needs these, and does not search /usr/include
		mkdir "${WORKDIR}"/vr-include || die
		ln -s "${ESYSROOT}"/usr/include/{vulkan,vk_video} "${WORKDIR}"/vr-include/ || die
		# Wine's makedep, unlike Proton's, only installs a library that has
		# the generic name; src_install adds the other one
		sed -i \
			-e "s|^EXTRADEFS = .*|& -idirafter ${WORKDIR}/vr-include|" \
			-e '/^x86_64_UNIXLIB /d' \
			dlls/vrclient_x64/Makefile.in || die
	fi

	wine_src_prepare

	# same as Proton's .wine-post-source
	tools/make_specfiles || die
	dlls/winevulkan/make_vulkan -X video.xml -x vk.xml || die

	pushd "${PROTON_S}" >/dev/null || die
	# run on the host instead of inside Steam Linux Runtime 4
	sed -i '/"require_tool_appid"/d' toolmanifest_x86_64.vdf || die
	# let winegstreamer find the system GStreamer plugins
	sed -i 's|for lib in ld_library_path\]|& + ["'"${EPREFIX}/usr/$(get_libdir)"'/gstreamer-1.0"]|' proton || die
	# dxvk-nvapi, openvr_api_dxvk and (with USE=-vr) VR DLLs are not
	# shipped; a missing file must not abort prefix setup
	sed -i '/^def try_copy(/s/optional=False/optional=True/' proton || die
	# The install dir is not writable by the user, so the default prefix
	# (and the lock guarding its creation) live in the user's cache; the
	# proton script creates the prefix itself on first run.  ${PVR} in the
	# path makes upgrades start from a fresh one.
	sed -i \
		-e 's|^\( *\)self.default_pfx_dir = self.path("files/share/default_pfx/")$|\1self.user_cache_dir = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "'"${TOOL_NAME}/${PVR}"'") + "/"\n\1os.makedirs(self.user_cache_dir, exist_ok=True)\n\1self.default_pfx_dir = self.user_cache_dir + "default_pfx/"|' \
		-e 's|FileLock(self.path("dist.lock")|FileLock(self.user_cache_dir + "dist.lock"|' \
		proton || die
	grep -q 'self.default_pfx_dir = self.user_cache_dir + "default_pfx/"' proton || die "default_pfx sed failed"
	grep -q 'FileLock(self.user_cache_dir + "dist.lock"' proton || die "dist.lock sed failed"
	grep -q "ld_library_path\] + \[\"${EPREFIX}/usr/$(get_libdir)/gstreamer-1.0\"\])" proton || die "gstreamer path sed failed"
	grep -q '^def try_copy(.*optional=True' proton || die "try_copy sed failed"
	popd >/dev/null || die
}

src_configure() {
	# same toolchain handling as app-emulation/wine-proton
	tc-is-gcc || unset AR AS CC CPP CXX LD NM OBJ{COPY,DUMP} RANLIB READELF STRIP
	tc-ld-is-bfd || append-ldflags -fuse-ld=bfd
	strip-unsupported-flags

	# winedmo uses FFmpeg 4.x internals (Proton's submodule is n4.3.3);
	# ffmpeg-compat:4 is installed with an rpath so no LDPATH is needed
	local -x PKG_CONFIG_PATH="${ESYSROOT}/usr/lib/ffmpeg4/$(get_libdir)/pkgconfig${PKG_CONFIG_PATH:+:${PKG_CONFIG_PATH}}"

	local wineconfargs=(
		--with-alsa
		--with-dbus
		--with-ffmpeg
		--with-fontconfig
		--with-freetype
		--with-gnutls
		--with-gstreamer
		--with-opengl
		--with-pulse
		--with-sdl
		--with-udev
		--with-unwind
		--with-usb
		--with-vulkan
		--with-wayland
		--with-x

		--without-capi
		--without-cups
		--without-gphoto
		--without-gssapi
		--without-hwloc
		--without-krb5
		--without-netapi
		--without-opencl
		--without-oss
		--without-pcap
		--without-pcsclite
		--without-sane
		--without-v4l2
		--without-xinerama
		# speech submodules (piper/vosk) are not used
		--without-piper
		--without-vosk
		ac_cv_header_bluetooth_bluetooth_h=no
		ac_cv_header_bluetooth_rfcomm_h=no
		ac_cv_lib_soname_odbc=

		--disable-amd_ags_x64
		--disable-tests
	)

	wine_src_configure
}

src_compile() {
	wine_src_compile

	# Liberation-based replacement fonts, as in Proton's Makefile but from
	# media-fonts/liberation-fonts' TTFs instead of the submodule's .sfd
	local fonts="${PROTON_S}/fonts" out="${WORKDIR}/fonts"
	local lib="${BROOT}/usr/share/fonts/liberation-fonts"
	mkdir -p "${out}/alt" || die
	_gen() {
		fontforge -quiet -script "${fonts}"/scripts/generatefont.pe \
			"${lib}/${2}.ttf" "${@:3}" "${out}/${1}.ttf" || die
	}
	_gen arial LiberationSans-Regular "Arial" "Arial" "Arial"
	_gen arialbd LiberationSans-Bold "Arial-Bold" "Arial" "Arial Bold"
	_gen times LiberationSerif-Regular "TimesNewRoman" "Times New Roman" "Times New Roman"
	_gen georgia LiberationSerif-Regular "Georgia" "Georgia" "Georgia"
	_gen cour LiberationMono-Regular "CourierNew" "Courier New" "Courier New"
	_gen courbd LiberationMono-Bold "CourierNewPS-BoldMT" "Courier New" "Courier New Bold"

	# Noto merges (in-tree sources, fontTools only)
	# usage: _merge <ranges> <output> <ps name> <family> <style> <noto fonts...>
	_merge() {
		local srcs=( "${@:6}" )
		"${EPYTHON}" "${fonts}"/scripts/merge.py "${srcs[@]/#/${fonts}/noto/}" \
			"${@:3:3}" "${fonts}/ranges/${1}" "${out}/${2}" || die
	}
	_merge micross micross.ttf "MicrosoftSansSerif" "Microsoft Sans Serif" "Regular" \
		NotoSans{,Arabic,Armenian,Bengali,Coptic,Georgian,Gujarati,Hebrew,Khmer,Tamil,Thaana,Thai,Math,Symbols,Mono}-Regular.ttf
	_merge nirmala nirmala.ttf "NirmalaUI" "Nirmala UI" "Regular" \
		NotoSans{,Chakma,BengaliUI,DevanagariUI,GujaratiUI,GurmukhiUI,KannadaUI,MalayalamUI,MeeteiMayek,OlChiki,OriyaUI,SinhalaUI,SoraSompeng,TamilUI,TeluguUI}-Regular.ttf \
		NotoSerifTibetan-Regular.ttf NotoSans{Math,Symbols2}-Regular.ttf
	_merge arial alt/arial.ttf "Arial" "Arial" "Regular" \
		NotoSans{,Arabic,Hebrew,Armenian,Coptic,Math,Symbols,Symbols2,Mono}-Regular.ttf
	_merge lucon lucon.ttf "LucidaConsole" "Lucida Console" "Regular" \
		NotoSans{Mono,Math,Symbols,Symbols2}-Regular.ttf
}

src_install() {
	local d=${PROTON_DIR} f=${PROTON_DIR}/files
	# Wine is installed as a normal eselect-wine slot (/usr/lib/${P},
	# /usr/share/${P}, /usr/include/${P}, /usr/bin/*-${P#wine-} wrappers);
	# the compat tool's files/ only links to it.
	local wlib=/usr/lib/${P} wshare=/usr/share/${P}/wine

	wine_src_install

	# Valve's ntdll starts every 64-bit child process through
	# lib/wine/i386-unix/wine64{,-preloader} (Proton's Makefile copies them
	# there); without these each new process fails, e.g. wineboot with
	# "failed to start wineboot 1" then "could not load kernel32.dll".
	local n
	for n in wine64 wine64-preloader; do
		if [[ -e ${ED}${wlib}/wine/x86_64-unix/${n} ]]; then
			dosym ../x86_64-unix/${n} "${wlib}"/wine/i386-unix/${n}
		else
			dosym ../x86_64-unix/${n/64/} "${wlib}"/wine/i386-unix/${n}
		fi
	done

	dosym -r "${wlib}"/bin "${f}"/bin
	dosym -r "${wlib}" "${f}"/lib
	dosym -r "${wshare}" "${f}"/share/wine

	# Proton launcher and manifests
	insinto "${d}"
	doins "${PROTON_S}"/{proton,filelock.py,proton_3.7_tracked_files,user_settings.sample.py}
	fperms +x "${d}"/proton
	newins "${PROTON_S}"/toolmanifest_x86_64.vdf toolmanifest.vdf
	newins "${PROTON_S}"/dist.LICENSE LICENSE
	sed -e "s|##BUILD_NAME##|${TOOL_NAME}-${PV} (system libs)|" \
		-e "s|##INTERNAL_TOOL_NAME##|${TOOL_NAME}-${PV}|" \
		"${PROTON_S}"/compatibilitytool.vdf.template > "${T}"/compatibilitytool.vdf || die
	doins "${T}"/compatibilitytool.vdf
	echo "$(date +%s) ${PROTON_TAG}" > "${T}"/version || die
	doins "${T}"/version

	insinto "${f}"/share/media
	doins "${PROTON_S}"/media/blank.{mkv,mka,ptna}
	insinto "${f}"/share/fonts
	doins -r "${WORKDIR}"/fonts/.
	if use vr; then
		# the name that 64-bit programs look for
		dosym vrclient.so "${wlib}"/wine/x86_64-unix/vrclient_x64.so
		insinto "${f}"/share/openxr
		doins "${PROTON_S}"/wineopenxr/wineopenxr64.json
	fi

	# prebuilt ICU DLLs shipped inside the proton tree (not a submodule)
	local arch
	for arch in x86_64:x86_64 i386:x86; do
		mkdir -p "${ED}${wlib}"/wine/icu/${arch%:*}-windows || die
		tar --no-same-owner -xf "${PROTON_S}"/icu/icu-6.8.2-${arch#*:}.tar.xz \
			-C "${ED}${wlib}"/wine/icu/${arch%:*}-windows || die
	done

	# Portage-provided components, at the paths the proton script expects
	# (inside the Wine slot, so they also work through eselect wine)
	dosym -r /usr/share/wine/gecko "${wshare}"/gecko
	dosym -r /usr/share/wine/mono/wine-mono-${MONO_PV} "${wshare}"/mono/wine-mono
	local pkg
	for pkg in dxvk vkd3d-proton; do
		dosym -r /usr/lib/${pkg}/x64 "${wlib}"/wine/${pkg}/x86_64-windows
		dosym -r /usr/lib/${pkg}/x32 "${wlib}"/wine/${pkg}/i386-windows
	done

	# xalia (prebuilt .NET, not packaged in Portage)
	local x="${ED}${f}"/share/xalia
	mkdir -p "${x}" || die
	unzip -q "${DISTDIR}"/xalia-${XALIA_PV}-net48-mono.zip -d "${x}" || die
	cat "${PROTON_S}"/xalia-fixups.gudl "${x}"/main.gudl | sed 's/\xef\xbb\xbf//' > "${x}"/main.gudl.new || die
	mv "${x}"/main.gudl.new "${x}"/main.gudl || die
	rm "${x}"/SDL3.dll || die
	# the archive marks its files as writable by everyone
	chmod -R go-w "${x}" || die
	dosym ../wine/mono/wine-mono/lib/x86_64/SDL3.dll "${f}"/share/xalia/SDL3.dll

	insinto /usr/lib/modules-load.d
	newins - 10-${P}.conf <<<"ntsync"
}

pkg_postinst() {
	wine_pkg_postinst

	elog "dxvk, vkd3d-proton, GStreamer, Wine Gecko and Wine Mono come from"
	elog "Portage; dxvk-nvapi (NVAPI/DLSS) and the CJK replacement fonts are"
	elog "not included."
}
