// SPDX-License-Identifier: GPL-3.0-or-later
// Finder's toolbar: back/forward, the folder's name, then the view switcher,
// Group, Share, Tags, Action and Search - each a glass capsule.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Item {
    id: toolbar
    property string title
    property bool canBack
    property bool canForward
    property string viewMode
    property alias searchText: search.text
    signal back()
    signal forward()
    signal viewChosen(string mode)
    signal actionMenu(point at)
    signal groupMenu(point at)

    component Capsule: Rectangle {
        height: 34
        radius: 17
        color: Qt.rgba(1, 1, 1, 0.08)
        border.color: Qt.rgba(1, 1, 1, 0.07)
    }
    component ToolIcon: Item {
        id: tool
        property string icon
        property bool active: true
        property bool checked: false
        signal clicked()
        width: 34; height: 30
        Rectangle {
            anchors.centerIn: parent
            width: 30; height: 26; radius: 13
            color: tool.checked ? Qt.rgba(1, 1, 1, 0.16) : (hover.hovered && tool.active ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: 16; height: 16
            source: tool.icon
            isMask: true
            color: "white"
            opacity: tool.active ? 0.9 : 0.3
        }
        HoverHandler { id: hover }
        TapHandler { enabled: tool.active; onTapped: tool.clicked() }
    }

    Row {
        id: left
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12
        Capsule {
            width: navRow.width + 4
            Row {
                id: navRow
                x: 2
                anchors.verticalCenter: parent.verticalCenter
                ToolIcon { icon: "go-previous-symbolic"; active: toolbar.canBack; onClicked: toolbar.back() }
                ToolIcon { icon: "go-next-symbolic"; active: toolbar.canForward; onClicked: toolbar.forward() }
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: toolbar.title
            color: "white"
            font.pixelSize: 15
            font.weight: Font.Bold
            width: Math.min(implicitWidth, toolbar.width - right.width - 140)
            elide: Text.ElideRight
        }
    }

    Row {
        id: right
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10
        Capsule {
            width: viewRow.width + 4
            Row {
                id: viewRow
                x: 2
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: [
                        { mode: "icon", icon: "view-list-icons-symbolic" },
                        { mode: "list", icon: "view-list-details-symbolic" },
                        { mode: "column", icon: "view-file-columns-symbolic" },
                        { mode: "gallery", icon: "view-preview-symbolic" },
                    ]
                    delegate: ToolIcon {
                        required property var modelData
                        icon: modelData.icon
                        checked: toolbar.viewMode === modelData.mode
                        onClicked: toolbar.viewChosen(modelData.mode)
                    }
                }
            }
        }
        Capsule {
            width: groupIcon.width + 4
            ToolIcon {
                id: groupIcon
                x: 2
                anchors.verticalCenter: parent.verticalCenter
                icon: "view-group-symbolic"
                onClicked: toolbar.groupMenu(mapToItem(toolbar, width / 2, height))
            }
        }
        Capsule {
            width: actionRow.width + 4
            Row {
                id: actionRow
                x: 2
                anchors.verticalCenter: parent.verticalCenter
                ToolIcon { icon: "document-share-symbolic"; active: false }
                ToolIcon { icon: "tag-symbolic"; active: false }
                ToolIcon {
                    icon: "view-more-horizontal-symbolic"
                    onClicked: toolbar.actionMenu(mapToItem(toolbar, width / 2, height))
                }
            }
        }
        Capsule {
            width: 180
            Kirigami.Icon {
                x: 11
                anchors.verticalCenter: parent.verticalCenter
                width: 15; height: 15
                source: "search-symbolic"
                isMask: true
                color: Qt.rgba(1, 1, 1, 0.6)
            }
            TextInput {
                id: search
                x: 32
                width: parent.width - 44
                anchors.verticalCenter: parent.verticalCenter
                color: "white"
                font.pixelSize: 13
                clip: true
                selectByMouse: true
                Text {
                    visible: !search.text && !search.activeFocus
                    text: qsTr("Search")
                    color: Qt.rgba(1, 1, 1, 0.45)
                    font: search.font
                }
                Keys.onEscapePressed: { text = ""; focus = false; }
            }
        }
    }
}
