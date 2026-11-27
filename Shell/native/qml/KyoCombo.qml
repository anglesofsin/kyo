// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

ComboBox {
    id: control
    focusPolicy: Qt.TabFocus
    property bool dark: false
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
        color: control.dark ? "#f0f0f2" : "#353b38"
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
        source: control.dark ? "icons/dark/chevron-down.svg" : "icons/chevron-down.svg"
    }
    background: Rectangle {
        radius: 7
        color: control.dark ? "#383c3e" : "#efF1ee"
        border.width: 1
        border.color: control.visualFocus ? "#73998a" : control.dark ? "#22ffffff" : "#18000000"
    }
    delegate: ItemDelegate {
        required property int index
        required property var modelData
        width: control.width
        implicitHeight: 34
        text: control.textRole ? (typeof modelData === "object" ? modelData[control.textRole] : model[control.textRole]) : modelData
        contentItem: Text {
            textFormat: Text.PlainText
            text: parent.text
            color: control.dark ? "#eeeeef" : "#303635"
            font.family: kyoFontFamily
            font.pixelSize: 12
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 5
            color: parent.highlighted ? (control.dark ? "#535b57" : "#dfe8e2") : "transparent"
        }
        highlighted: control.highlightedIndex === index
    }
    popup: Popup {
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
            color: control.dark ? "#2d3132" : "#fcfcfb"
            border.width: 1
            border.color: control.dark ? "#30ffffff" : "#20000000"
        }
    }
}
