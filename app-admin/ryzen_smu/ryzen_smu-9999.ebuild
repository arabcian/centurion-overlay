# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{12..14} )
inherit edo linux-mod-r1 python-single-r1 toolchain-funcs

DESCRIPTION="Kernel driver for AMD Ryzen's System Management Unit, with userspace tools"
HOMEPAGE="https://github.com/arabcian/ryzen_smu"

if [[ ${PV} == 9999 ]]; then
	inherit git-r3
	EGIT_REPO_URI="https://github.com/arabcian/ryzen_smu.git"
	EGIT_BRANCH="main"
else
	# No tags upstream: snapshot of the VERSION set in the Makefile.
	COMMIT="d19aaa39fd871262fcae35fda6d0394f1060de7e"
	SRC_URI="https://github.com/arabcian/ryzen_smu/archive/${COMMIT}.tar.gz -> ${P}.gh.tar.gz"
	S="${WORKDIR}/${PN}-${COMMIT}"
	KEYWORDS="~amd64"
fi

# driver: GPL-2, lib/: GPL-3+
LICENSE="GPL-2 GPL-3+"
SLOT="0"
IUSE="test"
REQUIRED_USE="${PYTHON_REQUIRED_USE}"
RESTRICT="!test? ( test )"

RDEPEND="${PYTHON_DEPS}"
BDEPEND="test? ( ${PYTHON_DEPS} )"

CONFIG_CHECK="PCI"
DOCS=( README.md docs/{ABI_AND_SECURITY,HARDWARE_MATRIX,rsmu_commands}.md )

pkg_setup() {
	linux-mod-r1_pkg_setup
	python-single-r1_pkg_setup
}

src_compile() {
	local modlist=( ryzen_smu )
	local modargs=( KERNEL_BUILD="${KV_OUT_DIR}" )
	linux-mod-r1_src_compile

	edo $(tc-getCC) ${CPPFLAGS} ${CFLAGS} ${LDFLAGS} -pthread -Ilib \
		-o monitor_cpu userspace/monitor_cpu.c lib/libsmu.c -lm
}

src_test() {
	local -x CC=$(tc-getCC)
	edo "${EPYTHON}" -m unittest discover -s tests -v
}

src_install() {
	linux-mod-r1_src_install

	insinto /usr/lib/modules-load.d
	doins "${FILESDIR}"/ryzen_smu.conf

	newbin monitor_cpu ryzen-smu-monitor

	insinto /usr/libexec/${PN}
	doins scripts/*.py

	local script
	for script in cpuid dump_pm_table monitor_cpu read_dump test; do
		newbin - ryzen-smu-${script//_/-} <<-EOF
			#!/bin/sh
			exec "${EPREFIX}/usr/bin/${EPYTHON}" "${EPREFIX}/usr/libexec/${PN}/${script}.py" "\$@"
		EOF
	done
}
