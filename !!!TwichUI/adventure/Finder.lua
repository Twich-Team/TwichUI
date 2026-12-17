-- Adventure Center Group Finder. Activity guidance stays advisory; the existing browser owns native queries and contact.
local R = TwichUI
local A = R.Adventure
local UI, W = A.UI, A.Window
local G = { gap = 10 }
local activityCatalog, activitiesByID

A.Store.OnChange("groupFinder", function(key)
    if key == "badgeRecommend" or key == "badgeWishlist" or key == "badgeRating" then A.Changed("groupFinderPrefs") end
end)

local function Activity(id)
    local activities = R.GroupFinder.GetActivities()
    if activities ~= activityCatalog then
        activityCatalog, activitiesByID = activities, {}
        for _, activity in ipairs(activities) do activitiesByID[activity.id] = activity end
    end
    return activitiesByID[id]
end

local function Levels(activity, inst)
    if inst and inst.levels then return inst.levels[1], inst.levels[2], false end
    local lo = activity and activity.minLevel
    local hi = activity and activity.maxLevel
    if lo and hi and hi >= lo then return lo, hi, true end
end

function A.GroupLevelFit(row, level)
    local id = row.activities and row.activities[1]
    local activity = Activity(id)
    local inst = A.Recommend.ForActivity(activity or { id = id, name = row.activityName })
    local lo, hi, native = Levels(activity, inst)
    if not (lo and hi) then return inst, nil, 2 end
    local range = "Lv " .. lo .. (hi > lo and ("–" .. hi) or "")
    if not level then return inst, range, 2, native end
    if level < lo then return inst, range .. " · Above your level", 4, native end
    if level > hi then return inst, range .. " · Below your level", 3, native end
    return inst, range .. " · Fits your level", 1, native
end

-- Use the Journal range for guidance. The native activity set still controls which dungeons can be searched.
local function ScopeRange(inst, level)
    local activityIDs = W.ActivitiesFor(inst)
    if inst.levels and next(activityIDs) then
        local lo, hi = unpack(inst.levels)
        if level <= hi then return lo, hi end
        return
    end
    local min, max, nearMin, nearMax
    for id in pairs(activityIDs) do
        local lo, hi = Levels(Activity(id), inst)
        if lo and level >= lo and level <= hi and (not min or lo < min or lo == min and hi < max) then min, max = lo, hi end
        if lo and lo > level and (not nearMin or lo < nearMin or lo == nearMin and hi < nearMax) then nearMin, nearMax = lo, hi end
    end
    return min or nearMin, max or nearMax
end

