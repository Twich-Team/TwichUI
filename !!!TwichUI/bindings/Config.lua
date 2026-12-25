-- TwichUI bindings: what is saved, and the only code that changes it (no frames, no game actions).
-- docs/bindings.md has the contracts and what only the game can show.
--
-- Saved (the profile's): TwichUIDB.ui.bindings = { list = { binding, ... }, off = true?, beside = true?,
--   groupsOff = { [group] = true }? }
--   binding = { id, key = "SHIFT-BUTTON3", kind = "spell"|"item"|"macro"|"text", value = id, macro name or macro text,
--               name, rank = "Rank 2"?, group = ""?, off = true?, load = { class?, tree?, character?, spec? }?,
--               targets = { "mouseover", "target", ... }?, react = "help"|"harm"?, life = "alive"|"dead"?,
--               form = 0..6?, stealth = true?, combat = "in"|"out"?, frames = true? (click-cast on the game's group frames),
--               private = true? (left out of sharing) }
-- load.spec is a talent group (dual spec); load.tree is a talent tree's skill line, the specialization.
-- Order matters: bindings that share a key are tried in list order. The vocabulary is closed: nothing here is ever run
-- as Lua, and only a player's own "text" binding is passed to the game as it was typed.

local R = TwichUI
local Bind = {}
R.Bindings = Bind

Bind.KINDS = { spell = true, item = true, macro = true, text = true }
Bind.UNITS = { "mouseover", "target", "focus", "targettarget", "player", "cursor" }
Bind.MAX, Bind.TEXT_MAX = 200, 255
local UNIT = {}
for _, unit in ipairs(Bind.UNITS) do UNIT[unit] = true end

local listeners = {}
function Bind.OnChange(fn)
    for _, known in ipairs(listeners) do if known == fn then return end end
    listeners[#listeners + 1] = fn
end
function Bind.Notify(what)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, what or "config")
        if not ok then R.Fault("bindings", err) end
    end
end

---------------------------------------------------------------------------
-- Keys
---------------------------------------------------------------------------
local MODS = { ALT = 1, CTRL = 2, SHIFT = 3, META = 4 }
local NOT_KEYS = { ESCAPE = true, UNKNOWN = true, LALT = true, RALT = true, LCTRL = true, RCTRL = true,
    LSHIFT = true, RSHIFT = true, LMETA = true, RMETA = true }

-- A key in the game's own spelling ("ALT-CTRL-SHIFT-F"), or nil when it can't be bound. The bare left and right
-- mouse buttons stay the game's: without them the player couldn't click or turn.
function Bind.Key(key)
    if type(key) ~= "string" or key == "" or #key > 40 then return nil end
    key = key:upper()
    local mods, rest = {}, key
    while true do
        local mod, tail = rest:match("^(%u+)%-(.+)$")
        if not (mod and MODS[mod]) then break end
        mods[#mods + 1], rest = mod, tail
    end
    if NOT_KEYS[rest] or not (rest:match("^[%u%d]+$") or #rest == 1) then return nil end
    if #mods == 0 and (rest == "BUTTON1" or rest == "BUTTON2") then return nil end
    table.sort(mods, function(a, b) return MODS[a] < MODS[b] end)
    mods[#mods + 1] = rest
    return table.concat(mods, "-")
end

local BUTTON = { LeftButton = "BUTTON1", RightButton = "BUTTON2", MiddleButton = "BUTTON3" }
-- The key a press stands for, with the modifiers held now. input: a key name, a mouse button name or "up"/"down".
function Bind.Pressed(input)
    local key = BUTTON[input] or (input == "up" and "MOUSEWHEELUP") or (input == "down" and "MOUSEWHEELDOWN")
        or tostring(input):gsub("^Button(%d+)$", "BUTTON%1")
    if NOT_KEYS[key] then return nil end
    if IsShiftKeyDown() then key = "SHIFT-" .. key end
    if IsControlKeyDown() then key = "CTRL-" .. key end
    if IsAltKeyDown() then key = "ALT-" .. key end
    return Bind.Key(key)
end

---------------------------------------------------------------------------
-- Saved bindings
---------------------------------------------------------------------------
local function Plain(text, max)
    if type(text) ~= "string" then return nil end
    text = text:gsub("[%c%[%]; |]", function(c) return c == " " and " " or "" end)
    text = text:match("^%s*(.-)%s*$")
    if text == "" then return nil end
    return text:sub(1, max)
end
local function Int(v, lo, hi) return type(v) == "number" and v % 1 == 0 and v >= lo and v <= hi and v or nil end

-- A copy holding only what a binding may hold, or nil and why. key may be missing: a binding being written.
function Bind.Clean(one)
    if type(one) ~= "table" or not Bind.KINDS[one.kind] then return nil, "not a binding" end
    local out = { id = Int(one.id, 1, 1e9), kind = one.kind, key = Bind.Key(one.key) }
    if out.kind == "spell" or out.kind == "item" then
        out.value = Int(one.value, 1, 2147483647)
        out.name = Plain(one.name, 80)
        if out.kind == "spell" then out.rank = Plain(one.rank, 20) end
    elseif out.kind == "macro" then
        out.value = Plain(one.value, 32)
    else
        if type(one.value) == "string" then
            local text = one.value:gsub("[^\n%C]", ""):sub(1, Bind.TEXT_MAX)
            if text:match("%S") then out.value = text end
        end
        out.name = Plain(one.name, 40)
    end
    out.group = Plain(one.group, 30)
    out.off = one.off == true or nil
    out.private = one.private == true or nil
    if type(one.load) == "table" then
        local load = { class = Plain(one.load.class, 20), character = Plain(one.load.character, 80),
            spec = Int(one.load.spec, 1, 6) }
        if load.class then load.tree = Int(one.load.tree, 1, 1e6) end
        if next(load) then out.load = load end
    end
    if type(one.targets) == "table" then
        local targets, seen = {}, {}
        for _, unit in ipairs(one.targets) do
            if UNIT[unit] and not seen[unit] then seen[unit] = true targets[#targets + 1] = unit end
        end
        if targets[1] then out.targets = targets end
    end
    if one.react == "help" or one.react == "harm" then out.react = one.react end
    if one.life == "alive" or one.life == "dead" then out.life = one.life end
    out.form = Int(one.form, 0, 6)
    out.stealth = one.stealth == true or nil
    if out.kind == "spell" or out.kind == "item" then out.frames = one.frames == true or nil end
    if one.combat == "in" or one.combat == "out" then out.combat = one.combat end
    return out
end

local function Ui() return type(TwichUIDB) == "table" and type(TwichUIDB.ui) == "table" and TwichUIDB.ui or nil end
-- Whether a key is a mouse button: the only press that never reaches a key binding over a unit frame.
function Bind.IsClick(key) return type(key) == "string" and key:match("BUTTON%d+$") ~= nil end

-- Click-casting on the game's frames used to be one switch over every mouse binding aimed under the pointer. Those
-- bindings keep it, each on its own now.
local function EachBindingForFrames(saved)
    if saved.unitFrames == nil then return end
    for i, one in ipairs(saved.unitFrames == true and saved.list or {}) do
        local clean = Bind.Clean(one)
        if clean and Bind.IsClick(clean.key) and clean.targets and clean.targets[1] == "mouseover"
            and (clean.kind == "spell" or clean.kind == "item") then
            clean.frames = true
            saved.list[i] = clean
        end
    end
    saved.unitFrames = nil
end

local function Saved(create)
    local ui = Ui()
    if not ui then return nil end
    if type(ui.bindings) ~= "table" then
        if not create then return nil end
        ui.bindings = {}
    end
    if type(ui.bindings.list) ~= "table" then ui.bindings.list = {} end
    EachBindingForFrames(ui.bindings)
    return ui.bindings
end

function Bind.Get(flag) local saved = Saved() return saved ~= nil and saved[flag] == true end
function Bind.SetFlag(flag, on)
    local saved = Saved(true)
    if not saved or (flag ~= "off" and flag ~= "beside") then return false end
    saved[flag] = on and true or nil
    Bind.Notify()
    return true
end

-- The saved bindings, cleaned, in order. Damaged entries are left in the file and not shown.
function Bind.List()
    local saved, out = Saved(), {}
    for i, one in ipairs(saved and saved.list or {}) do
        local clean = Bind.Clean(one)
        if clean and clean.id then
            clean.index = i
            out[#out + 1] = clean
        end
    end
    return out
end

local function Find(saved, id)
    for i, one in ipairs(saved.list) do if type(one) == "table" and one.id == id then return i end end
end

local last   -- the one change that can be taken back: { list }
local function Remember(saved)
    local copy = {}
    for i, one in ipairs(saved.list) do copy[i] = one end   -- entries are replaced, never edited in place
    last = { saved = saved, list = copy }
end
function Bind.CanUndo() return last ~= nil and last.saved == Saved() end
function Bind.Undo()
    if not Bind.CanUndo() then return false end
    last.saved.list, last = last.list, nil
    Bind.Notify()
    return true
end

-- Adds a binding, or replaces the one with the same id. Returns its id.
function Bind.Put(one)
    local clean, why = Bind.Clean(one)
    if not clean then return nil, why end
    local saved = Saved(true)
    if not saved then return nil, "not ready" end
    local at = clean.id and Find(saved, clean.id)
    if not at then
        if #saved.list >= Bind.MAX then return nil, "full" end
        local high = 0
        for _, other in ipairs(saved.list) do
            if type(other) == "table" and type(other.id) == "number" and other.id > high then high = other.id end
        end
        clean.id, at = high + 1, #saved.list + 1
    end
    Remember(saved)
    saved.list[at] = clean
    Bind.Notify()
    return clean.id
end

function Bind.Delete(id)
    local saved = Saved()
    local at = saved and Find(saved, id)
    if not at then return false end
    Remember(saved)
    table.remove(saved.list, at)
    Bind.Notify()
    return true
end

-- Moves a binding one place up (-1) or down (1): which one is tried first on a shared key.
function Bind.Move(id, by)
    local saved = Saved()
    local at = saved and Find(saved, id)
    local to = at and at + by
    -- past anything the list doesn't show (a damaged entry), so a move is always seen
    while to and saved.list[to] ~= nil and not Bind.Clean(saved.list[to]) do to = to + by end
    if not to or to < 1 or to > #saved.list then return false end
    Remember(saved)
    saved.list[at], saved.list[to] = saved.list[to], saved.list[at]
    Bind.Notify()
    return true
end

-- A named group switched off keeps its bindings and gives their keys back.
function Bind.GroupOn(group)
    local saved = Saved()
    return not (saved and type(saved.groupsOff) == "table" and saved.groupsOff[group])
end
function Bind.SetGroup(group, on)
    local saved = group and Saved(true)
    if not saved then return false end
    local off = type(saved.groupsOff) == "table" and saved.groupsOff or {}
    off[group] = not on or nil
    saved.groupsOff = next(off) and off or nil
    Bind.Notify()
    return true
end

-- What makes two bindings the same binding: the key, what it does and when. Not its group or whether it is on.
function Bind.Signature(one)
    local load = one.load or {}
    return table.concat({ one.key or "", one.kind, tostring(one.value or ""), one.rank or "",
        table.concat(one.targets or {}, ","), one.react or "", one.life or "", tostring(one.form or ""),
        one.stealth and "s" or "", one.combat or "", load.class or "", tostring(load.spec or ""), tostring(load.tree or "") }, "|")
end

-- For an editor: stamp says which list it was filled from (a profile switch puts another in place), so what was
-- typed for one binding is never written over another. Returns the id, or nil when that binding is gone.
function Bind.Stamp() return Saved() end
function Bind.Edit(id, fields, stamp)
    if stamp and stamp ~= Saved() then return nil end
    for _, one in ipairs(Bind.List()) do
        if one.id == id then
            for k, v in pairs(fields) do one[k] = v or nil end
            return Bind.Put(one)
        end
    end
end

-- How many more the list can take.
function Bind.Room() local saved = Saved() return Bind.MAX - (saved and #saved.list or 0) end

-- Adds several at the end, in order, without touching what is there. Returns { { id, sig }, ... } for Remove.
function Bind.Append(list)
    local saved, done = Saved(true), {}
    if not saved then return done end
    local high = 0
    for _, other in ipairs(saved.list) do
        if type(other) == "table" and type(other.id) == "number" and other.id > high then high = other.id end
    end
    for _, one in ipairs(list) do
        local clean = #saved.list < Bind.MAX and Bind.Clean(one)
        if clean then
            high = high + 1
            clean.id = high
            saved.list[#saved.list + 1] = clean
            done[#done + 1] = { id = clean.id, sig = Bind.Signature(clean) }
        end
    end
    last = nil
    return done
end
-- Takes back what Append added, unless it has been changed since.
function Bind.Remove(records)
    local saved, n = Saved(), 0
    for _, record in ipairs(saved and records or {}) do
        local at = type(record) == "table" and Find(saved, record.id)
        local clean = at and Bind.Clean(saved.list[at])
        if clean and Bind.Signature(clean) == record.sig then
            table.remove(saved.list, at)
            n = n + 1
        end
    end
    last = nil
    return n
end

---------------------------------------------------------------------------
-- Which bindings are this character's now
---------------------------------------------------------------------------
-- The specialization, as TwichUI reads it everywhere: the talent tree of the active group with strictly the most points.
-- nil while the game hasn't said, with no points spent, or with two trees tied.
local function Tree(class)
    local data = R.GearData
    local ok, spent = pcall(function() return data and data.TalentSpent(class) end)
    local best, points, tied = nil, 0, false
    for _, row in ipairs(ok and spent or {}) do
        if row[2] > points then best, points, tied = row[1], row[2], false
        elseif row[2] == points then tied = true end
    end
    return not tied and best or nil
end

function Bind.Me()
    local class = UnitClass and select(2, UnitClass("player"))
    local name, realm = UnitName and UnitName("player"), GetRealmName and GetRealmName()
    local spec = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup and C_SpecializationInfo.GetActiveSpecGroup()
    if issecretvalue and spec and issecretvalue(spec) then spec = nil end
    return { class = class, character = name and realm and (name .. " - " .. realm) or nil, spec = spec, tree = Tree(class) }
end

function Bind.Loads(one, me)
    local load = one.load
    if not load then return true end
    return (not load.class or load.class == me.class) and (not load.character or load.character == me.character)
        and (not load.spec or load.spec == me.spec) and (not load.tree or load.tree == me.tree)
end

-- Whether any of this character's bindings wants the game's group frames.
function Bind.ForFrames()
    local me = Bind.Me()
    for _, one in ipairs(Bind.List()) do
        if one.frames and not one.off and Bind.IsClick(one.key) and Bind.Loads(one, me) then return true end
    end
    return false
end
