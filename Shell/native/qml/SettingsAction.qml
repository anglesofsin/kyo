import QtQuick
import QtQuick.Controls.Basic
Button {
    id: control
    property bool dark: false
    implicitHeight: 30
    leftPadding: 10
    rightPadding: 10
    font.family: kyoFontFamily
    font.pixelSize: 12
    contentItem: Text { textFormat:Text.PlainText; text:control.text; font:control.font; color:control.dark ? "#f1f1f3" : "#303635"; horizontalAlignment:Text.AlignHCenter; verticalAlignment:Text.AlignVCenter; elide:Text.ElideRight }
    background: Rectangle { radius:6; color:control.down ? (control.dark ? "#51515a" : "#d8d7df") : control.hovered ? (control.dark ? "#45444d" : "#e0dfe7") : (control.dark ? "#36353c" : "#eeedf2"); border.width:control.activeFocus ? 1 : 0; border.color:control.dark ? "#ded8ed" : "#655a7a"; opacity:control.enabled ? 1 : 0.45 }
}
