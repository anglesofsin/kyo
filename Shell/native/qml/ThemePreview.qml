// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: preview
    required property var shell
    implicitHeight: 92
    radius: 10
    color: shell.dark ? "#181b1c" : "#e5e8e5"
    border.width: 1
    border.color: shell.dark ? "#30ffffff" : "#18000000"
    Rectangle {
        width: parent.width * 0.27
        height: parent.height
        radius: 10
        gradient: Gradient {
            GradientStop {
                position: 0
                color: preview.shell.look.colors[0]
            }
            GradientStop {
                position: 1
                color: preview.shell.look.colors[2] || preview.shell.look.colors[0]
            }
        }
        opacity: preview.shell.dark ? 0.3 : 0.8
    }
    Row {
        x: 9
        y: 9
        spacing: 4
        Repeater {
            model: ["#ff5f57", "#febc2e", "#28c840"]
            Rectangle {
                required property color modelData
                width: 5
                height: 5
                radius: 3
                color: modelData
            }
        }
    }
    Column {
        x: 8
        y: 29
        width: parent.width * 0.27 - 16
        spacing: 6
        Repeater {
            model: 3
            Rectangle {
                width: parent.width
                height: 9
                radius: 3
                color: preview.shell.dark ? "#2fffffff" : "#90ffffff"
            }
        }
    }
    Rectangle {
        x: parent.width * 0.27 + 5
        y: 7
        width: parent.width * 0.73 - 12
        height: parent.height - 14
        radius: Math.min(8, preview.shell.look.radius)
        color: preview.shell.dark ? "#292c2d" : "#fcfcfb"
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.7
            height: 14
            radius: 5
            color: preview.shell.dark ? "#484d4c" : "#e8ece9"
        }
    }
    Accessible.ignored: true
}
