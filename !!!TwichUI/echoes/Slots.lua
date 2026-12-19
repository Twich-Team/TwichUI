-- TwichUI: Echoes of Faith, native aura slots (prototype)
-- The game's own AuraContainer ("CustomAuraContainerTemplate", Blizzard_AuraContainer) draws auras on the game's side, so
-- it keeps working while aura data is hidden from Lua. One container per group unit (you and party1-4) watches that unit
-- for YOUR helpful aura ("HELPFUL|PLAYER") whose spell ID is Prayer of Mending. The game documents that filtering helpful
-- auras on group members by spell ID is permitted even in combat. Each container has one aura slot whose button we dress
-- with an icon, a native Cooldown, a native count and the unit's name; the game shows, hides and fills it. Lua never reads
-- the aura, so nothing here can be stale or guessed: no aura, no icon.
--
-- Written against Blizzard's documented AuraContainer API (Blizzard_AuraContainer in the game's UI source). No third-party
-- addon code is used or copied.
--
-- Limits we know of: the slot's own state is mostly hidden from us (that is the point), so what it shows is verified by
-- eye and by `/tui eof slots`, which reports what it can read. Frames are built out of combat only. Raid units are not
-- covered yet (party and you only). Opt-in: setting "slotDisplay" (replaces the scanner display while on).

local R = TwichUI
local E, S, C, T = R.Echoes, R.EchoesSpell, R.EchoesConfig, R.EchoesTracker
local X = {}
R.EchoesSlots = X

local Plain = S.Plain
local UNITS = { "player", "party1", "party2", "party3", "party4" }
local SIZE = 30
local PIPS, PIP = 5, 12   -- the most charges Prayer of Mending is known to carry (5 in this client)
local holder, evf, art, mockGems
local ART = "media\\echoes\\"
-- Dawnweaver geometry (docs/evidence/echoes-dawnweaver/placement.json): pixels in the 1024 border texture, y down.
local DW = { canvas = 1024, reg = { x = 432, y = 311, size = 452 }, gem = 98,
    pips = { { 246, 376 }, { 250, 478 }, { 268, 576 }, { 304, 669 }, { 361, 744 } } }
local function Dawn() return C.Get("theme") == "dawnweaver" end
local slots = {}          -- unit -> { container, slot, label }
local running = false
X.log = {}                -- brief ring of what the slots reported: { t, event, combat, shown = {unit = state} }
X.status = "off"          -- off | waiting (frames not built yet) | ready | unsupported
X.why = nil

local function Anchor()
    local portrait
    local CP = R.ClassPortraitDisplay
    if CP and CP.Find then local _, p = CP.Find(); portrait = p end
    portrait = portrait or _G.PlayerFrame or UIParent
    holder:SetScale(C.Get("scale") / 100)
    holder:SetAlpha(C.Get("opacity") / 100)
    holder:ClearAllPoints()
    holder:SetPoint("LEFT", portrait, "RIGHT", 6, 0)   -- beside the portrait, not on it (unit frames draw over their own corners)
    holder:SetFrameLevel(math.min(65000, (portrait.GetFrameLevel and portrait:GetFrameLevel() or 0) + 40))
end

local function Portrait()
    local CP = R.ClassPortraitDisplay
    if CP and CP.Find then local _, p = CP.Find(); if p then return p end end
end

