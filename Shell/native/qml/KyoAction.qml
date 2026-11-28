// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

Button {
    id: action
    ChromeColors { id: colors; dark: action.dark }
    focusPolicy: Qt.TabFocus
    property bool dark: false
    property bool reducedMotion: false
    hoverEnabled: true
    scale: action.down ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: action.reducedMotion ? 0 : 90; easing.type: Easing.OutCubic } }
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
        color: action.destructive ? colors.destructive : colors.text
        opacity: action.enabled ? 1 : 0.4
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    background: Rectangle {
        radius: 7
        color: action.down ? colors.pressed : action.hovered && action.enabled ? colors.hover : colors.surface
        Behavior on color { ColorAnimation { duration: action.reducedMotion ? 0 : 100 } }
        border.width: 1
        border.color: action.visualFocus ? colors.focus : colors.border
    }
}
