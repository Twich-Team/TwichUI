-- Food and drink workspace. All samples are ordinary, non-secure frames.
local R = TwichUI
local S = R.SettingsCenter
local U = S.Components
local FOOD = [[Interface\Icons\INV_Misc_Food_11]]
local DRINK = [[Interface\Icons\INV_Drink_18]]
local layouts = { { "horizontal", "Side by side" }, { "vertical", "Stacked" } }

local function Field(parent, key, x, y, width, label)
    local _, height = U.Field(parent, "foodDrink" .. key, x, y, width, { compact = true, stacked = key == "BorderTexture", label = label })
    return y + (height or 34) + 4
end

-- An isolated rendering of the actual button appearance. No inventory or secure actions are used.
local function Sample(parent, x, y, width, height, onSelect)
    local holder = CreateFrame("Frame", nil, parent)
    U.Place(holder, parent, x, y, width, height)
    local group = CreateFrame("Frame", nil, holder)
    group:SetPoint("CENTER")
    local food, drink, hits = nil, nil, {}
    local function Hit(frame, key)
        if not onSelect then return end
        local hit = CreateFrame("Button", nil, frame, "BackdropTemplate")
        hit:SetFrameLevel(frame:GetFrameLevel() + 8)
        hit:SetPoint("TOPLEFT", -3, 3)
        hit:SetPoint("BOTTOMRIGHT", 3, -3)
        hit.paintSelected=U.PreviewCue(hit,R.QuietForged.Context(parent))
        hit:SetScript("OnClick", function() onSelect(key) end)
        hits[key] = hit
    end
    return function(layout, selected, all, zoom)
        local FD = R.FoodDrink
        local showFood = all or R:Enabled("foodDrinkFood")
        local showDrink = all or R:Enabled("foodDrinkDrink")
        local count = (showFood and 1 or 0) + (showDrink and 1 or 0)
        local size, gap = FD.Get("size"), FD.Get("spacing")
        local vertical = layout == "vertical"
        local fw, fh = FD.FootprintFor(math.max(1, count), size, gap, vertical)
        group:SetSize(fw, fh)
        group:SetScale(math.min(zoom or 1, width / fw, height / fh))
        if not food then food = FD.DrawSample(group, nil, FOOD, 12); Hit(food, "food") end
        if not drink then drink = FD.DrawSample(group, nil, DRINK, 8); Hit(drink, "drink") end
        FD.DrawSample(group, food, FOOD, 12)
        FD.DrawSample(group, drink, DRINK, 8)
        food:SetShown(showFood)
        drink:SetShown(showDrink)
        food:ClearAllPoints()
        food:SetPoint("TOPLEFT", group, "TOPLEFT")
        drink:ClearAllPoints()
        if not showFood then drink:SetPoint("TOPLEFT", group, "TOPLEFT")
        elseif vertical then drink:SetPoint("TOPLEFT", food, "BOTTOMLEFT", 0, -gap)
        else drink:SetPoint("TOPLEFT", food, "TOPRIGHT", gap, 0) end
        group:SetAlpha(FD.Get("buttonOpacity") / 100)
        for key, hit in pairs(hits) do hit.paintSelected(key == selected) end
        return count
    end
end

