-- TwichUI: Echoes of Faith, the temporary debug tracker
-- A plain, movable panel for checking the tracking engine in the game: the spell icon, the recipient, the charges as simple
-- pips, the time left, the cooldown, the tracking state and (in debug mode) where each reading came from. It is a
-- renderer like any other: it reads only E.GetState() and E.Subscribe(), and never a unit, an aura or an event. The final
-- artwork will replace it by subscribing the same way (docs/echoes-of-faith.md, "Renderer contract").
--
--   D.Lines(view, cfg)   the text for a view, as a table (pure; the panel and the tests both use it)
--   D.Visible(view, cfg, inCombat, ready)   whether the panel is shown (pure)
--   D.Refresh()          draw again from the engine's state
-- The panel takes no clicks except while "Unlock to move" is on. Its only timer runs while it is shown and something on
-- it counts down.

local R = TwichUI
local E, M, S, C = R.Echoes, R.EchoesModel, R.EchoesSpell, R.EchoesConfig
local D = {}
R.EchoesDisplay = D

local MS, SM = R.MenuStyle, R.SpellMenu
local MAX_PIPS, PIP, GAP = 10, 14, 4
local WIDTH = 252
local COLORS = {
    verified = { 0.45, 0.78, 0.55 }, estimated = { 0.86, 0.68, 0.30 }, unknown = { 0.62, 0.62, 0.62 },
    pip = { 0.82, 0.74, 0.52 }, pipEmpty = { 0.16, 0.14, 0.12 },
}
local CONFIDENCE = { verified = "Verified", estimated = "Estimated", unknown = "Unknown" }
local END_WORDS = {
    consumed = "all charges used", expired = "ran out", lost = "recipient lost", ended = "ended (reason unknown)",
}
local frame, ticker

---------------------------------------------------------------------------
-- What it says (pure)
---------------------------------------------------------------------------
local function Seconds(v, estimated)
    if not v then return "?" end
    local s = v >= 10 and ("%d"):format(math.floor(v + 0.5)) or ("%.1f"):format(v)
    return (estimated and "~" or "") .. s .. "s"
end

function D.Lines(v, cfg)
    local t = {}
    local est = v.confidence ~= "verified"
    t.confidence = v.confidence
    if v.status == "active" then
        local who = v.recipient and v.recipient.name
        t.recipient = who or "Recipient unknown"
        t.charges = v.charges
        t.max = v.maxCharges
        local count = v.charges and ("%d/%d%s"):format(v.charges, v.maxCharges or 0, (v.assumed and v.assumed.maxCharges) and "*" or "") or "?"
        t.chargeText = (v.assumed and v.assumed.charges and "~" or "") .. count
        t.duration = "Ends in " .. Seconds(v.remaining, est)
    elseif v.status == "idle" then
        t.recipient = "No prayer active"
        t.chargeText = "-"
        t.duration = v.lastEnd and ("Last: " .. (END_WORDS[v.lastEnd.type] or v.lastEnd.type)) or "-"
    else
        t.recipient = "Not known yet"
        t.chargeText = "?"
        t.duration = "-"
    end
    local cd = v.cooldown
    if not cd or cd.confidence ~= "verified" then t.cooldown = "Cooldown: unknown"
    elseif cd.ready then t.cooldown = "Cooldown: ready" .. (v.castable == false and v.castReason == "not-known" and " (spell not known)" or "")
    else t.cooldown = "Cooldown: " .. Seconds(v.cooldownLeft) end
    local state = v.status == "active" and "Active" or (v.status == "idle" and "Idle" or "Unknown")
    t.state = state .. " | " .. (CONFIDENCE[v.confidence] or "Unknown") .. (v.stale and " (last read, auras hidden)" or "")
    if cfg and cfg.debug then
        t.debug = ("source %s | others %s | auras %s%s"):format(v.source or "?",
            v.others == nil and "?" or tostring(v.others), v.readable == nil and "?" or (v.readable and "readable" or "hidden"),
            E.IsPreview() and " | SIMULATED" or "")
    elseif E.IsPreview() then
        t.debug = "SIMULATED"
    end
    return t
end

