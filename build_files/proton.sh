#!/usr/bin/env bash
# Proton-GE, the runtime it runs in, and 32-bit DXVK, as part of the image.
# Steam, Lutris, Heroic and `winapp game` find Proton by themselves.
set -euxo pipefail
ver=GE-Proton11-14
sum=047fe613ad000f6fac0b6795350680edc7dd78790ee1a588bb8ff2705317186acbe43736fc7a8dbf8dabc59ed64d8177a35c5f713d0104d25d40c08b318960de
tools=/usr/share/steam/compatibilitytools.d
work="$(mktemp -d -p /var/tmp)"
curl -fL --retry 3 -o "$work/ge.tar.gz" \
    "https://github.com/GloriousEggroll/proton-ge-custom/releases/download/$ver/$ver-x86_64.tar.gz"
sha512sum -c - <<<"$sum  $work/ge.tar.gz"
mkdir -p "$tools"
tar -xzf "$work/ge.tar.gz" -C "$tools" --no-same-owner
ge="$(find "$tools" -mindepth 1 -maxdepth 1 -type d -name "$ver*" | head -n 1)"
[[ -f $ge/toolmanifest.vdf && -x $ge/proton ]]
chmod -R go-w "$ge"

# The runtime that Proton needs, downloaded by umu itself (it checks the hash).
# The last step fails here, because a build machine has no display; that is fine.
home="$work/home"
mkdir -p "$home"
chown -R nobody "$work"
chmod 755 "$work"
setpriv --reuid=nobody --regid=nobody --clear-groups env -i PATH="$PATH" LANG=C.UTF-8 HOME="$home" \
    XDG_DATA_HOME="$home/.local/share" XDG_CACHE_HOME="$home/.cache" GAMEID=umu-default \
    WINEPREFIX="$home/pfx" PROTONPATH="$ge" timeout 900 umu-run wineboot || true
ls -la "$home/.local/share/umu"
rt="$(find "$home/.local/share/umu" -mindepth 1 -maxdepth 1 -type d -name 'steamrt*' | head -n 1)"
[[ -f $rt/mtree.txt.gz ]]
mkdir -p /usr/share/spirit-os/umu
rm -rf "${rt:?}/var"   # scratch space of the failed start
cp -a --no-preserve=ownership "$rt" /usr/share/spirit-os/umu/
chmod -R go-w /usr/share/spirit-os/umu
rm -rf "$work"

# 32-bit Direct3D 8-11 for plain Wine: Fedora has no 32-bit DXVK, Proton has.
# Wine treats a DLL in its own folder as its own only if it is marked as such.
win32=/usr/lib64/wine-wow64/wine/i386-windows
src="$(dirname "$(find "$ge/files" -path '*dxvk*' -name d3d11.dll -path '*i386*' | head -n 1)")"
for dll in d3d8 d3d9 d3d10core d3d11 dxgi; do
    python3 - "$src/$dll.dll" "$win32/dxvk-$dll.dll" <<'EOF'
import sys
data = bytearray(open(sys.argv[1], "rb").read())
start = int.from_bytes(data[0x3c:0x40], "little")
mark = b"Wine builtin DLL\0".ljust(32, b"\0")
assert data[:2] == b"MZ" and start >= 0x40 + len(mark), "no room for the mark"
data[0x40:0x40 + len(mark)] = mark
open(sys.argv[2], "wb").write(data)
EOF
    chmod 0644 "$win32/dxvk-$dll.dll"
    alternatives --install "$win32/$dll.dll" "wine-$dll(x86-32)" "$win32/dxvk-$dll.dll" 5
    alternatives --set "wine-$dll(x86-32)" "$win32/dxvk-$dll.dll"
done
