#!/usr/bin/env bash
# Build and check on this computer. Nothing is uploaded anywhere.
#
#   guard      stop if secrets are committed or line endings are wrong; shellcheck
#   base       check the base image's signature (needs cosign), pull exactly that image
#   build      build the image
#   rechunk    split it into many small layers, so that updates write less
#   test       run test/image-checks.sh in the result, and its self-test
#   cleanup    delete this script's temporary files
set -euo pipefail
cd "$(dirname "$0")/.."

base_image="${BASE_IMAGE:-ghcr.io/ublue-os/bazzite}"
base_tag="${BASE_TAG:-stable}"
built="localhost/spirit-os:build"
final="localhost/spirit-os:final"
state="/tmp/spirit-ci"
mkdir -p "$state"
chmod 700 "$state"

die() { echo "ERROR: $*" >&2; exit 1; }
podman_() { sudo podman "$@"; }

guard() {
    local f bad=0
    if git rev-parse --git-dir >/dev/null 2>&1; then
        f="$(git ls-files | grep -E '(^|/)(vm-config\.toml|cosign\.key|id_(rsa|ed25519|ecdsa)|\.env|auth\.json)$|\.(qcow2|iso|key|pem)$' || true)"
        [[ -z $f ]] || { echo "must not be committed: $f"; bad=1; }
        # Private keys and crypt(3) password hashes. (The brackets keep these
        # two patterns from matching themselves.)
        f="$(git grep -lE '[-]----BEGIN [A-Z ]*PRIVATE KEY|[$]6[$][A-Za-z0-9./]{8,}[$]' || true)"
        [[ -z $f ]] || { echo "looks like a secret: $f"; bad=1; }
    fi
    f="$(grep -rlI $'\r' build_files scripts test Containerfile system_files 2>/dev/null || true)"
    [[ -z $f ]] || { echo "CRLF line endings: $f"; bad=1; }
    shellcheck build_files/*.sh scripts/*.sh test/*.sh || bad=1
    ((bad == 0)) || die "checkout not fit for a build"
}

base() {
    local digest
    digest="$(skopeo inspect --retry-times 3 --format '{{.Digest}}' "docker://$base_image:$base_tag")"
    [[ $digest =~ ^sha256:[0-9a-f]{64}$ ]] || die "no digest for $base_image:$base_tag"
    cosign verify --key scripts/keys/ublue-os.pub "$base_image@$digest" >/dev/null ||
        die "the base image is not signed by its project"
    podman_ pull --quiet "$base_image@$digest"
    # The Containerfile names a tag; make it mean the verified image.
    podman_ tag "$base_image@$digest" "$base_image:$base_tag"
    echo "$digest" >"$state/base-digest"
    echo "base: $base_image@$digest (signature verified)"
}

build() {
    [[ -s $state/base-digest ]] || die "run 'base' first"
    podman_ build --pull=never \
        --build-arg "BASE_IMAGE=$base_image" --build-arg "BASE_TAG=$base_tag" \
        -t "$built" .
}

rechunk() {
    local version
    # shellcheck disable=SC2016  # expanded in the container
    version="$(podman_ run --rm "$built" sh -c '. /usr/lib/os-release; echo "$OSTREE_VERSION"')"
    # rpm-ostree comes from the image itself, so it matches the content.
    podman_ run --rm --privileged --security-opt label=disable \
        -v /var/lib/containers:/var/lib/containers \
        --entrypoint /usr/bin/rpm-ostree "$built" \
        compose build-chunked-oci --bootc --format-version=2 --max-layers=127 \
        -l "org.opencontainers.image.title=Spirit OS" \
        -l "org.opencontainers.image.version=${version:-unknown}" \
        -l "org.opencontainers.image.base.name=$base_image:$base_tag" \
        -l "org.opencontainers.image.base.digest=$(cat "$state/base-digest")" \
        --from "$built" --output "containers-storage:$final"
    podman_ image exists "$final" || die "rechunk produced no image"
    podman_ rmi "$built" >/dev/null
}

test_image() {
    podman_ image exists "$final" || die "run 'rechunk' first"
    podman_ run --rm "$final" bootc container lint --fatal-warnings
    podman_ run --rm -e "SKIP_GROUPS=${SKIP_GROUPS:-}" -v "$PWD:/src:ro" "$final" bash /src/test/image-checks.sh
    podman_ run --rm -v "$PWD:/src:ro" "$final" bash /src/test/image-checks.sh --self-test
}

cleanup() { rm -rf -- "$state"; }

case "${1:-}" in
    guard | base | build | rechunk | cleanup) "$1" ;;
    test) test_image ;;
    *) sed -n '2,9p' "$0"; exit 2 ;;
esac
