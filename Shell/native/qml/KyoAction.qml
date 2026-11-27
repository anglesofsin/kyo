// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

Button {
    id: action
    focusPolicy: Qt.TabFocus
    property bool dark: false
    property bool reducedMotion: false
    hoverEnabled: true
    property bool destructive: false
    implicitHeight: 32
    implicitWidth: Math.max(80, label.implicitWidth + 24)
    leftPadding: 12
    rightPadding: 12
    contentItem: Text {
        id: label
        text: action.text
        textFormat: Text.PlainText
        font.family: kyoFontFamily
        font.pixelSize: 12
        color: action.destructive ? (action.dark ? "#ffaaa4" : "#a83e36") : action.dark ? "#eeeaf0" : "#353139"
        opacity: action.enabled ? 1 : 0.4
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    background: Rectangle {
        radius: 7
        color: action.down ? (action.dark ? "#514a58" : "#d9d5de") : action.hovered ? (action.dark ? "#443e4b" : "#e4e0e9") : action.dark ? "#37323d" : "#eeebf1"
        Behavior on color { ColorAnimation { duration: action.reducedMotion ? 0 : 100 } }
        border.width: 1
        border.color: action.visualFocus ? "#8097b8" : action.dark ? "#20ffffff" : "#16000000"
    }
}
