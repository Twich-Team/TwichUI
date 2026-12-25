-- TwichUI: zone arrival card
-- Arriving in a new zone shows its name as a short title card: a thin bronze
-- rule and the zone name settle in, stay a moment, then fade away. While it is
-- on it takes the place of the game's own zone text (ZoneTextFrame and
-- SubZoneTextFrame, plain unprotected frames), which is hidden as it appears.
-- Nothing shows at login or reload, nothing while on a flight path (where you
-- land is looked at once), and only the latest place is shown when zones are
-- crossed quickly. Walking into a dungeon or raid shows its name with "Dungeon" or
-- "Raid" beneath it instead of the zone text. Only names the game gives are shown.
-- No sound, no chat.
-- Whether and when a card may start is left to modules/Notify.lua, which keeps it from sharing the
-- top of the screen with the training or Welcome Back card; this file decides only what is an arrival.

local R = TwichUI
local N = R.Notify
local A = {}
R.Arrival = A

local SETTLE = 0.6          -- seconds a zone change waits, so quick crossings show only the last place
local LOGIN_QUIET = 5       -- seconds after login or reload when zone changes only note where you are
local RISE = 8              -- pixels the card settles upward (0 with Reduced motion)
local NAME_RETRIES = 2        -- extra looks for an instance's name when the game hasn't given it yet
local WIDTH, HEIGHT = 600, 120
local TOP_OFFSET = -150       -- the card's top edge, from the top of the screen
local TTL = 15                -- seconds a card may wait for the top of the screen (a training card there stays up to about 13); it is dropped sooner if you have moved on

-- Instance types that get an entry card, and the game's own word for each.
local INSTANCE_LABEL = { party = "LFG_TYPE_DUNGEON", raid = "LFG_TYPE_RAID" }

local TIMING = {
    zone    = { fadeIn = 0.8, fadeOut = 1.4 },
    subzone = { fadeIn = 0.6, fadeOut = 1.0 },
}

-- How long the name stays at full strength between fading in and out: the
-- "How long the zone card stays" option, kept in TwichUIDB.ui.arrivalHold. A subzone card
-- stays a little shorter.
A.HOLDS = {
    { key = "brief", label = "Brief", seconds = 1.5 },
    { key = "standard", label = "Standard", seconds = 2.2 },
    { key = "long", label = "Long", seconds = 4 },
    { key = "longer", label = "Longer", seconds = 7 },
}
A.HOLD_DEFAULT = "standard"

-- The chosen key and its seconds; the default when nothing (or something unknown) is saved.
function A.HoldChoice()
    local saved = TwichUIDB and TwichUIDB.ui and TwichUIDB.ui.arrivalHold
    local fallback
    for _, hold in ipairs(A.HOLDS) do
        if hold.key == saved then return hold.key, hold.seconds end
        if hold.key == A.HOLD_DEFAULT then fallback = hold end
    end
    return fallback.key, fallback.seconds
end

-- Saves the choice (one of HOLDS; anything else is refused). Returns whether it was kept. The next card uses it.
function A.SetHoldChoice(key)
    for _, hold in ipairs(A.HOLDS) do
        if hold.key == key then
            TwichUIDB.ui = TwichUIDB.ui or {}
            if TwichUIDB.ui.arrivalHold ~= key then TwichUIDB.ui.arrivalHold = key end
            return true
        end
    end
    return false
end

local function Hold(kind)
    local _, seconds = A.HoldChoice()
    if kind == "subzone" then return math.max(1, seconds - 0.8) end
    return seconds
end

local FONT_TITLE = R.PATH .. [[media\fonts\Cinzel-SemiBold.ttf]]
local FONT_LINE = R.PATH .. [[media\fonts\Alegreya-Regular.ttf]]
-- The bundled fonts only have Western letters; these clients use the game's zone text font instead.
local NON_WESTERN = { koKR = true, zhCN = true, zhTW = true, ruRU = true }

