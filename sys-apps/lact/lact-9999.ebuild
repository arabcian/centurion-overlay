# Copyright 2024-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

LLVM_COMPAT=( {19..22} )
# vergen-gitcl in the upstream Cargo.lock requires Rust 1.96.
RUST_MIN_VER="1.96.0"
inherit cargo desktop git-r3 llvm-r2 systemd xdg

DESCRIPTION="Linux GPU Control Application"
HOMEPAGE="https://github.com/ilya-zlobintsev/LACT"
EGIT_REPO_URI="https://github.com/ilya-zlobintsev/LACT.git"

LICENSE="MIT"
# Dependent crate licenses
LICENSE+="
	Apache-2.0 Apache-2.0-with-LLVM-exceptions BSD CC0-1.0
	CDLA-Permissive-2.0 ISC LGPL-3+ MPL-2.0 Unicode-3.0 ZLIB
"
SLOT="0"
IUSE="gui systemd test video_cards_amdgpu video_cards_intel video_cards_nvidia"
REQUIRED_USE="test? ( gui )"
RESTRICT="!test? ( test )"

COMMON_DEPEND="
	media-libs/libdisplay-info:0/4
	!test? ( x11-libs/libdrm[video_cards_amdgpu?,video_cards_intel?] )
	test? ( x11-libs/libdrm[video_cards_amdgpu,video_cards_intel] )
	gui? (
		>=dev-libs/glib-2.72:2
		gnome-base/gsettings-desktop-schemas
		>=gui-libs/gtk-4.14:4[introspection]
		>=gui-libs/libadwaita-1.5.0:1
		media-libs/fontconfig
		media-libs/freetype
		media-libs/graphene
		x11-libs/cairo
		x11-libs/pango
	)
"
# GameMode profile rules use sudo and busctl on systemd installations.
RDEPEND="
	${COMMON_DEPEND}
	dev-util/clinfo
	dev-util/vulkan-tools
	sys-apps/dbus
	sys-apps/hwdata
	sys-auth/polkit
	systemd? (
		app-admin/sudo
		sys-apps/systemd
	)
"
DEPEND="
	${COMMON_DEPEND}
	test? ( sys-fs/fuse:3 )
"
BDEPEND="
	virtual/pkgconfig
	$(llvm_gen_dep 'llvm-core/clang:${LLVM_SLOT}')
"

QA_FLAGS_IGNORED="usr/bin/lact"

pkg_setup() {
	llvm-r2_pkg_setup
	rust_pkg_setup
}

src_unpack() {
	git-r3_src_unpack
	pushd "${S}" >/dev/null || die
	cargo_live_src_unpack
	popd >/dev/null || die
}

src_prepare() {
	default

	# The daemon connects to the system bus once on startup for Polkit.
	sed -i -e 's/^[[:space:]]*need localmount$/    need localmount dbus/' \
		res/lact-daemon-openrc || die
}

src_configure() {
	local myfeatures=(
		display-info
		$(usev gui lact-gui)
		$(usev video_cards_nvidia nvidia)
	)
	cargo_src_configure --locked --no-default-features
}

src_compile() {
	cargo_src_compile -p lact
}

src_install() {
	cargo_src_install --path lact
	systemd_dounit res/lactd.service
	newinitd res/lact-daemon-openrc lactd

	local app_id=io.github.ilya_zlobintsev.LACT

	insinto /usr/share/polkit-1/actions
	doins "res/${app_id}.policy"

	if use gui; then
		domenu "res/${app_id}.desktop"
		insinto /usr/share/metainfo
		doins "res/${app_id}.metainfo.xml"
		insinto /usr/share/icons/hicolor/512x512/apps
		doins "res/${app_id}.png"
		insinto /usr/share/icons/hicolor/scalable/apps
		doins "res/${app_id}.svg"
	fi
}

src_test() {
	cargo_src_test --workspace
}
