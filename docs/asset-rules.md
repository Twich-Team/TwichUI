# Production asset rules

Permanent owner requirements. Only artwork actively used by supported production features ships.

| Kind | Location | Ships |
| --- | --- | --- |
| Production: optimized, game-ready, referenced by a supported feature | `<addon folder>/media/` | Yes |
| Development: Design Studio and Developer Lab art | `TwichUI_TestLab/media/` | No |
| Source: original illustrations and editable files | `assets/<feature>/` | No |
| Archived: superseded, alternatives, unused concepts | `assets/archive/` | No |
| Design references: mockups, boards, packages | `docs/` | No |

- Size textures for the largest size they are really drawn at (UI scale and 4K included), in power-of-two dimensions. Ship more than one resolution only when the code picks between them.
- Ship art of 256×256 or more as compressed BLP (`python3 tools/encode_blp.py`: DXT1 when opaque, DXT5 with transparency). Keep small icons, thin borders, controls and text art uncompressed where compression shows. Compare decoded output with the source before shipping it. `asset_audit.py --check` fails on a large TGA that is not in `tools/art_baseline.txt`; add a file there only with a reason it cannot be compressed.
- Keep the full-resolution original of anything resized or compressed in `assets/originals/`, under the same path it ships at. It never ships.
- Reuse identical files through the shared media registry. Converting already approved artwork waits for the owner to accept the look in game, and it must not visibly change.
- Before archiving, check run-time file names, theme and class choices, optional integrations, and saved player choices and profile recovery, which may name a file.
- After adding, moving or removing art, run `python3 tools/asset_audit.py --check --manifest docs/asset-manifest.md`. It reports unreferenced candidates, missing references, duplicates, source files in shipped folders and size. A file named at run time or kept while unsure is listed in the tool with its reason.
- `.pkgmeta` excludes `assets`, `docs` and `TwichUI_TestLab`; `tools/release.py` rejects source or archived art in a package. Local deployment must copy only the addon folders.
