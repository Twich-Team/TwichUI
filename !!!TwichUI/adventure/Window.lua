-- Adventure Center window: one shell, a navigation rail and six pages. Pages register here and are built the first time
-- they are shown; a hidden page never renders. The Group Finder page hosts the existing Group Finder browser unchanged.
local R = TwichUI
local A = R.Adventure
local UI = A.UI
local W = { pages = {}, order = {} }
A.Window = W

local WIDTH, HEIGHT, HEADER, RAIL, FOOTER = 1124, 712, 52, 164, 30
W.CONTENT_X, W.CONTENT_Y = 188, 58
W.CONTENT_W, W.CONTENT_H = WIDTH - 188 - 12, HEIGHT - 58 - FOOTER - 6
local f
local function CL() return R.CraftLook end
local function L() return R.Look end
local TEX = R.PATH .. [[media\textures\]]

-- page: { label, icon, Build(host), Render(dirty), Shown(arg)? }
function W.Register(id, page)
    page.id = id
    W.pages[id] = page
    W.order[#W.order + 1] = id
end

local function Fit()
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    f:SetScale(math.max(.55, math.min(1, (width - 28) / WIDTH, (height - 28) / HEIGHT)))
end

local function NavItem(i, id)
    local page = W.pages[id]
    local b = CreateFrame("Button", nil, f.rail)
    b:SetSize(RAIL - 8, 38); b:SetPoint("TOPLEFT", 4, -8 - (i - 1) * 41)
    CL().NavItem(b)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(22, 22); b.icon:SetPoint("LEFT", 12, 0); b.icon:SetTexture(page.icon)
    b.text = UI.Text(b, 15, true); b.text:SetPoint("LEFT", 42, 0); b.text:SetPoint("RIGHT", -24, 0); UI.Set(b.text, page.label)
    b.count = UI.Text(b, 12, false, UI.MUTED); b.count:SetPoint("RIGHT", -10, 0); b.count:SetJustifyH("RIGHT")
    b:SetScript("OnEnter", function(self) if self.hover then self.hover:SetAlpha(1) end end)
    b:SetScript("OnLeave", function(self) if self.hover then self.hover:SetAlpha(0) end end)
    b:SetScript("OnClick", function() W.Open(id) end)
    if page.tip then UI.Tip(b, page.label, page.tip) end
    f.nav[id] = b
end

local function Build()
    if f then return end
    f = CreateFrame("Frame", "TwichUIAdventureCenter", UIParent); W.frame = f
    f:SetSize(WIDTH, HEIGHT); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
    f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:Hide()
    f.shell = R.FrameLook.Shell(f)
    -- Header: crest, title, where the character is, and the always-there actions.
    -- on a layer above the shell's own frames (a texture on `f` itself sits under them)
    local header = CreateFrame("Frame", nil, f); header:SetAllPoints(); header:SetFrameLevel(f:GetFrameLevel() + 2); f.header = header
    f.crest = header:CreateTexture(nil, "OVERLAY"); f.crest:SetTexture(R.PATH .. [[media\icon]]); f.crest:SetSize(40, 40); f.crest:SetPoint("TOPLEFT", 14, -6)
    f.title = UI.Text(f, 23, true); f.title:SetPoint("TOPLEFT", 62, -7); f.title:SetSize(320, 26); f.title:SetText("Adventure Center")
    f.sub = UI.Text(f, 12, false, UI.MUTED); f.sub:SetPoint("TOPLEFT", 63, -32); f.sub:SetSize(360, 14); f.sub:SetText("TwichUI · World of Warcraft Forever")
    f.where = UI.Button(f, "", 560, 13, 300, 27, function() if A.Tracker then A.Tracker.Toggle() end end)
    UI.Tip(f.where, "Current run", function()
        local run = A.Runs.Current()
        if not run then return "Not in a tracked run. The tracker starts by itself in party dungeons and raids." end
        return "Click to show or hide the run tracker."
    end)
    f.settings = UI.Button(f, "Settings", 872, 13, 92, 27, function() W.Hide(); if R.OpenSettings then R:OpenSettings("adventure") end end)
    f.close = R.FrameLook.Close(f, function() W.Hide() end); f.close:SetPoint("TOPRIGHT", -13, -12); f.close:SetSize(24, 24)
    CL().Window(f, f.shell, { header = HEADER, title = f.title })
    -- Navigation rail
    f.rail = UI.Panel(f, "walnut"); f.rail:SetPoint("TOPLEFT", 12, -W.CONTENT_Y); f.rail:SetSize(RAIL, HEIGHT - W.CONTENT_Y - FOOTER - 6)
    f.nav = {}
    for i, id in ipairs(W.order) do NavItem(i, id) end
    f.railNote = UI.Text(f.rail, 11, false, UI.MUTED, true); f.railNote:SetPoint("BOTTOMLEFT", 12, 10); f.railNote:SetSize(RAIL - 22, 46)
    f.railNote:SetJustifyV("BOTTOM")
    f.railNote:SetText("Ratings, notes and wishlist stay on this computer. Nothing is shared.")
    -- Content and footer
    f.content = CreateFrame("Frame", nil, f); f.content:SetPoint("TOPLEFT", W.CONTENT_X, -W.CONTENT_Y); f.content:SetSize(W.CONTENT_W, W.CONTENT_H)
    f.footer = UI.Text(f, 11, false, UI.MUTED); f.footer:SetPoint("BOTTOMLEFT", W.CONTENT_X, 12); f.footer:SetSize(W.CONTENT_W, 14)
    f.held = UI.Text(f, 12, false, UI.AMBER, true); f.held:SetPoint("BOTTOMRIGHT", -16, 10); f.held:SetSize(520, 16); f.held:SetJustifyH("RIGHT")
    f:SetScript("OnHide", function() UI.CloseMenu(); if W.page and W.pages[W.page].Hidden then W.pages[W.page].Hidden() end end)
    f:SetScript("OnShow", function() Fit() end)
    tinsert(UISpecialFrames, "TwichUIAdventureCenter")
end

local function PaintChrome()
    local run = A.Runs.Current()
    if run then
        local killed, required = A.Runs.Progress(run)
        -- outside the instance the run is kept (re-entry continues it), and the chip says so in words
        f.where:SetText(UI.Plain(run.name) .. (required > 0 and (" · " .. killed .. "/" .. required .. " bosses") or "")
            .. (A.Runs.inside and (" · " .. UI.Duration(A.Runs.Elapsed(run))) or " · outside"))
    else
        f.where:SetText("Not in a run")
    end
    local wished = 0
    for _ in pairs(A.Store.DB().wishlist) do wished = wished + 1 end
    if f.nav.loot then f.nav.loot.count:SetText(wished > 0 and tostring(wished) or "") end
    local players = 0
    for _ in pairs(A.Store.DB().players) do players = players + 1 end
    if f.nav.players then f.nav.players.count:SetText(players > 0 and tostring(players) or "") end
    f.footer:SetText(UI.Plain(A.Store.CharKey()) .. " · reference data: " .. A.Content.SOURCE)
    f.held:SetShown(A.Store.held)
    if A.Store.held then
        f.held:SetText("Saved records are from a newer TwichUI or could not be read; they are left untouched and nothing is saved this session.")
    end
end

function W.Render(dirty)
    if not f or not f:IsShown() then return end
    PaintChrome()
    local page = W.pages[W.page]
    if page and page.host and page.Render then page.Render(dirty or {}) end
end

function W.Open(id, arg)
    if not A.active then return false end
    Build()
    id = W.pages[id] and id or W.page or "overview"
    if W.page and W.page ~= id and W.pages[W.page].host then
        local old = W.pages[W.page]
        if old.Hidden then old.Hidden() end
        old.host:Hide()
    end
    W.page = id
    local page = W.pages[id]
    if not page.host then
        page.host = CreateFrame("Frame", nil, f.content); page.host:SetAllPoints()
        page.Build(page.host)
    end
    for pid, b in pairs(f.nav) do b.sel:SetShown(pid == id); b.text:SetTextColor(unpack(pid == id and UI.IVORY or UI.MUTED)) end
    f:Show(); f:Raise()
    page.host:Show()
    if page.Shown then page.Shown(arg) end
    W.Render({ open = true })
    return true
end
function W.Hide() if f then f:Hide() end end
function W.IsShown() return f ~= nil and f:IsShown() end
function W.Frame() return f end

---------------------------------------------------------------------------
-- Recommendation cards (Overview and the Group Finder page share them)
---------------------------------------------------------------------------
-- The Group Finder activities that list this instance (by the client's map ID, else its exact name).
function W.ActivitiesFor(inst)
    local out = {}
    if not (R.GroupFinder and R.GroupFinder.GetActivities) then return out end
    for _, activity in ipairs(R.GroupFinder.GetActivities()) do
        local match = A.Recommend.ForActivity(activity)
        if match and (match.id == inst.id or match.instance and match.instance == inst.instance) then out[activity.id] = true end
    end
    return out
end
function W.FindGroups(inst)
    local ids = W.ActivitiesFor(inst)
    if not next(ids) then
        R.Print("%s has no Group Finder activity on this client.", UI.Plain(inst.name))
        return W.Open("groupFinder")
    end
    W.Open("groupFinder")
    if R.GroupFinder.SetActivities then R.GroupFinder.SetActivities(ids, false) end
end

function W.Card(parent, width, height, compact)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(width, height)
    CL().PanelFace(c, "walnut")
    c.art = c:CreateTexture(nil, "ARTWORK"); c.art:SetSize(height - 16, height - 16); c.art:SetPoint("TOPLEFT", 8, -8)
    c.name = UI.Text(c, compact and 14 or 16, true); c.name:SetPoint("TOPLEFT", height, -8); c.name:SetPoint("RIGHT", -30, 0)
    c.why = UI.Text(c, 12, false, UI.MUTED, true); c.why:SetPoint("TOPLEFT", height, compact and -27 or -30); c.why:SetPoint("RIGHT", -8, 0)
    c.why:SetHeight(height - (compact and 33 or 64)); c.why:SetJustifyV("TOP")
    c.star = c:CreateTexture(nil, "OVERLAY"); c.star:SetSize(14, 14); c.star:SetPoint("TOPRIGHT", -26, -10); c.star:SetTexture(UI.STAR); c.star:SetTexCoord(0, .5, 0, .5)
    c.wish = UI.Text(c, 12, false, UI.GOLD); c.wish:SetPoint("LEFT", c.star, "RIGHT", 2, 0)
    if not compact then
        c.find = UI.Button(c, "Find group", height, height - 32, 104, 24, function() if c.entry then W.FindGroups(c.entry.instance) end end)
        c.journal = UI.Button(c, "Journal", height + 110, height - 32, 84, 24, function() if c.entry then W.Open("journal", c.entry.instance.id) end end)
    end
    c:SetScript("OnClick", function() if c.entry then if compact then W.FindGroups(c.entry.instance) else W.Open("journal", c.entry.instance.id) end end end)
    UI.Tip(c, function() return c.entry and c.entry.instance.name end, function()
        if not c.entry then return nil end
        local lines = {}
        for _, reason in ipairs(c.entry.reasons) do lines[#lines + 1] = "• " .. reason end
        if c.entry.fits then lines[#lines + 1] = "• Suits your level" end
        lines[#lines + 1] = compact and "Click: show groups for this dungeon (then Search)." or "Click: open its journal page."
        return table.concat(lines, "\n")
    end)
    function c:SetEntry(entry)
        self.entry = entry
        self:SetShown(entry ~= nil)
        if not entry then return end
        local inst = entry.instance
        self.art:SetTexture(UI.Art(inst, 64))
        UI.Set(self.name, inst.name)
        local why = table.concat(entry.reasons, " · ")
        if entry.fits then why = why .. " · suits your level" end
        UI.Set(self.why, why)
        self.star:SetShown(entry.wish > 0); self.wish:SetText(entry.wish > 0 and tostring(entry.wish) or "")
    end
    return c
end

---------------------------------------------------------------------------
-- Overview
---------------------------------------------------------------------------
local O = {}
W.Register("overview", { label = "Overview", icon = TEX .. "twichui-broker-compass",
    tip = "Where to go next and why, your current or last run, and what is waiting in your wishlist, readiness and journal.",
    Build = function(host)
        O.title = UI.Text(host, 18, true); O.title:SetPoint("TOPLEFT", 4, -2); O.title:SetText("Recommended for you")
        O.hint = UI.Text(host, 12, false, UI.MUTED); O.hint:SetPoint("TOPLEFT", 4, -24); O.hint:SetSize(600, 14)
        O.hint:SetText("From your wishlist, unfinished quests in your log and reputation rewards you have not reached.")
        O.cards = {}
        for i = 1, 4 do
            local c = W.Card(host, 298, 112)
            c:SetPoint("TOPLEFT", ((i - 1) % 2) * 306, -44 - math.floor((i - 1) / 2) * 120)
            O.cards[i] = c
        end
        O.none = UI.Text(host, 14, true, UI.MUTED, true); O.none:SetPoint("TOPLEFT", 20, -70); O.none:SetSize(560, 120); O.none:SetJustifyH("CENTER")
        O.browse = UI.Button(host, "Open the Loot Index", 200, 196, 200, 26, function() W.Open("loot") end, "confirmation")
        O.more = UI.Text(host, 12, false, UI.MUTED, true); O.more:SetPoint("TOPLEFT", 14, -180); O.more:SetSize(580, 60); O.more:SetJustifyV("TOP")
        O.more:SetText("More suggestions appear as you star items in the Loot Index or Journal, pick up dungeon quests, or work toward a reputation reward. Each one says why it is here.")
        -- Current or last run
        O.runPanel = UI.Panel(host, "espresso"); O.runPanel:SetPoint("TOPLEFT", 0, -294); O.runPanel:SetSize(604, 120)
        O.runTitle = UI.Text(O.runPanel, 16, true); O.runTitle:SetPoint("TOPLEFT", 14, -10); O.runTitle:SetSize(420, 20)
        O.runState = UI.Text(O.runPanel, 12, false, UI.MUTED); O.runState:SetPoint("TOPRIGHT", -14, -13); O.runState:SetJustifyH("RIGHT"); O.runState:SetSize(160, 14)
        O.runLine = UI.Text(O.runPanel, 13, false, UI.IVORY, true); O.runLine:SetPoint("TOPLEFT", 14, -36); O.runLine:SetSize(576, 40); O.runLine:SetJustifyV("TOP")
        O.runSummary = UI.Button(O.runPanel, "Run summary", 14, 84, 120, 24, function() if O.run and A.Tracker then A.Tracker.ShowSummary(O.run) end end)
        O.runRate = UI.Button(O.runPanel, "Rate group…", 140, 84, 112, 24, function() if O.run then W.Open("players", { run = O.run.id }) end end)
        O.runTracker = UI.Button(O.runPanel, "Show tracker", 258, 84, 112, 24, function() if A.Tracker then A.Tracker.Toggle() end end)
        -- Recent runs
        O.histTitle = UI.Text(host, 15, true); O.histTitle:SetPoint("TOPLEFT", 4, -424); O.histTitle:SetText("Recent runs")
        O.history = UI.List(host, 0, 446, 604, 172, { rowHeight = 28,
            build = function(row)
                row.art = row:CreateTexture(nil, "ARTWORK"); row.art:SetSize(22, 22); row.art:SetPoint("LEFT", 6, 0)
                row.name = UI.Text(row, 13); row.name:SetPoint("LEFT", 34, 0); row.name:SetWidth(220)
                row.state = UI.Text(row, 12, false, UI.MUTED); row.state:SetPoint("LEFT", 258, 0); row.state:SetWidth(150)
                row.time = UI.Text(row, 12, false, UI.MUTED); row.time:SetPoint("LEFT", 410, 0); row.time:SetWidth(70)
                row.when = UI.Text(row, 12, false, UI.MUTED); row.when:SetPoint("RIGHT", -8, 0); row.when:SetJustifyH("RIGHT"); row.when:SetWidth(100)
            end,
            paint = function(row, run)
                row.art:SetTexture(UI.Art(A.Runs.Content(run), 32))
                UI.Set(row.name, run.name)
                local killed, required, _, extra = A.Runs.Progress(run)
                local state = run.state == "active" and "In progress" or run.state == "complete" and "Complete" or run.state == "partial" and "Partial clear" or "No bosses"
                row.state:SetText(state .. (required > 0 and (" · " .. killed .. "/" .. required) or "") .. (extra > 0 and (" +" .. extra) or ""))
                row.time:SetText(UI.Duration(A.Runs.Elapsed(run)))
                row.when:SetText(UI.Ago(run.last or run.started))
            end,
            click = function(run) if A.Tracker then A.Tracker.ShowSummary(run) end end })
        -- Right column
        local x = 620
        O.wishPanel = UI.Panel(host, "espresso"); O.wishPanel:SetPoint("TOPLEFT", x, -44); O.wishPanel:SetSize(304, 188)
        O.wishTitle = UI.Text(O.wishPanel, 15, true); O.wishTitle:SetPoint("TOPLEFT", 12, -10); O.wishTitle:SetText("Wishlist")
        O.wishLines = UI.Text(O.wishPanel, 12, false, UI.IVORY, true); O.wishLines:SetPoint("TOPLEFT", 12, -34); O.wishLines:SetSize(280, 116); O.wishLines:SetJustifyV("TOP")
        O.wishOpen = UI.Button(O.wishPanel, "Loot Index", 12, 154, 110, 24, function() W.Open("loot", { wished = true }) end)
        O.prepPanel = UI.Panel(host, "espresso"); O.prepPanel:SetPoint("TOPLEFT", x, -240); O.prepPanel:SetSize(304, 150)
        O.prepTitle = UI.Text(O.prepPanel, 15, true); O.prepTitle:SetPoint("TOPLEFT", 12, -10); O.prepTitle:SetText("Readiness")
        O.prepLines = UI.Text(O.prepPanel, 12, false, UI.IVORY, true); O.prepLines:SetPoint("TOPLEFT", 12, -34); O.prepLines:SetSize(280, 78); O.prepLines:SetJustifyV("TOP")
        O.prepOpen = UI.Button(O.prepPanel, "Open Readiness", 12, 116, 130, 24, function() W.Open("readiness") end)
        O.partyPanel = UI.Panel(host, "espresso"); O.partyPanel:SetPoint("TOPLEFT", x, -398); O.partyPanel:SetSize(304, 220)
        O.partyTitle = UI.Text(O.partyPanel, 15, true); O.partyTitle:SetPoint("TOPLEFT", 12, -10); O.partyTitle:SetText("Your group")
        O.partyLines = UI.Text(O.partyPanel, 12, false, UI.IVORY, true); O.partyLines:SetPoint("TOPLEFT", 12, -34); O.partyLines:SetSize(280, 146); O.partyLines:SetJustifyV("TOP")
        O.partyOpen = UI.Button(O.partyPanel, "Player Journal", 12, 186, 130, 24, function() W.Open("players") end)
    end,
    Render = function()
        local top = A.Recommend.Top(4)
        for i, c in ipairs(O.cards) do c:SetEntry(top[i]) end
        O.none:SetShown(#top == 0); O.browse:SetShown(#top == 0); O.more:SetShown(#top > 0 and #top <= 2)
        O.none:SetText("No recommendations yet. Star items you want in the Loot Index, or pick up dungeon quests: suggestions only appear with a reason you can check.")
        -- Run
        local run = A.Runs.Current() or A.Runs.History(nil, 1)[1]
        O.run = run
        if run then
            local killed, required, _, extra = A.Runs.Progress(run)
            UI.Set(O.runTitle, run.name)
            O.runState:SetText(run.state == "active" and "In progress" or ("Ended " .. UI.Ago(run.ended or run.last)))
            local wishLeft = A.Runs.WishRemaining(run)
            local parts = { (required > 0 and (killed .. " of " .. required .. " bosses") or "Boss list unknown for this instance") .. (extra > 0 and (" (+" .. extra .. " other)") or ""),
                UI.Duration(A.Runs.Elapsed(run)), UI.Money(run.gold) .. " looted", run.deaths .. (run.deaths == 1 and " death" or " deaths"),
                #run.loot .. (#run.loot == 1 and " item seen" or " items seen") }
            if wishLeft > 0 then parts[#parts + 1] = wishLeft .. " wishlist drops still possible" end
            O.runLine:SetText(table.concat(parts, " · "))
            O.runSummary:Show(); O.runRate:SetShown(#run.party > 0); O.runTracker:SetShown(run.state == "active")
        else
            O.runTitle:SetText("No runs yet"); O.runState:SetText("")
            O.runLine:SetText("Enter a party dungeon or raid and the tracker starts by itself: bosses, time, gold, deaths and loot.")
            O.runSummary:Hide(); O.runRate:Hide(); O.runTracker:Hide()
        end
        O.history:SetData(A.Runs.History(nil, 30), "Finished runs appear here.")
        -- Wishlist
        local by, lines, total = A.Loot.WishedByInstance(), {}, 0
        local list = {}
        for id, t in pairs(by) do list[#list + 1] = { inst = A.Content.Instance(id), n = t.count } end
        table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return (a.inst and a.inst.name or "") < (b.inst and b.inst.name or "") end)
        for i, e in ipairs(list) do if i <= 6 then lines[#lines + 1] = e.n .. " · " .. UI.Plain(e.inst and e.inst.name or "?") end end
        for _ in pairs(A.Store.DB().wishlist) do total = total + 1 end
        O.wishTitle:SetText("Wishlist · " .. total)
        O.wishLines:SetText(#lines > 0 and table.concat(lines, "\n") or "Nothing starred yet. Use the star beside any item in the Loot Index or the Journal.")
        -- Readiness
        local id, profile = A.Readiness.Active()
        if profile then
            local e = A.Readiness.Evaluate(profile)
            local text = UI.Plain(profile.name) .. "\n" .. (e.percent and (e.percent .. "% · " .. e.met .. " of " .. e.required .. " required ready") or "No required items")
            if #e.withdraw > 0 then text = text .. "\n" .. #e.withdraw .. " to take from the bank" end
            if #e.shop > 0 then text = text .. "\n" .. #e.shop .. " to buy or make" end
            O.prepLines:SetText(text)
        else
            O.prepLines:SetText("No profile yet. Start from a template, then edit the counts to suit you.")
        end
        -- Party
        local ratings = A.Players.PartyRatings()
        local n = GetNumGroupMembers and A.Ids.Plain(GetNumGroupMembers()) or 0
        if type(n) ~= "number" or n <= 1 then
            O.partyLines:SetText("Not in a group. People you run with appear in your Player Journal when a run ends.")
        else
            local text = {}
            for _, p in ipairs(ratings) do
                text[#text + 1] = UI.Plain(p.name or p.key) .. " · " .. (p.rating and (p.rating .. "/5") or "not rated") .. " · " .. p.runs .. (p.runs == 1 and " run" or " runs")
            end
            local others = n - 1 - #ratings
            if others > 0 then text[#text + 1] = others .. (others == 1 and " other member is" or " other members are") .. " new to your journal." end
            O.partyLines:SetText(table.concat(text, "\n"))
        end
    end })

---------------------------------------------------------------------------
-- Group Finder: recommendation strip above the existing browser
---------------------------------------------------------------------------
local G = {}
W.Register("groupFinder", { label = "Group Finder", icon = TEX .. "place-dungeon",
    tip = "The TwichUI Group Finder, with dungeons worth your time above it. Joining and listing stay Blizzard's own.",
    Build = function(host)
        G.strip = CreateFrame("Frame", nil, host); G.strip:SetPoint("TOPLEFT"); G.strip:SetSize(W.CONTENT_W, 96)
        G.title = UI.Text(G.strip, 15, true); G.title:SetPoint("TOPLEFT", 4, -2); G.title:SetText("Recommended")
        G.hint = UI.Text(G.strip, 12, false, UI.MUTED); G.hint:SetPoint("LEFT", G.title, "RIGHT", 10, 0); G.hint:SetSize(470, 14)
        G.hint:SetText("Click a card to narrow the search to that dungeon, then Search.")
        G.native = UI.Button(G.strip, "Blizzard Browse", 770, 0, 142, 24, function() if R.GroupFinder.ReturnToNative then R.GroupFinder.ReturnToNative() end end)
        UI.Tip(G.native, "Blizzard Browse", "Opens Blizzard's own Group Finder, where listing and signing up happen.")
        G.cards = {}
        for i = 1, 4 do
            local c = W.Card(G.strip, 224, 66, true)
            c:SetPoint("TOPLEFT", (i - 1) * 230, -26)
            G.cards[i] = c
        end
        G.none = UI.Text(G.strip, 13, false, UI.MUTED, true); G.none:SetPoint("TOPLEFT", 4, -34); G.none:SetSize(880, 40)
        G.host = CreateFrame("Frame", nil, host); G.host:SetPoint("TOPLEFT", 0, -102); G.host:SetSize(W.CONTENT_W - 16, 505)
        G.combat = UI.Text(G.host, 15, true, UI.MUTED, true); G.combat:SetPoint("CENTER"); G.combat:SetSize(500, 60); G.combat:SetJustifyH("CENTER")
    end,
    Shown = function()
        local shown = A.Store.Get("badgeRecommend")
        G.strip:SetShown(shown)
        G.host:ClearAllPoints(); G.host:SetPoint("TOPLEFT", 0, shown and -102 or -40)
        local ok, why = R.GroupFinder.Open(G.host)
        G.combat:SetShown(not ok)
        G.combat:SetText(UI.Plain(why or "The Group Finder is unavailable on this client."))
    end,
    Hidden = function() if R.GroupFinder.Window and R.GroupFinder.Window.IsEmbedded and R.GroupFinder.Window.IsEmbedded() then R.GroupFinder.OnWindowHidden() end end,
    Render = function()
        if not G.strip:IsShown() then return end
        local top = A.Recommend.Top(4)
        for i, c in ipairs(G.cards) do c:SetEntry(top[i]) end
        G.none:SetShown(#top == 0)
        G.none:SetText("Nothing to recommend yet: star drops in the Loot Index or pick up dungeon quests. You can hide this strip in Settings.")
    end })
