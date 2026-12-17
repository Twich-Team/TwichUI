# Adventure Center cartography

The illustrated atlas is registered to Forever 1.60.1.71427. It covers available dungeons and raids that lack an accurate current illustrated interior. Existing official charts, including Onyxia’s Lair, stay in the map inventory. Historical artwork was compared against the current physical layout where source files survived. Some older plans omit approach rooms, combine elevations, or simplify the routes through the instance.

| Atlas group | Floor coverage and evidence |
|---|---|
| Wailing Caverns | One overhead chart based on all 47 native source tiles. The Eastern Wing stays visible. Elevations overlap. Existing collision-reviewed route legs and eight observed encounter areas remain separate. |
| Scarlet Monastery, Blackrock Depths, Upper Blackrock Spire, Stratholme | Eleven charts of the visible floors and wings. Historical client illustrations were compared against current client tiles. Passages beyond the evidenced footprint and routes through them remain uncharted. |
| Forever dungeons | Charts include both Dalaran floors, the surface and depths of the Drowned City, six Blackmaw floors, both Alcaz floors, Wetlands, Ruins, Shaper’s Terrace, Krol’dok, and Hall of Thanes. Above-ground tiles here depict playable instance grounds. The outdoor approach is a separate view. |
| Hyjal Summit and The Barrow Deeps | Raid illustrations use independently reconstructed client terrain and WMO evidence. Summit depicts raid grounds. Barrow and the subterranean Hyjal charts have separately reviewed geometry. |

## Reference geometry and artwork

Use the installed build’s root manifest. Local tiles and exact file-ID downloads from the public build archive are equivalent only after their content keys agree. The project recovered 73 missing dungeon texture files and five WDTs this way. Dalaran’s Underbelly comes from the original up-facing, colliding WMO faces with an independently registered world-to-chart projection. Runtime contains original illustrated layouts. [Build archive](https://wago.tools/) · [Blizzard’s dungeon inventory](https://worldofwarcraft.blizzard.com/en-us/news/24301455/)

The ImageGen directions use the primary plan as an immutable top-down guide and ask for original parchment, ink and watercolor. Generated art undergoes either hard footprint and terrain masking or landmark alignment with independent check points. The former preserves the boundary, gaps and separately identified water. The latter rejects flipped local regions and excessive landmark residual. Validate corridors, detached regions and environment transitions visually as well. A small landmark residual alone cannot validate internal topology. The high-resolution inputs, prompts and alignment points are in the [artwork source folder](../assets/adventure-center/cartography/README.md).

## Overlay registration

- Journal and Dungeon Routes draw the same artwork rectangle on the same logical floor coordinate system. Texture padding and higher-resolution active pixels are explicit. An art entry is scoped to its instance, floor, dimensions and reviewed build.
- Both views frame the documented footprint so small rooms fill more of the panel. Use **Fit** to return to that view and zoom out for the complete illustrated sheet. Panning, zooming and resizing move the same coordinate canvas under the map, routes and markers.
- Encounter pins are a separate interactive layer. Observed points describe areas used by recorded pulls and can vary within an encounter. A small set comes from corroborated room evidence. [Efficient Games’ Forever observations](https://github.com/JIVESCORP/eg-link-output-wowf)
- Raid charts with no verified route open as an atlas in Dungeon Routes. The Journal link keeps the selected floor. Sound emitters and matching physical geometry identify the Undergrove descent and the Emerald portal sound location. Those landmarks do not trigger floor changes.
- A route follows its own coordinate layer. The shared importer restored legs on six previously unavailable floors from the licensed pinned version. The recovered routes are labeled approximate. Footprint checks verify the plotted corridor bounds. They cannot establish every jump, door, elevation or movement rule. The Underbelly's optional ritual route uses a separately collision-reviewed corridor between Atrexis and Lyn. The older entrance and ascent trace failed the footprint comparison and remains uncharted.
- Player position uses the shared public API reader. The illustrated overlays accept an exact native crop or an explicitly audited position binding. The new synthetic charts have no independently established live origin. Where available the map still shows the native room label. [Position evidence](adventure-dungeon-position.md)

## Verify and reproduce

```sh
./tests/run.sh fast adventure
SIMLAB_WORKER=1 bash tools/simlab/run.sh adventure --cartography journal
SIMLAB_WORKER=2 bash tools/simlab/run.sh adventure --cartography tank
```

The simulator commands exercise every registered floor and capture it in the selected view. Each pose also checks the linked counterpart. The fixture supplies the reviewed build ID for asset selection. The simulator cannot establish client support for exact positions. Route playback and Test Lab are exercised with disposable state.

Use the artwork instructions above for a new asset. Keep the original ImageGen source and the geometry evidence. The developer route importer accepts an optional directory of published build files named by numeric ID. It rejects files that differ from the installed build.

```sh
python3 tools/adventure_mapped_routes.py --wow "$wow_install" \
  --routes "$pinned_routes" --minimaps "$pinned_minimaps" --tanker "$pinned_tanker" \
  --tile-cache "$audited_client_tiles" --check
```

The [instance coverage matrix](../assets/adventure-center/cartography/evidence/coverage.md), [dungeon source audit](../assets/adventure-center/cartography/evidence/dungeon-sources.md), and [raid source audit](../assets/adventure-center/cartography/evidence/raid-sources.md) record the evidence and outstanding gaps. The review includes the contact sheet and per-floor simulator renders. Native testing and deployment are outside this pass.

## Native artwork visibility

The live report showed route marks over a blank Shaper’s Terrace chart. The two views paint route marks separately from the shared texture layer. The shared texture path contained repeated separators that the simulator collapses before resolving assets. The reported client session also began before the atlas textures were installed. The updated renderer uses canonical paths. All 34 textures use the same uncompressed opaque RGB24 TGA encoding as the existing Dungeon Routes backdrop. Their bounds, active UVs and decoded RGB pixels match the earlier exports. [Texture digest inventory](../assets/adventure-center/cartography/evidence/runtime-textures.json) · [Simulator loader](https://github.com/Osso/wow-ui-sim/blob/v0.1.37/crates/sim-texture/src/lib.rs#L107-L197)

`tools/adventure_cartography.py --pack-runtime` encodes an already registered image without changing its artwork. To validate Windows client loading, the [native atlas capture](adventure-center-live-testing.md#atlas-artwork-visibility) produces 34 pixel-checkable samples, adds comparison controls for the previous encoding and paths, and captures both Shaper views. The simulator rehearsal covers capture order and cleanup.
