-- Everyday conveniences: Quality of life, gear hints, notification cards and the Cozy Sleeping Bag.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components
local H = U.Quality

---------------------------------------------------------------------------
-- Quality of life: one compact card per convenience, its rules under its switch.
---------------------------------------------------------------------------
local QOL = {
    { "Summons", { { "qolSummons", "Accept summons" }, { "qolSummonsFrom", "From" }, { "qolSummonsWait", "Wait" } } },
    { "Resurrection", { { "qolResurrect", "Accept resurrection" }, { "qolResurrectCombat", "Also from fighters" } } },
    { "Battlegrounds", { { "qolReleasePvP", "Release spirit" }, { "qolReleaseWait", "Wait" } } },
    { "Duels", { { "qolDuels", "Decline duels" }, { "qolDuelsFrom", "Still allow" }, { "qolDuelsToDeath", "Also to the death" } } },
    { "Invitations", { { "qolInvites", "Accept invitations" }, { "qolInvitesFrom", "From" } } },
    { "Unwanted invitations", { { "qolDeclineInvites", "Decline invitations" }, { "qolDeclineInvitesFrom", "Still allow" } } },
    { "Menus and Group Finder", { { "qolQuickKeybind", "Quick Keybind button" }, { "qolGroupFinderZones", "Leader zones on listings" } } },
    { "Error messages", { { "qolHideErrors", "Hide error messages" }, { "qolHideErrorsKeep", "Keep important ones" },
        { "qolHideErrorSpeech", "Silence error speech" } } },
    { "Sparkles", { { "qolLootSparkles", "Quest items" }, { "qolHerbSparkles", "Herbs" }, { "qolOreSparkles", "Ore" } } },
}

