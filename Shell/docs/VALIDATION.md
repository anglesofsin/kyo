# Validation evidence

Evidence below distinguishes isolated shell rendering from a real engine smoke run. Advanced engine behavior and macOS validation remain incomplete.

- Rust: 37 tests passed. Evidence: `Build/metadata-validation.log`. Clippy with `-D warnings` passed in `Build/metadata-native-build.log`.
- Real Rust process: ten IPC/persistence tests passed. Evidence: `Build/metadata-ipc-validation.log`.
- Native Qt: five interaction scenarios passed (command-bar typing, bounded keyboard selection and background metadata; folder rename dialog; bounded local raster icon provider; actual tab-to-folder mouse drag; new tab/customization/horizontal and vertical layout/resize), plus setup and cleanup. Evidence: `Build/static-cache-native-tests.log`. The command-bar test caught and verified the fix for stale QML disk caches.
- Actual Qt OpenGL captures: `output/kyo-static-cache-review`. New tab, light/dark customization, command bar, spaces, horizontal tabs and compact window were rendered. The agent visually inspected the latest spaces/folder capture, the preceding updated command bar and dark customization captures, plus earlier new-tab/horizontal/compact captures. `render.log` records scene-graph API 3 (OpenGL), using Mesa software rasterization on an isolated Xvfb display. The script rejects Qt application errors and fallback rendering. They are not engine or website screenshots.
- IPC timing: 201 tabs, 100 local suggestion requests, median 0.887 ms and p95 1.320 ms. Includes Rust IPC, serialization and Python parsing; excludes rendering and engine. Evidence: `Build/core-benchmark.json`.
- `git diff --check` passed on tracked changes.

## Real engine evidence

The complete Linux browser and WebDriver build passed (`Build/engine-build-14.log`). A graphical, disposable-profile smoke run passed redirect/navigation/back/forward/reload, DOM click/title, localStorage, cookies and screenshot checks (`Build/engine-smoke-05.log`, `output/kyo-engine-smoke-05/result.json`). This does not validate all browser features or the later visual changes.

The local Nix runtime needed GCC libatomic and FFmpeg libdrm RUNPATH repairs. `Shell/run-kyo` defaults to CPU painting to avoid the observed Vulkan initialization failure and supplies a compatible local Fontconfig configuration. Fresh installation and portable packaging remain unverified.

## Required next checks

1. Visually review each updated shell state and rebuild the real Kyo executable.
2. Exercise close cancellation, session restart, pins/mute, suspension, split focus/teardown, downloads and permission prompts.
3. Verify native profile storage isolation and private browsing end to end.
4. Audit additional reference features against PARITY.md; many advanced features remain outstanding.
5. Validate packaging and macOS on an actual supported macOS environment.

## Isolated startup measurement

`output/kyo-static-cache-review/startup.json` records one sample with disk QML caching disabled: application setup 20 ms, shell constructor 95 ms, ready 325 ms. First capture at 1142 ms includes the intentional 800 ms capture delay. These are shell-only, single-sample measurements under concurrent builds, not browser startup or page-load benchmarks. QML bytecode is compiled during the build and its static cache loader is explicitly retained.

## Ardia design iteration

Seven Qt test cases passed after the typography, settings, navigation, menu and layout changes (`Build/design-ui-final.log`). Fourteen scenes rendered through Mesa OpenGL on an isolated Xvfb display (`output/kyo-ardia-final`). The menu width was increased after review to avoid truncating text beside keyboard hints. A richer shell session independently demonstrates pins and several tabs (`output/kyo-ardia-review2-rich`).

The runtime was subsequently merged through upstream `b91e4727095`. Its rebuild and fresh real-window capture are tracked separately; the older smoke run is not evidence for this newer runtime.

## Current design acceptance checkpoint

Sixteen isolated OpenGL captures passed (`output/kyo-ardia-acceptance`). The current new-tab card, space icon settings and integrated color popup were inspected visually, including compact settings. Eight Qt test cases passed (`Build/design-acceptance-interactions.log`), including actual keyboard hex entry, mouse confirmation, cancel preserving the previous color and mouse selection of a space icon. The new allowlisted icon command and first-run browser URLs each passed a targeted Rust regression test (`Build/space-icons-test.log`, `Build/design-internal-pages-test.log`). These checks do not validate the newer full engine runtime.

