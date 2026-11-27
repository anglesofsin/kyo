# Interface and rendering review

## Corrected in this checkpoint

- The OpenGL crash was a dangling QWindow pointer in WindowScreenObserver, rather than a failure in the material shader. Qt recreates its native window for the Quick surface; the old observer attempted to disconnect through a destroyed sender. Store a guarded pointer and disconnect using a QMetaObject connection handle. Builds18–20 passed; real browser OpenGL launches with a populated sidebar and local page passed in `output/kyo-render-fixed` and `output/kyo-review-real`.
- Window-control glyphs now follow each button’s own hover/focus. The user explicitly requested this behavior. Regression tests move the mouse across all three buttons and verify the other glyphs stay hidden.
- Menus and combo popups use their own Qt popup window when the shell hosts a native page, so QWidget page surfaces cannot cover them. Isolated previews retain in-scene popups. A native-content Qt case verifies window popup creation.
- Appearance no longer repeats restore-session, search-engine, sleep and copied-link options from other categories. Search-engine settings live in Tabs & spaces; copied-link privacy remains in Privacy. Both sleep controls use the same values, including5minutes.
- Added per-space appearance reset, bounded JSON import and atomic export. Import accepts the versioned Kyo appearance envelope; the Rust reducer validates appearance fields. Reset only changes the active space. No user profile is reset automatically.
- Added the shared themed KyoAction button. Bookmark import/export, privacy actions and history cleanup now use the same surfaces and typography. The destructive history confirmation is a themed modal with explicit cancel. Search fields have consistent focus borders and filtered empty states.

## Current evidence

`Build/review-final-ui-interactions.log`:12 cases passed, including popup stacking mode, individual control hover, address buttons, color editing/cancel, icon selection, drag/drop and rounded native page masks.

`Build/review-core-tests.log`:40 Rust tests passed, including appearance reset scoping. `output/kyo-review-final-ui/validation.json`:17 OpenGL captures match the current QML resource hash.

Native theme file-picker import/export still requires a dedicated end-to-end file-dialog check. Actual macOS and Wayland behavior have not been tested here. OpenGL tests used Mesa on Xvfb; they do not establish compatibility with every GPU driver. Ladybird Vulkan page painting remains opt-in, separate from the now-enabled OpenGL chrome.

## Outstanding reference features

This checkpoint is not complete Ardia/Yab parity. Reader mode, Peek/link previews, cosmetic element hiding, printing, extension runtime, password/history browser import, encrypted synchronization and native macOS Liquid Glass remain unimplemented. Full download controls, private cookie/storage isolation, native permissions, split recovery and broader lifecycle behavior still need dedicated validation. See PARITY.md. These require engine or platform work beyond visual shell changes; they are not represented as completed features.