local lastZone, lastSubZone, lastPvP   -- the place last shown or noted, so repeats and login are quiet
local lastInstance            -- "party" or "raid" while inside one (as last noted), so only walking in counts
local nameTries = 0           -- looks already spent waiting for the instance's name
local entryName               -- the name on the entry card just shown, until the game's zone text catches up to it
local quietUntil = 0
local controlLost = false   -- between PLAYER_CONTROL_LOST and PLAYER_CONTROL_GAINED (flight takeoff to landing)
local pending = 0           -- counts zone changes; a waiting check only runs if no newer change came
local active = {}           -- [event] = handler, while registered
local hooked = false
local card

local Schedule   -- defined below; an instance whose name is not known yet looks again

local function Plain(text)
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) or text == "" then return nil end
    return text
end

local function Zone() return Plain(GetZoneText and GetZoneText()) end

-- The subzone, or nil when there is none or it is just the zone's own name.
local function SubZone(zone)
    local sub = Plain(GetSubZoneText and GetSubZoneText())
    if sub == zone then return nil end
    return sub
end

-- "party" (dungeon) or "raid" while inside one that gets an entry card, otherwise nil.
local function Instance()
    if not IsInInstance then return nil end
    local inside, kind = IsInInstance()
    if not inside then return nil end
    kind = Plain(kind)
    return INSTANCE_LABEL[kind or ""] and kind or nil
end

local function InstanceName()
    return Plain(GetInstanceInfo and (GetInstanceInfo()))
end

local function OnTaxi()
    return controlLost or (UnitOnTaxi and UnitOnTaxi("player")) or false
end

local function Toasting()
    local toast = EventToastManagerFrame
    return toast and toast.IsCurrentlyToasting and toast:IsCurrentlyToasting() and true or false
end

---------------------------------------------------------------------------
-- PvP territory line, from the game's own strings (the native zone text shows it too).
---------------------------------------------------------------------------
local TINT = {
    sanctuary = { 0.55, 0.70, 0.78 },
    friendly  = { 0.56, 0.70, 0.35 },
    contested = { 0.79, 0.64, 0.29 },
    hostile   = { 0.74, 0.40, 0.32 },
    arena     = { 0.74, 0.40, 0.32 },
    combat    = { 0.74, 0.40, 0.32 },
}

local function Global(name)
    local text = _G[name]
    return type(text) == "string" and text or nil
end

-- Returns the pvp type (or nil) and the line to show for it (or nil).
local function PvP()
    if not (C_PvP and C_PvP.GetZonePVPInfo) then return nil end
    local pvpType, _, factionName = C_PvP.GetZonePVPInfo()
    pvpType = Plain(pvpType)
    if not pvpType then return nil end
    local text
    if pvpType == "sanctuary" then text = Global("SANCTUARY_TERRITORY")
    elseif pvpType == "arena" then text = Global("FREE_FOR_ALL_TERRITORY")
    elseif pvpType == "contested" then text = Global("CONTESTED_TERRITORY")
    elseif pvpType == "combat" then text = Global("COMBAT_ZONE")
    elseif pvpType == "friendly" or pvpType == "hostile" then
        local format = Global("FACTION_CONTROLLED_TERRITORY")
        factionName = Plain(factionName)
        if format and factionName then text = format:format(factionName) end
    end
    return pvpType, text
end

---------------------------------------------------------------------------
-- The card. Made the first time it is needed.
---------------------------------------------------------------------------
local function Palette()
    local style = R.ChronicleStyle and R.ChronicleStyle.color
    return style or {
        text = { 0.93, 0.88, 0.76 }, textDim = { 0.78, 0.74, 0.66 }, stone = { 0.62, 0.58, 0.51 },
        bronze = { 0.55, 0.43, 0.22 }, bronzeLo = { 0.30, 0.23, 0.13 }, gold = { 0.79, 0.64, 0.29 },
    }
end

-- fallback: the game's font object to borrow from when ours can't be used.
-- flags: "OUTLINE" or "THICKOUTLINE" (the appearance settings); nothing for the plain face.
local function SetFont(fs, path, size, fallback, flags)
    local function Draw(file)
        if flags and flags ~= "" then return fs:SetFont(file, size, flags) end
        return fs:SetFont(file, size)
    end
    local locale = GetLocale and GetLocale()
    if NON_WESTERN[locale] or not Draw(path) then
        local font = _G[fallback]
        local file = font and font.GetFont and font:GetFont()
        Draw(file or STANDARD_TEXT_FONT)
    end
