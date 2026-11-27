#!/usr/bin/env bash
# Runs inside the image build: turns the Bazzite base into Spirit OS.
set -euxo pipefail

# Kernel, drivers and firmware stay exactly Bazzite's (checked at the end).
drivers() { rpm -qa --qf '%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}\n' 'kernel*' 'kmod*' '*akmod*' \
    '*nvidia*' 'mesa-*' '*-firmware' 'linux-firmware*' 'vulkan-*' 'xorg-x11-drv-*' | sort; }
drivers >/tmp/drivers.base
[[ -s /tmp/drivers.base ]]

# 1. Windows support ---------------------------------------------------------
# The base skips optional dependencies, so wine-mono (.NET) and wine-gecko
# (embedded web views) are listed explicitly; without them Wine stops to ask
# for a download at first login.
dnf5 install -y \
    wine wine-mono mingw32-wine-gecko mingw64-wine-gecko \
    wine-dxvk wine-dxvk-d3d8 wine-dxvk-d3d9 wine-dxvk-d3d10 wine-dxvk-dxgi \
    winetricks cabextract samba-winbind-clients
# Libraries wine-mono needs for .NET programs (see brand.sh for the search path).
dnf5 install -y --setopt=install_weak_deps=False mingw64-win-iconv mingw32-libgcc

# 2. Gaming tools ------------------------------------------------------------
# Bazzite carries the rest; stop the build if it ever drops one of them.
# (GOverlay's package clashes with Bazzite's MangoHud; it comes from Flathub.)
dnf5 install -y gamemode
for c in steam lutris gamescope mangohud umu-run protontricks vulkaninfo \
         gamemoderun scxctl; do
    command -v "$c" >/dev/null || { echo "missing gaming tool: $c" >&2; exit 1; }
done

# 3. Desktop look ------------------------------------------------------------
dnf5 install -y aurorae kvantum papirus-icon-theme rsms-inter-fonts
# Windows 11-like icons, GPL-3.0. (Terra is one of the base's own repositories.)
dnf5 install -y --enablerepo=terra fluent-icon-theme
# Compiled in the first build stage (compile.sh): blur for every window, and the
# address bar with Windows paths.
kio="$(rpm -q --qf '%{VERSION}' kf6-kio-file-widgets)"
install -m 0755 "/compiled/libKF6KIOFileWidgets.so.$kio" /usr/lib64/
install -D -m 0755 /compiled/spiritblur.so /usr/lib64/qt6/plugins/kwin/effects/plugins/spiritblur.so

# 3b. Apps that Windows has too, and everything for games, from the start --------
dnf5 install -y firefox kcalc gwenview okular haruna ark kwrite
# Firefox in the language of the account (its starter picks the pack from LANG).
dnf5 install -y firefox-langpacks
# Setup partitions with sgdisk; the base no longer carries it.
dnf5 install -y gdisk
dnf5 install -y --enablerepo=terra --setopt=install_weak_deps=False heroic-games-launcher protonplus
bash /ctx/build_files/proton.sh

# 4. Our files ---------------------------------------------------------------
# The build context may sit on a Windows drive, where every file and folder is
# mode 0777. Those modes must never reach the image: /etc would be writable by
# every user.
cp -dR --no-preserve=mode,ownership /ctx/system_files/. /
# Python caches from trying things out on the build machine do not belong here.
find /usr/lib/spirit-os -name __pycache__ -type d -prune -exec rm -rf {} +
chmod 0755 /usr/bin/winapp /usr/bin/winapp-run /usr/bin/game-performance \
    /usr/bin/spirit-drives /usr/bin/spirit-theme /usr/bin/spirit-dlss \
    /usr/libexec/spirit-flatpaks /usr/libexec/spirit-first-login \
    /usr/libexec/spirit-mount-drives /usr/libexec/spirit-fetch-image \
    /usr/libexec/spirit-medium /usr/bin/spirit-install /usr/bin/spirit-welcome \
    /usr/lib/systemd/system-generators/spirit-medium-generator
