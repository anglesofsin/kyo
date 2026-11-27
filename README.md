# Kyo

Kyo is an independent browser project built on Ladybird, with a new Rust-driven native shell inspired by the minimal interfaces of Ardia and Yab. The goal is a fast, quiet browser with a customizable macOS-style interface and no AI features.

**Development status:** the native shell builds independently and has automated state, persistence and UI interaction tests. The new shell's full Ladybird integration is under development. It is not yet a production-ready browser, and the full reference feature set is not complete.

## Native shell

The new [shell](Shell/README.md) uses Rust for browser state and policy, and Qt Quick for the interface. It includes spaces, folders, pinned tabs, local command-field suggestions, a local calculator, bookmarks, session state, gradient themes, configurable sidebar materials and light/dark appearance.

```sh
cargo test --manifest-path Shell/core/Cargo.toml --locked
cmake -S Shell -B Build/kyo-shell -G Ninja
cmake --build Build/kyo-shell
Build/kyo-shell/native/kyo-shell-preview
```

The preview deliberately has no web renderer. It validates the real native interface without misrepresenting a prototype as a working engine integration. Read the [architecture](Shell/docs/ARCHITECTURE.md) and [feature validation ledger](Shell/docs/PARITY.md).

## Browser engine

Ladybird supplies the independent standards-based web engine, JavaScript and WebAssembly runtimes, multiprocess isolation and sandboxing. Root engine builds require their own dependencies and Rust toolchain; see the [build instructions](Documentation/BuildInstructionsLadybird.md).

```sh
python Meta/ladybird.py build --jobs 2
```

The new shell is selected with `KYO_NATIVE_SHELL`. Keep the upstream fallback available with `-DKYO_NATIVE_SHELL=OFF` while validating engine integration. Upstream auto-update feeds are disabled for this fork.

## References and licensing

Design references: [Ardia](https://github.com/ardia-browser/ardia) and [Yab](https://github.com/yetanotherbrowser/yab). Kyo's shell is independently implemented; it does not copy GPL application source from Ardia.

The existing Ladybird code and new shell use the repository's [BSD-2-Clause license](LICENSE). Lucide control icons retain their ISC license; bundled Inter retains its SIL Open Font License. Third-party notices live with their assets in `Shell/native/qml`.
