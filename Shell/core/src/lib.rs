// SPDX-License-Identifier: BSD-2-Clause
//! Kyo's engine-independent shell state. Only the native adapter may execute effects.
//! Page scripts never have access to this command channel.
#![forbid(unsafe_code)]

use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use url::Url;

pub mod backup;
mod bookmark_import;
mod calculator;
mod collections;
mod command_search;
pub use collections::{BookmarkFolder, BookmarkRemoval};
mod groups;
mod splits;
pub use splits::SplitLayout;
mod routing;
pub use routing::HostRoute;
pub mod presentation;
pub mod shortcuts;
pub type Id = u64;
const NEW_TAB: &str = "about:newtab";
const MAX_TABS: usize = 4096;

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(default)]
pub struct Look {
    pub mode: String,
    pub material: String,
    pub colors: Vec<String>,
    pub horizontal_gradient: bool,
    pub opacity: u8,
    pub blur: u8,
    pub grain: u8,
    pub sidebar_width: u16,
    pub density: String,
    pub radius: u8,
    pub reduced_motion: bool,
    pub reduced_transparency: bool,
    pub toolbar_in_sidebar: bool,
}
impl Default for Look {
    fn default() -> Self {
        Self {
            mode: "light".into(),
            material: "frosted".into(),
            colors: vec!["#e9d6dc".into(), "#e9dde0".into(), "#eee5e7".into()],
            horizontal_gradient: false,
            opacity: 78,
            blur: 28,
            grain: 3,
            sidebar_width: 190,
            density: "default".into(),
            radius: 10,
            reduced_motion: false,
            reduced_transparency: false,
            toolbar_in_sidebar: false,
        }
    }
}
impl Look {
    pub fn validate(&self) -> Result<(), String> {
        if !["light", "dark", "system"].contains(&self.mode.as_str())
            || !["solid", "frosted", "glass", "liquid"].contains(&self.material.as_str())
            || !["compact", "default", "comfortable"].contains(&self.density.as_str())
        {
            return Err("Unknown appearance option".into());
        }
        if self.colors.is_empty()
            || self.colors.len() > 3
            || self
                .colors
                .iter()
                .any(|c| c.len() != 7 || !c.starts_with('#') || !c[1..].bytes().all(|b| b.is_ascii_hexdigit()))
        {
            return Err("Choose one to three hex colors".into());
        }
        if !(35..=100).contains(&self.opacity)
            || self.blur > 64
            || self.grain > 20
            || !(160..=400).contains(&self.sidebar_width)
            || self.radius > 24
        {
            return Err("Appearance value outside its supported range".into());
        }
        Ok(())
    }
}
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Space {
    pub id: Id,
    pub name: String,
    pub symbol: String,
    pub look: Look,
}
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Folder {
    #[serde(default)]
    pub parent: Option<Id>,
    #[serde(default)]
    pub color: Option<String>,
    pub id: Id,
    pub space: Id,
    pub name: String,
    pub collapsed: bool,
}
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Tab {
    pub id: Id,
    #[serde(default)]
    pub session_history: Option<String>,
    #[serde(default)]
    pub opener: Option<Id>,
    pub space: Id,
    pub folder: Option<Id>,
    pub title: String,
    pub url: String,
    pub pinned: bool,
    #[serde(default)]
    pub pinned_url: Option<String>,
    pub muted: bool,
    pub loading: bool,
    pub sleeping: bool,
    pub last_used: u64,
}
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Bookmark {
    #[serde(default)]
    pub folder: Option<Id>,
    pub id: Id,
    pub title: String,
    pub url: String,
}
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Visit {
    pub title: String,
    pub url: String,
    pub at: u64,
}
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SearchEngine {
    pub name: String,
    pub keyword: String,
    pub url: String,
}
#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(default)]
pub struct Preferences {
    pub ui_language: String,
    pub preferred_languages: Vec<String>,
    pub ui_scale: u16,
    pub high_contrast: bool,
    pub site_shortcut_priority: std::collections::BTreeMap<String, String>,
    pub shortcut_priority: std::collections::BTreeMap<String, String>,
    pub custom_bindings: std::collections::BTreeMap<String, Vec<String>>,
    pub search: String,
    pub custom_search_engines: Vec<SearchEngine>,
    pub restore_session: bool,
    pub sleep_minutes: u32,
    pub energy_saver: String,
    pub awake_hosts: Vec<String>,
    pub clean_copied_links: bool,
    pub sidebar_visible: bool,
    pub sidebar_side: String,
    pub sidebar_text_size: String,
    pub sidebar_text_contrast: String,
    pub selected_tab_glow: String,
    pub fade_unloaded_tabs: bool,
    pub strike_sleeping_tabs: bool,
    pub new_tab_button_position: String,
    pub show_tab_menu_button: bool,
    pub tab_layout: String,
    pub new_tab_position: String,
    pub after_closing_tab: String,
    pub pinned_reopen_at_home: bool,
    pub show_full_url: bool,
    pub address_buttons_always: bool,
    pub history_suggestions: bool,
    pub new_tab_opens: String,
    pub new_tab_url: String,
    pub command_bar_placement: String,
    pub tab_switcher_order: String,
    pub bookmarks_bar: String,
    pub reader_font: String,
    pub reader_size: u8,
}
impl Preferences {
    fn validate_sleep_policy(&self) -> Result<(), String> {
        if self.sleep_minutes > 1440
            || self.awake_hosts.len() > 128
            || !["off", "always", "battery"].contains(&self.energy_saver.as_str())
        {
            return Err("Invalid sleep policy dimensions".into());
        }
        let mut seen = std::collections::HashSet::new();
        for host in &self.awake_hosts {
            if routing::host_key(host)? != *host || !seen.insert(host) {
                return Err("Invalid or duplicate keep-awake hostname".into());
            }
        }
        Ok(())
    }

    fn validate_start_page(&self) -> Result<(), String> {
        if self.new_tab_url.is_empty() {
            return Ok(());
        }
        if self.new_tab_url.len() > 16384 || self.new_tab_url.chars().any(char::is_control) {
            return Err("Invalid new-tab URL".into());
        }
        let url = Url::parse(&self.new_tab_url).map_err(|_| "Enter a complete web address for new tabs")?;
        if !["http", "https"].contains(&url.scheme())
            || url.host_str().is_none()
            || !url.username().is_empty()
            || url.password().is_some()
        {
            return Err("New tabs require a web URL without embedded credentials".into());
        }
        Ok(())
    }

    pub fn validate_accessibility(&self) -> Result<(), String> {
        if self.site_shortcut_priority.len() > 2048 {
            return Err("Too many shortcut site rules".into());
        }
        for (key, policy) in &self.site_shortcut_priority {
            let (origin, action) = key.rsplit_once('|').ok_or("Invalid shortcut site rule")?;
            let url = Url::parse(origin).map_err(|_| "Invalid shortcut site origin")?;
            if !["http", "https"].contains(&url.scheme())
                || url.host_str().is_none()
                || !shortcuts::DEFAULTS.iter().any(|x| x.0 == action)
                || !["browser", "site"].contains(&policy.as_str())
            {
                return Err("Invalid shortcut site rule".into());
            }
        }
        for (action, policy) in &self.shortcut_priority {
            if !shortcuts::DEFAULTS.iter().any(|x| x.0 == action)
                || !["browser", "site", "ask"].contains(&policy.as_str())
                || (["new_tab", "close_tab", "private_window", "new_window", "settings"].contains(&action.as_str())
                    && policy != "browser")
            {
                return Err("Invalid shortcut priority".into());
            }
        }

        if !["system", "pt-BR", "en"].contains(&self.ui_language.as_str())
            || !(75..=200).contains(&self.ui_scale)
            || self.preferred_languages.is_empty()
            || self.preferred_languages.len() > 16
            || self
                .preferred_languages
                .iter()
                .any(|s| s.is_empty() || s.len() > 35 || !s.chars().all(|c| c.is_ascii_alphanumeric() || c == '-'))
        {
            return Err("Invalid language or accessibility preference".into());
        }
        Ok(())
    }
}
impl Default for Preferences {
    fn default() -> Self {
        Self {
            ui_language: "system".into(),
            preferred_languages: vec!["en-US".into(), "en".into()],
            ui_scale: 100,
            high_contrast: false,
            site_shortcut_priority: Default::default(),
            shortcut_priority: Default::default(),
            custom_bindings: Default::default(),
            search: "duckduckgo".into(),
            custom_search_engines: vec![],
            restore_session: true,
            sleep_minutes: 30,
            energy_saver: "off".into(),
            awake_hosts: vec![],
            clean_copied_links: true,
            sidebar_visible: true,
            sidebar_side: "left".into(),
            sidebar_text_size: "default".into(),
            sidebar_text_contrast: "auto".into(),
            selected_tab_glow: "full".into(),
            fade_unloaded_tabs: true,
            strike_sleeping_tabs: false,
            show_tab_menu_button: true,
            new_tab_button_position: "top".into(),
            tab_layout: "vertical".into(),
            new_tab_position: "bottom".into(),
            after_closing_tab: "recent".into(),
            pinned_reopen_at_home: true,
            show_full_url: false,
            address_buttons_always: false,
            history_suggestions: true,
            new_tab_opens: "page".into(),
            new_tab_url: String::new(),
            command_bar_placement: "center".into(),
            tab_switcher_order: "recent".into(),
            bookmarks_bar: "never".into(),
            reader_font: "serif".into(),
            reader_size: 18,
        }
    }
}
impl Preferences {
    fn validate_search(&self) -> Result<(), String> {
        if self.custom_search_engines.len() > 32 {
            return Err("Choose at most 32 search engines".into());
        }
        let mut keywords = std::collections::HashSet::new();
        for engine in &self.custom_search_engines {
            label(&engine.name)?;
            if engine.keyword.is_empty()
                || engine.keyword.len() > 32
                || !engine
                    .keyword
                    .bytes()
                    .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
                || !keywords.insert(engine.keyword.clone())
            {
                return Err("Search keywords must be unique letters, numbers, dashes or underscores".into());
            }
            if engine.url.len() > 4096
                || engine.url.matches("{query}").count() != 1
                || engine.url.chars().any(char::is_control)
            {
                return Err("Search URLs need exactly one {query} placeholder".into());
            }
            let sample = engine.url.replace("{query}", "kyo");
            let parsed = Url::parse(&sample).map_err(|_| "Invalid search URL")?;
            if !["http", "https"].contains(&parsed.scheme())
                || parsed.host_str().is_none()
                || !parsed.username().is_empty()
                || parsed.password().is_some()
                || engine
                    .url
                    .split("://")
                    .nth(1)
                    .unwrap_or("")
                    .split('/')
                    .next()
                    .unwrap_or("")
                    .contains("{query}")
            {
                return Err("Use a web search URL without credentials or a variable host".into());
            }
        }
        if !["duckduckgo", "google", "brave"].contains(&self.search.as_str())
            && !valid_search_template(&self.search)
            && !self
                .search
                .strip_prefix("custom:")
                .is_some_and(|keyword| keywords.contains(keyword))
        {
            return Err("Choose an available search engine".into());
        }
        Ok(())
    }
    fn resolve(&self, input: &str) -> Result<String, String> {
        let input = input.trim();
        if let Some((keyword, query)) = input.strip_prefix('@').and_then(|s| s.split_once(' '))
            && let Some(engine) = self.custom_search_engines.iter().find(|e| e.keyword == keyword)
        {
            return resolve_with_template(query, &self.search, Some(&engine.url));
        }
        let template = self
            .search
            .strip_prefix("custom:")
            .and_then(|keyword| self.custom_search_engines.iter().find(|e| e.keyword == keyword))
            .map(|e| e.url.as_str());
        resolve_with_template(input, &self.search, template)
    }
}
#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(default)]
pub struct State {
    pub version: u32,
    pub next_id: Id,
    pub spaces: Vec<Space>,
    pub active_space: Id,
    pub tabs: Vec<Tab>,
    pub active_tab: Id,
    pub folders: Vec<Folder>,
    pub routes: Vec<HostRoute>,
    pub closed: Vec<Tab>,
    pub bookmarks: Vec<Bookmark>,
    pub bookmark_folders: Vec<BookmarkFolder>,
    #[serde(skip)]
    pub deleted_bookmarks: Vec<Vec<BookmarkRemoval>>,
    pub history: Vec<Visit>,
    pub preferences: Preferences,
    pub split: Vec<Id>,
    pub split_sizes: Vec<u32>,
    pub split_layouts: Vec<SplitLayout>,
    pub split_vertical: bool,
    #[serde(skip)]
    pub private: bool,
}
impl Default for State {
    fn default() -> Self {
        Self {
            version: 1,
            next_id: 3,
            spaces: vec![Space {
                id: 1,
                name: "Personal".into(),
                symbol: "home".into(),
                look: Look::default(),
            }],
            active_space: 1,
            tabs: vec![Tab {
                id: 2,
                session_history: None,
                opener: None,
                space: 1,
                folder: None,
                title: "New Tab".into(),
                url: NEW_TAB.into(),
                pinned: false,
                pinned_url: None,
                muted: false,
                loading: false,
                sleeping: false,
                last_used: 0,
            }],
            active_tab: 2,
            folders: vec![],
            routes: vec![],
            closed: vec![],
            bookmarks: vec![],
            bookmark_folders: vec![],
            deleted_bookmarks: vec![],
            history: vec![],
            preferences: Preferences::default(),
            split: vec![],
            split_sizes: vec![],
            split_layouts: vec![],
            split_vertical: false,
            private: false,
        }
    }
}
#[derive(Clone, Debug, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum Command {
    NewTab {
        #[serde(default)]
        input: String,
    },
    AdoptNativeTab {
        input: String,
        background: bool,
        token: String,
    },
    Navigate {
        input: String,
    },
    OpenBackground {
        input: String,
    },
    SelectTab {
        id: Id,
    },
    RequestClose {
        id: Id,
    },
    RequestSleep {
        id: Id,
    },
    EnginePresence {
        id: Id,
        sleeping: bool,
    },
    CloseTab {
        id: Id,
    },
    Reopen,
    ReopenTab {
        id: Id,
    },
    ClearRecentlyClosed,
    Pin {
        id: Id,
    },
    ResetPinned {
        id: Id,
    },
    UpdatePinnedHome {
        id: Id,
    },
    UpsertRoute {
        host: String,
        space: Id,
        subdomains: bool,
    },
    RemoveRoute {
        host: String,
    },
    EnableRoute {
        host: String,
        enabled: bool,
    },
    CloseTabs {
        ids: Vec<Id>,
    },
    MoveTabs {
        ids: Vec<Id>,
        space: Id,
        #[serde(default)]
        folder: Option<Id>,
    },
    SleepTabs {
        ids: Vec<Id>,
    },
    NewNestedFolder {
        name: String,
        parent: Id,
    },
    MoveFolderParent {
        id: Id,
        #[serde(default)]
        parent: Option<Id>,
    },
    FolderColor {
        id: Id,
        #[serde(default)]
        color: Option<String>,
    },
    SetSplitSizes {
        ids: Vec<Id>,
        sizes: Vec<u32>,
    },
    ForgetTab {
        id: Id,
    },
    DetachTab {
        id: Id,
    },
    EngineFlags {
        id: Id,
        pinned: bool,
        muted: bool,
        #[serde(default)]
        pinned_url: Option<String>,
    },
    EngineSession {
        id: Id,
        history: String,
    },
    Peek {
        input: String,
    },
    KeepSiteAwake {
        enabled: bool,
    },
    RemoveAwakeHost {
        host: String,
    },
    ImportBrowserBookmarks {
        json: String,
    },
    ClearSpaceTabs,
    CloseOthers {
        id: Id,
        #[serde(default)]
        right_only: bool,
    },
    Mute {
        id: Id,
    },
    Duplicate {
        id: Id,
    },
    MoveTab {
        id: Id,
        space: Id,
        #[serde(default)]
        folder: Option<Id>,
    },
    Reorder {
        id: Id,
        before: Id,
    },
    OpenProfile {
        name: String,
    },
    NewSpace {
        name: String,
    },
    SelectSpace {
        id: Id,
    },
    RenameSpace {
        id: Id,
        name: String,
    },
    SpaceSymbol {
        id: Id,
        symbol: String,
    },
    DeleteSpace {
        id: Id,
    },
    NewFolder {
        name: String,
    },
    RenameFolder {
        id: Id,
        name: String,
    },
    ToggleFolder {
        id: Id,
    },
    DeleteFolder {
        id: Id,
    },
    Appearance {
        look: Look,
    },
    ResetAppearance,
    Preferences {
        preferences: Preferences,
    },
    Bookmark,
    BookmarkAllTabs,
    RestoreBookmark,
    BookmarkToFolder {
        #[serde(default)]
        folder: Option<Id>,
    },
    OpenBookmarkFolder {
        #[serde(default)]
        folder: Option<Id>,
    },
    ReorderBookmark {
        id: Id,
        before: Id,
    },
    NewBookmarkFolder {
        name: String,
        #[serde(default)]
        parent: Option<Id>,
    },
    RenameBookmarkFolder {
        id: Id,
        name: String,
    },
    MoveBookmarkFolder {
        id: Id,
        #[serde(default)]
        parent: Option<Id>,
    },
    DeleteBookmarkFolder {
        id: Id,
    },
    MoveBookmark {
        id: Id,
        #[serde(default)]
        folder: Option<Id>,
    },
    MoveBookmarks {
        ids: Vec<Id>,
        #[serde(default)]
        folder: Option<Id>,
    },
    RemoveBookmarks {
        ids: Vec<Id>,
    },
    ImportBookmarkTree {
        folders: Vec<BookmarkFolder>,
        entries: Vec<Bookmark>,
    },
    CopyLinks {
        urls: Vec<String>,
        #[serde(default)]
        markdown: bool,
    },
    CopyLink {
        url: String,
    },
    ClearHistorySince {
        since: u64,
    },
    ImportBookmarkHtml {
        html: String,
    },
    ImportBookmarks {
        entries: Vec<Bookmark>,
    },
    RemoveBookmark {
        id: Id,
    },
    UpdateBookmark {
        id: Id,
        title: String,
        url: String,
    },
    RemoveHistory {
        url: String,
    },
    RemoveHistoryMany {
        urls: Vec<String>,
    },
    OpenHistoryMany {
        urls: Vec<String>,
    },
    ClearHistory,
    Split {
        id: Id,
        #[serde(default)]
        vertical: bool,
    },
    Unsplit,
    CleanTabs {
        before: u64,
    },
    EngineUpdate {
        id: Id,
        url: String,
        title: String,
        loading: bool,
    },
    Query {
        text: String,
    },
    Native {
        action: String,
    },
    ActivateShortcut {
        action: String,
    },
    ShortcutCatalog,
    SetShortcut {
        action: String,
        bindings: Vec<String>,
        #[serde(default)]
        replace: bool,
    },
    ResetShortcut {
        action: String,
    },
    ResetShortcuts,
    ExportBackup,
    ImportBackup {
        json: String,
    },
    ToggleSidebar,
    CopyValue {
        text: String,
    },
}
#[derive(Debug, Serialize)]
pub struct Response {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub rejected_native_tab: Option<String>,
    pub state: State,
    pub shortcut_catalog: Vec<Value>,
    pub can_undo_bookmark: bool,
    pub effects: Vec<Value>,
    pub suggestions: Vec<Value>,
    pub query: bool,
    pub error: Option<String>,
}

