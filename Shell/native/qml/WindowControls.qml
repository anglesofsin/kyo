// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

RowLayout {
    required property var shell
    spacing: 8
    implicitWidth: 52
    implicitHeight: 28
    Repeater {
        model: ["#ff5f57", "#febc2e", "#28c840"]
        delegate: Button {
            required property string modelData
            required property int index
            implicitWidth: 12
            implicitHeight: 12
            Accessible.name: [qsTr("Close window"), qsTr("Minimize window"), qsTr("Maximize window")][index]
            background: Rectangle {
                radius: 6
                color: parent.modelData
                border.width: 1
                border.color: "#18000000"
            }
            contentItem: Text {
                textFormat: Text.PlainText
                text: parent.hovered ? ["×", "−", "+"][parent.index] : ""
                font.pixelSize: 10
                font.family: "Inter"
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                color: "#66000000"
            }
            onClicked: shell.nativeAction(["close_window", "minimize", "maximize"][index])
        }
    }
}
