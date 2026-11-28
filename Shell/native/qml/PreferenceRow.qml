// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: row
    required property var shell
    required property string setting
    required property string label
    property var choices: []
    property var values: []
    readonly property var value: shell.browserState.preferences ? shell.browserState.preferences[setting] : undefined
    Layout.fillWidth: true
    function update(value) {
        const preferences = Object.assign({}, shell.browserState.preferences);
        preferences[setting] = value;
        shell.send({type: "preferences", preferences: preferences});
    }
    Text {
        text: row.label
        color: shell.ink
        textFormat: Text.PlainText
        font.family: kyoFontFamily
        font.pixelSize: 13
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
    }
    KyoCombo {
        reducedMotion: shell.look.reduced_motion
        objectName: "preference-" + row.setting
        visible: row.choices.length > 0
        dark: shell.dark
        model: row.choices
        currentIndex: Math.max(0, row.values.indexOf(row.value))
        onActivated: row.update(row.values[currentIndex])
    }
    KyoSwitch {
        reducedMotion: shell.look.reduced_motion
        objectName: "toggle-" + row.setting
        visible: row.choices.length === 0
        dark: shell.dark
        checked: !!row.value
        onToggled: row.update(checked)
    }
}
