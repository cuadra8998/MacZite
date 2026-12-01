// SPDX-License-Identifier: GPL-3.0-or-later
// One row in a settings group: label (and optional description) on the
// left, a control on the right, a hairline separator below.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Item {
    id: row
    property string label
    property string description
    property bool separator: true
    default property alias control: slot.data
    Layout.fillWidth: true
    implicitHeight: Math.max(40, texts.implicitHeight + 16, slot.childrenRect.height + 12)

    ColumnLayout {
        id: texts
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.right: slot.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        QQC2.Label {
            Layout.fillWidth: true
            text: row.label
            wrapMode: Text.Wrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: row.description !== ""
            text: row.description
            wrapMode: Text.Wrap
            opacity: 0.55
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }
    }
    Item {
        id: slot
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
    }
    Rectangle {
        visible: row.separator
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        height: 1
        color: Qt.rgba(0.5, 0.5, 0.5, 0.18)
    }
}
