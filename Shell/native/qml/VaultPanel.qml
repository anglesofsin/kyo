import QtQuick
import "SettingsLocale.js" as SettingsLocale
import QtQuick.Controls.Basic
import QtQuick.Layouts
ScrollView {
    id: viewport
    required property var shell
    clip: true
    contentWidth: availableWidth
    leftPadding:24; rightPadding:24; topPadding:24; bottomPadding:24
    ColumnLayout {
    id: panel
    property var shell: viewport.shell
    function tr(value) { let language=shell.browserState.preferences.ui_language || "system"; return SettingsLocale.text(value, language === "system" ? Qt.locale().name : language); }
    width:viewport.availableWidth
    anchors.margins: 24
    property var addressForm: ({id:"main",name:"",line1:"",line2:"",city:"",region:"",postal_code:"",country:"",phone:"",email:""})
    spacing: 12
    function errorText(code) {
        if (!code) return "";
        return panel.tr(({keyring_locked:"Unlock the Linux keyring and try again.",keyring_unavailable:"The Linux keyring service is unavailable.",keyring_missing:"The Linux keyring service is unavailable.",invalid_origin:"Enter an HTTP(S) origin without a path.",not_found:"No saved credential matches this account.",private_mode:"Vault operations are unavailable in private windows.",session_unavailable:"Open the complete browser with a persistent profile."})[code] || "The operation could not be completed.");
    }
    function request(op) {
        vaultService.request({op:op, origin:origin.text, username:username.text, password:password.text});
        password.clear();
    }
    Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text: panel.tr("Passwords and autofill"); color: shell.ink; font.pixelSize: 21 }
    Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text: panel.tr("Credentials are stored in the Linux keyring. Unlock it before saving or revealing a password."); wrapMode: Text.WordWrap; Layout.fillWidth:true; color:shell.muted }
    SettingsTextField { dark: shell.dark; id:origin; placeholderText:panel.tr("Origin, e.g. https://example.com"); Layout.fillWidth:true }
    SettingsTextField { dark: shell.dark; id:username; placeholderText:panel.tr("Username"); Layout.fillWidth:true }
    SettingsTextField { dark: shell.dark; id:password; placeholderText:panel.tr("Password"); echoMode:TextInput.Password; Layout.fillWidth:true }
    Flow { Layout.fillWidth:true; spacing:8
        SettingsAction { dark:shell.dark; text:panel.tr("Unlock keyring"); onClicked:panel.request("credentials.unlock") }
        SettingsAction { dark: shell.dark; text:panel.tr("List"); enabled:!vaultService.state.busy; onClicked:panel.request("credentials.list") }
        SettingsAction { dark: shell.dark; text:panel.tr("Save"); enabled:!shell.privateMode&&!vaultService.state.busy; onClicked:panel.request("credentials.put") }
        SettingsAction { dark:shell.dark; text:panel.tr("Fill current page"); enabled:!shell.privateMode&&!vaultService.state.busy; onClicked:panel.request("credentials.fill") }
        SettingsAction { dark: shell.dark; text:panel.tr("Reveal"); enabled:!vaultService.state.busy; onClicked:panel.request("credentials.reveal") }
        SettingsAction { dark: shell.dark; text:panel.tr("Delete"); enabled:!shell.privateMode&&!vaultService.state.busy; onClicked:confirm.open() }
    }
    Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:panel.errorText(vaultService.state.error); color:shell.ink; wrapMode:Text.Wrap; Layout.fillWidth:true }
    Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:(vaultService.state.value || {}).password || ""; color:shell.ink }
    Repeater { model:vaultService.state.entries || []; delegate:Label { font.family: kyoFontFamily; textFormat:Text.PlainText; required property var modelData; text:modelData.username || ""; color:shell.ink } }
    Dialog { id:confirm; title:panel.tr("Delete saved credential?"); modal:true; standardButtons:Dialog.Yes|Dialog.Cancel; onAccepted:panel.request("credentials.delete") }
    Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:panel.tr("Addresses"); color:shell.ink; font.pixelSize:16 }
    GridLayout {
        columns:2; Layout.fillWidth:true
        Repeater {
            model:["id","name","line1","line2","city","region","postal_code","country","phone","email"]
            delegate:SettingsTextField {
                required property string modelData
                dark:shell.dark; placeholderText:panel.tr(({id:"Address label",name:"Full name",line1:"Street address",line2:"Apartment or additional address",city:"City",region:"State or region",postal_code:"Postal code",country:"Country",phone:"Phone",email:"Email"})[modelData]); Layout.fillWidth:true
                text:panel.addressForm[modelData] || ""
                onTextEdited: { let copy=Object.assign({},panel.addressForm); copy[modelData]=text; panel.addressForm=copy; }
            }
        }
    }
    Flow { Layout.fillWidth:true; spacing:6
        SettingsAction { dark:shell.dark; text:panel.tr("Save address"); onClicked:vaultService.request({op:"addresses.put",address:panel.addressForm}) }
        SettingsAction { dark:shell.dark; text:panel.tr("List addresses"); onClicked:vaultService.request({op:"addresses.list"}) }
        SettingsAction { dark:shell.dark; text:panel.tr("Fill address"); onClicked:vaultService.request({op:"addresses.fill",origin:origin.text,id:panel.addressForm.id}) }
        SettingsAction { dark:shell.dark; text:panel.tr("Delete address"); onClicked:vaultService.request({op:"addresses.delete",address:{id:panel.addressForm.id}}) }
    }
    Repeater {
        model:vaultService.state.entries || []
        delegate:SettingsAction { required property var modelData; visible:!!modelData.id; text:modelData.name || modelData.id || ""; dark:shell.dark; onClicked:panel.addressForm=modelData }
    }
    Item { Layout.fillHeight:true }
}

}
