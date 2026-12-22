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

local pending
function S.OpenSharing(view)
    pending = view
    S.Open("sharing")
    local w = S.Workspace()
    if w and w.ShowView then w:ShowView(view) end
    pending = nil
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
-- Labelled sample rows for screenshots: no real names, and no button on them does anything.
local SAMPLE_INBOX = {
    { who = "Sample sender", what = "Raid setup (sample)", status = "Needs review", time = "Today", action = "Review" },
    { who = "Sample friend", what = "Reminder · Well fed (sample)", status = "Waiting for answer", time = "Today", action = "Accept" },
}
local SAMPLE_SESSION = { role = "out", who = "Sample friend", label = "Sample setup", stage = "transferring", fraction = .68, sample = true }

local STAGE = {
    offered = { out = "Waiting for their answer", ["in"] = "Waiting for your answer" },
    accepted = { out = "Accepted · preparing", ["in"] = "Accepted · waiting for data" },
    transferring = { out = "Sending", ["in"] = "Receiving" },
    delivered = { out = "Sent · waiting for confirmation", ["in"] = "Received" },
    done = { out = "Received by them · not yet applied by you", ["in"] = "Received · not applied" },
    declined = { out = "Declined", ["in"] = "You declined" },
    failed = { out = "Did not finish", ["in"] = "Did not finish" },
    cancelled = { out = "Cancelled", ["in"] = "Cancelled" },
}
STAGE.done.out = "Received by them"

