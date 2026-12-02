// SPDX-License-Identifier: GPL-3.0-or-later
// A macOS 26 menu: compact, rounded and translucent. Drawn inside Finder's
// window: separate popup windows can't be placed at the pointer here.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Templates as T

QQC2.Menu {
    id: menu
    popupType: T.Popup.Item
    padding: 5
    overlap: 4
    cascade: true
    delegate: FinderMenuItem {}
    background: Rectangle {
        implicitWidth: 230
        radius: 13
        color: Qt.rgba(0.16, 0.16, 0.17, 0.97)
        border.color: Qt.rgba(1, 1, 1, 0.13)
    }
}
