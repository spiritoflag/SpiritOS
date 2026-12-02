---
title: Get help and report bugs
section: Help
---

# Get help and report bugs

Stuck, or found something that does not work? There are two places, both free.

## Ask in the forum

The **[Spirit OS forum](https://spirit-os.org/forum)** is the place for
questions: installing, games, Windows programs, hardware, anything. Other users
and the Spirit OS team answer there, and the answers stay for the next person
with the same question.

- Problems installing or using Spirit OS: **Installation & help**
- Games, Steam and launchers: **Gaming**
- Graphics cards, laptops, Wi-Fi, controllers: **Hardware**
- Ideas for Spirit OS: **Ideas & feedback**

A free account is enough; your email is never shown.

## Report a bug

When something is clearly broken in Spirit OS itself — the installer fails, a
Spirit OS app crashes, a setting does not stick — please open an issue on
**[GitHub](https://github.com/spiritoflag/SpiritOS/issues/new/choose)**. The
form asks for everything we need.

Report Spirit OS problems to **us**, not to the Bazzite team: Bazzite does not
support systems built on top of it.

## What to include

A good report gets fixed much faster. Please say:

1. **Which edition** you use: AMD / Intel or NVIDIA.
2. **Your Spirit OS version.** Open the terminal and run:

   ```bash
   bootc status
   ```

3. **What you did**, what you expected, and what happened instead.
4. **Your computer**: processor, graphics card, laptop or desktop. This command
   collects it for you:

   ```bash
   ujust device-info
   ```

5. If the problem is at start-up or with the system, the logs:

   ```bash
   ujust get-logs
   ```

   It prints links you can paste into the forum post or the GitHub issue.

> Before you post, check [Troubleshooting](troubleshooting) and the [FAQ](faq):
> the most common problems are answered there.