bash /ctx/build_files/setup.sh
systemctl enable spirit-flatpaks.service spirit-mount-drives.service
# The base's own: only ext4 and Btrfs, so no Windows disks.
systemctl disable ublue-os-media-automount.service
systemctl --global enable spirit-first-login.service spirit-drives.service

# SELinux lets Wine's 32-bit libraries load only when they carry this label.
# Fedora's policy covers the old /usr/lib/wine path, not wine-wow64.
# (/usr/lib64 is written as /usr/lib: the policy treats them as equal.)
semanage fcontext -N -a -t textrel_shlib_t \
    '/usr/lib/wine-wow64/wine/.+-windows/.+\.(exe|dll|acm|ax|cpl|drv|ocx|sys|tlb)'
semanage fcontext -N -a -t textrel_shlib_t '/usr/share/wine/(mono|gecko)/.+\.(exe|dll)'

# Make 64-bit Direct3D 8-11 use DXVK (Fedora has no 32-bit build of it; 32-bit
# games get it through Proton). The package picks Wine's slower renderer when
# no GPU is present, which is always the case on a build machine.
win64=/usr/lib64/wine-wow64/wine/x86_64-windows
[[ -d $win64 ]] || win64=/usr/lib64/wine/x86_64-windows
for dll in d3d8 d3d9 d3d10core d3d11 dxgi; do
    alternatives --set "wine-$dll(x86-64)" "$win64/dxvk-$dll.dll"
done
# Fedora registers 32-bit d3d8 under the wrong name, so the DLL is missing.
win32=${win64/x86_64-windows/i386-windows}
[[ -e $win32/d3d8.dll ]] ||
    alternatives --install "$win32/d3d8.dll" 'wine-d3d8(x86-32)' "$win32/wine-d3d8.dll" 10

# The "performance" power profile, which game-performance asks for, is ours.
sed -i 's/^performance=.*/performance=spirit-performance/' /etc/tuned/ppd.conf
grep -qx 'performance=spirit-performance' /etc/tuned/ppd.conf

# 5. Windows file types open with our launcher ---------------------------------
set_default() { # <mimeapps.list> <mime type> <desktop file>
    local f=$1 mime=$2 app=$3
    [[ -f $f ]] || printf '[Default Applications]\n' >"$f"
    grep -q '^\[Default Applications\]' "$f" || printf '\n[Default Applications]\n' >>"$f"
    sed -i "\#^${mime}=#d" "$f"
    sed -i "/^\[Default Applications\]/a ${mime}=${app}" "$f"
}
mimes=(
    application/x-ms-dos-executable
    application/x-msdownload
    application/vnd.microsoft.portable-executable
    application/x-msi
    application/x-ms-shortcut
    application/x-bat
)
for list in /etc/xdg/mimeapps.list \
            /usr/share/applications/mimeapps.list \
            /usr/share/applications/kde-mimeapps.list; do
    for m in "${mimes[@]}"; do
        set_default "$list" "$m" winapp-run.desktop
    done
done
update-desktop-database /usr/share/applications || true

