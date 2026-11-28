// SPDX-License-Identifier: BSD-2-Clause
// Independent implementation of the Ardia application-menu grouping.
import QtQuick
import QtQuick.Controls.Basic

KyoMenu {
    id: menu
    objectName: "browserMenu"
    required property var shell
    dark: shell.dark
    reducedMotion: shell.look.reduced_motion
    readonly property var preferences: shell.browserState.preferences || ({})
    readonly property bool pageAvailable: /^https?:/.test(shell.activeUrl)
    function preference(changes) {
        const next = Object.assign({}, preferences, changes);
        shell.send({type: "preferences", preferences: next});
    }
    function addressInSidebar(value) {
        const next = Object.assign({}, shell.look, {toolbar_in_sidebar: value});
        shell.send({type: "appearance", look: next});
    }
    function openLink(url) { shell.send({type: "new_tab", input: url}); }
    KyoMenuItem {
        text: qsTr("New Tab")
        keyHint: Qt.platform.os === "osx" ? "⌘T" : "Ctrl+T"
        onTriggered: menu.shell.openNewTabCommand()
    }
    KyoMenuItem {
        text: qsTr("New Window")
        keyHint: Qt.platform.os === "osx" ? "⌘N" : "Ctrl+N"
        onTriggered: menu.shell.nativeAction("new_window")
    }
    KyoMenuItem {
        text: qsTr("New Incognito Window")
        keyHint: Qt.platform.os === "osx" ? "⇧⌘N" : "Ctrl+Shift+N"
        onTriggered: menu.shell.nativeAction("private_window")
    }
    KyoMenuSeparator {}
    KyoMenuItem {
        text: qsTr("History")
        keyHint: Qt.platform.os === "osx" ? "⌘H" : "Ctrl+H"
        onTriggered: menu.shell.nativeAction("history")
    }
    KyoMenuItem {
        text: qsTr("Downloads")
        keyHint: Qt.platform.os === "osx" ? "⌘J" : "Ctrl+J"
        onTriggered: menu.shell.nativeAction("downloads")
    }
    KyoMenu {
        title: qsTr("Library")
        dark: menu.dark
        reducedMotion: menu.reducedMotion
        KyoMenuItem { text: qsTr("Bookmarks"); onTriggered: menu.shell.openBookmarks() }
        KyoMenuItem { text: qsTr("Bookmark All Tabs in This Space"); onTriggered: menu.shell.send({type: "bookmark_all_tabs"}) }
        KyoMenuSeparator {}
        KyoMenuItem { text: qsTr("Reopen Closed Tab"); enabled: (menu.shell.browserState.closed || []).length > 0; onTriggered: menu.shell.send({type: "reopen"}) }
        KyoMenuItem { text: qsTr("Open Profile…"); onTriggered: menu.shell.askName("profile") }
    }
    KyoMenuSeparator {}
    KyoMenuItem {
        text: qsTr("Find…")
        keyHint: Qt.platform.os === "osx" ? "⌘F" : "Ctrl+F"
        onTriggered: menu.shell.nativeAction("find")
    }
    KyoMenuItem { text: qsTr("Print…"); enabled: false }
    KyoMenu {
        title: qsTr("Page")
        dark: menu.dark
        reducedMotion: menu.reducedMotion
        KyoMenuItem { text: qsTr("Copy Clean Link"); enabled: menu.pageAvailable; onTriggered: menu.shell.nativeAction("copy_url") }
        KyoMenuItem { text: qsTr("Reload"); enabled: menu.pageAvailable; onTriggered: menu.shell.nativeAction("reload") }
        KyoMenuItem { text: qsTr("Hard Reload"); enabled: menu.pageAvailable; onTriggered: menu.shell.nativeAction("force_reload") }
        KyoMenuSeparator {}
        KyoMenuItem { text: qsTr("Zoom In"); onTriggered: menu.shell.nativeAction("zoom_in") }
        KyoMenuItem { text: qsTr("Zoom Out"); onTriggered: menu.shell.nativeAction("zoom_out") }
        KyoMenuItem { text: qsTr("Actual Size"); onTriggered: menu.shell.nativeAction("zoom_reset") }
        KyoMenuSeparator {}
        KyoMenuItem { text: qsTr("Show Reader"); enabled: menu.pageAvailable; onTriggered: menu.shell.nativeAction("reader") }
        KyoMenuItem { text: qsTr("Picture in Picture"); enabled: menu.pageAvailable; onTriggered: menu.shell.nativeAction("picture_in_picture") }
        KyoMenuItem { text: qsTr("Capture Visible Page…"); enabled: menu.pageAvailable; onTriggered: menu.shell.nativeAction("screenshot") }
        KyoMenuItem { text: qsTr("Capture Full Page…"); enabled: menu.pageAvailable; onTriggered: menu.shell.nativeAction("screenshot_full") }
        KyoMenuItem { text: qsTr("Developer Tools"); enabled: menu.pageAvailable; onTriggered: menu.shell.nativeAction("devtools") }
    }
    KyoMenu {
        title: qsTr("Browser Layout")
        dark: menu.dark
        reducedMotion: menu.reducedMotion
        KyoMenuItem {
            text: qsTr("Sidebar on Left"); checkable: true
            checked: menu.preferences.tab_layout !== "horizontal" && menu.preferences.sidebar_side !== "right"
            onTriggered: menu.preference({tab_layout: "vertical", sidebar_side: "left"})
        }
        KyoMenuItem {
            text: qsTr("Sidebar on Right"); checkable: true
            checked: menu.preferences.tab_layout !== "horizontal" && menu.preferences.sidebar_side === "right"
            onTriggered: menu.preference({tab_layout: "vertical", sidebar_side: "right"})
        }
        KyoMenuItem {
            text: qsTr("Top Tab Bar"); checkable: true
            checked: menu.preferences.tab_layout === "horizontal"
            onTriggered: menu.preference({tab_layout: "horizontal"})
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: qsTr("Address Bar in Toolbar"); checkable: true
            checked: !menu.shell.look.toolbar_in_sidebar
            onTriggered: menu.addressInSidebar(false)
        }
        KyoMenuItem {
            text: qsTr("Address Bar in Sidebar"); checkable: true
            enabled: menu.preferences.tab_layout !== "horizontal"
            checked: !!menu.shell.look.toolbar_in_sidebar
            onTriggered: menu.addressInSidebar(true)
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: qsTr("Auto-Hide Tabs"); checkable: true
            checked: menu.preferences.sidebar_visible === false
            onTriggered: menu.shell.send({type: "toggle_sidebar"})
        }
        KyoMenuItem {
            text: qsTr("Bookmarks Bar"); checkable: true
            checked: menu.preferences.bookmarks_bar === "always"
            onTriggered: menu.preference({bookmarks_bar: menu.preferences.bookmarks_bar === "always" ? "never" : "always"})
        }
    }
    KyoMenuSeparator {}
    KyoMenuItem {
        text: qsTr("Settings…")
        keyHint: Qt.platform.os === "osx" ? "⌘," : "Ctrl+,"
        onTriggered: menu.shell.openSettingsCategory("appearance")
    }
    KyoMenu {
        title: qsTr("Help")
        dark: menu.dark
        reducedMotion: menu.reducedMotion
        KyoMenuItem { objectName: "menuKeyboardShortcuts"; text: qsTr("Keyboard Shortcuts"); onTriggered: menu.shell.openSettingsCategory("shortcuts") }
        KyoMenuItem { text: qsTr("Release Notes"); onTriggered: menu.openLink("https://github.com/anglesofsin/kyo/releases") }
        KyoMenuItem { text: qsTr("Report a Problem…"); onTriggered: menu.openLink("https://github.com/anglesofsin/kyo/issues/new") }
        KyoMenuSeparator {}
        KyoMenuItem { text: qsTr("About Kyo"); onTriggered: menu.shell.openSettingsCategory("about") }
        KyoMenuItem { text: qsTr("Advanced Settings…"); onTriggered: menu.shell.nativeAction("engine_settings") }
    }
}
