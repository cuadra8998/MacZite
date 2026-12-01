#!/usr/bin/env bash
# MacZite: render text like macOS - grayscale antialiasing, no hinting, no
# RGB subpixel colour fringes. Applied to fontconfig, KDE and GTK settings.
set -euo pipefail

CONF_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
mkdir -p "$CONF_DIR/fontconfig/conf.d"
cat > "$CONF_DIR/fontconfig/conf.d/70-maczite-macos-rendering.conf" <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<!-- MacZite: macOS-like text rendering (grayscale, unhinted). -->
<fontconfig>
  <match target="font">
    <edit name="antialias" mode="assign"><bool>true</bool></edit>
    <edit name="hinting" mode="assign"><bool>false</bool></edit>
    <edit name="hintstyle" mode="assign"><const>hintnone</const></edit>
    <edit name="autohint" mode="assign"><bool>false</bool></edit>
    <edit name="rgba" mode="assign"><const>none</const></edit>
    <edit name="lcdfilter" mode="assign"><const>lcdnone</const></edit>
  </match>
</fontconfig>
EOF

# KDE / Qt
kwriteconfig6 --file kdeglobals --group General --key XftAntialias true
kwriteconfig6 --file kdeglobals --group General --key XftHintStyle hintnone
kwriteconfig6 --file kdeglobals --group General --key XftSubPixel none

# GTK 3/4
for ini in "$CONF_DIR/gtk-3.0/settings.ini" "$CONF_DIR/gtk-4.0/settings.ini"; do
    [[ -f "$ini" ]] || continue
    for kv in "gtk-xft-antialias=1" "gtk-xft-hinting=0" "gtk-xft-hintstyle=hintnone" "gtk-xft-rgba=none"; do
        key="${kv%%=*}"
        if grep -q "^$key=" "$ini"; then
            sed -i "s/^$key=.*/$kv/" "$ini"
        else
            sed -i "/^\[Settings\]/a $kv" "$ini"
        fi
    done
done

fc-cache -f >/dev/null 2>&1 || true
