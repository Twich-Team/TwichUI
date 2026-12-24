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

-- the cards as plain text: heading, then each row's cells
local function Plaintext(sections)
    local out = {}
    for _, section in ipairs(sections) do
        out[#out + 1] = section.title
        for _, row in ipairs(section.rows) do
            out[#out + 1] = "  " .. row.text
        end
        out[#out + 1] = ""
    end
    return table.concat(out, "\n")
end

local function Fill(card, section, colors)
    card:Begin()
    if section.head then card:Row(section.head, { head = true }) end
    for _, row in ipairs(section.rows) do card:Row(row.cells, { status = row.status, color = row.color or colors }) end
    card:End()
end

---------------------------------------------------------------------------
-- Record
---------------------------------------------------------------------------
local record = {}

local function RecordStatus()
    local on = S.Recording()
    record.toggle:SetLabel(on and "Stop recording" or "Start recording")
    record.icon:Set(on and "warn" or "wait")
    record.status:SetText(on and ("Recording: " .. S.Count() .. " events so far. Close this window and play; it keeps going.")
        or "Off. Nothing is being watched.")
    UI.Paint(record.status, on and "warning" or "bodyText")
    local list = S.List()
    record.empty:SetShown(#list == 0)
    for i, row in ipairs(record.rows) do
        local rec = list[i]
        row.frame:SetShown(rec ~= nil)
        if rec then
            row.cells[1]:SetText(DL.Fixture.Title(rec))
            row.number = i
            row.cells[2]:SetText(("%d events"):format(#rec.events))
            row.cells[3]:SetText(("%.0f s"):format(rec.duration or 0))
            row.cells[4]:SetText(("%d incident markers%s"):format(rec.markers or 0, rec.truncated and ", cut at the limit" or ""))
        end
    end
end

UI.Tab{ id = "record", label = "Record",
    build = function(panel)
        local width = panel:GetWidth()
        local add, used = Toolbar(panel)
        record.toggle = add("Start recording", 150, function()
            if S.Recording() then S.Stop() else S.Start() end
            RecordStatus()
        end, "primary")
        add("Mark an incident", 150, function() S.Mark("marked from the window"); RecordStatus() end)
        record.icon = UI.Status(panel, 18)
        record.icon:SetPoint("TOPLEFT", used() + 10, -5)
        record.status = Note(panel, used() + 28)

        local about = UI.Card(panel, "What a recording keeps", width, { { 36, width - 60 } })
        about:SetPoint("TOPLEFT", 0, -40)
        about:Begin()
        about:Row({ "Combat, group size and classes, your casts and effects on the group, your health and mana and a group healer's mana where readable, deaths, encounters." }, { status = "ok" })
        about:Row({ "What the game hid from addons at the time." }, { status = "ok" })
        about:Row({ "No character or realm names are stored." }, { status = "ok" })
        about:Row({ "In a fight: /tui dev mark <what happened>, then /tui dev stop." })
        about:Row({ "A recording replays a real fight through TwichUI, so a change can be checked without fighting again." })
        local top = 40 + about:End() + 12

        local listCard = UI.Card(panel, "Recordings (the last " .. S.KEEP .. " are kept)", width, {})
        listCard:SetPoint("TOPLEFT", 0, -top)
        listCard:SetHeight(46 + S.KEEP * 38)
        record.empty = UI.Text(listCard, "No recordings yet. Each one can be replayed here or exported as a regression fixture.",
            "supporting", "supportText", 13)
        record.empty:SetPoint("TOPLEFT", 14, -48); record.empty:SetWidth(width - 28)
        record.rows = {}
        for i = 1, S.KEEP do
            local row = { frame = UI.Frame(listCard), cells = {} }
            row.frame:SetSize(width - 16, 34)
            row.frame:SetPoint("TOPLEFT", 8, -(42 + (i - 1) * 38))
            if i % 2 == 0 then UI.Fill(row.frame, "bodyText", 0.035, "BACKGROUND") end
            for c, col in ipairs({ { 8, 280 }, { 300, 110 }, { 420, 70 }, { 500, 260 } }) do
                local fs = UI.Text(row.frame, "", "body", c == 1 and "titleText" or "bodyText", 12)
                fs:SetPoint("LEFT", col[1], 0); fs:SetWidth(col[2]); fs:SetWordWrap(false)
                row.cells[c] = fs
            end
            local function Button(label, x, fn)
                UI.Button(row.frame, label, 100, fn):SetPoint("RIGHT", -x, 0)
            end
            Button("Delete", 6, function() S.Delete(i); record.export:Hide(); RecordStatus() end)
            Button("Export", 112, function()
                record.export:Show()
                record.box:SetCopyText(S.FixtureText(i) or "")
                record.box:SelectAll()
            end)
            local edit = CreateFrame("EditBox", nil, row.frame)
            edit:SetPoint("LEFT", 6, 0); edit:SetSize(284, 24)
            edit:SetFontObject("GameFontHighlight"); edit:SetAutoFocus(false); edit:SetMaxLetters(40)
            UI.Fill(edit, "inputBackground", 1, "BACKGROUND")
            edit:Hide()
            local function Done()
                edit:ClearFocus(); edit:Hide(); row.cells[1]:Show()
            end
            edit:SetScript("OnEnterPressed", function()
                S.Rename(row.number, edit:GetText()); Done(); W.RefreshList(); RecordStatus()
            end)
            edit:SetScript("OnEscapePressed", Done)
            edit:SetScript("OnHide", function() edit:ClearFocus() end)
            Button("Rename", 324, function()
                row.cells[1]:Hide()
                edit:SetText(row.cells[1]:GetText() or "")
                edit:Show(); edit:SetFocus(); edit:HighlightText()
            end)
            Button("Replay", 218, function() W.Show("scenarios"); W.RefreshList(); W.Select("recording." .. i) end)
            record.rows[i] = row
        end

        local below = top + 46 + S.KEEP * 38 + 12
        record.export = UI.Card(panel, "Exported fixture (press Ctrl+C to copy)", width, {})
        record.export:SetPoint("TOPLEFT", 0, -below)
        record.export:SetHeight(panel:GetHeight() - below)
        record.box = UI.CopyBox(record.export)
        record.box:SetPoint("TOPLEFT", 8, -42); record.box:SetPoint("BOTTOMRIGHT", -16, 8)
        record.export:Hide()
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

-- what the client says, as { value, status }: readable, hidden, nothing there, or not on this client
local function Ask(fn, ...)
    if type(fn) ~= "function" then return "not on this client", "bad" end
    local result = { pcall(fn, ...) }
    if not result[1] then return "error: " .. (Plain(result[2]) and tostring(result[2]):sub(1, 80) or "hidden"), "bad" end
    local v = result[2]
    if not Plain(v) then return "hidden from addons", "warn" end
    if v == nil then return "nothing there", "unknown" end
    if type(v) == "table" then
        local parts = {}
        for k, x in pairs(v) do parts[#parts + 1] = tostring(k) .. " " .. (Plain(x) and tostring(x) or "hidden") end
        table.sort(parts)
        return table.concat(parts, ",  "), "ok"
    end
    return tostring(v), "ok"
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

local function Line(label, value, status)
    return { cells = { label, value }, status = status, text = label .. ": " .. value,
        color = { "supportText", status == "warn" and "warning" or status == "bad" and "error" or "bodyText" } }
end

local spellText = "Prayer of Mending"
local function Inspect()
    local version, build = "?", "?"
    if GetBuildInfo then version, build = GetBuildInfo() end
    local combat = InCombatLockdown and InCombatLockdown() or false
    local client = { title = "Reading", rows = {
        Line("Client", ("%s build %s"):format(tostring(version), tostring(build)), "ok"),
        Line("In combat", combat and "yes" or "no", combat and "warn" or "ok"),
    } }

    local now = { title = "Restrictions right now", rows = {} }
    local function Add(label, fn, arg, private)
        local value, status = Ask(fn, arg)
        -- names and ids are not kept: only whether they can be read
        if private and status == "ok" then value = "readable" end
        now.rows[#now.rows + 1] = Line(label, value, status)
    end
    Add("Auras hidden", C_Secrets and C_Secrets.ShouldAurasBeSecret)
    Add("Your health", UnitHealth, "player")
    Add("Your power", UnitPower, "player")
    Add("Your name", UnitName, "player", true)
    Add("Target name", UnitName, "target", true)
    Add("Target GUID", UnitGUID, "target", true)
    Add("Target health", UnitHealth, "target")
    Add("First party member GUID", UnitGUID, "party1", true)

    local spell = { title = "Spell: " .. spellText, rows = {} }
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(tonumber(spellText) or spellText)
    if info and Plain(info.spellID) then
        local id = info.spellID
        spell.rows[1] = Line("Spell id", tostring(id), "ok")
        local function More(label, fn)
            spell.rows[#spell.rows + 1] = Line(label, Ask(fn, id))
        end
        More("Aura secrecy", C_Secrets and C_Secrets.GetSpellAuraSecrecy)
        More("Aura secret now", C_Secrets and C_Secrets.ShouldSpellAuraBeSecret)
        More("Cooldown", C_Spell.GetSpellCooldown)
        More("Charges", C_Spell.GetSpellCharges)
    else
        spell.rows[1] = Line("Not found", "the client does not know this spell by that name or id for your character", "unknown")
    end

    local functions = { title = "Functions present", rows = {} }
    for _, path in ipairs(API) do
        local there = type(Lookup(path)) == "function"
        functions.rows[#functions.rows + 1] = Line(path, there and "present" or "missing", there and "ok" or "bad")
    end
    return { client, now, spell, functions }
end

local inspector = {}
local function DrawInspector()
    local data = inspector.combat or Inspect()
    inspector.data = data
    local c = inspector.cards
    for i, card in ipairs(c) do Fill(card, data[i]) end
    c[3].head:SetText(data[3].title)
    inspector.page:Stack({ c[1], c[2], c[3], c[4] })
    if inspector.page.text then inspector.page:ShowText(Plaintext(data)) end
end

UI.Tab{ id = "inspector", label = "Inspector",
    build = function(panel)
        local add, used = Toolbar(panel)
        add("Read again", 110, function()
            spellText = inspector.input:GetText(); inspector.combat = nil; DrawInspector()
        end, "primary")
        inspector.copy = add("Copy as text", 130, function()
            if inspector.page.text then inspector.page:ShowCards(); inspector.copy:SetLabel("Copy as text")
            else inspector.page:ShowText(Plaintext(inspector.data), true); inspector.copy:SetLabel("Show cards") end
        end)
        inspector.input = R.DesignComponents.Input(UI.Context(), panel, 240, spellText, function(text) spellText = text end)
        inspector.input:SetPoint("TOPLEFT", used() + 8, 0)
        Note(panel, used() + 256):SetText("Spell name or id, then Read again. In combat, type /tui dev inspect in chat.")
        inspector.page = UI.Page(panel, 40)
        local w = inspector.page.width
        inspector.cards = {}
        for i, title in ipairs({ "Reading", "Restrictions right now", "Spell", "Functions present" }) do
            inspector.cards[i] = UI.Card(inspector.page.content, title, w, { { 36, 380 }, { 430, w - 450 } })
        end
    end,
    show = function() DrawInspector() end }

-- in a fight the window stays closed: keep the reading to look at afterwards
function DL.InspectNow()
    inspector.combat = Inspect()
    TwichUIDeveloperLabDB = type(TwichUIDeveloperLabDB) == "table" and TwichUIDeveloperLabDB or {}
    TwichUIDeveloperLabDB.inspection = Plaintext(inspector.combat)
    R.Print("Developer Lab: restrictions read%s. /tui dev inspector shows them.", InCombatLockdown and InCombatLockdown() and " in combat" or "")
end
function DL.ClearInspection() inspector.combat = nil end

---------------------------------------------------------------------------
-- Health: performance, errors, blocked actions
---------------------------------------------------------------------------
local health = { blocked = {} }
DL.Blocked = health.blocked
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
    local fps = GetFramerate and GetFramerate()
    local now = { title = "Right now", rows = {
        Line("Frames per second", fps and ("%.0f"):format(fps) or "not known", not fps and "unknown" or fps >= 30 and "ok" or "warn"),
    } }
    local addons = { title = "Addons", head = { "Addon", "Memory", "Recent time per frame" }, rows = {} }
    if UpdateAddOnMemoryUsage then UpdateAddOnMemoryUsage() end
    local metric = Enum and Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric.RecentAverageTime
    for _, name in ipairs(ADDONS) do
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name) then
            local kb = GetAddOnMemoryUsage and GetAddOnMemoryUsage(name)
            local ms, slow = "not measured", false
            if metric and C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric then
                local ok, v = pcall(C_AddOnProfiler.GetAddOnMetric, name, metric)
                if ok and Plain(v) and type(v) == "number" then ms, slow = ("%.3f ms"):format(v), v > 1 end
            end
            local memory = kb and ("%.0f KB"):format(kb) or "not known"
            addons.rows[#addons.rows + 1] = { cells = { name, memory, ms }, status = slow and "warn" or "ok",
                text = ("%s: %s, %s"):format(name, memory, ms) }
        end
    end
    local function List(title, items, none)
        local section = { title = title, rows = {} }
        for _, e in ipairs(items) do section.rows[#section.rows + 1] = { cells = { e }, status = "bad", text = e } end
        if #items == 0 then section.rows[1] = { cells = { none }, status = "ok", text = none } end
        return section
    end
    return { now, addons, List("Lua errors TwichUI caught this session", R.RecentFaults or {}, "None."),
        List("Blocked or forbidden actions since the Lab loaded", health.blocked, "None.") }
end

local function DrawHealth()
    health.data = Health()
    local c = health.cards
    for i, card in ipairs(c) do Fill(card, health.data[i]) end
    health.page:Stack({ c[1], c[2], c[3], c[4] })
    if health.page.text then health.page:ShowText(Plaintext(health.data)) end
end

UI.Tab{ id = "health", label = "Health",
    build = function(panel)
        local add = Toolbar(panel)
        add("Refresh", 100, DrawHealth, "primary")
        health.copy = add("Copy as text", 130, function()
            if health.page.text then health.page:ShowCards(); health.copy:SetLabel("Copy as text")
            else health.page:ShowText(Plaintext(health.data), true); health.copy:SetLabel("Show cards") end
        end)
        health.page = UI.Page(panel, 40)
        local w, content = health.page.width, health.page.content
        health.cards = {
            UI.Card(content, "Right now", w, { { 36, 380 }, { 430, 300 } }),
            UI.Card(content, "Addons", w, { { 36, 380 }, { 430, 200 }, { 650, 300 } }),
            UI.Card(content, "Lua errors TwichUI caught this session", w, { { 36, w - 60 } }),
            UI.Card(content, "Blocked or forbidden actions since the Lab loaded", w, { { 36, w - 60 } }),
        }
    end,
    show = function() DrawHealth() end }
