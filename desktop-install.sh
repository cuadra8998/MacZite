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

# Atomic Fedora (Bazzite): /home is a symlink to /var/home and the passwd
# entry says /home/<user>. Tahoe's owned-assets code refuses any path that
# goes through a symlink, so resolve the user's home to its real path.
#
# The Plymouth boot splash is also turned off by default: on Bazzite the
# initramfs is part of the image, so the installer's dracut rebuild into
# /boot fails (and aborts the install before the layout is applied).
python3 - "$CHECKOUT/src" <<'PY'
import sys, pathlib
root = pathlib.Path(sys.argv[1])
patches = [
    ("scripts/cli.py", "/home -> /var/home",
     "user_home = pwd.getpwuid(sudo_uid).pw_dir",
     "user_home = os.path.realpath(pwd.getpwuid(sudo_uid).pw_dir)  # MacZite: /home is a symlink on atomic Fedora"),
    ("scripts/installer_choices.py", "no boot splash on Bazzite",
     "nautilus_bookmarks=True, plymouth=True,",
     "nautilus_bookmarks=True, plymouth=False,"),  # no inline comment: the line continues
    # macOS keeps the black pointer in dark mode; Tahoe switches to a white one.
    ("scripts/theme_switch.py", "black cursor in dark mode",
     'laf, icon, cursor = LAF_DARK, "MacTahoeLiquidKde-Icons-dark", "MacTahoeLiquidKde-Dark"',
     'laf, icon, cursor = LAF_DARK, "MacTahoeLiquidKde-Icons-dark", "MacTahoeLiquidKde"'),
    # Privacy: no "recent apps" section in the Dock (it lists recently used apps).
    ("offline/plasmoids/org.kde.mac-tahoe-liquid-kde.dockseparator/contents/ui/main.qml",
     "no recent apps in the Dock",
     "for (let row = 0; row < history.count && result.length < 3; ++row) {",
     "for (let row = 0; row < history.count && result.length < 0; ++row) {  // MacZite: no recent apps"),
]
for name, label, old, new in patches:
    p = root / name; s = p.read_text()
    if new in s:
        continue
    if old not in s:
        sys.exit(f"MacZite: could not apply patch '{label}' to {name}")
    p.write_text(s.replace(old, new, 1))
    print(f"==> Patched installer: {label}")
PY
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
if [[ -f /usr/lib64/qt6/plugins/kwin/effects/plugins/maczite_genie.so ]]; then
    echo "==> Using the MacZite Genie minimize effect"
    kwriteconfig6 --file kwinrc --group Plugins --key magiclampEnabled false
    kwriteconfig6 --file kwinrc --group Plugins --key squashEnabled false
    kwriteconfig6 --file kwinrc --group Plugins --key maczite_genieEnabled true
    dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure || true
fi

echo
echo "Done. Reboot when the installer finishes: the temporary /usr overlay is"
echo "dropped and the image's own copy of the components takes over."
