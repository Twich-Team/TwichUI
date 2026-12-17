# Adventure Center release readiness

December 13, 2026 · WoW Forever 1.60.1 build 71346 · interface 16001 · TwichUI 1.0.0

**Release work is paused at the owner's direction.** The snapshot below records the installed sweep and earlier packaging rehearsal. The current development milestone is [prebuilt Dungeon Routes navigation](adventure-route-sources.md), tracked under AC-037 in the [acceptance tracker](adventure-center-acceptance.md).

The latest native sweep passed on the December 12 installation. The follow-up fixes below remain in the working tree. Release and owner acceptance are pending.

## Native verification

| Check | Result |
|---|---|
| Installed source | All 210 scoped files still match fingerprint `04cd1907f30b96b1d4b9723b58b75ef7f216bad4bba9d7214d9154681e1640ad`. The install validated 126 runtime textures and nine manifests. All 33 checked SavedVariables and configuration files were byte-identical across installation. |
| December 13 sweep | 48 screenshots, 51 client cases and two synthetic route cases passed. Zero blocked TwichUI actions and zero new TwichUI BugGrabber errors. |
| Visual inspection | The Hall overhead crop, Ragefire quest tree at both scales, Deadmines floor switch, Wailing and Stockade instructions, named quest loot, and representative native portraits rendered. Visual inspection found a Run History overflow and duplicate Scholomance encounter identities despite the passing automated sweep. |
| Journal performance | Cold Journal Overview took 35.67 ms versus 46.73 ms on the prior sweep. Build took 13.50 ms and render took 21.55 ms. Three warm opens took 2.17–3.35 ms. Naxxramas Archive rendering took 34.47 ms and Gnomeregan Overview rendering took 21.45 ms on their first visits. The 185 ms maximum whole-client frame interval cannot be attributed from this report. |

## Fixes and release gates

| Item | Release disposition |
|---|---|
| Scholomance encounter identity | Confirmed tracking defect. An alternate Forever name could mark an optional duplicate and leave its real required slot unset. The working-tree fix merges both verified pairs and resolves historical saved keys without a migration. Native retest is required for the corrected roster. |
| Run History layout | Low-severity visual defect. The fourth encounter overflowed the panel in pose 13 because repaint still sized rows at the former height. The fix and simulator regression use the same row height to size the list and the panel. Native retest is pending. |
| Journal reward requests | Limited the Overview's full item lookups to the visible reward strip and any rejected identity conflicts. The Archive regression checks the number of unique full item lookups. Candidate native timings remain pending. |
| Release packaging | Confirmed packaging defect. The pinned packager nested three attribution notices inside a second addon folder. Moved the notices to the source directory that the packager includes at the correct path and added a verification requirement for all four notices. The rebuilt local archive passed package validation and a fresh simulator launch. |
| Final release gate | Recheck the changed pages on the final installed source, finish guided checks, and certify the approved tagged archive. Publish only after owner acceptance. |

## Candidate regression results

- Adventure unit suite passed 76 checks. Live Review passed both offline checks and its Adventure and Tracker rehearsals. Group Finder passed 13 offline checks and two simulator runs.
- The pinned import reproduced the encounter index byte for byte. Focused simulator cases covered the corrected encounter identities, Run History row bounds and Journal reward lookups.
- The local release rehearsal verified eight production addons, 39 Adventure Center Lua files, 126 runtime textures and all four attribution notices. The production archive excluded Test Lab. The extracted archive loaded with zero simulator Lua errors and passed all 20 Shadowfang route checks.

## Guided checks and future work

- Verify one normal dungeon with a real waypoint click, private route marking and playback, Tracker handoff, and record persistence after ordinary reload. Earlier gameplay already confirmed the core tracker. The native tour and simulator cover the presentation and supported handlers.
- **Artwork** covers 320 of 349 distinct live encounter entries in the follow-up. The native run showed no additional Journal display IDs among 35 probed gaps in the installed index. Twenty-nine distinct entries still need authentic model evidence.
- **Loot** has 196 unresolved reference comparisons. The follow-up's independent Polestar observations and the installed native examples retain their evidence labels.
- **Maps** use exact native entrances where available and label approximate exterior approaches. Seven newer interiors still lack verified tile data. Wailing Caverns uses exterior guidance because the older floor omits part of the current dungeon.
- **Dungeon Routes** has verified landmark instructions for six dungeons in the follow-up. Permission-cleared, continuously walked route coordinates remain an enhancement. [Route evidence](adventure-route-sources.md)

[Gameplay tracker](adventure-center-acceptance.md) · [Native workflow](adventure-center-live-testing.md) · [Reference data audit](adventure-center-reference.md)
