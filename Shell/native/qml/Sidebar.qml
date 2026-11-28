// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: sidebar
    required property var shell
    property bool floating: false
    readonly property bool toolbarInSidebar: floating || shell.look.toolbar_in_sidebar
    readonly property bool hasPins: shell.visibleTabs.some(tab => tab.pinned)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: shell.openBrowserMenu()
    }
    Component {
        id: newTabAction
        NewTabAction { shell: sidebar.shell }
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: shell.metrics.rowGap
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 41
            spacing: 5
            Layout.leftMargin: sidebar.width < 220 ? 6 : 12
            Layout.rightMargin: 1
            WindowControls {
                visible: !shell.sidebarOnRight
                shell: sidebar.shell
            }
            Item {
                Layout.fillWidth: true
                visible: !sidebar.toolbarInSidebar
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                symbol: "◧"
                iconMirrored: shell.sidebarOnRight
                text: qsTr("Toggle sidebar")
                dark: shell.dark
                visible: sidebar.toolbarInSidebar && !backend.preview
                onClicked: shell.send({
                    type: "toggle_sidebar"
                })
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                symbol: "‹"
                text: qsTr("Back")
                enabled: backend.canGoBack
                dark: shell.dark
                visible: sidebar.toolbarInSidebar
                onClicked: shell.nativeAction("back")
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                symbol: "›"
                text: qsTr("Forward")
                enabled: backend.canGoForward
                dark: shell.dark
                visible: sidebar.toolbarInSidebar && sidebar.width >= 240
                onClicked: shell.nativeAction("forward")
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                symbol: shell.activeTab && shell.activeTab.loading ? "×" : "↻"
                text: qsTr("Reload")
                dark: shell.dark
                visible: sidebar.toolbarInSidebar
                onClicked: shell.nativeAction(shell.activeTab && shell.activeTab.loading ? "stop" : "reload")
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
                color: shell.dark ? "#16ffffff" : "#65ffffff"
                border.width: 1
                border.color: shell.dark ? "#20ffffff" : "#90ffffff"
            }
            contentItem: Text {
                textFormat: Text.PlainText
                text: shell.newTab ? qsTr("Search or enter address") : shell.displayAddress
                color: shell.sidebarInk
                font.family: kyoFontFamily
                font.pixelSize: shell.fontSize
                font.weight: Font.Medium
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
            onClicked: shell.openCommand()
        }
        Flow {
            visible: sidebar.hasPins
            Layout.fillWidth: true
            Layout.topMargin: 1
            spacing: 6
            Repeater {
                model: shell.visibleTabs.filter(t => t.pinned)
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
                            color: shell.sidebarInk
                            font.family: kyoFontFamily
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    background: Rectangle {
                        radius: 10
                        color: pinnedButton.down ? shell.metrics.pressedFill : shell.browserState.active_tab === pinnedButton.modelData.id ? shell.metrics.selectedFill : pinnedButton.hovered ? shell.metrics.hoverFill : shell.metrics.pinFill
                        border.color: shell.browserState.active_tab === pinnedButton.modelData.id ? shell.metrics.selectedBorder : shell.metrics.pinStroke
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: shell.look.reduced_motion ? 0 : shell.metrics.fast } }
                    }
                    KyoToolTip {
                        parent: pinnedButton
                        dark: shell.dark
                        text: pinnedButton.modelData.title
                        visible: pinnedButton.hovered
                    }
                    onClicked: shell.send({
                        type: "select_tab",
                        id: modelData.id
                    })
                    onPressAndHold: shell.send({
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
            Accessible.name: qsTr("Space options for %1").arg(shell.space ? shell.space.name : "")
            contentItem: RowLayout {
                spacing: 8
                Image {
                    source: "icons/" + (shell.dark ? "dark/" : "") + (shell.space ? shell.space.symbol : "circle") + ".png"
                    sourceSize.width: 28
                    sourceSize.height: 28
                    Layout.preferredWidth: 14
                    Layout.preferredHeight: 14
                }
                Text {
                    text: shell.space ? shell.space.name : ""
                    textFormat: Text.PlainText
                    color: shell.sidebarInk
                    font.family: kyoFontFamily
                    font.pixelSize: shell.fontSize - 1
                    font.weight: Font.Medium
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }
            background: Rectangle {
                radius: 7
                color: spaceHeader.down ? (shell.dark ? "#24ffffff" : "#18000000") : spaceHeader.hovered ? (shell.dark ? "#10ffffff" : "#08000000") : "transparent"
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
                color: shell.dark ? "#25ffffff" : "#20000000"
            }
            Button {
                id: clearButton
                objectName: "clearSpaceTabsButton"
                text: qsTr("Clear")
                enabled: shell.visibleTabs.some(tab => !tab.pinned && tab.url !== "about:newtab")
                hoverEnabled: true
                implicitHeight: 22
                leftPadding: 3
                rightPadding: 3
                Accessible.name: qsTr("Close unpinned tabs in this space")
                contentItem: Text {
                    text: clearButton.text
                    font.family: kyoFontFamily
                    font.pixelSize: 10 * shell.uiScale
                    color: clearButton.down || clearButton.hovered || clearButton.visualFocus ? shell.sidebarInk : shell.sidebarMuted
                    opacity: clearButton.enabled ? 1 : 0.45
                    verticalAlignment: Text.AlignVCenter
                }
                background: Item {}
                onClicked: shell.send({type: "clear_space_tabs"})
            }
        }
        Loader {
            Layout.fillWidth: true
            Layout.preferredHeight: active ? shell.rowHeight : 0
            active: !!shell.browserState.preferences && shell.browserState.preferences.new_tab_button_position === "top"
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
                    model: shell.groupRows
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
                            Component.onCompleted: shell.registerFolderDropZone(folderButton)
                            Component.onDestruction: if (shell)
                                shell.unregisterFolderDropZone(folderButton)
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
                                    color: shell.sidebarMuted
                                    font.family: kyoFontFamily
                                    font.pixelSize: shell.fontSize
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                            }
                            background: Rectangle {
                                color: folderButton.hovered ? (shell.dark ? "#16ffffff" : "#10000000") : "transparent"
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
                            onClicked: shell.send({
                                type: "toggle_folder",
                                id: folder.modelData.id
                            })
                        }
                        KyoMenu {
                            reducedMotion: shell.look.reduced_motion
                            id: folderMenu
                            dark: shell.dark
                            KyoMenuItem {
                                text: qsTr("Rename folder…")
                                onTriggered: shell.askName("rename_folder", folder.modelData.id, folder.modelData.name)
                            }
                            KyoMenuItem {
                                text: qsTr("New subgroup…")
                                onTriggered: shell.askName("subfolder", folder.modelData.id)
                            }
                            KyoMenu {
                                title: qsTr("Move group into")
                                dark: shell.dark
                                reducedMotion: shell.look.reduced_motion
                                KyoMenuItem {
                                    text: qsTr("Space root")
                                    onTriggered: shell.send({type: "move_folder_parent", id: folder.modelData.id, parent: null})
                                }
                                Repeater {
                                    model: shell.groupRows
                                    delegate: KyoMenuItem {
                                        required property var modelData
                                        text: modelData.name
                                        enabled: shell.canReparentGroup(folder.modelData.id, modelData.id)
                                        onTriggered: shell.send({type: "move_folder_parent", id: folder.modelData.id, parent: modelData.id})
                                    }
                                }
                            }
                            KyoMenu {
                                title: qsTr("Group color")
                                dark: shell.dark
                                reducedMotion: shell.look.reduced_motion
                                Repeater {
                                    model: [{name: qsTr("Default"), color: null}, {name: qsTr("Blue"), color: "#7096c2"}, {name: qsTr("Green"), color: "#7ba78d"}, {name: qsTr("Rose"), color: "#bf879c"}, {name: qsTr("Amber"), color: "#b99b67"}]
                                    delegate: KyoMenuItem {
                                        required property var modelData
                                        text: modelData.name
                                        onTriggered: shell.send({type: "folder_color", id: folder.modelData.id, color: modelData.color})
                                    }
                                }
                            }
                            KyoMenuItem {
                                text: qsTr("Remove folder and keep tabs")
                                onTriggered: shell.send({
                                    type: "delete_folder",
                                    id: folder.modelData.id
                                })
                            }
                        }
                        Repeater {
                            model: folder.modelData.collapsed ? [] : shell.visibleTabs.filter(t => t.folder === folder.modelData.id && !t.pinned)
                            delegate: TabRow {
                                required property var modelData
                                width: parent.width
                                tab: modelData
                                shell: sidebar.shell
                            }
                        }
                    }
                }
                Repeater {
                    model: shell.visibleTabs.filter(t => !t.pinned && !t.folder)
                    delegate: TabRow {
                        required property var modelData
                        width: parent.width
                        tab: modelData
                        shell: sidebar.shell
                    }
                }
                Loader {
                    width: parent.width
                    height: active ? shell.rowHeight : 0
                    active: !shell.browserState.preferences || (shell.browserState.preferences.new_tab_button_position || "bottom") !== "top"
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
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                size: 28
                onClicked: shell.send({type: "new_tab"})
                Keys.onMenuPressed: shell.openBrowserMenu()
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Flickable {
                    id: spaceStrip
                    readonly property int activeIndex: (shell.browserState.spaces || []).findIndex(space => space.id === shell.browserState.active_space)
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
                            model: shell.browserState.spaces || []
                            delegate: KyoButton {
                                required property var modelData
                                objectName: "spaceSwitch-" + modelData.id
                                symbol: modelData.symbol
                                text: modelData.name
                                hintEnabled: false
                                size: 28
                                dark: shell.dark
                                reducedMotion: shell.look.reduced_motion
                                selected: shell.browserState.active_space === modelData.id
                                Accessible.selected: selected
                                onClicked: shell.send({type: "select_space", id: modelData.id})
                                TapHandler {
                                    acceptedButtons: Qt.RightButton
                                    onTapped: {
                                        shell.send({type: "select_space", id: modelData.id});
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
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                size: 28
                onClicked: shell.askName("space")
            }
        }
    }
    KyoMenu {
        reducedMotion: shell.look.reduced_motion
        id: spaceMenu
        KyoMenuItem {
            text: qsTr("Browser menu…")
            onTriggered: shell.openBrowserMenu()
        }
        dark: shell.dark
        KyoMenuItem {
            text: qsTr("New space…")
            onTriggered: shell.askName("space")
        }
        KyoMenuItem {
            text: qsTr("Rename space…")
            onTriggered: shell.askName("rename")
        }
        KyoMenuItem {
            text: qsTr("New folder…")
            onTriggered: shell.askName("folder")
        }
        KyoMenuItem {
            text: qsTr("Customize this space…")
            onTriggered: shell.panel = "appearance"
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: qsTr("Reopen closed tab")
            enabled: (shell.browserState.closed || []).length > 0
            onTriggered: shell.send({
                type: "reopen"
            })
        }
        KyoMenuItem {
            text: qsTr("Clean inactive tabs")
            onTriggered: shell.send({
                type: "clean_tabs",
                before: Math.floor(Date.now() / 1000) - 86400
            })
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: qsTr("Remove space and keep its tabs")
            enabled: (shell.browserState.spaces || []).length > 1
            onTriggered: shell.send({
                type: "delete_space",
                id: shell.browserState.active_space
            })
        }
    }
}
