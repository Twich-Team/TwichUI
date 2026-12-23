-- Adapters that put a feature's own rendering on the lightweight Canvas (VisualEditor.lua). Loaded after the
-- pages they replace, so each registration here is the one the Settings Center opens.
local R = TwichUI
local S, C, K = R.SettingsCenter, R.DesignComponents, R.SettingsKit

---------------------------------------------------------------------------
-- Marker bar: the bar as the game draws it, without the secure buttons. Nothing here can mark anything.
---------------------------------------------------------------------------
S.Register("markersBar", function(w)
    local M, B = R.Markers, R.MarkerBar
    local CLEAR = [[Interface\Buttons\UI-GroupLoot-Pass-Up]]
    local function Name(id) return id == 0 and "Clear marker button" or M.Name("target", id) end
    local function Included(id)
        if id == 0 then return B.Get("remove") end
        return B.Get("show" .. id)
    end
    local function Saved(key)
        return { GetValue = function() return B.Get(key) end, SetValue = function(_, value) B.Set(key, value) end }
    end
    -- the eight ticks and the order are the bar's saved values; the clear button has its own registered row
    local values = { order = Saved("order") }
    for id = 1, M.COUNT do values["show" .. id] = Saved("show" .. id) end
    local items = {}
    for id = 1, M.COUNT do items[#items + 1] = { id, Name(id), M.Texture("target", id), Name(id) } end
    items[#items + 1] = { 0, Name(0), CLEAR, Name(0) }
    -- puts id before the given marker (nil: at the end); the clear button always stays last
    local function Move(id, before)
        if id == 0 or id == before then return end
        local list = B.Order()
        for i, other in ipairs(list) do if other == id then table.remove(list, i); break end end
        local at = #list + 1
        for i, other in ipairs(list) do if other == before then at = i; break end end
        table.insert(list, at, id)
        B.SetOrder(list)
    end
    local function Include(id, on)
        if id == 0 then B.Set("remove", on) else B.Set("show" .. id, on) end
    end

    S.VisualEditor(w, {
        page = "markersBar", name = "Marker bar", whole = "Whole bar", values = values,
        shared = "Size and spacing are set for the whole bar.",
        objectName = function(key) return key == "background" and "Background" or nil end,
        classify = function(row)
            local id = row.id:lower()
            if id == "markerbarremove" then return "clear" end
            if id:find("iconsize", 1, true) or id:find("spacing", 1, true) or id:find("scale", 1, true) or id:find("reset-the-bar-s-look", 1, true) then return "whole" end
        end,
        -- the canvas is the preview, so the look's own preview button is not repeated here
        include = function(row) return row.id ~= "markersBar:preview" end,
        quick = { whole = { { "markerBarIconSize", "Size" }, { "markerBarSpacing", "Space" } } },
        elements = {
            title = "Markers", intro = "Click or drag onto the bar.", used = "On the bar. Drag to move it.", items = items,
            addLabel = "Add to bar", removeLabel = "Remove from bar",
            name = Name,
            object = function(id) return id == 0 and "clear" or nil end,
            state = function(id)
                local on = Included(id)
                return on, id == 0 and "Clicking it in game clears your target's marker. It always sits last." or nil, on
            end,
            add = function(id, before) Include(id, true); if before then Move(id, before) end end,
            remove = function(id) Include(id, false) end,
            move = Move,
            movable = function(id) return id ~= 0 end,
        },
        render = function(box)
            local sample = B.Sample(box)
            return {
                scale = function() return B.Get("scale") / 100 end,
                update = function()
                    local fw, fh = sample.Update()
                    local size, gap, parts = B.Get("iconSize"), B.Get("spacing"), {}
                    local pad = (fh - size) / 2
                    for i, id in ipairs(B.Items()) do
                        parts[#parts + 1] = { key = "marker:" .. id, element = id, object = id == 0 and "clear" or nil, title = Name(id),
                            x = pad + (i - 1) * (size + gap), y = pad, w = size, h = size }
                    end
                    return math.max(fw, size + pad * 2), fh, parts
                end,
            }
        end,
        onHide = function() if B.ShowPreview then B.ShowPreview(false) end end,
    })
    w.focus["markersBar:preview"] = w.focus["markersBar:preview"] or w   -- the Canvas is the preview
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
    local KEY = { fire = "showFire", bag = "showBag" }
    local NAME = { fire = "Campfire", bag = "Sleeping bag" }
    local items, groupOf = {}, {}
    local icons = { fire = ItemIcon(D.FIRES[#D.FIRES].item), bag = ItemIcon(D.SLEEPING_BAG) }
    for _, group in ipairs(D.GROUPS) do
        local look = R.CampingProfessions and R.CampingProfessions[group.key]
        KEY[group.key], NAME[group.key] = "grp_" .. group.key, group.name
        icons[group.key] = look and look.icon or UNKNOWN
        for _, object in ipairs(group.objects) do groupOf[object.item] = group.key end
    end
    for _, unit in ipairs(R.CampingState.DefaultOrder()) do items[#items + 1] = { unit, NAME[unit], icons[unit], NAME[unit] } end
    local function Object(unit) return (unit == "fire" or unit == "bag") and unit or "group:" .. unit end

    -- what this character's bar holds, read once per paint by the renderer below
    local list, usable, drawn = {}, {}, {}
    local function Unit(entry)
        if entry.kind == "fire" then return "fire" elseif entry.kind == "bag" then return "bag" end
        return entry.group
    end
    local function Move(unit, before)
        if unit == before then return end
        local order = CB.Order()
        for i, other in ipairs(order) do if other == unit then table.remove(order, i); break end end
        local at = #order + 1
        for i, other in ipairs(order) do if other == before then at = i; break end end
        table.insert(order, at, unit)
        CB.SetOrder(order)
    end

    S.VisualEditor(w, {
        page = "camping", name = "Camping bar", whole = "Whole bar",
        values = { order = { GetValue = function() return CB.Get("order") end, SetValue = function(_, value) CB.Set("order", value) end } },
        objectName = function(key)
            local group = key:match("^group:(.+)$")
            return group and NAME[group] or NAME[key]
        end,
        vertical = function() return CB.Get("layout") == "vertical" end,
        classify = function(row)
            local group = row.id:match("^campingGroup_(.+)$")
            if group then return "group:" .. group end
            local item = tonumber(row.id:match("^campingObject_(%d+)$"))
            if item and groupOf[item] then return "group:" .. groupOf[item] end
            if row.id == "campingFire" then return "fire" end
            if row.id == "campingBag" then return "bag" end
            if Has(row.id, "border") then return "border" end
            if Has(row.id, "campingeat") then return "behaviour" end
            if Has(row.id, "size", "spacing", "zoom", "perline", "layout", "opacity", "mouseover", "showcount", "reset-look") then return "whole" end
        end,
        quick = { whole = { { "campingSize", "Size" }, { "campingSpacing", "Space" } } },
        partMenu = function(part, write)
            local item = tonumber(part.key:match(":(%d+)$"))
            local row = item and R.SettingsKit.rowsById["campingObject_" .. item]
            if not row then return {} end
            return { { label = "Leave this object off", destructive = true, action = function() write(row:GetSetting(), false) end } }
        end,
        elements = {
            title = "On the bar", intro = "Click or drag onto the bar.", used = "On the bar. Drag to move it.", items = items,
            addLabel = "Add to bar", removeLabel = "Remove from bar", filterLabel = "Show unavailable",
            name = function(unit) return NAME[unit] end,
            object = Object,
            listed = function(unit) return usable[unit] == true end,
            state = function(unit)
                local on = CB.Get(KEY[unit]) == true
                local note
                -- hidden is your choice; unavailable is what this character can use. They are said apart.
                if not usable[unit] then
                    note = on and "Unavailable: nothing for this in your bags or professions yet. It shows once there is."
                        or "Unavailable to this character, and you have also hidden it."
                elseif not on then note = "Hidden by you. This character could use it."
                elseif not drawn[unit] then note = "Turned on, with nothing to show for this character right now." end
                return on, note, drawn[unit] == true
            end,
            add = function(unit, before) CB.Set(KEY[unit], true); if before then Move(unit, before) end end,
            remove = function(unit) CB.Set(KEY[unit], false) end,
            move = Move,
        },
        render = function(box)
            local sample = CB.Sample(box)
            local empty = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            empty:SetPoint("CENTER", box, "TOPLEFT", 130, -20)
            return {
                scale = function() return 1 end,
                update = function()
                    list, usable = CB.Preview()
                    drawn = {}
                    local fw, fh, places = sample.Update(list)
                    local parts = {}
                    for i, at in ipairs(places) do
                        local entry = list[i]
                        local unit = Unit(entry)
                        if unit then drawn[unit] = true end
                        parts[i] = { key = (unit or entry.kind) .. ":" .. tostring(entry.item or entry.spell), element = unit,
                            object = unit and Object(unit) or nil, parent = entry.group and NAME[entry.group] or nil,
                            title = entry.kind == "eat" and "Eat button" or entry.group and entry.name or NAME[unit],
                            x = at.x, y = at.y, w = at.size, h = at.size }
                    end
                    empty:SetText(#list == 0 and "Nothing on the bar yet.\nTry Show unavailable." or "")
                    if #list == 0 then return 260, 40, parts end
                    return fw, fh, parts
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
        page = "campingRest", name = "Sleeping bag bar", whole = "Whole bar",
        objectName = function(key) return ({ words = "Words", timer = "Timer", notches = "Minute notches" })[key] end,
        classify = function(row)
            if Has(row.id, "border") then return "border" end
            if Has(row.id, "restback") then return "background" end
            if Has(row.id, "resticon") then return "icon" end
            if Has(row.id, "resttimer") then return "timer" end
            if Has(row.id, "restnotch") then return "notches" end
            if Has(row.id, "font", "outline", "text", "label", "timer") then return "words" end
            if Has(row.id, "fill", "done", "texture", "smooth", "notch") then return "fill" end
            if Has(row.id, "width", "height", "opacity") then return "whole" end
        end,
        render = function(box)
            local sample = R.CampingRest.Sample(box)
            return {
                scale = function() return 1 end,
                update = function()
                    local fw, fh, left = sample.Update()
                    local parts = {}
                    if left > 0 then parts[1] = { key = "rest:icon", element = "icon", object = "icon", title = "Icon", x = 0, y = 0, w = fh, h = fh } end
                    local track = math.max(1, fw - left)
                    parts[#parts + 1] = { key = "rest:fill", object = "fill", title = "Progress", x = left, y = 0, w = track, h = fh }
                    parts[#parts + 1] = { key = "rest:words", object = "words", title = "Words", x = left + 2, y = fh * .2,
                        w = math.max(1, track * .4), h = fh * .6 }
                    parts[#parts + 1] = { key = "rest:timer", object = "timer", title = "Timer", x = left + track * .7, y = fh * .2,
                        w = math.max(1, track * .3 - 2), h = fh * .6 }
                    -- the first of the two minute marks, where they can be picked without covering the words
                    parts[#parts + 1] = { key = "rest:notches", object = "notches", title = "Minute notches",
                        x = left + track / 3 - 5, y = 0, w = 10, h = fh }
                    return fw, fh, parts
                end,
            }
        end,
        elements = {
            title = "Parts", intro = "Click to add or edit.", used = "Shown. Click to edit.",
            items = { { "icon", "Sleeping bag icon", ItemIcon(R.CampingData.SLEEPING_BAG), "Sleeping bag icon" } },
            addLabel = "Show icon", removeLabel = "Hide icon",
            name = function() return "Icon" end,
            object = function() return "icon" end,
            state = function() local on = R.Camping.Get("restIcon") == true; return on, nil, on end,
            add = function() R.Camping.Set("restIcon", true) end,
            remove = function() R.Camping.Set("restIcon", false) end,
        },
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
        notifyLookAccentColor = "divider", notifyLookAccentOpacity = "divider", notifyLookTextScale = "whole",
        notifyLookOutline = "whole", notifyLookTextOpacity = "whole", notifyLookBgColor = "background",
        notifyLookBgOpacity = "background", notifyLookPadding = "background" }
    S.VisualEditor(w, {
        page = "notificationsLook", name = "Notification card", whole = "Whole card", single = true,
        objectName = function(key) return key == "background" and "Backdrop" or nil end,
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
                    -- the outline hugs the words rather than the whole line
                    local function Hug(text) return math.min(width - 40, math.ceil(text:GetStringWidth() or 0) + 24) end
                    local tw, dw = Hug(title), Hug(detail)
                    return width, height, {
                        { key = "title", object = "title", title = "Heading", x = (width - tw) / 2, y = pad - 2, w = tw, h = th + 4 },
                        { key = "divider", object = "divider", title = "Divider", x = 60, y = ry - 5, w = width - 120, h = 12 },
                        { key = "detail", object = "detail", title = "Text", x = (width - dw) / 2, y = ry + 10, w = dw, h = dh + 4 },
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
        page = "food", name = "Food and drink", whole = "Both buttons", surfaceNote = "Applies to both buttons.", extra = { "qolMageConjureFoodDrink" },
        objectName = function(key) return NAME[key] end,
        classify = function(row)
            if row.id == ROW.food then return "food" elseif row.id == ROW.drink then return "drink" end
            if Has(row.id, "border") then return "border" end
            if Has(row.id, "size", "spacing", "layout", "zoom", "opacity", "mouseover", "showcount") then return "whole" end
        end,
        quick = { whole = { { "foodDrinkSize", "Size" }, { "foodDrinkSpacing", "Space" } } },
        vertical = function() return FD.Get("layout") == "vertical" end,
        elements = {
            title = "Buttons", intro = "Click to add or edit.", used = "Shown. Click to edit.",
            items = { { "food", "Food", ICON.food, "Food button" }, { "drink", "Drink", ICON.drink, "Drink button" } },
            addLabel = "Show button", removeLabel = "Hide button",
            name = function(key) return NAME[key] end,
            object = function(key) return key end,
            state = function(key) local on = R:Enabled(ROW[key]) == true; return on, nil, on end,
            add = function(key) local row = R.SettingsKit.rowsById[ROW[key]]; if row then row:GetSetting():SetValue(true) end end,
            remove = function(key) local row = R.SettingsKit.rowsById[ROW[key]]; if row then row:GetSetting():SetValue(false) end end,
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
                            parts[#parts + 1] = { key = key, element = key, object = key, title = NAME[key], x = x, y = y, w = size, h = size }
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
    local SHOW = { cast = "fishingCastBar", list = "fishingList", toast = "fishingToasts" }
    S.VisualEditor(w, {
        page = "fishing", name = "Fishing HUD",
        include = function(row) return row.section and SECTIONS[row.section:GetName()] == true end,
        objectName = function(key) return NAME[key] end,
        classify = function(row) return OBJECTS[row.id] or "behaviour" end,
        elements = {
            title = "HUD pieces", intro = "Click to add or edit.", used = "Shown. Click to edit.",
            items = { { "cast", "Cast bar", [[Interface\Icons\Trade_Fishing]], "Cast bar" },
                { "list", "Catch list", [[Interface\Icons\INV_Misc_Fish_02]], "Catch list" },
                { "toast", "Catch notification", [[Interface\Icons\INV_Misc_Fish_19]], "Catch notification" } },
            addLabel = "Show", removeLabel = "Hide",
            name = function(key) return NAME[key] end,
            object = function(key) return key end,
            state = function(key)
                local row = R.SettingsKit.rowsById[SHOW[key]]
                local on = row ~= nil and row:GetSetting():GetValue() == true
                return on, nil, on
            end,
            add = function(key) local row = R.SettingsKit.rowsById[SHOW[key]]; if row and row:Enabled() then row:GetSetting():SetValue(true) end end,
            remove = function(key) local row = R.SettingsKit.rowsById[SHOW[key]]; if row and row:Enabled() then row:GetSetting():SetValue(false) end end,
        },
        render = function(box)
            local made = {}
            local note = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            note:SetPoint("CENTER", box, "TOPLEFT", 200, -60)
            -- a fishing scene behind the pieces, so they are seen as they sit during play
            local scene = box:CreateTexture(nil, "BACKGROUND")
            scene:SetTexture(R.PATH .. [[media\adventure\scene-camp.tga]])
            scene:SetTexCoord(0, 1, .12, .88); scene:SetVertexColor(.5, .55, .6)
            scene:SetAlpha(.18)   -- enough to place the pieces in the world, never competing with them
            -- the cast bar fills and starts over while the preview is on screen
            local runner, elapsed = CreateFrame("Frame", nil, box), 0
            runner:SetScript("OnUpdate", function(_, step)
                elapsed = (elapsed + step) % 18
                local cast = made.cast
                if cast and not R:Enabled("arrivalReducedMotion") then
                    local p = elapsed / 18
                    cast.draw(p, p < .08 and "casting" or p > .92 and "caught" or "line")
                end
            end)
            return {
                scale = function() return 1 end,
                update = function(focus)
                    local F = R.Fishing
                    note:SetText(F and "" or "TwichUI Fishing isn't loaded yet. It loads out of combat.")
                    scene:SetShown(F ~= nil)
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
                        -- choosing one piece sets the others back, so it can be worked on alone
                        local alpha = F.Store.Get(piece.show) == false and .3 or 1
                        if focus and SHOW[focus] and focus ~= key then alpha = math.min(alpha, .6) end
                        sample.holder:SetAlpha(alpha)
                    end
                    local toast, list, cast = size.toast, size.list, size.cast
                    local middle = math.max(toast.w, cast.w)
                    local total = math.max(middle + list.w + 72, 560)
                    local tall = math.max(toast.h + cast.h + 190, list.h + 60, 340)
                    local left = total - list.w - 48
                    local at = { toast = { 24 + (left - toast.w) / 2, 46 }, list = { total - list.w - 24, (tall - list.h) / 2 },
                        cast = { 24 + (left - cast.w) / 2, tall - cast.h - 70 } }
                    scene:ClearAllPoints(); scene:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0); scene:SetSize(total, tall)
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
                        parts[#parts + 1] = { key = key, element = key, object = key, title = piece.title, x = x, y = y, w = size[key].w, h = size[key].h }
                    end
                    return total, tall, parts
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
    local TRAIL_W, TRAIL_H = 480, 300
    local NAME = { frame = "Frame", words = "Text", arrow = "Arrow", trail = "Map trail" }
    S.VisualEditor(w, {
        page = "navigationLook", name = "Navigation", single = true,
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
            -- the live frame sits at its own strata; the sample has to draw on the canvas, above the window behind it
            f:SetFrameStrata(box:GetFrameStrata()); f:SetFrameLevel(box:GetFrameLevel() + 5)
            local arrow, drawArrow
            if R.NavArrow then arrow, drawArrow = R.NavArrow.Sample(box) end
            local map = CreateFrame("Frame", nil, box)
            map:SetSize(TRAIL_W, TRAIL_H)
            local shade = map:CreateTexture(nil, "BACKGROUND")
            shade:SetAllPoints(); shade:SetColorTexture(0.10, 0.11, 0.09, 1)
            map:SetClipsChildren(true)
            -- the game's own map art for Elwynn Forest (or wherever you are), so the route is judged on a real map
            local tiles = {}
            local function Art()
                local id = 1429
                local layers = C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayers(id)
                if not (layers and layers[1]) then
                    id = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
                    layers = id and C_Map.GetMapArtLayers and C_Map.GetMapArtLayers(id)
                end
                local layer = layers and layers[1]
                local files = layer and C_Map.GetMapArtLayerTextures and C_Map.GetMapArtLayerTextures(id, 1)
                if not files or #files == 0 then return end
                local columns, rows = math.ceil(layer.layerWidth / layer.tileWidth), math.ceil(layer.layerHeight / layer.tileHeight)
                -- the whole map fitted to the preview's width, centered
                local k = TRAIL_W / layer.layerWidth
                local top = (layer.layerHeight * k - TRAIL_H) / 2
                for row = 0, rows - 1 do
                    for column = 0, columns - 1 do
                        local i = row * columns + column + 1
                        local tile = tiles[i] or map:CreateTexture(nil, "BORDER")
                        tiles[i] = tile
                        tile:SetTexture(files[i])
                        tile:SetSize(layer.tileWidth * k, layer.tileHeight * k)
                        tile:ClearAllPoints()
                        tile:SetPoint("TOPLEFT", map, "TOPLEFT", column * layer.tileWidth * k, top - row * layer.tileHeight * k)
                    end
                end
            end
            local painter = R.NavPaint.New(map)
            local phase = 0
            local function Trail()
                local xs, ys = {}, {}
                for i, p in ipairs({ { .08, .9 }, { .2, .8 }, { .34, .76 }, { .5, .7 }, { .66, .72 }, { .8, .64 }, { .92, .56 } }) do
                    xs[i], ys[i] = TRAIL_W * p[1], -TRAIL_H * p[2]
                end
                local r, g, b = NP.Rgb(NP.Get("trailColor"))
                local a, thickness = NP.Get("trailOpacity") / 100, NP.Get("trailWidth")
                painter:Begin()
                local moving = NP.Get("ants") and not NP.ReducedMotion()
                local dx, dy = {}, {}
                if NP.Get("trailStyle") == "dots" then
                    local n = R.NavPaint.Ants(xs, ys, #xs, 12, moving and phase or 0, 200, dx, dy)
                    for i = 1, n do painter:Dot(dx[i], dy[i], thickness + 3, r, g, b, a) end
                else
                    for i = 1, #xs - 1 do painter:Line(xs[i], ys[i], xs[i + 1], ys[i + 1], r, g, b, a, thickness) end
                    if moving then
                        local n = R.NavPaint.Ants(xs, ys, #xs, 24, phase, 120, dx, dy)
                        for i = 1, n do painter:Dot(dx[i], dy[i], thickness + 2, math.min(1, r + .35), math.min(1, g + .35), math.min(1, b + .35), math.min(1, a + .1)) end
                    end
                end
                painter:Dot(xs[#xs], ys[#ys], 2 * thickness + 5, r, g, b, math.min(1, a + .15))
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
                    f:ClearAllPoints(); f:SetPoint("TOPLEFT", box, "TOPLEFT", left / scale, -10 / scale)
                    f:SetFrameLevel(map:GetFrameLevel() + 5)
                    local parts = {
                        { key = "frame", object = "frame", title = "Frame", x = left, y = 10, w = fw, h = fh },
                        { key = "words", object = "words", title = "Text", x = left + fw * .22, y = 10 + fh * .2, w = fw * .66, h = fh * .6, level = 13 },
                    }
                    local y = fh + 18
                    if arrow then
                        local s = attached and scale * 0.8 or NP.Get("arrowScale") / 100
                        local aw, ah = arrow:GetWidth() * s, arrow:GetHeight() * s
                        if attached then
                            parts[#parts + 1] = { key = "arrow", object = "arrow", title = "Arrow", x = left + 4, y = 10 + fh * .25, w = aw, h = fh * .7, level = 14 }
                        else
                            arrow:ClearAllPoints(); arrow:SetPoint("TOPLEFT", box, "TOPLEFT", (total - aw) / 2 / s, -y / s)
                            arrow:SetFrameLevel(map:GetFrameLevel() + 5)
                            parts[#parts + 1] = { key = "arrow", object = "arrow", title = "Arrow", x = (total - aw) / 2, y = y, w = aw, h = ah }
                            y = y + ah + 16
                        end
                    end
                    map:ClearAllPoints(); map:SetPoint("TOPLEFT", box, "TOPLEFT", (total - TRAIL_W) / 2, 0)
                    Art(); Trail()
                    if not map:GetScript("OnUpdate") then
                        local wait = 0
                        map:SetScript("OnUpdate", function(_, step)
                            phase = (phase + step * NP.Get("antSpeed") * 12) % 10000
                            wait = wait + step
                            if wait >= .05 and NP.Get("ants") and not NP.ReducedMotion() then wait = 0; Trail() end
                        end)
                    end
                    parts[#parts + 1] = { key = "trail", object = "trail", title = "Map trail", x = (total - TRAIL_W) / 2, y = 0, w = TRAIL_W, h = TRAIL_H, level = 8 }
                    return total, math.max(TRAIL_H, y + 8), parts
                end,
            }
        end,
    })
    w.review = w.review or {}
    w.review.combatTab = function(key) return w.review.selectPart(key == "trail" and "trail" or "frame") end
end)

---------------------------------------------------------------------------
-- The vendor restocking question: the real window with made-up items (R.RestockPrompt.Embed). Its buttons only
-- report here; nothing is bought, no merchant is involved and the bags are not read.
---------------------------------------------------------------------------
function S.RestockAppearance(parent, width, height, owner)
    local pane = C.Frame(owner.ctx, "Frame", parent)
    pane.ctx, pane.width, pane.page, pane.focus, pane.review = owner.ctx, width, "restock", {}, {}
    pane.refreshers = owner.refreshers
    pane:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    pane:SetSize(width, height + 88)
    S.VisualEditor(pane, {
        page = "restock", name = "Restock question", whole = "Whole window", height = height,
        margins = { 30, 60 },   -- the question is tall: give it the canvas
        include = function(row) return row.section and row.section:GetName() == "Question window appearance" and row.kind ~= "status" end,
        classify = function(row)
            local id = row.id:lower()
            if id:find("border", 1, true) then return "border" end
            if id:find("bg", 1, true) then return "background" end
            return "whole"
        end,
        render = function(box)
            local window
            return {
                scale = function() return 1 end,
                update = function()
                    if not window then
                        local prompt = R.RestockPrompt
                        window = prompt and prompt.Embed and prompt.Embed(box)
                        if not window then return 1, 1, {} end
                        window:ClearAllPoints()
                        window:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
                    end
                    window:Redraw()
                    window:Show()
                    return window:GetWidth(), window:GetHeight(), {}
                end,
            }
        end,
        onHide = function()
            local prompt = R.RestockPrompt
            if prompt and prompt.IsPreview() then prompt.Hide() end
        end,
    })
    return pane
end

---------------------------------------------------------------------------
-- The Sleeping Bag guide button (R.CozyBagButton.Sample). The guide itself stays on its page as ordinary settings.
---------------------------------------------------------------------------
function S.CozyButtonCanvas(parent, width, height, owner, include)
    local pane = C.Frame(owner.ctx, "Frame", parent)
    pane.ctx, pane.width, pane.page, pane.focus, pane.review = owner.ctx, width, "cozyBag", {}, {}
    pane.refreshers = owner.refreshers
    pane:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)   -- without a point the whole tab draws nothing
    pane:SetSize(width, height + 88)
    local function Words()
        local row = K.rowsById.cozyBagButtonLabel
        return row, row and row:GetSetting()
    end
    local function Set(value)
        local row, setting = Words()
        if setting and row:Enabled() then setting:SetValue(value) end
    end
    S.VisualEditor(pane, {
        page = "cozyBag", name = "Guide button", whole = "Whole button", height = height, include = include,
        classify = function() return "whole" end,
        quick = { whole = { { "cozyBagButtonSize", "Size" }, { "cozyBagButtonOpacity", "Opacity" } } },
        shared = "Choose Whole button for its size and visibility.",
        elements = {
            title = "Parts", intro = "Click to add or edit.", used = "Shown. Click to edit.",
            items = { { "words", "Sleeping Bag words", R.Icons.Path("sleepingBag", 64), "Words beside the icon" } },
            addLabel = "Show words", removeLabel = "Hide words",
            name = function() return "Words" end,
            object = function() return "words" end,
            state = function() local on = R.CozyBagButton.Get("label") == "name"; return on, nil, on end,
            add = function() Set("name") end,
            remove = function() Set("icon") end,
        },
        render = function(box)
            local sample
            return {
                scale = function() return 1 end,
                update = function()
                    sample = sample or R.CozyBagButton.Sample(box)
                    sample.frame:ClearAllPoints(); sample.frame:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
                    local w, h, size, words = sample.Update()
                    local parts = { { key = "cozy:icon", title = "Icon", object = "whole", x = 0, y = 0, w = size, h = h } }
                    if words > 0 then
                        parts[2] = { key = "cozy:words", element = "words", object = "words", title = "Words", x = size + 6, y = 0, w = words, h = h }
                    end
                    return w, h, parts
                end,
            }
        end,
    })
    return pane
end

---------------------------------------------------------------------------
-- Map toolbar: the real bar (pins/MapTools.lua). Buttons are added, removed and dragged into order; the search field
-- keeps its place at the front. The bar's look is fixed, so there is nothing to format.
---------------------------------------------------------------------------
S.Register("mapToolbar", function(w)
    local T, PL = R.MapTools, R.PinsLook
    if not (T and T.CreatePreview and PL) then return end
    local SWITCH = { search = "pinsNpcSearch", filter = "pinsNpcFilter" }
    local PREF = { search = "npcSearch", filter = "npcFilter" }
    local function Name(id)
        if id == "search" then return "NPC search" end
        if id == "filter" then return "NPC filter" end
        if id == "guild" then return "Guild sharing" end
        for _, tool in ipairs(T.TOOLS) do if tool.id == id then return tool.name end end
        return id
    end
    local function Art(id)
        if id == "search" then return R.Icons.Path("vendors", 64) end
        if id == "guild" then return T.GuildArt() end
        for _, tool in ipairs(T.TOOLS) do if tool.id == id then return T.ICON_PATH .. tool.icon end end
        return T.ICON_PATH .. "filter"
    end
    -- why a chosen button is not on the bar right now
    local function Missing(id)
        if (id == "search" or id == "filter") and not R:Enabled("npcMap") then return "Needs Vendors and trainers." end
        if id == "nav" and not T.NavOn() then return "Shows while Navigation is on." end
        if id == "guild" and not (R.GuildLoc and R.GuildLoc.State() ~= "off") then return "Shows while Guild Locations is on." end
    end
    local function Included(id)
        if PREF[id] and not PL.Pref(PREF[id]) then return false end
        return id == "search" or not T.Off(id)
    end
    local function SetOff(id, off)
        local list = {}
        for _, other in ipairs(T.Order()) do
            local gone = T.Off(other)
            if other == id then gone = off end
            if gone then list[#list + 1] = other end
        end
        PL.SetPref("toolbarOff", table.concat(list, ","))
    end
    local function Switch(id, on)
        local row = K.rowsById[SWITCH[id] or ""]
        local setting = row and row:GetSetting()
        if setting and row:Enabled() then setting:SetValue(on) end
    end
    local function Move(id, before)
        if id == "search" or id == before then return end
        local order = T.Order()
        for i, other in ipairs(order) do if other == id then table.remove(order, i); break end end
        local at = before == "search" and 1 or #order + 1
        for i, other in ipairs(order) do if other == before then at = i; break end end
        table.insert(order, at, id)
        PL.SetPref("toolbarOrder", table.concat(order, ","))
    end
    local function Saved(key)
        return { GetValue = function() return PL.Pref(key) end, SetValue = function(_, value) PL.SetPref(key, value) end }
    end
    local items = {}
    for _, id in ipairs({ "search", "pin", "group", "ping", "nav", "filter", "guild" }) do items[#items + 1] = { id, Name(id), Art(id), Name(id) } end

    S.VisualEditor(w, {
        page = "mapToolbar", name = "Map toolbar", whole = "Whole bar", single = true,
        maxFit = 3,   -- a thin strip: it may be drawn larger than other designs
        values = { toolbarOrder = Saved("toolbarOrder"), toolbarOff = Saved("toolbarOff") },
        shared = "This button has no settings of its own. Drag it to move it.",
        classify = function(row)
            for id, rowId in pairs(SWITCH) do if row.id == rowId then return id end end
            return "whole"
        end,
        elements = {
            title = "Tools", intro = "Click or drag onto the bar.", used = "On the bar. Drag to move it.", items = items,
            addLabel = "Add to bar", removeLabel = "Remove from bar",
            name = Name,
            object = function(id) return SWITCH[id] and id or nil end,
            state = function(id)
                local on = Included(id)
                return on, Missing(id), on and not Missing(id)
            end,
            add = function(id, before)
                if SWITCH[id] then Switch(id, true) end
                if id ~= "search" then
                    SetOff(id, false)
                    if before then Move(id, before) end
                end
            end,
            remove = function(id) if SWITCH[id] then Switch(id, false) else SetOff(id, true) end end,
            move = Move,
            movable = function(id) return id ~= "search" end,
        },
        render = function(box)
            local bar = T.CreatePreview(box, function() end)
            return {
                scale = function() return 1 end,
                update = function()
                    bar:Update()
                    bar:ClearAllPoints(); bar:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
                    local height, parts = bar:GetHeight(), {}
                    for _, item in ipairs(items) do
                        local spot = bar.spots[item[1]]
                        if spot then
                            parts[#parts + 1] = { key = "tool:" .. item[1], element = item[1], object = SWITCH[item[1]] and item[1] or nil,
                                title = Name(item[1]), x = spot.x, y = 2, w = spot.w, h = height - 4 }
                        end
                    end
                    table.sort(parts, function(a, b) return a.x < b.x end)
                    return bar:GetWidth(), height, parts
                end,
            }
        end,
    })
end)
