// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

ComboBox {
    id: control
    ChromeColors { id: colors; dark: control.dark }
    focusPolicy: Qt.TabFocus
    hoverEnabled: true
    property bool dark: false
    property bool reducedMotion: false
    implicitWidth: 154
    implicitHeight: 32
    leftPadding: 10
    rightPadding: 28
    font.family: kyoFontFamily
    font.pixelSize: 12
    contentItem: Text {
        textFormat: Text.PlainText
        text: control.displayText
        font: control.font
        color: colors.text
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    indicator: Image {
        x: control.width - width - 9
        y: (control.height - height) / 2
        width: 12
        height: 12
        sourceSize.width: 12
        sourceSize.height: 12
        source: control.dark ? "icons/dark/chevron-down.png" : "icons/chevron-down.png"
    }
    background: Rectangle {
        radius: 7
        color: control.down ? colors.pressed : control.hovered ? colors.hover : colors.surface
        Behavior on color { ColorAnimation { duration: control.reducedMotion ? 0 : 90 } }
        border.width: 1
        border.color: control.visualFocus ? colors.focus : colors.border
    }
    delegate: ItemDelegate {
        id: option
        required property int index
        required property var modelData
        width: control.width
        implicitHeight: 34
        text: control.textRole ? (typeof modelData === "object" ? modelData[control.textRole] : model[control.textRole]) : modelData
        contentItem: Text {
            textFormat: Text.PlainText
            text: option.text
            color: colors.text
            font.family: kyoFontFamily
            font.pixelSize: 12
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 5
            color: option.highlighted ? colors.selection : "transparent"
        }
        highlighted: control.highlightedIndex === index
    }
    popup: Popup {
        property bool trackedOpen: false
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: control.reducedMotion ? 0 : 90 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: control.reducedMotion ? 0 : 60 } }
        onAboutToShow: {
            if (!trackedOpen) { trackedOpen = true; backend.trackChromeMenu(true); }
        }
        onAboutToHide: {
            if (trackedOpen) { trackedOpen = false; backend.trackChromeMenu(false); }
        }
        Component.onDestruction: if (trackedOpen) backend.trackChromeMenu(false)
        popupType: backend.nativeContent ? Popup.Window : Popup.Item
        y: control.height + 4
        width: control.width
        padding: 4
        implicitHeight: Math.min(260, contentItem.implicitHeight + 8)
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            ScrollIndicator.vertical: ScrollIndicator {}
        }
        background: Rectangle {
            radius: 9
            color: colors.panel
            border.width: 1
            border.color: colors.border
        }
    }
}
