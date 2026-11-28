# Ardia interface port

Reference checkout: `/home/pg/kyo-references/ardia`, origin
`https://github.com/ardia-browser/ardia`, updated to `c24296745b5c7460b8bf1494290a331716b34bf5`.
Website: https://ardia.dev/. Reference screenshot is kept locally in
`output/ardia-reference/window.webp` for review, not shipped as a Kyo asset.
The machine-readable inventory lists reference source files by component area.

This is an independent implementation in the current Rust state / Qt Quick presentation architecture.
It is not yet an identical port or an all-Rust renderer. Latest user direction preserves
the current Kyo sidebar/tab identity; other menus/screens follow Ardia. The approved dark-to-transparent
command gradient is an intentional visual exception. AI is excluded.

## Measured foundation

Consulted `lib/themeLook.ts`, `lib/windowLayout.ts`, `lib/toolbarRow.ts`,
`components/ui/{tokens,look,motion}.ts`, `components/sidebar/{tokens,geometry,rowLook}.ts`,
`components/toolbar/tokens.ts`, `components/settings/tokens.ts`, and the SidebarPlayer structure.
`ChromeMetrics.qml` centralizes the first measured desktop geometry and color roles.

| Element | Kyo change | Remaining comparison |
| --- | --- | --- |
| Sidebar | 190 default; 34 row, 3 gap; 10 row radius | Native resizing limits, empty profile variants, scroll-edge fades |
| Selected tab | Reference light/dark fills, text and borders | Glow/shadow rasterization, title fade, quiet mode combinations |
| Pinned tiles | Rest/hover/pressed/selected palette | Essentials vs pinned rows, tile overlays, multi-selection, drag previews |
| Navigation | Consistent 13-point default glyph; separate arrow/sidebar optical boxes | Platform SF Symbols weights and baseline matching |
| Window controls | Smaller equal circles and spacing; individual hover retained | Fullscreen traffic-light behavior and native platform metrics |
| Page frame | 9-point base inset | Fullscreen/borderless settings and concentric radii |
| Settings | 214-point category column | Separate settings-window behavior, complete forms, all page layouts |
| New-tab row | Same hover/press role as tab rows | Trailing open/recently closed menu implemented; alternate placement details remain |
| Command | Approved gradient preserved; legible Go action | Groups, breadcrumb rendering, result categories, keyboard edge cases |
| Motion | Shared 100/150/250 timing foundation | Springs, interruption velocity, fold settling, drag transitions |
| Font | Native system on macOS; Arial-compatible Liberation Sans on Linux | Linux does not ship Apple SF font files; glyph metrics are not identical |

## Areas still requiring component-by-component port and verification

- `sidebar`: grouped rows, live folders, close-slot reservation, tile states, rename,
  multi-selection, scroll edges, drag/drop grouping, profile placement and hover cards.
- `toolbar`, `site`, `find`: breadcrumbs, loading/progress states, history popovers,
  site controls/permissions and search-in-page geometry.
- `omnibox`: search sections, calculations, history/bookmark/tab results, focus,
  result navigation, empty query and placement at every window size.
- `profiles`, `iconPicker`: editors, creation/deletion dialogs, switching animation,
  icon grid, palette and profile-specific persistence.
- `settings`: all panes, search result highlighting, custom theme editor, gradient stops,
  sliders/pickers, key binding editor, category icons, dialogs and responsive sizing.
- `media`: artwork, progress/scrubbing, hover expansion, multiple sessions, switching
  media source, dismissal, site capabilities and live streams.
- `bookmarks`, `downloads`, `import`: detailed rows, empty/error/loading states,
  item menus, progress and import/export dialogs.
- `split`, `peek`, `tabstrip`, `window`, `littleArdia`: drop previews, resize feedback,
  fullscreen and hidden chrome, floating placement, small windows and horizontal tabs.
- `ntp`, `onboarding`, `pages`, `unread`, `report`: visual effects, first-run forms,
  internal pages, status indicators and recovery UI.
- Chromium extension/engine-switching and hosted/sync integrations are excluded by
  project direction; matching interface does not create unsupported runtime capabilities.

Each inventory entry is a reference to inspect, not an implemented feature.
Apple SF Symbols/font files are not copied from macOS. Existing redistributable
Lucide assets retain their ISC attribution; visual equivalence is still to be measured.
Ardia application source is GPL-3.0; do not paste it into BSD files without deliberately
handling the applicable license. No Ardia implementation source was copied in this batch.

## Evidence for this batch

- `output/kyo-ardia-chrome-pass2`: 17 live-source OpenGL scenes, no QML diagnostics.
- `output/kyo-ardia-live-flow`: clicks, typing without an extra focus click, reducer
  navigation, individual window-control hover, compact layout/settings and recovery.
- The live interaction script checks process liveness and QML errors. Screenshots
  are reviewed separately; passing it is not proof of pixel parity or zero dropped frames.
- Tests run in a disposable X server. No user desktop automation or full runtime build.
- No real-website/GPU/fullscreen Ladybird end-to-end claim is made by these preview tests.

## Rust presentation and interaction validation update

The initial Rust IPC response now carries measured chrome metrics and the settings
catalog. Selected recently closed tabs can be restored by ID without discarding
other closed entries; stale IDs fail transactionally. This does not replace the
Qt Quick renderer with a Rust renderer.

Tab delegates now reconcile by stable IDs, including grouped and horizontal rows;
title/audio updates preserve item identity. Invisible horizontal rows are not
instantiated. The new-tab overflow includes open/recently closed tabs and clearing
closed history; its visibility preference persists in Rust. Escape dismisses a
menu before its underlying panel. Preview shortcuts route through the embedding
widget; the real browser continues using its existing native adapter.

A real Ardia 0.2.49 Linux reference was launched on a disposable X server with a
fresh temporary profile. Onboarding was skipped without setting it as the default
browser. The main interface screenshot and DOM inspection are in
`output/ardia-reference-live`; they are reference evidence, not proof of parity.
The restricted project Fontconfig previously resolved Arial to FreeMono; an explicit
Liberation Sans alias fixes that mismatch without modifying system fonts.

The current 13-category settings organization still differs from Ardia's settings.
The circular multi-stop theme editor, full media interactions, onboarding and the
remaining inventory above still require implementation and parity validation.

Latest verification: `Build/ardia-current-acceptance.log` records 34 Qt tests passed,
zero failed. `output/kyo-ardia-verified-settings` contains 43 current OpenGL scenes.
The live command capture `output/kyo-ardia-focus-font-flow/02-command-typed.png`
confirms immediate typing with the intended sans-serif fallback. Preview media
metadata is a fixture, not evidence of real website playback.


## Current-sidebar and menu maturity update

Sidebar organization and icons are intentionally preserved, as requested. Close
buttons now reserve their layout slot at rest, and the space-footer model ignores
unrelated tab metadata updates. Settings category labels are vertically centered;
glyphs use the reference 11px inset in their existing 20px tiles.

The main application menu now groups existing tools and exposes Browser Layout,
Help and direct settings destinations. It deliberately retains Kyo's Page/Library
submenus; it is not an exact copy of the native Ardia app menu. History adds an
exact-host More from This Site filter and Markdown link copy. Feature/screen gaps
and the source declaration index are documented in ARDIA_FUNCTIONAL_PARITY.md.
