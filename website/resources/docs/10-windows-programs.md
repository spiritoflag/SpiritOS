---
title: Windows programs
section: Using Spirit OS
---

# Windows programs

Spirit OS runs many Windows programs through **Wine** (for programs) and
**Proton** (for games). They open with a double-click, like on Windows.

## Install a program

1. Download the installer (`.exe` or `.msi`) as you would on Windows.
2. **Double-click** it. The program's own setup wizard appears.
3. When it finishes, the program is in the **Start menu**, like any other app.

Portable programs (a single `.exe`) open the same way. Shortcuts (`.lnk`) work
too.

## Right-click options

Right-click an `.exe` file for:

- **Run as game (Proton)** – for games and DirectX 12 programs. Proton is the
  technology Steam uses to run Windows games.
- **Install on its own C: drive** – gives a difficult program its own,
  separate Windows environment, so it cannot disturb your other programs.

## The C: drive

All Windows programs share one C: drive. It is a folder in your home:
`~/.local/share/winapps/default/drive_c`. In File Explorer, just type `C:\`.
Your other disks are D:, E:, … for Windows programs too, and the Linux system
itself is Z:.

## Missing runtimes

Some programs need extra Microsoft runtimes (Visual C++, .NET…). Install them
with `winapp tricks`:

```bash
winapp tricks vcrun2022          # Visual C++ 2015–2022
winapp tricks dotnet48           # .NET Framework 4.8
winapp tricks corefonts          # standard Windows fonts
```

## Uninstall a program

```bash
winapp uninstall                 # opens "Add or remove programs"
```

All `winapp` commands are listed in [Terminal commands](terminal-commands#winapp).

## What does not work

- Windows **device drivers** (printer tools, RGB software, tuning tools).
- Games with **kernel anti-cheat**.
- Some heavy commercial software, like recent Adobe Creative Cloud apps and
  parts of Microsoft 365. Look for a Linux or web version, or an alternative
  in the Store.

> **Wine is not a sandbox.** A Windows program can read your files, like on
> Windows. Only run programs you trust.

To check whether a program works, search the
[Wine application database](https://appdb.winehq.org).
