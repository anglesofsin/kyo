// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

Button {
    id: control
    ChromeColors { id: colors; dark: control.dark }
    property string symbol: ""
    property bool dark: false
    property bool reducedMotion: false
    property bool selected: false
    property bool iconMirrored: false
    property bool hintEnabled: ["▥", "♪", "home", "briefcase", "book", "coffee", "globe", "circle"].includes(symbol)
    property color ink: dark ? "#e4e1e4" : "#484448"
    property int size: 30
    property int glyphSize: 13
    readonly property var icons: ({
            "volume": "volume-2",
            "play": "play",
            "pause": "pause",
            "next": "skip-forward",
            "previous": "skip-back",
            "home": "home",
            "briefcase": "briefcase",
            "book": "book",
            "coffee": "coffee",
            "globe": "globe",
            "circle": "circle",
            "‹": "navigation-back",
            "›": "navigation-forward",
            "↻": "navigation-reload",
            "×": "x",
            "◧": "navigation-sidebar",
            "⌕": "search",
            "⚙": "settings-2",
            "☆": "bookmark",
            "◷": "history",
            "↓": "download",
            "+": "plus",
            "···": "ellipsis",
            "▥": "columns-2",
            "↵": "corner-down-left",
            "♪": "volume-x",
            "☷": "sliders-horizontal"
        })
    readonly property real renderedGlyphSize: glyphSize * (symbol === "‹" || symbol === "›" ? 22 / 13 : symbol === "◧" ? 16 / 13 : 1)
    readonly property string iconName: icons[symbol] || ""
    implicitWidth: size
    implicitHeight: size
    hoverEnabled: true
    scale: control.down ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: control.reducedMotion ? 0 : 90; easing.type: Easing.OutCubic } }
    focusPolicy: Qt.TabFocus
    Accessible.name: text || symbol
    contentItem: Text {
        textFormat: Text.PlainText
        text: control.iconName ? "" : control.symbol || control.text
        font.family: Qt.platform.os === "osx" ? ".AppleSystemUIFont" : "Inter"
        font.pixelSize: control.symbol ? 18 : 12
        color: control.enabled ? control.ink : (control.dark ? "#77777f" : "#99999d")
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    Image {
        anchors.centerIn: parent
        width: control.renderedGlyphSize
        height: control.renderedGlyphSize
        sourceSize.width: Math.round(control.renderedGlyphSize * 2)
        sourceSize.height: Math.round(control.renderedGlyphSize * 2)
        mirror: control.iconMirrored
        visible: control.iconName.length > 0
        source: control.iconName ? "icons/" + (control.dark ? "dark/" : "") + control.iconName + ".png" : ""
        opacity: control.enabled ? 1 : 0.35
        Accessible.ignored: true
    }
    background: Rectangle {
        radius: control.size <= 24 ? 5 : 7
        color: control.down ? (control.dark ? "#2effffff" : "#1a000000") : control.selected || control.hovered ? (control.dark ? "#1affffff" : "#0f000000") : "transparent"
        Behavior on color { ColorAnimation { duration: control.reducedMotion ? 0 : 90 } }
        border.width: control.visualFocus ? 1 : 0
        border.color: colors.focus
    }
    KyoToolTip {
        parent: control
        dark: control.dark
        text: control.text
        visible: control.hintEnabled && control.hovered && control.text.length > 0
    }
}
