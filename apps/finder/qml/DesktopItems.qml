// SPDX-License-Identifier: GPL-3.0-or-later
// Disks and servers on the desktop, stacked down the top-right corner like
// macOS. Only the icons take the pointer; the rest of the strip lets clicks
// through to the desktop.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Window
import org.kde.layershell as LayerShell
import org.kde.kirigami as Kirigami
import org.kde.mac.tahoe.launcher as Native

Window {
    id: strip
    color: "transparent"
    visible: true
    width: 128
    height: Screen.height

    // KWin treats "dock" layers as shell surfaces (no frame blur from the glass effect).
    LayerShell.Window.scope: "dock"
    LayerShell.Window.layer: LayerShell.Window.LayerBottom
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    readonly property var defaults: ({ harddisks: false, external: true, cds: true, servers: false })
    property var items: []
    property int selected: -1
    function refresh() {
        items = places.volumes().filter(v => host.setting("Desktop_" + v.category, defaults[v.category]));
    }
    Component.onCompleted: refresh()
    Connections { target: places; function onSidebarChanged() { strip.refresh(); } }
    Connections { target: host; function onSettingsChanged() { strip.refresh(); } }

    readonly property real cellHeight: 104
    readonly property real top: 42   // below the menu bar

    // Only the icons take input (glass: false - no blur).
    Native.ControlGlass {
        window: strip
        // A 1-pixel glass island keeps the compositor from frosting the
        // whole (transparent) strip when no region is given.
        surfaces: [{ x: 0, y: 0, width: 1, height: 1, radius: 0 }].concat(strip.items.length
            ? [{ x: 0, y: strip.top, width: strip.width, height: strip.items.length * strip.cellHeight, glass: false }] : [])
    }

    Column {
        y: strip.top
        width: strip.width
        Repeater {
            model: strip.items
            delegate: Item {
                id: volume
                required property var modelData
                required property int index
                readonly property bool chosen: strip.selected === index
                width: strip.width
                height: strip.cellHeight
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 4
                    width: 74; height: 70
                    radius: 8
                    color: volume.chosen ? Qt.rgba(0, 0, 0, 0.28) : "transparent"
                    border.color: volume.chosen ? Qt.rgba(1, 1, 1, 0.35) : "transparent"
                }
                Kirigami.Icon {
                    id: icon
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 8
                    width: 64; height: 64
                    source: volume.modelData.iconName || "drive-harddisk"
                    opacity: volume.modelData.mounted ? 1 : 0.6
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: icon.y + icon.height + 4
                    width: Math.min(label.implicitWidth + 10, strip.width - 8)
                    height: label.implicitHeight + 2
                    radius: 4
                    color: volume.chosen ? Kirigami.Theme.highlightColor : "transparent"
                }
                Text {
                    id: label
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: icon.y + icon.height + 5
                    width: Math.min(implicitWidth, strip.width - 12)
                    elide: Text.ElideMiddle
                    text: volume.modelData.name
                    color: "white"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    style: volume.chosen ? Text.Normal : Text.Raised
                    styleColor: Qt.rgba(0, 0, 0, 0.7)
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPressed: strip.selected = volume.index
                    onDoubleClicked: strip.open(volume.modelData)
                    onClicked: mouse => { if (mouse.button === Qt.RightButton) menu.popupFor(volume.modelData); }
                }
            }
        }
    }

    function open(volume) {
        if (!volume.mounted) places.mount(volume.row);
        host.newWindow(volume.url);
    }

    QQC2.Menu {
        id: menu
        property var volume: null
        function popupFor(v) { volume = v; popup(); }
        QQC2.MenuItem { text: qsTr("Open"); icon.name: "document-open"; onTriggered: strip.open(menu.volume) }
        QQC2.MenuSeparator { visible: !!menu.volume && menu.volume.ejectable }
        QQC2.MenuItem {
            visible: !!menu.volume && menu.volume.ejectable
            height: visible ? implicitHeight : 0
            text: qsTr("Eject “%1”").arg(menu.volume ? menu.volume.name : "")
            icon.name: "media-eject"
            onTriggered: places.eject(menu.volume.row)
        }
    }
}
