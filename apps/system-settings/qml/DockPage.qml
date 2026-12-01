// SPDX-License-Identifier: GPL-3.0-or-later
// Desktop & Dock - macOS layout. The Dock settings live in macziterc [Dock]
// and the MacZite Dock applies them as they change. KWin's minimize effect
// and the title bar double-click action are set here too.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

SettingsPage {
    id: page
    title: i18n("Desktop & Dock")

    readonly property string genieId: host.fileExists("/usr/lib64/qt6/plugins/kwin/effects/plugins/maczite_genie.so")
        ? "maczite_genie" : "magiclamp"
    property bool loading: true

    function dockValue(key, fallback) { return host.readConfig("macziterc", "Dock", key, fallback); }
    function setDockValue(key, value) {
        if (!loading) host.writeConfig("macziterc", "Dock", key, String(value));
    }

    function reload() {
        loading = true;
        sizeSlider.value = Number(dockValue("IconSize", "48")) || 48;
        const magnification = Number(dockValue("Magnification", "2")) || 2;
        magnifySwitch.checked = magnification > 1.01;
        magnifySlider.value = magnification > 1.01 ? magnification : 2;
        autohideSwitch.checked = dockValue("Autohide", "false") === "true";
        animateSwitch.checked = dockValue("AnimateLaunch", "true") !== "false";
        indicatorSwitch.checked = dockValue("Indicators", "true") !== "false";
        minimizeBox.currentIndex = host.readConfig("kwinrc", "Plugins", "squashEnabled", "false") === "true"
            && host.readConfig("kwinrc", "Plugins", genieId + "Enabled", "false") !== "true" ? 1 : 0;
        const dbl = host.readConfig("kwinrc", "Windows", "TitlebarDoubleClickCommand", "Maximize");
        titlebarBox.currentIndex = Math.max(0, ["Maximize", "Minimize", "Nothing"].indexOf(dbl));
        loading = false;
    }
    Component.onCompleted: reload()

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
                    from: 16; to: 128; stepSize: 1
                    // Live, like macOS: the Dock follows the slider.
                    onMoved: page.setDockValue("IconSize", Math.round(value))
                }
                QQC2.Label { text: i18n("Large"); opacity: 0.55; font.pointSize: Kirigami.Theme.smallFont.pointSize }
            }
        }
        SettingsRow {
            label: i18n("Magnification")
            RowLayout {
                QQC2.Label { text: i18n("Small"); opacity: 0.55; font.pointSize: Kirigami.Theme.smallFont.pointSize }
                QQC2.Slider {
                    id: magnifySlider
                    implicitWidth: 180
                    enabled: magnifySwitch.checked
                    from: 1.2; to: 2.6; stepSize: 0.05
                    onMoved: page.setDockValue("Magnification", value.toFixed(2))
                }
                QQC2.Label { text: i18n("Large"); opacity: 0.55; font.pointSize: Kirigami.Theme.smallFont.pointSize }
                QQC2.Switch {
                    id: magnifySwitch
                    onToggled: page.setDockValue("Magnification", checked ? magnifySlider.value.toFixed(2) : "1")
                }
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
                onToggled: page.setDockValue("Autohide", checked)
            }
        }
        SettingsRow {
            label: i18n("Animate opening applications")
            QQC2.Switch {
                id: animateSwitch
                onToggled: page.setDockValue("AnimateLaunch", checked)
            }
        }
        SettingsRow {
            label: i18n("Show indicators for open applications")
            separator: false
            QQC2.Switch {
                id: indicatorSwitch
                onToggled: page.setDockValue("Indicators", checked)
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
