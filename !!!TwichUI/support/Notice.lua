-- TwichUI Support Center: the compact notice for a new error, and for a report a friend sent. It takes no
-- keyboard focus, dims nothing and never needs an answer. R.Notify decides when it may show.

local R = TwichUI
local S, SH, N = R.Support, R.Share, R.Notify
local KIND = "support"
local WIDTH, HEIGHT = 360, 178
local PLACES = {
    topright = { "TOPRIGHT", -24, -260 },
    top = { "TOP", 0, -150 },
    bottomright = { "BOTTOMRIGHT", -24, 240 },
}

local card, shown, more = nil, nil, 0

local function Short(name) return (SH.Short(name):gsub("|", "||")) end
local function Plain(text) return (tostring(text or ""):gsub("|", "||")) end

function S.PlaySound(name)
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    local path = LSM and LSM:Fetch("sound", name or S.Get("soundName"), true)
    if path and PlaySoundFile then PlaySoundFile(path, "SFX") end
end

local function Place(frame)
    local p = PLACES[S.Get("place")] or PLACES.topright
    frame:ClearAllPoints()
    frame:SetPoint(p[1], UIParent, p[1], p[2], p[3])
end

local function Close()
    if card then card:Hide() end
end

local Paint

local function Build()
    local C, Q = R.DesignComponents, R.QuietForged
    local f = CreateFrame("Frame", "TwichUISupportNotice", UIParent)
    f:SetSize(WIDTH, HEIGHT)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:Hide()
    local ctx = Q.Context(f)
    f.ctx = ctx
    C.Floating(ctx, UIParent, f)
    local art = f:CreateTexture(nil, "ARTWORK")
    R.Icons.Apply(art, "troubleshooting", 40)
    art:SetSize(40, 40); art:SetPoint("TOPLEFT", 16, -16)
    local mark = C.StatusIcon(ctx, f, "warning", 16)
    mark:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT", 5, -4)
    local function Line(role, y, color)
        local t = C.Text(ctx, f, role, "", color)
        t:SetPoint("TOPLEFT", 68, -y); t:SetPoint("TOPRIGHT", -44, -y)
        t:SetJustifyH("LEFT"); t:SetWordWrap(false)
        return t
    end
    f.title = Line("sectionTitle", 14)
    f.feature = Line("controlLabel", 38, "accentText")
    f.body = Line("supporting", 58, "supportText")
    f.body:SetWordWrap(true); f.body:SetMaxLines(2)
    local close = C.CloseButton(ctx, f, Close, 28)
    close:SetPoint("TOPRIGHT", -8, -8)
    f.primary = C.Button(ctx, f, "Send", 176, "primary", function() if f.primaryRun then f.primaryRun() end end, 30)
    f.primary:SetPoint("BOTTOMLEFT", 16, 48)
    f.details = C.Button(ctx, f, "View details", 144, "secondary", function()
        local p = shown
        Close()
        if p then S.Open(p.fp, p.entry and "received" or "journal") end
    end, 30)
    f.details:SetPoint("BOTTOMRIGHT", -16, 48)
    f.dismiss = C.Button(ctx, f, "Dismiss", 80, "secondary", Close, 26)
    f.dismiss:SetPoint("BOTTOMLEFT", 16, 12)
    f.ignore = C.Button(ctx, f, "Ignore this session", 148, "secondary", function()
        if shown and shown.fp then S.Ignore(shown.fp) end
        Close()
    end, 26)
    f.ignore:SetPoint("BOTTOMLEFT", 102, 12)
    f.mute = C.Button(ctx, f, "Mute all", 88, "secondary", function() S.Mute(true); Close() end, 26)
    f.mute:SetPoint("BOTTOMRIGHT", -16, 12)
    f:SetScript("OnHide", function()
        shown, more = nil, 0
        N.Finished(KIND)
    end)
    C.BindReveal(ctx, f)
    return f
end

