-- TwichUI Layout Studio: saved layouts and feature presets (no frames). A layout holds where elements sit and their
-- layout settings; a preset holds which features are on. They are kept apart on purpose: applying one never touches
-- what the other owns. A layout is applied through the Unlock Mode draft, so both write the same way.
--
-- Saved for the whole account: TwichUIDB.unlockLibrary = { layout = entries, preset = entries, moved = { [mark] = true } }.
-- Saved per profile: TwichUIDB.ui.unlockUndo (the one step back). Before 2.6 shipped, entries were per profile, in
-- ui.unlockLayouts and ui.unlockPresets; S.Migrate copies them across and leaves them where they are.
--   layout entry  { v, name, elements = { [id] = { x, y, <field> = value } }, anchors, groups, screen = { w, h } }
--   preset entry  { v, name, switches = { [switch] = true|false } }

local R = TwichUI
local U = R.Unlock
local S = {}
R.LayoutStudio = S

local MAX, NAME = 20, 40
-- The shape of a saved entry (entry.v). Raised only when an older TwichUI could no longer read one; added fields don't.
local VERSION = 1
local OLD = { layout = "unlockLayouts", preset = "unlockPresets" }

local function InCombat() return InCombatLockdown and InCombatLockdown() end
local function Ui() return type(TwichUIDB) == "table" and type(TwichUIDB.ui) == "table" and TwichUIDB.ui or nil end

