# Kyo desktop visual specification

Primary reference: Ardia desktop (snapshot 65de1ce), secondary: Yab (25f8339).
Independent Qt Quick implementation; no Ardia GPL source copied.

All measures below are logical pixels, not raw Retina screenshot pixels.

| Element | Reference evidence | Kyo direction |
|---|---|---|
| Toolbar | Ardia toolbarRow regular: 41 height,30 button,30 field,8 radius | Centers21/56/92/127; 30px targets;2px trailing gaps |
| Navigation | Ardia GLYPH13, SYMBOL_BOX16; chevron back/forward |Lucide optical bounds12–13px, physical stroke about1px,30px target |
| Address | Screenshot field takes remaining row, left aligned domain | Flexible width; no centered short pill |
| Lights | Screenshot12–14px circles,20px center distance |14px circles,9px gap,shared centerline |
| Sidebar tabs | Ardia TAB_ROW contentLeft9,titleGap5,16 icon |Same insets;34px rows,3px gaps,9px selected radius |
| Sidebar | Main screenshots single primary address field |No duplicated sidebar address unless toolbar moved there |
| Space identity | Ardia profile controls at foot |Space selection and tools grouped at foot |
| Typography | macOS native proportional text |macOS system font; bundled Inter on Linux,13px body; never inherit terminal/monospace |
| Page | Ardia white rounded page with6px exterior frame |6px right/bottom frame,toolbar joins content |
| Materials | Per-profile soft gradient,subtle grain,clear selected surfaces |Per-space muted gradient,blur/grain/reduced-transparency; no claim of OS backdrop blur |

Visual acceptance uses current native Qt captures, not website mockups. Compare light/dark, sidebar/top tabs, sidebar toolbar, pins/folders and popup states. Backend tests are outside this visual iteration unless needed to render the UI.

The new-tab search card uses the reference's 652px regular width, 112px height and 20px corner radius, with a 60px input row and search-engine selector below. Narrow windows shrink the card to the available page width. Space icons come from the same Lucide family as navigation. Linux uses a theme-aware HSV/hex color popup; macOS opens its native color panel.

Final measured chrome: 190px fresh sidebar, 41px pinned tiles with16px icons, 34px tab rows separated by3px, 10px default page corners. Header controls stay within the190px sidebar. Window lights show only the hovered button’s glyph and use a diagonal zoom glyph. Address actions appear inside the field on hover or keyboard focus. The native viewport and split container receive the same rounded mask as the QML page.
