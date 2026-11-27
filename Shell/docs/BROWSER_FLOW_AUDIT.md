# Ardia browser flow comparison

Reference inspected directly: Ardia checkout `65de1ce`. AI features excluded.

| Reference source | Behaviour used in Kyo |
| --- | --- |
| `apps/browser/src/state/tabs/openers.ts` | Prefer an awake, recently used surviving tab when closing; break equal timestamps with the nearest neighbour. Ardia has additional opener/family rules not yet represented in Kyo. |
| `apps/browser/src/state/tabs/tabs.ts` | Separate close intent from native acknowledgement; preserve one usable home. Kyo's single-home policy is a user requirement, not an assertion that Ardia always deduplicates new tabs. |
| `apps/browser/src/state/bookmarks/actions.ts` | Open in the current/new/background tab; background opening preserves focus. Kyo supports middle click and the row menu; modifier combinations, windows and splits are not fully matched. |
| `apps/browser/src/components/pages/HistoryRow.tsx`, `BookmarkRow.tsx`, `tokens.ts` | Compact rows (38 px history, 36 px bookmarks), secondary host labels, hover actions and contextual removal/editing. Kyo uses a flat collection; Ardia's day grouping and bookmark tree remain absent. |
| `apps/browser/src/components/ui/motion.ts` | Fast feedback around 100 ms; Kyo uses 90–100 ms hovers, 100/80 ms menu fades and a 100 ms panel entrance. Reduced-motion disables these transitions. |

## Changes verified in this batch

- Command-bar Go uses the highlighted suggestion, matching Enter.
- Navigation replaces the previous title immediately, so a bookmark saved before
  page metadata arrives cannot inherit the old page's title.
- Bookmark title/address editing validates URLs transactionally and strips control
  characters. History rows can be removed individually in both Rust and Ladybird
  stores; private windows never request deletion from the shared engine store.
- Collection menus offer current, foreground and background opening. Middle click
  keeps the collection open and does not steal the active tab.
- Menu/button/action hovers and fades respect the per-space reduced-motion option.

## Evidence and limits

Final engine build: `Build/engine-build-32.exit` = 0, against upstream `4dee9bc5944`.
After validation, 15 newer Ladybird commits through `1b1ae77441f` were merged
into master in `d59cc5b38fa`; that source update has not yet been rebuilt/tested.
Rust: 48 tests, Clippy with `-D warnings`; IPC: separate process suite.
Qt: `Build/flow-review-ui-interactions.log`, 16 passing QtTest cases including
setup/cleanup. This includes pointer movement over at least 30 visible controls
across the five settings categories, individual window-control hovers, collection
menus/editor/removal, background opening, command suggestions and folder dragging.

OpenGL shell captures: `output/kyo-flow-review-ui/validation.json`, 17 scenes with
a source-derived resource hash. Editor capture:
`output/kyo-flow-audit/bookmark-editor.png`.
Real-browser input: `output/kyo-browser-flows-final/result.json`, 12 checks covering
page buttons/links, back/forward, bookmarking, background opening and bursts of
new/close shortcuts. These run on disposable Xvfb/profile with CPU page painting
and software chrome. They do not use the user's desktop.

The native page is black in the isolated Xvfb capture when OpenGL chrome is used;
software chrome renders the fixture correctly. This remains an unresolved mixed
rendering-path issue, not proof that GPU browsing is validated. The experimental
first-frame gate was removed after visual checks; the navigation flash is not
claimed fixed. No extra per-frame notification interest remains.

This is a bounded audit, not full Ardia parity or a guarantee of no crashes.
Remaining coverage includes beforeunload cancellation, IME, file/permission/TLS
native dialogs, downloads, multiwindow recovery, opener-aware closing, bookmark
folders/reordering and broad GPU/platform checks. See PARITY.md for other gaps.

## Subsequent shell checkpoints

- `3286c51db26`: new-tab placement (top, bottom, next to current), with
  background-focus and single-home regression coverage.
- `a21c4b9f2b5`: pinned home addresses and return/update commands, reopen policy,
  selectable close successor and close-other/after actions using native close
  requests. 52 Rust tests and 16 Qt cases passed; preview captures in
  `output/kyo-pins-ui`. These shell changes are not in the last built full browser.

Implemented next: compact Ctrl+Tab switcher with modifier-release commit and Escape
cancellation; full address and persistent address buttons; history-suggestion
privacy preference; command-bar new-tab preference. Also day sections, timed
history deletion, collection link copying, and bookmark-all in the current space.

Validation: 58 Rust tests, strict Clippy, 18 QtTest cases and 17 OpenGL shell
captures in `output/kyo-collections-ui`; native build 34 passed against Ladybird
`f6c1af9e2bc`. Ten IPC cases passed. Native flow evidence:
`output/kyo-collections-switcher-browser/result.json` (14 checks). An earlier
run failed the rapid-close settling assertion; subsequent runs passed, so that
intermittent timing/lifecycle case remains open rather than being declared fixed.
No motor replacement or new rendering engine is introduced.

## Custom search checkpoint

The Rust shell now validates up to 32 custom engines (name, keyword and web URL
with one `{query}` placeholder). Default-engine selection and `@keyword query`
are supported. Direct URLs retain the existing scheme policy; search text is
encoded before substitution. The settings page supports add/update/remove and
removing the default custom engine resets the default to DuckDuckGo.

61 Rust tests and strict Clippy passed. The isolated Qt suite passed 19 cases,
including adding an engine through the settings controls and resolving a query;
17 OpenGL chrome captures passed in `output/kyo-custom-search-ui`. The settings
screenshot was inspected at `output/kyo-custom-search/settings.png`.
These search changes are preview-validated and are not yet compiled into the
full browser executable. Build 34 remains the last validated full runtime.
