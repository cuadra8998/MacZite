// SPDX-License-Identifier: GPL-3.0-or-later
// A row that opens a sub-page, as in macOS's General list: coloured icon
// tile, label, optional value on the right, chevron.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.ItemDelegate {
    id: row
    property string label
    property string value
    property string iconName
    property color tint: "#8e8e93"
    property bool separator: true
    Layout.fillWidth: true
    implicitHeight: 40
    leftPadding: 10; rightPadding: 10
    hoverEnabled: true
    background: Rectangle {
        color: Kirigami.Theme.textColor
        opacity: row.down ? 0.10 : row.hovered ? 0.05 : 0
        Rectangle {
            visible: row.separator
            anchors.bottom: parent.bottom
            anchors.left: parent.left; anchors.leftMargin: 44
            anchors.right: parent.right; anchors.rightMargin: 12
            height: 1
            color: Qt.rgba(0.5, 0.5, 0.5, 0.18)
        }
    }
    contentItem: RowLayout {
        spacing: 10
        Rectangle {
            implicitWidth: 24; implicitHeight: 24
            radius: 6
            color: row.tint
            Kirigami.Icon {
                anchors.centerIn: parent
                width: 16; height: 16
                source: row.iconName
                isMask: true
                color: "white"
            }
        }
        QQC2.Label { text: row.label; Layout.fillWidth: true; elide: Text.ElideRight }
        QQC2.Label { visible: row.value !== ""; text: row.value; opacity: 0.55 }
        Kirigami.Icon {
            implicitWidth: 14; implicitHeight: 14
            source: "go-next-symbolic"
            opacity: 0.45
        }
    }
}
