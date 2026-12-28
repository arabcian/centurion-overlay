# Copyright 2020-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit linux-mod-r1

DESCRIPTION="Linux hwmon driver for the sensors of AMD Zen 1-5 CPUs"
HOMEPAGE="https://github.com/arabcian/zenpower5"

if [[ ${PV} == 9999 ]]; then
	inherit git-r3
	EGIT_REPO_URI="https://github.com/arabcian/zenpower5.git"
else
	# No tags upstream: snapshot of the VERSION set in the Makefile.
	COMMIT="541c859dd5beac0208886117ea499ac104ebebbe"
	SRC_URI="https://github.com/arabcian/zenpower5/archive/${COMMIT}.tar.gz -> ${P}.gh.tar.gz"
	S="${WORKDIR}/${PN}-${COMMIT}"
	KEYWORDS="~amd64"
fi

LICENSE="GPL-2"
SLOT="0"

# These install the same zenpower.ko.
RDEPEND="
	!sys-kernel/zenpower
	!sys-kernel/zenpower3
"

CONFIG_CHECK="HWMON PCI AMD_NB"

DOCS=( CHANGELOG.md README.md )

src_prepare() {
	default

	# Clang does not know the =3 variant.
	sed -i 's/-Wimplicit-fallthrough=3/-Wimplicit-fallthrough/' Makefile || die
}

src_compile() {
	local modlist=( zenpower=kernel/drivers/hwmon )
	local modargs=( KERNEL_BUILD="${KV_OUT_DIR}" TARGET="${KV_FULL}" )
	linux-mod-r1_src_compile
}

pkg_postinst() {
	linux-mod-r1_pkg_postinst

	elog "The in-kernel k10temp driver binds to the same device. To use zenpower,"
	elog "blacklist k10temp in ${EROOT}/etc/modprobe.d/ or unload it first."
}
