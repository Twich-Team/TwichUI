-- Runtime probe: asks this client which of the names TwichUI uses exist (ProbeList.lua, from tools/compat/audit.py),
-- and what it restricts right now. Run it on each client, and again inside a dungeon fight.
local R = TwichUI
local DL = R.DevLab
local O = DL.Observatory

local function Lookup(name)
    local v = _G
    for part in name:gmatch("[^%.]+") do
        if type(v) ~= "table" then return nil end
        v = v[part]
    end
    return v
end

function O.Probe()
    local list = O.ProbeList or {}
    local out = { client = O.Client(), at = time and time() or 0, combat = InCombatLockdown and InCombatLockdown() and true or false,
        missing = {}, badEvents = {}, missingTemplates = {}, restrictions = {}, checked = 0 }
    for _, name in ipairs(list.functions or {}) do
        out.checked = out.checked + 1
        if Lookup(name) == nil then out.missing[#out.missing + 1] = name end
    end
    local valid = C_EventUtils and C_EventUtils.IsEventValid
    for _, event in ipairs(valid and list.events or {}) do
        out.checked = out.checked + 1
        local ok, yes = pcall(valid, event)
        if ok and not yes then out.badEvents[#out.badEvents + 1] = event end
    end
    local info = C_XMLUtil and C_XMLUtil.GetTemplateInfo
    for _, template in ipairs(info and list.templates or {}) do
        out.checked = out.checked + 1
        local ok, found = pcall(info, template)
        if not (ok and found) then out.missingTemplates[#out.missingTemplates + 1] = template end
    end
    local RA, types = C_RestrictedActions, Enum and Enum.AddOnRestrictionType
    if RA and RA.IsAddOnRestrictionActive and types then
        for name, value in pairs(types) do
            local ok, on = pcall(RA.IsAddOnRestrictionActive, value)
            if ok and not (issecretvalue and issecretvalue(on)) then out.restrictions[name] = on and true or false end
        end
    end
    if GetInstanceInfo then
        local _, kind, _, difficulty = GetInstanceInfo()
        out.instance = { kind = kind, difficulty = difficulty,
            follower = C_LFGInfo and C_LFGInfo.IsInLFGFollowerDungeon and C_LFGInfo.IsInLFGFollowerDungeon() or nil }
    end
    TwichUIDeveloperLabDB = type(TwichUIDeveloperLabDB) == "table" and TwichUIDeveloperLabDB or {}
    local db = TwichUIDeveloperLabDB
    db.probes = db.probes or {}
    db.probes[#db.probes + 1] = out
    while #db.probes > 8 do table.remove(db.probes, 1) end
    return out
end
