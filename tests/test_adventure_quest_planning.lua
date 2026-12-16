-- Quest IDs, progress states and authentic map/waypoint boundaries.
dofile(TESTS .. "harness.lua")
local c = MakeClient("Moofasa", { "!!!TwichUI" })
local function Load(name)
    local chunk = assert(loadfile(ROOT .. "adventure/" .. name .. ".lua"))
    setfenv(chunk, c)
    chunk()
end
for _, name in ipairs({ "Store", "Ids", "Content", "data/Dungeons1", "data/Dungeons2", "data/Raids",
    "data/Forever", "data/Availability", "data/ForeverCatalog", "data/QuestPlanning", "Items", "Loot", "Runs", "Readiness", "Recommend", "UI" }) do
    Load(name)
end
local A = c.TwichUI.Adventure
A.Store.Load()
A.Window = { Register = function() end }
Load("QuestGraph")
Load("data/Cartography")
Load("Cartography")
Load("Journal")
local J, C = A.Journal, A.Content
c.UnitLevel = function() return 15 end
local side = "Horde"
c.UnitFactionGroup = function() return side end
c.C_QuestLog = { GetNumQuestLogEntries = function() return 0 end, IsQuestFlaggedCompleted = function() return false end }

local rfc, hall, dalaran = C.Instance(389), C.Instance(3065), C.Instance(2959)
local function Quest(inst, id)
    for _, row in ipairs(J.QuestRows(inst)) do
        if row.id == id then return row end
    end
    error("Missing quest " .. id)
