-- TwichUI Developer Lab: the registry every scenario and adapter goes through. docs/developer-lab.md
-- DEVELOPMENT ONLY: a load-on-demand addon that is never packaged for players. Everything in core/, adapters/ and
-- scenarios/ is plain Lua with no game API, so the same files run in the game and offline (tools/devlab/run.lua).
-- All data in here is synthetic or replayed. It never writes a profile, never touches a secure frame and never calls a
-- protected function.
local R = TwichUI
local DL = R.DevLab or {}
R.DevLab = DL

DL.VERSION = "0.1.0"
DL.adapters, DL.adapterOrder = DL.adapters or {}, DL.adapterOrder or {}
DL.scenarios, DL.scenarioOrder = DL.scenarios or {}, DL.scenarioOrder or {}
DL.rejected = DL.rejected or {}

local function Reject(kind, def, why)
    local id = type(def) == "table" and tostring(def.id) or "?"
    DL.rejected[#DL.rejected + 1] = { kind = kind, id = id, why = why }
    return nil, why
end

-- def: { id, title, new = function(run) -> instance }
-- instance: apply(event), tick(), state(), describe(state) -> { {label, value, tone}, ... }, close()
function DL.Adapter(def)
    if type(def) ~= "table" or type(def.id) ~= "string" or type(def.new) ~= "function" then return Reject("adapter", def, "needs id and new") end
    if not DL.adapters[def.id] then DL.adapterOrder[#DL.adapterOrder + 1] = def.id end
    DL.adapters[def.id] = def
    return def
end

-- def: { id, adapter, title, summary, category, duration, units = {...}, events = {{at, kind, ...}},
--        checks = {{at, label, field = "a.b", equals = v} | {at, label, test = function(state, world) end}},
--        source = "simulation" | "replay" }
function DL.Scenario(def)
    if type(def) ~= "table" or type(def.id) ~= "string" or def.id == "" then return Reject("scenario", def, "no id") end
    if DL.scenarios[def.id] then return Reject("scenario", def, "duplicate id") end
    if type(def.adapter) ~= "string" then return Reject("scenario", def, "no adapter") end
    if type(def.events) ~= "table" then return Reject("scenario", def, "no events") end
    local last = 0
    for i, e in ipairs(def.events) do
        if type(e.at) ~= "number" or e.at < 0 or type(e.kind) ~= "string" then return Reject("scenario", def, "bad event " .. i) end
        if e.at < last then return Reject("scenario", def, "events out of order at " .. i) end
        last = e.at
    end
    for i, c in ipairs(def.checks or {}) do
        if type(c.at) ~= "number" or type(c.label) ~= "string" or not (c.field or c.test) then return Reject("scenario", def, "bad check " .. i) end
        if c.at > last then last = c.at end
    end
    def.title = def.title or def.id
    def.summary = def.summary or ""
    def.category = def.category or def.adapter
    def.source = def.source or "simulation"
    def.duration = math.max(def.duration or 0, last + 1)
    DL.scenarios[def.id] = def
    DL.scenarioOrder[#DL.scenarioOrder + 1] = def.id
    return def
end

function DL.Remove(id)
    if not DL.scenarios[id] then return end
    DL.scenarios[id] = nil
    for i, v in ipairs(DL.scenarioOrder) do if v == id then table.remove(DL.scenarioOrder, i) break end end
end

function DL.List(adapter)
    local out = {}
    for _, id in ipairs(DL.scenarioOrder) do
        local s = DL.scenarios[id]
        if not adapter or s.adapter == adapter then out[#out + 1] = s end
    end
    return out
end

function DL.Copy(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in pairs(v) do c[k] = DL.Copy(x) end
    return c
end
