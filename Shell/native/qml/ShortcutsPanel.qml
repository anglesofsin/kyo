// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import "SettingsLocale.js" as SettingsLocale
import QtQuick.Controls.Basic
import QtQuick.Layouts

FocusScope {
    id: editor
    objectName: "shortcutEditor"
    required property var shell
    function tr(value) { let language=shell.browserState.preferences.ui_language || "system"; return SettingsLocale.text(value, language === "system" ? Qt.locale().name : language); }
    property var backend: null
    readonly property var bridge: backend || (shell ? shell.shortcutBackend || null : null)
    property string recording: ""
    property bool appendBinding: false
    property string filter: ""
    property var pending: ({})
    property string message: ""
    property bool dark: shell ? shell.dark : false
    readonly property color ink: dark ? "#ece8ed" : "#302d32"
    readonly property color muted: dark ? "#b4aeb8" : "#726a76"
    function send(command) {
        if (command.type === "set_shortcut" && !command.replace && bridge) {
            let conflicts=bridge.shortcutCatalog.filter(row=>row.id!==command.action && row.bindings.some(key=>command.bindings.includes(key)));
            if (conflicts.length) { pending=command; message=conflicts.map(row=>editor.tr(row.label)).join(", "); conflictDialog.open(); return; }
        }
        if (bridge) bridge.command(command); else shell.send(command); }
    function begin(action, append) {
        recording = action; appendBinding = append;
        if (bridge) bridge.shortcutRecording = true;
        forceActiveFocus();
    }
    function cancel() { recording = ""; if (bridge) bridge.shortcutRecording = false; }
    Component.onDestruction: { if (bridge) bridge.shortcutRecording = false; }
    Keys.priority: Keys.BeforeItem
    Keys.onPressed: event => {
        if (!recording) return;
        event.accepted = true;
        if (event.key === Qt.Key_Escape) { cancel(); return; }
        if ([Qt.Key_Control, Qt.Key_Shift, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_AltGr].includes(event.key)) return;
        if (!(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier | Qt.MetaModifier)) && (event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete)) {
            send({type: "set_shortcut", action: recording, bindings: []}); cancel(); return;
        }
        let key = "";
        const names = { [Qt.Key_Return]: "Return", [Qt.Key_Enter]: "Enter", [Qt.Key_Backspace]: "Backspace", [Qt.Key_Delete]: "Delete", [Qt.Key_Escape]: "Escape", [Qt.Key_Left]: "Left", [Qt.Key_Right]: "Right", [Qt.Key_Up]: "Up", [Qt.Key_Down]: "Down", [Qt.Key_Tab]: "Tab", [Qt.Key_Space]: "Space", [Qt.Key_PageUp]: "PageUp", [Qt.Key_PageDown]: "PageDown" };
        if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F35) key = "F" + (event.key - Qt.Key_F1 + 1);
        else key = names[event.key] || String.fromCharCode(event.key).toUpperCase();
        let combination = ((event.modifiers & Qt.ControlModifier) ? "Ctrl+" : "") + ((event.modifiers & Qt.AltModifier) ? "Alt+" : "") + ((event.modifiers & Qt.ShiftModifier) ? "Shift+" : "") + ((event.modifiers & Qt.MetaModifier) ? "Meta+" : "") + key;
        let bindings = [];
        if (appendBinding && bridge) {
            let row = bridge.shortcutCatalog.find(a => a.id === recording);
            if (row) bindings = row.bindings.slice();
        }
        bindings.push(combination);
        send({type: "set_shortcut", action: recording, bindings: bindings}); cancel();
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 16
        Label { textFormat:Text.PlainText; text: editor.tr("Keyboard shortcuts"); color: editor.ink; font.pixelSize: 21; font.family:kyoFontFamily; font.bold: true }
        Label { font.family: kyoFontFamily; textFormat:Text.PlainText; Layout.fillWidth: true; text: editor.recording ? editor.tr("Press a combination. Escape cancels; Delete disables.") : editor.tr("Personalize your browser. Changes are saved to this profile."); wrapMode: Text.Wrap; color: editor.muted }
        SettingsTextField { dark: editor.dark; Layout.fillWidth: true; placeholderText: editor.tr("Search actions or keys"); onTextChanged: editor.filter = text.toLowerCase(); Accessible.name: placeholderText }
        Label { font.family: kyoFontFamily; textFormat:Text.PlainText; visible: !editor.bridge; text: editor.tr("Shortcut service is unavailable."); color: editor.muted }
        ScrollView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true
            ColumnLayout {
                width: parent.width; spacing: 6
                Repeater {
                    model: editor.bridge ? editor.bridge.shortcutCatalog : []
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        visible: (editor.tr(modelData.label) + " " + modelData.bindings.join(" ")).toLowerCase().includes(editor.filter)
                        implicitHeight: visible ? row.implicitHeight + 20 : 0
                        radius: 10; color: editor.dark ? "#18ffffff" : "#08000000"
                        ColumnLayout {
                            id: row; anchors.fill: parent; anchors.margins: 10; spacing: 8
                            Label { textFormat:Text.PlainText; Layout.fillWidth:true; text:editor.tr(modelData.label); color:editor.ink; font.family:kyoFontFamily; font.pixelSize:13 }
                            RowLayout {
                                Layout.fillWidth:true; spacing:6
                            KyoCombo {
                                reducedMotion: shell.look.reduced_motion
                                dark:editor.dark
                                implicitWidth:100
                                model:[editor.tr("Browser"),editor.tr("Site"),editor.tr("Ask")]
                                enabled: !["new_tab","close_tab","private_window","new_window","settings"].includes(modelData.id)
                                currentIndex: Math.max(0,["browser","site","ask"].indexOf((editor.bridge.state.preferences.shortcut_priority || {})[modelData.id] || "browser"))
                                onActivated: {
                                    let prefs=JSON.parse(JSON.stringify(editor.bridge.state.preferences));
                                    prefs.shortcut_priority=prefs.shortcut_priority || {};
                                    prefs.shortcut_priority[modelData.id]=["browser","site","ask"][currentIndex];
                                    editor.send({type:"preferences",preferences:prefs});
                                }
                            }
                            SettingsAction { dark: editor.dark; Layout.fillWidth:true; text: editor.recording === modelData.id ? editor.tr("Listening…") : modelData.bindings.length ? modelData.bindings.join(" / ") : editor.tr("Disabled"); onClicked: editor.begin(modelData.id, false); Accessible.name: modelData.label + ": " + text }
                            SettingsAction { dark: editor.dark; text: editor.tr("Add"); onClicked: editor.begin(modelData.id, true) }
                            SettingsAction { dark:editor.dark; visible:modelData.modified; text:editor.tr("Reset"); onClicked:editor.send({type:"reset_shortcut",action:modelData.id}) }
                            SettingsAction { dark: editor.dark; text: editor.tr("Disable"); onClicked: editor.send({type: "set_shortcut", action: modelData.id, bindings: []}) }
                            }
                        }
                    }
                }
            }
        }
        SettingsAction { dark: editor.dark; text: editor.tr("Restore defaults"); onClicked: resetDialog.open() }
    }
    Dialog {
        id:conflictDialog; title:editor.tr("Replace conflicting shortcut?"); modal:true
        standardButtons:Dialog.Yes | Dialog.Cancel
        contentItem:Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:editor.message; wrapMode:Text.Wrap }
        onAccepted: { let command=Object.assign({},editor.pending); command.replace=true; editor.send(command); }
    }
    Dialog {
        id: resetDialog; title: editor.tr("Restore all shortcuts?"); modal: true
        standardButtons: Dialog.Yes | Dialog.No
        onAccepted: editor.send({type: "reset_shortcuts"})
    }
}
