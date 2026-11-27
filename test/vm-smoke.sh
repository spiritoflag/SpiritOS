#!/usr/bin/env bash
# Checks a RUNNING Spirit OS, as the normal user who is logged in to Plasma
# (over SSH is fine; run-vm-tests.sh does that). No root, no password.
#
#   bash vm-smoke.sh               run everything
#   bash vm-smoke.sh --self-check  only prove that the detectors can say no
#   ONLY=regex                     run only matching check IDs
#   MAX_WAIT=600                   upper limit for every wait, in seconds
#   STRICT=1                       a SKIP counts as a failure
#
# Output: one PASS/FAIL/SKIP line per check. Exit: 0 all good, 1 failures,
# 2 the script did not finish, 3 a detector cannot fail (results worthless).
# It puts back what it changes: theme, test disk, test program, work folder.
# shellcheck disable=SC2317,SC2329  # functions are called by name through check/wait_for
set -uo pipefail
export LC_ALL=C.UTF-8 PATH=/usr/local/bin:/usr/bin:/usr/local/sbin:/usr/sbin
[[ $(id -u) -ne 0 ]] || { echo "run as the normal user" >&2; exit 2; }
unset WINEPREFIX WINEDEBUG WINEDLLOVERRIDES
export USER="${USER:-$(id -un)}" XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

pass=0 fail=0 skip=0 finished=0
ids=() descs=() funcs=()
work="$(mktemp -d "$HOME/spirit-smoke.XXXXXX")"
started="$(date '+%Y-%m-%d %H:%M:%S')"
prefix="$HOME/.local/share/winapps/default"
wine_lib=/usr/lib64/wine-wow64/wine
[[ -d $wine_lib ]] || wine_lib=/usr/lib64/wine

# Settings of the graphical session, which an SSH login does not inherit. They
# are taken from plasmashell itself: XDG_CONFIG_DIRS there includes
# ~/.config/kdedefaults, without which kreadconfig6 shows wrong theme values.
shell_pid="$(pgrep -u "$(id -u)" -x plasmashell | head -n 1)"
if [[ -n $shell_pid ]]; then
    while IFS= read -r -d '' x; do
        case ${x%%=*} in
            WAYLAND_DISPLAY | DISPLAY | XAUTHORITY | DBUS_SESSION_BUS_ADDRESS | XDG_CONFIG_DIRS | \
                XDG_DATA_DIRS | XDG_CURRENT_DESKTOP | XDG_SESSION_TYPE | XDG_RUNTIME_DIR | \
                KDE_FULL_SESSION | KDE_SESSION_VERSION | WINEPATH | PATH) export "${x?}" ;;
        esac
    done <"/proc/$shell_pid/environ"
fi
: "${DBUS_SESSION_BUS_ADDRESS:=unix:path=$XDG_RUNTIME_DIR/bus}"
export DBUS_SESSION_BUS_ADDRESS

# --- harness ------------------------------------------------------------------
check() { # <id> <description> <function> [args]: rc 0 pass, 77 skip, else fail
    local id=$1 desc=$2
    shift 2
    ids+=("$id") descs+=("$desc") funcs+=("$(printf '%q ' "$@")")
}
skip() { echo "$*"; return 77; }
fail() { echo "$*"; return 1; }
expect_eq() { [[ $1 == "$2" ]] || fail "${3:-value}: expected '$2', got '$1'"; }
run_one() { # <index>
    local i=$1 out rc pid end
    # Into a file: with $(...) a program that a check leaves running would keep
    # the pipe open and hang the whole run.
    set -m # own process group, so that a stuck check can be ended
    (eval "${funcs[i]}") >"$work/out.$i" 2>&1 </dev/null &
    pid=$!
    set +m
    end=$((SECONDS + ${CHECK_LIMIT:-420}))
    while kill -0 "$pid" 2>/dev/null; do
        if ((SECONDS >= end)); then
            echo "stuck, ended after ${CHECK_LIMIT:-420} s" >>"$work/out.$i"
            kill -KILL -- "-$pid" 2>/dev/null
            break
        fi
        sleep 0.1
    done
    wait "$pid" 2>/dev/null
    rc=$?
    out="$(<"$work/out.$i")"
    case $rc in
        0) pass=$((pass + 1)); echo "PASS ${ids[i]}: ${descs[i]}" ;;
        77) skip=$((skip + 1)); echo "SKIP ${ids[i]}: ${descs[i]} (${out//$'\n'/; })" ;;
        *)
            fail=$((fail + 1))
            echo "FAIL ${ids[i]}: ${descs[i]} [rc=$rc]"
            printf '%s\n' "${out:-(no output)}" | tail -n "${MAX_LINES:-15}" | sed 's/^/       /'
            ;;
    esac
}

# --- detectors: pure text functions, so they can be tested with bad input -------------
avc_wine() { grep -iE 'avc: +denied' | grep -iE 'wine|winapp|spirit|\.exe|\.dll|msiexec|system32|syswow64'; }
avc_any() { grep -iE 'avc: +denied'; }
cores_of() { grep -E "\"COREDUMP_(COMM|EXE)\":\"[^\"]*($1)"; } # JSON journal lines
is_dxvk() { grep -qE '^info: +DXVK: v?[0-9]'; }
failed_units() { awk 'NF && $1 !~ /^[0-9]+$/ { print $1 }'; }
selected_value() { sed -E 's/.*\[([^]]+)\].*/\1/'; } # "a [b] c" -> b, "5" -> 5

self_check() {
    local bad=0 n
    say() { echo "SELF-CHECK BROKEN: $*"; bad=1; }
    avc_wine <<<'AVC avc:  denied  { execmod } for pid=1 comm="cmd32.exe" path="/usr/lib64/wine-wow64/wine/i386-windows/ntdll.dll"' >/dev/null || say "Wine AVC not seen"
    avc_wine <<<'AVC avc:  granted  { read } for comm="wine"' >/dev/null && say "a granted AVC counts as denied"
    avc_wine <<<'AVC avc:  denied  { read } for comm="cupsd" name="x"' >/dev/null && say "foreign AVC counts as Wine's"
    avc_any <<<'AVC avc:  denied  { read } for comm="cupsd"' >/dev/null || say "AVC not seen"
    cores_of 'kwin|plasmashell' <<<'{"COREDUMP_COMM":"kwin_wayland","COREDUMP_EXE":"/usr/bin/kwin_wayland"}' >/dev/null || say "kwin coredump not seen"
    cores_of 'kwin|plasmashell' <<<'{"COREDUMP_COMM":"dolphin","COREDUMP_EXE":"/usr/bin/dolphin"}' >/dev/null && say "foreign coredump counted"
    printf 'info:  DXVK: v2.7.1\n' | is_dxvk || say "DXVK log not seen"
    printf 'info:  DXVK: 2.7.1\n' | is_dxvk || say "DXVK log without v not seen"
    printf '0024:fixme:d3d:wined3d_check_device\nno DXVK here\n' | is_dxvk && say "wined3d taken for DXVK"
    [[ $(printf 'foo.service loaded failed failed Foo\n' | failed_units) == foo.service ]] || say "failed unit not seen"
    [[ -z $(printf '\n0 loaded units listed.\n' | failed_units) ]] || say "empty list seen as failed unit"
    [[ $(selected_value <<<'always [madvise] never') == madvise ]] || say "selected value"
    expect_eq a b >/dev/null && say "expect_eq accepts different values"
    expect_eq a a >/dev/null || say "expect_eq rejects equal values"
    # The harness: pass, fail, unknown function, skip, abrupt exit.
    check h.true t true; check h.false t false; check h.missing t no_such_function
    check h.skip t skip reason; check h.exit t exit 5; check h.stuck t sleep 60
    for n in "${!ids[@]}"; do CHECK_LIMIT=3 run_one "$n"; done >/dev/null 2>&1
    ((pass == 1 && fail == 4 && skip == 1)) || say "harness counts $pass/$fail/$skip"
    pass=0 fail=0 skip=0 ids=() descs=() funcs=()
    ((bad == 0))
}

