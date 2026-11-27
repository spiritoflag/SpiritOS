#!/usr/bin/env bash
# Boot output/qcow2/disk.qcow2 in QEMU/KVM (works in WSL2 via WSLg). Every run
# starts from a fresh copy of the built disk.
#
#   bash scripts/run-vm.sh                 # window on your desktop
#   HEADLESS=1 bash scripts/run-vm.sh      # no window; SSH on localhost:2223
#   MEM=8192 CPUS=6 bash scripts/run-vm.sh
#
# Control sockets in the VM folder ($HOME/spirit-os-vm[-headless]): monitor.sock
# (human monitor) and qmp.sock (QMP; input-send-event takes absolute clicks).
# Headless mode starts sshd inside the VM through a systemd credential passed
# by QEMU. The image itself keeps SSH off.
#
# Needs: qemu-system-x86 qemu-system-gui qemu-utils ovmf
set -euo pipefail
cd "$(dirname "$0")/.."

src="${DISK:-output/qcow2/disk.qcow2}"
# Newer test disk, if build-disk.sh keeps it apart from the publishable one.
[[ -n ${DISK:-} || ! output/test/qcow2/disk.qcow2 -nt $src ]] || src=output/test/qcow2/disk.qcow2
[[ -f $src ]] || { echo "build it first: bash scripts/build-disk.sh qcow2" >&2; exit 1; }

if [[ ${HEADLESS:-0} == 1 ]]; then
    vmdir="${VM_DIR:-$HOME/spirit-os-vm-headless}"
    dropin="$(printf '[Unit]\nWants=sshd.service\n' | base64 -w0)"
    mode=(-display none
          -nic "user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:2223-:22"
          -smbios "type=11,value=io.systemd.credential.binary:systemd.unit-dropin.multi-user.target=$dropin")
else
    vmdir="${VM_DIR:-$HOME/spirit-os-vm}"
    mode=(-display gtk -nic "user,model=virtio-net-pci")
fi
mkdir -p "$vmdir"

# Keep the base on the Linux filesystem (much faster than /mnt/c).
base="$(realpath -m "${BASE:-$HOME/spirit-os-base.qcow2}")"
if [[ ! -f $base || $src -nt $base ]]; then
    echo "Copying disk to $base ..."
    cp "$src" "$base"
fi
rm -f "$vmdir/run.qcow2"
qemu-img create -q -f qcow2 -b "$base" -F qcow2 "$vmdir/run.qcow2" 60G
cp /usr/share/OVMF/OVMF_VARS_4M.fd "$vmdir/vars.fd"

accel=(-accel tcg)
[[ -w /dev/kvm ]] && accel=(-enable-kvm -cpu host)

exec qemu-system-x86_64 \
    "${accel[@]}" \
    -machine q35 \
    -smp "${CPUS:-8}" \
    -m "${MEM:-6144}" \
    -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
    -drive if=pflash,format=raw,file="$vmdir/vars.fd" \
    -drive file="$vmdir/run.qcow2",if=virtio \
    -device virtio-vga,xres=1920,yres=1080 \
    -device qemu-xhci -device usb-tablet \
    -monitor unix:"$vmdir/monitor.sock",server,nowait \
    -qmp unix:"$vmdir/qmp.sock",server,nowait \
    -name "Spirit OS" \
    "${mode[@]}"