-- The Dawnweaver ornament: our own frame over the portrait, scaled from the portrait's size. Out of combat only.
local sizeHooked
local function Place()
    if not art or (InCombatLockdown and InCombatLockdown()) then return end
    local p = Portrait()
    if not p then art:Hide(); return false end
    local w = p:GetWidth()
    if not (Plain(w) and type(w) == "number" and w > 0) then return false end
    local s = w / DW.reg.size
    art:SetScale(1)
    art:ClearAllPoints()
    art:SetSize(DW.canvas * s, DW.canvas * s)
    art:SetPoint("TOPLEFT", p, "TOPLEFT", -DW.reg.x * s, DW.reg.y * s)
    art:SetFrameStrata(p:GetFrameStrata())
    art:SetFrameLevel(math.min(65000, p:GetFrameLevel() + 30))
    for i, pt in ipairs(DW.pips) do
        if mockGems and mockGems[i] then
            mockGems[i]:SetSize(DW.gem * s, DW.gem * s)
            mockGems[i]:ClearAllPoints()
            mockGems[i]:SetPoint("CENTER", art, "TOPLEFT", pt[1] * s, -pt[2] * s)
        end
        for _, entry in pairs(slots) do
            local g = entry.gems and entry.gems[i]
            if g then
                pcall(g.SetSize, g, DW.gem * s, DW.gem * s)
                pcall(g.ClearAllPoints, g)
                pcall(g.SetPoint, g, "CENTER", art, "TOPLEFT", pt[1] * s, -pt[2] * s)
            end
        end
    end
    if art.unknown then art.unknown:ClearAllPoints(); art.unknown:SetPoint("CENTER", p, "CENTER") end
    if not sizeHooked and p.HookScript then
        sizeHooked = true
        p:HookScript("OnSizeChanged", function() if running then Place() end end)
    end
    return true
end

local function BuildArt()
    if art then return end
    art = CreateFrame("Frame", "TwichUIEchoesDawnweaver", UIParent)
    art:EnableMouse(false)
    local border = art:CreateTexture(nil, "ARTWORK")
    border:SetAllPoints(art)
    border:SetTexture(R.PATH .. ART .. "DawnweaverBorder")
    art.border = border
    art.unknown = art:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    art.unknown:SetText("?")
    art.unknown:Hide()
    mockGems = {}
    for i = 1, 5 do
        local g = art:CreateTexture(nil, "OVERLAY")
        g:SetTexture(R.PATH .. ART .. "DawnweaverGemLit")
        g:Hide()
        mockGems[i] = g
    end
end

-- Enable the slots of the chosen theme only (plain pips or Dawnweaver gems), and show or hide the ornament.
local function ApplyTheme()
    if InCombatLockdown and InCombatLockdown() then return end
    local dawn = Dawn() and running
    if dawn then BuildArt(); if Place() ~= false then art:Show() end elseif art then art:Hide() end
    for _, entry in pairs(slots) do
        for i = 1, PIPS do
            if entry.pips and entry.pips[i] then pcall(entry.container.SetAuraSlotEnabled, entry.container, "pip" .. i, not dawn) end
            if entry.gems and entry.gems[i] then pcall(entry.container.SetAuraSlotEnabled, entry.container, "gem" .. i, dawn) end
        end
    end
    if art then art.unknown:SetShown(dawn and X.status ~= "ready") end
end
X.ApplyTheme = ApplyTheme

local function NameOf(unit)
    local ok, n = pcall(UnitName, unit)
    return (ok and Plain(n) and type(n) == "string") and n or ""
end

