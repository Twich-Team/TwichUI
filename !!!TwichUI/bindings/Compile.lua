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

-- The secure clauses of one binding, in the order the game tries them: each the inside of one [ ].
-- followed: another binding shares the key and comes after this one.
function C.Clauses(one, followed)
    local extras, out = Extras(one), {}
    local leaning = not one.react and Leaning(one)
    local function Add(parts)
        for _, extra in ipairs(extras) do parts[#parts + 1] = extra end
        out[#out + 1] = table.concat(parts, ",")
    end
    for i = 1, C.Reached(one.targets) do
        local unit = one.targets[i]
        local parts = { "@" .. unit }
        if unit ~= "player" and unit ~= "cursor" then
            -- A last "target" stays the usual target. Before another it has to exist, or [@target] takes every
            -- press, and be someone the spell can go on, so a heal passes a hostile target by.
            local after = one.targets[i + 1] or followed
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
            local clauses, seen, closed, verb = {}, {}, nil, nil   -- seen: the clauses already written
            local used = {}
            local last   -- the last spell or item on the key; the ones before it must not swallow the press
            for i, one in ipairs(shared) do
                if one.kind == "spell" or one.kind == "item" then last = i end
            end
            for i, one in ipairs(shared) do
                if one.kind == "macro" or one.kind == "text" then
                    Problem(problems, one.id, "Never happens: macros can't share a key.")
                elseif closed then
                    Problem(problems, one.id, "Never happens: " .. closed .. " above always applies. Move this one up.")
                else
                    local name, added, fresh, always = Name(one, names), {}, {}, nil
                    for _, clause in ipairs(C.Clauses(one, i < last)) do
                        if not Covered(clause, seen) then
                            fresh[#fresh + 1] = clause
                            added[#added + 1] = (clause == "" and "" or "[" .. clause .. "] ") .. name
                            if Always(clause) then always = true break end
                        end
                    end
                    if not added[1] then
                        Problem(problems, one.id, "Never happens: the conditions above already cover it. Move this one up or change its conditions.")
                    else
                        local kind = one.kind == "item" and "/use " or "/cast "
                        local line = table.concat(clauses, "; ")
                        local extra = table.concat(added, "; ")
                        -- too long with the name after every condition: the game also takes them side by side
                        if #line + #extra + 8 > LIMIT and #fresh > 1 then
                            extra = "[" .. table.concat(fresh, "][") .. "] " .. name
                        end
                        if #line + #extra + 8 > LIMIT then
                            Problem(problems, one.id, "Too much on one key: the game allows " .. LIMIT .. " characters.")
                        else
                            verb = (verb == nil or verb == kind) and kind or "/cast "
                            for _, clause in ipairs(fresh) do seen[#seen + 1] = clause end
                            closed = always and name
                            clauses[#clauses + 1] = extra
                            used[#used + 1] = one.id
                        end
                    end
                end
            end
            -- nothing fitted: leave the key to whatever had it
            if used[1] then entry.macrotext, entry.ids = verb .. table.concat(clauses, "; "), used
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
    for i = 1, C.Reached(one.targets) do
        local unit = one.targets[i]
        local word = UNIT_WORDS[unit]
        if unit ~= "player" and unit ~= "cursor" then
            local kind = (one.life == "dead" and "dead " or "") .. (one.react == "help" and "friendly " or one.react == "harm" and "hostile " or "")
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
    return what .. "."
end