# --- helpers ------------------------------------------------------------------------------
wait_for() { # <seconds> <command...>
    local t=$1 end
    ((t <= ${MAX_WAIT:-600})) || t=$MAX_WAIT
    end=$((SECONDS + t))
    shift
    until "$@"; do ((SECONDS < end)) || return 1; sleep 1; done
}
# Runs inside the user's own systemd instance, so that polkit treats it like a
# program started on the desktop, not like a remote login.
in_session() { timeout "${T:-60}" systemd-run --user --quiet --wait --pipe --collect -p "RuntimeMaxSec=${T:-60}" -- "$@"; }
wine_run() { timeout "${T:-120}" winapp-run "$@"; }
kread() { kreadconfig6 --file "$1" --group "$2" --key "$3"; }
ini_get() { # <file> <literal section header> <key>
    awk -v sec="$2" -v key="$3" '
        /^\[/ { on = ($0 == sec) }
        on && index($0, key "=") == 1 { print substr($0, length(key) + 2); exit }' "$1"
}
laf() { ini_get "/usr/share/plasma/look-and-feel/$1/contents/defaults" "$2" "$3"; }
kwin_info() { busctl --user --json=short call org.kde.KWin /KWin org.kde.KWin supportInformation | jq -r '.data[0]'; }
wine_processes() { # running Wine programs whose command line matches $1
    local p
    for p in $(pgrep -u "$(id -u)" -f -- "$1"); do
        [[ $(readlink "/proc/$p/exe") == *wine* ]] && echo "$p"
    done
}

# --- system -------------------------------------------------------------------------------
c_os() { expect_eq "$(sed -n 's/^NAME="\(.*\)"$/\1/p' /usr/lib/os-release)" "Spirit OS" NAME; }
c_image() {
    local ref
    ref="$(rpm-ostree status --booted --json | jq -r '.deployments[0]["container-image-reference"] // empty')"
    [[ $ref == *spirit-os* ]] || fail "booted from '$ref'"
}
c_boot_done() {
    wait_for 180 systemctl --quiet is-active graphical.target ||
        fail "graphical.target not reached; waiting: $(systemctl list-jobs --no-legend | head -5)" || return
    local s
    s="$(systemctl is-system-running)"
    [[ $s == running || $s == degraded ]] || fail "state '$s': $(systemctl list-jobs --no-legend | head -5)"
}
c_failed_units() { # [--user]
    local out
    systemctl "$@" show-environment >/dev/null || fail "cannot talk to systemd" || return
    out="$(systemctl "$@" list-units --failed --plain --no-legend | failed_units)"
    [[ -z $out ]] || fail "failed: $out"
}
c_not_writable() {
    local d bad=0
    for d in /etc /usr /usr/bin /etc/xdg/autostart /etc/binfmt.d /usr/lib/systemd/system /boot; do
        [[ ! -w $d ]] || { echo "this user can write $d ($(stat -c %a "$d"))"; bad=1; }
        case "$(stat -c %a "$d")" in *[2367]) echo "$d has mode $(stat -c %a "$d")"; bad=1 ;; esac
    done
    if touch /etc/ld.so.preload.spirit-smoke 2>/dev/null; then
        rm -f /etc/ld.so.preload.spirit-smoke
        echo "created a file in /etc"; bad=1
    fi
    return $bad
}
c_world_writable_etc() {
    local out
    out="$(find /etc -xdev \( -type f -o -type d \) -perm -0002 ! -perm -1000 2>/dev/null)"
    [[ -z $out ]] || fail "$(wc -l <<<"$out") world-writable: $(head -5 <<<"$out")"
}
c_sysctl() {
    local k v have bad=0 n=0
    while IFS='=' read -r k v; do
        k="${k// /}" v="${v# }" n=$((n + 1))
        have="$(sysctl -n "$k" 2>&1)"
        [[ $have == "$v" ]] || { echo "$k is '$have', the image sets '$v'"; bad=1; }
    done < <(grep -hE '^[a-z]' /usr/lib/sysctl.d/*spirit*.conf)
    ((n > 0)) || fail "no settings found"
    return $bad
}
c_tmpfiles() {
    local p v have bad=0 n=0
    while read -r _ p _ _ _ _ v; do
        n=$((n + 1))
        have="$(selected_value <"$p")"
        [[ $have == "$v" ]] || { echo "$p is '$have', the image sets '$v'"; bad=1; }
    done < <(grep -h '^w' /usr/lib/tmpfiles.d/spirit-gaming.conf)
    ((n > 0)) || fail "no settings found"
    return $bad
}
c_space() { # root disk: room for games, updates and their rollback copy
    local free
    free="$(df --output=avail -B1G /var | tail -n 1 | tr -dc 0-9)"
    ((${free:-0} >= 15)) || fail "only ${free:-?} GB free on /var ($(df -h --output=size,pcent /var | tail -n 1))"
}
c_kdedefaults() { # or every theme.* check below reads the wrong files
    [[ -n $shell_pid ]] || fail "plasmashell is not running" || return
    [[ ${XDG_CONFIG_DIRS:-} == *kdedefaults* ]] || fail "XDG_CONFIG_DIRS='${XDG_CONFIG_DIRS:-}'"
}
c_flatpaks() {
    local state sub result apps a missing='' free
    if [[ -e /var/lib/spirit-os/flatpaks-done ]]; then
        apps="$(sed -n '/^apps=(/,/^)/p' /usr/libexec/spirit-flatpaks | grep -oE '^ +[A-Za-z0-9_.-]+\.[A-Za-z0-9_.-]+')"
        [[ -n $apps ]] || fail "could not read the app list" || return
        for a in $apps; do flatpak info --system "$a" >/dev/null 2>&1 || missing+="$a "; done
        [[ -z $missing ]] || fail "marked done but missing: $missing"
        return
    fi
    state="$(systemctl show -P ActiveState spirit-flatpaks.service)"
    sub="$(systemctl show -P SubState spirit-flatpaks.service)"
    result="$(systemctl show -P Result spirit-flatpaks.service)"
    free="$(journalctl -b -u spirit-flatpaks.service -o cat -n 3 2>/dev/null | tr '\n' '|')"
    case "$state/$sub" in
        activating/* | active/running) skip "not finished yet ($state/$sub, result $result): $free" ;;
        *) fail "$state/$sub, result $result, not done: $free" ;;
    esac
}
c_flatpak_remote() { [[ $(flatpak remotes --system --columns=name,url) == *dl.flathub.org* ]] || fail "Flathub is not set up"; }

# --- SELinux ------------------------------------------------------------------------------
c_enforcing() { expect_eq "$(getenforce)" Enforcing; }
c_journal_visible() { # without this, "no denials" and "no coredumps" mean nothing
    [[ -n $(journalctl -b -k -n 1 -o cat 2>/dev/null) ]] || fail "cannot read the kernel journal" || return
    [[ -n $(journalctl -b _TRANSPORT=audit -n 1 -o cat 2>/dev/null) ]] || fail "no audit records visible"
}
audit_log() { journalctl -b -o cat _TRANSPORT=audit + _TRANSPORT=kernel 2>/dev/null; }
c_avc_wine() {
    local out
    c_journal_visible || return
    out="$(audit_log | avc_wine)"
    [[ -z $out ]] || { echo "$(wc -l <<<"$out") denials:"; sort -u <<<"$out" | head -8; return 1; }
}
c_avc_other() {
    local out
    c_journal_visible || return
    # bootupctl (permissive domain) and chcon at boot: not ours, in the Bazzite base.
    out="$(audit_log | avc_any | grep -viE 'wine|winapp|spirit|\.exe|\.dll|msiexec|system32|syswow64' |
        grep -vE 'comm="bootupctl".*:bootupd_t:.*permissive=1|\{ mac_admin \}.*comm="chcon".*:(tuned_t|unconfined_service_t):')"
    [[ -z $out ]] || { echo "$(wc -l <<<"$out") denials this boot:"; sort -u <<<"$out" | head -8; return 1; }
}

# --- desktop --------------------------------------------------------------------------------
c_session() {
    wait_for 60 systemctl --user --quiet is-active plasma-workspace.target || fail "plasma-workspace.target not active" || return
    [[ -n ${WAYLAND_DISPLAY:-} ]] || fail "no Wayland session environment"
}
c_proc() { # <process> <unit>
    local pid n
    pid="$(systemctl --user show -P MainPID "$2")"
    [[ ${pid:-0} -gt 0 ]] || fail "$2 is $(systemctl --user is-active "$2")" || return
    pgrep -u "$(id -u)" -x "$1" >/dev/null || fail "no process $1" || return
    n="$(systemctl --user show -P NRestarts "$2")"
    [[ $n == 0 ]] || fail "$2 restarted $n times"
}
core_log() { journalctl -b MESSAGE_ID=fc2e22bc6ee647b6b90729ab34a250b1 -o json --output-fields=COREDUMP_COMM,COREDUMP_EXE,COREDUMP_SIGNAL_NAME 2>/dev/null; }
c_cores_kde() {
    local out
    c_journal_visible || return
    out="$(core_log | cores_of 'plasmashell|kwin|kded|ksmserver|plasmalogin|kwalletd|xdg-desktop-portal-kde')"
    [[ -z $out ]] || fail "$out"
}
c_cores_any() {
    local out
    c_journal_visible || return
    out="$(core_log | jq -r 'select(.COREDUMP_EXE) | "\(.COREDUMP_EXE) \(.COREDUMP_SIGNAL_NAME)"' | sort | uniq -c)"
    [[ -z $out ]] || fail "$out"
}
c_theme() { # <file> <group> <key> <literal defaults section> [key there]
    local want
    c_kdedefaults || return # without a session this would only read /etc/xdg
    want="$(laf org.spiritos.dark.desktop "$4" "${5:-$3}")"
    [[ -n $want ]] || fail "look-and-feel has no $4 ${5:-$3}" || return
    expect_eq "$(kread "$1" "$2" "$3")" "$want" "$1 [$2] $3"
}
c_laf() { c_kdedefaults && expect_eq "$(kread kdeglobals KDE LookAndFeelPackage)" org.spiritos.dark.desktop; }
c_kwin_decoration() {
    local info want
    info="$(kwin_info)"
    want="$(laf org.spiritos.dark.desktop '[kwinrc][org.kde.kdecoration2]' theme)"
    grep -qF "Theme: $want" <<<"$info" || fail "KWin uses: $(grep -E '^(Plugin|Theme):' <<<"$info")"
}
c_kwin_blur() {
    local info
    info="$(kwin_info)"
    [[ -n $info ]] || fail "KWin does not answer" || return
    grep -qiE '^Compositing Type: *OpenGL|OpenGL' <<<"$info" || skip "KWin renders without OpenGL here" || return
    info="$(sed -n '/^Loaded Effects/,/^Currently Active/p' <<<"$info")"
    grep -qx ' *spiritblur' <<<"$info" || fail "blur effect not loaded"
}
c_glass_windows() { # a window that draws no glass itself becomes translucent
    local out
    command -v kwrite >/dev/null || skip "no test program" || return
    (timeout 60 systemd-run --user --quiet --collect -p RuntimeMaxSec=20 -- systemsettings >/dev/null 2>&1)
    sleep 10
    kreadconfig6 --file kwinrc --group Plugins --key org.spiritos.glassEnabled | grep -qx true || fail "script is off" || return
    out="$(busctl --user --json=short call org.kde.KWin /Scripting org.kde.kwin.Scripting isScriptLoaded s org.spiritos.glass 2>&1)"
    [[ $out == *true* ]] || fail "KWin did not load the script: $out"
}
c_panel() {
    local f=$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc
    grep -q 'plugin=org.spiritos.start' "$f" || fail "the Start menu is not on the taskbar" || return
    ! grep -qE 'plugin=org.kde.plasma.(kickoff|kicker)$' "$f" || fail "the stock menu is there too"
}
c_plasma_errors() { # QML errors of our own files
    local out
    [[ -n $(journalctl --user -b -n 1 -o cat 2>/dev/null) ]] || fail "cannot read the user journal" || return
    out="$(journalctl --user -b -o cat 2>/dev/null | grep -E 'org\.spiritos|spirit-glass|SpiritGlass' |
        grep -E 'Error|error|TypeError|ReferenceError|is not|Cannot|Unable' | sort -u)"
    [[ -z $out ]] || fail "$(head -8 <<<"$out")"
}
color_is() { [[ $(kread kdeglobals General ColorScheme) == "$1" ]]; }
c_toggle() {
    local light dark
    light="$(laf org.spiritos.desktop '[kdeglobals][General]' ColorScheme)"
    dark="$(laf org.spiritos.dark.desktop '[kdeglobals][General]' ColorScheme)"
    [[ -n $light && -n $dark && $light != "$dark" ]] || fail "look-and-feel schemes '$light'/'$dark'" || return
    color_is "$dark" || fail "not dark at the start: $(kread kdeglobals General ColorScheme)" || return
    echo toggled >"$work/theme-dirty"
    in_session spirit-theme toggle || fail "toggle failed" || return
    wait_for 20 color_is "$light" || fail "after toggle: $(kread kdeglobals General ColorScheme)" || return
    expect_eq "$(kread kwinrc org.kde.kdecoration2 theme)" \
        "$(laf org.spiritos.desktop '[kwinrc][org.kde.kdecoration2]' theme)" "light decoration" || return
    expect_eq "$(kread kdeglobals KDE widgetStyle)" \
        "$(laf org.spiritos.desktop '[kdeglobals][KDE]' widgetStyle)" "light widget style" || return
    in_session spirit-theme toggle || fail "toggle back failed" || return
    wait_for 20 color_is "$dark" || fail "after toggling back: $(kread kdeglobals General ColorScheme)" || return
    rm -f "$work/theme-dirty"
}
c_toggle_bad() { # a wrong word must be refused and change nothing
    local before rc
    before="$(kread kdeglobals General ColorScheme)"
    in_session true || fail "cannot run programs in the session" || return
    in_session spirit-theme nonsense >/dev/null 2>&1
    rc=$?
    [[ $rc -ne 0 ]] || fail "accepted a wrong mode" || return
    expect_eq "$(kread kdeglobals General ColorScheme)" "$before"
}

# --- Windows programs ---------------------------------------------------------------------------
c_prefix() {
    wait_for 120 test -f "$prefix/system.reg" || fail "login did not create $prefix"
}
c_binfmt() {
    local f=/proc/sys/fs/binfmt_misc/windows
    [[ -f $f ]] || fail "not registered: $(ls /proc/sys/fs/binfmt_misc)" || return
    grep -qx enabled "$f" || fail "disabled" || return
    expect_eq "$(sed -n 's/^interpreter //p' "$f")" /usr/bin/winapp-run interpreter || return
    expect_eq "$(sed -n 's/^magic //p' "$f")" 4d5a magic
}
c_binfmt_exec() { # the kernel starts it, not us
    local out rc
    cp "$wine_lib/x86_64-windows/cmd.exe" "$work/direct.exe" && chmod +x "$work/direct.exe" || return
    out="$(timeout 120 "$work/direct.exe" /c 'echo direct& exit 43' 2>&1)"
    rc=$?
    [[ $rc -eq 43 && $out == *direct* ]] || fail "rc=$rc output=$out"
}
c_exe() { # <x86_64|i386> <expected PROCESSOR_ARCHITECTURE>
    local out rc
    cp "$wine_lib/$1-windows/cmd.exe" "$work/cmd $1.exe" || return
    out="$(wine_run "$work/cmd $1.exe" /c 'echo arch=%PROCESSOR_ARCHITECTURE%& exit 41' 2>&1)"
    rc=$?
    [[ $rc -eq 41 && $out == *"arch=$2"* ]] || fail "rc=$rc output=$out"
}
c_exe_broken() { # garbage must not count as success
    head -c 4096 /dev/urandom >"$work/garbage.exe"
    ! wine_run "$work/garbage.exe" >/dev/null 2>&1 || fail "a garbage .exe 'ran'"
}
c_click() { # Dolphin's way (KIO), with a space in the name and no execute bit;
    # xdg-open is another way, where KDE refuses every program
    local f="$work/Spirit Click.exe" p
    cp "$wine_lib/x86_64-windows/notepad.exe" "$f" && chmod 644 "$f" || return
    [[ -z $(wine_processes 'Spirit Click.exe') ]] || fail "already running" || return
    in_session kioclient exec "$f" || fail "kioclient rc=$?" || return
    clicked() { [[ -n $(wine_processes 'Spirit Click.exe') ]]; }
    wait_for 60 clicked || fail "the program did not start (a question on screen?)" || return
    for p in $(wine_processes 'Spirit Click.exe'); do kill "$p"; done
}
c_mime() {
    local m v bad=0 n=0
    while read -r m; do
        n=$((n + 1))
        v="$(xdg-mime query default "$m")"
        [[ $v == winapp-run.desktop ]] || { echo "$m opens with '$v'"; bad=1; }
    done < <(ini_get /usr/share/applications/winapp-run.desktop '[Desktop Entry]' MimeType | tr ';' '\n' | grep .)
    ((n >= 5)) || fail "only $n types"
    return $bad
}
msi_code='{6B1B4F5C-2C1E-4E52-9C39-0D5B8E0A7A11}'
c_msi_build() { # a small but real installer: one file, one registry value
    local d="$work/msi dir" f
    mkdir -p "$d/idt" && cd "$d" || return
    echo spirit-payload >hello.txt
    t() { printf '%b' "$2" | sed 's/$/\r/' >"idt/$1.idt"; }
    t Property 'Property\tValue\ns72\tl0\nProperty\tProperty\nProductCode\t'"$msi_code"'\nProductName\tSpirit Smoke\nProductVersion\t1.0.0\nManufacturer\tSpirit\nProductLanguage\t1033\nUpgradeCode\t{6B1B4F5C-2C1E-4E52-9C39-0D5B8E0A7A12}\nALLUSERS\t1\n'
    t Directory 'Directory\tDirectory_Parent\tDefaultDir\ns72\tS72\tl255\nDirectory\tDirectory\nTARGETDIR\t\tSourceDir\nProgramFilesFolder\tTARGETDIR\t.\nINSTALLDIR\tProgramFilesFolder\tSpirit Smoke:.\n'
    t Component 'Component\tComponentId\tDirectory_\tAttributes\tCondition\tKeyPath\ns72\tS38\ts72\ti2\tS255\tS72\nComponent\tComponent\nMain\t{6B1B4F5C-2C1E-4E52-9C39-0D5B8E0A7A13}\tINSTALLDIR\t0\t\thello\n'
    t Feature 'Feature\tFeature_Parent\tTitle\tDescription\tDisplay\tLevel\tDirectory_\tAttributes\ns38\tS38\tL64\tL255\tI2\ti2\tS72\ti2\nFeature\tFeature\nMain\t\tMain\t\t1\t1\tINSTALLDIR\t0\n'
    t FeatureComponents 'Feature_\tComponent_\ns38\ts72\nFeatureComponents\tFeature_\tComponent_\nMain\tMain\n'
    t File 'File\tComponent_\tFileName\tFileSize\tVersion\tLanguage\tAttributes\tSequence\ns72\ts72\tl255\ti4\tS72\tS20\tI2\ti2\nFile\tFile\nhello\tMain\thello.txt\t15\t\t\t0\t1\n'
    t Media 'DiskId\tLastSequence\tDiskPrompt\tCabinet\tVolumeLabel\tSource\ni2\ti2\tL64\tS255\tS32\tS72\nMedia\tDiskId\n1\t1\t\t\t\t\n'
    t Registry 'Registry\tRoot\tKey\tName\tValue\tComponent_\ns72\ti2\tl255\tL255\tL0\ts72\nRegistry\tRegistry\nr1\t2\tSoftware\\\\SpiritSmoke\tok\tyes\tMain\n'
    t InstallExecuteSequence 'Action\tCondition\tSequence\ns72\tS255\tI2\nInstallExecuteSequence\tAction\nCostInitialize\t\t800\nFileCost\t\t900\nCostFinalize\t\t1000\nInstallValidate\t\t1400\nInstallInitialize\t\t1500\nProcessComponents\t\t1600\nUnpublishFeatures\t\t1800\nRemoveRegistryValues\t\t2600\nRemoveFiles\t\t3500\nInstallFiles\t\t4000\nWriteRegistryValues\t\t5000\nRegisterUser\t\t6000\nRegisterProduct\t\t6100\nPublishFeatures\t\t6300\nPublishProduct\t\t6400\nInstallFinalize\t\t6600\n'
    t _SummaryInformation 'PropertyId\tValue\ni2\tl255\n_SummaryInformation\tPropertyId\n1\t1252\n2\tInstallation Database\n3\tSpirit Smoke\n4\tSpirit\n7\tIntel;1033\n9\t{6B1B4F5C-2C1E-4E52-9C39-0D5B8E0A7A14}\n14\t200\n15\t1\n'
    for f in idt/*.idt; do [[ -s $f ]] || fail "empty $f" || return; done
    WINEDEBUG=-all T=90 wine_run "$wine_lib/x86_64-windows/msidb.exe" -c -d smoke.msi -f "Z:${d//\//\\}\\idt" -i '*' >/dev/null 2>&1
    # OLE compound file signature
    [[ $(head -c 8 smoke.msi 2>/dev/null | od -An -tx1 | tr -d ' ') == d0cf11e0a1b11ae1 ]] || fail "no MSI was built"
}
msi_files() { find "$prefix/drive_c" -path '*Spirit Smoke*' -name hello.txt; }
msi_registry() { WINEDEBUG=-all T=60 wine_run "$wine_lib/i386-windows/reg.exe" query 'HKLM\Software\SpiritSmoke' /v ok 2>&1; }
c_msi_install() { # from a folder on C:, where msiexec resolves unix paths wrongly
    [[ -s "$work/msi dir/smoke.msi" ]] || fail "no MSI (see msi.build)" || return
    [[ -z $(msi_files) ]] || fail "left over from an earlier run: $(msi_files)" || return
    echo installed >"$work/msi-dirty"
    cd "$prefix/drive_c" || return
    T=180 wine_run "$work/msi dir/smoke.msi" /qn || fail "msiexec rc=$?" || return
    [[ $(cat "$(msi_files)" 2>/dev/null) == spirit-payload ]] || fail "file not installed" || return
    [[ $(msi_registry) == *yes* ]] || fail "registry value missing: $(msi_registry)"
}
c_msi_listed() { # shown in "Add or remove programs"
    local out
    out="$(WINEPREFIX="$prefix" WINEDEBUG=-all timeout 60 wine uninstaller --list 2>&1)" # lists on stderr
    [[ $out == *'Spirit Smoke'* ]] || fail "not listed: $out"
}
c_msi_uninstall() {
    [[ -n $(msi_files) ]] || fail "nothing installed (see msi.install)" || return
    WINEPREFIX="$prefix" WINEDEBUG=-all timeout 120 wine msiexec /x "$msi_code" /qn || fail "rc=$?" || return
    [[ -z $(msi_files) ]] || fail "file still there" || return
    [[ $(msi_registry) != *yes* ]] || fail "registry value still there" || return
    rm -f "$work/msi-dirty"
}
# A 32-bit NSIS installer, built on the host from nsis-fixture.nsi.
nsis_setup="${NSIS_SETUP:-$(cd "$(dirname "$0")" && pwd)/Spirit Test Setup.exe}"
nsis_dir="$prefix/drive_c/Program Files (x86)/Spirit Test App"
nsis_menu() { find "$HOME/.local/share/applications/wine" -name 'Spirit Test App.desktop' 2>/dev/null; }
nsis_desktop() { find "$(xdg-user-dir DESKTOP)" -maxdepth 1 -name "Spirit Test App$1" 2>/dev/null; }
nsis_registry() { WINEDEBUG=-all T=60 wine_run "$wine_lib/i386-windows/reg.exe" query \
    'HKLM\Software\Microsoft\Windows\CurrentVersion\Uninstall\SpiritTest' /v DisplayName 2>&1; }
c_nsis_install() {
    [[ -s $nsis_setup ]] || skip "no test installer (needs makensis on the host)" || return
    [[ ! -e $nsis_dir ]] || fail "left over from an earlier run: $nsis_dir" || return
    echo installed >"$work/nsis-dirty"
    T=180 wine_run "$nsis_setup" /S || fail "installer rc=$?" || return
    [[ $(cat "$nsis_dir/installed.txt" 2>/dev/null) == ok ]] || fail "installed.txt missing" || return
    [[ -s $nsis_dir/testapp.exe && -s $nsis_dir/uninstall.exe ]] || fail "files missing: $(ls "$nsis_dir" 2>&1)" || return
    [[ $(nsis_registry) == *'Spirit Test App'* ]] || fail "not registered: $(nsis_registry)"
}
nsis_ready() { [[ -f $nsis_dir/installed.txt ]]; }
c_nsis_menu() {
    local f
    [[ -s $nsis_setup ]] || skip "no test installer" || return
    nsis_ready || fail "not installed (see nsis.install)" || return
    in_menu() { [[ -n $(nsis_menu) ]]; }
    wait_for 45 in_menu || fail "no Start menu entry" || return
    touch "$work/nsis-menu-seen"
    f="$(nsis_menu)"
    expect_eq "$(ini_get "$f" '[Desktop Entry]' Type)" Application Type || return
    grep -qE '^Exec=.*(testapp|Spirit Test App\.lnk)' "$f" || fail "$(grep '^Exec=' "$f")" || return
    grep -qE '^Exec=.*(WINEPREFIX|winapp-run)' "$f" || fail "does not name its C: drive: $(grep '^Exec=' "$f")"
}
c_nsis_launch() { # the Start menu entry really starts the program
    local f p
    [[ -s $nsis_setup ]] || skip "no test installer" || return
    f="$(nsis_menu)"
    [[ -n $f ]] || fail "no Start menu entry (see nsis.menu)" || return
    # KillMode: gio exits at once, the program must stay.
    systemd-run --user --quiet --collect -p KillMode=process -- gio launch "$f" || fail "gio launch" || return
    app_runs() { [[ -n $(wine_processes 'testapp') ]]; }
    wait_for 45 app_runs || fail "nothing started: $(grep '^Exec=' "$f")" || return
    for p in $(wine_processes 'testapp'); do kill "$p"; done
}
c_nsis_desktop() {
    local out
    [[ -s $nsis_setup ]] || skip "no test installer" || return
    nsis_ready || fail "not installed (see nsis.install)" || return
    on_desktop() { [[ -n $(nsis_desktop .desktop) ]]; }
    wait_for 45 on_desktop || fail "no desktop icon" || return
    # The .lnk stays on disk, hidden: uninstallers look for it.
    no_lnk() { [[ -z $(nsis_desktop .lnk) ]] || grep -qxF 'Spirit Test App.lnk' "$(xdg-user-dir DESKTOP)/.hidden"; }
    wait_for 30 no_lnk || fail "the same program is on the desktop twice: $(nsis_desktop '.*')" || return
    out="$(nsis_desktop .desktop | wc -l)"
    expect_eq "$out" 1 "desktop icons"
}
c_nsis_uninstall() {
    [[ -s $nsis_setup ]] || skip "no test installer" || return
    nsis_ready || fail "not installed (see nsis.install)" || return
    T=120 wine_run "$nsis_dir/uninstall.exe" /S || fail "uninstaller rc=$?" || return
    # It continues in a copy of itself.
    removed() { [[ ! -e $nsis_dir ]]; }
    wait_for 60 removed || fail "still there: $(ls "$nsis_dir")" || return
    [[ $(nsis_registry) != *'Spirit Test App'* ]] || fail "still registered" || return
    rm -f "$work/nsis-dirty"
}
c_nsis_gone() {
    [[ -s $nsis_setup ]] || skip "no test installer" || return
    [[ -f $work/nsis-menu-seen ]] || fail "there never was an entry (see nsis.menu)" || return
    [[ ! -e $nsis_dir && ! -f $work/nsis-dirty ]] || fail "not uninstalled (see nsis.uninstall)" || return
    no_entries() { [[ -z $(nsis_menu) && -z $(nsis_desktop '*') ]]; }
    wait_for 45 no_entries || fail "dead entries: $(nsis_menu) $(nsis_desktop '*')"
}
c_net_build() { # <x64|x86>: compile with the C# compiler of wine-mono
    local csc out
    csc="$(echo /usr/share/wine/mono/wine-mono-*/lib/mono/4.5/csc.exe)"
    cat >"$work/net.cs" <<'EOF'
using System; using System.Runtime.InteropServices;
class P {
  [DllImport("d3d11.dll")] static extern int D3D11CreateDevice(IntPtr a, int type, IntPtr s, uint f, IntPtr l, uint n, uint v, out IntPtr dev, out int level, out IntPtr ctx);
  [DllImport("d3d9.dll")] static extern IntPtr Direct3DCreate9(uint v);
  static int Main(string[] a) {
    Console.WriteLine("ptr=" + IntPtr.Size);
    if (a.Length > 0 && a[0] == "d3d11") {
      IntPtr d, c; int l;
      int hr = D3D11CreateDevice(IntPtr.Zero, 1, IntPtr.Zero, 0, IntPtr.Zero, 0, 7, out d, out l, out c);
      Console.WriteLine("d3d11 hr=0x" + hr.ToString("x8") + " level=0x" + l.ToString("x"));
    }
    if (a.Length > 0 && a[0] == "d3d9") Console.WriteLine("d3d9=" + (Direct3DCreate9(32) != IntPtr.Zero));
    return 17;
  }
}
EOF
    cd "$work" || return
    out="$(WINEDEBUG=fixme-all,err+module wine_run "$csc" /nologo "/platform:$1" "/out:net-$1.exe" net.cs 2>&1)" ||
        fail "compiler: $out" || return
    [[ -s net-$1.exe ]] || fail "no program: $out"
}
c_net_run() { # <x64|x86> <pointer size>
    local out rc
    [[ -s $work/net-$1.exe ]] || fail "not compiled (see dotnet.build)" || return
    out="$(WINEDEBUG=fixme-all,err+module wine_run "$work/net-$1.exe" 2>&1)"
    rc=$?
    [[ $rc -eq 17 && $out == *"ptr=$2"* ]] || fail "rc=$rc output=$out"
}
c_ntsync_device() {
    [[ -c /dev/ntsync ]] || fail "/dev/ntsync missing" || return
    [[ -r /dev/ntsync && -w /dev/ntsync ]] || fail "no access: $(stat -c '%a %U:%G' /dev/ntsync)"
}
c_ntsync_used() { # open in the Wine processes of a running program
    local p found='' n=0
    cp "$wine_lib/x86_64-windows/cmd.exe" "$work/sync.exe" || return
    (timeout 60 winapp-run "$work/sync.exe" /c 'ping -n 25 127.0.0.1 >nul' >/dev/null 2>&1 &)
    running() { [[ -n $(wine_processes 'sync.exe') ]]; }
    wait_for 30 running || fail "test program did not start" || return
    sleep 2
    for p in $(pgrep -u "$(id -u)" wineserver) $(wine_processes 'sync.exe|ping'); do
        n=$((n + 1))
        [[ -z $(find "/proc/$p/fd" -lname '*ntsync*' 2>/dev/null) ]] || found+="$p "
    done
    for p in $(wine_processes 'sync.exe|ping'); do kill "$p"; done
    [[ $n -gt 0 ]] || fail "no Wine process to look at" || return
    [[ -n $found ]] || fail "none of $n Wine processes has NTSYNC open"
}
c_vulkan() { [[ $(vulkaninfo --summary 2>/dev/null) == *deviceName* ]] || fail "no Vulkan device"; }
c_dxvk_loaded() { # <system32|syswow64> <dll,function>: whose code answers?
    local out
    c_vulkan || skip "no Vulkan device, so DXVK cannot start" || return
    # Wine's own renderer prints nothing of the kind, so this can fail.
    out="$(cd "$work" && WINEPREFIX="$prefix" WINEDEBUG=-all DXVK_LOG_LEVEL=info DXVK_LOG_PATH=none \
        WINEDLLOVERRIDES=winedbg.exe=d timeout 90 wine "C:\\windows\\$1\\rundll32.exe" "$2" 2>&1)"
    is_dxvk <<<"$out" || fail "no DXVK start-up message; this is Wine's own renderer"
}
c_dxvk_device() { # <x64|x86> <d3d11|d3d9>: a device is really created
    local out
    [[ -s $work/net-$1.exe ]] || fail "no test program (see dotnet.build)" || return
    c_vulkan || skip "no Vulkan device" || return
    out="$(WINEDEBUG=-all DXVK_LOG_LEVEL=info DXVK_LOG_PATH=none wine_run "$work/net-$1.exe" "$2" 2>&1)"
    is_dxvk <<<"$out" || fail "not DXVK: $(tail -3 <<<"$out")" || return
    grep -qE 'd3d11 hr=0x00000000|d3d9=True' <<<"$out" || fail "$(grep -E '^d3d|err' <<<"$out")"
}
c_dxvk_negative() { # a program without Direct3D must not look like DXVK
    local out
    out="$(WINEDEBUG=-all DXVK_LOG_LEVEL=info DXVK_LOG_PATH=none wine_run "$work/cmd x86_64.exe" /c 'echo plain' 2>&1)"
    [[ $out == *plain* ]] || fail "control program did not run: $out" || return
    ! is_dxvk <<<"$out" || fail "the DXVK detector is always true"
}
c_isolated_name() { # names that would reach outside the folder are refused
    local n out
    for n in .. . ../x -x a/b; do
        out="$(timeout 60 winapp remove "$n" </dev/null 2>&1)" && { fail "accepted the name '$n'"; return; }
        [[ $out == *"invalid name"* ]] || fail "'$n' was not refused by name: $out" || return
    done
}

