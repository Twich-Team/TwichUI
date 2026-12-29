dofile(TESTS .. "harness.lua")

local function Client(db, history)
    local c = MakeClient("Moofasa", { "!!!TwichUI" })
    c.TwichUIDB, c.TwichUIAdventureDB = db, history
    local R = c.TwichUI
    local function Load(name)
        local chunk = assert(loadfile(ROOT .. "adventure/" .. name .. ".lua"))
        setfenv(chunk, c)
        chunk()
    end
    Load("Store")
    local A = R.Adventure
    A.UI = { Art = function(id) return id end, Duration = tostring, STAR = "star", DONE = "done", TODO = "todo" }
    Load("TrackerLayout")
    local current
    A.Runs = { Current = function() return current end, Elapsed = function(run) return run.elapsed end }
    A.Tracker = { Snapshot = function(run)
        local data = {}
        for key, value in pairs(run) do data[key] = value end
        return data
    end }
    A.active = true
    Load("Broker")
    return c, A, function(run, inside) current, A.Runs.inside = run, inside end
end

local settings = { ui = { adventure = {
    trackerCompact = true, trackerOpacity = 0, trackerScale = 1.3, trackerX = 100, trackerY = -50,
    trackerEmblem = false, trackerProgress = false, statGold = false, statWipes = true,
} } }
local history = { runs = { { id = 8, name = "Recorded run" } } }
local c, A, SetRun = Client(settings, history)
local L, S, B = A.TrackerLayout, A.Store, A.Broker
A.Content = { Instance = function()
    return { bosses = { { name = "First" }, { name = "Second" }, { name = "Third" }, { name = "Final" } } }
end }
local start, middle, completed = L.Preview("Start of run"), L.Preview(), L.Preview("Final boss defeated")
assert(start.killed == 0 and start.nextBoss == "First" and not start.bosses[1].kill)
assert(middle.killed == 2 and middle.nextBoss == "Third" and middle.route and middle.bosses[2].kill)
assert(completed.killed == 4 and not completed.nextBoss and not completed.route and completed.bosses[4].kill)
assert(not S.Get("trackerLayout") and not S.Get("trackerBrokerLayout"), "changing example stages is independent of configuration")
local migrated, edited = L.Get("floating")
assert(not migrated.single and not edited and not S.Get("trackerLayout"))
-- shipped default: the "During run" layout
local want = { "map", "portraits", "wish", "gold", "wipes", "deaths", "time" }
assert(#migrated.items == #want and migrated.spacing == 8 and migrated.align == "Left")
for i, id in ipairs(want) do assert(migrated.items[i].id == id and migrated.items[i].row == 1) end
assert(migrated.items[2].count == 7 and migrated.items[1].align == "Left" and migrated.items[3].align == "Right")
for _, preset in ipairs(L.PRESETS) do
    if preset ~= "Custom" then
        local layout = assert(L.Preset(preset))
        assert(layout.preset == preset and #layout.items >= 3)
    end
end
local tank = L.Preset("Tank")
assert(not L.Move(tank, "name", "portraits", 1) and tank.preset == "Tank",
    "dropping a component back into the same position preserves the preset")
local single = L.Preset("Compact")
assert(not L.Move(single, "time") and single.preset == "Compact",
    "dropping the last component at the end does not turn a preset into Custom")
assert(L.Move(single, "emblem", "portraits", 1) and single.items[3].id == "emblem")
assert(L.Move(single, "emblem", "portraits", 3) and single.items[3].row == 3,
    "dropping at the same list position is still a change if the layout row changed")
assert(L.Move(tank, "quests", "route", 4))
assert(not L.Move(tank, "quests", "quests"))
local _, quests = L.Index(tank, "quests")
quests.label, quests.icon, quests.visible, quests.size = true, false, false, 125
assert(L.Save("floating", tank))
local changed = L.Get("floating")
assert(changed.preset == "Custom" and #L.Rows(changed)[2] == 1 and L.Rows(changed)[4] == nil)
assert(L.Get("broker").preset == "Minimal")
assert(L.Save("floating", L.Preset("Minimal")) and L.Get("floating").preset == "Minimal")
assert(L.Custom("floating").preset == "Custom" and L.Index(L.Custom("floating"), "quests"))
assert(L.Save("floating", L.Custom("floating")))
assert(L.Save("broker", L.Preset("Questing")))
local _, reload = Client(settings, history)
local reloadLayout, isEdited = reload.TrackerLayout.Get("floating")
assert(isEdited and reloadLayout.preset == "Custom")
local _, reloadedQuest = reload.TrackerLayout.Index(reloadLayout, "quests")
assert(reloadedQuest.row == 4 and reloadedQuest.size == 125 and reloadedQuest.label and not reloadedQuest.icon and not reloadedQuest.visible)
assert(reload.TrackerLayout.Get("broker").preset == "Questing")
assert(reload.Store.Get("trackerOpacity") == 0 and reload.Store.Get("trackerX") == 100)
assert(c.TwichUIAdventureDB == history and history.runs[1].name == "Recorded run")
local previousBroker = S.Get("trackerBrokerLayout")
assert(not L.Save("broker", { version = 9 }) and S.Get("trackerBrokerLayout") == previousBroker,
    "saving an unsupported layout cannot reset the visible layout")
local futureCustom = { version = 9 }
assert(S.Set("trackerBrokerCustomLayout", futureCustom) and L.Save("broker", tank))
assert(S.Get("trackerBrokerCustomLayout") == futureCustom and L.Get("broker").preset == "Custom",
    "edits to a supported active layout preserve the archived future layout")
assert(L.Save("broker", L.Preset("Questing")))
assert(S.Set("trackerLayout", { version = 9 }) and not L.Save("floating", tank) and S.Get("trackerLayout").version == 9)
local fractured = L.Normalize({ version = 1, spacing = 999, items = {
    { id = "time", row = 0, size = 0, align = "other", count = 8 }, { id = "time" }, { id = "invalid" },
} })
assert(fractured.spacing == 8 and #fractured.items == 1)
assert(fractured.items[1].row == 1 and fractured.items[1].size == 100 and fractured.items[1].count == 5)

-- Combat Lens may be the only tracker consumer. No LDB object or extra
-- scheduler is needed, and a completed/abandoned run releases the ticker.
do
    local client, adventure, setRun = Client({ ui = {} }, {})
    local broker = adventure.Broker
    local tick, started, last, updates = nil, 0, nil, 0
    client.C_Timer = { NewTicker = function(seconds, callback)
        assert(seconds == 1 and not tick)
        tick, started = callback, started + 1
        return { Cancel = function() tick = nil end }
    end }
    local stop = broker.ObserveTracker(function(data) last = data and data.time; updates = updates + 1 end)
    assert(not last and not tick and not broker.TrackerExists())
    local dungeon = { name = "Instance", state = "active", kind = "dungeon", time = "0:01", elapsed = 2 }
    setRun(dungeon, true)
    broker.UpdateTracker()
    assert(last == "0:01" and tick)
    local other = broker.ObserveTracker(function() end)
    tick()
    assert(last == "2" and started == 1)
    other()
    assert(tick, "first observer still owns elapsed time")
    setRun(dungeon, false)
    broker.UpdateTracker()
    assert(not last and not tick)
    setRun(dungeon, true)
    broker.UpdateTracker()
    assert(tick)
    stop(); stop()
    local count = updates
    broker.UpdateTracker()
    assert(not tick and updates == count, "no callback or ticker after last release")
    client.TwichUI.Adventure.Store.Get = function(key) if key == "trackerBrokerShown" then return false end end
    assert(broker.TrackerState() == "hidden")
    local independent = broker.ObserveTracker(function(data) last = data and data.time end, true)
    assert(last == "0:01" and tick and broker.TrackerState() == "hidden", "the independent feed leaves the broker hidden")
    independent()
    assert(not tick)
end

local objects, onAttribute = {}, nil
B.RefreshTracker({ NewDataObject = function(_, name, data)
    -- LibDataBroker publishes only actual attribute changes, not every assignment.
    local proxy = setmetatable({}, { __index = data, __newindex = function(_, key, value)
        if data[key] == value then return end
        data[key] = value
        if onAttribute then onAttribute(key) end
    end })
    objects[name] = proxy
    return proxy
end })
local broker = assert(objects["TwichUI Dungeon Tracker"])
assert(B.TrackerExists() and broker.hidden and broker.text == "")
S.Set("trackerBrokerOutside", true)
assert(not broker.hidden and broker.text == "No active dungeon")
S.Set("trackerBrokerOutside", false)
local run = { name = "Example", kind = "dungeon", state = "active", killed = 1, required = 2,
    time = "03:42", xp = "123", quests = "1/2", wish = "9", bosses = { { kill = true }, {} }, route = "First pull" }
SetRun(run, true)
B.UpdateTracker()
assert(not broker.hidden and broker.trackerState == "running" and broker.text:find("Example", 1, true))
assert(not broker.text:find("|T", 1, true) and broker.richText:find("|T", 1, true))
assert(B.TrackerText(L.Preset("Compact"), run, true):find("|Tdone:", 1, true))
local arranged = L.Normalize({ version = 1, align = "Center", items = {
    { id = "time", align = "Right" }, { id = "name", align = "Left" },
    { id = "bosses" }, { id = "nextBoss", visible = false }, { id = "route", row = 2 },
} })
assert(B.TrackerText(arranged, run) == "Example · 1/2 bosses · 03:42  /  First pull",
    "standard hosts read the same left, center, right, and row ordering as painted hosts")
local richArranged = B.TrackerText(arranged, run, true)
assert(richArranged:find("Example", 1, true) < richArranged:find("1/2 bosses", 1, true)
    and richArranged:find("1/2 bosses", 1, true) < richArranged:find("03:42", 1, true),
    "inline hosts preserve the preview order as well")
local _, progressRepeats = B.TrackerText(L.Preset("Detailed"), run):gsub("1/2 bosses", "")
assert(progressRepeats == 1, "plain hosts see one boss count even when the layout uses three graphical progress components")
local plainQuest = B.TrackerText(L.Preset("Questing"), {
    name = "Example", required = 4, killed = 2, quests = "3/5", xp = "2750", wish = "2",
})
assert(plainQuest:find("Quests 3/5", 1, true) and plainQuest:find("XP 2750", 1, true)
    and plainQuest:find("Wishlist 2", 1, true), "the icon-free broker output keeps otherwise ambiguous metrics legible")
run.kind = "raid"; B.UpdateTracker(); assert(not broker.hidden)
run.kind = "pvp"; B.UpdateTracker(); assert(broker.hidden and broker.text == "")
run.kind = "raid"; SetRun(run, false); B.UpdateTracker(); assert(broker.hidden)
SetRun(run, true); S.Set("trackerBrokerShown", false); assert(broker.hidden)

local face, sample, paints, timer = { rim = {} }, {}, 0
local host = {
    SetShown = function(self, shown) self.shown = shown end,
    SetScale = function(self, scale) self.scale = scale end,
    SetSize = function() end,
}
local function Alpha(self, alpha) self.alpha = alpha end
face.SetAlpha, face.rim.SetAlpha = Alpha, Alpha
c.TwichUI.CraftLook = { PanelFace = function() return face end }
c.CreateFrame = function() return host end
A.UI.Text = function() return { SetPoint = function() end, SetShown = function() end, SetText = function() end } end
L.View = function() return {
    SetPoint = function() end, SetShown = function() end,
    Paint = function(_, layout, data)
        paints = paints + 1
        sample.spacing, sample.run = layout.spacing, data
        return 150, 20
    end,
    SetElapsed = function(_, elapsed) sample.elapsed = elapsed end,
} end
c.C_Timer = { NewTicker = function(_, fn) timer = fn; return { Cancel = function() timer = nil end } end }
assert(S.Set("trackerBrokerShown", true) and broker.CreateTrackerView({}) == host and host.shown)
onAttribute = function(key)
    assert(key == "viewRevision", "the presentation-only edits leave plain and rich text unchanged")
    host:RefreshTracker()
end
assert(S.Set("trackerBrokerOpacity", 0) and face.alpha == 0 and face.rim.alpha == 0)
assert(S.Set("trackerBrokerScale", 1.3) and host.scale == 1.3)
local spaced = L.Get("broker")
spaced.spacing, spaced.preset = 17, "Custom"
assert(L.Save("broker", spaced) and sample.spacing == 17 and sample.run.name == run.name and broker.viewRevision == 3,
    "the host receives presentation-only updates for appearance and layout")
onAttribute = nil
assert(L.Save("broker", L.Preset("Minimal")) and timer)
local priorPaints = paints
run.elapsed = 243
timer()
assert(paints == priorPaints and sample.elapsed == "243" and broker.text:find("243", 1, true) and run.time == "03:42",
    "elapsed time updates the painted view and fallback without repainting boss textures or modifying run data")
SetRun(run, false)
B.UpdateTracker()
assert(not timer and not host.shown and broker.hidden, "painted views follow the broker lifecycle without host callbacks")
print("Tracker layout migration, save isolation, presets and broker lifecycle: OK")
