// SPDX-License-Identifier: BSD-2-Clause
//! Bookmark hierarchy. Folder removal preserves its children; moves never create cycles.
use crate::{Bookmark, Command, Id, State, label};
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct BookmarkFolder {
    pub id: Id,
    pub name: String,
    #[serde(default)]
    pub parent: Option<Id>,
}

#[derive(Clone, Debug)]
pub struct BookmarkRemoval {
    pub bookmark: Bookmark,
    pub index: usize,
}

impl State {
    pub(crate) fn remember_bookmark_removal(&mut self, batch: Vec<BookmarkRemoval>) {
        if batch.is_empty() {
            return;
        }
        self.deleted_bookmarks.push(batch);
        while self.deleted_bookmarks.len() > 20 || self.deleted_bookmarks.iter().map(Vec::len).sum::<usize>() > 10000 {
            self.deleted_bookmarks.remove(0);
        }
    }

    pub(crate) fn validate_collections(&self) -> Result<(), String> {
        if self.bookmark_folders.len() > 512 {
            return Err("Bookmark folder limit reached".into());
        }
        let mut ids = HashSet::new();
        for folder in &self.bookmark_folders {
            label(&folder.name)?;
            if folder.id == 0 || !ids.insert(folder.id) {
                return Err("Duplicate bookmark folder".into());
            }
        }
        for folder in &self.bookmark_folders {
            let mut visited = HashSet::new();
            visited.insert(folder.id);
            let mut parent = folder.parent;
            while let Some(id) = parent {
                if !visited.insert(id) || visited.len() > 64 {
                    return Err("Bookmark folders cannot contain cycles or exceed 64 levels".into());
                }
                parent = self
                    .bookmark_folders
                    .iter()
                    .find(|f| f.id == id)
                    .ok_or("Bookmark parent no longer exists")?
                    .parent;
            }
        }
        for bookmark in &self.bookmarks {
            if bookmark.folder.is_some_and(|id| !ids.contains(&id)) {
                return Err("Bookmark folder no longer exists".into());
            }
        }
        Ok(())
    }

    pub(crate) fn bookmark_urls(&self, root: Option<Id>) -> Result<Vec<String>, String> {
        if root.is_some_and(|id| !self.bookmark_folders.iter().any(|f| f.id == id)) {
            return Err("Bookmark folder no longer exists".into());
        }
        let mut folders = HashSet::new();
        if let Some(id) = root {
            folders.insert(id);
        }
        loop {
            let before = folders.len();
            for folder in &self.bookmark_folders {
                if root.is_none() || folder.parent.is_some_and(|id| folders.contains(&id)) {
                    folders.insert(folder.id);
                }
            }
            if before == folders.len() {
                break;
            }
        }
        let mut seen = HashSet::new();
        Ok(self
            .bookmarks
            .iter()
            .filter(|b| root.is_none() || b.folder.is_some_and(|id| folders.contains(&id)))
            .filter(|b| seen.insert(b.url.as_str()))
            .map(|b| b.url.clone())
            .collect())
    }

    fn selected_bookmarks(&self, ids: Vec<Id>) -> Result<HashSet<Id>, String> {
        if ids.len() > 10000 {
            return Err("Bookmark selection exceeds collection limits".into());
        }
        let ids: HashSet<_> = ids.into_iter().collect();
        let existing: HashSet<_> = self.bookmarks.iter().map(|b| b.id).collect();
        if !ids.is_subset(&existing) {
            return Err("A selected bookmark no longer exists".into());
        }
        Ok(ids)
    }

