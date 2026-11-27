#!/usr/bin/env bash
# Runs vm-smoke.sh in the test VM and keeps the log and screenshots. Start the
# VM first, in another terminal:
#
#   HEADLESS=1 bash scripts/run-vm.sh
#   bash test/run-vm-tests.sh [vm-smoke.sh arguments]
#
#   ONLY, STRICT, MAX_LINES, MAX_WAIT    passed on to vm-smoke.sh
#   SSH_WAIT=300 SESSION_WAIT=300 SMOKE_TIMEOUT=2400    seconds
#   OUT=dir                    results (default output/vm-tests/<time>)
#
# Exit: the status of vm-smoke.sh; 4 no SSH, 5 no Plasma session, 6 screenshot
# failed or shows an empty screen although the checks passed.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
key="${KEY:-/root/.ssh/vm_test}"
user="${VM_USER:-tester}" port="${VM_PORT:-2223}"
monitor="${MONITOR:-$HOME/spirit-os-vm-headless/monitor.sock}"
out="${OUT:-$here/../output/vm-tests/$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$out"
shot_dir="$(mktemp -d)"
trap 'rm -rf "$shot_dir"' EXIT

# The VM is new on every boot and only reachable on this machine, so its host
# key is not remembered. Our key is the only one offered.
ssh_opts=(-i "$key" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=5
          -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR
          -o ServerAliveInterval=15 -o ServerAliveCountMax=8)
vm() { ssh "${ssh_opts[@]}" -p "$port" "$user@127.0.0.1" "$@"; }

wait_for() { # <seconds> <command...>
    local end=$((SECONDS + $1))
    shift
    until "$@"; do
        ((SECONDS < end)) || return 1
        sleep 3
    done
}

screenshot() { # <name>: over the QEMU monitor, so it works even if SSH does not
    local ppm="$shot_dir/$1.ppm" png="$out/$1.png"
    [[ -S $monitor ]] || { echo "no QEMU monitor socket: $monitor" >&2; return 1; }
    # QEMU writes the file after it answers; wait for a complete picture.
    python3 -I - "$monitor" "$ppm" "$png" <<'EOF'
import socket, struct, sys, time, zlib
sock, ppm, png = sys.argv[1:4]
s = socket.socket(socket.AF_UNIX)
s.settimeout(20)
s.connect(sock)
def prompt():
    data = b""
    while b"(qemu)" not in data:
        part = s.recv(4096)
        if not part:
            sys.exit("monitor closed the connection")
        data += part
    return data
prompt()
s.sendall(b"sendkey shift\n") # wake the display
prompt()
time.sleep(2)
s.sendall(b"screendump " + ppm.encode() + b"\n")
answer = prompt().decode(errors="replace")
if "rror" in answer:
    sys.exit("screendump: " + answer)
for _ in range(50):
    try:
        raw = open(ppm, "rb").read()
        magic, width, height, depth = raw.split(None, 4)[:4]
        width, height = int(width), int(height)
        pixels = raw[-width * height * 3:]
        if magic == b"P6" and len(raw) > width * height * 3:
            break
    except (OSError, ValueError):
        pass
    time.sleep(0.2)
else:
    sys.exit("no complete picture")
rows = b"".join(b"\0" + pixels[y * width * 3:(y + 1) * width * 3] for y in range(height))
def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
with open(png, "wb") as f:
    f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(rows, 6)) + chunk(b"IEND", b""))
# A black or single-colored screen, or a text console, has few colors.
colors = {pixels[i:i + 3] for i in range(0, len(pixels), 3 * 37)}
print(f"screenshot {png}: {width}x{height}, {len(colors)} colors sampled")
if len(colors) < 64:
    sys.exit("the screen looks empty")
EOF
}

[[ -d $out && -w $out ]] || { echo "cannot write results to $out" >&2; exit 2; }
[[ -r $key ]] || { echo "no SSH key: $key (scripts/make-test-user.sh makes it)" >&2; exit 4; }
echo "Waiting for SSH on 127.0.0.1:$port ..."
if ! wait_for "${SSH_WAIT:-300}" vm true 2>/dev/null; then
    echo "FAIL: no SSH after ${SSH_WAIT:-300} s" >&2
    vm true || true # show why
    screenshot no-ssh || true
    exit 4
fi
echo "Waiting for the Plasma session ..."
# shellcheck disable=SC2016,SC2317,SC2329  # expanded in the VM; called by wait_for
session_up() {
    vm 'systemctl --user --quiet is-active plasma-workspace.target && pgrep -u "$(id -u)" -x plasmashell >/dev/null' 2>/dev/null
}
if ! wait_for "${SESSION_WAIT:-300}" session_up; then
    echo "FAIL: no Plasma session after ${SESSION_WAIT:-300} s" >&2
    vm 'systemctl --user --no-pager --failed; loginctl --no-pager' || true
    screenshot no-session || true
    exit 5
fi
sleep "${SETTLE:-20}" # first login: layout, icons, C: drive
shot_rc=0
screenshot desktop-before || shot_rc=1

remote="$(vm 'mktemp -d /tmp/spirit-smoke.XXXXXX')"
[[ $remote == /tmp/spirit-smoke.* ]] || { echo "unexpected answer from the VM: $remote" >&2; exit 4; }
files=("$here/vm-smoke.sh")
# Test installer: built here, so that no Windows program is kept in the project.
if command -v makensis >/dev/null; then
    cp "$here/nsis-fixture.nsi" "$shot_dir/"
    (cd "$shot_dir" && makensis -V1 nsis-fixture.nsi)
    files+=("$shot_dir/Spirit Test Setup.exe")
else
    echo "makensis not found (Ubuntu package nsis): the nsis.* checks will be SKIPped"
fi
scp -q "${ssh_opts[@]}" -P "$port" "${files[@]}" "$user@127.0.0.1:$remote/"

# %q: these values reach a remote shell.
env_args="$(printf '%q ' "ONLY=${ONLY:-}" "STRICT=${STRICT:-0}" "MAX_LINES=${MAX_LINES:-15}" \
    "MAX_WAIT=${MAX_WAIT:-600}")"
args=''
(($# == 0)) || args="$(printf '%q ' "$@")"
set +e
vm "env $env_args timeout -k 60 ${SMOKE_TIMEOUT:-2400} bash $remote/vm-smoke.sh $args" 2>&1 | tee "$out/vm-smoke.log"
rc=${PIPESTATUS[0]}
set -e
screenshot desktop-after || shot_rc=1
# What a person needs to look into a failure.
vm 'journalctl -b -p warning --no-pager -o short-monotonic | tail -n 2000' >"$out/journal-warnings.log" 2>/dev/null || true
vm "rm -rf -- $remote" 2>/dev/null || true

# No summary line means the run was cut off: never report that as success.
if ! grep -qE '^(vm-smoke: [0-9]+ passed|self-check:)' "$out/vm-smoke.log"; then
    echo "FAIL: vm-smoke.sh did not finish (rc=$rc)" >&2
    ((rc != 0)) || rc=2
fi
echo "Results: $out (vm-smoke rc=$rc)"
if ((rc == 0 && shot_rc != 0)); then exit 6; fi
exit "$rc"
