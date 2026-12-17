# Adventure Center illustrated charts

The `*-source.png` and `original/` artwork files were generated in the 3:2 landscape format with the built-in ImageGen tool. Only the extracted game geometry served as a spatial reference. The artwork uses original ink, watercolor and parchment without names, paths, icons or other gameplay overlays.

The [coverage matrix](evidence/coverage.md) lists every available instance. The [dungeon audit](evidence/dungeon-sources.md) and [raid audit](evidence/raid-sources.md) identify the source assets, calibration evidence and gaps. Geometry-conformance and build-file digests are in the same directory.

The footprint-based charts use `tools/adventure_cartography.py` with the already registered RGBA reference and corresponding original painting. The alpha mask determines the painted area, and the color channels carry water and terrain classifications. The original artwork and the runtime texture are separate files.

`calibrations.json` records hand-identified correspondences between source geometry and ImageGen art pixels. All measurements use the existing 1002 × 668 logical rectangle. The source art is checked by SHA-256 before export. The alignment script rejects reflected or collapsed regions and verifies the result against held-out controls to within 1% of the logical rectangle.

| Chart | Geometry source | Largest held-out art residual |
|---|---|---:|
| Hall of Thanes · 1030651 | 34 readable local Forever 71427 minimap pieces in the pinned Forever Dungeon Routes presentation frame | 0.720% |
| Ruins of Lordaeron · 1029991 | Six readable local Forever 71427 minimap pieces with the same canonical frame as the existing mapped guide | 0.527% |
| Wetlands Excavation · 1029981 | Six readable local Forever 71427 minimap pieces with the same canonical frame as the existing mapped guide | 0.621% |
| Dalaran city streets · 1029591 | Seven readable Forever 71427 minimap pieces in the existing mapped frame | 0.633% |
| Dalaran Underbelly · 1029592 | Collision-bearing upward faces from eleven sewer groups of WMO 7116370, map 2959. The tracked footprint clips the paint to that reviewed geometry. | 0.715% |

The chart for Hall of Thanes retains the royal rotunda, both side galleries and the existing corridor to the elemental cavern. The Ruins and Wetlands charts preserve the walled district and the verified quarry ridges and pools. The Dalaran street art preserves the central plaza, city rim and ward tower. The Underbelly artwork preserves the exact disconnected spaces, openings, side projections and dead ends of the reviewed mesh. [Blizzard’s dungeon descriptions](https://news.blizzard.com/en-gb/article/24301455/explore-the-new-dungeons-of-world-of-warcraft-forever) · [Firsthand Hall of Thanes route](https://dlonem.com/wow-forever/dungeons/hall-of-thanes/) · [Firsthand Wetlands route](https://dlonem.com/wow-forever/dungeons/excavation-site-wetlands/) · [Firsthand Ruins route](https://www.youtube.com/watch?v=AOlSn7kP3AU)

Rebuild aligned artwork and detailed calibration reports from the repository root.

```sh
uv run --no-project --with pillow --with numpy --with scipy python \
  tools/adventure_cartography_align.py --out test-output/cartography/aligned
python3 -B tests/test_adventure_cartography_align.py
```

To export one chart, add its numeric floor ID. The tool emits a 1002 × 668 runtime-sized image and a 1503 × 1002 high-resolution view. Both encode the same geometry. The alignment residual measures the drawing fit. A boss marker, route or public position still needs its own evidence on the exact map.

## ImageGen prompt specifications

- **Hall of Thanes:** Repaint the exact orthographic vault geometry in sepia ink on oatmeal parchment. Keep the two rectangular side arms, linked narrow hallways, lower square galleries, single northern vault corridor, and east elemental cavern with its two documented connections. Use subdued icy contour shading, ochre flagstones and faded burgundy runners in the known spots.
- **Ruins of Lordaeron:** Retain the exact irregular walled footprint, north gate, rounded southern shoreline, two courtyard loops, slate dome, civic strip, narrow stone paths and half-round court details. Use subdued sage, muted cyan shoreline and known violet corruption.
- **Wetlands Excavation:** Trace the known quarry footprint, long upper teal pool, distinct southeast pool, northwest limestone breaks, western clearing, excavated area and upper eastern trail. Use moss, cool green-blue water and readable lighter ground.
- **City of Dalaran:** Preserve the irregular city walls, haloed northern ward tower, actual streets, central blocks, southwestern bastion and moat, southern gate and fixed dome locations. Use subdued parchment, purple roofs and sage grounds with a fading contextual landscape.
- **Dalaran Underbelly:** Follow the collision silhouette exactly. The bent northern sewer, curved east cul-de-sac and narrow south approach to the small chamber must keep their footprints and gaps. Paint only stone grain, shading and muted patina inside verified geometry.

All prompts forbid generated labels, markers, heraldic details, route lines and invented openings or links.
