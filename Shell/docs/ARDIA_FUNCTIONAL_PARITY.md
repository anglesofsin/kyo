# Kyo / Ardia: functional and screen audit

Current direction: preserve Kyo's sidebar/tab organization and icons. Other screens,
menus and interactions use Ardia as the reference. Keep the approved command glass
gradient, Ladybird runtime and Rust state. AI is excluded. Previously excluded
engine switching, Chromium extensions, DRM licensing and hosted/Apple integrations
are not turned into fake settings or nonfunctional install buttons.

The reproducible static index [ARDIA_DECLARATIONS.json](ARDIA_DECLARATIONS.json)
contains 123 command declarations, 158 settings declarations, 215 literal menu choices
and 74 screen source paths from reference revision c24296745b5c7460b8bf1494290a331716b34bf5.
It includes source files and line numbers. Counts are declarations, not distinct
features, and do not cover dynamically generated plugin/variant choices. Every
indexed entry remains explicitly unverified until its implementation and interaction
are checked. This inventory is not a claim that these features exist in Kyo.

| Area | Existing / changed in this batch | Still requires parity work |
| --- | --- | --- |
| Sidebar and tabs | Preserve current identity; close-slot width no longer changes on hover; footer buttons survive title updates | Drag preview polish, pin variants, rename/icon flows, all ordering and multi-selection cases |
| Application menu | New-window entry, compact grouping, Page/Library tools, Browser Layout, Settings and Help destinations | Ardia native platform rendering; Kyo keeps Page/Library submenus to retain existing tools |
| Browser Layout | Left/right/top tabs, address toolbar/sidebar, auto-hide, bookmarks bar | Distinct minimalism/compact-toolbar variants, fullscreen frame details |
| Settings navigation | Vertical label centering, measured 11px category glyphs; direct Shortcuts/About destinations; back/forward with branch truncation, keyboard navigation and remembered category | Exact eight-pane organization, section layouts, settings search/reveal |
| History | Exact-host filter; bulk selection, background opening, multiline link copy and confirmed removal; cancel preserves records | Complete Ardia page layout and real-engine bulk-removal validation |
| Bookmarks | Markdown copy; existing folders, editor, reordering, batch actions retained | Ardia page/header/dialog parity, native opening variants |
| Downloads | Existing native bridge; per-item context menu for open/reveal/pause/resume/cancel by status | Source-link copy, per-item removal, full Ardia row layout |
| Command bar | Immediate focus and direct URL submission; local command actions, shortcut hints, stale-query rejection and queued keyboard selection | Complete sections, matched transitions and placement variants |
| Themes | Existing color/material controls retained | Circular multi-stop picker, OKLab color/brightness behavior, direction dial, per-look draft/commit |
| Media | Existing real play/pause/track bridge retained | Artwork, scrubbing, expanded controls, session/source switching, dismissal |
| Profiles | Existing local profile manager and spaces retained | Ardia creation/editor/icon-picker sheets and all privacy/isolation flows |
| Page tools | Existing find, zoom, reader, PiP, captures and devtools retained in Page submenu | Site permission/security UI, reload menu, find layout, transient tool panels |
| Onboarding / Help | Functional Shortcuts/About destinations and release/issue links | Onboarding screens, local release-note screen, diagnostic report UI, tours |
| Automation | Existing source inventory only | Rules, link routing, local automation editor/test screen, non-hosted live folders |
| Split / Peek / small windows | Existing implementations retained | Resize/drop/preview/fullscreen interactions against the real engine |

Print remains disabled because the current adapter does not implement it. Release
Notes opens Kyo releases; Report a Problem opens the issue form without submitting
anything. No automatic updater is simulated. UI preview tests do not establish
runtime rendering parity or real-site compatibility.

Regenerate the declaration index:

```sh
python3 Shell/tools/inventory_ardia.py /path/to/ardia Shell/docs/ARDIA_DECLARATIONS.json
```

## Command/history validation (2026-11-28)

Reference flows examined directly: `state/omnibox/barActions.ts`, `runBar.ts`,
`state/history/historyMenus.ts` and settings-window navigation in the local Ardia
clone. Kyo implements these flows independently using its Rust state and QML UI.

- Rust: 112 core tests and one persistence test passed.
- Live QML: 41 Qt interaction checks passed, including immediate Enter, stale query
  responses, highlighted-tab activation, multiline clipboard effects, bulk history
  cancellation/removal and settings navigation branch truncation.
- Disposable X-server interaction flows passed in light and dark themes. Captures
  are in `output/kyo-command-history-verified-light` and
  `output/kyo-command-history-verified-dark` (local, ignored artifacts).
- Ladybird source merged through `06a293b6d9c`. This is source synchronization;
  the installed full browser was not rebuilt in this batch. Live previews use the
  newly built Rust core and lightweight Qt harness. Native history-store removal
  and native shortcut dispatch still require the next full-browser build/test.
  The adapter syntax check passed before that merge; repeating it afterward stops
  at the new upstream-generated `LibHTTP/Cookie/CookieCodecs.h`, which the old
  runtime build directory does not contain yet. No full-runtime build is claimed.

Bulk commands validate their complete input before effects; background opening is
bounded to 100 selected history URLs. Clipboard copy has a separate bounded URL
command, preserving the calculator-only validation of `copy_value`. Normal address
submission still navigates directly rather than treating unselected commands as URLs.
