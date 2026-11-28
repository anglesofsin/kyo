// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

Menu {
    id: chromeMenu
    font.family: kyoFontFamily
    font.pixelSize: 13
    Connections { target: backend; function onDismissMenusRequested() { chromeMenu.close(); } }
    property bool trackedOpen: false
    onAboutToShow: {
        if (!trackedOpen) { trackedOpen = true; backend.trackChromeMenu(true); }
    }
    onAboutToHide: {
        if (trackedOpen) { trackedOpen = false; backend.trackChromeMenu(false); }
    }
    Component.onDestruction: if (trackedOpen) backend.trackChromeMenu(false)
    ChromeColors { id: menuColors; dark: chromeMenu.dark }
    popupType: backend.nativeContent ? Popup.Window : Popup.Item
    property bool dark: false
    property bool reducedMotion: false
    topPadding: 5
    bottomPadding: 5
    leftPadding: 5
    rightPadding: 5
    overlap: 4
    // Qt creates submenu rows through this delegate. Style it in this lexical
    // scope so it never falls back to the platform's unrelated menu palette.
    delegate: MenuItem {
        id: generatedItem
        implicitWidth: Math.max(270, implicitContentWidth + 18)
        implicitHeight: 28
        leftPadding: 9
        rightPadding: 25
        font: chromeMenu.font
        background: Rectangle {
            radius: 5
            color: generatedItem.highlighted ? menuColors.selection : "transparent"
        }
        contentItem: Text {
            text: generatedItem.text
            textFormat: Text.PlainText
            font: generatedItem.font
            color: menuColors.text
            opacity: generatedItem.enabled ? 1 : 0.4
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        arrow: Image {
            visible: !!generatedItem.subMenu
            source: "icons/" + (chromeMenu.dark ? "dark/" : "") + "chevron-right.png"
            sourceSize.width: 24
            sourceSize.height: 24
            width: 12
            height: 12
            x: generatedItem.width - width - 9
            y: (generatedItem.height - height) / 2
            Accessible.ignored: true
        }
    }
    implicitWidth: Math.max(280, implicitContentWidth + 10)
    palette.window: menuColors.panel
    palette.windowText: menuColors.text
    palette.text: menuColors.text
    palette.highlight: menuColors.selection
    palette.highlightedText: menuColors.text
    background: Rectangle {
        radius: 10
        color: chromeMenu.palette.window
        border.width: 1
        border.color: menuColors.border
        layer.enabled: true
    }
    enter: Transition {
        NumberAnimation {
            property: "opacity"
            from: 0
            to: 1
            duration: chromeMenu.reducedMotion ? 0 : 100
        }
    }
    exit: Transition {
        NumberAnimation {
            property: "opacity"
            from: 1
            to: 0
            duration: chromeMenu.reducedMotion ? 0 : 80
        }
    }
}