function D.Visible(v, cfg, combat, ready)
    if not ready then return false end
    if E.IsPreview() then return true end
    -- With a native display on, this panel stays away even when unlocked: it works from cast estimates and showed a stale
    -- 5/5 in combat. Turn the native displays off to move or use it.
    if cfg.slotDisplay or cfg.nativeDisplay then return false end
    if cfg.unlocked then return true end
    if cfg.visibility == "combat" and not combat then return false end
    if cfg.visibility == "outOfCombat" and combat then return false end
    if cfg.hideIdle and v.status ~= "active" then return false end
    return true
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------
local function OffsetFor(f, point)
    local s = f:GetScale() or 1
    local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    if not (l and r and t and b and W and H) then return nil end
    l, r, t, b = l * s, r * s, t * s, b * s
    local x, y
    if point:find("LEFT") then x = l elseif point:find("RIGHT") then x = r - W else x = (l + r) / 2 - W / 2 end
    if point:find("TOP") then y = t - H elseif point:find("BOTTOM") then y = b else y = (t + b) / 2 - H / 2 end
    return x, y
end

local function Place(f, cfg)
    local scale = cfg.scale / 100
    f:SetScale(scale)
    f:SetAlpha(cfg.opacity / 100)
    f:ClearAllPoints()
    f:SetPoint(cfg.point, UIParent, cfg.point, cfg.x / scale, cfg.y / scale)
end

-- The panel's frame and pieces; the settings preview draws through the same two functions (Create, Render).
function D.Create(parent, name)
    local K = SM.Palette()
    local f = CreateFrame("Frame", name, parent, "BackdropTemplate")
    f:SetSize(WIDTH, 96)
    if MS and MS.ApplyInset then MS.ApplyInset(f) end
    f.bg = SM.Solid(f, "BACKGROUND", K.well, 0.85)
    f.bg:SetAllPoints()
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(36, 36)
    f.icon:SetPoint("TOPLEFT", 10, -10)
    f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.name = SM.Text(f, SM.FONTS.row, 14, "GameFontNormal")
    f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8, -1)
    f.name:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    f.name:SetJustifyH("LEFT")
    f.pips = {}
    for i = 1, MAX_PIPS do
        local p = SM.Solid(f, "ARTWORK", COLORS.pipEmpty, 1)
        p:SetSize(PIP, PIP)
        p:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8 + (i - 1) * (PIP + GAP), -22)
        f.pips[i] = p
    end
    f.count = SM.Text(f, SM.FONTS.note, 12, "GameFontNormalSmall")
    f.count:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -22)
    f.count:SetJustifyH("RIGHT")
    f.time = SM.Text(f, SM.FONTS.note, 12, "GameFontNormalSmall")
    f.time:SetPoint("TOPLEFT", f.icon, "BOTTOMLEFT", 0, -6)
    f.cooldown = SM.Text(f, SM.FONTS.note, 12, "GameFontNormalSmall")
    f.cooldown:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -52)
    f.cooldown:SetJustifyH("RIGHT")
    f.state = SM.Text(f, SM.FONTS.note, 12, "GameFontNormalSmall")
    f.state:SetPoint("TOPLEFT", f.time, "BOTTOMLEFT", 0, -3)
    f.state:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    f.debug = SM.Text(f, SM.FONTS.note, 11, "GameFontNormalSmall")
    f.debug:SetPoint("TOPLEFT", f.state, "BOTTOMLEFT", 0, -3)
    f.debug:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    f.debug:SetTextColor(K.textDim[1], K.textDim[2], K.textDim[3])
    return f
end

local function Build()
    if frame then return frame end
    local f = D.Create(UIParent, "TwichUIEchoesTracker")
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(false)
    if f.SetDontSavePosition then f:SetDontSavePosition(true) end
    f:Hide()
    -- the move handle: the whole panel, taking the mouse only while unlocked
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if f.unlockedNow and not (InCombatLockdown and InCombatLockdown()) then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point = C.Get("point")
        local x, y = OffsetFor(self, point)
        if x then C.SetPlace(point, math.floor(x + 0.5), math.floor(y + 0.5)) end
        Place(self, C.Snapshot())   -- StartMoving re-anchored it: back to the saved place
    end)
    frame = f
    return f
end

local function Ready()
    if R.QuietScreen and R.QuietScreen.On and R.QuietScreen.On() and not E.IsPreview() then return false end   -- the Quiet screen switch
    return E.Enabled() and (E.Available() or E.IsPreview())
end

local function Draw(view)
    local cfg = C.Snapshot()
    local show = D.Visible(view, cfg, E.inCombat == true, Ready())
    if not show then
        if frame and frame:IsShown() then frame:Hide() end
        return
    end
    local f = Build()
    Place(f, cfg)
    f.unlockedNow = cfg.unlocked
    f:EnableMouse(cfg.unlocked)
    D.Render(f, view, cfg)
    f:Show()
end

local function Hex(value)
    local a, r, g, b = value:match("^(%x%x)(%x%x)(%x%x)(%x%x)$")
    if not a then return 1, 1, 1, 1 end
    return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, tonumber(a, 16) / 255
end

local OUTLINES = { outline = "OUTLINE", thick = "THICKOUTLINE" }

