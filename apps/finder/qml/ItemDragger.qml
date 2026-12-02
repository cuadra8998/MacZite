// SPDX-License-Identifier: GPL-3.0-or-later
// Click, double-click and drag for one item. Dragging carries the whole
// selection (or just this item) as file URLs, to Finder or any other app.
import QtQuick

MouseArea {
    id: dragger
    property int row: -1
    property var selection
    property var folderModel
    property Item dragIcon
    readonly property bool dragging: proxy.Drag.active
    signal itemClicked(int modifiers, int button, point at)
    signal itemDoubleClicked()
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    property point pressAt
    // Where the press was, in window coordinates (the desktop moves icons by it).
    property point pressScene
    property bool moved: false

    onPressed: mouse => {
        pressAt = Qt.point(mouse.x, mouse.y);
        pressScene = mapToItem(null, mouse.x, mouse.y);
        moved = false;
        // Grab the icon now so the drag can show it.
        if (mouse.button === Qt.LeftButton && dragIcon)
            dragIcon.grabToImage(result => proxy.Drag.imageSource = result.url, Qt.size(64, 64));
    }
    onPositionChanged: mouse => {
        if (!(pressedButtons & Qt.LeftButton) || moved) return;
        if (Math.hypot(mouse.x - pressAt.x, mouse.y - pressAt.y) < 6) return;
        moved = true;
        if (!selection.has(row)) selection.only(row);
        const urls = selection.rows.map(r => String(folderModel.get(r).url));
        proxy.Drag.mimeData = { "text/uri-list": urls.join("\r\n") };
        proxy.Drag.hotSpot = Qt.point(32, 32);
        proxy.Drag.active = true;   // Drag.Automatic: runs until dropped
    }
    onReleased: mouse => {
        if (moved) return;
        dragger.itemClicked(mouse.modifiers, mouse.button, Qt.point(mouse.x, mouse.y));
    }
    onDoubleClicked: mouse => { if (mouse.button === Qt.LeftButton) dragger.itemDoubleClicked(); }

    Item {
        id: proxy
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.MoveAction | Qt.CopyAction | Qt.LinkAction
        Drag.proposedAction: Qt.MoveAction
        Drag.onDragFinished: Drag.active = false
    }
}
