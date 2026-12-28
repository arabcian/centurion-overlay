# Copyright 2022-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit cmake git-r3

DESCRIPTION="The power management tool for mobile and desktop Ryzen APUs (arabcian's fork)"
HOMEPAGE="https://github.com/arabcian/RyzenAdj"
EGIT_REPO_URI="https://github.com/arabcian/RyzenAdj.git"

LICENSE="LGPL-3"
SLOT="0"

DEPEND="sys-apps/pciutils"
RDEPEND="${DEPEND}"

src_configure() {
	local CMAKE_BUILD_TYPE="Release"
	cmake_src_configure
}

src_install() {
	dosbin "${BUILD_DIR}"/ryzenadj
	dolib.so "${BUILD_DIR}"/libryzenadj.so
	dodoc README.md
}
