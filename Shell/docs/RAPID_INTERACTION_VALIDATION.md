# Rapid interaction fixes and validation

Scope: address/search, sidebar visibility, settings/history/bookmarks/downloads
panels, concrete tab creation/closure and page input after rapid interaction.
This is finite regression coverage, not a guarantee covering every button/site/GPU.

## Changes

- Session persistence no longer runs two fsync operations in the command-response
  loop. A single writer keeps only the latest pending snapshot, batches for up to
  75ms, retains atomic replacement/private permissions and flushes on normal core
  shutdown. Save errors still reach the native bridge through stderr. An abrupt
  process/system failure can lose the last pending batching window.
- Pure state responses arriving in one read batch notify QML once; effects keep
  their matching state/order. The 32MiB guard applies to a single IPC frame, rather
  than incorrectly counting several complete responses as one oversized state.
  Frames are consumed before emitting effects, preserving nested-dialog reentrancy.
- Viewport changes settle once per event-loop turn, rather than forwarding every
  intermediate layout geometry to the native page. The hidden sidebar retains a
  valid texture size and stops live updates instead of requesting zero-width targets.
- A closing popup only dismisses the panel it still owns; it cannot close the next
  panel. Suggestion highlight bindings tolerate command-bar teardown.
- Held shortcuts are ignored before native priority prompts; duplicate close
  requests no longer schedule duplicate close-queue timers.

## Evidence

- Rust: 103 core tests plus the session-writer final-flush test passed.
- Qt: 37 interaction tests passed (Build/kyo-rapid-final-ui-suite.log), including
  rapid sidebar/command cycles and successful navigation after the burst.
- Native browser: output/kyo-native-rapid-accepted contains the result and visual
  captures from the actual rebuilt Kyo, not the standalone preview.
- The native stress run uses 150 Ctrl+S cycles, 100 command cycles, 70 settings
  cycles, 60 cycles each for history/bookmarks/downloads, plus 30 real local-page
  tab creation/closure cycles. It asserts one final tab, restoration of the original
  page and successful page-button input after all overlays close.
- The native test uses an isolated X server, temporary profile and local HTTP
  fixture, CPU web painting and Mesa OpenGL chrome. It does not certify hardware
  Vulkan performance, media playback, every dialog or arbitrary sites.
- A 300-toggle release-core burst took about 4.8s before and 0.052s after the change.
  This is command/persistence throughput, not a UI frame-rate measurement. The
  301-command persistence test also compares the exact final saved state, verifies
  no temporary files remain and confirms private mode does not persist a session.
- The native build and helpers were rebuilt successfully. The first native stress
  run exposed a real command-row teardown error; the final run checks for that
  QML diagnostic instead of accepting process liveness alone.

## Reproduce

```sh
python3 Shell/tests/ui_isolated.py
python3 Shell/tests/session_burst.py Build/kyo-native/cargo/release/kyo-core
python3 Shell/tests/rapid_chrome_flow.py --native --output output/new-native-stress
```

Xvfb, xdotool and ImageMagick are required for the graphical stress script. Output
must be a fresh directory. The script never automates the user's active desktop or
loads their profile. qmlprofiler was unavailable in PATH; no .qtd trace or hardware
GPU frame-time claim is made.

Runtime revision accounting: the successful native build/stress used upstream
`c08ce4c16d6`. The final required fetch/merge brought in `690336455f4` (four text-control
changes) afterwards. Those new upstream changes are in source, but are not in the
installed executable tested above. No second full runtime rebuild was started merely
to refresh this checkpoint; Kyo's tested interaction fixes are compiled in the current
executable. This distinction must not be reported as a tested latest-upstream binary.
