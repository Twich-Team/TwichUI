-- One native color editor per explicit design context. Callers own their
-- settings transaction and may opt in to the account-wide color library.
local R = TwichUI
local D, C = R.DesignTheme, R.DesignComponents

local function Clamp(v)
    return math.max(0, math.min(1, v))
end

local function Byte(v)
    return math.floor(Clamp(v) * 255 + .5)
end

local function Color(r, g, b, a)
    return { Byte(r) / 255, Byte(g) / 255, Byte(b) / 255, Byte(a == nil and 1 or a) / 255 }
end

-- Keep caller-owned values exact when opening, restoring or explicitly selecting a
-- saved color. The pointer controls snap their edited channels to displayed RGBA bytes.
local function ExactColor(r, g, b, a)
    return { Clamp(r), Clamp(g), Clamp(b), Clamp(a == nil and 1 or a) }
end

local function Hex(color, alpha)
    local text = ("#%02X%02X%02X"):format(Byte(color[1]), Byte(color[2]), Byte(color[3]))
    return alpha and text .. ("%02X"):format(Byte(color[4])) or text
end

local function Parse(text, alpha)
    if type(text) ~= "string" then return end
    local value = text:match("^#?(%x%x%x%x%x%x)$") or text:match("^#?(%x%x%x%x%x%x%x%x)$")
    if not value then return end
    return ExactColor(tonumber(value:sub(1, 2), 16) / 255, tonumber(value:sub(3, 4), 16) / 255,
        tonumber(value:sub(5, 6), 16) / 255, #value == 8 and tonumber(value:sub(7, 8), 16) / 255 or alpha)
end

local function Equal(a, b)
    return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4]
end

local function ToHSV(color, lastHue)
    local r, g, b = unpack(color)
    local hi, lo = math.max(r, g, b), math.min(r, g, b)
    local delta, h = hi - lo, lastHue or 0
    if delta > 0 then
        if hi == r then h = ((g - b) / delta) % 6
        elseif hi == g then h = (b - r) / delta + 2
        else h = (r - g) / delta + 4 end
        h = h / 6
    end
    return h, hi == 0 and 0 or delta / hi, hi
end

local function HSV(h, s, v)
    local sector = (h % 1) * 6
    local i, f = math.floor(sector), sector % 1
    local p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
    if i == 0 then return v, t, p end
    if i == 1 then return q, v, p end
    if i == 2 then return p, v, t end
    if i == 3 then return p, q, v end
    if i == 4 then return t, p, v end
    return v, p, q
end

local palette = {
    { "background", "Charcoal background" }, { "surface", "Surface" }, { "elevatedSurface", "Elevated surface" },
    { "warmSurface", "Warm surface" }, { "agedBrass", "Aged brass" }, { "antiqueGold", "Antique gold" },
    { "moonlitSlate", "Moonlit slate" }, { "warmIvory", "Warm ivory" }, { "mutedSilver", "Muted silver" },
    { "ironDivider", "Iron divider" },
}
local MAX_FAVORITES, MAX_RECENT = 24, 8

local function Library(ctx)
    if not ctx.colorLibrary then ctx.colorLibrary = { favorites = {}, recent = {} } end
    return ctx.colorLibrary
end

local accountLibrary, accountRoot, accountStored
local function AccountRoot()
    if type(TwichUIDB) ~= "table" or (R.Persist and R.Persist.IsHeld and R.Persist.IsHeld("TwichUIDB")) then return end
    local saved = TwichUIDB.colorLibrary
    if saved ~= nil and (type(saved) ~= "table" or saved.v ~= 1) then return end
    return TwichUIDB, saved
end

