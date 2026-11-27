// SPDX-License-Identifier: BSD-2-Clause
use crate::{Id, State};
use serde::{Deserialize, Serialize};
use std::collections::HashSet;

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SplitLayout {
    pub space: Id,
    pub tabs: Vec<Id>,
    pub vertical: bool,
    #[serde(default)]
    pub sizes: Vec<u32>,
}

fn valid_sizes(ids: &[Id], sizes: &[u32]) -> bool {
    sizes.is_empty() || (sizes.len() == ids.len() && sizes.iter().all(|n| (1..=100000).contains(n)))
}

impl State {
    pub(crate) fn remember_split(&mut self) {
        for layout in &mut self.split_layouts {
            if layout.tabs == self.split {
                continue;
            }
            layout.tabs.retain(|id| !self.split.contains(id));
            if layout.sizes.len() != layout.tabs.len() {
                layout.sizes.clear();
            }
        }
        self.split_layouts
            .retain(|layout| layout.tabs.len() >= 2 && layout.tabs != self.split);
        self.split_layouts.push(SplitLayout {
            space: self.active_space,
            tabs: self.split.clone(),
            vertical: self.split_vertical,
            sizes: self.split_sizes.clone(),
        });
        if self.split_layouts.len() > 128 {
            self.split_layouts.remove(0);
        }
    }
    pub(crate) fn activate_saved_split(&mut self, id: Id) -> bool {
        if let Some(layout) = self.split_layouts.iter().find(|layout| layout.tabs.contains(&id)) {
            self.split = layout.tabs.clone();
            self.split_vertical = layout.vertical;
            self.split_sizes = layout.sizes.clone();
            true
        } else {
            false
        }
    }
    pub(crate) fn prune_split_layouts(&mut self) {
        for layout in &mut self.split_layouts {
            let tabs = &self.tabs;
            let previous = std::mem::take(&mut layout.tabs);
            let sizes = std::mem::take(&mut layout.sizes);
            let mut kept_sizes = Vec::new();
            for (index, id) in previous.into_iter().enumerate() {
                if tabs.iter().any(|tab| tab.id == id && tab.space == layout.space) {
                    layout.tabs.push(id);
                    if let Some(size) = sizes.get(index) {
                        kept_sizes.push(*size);
                    }
                }
            }
            if kept_sizes.len() == layout.tabs.len() {
                layout.sizes = kept_sizes;
            }
        }
        self.split_layouts.retain(|layout| layout.tabs.len() >= 2);
        self.split.retain(|id| {
            self.tabs
                .iter()
                .any(|tab| tab.id == *id && tab.space == self.active_space)
        });
        if self.split.len() < 2 {
            self.split.clear();
        }
        if self.split_sizes.len() != self.split.len() {
            self.split_sizes.clear();
        }
    }
    pub(crate) fn validate_splits(&self) -> Result<(), String> {
        if self.split_layouts.len() > 128 || !valid_sizes(&self.split, &self.split_sizes) {
            return Err("Invalid saved split dimensions".into());
        }
        let mut members = HashSet::new();
        for layout in &self.split_layouts {
            if !(2..=3).contains(&layout.tabs.len()) || !valid_sizes(&layout.tabs, &layout.sizes) {
                return Err("Invalid saved split layout".into());
            }
            self.space_index(layout.space)?;
            for id in &layout.tabs {
                if !members.insert(*id) || !self.tabs.iter().any(|tab| tab.id == *id && tab.space == layout.space) {
                    return Err("Saved split has duplicate, missing or cross-space panes".into());
                }
            }
        }
        Ok(())
    }
    pub(crate) fn resize_split(&mut self, ids: Vec<Id>, sizes: Vec<u32>) -> Result<(), String> {
        if ids != self.split || ids.len() < 2 {
            return Ok(());
        }
        if !valid_sizes(&ids, &sizes) || sizes.is_empty() {
            return Err("Invalid split pane sizes".into());
        }
        self.split_sizes = sizes;
        self.remember_split();
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use crate::{Command, State};
    #[test]
    fn split_proportions_restore_and_stale_resize_does_not_change_new_layout() {
        let mut state = State::default();
        state.dispatch(
            Command::Navigate {
                input: "https://first.example/".into(),
            },
            0,
        );
        state.dispatch(
            Command::NewTab {
                input: "https://two.example/".into(),
            },
            1,
        );
        let second = state.active_tab;
        state.dispatch(Command::Split { id: 2, vertical: false }, 2);
        let ids = state.split.clone();
        assert!(
            state
                .dispatch(
                    Command::SetSplitSizes {
                        ids: ids.clone(),
                        sizes: vec![300, 700]
                    },
                    3
                )
                .error
                .is_none()
        );
        state.dispatch(
            Command::NewTab {
                input: "https://third.example/".into(),
            },
            4,
        );
        assert!(state.split.is_empty());
        state.dispatch(Command::SelectTab { id: second }, 5);
        assert_eq!(state.split, ids);
        assert_eq!(state.split_sizes, vec![300, 700]);
        state.dispatch(
            Command::SetSplitSizes {
                ids: vec![999, 998],
                sizes: vec![1, 1],
            },
            6,
        );
        assert_eq!(state.split_sizes, vec![300, 700]);
        state.validate().unwrap();
    }
}
