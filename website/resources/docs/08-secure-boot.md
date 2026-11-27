---
title: Secure Boot
section: Installation
---

# Secure Boot

Secure Boot is a firmware setting that only starts signed systems. The Spirit
OS kernel is signed by Universal Blue (the makers of Bazzite), but that key is
not known to your computer yet.

## To start the stick

1. Open the firmware settings (often **F2**, **Del** or **Esc** right after
   switching on).
2. Find **Secure Boot** (usually under *Security* or *Boot*) and set it to
   **Disabled**.
3. Save and restart from the stick.

## Turn it back on after installing

1. In Spirit OS, open the terminal and run:

   ```bash
   ujust enroll-secure-boot-key
   ```

   When it asks for a password, type **`universalblue`** (this is a fixed
   password from Bazzite, only used for this step).
2. Restart. A blue screen (*MOK management*) appears: choose **Enroll MOK** →
   **Continue** → **Yes**, type `universalblue`, then **Reboot**.
3. In the firmware settings, turn **Secure Boot** back on.

*The key and the command come from Bazzite / Universal Blue.*

Games with anti-cheat that require Secure Boot on Windows do not run on Linux
anyway; Secure Boot is about protecting the start-up of your computer.