# 6. Frosted glass desktop defaults ------------------------------------------
# App windows: Kvantum's KvArc theme (GPL-3.0), made translucent and blurred.
# Kvantum's dark mode uses the theme of the same name ending in "Dark".
glass_app_theme() { # <source> <name> <accent> <selected row> <its text> <window> <view>
    local kv=/usr/share/Kvantum/$2 cfg kvset_args
    cp -a "/usr/share/Kvantum/$1" "$kv"
    cfg=$kv/$2.kvconfig
    mv "$kv/$1.kvconfig" "$cfg"
    mv "$kv/$1.svg" "$kv/$2.svg"
    for kvset_args in translucent_windows=true blurring=true popup_blurring=true \
                      reduce_window_opacity=30 reduce_menu_opacity=25; do
        sed -i "/^${kvset_args%%=*}=/d" "$cfg"
        sed -i "/^\[%General\]/a $kvset_args" "$cfg"
    done
    sed -i -e 's/^transparent_dolphin_view=.*/transparent_dolphin_view=true/' \
        -e "s/^\(inactive\.\)\?highlight\.color=.*/\1highlight.color=$4/" \
        -e "s/^highlight\.text\.color=.*/highlight.text.color=$5/" \
        -e "s/^window\.color=.*/window.color=$6/" -e "s/^base\.color=.*/base.color=$7/" \
        -e "/^\[ItemView\]/,/^\[Splitter\]/s/^text\.\(press\|toggle\)\.color=.*/text.\1.color=$5/" \
        -e '/^\[Toolbar\]/a interior=false' "$cfg"
    # Selected rows get their own color, so their text stays readable.
    ROW=$4 perl -0pi -e \
        's{<[^<>]*id="itemview-toggled[^<>]*>}{my $t = $&; $t =~ s/#5294e2/$ENV{ROW}/gi; $t}ge' "$kv/$2.svg"
    sed -i "s/#5294e2/$3/gI" "$kv/$2.svg"
}
glass_app_theme KvArc SpiritGlass '#0a6cff' '#a8ccff' '#000000' '#f3f6fb' '#ffffff'
glass_app_theme KvArcDark SpiritGlassDark '#1f66c4' '#1f66c4' '#ffffff' '#1d2027' '#24272f'
mkdir -p /etc/xdg/Kvantum
printf '[General]\ntheme=SpiritGlass\n' >/etc/xdg/Kvantum/kvantum.kvconfig

kw() { kwriteconfig6 --file "/etc/xdg/$1" --group "$2" --key "$3" "$4"; }
kw kdeglobals KDE LookAndFeelPackage org.spiritos.dark.desktop
kw kdeglobals KDE SingleClick false
kw kdeglobals KDE DefaultLightLookAndFeel org.spiritos.desktop
kw kdeglobals KDE DefaultDarkLookAndFeel org.spiritos.dark.desktop
kw kdeglobals KDE widgetStyle kvantum-dark
kw kdeglobals General ColorScheme SpiritDark
# GTK programs and web pages follow: the Breeze GTK theme, which KDE colors
# with the desktop's colors (colors.css), and Windows-like window buttons.
# Without a theme set they fall back to plain grey Adwaita.
mkdir -p /etc/xdg/gtk-3.0 /etc/xdg/gtk-4.0 /etc/skel/.config/gtk-3.0 /etc/skel/.config/gtk-4.0
for v in 3.0 4.0; do
    printf '[Settings]\ngtk-theme-name=Breeze\ngtk-application-prefer-dark-theme=true\ngtk-decoration-layout=:minimize,maximize,close\n' \
        | tee "/etc/xdg/gtk-$v/settings.ini" >"/etc/skel/.config/gtk-$v/settings.ini"
