// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Effects

Item {
    id: appShell
    width: 1200
    height: 800
    readonly property var shortcutBackend: backend
    readonly property var browserState: backend.state
    readonly property var defaultLook: ({
            mode: "light",
            material: "frosted",
            colors: ["#e9d6dc", "#e9dde0", "#eee5e7"],
            opacity: 78,
            blur: 28,
            grain: 3,
            sidebar_width: 190,
            density: "default",
            radius: 10,
            reduced_motion: false,
            reduced_transparency: false,
            toolbar_in_sidebar: false
        })
    readonly property var space: (browserState.spaces || []).find(s => s.id === browserState.active_space)
    readonly property var look: space ? space.look : defaultLook
    readonly property bool dark: look.mode === "dark" || (look.mode === "system" && Application.styleHints.colorScheme === Qt.Dark) || privateMode
    readonly property bool privateMode: backend.privateMode
    readonly property color themeTop: look.colors[0]
    readonly property color themeBottom: look.colors[look.colors.length - 1] || look.colors[0]
    readonly property color materialTintTop: Qt.tint(dark ? "#25292f" : "#f4f5f6", Qt.rgba(themeTop.r, themeTop.g, themeTop.b, dark ? 0.32 : 0.65))
    readonly property color materialTintBottom: Qt.tint(dark ? "#25292f" : "#f4f5f6", Qt.rgba(themeBottom.r, themeBottom.g, themeBottom.b, dark ? 0.32 : 0.65))
    function dismissSidebarOutside(px, py) {
        if (backend.chromeMenusOpen) return false;
        let dismissed = false;
        if (panel === "command") {
            const cw = Math.min(640, width - 36);
            const ch = Math.max(116, Math.min(480, height - 40, 116 + backend.suggestions.length * 49));
            if (px < (width-cw)/2 || px > (width+cw)/2 || py < (height-ch)/2 || py > (height+ch)/2) { panel = ""; dismissed = true; }
        }
        if (floatingSidebar.visible && (px < floatingSidebar.x || px > floatingSidebar.x + floatingSidebar.width || py < floatingSidebar.y || py > floatingSidebar.y + floatingSidebar.height)) {
            floatingSidebar.close();
            dismissed = true;
        }
        return dismissed;
    }
    ChromeMetrics { id: chromeMetrics; dark: appShell.dark }
    readonly property alias metrics: chromeMetrics
    readonly property bool highContrast: !!(browserState.preferences || {}).high_contrast
    readonly property real uiScale: ((browserState.preferences || {}).ui_scale || 100) / 100
    readonly property color ink: highContrast ? (dark ? "#ffffff" : "#000000") : chromeMetrics.selectedText
    readonly property color muted: highContrast ? (dark ? "#eeeeee" : "#303030") : chromeMetrics.secondary
    readonly property real sidebarTextFactor: (browserState.preferences || {}).sidebar_text_size === "larger" ? 1.3 : (browserState.preferences || {}).sidebar_text_size === "large" ? 1.15 : 1
    readonly property bool sidebarHighContrast: highContrast || (browserState.preferences || {}).sidebar_text_contrast === "high" || ((browserState.preferences || {}).sidebar_text_contrast !== "standard" && look.opacity < 60 && !look.reduced_transparency && look.material !== "solid")
    readonly property color sidebarInk: sidebarHighContrast ? (dark ? "#ffffff" : "#000000") : chromeMetrics.tabText
    readonly property color sidebarMuted: sidebarHighContrast ? (dark ? "#dddddd" : "#303030") : muted
    readonly property int fontSize: Math.round((look.density === "comfortable" ? 14 : look.density === "compact" ? 12 : 13) * uiScale * sidebarTextFactor)
    readonly property int rowHeight: Math.max(Math.round((look.density === "comfortable" ? 38 : look.density === "compact" ? 28 : 34) * uiScale), fontSize + Math.round(14 * uiScale))
    readonly property bool immersive: backend.preview || (!!browserState.preferences && !browserState.preferences.sidebar_visible)
    readonly property bool horizontalTabs: !immersive && !!browserState.preferences && browserState.preferences.tab_layout === "horizontal"
    property int resizingSidebarWidth: -1
    readonly property int sidebarWidth: !immersive && !horizontalTabs && browserState.preferences && browserState.preferences.sidebar_visible ? (resizingSidebarWidth >= 0 ? resizingSidebarWidth : look.sidebar_width) : 0
    readonly property bool sidebarOnRight: !!browserState.preferences && browserState.preferences.sidebar_side === "right"
    readonly property int sidebarX: sidebarOnRight ? width - sidebarWidth : 0
    readonly property int pageX: sidebarWidth > 0 && !sidebarOnRight ? sidebarWidth : chromeMetrics.pageInset
    readonly property int pageWidth: width - sidebarWidth - (sidebarWidth > 0 ? chromeMetrics.pageInset : 2 * chromeMetrics.pageInset)
    readonly property var visibleTabs: (browserState.tabs || []).filter(t => t.space === browserState.active_space)
    property var selectedTabIds: []
    property var selectionAnchor: 0
    onVisibleTabsChanged: {
        const ids = visibleTabs.map(tab => tab.id);
        selectedTabIds = selectedTabIds.filter(id => ids.includes(id));
        if (!ids.includes(selectionAnchor)) selectionAnchor = 0;
    }
    function clickTab(id, modifiers) {
        if (modifiers & (Qt.ControlModifier | Qt.MetaModifier)) {
            selectedTabIds = selectedTabIds.includes(id) ? selectedTabIds.filter(value => value !== id) : selectedTabIds.concat([id]);
            selectionAnchor = id;
        } else if ((modifiers & Qt.ShiftModifier) && selectionAnchor) {
            const from = visibleTabs.findIndex(tab => tab.id === selectionAnchor);
            const to = visibleTabs.findIndex(tab => tab.id === id);
            selectedTabIds = visibleTabs.slice(Math.min(from, to), Math.max(from, to) + 1).map(tab => tab.id);
        } else {
            selectedTabIds = [];
            selectionAnchor = id;
            send({type: "select_tab", id: id});
        }
    }
    function canReparentGroup(id, parent) {
        const groups = browserState.folders || [];
        let visited = [];
        while (parent !== null && parent !== undefined && visited.length < 32) {
            if (parent === id || visited.includes(parent)) return false;
            visited.push(parent);
            const group = groups.find(g => g.id === parent);
            parent = group ? group.parent : null;
        }
        return true;
    }
    property var groupRows: []
    property string groupSignature: ""
    property bool groupsReady: false
    function updateGroups() {
        if (!groupsReady) return;
        const signature = JSON.stringify([browserState.active_space, browserState.folders || []]);
        if (signature === groupSignature) return;
        groupSignature = signature;
        const groups = (browserState.folders || []).filter(group => group.space === browserState.active_space);
        let result = [], visited = [];
        function append(parent, depth, hidden) {
            for (const group of groups) {
                if ((group.parent || null) !== parent || visited.includes(group.id)) continue;
                visited.push(group.id);
                result.push(Object.assign({}, group, {depth: depth, ancestorHidden: hidden}));
                if (depth < 32) append(group.id, depth + 1, hidden || group.collapsed);
            }
        }
        append(null, 0, false);
        groupRows = result;
    }
    onBrowserStateChanged: updateGroups()
    readonly property var activeTab: (browserState.tabs || []).find(t => t.id === browserState.active_tab)
    readonly property string activeUrl: activeTab ? activeTab.url : "about:newtab"
    readonly property bool newTab: activeUrl === "about:newtab"
    readonly property bool bookmarksBarVisible: !immersive && !!browserState.preferences && (browserState.preferences.bookmarks_bar === "always" || (browserState.preferences.bookmarks_bar === "newTab" && newTab))
    readonly property int bookmarksBarHeight: bookmarksBarVisible ? Math.round(30 * uiScale) : 0
    property var bookmarkFolder: null
    function openBookmarks(folder = null) {
        bookmarkFolder = folder;
        panel = "bookmarks";
    }
    readonly property string displayAddress: browserState.preferences && browserState.preferences.show_full_url ? activeUrl : /^https?:/.test(activeUrl) ? activeUrl.replace(/^https?:\/\//, "").split(/[/?#]/)[0] : activeUrl
    property string panel: ""
    readonly property bool commandAtField: panel === "command" && !!browserState.preferences && browserState.preferences.command_bar_placement === "field"
    property string commandText: ""
    property string namePurpose: ""
    property var nameTarget: 0
    property string nameInitial: ""
    property var dragRows: []
    property var folderDropZones: []
    function registerRow(row) {
        dragRows.push(row);
    }
    function unregisterRow(row) {
        dragRows = dragRows.filter(item => item !== row);
    }
    function registerFolderDropZone(zone) {
        folderDropZones.push(zone);
    }
    function unregisterFolderDropZone(zone) {
        folderDropZones = folderDropZones.filter(item => item !== zone);
    }
    function send(command) {
        backend.command(command);
    }
    property var switcherTabs: []
    property int switcherIndex: 0
    function openTabSwitcher(backward = false) {
        const tabs = visibleTabs;
        if (tabs.length < 2) return;
        const index = tabs.findIndex(t => t.id === browserState.active_tab);
        const next = (index + (backward ? -1 : 1) + tabs.length) % tabs.length;
        send({type: "select_tab", id: tabs[next].id});
    }

    function acceptTabSwitch() {
        const tab = switcherTabs[switcherIndex];
        if (tab && (browserState.tabs || []).some(t => t.id === tab.id))
            send({type: "select_tab", id: tab.id});
        panel = "";
    }
    function openBrowserMenu() {
        browserMenu.x = appShell.width - browserMenu.width - 8;
        browserMenu.y = 42;
        browserMenu.open();
        return browserMenu.visible;
    }
    function nativeAction(action) {
        if (action === "history" || action === "bookmarks" || action === "downloads")
            panel = action;
        else
            send({
                type: "native",
                action: action
            });
    }
    property bool commandCreatesTab: false
    function openCommand() {
        commandCreatesTab = false;
        commandText = newTab ? "" : activeUrl;
        panel = "command";
    }
    function openNewTabCommand() {
        commandCreatesTab = true;
        commandText = "";
        panel = "command";
        backend.command({type: "query", text: ""});
    }
    function askName(purpose, target = 0, initial = "") {
        namePurpose = purpose;
        nameTarget = target;
        nameInitial = purpose === "rename" ? space.name : initial;
        panel = "name";
    }
    function submitName(text) {
        send(namePurpose === "subfolder" ? {type: "new_nested_folder", parent: nameTarget, name: text} : namePurpose === "rename_folder" ? {
            type: "rename_folder",
            id: nameTarget,
            name: text
        } : namePurpose === "rename" ? {
            type: "rename_space",
            id: browserState.active_space,
            name: text
        } : {
            type: namePurpose === "profile" ? "open_profile" : namePurpose === "folder" ? "new_folder" : "new_space",
            name: text
        });
        panel = "";
    }
    function dropTab(id, x, y) {
        if ((horizontalTabs ? y > 90 : sidebarOnRight ? x < width - sidebarWidth : x > sidebarWidth) && id !== browserState.active_tab)
            send({
                type: "split",
                id: id
            });
        else {
            for (let zone of folderDropZones) {
                if (!zone.visible)
                    continue;
                let point = zone.mapFromItem(appShell, x, y);
                if (point.x >= 0 && point.x < zone.width && point.y >= 0 && point.y < zone.height) {
                    send({
                        type: "move_tab",
                        id: id,
                        space: zone.folderInfo.space,
                        folder: zone.folderInfo.id
                    });
                    return;
                }
            }
            for (let row of dragRows) {
                if (!row.visible || row.tab.id === id)
                    continue;
                let point = row.mapFromItem(appShell, x, y);
                if (point.x >= 0 && point.x < row.width && point.y >= 0 && point.y < row.height) {
                    send({
                        type: "reorder",
                        id: id,
                        before: row.tab.id
                    });
                    break;
                }
            }
        }
    }
    function publishViewport() {
        if (!page) return;
        backend.viewport(page.x, page.y, page.width, page.height, !newTab, look.radius);
    }
    Connections {
        target: backend
        function onEffect(effect) {
            if (!backend.nativeContent && effect.type === "show_command")
                appShell.openNewTabCommand();
        }
    }
    property bool panelWasOpen: false
    onPanelChanged: {
        if (panel !== "" && !panelWasOpen) backend.requestPanelBackdrop();
        panelWasOpen = panel !== "";
        floatingSidebar.close();
        if (panel === "" && !backend.nativeContent) {
            appShell.forceActiveFocus(Qt.ShortcutFocusReason);
            Qt.callLater(function() {
                if (appShell.panel === "") appShell.forceActiveFocus(Qt.ShortcutFocusReason);
            });
        }
        publishViewport();
    }
    onNewTabChanged: publishViewport()
    onWidthChanged: publishViewport()
    onHeightChanged: publishViewport()
    onSidebarWidthChanged: publishViewport()
    onLookChanged: Qt.callLater(publishViewport)
    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: privateMode ? "#292337" : dark ? "#27292c" : look.colors[0]
        gradient: Gradient {
            orientation: appShell.look.horizontal_gradient ? Gradient.Horizontal : Gradient.Vertical
            GradientStop {
                position: 0
                color: privateMode ? "#343047" : materialTintTop
            }
            GradientStop {
                position: 0.55
                color: privateMode ? "#2b263a" : Qt.tint(materialTintTop, Qt.rgba(materialTintBottom.r, materialTintBottom.g, materialTintBottom.b, 0.5))
            }
            GradientStop {
                position: 1
                color: privateMode ? "#252131" : materialTintBottom
            }
        }
    }
    // Material surfaces are composited within this window. Desktop backdrop blur is platform-dependent.
    Rectangle {
        x: appShell.sidebarX
        width: sidebarWidth
        height: parent.height
        color: look.material === "solid" || look.reduced_transparency ? (dark ? "#292b2d" : look.colors[0]) : (dark ? "#15ffffff" : "#30ffffff")
        opacity: look.material === "solid" || look.reduced_transparency ? 1 : look.opacity / 100
        border.width: look.material === "liquid" ? 1 : 0
        border.color: dark ? "#25ffffff" : "#95ffffff"
    }
    ShaderEffectSource {
        id: materialSource
        x: appShell.sidebarX
        width: sidebarWidth
        height: parent.height
        sourceItem: backdrop
        sourceRect: Qt.rect(appShell.sidebarX, 0, sidebarWidth, height)
        visible: false
        live: true
        hideSource: false
    }
    MultiEffect {
        x: appShell.sidebarX
        width: sidebarWidth
        height: parent.height
        source: materialSource
        visible: sidebarWidth > 0 && look.material !== "solid" && !look.reduced_transparency && GraphicsInfo.api !== GraphicsInfo.Software
        blurEnabled: visible
        blurMax: 64
        blur: look.blur / 64
        saturation: 0.18
        autoPaddingEnabled: false
    }
    Image {
        x: appShell.sidebarX
        width: sidebarWidth
        height: parent.height
        source: "grain.png"
        sourceSize.width: 96
        sourceSize.height: 96
        fillMode: Image.Tile
        opacity: look.reduced_transparency ? 0 : look.grain / 20
        visible: opacity > 0
        Accessible.ignored: true
    }
    Rectangle {
        x: appShell.sidebarX
        width: sidebarWidth
        height: parent.height
        color: "transparent"
        border.width: look.material === "glass" || look.material === "liquid" ? 1 : 0
        border.color: dark ? "#28ffffff" : "#90ffffff"
        visible: !look.reduced_transparency
        Rectangle {
            visible: look.material === "liquid"
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: "#10ffffff"
                }
                GradientStop {
                    position: 0.5
                    color: "#c0ffffff"
                }
                GradientStop {
                    position: 1
                    color: "#10ffffff"
                }
            }
        }
    }
    Item {
        width: parent.width
        height: 46
        DragHandler {
            target: null
            acceptedButtons: Qt.LeftButton
            onActiveChanged: if (active)
                backend.moveWindow()
        }
        TapHandler {
            onDoubleTapped: appShell.nativeAction("maximize")
        }
    }
    Rectangle {
        x: appShell.pageX
        y: chromeMetrics.pageInset
        width: appShell.pageWidth
        height: appShell.height - 2 * chromeMetrics.pageInset
        radius: appShell.look.radius
        color: appShell.dark ? "#202224" : "#f9faf9"
        visible: !appShell.immersive && !appShell.look.toolbar_in_sidebar && !appShell.horizontalTabs
    }
    Sidebar {
        id: sidebar
        shell: appShell
        x: appShell.sidebarX
        width: sidebarWidth
        height: parent.height
        visible: sidebarWidth > 0
        clip: true
    }
    readonly property bool pointerAtRevealEdge: immersive && backend.pointerPosition.y >= 0 && backend.pointerPosition.y < height && (sidebarOnRight ? backend.pointerPosition.x >= width - 24 && backend.pointerPosition.x <= width : backend.pointerPosition.x >= 0 && backend.pointerPosition.x <= 24)
    readonly property bool pointerNearFloatingSidebar: backend.pointerPosition.y >= -12 && backend.pointerPosition.y <= height + 12 && (sidebarOnRight ? backend.pointerPosition.x >= width - floatingSidebar.width - 32 && backend.pointerPosition.x <= width + 12 : backend.pointerPosition.x >= -12 && backend.pointerPosition.x <= floatingSidebar.width + 32)
    onPointerAtRevealEdgeChanged: {
        if (pointerAtRevealEdge && panel === "" && !floatingSidebar.visible) revealDelay.restart();
    }
    onPointerNearFloatingSidebarChanged: {
        if (pointerNearFloatingSidebar) dismissFloatingSidebar.stop();
        else if (floatingSidebar.opened) dismissFloatingSidebar.restart();
    }
    MouseArea {
        id: revealEdge
        objectName: "floatingSidebarRevealEdge"
        x: appShell.sidebarOnRight ? appShell.width - width : 0
        y: 0
        width: 6
        height: appShell.height
        visible: appShell.immersive && appShell.panel === ""
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        onEntered: revealDelay.restart()
        onExited: if (!appShell.pointerAtRevealEdge) revealDelay.stop()
    }
    Timer {
        id: revealDelay
        interval: 80
        onTriggered: if ((revealEdge.containsMouse || appShell.pointerAtRevealEdge) && appShell.immersive && appShell.panel === "") floatingSidebar.open()
    }
    Timer {
        id: dismissFloatingSidebar
        interval: 1000
        onTriggered: {
            if (!floatingHover.hovered && !appShell.pointerNearFloatingSidebar && !backend.chromeMenusOpen)
                floatingSidebar.close();
            else if (!floatingHover.hovered)
                restart();
        }
    }
    Popup {
        id: floatingSidebar
        objectName: "floatingSidebarPopup"
        popupType: backend.nativeContent ? Popup.Window : Popup.Item
        parent: Overlay.overlay
        x: appShell.sidebarOnRight ? appShell.width - width - 8 : 8
        y: 8
        width: Math.min(appShell.look.sidebar_width, appShell.width - 32)
        height: appShell.height - 16
        padding: 0
        modal: false
        focus: false
        closePolicy: Popup.CloseOnEscape
        background: Rectangle {
            radius: 14
            color: appShell.materialTintTop
            border.width: 1
            border.color: appShell.dark ? "#35ffffff" : "#70ffffff"
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                opacity: appShell.look.reduced_transparency ? 0 : 0.3
                gradient: Gradient {
                    GradientStop { position: 0; color: appShell.look.colors[0] }
                    GradientStop { position: 1; color: appShell.look.colors[2] || appShell.look.colors[0] }
                }
            }
        }
        contentItem: Item {
            clip: true
            HoverHandler {
                id: floatingHover
                onHoveredChanged: {
                    if (hovered) dismissFloatingSidebar.stop();
                    else dismissFloatingSidebar.restart();
                }
            }
            Sidebar { shell: appShell; floating: true; anchors.fill: parent }
        }
        onOpened: dismissFloatingSidebar.restart()
        onClosed: dismissFloatingSidebar.stop()
        enter: Transition {
            ParallelAnimation {
                NumberAnimation { property: "x"; from: appShell.sidebarOnRight ? appShell.width : -floatingSidebar.width; to: appShell.sidebarOnRight ? appShell.width - floatingSidebar.width - 8 : 8; duration: appShell.look.reduced_motion ? 0 : 180; easing.type: Easing.OutCubic }
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: appShell.look.reduced_motion ? 0 : 120 }
            }
        }
        exit: Transition {
            ParallelAnimation {
                NumberAnimation { property: "x"; to: appShell.sidebarOnRight ? appShell.width : -floatingSidebar.width; duration: appShell.look.reduced_motion ? 0 : 160; easing.type: Easing.InOutCubic }
                NumberAnimation { property: "opacity"; from: 1; to: 0; duration: appShell.look.reduced_motion ? 0 : 140 }
            }
        }
    }
    onImmersiveChanged: if (!immersive) floatingSidebar.close()
    MouseArea {
        objectName: "sidebarResizeHandle"
        x: appShell.sidebarOnRight ? appShell.width - appShell.sidebarWidth - 3 : appShell.sidebarWidth - 3
        y: 47
        width: 6
        height: parent.height - 47
        visible: appShell.sidebarWidth > 0
        cursorShape: Qt.SizeHorCursor
        hoverEnabled: true
        onPressed: appShell.resizingSidebarWidth = appShell.look.sidebar_width
        onPositionChanged: mouse => {
            if (pressed)
                appShell.resizingSidebarWidth = Math.max(160, Math.min(400, Math.max(160, appShell.width - 310), appShell.sidebarOnRight ? appShell.width - mapToItem(appShell, mouse.x, mouse.y).x : mapToItem(appShell, mouse.x, mouse.y).x));
        }
        onReleased: {
            let look = JSON.parse(JSON.stringify(appShell.look));
            look.sidebar_width = appShell.resizingSidebarWidth;
            appShell.send({
                type: "appearance",
                look: look
            });
            appShell.resizingSidebarWidth = -1;
        }
        onCanceled: appShell.resizingSidebarWidth = -1
        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: parent.height - 24
            color: appShell.dark ? "#50ffffff" : "#30000000"
            opacity: parent.containsMouse || parent.pressed ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: appShell.look.reduced_motion ? 0 : 120
                }
            }
        }
    }
    WindowControls {
        objectName: "rightSidebarWindowControls"
        shell: appShell
        x: 18
        y: 13
        visible: !appShell.immersive && appShell.sidebarOnRight && appShell.sidebarWidth > 0 && appShell.look.toolbar_in_sidebar
    }
    RowLayout {
        id: toolbar
        x: (sidebarOnRight ? 0 : sidebarWidth) + 6
        y: 6
        width: parent.width - sidebarWidth - 12
        height: 41
        spacing: 2
        visible: !immersive && (!look.toolbar_in_sidebar || sidebarWidth === 0)
        WindowControls {
            shell: appShell
            visible: sidebarWidth === 0 || sidebarOnRight
            Layout.leftMargin: 12
            Layout.rightMargin: 12
        }
        RowLayout {
            spacing: 5
            Layout.preferredWidth: 136
            Layout.minimumWidth: toolbar.width < 420 ? 68 : 136
            Layout.maximumWidth: toolbar.width < 420 ? 68 : 136
            KyoButton {
                reducedMotion: appShell.look.reduced_motion
                symbol: "◧"
                iconMirrored: appShell.sidebarOnRight
                text: qsTr("Toggle sidebar")
                dark: appShell.dark
                visible: !look.toolbar_in_sidebar || sidebarWidth === 0
                onClicked: send({
                    type: "toggle_sidebar"
                })
            }
            KyoButton {
                reducedMotion: appShell.look.reduced_motion
                symbol: "‹"
                visible: toolbar.width >= 420
                Layout.rightMargin: 1
                text: qsTr("Back")
                enabled: backend.canGoBack
                dark: appShell.dark
                onClicked: nativeAction("back")
            }
            KyoButton {
                reducedMotion: appShell.look.reduced_motion
                symbol: "›"
                visible: toolbar.width >= 420
                text: qsTr("Forward")
                enabled: backend.canGoForward
                dark: appShell.dark
                onClicked: nativeAction("forward")
            }
            KyoButton {
                reducedMotion: appShell.look.reduced_motion
                symbol: activeTab && activeTab.loading ? "×" : "↻"
                text: activeTab && activeTab.loading ? qsTr("Stop") : qsTr("Reload")
                dark: appShell.dark
                onClicked: nativeAction(activeTab && activeTab.loading ? "stop" : "reload")
            }
        }
        Control {
            id: addressButton
            objectName: "addressField"
            property bool controlsShown: !!(appShell.browserState.preferences && appShell.browserState.preferences.address_buttons_always) || addressHover.hovered || activeFocus || bookmarkInAddress.activeFocus || menuInAddress.activeFocus || browserMenu.visible
            Layout.fillWidth: true
            Layout.leftMargin: 1
            Layout.rightMargin: 6
            implicitHeight: 30
            leftPadding: 8
            rightPadding: 3
            topPadding: 0
            bottomPadding: 0
            focusPolicy: Qt.StrongFocus
            HoverHandler { id: addressHover }
            contentItem: RowLayout {
                spacing: 2
                Text {
                    objectName: "addressText"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    textFormat: Text.PlainText
                    text: newTab ? qsTr("Search or enter address") : appShell.displayAddress
                    color: newTab ? muted : ink
                    font.family: kyoFontFamily
                    font.pixelSize: 13
                    horizontalAlignment: Text.AlignLeft
                    verticalAlignment: Text.AlignVCenter
                    font.weight: Font.Medium
                    elide: Text.ElideMiddle
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.IBeamCursor
                        onClicked: appShell.openCommand()
                    }
                }
                KyoButton {
                    reducedMotion: appShell.look.reduced_motion
                    id: bookmarkInAddress
                    objectName: "bookmarkAddressButton"
                    property var bookmark: (appShell.browserState.bookmarks || []).find(item => item.url === appShell.activeUrl)
                    visible: addressButton.controlsShown
                    enabled: !appShell.activeUrl.startsWith("about:")
                    selected: !!bookmark
                    symbol: "☆"
                    text: bookmark ? qsTr("Remove bookmark") : qsTr("Bookmark this page")
                    dark: appShell.dark
                    size: 24
                    onClicked: appShell.send(bookmark ? {type: "remove_bookmark", id: bookmark.id} : {type: "bookmark"})
                }
                KyoButton {
                    reducedMotion: appShell.look.reduced_motion
                    id: menuInAddress
                    objectName: "browserMenuButton"
                    visible: addressButton.controlsShown
                    symbol: "···"
                    text: qsTr("Browser menu")
                    dark: appShell.dark
                    size: 24
                    onClicked: appShell.openBrowserMenu()
                }
            }
            background: Rectangle {
                radius: 8
                color: appShell.dark ? "#15ffffff" : "#0c000000"
                border.width: 1
                border.color: addressButton.activeFocus ? "#8097b8" : appShell.dark ? "#0affffff" : "#20ffffff"
                MouseArea {
                    anchors.fill: parent
                    onClicked: appShell.openCommand()
                }
            }
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 1
                height: 1.5
                radius: 1
                color: appShell.dark ? "#a6b3ce" : "#7b87a4"
                opacity: appShell.activeTab && appShell.activeTab.loading ? 0.65 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: appShell.look.reduced_motion ? 0 : 160
                    }
                }
            }
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Address bar")
            Accessible.onPressAction: appShell.openCommand()
            Keys.onReturnPressed: appShell.openCommand()
            Keys.onSpacePressed: appShell.openCommand()
        }
        KyoButton {
            reducedMotion: appShell.look.reduced_motion
            symbol: "▥"
            text: qsTr("Exit split view")
            dark: appShell.dark
            visible: (browserState.split || []).length > 0
            onClicked: send({
                type: "unsplit"
            })
        }
    }
    Flickable {
        visible: horizontalTabs
        x: 8
        y: 47
        width: parent.width - 16
        height: 38
        contentWidth: horizontalRow.width
        contentHeight: 38
        clip: true
        Row {
            id: horizontalRow
            spacing: 3
            StableTabList {
                horizontal: true
                width: implicitWidth
                shell: appShell
                tabs: appShell.horizontalTabs ? appShell.visibleTabs : []
            }
            KyoButton {
                reducedMotion: appShell.look.reduced_motion
                symbol: "+"
                text: qsTr("New tab")
                dark: appShell.dark
                onClicked: send({
                    type: "new_tab"
                })
            }
        }
    }
    RowLayout {
        objectName: "previewToolbar"
        visible: backend.preview
        x: 12
        y: 6
        width: appShell.width - 24
        height: 30
        KyoButton {
            symbol: "×"
            text: qsTr("Close preview")
            dark: appShell.dark
            reducedMotion: appShell.look.reduced_motion
            size: 26
            onClicked: appShell.nativeAction("close_window")
        }
        KyoButton {
            symbol: "‹"
            text: qsTr("Back")
            dark: appShell.dark
            reducedMotion: appShell.look.reduced_motion
            size: 26
            enabled: backend.canGoBack
            onClicked: appShell.nativeAction("back")
        }
        KyoButton {
            symbol: "›"
            text: qsTr("Forward")
            dark: appShell.dark
            reducedMotion: appShell.look.reduced_motion
            size: 26
            enabled: backend.canGoForward
            onClicked: appShell.nativeAction("forward")
        }
        Text {
            text: appShell.displayAddress
            textFormat: Text.PlainText
            font.family: kyoFontFamily
            font.pixelSize: 12
            color: appShell.muted
            Layout.fillWidth: true
            elide: Text.ElideMiddle
        }
        KyoAction {
            text: qsTr("Open in tab")
            dark: appShell.dark
            reducedMotion: appShell.look.reduced_motion
            onClicked: appShell.nativeAction("promote_preview")
        }
    }
    Rectangle {
        id: page
        x: appShell.pageX
        y: (backend.preview ? 42 : immersive ? chromeMetrics.pageInset : horizontalTabs ? 2 * chromeMetrics.toolbarHeight + chromeMetrics.pageInset : look.toolbar_in_sidebar && sidebarWidth > 0 && !sidebarOnRight ? chromeMetrics.pageInset : chromeMetrics.toolbarHeight + chromeMetrics.pageInset) + bookmarksBarHeight
        width: Math.max(0, appShell.pageWidth)
        height: Math.max(0, appShell.height - y - chromeMetrics.pageInset)
        radius: look.radius
        color: dark ? "#202224" : "#f9faf9"
        border.width: 1
        border.color: dark ? "#12000000" : "#60ffffff"
        clip: true
        onXChanged: appShell.publishViewport()
        onYChanged: appShell.publishViewport()
        onWidthChanged: appShell.publishViewport()
        onHeightChanged: appShell.publishViewport()
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            opacity: appShell.dark ? 0.05 : 0.22
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: appShell.look.colors[0]
                }
                GradientStop {
                    position: 1
                    color: appShell.look.colors[2] || appShell.look.colors[0]
                }
            }
        }
        NewTabPage {
            anchors.fill: parent
            shell: appShell
            visible: appShell.newTab
        }
    }
    Loader {
        z: 10
        anchors.fill: parent
        active: appShell.panel !== ""
        sourceComponent: overlay
    }
    BookmarksBar {
        shell: appShell
        x: page.x
        y: page.y - height
        width: page.width
        height: appShell.bookmarksBarHeight
        visible: appShell.bookmarksBarVisible
    }
    Component {
        id: overlay
        Popup {
            id: chromePanel
            parent: Overlay.overlay
            popupType: backend.nativeContent ? Popup.Window : Popup.Item
            readonly property bool compactCommand: appShell.panel === "command"
            x: compactCommand ? Math.round((appShell.width - width) / 2) : 0
            y: compactCommand ? Math.round((appShell.height - height) / 2) : 0
            width: compactCommand ? Math.min(640, appShell.width - 36) : appShell.width
            height: compactCommand ? Math.max(116, Math.min(480, appShell.height - 40, 116 + backend.suggestions.length * 49)) : appShell.height
            padding: 0
            modal: !compactCommand
            focus: true
            dim: false
            closePolicy: Popup.CloseOnEscape
            visible: compactCommand || backend.panelBackdropReady
            onClosed: appShell.panel = ""
            onOpened: {
                chromePanel.contentItem.forceActiveFocus(Qt.ShortcutFocusReason);
                panelFade.restart();
                panelMove.restart();
                if (panelLoader.item && typeof panelLoader.item.focusInput === "function") panelLoader.item.focusInput();
            }
            background: Item {}
            contentItem: Item {
                Image {
                    visible: !chromePanel.compactCommand
                    anchors.fill: parent
                    source: backend.panelBackdropReady ? "image://panel-backdrop/1?v=" + backend.panelBackdropVersion : ""
                    cache: false
                    fillMode: Image.Stretch
                    Accessible.ignored: true
                }
                Rectangle {
                    anchors.fill: parent
                    visible: !chromePanel.compactCommand
                    color: "transparent"
                    TapHandler {
                        onTapped: appShell.panel = ""
                    }
                }
                Loader {
                    id: panelLoader
                    onLoaded: {
                        if (chromePanel.opened) { panelFade.restart(); panelMove.restart(); }
                        // Loader completion and Popup opening can happen in either order.
                        // Give the command field focus as soon as it exists, including
                        // keystrokes arriving while the entrance animation is running.
                        if (chromePanel.visible && item && typeof item.focusInput === "function") item.focusInput();
                    }
                    NumberAnimation {
                        id: panelFade
                        target: panelLoader
                        property: "opacity"
                        from: 0
                        to: 1
                        duration: appShell.look.reduced_motion ? 0 : 120
                        easing.type: Easing.OutCubic
                    }
                    transform: Translate { id: panelLift }
                    NumberAnimation {
                        id: panelMove
                        target: panelLift
                        property: "y"
                        from: appShell.look.reduced_motion ? 0 : 6
                        to: 0
                        duration: appShell.look.reduced_motion ? 0 : 140
                        easing.type: Easing.OutCubic
                    }
                    x: chromePanel.compactCommand ? 0 : appShell.commandAtField ? Math.max(12, Math.min(parent.width - width - 12, toolbar.visible ? addressButton.mapToItem(appShell, 0, 0).x : sidebar.x + 6)) : (parent.width - width) / 2
                    y: chromePanel.compactCommand ? 0 : appShell.commandAtField ? (toolbar.visible ? addressButton.mapToItem(appShell, 0, addressButton.height).y + 6 : 88) : (parent.height - height) / 2
                    width: appShell.panel === "appearance" ? Math.min(760, appShell.width - 30) : Math.min(640, appShell.width - 36)
                    height: appShell.panel === "appearance" ? Math.min(680, appShell.height - 36) : appShell.panel === "command" ? Math.max(64, Math.min(480, appShell.height - (appShell.commandAtField ? y : 20) - 12, 116 + (backend.suggestions.length * 49))) : appShell.panel === "switcher" ? Math.min(480, 72 + appShell.switcherTabs.length * 42) : appShell.panel === "name" ? 200 : Math.min(620, appShell.height - 40)
                    sourceComponent: appShell.panel === "appearance" ? appearance : appShell.panel === "command" ? command : appShell.panel === "name" ? nameDialog : appShell.panel === "switcher" ? tabSwitcher : appShell.panel === "downloads" ? downloads : collection
                }
            }
        }
    }
    Component {
        id: appearance
        SettingsPanel {
            shell: appShell
        }
    }
    Component {
        id: command
        CommandBar {
            shell: appShell
        }
    }
    Component {
        id: tabSwitcher
        TabSwitcher { shell: appShell }
    }
    Component {
        id: downloads
        DownloadsPanel { shell: appShell }
    }
    Component {
        id: collection
        CollectionPanel {
            shell: appShell
            kind: appShell.panel
        }
    }
    Component {
        id: nameDialog
        Rectangle {
            function focusInput() {
                nameField.forceActiveFocus(Qt.ShortcutFocusReason);
                nameField.selectAll();
            }
            radius: 14
            color: appShell.dark ? "#292b2d" : "#fafafa"
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 16
                Text {
                    textFormat: Text.PlainText
                    text: appShell.namePurpose === "rename_folder" ? qsTr("Rename folder") : appShell.namePurpose === "profile" ? qsTr("Open a separate profile") : (appShell.namePurpose === "folder" || appShell.namePurpose === "subfolder") ? qsTr("New folder") : appShell.namePurpose === "rename" ? qsTr("Rename space") : qsTr("A space for something new")
                    color: appShell.ink
                    font.family: kyoFontFamily
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
                TextField { font.family: kyoFontFamily;
                    id: nameField
                    Layout.fillWidth: true
                    objectName: "nameInput"
                    placeholderText: qsTr("Name")
                    text: appShell.nameInitial
                    color: appShell.ink
                    placeholderTextColor: appShell.muted
                    selectByMouse: true
                    maximumLength: 80
                    background: Rectangle {
                        radius: 8
                        color: appShell.dark ? "#343639" : "#ffffff"
                        border.color: nameField.activeFocus ? "#809f99" : (appShell.dark ? "#505256" : "#d9dedd")
                    }
                    onAccepted: {
                        if (text.trim().length)
                            appShell.submitName(text);
                    }
                    Component.onCompleted: {
                        forceActiveFocus();
                        selectAll();
                    }
                }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    Button { font.family: kyoFontFamily;
                        text: qsTr("Cancel")
                        onClicked: appShell.panel = ""
                    }
                    Button { font.family: kyoFontFamily;
                        text: qsTr("Save")
                        enabled: nameField.text.trim().length > 0
                        onClicked: appShell.submitName(nameField.text)
                    }
                }
            }
        }
    }
    ErrorBanner { shell: appShell }
    KyoMenu {
        reducedMotion: appShell.look.reduced_motion
        id: browserMenu
        objectName: "browserMenu"
        parent: appShell
        dark: appShell.dark
        KyoMenuItem {
            text: qsTr("New tab")
            keyHint: Qt.platform.os === "osx" ? "⌘T" : "Ctrl+T"
            onTriggered: openNewTabCommand()
        }
        KyoMenuItem {
            text: qsTr("Open profile…")
            onTriggered: askName("profile")
        }
        KyoMenuItem {
            text: qsTr("New private window")
            keyHint: Qt.platform.os === "osx" ? "⇧⌘N" : "Ctrl+Shift+N"
            onTriggered: nativeAction("private_window")
        }
        KyoMenuItem {
            text: qsTr("Reopen closed tab")
            keyHint: Qt.platform.os === "osx" ? "⇧⌘T" : "Ctrl+Shift+T"
            onTriggered: send({
                type: "reopen"
            })
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: qsTr("Bookmark all tabs in this space")
            onTriggered: send({type: "bookmark_all_tabs"})
        }
        KyoMenuItem {
            text: qsTr("Copy clean link")
            onTriggered: nativeAction("copy_url")
        }
        KyoMenuItem {
            text: qsTr("Find in page")
            keyHint: Qt.platform.os === "osx" ? "⌘F" : "Ctrl+F"
            onTriggered: nativeAction("find")
        }
        KyoMenuItem {
            text: qsTr("Downloads")
            keyHint: Qt.platform.os === "osx" ? "⌘J" : "Ctrl+J"
            onTriggered: nativeAction("downloads")
        }
        KyoMenuItem {
            text: qsTr("History")
            keyHint: Qt.platform.os === "osx" ? "⌘H" : "Ctrl+H"
            onTriggered: nativeAction("history")
        }
        KyoMenuItem {
            text: qsTr("Bookmarks")
            keyHint: Qt.platform.os === "osx" ? "⇧⌘O" : "Ctrl+Shift+O"
            onTriggered: nativeAction("bookmarks")
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: qsTr("Zoom in")
            onTriggered: nativeAction("zoom_in")
        }
        KyoMenuItem {
            text: qsTr("Zoom out")
            onTriggered: nativeAction("zoom_out")
        }
        KyoMenuItem {
            text: qsTr("Actual size")
            onTriggered: nativeAction("zoom_reset")
        }
        KyoMenuItem {
            text: qsTr("Print…")
            enabled: false
            onTriggered: nativeAction("print")
        }
        KyoMenuItem {
            text: qsTr("Toggle reader view")
            enabled: /^https?:/.test(appShell.activeUrl)
            onTriggered: nativeAction("reader")
        }
        KyoMenuItem {
            text: qsTr("Picture in picture")
            onTriggered: nativeAction("picture_in_picture")
        }
        KyoMenuItem {
            text: qsTr("Capture visible page…")
            onTriggered: nativeAction("screenshot")
        }
        KyoMenuItem {
            text: qsTr("Capture full page…")
            onTriggered: nativeAction("screenshot_full")
        }
        KyoMenuItem {
            text: qsTr("Developer tools")
            onTriggered: nativeAction("devtools")
        }
        KyoMenuSeparator {}
        KyoMenuItem {
            text: qsTr("Customize Kyo…")
            keyHint: Qt.platform.os === "osx" ? "⌘," : "Ctrl+,"
            onTriggered: appShell.panel = "appearance"
        }
        KyoMenuItem {
            text: qsTr("Advanced settings…")
            onTriggered: nativeAction("engine_settings")
        }
    }
    Repeater {
        model: [
            {
                edges: Qt.LeftEdge,
                x: 0,
                y: 6,
                w: 5,
                h: appShell.height - 12,
                cursor: Qt.SizeHorCursor
            },
            {
                edges: Qt.RightEdge,
                x: appShell.width - 5,
                y: 6,
                w: 5,
                h: appShell.height - 12,
                cursor: Qt.SizeHorCursor
            },
            {
                edges: Qt.TopEdge,
                x: 6,
                y: 0,
                w: appShell.width - 12,
                h: 5,
                cursor: Qt.SizeVerCursor
            },
            {
                edges: Qt.BottomEdge,
                x: 6,
                y: appShell.height - 5,
                w: appShell.width - 12,
                h: 5,
                cursor: Qt.SizeVerCursor
            }
        ]
        delegate: MouseArea {
            required property var modelData
            x: modelData.x
            y: modelData.y
            width: modelData.w
            height: modelData.h
            cursorShape: modelData.cursor
            onPressed: backend.resizeWindow(modelData.edges)
        }
    }
    function activateShortcut(id) {
        if (id === "tab_switcher_forward" || id === "tab_switcher_backward") appShell.openTabSwitcher(id === "tab_switcher_backward");
        else if (id === "next_tab" || id === "previous_tab" || (id.startsWith("tab_") && id.length === 5) || ["duplicate","pin","mute","close_others","close_right","unsplit"].includes(id)) appShell.send({type:"activate_shortcut",action:id});
        else if (id === "address") appShell.openCommand();
        else if (id === "command") { appShell.commandText = ""; appShell.panel = "command"; }
        else if (id === "settings") appShell.panel = "appearance";
        else if (id === "history" || id === "bookmarks") appShell.panel = id;
        else if (id === "close_tab") appShell.send({type:"request_close",id:browserState.active_tab});
        else if (id === "new_tab") appShell.openNewTabCommand();
        else if (["bookmark","reopen"].includes(id)) appShell.send({type:id});
        else if (id === "sidebar") appShell.send({type:"toggle_sidebar"});
        else if (id === "tab_layout") {
            let prefs = JSON.parse(JSON.stringify(browserState.preferences));
            prefs.tab_layout = horizontalTabs ? "vertical" : "horizontal";
            appShell.send({type:"preferences",preferences:prefs});
        } else appShell.nativeAction(id);
    }
    Repeater {
        model: backend.shortcutCatalog
        delegate: Item {
            required property var modelData
            Shortcut {
                sequences: modelData.bindings
                context: Qt.ApplicationShortcut
                enabled: !backend.nativeContent && !backend.shortcutRecording
                onActivated: appShell.activateShortcut(modelData.id)
            }
        }
    }
    Shortcut {
        sequence: "Escape"
        enabled: panel !== ""
        onActivated: panel = ""
    }
    Component.onCompleted: { groupsReady = true; updateGroups(); Qt.callLater(publishViewport); }
}
