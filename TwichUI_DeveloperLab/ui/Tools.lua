-- TwichUI Developer Lab: the Record, Inspector and Health tabs. All read only, and sampled only while on screen.
local R = TwichUI
local DL = R.DevLab
local UI, W, S = DL.UI, DL.Window, DL.Session

local function Toolbar(panel)
    local x = 0
    return function(label, w, fn, variant)
        local b = UI.Button(panel, label, w, fn, variant)
        b:SetPoint("TOPLEFT", x, 0)
        x = x + w + 6
        return b
    end, function() return x end
end

local function Note(panel, x)
    local fs = UI.Text(panel, "", "supporting", "supportText", 12)
    fs:SetPoint("TOPLEFT", x + 8, -7)
    fs:SetWidth(panel:GetWidth() - x - 16)
    return fs
end

local function Well(panel, top)
    local well = UI.Panel(panel, panel:GetWidth(), panel:GetHeight() - top)
    well:SetPoint("TOPLEFT", 0, -top)
    local box = UI.CopyBox(well)
    box:SetPoint("TOPLEFT", 6, -6); box:SetPoint("BOTTOMRIGHT", -14, 6)
    return box
end

---------------------------------------------------------------------------
-- Record
---------------------------------------------------------------------------
local record = {}

local function RecordStatus()
    record.toggle:SetLabel(S.Recording() and "Stop recording" or "Start recording")
    record.status:SetText(S.Recording() and ("Recording: " .. S.Count() .. " events so far. Close this window and play; it keeps going.")
        or "Off. Nothing is being watched.")
    local list = S.List()
    record.empty:SetShown(#list == 0)
    for i, row in ipairs(record.rows) do
        local rec = list[i]
        row.frame:SetShown(rec ~= nil)
        if rec then
            row.label:SetText(("%s   %d events, %.0f s, %d incident markers%s"):format(rec.created or "?", #rec.events, rec.duration or 0,
                rec.markers or 0, rec.truncated and " (cut at the limit)" or ""))
        end
    end
end

UI.Tab{ id = "record", label = "Record",
    build = function(panel)
        local add, width = Toolbar(panel)
        record.toggle = add("Start recording", 150, function()
            if S.Recording() then S.Stop() else S.Start() end
            RecordStatus()
        end, "primary")
        add("Mark an incident", 150, function() S.Mark("marked from the window"); RecordStatus() end)
        record.status = Note(panel, width())
        local about = UI.Text(panel, "A recording keeps what the game tells addons: combat, group size and classes, your own casts and effects on the group, deaths, encounters, and what was hidden. No character or realm names are stored. In a fight use /tui dev mark <what happened>, and /tui dev stop.", "supporting", "supportText", 13)
        about:SetPoint("TOPLEFT", 0, -40); about:SetWidth(panel:GetWidth()); about:SetJustifyV("TOP")
        record.empty = UI.Text(panel, "No recordings yet. The last " .. S.KEEP .. " are kept here, ready to replay or export as regression fixtures.", "supporting", "supportText", 13)
        record.empty:SetPoint("TOPLEFT", 10, -100); record.empty:SetWidth(panel:GetWidth() - 20)
        record.rows = {}
        for i = 1, S.KEEP do
            local row = { frame = UI.Panel(panel, panel:GetWidth(), 36) }
            row.frame:SetPoint("TOPLEFT", 0, -90 - (i - 1) * 42)
            row.label = UI.Text(row.frame, "", "body", "bodyText", 13)
            row.label:SetPoint("LEFT", 10, 0); row.label:SetWidth(panel:GetWidth() - 380); row.label:SetWordWrap(false)
            local function Button(label, x, fn)
                local b = UI.Button(row.frame, label, 110, fn)
                b:SetPoint("RIGHT", -x, 0)
            end
            Button("Delete", 8, function() S.Delete(i); record.box:SetCopyText(""); RecordStatus() end)
            Button("Export", 124, function()
                record.box:SetCopyText(S.FixtureText(i) or "")
                record.box:SelectAll()
            end)
            Button("Replay", 240, function() W.Show("scenarios"); W.RefreshList(); W.Select("recording." .. i) end)
            record.rows[i] = row
        end
        record.box = Well(panel, 90 + S.KEEP * 42)
    end,
    show = function(panel)
        RecordStatus()
        panel:SetScript("OnUpdate", function(self, elapsed)
            self.since = (self.since or 0) + elapsed
            if self.since > 0.5 then self.since = 0; RecordStatus() end
        end)
    end,
    hide = function(panel) panel:SetScript("OnUpdate", nil) end }

---------------------------------------------------------------------------
-- Inspector: what this client lets addons read right now
---------------------------------------------------------------------------
local function Plain(v) return not (issecretvalue and issecretvalue(v)) end

local function Ask(fn, ...)
    if type(fn) ~= "function" then return "not on this client" end
    local result = { pcall(fn, ...) }
    if not result[1] then return "error: " .. (Plain(result[2]) and tostring(result[2]):sub(1, 80) or "hidden") end
    local v = result[2]
    if not Plain(v) then return "HIDDEN from addons" end
    if type(v) == "table" then
        local parts = {}
        for k, x in pairs(v) do parts[#parts + 1] = tostring(k) .. "=" .. (Plain(x) and tostring(x) or "HIDDEN") end
        table.sort(parts)
        return table.concat(parts, "  ")
    end
    return tostring(v)
end

local API = { "C_UnitAuras.GetUnitAuras", "C_UnitAuras.GetAuraDataByIndex", "C_UnitAuras.GetAuraDuration",
    "C_UnitAuras.GetAuraApplicationDisplayCount", "C_Spell.GetSpellCooldown", "C_Spell.GetSpellCooldownDuration",
    "C_Spell.GetSpellCharges", "C_DurationUtil.CreateDurationTextBinding", "C_CurveUtil.CreateCurve",
    "C_Secrets.ShouldAurasBeSecret", "C_Secrets.ShouldSpellAuraBeSecret", "C_Secrets.GetSpellAuraSecrecy",
    "C_Secrets.GetPowerTypeSecrecy", "C_AddOnProfiler.GetAddOnMetric", "issecretvalue" }

local function Lookup(path)
    local v = _G
    for part in path:gmatch("[^%.]+") do v = type(v) == "table" and v[part] or nil end
    return v
end

local spellText = "Prayer of Mending"
local function Inspect()
    local out = {}
    local function Add(a, b) out[#out + 1] = b and ("%-44s %s"):format(a, b) or a end
    local version, build = "?", "?"
    if GetBuildInfo then version, build = GetBuildInfo() end
    Add(("Client %s build %s. In combat: %s. Read at %.1f."):format(tostring(version), tostring(build),
        tostring(InCombatLockdown and InCombatLockdown() or false), GetTime()))
    Add("")
    Add("Restrictions right now")
    Add("  auras hidden", Ask(C_Secrets and C_Secrets.ShouldAurasBeSecret))
    Add("  your health", Ask(UnitHealth, "player"))
    Add("  your power", Ask(UnitPower, "player"))
    Add("  your name", Ask(UnitName, "player"))
    Add("  target name", Ask(UnitName, "target"))
    Add("  target GUID", Ask(UnitGUID, "target"))
    Add("  target health", Ask(UnitHealth, "target"))
    Add("  first party member GUID", Ask(UnitGUID, "party1"))
    Add("")
    Add("Spell: " .. spellText)
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(tonumber(spellText) or spellText)
    if info and Plain(info.spellID) then
        local id = info.spellID
        Add("  spell id", tostring(id))
        Add("  aura secrecy", Ask(C_Secrets and C_Secrets.GetSpellAuraSecrecy, id))
        Add("  aura secret now", Ask(C_Secrets and C_Secrets.ShouldSpellAuraBeSecret, id))
        Add("  cooldown", Ask(C_Spell.GetSpellCooldown, id))
        Add("  charges", Ask(C_Spell.GetSpellCharges, id))
    else
        Add("  the client does not know this spell by that name or id for your character")
    end
    Add("")
    Add("Functions present")
    for _, path in ipairs(API) do Add("  " .. path, type(Lookup(path)) == "function" and "yes" or "no") end
    return table.concat(out, "\n")
end

local inspector = {}
UI.Tab{ id = "inspector", label = "Inspector",
    build = function(panel)
        local add, width = Toolbar(panel)
        add("Read again", 110, function() spellText = inspector.input:GetText(); inspector.box:SetCopyText(Inspect()) end, "primary")
        add("Select all", 100, function() inspector.box:SelectAll() end)
        inspector.input = R.DesignComponents.Input(UI.Context(), panel, 240, spellText, function(text) spellText = text end)
        inspector.input:SetPoint("TOPLEFT", width() + 8, 0)
        local hint = Note(panel, width() + 256)
        hint:SetText("Spell name or id, then Read again. In combat, run it from the chat: /tui dev inspect")
        inspector.box = Well(panel, 40)
    end,
    show = function() inspector.box:SetCopyText(inspector.combat or Inspect()) end }

-- in a fight the window stays closed: keep the reading to look at afterwards
function DL.InspectNow()
    inspector.combat = Inspect()
    TwichUIDeveloperLabDB = type(TwichUIDeveloperLabDB) == "table" and TwichUIDeveloperLabDB or {}
    TwichUIDeveloperLabDB.inspection = inspector.combat
    R.Print("Developer Lab: restrictions read%s. /tui dev inspector shows them.", InCombatLockdown and InCombatLockdown() and " in combat" or "")
end
function DL.ClearInspection() inspector.combat = nil end

---------------------------------------------------------------------------
-- Health: performance, errors, blocked actions
---------------------------------------------------------------------------
local health = { blocked = {} }
local watch = CreateFrame("Frame")
pcall(watch.RegisterEvent, watch, "ADDON_ACTION_BLOCKED")
pcall(watch.RegisterEvent, watch, "ADDON_ACTION_FORBIDDEN")
watch:SetScript("OnEvent", function(_, event, addon, what)
    if Plain(addon) and type(addon) == "string" and addon:find("TwichUI") and #health.blocked < 20 then
        health.blocked[#health.blocked + 1] = event .. " " .. addon .. " " .. (Plain(what) and tostring(what) or "")
    end
end)

local ADDONS = { "!!!TwichUI", "TwichUI_Settings", "TwichUI_Workshop", "TwichUI_Fishing", "TwichUI_DeveloperLab", "TwichUI_Diagnostics" }

local function Health()
    local out = {}
    local function Add(a, b) out[#out + 1] = b and ("%-36s %s"):format(a, b) or a end
    Add("Frames per second", GetFramerate and ("%.0f"):format(GetFramerate()) or "?")
    Add("")
    Add("Addon                                memory (KB)   recent ms per frame")
    if UpdateAddOnMemoryUsage then UpdateAddOnMemoryUsage() end
    local metric = Enum and Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric.RecentAverageTime
    for _, name in ipairs(ADDONS) do
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name) then
            local kb = GetAddOnMemoryUsage and GetAddOnMemoryUsage(name)
            local ms = "not measured"
            if metric and C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric then
                local ok, v = pcall(C_AddOnProfiler.GetAddOnMetric, name, metric)
                if ok and Plain(v) and type(v) == "number" then ms = ("%.3f"):format(v) end
            end
            out[#out + 1] = ("%-36s %-13s %s"):format(name, kb and ("%.0f"):format(kb) or "?", ms)
        end
    end
    Add("")
    Add(("Lua errors TwichUI caught this session: %d"):format(#(R.RecentFaults or {})))
    for _, e in ipairs(R.RecentFaults or {}) do Add("  " .. e) end
    Add("")
    Add(("Blocked or forbidden actions seen since the Lab loaded: %d"):format(#health.blocked))
    for _, e in ipairs(health.blocked) do Add("  " .. e) end
    return table.concat(out, "\n")
end

UI.Tab{ id = "health", label = "Health",
    build = function(panel)
        local add = Toolbar(panel)
        add("Refresh", 100, function() health.box:SetCopyText(Health()) end, "primary")
        add("Select all", 100, function() health.box:SelectAll() end)
        health.box = Well(panel, 40)
    end,
    show = function() health.box:SetCopyText(Health()) end }
