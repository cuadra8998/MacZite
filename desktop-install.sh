#!/usr/bin/env bash
# Run the Tahoe installer's per-user part on a machine booted into the
# bazzite-tahoe image.
#
# The image already contains Tahoe's /usr components. The installer still
# copies those files into /usr itself, so /usr is unlocked with a *temporary*
# overlay first (rpm-ostree usroverlay): those copies are discarded at the
# next reboot, leaving the identical files baked into the image.
set -euo pipefail

IMAGE_SRC=/usr/share/mac-tahoe-liquid-kde-src
CHECKOUT="$HOME/macos-tahoe-liquid-kde"

if [[ ! -d "$IMAGE_SRC" ]]; then
    echo "This system is not running the bazzite-tahoe image ($IMAGE_SRC missing)." >&2
    exit 1
fi

# The image copy is root-owned; allow git to read it without a global config change.
img_git() { git -c safe.directory="$IMAGE_SRC" "$@"; }

image_commit=$(img_git -C "$IMAGE_SRC" rev-parse HEAD)
if [[ -d "$CHECKOUT/.git" ]]; then
    have=$(git -C "$CHECKOUT" rev-parse HEAD)
    if [[ "$have" != "$image_commit" ]]; then
        echo "==> Updating $CHECKOUT to the image's Tahoe version (${image_commit:0:7})"
        img_git -C "$CHECKOUT" fetch --quiet "$IMAGE_SRC" "$image_commit"
        git -C "$CHECKOUT" checkout --quiet "$image_commit"
    fi
else
    repo_url=$(img_git -C "$IMAGE_SRC" remote get-url origin)
    echo "==> Cloning Tahoe ${image_commit:0:7} to $CHECKOUT"
    git clone --quiet --filter=blob:none --no-checkout "$repo_url" "$CHECKOUT"
    git -C "$CHECKOUT" checkout --quiet "$image_commit"
fi

# MacZite's fixes to the Tahoe installer (see desktop/patches.py in the repo).
PATCHES=/usr/share/maczite/patches.py
[[ -f "$PATCHES" ]] || PATCHES="$(dirname "$(realpath "$0")")/desktop/patches.py"
python3 "$PATCHES" "$CHECKOUT/src"
HOME="$(realpath "$HOME")"
export HOME

if ! findmnt -n /usr -o OPTIONS | grep -q '\brw\b'; then
    echo "==> Temporarily unlocking /usr until the next reboot (needs your password)"
    sudo rpm-ostree usroverlay
fi

echo "==> Starting the Tahoe installer (choose Express)"
cd "$CHECKOUT"
export MAC_TAHOE_NO_UPDATE_CHECK=true
./installer "$@"

# MacZite's own touches on top of Tahoe.
RENAME=/usr/share/maczite/rename-apps.sh
[[ -f "$RENAME" ]] || RENAME="$(dirname "$(realpath "$0")")/desktop/rename-apps.sh"
echo "==> Showing apps under their macOS names"
bash "$RENAME" || true

FONTS=/usr/share/maczite/font-rendering.sh
[[ -f "$FONTS" ]] || FONTS="$(dirname "$(realpath "$0")")/desktop/font-rendering.sh"
echo "==> Rendering text like macOS (grayscale, unhinted)"
bash "$FONTS" || true

SPOT=/usr/share/maczite/add-spotlight.sh
[[ -f "$SPOT" ]] || SPOT="$(dirname "$(realpath "$0")")/desktop/add-spotlight.sh"
echo "==> Adding Spotlight to the menu bar"
bash "$SPOT" || true

# MacZite's Finder opens folders (Nautilus stays installed as a helper).
if command -v maczite-finder >/dev/null; then
    echo "==> Making Finder the default file manager"
    xdg-mime default org.maczite.Finder.desktop inode/directory
fi

# The MacZite Dock replaces Tahoe's Plasma dock panel (when it's installed).
if command -v maczite-dock >/dev/null; then
    HANDOVER=/usr/share/maczite/dock-handover.sh
    [[ -f "$HANDOVER" ]] || HANDOVER="$(dirname "$(realpath "$0")")/desktop/dock-handover.sh"
    bash "$HANDOVER" || true
fi

if [[ -f /usr/lib64/qt6/plugins/kwin/effects/plugins/maczite_genie.so ]]; then
    echo "==> Using the MacZite Genie minimize effect"
    kwriteconfig6 --file kwinrc --group Plugins --key magiclampEnabled false
    kwriteconfig6 --file kwinrc --group Plugins --key squashEnabled false
    kwriteconfig6 --file kwinrc --group Plugins --key maczite_genieEnabled true
    # macOS 26: the whole Genie takes about 0.4 s.
    kwriteconfig6 --file kwinrc --group Effect-maczite_genie --key AnimationDuration 400
    dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure || true
fi

echo
echo "Done. Reboot when the installer finishes: the temporary /usr overlay is"
echo "dropped and the image's own copy of the components takes over."
