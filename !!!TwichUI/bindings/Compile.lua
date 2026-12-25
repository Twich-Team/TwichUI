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

-- The secure clauses of one binding, in the order the game tries them: each the inside of one [ ].
function C.Clauses(one)
    local extras, out = Extras(one), {}
    local function Add(parts)
        for _, extra in ipairs(extras) do parts[#parts + 1] = extra end
        out[#out + 1] = table.concat(parts, ",")
    end
    for _, unit in ipairs(one.targets or {}) do
        local parts = { "@" .. unit }
        if unit ~= "player" and unit ~= "cursor" then
            if one.react then parts[#parts + 1] = one.react elseif unit ~= "target" then parts[#parts + 1] = "exists" end
            if one.life then parts[#parts + 1] = one.life == "alive" and "nodead" or "dead" end
        end
        Add(parts)
    end
    if not out[1] then Add({}) end
    return out
end

-- Whether a clause holds whenever it is reached, so nothing after it can.
local function Always(clause) return clause == "" or clause == "@player" or clause == "@cursor" end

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
                Problem(problems, shared[i].id, "Never happens: a macro above it already takes this key.")
            end
        else
            local clauses, seen, closed, verb = {}, {}, nil, nil
            local used = {}
            for _, one in ipairs(shared) do
                if one.kind == "macro" or one.kind == "text" then
                    Problem(problems, one.id, "Never happens: macros can't share a key with other bindings.")
                elseif closed then
                    Problem(problems, one.id, "Never happens: the binding above it on this key always applies.")
                else
                    local name, added = Name(one, names), {}
                    for _, clause in ipairs(C.Clauses(one)) do
                        if closed then break end
                        if not seen[clause] then
                            seen[clause] = true
                            added[#added + 1] = (clause == "" and "" or "[" .. clause .. "] ") .. name
                            if Always(clause) then closed = true end
                        end
                    end
                    if not added[1] then
                        Problem(problems, one.id, "Never happens: a binding above it has the same conditions.")
                    else
                        local kind = one.kind == "item" and "/use " or "/cast "
                        verb = (verb == nil or verb == kind) and kind or "/cast "
                        local line = table.concat(clauses, "; ")
                        local extra = table.concat(added, "; ")
                        if #line + #extra + 8 > LIMIT then
                            Problem(problems, one.id, "Too much on one key: the game allows " .. LIMIT .. " characters.")
                        else
                            for _, part in ipairs(added) do clauses[#clauses + 1] = part end
                            used[#used + 1] = one.id
                        end
                    end
                end
            end
            entry.macrotext, entry.ids = verb .. table.concat(clauses, "; "), used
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
    for _, unit in ipairs(one.targets or {}) do out[#out + 1] = SHORT[unit] end
    local parts = { out[1] and table.concat(out, ", then ") or (one.kind == "spell" or one.kind == "item") and "Usual target" or "Macro" }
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
    for _, unit in ipairs(one.targets or {}) do
        local word = UNIT_WORDS[unit]
        if unit ~= "player" and unit ~= "cursor" then
            local kind = (one.life == "dead" and "dead " or "") .. (one.react == "help" and "friendly " or one.react == "harm" and "hostile " or "")
            if kind ~= "" then word = word .. " if " .. kind:gsub(" $", "") end
        end
        units[#units + 1] = word
    end
    if units[1] then what = what .. " on " .. table.concat(units, ", else ") end
    local when = {}
    if one.form then when[#when + 1] = one.form == 0 and "not in a form" or ("in form " .. one.form) end
    if one.stealth then when[#when + 1] = "stealthed" end
    if one.combat then when[#when + 1] = one.combat == "in" and "in combat" or "out of combat" end
    if when[1] then what = what .. ", only while " .. table.concat(when, " and ") end
    return what .. "."
end
