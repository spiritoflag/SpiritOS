"""Every English text of Welcome, in a fixed order: the language modules
(wl_de.py ...) list their translations in this same order."""
from apps import APPS

UI = [
    "Welcome", "Based on Bazzite", "Apps", "Settings", "Show at startup", "Welcome to Spirit OS",
    "You are trying Spirit OS from the USB stick. Nothing on this PC changes until you install it. User: spirit, password: spirit.",
    "Everything is ready: your games, Windows programs and files. Here are a few places to start.",
    "Install Spirit OS", "Put Spirit OS on this PC, next to Windows or instead of it",
    "Install apps", "Browsers, chat, music, office and more, with one click",
    "Store", "Find any other app",
    "Your games; Windows games run through Proton",
    "Windows programs", "Double-click any .exe to install it. Settings here",
    "System update", "Spirit OS, drivers and apps",
    "This PC", "Your drives: C:, D: and the others",
    "Display, sound, network, accounts",
    "About this PC", "Processor, graphics card, memory",
    "Tick what you want, untick what you want removed, then Apply. Apps come from Flathub and need the internet.",
    "will be installed", "will be removed", "installed",
    "Installing %1 …", "Removing %1 …", "Could not change: %1. Check the internet connection.", "Changes: %1",
    "Apply", "Quick settings",
    "Dark mode", "Dark windows, taskbar and Start menu.",
    "Start Steam when I sign in", "Steam opens in the background, ready for your games.",
    "Automatic updates", "New versions download in the background and start with the next restart. Asks for your password.",
]
CATEGORIES = [cat for cat, _ in APPS]
APP_TEXTS = [text for _, apps in APPS for _, _, text in apps]
STRINGS = UI + CATEGORIES + APP_TEXTS
assert len(set(STRINGS)) == len(STRINGS), "every text must be different"
