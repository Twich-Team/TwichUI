-- Adventure Center: the run tracker (a compact strip while you are in a party dungeon or raid) and the run summary card.
-- Bosses are medallions in the instance's order; a defeated boss is crossed out, dimmed and says "Defeated" in its
-- tooltip, so the state never rests on colour alone. Gold is loot money only (vendors, mail, trade, bank and the
-- Auction House are excluded). Experience appears only where the client reports it.
local R = TwichUI
local A = R.Adventure
local UI = A.UI
local Store, Runs = A.Store, A.Runs
local T = {}
A.Tracker = T

local MEDAL = R.PATH .. [[media\style-v2\round-raised]]
local ICON = { time = R.PATH .. [[media\loot\hourglass-small]], gold = R.PATH .. [[media\npcs\coins-small]],
    deaths = R.PATH .. [[media\partydeath\tombstone]], wish = UI.STAR, loot = R.PATH .. [[media\loot\chest-small]],
    xp = R.PATH .. [[media\loot\upgrade-small]] }
local STATS = { { "time", "statTime" }, { "gold", "statGold" }, { "deaths", "statDeaths" }, { "wish", "statWishlist" }, { "loot", "statLoot" }, { "xp", "statXP" } }
local MAX_BOSSES = 14
local f, card, ticker
local userHidden = {}       -- run id -> hidden by the player for this session
local summaryShown = {}     -- run id -> the summary card was shown this session
local wasInside = false

---------------------------------------------------------------------------
-- Placement
---------------------------------------------------------------------------
local function Place()
    f:ClearAllPoints()
    f:SetScale(Store.Get("trackerScale"))
    local x, y = Store.Get("trackerX"), Store.Get("trackerY")
    if x and y then f:SetPoint("CENTER", UIParent, "CENTER", x, y)
    else f:SetPoint("TOP", UIParent, "TOP", 0, -96) end
end
local function SavePlace()
    local cx, cy = f:GetCenter()
    if not cx then return end
    local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x = math.floor(cx - UIParent:GetWidth() / s / 2 + .5)
    local y = math.floor(cy - UIParent:GetHeight() / s / 2 + .5)
    Store.Set("trackerX", math.max(-4000, math.min(4000, x)))
    Store.Set("trackerY", math.max(-4000, math.min(4000, y)))
end
function T.ResetPosition()
    Store.Set("trackerX", false); Store.Set("trackerY", false)
    if f then Place() end
end

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------
local function Medal(i)
    local m = CreateFrame("Frame", nil, f.bosses)
    m:SetSize(28, 28)
    m.disc = m:CreateTexture(nil, "ARTWORK"); m.disc:SetAllPoints(); m.disc:SetTexture(MEDAL); m.disc:SetVertexColor(.62, .46, .27)
    m.num = UI.Text(m, 13, true); m.num:SetPoint("CENTER", 0, 0); m.num:SetJustifyH("CENTER")
    m.strike = R.Look.Solid(m, "OVERLAY", { .93, .78, .46 }, 1); m.strike:SetSize(32, 2); m.strike:SetPoint("CENTER")
    if m.strike.SetRotation then m.strike:SetRotation(math.rad(-45)) end
    m.done = m:CreateTexture(nil, "OVERLAY", nil, 2); m.done:SetSize(12, 12); m.done:SetPoint("BOTTOMRIGHT", 3, -3); m.done:SetTexture(UI.DONE)
    m:EnableMouse(true)
    m:SetScript("OnEnter", function(self)
        if not self.boss or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(self.boss.index .. ". " .. UI.Plain(self.boss.name), 1, .94, .80)
        GameTooltip:AddLine(self.kill and ("Defeated " .. date("%H:%M", self.kill.t)) or "Not defeated yet", .85, .80, .70)
        if self.boss.optional then GameTooltip:AddLine("Optional: not needed for a full clear.", .68, .63, .54) end
        if self.boss.rare then GameTooltip:AddLine("Rare: may not appear in every run.", .68, .63, .54) end
        if self.wish and self.wish > 0 then GameTooltip:AddLine(self.wish .. (self.wish == 1 and " wishlist item" or " wishlist items") .. " can drop here.", .86, .70, .40) end
        GameTooltip:Show()
    end)
    m:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    m.wishMark = m:CreateTexture(nil, "OVERLAY", nil, 3); m.wishMark:SetSize(11, 11); m.wishMark:SetPoint("TOPRIGHT", 3, 3); m.wishMark:SetTexture(UI.STAR); m.wishMark:SetTexCoord(0, .5, 0, .5)
    m:SetPoint("LEFT", (i - 1) * 31, 0)
    return m