local function Build(unit)
    local container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    container:SetSize(1, 1)
    container:SetPoint("CENTER", holder, "CENTER")
    container:SetUnit(unit)
    container:SetEnabled(true)
    local entry = { container = container }
    local function Init(button)
        button:SetSize(SIZE, SIZE)
        local icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints(button)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        button:SetIcon(icon)
        local cd = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
        cd:SetAllPoints(button)
        cd:SetDrawEdge(false)
        button:SetDurationCooldown(cd)
        local count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -1)
        button:SetApplicationCount(count, { minDisplayCount = 1 })
        local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("TOP", button, "BOTTOM", 0, -1)
        label:SetText(NameOf(unit))
        entry.label = label
    end
    entry.slot = container:AddAuraSlot("prayer", "HELPFUL|PLAYER", {
        initializeFrame = Init,
        candidateFilters = { includeSpellIDs = { [S.AURA_ID] = true } },   -- the buff only: a wider list showed a different aura
    })
    entry.slot:SetPoint("CENTER", holder, "CENTER")
    -- Charge pips (plain test): pip i is a native StatusBar fed the aura's stack count over the window i-1..i, so it is full
    -- only while there are at least i charges. The game does the comparing; Lua never sees the count. One slot per pip
    -- because a button takes a single application bar. Each pip also has a dark backing that shows with the aura, so the
    -- used charges read as empty boxes.
    entry.pips = {}
    for i = 1, PIPS do
        local function InitPip(button)
            button:SetSize(PIP, PIP)
            local back = button:CreateTexture(nil, "BACKGROUND")
            back:SetAllPoints(button)
            back:SetColorTexture(0.1, 0.09, 0.07, 0.85)
            local bar = CreateFrame("StatusBar", nil, button)
            bar:SetAllPoints(button)
            bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
            bar:SetStatusBarColor(0.95, 0.85, 0.5)
            button:SetApplicationBar(bar, { minApplications = i - 1, maxApplications = i })
        end
        local pip = container:AddAuraSlot("pip" .. i, "HELPFUL|PLAYER", {
            initializeFrame = InitPip,
            candidateFilters = { includeSpellIDs = { [S.AURA_ID] = true } },
        })
        pip:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", (i - 1) * (PIP + 2), -16)
        entry.pips[i] = pip
    end
    -- Dawnweaver gems: the same windowed bars, but the bar's texture is the lit crystal, placed in the border's sockets.
    -- Disabled unless the theme is on. A dormant socket is painted into the border, so an empty gem draws nothing.
    entry.gems = {}
    for i = 1, PIPS do
        local function InitGem(button)
            button:SetSize(PIP, PIP)
            local bar = CreateFrame("StatusBar", nil, button)
            bar:SetAllPoints(button)
            bar:SetStatusBarTexture(R.PATH .. ART .. "DawnweaverGemLit")
            bar:SetStatusBarColor(1, 1, 1)
            button:SetApplicationBar(bar, { minApplications = i - 1, maxApplications = i })
        end
        local gem = container:AddAuraSlot("gem" .. i, "HELPFUL|PLAYER", {
            initializeFrame = InitGem,
            candidateFilters = { includeSpellIDs = { [S.AURA_ID] = true } },
        })
        entry.gems[i] = gem
        pcall(container.SetAuraSlotEnabled, container, "gem" .. i, false)
    end
    return entry
end

local function Shown(entry)
    if not (entry and entry.slot) then return "none" end
    local ok, v = pcall(entry.slot.IsShown, entry.slot)
    if not ok then return "refused" end
    if not Plain(v) then return "secret" end
    return v and "shown" or "hidden"
end

