// SPDX-License-Identifier: BSD-2-Clause
// Measured desktop reference geometry; independent Qt implementation.
import QtQuick

QtObject {
    property bool dark: false
    readonly property var source: backend.presentation.metrics || ({})
    readonly property int rowHeight: source.row_height || 34
    readonly property int rowGap: source.row_gap || 3
    readonly property int rowRadius: source.row_radius || 10
    readonly property int iconBox: source.icon_box || 16
    readonly property int navigationGlyph: source.navigation_glyph || 13
    readonly property int closeSlot: source.close_slot || 22
    readonly property int toolbarHeight: source.toolbar_height || 41
    readonly property int buttonSize: source.button_size || 30
    readonly property int fieldHeight: source.field_height || 30
    readonly property int pageInset: source.page_inset || 9
    readonly property int fast: source.fast || 100
    readonly property int base: source.base || 150
    readonly property int slow: source.slow || 250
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
