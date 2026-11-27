#!/usr/bin/env bash
# Build Spirit OS and turn it into an installer ISO or a VM disk.
#
#   bash scripts/build-disk.sh iso     installer for a USB stick / real PC
#   bash scripts/build-disk.sh qcow2   VM disk without any account in it
#   bash scripts/build-disk.sh test    VM disk that logs in as a local test user
#                                      (run scripts/make-test-user.sh "$PWD" once)
#
# Needs Linux (or WSL2) with podman; runs podman as root because
# bootc-image-builder must read the root container storage.
set -euo pipefail

type="${1:-iso}"
image="localhost/spirit-os:latest"
cd "$(dirname "$0")/.."

case "$type" in
    iso) bib_type=anaconda-iso ;;
    qcow2 | test) bib_type=qcow2 ;;
    *) echo "usage: $0 iso|qcow2|test" >&2; exit 1 ;;
esac

# UPDATE_REF (optional): a container registry where installed systems get updates.
# Without it, updates come from a local file: see scripts/export-local.sh.
build_args=()
[[ -z ${UPDATE_REF:-} ]] || build_args=(--build-arg "IMAGE_REF=${UPDATE_REF%:*}")
sudo podman build --pull=missing "${build_args[@]}" -t "$image" .

config_args=()
out="$PWD/output"
if [[ $type == iso ]]; then
    if [[ -n ${UPDATE_REF:-} ]]; then
        enforce=""
        [[ ! -s build_files/cosign.pub ]] || enforce="--enforce-container-sigpolicy"
        cfg="$(mktemp --suffix=.toml)"
        trap 'rm -f "$cfg"' EXIT
        printf '[customizations.installer.kickstart]\ncontents = """\n%%post --erroronfail\nbootc switch --mutate-in-place --transport registry %s %s\n%%end\n"""\n' \
            "$enforce" "$UPDATE_REF" >"$cfg"
        config_args=(-v "$cfg:/config.toml:ro")
    else
        echo "Updates for systems installed from this ISO: see scripts/export-local.sh" >&2
    fi
fi
if [[ $type == test ]]; then
    # Apart from the publishable disk: this one has a test user and logs in by itself.
    out="$PWD/output/test"
    [[ -f test/vm-config.toml ]] || { echo "run scripts/make-test-user.sh first" >&2; exit 1; }
    image="localhost/spirit-os-test:latest"
    sudo podman build -t "$image" -f test/Containerfile test
    config_args=(-v "$PWD/test/vm-config.toml:/config.toml:ro")
fi

mkdir -p "$out"
sudo podman run --rm --privileged --pull=missing \
    --security-opt label=type:unconfined_t \
    -v "$out:/output" \
    -v /var/lib/containers/storage:/var/lib/containers/storage \
    "${config_args[@]}" \
    quay.io/centos-bootc/bootc-image-builder:latest \
    --type "$bib_type" \
    --rootfs btrfs \
    "$image"

echo "Done: see $out"
