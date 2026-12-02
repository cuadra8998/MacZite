// SPDX-License-Identifier: GPL-3.0-or-later
// MangoOS: Spotlight magnifier for the menu bar. Opens Tahoe's floating
// search (the same as Alt+Space). Uses Tahoe's PanelButton so it matches
// the neighbouring menu bar icons.
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import "../../../org.kde.mac-tahoe-liquid-kde.controlcenter/contents/ui" as Controls

PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.title: i18n("Spotlight")
    toolTipMainText: i18n("Spotlight")
    toolTipSubText: i18n("Search apps, files and more")

    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: (source, _data) => disconnectSource(source)
    }
    function openSpotlight(): void {
        runner.connectSource("dbus-send --session --type=method_call --dest=org.kde.kglobalaccel "
            + "/component/plasmashell org.kde.kglobalaccel.Component.invokeShortcut "
            + "string:mac-launchpad-floating-search");
    }

    preferredRepresentation: fullRepresentation
    compactRepresentation: null
    fullRepresentation: Controls.PanelButton {
        wallpaperTint: Plasmoid.location === PlasmaCore.Types.TopEdge
        symbol: Qt.resolvedUrl("../icons/search.svg")
        label: i18n("Spotlight")
        onClicked: root.openSpotlight()
    }
    Plasmoid.onActivated: openSpotlight()
}
