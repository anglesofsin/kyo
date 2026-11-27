// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

RowLayout {
    id: lights
    objectName: "windowControls"
    readonly property bool groupHovered: groupHover.hovered
    HoverHandler { id: groupHover }
    required property var shell
    spacing: 9
    implicitWidth: 60
    implicitHeight: 28
    Repeater {
        model: ["#ff5f57", "#febc2e", "#28c840"]
        delegate: Button {
            id: windowButton
            required property string modelData
            required property int index
            implicitWidth: 14
            implicitHeight: 14
            padding: 0
            Accessible.name: [qsTr("Close window"), qsTr("Minimize window"), qsTr("Maximize window")][index]
            background: Rectangle {
                radius: 7
                color: parent.modelData
                border.width: windowButton.activeFocus ? 2 : 1
                border.color: windowButton.activeFocus ? "#5589d6" : "#18000000"
            }
            contentItem: Item {
                Text {
                    anchors.fill: parent
                    textFormat: Text.PlainText
                    text: (lights.groupHovered || windowButton.activeFocus) && windowButton.index !== 2 ? ["×", "−"][windowButton.index] : ""
                    font.pixelSize: 10
                    font.family: kyoFontFamily
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    color: "#99000000"
                }
                Image {
                    anchors.centerIn: parent
                    width: 8
                    height: 8
                    sourceSize.width: 16
                    sourceSize.height: 16
                    source: "icons/window-maximize.svg"
                    visible: windowButton.index === 2 && (lights.groupHovered || windowButton.activeFocus)
                    opacity: 0.6
                }
            }
            onClicked: shell.nativeAction(["close_window", "minimize", "maximize"][index])
        }
    }
}
