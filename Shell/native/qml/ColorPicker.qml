// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Popup {
    id: picker
    objectName: "colorPicker"
    property bool reducedMotion: false
    required property bool dark
    property real hue: 0
    property real saturation: 0
    property real brightness: 1
    property color initialColor: "#e9d6dc"
    readonly property color selectedColor: Qt.hsva(hue, saturation, brightness, 1)
    signal selected(color value)
    popupType: backend.nativeContent ? Popup.Window : Popup.Item
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: picker.reducedMotion ? 0 : 100 } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: picker.reducedMotion ? 0 : 70 } }
    width: 324
    height: contentItem.implicitHeight + 36
    padding: 18
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    x: (parent.width - width) / 2
    y: Math.max(8, (parent.height - height) / 2)
    function setColor(value) {
        initialColor = value;
        hue = Math.max(0, initialColor.hsvHue);
        saturation = initialColor.hsvSaturation;
        brightness = initialColor.hsvValue;
    }
    background: Rectangle {
        radius: 14
        color: picker.dark ? "#2b292f" : "#faf9fb"
        border.width: 1
        border.color: picker.dark ? "#35ffffff" : "#24000000"
    }
    contentItem: ColumnLayout {
        spacing: 14
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: qsTr("Space color")
                font.family: kyoFontFamily
                font.pixelSize: 15
                font.weight: Font.DemiBold
                color: picker.dark ? "#f3eff5" : "#302c34"
                Layout.fillWidth: true
            }
            KyoButton {
                reducedMotion: picker.reducedMotion
                symbol: "×"
                text: qsTr("Close color picker")
                dark: picker.dark
                size: 26
                onClicked: picker.close()
            }
        }
        Rectangle {
            id: field
            Layout.fillWidth: true
            implicitHeight: 180
            color: Qt.hsva(picker.hue, 1, 1, 1)
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#ffffff" }
                    GradientStop { position: 1; color: "#00ffffff" }
                }
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: "#00000000" }
                    GradientStop { position: 1; color: "#000000" }
                }
            }
            Rectangle {
                width: 12
                height: 12
                radius: 6
                x: picker.saturation * (field.width - 12)
                y: (1 - picker.brightness) * (field.height - 12)
                color: picker.selectedColor
                border.width: 2
                border.color: "white"
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -1
                    radius: 7
                    color: "transparent"
                    border.width: 1
                    border.color: "#80000000"
                }
            }
            MouseArea {
                anchors.fill: parent
                function updateColor(mouse) {
                    picker.saturation = Math.max(0, Math.min(1, mouse.x / width));
                    picker.brightness = 1 - Math.max(0, Math.min(1, mouse.y / height));
                }
                onPressed: mouse => updateColor(mouse)
                onPositionChanged: mouse => { if (pressed) updateColor(mouse); }
            }
        }
        Slider {
            id: hueSlider
            Layout.fillWidth: true
            implicitHeight: 22
            from: 0
            to: 1
            stepSize: 0.001
            value: picker.hue
            Accessible.name: qsTr("Hue")
            onMoved: picker.hue = value
            background: Rectangle {
                x: hueSlider.leftPadding
                y: (hueSlider.height - height) / 2
                width: hueSlider.availableWidth
                height: 10
                radius: 5
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#ff0000" }
                    GradientStop { position: 0.1667; color: "#ffff00" }
                    GradientStop { position: 0.3333; color: "#00ff00" }
                    GradientStop { position: 0.5; color: "#00ffff" }
                    GradientStop { position: 0.6667; color: "#0000ff" }
                    GradientStop { position: 0.8333; color: "#ff00ff" }
                    GradientStop { position: 1; color: "#ff0000" }
                }
            }
            handle: Rectangle {
                x: hueSlider.leftPadding + hueSlider.visualPosition * (hueSlider.availableWidth - width)
                y: (hueSlider.height - height) / 2
                width: 18
                height: 18
                radius: 9
                color: Qt.hsva(picker.hue, 1, 1, 1)
                border.width: 3
                border.color: "#ffffff"
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle {
                width: 32
                height: 32
                radius: 7
                color: picker.selectedColor
                border.width: 1
                border.color: "#30000000"
            }
            TextField {
                id: hex
                objectName: "colorHex"
                Layout.fillWidth: true
                implicitHeight: 32
                text: picker.selectedColor.toString()
                font.family: kyoFontFamily
                font.pixelSize: 13
                color: picker.dark ? "#f3eff5" : "#302c34"
                selectByMouse: true
                Accessible.name: qsTr("Hex color")
                validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                background: Rectangle {
                    radius: 7
                    color: picker.dark ? "#38343d" : "#eeedf1"
                    border.width: 1
                    border.color: hex.activeFocus ? "#8097b8" : "transparent"
                }
                onEditingFinished: { if (acceptableInput) picker.setColor(text); }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            KyoButton {
                reducedMotion: picker.reducedMotion
                text: qsTr("Cancel")
                dark: picker.dark
                implicitWidth: 74
                onClicked: picker.close()
            }
            Button {
                objectName: "colorDone"
                enabled: hex.acceptableInput
                implicitWidth: 74
                implicitHeight: 30
                contentItem: Text {
                    text: qsTr("Done")
                    font.family: kyoFontFamily
                    font.pixelSize: 12
                    color: picker.dark ? "#25212a" : "white"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: 7
                    color: picker.dark ? "#ded8e5" : "#403747"
                }
                onClicked: { picker.selected(picker.selectedColor); picker.close(); }
            }
        }
    }
}
