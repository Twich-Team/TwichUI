-- Adventure Center window: one shell, a navigation rail of nine pages, a working global search and the character it is
-- for. Pages register here (in any file) and are built the first time they are shown; a hidden page never renders.
-- Layout follows docs/settings-design-system.md: 14-unit section padding, Spectral headings, painted rail icons.
local R = TwichUI
local A = R.Adventure
local UI = A.UI
local W = { pages = {} }
A.Window = W

local WIDTH, HEIGHT, HEADER, RAIL, FOOTER = 1240, 800, 58, 214, 30
W.WIDTH, W.HEIGHT = WIDTH, HEIGHT
W.CONTENT_X, W.CONTENT_Y = 12 + RAIL + 14, HEADER + 8
W.CONTENT_W, W.CONTENT_H = WIDTH - (12 + RAIL + 14) - 16, HEIGHT - (HEADER + 8) - FOOTER - 8
-- The rail's order: the adventure loop, from discovering to reviewing and progressing.
W.ORDER = { "overview", "groupFinder", "journal", "loot", "readiness", "players", "history", "progression", "reputation" }
local f
local trail = {}
local function CL() return R.CraftLook end

-- page: { label, icon (registry id), tip, Build(host), Render(dirty), Shown(arg)?, Hidden()? }
function W.Register(id, page)
    page.id = id
    W.pages[id] = page
end

local function Fit()
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    f:SetScale(math.max(.5, math.min(1, (width - 28) / WIDTH, (height - 28) / HEIGHT)))
end

local function NavItem(i, id)
    local page = W.pages[id]
    local b = CreateFrame("Button", nil, f.rail)
    b:SetSize(RAIL - 8, 44); b:SetPoint("TOPLEFT", 4, -10 - (i - 1) * 47)
    CL().NavItem(b)
    b.face = CL().Sheet(b, "button", { layer = "BACKGROUND", sub = 0, corner = 8, inset = { 5, 2, 5, 2 } })
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(32, 32); b.icon:SetPoint("LEFT", 10, 0)
    UI.Icon(b.icon, id, 32)
    b.text = UI.Text(b, 16, true); b.text:SetPoint("LEFT", 46, 0); b.text:SetWidth(RAIL - 62); UI.Set(b.text, page.label)
    b.count = UI.Text(b, 12, false, UI.GOLD); b.count:SetPoint("RIGHT", -12, 0); b.count:SetJustifyH("RIGHT")
    b:SetScript("OnEnter", function(self) if self.hover then self.hover:SetAlpha(1) end end)
    b:SetScript("OnLeave", function(self) if self.hover then self.hover:SetAlpha(0) end end)
    b:SetScript("OnClick", function() trail = {}; W.Open(id) end)
    if page.tip then UI.Tip(b, page.label, page.tip) end
    f.nav[id] = b
end

