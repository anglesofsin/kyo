// SPDX-License-Identifier: BSD-2-Clause
//! Bounded, local command lookup. Only registered browser actions are returned.
use crate::shortcuts::{self, Bindings};
use serde_json::{Value, json};

pub fn query(text: &str, bindings: &Bindings) -> Option<Vec<Value>> {
    let needle = text.trim_start().strip_prefix('>')?.trim().to_lowercase();
    let words: Vec<_> = needle.split_whitespace().collect();
    let mut matches = Vec::new();
    for (order, (id, title, key)) in shortcuts::DEFAULTS.iter().enumerate() {
        let aliases = match *id {
            "settings" => "configurações configuracoes preferencias preferências",
            "history" => "histórico historico visitas",
            "bookmarks" => "favoritos marcadores",
            "downloads" => "transferências transferencias arquivos",
            "new_tab" => "nova aba guia abrir",
            "reopen" => "restaurar reabrir aba fechada",
            "sidebar" => "barra lateral ocultar exibir",
            "private_window" => "janela privada anônima anonima",
            _ => "",
        };
        let name = id.replace('_', " ");
        let label = title.to_lowercase();
        let haystack = format!("{name} {label} {aliases}");
        if !words.iter().all(|word| haystack.contains(word)) {
            continue;
        }
        let rank = if !needle.is_empty() && (needle == label || needle == name) {
            0
        } else if !needle.is_empty() && label.starts_with(&needle) {
            1
        } else {
            2
        };
        let keys = bindings
            .get(*id)
            .cloned()
            .unwrap_or_else(|| shortcuts::defaults(id, key));
        matches.push((
            rank,
            order,
            json!({"kind":"command", "action":id, "title":title, "url":keys.join(" / ")}),
        ));
    }
    matches.sort_by_key(|(rank, order, _)| (*rank, *order));
    Some(matches.into_iter().take(12).map(|(_, _, value)| value).collect())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn explicit_prefix_and_bounded_registered_actions() {
        assert!(query("https://example.com/", &Bindings::new()).is_none());
        let rows = query(">", &Bindings::new()).unwrap();
        assert_eq!(rows.len(), 12);
        assert!(
            rows.iter()
                .all(|row| shortcuts::DEFAULTS.iter().any(|(id, _, _)| row["action"] == *id))
        );
    }
    #[test]
    fn exact_match_ranks_first_and_honors_disabled_or_custom_keys() {
        let mut bindings = Bindings::new();
        bindings.insert("settings".into(), vec!["F9".into()]);
        let rows = query("> settings", &bindings).unwrap();
        assert_eq!(rows[0]["action"], "settings");
        assert_eq!(rows[0]["url"], "F9");
        bindings.insert("settings".into(), vec![]);
        assert_eq!(query("> settings", &bindings).unwrap()[0]["url"], "");
    }
    #[test]
    fn portuguese_search_and_unknown_commands_stay_local() {
        assert_eq!(
            query("  > configurações", &Bindings::new()).unwrap()[0]["action"],
            "settings"
        );
        assert!(
            query("> non-existing-native-action", &Bindings::new())
                .unwrap()
                .is_empty()
        );
    }
}
