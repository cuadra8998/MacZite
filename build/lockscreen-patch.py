#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""MangoOS lock screen: patch KDE's own lock screen (whatever version the
image ships) for the macOS layout - the date and a large clock at the top in
the chosen style, no wallpaper blur, the user low on the screen. Only the
look changes; KDE's password handling is untouched. Fails the build if KDE
changed the lines we patch, so it never goes out half-applied."""
import pathlib, shutil, sys

LOCK = pathlib.Path("/usr/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen")
OURS = pathlib.Path("/usr/share/mangoos/lockscreen")

def patch(path, edits):
    text = path.read_text()
    for label, old, new in edits:
        if new in text:
            continue
        if old not in text:
            sys.exit(f"MangoOS lock screen: '{label}' no longer matches {path.name}; update build/lockscreen-patch.py")
        text = text.replace(old, new, 1)
    path.write_text(text)

patch(LOCK / "LockScreenUi.qml", [
    ("clock", '''        Clock {
            id: clock
            property Item shadow: clockShadow
            visible: y > 0 && config.alwaysShowClock
            anchors.horizontalCenter: parent.horizontalCenter
            y: (mainBlock.userList.y + mainStack.y)/2 - height/2
            Layout.alignment: Qt.AlignBaseline
        }''', '''        // MangoOS: "Show message when locked" (Lock Screen settings),
        // above the user, as on macOS.
        Text {
            visible: config.showLockMessage === true && String(config.lockMessage || "") !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(lockScreenRoot.height * 0.74)
            width: Math.min(implicitWidth, lockScreenRoot.width * 0.6)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: String(config.lockMessage || "")
            color: Qt.rgba(1, 1, 1, 0.92)
            font.family: "Adwaita Sans"
            font.pixelSize: Math.round(lockScreenRoot.height * 0.018)
            font.weight: Font.DemiBold
        }

        // MangoOS: the date and a large clock near the top, as on macOS.
        MangoClock {
            id: clock
            property Item shadow: clockShadow
            visible: config.alwaysShowClock
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(lockScreenRoot.height * 0.07)
            clockStyle: config.clockStyle
            clockWeight: config.clockWeight
            timeSize: Math.round(lockScreenRoot.height * 0.16)
        }'''),
    ("no blur", '''        WallpaperFader {
            anchors.fill: parent
            state: lockScreenRoot.uiVisible ? "on" : "off"
            mainStack: mainStack
            footer: footer
            clock: clock
            alwaysShowClock: config.alwaysShowClock && !config.hideClockWhenIdle

            Component.onCompleted: source = wallpaper
        }''', '''        // MangoOS: no blur or fade. As on macOS, the wallpaper stays clear and
        // the clock, picture and name are always shown.'''),
    ("soft shadow", '''            radius: 7
            verticalOffset: 0.8
            samples: 15
            spread: 0.2
            color : Qt.rgba(0, 0, 0, 0.7)''', '''            radius: 14
            verticalOffset: 1
            samples: 29
            spread: 0
            color : "transparent"'''),
    ("user low", '''        StackView {
            id: mainStack
            anchors {
                left: parent.left
                right: parent.right
            }''', '''        StackView {
            id: mainStack
            anchors {
                left: parent.left
                right: parent.right
            }
            // MangoOS: the picture, name and password sit low on the screen,
            // as on macOS, leaving the clock alone at the top.
            transform: Translate { y: Math.round(lockScreenRoot.height * 0.37) }'''),
    ("status at the top", '''            id: footer
            anchors {
                bottom: parent.bottom''', '''            id: footer
            // MangoOS: input source and battery at the top right, as on macOS.
            anchors {
                top: parent.top'''),
    ("status on the right", '''            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.ToolButton {
                id: virtualKeyboardButton''', '''            spacing: Kirigami.Units.smallSpacing

            Item { Layout.fillWidth: true }

            PlasmaComponents3.ToolButton {
                id: virtualKeyboardButton'''),
    ("no middle gap", '''            Item {
                Layout.fillWidth: true
            }

            Battery {}''', '''            Battery {}'''),
])
patch(LOCK / "MainBlock.qml", [
    ("no cursor until typing", '''            cursorVisible: visible''', '''            cursorVisible: visible && text.length > 0
            // No cursor over "Enter Password"; a plain one once typing.
            cursorDelegate: Rectangle { width: 1; color: "white"; visible: passwordBox.text.length > 0 }'''),
    ("enter password", '''            placeholderText: i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:placeholder in text field", "Password")''',
     '''            // MangoOS: "Enter Password" under the name, as on macOS; the
            // field's pill and the arrow appear once you start typing.
            horizontalAlignment: TextInput.AlignHCenter
            // The "show password" eye only once there is something to show.
            rightActions: passwordBox.text.length > 0 ? [mangoReveal] : []
            Kirigami.Action {
                id: mangoReveal
                icon.name: passwordBox.showPassword ? "password-show-off" : "password-show-on"
                onTriggered: passwordBox.showPassword = !passwordBox.showPassword
            }
            // Drawn over the field (a placeholder hides while it has focus,
            // and on the lock screen it always has).
            PlasmaComponents3.Label {
                anchors.centerIn: parent
                visible: passwordBox.text.length === 0
                text: i18n("Enter Password")
                color: Qt.rgba(1, 1, 1, 0.85)
                font.weight: Font.DemiBold
                font.pointSize: Kirigami.Theme.smallFont.pointSize + 1
            }'''),
    ("pill appears when typing", '''        Binding {
            target: PasswordSync
            property: "password"
            value: passwordBox.text
        }''', '''        Binding {
            target: PasswordSync
            property: "password"
            value: passwordBox.text
        }
        Binding {
            target: passwordBox.background
            when: !!passwordBox.background
            property: "opacity"
            value: passwordBox.text.length > 0 ? 1 : 0
        }'''),
    ("arrow appears when typing", '''            id: loginButton
''', '''            id: loginButton
            opacity: passwordBox.text.length > 0 ? 1 : 0
'''),
])
text = (LOCK / "MainBlock.qml").read_text()
if "MangoOS: a small picture" not in text:
    end = text.rstrip().rfind("}")
    text = text[:end] + '''
    // MangoOS: a small picture and the name in semi-bold, as on macOS.
    // (Inside an Item: this screen only takes visual items as children.)
    Item {
    id: mangoStyleHolder
    visible: false
    Binding {
        target: sessionManager.userList
        property: "opacity"
        value: config.showUserNameAndPhoto === false ? 0 : 1
    }
    Binding {
        target: sessionManager.userList.currentItem
        when: !!sessionManager.userList.currentItem
        property: "faceSize"
        value: Kirigami.Units.gridUnit * 3.6
    }
    Binding {
        target: sessionManager.userList.currentItem
        when: !!sessionManager.userList.currentItem
        property: "nameFontSize"
        value: Kirigami.Theme.defaultFont.pointSize + 1
    }
    function mangoBoldName() {
        const item = sessionManager.userList.currentItem;
        if (!item) return;
        for (const child of item.children)
            if (child.text !== undefined && child.font !== undefined) {
                child.font.weight = Font.DemiBold;
                child.color = "white";
            }
    }
    Connections {
        target: sessionManager.userList
        function onCurrentItemChanged() { Qt.callLater(mangoStyleHolder.mangoBoldName); }
    }
    Component.onCompleted: {
        Qt.callLater(mangoBoldName);
        // The list is pinned above the middle and sized for a large
        // picture; with the small one, close the gap to the password.
        sessionManager.userList.anchors.bottomMargin = -Kirigami.Units.gridUnit * 4.4;
    }
    }
}
'''
    (LOCK / "MainBlock.qml").write_text(text)
patch(LOCK / "config.xml", [
    ("clock settings", '''    <entry name="showMediaControls" type="Bool">''', '''    <!-- MangoOS: the lock screen clock (System Settings > Wallpaper > Clock Appearance). -->
    <entry name="clockStyle" type="Int">
      <default>0</default>
    </entry>
    <entry name="clockWeight" type="Int">
      <default>700</default>
    </entry>
    <!-- MangoOS: System Settings > Lock Screen. -->
    <entry name="showUserNameAndPhoto" type="Bool">
      <default>true</default>
    </entry>
    <entry name="showLockMessage" type="Bool">
      <default>false</default>
    </entry>
    <entry name="lockMessage" type="String">
      <default></default>
    </entry>
    <entry name="showMediaControls" type="Bool">'''),
])
shutil.copy(OURS / "MangoClock.qml", LOCK / "MangoClock.qml")
qmldir = LOCK / "qmldir"
if "MangoClock" not in qmldir.read_text():
    with qmldir.open("a") as f:
        f.write("MangoClock 1.0 MangoClock.qml\n")
print("==> MangoOS lock screen applied")
