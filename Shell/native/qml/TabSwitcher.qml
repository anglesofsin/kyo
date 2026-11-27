// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: switcher
    required property var shell
    objectName: "tabSwitcher"
    color: shell.dark ? "#292b2d" : "#fafafa"
    radius: 14
    border.width: 1
    border.color: shell.dark ? "#30ffffff" : "#22000000"
    focus: true
    Component.onCompleted: forceActiveFocus()
    Keys.onReleased: event => {
        if (event.key === Qt.Key_Control) {
            shell.acceptTabSwitch();
            event.accepted = true;
        }
    }
    Keys.onReturnPressed: shell.acceptTabSwitch()
    Keys.onEscapePressed: shell.panel = ""
    Keys.onDownPressed: shell.switcherIndex = (shell.switcherIndex + 1) % Math.max(1, shell.switcherTabs.length)
    Keys.onUpPressed: shell.switcherIndex = (shell.switcherIndex - 1 + shell.switcherTabs.length) % Math.max(1, shell.switcherTabs.length)
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8
        Text {
            text: qsTr("Switch tabs")
            color: shell.muted
            font.family: kyoFontFamily
            font.pixelSize: 12
        }
        ListView {
            id: tabs
            objectName: "tabSwitcherList"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            reuseItems: true
            model: shell.switcherTabs
            currentIndex: shell.switcherIndex
            onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
            ScrollBar.vertical: ScrollBar {}
            delegate: ItemDelegate {
                id: entry
                required property var modelData
                required property int index
                width: tabs.width
                height: 42
                hoverEnabled: true
                Accessible.name: modelData.title || modelData.url
                background: Rectangle {
                    radius: 7
                    color: entry.index === shell.switcherIndex ? (shell.dark ? "#38434f" : "#dce2ee") : entry.hovered ? (shell.dark ? "#18ffffff" : "#0d000000") : "transparent"
                }
                contentItem: RowLayout {
                    spacing: 10
                    Image {
                        source: backend.icons[String(entry.modelData.id)] ? "image://tab-icons/" + entry.modelData.id + "?" + backend.icons[String(entry.modelData.id)] : "icons/" + (shell.dark ? "dark/" : "") + "globe.svg"
                        sourceSize.width: 16
                        sourceSize.height: 16
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                    }
                    Text {
                        text: entry.modelData.title || entry.modelData.url
                        textFormat: Text.PlainText
                        font.family: kyoFontFamily
                        font.pixelSize: 13
                        color: shell.ink
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
                onClicked: {
                    shell.switcherIndex = index;
                    shell.acceptTabSwitch();
                }
            }
        }
    }
}