end

local function Line(parent, path, size, fallback)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    SetFont(fs, path, size, fallback)
    fs:SetJustifyH("CENTER")
    fs:SetWidth(600)
    fs:SetShadowColor(0, 0, 0, 0.85)
    fs:SetShadowOffset(1, -1)
    return fs
end

-- A 1px bronze line over a darker 1px shadow, its ends stepping down in pixel blocks.
local STEPS = { 0.55, 0.30, 0.12 }
local STEP_WIDTH = 10

local function Rule(parent, K)
    local rule = CreateFrame("Frame", nil, parent)
    rule:SetSize(160, 2)
    -- Every texture and the strength it was drawn at, so the accent settings can color it again.
    rule.parts = {}
    local function Part(texture, tone, alpha) rule.parts[#rule.parts + 1] = { texture = texture, tone = tone, alpha = alpha } end
    local line = rule:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(K.bronze[1], K.bronze[2], K.bronze[3], 0.9)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT")
    line:SetPoint("TOPRIGHT")
    Part(line, "line", 0.9)
    local shadow = rule:CreateTexture(nil, "ARTWORK")
    shadow:SetColorTexture(K.bronzeLo[1], K.bronzeLo[2], K.bronzeLo[3], 0.6)
    shadow:SetHeight(1)
    shadow:SetPoint("BOTTOMLEFT")
    shadow:SetPoint("BOTTOMRIGHT")
    Part(shadow, "shadow", 0.6)
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        local inner = side == "LEFT" and "TOPRIGHT" or "TOPLEFT"
        local outer = "TOP" .. side
        local anchor = line
        for _, a in ipairs(STEPS) do
            local t = rule:CreateTexture(nil, "ARTWORK")
            t:SetColorTexture(K.bronze[1], K.bronze[2], K.bronze[3], a)
            t:SetSize(STEP_WIDTH, 1)
            t:SetPoint(inner, anchor, outer)
            Part(t, "line", a)
            anchor = t
        end
    end
    local mark = rule:CreateTexture(nil, "OVERLAY")
    mark:SetColorTexture(K.gold[1], K.gold[2], K.gold[3], 0.9)
    mark:SetSize(3, 1)
    mark:SetPoint("TOP")
    Part(mark, "mark", 0.9)
    return rule
end

-- Shared with the level-up training card (modules/Training.lua), so the two cards share one look.
A.FONT_TITLE, A.FONT_LINE = FONT_TITLE, FONT_LINE
A.SetFont = SetFont
A.Rule = Rule

-- The cards share one look (modules/NotifyLook.lua). These three put it on a card's parts and fall back to
-- the card's own default when that file is not there, so a card is never left without one.
-- kind: the card's key; spec: see NotifyLook's L.Style (role, path, size, fallback, color, fixed, alpha).
function A.Typeset(kind, fs, spec)
    local look = R.NotifyLook
    if look then
        look.Style(kind, fs, spec)
        return
    end
    SetFont(fs, spec.path, spec.size, spec.fallback)
    local c = spec.color
    if c then fs:SetTextColor(c[1], c[2], c[3], spec.alpha or 1) end
end

function A.PaintRule(kind, rule, alpha)
    local look = R.NotifyLook
    if look then look.PaintRule(kind, rule, alpha) else rule:SetAlpha(alpha or 1) end
end

-- The room a card's geometry has: 1, or more when the text is drawn larger.
function A.Grow(kind)
    local look = R.NotifyLook
    return look and look.Grow(kind) or 1
end

-- A tone for inline color codes ("|cffRRGGBB") in a line of text.
function A.ToneHex(kind, role, base)
    local look = R.NotifyLook
    if look then return look.Hex(kind, role, base) end
    return ("|cff%02x%02x%02x"):format(base[1] * 255, base[2] * 255, base[3] * 255)
end

-- Backdrop behind a card's text, when one is chosen (see NotifyLook's L.Fit).
function A.Backdrop(kind, card, spec)
    local look = R.NotifyLook
    if look then look.Fit(kind, card, spec) end
