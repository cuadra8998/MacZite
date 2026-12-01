// SPDX-License-Identifier: GPL-3.0-or-later
// MacZite System Settings - macOS-style window: sidebar on the left,
// the selected page on the right. Pages are either MacZite's own (QML in
// this app), KDE settings pages embedded in place, or classic KDE pages
// opened in their own window.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ApplicationWindow {
    id: window
    title: currentSection ? currentSection.title : i18n("System Settings")
    width: 920
    height: 640
    minimumWidth: 720
    minimumHeight: 460
    visible: true
    // macOS-like header: back/forward and the page title above the content.
    pageStack.globalToolBar.style: Kirigami.ApplicationHeaderStyle.ToolBar
    pageStack.globalToolBar.showNavigationButtons: Kirigami.ApplicationHeaderStyle.ShowBackButton | Kirigami.ApplicationHeaderStyle.ShowForwardButton
    pageStack.columnView.columnResizeMode: Kirigami.ColumnView.SingleColumn
    pageStack.defaultColumnWidth: width

    // kind: "page" = MacZite QML page, "kcm" = embedded KDE page,
    //       "external" = classic KDE page in its own window,
    //       "tahoe" = Tahoe Liquid KDE settings section (until MacZite's own page exists)
    readonly property var sections: [
        { header: true, title: "" },
        { id: "wifi", title: i18n("Wi-Fi"), icon: "network-wireless-symbolic", color: "#1e88f6", kind: "kcm", target: "kcm_mobile_wifi", fallback: "kcm_networkmanagement" },
        { id: "bluetooth", title: i18n("Bluetooth"), icon: "network-bluetooth-symbolic", color: "#1e88f6", kind: "kcm", target: "kcm_bluetooth" },
        { id: "network", title: i18n("Network"), icon: "network-wired-symbolic", color: "#1e88f6", kind: "external", target: "kcm_networkmanagement" },
        { id: "battery", title: i18n("Battery"), icon: "battery-full-symbolic", color: "#34c759", kind: "kcm", target: "kcm_powerdevilprofilesconfig" },
        { header: true, title: "" },
        { id: "general", title: i18n("General"), icon: "configure-symbolic", color: "#8e8e93", kind: "page", target: "GeneralPage.qml" },
        { id: "accessibility", title: i18n("Accessibility"), icon: "preferences-desktop-accessibility-symbolic", color: "#1e88f6", kind: "kcm", target: "kcm_access" },
        { id: "appearance", title: i18n("Appearance"), icon: "preferences-desktop-theme-global-symbolic", color: "#1c1c1e", kind: "page", target: "AppearancePage.qml" },
        { id: "dock", title: i18n("Desktop & Dock"), icon: "preferences-desktop-symbolic", color: "#1c1c1e", kind: "page", target: "DockPage.qml" },
        { id: "displays", title: i18n("Displays"), icon: "video-display-symbolic", color: "#1e88f6", kind: "kcm", target: "kcm_kscreen" },
        { id: "menubar", title: i18n("Menu Bar"), icon: "view-split-top-bottom-symbolic", color: "#1c1c1e", kind: "page", target: "MenuBarPage.qml" },
        { id: "wallpaper", title: i18n("Wallpaper"), icon: "preferences-desktop-wallpaper-symbolic", color: "#32ade6", kind: "kcm", target: "kcm_wallpaper" },
        { header: true, title: "" },
        { id: "notifications", title: i18n("Notifications"), icon: "notifications-symbolic", color: "#ff3b30", kind: "kcm", target: "kcm_notifications" },
        { id: "sound", title: i18n("Sound"), icon: "audio-volume-high-symbolic", color: "#ff2d55", kind: "kcm", target: "kcm_pulseaudio" },
        { header: true, title: "" },
        { id: "lockscreen", title: i18n("Lock Screen"), icon: "system-lock-screen-symbolic", color: "#1c1c1e", kind: "kcm", target: "kcm_screenlocker" },
        { id: "privacy", title: i18n("Privacy & Security"), icon: "security-high-symbolic", color: "#1e88f6", kind: "kcm", target: "kcm_app-permissions" },
        { id: "users", title: i18n("Users & Groups"), icon: "system-users-symbolic", color: "#1e88f6", kind: "kcm", target: "kcm_users" },
        { header: true, title: "" },
        { id: "keyboard", title: i18n("Keyboard"), icon: "input-keyboard-symbolic", color: "#8e8e93", kind: "kcm", target: "kcm_keyboard" },
        { id: "shortcuts", title: i18n("Keyboard Shortcuts"), icon: "preferences-desktop-keyboard-shortcut-symbolic", color: "#8e8e93", kind: "kcm", target: "kcm_keys" },
        { id: "mouse", title: i18n("Mouse"), icon: "input-mouse-symbolic", color: "#8e8e93", kind: "kcm", target: "kcm_mouse" },
        { id: "trackpad", title: i18n("Trackpad"), icon: "input-touchpad-symbolic", color: "#8e8e93", kind: "kcm", target: "kcm_touchpad" },
        { id: "printers", title: i18n("Printers & Scanners"), icon: "printer-symbolic", color: "#8e8e93", kind: "kcm", target: "kcm_printer_manager" },
        { id: "gamecontrollers", title: i18n("Game Controllers"), icon: "input-gamepad-symbolic", color: "#8e8e93", kind: "kcm", target: "kcm_gamecontroller" },
    ]

    property var currentSection: null
    property string searchText: ""
    property QtObject currentModule: null

    function select(section) {
        if (!section || section.header)
            return;
        if (section.kind === "external") {
            moduleHost.openExternal(section.target);
            return;
        }
        if (section.kind === "tahoe") {
            moduleHost.launch("sh", ["-c", "PATH=\"$HOME/.local/bin:$PATH\" exec mac-tahoe-settings --section=" + section.target]);
            return;
        }
        currentSection = section;
        currentModule = null;
        pageStack.clear();
        if (section.kind === "page") {
            pageStack.push(Qt.resolvedUrl(section.target), { host: moduleHost });
            return;
        }
        let module = moduleHost.load(section.target);
        if (!module && section.fallback) {
            if (moduleHost.isWidgetModule(section.fallback)) {
                moduleHost.openExternal(section.fallback);
                return;
            }
            module = moduleHost.load(section.fallback);
        }
        if (!module) {
            pageStack.push(Qt.resolvedUrl("MissingPage.qml"),
                           { title: section.title, message: moduleHost.lastError() });
            return;
        }
        currentModule = module;
        pageStack.push(module.mainUi);
        for (let i = 0; i < module.depth - 1; ++i)
            pageStack.push(module.subPage(i));
    }

    Connections {
        target: window.currentModule
        function onPagePushed(page) { pageStack.push(page); }
        function onPageRemoved() { pageStack.pop(); }
    }

    Component.onCompleted: {
        const wanted = startPage || "general";
        select(sections.find(s => s.id === wanted) || sections.find(s => s.id === "general"));
    }

    globalDrawer: Kirigami.OverlayDrawer {
        id: sidebar
        modal: false
        drawerOpen: true
        handleVisible: false
        edge: Qt.LeftEdge
        width: 232
        leftPadding: 10
        rightPadding: 10
        topPadding: 12
        bottomPadding: 10
        background: Rectangle {
            color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor,
                                                           Kirigami.Theme.textColor, 0.04)
            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor,
                                                               Kirigami.Theme.textColor, 0.12)
            }
        }
        contentItem: ColumnLayout {
            spacing: 10
            Kirigami.SearchField {
                Layout.fillWidth: true
                placeholderText: i18n("Search")
                onTextChanged: window.searchText = text.toLowerCase()
            }
            QQC2.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                ListView {
                    id: list
                    clip: true
                    model: window.sections.filter(s => window.searchText === ""
                        ? true : !s.header && s.title.toLowerCase().includes(window.searchText))
                    delegate: Item {
                        id: row
                        required property var modelData
                        width: ListView.view.width
                        height: modelData.header ? (window.searchText === "" ? 12 : 0) : 30
                        visible: height > 0
                        readonly property bool selected: window.currentSection && window.currentSection.id === modelData.id
                        Rectangle {
                            anchors.fill: parent
                            visible: !row.modelData.header
                            radius: 7
                            color: row.selected ? "#0a64d6" : (hover.hovered ? Qt.rgba(0.5, 0.5, 0.5, 0.12) : "transparent")
                        }
                        RowLayout {
                            visible: !row.modelData.header
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            spacing: 9
                            Rectangle {
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20
                                radius: 5
                                color: row.modelData.color || "#8e8e93"
                                Kirigami.Icon {
                                    anchors.centerIn: parent
                                    width: 13
                                    height: 13
                                    source: row.modelData.icon || ""
                                    isMask: true
                                    color: "white"
                                }
                            }
                            QQC2.Label {
                                Layout.fillWidth: true
                                text: row.modelData.title || ""
                                elide: Text.ElideRight
                                color: row.selected ? "white" : Kirigami.Theme.textColor
                            }
                        }
                        HoverHandler { id: hover }
                        TapHandler { onTapped: window.select(row.modelData) }
                    }
                }
            }
        }
    }
}
