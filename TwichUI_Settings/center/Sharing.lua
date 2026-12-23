-- The Sharing Center: one place to send, receive and follow transfers, and the one composer every Share control
-- opens. Transport, review rules, apply and Undo belong to setup/*.lua and reminders/Share.lua; this page only
-- presents them. Nothing here applies a received setting without a confirmation.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local function Clean(v, max) return (tostring(v or ""):gsub("[%c]", " "):sub(1, max or 200):gsub("|", "||")) end
local function Plural(n, one) return n == 1 and ("1 " .. one) or (n .. " " .. one .. "s") end
local function Short(name) return Clean(R.Share.Short(name), 40) end
local function When(t) return t and date("%b %d, %H:%M", t) or "" end
local function On() return R:Enabled("setupSharing") end
local function Art(name) return R.DesignTheme.Root .. "Sharing\\" .. name .. ".tga" end

local function Line(parent, text, role, x, y, width, justify)
    local fs = U.Text(parent, text, role, x, y, width)
    fs:SetMaxLines(1)
    if justify then fs:SetJustifyH(justify) end
    return fs
end
local function Image(parent, path, x, y, w, h)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetPoint("TOPLEFT", x, -y); t:SetSize(w, h); t:SetTexture(path)
    return t
end

---------------------------------------------------------------------------
-- A character's own portrait when the game has one; the sharing glyph otherwise. Never a made-up face.
---------------------------------------------------------------------------
local function UnitFor(name)
    local SH = R.Share
    if name == "" then return nil end
    local units = { "target" }
    for i = 1, 4 do units[#units + 1] = "party" .. i end
    if IsInRaid() then for i = 1, 40 do units[#units + 1] = "raid" .. i end end
    for _, unit in ipairs(units) do
        if UnitExists(unit) and UnitIsPlayer(unit) and SH.SameName(GetUnitName(unit, true), name) then return unit end
    end
end
local function Portrait(texture, unit)
    if unit and SetPortraitTexture then
        texture:SetTexCoord(0, 1, 0, 1); SetPortraitTexture(texture, unit)
    else
        texture:SetTexture(R.DesignTheme.Utility("share", "brass", 64))
    end
end

-- Share from a feature or a rule: the same steps, with what is shared already chosen.
-- spec = { feature = a TwichUI settings group id } or { reminder = a saved reminder's id, name = its name }
local preset
function S.ShareDialog(spec)
    preset = spec
    S.OpenSharing("send")
end

-- The settings group a page can share, or nil: only what the sharing format carries and this client can read.
function S.ShareGroup(page)
    local TC = R.TwichConfig
    if not TC then return nil end
    for _, g in ipairs(TC.GroupList()) do
        if g.page == page and g.usable then return g.id end
    end
end

local pending, pendingFrom
-- view "invite" with the sender's name opens that invitation
function S.OpenSharing(view, from)
    pending, pendingFrom = view, from
    S.Open("sharing")
    local w = S.Workspace()
    if pending and w and w.ShowView then w:ShowView(pending) end
    pending, pendingFrom = nil, nil
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
-- Labelled sample rows for screenshots: no real names, and no button on them does anything.
local SAMPLE_INBOX = {
    { who = "Sample sender", what = "Raid setup (sample)", status = "Needs review", time = "Today", action = "Review" },
    { who = "Sample friend", what = "Reminder · Well fed (sample)", status = "Waiting for answer", time = "Today", action = "Accept" },
}
-- each tab shows what that tab would hold
local SAMPLES = {
    inbox = SAMPLE_INBOX,
    activity = {
        { who = "Sample friend", what = "Sample setup", status = "Receipt confirmed", time = "Today", icon = "SharingVerified-64", action = "View" },
        { who = "Sample sender", what = "Bar layout (sample)", status = "Failed", time = "Yesterday", icon = "SharingFailed-64", action = "View" },
        { who = "Sample friend", what = "Alert settings (sample)", status = "Sent, not confirmed", time = "Yesterday", icon = "SharingWarning-64", action = "View" },
        { who = "Sample sender", what = "Camping bar (sample)", status = "Cancelled", time = "Yesterday", icon = "SharingPackage-64", action = "View" },
    },
    saved = {
        { who = "Yours", what = "Saved addon settings · version 3 (sample)", status = "Saved on this account", time = "Today", action = "Send" },
        { who = "Sample friend", what = "Healer setup (sample)", status = "Received", time = "Yesterday", action = "Review" },
    },
    trusted = {
        { who = "Sample friend", what = "Their downloads start without asking", status = "Never applied alone", action = "Remove" },
    },
    compat = {
        { who = "Sample friend", what = "TwichUI (sample version)", status = "Up to date" },
        { who = "Sample sender", what = "Missing: a sample addon", status = "No TwichUI detected" },
        { who = "Recommended", what = "A sample addon", status = "Not listed", icon = "SharingPackage-64", action = "Add" },
    },
}
local SAMPLE_SESSION = { role = "out", who = "Sample friend", label = "Sample setup", stage = "transferring", fraction = .68, sample = true }

local COMPAT = { ok = "Up to date", ahead = "Newer than yours", behind = "Older than yours", old = "Too old to share with",
    none = "No TwichUI detected", waiting = "Asking…" }

local STAGE = {
    offered = { out = "Waiting for their answer", ["in"] = "Waiting for your answer" },
    accepted = { out = "Accepted · preparing", ["in"] = "Accepted · waiting for data" },
    transferring = { out = "Sending", ["in"] = "Receiving" },
    delivered = { out = "Sent · waiting for confirmation", ["in"] = "Received" },
    done = { out = "Received by them · not yet applied by you", ["in"] = "Received · not applied" },
    declined = { out = "Declined", ["in"] = "You declined" },
    failed = { out = "Did not finish", ["in"] = "Did not finish" },
    cancelled = { out = "Cancelled", ["in"] = "Cancelled" },
    unconfirmed = { out = "Sent, not confirmed", ["in"] = "Not confirmed" },
}
-- completed, failed, unconfirmed and stopped each carry their own mark
local OUTCOME = { done = "SharingVerified-64", failed = "SharingFailed-64", unconfirmed = "SharingWarning-64",
    declined = "SharingPackage-64", cancelled = "SharingPackage-64" }
STAGE.done.out = "Received by them"

S.Register("sharing", function(w)
    local ctx, width = w.ctx, w.width
    local SH, ST, TC, ES = R.Share, R.Setups, R.TwichConfig, R.Ellesmere
    local view, tab, scroll = "home", "inbox", 0
    local focusSession, notice
    local sending, Start, receiving, Invitation, Received   -- the guided steps, built with their views below
    local Show, Refresh
    local views = {}
    local function View(key)
        local f = C.Frame(ctx, "Frame", w)
        U.Place(f, w, 0, 0, width, 800)
        views[key] = f
        return f
    end
    local function Back(parent)
        return U.Button(parent, "‹ Sharing", width - 120, 0, 120, function() Show("home") end, "secondary", 30)
    end
    local function Heading(parent, title, sub)
        local t = Line(parent, title, "title", 0, 0, width - 140)
        local s = Line(parent, sub, "note", 0, 34, width - 140)
        return t, s
    end
    local function Confirm(text, action, accept)
        U.Confirm(w, text, action, { title = "Please confirm", accept = accept or "Apply" })
    end
    local function Combat()
        if InCombatLockdown() then notice = "Finish combat first; settings are not applied during a fight."; Refresh(); return true end
    end

    -----------------------------------------------------------------------
    -- Home
    -----------------------------------------------------------------------
    local home = View("home")
    Line(home, "Sharing", "title", 0, 0, 260)
    Line(home, "Send and receive TwichUI setups.", "note", 0, 34, 320)
    local on = U.Field(home, "setupSharing", width - 560, 6, 270)
    local accepts = U.Field(home, "acceptSetups", width - 270, 6, 270)

    local cardW = math.floor((width - 16) / 2)
    local cardH = math.floor(cardW / 2)
    cardH = math.min(cardH, 214)
    local heroes = {}
    local function Hero(x, art, title, text, label, variant, click)
        local card = S.CardFrame(home, x, 66, cardW, cardH)
        heroes[#heroes + 1] = card
        card:SetArtPath(Art(art))
        local tx = math.floor(cardW * .54)
        -- a plain ground under the words, so the card keeps its edge where the art fades into the page
        local ground = C.Fill(ctx, card, "panelBackground", .55, "BORDER")
        ground:ClearAllPoints(); ground:SetPoint("TOPLEFT", tx - 14, -2); ground:SetPoint("BOTTOMRIGHT", -2, 2)
        Line(card, title, "heading", tx, 34, cardW - tx - 12)
        local body = U.Text(card, text, "note", tx, 62, cardW - tx - 14)
        body:SetMaxLines(3)
        return U.Button(card, label, tx, cardH - 56, cardW - tx - 16, click, variant, 34)
    end
    local shareSetup = Hero(0, "ShareSetup-1024", "Share a setup", "Your TwichUI settings, with the profiles and layout you choose.", "Share my setup", "primary", function() Start() end)
    Hero(cardW + 16, "ShareFeature-1024", "Share a feature", "One part of your setup, such as a bar or an alert.", "Choose a feature", "secondary", function() Start(); sending.ReviewStep("features") end)

    -- the large invitations greet on the Inbox; the other tabs keep the same two actions small
    local compact = {
        U.Button(home, "Share my setup", 0, 66, 220, function() Start() end, "primary", 32),
        U.Button(home, "Share a feature", 232, 66, 220, function() Start(); sending.ReviewStep("features") end, "secondary", 32),
    }
    local top, small = 66 + cardH + 16, 66 + 44
    local TABS = { { value = "inbox", label = "Inbox" }, { value = "saved", label = "Saved setups" }, { value = "activity", label = "Activity" },
        { value = "trusted", label = "Trusted players" }, { value = "compat", label = "Compatibility" }, { value = "preferences", label = "Preferences" } }
    local tabs = C.Tabs(ctx, home, width, TABS, "inbox", function(value) tab, scroll, notice = value, 0, nil; Refresh() end)
    U.Place(tabs, home, 0, top)

    -- the one thing to do on a tab, above its list
    local barRun
    local barButton = U.Button(home, "", 0, top + 40, 260, function() if barRun and not S.reviewPrivacy then barRun() end end, "secondary", 30)
    local barNote = Line(home, "", "note", 274, top + 48, width - 274)
    -- the activity list needs to say what its columns are
    local heads = {
        Line(home, "Player", "note", 48, small + 52, 170), Line(home, "Sent", "note", 228, small + 52, 200),
        Line(home, "Outcome", "note", width - 384, small + 52, 160), Line(home, "When", "note", width - 220, small + 52, 100, "RIGHT"),
    }
    local ROWS = math.max(3, math.floor((800 - small - 90) / 52))
    local fits
    local rows = {}
    local list = C.Frame(ctx, "Frame", home)
    U.Place(list, home, 0, top + 80, width, ROWS * 52)
    for i = 1, ROWS do
        local row = U.Panel(list, 0, (i - 1) * 52, width, 48)
        row.icon = Image(row, "", 12, 12, 24, 24)
        row.who = Line(row, "", "body", 48, 16, 170)
        row.what = Line(row, "", "body", 228, 16, width - 228 - 390)
        row.status = Line(row, "", "note", width - 384, 16, 160)
        row.time = Line(row, "", "note", width - 220, 16, 100, "RIGHT")
        row.button = U.Button(row, "", width - 112, 8, 102, function() if row.run then row.run() end end, "secondary", 32)
        rows[i] = row
    end
    local empty = U.Text(list, "", "note", 14, 18, width - 28)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) scroll = math.max(0, scroll - delta); Refresh() end)

    local way = U.Panel(home, 0, top + 40, width, 180)
    local transport = U.Field(way, "shareTransport", 14, 14, width - 28)
    local transportHelp = U.Text(way, "", "note", 14, 62, width - 28)
    transportHelp:SetMaxLines(3)
    local groupCheck = U.Field(way, "groupCheck", 14, 126, width - 28)

    local function Offers()
        local out = {}
        for sender, inc in pairs(SH.incoming) do
            if inc.stage == "asking" then
                out[#out + 1] = { who = Short(sender), what = Clean(inc.offer and inc.offer.label or inc.kind == "layout" and "Layout package" or "TwichUI setup", 60),
                    status = "Waiting for you", icon = "SharingReceive-64", action = "Answer",
                    run = function() Invitation(sender) end }
            end
        end
        local RS = R.ReminderShare
        for sender, inc in pairs(RS and RS.inc or {}) do
            if inc.stage == "asking" then
                out[#out + 1] = { who = Short(sender), what = "Reminder · " .. Clean(inc.name, 60), status = "Waiting for you", icon = "SharingReceive-64", action = "Accept",
                    run = function() RS.Respond(sender, true); Refresh() end,
                    alt = function() RS.Respond(sender, false); Refresh() end }
            end
        end
        return out
    end
    local function Entries()
        if S.reviewPrivacy then return SAMPLES[tab] or {} end
        local out = {}
        if tab == "inbox" then
            out = Offers()
            for _, src in ipairs(ST.Sources()) do
                out[#out + 1] = { who = Clean(src.from, 40), what = Clean(src.pack.label or "TwichUI setup", 60), status = "Needs review",
                    time = When(src.pack.received or src.pack.created), icon = "SharingReceive-64", action = "Review",
                    run = function() Received(src.key) end }
            end
        elseif tab == "activity" then
            local function Add(s)
                local stage = STAGE[s.stage] and STAGE[s.stage][s.role] or s.stage
                out[#out + 1] = { who = Short(s.who), what = Clean(s.label, 60), status = stage, time = When(s.time),
                    icon = OUTCOME[s.stage] or (s.role == "in" and "SharingReceive-64" or "SharingSend-64"),
                    action = "View", run = function() focusSession = s; Show("transfer") end }
            end
            for _, s in ipairs(R.Sharing.Active()) do Add(s) end
            for _, s in ipairs(R.Sharing.History()) do Add(s) end
        elseif tab == "trusted" then
            local names = {}
            for name in pairs(ST.db and ST.db.trusted or {}) do names[#names + 1] = name end
            table.sort(names)
            for _, name in ipairs(names) do
                out[#out + 1] = { who = Short(name), what = "Their downloads start without asking", status = "Never applied alone", action = "Remove",
                    run = function() ST.db.trusted[name] = nil; Refresh() end }
            end
        elseif tab == "compat" then
            local G = R.Group
            if G and R:Enabled("groupCheck") then
                for _, row in ipairs(G:CheckRows()) do
                    local missing = row.missing and #row.missing > 0 and Clean(table.concat(row.missing, ", "), 80)
                    out[#out + 1] = { who = Clean(row.short, 30), what = missing and ("Missing: " .. missing) or (row.version and ("TwichUI " .. Clean(row.version, 12)) or ""),
                        status = COMPAT[row.state] or "" }
                end
            end
            for _, addon in ipairs(ST.InstalledAddons()) do
                local listed = ST:IsRecommended(addon)
                out[#out + 1] = { who = "Recommended", what = Clean(addon.title, 60), status = listed and "In your setup" or "Not listed",
                    icon = listed and "SharingVerified-64" or "SharingPackage-64", action = listed and "Remove" or "Add",
                    run = function()
                        ST:SetRecommended(addon.key, not listed)
                        if ST.Mine() then ST:UpdateSavedAddonList() end
                        Refresh()
                    end }
            end
        else
            local mine = ST.Mine()
            if mine then
                out[#out + 1] = { who = "Yours", what = "Saved addon settings · version " .. (mine.version or 1), status = "Saved on this account",
                    time = When(mine.created), action = "Send", run = function() Start() end }
            end
            for _, src in ipairs(ST.Sources()) do
                out[#out + 1] = { who = Clean(src.from, 40), what = Clean(src.pack.label or "TwichUI setup", 60), status = "Received",
                    time = When(src.pack.received or src.pack.created), action = "Review", run = function() Received(src.key) end }
            end
        end
        return out
    end
    local function SaveSetup()
        local mine = ST.Mine()
        ST:SaveMine(mine == nil or mine.editMode ~= nil)
        notice = ST.euiError and ("Saved, without the EllesmereUI profile: " .. Clean(ST.euiError, 120)) or "Saved your current setup."
        Refresh()
    end
    local function CheckParty()
        local G = R.Group
        if not R:Enabled("groupCheck") then R:SetEnabled("groupCheck", true, true); G:SayHello()
        elseif IsInGroup() then G:RunCheck(true)
        else notice = "Join a group to check who can receive." end
        Refresh()
    end
    local function PaintBar()
        local text
        barRun = nil
        if tab == "saved" then text, barRun = "Save my current setup", SaveSetup
        elseif tab == "compat" and R.Group then
            text, barRun = R:Enabled("groupCheck") and "Check my group" or "Turn on group check", CheckParty
        end
        barButton:SetShown(barRun ~= nil)
        if barRun then barButton:SetLabel(text); barButton:SetEnabled(not S.reviewPrivacy) end
        for _, head in ipairs(heads) do head:SetShown(tab == "activity") end
        barNote:SetShown(tab ~= "preferences")
        barNote:SetText(notice or tab == "trusted" and "Applying what they send is always your choice."
            or tab == "saved" and (ST:CanSave() and "Addon settings were read this session." or "Scan from Share my setup to refresh addon settings.")
            or tab == "compat" and "Who in your group runs TwichUI, and the addons your setup recommends." or "")
    end
    local function PaintHome()
        tabs:SetValue(tab)
        -- every row of the inbox is counted: waiting invitations and downloads not yet reviewed
        local offers = S.reviewPrivacy and #(SAMPLES.inbox or {}) or #Offers() + #ST.Sources()
        tabs.buttons[1].label:SetText(offers > 0 and ("Inbox (%d)"):format(offers) or "Inbox")
        shareSetup:SetEnabled(On())
        PaintBar()
        local y = tab == "inbox" and top or small
        for _, card in ipairs(heroes) do card:SetShown(tab == "inbox") end
        for _, button in ipairs(compact) do button:SetShown(tab ~= "inbox"); button:SetEnabled(On()) end
        fits = math.max(3, math.floor((800 - y - 90) / 52))
        U.Place(tabs, home, 0, y); U.Place(barButton, home, 0, y + 40, 260, 30); U.Place(barNote, home, 274, y + 48, width - 274)
        U.Place(list, home, 0, y + 80, width, fits * 52); U.Place(way, home, 0, y + 40, width, 180)
        local prefs = tab == "preferences"
        way:SetShown(prefs); list:SetShown(not prefs)
        if prefs then transportHelp:SetText(Clean(SH.TRANSPORT_HELP[SH.Transport()], 300)) end
        local entries = not prefs and Entries() or {}
        scroll = math.min(scroll, math.max(0, #entries - fits))
        for i, row in ipairs(rows) do
            local e = i <= fits and entries[scroll + i] or nil
            row:SetShown(e ~= nil)
            if e then
                row.icon:SetTexture(Art(e.icon or "SharingSend-64"))
                row.who:SetText(e.who); row.what:SetText(e.what); row.status:SetText(e.status); row.time:SetText(e.time or "")
                row.button:SetShown(e.action ~= nil); row.button:SetLabel(e.action or ""); row.run = e.run
                row.button:SetEnabled(not S.reviewPrivacy)
            end
        end
        empty:SetShown(#entries == 0)
        empty:SetText(not On() and "Sharing is turned off. Turn it on above to send or receive."
            or tab == "inbox" and "Nothing waiting. When a friend shares with you, it appears here."
            or tab == "activity" and "No transfers since you logged in."
            or tab == "trusted" and "Nobody yet. Accept a download with \"Always download from this person\" to add someone."
            or "Nothing saved or received yet.")
    end

    -----------------------------------------------------------------------
    -- Send: guided steps (center/SharingSend.lua)
    -----------------------------------------------------------------------
    local send = View("send")
    sending = S.SharingSend(ctx, send, width, {
        done = function(where)
            focusSession = nil
            if where == "activity" then tab, scroll = "activity", 0; Show("home") else Show("transfer") end
        end,
        leave = function() Show("home") end,
    })
    Start = function(spec)
        sending.Start(spec)
        Show("send")
    end

    -----------------------------------------------------------------------
    -- Receive: guided steps (center/SharingReceive.lua)
    -----------------------------------------------------------------------
    local receiveView = View("receive")
    receiving = S.SharingReceive(ctx, receiveView, width, { leave = function() Show("home") end })
    Invitation = function(from) receiving.Invite(from); Show("receive") end
    Received = function(key) receiving.Open(key); Show("receive") end

    -----------------------------------------------------------------------
    -- One transfer
    -----------------------------------------------------------------------
    local transfer = View("transfer")
    local transferTitle, transferSub = Heading(transfer, "Transfer", "You can close this; the transfer carries on.")
    local stepBar = C.Frame(ctx, "Frame", transfer)
    U.Place(stepBar, transfer, 0, 0, width - 130, 50)
    local paintSteps = S.StepIndicator(ctx, stepBar, 0, width - 130, S.SharingSteps)
    Back(transfer)
    local board = U.Panel(transfer, 0, 66, width, 460)
    local half = math.floor(width / 2)
    local meFace = Image(board, "", half - 230, 24, 64, 64)
    local meName = Line(board, "", "heading", half - 340, 96, 280, "CENTER")
    local themFace = Image(board, "", half + 166, 24, 64, 64)
    local themName = Line(board, "", "heading", half + 58, 96, 280, "CENTER")
    local arrow = Image(board, Art("SharingSend-64"), half - 20, 36, 40, 40)
    local headline = Line(board, "", "title", 14, 136, width - 28, "CENTER")
    local bar, fill = C.Progress(ctx, board, width - 160, 22, { ctx:Color("accentText") }, 0, false)
    U.Place(bar, board, 80, 184)
    local percent = Line(board, "", "note", 14, 212, width - 28, "CENTER")
    local steps = {}
    for i = 1, 3 do
        steps[i] = { icon = Image(board, "", half - 140, 238 + (i - 1) * 30, 22, 22), text = Line(board, "", "body", half - 108, 241 + (i - 1) * 30, 300) }
    end
    local why = U.Text(board, "", "note", 40, 336, width - 80)
    why:SetJustifyH("CENTER"); why:SetMaxLines(4)
    local current, reviewKey
    local background = U.Button(board, "Run in background", half - 200, 410, 190, function() S.Close() end, "primary", 34)
    local cancel = U.Button(board, "Cancel transfer", half + 10, 410, 190, function()
        if not S.reviewPrivacy and current then R.Sharing.Cancel(current); Refresh() end
    end, "secondary", 34)
    -- what can be done once a transfer has ended
    local again = U.Button(board, "Send again…", half - 200, 410, 190, function()
        sending.Again(); Show("send")
    end, "primary", 34)
    local options = U.Button(board, "Sending options", half + 10, 410, 190, function()
        tab, scroll = "preferences", 0; Show("home")
    end, "secondary", 34)
    local review = U.Button(board, "Review what arrived", half - 110, 410, 220, function()
        if reviewKey and not S.reviewPrivacy then Received(reviewKey) end
    end, "primary", 34)
    -- the stored copy of a finished download, if there is still one
    local function StoredKey(s)
        if s.role ~= "in" or s.stage ~= "done" or s.kind ~= "setup" or not s.sender then return end
        local scope = s.source.offer and type(s.source.offer.scope) == "string" and s.source.offer.scope
        local key = "recv:" .. s.sender .. (scope and ("#" .. scope) or "")
        if not ST.SourcePack(key) then key = "recv:" .. s.sender end
        return ST.SourcePack(key) and key or nil
    end

    local function PickSession()
        if S.reviewPrivacy then return SAMPLE_SESSION end
        local active = R.Sharing.Active()
        if focusSession then
            for _, s in ipairs(active) do if s.source == focusSession.source then return s end end
            for _, s in ipairs(R.Sharing.History()) do if s.source == focusSession.source then return s end end
        end
        for _, s in ipairs(active) do if s.stage ~= "offered" or s.role == "out" then return s end end
        return active[1] or R.Sharing.History()[1]
    end
    local function PaintTransfer()
        current = PickSession()
        if not current then Show("home") return end
        local s, out = current, current.role == "out"
        local stepped = out and s.kind ~= "layout"
        stepBar:SetShown(stepped); transferTitle:SetShown(not stepped); transferSub:SetShown(not stepped)
        if stepped then paintSteps(s.stage == "done" and 6 or 5) end
        focusSession = not s.sample and s or nil
        local them = s.sample and s.who or Short(s.who)
        Portrait(meFace, "player"); meName:SetText(S.reviewPrivacy and "You" or Clean(UnitName("player"), 30))
        Portrait(themFace, not s.sample and UnitFor(s.who) or nil); themName:SetText(them)
        arrow:SetTexture(Art(out and "SharingSend-64" or "SharingReceive-64"))
        local stage = STAGE[s.stage] and STAGE[s.stage][s.role] or s.stage
        headline:SetText(s.stage == "done" and (out and ("Received by " .. them) or "Transfer complete")
            or s.stage == "unconfirmed" and ("Sent, but " .. them .. " hasn't confirmed it")
            or s.stage == "transferring" and (out and "Sending to " or "Receiving from ") .. them or stage)
        local fraction = s.fraction
        bar:SetShown(s.stage == "transferring" or s.stage == "delivered")
        if fraction then fill:SetValue(fraction * 100) end
        percent:SetText(s.stage == "transferring" and (fraction and ("%d%% %s"):format(fraction * 100, out and "handed to the game" or "received") or "Working…")
            or Clean(s.label, 60))
        local order = { offered = 1, accepted = 2, transferring = 2, delivered = 3, unconfirmed = 3, done = 4 }
        local at = order[s.stage]
        local waiting = s.stage == "offered"
        local labels = out and { waiting and "Invitation sent" or "Invitation accepted", "Sending", "Confirmed received" }
            or { waiting and "Invitation received" or "You accepted", "Receiving", "Checked and stored" }
        if s.stage == "unconfirmed" then labels[2], labels[3] = "Handed to the game", "Not confirmed" end
        for i, step in ipairs(steps) do
            step.icon:SetShown(at ~= nil); step.text:SetShown(at ~= nil)
            if at then
                local passed = at > i
                step.icon:SetTexture(Art(passed and "SharingVerified-64" or s.stage == "unconfirmed" and at == i and "SharingWarning-64"
                    or at == i and "SharingRetry-64" or "SharingPackage-64"))
                step.icon:SetAlpha((passed or at == i) and 1 or .3)
                step.text:SetText(labels[i]); step.text:SetAlpha((passed or at == i) and 1 or .5)
            end
        end
        why:SetText(Clean(s.reason or s.stage == "done" and (out and "They choose what to apply, if anything." or "Nothing is applied yet. Review it from your inbox.")
            or out and (s.stage == "transferring" or s.stage == "delivered") and "Cancelling stops the rest from being sent. What has already gone can't be called back." or "", 600))
        local live = not R.Sharing.FINAL[s.stage]
        background:SetShown(live)
        cancel:SetShown(live and out); cancel:SetEnabled(not s.sample)
        local retry = not live and out and s.kind == "setup" and s.stage ~= "done"
        local routed = not live and out and (s.stage == "failed" or s.stage == "unconfirmed")
        again:SetShown(retry); options:SetShown(routed); again:SetEnabled(not s.sample); options:SetEnabled(not s.sample)
        U.Place(again, board, retry and routed and half - 200 or half - 95, 410, 190, 34)
        U.Place(options, board, retry and routed and half + 10 or half - 95, 410, 190, 34)
        reviewKey = not s.sample and StoredKey(s) or nil
        review:SetShown(reviewKey ~= nil)
    end

    local paint = {
        home = PaintHome, send = function() sending.Paint() end, receive = function() receiving.Paint() end, transfer = PaintTransfer,
    }
    Refresh = function()
        for key, frame in pairs(views) do frame:SetShown(key == view) end
        paint[view]()
        if S.reviewPrivacy then
            for _, field in ipairs({ on, accepts, transport, groupCheck }) do
                if field then field.control:SetEnabled(false) end
            end
        end
    end
    Show = function(key)
        if key ~= view then notice = nil end
        view = key
        Refresh()
    end
    function w:ShowView(key)
        pending = nil
        if key == "invite" then Invitation(pendingFrom)
        elseif key == "send" then local spec = preset; preset = nil; Start(spec)
        elseif key == "activity" then tab, scroll = "activity", 0; Show("home")
        elseif key == "transfer" then focusSession = nil; Show("transfer")
        elseif views[key] then Show(key) end
    end

    local queued
    local function Later()
        if queued or not w:IsVisible() or S.reviewPrivacy then return end
        queued = true
        C_Timer.After(0.25, function()
            queued = false
            if w:IsVisible() and not S.reviewPrivacy then Refresh() end
        end)
    end
    R.Sharing:OnChange(Later)
    if R.Switches and R.Switches.OnChange then R.Switches.OnChange(function(key)
        if (key == "setupSharing" or key == "acceptSetups") and w:IsVisible() then Refresh() end
    end) end
    U.OnRefresh(w, Refresh)
    -- the floating progress notice steps aside while this page is up, and returns when it closes
    local function Sync() C_Timer.After(0, function() if R.Window then R.Window:UpdateToast() end end) end
    w:HookScript("OnShow", Sync); w:HookScript("OnHide", Sync)

    -- search results for the older option rows land on the view that now does the job
    local rowView = { shareTransport = "preferences", groupCheck = "preferences", setupSharing = "home", acceptSetups = "home" }
    for _, row in ipairs(K.pages.sharing and K.pages.sharing.rows or {}) do
        if row.kind ~= "toggle" and row.kind ~= "checkbox" then rowView[row.id] = rowView[row.id] or "home" end
        w.focus[row.id] = w.focus[row.id] or shareSetup
    end
    w.focus["sharing:configuration-sharing"] = shareSetup
    w.focus.shareTransport, w.focus.groupCheck = transport and transport.control, groupCheck and groupCheck.control
    w.selectRow = function(id)
        if rowView[id] == "preferences" then tab, scroll = "preferences", 0 end
        Show("home")
    end
    w.hasWorkspace = true

    w.review = w.review or {}
    w.review.home = function() tab = "inbox"; Show("home") end
    w.review.activity = function() w:ShowView("activity") end
    w.review.saved = function() tab, scroll = "saved", 0; Show("home") end
    for _, step in ipairs({ "invite", "contents", "download", "choose", "apply", "done" }) do
        w.review["receive-" .. step] = function() Show("receive"); receiving.ReviewStep(step) end
    end
    for _, step in ipairs({ "what", "contents", "features", "who", "review" }) do
        w.review["send-" .. step] = function() Show("send"); sending.ReviewStep(step) end
    end
    w.review.transfer = function() Show("transfer") end
    for _, name in ipairs({ "trusted", "compat", "preferences" }) do
        w.review[name] = function() tab, scroll = name, 0; Show("home") end
    end
    local done = ST.db and ST.db.receiveDone
    if done then
        ST.db.receiveDone = nil
        receiving.Done(done); Show("receive")
    elseif R.SharingResume then
        R.SharingResume = nil
        sending.Resume(); Show("send")
    elseif pending then w:ShowView(pending)
    else Show("home") end
    w:SetHeight(800)
end)