end

-- The width of a FontString's text, at most limit.
function A.TextWidth(fs, limit)
    local look = R.NotifyLook
    if look then return look.TextWidth(fs, limit) end
    return 0
end

local function Build()
    local K = Palette()
    card = CreateFrame("Frame", nil, UIParent)
    card:SetSize(WIDTH, HEIGHT)
    card:SetPoint("TOP", UIParent, "TOP", 0, TOP_OFFSET)
    card:SetFrameStrata("LOW")
    card:EnableMouse(false)
    card:Hide()
    card.K = K
    card.last = false   -- what it shows, once it does (for A.Restyle)

    card.title = Line(card, FONT_TITLE, 30, "ZoneTextFont")
    card.title:SetPoint("TOP", 0, 0)
    card.rule = Rule(card, K)
    card.rule:SetPoint("TOP", card.title, "BOTTOM", 0, -7)
    card.sub = Line(card, FONT_LINE, 17, "SubZoneTextFont")
    card.sub:SetPoint("TOP", card.rule, "BOTTOM", 0, -6)
    card.pvp = Line(card, FONT_LINE, 13, "SubZoneTextFont")

    local anim = card:CreateAnimationGroup()
    anim:SetToFinalAlpha(true)
    -- Lower the card at once, then let it rise back to its place as it fades in.
    -- The two moves add to nothing, so it ends exactly where it is anchored.
    card.drop = anim:CreateAnimation("Translation")
    card.drop:SetDuration(0)
    card.drop:SetOrder(1)
    card.rise = anim:CreateAnimation("Translation")
    card.rise:SetSmoothing("OUT")
    card.rise:SetOrder(1)
    card.fadeIn = anim:CreateAnimation("Alpha")
    card.fadeIn:SetFromAlpha(0)
    card.fadeIn:SetToAlpha(1)
    card.fadeIn:SetSmoothing("OUT")
    card.fadeIn:SetOrder(1)
    card.fadeOut = anim:CreateAnimation("Alpha")
    card.fadeOut:SetFromAlpha(1)
    card.fadeOut:SetToAlpha(0)
    card.fadeOut:SetSmoothing("IN")
    card.fadeOut:SetOrder(2)
    anim:SetScript("OnFinished", function() A.Clear() end)
    card.anim = anim
end

local function Stop()
    card.anim:Stop()
    card:Hide()
end

-- Stops and hides the card at once, and tells the coordinator its place is free.
function A.Clear()
    if not card then return end
    Stop()
    N.Finished("arrival")
end

-- True while a card is on screen.
function A.IsShowing() return card ~= nil and card:IsShown() end

-- Where the card is, for the coordinator: left, bottom, right, top in screen units. Nil until the
-- screen's size is known.
function A.Bounds()
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    if type(width) ~= "number" or type(height) ~= "number" then return nil end
    local top = height + TOP_OFFSET
    return width / 2 - WIDTH / 2, top - math.ceil(HEIGHT * A.Grow("arrival")), width / 2 + WIDTH / 2, top
end

