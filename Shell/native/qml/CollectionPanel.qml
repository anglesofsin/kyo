// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: panel
    required property var shell
    required property string kind
    color: shell.dark ? "#2a2a2a" : "#ffffff"
    radius: 14
    objectName: "collectionPanel-" + kind
    property var menuEntry: ({})
    property string historyHost: ""
    function hostOf(url) {
        const match = String(url).match(/^[a-z]+:\/\/(?:[^/@]*@)?(\[[^\]]+\]|[^/:?#]+)/i);
        return match ? match[1].toLowerCase() : "";
    }
    function moreFromSite(url) {
        historyHost = hostOf(url);
        filter.text = "";
        filter.forceActiveFocus(Qt.ShortcutFocusReason);
    }
    property var currentFolder: shell.bookmarkFolder || null
    property int dropIndex: -1
    property bool bookmarkDragging: false
    property real dragY: 0
    function dropBookmark(source, index) {
        if (index < 0 || index >= list.model.length) return;
        const target = list.model[index];
        if (source.id === target.id) return;
        if (target.isFolder) {
            shell.send(source.isFolder ? {type: "move_bookmark_folder", id: source.id, parent: target.id} : {type: "move_bookmark", id: source.id, folder: target.id});
        } else if (!source.isFolder) {
            shell.send({type: "reorder_bookmark", id: source.id, before: target.id});
        }
    }
    Timer {
        interval: 30
        repeat: true
        running: panel.bookmarkDragging
        onTriggered: {
            const distance = panel.dragY < 28 ? -8 : panel.dragY > list.height - 28 ? 8 : 0;
            list.contentY = Math.max(0, Math.min(Math.max(0, list.contentHeight - list.height), list.contentY + distance));
            panel.dropIndex = list.indexAt(8, list.contentY + panel.dragY);
        }
    }
    property bool editingFolder: false
    property bool selecting: false
    property var selectedIds: []
    property var pendingRemoval: []
    function entryKey(entry) { return kind === "history" ? entry.url : entry.id; }
    function selectAllShown() { selectedIds = (list.model || []).filter(entry => !entry.isFolder).map(entry => panel.entryKey(entry)); }
    function selectionEntries() { return (list.model || []).filter(entry => !entry.isFolder && selectedIds.includes(entryKey(entry))); }
    function showEntryMenu(entry) {
        menuEntry = entry;
        if (kind === "history" && selectedIds.length > 1 && selectedIds.includes(entry.url)) historySelectionMenu.popup();
        else entryMenu.popup();
    }
    function requestRemoveSelected() {
        if (kind !== "history" || !selectedIds.length) return;
        pendingRemoval = selectedIds.slice();
        if (pendingRemoval.length > 1) historyRemoval.open();
        else confirmHistoryRemoval();
    }
    function confirmHistoryRemoval() {
        if (!pendingRemoval.length) return;
        shell.send({type: "remove_history_many", urls: pendingRemoval});
        selectedIds = [];
        pendingRemoval = [];
    }
    function copySelectedLinks() { shell.send({type: "copy_links", urls: selectionEntries().map(entry => entry.url)}); }
    function openSelectedNow() {
        shell.send({type: "open_history_many", urls: selectionEntries().map(entry => entry.url)});
    }
    function requestOpenSelected() {
        if (!selectedIds.length || selectedIds.length > 100) return;
        if (selectedIds.length > 10) openSelection.open();
        else openSelectedNow();
    }
    onCurrentFolderChanged: selectedIds = []
    function toggleSelection(id) {
        selectedIds = selectedIds.includes(id) ? selectedIds.filter(value => value !== id) : selectedIds.concat([id]);
    }
    function canMoveFolder(parent) {
        let seen = [];
        while (parent !== null && parent !== undefined && seen.length < 64) {
            if (parent === menuEntry.id || seen.includes(parent)) return false;
            seen.push(parent);
            const folder = folders.find(f => f.id === parent);
            parent = folder ? folder.parent : null;
        }
        return true;
    }
    function moveSelected(folder) {
        shell.send({type: "move_bookmarks", ids: selectedIds, folder: folder});
        selectedIds = [];
    }
    readonly property var folders: shell.browserState.bookmark_folders || []
    readonly property var folderRecord: folders.find(f => f.id === currentFolder)
    Component.onCompleted: {
        if (currentFolder !== null && !folders.some(f => f.id === currentFolder))
            currentFolder = null;
    }
    Connections {
        target: backend
        function onStateChanged() {
            const existing = panel.kind === "history" ? (backend.state.history || []).map(entry => entry.url) : (backend.state.bookmarks || []).map(entry => entry.id);
            panel.selectedIds = panel.selectedIds.filter(id => existing.includes(id));
            if (panel.currentFolder !== null && !(backend.state.bookmark_folders || []).some(f => f.id === panel.currentFolder))
                panel.currentFolder = null;
        }
    }
    property int openCount: 0
    function openFolder() {
        const descendants = [currentFolder];
        let changed = true;
        while (changed && descendants.length <= 512) {
            changed = false;
            for (const folder of folders) {
                if ((currentFolder === null || descendants.includes(folder.parent)) && !descendants.includes(folder.id)) {
                    descendants.push(folder.id);
                    changed = true;
                }
            }
        }
        openCount = new Set((shell.browserState.bookmarks || []).filter(b => currentFolder === null || descendants.includes(b.folder)).map(b => b.url)).size;
        if (openCount > 15)
            openConfirm.open();
        else
            openFolderNow();
    }
    function openFolderNow() {
        shell.send({type: "open_bookmark_folder", folder: currentFolder});
        shell.panel = "";
    }
    function folderPath(id) {
        let parts = [];
        let seen = [];
        while (id !== null && id !== undefined && seen.length < 64 && !seen.includes(id)) {
            seen.push(id);
            const folder = folders.find(f => f.id === id);
            if (!folder) break;
            parts.unshift(folder.name);
            id = folder.parent;
        }
        return parts.join(" / ");
    }
    function newFolder() {
        editingFolder = true;
        menuEntry = {id: 0};
        editTitle.text = "";
        editor.open();
        editTitle.forceActiveFocus();
    }
    function openEntry(entry, newTab = false, background = false) {
        if (entry.isFolder) {
            currentFolder = entry.id;
            filter.text = "";
            return;
        }
        shell.send({type: background ? "open_background" : newTab ? "new_tab" : "navigate", input: entry.url});
        if (!background)
            shell.panel = "";
    }
    function removeEntry(entry) {
        if (entry.isFolder) {
            shell.send({type: "delete_bookmark_folder", id: entry.id});
            return;
        }
        shell.send(panel.kind === "history" ? {type: "remove_history", url: entry.url} : {type: "remove_bookmark", id: entry.id});
    }
    function editEntry(entry) {
        panel.menuEntry = entry;
        editingFolder = !!entry.isFolder;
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
        RowLayout {
            visible: panel.kind === "bookmarks"
            Layout.fillWidth: true
            KyoButton {
                symbol: "‹"
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                text: qsTr("Parent folder")
                enabled: panel.currentFolder !== null
                onClicked: panel.currentFolder = panel.folderRecord ? panel.folderRecord.parent : null
            }
            Text {
                text: panel.currentFolder === null ? qsTr("Bookmarks") : panel.folderPath(panel.currentFolder)
                textFormat: Text.PlainText
                color: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 12
                elide: Text.ElideMiddle
                Layout.fillWidth: true
            }
            KyoButton {
                symbol: "+"
                text: qsTr("Bookmark current page here")
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                enabled: /^https?:/.test(shell.activeUrl)
                onClicked: shell.send({type: "bookmark_to_folder", folder: panel.currentFolder})
            }
            KyoAction {
                text: qsTr("Open all")
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: panel.openFolder()
            }
            KyoAction {
                text: qsTr("New folder…")
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: panel.newFolder()
            }
        }
        RowLayout {
            visible: panel.kind === "history" && panel.historyHost.length > 0
            Layout.fillWidth: true
            Text {
                text: panel.historyHost
                textFormat: Text.PlainText
                font.family: kyoFontFamily
                font.pixelSize: 12
                color: shell.muted
                elide: Text.ElideMiddle
                Layout.fillWidth: true
            }
            KyoAction {
                text: qsTr("Show All History")
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: panel.historyHost = ""
            }
        }
        TextField {
            id: filter
            onTextChanged: panel.selectedIds = []
            objectName: "collectionSearch-" + panel.kind
            Accessible.name: qsTr("Search")
            implicitHeight: 34
            font.family: kyoFontFamily
            font.pixelSize: 13
            placeholderTextColor: shell.muted
            leftPadding: 10
            background: Rectangle {
                radius: 8
                color: shell.dark ? "#303030" : "#f0f0f0"
                border.width: 1
                border.color: filter.activeFocus ? "#8097b8" : "transparent"
            }
            Layout.fillWidth: true
            placeholderText: qsTr("Search locally…")
            color: shell.ink
            selectByMouse: true
        }
        RowLayout {
            Layout.fillWidth: true
            KyoAction {
                objectName: "collectionSelect-" + panel.kind
                text: panel.selecting ? qsTr("Done") : qsTr("Select")
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: { panel.selecting = !panel.selecting; panel.selectedIds = []; }
            }
            KyoAction {
                visible: panel.selecting
                text: qsTr("Select all")
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: panel.selectAllShown()
            }
            Text {
                visible: panel.selecting
                text: qsTr("%1 selected").arg(panel.selectedIds.length)
                color: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 11
                Layout.fillWidth: true
            }
            KyoAction {
                visible: panel.selecting && panel.kind === "bookmarks"
                enabled: panel.selectedIds.length > 0
                text: qsTr("Move…")
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: batchMoveMenu.popup()
            }
            KyoAction {
                visible: panel.selecting && panel.kind === "bookmarks"
                enabled: panel.selectedIds.length > 0
                text: qsTr("Remove")
                destructive: true
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: { shell.send({type: "remove_bookmarks", ids: panel.selectedIds}); panel.selectedIds = []; }
            }
        }
        RowLayout {
            visible: panel.kind === "history" && panel.selecting
            Layout.fillWidth: true
            KyoAction {
                text: panel.selectedIds.length > 100 ? qsTr("Open up to 100 at a time") : qsTr("Open in New Tabs")
                enabled: panel.selectedIds.length > 0 && panel.selectedIds.length <= 100
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: panel.requestOpenSelected()
            }
            KyoAction {
                text: qsTr("Copy Links")
                enabled: panel.selectedIds.length > 0
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: panel.copySelectedLinks()
            }
            Item { Layout.fillWidth: true }
            KyoAction {
                objectName: "removeHistorySelection"
                text: qsTr("Remove…")
                enabled: panel.selectedIds.length > 0
                destructive: true
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: panel.requestRemoveSelected()
            }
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
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: shell.look.reduced_motion ? 0 : 100 } }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: shell.look.reduced_motion ? 0 : 80 } }
            model: {
                const query = String(filter.text).toLowerCase();
                if (panel.kind === "history")
                    return (shell.browserState.history || []).filter(item => (!panel.historyHost || panel.hostOf(item.url) === panel.historyHost) && String(item.title + item.url).toLowerCase().includes(query)).map(item => Object.assign({}, item, {day: Qt.formatDate(new Date(item.at * 1000), Qt.locale().dateFormat())}));
                const folders = panel.folders.filter(f => (query.length > 0 || (f.parent || null) === panel.currentFolder) && String(f.name).toLowerCase().includes(query)).map(f => ({id: f.id, title: f.name, url: "", isFolder: true}));
                const entries = (shell.browserState.bookmarks || []).filter(item => (query.length > 0 || (item.folder || null) === panel.currentFolder) && String(item.title + item.url).toLowerCase().includes(query));
                return folders.concat(entries);
            }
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
                Accessible.selected: panel.selectedIds.includes(panel.entryKey(modelData))
                background: Rectangle {
                    radius: 7
                    color: panel.selectedIds.includes(panel.entryKey(entryRow.modelData)) ? (shell.dark ? "#304d7195" : "#204d7195") : entryRow.hovered || entryRow.visualFocus ? (shell.dark ? "#18ffffff" : "#0d000000") : "transparent"
                    Behavior on color { ColorAnimation { duration: shell.look.reduced_motion ? 0 : 100 } }
                }
                MouseArea {
                    id: bookmarkPointer
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    property bool didDrag: false
                    property point pressedAt: Qt.point(0, 0)
                    drag.target: panel.kind === "bookmarks" ? bookmarkDragHandle : null
                    preventStealing: drag.active
                    onPressed: mouse => {
                        didDrag = false;
                        pressedAt = Qt.point(mouse.x, mouse.y);
                        entryRow.forceActiveFocus(Qt.MouseFocusReason);
                    }
                    onPositionChanged: mouse => {
                        if (panel.kind === "bookmarks" && pressed && Math.abs(mouse.x - pressedAt.x) + Math.abs(mouse.y - pressedAt.y) >= 12 && !panel.selecting) {
                            didDrag = true;
                            panel.bookmarkDragging = true;
                            const point = mapToItem(list, mouse.x, mouse.y);
                            panel.dragY = point.y;
                            panel.dropIndex = list.indexAt(point.x + list.contentX, point.y + list.contentY);
                        }
                    }
                    onReleased: mouse => {
                        if (panel.bookmarkDragging) panel.dropBookmark(entryRow.modelData, panel.dropIndex);
                        panel.bookmarkDragging = false;
                        panel.dropIndex = -1;
                        bookmarkDragHandle.x = 0;
                        bookmarkDragHandle.y = 0;
                    }
                    onCanceled: { panel.bookmarkDragging = false; panel.dropIndex = -1; }
                    onClicked: mouse => {
                        if (didDrag) return;
                        if (panel.kind === "history" && (mouse.modifiers & (Qt.ControlModifier | Qt.MetaModifier))) {
                            panel.selecting = true;
                            panel.toggleSelection(panel.entryKey(entryRow.modelData));
                            return;
                        }
                        if (panel.selecting && !entryRow.modelData.isFolder) panel.toggleSelection(panel.entryKey(entryRow.modelData));
                        else panel.openEntry(entryRow.modelData);
                    }
                }
                Item { id: bookmarkDragHandle }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: entryRow.modelData.isFolder ? parent.height : 2
                    radius: 5
                    visible: panel.dropIndex === entryRow.index
                    color: entryRow.modelData.isFolder ? "#304d7195" : "#809fbb"
                }
                contentItem: RowLayout {
                    z: 1
                    spacing: 10
                    Image {
                        source: "icons/" + (shell.dark ? "dark/" : "") + (entryRow.modelData.isFolder ? "folder" : panel.kind === "history" ? "history" : "bookmark") + ".png"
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
                            panel.showEntryMenu(entryRow.modelData);
                        }
                    }
                }
                onClicked: {
                    if (panel.selecting && !modelData.isFolder)
                        panel.toggleSelection(panel.entryKey(modelData));
                    else
                        panel.openEntry(modelData);
                }
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: {
                        panel.showEntryMenu(entryRow.modelData);
                    }
                }
                TapHandler {
                    acceptedButtons: Qt.MiddleButton
                    onTapped: panel.openEntry(entryRow.modelData, false, true)
                }
                Keys.onDeletePressed: {
                    if (panel.selectedIds.length > 0) {
                        if (panel.kind === "history") panel.requestRemoveSelected();
                        else { shell.send({type: "remove_bookmarks", ids: panel.selectedIds}); panel.selectedIds = []; }
                    } else panel.removeEntry(modelData);
                }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_A && (event.modifiers & (Qt.ControlModifier | Qt.MetaModifier))) {
                        panel.selecting = true;
                        panel.selectAllShown();
                        event.accepted = true;
                    }
                }
                Keys.onMenuPressed: {
                    panel.showEntryMenu(modelData);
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
        KyoAction {
            text: qsTr("Undo last removal")
            visible: panel.kind === "bookmarks" && backend.canUndoBookmark
            dark: shell.dark
            reducedMotion: shell.look.reduced_motion
            onClicked: shell.send({type: "restore_bookmark"})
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
    KyoConfirmDialog {
        id: historyRemoval
        objectName: "historySelectionConfirmation"
        title: qsTr("Remove selected items?")
        message: qsTr("Remove %1 pages from your history? Your tabs and bookmarks will be kept.").arg(panel.pendingRemoval.length)
        acceptText: qsTr("Remove")
        destructive: true
        dark: shell.dark
        reducedMotion: shell.look.reduced_motion
        onConfirmed: panel.confirmHistoryRemoval()
    }
    KyoConfirmDialog {
        id: openSelection
        title: qsTr("Open %1 tabs?").arg(panel.selectedIds.length)
        message: qsTr("Each selected page will open in a background tab.")
        acceptText: qsTr("Open Tabs")
        dark: shell.dark
        reducedMotion: shell.look.reduced_motion
        onConfirmed: panel.openSelectedNow()
    }
    KyoMenu {
        id: historySelectionMenu
        objectName: "historyBatchMenu"
        dark: shell.dark
        reducedMotion: shell.look.reduced_motion
        KyoMenuItem {
            text: qsTr("Open %1 Tabs").arg(panel.selectedIds.length)
            enabled: panel.selectedIds.length <= 100
            onTriggered: panel.requestOpenSelected()
        }
        KyoMenuItem {
            text: qsTr("Copy %1 Links").arg(panel.selectedIds.length)
            onTriggered: panel.copySelectedLinks()
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: qsTr("Remove %1 Pages from History…").arg(panel.selectedIds.length)
            onTriggered: panel.requestRemoveSelected()
        }
    }
    KyoMenu {
        id: batchMoveMenu
        dark: shell.dark
        reducedMotion: shell.look.reduced_motion
        KyoMenuItem {
            text: qsTr("Bookmarks root")
            onTriggered: panel.moveSelected(null)
        }
        Repeater {
            model: panel.folders
            delegate: KyoMenuItem {
                required property var modelData
                text: panel.folderPath(modelData.id)
                onTriggered: panel.moveSelected(modelData.id)
            }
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
            visible: !panel.menuEntry.isFolder
            height: visible ? implicitHeight : 0
            onTriggered: panel.openEntry(panel.menuEntry, true)
        }
        KyoMenuItem {
            text: qsTr("Open in background tab")
            visible: !panel.menuEntry.isFolder
            height: visible ? implicitHeight : 0
            onTriggered: panel.openEntry(panel.menuEntry, false, true)
        }
        KyoMenuItem {
            text: qsTr("Preview page")
            visible: !panel.menuEntry.isFolder
            height: visible ? implicitHeight : 0
            onTriggered: shell.send({type: "peek", input: panel.menuEntry.url})
        }
        KyoMenuItem {
            text: qsTr("Copy link")
            visible: !panel.menuEntry.isFolder
            height: visible ? implicitHeight : 0
            onTriggered: shell.send({type: "copy_link", url: panel.menuEntry.url})
        }
        KyoMenuItem {
            text: qsTr("Copy Link as Markdown")
            visible: !panel.menuEntry.isFolder
            height: visible ? implicitHeight : 0
            onTriggered: shell.send({type: "copy_links", urls: [panel.menuEntry.url], markdown: true})
        }
        KyoMenuItem {
            objectName: "historyMoreFromSite"
            text: qsTr("More from This Site")
            visible: panel.kind === "history"
            enabled: panel.hostOf(panel.menuEntry.url).length > 0
            height: visible ? implicitHeight : 0
            onTriggered: panel.moreFromSite(panel.menuEntry.url)
        }
        KyoMenuItem {
            text: panel.menuEntry.isFolder ? qsTr("Rename folder…") : qsTr("Edit bookmark…")
            visible: panel.kind === "bookmarks"
            height: visible ? implicitHeight : 0
            onTriggered: panel.editEntry(panel.menuEntry)
        }
        KyoMenu {
            title: qsTr("Move to folder")
            dark: shell.dark
            reducedMotion: shell.look.reduced_motion
            enabled: panel.kind === "bookmarks"
            KyoMenuItem {
                text: qsTr("Bookmarks root")
                onTriggered: shell.send(panel.menuEntry.isFolder ? {type: "move_bookmark_folder", id: panel.menuEntry.id, parent: null} : {type: "move_bookmark", id: panel.menuEntry.id, folder: null})
            }
            Repeater {
                model: panel.folders
                delegate: KyoMenuItem {
                    required property var modelData
                    text: panel.folderPath(modelData.id)
                    enabled: !panel.menuEntry.isFolder || panel.canMoveFolder(modelData.id)
                    onTriggered: shell.send(panel.menuEntry.isFolder ? {type: "move_bookmark_folder", id: panel.menuEntry.id, parent: modelData.id} : {type: "move_bookmark", id: panel.menuEntry.id, folder: modelData.id})
                }
            }
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: panel.menuEntry.isFolder ? qsTr("Remove folder and keep contents") : panel.kind === "history" ? qsTr("Remove from history") : qsTr("Remove bookmark")
            onTriggered: panel.removeEntry(panel.menuEntry)
        }
    }
    Popup {
        id: openConfirm
        parent: Overlay.overlay
        x: (parent.width - width) / 2
        y: (parent.height - height) / 2
        width: Math.min(380, parent.width - 32)
        padding: 20
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape
        background: Rectangle { radius: 14; color: shell.dark ? "#2b282f" : "#faf9fb"; border.width: 1; border.color: shell.dark ? "#30ffffff" : "#22000000" }
        contentItem: ColumnLayout {
            spacing: 14
            Text {
                text: qsTr("Open %1 tabs?").arg(panel.openCount)
                textFormat: Text.PlainText
                color: shell.ink
                font.family: kyoFontFamily
                font.pixelSize: 17
                font.weight: Font.DemiBold
            }
            RowLayout {
                KyoAction {
                    text: qsTr("Cancel")
                    dark: shell.dark
                    reducedMotion: shell.look.reduced_motion
                    onClicked: openConfirm.close()
                }
                KyoAction {
                    text: qsTr("Open tabs")
                    dark: shell.dark
                    reducedMotion: shell.look.reduced_motion
                    onClicked: panel.openFolderNow()
                }
            }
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
                text: panel.editingFolder ? (panel.menuEntry.id ? qsTr("Rename folder") : qsTr("New folder")) : qsTr("Edit bookmark")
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
                    color: shell.dark ? "#303030" : "#f0f0f0"
                    border.width: 1
                    border.color: editTitle.activeFocus ? "#8097b8" : "transparent"
                }
            }
            TextField {
                id: editUrl
                visible: !panel.editingFolder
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
                    color: shell.dark ? "#303030" : "#f0f0f0"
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
                    enabled: panel.editingFolder ? editTitle.text.trim().length > 0 : editUrl.text.trim().length > 0
                    dark: shell.dark
                    onClicked: {
                        if (panel.editingFolder)
                            shell.send(panel.menuEntry.id ? {type: "rename_bookmark_folder", id: panel.menuEntry.id, name: editTitle.text} : {type: "new_bookmark_folder", parent: panel.currentFolder, name: editTitle.text});
                        else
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
                reducedMotion: shell.look.reduced_motion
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
