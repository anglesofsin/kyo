// SPDX-License-Identifier: BSD-2-Clause
//! Engine-independent presentation contract. Qt consumes it without owning the
//! catalog or the chrome geometry. This does not replace the Qt renderer.
use serde::Serialize;

#[derive(Clone, Copy, Debug, Serialize)]
pub struct Metrics {
    pub row_height: u16,
    pub row_gap: u16,
    pub row_radius: u16,
    pub icon_box: u16,
    pub navigation_glyph: u16,
    pub close_slot: u16,
    pub toolbar_height: u16,
    pub button_size: u16,
    pub field_height: u16,
    pub page_inset: u16,
    pub settings_sidebar: u16,
    pub fast: u16,
    pub base: u16,
    pub slow: u16,
}

pub const METRICS: Metrics = Metrics {
    row_height: 34,
    row_gap: 3,
    row_radius: 10,
    icon_box: 16,
    navigation_glyph: 13,
    close_slot: 22,
    toolbar_height: 41,
    button_size: 30,
    field_height: 30,
    page_inset: 9,
    settings_sidebar: 214,
    fast: 100,
    base: 150,
    slow: 250,
};

#[derive(Clone, Copy, Debug, Serialize)]
pub struct Category {
    pub id: &'static str,
    pub title: &'static str,
    pub title_pt: &'static str,
    pub icon: &'static str,
    pub tint: &'static str,
    pub keywords: &'static str,
}

pub const CATEGORIES: &[Category] = &[
    Category {
        id: "appearance",
        title: "Appearance",
        title_pt: "Aparência",
        icon: "sliders-horizontal",
        tint: "#af52de",
        keywords: "theme gradient colors material blur tema gradiente cores vidro",
    },
    Category {
        id: "tabs",
        title: "Tabs & spaces",
        title_pt: "Guias e espaços",
        icon: "panel-left",
        tint: "#5856d6",
        keywords: "session sleep pinned restore group sessão suspensão fixadas restaurar grupos",
    },
    Category {
        id: "navigation",
        title: "Navigation",
        title_pt: "Navegação",
        icon: "compass",
        tint: "#007aff",
        keywords: "sidebar address toolbar URL zoom barra endereço",
    },
    Category {
        id: "search",
        title: "Search",
        title_pt: "Pesquisa",
        icon: "search",
        tint: "#ff9500",
        keywords: "engine keyword Google DuckDuckGo Brave mecanismo palavra-chave busca",
    },
    Category {
        id: "profiles",
        title: "Profiles",
        title_pt: "Perfis",
        icon: "users",
        tint: "#30b0c7",
        keywords: "backup export import local account conta importar exportar",
    },
    Category {
        id: "privacy",
        title: "Privacy & security",
        title_pt: "Privacidade e segurança",
        icon: "shield-check",
        tint: "#34c759",
        keywords: "tracking history cookie blocker rastreamento histórico bloqueador",
    },
    Category {
        id: "passwords",
        title: "Passwords & autofill",
        title_pt: "Senhas e preenchimento",
        icon: "key-round",
        tint: "#8e8e93",
        keywords: "credentials login password autofill credenciais preencher",
    },
    Category {
        id: "downloads",
        title: "Downloads",
        title_pt: "Downloads",
        icon: "download",
        tint: "#34c759",
        keywords: "folder files save pasta arquivos salvar",
    },
    Category {
        id: "permissions",
        title: "Site permissions",
        title_pt: "Permissões de sites",
        icon: "lock-keyhole",
        tint: "#007aff",
        keywords: "microphone camera location notification cache data microfone câmera localização notificações dados",
    },
    Category {
        id: "shortcuts",
        title: "Keyboard shortcuts",
        title_pt: "Atalhos do teclado",
        icon: "keyboard",
        tint: "#8e8e93",
        keywords: "keys Ctrl Alt Shift F5 teclas keyboard",
    },
    Category {
        id: "accessibility",
        title: "Accessibility",
        title_pt: "Acessibilidade",
        icon: "accessibility",
        tint: "#007aff",
        keywords: "contrast motion transparency scale text contraste movimento transparência escala texto",
    },
    Category {
        id: "languages",
        title: "Languages",
        title_pt: "Idiomas",
        icon: "globe",
        tint: "#af52de",
        keywords: "language português english tradução translation idioma",
    },
    Category {
        id: "about",
        title: "About Kyo",
        title_pt: "Sobre o Kyo",
        icon: "info",
        tint: "#8e8e93",
        keywords: "version license update runtime commit versão licença atualização",
    },
];

#[derive(Serialize)]
pub struct Presentation {
    pub version: u8,
    pub metrics: Metrics,
    pub categories: &'static [Category],
}

pub fn contract() -> Presentation {
    Presentation {
        version: 1,
        metrics: METRICS,
        categories: CATEGORIES,
    }
}

/// Clamp a saved sidebar without stealing all page space in a compact window.
pub fn sidebar_width(saved: u16, window: u16) -> u16 {
    saved.clamp(160, 400).min(window.saturating_sub(310).max(160))
}

/// A common, finite motion policy for every frontend. Reduced motion never
/// blocks interaction on a delayed completion callback.
pub fn motion_duration(duration: u16, reduced: bool) -> u16 {
    if reduced { 0 } else { duration.min(400) }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn catalog_routes_are_unique_and_have_accessible_labels() {
        let mut ids = std::collections::HashSet::new();
        for item in CATEGORIES {
            assert!(ids.insert(item.id));
            assert!(!item.title.is_empty() && !item.title_pt.is_empty());
            assert!(!item.icon.contains('/') && item.tint.len() == 7);
        }
    }
    #[test]
    fn compact_window_retains_room_for_page() {
        assert_eq!(sidebar_width(400, 500), 190);
        assert_eq!(sidebar_width(190, 1440), 190);
        assert_eq!(sidebar_width(0, 500), 160);
        assert_eq!(sidebar_width(u16::MAX, 1440), 400);
    }
    #[test]
    fn reduced_motion_does_not_wait_for_visual_transitions() {
        assert_eq!(motion_duration(150, true), 0);
        assert_eq!(motion_duration(u16::MAX, false), 400);
    }
}