# --- drives -----------------------------------------------------------------------------------
c_drive_c() {
    expect_eq "$(readlink -f "$HOME/This PC/Local Disk (C:)")" "$(readlink -f "$prefix/drive_c")" "This PC/C:" || return
    expect_eq "$(readlink -f "$prefix/dosdevices/c:")" "$(readlink -f "$prefix/drive_c")" "c:" || return
    expect_eq "$(readlink "$prefix/dosdevices/z:")" / "z:"
}
c_desktop_icons() {
    local d
    d="$(xdg-user-dir DESKTOP)"
    expect_eq "$(ini_get "$d/This PC.desktop" '[Desktop Entry]' URL)" \
        "file://$(readlink -f "$HOME")/This%20PC" "desktop icon" || return
    grep -q '^URL=trash:/' "$d/Recycle Bin.desktop" || fail "Recycle Bin missing" || return
    [[ -e $HOME/.local/share/spirit-os/first-login-done ]] || fail "first-login setup not finished"
}
letter_of() { # <mount point> -> letter
    local l
    for l in "$prefix"/dosdevices/[d-y]:; do
        [[ -L $l && $(readlink "$l") == "$1" ]] && { l="${l%:}"; echo "${l##*/}"; return; }
    done
    return 1
}
c_drive_plug() { # plug in a disk whose label tries to break out
    local img="$work/disk.img" dev mnt l entry uid
    uid="$(id -u)"
    command -v mkfs.ext4 >/dev/null || fail "mkfs.ext4 missing" || return
    truncate -s 24M "$img"
    # shellcheck disable=SC2016  # must arrive literally
    mkfs.ext4 -q -F -E "root_owner=$uid:$(id -g)" -L '../$(id);"x' "$img" || return
    dev="$(in_session udisksctl loop-setup --no-user-interaction -f "$img" 2>&1)" ||
        skip "udisks did not allow a test disk: $dev" || return
    dev="$(grep -oE '/dev/loop[0-9]+' <<<"$dev")"
    [[ -n $dev ]] || fail "no loop device" || return
    echo "$dev" >"$work/loop-dev"
    in_session udisksctl mount --no-user-interaction -b "$dev" >/dev/null 2>&1 # may be mounted already
    mounted() { mnt="$(findmnt -nro TARGET "$dev" | head -1)"; [[ -n $mnt ]]; }
    wait_for 20 mounted || fail "$dev was not mounted" || return
    mnt="$(printf '%b' "$mnt")"
    touch "$mnt/marker.txt" || return
    has_letter() { l="$(letter_of "$mnt")"; }
    wait_for 30 has_letter || fail "no drive letter for $mnt; have: $(ls -l "$prefix/dosdevices")" || return
    entry="$(find "$HOME/This PC" -maxdepth 1 -type l -lname "$mnt")"
    [[ $entry == *" (${l^^}:)" ]] || fail "no entry in This PC: '$entry'" || return
    wine_run "$work/cmd x86_64.exe" /c "if exist ${l}:\\marker.txt exit 7" >/dev/null 2>&1
    [[ $? -eq 7 ]] || fail "Windows programs cannot see ${l}:\\marker.txt" || return
    in_session udisksctl unmount --no-user-interaction -b "$dev" >/dev/null || fail "unmount" || return
    gone() { ! letter_of "$mnt" >/dev/null; }
    wait_for 30 gone || fail "drive letter ${l}: stayed after unplugging"
}

