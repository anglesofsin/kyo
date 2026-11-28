// SPDX-License-Identifier: BSD-2-Clause
import QtQuick

// Shared neutral chrome roles. Space colors remain independent of panel colors.
QtObject {
    property bool dark: false
    readonly property color panel: dark ? "#2a2a2a" : "#ffffff"
    readonly property color surface: dark ? "#333333" : "#f0f0f0"
    readonly property color hover: dark ? "#3c3c3c" : "#e7e7e7"
    readonly property color pressed: dark ? "#474747" : "#dcdcdc"
    readonly property color text: dark ? "#f3f3f3" : "#292929"
    readonly property color secondary: dark ? "#b5b5b5" : "#686868"
    readonly property color border: dark ? "#26ffffff" : "#20000000"
    readonly property color focus: dark ? "#9db8d4" : "#607f9e"
    readonly property color selection: dark ? "#38ffffff" : "#26000000"
    readonly property color destructive: dark ? "#ffaaa4" : "#a83e36"
    readonly property color field: dark ? "#303030" : "#ffffff"
}
