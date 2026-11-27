---
title: Install apps
section: Using Spirit OS
---

# Install apps

## The easy way: Welcome and the Store

- **Welcome → Apps** shows popular apps by category (browsers, chat, music,
  office, creative…). Tick, then **Apply**.
- The **Store** (Bazaar, on the taskbar) has thousands more. Search, then
  **Install**.

Both install apps from [Flathub](https://flathub.org), the biggest Linux app
store. Apps from Flathub run in a sandbox, update by themselves and cannot
damage the system.

*Bazaar is the app store that comes with Bazzite.*

## Already installed

Firefox, Steam, Lutris, Heroic Games Launcher, ProtonPlus, File Explorer,
the terminal and the usual system tools.

## Remove an app

In the Store, open the app and press **Remove**, or untick it in
Welcome → Apps.

## For advanced users

Spirit OS does not have `apt-get`, `yay` or `dnf install`: the system itself
is read-only and is replaced as a whole on every update. That is what makes it
so hard to break. Instead there are:

| You want | Use |
|---|---|
| Command-line tools | **Homebrew**: `brew install name` |
| Packages from Ubuntu, Arch, Fedora… | **Distrobox** (see below) |
| A Flatpak from the terminal | `flatpak install flathub name` |

### Distrobox

Distrobox runs another Linux distribution in a container that shares your
home folder, graphics and sound. Programs inside feel native.

```bash
distrobox create --name ubuntu --image ubuntu:24.04
distrobox enter ubuntu
sudo apt install name             # inside the container
distrobox-export --app name       # puts the app in your Start menu
```

For Arch Linux and the AUR (`yay`), use `--image archlinux` and install `yay`
inside the container as you would on Arch.

More in [Terminal commands](terminal-commands#apps).
