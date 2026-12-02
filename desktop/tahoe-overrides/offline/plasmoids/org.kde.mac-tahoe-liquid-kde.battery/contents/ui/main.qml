// SPDX-License-Identifier: GPL-3.0-or-later
// MangoOS: macOS Tahoe-style menu bar battery.
// Thin outlined body that fills to the exact charge level, a small nub,
// a bolt while plugged in, red when low, and an optional "72%" label to the
// left (right-click > Show Percentage, off by default like macOS).
// The popup is Tahoe's own BatteryView.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.private.battery as Power
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.mac.tahoe.launcher as Native
import "../../../org.kde.mac-tahoe-liquid-kde.controlcenter/contents/ui" as Controls

PlasmoidItem {
    id: root
    Controls.SettingsEntry { id: settingsEntry; widgetId: Plasmoid.id }
    Plasmoid.hasConfigurationInterface: !settingsEntry.available

    PlasmaCore.Action {
        id: percentAction
        text: i18n("Show Percentage")
        checkable: true
        checked: Plasmoid.configuration.showPercentage
        onTriggered: Plasmoid.configuration.showPercentage = checked
    }
    Plasmoid.contextualActions: [percentAction, settingsEntry]
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    Power.BatteryControlModel { id: power }
    readonly property int level: Math.max(0, Math.min(100, Math.round(power.percent)))
    readonly property bool low: level <= 10 && !power.pluggedIn

    preferredRepresentation: fullRepresentation
    compactRepresentation: null
    fullRepresentation: Item {
        id: button
        readonly property bool showPercent: Plasmoid.configuration.showPercentage && power.hasInternalBatteries
        visible: power.hasInternalBatteries
        implicitWidth: row.implicitWidth + 12
        implicitHeight: 24
        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth
        Layout.maximumWidth: implicitWidth
        Layout.fillHeight: true

        activeFocusOnTab: true
        Accessible.name: i18n("Battery — %1%", root.level)
        Accessible.role: Accessible.Button
        Accessible.onPressAction: popup.visible = !popup.visible
        Keys.onSpacePressed: popup.visible = !popup.visible
        Keys.onReturnPressed: popup.visible = !popup.visible

        Controls.PanelCapsule {
            pressed: pointer.pressed
            visible: pressed || pointer.containsMouse || popup.visible || button.activeFocus
        }
        Native.WallpaperInk {
            id: ink
            item: button
            base: Kirigami.Theme.textColor
            active: Plasmoid.location === PlasmaCore.Types.TopEdge
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 5

            Text {
                visible: button.showPercent
                anchors.verticalCenter: parent.verticalCenter
                text: root.level + "%"
                color: ink.foreground
                font.family: Kirigami.Theme.defaultFont.family
                font.pixelSize: 13
                font.weight: Font.Medium
                renderType: Text.QtRendering
            }

            // Battery glyph: body 25x12, nub 1.5x4.
            Item {
                id: glyph
                width: 27.5
                height: 12
                anchors.verticalCenter: parent.verticalCenter
                readonly property color fg: ink.foreground

                Rectangle {
                    id: body
                    width: 25
                    height: 12
                    radius: 3.5
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.rgba(glyph.fg.r, glyph.fg.g, glyph.fg.b, 0.45)
                    antialiasing: true

                    Rectangle {
                        x: 2
                        y: 2
                        height: parent.height - 4
                        width: Math.max(root.level > 0 ? 2 : 0, (parent.width - 4) * root.level / 100)
                        radius: 1.8
                        color: root.low ? "#ff453a" : glyph.fg
                        antialiasing: true
                    }

                    // Charging bolt, outlined so it reads over the fill.
                    Canvas {
                        id: bolt
                        visible: power.pluggedIn
                        anchors.centerIn: parent
                        width: 9
                        height: 11
                        readonly property color fill: glyph.fg
                        readonly property color edge: Kirigami.Theme.backgroundColor
                        onFillChanged: requestPaint()
                        onEdgeChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.beginPath();
                            ctx.moveTo(5.4, 0.3);
                            ctx.lineTo(1.0, 6.2);
                            ctx.lineTo(4.2, 6.2);
                            ctx.lineTo(3.4, 10.7);
                            ctx.lineTo(8.0, 4.6);
                            ctx.lineTo(4.8, 4.6);
                            ctx.closePath();
                            ctx.lineJoin = "round";
                            ctx.lineWidth = 1.4;
                            ctx.strokeStyle = edge;
                            ctx.stroke();
                            ctx.fillStyle = fill;
                            ctx.fill();
                        }
                    }
                }
                Rectangle {
                    x: body.width + 1
                    width: 1.5
                    height: 4
                    radius: 0.75
                    anchors.verticalCenter: body.verticalCenter
                    color: Qt.rgba(glyph.fg.r, glyph.fg.g, glyph.fg.b, 0.45)
                }
            }
        }

        MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: true
            onClicked: popup.visible = !popup.visible
        }
    }

    Connections { target: Plasmoid; function onActivated() { popup.visible = !popup.visible; } }
    Controls.ControlDialog {
        id: popup
        title: "mttkde-battery"
        visible: false
        visualParent: root
        location: Plasmoid.location
        surfaces: menu.surfaces
        mainItem: Controls.StatusMenuPopup { id: menu; panelHighlight: false; source: Qt.resolvedUrl("../../../org.kde.mac-tahoe-liquid-kde.controlcenter/contents/ui/BatteryView.qml"); width: implicitWidth; height: implicitHeight }
        onVisibleChanged: if (visible) { requestActivate(); menu.forceActiveFocus(); }
    }
}