# --- gaming ---------------------------------------------------------------------------------------
pp() { busctl --system --json=short get-property org.freedesktop.UPower.PowerProfiles \
    /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles "$1" 2>/dev/null | jq -r "${2:-.data}"; }
c_wrapper() { # <program>: arguments, output, exit status
    local out rc
    # shellcheck disable=SC2016  # expanded by the inner shell
    out="$(in_session "$1" bash -c 'printf "[%s]" "$@"; exit 37' x "a b" "*" 2>/dev/null)"
    rc=$?
    [[ $rc -eq 37 && $out == "[a b][*]" ]] || fail "rc=$rc output=$out" || return
    "$1" /nonexistent/program >/dev/null 2>&1
    rc=$?
    [[ $rc -eq 127 ]] || fail "missing program gives rc=$rc, expected 127" || return
    "$1" sh -c 'kill -TERM $$' >/dev/null 2>&1
    rc=$?
    [[ $rc -eq 143 ]] || fail "a killed program gives rc=$rc, expected 143"
}
c_profile() { # performance while the program runs, back to normal afterwards
    local before during='' i
    before="$(pp ActiveProfile)"
    [[ -n $before ]] || fail "no power profile service" || return
    grep -qx performance <<<"$(pp Profiles '.data[].Profile.data')" || skip "no performance profile on this machine" || return
    [[ $before != performance ]] || skip "already in performance" || return
    (in_session game-performance sleep 12 >/dev/null 2>&1 &)
    for i in {1..10}; do
        sleep 1
        during="$(pp ActiveProfile)"
        [[ $during != performance ]] || break
    done
    [[ $during == performance ]] || fail "profile stayed '$during' while running" || return
    restored() { [[ $(pp ActiveProfile) == "$before" ]]; }
    wait_for 25 restored || fail "profile is '$(pp ActiveProfile)' afterwards, was '$before'"
}
c_proton_run() { # Proton itself, offline as after a fresh installation
    local out rc
    cp "$wine_lib/x86_64-windows/cmd.exe" "$work/pt.exe" || return
    out="$(UMU_RUNTIME_UPDATE=0 timeout 300 winapp game "$work/pt.exe" /c 'exit 23' 2>&1)"
    rc=$?
    [[ $rc -eq 23 || $out == *"exit"*23* ]] || fail "rc=$rc: $(tail -5 <<<"$out")"
}
c_tools() {
    local c bad=0
    for c in steam lutris gamescope mangohud umu-run protontricks gamemoderun scxctl; do
        command -v "$c" >/dev/null || { echo "missing: $c"; bad=1; }
    done
    return $bad
}