local function ReadColors(list, limit)
    local result = {}
    if type(list) ~= "table" then return result end
    for i = 1, limit do
        local entry = list[i]
        local color = type(entry) == "table" and entry.color
        local valid = type(color) == "table"
        if valid then
            for channel = 1, 4 do
                local value = color[channel]
                if type(value) ~= "number" or value ~= value or value < 0 or value > 1 then valid = false; break end
            end
        end
        if valid then
            local name = type(entry.name) == "string" and entry.name:sub(1, 24) or nil
            result[#result + 1] = { color = ExactColor(unpack(color, 1, 4)), name = name }
        end
    end
    return result
end

-- This is personal picker history, outside the profile groups. Read only
-- bounded, plain color data and leave unknown or held saves untouched.
-- Merely opening the picker does not write a SavedVariables record.
function C.UseAccountColorLibrary(ctx)
    if ctx.colorPicker then return false end
    local root, saved = AccountRoot()
    if not accountLibrary or accountRoot ~= root or accountStored ~= saved then
        accountRoot, accountStored = root, saved
        accountLibrary = {
            favorites = ReadColors(saved and saved.favorites, MAX_FAVORITES),
            recent = ReadColors(saved and saved.recent, MAX_RECENT),
        }
    end
    ctx.colorLibrary = accountLibrary
    return true
end

local function SaveLibrary(library)
    if library ~= accountLibrary then return end
    local root, saved = AccountRoot()
    if not root or root ~= accountRoot or saved ~= accountStored then return end
    local record = { v = 1, favorites = ReadColors(library.favorites, MAX_FAVORITES),
        recent = ReadColors(library.recent, MAX_RECENT) }
    root.colorLibrary = record
    accountStored = record
end

local function Find(list, value)
    for i, entry in ipairs(list) do
        if Equal(entry.color, value) then return i end
    end
end

local function PaletteName(ctx, color)
    for _, token in ipairs(palette) do
        local r, g, b = ctx:Color(token[1])
        if Byte(r) == Byte(color[1]) and Byte(g) == Byte(color[2]) and Byte(b) == Byte(color[3]) then
            return token[2]
        end
    end
end

local function SavedName(ctx, library, color)
    local index = Find(library.favorites, color)
    return index and library.favorites[index].name or PaletteName(ctx, color)
end

local function Recent(library, value)
    local list = library.recent
    local old = Find(list, value)
    if old then table.remove(list, old) end
    table.insert(list, 1, { color = value })
    if #list > MAX_RECENT then table.remove(list) end
end

local function Text(ctx, frame, role, label, x, y, color)
    local text = C.Text(ctx, frame, role, label, color)
    text:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
    return text
end

local function Rect(parent, layer, sub, color)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetAllPoints(); t:SetColorTexture(unpack(color))
    return t
end

local function Checker(ctx, parent)
    local key = "Controls/color_checker"
    local texture = C.Art(ctx, parent, key, "ARTWORK", 0)
    texture:SetAllPoints()
    -- Explicit UV repeat periods keep square checks even in a very wide opacity bar.
    -- Forever accepts repeat wrap modes for addon textures (used by tiled materials).
    local ok, accepted = pcall(texture.SetTexture, texture, D.Asset(key), "REPEAT", "REPEAT", "NEAREST")
    if not ok or accepted == false then texture:SetTexture(D.Asset(key), "REPEAT", "REPEAT") end
    local function Layout()
        local ppu = D.PixelsPerUnit(parent)
        local check = ppu > 0 and math.max(1 / ppu, D.SnapLength(6, ppu)) or 6
        local period = check * 2
        texture:SetTexCoord(0, math.max(0, parent:GetWidth()) / period, 0, math.max(0, parent:GetHeight()) / period)
    end
    parent:HookScript("OnSizeChanged", Layout); parent:HookScript("OnShow", Layout); Layout()
    return texture
end

local function Swatch(ctx, parent, width, height, selectColor)
    local frame = C.Frame(ctx, selectColor and "Button" or "Frame", parent)
    frame:SetSize(width, height)
    local edge = C.Fill(ctx, frame, "frameAccent", .65)
    local inner = C.Frame(ctx, "Frame", frame)
    inner:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2); inner:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    Checker(ctx, inner)
    local paint = Rect(inner, "ARTWORK", 1, { 1, 1, 1, 1 })
    -- The marker belongs to the same frame as the color fill. A parent's overlay
    -- draws below a child frame and was hidden by opaque swatches on the client.
    local markerBase = inner:CreateTexture(nil, "OVERLAY", nil, 1)
    markerBase:SetSize(20, 18); markerBase:SetPoint("RIGHT", inner, "RIGHT", -1, 0); markerBase:SetColorTexture(.07, .08, .09, .96); markerBase:Hide()
    local marker = C.Art(ctx, inner, "Controls/checkmark", "OVERLAY", 2)
    marker:SetSize(16, 16); marker:SetPoint("CENTER", markerBase); marker:Hide()
    local last, chosen, over
    local function PaintEdge()
        local r, g, b = ctx:Color(chosen and "accentText" or over and "focus" or "frameAccent")
        edge:SetColorTexture(r, g, b, (chosen or over) and 1 or .65)
    end
    local function Paint(value, selected)
        if not Equal(last, value) then paint:SetColorTexture(unpack(value)); last = value end
        if chosen ~= (selected == true) then
            chosen = selected == true; marker:SetShown(chosen); markerBase:SetShown(chosen)
        end
        PaintEdge()
    end
    frame.Paint = Paint
    if selectColor then
        frame:SetScript("OnClick", selectColor)
        frame:SetScript("OnEnter", function() over = true; PaintEdge() end)
        frame:SetScript("OnLeave", function() over = false; PaintEdge() end)
        frame:HookScript("OnHide", function() over = false; PaintEdge() end)
    end
    ctx:Bind(frame, PaintEdge)
    return frame
end

local function Pointer(frame, onValue)
    frame:EnableMouse(true)
    local lastX, lastY
    local function Move()
        if not GetCursorPosition then return end
        local x, y = GetCursorPosition()
        local scale, left, bottom = frame:GetEffectiveScale(), frame:GetLeft(), frame:GetBottom()
        if not left or not bottom or scale <= 0 or frame:GetWidth() <= 0 or frame:GetHeight() <= 0 then return end
        x, y = Clamp((x / scale - left) / frame:GetWidth()), Clamp((y / scale - bottom) / frame:GetHeight())
        if x ~= lastX or y ~= lastY then lastX, lastY = x, y; onValue(x, y) end
    end
    local function Stop() frame:SetScript("OnUpdate", nil) end
    frame:SetScript("OnMouseDown", function(_, key)
        if key ~= "LeftButton" then return end
        lastX, lastY = nil, nil
        Move()
        frame:SetScript("OnUpdate", function()
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then Stop(); return end
            Move()
        end)
    end)
    frame:SetScript("OnMouseUp", function(_, key) if key == "LeftButton" then Move(); Stop() end end)
    frame:HookScript("OnHide", Stop)
    return Stop
end

