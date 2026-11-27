#!/usr/bin/env bash
# Creates test/vm-config.toml (bootc-image-builder config) with a local test
# user. Password is random and stored only in that file.
set -euo pipefail
proj="$1"
mkdir -p /root/.ssh "$proj/test"
[[ -f /root/.ssh/vm_test ]] || ssh-keygen -q -t ed25519 -N '' -f /root/.ssh/vm_test
pw="$(openssl rand -base64 12 | tr -d '/+=')"
hash="$(openssl passwd -6 "$pw")"
cat >"$proj/test/vm-config.toml" <<EOF
# Local test VM only. Not used for the published image or ISO.
# Test login: user "tester", password: $pw
[[customizations.user]]
name = "tester"
password = "$hash"
key = "$(cat /root/.ssh/vm_test.pub)"
groups = ["wheel"]

# Nothing grows the disk later, and the Flatpaks alone take about 7 GiB.
[[customizations.filesystem]]
mountpoint = "/"
minsize = "50 GiB"
EOF
echo "config written"
