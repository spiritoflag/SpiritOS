---
title: Hardware and drivers
section: System
---

# Hardware and drivers

There is nothing to install. Spirit OS uses **exactly the same kernel, drivers
and firmware as Bazzite**, which puts a lot of work into supporting as much
hardware as possible.

| | |
|---|---|
| **AMD and Intel graphics** | The newest Mesa drivers, with Vulkan and video acceleration. In both editions. |
| **NVIDIA graphics** | NVIDIA's own driver, in the NVIDIA edition. |
| **Controllers** | Xbox (also wireless adapters), PlayStation 4 and 5, Nintendo Switch, 8BitDo, steering wheels and many more. |
| **Wi-Fi and Bluetooth** | Most adapters, including extra drivers Fedora does not ship. |
| **Displays** | HDR and variable refresh rate (FreeSync / G-Sync); DisplayLink with `ujust install-displaylink`. |
| **Laptops** | Power profiles, battery, touchpad gestures; extra tools for ASUS and Framework. |
| **Printers** | Most printers work when you plug them in. Settings → *Printers*. |

## Something does not work?

1. Check that you use the right [edition](requirements) for your graphics.
2. Look for a matching command in [Terminal commands → Hardware](terminal-commands#ujust).
3. Search the [Bazzite documentation](https://docs.bazzite.gg) — the hardware
   is the same, so their guides usually apply to Spirit OS too.
4. Ask for help (see [Troubleshooting](troubleshooting)), with the output of
   `ujust device-info`.

## Laptops with two graphics cards

On laptops with Intel or AMD graphics and an NVIDIA card, use the NVIDIA
edition. To run a program on the NVIDIA card, right-click it in the Start
menu → *Run using discrete graphics card* (when offered).
