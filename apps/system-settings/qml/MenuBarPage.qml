// SPDX-License-Identifier: GPL-3.0-or-later
// Menu Bar - macOS layout: hiding, battery percentage, clock options and
// which modules Control Center shows. All values live in the Plasma
// widgets of the menu bar panel and apply immediately.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

SettingsPage {
    id: page
    title: i18n("Menu Bar")

    readonly property string barFind:
        'const p = panels().find(p => p.widgets().some(w => w.type === "org.kde.mac.tahoe.liquid.globalmenu"));'
    property var state: ({})
    property bool loading: true

    readonly property var controlCenter: [
        { key: "showWifi", name: i18n("Wi-Fi") },
        { key: "showBluetooth", name: i18n("Bluetooth") },
        { key: "showBattery", name: i18n("Battery") },
        { key: "showMedia", name: i18n("Now Playing") },
        { key: "showFocus", name: i18n("Focus") },
        { key: "showDisplay", name: i18n("Display") },
        { key: "showAudio", name: i18n("Sound") },
        { key: "showMirroring", name: i18n("Screen Mirroring") },
        { key: "showDarkMode", name: i18n("Dark Mode") },
        { key: "showScreenshot", name: i18n("Screenshot") },
        { key: "showSharing", name: i18n("File Sharing") },
        { key: "showNotifications", name: i18n("Notifications") },
    ]

    function widgetJs(type) {
        return 'const w_' + type.replace(/[^a-z]/gi, "_") + ' = p ? p.widgets().find(w => w.type === "' + type + '") : null;';
    }
    function reload() {
        loading = true;
        state = plasma(barFind
            + 'const o = { cc: {} };'
            + 'if (p) { o.hiding = p.hiding;'
            + '  const b = p.widgets().find(w => w.type === "org.kde.mac-tahoe-liquid-kde.battery");'
            + '  if (b) { b.currentConfigGroup = ["General"]; o.percent = String(b.readConfig("showPercentage", "false")) === "true"; o.hasBattery = true; }'
            + '  const c = p.widgets().find(w => w.type === "org.kde.plasma.digitalclock");'
            + '  if (c) { c.currentConfigGroup = ["Appearance"]; o.hasClock = true;'
            + '    o.showDate = String(c.readConfig("showDate", "true")) === "true";'
            + '    o.dateFormat = String(c.readConfig("customDateFormat", "ddd MMM d"));'
            + '    o.use24 = Number(c.readConfig("use24hFormat", 1));'
            + '    o.seconds = Number(c.readConfig("showSeconds", 0)); }'
            + '  const cc = p.widgets().find(w => w.type === "org.kde.mac-tahoe-liquid-kde.controlcenter");'
            + '  if (cc) { cc.currentConfigGroup = ["General"];'
            + '    for (const k of ' + JSON.stringify(controlCenter.map(c => c.key)) + ')'
            + '      o.cc[k] = String(cc.readConfig(k, k === "showNotifications" ? "false" : "true")) === "true"; } }'
            + 'print(JSON.stringify(o));') || ({ cc: {} });
        loading = false;
    }
    Component.onCompleted: reload()

    function setWidget(type, group, key, jsValue) {
        if (loading) return;
        plasma(barFind + 'const w = p ? p.widgets().find(w => w.type === "' + type + '") : null;'
            + 'if (w) { w.currentConfigGroup = ["' + group + '"]; w.writeConfig("' + key + '", ' + jsValue + '); w.reloadConfig(); } print("{}");');
    }
    function setClock(key, jsValue) {
        setWidget("org.kde.plasma.digitalclock", "Appearance", key, jsValue);
    }

    SettingsGroup {
        SettingsRow {
            label: i18n("Automatically hide and show the menu bar")
            separator: false
            QQC2.ComboBox {
                model: [i18n("Never"), i18n("Always")]
                currentIndex: page.state.hiding === "autohide" ? 1 : 0
                onActivated: if (!page.loading) page.plasma(page.barFind + 'if (p) p.hiding = '
                    + JSON.stringify(currentIndex === 1 ? "autohide" : "none") + '; print("{}");')
            }
        }
    }

    SettingsGroup {
        title: i18n("Battery")
        visible: !!page.state.hasBattery
        SettingsRow {
            label: i18n("Show Percentage")
            separator: false
            QQC2.Switch {
                checked: !!page.state.percent
                onToggled: page.setWidget("org.kde.mac-tahoe-liquid-kde.battery", "General", "showPercentage", checked)
            }
        }
    }

    SettingsGroup {
        title: i18n("Clock")
        visible: !!page.state.hasClock
        SettingsRow {
            label: i18n("Show date")
            QQC2.Switch {
                checked: page.state.showDate !== false
                onToggled: page.setClock("showDate", checked)
            }
        }
        SettingsRow {
            label: i18n("Show the day of the week")
            QQC2.Switch {
                checked: String(page.state.dateFormat || "").startsWith("ddd")
                onToggled: {
                    page.setClock("dateFormat", JSON.stringify("custom"));
                    page.setClock("customDateFormat", JSON.stringify(checked ? "ddd MMM d" : "MMM d"));
                }
            }
        }
        SettingsRow {
            label: i18n("Use a 24-hour clock")
            QQC2.Switch {
                checked: page.state.use24 === 2
                onToggled: page.setClock("use24hFormat", checked ? 2 : 0)
            }
        }
        SettingsRow {
            label: i18n("Display the time with seconds")
            separator: false
            QQC2.Switch {
                checked: page.state.seconds === 2
                onToggled: page.setClock("showSeconds", checked ? 2 : 0)
            }
        }
    }

    SettingsGroup {
        title: i18n("Control Center")
        footer: i18n("Choose which controls appear in Control Center.")
        Repeater {
            model: page.controlCenter
            delegate: SettingsRow {
                required property var modelData
                required property int index
                label: modelData.name
                separator: index < page.controlCenter.length - 1
                QQC2.Switch {
                    checked: page.state.cc ? page.state.cc[modelData.key] !== false : true
                    onToggled: page.setWidget("org.kde.mac-tahoe-liquid-kde.controlcenter", "General", modelData.key, checked)
                }
            }
        }
    }
}
