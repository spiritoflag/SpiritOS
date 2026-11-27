# Source code of Spirit OS

Spirit OS is free software. This file says where the source code of
everything in the Spirit OS images and installation media can be found.

## Spirit OS itself

Everything Spirit OS adds — build scripts, Setup, Welcome, the theme, the
desktop changes, the update service and tests — is in this repository
([github.com/cptcracksparrow/SpiritOS](https://github.com/cptcracksparrow/SpiritOS)), under
the GNU General Public License, version 3 or later (see `LICENSE`).

The same sources are also inside every installed system, in
`/usr/share/spirit-os/source`, because each Spirit OS rebuilds itself from them
when Bazzite publishes an update.

## Programs Spirit OS changes

Two KDE pieces are rebuilt with small changes (`build_files/compile.sh`):

| Piece | Original | Changes |
|---|---|---|
| `libKF6KIOFileWidgets` (KIO, LGPL) | Fedora's `kf6-kio` source package of the version in the image | `build_files/patch-kio.py`, `build_files/spiritpaths.h` |
| KWin blur effect (GPL) | Fedora's `kwin` source package of the version in the image | `build_files/patch-blur.py` |

The build downloads the exact original sources with `dnf download --source`
and applies the changes in this repository, so the complete corresponding
source is the original package plus these files.

## Programs Spirit OS includes unchanged

| From | What | Source code |
|---|---|---|
| [Bazzite](https://github.com/ublue-os/bazzite) (Universal Blue, Apache-2.0) | The base image: kernel, drivers, firmware, KDE Plasma, gaming tools | [github.com/ublue-os/bazzite](https://github.com/ublue-os/bazzite) and the Fedora / Universal Blue packages below |
| [Fedora Linux](https://fedoraproject.org) | Nearly all packages (`rpm -qa` on the system lists them) | [src.fedoraproject.org](https://src.fedoraproject.org), or on the system: `dnf download --source NAME` |
| [Universal Blue packages](https://github.com/ublue-os/packages) | Bazzite's own packages and kernel modules | [github.com/ublue-os](https://github.com/ublue-os) |
| [Terra](https://terra.fyralabs.com) | Heroic Games Launcher, ProtonPlus, Fluent icon theme | [github.com/terrapkg/packages](https://github.com/terrapkg/packages) |
| [Proton-GE](https://github.com/GloriousEggroll/proton-ge-custom) | Proton for games (`build_files/proton.sh` names the version) | [github.com/GloriousEggroll/proton-ge-custom](https://github.com/GloriousEggroll/proton-ge-custom) |
| [Flathub](https://flathub.org) | Apps installed later, if you choose them | Each app's page on Flathub links its source |

License texts of all included packages are in `/usr/share/licenses` on the
installed system. The NVIDIA edition contains NVIDIA's driver, which is not
free software and is distributed under NVIDIA's own license, as in Bazzite.

## Asking for source code

If you received Spirit OS and cannot get the source code of a program in it
from the places above, open an issue in this repository saying which program
and which Spirit OS version (`bootc status`), and we will provide it.
