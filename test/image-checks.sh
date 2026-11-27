#!/usr/bin/env bash
# Checks a built Spirit OS image. Runs INSIDE a throwaway container of it:
#
#   podman run --rm -v "$PWD:/src:ro" localhost/spirit-os:latest \
#       bash /src/test/image-checks.sh
#
#   --self-test   prove that the checks can fail: break the container on purpose,
#                 one thing at a time, and require the matching check to FAIL
#   --list        print the check IDs
#   ONLY=regex         run only matching check IDs
#   SKIP_GROUPS=a,b    report those groups as SKIP (groups: the part before ".")
#   STRICT=1           a SKIP counts as a failure
#   SRC=/src           project checkout to compare with ("" = none)
#
# Output: one PASS/FAIL/SKIP line per check. Exit: 0 all good, 1 failures,
# 2 the script itself did not finish, 3 the test harness is broken.
set -uo pipefail
export LC_ALL=C.UTF-8 PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin

SRC="${SRC-/src}"
scratch=/dev/shm/spirit-checks.$$
pass=0 fail=0 skip=0 finished=0
ids=() descs=() funcs=()
wine_lib=/usr/lib64/wine-wow64/wine
[[ -d $wine_lib ]] || wine_lib=/usr/lib64/wine
# Order in which a Plasma session reads configuration (env.sh of kde-settings).
conf_dirs=(/etc/xdg /usr/share/kde-settings/kde-profile/default/xdg)
data_dirs=(/usr/share/kde-settings/kde-profile/default/share /usr/local/share /usr/share)

# --- harness ------------------------------------------------------------------
check() { # <id> <description> <function> [args]: rc 0 pass, 77 skip, else fail
    local id=$1 desc=$2
    shift 2
    ids+=("$id") descs+=("$desc") funcs+=("$(printf '%q ' "$@")")
}
# (No "find | grep -q" under pipefail: grep's early exit can kill find.)
found() { [[ -n $(find "$@" -print -quit 2>/dev/null) ]]; }
skip() { echo "$*"; return 77; }
fail() { echo "$*"; return 1; }
is_group_skipped() { [[ ,${SKIP_GROUPS:-}, == *",${1%%.*},"* ]]; }

run_one() { # <index>
    local i=$1 out rc
    if is_group_skipped "${ids[i]}"; then
        out="group excluded with SKIP_GROUPS" rc=77
    else
        # A check that does not exist, or dies, is rc 127/1: a FAIL, never a pass.
        out="$(eval "${funcs[i]}" 2>&1 </dev/null)"
        rc=$?
    fi
    case $rc in
        0) pass=$((pass + 1)); echo "PASS ${ids[i]}: ${descs[i]}" ;;
        77) skip=$((skip + 1)); echo "SKIP ${ids[i]}: ${descs[i]} (${out//$'\n'/; })" ;;
        *)
            fail=$((fail + 1))
            echo "FAIL ${ids[i]}: ${descs[i]} [rc=$rc]"
            printf '%s\n' "${out:-(no output)}" | head -n "${MAX_LINES:-15}" | sed 's/^/       /'
            ;;
    esac
}

# The harness must turn every kind of bad result into FAIL before it is trusted.
harness_self_check() {
    local p=$pass f=$fail s=$skip o
    local -a si=("${ids[@]}") sd=("${descs[@]}") sf=("${funcs[@]}")
    ids=() descs=() funcs=()
    check h.true "t" true
    check h.false "t" false
    check h.missing "t" no_such_check_function
    check h.skip "t" skip "reason"
    check h.exit "t" exit 5
    for o in "${!ids[@]}"; do SKIP_GROUPS='' run_one "$o"; done >/dev/null
    if ((pass - p != 1 || fail - f != 3 || skip - s != 1)); then
        echo "harness broken: $((pass - p)) pass, $((fail - f)) fail, $((skip - s)) skip" >&2
        finished=1
        exit 3
    fi
    pass=$p fail=$f skip=$s ids=("${si[@]}") descs=("${sd[@]}") funcs=("${sf[@]}")
}

# --- helpers --------------------------------------------------------------------
spirit_scripts() { find /usr/bin /usr/libexec /usr/lib/spirit-os -maxdepth 1 -type f \
    \( -name 'winapp*' -o -name 'spirit-*' -o -name 'game-*' \) 2>/dev/null; }
spirit_units() { find /usr/lib/systemd/system /usr/lib/systemd/user -maxdepth 1 -type f -name 'spirit-*'; }
spirit_desktop_files() { find /usr/share/applications /etc/xdg/autostart -maxdepth 1 -type f \
    \( -name 'winapp*.desktop' -o -name 'spirit-*.desktop' \); }
