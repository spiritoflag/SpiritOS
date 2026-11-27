---
title: Updates and rollback
section: System
---

# Updates and rollback

## How updates work

Spirit OS follows **Bazzite**. Every night (and 20 minutes after you switch
on), your computer checks whether Bazzite has a new version. If it does:

1. It downloads the new Bazzite and **checks its signature**, so only genuine
   Universal Blue images are used.
2. It builds Spirit OS again on top of it, at the lowest priority, so you can
   keep working or playing.
3. The new version starts **the next time you restart**. Nothing changes
   while you use the computer.

Kernel, drivers and firmware are exactly Bazzite's. If building Spirit OS
would change them, the update stops and your current version stays.

The update only runs on mains power and when there are 35 GB free.
Apps from the Store (Flatpaks) are updated separately in the background.

## Turn automatic updates on or off

Welcome → **Settings** → *Automatic updates*. You can also choose this at the
first start.

## Update now

In the terminal:

```bash
sudo /usr/libexec/spirit-update --check   # is there a new version?
sudo /usr/libexec/spirit-update           # build it now
ujust update                              # update apps, Homebrew and containers
```

Then restart.

## Go back to the previous version

An update can never leave you without a working system. The previous version
is always kept.

- **At start-up:** in the start menu, choose the second entry (the previous
  version). If the menu does not show, run `ujust configure-grub show` once to
  always show it.
- **From the terminal**, to make the previous version the default:

  ```bash
  sudo bootc rollback
  ```

  Then restart.

To see which versions are on your computer:

```bash
bootc status
```

*The image-based update and rollback system comes from Bazzite and Fedora
Atomic.*

## Don't switch to plain Bazzite by accident

These Bazzite commands replace Spirit OS with plain Bazzite. Don't use them
unless that is what you want:

- `ujust verify-image`
- `ujust toggle-nvk`
- `bazzite-rollback-helper`
- `rpm-ostree rebase …` or `bootc switch …` to a Bazzite image
