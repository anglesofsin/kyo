// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

ToolTip {
    id: hint
    property bool dark: false
    delay: 1000
    timeout: 4000
    padding: 8
    leftPadding: 10
    rightPadding: 10
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    contentItem: Text {
        text: hint.text
        textFormat: Text.PlainText
        font.family: kyoFontFamily
        font.pixelSize: 12
        color: hint.dark ? "#eeeaf0" : "#39343d"
        wrapMode: Text.WordWrap
    }
    background: Rectangle {
        radius: 7
        color: hint.dark ? "#353039" : "#f7f5f8"
        border.width: 1
        border.color: hint.dark ? "#25ffffff" : "#1c000000"
    }
}
