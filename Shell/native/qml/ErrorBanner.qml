// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Popup {
    id: banner
    required property var shell
    objectName: "operationErrorBanner"
    parent: Overlay.overlay
    popupType: backend.nativeContent ? Popup.Window : Popup.Item
    x: (parent.width - width) / 2
    y: Math.max(12, parent.height - height - 20)
    width: Math.min(620, parent.width - 40)
    padding: 12
    visible: backend.error.length > 0
    modal: false
    focus: false
    closePolicy: Popup.NoAutoClose
    ChromeColors { id: colors; dark: banner.shell.dark }
    background: Rectangle {
        radius: 10
        color: colors.panel
        border.width: 1
        border.color: colors.border
    }
    contentItem: RowLayout {
        spacing: 10
        Text {
            objectName: "operationErrorText"
            text: backend.error
            textFormat: Text.PlainText
            color: colors.text
            font.family: kyoFontFamily
            font.pixelSize: 12
            Layout.fillWidth: true
            Layout.maximumHeight: Math.max(48, banner.parent.height * 0.45)
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
            Accessible.role: Accessible.AlertMessage
            Accessible.name: text
        }
        KyoButton {
            symbol: "×"
            text: qsTr("Dismiss")
            dark: banner.shell.dark
            reducedMotion: banner.shell.look.reduced_motion
            size: 26
            onClicked: backend.dismissError()
        }
    }
}
