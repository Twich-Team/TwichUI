# TwichUI Quality of Life Icons v1.0

Nine original Quiet Forged settings-card icons. Only the nine files in `runtime/` are game assets. Each is a 64×64 uncompressed 32-bit TGA (RGBA), with transparent background and consistent padding. Reference images are for the repository design archive only, never the addon distribution.

## Integration
- Use the manifest to map each existing Quality of Life card heading to the matching custom icon. Replace the existing generic game-art texture without changing the card functionality.
- Put the nine TGA files in the existing canonical TwichUI media/icon directory; register them with the shared icon/media resolver used by Settings Center. Resolve actual addon paths from the checkout, rather than introducing a new independent asset registry.
- Preserve aspect ratio and full texture coordinates. Do not add a square icon background; render at the shared settings-card icon size (start with 20–24 logical UI pixels) and align consistently with heading baselines.
- Use the same muted disabled-state treatment as other shared settings icons. Do not use separate per-state textures.
- Keep game art for genuine gameplay previews, item/spell representations, and live gameplay, not generic settings-category decoration.
- Do not ship the original sheet, preview, manifest, README, or any unused assets in the addon. Archive these design references outside packaged addon directories.
- Capture native Quality of Life screenshots at normal UI scale, checking all nine headers for clarity, alignment and clipping. Confirm actual in-game texture loading; this package has been validated offline, not in the Forever client.

## Map
- Summons: `qol-summons.tga`
- Resurrection: `qol-resurrection.tga`
- Battlegrounds: `qol-battlegrounds.tga`
- Duels: `qol-duels.tga`
- Invitations: `qol-invitations.tga`
- Unwanted invitations: `qol-unwanted-invitations.tga`
- Menus and Group Finder: `qol-menus-group-finder.tga`
- Error messages: `qol-error-messages.tga`
- Sparkles: `qol-sparkles.tga`
