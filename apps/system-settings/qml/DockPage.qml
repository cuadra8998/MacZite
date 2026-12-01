// SPDX-License-Identifier: GPL-3.0-or-later
// Desktop & Dock - macOS layout. Reads and writes the live Plasma dock
// (Tahoe's task manager panel), KWin's minimize effect and title bar action.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

SettingsPage {
    id: page
    title: i18n("Desktop & Dock")

    readonly property string dockFind:
        'const p = panels().find(p => p.widgets().some(w => w.type === "org.kde.mac.tahoe.liquid.icontasks" || w.type === "org.kde.mac.tahoe.liquid.taskmanager"));'
        + 'const t = p ? p.widgets().find(w => w.type === "org.kde.mac.tahoe.liquid.icontasks" || w.type === "org.kde.mac.tahoe.liquid.taskmanager") : null;'
    readonly property string genieId: host.fileExists("/usr/lib64/qt6/plugins/kwin/effects/plugins/maczite_genie.so")
        ? "maczite_genie" : "magiclamp"
    property var dock: ({})
    property bool loading: true

    function reload() {
        loading = true;
        dock = plasma(dockFind + 'const o = {}; if (p && t) { t.currentConfigGroup = ["General"];'
            + 'o.height = p.height; o.location = p.location; o.hiding = p.hiding;'
            + 'o.magnification = Number(t.readConfig("dockMagnification", 110));'
            + 'o.recents = String(t.readConfig("showRecentApps", "false")) === "true"; }'
            + 'print(JSON.stringify(o));') || ({});
        sizeSlider.value = dock.height || 64;
        magnifySwitch.checked = (dock.magnification || 100) > 100;
        magnifySlider.value = Math.max(105, dock.magnification || 130);
        positionBox.currentIndex = ["left", "bottom", "right"].indexOf(dock.location || "bottom");
        autohideSwitch.checked = dock.hiding === "autohide";
        recentsSwitch.checked = !!dock.recents;
        minimizeBox.currentIndex = host.readConfig("kwinrc", "Plugins", "squashEnabled", "false") === "true"
            && host.readConfig("kwinrc", "Plugins", genieId + "Enabled", "false") !== "true" ? 1 : 0;
        const dbl = host.readConfig("kwinrc", "Windows", "TitlebarDoubleClickCommand", "Maximize");
        titlebarBox.currentIndex = Math.max(0, ["Maximize", "Minimize", "Nothing"].indexOf(dbl));
        loading = false;
    }
    Component.onCompleted: reload()

    function setPanel(prop, jsValue) {
        if (loading) return;
        plasma(dockFind + 'if (p) p.' + prop + ' = ' + jsValue + '; print("{}");');
    }
    function setDock(key, jsValue) {
        if (loading) return;
        plasma(dockFind + 'if (t) { t.currentConfigGroup = ["General"]; t.writeConfig("' + key + '", ' + jsValue + '); t.reloadConfig(); } print("{}");');
    }
    function setMinimizeEffect(genie) {
        if (loading) return;
        const on = genie ? genieId : "squash";
        const off = genie ? ["squash", "magiclamp"] : [genieId, "magiclamp"];
        for (const e of off) {
            if (e === on) continue;
            host.writeConfig("kwinrc", "Plugins", e + "Enabled", "false");
            if (host.kwinEffectLoaded(e)) host.kwinUnloadEffect(e);
        }
        host.writeConfig("kwinrc", "Plugins", on + "Enabled", "true");
        host.kwinLoadEffect(on);
    }

    SettingsGroup {
        title: i18n("Dock")
        SettingsRow {
            label: i18n("Size")
            RowLayout {
                QQC2.Label { text: i18n("Small"); opacity: 0.55; font.pointSize: Kirigami.Theme.smallFont.pointSize }
                QQC2.Slider {
                    id: sizeSlider
                    implicitWidth: 180
                    from: 44; to: 96; stepSize: 2
                    onPressedChanged: if (!pressed) page.setPanel("height", Math.round(value))
                }
                QQC2.Label { text: i18n("Large"); opacity: 0.55; font.pointSize: Kirigami.Theme.smallFont.pointSize }
            }
        }
        SettingsRow {
            label: i18n("Magnification")
            RowLayout {
                QQC2.Slider {
                    id: magnifySlider
                    implicitWidth: 180
                    enabled: magnifySwitch.checked
                    from: 110; to: 250; stepSize: 10
                    onPressedChanged: if (!pressed) page.setDock("dockMagnification", Math.round(value))
                }
                QQC2.Switch {
                    id: magnifySwitch
                    onToggled: page.setDock("dockMagnification", checked ? Math.round(magnifySlider.value) : 100)
                }
            }
        }
        SettingsRow {
            label: i18n("Position on screen")
            QQC2.ComboBox {
                id: positionBox
                model: [i18n("Left"), i18n("Bottom"), i18n("Right")]
                onActivated: page.setPanel("location", JSON.stringify(["left", "bottom", "right"][currentIndex]))
            }
        }
        SettingsRow {
            label: i18n("Minimize windows using")
            QQC2.ComboBox {
                id: minimizeBox
                model: [i18n("Genie Effect"), i18n("Scale Effect")]
                onActivated: page.setMinimizeEffect(currentIndex === 0)
            }
        }
        SettingsRow {
            label: i18n("Double-click a window's title bar to")
            QQC2.ComboBox {
                id: titlebarBox
                model: [i18n("Fill"), i18n("Minimize"), i18n("Do Nothing")]
                onActivated: {
                    if (page.loading) return;
                    page.host.writeConfig("kwinrc", "Windows", "TitlebarDoubleClickCommand",
                                          ["Maximize", "Minimize", "Nothing"][currentIndex]);
                    page.host.kwinReconfigure();
                }
            }
        }
        SettingsRow {
            label: i18n("Automatically hide and show the Dock")
            QQC2.Switch {
                id: autohideSwitch
                onToggled: page.setPanel("hiding", JSON.stringify(checked ? "autohide" : "none"))
            }
        }
        SettingsRow {
            label: i18n("Show suggested and recent apps in Dock")
            separator: false
            QQC2.Switch {
                id: recentsSwitch
                onToggled: page.setDock("showRecentApps", checked ? "true" : "false")
            }
        }
    }

    SettingsGroup {
        title: i18n("Windows")
        SettingsRow {
            label: i18n("Hot Corners")
            description: i18n("Choose what happens when the pointer moves into a screen corner.")
            separator: false
            QQC2.Button {
                text: i18n("Hot Corners…")
                onClicked: page.host.openExternal("kcm_kwinscreenedges")
            }
        }
    }
}
