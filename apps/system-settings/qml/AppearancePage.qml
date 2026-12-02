// SPDX-License-Identifier: GPL-3.0-or-later
// Appearance, laid out as on macOS Tahoe: Auto / Light / Dark, the accent
// colour, the folder colour (Finder), sidebar icon size and what a click
// in the scroll bar does. Everything applies at once.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

SettingsPage {
    id: page
    title: i18n("Appearance")

    property string mode: "dark"
    property string accent: ""

    // macOS accent colours; the first is the theme's automatic one.
    readonly property var accents: [
        // No override: the theme's own colour, which matches the wallpaper.
        { name: i18n("Automatic"), color: "", hint: i18n("Matches your wallpaper") },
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
    // MangoOS-wide look, shared with Finder (mangoosrc [Appearance]).
    property string folderColour: host.readConfig("mangoosrc", "Appearance", "FolderColour", "")
    property string sidebarSize: host.readConfig("mangoosrc", "Appearance", "SidebarIconSize", "medium")
    property bool pageJumps: host.readConfig("kdeglobals", "KDE", "ScrollbarLeftClickNavigatesByPage", "true") !== "false"
    function setFolderColour(color) {
        folderColour = color;
        host.writeConfig("mangoosrc", "Appearance", "FolderColour", color);
    }
    function setSidebarSize(size) {
        sidebarSize = size;
        host.writeConfig("mangoosrc", "Appearance", "SidebarIconSize", size);
        applicationWindow().sidebarIconSize = size;
    }
    function setPageJumps(on) {
        pageJumps = on;
        host.writeConfig("kdeglobals", "KDE", "ScrollbarLeftClickNavigatesByPage", on ? "true" : "false");
    }
    Component.onCompleted: reload()

    function setMode(value) {
        mode = value;
        shell("mac-tahoe-theme-switch " + value);
    }
    // The accent lives in two places: KDE's colours (Plasma, and apps when
    // they reload) and the Tahoe Kvantum theme (what apps draw with). Set
    // both, then tell running apps again once everything is written: KDE's
    // own notice can arrive before its file is complete, which made each
    // click show the previous colour.
    readonly property string kvantumFiles: "$HOME/.config/Kvantum/mac-tahoe-liquid-kde*/*.kvconfig"
    function kvantumHighlight(color) {
        return "for f in " + kvantumFiles + "; do [ -f \"$f\" ] && sed -i -E 's/^(inactive\\.)?highlight\\.color=.*/\\1highlight.color=" + color + "/' \"$f\"; done; ";
    }
    readonly property string renotify: "sleep 0.4; dbus-send --session --type=signal /KGlobalSettings org.kde.KGlobalSettings.notifyChange int32:0 int32:0"
    function setAccent(color) {
        accent = color;
        // The theme's own colour, kept the first time a fixed colour is chosen,
        // so Automatic can put it back.
        let original = host.readConfig("mangoosrc", "Appearance", "ThemeHighlight", "");
        if (!original) {
            original = host.runText("sh", ["-c", "grep -m1 '^highlight.color=' " + kvantumFiles + " 2>/dev/null | head -1 | cut -d= -f2"]);
            if (original) host.writeConfig("mangoosrc", "Appearance", "ThemeHighlight", original);
        }
        if (color) {
            shell("plasma-apply-colorscheme --accent-color '" + color + "' >/dev/null 2>&1; " + kvantumHighlight(color) + renotify);
            return;
        }
        // Automatic: drop the accent override, re-apply the current scheme and
        // put the theme's own colour back.
        const scheme = host.readConfig("kdeglobals", "General", "ColorScheme", "");
        host.deleteConfig("kdeglobals", "General", "AccentColor");
        host.deleteConfig("kdeglobals", "General", "LastUsedCustomAccentColor");
        shell((scheme ? "plasma-apply-colorscheme BreezeDark >/dev/null 2>&1; plasma-apply-colorscheme '" + scheme + "' >/dev/null 2>&1; " : "")
              + (original ? kvantumHighlight(original) : "") + renotify);
    }

    // A small window for the Appearance pictures: light or dark.
    component MiniWindow: Rectangle {
        property bool darkWindow
        radius: 3
        color: darkWindow ? "#2c2c2e" : "#f5f5f7"
        Rectangle { x: 5; y: 5; width: parent.width * 0.55; height: 4; radius: 2; color: Kirigami.Theme.highlightColor }
        Rectangle { x: 5; y: 12; width: parent.width * 0.4; height: 3; radius: 1.5; color: darkWindow ? "#48484a" : "#d1d1d6" }
        Row {
            x: 5; anchors.bottom: parent.bottom; anchors.bottomMargin: 4
            spacing: 2
            Repeater { model: ["#ff5f57", "#febc2e", "#28c840"]; Rectangle { required property string modelData; width: 4; height: 4; radius: 2; color: modelData } }
        }
    }

    // ---- Appearance: window pictures, as on macOS ------------------------------------------
    component ModeTile: ColumnLayout {
        id: tile
        property string mode
        property string name
        readonly property bool chosen: page.mode === mode
        spacing: 5
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 78; implicitHeight: 52
            radius: 7
            border.width: tile.chosen ? 3 : 0
            border.color: Kirigami.Theme.highlightColor
            clip: true
            // A wallpaper, with a window on it: light, dark, or half and half for Auto.
            gradient: Gradient {
                GradientStop { position: 0; color: tile.mode === "dark" ? "#1b2a4a" : "#7fb2f0" }
                GradientStop { position: 1; color: tile.mode === "dark" ? "#0d1426" : "#3a78d4" }
            }
            Item {
                x: 12; y: 10; width: 56; height: 36
                MiniWindow { anchors.fill: parent; darkWindow: tile.mode === "dark"; visible: tile.mode !== "auto" }
                Item {
                    anchors.fill: parent
                    visible: tile.mode === "auto"
                    clip: true
                    MiniWindow { width: parent.width; height: parent.height; darkWindow: false }
                    Item {
                        x: parent.width / 2; width: parent.width / 2; height: parent.height
                        clip: true
                        MiniWindow { x: -parent.x; width: 56; height: 36; darkWindow: true }
                    }
                }
            }
            TapHandler { onTapped: page.setMode(tile.mode) }
        }
        QQC2.Label {
            Layout.alignment: Qt.AlignHCenter
            text: tile.name
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.weight: tile.chosen ? Font.DemiBold : Font.Normal
            opacity: tile.chosen ? 1 : 0.7
        }
    }

    SettingsGroup {
        Layout.topMargin: 10
        SettingsRow {
            label: i18n("Appearance")
            separator: false
            RowLayout {
                spacing: 14
                ModeTile { mode: "auto"; name: i18n("Auto") }
                ModeTile { mode: "light"; name: i18n("Light") }
                ModeTile { mode: "dark"; name: i18n("Dark") }
            }
        }
    }

    // ---- Theme -----------------------------------------------------------------------------------
    // A colour dot; the chosen one has a ring, and its name below.
    component Swatch: Item {
        id: swatch
        property color colour: "transparent"
        property bool multicolour: false
        property bool chosen: false
        property string name
        signal picked()
        implicitWidth: 24; implicitHeight: 24
        Rectangle {
            anchors.centerIn: parent
            width: 24; height: 24; radius: 12
            color: "transparent"
            border.width: swatch.chosen ? 2 : 0
            border.color: Kirigami.Theme.textColor
            opacity: 0.6
        }
        Rectangle {
            anchors.centerIn: parent
            width: 18; height: 18; radius: 9
            color: swatch.colour
            gradient: swatch.multicolour ? rainbow : null
            Gradient {
                id: rainbow
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#ff5257" }
                GradientStop { position: 0.35; color: "#ffc600" }
                GradientStop { position: 0.65; color: "#62ba46" }
                GradientStop { position: 1.0; color: "#007aff" }
            }
        }
        TapHandler { onTapped: swatch.picked() }
        HoverHandler { id: swatchHover }
        QQC2.ToolTip.visible: swatchHover.hovered
        QQC2.ToolTip.text: swatch.name
    }

    SettingsGroup {
        title: i18n("Theme")
        SettingsRow {
            label: i18n("Colour")
            ColumnLayout {
                spacing: 3
                Row {
                    spacing: 8
                    Repeater {
                        model: page.accents
                        delegate: Swatch {
                            required property var modelData
                            colour: modelData.color || "transparent"
                            multicolour: !modelData.color
                            name: modelData.hint ? modelData.name + " – " + modelData.hint : modelData.name
                            chosen: page.accent === modelData.color
                            onPicked: page.setAccent(modelData.color)
                        }
                    }
                }
                QQC2.Label {
                    Layout.alignment: Qt.AlignRight
                    text: page.accents.find(a => a.color === page.accent)?.name || i18n("Custom")
                    opacity: 0.6
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                }
            }
        }
        SettingsRow {
            label: i18n("Folder colour")
            description: i18n("The colour of folders in Finder and on the desktop")
            separator: false
            QQC2.ComboBox {
                id: folderBox
                implicitWidth: 170
                readonly property var choices: [{ name: i18n("Automatic"), color: "" }].concat(page.accents.filter(a => a.color))
                model: choices
                textRole: "name"
                currentIndex: Math.max(0, choices.findIndex(c => c.color.toLowerCase() === page.folderColour.toLowerCase()))
                onActivated: page.setFolderColour(choices[currentIndex].color)
                // A colour dot beside each name, as macOS's menu.
                delegate: QQC2.ItemDelegate {
                    required property var modelData
                    required property int index
                    width: folderBox.width
                    highlighted: folderBox.highlightedIndex === index
                    contentItem: RowLayout {
                        spacing: 8
                        Rectangle { implicitWidth: 12; implicitHeight: 12; radius: 6; color: modelData.color || Kirigami.Theme.highlightColor }
                        QQC2.Label { text: modelData.name; Layout.fillWidth: true }
                    }
                }
            }
        }
    }

    // ---- Windows ----------------------------------------------------------------------------------
    SettingsGroup {
        title: i18n("Windows")
        SettingsRow {
            label: i18n("Sidebar icon size")
            QQC2.ComboBox {
                implicitWidth: 170
                readonly property var keys: ["small", "medium", "large"]
                model: [i18n("Small"), i18n("Medium"), i18n("Large")]
                currentIndex: Math.max(0, keys.indexOf(page.sidebarSize))
                onActivated: page.setSidebarSize(keys[currentIndex])
            }
        }
        SettingsRow {
            label: i18n("Click in the scroll bar to")
            separator: false
            ColumnLayout {
                spacing: 2
                QQC2.RadioButton { text: i18n("Jump to the next page"); checked: page.pageJumps; onToggled: if (checked) page.setPageJumps(true) }
                QQC2.RadioButton { text: i18n("Jump to the spot that's clicked"); checked: !page.pageJumps; onToggled: if (checked) page.setPageJumps(false) }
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