    pub(crate) fn apply_collection(&mut self, command: Command) -> Result<(), String> {
        match command {
            Command::BookmarkToFolder { folder } => {
                let page = &self.tabs[self.tab_index(self.active_tab)?];
                if !page.url.starts_with("https://") && !page.url.starts_with("http://") {
                    return Err("Choose a web page to bookmark".into());
                }
                if !self.bookmarks.iter().any(|b| b.folder == folder && b.url == page.url) {
                    if self.bookmarks.len() >= 10000 {
                        return Err("Bookmark limit reached".into());
                    }
                    let title = page.title.clone();
                    let url = page.url.clone();
                    let id = self.allocate()?;
                    self.bookmarks.push(Bookmark { id, title, url, folder });
                }
            }
            Command::ReorderBookmark { id, before } => {
                if id != before {
                    let folder = self
                        .bookmarks
                        .iter()
                        .find(|b| b.id == before)
                        .ok_or("Bookmark destination no longer exists")?
                        .folder;
                    let index = self
                        .bookmarks
                        .iter()
                        .position(|b| b.id == id)
                        .ok_or("Bookmark no longer exists")?;
                    let mut bookmark = self.bookmarks.remove(index);
                    bookmark.folder = folder;
                    let destination = self
                        .bookmarks
                        .iter()
                        .position(|b| b.id == before)
                        .ok_or("Bookmark destination no longer exists")?;
                    self.bookmarks.insert(destination, bookmark);
                }
            }
            Command::NewBookmarkFolder { name, parent } => {
                let name = label(&name)?;
                let id = self.allocate()?;
                self.bookmark_folders.push(BookmarkFolder { id, name, parent });
            }
            Command::RenameBookmarkFolder { id, name } => {
                let name = label(&name)?;
                self.bookmark_folders
                    .iter_mut()
                    .find(|f| f.id == id)
                    .ok_or("Bookmark folder no longer exists")?
                    .name = name;
            }
            Command::MoveBookmarkFolder { id, parent } => {
                self.bookmark_folders
                    .iter_mut()
                    .find(|f| f.id == id)
                    .ok_or("Bookmark folder no longer exists")?
                    .parent = parent;
            }
            Command::DeleteBookmarkFolder { id } => {
                if let Some(index) = self.bookmark_folders.iter().position(|f| f.id == id) {
                    let folder = self.bookmark_folders.remove(index);
                    for child in &mut self.bookmark_folders {
                        if child.parent == Some(id) {
                            child.parent = folder.parent;
                        }
                    }
                    for bookmark in &mut self.bookmarks {
                        if bookmark.folder == Some(id) {
                            bookmark.folder = folder.parent;
                        }
                    }
                }
            }
            Command::MoveBookmark { id, folder } => {
                self.bookmarks
                    .iter_mut()
                    .find(|b| b.id == id)
                    .ok_or("Bookmark no longer exists")?
                    .folder = folder;
            }
            Command::MoveBookmarks { ids, folder } => {
                let ids = self.selected_bookmarks(ids)?;
                for bookmark in &mut self.bookmarks {
                    if ids.contains(&bookmark.id) {
                        bookmark.folder = folder;
                    }
                }
            }
            Command::RemoveBookmarks { ids } => {
                let ids = self.selected_bookmarks(ids)?;
                let mut remaining = Vec::with_capacity(self.bookmarks.len());
                let mut removed = Vec::new();
                for (index, bookmark) in self.bookmarks.drain(..).enumerate() {
                    if ids.contains(&bookmark.id) {
                        removed.push(BookmarkRemoval { bookmark, index });
                    } else {
                        remaining.push(bookmark);
                    }
                }
                self.bookmarks = remaining;
                self.remember_bookmark_removal(removed);
            }
            Command::ImportBookmarkTree { folders, entries } => {
                if folders.len() + self.bookmark_folders.len() > 512 || entries.len() + self.bookmarks.len() > 10000 {
                    return Err("Bookmark import exceeds collection limits".into());
                }
                let mut remap = HashMap::new();
                for folder in &folders {
                    if folder.id == 0 || remap.contains_key(&folder.id) {
                        return Err("Invalid imported folder identifiers".into());
                    }
                    remap.insert(folder.id, self.allocate()?);
                }
                for folder in folders {
                    let parent = folder
                        .parent
                        .map(|id| remap.get(&id).copied().ok_or("Unknown imported parent"))
                        .transpose()?;
                    self.bookmark_folders.push(BookmarkFolder {
                        id: remap[&folder.id],
                        name: label(&folder.name)?,
                        parent,
                    });
                }
                for entry in entries {
                    let folder = entry
                        .folder
                        .map(|id| remap.get(&id).copied().ok_or("Unknown imported bookmark folder"))
                        .transpose()?;
                    let url = self.preferences.resolve(&entry.url)?;
                    if url.starts_with("about:") {
                        continue;
                    }
                    if self.bookmarks.iter().any(|b| b.folder == folder && b.url == url) {
                        continue;
                    }
                    let title = entry.title.chars().filter(|c| !c.is_control()).take(512).collect();
                    let id = self.allocate()?;
                    self.bookmarks.push(Bookmark { id, title, url, folder });
                }
            }
            _ => return Err("Not a collection command".into()),
        }
        self.validate_collections()
    }
}

