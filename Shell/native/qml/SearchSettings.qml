// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: panel
    required property var shell
    objectName: "searchSettings"
    color: shell.dark ? "#242527" : "#fafaf9"
    radius: 16
    readonly property var engines: shell.browserState.preferences ? shell.browserState.preferences.custom_search_engines || [] : []
    readonly property var engineNames: [qsTr("DuckDuckGo"), qsTr("Brave"), qsTr("Google")].concat(engines.map(e => e.name))
    readonly property var engineIds: ["duckduckgo", "brave", "google"].concat(engines.map(e => "custom:" + e.keyword))
    function saveEngines(engines, selected) {
        const preferences = Object.assign({}, shell.browserState.preferences);
        preferences.custom_search_engines = engines;
        preferences.search = selected;
        shell.send({type: "preferences", preferences: preferences});
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 14
        RowLayout {
            Text {
                text: qsTr("Search")
                font.family: kyoFontFamily
                font.pixelSize: 21
                font.weight: Font.DemiBold
                color: shell.ink
                Layout.fillWidth: true
            }
            KyoButton {
                symbol: "×"
                text: qsTr("Close settings")
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: shell.panel = ""
            }
        }
        PreferenceRow {
            shell: panel.shell
            setting: "search"
            label: qsTr("Default search engine")
            choices: panel.engineNames
            values: panel.engineIds
        }
        Text {
            text: qsTr("Add a search URL containing {query}. Use @keyword followed by your search in the address field.")
            textFormat: Text.PlainText
            color: shell.muted
            font.family: kyoFontFamily
            font.pixelSize: 12
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
        }
        TextField {
            id: name
            objectName: "searchEngineName"
            Layout.fillWidth: true
            placeholderText: qsTr("Name")
            Accessible.name: qsTr("Search engine name")
            font.family: kyoFontFamily
            font.pixelSize: 13
            color: shell.ink
            selectByMouse: true
            background: Rectangle { radius: 7; color: shell.dark ? "#353039" : "#eeebf1"; border.width: 1; border.color: name.activeFocus ? "#8097b8" : "transparent" }
        }
        TextField {
            id: keyword
            objectName: "searchEngineKeyword"
            Layout.fillWidth: true
            placeholderText: qsTr("Keyword, for example docs")
            Accessible.name: qsTr("Search keyword")
            font.family: kyoFontFamily
            font.pixelSize: 13
            color: shell.ink
            selectByMouse: true
            background: Rectangle { radius: 7; color: shell.dark ? "#353039" : "#eeebf1"; border.width: 1; border.color: keyword.activeFocus ? "#8097b8" : "transparent" }
        }
        TextField {
            id: url
            objectName: "searchEngineUrl"
            Layout.fillWidth: true
            placeholderText: "https://example.com/search?q={query}"
            Accessible.name: qsTr("Search URL template")
            font.family: kyoFontFamily
            font.pixelSize: 13
            color: shell.ink
            selectByMouse: true
            background: Rectangle { radius: 7; color: shell.dark ? "#353039" : "#eeebf1"; border.width: 1; border.color: url.activeFocus ? "#8097b8" : "transparent" }
        }
        KyoAction {
            objectName: "saveSearchEngine"
            text: panel.engines.some(e => e.keyword === keyword.text.trim()) ? qsTr("Update engine") : qsTr("Add engine")
            dark: shell.dark
            reducedMotion: shell.look.reduced_motion
            enabled: name.text.trim().length > 0 && keyword.text.trim().length > 0 && url.text.includes("{query}")
            onClicked: {
                const item = {name: name.text.trim(), keyword: keyword.text.trim(), url: url.text.trim()};
                const engines = panel.engines.filter(e => e.keyword !== item.keyword);
                engines.push(item);
                panel.saveEngines(engines, shell.browserState.preferences.search);
            }
        }
        ListView {
            id: enginesList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            reuseItems: true
            model: panel.engines
            ScrollBar.vertical: ScrollBar {}
            delegate: ItemDelegate {
                id: entry
                required property var modelData
                width: enginesList.width
                height: 40
                hoverEnabled: true
                background: Rectangle { radius: 7; color: entry.hovered ? (shell.dark ? "#18ffffff" : "#0d000000") : "transparent" }
                contentItem: RowLayout {
                    Text {
                        text: entry.modelData.name + "  @" + entry.modelData.keyword
                        textFormat: Text.PlainText
                        color: shell.ink
                        font.family: kyoFontFamily
                        font.pixelSize: 12
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    KyoButton {
                        symbol: "×"
                        size: 24
                        text: qsTr("Remove search engine")
                        dark: shell.dark
                        reducedMotion: shell.look.reduced_motion
                        onClicked: {
                            const selected = shell.browserState.preferences.search;
                            panel.saveEngines(panel.engines.filter(e => e.keyword !== entry.modelData.keyword), selected === "custom:" + entry.modelData.keyword ? "duckduckgo" : selected);
                        }
                    }
                }
                onClicked: {
                    name.text = modelData.name;
                    keyword.text = modelData.keyword;
                    url.text = modelData.url;
                }
            }
        }
    }
}
