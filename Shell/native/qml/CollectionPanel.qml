// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: panel
    required property var shell
    required property string kind
    color: shell.dark ? "#292b2d" : "#fafafa"
    radius: 14
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 16
        RowLayout {
            Text {
                textFormat: Text.PlainText
                text: panel.kind === "history" ? qsTr("History") : qsTr("Bookmarks")
                font.family: kyoFontFamily
                font.pixelSize: 22
                font.weight: Font.DemiBold
                color: shell.ink
                Layout.fillWidth: true
            }
            KyoButton {
                symbol: "×"
                text: qsTr("Close panel")
                dark: shell.dark
                onClicked: shell.panel = ""
            }
        }
        TextField {
            id: filter
            Layout.fillWidth: true
            placeholderText: qsTr("Search locally…")
            color: shell.ink
            selectByMouse: true
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            reuseItems: true
            model: (panel.kind === "history" ? (shell.browserState.history || []) : (shell.browserState.bookmarks || [])).filter(item => (item.title + item.url).toLowerCase().includes(filter.text.toLowerCase()))
            delegate: ItemDelegate {
                required property var modelData
                width: list.width
                height: 56
                background: Rectangle {
                    radius: 8
                    color: parent.hovered ? "#15808080" : "transparent"
                }
                contentItem: RowLayout {
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            textFormat: Text.PlainText
                            text: modelData.title
                            color: shell.ink
                            font.family: kyoFontFamily
                            font.pixelSize: 12
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                        Text {
                            textFormat: Text.PlainText
                            text: modelData.url
                            color: shell.muted
                            font.family: kyoFontFamily
                            font.pixelSize: 10
                            Layout.fillWidth: true
                            elide: Text.ElideMiddle
                        }
                    }
                    KyoButton {
                        symbol: "×"
                        text: qsTr("Remove bookmark")
                        dark: shell.dark
                        visible: panel.kind === "bookmarks"
                        onClicked: shell.send({
                            type: "remove_bookmark",
                            id: modelData.id
                        })
                    }
                }
                onClicked: {
                    shell.send({
                        type: "navigate",
                        input: modelData.url
                    });
                    shell.panel = "";
                }
            }
            Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                visible: list.count === 0
                text: panel.kind === "history" ? qsTr("Your history will appear here.") : qsTr("Keep a page with ⌘D or Ctrl+D.")
                color: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 12
            }
        }
        RowLayout {
            visible: panel.kind === "bookmarks"
            Button {
                text: qsTr("Import bookmarks…")
                onClicked: shell.send({
                    type: "native",
                    action: "import_bookmarks"
                })
            }
            Button {
                text: qsTr("Export bookmarks…")
                onClicked: shell.send({
                    type: "native",
                    action: "export_bookmarks"
                })
            }
        }
        Button {
            visible: panel.kind === "history"
            text: qsTr("Clear browsing history…")
            onClicked: confirm.open()
        }
    }
    Dialog {
        id: confirm
        anchors.centerIn: parent
        title: qsTr("Clear browsing history?")
        standardButtons: Dialog.Cancel | Dialog.Ok
        Label {
            text: qsTr("History and recently closed tabs will be removed.")
        }
        onAccepted: shell.send({
            type: "clear_history"
        })
    }
}
