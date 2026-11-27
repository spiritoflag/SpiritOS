---
title: Encryption
section: Installation
---

# Encrypt the system

On **Ready to install**, tick **Encrypt this drive with a password**. It works
like BitLocker with a start-up password:

- The password is asked for **every time the computer starts**.
- Without it nobody can read your files — not even from another system or
  with the disk in another computer.
- **If you forget it, your files are lost.** There is no way to recover them.

Rules for the password:

- At least 8 characters.
- Only letters, numbers and symbols of a **US English keyboard**. At start-up
  the password is typed with the US layout, whatever your keyboard is. Setup
  uses that layout too, so what you type there is what you type at start-up.

At the very first start the password is asked **twice**, because the system
restarts once to finish setting up the hardware. After that, once per start.

## Unlock automatically with the TPM chip

Computers with a TPM chip (most made since 2016) can unlock the disk by
themselves, like BitLocker does by default. This is less secure: anyone who
has the whole computer can start it. To turn it on or off:

```bash
ujust setup-luks-tpm-unlock
ujust remove-luks-tpm-unlock
```

*These commands come from Bazzite.*