Cached favicon restoration for sleeping tabs now reads bounded PNG data from native history in small UI batches, without page loads or network requests; private windows skip the persisted cache. Its engine compilation and runtime verification remain pending.

## Measured chrome and address actions

`output/kyo-ardia-final-check/validation.json` records17 OpenGL scenes and the SHA-derived resource matching the current QML sources. New-tab and shared traffic-light hover captures were inspected after changing fresh sidebar width to190px, lights to14px, navigation optical bounds/centers, pins41px and tabs34px+3px. Ten native cases passed (`Build/design-final-check-interactions.log`), including real clicks to add/remove bookmarks and open the menu/command field, cached favicon display for a sleeping tab and native rounded viewport masks. The nested address buttons initially failed; separating the address control's input area corrected the click interception.

## Updated runtime verified

Both full build16 and incremental build17 completed successfully (exit0). Build17 includes the latest measured chrome, native rounded masks and cached favicon adapter. The rebuilt FFmpeg required restoring libdrm RUNPATH on its actual requester, libavutil; `Shell/tests/fix_nix_runtime.py` makes the build-artifact repair repeatable using generated runtime paths, without forwarding loader variables to sandboxed helpers.

The real updated browser stayed alive and rendered a loopback fixture with three pins and multiple tabs (`output/kyo-ardia-runtime-verified/window.png`). The capture used a disposable profile and Xvfb. Its script deliberately terminates the browser process group after capture; worker-exit messages from teardown are not a successful graceful-shutdown test.

Current graphical smoke passed redirect/navigation/back/forward/reload, localStorage/cookie, DOM click/title and viewport screenshot (`Build/engine-smoke-06.log`, `output/kyo-engine-smoke-06/result.json`). Full-browser Qt OpenGL crashed with signal11 in this environment; the launcher now defaults to software Qt rendering plus CPU page painting. Standalone Qt OpenGL evidence does not establish full-browser GPU stability. Native macOS materials and full reference feature parity remain incomplete.

## Rendering and controls correction

The prior full-browser OpenGL crash is fixed: WindowScreenObserver no longer dereferences a destroyed QWindow when Qt recreates the native surface. Builds18,19and20 passed. OpenGL real-window checks passed twice (`Build/render-fixed.log`, `Build/review-real.log`); the launcher enables OpenGL chrome by default, with an explicit software fallback. Vulkan web-page painting is separate and remains opt-in.

The current review passed40 Rust tests,12 Qt interaction cases and17 source-hash-validated OpenGL scenes (`Build/review-core-tests.log`, `Build/review-final-ui-interactions.log`, `output/kyo-review-final-ui`). Individual window-control hover and native popup window creation have regression coverage. Appearance file-dialog round trips and wider platform coverage remain pending; see REVIEW.md.

## First navigation and hover cleanup

Build24 passed. A fresh real-browser profile was opened under Xvfb with OpenGL chrome. The test clicked the inline new-tab search field, typed a loopback address and pressed Return. It observed exactly one tab, the expected document URL/title and no welcome page (`Build/first-search-final.log`, `output/kyo-first-search-final/result.json`). Initial and first-navigation screenshots were inspected. The initial tab now has the Kyo new-tab title and neutral favicon, without Ladybird welcome content. The older Ctrl+L test passed before the final startup fix and is not used as proof for the final inline flow.

The Ladybird welcome injection is omitted only when building the Kyo shell; an empty startup URL list explicitly gets about:newtab. Qt startup URL handling also drops welcome, and native location-editor focus routes into the Kyo field. Engine metadata cannot replace the Kyo new-tab title/favicon with Ladybird branding.

Thirteen current Qt cases passed (`Build/hover-clean-ui-interactions.log`) and17 OpenGL captures passed (`output/kyo-hover-clean-ui`). Pointer clicks no longer assign persistent focus to shared icon/action/combo/window buttons. Obvious icon buttons no longer show redundant tooltips; retained hints use KyoToolTip with proportional typography and themed rounded surfaces. Keyboard-only focus remains visible and has a regression test. Tab rows no longer force keyboard focus on pointer clicks.
