-- TwichUI Layout Studio: releasing a layout with the addon (no frames). Only for the person who makes TwichUI's
-- layouts: turned on with /tui layout author. The game can't write addon files, so a release is staged in the saved
-- variables and tools/ship-layouts.sh turns it into unlock/Shipped.lua.
--
-- TwichUIDB.unlockLibrary.author = true
-- TwichUIDB.unlockLibrary.release[id] = entry to ship, or false to stop shipping that id
-- An entry holds only places, layout settings, anchors, groups, the screen they were made on, and feature switches.

local R = TwichUI
local U, S = R.Unlock, R.LayoutStudio
local L = {}
R.LayoutRelease = L

local KEYS = { "name", "hint", "v", "screen", "elements", "anchors", "groups", "switches" }

local function Library(create)
    local db = TwichUIDB
    if type(db) ~= "table" then return nil end
    if type(db.unlockLibrary) ~= "table" and create then db.unlockLibrary = {} end
    return type(db.unlockLibrary) == "table" and db.unlockLibrary or nil
end

function L.Author()
    local library = Library()
    return library ~= nil and library.author == true
end

function L.SetAuthor(on)
    local library = Library(on)
    if library then library.author = on and true or nil end
end

function L.Id(name)
    local id = tostring(name or ""):lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", "")
    return id ~= "" and id or nil
end

local function Same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function Content(entry)
    local out = {}
    for _, key in ipairs(KEYS) do out[key] = entry[key] end
    -- an empty table says the same as none
    for _, key in ipairs({ "anchors", "groups", "switches", "hint" }) do
        if out[key] == "" or type(out[key]) == "table" and next(out[key]) == nil then out[key] = nil end
    end
    return out
end

function L.Shipped(id)
    for _, entry in ipairs(R.ShippedLayouts or {}) do
        if entry.id == id then return entry end
    end
end

local function Staged()
    local library = Library()
    return library and type(library.release) == "table" and library.release or {}
end

-- Every layout the next version would know about: { id, entry, state, revision } with state
--   "shipped"  in this version, unchanged        "changed"  in this version, with a change waiting for the ship command
--   "new"      waiting for the ship command      "removing" in this version, to be dropped by the ship command
function L.List()
    local staged, out, seen = Staged(), {}, {}
    for _, shipped in ipairs(R.ShippedLayouts or {}) do
        local id = shipped.id
        local s = staged[id]
        seen[id] = true
        if s == false then out[#out + 1] = { id = id, entry = shipped, state = "removing", revision = shipped.revision }
        elseif type(s) == "table" and not Same(Content(s), Content(shipped)) then
            out[#out + 1] = { id = id, entry = s, state = "changed", revision = shipped.revision }
        else out[#out + 1] = { id = id, entry = shipped, state = "shipped", revision = shipped.revision } end
    end
    local new = {}
    for id, s in pairs(staged) do
        if not seen[id] and type(s) == "table" then new[#new + 1] = { id = id, entry = s, state = "new" } end
    end
    table.sort(new, function(a, b) return a.id < b.id end)
    for _, row in ipairs(new) do out[#out + 1] = row end
    return out
end

-- What would ship: the source layout's places (nil source: the screen as it is now), under a name and a description,
-- with the features managed by the shipped presets as they are now when features is true.
function L.Build(source, name, hint, features)
    local entry = U.Copy(source or S.Snapshot())
    entry.bundled, entry.id, entry.revision = nil, nil, nil
    entry.v = entry.v or 1
    entry.name = tostring(name or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 40)
    entry.hint = tostring(hint or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 64)
    if entry.hint == "" then entry.hint = nil end
    entry.switches = nil
    if features then
        local switches = {}
        for _, preset in ipairs(S.BundledPresets()) do
            for key in pairs(preset.switches) do switches[key] = R:Enabled(key) and true or false end
        end
        entry.switches = switches
    end
    local out = {}
    for _, key in ipairs(KEYS) do out[key] = entry[key] end
    return out
end

function L.Stage(entry)
    if not L.Author() then return false, "unavailable" end
    local id = L.Id(entry.name)
    if not id then return false, "name" end
    if not S.Clean("layout", entry) then return false, "failed" end
    local library = Library(true)
    library.release = type(library.release) == "table" and library.release or {}
    library.release[id] = U.Copy(entry)
    return id
end

-- Stop shipping a layout. One that never shipped is simply forgotten.
function L.Retire(id)
    local library = Library(true)
    if not library then return false end
    library.release = type(library.release) == "table" and library.release or {}
    if L.Shipped(id) then library.release[id] = false else library.release[id] = nil end
    return true
end

-- Take back a waiting change or removal.
function L.Unstage(id)
    local library = Library()
    if library and type(library.release) == "table" then library.release[id] = nil end
end

-- What the layout does on a screen of sw by sh units: the draft, and plain warnings. Overlaps already there on the
-- screen it was made on are not repeated.
function L.Check(entry, sw, sh)
    local function Overlaps(d)
        local shown, pairsOf = {}, {}
        for _, spec in ipairs(U.Elements()) do
            local v = d.values[spec.id]
            local on = not spec.enabled or spec.enabled()
            if v and on and not spec.passing and entry.elements[spec.id] then shown[#shown + 1] = { spec = spec, v = v } end
        end
        for i = 1, #shown do
            for j = i + 1, #shown do
                local a, b = shown[i].v, shown[j].v
                if math.abs(a.x - b.x) * 2 < a.w + b.w - 4 and math.abs(a.y - b.y) * 2 < a.h + b.h - 4 then
                    pairsOf[shown[i].spec.name .. " and " .. shown[j].spec.name] = true
                end
            end
        end
        return pairsOf
    end
    local modules, was = type(TwichUIDB) == "table" and TwichUIDB.modules or {}, {}
    for key, value in pairs(entry.switches or {}) do
        if modules[key] ~= nil then was[key] = modules[key] modules[key] = value end
    end
    local d = S.DraftFor(entry, sw, sh)
    local made = entry.screen and Overlaps(S.DraftFor(entry, entry.screen.w, entry.screen.h)) or {}
    local warnings = {}
    for pair in pairs(Overlaps(d)) do
        if not made[pair] then warnings[#warnings + 1] = pair .. " overlap" end
    end
    table.sort(warnings)
    for key, value in pairs(was) do modules[key] = value end
    return d, warnings
end
