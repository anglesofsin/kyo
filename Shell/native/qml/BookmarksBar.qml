// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

Rectangle {
    id: bar
    required property var shell
    objectName: "bookmarksBar"
    color: shell.dark ? "#202224" : "#f9faf9"
    readonly property var entries: (shell.browserState.bookmark_folders || []).filter(f => !f.parent).map(f => ({id: f.id, title: f.name, isFolder: true})).concat((shell.browserState.bookmarks || []).filter(b => !b.folder))
    ListView {
        id: items
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        orientation: ListView.Horizontal
        spacing: 4
        clip: true
        reuseItems: true
        boundsBehavior: Flickable.StopAtBounds
        model: bar.entries
        delegate: Button {
            id: entry
            required property var modelData
            height: items.height - 2
            width: Math.min(160 * shell.uiScale, title.implicitWidth + 30)
            hoverEnabled: true
            focusPolicy: Qt.TabFocus
            Accessible.name: modelData.title || modelData.url
            background: Rectangle {
                radius: 5
                color: entry.down ? (shell.dark ? "#30ffffff" : "#18000000") : entry.hovered || entry.visualFocus ? (shell.dark ? "#18ffffff" : "#0d000000") : "transparent"
                Behavior on color { ColorAnimation { duration: shell.look.reduced_motion ? 0 : 90 } }
            }
            contentItem: Text {
                id: title
                text: entry.modelData.title || entry.modelData.url
                textFormat: Text.PlainText
                color: shell.ink
                font.family: kyoFontFamily
                font.pixelSize: 11 * shell.uiScale
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                leftPadding: 6
                rightPadding: 6
            }
            onClicked: {
                if (modelData.isFolder)
                    shell.openBookmarks(modelData.id);
                else
                    shell.send({type: "navigate", input: modelData.url});
            }
            TapHandler {
                acceptedButtons: Qt.MiddleButton
                enabled: !entry.modelData.isFolder
                onTapped: shell.send({type: "open_background", input: entry.modelData.url})
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: actions.popup()
            }
            KyoMenu {
                id: actions
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                KyoMenuItem {
                    text: qsTr("Manage bookmarks…")
                    onTriggered: shell.openBookmarks(entry.modelData.isFolder ? entry.modelData.id : entry.modelData.folder || null)
                }
                KyoMenuItem {
                    text: qsTr("Hide bookmarks bar")
                    onTriggered: {
                        const preferences = Object.assign({}, shell.browserState.preferences);
                        preferences.bookmarks_bar = "never";
                        shell.send({type: "preferences", preferences: preferences});
                    }
                }
            }
        }
    }
    Text {
        anchors.centerIn: parent
        visible: items.count === 0
        text: qsTr("Saved bookmarks appear here")
        color: shell.muted
        font.family: kyoFontFamily
        font.pixelSize: 11 * shell.uiScale
    }
}
