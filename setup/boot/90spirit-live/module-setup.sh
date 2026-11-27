#!/usr/bin/bash
# shellcheck disable=SC2154  # moddir, initdir, ... are dracut's
# dracut module: starts Spirit OS straight from the installation medium.
# The medium holds the system as a container store (spirit/store.squashfs); its
# layers become the root file system, with the changes kept in memory.
#   root=spiritlive:<label of the medium>

check() { return 255; } # only when asked for

depends() { echo systemd bash; }

installkernel() {
    instmods squashfs isofs overlay loop sr_mod cdrom usb_storage uas \
        xhci_pci xhci_hcd ehci_pci ehci_hcd ohci_pci uhci_hcd sd_mod nvme ahci \
        virtio_blk virtio_scsi virtio_pci mmc_block sdhci_pci vfat
}

install() {
    inst_multiple mount umount losetup blkid sleep cat mkdir readlink seq
    inst_hook cmdline 20 "$moddir/spirit-live-cmdline.sh"
    inst_script "$moddir/spirit-live-root" /usr/bin/spirit-live-root
    inst_simple "$moddir/spirit-live-root.service" "$systemdsystemunitdir/spirit-live-root.service"
    $SYSTEMCTL -q --root "$initdir" add-wants initrd-root-fs.target spirit-live-root.service
}
