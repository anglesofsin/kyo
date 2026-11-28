// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

MenuItem {
    id: control
    readonly property bool reducedMotion: ((backend.state.spaces || []).find(space => space.id === backend.state.active_space) || {look: {}}).look.reduced_motion === true
    property string keyHint: ""
    implicitWidth: 270
    implicitHeight: 28
    leftPadding: checkable ? 28 : 9
    rightPadding: 9
    font.family: kyoFontFamily
    font.pixelSize: 13
    background: Rectangle {
        radius: 5
        color: control.highlighted ? control.palette.highlight : "transparent"
        Behavior on color { ColorAnimation { duration: control.reducedMotion ? 0 : 70 } }
    }
    contentItem: Text {
        textFormat: Text.PlainText
        text: control.text
        font: control.font
        color: control.palette.windowText
        opacity: control.enabled ? 1 : 0.4
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        rightPadding: control.subMenu ? 16 : control.keyHint ? shortcutLabel.implicitWidth + 18 : 0
    }
    Text {
        id: shortcutLabel
        anchors.right: parent.right
        anchors.rightMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        text: control.keyHint
        font.family: kyoFontFamily
        font.pixelSize: 11
        color: control.palette.windowText
        opacity: 0.5
    }
    indicator: Image {
        visible: control.checkable && control.checked
        source: "icons/" + (control.palette.window.hslLightness < 0.5 ? "dark/" : "") + "check.png"
        sourceSize.width: 26
        sourceSize.height: 26
        width: 13
        height: 13
        x: 8
        y: (control.height - height) / 2
        Accessible.ignored: true
    }
    arrow: Image {
        visible: !!control.subMenu
        source: "icons/" + (control.palette.window.hslLightness < 0.5 ? "dark/" : "") + "chevron-right.svg"
        sourceSize.width: 12
        sourceSize.height: 12
        width: 12
        height: 12
        x: control.width - width - 9
        y: (control.height - height) / 2
    }
}
