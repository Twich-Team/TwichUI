-- TwichUI: Echoes of Faith, the native combat-safe tracker
-- The smallest thing that keeps working while the game hides aura data. It never reads a number it is not allowed to read:
--   * WHICH aura is the player's Prayer of Mending comes from the aura's spell ID when the game gives it, or from an
--     aura instance this tracker already identified (instance IDs are not hidden, the spell ID can be).
--   * HOW LONG and HOW MANY are never read into Lua. The game's own duration object goes into a native Cooldown widget
--     (C_UnitAuras.GetAuraDuration -> SetCooldownFromDurationObject) and the game's own count string goes into a
--     FontString (C_UnitAuras.GetAuraApplicationDisplayCount). If either call is refused, that part is simply left off.
--   * Nothing is inferred from casts and no value is kept from an earlier reading: each scan starts from what the game says now.
-- Result of a scan: "active" (identified), "inactive" (every group unit read, nothing of ours found: a confirmed absence),
-- or "unverified" (some aura could not be identified or read, so absence is not known). Opt-in: settings "nativeDisplay".
-- The older model-based tracker (Tracker/Model/Display) is untouched and still its own opt-in debug panel.

local R = TwichUI
local E, S, C, T = R.Echoes, R.EchoesSpell, R.EchoesConfig, R.EchoesTracker
local N = {}
R.EchoesNative = N

local Plain = S.Plain
local FILTER = "HELPFUL|PLAYER"
local running, evf, ticker, queued, frame = false, nil, nil, false, nil
local held                      -- { unit, id }: the instance this tracker identified as the player's prayer
local previewOn = false
N.state = { status = "off" }
N.removed = {}
N.stats = { scans = 0, found = 0, blind = 0, timerRefused = 0, countRefused = 0 }

---------------------------------------------------------------------------
-- Reading (no widgets)
---------------------------------------------------------------------------
-- One scan. Returns a table: status, unit, id, reason, blind (auras that could not be identified).
function N.Scan()
    N.stats.scans = N.stats.scans + 1
    local api = C_UnitAuras
    if not (api and api.GetUnitAuraInstanceIDs and api.GetAuraDataByAuraInstanceID) then
        return { status = "unverified", reason = "no-api", blind = 0 }
    end
    local found, blind, unreadable, own = nil, 0, nil, 0
    for _, unit in ipairs(T.Roster()) do
        if UnitExists(unit) then
            local ok, ids = pcall(api.GetUnitAuraInstanceIDs, unit, FILTER)
            if not ok or type(ids) ~= "table" or not Plain(ids) then
                unreadable = unreadable or (ok and "ids-hidden" or "ids-error")
                if not ok then N.lastError = unit .. ": " .. tostring(ids) end
                -- The list is refused (restricted combat), but the held instance can still be asked directly: the game
                -- accepts a duration request only for an instance that still exists, so success confirms it is there.
                if held and held.unit == unit and api.GetAuraDuration and not found and not N.removed[held.id] then
                    local okD, dur = pcall(api.GetAuraDuration, unit, held.id)
                    if okD and dur ~= nil then
                        found = { unit = unit, id = held.id }
                        own = own + 1
                        N.stats.heldDirect = (N.stats.heldDirect or 0) + 1
                    end
                end
            else
                for _, id in ipairs(ids) do
                    if Plain(id) then
                        local ok2, data = pcall(api.GetAuraDataByAuraInstanceID, unit, id)
                        local sid, nm
                        if ok2 and type(data) == "table" and Plain(data) then sid, nm = data.spellId, data.name end
                        local mine = sid ~= nil and Plain(sid) and S.Matches(sid, Plain(nm) and nm or nil)
                        local readable = sid ~= nil and Plain(sid)
                        if not mine and held and held.unit == unit and held.id == id and ok2 and data ~= nil then
                            mine = true   -- identified earlier; the game is only hiding its fields now
                        end
                        if mine then
                            own = own + 1
                            if not found then found = { unit = unit, id = id, sid = readable and sid or nil, sname = readable and Plain(nm) and nm or nil } end
                        elseif not readable then
                            blind = blind + 1
                        end
                    end
                end
            end
        end
    end
    if found then
        N.stats.found = N.stats.found + 1
        return { status = "active", unit = found.unit, id = found.id, sid = found.sid, sname = found.sname, own = own, blind = blind }
    end
    N.stats.blind = N.stats.blind + blind
    if unreadable or blind > 0 then
        return { status = "unverified", reason = unreadable or "auras-hidden", blind = blind }
    end
    return { status = "inactive", blind = 0 }
