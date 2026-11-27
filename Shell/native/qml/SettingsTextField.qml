// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
TextField {
    id: control
    ChromeColors { id: colors; dark: control.dark }
    property bool dark: false
    implicitHeight: 32
    leftPadding: 10
    rightPadding: 10
    font.family: kyoFontFamily
    font.pixelSize: 12
    color: colors.text
    placeholderTextColor: colors.secondary
    selectionColor: colors.selection
    selectedTextColor: colors.text
    background:Rectangle { radius:6; color: colors.field; border.width:1; border.color: control.activeFocus ? colors.focus : colors.border }
}
