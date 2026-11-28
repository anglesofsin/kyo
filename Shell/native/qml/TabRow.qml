// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: row
    required property var tab
    required property var shell
    objectName: "tabRow-" + tab.id
    readonly property var iconRevision: backend.icons[String(tab.id)] || 0
    readonly property string selectionStyle: (shell.browserState.preferences || {}).selected_tab_glow || "full"
    readonly property bool selected: shell.selectedTabIds.includes(tab.id)
    readonly property var audio: backend.tabAudio[String(tab.id)] || ({playing: false, muted: tab.muted})
    property bool active: shell.browserState.active_tab === tab.id
    implicitHeight: shell.rowHeight
    HoverHandler { id: rowHover }
    Component.onCompleted: {
        shell.registerRow(row);
    }
    Component.onDestruction: if (shell) shell.unregisterRow(row)
    Rectangle {
        anchors.fill: parent
        radius: shell.metrics.rowRadius
        color: hit.pressed ? shell.metrics.pressedFill : row.active ? (row.selectionStyle === "off" ? "transparent" : row.selectionStyle === "soft" ? Qt.rgba(shell.metrics.selectedFill.r, shell.metrics.selectedFill.g, shell.metrics.selectedFill.b, shell.metrics.selectedFill.a * 0.65) : shell.metrics.selectedFill) : rowHover.hovered ? shell.metrics.hoverFill : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: shell.look.reduced_motion ? 0 : shell.metrics.fast
            }
        }
        border.width: row.activeFocus ? 2 : row.active || row.selected ? 1 : 0
        border.color: row.activeFocus || row.selected ? "#809fbb" : shell.metrics.selectedBorder
    }
    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        property point pressPosition: Qt.point(0, 0)
        onPressed: mouse => pressPosition = Qt.point(mouse.x, mouse.y)
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                menu.popup();
            else if (mouse.button === Qt.MiddleButton)
                shell.send({
                    type: "request_close",
                    id: row.tab.id
                });
            else
                shell.clickTab(row.tab.id, mouse.modifiers);
        }
        drag.target: dragHandle
        onReleased: mouse => {
            let distance = Math.abs(mouse.x - pressPosition.x) + Math.abs(mouse.y - pressPosition.y);
            if (mouse.button === Qt.LeftButton && distance >= 12) {
                // Use the pointer position: Qt's drag target starts moving only
                // after its threshold, and can lag behind the actual drop point.
                let p = hit.mapToItem(shell, mouse.x, mouse.y);
                shell.dropTab(row.tab.id, p.x, p.y);
            }
            dragHandle.x = 0;
            dragHandle.y = 0;
        }
    }
    Item {
        id: dragHandle
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 9
        anchors.rightMargin: 6
        spacing: 5
        Image {
            objectName: "tabIcon-" + row.tab.id
            source: row.iconRevision && !row.tab.loading ? "image://tab-icons/" + row.tab.id + "?v=" + row.iconRevision : "icons/" + (shell.dark ? "dark/" : "") + (row.tab.loading ? "rotate-cw" : "globe") + ".svg"
            opacity: row.tab.sleeping && (shell.browserState.preferences || {}).fade_unloaded_tabs !== false ? 0.6 : 1
            sourceSize.width: 32
            sourceSize.height: 32
            Layout.preferredWidth: 16
            Layout.preferredHeight: 16
            fillMode: Image.PreserveAspectFit
            Accessible.ignored: true
        }
        Text {
            textFormat: Text.PlainText
            objectName: "tabTitle-" + row.tab.id
            text: row.tab.title || qsTr("New Tab")
            color: row.active ? shell.metrics.selectedText : shell.sidebarInk
            opacity: row.tab.sleeping && (shell.browserState.preferences || {}).fade_unloaded_tabs !== false ? 0.6 : 1
            font.family: kyoFontFamily
            font.pixelSize: shell.fontSize
            font.strikeout: row.tab.sleeping && !!(shell.browserState.preferences || {}).strike_sleeping_tabs
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        KyoButton {
            reducedMotion: shell.look.reduced_motion
            symbol: row.audio.muted ? "♪" : "volume"
            text: row.audio.muted ? qsTr("Unmute tab") : qsTr("Mute tab")
            dark: shell.dark
            size: shell.metrics.closeSlot
            visible: !!row.audio.playing || !!row.audio.muted
            onClicked: shell.send({type: "mute", id: row.tab.id})
        }
        KyoButton {
            reducedMotion: shell.look.reduced_motion
            symbol: "×"
            text: qsTr("Close tab")
            dark: shell.dark
            size: shell.metrics.closeSlot
            objectName: "tabClose-" + row.tab.id
            // Reserve the close slot at rest so hovering does not reflow the title.
            opacity: rowHover.hovered || row.activeFocus ? 1 : 0
            enabled: opacity > 0
            focusPolicy: enabled ? Qt.TabFocus : Qt.NoFocus
            Accessible.ignored: !enabled
            Behavior on opacity { NumberAnimation { duration: shell.look.reduced_motion ? 0 : shell.metrics.fast } }
            onClicked: shell.send({
                type: "request_close",
                id: row.tab.id
            })
        }
    }
    KyoMenu {
        reducedMotion: shell.look.reduced_motion
        id: menu
        dark: shell.dark
        KyoMenuItem {
            text: row.tab.pinned ? qsTr("Unpin tab") : qsTr("Pin tab")
            onTriggered: shell.send({
                type: "pin",
                id: row.tab.id
            })
        }
        KyoMenuItem {
            text: qsTr("Return to pinned address")
            visible: row.tab.pinned
            height: visible ? implicitHeight : 0
            enabled: !!row.tab.pinned_url && row.tab.pinned_url !== row.tab.url
            onTriggered: shell.send({type: "reset_pinned", id: row.tab.id})
        }
        KyoMenuItem {
            text: qsTr("Use current address as pinned home")
            visible: row.tab.pinned
            height: visible ? implicitHeight : 0
            onTriggered: shell.send({type: "update_pinned_home", id: row.tab.id})
        }
        KyoMenuItem {
            visible: shell.selectedTabIds.length > 0
            height: visible ? implicitHeight : 0
            text: qsTr("Close %1 selected tabs").arg(shell.selectedTabIds.length)
            onTriggered: shell.send({type: "close_tabs", ids: shell.selectedTabIds})
        }
        KyoMenuItem {
            visible: shell.selectedTabIds.length > 0
            height: visible ? implicitHeight : 0
            text: qsTr("Sleep selected inactive tabs")
            onTriggered: shell.send({type: "sleep_tabs", ids: shell.selectedTabIds})
        }
        KyoMenu {
            title: qsTr("Move selected tabs to space")
            enabled: shell.selectedTabIds.length > 0
            dark: shell.dark
            reducedMotion: shell.look.reduced_motion
            Repeater {
                model: shell.browserState.spaces || []
                delegate: KyoMenuItem {
                    required property var modelData
                    text: modelData.name
                    onTriggered: shell.send({type: "move_tabs", ids: shell.selectedTabIds, space: modelData.id, folder: null})
                }
            }
        }
        KyoMenuItem {
            text: row.tab.sleeping ? qsTr("Wake tab") : qsTr("Put tab to sleep")
            enabled: row.tab.sleeping || (!row.active && !row.tab.pinned && !row.tab.loading)
            onTriggered: shell.send({type: row.tab.sleeping ? "select_tab" : "request_sleep", id: row.tab.id})
        }
        KyoMenuItem {
            text: qsTr("Preview page")
            enabled: /^https?:/.test(row.tab.url)
            onTriggered: shell.send({type: "peek", input: row.tab.url})
        }
        KyoMenuItem {
            text: qsTr("Move to new window")
            onTriggered: shell.send({type: "detach_tab", id: row.tab.id})
        }
        KyoMenuItem {
            text: qsTr("Duplicate tab")
            onTriggered: shell.send({
                type: "duplicate",
                id: row.tab.id
            })
        }
        KyoMenuItem {
            text: row.tab.muted ? qsTr("Unmute tab") : qsTr("Mute tab")
            onTriggered: shell.send({
                type: "mute",
                id: row.tab.id
            })
        }
        KyoMenuItem {
            text: qsTr("Split beside current tab")
            enabled: !row.active && row.tab.url !== "about:newtab" && shell.activeUrl !== "about:newtab"
            onTriggered: shell.send({
                type: "split",
                id: row.tab.id
            })
        }
        KyoMenuItem {
            text: qsTr("Split below current tab")
            enabled: !row.active && row.tab.url !== "about:newtab" && shell.activeUrl !== "about:newtab"
            onTriggered: shell.send({
                type: "split",
                id: row.tab.id,
                vertical: true
            })
        }
        KyoMenuSeparator {}
        KyoMenu {
            reducedMotion: shell.look.reduced_motion
            dark: shell.dark
            title: qsTr("Move to space")
            Repeater {
                model: shell.browserState.spaces || []
                delegate: KyoMenuItem {
                    required property var modelData
                    text: modelData.name
                    onTriggered: shell.send({
                        type: "move_tab",
                        id: row.tab.id,
                        space: modelData.id
                    })
                }
            }
        }
        KyoMenu {
            reducedMotion: shell.look.reduced_motion
            dark: shell.dark
            title: qsTr("Move to folder")
            KyoMenuItem {
                text: qsTr("No folder")
                onTriggered: shell.send({
                    type: "move_tab",
                    id: row.tab.id,
                    space: row.tab.space,
                    folder: null
                })
            }
            Repeater {
                model: (shell.browserState.folders || []).filter(f => f.space === row.tab.space)
                delegate: KyoMenuItem {
                    required property var modelData
                    text: modelData.name
                    onTriggered: shell.send({
                        type: "move_tab",
                        id: row.tab.id,
                        space: row.tab.space,
                        folder: modelData.id
                    })
                }
            }
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: qsTr("Close other tabs")
            onTriggered: shell.send({type: "close_others", id: row.tab.id})
        }
        KyoMenuItem {
            text: qsTr("Close tabs after this one")
            onTriggered: shell.send({type: "close_others", id: row.tab.id, right_only: true})
        }
        KyoMenuItem {
            text: qsTr("Close tab")
            onTriggered: shell.send({
                type: "request_close",
                id: row.tab.id
            })
        }
    }
    Accessible.role: Accessible.PageTab
    Accessible.name: tab.title
    Accessible.selected: active || selected
    Accessible.onPressAction: shell.send({
        type: "select_tab",
        id: row.tab.id
    })
    activeFocusOnTab: true
    Keys.onSpacePressed: event => shell.clickTab(row.tab.id, event.modifiers | Qt.ControlModifier)
    Keys.onReturnPressed: shell.send({
        type: "select_tab",
        id: row.tab.id
    })
    Keys.onMenuPressed: menu.popup()
    Keys.onDeletePressed: shell.send({
        type: "request_close",
        id: row.tab.id
    })
}
