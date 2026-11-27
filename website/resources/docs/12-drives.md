---
title: Drives and files
section: Using Spirit OS
---

# Drives and files

## Drive letters

Open **This PC** on the desktop. Like on Windows:

- **C:** is the Windows environment of your Windows programs.
- Every other disk gets **D:**, **E:**, **F:** … and keeps its letter, also
  after a restart.
- USB sticks and external disks get a letter when you plug them in.

Windows programs see the same letters. Linux itself is reachable as **Z:**.

## Your other disks

Partitions of the internal disks are opened automatically at start-up, without
a password:

- NTFS, exFAT and FAT32 (Windows disks) – read and write.
- ext4 and Btrfs (Linux disks).

Not touched: encrypted partitions, recovery partitions and Linux partitions
without a name.

> A Windows disk is **read-only** when Windows is hibernated or uses *Fast
> startup*. Shut Windows down completely (or turn off Fast startup) to write
> to it.

To stop opening internal disks automatically:

```bash
sudo systemctl disable spirit-mount-drives
```

## Where to put games

Put games on **C:**, the system disk, or an **ext4 / Btrfs** partition. On
NTFS or exFAT disks many Proton games fail to start.

## Windows paths

File Explorer's address bar and the terminal understand Windows paths:

```text
C:\Users\you\Documents
D:\Games
%APPDATA%
```
