// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: settings
    objectName: "settingsPanel"
    required property var shell
    property string category: "Appearance"
    color: shell.dark ? "#242326" : "#faf9fb"
    radius: 16
    border.width: 1
    border.color: shell.dark ? "#30ffffff" : "#22000000"
    clip: true
    function preference(key, value) {
        let prefs = JSON.parse(JSON.stringify(shell.browserState.preferences));
        prefs[key] = value;
        shell.send({
            type: "preferences",
            preferences: prefs
        });
    }
    Rectangle {
        width: 170
        height: parent.height
        color: shell.dark ? "#202024" : "#eeedf1"
        radius: 16
        Rectangle {
            anchors.right: parent.right
            width: 16
            height: parent.height
            color: parent.color
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 3
            Text {
                text: qsTr("Settings")
                color: shell.ink
                font.family: kyoFontFamily
                font.pixelSize: 17
                font.weight: Font.DemiBold
                Layout.leftMargin: 9
                Layout.topMargin: 12
                Layout.bottomMargin: 18
            }
            Repeater {
                model: [
                    {
                        name: "Appearance",
                        icon: "sliders-horizontal"
                    },
                    {
                        name: "Tabs & spaces",
                        icon: "panel-left"
                    },
                    {
                        name: "Search",
                        icon: "search"
                    },
                    {
                        name: "Privacy",
                        icon: "shield-check"
                    },
                    {
                        name: "Shortcuts",
                        icon: "corner-down-left"
                    },
                    {
                        name: "About Kyo",
                        icon: "globe"
                    }
                ]
                delegate: Button {
                    id: categoryButton
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 34
                    leftPadding: 9
                    rightPadding: 9
                    contentItem: RowLayout {
                        spacing: 9
                        Image {
                            source: "icons/" + (shell.dark ? "dark/" : "") + categoryButton.modelData.icon + ".svg"
                            sourceSize.width: 16
                            sourceSize.height: 16
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                        }
                        Text {
                            text: categoryButton.modelData.name
                            textFormat: Text.PlainText
                            font.family: kyoFontFamily
                            font.pixelSize: 12
                            font.weight: settings.category === text ? Font.Medium : Font.Normal
                            color: shell.ink
                            Layout.fillWidth: true
                        }
                    }
                    background: Rectangle {
                        radius: 6
                        color: settings.category === categoryButton.modelData.name ? (shell.dark ? "#45444d" : "#dcdde6") : categoryButton.hovered ? (shell.dark ? "#16ffffff" : "#08000000") : "transparent"
                    }
                    onClicked: settings.category = modelData.name
                }
            }
            Item {
                Layout.fillHeight: true
            }
            Text {
                text: "Kyo"
                color: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 11
                Layout.leftMargin: 9
                Layout.bottomMargin: 6
            }
        }
    }
    Loader {
        x: 170
        width: parent.width - 170
        height: parent.height
        sourceComponent: settings.category === "Appearance" ? appearance : settings.category === "Search" ? searchSettings : preferences
    }
    Component {
        id: appearance
        AppearancePanel {
            shell: settings.shell
            border.width: 0
            radius: 16
        }
    }
    Component {
        id: searchSettings
        SearchSettings { shell: settings.shell }
    }
    Component {
        id: preferences
        Item {
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 26
                spacing: 20
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: settings.category
                        font.family: kyoFontFamily
                        font.pixelSize: 21
                        font.weight: Font.DemiBold
                        color: shell.ink
                        Layout.fillWidth: true
                    }
                    KyoButton {
                        reducedMotion: shell.look.reduced_motion
                        symbol: "×"
                        text: qsTr("Close settings")
                        dark: shell.dark
                        onClicked: shell.panel = ""
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: settings.category === "Tabs & spaces" ? qsTr("A place for everything you’re working on.") : settings.category === "Privacy" ? qsTr("Keep control of your browsing data.") : settings.category === "Shortcuts" ? qsTr("Keep your hands on the keyboard.") : qsTr("An independent browser. A little more personal.")
                    color: shell.muted
                    font.family: kyoFontFamily
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                }
                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ColumnLayout {
                        width: settings.width - 222
                        spacing: 12
                        Repeater {
                            model: settings.category === "Tabs & spaces" ? [
                                {
                                    title: "Restore tabs on launch",
                                    detail: "Pick up where you left off.",
                                    key: "restore_session"
                                },
                                {
                                    title: "Show the sidebar",
                                    detail: "Keep your tabs within reach.",
                                    key: "sidebar_visible"
                                }
                            ] : settings.category === "Privacy" ? [
                                {
                                    title: "Clean copied links",
                                    detail: "Remove known tracking parameters when copying an address.",
                                    key: "clean_copied_links"
                                }
                            ] : []
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: Math.max(66, detailText.implicitHeight + 39)
                                radius: 9
                                color: shell.dark ? "#2e2d32" : "#f0eff3"
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 18
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 4
                                        Text {
                                            text: modelData.title
                                            color: shell.ink
                                            font.family: kyoFontFamily
                                            font.pixelSize: 13
                                        }
                                        Text {
                                            id: detailText
                                            text: modelData.detail
                                            color: shell.muted
                                            font.family: kyoFontFamily
                                            font.pixelSize: 11
                                            wrapMode: Text.WordWrap
                                            Layout.fillWidth: true
                                        }
                                    }
                                    KyoSwitch {
                                        dark: shell.dark
                                        checked: !!shell.browserState.preferences[modelData.key]
                                        onToggled: settings.preference(modelData.key, checked)
                                    }
                                }
                            }
                        }
                        RowLayout {
                            visible: settings.category === "Tabs & spaces"
                            Layout.fillWidth: true
                            Text {
                                text: qsTr("Search engine")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            KyoCombo {
                                dark: shell.dark
                                model: ["DuckDuckGo", "Brave", "Google"].concat((shell.browserState.preferences.custom_search_engines || []).map(e => e.name))
                                currentIndex: ["duckduckgo", "brave", "google"].concat((shell.browserState.preferences.custom_search_engines || []).map(e => "custom:" + e.keyword)).indexOf(shell.browserState.preferences.search)
                                onActivated: settings.preference("search", ["duckduckgo", "brave", "google"].concat((shell.browserState.preferences.custom_search_engines || []).map(e => "custom:" + e.keyword))[currentIndex])
                            }
                        }
                        RowLayout {
                            visible: settings.category === "Tabs & spaces"
                            Layout.fillWidth: true
                            Text {
                                text: qsTr("After closing a tab")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            KyoCombo {
                                dark: shell.dark
                                model: [qsTr("Previously active"), qsTr("Tab above"), qsTr("Tab below")]
                                currentIndex: ["recent", "above", "below"].indexOf(shell.browserState.preferences.after_closing_tab || "recent")
                                onActivated: settings.preference("after_closing_tab", ["recent", "above", "below"][currentIndex])
                            }
                        }
                        RowLayout {
                            visible: settings.category === "Tabs & spaces"
                            Layout.fillWidth: true
                            Text {
                                text: qsTr("Reopen pins at their saved address")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            KyoSwitch {
                                dark: shell.dark
                                checked: shell.browserState.preferences.pinned_reopen_at_home !== false
                                onToggled: settings.preference("pinned_reopen_at_home", checked)
                            }
                        }
                        RowLayout {
                            visible: settings.category === "Tabs & spaces"
                            Layout.fillWidth: true
                            Text {
                                text: qsTr("New tab position")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            KyoCombo {
                                dark: shell.dark
                                model: [qsTr("Top"), qsTr("Bottom"), qsTr("After current tab")]
                                currentIndex: ["top", "bottom", "next"].indexOf(shell.browserState.preferences.new_tab_position || "bottom")
                                onActivated: settings.preference("new_tab_position", ["top", "bottom", "next"][currentIndex])
                            }
                        }
                        PreferenceRow {
                            shell: settings.shell
                            visible: settings.category === "Tabs & spaces"
                            setting: "new_tab_opens"
                            label: qsTr("New tab opens")
                            choices: [qsTr("New tab page"), qsTr("Command bar")]
                            values: ["page", "command"]
                        }
                        PreferenceRow {
                            shell: settings.shell
                            visible: settings.category === "Tabs & spaces"
                            setting: "tab_switcher_order"
                            label: qsTr("Tab switcher order")
                            choices: [qsTr("Recently used"), qsTr("Tab order")]
                            values: ["recent", "inOrder"]
                        }
                        PreferenceRow {
                            shell: settings.shell
                            visible: settings.category === "Privacy"
                            setting: "history_suggestions"
                            label: qsTr("Include history in address suggestions")
                        }
                        RowLayout {
                            visible: settings.category === "Tabs & spaces"
                            Layout.fillWidth: true
                            Text {
                                text: qsTr("Space icon")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            Repeater {
                                model: ["home", "briefcase", "book", "coffee", "globe", "circle"]
                                delegate: KyoButton {
     reducedMotion: shell.look.reduced_motion
                                    required property string modelData
                                    objectName: "spaceIcon-" + modelData
                                    symbol: modelData
                                    text: qsTr("Space icon: %1").arg(modelData)
                                    dark: shell.dark
                                    selected: shell.space && shell.space.symbol === modelData
                                    size: 30
                                    onClicked: shell.send({type: "space_symbol", id: shell.browserState.active_space, symbol: modelData})
                                }
                            }
                        }
                        RowLayout {
                            visible: settings.category === "Tabs & spaces"
                            Layout.fillWidth: true
                            Text {
                                text: qsTr("Tab layout")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            KyoCombo {
                                dark: shell.dark
                                model: ["Down the side", "Across the top"]
                                currentIndex: shell.horizontalTabs ? 1 : 0
                                onActivated: settings.preference("tab_layout", currentIndex ? "horizontal" : "vertical")
                            }
                        }
                        RowLayout {
                            visible: settings.category === "Tabs & spaces"
                            Layout.fillWidth: true
                            Text {
                                text: qsTr("Put inactive tabs to sleep")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            KyoCombo {
                                dark: shell.dark
                                model: ["Never", "After 5 minutes", "After 15 minutes", "After 30 minutes", "After 1 hour"]
                                currentIndex: [0, 5, 15, 30, 60].indexOf(shell.browserState.preferences.sleep_minutes)
                                onActivated: settings.preference("sleep_minutes", [0, 5, 15, 30, 60][currentIndex])
                            }
                        }
                        Repeater {
                            model: settings.category === "Shortcuts" ? [["Search or enter address", "Ctrl L"], ["Switch tabs", "Ctrl K"], ["New tab", "Ctrl T"], ["Close tab", "Ctrl W"], ["Reopen closed tab", "Ctrl Shift T"], ["Bookmark page", "Ctrl D"], ["Switch tab layout", "Ctrl Shift S"], ["Copy clean address", "Ctrl Shift C"], ["Settings", "Ctrl ,"]] : []
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 32
                                Text {
                                    text: modelData[0]
                                    font.family: kyoFontFamily
                                    font.pixelSize: 12
                                    color: shell.ink
                                    Layout.fillWidth: true
                                }
                                Rectangle {
                                    implicitWidth: shortcut.implicitWidth + 14
                                    implicitHeight: 24
                                    radius: 5
                                    color: shell.dark ? "#36353b" : "#eeedf1"
                                    Text {
                                        id: shortcut
                                        anchors.centerIn: parent
                                        text: Qt.platform.os === "osx" ? modelData[1].replace("Ctrl Shift", "⇧⌘").replace("Ctrl", "⌘").replace(/ /g, "") : modelData[1]
                                        color: shell.muted
                                        font.family: kyoFontFamily
                                        font.pixelSize: 11
                                    }
                                }
                            }
                        }
                        Text {
                            visible: settings.category === "Privacy"
                            Layout.fillWidth: true
                            text: qsTr("Spaces share this profile’s sign-ins. Open a separate profile to keep cookies and storage apart. Private windows do not save shell history.")
                            color: shell.muted
                            font.family: kyoFontFamily
                            font.pixelSize: 12
                            wrapMode: Text.WordWrap
                        }
                        KyoAction {
                            reducedMotion: shell.look.reduced_motion
                            visible: settings.category === "Privacy"
                            Layout.preferredWidth: 190
                            text: qsTr("Site permissions & blocking…")
                            dark: shell.dark
                            onClicked: shell.nativeAction("engine_settings")
                        }
                        KyoAction {
                            reducedMotion: shell.look.reduced_motion
                            visible: settings.category === "Privacy"
                            Layout.preferredWidth: 150
                            text: qsTr("New private window")
                            dark: shell.dark
                            onClicked: shell.nativeAction("private_window")
                        }
                        Text {
                            visible: settings.category === "About Kyo"
                            text: "Kyo"
                            color: shell.ink
                            font.family: kyoFontFamily
                            font.pixelSize: 38
                            font.weight: Font.DemiBold
                        }
                        Text {
                            visible: settings.category === "About Kyo"
                            text: qsTr("Built on Ladybird’s independent web engine.\nRust state core · Native Qt interface")
                            color: shell.muted
                            font.family: kyoFontFamily
                            font.pixelSize: 13
                            lineHeight: 1.6
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }
    }
}
