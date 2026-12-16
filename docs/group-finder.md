# Group Finder

TwichUI’s dungeon browser uses Forever's native listings. **Find a group** shows group openings. **Recruit players** shows the roles a solo player advertised. **List Myself** lets solo players choose multiple dungeons, roles and a playstyle, then publish and manage their listing. **Blizzard Browse** opens the native browser, which also provides Who. The opt-in **Show zones in the Group Finder** setting controls Blizzard’s row labels.

## List Myself

Select your dungeons, advertised roles and playstyle, then choose **Publish listing**. After Blizzard confirms, the status panel shows the listed dungeons, published notes when readable, and party activity. **Listed for** measures time since TwichUI observed its own publish succeed. **Observed for** measures time since TwichUI first saw a listing created elsewhere or before a reload.

Change your activities or roles and choose **Save changes** to edit the same entry. **Remove listing** requests native removal. TwichUI reads Blizzard’s active entry and follows native listing events. An unconfirmed request disables conflicting writes. After a timeout, **Check in Blizzard** opens the native editor so you can inspect the status without retrying the TwichUI request. An unsaved native draft also blocks writes. A listing draft stays in memory for the current UI session.

To publish with notes from the start, open **Blizzard listing editor** from a fresh form. To add or change notes on an existing listing, choose **Edit notes in Blizzard**, type them there and save. Forever’s secure Notes field accepts player input and its listing payload carries no note field. The native editor also handles party membership settings and edits to a party listing. [Forever 71427 listing code](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua#L264-L333) · [Secure Notes field](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Mainline/Blizzard_LFGVanilla_Listing.xml#L602-L622)

Run `./tests/run.sh fast group-finder` for the offline checks and `bash tools/simlab/run.sh groupfinder listing-draft listing-lifecycle` for the simulated listing lifecycle. The [consolidated native suite](adventure-center-live-testing.md) captures the form without publishing. Its separate player-driven check covers server acceptance, the secure note edit and synchronization with Blizzard.

## Verified source contract

Source inspection used Gethe's `wow-ui-source` `forever` checkout at `d9c22e32cb240afb82bb2ecefbb78ef935333f59` (Forever `build 71139`). This is source-backed behavior, **not real-client-tested**. Simulator FrameXML is the older pinned `1.60.1.70532` source.

| Contract | Source and implication |
| --- | --- |
| Multi-activity search | `Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Browse.lua`, `LFGBrowse_DoSearch`, calls `C_LFGList.Search(categoryID, 0, 0, nil, false, nil, activityIDs)`. The generated API labels Search restricted. A user click/key initiates a query; timers never initiate one. Actual server coverage for multiple activities remains unverified. |
| Result families | Native Browse separates solo and groups using `numMembers <= 1`. Result info supplies activity IDs, leader, member count, age, social counts and a never-secret `partyGUID`. |
| Filled and open roles | Native Browse uses `TANK`, `HEALER`, and `DAMAGER` counts for filled places. The matching `_REMAINING` fields identify openings. Solo player info exposes `lfgRoles.tank`, `.healer`, `.dps`. Native role atlas symbols with a plus mark distinguish open and filled places. |
| Player detail | Generated `LfgSearchResultPlayerInfo` supplies nullable name, level, area and spec; class, assigned role, advertised roles, leader flag. Missing or restricted values cannot be assumed usable. |
| Listing text | `LfgSearchResultData.name` and `.comment` are conditional strings. The browser shows and searches only readable text from explicitly uncensored records. New-player friendliness reads the game's own `newPlayerFriendly` flag. [Forever generated listing declarations](https://github.com/Gethe/wow-ui-source/blob/4cd0ab752a77164f654ccbca9d0c1fe8dafceebe/Interface/AddOns/Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua) |
| Location | `qol/GroupFinderZones.lua` reads leader info first, then member 1 only if that member is the leader. `Nearby` compares public reported zone names against the player's current zone/subzone names. Matching areas do not establish the same layer or phase. |
| Results and events | Native Browse and TwichUI use the ID array from `GetFilteredSearchResults()`. The generated API names that array `filteredResults` and names the array from `GetSearchResults()` simply `results`. Both expose `totalResultsFound`. Array sizes and the final local match count can differ. None establishes complete server coverage. `LFG_LIST_SEARCH_RESULTS_RECEIVED` has no query ID; `LFG_LIST_SEARCH_FAILED` has an optional reason; `LFG_LIST_SEARCH_RESULT_UPDATED` provides result ID. Thus server events cannot prove ownership when another addon makes a concurrent request. |
| Contact | Native Browse uses `ChatFrameUtil.SendTell(leaderName)` to open a whisper. A click must re-read the listing and match its identity before any contact. Invite additionally needs current party authority and space. |

A returned listing must share an activity with the dispatched query. A foreign dispatch invalidates the snapshot. After a timeout, wait for a terminal event before a deliberate retry, or reload the UI. After observed overlapping requests, reload the UI before searching again. Even matching activities cannot identify a request. Rows only acquire a contact target on an explicit click. Disappearance, filtering and identity changes clear that target.

## Live updates and recruitment

The first-search regression reproduces a listing whose native result ID was published, then briefly had unreadable metadata during its update event. TwichUI now holds the displayed row through a temporary read gap and can enrich an owned ID that only becomes readable after the result batch. Explicit delisting and recycled identities still clear the target immediately. An extra terminal event cannot invalidate a successfully committed batch by itself. Every contact attempt still validates the live record.

**Follow live listing updates** applies in both tabs. After an explicit search, TwichUI coalesces native result-change events at the configured interval (1–15 seconds, default 3). It uses the IDs published by that search or a re-read of the game's public result table after a native update event. A pending update closes with the browser and stops when a search supersedes it or result ownership is lost. Search and Refresh remain separate, explicit actions. Live event processing cannot fetch new server results independently or override native throttling.

In **Recruit players**, enable **Notice matching recruits** and choose which advertised roles to watch. Current recruitment filters also apply. Matching reasons are visible on listings. Highlight, priority, motion and sound each have their own control. One notification sound can play per batch, and the same listing identity and advertised roles are only announced once during a session. Settings has an isolated **Group Finder preview** for role icons, private rating examples, the live indicator, motion and sound.

Hover a selected group's member to see the native class, specialization when exposed and assigned role. An exact Player Journal match adds your private rating and shared run count. The browser displays available class shields for the supported classes and uses Forever's native role atlas for Tank, Healer and DPS.

**Needs my role** reads the public tank, healer and DPS flags from `C_LFGListRoles.GetRoles()`, as native Browse does. Named presets, tab and filter settings travel with own-settings backups. Results and contact markers live in memory.

Dungeon choices come from the client’s available activities. Upper Blackrock Spire is a ten-player activity with no five-player role flag. Forever activity 837 identifies Upper and activity 812 identifies Lower even though they share a map. Upper displays the public group size and reported members without assuming a five-player role composition. Suggested activity-level ranges, where present, are distinct from recruit character-level bounds. Unavailable saved activity IDs cannot force an invalid query. [Forever 71427 activity table](https://wago.tools/db2/GroupFinderActivity/csv?build=1.60.1.71427)

In Adventure Center, **Suggested dungeons** opens a shelf of illustrated shortcuts without interrupting the current results. A fresh result previews the first party or recruit as soon as the list arrives. **Select this listing** or a row click reveals contact controls for that candidate. The side panel keeps dungeon links and displays any reason a contact action is unavailable. New recruitment matches stay next to the mode controls. When several arrive, the review menu lets the player choose which candidate to inspect.

### Melee and ranged coverage

The exported `specName` field exists and is nullable, but **no live solo listings were available** in this session. Its usable, public coverage and Forever-specific specialization semantics have not been established. Recruit damage style remains **Unknown**; there is no class-based melee/ranged guess, particularly for hybrids. Class filters remain usable. Group openings remain generic DPS. A future refinement needs actual coverage evidence before presenting an inferred specialization as fact.

## Read-only owner probe

This is optional live acceptance. Run the snippet in a trusted developer Lua console before and after clicking the native **Refresh**, then after TwichUI **Refresh**, and after switching views. It performs no search and prints only counts and field coverage, with no player names, zone names or GUIDs. Do not paste it into public chat. The WoW chat macro length limit is too short for this full snippet.

```lua
local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
local function Read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value, other = pcall(fn, ...)
    if not ok then return nil end
    return Plain(value), Plain(other)
end
local rawTotal, rawIDs = Read(C_LFGList.GetSearchResults)
local total, ids = Read(C_LFGList.GetFilteredSearchResults)
print("Raw total / IDs", rawTotal, type(rawIDs) == "table" and #rawIDs)
print("Browse total / IDs", total, type(ids) == "table" and #ids)
local stats = { results=0, solo=0, multi=0, leader=0, level=0, area=0, spec=0, roles=0, guid=0 }
if type(ids) == "table" then
    for _, rawID in ipairs(ids) do
        local id = Plain(rawID)
        if type(id) == "number" then
            local info = Read(C_LFGList.GetSearchResultInfo, id)
            if type(info) == "table" then
                stats.results = stats.results + 1
                local n = Plain(info.numMembers)
                local acts = Plain(info.activityIDs)
                if type(acts) == "table" and #acts > 1 then stats.multi = stats.multi + 1 end
                if type(Plain(info.partyGUID)) == "string" then stats.guid = stats.guid + 1 end
                if type(n) == "number" and n <= 1 then
                    stats.solo = stats.solo + 1
                    local p = Read(C_LFGList.GetSearchResultPlayerInfo, id, 1)
                    if type(p) == "table" then
                        for _, item in ipairs({ {"leader","name"}, {"level","level"}, {"area","areaName"}, {"spec","specName"}, {"roles","lfgRoles"} }) do
                            local v = Plain(p[item[2]])
                            if v ~= nil then stats[item[1]] = stats[item[1]] + 1 end
                        end
                    end
                end
            end
        end
    end
end
for _, key in ipairs({"results","solo","multi","leader","level","area","spec","roles","guid"}) do
    print("TwichUI LFG probe", key, stats[key])
end
```

Also compare one-dungeon and two-dungeon queries, including a Forever-added dungeon. If coverage is truncated or query-specific, record which query produced it. Test a second LFG addon initiating a search while TwichUI is open; no-query-ID events leave this an inherent attribution limit. Do not infer that a success event belongs to TwichUI merely because TwichUI is visible.

## Simulator evidence

The reviewed [before/after gallery](evidence/group-finder-polish/README.md) includes
both populated tabs, the picker, grouped filters, filtered empty, stale and small-scale views.

Run `bash tools/simlab/run.sh groupfinder` after activating the prepared environment. The runner stages the actual addon into the disposable lab and captures `groups`, `players`, `picker`, `filters`, `empty`, `stale`, and `small`, with per-pose stdout/stderr logs. An optional `default` pose captures at scale 1. The fixture supplies eleven groups and sixty-six recruits, including the actual-style spaced player name “Ezes Bubblydoom”, long realm-qualified names, localized activity names, hybrid players advertising multiple roles, two selected dungeons and a four-player party missing a healer. Refresh controls deliver synthetic native-shaped success/failure events.

The owner supplied in-game screenshots during polish. Those references establish that Forever player names can contain spaces and identify new dungeon names needing dedicated art; they also show the earlier large rows and verbose stale footer. The modified build has **not** been run in the native client in this session.

The **before** comparison is reproducible simulator evidence from the pre-polish Window at commit `8c5f2f96`, not an owner-provided in-game screenshot. Its SHA-256 is `837c6e4dca4d09756491e990804e62b657d8353790d5d5f040c2acd6125c2503`. The staged old addon was preserved before Window edits. Both before poses passed ten construction/state checks. Before and after group/player captures use the same synthetic records, 1626 × 968 viewport and 1.48 capture scale; the small pose uses a 1280 × 800 viewport and 0.75 scale. Normal fitted-scale construction happens before capture scaling.

| Measured layout | Before | After | Change |
| --- | --- | --- | --- |
| Window width | 1060 UI units | 920 UI units | 13.2% smaller |
| Window height | 630 UI units | 548 UI units | 13.0% smaller |
| Row height | 85 UI units | 42 UI units | 50.6% smaller |
| Fully visible result rows | 4 | 8 | Twice the capacity |
| Group fixture matches | 11 | 11 | Same records |
| Recruit fixture matches | 66 | 66 | Same records |

At the matched 1.48 capture scale, the frame changes from 1568.8 × 932.4 to 1361.6 × 811.0 rendered pixels, and row height from 125.8 to 62.2 pixels. These are simulator measurements; the owner screenshots have different crops and do not establish a matched native UI scale.

These are **simulator-tested handler/state checks**, not hardware or server evidence. The fixture sends no whisper or invite. Coverage includes query deduplication; local search and clear while preserving dungeons; failed-refresh snapshots, recovery, selection and scroll retention; level boundaries; multi-activity and multi-role recruits; structured picker/class/level/preset controls; implicit-all dungeon unchecking and explicit none; changed-selection status and contact reasons; menu viewport bounds; eight complete pooled rows; filtered-empty recovery; fresh actionable players with spaced names; and stale action gating. Custom-dungeon fixtures include Alcaz Prison, Blackmaw Hold, City of Dalaran, Excavation Site: Wetlands and the parenthesized Dire Maul activity name. Offline tests cover additional safety boundaries.

Screenshots are structural comparisons only: the simulator falls back from addon serif/sans fonts to its game font. This environment has no licensed game asset installation. Dungeon, crest, class and role artwork is packaged with TwichUI. Native font metrics, localized wrapping, texture fidelity, input, taint, secure actions and reload persistence remain **not tested**.

## Intentional visual differences

The shared frame keeps the references’ landscape proportions, roughly 64/36 content split, two filter rows, teal selection, amber rail and primary action. The compact pass intentionally replaces the original four large cards with eight dense result rows and reduces the frame dimensions. It uses TwichUI's production crest, class shields and role artwork rather than duplicating the mockup's crest, priest sun and green healer cross. Twenty-six mapped dungeons receive original framed doorway artwork in 32, 64 and 128 pixel sizes (78 packaged TGAs), including Alcaz Prison, Blackmaw Hold, City of Dalaran and Excavation Site: Wetlands identified in the owner screenshots. Unmatched activities retain the existing painted entrance fallback. Source artwork and packaging details are recorded in [the asset note](../assets/groupfinder-art.md).

The implementation uses the addon's existing CraftLook material sheets and Spectral/Alegreya fonts. Simulator captures substitute a game font, so they cannot establish exact serif appearance or localized text fit. Menus provide the additional filters and arbitrary listed dungeons without expanding the mockups’ main surface.

## Native acceptance

1. From a clean login with native finder unloaded, open Group Finder, enter TwichUI, close with Escape and reopen. Return with **Blizzard Browse**. Confirm creation, edit, delist and Who still work in the native view, and the opt-in zone setting continues to affect Blizzard rows.
2. Click Refresh with two dungeons selected (including a Forever-added dungeon), compare coverage with native Browse, and verify no search occurs from typing, tab changes or the footer age timer. Retry after a failed search; last-good rows should remain but invalid entries must not be actionable.
3. Verify groups filter remaining role slots and recruits filter advertised roles. Change party roles/leadership and fill the party; Fill missing roles and Invite must respond. Check unknown party roles leave manual filtering available.
4. With an adjacent recruit visible, select a listing and observe it delist or be replaced. Inspect disabled Whisper and Invite controls without contacting anyone. Confirm stale or recycled results cannot target a different player. Whisper opens the game's input; Invite requires a deliberate click and current authority. Check session contact marks only appear for identities the client can establish.
5. Save named presets in both modes, reload, load/remove them, and test a preset containing an unavailable activity. Verify custom player levels remain separate from suggested dungeon levels.
6. Check scrolling, selected-row retention, long/localized names, the two filter rows, dropdown boundaries and buttons at default and smaller supported UI scales. Compare both modes to the supplied references using the real fonts and assets.
7. Refresh in another LFG addon and native Browse during an in-flight TwichUI query. Confirm shared-result changes make stale selections safe; record that no server query ID exists.