local function CleanName(name)
    name = tostring(name or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return name ~= "" and name:sub(1, NAME) or nil
end

local function Library(create)
    local db = TwichUIDB
    if type(db) ~= "table" then return nil end
    if type(db.unlockLibrary) ~= "table" and create then db.unlockLibrary = {} end
    return type(db.unlockLibrary) == "table" and db.unlockLibrary or nil
end

---------------------------------------------------------------------------
-- The move from per-profile lists
---------------------------------------------------------------------------
-- The same text for the same content, whatever order a table is walked in.
local function Text(v)
    if type(v) ~= "table" then
        return type(v) == "number" and ("%.14g"):format(v) or type(v) == "string" and ("%q"):format(v) or tostring(v)
    end
    local parts = {}
    for k, value in pairs(v) do parts[#parts + 1] = Text(k) .. "=" .. Text(value) end
    table.sort(parts)
    return "{" .. table.concat(parts, ",") .. "}"
end

-- What an entry was when it was moved (kind, name and content), kept short.
local function Mark(kind, entry)
    local text = Text({ entry.name, entry.elements, entry.anchors, entry.groups, entry.screen, entry.switches })
    local hash = 5381
    for i = 1, #text do hash = (hash * 33 + text:byte(i)) % 4294967296 end
    return ("%s:%d:%.0f"):format(kind, #text, hash)
end

local function Named(list, name)
    for _, e in ipairs(list) do
        if e.name == name then return true end
    end
    return false
end

-- A free name in list; from: the profile to add first when the name is another entry's.
local function Free(list, name, from)
    if not Named(list, name) then return name end
    if from then
        local suffix = " (" .. from:sub(1, 20) .. ")"
        name = name:sub(1, NAME - #suffix) .. suffix
    end
    local base, n = name, 2
    while Named(list, name) do name = base:sub(1, NAME - 4) .. " " .. n n = n + 1 end
    return name
end

-- Copies every profile's saved layouts and presets to the account-wide lists, each entry once: a second run finds its
-- mark, so nothing is doubled and nothing deleted since comes back. The profile in use goes first, so its names stay as
-- they are. The old lists are not changed. All of them are kept, even past MAX. Returns how many were copied.
function S.Migrate()
    local db = TwichUIDB
    if type(db) ~= "table" then return 0 end
    local live = type(db.profileState) == "table" and db.profileState.live or nil
    local sources, others = { { name = live, ui = db.ui } }, {}
    for name, data in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(name) == "string" and type(data) == "table" and type(data.ui) == "table" then others[#others + 1] = name end
    end
    table.sort(others)
    for _, name in ipairs(others) do sources[#sources + 1] = { name = name, ui = db.profiles[name].ui } end
    local count = 0
    for _, source in ipairs(sources) do
        for _, kind in ipairs({ "layout", "preset" }) do
            local old = type(source.ui) == "table" and source.ui[OLD[kind]]
            for _, entry in ipairs(type(old) == "table" and old or {}) do
                if type(entry) == "table" then
                    local library = Library(true)
                    library.moved = type(library.moved) == "table" and library.moved or {}
                    local mark = Mark(kind, entry)
                    if not library.moved[mark] then
                        library[kind] = type(library[kind]) == "table" and library[kind] or {}
                        local copy = U.Copy(entry)
                        copy.v = copy.v or VERSION
                        copy.name = Free(library[kind], CleanName(copy.name) or (kind == "layout" and "My layout" or "My preset"),
                            type(source.name) == "string" and source.name or nil)
                        table.insert(library[kind], copy)
                        library.moved[mark] = true
                        count = count + 1
                    end
                end
            end
        end
    end
    return count
end

-- Once per load of the saved variables: before the first read, and at login, before a profile can be deleted.
local migrated
local function Ready()
    if type(TwichUIDB) == "table" and migrated ~= TwichUIDB then
        migrated = TwichUIDB
        S.Migrate()
    end
end
if R.On then R:On("PLAYER_LOGIN", Ready) end

function S.List(kind)
    Ready()
    local library = Library()
    local t = library and library[kind]
    return type(t) == "table" and t or {}
end

local function Unique(kind, name) return Free(S.List(kind), name) end

local function Add(kind, entry)
    if type(TwichUIDB) ~= "table" then return false, "unavailable" end
    if #S.List(kind) >= MAX then return false, "full" end
    local library = Library(true)
    library[kind] = type(library[kind]) == "table" and library[kind] or {}
    entry.v = entry.v or VERSION
    entry.name = Unique(kind, CleanName(entry.name) or (kind == "layout" and "My layout" or "My preset"))
    table.insert(library[kind], entry)
    return entry
end

function S.Rename(kind, index, name)
    local entry = S.List(kind)[index]
    name = CleanName(name)
    if not (entry and name) then return false end
    if name ~= entry.name then entry.name = Unique(kind, name) end
    return true
end

function S.Duplicate(kind, entry)
    local copy = U.Copy(entry)
    copy.bundled = nil
    copy.name = tostring(entry.name) .. " copy"
    return Add(kind, copy)
end

function S.Delete(kind, index)
    local list = S.List(kind)
    if not list[index] then return false end
    table.remove(list, index)
    if #list == 0 and Library() then Library()[kind] = nil end
    return true
end

---------------------------------------------------------------------------
-- Layouts
---------------------------------------------------------------------------
local function Screen() return UIParent:GetWidth(), UIParent:GetHeight() end

local function Snapshot()
    local d = U.NewDraft(Screen())
    local elements = {}
    for _, spec in ipairs(U.Elements()) do
        local v = d.values[spec.id]
        if v and not U.Owner(spec).locked then
            local e = { x = U.Round(v.x), y = U.Round(v.y) }
            for _, f in ipairs(spec.fields) do e[f.key] = v[f.key] end
            elements[spec.id] = e
        end
    end
    local sw, sh = Screen()
    return { elements = elements, anchors = d.anchors, groups = d.groups, screen = { w = U.Round(sw), h = U.Round(sh) } }
end

S.Snapshot = Snapshot

function S.SaveCurrentLayout(name)
    local entry = Snapshot()
    entry.name = name
    return Add("layout", entry)
end

function S.SaveDatabarArrangement(bar)
    local D = R.Databars
    if InCombat() or not (D and D.PlainTable(bar)) then return false, "unavailable" end
    local layout = D.Config.Normalize({ bars = { bar } })
    local copy = layout and layout.bars[1]
    if not copy then return false, "invalid" end
    return Add("databar", { name = copy.name, bar = copy })
end

-- A place saved on a screen of another size: what sat toward an edge keeps its distance from that edge, what sat
-- toward the middle keeps its distance from the middle.
local function Fit(value, was, now)
    if type(was) ~= "number" or was <= 0 or math.abs(was - now) < 2 or math.abs(value) <= was / 4 then return value end
    local out = now / 2 - (was / 2 - math.abs(value))
    return value < 0 and -out or out
end
S.Fit = Fit

-- The layout's groups, with the untouched members of the current ones put back: beside the members they were grouped
-- with when the layout still groups those, else together.
local function KeepGroups(wanted, current, Untouched)
    local groups, at = {}, {}
    for _, g in ipairs(wanted) do
        if type(g) == "table" then
            local list = U.Copy(g)
            groups[#groups + 1] = list
            for _, id in ipairs(list) do at[id] = list end
        end
    end
    for _, g in ipairs(current) do
        local host, left = nil, {}
        for _, id in ipairs(g) do
            host = host or at[id]
            if Untouched(id) and not at[id] then left[#left + 1] = id end
        end
        if not host and #left > 1 then host = {} groups[#groups + 1] = host end
        if host then
            for _, id in ipairs(left) do host[#host + 1] = id at[id] = host end
        end
    end
    return groups
end

-- A draft holding the layout: nothing is written until it is committed. Unknown elements and settings are ignored;
-- values are held to each setting's limits.
local function DraftFor(entry, sw, sh)
    if not sw then sw, sh = Screen() end
    local d = U.NewDraft(sw, sh)
    local elements = type(entry.elements) == "table" and entry.elements or {}
    -- What the layout can't speak for (locked, not present, or not in it) keeps its anchor and its group.
    local function Untouched(id) return d:Locked(id) or elements[id] == nil end
    local anchored, grouped = d.anchors, d.groups
    d.anchors = {}
    for id, a in pairs(anchored) do
        if Untouched(id) then d.anchors[id] = a end
    end
    for id, e in pairs(elements) do
        local spec = U.Get(id)
        if spec and d.values[id] and type(e) == "table" and not U.Owner(spec).locked then
            for _, f in ipairs(spec.fields) do
                local value = e[f.key]
                if value ~= nil then
                    if f.kind == "number" then d:SetField(id, f.key, value)
                    elseif f.kind == "choice" then
                        for _, o in ipairs(f.options) do if o[1] == value then d:SetField(id, f.key, value) end end
                    end
                end
            end
            if type(e.x) == "number" and type(e.y) == "number" then
                local was = type(entry.screen) == "table" and entry.screen or {}
                d:MoveTo(id, Fit(e.x, was.w, d.sw), Fit(e.y, was.h, d.sh))
            end
        end
    end
    local anchors = type(entry.anchors) == "table" and entry.anchors or {}
    for id, a in pairs(anchors) do
        if d.values[id] and not d:Locked(id) and U.ValidAnchor(a) and not U.Cycles(d.anchors, id, a.to) then
            d.anchors[id] = U.Copy(a)
        end
    end
    d.groups = KeepGroups(type(entry.groups) == "table" and entry.groups or {}, grouped, Untouched)
    d.missing = U.Resolve(d.anchors, d.values, d.sw, d.sh)
    return d
end
S.DraftFor = DraftFor

-- What applying would change, one line each, in plain words.
function S.LayoutChanges(entry, sw, sh)
    local d, lines = DraftFor(entry, sw, sh), {}
    for _, spec in ipairs(U.Elements()) do
        local v, old = d.values[spec.id], d.original.values[spec.id]
        if v then
            local parts = {}
            if U.Round(v.x) ~= U.Round(old.x) or U.Round(v.y) ~= U.Round(old.y) then
                parts[#parts + 1] = ("moves to %d, %d"):format(U.Round(v.x), U.Round(v.y))
            end
            for _, f in ipairs(spec.fields) do
                if v[f.key] ~= old[f.key] then
                    parts[#parts + 1] = f.label:lower() .. " " .. tostring(old[f.key]) .. " to " .. tostring(v[f.key])
                end
            end
            if #parts > 0 then lines[#lines + 1] = spec.name .. ": " .. table.concat(parts, ", ") end
        end
    end
    return lines, d
end

function S.ApplyLayout(entry)
    if InCombat() then return false, "combat" end
    if U.Active and U.Active() then return false, "editing" end
    local ui = Ui()
    if not ui then return false, "unavailable" end
    local back = Snapshot()
    local d = DraftFor(entry)
    local ok, why = d:Commit()
    if not ok then return false, why end
    ui.unlockUndo = { kind = "layout", data = back, label = entry.name }
    return true, why
end

---------------------------------------------------------------------------
-- Feature presets
---------------------------------------------------------------------------
-- The feature presets TwichUI ships, read only (unlock/Presets.lua).
function S.BundledPresets() return R.ShippedPresets or {} end

local function KnownSwitch(key) return type(key) == "string" and TwichUIDB and TwichUIDB.modules and TwichUIDB.modules[key] ~= nil end

function S.PresetChanges(entry)
    local on, off = {}, {}
    for key, value in pairs(type(entry.switches) == "table" and entry.switches or {}) do
        if KnownSwitch(key) and type(value) == "boolean" and (TwichUIDB.modules[key] == true) ~= value then
            table.insert(value and on or off, key)
        end
    end
    table.sort(on)
    table.sort(off)
    return on, off
end

-- A preset of the switches the given one names, with what they are set to now (a recovery copy, or a new preset).
local function Current(keys)
    local switches = {}
    for _, key in ipairs(keys) do switches[key] = TwichUIDB.modules[key] == true end
    return switches
end

function S.ApplyPreset(entry)
    if InCombat() then return false, "combat" end
    local ui = Ui()
    if not ui then return false, "unavailable" end
    local on, off = S.PresetChanges(entry)
    local keys = {}
    for _, key in ipairs(on) do keys[#keys + 1] = key end
    for _, key in ipairs(off) do keys[#keys + 1] = key end
    if #keys == 0 then return true, 0 end
    ui.unlockUndo = { kind = "preset", data = { switches = Current(keys) }, label = entry.name }
    for _, key in ipairs(on) do R:SetEnabled(key, true) end
    for _, key in ipairs(off) do R:SetEnabled(key, false) end
    return true, #keys
end

---------------------------------------------------------------------------
-- The setup assistant: a preset, a layout and a window finish together, each optional, undone together
---------------------------------------------------------------------------
local function Finish() local A = R.DesignAppearance return A and A.Get("material.window"):gsub("^Materials/", "") end

function S.ApplySetup(preset, layout, finish, label)
    if InCombat() then return false, "combat" end
    if U.Active and U.Active() then return false, "editing" end
    local ui = Ui()
    if not ui then return false, "unavailable" end
    local back = {}
    if not preset and layout and layout.switches then preset = { switches = layout.switches, name = layout.name } end
    if preset then
        local on, off = S.PresetChanges(preset)
        for _, key in ipairs(off) do on[#on + 1] = key end
        back.switches = Current(on)
    end
    if layout then back.layout = Snapshot() end
    if finish and R.DesignAppearance then back.finish = Finish() end
    if preset then
        local ok, why = S.ApplyPreset(preset)
        if not ok then return false, why end
    end
    if layout then
        local ok, why = S.ApplyLayout(layout)
        if not ok then
            for key, value in pairs(back.switches or {}) do R:SetEnabled(key, value) end
            return false, why
        end
    end
    if back.finish then R.DesignAppearance.Set("material.window", finish) end
    ui.unlockUndo = { kind = "setup", data = back, label = label or "Setup assistant" }
    return true
end

---------------------------------------------------------------------------
-- One step back
---------------------------------------------------------------------------
function S.UndoLabel()
    local ui = Ui()
    local u = ui and ui.unlockUndo
    return type(u) == "table" and u.label or nil
end

function S.Undo()
    if InCombat() then return false, "combat" end
    local ui = Ui()
    local u = ui and ui.unlockUndo
    if type(u) ~= "table" or type(u.data) ~= "table" then return false, "nothing" end
    if u.kind == "setup" then
        if u.data.layout then
            local ok, why = DraftFor(u.data.layout):Commit()
            if not ok then return false, why end
        end
        for key, value in pairs(u.data.switches or {}) do
            if KnownSwitch(key) then R:SetEnabled(key, value == true) end
        end
        if u.data.finish and R.DesignAppearance then R.DesignAppearance.Set("material.window", u.data.finish) end
    elseif u.kind == "layout" then
        local ok, why = DraftFor(u.data):Commit()
        if not ok then return false, why end
    elseif u.kind == "actionBars" then
        local ok, why = R.ActionBars.RestoreArrangement(u.data)
        if not ok then return false, why end
    else
        for key, value in pairs(u.data.switches or {}) do
            if KnownSwitch(key) then R:SetEnabled(key, value == true) end
        end
    end
    ui.unlockUndo = nil
    return true
end

---------------------------------------------------------------------------
-- Sharing goes through the addon channels (setup/TwichConfig.lua). Reading is strict: size, shape and types are checked before anything is kept.
---------------------------------------------------------------------------
-- Keys in one shared entry, at most. Room for the bars, frames and data bars still to come.
local SHARED_KEYS = 4000

local function Plain(t, depth, count, maxDepth, maxText)
    if depth > maxDepth then return false end
    for k, v in pairs(t) do
        count[1] = count[1] + 1
        if count[1] > SHARED_KEYS then return false end
        if not (type(k) == "string" and #k <= 64 or type(k) == "number") then return false end
        local kind = type(v)
        if kind == "table" then
            if not Plain(v, depth + 1, count, maxDepth, maxText) then return false end
        elseif kind == "string" then
            if #v > maxText then return false end
        elseif kind ~= "number" and kind ~= "boolean" then return false end
    end
    return true
end

-- A received layout or preset as this addon would store it, or nil when it is not one. Used by sharing.
function S.Clean(kind, data)
    local arrangement = kind == "databar"
    if not (type(data) == "table" and Plain(data, 1, { 0 }, arrangement and 9 or 4, arrangement and 160 or 64)) then return nil end
    local v = data.v == nil and 1 or data.v
    if type(v) ~= "number" or v % 1 ~= 0 or v < 1 or v > VERSION then return nil end
    if arrangement then
        local D = R.Databars
        if not (D and type(data.bar) == "table") then return nil end
        local clean = D.Config.Normalize({ bars = { data.bar } })
        if not (clean and clean.bars[1]) then return nil end
        for _, instance in ipairs(clean.bars[1].instances) do
            if instance.leftClick == "hearth" then instance.leftClick = nil end
            if instance.rightClick == "hearth" then instance.rightClick = nil end
        end
        return { v = v, name = CleanName(data.name) or "Shared arrangement", bar = clean.bars[1] }
    end
    if kind == "layout" then
        if type(data.elements) ~= "table" then return nil end
        return { v = v, name = CleanName(data.name) or "Shared layout", elements = data.elements,
            anchors = type(data.anchors) == "table" and data.anchors or {}, groups = type(data.groups) == "table" and data.groups or {},
            screen = type(data.screen) == "table" and type(data.screen.w) == "number" and type(data.screen.h) == "number"
                and { w = data.screen.w, h = data.screen.h } or nil }
    end
    if type(data.switches) ~= "table" then return nil end
    return { v = v, name = CleanName(data.name) or "Shared preset", switches = data.switches }
end

-- Adds a cleaned layout under a free name. Returns the stored entry, or false and why.
function S.Keep(kind, entry) return Add(kind, U.Copy(entry)) end
S.MAX = MAX

