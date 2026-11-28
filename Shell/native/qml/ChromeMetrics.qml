// SPDX-License-Identifier: BSD-2-Clause
// Measured desktop reference geometry; independent Qt implementation.
import QtQuick

QtObject {
    property bool dark: false
    readonly property int rowHeight: 34
    readonly property int rowGap: 3
    readonly property int rowRadius: 10
    readonly property int iconBox: 16
    readonly property int navigationGlyph: 13
    readonly property int closeSlot: 22
    readonly property int toolbarHeight: 41
    readonly property int buttonSize: 30
    readonly property int fieldHeight: 30
    readonly property int pageInset: 9
    readonly property int fast: 100
    readonly property int base: 150
    readonly property int slow: 250
    readonly property color tabText: dark ? "#c7ffffff" : "#ad000000"
    readonly property color secondary: dark ? "#80ffffff" : "#80000000"
    readonly property color selectedText: dark ? "#ffffff" : "#000000"
    readonly property color selectedFill: dark ? "#80121212" : "#b3ffffff"
    readonly property color hoverFill: dark ? "#29ffffff" : "#8cffffff"
    readonly property color pressedFill: dark ? "#4fffffff" : "#b3ffffff"
    readonly property color selectedBorder: dark ? "#26ffffff" : "#faffffff"
    readonly property color pinFill: dark ? "#1affffff" : "#0d000000"
    readonly property color pinStroke: dark ? "#24ffffff" : "#33000000"
    readonly property color toolbarHover: dark ? "#1affffff" : "#0f000000"
    readonly property color toolbarPressed: dark ? "#2effffff" : "#1a000000"
    readonly property color fieldFill: dark ? "#12ffffff" : "#0d000000"
}