/// Parse the conventional Netscape DL/DT/H3 tree without executing page content.
pub(crate) fn parse_html(html: &str) -> Result<(Vec<BookmarkFolder>, Vec<Bookmark>), String> {
    fn walk(
        element: scraper::ElementRef<'_>,
        parent: Option<Id>,
        pending: &mut Option<String>,
        depth: usize,
        folders: &mut Vec<BookmarkFolder>,
        entries: &mut Vec<Bookmark>,
    ) -> Result<(), String> {
        if depth > 128 {
            return Err("Bookmark HTML is nested too deeply".into());
        }
        for child in element.children().filter_map(scraper::ElementRef::wrap) {
            match child.value().name() {
                "h3" => *pending = Some(label(&child.text().collect::<String>())?),
                "dl" => {
                    let folder = if let Some(name) = pending.take() {
                        if folders.len() >= 512 {
                            return Err("Bookmark folder limit reached".into());
                        }
                        let id = folders.len() as Id + 1;
                        folders.push(BookmarkFolder { id, name, parent });
                        Some(id)
                    } else {
                        parent
                    };
                    walk(child, folder, &mut None, depth + 1, folders, entries)?;
                }
                "a" => {
                    *pending = None;
                    if let Some(url) = child.value().attr("href") {
                        let lower = url.to_ascii_lowercase();
                        if lower.starts_with("https://") || lower.starts_with("http://") {
                            if entries.len() >= 10000 {
                                return Err("Bookmark import exceeds 10,000 entries".into());
                            }
                            entries.push(Bookmark {
                                id: 0,
                                folder: parent,
                                title: child.text().collect(),
                                url: url.into(),
                            });
                        }
                    }
                }
                "script" | "style" => {}
                _ => walk(child, parent, pending, depth + 1, folders, entries)?,
            }
        }
        Ok(())
    }
    let document = scraper::Html::parse_document(html);
    let mut folders = Vec::new();
    let mut entries = Vec::new();
    walk(document.root_element(), None, &mut None, 0, &mut folders, &mut entries)?;
    if folders.is_empty() && entries.is_empty() {
        return Err("No web bookmarks were found in this HTML file".into());
    }
    Ok((folders, entries))
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn removed_bookmarks_can_be_restored_but_undo_is_not_persisted() {
        let mut state = State::default();
        state.dispatch(
            Command::Navigate {
                input: "https://undo.example/".into(),
            },
            0,
        );
        state.dispatch(Command::Bookmark, 0);
        let id = state.bookmarks[0].id;
        let response = state.dispatch(Command::RemoveBookmark { id }, 0);
        assert!(response.can_undo_bookmark);
        assert!(state.bookmarks.is_empty());
        let saved = serde_json::to_string(&state).unwrap();
        assert!(!saved.contains("deleted_bookmarks"));
        state.dispatch(Command::RestoreBookmark, 0);
        assert_eq!(state.bookmarks[0].id, id);
        assert!(state.validate().is_ok());
    }

    #[test]
    fn html_preserves_nested_folders_and_ignores_active_content() {
        let html = r#"<!DOCTYPE NETSCAPE-Bookmark-file-1><DL><p><DT><H3>Work</H3><DL><p><DT><A HREF="https://example.com/">One</A><DT><H3>Nested</H3><DL><p><DT><A HREF="https://example.org/?a=1&amp;b=2">Two &amp; tools</A><DT><A HREF="javascript:alert(1)">Skip</A></DL><p></DL><p></DL><script>throw Error('never execute')</script>"#;
        let (folders, entries) = parse_html(html).expect("valid browser export");
        assert_eq!(folders.len(), 2);
        assert_eq!(entries.len(), 2);
        assert_eq!(folders[1].parent, Some(folders[0].id));
        assert_eq!(entries[1].folder, Some(folders[1].id));
        assert_eq!(entries[1].title, "Two & tools");
    }
    #[test]
    fn invalid_tree_import_is_atomic() {
        let mut state = State::default();
        let before = state.next_id;
        let response = state.dispatch(
            Command::ImportBookmarkTree {
                folders: vec![BookmarkFolder {
                    id: 1,
                    name: "Broken".into(),
                    parent: Some(2),
                }],
                entries: vec![],
            },
            0,
        );
        assert!(response.error.is_some());
        assert!(state.bookmark_folders.is_empty());
        assert_eq!(state.next_id, before);
    }
    #[test]
    fn folder_opening_activates_first_and_keeps_remaining_tabs_in_background() {
        let mut state = State::default();
        state.dispatch(
            Command::ImportBookmarkTree {
                folders: vec![BookmarkFolder {
                    id: 42,
                    name: "Saved".into(),
                    parent: None,
                }],
                entries: vec![
                    Bookmark {
                        id: 1,
                        title: "First".into(),
                        url: "https://first.example/".into(),
                        folder: Some(42),
                    },
                    Bookmark {
                        id: 2,
                        title: "Second".into(),
                        url: "https://second.example/".into(),
                        folder: Some(42),
                    },
                ],
            },
            0,
        );
        let folder = state.bookmark_folders[0].id;
        let response = state.dispatch(Command::OpenBookmarkFolder { folder: Some(folder) }, 1);
        assert!(response.error.is_none());
        assert_eq!(
            state.tabs.iter().find(|t| t.id == state.active_tab).unwrap().url,
            "https://first.example/"
        );
        assert_eq!(response.effects.iter().filter(|e| e["background"] == true).count(), 1);
    }
    #[test]
    fn backup_retains_bookmark_hierarchy_with_new_ids() {
        let mut state = State::default();
        state.dispatch(
            Command::NewBookmarkFolder {
                name: "Saved".into(),
                parent: None,
            },
            0,
        );
        let folder = state.bookmark_folders[0].id;
        state.dispatch(
            Command::Navigate {
                input: "https://example.com/".into(),
            },
            0,
        );
        state.dispatch(Command::BookmarkToFolder { folder: Some(folder) }, 0);
        let backup = crate::backup::export(&state).unwrap();
        crate::backup::restore(&mut state, &backup).unwrap();
        assert_eq!(state.bookmarks[0].folder, Some(state.bookmark_folders[0].id));
        assert_ne!(state.bookmark_folders[0].id, folder);
        assert!(state.validate().is_ok());
    }

    #[test]
    fn cyclic_move_rolls_back_and_deleting_parent_keeps_children() {
        let mut state = State::default();
        assert!(
            state
                .dispatch(
                    Command::NewBookmarkFolder {
                        name: "Root".into(),
                        parent: None
                    },
                    0
                )
                .error
                .is_none()
        );
        let root = state.bookmark_folders[0].id;
        state.dispatch(
            Command::NewBookmarkFolder {
                name: "Child".into(),
                parent: Some(root),
            },
            0,
        );
        let child = state.bookmark_folders[1].id;
        assert!(
            state
                .dispatch(
                    Command::MoveBookmarkFolder {
                        id: root,
                        parent: Some(child)
                    },
                    0
                )
                .error
                .is_some()
        );
        assert_eq!(state.bookmark_folders[0].parent, None);
        state.dispatch(Command::DeleteBookmarkFolder { id: root }, 0);
        assert_eq!(state.bookmark_folders.len(), 1);
        assert_eq!(state.bookmark_folders[0].parent, None);
        assert!(state.validate().is_ok());
    }
    #[test]
    fn import_remaps_all_folder_references() {
        let mut state = State::default();
        let response = state.dispatch(
            Command::ImportBookmarkTree {
                folders: vec![BookmarkFolder {
                    id: 42,
                    name: "Imported".into(),
                    parent: None,
                }],
                entries: vec![Bookmark {
                    id: 43,
                    title: "Page".into(),
                    url: "https://example.com/".into(),
                    folder: Some(42),
                }],
            },
            0,
        );
        assert!(response.error.is_none());
        assert_ne!(state.bookmark_folders[0].id, 42);
        assert_eq!(state.bookmarks[0].folder, Some(state.bookmark_folders[0].id));
        assert!(state.validate().is_ok());
    }
}

#[cfg(test)]
mod batch_undo_tests {
    use super::*;
    #[test]
    fn one_undo_restores_a_whole_batch_in_its_previous_order() {
        let mut state = State::default();
        for input in [
            "https://first.example/",
            "https://middle.example/",
            "https://last.example/",
        ] {
            state.dispatch(Command::Navigate { input: input.into() }, 0);
            state.dispatch(Command::Bookmark, 0);
        }
        let before: Vec<_> = state.bookmarks.iter().map(|b| b.id).collect();
        state.dispatch(
            Command::RemoveBookmarks {
                ids: vec![before[0], before[2]],
            },
            1,
        );
        assert_eq!(state.bookmarks.len(), 1);
        state.dispatch(Command::RestoreBookmark, 2);
        assert_eq!(state.bookmarks.iter().map(|b| b.id).collect::<Vec<_>>(), before);
        assert!(state.deleted_bookmarks.is_empty());
    }
}