-- The player's typeface, size, outline, shadow and alignment on the panel's text. Larger text pushes the charge
-- marks down and makes the panel taller, so lines don't run into each other.
local function Style(f, cfg)
    local size = cfg.textSize
    local lib = cfg.textFont ~= "default" and LibStub and LibStub("LibSharedMedia-3.0", true)
    local chosen = lib and lib:Fetch("font", cfg.textFont, true)
    local function Apply(fs, own, points)
        local file = chosen or own
        local flags = OUTLINES[cfg.textOutline] or ""
        if R.Arrival and R.Arrival.SetFont then
            R.Arrival.SetFont(fs, file, points, "GameFontNormal", flags)
        else
            fs:SetFont(file or STANDARD_TEXT_FONT, points, flags)
        end
        fs:SetShadowOffset(cfg.textShadow and 1 or 0, cfg.textShadow and -1 or 0)
        if cfg.textShadow then fs:SetShadowColor(Hex(cfg.textShadowColor)) else fs:SetShadowColor(0, 0, 0, 0) end
    end
    Apply(f.name, SM.FONTS.row, size + 2)
    for _, fs in ipairs({ f.count, f.time, f.cooldown, f.state }) do Apply(fs, SM.FONTS.note, size) end
    Apply(f.debug, SM.FONTS.note, size - 1)
    for _, fs in ipairs({ f.name, f.state, f.debug }) do fs:SetJustifyH(cfg.textAlign) end
    local drop = math.max(0, size - 12)
    for i, p in ipairs(f.pips) do
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8 + (i - 1) * (PIP + GAP), -22 - drop)
    end
    f.count:ClearAllPoints()
    f.count:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -22 - drop)
    return math.max(0, (size - 12) * 4)
end

function D.Render(f, view, cfg)
    local extra = Style(f, cfg)
    f.icon:SetTexture(S.Icon())
    local L = D.Lines(view, cfg)
    local K = SM.Palette()
    f.name:SetText(L.recipient)
    local own = cfg.textCustomColor and { Hex(cfg.textColor) }
    local function Color(fs, theme) if own then fs:SetTextColor(unpack(own)) else fs:SetTextColor(theme[1], theme[2], theme[3], 1) end end
    Color(f.name, K.text)
    local c = COLORS[view.confidence] or COLORS.unknown
    local active = view.status == "active"
    local shown = active and (view.maxCharges or 5) or (view.status == "unknown" and 5 or (view.maxCharges or 5))
    shown = math.min(MAX_PIPS, math.max(1, shown))
    for i, p in ipairs(f.pips) do
        p:SetShown(i <= shown)
        if active and view.charges and i <= view.charges then
            p:SetColorTexture(COLORS.pip[1], COLORS.pip[2], COLORS.pip[3], view.confidence == "verified" and 1 or 0.55)
        else
            p:SetColorTexture(COLORS.pipEmpty[1], COLORS.pipEmpty[2], COLORS.pipEmpty[3], 1)
        end
    end
    f.count:SetText(L.chargeText)
    Color(f.count, K.textDim)
    f.time:SetText(L.duration .. "   ")
    Color(f.time, K.textDim)
    f.cooldown:SetText(L.cooldown)
    Color(f.cooldown, K.textDim)
    f.state:SetText(L.state)
    f.state:SetTextColor(c[1], c[2], c[3])
    f.debug:SetText(L.debug or "")
    Color(f.debug, K.textDim)
    f.debug:SetShown(L.debug ~= nil)
    f:SetHeight((L.debug and 112 or 96) + extra)
end

local function NeedsTicker(view)
    if not (frame and frame:IsShown()) then return false end
    if view.status == "active" and view.expiresAt then return true end
    return view.cooldown and view.cooldown.ready == false
end

function D.Refresh()
    local view = E.GetState()
    Draw(view)
    local want = NeedsTicker(view)
    if want and not ticker then
        ticker = C_Timer.NewTicker(0.2, function()
            local v = E.GetState()
            Draw(v)
            if not NeedsTicker(v) and ticker then ticker:Cancel(); ticker = nil end
        end)
    elseif not want and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

function D.Frame() return frame end

E.Subscribe(function() D.Refresh() end)
C.Subscribe(function() D.Refresh() end)
R:OnInit(function() D.Refresh() end)   -- combat is E.inCombat: the tracker keeps it, and listens only while the feature is on
if R.Profiles and R.Profiles.OnChange then R.Profiles.OnChange(function() D.Refresh() end) end
if R.QuietScreen and R.QuietScreen.OnChange then R.QuietScreen.OnChange(function() D.Refresh() end) end
