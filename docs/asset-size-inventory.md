# Art size inventory (Dec 24, 2026)

Owner direction: every shipped image sized for how it is drawn and compressed where that does not visibly change it, with originals kept in `assets/originals/`. Converted Dec 24 after the owner accepted the side-by-side pictures. No converted file has been loaded in the real client yet.

Estimates for the TGA files in the shipped addon folders, computed from each file's dimensions (DXT1 opaque, DXT5 transparent, no mipmaps). Installed size; a release download is zipped and smaller.

| Order | Group | Files | Now | Compressed |
| --- | --- | ---: | ---: | ---: |
| 1 | Dungeon maps | 34 | 141.0 MB | 23.5 MB |
| 2 | Large transparent art (portrait decorations, effects, emblems) | 96 | 59.5 MB | 15.0 MB |
| 3 | Other large opaque art (banners, scenes) | 82 | 57.4 MB | 9.2 MB |
| 4 | Feature cards | 42 | 24.0 MB | 3.0 MB |
| — | Small icons, borders, controls (under 256×256 pixels of area): leave | 1472 | 28.9 MB | 28.9 MB |
| | **Total** | 1726 | **310.8 MB** | **79.7 MB** |

## Drawn size

Compression is where the saving is; resizing is not yet justified for any large group.

- Dungeon maps zoom to 4× the fitted view, so their full resolution is used.
- Banners and scenes (up to 1024×512) fill parts of the 1240-unit Adventure Center, which is at or above their width on a 4K screen.
- Feature cards (512×256) and portrait decorations (512×512) were not measured. Keep their size unless a measurement shows they are never drawn that large.
- Other files have not been measured one by one. Do that when converting each group.

## Also found

- Eight messenger textures (about 2 MB) appear unreferenced (audit finding A14). Confirm, then archive.
- DXT compression can show on fine dark lines, sharp transparent edges and smooth gradients. Judge every group decoded and in game.

## Not verified

The BLP2 format is the game's own, but these files have not been loaded in the Forever client. New files need a full game restart, not `/reload`.

## Converted and left out (Dec 24)

The estimates above are from before conversion. Shipped folders went from 363 MB to about 156 MB.

Converted: all dungeon maps; large opaque art (banners, scenes, sharing and settings pictures); portrait decorations; loot victory effects; Dawnweaver gem and effects; feature cards.

Left as TGA, with reasons:

- Fishing frames, bars, toasts and logo: text edges and frame lines visibly suffer.
- Dawnweaver border: fine ornament shows grain.
- Interface materials and frames (design-v1 materials, style-v2, navigation leather, settings grain, readiness dial): approved look, not tried.
- Reminder and Healer Watch pictures, Auraweave strips, map feathers, Layout Wizard pictures: small saving for the risk or the tool changes.
