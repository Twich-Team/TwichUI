-- TwichUI: Echoes of Faith, native aura slots (prototype)
-- The game's own AuraContainer ("CustomAuraContainerTemplate", Blizzard_AuraContainer) draws auras on the game's side, so
-- it keeps working while aura data is hidden from Lua. One container per group unit (you and party1-4) watches that unit
-- for YOUR helpful aura ("HELPFUL|PLAYER") whose spell ID is Prayer of Mending. The game documents that filtering helpful
-- auras on group members by spell ID is permitted even in combat. Each container has one aura slot whose button we dress
-- with an icon, a native Cooldown, a native count and the unit's name; the game shows, hides and fills it. Lua never reads
-- the aura or the slot's visibility. Native removal still needs real-client acceptance: source support is not proof that
-- every installed client delivers or processes aura removals correctly.
--
-- Written against Blizzard's documented AuraContainer API (Blizzard_AuraContainer in the game's UI source). No third-party
-- addon code is used or copied.
--
-- Limits we know of: the slot's own state belongs to the game, so what it shows is verified by eye. `/tui eof slots`
-- reports setup and lifecycle only, never recipient information derived from rendering. Frames are built out of combat only. Raid units are not
-- covered yet (party and you only). Opt-in: setting "slotDisplay" (replaces the scanner display while on).

local R = TwichUI
local E, S, C, T = R.Echoes, R.EchoesSpell, R.EchoesConfig, R.EchoesTracker
local X = {}
R.EchoesSlots = X

local Plain = S.Plain
local UNITS = { "player", "party1", "party2", "party3", "party4" }
local SIZE = 30
local PIPS, PIP = 5, 12   -- the most charges Prayer of Mending is known to carry (5 in this client)
local holder, evf
local slots = {}          -- unit -> { container, slot, label }
local running = false
X.log = {}                -- bounded setup/lifecycle events only; never aura state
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

local function NameOf(unit)
    local ok, n = pcall(UnitName, unit)
    return (ok and Plain(n) and type(n) == "string") and n or ""
end

local function Build(unit)
    local container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    container:SetSize(1, 1)
    container:SetPoint("CENTER", holder, "CENTER")
    container:EnableMouse(false)
    container:SetUnit(unit)
    container:SetEnabled(true)
    local entry = { container = container }
    local function Init(button)
        button:SetSize(SIZE, SIZE)
        button:EnableMouse(false)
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
            button:EnableMouse(false)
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
    return entry
end

-- Keep the existing diagnostic fields for callers. Refreshes are setup/lifecycle requests, not aura polling.
-- Forever's ManagedAuraContainer owns UNIT_AURA and removes candidates on removedAuraInstanceIDs. UpdateAllAuras is
-- a full rebuild which resets assignments; forcing one on every aura event or ticker discards the incremental path
-- and repeatedly replays assignment effects. It is not an evidence-based fix for the previously observed stale aura.
X.refresh = { ok = 0, refused = 0, last = nil }
local function Refresh()
    if InCombatLockdown and InCombatLockdown() then return end
    for _, unit in ipairs(UNITS) do
        local entry = slots[unit]
        if entry and entry.container then
            local ok, err = pcall(entry.container.UpdateAllAuras, entry.container)
            if ok then X.refresh.ok = X.refresh.ok + 1 else X.refresh.refused = X.refresh.refused + 1; X.refresh.last = tostring(err) end
        end
    end
end

local function Record(event)
    local row = { t = GetTime(), event = event, combat = InCombatLockdown and InCombatLockdown() or false }
    X.log[#X.log + 1] = row
    if #X.log > 20 then table.remove(X.log, 1) end
end

local function SetBaseSlots(entry, enabled)
    pcall(entry.container.SetAuraSlotEnabled, entry.container, "prayer", enabled)
    for i = 1, PIPS do pcall(entry.container.SetAuraSlotEnabled, entry.container, "pip" .. i, enabled) end
end

local function DisableSlots(entry)
    -- SetEnabled queues a rebuild; a hidden container may not process that queue. Disable each registered slot before
    -- hiding the parent so native assignments and adopted animations clear immediately, without inspecting their state.
    SetBaseSlots(entry, false)
    if entry.dawn then
        for i = 1, PIPS do
            for _, key in ipairs({ "gem", "glow", "halo" }) do
                pcall(entry.container.SetAuraSlotEnabled, entry.container, key .. i, false)
            end
        end
        pcall(entry.container.SetAuraSlotEnabled, entry.container, "crest", false)
    end
    pcall(entry.container.SetEnabled, entry.container, false)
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
        if slots[unit] then
            SetBaseSlots(slots[unit], true)
            pcall(slots[unit].container.SetEnabled, slots[unit].container, true)
        end
    end
    X.status, X.why = "ready", nil
    if R.EchoesDawn then R.EchoesDawn.Apply() end
end

function X.Refresh()
    local want = E.Enabled() and E.Available() and C.Get("slotDisplay") == true
    if want == running then
        if want and X.status ~= "ready" then BuildAll() elseif want and holder and not (InCombatLockdown and InCombatLockdown()) then Anchor(); if R.EchoesDawn then R.EchoesDawn.Apply() end end
        return
    end
    running = want
    if want then
        if not evf then
            evf = CreateFrame("Frame")
            evf:SetScript("OnEvent", function(_, event)
                local ok, err = pcall(function()
                    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then BuildAll() end
                    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then Refresh() end
                    Record(event)
                end)
                if not ok then R.Fault("echoes of faith slots", err) end
            end)
        end
        for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
            pcall(evf.RegisterEvent, evf, e)
        end
        BuildAll()
        Record("enabled")
    else
        if evf then evf:UnregisterAllEvents() end
        if R.EchoesDawn then R.EchoesDawn.Apply() end
        for _, entry in pairs(slots) do DisableSlots(entry) end
        if holder then holder:Hide() end   -- the containers go with it; frames are kept for reuse
        X.status = "off"
        Record("disabled")
    end
end

function X.Running() return running end
function X.Slots() return slots end
X.UNITS = UNITS
function X.OwnsPortrait() return running and X.status == "ready" and R.EchoesDawn ~= nil and R.EchoesDawn.Wanted() end

C.Subscribe(function()
    X.Refresh()
    if R.EchoesDawn then R.EchoesDawn.Apply() end
    local CP = R.ClassPortraitDisplay
    if CP and CP.Refresh then CP.Refresh() end
end)

function X.Diagnostics()
    local d = { running = running, status = X.status, why = X.why, units = {}, log = X.log }
    for _, unit in ipairs(UNITS) do d.units[unit] = slots[unit] and "native-owned" or "not-built" end
    return d
end

function X.PrintDiagnostics(withLog)
    local d = X.Diagnostics()
    R.Print("Echoes slots: %s%s, running %s. Refresh calls ok %d, refused %d%s.", tostring(d.status), d.why and (" (" .. d.why .. ")") or "", tostring(d.running),
        X.refresh.ok, X.refresh.refused, X.refresh.last and (" (" .. X.refresh.last .. ")") or "")
    for _, unit in ipairs(UNITS) do R.Print("  %s: slot %s", unit, tostring(d.units[unit])) end
    if withLog then
        for _, row in ipairs(d.log) do
            R.Print("  %.1f %s %s", row.t, row.event, row.combat and "COMBAT" or "calm")
        end
    end
end

R:OnInit(function() X.Refresh() end)
if R.Profiles and R.Profiles.OnChange then R.Profiles.OnChange(function() X.Refresh() end) end
