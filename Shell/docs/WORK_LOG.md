# Current implementation handoff

User requests a complete Kyo browser, Rust target language, Ardia/Yab macOS-inspired appearance and non-AI functions, isolated visual verification. User authorizes wholesale refactoring. Do not claim completion: the engine adapter is still uncompiled and advanced functions remain missing. No commits or pushes yet. Branch `codex/kyo-native-shell` in `/home/pg/kyo`.

## Verified work

- Independently written Rust state core + Qt Quick shell + C++ Ladybird adapter. See ARCHITECTURE.md and PARITY.md.
- 37 Rust tests pass: `Build/metadata-validation.log`; Clippy passes in `Build/metadata-native-build.log`. Added transactional rejection of engine metadata that would invalidate restored sessions.
- Ten process/IPC/persistence tests pass: `Build/folder-ipc-validation.log`.
- Three substantive Qt interaction scenarios pass (five QtTest entries including lifecycle): `Build/current-native-test.log`. Covers command input/selection/navigation, background updates preserving suggestions, folder rename, controls, layout switch, resize.
- Eight OpenGL captures in `output/kyo-final-shell-review`, isolated Xvfb with Mesa software rasterization. `render.log` records API 3 (OpenGL). Agent viewed command-bar and dark customization images without errors. Earlier screenshots used software renderer and some were stale due Qt disk cache; those are superseded.
- Resource URLs now include content hashes to prevent stale Qt QML caches after rebuilds. Fixed spurious worker timeout by beginning deadline when QProcess observes startup.
- Folder rename/delete UI, themed name field, local query/calculator, HTML/JSON bookmark import/export, restore preference and profile validation implemented. Engine adapter routes native actions but remains unverified.
- Updated Linux desktop/service/AppStream metadata to dev.kyo.Kyo and executable Kyo, copied existing icon artwork unchanged. Build-time packaging verification pending.
- Qt SVG plugin location now works automatically on split-prefix Qt installations (Nix). Verified without QT_PLUGIN_PATH in the four-scenario Qt suite, `Build/favicon-ui-validation.log`.

## Active engine build

Inspect OS processes before restarting; tools may lose sessions after interruptions. Do not start concurrent engine builds.

- Current log `Build/engine-build-4.log`; restarted after previous build fully exited.
- Nix-specific unwrapped pkg-config override is in ignored `Meta/CMake/vcpkg/user-variables.cmake`. autoconf-archive added to build environment. Persistent TMPDIR avoids disappearing shell temp directories.
- Local Rust 1.98 installed into `Build/rustup`; no global user toolchain changed.
- Current engine build uses six jobs. Do not add FIFO tokens manually again.
- Previous failure: gperf could not load libstdc++.so.6 during Fontconfig configuration. Current isolated environment has LD_LIBRARY_PATH pointing at GCC runtime and VCPKG_KEEP_ENV_VARS=LD_LIBRARY_PATH. Fontconfig completed. Build 4 also fixes libedit (ncurses; completed) and FFmpeg libdrm.pc lookup (configuration passed; now compiling).
- Dependencies ICU/OpenSSL/SPIR-V/Abseil/HarfBuzz/dav1d completed. Full engine/compiler stage still pending. Adapter will likely need further fixes once it compiles.

## Environment commands

Real Nix: `/nix/store/7vb637v8mqbycvmpwfl5q93ikr2xjpay-nix-2.34.8/bin/nix-shell -I nixpkgs=/nix/var/nix/profiles/per-user/root/channels/nixos`.
Native build: `nix-shell ... Shell/shell.nix --run 'export TMPDIR=/home/pg/kyo/Build/tmp; cmake --build Build/kyo-native -j 2'`.
Native test: `FONTCONFIG_FILE=/home/pg/kyo/Build/fonts.conf QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software Build/kyo-native/native/kyo-shell-test`.
For prior builds SVG plugin env was needed: `QT_PLUGIN_PATH=/nix/store/6j374v0xv72xjzjlg52dgy9xzyrqxi9y-qtsvg-6.11.0/lib/qt-6/plugins`. Latest code should locate it itself; verify without that variable.
OpenGL: `FONTCONFIG_FILE=... python3 Shell/tests/render.py Build/kyo-native/native/kyo-shell-preview output/<fresh-directory>`. No existing captures accepted. Shader path is Mesa software rasterization, not physical GPU certification.