end

---------------------------------------------------------------------------
-- The widgets
---------------------------------------------------------------------------
local SIZE = 30
local RIM = "Gameplay/icon_socket_dark_iron"   -- the Design Studio's icon socket

-- The Design Studio's context, shared by the echoes displays. nil without the design files (the offline tests).
local ctx
function N.Look()
    local D = R.DesignTheme
    if not (D and R.DesignComponents) then return nil end
    if not ctx then
        D.RegisterFonts()
        ctx = D.New(R.DesignAppearance and R.DesignAppearance.Overrides())
    end
    return ctx
end

-- A typography role on a font string the game or another widget owns; it keeps its font without the design files.
function N.Font(fs, role)
    local c = N.Look()
    if c then c:Font(fs, role) end
    return fs
end

-- The icon, timer, count and name pieces; the settings preview shows the same widget.
function N.Create(parent, name)
    local frame = CreateFrame("Frame", name, parent)
    frame:SetSize(SIZE, SIZE)
    frame:EnableMouse(false)
    local c, inner = N.Look(), nil
    if c then
        local DC = R.DesignComponents
        local art
        inner, _, art = DC.Icon(c, frame, SIZE, S.Icon(), RIM)
        inner:SetAllPoints(frame)
        frame.icon = art
        frame.cd = DC.Frame(c, "Cooldown", frame)
        frame.cd:SetPoint("TOPLEFT", art, "TOPLEFT")
        frame.cd:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT")
        frame.cd:SetFrameLevel(inner:GetFrameLevel() + 1)
        frame.cd:SetDrawSwipe(true)
        frame.cd:SetSwipeTexture(R.DesignTheme.Asset("Gameplay/cooldown_mask"), 0, 0, 0, 0.72)
    else
        frame.icon = frame:CreateTexture(nil, "ARTWORK")
        frame.icon:SetAllPoints()
        frame.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        frame.cd = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
        frame.cd:SetAllPoints()
    end
    frame.cd:SetHideCountdownNumbers(false)
    frame.cd:SetDrawEdge(false)
    -- the text sits over the cooldown swipe
    local over = frame
    if c then
        over = R.DesignComponents.Frame(c, "Frame", frame)
        over:SetAllPoints(frame)
        over:SetFrameLevel(frame.cd:GetFrameLevel() + 1)
    end
    frame.count = N.Font(over:CreateFontString(nil, "OVERLAY", "NumberFontNormal"), "gameplayValue")
    frame.count:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 2, -1)
    frame.note = N.Font(over:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"), "gameplayName")
    frame.note:SetPoint("TOP", frame, "BOTTOM", 0, -1)
    return frame
end

local function Build()
    if frame then return frame end
    frame = N.Create(UIParent, "TwichUIEchoesNative")
    frame:SetFrameStrata("HIGH")
    frame:Hide()
    return frame
end

local function Anchor()
    local _, portrait
    local CP = R.ClassPortraitDisplay
    if CP and CP.Find then _, portrait = CP.Find() end
    portrait = portrait or _G.PlayerFrame or UIParent
    frame:SetScale(C.Get("scale") / 100)
    frame:SetAlpha(C.Get("opacity") / 100)
    frame:ClearAllPoints()
    frame:SetPoint("LEFT", portrait, "RIGHT", 6, 0)
end

local function Clear()
    if not frame then return end
    frame.cd:Clear()
    frame.count:SetText("")
    frame.note:SetText("")
    frame:Hide()
end

-- Draw a scan result. Timer and count go to the widgets as the game's own objects; nothing is kept.
function N.Draw(res)
    local st = res.status
    N.state = { status = st, reason = res.reason, unit = res.unit, hasTimer = false, hasCount = false }
    if res.sid then N.lastSpell = { id = res.sid, name = res.sname } end   -- last identified in plain view
    if not (running or previewOn) then Clear() return end
    Build(); Anchor()
    if st == "inactive" or st == "off" then Clear() return end
    frame.icon:SetTexture(S.Icon())
    if st == "unverified" then
        frame.cd:Clear()
        frame.count:SetText("")
        frame.icon:SetDesaturated(true)
        frame.icon:SetAlpha(0.5)
        frame.note:SetText("?")
        frame:Show()
        return
    end
    frame.icon:SetDesaturated(false)
    frame.icon:SetAlpha(1)
    -- timer: the game's duration object into the native cooldown
    local api = C_UnitAuras
    local okT, dur = pcall(api.GetAuraDuration or function() end, res.unit, res.id)
    if okT and dur ~= nil and pcall(frame.cd.SetCooldownFromDurationObject, frame.cd, dur, true) then
        N.state.hasTimer = true
    else
        frame.cd:Clear()
        N.stats.timerRefused = N.stats.timerRefused + 1
    end
    -- charges: the game's own string; blank means "not shown", not "zero"
    local okC, txt = pcall(api.GetAuraApplicationDisplayCount or function() end, res.unit, res.id, 1)
    if okC and txt ~= nil and pcall(frame.count.SetText, frame.count, txt) then
        N.state.hasCount = true
    else
        frame.count:SetText("")
        N.stats.countRefused = N.stats.countRefused + 1
    end
    -- the holder: only when the unit token is the identified one and its name is readable
    local who
    if UnitName then
        local ok, name = pcall(UnitName, res.unit)
        if ok and Plain(name) and type(name) == "string" then who = name end
    end
    N.state.holder = who
    frame.note:SetText(who or "")
    frame:Show()
end

---------------------------------------------------------------------------
-- Driving it
---------------------------------------------------------------------------
function N.Rescan()
    if previewOn then return end
    local res = N.Scan()
    held = (res.status == "active") and { unit = res.unit, id = res.id } or nil
    if not held then N.removed = {} end
    N.Draw(res)
    N.SyncTicker()
end

local function ScanSoon()
    if queued or not running then return end
    queued = true
    C_Timer.After(0.1, function() queued = false; if running then N.Rescan() end end)
end

-- A once-a-second safety net while something is shown, so an expiry the events missed still clears.
function N.SyncTicker()
    local want = running and (N.state.status == "active" or N.state.status == "unverified")
    if want and not ticker then
        ticker = C_Timer.NewTicker(1, function() if running then N.Rescan() end end)
    elseif not want and ticker then
        ticker:Cancel(); ticker = nil
    end
end

local EVENTS = { "UNIT_AURA", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "ADDON_RESTRICTION_STATE_CHANGED" }

function N.Refresh()
    local want = E.Enabled() and E.Available() and C.Get("nativeDisplay") == true and C.Get("slotDisplay") ~= true
    if want == running then if want and frame then Anchor() end return end
    running = want
    if want then
        if not evf then
            evf = CreateFrame("Frame")
            evf:SetScript("OnEvent", function(_, event, unit, info)
                local ok, err = pcall(function()
                    if event == "UNIT_AURA" then
                        -- a removal the game reports in plain numbers confirms the held aura is gone
                        if held and unit == held.unit and type(info) == "table" and Plain(info) and type(info.removedAuraInstanceIDs) == "table"
                            and Plain(info.removedAuraInstanceIDs) then
                            for _, rid in ipairs(info.removedAuraInstanceIDs) do
                                if Plain(rid) and rid == held.id then N.removed[rid] = true end
                            end
                        end
                        if type(unit) == "string" and (unit == "player" or unit == "pet" or unit:find("^party") or unit:find("^raid")) then ScanSoon() end
                    else ScanSoon() end
                end)
                if not ok then R.Fault("echoes of faith native", err) end
            end)
        end
        for _, e in ipairs(EVENTS) do pcall(evf.RegisterEvent, evf, e) end
        N.Rescan()
    else
        if evf then evf:UnregisterAllEvents() end
        held = nil
        if ticker then ticker:Cancel(); ticker = nil end
        N.state = { status = "off" }
        Clear()
    end
end

C.Subscribe(function() N.Refresh() end)

---------------------------------------------------------------------------
-- Layout preview (made-up values: proves layout only, never combat tracking)
---------------------------------------------------------------------------
function N.Preview(on)
    previewOn = on == nil and not previewOn or on == true
    if previewOn then
        Build(); Anchor()
        frame.icon:SetTexture(S.Icon()); frame.icon:SetDesaturated(false); frame.icon:SetAlpha(1)
        frame.cd:SetCooldown(GetTime(), 30)
        frame.count:SetText("3")
        frame.note:SetText("TEST (mock)")
        frame:Show()
    else
        Clear()
        if running then N.Rescan() end
    end
    return previewOn
end
function N.IsPreview() return previewOn end

---------------------------------------------------------------------------
-- Brief diagnostics (opt-in: /tui eof native, and the Test Lab case)
---------------------------------------------------------------------------
function N.Diagnostics()
    local d = { running = running, status = N.state.status, reason = N.state.reason, hasTimer = N.state.hasTimer,
        hasCount = N.state.hasCount, holder = N.state.holder }
    local api, sec = C_UnitAuras, C_Secrets
    d.api = { ids = api and api.GetUnitAuraInstanceIDs ~= nil, duration = api and api.GetAuraDuration ~= nil,
        count = api and api.GetAuraApplicationDisplayCount ~= nil,
        cooldownWidget = type(CreateFrame("Cooldown").SetCooldownFromDurationObject) == "function" }
    if sec and sec.ShouldAurasBeSecret then
        local ok, v = pcall(sec.ShouldAurasBeSecret)
        d.aurasHidden = ok and (Plain(v) and tostring(v) or "secret") or "unavailable"
    end
    d.spells = {}
    for id in pairs(S.IDS) do
        local row = {}
        if sec and sec.ShouldSpellAuraBeSecret then
            local ok, v = pcall(sec.ShouldSpellAuraBeSecret, id); row.secret = ok and tostring(v) or "unavailable"
        end
        if sec and sec.GetSpellAuraSecrecy then
            local ok, v = pcall(sec.GetSpellAuraSecrecy, id); row.secrecy = ok and tostring(v) or "unavailable"
        end
        d.spells[id] = row
    end
    if held and sec and sec.ShouldUnitAuraInstanceBeSecret then
        local ok, v = pcall(sec.ShouldUnitAuraInstanceBeSecret, held.unit, held.id)
        d.heldSecret = ok and tostring(v) or "unavailable"
    end
    for k, v in pairs(N.stats) do d[k] = v end
    return d
end

function N.PrintDiagnostics()
    local d = N.Diagnostics()
    R.Print("Echoes native: %s%s, running %s, timer %s, charges %s, holder %s. Auras hidden now: %s. Held aura secret: %s.",
        tostring(d.status), d.reason and (" (" .. d.reason .. ")") or "", tostring(d.running), tostring(d.hasTimer),
        tostring(d.hasCount), tostring(d.holder), tostring(d.aurasHidden), tostring(d.heldSecret))
    for id, row in pairs(d.spells) do R.Print("  spell %d: aura secret %s, secrecy %s", id, tostring(row.secret), tostring(row.secrecy)) end
    R.Print("  last list error: %s; last identified aura: %s", tostring(N.lastError),
        N.lastSpell and (tostring(N.lastSpell.id) .. " " .. tostring(N.lastSpell.name)) or "none")
    R.Print("  scans %d, found %d, blind %d, timer refused %d, count refused %d", d.scans, d.found, d.blind, d.timerRefused, d.countRefused)
end

R:OnInit(function() N.Refresh() end)
if R.Profiles and R.Profiles.OnChange then R.Profiles.OnChange(function() N.Refresh() end) end
