import QtQuick
import QtQuick.Controls.Basic
TextField {
    id: control
    property bool dark: false
    implicitHeight: 32
    leftPadding: 10
    rightPadding: 10
    font.family: kyoFontFamily
    font.pixelSize: 12
    color:dark ? "#f1f1f3" : "#303635"
    placeholderTextColor:dark ? "#b6b2be" : "#686572"
    selectionColor:dark ? "#635776" : "#d8cbea"
    background:Rectangle { radius:6; color:control.dark ? "#302f35" : "#ffffff"; border.width:1; border.color:control.activeFocus ? (control.dark ? "#c4b2e0" : "#7a6399") : (control.dark ? "#48464f" : "#d8d5de") }
}
