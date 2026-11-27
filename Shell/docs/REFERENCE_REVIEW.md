# Ardia and Yab visual comparison

Primary sources inspected locally:
- Ardia `apps/site/src/assets/shots/window.webp`, `address-sidebar.webp`, `tab-group.webp`, `split.webp`.
- Ardia `components/toolbar/tokens.ts`, `lib/toolbarRow.ts`, `components/sidebar/tokens.ts`, settings ThemeEditor and ThemeControls.
- Yab `docs/images/readme/window.jpg`, keyboard documentation and appearance controls.

The Ardia screenshots are Retina captures. The 2880px-wide main screenshot has a380px sidebar:190 logical pixels at2×. The existing Kyo248px sidebar was31% wider than that reference. Fresh Kyo spaces now start at190px, matching that reference; users can drag the divider up to400px. No user profile preferences are overwritten.

## Corrections made

- Single primary address field, flexible width, left-aligned domain; removed duplicate search field in default sidebar.
-41px toolbar,30px pointer targets, icon centers21/56/92/127 and2px trailing spacing. Back/forward use chevrons, not arrows with stems.
-14px window lights at23px center-to-center; center-aligned in the41px header.
-34px tab rows with3px gaps,41px pins,16px icon boxes,9px leading inset and5px icon-title gap.
- Explicit native proportional font on the shell; terminal-like inherited monospace removed. macOS uses system font; other platforms use bundled Inter.
- Pins and tabs occupy the top of the sidebar; space selector and utility controls move to its foot.
-6px page surround; no large decorative brand badge in chrome.
- Neutral native-style menu surfaces with28px rows,5px selection radius, separators and nested chevrons.
- Settings use a170px category sidebar, with appearance preview, palette controls, tabs, privacy and keyboard reference.
- Color picker added next to editable hex fields; theme changes remain per space.

## Latest geometry review

Earlier Qt OpenGL scenes are recorded in `output/kyo-ardia-final`; the earlier rich-session scene in `output/kyo-ardia-review2-rich/01-new-tab.png` verifies the sidebar with three pins and multiple tabs. These are isolated shell captures, without a web renderer. The reviewer inspected the light/dark settings, sidebar toolbar, tab/shortcut settings and menu states during iteration. Liquid material is an in-window treatment, not native macOS Liquid Glass. Many advanced features remain incomplete (see PARITY.md). No statement of pixel-perfect parity or full feature completion is supported yet.

The later pass uses the declared navigation centers from `components/ui/theme.ts`, row metrics from `lib/themeLook.ts` and the source image's14px traffic lights. Chevron artwork is optically normalized separately from round reload artwork; their final visible strokes are approximately1px at1×. New-tab search uses652×112 with20px corners and17px input text. Updated captures are being generated after these corrections.
