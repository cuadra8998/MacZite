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

echo "==> Building and installing Tahoe system components"
python3 -I "$HERE/system-install.py" "$SRC"

bash "$HERE/bootsplash.sh" "$SRC"

echo "==> Cleaning up"
rm -rf "$SRC/build" /tmp/tahoe-home /tmp/tahoe-build
chmod -R a+rX "$SRC"   # readable by the desktop-side installer run
dnf5 clean all
rm -rf /var/cache/* /var/log/* /var/tmp/* /tmp/tahoe-image-build
