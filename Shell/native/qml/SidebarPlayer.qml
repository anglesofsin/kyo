// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: player
    objectName: "sidebarMediaPlayer"
    required property var shell
    readonly property var media: backend.nowPlaying
    HoverHandler { id: playerHover }
    implicitHeight: playerHover.hovered && !!media.artist ? 80 : 64
    Behavior on implicitHeight { NumberAnimation { duration: player.shell.look.reduced_motion ? 0 : 120; easing.type: Easing.OutCubic } }
    radius: 12
    color: shell.dark ? "#263f444c" : "#65ffffff"
    border.width: 1
    border.color: shell.dark ? "#1cffffff" : "#55ffffff"
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 2
        Text {
            Layout.fillWidth: true
            text: player.media.title || qsTr("Now playing")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: player.shell.sidebarInk
            font.family: kyoFontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
        }
        Text { font.family: kyoFontFamily;
            Layout.fillWidth: true
            visible: playerHover.hovered && !!player.media.artist
            text: player.media.artist || ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: player.shell.sidebarMuted
            font.pixelSize: 10
        }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 12
            KyoButton {
                symbol: "previous"; text: qsTr("Previous track"); size: 24
                dark: player.shell.dark; reducedMotion: player.shell.look.reduced_motion
                enabled: !!player.media.canPrevious
                onClicked: backend.mediaAction("previous")
            }
            KyoButton {
                symbol: player.media.playing ? "pause" : "play"
                text: player.media.playing ? qsTr("Pause") : qsTr("Play"); size: 28
                dark: player.shell.dark; reducedMotion: player.shell.look.reduced_motion
                enabled: player.media.playing ? !!player.media.canPause : !!player.media.canPlay
                onClicked: backend.mediaAction(player.media.playing ? "pause" : "play")
            }
            KyoButton {
                symbol: "next"; text: qsTr("Next track"); size: 24
                dark: player.shell.dark; reducedMotion: player.shell.look.reduced_motion
                enabled: !!player.media.canNext
                onClicked: backend.mediaAction("next")
            }
        }
    }
}
