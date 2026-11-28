# Kyo implementation checkpoints

Ladybird remains the only page engine. AI, Chromium/WebKit switching, Chromium
extension compatibility, DRM and proprietary/cloud platform services are excluded.
The user requested that compilation and graphical execution wait until the full
implementation pass is complete. Do not describe source additions below as tested.

## Current source additions, awaiting final compilation and execution

- Bookmark folders/subfolders: create, rename, move, cycle/depth validation;
  deletion reparents children instead of destroying bookmarks.
- Move/reorder bookmarks; add the current page directly to a chosen folder.
- Browse folders and breadcrumbs; move menu; global library search.
- Open a folder and descendants in tabs: first foreground, rest background;
  confirmation above 15 distinct URLs; transactional tab-limit checks.
- Preserve bookmark hierarchy in JSON, Netscape HTML and configuration backups;
  remap all imported/restored identifiers; support legacy flat exports/backups.
- Bookmarks bar: never/new-tab/always, horizontal scrolling, background middle
  click, folder navigation and a hide action. Viewport geometry reserves its space.
- Reader: bundled Mozilla Readability 0.6.0 (Apache-2.0), independent Kyo controller,
  document-preserving overlay, sanitized content, web-only link/image URLs,
  Escape restoration, font/size settings and configurable Ctrl+Alt+R.
- Downloads: browser-chrome model backed by Ladybird RemoteDownloads, throttled
  updates, session/private checks, string IDs, progress, pause/resume/cancel,
  open/reveal and pruning finished entries. No arbitrary path execution bridge.
- Sidebar left/right with mirrored material sampling, viewport/drag/resize geometry,
  left-positioned window controls and narrow-toolbar fallback. New-tab button can
  be placed above or below the tab list using one shared component.
- Custom new-tab URL with web-only validation; command-bar placement at the
  address field or centered, with bounded positioning in compact windows.
- Sidebar text sizing/contrast, active-tab highlight intensity, unloaded-tab fade
  and sleeping-tab strike-through, preserving the existing default appearance.
- Local suggestions opt into compact responses: no session clone, state snapshot,
  shortcut catalog or persistence for each keystroke; legacy clients keep the
  original reply format. The chrome preserves omitted state/catalog fields.
- Bookmark undo is bounded to memory and excluded from sessions/backups.
- Explicit bookmark selection with select-all, transactional batch move/removal,
  stale-selection rejection and folder move menus that disable descendant targets.
- Explicit identity handoff when Ladybird replaces a discarded Qt tab. Presence
  acknowledgements preserve the Rust ID; manual sleep uses the engine's discard
  blockers and waits for acknowledgement, rather than deleting a tab.
- Repeated shell close requests no longer escalate an outstanding native
  beforeunload decision into a forced close. Native confirmation/cancellation
  still determines removal; final dialog/cancellation tests remain required.
- Native background-tab adoption preserves focus and distinguishes real blank
  documents from Kyo home. Background links in next-to-current mode retain
  opening order, opener identity and folder placement without splitting panes.
- Shared neutral chrome colors across menus, actions, fields, combo boxes and
  tooltips; settings actions reuse the shared button. Switch motion respects
  reduced-motion settings and keyboard focus is distinct from pointer focus.
- Native page adoption now correlates each worker acknowledgement to a unique
  token instead of choosing the first pending widget. Pages closed before the
  reply are removed from the model rather than recreated; rejected adoptions
  notify the bridge with the same token and use normal protected native close.
- Static QML audit corrected a final-property naming conflict, the settings
  snapshot/state collision, unsupported date-format enum and parent-chain
  references in window controls, bookmarks, folders and appearance choices.
- New Rust/Qt regression cases and an isolated reader integration test are written
  but have NOT been run against these additions.

## Remaining implementation work

- Broader bookmark import sources and final drag/drop/batch-undo usability coverage.
- Validate compact Peek lifecycle/promotion; broader Ardia routing policies (source apps/profiles/groups).
- Broader opener policies (pinned-family grouping, explicit opener supplied by
  the page engine), moves between windows; validate new tab multiselect/batch controls.
