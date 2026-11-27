#!/usr/bin/env bash
# Name, links, update source and signature policy. Run by build.sh.
# IMAGE_REF: where installed systems get updates (default: none, local files only)
set -euxo pipefail

ref="${IMAGE_REF:-localhost/spirit-os}"
home="${PROJECT_URL:-https://${ref/#ghcr.io/github.com}}"
[[ $ref != localhost/* ]] || home=https://example.invalid/spirit-os
sed -i -e "s#^HOME_URL=.*#HOME_URL=\"$home\"#" \
    -e "s#^DOCUMENTATION_URL=.*#DOCUMENTATION_URL=\"$home\"#" \
    -e "s#^SUPPORT_URL=.*#SUPPORT_URL=\"$home/issues\"#" \
    -e "s#^BUG_REPORT_URL=.*#BUG_REPORT_URL=\"$home/issues\"#" \
    -e 's#^BOOTLOADER_NAME="Bazzite#BOOTLOADER_NAME="Spirit OS#' /usr/lib/os-release
sed -i 's/^Bazzite release/Spirit OS release/' /usr/lib/fedora-release
# Credit where it is due: Spirit OS is Bazzite underneath.
printf '[General]\nLogoPath=/usr/share/icons/hicolor/scalable/apps/spirit-os.svg\nName=Spirit OS\nVariant=Based on Bazzite\nWebsite=%s\n' \
    "$home" >/etc/xdg/kcm-about-distrorc
for f in /usr/share/ublue-os/motd/template*.md; do
    printf '# Spirit OS\n' >"$f"
done
# No greeting in the terminal; links to the base's own help pages lead nowhere here.
rm -f /etc/profile.d/user-motd.sh /usr/share/applications/bazzite-documentation.desktop \
    /usr/share/applications/discourse.desktop
sed -i 's/Bazzite/Spirit OS/g' /usr/share/applications/{io.github.ublue_os.yafti_gtk,io.github.rfrench3.bazzite-updater}.desktop
{ grep -rlE '^(Name|Comment|GenericName)(\[[^]]*\])?=.*Bazzite' /usr/share/applications || true; } | xargs -r \
    sed -i -E '/^(Name|Comment|GenericName)(\[[^]]*\])?=/s/Bazzite/Spirit OS/g'
# fastfetch: our logo and edition. Plain "fastfetch" reads /etc/xdg, so the
# base's aliases (its logo, "bazzite:stable") go.
mkdir -p /etc/xdg/fastfetch
sed -e 's#/usr/share/ublue-os/bazzite/logo.txt#/usr/share/spirit-os/fastfetch-logo.txt#' \
    -e 's#/usr/libexec/bazzite-fetch-image#/usr/libexec/spirit-fetch-image#' \
    -e 's#"1": "94"#"1": "96"#' -e 's#"2": "47"#"2": "94"#' \
    -e 's#"format": "{pretty-name}"#"format": "{pretty-name} (based on Bazzite)"#' \
    /usr/share/ublue-os/bazzite/fastfetch.jsonc >/etc/xdg/fastfetch/config.jsonc
grep -q spirit-os/fastfetch-logo.txt /etc/xdg/fastfetch/config.jsonc
grep -q 'based on Bazzite' /etc/xdg/fastfetch/config.jsonc
grep -q spirit-fetch-image /etc/xdg/fastfetch/config.jsonc
printf '%s\n' 'alias neofetch=fastfetch' 'alias neowofetch=fastfetch' >/etc/profile.d/bazzite-neofetch.sh
# The base renames a computer with a long name "bazzite".
sed -i 's/hostnamectl set-hostname bazzite$/hostnamectl set-hostname spirit-pc/' /usr/libexec/bazzite-hardware-setup
grep -q 'set-hostname spirit-pc' /usr/libexec/bazzite-hardware-setup
# Until the first start names it, the computer is not called after the base
# (whose start-up files say "bazzite").
echo spirit-pc >/etc/hostname
# Start-up screen: our mark and name at the bottom instead of the base's. The
# screen is drawn from the start-up image, so that is made again.
wm=/usr/share/plymouth/themes/spinner/watermark.png
sed -n '/<path/p' /usr/share/icons/hicolor/scalable/apps/spirit-os.svg >/tmp/mark
grep -q '<path' /tmp/mark
{
    echo '<svg xmlns="http://www.w3.org/2000/svg" width="210" height="48" viewBox="0 0 210 48">'
    sed -n '/<defs>/,/<\/defs>/p' /usr/share/icons/hicolor/scalable/apps/spirit-os.svg
    cat /tmp/mark
    echo '<text x="56" y="34" font-family="Inter" font-weight="600" font-size="28" fill="#ffffff">Spirit OS</text></svg>'
} >/tmp/watermark.svg
rsvg-convert -h 48 /tmp/watermark.svg -o "$wm"
[[ $(file -b "$wm") == "PNG image data, 210 x 48"* ]]
kv="$(ls /usr/lib/modules)"
[[ $(wc -w <<<"$kv") == 1 ]]
# /root points to /var/roothome, which only exists on a running system.
made_root=0
[[ -e /root ]] || { mkdir -p "$(readlink -f /root)"; made_root=1; }
dracut --no-hostonly --kver "$kv" --reproducible --zstd --add ostree -f "/usr/lib/modules/$kv/initramfs.img"
((made_root == 0)) || rmdir "$(readlink -f /root)"
chmod 0600 "/usr/lib/modules/$kv/initramfs.img"
lsinitrd "/usr/lib/modules/$kv/initramfs.img" >/tmp/initrd.list
grep -q systemd-cryptsetup /tmp/initrd.list
cmp <(lsinitrd -f usr/share/plymouth/themes/spinner/watermark.png "/usr/lib/modules/$kv/initramfs.img") "$wm"
# The warning about games on Windows disks stays, with our name.
sed -i 's/^sender="Bazzite"/sender="Spirit OS"/' /usr/libexec/ntfs-exfat-monitor-script
grep -qx 'sender="Spirit OS"' /usr/libexec/ntfs-exfat-monitor-script
t=$(mktemp -p /dev/shm)
jq --arg h "$home" '.displayName="Spirit OS" | .homepage=$h | .bugAddress=($h+"/issues")' \
    /etc/bazzite-updater/KAboutData_OS.json >"$t" && cat "$t" >/etc/bazzite-updater/KAboutData_OS.json
# Its "Rebase" page only offers Bazzite images.
sed -i '/^\[Rebase\]/,/^\[/s/^enabled=true/enabled=false/' /etc/bazzite-updater/config.ini
jq --arg r "$ref" '."image-vendor"="spirit-os" | ."image-ref"=((if ($r|startswith("localhost/")) then "ostree-unverified-registry:" else "ostree-image-signed:docker://" end)+$r) | ."image-tag"="latest"' \
    /usr/share/ublue-os/image-info.json >"$t" && cat "$t" >/usr/share/ublue-os/image-info.json
for f in io.github.rfrench3.bazzite-updater:'System Update' io.github.ublue_os.yafti_gtk:'System Extras'; do
    sed -i "s/^Name=.*/Name=${f#*:}/" "/usr/share/applications/${f%%:*}.desktop"
done
install -d /usr/share/licenses/spirit-os
printf '%s\n' 'SpiritGlass and SpiritGlassDark (/usr/share/Kvantum) are modified versions of the' \
    'KvArc and KvArcDark themes of Kvantum by Tsu Jan, GPL-3.0-or-later, changed by the' \
    'Spirit OS build (build_files/build.sh). License: /usr/share/licenses/kvantum/COPYING' \
    "Source: $home" "Spirit OS is built on Bazzite (Apache-2.0) by Universal Blue." >/usr/share/licenses/spirit-os/NOTICE
# Updates must carry our signature, if this build has a key.
if [[ -s /ctx/build_files/cosign.pub && $ref != localhost/* ]]; then
    install -m 0644 /ctx/build_files/cosign.pub /etc/pki/containers/spirit-os.pub
    jq --arg r "$ref" '.transports.docker[$r]=[{type:"sigstoreSigned",keyPath:"/etc/pki/containers/spirit-os.pub",signedIdentity:{type:"matchRepository"}}]' \
        /etc/containers/policy.json >"$t" && cat "$t" >/etc/containers/policy.json
    printf 'docker:\n  %s:\n    use-sigstore-attachments: true\n' "$ref" >/etc/containers/registries.d/spirit-os.yaml
fi
rm -f "$t"
# .NET: wine-mono's DLLs need MinGW libraries (installed in build.sh), which Wine
# does not find by itself.
printf '%s\n' 'WINEPATH=Z:\\usr\\x86_64-w64-mingw32\\sys-root\\mingw\\bin;Z:\\usr\\i686-w64-mingw32\\sys-root\\mingw\\bin' \
    >/usr/lib/environment.d/60-spirit-wine.conf