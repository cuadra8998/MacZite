#!/usr/bin/env bash
# MangoOS: hand the Dock over from Tahoe's Plasma dock panel to the MangoOS
# Dock. Keeps the user's Dock apps, moves the launcher widget (Launchpad
# and Spotlight) into the menu bar, where it is invisible, then removes the
# old dock panel. Safe to run more than once.
set -euo pipefail

APPS="${XDG_DATA_HOME:-$HOME/.local/share}/mangoos/dock-apps"
QDBUS=$(command -v qdbus6 || command -v qdbus-qt6 || command -v qdbus)

read -r -d '' JS <<'SCRIPT' || true
const isTasks = w => w.type === "org.kde.mac.tahoe.liquid.icontasks" || w.type === "org.kde.mac.tahoe.liquid.taskmanager";
const dock = panels().find(p => p.widgets().some(isTasks));
const bar = panels().find(p => p.widgets().some(w => w.type === "org.kde.mac.tahoe.liquid.globalmenu"));
let launchers = [];
if (dock) {
    const t = dock.widgets().find(isTasks);
    t.currentConfigGroup = ["General"];
    const value = t.readConfig("launchers", "");
    launchers = Array.isArray(value) ? value : String(value).split(",");
}
if (bar) {
    let launcher = bar.widgets().find(w => w.type === "org.kde.mac-tahoe-liquid-kde.launcher");
    if (!launcher) launcher = bar.addWidget("org.kde.mac-tahoe-liquid-kde.launcher");
    launcher.currentConfigGroup = ["General"];
    launcher.writeConfig("launcherPosition", 2);   // Launchpad centred on screen
    launcher.reloadConfig();
}
if (dock && bar) dock.remove();
print(launchers.filter(l => l).join("\n"));
SCRIPT

echo "==> Handing the Dock over to the MangoOS Dock"
launchers=$("$QDBUS" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$JS")
if [[ ! -s "$APPS" && -n "$launchers" ]]; then
    mkdir -p "$(dirname "$APPS")"
    printf '%s\n' "$launchers" > "$APPS"
fi
pgrep -x Dock >/dev/null || (setsid mangoos-dock >/dev/null 2>&1 &)