own_files() { # everything this project adds, plus files it rewrites
    spirit_scripts; spirit_units; spirit_desktop_files
    find /usr/lib/{environment.d,modules-load.d,sysctl.d,tmpfiles.d,tuned,udev/rules.d} \
        /etc/{binfmt.d,xdg/Kvantum} /usr/share/Kvantum/SpiritGlass* \
        /usr/share/plasma/{look-and-feel/org.spiritos*,desktoptheme/spirit*,plasmoids/org.spiritos*} \
        /usr/share/aurorae /usr/share/color-schemes/Spirit* /usr/share/wallpapers/Spirit* \
        /usr/share/icons/SpiritIcons /usr/share/kio/servicemenus/spirit* -type f 2>/dev/null |
        grep -E 'spirit|Spirit|ntsync|wine\.conf|Kvantum'
    ls /etc/xdg/{kdeglobals,plasmarc,kwinrc,mimeapps.list} /usr/lib/os-release
}
kread() { # <file> <group> <key> as a Plasma session of a new user sees it
    local IFS=:
    HOME=/nonexistent XDG_CONFIG_HOME=/nonexistent XDG_CONFIG_DIRS="${conf_dirs[*]}" \
        kreadconfig6 --file "$1" --group "$2" --key "$3"
}
ini_get() { # <file> <literal section header> <key>
    awk -v sec="$2" -v key="$3" '
        /^\[/ { on = ($0 == sec) }
        on && index($0, key "=") == 1 { print substr($0, length(key) + 2); exit }' "$1"
}
expect_eq() { [[ $1 == "$2" ]] || fail "${3:-value}: expected '$2', got '$1'"; }

# --- checks: image ----------------------------------------------------------------
c_lint() { # must run first: later checks leave traces that lint reports
    local out
    out="$(bootc container lint --fatal-warnings 2>&1)" || { echo "$out"; return 1; }
    grep -q 'Checks passed' <<<"$out" || fail "unexpected lint output: $out"
}
c_rpm() { rpm -q --quiet "$1" || fail "package not installed: $1"; }
c_cmd() { command -v "$1" >/dev/null || fail "command not found: $1"; }

c_world_writable() {
    local out
    # Directories on another device are mount points of the container, not image content.
    out="$(find / -xdev \( -path /proc -o -path /sys -o -path /dev -o -path "${SRC:-/nonexistent}" \) -prune \
        -o \( -type f -o -type d \) -perm -0002 ! \( -type d -perm -1000 \) -printf '%y%D %m %u:%g %p\n' |
        awk -v root="$(stat -c %d /)" '{ t = $1; $1 = "" } t ~ /^f/ || t == "d" root { print substr($0, 2) }')"
    [[ -z $out ]] || { echo "$(wc -l <<<"$out") world-writable paths:"; head -8 <<<"$out"; return 1; }
}
c_base_dirs() {
    local d bad=0
    for d in /etc /usr /usr/bin /usr/lib /usr/lib64 /usr/libexec /usr/share /usr/lib/systemd/system \
             /usr/lib/udev/rules.d /etc/xdg /etc/xdg/autostart /etc/binfmt.d; do
        [[ $(stat -c '%a %U:%G' "$d") == "755 root:root" ]] ||
            { stat -c '%a %U:%G %n' "$d"; bad=1; }
    done
    return $bad
}
c_drop_privilege() { # the permission bits as an attacker would use them
    local p made=0
    for p in /etc/ld.so.preload /etc/xdg/autostart/zz.desktop /usr/lib/systemd/system/zz.service /usr/bin/zz; do
        if setpriv --reuid 65534 --regid 65534 --clear-groups touch "$p" 2>/dev/null; then
            echo "an unprivileged user can create $p"
            [[ $p == /etc/ld.so.preload ]] && : >"$p"
            rm -f "$p"
            made=1
        fi
    done
    return $made
}
c_own_modes() {
    local f m bad=0 n=0
    while read -r f; do
        n=$((n + 1))
        m="$(stat -c '%a %U:%G' "$f")"
        case "$m" in
            "644 root:root") ;;
            "755 root:root")
                # Executable only where that is meant.
                [[ $f == /usr/bin/* || $f == /usr/libexec/* || $f == /usr/lib/spirit-os/* ]] ||
                    { echo "$m $f (executable config)"; bad=1; } ;;
            *) echo "$m $f"; bad=1 ;;
        esac
    done < <(own_files | sort -u)
    ((n >= 40)) || fail "only $n files found, the list is wrong"
    return $bad
}
setuid_allowed="/usr/bin/chage /usr/bin/chfn /usr/bin/fusermount /usr/bin/fusermount3 /usr/bin/gpasswd
/usr/bin/grub2-set-bootflag /usr/bin/lockdev /usr/bin/mount /usr/bin/mount.nfs /usr/bin/newgrp
/usr/bin/pam_timestamp_check /usr/bin/passwd /usr/bin/pkexec /usr/bin/su /usr/bin/sudo /usr/bin/umount
/usr/bin/unix_chkpwd /usr/bin/vmware-user-suid-wrapper /usr/lib/polkit-1/polkit-agent-helper-1
/usr/libexec/dbus-1/dbus-daemon-launch-helper /usr/libexec/lxc/lxc-user-nic /usr/libexec/utempter/utempter"
# The NVIDIA base brings two more.
if rpm -q nvidia-modprobe >/dev/null 2>&1; then setuid_allowed+=" /usr/bin/nvidia-modprobe /usr/libexec/Xorg.wrap"; fi
c_setuid() {
    local out
    out="$(find / -xdev \( -path /proc -o -path /sys \) -prune -o -type f -perm /6000 -print |
        grep -vxF -f <(tr -s ' ' '\n' <<<"$setuid_allowed"))"
    [[ -z $out ]] || fail "setuid/setgid files not in the base image's list: $out"
}
c_caps() { # repacking an image (rechunk) can lose these
    local f bad=0
    for f in /usr/bin/newuidmap /usr/bin/newgidmap /usr/bin/kwin_wayland /usr/bin/gamescope; do
        getcap "$f" | grep -q cap_ || { echo "no capability on $f"; bad=1; }
    done
    return $bad
}
c_scripts_parse() {
    local f n=0 bad=0
    while read -r f; do
        n=$((n + 1))
        # /usr/lib/spirit-os holds helpers started through their interpreter.
        [[ -x $f || $f == /usr/lib/spirit-os/* ]] || { echo "not executable: $f"; bad=1; }
        if head -n1 "$f" | grep -q python; then
            python3 -I -c 'import ast,sys; ast.parse(open(sys.argv[1]).read())' "$f" || bad=1
        else
            bash -n "$f" || bad=1
        fi
        if grep -q $'\r' "$f"; then echo "CRLF: $f"; bad=1; fi
    done < <(spirit_scripts)
    ((n >= 6)) || fail "only $n scripts found"
    return $bad
}
c_matches_source() {
    local f rel bad=0 n=0
    [[ -n $SRC && -d $SRC/system_files ]] || skip "project not mounted at '$SRC'" || return
    while read -r f; do
        n=$((n + 1))
        rel="/${f#"$SRC"/system_files/}"
        if [[ ! -e $rel ]]; then echo "missing in image: $rel"; bad=1
        elif ! cmp -s "$f" "$rel"; then echo "differs from the project: $rel"; bad=1; fi
    done < <(find "$SRC/system_files" -type f)
    ((n > 30)) || fail "only $n source files found"
    return $bad
}

# --- checks: systemd ------------------------------------------------------------------
# (stderr carries warnings about file modes; perm.* reports those)
c_enabled() { expect_eq "$(systemctl is-enabled "$1" 2>/dev/null)" enabled "$1"; }
c_enabled_user() { expect_eq "$(systemctl --global is-enabled "$1" 2>/dev/null)" enabled "$1"; }
c_disabled() {
    local s
    s="$(systemctl is-enabled "$1" 2>/dev/null)"
    [[ $s == disabled || $s == masked ]] || fail "$1 is '$s'"
}
c_unit_verify() { # <system|user>
    local args=() units=() out rc
    [[ $1 == system ]] || args=(--user)
    mapfile -t units < <(spirit_units | grep "/systemd/$1/")
    ((${#units[@]} > 0)) || fail "no units found" || return
    mkdir -p "$scratch/rt" && chmod 700 "$scratch/rt"
    out="$(XDG_RUNTIME_DIR="$scratch/rt" systemd-analyze verify --man=no "${args[@]}" "${units[@]}" 2>&1)"
    rc=$?
    # Complaints about base units are not ours; anything naming our units is.
    out="$(grep -E 'spirit|winapp|Failed to (initialize|prepare)' <<<"$out")"
    [[ $rc -eq 0 && -z $out ]] || fail "rc=$rc $out"
}
c_unit_exec() {
    local u p bad=0 n=0
    while read -r u; do
        while read -r p; do
            n=$((n + 1))
            [[ -x $p ]] || { echo "$u runs missing $p"; bad=1; }
        done < <(sed -nE 's/^Exec[A-Za-z]+=[-@:+!]*([^ ]+).*/\1/p' "$u")
    done < <(spirit_units)
    ((n > 0)) || fail "no Exec lines found"
    return $bad
}
c_tmpfiles() {
    local f out rc
    for f in /usr/lib/tmpfiles.d/spirit-*.conf; do
        out="$(systemd-tmpfiles --dry-run --boot --create "$f" 2>&1)"
        rc=$?
        # 65 and 73 are tmpfiles' codes for bad lines; unknown users count too.
        if [[ $rc -eq 65 || $rc -eq 73 ]] || grep -qiE 'unknown|invalid|ignoring|not absolute|failed to (parse|resolve)' <<<"$out"; then
            echo "$f: rc=$rc $out"
            return 1
        fi
    done
}
c_udev() {
    local out
    out="$(udevadm verify --no-summary /usr/lib/udev/rules.d/*spirit*.rules 2>&1)" || fail "$out"
}
c_flatpaks_type() { # a oneshot would hold multi-user.target until the download ends
    expect_eq "$(ini_get /usr/lib/systemd/system/spirit-flatpaks.service '[Service]' Type)" exec Type
}
c_ntsync() {
    grep -qx ntsync /usr/lib/modules-load.d/ntsync.conf || fail "the module is not loaded at boot" || return
    [[ ! -e /usr/lib/udev/rules.d/60-ntsync.rules ]] || fail "obsolete 60-ntsync.rules still present"
}
c_tuned() { # the performance power profile and everything it includes
    local p dir i
    p="$(sed -n 's/^performance=//p' /etc/tuned/ppd.conf)"
    expect_eq "$p" spirit-performance "ppd.conf performance" || return
    while [[ -n $p ]]; do
        dir=''
        for i in /etc/tuned/profiles /usr/lib/tuned/profiles /etc/tuned /usr/lib/tuned; do
            [[ ! -f $i/$p/tuned.conf ]] || { dir=$i/$p; break; }
        done
        [[ -n $dir ]] || fail "TuneD profile not found: $p" || return
        p="$(ini_get "$dir/tuned.conf" '[main]' include)"
    done
}
c_game_hold() {
    [[ -f /usr/lib/spirit-os/game-hold ]] || fail "helper missing" || return
    grep -q /usr/lib/spirit-os/game-hold /usr/bin/game-performance || fail "game-performance does not start it" || return
    /usr/bin/python3 -I -c 'from gi.repository import Gio, GLib' || fail "python3-gobject missing"
}
c_wrapper() { # <program>: passes arguments, output and exit status through
    local out rc
    # shellcheck disable=SC2016  # expanded by the inner shell
    out="$("$1" bash -c 'printf "[%s]" "$@"; exit 37' x "a b" "" "*" 2>/dev/null)"
    rc=$?
    [[ $rc -eq 37 && $out == "[a b][][*]" ]] || fail "rc=$rc output=$out" || return
    "$1" /nonexistent/program 2>/dev/null
    rc=$?
    [[ $rc -eq 127 ]] || fail "missing program gives rc=$rc, expected 127" || return
    "$1" 2>/dev/null
    rc=$?
    [[ $rc -eq 2 ]] || fail "no argument gives rc=$rc, expected 2"
}
c_dlss_env() {
    local n
    n="$(spirit-dlss env | grep -cE '^DXVK_NVAPI_DRS_NGX_DLSS_(SR|RR|FG)_OVERRIDE=on$')"
    expect_eq "$n" 3 "override variables" || return
    expect_eq "$(DXVK_NVAPI_DRS_NGX_DLSS_SR_OVERRIDE=off spirit-dlss printenv DXVK_NVAPI_DRS_NGX_DLSS_SR_OVERRIDE)" off "user value"
}
c_sysctl() {
    local f line bad=0 n=0
    for f in /usr/lib/sysctl.d/*spirit*.conf; do
        while read -r line; do
            n=$((n + 1))
            [[ $line =~ ^-?[a-z0-9_./-]+\ *=\ *[^\ ].*$ ]] || { echo "$f: $line"; bad=1; }
        done < <(grep -vE '^\s*(#|;|$)' "$f")
    done
    ((n > 0)) || fail "no settings found"
    return $bad
}
c_binfmt() {
    expect_eq "$(grep -vhE '^\s*(#|$)' /etc/binfmt.d/wine.conf)" ':windows:M::MZ::/usr/bin/winapp-run:' binfmt || return
    [[ -x /usr/bin/winapp-run ]] || fail "interpreter missing"
}

# --- checks: SELinux, Wine, DXVK -----------------------------------------------------
c_fcontext() { # every 32-bit PE file, every Mono/Gecko PE file
    local n out
    command -v matchpathcon >/dev/null || fail "matchpathcon missing" || return
    mapfile -t files < <(find "$wine_lib/i386-windows" -type f -regextype posix-extended \
        -regex '.*\.(exe|dll|acm|ax|cpl|drv|ocx|sys|tlb)'; find /usr/share/wine/mono -type f -name '*.dll')
    n=${#files[@]}
    ((n > 800)) || fail "only $n files" || return
    out="$(matchpathcon "${files[@]}" | grep -v ':textrel_shlib_t:')"
    [[ -z $out ]] || { echo "$(wc -l <<<"$out") of $n not textrel_shlib_t:"; head -5 <<<"$out"; return 1; }
}
c_fcontext_negative() { # the rule must not cover unrelated files
    local out
    out="$(matchpathcon /usr/bin/winapp-run /usr/bin/wine /usr/lib64/libc.so.6 | grep textrel)"
    [[ -z $out ]] || fail "$out"
}
c_dxvk() { # <dll> <x86-64|x86-32>
    local link t
    link="/etc/alternatives/wine-$1($2)"
    [[ -L $link ]] || fail "no alternative: $link" || return
    t="$(readlink -f "$link")"
    [[ -f $t && $(basename "$t") == dxvk-$1.dll ]] || fail "$link -> $t"
}
c_dxvk_content() { # what Wine really opens contains DXVK code
    local f bad=0
    for f in d3d9 d3d10core d3d11 dxgi; do
        grep -qa 'DXVK' "$wine_lib/x86_64-windows/$f.dll" || { echo "$f.dll is not DXVK"; bad=1; }
    done
    return $bad
}

wine_home=/var/tmp/spirit-check-home
as_user() { # run as an unprivileged user with the environment a session gets
    local env_gen
    mkdir -p "$wine_home/rt" && chown -R 1000:1000 "$wine_home" && chmod 700 "$wine_home/rt"
    mapfile -t env_gen < <(sed -nE '/^[A-Za-z_]+=/p' /usr/lib/environment.d/*spirit*.conf)
    (cd "$wine_home" && timeout 170 setpriv --reuid 1000 --regid 1000 --clear-groups env -i \
        HOME="$wine_home" USER=tester LOGNAME=tester PATH="$PATH" LANG=C.UTF-8 \
        XDG_RUNTIME_DIR="$wine_home/rt" "${env_gen[@]}" "$@")
}
wine_prefix() {
    [[ -f $wine_home/.local/share/winapps/default/system.reg ]] && return
    as_user winapp init 2>&1 | tail -n 20
    [[ -f $wine_home/.local/share/winapps/default/system.reg ]] || fail "winapp init created no prefix"
}
c_wine_run() { # <x86_64|i386> <expected PROCESSOR_ARCHITECTURE>
    local out rc
    wine_prefix || return
    cp "$wine_lib/$1-windows/cmd.exe" "$wine_home/cmd-$1.exe" || return
    out="$(as_user winapp-run "cmd-$1.exe" /c 'echo arch=%PROCESSOR_ARCHITECTURE%& exit 41' 2>&1)"
    rc=$?
    [[ $rc -eq 41 && $out == *"arch=$2"* ]] || fail "rc=$rc output=$out"
}
c_dotnet() { # <x64|x86> <pointer size>
    local out rc csc
    wine_prefix || return
    csc="$(echo /usr/share/wine/mono/wine-mono-*/lib/mono/4.5/csc.exe)"
    cat >"$wine_home/net.cs" <<'EOF'
class P { static int Main() { System.Console.WriteLine("ptr=" + System.IntPtr.Size); return 17; } }
EOF
    rm -f "$wine_home/net-$1.exe"
    out="$(as_user env WINEDEBUG=fixme-all,err+module winapp-run "$csc" /nologo "/platform:$1" "/out:net-$1.exe" net.cs 2>&1)" ||
        { echo "compiler: $out"; return 1; }
    out="$(as_user env WINEDEBUG=fixme-all,err+module winapp-run "net-$1.exe" 2>&1)"
    rc=$?
    [[ $rc -eq 17 && $out == *"ptr=$2"* ]] || fail "rc=$rc output=$out"
}
c_wineserver_ntsync() { grep -qa /dev/ntsync /usr/bin/wineserver64 || fail "wineserver has no NTSYNC support"; }

