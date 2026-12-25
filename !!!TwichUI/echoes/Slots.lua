-- TwichUI: Echoes of Faith, native aura slots (prototype)
-- The game's own AuraContainer ("CustomAuraContainerTemplate", Blizzard_AuraContainer) draws auras on the game's side, so
-- it keeps working while aura data is hidden from Lua. One container per group unit (you and party1-4, or raid1-40 in a raid) watches that unit
-- for YOUR helpful aura ("HELPFUL|PLAYER") whose spell ID is Prayer of Mending. The game documents that filtering helpful
-- auras on group members by spell ID is permitted even in combat. Each container has one aura slot whose button we dress
-- with an icon, a native Cooldown, a native count and the unit's name; the game shows, hides and fills it. Lua never reads
-- the aura, so nothing here can be stale or guessed: no aura, no icon.
--
-- Written against Blizzard's documented AuraContainer API (Blizzard_AuraContainer in the game's UI source). No third-party
-- addon code is used or copied.
--
-- Limits we know of: the slot's own state is mostly hidden from us (that is the point), so what it shows is verified by
-- eye and by `/tui eof slots`, which reports what it can read. Frames are built out of combat only; in a raid all 40 are
-- built at once, so members who join during a fight are already watched. Pets are not covered. Opt-in: setting "slotDisplay" (replaces the scanner display while on).

local R = TwichUI
local E, S, C, T = R.Echoes, R.EchoesSpell, R.EchoesConfig, R.EchoesTracker
local X = {}
R.EchoesSlots = X

local Plain = S.Plain
local PARTY = { "player", "party1", "party2", "party3", "party4" }
local RAID = {}   -- the player is one of these, so "player" is not watched as well
for i = 1, 40 do RAID[i] = "raid" .. i end
local SWEEP = 10   -- raid units re-asked per combat tick, so all 40 come round every two seconds

local function Units()
    local ok, raid = pcall(function() return IsInRaid and IsInRaid() end)
    return (ok and Plain(raid) and raid == true) and RAID or PARTY
end

local function Exists(unit)
    if not UnitExists then return true end
    local ok, v = pcall(UnitExists, unit)
    return not ok or not Plain(v) or v == true
end
-- Design Studio typography where it is loaded (Native.lua owns the context)
local function Role(fs, role)
    local N = R.EchoesNative
    if N and N.Font then N.Font(fs, role) end
    return fs
end

local SIZE = 30
local PIPS, PIP = 5, 12   -- the most charges Prayer of Mending is known to carry (5 in this client)
local holder, evf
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
    -- The crystals are placed in the Dawnweaver ornament's own units, and the ornament follows the portrait, not the
    -- display's Scale. A scaled holder would push every crystal off its socket.
    local ornament = R.EchoesDawn and R.EchoesDawn.Wanted()
    holder:SetScale(ornament and 1 or C.Get("scale") / 100)
    holder:SetAlpha(C.Get("opacity") / 100)
    holder:ClearAllPoints()
    holder:SetPoint("LEFT", portrait, "RIGHT", 6, 0)   -- beside the portrait, not on it (unit frames draw over their own corners)
    holder:SetFrameLevel(math.min(65000, (portrait.GetFrameLevel and portrait:GetFrameLevel() or 0) + 40))
end

local function NameOf(unit)
    local ok, n = pcall(UnitName, unit)
    return (ok and Plain(n) and type(n) == "string") and n or ""
end

-- One charge pip's art (dark backing and gold fill); returns the bar. Shared with the settings preview.
function X.NewPip(button)
    button:SetSize(PIP, PIP)
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(button)
    back:SetColorTexture(0.1, 0.09, 0.07, 0.85)
    local bar = CreateFrame("StatusBar", nil, button)
    bar:SetAllPoints(button)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    bar:SetStatusBarColor(0.95, 0.85, 0.5)
    return bar
end

