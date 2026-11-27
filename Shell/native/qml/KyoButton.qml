// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

Button {
    id: control
    property string symbol: ""
    property bool dark: false
    property bool selected: false
    property color ink: dark ? "#e4e1e4" : "#484448"
    property int size: 30
    property int glyphSize: 15
    readonly property var icons: ({
            "home": "home",
            "briefcase": "briefcase",
            "book": "book",
            "coffee": "coffee",
            "globe": "globe",
            "circle": "circle",
            "‹": "chevron-left",
            "›": "chevron-right",
            "↻": "rotate-cw",
            "×": "x",
            "◧": "panel-left",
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
    readonly property string iconName: icons[symbol] || ""
    implicitWidth: size
    implicitHeight: size
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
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
        width: control.glyphSize
        height: control.glyphSize
        sourceSize.width: control.glyphSize * 2
        sourceSize.height: control.glyphSize * 2
        visible: control.iconName.length > 0
        source: control.iconName ? "icons/" + (control.dark ? "dark/" : "") + control.iconName + ".svg" : ""
        opacity: control.enabled ? 1 : 0.35
        Accessible.ignored: true
    }
    background: Rectangle {
        radius: 7
        color: control.down ? (control.dark ? "#30ffffff" : "#18000000") : control.selected || control.hovered ? (control.dark ? "#18ffffff" : "#0d000000") : "transparent"
        Behavior on color { ColorAnimation { duration: 90 } }
        border.width: control.activeFocus ? 2 : 0
        border.color: "#5589d6"
    }
    ToolTip.visible: hovered && text.length > 0
    ToolTip.text: text
    ToolTip.delay: 700
}
