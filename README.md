# centurion overlay

A Gentoo overlay for [Centurion](https://github.com/arabcian/centurion): Centurion itself, the
dependencies that the official Gentoo repository (`::gentoo`) does not have in the needed version, and
some gaming and hardware packages.

## Installation

Create `/etc/portage/repos.conf/centurion.conf`:

```ini
[centurion]
location = /var/db/repos/centurion
sync-type = git
sync-uri = https://github.com/arabcian/centurion-overlay.git
auto-sync = yes
# Lower than ::gentoo, which has -1000. Do not leave this out, see "Priority".
priority = -2000
```

Then:

```sh
emaint sync -r centurion
echo '*/*::centurion ~amd64' >> /etc/portage/package.accept_keywords/centurion
emerge --ask sys-power/centurion
```

This installs the latest release. Two live ebuilds build from git instead; they have no keywords, so they need `**`:

| Ebuild | Branch |
| --- | --- |
| `=sys-power/centurion-9999` | `stable`, follows with each release |
| `=sys-power/centurion-dev-9999` | `dev`, where the work happens; replaces `sys-power/centurion` |

```sh
echo '=sys-power/centurion-dev-9999::centurion **' >> /etc/portage/package.accept_keywords/centurion
emerge --ask sys-power/centurion-dev
```

`sys-power/centurion-dev` was called `sys-power/centurion-experimental` before. Portage renames an installed one by
itself ([`profiles/updates`](profiles/updates)); change the old name in `package.accept_keywords` by hand, and run
`etc-update` if `package.use` has it. If `=sys-power/centurion-9999` is in your `package.accept_keywords`,
it still wins over the release; remove that line to get releases.

Some packages, such as `media-gfx/vk-hdr-layer`, also need `~amd64` versions of packages from `::gentoo`. Portage
names them.

## Priority

Only the packages that Centurion depends on take precedence over `::gentoo`. Everything else in this overlay
gives way to it. A repository priority cannot do this alone: it applies to the whole repository, and only
decides between *equal* versions, because a higher version always wins. So two settings work together:

1. **`priority = -2000`** in `repos.conf`. `::gentoo` has -1000, so where both have the same version of a
   package, the one from `::gentoo` is used. Without this line, Portage ranks an overlay above `::gentoo`.
2. **[`profiles/package.mask`](profiles/package.mask)** in this overlay hides the `::gentoo` versions of the
   dependencies of Centurion, and of nothing else:

   | Package | `::gentoo` |
   | --- | --- |
   | `app-admin/ryzen_smu` | too old (0.1.5, Centurion needs 0.1.9); here from [arabcian/ryzen_smu](https://github.com/arabcian/ryzen_smu) |
   | `app-misc/brightnessctl` | missing |
   | `games-util/mangohud` | missing |
   | `gui-apps/wlr-randr` | missing |
   | `sys-kernel/zenergy` | missing |
   | `sys-kernel/zenpower5` | missing |

   The ones that are missing are listed so that this overlay keeps precedence if they get added there.
   This works because `profile-repo-deps` in `metadata/layout.conf` allows `::repository` in that file. It is a
   feature of Portage: `pkgcheck` reports these lines as a `ProfileError`, because pkgcore does not support it.

A package that is not a dependency of Centurion but has a *higher version* here than in `::gentoo` would still
be chosen by Portage. At the moment no such package exists: apart from `ryzen_smu`, only
`sys-power/RyzenAdj` is in both, and here it is a live ebuild without keywords.
To rule it out for good, accept keywords per package instead of using `*/*::centurion`.

To use the version from `::gentoo` for one of the dependencies anyway:

```sh
echo 'app-admin/ryzen_smu::gentoo' >> /etc/portage/package.unmask/centurion
```

Other overlays are not affected by any of this. If, for example, GURU is enabled too and has a higher version
of `games-util/mangohud`, that one is used.

## Packages

**Centurion:** `sys-power/centurion`, `sys-power/centurion-dev`

**Dependencies of Centurion:** the table above

**Hardware:** `sys-apps/corefreq`, `sys-apps/lact`, `sys-power/RyzenAdj` (arabcian's fork, only as 9999),
`dev-python/py3nvml`

**Gaming and graphics:** `app-emulation/dxvk-low-latency`, `app-emulation/dxvk-nvapi`,
`app-emulation/dxvk-nvapi-reflex-layer`, `app-emulation/vkd3d-low-latency`, `app-emulation/wine-cachyos`,
`app-emulation/wine-ge`, `games-util/drstool`, `media-gfx/vk-hdr-layer`, `media-libs/dlssnr`,
`media-libs/openxr-loader` (for `wine-cachyos[vr]`)

**Other:** `dev-lang/dart`, `dev-lang/flutter`, `dev-util/claude-desktop-bin`, `media-sound/jamesdsp`,
`media-sound/spotify-adblock`

## Coming from `ge-wine-local`

This overlay replaces `ge-wine-local`. Remove the old one first (`repos.conf` entry and directory), as the
packages have the same names in both. Some packages were moved or left out:

- `app-emulation/wine-proton`: use the newer one from `::gentoo`
- `sys-power/RyzenAdj-0.17.0`: use 0.19.0 from `::gentoo`
- `app-emulation/mkwineprefix`: use the [Tatsh overlay](https://github.com/Tatsh/tatsh-overlay), which also has
  the dependencies it needs

## Sources and license

Ebuilds that come from [GURU](https://github.com/gentoo/guru) (`brightnessctl`, `corefreq`, `mangohud`,
`openxr-loader`, `wlr-randr`) or from `::gentoo` (the base of the `wine-*` ebuilds) keep their copyright header.
Everything here is distributed under the terms of the GNU General Public License v2, see [`LICENSE`](LICENSE).
