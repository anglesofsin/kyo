// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import "SettingsLocale.js" as SettingsLocale
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs

Rectangle {
    id: panel
    required property var shell
    function tr(value) { let language=(shell.browserState.preferences || {}).ui_language || "system"; return SettingsLocale.text(value,language === "system" ? Qt.locale().name : language); }
    objectName: "appearancePanel"
    color: shell.dark ? "#242527" : "#fafaf9"
    radius: 16
    border.width: 1
    border.color: shell.dark ? "#25ffffff" : "#15000000"
    readonly property bool colorPickerVisible: colorPicker.visible || nativeColorPicker.visible
    property int editingColor: 0
    function chooseColor(index) {
        editingColor = index;
        if (Qt.platform.os === "osx") {
            nativeColorPicker.open();
        } else {
            colorPicker.setColor(shell.look.colors[index]);
            colorPicker.open();
        }
    }
    function applyColor(value) {
        let colors = shell.look.colors.slice();
        colors[editingColor] = value.toString().slice(0, 7);
        patch("colors", colors);
    }
    ColorPicker {
        id: colorPicker
        reducedMotion: panel.shell.look.reduced_motion
        dark: panel.shell.dark
        onSelected: value => panel.applyColor(value)
    }
    ColorDialog {
        id: nativeColorPicker
        title: panel.tr("Choose space color")
        selectedColor: panel.shell.look.colors[panel.editingColor] || "#e9d6dc"
        onAccepted: panel.applyColor(selectedColor)
    }
    function patch(key, value) {
        let look = JSON.parse(JSON.stringify(shell.look));
        look[key] = value;
        shell.send({
            type: "appearance",
            look: look
        });
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 18
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 4
                Text {
                    textFormat: Text.PlainText
                    text: panel.tr("Appearance")
                    color: shell.ink
                    font.family: kyoFontFamily
                    font.pixelSize: 21
                    font.weight: Font.DemiBold
                    font.letterSpacing: -0.6
                }
                Text {
                    textFormat: Text.PlainText
                    text: panel.tr("Customize %1").arg(shell.space ? shell.space.name : "Kyo")
                    color: shell.muted
                    font.family: kyoFontFamily
                    font.pixelSize: 12
                }
            }
            Item {
                Layout.fillWidth: true
            }
            KyoButton {
                reducedMotion: shell.look.reduced_motion
                symbol: "×"
                text: panel.tr("Close customization")
                dark: shell.dark
                onClicked: shell.panel = ""
            }
        }
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ColumnLayout {
                width: panel.width - 60
                spacing: 18
                PreferenceRow {
                    shell: panel.shell
                    setting: "show_full_url"
                    label: panel.tr("Show the full address")
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "address_buttons_always"
                    label: panel.tr("Always show address buttons")
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "bookmarks_bar"
                    label: panel.tr("Bookmarks bar")
                    choices: [panel.tr("Never"), panel.tr("On new tabs"), panel.tr("Always")]
                    values: ["never", "newTab", "always"]
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "reader_font"
                    label: panel.tr("Reader font")
                    choices: [panel.tr("Serif"), panel.tr("Sans serif")]
                    values: ["serif", "sans"]
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "reader_size"
                    label: panel.tr("Reader text size")
                    choices: ["16", "18", "20", "23", "26"]
                    values: [16, 18, 20, 23, 26]
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "sidebar_side"
                    label: panel.tr("Sidebar side")
                    choices: [panel.tr("Left"), panel.tr("Right")]
                    values: ["left", "right"]
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "show_tab_menu_button"
                    label: panel.tr("Show tab menu button")
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "new_tab_button_position"
                    label: panel.tr("New tab button position")
                    choices: [panel.tr("Top"), panel.tr("Bottom")]
                    values: ["top", "bottom"]
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "command_bar_placement"
                    label: panel.tr("Command bar position")
                    choices: [panel.tr("Centered"), panel.tr("At the address field")]
                    values: ["center", "field"]
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "sidebar_text_size"
                    label: panel.tr("Sidebar text size")
                    choices: [panel.tr("Default"), panel.tr("Large"), panel.tr("Larger")]
                    values: ["default", "large", "larger"]
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "sidebar_text_contrast"
                    label: panel.tr("Sidebar text contrast")
                    choices: [panel.tr("Automatic"), panel.tr("Standard"), panel.tr("High")]
                    values: ["auto", "standard", "high"]
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "selected_tab_glow"
                    label: panel.tr("Active tab highlight")
                    choices: [panel.tr("Full"), panel.tr("Soft"), panel.tr("Off")]
                    values: ["full", "soft", "off"]
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "fade_unloaded_tabs"
                    label: panel.tr("Fade unloaded tabs")
                }
                PreferenceRow {
                    shell: panel.shell
                    setting: "strike_sleeping_tabs"
                    label: panel.tr("Strike through sleeping tabs")
                }
                ThemePreview {
                    shell: panel.shell
                    Layout.fillWidth: true
                }
                Text {
                    textFormat: Text.PlainText
                    text: panel.tr("APPEARANCE")
                    color: shell.muted
                    font.family: kyoFontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.5
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: [
                            {
                                id: "system",
                                name: panel.tr("System")
                            },
                            {
                                id: "light",
                                name: panel.tr("Light")
                            },
                            {
                                id: "dark",
                                name: panel.tr("Dark")
                            }
                        ]
                        delegate: Button {
                            id: appearanceMode
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 36
                            text: modelData.name
                            contentItem: Text {
                                textFormat: Text.PlainText
                                text: appearanceMode.text
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 12
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                radius: 8
                                color: shell.look.mode === appearanceMode.modelData.id ? (shell.dark ? "#525457" : "white") : (shell.dark ? "#323436" : "#eeeeed")
                                border.width: 1
                                border.color: shell.look.mode === appearanceMode.modelData.id ? "#749693" : "transparent"
                            }
                            onClicked: panel.patch("mode", modelData.id)
                        }
                    }
                }
                Text {
                    textFormat: Text.PlainText
                    text: panel.tr("SPACE COLORS")
                    color: shell.muted
                    font.family: kyoFontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.5
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 12
                    Repeater {
                        model: [["#e1e9e5", "#e6e4ed", "#e9e1da"], ["#d4e5e8", "#b6cbd9", "#e5e8e4"], ["#e9d8df", "#e7c9c4", "#e9e2da"], ["#d6dfcd", "#bfcfbe", "#e8e5cf"], ["#dcd5ec", "#c8cbe3", "#e6dae2"], ["#e9dcbf", "#e6cdb1", "#eee7d9"], ["#d4d7dc", "#e0e1e4", "#e8e9eb"], ["#b8c3d6", "#c2b6ce", "#bec9d6"]]
                        delegate: Button { font.family: kyoFontFamily;
                            id: swatch
                            required property var modelData
                            implicitWidth: 35
                            implicitHeight: 35
                            Accessible.name: panel.tr("Color palette %1").arg(modelData[0])
                            background: Rectangle {
                                radius: 18
                                gradient: Gradient {
                                    GradientStop {
                                        position: 0
                                        color: swatch.modelData[0]
                                    }
                                    GradientStop {
                                        position: 1
                                        color: swatch.modelData[1]
                                    }
                                }
                                border.width: 2
                                border.color: shell.look.colors[0] === swatch.modelData[0] ? "#63837d" : "#25ffffff"
                            }
                            onClicked: panel.patch("colors", modelData)
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Repeater {
                        model: shell.look.colors
                        delegate: RowLayout {
                            id: colorEntry
                            required property string modelData
                            required property int index
                            Layout.fillWidth: true
                            spacing: 5
                            Button { font.family: kyoFontFamily;
                                implicitWidth: 25
                                implicitHeight: 27
                                Accessible.name: panel.tr("Choose gradient color %1").arg(colorEntry.index + 1)
                                background: Rectangle {
                                    radius: 6
                                    color: colorEntry.modelData
                                    border.width: 1
                                    border.color: "#30000000"
                                }
                                onClicked: {
                                    panel.chooseColor(colorEntry.index);
                                }
                            }
                            TextField {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 60
                                text: colorEntry.modelData
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 11
                                validator: RegularExpressionValidator {
                                    regularExpression: /#[0-9a-fA-F]{6}/
                                }
                                Accessible.name: panel.tr("Gradient color %1").arg(colorEntry.index + 1)
                                background: Rectangle {
                                    color: shell.dark ? "#353638" : "white"
                                    radius: 6
                                    border.width: 1
                                    border.color: parent.activeFocus ? "#739b91" : "#20808080"
                                }
                                onEditingFinished: {
                                    if (acceptableInput) {
                                        let colors = shell.look.colors.slice();
                                        colors[colorEntry.index] = text;
                                        panel.patch("colors", colors);
                                    }
                                }
                            }
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    KyoSwitch {
                        text: qsTr("Horizontal gradient")
                        checked: !!shell.look.horizontal_gradient
                        dark: shell.dark
                        reducedMotion: shell.look.reduced_motion
                        Layout.fillWidth: true
                        onToggled: panel.patch("horizontal_gradient", checked)
                    }
                    KyoAction {
                        text: qsTr("Reverse colors")
                        dark: shell.dark
                        reducedMotion: shell.look.reduced_motion
                        onClicked: panel.patch("colors", shell.look.colors.slice().reverse())
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    KyoAction {
                        text: qsTr("Solid color")
                        dark: shell.dark
                        reducedMotion: shell.look.reduced_motion
                        onClicked: panel.patch("colors", [shell.look.colors[0]])
                    }
                    KyoAction {
                        text: qsTr("Add gradient stop")
                        enabled: shell.look.colors.length < 3
                        dark: shell.dark
                        reducedMotion: shell.look.reduced_motion
                        onClicked: panel.patch("colors", shell.look.colors.concat([shell.look.colors[shell.look.colors.length - 1]]))
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        textFormat: Text.PlainText
                        text: panel.tr("Tabs")
                        color: shell.ink
                        font.family: kyoFontFamily
                        font.pixelSize: 12
                        Layout.fillWidth: true
                    }
                    KyoCombo {
                        reducedMotion: shell.look.reduced_motion
                        dark: shell.dark
                        model: [panel.tr("Down the side"), panel.tr("Across the top")]
                        currentIndex: shell.browserState.preferences.tab_layout === "horizontal" ? 1 : 0
                        onActivated: {
                            let preferences = JSON.parse(JSON.stringify(shell.browserState.preferences));
                            preferences.tab_layout = currentIndex === 1 ? "horizontal" : "vertical";
                            shell.send({
                                type: "preferences",
                                preferences: preferences
                            });
                        }
                    }
                }
                Text {
                    textFormat: Text.PlainText
                    text: panel.tr("SIDEBAR MATERIAL")
                    color: shell.muted
                    font.family: kyoFontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.5
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: [
                            {
                                id: "solid",
                                name: panel.tr("Solid")
                            },
                            {
                                id: "frosted",
                                name: panel.tr("Frosted")
                            },
                            {
                                id: "glass",
                                name: panel.tr("Glass")
                            },
                            {
                                id: "liquid",
                                name: panel.tr("Liquid")
                            }
                        ]
                        delegate: Button {
                            id: materialChoice
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 58
                            contentItem: Text {
                                textFormat: Text.PlainText
                                text: materialChoice.modelData.name
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 11
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                radius: 10
                                color: shell.dark ? "#353638" : "#f0f0ef"
                                border.width: shell.look.material === materialChoice.modelData.id ? 2 : 1
                                border.color: shell.look.material === materialChoice.modelData.id ? "#739b91" : "#20808080"
                            }
                            onClicked: panel.patch("material", modelData.id)
                        }
                    }
                }
                Repeater {
                    model: [
                        {
                            key: "opacity",
                            name: panel.tr("Opacity"),
                            min: 35,
                            max: 100
                        },
                        {
                            key: "blur",
                            name: panel.tr("Blur"),
                            min: 0,
                            max: 64
                        },
                        {
                            key: "grain",
                            name: panel.tr("Grain"),
                            min: 0,
                            max: 20
                        },
                        {
                            key: "sidebar_width",
                            name: panel.tr("Sidebar width"),
                            min: 160,
                            max: 400
                        },
                        {
                            key: "radius",
                            name: panel.tr("Page corners"),
                            min: 0,
                            max: 24
                        }
                    ]
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 4
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                textFormat: Text.PlainText
                                text: modelData.name
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 12
                                Layout.fillWidth: true
                            }
                            Text {
                                textFormat: Text.PlainText
                                text: shell.look[modelData.key]
                                color: shell.muted
                                font.family: kyoFontFamily
                                font.pixelSize: 11
                            }
                        }
                        KyoSlider {
                            dark: shell.dark
                            Layout.fillWidth: true
                            from: modelData.min
                            to: modelData.max
                            stepSize: 1
                            value: shell.look[modelData.key]
                            Accessible.name: modelData.name
                            onPressedChanged: if (!pressed)
                                panel.patch(modelData.key, Math.round(value))
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        textFormat: Text.PlainText
                        text: panel.tr("Tab spacing")
                        color: shell.ink
                        font.family: kyoFontFamily
                        font.pixelSize: 12
                        Layout.fillWidth: true
                    }
                    KyoCombo {
                        reducedMotion: shell.look.reduced_motion
                        dark: shell.dark
                        palette.text: shell.ink
                        palette.button: shell.dark ? "#363a3c" : "#f0f1ef"
                        model: ["compact", "default", "comfortable"]
                        currentIndex: model.indexOf(shell.look.density)
                        onActivated: panel.patch("density", currentText)
                    }
                }
                Repeater {
                    model: [
                        {
                            key: "toolbar_in_sidebar",
                            name: panel.tr("Address and navigation in sidebar")
                        },
                        {
                            key: "reduced_motion",
                            name: panel.tr("Reduce motion")
                        },
                        {
                            key: "reduced_transparency",
                            name: panel.tr("Reduce transparency")
                        }
                    ]
                    delegate: KyoSwitch {
                        reducedMotion: shell.look.reduced_motion
                        dark: shell.dark
                        required property var modelData
                        Layout.fillWidth: true
                        text: modelData.name
                        checked: shell.look[modelData.key]
                        palette.windowText: shell.ink
                        onToggled: panel.patch(modelData.key, checked)
                    }
                }
                Text {
                    text: panel.tr("SAVE & RESTORE")
                    color: shell.muted
                    font.family: kyoFontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.5
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    KyoAction {
                        reducedMotion: shell.look.reduced_motion
                        text: panel.tr("Import appearance…")
                        dark: shell.dark
                        onClicked: shell.nativeAction("import_theme")
                    }
                    KyoAction {
                        reducedMotion: shell.look.reduced_motion
                        text: panel.tr("Export appearance…")
                        dark: shell.dark
                        onClicked: shell.nativeAction("export_theme")
                    }
                    KyoAction {
                        reducedMotion: shell.look.reduced_motion
                        text: panel.tr("Reset this space")
                        dark: shell.dark
                        onClicked: shell.send({type: "reset_appearance"})
                    }
                }
                Text {
                    textFormat: Text.PlainText
                    text: panel.tr("Your colors stay with this space.")
                    color: shell.muted
                    font.family: kyoFontFamily
                    font.pixelSize: 11
                    Layout.alignment: Qt.AlignHCenter
                }
                Item {
                    implicitHeight: 8
                }
            }
        }
    }
}
