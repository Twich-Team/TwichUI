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
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(28, 28); b.icon:SetPoint("LEFT", 12, 0)
    UI.Icon(b.icon, page.icon, 28)
    b.text = UI.Text(b, 15, false); b.text:SetPoint("LEFT", 48, 0); b.text:SetPoint("RIGHT", -30, 0); UI.Set(b.text, page.label)
    b.count = UI.Text(b, 12, false, UI.MUTED); b.count:SetPoint("RIGHT", -12, 0); b.count:SetJustifyH("RIGHT")
    b:SetScript("OnEnter", function(self) if self.hover then self.hover:SetAlpha(1) end end)
    b:SetScript("OnLeave", function(self) if self.hover then self.hover:SetAlpha(0) end end)
    b:SetScript("OnClick", function() W.Open(id) end)
    if page.tip then UI.Tip(b, page.label, page.tip) end
    f.nav[id] = b
end

---------------------------------------------------------------------------
-- Global search: instances, bosses, items, quests and players; Enter opens the first result.
---------------------------------------------------------------------------
local function BuildSearch()
    local box = UI.Edit(f.header, nil, nil, 300, "Search dungeons, bosses, items…", function(text) W.SearchChanged(text) end)
    box:SetPoint("TOPLEFT", 430, -16); f.search = box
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
                if e.kind == "instance" or e.kind == "boss" or e.kind == "quest" then r.icon:SetTexture(UI.Art(e.instance, 32))
                else UI.Icon(r.icon, "profiles", 22) end
            end
        end
    end
    drop.none:SetShown(#results == 0)
    drop.none:SetText("Nothing matches. The search covers instance, boss, item and quest names in the reference, items you have seen drop, and players in your journal.")
    drop:SetHeight(#results == 0 and 64 or (16 + #results * 29))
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
    f.crest = header:CreateTexture(nil, "OVERLAY"); f.crest:SetTexture(R.PATH .. [[media\icon]]); f.crest:SetSize(42, 42); f.crest:SetPoint("TOPLEFT", 14, -8)
    f.title = UI.Text(f, 25, true); f.title:SetPoint("TOPLEFT", 64, -9); f.title:SetSize(330, 28); f.title:SetText("Adventure Center")
    f.sub = UI.Text(f, 12, false, UI.MUTED); f.sub:SetPoint("TOPLEFT", 65, -36); f.sub:SetSize(330, 14); f.sub:SetText("TwichUI · World of Warcraft: Forever")
    BuildSearch()
    f.who = CreateFrame("Frame", nil, header); f.who:SetSize(190, 40); f.who:SetPoint("TOPLEFT", 748, -10)
    f.whoBadge = f.who:CreateTexture(nil, "ARTWORK"); f.whoBadge:SetSize(34, 34); f.whoBadge:SetPoint("LEFT")
    f.whoName = UI.Text(f.who, 14, true); f.whoName:SetPoint("TOPLEFT", 40, -2); f.whoName:SetWidth(150)
    f.whoLine = UI.Text(f.who, 12, false, UI.MUTED); f.whoLine:SetPoint("TOPLEFT", 40, -21); f.whoLine:SetWidth(150)
    f.where = UI.Button(f, "", 946, 16, 170, 27, function() if A.Tracker then A.Tracker.Toggle() end end)
    UI.Tip(f.where, "Current run", function()
        local run = A.Runs.Current()
        if not run then return "Not in a tracked run. The tracker starts by itself in party dungeons and raids. Click to show it anyway." end
        local killed, required = A.Runs.Progress(run)
        return UI.Plain(run.name) .. (required > 0 and (": " .. killed .. " of " .. required .. " bosses") or "")
            .. (A.Runs.inside and "" or ". You are outside; entering again continues this run.") .. "\nClick to show or hide the run tracker."
    end)
    f.settings = UI.IconButton(f.header, nil, 24, function() W.Hide(); if R.OpenSettings then R:OpenSettings("adventure") end end,
        "Adventure Center settings", "Tracker, summary, Group Finder badges and privacy options.")
    UI.Icon(f.settings.icon, "qualityOfLife", 24); UI.Icon(f.settings.hl, "qualityOfLife", 24)
    f.settings:SetPoint("TOPRIGHT", -50, -17)
    f.close = R.FrameLook.Close(f, function() W.Hide() end); f.close:SetPoint("TOPRIGHT", -13, -16); f.close:SetSize(24, 24)
    CL().Window(f, f.shell, { header = HEADER, title = f.title })
    -- Navigation rail
    f.rail = UI.Panel(f, "walnut"); f.rail:SetPoint("TOPLEFT", 12, -W.CONTENT_Y); f.rail:SetSize(RAIL, HEIGHT - W.CONTENT_Y - FOOTER - 8)
    f.nav = {}
    local i = 0
    for _, id in ipairs(W.ORDER) do if W.pages[id] then i = i + 1; NavItem(i, id) end end
    f.railNote = UI.Text(f.rail, 11, false, UI.MUTED, true); f.railNote:SetPoint("BOTTOMLEFT", 14, 12); f.railNote:SetSize(RAIL - 26, 46)
    f.railNote:SetJustifyV("BOTTOM")
    f.railNote:SetText("Ratings, notes and your wishlist stay on this computer. Nothing is shared.")
    -- Content and footer
    f.content = CreateFrame("Frame", nil, f); f.content:SetPoint("TOPLEFT", W.CONTENT_X, -W.CONTENT_Y); f.content:SetSize(W.CONTENT_W, W.CONTENT_H)
    f.footer = UI.Text(f, 11, false, UI.MUTED); f.footer:SetPoint("BOTTOMLEFT", W.CONTENT_X, 12); f.footer:SetSize(W.CONTENT_W - 420, 14)
    f.held = UI.Text(f, 12, false, UI.AMBER, true); f.held:SetPoint("BOTTOMRIGHT", -16, 10); f.held:SetSize(560, 16); f.held:SetJustifyH("RIGHT")
    f:SetScript("OnHide", function() UI.CloseMenu(); f.searchDrop:Hide(); if W.page and W.pages[W.page].Hidden then W.pages[W.page].Hidden() end end)
    f:SetScript("OnShow", function() Fit() end)
    tinsert(UISpecialFrames, "TwichUIAdventureCenter")
end

-- The character the window speaks for: name, level, race and class (never a realm: Forever names carry a surname).
function W.Who()
    local P = A.Ids.Plain
    local name = P(UnitName and UnitName("player"))
    local level = A.Recommend.Level()
    local race = P(UnitRace and UnitRace("player"))
    local className, class = nil, nil
    if UnitClass then className, class = UnitClass("player"); className, class = P(className), P(class) end
    return { name = type(name) == "string" and name or "You", level = level, race = type(race) == "string" and race or nil,
        className = type(className) == "string" and className or nil, class = type(class) == "string" and class or nil, side = A.Recommend.Side() }
end

local function PaintChrome()
    local run = A.Runs.Current()
    if run then
        local killed, required = A.Runs.Progress(run)
        -- short enough for the chip; the run's name is in its tooltip and on the Overview
        f.where:SetText((A.Runs.inside and "In a run" or "Run paused") .. (required > 0 and (" · " .. killed .. "/" .. required) or ""))
    else
        f.where:SetText("Not in a run")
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
    f.footer:SetText(UI.Plain(A.Store.CharKey()) .. " · " .. A.Content.SOURCE)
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

-- An illustrated instance card: painting, name and level on the art, the reasons it is suggested, and its actions.
-- compact = true: a short strip card (art at the left) for the Group Finder page.
local function LevelText(inst)
    if not inst.levels then return inst.kind == "raid" and "Raid" or "Dungeon" end
    local lo, hi = inst.levels[1], inst.levels[2]
    return (inst.kind == "raid" and ("Raid · " .. (inst.size or 40) .. " players · ") or "Dungeon · ") .. "Level " .. lo .. (hi > lo and ("–" .. hi) or "")
end
W.LevelText = LevelText
function W.Card(parent, width, height, compact)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(width, height)
    c.face = CL().PanelFace(c, "walnut")
    c.hover = CL().Sheet(c, "hover-rim", { layer = "OVERLAY", sub = 2, corner = 8 }); c.hover:Hide()
    c.art = UI.Banner(c)
    if compact then
        c.art:SetPoint("TOPLEFT", 3, -3); c.art:SetPoint("BOTTOMLEFT", 3, 3); c.art:SetWidth(height * 1.15)
        c.shade = R.Look.Solid(c, "ARTWORK", { .086, .063, .047 }, 1); c.shade:SetDrawLayer("ARTWORK", 2)
        c.shade:SetPoint("TOPRIGHT", c.art); c.shade:SetPoint("BOTTOMRIGHT", c.art); c.shade:SetWidth(height * .6)
        R.Look.Fade(c.shade, { .086, .063, .047 }, 0, 1, "HORIZONTAL")
        c.name = UI.Text(c, 15, true); c.name:SetPoint("TOPLEFT", height * 1.15 + 8, -9); c.name:SetPoint("RIGHT", -10, 0)
        c.level = UI.Text(c, 12, false, UI.MUTED); c.level:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3); c.level:SetPoint("RIGHT", -10, 0)
        c.why = UI.Text(c, 12, false, UI.IVORY, true); c.why:SetPoint("TOPLEFT", c.level, "BOTTOMLEFT", 0, -4); c.why:SetPoint("RIGHT", -10, 0)
        c.why:SetHeight(height - 56); c.why:SetJustifyV("TOP")
    else
        local artH = math.floor(width / 2)
        c.art:SetPoint("TOPLEFT", 3, -3); c.art:SetPoint("TOPRIGHT", -3, -3); c.art:SetHeight(artH)
        c.shade = R.Look.Solid(c, "ARTWORK", { .086, .063, .047 }, 1); c.shade:SetDrawLayer("ARTWORK", 2)
        c.shade:SetPoint("BOTTOMLEFT", c.art); c.shade:SetPoint("BOTTOMRIGHT", c.art); c.shade:SetHeight(artH * .6)
        R.Look.Fade(c.shade, { .086, .063, .047 }, 0, 1, "VERTICAL")
        c.name = UI.Text(c, 17, true); c.name:SetPoint("BOTTOMLEFT", c.art, "BOTTOMLEFT", 10, 22); c.name:SetPoint("RIGHT", -10, 0)
        c.level = UI.Text(c, 12, false, UI.MUTED); c.level:SetPoint("BOTTOMLEFT", c.art, "BOTTOMLEFT", 11, 6); c.level:SetPoint("RIGHT", -10, 0)
        c.why = UI.Text(c, 12, false, UI.IVORY, true); c.why:SetPoint("TOPLEFT", c.art, "BOTTOMLEFT", 9, -8); c.why:SetPoint("RIGHT", -10, 0)
        c.why:SetHeight(height - artH - 50); c.why:SetJustifyV("TOP")
        -- two actions; the card itself opens the instance's Adventure Journal page
        local bw = math.floor((width - 26) / 2)
        c.find = UI.Button(c, "Find group", nil, nil, bw, 24, function() if c.entry then W.FindGroups(c.entry.instance) end end, "confirmation")
        c.find:SetPoint("BOTTOMLEFT", 10, 10)
        c.prep = UI.Button(c, "Prepare", nil, nil, bw, 24, function() if c.entry then W.Open("readiness", { instance = c.entry.instance.id }) end end)
        c.prep:SetPoint("LEFT", c.find, "RIGHT", 6, 0)
    end
    c.star = c:CreateTexture(nil, "OVERLAY"); c.star:SetSize(16, 16); c.star:SetPoint("TOPRIGHT", -30, -10); c.star:SetTexture(UI.STAR); c.star:SetTexCoord(0, .5, 0, .5)
    c.wish = UI.Text(c, 13, false, UI.GOLD); c.wish:SetPoint("LEFT", c.star, "RIGHT", 2, 0)
    c:SetScript("OnEnter", function(self) self.hover:Show() end)
    c:SetScript("OnLeave", function(self) self.hover:Hide() end)
    c:SetScript("OnClick", function() if c.entry then if compact then W.FindGroups(c.entry.instance) else W.Open("journal", { instance = c.entry.instance.id }) end end end)
    UI.Tip(c, function() return c.entry and c.entry.instance.name end, function()
        if not c.entry then return nil end
        local lines = { "Why it is suggested:" }
        for _, reason in ipairs(c.entry.reasons) do lines[#lines + 1] = "• " .. reason end
        lines[#lines + 1] = compact and "Click: show groups for this instance." or "Click: open its Adventure Journal page."
        return table.concat(lines, "\n")
    end)
    function c:SetEntry(entry)
        self.entry = entry
        self:SetShown(entry ~= nil)
        if not entry then return end
        local inst = entry.instance
        self.art:SetInstance(inst)
        UI.Set(self.name, inst.name)
        self.level:SetText(LevelText(inst))
        local reasons = {}
        for i, r in ipairs(entry.reasons) do if i <= (compact and 2 or 3) then reasons[#reasons + 1] = r end end
        UI.Set(self.why, table.concat(reasons, compact and " · " or "\n"))
        self.star:SetShown(entry.wish > 0); self.wish:SetText(entry.wish > 0 and tostring(entry.wish) or "")
    end
    return c
end