- Validate saved split compositions/proportions and nested groups/colors across native lifecycles.
- Validate engine-backed navigation history recovery; beforeunload cancellation and rapid
  close queues; investigate the previously intermittent native-close assertion.
- Native rendering/OpenGL mixed-path issue and navigation flash.
- Consolidated page/site/context menus and recovery/permission dialogs.
- Reader availability/status reporting and broader article/site coverage.
- Actual download transfer/pause/resume/private-session integration coverage.
- Memory/battery policies, exceptions and measured UI/persistence latency.
- Broader accessibility/IME/scale/platform coverage and visual comparisons.
- Final compile, Rust/IPC/Qt checks, isolated graphical flows and screenshot review.

## Verification rules

Use source inspection and formatting/syntax checks during this pass. Do not run
CMake, Cargo build/check/test, Qt tests or rebuild the engine until the compilation
checkpoint requested by the user. Historical passing tests in other audit documents
are historical evidence only; they do not validate this current checkout.

## Latest source-only verification

The Qt 6.11 qmllint analyzer processed all 33 QML sources using the installed
module import path: no reported errors, missing-property or property-override
warnings. Unqualified-access (1,238) and unused-import (2) warnings remain;
this is not a clean lint result or a runtime/visual pass. Rust sources were
formatted/parsed with the installed rustfmt and Python test sources parsed
with ast.parse. git diff --check passed. No compilation or tests executed.

## Arc-style sidebar revision

Source references inspected: Yab Sources/Fast/KeptViews.swift (plain Clear text
beside an interrupted divider), Side.swift (space heading/menu), and Ardia
components/sidebar/Sidebar.tsx (separate footer/dots/downloads composition).
This revision follows the supplied Arc screenshot rather than claiming identical
footer layouts across both references.

- Footer contains only a home/library menu, centered space icons and add-space;
  overflowing spaces scroll horizontally and keep the active icon in view.
- Downloads, history, bookmarks, appearance/settings and browser menu moved into
  the home menu. Space heading and right-click space icons open space actions.
- Space heading sits above the interrupted divider and background-free Clear.
- Clear requests protected native closure of all unpinned pages in the current
  space, preserving pinned pages and other spaces. It does not force beforeunload.
- New-tab placement defaults to the top; explicit saved placement remains honored.
- Hidden-sidebar mode reserves no address/tab strip, uses a six-pixel reveal edge
  and opens a rounded independent Qt Quick popup window over native page content.
- Floating sidebar includes navigation/address controls even when the docked
  toolbar is separate. Menu tracking prevents hover dismissal during menu use.
- Window popup compositing, transitions, platform behavior and screenshots remain
  unvalidated until the final compilation. Tinted translucency is not evidence of
  real backdrop blur on every compositor.
- Added native-content geometry/reveal and Clear regression sources, updated the
  settings shortcut and footer focus test; none executed in this revision.

## Maturation pass: source additions awaiting execution

- Local host-to-space routing: canonical hostnames, optional subdomains, longest
  matching domain wins, domain-boundary checks, enable/disable/removal, settings
  controls and backup remapping. New pages route; ongoing navigation stays put.
  This does not yet implement all Ardia source-app/profile/group routing policies.
- Nested tab groups with parent/cycle/depth/same-space validation, automatic
  ancestor expansion on selection, safe parent removal, group tint choices and
  backup remapping. Sidebar displays hierarchy without recursively creating items.
- Ctrl/Command-click, Shift range and keyboard Space select tabs; batch close,
  sleep and space moves validate selections transactionally. Close waits for the
  native engine; sleep skips protected/active/pinned/loading/split pages.
- Bookmark drag/reorder and folder drops with autoscroll; deletion undo now restores
  a whole batch in prior order, bounded to 20 operations/10,000 records in memory.
- Full session validation now also validates bookmark hierarchy (previously only
  checked during collection mutations). Corrected submenu visibility bindings
  which could inadvertently open menus instead of hiding their menu entries.
- Rust regression sources added for routes, backups, group cycles, stale tab
  batches and whole-batch undo. Compilation, execution and visual verification
  remain pending; no claim that these sources are functionally validated.

