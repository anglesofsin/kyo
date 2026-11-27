// SPDX-License-Identifier: BSD-2-Clause
//! Explicit configuration backups. Never includes browsing sessions or secrets.
use crate::{Bookmark, Folder, Preferences, Space, State};
use serde::{Deserialize, Serialize};

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct Backup {
    format: String,
    version: u32,
    preferences: Preferences,
    spaces: Vec<Space>,
    folders: Vec<Folder>,
    bookmarks: Vec<Bookmark>,
}

pub fn export(state: &State) -> Result<String, String> {
    if state.private {
        return Err("Backups are unavailable in private windows".into());
    }
    serde_json::to_string_pretty(&Backup {
        format: "kyo-settings".into(),
        version: 1,
        preferences: state.preferences.clone(),
        spaces: state.spaces.clone(),
        folders: state.folders.clone(),
        bookmarks: state.bookmarks.clone(),
    })
    .map_err(|e| e.to_string())
}

pub fn restore(state: &mut State, input: &str) -> Result<(), String> {
    if state.private {
        return Err("Backups are unavailable in private windows".into());
    }
    if input.len() > 8 * 1024 * 1024 {
        return Err("Backup exceeds 8 MiB".into());
    }
    let backup: Backup = serde_json::from_str(input).map_err(|_| "Invalid Kyo backup".to_string())?;
    if backup.format != "kyo-settings"
        || backup.version != 1
        || backup.spaces.is_empty()
        || backup.spaces.len() > 256
        || backup.bookmarks.len() > 100_000
    {
        return Err("Unsupported or invalid Kyo backup".into());
    }
    let mut seen = std::collections::HashSet::new();
    for id in backup
        .spaces
        .iter()
        .map(|x| x.id)
        .chain(backup.folders.iter().map(|x| x.id))
        .chain(backup.bookmarks.iter().map(|x| x.id))
    {
        if id == 0 || !seen.insert(id) {
            return Err("Invalid backup identifiers".into());
        }
    }
    let mut candidate = state.clone();
    candidate.preferences = backup.preferences;
    let mut spaces = backup.spaces;
    let mut remap = std::collections::HashMap::new();
    for space in &mut spaces {
        let id = candidate.next_id;
        candidate.next_id = candidate.next_id.checked_add(1).ok_or("Identifier overflow")?;
        remap.insert(space.id, id);
        space.id = id;
    }
    let mut folders = backup.folders;
    for folder in &mut folders {
        folder.space = *remap.get(&folder.space).ok_or("Unknown backup space")?;
        folder.id = candidate.next_id;
        candidate.next_id = candidate.next_id.checked_add(1).ok_or("Identifier overflow")?;
    }
    let mut bookmarks = backup.bookmarks;
    for bookmark in &mut bookmarks {
        bookmark.id = candidate.next_id;
        candidate.next_id = candidate.next_id.checked_add(1).ok_or("Identifier overflow")?;
    }
    candidate.spaces = spaces;
    candidate.folders = folders;
    candidate.bookmarks = bookmarks;
    candidate.active_space = candidate.spaces[0].id;
    // Configuration restoration preserves every open page; group assignments
    // from an unrelated session must not retain dangling references.
    for tab in &mut candidate.tabs {
        tab.space = candidate.active_space;
        tab.folder = None;
    }
    candidate.closed.clear();
    candidate.split.clear();
    candidate.split_vertical = false;
    candidate.validate()?;
    *state = candidate;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn round_trip_preserves_open_pages_without_identifier_collisions() {
        let mut state = State::default();
        let original_tab = state.active_tab;
        let json = export(&state).unwrap();
        restore(&mut state, &json).unwrap();
        assert_eq!(state.active_tab, original_tab);
        state.validate().unwrap();
    }
    #[test]
    fn invalid_backup_is_transactional() {
        let mut state = State::default();
        let before = serde_json::to_value(&state).unwrap();
        assert!(restore(&mut state, "{}").is_err());
        assert_eq!(serde_json::to_value(&state).unwrap(), before);
    }
    #[test]
    fn private_and_unsupported_backups_are_rejected() {
        let mut state = State::default();
        let json = export(&state).unwrap().replace("\"version\": 1", "\"version\": 99");
        assert!(restore(&mut state, &json).is_err());
        state.private = true;
        assert!(export(&state).is_err());
        assert!(restore(&mut state, "{}").is_err());
    }
}