done
# On Wayland GTK reads the theme from GSettings.
printf "[org.gnome.desktop.interface]\ngtk-theme='Breeze'\n" >/usr/share/glib-2.0/schemas/zz1-spirit-os.gschema.override
glib-compile-schemas --strict /usr/share/glib-2.0/schemas
[[ $(GSETTINGS_BACKEND=memory gsettings get org.gnome.desktop.interface gtk-theme) == "'Breeze'" ]]
# libadwaita ignores themes and only reads the user's gtk.css. The rules are
# copied in, not imported, so Flatpak programs (which cannot see /usr) get them too.
[[ -f /etc/skel/.config/gtk-4.0/gtk.css ]] || printf "@import 'colors.css';\n" >/etc/skel/.config/gtk-4.0/gtk.css
cat /usr/share/spirit-os/gtk/gtk4.css >>/etc/skel/.config/gtk-4.0/gtk.css
{ printf "@import 'colors.css';\n"; cat /usr/share/spirit-os/gtk/gtk3.css; } >/etc/skel/.config/gtk-3.0/gtk.css
grep -q -- '--window-bg-color' /etc/skel/.config/gtk-4.0/gtk.css
# Until KDE first writes colors.css, the default (dark) colors, so nothing is
# left without a color. KDE replaces the file whenever the colors change.
scheme=/usr/share/color-schemes/SpiritDark.colors
col() { # <name> <group> <key>
    local v
    v="$(kreadconfig6 --file "$scheme" --group "$2" --key "$3")"
    [[ $v =~ ^[0-9]+,[0-9]+,[0-9]+$ ]] || { echo "no color $2/$3 in $scheme" >&2; return 1; }
    printf '@define-color %s rgb(%s);\n' "$1" "$v"
}
{
    col theme_bg_color_breeze Colors:Window BackgroundNormal
    col theme_fg_color_breeze Colors:Window ForegroundNormal
    col theme_base_color_breeze Colors:View BackgroundNormal
    col theme_text_color_breeze Colors:View ForegroundNormal
    col theme_selected_bg_color_breeze Colors:Selection BackgroundNormal
    col theme_selected_fg_color_breeze Colors:Selection ForegroundNormal
    col theme_button_background_normal_breeze Colors:Button BackgroundNormal
    col theme_button_foreground_normal_breeze Colors:Button ForegroundNormal
    col error_color_breeze Colors:View ForegroundNegative
    col success_color_breeze Colors:View ForegroundPositive
    col warning_color_breeze Colors:View ForegroundNeutral
} >/tmp/colors.css
for v in 3.0 4.0; do cp /tmp/colors.css "/etc/skel/.config/gtk-$v/colors.css"; done
kw kdeglobals General font "Inter,10,-1,5,50,0,0,0,0,0"
kw kdeglobals General menuFont "Inter,10,-1,5,50,0,0,0,0,0"
kw kdeglobals General toolBarFont "Inter,10,-1,5,50,0,0,0,0,0"
kw kdeglobals General smallestReadableFont "Inter,8,-1,5,50,0,0,0,0,0"
kw kdeglobals WM activeFont "Inter,10,-1,5,50,0,0,0,0,0"
kw kdeglobals Icons Theme SpiritIconsDark
kw plasmarc Theme name spirit-glass-dark
kw kwinrc Plugins blurEnabled false   # spiritblur replaces it
kw kwinrc Plugins spiritblurEnabled true
kw kwinrc Plugins org.spiritos.glassEnabled true
kw kwinrc Effect-blur BlurStrength 12
kw kwinrc Effect-blur NoiseStrength 5
kw kwinrc org.kde.kdecoration2 library org.kde.kwin.aurorae
kw kwinrc org.kde.kdecoration2 theme __aurorae__svg__SpiritGlassDark
kw kwinrc org.kde.kdecoration2 ButtonsOnLeft ""
kw kwinrc org.kde.kdecoration2 ButtonsOnRight IAX

# Icon themes: Fluent with yellow folders. Only what differs is in our own theme.
icon_theme() { # <theme> <name> <parents>
    local ic=/usr/share/icons/$1
    mkdir -p "$ic/scalable/places" "$ic/scalable/apps"
    # Papirus and Fluent draw the show-desktop symbol as a solid block.
    ln -srf /usr/share/icons/breeze/places/22/user-desktop.svg "$ic/scalable/places/user-desktop-symbolic.svg"
    # File Explorer looks like a folder.
    for app in system-file-manager org.kde.dolphin; do
        ln -srf "$(readlink -e "/usr/share/icons/Fluent-yellow/scalable/places/folder.svg")" "$ic/scalable/apps/$app.svg"
    done
    # FollowsColorScheme: symbolic icons turn dark or light with the theme.
    printf '%s\n' '[Icon Theme]' "Name=$2" 'Comment=Fluent with yellow folders' "Inherits=$3" \
        'FollowsColorScheme=true' 'Directories=scalable/places,scalable/apps' '' \
        '[scalable/places]' 'Size=64' 'MinSize=16' 'MaxSize=512' 'Type=Scalable' 'Context=Places' '' \
        '[scalable/apps]' 'Size=64' 'MinSize=16' 'MaxSize=512' 'Type=Scalable' 'Context=Applications' >"$ic/index.theme"
}
icon_theme SpiritIcons "Spirit Icons" Fluent-yellow-light,Fluent-yellow,Fluent,Papirus,breeze,hicolor
icon_theme SpiritIconsDark "Spirit Icons Dark" Fluent-yellow-dark,Fluent-yellow,Fluent-dark,Papirus,breeze-dark,hicolor