## Session and split maturation: source pending final validation

- Saved split compositions (up to 128 groups of 2–3 pages) retain orientation and
  pane proportions. Selecting a member restores its composition; new foreground
  tabs leave the split without deleting its saved group. Closing/moving panes
  reconciles membership; explicit unsplit removes the saved composition.
- Split resize events are coalesced and carry pane identities. Stale resize
  acknowledgements cannot overwrite a different composition. Native startup now
  restores the active split; splitter handles use neutral hover styling.
- Home cannot be used as a native split pane: it is a QML surface rather than a
  Ladybird page. Split menus disable that invalid action rather than showing an
  engine new-tab page inside a pane.
- Native transfers hand off shell identity and imported pinned/muted/home flags,
  disconnect the old adapter and forget the source record without native closure
  or a spurious recently-closed entry. Added Move to new window using Ladybird's
  existing live-view move operation; private/non-private crossing remains blocked.
- Shell tab records retain string engine-session references. Loaded/reopened tabs
  attempt Ladybird's existing navigation snapshot restoration, checking the
  current snapshot URL against the shell URL and falling back to a URL load.
  No page history snapshots or secrets are copied into settings backups.
- New page records start as loading; title-only updates no longer recreate
  deliberately cleared history. Unchanged metadata/session/presence messages skip
  redundant filesystem saves. This is source optimization, not measured latency.
- Regression sources cover split recovery/stale sizes, source transfer forgetting
  and history-clearing semantics. Runtime, crash recovery, transfer, beforeunload,
  frame histories and platform compositing still need final build/test execution.

## Compact preview and keep-awake policies: source pending execution

- Added a web-only Peek command, available from native link context menus, tab
  menus and history/bookmark entries. It opens a compact themed Ladybird tool
  window with close/back/forward/open-in-tab controls and floating sidebar access.
- One preview window is reused per source window. It retains the source privacy
  mode and space appearance. Promotion moves the live native tab into the source
  window; missing-source recovery keeps it as an independent window instead.
- Preview Rust session/lock/own temporary files are removed only after its worker
  has stopped. Normal browsing history remains subject to Ladybird's profile
  policy. This is a separate native window, not Ardia's inline Peek overlay.
- Keep-awake hostname exceptions are canonical, bounded, backed up and removable
  in settings. Both manual sleep and native automatic discard honor exceptions;
  existing Ladybird audio/form/capture/pinned/current-page blockers remain intact.
- Added source regressions for web-only preview, temporary session cleanup and
  keep-awake restoration. Source validation does not establish native popup
  focus, promotion, beforeunload, compositor behavior or cleanup timing in use.

Still not completed: final compilation/test execution and visual comparisons;
OpenGL/navigation-flash investigation; battery-specific policies and measured
performance; full Ardia rule conditions and recovery/permission-dialog polish;
broader import sources, reader availability integration and site coverage.

## Reader keyboard/lifecycle maturation (source only)

Reader now declares a modal dialog role, names all controls, wraps Tab/Shift+Tab
inside its own interactive content and restores the exact original body inert
state. Close is idempotent; pagehide or removal of the reader host disconnects
listeners and restores the document rather than leaving the page inert. Text
sizes use the same bounded scale as settings, with disabled end controls. Article
direction/language and estimated reading time are retained. JavaScript controller
syntax was parsed with Node's Function constructor, not run in a page; Python
reader integration-test source was parsed with ast.parse, not executed. Added
focus-wrap/accessibility checks await the final build. Rendering/OpenGL and
navigation-flash issues are still open and are not claimed fixed by this work.

## Native close, viewport and import maturation (source awaiting execution)

- Shell close requests now run in a deduplicated native queue. The next request
  starts after native removal; rejecting beforeunload clears the remaining queue.
  No polling timer or repeated request can force an unanswered prompt. Transfers
  also remove the departing identity from the close queue.
- Viewport publication clamps dimensions, suppresses identical events and replays
  the latest geometry when native content attaches. Geometry and visibility are
  changed only when required. This addresses startup ordering/redundant layout;
  it does not establish a fix for the mixed OpenGL/native rendering issue.
