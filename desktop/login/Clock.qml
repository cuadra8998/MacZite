// SPDX-License-Identifier: GPL-3.0-or-later
// MangoOS login screen clock: replaces Breeze's Clock for the login screen
// only (see build/login-greeter.py), so it matches the lock screen - the
// date and a large time near the top, as on macOS. The login screen places
// its clock just above the user; this one moves itself to the top.
import QtQuick
import QtQuick.Window

Item {
    id: root
    implicitWidth: clock.implicitWidth
    implicitHeight: clock.implicitHeight
    // As Breeze's clock has it.
    readonly property bool softwareRendering: GraphicsInfo.api === GraphicsInfo.Software

    MangoClock {
        id: clock
        timeSize: Math.round((root.Window.height || 1080) * 0.16)
    }
    // To 7% from the top of the screen, as on the lock screen.
    transform: Translate { y: Math.round((root.Window.height || 1080) * 0.07) - root.y }

    Component.onCompleted: {
        // The login screen draws a shadow copy where it placed the clock;
        // this clock has moved, and macOS's has no shadow.
        if (root["shadow"]) root["shadow"].visible = false;
    }
}
