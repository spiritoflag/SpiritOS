---
title: Keep Windows (dual boot)
section: Installation
---

# Keep Windows next to Spirit OS

You can keep Windows and choose which system to start.

## Make room

The easiest way is a **second disk** just for Spirit OS (64 GB or more).

On a single disk, make free space in Windows first:

1. Right-click Start → **Disk Management**.
2. Right-click the Windows partition (C:) → **Shrink Volume**.
3. Shrink it by at least **64 GB** (65 536 MB). More is better for games.
4. Leave the space **unallocated**. Do not create a partition in it.

## Install

In Setup, on **Select location to install Spirit OS**, choose the
**unallocated space** (or the second disk). The page tells you that your
partitions stay as they are.

## Choose the system at start-up

After installing, the computer starts Spirit OS. To start Windows, use the
**boot menu key** of your computer (usually F12, F11, F8 or Esc) right after
switching on, and choose *Windows Boot Manager*. You can also change the
start order in the computer's firmware (UEFI) settings.

If Windows is missing from the Spirit OS start menu, run:

```bash
ujust regenerate-grub
```

## Your Windows drives in Spirit OS

The partitions of Windows show up in **This PC** as D:, E:, … and can be used
by your programs. See [Drives and files](drives).

> **Turn off "Fast startup" in Windows.** Otherwise Windows does not really
> shut down and its drives are read-only in Spirit OS. In Windows: Control
> Panel → Power Options → *Choose what the power buttons do* → untick
> *Turn on fast startup*.
