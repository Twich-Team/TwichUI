-- TwichUI Developer Lab: replay and regression fixtures. A recording becomes a scenario; "freezing" a scenario writes
-- down what the feature concluded along the way, so a later change that alters it fails the offline run.
local R = TwichUI
local DL = R.DevLab
local F = {}
DL.Fixture = F

-- which adapter has something to say about a recording
function F.AdapterFor(events)
    for _, e in ipairs(events) do if e.spell == "mending" then return "echoes" end end
    return "replay"
end

-- what a recording is called: the name you gave it, or the class, length and number of pulls
function F.Title(recording)
    if type(recording.title) == "string" and recording.title ~= "" then return recording.title end
    local class, pulls, open = nil, 0, false
    for _, e in ipairs(recording.events or {}) do
        if e.kind == "unit" and e.unit == "player" then class = e.class
        elseif e.kind == "combat" then
            if e.on and not open then pulls = pulls + 1 end
            open = e.on and true or false
        end
    end
    class = class and (class:sub(1, 1) .. class:sub(2):lower()) or "Recording"
    return ("%s, %.0f s, %d pull%s"):format(class, recording.duration or 0, pulls, pulls == 1 and "" or "s")
end

function F.Scenario(recording, id, title)
    if type(recording) ~= "table" or type(recording.events) ~= "table" then return nil, "not a recording" end
    local events = DL.Copy(recording.events)
    return { id = id, adapter = F.AdapterFor(events), title = title or id, category = "recordings", source = "replay",
        summary = ("Recorded observations: %d events over %.0f s%s."):format(#events, recording.duration or 0,
            recording.truncated and ", cut at the limit" or ""),
        duration = (recording.duration or 0) + 2, events = events }
end

F.FIELDS = { echoes = { "status", "confidence", "charges", "recipient.unit" }, world = { "alive", "dead", "combat" }, replay = { "combat", "casts", "items" } }

-- returns a copy of def whose checks are the states the current code reaches after each event
function F.Freeze(def)
    local out = DL.Copy(def)
    out.checks = {}
    local probe = DL.Copy(def)
    probe.id, probe.checks = def.id .. "#freeze", {}
    if not DL.Scenario(probe) then return nil, "not a valid scenario" end
    local run = DL.NewRun(probe.id)
    local fields = F.FIELDS[def.adapter] or {}
    local last = {}
    local stops = run:Stops()
    for _, tick in ipairs(stops) do
        -- a second later, so delayed re-reads have happened
        local at = math.min(run:Total(), tick + 11) / DL.TICK
        if at * DL.TICK >= run.tick then
            run:Seek(at)
            local state = run:State()
            for _, field in ipairs(fields) do
                local v = DL.Field(state, field)
                if v ~= nil and last[field] ~= v and (type(v) ~= "table") then
                    last[field] = v
                    out.checks[#out.checks + 1] = { at = at, label = field .. " is " .. tostring(v), field = field, equals = v }
                end
            end
        end
    end
    run:Close()
    DL.Remove(probe.id)
    return out
end

local function Value(v)
    if type(v) == "string" then return (("%q"):format(v):gsub("\\\n", "\\n")) end
    return tostring(v)
end

local KEYS = { "at", "kind", "unit", "spell", "target", "name", "class", "role", "label", "charges", "duration",
    "remaining", "on", "auras", "identity", "cooldowns", "power", "phase", "health", "silent", "text", "value", "max", "type", "resting", "enemy", "dead",
    "maxCharges", "gcd", "item", "itemName", "castTime", "base", "hidden", "active", "dungeon", "killed", "total", "boss", "polarity", "mine" }
local function Row(t)
    local out = {}
    for _, k in ipairs(KEYS) do
        if t[k] ~= nil then out[#out + 1] = k .. " = " .. Value(t[k]) end
    end
    return "{ " .. table.concat(out, ", ") .. " }"
end

-- the scenario as a Lua file for tests/fixtures/devlab/
function F.Lua(def)
    local out = { "-- Developer Lab regression fixture. Synthetic replay: not proof of native behavior.",
        "TwichUI.DevLab.Scenario{",
        ("    id = %s, adapter = %s, title = %s,"):format(Value(def.id), Value(def.adapter), Value(def.title or def.id)),
        ("    category = %s, source = %s, duration = %s,"):format(Value(def.category or def.adapter), Value(def.source or "replay"), tostring(def.duration)),
        ("    summary = %s,"):format(Value(def.summary or "")),
        "    events = {" }
    for _, e in ipairs(def.events) do out[#out + 1] = "        " .. Row(e) .. "," end
    out[#out + 1] = "    },"
    out[#out + 1] = "    checks = {"
    for _, c in ipairs(def.checks or {}) do
        out[#out + 1] = ("        { at = %s, label = %s, field = %s, equals = %s },"):format(tostring(c.at), Value(c.label), Value(c.field), Value(c.equals))
    end
    out[#out + 1] = "    },"
    out[#out + 1] = "}"
    return table.concat(out, "\n") .. "\n"
end
