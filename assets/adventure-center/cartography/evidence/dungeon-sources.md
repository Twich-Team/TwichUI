# Dungeon cartography reference evidence

These files document build 1.60.1.71427. The floor PNGs in this folder are geometry inputs for original illustrations. Model data stays separate from the artwork, route layers and encounter overlays.

## Sources and reproducibility

- The local install provided the FileDataIDs, decoded content keys, and build-specific texture registration. Forever Dungeon Routes 1.5.6 established the aligned visual coordinates. Route coordinates and placement transforms use the pinned MIT release. Historical illustrations from Santiago Reyes have separate rights.
- Seventy-three referenced BLP files were absent from the local archive. The release’s public file data is available through Wago’s build-pinned CASC endpoint. Each fetched file matched the decoded content MD5 recorded under that FileDataID in the local 71427 manifest. Five supplemental WDTs passed the same check. No decryption, game launch or native capture was used.
- The static geometry came from 1002 × 668 client tile compositions, with original alpha preserved for the interior pieces. Full rectangular terrain images use manually inspected masks around confirmed built areas, water and ravines. These masks delimit the artwork. They do not assert that a character can walk across every colored pixel.
- Dalaran’s Underbelly has no registered minimap texture list. Its geometry came from WDT 6982267, the placed WMO model 7116370, and named client WMO subgroups 78429, 78430, 78436–78442, 78454 and 78539. Collision triangle projection de-emphasizes shadows and rooftops. The image uses a documented custom orientation. The verified encounter areas come from the model’s actual world placement. The historical guide uses a separate map frame.
- The encounter evidence comes from the existing Efficient Games position dataset. The projection checks the map and floor source, preserves the original position as evidence and leaves out points that fall outside the reviewed region or are assigned to a different floor. A cluster uses a representative sampled point. Distant clusters and mobile sightings are omitted when a single marker would be ambiguous. These are observed encounter areas and may differ from an encounter’s idle position.
- Route geometry remains independent. The restored guide paths were checked against the authenticated chart footprint. The Underbelly imported main path passes off the source collision floor for approximately half its centerline samples, so it remains excluded. The physical map does not establish that the game’s public API returns the player’s current interior position.

## Local evidence

The 27 reference stencils include 16 Forever charts and 11 rebuilt Classic charts. The review dataset keeps 79 observed encounter areas across 24 charts. The extraction, masking, projection and observation review scripts in this directory document the preparation steps. The Wago raw cache is outside the shipping addon.

| Instance | Floors | Geometry |
|---|---|---|
| City of Dalaran | City streets 1029591 and Underbelly 1029592 | Seven authenticated terrain pieces for the streets and 11 named WMO groups for the interior. |
| The Drowned City | Surface 1029701 and Ataal’Byzal 1029702 | Sixteen authenticated terrain pieces and nine authenticated structural pieces aligned to the independent route reference. |
| Blackmaw Hold | Grove 1029741, Festering Grotto 1029742, Fallen Grove 1029743, Burrow 1029744, Forbidden Magic 1029745, Hall of the Elders 1029746 | Nine oversurface pieces plus 45 underground WMO pieces. The cave structure retains source alpha, with one visible background artifact excluded from the grotto. |
| Alcaz Prison | Upper prison 1029941 and Maximum Security 1029942 | Nineteen and 11 authenticated transparent indoor pieces. Their world footprints overlap vertically, so floor identity remains independent. |
| The Shaper’s Terrace | 1030011 | Six authentic terrain pieces. The reviewed log source supplied no verified observed encounter areas. |
| Krol’dok Stronghold | 1030391 | Twelve exact terrain pieces. Five independently observed encounter areas project into the authenticated playable area. |
| Excavation Site | 1029981 | Six authentic terrain pieces. The verified ravine runs from the northeast entry through the swamp into the excavated site. |
| Ruins of Lordaeron | 1029991 | Six authentic terrain pieces. The illustrated boundary follows the intact exterior wall, gate and city outline. |
| Scarlet Monastery | Graveyard 302, Library 303, Armory 304, Cathedral 305 | 34, 21, 17 and 30 pieces. The legacy charts show the usual main rooms and omit current wing fragments, especially the Graveyard. |
| Blackrock Depths | Detention Block 242 and Shadowforge City 243 | 33 and 75 pieces. The historic illustrations include level combinations absent from individual current floor compositions. |
| Stratholme | Crusader’s Square 317 and The Gauntlet 318 | 52 and 53 pieces. Historic charts generalize streets and road blocks relative to the current geometry. |
| Upper Blackrock Spire | Dragonspire Hall 1002295, Hall of Binding 1002296, Blackrock Stadium 1002297 | Six, three and 22 pieces. The historical Stadium illustration combines adjoining floors. |

The legacy client art already stored in 71427 is genuine historical illustration. It lacks active floor associations in that build’s UiMap and UiMapXMapArt tables. The comparison sheets establish geometry differences.

## Public sources

- [Blizzard’s current dungeon overview](https://worldofwarcraft.blizzard.com/en-us/news/24301455/)
- [Pinned MIT placement coordinates and routes](https://github.com/Checkov23/ForeverDungeonRoutes/tree/8ce7b6b175f4cb69e333b12ef604b7faa284291b/ForeverDungeonRoutes/Data)
- [Wago build-pinned Map table](https://wago.tools/db2/Map/csv?build=1.60.1.71427)
- [Wago build-pinned UiMap table](https://wago.tools/db2/UiMap/csv?build=1.60.1.71427)
- [Wago build-pinned WMO area table](https://wago.tools/db2/WMOAreaTable/csv?build=1.60.1.71427)
- [Example public build-pinned CASC asset](https://wago.tools/api/casc/7244526?download&version=1.60.1.71427)
- [Efficient Games published observations](https://github.com/JIVESCORP/eg-link-output-wowf)
- [Author-recorded City of Dalaran floor progression](https://www.method.gg/wow-forever/dungeons/city-of-dalaran#dungeon-map)
- [Author-recorded Wetlands excavation](https://dlonem.com/wow-forever/dungeons/excavation-site-wetlands/)
- [Author-recorded Drowned City](https://dlonem.com/wow-forever/dungeons/the-drowned-city/)
