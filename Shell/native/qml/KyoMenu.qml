// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

Menu {
    id: menu
    popupType: backend.nativeContent ? Popup.Window : Popup.Item
    property bool dark: false
    property bool reducedMotion: false
    topPadding: 5
    bottomPadding: 5
    leftPadding: 5
    rightPadding: 5
    overlap: 4
    implicitWidth: Math.max(280, implicitContentWidth + 10)
    palette.window: dark ? "#2c2b2f" : "#f8f7f9"
    palette.windowText: dark ? "#f2eff3" : "#29262b"
    palette.text: dark ? "#f2eff3" : "#29262b"
    palette.highlight: dark ? "#5c657d" : "#dce2ee"
    palette.highlightedText: dark ? "#f2eff3" : "#29262b"
    background: Rectangle {
        radius: 10
        color: menu.palette.window
        border.width: 1
        border.color: menu.dark ? "#3dffffff" : "#26000000"
        layer.enabled: true
    }
    enter: Transition {
        NumberAnimation {
            property: "opacity"
            from: 0
            to: 1
            duration: menu.reducedMotion ? 0 : 100
        }
    }
    exit: Transition {
        NumberAnimation {
            property: "opacity"
            from: 1
            to: 0
            duration: menu.reducedMotion ? 0 : 80
        }
    }
}
