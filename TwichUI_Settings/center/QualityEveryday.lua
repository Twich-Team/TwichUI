-- Everyday conveniences: Quality of life, gear hints, notification cards and the Cozy Sleeping Bag.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components
local H = U.Quality

---------------------------------------------------------------------------
-- Quality of life: one compact card per convenience, its rules under its switch.
---------------------------------------------------------------------------
local QOL = {
    { "Auto-accept summons", icon = "qolSummons", master = "qolSummons", { { "qolSummons", "Accept summons" }, { "qolSummonsFrom", "From" }, { "qolSummonsWait", "Wait" } } },
    { "Auto-accept resurrection", icon = "qolResurrection", master = "qolResurrect", { { "qolResurrect", "Accept resurrection" }, { "qolResurrectCombat", "Also combat resurrections" } } },
    { "Auto-release in battlegrounds", icon = "qolBattlegrounds", master = "qolReleasePvP", { { "qolReleasePvP", "In battlegrounds" }, { "qolReleaseWait", "Wait" } } },
    { "Auto-decline duel requests", icon = "qolDuels", master = "qolDuels", { { "qolDuels", "Decline duels" }, { "qolDuelsFrom", "Still allow" }, { "qolDuelsToDeath", "Also duels to the death" } } },
    { "Auto-accept group invites", icon = "qolInvitations", master = "qolInvites", { { "qolInvites", "Accept invitations" }, { "qolInvitesFrom", "From" } } },
    { "Auto-decline group invites", icon = "qolUnwantedInvitations", master = "qolDeclineInvites", { { "qolDeclineInvites", "Decline invitations" }, { "qolDeclineInvitesFrom", "Still allow" } } },
    { "Menu and group finder extras", icon = "qolMenus", { { "qolQuickKeybind", "Add a Quick Keybind button" }, { "qolGroupFinderZones", "Show zones in Group Finder" } } },
    { "Hide error messages", icon = "qolErrors", master = "qolHideErrors", { { "qolHideErrors", "Hide error messages" }, { "qolHideErrorsKeep", "Still show important errors" },
        { "qolHideErrorSpeech", "Silence spoken errors" } } },
    { "Sparkle nearby pickups", icon = "qolSparkles", { { "qolLootSparkles", "Quest items" }, { "qolHerbSparkles", "Herbs" }, { "qolOreSparkles", "Ore" } } },
}