end

local function Stat(id)
    local s = CreateFrame("Frame", nil, f)
    s:SetSize(60, 20)
    s.icon = s:CreateTexture(nil, "ARTWORK"); s.icon:SetSize(16, 16); s.icon:SetPoint("LEFT"); s.icon:SetTexture(ICON[id])
    if id == "wish" then s.icon:SetTexCoord(0, .5, 0, .5) end
    s.text = UI.Text(s, 13); s.text:SetPoint("LEFT", 19, 0)
    s:EnableMouse(true)
    UI.Tip(s, function(self) return self.title end, function(self) return self.body end)
    return s
end

local function Menu(anchor)
    local run = Runs.Current()
    UI.Menu(anchor, "Run tracker", {
        { text = Store.Get("trackerLocked") and "Unlock position" or "Lock position", action = function() Store.Set("trackerLocked", not Store.Get("trackerLocked")) end },
        { text = "Compact", checked = Store.Get("trackerCompact"), action = function() Store.Set("trackerCompact", not Store.Get("trackerCompact")); T.Update({}) end },
        { text = "Reset position", action = T.ResetPosition },
        { text = "Run summary so far", disabled = run == nil, action = function() if run then T.ShowSummary(run) end end },
        { text = "Hide for this run", action = function() if run then userHidden[run.id] = true end; T.Update({}) end },
        { text = "Adventure Center", action = function() A.Open("overview") end },
        { text = "Tracker settings", action = function() if R.OpenSettings then R:OpenSettings("adventure") end end },
    }, 210)
end

local function Build()
    if f then return end
    f = CreateFrame("Frame", "TwichUIAdventureTracker", UIParent)
    f:SetSize(520, 64); f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not Store.Get("trackerLocked") then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePlace() end)
    f:SetScript("OnMouseUp", function(self, button) if button == "RightButton" then Menu(self) end end)
    R.CraftLook.PanelFace(f, "walnut")
    f.art = f:CreateTexture(nil, "ARTWORK"); f.art:SetSize(40, 40); f.art:SetPoint("TOPLEFT", 10, -12)
    f.name = UI.Text(f, 15, true); f.name:SetPoint("TOPLEFT", 58, -8); f.name:SetSize(190, 18)
    f.progress = UI.Text(f, 12, false, UI.GOLD); f.progress:SetPoint("TOPLEFT", 58, -27); f.progress:SetSize(190, 14)
    f.note = UI.Text(f, 11, false, UI.MUTED); f.note:SetPoint("TOPLEFT", 58, -43); f.note:SetSize(190, 13)
    f.bar = UI.Progress(f, 184, 4); f.bar:SetPoint("TOPLEFT", 58, -58)
    f.bosses = CreateFrame("Frame", nil, f); f.bosses:SetSize(MAX_BOSSES * 31, 30); f.bosses:SetPoint("TOPLEFT", 252, -6)
    f.medals = {}
    for i = 1, MAX_BOSSES do f.medals[i] = Medal(i) end
    f.extra = UI.Text(f.bosses, 12, false, UI.MUTED); f.extra:SetWidth(60)
    f.stats = {}
    for _, s in ipairs(STATS) do f.stats[s[1]] = Stat(s[1]) end
    f.menu = UI.IconButton(f, R.PATH .. [[media\loot\gear-small]], 16, function(self) Menu(self) end, "Tracker options", "Lock, compact, hide for this run, summary. Right-click the tracker for the same menu.")
    f.menu:SetPoint("TOPRIGHT", -8, -8)
    f:Hide()
    Place()
end

---------------------------------------------------------------------------
-- Painting
---------------------------------------------------------------------------
local function Wanted(run)
    return A.active and run and run.state == "active" and Runs.inside and Store.Get("trackerShown") and not userHidden[run.id]
end

local function Tick()
    if not f or not f:IsShown() then return end
    local run = Runs.Current()
    if run and f.stats.time:IsShown() then f.stats.time.text:SetText(UI.Duration(Runs.Elapsed(run))) end
