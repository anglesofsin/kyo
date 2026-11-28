// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: bar
    required property var shell
    property int selectedRow: -1
    objectName: "commandBar"
    implicitHeight: Math.min(480, 112 + results.count * 49)
    radius: 16
    color: shell.dark ? "#f228292c" : "#fbffffff"
    border.width: 1
    border.color: shell.dark ? "#30ffffff" : "#20000000"
    function focusInput() {
        bar.forceActiveFocus(Qt.ShortcutFocusReason);
        field.forceActiveFocus(Qt.ShortcutFocusReason);
        field.selectAll();
    }
    function choose() {
        let result = backend.suggestions[selectedRow];
        if (result && result.kind === "calculation")
            shell.send({
                type: "copy_value",
                text: result.value
            });
        else if (result && result.kind === "tab")
            shell.send({
                type: "select_tab",
                id: result.id
            });
        else
            shell.send({
                type: shell.commandCreatesTab ? "new_tab" : "navigate",
                input: result ? result.url : field.text
            });
        shell.panel = "";
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Image {
                source: "icons/" + (shell.dark ? "dark/" : "") + "search.svg"
                sourceSize.width: 20
                sourceSize.height: 20
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
            }
            TextField {
                id: field
                objectName: "commandInput"
                Layout.fillWidth: true
                implicitHeight: 42
                text: shell.commandText
                placeholderText: qsTr("Search or enter address")
                color: shell.ink
                placeholderTextColor: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 17
                selectByMouse: true
                background: Item {}
                Accessible.name: qsTr("Search tabs, bookmarks, history or the web")
                onTextEdited: {
                    selectedRow = -1;
                    backend.command({
                        type: "query",
                        text: text
                    });
                }
                Keys.onReturnPressed: {
                    if (selectedRow >= 0 && backend.suggestions.length)
                        bar.choose();
                    else {
                        shell.send({
                            type: shell.commandCreatesTab ? "new_tab" : "navigate",
                            input: text
                        });
                        shell.panel = "";
                    }
                }
                Keys.onDownPressed: selectedRow = Math.min(backend.suggestions.length - 1, selectedRow + 1)
                Keys.onUpPressed: selectedRow = Math.max(-1, selectedRow - 1)
                Keys.onEscapePressed: shell.panel = ""
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                objectName: "commandGo"
                text: qsTr("Go")
                dark: shell.dark
                size: 34
                onClicked: bar.choose()
            }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: shell.dark ? "#20ffffff" : "#10000000"
        }
        ListView {
            id: results
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: backend.suggestions
            currentIndex: bar.selectedRow
            onCurrentIndexChanged: {
                if (currentIndex >= 0)
                    positionViewAtIndex(currentIndex, ListView.Contain);
            }
            clip: true
            reuseItems: true
            delegate: ItemDelegate {
                id: resultRow
                required property var modelData
                required property int index
                width: results.width
                height: 49
                background: Rectangle {
                    radius: 8
                    color: resultRow.index === bar.selectedRow || resultRow.hovered ? (shell.dark ? "#20ffffff" : "#0c000000") : "transparent"
                }
                contentItem: RowLayout {
                    Image {
                        source: "icons/" + (shell.dark ? "dark/" : "") + (resultRow.modelData.kind === "tab" ? "globe" : resultRow.modelData.kind === "bookmark" ? "bookmark" : resultRow.modelData.kind === "calculation" ? "corner-down-left" : "history") + ".svg"
                        sourceSize.width: 18
                        sourceSize.height: 18
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 18
                        fillMode: Image.PreserveAspectFit
                    }
                    ColumnLayout {
                        spacing: 2
                        Layout.fillWidth: true
                        Text {
                            textFormat: Text.PlainText
                            text: resultRow.modelData.title
                            color: shell.ink
                            font.family: kyoFontFamily
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            textFormat: Text.PlainText
                            text: resultRow.modelData.url
                            color: shell.muted
                            font.family: kyoFontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                    Text {
                        textFormat: Text.PlainText
                        text: resultRow.modelData.kind === "tab" ? qsTr("Switch to tab") : resultRow.modelData.kind === "calculation" ? qsTr("Copy result") : qsTr("Open")
                        color: shell.muted
                        font.family: kyoFontFamily
                        font.pixelSize: 10
                    }
                }
                onClicked: {
                    bar.selectedRow = index;
                    bar.choose();
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Text {
                textFormat: Text.PlainText
                text: qsTr("Tabs, bookmarks & history")
                color: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 10
                Layout.fillWidth: true
            }
            Text {
                textFormat: Text.PlainText
                text: qsTr("↑ ↓ to navigate   ↵ to open   esc to close")
                color: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 10
            }
        }
    }
    Component.onCompleted: {
        backend.command({
            type: "query",
            text: shell.commandText
        });
        Qt.callLater(focusInput);
    }
}
