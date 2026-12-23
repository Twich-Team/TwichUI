-- TwichUI: one view of every share in progress or just finished, and the quiet invitation card.
--
-- The transfers themselves stay where they are (setup/Share.lua for setups, features and layout packages,
-- reminders/Share.lua for reminders). This reads them into one list with one vocabulary, keeps a short history
-- for this session only, and shows an incoming offer without a blocking popup. It sends nothing of its own.

local R = TwichUI
local SH = R.Share
local Hub = {}
R.Sharing = Hub

local HISTORY = 20
local history, seen = {}, setmetatable({}, { __mode = "k" })
local listeners = {}
function Hub:OnChange(fn) listeners[#listeners + 1] = fn end

local function Plain(s, max) return (tostring(s or ""):gsub("[%c|]", " "):sub(1, max or 60)) end

-- queued -> offered -> accepted -> transferring -> delivered -> done, or declined / failed / cancelled / unconfirmed
-- (unconfirmed: everything was handed to the game and no "done" came back, so it may or may not have arrived)
local OUT = { offered = "offered", packing = "accepted", sending = "transferring", delivered = "delivered", done = "done", declined = "declined", failed = "failed" }
local IN = { asking = "offered", waiting = "accepted", receiving = "transferring", unpacking = "transferring", checking = "transferring", done = "done", declined = "declined", failed = "failed" }
local FINAL = { done = true, declined = true, failed = true, cancelled = true, unconfirmed = true }
Hub.FINAL = FINAL

local function Out(o, label, kind)
    local stage = OUT[o.stage] or "failed"
    -- a late "done" wins over whatever was decided while waiting for it
    if stage ~= "done" then
        if o.code == "cancelled" then stage = "cancelled"
        elseif o.code == "no-confirmation" then stage = "unconfirmed"
        elseif o.code and o.code:find("^declined") then stage = "declined" end
    end
    local fraction
    if stage == "transferring" and (o.total or 0) > 0 then fraction = math.min(1, (o.sent or 0) / o.total)
    elseif stage == "delivered" or stage == "done" then fraction = 1 end
    return { role = "out", source = o, who = o.target, label = label, kind = kind, stage = stage, fraction = fraction, reason = o.reason }
end

local function In(sender, o, label, kind)
    local stage = IN[o.stage] or "failed"
    if o.code == "cancelled" then stage = "cancelled" end
    local fraction
    if stage == "transferring" and (o.expected or 0) > 0 then fraction = math.min(1, (o.got or 0) / o.expected)
    elseif stage == "done" then fraction = 1 end
    return { role = "in", source = o, sender = sender, who = sender, label = label, kind = kind, stage = stage, fraction = fraction, reason = o.reason }
end

local function Live()
    local list = {}
    if SH then
        local o = SH.outgoing
        if o then list[#list + 1] = Out(o, o.kind == "layout" and "Layout package" or Plain(o.label or "Your setup"), o.kind == "layout" and "layout" or "setup") end
        for sender, inc in pairs(SH.incoming) do
            local label = inc.kind == "layout" and "Layout package" or Plain(inc.offer and inc.offer.label or "Setup")
            list[#list + 1] = In(sender, inc, label, inc.kind == "layout" and "layout" or "setup")
        end
    end
    local RS = R.ReminderShare
    if RS then
        for _, o in ipairs(RS.out) do list[#list + 1] = Out(o, "Reminder · " .. Plain(o.name), "reminder") end
        for sender, inc in pairs(RS.inc) do list[#list + 1] = In(sender, inc, "Reminder · " .. Plain(inc.name), "reminder") end
    end
    return list
end

-- Finished transfers move into the history once; the history is never saved.
local function Record()
    for _, s in ipairs(Live()) do
        if FINAL[s.stage] and not seen[s.source] then
            seen[s.source] = s
            s.time = time()
            table.insert(history, 1, s)
            history[HISTORY + 1] = nil
        elseif FINAL[s.stage] and seen[s.source].stage ~= s.stage then
            -- the same transfer, settled differently later: correct its one entry
            local entry = seen[s.source]
            entry.stage, entry.fraction, entry.reason = s.stage, s.fraction, s.reason
        end
    end
end

-- Transfers still going (newest first is not meaningful: there is one setup send, and a few others).
function Hub.Active()
    local list = {}
    for _, s in ipairs(Live()) do
        if not FINAL[s.stage] then list[#list + 1] = s end
    end
    return list
end

function Hub.History() return history end

function Hub.Cancel(s)
    if not s then return end
    if s.kind == "reminder" then
        if s.role == "out" then R.ReminderShare.Cancel(s.source) end
    elseif s.role == "out" and SH.outgoing == s.source then
        SH:CancelSend()
    end
end

local queued
local function Changed()
    Record()
    for _, fn in ipairs(listeners) do pcall(fn) end
    if not queued and Hub.toast and Hub.toast:IsShown() then
        queued = true
        C_Timer.After(0.2, function()
            queued = false
            local inc = SH.incoming[Hub.toast.sender or ""]
            if not inc or inc.stage ~= "asking" then Hub.toast:Hide() end
        end)
    end
end
if SH then SH:OnChange(Changed) end
if R.ReminderShare then R.ReminderShare:OnChange(Changed) end

---------------------------------------------------------------------------
-- The invitation card. Closing it is not an answer: the offer stays in the Sharing inbox until it expires.
---------------------------------------------------------------------------
local function Build()
    local D, C = R.DesignTheme, R.DesignComponents
    local ctx = D.New(R.DesignAppearance and R.DesignAppearance.Overrides())
    local f = C.Floating(ctx, UIParent)
    f:SetSize(380, 112); f:SetPoint("TOP", 0, -150); f:SetFrameStrata("DIALOG"); f:EnableMouse(true)
    local icon = f:CreateTexture(nil, "ARTWORK"); icon:SetSize(40, 40); icon:SetPoint("TOPLEFT", 16, -16)
    icon:SetTexture(D.Utility("share", "brass", 64))
    f.title = C.Text(ctx, f, "controlLabel", ""); f.title:SetPoint("TOPLEFT", 66, -18); f.title:SetPoint("RIGHT", -40, 0); f.title:SetWordWrap(false); f.title:SetJustifyH("LEFT")
    f.what = C.Text(ctx, f, "supporting", ""); f.what:SetPoint("TOPLEFT", 66, -40); f.what:SetPoint("RIGHT", -16, 0); f.what:SetWordWrap(false); f.what:SetJustifyH("LEFT")
    local review = C.Button(ctx, f, "Review invitation", 170, "primary", function()
        f:Hide()
        if R.OpenSettings and R:OpenSettings("sharing") then
            local S = R.SettingsCenter
            if S and S.OpenSharing and f.sender then S.OpenSharing("invite", f.sender) end
        end
    end, 30)
    review:SetPoint("BOTTOMLEFT", 16, 14)
    local decline = C.Button(ctx, f, "Decline", 110, "secondary", function()
        local sender = f.sender
        f:Hide()
        if sender then SH:Respond(sender, false) end
    end, 30)
    decline:SetPoint("BOTTOMRIGHT", -16, 14)
    C.CloseButton(ctx, f, function() f:Hide() end, 24):SetPoint("TOPRIGHT", -8, -8)
    f:Hide()
    local function Sync() if R.Window then R.Window:UpdateToast() end end
    f:HookScript("OnShow", Sync); f:HookScript("OnHide", Sync)
    return f
end

function Hub.Invite(sender, offer)
    Hub.toast = Hub.toast or Build()
    local f = Hub.toast
    f.sender = sender
    f.title:SetText(Plain(SH.Short(sender), 40) .. " wants to share")
    f.what:SetText(offer.label and Plain(offer.label) or "Their TwichUI setup")
    f:Show()
end