---------------------------------------------------------------------------
-- Global search: instances, bosses, items, quests and players; Enter opens the first result.
---------------------------------------------------------------------------
local function BuildSearch()
    local box = UI.Edit(f.header, nil, nil, 320, "Search the Adventure Center…", function(text) W.SearchChanged(text) end)
    box:SetPoint("TOPLEFT", 350, -17); f.search = box
    local drop = CreateFrame("Frame", nil, f); f.searchDrop = drop
    drop:SetFrameStrata("FULLSCREEN_DIALOG"); drop:EnableMouse(true); drop:SetWidth(420)
    drop:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -4)
    CL().PanelFace(drop, "walnut"); drop:Hide()
    drop.rows = {}
    for i = 1, 14 do
        local r = CreateFrame("Button", nil, drop); r:SetSize(404, 28); r:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 29)
        r.hover = CL().Sheet(r, "selection-hot", { layer = "BACKGROUND", sub = 2, corner = 8 }); r.hover:Hide()
        r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(22, 22); r.icon:SetPoint("LEFT", 6, 0)
        r.kind = UI.Text(r, 11, false, UI.GOLD); r.kind:SetPoint("RIGHT", -8, 0); r.kind:SetJustifyH("RIGHT"); r.kind:SetWidth(60)
        r.name = UI.Text(r, 13); r.name:SetPoint("LEFT", 36, 5); r.name:SetPoint("RIGHT", -72, 0)
        r.detail = UI.Text(r, 11, false, UI.MUTED); r.detail:SetPoint("LEFT", 36, -8); r.detail:SetPoint("RIGHT", -72, 0)
        r:SetScript("OnEnter", function(self) self.hover:Show() end)
        r:SetScript("OnLeave", function(self) self.hover:Hide() end)
        r:SetScript("OnClick", function(self) W.SearchGo(self.result) end)
        drop.rows[i] = r
    end
    drop.none = UI.Text(drop, 13, false, UI.MUTED, true); drop.none:SetPoint("TOPLEFT", 14, -12); drop.none:SetWidth(392)
    box.onEnter = function() local first = f.searchResults and f.searchResults[1]; if first then W.SearchGo(first) end end
    box:HookScript("OnEscapePressed", function(self) self:SetText(""); drop:Hide() end)
    box:HookScript("OnEditFocusLost", function() C_Timer.After(.2, function() if not drop:IsMouseOver() then drop:Hide() end end) end)
