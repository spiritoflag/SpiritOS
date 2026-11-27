#!/usr/bin/env bash
# Separate build stage: compiles two changed KDE pieces from the sources of
# exactly the versions in the base image. Result in /out:
#   libKF6KIOFileWidgets.so.*   address bar with Windows paths (C:\Users\...)
#   spiritblur.so               KWin blur that also works behind translucent
#                               windows which did not ask for it
set -euxo pipefail
mkdir -p /out /src
cd /src
kwin="$(rpm -q --qf '%{VERSION}-%{RELEASE}' kwin)"
kio="$(rpm -q --qf '%{VERSION}' kf6-kio-file-widgets)"

# The headers must be those of the installed kwin, the source at least its version.
dnf5 install -y --setopt=install_weak_deps=False "kwin-devel-$kwin" \
    cmake extra-cmake-modules gcc-c++ ninja-build python3 cpio
dnf5 download --source "kf6-kio-$kio" "kwin-${kwin%%-*}"
for f in kf6-kio-*.src.rpm kwin-*.src.rpm; do rpm2cpio "$f" | cpio -idm --quiet; done
tar xf "kio-$kio.tar.xz"
tar xf "kwin-${kwin%%-*}.tar.xz"

# --- blur ---
dnf5 install -y --setopt=install_weak_deps=False kf6-kconfig-devel kf6-kcoreaddons-devel \
    kdecoration-devel qt6-qtbase-private-devel kf6-kwindowsystem-devel libepoxy-devel \
    libdrm-devel libxcb-devel xcb-util-wm-devel wayland-devel
cp -r "kwin-${kwin%%-*}/src/plugins/blur" blur
python3 /ctx/build_files/patch-blur.py blur
cmake -S blur -B blur/build -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo
cmake --build blur/build
so="$(find blur/build -name spiritblur.so)"
strip --strip-debug "$so"
install -m 0755 "$so" /out/spiritblur.so

# --- address bar ---
dnf5 builddep -y --setopt=install_weak_deps=False kf6-kio-*.src.rpm
python3 /ctx/build_files/patch-kio.py "kio-$kio" /ctx/build_files/spiritpaths.h
cmake -S "kio-$kio" -B kiobuild -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DCMAKE_INSTALL_PREFIX=/usr -DBUILD_TESTING=OFF -DBUILD_DESIGNERPLUGIN=OFF
cmake --build kiobuild --target KF6KIOFileWidgets
so="$(find kiobuild -name "libKF6KIOFileWidgets.so.$kio")"
strip --strip-debug "$so"
# Same exported functions as the original, or programs would not start.
syms() { nm -D --defined-only "$1" | awk '{ print $3 }' | sed 's/@.*//' | sort -u; }
missing="$(comm -23 <(syms "/usr/lib64/libKF6KIOFileWidgets.so.$kio" | grep -E '^_ZNK?[0-9]+K') <(syms "$so"))"
[[ -z $missing ]] || { echo "symbols lost: $missing" >&2; exit 1; }
install -m 0755 "$so" /out/
# Checks the path rules without a desktop.
# shellcheck disable=SC2046  # several options
g++ -std=c++20 -fPIC -x c++ /ctx/build_files/spiritpaths-test.cpp -I/ctx/build_files -o /src/pathtest \
    $(pkg-config --cflags --libs Qt6Core)
/src/pathtest
