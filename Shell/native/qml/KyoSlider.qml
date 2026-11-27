// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

Slider {
    id: control
    property bool dark: false
    implicitHeight: 28
    padding: 6
    background: Rectangle {
        x: control.leftPadding
        y: control.topPadding + (control.availableHeight - height) / 2
        width: control.availableWidth
        height: 4
        radius: 2
        color: control.dark ? "#55595d" : "#dcdfdd"
        Rectangle {
            width: control.visualPosition * parent.width
            height: parent.height
            radius: 2
            color: control.dark ? "#a1bdb5" : "#7c9b91"
        }
    }
    handle: Rectangle {
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + (control.availableHeight - height) / 2
        width: 17
        height: 17
        radius: 9
        color: control.pressed ? "#f2f5f4" : "white"
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? "#628b7d" : "#c4cbc7"
    }
}
