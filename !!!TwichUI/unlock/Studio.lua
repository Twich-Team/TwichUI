-- TwichUI Layout Studio: saved layouts and feature presets (no frames). A layout holds where elements sit and their
-- layout settings; a preset holds which features are on. They are kept apart on purpose: applying one never touches
-- what the other owns. A layout is applied through the Unlock Mode draft, so both write the same way.
--
-- Saved, per profile: TwichUIDB.ui.unlockLayouts, unlockPresets (lists of entries), unlockUndo (the one step back).
--   layout entry  { name, elements = { [id] = { x, y, <field> = value } }, anchors, groups, screen = { w, h } }
--   preset entry  { name, switches = { [switch] = true|false } }

local R = TwichUI
local U = R.Unlock
local S = {}
R.LayoutStudio = S

local MAX, NAME = 20, 40
local KIND = { layout = "unlockLayouts", preset = "unlockPresets" }
local PREFIX = { layout = "TUIL1:", preset = "TUIP1:" }

local function InCombat() return InCombatLockdown and InCombatLockdown() end
local function Ui() return type(TwichUIDB) == "table" and type(TwichUIDB.ui) == "table" and TwichUIDB.ui or nil end

local function CleanName(name)
    name = tostring(name or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return name ~= "" and name:sub(1, NAME) or nil
end

function S.List(kind)
    local ui = Ui()
    local t = ui and ui[KIND[kind]]
    return type(t) == "table" and t or {}
end

local function Unique(kind, name)
    local taken = {}
    for _, e in ipairs(S.List(kind)) do taken[e.name] = true end
    local base, n = name, 2
    while taken[name] do name = base:sub(1, NAME - 4) .. " " .. n n = n + 1 end
    return name
end

local function Add(kind, entry)
    local ui = Ui()
    if not ui then return false, "unavailable" end
    if #S.List(kind) >= MAX then return false, "full" end
    ui[KIND[kind]] = type(ui[KIND[kind]]) == "table" and ui[KIND[kind]] or {}
    entry.name = Unique(kind, CleanName(entry.name) or (kind == "layout" and "My layout" or "My preset"))
    table.insert(ui[KIND[kind]], entry)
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
    if #list == 0 and Ui() then Ui()[KIND[kind]] = nil end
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

function S.SaveCurrentLayout(name)
    local entry = Snapshot()
    entry.name = name
    return Add("layout", entry)
end

-- A place saved on a screen of another size: what sat toward an edge keeps its distance from that edge, what sat
-- toward the middle keeps its distance from the middle.
local function Fit(value, was, now)
    if type(was) ~= "number" or was <= 0 or math.abs(was - now) < 2 or math.abs(value) <= was / 4 then return value end
    local out = now / 2 - (was / 2 - math.abs(value))
    return value < 0 and -out or out
end
S.Fit = Fit

-- A draft holding the layout: nothing is written until it is committed. Unknown elements and settings are ignored;
-- values are held to each setting's limits.
local function DraftFor(entry)
    local d = U.NewDraft(Screen())
    d.anchors = {}
    for id, e in pairs(type(entry.elements) == "table" and entry.elements or {}) do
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
    d.groups = U.Copy(type(entry.groups) == "table" and entry.groups or {})
    d.missing = U.Resolve(d.anchors, d.values, d.sw, d.sh)
    return d
end
S.DraftFor = DraftFor

-- What applying would change, one line each, in plain words.
function S.LayoutChanges(entry)
    local d, lines = DraftFor(entry), {}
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
-- The presets TwichUI ships (the setup wizard's "TwichUI helpers" answers), read only. Loads the layout engine.
function S.BundledPresets()
    if not (R.LayoutsLauncher and R.LayoutsLauncher.Load()) then return {} end
    local out = {}
    for _, choice in ipairs(R.Layouts.ADVENTURE_CHOICES or {}) do
        if choice.kind == "preset" then
            for _, option in ipairs(choice.options) do
                local groups = option.twichui and option.twichui.groups
                if groups then
                    local switches = {}
                    for _, group in pairs(groups) do
                        for key, value in pairs(group.modules or {}) do
                            if type(value) == "boolean" then switches[key] = value end
                        end
                    end
                    out[#out + 1] = { name = option.label, hint = option.hint, switches = switches, bundled = true }
                end
            end
        end
    end
    return out
end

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

function S.ApplySetup(preset, layout, finish)
    if InCombat() then return false, "combat" end
    if U.Active and U.Active() then return false, "editing" end
    local ui = Ui()
    if not ui then return false, "unavailable" end
    local back = {}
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
    ui.unlockUndo = { kind = "setup", data = back, label = "Setup assistant" }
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
    else
        for key, value in pairs(u.data.switches or {}) do
            if KnownSwitch(key) then R:SetEnabled(key, value == true) end
        end
    end
    ui.unlockUndo = nil
    return true
end

---------------------------------------------------------------------------
-- Sharing as a text code. Reading is strict: size, shape and types are checked before anything is kept.
---------------------------------------------------------------------------
local function Libs()
    local serial = LibStub and LibStub("LibSerialize", true)
    local deflate = LibStub and LibStub("LibDeflate", true)
    return serial, deflate
end

function S.Export(kind, entry)
    local serial, deflate = Libs()
    if not (serial and deflate and PREFIX[kind]) then return nil end
    local data = U.Copy(entry)
    data.bundled, data.hint = nil, nil
    return PREFIX[kind] .. deflate:EncodeForPrint(deflate:CompressDeflate(serial:Serialize(data)))
end

local function Plain(t, depth, count)
    if depth > 4 then return false end
    for k, v in pairs(t) do
        count[1] = count[1] + 1
        if count[1] > 600 then return false end
        if not (type(k) == "string" and #k <= 64 or type(k) == "number") then return false end
        local kind = type(v)
        if kind == "table" then
            if not Plain(v, depth + 1, count) then return false end
        elseif kind == "string" then
            if #v > 64 then return false end
        elseif kind ~= "number" and kind ~= "boolean" then return false end
    end
    return true
end

-- A received layout or preset as this addon would store it, or nil when it is not one. Used by codes and sharing.
function S.Clean(kind, data)
    if not (type(data) == "table" and Plain(data, 1, { 0 })) then return nil end
    if kind == "layout" then
        if type(data.elements) ~= "table" then return nil end
        return { name = CleanName(data.name) or "Shared layout", elements = data.elements,
            anchors = type(data.anchors) == "table" and data.anchors or {}, groups = type(data.groups) == "table" and data.groups or {},
            screen = type(data.screen) == "table" and type(data.screen.w) == "number" and type(data.screen.h) == "number"
                and { w = data.screen.w, h = data.screen.h } or nil }
    end
    if type(data.switches) ~= "table" then return nil end
    return { name = CleanName(data.name) or "Shared preset", switches = data.switches }
end

-- Adds a cleaned layout under a free name. Returns the stored entry, or false and why.
function S.Keep(kind, entry) return Add(kind, U.Copy(entry)) end
S.MAX = MAX

function S.Import(text)
    text = tostring(text or ""):gsub("%s", "")
    local serial, deflate = Libs()
    local kind
    for k, prefix in pairs(PREFIX) do if text:sub(1, #prefix) == prefix then kind = k end end
    if not (kind and serial and deflate) or #text > 20000 then return false, "not-a-code" end
    local bytes = deflate:DecodeForPrint(text:sub(#PREFIX[kind] + 1))
    local raw = bytes and deflate:DecompressDeflate(bytes)
    if not raw or #raw > 100000 then return false, "damaged" end
    local ok, fine, data = pcall(serial.Deserialize, serial, raw)
    if not (ok and fine) then return false, "damaged" end
    local entry = S.Clean(kind, data)
    if not entry then return false, "damaged" end
    local added, why = Add(kind, entry)
    if not added then return false, why end
    return true, kind, added
end
