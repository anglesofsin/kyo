// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

Switch {
    id: control
    property bool dark: false
    padding: 0
    implicitHeight: 32
    indicator: Rectangle {
        x: control.width - width
        y: (control.height - height) / 2
        width: 34
        height: 20
        radius: 10
        color: control.checked ? "#73998a" : control.dark ? "#55595d" : "#d9ddda"
        border.width: control.activeFocus ? 2 : 0
        border.color: "#5589d6"
        Rectangle {
            width: 16
            height: 16
            radius: 8
            x: control.checked ? 16 : 2
            y: 2
            color: "white"
        }
    }
    contentItem: Text {
        textFormat: Text.PlainText
        text: control.text
        font.family: kyoFontFamily
        font.pixelSize: 12
        color: control.dark ? "#eeeeef" : "#303635"
        verticalAlignment: Text.AlignVCenter
        rightPadding: 48
        wrapMode: Text.WordWrap
    }
}