S.Register("sharing", function(w)
    local ctx, width = w.ctx, w.width
    local SH, ST, TC, ES = R.Share, R.Setups, R.TwichConfig, R.Ellesmere
    local view, tab, scroll = "home", "inbox", 0
    local reviewKey, focusSession, notice
    local sending, Start   -- the guided send steps, built with their view below
    local Show, Refresh
    local views = {}
    local function View(key)
        local f = C.Frame(ctx, "Frame", w)
        U.Place(f, w, 0, 0, width, 660)
        views[key] = f
        return f
    end
    local function Back(parent)
        return U.Button(parent, "‹ Sharing", width - 120, 0, 120, function() Show("home") end, "secondary", 30)
    end
    local function Heading(parent, title, sub)
        local t = Line(parent, title, "title", 0, 0, width - 140)
        local s = Line(parent, sub, "muted", 0, 34, width - 140)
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
    Line(home, "Send and receive TwichUI setups.", "muted", 0, 34, 320)
    local on = U.Field(home, "setupSharing", width - 560, 6, 270)
    local accepts = U.Field(home, "acceptSetups", width - 270, 6, 270)

    local cardW = math.floor((width - 16) / 2)
    local cardH = math.floor(cardW / 2)
    cardH = math.min(cardH, 214)
    local function Hero(x, art, title, text, label, variant, click)
        local card = S.CardFrame(home, x, 66, cardW, cardH)
        card:SetArtPath(Art(art))
        local tx = math.floor(cardW * .54)
        Line(card, title, "heading", tx, 34, cardW - tx - 12)
        local body = U.Text(card, text, "muted", tx, 62, cardW - tx - 14)
        body:SetMaxLines(3)
        return U.Button(card, label, tx, cardH - 56, cardW - tx - 16, click, variant, 34)
    end
    local shareSetup = Hero(0, "ShareSetup-1024", "Share a setup", "Your TwichUI settings, with the profiles and layout you choose.", "Share my setup", "primary", function() Start() end)
    Hero(cardW + 16, "ShareFeature-1024", "Share a feature", "One part of your setup, such as a bar or an alert.", "Choose a feature", "secondary", function() Start(); sending.ReviewStep("features") end)

    local top = 66 + cardH + 16
    local tabs = C.Segmented(ctx, home, 420, { { value = "inbox", label = "Inbox" }, { value = "activity", label = "Activity" }, { value = "saved", label = "Saved setups" } }, "inbox",
        function(value) tab, scroll = value, 0; Refresh() end)
    U.Place(tabs, home, 0, top)
    U.Button(home, "Options…", width - 120, top, 120, function() Show("options") end, "secondary", 30)

    local ROWS = math.max(3, math.floor((660 - top - 50) / 52))
    local rows = {}
    local list = C.Frame(ctx, "Frame", home)
    U.Place(list, home, 0, top + 44, width, ROWS * 52)
    for i = 1, ROWS do
        local row = U.Panel(list, 0, (i - 1) * 52, width, 48)
        row.icon = Image(row, "", 12, 12, 24, 24)
        row.who = Line(row, "", "body", 48, 16, 170)
        row.what = Line(row, "", "body", 228, 16, width - 228 - 390)
        row.status = Line(row, "", "muted", width - 384, 16, 160)
        row.time = Line(row, "", "muted", width - 220, 16, 100, "RIGHT")
        row.button = U.Button(row, "", width - 112, 8, 102, function() if row.run then row.run() end end, "secondary", 32)
        rows[i] = row
    end
    local empty = U.Text(list, "", "muted", 14, 18, width - 28)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) scroll = math.max(0, scroll - delta); Refresh() end)

    local function Offers()
        local out = {}
        for sender, inc in pairs(SH.incoming) do
            if inc.stage == "asking" then
                out[#out + 1] = { who = Short(sender), what = Clean(inc.offer and inc.offer.label or inc.kind == "layout" and "Layout package" or "TwichUI setup", 60),
                    status = "Waiting for you", icon = "SharingReceive-64", action = "Answer",
                    run = function() focusSession = sender; Show("offer") end }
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
        if S.reviewPrivacy then return SAMPLE_INBOX end
        local out = {}
        if tab == "inbox" then
            out = Offers()
            for _, src in ipairs(ST.Sources()) do
                out[#out + 1] = { who = Clean(src.from, 40), what = Clean(src.pack.label or "TwichUI setup", 60), status = "Needs review",
                    time = When(src.pack.received or src.pack.created), icon = "SharingReceive-64", action = "Review",
                    run = function() reviewKey = src.key; Show("review") end }
            end
        elseif tab == "activity" then
            local function Add(s)
                local stage = STAGE[s.stage] and STAGE[s.stage][s.role] or s.stage
                out[#out + 1] = { who = Short(s.who), what = Clean(s.label, 60), status = stage, time = When(s.time),
                    icon = s.stage == "failed" and "SharingFailed-64" or s.stage == "done" and "SharingVerified-64" or "SharingSend-64",
                    action = "View", run = function() focusSession = s; Show("transfer") end }
            end
            for _, s in ipairs(R.Sharing.Active()) do Add(s) end
            for _, s in ipairs(R.Sharing.History()) do Add(s) end
        else
            local mine = ST.Mine()
            if mine then
                out[#out + 1] = { who = "Yours", what = "Saved addon settings · version " .. (mine.version or 1), status = "Saved on this account",
                    time = When(mine.created), action = "Send", run = function() Start() end }
            end
            for _, src in ipairs(ST.Sources()) do
                out[#out + 1] = { who = Clean(src.from, 40), what = Clean(src.pack.label or "TwichUI setup", 60), status = "Received",
                    time = When(src.pack.received or src.pack.created), action = "Review", run = function() reviewKey = src.key; Show("review") end }
            end
        end
        return out
    end
    local function PaintHome()
        tabs:SetValue(tab)
        local offers = S.reviewPrivacy and 1 or #Offers()
        tabs.buttons[1].label:SetText(offers > 0 and ("Inbox (%d)"):format(offers) or "Inbox")
        shareSetup:SetEnabled(On())
        local entries = Entries()
        scroll = math.min(scroll, math.max(0, #entries - ROWS))
        for i, row in ipairs(rows) do
            local e = entries[scroll + i]
            row:SetShown(e ~= nil)
            if e then
                row.icon:SetTexture(Art(e.icon or "SharingSend-64"))
                row.who:SetText(e.who); row.what:SetText(e.what); row.status:SetText(e.status); row.time:SetText(e.time or "")
                row.button:SetLabel(e.action); row.run = e.run
                row.button:SetEnabled(not S.reviewPrivacy)
            end
        end
        empty:SetShown(#entries == 0)
        empty:SetText(not On() and "Sharing is turned off. Turn it on above to send or receive."
            or tab == "inbox" and "Nothing waiting. When a friend shares with you, it appears here."
            or tab == "activity" and "No transfers since you logged in."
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
    -- An offer waiting for an answer
    -----------------------------------------------------------------------
    local offerView = View("offer")
    local offerTitle, offerSub = Heading(offerView, "", "")
    Back(offerView)
    local offerBox = U.Panel(offerView, 0, 66, width, 150)
    local offerFace = Image(offerBox, "", 16, 20, 56, 56)
    local offerWhat = Line(offerBox, "", "heading", 88, 22, width - 110)
    local offerParts = U.Text(offerBox, "", "muted", 88, 50, width - 110)
    offerParts:SetMaxLines(4)
    local always
    local function Answer(accept)
        if S.reviewPrivacy or not focusSession then return end
        SH:Respond(focusSession, accept, accept and always:GetValue() or nil)
        if accept then focusSession = nil; Show("transfer") else Show("home") end
    end
    always = C.Check(ctx, offerView, "Always download from this person", false, function() end, false, { plain = true })
    U.Place(always, offerView, 0, 228, 360)
    U.Button(offerView, "Accept download", 0, 268, 200, function() Answer(true) end, "primary", 36)
    U.Button(offerView, "Decline", 212, 268, 130, function() Answer(false) end, "secondary", 36)
    local offerNote = U.Text(offerView, "Downloading changes nothing. You review and apply afterwards.", "muted", 0, 316, width)
    offerNote:SetMaxLines(2)
    local function PaintOffer()
        local inc = SH.incoming[focusSession or ""]
        if not inc or inc.stage ~= "asking" then Show("home") return end
        local o = inc.offer or {}
        offerTitle:SetText(Short(focusSession) .. " wants to share with you")
        offerSub:SetText("Nothing has been downloaded yet.")
        Portrait(offerFace, UnitFor(focusSession))
        offerWhat:SetText(Clean(o.label or inc.kind == "layout" and "Layout package" or "TwichUI setup", 60))
        offerParts:SetText(inc.kind == "layout" and "A layout package. It is stored, never installed for you."
            or ("%s%s%s"):format(Plural(tonumber(o.addons) or 0, "addon"),
                type(o.twichui) == "table" and " · TwichUI settings" or "", o.em and " · Edit Mode layout" or ""))
    end

    -----------------------------------------------------------------------
    -- Review a received setup and apply it
    -----------------------------------------------------------------------
    local review = View("review")
    local reviewTitle, reviewSub = Heading(review, "", "")
    Back(review)
    local selection = {}   -- [source key] = { [group id] = false }
    local PartRows = {}
    local partDefs = { { "TwichUI settings", "SharingPackage-64" }, { "Addon settings", "SharingPackage-64" }, { "EllesmereUI profile", "SharingPackage-64" }, { "Blizzard Edit Mode layout", "SharingPackage-64" } }
    for i, def in ipairs(partDefs) do
        local row = U.Panel(review, 0, 66 + (i - 1) * 62, width, 56)
        Image(row, Art(def[2]), 14, 14, 28, 28)
        Line(row, def[1], "body", 54, 10, 260)
        row.detail = Line(row, "", "muted", 54, 32, width - 260)
        row.state = Line(row, "", "muted", width - 380, 10, 200, "RIGHT")
        row.button = U.Button(row, "", width - 164, 12, 150, function() if row.run then row.run() end end, "secondary", 32)
        PartRows[i] = row
    end
    local choices = U.Panel(review, 0, 322, width, 232)
    local choiceTitle = Line(choices, "", "heading", 14, 10, width - 320)
    local newProfile = true
    local asNew = C.Check(ctx, choices, "Save as a new profile (recommended)", true, function(v) newProfile = v == true; Refresh() end, false, { plain = true })
    U.Place(asNew, choices, width - 330, 8, 316)
    local groupChecks, groupAt = {}, 0
    for i = 1, 10 do
        local check
        check = C.Check(ctx, choices, "", true, function(v)
            if check.id and reviewKey then
                selection[reviewKey] = selection[reviewKey] or {}
                selection[reviewKey][check.id] = (v ~= true) and false or nil
                Refresh()
            end
        end, false, { plain = true })
        U.Place(check, choices, 14 + ((i - 1) % 2) * math.floor((width - 28) / 2), 46 + math.floor((i - 1) / 2) * 34, math.floor((width - 40) / 2))
        groupChecks[i] = check
    end
    choices:EnableMouseWheel(true)
    choices:SetScript("OnMouseWheel", function(_, delta) groupAt = math.max(0, groupAt - delta * 2); Refresh() end)
    local choiceNote = Line(choices, "", "muted", 14, 218 - 14, width - 28)
    local reviewNote = U.Text(review, "", "muted", 0, 562, width - 450)
    reviewNote:SetMaxLines(3)
    local undoSettings = U.Button(review, "Undo settings import", width - 440, 566, 200, function()
        if S.reviewPrivacy or Combat() then return end
        Confirm("Put back the values the last TwichUI settings import replaced?", function()
            local ok, info = TC.Undo()
            notice = ok and "Undone." or "That import can't be undone from this profile."
            Refresh()
        end, "Undo")
    end, "secondary", 32)
    local remove = U.Button(review, "Remove from inbox", width - 228, 566, 228, function()
        if S.reviewPrivacy or not reviewKey or reviewKey == "file" then return end
        local sender = reviewKey:match("^recv:(.+)$")
        Confirm("Remove this received setup? Anything you already applied stays.", function()
            ST:RemoveReceived(sender); reviewKey = nil; Show("home")
        end, "Remove")
    end, "secondary", 32)

    local function Part(i, state, detail, label, run)
        local row = PartRows[i]
        row.state:SetText(state); row.detail:SetText(detail or "")
        row.button:SetShown(label ~= nil)
        if label then row.button:SetLabel(label); row.button:SetEnabled(run ~= nil and not S.reviewPrivacy) end
        row.run = run
    end

    local function PaintReview()
        local sample = S.reviewPrivacy
        local pack = not sample and reviewKey and ST.SourcePack(reviewKey)
        if not pack and not sample then Show("home") return end
        local from = "Sample sender"
        if pack then
            for _, src in ipairs(ST.Sources()) do if src.key == reviewKey then from = src.from end end
        end
        reviewTitle:SetText("Review " .. Clean(pack and pack.label or "setup", 40) .. " from " .. Clean(from, 30))
        reviewSub:SetText(sample and "Sample data for screenshots. Nothing can be applied." or ("Received %s. Nothing changes until you apply a part."):format(When(pack.received or pack.created)))
        for _, check in ipairs(groupChecks) do check:Hide() end
        asNew:Hide(); choices:Hide()
        if sample then
            Part(1, "4 changes ready", "Sample", "Apply…"); Part(2, "1 not installed", "Sample", "Apply…")
            Part(3, "Ready", "Sample", "Import…"); Part(4, "Manual import", "Sample", "Show text")
            reviewNote:SetText("A recovery copy is kept before anything is replaced."); undoSettings:Hide(); remove:SetEnabled(false)
            return
        end

        -- TwichUI settings
        local entry = pack.twichui
        if entry then
            local sel = selection[reviewKey] or {}
            local plan = TC.Plan(entry, { selection = sel })
            if not plan.ok then
                Part(1, "Can't be used", Clean(plan.why))
            else
                local rowsList = {}
                for _, g in ipairs(plan.groups) do if g.state == "changed" then rowsList[#rowsList + 1] = g end end
                Part(1, plan.changed > 0 and Plural(plan.changed, "change") .. " ready" or "Already matches",
                    #plan.reload > 0 and ("A reload finishes: " .. Clean(table.concat(plan.reload, ", "), 90)) or "Applies at once; one Undo is kept.",
                    plan.changed > 0 and "Apply…" or nil, plan.changed > 0 and function()
                        if Combat() then return end
                        local expect = TC.PlanKey(plan)
                        local where = newProfile and ("a new profile copied from \"%s\", which this character switches to"):format(plan.profile or "?")
                            or ("your profile \"%s\"%s"):format(plan.profile or "?", plan.sharedWith > 0 and (", also used by %d other characters"):format(plan.sharedWith) or "")
                        Confirm(Clean(("Apply %s to %s?"):format(Plural(plan.changed, "setting"), where), 300), function()
                            local ok, report, extra = TC.Apply(entry, { selection = sel, from = from, newProfile = newProfile, expect = expect })
                            notice = ok and ("Applied %s to \"%s\".%s"):format(Plural(report.changed, "setting"), report.profile or "?",
                                #report.reload > 0 and " Reload your UI to finish." or "") or TC.Explain(report, extra)
                            Refresh()
                        end)
                    end or nil)
                if #rowsList > 0 or next(sel) then
                    choices:Show(); asNew:Show(); asNew:SetValue(newProfile)
                    choiceTitle:SetText("Features to take")
                    local all = {}
                    for _, g in ipairs(plan.groups) do if g.state == "changed" or sel[g.id] == false then all[#all + 1] = g end end
                    groupAt = math.min(groupAt, math.max(0, math.ceil((#all - 10) / 2) * 2))
                    for i, check in ipairs(groupChecks) do
                        local g = all[groupAt + i]
                        check:SetShown(g ~= nil)
                        if g then
                            check.id = g.id
                            check:SetLabel(Clean(g.label, 30) .. (g.changes and #g.changes > 0 and ("  (" .. #g.changes .. ")") or ""))
                            check:SetValue(sel[g.id] ~= false)
                        end
                    end
                    choiceNote:SetText(#all > 10 and "Scroll for more features." or "")
                end
            end
        else Part(1, "Not included", "") end

        -- other addons' settings
        local names, titles, missing = {}, {}, {}
        for _, g in ipairs(ST.PackByAddon(pack)) do
            local effect = ST.ApplyEffect(g)
            if effect == "replace" or effect == "new" then
                titles[#titles + 1] = Clean(g.title, 40)
                for _, n in ipairs(g.tables) do names[#names + 1] = n end
            else missing[#missing + 1] = Clean(g.title, 40) end
        end
        if #titles + #missing == 0 then Part(2, "Not included", "")
        else
            Part(2, #missing > 0 and (#missing .. " not installed or off") or "Ready",
                (#titles > 0 and table.concat(titles, ", ", 1, math.min(#titles, 6)) or "")
                    .. (#missing > 0 and ("  ·  Skipped: " .. table.concat(missing, ", ", 1, math.min(#missing, 4))) or ""),
                #titles > 0 and "Apply & reload…" or "Addon list…",
                #titles > 0 and function()
                    if Combat() then return end
                    local key, stamp = reviewKey, pack.created
                    Confirm(Clean(("Replace your settings for %s with theirs? What you have is backed up first. Your UI reloads."):format(table.concat(titles, ", ")), 500), function()
                        local now = ST.SourcePack(key)
                        if not now or now.created ~= stamp then notice = "That setup changed; review it again."; Refresh() return end
                        ST:Queue("apply", names, key)
                    end)
                end or function() if R.Window then R.Window:ShowAddonList(reviewKey) end end)
        end

        -- EllesmereUI, through its own import
        if pack.eui then
            local plan = ES.Plan(pack, from)
            Part(3, plan.ok and "Ready" or "Unavailable",
                plan.ok and Clean(("Adds the profile \"%s\" and switches to it. \"%s\" is kept."):format(plan.dest, plan.active or "?"), 160) or Clean(plan.why),
                plan.ok and "Import & reload…" or nil, plan.ok and function()
                    if Combat() then return end
                    local key = reviewKey
                    Confirm(Clean(("Import as a new EllesmereUI profile named \"%s\" and reload?"):format(plan.dest), 200), function()
                        if ST.SourcePack(key) ~= pack then notice = "That setup changed; review it again."; Refresh() return end
                        local ok, why = ES.Apply(pack, plan.from, plan.dest)
                        if ok then ReloadUI() else notice = why; Refresh() end
                    end, "Import")
                end or nil)
        else Part(3, "Not included", "") end

        if pack.editMode then
            Part(4, "Manual import", "Copy the text, then paste it in Edit Mode > Layouts > Import.", "Show text", function()
                if R.Window then R.Window:ShowEditMode(reviewKey) end
            end)
        else Part(4, "Not included", "") end

        undoSettings:SetShown(TC.UndoInfo() ~= nil)
        remove:SetEnabled(reviewKey ~= "file")
        reviewNote:SetText(Clean(notice or "Each part is applied on its own. A recovery copy is kept before anything is replaced.", 300))
    end

    -----------------------------------------------------------------------
    -- One transfer
    -----------------------------------------------------------------------
    local transfer = View("transfer")
    local transferTitle, transferSub = Heading(transfer, "Transfer", "You can close this; the transfer carries on.")
    local stepBar = C.Frame(ctx, "Frame", transfer)
    U.Place(stepBar, transfer, 0, 0, width - 130, 50)
    local paintSteps = S.StepIndicator(ctx, stepBar, 0, width - 130, S.SharingSteps)
    Back(transfer)
    local board = U.Panel(transfer, 0, 66, width, 420)
    local half = math.floor(width / 2)
    local meFace = Image(board, "", half - 230, 24, 64, 64)
    local meName = Line(board, "", "heading", half - 340, 96, 280, "CENTER")
    local themFace = Image(board, "", half + 166, 24, 64, 64)
    local themName = Line(board, "", "heading", half + 58, 96, 280, "CENTER")
    local arrow = Image(board, Art("SharingSend-64"), half - 20, 36, 40, 40)
    local headline = Line(board, "", "title", 14, 136, width - 28, "CENTER")
    local bar, fill = C.Progress(ctx, board, width - 160, 22, { ctx:Color("accentText") }, 0, false)
    U.Place(bar, board, 80, 184)
    local percent = Line(board, "", "muted", 14, 212, width - 28, "CENTER")
    local steps = {}
    for i = 1, 3 do
        steps[i] = { icon = Image(board, "", half - 140, 238 + (i - 1) * 30, 22, 22), text = Line(board, "", "body", half - 108, 241 + (i - 1) * 30, 300) }
    end
    local why = U.Text(board, "", "muted", 40, 336, width - 80)
    why:SetJustifyH("CENTER"); why:SetMaxLines(2)
    local current
    local background = U.Button(board, "Run in background", half - 200, 374, 190, function() S.Close() end, "primary", 34)
    local cancel = U.Button(board, "Cancel transfer", half + 10, 374, 190, function()
        if not S.reviewPrivacy and current then R.Sharing.Cancel(current); Refresh() end
    end, "secondary", 34)
    local again = U.Button(board, "Try again…", half - 95, 374, 190, function()
        sending.Again(); Show("send")
    end, "primary", 34)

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
            or s.stage == "transferring" and (out and "Sending to " or "Receiving from ") .. them or stage)
        local fraction = s.fraction
        bar:SetShown(s.stage == "transferring" or s.stage == "delivered")
        if fraction then fill:SetValue(fraction * 100) end
        percent:SetText(s.stage == "transferring" and (fraction and ("%d%% %s"):format(fraction * 100, out and "handed to the game" or "received") or "Working…")
            or Clean(s.label, 60))
        local order = { offered = 1, accepted = 2, transferring = 2, delivered = 3, done = 4 }
        local at = order[s.stage]
        local waiting = s.stage == "offered"
        local labels = out and { waiting and "Invitation sent" or "Invitation accepted", "Sending", "Confirmed received" }
            or { waiting and "Invitation received" or "You accepted", "Receiving", "Checked and stored" }
        for i, step in ipairs(steps) do
            step.icon:SetShown(at ~= nil); step.text:SetShown(at ~= nil)
            if at then
                local passed = at > i
                step.icon:SetTexture(Art(passed and "SharingVerified-64" or "SharingRetry-64"))
                step.icon:SetAlpha((passed or at == i) and 1 or .3)
                step.text:SetText(labels[i]); step.text:SetAlpha((passed or at == i) and 1 or .5)
            end
        end
        why:SetText(Clean(s.reason or s.stage == "done" and (out and "They choose what to apply, if anything." or "Nothing is applied yet. Review it from your inbox.") or "", 300))
        local live = not R.Sharing.FINAL[s.stage]
        background:SetShown(live)
        cancel:SetShown(live and out and not s.sample)
        again:SetShown(not live and out and s.kind == "setup" and (s.stage == "failed" or s.stage == "cancelled" or s.stage == "declined"))
    end

    -----------------------------------------------------------------------
    -- Options and tools
    -----------------------------------------------------------------------
    local options = View("options")
    Heading(options, "Sharing options", "How a send travels, checks and saved data.")
    Back(options)
    local way = U.Panel(options, 0, 66, width, 170)
    local transport = U.Field(way, "shareTransport", 14, 14, width - 28)
    local transportHelp = U.Text(way, "", "muted", 14, 62, width - 28)
    transportHelp:SetMaxLines(3)
    local groupCheck = U.Field(way, "groupCheck", 14, 126, width - 28)
    local toolW = math.floor((width - 12) / 2)
    local TOOLS = {
        { "Party compatibility check…", function() if R.Window then R.Window:ShowParty(); S.Close() end end },
        { "Test on myself", function()
            if not On() then return end
            local ok, reason = SH:SendToSelf()
            notice = not ok and reason or nil
            focusSession = nil
            if ok then Show("transfer") end
        end },
        { "Forget people you always download from", function()
            Confirm("Forget everyone on your always-download list?", function() if ST.db and ST.db.trusted then wipe(ST.db.trusted) end end, "Forget")
        end },
        { "Local backups and restore…", function() if R.Window then R.Window:Show("backups"); S.Close() end end },
        { "Saved data explorer…", function() if R.ExplorerWindow then R.ExplorerWindow.Show(); S.Close() end end },
        { "Addon saved data…", function() if R.StoredDataWindow then R.StoredDataWindow:Show(); S.Close() end end },
    }
    local toolButtons = {}
    for i, t in ipairs(TOOLS) do
        toolButtons[i] = U.Button(options, t[1], ((i - 1) % 2) * (toolW + 12), 252 + math.floor((i - 1) / 2) * 44, toolW, function()
            if not S.reviewPrivacy then t[2]() end
        end, "secondary", 34)
    end

    local paint = {
        home = PaintHome, send = function() sending.Paint() end, offer = PaintOffer, review = PaintReview, transfer = PaintTransfer,
        options = function() transportHelp:SetText(Clean(SH.TRANSPORT_HELP[SH.Transport()], 300)) end,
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
        if key == "send" then local spec = preset; preset = nil; Start(spec)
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
    local rowView = { shareTransport = "options", groupCheck = "options", setupSharing = "home", acceptSetups = "home" }
    for _, row in ipairs(K.pages.sharing and K.pages.sharing.rows or {}) do
        if row.kind ~= "toggle" and row.kind ~= "checkbox" then rowView[row.id] = rowView[row.id] or "home" end
        w.focus[row.id] = w.focus[row.id] or shareSetup
    end
    w.focus["sharing:configuration-sharing"] = shareSetup
    w.focus.shareTransport, w.focus.groupCheck = transport and transport.control, groupCheck and groupCheck.control
    w.selectRow = function(id) Show(rowView[id] or "home") end
    w.hasWorkspace = true

    w.review = w.review or {}
    w.review.home = function() tab = "inbox"; Show("home") end
    w.review.activity = function() w:ShowView("activity") end
    w.review.saved = function() tab, scroll = "saved", 0; Show("home") end
    w.review.review = function(key) reviewKey = key or reviewKey; Show("review") end
    w.review.transfer = function() Show("transfer") end
    w.review.options = function() Show("options") end
    if R.SharingResume then
        R.SharingResume = nil
        sending.Resume(); Show("send")
    elseif pending then w:ShowView(pending)
    else Show("home") end
    w:SetHeight(660)
end)
