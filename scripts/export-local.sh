#!/usr/bin/env bash
# Save Spirit OS as one local file. Nothing leaves this computer.
#
#   bash scripts/export-local.sh [FOLDER]     default: output/local
#
# On a computer that runs Spirit OS, Bazzite or Fedora Atomic, copy the file to
# a fixed place and use it as the update source:
#   sudo bootc switch --transport oci-archive /var/spirit-os/spirit-os.ociarchive
# Later: replace the file with a newer one, then  sudo bootc upgrade
set -euo pipefail
cd "$(dirname "$0")/.."
dest="${1:-output/local}"
mkdir -p "$dest"
tmp="$dest/.spirit-os.ociarchive.part"
trap 'rm -f "$tmp"' EXIT
sudo podman save --format oci-archive -o "$tmp" localhost/spirit-os:latest
(cd "$dest" && mv .spirit-os.ociarchive.part spirit-os.ociarchive &&
    sha256sum spirit-os.ociarchive >spirit-os.ociarchive.sha256)
ls -lh "$dest"/spirit-os.ociarchive*
