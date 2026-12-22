# Production asset rules

Permanent owner requirements. Only artwork actively used by supported production features ships.

| Kind | Location | Ships |
| --- | --- | --- |
| Production: optimized, game-ready, referenced by a supported feature | `<addon folder>/media/` | Yes |
| Development: Design Studio and Developer Lab art | `TwichUI_TestLab/media/` | No |
| Source: original illustrations and editable files | `assets/<feature>/` | No |
| Archived: superseded, alternatives, unused concepts | `assets/archive/` | No |
| Design references: mockups, boards, packages | `docs/` | No |

- Size textures for their rendered dimensions. Ship more than one resolution only when the code picks between them.
- Reuse identical files through the shared media registry. Do not compress or downscale approved artwork to save space without the owner's agreement.
- Before archiving, check run-time file names, theme and class choices, optional integrations, and saved player choices and profile recovery, which may name a file.
- After adding, moving or removing art, run `python3 tools/asset_audit.py --check --manifest docs/asset-manifest.md`. It reports unreferenced candidates, missing references, duplicates, source files in shipped folders and size. A file named at run time or kept while unsure is listed in the tool with its reason.
- `.pkgmeta` excludes `assets`, `docs` and `TwichUI_TestLab`; `tools/release.py` rejects source or archived art in a package. Local deployment must copy only the addon folders.