local function Build(ctx, host)
    local popup = C.Floating(ctx, host)
    popup:SetClampedToScreen(true); popup:EnableMouse(true)
    popup:Hide(); ctx.popups[#ctx.popups + 1] = popup
    popup.designKeepOnPeerOpen = true
    popup:SetMovable(true)
    if popup.SetDontSavePosition then popup:SetDontSavePosition(true) end
    local titleBar = C.Frame(ctx, "Frame", popup)
    titleBar:SetPoint("TOPLEFT", popup, "TOPLEFT", 12, -4); titleBar:SetPoint("BOTTOMRIGHT", popup, "TOPRIGHT", -44, -34)
    titleBar:EnableMouse(true); titleBar:RegisterForDrag("LeftButton")
    Text(ctx, titleBar, "sectionTitle", "Color picker", 0, 3)
    local reposition = C.IconButton(ctx, popup, 27, "reset", nil, function() popup:ResetPosition() end)
    reposition:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -10, -5)
    local scroll, body = C.Scroll(ctx, popup)
    scroll:SetPoint("TOPLEFT", popup, "TOPLEFT", 12, -39); scroll:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -34, 81)
    body:SetHeight(321)
    local library = Library(ctx)
    local session, hue, saturation, value, syncing = nil, 0, 0, 0, false
    local invalid, fields = {}, {}
    local Paint, close, stage, Layout, Fit, PlaceBeside
    local collection, expanded = "TwichUI", false
    local remembered, placement, dragging
    local function Label(text, x, y) return Text(ctx, body, "supporting", text, x, y, "supportText") end
    local function Place(frame, x, y) frame:SetPoint("TOPLEFT", body, "TOPLEFT", x, -y); return frame end
    local function Region(w, h, x, y)
        local edge = C.Frame(ctx, "Frame", body); edge:SetSize(w + 2, h + 2); Place(edge, x, y); C.Fill(ctx, edge, "frameAccent", .7)
        local area = C.Frame(ctx, "Frame", edge); area:SetSize(w, h); area:SetPoint("CENTER"); return area
    end

    local sv = Region(190, 105, 0, 0)
    local base = Rect(sv, "ARTWORK", 0, { 1, 0, 0, 1 })
    -- In the native captures a gradient set on a colored texture multiplied the
    -- endpoints by the texture color, and on a transparent texture the black
    -- value overlay vanished. Independent straight-alpha masks give the exact
    -- HSV blend: ((1-s) * white + s * hue) * v, with no native gradient dependency.
    local saturationMask = C.Art(ctx, sv, "Controls/color_white_ramp", "ARTWORK", 1)
    saturationMask:SetAllPoints(); saturationMask:SetBlendMode("BLEND")
    local valueMask = C.Art(ctx, sv, "Controls/color_black_ramp", "ARTWORK", 2)
    valueMask:SetAllPoints(); valueMask:SetBlendMode("BLEND")
    local cursor = C.Frame(ctx, "Frame", sv); cursor:SetSize(13, 13)
    local function CursorEdge(point, opposite, horizontal)
        for i = 1, 2 do
            local edge = cursor:CreateTexture(nil, "OVERLAY", nil, i)
            if i == 1 then edge:SetColorTexture(.07, .08, .09, 1) else edge:SetColorTexture(1, .94, .8, 1) end
            edge:SetPoint(point); edge:SetPoint(opposite)
            if horizontal then edge:SetHeight(i == 1 and 3 or 1) else edge:SetWidth(i == 1 and 3 or 1) end
        end
    end
    CursorEdge("TOPLEFT", "TOPRIGHT", true); CursorEdge("BOTTOMLEFT", "BOTTOMRIGHT", true)
    CursorEdge("TOPLEFT", "BOTTOMLEFT", false); CursorEdge("TOPRIGHT", "BOTTOMRIGHT", false)
    local hueBar = Region(17, 105, 200, 0)
    local spectrum = C.Art(ctx, hueBar, "Controls/color_hue", "ARTWORK"); spectrum:SetAllPoints()
    local hueShadow = hueBar:CreateTexture(nil, "OVERLAY", nil, 0); hueShadow:SetColorTexture(.07, .08, .09, 1); hueShadow:SetSize(23, 5)
    local hueLine = hueBar:CreateTexture(nil, "OVERLAY", nil, 1); hueLine:SetColorTexture(1, .94, .8, 1); hueLine:SetSize(23, 2); hueLine:SetPoint("CENTER", hueShadow)
    local stopSV = Pointer(sv, function(x, y) if session then popup:SetHSV(hue, x, y) end end)
    local stopHue = Pointer(hueBar, function(_, y) if session then popup:SetHSV(1 - y, saturation, value) end end)

    local currentLabel = Text(ctx, body, "controlLabel", "Current", 225, 0)
    local previousLabel = Text(ctx, body, "controlLabel", "Previous", 225, 52)
    local current = Place(Swatch(ctx, body, 105, 27), 225, 19)
    local previous = Place(Swatch(ctx, body, 105, 27), 225, 71)
    current:EnableMouse(true); previous:EnableMouse(true)
    C.Tooltip(ctx, current, { title = "Current color", text = function() return session and Hex(session.current, true) end, width = 180 })
    C.Tooltip(ctx, previous, { title = "Previous color", text = function() return session and Hex(session.original, true) end, width = 180 })
    local hexLabel = Text(ctx, body, "controlLabel", "Hex", 0, 117)
    local function Invalid(key, isInvalid)
        invalid[key] = isInvalid and true or nil
    end
    local hex = Place(C.Input(ctx, body, 172, "", function(text, valid, user)
        if syncing or not session or not user then return end
        Invalid("hex", not valid)
        if valid then stage(Parse(text, session.current[4]), "hex") else Paint("hex") end
    end, function(text) return Parse(text, 1) ~= nil end), 35, 111)
    fields.hex = hex; hex:SetMaxLetters(9)
    local channelNames = { "R", "G", "B", "A" }
    for i, name in ipairs(channelNames) do
        local x = (i - 1) * 83
        local caption = Text(ctx, body, "controlLabel", name, x, 152)
        local field = Place(C.Input(ctx, body, 58, "", function(text, valid, user)
            if syncing or not session or not user then return end
            Invalid(name, not valid)
            if valid then
                local v = { unpack(session.current) }; v[i] = tonumber(text) / 255; stage(v, name)
            else Paint(name) end
        end, function(text)
            local n = tonumber(text)
            return text:match("^%d%d?%d?$") ~= nil and n and n >= 0 and n <= 255
        end), x + 14, 146)
        field:SetMaxLetters(3); fields[name] = field
        field.caption = caption
    end
    local disclosure = Place(C.Button(ctx, body, "RGBA", 108, "secondary", function() popup:SetExpanded(not expanded) end), 224, 111)
    local disclosureMark = C.Art(ctx, disclosure, "Controls/dropdown_chevron", "OVERLAY")
    disclosureMark:SetSize(14, 10); disclosureMark:SetPoint("RIGHT", -7, 0)
    disclosure.text:ClearAllPoints(); disclosure.text:SetPoint("LEFT", 8, 0); disclosure.text:SetPoint("RIGHT", -22, 0)

    local opacityLabel = Text(ctx, body, "controlLabel", "Opacity", 0, 151)
    local opacity = Region(212, 16, 70, 150); Checker(ctx, opacity)
    local opacityColor = C.Art(ctx, opacity, "Controls/color_white_ramp", "ARTWORK", 1)
    opacityColor:SetAllPoints(); opacityColor:SetTexCoord(1, 0, 0, 1); opacityColor:SetBlendMode("BLEND")
    local thumb = C.Art(ctx, opacity, "Controls/slider_thumb", "OVERLAY", 2); thumb:SetSize(22, 22)
    local opacityText = Label("100%", 291, 150)
    local stopOpacity = Pointer(opacity, function(x) if session then popup:SetOpacity(x) end end)
    opacity:EnableMouseWheel(true)
    opacity:SetScript("OnMouseWheel", function(_, delta) if session then popup:SetOpacity(session.current[4] + delta / 100) end end)

    local tabs = Place(C.Tabs(ctx, body, 332, {
        { label = "TwichUI", value = "TwichUI" }, { label = "Favorites", value = "Favorites" }, { label = "Recent", value = "Recent" },
    }, collection, function(tab) popup:SetCollection(tab) end), 0, 180)
    local collectionScroll, collectionBody = C.Scroll(ctx, body)
    Place(collectionScroll, 0, 217); collectionScroll:SetSize(310, 62); collectionBody:SetHeight(62)
    local function DismissSwatchTooltip()
        local tooltip = ctx.activeTooltip
        if tooltip and tooltip.designFloatingOwner == popup then tooltip:Hide() end
    end
    collectionScroll:HookScript("OnVerticalScroll", DismissSwatchTooltip)
    local empty = Label("", 1, 225)
    local tokenRows = {}
    for i, token in ipairs(palette) do
        local swatch = Swatch(ctx, collectionBody, 56, 27, function() popup:SelectPalette(token[1]) end)
        C.Tooltip(ctx, swatch, { title = token[2], text = function() return Hex({ ctx:Color(token[1]) }) end, width = 180 })
        tokenRows[i] = { swatch = swatch, token = token }
    end
    local favoriteRows = {}
    local function FavoriteRow(i)
        if favoriteRows[i] then return favoriteRows[i] end
        local row = C.Frame(ctx, "Frame", collectionBody); row:SetSize(69, 27)
        local swatch = Swatch(ctx, row, 43, 27, function() popup:SelectFavorite(i) end); swatch:SetPoint("TOPLEFT")
        local remove = C.Button(ctx, row, "×", 23, "secondary", function() popup:RemoveFavorite(i) end, 27); remove:SetPoint("LEFT", swatch, "RIGHT", 2, 0)
        remove.text:ClearAllPoints(); remove.text:SetPoint("LEFT", 2, 0); remove.text:SetPoint("RIGHT", -2, 0); remove.text:SetJustifyH("CENTER")
        local function FavoriteHex() local entry = library.favorites[i]; return entry and Hex(entry.color, true) end
        C.Tooltip(ctx, swatch, { title = function() local entry = library.favorites[i]; return entry and (entry.name or PaletteName(ctx, entry.color) or "Favorite color") end, text = FavoriteHex, width = 200 })
        C.Tooltip(ctx, remove, { title = "Remove favorite", text = FavoriteHex, width = 180 })
        row.swatch = swatch; favoriteRows[i] = row; return row
    end
    local recentRows = {}
    for i = 1, MAX_RECENT do
        local row = Swatch(ctx, collectionBody, 56, 27, function() popup:SelectRecent(i) end)
        C.Tooltip(ctx, row, {
            title = function()
                local entry = library.recent[i]; return entry and (SavedName(ctx, library, entry.color) or "Recent color")
            end,
            text = function() local entry = library.recent[i]; return entry and Hex(entry.color, true) end,
            width = 200,
        })
        recentRows[i] = row
    end
    local message = Label("", 0, 279); message:SetWordWrap(false)
    local nameInput = C.Input(ctx, popup, 180, ""); nameInput:SetMaxLetters(24)
    nameInput:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 12, 44)
    local nameHint = C.Text(ctx, nameInput, "supporting", "Name (optional)", "supportText"); nameHint:SetPoint("LEFT", 10, 0)
    nameInput:HookScript("OnTextChanged", function(self) nameHint:SetShown(self:GetText() == "") end)
    local save = C.Button(ctx, popup, "Save Favorite", 141, "primary", function() popup:SaveFavorite(nameInput:GetText()) end)
    save:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -12, 44)
    C.Tooltip(ctx, save, { title = "Save Favorite", text = "Save the exact current RGBA color for reuse.", width = 220 })

    local reset = C.Button(ctx, popup, "Reset color", 104, "secondary", function() popup:Reset() end); reset:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 12, 8)
    local apply = C.Button(ctx, popup, "Apply", 93, "primary", function() popup:AcceptColor() end); apply:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -12, 8)
    local cancel = C.Button(ctx, popup, "Cancel", 93, "secondary", function() popup:Cancel() end); cancel:SetPoint("RIGHT", apply, "LEFT", -8, 0)

    local layoutWidth, favoriteColumns, recentColumns, paletteColumns = 332, 4, 5, 5
    local gridStep, gridHeight = 31, 62
    local function Move(frame, x, y)
        frame:ClearAllPoints(); Place(frame, x, y)
    end
    local function PlaceRegion(region, x, y, width, height)
        local edge = region:GetParent()
        Move(edge, x, y); edge:SetSize(width + 2, height + 2); region:SetSize(width, height)
    end
    local function GridItem(frame, i, cols, cell)
        frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", collectionBody, "TOPLEFT", ((i - 1) % cols) * (cell + 5), -math.floor((i - 1) / cols) * gridStep)
        frame:SetWidth(cell)
    end
    local function LayoutGrid()
        local width = layoutWidth - D.Tokens.geometry.scrollbarWidth - D.Tokens.geometry.scrollbarGap
        width = math.max(100, width)
        paletteColumns = math.min(5, math.max(2, math.floor((width + 5) / 54)))
        recentColumns = paletteColumns
        favoriteColumns = math.min(4, math.max(2, math.floor((width + 5) / 72)))
        local cell = math.floor((width - (paletteColumns - 1) * 5) / paletteColumns)
        for i, row in ipairs(tokenRows) do GridItem(row.swatch, i, paletteColumns, cell) end
        for i, row in ipairs(recentRows) do GridItem(row, i, recentColumns, cell) end
        local favoriteCell = math.floor((width - (favoriteColumns - 1) * 5) / favoriteColumns)
        for i, row in ipairs(favoriteRows) do
            GridItem(row, i, favoriteColumns, favoriteCell); row.swatch:SetWidth(favoriteCell - 25)
        end
        local count = collection == "TwichUI" and #tokenRows or collection == "Favorites" and #library.favorites or #library.recent
        local columns = collection == "Favorites" and favoriteColumns or paletteColumns
        collectionBody:SetHeight(math.max(gridHeight, math.ceil(count / columns) * gridStep))
        collectionScroll:SetVerticalScroll(math.min(collectionScroll:GetVerticalScroll(), collectionScroll:GetVerticalScrollRange()))
    end

    Layout = function(width)
        layoutWidth = width
        local squareWidth, squareHeight = math.max(100, width - 140), 105
        PlaceRegion(sv, 0, 0, squareWidth, squareHeight)
        PlaceRegion(hueBar, squareWidth + 8, 0, 17, squareHeight)
        local x = squareWidth + 34
        local rightWidth = width - x
        Move(currentLabel, x, 0); Move(previousLabel, x, 52)
        Move(current, x, 19); current:SetWidth(rightWidth)
        Move(previous, x, 71); previous:SetWidth(rightWidth)
        Move(hexLabel, 0, 115); Move(hex, 35, 109); hex:SetWidth(width - 145)
        Move(disclosure, width - 101, 109); disclosure:SetWidth(101)
        disclosureMark:SetTexCoord(0, 1, expanded and 1 or 0, expanded and 0 or 1)
        disclosure:SetSelected(expanded)
        local channelCell = math.floor((width - 9) / 4)
        for i, key in ipairs(channelNames) do
            local channelX = (i - 1) * (channelCell + 3)
            Move(fields[key].caption, channelX, 150)
            Move(fields[key], channelX + 14, 143); fields[key]:SetWidth(channelCell - 14)
            local shown = expanded and (key ~= "A" or session and session.alpha)
            fields[key]:SetShown(shown); fields[key].caption:SetShown(shown)
        end
        local extra = expanded and 31 or 0
        local opacityY = 147 + extra
        Move(opacityLabel, 0, opacityY + 1)
        PlaceRegion(opacity, 70, opacityY, math.max(70, width - 120), 16)
        Move(opacityText, width - 40, opacityY)
        local tabY = 174 + extra
        if session and not session.alpha then tabY = tabY - 26 end
        Move(tabs, 0, tabY); tabs:SetWidth(width)
        local gridY = tabY + tabs:GetHeight() + 5
        Move(collectionScroll, 0, gridY)
        collectionScroll:SetSize(width - D.Tokens.geometry.scrollbarWidth - D.Tokens.geometry.scrollbarGap, gridHeight)
        Move(empty, 2, gridY + 10)
        Move(message, 0, gridY + gridHeight + 2); message:SetWidth(width)
        body:SetHeight(gridY + gridHeight + 21)
        LayoutGrid()
    end

    local function ScreenSize()
        local ratio = UIParent:GetEffectiveScale() / popup:GetEffectiveScale()
        return UIParent:GetWidth() * ratio, UIParent:GetHeight() * ratio
    end
    Fit = function()
        local screenWidth, screenHeight = ScreenSize()
        local width = math.max(1, math.min(380, screenWidth - 16))
        popup:SetWidth(width)
        Layout(math.max(205, width - 46))
        local height = math.min(expanded and 448 or 440, body:GetHeight() + 124)
        popup:SetHeight(math.max(1, math.min(height, screenHeight - 16)))
        local rowWidth = math.max(1, width - 24)
        local saveWidth = math.min(141, math.floor(rowWidth * .46))
        save:SetWidth(math.max(1, saveWidth)); nameInput:SetWidth(math.max(1, rowWidth - saveWidth - 6))
        local buttonWidth = math.max(1, math.min(93, math.floor((width - 42) / 3)))
        reset:SetWidth(math.min(104, buttonWidth + 11)); cancel:SetWidth(buttonWidth); apply:SetWidth(buttonWidth)
    end

    -- Store positions only in the scratch picker instance, never in a WoW or
    -- character profile. All placement paths share this same safe-area clamp.
    local function Position(left, bottom, remember, label)
        local w, h = ScreenSize()
        local maxLeft = math.max(8, w - popup:GetWidth() - 8)
        local maxBottom = math.max(8, h - popup:GetHeight() - 8)
        left, bottom = math.max(8, math.min(maxLeft, left)), math.max(8, math.min(maxBottom, bottom))
        popup:ClearAllPoints(); popup:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
        placement = label
        if remember then remembered = { left, bottom } end
        return left, bottom
    end
    local function SessionAnchor()
        local anchor = session and session.anchor
        if type(anchor) == "function" then anchor = anchor() end
        if anchor and anchor:IsVisible() then return anchor end
        return session and session.owner
    end
    PlaceBeside = function(anchor, side, remember)
        local w, h = ScreenSize()
        local gap = 12
        if anchor then
            local left, right, top, bottom = anchor:GetLeft(), anchor:GetRight(), anchor:GetTop(), anchor:GetBottom()
            if left and right and top and bottom then
                local ratio = anchor:GetEffectiveScale() / popup:GetEffectiveScale()
                left, right, top, bottom = left * ratio, right * ratio, top * ratio, bottom * ratio
                local spaceLeft, spaceRight = left - gap - 8, w - right - gap - 8
                if side ~= "left" and side ~= "right" then
                    side = spaceRight >= popup:GetWidth() and "right" or spaceLeft >= popup:GetWidth() and "left" or (spaceRight > spaceLeft and "right" or "left")
                end
                local x = side == "right" and right + gap or left - popup:GetWidth() - gap
                return Position(x, top - popup:GetHeight(), remember, side)
            end
        end
        return Position((w - popup:GetWidth()) / 2, (h - popup:GetHeight()) / 2, remember, "center")
    end
    function popup:SetPosition(left, bottom)
        if type(left) ~= "number" or type(bottom) ~= "number" or left ~= left or bottom ~= bottom then return false end
        return Position(left, bottom, true, "moved")
    end
    function popup:MoveBeside(anchor, side)
        if not session then return false end
        return PlaceBeside(anchor or SessionAnchor(), side, true)
    end
    function popup:ResetPosition()
        remembered = nil
        if session then return PlaceBeside(SessionAnchor()) end
    end
    function popup:ClearReviewLayout()
        collection, expanded, remembered = "TwichUI", false, nil
    end
    local function Reposition()
        if remembered then Position(remembered[1], remembered[2], true, "remembered")
        else PlaceBeside(SessionAnchor()) end
    end
    function popup:SetExpanded(on)
        if not session then return false end
        on = on == true
        if expanded == on then return true end
        local top, left = popup:GetTop(), popup:GetLeft()
        expanded = on; Fit()
        if remembered and top and left then Position(left, top - popup:GetHeight(), true, "remembered") else Reposition() end
        Paint()
        return true
    end

    local function SwitchCollection(tab)
        if collection ~= tab then
            DismissSwatchTooltip()
            collection = tab; tabs:SetValue(tab); collectionScroll:SetVerticalScroll(0); LayoutGrid()
        end
    end
    function popup:SetCollection(tab)
        if not session or (tab ~= "TwichUI" and tab ~= "Favorites" and tab ~= "Recent") then return false end
        SwitchCollection(tab); Paint(); return true
    end
    C.Tooltip(ctx, reposition, { title = "Reset position", text = "Place the picker beside the active control or preview.", width = 220 })
    titleBar:SetScript("OnDragStart", function()
        if not (InCombatLockdown and InCombatLockdown()) then
            if ctx.activeTooltip then ctx.activeTooltip:Hide() end
            dragging = true; popup:StartMoving()
        end
    end)
    local function StopDrag()
        if not dragging then return end
        dragging = nil; popup:StopMovingOrSizing()
        local left, bottom = popup:GetLeft(), popup:GetBottom()
        if popup.SetUserPlaced then popup:SetUserPlaced(false) end
        if type(left) == "number" and type(bottom) == "number" then Position(left, bottom, true, "moved") end
    end
    titleBar:SetScript("OnDragStop", StopDrag)

    local function SelectedLabel(color)
        if collection == "TwichUI" then
            local name = PaletteName(ctx, color)
            if name then return name .. "  " .. Hex(color, session.alpha) end
        elseif collection == "Favorites" then
            local index = Find(library.favorites, color)
            if index then return (library.favorites[index].name or PaletteName(ctx, color) or "Favorite") .. "  " .. Hex(color, true) end
        else
            if Find(library.recent, color) then return (SavedName(ctx, library, color) or "Recent") .. "  " .. Hex(color, true) end
        end
        return "Current  " .. Hex(color, session.alpha)
    end
    local laidOutFavorites = 0
    local function PaintCollections()
        local currentColor = session.current
        for _, row in ipairs(tokenRows) do
            row.swatch:SetShown(collection == "TwichUI")
            if collection == "TwichUI" then
                local r, g, b = ctx:Color(row.token[1])
                row.swatch.Paint(Color(r, g, b, 1), Byte(r) == Byte(currentColor[1]) and Byte(g) == Byte(currentColor[2]) and Byte(b) == Byte(currentColor[3]))
            end
        end
        if collection == "Favorites" then
            for i, entry in ipairs(library.favorites) do
                local row = FavoriteRow(i); row:Show(); row.swatch.Paint(entry.color, Equal(entry.color, currentColor))
            end
        end
        for i, row in ipairs(favoriteRows) do row:SetShown(collection == "Favorites" and i <= #library.favorites) end
        for i, row in ipairs(recentRows) do
            local entry = library.recent[i]
            row:SetShown(collection == "Recent" and entry ~= nil)
            if collection == "Recent" and entry then row.Paint(entry.color, Equal(entry.color, currentColor)) end
        end
        local isEmpty = collection == "Favorites" and #library.favorites == 0 or collection == "Recent" and #library.recent == 0
        empty:SetShown(isEmpty)
        empty:SetText(collection == "Favorites" and "No favorites yet. Save a color below." or "Applied colors appear here.")
        if laidOutFavorites ~= #favoriteRows then laidOutFavorites = #favoriteRows; LayoutGrid() end
    end

    Paint = function(source)
        if not session then return end
        syncing = true
        for key in pairs(invalid) do if key ~= source then invalid[key] = nil end end
        local color = session.current
        current.Paint(color); previous.Paint(session.original)
        local r, g, b = HSV(hue, 1, 1)
        base:SetColorTexture(r, g, b, 1)
        cursor:ClearAllPoints(); cursor:SetPoint("CENTER", sv, "BOTTOMLEFT", saturation * sv:GetWidth(), value * sv:GetHeight())
        hueShadow:ClearAllPoints(); hueShadow:SetPoint("CENTER", hueBar, "TOP", 0, -hue * hueBar:GetHeight())
        local hexValue = Hex(color, session.alpha)
        if source ~= "hex" and hex:GetText() ~= hexValue then hex:SetText(hexValue) end
        for i, key in ipairs(channelNames) do
            local channelValue = tostring(Byte(color[i]))
            if source ~= key and fields[key]:GetText() ~= channelValue then fields[key]:SetText(channelValue) end
        end
        opacity:GetParent():SetShown(session.alpha); opacityLabel:SetShown(session.alpha); opacityText:SetShown(session.alpha)
        opacityColor:SetVertexColor(color[1], color[2], color[3], 1)
        opacityText:SetText(("%d%%"):format(math.floor(color[4] * 100 + .5)))
        thumb:ClearAllPoints(); thumb:SetPoint("CENTER", opacity, "LEFT", color[4] * opacity:GetWidth(), 0)
        PaintCollections()
        local hasError = next(invalid) ~= nil
        message:SetText(hasError and "Check the color value before applying." or (session.notice or SelectedLabel(color)))
        message:SetTextColor(ctx:Color(hasError and "error" or "supportText"))
        apply:SetEnabled(not hasError); save:SetEnabled(not hasError)
        syncing = false
    end

    stage = function(nextColor, source, keepHSV)
        if not session or not nextColor then return false end
        local r, g, b, a = unpack(nextColor)
        local color = ExactColor(r, g, b, session.alpha and a or session.original[4])
        local changed = not Equal(session.current, color)
        session.current, session.notice = color, nil
        if not keepHSV then hue, saturation, value = ToHSV(color, hue) end
        if not source then invalid = {} end
        Paint(source)
        if changed and session.preview then session.preview(unpack(color)) end
        return true
    end

    function popup:SetRGBA(r, g, b, a)
        if not session or type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" or (a ~= nil and type(a) ~= "number") then return false end
        if r ~= r or g ~= g or b ~= b or (a and a ~= a) then return false end
        return stage(ExactColor(r, g, b, a == nil and session.current[4] or a))
    end
    function popup:SetHex(text)
        if not session then return false end
        local parsed = Parse(text, session.current[4]); if not parsed then return false end
        return stage(parsed)
    end
    function popup:SetHSV(h, s, v)
        if not session or type(h) ~= "number" or type(s) ~= "number" or type(v) ~= "number" or h ~= h or s ~= s or v ~= v then return false end
        hue, saturation, value = Clamp(h), Clamp(s), Clamp(v)
        local r, g, b = HSV(hue, saturation, value)
        local nextColor = Color(r, g, b, 1); nextColor[4] = session.current[4]
        -- Re-read HSV from the snapped channels; retain the requested hue where
        -- chroma is zero. The visible marker now follows the actual RGB value.
        return stage(nextColor)
    end
    function popup:SetOpacity(a)
        if not session or not session.alpha or type(a) ~= "number" or a ~= a then return false end
        local r, g, b = unpack(session.current)
        return stage(ExactColor(r, g, b, Byte(a) / 255), nil, true)
    end
    function popup:SelectPalette(key)
        if not session then return false end
        for _, token in ipairs(palette) do
            if token[1] == key then
                local r, g, b = ctx:Color(key)
                SwitchCollection("TwichUI")
                return stage(ExactColor(r, g, b, session.current[4]))
            end
        end
        return false
    end
    function popup:SaveFavorite(name)
        if not session or next(invalid) then return false end
        DismissSwatchTooltip()
        local index = Find(library.favorites, session.current)
        if type(name) == "string" then name = name:match("^%s*(.-)%s*$"):sub(1, 24) else name = nil end
        if name == "" then name = nil end
        if index then
            if name then library.favorites[index].name = name end
        elseif #library.favorites < MAX_FAVORITES then
            library.favorites[#library.favorites + 1] = { color = session.current, name = name }; index = #library.favorites
        else
            session.notice = "Favorites full. Remove an entry."; Paint(); return false
        end
        SwitchCollection("Favorites"); session.notice = "Favorite saved. Apply when ready."; Paint()
        SaveLibrary(library)
        collectionScroll:SetVerticalScroll(math.min(collectionScroll:GetVerticalScrollRange(), math.floor((index - 1) / favoriteColumns) * gridStep))
        return index
    end
    function popup:SelectFavorite(index)
        local entry = library.favorites[index]; if not session or not entry then return false end
        SwitchCollection("Favorites"); return stage(entry.color)
    end
    function popup:RemoveFavorite(index)
        if not session or not library.favorites[index] then return false end
        DismissSwatchTooltip()
        table.remove(library.favorites, index); SaveLibrary(library); SwitchCollection("Favorites"); LayoutGrid(); Paint(); return true
    end
    function popup:SelectRecent(index)
        local entry = library.recent[index]; if not session or not entry then return false end
        SwitchCollection("Recent"); return stage(entry.color)
    end
    function popup:Reset() return session and stage(session.default) or false end

    close = function(commit)
        local edit = session; if not edit then return false end
        session = nil; invalid = {}
        popup:Hide()
        if commit then
            Recent(library, edit.current); SaveLibrary(library)
            if edit.owner._CommitColor then edit.owner:_CommitColor(edit.current) end
            if edit.commit then edit.commit(unpack(edit.current)) end
        elseif not Equal(edit.current, edit.original) and edit.preview then edit.preview(unpack(edit.original)) end
        if edit.onClose then edit.onClose(commit) end
        return true
    end
    function popup:AcceptColor()
        if next(invalid) then return false end
        return close(true)
    end
    function popup:Cancel() return close(false) end
    function popup:Owns(owner) return session and session.owner == owner or false end
    function popup:ReviewDetails()
        local selected = session and session.current
        return { open = session ~= nil, current = selected and Hex(selected, true) or "", previous = session and Hex(session.original, true) or "",
            opacity = selected and selected[4] or 0, hue = hue, saturation = saturation, value = value, invalid = next(invalid) ~= nil,
            favorites = #library.favorites, recent = #library.recent, favoriteMatch = Find(library.favorites, selected) or 0,
            recentMatch = Find(library.recent, selected) or 0, visible = popup:IsVisible(),
            rgbaBytes = selected and ("%d,%d,%d,%d"):format(Byte(selected[1]), Byte(selected[2]), Byte(selected[3]), Byte(selected[4])) or "",
            saturationMask = saturationMask:GetTexture(), valueMask = valueMask:GetTexture(), hueSpectrum = spectrum:GetTexture(),
            checker = D.Asset("Controls/color_checker"), svWidth = sv:GetWidth(), svHeight = sv:GetHeight(),
            markerX = saturation * sv:GetWidth(), markerY = value * sv:GetHeight(), favoriteColumns = favoriteColumns, recentColumns = recentColumns,
            collection = collection, expanded = expanded, placement = placement or "", remembered = remembered ~= nil,
            savePinned = save:GetParent() == popup and nameInput:GetParent() == popup,
            positionLeft = remembered and remembered[1] or nil, positionBottom = remembered and remembered[2] or nil,
            popupWidth = popup:GetWidth(), popupHeight = popup:GetHeight(), popupLeft = popup:GetLeft(), popupBottom = popup:GetBottom() }
    end
    function popup:Begin(owner, opts, color)
        if session then close(false) end
        local default = opts.default or color
        local defaultColor = ExactColor(default[1], default[2], default[3], default[4] == nil and color[4] or default[4])
        session = { owner = owner, original = color, current = color, default = defaultColor, alpha = opts.alpha ~= false,
            preview = opts.preview, commit = opts.commit, anchor = opts.previewAnchor, onClose = opts.onClose }
        invalid = {}; hue, saturation, value = ToHSV(color)
        syncing = true; nameInput:SetText(""); syncing = false
        tabs:SetValue(collection); Fit(); Reposition()
        C.OpenFloating(ctx, popup, owner, "popup"); scroll:SetVerticalScroll(0); collectionScroll:SetVerticalScroll(0); ctx:Refresh(popup); Paint()
        return popup
    end
    for _, field in pairs(fields) do
        field:SetScript("OnEscapePressed", function(self) self:ClearFocus(); popup:Cancel() end)
        field:HookScript("OnEnterPressed", function() if not next(invalid) then Paint() end end)
    end
    nameInput:SetScript("OnEscapePressed", function(self) self:ClearFocus(); popup:Cancel() end)
    popup:SetScript("OnShow", function(self)
        self:RegisterEvent("DISPLAY_SIZE_CHANGED"); self:RegisterEvent("UI_SCALE_CHANGED"); self:EnableKeyboard(true)
        if self.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(true) end
    end)
    popup:SetScript("OnKeyDown", function(self, key)
        if not C.IsTopFloating(ctx, self) then return end
        local escape = key == "ESCAPE"
        if self.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(not escape) end
        if escape then self:Cancel() end
    end)
    popup:SetScript("OnEvent", function(self)
        if session then StopDrag(); Fit(); Reposition(); Paint() end
    end)
    popup:SetScript("OnHide", function(self)
        self:UnregisterEvent("DISPLAY_SIZE_CHANGED"); self:UnregisterEvent("UI_SCALE_CHANGED"); self:EnableKeyboard(false)
        StopDrag()
        stopSV(); stopHue(); stopOpacity()
        for _, field in pairs(fields) do field:ClearFocus() end; nameInput:ClearFocus()
        if session then close(false) end
    end)
    return popup
end

-- The same popup can be opened from an existing swatch without constructing
-- a second trigger or renderer. The caller owns preview, commit and cancel.
function C.OpenColorPicker(ctx, owner, options, value)
    options = options or {}
    local host = owner:GetParent() or owner
    while host:GetParent() and host:GetParent() ~= UIParent do host = host:GetParent() end
    if not ctx.colorPicker then ctx.colorPicker = Build(ctx, host) end
    local color = ExactColor(unpack(value or options.value or { 1, 1, 1, 1 }))
    return ctx.colorPicker:Begin(owner, options, color)
end

-- The trigger owns only its committed value. All popup motion and edits are scratch-local;
-- callers receive live preview separately from their explicit Apply transaction.
function C.ColorPicker(ctx, parent, width, options)
    options = options or {}
    local initial = ExactColor(unpack(options.value or { 1, 1, 1, 1 }))
    local value = initial
    local trigger = C.Button(ctx, parent, Hex(value, options.alpha ~= false), width, "dropdown", function(self)
        if ctx.colorPicker and ctx.colorPicker:Owns(self) then ctx.colorPicker:Cancel() else self:Open() end
    end)
    trigger.text:ClearAllPoints(); trigger.text:SetPoint("LEFT", 46, 0); trigger.text:SetPoint("RIGHT", -28, 0); trigger.text:SetJustifyH("LEFT")
    local sample = Swatch(ctx, trigger, 30, 20); sample:SetPoint("LEFT", 8, 0); sample.Paint(value)
    local chevron = C.Art(ctx, trigger, "Controls/dropdown_chevron", "OVERLAY"); chevron:SetSize(14, 10); chevron:SetPoint("RIGHT", -8, 0)
    function trigger:_CommitColor(color)
        value = color; self:SetLabel(Hex(value, options.alpha ~= false)); sample.Paint(value)
    end
    function trigger:GetValue() return unpack(value) end
    function trigger:SetValue(r, g, b, a)
        if ctx.colorPicker and ctx.colorPicker:Owns(self) then ctx.colorPicker:Cancel() end
        self:_CommitColor(ExactColor(r, g, b, a == nil and value[4] or a))
    end
    function trigger:Open()
        return C.OpenColorPicker(ctx, self, options, value)
    end
    function trigger:Picker() return ctx.colorPicker end
    function trigger:ResetReview()
        if ctx.colorPicker then ctx.colorPicker:Cancel(); ctx.colorPicker:ClearReviewLayout() end
        local library = Library(ctx)
        if library ~= accountLibrary then library.favorites, library.recent = {}, {} end
        self:_CommitColor(initial)
        if options.preview then options.preview(unpack(initial)) end
    end
    function trigger:ReviewDetails()
        local library = Library(ctx)
        local detail = ctx.colorPicker and ctx.colorPicker:ReviewDetails() or {}
        detail.committed, detail.favorites, detail.recent = Hex(value, true), #library.favorites, #library.recent
        return detail
    end
    local function Dismiss() if ctx.colorPicker and ctx.colorPicker:Owns(trigger) then ctx.colorPicker:Cancel() end end
    trigger:HookScript("OnHide", Dismiss)
    trigger:HookScript("OnDisable", Dismiss)
    return trigger
end
