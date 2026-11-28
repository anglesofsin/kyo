import QtQuick
import "SettingsLocale.js" as SettingsLocale
import QtQuick.Controls.Basic
import QtQuick.Layouts
ColumnLayout {
    id: panel
    required property var shell
    function tr(value) { let language=shell.browserState.preferences.ui_language || "system"; return SettingsLocale.text(value, language === "system" ? Qt.locale().name : language); }
    required property string category
    readonly property var engineSnapshot:backend.engineState
    function change(action,value) { backend.engineSettings({action:action,value:value}); }
    Component.onCompleted:backend.engineSettings({action:"refresh"})
    Label { font.family: kyoFontFamily; textFormat:Text.PlainText; visible:!panel.engineSnapshot.available; text:panel.tr("Available in the complete browser."); color:shell.muted }
    Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:panel.engineSnapshot.error || ""; visible:!!text; color:shell.ink; wrapMode:Text.Wrap; Layout.fillWidth:true }
    ColumnLayout { visible:!!panel.engineSnapshot.available; Layout.fillWidth:true
        KyoSwitch { reducedMotion: shell.look.reduced_motion; dark:shell.dark; Layout.fillWidth:true; visible:panel.category==="privacy"; text:panel.tr("Global Privacy Control"); checked:!!panel.engineSnapshot.gpc; onClicked:panel.change("gpc",checked) }
        KyoSwitch { reducedMotion: shell.look.reduced_motion; dark:shell.dark; Layout.fillWidth:true; visible:panel.category==="privacy"; text:panel.tr("Block unwanted content"); checked:!!panel.engineSnapshot.contentBlocker; onClicked:panel.change("contentBlocker",checked) }
        ColumnLayout {
            visible: panel.category === "privacy"
            Layout.fillWidth: true
            Text {
                text: qsTr("Native ad and tracker blocking")
                color: shell.ink
                font.family: kyoFontFamily
                font.pixelSize: 14
            }
            Text {
                text: qsTr("Ladybird uses a native Rust filter engine. This is not the uBlock Origin extension.")
                color: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 11
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
            KyoSwitch {
                text: qsTr("Update filter lists automatically")
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                checked: !!panel.engineSnapshot.filterUpdates
                Layout.fillWidth: true
                onToggled: panel.change("filterUpdates", checked)
            }
            Repeater {
                model: panel.engineSnapshot.filterLists || []
                delegate: KyoSwitch {
                    required property var modelData
                    text: modelData.name
                    checked: modelData.enabled
                    dark: shell.dark
                    reducedMotion: shell.look.reduced_motion
                    Layout.fillWidth: true
                    onToggled: backend.engineSettings({action: "filterList", id: modelData.id, value: checked})
                }
            }
            KyoSwitch {
                text: qsTr("Block on current site") + (panel.engineSnapshot.blockingSite ? " · " + panel.engineSnapshot.blockingSite : "")
                checked: !!panel.engineSnapshot.blockingSiteEnabled
                enabled: !!panel.engineSnapshot.blockingCanToggle
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                Layout.fillWidth: true
                onToggled: panel.change("blockingSite", checked)
            }
            Text {
                text: qsTr("Blocked resources on this page: %1").arg(panel.engineSnapshot.blockedCount || 0)
                color: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 11
            }
            ScrollView {
                Layout.fillWidth: true
                Layout.preferredHeight: 120
                TextArea {
                    id: customFilters
                    text: panel.engineSnapshot.customFilters || ""
                    placeholderText: qsTr("Custom blocking filters")
                    color: shell.ink
                    font.family: kyoFontFamily
                    font.pixelSize: 12
                    wrapMode: TextEdit.Wrap
                    background: Rectangle { color: shell.dark ? "#303030" : "white"; radius: 6 }
                }
            }
            KyoAction {
                text: qsTr("Save custom filters")
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: panel.change("customFilters", customFilters.text)
            }
        }
        SettingsTextField { dark: shell.dark; id:languages; visible:panel.category==="languages"; text:(panel.engineSnapshot.languages||[]).join(", "); placeholderText:"pt-BR, en"; Layout.fillWidth:true }
        SettingsAction { dark: shell.dark; visible:panel.category==="languages"; text:panel.tr("Apply page languages"); onClicked:panel.change("languages",languages.text) }
        SettingsAction { dark: shell.dark; visible:panel.category==="downloads"; text:panel.tr("Choose download folder…"); onClicked:panel.change("downloadDirectory",null) }
        Label { font.family: kyoFontFamily; textFormat:Text.PlainText; visible:panel.category==="downloads"; text:panel.engineSnapshot.downloadDirectory||""; color:shell.ink; Layout.fillWidth:true; wrapMode:Text.Wrap }
        KyoSwitch { reducedMotion: shell.look.reduced_motion; dark:shell.dark; Layout.fillWidth:true; visible:panel.category==="downloads"; text:panel.tr("Ask where to save files"); checked:!!panel.engineSnapshot.askDownloadPath; onClicked:panel.change("askDownloadPath",checked) }
        ColumnLayout {
            visible:panel.category === "search"; Layout.fillWidth:true
            Repeater {
                model: panel.engineSnapshot.engines || []
                delegate: RowLayout {
                    required property var modelData
                    Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:modelData.name; color:shell.ink; Layout.fillWidth:true }
                    SettingsAction { dark: shell.dark; text:panel.tr("Use"); onClicked:backend.engineSettings({action:"selectEngine",name:modelData.name}) }
                    SettingsAction { dark: shell.dark; text:panel.tr("Remove"); visible:!!modelData.custom; onClicked:backend.engineSettings({action:"removeEngine",name:modelData.name}) }
                }
            }
            SettingsTextField { dark: shell.dark; id:engineName; placeholderText:panel.tr("Search engine name"); Layout.fillWidth:true }
            SettingsTextField { dark: shell.dark; id:engineUrl; placeholderText:"https://example.com/search?q={}"; Layout.fillWidth:true }
            SettingsAction { dark: shell.dark; text:panel.tr("Save custom engine"); onClicked:backend.engineSettings({action:"saveEngine",name:engineName.text,url:engineUrl.text}) }
        }
        RowLayout {
            visible:panel.category === "navigation"
            Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:panel.tr("Default page zoom"); color:shell.ink }
            SpinBox { from:25; to:500; stepSize:25; value:Math.round((panel.engineSnapshot.zoom || 1)*100); onValueModified:panel.change("zoom",value/100) }
        }
        ColumnLayout {
            visible:panel.category === "permissions" || panel.category === "privacy"
            Layout.fillWidth:true
            Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:panel.tr("Browsing data"); color:shell.ink; font.pixelSize:15 }
            SettingsAction { dark:shell.dark; text:panel.tr("Inspect stored data"); enabled:!panel.engineSnapshot.dataBusy; onClicked:panel.change("inspectData",null) }
            Label { font.family: kyoFontFamily; textFormat:Text.PlainText; color:shell.muted; visible:panel.engineSnapshot.cacheBytes !== undefined; text:panel.tr("Cache")+": "+((panel.engineSnapshot.cacheBytes||0)/1048576).toFixed(1)+" MiB · "+panel.tr("Site data")+": "+((panel.engineSnapshot.siteBytes||0)/1048576).toFixed(1)+" MiB"; Layout.fillWidth:true; wrapMode:Text.Wrap }
            KyoSwitch { reducedMotion: shell.look.reduced_motion; dark:shell.dark; Layout.fillWidth:true; id:clearCache; text:panel.tr("Cache"); checked:true }
            KyoSwitch { reducedMotion: shell.look.reduced_motion; dark:shell.dark; Layout.fillWidth:true; id:clearHistory; text:panel.tr("History"); checked:false }
            KyoSwitch { reducedMotion: shell.look.reduced_motion; dark:shell.dark; Layout.fillWidth:true; id:clearSites; text:panel.tr("Cookies and site data"); checked:false }
            SettingsAction { dark:shell.dark; text:panel.tr("Clear selected data…"); enabled:!panel.engineSnapshot.dataBusy && (clearCache.checked||clearHistory.checked||clearSites.checked); onClicked:clearConfirm.open() }
            Label { font.family: kyoFontFamily; textFormat:Text.PlainText; visible:!!panel.engineSnapshot.cleared; color:shell.ink; text:panel.tr("Selected data cleared.") }
        }
        ColumnLayout {
            visible:panel.category === "permissions"
            Layout.fillWidth:true
            Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:panel.engineSnapshot.siteOrigin || ""; color:shell.ink; Layout.fillWidth:true; wrapMode:Text.Wrap }
            Repeater {
                model:panel.engineSnapshot.sitePermissions || []
                delegate:RowLayout {
                    required property var modelData
                    Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:modelData.name; color:shell.ink; Layout.fillWidth:true }
                    KyoCombo {
                        reducedMotion: shell.look.reduced_motion
                        dark:shell.dark; model:[panel.tr("Ask"),panel.tr("Allow"),panel.tr("Allow once"),panel.tr("Block")]
                        currentIndex:Math.max(0,[-1,0,1,2].indexOf(modelData.decision))
                        onActivated:backend.engineSettings({action:"sitePermission",name:modelData.name,value:[-1,0,1,2][currentIndex]})
                    }
                }
            }
            SettingsAction { dark:shell.dark; text:panel.tr("Reset this site's permissions"); onClicked:panel.change("resetSitePermissions",null) }
        }
        Repeater { model:panel.category==="permissions" ? panel.engineSnapshot.permissions||[] : []; delegate:KyoSwitch { reducedMotion: shell.look.reduced_motion; dark:shell.dark; Layout.fillWidth:true; required property var modelData; text:panel.tr("Block ")+modelData.name; checked:modelData.blocked; onClicked:backend.engineSettings({action:"permission",name:modelData.name,value:checked}) } }
    }
    Dialog {
        id:clearConfirm; implicitWidth:360; title:panel.tr("Clear selected browsing data?"); modal:true; standardButtons:Dialog.Yes|Dialog.Cancel
        contentItem:Label { font.family: kyoFontFamily; textFormat:Text.PlainText; text:panel.tr("Deleting cookies and site data may sign you out of websites. This cannot be undone."); wrapMode:Text.Wrap }
        onAccepted:backend.engineSettings({action:"clearData",cache:clearCache.checked,history:clearHistory.checked,siteData:clearSites.checked})
    }
}
