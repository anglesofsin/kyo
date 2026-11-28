// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: sidebar
    required property var shell
    property bool floating: false
    readonly property bool toolbarInSidebar: floating || sidebar.shell.look.toolbar_in_sidebar
    readonly property bool hasPins: sidebar.shell.visibleTabs.some(tab => tab.pinned)
    // Tab metadata changes must not recreate the footer buttons under the pointer.
    property var spaceRecords: []
    property string spaceSignature: ""
    function refreshSpaceRecords() {
        const records = (sidebar.shell.browserState.spaces || []).map(space => ({id: space.id, name: space.name, symbol: space.symbol}));
        const signature = JSON.stringify(records);
        if (signature !== spaceSignature) {
            spaceSignature = signature;
            spaceRecords = records;
        }
    }
    Component.onCompleted: refreshSpaceRecords()
    Connections {
        target: sidebar.shell
        function onBrowserStateChanged() { sidebar.refreshSpaceRecords(); }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: sidebar.shell.openBrowserMenu()
    }
    Component {
        id: newTabAction
        NewTabAction { shell: sidebar.shell }
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: sidebar.shell.metrics.rowGap
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 41
            spacing: 5
            Layout.leftMargin: sidebar.width < 220 ? 6 : 12
            Layout.rightMargin: 1
            WindowControls {
                visible: !sidebar.shell.sidebarOnRight
                shell: sidebar.shell
            }
            Item {
                Layout.fillWidth: true
                visible: !sidebar.toolbarInSidebar
            }
            KyoButton {
                reducedMotion: sidebar.shell.look.reduced_motion
                symbol: "◧"
                iconMirrored: sidebar.shell.sidebarOnRight
                text: qsTr("Toggle sidebar")
                dark: sidebar.shell.dark
                visible: sidebar.toolbarInSidebar && !backend.preview
                onClicked: sidebar.shell.send({
                    type: "toggle_sidebar"
                })
            }
            KyoButton {
                reducedMotion: sidebar.shell.look.reduced_motion
                symbol: "‹"
                text: qsTr("Back")
                enabled: backend.canGoBack
                dark: sidebar.shell.dark
                visible: sidebar.toolbarInSidebar
                onClicked: sidebar.shell.nativeAction("back")
            }
            KyoButton {
                reducedMotion: sidebar.shell.look.reduced_motion
                symbol: "›"
                text: qsTr("Forward")
                enabled: backend.canGoForward
                dark: sidebar.shell.dark
                visible: sidebar.toolbarInSidebar && sidebar.width >= 240
                onClicked: sidebar.shell.nativeAction("forward")
            }
            KyoButton {
                reducedMotion: sidebar.shell.look.reduced_motion
                symbol: sidebar.shell.activeTab && sidebar.shell.activeTab.loading ? "×" : "↻"
                text: qsTr("Reload")
                dark: sidebar.shell.dark
                visible: sidebar.toolbarInSidebar
                onClicked: sidebar.shell.nativeAction(sidebar.shell.activeTab && sidebar.shell.activeTab.loading ? "stop" : "reload")
            }
        }
        Button {
            visible: sidebar.toolbarInSidebar
            Layout.fillWidth: true
            Layout.topMargin: -4.5
            implicitHeight: 34
            leftPadding: 10
            rightPadding: 10
            Accessible.name: qsTr("Search or enter address")
            background: Rectangle {
                radius: 9
                color: sidebar.shell.dark ? "#16ffffff" : "#65ffffff"
                border.width: 1
                border.color: sidebar.shell.dark ? "#20ffffff" : "#90ffffff"
            }
            contentItem: Text {
                textFormat: Text.PlainText
                text: sidebar.shell.newTab ? qsTr("Search or enter address") : sidebar.shell.displayAddress
                color: sidebar.shell.sidebarInk
                font.family: kyoFontFamily
                font.pixelSize: sidebar.shell.fontSize
                font.weight: Font.Medium
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
            onClicked: sidebar.shell.openCommand()
        }
        Flow {
            visible: sidebar.hasPins
            Layout.fillWidth: true
            Layout.topMargin: 1
            spacing: 6
            Repeater {
                model: sidebar.shell.visibleTabs.filter(t => t.pinned)
                delegate: Button {
                    id: pinnedButton
                    required property var modelData
                    focusPolicy: Qt.TabFocus
                    implicitWidth: (sidebar.width - 24) / 3
                    implicitHeight: 41
                    Accessible.name: modelData.title
                    text: modelData.title.slice(0, 1).toUpperCase()
                    font.family: kyoFontFamily
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    contentItem: Item {
                        Image {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            sourceSize.width: 32
                            sourceSize.height: 32
                            visible: !!backend.icons[String(modelData.id)]
                            source: visible ? "image://tab-icons/" + modelData.id + "?v=" + backend.icons[String(modelData.id)] : ""
                            fillMode: Image.PreserveAspectFit
                        }
                        Text {
                            anchors.fill: parent
                            visible: !backend.icons[String(modelData.id)]
                            textFormat: Text.PlainText
                            text: modelData.title.slice(0, 1).toUpperCase()
                            color: sidebar.shell.sidebarInk
                            font.family: kyoFontFamily
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    background: Rectangle {
                        radius: 10
                        color: pinnedButton.down ? sidebar.shell.metrics.pressedFill : sidebar.shell.browserState.active_tab === pinnedButton.modelData.id ? sidebar.shell.metrics.selectedFill : pinnedButton.hovered ? sidebar.shell.metrics.hoverFill : sidebar.shell.metrics.pinFill
                        border.color: sidebar.shell.browserState.active_tab === pinnedButton.modelData.id ? sidebar.shell.metrics.selectedBorder : sidebar.shell.metrics.pinStroke
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: sidebar.shell.look.reduced_motion ? 0 : sidebar.shell.metrics.fast } }
                    }
                    KyoToolTip {
                        parent: pinnedButton
                        dark: sidebar.shell.dark
                        text: pinnedButton.modelData.title
                        visible: pinnedButton.hovered
                    }
                    onClicked: sidebar.shell.send({
                        type: "select_tab",
                        id: modelData.id
                    })
                    onPressAndHold: sidebar.shell.send({
                        type: "pin",
                        id: modelData.id
                    })
                }
            }
        }
        Button {
            id: spaceHeader
            objectName: "spaceHeader"
            Layout.fillWidth: true
            implicitHeight: 29
            padding: 7
            hoverEnabled: true
            Accessible.name: qsTr("Space options for %1").arg(sidebar.shell.space ? sidebar.shell.space.name : "")
            contentItem: RowLayout {
                spacing: 8
                Image {
                    source: "icons/" + (sidebar.shell.dark ? "dark/" : "") + (sidebar.shell.space ? sidebar.shell.space.symbol : "circle") + ".png"
                    sourceSize.width: 28
                    sourceSize.height: 28
                    Layout.preferredWidth: 14
                    Layout.preferredHeight: 14
                }
                Text {
                    text: sidebar.shell.space ? sidebar.shell.space.name : ""
                    textFormat: Text.PlainText
                    color: sidebar.shell.sidebarInk
                    font.family: kyoFontFamily
                    font.pixelSize: sidebar.shell.fontSize - 1
                    font.weight: Font.Medium
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }
            background: Rectangle {
                radius: 7
                color: spaceHeader.down ? (sidebar.shell.dark ? "#24ffffff" : "#18000000") : spaceHeader.hovered ? (sidebar.shell.dark ? "#10ffffff" : "#08000000") : "transparent"
            }
            onClicked: spaceMenu.popup()
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 5
            spacing: 6
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: sidebar.shell.dark ? "#25ffffff" : "#20000000"
            }
            Button {
                id: clearButton
                objectName: "clearSpaceTabsButton"
                text: qsTr("Clear")
                enabled: sidebar.shell.visibleTabs.some(tab => !tab.pinned && tab.url !== "about:newtab")
                hoverEnabled: true
                implicitHeight: 22
                leftPadding: 3
                rightPadding: 3
                Accessible.name: qsTr("Close unpinned tabs in this space")
                contentItem: Text {
                    text: clearButton.text
                    font.family: kyoFontFamily
                    font.pixelSize: 10 * sidebar.shell.uiScale
                    color: clearButton.down || clearButton.hovered || clearButton.visualFocus ? sidebar.shell.sidebarInk : sidebar.shell.sidebarMuted
                    opacity: clearButton.enabled ? 1 : 0.45
                    verticalAlignment: Text.AlignVCenter
                }
                background: Item {}
                onClicked: sidebar.shell.send({type: "clear_space_tabs"})
            }
        }
        Loader {
            Layout.fillWidth: true
            Layout.preferredHeight: active ? sidebar.shell.rowHeight : 0
            active: !!sidebar.shell.browserState.preferences && sidebar.shell.browserState.preferences.new_tab_button_position === "top"
            sourceComponent: newTabAction
        }
        ScrollView {
            id: tabScroller
            Layout.minimumHeight: 0
            Layout.preferredHeight: 0
            Layout.fillWidth: true
            Layout.topMargin: !sidebar.toolbarInSidebar && !sidebar.hasPins ? 1 : 0
            Layout.fillHeight: true
            clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            Column {
                width: sidebar.width - 12
                spacing: 3
                Repeater {
                    model: sidebar.shell.groupRows
                    delegate: Column {
                        id: folder
                        spacing: 3
                        required property var modelData
                        visible: !modelData.ancestorHidden
                        x: Math.min(modelData.depth, 6) * 10
                        width: parent.width - x
                        Button {
                            id: folderButton
                            property var folderInfo: folder.modelData
                            Component.onCompleted: sidebar.shell.registerFolderDropZone(folderButton)
                            Component.onDestruction: if (shell)
                                sidebar.shell.unregisterFolderDropZone(folderButton)
                            objectName: "folderButton-" + folder.modelData.id
                            width: parent.width
                            implicitHeight: 32
                            text: folder.modelData.name
                            contentItem: RowLayout {
                                spacing: 6
                                Image {
                                    source: folder.modelData.collapsed ? "icons/chevron-right.svg" : "icons/chevron-down.svg"
                                    sourceSize.width: 12
                                    sourceSize.height: 12
                                    Layout.preferredWidth: 12
                                    Layout.preferredHeight: 12
                                }
                                Image {
                                    source: "icons/folder.svg"
                                    sourceSize.width: 14
                                    sourceSize.height: 14
                                    Layout.preferredWidth: 14
                                    Layout.preferredHeight: 14
                                }
                                Text {
                                    textFormat: Text.PlainText
                                    text: folder.modelData.name
                                    color: sidebar.shell.sidebarMuted
                                    font.family: kyoFontFamily
                                    font.pixelSize: sidebar.shell.fontSize
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                            }
                            background: Rectangle {
                                color: folderButton.hovered ? (sidebar.shell.dark ? "#16ffffff" : "#10000000") : "transparent"
                                radius: 7
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 7
                                    color: folder.modelData.color || "transparent"
                                    opacity: 0.14
                                }
                            }
                            onPressAndHold: folderMenu.popup()
                            TapHandler {
                                acceptedButtons: Qt.RightButton
                                onTapped: folderMenu.popup()
                            }
                            onClicked: sidebar.shell.send({
                                type: "toggle_folder",
                                id: folder.modelData.id
                            })
                        }
                        KyoMenu {
                            reducedMotion: sidebar.shell.look.reduced_motion
                            id: folderMenu
                            // Qt may query a submenu's palette while its Repeater
                            // creation context is being torn down after a move.
                            dark: typeof sidebar !== "undefined" && sidebar && sidebar.shell ? sidebar.shell.dark : false
                            KyoMenuItem {
                                text: qsTr("Rename folder…")
                                onTriggered: sidebar.shell.askName("rename_folder", folder.modelData.id, folder.modelData.name)
                            }
                            KyoMenuItem {
                                text: qsTr("New subgroup…")
                                onTriggered: sidebar.shell.askName("subfolder", folder.modelData.id)
                            }
                            KyoMenu {
                                title: qsTr("Move group into")
                                dark: sidebar.shell.dark
                                reducedMotion: sidebar.shell.look.reduced_motion
                                KyoMenuItem {
                                    text: qsTr("Space root")
                                    onTriggered: sidebar.shell.send({type: "move_folder_parent", id: folder.modelData.id, parent: null})
                                }
                                Repeater {
                                    model: sidebar.shell.groupRows
                                    delegate: KyoMenuItem {
                                        required property var modelData
                                        text: modelData.name
                                        enabled: sidebar.shell.canReparentGroup(folder.modelData.id, modelData.id)
                                        onTriggered: sidebar.shell.send({type: "move_folder_parent", id: folder.modelData.id, parent: modelData.id})
                                    }
                                }
                            }
                            KyoMenu {
                                title: qsTr("Group color")
                                dark: sidebar.shell.dark
                                reducedMotion: sidebar.shell.look.reduced_motion
                                Repeater {
                                    model: [{name: qsTr("Default"), color: null}, {name: qsTr("Blue"), color: "#7096c2"}, {name: qsTr("Green"), color: "#7ba78d"}, {name: qsTr("Rose"), color: "#bf879c"}, {name: qsTr("Amber"), color: "#b99b67"}]
                                    delegate: KyoMenuItem {
                                        required property var modelData
                                        text: modelData.name
                                        onTriggered: sidebar.shell.send({type: "folder_color", id: folder.modelData.id, color: modelData.color})
                                    }
                                }
                            }
                            KyoMenuItem {
                                text: qsTr("Remove folder and keep tabs")
                                onTriggered: sidebar.shell.send({
                                    type: "delete_folder",
                                    id: folder.modelData.id
                                })
                            }
                        }
                        StableTabList {
                            width: folder.width - 8
                            shell: sidebar.shell
                            tabs: folder.modelData.collapsed ? [] : sidebar.shell.visibleTabs.filter(t => t.folder === folder.modelData.id && !t.pinned)
                        }
                    }
                }
                StableTabList {
                    width: parent.width
                    shell: sidebar.shell
                    tabs: sidebar.shell.visibleTabs.filter(t => !t.pinned && !t.folder)
                }
                Loader {
                    width: parent.width
                    height: active ? sidebar.shell.rowHeight : 0
                    active: !sidebar.shell.browserState.preferences || (sidebar.shell.browserState.preferences.new_tab_button_position || "bottom") !== "top"
                    sourceComponent: newTabAction
                }
            }
        }
        SidebarPlayer {
            shell: sidebar.shell
            Layout.fillWidth: true
            visible: Object.keys(backend.nowPlaying).length > 0
            Layout.preferredHeight: visible ? implicitHeight : 0
        }
        RowLayout {
            objectName: "sidebarFooter"
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            Layout.minimumHeight: 30
            Layout.maximumHeight: 30
            Layout.fillHeight: false
            spacing: 4
            KyoButton {
                objectName: "sidebarHomeButton"
                symbol: "home"
                text: qsTr("Home")
                hintEnabled: false
                dark: sidebar.shell.dark
                reducedMotion: sidebar.shell.look.reduced_motion
                size: 28
                onClicked: sidebar.shell.send({type: "new_tab"})
                Keys.onMenuPressed: sidebar.shell.openBrowserMenu()
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Flickable {
                    id: spaceStrip
                    readonly property int activeIndex: (sidebar.shell.browserState.spaces || []).findIndex(space => space.id === sidebar.shell.browserState.active_space)
                    function keepActiveVisible() {
                        const left = activeIndex * 32;
                        if (left < contentX) contentX = left;
                        else if (left + 28 > contentX + width) contentX = left + 28 - width;
                        contentX = Math.max(0, Math.min(contentX, Math.max(0, contentWidth - width)));
                    }
                    onActiveIndexChanged: Qt.callLater(keepActiveVisible)
                    onWidthChanged: Qt.callLater(keepActiveVisible)
                    onContentWidthChanged: Qt.callLater(keepActiveVisible)
                    anchors.centerIn: parent
                    width: Math.min(parent.width, spaceIcons.width)
                    height: 28
                    contentWidth: spaceIcons.width
                    contentHeight: 28
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.HorizontalFlick
                    clip: true
                    WheelHandler {
                        target: null
                        onWheel: event => {
                            const delta = event.pixelDelta.x || event.pixelDelta.y || event.angleDelta.x / 3 || event.angleDelta.y / 3;
                            if (spaceStrip.contentWidth > spaceStrip.width) {
                                spaceStrip.contentX = Math.max(0, Math.min(spaceStrip.contentWidth - spaceStrip.width, spaceStrip.contentX - delta));
                                event.accepted = true;
                            }
                        }
                    }
                    Row {
                        id: spaceIcons
                        spacing: 4
                        Repeater {
                            model: sidebar.spaceRecords
                            delegate: KyoButton {
                                required property var modelData
                                objectName: "spaceSwitch-" + modelData.id
                                symbol: modelData.symbol
                                text: modelData.name
                                hintEnabled: false
                                size: 28
                                dark: sidebar.shell.dark
                                reducedMotion: sidebar.shell.look.reduced_motion
                                selected: sidebar.shell.browserState.active_space === modelData.id
                                Accessible.selected: selected
                                onClicked: sidebar.shell.send({type: "select_space", id: modelData.id})
                                TapHandler {
                                    acceptedButtons: Qt.RightButton
                                    onTapped: {
                                        sidebar.shell.send({type: "select_space", id: modelData.id});
                                        spaceMenu.popup();
                                    }
                                }
                            }
                        }
                    }
                }
            }
            KyoButton {
                objectName: "addSpaceButton"
                symbol: "+"
                text: qsTr("New space")
                dark: sidebar.shell.dark
                reducedMotion: sidebar.shell.look.reduced_motion
                size: 28
                onClicked: sidebar.shell.askName("space")
            }
        }
    }
    KyoMenu {
        reducedMotion: sidebar.shell.look.reduced_motion
        id: spaceMenu
        KyoMenuItem {
            text: qsTr("Browser menu…")
            onTriggered: sidebar.shell.openBrowserMenu()
        }
        dark: sidebar.shell.dark
        KyoMenuItem {
            text: qsTr("New space…")
            onTriggered: sidebar.shell.askName("space")
        }
        KyoMenuItem {
            text: qsTr("Rename space…")
            onTriggered: sidebar.shell.askName("rename")
        }
        KyoMenuItem {
            text: qsTr("New folder…")
            onTriggered: sidebar.shell.askName("folder")
        }
        KyoMenuItem {
            text: qsTr("Customize this space…")
            onTriggered: sidebar.shell.panel = "appearance"
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: qsTr("Reopen closed tab")
            enabled: (sidebar.shell.browserState.closed || []).length > 0
            onTriggered: sidebar.shell.send({
                type: "reopen"
            })
        }
        KyoMenuItem {
            text: qsTr("Clean inactive tabs")
            onTriggered: sidebar.shell.send({
                type: "clean_tabs",
                before: Math.floor(Date.now() / 1000) - 86400
            })
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: qsTr("Remove space and keep its tabs")
            enabled: (sidebar.shell.browserState.spaces || []).length > 1
            onTriggered: sidebar.shell.send({
                type: "delete_space",
                id: sidebar.shell.browserState.active_space
            })
        }
    }
}
