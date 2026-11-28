# Kyo shell development

A new native shell with Rust state and Qt Quick rendering, under active integration with Ladybird. This directory does not replace the engine's root build instructions.

## Incremental development

From the repository root:

```sh
cargo install cargo-watch --locked # once
./Shell/dev core                  # cargo run: Rust IPC core only
./Shell/dev run                   # build and open the Qt preview
./Shell/dev watch                 # rebuild and restart the preview on edits
```

The helper uses Debug builds in `Build/kyo-dev`, shares the Rust target cache
between CMake and `cargo run`, and limits compilation to two jobs by default.
Set `KYO_DEV_JOBS` to change that limit or `KYO_DEV_BUILD_DIR` to choose another
build directory. Keep that directory between runs to reuse incremental output.
The watcher monitors only the shell's Rust, QML, C++ and build definitions;
it does not rebuild the Ladybird engine. Stop it with Ctrl+C.

The preview has no web renderer. For the full browser, retain the existing engine
build directory, build changed targets with
`cmake --build Build/release --target Kyo --parallel 2`, then launch `Shell/run-kyo`.
The first engine compilation still needs to finish before that launcher works.
Production shell builds continue to use the release Rust profile by default.

## Build the isolated shell

Requires Rust 1.90+, CMake 3.30+, a C++20 compiler, and Qt 6.10+ development packages (Core, Gui, Widgets, Quick, QuickWidgets, QuickControls2, Test, SVG plugin).

```sh
cargo test --manifest-path Shell/core/Cargo.toml --locked
cmake -S Shell -B Build/kyo-shell -G Ninja
cmake --build Build/kyo-shell
Build/kyo-shell/native/kyo-shell-preview
```

On Nix:

```sh
nix-shell Shell/shell.nix
```

The preview has no web renderer. It starts without a persistent session by default. `--session-file /absolute/development/path/session.json` enables isolated persistence. `--private` prevents reading and writing that file.

Capture the actual Qt scene without accessing the user's desktop:

```sh
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  Build/kyo-shell/native/kyo-shell-preview --capture output/kyo-shell
```

See [architecture](docs/ARCHITECTURE.md) and the [parity ledger](docs/PARITY.md). A preview is not an end-to-end browser test.

Run the real-process persistence checks and the local IPC timing sample:

```sh
cargo build --manifest-path Shell/core/Cargo.toml --locked
python3 Shell/tests/ipc_test.py Shell/core/target/debug/kyo-core
python3 Shell/tests/benchmark.py Build/kyo-shell/cargo/release/kyo-core
```

The Kyo shell CI workflow covers Rust format/lint, state transitions and the worker process. Native Qt interaction tests run with `kyo-shell-test` in an offscreen Qt environment. Engine-level validation remains separate.

Exercise the shader-based OpenGL path on a separate Xvfb display (requires Xvfb and Mesa):

```sh
python3 Shell/tests/render.py Build/kyo-shell/native/kyo-shell-preview output/kyo-opengl
```

This uses Mesa software rasterization, checks the actual Qt graphics API, and fails on shell errors. It does not access the user's desktop. Choose a fresh capture directory for each verification.

For the full Linux engine build on NixOS, use `nix-shell Shell/engine-shell.nix` and the toolchain pinned in the repository's `rust-toolchain.toml`, then run:

```sh
python Meta/ladybird.py build --jobs 6 Kyo WebDriver
```

The full environment includes Qt Positioning, GIO/XCB/Wayland, codec build tools and the pkg-config paths needed by vcpkg. Its library discovery was checked in `Build/engine-shell-validation.log`. The complete browser build and its runtime validation are still in progress.

Once the full build passes, the graphical engine smoke test uses a disposable profile and loopback fixture pages:

```sh
python3 Shell/tests/browser_smoke.py Build/release/bin/ladybird-driver output/kyo-browser-check
```

The baseline graphical smoke run passed before the latest upstream merge. Re-run it after rebuilding the updated runtime.

## Keeping the runtime current

