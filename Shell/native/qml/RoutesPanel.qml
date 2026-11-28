// SPDX-License-Identifier: BSD-2-Clause
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
    id: panel
    required property var shell
    function tr(en, pt) {
        const language = shell.browserState.preferences.ui_language || "system";
        return language === "pt-BR" || (language === "system" && Qt.locale().name.startsWith("pt")) ? pt : en;
    }
    Layout.fillWidth: true
    spacing: 10
    Text {
        text: panel.tr("Link routing", "Roteamento de links")
        color: panel.shell.ink
        font.family: kyoFontFamily
        font.pixelSize: 15
        font.weight: Font.DemiBold
    }
    Text {
        text: panel.tr("Open matching websites in a chosen space. Applies to new pages; existing browsing stays in its space.", "Abra sites em um espaço escolhido. Aplica-se a novas páginas; a navegação existente permanece no espaço atual.")
        color: panel.shell.muted
        font.family: kyoFontFamily
        font.pixelSize: 12
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }
    SettingsTextField {
        id: host
        objectName: "routeHostname"
        dark: panel.shell.dark
        Layout.fillWidth: true
        placeholderText: panel.tr("Website hostname, e.g. example.com", "Domínio do site, por exemplo example.com")
        Accessible.name: placeholderText
    }
    RowLayout {
        Layout.fillWidth: true
        KyoCombo {
            reducedMotion: shell.look.reduced_motion
            id: destination
            dark: panel.shell.dark
            Layout.fillWidth: true
            model: panel.shell.browserState.spaces || []
            textRole: "name"
            valueRole: "id"
            Accessible.name: panel.tr("Destination space", "Espaço de destino")
        }
        KyoAction {
            text: panel.tr("Save rule", "Salvar regra")
            dark: panel.shell.dark
            reducedMotion: panel.shell.look.reduced_motion
            enabled: host.text.trim().length > 0 && destination.currentIndex >= 0
            onClicked: {
                panel.shell.send({type: "upsert_route", host: host.text, space: destination.currentValue, subdomains: includeSubdomains.checked});
            }
        }
    }
    KyoSwitch {
        id: includeSubdomains
        text: panel.tr("Include subdomains", "Incluir subdomínios")
        dark: panel.shell.dark
        reducedMotion: panel.shell.look.reduced_motion
        checked: true
        Layout.fillWidth: true
    }
    Repeater {
        model: panel.shell.browserState.routes || []
        delegate: RowLayout {
            id: routeRow
            required property var modelData
            Layout.fillWidth: true
            KyoSwitch {
                Layout.fillWidth: true
                text: routeRow.modelData.host + " → " + ((panel.shell.browserState.spaces || []).find(s => s.id === routeRow.modelData.space) || {}).name
                dark: panel.shell.dark
                reducedMotion: panel.shell.look.reduced_motion
                checked: routeRow.modelData.enabled
                onToggled: panel.shell.send({type: "enable_route", host: routeRow.modelData.host, enabled: checked})
            }
            KyoButton {
                symbol: "×"
                text: panel.tr("Remove routing rule", "Remover regra")
                dark: panel.shell.dark
                reducedMotion: panel.shell.look.reduced_motion
                size: 24
                onClicked: panel.shell.send({type: "remove_route", host: routeRow.modelData.host})
            }
        }
    }
}