S.Register("qol", function(w)
    w.hasWorkspace = true
    local width = H.ColumnWidth(w, 3)
    local used, cards = {}, {}
    for _, spec in ipairs(QOL) do
        local card = H.Card(w, w, spec[1], width, used, { art = spec.icon, master = spec.master })
        for index, entry in ipairs(spec[2]) do
            local row = K.rowsById[entry[1]]
            card.Add(entry[1], { label = entry[2], stacked = row and row.kind == "dropdown" or false })
        end
        cards[#cards + 1] = card
    end
    local rest = H.Rest("qol", used)
    if #rest > 0 then
        local card = H.Card(w, w, "More", width, used)
        for _, id in ipairs(rest) do card.Add(id) end
        cards[#cards + 1] = card
    end
    for index, card in ipairs(cards) do card.column = (index - 1) % 3 + 1 end
    U.OnRefresh(w, function() w:SetHeight(H.Columns(w, cards, 0, 3) + 4) end)
end)

---------------------------------------------------------------------------
-- Gear comparison
---------------------------------------------------------------------------
S.Register("gear", function(w)
    w.hasWorkspace = true
    local width = H.ColumnWidth(w, 2)
    local used = {}
    local sample = U.Panel(w, 0, 0, width, 262)
    U.Section(sample, "Upgrade hint", 14, 10, width - 28)
    local icon = sample:CreateTexture(nil, "ARTWORK")
    U.Place(icon, sample, 14, 52, 44, 44)
    icon:SetTexture([[Interface\Icons\INV_Sword_04]])
    local tip = U.Panel(sample, 70, 40, width - 84, 126, "charcoal_panel")
    U.Text(tip, "Knight's Longsword", "heading", 10, 8, width - 104)
    U.Text(tip, "Main Hand · Sword", "supporting", 10, 34, width - 104)
    U.Text(tip, "+8 Strength\n+5 Stamina", "body", 10, 52, width - 104)
    local verdict = U.Text(tip, "", "body", 10, 98, width - 104)
    local detail = U.Text(sample, "", "muted", 14, 172, width - 28)
    -- The three answers the estimate gives, to compare. The thresholds are gear/Weights.lua's LIKELY and POSSIBLE.
    local examples = {
        { button = "Clear gain", verdict = "Likely upgrade", color = "accentText",
            detail = "Scores at least 10% above what you wear." },
        { button = "Small gain", verdict = "Possible upgrade", color = "accentText",
            detail = "Scores 3% to 10% above what you wear." },
        { button = "No gain", verdict = "Probably not an upgrade", color = "supportText",
            detail = "Scores below what you wear." },
    }
    local chosen, choices = 1, {}
    local function PaintExample()
        local on = R:Enabled("gearHints")
        local example = examples[chosen]
        verdict:SetText(on and example.verdict or "Tooltip hints are off")
        verdict:SetTextColor(w.ctx:Color(on and example.color or "supportText"))
        detail:SetText(on and example.detail or "")
        for i, b in ipairs(choices) do b:SetSelected(i == chosen) end
    end
    local each = math.floor((width - 40) / 3)
    for i, example in ipairs(examples) do
        choices[i] = U.Button(sample, example.button, 14 + (i - 1) * (each + 6), 194, each,
            function() chosen = i; PaintExample() end, nil, 28)
    end
    U.OnRefresh(sample, PaintExample); PaintExample()
    local hints = H.Card(w, w, "Tooltip hints", width, used)
    hints.column = 2
    for _, id in ipairs({ "gearPossible", "gearFuture", "gearStrictness" }) do hints.Add(id) end
    -- shown under Interface > Tooltips; marked used so "More" doesn't repeat them
    used.gearHints, used.gearReveal = true, true
    U.Button(sample, "Tooltip settings", 14, 228, 150, function() U.Go("tooltips") end)
    local bags = H.Card(w, w, "Bags and loot rolls", width, used)
    bags.column = 1
    for _, id in ipairs({ "gearBagIcons", "gearBagStyle", "gearRollIcons" }) do bags.Add(id) end
    local rest = H.Card(w, w, "Scoring", width, used)
    -- Stat weights is this feature's other workspace, in the selector above
    for _, row in ipairs(K.pages.gear.rows) do
        if row.kind == "button" and row:GetName() == "Stat weights" then used[row.id] = true; w.focus[row.id] = sample end
    end
    local ids = H.Rest("gear", used)
    for _, id in ipairs(ids) do rest.Add(id) end
    rest.column = 2
    rest.frame:SetShown(#ids > 0)
    U.OnRefresh(w, function()
        local left = H.Columns(w, { bags }, 276, 1)
        U.Place(hints.frame, w, width + 14, 0)
        local right = hints.layout() + 14
        if #ids > 0 then
            U.Place(rest.frame, w, width + 14, right)
            right = right + rest.layout() + 14
        end
        w:SetHeight(math.max(left, right) + 4)
    end)
end)

---------------------------------------------------------------------------
-- Notification cards: each card's switch, choices and a real sample on screen.
---------------------------------------------------------------------------
S.Register("notifications", function(w)
    w.hasWorkspace = true
    local width = H.ColumnWidth(w, 2)
    local used, cards = {}, {}
    local played = false
    local WHY = { full = "too many cards are waiting. Clear previews first.", unknown = "that card isn't available." }
    local function Play(kind)
        if S.reviewPrivacy then return end
        if InCombatLockdown() then R.Print("previews wait until you're out of combat.") return end
        local ok, why = R.Notify.Preview(kind)
        played = true
        if ok == false then R.Print("couldn't show that preview: %s", WHY[why] or "it's already showing.") end
    end
    local function Sample(card, kind, label)
        if not R.Notify then return end
        local row = CreateFrame("Frame", nil, card.frame)
        row:SetSize(card.inner, 32)
        local button = U.Button(row, label or "Preview", 0, 0, 120, function() Play(kind) end)
        H.Tip(w, button, "Show a sample", "The real card, with made-up details, where it really appears. Silent unless preview sounds are on.")
        card.Block(row, 32)
        for _, info in ipairs(R.Notify.Kinds()) do
            if info.kind == kind then
                for _, found in ipairs(K.pages.notifications.rows) do
                    if found.kind == "button" and found:GetName() == info.label then w.focus[found.id] = button end
                end
            end
        end
    end
    local function Card(title, ids, kind, icon, master)
        local card = H.Card(w, w, title, width, used, { art = icon, master = master })
        for _, entry in ipairs(ids) do card.Add(entry[1], { label = entry[2] }) end
        if kind then Sample(card, kind) end
        cards[#cards + 1] = card
        return card
    end
    Card("Zone arrival", { { "arrival", "Show arrival cards" }, { "arrivalSubzones", "Also smaller places" },
        { "arrivalDungeons", "Dungeons and raids" }, { "arrivalHold", "How long it stays" } }, "arrival", "notificationArrival", "arrival").column = 1
    Card("Friend login", { { "friendLogin", "Battle.net friend cards" }, { "friendLoginSound", "Soft chime" },
        { "friendLoginChime", "Chime" }, { "friendLoginChannel", "Volume follows" }, { "notifications:hear-the-chime" } }, "friend", "notificationFriend", "friendLogin").column = 2
    Card("New training", { { "trainingNotice", "Show at level-up" }, { "trainingStyle", "Card style" } }, "training", "notificationTraining", "trainingNotice").column = 1
    Card("Party deaths", { { "partyDeath", "Show a card" }, { "partyDeathSound", "Play a lament" } }, "partydeath", "notificationPartyDeath", "partyDeath").column = 2
    local all = Card("All cards", { { "arrivalReducedMotion", "Reduced motion" }, { "previewSounds", "Sounds in samples" } }, nil, "notificationAll")
    all.column = 1
    Sample(all, "welcome", "Show the welcome card")
    all.Add("notifications:test-coordinated-sequence")
    all.Add("notifications:clear-previews")
    -- the look is the feature's other workspace, in the selector above
    if K.pages.notificationsLook then
        used["notifications:notification-appearance"] = true
        used["notifications:notification-appearance-2"] = true
    end
    -- the page's own preview buttons are the "Show a sample" buttons above
    local previews = {}
    if R.Notify then for _, info in ipairs(R.Notify.Kinds()) do previews[info.label] = true end end
    local rest = H.Rest("notifications", used, function(row) return row.kind == "button" and previews[row:GetName()] end)
    for _, id in ipairs(rest) do all.Add(id) end
    U.OnRefresh(w, function() w:SetHeight(H.Columns(w, cards, 0, 2) + 4) end)
    H.OnHide(w, function()
        if played and R.Notify then R.Notify.ClearPreviews(); played = false end
    end)
end)

---------------------------------------------------------------------------
-- Notification Center: the third workspace of Notifications. Its switch, what it lists and a sample.
---------------------------------------------------------------------------
S.Register("notificationCenter", function(w)
    w.hasWorkspace = true
    local width = H.ColumnWidth(w, 2)
    local used = {}
    local center = H.Card(w, w, "Notification Center", width, used, { art = "notificationAll", master = "notificationCenter" })
    center.column = 1
    local list = H.Card(w, w, "What to list", width, used)
    list.column = 2
    list.Add("notificationCenterCooldowns", { label = "Ready profession cooldowns" })
    list.Add("notificationCenterTraining", { label = "New class training" })
    for _, id in ipairs(H.Rest("notificationCenter", used)) do center.Add(id) end
    U.OnRefresh(w, function() w:SetHeight(H.Columns(w, { center, list }, 0, 2) + 4) end)
end)

---------------------------------------------------------------------------
-- Cozy Sleeping Bag
---------------------------------------------------------------------------
-- The quest guide, the screen button and the once-only notice are three separate jobs, so three tabs. The guide
-- shows where this character stands; the button gets a full Canvas of its own.
local function CozyProgress(parent, width, w)
    local MEDIA = R.PATH .. [[media\guides\]]
    local C = R.DesignComponents
    local card = U.Panel(parent, 0, 0, width, 92)
    local art = card:CreateTexture(nil, "ARTWORK"); art:SetTexture(MEDIA .. "cozy-bag.tga")
    U.Place(art, card, 14, 14, 64, 64)
    local heading = U.Text(card, "", "title", 94, 14, width - 112)
    local detail = U.Text(card, "", "supporting", 94, 46, width - 112)
    local track = card:CreateTexture(nil, "ARTWORK"); U.Place(track, card, 94, 70, width - 112, 6)
    local fill = card:CreateTexture(nil, "ARTWORK", nil, 1); U.Place(fill, card, 94, 70, 1, 6)
    local rows = {}
    local note = U.Text(parent, "", "supporting", 0, 102, width)
    U.OnRefresh(parent, function()
        local r, g, b = w.ctx:Color("accentText")
        local sr, sg, sb = w.ctx:Color("separator")
        track:SetColorTexture(sr, sg, sb, .55); fill:SetColorTexture(r, g, b, .9)
        local progress = R.CozyBag and R.CozyBag.Progress and R.CozyBag.Progress()
        local offer = R.CozyBagOffer
        local owned = offer and offer.Acquired() == true or progress and progress.complete
        local status = K.rowsById["cozyBag:this-character"]
        heading:SetText(owned and "You have the Cozy Sleeping Bag" or "Cozy Sleeping Bag")
        detail:SetText(status and tostring(status.value and status.value() or "") or "")
        local ready = progress and progress.status == "ready"
        local done, total = ready and progress.done or 0, ready and progress.total or 0
        if owned then done = total end
        track:SetShown(total > 0); fill:SetShown(total > 0 and done > 0)
        if done > 0 then fill:SetWidth(math.max(1, (width - 112) * done / total)) end
        note:SetText(ready and ("%d of %d steps done, from this character's quest history."):format(done, total)
            or "Waiting for the game to report this character's quests.")
        local steps = ready and progress.steps or {}
        for i, entry in ipairs(steps) do
            local row = rows[i]
            if not row then
                row = CreateFrame("Frame", nil, parent)
                row.mark = row:CreateTexture(nil, "ARTWORK"); U.Place(row.mark, row, 4, 2, 18, 18)
                -- a quiet dot for the steps still to come, so each line shows where it stands
                row.dot = row:CreateTexture(nil, "ARTWORK"); U.Place(row.dot, row, 10, 8, 6, 6)
                row.title = U.Text(row, "", "body", 32, 3, width - 40)
                rows[i] = row
            end
            U.Place(row, parent, 0, 126 + (i - 1) * 26, width, 24)
            local state = (owned or entry.state == "done") and "done" or entry.state == "current" and "current" or nil
            row.mark:SetShown(state ~= nil)
            row.dot:SetShown(state == nil)
            local dr, dg, db = w.ctx:Color("supportText"); row.dot:SetColorTexture(dr, dg, db, .55)
            if state then row.mark:SetTexture(MEDIA .. "status-" .. state .. "-small.tga") end
            row.title:SetText(entry.step.title .. (not owned and entry.state == "optional" and "  (optional)" or ""))
            row.title:SetTextColor(w.ctx:Color(state == "current" and "accentText" or state == "done" and "supportText" or "bodyText"))
            row:Show()
        end
        for i = #steps + 1, #rows do rows[i]:Hide() end
        parent:SetHeight(126 + #steps * 26)
    end)
    local height = 126 + 9 * 26
    parent:SetHeight(height)
    return height
end

local GUIDE_IDS = { "cozyBag:guide-window", "cozyBag:lock-the-guide", "cozyBag:reset-position" }
local NOTICE_IDS = { "cozyBagNotice", "cozyBag:unlock-card" }

-- The unlock card as it appears, drawn by the card's own code.
local function CozyNoticeSample(parent, width)
    local Z = R.CozyBagNotice
    local face, draw
    if Z and Z.Sample then face, draw = Z.Sample(parent) end
    if not face then return 0 end
    -- the card sits on its own lit stage, named from outside, so it reads as a notice and not as a page heading
    local stage = U.Panel(parent, 0, 26, width, 160, "worked_iron")
    U.Text(parent, "As it appears on your screen", "controlLabel", 4, 2, width - 8)
    face:SetParent(stage); face:SetPoint("CENTER", stage, "CENTER")
    local function Paint()
        draw()
        local scale = math.min(1.25, (width - 64) / math.max(1, face:GetWidth()))
        face:SetScale(scale)
        stage:SetHeight(math.ceil(face:GetHeight() * scale) + 72)
    end
    U.OnRefresh(parent, Paint); Paint()
    local height = math.ceil(stage:GetHeight()) + 34
    parent:SetHeight(height)
    return height
end

S.Register("cozyBag", function(w)
    local other = { ["cozyBag:this-character"] = true }
    for _, id in ipairs(GUIDE_IDS) do other[id] = true end
    for _, id in ipairs(NOTICE_IDS) do other[id] = true end
    local buttonRows = {}
    for _, row in ipairs(K.pages.cozyBag.rows) do
        if row.kind ~= "status" and row.kind ~= "header" and not other[row.id] then buttonRows[#buttonRows + 1] = row.id end
    end
    local pane, queued, wanted
    local function Apply() if pane and wanted and pane.selectRow(wanted) then wanted = nil end end
    local function ButtonTab(parent, width)
        parent:SetHeight(508)
        local function Build()
            if pane or not (R.CozyBagButton and R.CozyBagButton.Sample) then return end
            pane = S.CozyButtonCanvas(parent, width, 420, w, function(row) return row.kind ~= "status" and not other[row.id] end)
        end
        parent:HookScript("OnShow", function()
            if queued then return end
            queued = true
            C_Timer.After(0, function()
                queued = nil
                if not parent:IsVisible() then return end
                Build(); Apply(); S.Refresh()
            end)
        end)
        for _, id in ipairs(buttonRows) do w.focus[id] = w.focus[id] or parent end
        w.review.selectPart = function()
            w:SelectCombatTab("button"); Build()
            return pane ~= nil and pane.review.selectPart()
        end
        return 508
    end
    U.CombatWorkspace(w, {
        pages = { "cozyBag" }, defaultTab = "guide",
        tabs = {
            { key = "guide", label = "Quest guide", build = function(parent, width)
                w.focus["cozyBag:this-character"] = parent
                return CozyProgress(parent, width, w)
            end, buildFirst = true, groups = { { title = "Guide window", rows = GUIDE_IDS } } },
            { key = "button", label = "Screen button", ids = buttonRows, build = ButtonTab },
            { key = "notice", label = "Notice", build = CozyNoticeSample, buildFirst = true, groups = { { title = "When the bag becomes available",
                description = "A quiet card, once per character. Nothing opens or plays by itself.", rows = NOTICE_IDS } } },
        },
    })
    w.OnPreviewSettingFocus = function(_, id) wanted = id; Apply() end
    w.review.cozyTab = function(key) return w:SelectCombatTab(key) end
end)
