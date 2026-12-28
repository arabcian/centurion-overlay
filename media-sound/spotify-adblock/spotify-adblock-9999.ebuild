# Copyright 2023-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

# edition = "2024"
RUST_MIN_VER="1.85.0"
inherit cargo git-r3

DESCRIPTION="Adblocker for Spotify"
HOMEPAGE="https://github.com/abba23/spotify-adblock/"
EGIT_REPO_URI="https://github.com/abba23/spotify-adblock.git"

LICENSE="GPL-3"
# Dependent crate licenses
LICENSE+=" MIT Unicode-3.0"
SLOT="0"

RDEPEND="media-sound/spotify"

src_unpack() {
	git-r3_src_unpack
	cargo_live_src_unpack
}

src_prepare() {
	default
	# assigned here to use get_libdir
	QA_FLAGS_IGNORED="usr/$(get_libdir)/${PN}.so"
}

src_install() {
	newlib.so "$(cargo_target_dir)"/libspotifyadblock.so ${PN}.so

	local spotify="${EPREFIX}/opt/spotify/spotify-client"
	newbin - ${PN} <<-EOF
		#!/bin/sh
		LD_LIBRARY_PATH="${spotify}" \\
		LD_PRELOAD="${EPREFIX}/usr/$(get_libdir)/${PN}.so" \\
		exec "${spotify}/spotify" "\$@"
	EOF

	insinto /etc/${PN}
	doins config.toml
	dodoc README.md
}