end
local function StartTicker()
    if ticker or not (C_Timer and C_Timer.NewTicker) then return end
    ticker = C_Timer.NewTicker(1, R.Perf.Wrap("adventure.trackerTick", Tick))
end
local function StopTicker() if ticker then ticker:Cancel(); ticker = nil end end
function T.TickerActive() return ticker ~= nil end

local function Paint(run)
    local compact = Store.Get("trackerCompact")
    local inst = Runs.Content(run)
    local killed, required, total, extra = Runs.Progress(run)
    f.art:SetTexture(UI.Art(inst, 64))
    UI.Set(f.name, run.name)
    f.progress:SetText(required > 0 and (killed .. "/" .. required .. " bosses" .. (killed >= required and " · complete" or "")) or "Boss list unknown")
    f.bar:SetValue(required > 0 and killed / required or 0, required > 0 and killed >= required and UI.GREEN or UI.GOLD)
    local notes = {}
    if run.flags.resumed then notes[#notes + 1] = run.flags.resumed == "reload" and "resumed after reload" or "re-entered" end
    if run.flags.afterInferredReset then notes[#notes + 1] = "new run after a reset" end
    if run.wipes and run.wipes > 0 then notes[#notes + 1] = run.wipes .. (run.wipes == 1 and " wipe" or " wipes") end
    f.note:SetText(table.concat(notes, " · "))
    -- Medallions
    local wished = inst and A.Loot.WishedByInstance()[inst.id]
    local shown = 0
    f.bosses:SetShown(not compact)
    for i, m in ipairs(f.medals) do
        local boss = inst and inst.bosses[i]
        m:SetShown(boss ~= nil and not compact)
        if boss then
            shown = i
            local kill = run.kills[boss.key]
            m.boss, m.kill = boss, kill
            m.num:SetText(tostring(i))
            m.disc:SetDesaturated(kill ~= nil); m.disc:SetVertexColor(kill and .45 or .62, kill and .42 or .46, kill and .38 or .27)
            m.num:SetTextColor(unpack(kill and UI.MUTED or UI.IVORY))
            m.strike:SetShown(kill ~= nil); m.done:SetShown(kill ~= nil)
            m:SetAlpha((boss.optional or boss.rare) and not kill and .7 or 1)
            local n = 0
            if wished and wished.bosses[boss.key] then for _ in pairs(wished.bosses[boss.key]) do n = n + 1 end end
            m.wish = n; m.wishMark:SetShown(n > 0 and not kill)
        end
    end
    f.extra:ClearAllPoints(); f.extra:SetPoint("LEFT", shown * 31 + 2, 0)
    f.extra:SetText(extra > 0 and ("+" .. extra .. " other") or (shown == 0 and "Bosses appear as you defeat them" or ""))
    if shown == 0 then f.extra:SetWidth(220) else f.extra:SetWidth(80) end
    -- Stats
    local x = 252
    local y = compact and -22 or -42
    local wishLeft = Runs.WishRemaining(run)
    local values = {
        time = { UI.Duration(Runs.Elapsed(run)), "Time in this run", "From entering the instance. A reload or a short trip out continues the same run." },
        gold = { UI.Money(run.gold), "Gold looted", "Money looted in this run. Vendor sales, mail, trades, the bank and the Auction House are never counted." },
        deaths = { tostring(run.deaths), "Your deaths", "How many times you died in this run." },
        wish = { tostring(wishLeft), "Wishlist drops still possible", "Items on your wishlist whose boss you have not defeated yet in this run." },
        loot = { tostring(#run.loot), "Items seen", "Item drops you saw in this run (yours and your group's), from loot messages." },
        xp = { run.xpKnown and tostring(run.xp) or "—", "Experience", run.xpKnown and "Experience gained in this run." or "No experience reported yet." },
    }
    for _, s in ipairs(STATS) do
        local stat = f.stats[s[1]]
        local on = Store.Get(s[2])
        stat:SetShown(on)
        if on then
            local v = values[s[1]]
            stat.text:SetText(v[1]); stat.title, stat.body = v[2], v[3]
            stat:SetWidth(math.max(40, stat.text:GetStringWidth() + 24))
            stat:ClearAllPoints(); stat:SetPoint("TOPLEFT", x, y)
            x = x + stat:GetWidth() + 10
        end
    end
    local width = math.max(compact and 260 or 520, x + 30, compact and 0 or (252 + shown * 31 + 90))
    f:SetSize(width, compact and 52 or 68)
    f.note:SetShown(not compact); f.bar:SetShown(not compact)
end

function T.Update(dirty)
    local run = Runs.Current()
    local inside = Runs.inside == true
    -- Leaving an instance mid-run, or a run ending, offers the summary once.
    if dirty and A.active and Store.Get("summaryShown") then
        if wasInside and not inside then
            local last = run or Runs.History(nil, 1)[1]
            if last and (next(last.kills) or #last.loot > 0) and not summaryShown[last.id] then T.ShowSummary(last) end
        elseif dirty.complete and run and not summaryShown[run.id] then
            T.ShowSummary(run)
        elseif dirty["end"] then
            local last = Runs.History(nil, 1)[1]
            if last and last.state ~= "active" and next(last.kills) and not summaryShown[last.id] then T.ShowSummary(last) end
        end
    end
    wasInside = inside
    if not Wanted(run) then
        if f then f:Hide() end
        StopTicker()
        return
    end
    Build()
    if dirty and (dirty.settings or dirty.start) then Place() end
    Paint(run)
    f:Show()
    StartTicker()
end
function T.Hide()
    if f then f:Hide() end
    if card then card:Hide() end
    StopTicker()
end
-- The header button: show or hide the tracker for this run.
function T.Toggle()
    local run = Runs.Current()
    if not run then A.Open("overview"); return end
    userHidden[run.id] = not userHidden[run.id] or nil
    if not userHidden[run.id] and not Store.Get("trackerShown") then Store.Set("trackerShown", true) end
    T.Update({})
end
function T.IsShown() return f ~= nil and f:IsShown() end

---------------------------------------------------------------------------
-- Run summary
---------------------------------------------------------------------------
local function BuildCard()
    if card then return end
    card = CreateFrame("Frame", "TwichUIAdventureSummary", UIParent)
    card:SetSize(400, 372); card:SetPoint("TOP", UIParent, "TOP", 0, -170); card:SetFrameStrata("FULLSCREEN_DIALOG")   -- above the Adventure Center window (DIALOG, toplevel)
    card:SetClampedToScreen(true); card:EnableMouse(true); card:SetMovable(true); card:RegisterForDrag("LeftButton")
    card:SetScript("OnDragStart", card.StartMoving); card:SetScript("OnDragStop", card.StopMovingOrSizing)
    R.CraftLook.PanelFace(card, "walnut")
    card.title = UI.Text(card, 19, true); card.title:SetPoint("TOPLEFT", 16, -12); card.title:SetText("Run Summary")
    card.close = R.FrameLook.Close(card, function() card:Hide() end); card.close:SetPoint("TOPRIGHT", -8, -8); card.close:SetSize(22, 22)
    card.art = card:CreateTexture(nil, "ARTWORK"); card.art:SetSize(44, 44); card.art:SetPoint("TOPLEFT", 16, -40)
    card.name = UI.Text(card, 16, true); card.name:SetPoint("TOPLEFT", 68, -42); card.name:SetSize(310, 20)
    card.state = UI.Text(card, 12, false, UI.MUTED); card.state:SetPoint("TOPLEFT", 68, -64); card.state:SetSize(310, 14)
    card.rows = {}
    local labels = { "Bosses defeated", "Quests progressed", "Gold looted", "Items seen", "Your deaths", "Time", "Experience" }
    for i, label in ipairs(labels) do
        local l = UI.Text(card, 13, false, UI.MUTED); l:SetPoint("TOPLEFT", 18, -92 - (i - 1) * 21); l:SetSize(180, 18); l:SetText(label)
        local v = UI.Text(card, 13); v:SetPoint("TOPRIGHT", -18, -92 - (i - 1) * 21); v:SetSize(190, 18); v:SetJustifyH("RIGHT")
        card.rows[i] = { label = l, value = v }
    end
    card.icons = {}
    for i = 1, 10 do
        local icon = UI.ItemIcon(card, 30); icon:SetPoint("TOPLEFT", 18 + (i - 1) * 36, -246)
        icon.star = icon:CreateTexture(nil, "OVERLAY", nil, 3); icon.star:SetSize(12, 12); icon.star:SetPoint("TOPRIGHT", 3, 3); icon.star:SetTexture(UI.STAR); icon.star:SetTexCoord(0, .5, 0, .5)
        card.icons[i] = icon
    end
    card.lootNone = UI.Text(card, 12, false, UI.MUTED); card.lootNone:SetPoint("TOPLEFT", 18, -254); card.lootNone:SetSize(360, 14)
    card.party = UI.Text(card, 12, false, UI.MUTED, true); card.party:SetPoint("TOPLEFT", 18, -284); card.party:SetSize(364, 30); card.party:SetJustifyV("TOP")
    card.rate = UI.Button(card, "Rate group…", 18, 330, 130, 28, function() if card.run then card:Hide(); A.Open("players", { run = card.run.id }) end end, "confirmation")
    card.history = UI.Button(card, "Journal", 156, 330, 96, 28, function()
        local inst = card.run and Runs.Content(card.run)
        card:Hide(); A.Open("journal", inst and inst.id or nil)
    end)
    card.done = UI.Button(card, "Close", 300, 330, 82, 28, function() card:Hide() end)
    tinsert(UISpecialFrames, "TwichUIAdventureSummary")
end

function T.ShowSummary(run)
    if not run or not A.active then return end
    BuildCard()
    summaryShown[run.id] = true
    card.run = run
    local inst = Runs.Content(run)
    local killed, required, _, extra = Runs.Progress(run)
    card.art:SetTexture(UI.Art(inst, 64))
    UI.Set(card.name, run.name)
    local state = run.state == "active" and "In progress" or run.state == "complete" and "Complete" or run.state == "partial" and "Partial clear" or "No bosses defeated"
    local why = run.endReason == "reset" and " · instance reset" or run.endReason == "expired" and " · ended after an hour away" or run.endReason == "left" and " · you entered another instance" or ""
    card.state:SetText(state .. why .. " · " .. UI.Date(run.started))
    local quests = run.quests and (run.quests.total > 0 and (run.quests.done .. " of " .. run.quests.total) or "None in your log") or "Unknown"
    local mine = 0
    for _, e in ipairs(run.loot) do if e.self then mine = mine + 1 end end
    local values = {
        required > 0 and (killed .. " of " .. required .. (extra > 0 and (" (+" .. extra .. " other)") or "")) or (extra > 0 and (extra .. " (boss list unknown)") or "0"),
        quests, UI.Money(run.gold), #run.loot .. (mine > 0 and (" (" .. mine .. " yours)") or ""), tostring(run.deaths), UI.Duration(Runs.Elapsed(run)),
        run.xpKnown and tostring(run.xp) or "Not reported",
    }
    for i, row in ipairs(card.rows) do row.value:SetText(values[i]) end
    card.rows[7].label:SetShown(Store.Get("statXP")); card.rows[7].value:SetShown(Store.Get("statXP"))
    -- Loot icons: yours first, then wishlist items others received
    local loot = {}
    for _, e in ipairs(run.loot) do if e.self then loot[#loot + 1] = e end end
    for _, e in ipairs(run.loot) do if not e.self and A.Loot.IsWished(e.item) then loot[#loot + 1] = e end end
    for _, e in ipairs(run.loot) do if not e.self and not A.Loot.IsWished(e.item) then loot[#loot + 1] = e end end
    for i, icon in ipairs(card.icons) do
        local e = loot[i]
        icon:SetShown(e ~= nil)
        if e then
            icon:SetItem(e.item, e.count)
            icon.extra = (e.self and "You received it." or e.who and ("Received by " .. UI.Plain(e.who) .. ".") or "Seen in loot.")
                .. (A.Loot.IsWished(e.item) and "\nOn your wishlist." or "")
            icon.star:SetShown(A.Loot.IsWished(e.item))
        end
    end
    card.lootNone:SetShown(#loot == 0); card.lootNone:SetText("No item drops seen.")
    local names = {}
    for _, m in ipairs(run.party) do names[#names + 1] = UI.Plain(m.name or m.key) .. (m.late and " (joined late)" or "") end
    card.party:SetText(#names > 0 and ("With " .. table.concat(names, ", ") .. (Store.Get("reviewReminder") and ". Rate them while it is fresh?" or "")) or "Solo run.")
    card.rate:SetEnabled(#run.party > 0)
    card:Show(); card:Raise()
end
function T.SummaryShown() return card ~= nil and card:IsShown() end

Store.OnChange("tracker", function(key)
    if key:find("^tracker") or key:find("^stat") then if f then Place() end; T.Update({ settings = true }) end
end)
