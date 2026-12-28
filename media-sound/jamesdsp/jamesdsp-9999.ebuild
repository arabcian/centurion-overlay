# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit desktop git-r3 qmake-utils xdg

DESCRIPTION="Open-source sound effects for PipeWire and PulseAudio"
HOMEPAGE="https://github.com/Audio4Linux/JDSP4Linux"
EGIT_REPO_URI="https://github.com/Audio4Linux/JDSP4Linux.git"
# LiveprogIDE has the files of this one in its own tree, but still lists it in
# .gitmodules, and git-r3 would try to fetch it.
EGIT_SUBMODULES=( '*' '-src/subprojects/EELEditor/3rdparty/docking-system' )

LICENSE="GPL-3 LGPL-2.1+"
SLOT="0"
# The backend is chosen at build time, USE=-pipewire is for PulseAudio.
IUSE="+pipewire"

DEPEND="
	app-arch/libarchive:=
	dev-cpp/glibmm:2
	dev-libs/glib:2
	dev-qt/qtbase:6=[dbus,gui,network,widgets,X,xml]
	dev-qt/qtsvg:6
	x11-libs/libxcb:=
	pipewire? ( media-video/pipewire:= )
	!pipewire? (
		media-libs/gst-plugins-base:1.0
		media-libs/gstreamer:1.0
		media-libs/libpulse
	)
"
RDEPEND="
	${DEPEND}
	!pipewire? (
		media-libs/gst-plugins-good:1.0
		media-plugins/gst-plugins-pulse:1.0
	)
"
BDEPEND="virtual/pkgconfig"

src_configure() {
	local eqmakeargs=(
		CONFIG$(usex pipewire - +)=USE_PULSEAUDIO
		DEFINES$(usex elibc_musl + -)=NO_CRASH_HANDLER
	)
	eqmake6 JDSP4Linux.pro "${eqmakeargs[@]}"
}

src_install() {
	dobin src/jamesdsp
	newicon -s scalable resources/icons/icon.svg jamesdsp.svg
	make_desktop_entry --eapi9 jamesdsp \
		-n JamesDSP \
		-i jamesdsp \
		-c "AudioVideo;Audio" \
		-e "GenericName=Audio effect processor" \
		-e "Keywords=equalizer;audio;effect;" \
		-e "StartupNotify=false"
	dodoc README.md
}
