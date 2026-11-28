// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

Menu {
    id: menu
    font.family: kyoFontFamily
    font.pixelSize: 13
    Connections { target: backend; function onDismissMenusRequested() { menu.close(); } }
    property bool trackedOpen: false
    onAboutToShow: {
        if (!trackedOpen) { trackedOpen = true; backend.trackChromeMenu(true); }
    }
    onAboutToHide: {
        if (trackedOpen) { trackedOpen = false; backend.trackChromeMenu(false); }
    }
    Component.onDestruction: if (trackedOpen) backend.trackChromeMenu(false)
    ChromeColors { id: colors; dark: menu.dark }
    popupType: backend.nativeContent ? Popup.Window : Popup.Item
    property bool dark: false
    property bool reducedMotion: false
    topPadding: 5
    bottomPadding: 5
    leftPadding: 5
    rightPadding: 5
    overlap: 4
    implicitWidth: Math.max(280, implicitContentWidth + 10)
    palette.window: colors.panel
    palette.windowText: colors.text
    palette.text: colors.text
    palette.highlight: colors.selection
    palette.highlightedText: colors.text
    background: Rectangle {
        radius: 10
        color: menu.palette.window
        border.width: 1
        border.color: colors.border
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
