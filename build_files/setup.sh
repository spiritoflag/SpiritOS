#!/usr/bin/env bash
# First start of a new installation: asks for region, name and account, with the
# same program that runs on the installation medium.
set -euxo pipefail
dnf5 install -y --setopt=install_weak_deps=False python3-pyqt6 cage qt6-qtwayland librsvg2-tools
dir=/usr/lib/spirit-os/setup
install -d "$dir"
install -m 0644 /ctx/setup/app/strings.py /ctx/setup/app/translations.py /ctx/setup/app/tr_*.py \
    /ctx/setup/app/disks.py /ctx/setup/app/Main.qml "$dir/"
install -m 0755 /ctx/setup/app/main.py "$dir/"
rsvg-convert -h 340 /usr/share/icons/hicolor/scalable/apps/spirit-os.svg -o "$dir/logo.png"
cat >/usr/lib/systemd/system/spirit-oobe.service <<'EOF'
[Unit]
Description=Spirit OS first start
ConditionPathExists=!/var/lib/spirit-os/oobe-done
After=systemd-user-sessions.service systemd-localed.service NetworkManager.service plymouth-quit.service dbus.service
Before=display-manager.service plasmalogin.service
Conflicts=getty@tty1.service

[Service]
Type=oneshot
# Systems that already have a user (older installations) are left alone.
ExecCondition=/usr/bin/bash -c '! cut -d: -f3 /etc/passwd | grep -qxE "[1-9][0-9]{3}|[1-5][0-9]{4}"'
ExecStart=/usr/bin/cage -s -- /usr/lib/spirit-os/setup/main.py --oobe
TimeoutStartSec=infinity
PAMName=login
TTYPath=/dev/tty1
TTYReset=yes
TTYVHangup=yes
TTYVTDisallocate=yes
StandardInput=tty-fail
StandardOutput=journal
StandardError=journal
UtmpIdentifier=tty1
UtmpMode=user
# Plain software drawing works on every graphics card.
Environment=XDG_SESSION_TYPE=wayland WLR_RENDERER=pixman QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software

[Install]
WantedBy=graphical.target
EOF
systemctl enable spirit-oobe.service
