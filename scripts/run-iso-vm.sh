#!/usr/bin/env bash
# Try an installation medium in a VM with an empty disk.
#
#   bash scripts/run-iso-vm.sh amd|nvidia         window on your desktop
#   HEADLESS=1 bash scripts/run-iso-vm.sh amd     no window
#   NOISO=1 ...                                   start the installed disk again
set -euo pipefail
cd "$(dirname "$0")/.."
iso="$PWD/output/iso/SpiritOS-${1:?amd or nvidia}.iso"
vm="${VM_DIR:-$HOME/spirit-os-iso-vm}"
mkdir -p "$vm"
if [[ ${NOISO:-0} != 1 ]]; then
    rm -f "$vm/disk.qcow2"
    qemu-img create -q -f qcow2 "$vm/disk.qcow2" 80G
    cp /usr/share/OVMF/OVMF_VARS_4M.fd "$vm/vars.fd"
fi
cd_args=()
[[ ${NOISO:-0} == 1 ]] || cd_args=(-drive "file=$iso,media=cdrom,readonly=on")
display=(-display gtk)
[[ ${HEADLESS:-0} != 1 ]] || display=(-display none)
exec qemu-system-x86_64 -enable-kvm -cpu host -machine q35 -smp "${CPUS:-8}" -m "${MEM:-6144}" \
    -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
    -drive if=pflash,format=raw,file="$vm/vars.fd" \
    -drive file="$vm/disk.qcow2",if=virtio,cache=unsafe "${cd_args[@]}" \
    -device virtio-vga,xres=1920,yres=1080 -device qemu-xhci -device usb-tablet \
    -nic user,model=virtio-net-pci -serial file:"$vm/serial.log" \
    -monitor unix:"$vm/monitor.sock",server,nowait -qmp unix:"$vm/qmp.sock",server,nowait \
    -name "Spirit OS Setup" "${display[@]}"
