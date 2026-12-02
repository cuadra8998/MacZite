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

echo "==> Applying MangoOS's changes to Tahoe"
python3 -I /usr/share/mangoos/patches.py "$SRC/src"
chmod +x /usr/share/mangoos/*.py /usr/share/mangoos/*.sh
ln -sf /usr/share/mangoos/about-info.py /usr/bin/mangoos-about-info

echo "==> Building and installing Tahoe system components"
python3 -I "$HERE/system-install.py" "$SRC"

bash "$HERE/bootsplash.sh" "$SRC"

echo "==> Building the MangoOS Genie minimize effect"
cmake -S "$HERE/effects/mangoos-genie" -B /tmp/mangoos-genie-build \
    -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_USE_QT_SYS_PATHS=ON
cmake --build /tmp/mangoos-genie-build -j"$(nproc)"
cmake --install /tmp/mangoos-genie-build
test -f /usr/lib64/qt6/plugins/kwin/effects/plugins/mangoos_genie.so

for app in dock system-settings finder; do
    echo "==> Building MangoOS ${app}"
    cmake -S "$HERE/apps/${app}" -B "/tmp/mangoos-${app}-build" \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
    cmake --build "/tmp/mangoos-${app}-build" -j"$(nproc)"
    cmake --install "/tmp/mangoos-${app}-build"
done
test -x /usr/bin/mangoos-dock && test -x /usr/bin/mangoos-system-settings && test -x /usr/bin/mangoos-finder
test -f /etc/xdg/autostart/org.mangoos.Dock.desktop && test -f /etc/xdg/autostart/mangoos-finder.desktop

echo "==> Installing MangoOS's Plasma widgets system-wide"
for widget in /usr/share/mangoos/plasmoids/*/; do
    cp -r "$widget" /usr/share/plasma/plasmoids/
done
test -f /usr/share/plasma/plasmoids/org.mangoos.spotlight/metadata.json

echo "==> MangoOS lock screen (macOS layout: clock at the top, user below)"
python3 "$HERE/lockscreen-patch.py"

echo "==> Naming the system MangoOS"
bash "$HERE/branding.sh"

echo "==> One app per job: hiding duplicates"
bash "$HERE/one-of-everything.sh"
grep -q MangoOS /usr/bin/systemsettings

echo "==> Cleaning up"
rm -rf "$SRC/build" /tmp/tahoe-home /tmp/tahoe-build /tmp/mangoos-*-build
chmod -R a+rX "$SRC"   # readable by the desktop-side installer run
dnf5 clean all
rm -rf /var/cache/* /var/log/* /var/tmp/* /tmp/tahoe-image-build
