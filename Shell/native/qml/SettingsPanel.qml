// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import "SettingsLocale.js" as SettingsLocale
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: settings
    objectName: "settingsPanel"
    required property var shell
    property string category: "appearance"
    property var visits: []
    property int visitIndex: -1
    property bool restoringVisit: false
    property bool navigationReady: false
    readonly property bool canGoBack: visitIndex > 0
    readonly property bool canGoForward: visitIndex >= 0 && visitIndex < visits.length - 1
    Component.onCompleted: { visits = [category]; visitIndex = 0; navigationReady = true; }
    function navigateHistory(forward) {
        const next = visitIndex + (forward ? 1 : -1);
        if (next < 0 || next >= visits.length) return;
        restoringVisit = true;
        visitIndex = next;
        category = visits[next];
        restoringVisit = false;
    }
    property var scrollPositions: ({})
    property string previousCategory: "appearance"
    property var paneScroll: null
    function rememberAndRestoreScroll() {
        if (paneScroll && paneScroll.contentItem) scrollPositions[previousCategory] = paneScroll.contentItem.contentY;
        previousCategory = category;
        Qt.callLater(function() {
            if (paneScroll && paneScroll.contentItem) {
                const maximum = Math.max(0, paneScroll.contentHeight - paneScroll.availableHeight);
                paneScroll.contentItem.contentY = Math.max(0, Math.min(maximum, scrollPositions[category] || 0));
            }
        });
    }
    readonly property string uiLanguage: shell.browserState.preferences.ui_language || "system"
    readonly property bool portuguese: uiLanguage === "pt-BR" || (uiLanguage === "system" && Qt.locale().name.toLowerCase().startsWith("pt"))
    function tr(en, pt) { return portuguese ? (pt || SettingsLocale.text(en,"pt-BR")) : en; }
    // Preserve callers using the original category names; internal IDs stay locale-independent.
    onCategoryChanged: {
        const aliases = {"Appearance":"appearance", "Tabs & spaces":"tabs", "Privacy":"privacy", "Shortcuts":"shortcuts", "About Kyo":"about", "Search":"search"};
        if (aliases[category]) { category = aliases[category]; return; }
        rememberAndRestoreScroll();
        if (navigationReady && !restoringVisit && visits[visitIndex] !== category) {
            visits = visits.slice(0, visitIndex + 1).concat([category]);
            visitIndex = visits.length - 1;
        }
    }
    readonly property var categories: backend.presentation.categories || []
    readonly property var categoryIds: categories.length ? categories.map(c => c.id) : ["appearance", "tabs", "shortcuts", "profiles", "search", "privacy", "passwords", "downloads", "navigation", "accessibility", "languages", "permissions", "about"]
    function categoryInfo(id) { return categories.find(c => c.id === id) || ({}); }
    readonly property int sidebarWidth: width < 680 ? 138 : (backend.presentation.metrics || {}).settings_sidebar || 214
    function categoryName(id) {
        const item = categoryInfo(id);
        if (item.title) return portuguese ? item.title_pt : item.title;
        return ({
            appearance: settings.tr("Appearance", "Aparência"), tabs: settings.tr("Tabs & spaces", "Guias e espaços"),
            shortcuts: settings.tr("Keyboard shortcuts", "Atalhos do teclado"), profiles: settings.tr("Profiles & local backup", "Perfis e backup local"),
            search: settings.tr("Search", "Pesquisa"), privacy: settings.tr("Privacy & security", "Privacidade e segurança"),
            passwords: settings.tr("Passwords & autofill", "Senhas e preenchimento automático"), downloads: settings.tr("Downloads", "Downloads"),
            navigation: settings.tr("Tabs & navigation", "Abas e navegação"), accessibility: settings.tr("Accessibility", "Acessibilidade"),
            languages: settings.tr("Languages", "Idiomas"), permissions: settings.tr("Permissions & data", "Permissões e dados"),
            about: settings.tr("About Kyo", "Sobre o Kyo")
        })[id] || id;
    }
    function searchTerms(id) {
        if (categoryInfo(id).keywords) return categoryInfo(id).keywords;
        return ({appearance:"theme colors tema cores", tabs:"session restore sleep pinned sessões restaurar suspensão fixadas", shortcuts:"keyboard keys Ctrl Alt F5 atalhos teclado",profiles:"backup export import perfis importar exportar", search:"Google DuckDuckGo Brave engines mecanismo keyword palavra-chave",privacy:"tracking history cookies rastreamento histórico",passwords:"credentials login password autofill senhas preencher",downloads:"folder files pasta arquivos",navigation:"sidebar URL address zoom endereço barra",accessibility:"contrast motion transparency scale contraste movimento transparência escala",languages:"language português english idioma",permissions:"site microphone location notifications cache data microfone localização notificações dados",about:"version commit license versão licença"})[id] || "";
    }
    color: shell.dark ? "#1e1e1e" : "#f2f2f2"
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
        width: settings.sidebarWidth
        height: parent.height
        color: shell.dark ? "#252525" : "#e9e9e9"
        radius: 16
        Rectangle {
            anchors.right: parent.right
            width: 16
            height: parent.height
            color: parent.color
        }
        ScrollView {
            id: categoryScroll
            anchors.fill: parent
            anchors.margins: 10
            clip: true
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ColumnLayout {
            width: categoryScroll.availableWidth
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 9
                Layout.topMargin: 12
                Layout.bottomMargin: 18
                spacing: 2
                Text {
                    text: settings.tr("Settings", "Configurações")
                    color: shell.ink
                    font.family: kyoFontFamily
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                KyoButton {
                    objectName: "settingsBack"
                    visible: settings.sidebarWidth >= 180
                    symbol: "‹"
                    size: 24
                    dark: shell.dark
                    reducedMotion: shell.look.reduced_motion
                    text: qsTr("Back in settings")
                    enabled: settings.canGoBack
                    onClicked: settings.navigateHistory(false)
                }
                KyoButton {
                    objectName: "settingsForward"
                    visible: settings.sidebarWidth >= 180
                    symbol: "›"
                    size: 24
                    dark: shell.dark
                    reducedMotion: shell.look.reduced_motion
                    text: qsTr("Forward in settings")
                    enabled: settings.canGoForward
                    onClicked: settings.navigateHistory(true)
                }
            }
            TextField {
                id: categorySearch
                Layout.fillWidth: true
                placeholderText: settings.tr("Find a setting", "Buscar uma configuração")
                Accessible.name: placeholderText
                color: shell.ink
                font.family: kyoFontFamily
                font.pixelSize: 12
                background: Rectangle {
                    radius: 6
                    color: shell.dark ? "#303036" : "#ffffff"
                    border.width: categorySearch.activeFocus ? 1 : 0
                    border.color: shell.ink
                }
            }
            Repeater {
                model: settings.categoryIds
                delegate: Button {
                    id: categoryButton
                    objectName: "settingsCategory-" + modelData
                    required property string modelData
                    readonly property string label: settings.categoryName(modelData)
                    visible: !categorySearch.text || (label + " " + settings.searchTerms(modelData)).toLocaleLowerCase().includes(categorySearch.text.toLocaleLowerCase())
                    Layout.fillWidth: true
                    implicitHeight: Math.max(32, categoryLabel.implicitHeight + 12)
                    topPadding: 6
                    bottomPadding: 6
                    leftPadding: 33
                    rightPadding: 9
                    Accessible.name: label
                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 7
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20
                        height: 20
                        radius: 5
                        color: settings.categoryInfo(categoryButton.modelData).tint || "#8e8e93"
                        Image {
                            anchors.centerIn: parent
                            width: 11; height: 11
                            sourceSize.width: 22; sourceSize.height: 22
                            source: "icons/dark/" + (settings.categoryInfo(categoryButton.modelData).icon || ({appearance:"sliders-horizontal",tabs:"panel-left",shortcuts:"corner-down-left",profiles:"folder",search:"search",privacy:"shield-check",passwords:"shield-check",downloads:"download",navigation:"panel-left",accessibility:"sliders-horizontal",languages:"globe",permissions:"shield-check",about:"globe"})[categoryButton.modelData]) + ".png"
                            Accessible.ignored: true
                        }
                    }
                    contentItem: Text {
                        id: categoryLabel
                        objectName: "settingsCategoryLabel-" + categoryButton.modelData
                        verticalAlignment: Text.AlignVCenter
                        text: categoryButton.label
                        wrapMode: Text.WordWrap
                        font.family: kyoFontFamily
                        font.pixelSize: 12
                        font.weight: settings.category === categoryButton.modelData ? Font.DemiBold : Font.Normal
                        color: shell.ink
                    }
                    background: Rectangle {
                        radius: 6
                        border.width: categoryButton.activeFocus ? 1 : 0
                        border.color: shell.ink
                        color: settings.category === categoryButton.modelData ? (shell.dark ? "#3a3a3c" : "#d6d6d8") : categoryButton.hovered ? (shell.dark ? "#16ffffff" : "#08000000") : "transparent"
                    }
                    onClicked: settings.category = modelData
                }
            }
            Item {
                Layout.fillHeight: true
            }
        }
    }
    }
    Loader {
        id: settingsContent
        onLoaded: sectionFade.restart()
        NumberAnimation { id: sectionFade; target: settingsContent; property: "opacity"; from: shell.look.reduced_motion ? 1 : 0.5; to: 1; duration: shell.look.reduced_motion ? 0 : 100 }
        x: settings.sidebarWidth
        width: parent.width - settings.sidebarWidth
        height: parent.height
        sourceComponent: settings.category === "appearance" ? appearance : settings.category === "shortcuts" ? shortcutEditor : settings.category === "passwords" ? vaultEditor : settings.category === "search" ? searchSettings : preferences
    }
    Component {
        id: vaultEditor
        VaultPanel { shell: settings.shell }
    }
    Component {
        id: shortcutEditor
        ShortcutsPanel { shell: settings.shell; backend: settings.shell.shortcutBackend }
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
                        text: settings.categoryName(settings.category)
                        font.family: kyoFontFamily
                        font.pixelSize: 21
                        font.weight: Font.DemiBold
                        color: shell.ink
                        Layout.fillWidth: true
                    }
                    KyoAction {
                        reducedMotion: shell.look.reduced_motion
                        text: settings.tr("Close settings", "Fechar configurações")
                        dark: shell.dark
                        onClicked: shell.panel = ""
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: (settings.category === "tabs" || settings.category === "navigation") ? settings.tr("A place for everything you’re working on.", "Um lugar para tudo em que você está trabalhando.") : settings.category === "privacy" ? settings.tr("Keep control of your browsing data.", "Mantenha o controle dos seus dados de navegação.") : settings.category === "shortcuts" ? settings.tr("Keep your hands on the keyboard.", "Continue usando o teclado.") : settings.tr("An independent browser. A little more personal.", "Um navegador independente. Um pouco mais pessoal.")
                    color: shell.muted
                    font.family: kyoFontFamily
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                }
                ScrollView {
                    id: settingsScroll
                    Component.onCompleted: { settings.paneScroll = settingsScroll; settings.rememberAndRestoreScroll(); }
                    Component.onDestruction: if (settings.paneScroll === settingsScroll) settings.paneScroll = null
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ColumnLayout {
                        RoutesPanel {
                            shell: settings.shell
                            visible: settings.category === "navigation"
                        }
                        width: settingsScroll.availableWidth
                        spacing: 12
                        Repeater {
                            model: (settings.category === "tabs" || settings.category === "navigation") ? [
                                {
                                    title: settings.tr("Restore tabs on launch", "Restaurar guias ao iniciar"),
                                    detail: settings.tr("Pick up where you left off.", "Continue de onde parou."),
                                    key: "restore_session"
                                },
                                {
                                    title: settings.tr("Keep sidebar visible", "Manter barra lateral visível"),
                                    detail: settings.tr("Turn off for a page-only view; hover at the side to reveal floating tabs.", "Desative para ver só a página; passe o mouse na borda para revelar a barra flutuante."),
                                    key: "sidebar_visible"
                                }
                            ] : settings.category === "privacy" ? [
                                {
                                    title: settings.tr("Clean copied links", "Limpar links copiados"),
                                    detail: settings.tr("Remove known tracking parameters when copying an address.", "Remova parâmetros conhecidos de rastreamento ao copiar um endereço."),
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
                                            Layout.fillWidth: true
                                            wrapMode: Text.WordWrap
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
                                        reducedMotion: shell.look.reduced_motion
                                        dark: shell.dark
                                        checked: !!shell.browserState.preferences[modelData.key]
                                        onToggled: settings.preference(modelData.key, checked)
                                    }
                                }
                            }
                        }
                        RowLayout {
                            visible: (settings.category === "tabs" || settings.category === "navigation") || settings.category === "search"
                            Layout.fillWidth: true
                            Text {
                                text: settings.tr("Search engine", "Mecanismo de pesquisa")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            KyoCombo {
                                reducedMotion: shell.look.reduced_motion
                                dark: shell.dark
                                model: ["DuckDuckGo", "Brave", "Google"].concat((shell.browserState.preferences.custom_search_engines || []).map(e => e.name))
                                currentIndex: ["duckduckgo", "brave", "google"].concat((shell.browserState.preferences.custom_search_engines || []).map(e => "custom:" + e.keyword)).indexOf(shell.browserState.preferences.search)
                                onActivated: settings.preference("search", ["duckduckgo", "brave", "google"].concat((shell.browserState.preferences.custom_search_engines || []).map(e => "custom:" + e.keyword))[currentIndex])
                            }
                        }
                        RowLayout {
                            visible: (settings.category === "tabs" || settings.category === "navigation")
                            Layout.fillWidth: true
                            Text {
                                text: settings.tr("After closing a tab", "Ao fechar uma guia")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            KyoCombo {
                                reducedMotion: shell.look.reduced_motion
                                dark: shell.dark
                                model: [settings.tr("Previously active", "Anteriormente ativa"), settings.tr("Tab above", "Guia acima"), settings.tr("Tab below", "Guia abaixo")]
                                currentIndex: ["recent", "above", "below"].indexOf(shell.browserState.preferences.after_closing_tab || "recent")
                                onActivated: settings.preference("after_closing_tab", ["recent", "above", "below"][currentIndex])
                            }
                        }
                        RowLayout {
                            visible: (settings.category === "tabs" || settings.category === "navigation")
                            Layout.fillWidth: true
                            Text {
                                text: settings.tr("Reopen pins at their saved address", "Reabrir guias fixadas no endereço salvo")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            KyoSwitch {
                                reducedMotion: shell.look.reduced_motion
                                dark: shell.dark
                                checked: shell.browserState.preferences.pinned_reopen_at_home !== false
                                onToggled: settings.preference("pinned_reopen_at_home", checked)
                            }
                        }
                        RowLayout {
                            visible: (settings.category === "tabs" || settings.category === "navigation")
                            Layout.fillWidth: true
                            Text {
                                text: settings.tr("New tab position", "Posição de novas guias")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            KyoCombo {
                                reducedMotion: shell.look.reduced_motion
                                dark: shell.dark
                                model: [settings.tr("Top", "No início"), settings.tr("Bottom", "No fim"), settings.tr("After current tab", "Após a guia atual")]
                                currentIndex: ["top", "bottom", "next"].indexOf(shell.browserState.preferences.new_tab_position || "bottom")
                                onActivated: settings.preference("new_tab_position", ["top", "bottom", "next"][currentIndex])
                            }
                        }
                        RowLayout {
                            visible: settings.category === "tabs"
                            Layout.fillWidth: true
                            SettingsTextField {
                                id: startPage
                                objectName: "newTabUrl"
                                Layout.fillWidth: true
                                dark: shell.dark
                                placeholderText: settings.tr("Custom new-tab URL (empty for Kyo)")
                                Accessible.name: placeholderText
                                property string saved: shell.browserState.preferences.new_tab_url || ""
                                Component.onCompleted: text = saved
                                onSavedChanged: if (!activeFocus) text = saved
                            }
                            KyoAction {
                                text: settings.tr("Save")
                                dark: shell.dark
                                reducedMotion: shell.look.reduced_motion
                                onClicked: settings.preference("new_tab_url", startPage.text.trim())
                            }
                        }
                        PreferenceRow {
                            shell: settings.shell
                            visible: settings.category === "tabs"
                            setting: "new_tab_opens"
                            label: qsTr("New tab opens")
                            choices: [qsTr("New tab page"), qsTr("Command bar")]
                            values: ["page", "command"]
                        }
                        PreferenceRow {
                            shell: settings.shell
                            visible: settings.category === "tabs"
                            setting: "tab_switcher_order"
                            label: qsTr("Tab switcher order")
                            choices: [qsTr("Recently used"), qsTr("Tab order")]
                            values: ["recent", "inOrder"]
                        }
                        PreferenceRow {
                            shell: settings.shell
                            visible: settings.category === "privacy"
                            setting: "history_suggestions"
                            label: qsTr("Include history in address suggestions")
                        }
                        RowLayout {
                            visible: (settings.category === "tabs" || settings.category === "navigation")
                            Layout.fillWidth: true
                            Text {
                                text: settings.tr("Space icon", "Ícone do espaço")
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
                                    symbol: ""
                                    text: settings.tr("Space icon: %1", "Ícone do espaço: %1").arg(modelData)
                                    dark: shell.dark
                                    selected: shell.space && shell.space.symbol === modelData
                                    size: 30
                                    contentItem: Item {}
                                    Image {
                                        anchors.centerIn: parent
                                        width: 16; height: 16
                                        source: "icons/" + (shell.dark ? "dark/" : "") + parent.modelData + ".png"
                                    }
                                    onClicked: shell.send({type: "space_symbol", id: shell.browserState.active_space, symbol: modelData})
                                }
                            }
                        }
                        RowLayout {
                            visible: (settings.category === "tabs" || settings.category === "navigation")
                            Layout.fillWidth: true
                            Text {
                                text: settings.tr("Tab layout", "Organização das guias")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            KyoCombo {
                                reducedMotion: shell.look.reduced_motion
                                dark: shell.dark
                                model: [settings.tr("Down the side", "Na lateral"), settings.tr("Across the top", "No topo")]
                                currentIndex: shell.horizontalTabs ? 1 : 0
                                onActivated: settings.preference("tab_layout", currentIndex ? "horizontal" : "vertical")
                            }
                        }
                        RowLayout {
                            visible: (settings.category === "tabs" || settings.category === "navigation")
                            Layout.fillWidth: true
                            Text {
                                text: settings.tr("Put inactive tabs to sleep", "Suspender guias inativas")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                Layout.fillWidth: true
                            }
                            KyoCombo {
                                reducedMotion: shell.look.reduced_motion
                                dark: shell.dark
                                model: [settings.tr("Never", "Nunca"), settings.tr("After 5 minutes", "Após 5 minutos"), settings.tr("After 15 minutes", "Após 15 minutos"), settings.tr("After 30 minutes", "Após 30 minutos"), settings.tr("After 1 hour", "Após 1 hora")]
                                currentIndex: [0, 5, 15, 30, 60].indexOf(shell.browserState.preferences.sleep_minutes)
                                onActivated: settings.preference("sleep_minutes", [0, 5, 15, 30, 60][currentIndex])
                            }
                        }
                        PreferenceRow {
                            shell: settings.shell
                            visible: settings.category === "tabs" || settings.category === "navigation"
                            setting: "energy_saver"
                            label: settings.tr("Energy saving", "Economia de energia")
                            choices: [settings.tr("Off", "Desativada"), settings.tr("Always", "Sempre"), settings.tr("On battery", "Na bateria")]
                            values: ["off", "always", "battery"]
                        }
                        Text {
                            visible: settings.category === "tabs" || settings.category === "navigation"
                            text: settings.tr("When active, eligible hidden pages sleep after at most 15 minutes. Never and site exceptions remain respected.", "Quando ativa, páginas ocultas elegíveis são suspensas após no máximo 15 minutos. A opção Nunca e as exceções continuam sendo respeitadas.") + (backend.powerStatus === "unknown" ? " " + settings.tr("Battery detection unavailable on this system.", "Detecção de bateria indisponível neste sistema.") : "")
                            color: shell.muted
                            font.family: kyoFontFamily
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                        ColumnLayout {
                            visible: settings.category === "tabs" || settings.category === "navigation"
                            Layout.fillWidth: true
                            KyoAction {
                                text: settings.tr("Keep current site awake", "Manter site atual ativo")
                                dark: shell.dark
                                reducedMotion: shell.look.reduced_motion
                                enabled: /^https?:/.test(shell.activeUrl)
                                onClicked: shell.send({type: "keep_site_awake", enabled: true})
                            }
                            Repeater {
                                model: shell.browserState.preferences.awake_hosts || []
                                delegate: RowLayout {
                                    id: exceptionRow
                                    required property string modelData
                                    Layout.fillWidth: true
                                    Text {
                                        text: exceptionRow.modelData
                                        color: shell.muted
                                        font.family: kyoFontFamily
                                        font.pixelSize: 12
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                    KyoButton {
                                        symbol: "×"
                                        text: settings.tr("Remove exception", "Remover exceção")
                                        size: 24
                                        dark: shell.dark
                                        reducedMotion: shell.look.reduced_motion
                                        onClicked: shell.send({type: "remove_awake_host", host: exceptionRow.modelData})
                                    }
                                }
                            }
                        }
                        Repeater {
                            model: settings.category === "accessibility" ? [
                                { key: "reduced_motion", name: settings.tr("Reduce motion", "Reduzir movimento") },
                                { key: "reduced_transparency", name: settings.tr("Reduce transparency", "Reduzir transparência") }
                            ] : []
                            delegate: KyoSwitch {
                                reducedMotion: shell.look.reduced_motion
                                required property var modelData
                                Layout.fillWidth: true
                                text: modelData.name
                                dark: shell.dark
                                palette.windowText: shell.ink
                                checked: !!shell.look[modelData.key]
                                onToggled: {
                                    let look = JSON.parse(JSON.stringify(shell.look));
                                    look[modelData.key] = checked;
                                    shell.send({type: "appearance", look: look});
                                }
                            }
                        }
                        KyoSwitch {
                            reducedMotion: shell.look.reduced_motion
                            visible: settings.category === "accessibility"
                            text:settings.tr("High contrast text", "Texto com alto contraste")
                            dark:shell.dark; checked:!!shell.browserState.preferences.high_contrast
                            onToggled:settings.preference("high_contrast",checked)
                        }
                        RowLayout {
                            visible:settings.category === "accessibility"
                            Text { text:settings.tr("Tab text and row scale", "Escala do texto e das linhas das guias"); color:shell.ink; font.family:kyoFontFamily; font.pixelSize:13; wrapMode:Text.WordWrap; Layout.fillWidth:true }
                            KyoCombo {
                                reducedMotion: shell.look.reduced_motion
                                dark:shell.dark; model:["75%","100%","125%","150%","175%","200%"]
                                currentIndex:Math.max(0,[75,100,125,150,175,200].indexOf(shell.browserState.preferences.ui_scale || 100))
                                onActivated:settings.preference("ui_scale",[75,100,125,150,175,200][currentIndex])
                            }
                        }
                        RowLayout {
                            visible: settings.category === "languages"
                            Layout.fillWidth: true
                            Text {
                                text: settings.tr("Interface language", "Idioma da interface")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
                            KyoCombo {
                                reducedMotion: shell.look.reduced_motion
                                objectName: "settingsLanguage"
                                dark: shell.dark
                                model: [settings.tr("Follow system", "Seguir o sistema"), "Português (Brasil)", "English"]
                                currentIndex: Math.max(0, ["system", "pt-BR", "en"].indexOf(settings.uiLanguage))
                                onActivated: settings.preference("ui_language", ["system", "pt-BR", "en"][currentIndex])
                            }
                        }
                        Loader {
                            Layout.fillWidth: true
                            active: ["languages", "permissions", "search", "privacy", "downloads", "navigation"].includes(settings.category)
                            sourceComponent: Component {
                                EngineSettingsPanel { shell: settings.shell; category: settings.category }
                            }
                        }
                        Loader {
                            Layout.fillWidth:true
                            active:settings.category === "profiles"
                            sourceComponent:Component { ProfilesPanel { shell:settings.shell } }
                        }
                        Text {
                            visible: settings.category === "profiles"
                            Layout.fillWidth: true
                            text: settings.tr("Export your settings and restore them from a local backup. Spaces share this profile; online synchronization is not enabled.", "Exporte suas configurações e restaure um backup local. Os espaços compartilham este perfil; não há sincronização online.")
                            color: shell.muted
                            font.family: kyoFontFamily
                            font.pixelSize: 13
                            wrapMode: Text.WordWrap
                        }
                        ColumnLayout {
                            visible: settings.category === "profiles"
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: settings.tr("Create or open a profile", "Criar ou abrir um perfil")
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                            }
                            TextField {
                                id: profileName
                                objectName: "profileNameInput"
                                Layout.fillWidth: true
                                placeholderText: settings.tr("Profile name (a-z, 0-9, _ or -)", "Nome do perfil (a-z, 0-9, _ ou -)")
                                Accessible.name: placeholderText
                                validator: RegularExpressionValidator { regularExpression: /^[a-z0-9_-]+$/ }
                                color: shell.ink
                                font.family: kyoFontFamily
                                font.pixelSize: 13
                                background: Rectangle {
                                    radius: 6
                                    color: shell.dark ? "#303036" : "#ffffff"
                                    border.width: profileName.activeFocus ? 1 : 0
                                    border.color: shell.ink
                                }
                            }
                            KyoAction {
                                text: settings.tr("Create / open profile", "Criar / abrir perfil")
                                dark: shell.dark
                                enabled: profileName.acceptableInput && profileName.text.length > 0
                                onClicked: shell.send({type: "open_profile", name: profileName.text})
                            }
                        }
                        KyoAction {
                            objectName: "exportBackupAction"
                            enabled: !shell.privateMode
                            visible: settings.category === "profiles"
                            text: settings.tr("Export local backup", "Exportar backup local")
                            dark: shell.dark
                            onClicked: shell.send({type: "export_backup"})
                        }
                        KyoAction {
                            objectName: "importBackupAction"
                            enabled: !shell.privateMode
                            visible: settings.category === "profiles"
                            text: settings.tr("Restore local backup…", "Restaurar backup local…")
                            dark: shell.dark
                            onClicked: shell.nativeAction("import_backup")
                        }
                        KyoAction {
                            visible: ["languages", "permissions", "downloads"].includes(settings.category)
                            text: settings.tr("Open web engine settings", "Abrir configurações do motor web")
                            dark: shell.dark
                            onClicked: shell.nativeAction("engine_settings")
                        }
                        KyoAction {
                            visible: settings.category === "navigation"
                            text: settings.tr("Open Tabs & spaces", "Abrir Guias e espaços")
                            dark: shell.dark
                            onClicked: settings.category = "tabs"
                        }
                        Text {
                            visible: settings.category === "privacy"
                            Layout.fillWidth: true
                            text: settings.tr("Spaces share this profile’s sign-ins. Open a separate profile to keep cookies and storage apart. Private windows do not save shell history.", "Os espaços compartilham as sessões deste perfil. Use outro perfil para separar cookies e armazenamento. Janelas privadas não salvam o histórico da interface.")
                            color: shell.muted
                            font.family: kyoFontFamily
                            font.pixelSize: 12
                            wrapMode: Text.WordWrap
                        }
                        KyoAction {
                            reducedMotion: shell.look.reduced_motion
                            visible: settings.category === "privacy"
                            Layout.preferredWidth: 190
                            text: settings.tr("Site permissions & blocking…", "Permissões e bloqueio de sites…")
                            dark: shell.dark
                            onClicked: shell.nativeAction("engine_settings")
                        }
                        KyoAction {
                            reducedMotion: shell.look.reduced_motion
                            visible: settings.category === "privacy"
                            Layout.preferredWidth: 150
                            text: settings.tr("New private window", "Nova janela privada")
                            dark: shell.dark
                            onClicked: shell.nativeAction("private_window")
                        }
                        Text {
                            visible:settings.category === "about"
                            text:backend.buildInfo
                            color:shell.muted; font.family:kyoFontFamily; font.pixelSize:12
                        }
                        SettingsAction {
                            visible:settings.category === "about"
                            dark:shell.dark; text:settings.tr("Copy build information", "Copiar informações da versão")
                            onClicked:shell.send({type:"copy_value",text:backend.buildInfo})
                        }
                        Text {
                            visible: settings.category === "about"
                            text: "Kyo"
                            color: shell.ink
                            font.family: kyoFontFamily
                            font.pixelSize: 38
                            font.weight: Font.DemiBold
                        }
                        Text {
                            visible: settings.category === "about"
                            text: settings.tr("Built on Ladybird’s independent web engine.\nRust state core · Native Qt interface", "Construído com o motor web independente do Ladybird.\nNúcleo em Rust · Interface nativa Qt")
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