# --- checks: file types ------------------------------------------------------------------
# The five that must be there, plus whatever else winapp-run.desktop claims.
mapfile -t windows_mimes < <({
    printf '%s\n' application/x-ms-dos-executable application/x-msdownload \
        application/vnd.microsoft.portable-executable application/x-msi application/x-ms-shortcut
    ini_get /usr/share/applications/winapp-run.desktop '[Desktop Entry]' MimeType 2>/dev/null | tr ';' '\n'
} | grep . | sort -u)
mime_lists() { # in the order a KDE session consults them
    local d
    for d in "${conf_dirs[@]}"; do printf '%s\n' "$d/kde-mimeapps.list" "$d/mimeapps.list"; done
    for d in "${data_dirs[@]}"; do printf '%s\n' "$d/applications/kde-mimeapps.list" "$d/applications/mimeapps.list"; done
}
c_mime_winner() { # <mime>
    local l v
    while read -r l; do
        [[ -f $l ]] || continue
        v="$(ini_get "$l" '[Default Applications]' "$1")"
        [[ -n $v ]] || continue
        [[ ${v%%;*} == winapp-run.desktop ]] || fail "$l decides: $v"
        return
    done < <(mime_lists)
    fail "no list sets a default"
}
c_mime_no_rival() { # no list anywhere disagrees or removes the association
    local l m v bad=0 n=0
    while read -r l; do
        n=$((n + 1))
        for m in "${windows_mimes[@]}"; do
            v="$(ini_get "$l" '[Default Applications]' "$m")"
            [[ -z $v || ${v%%;*} == winapp-run.desktop ]] || { echo "$l: $m=$v"; bad=1; }
            v="$(ini_get "$l" '[Removed Associations]' "$m")"
            [[ $v != *winapp-run* ]] || { echo "$l removes $m"; bad=1; }
        done
    done < <(find /etc /usr -xdev \( -name 'mimeapps.list' -o -name '*-mimeapps.list' -o -name defaults.list \) 2>/dev/null)
    ((n > 0)) || fail "no lists found"
    return $bad
}
c_mime_detect() { # <extension>: a real file of this kind gets a type we handle
    local f="$scratch/sample.$1" t
    mkdir -p "$scratch"
    case $1 in
        exe) cp "$wine_lib/i386-windows/cmd.exe" "$f" ;;
        msi) cp /usr/share/wine/gecko/wine-gecko-*-x86.msi "$f" ;;
        lnk) printf 'L\0\0\0\001\024\002\0\0\0\0\0\300\0\0\0\0\0\0F' >"$f"; head -c 60 /dev/zero >>"$f" ;;
        bat) printf '@echo off\r\n' >"$f" ;;
        *) fail "unknown sample $1"; return ;;
    esac || return
    # GIO reads the same shared MIME database as KDE; xdg-mime may fall back to "file".
    t="$(gio info -a standard::content-type "$f" | sed -n 's/.*standard::content-type: //p')"
    rm -f "$f"
    [[ -n $t && " ${windows_mimes[*]} " == *" $t "* ]] || fail "type of .$1 is '$t'"
}
c_mime_desktop() {
    local m list
    list="$(ini_get /usr/share/applications/winapp-run.desktop '[Desktop Entry]' MimeType)"
    for m in "${windows_mimes[@]}"; do
        [[ ";$list" == *";$m;"* ]] || fail "winapp-run.desktop does not declare $m" || return
        grep -qE "^$m=.*winapp-run.desktop" /usr/share/applications/mimeinfo.cache ||
            fail "mimeinfo.cache lacks $m" || return
    done
}

