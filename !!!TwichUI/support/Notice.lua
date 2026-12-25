-- TwichUI Support Center: the compact notice for a new error, and for a report a friend sent. It takes no
-- keyboard focus, dims nothing and never needs an answer. R.Notify decides when it may show.

local R = TwichUI
local S, SH, N = R.Support, R.Share, R.Notify
local KIND = "support"
local WIDTH, HEIGHT = 408, 196
local PLACES = {
    topright = { "TOPRIGHT", -24, -260 },
    top = { "TOP", 0, -150 },
    bottomright = { "BOTTOMRIGHT", -24, 240 },
}

local card, shown, more = nil, nil, 0

local Build
local function Short(name) return (SH.Short(name):gsub("|", "||")) end
local function Plain(text) return (tostring(text or ""):gsub("|", "||")) end

function S.PlaySound(name)
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    local path = LSM and LSM:Fetch("sound", name or S.Get("soundName"), true)
    if path and PlaySoundFile then PlaySoundFile(path, "SFX") end
end

-- Where its centre is (from the screen's centre): the spot it was moved to, else the chosen preset.
local function Center(preset)
    local at = S.Get("at")
    if not preset and type(at) == "table" and tonumber(at.x) and tonumber(at.y) then return at.x, at.y end
    local p = PLACES[S.Get("place")] or PLACES.top
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local x, y = p[2], p[3]
    x = p[1]:find("RIGHT") and (w / 2 + x - WIDTH / 2) or x
    y = p[1]:find("TOP") and (h / 2 + y - HEIGHT / 2) or (-h / 2 + y + HEIGHT / 2)
    return x, y
end

local function Place(frame)
    local x, y = Center()
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
end

-- Movable in Unlock Mode, which loads after this file.
R:On("PLAYER_LOGIN", function()
    local U = R.Unlock
    if not (U and U.Register) or U.Get("twichui.supportNotice") then return end
    U.Register({
        id = "twichui.supportNotice", passing = true, name = "Error notice", category = "General", icon = "troubleshooting", page = "support",
        enabled = function() return S.Get("notify") end,
        position = function() return Center() end,
        setPosition = function(x, y)
            S.Set("at", { x = x, y = y })
            if card and card:IsShown() then Place(card) end
        end,
        default = function() return Center(true) end,
        size = function() return WIDTH, HEIGHT end,
        preview = function(host)
            local f = Build(host)
            f:SetScript("OnHide", nil)   -- a still copy: hiding it says nothing to the notice queue
            f:SetPoint("TOPLEFT")
            f:Show()
            f.title:SetText("Something went wrong")
            f.feature:SetText("A sample feature")
            f.body:SetText("A made-up error, to show where the notice appears.")
            f.primary:SetLabel("Send report to…")
            return { Update = function() return WIDTH, HEIGHT end }
        end,
    })
end)

local function Close()
    if card then card:Hide() end
end

local Paint

function Build(parent, name)
    local C, Q = R.DesignComponents, R.QuietForged
    local f = CreateFrame("Frame", name, parent)
    f:SetSize(WIDTH, HEIGHT)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:Hide()
    local ctx = Q.Context(f)
    f.ctx = ctx
    R.QuietForged.Window(f)   -- the window material with the aged brass frame and corners
    local art = f:CreateTexture(nil, "ARTWORK")
    R.Icons.Apply(art, "troubleshooting", 40)
    art:SetSize(40, 40); art:SetPoint("TOPLEFT", 24, -24)
    local mark = C.StatusIcon(ctx, f, "warning", 16)
    mark:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT", 5, -4)
    local function Line(role, y, color)
        local t = C.Text(ctx, f, role, "", color)
        t:SetPoint("TOPLEFT", 76, -y); t:SetPoint("TOPRIGHT", -52, -y)
        t:SetJustifyH("LEFT"); t:SetWordWrap(false)
        return t
    end
    f.title = Line("sectionTitle", 22)
    f.feature = Line("controlLabel", 46, "accentText")
    f.body = Line("supporting", 68, "supportText")
    f.body:SetWordWrap(true); f.body:SetMaxLines(2)
    local close = C.CloseButton(ctx, f, Close, 28)
    close:SetPoint("TOPRIGHT", -18, -18)
    f.primary = C.Button(ctx, f, "Send", 184, "primary", function() if f.primaryRun then f.primaryRun() end end, 30)
    f.primary:SetPoint("BOTTOMLEFT", 22, 52)
    f.details = C.Button(ctx, f, "View details", 144, "secondary", function()
        local p = shown
        Close()
        if p then S.Open(p.fp, p.entry and "received" or "journal") end
    end, 30)
    f.details:SetPoint("BOTTOMRIGHT", -22, 52)
    -- the quiet actions: the borderless button, so they don't compete with the two above
    f.dismiss = C.Button(ctx, f, "Dismiss", 88, "nav", Close, 26)
    f.dismiss:SetPoint("BOTTOMLEFT", 18, 20)
    f.ignore = C.Button(ctx, f, "Ignore this session", 184, "nav", function()
        if shown and shown.fp then S.Ignore(shown.fp) end
        Close()
    end, 26)
    f.ignore:SetPoint("LEFT", f.dismiss, "RIGHT", 4, 0)
    f.mute = C.Button(ctx, f, "Mute all", 92, "nav", function() S.Mute(true); Close() end, 26)
    f.mute:SetPoint("BOTTOMRIGHT", -18, 20)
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
        -- with nothing to send or ignore, the two that are left sit in a row
        f.details:ClearAllPoints(); f.details:SetPoint("BOTTOMLEFT", 22, 34)
        f.dismiss:ClearAllPoints(); f.dismiss:SetPoint("LEFT", f.details, "RIGHT", 8, 0)
        return
    end
    local inc = S.Find(shown.fp)
    if not inc then return Close() end
    f.details:ClearAllPoints(); f.details:SetPoint("BOTTOMRIGHT", -22, 52)
    f.dismiss:ClearAllPoints(); f.dismiss:SetPoint("BOTTOMLEFT", 18, 20)
    f.title:SetText(inc.ownership == "other" and (Plain(inc.feature) .. " had an error") or "Something went wrong")
    local times = (inc.session or 1) > 1 and (" · " .. inc.session .. " times") or ""
    if more > 0 then times = times .. " · " .. more .. " more" end
    f.feature:SetText((inc.ownership == "other" and "Another addon, not TwichUI" or Plain(inc.feature)) .. times)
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
        local ok, err = pcall(function()
            card = card or Build(UIParent, "TwichUISupportNotice")
            shown, more = payload, 0
            Place(card)
            card:Show()      -- shown first: the client can draw text set on a hidden frame blank
            Paint()
        end)
        if not ok then
            S.noticeFailed = true
            S.ShowGameErrors()
            error(err, 0)
        end
        if S.Get("sound") and not payload.entry then S.PlaySound() end
        return true
    end,
    dismiss = Close,
    hold = function() return 90 end,
    ready = function() return S.NoticeReady(InCombatLockdown and InCombatLockdown()) end,
    bounds = function()
        local x, y = Center()
        local l, b = UIParent:GetWidth() / 2 + x - WIDTH / 2, UIParent:GetHeight() / 2 + y - HEIGHT / 2
        return l, b, l + WIDTH, b + HEIGHT
    end,
})

S.OnChange(function(kind, inc)
    if kind == "new" then
        if not S.ShouldNotify(inc) then return end
        if card and card:IsShown() then more = more + 1; Paint() return end
        -- a frame later: the notice is never built inside the client's error handling
        C_Timer.After(0, function()
            local ok, why = N.Submit({ kind = KIND, id = inc.fp, payload = { fp = inc.fp }, ttl = 1800,
                valid = function() return S.Find(inc.fp) ~= nil and not S.muted and not S.ignored[inc.fp] end })
            if ok == false and why ~= "duplicate" then S.ShowGameErrors() end
        end)
    elseif kind == "repeat" or kind == "delivery" or kind == "progress" or kind == "incidents" then
        if card and card:IsShown() then C_Timer.After(0, Paint) end
    end
end)

S.OnReport(function(entry)
    if not S.Get("notify") or S.muted then return end
    N.Submit({ kind = KIND, id = entry.from .. entry.report.id, payload = { entry = entry }, ttl = 1800 })
end)

S.notice = true   -- the game's error window may now stay closed for our own errors (support/Capture.lua)
