// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import "ControlStyle.js" as Style
import QtQuick.Layouts
import org.kde.mac.tahoe.launcher as Native
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
Item {
    id: button
    property string symbol
    property string label
    property bool wallpaperTint: false
    property bool selected: false
    signal clicked()
    property real iconSize: 16
    // macOS menu bar: an icon that comes or goes grows or shrinks on a
    // spring (the icons beside it slide over) and fades. "shown" is the
    // widget's own say (the Focus moon); "mangoosHidden" is set by
    // System Settings > Menu Bar. No animation when the bar first loads.
    property bool shown: true
    readonly property bool userHidden: Plasmoid.configuration.mangoosHidden === true
    property real reveal: shown && !userHidden ? 1 : 0
    Behavior on reveal { SpringAnimation { spring: 4.5; damping: 0.3; epsilon: 0.005 } }
    implicitWidth: Style.panelButtonWidth * Math.max(0, reveal)
    implicitHeight: Style.panelButtonWidth
    visible: reveal > 0.01
    Layout.minimumWidth: implicitWidth
    Layout.preferredWidth: implicitWidth
    Layout.maximumWidth: implicitWidth
    Layout.fillHeight: true
    activeFocusOnTab: true
    Accessible.name: label
    Accessible.role: Accessible.Button
    Accessible.onPressAction: clicked()
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    PanelCapsule {
        pressed: pointer.pressed
        visible: pressed || pointer.containsMouse || button.selected || button.activeFocus
    }
    Native.WallpaperInk {
        id: ink
        item: button
        base: Kirigami.Theme.textColor
        active: button.wallpaperTint
    }
    Kirigami.Icon {
        anchors.centerIn: parent
        opacity: Math.min(1, button.reveal)
        scale: 0.55 + 0.45 * Math.min(1.15, button.reveal)
        width: Math.min(Style.panelButtonWidth, parent.height, button.iconSize)
        roundToIconSize: false
        height: width
        source: Style.symbol(button.symbol)
        isMask: true
        color: ink.foreground
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        onClicked: button.clicked()
    }
}
