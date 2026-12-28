# Copyright 2025-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit git-r3 meson

DESCRIPTION="Vulkan layer for HDR on Wayland compositors with color-management-v1"
HOMEPAGE="https://github.com/Zamundaaa/VK_hdr_layer"
EGIT_REPO_URI="https://github.com/Zamundaaa/VK_hdr_layer.git"

LICENSE="MIT"
SLOT="0"

RDEPEND="
	dev-libs/wayland
	media-libs/vulkan-loader
"
DEPEND="
	${RDEPEND}
	dev-util/vulkan-headers
	media-libs/vkroots
"
BDEPEND="
	dev-util/wayland-scanner
	virtual/pkgconfig
"
