"""Disks and partitions for Setup. Every change is checked against the disk as it
is now, so that a list that went stale can never hit the wrong place."""
import json
import os
import pathlib
import re
import subprocess
import uuid

MIN_INSTALL = 64 * 10**9
MIB = 1 << 20
ESP = "c12a7328-f81f-11d2-ba4b-00a0c93ec93b"


def run(*cmd, input=None):
    print("+", *cmd, flush=True)
    return subprocess.run(cmd, input=input, check=True, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout


def size(b):
    return f"{b / 2**30:.1f} GB" if b < 2**40 else f"{b / 2**40:.2f} TB"


def _lsblk(path=None):
    cmd = ["lsblk", "-J", "-b", "-o",
           "NAME,PATH,SIZE,MODEL,TYPE,RO,TRAN,FSTYPE,LABEL,PARTTYPE,PARTTYPENAME,PARTLABEL,PARTN,PTTYPE,MOUNTPOINTS,LOG-SEC"]
    out = subprocess.run(cmd + ([path] if path else []), capture_output=True, text=True).stdout
    devices = json.loads(out or "{}").get("blockdevices", [])
    for dev in devices:
        for c in dev.get("children", []):  # from the kernel: udev may lag behind
            try:
                c["partn"] = int(pathlib.Path("/sys/class/block", c["name"], "partition").read_text())
            except (OSError, ValueError):
                c["partn"] = None
    return devices


NAMES = {"vfat": "FAT32", "exfat": "exFAT", "ext4": "ext4", "btrfs": "Btrfs", "crypto_LUKS": "LUKS"}
SHRINK = ("ntfs", "ext4", "btrfs")  # file systems Setup can make smaller, keeping their files


def _is_media(dev):
    return ((dev.get("label") or "").startswith("SPIRIT_")
            or any(m and m.startswith("/run/initramfs") for m in dev.get("mountpoints") or [])
            or any(_is_media(c) for c in dev.get("children", [])))


def _extents(path):
    """[(number or None for free space, start, size)] in bytes; None without a table."""
    r = subprocess.run(["parted", "-m", "-s", path, "unit", "B", "print", "free"], capture_output=True, text=True,
                       stdin=subprocess.DEVNULL)
    if r.returncode != 0:
        return None
    out = []
    for line in r.stdout.splitlines():
        f = line.rstrip(";").split(":")
        if len(f) >= 4 and f[0].isdigit() and f[1].endswith("B"):
            start, length = int(f[1][:-1]), int(f[3][:-1])
            out.append((None if f[4:5] == ["free"] else int(f[0]), start, length))
    return out


def rows():
    """Everything the list shows, in order: disk, its partitions and free space."""
    out, n = [], 0
    for d in _lsblk():
        if d["type"] != "disk" or d["name"].startswith(("zram", "loop", "sr", "fd", "ram", "nbd")) or d["ro"]:
            continue
        if not d["size"] or _is_media(d):
            continue
        ext = _extents(d["path"])
        gpt = ext is not None and d.get("pttype") == "gpt"
        model = (d.get("model") or "").strip()
        base = {"disk": d["path"], "diskName": f"Disk {n}", "model": model}
        out.append({**base, "kind": "disk", "start": 0, "bytes": d["size"], "name": f"Disk {n}" + (f"  –  {model}" if model else ""),
                    "type": "USB" if d.get("tran") == "usb" else d["path"], "number": 0, "label": "",
                    "install": d["size"] >= MIN_INSTALL, "delete": False, "format": False, "create": False, "shrink": False})
        kids = {c.get("partn"): c for c in d.get("children", []) if c.get("type") == "part"}
        if ext is None:
            out.append({**base, "kind": "empty", "start": 0, "bytes": d["size"], "name": f"Disk {n} Unallocated Space",
                        "type": "", "number": 0, "label": "", "install": d["size"] >= MIN_INSTALL,
                        "delete": False, "format": False, "create": True, "shrink": False})
        for number, start, length in ext or []:
            if number is None:
                if length >= 8 * MIB:
                    out.append({**base, "kind": "free", "start": start, "bytes": length, "name": f"Disk {n} Unallocated Space",
                                "type": "", "number": 0, "label": "", "install": gpt and length >= MIN_INSTALL,
                                "delete": False, "format": False, "create": gpt, "shrink": False})
                continue
            c = kids.get(number, {})
            esp = (c.get("parttype") or "").lower() == ESP
            used = any(c.get("mountpoints") or [])
            label = c.get("label") or c.get("partlabel") or ""
            fs = c.get("fstype") or ""
            kind = "System (EFI)" if esp else (c.get("parttypename") or "Primary")
            out.append({**base, "kind": "part", "start": start, "bytes": length,
                        "name": f"Disk {n} Partition {number}" + (f": {label}" if label else ""),
                        "type": f"{NAMES.get(fs, fs.upper())}, {kind}" if fs and not esp else kind, "number": number, "label": label,
                        "install": gpt and not used and not esp and length >= MIN_INSTALL,
                        "delete": gpt and not used, "format": gpt and not used and not esp, "create": False,
                        "shrink": gpt and not used and not esp and fs in SHRINK and length > MIN_INSTALL})
        n += 1
    for r in out:
        r["size"] = size(r["bytes"])
    return out


KEY = ("disk", "kind", "start", "bytes", "number", "model")


def current(row):
    """The same row on the disk as it is now; an error if anything changed."""
    for r in rows():
        if all(r[k] == row.get(k) for k in KEY):
            return r
    raise RuntimeError("the disk changed; choose again")


def partition_path(disk, number):
    for c in _lsblk(disk)[0].get("children", []):
        if c.get("partn") == number:
            return c["path"]
    raise RuntimeError(f"partition {number} not found on {disk}")


def settle(disk):
    subprocess.run(["partprobe", disk], capture_output=True)
    run("udevadm", "settle")


def delete(row):
    r = current(row)
    if not r["delete"]:
        raise RuntimeError("this partition cannot be deleted")
    run("wipefs", "-a", partition_path(r["disk"], r["number"]))
    run("sgdisk", "-d", str(r["number"]), r["disk"])
    settle(r["disk"])


# The types Setup offers for a partition: id -> (partition type code, mkfs, label length).
TYPES = {
    "ntfs": ("0700", ("mkfs.ntfs", "--quick", "--label"), 32),
    "exfat": ("0700", ("mkfs.exfat", "-L"), 11),
    "fat32": ("0700", ("mkfs.vfat", "-F", "32", "-n"), 11),
    "ext4": ("8300", ("mkfs.ext4", "-q", "-F", "-L"), 16),
    "btrfs": ("8300", ("mkfs.btrfs", "-q", "-f", "-L"), 32),
}


def _make(path, fs, label):
    _, cmd, length = TYPES[fs]
    label = re.sub(r"[^A-Za-z0-9 ._-]" if fs in ("fat32", "exfat") else r"[^\w .-]", "", label)[:length].strip() or "Data"
    run("wipefs", "-a", path)
    run(*cmd, label.upper() if fs == "fat32" else label, path)
    if fs in ("ext4", "btrfs"):  # these keep owners: give it to the first account
        mnt = pathlib.Path("/run/spirit/format")
        mnt.mkdir(parents=True, exist_ok=True)
        run("mount", path, str(mnt))
        try:
            os.chown(mnt, 1000, 1000)
        finally:
            run("umount", str(mnt))


def format(row, fs="ntfs"):
    if fs not in TYPES:
        raise RuntimeError("unknown type")
    r = current(row)
    if not r["format"]:
        raise RuntimeError("this partition cannot be formatted")
    path = partition_path(r["disk"], r["number"])
    _make(path, fs, r["label"])
    run("sgdisk", "-t", f"{r['number']}:{TYPES[fs][0]}", r["disk"])
    settle(r["disk"])


KEEP = 5 * 10**9  # left free inside a partition that is made smaller, for its files


def _windows_says(out):
    """ntfsresize refuses a volume Windows did not close: tell why, in the user's words."""
    low = out.lower()
    if "hibernat" in low or "fast restart" in low or "unclean" in low:
        return "@shrinkWindows"
    if "inconsistent" in low or "chkdsk" in low or "dirty" in low:
        return "@shrinkCheck"
    return out.strip()[-300:]


def _min_bytes(path, fs):
    """The smallest size the file system can take, with its files."""
    if fs == "ntfs":
        r = subprocess.run(["ntfsresize", "--info", "--no-progress-bar", path], capture_output=True, text=True,
                           stdin=subprocess.DEVNULL)
        m = re.search(r"resize at (\d+) bytes", r.stdout)
        if r.returncode != 0 or not m:
            raise RuntimeError(_windows_says(r.stdout + r.stderr))
        return int(m[1])
    if fs == "ext4":
        block = int(re.search(r"Block size:\s*(\d+)", run("dumpe2fs", "-h", path))[1])
        return int(re.search(r"minimum size of the filesystem:\s*(\d+)", run("resize2fs", "-P", path))[1]) * block
    mnt = pathlib.Path("/run/spirit/shrink")
    mnt.mkdir(parents=True, exist_ok=True)
    run("mount", path, str(mnt))
    try:
        return int(run("btrfs", "inspect-internal", "min-dev-size", str(mnt)).split()[0])
    finally:
        run("umount", str(mnt))


def shrink_limit(row):
    """Whole GB that can be freed at the end of a partition, keeping its files and some room."""
    r = current(row)
    if not r["shrink"]:
        raise RuntimeError("this partition cannot be made smaller")
    path = partition_path(r["disk"], r["number"])
    fs = run("lsblk", "-dno", "FSTYPE", path).strip()
    return max(0, (r["bytes"] - _min_bytes(path, fs) - KEEP) // 2**30)


def shrink(row, gib):
    """Makes a partition smaller by gib GB, keeping its files: first the file
    system, then the partition, whose start, type and identity stay the same."""
    r = current(row)
    if not r["shrink"] or gib < 1 or gib > shrink_limit(r):
        raise RuntimeError("@shrinkTooMuch")
    disk, path = r["disk"], partition_path(r["disk"], r["number"])
    fs = run("lsblk", "-dno", "FSTYPE", path).strip()
    ss = _sector(disk)
    new = (r["bytes"] - gib * 2**30) // MIB * MIB
    if fs == "ntfs":
        test = subprocess.run(["ntfsresize", "--no-action", "--no-progress-bar", "-s", str(new), path],
                              capture_output=True, text=True, stdin=subprocess.DEVNULL)
        if test.returncode != 0:
            raise RuntimeError(_windows_says(test.stdout + test.stderr))
        run("ntfsresize", "--no-progress-bar", "-s", str(new), path, input="y\n")
        # ntfsresize leaves the volume marked for a check; Linux would then only
        # read it. The resize succeeded, so the mark goes.
        run("ntfsfix", "-d", path)
    elif fs == "ext4":
        check = subprocess.run(["e2fsck", "-f", "-p", path], capture_output=True, text=True)
        if check.returncode > 1:  # 1: small problems, fixed
            raise RuntimeError("@shrinkCheck")
        run("resize2fs", path, f"{new // 1024}K")
    else:
        mnt = pathlib.Path("/run/spirit/shrink")
        mnt.mkdir(parents=True, exist_ok=True)
        run("mount", path, str(mnt))
        try:
            run("btrfs", "filesystem", "resize", str(new), str(mnt))
        finally:
            run("umount", str(mnt))
    # Only the size changes: sfdisk keeps the fields that are left empty.
    run("sfdisk", "--no-reread", "-N", str(r["number"]), disk, input=f",{new // ss}\n")
    settle(disk)
    if not any(x["disk"] == disk and x["kind"] == "part" and x["number"] == r["number"] and x["start"] == r["start"]
               and x["bytes"] == new for x in rows()):
        raise RuntimeError("the partition did not take its new size")


def _sector(disk):
    return int(run("blockdev", "--getss", disk))


def _region(r):
    """First and last usable sector of free space, aligned to 1 MiB."""
    ss = _sector(r["disk"])
    start = -(-r["start"] // MIB) * MIB
    end = (r["start"] + r["bytes"]) // MIB * MIB
    if r["kind"] == "free":  # the last 33 sectors belong to the partition table
        total = int(run("blockdev", "--getsize64", r["disk"]))
        end = min(end, (total - 34 * ss) // MIB * MIB)
    return start // ss, end // ss - 1, ss


def create(row, gib, fs="ntfs"):
    if fs not in TYPES:
        raise RuntimeError("unknown type")
    r = current(row)
    if not r["create"]:
        raise RuntimeError("nothing can be created here")
    if r["kind"] == "empty":
        run("sgdisk", "-Z", r["disk"])
        run("sgdisk", "-o", r["disk"])
        settle(r["disk"])
        r = next(x for x in rows() if x["disk"] == r["disk"] and x["kind"] == "free")
    first, last, ss = _region(r)
    if gib > 0:
        last = min(last, first + gib * 2**30 // ss - 1)
    if last - first < 64 * MIB // ss:
        raise RuntimeError("too little space")
    guid = str(uuid.uuid4())
    run("sgdisk", "-n", f"0:{first}:{last}", "-t", f"0:{TYPES[fs][0]}", "-c", "0:Data", "-u", f"0:{guid}", r["disk"])
    settle(r["disk"])
    _make(str(pathlib.Path(f"/dev/disk/by-partuuid/{guid}").resolve(strict=True)), fs, "Data")
    settle(r["disk"])


CRYPT = "spirit-root"  # name of the unlocked system partition during Setup


def close_crypt():
    if pathlib.Path("/dev/mapper", CRYPT).exists():
        subprocess.run(["cryptsetup", "close", CRYPT], capture_output=True)


def _encrypt(path, passphrase):
    """LUKS2 on the system partition. The password goes through standard input,
    never the command line. Returns the LUKS UUID and the unlocked device."""
    key = ("--key-file", "-")
    run("cryptsetup", "luksFormat", "--type", "luks2", "--batch-mode", "--label", "Spirit OS",
        "--pbkdf", "argon2id", *key, path, input=passphrase)
    run("cryptsetup", "open", "--allow-discards", *key, path, CRYPT, input=passphrase)
    return run("cryptsetup", "luksUUID", path).strip(), f"/dev/mapper/{CRYPT}"


def prepare_region(row, passphrase=""):
    """Makes and formats the system's partitions: on a whole disk, or inside one
    partition or free space, where nothing else is touched. Returns their paths;
    with a passphrase, "root" is the unlocked device and "luks" its UUID."""
    r = current(row)
    if not r["install"]:
        raise RuntimeError("Spirit OS cannot be installed here")
    disk = r["disk"]
    if r["kind"] in ("disk", "empty"):
        for d in _lsblk(disk):
            # Partitions first, the disk last: wiping the disk's table makes the
            # kernel drop its partitions, so they would be gone when their turn came.
            parts = [*d.get("children", []), d]
            for c in parts:
                for m in c.get("mountpoints") or []:
                    if m:
                        run("umount", m)
            for c in parts:
                if pathlib.Path(c["path"]).exists():
                    run("wipefs", "-a", c["path"])
        # No settling between the two: -o alone also replaces a broken table.
        subprocess.run(["sgdisk", "-Z", disk], capture_output=True)
        run("sgdisk", "-o", disk)
        settle(disk)
        r = next(x for x in rows() if x["disk"] == disk and x["kind"] == "free")
    first, last, ss = _region(r)
    if r["kind"] == "part":
        run("wipefs", "-a", partition_path(disk, r["number"]))
        run("sgdisk", "-d", str(r["number"]), disk)
        settle(disk)
    out, at = {}, first
    for name, length, code in (("EFI-SYSTEM", 600 * MIB, "ef00"), ("boot", 2048 * MIB, "8300"), ("root", 0, "8304")):
        end = at + length // ss - 1 if length else last
        guid = str(uuid.uuid4())
        run("sgdisk", "-n", f"0:{at}:{end}", "-t", f"0:{code}", "-c", f"0:{name}", "-u", f"0:{guid}", disk)
        out[name] = guid
        at = end + 1
    settle(disk)
    paths = {k: str(pathlib.Path(f"/dev/disk/by-partuuid/{g}").resolve(strict=True)) for k, g in out.items()}
    for p in paths.values():
        run("wipefs", "-a", p)
    run("mkfs.vfat", "-F", "32", "-n", "EFI-SYSTEM", paths["EFI-SYSTEM"])
    run("mkfs.ext4", "-q", "-F", "-L", "boot", paths["boot"])
    if passphrase:
        paths["luks"], paths["root"] = _encrypt(paths["root"], passphrase)
    run("mkfs.btrfs", "-q", "-f", "-L", "root", paths["root"])
    run("udevadm", "settle")
    return paths


# --- starting the new system, next to Windows ---

def _efi():
    return pathlib.Path("/sys/firmware/efi/efivars").is_dir()


def _entries():
    """The firmware's boot menu: ({number: line}, [order])."""
    out = subprocess.run(["efibootmgr", "-v"], capture_output=True, text=True).stdout
    entries = {m[1].upper(): m[0] for m in re.finditer(r"(?im)^boot([0-9a-f]{4})\*?\s.*$", out)}
    order = re.search(r"(?im)^bootorder:\s*([0-9a-f,]*)", out)
    return entries, [o.upper() for o in (order[1].split(",") if order and order[1] else [])]


def has_windows():
    """Windows Boot Manager in the firmware's boot menu."""
    return _efi() and any("windows boot manager" in line.lower() for line in _entries()[0].values())


def boot_entry(esp):
    """Puts the new system first in the firmware's boot menu. bootc tries this too,
    but from inside its container it may not reach the firmware's variables, and on
    a disk that also has Windows nothing else would ever start it."""
    if not _efi():
        return
    part = pathlib.Path(esp).resolve()
    number = int(pathlib.Path("/sys/class/block", part.name, "partition").read_text())
    disk = "/dev/" + pathlib.Path("/sys/class/block", part.name).resolve().parent.name
    guid = run("blkid", "-s", "PARTUUID", "-o", "value", str(part)).strip().lower()
    loader = None
    mnt = pathlib.Path("/run/spirit/esp")
    mnt.mkdir(parents=True, exist_ok=True)
    run("mount", "-o", "ro", str(part), str(mnt))
    try:
        for f in ("EFI/fedora/shimx64.efi", "EFI/fedora/grubx64.efi"):
            if (mnt / f).is_file():
                loader = "\\" + f.replace("/", "\\")
                break
    finally:
        run("umount", str(mnt))
    if loader is None:
        raise RuntimeError("the boot loader was not installed")
    entries, order = _entries()
    ours = [n for n, line in entries.items() if guid and guid in line.lower()]
    if not ours:
        run("efibootmgr", "-q", "-c", "-d", disk, "-p", str(number), "-L", "Spirit OS", "-l", loader)
        entries, order = _entries()
        ours = [n for n, line in entries.items() if guid and guid in line.lower()]
    if not ours:
        raise RuntimeError("the computer did not keep the Spirit OS boot entry")
    new = ours[:1] + [o for o in order if o != ours[0]]
    if new != order:
        run("efibootmgr", "-q", "-o", ",".join(new))


# Shown in the boot menu next to Spirit OS when the computer has Windows. The
# search runs at every start, so the entry appears and goes with Windows.
WINDOWS_MENU = """\
# Written by Spirit OS Setup.
if [ "$grub_platform" = "efi" ]; then
  if search --no-floppy --file --set=spirit_windows /EFI/Microsoft/Boot/bootmgfw.efi; then
    menuentry 'Windows' --class windows $menuentry_id_option 'windows' {
      search --no-floppy --file --set=root /EFI/Microsoft/Boot/bootmgfw.efi
      chainloader /EFI/Microsoft/Boot/bootmgfw.efi
    }
    set timeout_style=menu
    set timeout=5
  fi
fi
"""


def windows_menu(boot):
    """Adds Windows to the boot menu (custom.cfg, read by the boot loader's own configuration)."""
    mnt = pathlib.Path("/run/spirit/boot")
    mnt.mkdir(parents=True, exist_ok=True)
    run("mount", boot, str(mnt))
    try:
        grub = mnt / "grub2"
        if not grub.is_dir():
            raise RuntimeError("the boot loader configuration was not found")
        (grub / "custom.cfg").write_text(WINDOWS_MENU)
    finally:
        run("umount", str(mnt))
