# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{12..14} )
inherit flag-o-matic meson-multilib python-single-r1 toolchain-funcs xdg

DESCRIPTION="Vulkan and OpenGL overlay for monitoring FPS, sensors, system load and more"
HOMEPAGE="https://github.com/flightlessmango/MangoHud"

# Bundled and linked statically like upstream does: MangoHud needs exactly these
# versions, none of them is in ::gentoo. Keep in sync with subprojects/*.wrap,
# meson verifies them against the hashes there.
IMGUI_PV="1.91.6"
IMPLOT_PV="0.16"
VULKAN_PV="1.4.346"
SRC_URI="
	https://github.com/flightlessmango/MangoHud/archive/refs/tags/v${PV}.tar.gz
		-> ${P}.tar.gz
	https://github.com/ocornut/imgui/archive/refs/tags/v${IMGUI_PV}.tar.gz
		-> imgui-${IMGUI_PV}.tar.gz
	https://github.com/epezent/implot/archive/refs/tags/v${IMPLOT_PV}.zip
		-> implot-${IMPLOT_PV}.zip
	https://github.com/mesonbuild/wrapdb/releases/download/implot_${IMPLOT_PV}-1/implot_${IMPLOT_PV}-1_patch.zip
	https://github.com/KhronosGroup/Vulkan-Headers/archive/v${VULKAN_PV}.tar.gz
		-> Vulkan-Headers-${VULKAN_PV}.tar.gz
	https://github.com/KhronosGroup/Vulkan-Utility-Libraries/archive/v${VULKAN_PV}.tar.gz
		-> Vulkan-Utility-Libraries-${VULKAN_PV}.tar.gz
"
S="${WORKDIR}/MangoHud-${PV}"

LICENSE="MIT Apache-2.0"
SLOT="0"
KEYWORDS="~amd64"
IUSE="+X +dbus mangoapp mangohudctl mangoplot video_cards_nvidia wayland xnvctrl"
REQUIRED_USE="
	${PYTHON_REQUIRED_USE}
	|| ( X wayland )
	mangoapp? ( X )
	xnvctrl? ( video_cards_nvidia X )
"
# The only test is commented out in upstream's meson.build.
RESTRICT="test"

DEPEND="
	dev-libs/libfmt:=[${MULTILIB_USEDEP}]
	dev-libs/spdlog:=[${MULTILIB_USEDEP}]
	x11-libs/libxkbcommon[${MULTILIB_USEDEP}]
	X? ( x11-libs/libX11[${MULTILIB_USEDEP}] )
	dbus? ( sys-apps/dbus[${MULTILIB_USEDEP}] )
	mangoapp? (
		media-libs/glfw
		media-libs/libglvnd[X]
	)
	video_cards_nvidia? (
		x11-drivers/nvidia-drivers[${MULTILIB_USEDEP}]
		xnvctrl? ( x11-drivers/nvidia-drivers[static-libs] )
	)
	wayland? ( dev-libs/wayland[${MULTILIB_USEDEP}] )
"
RDEPEND="
	${DEPEND}
	media-libs/libglvnd[${MULTILIB_USEDEP}]
	media-libs/vulkan-loader[${MULTILIB_USEDEP}]
	mangoplot? (
		${PYTHON_DEPS}
		$(python_gen_cond_dep '
			dev-python/numpy[${PYTHON_USEDEP}]
			|| (
				dev-python/matplotlib[qt6,${PYTHON_USEDEP}]
				dev-python/matplotlib[gtk3,${PYTHON_USEDEP}]
				dev-python/matplotlib[tk,${PYTHON_USEDEP}]
				dev-python/matplotlib[wxwidgets,${PYTHON_USEDEP}]
			)
		')
	)
"
BDEPEND="
	${PYTHON_DEPS}
	$(python_gen_cond_dep 'dev-python/mako[${PYTHON_USEDEP}]')
	dev-util/glslang
	virtual/pkgconfig
"

src_unpack() {
	unpack ${P}.tar.gz

	# meson takes the subprojects from here instead of downloading them
	mkdir "${S}"/subprojects/packagecache || die
	cd "${S}"/subprojects/packagecache || die
	cp "${DISTDIR}"/imgui-${IMGUI_PV}.tar.gz . || die
	cp "${DISTDIR}"/implot{-${IMPLOT_PV},_${IMPLOT_PV}-1_patch}.zip . || die
	cp "${DISTDIR}"/Vulkan-Headers-${VULKAN_PV}.tar.gz \
		vulkan-headers-${VULKAN_PV}.tar.gz || die
	cp "${DISTDIR}"/Vulkan-Utility-Libraries-${VULKAN_PV}.tar.gz \
		vulkan-utility-libraries-${VULKAN_PV}.tar.gz || die
}

src_configure() {
	# https://github.com/flightlessmango/MangoHud/issues/1240
	tc-ld-is-lld && append-ldflags -Wl,--undefined-version

	multilib-minimal_src_configure
}

multilib_src_configure() {
	local emesonargs=(
		-Dappend_libdir_mangohud=false
		-Dinclude_doc=false
		-Duse_system_spdlog=enabled
		$(meson_feature X with_x11)
		$(meson_feature dbus with_dbus)
		$(meson_feature wayland with_wayland)
		$(meson_feature xnvctrl with_xnvctrl)
		-Dwith_nvml=$(usex video_cards_nvidia enabled disabled)
		# programs, only needed once
		$(meson_native_use_bool mangoapp)
		$(meson_native_use_bool mangohudctl)
		$(meson_native_use_feature mangoplot)
	)
	meson_src_configure
}

multilib_src_install_all() {
	einstalldocs
	docinto examples
	dodoc data/{MangoHud,presets}.conf
	doman data/mangohud.1
	use mangoapp && doman data/mangoapp.1

	insinto /usr/share/icons/hicolor/scalable/apps
	doins data/io.github.flightlessmango.mangohud.svg
	insinto /usr/share/metainfo
	doins data/io.github.flightlessmango.mangohud.metainfo.xml

	use mangoplot && python_fix_shebang "${ED}"/usr/bin/mangoplot
}

pkg_postinst() {
	xdg_pkg_postinst

	if use video_cards_nvidia && ! use xnvctrl; then
		elog "If the GPU load is not shown with an older NVIDIA card, try USE=xnvctrl."
	fi
}
