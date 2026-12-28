# Copyright 2025-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

MULTILIB_COMPAT=( abi_x86_{32,64} )
inherit meson-multilib

DESCRIPTION="Nvidia Reflex Vulkan Layer for DXVK-NVAPI"
HOMEPAGE="https://github.com/jp7677/dxvk-nvapi"

# commits of the submodules in external/ at v${PV}
VULKAN_HEADERS_HASH="d4a196d8c84e032d27f999adcea3075517c1c97f"
NVAPI_HASH="ce6d2a183f9559f717e82b80333966d19edb9c8c"
VKROOTS_HASH="a1ce1dad9a0beff57eaf925116a0e49b5e5e0be3"
SRC_URI="
	https://github.com/jp7677/dxvk-nvapi/archive/refs/tags/v${PV}.tar.gz
		-> ${P}.tar.gz
	https://github.com/KhronosGroup/Vulkan-Headers/archive/${VULKAN_HEADERS_HASH}.tar.gz
		-> ${P}-vulkan-headers.tar.gz
	https://github.com/NVIDIA/nvapi/archive/${NVAPI_HASH}.tar.gz
		-> ${P}-nvapi.tar.gz
	https://github.com/misyltoad/vkroots/archive/${VKROOTS_HASH}.tar.gz
		-> ${P}-vkroots.tar.gz
"
S="${WORKDIR}/dxvk-nvapi-${PV}/layer"

# Vulkan-Headers: Apache-2.0
LICENSE="MIT Apache-2.0"
SLOT="0"
KEYWORDS="-* ~amd64 ~x86"
IUSE="+abi_x86_32"

src_prepare() {
	local external="${S%/layer}/external"
	rmdir "${external}"/{Vulkan-Headers,nvapi,vkroots} || die
	mv "${WORKDIR}"/Vulkan-Headers-${VULKAN_HEADERS_HASH} "${external}"/Vulkan-Headers || die
	mv "${WORKDIR}"/nvapi-${NVAPI_HASH} "${external}"/nvapi || die
	mv "${WORKDIR}"/vkroots-${VKROOTS_HASH} "${external}"/vkroots || die

	default
}

multilib_src_configure() {
	local emesonargs=(
		-Dabsolute_library_path=false
	)

	meson_src_configure
}

multilib_src_install_all() {
	dodoc ../README.md
}

pkg_postinst() {
	elog "For usage see the 'Vulkan Reflex layer' section of"
	elog "${EROOT}/usr/share/doc/${PF}/README.md*"
}
