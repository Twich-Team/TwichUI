-- Divine Messenger: another renderer for the native Echoes aura-slot mechanism.
-- One slot per real unit-frame shell. Blizzard owns presence/count/animation;
-- addon Lua only binds public unit tokens and lays out artwork out of combat.
-- No aura scanning, cast-target guesses, visibility/progress reads or polling.
local R = TwichUI
local E, C, S = R.Echoes, R.EchoesConfig, R.EchoesSpell
local P, A = R.EchoesMessengerProviders, R.EchoesMessengerArt
local M = {}
R.EchoesMessenger = M

local entries, retained = {}, 0
local MAX_FRAMES = 256 -- known secure layout shells, including parked raid/pet shells
local running, pending, refreshing, listening = false, false, false, false
local status, reason, preview = "off", nil, nil
local previewOn = false
local styles = { "messengerSize", "messengerIntensity", "messengerAmbient", "messengerArrival", "messengerReducedMotion", "messengerCount" }
local events = { "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED", "ADDON_LOADED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "SPELLS_CHANGED" }

local function Combat() return InCombatLockdown and InCombatLockdown() == true end
local function Restricted()
    if Combat() then return true end
    local query = C_Secrets and C_Secrets.ShouldAurasBeSecret
    if query then
        local ok, hidden = pcall(query)
        if ok and (not S.Plain(hidden) or hidden == true) then return true end
    end
    return false
end
local function Wanted() return not C.SPRITE_PAUSED and E.Enabled() and E.Available() and C.Get("messengerEnabled") == true end
local function Raid()
    local raid = IsInRaid and IsInRaid()
    return S.Plain(raid) and raid == true
end
local function Allowed(entry)
    if entry.kind == "pet" and not C.Get("messengerPets") then return false end
    return C.Get(Raid() and "messengerRaid" or "messengerParty") == true
end
local function Signature(config)
    local list = {}
    for _, key in ipairs(styles) do list[#list + 1] = tostring(config[key]) end
    return table.concat(list, ":")
end

-- Slot disable immediately clears its native assignment and adopted animations.
-- Container disable alone requests a deferred pass, which can stall when hidden.
local function Clear(entry, hide)
    if entry.container then
        local ok, err = pcall(entry.container.SetAuraSlotEnabled, entry.container, "messenger", false)
        if not ok then entry.error = entry.error or tostring(err) end
        pcall(entry.container.SetEnabled, entry.container, false)
    end
    entry.bound, entry.enabled = false, false
    -- The parent can be protected. Never Show/Hide or lay out its child in combat.
    if hide and entry.host and not Combat() then entry.host:Hide() end
end

local function Bind(entry)
    if not entry.container or entry.failed then return end
    local unit
    if P.Unit then unit = P.Unit(entry.frame) else unit = entry.unit end
    unit = unit or "none"
    local current = not P.Current or P.Current(entry)
    local want = running and entry.present and Allowed(entry) and current and unit ~= "none"
    -- Parked shells stay pre-shown: native hides the empty slot, and a secure
    -- header may assign its first real token during combat without Lua Show.
    if running and entry.present and not Combat() then entry.host:Show() end
    if not want then Clear(entry); return end
    if entry.unit ~= unit then
        Clear(entry)
        local ok, err = pcall(entry.container.SetUnit, entry.container, unit)
        if not ok then entry.error = tostring(err); pending = true; return end
        entry.unit = unit
    end
    if not entry.enabled then
        local ok, err = pcall(function()
            entry.container:SetEnabled(true)
            entry.container:SetAuraSlotEnabled("messenger", true)
        end)
        if not ok then entry.error = tostring(err); Clear(entry); pending = true; return end
        entry.enabled = true
    end
    entry.bound = true -- configured token, never a statement that an aura exists
    if not Combat() then entry.host:Show() end
end

local function Layout(entry, config)
    local host, frame = entry.host, entry.frame
    local ppu = A.Ppu and A.Ppu(host) or 1
    local function Snap(v) return math.floor(v * ppu + 0.5) / ppu end
    host:SetSize(config.messengerSize, config.messengerSize)
    host:ClearAllPoints()
    local point, relative, x, y = C.MessengerAnchor(config)
    host:SetPoint(point, frame, relative, Snap(x), Snap(y))
    if frame.GetFrameLevel then host:SetFrameLevel(math.min(65000, frame:GetFrameLevel() + 20)) end
    if entry.art and A.Layout then A.Layout(entry.art, config.messengerSize) end
end

local function Build(entry, config)
    -- Retain the entry even on failure. An unavailable API must not allocate a
    -- new partial frame tree on every roster/settings notification.
    entry.host = CreateFrame("Frame", nil, entry.frame)
    entry.host:EnableMouse(false)
    entry.host:Hide()
    entry.container = CreateFrame("AuraContainer", nil, entry.host, "CustomAuraContainerTemplate")
    local container = entry.container
    if R.Support and R.Support.Watch then R.Support.Watch("Divine Messenger", container) end
    container:EnableMouse(false)
    container:SetSize(1, 1)
    container:SetPoint("CENTER", entry.host, "CENTER")
    container:SetEnabled(false)
    container:SetUnit(entry.unit or "none")
    entry.slot = container:AddAuraSlot("messenger", "HELPFUL|PLAYER", {
        candidateFilters = { includeSpellIDs = S.AURA_IDS or { [S.AURA_ID] = true } },
        initializeFrame = function(button)
            button:EnableMouse(false)
            entry.art = A.Build(button, { config = config })
            entry.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
            if R.EchoesNative and R.EchoesNative.Font then R.EchoesNative.Font(entry.count, "gameplayValue") end
            entry.count:SetPoint("BOTTOM", button, "BOTTOM", 0, -2)
            entry.count:SetAlpha(config.messengerCount and 1 or 0)
            if type(button.SetApplicationCount) == "function" then
                entry.hasCount = pcall(button.SetApplicationCount, button, entry.count, { minDisplayCount = 1 })
            end
        end,
    })
    entry.slot:SetPoint("CENTER", entry.host, "CENTER")
    container:SetAuraSlotEnabled("messenger", false)
    entry.signature = Signature(config)
    Layout(entry, config)
end

local function RefreshPreview()
    if not preview or not previewOn or Combat() then return end
    local config = C.Snapshot()
    A.Apply(preview.art, config)
    preview.count:SetText(config.messengerCount and "3" or "")
    Layout(preview, config)
end

local function RefreshImpl()
    if refreshing then return end
    refreshing = true
    running = Wanted()
    if Restricted() then
        pending = true
        -- Public unit rebinding is a native container API (also used by EUI's
        -- secure headers). No protected attributes, layout or art are changed.
        for _, entry in pairs(entries) do Bind(entry) end
        status = running and "pending" or "off"
        refreshing = false
        return
    end
    pending, reason = false, nil
    if not running then
        for _, entry in pairs(entries) do Clear(entry, true) end
        status = "off"
        RefreshPreview()
        refreshing = false
        return
    end
    local records, info = P.Collect()
    for _, entry in pairs(entries) do entry.present = false end
    local config = C.Snapshot()
    local signature = Signature(config)
    local supported = 0
    for _, record in ipairs(records or {}) do
        local entry = entries[record.frame]
        if not entry and retained < MAX_FRAMES and Allowed(record) then
            entry = {}
            for key, value in pairs(record) do entry[key] = value end
            entries[record.frame], retained = entry, retained + 1
            local ok, err = pcall(Build, entry, config)
            if not ok then entry.failed, entry.error = true, tostring(err); Clear(entry, true) end
        end
        if entry then
            for key, value in pairs(record) do if key ~= "unit" then entry[key] = value end end
            entry.present = true
            if not entry.failed then
                supported = supported + 1
                if entry.signature ~= signature then
                    Clear(entry)
                    A.Apply(entry.art, config)
                    entry.count:SetAlpha(config.messengerCount and 1 or 0)
                    entry.signature = signature
                end
                Layout(entry, config)
                Bind(entry)
            end
        end
    end
    for _, entry in pairs(entries) do if not entry.present then Clear(entry, true) end end
    status = supported > 0 and "ready" or "unsupported"
    if status == "unsupported" then
        for _, entry in pairs(entries) do if entry.failed then reason = entry.error; break end end
        reason = reason or "No supported unit frames or native aura slots are available."
    end
    RefreshPreview()
    refreshing = false
end

function M.Refresh()
    if C.SPRITE_PAUSED then return end
    local ok, err
    if R.Perf and R.Perf.Call then ok, err = pcall(R.Perf.Call, "echoes.messenger.refresh", RefreshImpl)
    else ok, err = pcall(RefreshImpl) end
    if not ok then
        refreshing, pending, status, reason = false, true, "unsupported", tostring(err)
        for _, entry in pairs(entries) do Clear(entry) end
        R.Fault("divine messenger", err)
    end
end

function M.Entries() return entries end
function M.IsPreview() return previewOn end
function M.PreviewFrame() return preview and preview.panel end
function M.Preview(on)
    local want = on == nil and not previewOn or on == true
    if not want or C.SPRITE_PAUSED then
        previewOn = false
        if preview then if A.Suspend then A.Suspend(preview.art) end; preview.panel:Hide() end
        return false
    end
    if Combat() then return false end
    if not preview then
        local panel = CreateFrame("Frame", "TwichUIEchoesMessengerPreview", UIParent)
        panel:SetSize(260, 100); panel:SetPoint("CENTER", UIParent, "CENTER", 0, 110)
        panel:SetFrameStrata("DIALOG"); panel:EnableMouse(false)
        -- An ordinary sample window needs its own quiet surface so labels
        -- stay legible over the settings page beneath it.
        if R.FrameLook and R.FrameLook.Shell then R.FrameLook.Shell(panel, { below = true }) end
        local sample = CreateFrame("Frame", nil, panel)
        sample:SetSize(150, 32); sample:SetPoint("CENTER", panel, "CENTER", 20, -8); sample:EnableMouse(false)
        local health = sample:CreateTexture(nil, "BACKGROUND")
        health:SetAllPoints(sample); health:SetColorTexture(0.18, 0.30, 0.20, 0.96)
        local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        title:SetPoint("TOP", panel, "TOP", 0, -4); title:SetText("Divine Messenger — sample (made-up values)")
        local name = sample:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        name:SetPoint("CENTER", sample, "CENTER"); name:SetText("Sample party member")
        local host = CreateFrame("Frame", nil, sample); host:EnableMouse(false)
        local button = CreateFrame("Frame", nil, host); button:EnableMouse(false); button:SetPoint("CENTER", host, "CENTER")
        local art = A.Build(button, { preview = true, config = C.Snapshot() })
        local count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        if R.EchoesNative and R.EchoesNative.Font then R.EchoesNative.Font(count, "gameplayValue") end
        count:SetPoint("BOTTOM", button, "BOTTOM", 0, -2)
        preview = { panel = panel, frame = sample, host = host, art = art, count = count }
    end
    previewOn = true
    preview.panel:Show()
    RefreshPreview()
    if A.PreviewArrival then A.PreviewArrival(preview.art) end
    return true
end

function M.Diagnostics()
    local d = { running = running, pending = pending, status = status, reason = reason, entries = retained,
        bound = 0, failed = 0, ambient = 0, arrival = 0, count = 0, preview = previewOn, providers = {}, flight = false }
    local tracker, portrait = R.EchoesTracker, R.EchoesNative
    d.trackerTableRefused = tracker and tracker.stats and tracker.stats.tableRefused or 0
    d.portraitTableRefused = portrait and portrait.stats and portrait.stats.tableRefused or 0
    for _, entry in pairs(entries) do
        if entry.bound then d.bound = d.bound + 1 end
        if entry.failed then d.failed = d.failed + 1; d.reason = d.reason or entry.error end
        if entry.hasCount then d.count = d.count + 1 end
        d.providers[entry.provider or "unknown"] = (d.providers[entry.provider or "unknown"] or 0) + 1
        local cap = entry.art and entry.art.capabilities or {}
        if cap.ambient then d.ambient = d.ambient + 1 end
        if cap.arrival then d.arrival = d.arrival + 1 end
    end
    return d
end

function M.StatusText()
    if C.SPRITE_PAUSED then return "The party sprite is temporarily off. Your settings are kept." end
    if status == "off" then return "Divine Messenger is off. Preview is available without a prayer." end
    if pending then return "Frame and appearance changes will finish after combat." end
    if status == "unsupported" then return "No supported recipient display is ready. Use the sample preview or check diagnostics." end
    return "Native recipient display configured. In-game combat acceptance is pending; flight is unavailable."
end
function M.PrintDiagnostics()
    local d = M.Diagnostics()
    R.Print("Divine Messenger: %s, shells %d, bound tokens %d, failures %d; ambient %d, arrival %d, count %d. Native owns aura visibility; combat acceptance pending.",
        d.status, d.entries, d.bound, d.failed, d.ambient, d.arrival, d.count)
    if d.reason then R.Print("  Setup: %s", d.reason) end
    R.Print("  Frame shells: EllesmereUI %d, Blizzard %d.", d.providers.ellesmere or 0, d.providers.blizzard or 0)
    R.Print("  Inaccessible aura tables skipped safely: tracker %d, portrait %d.", d.trackerTableRefused, d.portraitTableRefused)
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata
    if metadata then
        local ok, version = pcall(metadata, "EllesmereUIRaidFrames", "Version")
        if ok and S.Plain(version) and type(version) == "string" then R.Print("  EllesmereUI Raid & Party Frames: %s", version) end
    end
end

-- Shared event bus; no private timer, per-frame Lua, or duplicated aura listener.
local function Event() if running or pending or Wanted() then M.Refresh() end end
local function ProviderChanged(frame)
    if not running or refreshing then return end
    local entry = frame and entries[frame]
    if not entry then M.Refresh(); return end
    if entry.failed or not entry.present then return end
    local function Update()
        -- A batch of forty header size/unit callbacks must not rediscover all
        -- forty frames forty times. Only global provider changes need Collect.
        if Restricted() then pending = true else Layout(entry, C.Snapshot()) end
        Bind(entry)
    end
    local ok, err
    if R.Perf and R.Perf.Call then ok, err = pcall(R.Perf.Call, "echoes.messenger.refresh", Update)
    else ok, err = pcall(Update) end
    if not ok then Clear(entry); pending, entry.error = true, tostring(err) end
end
local function Listen()
    if listening or C.SPRITE_PAUSED then return end
    listening = true
    for _, event in ipairs(events) do pcall(R.On, R, event, Event) end
    if P.Subscribe then P.Subscribe(ProviderChanged) end
end
Listen()
if C.SPRITE_PAUSED then return end   -- no events, hooks, containers or profile work
C.Subscribe(function(what)
    if what == "reset" or what == "messengerReset" or (type(what) == "string" and what:find("^messenger")) then M.Refresh() end
end)
R:OnInit(M.Refresh)
if R.Profiles and R.Profiles.OnChange then R.Profiles.OnChange(M.Refresh) end
if R.Perf then
    if R.Perf.Describe then R.Perf.Describe("echoes.messenger.refresh", { module = "echoes", label = "Divine Messenger frame bindings", kind = "layout", file = "!!!TwichUI/echoes/Messenger.lua", where = "Refresh", every = "roster, layout and settings changes" }) end
    if R.Perf.Gauge then
        R.Perf.Gauge("echoes.messenger.frames", { label = "Messenger retained frame shells", group = "echoes", unit = "count", kind = "pool", read = function() return retained end })
    end
end
