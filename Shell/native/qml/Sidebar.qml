// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: sidebar
    required property var shell
    readonly property bool hasPins: shell.visibleTabs.some(tab => tab.pinned)
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 41
            spacing: 5
            Layout.leftMargin: 12
            Layout.rightMargin: 1
            WindowControls {
                shell: sidebar.shell
            }
            Item {
                Layout.fillWidth: true
                visible: !shell.look.toolbar_in_sidebar
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                symbol: "◧"
                text: qsTr("Toggle sidebar")
                dark: shell.dark
                visible: shell.look.toolbar_in_sidebar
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
                visible: shell.look.toolbar_in_sidebar
                onClicked: shell.nativeAction("back")
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                symbol: shell.activeTab && shell.activeTab.loading ? "×" : "↻"
                text: qsTr("Reload")
                dark: shell.dark
                visible: shell.look.toolbar_in_sidebar
                onClicked: shell.nativeAction(shell.activeTab && shell.activeTab.loading ? "stop" : "reload")
            }
        }
        Button {
            visible: shell.look.toolbar_in_sidebar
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
                color: shell.ink
                font.family: kyoFontFamily
                font.pixelSize: 13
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
                            color: shell.ink
                            font.family: kyoFontFamily
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    background: Rectangle {
                        radius: 10
                        color: shell.dark ? "#16ffffff" : "#60ffffff"
                        border.color: shell.browserState.active_tab === parent.modelData.id ? "#609093a0" : "#20ffffff"
                        border.width: 1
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
        ScrollView {
            Layout.fillWidth: true
            Layout.topMargin: !shell.look.toolbar_in_sidebar && !sidebar.hasPins ? 1 : 0
            Layout.fillHeight: true
            clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            Column {
                width: sidebar.width - 12
                spacing: 3
                Repeater {
                    model: (shell.browserState.folders || []).filter(f => f.space === shell.browserState.active_space)
                    delegate: Column {
                        id: folder
                        spacing: 3
                        required property var modelData
                        width: parent.width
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
                                    color: shell.muted
                                    font.family: kyoFontFamily
                                    font.pixelSize: shell.fontSize
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                            }
                            background: Rectangle {
                                color: parent.hovered ? "#10000000" : "transparent"
                                radius: 7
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
                Button {
                    id: newTabButton
                    width: parent.width
                    implicitHeight: shell.rowHeight
                    objectName: "newTabButton"
                    text: qsTr("New tab")
                    leftPadding: 9
                    rightPadding: 6
                    topPadding: 0
                    bottomPadding: 0
                    contentItem: RowLayout {
                        spacing: 5
                        Image {
                            source: "icons/" + (shell.dark ? "dark/" : "") + "plus.svg"
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            sourceSize.width: 32
                            sourceSize.height: 32
                            Accessible.ignored: true
                        }
                        Text {
                            textFormat: Text.PlainText
                            text: newTabButton.text
                            color: shell.muted
                            font.family: kyoFontFamily
                            font.pixelSize: shell.fontSize
                            Layout.fillWidth: true
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    background: Rectangle {
                        radius: 8
                        color: parent.hovered ? "#10000000" : "transparent"
                    }
                    onClicked: shell.send({
                        type: "new_tab"
                    })
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            KyoCombo {
                id: spaces
                dark: shell.dark
                Layout.fillWidth: true
                model: shell.browserState.spaces || []
                textRole: "name"
                valueRole: "id"
                currentIndex: Math.max(0, (shell.browserState.spaces || []).findIndex(s => s.id === shell.browserState.active_space))
                onActivated: shell.send({
                    type: "select_space",
                    id: currentValue
                })
                font.family: kyoFontFamily
                font.pixelSize: 12
                font.weight: Font.DemiBold
                background: Rectangle {
                    color: "transparent"
                    radius: 7
                }
                contentItem: Text {
                    textFormat: Text.PlainText
                    text: spaces.displayText
                    color: shell.ink
                    verticalAlignment: Text.AlignVCenter
                    leftPadding: 5
                    font: spaces.font
                    elide: Text.ElideRight
                }
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                symbol: "···"
                text: qsTr("Space options")
                dark: shell.dark
                onClicked: spaceMenu.popup()
            }
        }
        RowLayout {
            Layout.fillWidth: true
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                symbol: "↓"
                text: qsTr("Downloads")
                dark: shell.dark
                onClicked: shell.nativeAction("downloads")
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                symbol: "◷"
                text: qsTr("History")
                dark: shell.dark
                onClicked: shell.nativeAction("history")
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                symbol: "☆"
                text: qsTr("Bookmarks")
                dark: shell.dark
                onClicked: shell.nativeAction("bookmarks")
            }
            Item {
                Layout.fillWidth: true
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                objectName: "customizeButton"
                symbol: "⚙"
                text: qsTr("Customize Kyo")
                dark: shell.dark
                onClicked: shell.panel = "appearance"
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Repeater {
                model: shell.browserState.spaces || []
                delegate: KyoButton {
     reducedMotion: shell.look.reduced_motion
                    required property var modelData
                    symbol: modelData.symbol
                    text: modelData.name
                    size: 24
                    dark: shell.dark
                    selected: shell.browserState.active_space === modelData.id
                    onClicked: shell.send({
                        type: "select_space",
                        id: modelData.id
                    })
                }
            }
            Item {
                Layout.fillWidth: true
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                symbol: "+"
                text: qsTr("New space")
                dark: shell.dark
                size: 24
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
