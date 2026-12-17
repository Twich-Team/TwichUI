-- Bounded layouts shared by the Tracker, its broker, and the Settings designer.
local R, A = TwichUI, TwichUI.Adventure
local S, UI = A.Store, A.UI
local L = {}
A.TrackerLayout = L

L.COMPONENTS = {
    { "emblem", "Dungeon emblem", "Run information", R.PATH .. [[media\partydeath\role-dps.tga]], "trackerEmblem" },
    { "name", "Dungeon name", "Run information", UI.Art("journal", 16) },
    { "bosses", "Boss progress", "Run information", UI.Art("tracker", 16) },
    { "portraits", "Boss portraits", "Run information", UI.Art("journal", 16) },
    { "nextBoss", "Next boss", "Run information", UI.Art("journal", 16) },
    { "time", "Elapsed time", "Activity", R.PATH .. [[media\loot\hourglass-small]], "statTime" },
    { "deaths", "Deaths", "Activity", R.PATH .. [[media\partydeath\tombstone]], "statDeaths" },
    { "wipes", "Group wipes", "Activity", R.PATH .. [[media\guides\status-failed-small.tga]], "statWipes" },
    { "bar", "Boss progress bar", "Progress", UI.Art("progression", 16), "trackerProgress" },
    { "xp", "Experience", "Progress", R.PATH .. [[media\loot\upgrade-small]], "statXP" },
    { "route", "Dungeon Routes guidance", "Dungeon Routes", UI.Art("journal", 16) },
    { "map", "Dungeon map button", "Dungeon Routes", R.PATH .. [[media\icons\mapsNavigation-small.tga]] },
    { "quests", "Quest objectives", "Quests", UI.Art("quests", 16), "statQuests" },
    { "gold", "Gold looted", "Loot & rewards", R.PATH .. [[media\npcs\coins-small]], "statGold" },
    { "loot", "Items seen", "Loot & rewards", R.PATH .. [[media\loot\chest-small]], "statLoot" },
    { "wish", "Wishlist drops remaining", "Loot & rewards", UI.STAR, "statWishlist" },
}
L.BY_ID = {}
for _, component in ipairs(L.COMPONENTS) do L.BY_ID[component[1]] = component end

L.PRESETS = { "Minimal", "Compact", "Tank", "Questing", "Detailed", "Custom" }
local presetRows = {
    Minimal = { { "name", "bosses", "time" } },
    Compact = { { "emblem", "name", "bosses", "portraits", "time" } },
    Tank = { { "name", "portraits", "wipes", "nextBoss" }, { "route" } },
    Questing = { { "name", "quests", "xp", "wish" }, { "route", "bosses" } },
    Detailed = { { "emblem", "name", "bosses", "portraits", "nextBoss" }, { "bar", "time", "gold", "deaths", "wipes", "xp", "quests", "loot", "wish" }, { "route" } },
}
L.ALIGN = { "Left", "Center", "Right" }
local keys = { floating = "trackerLayout", broker = "trackerBrokerLayout" }
local customKeys = { floating = "trackerCustomLayout", broker = "trackerBrokerCustomLayout" }
local function Limit(value, lo, hi, fallback)
    return S.Int(value, lo, hi) or fallback
end
local function Align(v)
    return (v == "Center" or v == "Right") and v or "Left"
end

