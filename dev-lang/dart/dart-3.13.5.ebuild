# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DESCRIPTION="The Dart SDK (official prebuilt binary)"
HOMEPAGE="https://dart.dev https://github.com/dart-lang/sdk"
SRC_URI="
	amd64? (
		https://storage.googleapis.com/dart-archive/channels/stable/release/${PV}/sdk/dartsdk-linux-x64-release.zip
			-> ${P}-amd64.zip
	)
	arm64? (
		https://storage.googleapis.com/dart-archive/channels/stable/release/${PV}/sdk/dartsdk-linux-arm64-release.zip
			-> ${P}-arm64.zip
	)
"

# The zip extracts into a top-level dart-sdk/ directory.
S="${WORKDIR}/dart-sdk"

LICENSE="BSD"
SLOT="0"
KEYWORDS="-* ~amd64 ~arm64"
RESTRICT="strip"

BDEPEND="app-arch/unzip"

QA_PREBUILT="usr/lib/dart/*"

src_install() {
	# not doins, which would drop the executable bits
	dodir /usr/lib/dart
	cp -r . "${ED}/usr/lib/dart/" || die

	dosym ../lib/dart/bin/dart /usr/bin/dart
	dosym ../lib/dart/bin/dartaotruntime /usr/bin/dartaotruntime
}
