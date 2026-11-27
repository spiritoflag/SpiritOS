#!/usr/bin/env bash
# Build an edition of Spirit OS.
#
#   bash scripts/build-image.sh amd       AMD and Intel graphics
#   bash scripts/build-image.sh nvidia    NVIDIA GTX 16 / RTX and newer
#
# Result: localhost/spirit-os:<edition> in podman's storage.
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
    amd) base=ghcr.io/ublue-os/bazzite ;;
    nvidia) base=ghcr.io/ublue-os/bazzite-nvidia-open ;;
    *) sed -n '2,7p' "$0"; exit 2 ;;
esac
sudo podman image exists "$base:stable" || sudo podman pull "$base:stable"
created="$(sudo podman image inspect --format '{{json .Created}}' "$base:stable" | tr -d '"')"
sudo podman build --pull=never --build-arg "BASE_IMAGE=$base" --build-arg "BASE_CREATED=$created" \
    -t "localhost/spirit-os:$1" .
[[ $1 != amd ]] || sudo podman tag localhost/spirit-os:amd localhost/spirit-os:latest