-- Puts the card's text, look and shape on it for what it says. The entrance is not touched, so a change of
-- look can redraw a card that is already up (A.Restyle).
local function Fill(kind, title, sub, pvpText, pvpType)
    local K = card.K
    local subzone = kind == "subzone"
    local c = subzone and K.textDim or K.text
    A.Typeset("arrival", card.title, { role = "title", path = FONT_TITLE, size = subzone and 20 or 30, fallback = "ZoneTextFont", color = c })
    card.title:SetText(title)
    local ruleWidth = subzone and 80 or 160
    card.rule:SetWidth(ruleWidth)
    A.PaintRule("arrival", card.rule, subzone and 0.6 or 1)
    A.Typeset("arrival", card.sub, { role = "detail", path = FONT_LINE, size = 17, fallback = "SubZoneTextFont", color = K.stone })
    card.sub:SetText(sub or "")
    card.sub:SetShown(sub ~= nil)
    local tint = TINT[pvpType] or K.stone
    -- the territory line's tint means something (friendly, hostile, ...), so it keeps its color
    A.Typeset("arrival", card.pvp, { role = "detail", path = FONT_LINE, size = 13, fallback = "SubZoneTextFont", color = tint, fixed = true, alpha = 0.9 })
    card.pvp:ClearAllPoints()
    card.pvp:SetPoint("TOP", sub and card.sub or card.rule, "BOTTOM", 0, -4)
    card.pvp:SetText(pvpText or "")
    card.pvp:SetShown(pvpText ~= nil)

    -- larger text needs more room; the card never gets less than it had, and its place does not move
    card:SetHeight(math.ceil(HEIGHT * A.Grow("arrival")))
    local widest, last = math.max(A.TextWidth(card.title, WIDTH), ruleWidth), card.rule
    if sub then widest, last = math.max(widest, A.TextWidth(card.sub, WIDTH)), card.sub end
    if pvpText then widest, last = math.max(widest, A.TextWidth(card.pvp, WIDTH)), card.pvp end
    A.Backdrop("arrival", card, { top = card.title, bottom = last, width = widest })
    card.last = { kind = kind, title = title, sub = sub, pvpText = pvpText, pvpType = pvpType }
end

-- Draws the card again for the look as it is now, if one is up; its animation carries on.
function A.Restyle()
    local last = card and card:IsShown() and card.last
    if last then Fill(last.kind, last.title, last.sub, last.pvpText, last.pvpType) end
end

-- Draws the card; the coordinator calls this when its turn comes.
-- kind: "zone" (title, smaller subzone line, PvP line) or "subzone" (one quieter line, PvP line if it changed).
-- preview: a settings preview, drawn above the Settings panel; nothing is noted or recorded either way.
-- pinned: a preview that stays up until put away (the appearance settings), instead of fading after its hold.
function A.Show(kind, title, sub, pvpText, pvpType, preview, pinned)
    if not card then Build() end
    local t = TIMING[kind]
    Stop()
    Fill(kind, title, sub, pvpText, pvpType)

    local rise = R:Enabled("arrivalReducedMotion") and 0 or RISE
    card.drop:SetOffset(0, -rise)
    card.rise:SetOffset(0, rise)
    card.rise:SetDuration(t.fadeIn)
    card.fadeIn:SetDuration(t.fadeIn)
    card.fadeOut:SetStartDelay(pinned and N.PIN_SECONDS or Hold(kind))
    card.fadeOut:SetDuration(t.fadeOut)

    card:SetFrameStrata(preview and N.PREVIEW_STRATA or "LOW")
    card:SetAlpha(0)
    card:Show()
    card.anim:Play()
    return true
end

-- A card of its own inside `parent`, saying a made-up place: the same frame and look as a real one, so a settings
-- page can show it. The card on screen is left alone.
function A.CreateSample(parent)
    local live = card
    Build()
    local sample = card
    local ok, err = pcall(Fill, "zone", "Sample Vale", "A made-up place for previews")
    card = live
    if not ok then R.Fault("arrival sample", err) end
    sample:SetParent(parent)
    sample:SetFrameStrata(parent:GetFrameStrata())
    sample:SetFrameLevel(parent:GetFrameLevel() + 2)
    sample:ClearAllPoints()
    sample:SetPoint("CENTER")
    sample:SetAlpha(1)
    sample:Show()
    return sample
end

-- Asks the coordinator to show a card. Only the latest place matters, so a newer zone change (which
-- bumps `pending`) makes a card still waiting its turn stale, and a newer card replaces an older one.
local function Present(kind, title, sub, pvpText, pvpType)
    local mine = pending
    N.Submit({
        kind = "arrival", id = kind .. ":" .. title, ttl = TTL, replace = true,
        valid = function() return pending == mine and R:Enabled("arrival") end,
        payload = { kind = kind, title = title, sub = sub, pvpText = pvpText, pvpType = pvpType },
    })
end

