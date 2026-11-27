---
title: Terminal commands
section: System
---

# Terminal commands

You never *need* the terminal on Spirit OS. These commands are for when you
want to do something faster or more precisely. Open the terminal with
<kbd>Ctrl</kbd> + <kbd>Alt</kbd> + <kbd>T</kbd>, or Start → *Terminal*.

Commands that start with `sudo` ask for your password. Nothing appears while
you type it; press <kbd>Enter</kbd> when done.

## Spirit OS {#spirit}

Made for Spirit OS.

| Command | What it does |
|---|---|
| `spirit-theme toggle` | Switch between light and dark. Also `spirit-theme light` and `spirit-theme dark`. |
| `spirit-welcome` | Open the Welcome window. |
| `spirit-drives` | Update the drive letters (D:, E:, …) now. Normally automatic. |
| `spirit-dlss COMMAND` | **NVIDIA:** run a game with the newest DLSS. In Steam: `spirit-dlss %command%`. |
| `sudo /usr/libexec/spirit-update --check` | Is there a new Bazzite, and so a new Spirit OS? |
| `sudo /usr/libexec/spirit-update` | Build the new Spirit OS now. It starts with the next restart. |
| `sudo /usr/libexec/spirit-update --force` | Build again even if Bazzite has not changed. |
| `systemctl status spirit-update.timer` | When the next automatic check runs. |
| `journalctl -u spirit-update` | What the last updates did. |
| `sudo systemctl disable spirit-mount-drives` | Stop opening internal disks automatically. `enable` turns it back on. |
| `spirit-install` | Start Setup (only on the USB stick). |

## Windows programs: winapp {#winapp}

| Command | What it does |
|---|---|
| `winapp help` | List all winapp commands. |
| `winapp install SETUP.exe` | Run an installer on the shared C: drive. Same as a double-click. |
| `winapp install --isolated SETUP.exe [NAME]` | Give a difficult program its own C: drive. |
| `winapp uninstall [NAME]` | Open "Add or remove programs". |
| `winapp settings [NAME]` | Open Wine settings: Windows version, drives, graphics. |
| `winapp tricks [NAME] VERB…` | Install runtimes, for example `winapp tricks vcrun2022 dotnet48`. |
| `winapp game PROGRAM.exe` | Run a program with Proton, as a game. |
| `winapp list` | List the C: drives. |
| `winapp remove NAME` | Delete an isolated C: drive and its programs. |
| `winapp init` | Create the shared C: drive. Runs by itself when you sign in. |

`NAME` is the name of an isolated C: drive. Without it, the shared drive
(`default`) is used.

Also available: `wine`, `winecfg`, `winetricks`, `protontricks`,
`umu-run` (run a program with Proton outside Steam).

## Updates and versions {#system}

| Command | What it does |
|---|---|
| `bootc status` | Which version is running, which is ready for the next start, and which is kept as a fallback. |
| `sudo bootc rollback` | Go back to the previous version at the next start. |
| `ujust update` | Update apps (Flatpaks), Homebrew and Distrobox containers. |
| `ujust changelogs` | What changed in the latest Bazzite. |
| `ujust clean-system` | Free disk space: remove old images, unused Flatpak runtimes and containers. |
| `fastfetch` | Show system information (version, processor, graphics, memory). |

## Apps {#apps}

### Flatpak (the Store)

| Command | What it does |
|---|---|
| `flatpak search NAME` | Search Flathub. |
| `flatpak install flathub ID` | Install an app, for example `flatpak install flathub org.videolan.VLC`. |
| `flatpak list --app` | List installed apps. |
| `flatpak update` | Update all apps. |
| `flatpak uninstall ID` | Remove an app. |
| `flatpak uninstall --unused` | Remove runtimes no app needs any more. |

### Homebrew – command-line tools

| Command | What it does |
|---|---|
| `brew search NAME` | Search. |
| `brew install NAME` | Install, for example `brew install btop`. |
| `brew upgrade` | Update everything installed with brew. |
| `brew uninstall NAME` | Remove. |

### Distrobox – other Linux distributions

| Command | What it does |
|---|---|
| `distrobox create --name NAME --image IMAGE` | Create a container, for example `--image ubuntu:24.04`, `archlinux`, `fedora`, `debian`. |
| `distrobox enter NAME` | Open a terminal inside it. There you can use `apt`, `pacman`, `yay`, `dnf`… |
| `distrobox-export --app APP` | (inside) Put an app from the container in your Start menu. |
| `distrobox-export --bin /usr/bin/TOOL` | (inside) Make a command usable outside the container. |
| `distrobox list` | List containers. |
| `distrobox stop NAME` | Stop a container. |
| `distrobox rm NAME` | Delete a container. |
| `distrobox upgrade --all` | Update the packages in all containers. |
| `ujust distrobox-new` | Create a container step by step. |

