# Kyo native shell

The shell is being rebuilt around a Rust state process and a declarative Qt Quick interface. Ladybird remains the independent multiprocess web engine. This is not Chromium, WebKit, Electron, or a website pretending to be a browser.

## Boundaries

- `core/`: Rust 2024, no unsafe code, no networking. Typed commands reduce a validated session into state and explicit native effects. URL resolution, local suggestions, spaces, folders, pins, undo, bookmarks, appearance and link cleaning live here.
- `native/`: Qt Quick rendering and a small C++ adapter for the existing Ladybird Qt embedding API. A private QML engine receives `ShellBackend`; web pages never do. Local messages are capped and actions are allowlisted.
- Native Ladybird processes retain responsibility for site isolation, TLS, permissions, downloads, network blocking, media, web content and untrusted script execution.
- `kyo-shell-preview` is explicitly a **shell preview without a web engine**. Its screenshots prove native UI rendering, not site rendering or end-to-end browser behavior.

The shell uses a nested Cargo workspace so Rust shell checks do not trigger the engine's generated bindings and platform build scripts. It must not change the engine's Rust toolchain requirement.

## References and licenses

Examined snapshots from `ardia-browser/ardia` and `yetanotherbrowser/yab` (local research checkouts outside this repository). Ardia's sidebar tokens, theme editor, window layouts and Yab's sidebar typography, space color editor, split handling and keyboard documentation informed the design. No GPL source was copied into the BSD-licensed shell. New code is an independent implementation; Yab is Apache-2.0, Ardia's application is GPL-3.0. Any future direct port must retain the applicable license and notices.

Control artwork is Lucide (ISC), with its upstream LICENSE alongside the SVGs. Dark variants alter stroke color only. No Apple fonts or SF Symbols are redistributed. macOS can use its installed system font; Linux uses Inter/system fallback.

## Material behavior

Solid and translucent surfaces, gradient colors, density, corners and accessibility settings are shell-controlled. Transparency over the desktop and native backdrop blur require OS/compositor integration. They must not be described as implemented merely because a setting is present.

## Delivery standard

A feature is complete only after its Rust transitions, native adapter and real engine behavior have been validated. UI screenshots and a passing reducer suite are separate evidence. Engine-specific features such as DRM, Chrome extensions, password keychain integration, encrypted sync and reader mode cannot be inferred from Ardia/Yab's support.

The sidebar additionally composites Qt Quick's GPU blur/saturation over the window's gradient, with a small deterministic grain texture and a liquid rim. The software renderer uses the gradient/translucent fallback. This is an in-window material, not proof of macOS/KWin desktop backdrop blur.

Kyo's engine profile roots use `Kyo/Profiles`, separate from upstream Ladybird data. The shell stores its session under the engine-selected profile. Named profiles open through the engine's `--profile` selector in a separate browser instance, so they can keep separate cookies, storage and permissions; spaces within a profile intentionally share its web sign-ins.

Resource URLs contain a digest of the bundled QML, icons and fonts. This keeps Qt's compiled component cache separate between shell revisions; a cached older interface cannot silently replace updated resources. Search responses are marked in the IPC protocol so unrelated engine metadata cannot erase suggestions while typing.

Favicons stay out of the persisted Rust state. The native engine supplies decoded raster icons to a bounded Qt image provider keyed only by numeric tab IDs; QML does not fetch remote favicon URLs or render site-supplied SVG markup. Provider registration/removal, request sizing and rejection of external paths are covered by the isolated Qt tests. Real engine favicon event handling still requires end-to-end validation.

Qt compiles the shell's QML bytecode during the CMake build. Because the backing library is static, ShellView explicitly initializes the generated cache registry; otherwise a linker may omit it and silently fall back to runtime QML compilation. The disk cache is disabled in the compiled-cache regression run to verify that it is not responsible for successful startup.
