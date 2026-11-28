// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: bar
    required property var shell
    property int selectedRow: -1
    property bool submitWhenReady: false
    property int pendingMove: 0
    property bool hasEditedText: false
    Connections {
        target: bar.shell
        function onCommandRefocusRequested(text) {
            field.text = text;
            bar.hasEditedText = false;
            bar.submitWhenReady = false;
            bar.selectedRow = -1;
            bar.pendingMove = 0;
            bar.focusInput();
            backend.command({type: "query", text: bar.queryText(text)});
        }
    }
    readonly property bool commandsOnly: shell.commandPaletteMode || field.text.trim().startsWith(">")
    function queryText(value) { return shell.commandPaletteMode && !value.trim().startsWith(">") ? "> " + value : value; }
    function currentResults() { return backend.suggestionsQuery === queryText(field.text); }
    readonly property string lookupText: queryText(field.text)
    readonly property bool resultsCurrent: backend.suggestionsQuery === lookupText
    function reconcileResults() {
        if (!currentResults()) return;
        if (commandsOnly && selectedRow < 0 && backend.suggestions.length > 0) selectedRow = 0;
        if (pendingMove) {
            selectedRow = Math.max(-1, Math.min(backend.suggestions.length - 1, selectedRow + pendingMove));
            pendingMove = 0;
        }
        if (submitWhenReady) { submitWhenReady = false; choose(); }
    }
    Connections {
        target: backend
        function onSuggestionsChanged() { if (bar) bar.reconcileResults(); }
    }
    objectName: "commandBar"
    implicitHeight: Math.min(480, 112 + results.count * 49)
    radius: 16
    color: "transparent"
    gradient: Gradient {
        GradientStop { position: 0; color: bar.shell.look.reduced_transparency ? "#24282e" : "#ed24282e" }
        GradientStop { position: 0.55; color: bar.shell.look.reduced_transparency ? "#292e34" : "#c2292e34" }
        GradientStop { position: 1; color: bar.shell.look.reduced_transparency ? "#30363c" : "#8230363c" }
    }
    border.width: 1
    border.color: "#35ffffff"
    function focusInput() {
        if (!field.activeFocus) field.forceActiveFocus(Qt.ShortcutFocusReason);
        if (!hasEditedText) field.selectAll();
    }
    function choose() {
        if (!currentResults()) {
            if (commandsOnly || selectedRow >= 0 || pendingMove) { submitWhenReady = true; return; }
            shell.send({type: shell.commandCreatesTab ? "new_tab" : "navigate", input: field.text});
            shell.panel = "";
            return;
        }
        let result = backend.suggestions[selectedRow >= 0 ? selectedRow : commandsOnly ? 0 : -1];
        if (result && result.kind === "command") {
            const action = result.action;
            shell.panel = "";
            const target = shell;
            Qt.callLater(function() { if (target) target.activateShortcut(action); });
            return;
        }
        if (commandsOnly && !result) return;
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
                source: "icons/" + "dark/" + "search.svg"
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
                placeholderText: bar.commandsOnly ? qsTr("Search browser commands") : qsTr("Search or enter address")
                color: "#f1f4f6"
                placeholderTextColor: "#b4bec7"
                font.family: kyoFontFamily
                font.pixelSize: 17
                selectByMouse: true
                background: Item {}
                Accessible.name: qsTr("Search tabs, bookmarks, history or the web")
                onTextEdited: {
                    bar.hasEditedText = true;
                    selectedRow = -1;
                    pendingMove = 0;
                    submitWhenReady = false;
                    backend.command({
                        type: "query",
                        text: bar.queryText(text)
                    });
                }
                Keys.onReturnPressed: {
                    if (bar.commandsOnly) {
                        if (bar.currentResults()) bar.choose();
                        else bar.submitWhenReady = true;
                    } else if (selectedRow >= 0 || pendingMove)
                        bar.choose();
                    else {
                        shell.send({
                            type: shell.commandCreatesTab ? "new_tab" : "navigate",
                            input: text
                        });
                        shell.panel = "";
                    }
                }
                Keys.onDownPressed: {
                    if (bar.currentResults()) selectedRow = Math.min(backend.suggestions.length - 1, selectedRow + 1);
                    else pendingMove++;
                }
                Keys.onUpPressed: {
                    if (bar.currentResults()) selectedRow = Math.max(-1, selectedRow - 1);
                    else pendingMove--;
                }
                Keys.onEscapePressed: shell.panel = ""
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                objectName: "commandGo"
                text: bar.commandsOnly ? qsTr("Run") : qsTr("Go")
                dark: true
                size: bar.commandsOnly ? 44 : 34
                onClicked: bar.choose()
            }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: "#20ffffff"
        }
        ListView {
            id: results
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: bar.resultsCurrent ? backend.suggestions : []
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
                    color: (bar && resultRow.index === bar.selectedRow) || resultRow.hovered ? ("#20ffffff") : "transparent"
                }
                contentItem: RowLayout {
                    Image {
                        source: "icons/" + "dark/" + (resultRow.modelData.kind === "tab" ? "globe" : resultRow.modelData.kind === "bookmark" ? "bookmark" : resultRow.modelData.kind === "calculation" ? "corner-down-left" : resultRow.modelData.kind === "command" ? "keyboard" : "history") + ".svg"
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
                            color: "#f1f4f6"
                            font.family: kyoFontFamily
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            textFormat: Text.PlainText
                            text: resultRow.modelData.url
                            color: "#b4bec7"
                            font.family: kyoFontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                    Text {
                        textFormat: Text.PlainText
                        text: resultRow.modelData.kind === "tab" ? qsTr("Switch to tab") : resultRow.modelData.kind === "calculation" ? qsTr("Copy result") : resultRow.modelData.kind === "command" ? qsTr("Run") : qsTr("Open")
                        color: "#b4bec7"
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
                text: bar.commandsOnly ? (bar.resultsCurrent && !backend.suggestions.length ? qsTr("No matching commands") : qsTr("Browser commands")) : qsTr("Tabs, bookmarks & history · > commands")
                color: "#b4bec7"
                font.family: kyoFontFamily
                font.pixelSize: 10
                Layout.fillWidth: true
            }
            Text {
                textFormat: Text.PlainText
                text: qsTr("↑ ↓ to navigate   ↵ to open   esc to close")
                color: "#b4bec7"
                font.family: kyoFontFamily
                font.pixelSize: 10
            }
        }
    }
    Component.onCompleted: {
        backend.command({
            type: "query",
            text: bar.queryText(field.text)
        });
        Qt.callLater(focusInput);
    }
}
