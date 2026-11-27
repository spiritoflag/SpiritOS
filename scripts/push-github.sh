#!/usr/bin/env bash
# Pushes this repository to GitHub with a token given in $GH_TOKEN, without
# saving the token anywhere (no credential store, not in the remote URL).
#   GH_TOKEN=... bash scripts/push-github.sh
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -n ${GH_TOKEN:-} ]] || { echo "GH_TOKEN is empty" >&2; exit 1; }
user="$(git config user.name)"
# shellcheck disable=SC2016  # $GH_TOKEN is read by the helper, not here
git -c credential.helper= \
    -c "credential.helper=!f() { echo username=$user; echo \"password=\$GH_TOKEN\"; }; f" \
    push -u origin main
