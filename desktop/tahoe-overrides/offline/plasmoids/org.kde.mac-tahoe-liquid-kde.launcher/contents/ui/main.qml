import org.kde.mac.tahoe.launcher as NativeLauncher
import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0

import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support

import org.kde.ksvg as KSvg

import org.kde.plasma.private.kicker 0.1 as Kicker

import org.kde.kirigami 2.20 as Kirigami

PlasmoidItem {
    id: kicker

    // Prefer a full-thickness cell, but share compression with task cells
    // when the panel runs out of space.
    NativeLauncher.DockCell {
        id: dockCell
        applet: kicker
        active: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
            || Plasmoid.formFactor === PlasmaCore.Types.Vertical
        vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    }
    readonly property var dockConfigureAction: configureApps.visible ? configureApps : Plasmoid.internalAction("configure")
    Plasmoid.hasConfigurationInterface: !settingsRoute.available

    P5Support.DataSource {
        id: settingsRoute
        engine: "executable"
        property bool available: false
        readonly property string program: "sh -c 'exec \"$HOME/.local/bin/mac-tahoe-settings\" \"$@\"' settings "
        readonly property string check: program + "--available"
        connectedSources: [check]
        onNewData: (source, data) => {
            if (source === check)
                available = Number(data["exit code"]) === 0;
            disconnectSource(source);
        }
    }
    readonly property var dockButtonIcon: Plasmoid.icon
    property MenuRepresentation appsWindow
    // MangoOS: Spotlight (Alt+Space / menu bar) is its own frameless window.
    property MenuRepresentation spotlightWindow
    function ensureAppsWindow() {
        if (!appsWindow) appsWindow = menuRepresentation.createObject(kicker);
    }
    function toggleDockApps(anchor) {
        const app = Plasmoid.configuration.launcherApplication;
        if (app && NativeLauncher.LauncherApplications.open(app)) return;
        toggleAppsWindow(anchor, false);
    }
    function toggleFloatingSearch() {
        if (!spotlightWindow) spotlightWindow = menuRepresentation.createObject(kicker, { floatingSearch: true });
        if (!spotlightWindow) return;
        if (appsWindow && appsWindow.visible) appsWindow.visible = false;
        spotlightWindow.dockAnchor = fullRepresentationItem || kicker;
        spotlightWindow.visible = !spotlightWindow.visible;
    }
    function toggleAppsWindow(anchor, floatingSearch) {
        if (spotlightWindow && spotlightWindow.visible) spotlightWindow.visible = false;
        ensureAppsWindow();
        if (appsWindow) {
            appsWindow.dockAnchor = anchor || fullRepresentationItem || kicker;
            if (appsWindow.visible && appsWindow.floatingSearch === floatingSearch) {
                appsWindow.visible = false;
                return;
            }
            appsWindow.floatingSearch = floatingSearch;
            appsWindow.visible = true;
        }
    }
    readonly property bool usesAppsPin: NativeLauncher.DockMetrics.cells.some(cell =>
        cell.taskManager && cell.panelWindow && cell.panelWindow === dockCell.panelWindow
        && cell.applet.hasAppsPin)
    // MangoOS: with the MangoOS Dock, this applet lives invisibly in the menu
    // bar and only provides Launchpad and Spotlight.
    readonly property bool inMenuBar: Plasmoid.location === PlasmaCore.Types.TopEdge
    readonly property bool hideButton: usesAppsPin || inMenuBar
    Plasmoid.status: hideButton ? PlasmaCore.Types.HiddenStatus
        : appsWindow?.visible ? PlasmaCore.Types.RequiresAttentionStatus : PlasmaCore.Types.PassiveStatus
    Plasmoid.onActivated: toggleDockApps()
    Plasmoid.constraintHints: Plasmoid.CanFillArea
    Layout.fillWidth: dockCell.active
    Layout.fillHeight: dockCell.active
    Layout.minimumWidth: hideButton ? 0 : Plasmoid.formFactor === PlasmaCore.Types.Horizontal ? Math.floor(dockCell.size) : 0
    Layout.preferredWidth: hideButton ? 0 : Plasmoid.formFactor === PlasmaCore.Types.Horizontal ? dockCell.size : -1
    Layout.maximumWidth: hideButton ? 0 : Plasmoid.formFactor === PlasmaCore.Types.Horizontal ? dockCell.preferredSize : Infinity
    Layout.minimumHeight: hideButton ? 0 : Plasmoid.formFactor === PlasmaCore.Types.Vertical ? Math.floor(dockCell.size) : 0
    Layout.preferredHeight: hideButton ? 0 : Plasmoid.formFactor === PlasmaCore.Types.Vertical ? dockCell.size : -1
    Layout.maximumHeight: hideButton ? 0 : Plasmoid.formFactor === PlasmaCore.Types.Vertical ? dockCell.preferredSize : Infinity

    anchors.fill: parent

    signal reset

    property bool isDash: false


    preferredRepresentation: fullRepresentation

    compactRepresentation: null
    fullRepresentation: compactRepresentation

    property Item dragSource: null

    property QtObject globalFavorites: rootModel.favoritesModel
    property QtObject systemFavorites: rootModel.systemFavoritesModel

    Plasmoid.icon: Plasmoid.configuration.useCustomButtonImage ? Plasmoid.configuration.customButtonImage : Plasmoid.configuration.icon

    function action_menuedit() {
        processRunner.runMenuEditor();
    }

    Component {
        id: compactRepresentation
        CompactRepresentation { visible: !kicker.hideButton }
    }

    Component {
        id: menuRepresentation
        MenuRepresentation { }
    }

    Kicker.RootModel {
        id: rootModel

        autoPopulate: false

        appNameFormat: 0// Plasmoid.configuration.appNameFormat
        flat: true
        sorted: true
        showSeparators: false
        appletInterface: kicker

        showAllApps: true
        showAllAppsCategorized: false
        showTopLevelItems: true//!kicker.isDash
        showRecentApps: true
        showRecentDocs: false
        showPowerSession: false
       // showRecentContacts: true//Plasmoid.configuration.showRecentContacts
       // recentOrdering: 1 // Plasmoid.configuration.recentOrdering

        onRecentOrderingChanged: {
            Plasmoid.configuration.recentOrdering = recentOrdering;
        }

        Component.onCompleted: {
            favoritesModel.initForClient("org.kde.plasma.kicker.favorites.instance-" + Plasmoid.id)

           // kicker.logListModel("rootmodel", rootModel);
            if (!Plasmoid.configuration.favoritesPortedToKAstats) {
                if (favoritesModel.count < 1) {
                    favoritesModel.portOldFavorites(Plasmoid.configuration.favoriteApps);
                }
                Plasmoid.configuration.favoritesPortedToKAstats = true;
            }
        }
    }

    Connections {
        target: globalFavorites

        function onFavoritesChanged() {
            Plasmoid.configuration.favoriteApps = target.favorites;
        }
    }

    Connections {
        target: systemFavorites

        function onFavoritesChanged() {
            Plasmoid.configuration.favoriteSystemActions = target.favorites;
        }
    }

    Connections {
        target: Plasmoid.configuration

        function onFavoriteAppsChanged() {
            globalFavorites.favorites = Plasmoid.configuration.favoriteApps;
        }

        function onFavoriteSystemActionsChanged() {
            systemFavorites.favorites = Plasmoid.configuration.favoriteSystemActions;
        }
    }

    Kicker.RunnerModel {
        id: runnerModel

        favoritesModel: globalFavorites
        appletInterface: kicker
        mergeResults: true
    }

    Kicker.DragHelper {
        id: dragHelper

        dragIconSize: Kirigami.Units.iconSizes.medium
    }

    Kicker.ProcessRunner {
        id: processRunner;
    }

    KSvg.FrameSvgItem {
        id: highlightItemSvg

        visible: false

        imagePath: "widgets/viewitem"
        prefix: "hover"
    }

    KSvg.FrameSvgItem {
        id: panelSvg
        visible: false
        imagePath: "widgets/panel-background"
    }

    KSvg.FrameSvgItem {
        id: dialogSvg
        visible: false
        imagePath: "dialogs/background"
    }

    PlasmaComponents.Label {
        id: toolTipDelegate

        width: contentWidth
        height: contentHeight

        property Item toolTip

        text: (toolTip != null) ? toolTip.text : ""
    }

    function resetDragSource() {
        dragSource = null;
    }

     Plasmoid.contextualActions: [
        PlasmaCore.Action {
            id: configureApps
            text: i18n("Configure Apps…")
            icon.name: "configure"
            visible: settingsRoute.available
            onTriggered: settingsRoute.connectSource(settingsRoute.program + "--section=dock_bar --widget=" + Plasmoid.id)
        },
        PlasmaCore.Action {
            text: i18n("Edit Applications…")
            icon.name: "kmenuedit"
            visible: Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable
            onTriggered: processRunner.runMenuEditor()
        }
    ]

    Component.onCompleted: {
        //plasmoid.setAction("menuedit", i18n("Edit Applications..."));
        NativeLauncher.LauncherApplications.registerSearchShortcut(kicker, i18n("Launchpad Search"));
        rootModel.refreshed.connect(reset);

        dragHelper.dropped.connect(resetDragSource);
    }
}
