// SPDX-License-Identifier: GPL-3.0-or-later
// macOS Focus tile: the moon disc turns Do Not Disturb on or off, the rest
// of the tile opens the Focus module (Do Not Disturb for a while, settings).
import QtQuick
import QtQuick.Controls as QQC
import org.kde.notificationmanager as Notifications
ControlAction {
    id: control
    text: i18n("Focus")
    symbol: "weather-clear-night"
    iconDisc: true
    discToggles: true
    disclosure: true
    active: on
    signal detailsRequested()
    property var settings: nativeSettings
    Notifications.Settings { id: nativeSettings }
    property date now: new Date()
    Timer { interval: 1000; running: control.visible; repeat: true; onTriggered: control.now = new Date() }
    readonly property bool on: control.settings.notificationsInhibitedUntil > now || control.settings.notificationsInhibitedByApplication
    subtitle: on ? i18n("Do Not Disturb") : ""
    onDiscClicked: {
        if (control.settings.notificationsInhibitedByApplication) return;
        // On until turned off, as macOS does from the tile.
        control.settings.notificationsInhibitedUntil = on ? new Date(0) : new Date(Date.now() + 100 * 365 * 86400000);
        control.settings.save();
    }
    onClicked: control.detailsRequested()
    QQC.ToolTip.visible: hovered && control.settings.notificationsInhibitedByApplication
    QQC.ToolTip.text: i18n("Controlled by another application")
}
