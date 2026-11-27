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
    objectName: "collectionPanel-" + kind
    property var menuEntry: ({})
    function openEntry(entry, newTab = false, background = false) {
        shell.send({type: background ? "open_background" : newTab ? "new_tab" : "navigate", input: entry.url});
        if (!background)
            shell.panel = "";
    }
    function removeEntry(entry) {
        shell.send(panel.kind === "history" ? {type: "remove_history", url: entry.url} : {type: "remove_bookmark", id: entry.id});
    }
    function editEntry(entry) {
        panel.menuEntry = entry;
        editTitle.text = entry.title;
        editUrl.text = entry.url;
        editor.open();
        editTitle.forceActiveFocus();
        editTitle.selectAll();
    }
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
                reducedMotion: shell.look.reduced_motion
                symbol: "×"
                text: qsTr("Close panel")
                dark: shell.dark
                onClicked: shell.panel = ""
            }
        }
        TextField {
            id: filter
            objectName: "collectionSearch-" + panel.kind
            Accessible.name: qsTr("Search")
            implicitHeight: 34
            font.family: kyoFontFamily
            font.pixelSize: 13
            placeholderTextColor: shell.muted
            leftPadding: 10
            background: Rectangle {
                radius: 8
                color: shell.dark ? "#353039" : "#eeebf1"
                border.width: 1
                border.color: filter.activeFocus ? "#8097b8" : "transparent"
            }
            Layout.fillWidth: true
            placeholderText: qsTr("Search locally…")
            color: shell.ink
            selectByMouse: true
        }
        ListView {
            id: list
            objectName: "collectionList-" + panel.kind
            keyNavigationEnabled: true
            activeFocusOnTab: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            reuseItems: true
            model: (panel.kind === "history" ? (shell.browserState.history || []).map(item => Object.assign({}, item, {day: Qt.formatDate(new Date(item.at * 1000), Qt.DefaultLocaleLongDate)})) : (shell.browserState.bookmarks || [])).filter(item => (item.title + item.url).toLowerCase().includes(filter.text.toLowerCase()))
            section.property: panel.kind === "history" ? "day" : ""
            section.criteria: ViewSection.FullString
            section.delegate: Text {
                required property string section
                width: list.width
                height: 30
                topPadding: 8
                text: section
                textFormat: Text.PlainText
                color: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
            }
            delegate: ItemDelegate {
                id: entryRow
                required property var modelData
                required property int index
                objectName: "collectionRow-" + panel.kind + "-" + index
                width: list.width
                height: panel.kind === "history" ? 38 : 36
                hoverEnabled: true
                focusPolicy: Qt.TabFocus
                Accessible.name: modelData.title || modelData.url
                background: Rectangle {
                    radius: 7
                    color: entryRow.hovered || entryRow.visualFocus ? (shell.dark ? "#18ffffff" : "#0d000000") : "transparent"
                    Behavior on color { ColorAnimation { duration: shell.look.reduced_motion ? 0 : 100 } }
                }
                contentItem: RowLayout {
                    spacing: 10
                    Image {
                        source: "icons/" + (shell.dark ? "dark/" : "") + (panel.kind === "history" ? "history" : "bookmark") + ".svg"
                        sourceSize.width: 14
                        sourceSize.height: 14
                        Layout.preferredWidth: 14
                        Layout.preferredHeight: 14
                    }
                    Text {
                        textFormat: Text.PlainText
                        text: entryRow.modelData.title || entryRow.modelData.url
                        color: shell.ink
                        font.family: kyoFontFamily
                        font.pixelSize: 12
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    Text {
                        textFormat: Text.PlainText
                        text: entryRow.modelData.url.replace(/^https?:\/\//, "").split(/[/?#]/)[0]
                        color: shell.muted
                        font.family: kyoFontFamily
                        font.pixelSize: 11
                        Layout.maximumWidth: list.width * 0.3
                        elide: Text.ElideRight
                    }
                    KyoButton {
                        reducedMotion: shell.look.reduced_motion
                        objectName: "collectionMore-" + panel.kind + "-" + entryRow.index
                        symbol: "···"
                        size: 24
                        dark: shell.dark
                        opacity: entryRow.hovered || entryRow.visualFocus || activeFocus ? 1 : 0
                        text: qsTr("Page actions")
                        onClicked: {
                            panel.menuEntry = entryRow.modelData;
                            entryMenu.popup();
                        }
                    }
                }
                onClicked: panel.openEntry(modelData)
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: {
                        panel.menuEntry = entryRow.modelData;
                        entryMenu.popup();
                    }
                }
                TapHandler {
                    acceptedButtons: Qt.MiddleButton
                    onTapped: panel.openEntry(entryRow.modelData, false, true)
                }
                Keys.onDeletePressed: panel.removeEntry(modelData)
                Keys.onMenuPressed: {
                    panel.menuEntry = modelData;
                    entryMenu.popup();
                }
            }
            Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                visible: list.count === 0
                text: filter.text.length ? qsTr("No matching pages.") : panel.kind === "history" ? qsTr("Your history will appear here.") : qsTr("Keep a page with ⌘D or Ctrl+D.")
                color: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 12
            }
        }
        RowLayout {
            visible: panel.kind === "bookmarks"
            KyoAction {
                reducedMotion: shell.look.reduced_motion
                dark: shell.dark
                text: qsTr("Import bookmarks…")
                onClicked: shell.send({
                    type: "native",
                    action: "import_bookmarks"
                })
            }
            KyoAction {
                reducedMotion: shell.look.reduced_motion
                dark: shell.dark
                text: qsTr("Export bookmarks…")
                onClicked: shell.send({
                    type: "native",
                    action: "export_bookmarks"
                })
            }
        }
        KyoAction {
            reducedMotion: shell.look.reduced_motion
            dark: shell.dark
            destructive: true
            visible: panel.kind === "history"
            text: qsTr("Clear browsing history…")
            onClicked: confirm.open()
        }
    }
    KyoMenu {
        reducedMotion: shell.look.reduced_motion
        id: entryMenu
        objectName: "collectionEntryMenu"
        dark: shell.dark
        KyoMenuItem {
            text: qsTr("Open")
            onTriggered: panel.openEntry(panel.menuEntry)
        }
        KyoMenuItem {
            text: qsTr("Open in new tab")
            onTriggered: panel.openEntry(panel.menuEntry, true)
        }
        KyoMenuItem {
            text: qsTr("Open in background tab")
            onTriggered: panel.openEntry(panel.menuEntry, false, true)
        }
        KyoMenuItem {
            text: qsTr("Copy link")
            onTriggered: shell.send({type: "copy_link", url: panel.menuEntry.url})
        }
        KyoMenuItem {
            text: qsTr("Edit bookmark…")
            visible: panel.kind === "bookmarks"
            height: visible ? implicitHeight : 0
            onTriggered: panel.editEntry(panel.menuEntry)
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: panel.kind === "history" ? qsTr("Remove from history") : qsTr("Remove bookmark")
            onTriggered: panel.removeEntry(panel.menuEntry)
        }
    }
    Popup {
        id: editor
        objectName: "bookmarkEditor"
        parent: Overlay.overlay
        x: (parent.width - width) / 2
        y: (parent.height - height) / 2
        width: Math.min(420, parent.width - 32)
        padding: 20
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle {
            radius: 14
            color: shell.dark ? "#2b282f" : "#faf9fb"
            border.width: 1
            border.color: shell.dark ? "#30ffffff" : "#22000000"
        }
        contentItem: ColumnLayout {
            spacing: 12
            Text {
                text: qsTr("Edit bookmark")
                font.family: kyoFontFamily
                font.pixelSize: 17
                font.weight: Font.DemiBold
                color: shell.ink
            }
            TextField {
                id: editTitle
                objectName: "bookmarkEditTitle"
                Layout.fillWidth: true
                placeholderText: qsTr("Title")
                Accessible.name: qsTr("Bookmark title")
                color: shell.ink
                font.family: kyoFontFamily
                font.pixelSize: 13
                selectByMouse: true
                background: Rectangle {
                    radius: 7
                    color: shell.dark ? "#353039" : "#eeebf1"
                    border.width: 1
                    border.color: editTitle.activeFocus ? "#8097b8" : "transparent"
                }
            }
            TextField {
                id: editUrl
                objectName: "bookmarkEditUrl"
                Layout.fillWidth: true
                placeholderText: qsTr("Address")
                Accessible.name: qsTr("Bookmark address")
                color: shell.ink
                font.family: kyoFontFamily
                font.pixelSize: 13
                selectByMouse: true
                background: Rectangle {
                    radius: 7
                    color: shell.dark ? "#353039" : "#eeebf1"
                    border.width: 1
                    border.color: editUrl.activeFocus ? "#8097b8" : "transparent"
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                KyoAction {
                    reducedMotion: shell.look.reduced_motion
                    text: qsTr("Cancel")
                    dark: shell.dark
                    onClicked: editor.close()
                }
                KyoAction {
                    reducedMotion: shell.look.reduced_motion
                    objectName: "bookmarkSave"
                    text: qsTr("Save")
                    enabled: editUrl.text.trim().length > 0
                    dark: shell.dark
                    onClicked: {
                        shell.send({type: "update_bookmark", id: panel.menuEntry.id, title: editTitle.text, url: editUrl.text});
                        editor.close();
                    }
                }
            }
        }
    }
    Popup {
        id: confirm
        parent: Overlay.overlay
        x: (parent.width - width) / 2
        y: (parent.height - height) / 2
        width: Math.min(380, parent.width - 32)
        height: contentItem.implicitHeight + 40
        padding: 20
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape
        background: Rectangle {
            radius: 14
            color: shell.dark ? "#2b282f" : "#faf9fb"
            border.width: 1
            border.color: shell.dark ? "#30ffffff" : "#22000000"
        }
        contentItem: ColumnLayout {
            spacing: 14
            Text {
                text: qsTr("Clear browsing history?")
                color: shell.ink
                font.family: kyoFontFamily
                font.pixelSize: 17
                font.weight: Font.DemiBold
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
            Text {
                text: qsTr("Choose which visits to remove. All time also clears recently closed tabs.")
                color: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 12
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
            KyoCombo {
                id: historyRange
                objectName: "historyRange"
                dark: shell.dark
                Layout.fillWidth: true
                model: [qsTr("All time"), qsTr("Last hour"), qsTr("Last 24 hours"), qsTr("Last 7 days")]
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                KyoAction {
                    reducedMotion: shell.look.reduced_motion
                    text: qsTr("Cancel")
                    dark: shell.dark
                    onClicked: confirm.close()
                }
                KyoAction {
                    reducedMotion: shell.look.reduced_motion
                    text: qsTr("Clear history")
                    dark: shell.dark
                    destructive: true
                    onClicked: {
                        if (historyRange.currentIndex === 0)
                            shell.send({type: "clear_history"});
                        else {
                            const seconds = [0, 3600, 86400, 604800][historyRange.currentIndex];
                            shell.send({type: "clear_history_since", since: Math.floor(Date.now() / 1000) - seconds});
                        }
                        confirm.close();
                    }
                }
            }
        }
    }
}
