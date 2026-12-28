# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit desktop edo flag-o-matic xdg

MY_PV="${PV/_p/-}"

DESCRIPTION="DLSS5 neural rendering Vulkan layer and its Wine/Proton NGX helper"
HOMEPAGE="https://github.com/bmitch87/DLSS5VKLayer"
SRC_URI="https://github.com/bmitch87/DLSS5VKLayer/archive/refs/tags/${MY_PV}.tar.gz -> ${P}.tar.gz"
S="${WORKDIR}/DLSS5VKLayer-${MY_PV}"

# LICENSE is AGPL-3 (the spec file and PKGBUILD claim MIT). See ATTRIBUTION.md:
# OptiScaler parts GPL-3, bundled DXVK ZLIB, Vulkan headers Apache-2.0, RenoDX MIT.
LICENSE="AGPL-3 GPL-3 MIT ZLIB Apache-2.0"
SLOT="0"
KEYWORDS="-* ~amd64"
IUSE="+multilib wine"

RDEPEND="
	dev-qt/qtbase:6[gui,widgets]
	media-libs/vulkan-loader
	sys-apps/pciutils
	x11-drivers/nvidia-drivers
	wine? ( virtual/wine )
"
DEPEND="dev-qt/qtbase:6[gui,widgets]"
BDEPEND="
	>=dev-build/meson-1.2.3
	app-alternatives/ninja
	dev-util/mingw64-toolchain[abi_x86_64(+)]
	llvm-core/clang
	llvm-core/llvm
	virtual/pkgconfig
"

# Windows helper built with mingw, and the DXVK dll bundled by upstream
QA_PREBUILT="usr/lib*/dlssnr/helper/* usr/lib*/dlssnr/dxvk/*"
# built without the native flags, see src_configure
QA_FLAGS_IGNORED="usr/lib.*/dlssnr/layer32/.*"

src_configure() {
	PATH=${BROOT}/usr/lib/mingw64-toolchain/bin:${PATH}

	# Upstream's native files are for clang only.
	local -x CC=clang CXX=clang++
	filter-lto
	strip-unsupported-flags

	edo meson setup --buildtype plain --native-file meson/native-clang.ini build/native

	# The native flags do not fit the other two targets.
	unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
	if use multilib; then
		edo meson setup --native-file meson/native-clang.ini \
			--cross-file meson/cross-clang-linux32.ini build/linux32
	fi

	cat > "${T}"/mingw.ini <<-EOF || die
		[binaries]
		c = 'x86_64-w64-mingw32-gcc'
		cpp = 'x86_64-w64-mingw32-g++'
		ar = 'x86_64-w64-mingw32-ar'
		strip = 'x86_64-w64-mingw32-strip'

		[host_machine]
		system = 'windows'
		cpu_family = 'x86_64'
		cpu = 'x86_64'
		endian = 'little'

		[properties]
		needs_exe_wrapper = true
	EOF
	edo meson setup --native-file meson/native-clang.ini \
		--cross-file "${T}"/mingw.ini build/windows
}

src_compile() {
	edo meson compile -C build/native
	use multilib && edo meson compile -C build/linux32
	edo meson compile -C build/windows
}

src_install() {
	local libdir="/usr/$(get_libdir)/dlssnr"

	exeinto "${libdir}"/layer
	doexe build/native/layer_linux/libVkLayer_NV_dlssnr.so
	exeinto "${libdir}"/bin
	doexe build/native/tools/{runner_probe,dlssnr-shmctl}
	exeinto "${libdir}"/helper
	doexe build/windows/windows/dlssnr_helper.exe
	exeinto "${libdir}"/dxvk/2.7.1
	doexe third_party/dxvk/2.7.1/x64/vulkan-1.dll
	dostrip -x "${libdir}"/{helper,dxvk}

	dobin dlssnr-helper
	newbin build/native/gui/dlssnr_gui dlssnr-gui
	dosym -r "${libdir}"/bin/runner_probe /usr/bin/dlssnr-runner-probe
	dosym -r "${libdir}"/bin/dlssnr-shmctl /usr/bin/dlssnr-shmctl
	domenu packaging/dlssnr.desktop

	_install_manifest 64 VK_LAYER_NV_dlssnr "${libdir}"/layer
	if use multilib; then
		local libdir32="/usr/$(ABI=x86 get_libdir)/dlssnr"
		exeinto "${libdir32}"/layer32
		doexe build/linux32/layer_linux/libVkLayer_NV_dlssnr.so
		_install_manifest 32 VK_LAYER_NV_dlssnr_32 "${libdir32}"/layer32
	fi

	newdoc third_party/dxvk/2.7.1/LICENSE.txt dxvk-license.txt
	dodoc README.md ATTRIBUTION.md
}

# <arch> <layer name> <directory of the library>
_install_manifest() {
	insinto /usr/share/vulkan/implicit_layer.d
	sed -e "s|\./libVkLayer_NV_dlssnr\.so|${EPREFIX}${3}/libVkLayer_NV_dlssnr.so|" \
		-e "s|\"VK_LAYER_NV_dlssnr\"|\"${2}\"|" \
		-e "s|\"implementation_version\"|\"library_arch\": \"${1}\",\n    &|" \
		layer_linux/manifest/VK_LAYER_NV_dlssnr.json |
		newins - VK_LAYER_NV_dlssnr.${1}.json
	assert "failed to create the ${1}-bit layer manifest"
}

pkg_postinst() {
	xdg_pkg_postinst

	elog "NVIDIA's nvngx_dlssnr.dll is NOT part of this package. Import it with"
	elog "  dlssnr-helper import-binaries /path/to/the/directory"
	elog
	elog "Then, as your user:"
	elog "  dlssnr-helper init && dlssnr-helper doctor && dlssnr-helper start"
	elog "Launch options of the game: VKLayer_DLSS5=1 %command%"
	elog
	elog "If it has to be ordered with Smooth Motion, set this yourself:"
	elog "  VK_INSTANCE_LAYERS=VK_LAYER_NV_dlssnr:VK_LAYER_NV_present"
}
