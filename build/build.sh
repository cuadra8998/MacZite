#!/usr/bin/env bash
# Runs inside the image build (as root, /usr writable).
set -euo pipefail

TAHOE_REPO="$1"
TAHOE_COMMIT="$2"
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC=/usr/share/mac-tahoe-liquid-kde-src

echo "==> Installing Tahoe build and runtime packages"
# Resolved from the installer's own dependency list for Fedora
# (all features except the Plymouth boot splash), plus the installer's
# own needs: git and PyQt6 for its graphical wizard.
mapfile -t PKGS < <(grep -v '^\s*#' "$HERE/packages.txt" | grep -v '^\s*$')
dnf5 -y install --setopt=install_weak_deps=False "${PKGS[@]}"

echo "==> Fetching Tahoe ${TAHOE_COMMIT}"
git clone --filter=blob:none --no-checkout "$TAHOE_REPO" "$SRC"
git -C "$SRC" checkout --quiet "$TAHOE_COMMIT"

echo "==> Applying MacZite's changes to Tahoe"
python3 -I /usr/share/maczite/patches.py "$SRC/src"
chmod +x /usr/share/maczite/*.py /usr/share/maczite/*.sh
ln -sf /usr/share/maczite/about-info.py /usr/bin/maczite-about-info

echo "==> Building and installing Tahoe system components"
python3 -I "$HERE/system-install.py" "$SRC"

bash "$HERE/bootsplash.sh" "$SRC"

echo "==> Building the MacZite Genie minimize effect"
cmake -S "$HERE/effects/maczite-genie" -B /tmp/maczite-genie-build \
    -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_USE_QT_SYS_PATHS=ON
cmake --build /tmp/maczite-genie-build -j"$(nproc)"
cmake --install /tmp/maczite-genie-build
test -f /usr/lib64/qt6/plugins/kwin/effects/plugins/maczite_genie.so

for app in dock system-settings finder; do
    echo "==> Building MacZite ${app}"
    cmake -S "$HERE/apps/${app}" -B "/tmp/maczite-${app}-build" \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
    cmake --build "/tmp/maczite-${app}-build" -j"$(nproc)"
    cmake --install "/tmp/maczite-${app}-build"
done
test -x /usr/bin/maczite-dock && test -x /usr/bin/maczite-system-settings && test -x /usr/bin/maczite-finder
test -f /etc/xdg/autostart/org.maczite.Dock.desktop && test -f /etc/xdg/autostart/maczite-desktop-items.desktop

echo "==> Cleaning up"
rm -rf "$SRC/build" /tmp/tahoe-home /tmp/tahoe-build /tmp/maczite-*-build
chmod -R a+rX "$SRC"   # readable by the desktop-side installer run
dnf5 clean all
rm -rf /var/cache/* /var/log/* /var/tmp/* /tmp/tahoe-image-build
