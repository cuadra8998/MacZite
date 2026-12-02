// SPDX-License-Identifier: GPL-3.0-or-later
// Appearance - macOS layout: Auto / Light / Dark tiles and accent colours.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

SettingsPage {
    id: page
    title: i18n("Appearance")

    property string mode: "dark"
    property string accent: ""

    // macOS accent colours (Multicolor = the theme's own colours).
    readonly property var accents: [
        { name: i18n("Multicolor"), color: "" },
        { name: i18n("Blue"), color: "#007aff" },
        { name: i18n("Purple"), color: "#a550a7" },
        { name: i18n("Pink"), color: "#f74f9e" },
        { name: i18n("Red"), color: "#ff5257" },
        { name: i18n("Orange"), color: "#f7821b" },
        { name: i18n("Yellow"), color: "#ffc600" },
        { name: i18n("Green"), color: "#62ba46" },
        { name: i18n("Graphite"), color: "#8c8c8c" },
    ]

    function shell(cmd) {
        host.launch("sh", ["-c", "PATH=\"$HOME/.local/bin:$PATH\"; " + cmd]);
    }
    function reload() {
        const state = host.runJson("cat", [host.runText("sh", ["-c", "echo $HOME"]) + "/.local/state/mac-tahoe-liquid-kde/appearance.json"]);
        mode = state.preference || "dark";
        const rgb = host.readConfig("kdeglobals", "General", "AccentColor", "");
        if (!rgb) {
            accent = "";
        } else {
            const parts = rgb.split(",").map(n => Number(n));
            accent = parts.length >= 3
                ? "#" + parts.slice(0, 3).map(n => n.toString(16).padStart(2, "0")).join("")
                : (rgb.startsWith("#") ? rgb.toLowerCase() : "");
        }
    }
    Component.onCompleted: reload()

    function setMode(value) {
        mode = value;
        shell("mac-tahoe-theme-switch " + value);
    }
    function setAccent(color) {
        accent = color;
        if (color) {
            shell("plasma-apply-colorscheme --accent-color '" + color + "'");
            return;
        }
        // Multicolor: drop the accent override and re-apply the current scheme.
        const scheme = host.readConfig("kdeglobals", "General", "ColorScheme", "");
        host.deleteConfig("kdeglobals", "General", "AccentColor");
        host.deleteConfig("kdeglobals", "General", "LastUsedCustomAccentColor");
        if (scheme)
            shell("plasma-apply-colorscheme BreezeDark >/dev/null 2>&1; plasma-apply-colorscheme '" + scheme + "'");
    }

    SettingsGroup {
        title: i18n("Appearance")
        Item {
            Layout.fillWidth: true
            implicitHeight: tiles.implicitHeight + 24
            RowLayout {
                id: tiles
                anchors.centerIn: parent
                spacing: 18
                Repeater {
                    model: [
                        { id: "auto", name: i18n("Auto") },
                        { id: "light", name: i18n("Light") },
                        { id: "dark", name: i18n("Dark") },
                    ]
                    delegate: ColumnLayout {
                        id: tile
                        required property var modelData
                        readonly property bool chosen: page.mode === modelData.id
                        spacing: 6
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: 86
                            implicitHeight: 56
                            radius: 8
                            border.width: tile.chosen ? 3 : 1
                            border.color: tile.chosen ? Kirigami.Theme.highlightColor : Qt.rgba(0.5, 0.5, 0.5, 0.35)
                            clip: true
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: tile.modelData.id === "dark" ? "#1e2a44" : "#9ec5f5" }
                                GradientStop { position: tile.modelData.id === "auto" ? 0.5 : 1.0; color: tile.modelData.id === "dark" ? "#1e2a44" : "#9ec5f5" }
                                GradientStop { position: tile.modelData.id === "auto" ? 0.501 : 1.0; color: tile.modelData.id === "light" ? "#9ec5f5" : "#1e2a44" }
                                GradientStop { position: 1.0; color: tile.modelData.id === "light" ? "#9ec5f5" : "#1e2a44" }
                            }
                            Rectangle {
                                x: 10; y: 12; width: 52; height: 34; radius: 4
                                color: tile.modelData.id === "dark" ? "#2b2d31" : tile.modelData.id === "light" ? "#f2f2f4" : "transparent"
                                border.width: tile.modelData.id === "auto" ? 0 : 1
                                border.color: Qt.rgba(0, 0, 0, 0.15)
                                Rectangle {
                                    visible: tile.modelData.id === "auto"
                                    anchors.fill: parent
                                    radius: 4
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "#f2f2f4" }
                                        GradientStop { position: 0.6; color: "#f2f2f4" }
                                        GradientStop { position: 0.601; color: "#2b2d31" }
                                        GradientStop { position: 1.0; color: "#2b2d31" }
                                    }
                                }
                            }
                            TapHandler { onTapped: page.setMode(tile.modelData.id) }
                        }
                        QQC2.Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: tile.modelData.name
                            font.weight: tile.chosen ? Font.DemiBold : Font.Normal
                        }
                    }
                }
            }
        }
    }

    SettingsGroup {
        title: i18n("Theme")
        SettingsRow {
            label: i18n("Accent color")
            description: page.accents.find(a => a.color === page.accent)?.name || i18n("Custom")
            separator: false
            Row {
                spacing: 8
                Repeater {
                    model: page.accents
                    delegate: Rectangle {
                        id: swatch
                        required property var modelData
                        readonly property bool chosen: page.accent === modelData.color
                        width: 18; height: 18; radius: 9
                        color: modelData.color || "transparent"
                        gradient: modelData.color ? null : rainbow
                        border.width: chosen ? 2 : 0
                        border.color: Kirigami.Theme.textColor
                        Gradient {
                            id: rainbow
                            GradientStop { position: 0.0; color: "#ff5257" }
                            GradientStop { position: 0.35; color: "#ffc600" }
                            GradientStop { position: 0.65; color: "#62ba46" }
                            GradientStop { position: 1.0; color: "#007aff" }
                        }
                        Rectangle {
                            visible: swatch.chosen
                            anchors.centerIn: parent
                            width: 6; height: 6; radius: 3
                            color: "white"
                        }
                        TapHandler { onTapped: page.setAccent(swatch.modelData.color) }
                        QQC2.ToolTip.visible: hover.hovered
                        QQC2.ToolTip.text: modelData.name
                        HoverHandler { id: hover }
                    }
                }
            }
        }
    }

    // Options the Tahoe theme still keeps in its own panels, until MangoOS
    // has native pages for them; they open from here so there is one
    // Settings app.
    SettingsGroup {
        title: i18n("More")
        Repeater {
            model: [
                { label: i18n("Icons & Fonts"), section: "theme" },
                { label: i18n("Window Style"), description: i18n("Buttons, shadows and glass"), section: "windows" },
                { label: i18n("Desktop Widgets"), section: "desktop" },
                { label: i18n("Startup & Display"), description: i18n("Boot animation and OLED protection"), section: "startup" },
            ]
            delegate: SettingsRow {
                id: moreRow
                required property var modelData
                required property int index
                label: modelData.label
                description: modelData.description || ""
                separator: index > 0
                QQC2.Button {
                    text: i18n("Open…")
                    onClicked: host.launch("sh", ["-c", "PATH=\"$HOME/.local/bin:$PATH\" exec mac-tahoe-settings --section=" + moreRow.modelData.section])
                }
            }
        }
    }
}
