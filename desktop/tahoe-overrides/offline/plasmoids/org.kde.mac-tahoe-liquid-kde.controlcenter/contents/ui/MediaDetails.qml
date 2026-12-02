// SPDX-License-Identifier: GPL-3.0-or-later
// macOS Tahoe Now Playing module: artwork, title, artist and app, a position
// bar you can drag (when the player can seek) and the playback buttons.
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls as QQC
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Media
import "ControlStyle.js" as Style
Page {
    id: page
    title: i18n("Now Playing")
    spacing: 8
    Layout.preferredWidth: 280
    Media.Mpris2Model { id: players }
    readonly property var player: players.currentPlayer
    readonly property bool hasTrack: !!player && !!player.track
    readonly property bool playing: !!player && player.playbackStatus === Media.PlaybackStatus.Playing
    // Positions are in microseconds; ask the player while it plays.
    Timer { interval: 1000; repeat: true; running: page.playing; onTriggered: page.player.updatePosition() }
    function clock(us) {
        const total = Math.max(0, Math.round(us / 1000000));
        const m = Math.floor(total / 60), s = total % 60;
        return m + ":" + (s < 10 ? "0" : "") + s;
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 6; Layout.rightMargin: 6
        spacing: 12
        Item {
            Layout.preferredWidth: 64; Layout.preferredHeight: 64
            Rectangle { anchors.fill: parent; radius: 12; color: Qt.rgba(1, 1, 1, 0.14) }
            Kirigami.Icon { anchors.centerIn: parent; width: 30; height: 30; source: Style.symbol("audio-x-generic"); isMask: true; color: Kirigami.Theme.textColor; visible: cover.status !== Image.Ready }
            Image {
                id: cover
                anchors.fill: parent
                source: page.hasTrack ? page.player.artUrl : ""
                fillMode: Image.PreserveAspectCrop
                layer.enabled: status === Image.Ready
                layer.effect: MultiEffect { maskEnabled: true; maskSource: coverMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
            }
            Rectangle { id: coverMask; anchors.fill: parent; radius: 12; visible: false; layer.enabled: true; layer.smooth: true }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            ControlLabel { Layout.fillWidth: true; text: page.hasTrack ? page.player.track : i18n("Nothing playing"); font.weight: Font.DemiBold; elide: Text.ElideRight }
            ControlLabel { Layout.fillWidth: true; visible: text.length > 0; text: page.hasTrack ? page.player.artist : ""; opacity: 0.7; elide: Text.ElideRight }
            RowLayout {
                visible: !!page.player
                spacing: 4
                Kirigami.Icon { implicitWidth: 14; implicitHeight: 14; source: page.player ? page.player.iconName : "" }
                ControlLabel { text: page.player ? page.player.identity : ""; font.pixelSize: 11; opacity: 0.6 }
            }
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 6; Layout.rightMargin: 6
        visible: page.hasTrack && page.player.length > 0
        spacing: 0
        GlassSlider {
            Layout.fillWidth: true
            from: 0; to: page.player ? page.player.length : 1
            value: page.player ? page.player.position : 0
            enabled: !!page.player && page.player.canSeek
            onMoved: page.player.Seek(Math.round(value - page.player.position))
        }
        RowLayout {
            Layout.fillWidth: true
            ControlLabel { text: page.clock(page.player ? page.player.position : 0); font.pixelSize: 10; opacity: 0.6 }
            Item { Layout.fillWidth: true }
            ControlLabel { text: "-" + page.clock(page.player ? page.player.length - page.player.position : 0); font.pixelSize: 10; opacity: 0.6 }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 4
        spacing: 0
        Item { Layout.fillWidth: true }
        ControlIconButton { padding: 4; icon.width: 24; icon.height: 24; icon.source: Style.symbol("media-skip-backward"); text: i18n("Previous track"); Accessible.name: text; display: QQC.AbstractButton.IconOnly; enabled: !!page.player && page.player.canGoPrevious; onClicked: page.player.Previous() }
        Item { Layout.preferredWidth: 22 }
        ControlIconButton { padding: 4; icon.width: 30; icon.height: 30; icon.source: Style.symbol(page.playing ? "media-playback-pause" : "media-playback-start"); text: i18n("Play or pause"); Accessible.name: text; display: QQC.AbstractButton.IconOnly; enabled: !!page.player && (page.player.canPlay || page.player.canPause); onClicked: page.player.PlayPause() }
        Item { Layout.preferredWidth: 22 }
        ControlIconButton { padding: 4; icon.width: 24; icon.height: 24; icon.source: Style.symbol("media-skip-forward"); text: i18n("Next track"); Accessible.name: text; display: QQC.AbstractButton.IconOnly; enabled: !!page.player && page.player.canGoNext; onClicked: page.player.Next() }
        Item { Layout.fillWidth: true }
    }
}