## Remaining

Full engine compile, actual browsing/splits/beforeunload/downloads/privacy/storage tests in dedicated profile, real desktop/macOS material implementation and macOS packaging. Reader/Peek/element hiding/print/encrypted sync/extensions/password import not implemented; consult PARITY.md. Updating skeleton adapter or rendering preview does not establish those functions.

## Latest ongoing checks

- Favicon provider added: only bounded native raster images, numeric IDs, no site URLs/network; revisions stay outside Rust persistence. Tab/pinned UI uses it. Added a fourth Qt scenario for registration/removal, 128px maximum requests and external-path rejection. This latest scenario is pending execution after `Build/favicon-native-build.log` finishes. Native C++ files formatted with clang-format 21 (ignoring the root config's one newer SpaceInEmptyBraces option).
- Adapter now explicitly transfers focus to/from the chrome and coalesces title/loading updates per tab at 80ms. These adapter changes remain uncompiled against the engine.
- Current root build 3 has additional environmental failures: libedit requires ncurses; FFmpeg cannot find the system libdrm.pc with the unwrapped pkg-config. A single retry is queued in `Build/retry-engine.py` (PID 3800320), waiting for Ninja PID 3451514 to finish ANGLE. It adds ncurses/groff/bison/flex/libdrm, preserves GCC runtime and PKG_CONFIG_LIBDIR pointing to system libdrm. Next log: `Build/engine-build-4.log`, exit file `Build/engine-build-4.exit`. DO NOT launch another root build while it is queued or active.
- Next build targets browser + WebDriver (plus required helper processes) instead of all upstream unit-test executables; tests can be selected separately. Meta script maps user-facing Kyo to the internal ladybird CMake target.
- Long foreground Nix commands sometimes exited 143 during tool/session interruption. Latest native build uses detached Popen with explicit log; inspect processes before retry. Do not kill unrelated user processes.

## Most recent evidence

- `Build/favicon-ui-validation.log`: all four substantive native scenarios pass, plus setup/cleanup (six entries). No QT_PLUGIN_PATH set; SVG is decoded successfully. `output/kyo-favicon-review` captured eight scenes with OpenGL, no shell errors. Agent inspected spaces/folder capture.
- New folder drop zones allow dragging tabs onto folder headers. Fifth Qt scenario is in progress; `Build/folder-drag-validation.log` tests the actual mouse gesture. Test target lookup now uses the visual child tree for Repeater delegates (QObject ownership does not always mirror scene hierarchy). Latest native binary includes the changes; no rebuild needed unless fixes are made.
- Root build 4 has 7/10 previously remaining dependency jobs complete. SDL3, Skia and FFmpeg are compiling/configuring. Root engine/compiler stage still pending. No queued second build remains: Build/retry-engine.py is actively executing build 4. Do not start a duplicate.
- Once dependency stage finishes, root Qt configure may need qt6.qtpositioning added to Nix packages (Positioning is a required module in root dependency checks). Only react after inspecting actual configure result.

## Latest confirmed results and active processes

- `Build/all-current-native-tests.log`: five substantive Qt scenarios passed, plus setup/cleanup (seven entries). Dragging into a folder is now exercised with real QTest mouse events. Found and fixed threshold lag in drop coordinates; use the released pointer position rather than the drag handle's center. Separate regression proof: `Build/folder-drop-corrected.log`.
- Root dependency Ninja PID **3808542**, current log `Build/engine-build-4.log`. Libedit/FFmpeg completed; **8/10** previously outstanding dependency jobs complete. SDL3 and Skia remain. Skia was at ~300/882 files last inspected. No other root build is queued. Do not duplicate it.
- Preview now writes isolated startup stage timings into `startup.json` alongside captures; this preview-only instrumentation is building in `Build/timing-preview-build.log` (PID 4010998). Must run a fresh capture and inspect timings before making startup performance claims. Earlier aggregate native suites took up to 83 seconds under concurrent builds; do not hide that or equate worker IPC time with browser startup.
- Native build must run inside the Nix shell. A direct cmake invocation lacked NIX compiler include flags; re-running inside Shell/shell.nix succeeded.
- Reference snapshots: Ardia `65de1ce3687526df03e19e34e08b93a20d4d1b88`, Yab `25f8339a00a38a4fc5b2a6e018c267d5927911f7`. See each README and Yab docs/keyboard.md for remaining reader/Peek/hide/keychain/sync behavior. They depend on Chromium/WebKit; do not infer these capabilities for Ladybird.

## Latest continuation: compiled QML and root configure

- All engine dependencies (including Skia/SDL/FFmpeg) finished in build 4. Root configure stopped on Qt Positioning, added in build 5; then required GIO pkg-config discovery. Current detached build **6**, launched PID **4066331**, log `Build/engine-build-6.log`, script `Build/engine-stage6.py`. Added glib/pcre2/libffi/libpulseaudio/xorg.xcbutilwm/wayland/wayland-scanner and appended Nix PKG_CONFIG_PATH to PKG_CONFIG_LIBDIR. Check actual output; no root compile yet. Prior engine builds exited; no duplicate should exist.
- QML now uses qt_add_qml_module with compiled bytecode and static loader explicitly initialized through Q_INIT_RESOURCE(qmlcache_kyo_shell). Resource root changed to `/kyo/<digest>/KyoShell/`; icons/assets share the same root. URL digest prevents stale disk cache. Source-specific macros avoid rebuilding all C++ on resource changes.
- `Build/static-cache-native-tests.log`: five substantive scenarios pass with QML_DISABLE_DISK_CACHE=1 (seven QtTest entries). Latest OpenGL capture `output/kyo-static-cache-review`, startup sample ready325ms/constructor95ms/app20ms, intentional capture at1142ms. Still shell-only, not full-browser performance proof. Need visually inspect these latest captures if discussing their fidelity; preceding captures were viewed.
- Added shell nested Cargo workspace dependencies + Inter/Lucide license texts to root Meta/generate-licenses.py and CMake dependencies. Python syntax checked; full license generation still pending root build.
- Adapter bootstrap now preserves nondefault initial native URLs rather than discarding CLI/external navigations when Rust initializes. This code remains uncompiled/unverified. Native initial prepared-navigation/history/cookie behavior needs real tests.

## Active engine stage 8

Build 6/7 configure failed because Nix uses **PKG_CONFIG_PATH_FOR_TARGET**, rather than PKG_CONFIG_PATH, and glib needs propagated sysprof-capture metadata. Stage 8 uses the full target pkg-config path plus direct build inputs; currently root configure PID4073112 / pkgconf PID4073802 resolving GIO. Log `Build/engine-build-8.log`, launcher PID4072664. No other engine build active. Some lookups spend time in `__ext4_find_entry`; avoid repeated broad /nix/store scans.

The latest compiled-QML capture `output/kyo-static-cache-review/02-customization.png` was visually inspected; it renders correctly. All five Qt tests passed with disk cache disabled. Root license-generation edits have only syntax validation, full generation pending.

## Root stage 10 and license verification

- Root stages 8/9 needed explicit sysprof-capture-4 pkg-config directory; stage9 then passed GIO/Wayland/XCB. It failed because Qt Quick imported targets were confined to Shell's directory and parent install rules referenced Qt6::Quick. `find_package(Qt6 ... GLOBAL ...)` in Shell/CMakeLists promotes needed targets.
- **Current detached engine launcher PID4084216, CMake PID4084969**, script `Build/engine-stage10.py`, log `Build/engine-build-10.log`. No duplicate root build. All vcpkg dependencies done. Added glslang/vulkan-loader so native Wayland page surface can build. Configure is currently downloading verified FFmpeg headers for compatibility with system codec versions. Root compiler stage still pending.
- License collection against the actual shell Linux dependency graph succeeded: **73 linked crates, 36 distinct license texts** in `Build/shell-crate-licenses.txt`; metadata in `Build/shell-license-metadata.json`. This exercises the real generator's linked_third_party_crates + collect_crate_licenses functions. Complete root LICENSES generation still pending.
- Adapter destructor/close now restores split view parents before tab deletion; BrowserWindow explicitly deletes adapter early while widgets still exist. Uncompiled against engine, requires actual lifecycle tests.

## Engine compilation started

**Root configure finally passed. Active Ninja PID4088661**, build log `Build/engine-build-10.log`, detached launcher PID4084216 (`Build/engine-stage10.py`). Building **3042 steps**, target browser + WebDriver. All vcpkg dependencies complete; do not rebuild them or start another concurrent Ninja.

Important environment fixes now active: Qt GLOBAL imported targets in Shell; Nix PKG_CONFIG_PATH_FOR_TARGET plus explicit sysprof-capture directory; glslang/vulkan-loader for Wayland page surface. Root Rust1.98 remains local Build/rustup. Next required work: inspect compile failures, fix adapter, run actual browser in isolated display/temp profile; until then all tests are shell-only.

## Current root progress

Ninja4088661 is actually compiling `Build/release`, log `Build/engine-build-10.log`; passed ~129/3042 steps. Root cargo PID4091204 may download engine workspace dependencies. All other older stage processes finished. Do not interrupt root build or start another one. Native QML static-cache tests and license subset collection are done; remaining adapter compiler/lifecycle/actual web checks are still unverified.

## First root compiler failure and queued correction

At ~198/3042 steps root GCC -Werror=missing-declarations rejected Qt-generated qmltyperegistrations/cache-loader entry points. Added **source-specific** -Wno-missing-declarations only for those two generated cpp files in Shell/native/CMakeLists.txt; our code keeps strict warnings. ShellBackend.cpp and ShellView.cpp compiled under root flags before this failure.

Ninja4088661 is still waiting for its in-flight Cargo dependency build (cargo4091204) before exiting. **One retry queued: launcher4099534, `Build/engine-stage11.py` waits for Ninja4088661, then builds incrementally with the correction; next log `Build/engine-build-11.log`. Do not start another build.** Previous active log remains build10 until stage11 starts. Full adapter still not compiled/tested.

## Prepared real-browser test

Added `Shell/tests/browser_smoke.py`: uses the existing upstream real WebDriver helper, graphical capability false-headless, loopback HTTP fixture and disposable profile; checks redirect/title/back/forward/reload/localStorage/cookies/page click and actual viewport PNG. **Only Python syntax checked, not executed**, because full engine binary is unavailable. After build run `FONTCONFIG_FILE=... python3 Shell/tests/browser_smoke.py Build/release/bin/WebDriver output/<fresh-browser-test-dir>` in the engine environment (offscreen default, sandbox retained). This test does not prove split/private/download/shell gestures, explicitly recorded in output report.

Current build10 Ninja4088661 is waiting for in-flight root Cargo4091204 (~4min elapsed) before its known generated-Qt compiler failure exits; queued build11 launcher4099534 will apply the scoped warning correction. Do not start duplicates.

## Current state while Nix GC is active

- Root incremental Ninja **4117095** / CMake **4118895**, `Build/engine-build-11.log`. Reconfigure underway, IO waits in __ext4_find_entry. No extra root builds queued or running. Previous root build10 exited after libtextcodec Rust crate finished.
- Unrelated global process **4011154**, `/run/current-system/sw/bin/nix-store --gc`, has been running ~30min and saturates disk / holds Nix database busy. **Do not kill or modify it**; user is cleaning their environment. It is not a process started for this project.
- `Shell/engine-shell.nix` added to collect reproducible full-build packages and Nix target pkg-config environment; **evaluation is pending**, process4117049 waiting on busy Nix DB. Log `Build/engine-shell-evaluation.log`. Do not claim the environment file is validated yet. Current proven build uses Build/engine-stage11.py.
- Adapter Ctrl+K now clears address input and queries all tabs, matching shell behavior; remains uncompiled.
- All useful latest proof remains: Rust37, IPC10, five native Qt interaction scenarios, real OpenGL shell screenshots and measured compiled-QML startup. Actual engine tests remain unexecuted.

## Reproducible engine environment verified

`Shell/engine-shell.nix` evaluation and actual pkg-config discovery now passed. `Build/engine-shell-validation.log` records GIO2.88.1, gio-unix2.88.1, libdrm2.4.133, xcb-icccm0.4.2, sysprof50.0. It prepends pkg-config-unwrapped and exports target pkgconfig paths/GCC runtime for vcpkg. Rust1.98 still comes from root rust-toolchain.toml; current root build uses local Build/rustup. Shell/README documents the environment separately from runtime completion.

Current root Ninja4117095, log build11, passed ~54/2850 remaining steps. Both Qt-generated files that failed under root warnings now compile, plus generated QML components. No known new failure. GC freed substantial disk space (~112GB free last check); do not control global GC process.

## Build11 completed with link failure; current build12

User explicitly requested waiting without analysis/changes until build completes to save tokens. Waited ~85min silently. Full source compilation (including LadybirdAdapter) succeeded; final Kyo linking failed because Nix libproxy requires CURL_OPENSSL_4 symbol versions absent from vcpkg curl. This is a link compatibility issue, not a passed browser build.

Added linux-symbol-versions.patch to existing curl overlay: enables curl's standard versioned symbol exports on Linux shared builds. It should provide CURL_OPENSSL_4 for Nix Qt/libproxy while retaining patched curl. Incremental root **build12** launched PID18298, script Build/engine-stage12.py, log Build/engine-build-12.log, exit Build/engine-build-12.exit. No build11 running. Patch application/rebuild not yet verified. Keep user preference: wait silently until build terminates/errors; avoid further unrelated work.

## Post-build runtime fix

Build12 passed (exit0) with standard curl versioned symbols. User tried direct bin/Kyo and hit missing libatomic.so.1. Identified vcpkg libmimalloc-secure.so.2 as requester; patched this build artifact's RUNPATH with patchelf to GCC15 runtime `/nix/store/chqq8mpmpyfi9kgsngya71akv5xicn03-gcc-15.2.0-lib/lib`. ldd now reports no missing libraries for ALL ELF executables in bin/ and libexec/. This is a build-artifact runtime correction; future fresh vcpkg builds/packaging need equivalent runtime bundling. `Kyo --help` loader passes, output in Build/kyo-launch-help.log (system Fontconfig config warnings occurred). Actual engine/browser visual tests still pending. User prefers minimum token use.

## Ardia design and upstream synchronization checkpoint

The Linux browser compiled through build15 and the earlier graphical navigation/storage smoke run passed. This design iteration prioritizes typography, Ardia toolbar/sidebar measurements, uniform Lucide navigation, settings categories, resizable sidebar, menus and the new-tab search card. Fresh spaces use a 200px sidebar and muted rose palette. Existing profile settings are retained.

User requested regular commits, pulls and upstream runtime integration. Saved the shell in e97d112ac77, pulled origin/master (already current), configured the official Ladybird remote, and merged 31 commits through b91e4727095 in 2230b7034eb. Four merge conflicts were resolved while preserving Kyo branding and the newer helper executable layout. Startup-page and Nix-launch fixes are in 0899a49aa86. These commits were pushed to origin/codex/kyo-native-shell. The repository's stale GitHub credential helper was repaired locally using a GC-rooted gh installation and existing authentication; no credentials were committed.

Build16 recompiles the updated FFmpeg/runtime. Its completion must be checked before claiming the newest runtime works. The design preview now captures 16 scenes sequentially to avoid timers collapsing during lazy QML compilation. Color picker rendering was inspected and replaced with a theme-aware popup on Linux. New space icon controls and picker apply/cancel interaction verification are in progress; do not equate rendered previews with complete feature parity.

Design acceptance: all 16 captures passed in output/kyo-ardia-acceptance; eight current native Qt cases passed, including the new picker apply/cancel and space icon UI test. Added cached sleeping-tab favicon restoration to the adapter, with explicit PNG/dimension bounds, small batches and no persisted-history access in private windows. Full updated engine build and real-window check remain pending. Local Nix environment closure is GC-rooted under .git/kyo-tools/engine-environment to retain build/runtime dependencies.

Latest measured chrome checkpoint:17 captures with source-hash validation and10 Qt cases passed. Corrected190px sidebar,14px shared-hover traffic lights,21/56/92/127 toolbar centers, optically normalized navigation SVGs,41px pins/16px icons and34px tabs+3px gap. Address buttons now appear within the field on hover/focus; a failing click regression exposed and fixed parent-button interception. Actual content/split widget masks match page corner preference. Build16 remains compiling the merged runtime; build17 is queued to include final shell sources and cached favicon adapter changes. Do not report runtime build17 success until its exit file/log and real-window capture are checked.

Build16 and17 passed. Full-window OpenGL launch crashed; safe software Qt+CPU page painting passed actual-window capture with populated sidebar and local fixture. Repaired rebuilt libavutil's missing libdrm runtime dependency and added repeatable build-local fix_nix_runtime.py. The latest graphical smoke06 passed all five navigation/storage/input/screenshot groups. Launcher defaults restored to the verified software path; GPU chrome remains opt-in. User requested no analysis/poll churn during builds: wait using a terminal/background process and resume analysis only on completion or failure.

First-navigation follow-up: fresh profile originally still showed Welcome beneath Kyo; hiding it at Qt startup was insufficient because Hub already had the injected URL. Added KYO_NATIVE_SHELL private compile definition to LibWebView and omitted its welcome injection for the fork, while explicitly creating about:newtab for an empty startup list. Routed native location editor focus through Kyo, normalized new-tab title/favicon. Build24 and actual inline first-navigation test passed with one tab. Hover follow-up: removed obvious control hints, added themed KyoToolTip, switched click-prone icon controls to TabFocus and visualFocus styling;13 Qt cases passed including keyboard focus retention. No broad existing user profile data was changed.

## Media chrome and live preview — 2026-11-28

- Reviewed Ardia SidebarPlayer/playerMotion and Yab PlayerBand structure; implemented a compact Qt player above space controls with capability-gated transport actions. No GPL application source was copied.
- Tab volume control uses Ladybird audio indicators independently of close-tab control. Native Media Session updates are retained at the UI/Hub boundary and exposed through the shell adapter.
- Ctrl+Tab / Ctrl+Shift+Tab now select tabs directly through the existing switcher bindings. Plain Shift+Tab retains keyboard focus navigation.
- Command popup is sized to its contents instead of covering the viewport with a snapshot/scrim. The dark-to-transparent gradient respects reduced transparency. Other settings panels keep their backdrop behavior.
- Floating sidebar is nonmodal and does not request focus. Outside pointer dismissal preserves the page press; this native forwarding still requires real-browser regression coverage.
- Acrylic material keeps space color saturation; docked and floating sidebar derive their tint from the space palette.
- Added --live-qml and --media-preview to the lightweight preview; render.py verifies the file URL rather than an embedded resource hash in live mode.
- Validation: five Qt test results passed (three targeted cases plus setup/cleanup); 17 isolated OpenGL live-source captures passed without QML errors, output/kyo-media-validated. Adapter and HubConnection passed syntax-only compilation. Media preview uses fixture metadata, not real playback. No full runtime build or native-page/fullscreen end-to-end validation was performed for this batch; the installed browser executable still contains the prior UI.


### Ardia reference and stable chrome validation

- Added Rust-owned presentation catalog and transactional selected closed-tab restore
  (commit 4f0a35055c5; 103 Rust tests passed).
- Reconciled tab delegates by ID and cached group topology; metadata updates no longer
  rebuild the tab rows. Added open/recently closed overflow and its preference.
- Normalized settings typography, category icon tiles and neutral panel surfaces;
  corrected the project Fontconfig Arial fallback from FreeMono to Liberation Sans.
- Captured 43 OpenGL preview scenes in output/kyo-ardia-final-settings. These predate
  the final fontconfig/focus fixes; they are not final appearance proof.
- Ran Ardia itself in Xvfb with a disposable profile and captured its main UI in
  output/ardia-reference-live/04-inspected-chrome.png.
- Isolated UI tests exposed Escape closing the underlying bookmarks panel together
  with its menu; fixed the preview event routing to dismiss the top menu first.
- Full runtime was not rebuilt. Current scope remains Rust state + Qt Quick chrome,
  not an identical complete port. See ARDIA_INTERFACE_PORT.md for outstanding areas.

- A rapid Escape/reopen test exposed a deferred root-focus callback stealing focus
  from the new command field. Guarded it against newly opened panels and focused
  input at Loader completion as well as Popup opening. The targeted keyboard flow
  now passes (Build/ardia-focus-only.log), including direct URL submission without
  creating an intermediate blank tab.
- Reproducible isolated Qt runner is available at Shell/tests/ui_isolated.py.

- Final isolated Qt suite: 34 passed, 0 failed, 0 skipped; log
  Build/ardia-current-acceptance.log. The test now checks the active focus item,
  avoiding a previously closed Popup awaiting deferred deletion.
- Current OpenGL scene audit: 43 captures, no QML diagnostics, in
  output/kyo-ardia-verified-settings. Reviewed appearance/command/reference images;
  this is finite flow coverage, not exact whole-browser equivalence.

### Preserve Kyo sidebar identity; mature menus and functional flows

The user clarified that Kyo's current sidebar/tab organization and icons should
remain. Other screens/menus follow Ardia; no AI. No sidebar icon replacement or
player redesign was retained from the initial exploration of this batch.

Implemented:
- Vertically centered settings category labels with symmetric padding; reference
  11px category glyphs inside the existing 20px tiles.
- Stable footer records during tab metadata updates; reserved tab-close space so
  hover no longer changes the available title width.
- Extracted BrowserMenu with New Window, grouped Page/Library tools, checked Browser
  Layout options and Help/settings destinations. Kyo retains these extra tool groups;
  this is not a pixel-identical native Ardia menu.
- Styled Qt-generated submenu rows explicitly to prevent platform-black highlights
  and oversized arrows. Guarded a folder menu palette lookup during Repeater teardown.
- History More from This Site with exact host matching, a clear-filter control and
  Markdown link copy in history/bookmarks.
- Per-download menu routes supported open/reveal/pause/resume/cancel actions through
  the existing native bridge and disables actions according to status/capabilities.
- Source declaration index: 123 commands, 158 settings, 215 literal menu choices,
  74 screen paths. Counts are declarations, not completed features; see
  ARDIA_FUNCTIONAL_PARITY.md for scope and remaining work.

Evidence:
- Build/kyo-sidebar-menu-final.log: 36 Qt interaction tests passed, 0 failed, no QML
  diagnostics. New tests cover footer identity, stable hover geometry, exact-host
  filtering, direct settings destinations and category-label center geometry.
- output/kyo-preserved-sidebar-final: 43 current OpenGL captures, no QML diagnostics.
- output/kyo-menu-layout-verified: manually reviewed full-size/compact application
  menus and Browser Layout submenu; live clicks/typing/escape completed without
  QML errors or crashes. Navigation is reducer-only in this preview.
- Only lightweight chrome targets were built; no full runtime rebuild or claim of
  real-site/full-browser equivalence. The complete Ardia port remains unfinished.


### Rapid interaction / real-runtime regression pass

Measured synchronous persistence as a command-path bottleneck (300 sidebar toggles
about 4.8s). Added bounded background session writes with normal-shutdown flush,
state-only notification batching, per-frame IPC limits, coalesced viewport updates,
valid cached hidden-sidebar textures and duplicate native close-timer suppression.

Rapid popup teardown could dismiss a newly opened panel; fixed ownership checking.
The full native test then exposed a CommandBar suggestion accessing a destroyed
bar; fixed that binding and rebuilt the affected chrome. This was caught after the
standalone preview had passed, so native and preview evidence remain distinguished.

Rust tests: 103 + 1 session-writer test passed. Qt tests: 37 passed. Full Kyo and
WebContent/RequestServer/ImageDecoder/Compositor target build passed. The reproducible
native stress and persistence tests are in Shell/tests/rapid_chrome_flow.py and
session_burst.py. See RAPID_INTERACTION_VALIDATION.md for precise coverage/limits.
