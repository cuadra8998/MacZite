// SPDX-License-Identifier: GPL-3.0-or-later
// MangoOS lock screen clock, as on macOS: the date, and below it a large
// time in one of six styles at a chosen weight (System Settings >
// Wallpaper > Clock Appearance).
import QtQuick
import org.kde.kirigami as Kirigami

Column {
    id: clock
    property int clockStyle: 0
    property int clockWeight: 700
    property int timeSize: 150
    // The styles: font family, and whether the time is drawn as an outline.
    readonly property var styles: [
        { family: "Adwaita Sans", outline: false, spacing: -4 },
        { family: "Cantarell", outline: false, spacing: -2 },
        { family: "Noto Serif", outline: false, spacing: -2 },
        { family: "Inter", outline: false, spacing: -6 },
        { family: "Fira Code", outline: false, spacing: -4 },
        { family: "Adwaita Sans", outline: true, spacing: -4 },
    ]
    readonly property var style: styles[Math.max(0, Math.min(styles.length - 1, clockStyle))]
    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: clock.now = new Date() }
    spacing: -8

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.formatDate(clock.now, "ddd MMM d")
        // See-through white: picks up the wallpaper's colour, as macOS's
        // vibrant clock does.
        color: Qt.rgba(1, 1, 1, 0.72)
        font.family: "Adwaita Sans"
        font.pixelSize: Math.round(clock.timeSize * 0.2)
        font.weight: Font.DemiBold
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        // macOS: no leading zero ("6:47"), 24-hour if the locale uses it.
        text: Qt.formatTime(clock.now, Qt.locale().timeFormat(Locale.ShortFormat).indexOf("AP") >= 0
                                       || Qt.locale().timeFormat(Locale.ShortFormat).indexOf("ap") >= 0 ? "h:mm" : "H:mm")
        color: clock.style.outline ? "transparent" : Qt.rgba(1, 1, 1, 0.58)
        style: clock.style.outline ? Text.Outline : Text.Normal
        styleColor: Qt.rgba(1, 1, 1, 0.9)
        font.family: clock.style.family
        font.pixelSize: clock.timeSize
        font.weight: clock.clockWeight
        font.letterSpacing: clock.style.spacing
    }
}
