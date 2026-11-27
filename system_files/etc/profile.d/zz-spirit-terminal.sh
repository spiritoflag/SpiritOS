# Interactive bash shows folders the Windows way and understands C:\ paths.
# shellcheck shell=bash
[ -n "${BASH_VERSION:-}" ] || return 0
case $- in *i*) ;; *) return 0 ;; esac
[ "$(id -u)" -ne 0 ] || return 0

__spirit_cwd() {
    local p=$PWD c="$HOME/.local/share/winapps/default/drive_c" l t
    case "$p" in
        "$HOME/This PC") p='This PC' ;;
        "$c" | "$c"/*) p="C:${p#"$c"}" ;;
        "$HOME" | "$HOME"/*) p="C:/Users/${HOME##*/}${p#"$HOME"}" ;;
        *)
            for l in "$HOME"/.local/share/winapps/default/dosdevices/[d-y]:; do
                [ -L "$l" ] || continue
                t="$(readlink "$l")"
                case "$p" in "$t" | "$t"/*) l="${l##*/}"; p="${l^^}${p#"$t"}"; printf '%s' "${p//\//\\}"; return ;; esac
            done
            p="Z:$p" ;;
    esac
    [ "${#p}" -ne 2 ] || p="$p/"
    printf '%s' "${p//\//\\}"
}
cd() {
    local a="${1-}" c="$HOME/.local/share/winapps/default"
    if [ $# -eq 1 ] && [[ $a =~ ^([A-Za-z]):([\\/].*)?$ ]]; then
        local l="${BASH_REMATCH[1],,}" r="${BASH_REMATCH[2]//\\//}"
        case "$l" in
            c)  if [[ ${r,,} =~ ^/users/"${HOME##*/}"(/|$) ]]; then
                    r="${r#/*/*}"; r="${r#"${r%%/*}"}"; a="$HOME$r"
                else a="$c/drive_c$r"; fi ;;
            z)  a="${r:-/}" ;;
            *)  a="$(readlink "$c/dosdevices/$l:")$r" ;;
        esac
        builtin cd -- "$a"
    else
        builtin cd "$@"
    fi
}
alias cls=clear
alias ipconfig='ip -brief address'
alias tasklist='ps -u "$USER" -o pid,pmem,comm'
PROMPT_COMMAND=
PS1='$(__spirit_cwd)> '