# Programs carry the names Windows users look for.
app_name() { # <desktop file> <name>
    local f=/usr/share/applications/$1.desktop
    [[ -f $f ]] || { echo "no $f" >&2; return 1; }
    sed -i -e '/^\(Name\|GenericName\)\[/d' -e '/^GenericName=/d' -e "0,/^Name=/s/^Name=.*/Name=$2/" "$f"
}
app_name org.kde.dolphin "File Explorer"
app_name org.kde.konsole Terminal
app_name systemsettings Settings
app_name org.kde.plasma-systemmonitor "Task Manager"
app_name org.kde.kwrite Notepad
app_name org.kde.spectacle "Snipping Tool"
app_name org.kde.kcalc Calculator
app_name org.kde.gwenview Photos
app_name org.kde.haruna "Media Player"
sed -i -e "/^Name\[/d" -e 's/^Name=.*/Name=Store/' /usr/share/applications/io.github.kolunmi.Bazaar.desktop 2>/dev/null || true
n=/usr/libexec/ublue-nvidia-flatpak-runtime-notify
if [[ -f $n ]]; then
    sed -i -e 's/Bazzite noticed/Spirit OS noticed/' -e 's/Bazzite Nvidia Runtime Checker/Spirit OS/' "$n"
    bash -n "$n"
fi

# Lock and sign-in screens use our wallpaper too.
kwriteconfig6 --file /etc/xdg/kscreenlockerrc --group Greeter --group Wallpaper \
    --group org.kde.image --group General \
    --key Image file:///usr/share/wallpapers/SpiritNight
sed -i 's#file:///usr/share/backgrounds/default.jxl#file:///usr/share/wallpapers/SpiritNight/contents/images/3840x2160.jpg#' \
    /usr/lib/plasmalogin/defaults.conf
grep -q SpiritNight /usr/lib/plasmalogin/defaults.conf
# Terminal: frosted too, instead of Steam's purple profile.
kwriteconfig6 --file /etc/xdg/kdeglobals --group "Desktop Entry" --key DefaultProfile Spirit.profile

# 7. Name --------------------------------------------------------------------
# ID stays the base's, because update and disk tools look it up.
sed -i -e 's/^NAME=.*/NAME="Spirit OS"/' \
    -e 's/^PRETTY_NAME=.*/PRETTY_NAME="Spirit OS"/' \
    -e 's/^DEFAULT_HOSTNAME=.*/DEFAULT_HOSTNAME="spirit-os"/' \
    -e 's/^LOGO=.*/LOGO=spirit-os/' /usr/lib/os-release

bash /ctx/build_files/brand.sh
rm -f /etc/xdg/autostart/bazzite-announcement.desktop \
    /etc/skel/.config/autostart/bazzite-portal.desktop \
    /etc/skel/.config/autostart/steam.desktop
