# SPDX-License-Identifier: GPL-3.0-or-later
# MangoOS was called MacZite. Carry a user's settings across to the new
# names, once, before Plasma starts. Plasma sources this file from
# /etc/xdg/plasma-workspace/env at every login, so it must stay quick and
# quiet, never exit, and only act while old names are still around.
# (POSIX sh: it is sourced, not run.)

_mangoos_migrate() {
    cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
    data="${XDG_DATA_HOME:-$HOME/.local/share}"
    cache="${XDG_CACHE_HOME:-$HOME/.cache}"

    # Settings files and folders: move, unless the new one already exists.
    for pair in "$cfg/macziterc:$cfg/mangoosrc" \
                "$cfg/maczite:$cfg/mangoos" \
                "$data/maczite:$data/mangoos" \
                "$cache/maczite:$cache/mangoos" \
                "$cfg/fontconfig/conf.d/70-maczite-macos-rendering.conf:$cfg/fontconfig/conf.d/70-mangoos-macos-rendering.conf"; do
        old="${pair%%:*}"; new="${pair#*:}"
        if [ -e "$old" ] && [ ! -e "$new" ]; then
            mv "$old" "$new"
        fi
    done

    # Old names inside settings: the panel (Spotlight widget, empty desktop
    # folder), the default file manager, Dock pins, the Genie effect, and
    # the marker on renamed app launchers.
    for file in "$cfg/plasma-org.kde.plasma.desktop-appletsrc" \
                "$cfg/mimeapps.list" \
                "$data/applications/mimeapps.list" \
                "$data/mangoos/dock-apps" \
                "$cfg/kwinrc" \
                "$cfg/fontconfig/conf.d/70-mangoos-macos-rendering.conf" \
                "$data"/applications/*.desktop; do
        [ -f "$file" ] || continue
        grep -qi 'maczite' "$file" 2>/dev/null || continue
        sed -i 's/MacZite/MangoOS/g; s/maczite/mangoos/g' "$file"
    done

    # The old-name Spotlight widget (installed per user before the rename).
    rm -rf "$data/plasma/plasmoids/org.maczite.spotlight"

    # MacZite's own launchers in the user folder are replaced by the system's.
    for old in "$data"/applications/org.maczite.*.desktop "$cfg"/autostart/*maczite*.desktop; do
        [ -f "$old" ] && rm -f "$old"
    done
}

if [ -e "${XDG_CONFIG_HOME:-$HOME/.config}/macziterc" ] || [ -d "${XDG_DATA_HOME:-$HOME/.local/share}/maczite" ] \
   || grep -qs 'maczite' "${XDG_CONFIG_HOME:-$HOME/.config}/kwinrc" "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"; then
    _mangoos_migrate
fi
unset -f _mangoos_migrate