fn label(value: &str) -> Result<String, String> {
    let result = value.trim();
    if result.is_empty() || result.chars().count() > 80 || result.chars().any(char::is_control) {
        return Err("Use a name between 1 and 80 characters".into());
    }
    Ok(result.into())
}
/// Resolve user input locally. Search text is never transmitted until navigation.
pub fn resolve(input: &str, search: &str) -> Result<String, String> {
    resolve_with_template(input, search, None)
}
fn resolve_with_template(input: &str, search: &str, template: Option<&str>) -> Result<String, String> {
    let input = input.trim();
    if input.len() > 16384 || input.chars().any(char::is_control) {
        return Err("Invalid address".into());
    }
    if input.is_empty() {
        return Ok(NEW_TAB.into());
    }
    if input.starts_with("about:") {
        return if [
            "about:newtab",
            "about:blank",
            "about:settings",
            "about:history",
            "about:downloads",
            "about:bookmarks",
            "about:version",
            "about:welcome",
        ]
        .contains(&input.split('#').next().unwrap_or(input))
        {
            Ok(input.into())
        } else {
            Err("Unknown browser page".into())
        };
    }
    let first = input.split('/').next().unwrap_or(input);
    let has_scheme = input.contains("://")
        || input.starts_with("javascript:")
        || input.starts_with("data:")
        || input.starts_with("file:")
        || input.starts_with("vbscript:");
    let looks_like_host = !input.contains(char::is_whitespace)
        && (first.contains('.') || first == "localhost" || first.starts_with("localhost:") || first.starts_with('['));
    if has_scheme || looks_like_host {
        let candidate = if has_scheme {
            input.to_string()
        } else if first.starts_with("localhost") || first.starts_with("127.") || first.starts_with("[::1]") {
            format!("http://{input}")
        } else {
            format!("https://{input}")
        };
        let url = Url::parse(&candidate).map_err(|_| "Invalid address")?;
        if !["http", "https"].contains(&url.scheme())
            || url.host_str().is_none()
            || !url.username().is_empty()
            || url.password().is_some()
        {
            return Err("This address cannot be opened from the command bar".into());
        }
        return Ok(url.into());
    }
    // A colon-prefixed scheme is never silently treated as a search.
    if input.split_whitespace().count() == 1 && input.contains(':') {
        return Err("Unsupported address scheme".into());
    }
    if let Some(template) = template {
        let encoded: String = url::form_urlencoded::byte_serialize(input.as_bytes()).collect();
        return Ok(template.replace("{query}", &encoded));
    }
    if valid_search_template(search) {
        let encoded: String = url::form_urlencoded::byte_serialize(input.as_bytes()).collect();
        return Ok(search.replace("{}", &encoded));
    }
    let mut url = Url::parse(match search {
        "google" => "https://www.google.com/search",
        "brave" => "https://search.brave.com/search",
        _ => "https://duckduckgo.com/",
    })
    .map_err(|e| e.to_string())?;
    url.query_pairs_mut().append_pair("q", input);
    Ok(url.into())
}
pub fn valid_search_template(template: &str) -> bool {
    if template.len() > 4096 || !template.contains("{}") {
        return false;
    }
    Url::parse(template).is_ok_and(|u| {
        ["http", "https"].contains(&u.scheme())
            && u.host_str().is_some()
            && u.username().is_empty()
            && u.password().is_none()
    })
}
/// Remove known marketing parameters only when explicitly copying a link.
pub fn clean_link(input: &str) -> String {
    let Ok(mut url) = Url::parse(input) else {
        return input.into();
    };
    if !["https", "http"].contains(&url.scheme()) {
        return input.into();
    }
    let pairs: Vec<(String, String)> = url
        .query_pairs()
        .filter(|(key, _)| {
            let k = key.to_ascii_lowercase();
            !k.starts_with("utm_")
                && !["fbclid", "gclid", "dclid", "msclkid", "mc_cid", "mc_eid", "igshid"].contains(&k.as_str())
        })
        .map(|(a, b)| (a.into_owned(), b.into_owned()))
        .collect();
    if pairs.len() == url.query_pairs().count() {
        return input.into();
    }
    url.set_query(None);
    if !pairs.is_empty() {
        url.query_pairs_mut().extend_pairs(pairs);
    }
    url.into()
}
impl State {
    fn allocate(&mut self) -> Result<Id, String> {
        let id = self.next_id;
        if id >= (1u64 << 53) - 1 {
            return Err("Session identifier limit reached".into());
        }
        self.next_id += 1;
        Ok(id)
    }
    fn tab_index(&self, id: Id) -> Result<usize, String> {
        self.tabs
            .iter()
            .position(|t| t.id == id)
            .ok_or_else(|| "Tab no longer exists".into())
    }
    fn space_index(&self, id: Id) -> Result<usize, String> {
        self.spaces
            .iter()
            .position(|s| s.id == id)
            .ok_or_else(|| "Space no longer exists".into())
    }
    fn open(&mut self, url: String, now: u64, effects: &mut Vec<Value>) -> Result<(), String> {
        if url == NEW_TAB
            && let Some(tab) = self
                .tabs
                .iter()
                .find(|tab| tab.space == self.active_space && !tab.pinned && tab.url == NEW_TAB)
        {
            let id = tab.id;
            self.select(id, now, effects)?;
            if self.preferences.new_tab_opens == "command" {
                effects.push(json!({"type":"show_command"}));
            }
            return Ok(());
        }
        if self.tabs.len() >= MAX_TABS {
            return Err("Tab limit reached".into());
        }
        let space = self.route_space(&url).unwrap_or(self.active_space);
        let id = self.allocate()?;
        self.tabs.push(Tab {
            id,
            session_history: None,
            opener: None,
            space,
            folder: None,
            title: if url == NEW_TAB { "New Tab".into() } else { url.clone() },
            url: url.clone(),
            pinned: false,
            pinned_url: None,
            muted: false,
            loading: url != NEW_TAB && url != "about:blank",
            sleeping: false,
            last_used: now,
        });
        let created = self.tabs.pop().expect("newly created tab");
        let position = match self.preferences.new_tab_position.as_str() {
            "top" => self
                .tabs
                .iter()
                .position(|t| t.space == space && !t.pinned)
                .unwrap_or(self.tabs.len()),
            "next" if space == self.active_space => self
                .tabs
                .iter()
                .position(|t| t.id == self.active_tab)
                .map_or(self.tabs.len(), |i| i + 1),
            _ => self.tabs.len(),
        };
        self.tabs.insert(position, created);
        self.active_tab = id;
        self.active_space = space;
        self.split.clear();
        self.split_sizes.clear();
        effects.push(json!({"type":"open", "id":id, "url":url}));
        if url == NEW_TAB && self.preferences.new_tab_opens == "command" {
            effects.push(json!({"type":"show_command"}));
        }
        Ok(())
    }
    // Keep successive background links in opening order beside their source,
    // including descendants, without inserting a child inside an active split.
    fn background_family_end(&self, opener: Id) -> usize {
        let Some(source) = self.tabs.iter().find(|t| t.id == opener) else {
            return self.tabs.len();
        };
        if source.pinned {
            return self
                .tabs
                .iter()
                .position(|t| t.space == source.space && !t.pinned)
                .unwrap_or(self.tabs.len());
        }
        let mut end = self
            .tabs
            .iter()
            .position(|t| t.id == opener)
            .map_or(self.tabs.len(), |i| i + 1);
        let mut family = std::collections::HashSet::from([opener]);
        if self.split.contains(&opener) {
            for (index, tab) in self.tabs.iter().enumerate() {
                if self.split.contains(&tab.id) {
                    end = end.max(index + 1);
                    family.insert(tab.id);
                }
            }
        }
        for (index, tab) in self.tabs.iter().enumerate().skip(end) {
            if tab.space != source.space {
                continue;
            }
            if tab.pinned || tab.folder != source.folder || !tab.opener.is_some_and(|id| family.contains(&id)) {
                break;
            }
            family.insert(tab.id);
            end = index + 1;
        }
        end
    }
    fn select(&mut self, id: Id, now: u64, effects: &mut Vec<Value>) -> Result<(), String> {
        let i = self.tab_index(id)?;
        self.reveal_group(self.tabs[i].folder);
        self.active_tab = id;
        self.active_space = self.tabs[i].space;
        self.tabs[i].last_used = now;
        self.tabs[i].sleeping = false;
        if !self.split.contains(&id) {
            self.split.clear();
            self.split_sizes.clear();
        }
        let restore_split = self.activate_saved_split(id);
        effects.push(json!({"type":"activate", "id":id}));
        if restore_split {
            effects.push(json!({"type":"split", "ids":self.split, "vertical":self.split_vertical}));
        }
        Ok(())
    }
    fn close(&mut self, id: Id, now: u64, effects: &mut Vec<Value>) -> Result<(), String> {
        let Some(i) = self.tabs.iter().position(|tab| tab.id == id) else {
            return Ok(());
        };
        let mut tab = self.tabs.remove(i);
        for child in &mut self.tabs {
            if child.opener == Some(id) {
                child.opener = None;
            }
        }
        tab.opener = None;
        tab.loading = false;
        if !self.private && tab.url != NEW_TAB {
            self.closed.push(tab);
            if self.closed.len() > 100 {
                self.closed.remove(0);
            }
        }
        self.split.retain(|t| *t != id);
        if self.split.len() < 2 {
            self.split.clear();
            self.split_sizes.clear();
        }
        self.prune_split_layouts();
        effects.push(json!({"type":"close", "id":id}));
        let closed_active = self.active_tab == id;
        if closed_active {
            if let Some(next) = self
                .tabs
                .iter()
                .enumerate()
                .filter(|(_, t)| t.space == self.active_space)
                // Match Ardia's preference for an awake, recently used page;
                // equal timestamps keep the nearest next/previous neighbour.
                .max_by_key(|(index, t)| {
                    (
                        self.preferences.after_closing_tab != "recent" || !t.sleeping,
                        if self.preferences.after_closing_tab == "recent" {
                            t.last_used
                        } else {
                            0
                        },
                        match self.preferences.after_closing_tab.as_str() {
                            "above" => *index < i,
                            "below" => *index >= i,
                            _ => true,
                        },
                        std::cmp::Reverse(index.abs_diff(i)),
                        *index >= i,
                    )
                })
                .map(|(_, t)| t)
            {
                self.select(next.id, now, effects)?;
            } else {
                self.open(NEW_TAB.into(), now, effects)?;
            }
        }
        if !closed_active && self.split.len() >= 2 {
            self.activate_saved_split(self.active_tab);
            effects.push(json!({"type":"split", "ids":self.split, "vertical":self.split_vertical}));
        }
        Ok(())
    }
    /// Immutable bounded local lookup; the compact worker path never clones session state.
    pub fn query(&self, text: &str) -> Vec<Value> {
        let mut suggestions = Vec::with_capacity(12);
        if text.len() > 16384 {
            return suggestions;
        }
        if let Some(commands) = command_search::query(text, &self.preferences.custom_bindings) {
            return commands;
        }
        if let Some(value) = calculator::calculate(text) {
            suggestions.push(
                json!({"kind":"calculation", "title":format!("{text} = {value}"), "url":"Copy result", "value":value}),
            );
        }
        let query = text.to_lowercase();
        for tab in &self.tabs {
            if suggestions.len() == 12 {
                return suggestions;
            }
            if tab.title.to_lowercase().contains(&query) || tab.url.to_lowercase().contains(&query) {
                suggestions.push(json!({"kind":"tab", "id":tab.id, "title":tab.title, "url":tab.url}));
            }
        }
        for bookmark in &self.bookmarks {
            if suggestions.len() == 12 {
                return suggestions;
            }
            if bookmark.title.to_lowercase().contains(&query) || bookmark.url.to_lowercase().contains(&query) {
                suggestions.push(json!({"kind":"bookmark", "title":bookmark.title, "url":bookmark.url}));
            }
        }
        if self.preferences.history_suggestions {
            for visit in &self.history {
                if suggestions.len() == 12 {
                    return suggestions;
                }
                if visit.title.to_lowercase().contains(&query) || visit.url.to_lowercase().contains(&query) {
                    suggestions.push(json!({"kind":"history", "title":visit.title, "url":visit.url}));
                }
            }
        }
        if text.trim().chars().count() >= 2 && !text.contains(['.', '/', ':']) && suggestions.len() < 12 {
            if let Some(commands) = command_search::query(&format!("> {text}"), &self.preferences.custom_bindings) {
                let remaining = 12 - suggestions.len();
                suggestions.extend(commands.into_iter().take(remaining));
            }
        }
        suggestions
    }
    /// Commands are transactional: malformed or stale actions never partially mutate state.
    pub fn dispatch(&mut self, command: Command, now: u64) -> Response {
        let native_token = match &command {
            Command::AdoptNativeTab { token, .. } => Some(token.clone()),
            _ => None,
        };
        let query = matches!(command, Command::Query { .. });
        let mut candidate = self.clone();
        let mut effects = vec![];
        let mut suggestions = vec![];
        let result = candidate.apply(command, now, &mut effects, &mut suggestions);
        if result.is_ok() {
            *self = candidate;
        }
        Response {
            rejected_native_tab: if result.is_err() { native_token } else { None },
            can_undo_bookmark: !self.deleted_bookmarks.is_empty(),
            shortcut_catalog: shortcuts::catalog(&self.preferences.custom_bindings),
            state: self.clone(),
            effects: if result.is_ok() { effects } else { vec![] },
            suggestions,
            query,
            error: result.err(),
        }
    }
    fn apply(
        &mut self,
        command: Command,
        now: u64,
        effects: &mut Vec<Value>,
        suggestions: &mut Vec<Value>,
    ) -> Result<(), String> {
        match command {
            Command::AdoptNativeTab {
                input,
                background,
                token,
            } => {
                if token.is_empty()
                    || token.len() > 64
                    || !token.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-')
                {
                    return Err("Invalid native tab adoption token".into());
                }
                let url = self.preferences.resolve(&input)?;
                // Native blank pages are distinct from the unique shell home.
                let input = if url == NEW_TAB { "about:blank".into() } else { url };
                self.apply(
                    if background {
                        Command::OpenBackground { input }
                    } else {
                        Command::NewTab { input }
                    },
                    now,
                    effects,
                    suggestions,
                )?;
                let effect = effects
                    .iter_mut()
                    .rev()
                    .find(|effect| effect["type"] == "open")
                    .ok_or("Native tab adoption did not create a tab")?;
                effect["native_token"] = json!(token);
            }
            Command::NewTab { input } => {
                let input = if input.trim().is_empty()
                    && self.preferences.new_tab_opens == "page"
                    && !self.preferences.new_tab_url.is_empty()
                {
                    &self.preferences.new_tab_url
                } else {
                    &input
                };
                let url = self.preferences.resolve(input)?;
                self.open(url, now, effects)?;
            }
            Command::OpenBackground { input } => {
                let url = self.preferences.resolve(&input)?;
                if url == NEW_TAB {
                    return Ok(());
                }
                let active = self.active_tab;
                let active_space = self.active_space;
                let split = self.split.clone();
                let split_sizes = self.split_sizes.clone();
                let family_end = self.background_family_end(active);
                let opener_folder = self.tabs[self.tab_index(active)?].folder;
                self.open(url, now, effects)?;
                let created = self.active_tab;
                let index = self.tab_index(created)?;
                self.tabs[index].opener = Some(active);
                if self.preferences.new_tab_position == "next" && self.tabs[index].space == active_space {
                    let mut tab = self.tabs.remove(index);
                    tab.folder = opener_folder;
                    self.tabs.insert(family_end.min(self.tabs.len()), tab);
                }
                self.active_tab = active;
                self.active_space = active_space;
                self.split = split;
                self.split_sizes = split_sizes;
                if let Some(effect) = effects.last_mut() {
                    effect["background"] = json!(true);
                }
                if let Some(tab) = self.tabs.iter_mut().find(|t| t.id == created) {
                    tab.last_used = 0;
                }
            }
            Command::Navigate { input } => {
                let url = self.preferences.resolve(&input)?;
                let i = self.tab_index(self.active_tab)?;
                if self.tabs[i].url == NEW_TAB || self.tabs[i].url == "about:blank" {
                    self.route_initial_navigation(self.active_tab, &url);
                }
                self.tabs[i].url = url.clone();
                self.tabs[i].title = if url == NEW_TAB { "New Tab".into() } else { url.clone() };
                self.tabs[i].loading = url != NEW_TAB;
                self.tabs[i].sleeping = false;
                effects.push(json!({"type":"navigate", "id":self.active_tab, "url":url}));
            }
            Command::SelectTab { id } => self.select(id, now, effects)?,
            Command::RequestClose { id } => {
                if let Some(tab) = self.tabs.iter().find(|tab| tab.id == id) {
                    let only_blank =
                        tab.url == NEW_TAB && self.tabs.iter().filter(|other| other.space == tab.space).count() == 1;
                    if !only_blank {
                        effects.push(json!({"type":"request_close", "id":id}));
                    }
                }
            }
            Command::RequestSleep { id } => {
                if let Some(tab) = self.tabs.iter().find(|t| t.id == id) {
                    if self.site_kept_awake(&tab.url) {
                        return Err("This site is kept awake".into());
                    }
                    if id == self.active_tab || tab.pinned || tab.loading || self.split.contains(&id) {
                        return Err("Only inactive, unpinned pages can sleep".into());
                    }
                    if !tab.sleeping {
                        effects.push(json!({"type":"request_sleep", "id":id}));
                    }
                }
            }
            Command::EnginePresence { id, sleeping } => {
                if let Some(tab) = self.tabs.iter_mut().find(|t| t.id == id) {
                    tab.sleeping = sleeping;
                    if sleeping {
                        tab.loading = false;
                    }
                }
            }
            Command::CloseTab { id } => self.close(id, now, effects)?,
            Command::KeepSiteAwake { enabled } => {
                let url =
                    Url::parse(&self.tabs[self.tab_index(self.active_tab)?].url).map_err(|_| "Choose a web page")?;
                if !matches!(url.scheme(), "http" | "https") {
                    return Err("Choose a web page".into());
                }
                let host = routing::host_key(url.host_str().ok_or("Page has no hostname")?)?;
                if enabled && !self.preferences.awake_hosts.contains(&host) {
                    if self.preferences.awake_hosts.len() >= 128 {
                        return Err("Keep-awake exception limit reached".into());
                    }
                    self.preferences.awake_hosts.push(host);
                } else if !enabled {
                    self.preferences.awake_hosts.retain(|value| value != &host);
                }
            }
            Command::RemoveAwakeHost { host } => {
                let host = routing::host_key(&host)?;
                self.preferences.awake_hosts.retain(|value| value != &host);
            }
            Command::Peek { input } => {
                let url = self.preferences.resolve(&input)?;
                if !url.starts_with("https://") && !url.starts_with("http://") {
                    return Err("Preview requires a web address".into());
                }
                effects.push(json!({"type":"peek", "url":url}));
            }
            Command::EngineSession { id, history } => {
                if self.private {
                    return Ok(());
                }
                if history.len() > 19
                    || !history.bytes().all(|b| b.is_ascii_digit())
                    || history.parse::<i64>().ok().is_none_or(|id| id <= 0)
                {
                    return Err("Invalid engine session history identifier".into());
                }
                if let Some(tab) = self.tabs.iter_mut().find(|tab| tab.id == id) {
                    tab.session_history = Some(history);
                }
            }
            Command::ForgetTab { id } => {
                self.close(id, now, effects)?;
                self.closed.retain(|tab| tab.id != id);
                effects.retain(|effect| !(effect["type"] == "close" && effect["id"] == id));
            }
            Command::DetachTab { id } => {
                self.tab_index(id)?;
                effects.push(json!({"type":"detach_tab", "id":id}));
            }
            Command::EngineFlags {
                id,
                pinned,
                muted,
                pinned_url,
            } => {
                let Some(i) = self.tabs.iter().position(|tab| tab.id == id) else {
                    return Ok(());
                };
                if let Some(url) = &pinned_url {
                    self.preferences.resolve(url)?;
                }
                self.tabs[i].pinned = pinned;
                self.tabs[i].muted = muted;
                self.tabs[i].pinned_url = if pinned {
                    pinned_url.or_else(|| Some(self.tabs[i].url.clone()))
                } else {
                    None
                };
            }
            Command::ClearRecentlyClosed => self.closed.clear(),
            Command::ReopenTab { id } => {
                if self.tabs.len() >= MAX_TABS {
                    return Err("Too many tabs".into());
                }
                let index = self
                    .closed
                    .iter()
                    .position(|tab| tab.id == id)
                    .ok_or("Closed tab no longer exists")?;
                let tab = self.closed.remove(index);
                self.closed.push(tab);
                self.apply(Command::Reopen, now, effects, suggestions)?;
            }
            Command::Reopen => {
                if self.tabs.len() >= MAX_TABS {
                    return Err("Too many tabs".into());
                }
                if let Some(mut tab) = self.closed.pop() {
                    if self.space_index(tab.space).is_err() {
                        tab.space = self.active_space;
                    }
                    if tab.folder.is_some_and(|id| !self.folders.iter().any(|f| f.id == id)) {
                        tab.folder = None;
                    }
                    self.active_space = tab.space;
                    tab.last_used = now;
                    tab.sleeping = false;
                    if tab.pinned
                        && self.preferences.pinned_reopen_at_home
                        && let Some(home) = &tab.pinned_url
                    {
                        tab.url = home.clone();
                        tab.title = home.clone();
                    }
                    self.active_tab = tab.id;
                    effects.push(json!({"type":"open", "id":tab.id, "url":tab.url}));
                    self.tabs.push(tab);
                }
            }
            Command::Pin { id } => {
                let i = self.tab_index(id)?;
                self.tabs[i].pinned = !self.tabs[i].pinned;
                self.tabs[i].pinned_url = self.tabs[i].pinned.then(|| self.tabs[i].url.clone());
                effects.push(json!({"type":"pin", "id":id, "value":self.tabs[i].pinned}));
            }
            Command::ResetPinned { id } => {
                let i = self.tab_index(id)?;
                if !self.tabs[i].pinned {
                    return Err("This tab is not pinned".into());
                }
                if let Some(home) = self.tabs[i].pinned_url.clone() {
                    self.tabs[i].url = home.clone();
                    self.tabs[i].title = home.clone();
                    self.tabs[i].loading = true;
                    effects.push(json!({"type":"navigate", "id":id, "url":home}));
                }
            }
            Command::UpdatePinnedHome { id } => {
                let i = self.tab_index(id)?;
                if !self.tabs[i].pinned {
                    return Err("This tab is not pinned".into());
                }
                self.tabs[i].pinned_url = Some(self.tabs[i].url.clone());
            }
            route @ (Command::UpsertRoute { .. } | Command::RemoveRoute { .. } | Command::EnableRoute { .. }) => {
                self.apply_route(route)?
            }
            Command::ClearSpaceTabs => {
                for tab in &self.tabs {
                    if tab.space == self.active_space && !tab.pinned && tab.url != NEW_TAB {
                        effects.push(json!({"type":"request_close", "id":tab.id}));
                    }
                }
            }
            Command::CloseOthers { id, right_only } => {
                let source = self.tab_index(id)?;
                let space = self.tabs[source].space;
                for (index, tab) in self.tabs.iter().enumerate() {
                    if tab.id != id && tab.space == space && !tab.pinned && (!right_only || index > source) {
                        effects.push(json!({"type":"request_close", "id":tab.id}));
                    }
                }
            }
            Command::Mute { id } => {
                let i = self.tab_index(id)?;
                self.tabs[i].muted = !self.tabs[i].muted;
                effects.push(json!({"type":"mute", "id":id, "value":self.tabs[i].muted}));
            }
            Command::Duplicate { id } => {
                let i = self.tab_index(id)?;
                self.open(self.tabs[i].url.clone(), now, effects)?;
            }
            Command::MoveTab { id, space, folder } => {
                self.space_index(space)?;
                if let Some(folder) = folder
                    && !self.folders.iter().any(|f| f.id == folder && f.space == space)
                {
                    return Err("Folder does not belong to this space".into());
                }
                let i = self.tab_index(id)?;
                self.tabs[i].space = space;
                self.tabs[i].folder = folder;
                self.reveal_group(folder);
                self.prune_split_layouts();
                if self.active_tab == id {
                    self.active_space = space;
                }
                self.split.clear();
                self.split_sizes.clear();
                effects.push(json!({"type":"unsplit"}));
            }
            Command::Reorder { id, before } => {
                if id == before {
                    return Ok(());
                }
                let from = self.tab_index(id)?;
                let to = self.tab_index(before)?;
                if self.tabs[from].space != self.tabs[to].space {
                    return Err("Move the tab to this space first".into());
                }
                let tab = self.tabs.remove(from);
                let to = self.tab_index(before).unwrap_or(self.tabs.len());
                self.tabs.insert(to, tab);
            }
            Command::OpenProfile { name } => {
                if name.is_empty()
                    || !name.as_bytes().first().is_some_and(u8::is_ascii_alphanumeric)
                    || name.len() > 64
                    || !name
                        .bytes()
                        .all(|c| c.is_ascii_alphanumeric() || c == b'-' || c == b'_')
                {
                    return Err("Profile names use 1–64 letters, digits, hyphens or underscores".into());
                }
                effects.push(json!({"type":"open_profile", "name":name}));
            }
            Command::NewSpace { name } => {
                if self.spaces.len() >= 32 {
                    return Err("Space limit reached".into());
                }
                let name = label(&name)?;
                let look = self.spaces[self.space_index(self.active_space)?].look.clone();
                let id = self.allocate()?;
                self.spaces.push(Space {
                    id,
                    name,
                    symbol: "circle".into(),
                    look,
                });
                self.active_space = id;
                self.split.clear();
                self.split_sizes.clear();
                self.open(NEW_TAB.into(), now, effects)?;
            }
            Command::SelectSpace { id } => {
                self.space_index(id)?;
                self.active_space = id;
                self.split.clear();
                self.split_sizes.clear();
                if let Some(tab) = self.tabs.iter().filter(|t| t.space == id).max_by_key(|t| t.last_used) {
                    self.select(tab.id, now, effects)?;
                } else {
                    self.open(NEW_TAB.into(), now, effects)?;
                }
            }
            Command::RenameSpace { id, name } => {
                let i = self.space_index(id)?;
                self.spaces[i].name = label(&name)?;
            }
            Command::SpaceSymbol { id, symbol } => {
                let i = self.space_index(id)?;
                if !["home", "briefcase", "book", "coffee", "globe", "circle"].contains(&symbol.as_str()) {
                    return Err("Choose a supported space icon".into());
                }
                self.spaces[i].symbol = symbol;
            }
            Command::DeleteSpace { id } => {
                self.space_index(id)?;
                if self.spaces.len() == 1 {
                    return Err("Keep at least one space".into());
                }
                self.spaces.retain(|s| s.id != id);
                self.routes.retain(|route| route.space != id);
                let target = self.spaces[0].id;
                for tab in &mut self.tabs {
                    if tab.space == id {
                        tab.space = target;
                        tab.folder = None;
                    }
                }
                self.folders.retain(|f| f.space != id);
                self.prune_split_layouts();
                if self.active_space == id {
                    self.active_space = target;
                }
                self.split.clear();
                self.split_sizes.clear();
            }
            Command::NewFolder { name } => {
                let name = label(&name)?;
                if self.folders.len() >= 256 {
                    return Err("Folder limit reached".into());
                }
                let id = self.allocate()?;
                self.folders.push(Folder {
                    parent: None,
                    color: None,
                    id,
                    space: self.active_space,
                    name,
                    collapsed: false,
                });
            }
            Command::NewNestedFolder { name, parent } => {
                let space = self
                    .folders
                    .iter()
                    .find(|f| f.id == parent)
                    .ok_or("Parent group no longer exists")?
                    .space;
                if space != self.active_space {
                    return Err("Choose a parent in the current space".into());
                }
                self.apply(Command::NewFolder { name }, now, effects, suggestions)?;
                self.folders.last_mut().ok_or("Group creation failed")?.parent = Some(parent);
                self.reveal_group(Some(parent));
                self.validate_groups()?;
            }
            Command::MoveFolderParent { id, parent } => {
                self.folders
                    .iter_mut()
                    .find(|f| f.id == id)
                    .ok_or("Group no longer exists")?
                    .parent = parent;
                self.validate_groups()?;
            }
            Command::FolderColor { id, color } => {
                self.folders
                    .iter_mut()
                    .find(|f| f.id == id)
                    .ok_or("Group no longer exists")?
                    .color = color;
                self.validate_groups()?;
            }
            batch @ (Command::CloseTabs { .. } | Command::MoveTabs { .. } | Command::SleepTabs { .. }) => {
                self.apply_tab_batch(batch, now, effects, suggestions)?
            }
            Command::RenameFolder { id, name } => {
                let name = label(&name)?;
                let folder = self
                    .folders
                    .iter_mut()
                    .find(|f| f.id == id)
                    .ok_or("Folder no longer exists")?;
                folder.name = name;
            }
            Command::ToggleFolder { id } => {
                let folder = self
                    .folders
                    .iter_mut()
                    .find(|f| f.id == id)
                    .ok_or("Folder no longer exists")?;
                folder.collapsed = !folder.collapsed;
            }
            Command::DeleteFolder { id } => {
                if !self.folders.iter().any(|f| f.id == id) {
                    return Err("Folder no longer exists".into());
                }
                let parent = self.folders.iter().find(|f| f.id == id).and_then(|f| f.parent);
                self.folders.retain(|f| f.id != id);
                for child in &mut self.folders {
                    if child.parent == Some(id) {
                        child.parent = parent;
                    }
                }
                for tab in &mut self.tabs {
                    if tab.folder == Some(id) {
                        tab.folder = parent;
                    }
                }
            }
            Command::Appearance { look } => {
                look.validate()?;
                let i = self.space_index(self.active_space)?;
                self.spaces[i].look = look;
            }
            Command::ResetAppearance => {
                let i = self.space_index(self.active_space)?;
                self.spaces[i].look = Look::default();
            }
            Command::Preferences { preferences } => {
                if !["vertical", "horizontal"].contains(&preferences.tab_layout.as_str())
                    || preferences.validate_search().is_err()
                    || !["top", "bottom", "next"].contains(&preferences.new_tab_position.as_str())
                    || !["recent", "above", "below"].contains(&preferences.after_closing_tab.as_str())
                    || !["page", "command"].contains(&preferences.new_tab_opens.as_str())
                    || !["recent", "inOrder"].contains(&preferences.tab_switcher_order.as_str())
                    || !["never", "newTab", "always"].contains(&preferences.bookmarks_bar.as_str())
                    || !["serif", "sans"].contains(&preferences.reader_font.as_str())
                    || ![16, 18, 20, 23, 26].contains(&preferences.reader_size)
                    || !["left", "right"].contains(&preferences.sidebar_side.as_str())
                    || !["top", "bottom"].contains(&preferences.new_tab_button_position.as_str())
                    || preferences.validate_start_page().is_err()
                    || !["center", "field"].contains(&preferences.command_bar_placement.as_str())
                    || !["default", "large", "larger"].contains(&preferences.sidebar_text_size.as_str())
                    || !["auto", "standard", "high"].contains(&preferences.sidebar_text_contrast.as_str())
                    || !["full", "soft", "off"].contains(&preferences.selected_tab_glow.as_str())
                    || preferences.validate_sleep_policy().is_err()
                {
                    return Err("Invalid preference".into());
                }
                preferences.validate_accessibility()?;
                shortcuts::validate_all(&preferences.custom_bindings)?;
                self.preferences = preferences;
                effects.push(json!({"type":"preferences", "sleep_minutes":self.preferences.sleep_minutes}));
            }
            Command::OpenBookmarkFolder { folder } => {
                let urls = self.bookmark_urls(folder)?;
                if urls.len() > MAX_TABS.saturating_sub(self.tabs.len()) {
                    return Err("Tab limit reached".into());
                }
                for (index, input) in urls.into_iter().enumerate() {
                    let command = if index == 0 {
                        Command::NewTab { input }
                    } else {
                        Command::OpenBackground { input }
                    };
                    self.apply(command, now, effects, suggestions)?;
                }
            }
            collection @ (Command::BookmarkToFolder { .. }
            | Command::ReorderBookmark { .. }
            | Command::NewBookmarkFolder { .. }
            | Command::RenameBookmarkFolder { .. }
            | Command::MoveBookmarkFolder { .. }
            | Command::DeleteBookmarkFolder { .. }
            | Command::MoveBookmark { .. }
            | Command::MoveBookmarks { .. }
            | Command::RemoveBookmarks { .. }
            | Command::ImportBookmarkTree { .. }) => self.apply_collection(collection)?,
            Command::BookmarkAllTabs => {
                let pages: Vec<_> = self
                    .tabs
                    .iter()
                    .filter(|t| {
                        t.space == self.active_space && (t.url.starts_with("https://") || t.url.starts_with("http://"))
                    })
                    .map(|t| (t.title.clone(), t.url.clone()))
                    .collect();
                for (title, url) in pages {
                    if !self.bookmarks.iter().any(|b| b.url == url) {
                        if self.bookmarks.len() >= 10000 {
                            return Err("Bookmark limit reached".into());
                        }
                        let id = self.allocate()?;
                        self.bookmarks.push(Bookmark {
                            id,
                            title,
                            url,
                            folder: None,
                        });
                    }
                }
            }
            Command::CopyLinks { urls, markdown } => {
                if urls.len() > 10000 {
                    return Err("Too many links to copy".into());
                }
                let mut pieces = Vec::with_capacity(urls.len());
                let mut size = 0usize;
                for original in urls {
                    if original.len() > 16384 || original.chars().any(char::is_control) {
                        return Err("Invalid link".into());
                    }
                    let parsed = Url::parse(&original).map_err(|_| "Choose complete web links")?;
                    if !matches!(parsed.scheme(), "http" | "https") {
                        return Err("Choose web links".into());
                    }
                    let url = if self.preferences.clean_copied_links {
                        clean_link(parsed.as_str())
                    } else {
                        parsed.to_string()
                    };
                    let piece = if markdown {
                        let title = self
                            .bookmarks
                            .iter()
                            .map(|entry| (&entry.url, &entry.title))
                            .chain(self.history.iter().map(|entry| (&entry.url, &entry.title)))
                            .find(|(address, _)| **address == original || address.as_str() == parsed.as_str())
                            .map(|(_, title)| title.as_str())
                            .unwrap_or(&original);
                        let title: String = title.chars().map(|c| if c.is_control() { ' ' } else { c }).collect();
                        let title = title.replace('\\', "\\\\").replace('[', "\\[").replace(']', "\\]");
                        format!(
                            "[{title}]({})",
                            url.replace('(', "%28").replace(')', "%29").replace(' ', "%20")
                        )
                    } else {
                        url
                    };
                    size += piece.len() + 1;
                    if size > 512 * 1024 {
                        return Err("Copy fewer links at a time".into());
                    }
                    pieces.push(piece);
                }
                if !pieces.is_empty() {
                    effects.push(json!({"type":"copy_text", "value":pieces.join("\n")}));
                }
            }
            Command::CopyLink { url } => {
                if url.len() > 16384 || url.chars().any(char::is_control) {
                    return Err("Invalid link".into());
                }
                let url = self.preferences.resolve(&url)?;
                if !url.starts_with("https://") && !url.starts_with("http://") {
                    return Err("Choose a web link".into());
                }
                let value = if self.preferences.clean_copied_links {
                    clean_link(&url)
                } else {
                    url
                };
                effects.push(json!({"type":"copy_text", "value":value}));
            }
            Command::ClearHistorySince { since } => {
                if since > i64::MAX as u64 {
                    return Err("Invalid history timestamp".into());
                }
                self.history.retain(|h| h.at < since);
                if !self.private {
                    effects.push(json!({"type":"clear_history_since", "since":since}));
                }
            }
            Command::Bookmark => {
                let t = &self.tabs[self.tab_index(self.active_tab)?];
                if t.url.starts_with("about:") {
                    return Err("Browser pages cannot be bookmarked".into());
                }
                if !self.bookmarks.iter().any(|b| b.url == t.url) {
                    let url = t.url.clone();
                    let title = t.title.clone();
                    let id = self.allocate()?;
                    self.bookmarks.push(Bookmark {
                        id,
                        title,
                        url,
                        folder: None,
                    });
                }
            }
            Command::ImportBrowserBookmarks { json } => {
                if json.len() > 700 * 1024 {
                    return Err("Bookmark JSON exceeds 700 KiB".into());
                }
                let value = serde_json::from_str(&json).map_err(|_| "Invalid bookmark JSON")?;
                let (folders, entries) = bookmark_import::parse(value)?;
                self.apply_collection(Command::ImportBookmarkTree { folders, entries })?;
            }
            Command::ImportBookmarkHtml { html } => {
                if html.len() > 512 * 1024 {
                    return Err("Bookmark HTML exceeds 512 KiB".into());
                }
                let (folders, entries) = collections::parse_html(&html)?;
                self.apply(
                    Command::ImportBookmarkTree { folders, entries },
                    now,
                    effects,
                    suggestions,
                )?;
            }

            Command::ImportBookmarks { entries } => {
                if entries.len() > 10000 || entries.len() + self.bookmarks.len() > 10000 {
                    return Err("Bookmark import exceeds 10,000 entries".into());
                }
                for entry in entries {
                    let url = self.preferences.resolve(&entry.url)?;
                    if !url.starts_with("https://") && !url.starts_with("http://") {
                        return Err("Only web addresses may be imported as bookmarks".into());
                    }
                    if !self.bookmarks.iter().any(|b| b.url == url) {
                        let id = self.allocate()?;
                        let title = entry.title.chars().filter(|c| !c.is_control()).take(512).collect();
                        self.bookmarks.push(Bookmark {
                            id,
                            title,
                            url,
                            folder: None,
                        });
                    }
                }
            }
            Command::RemoveBookmark { id } => {
                if let Some(index) = self.bookmarks.iter().position(|b| b.id == id) {
                    let bookmark = self.bookmarks.remove(index);
                    self.remember_bookmark_removal(vec![BookmarkRemoval { bookmark, index }]);
                }
            }
            Command::RestoreBookmark => {
                if let Some(batch) = self.deleted_bookmarks.pop() {
                    if self.bookmarks.len() + batch.len() > 10000 {
                        return Err("Bookmark limit reached".into());
                    }
                    for removal in batch {
                        let mut bookmark = removal.bookmark;
                        if bookmark
                            .folder
                            .is_some_and(|id| !self.bookmark_folders.iter().any(|f| f.id == id))
                        {
                            bookmark.folder = None;
                        }
                        self.bookmarks.insert(removal.index.min(self.bookmarks.len()), bookmark);
                    }
                }
            }
            Command::UpdateBookmark { id, title, url } => {
                let url = self.preferences.resolve(&url)?;
                if url.starts_with("about:") {
                    return Err("Browser pages cannot be bookmarked".into());
                }
                let title: String = title.chars().filter(|c| !c.is_control()).take(512).collect();
                let bookmark = self
                    .bookmarks
                    .iter_mut()
                    .find(|b| b.id == id)
                    .ok_or("Bookmark no longer exists")?;
                bookmark.title = if title.trim().is_empty() { url.clone() } else { title };
                bookmark.url = url;
            }
            Command::RemoveHistory { url } => {
                self.history.retain(|visit| visit.url != url);
                if !self.private {
                    effects.push(json!({"type":"remove_history", "url":url}));
                }
            }
            Command::OpenHistoryMany { urls } => {
                if urls.len() > 100 || self.tabs.len() + urls.len() > MAX_TABS {
                    return Err("Open at most 100 history pages at a time, within the tab limit".into());
                }
                let mut seen = std::collections::HashSet::new();
                for url in urls {
                    if !seen.insert(url.clone()) {
                        continue;
                    }
                    if !self.history.iter().any(|visit| visit.url == url) {
                        return Err("A selected history page no longer exists".into());
                    }
                    self.apply(Command::OpenBackground { input: url }, now, effects, suggestions)?;
                }
            }
            Command::RemoveHistoryMany { urls } => {
                if urls.len() > 10000 || urls.iter().any(|url| url.len() > 16384) {
                    return Err("History selection exceeds its supported limit".into());
                }
                let selected: std::collections::HashSet<_> = urls.iter().map(String::as_str).collect();
                let removed: Vec<_> = self
                    .history
                    .iter()
                    .filter(|visit| selected.contains(visit.url.as_str()))
                    .map(|visit| visit.url.clone())
                    .collect();
                self.history.retain(|visit| !selected.contains(visit.url.as_str()));
                if !self.private && !removed.is_empty() {
                    effects.push(json!({"type":"remove_history_many", "urls":removed}));
                }
            }
            Command::ClearHistory => {
                self.history.clear();
                self.closed.clear();
                if !self.private {
                    effects.push(json!({"type":"native", "action":"clear_history"}));
                }
            }
            Command::SetSplitSizes { ids, sizes } => self.resize_split(ids, sizes)?,
            Command::Split { id, vertical } => {
                let i = self.tab_index(id)?;
                if id == self.active_tab
                    || self.tabs[i].space != self.active_space
                    || self.tabs[i].url == NEW_TAB
                    || self.tabs[self.tab_index(self.active_tab)?].url == NEW_TAB
                {
                    return Err("Choose two loaded page addresses in the same space".into());
                }
                if self.split.is_empty() {
                    self.split.push(self.active_tab);
                }
                if !self.split.contains(&id) && self.split.len() < 3 {
                    self.split.push(id);
                    self.split_sizes.clear();
                }
                self.split_vertical = vertical;
                self.remember_split();
                effects.push(json!({"type":"split", "ids":self.split, "vertical":vertical}));
            }
            Command::Unsplit => {
                self.split_layouts
                    .retain(|layout| !layout.tabs.contains(&self.active_tab));
                self.split.clear();
                self.split_sizes.clear();
                effects.push(json!({"type":"unsplit"}));
            }
            Command::CleanTabs { before } => {
                let ids: Vec<Id> = self
                    .tabs
                    .iter()
                    .filter(|t| {
                        !t.pinned
                            && !t.loading
                            && !self.split.contains(&t.id)
                            && t.id != self.active_tab
                            && t.last_used < before
                    })
                    .map(|t| t.id)
                    .collect();
                for id in ids {
                    effects.push(json!({"type":"request_close", "id":id}));
                }
            }
            Command::EngineUpdate {
                id,
                url,
                title,
                loading,
            } => {
                let Some(i) = self.tabs.iter().position(|tab| tab.id == id) else {
                    return Ok(());
                };
                if url.len() > 16384 || title.len() > 65536 {
                    return Err("Page metadata too long".into());
                }
                // Engine metadata must satisfy the same restore policy as saved tabs.
                // Otherwise a redirect could save a session that cannot be reopened.
                let url = self.preferences.resolve(&url)?;
                if self.tabs[i].url == "about:blank" || self.tabs[i].url == NEW_TAB {
                    let was_split = !self.split.is_empty();
                    self.route_initial_navigation(id, &url);
                    if was_split && self.split.is_empty() {
                        effects.push(json!({"type":"unsplit"}));
                    }
                }
                let completed_navigation = self.tabs[i].url != url || self.tabs[i].loading;
                self.tabs[i].url = url.clone();
                self.tabs[i].title = title.chars().filter(|c| !c.is_control()).take(512).collect();
                self.tabs[i].loading = loading;
                if !completed_navigation && let Some(visit) = self.history.iter_mut().find(|h| h.url == url) {
                    visit.title.clone_from(&self.tabs[i].title);
                }
                if !loading
                    && !self.private
                    && completed_navigation
                    && (url.starts_with("https://") || url.starts_with("http://"))
                {
                    self.history.retain(|h| h.url != url);
                    self.history.insert(
                        0,
                        Visit {
                            title: self.tabs[i].title.clone(),
                            url,
                            at: now,
                        },
                    );
                    self.history.truncate(10000);
                }
            }
            Command::Query { text } => *suggestions = self.query(&text),
            Command::CopyValue { text } => {
                if text.len() > 128 || text.chars().any(char::is_control) {
                    return Err("Invalid clipboard value".into());
                }
                effects.push(json!({"type":"copy_text", "value":text}));
            }
            Command::ExportBackup => effects.push(json!({"type":"backup_export", "json":crate::backup::export(self)?})),
            Command::ImportBackup { json } => {
                crate::backup::restore(self, &json)?;
                effects.push(json!({"type":"preferences", "sleep_minutes":self.preferences.sleep_minutes}));
                effects.push(json!({"type":"activate", "id":self.active_tab}));
            }
            Command::ActivateShortcut { action } => {
                let id = self.active_tab;
                let command = match action.as_str() {
                    "duplicate" => Command::Duplicate { id },
                    "pin" => Command::Pin { id },
                    "mute" => Command::Mute { id },
                    "close_others" => Command::CloseOthers { id, right_only: false },
                    "close_right" => Command::CloseOthers { id, right_only: true },
                    "unsplit" => Command::Unsplit,
                    _ if action == "next_tab" || action == "previous_tab" || action.starts_with("tab_") => {
                        let tabs: Vec<_> = self
                            .tabs
                            .iter()
                            .filter(|t| t.space == self.active_space)
                            .map(|t| t.id)
                            .collect();
                        let at = tabs.iter().position(|v| *v == id).ok_or("No active tab")?;
                        let index = if action == "next_tab" {
                            (at + 1) % tabs.len()
                        } else if action == "previous_tab" {
                            (at + tabs.len() - 1) % tabs.len()
                        } else {
                            let n: usize = action[4..].parse().map_err(|_| "Invalid tab index")?;
                            if n == 9 {
                                tabs.len() - 1
                            } else if (1..=8).contains(&n) && n <= tabs.len() {
                                n - 1
                            } else {
                                return Err("Tab does not exist".into());
                            }
                        };
                        Command::SelectTab { id: tabs[index] }
                    }
                    _ => return Err("Unknown model shortcut".into()),
                };
                self.apply(command, now, effects, suggestions)?;
            }
            Command::ShortcutCatalog => effects.push(
                json!({"type":"shortcut_catalog", "actions":shortcuts::catalog(&self.preferences.custom_bindings)}),
            ),
            Command::SetShortcut {
                action,
                bindings,
                replace,
            } => {
                if replace {
                    for (other, _, key) in shortcuts::DEFAULTS {
                        if *other == action {
                            continue;
                        }
                        let previous = self
                            .preferences
                            .custom_bindings
                            .get(*other)
                            .cloned()
                            .unwrap_or_else(|| shortcuts::defaults(other, key));
                        let filtered: Vec<_> = previous.iter().filter(|k| !bindings.contains(k)).cloned().collect();
                        if filtered != previous {
                            self.preferences.custom_bindings.insert(other.to_string(), filtered);
                        }
                    }
                }
                shortcuts::validate(&action, &bindings, &self.preferences.custom_bindings)?;
                self.preferences.custom_bindings.insert(action, bindings);
            }
            Command::ResetShortcut { action } => {
                if !shortcuts::DEFAULTS.iter().any(|v| v.0 == action) {
                    return Err("Unknown shortcut action".into());
                }
                self.preferences.custom_bindings.remove(&action);
                self.preferences.shortcut_priority.remove(&action);
                self.preferences
                    .site_shortcut_priority
                    .retain(|k, _| !k.ends_with(&format!("|{action}")));
                shortcuts::validate_all(&self.preferences.custom_bindings)?;
            }
            Command::ResetShortcuts => {
                self.preferences.custom_bindings.clear();
                self.preferences.shortcut_priority.clear();
                self.preferences.site_shortcut_priority.clear();
            }
            Command::ToggleSidebar => self.preferences.sidebar_visible = !self.preferences.sidebar_visible,
            Command::Native { action } => {
                if ![
                    "back",
                    "forward",
                    "reload",
                    "force_reload",
                    "find_next",
                    "find_previous",
                    "open_file",
                    "stop",
                    "find",
                    "downloads",
                    "history",
                    "bookmarks",
                    "engine_settings",
                    "private_window",
                    "new_window",
                    "devtools",
                    "print",
                    "zoom_in",
                    "zoom_out",
                    "zoom_reset",
                    "fullscreen",
                    "copy_url",
                    "minimize",
                    "maximize",
                    "close_window",
                    "site_settings",
                    "import_backup",
                    "export_backup",
                    "import_theme",
                    "export_theme",
                    "import_bookmarks",
                    "export_bookmarks",
                    "picture_in_picture",
                    "reader",
                    "promote_preview",
                    "screenshot",
                    "screenshot_full",
                ]
                .contains(&action.as_str())
                {
                    return Err("Unknown browser action".into());
                }
                let url = &self.tabs[self.tab_index(self.active_tab)?].url;
                effects.push(json!({"type":"native", "action":action, "url":if action == "copy_url" && self.preferences.clean_copied_links { clean_link(url) } else { url.clone() }}));
            }
        }
        Ok(())
    }
    /// Consolidate homes left by older builds while retaining every real page.
    pub fn consolidate_new_tabs(&mut self) {
        for tab in self.tabs.iter_mut().chain(self.closed.iter_mut()) {
            if tab.pinned && tab.pinned_url.is_none() {
                tab.pinned_url = Some(tab.url.clone());
            }
        }
        let mut homes = std::collections::HashMap::new();
        for tab in &self.tabs {
            if tab.url == NEW_TAB && !tab.pinned {
                if tab.id == self.active_tab {
                    homes.insert(tab.space, tab.id);
                } else {
                    homes.entry(tab.space).or_insert(tab.id);
                }
            }
        }
        self.tabs
            .retain(|tab| tab.url != NEW_TAB || tab.pinned || homes.get(&tab.space) == Some(&tab.id));
        self.closed.retain(|tab| tab.url != NEW_TAB);
        self.split.retain(|id| self.tabs.iter().any(|tab| tab.id == *id));
        if self.split.len() < 2 {
            self.split.clear();
            self.split_sizes.clear();
        }
        self.prune_split_layouts();
    }
    /// Validate persisted state before exposing it to the shell or native engine.
    pub fn validate(&self) -> Result<(), String> {
        self.validate_collections()?;
        self.validate_routes()?;
        self.validate_groups()?;
        self.validate_splits()?;
        shortcuts::validate_all(&self.preferences.custom_bindings)?;
        self.preferences.validate_accessibility()?;
        if self.next_id >= (1u64 << 53)
            || self.version != 1
            || self.spaces.is_empty()
            || self.spaces.len() > 32
            || self.tabs.is_empty()
            || self.tabs.len() > MAX_TABS
            || self.folders.len() > 256
            || self.bookmarks.len() > 10000
            || self.history.len() > 10000
            || self.closed.len() > 100
        {
            return Err("Invalid session dimensions or version".into());
        }
        if !["vertical", "horizontal"].contains(&self.preferences.tab_layout.as_str())
            || self.preferences.validate_search().is_err()
            || !["top", "bottom", "next"].contains(&self.preferences.new_tab_position.as_str())
            || !["recent", "above", "below"].contains(&self.preferences.after_closing_tab.as_str())
            || !["page", "command"].contains(&self.preferences.new_tab_opens.as_str())
            || !["recent", "inOrder"].contains(&self.preferences.tab_switcher_order.as_str())
            || !["never", "newTab", "always"].contains(&self.preferences.bookmarks_bar.as_str())
            || !["serif", "sans"].contains(&self.preferences.reader_font.as_str())
            || ![16, 18, 20, 23, 26].contains(&self.preferences.reader_size)
            || !["left", "right"].contains(&self.preferences.sidebar_side.as_str())
            || !["top", "bottom"].contains(&self.preferences.new_tab_button_position.as_str())
            || self.preferences.validate_start_page().is_err()
            || !["center", "field"].contains(&self.preferences.command_bar_placement.as_str())
            || !["default", "large", "larger"].contains(&self.preferences.sidebar_text_size.as_str())
            || !["auto", "standard", "high"].contains(&self.preferences.sidebar_text_contrast.as_str())
            || !["full", "soft", "off"].contains(&self.preferences.selected_tab_glow.as_str())
            || self.preferences.validate_sleep_policy().is_err()
        {
            return Err("Invalid persisted preferences".into());
        }
        for entry in self
            .bookmarks
            .iter()
            .map(|b| (&b.url, &b.title))
            .chain(self.history.iter().map(|h| (&h.url, &h.title)))
            .chain(self.closed.iter().map(|t| (&t.url, &t.title)))
        {
            if entry.0.len() > 16384 || entry.1.len() > 65536 {
                return Err("Persisted page metadata too long".into());
            }
            self.preferences.resolve(entry.0)?;
        }
        let mut ids = std::collections::HashSet::new();
        for id in self
            .spaces
            .iter()
            .map(|s| s.id)
            .chain(self.tabs.iter().map(|t| t.id))
            .chain(self.folders.iter().map(|f| f.id))
            .chain(self.bookmarks.iter().map(|b| b.id))
            .chain(self.bookmark_folders.iter().map(|f| f.id))
            .chain(self.closed.iter().map(|t| t.id))
        {
            if id == 0 || id >= self.next_id || !ids.insert(id) {
                return Err("Invalid session identifiers".into());
            }
        }
        self.space_index(self.active_space)?;
        let i = self.tab_index(self.active_tab)?;
        if self.tabs[i].space != self.active_space {
            return Err("Active tab belongs to a different space".into());
        }
        for s in &self.spaces {
            label(&s.name)?;
            if !["home", "briefcase", "book", "coffee", "globe", "circle"].contains(&s.symbol.as_str()) {
                return Err("Unknown space icon".into());
            }
            s.look.validate()?;
        }
        for f in &self.folders {
            self.space_index(f.space)?;
            label(&f.name)?;
        }
        for t in &self.tabs {
            if t.url.len() > 16384 || t.title.len() > 65536 {
                return Err("Persisted page metadata too long".into());
            }
            self.space_index(t.space)?;
            if t.folder
                .is_some_and(|id| !self.folders.iter().any(|f| f.id == id && f.space == t.space))
            {
                return Err("Invalid folder".into());
            }
            self.preferences.resolve(&t.url)?;
            if let Some(history) = &t.session_history
                && (history.len() > 19
                    || !history.bytes().all(|b| b.is_ascii_digit())
                    || history.parse::<i64>().ok().is_none_or(|id| id <= 0))
            {
                return Err("Invalid persisted engine history identifier".into());
            }
            if let Some(home) = &t.pinned_url {
                self.preferences.resolve(home)?;
            }
        }
        if self.split.len() > 3
            || self.split.len() == 1
            || self.split.iter().collect::<std::collections::HashSet<_>>().len() != self.split.len()
            || self
                .split
                .iter()
                .any(|id| !self.tabs.iter().any(|t| t.id == *id && t.space == self.active_space))
        {
            return Err("Invalid split".into());
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn send(s: &mut State, command: Command) -> Response {
        let r = s.dispatch(command, 100);
        assert!(r.error.is_none(), "{:?}", r.error);
        s.validate().unwrap();
        r
    }
    #[test]
    fn resolve_https_by_default() {
        assert_eq!(
            resolve("example.com/path", "duckduckgo").unwrap(),
            "https://example.com/path"
        );
    }
    #[test]
    fn shortcut_reassignment_is_transactional_and_resettable() {
        let mut state = State::default();
        let command = |replace| Command::SetShortcut {
            action: "new_tab".into(),
            bindings: vec!["Ctrl+W".into()],
            replace,
        };
        assert!(state.dispatch(command(false), 1).error.is_some());
        assert!(state.preferences.custom_bindings.is_empty());
        assert!(state.dispatch(command(true), 2).error.is_none());
        assert!(state.preferences.custom_bindings["close_tab"].is_empty());
        assert_eq!(state.preferences.custom_bindings["new_tab"], vec!["Ctrl+W"]);
        assert!(state.dispatch(Command::ResetShortcuts, 3).error.is_none());
        assert!(state.preferences.custom_bindings.is_empty());
    }
    #[test]
    fn model_shortcuts_select_the_requested_tab_and_duplicate() {
        let mut state = State::default();
        state.dispatch(
            Command::Navigate {
                input: "https://example.com".into(),
            },
            1,
        );
        state.dispatch(
            Command::ActivateShortcut {
                action: "duplicate".into(),
            },
            2,
        );
        assert_eq!(state.tabs.len(), 2);
        assert!(
            state
                .dispatch(Command::ActivateShortcut { action: "tab_1".into() }, 3)
                .error
                .is_none()
        );
        assert_eq!(state.active_tab, state.tabs[0].id);
        assert!(
            state
                .dispatch(Command::ActivateShortcut { action: "tab_8".into() }, 4)
                .error
                .is_some()
        );
    }
    #[test]
    fn reserved_shortcut_priorities_and_invalid_site_rules_are_rejected() {
        let mut state = State::default();
        let mut prefs = state.preferences.clone();
        prefs.shortcut_priority.insert("close_tab".into(), "site".into());
        assert!(
            state
                .dispatch(Command::Preferences { preferences: prefs }, 1)
                .error
                .is_some()
        );
        let mut prefs = state.preferences.clone();
        prefs
            .site_shortcut_priority
            .insert("file:///tmp|find".into(), "site".into());
        assert!(
            state
                .dispatch(Command::Preferences { preferences: prefs }, 2)
                .error
                .is_some()
        );
    }
    #[test]
    fn custom_search_templates_are_validated_and_encoded() {
        assert_eq!(
            resolve("a & b", "https://example.com/?q={}").unwrap(),
            "https://example.com/?q=a+%26+b"
        );
        assert!(!valid_search_template("javascript:{}"));
        assert!(!valid_search_template("https://user:pass@example.com/?q={}"));
        assert!(!valid_search_template("https://example.com/?q=none"));
    }
    #[test]
    fn resolve_encodes_search() {
        assert_eq!(
            resolve("a & b", "duckduckgo").unwrap(),
            "https://duckduckgo.com/?q=a+%26+b"
        );
    }
    #[test]
    fn resolve_localhost_port() {
        assert_eq!(
            resolve("localhost:8000", "duckduckgo").unwrap(),
            "http://localhost:8000/"
        );
    }
    #[test]
    fn restoring_older_duplicate_homes_keeps_active_home_and_real_pages() {
        let mut state = State::default();
        send(
            &mut state,
            Command::NewTab {
                input: "https://example.com/".into(),
            },
        );
        let mut duplicate = state.tabs[0].clone();
        duplicate.id = state.next_id;
        state.next_id += 1;
        state.active_tab = duplicate.id;
        state.tabs.push(duplicate);
        state.consolidate_new_tabs();
        assert_eq!(state.tabs.len(), 2);
        assert!(state.tabs.iter().any(|tab| tab.id == state.active_tab));
        assert!(state.tabs.iter().any(|tab| tab.url == "https://example.com/"));
        state.validate().unwrap();
    }
    #[test]
    fn repeated_new_tab_and_close_blank_keep_one_stable_home() {
        let mut state = State::default();
        for _ in 0..50 {
            send(&mut state, Command::NewTab { input: String::new() });
            let id = state.active_tab;
            let response = send(&mut state, Command::RequestClose { id });
            assert!(response.effects.is_empty());
        }
        assert_eq!(state.tabs.len(), 1);
        assert_eq!(state.active_tab, 2);
        assert_eq!(state.next_id, 3);
        assert!(state.closed.is_empty());
    }
    #[test]
    fn new_tab_reuses_home_in_its_space_without_replacing_pages() {
        let mut state = State::default();
        send(
            &mut state,
            Command::NewTab {
                input: "https://example.com/".into(),
            },
        );
        let response = send(&mut state, Command::NewTab { input: String::new() });
        assert_eq!(state.active_tab, 2);
        assert_eq!(state.tabs.len(), 2);
        assert_eq!(response.effects[0]["type"], "activate");
        send(&mut state, Command::NewSpace { name: "Work".into() });
        let home = state.active_tab;
        send(&mut state, Command::NewTab { input: String::new() });
        assert_eq!(state.active_tab, home);
        assert_eq!(state.tabs.iter().filter(|tab| tab.url == NEW_TAB).count(), 2);
    }
    #[test]
    fn delayed_close_and_metadata_are_idempotent() {
        let mut state = State::default();
        send(
            &mut state,
            Command::Navigate {
                input: "https://example.com/".into(),
            },
        );
        send(&mut state, Command::CloseTab { id: 2 });
        let next = state.active_tab;
        let snapshot = serde_json::to_value(&state).unwrap();
        for command in [
            Command::RequestClose { id: 2 },
            Command::CloseTab { id: 2 },
            Command::EngineUpdate {
                id: 2,
                url: "https://example.com/".into(),
                title: "Late title".into(),
                loading: false,
            },
        ] {
            let response = send(&mut state, command);
            assert!(response.effects.is_empty());
            assert_eq!(serde_json::to_value(&state).unwrap(), snapshot);
        }
        assert_ne!(next, 2);
    }
    #[test]
    fn reset_appearance_only_changes_the_active_space() {
        let mut state = State::default();
        let look = Look {
            sidebar_width: 300,
            ..Look::default()
        };
        send(&mut state, Command::Appearance { look });
        send(&mut state, Command::NewSpace { name: "Work".into() });
        let work = Look {
            mode: "dark".into(),
            ..Look::default()
        };
        send(&mut state, Command::Appearance { look: work });
        send(&mut state, Command::ResetAppearance);
        assert_eq!(state.spaces[0].look.sidebar_width, 300);
        assert_eq!(state.spaces[1].look, Look::default());
    }
    #[test]
    fn space_icons_are_allowlisted_and_transactional() {
        let mut state = State::default();
        send(
            &mut state,
            Command::SpaceSymbol {
                id: 1,
                symbol: "briefcase".into(),
            },
        );
        let rejected = state.dispatch(
            Command::SpaceSymbol {
                id: 1,
                symbol: "../../other.svg".into(),
            },
            0,
        );
        assert!(rejected.error.is_some());
        assert_eq!(state.spaces[0].symbol, "briefcase");
        assert!(rejected.effects.is_empty());
        state.validate().unwrap();
    }
    #[test]
    fn native_first_run_and_version_pages_are_recognized() {
        for page in ["about:welcome", "about:version"] {
            assert_eq!(resolve(page, "duckduckgo").unwrap(), page);
        }
        assert!(resolve("about:unknown", "duckduckgo").is_err());
    }
    #[test]
    fn active_schemes_are_blocked() {
        for input in [
            "javascript:alert(1)",
            "data:text/html,hi",
            "file:///etc/passwd",
            "https://user:secret@example.org",
            "vbscript:hello",
            "ftp://example.org",
        ] {
            assert!(resolve(input, "duckduckgo").is_err(), "{input}");
        }
    }
    #[test]
    fn tracking_is_removed_without_losing_fragment() {
        assert_eq!(
            clean_link("https://example.com/?a=1&utm_source=hi&fbclid=x#section"),
            "https://example.com/?a=1#section"
        );
    }
    #[test]
    fn signed_link_is_byte_identical_without_tracking() {
        let u = "https://example.com/?token=a%20b&sig=ABC%2fD#foo";
        assert_eq!(clean_link(u), u);
    }
    #[test]
    fn closing_last_tab_creates_a_replacement() {
        let mut s = State::default();
        send(&mut s, Command::CloseTab { id: 2 });
        assert_ne!(s.active_tab, 2);
        assert_eq!(s.tabs.len(), 1);
    }
    #[test]
    fn undo_restores_closed_page() {
        let mut s = State::default();
        send(
            &mut s,
            Command::NewTab {
                input: "example.com".into(),
            },
        );
        let id = s.active_tab;
        send(&mut s, Command::CloseTab { id });
        send(&mut s, Command::Reopen);
        assert_eq!(s.active_tab, id);
    }
    #[test]
    fn stale_commands_leave_state_unchanged() {
        let mut s = State::default();
        let before = serde_json::to_value(&s).unwrap();
        let r = s.dispatch(
            Command::MoveTab {
                id: 2,
                space: 777,
                folder: None,
            },
            100,
        );
        assert!(r.error.is_some());
        assert_eq!(serde_json::to_value(&s).unwrap(), before);
    }
    #[test]
    fn spaces_keep_distinct_tabs_and_appearance() {
        let mut s = State::default();
        send(&mut s, Command::NewSpace { name: "Work".into() });
        let look = Look {
            mode: "dark".into(),
            ..Look::default()
        };
        send(&mut s, Command::Appearance { look });
        send(&mut s, Command::SelectSpace { id: 1 });
        assert_eq!(s.spaces[0].look.mode, "light");
        assert_eq!(s.active_tab, 2);
    }
    #[test]
    fn delete_space_migrates_tabs() {
        let mut s = State::default();
        send(&mut s, Command::NewSpace { name: "Work".into() });
        let id = s.active_space;
        send(&mut s, Command::DeleteSpace { id });
        assert!(s.tabs.iter().all(|t| t.space == 1));
    }
    #[test]
    fn renaming_and_removing_folder_retains_its_tabs() {
        let mut s = State::default();
        send(&mut s, Command::NewFolder { name: "Reading".into() });
        let id = s.folders[0].id;
        send(
            &mut s,
            Command::MoveTab {
                id: 2,
                space: 1,
                folder: Some(id),
            },
        );
        send(
            &mut s,
            Command::RenameFolder {
                id,
                name: "Research".into(),
            },
        );
        assert_eq!(s.folders[0].name, "Research");
        assert_eq!(s.tabs[0].folder, Some(id));
        assert!(
            s.dispatch(Command::RenameFolder { id, name: "   ".into() }, 100)
                .error
                .is_some()
        );
        assert_eq!(s.folders[0].name, "Research");
        send(&mut s, Command::DeleteFolder { id });
        assert!(s.folders.is_empty());
        assert_eq!(s.tabs.len(), 1);
        assert_eq!(s.tabs[0].folder, None);
        assert!(
            s.dispatch(
                Command::RenameFolder {
                    id,
                    name: "Missing".into()
                },
                100
            )
            .error
            .is_some()
        );
    }
    #[test]
    fn folders_reject_cross_space_assignment() {
        let mut s = State::default();
        send(&mut s, Command::NewFolder { name: "Reading".into() });
        let folder = s.folders[0].id;
        send(&mut s, Command::NewSpace { name: "Work".into() });
        let r = s.dispatch(
            Command::MoveTab {
                id: s.active_tab,
                space: s.active_space,
                folder: Some(folder),
            },
            100,
        );
        assert!(r.error.is_some());
    }
    #[test]
    fn engine_metadata_cannot_poison_persistent_session() {
        let mut s = State::default();
        for url in [
            "javascript:alert(1)",
            "data:text/html,hello",
            "https://user:pass@example.com/",
            "about:unknown",
        ] {
            let before = serde_json::to_value(&s).unwrap();
            let result = s.dispatch(
                Command::EngineUpdate {
                    id: 2,
                    url: url.into(),
                    title: "Unsafe metadata".into(),
                    loading: false,
                },
                100,
            );
            assert!(result.error.is_some(), "{url}");
            assert_eq!(serde_json::to_value(&s).unwrap(), before);
            assert!(s.validate().is_ok());
        }
        s.tabs[0].title = "x".repeat(65537);
        assert!(s.validate().is_err());
    }
    #[test]
    fn private_history_and_undo_remain_empty() {
        let mut s = State {
            private: true,
            ..State::default()
        };
        send(
            &mut s,
            Command::EngineUpdate {
                id: 2,
                url: "https://example.com/".into(),
                title: "Secret".into(),
                loading: false,
            },
        );
        send(&mut s, Command::CloseTab { id: 2 });
        assert!(s.history.is_empty() && s.closed.is_empty());
    }
    #[test]
    fn split_rejects_other_spaces() {
        let mut s = State::default();
        send(&mut s, Command::NewSpace { name: "Work".into() });
        assert!(
            s.dispatch(Command::Split { id: 2, vertical: false }, 100)
                .error
                .is_some()
        );
    }
    #[test]
    fn closing_split_tab_returns_to_single_pane() {
        let mut s = State::default();
        send(
            &mut s,
            Command::Navigate {
                input: "https://first-split.example/".into(),
            },
        );
        send(
            &mut s,
            Command::NewTab {
                input: "https://split.example/".into(),
            },
        );
        send(&mut s, Command::Split { id: 2, vertical: false });
        send(&mut s, Command::CloseTab { id: 2 });
        assert!(s.split.is_empty());
    }
    #[test]
    fn clean_tabs_protects_pins_and_active_page() {
        let mut s = State::default();
        send(&mut s, Command::Pin { id: 2 });
        send(&mut s, Command::NewTab { input: String::new() });
        send(&mut s, Command::CleanTabs { before: 200 });
        assert_eq!(s.tabs.len(), 2);
    }
    #[test]
    fn invalid_look_is_transactional() {
        let mut s = State::default();
        let look = Look {
            opacity: 0,
            ..Look::default()
        };
        assert!(s.dispatch(Command::Appearance { look }, 100).error.is_some());
        assert_eq!(s.spaces[0].look.opacity, 78);
    }
    #[test]
    fn duplicate_ids_in_session_are_rejected() {
        let mut s = State::default();
        s.tabs[0].id = 1;
        assert!(s.validate().is_err());
    }
    #[test]
    fn suggestions_are_local_and_include_other_spaces() {
        let mut s = State::default();
        send(
            &mut s,
            Command::Navigate {
                input: "example.com".into(),
            },
        );
        send(&mut s, Command::NewSpace { name: "Work".into() });
        let r = send(&mut s, Command::Query { text: "example".into() });
        assert_eq!(r.suggestions.len(), 1);
        assert!(r.effects.is_empty());
    }
    #[test]
    fn native_action_is_allowlisted() {
        let mut s = State::default();
        assert!(
            s.dispatch(Command::Native { action: "exec".into() }, 100)
                .error
                .is_some()
        );
    }
}

#[cfg(test)]
mod import_tests {
    use super::*;
    #[test]
    fn import_deduplicates_and_allocates_fresh_ids() {
        let mut state = State::default();
        let entry = Bookmark {
            folder: None,
            id: 999,
            title: "Example".into(),
            url: "https://example.com/".into(),
        };
        let response = state.dispatch(
            Command::ImportBookmarks {
                entries: vec![entry.clone(), entry],
            },
            0,
        );
        assert!(response.error.is_none());
        assert_eq!(state.bookmarks.len(), 1);
        assert_eq!(state.bookmarks[0].id, 3);
        state.validate().unwrap();
    }
    #[test]
    fn unsafe_import_rolls_back_the_entire_batch() {
        let mut state = State::default();
        let entries = vec![
            Bookmark {
                folder: None,
                id: 1,
                title: "Good".into(),
                url: "https://example.com/".into(),
            },
            Bookmark {
                folder: None,
                id: 2,
                title: "Bad".into(),
                url: "javascript:alert(1)".into(),
            },
        ];
        assert!(state.dispatch(Command::ImportBookmarks { entries }, 0).error.is_some());
        assert!(state.bookmarks.is_empty());
    }
    #[test]
    fn reordering_onto_itself_preserves_order() {
        let mut state = State::default();
        state.dispatch(Command::NewTab { input: String::new() }, 0);
        state.dispatch(Command::Reorder { id: 2, before: 2 }, 0);
        assert_eq!(state.tabs[0].id, 2);
    }
}

#[cfg(test)]
mod privacy_regressions {
    use super::*;
    #[test]
    fn private_history_clear_never_requests_global_engine_deletion() {
        let mut state = State {
            private: true,
            ..State::default()
        };
        let response = state.dispatch(Command::ClearHistory, 0);
        assert!(response.effects.is_empty());
    }
    #[test]
    fn background_title_update_does_not_move_a_visit_to_now() {
        let mut state = State::default();
        state.dispatch(
            Command::EngineUpdate {
                id: 2,
                url: "https://example.com/".into(),
                title: "Initial".into(),
                loading: false,
            },
            100,
        );
        state.dispatch(
            Command::EngineUpdate {
                id: 2,
                url: "https://example.com/".into(),
                title: "Updated".into(),
                loading: false,
            },
            200,
        );
        assert_eq!(state.history[0].at, 100);
        assert_eq!(state.history[0].title, "Updated");
    }
    #[test]
    fn profile_names_cannot_supply_command_line_arguments() {
        let mut state = State::default();
        for name in [
            "../escape",
            "work --disable-sandbox",
            "",
            "-bad/path",
            "--disable-sandbox",
        ] {
            assert!(
                state
                    .dispatch(Command::OpenProfile { name: name.into() }, 0)
                    .error
                    .is_some()
            );
        }
    }
}

#[cfg(test)]
mod html_bookmark_tests {
    use super::*;
    #[test]
    fn browser_export_decodes_entities_and_skips_bookmarklets() {
        let mut state = State::default();
        let html="<!DOCTYPE NETSCAPE-Bookmark-file-1><DL><DT><A HREF=\"https://example.com/?a=1&amp;b=2\">News &amp; tools</A><DT><A HREF=\"javascript:alert(1)\">Script</A></DL>".into();
        let response = state.dispatch(Command::ImportBookmarkHtml { html }, 0);
        assert!(response.error.is_none(), "{:?}", response.error);
        assert_eq!(state.bookmarks.len(), 1);
        assert_eq!(state.bookmarks[0].title, "News & tools");
        assert_eq!(state.bookmarks[0].url, "https://example.com/?a=1&b=2");
    }
    #[test]
    fn import_does_not_execute_scripts_or_load_images() {
        let mut state = State::default();
        let html="<script>fetch('https://example.com/')</script><img src='file:///etc/passwd'><a href='https://example.org/'>Safe</a>".into();
        assert!(state.dispatch(Command::ImportBookmarkHtml { html }, 0).error.is_none());
        assert_eq!(state.bookmarks.len(), 1);
    }
}

#[cfg(test)]
mod browser_flow_tests {
    use super::*;

    #[test]
    fn background_link_keeps_focus_and_marks_engine_effect() {
        let mut s = State::default();
        let active = s.active_tab;
        let response = s.dispatch(
            Command::OpenBackground {
                input: "https://example.org/".into(),
            },
            1,
        );
        assert!(response.error.is_none());
        assert_eq!(s.active_tab, active);
        assert_eq!(s.tabs.len(), 2);
        assert_eq!(response.effects[0]["background"], true);
        assert_eq!(response.effects[0]["type"], "open");
    }

    #[test]
    fn bookmark_edits_are_transactional_and_history_removal_is_selective() {
        let mut s = State::default();
        s.dispatch(
            Command::Navigate {
                input: "https://example.com/".into(),
            },
            1,
        );
        s.dispatch(Command::Bookmark, 2);
        let id = s.bookmarks[0].id;
        let invalid = s.dispatch(
            Command::UpdateBookmark {
                id,
                title: "Unsafe".into(),
                url: "javascript:alert(1)".into(),
            },
            3,
        );
        assert!(invalid.error.is_some());
        assert_eq!(s.bookmarks[0].url, "https://example.com/");
        assert!(
            s.dispatch(
                Command::UpdateBookmark {
                    id,
                    title: "My\npage".into(),
                    url: "https://example.org/".into()
                },
                4
            )
            .error
            .is_none()
        );
        assert_eq!(s.bookmarks[0].title, "Mypage");
        s.history = vec![
            Visit {
                title: "One".into(),
                url: "https://example.com/".into(),
                at: 1,
            },
            Visit {
                title: "Two".into(),
                url: "https://example.org/".into(),
                at: 2,
            },
        ];
        s.dispatch(
            Command::RemoveHistory {
                url: "https://example.com/".into(),
            },
            5,
        );
        assert_eq!(s.history.len(), 1);
        assert_eq!(s.history[0].url, "https://example.org/");
        assert_eq!(s.bookmarks.len(), 1);
        s.private = true;
        assert!(
            s.dispatch(
                Command::RemoveHistory {
                    url: "https://example.org/".into()
                },
                6
            )
            .effects
            .is_empty()
        );
    }

    #[test]
    fn navigating_does_not_bookmark_the_previous_page_title() {
        let mut s = State::default();
        s.tabs[0].title = "Old page".into();
        s.dispatch(
            Command::Navigate {
                input: "https://example.org/".into(),
            },
            1,
        );
        s.dispatch(Command::Bookmark, 2);
        assert_eq!(s.bookmarks[0].title, "https://example.org/");
        assert!(s.tabs[0].loading);
    }

    #[test]
    fn close_prefers_awake_page_and_breaks_timestamp_ties_by_distance() {
        let mut s = State::default();
        for host in ["one", "two", "three", "four"] {
            s.dispatch(
                Command::NewTab {
                    input: format!("https://{host}.example/"),
                },
                1,
            );
        }
        let closing = s.tabs[2].id;
        let next = s.tabs[3].id;
        s.active_tab = closing;
        s.dispatch(Command::CloseTab { id: closing }, 2);
        assert_eq!(s.active_tab, next);
        s.tabs.last_mut().unwrap().sleeping = true;
        s.tabs.last_mut().unwrap().last_used = 100;
        s.dispatch(Command::CloseTab { id: next }, 3);
        assert!(!s.tabs.iter().find(|t| t.id == s.active_tab).unwrap().sleeping);
    }
}

#[cfg(test)]
mod placement_tests {
    use super::*;
    #[test]
    fn placement_preserves_background_focus_and_single_home() {
        for position in ["top", "bottom", "next"] {
            let mut s = State::default();
            s.preferences.new_tab_position = position.into();
            s.dispatch(
                Command::NewTab {
                    input: "https://one.example/".into(),
                },
                1,
            );
            let active = s.active_tab;
            s.dispatch(
                Command::OpenBackground {
                    input: "https://two.example/".into(),
                },
                2,
            );
            assert_eq!(s.active_tab, active);
            let a = s.tabs.iter().position(|t| t.id == active).unwrap();
            let b = s.tabs.iter().position(|t| t.url == "https://two.example/").unwrap();
            match position {
                "top" => assert_eq!(b, 0),
                "next" => assert_eq!(b, a + 1),
                _ => assert_eq!(b, s.tabs.len() - 1),
            }
            s.dispatch(Command::NewTab { input: String::new() }, 3);
            assert_eq!(s.tabs.len(), 3);
        }
    }
}

#[cfg(test)]
mod pin_and_close_tests {
    use super::*;
    fn page(s: &mut State, host: &str) -> Id {
        assert!(
            s.dispatch(
                Command::NewTab {
                    input: format!("https://{host}.example/")
                },
                1
            )
            .error
            .is_none()
        );
        s.active_tab
    }
    #[test]
    fn pin_home_survives_navigation_close_and_reopen() {
        let mut s = State::default();
        let id = page(&mut s, "home");
        s.dispatch(Command::Pin { id }, 1);
        s.dispatch(
            Command::Navigate {
                input: "https://away.example/".into(),
            },
            2,
        );
        assert_eq!(
            s.tabs.iter().find(|t| t.id == id).unwrap().pinned_url.as_deref(),
            Some("https://home.example/")
        );
        let r = s.dispatch(Command::ResetPinned { id }, 3);
        assert_eq!(r.effects[0]["url"], "https://home.example/");
        s.dispatch(
            Command::Navigate {
                input: "https://new.example/".into(),
            },
            4,
        );
        s.dispatch(Command::UpdatePinnedHome { id }, 4);
        s.dispatch(
            Command::Navigate {
                input: "https://away.example/".into(),
            },
            5,
        );
        s.dispatch(Command::CloseTab { id }, 6);
        s.dispatch(Command::Reopen, 7);
        assert_eq!(s.tabs.iter().find(|t| t.id == id).unwrap().url, "https://new.example/");
        assert!(s.validate().is_ok());
    }
    #[test]
    fn close_batch_preserves_pins_and_waits_for_native_confirmation() {
        let mut s = State::default();
        let pinned = page(&mut s, "pin");
        s.dispatch(Command::Pin { id: pinned }, 1);
        let first = page(&mut s, "first");
        let last = page(&mut s, "last");
        let r = s.dispatch(
            Command::CloseOthers {
                id: first,
                right_only: true,
            },
            2,
        );
        assert_eq!(s.tabs.len(), 4);
        assert_eq!(r.effects.len(), 1);
        assert_eq!(r.effects[0], json!({"type":"request_close", "id":last}));
    }
    #[test]
    fn close_policy_selects_requested_neighbour() {
        for policy in ["above", "below"] {
            let mut s = State::default();
            let above = page(&mut s, "above");
            let middle = page(&mut s, "middle");
            let below = page(&mut s, "below");
            s.preferences.after_closing_tab = policy.into();
            s.dispatch(Command::SelectTab { id: middle }, 2);
            s.dispatch(Command::CloseTab { id: middle }, 3);
            assert_eq!(s.active_tab, if policy == "above" { above } else { below });
        }
    }
}

#[cfg(test)]
mod expanded_preferences_tests {
    use super::*;
    #[test]
    fn history_opt_out_preserves_records_and_other_suggestions() {
        let mut s = State::default();
        s.history.push(Visit {
            title: "Saved visit".into(),
            url: "https://visit.example/".into(),
            at: 1,
        });
        assert!(
            s.dispatch(Command::Query { text: "visit".into() }, 2)
                .suggestions
                .iter()
                .any(|v| v["kind"] == "history")
        );
        s.preferences.history_suggestions = false;
        let suggestions = s.dispatch(Command::Query { text: "visit".into() }, 3).suggestions;
        assert!(
            suggestions
                .iter()
                .all(|row| row["kind"] != "history" && row["url"] != "https://visit.example/")
        );
        // Hiding visited-page suggestions does not disable the local History command.
        assert!(
            suggestions
                .iter()
                .any(|row| row["kind"] == "command" && row["action"] == "history")
        );
        assert_eq!(s.history.len(), 1);
    }
    #[test]
    fn command_mode_reuses_home_and_requests_native_focus() {
        let mut s = State::default();
        s.preferences.new_tab_opens = "command".into();
        let r = s.dispatch(Command::NewTab { input: String::new() }, 1);
        assert_eq!(s.tabs.len(), 1);
        assert_eq!(r.effects.last().unwrap()["type"], "show_command");
    }
    #[test]
    fn legacy_pins_acquire_home_without_allocating_tabs() {
        let mut s = State::default();
        s.tabs[0].pinned = true;
        s.tabs[0].url = "https://old.example/".into();
        s.consolidate_new_tabs();
        assert_eq!(s.tabs[0].pinned_url.as_deref(), Some("https://old.example/"));
        assert_eq!(s.next_id, 3);
    }
}

#[cfg(test)]
mod collection_expansion_tests {
    use super::*;
    #[test]
    fn time_range_clear_keeps_old_visits_and_private_store_is_untouched() {
        let mut s = State {
            history: vec![
                Visit {
                    title: "old".into(),
                    url: "https://old.example/".into(),
                    at: 10,
                },
                Visit {
                    title: "new".into(),
                    url: "https://new.example/".into(),
                    at: 20,
                },
            ],
            ..State::default()
        };
        assert!(
            s.dispatch(Command::ClearHistorySince { since: u64::MAX }, 30)
                .error
                .is_some()
        );
        assert_eq!(s.history.len(), 2);
        let r = s.dispatch(Command::ClearHistorySince { since: 15 }, 30);
        assert_eq!(s.history.len(), 1);
        assert_eq!(r.effects[0], json!({"type":"clear_history_since","since":15}));
        s.private = true;
        assert!(
            s.dispatch(Command::ClearHistorySince { since: 0 }, 31)
                .effects
                .is_empty()
        );
    }
    #[test]
    fn bookmark_all_is_scoped_and_idempotent_and_skips_browser_pages() {
        let mut s = State::default();
        s.dispatch(
            Command::NewTab {
                input: "https://one.example/".into(),
            },
            1,
        );
        s.dispatch(
            Command::NewTab {
                input: "https://two.example/".into(),
            },
            1,
        );
        s.dispatch(Command::BookmarkAllTabs, 2);
        s.dispatch(Command::BookmarkAllTabs, 3);
        assert_eq!(s.bookmarks.len(), 2);
        assert!(s.validate().is_ok());
    }
    #[test]
    fn collection_copy_supports_long_urls_without_control_characters() {
        let mut s = State::default();
        let url = format!("https://example.com/{}?utm_source=test", "x".repeat(256));
        let r = s.dispatch(Command::CopyLink { url }, 1);
        assert!(r.error.is_none());
        assert!(!r.effects[0]["value"].as_str().unwrap().contains("utm_source"));
        assert!(
            s.dispatch(
                Command::CopyLink {
                    url: "https://example.com/\n".into()
                },
                1
            )
            .error
            .is_some()
        );
    }
}

#[cfg(test)]
mod custom_search_tests {
    use super::*;
    fn engine() -> SearchEngine {
        SearchEngine {
            name: "Documentation".into(),
            keyword: "docs".into(),
            url: "https://search.example/find?q={query}".into(),
        }
    }
    #[test]
    fn custom_default_and_keyword_encode_without_changing_direct_links() {
        let prefs = Preferences {
            search: "custom:docs".into(),
            custom_search_engines: vec![engine()],
            ..Preferences::default()
        };
        assert!(prefs.validate_search().is_ok());
        assert_eq!(
            prefs.resolve("a & café").unwrap(),
            "https://search.example/find?q=a+%26+caf%C3%A9"
        );
        assert_eq!(
            prefs.resolve("https://example.org/path").unwrap(),
            "https://example.org/path"
        );
        assert_eq!(
            prefs.resolve("@docs hello world").unwrap(),
            "https://search.example/find?q=hello+world"
        );
    }
    #[test]
    fn unsafe_templates_and_duplicate_keywords_are_rejected_transactionally() {
        for template in [
            "javascript:{query}",
            "https://{query}.example/search",
            "https://user:pass@example.com/?q={query}",
            "https://example.com/?q={query}&x={query}",
            "https://example.com/",
        ] {
            let mut s = State::default();
            let mut custom = engine();
            custom.url = template.into();
            let preferences = Preferences {
                custom_search_engines: vec![custom],
                ..Preferences::default()
            };
            assert!(
                s.dispatch(Command::Preferences { preferences }, 0).error.is_some(),
                "{template}"
            );
            assert!(s.preferences.custom_search_engines.is_empty());
        }
        let prefs = Preferences {
            custom_search_engines: vec![engine(), engine()],
            ..Preferences::default()
        };
        assert!(prefs.validate_search().is_err());
    }
    #[test]
    fn keyword_lookup_does_not_bypass_scheme_policy() {
        let prefs = Preferences {
            custom_search_engines: vec![engine()],
            ..Preferences::default()
        };
        assert!(prefs.resolve("@docs javascript:alert(1)").is_err());
    }
}

#[cfg(test)]
mod deferred_tab_presence_tests {
    use super::*;
    #[test]
    fn sleep_request_keeps_record_until_native_presence_acknowledges() {
        let mut state = State::default();
        state.dispatch(
            Command::NewTab {
                input: "https://background.example/".into(),
            },
            1,
        );
        let background = state.active_tab;
        state.dispatch(
            Command::EngineUpdate {
                id: background,
                url: "https://background.example/".into(),
                title: "Background".into(),
                loading: false,
            },
            2,
        );
        state.dispatch(Command::SelectTab { id: 2 }, 2);
        let response = state.dispatch(Command::RequestSleep { id: background }, 3);
        assert_eq!(response.effects[0]["type"], "request_sleep");
        assert!(!state.tabs.iter().find(|t| t.id == background).unwrap().sleeping);
        state.dispatch(
            Command::EnginePresence {
                id: background,
                sleeping: true,
            },
            4,
        );
        assert_eq!(state.tabs.len(), 2);
        assert!(state.tabs.iter().find(|t| t.id == background).unwrap().sleeping);
        state.dispatch(Command::SelectTab { id: background }, 5);
        assert!(!state.tabs.iter().find(|t| t.id == background).unwrap().sleeping);
    }
    #[test]
    fn active_sleep_is_refused_and_late_presence_does_not_recreate_a_tab() {
        let mut state = State::default();
        assert!(state.dispatch(Command::RequestSleep { id: 2 }, 0).error.is_some());
        let count = state.tabs.len();
        assert!(
            state
                .dispatch(
                    Command::EnginePresence {
                        id: 999,
                        sleeping: true
                    },
                    1
                )
                .error
                .is_none()
        );
        assert_eq!(state.tabs.len(), count);
    }
    #[test]
    fn batch_bookmark_changes_reject_stale_selection_without_partial_changes() {
        let mut state = State::default();
        state.dispatch(
            Command::Navigate {
                input: "https://example.org/".into(),
            },
            1,
        );
        state.dispatch(Command::Bookmark, 2);
        let id = state.bookmarks[0].id;
        let failed = state.dispatch(Command::RemoveBookmarks { ids: vec![id, 999] }, 3);
        assert!(failed.error.is_some());
        assert_eq!(state.bookmarks.len(), 1);
        assert!(!failed.can_undo_bookmark);
        let failed = state.dispatch(
            Command::MoveBookmarks {
                ids: vec![id],
                folder: Some(999),
            },
            4,
        );
        assert!(failed.error.is_some());
        assert_eq!(state.bookmarks[0].folder, None);
        let removed = state.dispatch(Command::RemoveBookmarks { ids: vec![id, id] }, 5);
        assert!(removed.error.is_none());
        assert!(removed.can_undo_bookmark);
        assert!(state.bookmarks.is_empty());
        state.dispatch(Command::RestoreBookmark, 6);
        assert_eq!(state.bookmarks.len(), 1);
        assert_eq!(state.bookmarks[0].id, id);
    }
    #[test]
    fn background_family_keeps_opening_order_and_folder() {
        let mut state = State::default();
        state.preferences.new_tab_position = "next".into();
        state.dispatch(
            Command::Navigate {
                input: "https://source.example/".into(),
            },
            1,
        );
        let source = state.active_tab;
        for (index, input) in ["https://first.example/", "https://second.example/"]
            .into_iter()
            .enumerate()
        {
            let response = state.dispatch(Command::OpenBackground { input: input.into() }, index as u64 + 2);
            assert!(response.error.is_none());
            assert_eq!(state.active_tab, source);
        }
        assert_eq!(state.tabs[1].url, "https://first.example/");
        assert_eq!(state.tabs[2].url, "https://second.example/");
        assert_eq!(state.tabs[1].opener, Some(source));
        assert_eq!(state.tabs[2].opener, Some(source));
        state.dispatch(Command::CloseTab { id: source }, 5);
        assert!(state.tabs.iter().all(|tab| tab.opener.is_none()));
    }

    #[test]
    fn native_blank_background_does_not_use_custom_start_page_or_focus() {
        let mut state = State::default();
        state.preferences.new_tab_url = "https://start.example/".into();
        let active = state.active_tab;
        let response = state.dispatch(
            Command::OpenBackground {
                input: "about:blank".into(),
            },
            1,
        );
        assert!(response.error.is_none());
        assert_eq!(state.active_tab, active);
        assert_eq!(state.tabs.iter().filter(|tab| tab.url == NEW_TAB).count(), 1);
        assert_eq!(state.tabs.iter().filter(|tab| tab.url == "about:blank").count(), 1);
        assert_eq!(response.effects[0]["background"], true);
    }
    #[test]
    fn native_adoption_tokens_follow_their_own_background_effects() {
        let mut state = State::default();
        let original = state.active_tab;
        for token in ["native-first", "native-second"] {
            let response = state.dispatch(
                Command::AdoptNativeTab {
                    input: "about:blank".into(),
                    background: true,
                    token: token.into(),
                },
                1,
            );
            assert!(response.error.is_none());
            assert!(response.rejected_native_tab.is_none());
            assert_eq!(response.effects[0]["native_token"], token);
            assert_eq!(response.effects[0]["background"], true);
            assert_eq!(state.active_tab, original);
        }
        assert_eq!(state.tabs.len(), 3);
        assert_ne!(state.tabs[1].id, state.tabs[2].id);
        assert_eq!(state.tabs.iter().filter(|t| t.url == NEW_TAB).count(), 1);
    }

    #[test]
    fn rejected_native_adoption_is_correlated_without_mutating_session() {
        let mut state = State::default();
        let before = serde_json::to_value(&state).unwrap();
        let response = state.dispatch(
            Command::AdoptNativeTab {
                input: "javascript:alert(1)".into(),
                background: false,
                token: "native-rejected".into(),
            },
            1,
        );
        assert!(response.error.is_some());
        assert_eq!(response.rejected_native_tab.as_deref(), Some("native-rejected"));
        assert!(response.effects.is_empty());
        assert_eq!(serde_json::to_value(&state).unwrap(), before);
    }
    #[test]
    fn clear_space_requests_native_close_without_removing_pins_or_other_spaces() {
        let mut state = State::default();
        state.dispatch(
            Command::Navigate {
                input: "https://pinned.example/".into(),
            },
            1,
        );
        let pinned = state.active_tab;
        state.dispatch(Command::Pin { id: pinned }, 2);
        state.dispatch(
            Command::NewTab {
                input: "https://regular.example/".into(),
            },
            3,
        );
        let regular = state.active_tab;
        let before = serde_json::to_value(&state).unwrap();
        let response = state.dispatch(Command::ClearSpaceTabs, 4);
        assert!(response.error.is_none());
        assert_eq!(response.effects.len(), 1);
        assert_eq!(response.effects[0]["type"], "request_close");
        assert_eq!(response.effects[0]["id"], regular);
        assert_eq!(serde_json::to_value(&state).unwrap(), before);
        state.dispatch(Command::CloseTab { id: regular }, 5);
        assert!(state.tabs.iter().any(|tab| tab.id == pinned));
        state.dispatch(Command::NewSpace { name: "Other".into() }, 6);
        let other = state.active_space;
        state.dispatch(
            Command::Navigate {
                input: "https://other.example/".into(),
            },
            7,
        );
        state.dispatch(Command::SelectSpace { id: 1 }, 8);
        let response = state.dispatch(Command::ClearSpaceTabs, 9);
        assert!(response.effects.is_empty());
        assert!(
            state
                .tabs
                .iter()
                .any(|tab| tab.space == other && tab.url == "https://other.example/")
        );
    }
    #[test]
    fn title_updates_do_not_recreate_cleared_history_without_navigation() {
        let mut state = State::default();
        state.dispatch(
            Command::NewTab {
                input: "https://history.example/".into(),
            },
            1,
        );
        let id = state.active_tab;
        assert!(state.tabs.iter().find(|tab| tab.id == id).unwrap().loading);
        let update = |title: &str| Command::EngineUpdate {
            id,
            url: "https://history.example/".into(),
            title: title.into(),
            loading: false,
        };
        state.dispatch(update("Original"), 2);
        assert_eq!(state.history.len(), 1);
        state.dispatch(Command::ClearHistory, 3);
        state.dispatch(update("Changed title"), 4);
        assert!(state.history.is_empty());
    }
    #[test]
    fn moving_a_tab_out_does_not_create_a_closed_tab_or_engine_close_effect() {
        let mut state = State::default();
        state.dispatch(
            Command::Navigate {
                input: "https://moved.example/".into(),
            },
            1,
        );
        let response = state.dispatch(Command::ForgetTab { id: 2 }, 2);
        assert!(response.error.is_none());
        assert!(state.closed.is_empty());
        assert!(!response.effects.iter().any(|effect| effect["type"] == "close"));
        assert_eq!(state.tabs.len(), 1);
        state.validate().unwrap();
    }
    #[test]
    fn peek_is_web_only_and_does_not_add_a_tab_or_history_entry() {
        let mut state = State::default();
        let before = serde_json::to_value(&state).unwrap();
        let response = state.dispatch(
            Command::Peek {
                input: "https://preview.example/".into(),
            },
            0,
        );
        assert!(response.error.is_none());
        assert_eq!(response.effects[0]["type"], "peek");
        assert_eq!(serde_json::to_value(&state).unwrap(), before);
        assert!(
            state
                .dispatch(
                    Command::Peek {
                        input: "about:newtab".into()
                    },
                    1
                )
                .error
                .is_some()
        );
    }
    #[test]
    fn keep_awake_policy_rejects_sleep_and_survives_settings_backups() {
        let mut state = State::default();
        state.dispatch(
            Command::Navigate {
                input: "https://kept.example/".into(),
            },
            0,
        );
        state.dispatch(Command::KeepSiteAwake { enabled: true }, 1);
        assert_eq!(state.preferences.awake_hosts, vec!["kept.example"]);
        state.dispatch(
            Command::EngineUpdate {
                id: 2,
                url: "https://kept.example/".into(),
                title: "Kept".into(),
                loading: false,
            },
            2,
        );
        state.dispatch(
            Command::NewTab {
                input: "https://other.example/".into(),
            },
            3,
        );
        let response = state.dispatch(Command::RequestSleep { id: 2 }, 4);
        assert_eq!(response.error.as_deref(), Some("This site is kept awake"));
        let saved = crate::backup::export(&state).unwrap();
        crate::backup::restore(&mut state, &saved).unwrap();
        assert_eq!(state.preferences.awake_hosts, vec!["kept.example"]);
    }
    #[test]
    fn energy_policy_rejects_unknown_modes_and_preserves_disabled_sleep() {
        let mut state = State::default();
        let mut preferences = state.preferences.clone();
        preferences.energy_saver = "unrecognized".into();
        assert!(state.dispatch(Command::Preferences { preferences }, 0).error.is_some());
        assert_eq!(state.preferences.energy_saver, "off");
        let mut preferences = state.preferences.clone();
        preferences.sleep_minutes = 0;
        preferences.energy_saver = "battery".into();
        assert!(state.dispatch(Command::Preferences { preferences }, 1).error.is_none());
        assert_eq!(state.preferences.sleep_minutes, 0);
        state.validate().unwrap();
    }
    #[test]
    fn overflow_restores_selected_closed_tab_without_losing_others() {
        let mut state = State::default();
        state.dispatch(
            Command::Navigate {
                input: "https://first.example/".into(),
            },
            1,
        );
        let first = state.active_tab;
        state.tabs[0].session_history = Some("42".into());
        state.dispatch(
            Command::NewTab {
                input: "https://second.example/".into(),
            },
            2,
        );
        let second = state.active_tab;
        state.dispatch(Command::CloseTab { id: first }, 3);
        state.dispatch(Command::CloseTab { id: second }, 4);
        let response = state.dispatch(Command::ReopenTab { id: first }, 5);
        assert!(response.error.is_none());
        assert_eq!(state.active_tab, first);
        assert_eq!(
            state
                .tabs
                .iter()
                .find(|t| t.id == first)
                .unwrap()
                .session_history
                .as_deref(),
            Some("42")
        );
        assert_eq!(state.closed.iter().map(|t| t.id).collect::<Vec<_>>(), vec![second]);
        let before = serde_json::to_value(&state).unwrap();
        assert!(state.dispatch(Command::ReopenTab { id: first }, 6).error.is_some());
        assert_eq!(serde_json::to_value(&state).unwrap(), before);
        let open = state.tabs.len();
        state.dispatch(Command::ClearRecentlyClosed, 7);
        assert!(state.closed.is_empty());
        assert_eq!(state.tabs.len(), open);
        state.validate().unwrap();
    }
    #[test]
    fn legacy_preferences_enable_overflow_menu_by_default() {
        let prefs: Preferences = serde_json::from_str("{}").unwrap();
        assert!(prefs.show_tab_menu_button);
    }
}

#[cfg(test)]
mod bulk_history_tests {
    use super::*;
    #[test]
    fn link_copy_supports_multiple_urls_without_weakening_calculator_clipboard_limits() {
        let mut state = populated();
        let response = state.dispatch(
            Command::CopyLinks {
                urls: vec!["https://one.example/".into(), "https://two.example/".into()],
                markdown: false,
            },
            2,
        );
        assert!(response.error.is_none());
        assert_eq!(
            response.effects[0]["value"],
            "https://one.example/\nhttps://two.example/"
        );
        assert!(
            state
                .dispatch(Command::CopyValue { text: "a\nb".into() }, 2)
                .error
                .is_some()
        );
        let response = state.dispatch(
            Command::CopyLinks {
                urls: vec!["https://one.example/".into(), "javascript:alert(1)".into()],
                markdown: false,
            },
            3,
        );
        assert!(response.error.is_some());
        assert!(response.effects.is_empty());
    }
    #[test]
    fn markdown_copy_accepts_long_links_and_escapes_title_and_destination() {
        let mut state = populated();
        state.history[0].title = "A [title]".into();
        let url = state.history[0].url.clone();
        let response = state.dispatch(
            Command::CopyLinks {
                urls: vec![url],
                markdown: true,
            },
            2,
        );
        assert!(response.error.is_none());
        assert_eq!(response.effects[0]["value"], "[A \\[title\\]](https://keep.example/)");
        let url = format!("https://long.example/{}(end)", "a".repeat(200));
        let response = state.dispatch(
            Command::CopyLinks {
                urls: vec![url],
                markdown: true,
            },
            3,
        );
        assert!(response.error.is_none());
        assert!(response.effects[0]["value"].as_str().unwrap().contains("%28end%29"));
    }
    #[test]
    fn ordinary_action_names_offer_commands_without_classifying_urls_as_actions() {
        let state = State::default();
        assert!(
            state
                .query("settings")
                .iter()
                .any(|row| row["kind"] == "command" && row["action"] == "settings")
        );
        assert!(
            !state
                .query("https://settings.example/")
                .iter()
                .any(|row| row["kind"] == "command")
        );
    }
    fn populated() -> State {
        let mut state = State::default();
        for url in ["https://one.example/", "https://two.example/", "https://keep.example/"] {
            let id = state.active_tab;
            assert!(
                state
                    .dispatch(
                        Command::EngineUpdate {
                            id,
                            url: url.into(),
                            title: url.into(),
                            loading: false
                        },
                        1
                    )
                    .error
                    .is_none()
            );
        }
        state
    }
    #[test]
    fn bulk_removal_deduplicates_stale_selection_and_keeps_other_collections() {
        let mut state = populated();
        let tabs = serde_json::to_value(&state.tabs).unwrap();
        let response = state.dispatch(
            Command::RemoveHistoryMany {
                urls: vec![
                    "https://one.example/".into(),
                    "https://one.example/".into(),
                    "https://two.example/".into(),
                    "https://stale.example/".into(),
                ],
            },
            2,
        );
        assert!(response.error.is_none());
        assert_eq!(state.history.len(), 1);
        assert_eq!(state.history[0].url, "https://keep.example/");
        assert_eq!(response.effects[0]["urls"].as_array().unwrap().len(), 2);
        assert_eq!(serde_json::to_value(&state.tabs).unwrap(), tabs);
    }
    #[test]
    fn bulk_open_preserves_active_tab_and_stale_selection_is_atomic() {
        let mut state = populated();
        let active = state.active_tab;
        let response = state.dispatch(
            Command::OpenHistoryMany {
                urls: vec!["https://one.example/".into(), "https://two.example/".into()],
            },
            2,
        );
        assert!(response.error.is_none());
        assert_eq!(state.tabs.len(), 3);
        assert_eq!(state.active_tab, active);
        let before = serde_json::to_value(&state).unwrap();
        let response = state.dispatch(
            Command::OpenHistoryMany {
                urls: vec!["https://one.example/".into(), "https://stale.example/".into()],
            },
            3,
        );
        assert!(response.error.is_some());
        assert!(response.effects.is_empty());
        assert_eq!(serde_json::to_value(&state).unwrap(), before);
        assert!(
            state
                .dispatch(
                    Command::OpenHistoryMany {
                        urls: vec!["https://one.example/".into(); 101]
                    },
                    4
                )
                .error
                .is_some()
        );
    }
    #[test]
    fn oversized_removal_is_transactional_and_private_removal_has_no_engine_effect() {
        let mut state = populated();
        let before = serde_json::to_value(&state).unwrap();
        assert!(
            state
                .dispatch(
                    Command::RemoveHistoryMany {
                        urls: vec!["x".repeat(16385)]
                    },
                    2
                )
                .error
                .is_some()
        );
        assert_eq!(serde_json::to_value(&state).unwrap(), before);
        state.private = true;
        let response = state.dispatch(
            Command::RemoveHistoryMany {
                urls: vec!["https://one.example/".into()],
            },
            3,
        );
        assert!(response.error.is_none());
        assert!(response.effects.is_empty());
        assert_eq!(state.history.len(), 2);
    }
}
