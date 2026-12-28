# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit toolchain-funcs udev

DESCRIPTION="A program to read and control device brightness"
HOMEPAGE="https://github.com/Hummer12007/brightnessctl"
SRC_URI="https://github.com/Hummer12007/brightnessctl/archive/${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="MIT"
SLOT="0"
KEYWORDS="~amd64 ~arm64"
IUSE="systemd +udev"

DEPEND="systemd? ( sys-apps/systemd:= )"
RDEPEND="
	${DEPEND}
	udev? ( virtual/udev )
"
BDEPEND="systemd? ( virtual/pkgconfig )"

PATCHES=(
	"${FILESDIR}"/${PN}-0.5.1-Makefile.patch
)

src_compile() {
	tc-export CC
	use systemd && export ENABLE_SYSTEMD=1
	emake
}

src_install() {
	local myemakeargs=(
		DESTDIR="${D}"
		PREFIX="${EPREFIX}/usr"
		UDEVDIR="${EPREFIX}$(get_udevdir)/rules.d"
		# with systemd-logind the rules (and their groups) are not needed
		INSTALL_UDEV_RULES=$(usex systemd 0 $(usex udev 1 0))
		# never setuid root, which upstream does without udev rules
		MODE=0755
	)
	emake "${myemakeargs[@]}" install
	dodoc README.md
}

pkg_postinst() {
	if use udev && ! use systemd; then
		udev_reload
		elog "Users need to be in the 'video' (screens) and 'input' (keyboard LEDs)"
		elog "groups to change the brightness without root."
	fi
}

pkg_postrm() {
	if use udev && ! use systemd; then
		udev_reload
	fi
}
