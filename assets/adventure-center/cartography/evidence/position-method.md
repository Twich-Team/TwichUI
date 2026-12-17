# Atlas coordinate registrations

The build 1.60.1.71427 evidence records cover all 34 illustrated charts. The two Stratholme charts accept positions only over independently matched pieces. On Crusader’s Square, 18 of 52 pieces agree with the legacy chart frame. On The Gauntlet, 30 of 53 agree. The other pieces remain part of the artwork and supply no position domain. The build’s UiMapAssignment table contains no exact native interior assignments for these atlas instances. [Map assignments](https://wago.tools/db2/UiMapAssignment/csv?build=1.60.1.71427)

Terrain charts use the installed build’s WDT MAID tile IDs, matching minimap crop transforms, and the elevation range of the corresponding authenticated root ADTs. Model charts independently join WDT/ADT object placements, WMO room bounds, and WMOMinimapTexture tile IDs and block coordinates. The local-zero global models use their instance frame. The Barrow Deeps uses the registered transform between its build-specific WMO piece mosaic and the canonically cropped atlas. The Underbelly, Emerald Antechamber and Dreambound Pinnacle use the collision projections already reviewed when their artwork was registered. [Tile survey](dungeon-sources.md) · [Raid registration details](raid-sources.md) · [World object minimap records](https://wago.tools/db2/WMOMinimapTexture/csv?build=1.60.1.71427)

The alignment evidence stores world north, west and elevation in client yards, plus normalized chart coordinates. Each binding requires the matching build, instance, world map, artwork and position domain. The compact occupancy mask rejects the blank parts of a chart. The height range and area mask can overlap on a combined or multilevel map. When several floors claim the same sample, the runtime suppresses the player marker and automatic floor selection. The authored position records do not confer an arrival radius or complete an encounter.

Run the compiler check from the repository root to verify that the recorded witnesses and coverage match the shipped Lua data.

```sh
python3 tools/adventure_cartography_position.py --check
python3 -B tests/test_adventure_cartography_position.py
```

The separate simulator probes exercise the registered transforms. The Wailing Caverns entrance probe also matches the collision-reviewed portal waypoint. The other probe rows are synthetic samples taken inside each accepted chart domain. Client availability of ordinary coordinates remains a separate in-game observation. [Wailing corridor verification](../../../../tools/adventure_wailing_walk.py) · [Position evidence](position-atlas-71427.json)
