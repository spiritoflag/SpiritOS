#!/usr/bin/python3
"""Spirit OS Setup.

    main.py --install   on the installation medium: language, disk, copy
    main.py --oobe      first start of the new system: region, name, account

Both run as root under cage. --demo shows either one without changing anything.
"""
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import threading
import time
import traceback
import unicodedata

from PyQt6.QtCore import QObject, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
from PyQt6.QtQuick import QQuickWindow  # noqa: F401  gives the window its real type

import disks
from strings import LANGUAGES, TEXT

HERE = pathlib.Path(__file__).resolve().parent
OOBE = "--oobe" in sys.argv
DEMO = "--demo" in sys.argv
MEDIA = pathlib.Path("/run/initramfs/live")
SETUP_JSON = pathlib.Path("/var/lib/spirit-os/setup.json")
DONE = pathlib.Path("/var/lib/spirit-os/oobe-done")


def run(*cmd, input=None, check=True):
    """Runs a program; its input never appears in the log or process list."""
    print("+", *cmd, flush=True)
    return subprocess.run(cmd, input=input, check=check, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout


def keyboards():
    """[(layout, variant, name)] from the system's own keyboard list."""
    out, section = [], ""
    names = {}
    for line in pathlib.Path("/usr/share/X11/xkb/rules/base.lst").read_text(errors="replace").splitlines():
        if line.startswith("!"):
            section = line[1:].strip()
            continue
        parts = line.split(None, 1)
        if len(parts) != 2:
            continue
        if section == "layout" and parts[0] != "custom":
            names[parts[0]] = parts[1]
            out.append((parts[0], "", parts[1]))
        elif section == "variant":
            m = re.match(r"(\S+): (.*)", parts[1])
            if m and m[1] in names:
                out.append((m[1], parts[0], m[2]))
    return sorted(out, key=lambda k: k[2].lower())


def countries():
    """[(code, name, [time zones])]"""
    base = pathlib.Path("/usr/share/zoneinfo")
    names, zones = {}, {}
    for line in (base / "iso3166.tab").read_text().splitlines():
        if line and not line.startswith("#"):
            code, name = line.split("\t")[:2]
            names[code] = name
    for line in (base / "zone.tab").read_text().splitlines():
        if line and not line.startswith("#"):
            code, _, zone = line.split("\t")[:3]
            zones.setdefault(code, []).append(zone)
    return sorted(((c, n, zones[c]) for c, n in names.items() if c in zones), key=lambda x: x[1])


class Backend(QObject):
    langChanged = pyqtSignal()
    disksChanged = pyqtSignal()
    networksChanged = pyqtSignal()
    progressChanged = pyqtSignal()
    _apply = pyqtSignal(object)

    def __init__(self):
        super().__init__()
        self._lang = "en_US"
        self._disks, self._nets = [], []
        self._disk_busy, self._disk_error = False, ""
        self._percent, self._step, self._state, self._error = 0, "", "idle", ""
        self._kb = keyboards()
        self._countries = countries()
        self._apply.connect(lambda f: f())
        if OOBE and SETUP_JSON.exists():
            try:
                self._lang = json.loads(SETUP_JSON.read_text()).get("lang", "en_US")
            except (OSError, ValueError):
                pass
        if self._lang not in {code for code, _, _ in LANGUAGES}:
            self._lang = "en_US"

    # --- texts ---
    @pyqtProperty("QVariantMap", notify=langChanged)
    def t(self):
        return {**TEXT["en"], **TEXT.get(self._lang[:2], {}), **TEXT.get(self._lang, {})}

    @pyqtProperty(str, notify=langChanged)
    def lang(self):
        return self._lang

    @pyqtSlot(str)
    def setLang(self, code):
        if code != self._lang:
            self._lang = code
            self.langChanged.emit()

    @pyqtProperty("QVariantList", constant=True)
    def languages(self):
        return [{"code": c, "name": n, "layout": k} for c, n, k in LANGUAGES]

    @pyqtProperty("QVariantList", constant=True)
    def keyboardList(self):
        return [{"layout": a, "variant": b, "name": n} for a, b, n in self._kb]

    @pyqtProperty("QVariantList", constant=True)
    def countryList(self):
        return [{"code": c, "name": n, "zones": z} for c, n, z in self._countries]

    @pyqtProperty(str, constant=True)
    def country(self):
        return self._lang[3:5]

    @pyqtProperty(str, constant=True)
    def layout(self):
        try:
            return json.loads(SETUP_JSON.read_text()).get("layout", "")
        except (OSError, ValueError):
            return ""

    @pyqtProperty(bool, constant=True)
    def oobe(self):
        return OOBE

    @pyqtProperty(str, constant=True)
    def edition(self):
        try:
            return (MEDIA / "spirit/edition").read_text().strip()
        except OSError:
            return "Spirit OS"

    # --- disks ---
    @pyqtProperty("QVariantList", notify=disksChanged)
    def disks(self):
        return self._disks

    @pyqtProperty(str, notify=disksChanged)
    def diskError(self):
        return self._disk_error

    @pyqtProperty(bool, notify=disksChanged)
    def diskBusy(self):
        return self._disk_busy

    def _disk_job(self, f, *args):
        """Runs a change to a disk in the background, then reads the disks again."""
        if self._disk_busy:
            return
        self._disk_busy, self._disk_error = True, ""
        self.disksChanged.emit()

        def work():
            error = ""
            try:
                if f is not None:
                    f(*args)
            except subprocess.CalledProcessError as e:
                error = (e.output or str(e)).strip()[-300:]
            except Exception as e:  # shown to the user
                traceback.print_exc()
                error = str(e)
            if error.startswith("@"):  # a text of ours, in the user's language
                error = self.t.get(error[1:], error)
            try:
                found = disks.rows()
            except Exception as e:
                traceback.print_exc()
                found, error = [], error or str(e)

            def done():
                self._disks, self._disk_busy, self._disk_error = found, False, error
                self.disksChanged.emit()
            self._apply.emit(done)
        threading.Thread(target=work, daemon=True).start()

    @pyqtSlot()
    def refreshDisks(self):
        self._disk_job(None)

    @pyqtSlot("QVariantMap")
    def deletePartition(self, row):
        self._disk_job(None if DEMO else disks.delete, *([] if DEMO else [row]))

    @pyqtSlot("QVariantMap", str)
    def formatPartition(self, row, fs):
        self._disk_job(None if DEMO else disks.format, *([] if DEMO else [row, fs]))

    @pyqtSlot("QVariantMap", int, str)
    def createPartition(self, row, gib, fs):
        self._disk_job(None if DEMO else disks.create, *([] if DEMO else [row, gib, fs]))

    @pyqtSlot("QVariantMap", result="QVariantMap")
    def shrinkLimit(self, row):
        """{gib: how much can be freed} or {error: why not}. Takes a moment: it reads the file system."""
        if DEMO:
            return {"gib": 120, "error": ""}
        try:
            return {"gib": int(disks.shrink_limit(row)), "error": ""}
        except subprocess.CalledProcessError as e:
            return {"gib": 0, "error": (e.output or str(e)).strip()[-300:]}
        except Exception as e:
            msg = str(e)
            return {"gib": 0, "error": self.t.get(msg[1:], msg) if msg.startswith("@") else msg}

    @pyqtSlot("QVariantMap", int)
    def shrinkPartition(self, row, gib):
        self._disk_job(None if DEMO else disks.shrink, *([] if DEMO else [row, gib]))

    # --- installation ---
    @pyqtProperty(int, notify=progressChanged)
    def percent(self):
        return self._percent

    @pyqtProperty(str, notify=progressChanged)
    def step(self):
        return self._step

    @pyqtProperty(str, notify=progressChanged)
    def state(self):
        return self._state

    @pyqtProperty(str, notify=progressChanged)
    def error(self):
        return self._error

    def report(self, percent=None, step=None, state=None, error=None):
        """May be called from any thread."""
        def f():
            self._percent = self._percent if percent is None else percent
            self._step = self._step if step is None else step
            self._state = self._state if state is None else state
            self._error = self._error if error is None else error
            self.progressChanged.emit()
        self._apply.emit(f)

    @pyqtSlot("QVariantMap", str, str, str)
    def install(self, row, layout, variant, passphrase):
        """passphrase: empty, or the startup password of an encrypted disk."""
        if self._state == "busy":
            return
        if passphrase and (len(passphrase) < 8 or not re.fullmatch(r"[\x20-\x7e]+", passphrase)):
            self.report(state="error", error="invalid encryption password")
            return
        self._state = "busy"
        self.report(percent=0, step="copying")
        threading.Thread(target=self._guard, args=(self._install, dict(row), layout, variant, passphrase), daemon=True).start()

    def _guard(self, f, *args):
        try:
            f(*args)
        except subprocess.CalledProcessError as e:
            print(e.output, flush=True)
            self.report(state="error", error=(e.output or str(e))[-1500:])
        except Exception as e:  # shown to the user instead of a frozen screen
            traceback.print_exc()
            self.report(state="error", error=str(e))

    def _install(self, row, layout, variant, passphrase=""):
        try:
            self._install_on(row, layout, variant, passphrase)
        finally:
            disks.close_crypt()

    def _install_on(self, row, layout, variant, passphrase):
        if DEMO:
            for p in range(0, 101, 2):
                self.report(percent=p, step="copying" if p < 80 else "finishing")
                time.sleep(0.1)
            self.report(state="done")
            return
        row = disks.current(row)
        if not row["install"]:
            raise RuntimeError("Spirit OS cannot be installed here")
        path = row["disk"]
        target = pathlib.Path("/run/spirit/target")
        temp = pathlib.Path("/run/spirit/temp")
        for p in (target, temp):
            p.mkdir(parents=True, exist_ok=True)
        image = (MEDIA / "spirit/image").read_text().strip()
        total = int((MEDIA / "spirit/bytes").read_text())
        stat = pathlib.Path("/sys/class/block") / pathlib.Path(path).resolve().name / "stat"
        start = int(stat.read_text().split()[6])
        stop = threading.Event()

        def watch():
            while not stop.wait(1):
                written = (int(stat.read_text().split()[6]) - start) * 512
                self.report(percent=min(95, int(95 * written / (total * 4.2))))
        threading.Thread(target=watch, daemon=True).start()
        podman = ["podman", "run", "--rm", "--privileged", "--pid=host", "--network=none",
                  "--security-opt", "label=disable", "--pull=never",
                  "-v", "/dev:/dev", "-v", "/var/lib/containers:/var/lib/containers",
                  "-v", "/usr/lib/containers/storage:/usr/lib/containers/storage:ro"]
        options = ["--skip-fetch-check", "--target-no-signature-verification", "--target-transport", "oci-archive",
                   "--target-imgref", "/var/spirit-os/spirit-os.ociarchive",
                   # The graphical start-up screen (and its password box), not text.
                   "--karg", "rhgb", "--karg", "quiet"]
        try:
            disks.close_crypt()  # left open by an attempt that failed
            parts = disks.prepare_region(row, passphrase)
            root = parts["root"]
            if "luks" in parts:
                # Unlocked at startup, before the system starts (systemd-cryptsetup).
                options += ["--karg", f"rd.luks.uuid={parts['luks']}",
                            "--karg", f"rd.luks.options={parts['luks']}=discard"]
            # The system goes into a subvolume that is the default one, so that
            # large temporary files have room on the disk, outside of it.
            run("mount", root, str(temp))
            try:
                run("btrfs", "subvolume", "create", str(temp / "root"))
                run("btrfs", "subvolume", "set-default", str(temp / "root"))
                run("btrfs", "subvolume", "create", str(temp / "setup"))
                (temp / "setup").chmod(0o1777)
                run("mount", root, str(target))
                (target / "boot").mkdir()
                run("mount", parts["boot"], str(target / "boot"))
                (target / "boot/efi").mkdir()
                run("mount", parts["EFI-SYSTEM"], str(target / "boot/efi"))
                # bootc keeps its temporary files in /var/tmp of the running system.
                run("mount", "--bind", str(temp / "setup"), "/var/tmp")
                run(*podman, "-v", f"{target}:/target", image,
                    "bootc", "install", "to-filesystem", *options, "/target")
            finally:
                subprocess.run(["umount", "/var/tmp"])
                subprocess.run(["umount", "-R", str(target)])
                subprocess.run(["umount", str(temp)])
            # bootc leaves the file system read-only: only a new mount can change it.
            run("mount", "-o", "subvolid=5", root, str(temp))
            try:
                run("btrfs", "subvolume", "delete", "--commit-after", str(temp / "setup"))
            finally:
                run("umount", str(temp))
        finally:
            stop.set()
        self.report(percent=96, step="finishing")
        disks.windows_menu(parts["boot"])
        try:
            disks.boot_entry(parts["EFI-SYSTEM"])
        except Exception:  # the disk still starts from the computer's boot menu (F12 and similar)
            traceback.print_exc()
        self._settings(root, layout, variant)
        self.report(percent=100, state="done")

    def _settings(self, root, layout, variant):
        """Language and keyboard for the first start of the new system."""
        run("udevadm", "settle")
        mnt = pathlib.Path("/run/spirit/target")
        run("mount", root, str(mnt))
        try:
            base = next((mnt / "ostree/deploy").iterdir())
            deploy = next(p for p in (base / "deploy").iterdir() if p.is_dir())
            etc = deploy / "etc"

            def write(target, text, like):
                target.write_text(text)
                try:  # the SELinux label of a neighbor
                    os.setxattr(target, "security.selinux", os.getxattr(like, "security.selinux"))
                except OSError as e:
                    print("label:", e, flush=True)
            write(etc / "locale.conf", f"LANG={self._lang}.UTF-8\n", etc / "os-release" if (etc / "os-release").is_file() else etc / "fstab")
            write(etc / "vconsole.conf", f"XKBLAYOUT={layout}\nXKBVARIANT={variant}\nKEYMAP=us\n", etc / "fstab")
            if disks.has_windows():
                # Windows keeps the computer's clock in local time: so does Spirit OS
                # next to it, or one of the two would always show the wrong hour.
                write(etc / "adjtime", "0.0 0 0.0\n0\nLOCAL\n", etc / "fstab")
            self._copy_networks(etc)
            state = base / "var/lib/spirit-os"
            state.mkdir(parents=True, exist_ok=True)
            (state / "setup.json").write_text(json.dumps({"lang": self._lang, "layout": layout, "variant": variant}))
            for p in (base / "var/lib", state, state / "setup.json"):
                try:
                    os.setxattr(p, "security.selinux", b"system_u:object_r:var_lib_t:s0\0")
                except OSError as e:
                    print("label:", e, flush=True)
        finally:
            run("umount", str(mnt))
        run("sync")

    @staticmethod
    def _copy_networks(etc):
        """Wi-Fi networks joined during Setup: the new system is online at its first start."""
        src = pathlib.Path("/etc/NetworkManager/system-connections")
        dst = etc / "NetworkManager/system-connections"
        files = sorted(src.glob("*.nmconnection")) if src.is_dir() else []
        if not files:
            return
        dst.mkdir(parents=True, exist_ok=True)
        try:
            label = os.getxattr(dst, "security.selinux")
        except OSError:
            label = b"system_u:object_r:NetworkManager_etc_rw_t:s0\0"
        for f in files:
            target = dst / f.name
            shutil.copyfile(f, target)
            os.chmod(target, 0o600)
            os.chown(target, 0, 0)
            try:
                os.setxattr(target, "security.selinux", label)
            except OSError as e:
                print("label:", e, flush=True)
            print("network kept:", f.name, flush=True)

    @pyqtSlot()
    def restart(self):
        if DEMO:
            QGuiApplication.quit()
        else:
            subprocess.Popen(["systemctl", "reboot"])

    @pyqtSlot()
    def shutDown(self):
        if DEMO:
            QGuiApplication.quit()
        else:
            subprocess.Popen(["systemctl", "poweroff"])

    # --- first start: network ---
    @pyqtProperty("QVariantList", notify=networksChanged)
    def networks(self):
        return self._nets

    @pyqtProperty(bool, notify=networksChanged)
    def online(self):
        return any(n.get("active") for n in self._nets)

    @pyqtSlot()
    def refreshNetworks(self):
        def work():
            nets, seen = [], set()
            out = subprocess.run(["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"], capture_output=True, text=True).stdout
            for line in out.splitlines():
                kind, state, name = (re.split(r"(?<!\\):", line, maxsplit=2) + ["", ""])[:3]
                if kind == "ethernet" and state == "connected":
                    nets.append({"name": "Ethernet", "active": True, "locked": False, "signal": 100, "wifi": False})
            out = subprocess.run(["nmcli", "-t", "-f", "IN-USE,SIGNAL,SECURITY,SSID", "device", "wifi", "list", "--rescan", "yes"],
                                 capture_output=True, text=True).stdout
            for line in out.splitlines():
                use, signal, security, ssid = (re.split(r"(?<!\\):", line, maxsplit=3) + [""] * 3)[:4]
                ssid = re.sub(r"\\(.)", r"\1", ssid)
                if ssid and ssid not in seen:
                    seen.add(ssid)
                    nets.append({"name": ssid, "active": use == "*", "locked": bool(security), "signal": int(signal or 0), "wifi": True})

            def f():
                self._nets = nets
                self.networksChanged.emit()
            self._apply.emit(f)
        threading.Thread(target=work, daemon=True).start()

    @pyqtSlot(str, str)
    def connectWifi(self, ssid, password):
        def work():
            self.report(state="busy", error="")
            if DEMO:
                time.sleep(1)
                self.report(state="idle")
                return
            # The password goes through standard input (--ask), not the command line.
            r = subprocess.run(["nmcli", "--ask", "device", "wifi", "connect", ssid],
                               input=password + "\n", text=True, capture_output=True, timeout=60)
            self.report(state="idle", error="" if r.returncode == 0 else "wifi")
            self.refreshNetworks()
        threading.Thread(target=work, daemon=True).start()

    # --- first start: account ---
    @pyqtSlot(str, result=str)
    def loginName(self, full):
        plain = unicodedata.normalize("NFKD", full).encode("ascii", "ignore").decode().lower()
        name = re.sub(r"[^a-z0-9_-]", "", plain.split()[0] if plain.split() else "")
        name = re.sub(r"^[^a-z_]+", "", name)[:31]
        return "" if not name else name

    @pyqtSlot(str, result=bool)
    def nameFree(self, name):
        if not re.fullmatch(r"[a-z_][a-z0-9_-]{0,30}", name):
            return False
        import pwd
        import grp
        for lookup in (pwd.getpwnam, grp.getgrnam):
            try:
                lookup(name)
                return False
            except KeyError:
                pass
        return True

    @pyqtSlot(str, result=bool)
    def hostnameValid(self, name):
        return bool(re.fullmatch(r"[A-Za-z0-9]([A-Za-z0-9-]{0,13}[A-Za-z0-9])?", name)) and not name.isdigit()

    @pyqtSlot("QVariantMap")
    def finishOobe(self, data):
        if self._state == "busy":
            return
        self._state = "busy"
        threading.Thread(target=self._guard, args=(self._oobe, dict(data)), daemon=True).start()

    def _oobe(self, d):
        self.report(step="hi", percent=0)
        if DEMO:
            time.sleep(4)
            self.report(state="done")
            return
        user, zone = d["user"], d["zone"]
        # Checked again here: this part runs as root.
        if not self.nameFree(user) or not self.hostnameValid(d["host"]) or not d["password"]:
            raise RuntimeError("invalid name")
        if zone not in {z for _, _, zs in self._countries for z in zs}:
            raise RuntimeError("invalid time zone")
        if (d["layout"], d["variant"]) not in {(a, b) for a, b, _ in self._kb}:
            raise RuntimeError("invalid keyboard")
        full = re.sub(r"[:\n\r,]", " ", d["full"]).strip()[:60]
        skel = pathlib.Path("/run/spirit-skel")
        shutil.rmtree(skel, ignore_errors=True)
        shutil.copytree("/etc/skel", skel, symlinks=True)
        cfg = skel / ".config"
        cfg.mkdir(exist_ok=True)
        (cfg / "kxkbrc").write_text(f"[Layout]\nUse=true\nLayoutList={d['layout']}\nVariantList={d['variant']}\n")
        (cfg / "plasma-localerc").write_text(
            f"[Formats]\nLANG={self._lang}.UTF-8\n\n[Translations]\nLANGUAGE={self._lang}\n")
        run("hostnamectl", "set-hostname", d["host"])
        run("timedatectl", "set-timezone", zone)
        run("localectl", "set-locale", f"LANG={self._lang}.UTF-8")
        run("localectl", "set-x11-keymap", d["layout"], "", d["variant"])
        self.report(step="apps")
        groups = []
        for g in ("wheel", "gamemode"):
            entry = subprocess.run(["getent", "group", g], capture_output=True, text=True).stdout.strip()
            if not entry:
                continue
            # Groups of the image live in /usr/lib/group, where useradd does not look.
            etc = pathlib.Path("/etc/group")
            if not any(line.startswith(g + ":") for line in etc.read_text().splitlines()):
                with etc.open("a") as f:
                    f.write(entry + "\n")
            groups.append(g)
        run("useradd", "--create-home", "--skel", str(skel), "--comment", full, "--groups", ",".join(groups),
            "--shell", "/bin/bash", user)
        run("chpasswd", input=f"{user}:{d['password']}\n")
        if shutil.which("restorecon"):
            run("restorecon", "-R", f"/var/home/{user}", check=False)
        if not d.get("updates", True):
            run("systemctl", "disable", "--now", "uupd.timer", "spirit-update.timer", check=False)
        if not d.get("location", False):
            run("systemctl", "mask", "geoclue.service", check=False)
        self.report(step="almost")
        DONE.parent.mkdir(parents=True, exist_ok=True)
        DONE.touch()
        shutil.rmtree(skel, ignore_errors=True)
        time.sleep(2)
        self.report(state="done")
        self._apply.emit(lambda: QTimer.singleShot(800, QGuiApplication.quit))


def main():
    app = QGuiApplication(sys.argv)
    app.setDesktopFileName("spirit-oobe" if OOBE else "spirit-setup")
    backend = Backend()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("B", backend)
    engine.rootContext().setContextProperty("wallpaper", QUrl.fromLocalFile(
        next((str(p) for p in (pathlib.Path("/usr/share/wallpapers/SpiritNight/contents/images/3840x2160.jpg"),
                               HERE / "wallpaper.jpg") if p.exists()), "")))
    engine.rootContext().setContextProperty("logo", QUrl.fromLocalFile(str(HERE / "logo.png")))
    engine.load(QUrl.fromLocalFile(str(HERE / "Main.qml")))
    if not engine.rootObjects():
        return 1
    shot = os.environ.get("SPIRIT_SHOT")  # tests: a picture of every page
    if shot:
        window = engine.rootObjects()[0]

        def grab(i=0):
            if i > 8:
                app.quit()
                return
            window.setProperty("page", i)
            QTimer.singleShot(700, lambda: (window.grabWindow().save(f"{shot}-{i}.png"), grab(i + 1)))
        backend.refreshDisks()
        QTimer.singleShot(800, grab)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
