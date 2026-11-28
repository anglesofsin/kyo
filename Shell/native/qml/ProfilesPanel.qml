import QtQuick
import "SettingsLocale.js" as SettingsLocale
import QtQuick.Controls.Basic
import QtQuick.Layouts
ColumnLayout {
    id: manager
    required property var shell
    property var entries: []
    property string selected: ""
    property string error: ""
    function tr(value) { let language=shell.browserState.preferences.ui_language || "system"; return SettingsLocale.text(value,language === "system" ? Qt.locale().name : language); }
    Component.onCompleted:vaultService.request({op:"profiles.list"})
    Connections {
        target:vaultService
        function onStateChanged() {
            const state=vaultService.state;
            if (state.busy) return;
            manager.error=state.error ? manager.tr(state.error === "profile_in_use" ? "Close this profile’s windows before removing it." : state.error === "session_unavailable" ? "Open the complete browser with a persistent profile." : "The operation could not be completed.") : "";
            if (state.entries && state.ok) manager.entries=state.entries;
        }
    }
    Label { textFormat:Text.PlainText; text:manager.tr("Saved profiles"); color:shell.ink; font.family:kyoFontFamily; font.pixelSize:15 }
    Repeater {
        model:manager.entries
        delegate:RowLayout {
            required property var modelData
            Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:modelData.name; color:shell.ink; Layout.fillWidth:true }
            SettingsAction { dark:shell.dark; text:manager.tr("Open"); onClicked:shell.send({type:"open_profile",name:modelData.id}) }
            SettingsAction { dark:shell.dark; text:manager.tr("Rename"); onClicked:{manager.selected=modelData.id; display.text=modelData.name; rename.open();} }
            SettingsAction { dark:shell.dark; text:manager.tr("Remove"); onClicked:{manager.selected=modelData.id; remove.open();} }
        }
    }
    SettingsAction { dark:shell.dark; text:manager.tr("Refresh profiles"); onClicked:vaultService.request({op:"profiles.list"}) }
    Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:manager.error; visible:!!text; color:shell.ink; wrapMode:Text.Wrap; Layout.fillWidth:true }
    Dialog {
        id:rename; title:manager.tr("Rename profile"); modal:true; standardButtons:Dialog.Save|Dialog.Cancel
        contentItem:SettingsTextField { id:display; dark:shell.dark; placeholderText:manager.tr("Profile display name") }
        onAccepted:vaultService.request({op:"profiles.rename",id:manager.selected,name:display.text})
    }
    Dialog {
        id:remove; implicitWidth:360; title:manager.tr("Remove profile?"); modal:true; standardButtons:Dialog.Yes|Dialog.Cancel
        contentItem:Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:manager.tr("Close every window of this profile first. Data will be moved to DeletedProfiles for recovery."); wrapMode:Text.Wrap }
        onAccepted:vaultService.request({op:"profiles.delete",id:manager.selected})
    }
}