-- Ask the game to re-evaluate a container. In combat a slot was seen to keep an expired aura (stale 5/5 and a running
-- timer), so this asks again on every aura event and twice a second while in combat. A refusal is counted, not hidden.
X.refresh = { ok = 0, refused = 0, last = nil }
local function Refresh(unit)
    local list = unit and { slots[unit] } or {}
    if not unit then for _, u in ipairs(UNITS) do list[#list + 1] = slots[u] end end
    for _, entry in ipairs(list) do
        if entry and entry.container then
            local ok, err = pcall(entry.container.UpdateAllAuras, entry.container)
            if ok then X.refresh.ok = X.refresh.ok + 1 else X.refresh.refused = X.refresh.refused + 1; X.refresh.last = tostring(err) end
        end
    end
end

local function Record(event)
    local row = { t = GetTime(), event = event, combat = InCombatLockdown and InCombatLockdown() or false, shown = {} }
    for _, unit in ipairs(UNITS) do row.shown[unit] = Shown(slots[unit]) end
    X.log[#X.log + 1] = row
    if #X.log > 20 then table.remove(X.log, 1) end
end

local function BuildAll()
    if InCombatLockdown and InCombatLockdown() then X.status = "waiting"; return end
    holder = holder or CreateFrame("Frame", "TwichUIEchoesSlots", UIParent)
    holder:SetSize(SIZE, SIZE)
    holder:SetFrameStrata("HIGH")
    holder:EnableMouse(false)
    Anchor()
    holder:Show()
    for _, unit in ipairs(UNITS) do
        if not slots[unit] then
            local ok, entry = pcall(Build, unit)
            if ok then slots[unit] = entry
            else X.status, X.why = "unsupported", tostring(entry); return end
        elseif slots[unit].label then
            pcall(slots[unit].label.SetText, slots[unit].label, NameOf(unit))
        end
    end
    X.status, X.why = "ready", nil
    ApplyTheme()
end

function X.Refresh()
    local want = E.Enabled() and E.Available() and C.Get("slotDisplay") == true
    if want == running then
        if want and X.status ~= "ready" then BuildAll() elseif want and holder and not (InCombatLockdown and InCombatLockdown()) then Anchor(); ApplyTheme() end
        return
    end
    running = want
    if want then
        if not evf then
            evf = CreateFrame("Frame")
            evf:SetScript("OnEvent", function(_, event, unit)
                local ok, err = pcall(function()
                    if event == "UNIT_AURA" and not (type(unit) == "string" and (unit == "player" or unit:find("^party%d$"))) then return end
                    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then BuildAll() end
                    if event == "UNIT_AURA" then Refresh(unit) else Refresh() end
                    Record(event)
                end)
                if not ok then R.Fault("echoes of faith slots", err) end
            end)
        end
        for _, e in ipairs({ "UNIT_AURA", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
            pcall(evf.RegisterEvent, evf, e)
        end
        BuildAll()
        if not X.ticker then
            X.ticker = C_Timer.NewTicker(0.5, function()
                if running and InCombatLockdown and InCombatLockdown() then Refresh() end
            end)
        end
    else
        if X.ticker then X.ticker:Cancel(); X.ticker = nil end
        if evf then evf:UnregisterAllEvents() end
        if holder then holder:Hide() end   -- the containers go with it; frames are kept for reuse
        if art then art:Hide() end
        X.status = "off"
    end
end

function X.OwnsPortrait() return running and Dawn() and X.status == "ready" end

C.Subscribe(function()
    X.Refresh()
    ApplyTheme()
    local CP = R.ClassPortraitDisplay
    if CP and CP.Refresh then CP.Refresh() end
end)

-- Layout preview of the Dawnweaver ornament with N lit gems (made-up: proves placement only, not tracking).
function X.PreviewDawn(n)
    if InCombatLockdown and InCombatLockdown() then return false, "not in combat" end
    BuildArt()
    if n == nil then art:Hide(); return true end
    if Place() == false then return false, "no portrait found" end
    art:Show()
    for i = 1, 5 do mockGems[i]:SetShown(i <= n) end
    return true
end

function X.Diagnostics()
    local d = { running = running, status = X.status, why = X.why, units = {}, log = X.log }
    for _, unit in ipairs(UNITS) do d.units[unit] = Shown(slots[unit]) end
    return d
end

function X.PrintDiagnostics(withLog)
    local d = X.Diagnostics()
    R.Print("Echoes slots: %s%s, running %s. Refresh calls ok %d, refused %d%s.", tostring(d.status), d.why and (" (" .. d.why .. ")") or "", tostring(d.running),
        X.refresh.ok, X.refresh.refused, X.refresh.last and (" (" .. X.refresh.last .. ")") or "")
    for _, unit in ipairs(UNITS) do R.Print("  %s: slot %s", unit, tostring(d.units[unit])) end
    if withLog then
        for _, row in ipairs(d.log) do
            local parts = {}
            for _, unit in ipairs(UNITS) do parts[#parts + 1] = unit:gsub("party", "p") .. "=" .. tostring(row.shown[unit]) end
            R.Print("  %.1f %s %s %s", row.t, row.event, row.combat and "COMBAT" or "calm", table.concat(parts, " "))
        end
    end
end

R:OnInit(function() X.Refresh() end)
if R.Profiles and R.Profiles.OnChange then R.Profiles.OnChange(function() X.Refresh() end) end
