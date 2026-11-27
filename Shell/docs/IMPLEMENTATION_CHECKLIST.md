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
- New Rust/Qt regression cases and an isolated reader integration test are written
  but have NOT been run against these additions.

## Remaining implementation work

- Bookmark drag/drop, undo and selection/batch operations; broader import sources.
- Peek and compact-window lifecycle/adoption, link routing policies (Air Traffic).
- Opener-aware tab families; multiselect and moves between windows.
- Nested tab groups, group looks and complete split composition persistence.
- Full session navigation history/recovery; beforeunload cancellation and rapid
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
