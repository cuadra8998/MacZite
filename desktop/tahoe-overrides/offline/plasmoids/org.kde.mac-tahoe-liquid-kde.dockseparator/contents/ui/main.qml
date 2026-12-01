// SPDX-License-Identifier: GPL-2.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import "../../../org.kde.mac-tahoe-liquid-kde.controlcenter/contents/ui" as Controls
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.private.kicker as Kicker
import org.kde.mac.tahoe.launcher as NativeLauncher
import QtQuick.Window
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    Controls.SettingsEntry { id: settingsEntry; widgetId: Plasmoid.id }
    Plasmoid.hasConfigurationInterface: !settingsEntry.available
    Plasmoid.contextualActions: [settingsEntry]
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property int gap: Math.round((vertical ? width : height) * 0.3)
    readonly property var manager: NativeLauncher.DockMetrics.cells.find(cell =>
        cell.taskManager && cell.panelWindow === root.Window.window)?.applet
    readonly property var excluded: manager?.visibleAppIds || []
    // MacZite: recent apps are optional (Settings > Dock > Behavior).
    readonly property var managerConfig: manager ? manager.Plasmoid.configuration : null
    readonly property bool showRecentApps: managerConfig ? managerConfig.showRecentApps === true : false
    onShowRecentAppsChanged: Qt.callLater(updateRecentApps)
    // Plasma insets this separator. Size its icons from the adjacent task manager.
    readonly property real iconThickness: vertical ? (manager?.width || width) : (manager?.height || height)
    readonly property int cellSize: NativeLauncher.DockMetrics.preferredCellSize(iconThickness)
    readonly property int length: gap + (recentApps.length ? gap + recentApps.length * cellSize : 0)
    NativeLauncher.IconThemeWatcher { id: iconThemeWatcher }
    property var recentApps: []
    Layout.minimumWidth: vertical ? 0 : length
    Layout.maximumWidth: vertical ? Infinity : length
    Layout.minimumHeight: vertical ? length : 0
    Layout.maximumHeight: vertical ? length : Infinity
    Kicker.RecentUsageModel {
        id: history
        shownItems: Kicker.RecentUsageModel.OnlyApps
        ordering: Kicker.RecentUsageModel.Recent
    }
    function updateRecentApps() {
        const result = [];
        const role = history.KItemModels.KRoleNames.role("favoriteId");
        for (let row = 0; row < history.count && result.length < (root.showRecentApps ? 3 : 0); ++row) {
            const index = history.index(row, 0);
            const id = String(history.data(index, role) || "").split(/[/:]/).pop();
            if (!id || excluded.includes(id)) continue;
            result.push({row, name: history.data(index, Qt.DisplayRole)});
        }
        recentApps = result;
    }
    onExcludedChanged: Qt.callLater(updateRecentApps)
    Connections {
        target: history
        function onModelReset() { Qt.callLater(root.updateRecentApps); }
        function onRowsInserted() { Qt.callLater(root.updateRecentApps); }
        function onRowsRemoved() { Qt.callLater(root.updateRecentApps); }
        function onRowsMoved() { Qt.callLater(root.updateRecentApps); }
        function onDataChanged() { Qt.callLater(root.updateRecentApps); }
    }
    Component.onCompleted: Qt.callLater(updateRecentApps)
    // MacZite: drag the divider up or down to resize the Dock, like macOS.
    property int resizeStart: 0
    property int resizePending: 0
    property int resizeApplied: 0
    property bool resizeBusy: false
    readonly property string panelScript: 'const p = panelById(' + Plasmoid.containment.id + ');'
    function shellScript(js) {
        return "qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '" + js + "'";
    }
    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source.indexOf("print(") >= 0) {
                const value = parseInt(String(data.stdout).trim());
                if (value > 0) root.resizeStart = root.resizeApplied = value;
                return;
            }
            // One resize in flight at a time, so heights never apply out of
            // order; then catch up with wherever the pointer is now.
            root.resizeBusy = false;
            root.flushResize();
        }
    }
    function beginResize() {
        resizeStart = 0;
        shell.connectSource(shellScript(panelScript + 'print(p ? p.height : 0);'));
    }
    function resizeTo(height) {
        resizePending = height;
        flushResize();
    }
    function flushResize() {
        if (resizeBusy || resizePending <= 0 || resizePending === resizeApplied) return;
        resizeBusy = true;
        resizeApplied = resizePending;
        shell.connectSource(shellScript(panelScript + 'if (p) p.height = ' + resizeApplied + '; // ' + Date.now()));
    }
    component Divider: Item {
        id: divider
        HoverHandler {
            enabled: !root.vertical
            cursorShape: Qt.SizeVerCursor
        }
        DragHandler {
            id: resizeDrag
            enabled: !root.vertical
            target: null
            xAxis.enabled: false
            cursorShape: Qt.SizeVerCursor
            // Screen coordinates: resizing the panel moves this divider, so
            // item-relative travel would feed back into the size.
            property real startY: 0
            onActiveChanged: if (active) {
                startY = divider.mapToGlobal(centroid.pressPosition).y;
                root.beginResize();
            }
            onCentroidChanged: {
                if (!active || root.resizeStart <= 0) return;
                const y = divider.mapToGlobal(centroid.position).y;
                root.resizeTo(Math.max(44, Math.min(120, Math.round(root.resizeStart + startY - y))));
            }
        }
        // MacZite: the hairline moves with the Dock's magnification wave.
        property real magnifyScale: 1
        property real magnifyShift: 0
        readonly property bool magnifyFixed: true
        readonly property bool magnifyEnabled: !root.vertical
        transform: Translate { x: divider.magnifyEnabled ? divider.magnifyShift : 0 }
        Component.onCompleted: NativeLauncher.DockMetrics.addIcon(divider)
        Component.onDestruction: NativeLauncher.DockMetrics.removeIcon(divider)
        width: root.vertical ? root.width : root.gap
        height: root.vertical ? root.gap : root.height
        Rectangle {
            anchors.centerIn: parent
            width: root.vertical ? Math.round(parent.width * 0.62) : 1
            height: root.vertical ? 1 : Math.round(parent.height * 0.62)
            // A midtone hairline stays visible over both the light glass
            // and the dark parts of the edition wallpapers.
            color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.textColor, Kirigami.Theme.backgroundColor, 0.35)
            opacity: 0.65
        }
    }
    preferredRepresentation: fullRepresentation
    fullRepresentation: Grid {
        columns: root.vertical ? 1 : root.recentApps.length + 2
        Divider { visible: root.recentApps.length > 0 }
        Repeater {
            model: root.recentApps
            delegate: PlasmaCore.ToolTipArea {
                id: recent
                required property var modelData
                mainText: modelData.name
                width: root.vertical ? root.width : root.cellSize
                height: root.vertical ? root.cellSize : root.height
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: mainText
                function activate() { history.trigger(modelData.row, "", null); }
                Accessible.onPressAction: activate()
                Keys.onReturnPressed: activate()
                Keys.onSpacePressed: activate()
                NativeLauncher.DockIcon {
                    id: recentIcon
                    anchors.centerIn: parent
                    width: root.vertical ? root.iconThickness : recent.width
                    height: root.vertical ? recent.height : root.iconThickness
                    location: Plasmoid.location
                    function currentSource() {
                        const decoration = history.data(history.index(recent.modelData.row, 0), Qt.DecorationRole);
                        return root.manager?.backend?.iconSource(decoration) ?? decoration;
                    }
                    source: currentSource()
                    Connections {
                        target: iconThemeWatcher
                        function onChanged() {
                            recentIcon.source = "";
                            Qt.callLater(recentIcon.restoreSource);
                        }
                    }
                    function restoreSource() {
                        source = Qt.binding(() => currentSource());
                    }
                    hovered: hover.hovered
                    HoverHandler { id: hover }
                    TapHandler { onTapped: recent.activate() }
                }
            }
        }
        Divider {}
    }
}
