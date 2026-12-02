---
title: Troubleshooting
section: Help
---

# Troubleshooting

## The computer does not start from the USB stick

- Was the file written **as an image** (Rufus: *DD Image mode*)? See
  [Create a USB stick](create-usb).
- Turn **Secure Boot** off. See [Secure Boot](secure-boot).
- The computer must start in **UEFI** mode, not "Legacy" or "CSM".
- Try another USB port, preferably directly on the computer.

## The screen stays black

Restart and choose **Install Spirit OS (basic graphics)**. After installing,
check that you use the right [edition](requirements).

## Setup says it cannot install

Nothing more was changed on the disk. Common reasons:

- The disk or space is smaller than **64 GB**.
- The disk uses the old MBR layout. Choose the whole disk, or convert it to
  GPT in Windows first.

## An update causes problems

Restart and choose the **previous version** in the start menu, or run
`sudo bootc rollback` and restart. See [Updates and rollback](updates).

## A game does not start

1. Check it on [ProtonDB](https://www.protondb.com).
2. Steam → right-click the game → *Properties* → *Compatibility* → try
   **Proton Experimental** or **Proton-GE**.
3. Is the game on an NTFS or exFAT disk? Move it to C: or an ext4/Btrfs disk.
4. It froze? Run `ujust fix-proton-hang`.

## A Windows program does not work

- Try **Run as game (Proton)** (right-click the `.exe`).
- Install missing runtimes: `winapp tricks vcrun2022 dotnet48`.
- Try **Install on its own C: drive** (right-click the installer).
- Check the [Wine application database](https://appdb.winehq.org).

## No sound

Check the output device in the volume menu on the taskbar, then run
`ujust restart-pipewire`.

## Wi-Fi does not work

Plug in a cable if you can and run `ujust device-info`. Broadcom adapters may
need `ujust configure-broadcom-wl`.

## Can't write to a Windows disk

Windows is hibernated or uses *Fast startup*. Start Windows, turn off Fast
startup, and shut down. See [Drives and files](drives).

## Asking for help

Collect information first — it makes helping much easier:

```bash
ujust get-logs        # links to this start's and the last start's messages
ujust device-info     # information about your computer
bootc status          # your Spirit OS version
```

Then ask in the [forum](https://spirit-os.org/forum) or report the bug on
GitHub; see [Get help and report bugs](help). Report Spirit OS problems to
**us**, not to the Bazzite team: Bazzite does not support systems built on top
of it.