end
assert(A.Readiness.QuestDone(5727) == false, "false is a readable incomplete state")
local slaying = Quest(rfc, 5761)
assert(slaying.missing == 5727 and slaying.status == "Prerequisite ahead")
local chain = J.QuestChainSteps(slaying)
assert(#chain == 2 and chain[1].entry.instance == rfc and chain[1].id == 5727 and chain[1].progress == "Incomplete")
assert(chain[2].id == 5726 and chain[2].label == "Earlier requirement")
assert(J.QuestAction(slaying).entry.quest.id == 5726, "the next step follows verified transitive requirements")
assert(chain[1].title:find("Hidden Enemies", 1, true) and chain[1].title:find("Part 2 of 5", 1, true))
local hidden = Quest(rfc, 5727)
assert(hidden.related and hidden.start == "Thrall" and hidden.turnIn == "Thrall" and hidden.startItem == nil)
assert(hidden.startPoint[1] == 1454 and hidden.startPoint[2] == .32)
local chapterCount = 0
for _, row in ipairs(J.QuestRows(rfc)) do
    if row.name:find("Hidden Enemies", 1, true) then
        assert(row.id and row.name ~= "Hidden Enemies", "the chapter has an exact quest ID and step label")
        chapterCount = chapterCount + 1
    end
end
assert(chapterCount == 5, "the generic old quest and its sourced ID resolve to one chapter")
do
    local check = c.C_QuestLog.IsQuestFlaggedCompleted
    c.C_QuestLog.IsQuestFlaggedCompleted = function(id) return id >= 5726 and id <= 5730 end
    local part = 0
    for _, row in ipairs(J.QuestRows(rfc)) do
        if row.name:find("Hidden Enemies", 1, true) then
            part = part + 1
            assert(row.id == 5725 + part and row.name == ("Hidden Enemies · Part %d of 5"):format(part),
                "chapters in the same category use consistent labels and quest-chain order")
        end
    end
    assert(part == 5)
    c.C_QuestLog.IsQuestFlaggedCompleted = check
end
chain = J.QuestChainSteps(hidden)
assert(chain[1].id == 5726 and chain[1].label == "Required first" and chain[2].id == 5728 and chain[2].label == "Follow-up")

c.C_QuestLog.IsQuestFlaggedCompleted = function() error("unavailable") end
assert(A.Readiness.QuestDone(5727) == nil)
slaying = Quest(rfc, 5761)
assert(slaying.missing == nil and slaying.unresolved == 5727 and slaying.status == "Prerequisite status unknown")
assert(J.QuestChainSteps(slaying)[1].progress == "Progress unknown")
c.C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 5727 end
assert(Quest(rfc, 5761).missing == nil and J.QuestChainSteps(Quest(rfc, 5761))[1].progress == "Completed")

local hallQuest = Quest(hall, 96393)
assert(hallQuest.state == "unavailable" and hallQuest.status == "Alliance only" and hallQuest.missing == nil, "faction eligibility takes priority")
local underground = Quest(hall, 96391)
assert(underground.startItem == 274268 and underground.startPoint[1] == 1426 and underground.turnIn == "Earthseer Farsen")
assert(underground.endPoint[2] == .648 and J.QuestChainSteps(hallQuest)[1].entry.quest.id == 96391)
local fixed, choices, fixedLive, choicesLive = J.QuestRewards(nil, hallQuest)
assert(#fixed == 0 and #choices == 3 and choices[1][1] == 279894 and not fixedLive and not choicesLive)
c.GetNumQuestLogRewards = function(id) assert(id == 96393); return 1 end
c.GetQuestLogRewardInfo = function(i, id) assert(i == 1 and id == 96393); return "Native fixed reward", 1, 2, 3, true, 279897 end
fixed, choices, fixedLive, choicesLive = J.QuestRewards(96393, hallQuest)
assert(#fixed == 1 and fixed[1][1] == 279897 and fixed[1][2] == 2 and #choices == 3 and fixedLive and not choicesLive)
assert(J.QuestEntry(92432).instance == dalaran and J.QuestEntry(544).data.startPoint[1] == 1424)

c.C_QuestLog.GetNextWaypoint = function(id) assert(id == 96393); return 1455, .33, .44 end
c.C_QuestLog.GetNextWaypointText = function(id) assert(id == 96393); return "Enter Old Ironforge" end
local activePoint, activeHint = J.ActiveQuestPoint(96393)
assert(activePoint[3] == .44 and activeHint == "Enter Old Ironforge")
local starter, receiver = { 1426, .648, .584 }, { 1455, .44, .56 }
local plan = J.QuestWaypointPlan({ logID = 96393, rank = 0, startPoint = starter, endPoint = receiver })
assert(plan.pickup == nil and plan.path[2] == .33 and plan.hint == "Enter Old Ironforge" and plan.finish == receiver,
    "next travel step is separate from the final hand-in location")
local action = J.QuestAction({ logID = 96393, state = "turnin", endPoint = receiver, turnIn = "Gorbold" })
assert(action.kind == "quest waypoint" and action.pointSource == "Quest log waypoint"
    and action.point[2] == .33 and action.title == "Return to Gorbold")
action = J.QuestAction({ logID = 96393, state = "turnin", endPoint = action.point, turnIn = "Gorbold" })
assert(action.kind == "turn-in" and action.pointSource == nil, "a direct hand-in keeps its turn-in label")
plan = J.QuestWaypointPlan({ logID = 96393, rank = 1, startPoint = starter, endPoint = { 1455, .33, .44 } })
assert(plan.pickup == nil and plan.path and not plan.finish, "the same current path and hand-in point get one action")
plan = J.QuestWaypointPlan({ rank = 3, startPoint = { 1454, .496, .506 }, endPoint = { 1454, .4962, .5056 } })
assert(plan.shared and plan.pickup[1] == 1454 and not plan.path and not plan.finish, "same displayed location gets one action")
plan = J.QuestWaypointPlan({ rank = 2, startPoint = { 1454, .496, .506 }, endPoint = { 1455, .4962, .5056 } })
assert(not plan.shared and plan.pickup[1] == 1454 and plan.finish[1] == 1455, "same coordinates across maps remain distinct")
c.C_QuestLog.GetNextWaypoint = function() return 1455, 0, 0 end
assert(J.ActiveQuestPoint(96393) == nil, "the zero sentinel has no waypoint")
-- Every checklist category comes from positive native facts or a documented gate.
c.C_QuestLog.IsOnQuest = function(id) return id == 5722 or id == 5723 end
c.C_QuestLog.ReadyForTurnIn = function(id) return id == 5723 end
c.C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 5728 end
c.C_QuestLog.GetQuestObjectives = function(id)
    if id == 5722 then return { { text = "Find Maur", finished = true }, { text = "Recover the satchel", finished = false } } end
    if id == 5723 then return { { text = "Collect 8 emblems", finished = true, numFulfilled = 8, numRequired = 8 } } end
end
c.C_QuestLine = { GetAvailableQuestLines = function(map)
    return map == 1454 and { { questID = 5726, isQuestStart = true }, { questID = 5761, isQuestStart = false } } or {}
end }
local checklist = J.QuestRows(rfc)
local lines, counts = J.QuestChecklist(checklist, "", { locked = true }, false)
assert(counts.turnin and counts.active and counts.available and counts.locked and counts.complete and counts.unknown)
assert(lines[1].heading == "Ready to Turn In" and lines[2].id == 5723)
assert(Quest(rfc, 5722).objectivesDone == 1)
assert(J.QuestProgressText(Quest(rfc, 5722)) == "1/2 objectives")
assert(J.QuestProgress(Quest(rfc, 5722)) == .5, "compound progress measures completed objectives")
assert(J.QuestProgressText(Quest(rfc, 5723)) == "8/8", "one counted objective preserves the exact client total")
local single = { label = "Collect Deviate Hides: 4/20", have = 4, need = 20 }
local activeStep = J.QuestAction({ state = "active", objectives = { single } })
assert(activeStep.title == single.label and activeStep.shownObjective == single and activeStep.progressKnown,
    "the exact native objective is the next step when there is just one")
local multiStep = J.QuestAction({ state = "active", objectives = { single, { label = "Find the druid" } } })
assert(multiStep.title == "Finish the current objectives" and not multiStep.shownObjective,
    "multiple objectives retain the full checklist")
assert(J.QuestProgress({ objectives = { { have = 4, need = 20 } } }) == .2)
assert(J.QuestProgress({ objectives = { { have = 500, need = 20 } } }) == 1)
assert(J.QuestProgress({ objectives = {} }) == nil and J.QuestProgress({}) == nil, "missing objectives leave the progress rail hidden")
assert(Quest(rfc, 5726).state == "available" and Quest(rfc, 5727).state == "locked")
assert(Quest(rfc, 5761).state ~= "available", "a map quest line does not prove a pickup unless marked as a quest start")
for _, line in ipairs(lines) do
    assert(line.state ~= "complete" and (line.state ~= "locked" or line.heading), "collapsed and hidden states suppress their rows")
end
local match = J.QuestChecklist(checklist, "hidden enemies", {}, true)
assert(#match > 1 and match[1].heading)
assert(J.SelectQuest(checklist, 5728, nil, "", false, false).id == 5723, "hiding completed quests also leaves their detail view")
assert(J.SelectQuest(checklist, 5728, nil, "", false, true).id == 5728, "an exact contextual link can reveal a completed quest")
local hidden, _, hiddenCompleted = J.QuestChecklist(checklist, "hidden enemies", {}, false)
assert(#hidden > 0 and hiddenCompleted == 1, "search distinguishes matching hidden completions from absent quests")
assert(J.QuestAction(Quest(rfc, 5727)).entry.quest.id == 5726, "a blocked pickup leads to its exact prerequisite")
assert(J.QuestAction(Quest(rfc, 5726)).kind == "pickup")
assert(J.QuestAction(Quest(rfc, 5723)).kind == "turn-in")
c.GetQuestLogRewardXP = function(id) return id == 5722 and 420 or 0 end
c.GetQuestLogRewardMoney = function(id) return id == 5722 and 125 or 0 end
local summary = J.QuestRewardSummary(5722)
assert(summary[1] == "420 XP" and summary[2] == "1s 25c" and #J.QuestRewardSummary(5723) == 0)
local feeQuest = Quest(C.Instance(229), 5067)
local feeRewards, fee = J.QuestRewardSummary(nil, feeQuest)
assert(#feeRewards == 0 and fee == "50g 00s" and feeQuest.fixed[1][1] == 12756,
    "the scoped 71427 quest separates a listed crafting fee from the item reward")
local _, inLogFee = J.QuestRewardSummary(5067, feeQuest)
assert(inLogFee == fee, "a zero native payout does not erase a listed fee")
local wildKing = Quest(C.Instance(2981), 99602)
assert(wildKing.name == "The Wild King Must Die" and wildKing.fixed[1][1] == 294110
    and Quest(C.Instance(2981), 99600).next == 99602 and not wildKing.requires,
    "the exact Hyjal follow-up and reward are supplemental evidence, not a new hard gate")

-- Forever's Wailing Caverns quests should appear once per identity. Breadcrumbs
-- remain explorable without becoming a false completion gate on the main chain.
local wailing = C.Instance(43)
c.C_QuestLog.IsQuestFlaggedCompleted = function() return false end
c.C_QuestLine.GetAvailableQuestLines = function() return {} end
local leaders = Quest(wailing, 914)
assert(leaders.min == 10 and leaders.state == "locked" and leaders.missing == 1490)
local nextStep = J.QuestAction(leaders)
assert(nextStep.entry.quest.id == 870 and nextStep.name == "Tonga Runetotem"
    and nextStep.point[1] == 1413 and nextStep.point[2] == .5226)
assert(nextStep.portrait[1] == 3448 and nextStep.portrait[2] == 3914, "the prerequisite guidance uses the exact giver's portrait")
assert(J.QuestEntry(886).data.next == 870 and J.QuestEntry(870).requires == nil)
local wailingChain = J.QuestChainSteps(leaders)
assert(#wailingChain == 5 and wailingChain[5].id == 870, "all five required steps are visible")
do
    local complete, ready, nextWaypoint = c.C_QuestLog.IsQuestFlaggedCompleted, c.C_QuestLog.ReadyForTurnIn,
        c.C_QuestLog.GetNextWaypoint
    c.C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 870 or id == 877 end
    c.C_QuestLog.ReadyForTurnIn = function(id) return id == 880 end
    local adjusted = Quest(wailing, 914)
    local turnIn = J.QuestAction(adjusted)
    assert(turnIn.title == "Turn in Altered Beings first" and turnIn.entry.quest.id == 880
        and turnIn.kind == "turn-in" and turnIn.point[1] == 1413 and turnIn.point[2] == .5226
        and turnIn.note == "Return to Tonga Runetotem.", "ready prerequisite points directly to the verified receiver")
    c.C_QuestLog.GetNextWaypoint = function(id) assert(id == 880); return 1413, .43, .59 end
    c.C_QuestLog.GetNextWaypointText = function(id) assert(id == 880); return "Take the Crossroads road" end
    turnIn = J.QuestAction(adjusted)
    assert(turnIn.kind == "quest waypoint" and turnIn.point[3] == .59 and turnIn.note == "Take the Crossroads road",
        "a distinct live waypoint takes precedence over the final receiver")
    c.C_QuestLog.IsQuestFlaggedCompleted, c.C_QuestLog.ReadyForTurnIn, c.C_QuestLog.GetNextWaypoint = complete, ready, nextWaypoint
end
assert(J.QuestAction(Quest(wailing, 1491)).entry.quest.id == 865)
assert(J.QuestAction(Quest(wailing, 1491)).name == "Mebok Mizzyrix")
local docks = Quest(wailing, 959)
assert(docks.startPoint[2] == .631)
local referenced = J.QuestRewardSummary(nil, docks)
assert(referenced[1] == "XP varies by level" and referenced[2] == "10s 00c")
assert(#J.QuestRewardSummary(5723, docks) == 0, "current native zero takes priority over the reference")
local shard = Quest(wailing, 6981)
assert(shard.state == "locked" and shard.startItem == 10441 and shard.start == nil and shard.startPoint == nil)
assert(shard.turnIn == "Falla Sagewind" and shard.endPoint[2] == .482)
assert(not shard.startPortrait and shard.turnInPortrait[1] == 8418, "an item starter never inherits the receiver's portrait")
assert(J.QuestAction(shard).title == "Obtain Glowing Shard" and J.QuestAction(shard).sourceItem == 10441,
    "an uncollected item starter offers its precise loot sources")
c.C_Item = { GetItemCount = function(id) return id == 10441 and 1 or 0 end }
shard = Quest(wailing, 6981)
assert(shard.hasStarter and J.QuestAction(shard).title == "Use Glowing Shard" and not J.QuestAction(shard).sourceItem)
assert(Quest(wailing, 3369).startItem == nil and Quest(wailing, 3369).start == "Falla Sagewind",
    "quest materials do not replace the NPC starter")
local names = {}
for _, row in ipairs(J.QuestRows(wailing)) do
    assert(row.id and not names[row.name], "each Wailing Caverns quest has an exact ID and one checklist row")
    names[row.name] = true
end
c.C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 1486 end
c.C_QuestLog.IsRepeatableQuest = function(id) return id == 1486 end
assert(Quest(wailing, 1486).state == "unknown", "an old completion does not establish repeatable availability")
c.C_GossipInfo = { GetAvailableQuests = function() return { { questID = 1486 } } end }
assert(Quest(wailing, 1486).state == "available", "a live exact NPC offer confirms pickup")
local filtered = J.QuestChecklist(J.QuestRows(wailing), "in nightmares", { unavailable = true }, false)
assert(filtered[#filtered].id ~= nil, "an exact search can surface a collapsed opposite-faction result")
local unavailable = { id = 914, name = "Leaders of the Fang", state = "unavailable" }
assert(J.SelectQuest({ unavailable }, nil, nil, "leaders", false, false) == unavailable,
    "an opposite-faction result still explains its availability")
local people = J.QuestChecklist(J.QuestRows(wailing), "tonga runetotem", {}, true)
local foundPickup, foundReturn = false, false
for _, row in ipairs(people) do
    if row.id == 870 then foundPickup = true end
    if row.id == 880 then foundReturn = true end
end
assert(foundPickup and foundReturn, "a person search matches both pickups and turn-ins")
do
    -- A Catalog entry without a pickup location can use a current-map marker only
    -- when the client labels that exact ID as an offer and identifies its map.
    local unlocated = { id = 99998, name = "Quest test cave", quests = { { id = 991234, name = "Unknown pickup" } } }
    local function Offer(map, quest, progress)
        return { questID = quest, isQuestStart = true, inProgress = progress, startMapID = map, x = .41, y = .22 }
    end
    c.C_Map = { GetBestMapForUnit = function() return 1440 end }
    c.C_QuestLine.GetAvailableQuestLines = function(map)
        return map == 1440 and { Offer(1440, 991234), Offer(1440, 908) } or {}
    end
    local nativeOffer = Quest(unlocated, 991234)
    assert(nativeOffer.state == "available" and nativeOffer.startPoint[1] == 1440 and nativeOffer.startPoint[2] == .41
        and J.QuestAction(nativeOffer).pointSource == "Quest map pickup", "verified map offer fills only a missing pickup point")
    assert(Quest(C.Instance(48), 908).startPoint[2] == .116, "a verified reference giver remains at its known position")
    c.C_QuestLine.GetAvailableQuestLines = function(map)
        return map == 1440 and { Offer(1440, 991234, true) } or {}
    end
    assert(Quest(unlocated, 991234).state ~= "available", "a marker for an in-progress quest does not prove a pickup")
    c.C_QuestLine.GetAvailableQuestLines = function(map)
        return map == 1440 and { Offer(1456, 991234) } or {}
    end
    assert(Quest(unlocated, 991234).startPoint == nil, "mismatched map coordinates never become a pickup waypoint")
end

-- Use the production local-pin store; the client APIs and route driver's public
-- contract are fixture boundaries. Native success requires coordinate readback.
local loadPins = assert(loadfile(ROOT .. "pins/Pins.lua"))
c.TwichUIDB = {}
setfenv(loadPins, c); loadPins()
local pins = c.TwichUI.Pins
c.TwichUI.Enabled = function(_, key) return key == "partyPins" end
local native, setters, clears, tracked, route, otherTracking = nil, 0, 0, 0, nil, false
local function ClientPoint(map, x, y)
    return { uiMapID = map, position = { x = x, y = y, GetXY = function(self) return self.x, self.y end } }
end
c.UiMapPoint = { CreateFromCoordinates = ClientPoint }
local accepts, readback, canNavigate = true, true, true
c.C_Map = {
    GetMapInfo = function(map) if map == 1454 or map == 1455 then return { name = "City" } end end,
    CanSetUserWaypointOnMap = function() return true end,
    SetUserWaypoint = function(point) setters = setters + 1; if accepts and readback then native = point end; return accepts end,
    GetUserWaypoint = function() return native end,
    HasUserWaypoint = function() return native ~= nil end,
    ClearUserWaypoint = function() clears = clears + 1; native = nil end,
}
c.C_SuperTrack = {
    SetSuperTrackedUserWaypoint = function(value) assert(value); tracked = tracked + 1 end,
    IsSuperTrackingUserWaypoint = function() return tracked > 0 end,
    IsSuperTrackingAnything = function() return otherTracking end,
}
c.TwichUI.Nav = {
    CanNavigate = function() return canNavigate end,
    StartAt = function(map, x, y, name, source)
        route = { state = "planning", dest = { map = map, x = x, y = y, name = name, source = source } }
        return true
    end,
    Snapshot = function() return route end,
    Stop = function() route = nil end,
}
local first, destination = { 1455, .33, .44 }, { 1454, .48, .57 }
local personal = assert(pins.AddLocal({ map = 1455, x = 2000, y = 3000, name = "Keep my pin", kept = true }))
assert(J.QuestWaypointMode(first) == "navigate" and setters == 0 and pins.LocalCount() == 1)
local ok, result = J.QuestWaypoint(first, "Ironforge")
assert(ok and result.pin and result.native and result.navigating and result.tracked)
local pin = pins.FindLocal(result.pin)
assert(pin.map == 1455 and pin.x == 3300 and pin.y == 4400 and route.dest.name == "Ironforge")
local id = result.pin
ok, result = J.QuestWaypoint(destination, "Orgrimmar")
assert(ok and result.pin == id and pins.LocalCount() == 2 and pins.FindLocal(id).map == 1454)
assert(native.uiMapID == 1454 and route.dest.map == 1454 and setters == 2)
assert(J.CancelQuestWaypoint() and not native and not route and clears == 1 and not pins.FindLocal(id))
assert(pins.FindLocal(personal.id) == personal, "cancelling guidance preserves unrelated kept pins")

native = ClientPoint(1455, .2, .3)
local originalRoute = { state = "planning", dest = { map = 1455, x = .2, y = .3, source = "map" } }
route = originalRoute
local viewed
c.C_Map.OpenWorldMap = function(map) viewed = map end
assert(J.CanViewQuestMap(destination) and J.ViewQuestMap(destination) and viewed == 1454)
assert(route == originalRoute and setters == 2 and pins.LocalCount() == 1,
    "opening the world map has no navigation or pin side effects")
assert(J.QuestWaypointMode(destination) == "switch" and J.QuestWaypointMode(destination, true) == "pin",
    "switching a route is explicit and a mark remains available")
ok, result = J.QuestWaypoint(destination, "Orgrimmar", "mark")
assert(ok and result.keptRoute and result.keptNative and route == originalRoute and setters == 2,
    "an inline pin preserves existing TwichUI guidance as well as the player's native waypoint")
assert(J.CancelQuestWaypoint() and route == originalRoute)
ok, result = J.QuestWaypoint(destination, "Orgrimmar")
assert(ok and result.keptNative and not result.native and result.keptRoute and route == originalRoute and setters == 2,
    "implicit guidance will not replace a running route or a manually placed waypoint")
ok, result = J.QuestWaypoint(destination, "Orgrimmar", "switch")
assert(ok and result.navigating and route.dest.source == "adventure-quest" and native.position.x == .2,
    "an explicitly switched route changes only TwichUI guidance")
route = { dest = { map = 1454, x = .48, y = .57, source = "map" } }
assert(J.CancelQuestWaypoint() and native.position.x == .2 and route.dest.source == "map" and clears == 1)
native, route, readback = nil, nil, false
ok, result = J.QuestWaypoint(first, "Ironforge")
assert(ok and result.pin and result.navigating and not result.native, "an API return without readback cannot confirm a native marker")
assert(J.CancelQuestWaypoint() and clears == 1)

otherTracking, readback = true, true
local earlierTracking = tracked
ok, result = J.QuestWaypoint(destination, "Orgrimmar")
assert(ok and result.native and result.keptTracking and tracked == earlierTracking,
    "setting a quest waypoint preserves unrelated native tracking")
assert(J.CancelQuestWaypoint())

assert(not J.QuestWaypoint({ 1455, 0, 0 }, "Unknown"))
assert(J.QuestWaypointMode(nil) == nil)
c.InCombatLockdown = function() return true end
ok, result = J.QuestWaypoint(first, "Ironforge")
assert(not ok and result == "combat" and pins.LocalCount() == 1)
assert(not J.ViewQuestMap(first) and viewed == 1454, "the map shortcut respects combat restrictions")
c.InCombatLockdown = nil
canNavigate, accepts = false, false
c.TwichUI.Enabled = function() return false end
ok, result = J.QuestWaypoint(first, "Ironforge")
assert(not ok and result == "unavailable" and not J.QuestTravel() and pins.LocalCount() == 1)

-- Unrelated world maps and missing textures cannot be interpreted as an interior.
local public, stale, interior = 1455, 12, 99
c.C_Map.GetMapInfo = function(map)
    if map == public then return { name = "Ironforge", mapType = 3 } end
    if map == stale or map == interior then return { name = "The Hall of Thanes", mapType = 4 } end
end
c.C_Map.GetMapArtLayers = function(id)
    if id == interior then return { { layerWidth = 2, layerHeight = 2, tileWidth = 2, tileHeight = 2 } } end
end
c.C_Map.GetMapArtLayerTextures = function(id) assert(id == interior); return { 128 } end
c.C_EncounterJournal = { GetInstanceForGameMap = function() return 3 end }
c.EJ_GetInstanceInfo = function() return nil, nil, nil, nil, nil, nil, stale end
c.GetInstanceInfo = function() return nil, "party", nil, nil, nil, nil, nil, 3065 end
c.C_Map.GetBestMapForUnit = function() return interior end
assert(J.ApproachMap(hall) == public)
assert(J.MapData(hall).floors[1][1] == interior, "a stale journal entry does not block matching in-instance tiles")
c.GetInstanceInfo = function() return nil, "party", nil, nil, nil, nil, nil, 389 end
assert(J.MapData(hall) == nil, "never use another dungeon's map")
c.GetInstanceInfo = function() return nil, "party", nil, nil, nil, nil, nil, 3065 end
c.C_Map.GetBestMapForUnit = function() return public end
assert(J.MapData(hall) == nil, "the exterior is never shown as an interior")
local noInterior, approachID, approachName, approachFloor = J.MapPresentation(hall)
assert(noInterior == nil and approachID == public and approachName == "Ironforge" and approachFloor == nil)
c.C_Map.GetMapArtLayers = function(id)
    if id == public then return { { layerWidth = 4, layerHeight = 2, tileWidth = 2, tileHeight = 2 } } end
end
c.C_Map.GetMapArtLayerTextures = function(id) assert(id == public); return { 211, 212 } end
noInterior, approachID, approachName, approachFloor = J.MapPresentation(hall)
assert(noInterior == nil and approachID == public and approachFloor[3][2] == 212,
    "verified exterior tiles are available without claiming an interior")
c.C_Map.GetMapArtLayerTextures = function() return { 211 } end
assert(select(4, J.MapPresentation(hall)) == nil, "partial tile data keeps the ordinary map fallback")
print("adventure quest planning: OK")
