// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Popup {
    id: dialog
    property string title: ""
    property string message: ""
    property string acceptText: qsTr("Confirm")
    property bool destructive: false
    property bool dark: false
    property bool reducedMotion: false
    property bool trackedOpen: false
    signal confirmed()
    parent: Overlay.overlay
    popupType: backend.nativeContent ? Popup.Window : Popup.Item
    modal: true
    focus: true
    dim: false
    closePolicy: Popup.CloseOnEscape
    width: Math.min(420, parent ? parent.width - 32 : 420)
    height: contentItem.implicitHeight + topPadding + bottomPadding
    padding: 20
    x: parent ? (parent.width - width) / 2 : 0
    y: parent ? Math.max(12, (parent.height - height) / 2) : 0
    ChromeColors { id: colors; dark: dialog.dark }
    Connections { target: backend; function onDismissMenusRequested() { dialog.close(); } }
    onAboutToShow: { if (!trackedOpen) { trackedOpen = true; backend.trackChromeMenu(true); } }
    onAboutToHide: { if (trackedOpen) { trackedOpen = false; backend.trackChromeMenu(false); } }
    Component.onDestruction: if (trackedOpen) backend.trackChromeMenu(false)
    onOpened: cancelButton.forceActiveFocus(Qt.PopupFocusReason)
    background: Rectangle { radius: 14; color: colors.panel; border.width: 1; border.color: colors.border }
    contentItem: ColumnLayout {
        spacing: 16
        Text {
            text: dialog.title
            textFormat: Text.PlainText
            color: colors.text
            font.family: kyoFontFamily
            font.pixelSize: 17
            font.weight: Font.DemiBold
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        Text {
            text: dialog.message
            textFormat: Text.PlainText
            color: colors.secondary
            font.family: kyoFontFamily
            font.pixelSize: 13
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Item { Layout.fillWidth: true }
            KyoAction {
                id: cancelButton
                objectName: "confirmationCancel"
                text: qsTr("Cancel")
                dark: dialog.dark
                reducedMotion: dialog.reducedMotion
                onClicked: dialog.close()
            }
            KyoAction {
                objectName: "confirmationAccept"
                text: dialog.acceptText
                destructive: dialog.destructive
                dark: dialog.dark
                reducedMotion: dialog.reducedMotion
                onClicked: { dialog.close(); dialog.confirmed(); }
            }
        }
    }
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: dialog.reducedMotion ? 0 : 100 } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: dialog.reducedMotion ? 0 : 70 } }
}
