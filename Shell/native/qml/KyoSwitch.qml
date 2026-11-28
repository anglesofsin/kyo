// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

Switch {
    id: control
    ChromeColors { id: colors; dark: control.dark }
    property bool dark: false
    property bool reducedMotion: false
    padding: 0
    implicitHeight: 32
    indicator: Rectangle {
        x: control.width - width
        y: (control.height - height) / 2
        width: 34
        height: 20
        radius: 10
        color: control.checked ? "#73998a" : control.dark ? "#55595d" : "#d9ddda"
        Behavior on color { ColorAnimation { duration: control.reducedMotion ? 0 : 100 } }
        border.width: control.visualFocus ? 2 : 0
        border.color: colors.focus
        Rectangle {
            width: 16
            height: 16
            radius: 8
            x: control.checked ? 16 : 2
            Behavior on x { NumberAnimation { duration: control.enabled && control.visible && !control.reducedMotion ? 90 : 0 } }
            y: 2
            color: "white"
        }
    }
    contentItem: Text {
        textFormat: Text.PlainText
        text: control.text
        font.family: kyoFontFamily
        font.pixelSize: 12
        color: colors.text
        verticalAlignment: Text.AlignVCenter
        rightPadding: 48
        wrapMode: Text.WordWrap
    }
}
