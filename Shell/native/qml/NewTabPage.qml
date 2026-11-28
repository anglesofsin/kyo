// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: page
    required property var shell
    ColumnLayout {
        x: (parent.width - width) / 2
        y: Math.max(100, parent.height / 2 - 119)
        width: Math.min(parent.width < 708 ? parent.width - 28 : 652, parent.width - 28)
        spacing: 18
        Text {
            visible: shell.privateMode
            textFormat: Text.PlainText
            text: shell.privateMode ? qsTr("A moment to yourself.") : qsTr("Where would you like to go?")
            font.family: kyoFontFamily
            font.pixelSize: Math.min(26, page.width / 24 + 10)
            font.weight: Font.Medium
            font.letterSpacing: -0.6
            color: shell.dark ? "#d9dadc" : "#424746"
            horizontalAlignment: Text.AlignHCenter
            Layout.fillWidth: true
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 112
            radius: 20
            color: shell.dark ? "#38ffffff" : "#dfffffff"
            border.width: 1
            border.color: shell.dark ? "#1affffff" : "#c0ffffff"
            RowLayout {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 60
                anchors.leftMargin: 18
                anchors.rightMargin: 10
                spacing: 13
                Image {
                    source: "icons/" + (shell.dark ? "dark/" : "") + "search.svg"
                    sourceSize.width: 19
                    sourceSize.height: 19
                    Layout.preferredWidth: 19
                    Layout.preferredHeight: 19
                }
                TextField {
                    id: search
                    objectName: "newTabSearch"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    padding: 0
                    implicitHeight: 48
                    placeholderText: qsTr("Search or enter address")
                    color: shell.ink
                    placeholderTextColor: shell.muted
                    font.family: kyoFontFamily
                    font.pixelSize: 17
                    background: Item {}
                    selectByMouse: true
                    Accessible.name: qsTr("Search or enter address")
                    onAccepted: {
                        shell.send({
                            type: "navigate",
                            input: text
                        });
                        text = "";
                    }
                }
                KyoButton {
                    reducedMotion: shell.look.reduced_motion
                    symbol: "↵"
                    text: qsTr("Open address or search")
                    dark: shell.dark
                    onClicked: {
                        shell.send({
                            type: "navigate",
                            input: search.text
                        });
                        search.text = "";
                    }
                }
            }
            RowLayout {
                x: 14
                y: 60
                width: parent.width - 28
                height: 43
                spacing: 8
                Text {
                    text: qsTr("Search with")
                    font.family: kyoFontFamily
                    font.pixelSize: 11
                    color: shell.muted
                }
                KyoCombo {
                    reducedMotion: shell.look.reduced_motion
                    dark: shell.dark
                    implicitHeight: 28
                    implicitWidth: 130
                    model: ["DuckDuckGo", "Brave", "Google"].concat((shell.browserState.preferences ? shell.browserState.preferences.custom_search_engines || [] : []).map(e => e.name))
                    currentIndex: ["duckduckgo", "brave", "google"].concat((shell.browserState.preferences ? shell.browserState.preferences.custom_search_engines || [] : []).map(e => "custom:" + e.keyword)).indexOf(shell.browserState.preferences ? shell.browserState.preferences.search : "duckduckgo")
                    onActivated: {
                        let preferences = JSON.parse(JSON.stringify(shell.browserState.preferences));
                        preferences.search = ["duckduckgo", "brave", "google"].concat((preferences.custom_search_engines || []).map(e => "custom:" + e.keyword))[currentIndex];
                        shell.send({type: "preferences", preferences: preferences});
                    }
                }
                Item { Layout.fillWidth: true }
                KyoButton {
                    reducedMotion: shell.look.reduced_motion
                    visible: !shell.privateMode
                    symbol: "◷"
                    text: qsTr("History")
                    dark: shell.dark
                    onClicked: shell.nativeAction("history")
                }
                KyoButton {
                    reducedMotion: shell.look.reduced_motion
                    visible: !shell.privateMode
                    symbol: "☆"
                    text: qsTr("Bookmarks")
                    dark: shell.dark
                    onClicked: shell.nativeAction("bookmarks")
                }
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 12
            Repeater {
                model: (shell.browserState.bookmarks || []).slice(0, 8)
                delegate: Button {
                    id: bookmarkButton
                    required property var modelData
                    implicitWidth: 108
                    implicitHeight: 70
                    contentItem: ColumnLayout {
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            width: 34
                            height: 34
                            radius: 10
                            color: shell.dark ? "#15ffffff" : "#a0ffffff"
                            Text {
                                textFormat: Text.PlainText
                                anchors.centerIn: parent
                                text: bookmarkButton.modelData.title.slice(0, 1).toUpperCase()
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 16
                            }
                        }
                        Text {
                            textFormat: Text.PlainText
                            text: bookmarkButton.modelData.title
                            color: shell.muted
                            font.family: kyoFontFamily
                            font.pixelSize: 10
                            Layout.maximumWidth: 104
                            elide: Text.ElideRight
                            Layout.alignment: Qt.AlignHCenter
                        }
                    }
                    background: Rectangle {
                        radius: 10
                        color: bookmarkButton.hovered ? "#10808080" : "transparent"
                    }
                    onClicked: shell.send({
                        type: "navigate",
                        input: modelData.url
                    })
                }
            }
        }
        Text {
            textFormat: Text.PlainText
            text: shell.privateMode ? qsTr("History is never saved in this window.") : ""
            visible: shell.privateMode
            font.family: kyoFontFamily
            font.pixelSize: 11
            color: shell.muted
            Layout.alignment: Qt.AlignHCenter
        }
    }
    KyoButton {
        reducedMotion: shell.look.reduced_motion
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 20
        symbol: "☷"
        text: qsTr("Customize this space")
        dark: shell.dark
        onClicked: shell.panel = "appearance"
    }
}
