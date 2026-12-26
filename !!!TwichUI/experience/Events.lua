-- The Living Forge: moments the interface may answer with light, motion or sound. Modules say what happened; they do
-- not draw on each other. Game events stay on R:On; this is only for presentation.
--
--   V.On(name, fn) / V.Off(name, fn)
--   V.Emit(name, payload)    payload may be a table the caller reuses: a listener copies what it keeps
--
-- An input is not an outcome: "interaction.pressed" says a button was pressed, never that a spell was cast.

local R = TwichUI
local V = {}
R.Experience.Events = V

-- name -> the fields its payload may carry
V.NAMES = {
    ["interaction.pressed"] = { component = "string" },
    ["interaction.confirmed"] = { component = "string" },
    ["interaction.failed"] = { component = "string" },
    ["ability.ready"] = { component = "string", charge = "boolean" },
    ["ability.proc"] = { component = "string", on = "boolean" },
    ["context.changed"] = { presentation = "string", environment = "string", combat = "boolean" },
    ["reward.currency"] = { amount = "number", source = "string" },
    ["reward.item"] = { item = "number", source = "string" },
    ["progress.experience"] = { amount = "number" },
    ["progress.reputation"] = { amount = "number", faction = "number" },
    ["unit.restored"] = { source = "string", destination = "string" },
}

local listeners, KEPT = {}, 40
local seen, at, observing = {}, 0, 0
V.counts = {}

function V.On(name, fn)
    if not V.NAMES[name] then return false end
    local list = listeners[name]
    if not list then list = {} listeners[name] = list end
    for _, known in ipairs(list) do if known == fn then return true end end
    list[#list + 1] = fn
    return true
end
function V.Off(name, fn)
    local list = listeners[name]
    for i = list and #list or 0, 1, -1 do if list[i] == fn then table.remove(list, i) end end
end

-- While watched (the Developer Lab), the last few are kept.
function V.Observe(on) observing = math.max(0, observing + (on and 1 or -1)) end
function V.Recent()
    local out = {}
    for i = 1, math.min(at, KEPT) do out[i] = seen[(at - i) % KEPT + 1] end
    return out
end

function V.Emit(name, payload)
    local schema = V.NAMES[name]
    if not schema then return false end
    if payload then
        for field, value in pairs(payload) do
            if schema[field] ~= type(value) or (issecretvalue and issecretvalue(value)) then return false end
        end
    end
    V.counts[name] = (V.counts[name] or 0) + 1
    if observing > 0 then
        at = at + 1
        local parts = {}
        for field, value in pairs(payload or {}) do parts[#parts + 1] = field .. "=" .. tostring(value) end
        table.sort(parts)
        seen[(at - 1) % KEPT + 1] = { name = name, detail = table.concat(parts, " "), time = GetTime() }
    end
    local list = listeners[name]
    if list then
        for i = 1, #list do
            local fn = list[i]
            if fn then
                local ok, err = pcall(fn, payload, name)
                if not ok then R.Fault("experience event " .. name, err) end
            end
        end
    end
    return true
end