## Gaming {#gaming}

### Launch options and helpers

| Command | What it does |
|---|---|
| `game-performance %command%` | Performance power profile while the game runs. |
| `mangohud %command%` | FPS and system overlay. |
| `gamemoderun %command%` | Feral GameMode (use it *or* game-performance). |
| `spirit-dlss %command%` | NVIDIA: newest DLSS. |
| `gamescope -- %command%` | Run the game in its own compositor (fixed resolution, upscaling, HDR). |
| `steam`, `lutris`, `heroic`, `protonplus` | Open the launchers. |

### ujust gaming commands

| Command | What it does |
|---|---|
| `ujust fix-proton-hang` | A game froze: stop all Wine and Proton processes. |
| `ujust fix-reset-steam` | Reset the Steam folder to a fresh state. Read what it says before confirming. |
| `ujust check-anticheat` | Does this computer meet Easy Anti-Cheat v2's needs? |
| `ujust setup-decky` | Install Decky Loader plugins for Steam Gaming Mode. |
| `ujust get-emudeck` | Install EmuDeck for emulators. |
| `ujust setup-sunshine` | Set up Sunshine to stream your games to other devices. |
| `ujust get-steamcmd` | Install SteamCMD. |
| `ujust install-boxtron` | Play DOS games with DOSBox in Steam. |
| `ujust get-media-app` | Add video and game streaming services to Steam. |
| `ujust get-lsfg` | Set up Lossless Scaling frame generation (needs Lossless Scaling from Steam). |
| `ujust global-fsr4` | AMD RDNA4: upgrade FSR 3.1+ to FSR 4 in all Proton games. |
| `ujust global-fsr4-rdna3` | Same for RDNA3 (only with Proton-GE and similar). |
| `ujust global-dlss` | NVIDIA: update DLSS in all Proton games. |
| `ujust get-protonplus` / `add-protonplus-to-steam` | Install ProtonPlus / add it to Steam Big Picture. |
| `ujust steam-icons` | Manage the Steam game shortcuts on the desktop. |

## ujust – all system tools {#ujust}

`ujust` is the toolbox of **Bazzite**. Everything below comes from Bazzite and
works the same on Spirit OS (except the commands marked ⚠).

| Command | What it does |
|---|---|
| `ujust` | List every command. |
| `ujust pick` | Choose a command from a menu. |

### System

| Command | What it does |
|---|---|
| `ujust bios` | Restart into the firmware (BIOS/UEFI) settings. |
| `ujust bios-info` | Show firmware information. |
| `ujust logs-this-boot` / `logs-last-boot` | Show the system messages of this start / the previous one. |
| `ujust get-logs` | Upload the logs of this and the last start and get links to share when asking for help. |
| `ujust device-info` | Gather information about the computer to share when asking for help. |
| `ujust benchmark` | Run a one-minute benchmark. |
| `ujust check-idle-power-draw` | Measure power use at idle. |
| `ujust check-local-overrides` | Show local changes to system files. |
| `ujust regenerate-grub` | Rebuild the start menu, for example when Windows is missing. |
| `ujust grub-timeout` | How long the start menu waits. |
| `ujust configure-grub` | Hide or always show the start menu. |
| `ujust reisub` | Allow forced restarts with Alt + SysRq + R E I S U B. |
| `ujust toggle-save-panics` | Keep crash messages across restarts. |
| `ujust configure-watchdog` | The watchdog restarts a frozen system (on by default). |
| `ujust configure-snapshots` | Automatic snapshots of your home folder. |
| `ujust configure-beesd` | Deduplication for Btrfs disks. |
| `ujust configure-us-intl-dead-keys` | Windows/Mac-like behavior of the US-International layout. |
| `ujust setup-boot-windows-steam` | Add a "Boot Windows" shortcut to Steam (dual boot). |
| `ujust toggle-user-motd` | Show or hide the tips when the terminal opens. |
| `ujust enroll-secure-boot-key` | Prepare Secure Boot. See [Secure Boot](secure-boot). |
| `ujust setup-luks-tpm-unlock` / `remove-luks-tpm-unlock` | Unlock the encrypted disk with the TPM chip / stop doing so. |