local function SendNow()
    if not (shown and shown.fp) then return end
    local ok, why = S.Send(shown.fp)
    shown.problem = not ok and why or nil
    Paint()
end

function Paint()
    if not (card and card:IsShown() and shown) then return end
    local f = card
    if shown.entry then
        local r = shown.entry.report
        f.title:SetText("Error report received")
        f.feature:SetText(Short(shown.entry.from) .. " · " .. Plain(r.feature))
        f.body:SetText(Plain(r.note or "It's in your Support Center inbox."))
        f.primary:Hide(); f.ignore:Hide(); f.mute:Hide()
        return
    end
    local inc = S.Find(shown.fp)
    if not inc then return Close() end
    f.title:SetText("Something went wrong")
    local times = (inc.session or 1) > 1 and (" · " .. inc.session .. " times") or ""
    if more > 0 then times = times .. " · " .. more .. " more" end
    f.feature:SetText(Plain(inc.feature) .. times)
    local to = S.Recipient()
    local d = S.outgoing and S.outgoing.fp == shown.fp and S.outgoing or nil
    local body = shown.problem or (d and (d.reason or S.DeliveryText(d))) or R.Support.Report.Summary(inc)
    f.body:SetText(Plain(body))
    f.ignore:Show(); f.mute:Show(); f.primary:Show()
    local busy = d and (d.stage == "sending" or d.stage == "waiting")
    if not to then
        f.primary:SetLabel("Send report to…")
        f.primaryRun = function() local fp = shown.fp; Close(); S.Open(fp, "journal") end
    else
        f.primary:SetLabel(d and d.stage == "delivered" and "Delivered" or d and d.stage == "failed" and "Try again"
            or busy and "Sending…" or ("Send to " .. Short(to)))
        f.primaryRun = SendNow
    end
    f.primary:SetEnabled(not busy and not (d and d.stage == "delivered"))
    if d and d.stage == "delivered" and not shown.closing then
        shown.closing = true
        local p = shown
        C_Timer.After(4, function() if shown == p then Close() end end)
    end
end

N.Register(KIND, {
    label = "Support Center",
    show = function(payload)
        card = card or Build()
        shown, more = payload, 0
        Place(card)
        card:Show()      -- shown first: the client can draw text set on a hidden frame blank
        Paint()
        if S.Get("sound") and not payload.entry then S.PlaySound() end
        return true
    end,
    dismiss = Close,
    hold = function() return 90 end,
    ready = function() return S.Get("combat") == "show" or not (InCombatLockdown and InCombatLockdown()) end,
    bounds = function()
        local p = PLACES[S.Get("place")] or PLACES.topright
        local w, h = UIParent:GetWidth(), UIParent:GetHeight()
        local x, y = p[2], p[3]
        local l = p[1]:find("RIGHT") and (w + x - WIDTH) or (w - WIDTH) / 2 + x
        local t = p[1]:find("TOP") and (h + y) or (y + HEIGHT)
        return l, t - HEIGHT, l + WIDTH, t
    end,
})

S.OnChange(function(kind, inc)
    if kind == "new" then
        if not S.Get("notify") or S.muted or S.ignored[inc.fp] or inc.ownership ~= "ours" or inc.kind ~= "lua" then return end
        if card and card:IsShown() then more = more + 1; Paint() return end
        -- a frame later: the notice is never built inside the client's error handling
        C_Timer.After(0, function()
            N.Submit({ kind = KIND, id = inc.fp, payload = { fp = inc.fp }, ttl = 1800,
                valid = function() return S.Find(inc.fp) ~= nil and not S.muted and not S.ignored[inc.fp] end })
        end)
    elseif kind == "repeat" or kind == "delivery" or kind == "progress" or kind == "incidents" then
        if card and card:IsShown() then C_Timer.After(0, Paint) end
    end
end)

S.OnReport(function(entry)
    if not S.Get("notify") or S.muted then return end
    N.Submit({ kind = KIND, id = entry.from .. entry.report.id, payload = { entry = entry }, ttl = 1800 })
end)