function L.Normalize(input)
    if type(input) ~= "table" or input.version ~= 1 then return nil end
    local out = { version = 1, preset = presetRows[input.preset] and input.preset or "Custom",
        spacing = Limit(input.spacing, 2, 24, 8), align = Align(input.align), single = input.single == true, items = {} }
    local seen = {}
    for i = 1, math.min(type(input.items) == "table" and #input.items or 0, #L.COMPONENTS) do
        local row = input.items[i]
        if type(row) == "table" and L.BY_ID[row.id] and not seen[row.id] then
            seen[row.id] = true
            out.items[#out.items + 1] = { id = row.id, row = Limit(row.row, 1, 4, 1),
                align = row.align and Align(row.align) or nil, size = Limit(row.size, 75, 140, 100),
                label = row.label == true, icon = row.icon ~= false, visible = row.visible ~= false,
                count = Limit(row.count, 1, 7, 5) }
        end
    end
    return out
end

function L.Preset(name)
    local rows = presetRows[name]
    if not rows then return nil end
    local items = {}
    for i, row in ipairs(rows) do
        for _, id in ipairs(row) do items[#items + 1] = { id = id, row = i } end
    end
    return L.Normalize({ version = 1, preset = name, items = items, single = name == "Minimal" or name == "Compact" })
end

function L.Get(target)
    local key = keys[target]
    if not key then return end
    local raw = S.Get(key)
    local saved = L.Normalize(raw)
    if saved then return saved, true end
    if target == "broker" then return L.Preset("Minimal"), false end
    -- Leave the existing presentation and preference keys live until the layout is edited.
    local compact = S.Get("trackerCompact")
    local layout = L.Preset("Compact")
    layout.preset, layout.single, layout.items = "Custom", compact, {}
    for _, id in ipairs({ "emblem", "name", "portraits", "bosses", "bar", "time", "gold", "deaths",
        "wish", "loot", "quests", "xp", "wipes", "route" }) do
        local key = L.BY_ID[id][5]
        if not key or S.Get(key) then
            local row = (id == "route" and 3) or (not compact and #layout.items >= 5 and 2 or 1)
            layout.items[#layout.items + 1] = { id = id, row = row, count = compact and 5 or 7 }
        end
    end
    return L.Normalize(layout), false
end

local function HasFutureLayout(key)
    local stored = S.Get(key)
    return type(stored) == "table" and type(stored.version) == "number" and stored.version > 1
end

function L.Save(target, layout)
    local key = keys[target]
    if not key or HasFutureLayout(key) then return false end
    local normalized = L.Normalize(layout)
    if not normalized or not S.Set(key, normalized) then return false end
    local customKey = customKeys[target]
    if normalized.preset == "Custom" and not HasFutureLayout(customKey) then
        S.Set(customKey, L.Normalize(normalized))
    end
    return true
end

function L.Custom(target)
    local key = customKeys[target]
    if key then return L.Normalize(S.Get(key)) end
end

function L.Index(layout, id)
    for i, entry in ipairs(layout.items) do if entry.id == id then return i, entry end end
end

function L.Move(layout, id, before, row)
    if id == before or not L.BY_ID[id] then return false end
    local index, destination = L.Index(layout, before)
    local from, part = L.Index(layout, id)
    local nextRow = row or (destination and destination.row) or (part and part.row) or 1
    local insertion = index or #layout.items + 1
    if from and from < insertion then insertion = insertion - 1 end
    if from == insertion and part.row == nextRow then return false end
    if from then table.remove(layout.items, from) end
    part = part or { id = id }
    part.row = nextRow
    table.insert(layout.items, insertion, part)
    layout.preset = "Custom"
    return true
end

function L.Rows(layout)
    local rows = {}
    for _, part in ipairs(layout.items) do
        if part.visible then
            local index = layout.single and 1 or part.row
            local row = rows[index] or {}
            rows[index] = row
            row[#row + 1] = part
        end
    end
    return rows
end

function L.Value(id, data)
    if id == "bosses" or id == "bar" or id == "portraits" then
        return data.required > 0 and (("%d/%d bosses"):format(data.killed, data.required)) or "Boss list unknown"
    end
    return data[id]
end

function L.Backdrop(face, alpha)
    face:SetAlpha(alpha)
    face.rim:SetAlpha(alpha > 0 and math.min(1, alpha + .30) or 0)
end

function L.Current()
    local run = A.Runs.Current()
    if A.active and A.Runs.inside and run and (run.state == "active" or run.state == "complete")
        and (run.kind == "dungeon" or run.kind == "raid") then return run end
end

local sampleRuns = {
    ["Start of run"] = { killed = 0, time = "0:18", gold = "0c", deaths = "0", loot = "0", quests = "0/5", xp = "0",
        route = "1/7 · Enter the chasm", routeNote = "Gather at the mouth of the tunnel." },
    ["During run"] = { killed = 2, time = "17:32", gold = "13g 42s", deaths = "1", loot = "9", quests = "3/5", xp = "2750",
        route = "3/7 · Pull at the bend", routeNote = "Bring the patrol back to your group." },
    ["Final boss defeated"] = { killed = 4, time = "31:08", gold = "23g 79s", deaths = "1", loot = "14", quests = "5/5", xp = "6120" },
}
L.SAMPLE_STAGES = { "Start of run", "During run", "Final boss defeated" }

function L.Preview(stage)
    local inst = A.Content.Instance(389)
    local sample = sampleRuns[stage or "During run"] or sampleRuns["During run"]
    local nextBoss = inst and inst.bosses[sample.killed + 1]
    local data = { name = "Ragefire Chasm", instance = inst, required = 4, bosses = {}, wipes = "0", map = "Map",
        nextBoss = nextBoss and nextBoss.name, wish = sample.killed == 4 and "0" or "2" }
    for key, value in pairs(sample) do data[key] = value end
    for i = 1, data.required do
        data.bosses[i] = { boss = inst and inst.bosses[i], kill = i <= data.killed or nil }
    end
    return data
end
