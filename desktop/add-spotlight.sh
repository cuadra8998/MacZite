#!/usr/bin/env bash
# MangoOS: install the Spotlight menu bar icon and place it just before
# Control Center (macOS order: ... Wi-Fi, Battery, Spotlight, Control Center).
set -euo pipefail

HERE="$(cd "$(dirname "$(realpath "$0")")" && pwd)"
SRC="$HERE/plasmoids/org.mangoos.spotlight"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/org.mangoos.spotlight"
APPLETSRC="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"

# The image installs the widget system-wide; a user copy is only for
# systems without it (it would hide the system's newer one).
if [[ ! -d /usr/share/plasma/plasmoids/org.mangoos.spotlight ]]; then
    mkdir -p "$(dirname "$DEST")"
    rm -rf "${DEST:?}"
    cp -r "$SRC" "$DEST"
    # Its menu-bar button comes from Control Center (see main.qml).
    CC_UI="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/org.kde.mac-tahoe-liquid-kde.controlcenter/contents/ui"
    cp "$CC_UI/PanelButton.qml" "$CC_UI/PanelCapsule.qml" "$CC_UI/ControlStyle.js" "$DEST/contents/ui/"
fi

# 1. Add the widget to the menu bar (the panel holding Control Center).
script='
for (const p of panels()) {
    const ids = p.widgets().map(w => w.type);
    if (ids.includes("org.kde.mac-tahoe-liquid-kde.controlcenter") && !ids.includes("org.mangoos.spotlight"))
        print("added " + p.addWidget("org.mangoos.spotlight").id);
}'
dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell \
    org.kde.PlasmaShell.evaluateScript string:"$script" | sed -n 's/^ *string "\(.*\)"$/\1/p'
sleep 2

# 2. Plasma rewrites AppletOrder while running, so reorder with it stopped.
systemctl --user stop plasma-plasmashell.service
python3 - "$APPLETSRC" <<'PY'
import re, sys
path = sys.argv[1]
text = open(path).read()
def applet_id(plugin):
    m = re.search(r"^\[Containments\]\[(\d+)\]\[Applets\]\[(\d+)\]\n(?:[^\[\n][^\n]*\n)*?plugin=%s$" % re.escape(plugin), text, re.M)
    return (m.group(1), m.group(2)) if m else (None, None)
cont, spot = applet_id("org.mangoos.spotlight")
cont2, cc = applet_id("org.kde.mac-tahoe-liquid-kde.controlcenter")
if cont and cont == cont2:
    pat = re.compile(r"^(\[Containments\]\[%s\]\[General\]\n(?:[^\[\n][^\n]*\n)*?AppletOrder=)([^\n]*)" % cont, re.M)
    m = pat.search(text)
    if m:
        order = [i for i in m.group(2).split(";") if i and i != spot]
        if cc in order:
            order.insert(order.index(cc), spot)
            text = text[:m.start(2)] + ";".join(order) + text[m.end(2):]
            open(path, "w").write(text)
            print("Spotlight placed before Control Center")
PY
systemctl --user start plasma-plasmashell.service