S.Register("food", function(w)
    w.hasWorkspace = true -- every row has a place below
    local FD = R.FoodDrink
    local width = w.width
    local right = math.floor(width * .35)
    local left = width - right - 12
    local C = R.DesignComponents
    local preview = U.Panel(w, 0, 0, left, 268)
    U.Section(preview, "Button preview", 14, 12, left - 28)
    local selected, inspectorTitle, selectedField = "food", nil, {}
    local selectors = {}
    local actualSize, zoomButton = false, nil
    local function Select(key)
        selected = key
        if inspectorTitle then inspectorTitle:SetText(key == "food" and "Food button" or "Drink button") end
        for k, f in pairs(selectedField) do f:SetShown(k == key) end
        for k, button in pairs(selectors) do button:SetSelected(k == key) end
        w:Refresh()
    end
    local canvas = U.Panel(preview, 12, 46, left - 24, 162, "charcoal_panel")
    local art = canvas:CreateTexture(nil, "ARTWORK")
    art:SetAllPoints(canvas)
    art:SetTexture([[Interface\AddOns\!!!TwichUI\media\reminders\preview-landscape.tga]])
    art:SetVertexColor(.27, .27, .27)
    local drawMain = Sample(canvas, 12, 7, left - 48, 140, Select)
    zoomButton = U.Button(preview, "Actual size", left - 124, 8, 110, function()
        actualSize = not actualSize
        zoomButton:SetLabel(actualSize and "Enlarge" or "Actual size")
        w:Refresh()
    end, "secondary", 28)
    selectors.food = U.Button(preview, "Food", 12, 222, 100, function() Select("food") end, nil, 32)
    selectors.drink = U.Button(preview, "Drink", 120, 222, 100, function() Select("drink") end, nil, 32)
    local caption = U.Text(preview, "Example consumables", "caption", 232, 230, left - 246)
    local inspector = U.Panel(w, left + 12, 0, right, 268)
    U.Field(inspector, "foodDrink", 14, 10, right - 28, { compact = true, label = "Enable Food and drink" })
    local divider = C.Fill(w.ctx, inspector, "separator", .85, "OVERLAY")
    U.Place(divider, inspector, 14, 51, right - 28, 1)
    U.Text(inspector, "Selected element", "caption", 14, 62, right - 28)
    inspectorTitle = U.Text(inspector, "Food button", "sectionTitle", 14, 80, right - 28)
    inspectorTitle:SetTextColor(w.ctx:Color("accentText"))
    for _, entry in ipairs({ { "food", "Food" }, { "drink", "Drink" } }) do
        local group = CreateFrame("Frame", nil, inspector)
        group:SetAllPoints(inspector)
        selectedField[entry[1]] = group
        Field(group, entry[2], 14, 111, right - 28, "Show button")
    end
    U.Section(inspector, "Both buttons", 14, 153, right - 28)
    local y = Field(inspector, "Size", 14, 182, right - 28, "Button size")
    Field(inspector, "ShowCount", 14, y, right - 28, "Show item count")

    local choices = {}
    U.Section(w, "Layout", 0, 281, left)
    local cardWidth = math.floor((left - 12) / 2)
    for i, entry in ipairs(layouts) do
        local x = (i - 1) * (cardWidth + 12)
        local tile = U.Tile(w, x, 311, cardWidth, 130, entry[2], "", nil, function()
            local row = R.SettingsKit.rowsById.foodDrinkLayout
            if row and row:Enabled() then row:GetSetting():SetValue(entry[1]); w:Refresh() end
        end, function() return FD.Get("layout") == entry[1] end)
        if tile then
            if i == 1 then w.focus.foodDrinkLayout = tile end
            choices[i] = Sample(tile, 12, 38, cardWidth - 24, 84, nil)
        end
    end
    local behavior = U.Panel(w, 0, 453, left, 244)
    U.Section(behavior, "Food selection", 12, 12, left - 24)
    local priority = U.Text(behavior, "", "body", 12, 40, left - 24)
    y = Field(behavior, "UseBuffFood", 12, 68, left - 24, "Use buff food")
    y = Field(behavior, "PreferConjured", 12, y, left - 24, "Prefer conjured food and water")
    local _, mageHeight = U.Field(behavior, "qolMageConjureFoodDrink", 12, y, left - 24, { compact = true, label = "Conjure when bags are empty" })
    local example = U.Text(behavior, "", "caption", 12, y + (mageHeight or 34) + 12, left - 24)
    -- where the buttons sit, under the choice of what they hold
    local py = y + (mageHeight or 34) + 58
    for _, entry in ipairs({ { "foodDrinkUnlock" }, { "food:position", "Button position" } }) do
        local _, h = U.Field(behavior, entry[1], 12, py, left - 24, { compact = true, label = entry[2] })
        if h and h > 0 then py = py + h + 4 end
    end
    behavior:SetHeight(py + 8)

    local appearance = U.Panel(w, left + 12, 281, right, 416)
    U.Section(appearance, "Appearance", 12, 12, right - 24)
    y = Field(appearance, "Spacing", 12, 40, right - 24, "Spacing")
    y = Field(appearance, "BorderTexture", 12, y, right - 24, "Border texture")
    y = Field(appearance, "BorderSize", 12, y, right - 24, "Border thickness")
    y = Field(appearance, "BorderClass", 12, y, right - 24, "Class-colored border")
    y = Field(appearance, "BorderColor", 12, y, right - 24, "Border color")
    y = Field(appearance, "BorderOpacity", 12, y, right - 24, "Border opacity")
    y = Field(appearance, "Zoom", 12, y, right - 24, "Icon zoom")
    y = Field(appearance, "ButtonOpacity", 12, y, right - 24, "Opacity")
    y = Field(appearance, "Mouseover", 12, y, right - 24, "Fade when away")
    y = Field(appearance, "IdleOpacity", 12, y, right - 24, "Faded opacity")
    appearance:SetHeight(y + 50)
    w.focus["food:appearance-2"] = U.Button(appearance, "Reset appearance", 12, y + 8, right - 24, function()
        FD.ResetLook()
        for _, row in ipairs(R.SettingsKit.pages.food.rows) do
            local setting = row:GetSetting()
            if setting then setting:NotifyUpdate() end
        end
        w:Refresh()
    end, nil, 32)
    w.focus["food:selection-priority"] = behavior
    w.selectRow = function(rowId)
        if rowId == "foodDrinkFood" then Select("food") elseif rowId == "foodDrinkDrink" then Select("drink") end
    end
    w.review = w.review or {}
    w.review.selectFood = function() Select("food") end
    w.review.selectDrink = function() Select("drink") end
    w.review.openTexture = function()
        local field = w.focus.foodDrinkBorderTexture
        if field and field.control:IsEnabled() and field.control.OpenMenu then
            local opened=field.control:OpenMenu(); return opened==true or (field.control.IsMenuOpen and field.control:IsMenuOpen())==true
        end
        return false
    end
    U.OnRefresh(w, function()
        local count = drawMain(FD.Get("layout"), selected, false, actualSize and 1 or 2.8)
        if count == 0 then caption:SetText("Both buttons hidden")
        elseif not R:Enabled("foodDrink") then caption:SetText("Example while feature is disabled")
        else caption:SetText("Example consumables") end
        for i, draw in ipairs(choices) do draw(layouts[i][1], nil, true, 1.6) end
        local buffs, conjured = FD.Get("useBuffFood"), FD.Get("preferConjured")
        priority:SetText(buffs and (conjured and "Buffs, then conjured" or "Buff food first") or (conjured and "Conjured items first" or "Best restoration"))
        local candidates = {
            { id = 1, amount = 1500, count = 10, label = "Plain food" },
            { id = 2, amount = 1000, count = 10, conjured = true, label = "Conjured food" },
        }
        if buffs then candidates[#candidates + 1] = { id = 3, amount = 900, count = 10, buff = true, label = "Buff food" } end
        local chosen = FD.Pick(candidates, conjured, buffs)
        example:SetText((buffs and "Example: plain 1500, conjured 1000, buff 900 health. " or "Example: plain 1500, conjured 1000 health. ") .. chosen.label .. " wins.")
    end)
    Select("food")
    w:SetHeight(math.max(281 + y + 50, 453 + behavior:GetHeight()) + 8)
end)