N.Register("arrival", {
    label = "Zone arrival",
    show = function(p, ctx) return A.Show(p.kind, p.title, p.sub, p.pvpText, p.pvpType, ctx.preview, p.pinned) end,
    dismiss = function() A.Clear() end,
    bounds = function() return A.Bounds() end,
    restyle = A.Restyle,
    hold = function(p)
        local t = TIMING[p.kind]
        return t.fadeIn + (p.pinned and N.PIN_SECONDS or Hold(p.kind)) + t.fadeOut
    end,
    sample = function() return { kind = "zone", title = "Sample Vale", sub = "A made-up place for previews" } end,
})

---------------------------------------------------------------------------
-- Deciding what is an arrival.
---------------------------------------------------------------------------
-- Decisions, for /tui diagnostics while it is tracing. Codes only: place names are not recorded.
local function Trace(code, detail)
    local D = R.Diag
    if D then D.Trace("arrival", code, detail) end
end

local function Note()
    lastZone = Zone()
    lastSubZone = SubZone(lastZone)
    lastPvP = PvP()
    lastInstance = Instance()
    nameTries = 0
    entryName = nil
end

-- Walking into a dungeon or raid from outside: one card with its name. Returns true when
-- the check is finished (a card was shown, or the name is still being waited for). Otherwise
-- the ordinary zone path goes on, as it does when this card is off or the name never comes.
local function CheckInstance(kind)
    if not kind then
        lastInstance, nameTries, entryName = nil, 0, nil
        return false
    end
    if lastInstance then return false end   -- already inside: an internal change, not an entry
    local name = InstanceName()
    if not name and nameTries < NAME_RETRIES then
        nameTries = nameTries + 1
        Trace("instance-name-wait", nameTries)
        Schedule()
        return true
    end
    lastInstance, nameTries = kind, 0
    if not name or not R:Enabled("arrivalDungeons") then
        Trace("instance-entered", name and "dungeon cards off" or "name never came; ordinary zone path")
        return false
    end
    Trace("instance-entry", kind)
    -- This place is the arrival, so the zone path must not show it a second time.
    lastZone, lastSubZone, lastPvP = Zone(), SubZone(Zone()), PvP()
    local label = Global(INSTANCE_LABEL[kind])
    entryName = name
    if not Toasting() then Present("zone", name, label) end
    return true
end

-- Looks at where the player is once things have settled, and shows at most one card.
local function Check()
    if not R:Enabled("arrival") then return end
    if OnTaxi() then Trace("skip", "on a flight path") return end
    local zone = Zone()
    if not zone then Trace("skip", "zone text not available yet") return end
    if GetTime() < quietUntil then Trace("noted", "login quiet time") Note() return end
    if CheckInstance(Instance()) then return end
    local sub = SubZone(zone)
    local pvpType, pvpText = PvP()
    if entryName and zone ~= lastZone and zone == entryName then
        -- The game's zone text only now says where the entry card already put you: the same arrival.
        entryName = nil
        lastZone, lastSubZone, lastPvP = zone, sub, pvpType
        Trace("same-as-entry-card", "no second card")
    elseif zone ~= lastZone then
        lastZone, lastSubZone, lastPvP = zone, sub, pvpType
        if not Toasting() then
            Trace("zone-changed", "card requested")
            Present("zone", zone, sub, pvpText, pvpType)
        else
            Trace("zone-changed", "no card: a game banner is showing")
        end
    elseif sub ~= lastSubZone then
        lastSubZone = sub
        local pvpChanged = pvpType ~= lastPvP
        lastPvP = pvpType
        if sub and R:Enabled("arrivalSubzones") and not Toasting() then
            Trace("subzone-changed", "card requested")
            Present("subzone", sub, nil, pvpChanged and pvpText or nil, pvpType)
        else
            Trace("subzone-changed", "no card")
        end
    else
        Trace("unchanged")
    end
end

-- Waits a moment before looking; a newer zone change replaces the waiting one.
function Schedule()
    pending = pending + 1
    local mine = pending
    C_Timer.After(SETTLE, function() if pending == mine then Check() end end)
end

local function OnZoneChanged()
    if OnTaxi() then Trace("zone-event-skipped", "on a flight path") return end
    Schedule()
end

local function OnControlLost()
    controlLost = true
    pending = pending + 1   -- drop a check that was waiting
    Trace("control-lost", "any waiting check dropped")