# --- registration -----------------------------------------------------------------------------------
register() {
    check sys.os "this is Spirit OS" c_os
    check sys.image "booted from the spirit-os image" c_image
    check sys.boot-done "the boot has finished" c_boot_done
    check sys.failed-system "no failed system units" c_failed_units
    check sys.failed-user "no failed user units" c_failed_units --user
    check sys.not-writable "system directories are not writable for this user" c_not_writable
    check sys.etc-modes "nothing in /etc is world-writable" c_world_writable_etc
    check sys.space "at least 15 GB free on /var" c_space
    check sys.sysctl "kernel settings in effect" c_sysctl
    check sys.thp "huge page settings in effect" c_tmpfiles
    check selinux.enforcing "SELinux enforcing" c_enforcing
    check log.visible "system and audit logs are readable" c_journal_visible
    check kde.session "Plasma Wayland session is up" c_session
    check kde.plasmashell "plasmashell runs, never restarted" c_proc plasmashell plasma-plasmashell.service
    check kde.kwin "kwin runs, never restarted" c_proc kwin_wayland plasma-kwin_wayland.service
    check theme.environment "checks see the session's settings" c_kdedefaults
    check theme.look-and-feel "look-and-feel in effect" c_laf
    check theme.colors "color scheme in effect" c_theme kdeglobals General ColorScheme '[kdeglobals][General]'
    check theme.style "widget style in effect" c_theme kdeglobals KDE widgetStyle '[kdeglobals][KDE]'
    check theme.icons "icon theme in effect" c_theme kdeglobals Icons Theme '[kdeglobals][Icons]'
    check theme.plasma "Plasma theme in effect" c_theme plasmarc Theme name '[plasmarc][Theme]'
    check theme.decoration "decoration theme in effect" c_theme kwinrc org.kde.kdecoration2 theme '[kwinrc][org.kde.kdecoration2]'
    check theme.kwin "KWin draws our decoration" c_kwin_decoration
    check theme.blur "KWin loaded the blur effect" c_kwin_blur
    check theme.glass "every window becomes glass" c_glass_windows
    check theme.panel "our Start menu is on the taskbar" c_panel
    check theme.toggle-bad "spirit-theme refuses a wrong mode" c_toggle_bad
    check theme.toggle "light and back to dark changes ColorScheme" c_toggle
    check wine.prefix "C: drive was made at login" c_prefix
    check wine.binfmt "binfmt entry for Windows programs" c_binfmt
    check wine.binfmt-exec "./program.exe runs" c_binfmt_exec
    check wine.exe64 "64-bit program runs" c_exe x86_64 AMD64
    check wine.exe32 "32-bit program runs" c_exe i386 x86
    check wine.garbage "a broken program is an error" c_exe_broken
    check wine.mime "Windows files open with winapp-run" c_mime
    check wine.double-click "double-click starts a program" c_click
    check wine.names "unsafe C: drive names are refused" c_isolated_name
    check msi.build "test installer built" c_msi_build
    check msi.install "MSI installs its file and registry value" c_msi_install
    check msi.listed "MSI is in Add or Remove Programs" c_msi_listed
    check msi.uninstall "MSI uninstalls cleanly" c_msi_uninstall
    check nsis.install "32-bit NSIS installer, silent" c_nsis_install
    check nsis.menu "it is in the Start menu" c_nsis_menu
    check nsis.launch "its Start menu entry starts it" c_nsis_launch
    check nsis.desktop "one desktop icon, no duplicate .lnk" c_nsis_desktop
    check nsis.uninstall "it uninstalls" c_nsis_uninstall
    check nsis.gone "no dead menu or desktop entries stay behind" c_nsis_gone
    check dotnet.build64 "C# compiler runs (wine-mono), 64-bit target" c_net_build x64
    check dotnet.build32 "C# compiler runs (wine-mono), 32-bit target" c_net_build x86
    check dotnet.run64 ".NET program runs, 64-bit" c_net_run x64 8
    check dotnet.run32 ".NET program runs, 32-bit" c_net_run x86 4
    check ntsync.device "/dev/ntsync usable" c_ntsync_device
    check ntsync.used "Wine uses NTSYNC" c_ntsync_used
    check dxvk.vulkan "a Vulkan device exists" c_vulkan
    check dxvk.negative "the DXVK detector can say no" c_dxvk_negative
    check dxvk.d3d9-64 "64-bit Direct3D 9 is DXVK" c_dxvk_loaded system32 d3d9.dll,Direct3DCreate9
    check dxvk.device11-64 "64-bit Direct3D 11 device" c_dxvk_device x64 d3d11
    check dxvk.device9-64 "64-bit Direct3D 9 object" c_dxvk_device x64 d3d9
    check dxvk32.d3d9 "32-bit Direct3D 9 is DXVK" c_dxvk_loaded syswow64 d3d9.dll,Direct3DCreate9
    check dxvk32.device11 "32-bit Direct3D 11 device" c_dxvk_device x86 d3d11
    check drive.c "C: and Z: exist, C: is in This PC" c_drive_c
    check drive.desktop "This PC and Recycle Bin on the desktop" c_desktop_icons
    check drive.plug "a plugged-in disk gets and loses its letter" c_drive_plug
    check game.wrapper "game-performance passes everything through" c_wrapper game-performance
    check game.dlss "spirit-dlss passes everything through" c_wrapper spirit-dlss
    check game.profile "performance profile only while running" c_profile
    check game.proton "a program runs through the built-in Proton" c_proton_run
    check game.tools "gaming tools present" c_tools
    check flatpak.remote "Flathub is set up" c_flatpak_remote
    check flatpak.apps "game launchers installed" c_flatpaks
    # Last, so that they also cover everything above.
    check selinux.avc-wine "no SELinux denials for Wine or our tools" c_avc_wine
    check selinux.avc-other "no other SELinux denials this boot" c_avc_other
    check kde.qml "no errors from our desktop files" c_plasma_errors
    check kde.coredumps "no KDE coredumps this boot" c_cores_kde
    check sys.coredumps "no coredumps at all this boot" c_cores_any
    check sys.failed-after "still no failed system units" c_failed_units
}

