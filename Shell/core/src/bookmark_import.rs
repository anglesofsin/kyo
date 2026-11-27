// SPDX-License-Identifier: BSD-2-Clause
//! Import explicit user-selected bookmark exports, never a live browser profile.
use crate::{Bookmark, BookmarkFolder, Id};
use serde_json::Value;

pub(crate) fn parse(value: Value) -> Result<(Vec<BookmarkFolder>, Vec<Bookmark>), String> {
    fn walk(
        node: &Value,
        parent: Option<Id>,
        depth: usize,
        visited: &mut usize,
        folders: &mut Vec<BookmarkFolder>,
        entries: &mut Vec<Bookmark>,
    ) -> Result<(), String> {
        *visited += 1;
        if depth > 64 || *visited > 11000 {
            return Err("Bookmark tree exceeds import limits".into());
        }
        if !node.is_object() {
            return Err("Bookmark tree contains an invalid node".into());
        }
        let kind = node.get("type").and_then(Value::as_str).unwrap_or("");
        let title = node
            .get("name")
            .or_else(|| node.get("title"))
            .and_then(Value::as_str)
            .unwrap_or("");
        let url = node.get("url").or_else(|| node.get("uri")).and_then(Value::as_str);
        if let Some(raw) = url {
            // Browser exports can contain bookmarklets and unsupported schemes.
            // Skip these rather than treating them as search terms or executing them.
            if let Ok(url) = url::Url::parse(raw)
                && matches!(url.scheme(), "http" | "https")
                && url.username().is_empty()
                && url.password().is_none()
            {
                entries.push(Bookmark {
                    id: 0,
                    folder: parent,
                    title: title.chars().filter(|c| !c.is_control()).take(512).collect(),
                    url: url.into(),
                });
            }
        } else if let Some(children) = node.get("children").and_then(Value::as_array) {
            let parent = if title.trim().is_empty() {
                parent
            } else {
                if folders.len() >= 512 {
                    return Err("Bookmark folder limit reached".into());
                }
                let id = folders.len() as Id + 1;
                let name: String = title.chars().filter(|c| !c.is_control()).take(80).collect();
                if name.trim().is_empty() {
                    parent
                } else {
                    folders.push(BookmarkFolder { id, parent, name });
                    Some(id)
                }
            };
            for child in children {
                walk(child, parent, depth + 1, visited, folders, entries)?;
            }
        } else if !matches!(kind, "text/x-moz-place-separator" | "separator") {
            return Err("Bookmark node has neither a URL nor children".into());
        }
        if entries.len() > 10000 {
            return Err("Bookmark limit reached".into());
        }
        Ok(())
    }
    let mut folders = Vec::new();
    let mut entries = Vec::new();
    let mut visited = 0;
    if let Some(roots) = value.get("roots").and_then(Value::as_object) {
        for (name, root) in roots {
            if name == "sync_transaction_version" {
                continue;
            }
            walk(root, None, 0, &mut visited, &mut folders, &mut entries)?;
        }
    } else if value.get("children").is_some() {
        walk(&value, None, 0, &mut visited, &mut folders, &mut entries)?;
    } else {
        return Err("Choose a Chromium bookmark file or Firefox JSON bookmark backup".into());
    }
    if folders.is_empty() && entries.is_empty() {
        return Err("No supported bookmarks found".into());
    }
    Ok((folders, entries))
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn chromium_keeps_folders_and_skips_bookmarklets() {
        let (folders, entries) = parse(serde_json::json!({"roots":{"bookmark_bar":{"name":"Bar","children":[{"name":"Page","url":"https://example.org/"},{"name":"Script","url":"javascript:alert(1)"}]}}})).unwrap();
        assert_eq!(folders.len(), 1);
        assert_eq!(entries.len(), 1);
        assert_eq!(entries[0].folder, Some(folders[0].id));
    }
    #[test]
    fn firefox_keeps_nested_titles_and_ignores_separators() {
        let (folders, entries) = parse(serde_json::json!({"title":"","children":[{"title":"Work","children":[{"title":"Page","uri":"https://example.org/"},{"type":"text/x-moz-place-separator"}]}]})).unwrap();
        assert_eq!(folders[0].name, "Work");
        assert_eq!(entries[0].folder, Some(folders[0].id));
    }
}