end
function W.SearchChanged(text)
    local drop = f.searchDrop
    local results = A.Search.Find(text, 14)
    f.searchResults = results
    if (text or ""):len() < 2 then drop:Hide(); return end
    for i, r in ipairs(drop.rows) do
        local e = results[i]
        r.result = e
        r:SetShown(e ~= nil)
        if e then
            UI.Set(r.name, e.label); UI.Set(r.detail, e.detail or ""); r.kind:SetText(A.Search.KIND_LABEL[e.kind])
            r.icon:SetTexCoord(0, 1, 0, 1)
            if e.kind == "item" then
                local info = A.Items.Get(e.item)
                r.icon:SetTexture(info and info.icon or [[Interface\Icons\INV_Misc_QuestionMark]]); r.icon:SetTexCoord(.07, .93, .07, .93)
                local q = info and A.Items.QUALITY[info.quality]
                r.name:SetTextColor(unpack(q or UI.IVORY))
            else
                r.name:SetTextColor(unpack(UI.IVORY))
                UI.FrameInstanceIcon(r.icon, false)
                if e.kind == "instance" or e.kind == "boss" or e.kind == "quest" then UI.SetInstanceIcon(r.icon, e.instance)
                else UI.Icon(r.icon, "profiles", 22) end
            end
        end
    end
    drop.none:SetShown(#results == 0)
    drop.none:SetText("No matching adventures, items, quests or players.")
    drop:SetHeight(#results == 0 and 43 or (16 + #results * 29))
    drop:Show()
end
function W.SearchGo(e)
    if not e then return end
    f.searchDrop:Hide(); f.search:ClearFocus()
    local page, arg = A.Search.Target(e)
    W.Open(page, arg)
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
    -- Header: crest, title, search, the character it is for, the run chip and the always-there actions.
    local header = CreateFrame("Frame", nil, f); header:SetAllPoints(); header:SetFrameLevel(f:GetFrameLevel() + 2); f.header = header
    f.crest = header:CreateTexture(nil, "OVERLAY"); UI.Icon(f.crest, "overview", 44); f.crest:SetSize(44, 44); f.crest:SetPoint("TOPLEFT", 15, -7)
    f.title = UI.Text(header, 27, true); f.title:SetPoint("TOPLEFT", 67, -6); f.title:SetSize(275, 34); f.title:SetText("Adventure Center")
    f.sub = UI.Text(header, 12, false, UI.MUTED); f.sub:SetPoint("TOPLEFT", 69, -39); f.sub:SetSize(270, 14); f.sub:SetText("TwichUI · World of Warcraft Forever")
    BuildSearch()
    f.who = CreateFrame("Frame", nil, header); f.who:SetSize(202, 40); f.who:SetPoint("TOPLEFT", 686, -10)
    f.whoBadge = f.who:CreateTexture(nil, "ARTWORK"); f.whoBadge:SetSize(34, 34); f.whoBadge:SetPoint("LEFT")
    f.whoName = UI.Text(f.who, 15, true); f.whoName:SetPoint("TOPLEFT", 40, -2); f.whoName:SetWidth(162)
    f.whoLine = UI.Text(f.who, 12, false, UI.MUTED); f.whoLine:SetPoint("TOPLEFT", 40, -21); f.whoLine:SetWidth(162)
    f.where = UI.Button(header, "", 892, 16, 144, 28, function() if A.Tracker then A.Tracker.Toggle() end end)
    UI.Tip(f.where, "Current run", function()
        local run = A.Runs.Current()
        if not run then return end
        local killed, required = A.Runs.Progress(run)
        return UI.Plain(run.name) .. (required > 0 and (": " .. killed .. " of " .. required .. " bosses") or "")
            .. (A.Runs.inside and "" or ". You are outside; entering again continues this run.") .. "\nClick to show or hide the run tracker."
    end)
    f.settings = UI.Button(header, "Settings", 1077, 14, 111, 30,
        function() W.Hide(); if R.OpenSettings then R:OpenSettings("adventure") end end)
    UI.Tip(f.settings, "Adventure Center settings", "Tracker, summary, Group Finder badges and privacy options.")
    f.close = R.FrameLook.Close(f, function() W.Hide() end); f.close:SetPoint("TOPRIGHT", -13, -16); f.close:SetSize(24, 24)
    CL().Window(f, f.shell, { header = HEADER, title = f.title, titleSize = 27 })
    -- Navigation rail
    f.rail = UI.Panel(f, "espresso"); f.rail:SetPoint("TOPLEFT", 12, -W.CONTENT_Y); f.rail:SetSize(RAIL, W.CONTENT_H)
    local vignette = UI.Banner(f.rail)
    vignette:SetPoint("BOTTOMLEFT", 3, 3); vignette:SetSize(RAIL - 6, 297)
    vignette:SetPainting(UI.Scene("reputation"), 2, .5, .72)
    local veil = R.Look.Solid(f.rail, "ARTWORK", { .075, .054, .040 }, 1)
    veil:SetDrawLayer("ARTWORK", 2)
    veil:SetPoint("TOPLEFT", vignette); veil:SetPoint("TOPRIGHT", vignette); veil:SetHeight(132)
    R.Look.Fade(veil, { .075, .054, .040 }, 1, 0, "VERTICAL")
    local foot = R.Look.Solid(f.rail, "ARTWORK", { .064, .045, .033 }, 1)
    foot:SetDrawLayer("ARTWORK", 2)
    foot:SetPoint("BOTTOMLEFT", vignette); foot:SetPoint("BOTTOMRIGHT", vignette); foot:SetHeight(95)
    R.Look.Fade(foot, { .064, .045, .033 }, 0, .93, "VERTICAL")
    f.nav = {}
    local i = 0
    for _, id in ipairs(W.ORDER) do if W.pages[id] then i = i + 1; NavItem(i, id) end end
    f.railNote = UI.Text(f.rail, 11, false, UI.MUTED, true); f.railNote:SetPoint("BOTTOMLEFT", 14, 12); f.railNote:SetSize(RAIL - 26, 46)
    f.railNote:SetJustifyV("BOTTOM")
    f.railNote:SetText("Your ratings, notes and wishlist are private to this computer.")
    -- Content and footer
    f.content = CreateFrame("Frame", nil, f); f.content:SetPoint("TOPLEFT", W.CONTENT_X, -W.CONTENT_Y); f.content:SetSize(W.CONTENT_W, W.CONTENT_H)
    f.back = UI.Button(f, "", nil, nil, 182, 22, function()
        local previous = table.remove(trail)
        if previous then W.Open(previous.id, previous.arg, true) end
    end)
    f.back:SetPoint("BOTTOMLEFT", W.CONTENT_X, 8)
    f.held = UI.Text(f, 12, false, UI.AMBER, true); f.held:SetPoint("BOTTOMRIGHT", -16, 10); f.held:SetSize(560, 16); f.held:SetJustifyH("RIGHT")
    f:SetScript("OnHide", function() UI.CloseMenu(); f.searchDrop:Hide(); if W.page and W.pages[W.page].Hidden then W.pages[W.page].Hidden() end end)
    f:SetScript("OnShow", function() Fit() end)
    UIParent:HookScript("OnSizeChanged", function() if f:IsShown() then Fit() end end)
    tinsert(UISpecialFrames, "TwichUIAdventureCenter")
end

-- The character the window speaks for: name, level, race and class (never a realm: Forever names carry a surname).
function W.Who()
    local P = A.Ids.Plain
    local name = P(UnitName and UnitName("player"))
    local level = A.Recommend.Level()
    local race, raceKey
    if UnitRace then race, raceKey = UnitRace("player"); race, raceKey = P(race), P(raceKey) end
    local sex = P(UnitSex and UnitSex("player"))
    local className, class = nil, nil
    if UnitClass then className, class = UnitClass("player"); className, class = P(className), P(class) end
    return { name = type(name) == "string" and name or "You", level = level, race = type(race) == "string" and race or nil,
        raceKey = type(raceKey) == "string" and raceKey or nil, sex = type(sex) == "number" and sex or nil,
        className = type(className) == "string" and className or nil, class = type(class) == "string" and class or nil, side = A.Recommend.Side() }
end

local function PaintChrome()
    local run = A.Runs.Current()
    f.where:SetShown(run ~= nil)
    if run then
        local killed, required = A.Runs.Progress(run)
        -- short enough for the chip; the run's name is in its tooltip and on the Overview
        local state = run.completedAt and "Clear recorded" or A.Runs.inside and "In a run" or "Run paused"
        f.where:SetText(state .. (required > 0 and (" · " .. killed .. "/" .. required) or ""))
    end
    local who = W.Who()
    UI.Set(f.whoName, who.name)
    f.whoName:SetTextColor(unpack(UI.ClassColor(who.class)))
    f.whoLine:SetText(UI.Plain(table.concat({ who.level and ("Level " .. who.level) or "", who.race or "", who.className or "" }, " "):gsub("^%s+", "")))
    f.whoBadge:SetTexture(UI.ClassBadge(who.class) or (R.PATH .. [[media\icon]]))
    local wished = 0
    for _ in pairs(A.Store.DB().wishlist) do wished = wished + 1 end
    if f.nav.loot then f.nav.loot.count:SetText(wished > 0 and tostring(wished) or "") end
    local players = 0
    for _ in pairs(A.Store.DB().players) do players = players + 1 end
    if f.nav.players then f.nav.players.count:SetText(players > 0 and tostring(players) or "") end
    if f.nav.history then f.nav.history.count:SetText(#A.Store.DB().runs > 0 and tostring(#A.Store.DB().runs) or "") end
    local previous = trail[#trail]
    f.back:SetShown(previous ~= nil)
    if previous then f.back:SetText("‹  " .. W.pages[previous.id].label) end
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

local function OpenStage(timing, stage, perfID, action, ...)
    local started = timing and timing.now()
    if perfID then R.Perf.Call(perfID, action, ...) else action(...) end
    if started then timing.record(stage, (timing.now() - started) * 1000) end
end

function W.Open(id, arg, returning, timing)
    if not A.active then return false end
    if not f then OpenStage(timing, "shell", "adventure.shell", Build) end
    id = W.pages[id] and id or W.page or "overview"
    if W.page and W.page ~= id and W.pages[W.page].host then
        if arg and not returning and f:IsShown() then
            if #trail == 6 then table.remove(trail, 1) end
            trail[#trail + 1] = { id = W.page, arg = W.argument }
        end
        local old = W.pages[W.page]
        if old.Hidden then old.Hidden() end
        old.host:Hide()
    end
    W.page = id
    W.argument = arg
    UI.CloseMenu()
    if f.searchDrop then f.searchDrop:Hide(); f.search:ClearFocus() end
    local page = W.pages[id]
    if not page.host then
        page.host = CreateFrame("Frame", nil, f.content); page.host:SetAllPoints()
        OpenStage(timing, "build", "adventure.pageBuild", page.Build, page.host)
    end
    for pid, b in pairs(f.nav) do b.sel:SetShown(pid == id); b.text:SetTextColor(unpack(pid == id and UI.IVORY or UI.MUTED)) end
    f:Show(); f:Raise()
    page.host:Show()
    if page.Shown then OpenStage(timing, "select", nil, page.Shown, arg) end
    OpenStage(timing, "render", "adventure.openRender", W.Render, { open = true })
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
    if not A.Content.IsAvailable(inst) or not (R.GroupFinder and R.GroupFinder.GetActivities) then return out end
    for _, activity in ipairs(R.GroupFinder.GetActivities()) do
        local match = A.Recommend.ForActivity(activity)
        if match and match.id == inst.id then out[activity.id] = true end
    end
    return out
end
function W.FindGroups(inst)
    return W.Open("groupFinder", inst and { instance = inst.id } or nil)
end

-- An illustrated instance card shared by discovery and group search.
local function LevelText(inst)
    local kind = inst.kind == "raid" and "Raid" or "Dungeon"
    if not inst.levels then return kind end
    local lo, hi = inst.levels[1], inst.levels[2]
    local level = "Level " .. lo .. (hi > lo and ("–" .. hi) or "")
    return kind .. " · " .. level
end
W.LevelText = LevelText

local function Opportunity(entry)
    local parts = {}
    if entry.quests then
        parts[#parts + 1] = entry.quests .. (entry.quests == 1 and " quest in your log" or " quests in your log")
    elseif entry.refQuests then
        parts[#parts + 1] = entry.refQuests .. (entry.refQuests == 1 and " quest to plan" or " quests to plan")
    end
    if entry.wish > 0 then parts[#parts + 1] = entry.wish .. " wishlist" end
    if #parts == 0 and entry.upcoming then return "Plan for level " .. entry.instance.levels[1] end
    if #parts == 0 and entry.runs == 0 then return "First clear awaits" end
    return table.concat(parts, " · ")
end

function W.Card(parent, width, height, compact)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(width, height)
    CL().PanelFace(c, "walnut")
    c.hover = CL().Sheet(c, "hover-rim", { layer = "OVERLAY", sub = 2, corner = 8 }); c.hover:Hide()
    c.featured = CL().Sheet(c, "hover-rim", { layer = "OVERLAY", sub = 1, corner = 8 }); c.featured:SetAlpha(.7); c.featured:Hide()
    c.art = UI.Banner(c)
    c.name = UI.Text(c, compact and 15 or 18, true, nil, not compact)
    c.level = UI.Text(c, 12, false, UI.MUTED)
    c.why = UI.Text(c, 13, false, UI.IVORY, true); c.why:SetJustifyV("TOP")
    if compact then
        local artW = math.floor(height * 1.25)
        c.art:SetPoint("TOPLEFT", 3, -3); c.art:SetSize(artW, height - 6)
        c.name:SetPoint("TOPLEFT", artW + 12, -8); c.name:SetWidth(width - artW - 24)
        c.level:SetPoint("TOPLEFT", artW + 12, -29); c.level:SetWidth(width - artW - 24)
        c.why:SetPoint("TOPLEFT", artW + 12, -46); c.why:SetSize(width - artW - 24, math.max(16, height - 50))
    else
        local artH = math.max(78, height - 69)
        c.art:SetPoint("TOPLEFT", 3, -3); c.art:SetHeight(artH)
        local shade = R.Look.Solid(c, "ARTWORK", { .08, .052, .035 }, 1)
        shade:SetDrawLayer("ARTWORK", 2)
        shade:SetPoint("BOTTOMLEFT", c.art); shade:SetPoint("BOTTOMRIGHT", c.art); shade:SetHeight(math.min(100, artH))
        R.Look.Fade(shade, { .05, .032, .022 }, 0, .97, "VERTICAL")
        c.tag = UI.Panel(c, "espresso"); c.tag:SetPoint("TOPRIGHT", -7, -7); c.tag:SetSize(111, 21)
        c.tagText = UI.Text(c.tag, 12, false, UI.GOLD); c.tagText:SetAllPoints(); c.tagText:SetJustifyH("CENTER")
        c.name:SetPoint("BOTTOMLEFT", c.art, "BOTTOMLEFT", 9, 23); c.name:SetHeight(42); c.name:SetJustifyV("BOTTOM")
        c.level:SetPoint("BOTTOMLEFT", c.art, "BOTTOMLEFT", 10, 6); c.level:SetHeight(15); c.level:SetTextColor(unpack(UI.IVORY))
        c.why:SetPoint("TOPLEFT", c.art, "BOTTOMLEFT", 9, -6); c.why:SetHeight(32)
        c.find = UI.Button(c, "Find group", nil, nil, 105, 26, function()
            local entry = c.entry
            if not entry then return end
            if entry.upcoming or entry.fits == "soon" then W.Open("journal", { instance = entry.instance.id })
            else W.FindGroups(entry.instance) end
        end, "confirmation")
        c.find:SetPoint("BOTTOMLEFT", 9, 9)
        c.prep = UI.Button(c, "Prepare", nil, nil, 95, 26,
            function() if c.entry then W.Open("readiness", { instance = c.entry.instance.id }) end end)
        c.prep:SetPoint("LEFT", c.find, "RIGHT", 7, 0)
        function c:SetCardWidth(w)
            self:SetWidth(w)
            self.art:SetWidth(w - 6)
            self.name:SetWidth(w - 24); self.level:SetWidth(w - 24); self.why:SetWidth(w - 24)
            local secondary = math.floor((w - 29) * .43)
            self.find:SetWidth(w - 25 - secondary); self.prep:SetWidth(secondary)
        end
        c:SetCardWidth(width)
    end
    c:SetScript("OnEnter", function(self) self.hover:Show() end)
    c:SetScript("OnLeave", function(self) self.hover:Hide() end)
    c:SetScript("OnClick", function()
        if not c.entry then return end
        if compact then W.FindGroups(c.entry.instance)
        else W.Open("journal", { instance = c.entry.instance.id }) end
    end)
    UI.Tip(c, function() return c.entry and c.entry.instance.name end, function()
        local entry = c.entry
        if not entry then return nil end
        local lines = { LevelText(entry.instance) }
        for _, reason in ipairs(entry.reasons) do lines[#lines + 1] = "• " .. reason end
        return table.concat(lines, "\n")
    end)
    function c:SetEntry(entry, lead)
        self.entry = entry
        self:SetShown(entry ~= nil)
        if not entry then return end
        local inst = entry.instance
        local upcoming = entry.upcoming or entry.fits == "soon"
        self.art:SetInstance(inst)
        self.featured:SetShown(lead and entry.fits == "in")
        UI.Set(self.name, inst.name)
        UI.Set(self.level, LevelText(inst))
        UI.Set(self.why, Opportunity(entry))
        if compact and upcoming then self.why:SetText("Upcoming · Suggested at " .. inst.levels[1]) end
        if self.tag then
            self.tag:SetShown(upcoming or entry.fits == "in")
            self.tagText:SetText(upcoming and "Upcoming" or "Recommended")
            self.tagText:SetTextColor(unpack(upcoming and UI.GOLD or UI.GREEN))
            self.find:SetText(upcoming and "Open journal" or "Find group")
        end
    end
    return c
end
