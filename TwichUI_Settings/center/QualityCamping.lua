-- Camping: a picture of the bar, a profession grid to choose what goes on it, and the sleeping bag bar.
-- The pictures are ordinary frames; nothing here uses an item, casts or moves a secure button.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components
local H = U.Quality

local function RGBA(hex)
    hex = tostring(hex or "")
    if #hex ~= 8 or not hex:match("^%x+$") then return 1, 1, 1, 1 end
    local function part(i) return tonumber(hex:sub(i, i + 1), 16) / 255 end
    return part(3), part(5), part(7), part(1)
end

local function ClassColor()
    local _, class = UnitClass("player")
    local color = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
    if color then return color.r, color.g, color.b end
end

-- What the chosen settings would put on a full bar (not what is in your bags).
local function SampleEntries()
    local CB, D = R.Camping, R.CampingData
    local out = {}
    if CB.Get("showFire") then out[#out + 1] = D.FIRES[#D.FIRES].item end
    for _, group in ipairs(D.GROUPS) do
        if CB.Get("grp_" .. group.key) then
            local chosen = {}
            for _, object in ipairs(group.objects) do
                if CB.Get("obj_" .. object.item) then chosen[#chosen + 1] = object.item end
            end
            if CB.Get("best") then chosen = { chosen[#chosen] } end
            for _, item in ipairs(chosen) do out[#out + 1] = item end
        end
    end
    if CB.Get("showBag") then out[#out + 1] = D.SLEEPING_BAG end
    return out
end

local function ItemIcon(item, fallback)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)
    if issecretvalue and issecretvalue(icon) then icon = nil end
    if not icon and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(item) end
    return icon or fallback or [[Interface\Icons\INV_Misc_QuestionMark]]
end

local function BarSample(parent, x, y, width, height)
    local CB = R.Camping
    local stage = U.Panel(parent, x, y, width, height, "worked_iron")
    local group = CreateFrame("Frame", nil, stage)
    group:SetPoint("CENTER")
    local buttons = {}
    local empty = U.Text(stage, "Nothing is chosen for the bar", "supporting", 0, height / 2 - 8, width)
    empty:SetJustifyH("CENTER")
    U.OnRefresh(parent, function()
        local entries = SampleEntries()
        local size, gap, per = CB.Get("size"), CB.Get("spacing"), math.max(1, CB.Get("perLine"))
        local vertical = CB.Get("layout") == "vertical"
        local lines = math.max(1, math.ceil(#entries / per))
        local along = math.max(1, math.min(#entries, per))
        local cols, rows = along, lines
        if vertical then cols, rows = lines, along end
        local gw, gh = cols * size + (cols - 1) * gap, rows * size + (rows - 1) * gap
        group:SetSize(gw, gh)
        group:SetScale(math.min(1, (width - 20) / gw, (height - 16) / gh))
        group:SetAlpha(CB.Get("buttonOpacity") / 100)
        empty:SetShown(#entries == 0)
        local edge, r, g, b = CB.Get("borderSize"), RGBA(CB.Get("borderColor"))
        if CB.Get("borderClass") then
            local cr, cg, cb = ClassColor()
            if cr then r, g, b = cr, cg, cb end
        end
        local alpha = CB.Get("borderOpacity") / 100
        local zoom = CB.Get("zoom") / 100
        for i, item in ipairs(entries) do
            local button = buttons[i]
            if not button then
                button = CreateFrame("Frame", nil, group)
                button.icon = button:CreateTexture(nil, "ARTWORK")
                button.rim = {}
                for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do button.rim[side] = button:CreateTexture(nil, "OVERLAY") end
                button.borders = {}
                buttons[i] = button
            end
            local column, row = (i - 1) % per, math.floor((i - 1) / per)
            if vertical then column, row = row, column end
            U.Place(button, group, column * (size + gap), row * (size + gap), size, size)
            local texture = CB.Get("borderTexture")
            local mode = R.Borders.Draw(button.borders, button, texture, edge, r, g, b, alpha)
            local inset = CB.EdgeInset(mode, texture, edge)
            for side, line in pairs(button.rim) do
                line:ClearAllPoints()
                line:SetColorTexture(r, g, b, alpha)
                line:SetShown(mode == "line" and edge > 0)
                local horizontal = side == "TOP" or side == "BOTTOM"
                line:SetPoint(horizontal and side .. "LEFT" or "TOP" .. side)
                line:SetPoint(horizontal and side .. "RIGHT" or "BOTTOM" .. side)
                if horizontal then line:SetHeight(math.max(edge, 1)) else line:SetWidth(math.max(edge, 1)) end
            end
            button.icon:ClearAllPoints()
            button.icon:SetPoint("TOPLEFT", inset, -inset)
            button.icon:SetPoint("BOTTOMRIGHT", -inset, inset)
            button.icon:SetTexture(ItemIcon(item))
            button.icon:SetTexCoord(zoom, 1 - zoom, zoom, 1 - zoom)
            button:Show()
        end
        for i = #entries + 1, #buttons do buttons[i]:Hide() end
    end)
end

-- One profession: its switch, and its camp objects as icons that toggle on and off.
local function ProfessionTile(w, parent, group, x, y, width, used)
    local look = R.CampingProfessions and R.CampingProfessions[group.key] or {}
    local tile = U.Panel(parent, x, y, width, 98)
    local icon = tile:CreateTexture(nil, "ARTWORK")
    U.Place(icon, tile, 10, 10, 24, 24)
    icon:SetTexture(look.icon)
    local field = "campingGroup_" .. group.key
    used[field] = true
    U.Field(tile, field, 42, 6, width - 52, { label = group.name })
    local count = #group.objects
    local step = math.min(48, math.floor((width - 20) / count))
    local CB = R.Camping
    for index, object in ipairs(group.objects) do
        local id = "campingObject_" .. object.item
        used[id] = true
        local button = CreateFrame("Button", nil, tile)
        U.Place(button, tile, 10 + (index - 1) * step, 48, step - 6, step - 6)
        local art = button:CreateTexture(nil, "ARTWORK")
        art:SetAllPoints()
        local mark = U.PreviewCue(button, w.ctx)
        button:SetScript("OnClick", function()
            local row = K.rowsById[id]
            if not S.reviewPrivacy and row and row:Enabled() then
                row:GetSetting():SetValue(not CB.Get("obj_" .. object.item))
                S.Refresh()
            end
        end)
        C.Tooltip(w.ctx, button, { title = ("%s · tier %d"):format(object.name, object.tier),
            text = function()
                local row = K.rowsById[id]
                if row and not row:Enabled() then return row:DisabledReason() end
                return CB.Get("obj_" .. object.item) and "On the bar. Click to leave it off." or "Left off. Click to include it."
            end })
        w.focus[id] = button
        U.OnRefresh(parent, function()
            local on = CB.Get("obj_" .. object.item) and CB.Get("grp_" .. group.key)
            art:SetTexture(ItemIcon(object.item, look.icon))
            art:SetDesaturated(not on); art:SetAlpha(on and 1 or .35)
            mark(on and true or false)
        end)
    end
end

S.Register("camping", function(w)
    w.hasWorkspace = true
    local CB, D = R.Camping, R.CampingData
    local used = {}
    local width = w.width
    local head = U.Panel(w, 0, 0, width, 196)
    U.Section(head, "Camping bar", 14, 10, 200)
    used.campingBar = true
    U.Field(head, "campingBar", width - 260, 6, 246, { label = "Show the bar" })
    BarSample(head, 14, 44, width - 28, 138)
    local note = U.Text(head, "Example with everything chosen", "caption", 220, 14, width - 500)
    note:SetMaxLines(1)

    local columns = width >= 1000 and 4 or 3
    local tw = math.floor((width - 10 * (columns - 1)) / columns)
    for index, group in ipairs(D.GROUPS) do
        ProfessionTile(w, w, group, ((index - 1) % columns) * (tw + 10), 208 + math.floor((index - 1) / columns) * 108, tw, used)
    end
    local top = 208 + math.ceil(#D.GROUPS / columns) * 108 + 6

    local cw = H.ColumnWidth(w, 3)
    local function Card(title, ids, column)
        local card = H.Card(w, w, title, cw, used)
        for _, id in ipairs(ids) do card.Add(id) end
        card.column = column
        return card
    end
    local contents = Card("Also on the bar", { "campingFire", "campingBag", "campingBest", "campingOnlyBags",
        "campingEat", "campingEatMode", "campingEatItem", "campingEatSit" }, 1)
    local when = Card("When it shows", { "campingHideParty", "campingHideRaid", "campingHidePvp", "campingHideResting",
        "campingHideCombat", "campingNearFire", "campingUnlock", "camping:bar-position" }, 2)
    local look = Card("Look", {}, 3)
    for _, id in ipairs(H.Rest("camping", used)) do look.Add(id) end
    local cards = { contents, when, look }
    U.OnRefresh(w, function() w:SetHeight(H.Columns(w, cards, top, 3) + 4) end)
end)

-- A still picture of the sleeping bag bar with the chosen size, colors, notches and words.
local function RestSample(w, parent, x, y, width, height)
    local CB, D = R.Camping, R.CampingData
    local stage = U.Panel(parent, x, y, width, height, "worked_iron")
    local bar = CreateFrame("Frame", nil, stage)
    bar:SetPoint("CENTER")
    local icon = bar:CreateTexture(nil, "ARTWORK")
    local track = CreateFrame("Frame", nil, bar)
    local back = track:CreateTexture(nil, "BACKGROUND")
    local fill = track:CreateTexture(nil, "ARTWORK")
    local notches, rim, borders = {}, {}, {}
    for i = 1, D.REST_STACKS - 1 do notches[i] = track:CreateTexture(nil, "OVERLAY", nil, 1) end
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do rim[side] = track:CreateTexture(nil, "OVERLAY") end
    local label = track:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local timer = track:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local fraction = .62
    U.OnRefresh(parent, function()
        local bw, bh = CB.Get("restWidth"), CB.Get("restHeight")
        local showIcon = CB.Get("restIcon")
        local left = showIcon and (bh + 3) or 0
        bar:SetSize(bw, bh)
        bar:SetScale(math.min(1, (width - 20) / bw, (height - 12) / bh))
        bar:SetAlpha(CB.Get("restOpacity") / 100)
        icon:SetShown(showIcon)
        U.Place(icon, bar, 0, 0, bh, bh)
        icon:SetTexture(ItemIcon(D.SLEEPING_BAG)); icon:SetTexCoord(.07, .93, .07, .93)
        local tw = math.max(1, bw - left)
        U.Place(track, bar, left, 0, tw, bh)
        back:SetAllPoints(); back:SetColorTexture(RGBA(CB.Get("restBack")))
        local edge, r, g, b = CB.Get("restBorderSize"), RGBA(CB.Get("restBorderColor"))
        if CB.Get("restBorderClass") then
            local cr, cg, cb = ClassColor()
            if cr then r, g, b = cr, cg, cb end
        end
        local alpha = CB.Get("restBorderOpacity") / 100
        local texture = CB.Get("restBorderTexture")
        local mode = R.Borders.Draw(borders, track, texture, edge, r, g, b, alpha)
        local inset = CB.EdgeInset(mode, texture, edge)
        for side, line in pairs(rim) do
            line:ClearAllPoints(); line:SetColorTexture(r, g, b, alpha); line:SetShown(mode == "line" and edge > 0)
            local horizontal = side == "TOP" or side == "BOTTOM"
            line:SetPoint(horizontal and side .. "LEFT" or "TOP" .. side)
            line:SetPoint(horizontal and side .. "RIGHT" or "BOTTOM" .. side)
            if horizontal then line:SetHeight(math.max(edge, 1)) else line:SetWidth(math.max(edge, 1)) end
        end
        local inner, ih = math.max(1, tw - inset * 2), math.max(1, bh - inset * 2)
        local status = R.MenuStyle and R.MenuStyle.StatusBars
        local path = status and status.Resolve(CB.Get("restTexture"))
        fill:SetTexture(path or [[Interface\Buttons\WHITE8X8]])
        fill:SetVertexColor(RGBA(CB.Get("restFill")))
        U.Place(fill, track, inset, inset, inner * fraction, ih)
        local nr, ng, nb, na = RGBA(CB.Get("restNotchColor"))
        local nw = CB.Get("restNotchWidth")
        for i, notch in ipairs(notches) do
            notch:SetColorTexture(nr, ng, nb, na)
            U.Place(notch, track, inset + inner * i / D.REST_STACKS - nw / 2, inset, nw, ih)
        end
        local fonts = R.MenuStyle and R.MenuStyle.Fonts
        local face = fonts and fonts.Resolve(CB.Get("restFont"), STANDARD_TEXT_FONT) or STANDARD_TEXT_FONT
        local flags = ({ outline = "OUTLINE", thick = "THICKOUTLINE" })[CB.Get("restOutline")] or ""
        label:SetFont(face, CB.Get("restTextSize"), flags); timer:SetFont(face, CB.Get("restTimerSize"), flags)
        label:SetTextColor(RGBA(CB.Get("restTextColor"))); timer:SetTextColor(RGBA(CB.Get("restTimerColor")))
        label:ClearAllPoints(); label:SetPoint("LEFT", track, "LEFT", inset + 5, 0)
        timer:ClearAllPoints(); timer:SetPoint("RIGHT", track, "RIGHT", -(inset + 5), 0)
        label:SetShown(CB.Get("restLabel")); label:SetText("+1% experience")
        local kind = CB.Get("restTimer")
        timer:SetShown(kind ~= "off")
        timer:SetText(kind == "elapsed" and "1:52" or kind == "next" and "0:08" or "1:08")
    end)
end

S.Register("campingRest", function(w)
    w.hasWorkspace = true
    local used = {}
    local width = w.width
    local head = U.Panel(w, 0, 0, width, 196)
    U.Section(head, "Sleeping bag bar", 14, 10, 220)
    used.campingRest = true
    U.Field(head, "campingRest", width - 260, 6, 246, { label = "Show in the bag" })
    U.Text(head, "Sample at about two minutes", "caption", 240, 14, width - 520)
    RestSample(w, head, 14, 44, width - 28, 138)
    local cw = H.ColumnWidth(w, 3)
    local function Card(title, ids, column)
        local card = H.Card(w, w, title, cw, used)
        for _, id in ipairs(ids) do card.Add(id) end
        card.column = column
        return card
    end
    local play = Card("Try and place", { "campingRest:sleeping-bag-bar-sample", "campingRest:move-the-sleeping-bag-bar",
        "campingRest:sleeping-bag-bar-position", "campingRestLinger" }, 1)
    for _, row in ipairs(K.pages.campingRest.rows) do
        if row.kind == "status" then play.Add(row.id) end
    end
    local shape = Card("Bar and notches", { "campingRestWidth", "campingRestHeight", "campingRestIcon", "campingRestSmooth",
        "campingRestTexture", "campingRestFill", "campingRestDone", "campingRestBack", "campingRestOpacity",
        "campingRestNotch", "campingRestNotchWidth" }, 2)
    local text = Card("Border and words", {}, 3)
    for _, id in ipairs(H.Rest("campingRest", used)) do text.Add(id) end
    local cards = { play, shape, text }
    U.OnRefresh(w, function() w:SetHeight(H.Columns(w, cards, 208, 3) + 4) end)
    H.OnHide(w, function() if R.CampingRest and R.CampingRest.StopMove then R.CampingRest.StopMove() end end)
end)