# --- main -----------------------------------------------------------------------------------------------
# shellcheck disable=SC2317,SC2329  # called by the trap
on_exit() {
    local rc=$? dev
    if [[ -f $work/theme-dirty ]]; then in_session spirit-theme dark >/dev/null 2>&1; fi
    if [[ -f $work/msi-dirty ]]; then
        WINEPREFIX="$prefix" WINEDEBUG=-all timeout 60 wine msiexec /x "$msi_code" /qn >/dev/null 2>&1
    fi
    if [[ -f $work/nsis-dirty && -f $nsis_dir/uninstall.exe ]]; then
        T=60 wine_run "$nsis_dir/uninstall.exe" /S >/dev/null 2>&1
    fi
    if [[ -f $work/loop-dev ]]; then
        dev="$(cat "$work/loop-dev")"
        in_session udisksctl unmount --no-user-interaction -b "$dev" >/dev/null 2>&1
        in_session udisksctl loop-delete --no-user-interaction -b "$dev" >/dev/null 2>&1
    fi
    cd / && rm -rf -- "$work"
    if ((finished == 0)); then echo "FAIL harness.aborted: the script stopped early (rc=$rc)"; exit 2; fi
}
trap on_exit EXIT
trap 'exit 130' INT TERM HUP

if ! self_check; then finished=1; exit 3; fi
echo "self-check: every detector rejects bad input"
if [[ ${1:-} == --self-check ]]; then finished=1; exit 0; fi
[[ $# -eq 0 ]] || { echo "usage: $0 [--self-check]" >&2; finished=1; exit 2; }

register
dupes="$(printf '%s\n' "${ids[@]}" | sort | uniq -d)"
[[ -z $dupes ]] || { echo "duplicate check IDs: $dupes"; finished=1; exit 3; }
selected=0
for i in "${!ids[@]}"; do
    [[ ${ids[i]} =~ ${ONLY:-.} ]] || continue
    selected=$((selected + 1))
    run_one "$i"
done
echo "vm-smoke: $pass passed, $fail failed, $skip skipped, of $selected checks (started $started)"
finished=1
((selected > 0 && pass + fail + skip == selected)) || { echo "FAIL harness.count: no or lost checks"; exit 3; }
((fail == 0)) || exit 1
((skip == 0 || ${STRICT:-0} == 0)) || exit 1
