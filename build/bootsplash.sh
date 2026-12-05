#!/usr/bin/env bash
# MangoOS boot splash: the cat hugging a mango (breathing), progress bar at
# the bottom (desktop/plymouth/MangoOS).
#
# On Bazzite the initramfs ships inside the image, so the Tahoe installer
# cannot activate its Plymouth theme on the running system. Do it here:
# install the theme, make it the default, and rebuild the image's initramfs.
set -euo pipefail

SRC="$1"
THEME=MangoOS
OURS=/usr/share/mangoos/plymouth/MangoOS
THEMES=/usr/share/plymouth/themes

echo "==> Installing the ${THEME} boot splash"
install -d "$THEMES/$THEME"
cp -a "$OURS/." "$THEMES/$THEME/"
chmod -R a+rX "$THEMES/$THEME"

# Default for any system that has not customised /etc/plymouth/plymouthd.conf.
sed -i "s/^Theme=.*/Theme=${THEME}/" /usr/share/plymouth/plymouthd.defaults
# Selects the theme in /etc/plymouth/plymouthd.conf (no -R: rebuilt below).
plymouth-set-default-theme "$THEME"

echo "==> Rebuilding the initramfs with the boot splash"
for moddir in /usr/lib/modules/*/; do
    kver="$(basename "$moddir")"
    [[ -e "$moddir/vmlinuz" ]] || continue
    dracut --no-hostonly --kver "$kver" --reproducible --zstd \
        --add ostree -f "$moddir/initramfs.img"
    chmod 0600 "$moddir/initramfs.img"
    # Save the listing first: `lsinitrd | grep -q` trips pipefail (SIGPIPE).
    lsinitrd "$moddir/initramfs.img" > /tmp/initramfs-list.txt
    grep "plymouth" /tmp/initramfs-list.txt | grep -E "themes/|script\.so|plymouthd\.conf" | awk '{print "   " $NF}' || true
    if ! grep -q "plymouth/themes/${THEME}/${THEME}.script" /tmp/initramfs-list.txt; then
        echo "!! ${THEME} missing from initramfs for $kver" >&2
        exit 1
    fi
    rm -f /tmp/initramfs-list.txt
done
