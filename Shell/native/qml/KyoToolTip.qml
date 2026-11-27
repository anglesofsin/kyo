// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

ToolTip {
    id: hint
    ChromeColors { id: colors; dark: hint.dark }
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
        color: colors.text
        wrapMode: Text.WordWrap
    }
    background: Rectangle {
        radius: 7
        color: colors.panel
        border.width: 1
        border.color: colors.border
    }
}
