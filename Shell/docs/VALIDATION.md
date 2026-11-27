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