local function EntryButton(parent)
    local card = CreateFrame("Button", nil, parent)
    card.face = R.CraftLook.PanelFace(card, "walnut")
    card.art = UI.Banner(card)
    card.art:SetPoint("TOPLEFT", 3, -3); card.art:SetPoint("TOPRIGHT", -3, -3); card.art:SetHeight(82)
    local fade = R.Look.Solid(card, "ARTWORK", { .08, .057, .042 }, 1)
    fade:SetDrawLayer("ARTWORK", 2)
    fade:SetPoint("BOTTOMLEFT", card.art); fade:SetPoint("BOTTOMRIGHT", card.art); fade:SetHeight(60)
    R.Look.Fade(fade, { .08, .057, .042 }, 0, 1, "VERTICAL")
    card.edge = R.CraftLook.Sheet(card, "hover-rim", { layer = "OVERLAY", sub = 2, corner = 8 })
    card.edge:Hide()
    card.name = UI.Text(card, 21, true); card.name:SetPoint("BOTTOMLEFT", card.art, "BOTTOMLEFT", 9, 7); card.name:SetPoint("RIGHT", -9, 0)
    card.context = UI.Text(card, 13, false, UI.IVORY, true)
    card.context:SetPoint("TOPLEFT", card.art, "BOTTOMLEFT", 9, -4); card.context:SetPoint("RIGHT", -9, 0); card.context:SetHeight(29); card.context:SetJustifyV("TOP")
    card:SetScript("OnEnter", function(self) self.edge:Show() end)
    card:SetScript("OnLeave", function(self) self.edge:Hide() end)
    card:SetScript("OnClick", function(self)
        if self.entry then
            G.expanded = false
            W.FindGroups(self.entry.instance)
        end
    end)
    UI.Tip(card, function(self) return self.entry and self.entry.instance.name end, function(self)
        if not self.entry then return end
        local e = self.entry
        local lines = { "Suggested levels " .. e.min .. "–" .. e.max }
        if e.quests then lines[#lines + 1] = e.quests .. (e.quests == 1 and " unfinished quest in your log" or " unfinished quests in your log")
        elseif e.refQuests then lines[#lines + 1] = e.refQuests .. (e.refQuests == 1 and " quest listed in the reference" or " quests listed in the reference") end
        if e.wish > 0 then lines[#lines + 1] = e.wish .. (e.wish == 1 and " wishlist reward" or " wishlist rewards") end
        lines[#lines + 1] = "Click to prepare a search for this dungeon."
        return table.concat(lines, "\n")
    end)
    function card:SetEntry(entry, width)
        self.entry = entry
        self:SetShown(entry ~= nil)
        if not entry then return end
        self:SetSize(width, 114)
        self.art:SetInstance(entry.instance, .46)
        UI.Set(self.name, entry.instance.name)
        local mark = entry.fits == "in" and "Fits your level" or "Upcoming"
        local notes = { mark, "Lv " .. entry.min .. (entry.max > entry.min and ("–" .. entry.max) or "") }
        if entry.quests and entry.quests > 0 then notes[#notes + 1] = entry.quests .. " quest" .. (entry.quests > 1 and "s" or "") .. " in log" end
        if entry.wish > 0 then notes[#notes + 1] = entry.wish .. " wished" end
        UI.Set(self.context, table.concat(notes, " · "))
        self.context:SetTextColor(unpack(entry.fits == "in" and UI.GREEN or UI.GOLD))
    end
    return card
end

local function Suggestions()
    local current, upcoming, seen = {}, {}, {}
    local level, side = A.Recommend.Level(), A.Recommend.Side()
    if not level then return current end
    for _, entry in ipairs(A.Recommend.Top()) do
        local inst = entry.instance
        if inst.kind == "dungeon" and not entry.farSide then
            local lo, hi = ScopeRange(inst, level)
            if lo and lo <= level then
                entry.fits, entry.min, entry.max = "in", lo, hi
                current[#current + 1] = entry
                seen[inst.id] = true
                if #current == 4 then return current end
            end
        end
    end
    if #current >= 3 then return current end
    for _, inst in ipairs(A.Content.Available()) do
        if inst.kind == "dungeon" and not seen[inst.id] and (not inst.side or not side or inst.side == side) then
            local lo, hi = ScopeRange(inst, level)
            if lo and lo > level and lo <= level + 7 then upcoming[#upcoming + 1] = { inst = inst, lo = lo, hi = hi } end
        end
    end
    table.sort(upcoming, function(a, b)
        if a.lo ~= b.lo then return a.lo < b.lo end
        return a.inst.name < b.inst.name
    end)
    for i = 1, math.min(#upcoming, 3 - #current) do
        local nextDungeon = upcoming[i]
        local entry = A.Recommend.For(nextDungeon.inst)
        entry.fits, entry.min, entry.max = "soon", nextDungeon.lo, nextDungeon.hi
        current[#current + 1] = entry
    end
    return current
end

W.Register("groupFinder", { label = "Group Finder", icon = "profilesSharing",
    tip = "Find groups or recruit players for five-player dungeons, with suggested activities and private matches.",
    Build = function(host)
        local emblem = host:CreateTexture(nil, "ARTWORK")
        emblem:SetTexture(UI.Art("groupFinder")); emblem:SetSize(46, 46); emblem:SetPoint("TOPLEFT", 3, -1)
        local title = UI.Text(host, 26, true); title:SetPoint("TOPLEFT", 53, 0); title:SetText("Group Finder")
        G.hint = UI.Text(host, 13, false, UI.MUTED); G.hint:SetPoint("TOPLEFT", 53, -29); G.hint:SetWidth(W.CONTENT_W - 260)
        UI.Set(G.hint, "Find a dungeon group or recruit players for yours.")
        G.native = UI.Button(host, "Blizzard Group Finder", nil, nil, 172, 27, function() R.GroupFinder.ReturnToNative() end)
        G.native:SetPoint("TOPRIGHT", 0, -9)
        UI.Tip(G.native, "Blizzard Group Finder", "Open the game’s own listing and browse controls.")
        G.suggested = UI.Button(host, "Suggested dungeons", nil, nil, 163, 27, function()
            G.expanded = not G.expanded
            W.Render()
        end, "segment")
        G.suggested:SetPoint("RIGHT", G.native, "LEFT", -8, 0)
        host.suggestionsButton = G.suggested
        G.strip = CreateFrame("Frame", nil, host); G.strip:SetPoint("TOPLEFT", 0, -49); G.strip:SetSize(W.CONTENT_W, 151)
        host.suggestionShelf = G.strip
        G.cards = {}
        for i = 1, 4 do G.cards[i] = EntryButton(G.strip) end
        G.host = CreateFrame("Frame", nil, host); G.host:SetSize(W.CONTENT_W, W.CONTENT_H - 54)
        G.combat = UI.Empty(G.host, 560, 204, "profilesSharing"); G.combat:SetPoint("TOP", 0, -18); G.combat:Hide()
    end,
    Shown = function(arg)
        local GF = R.GroupFinder
        local ok, why = GF.Open(G.host)
        G.available = ok
        if not ok then
            if GF.Window.IsEmbedded() then GF.Window.Hide() end
            G.combat:Set("Group Finder unavailable", why)
        else
            G.combat:Hide()
        end
        local inst = type(arg) == "table" and arg.instance and A.Content.Instance(arg.instance)
        if inst then G.expanded = false end
        G.message = nil
        if ok and inst then
            local ids = W.ActivitiesFor(inst)
            if next(ids) then GF.SetContextActivities(ids)
            else G.message = inst.name .. " has no dungeon listing activity in this client." end
        end
    end,
    Hidden = function()
        if R.GroupFinder.Window.IsEmbedded() then R.GroupFinder.OnWindowHidden() end
    end,
    Render = function(dirty)
        local top = G.available and A.Store.Get("badgeRecommend") and Suggestions() or {}
        local hasSuggestions = #top > 0
        local expanded = hasSuggestions and G.expanded == true
        G.suggested:SetShown(hasSuggestions)
        G.suggested:SetSelected(expanded)
        G.suggested:SetText(expanded and "Hide suggestions" or "Suggested dungeons")
        G.strip:SetShown(expanded)
        if expanded then
            local width = #top == 1 and math.min(W.CONTENT_W, 450) or math.floor((W.CONTENT_W - G.gap * (#top - 1)) / #top)
            for i, card in ipairs(G.cards) do
                card:ClearAllPoints(); card:SetPoint("TOPLEFT", (i - 1) * (width + G.gap), 0)
                card:SetEntry(top[i], width)
            end
        end
        local y = expanded and 173 or 48
        G.host:ClearAllPoints(); G.host:SetPoint("TOPLEFT", 0, -y)
        G.host:SetSize(W.CONTENT_W, W.CONTENT_H - y)
        UI.Set(G.hint, G.message or "Find a dungeon group or recruit players for yours.")
        if G.available and R.GroupFinder.Window.IsShown() then
            R.GroupFinder.Window.Resize()
            if dirty and dirty.context then R.GroupFinder.Refilter() else R.GroupFinder.Window.Render() end
        end
    end })
