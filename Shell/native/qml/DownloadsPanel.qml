// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: panel
    required property var shell
    objectName: "downloadsPanel"
    color: shell.dark ? "#2a2a2a" : "#ffffff"
    radius: 14
    Component.onCompleted: if (backend.nativeContent) backend.downloadCommand("refresh")
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 16
        RowLayout {
            Text {
                text: qsTr("Downloads")
                color: shell.ink
                font.family: kyoFontFamily
                font.pixelSize: 22
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }
            KyoButton {
                symbol: "×"
                text: qsTr("Close downloads")
                dark: shell.dark
                reducedMotion: shell.look.reduced_motion
                onClicked: shell.panel = ""
            }
        }
        SettingsTextField {
            id: search
            objectName: "downloadsSearch"
            dark: shell.dark
            Layout.fillWidth: true
            placeholderText: qsTr("Search downloads")
            Accessible.name: placeholderText
            selectByMouse: true
        }
        ListView {
            id: downloads
            objectName: "downloadsList"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            reuseItems: true
            spacing: 6
            model: backend.downloads.filter(item => item.name.toLowerCase().includes(search.text.toLowerCase()))
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool hasMenuActions: ["completed", "downloading", "paused", "failed"].includes(modelData.status)
                width: downloads.width
                height: details.implicitHeight + 24
                radius: 9
                color: shell.dark ? "#303235" : "#f0f0f1"
                Accessible.name: modelData.name + ". " + modelData.description
                TapHandler {
                    enabled: row.hasMenuActions
                    acceptedButtons: Qt.RightButton
                    onTapped: downloadMenu.popup()
                }
                KyoMenu {
                    id: downloadMenu
                    dark: shell.dark
                    reducedMotion: shell.look.reduced_motion
                    KyoMenuItem {
                        text: qsTr("Open")
                        visible: row.modelData.status === "completed"
                        height: visible ? implicitHeight : 0
                        onTriggered: backend.downloadCommand("open", row.modelData.id)
                    }
                    KyoMenuItem {
                        text: qsTr("Show in Folder")
                        visible: row.modelData.status === "completed"
                        height: visible ? implicitHeight : 0
                        onTriggered: backend.downloadCommand("reveal", row.modelData.id)
                    }
                    KyoMenuItem {
                        text: row.modelData.status === "downloading" ? qsTr("Pause") : qsTr("Resume")
                        visible: ["downloading", "paused", "failed"].includes(row.modelData.status)
                        height: visible ? implicitHeight : 0
                        enabled: !!row.modelData.canResume
                        onTriggered: backend.downloadCommand(row.modelData.status === "downloading" ? "pause" : "resume", row.modelData.id)
                    }
                    KyoMenuItem {
                        text: qsTr("Cancel")
                        visible: ["downloading", "paused"].includes(row.modelData.status)
                        height: visible ? implicitHeight : 0
                        onTriggered: backend.downloadCommand("cancel", row.modelData.id)
                    }
                }
                ColumnLayout {
                    id: details
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    spacing: 8
                    RowLayout {
                        Text {
                            text: row.modelData.name
                            textFormat: Text.PlainText
                            color: shell.ink
                            font.family: kyoFontFamily
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                        KyoButton {
                            objectName: "downloadMenu-" + row.modelData.id
                            enabled: row.hasMenuActions
                            symbol: "···"
                            size: 24
                            dark: shell.dark
                            reducedMotion: shell.look.reduced_motion
                            text: qsTr("Download actions")
                            onClicked: downloadMenu.popup()
                        }
                        KyoAction {
                            text: row.modelData.status === "downloading" ? qsTr("Pause") : qsTr("Resume")
                            visible: row.modelData.canResume && ["downloading", "paused", "failed"].includes(row.modelData.status)
                            dark: shell.dark
                            reducedMotion: shell.look.reduced_motion
                            onClicked: backend.downloadCommand(row.modelData.status === "downloading" ? "pause" : "resume", row.modelData.id)
                        }
                        KyoButton {
                            symbol: "×"
                            text: qsTr("Cancel download")
                            visible: ["downloading", "paused"].includes(row.modelData.status)
                            dark: shell.dark
                            reducedMotion: shell.look.reduced_motion
                            onClicked: backend.downloadCommand("cancel", row.modelData.id)
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 3
                        radius: 2
                        color: shell.dark ? "#46504c" : "#d9dedb"
                        visible: ["downloading", "paused"].includes(row.modelData.status)
                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, row.modelData.progress))
                            height: parent.height
                            radius: 2
                            color: shell.dark ? "#91b6a4" : "#729f8a"
                        }
                    }
                    Text {
                        text: row.modelData.description
                        textFormat: Text.PlainText
                        color: row.modelData.status === "failed" ? (shell.dark ? "#ffaaa4" : "#a83e36") : shell.muted
                        font.family: kyoFontFamily
                        font.pixelSize: 11
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }
                    RowLayout {
                        visible: row.modelData.status === "completed"
                        KyoAction {
                            text: qsTr("Open file")
                            dark: shell.dark
                            reducedMotion: shell.look.reduced_motion
                            onClicked: backend.downloadCommand("open", row.modelData.id)
                        }
                        KyoAction {
                            text: qsTr("Show in folder")
                            dark: shell.dark
                            reducedMotion: shell.look.reduced_motion
                            onClicked: backend.downloadCommand("reveal", row.modelData.id)
                        }
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: downloads.count === 0
                text: search.text.length ? qsTr("No matching downloads") : qsTr("Your downloads will appear here")
                color: shell.muted
                font.family: kyoFontFamily
                font.pixelSize: 12
            }
        }
        KyoAction {
            text: qsTr("Clear finished downloads")
            dark: shell.dark
            reducedMotion: shell.look.reduced_motion
            enabled: backend.downloads.some(item => !["downloading", "paused"].includes(item.status))
            onClicked: backend.downloadCommand("clear")
        }
    }
}
