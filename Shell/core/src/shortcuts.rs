// SPDX-License-Identifier: BSD-2-Clause
//! Linux browser shortcuts. Empty overrides disable an action.
use serde_json::{Value, json};
use std::collections::BTreeMap;
pub type Bindings = BTreeMap<String, Vec<String>>;
pub const DEFAULTS: &[(&str, &str, &str)] = &[
    ("address", "Address bar", "Ctrl+L"),
    ("command", "Command palette", "Ctrl+K"),
    ("new_tab", "New tab", "Ctrl+T"),
    ("close_tab", "Close tab", "Ctrl+W"),
    ("reopen", "Reopen closed tab", "Ctrl+Shift+T"),
    ("bookmark", "Bookmark page", "Ctrl+D"),
    ("settings", "Settings", "Ctrl+,"),
    ("history", "History", "Ctrl+Y"),
    ("bookmarks", "Bookmarks", "Ctrl+Alt+B"),
    ("downloads", "Downloads", "Ctrl+J"),
    ("find", "Find in page", "Ctrl+F"),
    ("private_window", "Private window", "Ctrl+Shift+N"),
    ("new_window", "New window", "Ctrl+N"),
    ("copy_url", "Copy URL", "Ctrl+Shift+C"),
    ("reload", "Reload", "Ctrl+R"),
    ("back", "Back", "Alt+Left"),
    ("forward", "Forward", "Alt+Right"),
    ("zoom_in", "Zoom in", "Ctrl+="),
    ("zoom_out", "Zoom out", "Ctrl+-"),
    ("zoom_reset", "Reset zoom", "Ctrl+0"),
    ("fullscreen", "Full screen", "F11"),
    ("devtools", "Developer tools", "F12"),
    ("reader", "Toggle reader view", "Ctrl+Alt+R"),
    ("sidebar", "Toggle sidebar", "Ctrl+S"),
    ("tab_layout", "Toggle tab layout", "Ctrl+Shift+S"),
    ("next_tab", "Next tab", "Ctrl+PageDown"),
    ("previous_tab", "Previous tab", "Ctrl+PageUp"),
    ("tab_1", "Select tab 1", "Ctrl+1"),
    ("tab_2", "Select tab 2", "Ctrl+2"),
    ("tab_3", "Select tab 3", "Ctrl+3"),
    ("tab_4", "Select tab 4", "Ctrl+4"),
    ("tab_5", "Select tab 5", "Ctrl+5"),
    ("tab_6", "Select tab 6", "Ctrl+6"),
    ("tab_7", "Select tab 7", "Ctrl+7"),
    ("tab_8", "Select tab 8", "Ctrl+8"),
    ("tab_9", "Select last tab", "Ctrl+9"),
    ("duplicate", "Duplicate tab", ""),
    ("pin", "Pin or unpin tab", ""),
    ("mute", "Mute or unmute tab", ""),
    ("close_others", "Close other tabs", ""),
    ("close_right", "Close tabs after current", ""),
    ("unsplit", "Exit split view", ""),
    ("screenshot", "Capture page area", "Ctrl+Shift+2"),
    ("screenshot_full", "Capture full page", ""),
    ("picture_in_picture", "Picture in picture", "Ctrl+Shift+P"),
    ("site_settings", "Site permissions", ""),
    ("engine_settings", "Advanced settings", ""),
    ("import_bookmarks", "Import bookmarks", ""),
    ("export_bookmarks", "Export bookmarks", ""),
    ("import_theme", "Import appearance", ""),
    ("export_theme", "Export appearance", ""),
    ("force_reload", "Reload without cache", "Ctrl+Shift+R"),
    ("find_next", "Find next", "Ctrl+G"),
    ("find_previous", "Find previous", "Ctrl+Shift+G"),
    ("stop", "Stop loading", "Ctrl+."),
    ("close_window", "Close window", "Ctrl+Shift+W"),
    ("open_file", "Open file", "Ctrl+O"),
    ("tab_switcher_forward", "Recent tab switcher", "Ctrl+Tab"),
    (
        "tab_switcher_backward",
        "Recent tab switcher backwards",
        "Ctrl+Shift+Tab",
    ),
];
pub fn defaults(id: &str, key: &str) -> Vec<String> {
    let mut keys = if key.is_empty() { vec![] } else { vec![key.to_string()] };
    let aliases: &[&str] = match id {
        "next_tab" => &["Ctrl+Shift+]"],
        "previous_tab" => &["Ctrl+Shift+["],
        "force_reload" => &["Shift+F5"],
        "find_next" => &["F3"],
        "find_previous" => &["Shift+F3"],
        "address" => &["F6", "Alt+D"],
        "history" => &["Ctrl+H"],
        "bookmarks" => &["Ctrl+Shift+O"],
        "reload" => &["F5"],
        "downloads" => &["Ctrl+Alt+L"],
        "zoom_in" => &["Ctrl+Shift+="],
        _ => &[],
    };
    keys.extend(aliases.iter().map(|s| s.to_string()));
    keys
}
pub fn catalog(custom: &Bindings) -> Vec<Value> {
    DEFAULTS.iter().map(|(id,label,key)| json!({"id":id,"label":label,"defaults":defaults(id,key),"bindings":custom.get(*id).cloned().unwrap_or_else(||defaults(id,key)),"modified":custom.contains_key(*id)})).collect()
}
pub fn validate(action: &str, keys: &[String], custom: &Bindings) -> Result<(), String> {
    if !DEFAULTS.iter().any(|x| x.0 == action) {
        return Err("Unknown shortcut action".into());
    }
    if keys.len() > 4 {
        return Err("At most four alternatives are supported".into());
    }
    for (i, key) in keys.iter().enumerate() {
        let parts: Vec<_> = key.split('+').collect();
        if key.len() > 64
            || parts.is_empty()
            || parts.iter().any(|p| p.is_empty())
            || keys[..i].contains(key)
            || parts[..parts.len() - 1]
                .iter()
                .any(|p| !["Ctrl", "Alt", "Shift", "Meta"].contains(p))
            || !parts.last().is_some_and(|p| {
                p.len() == 1 && p.chars().all(|c| c.is_ascii_graphic())
                    || [
                        "Left",
                        "Right",
                        "Up",
                        "Down",
                        "Tab",
                        "Home",
                        "End",
                        "PageUp",
                        "PageDown",
                        "Space",
                        "Return",
                        "Enter",
                        "Backspace",
                        "Delete",
                        "Escape",
                    ]
                    .contains(p)
                    || p.strip_prefix('F')
                        .and_then(|n| n.parse::<u8>().ok())
                        .is_some_and(|n| (1..=35).contains(&n))
            })
        {
            return Err("Invalid keyboard combination".into());
        }
        for (other, _, default) in DEFAULTS {
            if *other != action
                && custom
                    .get(*other)
                    .cloned()
                    .unwrap_or_else(|| defaults(other, default))
                    .contains(key)
            {
                return Err(format!("Shortcut already assigned to {other}"));
            }
        }
    }
    Ok(())
}
pub fn validate_all(custom: &Bindings) -> Result<(), String> {
    for (action, keys) in custom {
        validate(action, keys, custom)?;
    }
    Ok(())
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn defaults_are_unique() {
        assert!(
            validate_all(
                &DEFAULTS
                    .iter()
                    .map(|(a, _, k)| (a.to_string(), defaults(a, k)))
                    .collect()
            )
            .is_ok()
        );
    }
    #[test]
    fn overrides_and_conflicts() {
        let mut custom = Bindings::new();
        assert!(validate("new_tab", &["Ctrl+W".into()], &custom).is_err());
        custom.insert("close_tab".into(), vec![]);
        assert!(validate("new_tab", &["Ctrl+W".into()], &custom).is_ok());
        assert!(validate("unknown", &[], &custom).is_err());
        assert!(validate("new_tab", &["Ctrl+".into()], &custom).is_err());
        assert_eq!(
            catalog(&custom).iter().find(|v| v["id"] == "close_tab").unwrap()["bindings"],
            json!([])
        );
    }
}