# Apps pinned in the Start menu for new users.
sed -i 's/^Prepend=.*/Prepend=org.kde.dolphin.desktop;preferred:\/\/browser;steam.desktop;net.lutris.Lutris.desktop;com.heroicgameslauncher.hgl.desktop;io.github.kolunmi.Bazaar.desktop;systemsettings.desktop;spirit-dark-mode.desktop;winapp-uninstall.desktop;winapp-settings.desktop;org.kde.konsole.desktop;org.kde.kwrite.desktop;org.kde.kcalc.desktop;org.kde.gwenview.desktop;org.kde.plasma-systemmonitor.desktop;/' \
    /usr/share/kde-settings/kde-profile/default/xdg/kicker-extra-favoritesrc

# Stop the build if anything ended up writable by every user.
if find /etc /usr -xdev \( -type f -o -type d \) -perm -0002 ! -perm -1000 | grep .; then
    echo "world-writable files in the image" >&2
    exit 1
fi

# 7b. Memory at idle -----------------------------------------------------------
# Only what no one can notice is off. Everything a person might use without
# knowing to turn it on (on-screen keyboard for touch screens, KDE Connect,
# input-remapper presets) stays as Bazzite ships it.
# Push notifications for chat apps (started by those apps when they need it) and
# global menus of GTK programs (this layout has no global menu).
for a in org.kde.kunifiedpush-distributor gmenudbusmenuproxy; do
    f=/etc/xdg/autostart/$a.desktop
    [[ -f $f ]] || { echo "no $f" >&2; exit 1; }
    grep -q '^Hidden=true' "$f" || sed -i '/^\[Desktop Entry\]/a Hidden=true' "$f"
done
rm -f /usr/lib/systemd/user/graphical-session.target.wants/kunifiedpush-distributor.service

# 8. Updates -----------------------------------------------------------------
# Same kernel, drivers and firmware as the Bazzite this is built on.
drivers >/tmp/drivers.now
diff /tmp/drivers.base /tmp/drivers.now || { echo "the build changed Bazzite's drivers" >&2; exit 1; }
# Installed systems build Spirit OS again when Bazzite has a newer image
# (spirit-update), so they carry the sources and what they were built on.
src=/usr/share/spirit-os/source
mkdir -p "$src"
cp -R --no-preserve=mode,ownership /ctx/build_files /ctx/system_files /ctx/setup \
    /ctx/Containerfile /ctx/.containerignore "$src/"
find "$src" -name __pycache__ -type d -prune -exec rm -rf {} +
rm -f "$src/build_files/cosign.pub"
[[ $BASE_IMAGE == ghcr.io/ublue-os/bazzite* && -n $BASE_TAG ]]
date -d "$BASE_CREATED" >/dev/null
case $BASE_IMAGE in *nvidia*) edition=nvidia ;; *) edition=amd ;; esac
printf 'BASE_IMAGE=%s\nBASE_TAG=%s\nBASE_CREATED=%s\nEDITION=%s\n' \
    "$BASE_IMAGE" "$BASE_TAG" "$BASE_CREATED" "$edition" >/usr/share/spirit-os/build.env
chmod 0755 /usr/libexec/spirit-update
systemctl enable spirit-update.timer
# uupd keeps updating Flatpaks and firmware; the system itself comes from
# spirit-update (Bazzite's image would replace Spirit OS).
jq '.modules.system.disable=true' /usr/lib/uupd/config.json >/tmp/uupd.json
cat /tmp/uupd.json >/usr/lib/uupd/config.json
jq '.modules.system.disable=true' /etc/uupd/config.json >/tmp/uupd.json
cat /tmp/uupd.json >/etc/uupd/config.json

# 9. Clean up ----------------------------------------------------------------
dnf5 clean all
rm -rf /run/dnf /var/lib/dnf/repos /var/log/dnf5.log*
# winbind wants this directory at runtime; create it on boot instead.
echo 'd /var/lib/samba/winbindd_privileged 0750 root wbpriv - -' \
    >/usr/lib/tmpfiles.d/spirit-winbind.conf
rm -rf /var/lib/samba/winbindd_privileged
