# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit linux-mod-r1

DESCRIPTION="Linux hwmon driver exposing the energy counters of AMD Zen CPUs"
HOMEPAGE="https://github.com/arabcian/zenergy"

if [[ ${PV} == 9999 ]]; then
	inherit git-r3
	EGIT_REPO_URI="https://github.com/arabcian/zenergy.git"
else
	# No tags upstream: snapshot of the version set in zenergy.spec.
	COMMIT="2f3c2257fafb443f4ada09618f509f792cad6f9a"
	SRC_URI="https://github.com/arabcian/zenergy/archive/${COMMIT}.tar.gz -> ${P}.gh.tar.gz"
	S="${WORKDIR}/${PN}-${COMMIT}"
	KEYWORDS="~amd64"
fi

LICENSE="GPL-2"
SLOT="0"

CONFIG_CHECK="HWMON X86_MSR"

src_compile() {
	local modlist=( zenergy=kernel/drivers/hwmon )
	local modargs=( KDIR="${KV_OUT_DIR}" )
	linux-mod-r1_src_compile
}
