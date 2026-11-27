// SPDX-License-Identifier: BSD-2-Clause
//! Local host-to-space policies; no remote rules, regular expressions or profile switching.
use crate::{Command, Id, State};
use serde::{Deserialize, Serialize};
use std::collections::HashSet;
use url::Url;

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct HostRoute {
    pub host: String,
    pub space: Id,
    pub subdomains: bool,
    pub enabled: bool,
}

pub(crate) fn host_key(input: &str) -> Result<String, String> {
    let input = input.trim().trim_end_matches('.');
    if input.is_empty() || input.len() > 253 || input.chars().any(|c| c.is_whitespace() || "/:@?#*\\".contains(c)) {
        return Err("Enter a hostname without a scheme, port, path or wildcard".into());
    }
    let url = Url::parse(&format!("https://{input}/")).map_err(|_| "Invalid hostname")?;
    let host = url.host_str().ok_or("Hostname is required")?.to_lowercase();
    if host.split('.').any(|part| {
        part.is_empty()
            || part.len() > 63
            || part.starts_with('-')
            || part.ends_with('-')
            || !part.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-')
    }) {
        return Err("Invalid hostname".into());
    }
    Ok(host)
}

impl State {
    pub(crate) fn site_kept_awake(&self, input: &str) -> bool {
        let Ok(url) = Url::parse(input) else {
            return false;
        };
        url.host_str().is_some_and(|host| {
            self.preferences
                .awake_hosts
                .iter()
                .any(|key| key == host.trim_end_matches('.'))
        })
    }
    pub(crate) fn validate_routes(&self) -> Result<(), String> {
        if self.routes.len() > 256 {
            return Err("Route limit reached".into());
        }
        let mut seen = HashSet::new();
        for route in &self.routes {
            if host_key(&route.host)? != route.host || !seen.insert(&route.host) {
                return Err("Duplicate or noncanonical route hostname".into());
            }
            self.space_index(route.space)?;
        }
        Ok(())
    }
    pub(crate) fn route_space(&self, input: &str) -> Option<Id> {
        let url = Url::parse(input).ok()?;
        if !matches!(url.scheme(), "http" | "https") {
            return None;
        }
        let host = url.host_str()?.trim_end_matches('.');
        self.routes
            .iter()
            .filter(|r| {
                r.enabled
                    && (host.eq_ignore_ascii_case(&r.host)
                        || (r.subdomains
                            && host.len() > r.host.len()
                            && host.strip_suffix(&r.host).is_some_and(|prefix| prefix.ends_with('.'))))
            })
            .max_by_key(|r| r.host.len())
            .map(|r| r.space)
    }
    pub(crate) fn apply_route(&mut self, command: Command) -> Result<(), String> {
        match command {
            Command::UpsertRoute {
                host,
                space,
                subdomains,
            } => {
                let host = host_key(&host)?;
                self.space_index(space)?;
                if let Some(route) = self.routes.iter_mut().find(|r| r.host == host) {
                    route.space = space;
                    route.subdomains = subdomains;
                    route.enabled = true;
                } else {
                    self.routes.push(HostRoute {
                        host,
                        space,
                        subdomains,
                        enabled: true,
                    });
                }
            }
            Command::RemoveRoute { host } => {
                let host = host_key(&host)?;
                self.routes.retain(|r| r.host != host);
            }
            Command::EnableRoute { host, enabled } => {
                let host = host_key(&host)?;
                self.routes
                    .iter_mut()
                    .find(|r| r.host == host)
                    .ok_or("Route no longer exists")?
                    .enabled = enabled;
            }
            _ => return Err("Unknown routing command".into()),
        }
        self.validate_routes()
    }
    pub(crate) fn route_initial_navigation(&mut self, id: Id, url: &str) {
        let Some(space) = self.route_space(url) else {
            return;
        };
        if let Some(tab) = self.tabs.iter_mut().find(|tab| tab.id == id && !tab.pinned) {
            tab.space = space;
            tab.folder = None;
            tab.opener = None;
            if self.active_tab == id {
                self.active_space = space;
                self.split.clear();
                self.split_sizes.clear();
            }
        }
        self.prune_split_layouts();
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn routing_uses_domain_boundaries_and_most_specific_rule() {
        let mut state = State::default();
        state.routes = vec![HostRoute {
            host: "example.com".into(),
            space: 1,
            subdomains: true,
            enabled: true,
        }];
        assert_eq!(state.route_space("https://docs.example.com/"), Some(1));
        assert_eq!(state.route_space("https://notexample.com/"), None);
        assert_eq!(state.route_space("https://example.com.evil.test/"), None);
        assert_eq!(state.route_space("file:///example.com"), None);
        state.routes.push(HostRoute {
            host: "docs.example.com".into(),
            space: 99,
            subdomains: false,
            enabled: true,
        });
        assert_eq!(state.route_space("https://docs.example.com/"), Some(99));
    }
    #[test]
    fn invalid_route_is_transactional_and_configuration_restore_remaps_space() {
        let mut state = State::default();
        assert!(
            state
                .dispatch(
                    Command::UpsertRoute {
                        host: "https://example.com/path".into(),
                        space: 1,
                        subdomains: true
                    },
                    0
                )
                .error
                .is_some()
        );
        assert!(state.routes.is_empty());
        assert!(
            state
                .dispatch(
                    Command::UpsertRoute {
                        host: "EXAMPLE.COM.".into(),
                        space: 1,
                        subdomains: true
                    },
                    0
                )
                .error
                .is_none()
        );
        assert_eq!(state.routes[0].host, "example.com");
        let backup = crate::backup::export(&state).unwrap();
        crate::backup::restore(&mut state, &backup).unwrap();
        assert_eq!(state.routes[0].space, state.active_space);
        state.validate().unwrap();
    }
}
