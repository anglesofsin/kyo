// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic

MenuSeparator {
    implicitHeight: 9
    leftPadding: 5
    rightPadding: 5
    contentItem: Rectangle {
        implicitHeight: 1
        color: palette.windowText
        opacity: 0.12
    }
}
