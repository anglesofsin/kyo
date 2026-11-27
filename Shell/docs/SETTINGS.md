# Kyo settings and shortcuts

The settings sidebar keeps Kyo's existing appearance and adds stable category IDs,
Portuguese/English navigation, local configuration backups, a shortcut recorder,
profile launch, engine-backed search/languages/download/privacy/permission settings,
and a Linux Secret Service credential utility. Mods, cloud accounts and AI are excluded.

`Shell/dev watch` watches both Rust crates and QML/native sources. Keep build
folders for incremental compilation. The complete browser still uses CMake/Ninja.

## Shortcuts

`Shell/core/src/shortcuts.rs` owns defaults and alternatives. Empty overrides disable
an action. The editor supports recording, adding alternatives, conflict replacement,
per-action/all-default restoration, and browser/site/ask routing. Ask prompts when
a page has focus; it is not detection of JavaScript preventDefault handlers.
Reserved window/tab actions stay browser-owned. Site choices can be remembered.

## Storage

Configuration backups deliberately omit cookies, history, open-page contents and
credentials. Restoration validates before applying and requests a recovery backup.
Credential storage uses Secret Service with an encrypted D-Bus session; unavailable
or locked keyrings fail explicitly, without plaintext fallback. Addresses use private
atomic local files. Form fill is explicit, top-document only, and checks the origin
inside the document to cover navigation races. Private windows reject vault operations.

## Verification boundaries

Rust unit tests and Qt interaction tests cover the state/editor/configuration paths.
Credential CRUD needs a running Secret Service implementation (for example KWallet
or GNOME Keyring); no live service was available in the development environment.
Broad website autofill compatibility and the complete Zen command catalog are not
claimed. Profile display renaming preserves storage identity. Removal refuses active profiles
and moves data to DeletedProfiles for recovery. Data inspection reports totals;
cache/history/site-data clearing uses the engine. Site permission exceptions apply
to the active page; this is not a historical inventory of all stored origins.
