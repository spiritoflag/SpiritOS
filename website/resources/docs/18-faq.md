---
title: FAQ
section: Help
---

# Frequently asked questions

**Is Spirit OS free?**
Yes. Free to download, use and share, and open source: its own parts are
licensed under the GNU GPL 3.0 or later. See [Source code](source-code).

**Is it Windows?**
No. It is Linux (Fedora, through Bazzite) made to look and work like Windows.
It contains no Microsoft software or artwork.

**Can I run my Windows programs?**
Many of them, through Wine and Proton. See
[Windows programs](windows-programs) for what does and does not work.

**Can I keep Windows?**
Yes. See [Keep Windows (dual boot)](dual-boot).

**Do I need to install drivers?**
No. Everything is included. See [Hardware and drivers](hardware).

**Do I need antivirus software?**
No. The system files are read-only, apps from the Store run in a sandbox, and
Linux is rarely targeted. Be careful with Windows programs from unknown
sources, as you would on Windows.

**How is it different from Bazzite?**
Spirit OS *is* Bazzite underneath — same kernel, drivers, gaming tools and
updates. On top it adds a Windows 11-style desktop, double-click support for
Windows programs, Windows drive letters, its own installer and Welcome app.
If you like the regular KDE or GNOME desktop or need a handheld / Steam Deck
edition, use [Bazzite](https://bazzite.gg) itself.

**Why is there no `apt-get` or `yay`?**
The system is read-only and replaced as one piece on each update; that is why
it cannot break. Use the Store, Homebrew or Distrobox. See
[Install apps](apps).

**Does it collect data?**
Spirit OS itself sends no diagnostic data. Apps you install have their own
policies.

{#languages}
**What languages are available?**
On the first page of Setup you choose one of 21 languages, and the installed
system starts in that language, with its keyboard layout:

English (US and UK), Română, Deutsch, Français, Español, Italiano,
Português (Portugal and Brasil), Nederlands, Polski, Čeština, Magyar, Svenska,
Dansk, Suomi, Norsk bokmål, Türkçe, Ελληνικά, Українська and Български.

| Part | AMD / Intel edition | NVIDIA edition |
|---|---|---|
| Desktop, File Explorer, Settings and KDE apps | All 21 languages | All 21 languages |
| Setup and the first-start questions | All 21 languages | English and Romanian; the other languages see these screens in English |
| Welcome window | All 21 languages | English |
| Firefox | In your language from the start | English at first; add your language in Firefox → Settings → *Language* |

The NVIDIA edition gets the same translations with its next release.

The desktop and KDE apps also speak 45 more languages (66 in all, including
Russian, Japanese, Chinese, Korean, Arabic and Hindi). Switch to one in
Settings → *Region & Language*. Date, time, number and currency formats work
for every language and region, and fonts for Latin, Cyrillic, Greek, Chinese,
Japanese, Korean, Arabic, Hebrew and Indian scripts are included. Steam and
apps from the Store have their own language settings.

**How do I update?**
It happens by itself. See [Updates and rollback](updates).

**Who should I ask for help?**
Spirit OS, not the Bazzite team. See [Troubleshooting](troubleshooting).
