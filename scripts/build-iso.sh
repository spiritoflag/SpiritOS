#!/usr/bin/env bash
# Build the installation medium of an edition (after scripts/build-image.sh).
#
#   bash scripts/build-iso.sh amd|nvidia      -> output/iso/SpiritOS-<edition>.iso
#
# The medium starts Spirit OS itself, straight from the image it installs
# (setup/boot/90spirit-live): "Try Spirit OS" (user spirit, password spirit) or
# Setup. For UEFI computers. Needs podman, mksquashfs, unsquashfs, xorriso, mtools.
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
    amd) name="Spirit OS (AMD / Intel)" label=SPIRIT_AMD ;;
    nvidia) name="Spirit OS (NVIDIA)" label=SPIRIT_NVIDIA ;;
    *) sed -n '2,8p' "$0"; exit 2 ;;
esac
image="localhost/spirit-os:$1"
work="${WORK:-/var/tmp/spirit-iso}/$1"
out="$PWD/output/iso"
rm -rf "$work"
mkdir -p "$work"/{iso/{EFI/BOOT,images,spirit},store,runroot} "$out"
trap 'rm -rf "$work"' EXIT

# 1. Kernel, start-up image and boot loader, from the image itself
podman run --rm --network=none -v "$PWD/setup/boot/90spirit-live:/usr/lib/dracut/modules.d/90spirit-live:ro" \
    -v "$work/iso:/out" "$image" bash -euc "$(cat <<'EOS'
kv="$(ls /usr/lib/modules | head -n 1)"
cp "/usr/lib/modules/$kv/vmlinuz" /out/images/vmlinuz
dracut --quiet --force --no-hostonly --reproducible --kver "$kv" --add spirit-live \
    --omit "ostree bootc" /out/images/initrd.img
lsinitrd /out/images/initrd.img | grep -q usr/bin/spirit-live-root
cp /usr/lib/efi/shim/*/EFI/fedora/shimx64.efi /out/EFI/BOOT/BOOTX64.EFI
cp /usr/lib/efi/shim/*/EFI/fedora/mmx64.efi /out/EFI/BOOT/mmx64.efi
cp /usr/lib/efi/grub2/*/EFI/fedora/grubx64.efi /out/EFI/BOOT/grubx64.efi
# Kernel options the edition needs (the NVIDIA driver, for example).
python3 - >/out/spirit/kargs <<'PY'
import glob, tomllib
args = []
for f in sorted(glob.glob("/usr/lib/bootc/kargs.d/*.toml")):
    with open(f, "rb") as h:
        args += tomllib.load(h).get("kargs", [])
print(" ".join(a for a in args if a.replace("=", "").replace(".", "").replace("_", "").replace("-", "").replace(",", "").isalnum()))
PY
EOS
)"
kargs="$(cat "$work/iso/spirit/kargs")"
rm -f "$work/iso/spirit/kargs"

# 2. The system, as a read-only container store. Kept for next time.
store="${WORK:-/var/tmp/spirit-iso}/$1.squashfs"
id="$(podman image inspect --format '{{.Id}}' "$image")"
if [[ ! -s $store || "$(cat "$store.id" 2>/dev/null)" != "$id" ]]; then
    podman save --format oci-archive -o "$work/image.tar" "$image"
    podman --root "$work/store" --runroot "$work/runroot" --storage-driver overlay load -q -i "$work/image.tar"
    rm -f "$work/image.tar"
    podman --root "$work/store" --runroot "$work/runroot" --storage-driver overlay image exists "$image"
    umount "$work/store/overlay" 2>/dev/null || true
    mksquashfs "$work/store" "$store.part" -comp zstd -Xcompression-level 12 -noappend -quiet
    # (WSL's kernel cannot mount zstd squashfs, so it is read with a program.)
    unsquashfs -ll "$store.part" overlay-images/images.json | grep -q 'images.json'
    sync "$store.part"
    mv -f "$store.part" "$store"
    echo "$id" >"$store.id"
fi
ln "$store" "$work/iso/spirit/store.squashfs"
# The image's layers, top first: the root file system of the medium.
for f in overlay-images/images.json overlay-layers/layers.json; do
    unsquashfs -cat "$store" "$f" >"$work/${f##*/}"
done
python3 - "$work/images.json" "$work/layers.json" "$id" >"$work/iso/spirit/layers" <<'EOF'
import json, sys
images, layers, want = (json.load(open(sys.argv[1])), json.load(open(sys.argv[2])), sys.argv[3])
parent = {l["id"]: l.get("parent") for l in layers}
top = next(i["layer"] for i in images if i["id"] == want)
while top:
    print(top)
    top = parent[top]
EOF
[[ $(wc -l <"$work/iso/spirit/layers") -gt 10 ]]
unsquashfs -ll "$store" "overlay/$(head -n 1 "$work/iso/spirit/layers")/diff" | grep -q diff
podman image inspect --format '{{.Size}}' "$image" >"$work/iso/spirit/bytes"
echo "$image" >"$work/iso/spirit/image"
echo "$name" >"$work/iso/spirit/edition"
cp LICENSE "$work/iso/"

# 3. Boot menu and ISO. Signed by Fedora: shim and GRUB; Secure Boot also needs
# the key of the kernel (see README).
common="root=spiritlive:$label selinux=0 console=tty0 $kargs ${KARGS:-}"
cat >"$work/iso/EFI/BOOT/grub.cfg" <<EOF
set default=0
set timeout=8
set timeout_style=menu
search --no-floppy --set=root --label $label
menuentry "Try Spirit OS without installing" {
    linux /images/vmlinuz $common quiet rhgb spirit.mode=live
    initrd /images/initrd.img
}
menuentry "Install $name" {
    linux /images/vmlinuz $common quiet rhgb spirit.mode=install
    initrd /images/initrd.img
}
menuentry "Install $name (basic graphics)" {
    linux /images/vmlinuz $common nomodeset spirit.mode=install
    initrd /images/initrd.img
}
EOF
mkdir -p "$work/iso/EFI/fedora"
cp "$work/iso/EFI/BOOT/grub.cfg" "$work/iso/EFI/fedora/grub.cfg"
truncate -s 24M "$work/efi.img"
mformat -i "$work/efi.img" -v EFI ::
mmd -i "$work/efi.img" ::/EFI ::/EFI/BOOT ::/EFI/fedora
mcopy -i "$work/efi.img" "$work"/iso/EFI/BOOT/* ::/EFI/BOOT/
mcopy -i "$work/efi.img" "$work/iso/EFI/fedora/grub.cfg" ::/EFI/fedora/
iso="$out/SpiritOS-$1.iso"
xorriso -as mkisofs -quiet -o "$work/new.iso" -iso-level 3 -R -J -joliet-long -V "$label" \
    -partition_offset 16 -append_partition 2 C12A7328-F81F-11D2-BA4B-00A0C93EC93B "$work/efi.img" \
    -appended_part_as_gpt -e --interval:appended_partition_2:all:: -no-emul-boot "$work/iso"
# Written here first: large streams to a Windows drive are fragile.
cp "$work/new.iso" "$iso.part"
mv -f "$iso.part" "$iso" || { echo "could not replace $iso (open in a VM?); the new one is $iso.part" >&2; exit 1; }
(cd "$out" && sha256sum "SpiritOS-$1.iso" >"SpiritOS-$1.iso.sha256")
ls -lh "$iso"
