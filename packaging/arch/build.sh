#!/usr/bin/env bash
# Run inside archlinux:base with the Debian artifact in /packages.
set -euo pipefail

export DATAFLARE_VERSION=${1#v}
deb="Dataflare_${DATAFLARE_VERSION}_amd64.deb"
cd /packages
DEB_SHA256=$(sha256sum "$deb" | cut -d' ' -f1)
export DEB_SHA256

pacman -Syu --needed --noconfirm base-devel
useradd -m builder
cp /arch/PKGBUILD "$deb" /home/builder/
cd /home/builder
runuser -u builder -- makepkg --nodeps

pkg=$(runuser -u builder -- makepkg --packagelist)
pacman -U --noconfirm "$pkg"
test -x /usr/bin/dataflare
test -f /usr/share/applications/Dataflare.desktop
test -f /usr/share/icons/hicolor/128x128/apps/dataflare.png
ldd /usr/bin/dataflare | tee /tmp/dataflare.ldd
if grep -q 'not found' /tmp/dataflare.ldd; then
    exit 1
fi

pacman -S --needed --noconfirm xorg-server-xvfb xorg-xauth xdotool
# Docker blocks WebKit's nested sandbox. Only disable it for this smoke test.
runuser -u builder -- env WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 \
    dbus-run-session -- xvfb-run -a bash -es <<'EOF'
dataflare &
pid=$!
trap 'kill "$pid"' EXIT
timeout 45 xdotool search --sync --onlyvisible --class dataflare
EOF
cp "$pkg" /packages/
