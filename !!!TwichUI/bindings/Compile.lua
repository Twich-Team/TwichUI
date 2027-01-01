-- TwichUI bindings: turns saved bindings into what a secure button is given, and says in words what each does and
-- what is wrong with it (no frames). The game decides which clause applies at the moment of the press; nothing here or
-- anywhere in TwichUI chooses a spell or a target by looking at the fight.
--
--   C.Keys(list, me, names)  -> { { key, type = "macro", macrotext = ... } or { key, type = "macro", macro = name },
--                                 ids = { ... } }, problems[id] = { "text", ... }
--   C.Describe(binding, names) -> a sentence
--   names(binding) -> the name the game knows the spell or item by now, or nil

local R = TwichUI
local Bind = R.Bindings
local C = {}
R.BindingCompiler = C

local LIMIT = Bind.TEXT_MAX
local UNIT_WORDS = { mouseover = "the unit under the pointer", target = "your target", focus = "your focus",
    targettarget = "your target's target", player = "yourself", cursor = "the ground at the pointer" }

local function Name(one, names)
    local name = names and names(one) or one.name
    if not name then return nil end
    if one.kind == "spell" and one.rank then name = name .. "(" .. one.rank .. ")" end
    return name
end
C.Name = Name

local function Extras(one)
    local out = {}
    if one.form then out[#out + 1] = "form:" .. one.form end
    if one.stealth then out[#out + 1] = "stealth" end
    if one.combat then out[#out + 1] = one.combat == "in" and "combat" or "nocombat" end
    return out
end

-- "help" or "harm" where the game says the spell or item only goes one way; nil when both, neither or unknown.
local function Leaning(one)
    local api = one.kind == "item" and C_Item or one.kind == "spell" and C_Spell
    if not api then return nil end
    local function Is(fn)
        if not fn then return false end
        local ok, yes = pcall(fn, one.value)
        return ok and not (issecretvalue and issecretvalue(yes)) and yes == true
    end
    local help = Is(one.kind == "item" and api.IsHelpfulItem or api.IsSpellHelpful)
    local harm = Is(one.kind == "item" and api.IsHarmfulItem or api.IsSpellHarmful)
    if help ~= harm then return help and "help" or "harm" end
end

-- The targets a binding can really be tried on. You can't cast on yourself while dead, so "Who is: Dead" passes
-- Self by instead of letting it take the press.
local function Targets(one)
    local all = one.targets or {}
    if one.life ~= "dead" then return all end
    local out = {}
    for _, unit in ipairs(all) do if unit ~= "player" then out[#out + 1] = unit end end
    return out
end

-- The secure clauses of one binding, in the order the game tries them: each the inside of one [ ].
-- followed: another binding shares the key and comes after this one.
function C.Clauses(one, followed)
    local extras, out = Extras(one), {}
    local leaning = not one.react and Leaning(one)
    local function Add(parts)
        for _, extra in ipairs(extras) do parts[#parts + 1] = extra end
        out[#out + 1] = table.concat(parts, ",")
    end
    local targets = Targets(one)
    for i = 1, C.Reached(targets) do
        local unit = targets[i]
        local parts = { "@" .. unit }
        if unit ~= "player" and unit ~= "cursor" then
            -- A last "target" stays the usual target. Before another it has to exist, or [@target] takes every
            -- press, and be someone the spell can go on, so a heal passes a hostile target by.
            local after = targets[i + 1] or followed
            if one.react then parts[#parts + 1] = one.react
            elseif after and leaning then parts[#parts + 1] = leaning
            elseif unit ~= "target" or after then parts[#parts + 1] = "exists" end
            if one.life then parts[#parts + 1] = one.life == "alive" and "nodead" or "dead" end
        end
        Add(parts)
    end
    if not out[1] then
        -- the usual target: who it is must still be asked, or this takes every press from the ones after it
        local parts = { one.react or (followed and leaning) or nil }
        if one.life then parts[#parts + 1] = one.life == "alive" and "nodead" or "dead" end
        Add(parts)
    end
    return out
end

-- Whether a clause holds whenever it is reached, so nothing after it can.
local function Always(clause) return clause == "" or clause == "@player" or clause == "@cursor" end

-- How many of the chosen targets can ever be tried: yourself and the ground always apply, so they are the last.
function C.Reached(targets)
    for i, unit in ipairs(targets or {}) do
        if unit == "player" or unit == "cursor" then return i end
    end
    return targets and #targets or 0
end

-- What a clause asks for. One naming no unit asks the target, and asking what a unit is also asks that it is there.
local function Asks(clause)
    local out = {}
    for part in clause:gmatch("[^,]+") do out[part] = true end
    if not clause:find("@", 1, true) then out["@target"] = true end
    if out.help or out.harm or out.dead then out.exists = true end
    return out
end
-- Whether an earlier clause asks for nothing this one doesn't, so this one is never the first to hold.
local function Covered(clause, earlier)
    local asks = Asks(clause)
    for _, known in ipairs(earlier) do
        local all = true
        for part in pairs(Asks(known)) do
            if not asks[part] then all = false break end
        end
        if all then return true end
    end
    return false
end

local function Problem(problems, id, text)
    problems[id] = problems[id] or {}
    for _, known in ipairs(problems[id]) do if known == text then return end end
    table.insert(problems[id], text)
end

-- The game keeps these firing only at your current target: Auto Shot and a wand's Shoot (the ids Blizzard's own code uses).
local REPEATS = { [75] = true, [5019] = true }
local function Repeats(one) return one.kind == "spell" and REPEATS[one.value] == true end
C.Repeats = Repeats

local function Unit(clause) return clause:match("@(%a+)") or "target" end   -- no unit named: the target
local function Last(unit) return unit == "player" or unit == "cursor" end

-- One command for the bindings sharing a key. They are read target by target (every binding's mouseover, then every
-- binding's current target, and so on; yourself and the ground last), so one binding's Self step doesn't hide the next
-- binding. On the same target the narrower condition goes first, then list order. Clauses that always hold go at the
-- very end. A repeating shot aimed anywhere but your target first makes that enemy your target, or it stops after one
-- shot; "!" keeps another press from switching it off. casts: { { one, name, clauses }, ... } in list order. Returns the command, who is in it, and who closed it.
local function Merge(casts)
    local units, steps, always = {}, {}, {}
    for _, cast in ipairs(casts) do
        local before = #units + 1
        for i = #cast.clauses, 1, -1 do   -- backwards, so a new unit lands ahead of the ones this binding tries after it
            local unit, at = Unit(cast.clauses[i]), nil
            for k, known in ipairs(units) do if known == unit then at = k break end end
            if at then before = at else table.insert(units, before, unit) end
        end
        for _, clause in ipairs(cast.clauses) do
            local item = { clause = clause, cast = cast }
            if Always(clause) then
                always[#always + 1] = item
            else
                local unit = Unit(clause)
                local step = steps[unit] or {}
                steps[unit] = step
                local at = #step + 1
                for k, known in ipairs(step) do
                    if Covered(clause, { known.clause }) and not Covered(known.clause, { clause }) then at = k break end
                end
                table.insert(step, at, item)
            end
        end
    end
    local items = {}
    for _, last in ipairs({ false, true }) do
        for _, unit in ipairs(units) do
            if Last(unit) == last then
                for _, item in ipairs(steps[unit] or {}) do items[#items + 1] = item end
            end
        end
    end
    for _, item in ipairs(always) do items[#items + 1] = item end

    local written, segments, used, closed = {}, {}, {}, nil
    for _, item in ipairs(items) do
        if not closed and not Covered(item.clause, written) then
            written[#written + 1] = item.clause
            segments[#segments + 1] = item
            used[item.cast] = true
            if Always(item.clause) then closed = item.cast.name end
        end
    end
    local verb = "/use "
    for cast in pairs(used) do if cast.one.kind ~= "item" then verb = "/cast " end end
    local function Write(packed)   -- packed: conditions for the same spell share its name
        local out = {}
        for i, item in ipairs(segments) do
            local bracket = item.clause == "" and "" or "[" .. item.clause .. "]"
            local name, prior = item.cast.name, segments[i - 1]
            if packed and prior and prior.cast == item.cast and bracket ~= "" and prior.clause ~= "" then
                out[#out] = out[#out]:sub(1, -(#name + 2)) .. bracket .. " " .. name
            else
                out[#out + 1] = (bracket == "" and "" or bracket .. " ") .. name
            end
        end
        return verb .. table.concat(out, "; ")
    end
    -- enemies only, so no press for a heal or a friend ever changes the target
    local aim = {}
    for _, cast in ipairs(casts) do
        if used[cast] and cast.aims then
            for _, clause in ipairs(cast.aims) do aim[#aim + 1] = "[" .. clause .. "]" end
        end
    end
    local first = aim[1] and "/target " .. table.concat(aim) .. "\n" or ""
    local text = first .. Write(false)
    if #text > LIMIT then text = first .. Write(true) end
    return text, used, closed
end

-- The clauses that pick a repeating shot's target: its own, in its order, up to the last that names somewhere other
-- than your target. nil when it only ever goes on your target.
local function Aims(one, clauses)
    if one.react == "help" then return nil end
    local last = 0
    for i, clause in ipairs(clauses) do
        local unit = Unit(clause)
        if unit ~= "target" and not Last(unit) then last = i end
    end
    local out = {}
    for i = 1, last do
        local clause = clauses[i]
        if not Last(Unit(clause)) then
            local asks = Asks(clause)
            if not asks.harm then clause = clause .. ",harm" end
            if not (asks.nodead or asks.dead) then clause = clause .. ",nodead" end
            out[#out + 1] = clause
        end
    end
    return out[1] and out or nil
end

function C.Keys(list, me, names)
    local byKey, order, problems = {}, {}, {}
    for _, one in ipairs(list) do
        if not one.off and Bind.Loads(one, me) and not (one.group and not Bind.GroupOn(one.group)) then
            if not one.key then Problem(problems, one.id, "No key yet.")
            elseif not one.value then Problem(problems, one.id, "Nothing chosen to do.")
            elseif (one.kind == "spell" or one.kind == "item") and not Name(one, names) then
                Problem(problems, one.id, "The game hasn't named it yet.")
            else
                if not byKey[one.key] then byKey[one.key] = {} order[#order + 1] = one.key end
                table.insert(byKey[one.key], one)
            end
        end
    end
    local out = {}
    for _, key in ipairs(order) do
        local shared = byKey[key]
        local first = shared[1]
        local entry = { key = key, type = "macro", ids = { first.id } }
        if first.kind == "macro" or first.kind == "text" then
            entry[first.kind == "macro" and "macro" or "macrotext"] = first.value
            for i = 2, #shared do
                Problem(problems, shared[i].id, "Never happens: a macro above takes this key.")
            end
        else
            local casts, final, ending = {}, nil, 0
            for i, one in ipairs(shared) do
                if one.kind == "spell" or one.kind == "item" then
                    final = i
                    local targets = Targets(one)
                    local unit = targets[C.Reached(targets)]
                    if Last(unit) then ending = ending + 1 end
                end
            end
            for i, one in ipairs(shared) do
                if one.kind == "macro" or one.kind == "text" then
                    Problem(problems, one.id, "Never happens: macros can't share a key.")
                else
                    -- followed: something of another binding can be written after this one's steps
                    local targets = Targets(one)
                    local own = Last(targets[C.Reached(targets)]) and 1 or 0
                    local cast = { one = one, name = Name(one, names), clauses = C.Clauses(one, i < final or ending > own) }
                    if Repeats(one) then cast.aims, cast.name = Aims(one, cast.clauses), "!" .. cast.name end
                    casts[#casts + 1] = cast
                    if #Merge(casts) > LIMIT then
                        casts[#casts] = nil
                        Problem(problems, one.id, "Too much on one key: the game allows " .. LIMIT .. " characters.")
                    end
                end
            end
            local text, used, closed = Merge(casts)
            local ids = {}
            for _, cast in ipairs(casts) do
                if used[cast] then ids[#ids + 1] = cast.one.id
                elseif closed then
                    Problem(problems, cast.one.id, "Never happens: " .. closed .. " above always applies. Move this one up.")
                else
                    Problem(problems, cast.one.id, "Never happens: the conditions above already cover it. Move this one up or change its conditions.")
                end
            end
            -- nothing fitted: leave the key to whatever had it
            if ids[1] then entry.macrotext, entry.ids = text, ids
            else entry = nil end
        end
        out[#out + 1] = entry
    end
    return out, problems
end

local SHORT = { mouseover = "Pointer", target = "Target", focus = "Focus", targettarget = "Target's target",
    player = "Me", cursor = "Ground" }
-- A list row's worth: who, then when. No sentence to cut off.
function C.Summary(one)
    local out = {}
    for i = 1, C.Reached(one.targets) do out[#out + 1] = SHORT[one.targets[i]] end
    local parts = { out[1] and table.concat(out, ", then ") or (one.kind == "spell" or one.kind == "item") and "Usual target" or "Macro" }
    if one.react then parts[#parts + 1] = one.react == "help" and "friendly" or "hostile" end
    if one.life then parts[#parts + 1] = one.life end
    if one.combat then parts[#parts + 1] = one.combat == "in" and "in combat" or "out of combat" end
    if one.form then parts[#parts + 1] = "form " .. one.form end
    if one.stealth then parts[#parts + 1] = "stealthed" end
    return table.concat(parts, " · ")
end

function C.Describe(one, names)
    if not one.value then return "Choose what this key does." end
    local what
    if one.kind == "macro" then return "Runs your macro " .. one.value .. "."
    elseif one.kind == "text" then return "Runs the macro written here." end
    what = (one.kind == "item" and "Uses " or "Casts ") .. (Name(one, names) or "it")
    local units = {}
    local targets = Targets(one)
    for i = 1, C.Reached(targets) do
        local unit = targets[i]
        local word = UNIT_WORDS[unit]
        if unit ~= "player" and unit ~= "cursor" then
            local kind = (one.life == "dead" and "dead " or one.life == "alive" and "living " or "") .. (one.react == "help" and "friendly " or one.react == "harm" and "hostile " or "")
            if kind ~= "" then word = word .. " if " .. kind:gsub(" $", "") end
        end
        units[#units + 1] = word
    end
    if units[1] then what = what .. " on " .. table.concat(units, ", else ")
    elseif one.react or one.life then
        local kind = (one.life == "dead" and "dead " or one.life == "alive" and "living " or "")
            .. (one.react == "help" and "friendly " or one.react == "harm" and "hostile " or "")
        what = what .. " on your target if " .. kind:gsub(" $", "")
    end
    local when = {}
    if one.form then when[#when + 1] = one.form == 0 and "not in a form" or ("in form " .. one.form) end
    if one.stealth then when[#when + 1] = "stealthed" end
    if one.combat then when[#when + 1] = one.combat == "in" and "in combat" or "out of combat" end
    if when[1] then what = what .. ", only while " .. table.concat(when, " and ") end
    if Repeats(one) then
        for i = 1, C.Reached(targets) do
            local unit = targets[i]
            if unit ~= "target" and not Last(unit) and one.react ~= "help" then
                return what .. ". An enemy there becomes your target, so it keeps shooting."
            end
        end
    end
    return what .. "."
end
