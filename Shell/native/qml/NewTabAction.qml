// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Button {
    id: newTabButton
    required property var shell
    width: parent.width
    implicitHeight: shell.rowHeight
    objectName: "newTabButton"
    text: qsTr("New tab")
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    leftPadding: 9
    rightPadding: (shell.browserState.preferences || {}).show_tab_menu_button === false ? 6 : 34
    topPadding: 0
    bottomPadding: 0
    contentItem: RowLayout {
        spacing: 5
        Image {
            source: "icons/" + (shell.dark ? "dark/" : "") + "plus.png"
            Layout.preferredWidth: 16
            Layout.preferredHeight: 16
            sourceSize.width: 32
            sourceSize.height: 32
            Accessible.ignored: true
        }
        Text {
            textFormat: Text.PlainText
            text: newTabButton.text
            color: shell.sidebarMuted
            font.family: kyoFontFamily
            font.pixelSize: shell.fontSize
            Layout.fillWidth: true
            verticalAlignment: Text.AlignVCenter
        }
    }
    background: Rectangle {
        radius: shell.metrics.rowRadius
        color: newTabButton.down ? shell.metrics.pressedFill : newTabButton.hovered ? shell.metrics.hoverFill : "transparent"
        Behavior on color { ColorAnimation { duration: shell.look.reduced_motion ? 0 : shell.metrics.fast } }
    }
    KyoButton {
        objectName: "tabOverflowButton"
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        visible: (newTabButton.shell.browserState.preferences || {}).show_tab_menu_button !== false
        symbol: "⌄"
        text: qsTr("Open and recently closed tabs")
        dark: newTabButton.shell.dark
        reducedMotion: newTabButton.shell.look.reduced_motion
        size: 22
        onClicked: tabOverflow.popup()
    }
    KyoMenu {
        id: tabOverflow
        objectName: "tabOverflowMenu"
        dark: newTabButton.shell.dark
        reducedMotion: newTabButton.shell.look.reduced_motion
        KyoMenuItem {
            text: qsTr("Search tabs…")
            onTriggered: newTabButton.shell.openCommand()
        }
        KyoMenuSeparator {}
        KyoMenu {
            title: qsTr("Open tabs")
            dark: tabOverflow.dark
            reducedMotion: tabOverflow.reducedMotion
            Repeater {
                model: newTabButton.shell.visibleTabs
                delegate: KyoMenuItem {
                    required property var modelData
                    text: modelData.title || modelData.url
                    onTriggered: newTabButton.shell.send({type: "select_tab", id: modelData.id})
                }
            }
        }
        KyoMenu {
            title: qsTr("Recently closed")
            dark: tabOverflow.dark
            reducedMotion: tabOverflow.reducedMotion
            enabled: (newTabButton.shell.browserState.closed || []).length > 0
            Repeater {
                model: (newTabButton.shell.browserState.closed || []).slice().reverse().slice(0, 15)
                delegate: KyoMenuItem {
                    required property var modelData
                    text: modelData.title || modelData.url
                    onTriggered: newTabButton.shell.send({type: "reopen_tab", id: modelData.id})
                }
            }
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: qsTr("Clear recently closed")
            enabled: (newTabButton.shell.browserState.closed || []).length > 0
            onTriggered: newTabButton.shell.send({type: "clear_recently_closed"})
        }
    }
    onClicked: shell.openNewTabCommand()
}
