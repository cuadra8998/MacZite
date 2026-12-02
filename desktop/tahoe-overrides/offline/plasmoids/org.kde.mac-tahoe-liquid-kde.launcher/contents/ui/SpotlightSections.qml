// SPDX-License-Identifier: GPL-3.0-or-later
// MangoOS: macOS Spotlight's browsing view for the Apps, Files and Actions
// scopes - a bold section title with "Show More", one row of five items,
// and a hairline between sections. Actions use rows instead of icons.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Flickable {
    id: view
    // [{ title, model }] - models are Kicker models (display/decoration/trigger).
    property var sections: []
    property int columns: 5
    property bool rows: false
    property string emptyText
    readonly property bool empty: !sections.some(s => s.model && s.model.count > 0)
    readonly property color ink: main.textColor
    contentHeight: column.implicitHeight + 10
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    QQC2.ScrollBar.vertical: QQC2.ScrollBar {}

    function launch(model, index) {
        model.trigger(index, "", null);
        root.toggle();
    }

    QQC2.Label {
        visible: view.empty
        anchors.centerIn: parent
        text: view.emptyText
        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.3
        color: Qt.rgba(view.ink.r, view.ink.g, view.ink.b, 0.5)
    }

    Column {
        id: column
        width: view.width - 14
        Repeater {
            model: view.sections
            delegate: Column {
                id: section
                required property var modelData
                required property int index
                property bool expanded: false
                readonly property int total: modelData.model ? modelData.model.count : 0
                readonly property int limit: view.rows ? 5 : view.columns
                width: column.width
                visible: total > 0

                Rectangle {
                    visible: section.index > 0
                    x: 8
                    width: parent.width - 16
                    height: 1
                    color: Qt.rgba(view.ink.r, view.ink.g, view.ink.b, 0.12)
                }
                Item {
                    width: parent.width
                    height: 34
                    QQC2.Label {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: section.modelData.title
                        font.weight: Font.Bold
                        color: view.ink
                    }
                    QQC2.Label {
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        visible: section.total > section.limit
                        text: section.expanded ? i18n("Show Less") : i18n("Show More")
                        font.weight: Font.DemiBold
                        color: Qt.rgba(view.ink.r, view.ink.g, view.ink.b, moreHover.hovered ? 0.85 : 0.55)
                        HoverHandler { id: moreHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: section.expanded = !section.expanded }
                    }
                }
                Grid {
                    columns: view.rows ? 1 : view.columns
                    width: parent.width
                    Repeater {
                        model: section.modelData.model
                        delegate: Item {
                            id: entry
                            required property int index
                            required property var model
                            visible: section.expanded || index < section.limit
                            width: view.rows ? column.width : column.width / view.columns
                            height: view.rows ? 46 : 116
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                radius: 10
                                color: entryHover.hovered ? Qt.rgba(view.ink.r, view.ink.g, view.ink.b, 0.1) : "transparent"
                            }
                            Kirigami.Icon {
                                id: icon
                                source: entry.model.decoration
                                width: view.rows ? 30 : 64
                                height: width
                                x: view.rows ? 10 : (parent.width - width) / 2
                                y: view.rows ? (parent.height - height) / 2 : 12
                            }
                            Column {
                                visible: view.rows
                                anchors.left: icon.right
                                anchors.leftMargin: 12
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                QQC2.Label {
                                    width: parent.width
                                    text: entry.model.display || ""
                                    elide: Text.ElideRight
                                    color: view.ink
                                }
                                QQC2.Label {
                                    width: parent.width
                                    visible: text !== ""
                                    text: entry.model.description || ""
                                    elide: Text.ElideRight
                                    font: Kirigami.Theme.smallFont
                                    color: Qt.rgba(view.ink.r, view.ink.g, view.ink.b, 0.55)
                                }
                            }
                            QQC2.Label {
                                visible: !view.rows
                                x: 4
                                width: parent.width - 8
                                y: icon.y + icon.height + 7
                                text: entry.model.display || ""
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.Wrap
                                font: Kirigami.Theme.smallFont
                                color: view.ink
                            }
                            HoverHandler { id: entryHover }
                            TapHandler { onTapped: view.launch(section.modelData.model, entry.index) }
                        }
                    }
                }
                Item { width: 1; height: 6 }
            }
        }
    }
}
