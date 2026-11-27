// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs

Rectangle {
    id: panel
    required property var shell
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
        dark: panel.shell.dark
        onSelected: value => panel.applyColor(value)
    }
    ColorDialog {
        id: nativeColorPicker
        title: qsTr("Choose space color")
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
                    text: qsTr("Appearance")
                    color: shell.ink
                    font.family: kyoFontFamily
                    font.pixelSize: 21
                    font.weight: Font.DemiBold
                    font.letterSpacing: -0.6
                }
                Text {
                    textFormat: Text.PlainText
                    text: qsTr("Customize %1").arg(shell.space ? shell.space.name : "Kyo")
                    color: shell.muted
                    font.family: kyoFontFamily
                    font.pixelSize: 12
                }
            }
            Item {
                Layout.fillWidth: true
            }
            KyoButton {
                symbol: "×"
                text: qsTr("Close customization")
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
                ThemePreview {
                    shell: panel.shell
                    Layout.fillWidth: true
                }
                Text {
                    textFormat: Text.PlainText
                    text: qsTr("APPEARANCE")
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
                                name: qsTr("System")
                            },
                            {
                                id: "light",
                                name: qsTr("Light")
                            },
                            {
                                id: "dark",
                                name: qsTr("Dark")
                            }
                        ]
                        delegate: Button {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 36
                            text: modelData.name
                            contentItem: Text {
                                textFormat: Text.PlainText
                                text: parent.text
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 12
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                radius: 8
                                color: shell.look.mode === parent.modelData.id ? (shell.dark ? "#525457" : "white") : (shell.dark ? "#323436" : "#eeeeed")
                                border.width: 1
                                border.color: shell.look.mode === parent.modelData.id ? "#749693" : "transparent"
                            }
                            onClicked: panel.patch("mode", modelData.id)
                        }
                    }
                }
                Text {
                    textFormat: Text.PlainText
                    text: qsTr("SPACE COLORS")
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
                        delegate: Button {
                            id: swatch
                            required property var modelData
                            implicitWidth: 35
                            implicitHeight: 35
                            Accessible.name: qsTr("Color palette %1").arg(modelData[0])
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
                                border.color: shell.look.colors[0] === parent.modelData[0] ? "#63837d" : "#25ffffff"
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
                            Button {
                                implicitWidth: 25
                                implicitHeight: 27
                                Accessible.name: qsTr("Choose gradient color %1").arg(colorEntry.index + 1)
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
                                Accessible.name: qsTr("Gradient color %1").arg(colorEntry.index + 1)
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
                    Text {
                        textFormat: Text.PlainText
                        text: qsTr("Tabs")
                        color: shell.ink
                        font.family: kyoFontFamily
                        font.pixelSize: 12
                        Layout.fillWidth: true
                    }
                    KyoCombo {
                        dark: shell.dark
                        model: [qsTr("Down the side"), qsTr("Across the top")]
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
                    text: qsTr("SIDEBAR MATERIAL")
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
                                name: qsTr("Solid")
                            },
                            {
                                id: "frosted",
                                name: qsTr("Frosted")
                            },
                            {
                                id: "glass",
                                name: qsTr("Glass")
                            },
                            {
                                id: "liquid",
                                name: qsTr("Liquid")
                            }
                        ]
                        delegate: Button {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 58
                            contentItem: Text {
                                textFormat: Text.PlainText
                                text: parent.modelData.name
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 11
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                radius: 10
                                color: shell.dark ? "#353638" : "#f0f0ef"
                                border.width: shell.look.material === parent.modelData.id ? 2 : 1
                                border.color: shell.look.material === parent.modelData.id ? "#739b91" : "#20808080"
                            }
                            onClicked: panel.patch("material", modelData.id)
                        }
                    }
                }
                Repeater {
                    model: [
                        {
                            key: "opacity",
                            name: qsTr("Opacity"),
                            min: 35,
                            max: 100
                        },
                        {
                            key: "blur",
                            name: qsTr("Blur"),
                            min: 0,
                            max: 64
                        },
                        {
                            key: "grain",
                            name: qsTr("Grain"),
                            min: 0,
                            max: 20
                        },
                        {
                            key: "sidebar_width",
                            name: qsTr("Sidebar width"),
                            min: 190,
                            max: 400
                        },
                        {
                            key: "radius",
                            name: qsTr("Page corners"),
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
                        text: qsTr("Tab spacing")
                        color: shell.ink
                        font.family: kyoFontFamily
                        font.pixelSize: 12
                        Layout.fillWidth: true
                    }
                    KyoCombo {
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
                            name: qsTr("Address and navigation in sidebar")
                        },
                        {
                            key: "reduced_motion",
                            name: qsTr("Reduce motion")
                        },
                        {
                            key: "reduced_transparency",
                            name: qsTr("Reduce transparency")
                        }
                    ]
                    delegate: KyoSwitch {
                        dark: shell.dark
                        required property var modelData
                        Layout.fillWidth: true
                        text: modelData.name
                        checked: shell.look[modelData.key]
                        palette.windowText: shell.ink
                        onToggled: panel.patch(modelData.key, checked)
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: shell.dark ? "#18ffffff" : "#16000000"
                }
                Text {
                    textFormat: Text.PlainText
                    text: qsTr("BROWSING")
                    color: shell.muted
                    font.family: kyoFontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.5
                }
                RowLayout {
                    Text {
                        textFormat: Text.PlainText
                        text: qsTr("Search engine")
                        color: shell.ink
                        font.family: kyoFontFamily
                        font.pixelSize: 12
                        Layout.fillWidth: true
                    }
                    KyoCombo {
                        dark: shell.dark
                        model: ["duckduckgo", "brave", "google"]
                        currentIndex: model.indexOf(shell.browserState.preferences.search)
                        onActivated: {
                            let preferences = JSON.parse(JSON.stringify(shell.browserState.preferences));
                            preferences.search = currentText;
                            shell.send({
                                type: "preferences",
                                preferences: preferences
                            });
                        }
                    }
                }
                KyoSwitch {
                    dark: shell.dark
                    text: qsTr("Restore tabs when Kyo starts")
                    checked: shell.browserState.preferences.restore_session
                    onToggled: {
                        let preferences = JSON.parse(JSON.stringify(shell.browserState.preferences));
                        preferences.restore_session = checked;
                        shell.send({
                            type: "preferences",
                            preferences: preferences
                        });
                    }
                }
                KyoSwitch {
                    dark: shell.dark
                    text: qsTr("Remove tracking from copied links")
                    checked: shell.browserState.preferences.clean_copied_links
                    palette.windowText: shell.ink
                    onToggled: {
                        let preferences = JSON.parse(JSON.stringify(shell.browserState.preferences));
                        preferences.clean_copied_links = checked;
                        shell.send({
                            type: "preferences",
                            preferences: preferences
                        });
                    }
                }
                RowLayout {
                    Text {
                        textFormat: Text.PlainText
                        text: qsTr("Sleep background tabs after")
                        color: shell.ink
                        font.family: kyoFontFamily
                        font.pixelSize: 12
                        Layout.fillWidth: true
                    }
                    KyoCombo {
                        dark: shell.dark
                        model: [qsTr("Never"), qsTr("5 min"), qsTr("15 min"), qsTr("30 min"), qsTr("60 min")]
                        currentIndex: [0, 5, 15, 30, 60].indexOf(shell.browserState.preferences.sleep_minutes)
                        onActivated: {
                            let preferences = JSON.parse(JSON.stringify(shell.browserState.preferences));
                            preferences.sleep_minutes = [0, 5, 15, 30, 60][currentIndex];
                            shell.send({
                                type: "preferences",
                                preferences: preferences
                            });
                        }
                    }
                }
                Button {
                    text: qsTr("Privacy, permissions and advanced settings →")
                    Layout.fillWidth: true
                    onClicked: {
                        shell.panel = "";
                        shell.nativeAction("engine_settings");
                    }
                }
                Text {
                    textFormat: Text.PlainText
                    text: qsTr("Your colors stay with this space.")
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