# --- checks: KDE ------------------------------------------------------------------------
laf_dir=/usr/share/plasma/look-and-feel
laf() { ini_get "$laf_dir/$1/contents/defaults" "$2" "$3"; }
c_kde_eq() { expect_eq "$(kread "$1" "$2" "$3")" "$4" "$1 [$2] $3"; }
c_kde_like_laf() { # <file> <group> <key> <literal defaults section> [key there]
    local want
    want="$(laf org.spiritos.dark.desktop "$4" "${5:-$3}")"
    [[ -n $want ]] || fail "look-and-feel does not set $4 ${5:-$3}" || return
    expect_eq "$(kread "$1" "$2" "$3")" "$want" "$1 [$2] $3"
}
c_kde_blur() {
    expect_eq "$(kread kwinrc Plugins spiritblurEnabled)" true spiritblurEnabled || return
    expect_eq "$(kread kwinrc Plugins org.spiritos.glassEnabled)" true glassEnabled || return
    [[ -x /usr/lib64/qt6/plugins/kwin/effects/plugins/spiritblur.so ]] || fail "spiritblur.so missing" || return
    ! ldd /usr/lib64/qt6/plugins/kwin/effects/plugins/spiritblur.so | grep 'not found' || fail "spiritblur.so lacks libraries"
}
c_addressbar() {
    grep -qa 'USERPROFILE\|U.S.E.R.P.R.O.F.I.L.E' /usr/lib64/libKF6KIOFileWidgets.so.6.*.* || fail "not our address bar" || return
    ! ldd /usr/lib64/libKF6KIOFileWidgets.so.6 | grep 'not found' || fail "lacks libraries"
}
c_proton() {
    local d
    d="$(echo /usr/share/steam/compatibilitytools.d/GE-Proton*)"
    [[ -x $d/proton && -f $d/toolmanifest.vdf && -x $d/files/bin/wine ]] || fail "Proton incomplete: $d" || return
    [[ -f $(echo /usr/share/spirit-os/umu/steamrt*/mtree.txt.gz) ]] || fail "the Proton runtime is missing"
}
c_gpu() { # drivers of the edition; AMD and Intel are in both
    local f
    for f in /usr/lib64/libvulkan_radeon.so /usr/lib64/libvulkan_intel.so /usr/lib/libvulkan_radeon.so; do
        [[ -e $f ]] || fail "missing $f" || return
    done
    found /usr/lib/firmware/amdgpu -name '*.bin*' || fail "no amdgpu firmware" || return
    rpm -q kmod-nvidia >/dev/null 2>&1 || return 0
    found /usr/lib/modules -name 'nvidia-drm.ko*' || fail "no nvidia kernel module" || return
    [[ -e /usr/lib64/libGLX_nvidia.so.0 && -e /usr/lib/libGLX_nvidia.so.0 ]] || fail "no nvidia GL, 64 and 32 bit" || return
    grep -rqs 'nvidia' /usr/lib/bootc/kargs.d /usr/lib/modprobe.d || fail "nouveau is not turned off for nvidia"
}
c_oobe() {
    systemctl is-enabled spirit-oobe.service >/dev/null || fail "not enabled" || return
    python3 -c 'import PyQt6.QtQml, PyQt6.QtQuick' || fail "PyQt6" || return
    (cd /usr/lib/spirit-os/setup && QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
        SPIRIT_SHOT=/var/tmp/spirit-shot PYTHONDONTWRITEBYTECODE=1 timeout 90 python3 main.py --oobe --demo) || fail "first-start screens do not load" || return
    [[ -s /var/tmp/spirit-shot-6.png ]] || fail "no page was drawn" || return
    rm -f /var/tmp/spirit-shot-*
    # Setup itself runs from this image too, on the installation medium.
    (cd /usr/lib/spirit-os/setup && QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
        SPIRIT_SHOT=/var/tmp/spirit-shot PYTHONDONTWRITEBYTECODE=1 timeout 90 python3 main.py --install --demo) || fail "Setup screens do not load" || return
    [[ -s /var/tmp/spirit-shot-6.png ]] || fail "no Setup page was drawn"
}
c_no_base_name() { # on screen, except the "Based on Bazzite" credit (brand.credits)
    local out
    out="$(grep -is bazzite /usr/share/ublue-os/motd/*.md /etc/xdg/kcm-about-distrorc /etc/motd | grep -v ':Variant=Based on Bazzite$')"
    [[ -z $out ]] || fail "$out"
}
c_kde_font() {
    local v
    v="$(kread kdeglobals General font)"
    [[ -n $(fc-list ":family=${v%%,*}") ]] || fail "font '${v%%,*}' is not installed"
}
c_kvantum() {
    local t
    t="$(ini_get /etc/xdg/Kvantum/kvantum.kvconfig '[General]' theme)"
    [[ -n $t ]] || fail "no Kvantum theme set" || return
    for t in "$t" "${t}Dark"; do
        [[ -s /usr/share/Kvantum/$t/$t.kvconfig && -s /usr/share/Kvantum/$t/$t.svg ]] ||
            fail "Kvantum theme incomplete: $t" || return
    done
    found /usr/lib64/qt6/plugins/styles -name 'libkvantum.so' || fail "Kvantum Qt 6 style plugin missing"
}
c_laf_meta() { # <package>
    local m="$laf_dir/$1/metadata.json"
    jq -e --arg id "$1" '.KPlugin.Id == $id and .KPackageStructure == "Plasma/LookAndFeel"
        and (.KPlugin.License | length > 0)' "$m" >/dev/null || fail "bad metadata: $m"
}
c_laf_assets() { # everything named in defaults exists
    local p=$1 v d lib
    v="$(laf "$p" '[kdeglobals][General]' ColorScheme)"
    [[ -n $v && -f /usr/share/color-schemes/$v.colors ]] || fail "color scheme '$v'" || return
    v="$(laf "$p" '[kdeglobals][Icons]' Theme)"
    [[ -n $v && -f /usr/share/icons/$v/index.theme ]] || fail "icon theme '$v'" || return
    v="$(laf "$p" '[plasmarc][Theme]' name)"
    [[ -n $v && -f /usr/share/plasma/desktoptheme/$v/metadata.json ]] || fail "Plasma theme '$v'" || return
    v="$(laf "$p" '[Wallpaper]' Image)"
    [[ -n $v ]] || fail "no wallpaper" || return
    found "/usr/share/wallpapers/$v/contents/images" -type f -size +10k || fail "wallpaper '$v'" || return
    v="$(laf "$p" '[kcminputrc][Mouse]' cursorTheme)"
    [[ -d /usr/share/icons/$v/cursors ]] || fail "cursor theme '$v'" || return
    lib="$(laf "$p" '[kwinrc][org.kde.kdecoration2]' library)"
    [[ -n $lib ]] || fail "no decoration plugin" || return
    found /usr/lib64/qt6/plugins -name "$lib.so" || fail "decoration plugin '$lib'" || return
    v="$(laf "$p" '[kwinrc][org.kde.kdecoration2]' theme)"
    if [[ $v == __aurorae__svg__* ]]; then
        d="/usr/share/aurorae/themes/${v#__aurorae__svg__}"
        [[ -s $d/decoration.svg && -s $d/${v#__aurorae__svg__}rc ]] || fail "aurorae theme '$d'" || return
    fi
    v="$(laf "$p" '[kwinrc][WindowSwitcher]' LayoutName)"
    [[ -z $v ]] || found /usr/share/kwin*/tabbox -maxdepth 1 -name "$v" || fail "switcher '$v'"
}
c_laf_layout() {
    local p=$1 w f bad=0 n=0
    f="$laf_dir/$p/contents/layouts/org.kde.plasma.desktop-layout.js"
    [[ -s $f ]] || fail "no layout" || return
    while read -r w; do
        n=$((n + 1))
        [[ -d /usr/share/plasma/plasmoids/$w || -f /usr/lib64/qt6/plugins/plasma/applets/$w.so ]] ||
            { echo "widget not installed: $w"; bad=1; }
    done < <(grep -oE 'addWidget\("[^"]+' "$f" | cut -d'"' -f2)
    ((n >= 4)) || fail "only $n widgets" || return
    while read -r w; do
        [[ -f /usr/share/applications/$w ]] || { echo "launcher not installed: $w"; bad=1; }
    done < <(grep -oE 'applications:[^"]+\.desktop' "$f" | cut -d: -f2)
    while read -r w; do
        [[ -e $w ]] || { echo "missing file: $w"; bad=1; }
    done < <(grep -oE 'file:///[^"]+' "$f" | sed 's#^file://##')
    return $bad
}
c_favorites() {
    local f=${conf_dirs[1]}/kicker-extra-favoritesrc v a bad=0 n=0
    v="$(sed -n 's/^Prepend=//p' "$f")"
    for a in ${v//;/ }; do
        n=$((n + 1))
        case $a in
            preferred:* | com.heroicgameslauncher.hgl.desktop | io.github.kolunmi.Bazaar.desktop) ;; # Flatpaks
            *) [[ -f /usr/share/applications/$a ]] || { echo "pinned but not installed: $a"; bad=1; } ;;
        esac
    done
    ((n >= 5)) || fail "only $n pinned apps"
    return $bad
}
c_json() {
    local f bad=0 n=0
    while read -r f; do
        n=$((n + 1))
        jq -e . "$f" >/dev/null || { echo "invalid JSON: $f"; bad=1; }
    done < <(find /usr/share/plasma /usr/share/wallpapers -path '*pirit*' -name '*.json')
    ((n >= 4)) || fail "only $n files"
    return $bad
}
c_xml() {
    local bad=0 n=0 f
    while read -r f; do
        n=$((n + 1))
        python3 -I -c 'import sys,xml.dom.minidom as m; m.parse(sys.argv[1])' "$f" 2>/dev/null || { echo "broken XML: $f"; bad=1; }
    done < <(find /usr/share/plasma /usr/share/aurorae /usr/share/icons/hicolor/scalable/apps \
        -path '*pirit*' \( -name '*.svg' -o -name '*.xml' \))
    ((n >= 10)) || fail "only $n files"
    return $bad
}
c_icons() {
    local out
    [[ -f /usr/share/icons/SpiritIcons/index.theme ]] || fail "no SpiritIcons" || return
    out="$(find /usr/share/icons/SpiritIcons -xtype l)"
    [[ -z $out ]] || fail "broken links: $(head -3 <<<"$out")" || return
    (($(find /usr/share/icons/SpiritIcons -type l | wc -l) >= 3)) || fail "theme empty" || return
    [[ -f /usr/share/icons/Fluent-yellow-dark/index.theme ]] || fail "no Fluent icons"
}

# --- checks: desktop files --------------------------------------------------------------------
c_desktop_valid() {
    local f bad=0 n=0 exe
    while read -r f; do
        n=$((n + 1))
        desktop-file-validate "$f" || bad=1
        exe="$(sed -nE 's/^Exec=([^ ]+).*/\1/p' "$f" | head -1)"
        command -v "$exe" >/dev/null || { echo "$f runs missing '$exe'"; bad=1; }
    done < <(spirit_desktop_files)
    ((n >= 4)) || fail "only $n files"
    return $bad
}
c_servicemenu() { # KIO menus are not Application entries, so check their own rules
    local f a exe bad=0 n=0
    while read -r f; do
        n=$((n + 1))
        [[ -n $(ini_get "$f" '[Desktop Entry]' MimeType) ]] || { echo "$f: no MimeType"; bad=1; }
        for a in $(ini_get "$f" '[Desktop Entry]' Actions | tr ';' ' '); do
            exe="$(ini_get "$f" "[Desktop Action $a]" Exec)"
            [[ -n $exe && -n $(ini_get "$f" "[Desktop Action $a]" Name) ]] || { echo "$f: action '$a' incomplete"; bad=1; continue; }
            command -v "${exe%% *}" >/dev/null || { echo "$f: '${exe%% *}' missing"; bad=1; }
        done
    done < <(find /usr/share/kio/servicemenus -name 'spirit-*.desktop')
    ((n > 0)) || fail "no service menu"
    return $bad
}
c_autostart() {
    local out
    out="$(find /etc/xdg/autostart /etc/skel/.config/autostart -name '*.desktop' 2>/dev/null |
        grep -iE 'bazzite|yafti|portal|announcement')"
    # Steam (through its bazzite-steam wrapper) does not start by itself either.
    out+="$(grep -rlE '^Exec=.*(bazzite|yafti|ublue|steam)' /etc/xdg/autostart /etc/skel/.config/autostart 2>/dev/null)"
    [[ -z $out ]] || fail "leftover autostart: $out"
}
c_drives_base() {
    [[ -x /usr/libexec/spirit-mount-drives ]] || fail "spirit-mount-drives cannot run" || return
    python3 -c 'import ast,sys; ast.parse(open("/usr/libexec/spirit-mount-drives").read())' || fail "syntax" || return
    ! systemctl is-enabled --quiet ublue-os-media-automount.service || fail "both automounts are on"
}
c_autostart_ours() { [[ -f /etc/xdg/autostart/winapp-init.desktop ]] || fail "winapp-init autostart missing"; }

# --- checks: name and branding --------------------------------------------------------------
osr() { sed -nE "s/^$1=\"?([^\"]*)\"?$/\1/p" /usr/lib/os-release; }
c_osr() { expect_eq "$(osr "$1")" "$2" "$1"; }
c_osr_keep() { # tools look these up; changing them breaks updates
    [[ -n $(osr ID) && $(osr ID_LIKE) == *fedora* && -n $(osr VERSION_ID) && -n $(osr OSTREE_VERSION) ]] ||
        fail "ID/ID_LIKE/VERSION_ID/OSTREE_VERSION: $(osr ID)/$(osr ID_LIKE)/$(osr VERSION_ID)/$(osr OSTREE_VERSION)"
}
c_logo() { found /usr/share/icons/hicolor /usr/share/pixmaps -name "$(osr LOGO).*" || fail "no icon '$(osr LOGO)'"; }
c_hostname() { local h; h="$(osr DEFAULT_HOSTNAME)"; ((${#h} > 0 && ${#h} <= 20)) || fail "hostname '$h'"; }
c_brand_url() { # users must not be sent to the base project for our bugs
    local v
    v="$(osr "$1")"
    [[ -n $v && ! $v =~ bazzite|ublue ]] || fail "$1='$v'"
}
c_brand_file() { # <file> <regex that must not match>
    [[ -e $1 ]] || skip "not in image: $1" || return
    local out
    out="$(grep -nE "$2" "$1")"
    [[ -z $out ]] || fail "$1: $out"
}
c_brand_menu() {
    local f out=''
    for f in /usr/share/applications/*.desktop; do
        grep -qE '^Name=.*[Bb]azzite' "$f" && ! grep -qE '^(NoDisplay|Hidden)=true' "$f" && out+="$f "
    done
    [[ -z $out ]] || fail "visible menu entries named Bazzite: $out"
}
c_gtk_theme() { # GTK and libadwaita programs (Store, Lutris) take the desktop's look
    local v out
    [[ $(GSETTINGS_BACKEND=memory gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null) == "'Breeze'" ]] ||
        fail "GTK theme default is not Breeze" || return
    for v in 3 4; do
        grep -qx 'gtk-theme-name=Breeze' "/etc/skel/.config/gtk-$v.0/settings.ini" || fail "gtk-$v.0: no theme for new users" || return
        [[ -s /etc/skel/.config/gtk-$v.0/colors.css ]] || fail "gtk-$v.0: no colors for new users" || return
        out="$(python3 -I - "$v" "/etc/skel/.config/gtk-$v.0" 2>&1 <<'EOF'
import sys, gi
gi.require_version("Gtk", sys.argv[1] + ".0")
from gi.repository import Gtk
d, errs = sys.argv[2], []
css = (open(d + "/colors.css").read() + open(d + "/gtk.css").read())
css = "\n".join(l for l in css.splitlines() if not l.startswith("@import"))
p = Gtk.CssProvider()
p.connect("parsing-error", lambda pr, sec, e: errs.append(e.message))
p.load_from_string(css) if sys.argv[1] == "4" else p.load_from_data(css.encode())
print("ERR", errs) if errs else print("OK")
EOF
)"
        [[ $out == *OK ]] || fail "gtk-$v.0/gtk.css: $out" || return
    done
    grep -q -- '--window-bg-color: @theme_bg_color_breeze' /etc/skel/.config/gtk-4.0/gtk.css || fail "libadwaita colors not passed on"
}
c_credits() { # Bazzite is credited: About this System, fastfetch, Welcome
    grep -qx 'Variant=Based on Bazzite' /etc/xdg/kcm-about-distrorc || fail "not in About this System" || return
    fastfetch -c /etc/xdg/fastfetch/config.jsonc --pipe --logo none 2>/dev/null | grep -q 'based on Bazzite' || fail "not in fastfetch" || return
    grep -q '"Based on Bazzite"' /usr/lib/spirit-os/welcome/Main.qml || fail "not in Welcome"
}
c_idle_memory() { # only what no one notices is off; what people use without asking stays on
    local a
    for a in org.kde.kunifiedpush-distributor gmenudbusmenuproxy; do
        grep -q '^Hidden=true' "/etc/xdg/autostart/$a.desktop" || fail "$a starts at sign-in" || return
    done
    [[ ! -e /usr/lib/systemd/user/graphical-session.target.wants/kunifiedpush-distributor.service ]] || fail "kunifiedpush runs" || return
    grep -qs '^InputMethod.*plasma.keyboard' /usr/share/kde-settings/kde-profile/default/xdg/kwinrc /etc/xdg/kwinrc || fail "no on-screen keyboard for touch screens" || return
    for a in org.kde.kdeconnect.daemon input-remapper-autoload; do
        ! grep -q '^Hidden=true' "/etc/xdg/autostart/$a.desktop" || fail "$a is off" || return
    done
    [[ $(systemctl is-enabled input-remapper.service 2>/dev/null) == enabled ]] || fail "input-remapper presets do not load"
}
c_setup_tools() { # every program Setup runs is there (the base dropped sgdisk once)
    local c miss=""
    for c in $(grep -ohE '(run|check_output|subprocess\.run)\(\[?"[a-z][a-z0-9._-]+"' /usr/lib/spirit-os/setup/*.py 2>/dev/null \
            | grep -oE '"[a-z][a-z0-9._-]+"' | tr -d '"' | sort -u) sgdisk parted cryptsetup mkfs.btrfs; do
        command -v "$c" >/dev/null || miss+=" $c"
    done
    [[ -z $miss ]] || fail "missing:$miss"
}
c_follows_bazzite() { # installed systems build again on each new Bazzite (spirit-update)
    local env=/usr/share/spirit-os/build.env src=/usr/share/spirit-os/source BASE_IMAGE='' BASE_TAG='' BASE_CREATED='' EDITION=''
    # shellcheck source=/dev/null
    . "$env" 2>/dev/null || fail "no $env" || return
    [[ $BASE_IMAGE == ghcr.io/ublue-os/bazzite* && -n $BASE_TAG && $EDITION =~ ^(amd|nvidia)$ ]] || fail "bad $env" || return
    date -d "$BASE_CREATED" >/dev/null 2>&1 || fail "no base date in $env" || return
    local f
    for f in Containerfile .containerignore build_files/build.sh build_files/compile.sh setup/app/main.py; do
        cmp -s "$src/$f" "/src/$f" || fail "$src/$f differs from the source" || return
    done
    diff -rq "$src/system_files" /src/system_files -x __pycache__ >/dev/null || fail "$src/system_files differs" || return
    bash -n /usr/libexec/spirit-update || fail "spirit-update does not parse" || return
    expect_eq "$(systemctl is-enabled spirit-update.timer 2>/dev/null)" enabled spirit-update.timer || return
    [[ $(jq -r '.modules.system.disable' /etc/uupd/config.json) == true ]] || fail "uupd would put plain Bazzite on" || return
    uupd config-dump 2>/dev/null | jq -e '.modules.system.disable and (.modules.flatpak.disable | not)' >/dev/null || fail "uupd does not read the setting" || return
    jq -e --arg r "${BASE_IMAGE%/*}" '[.transports.docker | to_entries[] | select(.key | startswith($r)) | .value[].type] | all(. == "sigstoreSigned") and length > 0' \
        /etc/containers/policy.json >/dev/null || fail "the base is not signature-checked" || return
}
c_bootlogo() { # the start-up screen shows our mark, from the start-up image itself
    local wm=usr/share/plymouth/themes/spinner/watermark.png f
    [[ $(file -b "/$wm") == "PNG image data, 210 x 48"* ]] || fail "not our mark: $(file -b "/$wm")" || return
    for f in /usr/lib/modules/*/initramfs.img; do
        cmp -s <(lsinitrd -f "$wm" "$f" 2>/dev/null) "/$wm" || fail "$f still has the base's mark" || return
    done
}
c_fastfetch() { # plain "fastfetch" shows our logo and edition, not the base's
    local out logo
    out="$(grep -rhE '^\s*alias (fastfetch|neofetch)=.*(-c|--config|bazzite)' /etc/profile.d /etc/bashrc 2>/dev/null)"
    [[ -z $out ]] || fail "an alias still chooses another setup: $out" || return
    logo="$(sed -nE 's/.*"source": "([^"]+)".*/\1/p' /etc/xdg/fastfetch/config.jsonc)"
    [[ $logo == /usr/share/spirit-os/* && -s $logo ]] || fail "logo '$logo'" || return
    mkdir -p "$scratch/home"
    out="$(HOME="$scratch/home" fastfetch --pipe 2>&1)"
    [[ $out == *"Spirit OS ("* ]] || fail "no edition line: $(head -c 400 <<<"$out")" || return
    [[ ! $out =~ bazzite: ]] || fail "base image named: $(grep -m1 bazzite <<<"$out")"
}
c_luks_boot() { # Setup can encrypt the system: the start-up image must unlock it
    local f out
    f="$(find /usr/lib/modules -maxdepth 2 -name initramfs.img | head -n 1)"
    [[ -s $f ]] || fail "no initramfs" || return
    out="$(lsinitrd "$f")"
    grep -q 'usr/bin/systemd-cryptsetup$' <<<"$out" || fail "no systemd-cryptsetup in the initramfs" || return
    grep -q 'systemd-cryptsetup-generator$' <<<"$out" || fail "no cryptsetup generator in the initramfs" || return
    grep -qE '/dm-crypt\.ko' <<<"$out" || find /usr/lib/modules -path '*/kernel/drivers/md/dm-crypt.ko*' | grep -q . ||
        fail "no dm-crypt module"
}
c_welcome() { # the Welcome window loads, and what it starts is there
    local id out
    for id in systemsettings io.github.rfrench3.bazzite-updater io.github.kolunmi.Bazaar org.kde.kinfocenter steam winapp-settings; do
        [[ -f /usr/share/applications/$id.desktop ]] || fail "Welcome starts a missing app: $id" || return
    done
    [[ -f /etc/xdg/autostart/spirit-welcome.desktop && -x /usr/bin/spirit-welcome ]] || fail "not started at sign-in" || return
    mkdir -p "$scratch/home"
    out="$(HOME="$scratch/home" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software SPIRIT_SHOT=/var/tmp/spirit-welcome \
        timeout 60 spirit-welcome 2>&1)" || fail "does not start: $(tail -n 5 <<<"$out")" || return
    [[ -s /var/tmp/spirit-welcome-1.png ]] || fail "no window: $(tail -n 5 <<<"$out")" || return
    ! grep -qiE 'qml.*(error|ReferenceError|TypeError)|is not defined' <<<"$out" || fail "QML: $(grep -iE 'error|not defined' <<<"$out" | head -3)"
}
c_languages() { # Setup, Welcome and Firefox speak every language Setup offers
    local out code
    out="$(python3 -I /src/test/check-translations.py /usr/lib/spirit-os/setup /usr/lib/spirit-os/welcome 2>&1)" || fail "$out" || return
    rpm -q firefox-langpacks >/dev/null || fail "no Firefox language packs" || return
    for code in ro de fr es-ES it pt-PT pt-BR nl pl cs hu sv-SE da "fi" nb-NO tr el uk bg en-GB; do
        [[ -e /usr/lib64/firefox/langpacks/langpack-$code@firefox.mozilla.org.xpi ]] || fail "Firefox has no $code" || return
    done
    for code in de_DE el_GR; do
        mkdir -p "$scratch/home-$code"
        out="$(HOME="$scratch/home-$code" LANG=$code.UTF-8 LANGUAGE='' QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
            SPIRIT_SHOT=/var/tmp/spirit-welcome-$code timeout 60 spirit-welcome 2>&1)" || fail "Welcome in $code: $(tail -n 3 <<<"$out")" || return
        [[ -s /var/tmp/spirit-welcome-$code-2.png ]] || fail "Welcome in $code drew nothing" || return
        ! grep -qiE 'qml.*(error|ReferenceError|TypeError)|is not defined' <<<"$out" || fail "Welcome in $code: $(grep -iE 'error|not defined' <<<"$out" | head -3)" || return
    done
    out="$(cd /usr/lib/spirit-os/welcome && LANG=de_DE.UTF-8 LANGUAGE='' python3 -I -c 'import sys; sys.path.insert(0, "."); import i18n; print(i18n.table()["Dark mode"])')"
    [[ $out == "Dunkler Modus" ]] || fail "Welcome does not follow the account's language: $out"
}
c_medium() { # started from the medium, Setup or a live desktop; installed, nothing
    local g=/usr/lib/systemd/system-generators/spirit-medium-generator d="$scratch/gen"
    rm -rf "$d"; mkdir -p "$d"/{n,e,l}
    SPIRIT_CMDLINE="quiet rhgb" "$g" "$d/n" "$d/e" "$d/l"
    [[ -z $(find "$d" -mindepth 2) ]] || fail "acts on an installed system" || return
    SPIRIT_CMDLINE="root=spiritlive:X spirit.mode=install" "$g" "$d/n" "$d/e" "$d/l"
    [[ $(readlink "$d/e/plasmalogin.service") == /dev/null && $(readlink "$d/e/spirit-oobe.service") == /dev/null ]] ||
        fail "install: sign-in screen or first start not stopped" || return
    [[ $(readlink "$d/e/kmsconvt@tty1.service") == /dev/null ]] || fail "install: the console keeps the screen of tty1" || return
    [[ -L $d/n/graphical.target.wants/spirit-installer.service && -L $d/n/multi-user.target.wants/spirit-medium.service ]] ||
        fail "install: Setup not started" || return
    rm -rf "$d"; mkdir -p "$d"/{n,e,l}
    SPIRIT_CMDLINE="spirit.mode=live" "$g" "$d/n" "$d/e" "$d/l"
    [[ ! -e $d/e/plasmalogin.service && ! -e $d/n/graphical.target.wants/spirit-installer.service ]] ||
        fail "live: no desktop" || return
    [[ $(readlink "$d/e/spirit-mount-drives.service") == /dev/null ]] || fail "live: would mount the PC's disks"
}
c_licenses() {
    local p f bad=0
    for p in kvantum papirus-icon-theme rsms-inter-fonts wine-core wine-dxvk; do
        f="$(rpm -qL "$p" | head -1)"
        [[ -s $f ]] || { echo "$p: no license text"; bad=1; }
    done
    return $bad
}
c_kvantum_notice() { # derived theme of a GPL-3 work: say so next to it
    [[ -s /usr/share/Kvantum/SpiritGlass/COPYING || -s /usr/share/licenses/spirit-os/COPYING ||
        -s /usr/share/licenses/spirit-os/NOTICE ]] ||
        fail "SpiritGlass is derived from KvArc (GPL-3.0); no notice shipped (/usr/share/licenses/spirit-os/NOTICE)"
}

# --- checks: secrets and release --------------------------------------------------------------
c_no_test_user() {
    local out=''
    getent passwd tester >/dev/null && out+="user tester; "
    [[ -e /etc/plasma-setup-done ]] && out+="first-boot wizard disabled; "
    grep -rqsE '^\s*User=.' /etc/plasmalogin.conf /etc/plasmalogin.conf.d /etc/sddm.conf /etc/sddm.conf.d && out+="autologin; "
    [[ -z $(find / -xdev \( -path /proc -o -path "${SRC:-/nonexistent}" \) -prune -o -name 'vm-config.toml' -print) ]] || out+="vm-config.toml; "
    [[ -z $out ]] || fail "test image content: $out"
}
c_no_secrets() {
    local out
    out="$(awk -F: '$2 ~ /^\$/ { print "password set for " $1 }' /etc/shadow
        find /root /home /var/home /etc/ssh /usr/etc/ssh -xdev \( -name authorized_keys -o -name 'ssh_host_*_key' \
            -o -name 'id_*' -o -name .netrc -o -name auth.json \) 2>/dev/null
        find /etc/ostree /run/ostree /etc/containers -name auth.json 2>/dev/null
        grep -rlsE 'BEGIN (OPENSSH|EC|RSA|ENCRYPTED)? ?(SIGSTORE )?PRIVATE KEY' /etc /usr/lib/spirit-os /usr/share/ublue-os 2>/dev/null
        [[ ! -s /etc/machine-id || $(cat /etc/machine-id) == uninitialized ]] || echo "machine-id is baked in")"
    [[ -z $out ]] || fail "$out"
}
c_nopasswd() {
    local out
    out="$(grep -rsE '^[^#]*NOPASSWD' /etc/sudoers /etc/sudoers.d)"
    [[ -z $out ]] || fail "$out"
}
c_selinux_config() { expect_eq "$(sed -n 's/^SELINUX=//p' /etc/selinux/config)" enforcing SELINUX; }
c_image_info() { # rollback and update tools offer what is written here
    local ref
    ref="$(jq -r '."image-ref"' /usr/share/ublue-os/image-info.json)"
    [[ $ref != *localhost/* ]] || skip "local build, not for publishing" || return
    [[ $ref != *ghcr.io/ublue-os/* ]] || fail "image-ref is $ref: rollback-helper and the updater lead users off Spirit OS"
}
c_sigpolicy() { # some registry scope other than the base's must demand a signature
    [[ $(jq -r '."image-ref"' /usr/share/ublue-os/image-info.json) != *localhost/* ]] ||
        skip "local build, not for publishing" || return
    jq -e '.transports.docker | to_entries | map(select(.key | test("spirit-os")))
        | any(.value[0].type == "sigstoreSigned")' /etc/containers/policy.json >/dev/null ||
        fail "policy.json has no sigstoreSigned rule for the spirit-os image: updates are not verified"
}
c_base_signed_policy() { # must stay: verifies the base project's images
    jq -e '.transports.docker["ghcr.io/ublue-os"][0].type == "sigstoreSigned"' /etc/containers/policy.json >/dev/null ||
        fail "base signature rule lost"
}

# --- registration ------------------------------------------------------------------------------
check lint.bootc "bootc container lint is clean, warnings included" c_lint
for p in wine wine-core wine-mono mingw32-wine-gecko mingw64-wine-gecko wine-dxvk wine-dxvk-d3d9 \
         winetricks cabextract samba-winbind-clients gamemode aurorae kvantum papirus-icon-theme rsms-inter-fonts; do
    check "pkg.$p" "package $p" c_rpm "$p"
done
for c in wine wineserver wineboot winecfg winetricks steam lutris gamescope mangohud umu-run protontricks vulkaninfo \
         gamemoderun scxctl flatpak jq findmnt kreadconfig6 plasma-apply-lookandfeel plasma-apply-wallpaperimage \
         winapp winapp-run game-performance spirit-drives spirit-theme spirit-dlss; do
    check "tool.$c" "command $c" c_cmd "$c"
done
check perm.world-writable "nothing is world-writable" c_world_writable
check perm.base-dirs "system directories are 755 root:root" c_base_dirs
check perm.unprivileged-write "an unprivileged user cannot write system paths" c_drop_privilege
check perm.own-files "own files are 644, or 755 in bin directories" c_own_modes
check file.game-hold "game-performance and its helper" c_game_hold
check conf.tuned "performance power profile and its includes exist" c_tuned
check conf.ntsync "NTSYNC module loaded at boot" c_ntsync
check unit.flatpaks-type "spirit-flatpaks does not hold back the boot" c_flatpaks_type
check run.game-performance "game-performance passes everything through" c_wrapper game-performance
check run.spirit-dlss "spirit-dlss passes everything through" c_wrapper spirit-dlss
check run.dlss-env "spirit-dlss sets its variables, user values win" c_dlss_env
check perm.setuid "no unexpected setuid/setgid files" c_setuid
check perm.caps "file capabilities the base relies on survived" c_caps
check script.parse "own scripts parse, are executable, have no CRLF" c_scripts_parse
check src.match "image content equals system_files" c_matches_source
check unit.flatpaks "spirit-flatpaks.service enabled" c_enabled spirit-flatpaks.service
check unit.drives "spirit-mount-drives.service enabled" c_enabled spirit-mount-drives.service
check unit.drives-base "the base's automount, without Windows disks, is off" c_drives_base
# Every user unit of ours that can be enabled must be.
mapfile -t user_units < <({ echo spirit-first-login.service; echo spirit-drives.service
    grep -lx '\[Install\]' /usr/lib/systemd/user/spirit-* 2>/dev/null | sed 's#.*/##'; } | sort -u)
for u in "${user_units[@]}"; do
    check "unit.user-$u" "$u enabled for all users" c_enabled_user "$u"
done
check unit.sshd-off "sshd is off by default" c_disabled sshd.service
check unit.firewall "firewalld enabled" c_enabled firewalld.service
check unit.updates "automatic updates enabled" c_enabled uupd.timer
check unit.verify-system "systemd-analyze verify, system units" c_unit_verify system
check unit.verify-user "systemd-analyze verify, user units" c_unit_verify user
check unit.exec "programs started by own units exist" c_unit_exec
check conf.tmpfiles "tmpfiles.d syntax" c_tmpfiles
check conf.udev "udev rules syntax" c_udev
check conf.sysctl "sysctl.d syntax" c_sysctl
check conf.binfmt "binfmt hands MZ files to winapp-run" c_binfmt
check selinux.enforcing "SELinux configured enforcing" c_selinux_config
check selinux.wine32 "32-bit Wine and Mono DLLs are textrel_shlib_t" c_fcontext
check selinux.narrow "the SELinux rule does not cover other files" c_fcontext_negative
for d in d3d8 d3d9 d3d10core d3d11 dxgi; do
    check "dxvk.$d-64" "64-bit $d is DXVK" c_dxvk "$d" x86-64
done
for d in d3d9 d3d10core d3d11 dxgi; do
    check "dxvk32.$d" "32-bit $d is DXVK" c_dxvk "$d" x86-32
done
check dxvk.content "the DLLs Wine opens contain DXVK" c_dxvk_content
check wine.ntsync "wineserver supports NTSYNC" c_wineserver_ntsync
for m in "${windows_mimes[@]}"; do
    check "mime.default-${m##*/}" "$m opens with winapp-run" c_mime_winner "$m"
done
check mime.no-rival "no list anywhere sets another default" c_mime_no_rival
check mime.desktop-file "winapp-run.desktop declares the types" c_mime_desktop
for e in exe msi lnk bat; do check "mime.detect-$e" "a .$e file is recognized" c_mime_detect "$e"; done
check kde.look-and-feel "default look-and-feel" c_kde_eq kdeglobals KDE LookAndFeelPackage org.spiritos.dark.desktop
check kde.light "light look-and-feel" c_kde_eq kdeglobals KDE DefaultLightLookAndFeel org.spiritos.desktop
check kde.dark "dark look-and-feel" c_kde_eq kdeglobals KDE DefaultDarkLookAndFeel org.spiritos.dark.desktop
check kde.single-click "double-click opens" c_kde_eq kdeglobals KDE SingleClick false
check kde.colors "color scheme equals the look-and-feel" c_kde_like_laf kdeglobals General ColorScheme '[kdeglobals][General]'
check kde.style "widget style equals the look-and-feel" c_kde_like_laf kdeglobals KDE widgetStyle '[kdeglobals][KDE]'
check kde.icons "icon theme equals the look-and-feel" c_kde_like_laf kdeglobals Icons Theme '[kdeglobals][Icons]'
check kde.plasma-theme "Plasma theme equals the look-and-feel" c_kde_like_laf plasmarc Theme name '[plasmarc][Theme]'
check kde.decoration "decoration plugin equals the look-and-feel" c_kde_like_laf kwinrc org.kde.kdecoration2 library '[kwinrc][org.kde.kdecoration2]'
check kde.decoration-theme "decoration theme equals the look-and-feel" c_kde_like_laf kwinrc org.kde.kdecoration2 theme '[kwinrc][org.kde.kdecoration2]'
check kde.blur "blur effect on" c_kde_blur
check kde.address-bar "Windows paths in the address bar" c_addressbar
check game.proton "Proton and its runtime are in the image" c_proton
check gpu.drivers "graphics drivers of this edition" c_gpu
check setup.oobe "first-start screens" c_oobe
check brand.screen "the base is not named on screen" c_no_base_name
check kde.font "the configured font is installed" c_kde_font
check kde.kvantum "Kvantum theme and plugin" c_kvantum
for l in org.spiritos.desktop org.spiritos.dark.desktop; do
    check "laf.meta-$l" "$l metadata" c_laf_meta "$l"
    check "laf.assets-$l" "$l: everything it names exists" c_laf_assets "$l"
    check "laf.layout-$l" "$l: widgets, launchers, wallpaper exist" c_laf_layout "$l"
done
check kde.favorites "apps pinned in Start exist" c_favorites
check kde.json "own JSON files parse" c_json
check kde.xml "own SVG/XML files parse" c_xml
check kde.icon-links "icon theme links resolve" c_icons
check desktop.valid "desktop-file-validate, programs exist" c_desktop_valid
check desktop.service-menu "right-click menu is complete" c_servicemenu
check autostart.base "no leftover Bazzite autostarts" c_autostart
check autostart.ours "winapp-init starts at login" c_autostart_ours
check name.name "os-release NAME" c_osr NAME "Spirit OS"
check name.pretty "os-release PRETTY_NAME" c_osr PRETTY_NAME "Spirit OS"
check name.keep "os-release keeps what update tools need" c_osr_keep
check name.logo "os-release LOGO has an icon" c_logo
check name.hostname "default hostname fits 20 characters" c_hostname
for k in HOME_URL DOCUMENTATION_URL SUPPORT_URL BUG_REPORT_URL; do
    check "brand.$k" "os-release $k does not point to the base project" c_brand_url "$k"
done
check brand.bootloader "boot menu name" c_brand_file /usr/lib/os-release '^BOOTLOADER_NAME=.*[Bb]azzite'
check brand.release-file "fedora-release text" c_brand_file /usr/lib/fedora-release '[Bb]azzite'
check brand.about "About dialog" c_brand_file /etc/xdg/kcm-about-distrorc '^(Name|Website)=.*[Bb]azzite'
check brand.motd "terminal greeting" c_brand_file /usr/share/ublue-os/motd/template.md 'Welcome to Bazzite|bazzite\.gg'
check brand.updater "updater's about data" c_brand_file /etc/bazzite-updater/KAboutData_OS.json '"displayName": "Bazzite"'
check brand.menu "no visible menu entry is named Bazzite" c_brand_menu
check brand.fastfetch "fastfetch shows our logo and edition" c_fastfetch
check brand.bootlogo "the start-up screen shows Spirit OS" c_bootlogo
check brand.credits "Bazzite is credited" c_credits
check kde.gtk-theme "GTK and libadwaita programs follow the desktop theme" c_gtk_theme
check brand.hostname-fix "a long computer name is not replaced by 'bazzite'" c_brand_file /usr/libexec/bazzite-hardware-setup 'set-hostname bazzite'
check brand.etc-hostname "computer name before the first start" c_brand_file /etc/hostname '[Bb]azzite|^$'
check boot.luks "an encrypted system disk can be unlocked at start-up" c_luks_boot
check welcome.window "Welcome opens, and what it starts exists" c_welcome
check medium.modes "from the medium: Setup or live desktop; installed: nothing" c_medium
check license.texts "license texts of redistributed packages" c_licenses
check license.kvantum "GPL notice for the derived Kvantum theme" c_kvantum_notice
check secret.test-image "this is not the test image" c_no_test_user
check secret.keys "no passwords, keys or machine-id baked in" c_no_secrets
check secret.sudo "no NOPASSWD sudo rule" c_nopasswd
check release.base-policy "base image signature rule kept" c_base_signed_policy
check release.sigpolicy "own image must be signed to update" c_sigpolicy
check release.image-info "image-info names this image" c_image_info
check conf.idle-memory "only unnoticeable background programs are off" c_idle_memory
check setup.tools "every program Setup runs is installed" c_setup_tools
check release.follows-bazzite "built again on each new Bazzite, with its signature checked" c_follows_bazzite
check i18n.languages "Setup, Welcome and Firefox in every language Setup offers" c_languages
check run.wine64 "64-bit Windows program runs" c_wine_run x86_64 AMD64
check run.wine32 "32-bit Windows program runs" c_wine_run i386 x86
check run.dotnet64 ".NET program runs, 64-bit" c_dotnet x64 8
check run.dotnet32 ".NET program runs, 32-bit" c_dotnet x86 4

# --- self-test ------------------------------------------------------------------------------------
sabotage() { # <id>: break exactly what that check guards
    local id=$1 f
    case $id in
        lint.bootc) mkdir -p /run/spirit-selftest && : >/run/spirit-selftest/x ;;
        pkg.*) rpm -e --justdb --nodeps --noscripts "${id#pkg.}" ;;
        tool.*) while f="$(command -v "${id#tool.}")"; do mv "$f" "$f.sabotaged" || return; hash -r; done ;;
        perm.world-writable) chmod 0666 /usr/lib/issue ;;
        perm.base-dirs) chmod 0775 /usr/libexec ;;
        perm.unprivileged-write) chmod 0777 /etc ;;
        perm.own-files) chmod 0600 /usr/lib/os-release ;;
        perm.setuid) cp /usr/bin/true /usr/bin/zz && chmod 4755 /usr/bin/zz ;;
        perm.caps) setcap -r /usr/bin/newuidmap ;;
        script.parse) echo 'if' >>/usr/libexec/spirit-first-login ;;
        src.match) echo '# x' >>/usr/lib/modules-load.d/ntsync.conf ;;
        unit.flatpaks) systemctl disable spirit-flatpaks.service ;;
        unit.drives) systemctl disable spirit-mount-drives.service ;;
        unit.drives-base) systemctl enable ublue-os-media-automount.service ;;
        unit.user-*) systemctl --global disable "${id#unit.user-}" ;;
        unit.sshd-off) systemctl enable sshd.service ;;
        unit.firewall) systemctl disable firewalld.service ;;
        unit.updates) systemctl disable uupd.timer ;;
        release.follows-bazzite) systemctl disable spirit-update.timer ;;
        conf.idle-memory) sed -i '/^Hidden=true/d' /etc/xdg/autostart/gmenudbusmenuproxy.desktop ;;
        setup.tools) rm -f /usr/sbin/sgdisk /usr/bin/sgdisk ;;
        i18n.languages) sed -i '/"Dark mode"/d; s/^    "Mørk tilstand", //' /usr/lib/spirit-os/welcome/wl_da.py ;;
        unit.verify-system) printf '[Service]\nExecStart=/usr/bin/true\nNonsense=1\n' >/usr/lib/systemd/system/spirit-selftest.service ;;
        unit.verify-user) printf '[Service]\nExecStart=/usr/bin/true\nNonsense=1\n' >/usr/lib/systemd/user/spirit-selftest.service ;;
        unit.exec) rm -f /usr/libexec/spirit-flatpaks ;;
        conf.tmpfiles) echo 'q! nonsense' >>/usr/lib/tmpfiles.d/spirit-gaming.conf ;;
        conf.udev) echo 'KERNEL=nonsense' >>/usr/lib/udev/rules.d/60-spirit-gaming.rules ;;
        conf.tuned) rm -rf /usr/lib/tuned/profiles/throughput-performance-bazzite /usr/lib/tuned/throughput-performance-bazzite ;;
        conf.ntsync) : >/usr/lib/modules-load.d/ntsync.conf ;;
        unit.flatpaks-type) sed -i 's/^Type=.*/Type=oneshot/' /usr/lib/systemd/system/spirit-flatpaks.service ;;
        file.game-hold) rm -f /usr/lib/spirit-os/game-hold ;;
        run.game-performance | run.spirit-dlss) sed -i 's/^exec "\$@"/"$@" || true/' "/usr/bin/${id#run.}" ;;
        run.dlss-env) sed -i 's/:-on}/:-off}/' /usr/bin/spirit-dlss ;;
        conf.sysctl) echo 'nonsense' >>/usr/lib/sysctl.d/99-spirit-gaming.conf ;;
        conf.binfmt) sed -i 's#/usr/bin/winapp-run#/usr/bin/wine#' /etc/binfmt.d/wine.conf ;;
        selinux.enforcing) sed -i 's/^SELINUX=.*/SELINUX=permissive/' /etc/selinux/config ;;
        selinux.wine32) sed -i '/textrel_shlib_t/d' /etc/selinux/targeted/contexts/files/file_contexts.local ;;
        selinux.narrow) semanage fcontext -N -a -t textrel_shlib_t '/usr/bin/winapp-run' ;;
        dxvk.*-64) f=${id#dxvk.}; f=${f%-64}; ln -sf "$wine_lib/x86_64-windows/wine-$f.dll" "/etc/alternatives/wine-$f(x86-64)" ;;
        dxvk32.*) f=${id#dxvk32.}; ln -sf "$wine_lib/i386-windows/wine-$f.dll" "/etc/alternatives/wine-$f(x86-32)" ;;
        dxvk.content) ln -sf "$wine_lib/x86_64-windows/wine-d3d11.dll" "$wine_lib/x86_64-windows/d3d11.dll" ;;
        wine.ntsync) sed -i 's#/dev/ntsync#/dev/nosync#' /usr/bin/wineserver64 ;;
        mime.default-*) sed -i "s#^\(.*/${id#mime.default-}\)=.*#\1=wine.desktop#" /etc/xdg/kde-mimeapps.list /etc/xdg/mimeapps.list 2>/dev/null; true ;;
        mime.no-rival) sed -i 's#^application/x-msi=.*#application/x-msi=wine.desktop#' /usr/share/applications/mimeapps.list ;;
        mime.desktop-file) sed -i 's#application/x-msi;##' /usr/share/applications/winapp-run.desktop ;;
        mime.detect-*)
            mv /usr/share/mime "$scratch.away" ;;
        kde.look-and-feel) kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key LookAndFeelPackage org.kde.breeze.desktop ;;
        kde.light) kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key DefaultLightLookAndFeel x ;;
        kde.dark) kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key DefaultDarkLookAndFeel x ;;
        kde.single-click) kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key SingleClick true ;;
        kde.colors) kwriteconfig6 --file /etc/xdg/kdeglobals --group General --key ColorScheme BreezeLight ;;
        kde.style) kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key widgetStyle Breeze ;;
        kde.icons) kwriteconfig6 --file /etc/xdg/kdeglobals --group Icons --key Theme breeze ;;
        kde.plasma-theme) kwriteconfig6 --file /etc/xdg/plasmarc --group Theme --key name default ;;
        kde.decoration) kwriteconfig6 --file /etc/xdg/kwinrc --group org.kde.kdecoration2 --key library x ;;
        kde.decoration-theme) kwriteconfig6 --file /etc/xdg/kwinrc --group org.kde.kdecoration2 --key theme x ;;
        kde.blur) kwriteconfig6 --file /etc/xdg/kwinrc --group Plugins --key blurEnabled false ;;
        kde.font) kwriteconfig6 --file /etc/xdg/kdeglobals --group General --key font 'No Such Font,10' ;;
        kde.kvantum) rm -f /usr/share/Kvantum/SpiritGlassDark/*.svg ;;
        laf.meta-*) sed -i 's/"Id": "/"Id": "x/' "$laf_dir/${id#laf.meta-}/metadata.json" ;;
        laf.assets-*) sed -i 's/^ColorScheme=.*/ColorScheme=Nope/' "$laf_dir/${id#laf.assets-}/contents/defaults" ;;
        laf.layout-*) echo 'panel.addWidget("org.example.missing");' >>"$laf_dir/${id#laf.layout-}/contents/layouts/org.kde.plasma.desktop-layout.js" ;;
        kde.favorites) sed -i 's/^Prepend=/Prepend=missing.desktop;/' "${conf_dirs[1]}/kicker-extra-favoritesrc" ;;
        kde.json) echo '{' >/usr/share/wallpapers/SpiritDay/metadata.json ;;
        kde.xml) echo '<' >>/usr/share/icons/hicolor/scalable/apps/spirit-os.svg ;;
        kde.icon-links) ln -s /nonexistent /usr/share/icons/SpiritIcons/broken.svg ;;
        desktop.valid) sed -i '/^Type=/d' /usr/share/applications/winapp-settings.desktop ;;
        desktop.service-menu) sed -i 's/^Exec=winapp /Exec=no-such-winapp /' /usr/share/kio/servicemenus/spirit-*.desktop ;;
        autostart.base) printf '[Desktop Entry]\nType=Application\nExec=/usr/bin/yafti\n' >/etc/xdg/autostart/zz.desktop ;;
        autostart.ours) rm -f /etc/xdg/autostart/winapp-init.desktop ;;
        name.name) sed -i 's/^NAME=.*/NAME="Bazzite"/' /usr/lib/os-release ;;
        name.pretty) sed -i 's/^PRETTY_NAME=.*/PRETTY_NAME="Bazzite"/' /usr/lib/os-release ;;
        name.keep) sed -i '/^ID_LIKE=/d' /usr/lib/os-release ;;
        name.logo) sed -i 's/^LOGO=.*/LOGO=no-such-logo/' /usr/lib/os-release ;;
        name.hostname) sed -i 's/^DEFAULT_HOSTNAME=.*/DEFAULT_HOSTNAME="a-hostname-that-is-too-long"/' /usr/lib/os-release ;;
        brand.*_URL) sed -i "s#^${id#brand.}=.*#${id#brand.}=\"https://bazzite.gg\"#" /usr/lib/os-release ;;
        brand.bootloader) sed -i 's/^BOOTLOADER_NAME=.*/BOOTLOADER_NAME="Bazzite"/' /usr/lib/os-release ;;
        brand.release-file) echo Bazzite >/usr/lib/fedora-release ;;
        brand.about) echo 'Name=Bazzite' >>/etc/xdg/kcm-about-distrorc ;;
        brand.motd) echo '# Welcome to Bazzite' >>/usr/share/ublue-os/motd/template.md ;;
        brand.updater) echo '"displayName": "Bazzite"' >>/etc/bazzite-updater/KAboutData_OS.json ;;
        brand.menu) printf '[Desktop Entry]\nType=Application\nName=Bazzite X\nExec=true\n' >/usr/share/applications/zz.desktop ;;
        brand.fastfetch) echo "alias fastfetch='/usr/bin/fastfetch -c /usr/share/ublue-os/bazzite/fastfetch.jsonc'" >>/etc/profile.d/bazzite-neofetch.sh ;;
        brand.credits) sed -i '/^Variant=/d' /etc/xdg/kcm-about-distrorc ;;
        kde.gtk-theme) echo 'windowcontrols { min-width: 4zz; }' >>/etc/skel/.config/gtk-4.0/gtk.css ;;
        brand.bootlogo) cp /usr/share/plymouth/themes/spinner/animation-0001.png /usr/share/plymouth/themes/spinner/watermark.png ;;
        brand.hostname-fix) sed -i 's/set-hostname spirit-pc/set-hostname bazzite/' /usr/libexec/bazzite-hardware-setup ;;
        brand.etc-hostname) echo bazzite >/etc/hostname ;;
        boot.luks) for f in /usr/lib/modules/*/initramfs.img; do : >"$f"; done ;;
        welcome.window) echo 'Item {' >>/usr/lib/spirit-os/welcome/Main.qml ;;
        medium.modes) sed -i "s/^\[ -n \"\\\$mode\" \] || exit 0/mode=live/" /usr/lib/systemd/system-generators/spirit-medium-generator ;;
        license.texts) rm -f /usr/share/licenses/kvantum/* ;;
        license.kvantum) rm -f /usr/share/Kvantum/SpiritGlass/COPYING /usr/share/licenses/spirit-os/* ;;
        secret.test-image) : >/etc/plasma-setup-done ;;
        secret.keys) sed -i "s#^root:[^:]*:#root:\$6\$x\$y:#" /etc/shadow ;;
        secret.sudo) echo '%wheel ALL=(ALL) NOPASSWD: ALL' >/etc/sudoers.d/zz ;;
        release.base-policy | release.sigpolicy) echo '{"transports":{"docker":{}}}' >/etc/containers/policy.json ;;
        release.image-info) sed -i 's#"image-ref":.*#"image-ref": "ostree-image-signed:docker://ghcr.io/ublue-os/bazzite",#' /usr/share/ublue-os/image-info.json ;;
        run.wine64) : >"$wine_lib/x86_64-windows/cmd.exe" ;;
        run.wine32) : >"$wine_lib/i386-windows/cmd.exe" ;;
        run.dotnet*) mv /usr/share/wine/mono "$scratch.away" ;;
        *) echo "no sabotage defined for $id"; return 99 ;;
    esac
}
undo() { # for sabotages that would spoil other checks
    case $1 in
        mime.detect-*) mv "$scratch.away" /usr/share/mime ;;
        run.dotnet*) mv "$scratch.away" /usr/share/wine/mono ;;
    esac
}
self_test() {
    local i id out proven=0 already=0 broken=0 tool early order
    [[ -e /run/.containerenv || -e /.dockerenv ]] || { echo "refusing: --self-test destroys the system it runs on" >&2; exit 2; }
    # Later sabotages may remove what earlier checks need, so verdicts are taken
    # right before and right after each one. tool.* go last, they remove programs.
    # Some checks look at what other sabotages touch, so they come first.
    early=' lint.bootc src.match mime.detect-exe run.wine64 run.wine32 run.dotnet64 run.dotnet32 dxvk.content mime.no-rival license.texts tool.wineboot tool.winecfg '
    {
        for id in $early; do
            for i in "${!ids[@]}"; do [[ ${ids[i]} != "$id" ]] || echo "$i"; done
        done
        for i in "${!ids[@]}"; do [[ $early == *" ${ids[i]} "* || ${ids[i]} == tool.* ]] || echo "$i"; done
        for i in "${!ids[@]}"; do [[ $early != *" ${ids[i]} "* && ${ids[i]} == tool.* ]] && echo "$i"; done
    } >"$scratch.order"
    mapfile -t order <"$scratch.order"
    for i in "${order[@]}"; do
        id=${ids[i]}
        [[ $id =~ ${ONLY:-.} ]] || continue
        tool=${id#tool.}
        case $tool in # used by this script itself; same code path as the others
            jq | findmnt | kreadconfig6) [[ $id != tool.* ]] || { echo "NOTE   $id: same code as the other tool checks"; continue; } ;;
        esac
        out="$(run_one "$i")"
        case $out in
            PASS*) ;;
            SKIP*) echo "NOTE   $id: skipped here, not proven"; continue ;;
            *) already=$((already + 1)); echo "FAILS  $id: already fails on this image: $(sed -n 2p <<<"$out" | tr -s ' ')"; continue ;;
        esac
        sabotage "$id" >"$scratch.log" 2>&1 || { echo "BROKEN $id: sabotage failed: $(tail -1 "$scratch.log")"; broken=$((broken + 1)); continue; }
        out="$(run_one "$i")"
        undo "$id" || { echo "BROKEN $id: could not be undone"; broken=$((broken + 1)); continue; }
        if [[ $out == FAIL* ]]; then proven=$((proven + 1)); echo "PROVEN $id: passes before, fails after sabotage"
        else echo "BROKEN $id: still '${out%%:*}' after sabotage"; broken=$((broken + 1)); fi
    done
    echo "self-test: $proven proven, $already already failing, $broken cannot fail"
    finished=1
    ((broken == 0)) || exit 3
    exit 0
}

# --- main ------------------------------------------------------------------------------------------
# shellcheck disable=SC2317,SC2329  # called by the trap
on_exit() {
    local rc=$?
    rm -rf "$scratch" "$scratch".*
    if ((finished == 0)); then echo "FAIL harness.aborted: the script stopped early (rc=$rc)"; exit 2; fi
}
trap on_exit EXIT
dupes="$(printf '%s\n' "${ids[@]}" | sort | uniq -d)"
[[ -z $dupes ]] || { echo "duplicate check IDs: $dupes" >&2; finished=1; exit 3; }
harness_self_check
case "${1:-}" in
    --list) printf '%s\n' "${ids[@]}"; finished=1; exit 0 ;;
    --self-test) self_test ;;
    "") ;;
    *) echo "usage: $0 [--self-test|--list]" >&2; finished=1; exit 2 ;;
esac
selected=0
for i in "${!ids[@]}"; do
    [[ ${ids[i]} =~ ${ONLY:-.} ]] || continue
    selected=$((selected + 1))
    run_one "$i"
done
echo "image-checks: $pass passed, $fail failed, $skip skipped, of $selected checks"
finished=1
((selected > 0 && pass + fail + skip == selected)) || { echo "FAIL harness.count: no or lost checks"; exit 3; }
((fail == 0)) || exit 1
((skip == 0 || ${STRICT:-0} == 0)) || exit 1
