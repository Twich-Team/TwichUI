-- TwichUI bindings: what sharing carries (setup/TwichConfig.lua's "bindings" group). Spell and item bindings only:
-- a macro is text the game would run, so none is ever sent or accepted. Nothing of yours is removed or changed; what
-- arrives is added, turned off where its key is already in use.

local R = TwichUI
local Bind, C, E = R.Bindings, R.BindingCompiler, R.BindingEngine
local SH = {}
R.BindingShare = SH

local CARRIED = { spell = true, item = true }

local function Shareable()
    local out = {}
    for _, one in ipairs(Bind.List()) do
        if CARRIED[one.kind] and one.key and one.value and not one.private and not (one.load and one.load.character) then
            one.id, one.index = nil, nil
            out[#out + 1] = one
        end
    end
    return out
end

function SH.usable() return type(TwichUIDB) == "table" and type(TwichUIDB.ui) == "table" end
function SH.count() return #Shareable() end
function SH.label(n) return n == 1 and "1 binding, with its key" or ("%d bindings, with their keys"):format(n) end
function SH.export()
    local out = Shareable()
    return out[1] and { list = out } or nil
end

-- Anything that isn't a spell or item binding with a key refuses the group. A character's name never travels.
function SH.clean(raw)
    if type(raw) ~= "table" or type(raw.list) ~= "table" or #raw.list > Bind.MAX then return nil, "invalid" end
    local out, values = {}, 0
    for i = 1, #raw.list do
        local one = Bind.Clean(raw.list[i])
        if not (one and CARRIED[one.kind] and one.key and one.value) or (one.load and one.load.character) then
            return nil, "invalid"
        end
        one.id = nil
        out[#out + 1] = one
        values = values + 8 + #(one.targets or {})
    end
    if not out[1] then return nil, "empty" end
    return { list = out }, values
end

local function Label(one)
    return (E.Names(one) or one.name or (one.kind .. " " .. one.value))
end

-- The bindings that would be added: { { new = binding, keeps = who already has the key or nil, game = action } }, and how
-- many are here already.
function SH.plan(clean)
    local have, taken = {}, {}
    local me = Bind.Me()
    for _, one in ipairs(Bind.List()) do
        have[Bind.Signature(one)] = true
        if one.key and not one.off and Bind.Loads(one, me) then taken[one.key] = taken[one.key] or Label(one) end
    end
    local out, same, room = {}, 0, Bind.Room()
    for _, one in ipairs(clean.list) do
        if have[Bind.Signature(one)] then
            same = same + 1
        else
            local add = {}
            for k, v in pairs(one) do add[k] = v end
            local keeps = taken[one.key]
            if keeps then add.off = true end
            local game = GetBindingAction and GetBindingAction(one.key)
            if game == "" or (game and game:find("^CLICK TwichUIBindKey")) then game = nil end
            out[#out + 1] = { new = add, keeps = keeps, game = game, full = #out >= room or nil }
        end
    end
    return out, same
end

function SH.review(clean)
    local changes, same = SH.plan(clean)
    local rows = {}
    for _, change in ipairs(changes) do
        local one = change.new
        local result = "added: " .. C.Summary(one)
        local old = "not bound"
        if change.keeps then
            old, result = "your " .. change.keeps .. " keeps the key", "added, turned off"
        elseif change.game and not one.off then
            old = "the game's " .. (_G["BINDING_NAME_" .. change.game] or change.game)
        end
        if change.full then result = "not added: your list is full" end
        rows[#rows + 1] = { label = one.key .. "  " .. Label(one), key = "bind:" .. Bind.Signature(one), old = old, new = result }
    end
    return rows, same
end

function SH.apply(clean, plan, deferRefresh)
    local add = {}
    for _, change in ipairs(plan) do add[#add + 1] = change.new end
    local records = Bind.Append(add)
    if not deferRefresh then Bind.Notify() end
    return records
end

function SH.restore(records)
    local n = Bind.Remove(records)
    if n > 0 then Bind.Notify() end
    return n
end
