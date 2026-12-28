# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DISTUTILS_USE_PEP517=setuptools
PYTHON_COMPAT=( python3_{12..14} )

inherit distutils-r1

DESCRIPTION="Python 3 bindings for the NVIDIA Management Library"
HOMEPAGE="
	https://github.com/fbcotter/py3nvml
	https://pypi.org/project/py3nvml/
"
SRC_URI="https://github.com/fbcotter/py3nvml/archive/${PV}.tar.gz -> ${P}.gh.tar.gz"

LICENSE="BSD"
SLOT="0"
KEYWORDS="~amd64"
# They need an NVIDIA GPU and its driver.
RESTRICT="test"

RDEPEND="
	dev-python/xmltodict[${PYTHON_USEDEP}]
	x11-drivers/nvidia-drivers
"