`origin` is the Kyo fork; `upstream` is `https://github.com/LadybirdBrowser/ladybird.git`.
Development stays on `master`, the fork’s default branch, and merges upstream history. Commit local work before integrating either remote; review conflicts around executable names, resources, Qt integration and packaging. Do not replace the fork with an upstream reset.

During development, fetch both remotes at each stable checkpoint, merge new `origin/master` work and then `upstream/master`, rebuild affected targets and record the exact runtime revision. No unattended system schedule is installed.

Runtime source checkpoint: upstream `1b1ae77441f`, merged in `d59cc5b38fa`. The last validated local executable (build 32) uses upstream `4dee9bc5944`; rebuild the runtime at the next integration checkpoint to include the newer fetch/Web Locks changes. This update moved helper executables into `libexec` and renamed WebDriver to `ladybird-driver`; the browser executable remains `Kyo`.

The development launcher uses Vulkan page painting and OpenGL Qt chrome by default. The window-screen observer now safely handles native window recreation; two isolated real-browser launches passed after fixing the dangling window reference. `KYO_SAFE_RENDERING=1 Shell/run-kyo` or `KYO_UI_GPU=0` selects software chrome. `KYO_ENABLE_GPU=0` selects CPU page painting.

After rebuilding vcpkg libraries in the Nix development environment, run `python3 Shell/tests/fix_nix_runtime.py Build/release` inside that environment. It adds the generated build-local runtime directories to the FFmpeg/libatomic requesters' RUNPATHs. Helper processes deliberately filter loader environment variables, so launcher environment changes alone cannot fix their library lookup. This modifies build artifacts only; portable packaging still needs its own bundled-library validation.

## Browser interaction audit

See [the Ardia flow comparison](docs/BROWSER_FLOW_AUDIT.md) for the source files,
implemented differences, current evidence and remaining limits.

With Xvfb, xdotool and ImageMagick available, run the real browser flows without
using the desktop (the output directory must be new):

```sh
python3 Shell/tests/browser_flows.py --output output/kyo-browser-flows-new
```

This uses a disposable profile and software rendering for deterministic input and
pixel checks. Use the separate OpenGL preview captures for shader/chrome coverage;
this flow does not measure GPU video playback or certify every native dialog.

## Settings and keyboard shortcuts

See [settings implementation and verification](docs/SETTINGS.md). The native settings
include a recorder with alternatives, conflict replacement, reset and page priority.
Linux credentials use Secret Service; there is no plaintext password fallback.
Profile removal keeps recoverable data under `Kyo/DeletedProfiles` and refuses open
profiles. Backups exclude credentials, cookies and browsing history.

```sh
cargo test --manifest-path Shell/core/Cargo.toml --locked
cargo test --manifest-path Shell/vault/Cargo.toml --locked
```

### Fast visual iteration

After building the shell preview once, load edited QML directly from the checkout:

```sh
Build/kyo-native/native/kyo-shell-preview --live-qml
Build/kyo-native/native/kyo-shell-preview --live-qml --media-preview
```

Restart the preview to load further QML edits. `--media-preview` supplies clearly marked
fixture metadata for checking the player layout; it does not test Ladybird playback.
The full browser embeds QML resources and still needs a build to ship UI changes.

For UI-only iteration with the existing preview executable:

```sh
./Shell/dev preview
./Shell/dev preview --media-preview
./Shell/dev watch-ui
```

These commands do not invoke CMake or compile the runtime. `watch-ui` uses
`cargo watch` to restart the live-source preview on QML/asset edits. Rust or
native bridge changes still require rebuilding the lightweight shell.

Run the interaction suite in a disposable X server, using the current QML files:

```sh
python3 Shell/tests/ui_isolated.py
# To repeat one flow after a relevant change:
python3 Shell/tests/ui_isolated.py controlsAndKeyboard
```

This validates chrome against the Rust state process; it does not load Ladybird
or exercise real website rendering. The binary must be rebuilt after C++ changes.