- Combo-box popup lifecycle now participates in floating-sidebar menu tracking.
- Explicit Chromium Bookmarks files and Firefox uncompressed JSON bookmark
  backups can be imported with folder hierarchy. Imports are bounded, web-only,
  skip bookmarklets, remap IDs and enter the transactional collection reducer.
  HTML exports and native Kyo JSON remain supported; compressed Firefox backups
  and direct profile/database import are not implemented.
- Added viewport replay/deduplication and Chromium/Firefox import regression
  sources. Native cancellation, queue ordering, import UX and rendering still
  require compilation and isolated test execution.

## Energy policy, visible errors and Hub compatibility pass

- Added off/always/on-battery energy policy. Active saving caps the configured
  inactivity discard delay at 15 minutes; Never and keep-awake/native blockers
  remain respected. Linux reads power-supply status at most once per 30 seconds;
  other/unreadable platforms report unknown and do not assume battery power.
  This is idle-memory policy, not frame-rate throttling or measured battery gains.
- Operation errors now use a neutral, accessible popup window above native page
  content, rather than a rectangle that could be hidden behind the native view.
- Found and corrected new features calling old pre-Hub APIs: reader execution and
  manual discard now pass through explicit RemoteView/Hub operations, supporting
  both Hub process configurations. Discard eligibility is checked by the Hub.
- Fixed reader sources are bundled into the Hub at build time. Its reader command
  accepts only validated font/size/language/dark options, not JavaScript source.
  Removed duplicate JS payload from Qt resources; license/notice remain bundled.
- Added energy-policy regression source. QML source analysis (35 files) reports
  unqualified-access/unused-import warnings; it is not a runtime validation.
  The new generated header/IPC/C++ paths have not been compiled yet.

## Native composition isolation (unverified source fix)

Page and split containers now use separate native child surfaces with
WA_DontCreateNativeAncestors and WA_NativeWindow, so Qt Quick's RHI-backed
chrome texture does not share the page container's QWidget backing store.
This targets the observed mixed OpenGL/raster/native presentation failure.
It does not constitute evidence that the black-page or navigation flash issue
is resolved: GPU/software, X11/Wayland, popup stacking, masks and split reparenting
must be exercised in the final graphical build. The source geometry regression
now checks the native-container attributes; it has not been executed.

## Sidebar, command flow, panels and theme revision

- Footer constrained to 30px; tab scroll area takes remaining height. Home now
  navigates home instead of presenting a library action menu; browser actions
  remain in the main menu and sidebar context menu, following Ardia's context
  menu entry pattern rather than claiming both reference apps share one layout.
- Removed per-row creation fade, which replayed whenever JS array models rebuilt.
  Short button press, menu/combobox, settings-section and panel motion honors
  reduced-motion settings. No page viewport geometry is animated.
- Native panels use an independent popup with a composed chrome/page snapshot
  background, avoiding black translucent windows without an X11 compositor.
- Ctrl+T/New tab opens a focused command panel without allocating an empty tab.
  Submission creates one page; Ctrl+L edits the current page. Both Enter paths
  now respect this distinction. Snapshot cover bridges new-page first painting.
- Native blocker settings expose built-in list toggles, updates, per-site switch,
  resource count and bounded custom rules. Ladybird's Rust adblock engine remains
  the engine: this is NOT integration of the uBlock Origin extension.
- Removed settings footer Kyo label. Added solid/gradient stop controls, reverse
  colors and horizontal/vertical gradient preference; fixed color picker motion
  ownership and native popup placement. Full Arc/Ardia/Yab feature parity is not
  established by these incremental theme controls.
- Full Kyo builds and targeted Qt geometry/settings/traffic-light tests passed.
  CPU/software Xvfb real-browser flows passed in output/kyo-theme-navigation-final:
  typing immediately after Ctrl+L/Ctrl+T, same-window navigation and exactly one
  additional tab on submission. Screenshots inspected for footer, settings and
  command backgrounds. New-tab cover shows prior content while awaiting painting;
  GPU/Wayland transition behavior and performance gains are not established.