end

local function OnControlGained()
    controlLost = false
    Trace("control-gained", "looking where you landed")
    Schedule()
end

-- Logging in or reloading isn't arriving anywhere. Other loading screens
-- (a dungeon, a hearthstone) are, and the zone is looked at once they end.
local function OnEnteringWorld(isLogin, isReload)
    if isLogin or isReload then
        controlLost = false
        quietUntil = GetTime() + LOGIN_QUIET
        Trace("login-baseline", "where you are now is not an arrival")
        Note()
    else
        Trace("world-entered", "looking at the zone")
        Schedule()
    end
end

-- For /tui diagnostics: what the card has to go on right now. Place names are left out; only whether
-- they are known. Reads only.
function A.Snapshot()
    local events = {}
    for event in pairs(active) do events[#events + 1] = event end
    table.sort(events)
    return {
        enabled = R:Enabled("arrival"), subzones = R:Enabled("arrivalSubzones"), dungeons = R:Enabled("arrivalDungeons"),
        events = events, zoneKnown = Zone() ~= nil, baselineZone = lastZone ~= nil, baselineSubzone = lastSubZone ~= nil,
        instanceKind = lastInstance or "none", waitingForInstanceName = nameTries > 0,
        controlLost = controlLost, onFlight = OnTaxi() and true or false,
        quietLeft = math.max(0, quietUntil - GetTime()), cardShowing = A.IsShowing(),
        nativeHooked = hooked, reducedMotion = R:Enabled("arrivalReducedMotion"),
    }
end

local function OnLeavingWorld()
    pending = pending + 1
    A.Clear()
end

---------------------------------------------------------------------------
-- The game's own zone text. Hidden as it appears while the card is on; while
-- off, the hooks do nothing. Added only once the card has been on.
---------------------------------------------------------------------------
local function HideNative(frame)
    if R:Enabled("arrival") then frame:Hide() end
end

local function Hook()
    if hooked then return end
    hooked = true
    if ZoneTextFrame and ZoneTextFrame.HookScript then ZoneTextFrame:HookScript("OnShow", HideNative) end
    if SubZoneTextFrame and SubZoneTextFrame.HookScript then SubZoneTextFrame:HookScript("OnShow", HideNative) end
    -- Make way, as the native zone text does, for event toasts and other banners at the top of the screen.
    if EventToastManagerFrame and EventToastManagerFrame.HookScript then EventToastManagerFrame:HookScript("OnShow", A.Clear) end
    if ZoneText_Clear and hooksecurefunc then hooksecurefunc("ZoneText_Clear", A.Clear) end
end

local function Want(event, handler, wanted)
    if wanted and not active[event] then
        active[event] = handler
        R:On(event, handler)
    elseif not wanted and active[event] then
        R:Off(event, active[event])
        active[event] = nil
    end
end

-- Registers exactly the events that are needed. Safe to call any time.
function A.Refresh()
    local on = R:Enabled("arrival")
    local subzones = on and R:Enabled("arrivalSubzones")
    -- Turned on in this session: where you are now isn't an arrival.
    if on and not active.ZONE_CHANGED_NEW_AREA then Note() end
    if subzones and not active.ZONE_CHANGED then lastSubZone = SubZone(lastZone) end
    if on then Hook() end
    Want("ZONE_CHANGED_NEW_AREA", OnZoneChanged, on)
    Want("ZONE_CHANGED", OnZoneChanged, subzones)
    Want("ZONE_CHANGED_INDOORS", OnZoneChanged, subzones)
    Want("PLAYER_CONTROL_LOST", OnControlLost, on)
    Want("PLAYER_CONTROL_GAINED", OnControlGained, on)
    Want("PLAYER_ENTERING_WORLD", OnEnteringWorld, on)
    Want("PLAYER_LEAVING_WORLD", OnLeavingWorld, on)
    if not on then
        controlLost = false
        pending = pending + 1
        N.Cancel("arrival")   -- a card waiting or showing goes; a settings preview is the player's own and stays
    end
end

R:OnInit(A.Refresh)
