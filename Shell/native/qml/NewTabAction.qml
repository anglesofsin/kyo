// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Button {
    id: newTabButton
    required property var shell
    width: parent.width
    implicitHeight: shell.rowHeight
    objectName: "newTabButton"
    text: qsTr("New tab")
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    leftPadding: 9
    rightPadding: 6
    topPadding: 0
    bottomPadding: 0
    contentItem: RowLayout {
        spacing: 5
        Image {
            source: "icons/" + (shell.dark ? "dark/" : "") + "plus.png"
            Layout.preferredWidth: 16
            Layout.preferredHeight: 16
            sourceSize.width: 32
            sourceSize.height: 32
            Accessible.ignored: true
        }
        Text {
            textFormat: Text.PlainText
            text: newTabButton.text
            color: shell.sidebarMuted
            font.family: kyoFontFamily
            font.pixelSize: shell.fontSize
            Layout.fillWidth: true
            verticalAlignment: Text.AlignVCenter
        }
    }
    background: Rectangle {
        radius: shell.metrics.rowRadius
        color: newTabButton.down ? shell.metrics.pressedFill : newTabButton.hovered ? shell.metrics.hoverFill : "transparent"
        Behavior on color { ColorAnimation { duration: shell.look.reduced_motion ? 0 : shell.metrics.fast } }
    }
    onClicked: shell.openNewTabCommand()
}
