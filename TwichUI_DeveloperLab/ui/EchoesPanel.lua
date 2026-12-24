-- TwichUI Developer Lab: what Echoes of Faith's model says, as a panel: recipient, charges, time, cooldown, how sure it
-- is and where the reading came from. A development view only; players see the portrait display.

local R = TwichUI
local E, M, S, C = R.Echoes, R.EchoesModel, R.EchoesSpell, R.EchoesConfig
local D = {}
R.DevLabEchoesPanel = D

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

function D.Render(f, view, cfg)
    f.icon:SetTexture(S.Icon())
    local L = D.Lines(view, cfg)
    local K = SM.Palette()
    f.name:SetText(L.recipient)
    local function Color(fs, theme) fs:SetTextColor(theme[1], theme[2], theme[3], 1) end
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
    f:SetHeight(L.debug and 112 or 96)
end
