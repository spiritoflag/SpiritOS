#!/usr/bin/python3
"""Spirit OS Welcome: first steps, apps to install, quick settings.

    spirit-welcome              open it
    spirit-welcome --autostart  at sign-in, unless the user turned that off
"""
import os
import pathlib
import shutil
import subprocess
import sys
import threading

from PyQt6.QtCore import QFileSystemWatcher, QObject, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication, QIcon
from PyQt6.QtQml import QQmlApplicationEngine
from PyQt6.QtQuick import QQuickWindow

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))  # started with python3 -I
from apps import APPS  # noqa: E402
import i18n  # noqa: E402
CONFIG = pathlib.Path(os.environ.get("XDG_CONFIG_HOME") or pathlib.Path.home() / ".config")
HIDE = CONFIG / "spirit-os/welcome-hidden"
AUTOSTART = CONFIG / "autostart"
LIVE = pathlib.Path("/run/spirit/store/overlay-images").is_dir()


KDEGLOBALS = CONFIG / "kdeglobals"


def kdeglobal(group, key):
    # Plasma keeps the look in ~/.config/kdedefaults (as spirit-theme does).
    env = dict(os.environ, XDG_CONFIG_DIRS=f"{CONFIG}/kdedefaults:{os.environ.get('XDG_CONFIG_DIRS', '/etc/xdg')}")
    return subprocess.run(["kreadconfig6", "--file", "kdeglobals", "--group", group, "--key", key],
                          capture_output=True, text=True, env=env).stdout.strip()


def read_dark():
    """The window color in use decides, like spirit-theme; else the look."""
    rgb = kdeglobal("Colors:Window", "BackgroundNormal").split(",")
    if len(rgb) >= 3 and all(c.strip().isdigit() for c in rgb[:3]):
        return sum(int(c) for c in rgb[:3]) < 384
    return "dark" in kdeglobal("KDE", "LookAndFeelPackage").lower()


def installed():
    out = subprocess.run(["flatpak", "list", "--app", "--columns=application"],
                         capture_output=True, text=True).stdout
    return set(out.split())


