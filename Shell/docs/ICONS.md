# Desktop icon system

Lucide SVG source, ISC license in `native/qml/icons/LICENSE`;24×24 source grid. macOS system fonts and bundled Inter serve text; interface navigation uses vector icons.

| Role | Target / source canvas | Visible geometry |
|---|---|---|
| Back / forward |30px button,22px canvas,1.15 SVG stroke |~12px tall including stroke;~1.05px physical stroke |
| Reload |30px button,15px canvas,1.65 SVG stroke |~12.3px tall including stroke;~1.03px physical stroke |
| Sidebar toggle |30px button,16px canvas,1.55 SVG stroke |~13px tall including stroke;~1.03px physical stroke |
| Tabs / pins |16px raster icon |Native decoded favicon, cached for sleeping tabs |
| Small field actions |24px button,15px canvas,5px radius |Bookmark and menu appear on hover/focus |
| Window controls |14px circles,9px gaps |Per-button hover;8px diagonal zoom artwork |

Navigation variants have semantic `navigation-*` filenames so optical compensation is confined to toolbar buttons. Original compact chevrons remain available for submenu indicators. Light navigation ink is#555258; dark variants use#c2c7c5. All actionable buttons carry descriptive accessible names; decorative images are ignored by accessibility. Desktop targets follow the30px reference chrome; a future touch layout needs larger targets.

When adding an icon, reuse this family, check its actual path bounds at the intended render size, supply the dark variant where needed and verify the button through Qt. Site favicons enter through the bounded raster provider; page scripts cannot address the QML component tree.