local spare = {}   -- the container of a refused build, for the one retry: frames cannot be destroyed
local function Build(unit)
    local container = spare[unit] or CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    spare[unit] = container
    if R.Support and R.Support.Watch then R.Support.Watch("Echoes of Faith", container) end
    container:SetSize(1, 1)
    container:SetPoint("CENTER", holder, "CENTER")
    container:SetUnit(unit)
    container:SetEnabled(true)
    local entry = { container = container }
    local function Init(button)
        button:SetSize(SIZE, SIZE)
        -- anchored here: afterwards the game may refuse addon calls on the button (a battleground)
        button:SetPoint("CENTER", holder, "CENTER")
        local icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints(button)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        button:SetIcon(icon)
        local cd = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
        cd:SetAllPoints(button)
        cd:SetDrawEdge(false)
        button:SetDurationCooldown(cd)
        local count = Role(button:CreateFontString(nil, "OVERLAY", "NumberFontNormal"), "gameplayValue")
        count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -1)
        button:SetApplicationCount(count, { minDisplayCount = 1 })
        local label = Role(button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"), "gameplayName")
        label:SetPoint("TOP", button, "BOTTOM", 0, -1)
        label:SetText(NameOf(unit))
        entry.label = label
    end
    entry.slot = container:AddAuraSlot("prayer", "HELPFUL|PLAYER", {
        initializeFrame = Init,
        candidateFilters = { includeSpellIDs = { [S.AURA_ID] = true } },   -- the buff only: a wider list showed a different aura
    })
    -- Charge pips (plain test): pip i is a native StatusBar fed the aura's stack count over the window i-1..i, so it is full
    -- only while there are at least i charges. The game does the comparing; Lua never sees the count. One slot per pip
    -- because a button takes a single application bar. Each pip also has a dark backing that shows with the aura, so the
    -- used charges read as empty boxes.
    entry.pips = {}
    for i = 1, PIPS do
        local function InitPip(button)
            button:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", (i - 1) * (PIP + 2), -16)
            button:SetApplicationBar(X.NewPip(button), { minApplications = i - 1, maxApplications = i })
        end
        local pip = container:AddAuraSlot("pip" .. i, "HELPFUL|PLAYER", {
            initializeFrame = InitPip,
            candidateFilters = { includeSpellIDs = { [S.AURA_ID] = true } },
        })
        entry.pips[i] = pip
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
    if not unit then for _, u in ipairs(Units()) do list[#list + 1] = Exists(u) and slots[u] or nil end end
    for _, entry in ipairs(list) do
        if entry and entry.container then
            local ok, err = pcall(entry.container.UpdateAllAuras, entry.container)
            if ok then X.refresh.ok = X.refresh.ok + 1 else X.refresh.refused = X.refresh.refused + 1; X.refresh.last = tostring(err) end
        end
    end
end

-- The combat safety net: a party is re-asked whole, a raid a few units at a time.
local nextRaid = 1
local function Sweep()
    if Units() ~= RAID then return Refresh() end
    for _ = 1, SWEEP do
        if Exists(RAID[nextRaid]) then Refresh(RAID[nextRaid]) end
        nextRaid = nextRaid % #RAID + 1
    end
end

-- Runs on every aura event, combat included: once the ring is full its oldest row is filled in again.
-- In a raid only the unit the event was about is read.
local function Record(event, unit)
    local row = #X.log >= 20 and table.remove(X.log, 1) or { shown = {} }
    row.t, row.event, row.combat = GetTime(), event, InCombatLockdown and InCombatLockdown() or false
    local list = Units()
    if list == RAID then list = { unit } end
    for k in pairs(row.shown) do row.shown[k] = nil end
    for _, u in ipairs(list) do row.shown[u] = Shown(slots[u]) end
    X.log[#X.log + 1] = row
end

-- Units move between raid slots during a fight, so the name under the icon follows the roster.
local function Names(list)
    for _, unit in ipairs(list) do
        local entry = slots[unit]
        if entry and entry.label then pcall(entry.label.SetText, entry.label, NameOf(unit)) end
    end
end

local active   -- the list whose containers are switched on (PARTY or RAID)
local function Activate(list)
    active = list
    local on = {}
    for _, u in ipairs(list) do on[u] = true end
    for unit, entry in pairs(slots) do
        pcall(entry.container.SetEnabled, entry.container, on[unit] == true)
        pcall(entry.container.SetShown, entry.container, on[unit] == true)
    end
end

local function BuildAll()
    local list = Units()
    if InCombatLockdown and InCombatLockdown() then
        -- nothing can be built now; what is already built for this kind of group carries on
        if active == list then Names(list) else X.status = "waiting" end
        return
    end
    holder = holder or CreateFrame("Frame", "TwichUIEchoesSlots", UIParent)
    holder:SetSize(SIZE, SIZE)
    holder:SetFrameStrata("HIGH")
    holder:EnableMouse(false)
    Anchor()
    holder:Show()
    for _, unit in ipairs(list) do
        if not slots[unit] then
            -- A build the client refuses is not tried again: each try leaves a container behind for good.
            if X.refused then X.status = "unsupported"; return end
            local ok, entry = pcall(Build, unit)
            if ok then slots[unit], spare[unit] = entry, nil
            else X.status, X.why, X.refused = "unsupported", tostring(entry), true; return end
        end
    end
    Activate(list)
    Names(list)
    X.status, X.why = "ready", nil
    if R.EchoesDawn then R.EchoesDawn.Apply() end
end

local function OnEvent(event, unit)
    if event == "UNIT_AURA" and not (type(unit) == "string" and slots[unit] and active) then return end
    -- One more try when a fight ends, in case the refusal was only of the moment (a loading screen).
    if event == "PLAYER_REGEN_ENABLED" and X.refused and not X.retried then X.retried, X.refused = true, nil end
    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then BuildAll() end
    if event == "UNIT_AURA" then Refresh(unit) else Refresh() end
    Record(event, unit)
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
            -- one handler, not a closure per event: UNIT_AURA also fires for every nameplate
            evf:SetScript("OnEvent", function(_, event, unit)
                local ok, err = pcall(OnEvent, event, unit)
                if not ok then R.Fault("echoes of faith slots", err) end
            end)
        end
        for _, e in ipairs({ "UNIT_AURA", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
            pcall(evf.RegisterEvent, evf, e)
        end
        BuildAll()
        if not X.ticker then
            X.ticker = C_Timer.NewTicker(0.5, function()
                if running and InCombatLockdown and InCombatLockdown() then Sweep() end
            end)
        end
    else
        if X.ticker then X.ticker:Cancel(); X.ticker = nil end
        if evf then evf:UnregisterAllEvents() end
        if holder then holder:Hide() end   -- the containers go with it; frames are kept for reuse
        if R.EchoesDawn then R.EchoesDawn.Apply() end
        X.status = "off"
    end
end

function X.Running() return running end
function X.Slots() return slots end
function X.OwnsPortrait() return running and X.status == "ready" and R.EchoesDawn ~= nil and R.EchoesDawn.Wanted() end

C.Subscribe(function()
    X.Refresh()
    if R.EchoesDawn then R.EchoesDawn.Apply() end
    local CP = R.ClassPortraitDisplay
    if CP and CP.Refresh then CP.Refresh() end
end)

function X.Diagnostics()
    local d = { running = running, status = X.status, why = X.why, units = {}, log = X.log }
    for _, unit in ipairs(Units()) do if Exists(unit) then d.units[unit] = Shown(slots[unit]) end end
    return d
end

function X.PrintDiagnostics(withLog)
    local d = X.Diagnostics()
    R.Print("Echoes slots: %s%s, running %s. Refresh calls ok %d, refused %d%s.", tostring(d.status), d.why and (" (" .. d.why .. ")") or "", tostring(d.running),
        X.refresh.ok, X.refresh.refused, X.refresh.last and (" (" .. X.refresh.last .. ")") or "")
    for _, unit in ipairs(Units()) do if d.units[unit] then R.Print("  %s: slot %s", unit, d.units[unit]) end end
    if R.EchoesDawn and R.EchoesDawn.Report then R.EchoesDawn.Report() end
    if withLog then
        for _, row in ipairs(d.log) do
            local parts = {}
            for _, unit in ipairs(Units()) do if row.shown[unit] then parts[#parts + 1] = unit:gsub("party", "p") .. "=" .. row.shown[unit] end end
            R.Print("  %.1f %s %s %s", row.t, row.event, row.combat and "COMBAT" or "calm", table.concat(parts, " "))
        end
    end
end

R:OnInit(function() X.Refresh() end)
if R.Profiles and R.Profiles.OnChange then R.Profiles.OnChange(function() X.Refresh() end) end
