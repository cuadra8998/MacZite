// SPDX-License-Identifier: GPL-3.0-or-later
// macOS Tahoe Focus module: Do Not Disturb, how long for, and the settings.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as Notifications
Page {
    id: view
    title: i18n("Focus")
    spacing: 2
    Layout.preferredWidth: 280
    Notifications.Settings { id: settings }
    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: view.now = new Date() }
    readonly property bool byApp: settings.notificationsInhibitedByApplication
    readonly property bool on: settings.notificationsInhibitedUntil > now || byApp
    // An end time more than a year away means "until turned off".
    readonly property bool untilOff: settings.notificationsInhibitedUntil.getTime() - now.getTime() > 365 * 86400000
    function inhibitUntil(date) {
        settings.notificationsInhibitedUntil = date;
        settings.save();
    }
    function at(hour, dayOffset) {
        const d = new Date(now);
        d.setDate(d.getDate() + dayOffset);
        d.setHours(hour, 0, 0, 0);
        return d;
    }
    StatusMenuRow {
        Layout.fillWidth: true
        text: i18n("Do Not Disturb")
        symbol: "weather-clear-night"
        selected: view.on
        enabled: !view.byApp
        detail: view.byApp ? i18n("By an app")
            : view.on && !view.untilOff ? i18n("Until %1", Qt.formatTime(settings.notificationsInhibitedUntil, Qt.locale().timeFormat(Locale.ShortFormat))) : ""
        onClicked: view.inhibitUntil(view.on ? new Date(0) : new Date(Date.now() + 100 * 365 * 86400000))
    }
    StatusMenuDivider {}
    ControlLabel { text: i18n("Turn On"); font.weight: Font.DemiBold; font.pixelSize: 12; opacity: 0.6; Layout.leftMargin: 6; Layout.topMargin: 4; Layout.bottomMargin: 2 }
    StatusMenuRow {
        Layout.fillWidth: true
        text: i18n("For 1 hour")
        enabled: !view.byApp
        onClicked: view.inhibitUntil(new Date(Date.now() + 3600000))
    }
    StatusMenuRow {
        Layout.fillWidth: true
        // macOS offers "this evening" only before it is evening.
        visible: view.now.getHours() < 19
        text: i18n("Until this evening")
        enabled: !view.byApp
        onClicked: view.inhibitUntil(view.at(19, 0))
    }
    StatusMenuRow {
        Layout.fillWidth: true
        text: i18n("Until tomorrow morning")
        enabled: !view.byApp
        onClicked: view.inhibitUntil(view.at(8, 1))
    }
    StatusMenuDivider {}
    SettingsLink {
        Layout.fillWidth: true
        text: i18n("Focus Settings…"); module: "kcm_notifications"
        implicitHeight: 32
        icon.name: ""
        leftPadding: 6; rightPadding: 6
        background: Rectangle { radius: 8; color: Kirigami.Theme.textColor; opacity: parent.hovered || parent.activeFocus ? 0.10 : 0 }
        contentItem: ControlLabel { text: parent.text; verticalAlignment: Text.AlignVCenter }
    }
}
