---
title: Create a USB stick
section: Getting started
---

# Create a USB stick

You need a USB stick of **16 GB or more**. Everything on it will be erased.

1. [Download](/#download) the edition for your graphics card.
2. Check the download (optional but recommended): next to each download is its
   SHA-256 checksum. On Windows, open PowerShell in the download folder and run:

   ```powershell
   Get-FileHash .\SpiritOS-amd.iso -Algorithm SHA256
   ```

   The result must match the checksum on the download page exactly.
3. Write the file to the stick **as an image**:

   - **Windows:** [Rufus](https://rufus.ie). Choose the stick and the
     `.iso` file, press *Start*, and when Rufus asks, choose
     **"Write in DD Image mode"**.
   - **Linux / macOS:** [Fedora Media Writer](https://flathub.org/apps/org.fedoraproject.MediaWriter)
     or `dd`.

> Copying the `.iso` file onto the stick like a normal file does **not** work.
> It must be written as an image.

## Start the computer from the stick

1. Plug in the stick and restart the computer.
2. Right after it switches on, press the boot menu key. It is usually one of
   **F12**, **F11**, **F8**, **Esc** or **F10** — the screen often says which.
3. Choose the USB stick (it may be listed as "UEFI: *name of the stick*").

The Spirit OS start menu appears:

| Entry | What it does |
|---|---|
| **Try Spirit OS without installing** | Starts the full desktop from the stick. Nothing on the computer changes. This is the default. |
| **Install Spirit OS** | Starts the installer directly. |
| **Install Spirit OS (basic graphics)** | Use this if the screen stays black with the normal entry. |

If the computer says the stick is not allowed or not signed, see
[Secure Boot](secure-boot).
