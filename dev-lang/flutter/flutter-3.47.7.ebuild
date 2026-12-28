# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit readme.gentoo-r1 shell-completion

DESCRIPTION="Google's UI toolkit for building natively compiled apps"
HOMEPAGE="https://flutter.dev/"
SRC_URI="https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${PV}-stable.tar.xz"

# The tarball extracts into a top-level flutter/ directory.
S="${WORKDIR}/${PN}"

LICENSE="BSD"
SLOT="0"
KEYWORDS="-* ~amd64"
IUSE="examples"
RESTRICT="bindist mirror strip"

QA_PREBUILT="opt/flutter/*"

# src_install replaces the bundled Dart SDK with the system one, and
# bin/cache/flutter_tools.snapshot only loads on the Dart VM it was compiled
# with. Nothing but the flutter command itself fails when these do not match, so
# check dart_sdk_version of ${PV} on every bump (and keep that dart ebuild):
# https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json
#
# acct-group/flutter is also needed at build time for fowners.
DEPEND="acct-group/flutter"
RDEPEND="
	${DEPEND}
	~dev-lang/dart-3.13.5
	app-arch/unzip
	dev-vcs/git
	net-misc/curl
"
BDEPEND="dev-vcs/git"

DOC_CONTENTS="The Flutter SDK is installed in /opt/flutter.

Unlike an ordinary program, the flutter tool writes into its own SDK tree on
every single invocation: it stamps bin/cache/, takes a lock there, downloads
platform artifacts on demand, populates packages/flutter_tools/.dart_tool/,
and runs 'git fetch' in the bundled repository. A read-only tree is therefore
not merely limited, it does not work at all.

That tree is owned by the 'flutter' group and is group-writable. To use
flutter, add yourself to that group and start a new login session:

    gpasswd -a <user> flutter

Note the consequence: every member of the 'flutter' group can modify the SDK
that the other members execute. Add only users you would trust with that.

Do NOT copy /opt/flutter into your home directory as a way around the group.
bin/cache/dart-sdk is a symlink to /usr/lib/dart, so a copy either breaks or
stays bound to the dev-lang/dart that is installed system-wide. The next dart
bump leaves the copy's flutter_tools.snapshot compiled against the previous Dart
VM, and every command then fails with:

    Wrong full snapshot version, expected '<new>' found '<old>'

Only the tree installed by this package is kept in step with dev-lang/dart,
because the ebuild pins the exact Dart version the SDK was built against."

src_prepare() {
	default
	# Drop Windows batch launchers; they are useless on Gentoo.
	find . -iname '*.bat' -delete || die
}

src_compile() {
	# The flutter tool needs a dart-sdk to generate completions. The bundled
	# bin/cache/dart-sdk is still present here (it is only unbundled during
	# src_install), so this works.
	einfo "Building completions"
	"bin/${PN}" bash-completion "${PN}.bash-completion" > /dev/null || die
}

src_install() {
	use examples || { rm -r examples/ || die; }

	# Unbundle the Dart SDK: remove the vendored copy and point the cache at
	# the system dev-lang/dart tree (installed at /usr/lib/dart by this overlay).
	rm -r bin/cache/dart-sdk || die

	newbashcomp "${PN}.bash-completion" "${PN}"
	rm "${PN}.bash-completion" || die

	# dodoc writes into ${ED}, so this belongs in src_install; calling it from
	# src_compile produced no /usr/share/doc entry at all.
	DISABLE_AUTOFORMATTING=1 readme.gentoo_create_doc

	dodir /opt
	mv "${S}" "${ED}/opt/${PN}" || die

	# The flutter tool rewrites its own SDK tree on every run (see
	# DOC_CONTENTS), so the tree has to be writable by its users. Hand it to
	# the 'flutter' group rather than to a single account or to everyone.
	# Ordering matters: this runs before the dart-sdk symlink is created, so
	# neither chown nor chmod can reach /usr/lib/dart through it.
	fowners -R root:flutter "/opt/${PN}"
	fperms -R g+w "/opt/${PN}"
	# setgid on directories, so files created by one group member stay
	# group-owned by 'flutter' and remain writable for the others.
	find "${ED}/opt/${PN}" -type d -exec chmod g+s {} + || die

	# the system Dart SDK installed by dev-lang/dart
	dosym -r /usr/lib/dart "/opt/${PN}/bin/cache/dart-sdk"
	dosym "../${PN}/bin/${PN}" "/opt/bin/${PN}"
}

pkg_postinst() {
	readme.gentoo_print_elog
}
