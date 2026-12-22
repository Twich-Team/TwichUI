-- Adapters that put a feature's own rendering on the lightweight Canvas (VisualEditor.lua). Loaded after the
-- pages they replace, so each registration here is the one the Settings Center opens.
local R = TwichUI
local S = R.SettingsCenter

---------------------------------------------------------------------------
-- Marker bar: the bar as the game draws it, without the secure buttons. Nothing here can mark anything.
---------------------------------------------------------------------------
S.Register("markersBar", function(w)
    local M, B = R.Markers, R.MarkerBar
    local REMOVE = [[Interface\Buttons\UI-GroupLoot-Pass-Up]]
    local function Part(id)
        return id == 0 and "Remove button" or M.Name("target", id)
    end
    -- the Remove button has its own registered row; the eight ticks are the bar's saved switches
    local shows = {}
    for id = 1, M.COUNT do
        shows["show" .. id] = { GetValue = function() return B.Get("show" .. id) end, SetValue = function(_, on) B.Set("show" .. id, on) end }
    end
    local function Saved(id)
        if id ~= 0 then return shows["show" .. id] end
        local row = R.SettingsKit.rowsById.markerBarRemove
        return row and row:GetSetting()
    end
    local items = {}
    for id = 1, M.COUNT do items[#items + 1] = { id, M.Name("target", id), M.Texture("target", id), M.Name("target", id) } end
    items[#items + 1] = { 0, "Remove button", REMOVE, "Remove button" }

    S.VisualEditor(w, {
        page = "markersBar", name = "Marker bar", values = shows, shared = "Size and spacing apply to every marker.",
        classify = function(row)
            local id = row.id:lower()
            if id:find("iconsize", 1, true) or id:find("spacing", 1, true) or id:find("scale", 1, true) then return "layout" end
        end,
        render = function(box)
            local sample = B.Sample(box)
            return {
                scale = function() return B.Get("scale") / 100 end,
                update = function()
                    local fw, fh = sample.Update()
                    local size, gap, parts = B.Get("iconSize"), B.Get("spacing"), {}
                    local pad = (fh - size) / 2
                    for i, id in ipairs(B.Items()) do
                        parts[#parts + 1] = { key = "marker:" .. id, title = Part(id),
                            x = pad + (i - 1) * (size + gap), y = pad, w = size, h = size }
                    end
                    return math.max(fw, size + pad * 2), fh, parts
                end,
            }
        end,
        library = {
            title = "Markers", intro = "Click to put one on the bar.", used = "On the bar. Click to select it.", items = items,
            state = function(id)
                local on = id == 0 and B.Get("remove") or id ~= 0 and B.Get("show" .. id)
                return on == true, nil, true
            end,
            click = function(id, select, write)
                local on = id == 0 and B.Get("remove") or id ~= 0 and B.Get("show" .. id)
                if on then return select("marker:" .. id) end
                local setting = Saved(id)
                if setting then write(setting, true) end
            end,
        },
        partMenu = function(key, write)
            local id = tonumber(key:match("^marker:(%d+)$"))
            local setting = id and Saved(id)
            if not setting then return {} end
            return { { label = "Take off the bar", destructive = true, action = function() write(setting, false) end } }
        end,
        onHide = function() if B.ShowPreview then B.ShowPreview(false) end end,
    })
end)

local function Has(id, ...)
    id = id:lower()
    for i = 1, select("#", ...) do
        if id:find((select(i, ...)), 1, true) then return true end
    end
    return false
end
local UNKNOWN = [[Interface\Icons\INV_Misc_QuestionMark]]
local function ItemIcon(item)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)
    if issecretvalue and issecretvalue(icon) then icon = nil end
    if not icon and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(item) end
    return icon or UNKNOWN
end

---------------------------------------------------------------------------
-- Camping bar: what the settings choose, as an example full bar (not what is in your bags). Professions are in the
-- list at the left; clicking a button shows its profession's switches.
---------------------------------------------------------------------------
S.Register("camping", function(w)
    local CB, D = R.Camping, R.CampingData
    local groupOf, items, names = {}, {}, {}
    for _, group in ipairs(D.GROUPS) do
        local look = R.CampingProfessions and R.CampingProfessions[group.key]
        for _, object in ipairs(group.objects) do groupOf[object.item] = group.key end
        items[#items + 1] = { group.key, group.name, look and look.icon or UNKNOWN, group.name }
        names["group:" .. group.key] = group.name
    end
    items[#items + 1] = { "showFire", "Campfire", ItemIcon(D.FIRES[#D.FIRES].item), "Campfire button" }
    items[#items + 1] = { "showBag", "Sleeping bag", ItemIcon(D.SLEEPING_BAG), "Cozy Sleeping Bag" }
    local rowOf = { showFire = "campingFire", showBag = "campingBag" }

    local function Entries()
        local out = {}
        if CB.Get("showFire") then out[#out + 1] = { item = D.FIRES[#D.FIRES].item, title = "Campfire" } end
        for _, group in ipairs(D.GROUPS) do
            if CB.Get("grp_" .. group.key) then
                local chosen = {}
                for _, object in ipairs(group.objects) do
                    if CB.Get("obj_" .. object.item) then chosen[#chosen + 1] = object end
                end
                if CB.Get("best") then chosen = { chosen[#chosen] } end
                for _, object in ipairs(chosen) do
                    out[#out + 1] = { item = object.item, title = group.name .. ": " .. object.name, object = "group:" .. group.key }
                end
            end
        end
        if CB.Get("showBag") then out[#out + 1] = { item = D.SLEEPING_BAG, title = "Sleeping bag" } end
        return out
    end
    S.VisualEditor(w, {
        page = "camping", name = "Camping bar",
        objectName = function(key) return key == "background" and "Bar" or names[key] end,
        classify = function(row)
            local group = row.id:match("^campingGroup_(.+)$")
            if group then return "group:" .. group end
            local item = tonumber(row.id:match("^campingObject_(%d+)$"))
            if item and groupOf[item] then return "group:" .. groupOf[item] end
            if Has(row.id, "border") then return "border" end
            if Has(row.id, "size", "spacing", "zoom", "perline", "layout", "opacity") then return "background" end
        end,
        library = {
            title = "On the bar", intro = "Click to add or edit.", used = "On the bar. Click to see its choices.", items = items,
            state = function(id)
                local on
                if rowOf[id] then on = CB.Get(id) else on = CB.Get("grp_" .. id) end
                return on == true, nil, true
            end,
            click = function(id, select, write)
                local row = R.SettingsKit.rowsById[rowOf[id] or "campingGroup_" .. id]
                if not row then return end
                local setting = row:GetSetting()
                if rowOf[id] then write(setting, not CB.Get(id)); return select(nil) end
                if not CB.Get("grp_" .. id) then write(setting, true) end
                select("group:" .. id)
            end,
        },
        render = function(box)
            local sample = CB.Sample(box)
            return {
                scale = function() return 1 end,
                update = function()
                    local list = Entries()
                    for _, entry in ipairs(list) do entry.icon = ItemIcon(entry.item) end
                    local fw, fh, places = sample.Update(list)
                    local parts = {}
                    for i, at in ipairs(places) do
                        parts[i] = { key = "button:" .. i, title = list[i].title, object = list[i].object or "background",
                            x = at.x, y = at.y, w = at.size, h = at.size }
                    end
                    return math.max(fw, CB.Get("size")), math.max(fh, CB.Get("size")), parts
                end,
            }
        end,
    })
end)

---------------------------------------------------------------------------
-- Sleeping bag bar: the bar part way through a rest
---------------------------------------------------------------------------
S.Register("campingRest", function(w)
    S.VisualEditor(w, {
        page = "campingRest", name = "Sleeping bag bar",
        classify = function(row)
            if Has(row.id, "border") then return "border" end
            if Has(row.id, "restback") then return "background" end
            if Has(row.id, "resticon") then return "icon" end
            if Has(row.id, "font", "outline", "text", "label", "timer") then return "words" end
            if Has(row.id, "fill", "done", "texture", "smooth", "notch") then return "fill" end
            if Has(row.id, "width", "height", "opacity") then return "background" end   -- the whole bar
        end,
        render = function(box)
            local sample = R.CampingRest.Sample(box)
            return {
                scale = function() return 1 end,
                update = function()
                    local fw, fh, left = sample.Update()
                    local parts = {}
                    if left > 0 then parts[1] = { key = "rest:icon", object = "icon", title = "Icon", x = 0, y = 0, w = fh, h = fh } end
                    local track = math.max(1, fw - left)
                    parts[#parts + 1] = { key = "rest:fill", object = "fill", title = "Progress", x = left, y = 0, w = track, h = fh }
                    parts[#parts + 1] = { key = "rest:words", object = "words", title = "Words and timer", x = left + 2, y = fh * .2,
                        w = math.max(1, track * .4), h = fh * .6 }
                    return fw, fh, parts
                end,
            }
        end,
        onHide = function() if R.CampingRest.StopMove then R.CampingRest.StopMove() end end,
    })
end)

---------------------------------------------------------------------------
-- Notification appearance: a card styled by the cards' own look functions, for whichever look is being edited
---------------------------------------------------------------------------
S.Register("notificationsLook", function(w)
    local L, A = R.NotifyLook, R.Arrival
    local SAMPLES = { arrival = { "Stormwind City", "Elwynn Forest · Alliance Territory" },
        training = { "New training available", "Visit your class trainer" },
        friend = { "Friend online", "Your friend has entered the world" },
        welcome = { "Welcome back", "Continue your adventure" } }
    local OBJECTS = { notifyLookTitleFont = "title", notifyLookTitleColor = "title", notifyLookTextFont = "detail",
        notifyLookBodyColor = "detail", notifyLookDetailColor = "detail", notifyDivider = "divider",
        notifyLookAccentColor = "divider", notifyLookAccentOpacity = "divider", notifyLookTextScale = "background",
        notifyLookOutline = "background", notifyLookTextOpacity = "background", notifyLookBgColor = "background",
        notifyLookBgOpacity = "background", notifyLookPadding = "background" }
    S.VisualEditor(w, {
        page = "notificationsLook", name = "Notification card",
        objectName = function(key) return key == "background" and "Card" or nil end,
        classify = function(row) return OBJECTS[row.id] or "behaviour" end,
        render = function(box)
            local card = CreateFrame("Frame", nil, box)
            card:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
            local function Line(role)
                local fs = card:CreateFontString(nil, "OVERLAY", role == "title" and "GameFontNormalLarge" or "GameFontHighlight")
                fs:SetJustifyH("CENTER"); fs:SetWordWrap(false)
                return fs
            end
            local title, detail = Line("title"), Line("detail")
            local rule = CreateFrame("Frame", nil, card)
            rule.parts = { { texture = rule:CreateTexture(nil, "ARTWORK"), tone = "line", alpha = 1 } }
            rule.parts[1].texture:SetAllPoints()
            return {
                scale = function() return 1 end,
                update = function()
                    local scope = L.Scope()
                    local kind = scope == "shared" and "arrival" or scope
                    if scope == "shared" then
                        for _, candidate in ipairs(L.KINDS) do
                            if not L.Own(candidate) then kind = candidate; break end
                        end
                    end
                    local sample = SAMPLES[kind] or SAMPLES.arrival
                    L.Style(kind, title, { role = "title", path = A.FONT_TITLE, size = 28, fallback = "ZoneTextFont" })
                    L.Style(kind, detail, { role = "detail", path = A.FONT_LINE, size = 17, fallback = "SubZoneTextFont" })
                    title:SetText(sample[1]); detail:SetText(sample[2])
                    local width, pad = 480, 20
                    local th = math.max(20, math.ceil(title:GetStringHeight() or 0))
                    local dh = math.max(14, math.ceil(detail:GetStringHeight() or 0))
                    local ry = pad + th + 8
                    local height = ry + 2 + 10 + dh + pad
                    card:SetSize(width, height)
                    title:ClearAllPoints(); title:SetPoint("TOP", card, "TOP", 0, -pad); title:SetWidth(width - 40)
                    rule:ClearAllPoints(); rule:SetPoint("TOP", card, "TOP", 0, -ry); rule:SetSize(width - 120, 2)
                    detail:ClearAllPoints(); detail:SetPoint("TOP", card, "TOP", 0, -(ry + 12)); detail:SetWidth(width - 40)
                    L.PaintRule(kind, rule, 1)
                    L.Fit(kind, card, { top = title, bottom = detail, width = width - 40 })
                    return width, height, {
                        { key = "title", object = "title", title = "Heading", x = 40, y = pad - 2, w = width - 80, h = th + 4 },
                        { key = "divider", object = "divider", title = "Divider", x = 60, y = ry - 5, w = width - 120, h = 12 },
                        { key = "detail", object = "detail", title = "Text", x = 40, y = ry + 10, w = width - 80, h = dh + 4 },
                    }
                end,
            }
        end,
        onHide = function() L.ClearPreviews() end,
    })
end)

---------------------------------------------------------------------------
-- Food and drink: the two buttons, drawn by the feature's own sample renderer
---------------------------------------------------------------------------
S.Register("food", function(w)
    local FD = R.FoodDrink
    local ICON = { food = [[Interface\Icons\INV_Misc_Food_11]], drink = [[Interface\Icons\INV_Drink_18]] }
    local ROW = { food = "foodDrinkFood", drink = "foodDrinkDrink" }
    local NAME = { food = "Food button", drink = "Drink button" }
    S.VisualEditor(w, {
        page = "food", name = "Food and drink", extra = { "qolMageConjureFoodDrink" },
        objectName = function(key) return key == "background" and "Buttons" or NAME[key] end,
        classify = function(row)
            if row.id == ROW.food then return "food" elseif row.id == ROW.drink then return "drink" end
            if Has(row.id, "border") then return "border" end
            if Has(row.id, "size", "spacing", "layout", "zoom", "opacity", "mouseover", "showcount") then return "background" end
        end,
        library = {
            title = "Buttons", intro = "Click to add or edit.", used = "Shown. Click to edit.",
            items = { { "food", "Food", ICON.food, "Food button" }, { "drink", "Drink", ICON.drink, "Drink button" } },
            state = function(id) return R:Enabled(ROW[id]) == true, nil, true end,
            click = function(id, Select, Write)
                local row = R.SettingsKit.rowsById[ROW[id]]
                if not row then return end
                if not R:Enabled(ROW[id]) then Write(row:GetSetting(), true) end
                Select(id)
            end,
        },
        render = function(box)
            local group = CreateFrame("Frame", nil, box)
            group:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
            local made = {}
            return {
                scale = function() return 1 end,
                update = function()
                    local size, gap = FD.Get("size"), FD.Get("spacing")
                    local vertical = FD.Get("layout") == "vertical"
                    local parts, count = {}, 0
                    for _, key in ipairs({ "food", "drink" }) do
                        local shown = R:Enabled(ROW[key]) == true
                        made[key] = FD.DrawSample(group, made[key], ICON[key], key == "food" and 12 or 8)
                        made[key]:SetShown(shown)
                        if shown then
                            local offset = count * (size + gap)
                            local x, y = vertical and 0 or offset, vertical and offset or 0
                            made[key]:ClearAllPoints()
                            made[key]:SetPoint("TOPLEFT", group, "TOPLEFT", x, -y)
                            parts[#parts + 1] = { key = key, object = key, title = NAME[key], x = x, y = y, w = size, h = size }
                            count = count + 1
                        end
                    end
                    local fw, fh = FD.FootprintFor(math.max(1, count), size, gap, vertical)
                    group:SetSize(fw, fh)
                    group:SetAlpha(FD.Get("buttonOpacity") / 100)
                    return fw, fh, parts
                end,
            }
        end,
    })
    w.review = w.review or {}
    w.review.selectFood = function() w.review.selectPart("food") end
    w.review.selectDrink = function() w.review.selectPart("drink") end
end)

---------------------------------------------------------------------------
-- Fishing HUD: the cast bar, catch list and notice, drawn by Fishing's own renderers with sample figures
---------------------------------------------------------------------------
S.Register("fishingHud", function(w)
    if not R.Fishing and R.FishingLauncher then R.FishingLauncher.Load() end
    local OBJECTS = { fishingCastBar = "cast", fishingCastScale = "cast", fishingList = "list", fishingListScale = "list",
        fishingRows = "list", fishingSort = "list", fishingValueArea = "list", fishingToasts = "toast", fishingToastScale = "toast" }
    local SECTIONS = { ["Fishing HUD"] = true, ["HUD sizing and placement"] = true }
    local PIECES = {
        { key = "toast", module = "Toast", title = "Catch notification", show = "toast.enabled", scale = "toast.scale" },
        { key = "list", module = "CatchList", title = "Catch list", show = "list.enabled", scale = "list.scale" },
        { key = "cast", module = "CastBar", title = "Cast bar", show = "castbar.enabled", scale = "castbar.scale" },
    }
    local NAME = { cast = "Cast bar", list = "Catch list", toast = "Catch notification" }
    S.VisualEditor(w, {
        page = "fishing", name = "Fishing HUD",
        include = function(row) return row.section and SECTIONS[row.section:GetName()] == true end,
        objectName = function(key) return NAME[key] end,
        classify = function(row) return OBJECTS[row.id] or "behaviour" end,
        render = function(box)
            local made = {}
            local note = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            note:SetPoint("CENTER", box, "TOPLEFT", 200, -60)
            return {
                scale = function() return 1 end,
                update = function()
                    local F = R.Fishing
                    note:SetText(F and "" or "TwichUI Fishing isn't loaded yet. It loads out of combat.")
                    if not F then return 400, 120, {} end
                    local size = {}
                    for _, piece in ipairs(PIECES) do
                        local key = piece.key
                        if not made[key] then
                            local module = F[piece.module]
                            local holder = CreateFrame("Frame", nil, box)
                            local frame, draw = module.Sample(holder)
                            made[key] = { holder = holder, frame = frame, draw = draw }
                        end
                        local sample = made[key]
                        local width, height = sample.draw()
                        local scale = F.Store.Get(piece.scale) or 1
                        size[key] = { w = width * scale, h = height * scale, scale = scale }
                        sample.holder:SetAlpha(F.Store.Get(piece.show) == false and .3 or 1)
                    end
                    local toast, list, cast = size.toast, size.list, size.cast
                    local total = math.max(toast.w + 60 + list.w, cast.w)
                    local upper = math.max(toast.h, list.h)
                    local at = { toast = { 0, (upper - toast.h) / 2 }, list = { total - list.w, 0 }, cast = { (total - cast.w) / 2, upper + 30 } }
                    local parts = {}
                    for _, piece in ipairs(PIECES) do
                        local key = piece.key
                        local sample, x, y = made[key], at[key][1], at[key][2]
                        sample.holder:ClearAllPoints()
                        sample.holder:SetPoint("TOPLEFT", box, "TOPLEFT", x, -y)
                        sample.holder:SetSize(size[key].w, size[key].h)
                        sample.frame:SetScale(size[key].scale)
                        sample.frame:ClearAllPoints()
                        sample.frame:SetPoint("TOPLEFT", sample.holder, "TOPLEFT", 0, 0)
                        parts[#parts + 1] = { key = key, object = key, title = piece.title, x = x, y = y, w = size[key].w, h = size[key].h }
                    end
                    return total, upper + 30 + cast.h, parts
                end,
            }
        end,
    })
end)

---------------------------------------------------------------------------
-- Navigation appearance: the real preview frame and arrow, and a sample route drawn by the map painter
---------------------------------------------------------------------------
S.Register("navigationLook", function(w)
    local NF, NP = R.NavFrame, R.NavPrefs
    local TRAIL_W, TRAIL_H = 360, 130
    local NAME = { frame = "Frame", words = "Text", arrow = "Arrow", trail = "Map trail" }
    S.VisualEditor(w, {
        page = "navigationLook", name = "Navigation",
        objectName = function(key) return NAME[key] end,
        classify = function(row)
            if Has(row.id, "trail", "ants", "antspeed") then return "trail" end
            if Has(row.id, "arrow") then return "arrow" end
            if Has(row.id, "font", "textsize", "titlecolor", "textcolor", "accent") then return "words" end
            if Has(row.id, "framescale", "theme", "border", "bgtexture", "bgcolor", "bgopacity", "background") then return "frame" end
            return "behaviour"
        end,
        render = function(box)
            local frame = NF.New(true, "TwichUINavigationCanvas")
            local f = frame.f
            f:SetParent(box); f:SetClampedToScreen(false)
            local arrow, drawArrow
            if R.NavArrow then arrow, drawArrow = R.NavArrow.Sample(box) end
            local map = CreateFrame("Frame", nil, box)
            map:SetSize(TRAIL_W, TRAIL_H)
            local shade = map:CreateTexture(nil, "BACKGROUND")
            shade:SetAllPoints(); shade:SetColorTexture(0.10, 0.11, 0.09, 1)
            local painter = R.NavPaint.New(map)
            local function Trail()
                local xs, ys = {}, {}
                for i, p in ipairs({ { .09, .76 }, { .22, .46 }, { .41, .58 }, { .6, .3 }, { .76, .62 }, { .92, .34 } }) do
                    xs[i], ys[i] = TRAIL_W * p[1], -TRAIL_H * p[2]
                end
                local r, g, b = NP.Rgb(NP.Get("trailColor"))
                local a, thickness = NP.Get("trailOpacity") / 100, NP.Get("trailWidth")
                painter:Begin()
                if NP.Get("trailStyle") == "dots" then
                    local dx, dy = {}, {}
                    local n = R.NavPaint.Ants(xs, ys, #xs, 12, 0, 200, dx, dy)
                    for i = 1, n do painter:Dot(dx[i], dy[i], thickness + 3, r, g, b, a) end
                else
                    for i = 1, #xs - 1 do painter:Line(xs[i], ys[i], xs[i + 1], ys[i + 1], r, g, b, a, thickness) end
                end
                painter:End()
            end
            return {
                scale = function() return 1 end,
                update = function()
                    local attached = NP.Get("arrowAttached")
                    if arrow then
                        drawArrow()
                        arrow:SetParent(attached and f or box)
                        arrow:SetScale(attached and 0.8 or NP.Get("arrowScale") / 100)
                        frame.arrowSlot = attached and arrow or nil
                    end
                    frame:Style(); frame:Update(NF.SAMPLE); frame:Layout(); frame:Show()
                    local scale = NP.Get("frameScale") / 100
                    local fw, fh = f:GetWidth() * scale, f:GetHeight() * scale
                    local total = math.max(fw, TRAIL_W)
                    local left = (total - fw) / 2
                    f:ClearAllPoints(); f:SetPoint("TOPLEFT", box, "TOPLEFT", left / scale, 0)
                    local parts = {
                        { key = "frame", object = "frame", title = "Frame", x = left, y = 0, w = fw, h = fh },
                        { key = "words", object = "words", title = "Text", x = left + fw * .22, y = fh * .2, w = fw * .66, h = fh * .6, level = 13 },
                    }
                    local y = fh + 16
                    if arrow then
                        local s = attached and scale * 0.8 or NP.Get("arrowScale") / 100
                        local aw, ah = arrow:GetWidth() * s, arrow:GetHeight() * s
                        if attached then
                            parts[#parts + 1] = { key = "arrow", object = "arrow", title = "Arrow", x = left + 4, y = fh * .25, w = aw, h = fh * .7, level = 14 }
                        else
                            arrow:ClearAllPoints(); arrow:SetPoint("TOPLEFT", box, "TOPLEFT", (total - aw) / 2 / s, -y / s)
                            parts[#parts + 1] = { key = "arrow", object = "arrow", title = "Arrow", x = (total - aw) / 2, y = y, w = aw, h = ah }
                            y = y + ah + 16
                        end
                    end
                    map:ClearAllPoints(); map:SetPoint("TOPLEFT", box, "TOPLEFT", (total - TRAIL_W) / 2, -y)
                    Trail()
                    parts[#parts + 1] = { key = "trail", object = "trail", title = "Map trail", x = (total - TRAIL_W) / 2, y = y, w = TRAIL_W, h = TRAIL_H }
                    return total, y + TRAIL_H, parts
                end,
            }
        end,
    })
    w.review = w.review or {}
    w.review.combatTab = function(key) return w.review.selectPart(key == "trail" and "trail" or "frame") end
end)