S.Register("qol", function(w)
    w.hasWorkspace = true
    local width = H.ColumnWidth(w, 3)
    local used, cards = {}, {}
    for _, spec in ipairs(QOL) do
        local card = H.Card(w, w, spec[1], width, used)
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
    local sample = U.Panel(w, 0, 0, width, 196)
    U.Section(sample, "Upgrade hint", 14, 10, width - 28)
    local icon = sample:CreateTexture(nil, "ARTWORK")
    U.Place(icon, sample, 14, 52, 44, 44)
    icon:SetTexture([[Interface\Icons\INV_Sword_04]])
    U.Text(sample, "Sample item", "caption", 70, 52, width - 84)
    U.Text(sample, "Knight's Longsword", "heading", 70, 70, width - 84)
    local verdict = U.Text(sample, "", "body", 14, 112, width - 28)
    local detail = U.Text(sample, "", "muted", 14, 138, width - 28)
    U.Button(sample, "Edit stat weights", 14, 158, 170, function() U.Go("statWeights") end)
    U.OnRefresh(sample, function()
        if R:Enabled("gearHints") then
            verdict:SetText("Likely upgrade"); verdict:SetTextColor(w.ctx:Color("accentText"))
            detail:SetText("Hold Shift on the real tooltip to see why.")
        else
            verdict:SetText("Tooltip hints are off"); verdict:SetTextColor(w.ctx:Color("supportText"))
            detail:SetText("")
        end
    end)
    local hints = H.Card(w, w, "Tooltip hints", width, used)
    hints.column = 2
    for _, id in ipairs({ "gearPossible", "gearFuture", "gearStrictness" }) do hints.Add(id) end
    -- shown under Interface > Tooltips; marked used so "More" doesn't repeat them
    used.gearHints, used.gearReveal = true, true
    U.Button(sample, "Tooltip settings", 190, 158, 150, function() U.Go("tooltips") end)
    local bags = H.Card(w, w, "Bags and loot rolls", width, used)
    bags.column = 1
    for _, id in ipairs({ "gearBagIcons", "gearBagStyle", "gearRollIcons" }) do bags.Add(id) end
    local rest = H.Card(w, w, "More", width, used)
    local ids = H.Rest("gear", used)
    for _, id in ipairs(ids) do rest.Add(id) end
    rest.column = 2
    rest.frame:SetShown(#ids > 0)
    U.OnRefresh(w, function()
        local left = H.Columns(w, { bags }, 210, 1)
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
    local function Sample(card, kind)
        if not R.Notify then return end
        local row = CreateFrame("Frame", nil, card.frame)
        row:SetSize(card.inner, 32)
        local button = U.Button(row, "Show a sample on screen", 0, 0, 220, function() Play(kind) end)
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
    local function Card(title, ids, kind)
        local card = H.Card(w, w, title, width, used)
        for _, entry in ipairs(ids) do card.Add(entry[1], { label = entry[2] }) end
        if kind then Sample(card, kind) end
        cards[#cards + 1] = card
        return card
    end
    Card("Zone arrival", { { "arrival", "Show arrival cards" }, { "arrivalSubzones", "Also smaller places" },
        { "arrivalDungeons", "Dungeons and raids" }, { "arrivalHold", "How long it stays" } }, "arrival").column = 1
    Card("Friend login", { { "friendLogin", "Battle.net friend cards" }, { "friendLoginSound", "Soft chime" },
        { "friendLoginChime", "Chime" }, { "friendLoginChannel", "Volume follows" }, { "notifications:hear-the-chime" } }, "friend").column = 2
    Card("New training", { { "trainingNotice", "Show at level-up" }, { "trainingStyle", "Card style" } }, "training").column = 1
    Card("Party deaths", { { "partyDeath", "Show a card" }, { "partyDeathSound", "Play a lament" } }, "partydeath").column = 2
    local all = Card("All cards", { { "arrivalReducedMotion", "Reduced motion" }, { "previewSounds", "Sounds in samples" } })
    all.column = 1
    Sample(all, "welcome")
    all.Add("notifications:test-coordinated-sequence")
    all.Add("notifications:clear-previews")
    if K.pages.notificationsLook then
        local row = CreateFrame("Frame", nil, all.frame)
        row:SetSize(all.inner, 32)
        U.Button(row, "Fonts, colors and backdrop", 0, 0, all.inner, function() U.Go("notificationsLook") end, "primary")
        all.Block(row, 32)
        w.focus["notifications:notification-appearance"] = row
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
-- How the cards look
---------------------------------------------------------------------------
local function NotificationPreview(parent, width, height, w)
    local L, A = R.NotifyLook, R.Arrival
    local card = CreateFrame("Frame", nil, parent)
    U.Place(card, parent, 16, 30, width - 32, height - 60)
    local title = U.Text(card, "", "title", 8, 0, width - 48)
    local detail = U.Text(card, "", "body", 8, 65, width - 48)
    title:SetJustifyH("CENTER"); detail:SetJustifyH("CENTER")
    local accent = CreateFrame("Frame", nil, card)
    U.Place(accent, card, 24, 54, width - 80, 2)
    accent.parts = { { texture = accent:CreateTexture(nil, "ARTWORK"), tone = "line", alpha = 1 } }
    accent.parts[1].texture:SetAllPoints()
    local samples = { arrival = { "Stormwind City", "Elwynn Forest · Alliance Territory" },
        training = { "New training available", "Visit your class trainer" },
        friend = { "Friend online", "Your friend has entered the world" },
        welcome = { "Welcome back", "Continue your adventure" } }
    local function Paint()
        local scope = L.Scope()
        local kind = scope == "shared" and "arrival" or scope
        if scope == "shared" then
            for _, candidate in ipairs(L.KINDS) do if not L.Own(candidate) then kind = candidate; break end end
        end
        local sample = samples[kind] or samples.arrival
        title:SetText(sample[1]); detail:SetText(sample[2])
        L.Style(kind, title, { role = "title", path = A.FONT_TITLE, size = 28, fallback = "ZoneTextFont" })
        L.Style(kind, detail, { role = "detail", path = A.FONT_LINE, size = 17, fallback = "SubZoneTextFont" })
        L.PaintRule(kind, accent, 1)
        L.Fit(kind, card, { top = title, bottom = detail, width = width - 78 })
    end
    local function Hit(target, id)
        local hit = CreateFrame("Button", nil, card)
        hit:SetAllPoints(target)
        local cue = U.PreviewCue(hit, w.ctx)
        hit:SetScript("OnEnter", function() cue(true) end)
        hit:SetScript("OnLeave", function() cue(false) end)
        hit:SetScript("OnClick", function() U.Go(w.page, id) end)
    end
    Hit(title, "notifyLookTitleFont"); Hit(detail, "notifyLookTextFont"); Hit(accent, "notifyDivider")
    U.OnRefresh(parent, Paint); Paint()
end

S.Register("notificationsLook", function(w)
    U.Workspace(w, {
        previewTitle = "Live appearance sample", preview = NotificationPreview, previewHeight = 276,
        quick = { "notifyLookScope", "notifyLookOwn", "notifyLookTextScale", "notifyDivider" },
        groups = {
            { title = "Typography", rows = { "notifyLookTitleFont", "notifyLookTextFont", "notifyLookOutline", "notifyLookTitleColor",
                "notifyLookBodyColor", "notifyLookDetailColor", "notifyLookTextOpacity" } },
            { title = "Backdrop and divider", rows = { "notifyLookAccentColor", "notifyLookAccentOpacity", "notifyLookBgColor",
                "notifyLookBgOpacity", "notifyLookPadding" } },
            { title = "Samples on screen", rows = { "~preview", "~card" } },
        },
        detailsInline = true,
    })
    -- pinned samples are put away with the page
    H.OnHide(w, function() if R.NotifyLook then R.NotifyLook.ClearPreviews() end end)
end)

---------------------------------------------------------------------------
-- Cozy Sleeping Bag
---------------------------------------------------------------------------
S.Register("cozyBag", function(w)
    w.hasWorkspace = true
    local width = H.ColumnWidth(w, 2)
    local used = {}
    local guide = H.Card(w, w, "Quest guide", width, used)
    for _, id in ipairs({ "cozyBag:guide-window", "cozyBag:lock-the-guide", "cozyBag:reset-position", "cozyBag:this-character",
        "cozyBagNotice" }) do guide.Add(id) end
    guide.column = 1
    local button = H.Card(w, w, "Screen button", width, used)
    button.column = 2
    button.Add("cozyBagButton")
    if R.CozyBagButton then
        local sample = CreateFrame("Frame", nil, button.frame)
        sample:SetSize(button.inner, 76)
        local bag = sample:CreateTexture(nil, "ARTWORK")
        local text = U.Text(sample, "Sleeping Bag", "body", 0, 28, button.inner)
        button.Block(sample, 76)
        U.OnRefresh(button.frame, function()
            local B, D = R.CozyBagButton, R.CozyBagData
            local size = B.Get("size")
            U.Place(bag, sample, 8, 4, size, size)
            local icon = D and D.item and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(D.item)
            bag:SetTexture(icon or R.Icons.Path("sleepingBag", 64))
            sample:SetAlpha(B.Get("opacity") / 100)
            text:SetShown(B.Get("label") == "name")
            U.Place(text, sample, size + 18, math.max(4, size / 2 - 2), button.inner - size - 20)
        end)
    end
    for _, id in ipairs(H.Rest("cozyBag", used)) do button.Add(id) end
    local cards = { guide, button }
    U.OnRefresh(w, function() w:SetHeight(H.Columns(w, cards, 0, 2) + 4) end)
end)