class Backend(QObject):
    changed = pyqtSignal()
    _apply = pyqtSignal(object)

    def __init__(self):
        super().__init__()
        self._have = installed()
        self._busy, self._log, self._error = False, "", ""
        self._apply.connect(lambda f: f())
        self._dark = read_dark()
        self._tr = i18n.table()
        self._watch = QFileSystemWatcher([str(p) for p in (CONFIG, CONFIG / "kdedefaults", KDEGLOBALS) if p.exists()])
        self._watch.fileChanged.connect(self._theme_changed)
        self._watch.directoryChanged.connect(self._theme_changed)

    # --- language ---
    @pyqtProperty("QVariantMap", constant=True)
    def tr(self):
        """English text -> text in the language of the account."""
        return self._tr

    # --- apps ---
    @pyqtProperty("QVariantList", notify=changed)
    def categories(self):
        t = self._tr
        return [{"name": t.get(cat, cat), "apps": [{"id": i, "name": n, "text": t.get(d, d), "installed": i in self._have}
                                                   for i, n, d in apps]} for cat, apps in APPS]

    @pyqtProperty(bool, notify=changed)
    def busy(self):
        return self._busy

    @pyqtProperty(str, notify=changed)
    def log(self):
        return self._log

    @pyqtProperty(str, notify=changed)
    def error(self):
        return self._error

    @pyqtSlot("QVariantList", "QVariantList")
    def apply(self, add, remove):
        """Installs and removes Flathub apps; the ids must be ones Welcome offers."""
        known = {i for _, apps in APPS for i, _, _ in apps}
        add = [i for i in add if i in known and i not in self._have]
        remove = [i for i in remove if i in known and i in self._have]
        if self._busy or not (add or remove):
            return
        self._busy, self._error, self._log = True, "", ""
        self.changed.emit()
        threading.Thread(target=self._work, args=(add, remove), daemon=True).start()

    def _say(self, line):
        def f():
            self._log = line
            self.changed.emit()
        self._apply.emit(f)

    def _work(self, add, remove):
        failed = []
        for verb, ids in (("uninstall", remove), ("install", add)):
            for i in ids:
                self._say(f"{verb}:{i}")
                cmd = ["flatpak", verb, "--system", "--noninteractive", "-y"]
                cmd += ["flathub", i] if verb == "install" else [i]
                r = subprocess.run(cmd, capture_output=True, text=True)
                if r.returncode:
                    print(r.stdout, r.stderr, flush=True)
                    failed.append(i)
        have = installed()

        def done():
            self._have, self._busy, self._log = have, False, ""
            self._error = ", ".join(failed)
            self.changed.emit()
        self._apply.emit(done)

    # --- quick settings ---
    @pyqtProperty(bool, notify=changed)
    def dark(self):
        return self._dark

    def _theme_changed(self, *_):
        # Plasma writes kdeglobals anew, which ends the watch on the file itself.
        if KDEGLOBALS.exists() and str(KDEGLOBALS) not in self._watch.files():
            self._watch.addPath(str(KDEGLOBALS))
        dark = read_dark()
        if dark != self._dark:
            self._dark = dark
            self.changed.emit()

    @pyqtSlot(bool)
    def setDark(self, on):
        subprocess.Popen(["spirit-theme", "dark" if on else "light"])

    @pyqtProperty(bool, notify=changed)
    def steamAtLogin(self):
        return (AUTOSTART / "steam.desktop").exists()

    @pyqtSlot(bool)
    def setSteamAtLogin(self, on):
        f = AUTOSTART / "steam.desktop"
        if on:
            AUTOSTART.mkdir(parents=True, exist_ok=True)
            src = pathlib.Path("/usr/share/applications/steam.desktop").read_text()
            f.write_text(src.replace("Exec=steam %U", "Exec=steam -silent %U"))
        else:
            f.unlink(missing_ok=True)
        self.changed.emit()

    @pyqtProperty(bool, notify=changed)
    def updates(self):
        return subprocess.run(["systemctl", "is-enabled", "--quiet", "uupd.timer"]).returncode == 0

    @pyqtSlot(bool)
    def setUpdates(self, on):
        # Asks for the password: this changes the whole computer.
        subprocess.run(["pkexec", "systemctl", "enable" if on else "disable", "--now",
                        "uupd.timer", "spirit-update.timer"])
        self.changed.emit()

    @pyqtProperty(bool, notify=changed)
    def showAtStart(self):
        return not HIDE.exists()

    @pyqtSlot(bool)
    def setShowAtStart(self, on):
        if on:
            HIDE.unlink(missing_ok=True)
        else:
            HIDE.parent.mkdir(parents=True, exist_ok=True)
            HIDE.touch()
        self.changed.emit()

    # --- first steps ---
    @pyqtProperty(bool, constant=True)
    def live(self):
        return LIVE

    @pyqtSlot(str)
    def run(self, what):
        # Started through their menu entries, exactly as from the Start menu.
        entries = {
            "settings": "systemsettings", "update": "io.github.rfrench3.bazzite-updater",
            "store": "io.github.kolunmi.Bazaar", "about": "org.kde.kinfocenter", "steam": "steam",
            "winapps": "winapp-settings", "install": "spirit-install",
        }
        if what == "update" and not LIVE:
            # Spirit OS itself (built again on the newest Bazzite, if there is
            # one; asks for the password); the updater window does the apps.
            subprocess.Popen(["pkexec", "systemctl", "start", "--no-block", "spirit-update.service"],
                             start_new_session=True)
        if what == "pc":
            subprocess.Popen(["dolphin", str(pathlib.Path.home() / "This PC")], start_new_session=True)
            return
        name = entries.get(what)
        if not name:
            return
        for d in ("/usr/share/applications", "/var/lib/flatpak/exports/share/applications"):
            f = pathlib.Path(d) / f"{name}.desktop"
            if f.exists() and shutil.which("gio"):
                subprocess.Popen(["gio", "launch", str(f)], start_new_session=True)
                return
        print("no menu entry:", name, flush=True)


def main():
    if "--autostart" in sys.argv and HIDE.exists():
        return 0
    QQuickWindow.setDefaultAlphaBuffer(True)  # see-through background (glass)
    app = QGuiApplication(sys.argv)
    app.setDesktopFileName("spirit-welcome")
    app.setWindowIcon(QIcon.fromTheme("spirit-os"))
    backend = Backend()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("B", backend)
    engine.rootContext().setContextProperty("logo", QUrl.fromLocalFile("/usr/lib/spirit-os/setup/logo.png"))
    engine.load(QUrl.fromLocalFile(str(HERE / "Main.qml")))
    if not engine.rootObjects():
        return 1
    shot = os.environ.get("SPIRIT_SHOT")  # tests: a picture of every page, then quit
    if shot:
        window = engine.rootObjects()[0]

        def grab(i=0):
            if i > 2:
                app.quit()
                return
            window.setProperty("page", i)
            QTimer.singleShot(600, lambda: (window.grabWindow().save(f"{shot}-{i}.png"), grab(i + 1)))
        QTimer.singleShot(600, grab)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
