-- TwichUI action bars: what sharing carries (setup/TwichConfig.lua's "actionBars" group): which bars are on, their shape,
-- look and effects. Never what is on the bars, a key, a bar's place on the screen, or whether TwichUI's bars are in use.
-- What arrives takes the place of the receiver's own settings, so the bars look as the sender's do; undo puts them back.

local R = TwichUI
local A = R.ActionBars
local SH = {}
R.ActionBarShare = SH

local function Copy(saved)
    local out = {}
    for id, one in pairs(saved or {}) do
        out[id] = {}
        for key, value in pairs(one) do out[id][key] = value end
    end
    return out
end
local function Order()
    local ids = { A.SHARED }
    for _, bar in ipairs(A.BARS) do ids[#ids + 1] = bar.id end
    return ids
end
local function Name(id) return id == A.SHARED and "Shared look" or A.byId[id].name end

-- Only what differs from how the bars ship, and only what is valid here.
local function Mine()
    local ui = type(TwichUIDB) == "table" and TwichUIDB.ui
    local saved = type(ui) == "table" and type(ui.actionBars) == "table" and ui.actionBars or {}
    local out, count = {}, 0
    for _, id in ipairs(Order()) do
        for key, value in pairs(type(saved[id]) == "table" and saved[id] or {}) do
            value = A.Current(key, value)
            if A.Valid(key, value, id) and (id ~= A.SHARED or A.SETTINGS[key].shared) then
                out[id] = out[id] or {}
                out[id][key] = value
                count = count + 1
            end
        end
    end
    return out, count
end

function SH.usable() return type(TwichUIDB) == "table" and type(TwichUIDB.ui) == "table" end
function SH.count() return (select(2, Mine())) end
function SH.label(n) return n == 1 and "1 setting" or ("%d settings"):format(n) end
function SH.export()
    local bars, count = Mine()
    return count > 0 and { bars = bars } or nil
end

-- One unknown bar or bad value refuses all of it: a setup from a later version is not half applied.
function SH.clean(raw)
    if type(raw) ~= "table" or type(raw.bars) ~= "table" then return nil, "shape" end
    local out, count = {}, 0
    for id, one in pairs(raw.bars) do
        if type(one) ~= "table" or not (id == A.SHARED or A.byId[id]) then return nil, "invalid" end
        out[id] = {}
        for key, value in pairs(one) do
            if not A.RETIRED[key] then
                value = A.Current(key, value)
                if not A.Valid(key, value, id) or (id == A.SHARED and not A.SETTINGS[key].shared)
                    or (A.SETTINGS[key].text and value:find("[%c|]")) then return nil, "invalid" end
                out[id][key] = value
                count = count + 1
            end
        end
    end
    if count == 0 then return nil, "empty" end
    return { bars = out }, count
end

local function Same(a, b)
    for key, value in pairs(a or {}) do if (b or {})[key] ~= value then return false end end
    for key, value in pairs(b or {}) do if (a or {})[key] ~= value then return false end end
    return true
end
-- { { id, old, new } } for the bars whose own settings would differ, and how many stay as they are.
function SH.plan(clean)
    local mine, out, same = Mine(), {}, 0
    for _, id in ipairs(Order()) do
        local old, new = mine[id], clean.bars[id]
        if not Same(old, new) then out[#out + 1] = { id = id, old = old, new = new }
        elseif new then same = same + 1 end
    end
    return out, same
end

local WORDS = { enabled = "on or off", perLine = "buttons in a row", growUp = "direction", growLeft = "direction", show = "when it shows",
    empties = "empty slots", restOpacity = "dimming", fade = "dimming", fadeWait = "dimming", fadeSpeed = "dimming", edge = "cooldowns", swipe = "cooldowns", numbers = "cooldowns",
    global = "cooldowns", ready = "cooldowns", readyCharge = "cooldowns", hover = "presses", press = "presses", zoom = "frame",
    range = "out of range", reverse = "cooldowns", quality = "item quality", turnShift = "page turns", turnCtrl = "page turns",
    turnAlt = "page turns", turnFriend = "page turns" }
local GROUPS = { "proc", "plate", "frame", "key", "count", "name" }
-- "size, frame and procs": what a bar's settings touch, in a player's words.
local function Says(one)
    if not one or next(one) == nil then return "as shipped" end
    local said, list = {}, {}
    for key in pairs(one) do
        local word = WORDS[key]
        for _, group in ipairs(GROUPS) do
            if not word and key:find("^" .. group) then word = ({ proc = "procs", plate = "panel", key = "key text", count = "count text", name = "macro names" })[group] or group end
        end
        word = word or key
        if not said[word] then said[word] = true list[#list + 1] = word end
    end
    table.sort(list)
    return table.concat(list, ", ")
end
function SH.review(clean)
    local changes, same = SH.plan(clean)
    local rows = {}
    for _, change in ipairs(changes) do
        rows[#rows + 1] = { label = Name(change.id), key = "bar:" .. change.id, old = "your own: " .. Says(change.old), new = "theirs: " .. Says(change.new) }
    end
    return rows, same
end

function SH.apply(clean, plan)
    local ui = TwichUIDB.ui
    local undo = { { kind = "actionBars", saved = type(ui.actionBars) == "table" and Copy(ui.actionBars) or nil }, count = #plan }
    ui.actionBars = Copy(clean.bars)
    A.Notify("config")
    return undo
end
function SH.restore(records)
    local n = 0
    for _, record in ipairs(records) do
        if type(record) == "table" and record.kind == "actionBars" then
            TwichUIDB.ui.actionBars = type(record.saved) == "table" and Copy(record.saved) or nil
            n = n + (type(records.count) == "number" and records.count or 1)
        end
    end
    if n > 0 then A.Notify("config") end
    return n
end
