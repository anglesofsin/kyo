// SPDX-License-Identifier: BSD-2-Clause
use crate::{Command, Id, State};
use serde_json::{Value, json};
use std::collections::HashSet;

impl State {
    pub(crate) fn reveal_group(&mut self, mut parent: Option<Id>) {
        for _ in 0..32 {
            let Some(id) = parent else {
                break;
            };
            let Some(group) = self.folders.iter_mut().find(|group| group.id == id) else {
                break;
            };
            group.collapsed = false;
            parent = group.parent;
        }
    }

    pub(crate) fn validate_groups(&self) -> Result<(), String> {
        for group in &self.folders {
            if let Some(color) = &group.color
                && (color.len() != 7 || !color.starts_with('#') || !color[1..].bytes().all(|b| b.is_ascii_hexdigit()))
            {
                return Err("Group color must be a six-digit hex color".into());
            }
            let mut seen = HashSet::from([group.id]);
            let mut parent = group.parent;
            while let Some(id) = parent {
                if !seen.insert(id) || seen.len() > 32 {
                    return Err("Groups cannot contain cycles or exceed 32 levels".into());
                }
                let ancestor = self
                    .folders
                    .iter()
                    .find(|f| f.id == id && f.space == group.space)
                    .ok_or("Group parent must belong to the same space")?;
                parent = ancestor.parent;
            }
        }
        Ok(())
    }
    pub(crate) fn selected_tabs(&self, ids: Vec<Id>) -> Result<Vec<Id>, String> {
        if ids.len() > crate::MAX_TABS {
            return Err("Tab selection exceeds the limit".into());
        }
        let mut seen = HashSet::new();
        let mut result = Vec::new();
        for id in ids {
            self.tab_index(id)?;
            if seen.insert(id) {
                result.push(id);
            }
        }
        Ok(result)
    }
    pub(crate) fn apply_tab_batch(
        &mut self,
        command: Command,
        now: u64,
        effects: &mut Vec<Value>,
        suggestions: &mut Vec<Value>,
    ) -> Result<(), String> {
        match command {
            Command::CloseTabs { ids } => {
                for id in self.selected_tabs(ids)? {
                    self.apply(Command::RequestClose { id }, now, effects, suggestions)?;
                }
            }
            Command::MoveTabs { ids, space, folder } => {
                let ids = self.selected_tabs(ids)?;
                self.space_index(space)?;
                if folder.is_some_and(|id| !self.folders.iter().any(|f| f.id == id && f.space == space)) {
                    return Err("Folder does not belong to destination space".into());
                }
                for id in ids {
                    self.apply(Command::MoveTab { id, space, folder }, now, effects, suggestions)?;
                }
            }
            Command::SleepTabs { ids } => {
                for id in self.selected_tabs(ids)? {
                    let tab = &self.tabs[self.tab_index(id)?];
                    if id != self.active_tab
                        && !tab.pinned
                        && !tab.loading
                        && !tab.sleeping
                        && !self.split.contains(&id)
                        && !self.site_kept_awake(&tab.url)
                    {
                        effects.push(json!({"type":"request_sleep", "id":id}));
                    }
                }
            }
            _ => return Err("Unknown tab batch command".into()),
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn nested_group_cycles_roll_back_and_backups_remap_parents() {
        let mut state = State::default();
        state.dispatch(Command::NewFolder { name: "Root".into() }, 1);
        let root = state.folders[0].id;
        assert!(
            state
                .dispatch(
                    Command::NewNestedFolder {
                        name: "Child".into(),
                        parent: root
                    },
                    2
                )
                .error
                .is_none()
        );
        let child = state.folders[1].id;
        assert!(
            state
                .dispatch(
                    Command::MoveFolderParent {
                        id: root,
                        parent: Some(child)
                    },
                    3
                )
                .error
                .is_some()
        );
        assert_eq!(state.folders[0].parent, None);
        let saved = crate::backup::export(&state).unwrap();
        crate::backup::restore(&mut state, &saved).unwrap();
        assert_ne!(state.folders[0].id, root);
        assert_eq!(state.folders[1].parent, Some(state.folders[0].id));
        state.validate().unwrap();
    }
    #[test]
    fn stale_batch_rejects_every_move_and_close_waits_for_native_ack() {
        let mut state = State::default();
        state.dispatch(
            Command::Navigate {
                input: "https://one.example/".into(),
            },
            1,
        );
        let before = serde_json::to_value(&state).unwrap();
        assert!(
            state
                .dispatch(
                    Command::MoveTabs {
                        ids: vec![2, 999],
                        space: 1,
                        folder: None
                    },
                    2
                )
                .error
                .is_some()
        );
        assert_eq!(serde_json::to_value(&state).unwrap(), before);
        let response = state.dispatch(Command::CloseTabs { ids: vec![2, 2] }, 3);
        assert_eq!(response.effects.len(), 1);
        assert_eq!(state.tabs.len(), 1);
        assert_eq!(response.effects[0]["type"], "request_close");
    }
}
