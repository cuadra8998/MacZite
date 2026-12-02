// SPDX-License-Identifier: GPL-3.0-or-later
// What each Flatpak app may reach, for Privacy & Security. Apps from
// Flathub run sandboxed: their access comes from their manifest, the
// user's overrides (flatpak override --user) and the portal permission
// store (location, camera). Apps installed with the system itself are not
// sandboxed, so they never show here.
import QtQuick

QtObject {
    id: perms
    required property var host
    property bool loaded: false
    // [{ id, name, icon, devices[], features[], filesystems[], denied{key: true}, meta{filesystems[]}, location, camera }]
    property var apps: []
    signal changed()

    // macOS's Files & Folders, as Flatpak's folder names.
    readonly property var folders: [
        { key: "xdg-desktop", name: i18n("Desktop Folder"), icon: "user-desktop" },
        { key: "xdg-documents", name: i18n("Documents Folder"), icon: "folder-documents" },
        { key: "xdg-download", name: i18n("Downloads Folder"), icon: "folder-download" },
        { key: "xdg-pictures", name: i18n("Pictures Folder"), icon: "folder-pictures" },
        { key: "xdg-music", name: i18n("Music Folder"), icon: "folder-music" },
        { key: "xdg-videos", name: i18n("Videos Folder"), icon: "folder-videos" },
        { key: "/run/media", name: i18n("Removable Volumes"), icon: "drive-removable-media" },
    ]

    readonly property string script: '
        for a in $(flatpak list --app --columns=application); do
            echo "@$a"
            flatpak info --show-permissions "$a" 2>/dev/null | sed -n "/^\\[Context\\]/,/^\\[/p" | grep -E "^(devices|features|filesystems)=" | sed "s/^/E:/"
            flatpak info -m "$a" 2>/dev/null | sed -n "/^\\[Context\\]/,/^\\[/p" | grep -E "^(devices|filesystems)=" | sed "s/^/M:/"
            f="$HOME/.local/share/flatpak/overrides/$a"
            [ -f "$f" ] && sed -n "/^\\[Context\\]/,/^\\[/p" "$f" | grep -E "^(devices|features|filesystems)=" | sed "s/^/O:/"
        done
        echo "@@store"
        flatpak permissions location location 2>/dev/null | sed "s/^/L:/"
        flatpak permissions devices camera 2>/dev/null | sed "s/^/C:/"'

    function load() {
        host.runAsync("sh", ["-c", script], (code, out) => {
            const map = {};
            let cur = null;
            const list = s => s.split(";").filter(x => x);
            for (const line of out.split("\n")) {
                if (line.startsWith("@@")) { cur = null; continue; }
                if (line.startsWith("@")) {
                    const id = line.slice(1).trim();
                    cur = map[id] = { id: id, devices: [], features: [], filesystems: [], denied: {}, meta: { devices: [], filesystems: [] }, location: null, camera: null };
                    continue;
                }
                const kind = line.slice(0, 2), rest = line.slice(2), eq = rest.indexOf("=");
                if (kind === "L:" || kind === "C:") {
                    // table  id  app  permissions  data
                    const f = rest.split("\t");
                    if (f.length >= 4 && map[f[2]]) {
                        if (kind === "L:") { const acc = f[3].split(",")[0].trim(); map[f[2]].location = acc !== "NONE" && acc !== ""; }
                        else map[f[2]].camera = f[3].trim() === "yes";
                    }
                    continue;
                }
                if (!cur || eq < 0) continue;
                const key = rest.slice(0, eq), values = list(rest.slice(eq + 1));
                if (kind === "E:") cur[key] = values;
                else if (kind === "M:") cur.meta[key] = values;
                else if (kind === "O:") values.filter(v => v.startsWith("!")).forEach(v => cur.denied[key + ":" + v.slice(1).split(":")[0]] = true);
            }
            apps = Object.values(map).map(a => {
                const info = host.appInfo(a.id);
                a.name = info.name; a.icon = info.icon;
                return a;
            }).sort((a, b) => a.name.localeCompare(b.name));
            loaded = true;
            changed();
        }, 60000);
    }

    // A filesystem entry without :ro / :create.
    function base(entry) { return entry.split(":")[0]; }
    function hasFs(app, key) { return app.filesystems.some(f => base(f) === key || base(f).startsWith(key + "/")); }
    function fullDisk(app) { return app.filesystems.some(f => ["host", "home", "~"].includes(base(f))); }

    // ---- Per category: which apps show, and whether each has access ----
    function appsFor(category) {
        switch (category) {
        case "location": return apps.filter(a => a.location !== null);
        case "camera": return apps.filter(a => a.camera !== null || a.devices.includes("all") || a.denied["devices:all"]);
        case "bluetooth": return apps.filter(a => a.features.includes("bluetooth") || a.denied["features:bluetooth"]);
        case "fulldisk": return apps.filter(a => fullDisk(a) || a.denied["filesystems:host"] || a.denied["filesystems:home"]);
        case "files": return apps.filter(a => folders.some(f => hasFs(a, f.key) || a.denied["filesystems:" + f.key]));
        }
        return [];
    }
    function allowed(category, app) {
        switch (category) {
        case "location": return app.location === true;
        case "camera": return app.camera === true || (app.camera === null && app.devices.includes("all"));
        case "bluetooth": return app.features.includes("bluetooth");
        case "fulldisk": return fullDisk(app);
        case "files": return folders.some(f => hasFs(app, f.key)) || fullDisk(app);
        }
        return false;
    }
    function count(category) { return appsFor(category).filter(a => allowed(category, a)).length; }

    // ---- Changing access (takes effect the next time the app opens) ----
    function override(app, args) {
        host.runAsync("flatpak", ["override", "--user"].concat(args).concat([app.id]), () => load());
    }
    function setAllowed(category, app, on) {
        switch (category) {
        case "location":
            host.runAsync("flatpak", ["permission-set", "location", "location", app.id, on ? "EXACT" : "NONE", "0"], () => load());
            break;
        case "camera":
            // Apps with every device (games, browsers) reach the camera
            // directly: keep their graphics and controllers, drop the rest.
            if (!on && app.devices.includes("all"))
                override(app, ["--nodevice=all", "--device=dri", "--device=input"]);
            else if (on && app.denied["devices:all"])
                override(app, ["--device=all"]);
            host.runAsync("flatpak", ["permission-set", "devices", "camera", app.id, on ? "yes" : "no"], () => load());
            break;
        case "bluetooth":
            override(app, [on ? "--allow=bluetooth" : "--disallow=bluetooth"]);
            break;
        case "fulldisk":
            if (on) {
                // Back to what the app asked for (its home or the whole disk).
                const asked = app.meta.filesystems.map(base).filter(f => ["host", "home", "~"].includes(f));
                override(app, (asked.length ? asked : ["home"]).map(f => "--filesystem=" + (f === "~" ? "home" : f)));
            } else {
                override(app, ["--nofilesystem=host", "--nofilesystem=home"]);
            }
            break;
        }
    }
    function setFolder(app, key, on) { override(app, [(on ? "--filesystem=" : "--nofilesystem=") + key]); }
}
