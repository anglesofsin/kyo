# Reference parity ledger

AI functions are excluded. “Shell verified” means Rust state or isolated Qt UI evidence; it does not mean a fully working browser. The Linux engine adapter compiled and a limited graphical navigation/storage smoke run passed; this is not full feature parity.

| Area | Implemented locally | Remaining before completion |
|---|---|---|
| Window chrome | New Qt Quick shell, left traffic lights, minimal toolbar/sidebar; rendered offscreen | Real window control/drag/resize and macOS testing |
| Tabs | Rust create/close request/confirm, duplicate, pin, mute, reorder, reopen; bounded native raster icon provider tested | Engine lifecycle, beforeunload cancellation, real favicon events and suspension integration |
| Layout | Vertical/horizontal tabs, compact window; Qt interaction test and screenshots | Touchpad/keyboard full coverage, actual web viewport clipping |
| Spaces / folders | Rust transitions, per-space appearance, rename/remove folders and tested tab-to-folder drag | Real renderer interactions, persistence stress tests |
| Command bar | URL/search, local tab/history/bookmark search, bounded calculator | Native focus from page, IME and keyboard navigation regression suite |
| Appearance | Light/dark/system, gradients, density, dimensions, corners; visual review | Full platform accessibility signals and native engine dialogs |
| Materials | In-window GPU blur/saturation, grain and rim; software fallback rendered | Broader GPU coverage, actual desktop backdrop blur, macOS liquid glass |
| Session | Atomic Rust persistence, private permissions, lock, restore preference; process tests | Engine navigation history, multiple-window recovery, lazy tab integration |
| Split | Rust 2–3 pane state and native QSplitter adapter | Focus, resize, teardown, renderer recovery coverage |
| Privacy | Private worker never reads/writes session/history; process tests | Full engine cookie/storage isolation tests, UI history integration |
| Security | Typed allowlisted IPC, URL rules, bounded messages, plain title text | Full engine sandbox/TLS/permissions regressions and security review |
| Blocking | Existing Ladybird blocking capabilities remain accessible through engine settings | Real request blocking tests, element picker and custom cosmetic rules |
| Downloads | Adapter opens existing engine downloads UI | Progress, cancel/resume and actual file operations test |
| Bookmarks | Rust storage, JSON and standard HTML import, JSON/HTML export adapter | Actual file-picker test, native bookmark-store synchronization, folder-preserving import |
| Profiles | Separate Kyo profile roots and native `--profile` launch adapter | Cookie/storage isolation end to end and profile picker UX |
| Advanced | Adapter actions for PiP, screenshot, full screenshot, zoom, DevTools | Engine tests; reader, Peek, element hiding and print not implemented |
| Imports | Exported bookmark files | History, passwords, browser databases, Arc spaces/themes import |
| Sync | Not implemented | Protocol, encryption/key storage, conflict resolution and interoperability |
| Extensions | Not implemented | Ladybird extension runtime; Chromium compatibility cannot be assumed |
| Updates | Upstream update feeds disabled for fork | Signed releases, rollback, update infrastructure and packaging tests |
| Platforms | Linux isolated shell build/test | Broader Linux browser tests, macOS build/test, portable distributions |

The native adapter routes shared browser shortcuts through Rust before the older QAction shortcuts consume them. This must be validated in the fully built browser.