### Network

| Command | What it does |
|---|---|
| `ujust ssh` | Turn remote access with SSH on or off. |
| `ujust tailscale` | Turn Tailscale on or off. |
| `ujust wol` | Wake-on-LAN. |
| `ujust manage-intel-ethernet` | Fix for some Intel network cards. |

### Hardware

| Command | What it does |
|---|---|
| `ujust add-user-to-input-group` | Needed by some controller drivers. |
| `ujust asus` | ASUS ROG tools (asusctl, ROG Control Center). |
| `ujust openrgb` | OpenRGB, for RGB lighting. |
| `ujust install-openrazer` | Drivers for Razer devices. |
| `ujust opentabletdriver` | Drivers for drawing tablets. |
| `ujust install-coolercontrol` | Fan and pump control. |
| `ujust install-displaylink` | DisplayLink docks and adapters. |
| `ujust enable-framework-fan-control` | Framework laptops: fan control. |
| `ujust configure-amd-hdmi21` | Extra HDMI 2.1 features on AMD graphics. |
| `ujust configure-broadcom-wl` | Broadcom Wi-Fi driver (only if your Wi-Fi does not work). |
| `ujust toggle-i915-sleep-fix` | Sleep fix for 7th and 8th generation Intel processors. |
| `ujust toggle-gigabyte-wake-fix` | Stops some Gigabyte boards from waking up by themselves. |
| `ujust manage-pcie-power` | PCIe power management fix. |
| `ujust cec-mode` / `cec-sleep` | HDMI-CEC: control the TV from the computer. |

### Disks

| Command | What it does |
|---|---|
| `ujust automounting` | Automatically open labeled Linux partitions. |
| `ujust disable-automount-all` / `enable-automount-all` | Turn all automatic opening of partitions off / on. |
| `ujust steamos-automount` | SteamOS-style mounting of SD cards. |

### Audio

| Command | What it does |
|---|---|
| `ujust restart-pipewire` | Restart the sound system (when sound stops). |
| `ujust toggle-bt-mic` | Bluetooth headsets: better sound without microphone, or microphone. |
| `ujust setup-virtual-channels` | Virtual Game, Voice, Browser and Music outputs (for OBS). |
| `ujust setup-virtual-surround` | Virtual 7.1 surround for headphones. |

### Apps and development

| Command | What it does |
|---|---|
| `ujust setup-virtualization` | Virtual machines (virt-manager and others). |
| `ujust configure-waydroid` | Android apps with Waydroid. |
| `ujust install-resolve` | DaVinci Resolve. |
| `ujust install-jetbrains-toolbox` | JetBrains Toolbox. |
| `ujust resilio-sync` | Resilio Sync. |
| `ujust cockpit` | Cockpit, a web interface to manage the computer. |
| `ujust bazzite-cli` | A richer terminal experience. |
| `ujust password-feedback` | Show `*` while typing passwords in the terminal. |
| `ujust setup-distrobox-app` | Ready-made app containers. |
| `ujust distrobox-assemble` | Create containers from a list. |

### ⚠ Do not use on Spirit OS

These replace Spirit OS with plain Bazzite:

| Command | Why |
|---|---|
| `ujust verify-image` | Switches to the official Bazzite image. |
| `ujust toggle-nvk` | Switches to a Bazzite image with a different NVIDIA driver. |
| `bazzite-rollback-helper` | Switches to older Bazzite versions. |
| `rpm-ostree rebase …`, `bootc switch …` | Switch to another system image. |

Also not for Spirit OS: `ujust set-default-game-mode`, `set-default-desktop`,
`add-updater-to-steam`, `restore-input-remapper`, `restore-bazzite-breeze-gtk-theme`
and the Decky plugin commands for handheld editions — Spirit OS is a desktop
edition, and the Breeze theme command would undo the Spirit OS look.

## Advanced

| Command | What it does |
|---|---|
| `tuned-adm profile` / `powerprofilesctl` | Show or change the power profile. |
| `scxctl` | Switch the CPU scheduler (sched-ext). Off by default. |
| `rpm-ostree status` | Versions, in more detail. |
| `systemctl status NAME` | Is a service running? |
| `journalctl -b -p err` | Errors since the last start. |
| `sudo dmesg` | Kernel messages (hardware problems). |

`sudo dnf install` and `rpm-ostree install` change the system image and are
**not recommended** on Spirit OS: use the Store, Homebrew or Distrobox.
