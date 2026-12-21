-- TwichUI settings: the compact color picker (V2.5).
-- A small draggable picker: saturation/value square, hue bar, optional opacity bar, hex field, the current and the
-- previous color, the canonical TwichUI palette by name, favorites and recent colors. It plugs into the edit
-- protocol Widgets.lua already has (Wg.ColorPicker.Open): each color goes live through the setting's own path,
-- Cancel puts the first color back once, and a profile change or the window closing ends the edit.
--
--   CP.Logic        pure helpers (no frames): ParseHex, ToHex, HSVToRGB, RGBToHSV, Push, Remove
--   CP.Favorites() / CP.Recents()   copies of the saved lists (TwichUIDB.ui.colorPicker, bounded, account-wide)
--   CP.Palette      the canonical palette (docs/design-system/tokens.json) by semantic name
-- Colors are AARRGGBB text, as the settings save them; opacity is only offered when the owner asks for it.

local R = TwichUI
local Wg = R.SettingsWidgets
local pal = Wg.pal
local CP = { MAX_FAVORITES = 12, MAX_RECENTS = 10 }
R.SettingsColorPicker = CP

---------------------------------------------------------------------------
-- Pure logic
---------------------------------------------------------------------------
local L = {}
CP.Logic = L

local function Clamp(v, lo, hi) if v ~= v then return lo end return math.max(lo, math.min(hi, v)) end
local function Byte(v) return math.floor(Clamp(v, 0, 1) * 255 + 0.5) end

-- "#RGB", "RGB", "RRGGBB", "#RRGGBB" or "AARRGGBB" (any case) -> r, g, b, a (0..1), or nil
function L.ParseHex(text)
    if type(text) ~= "string" then return nil end
    local h = text:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^#", ""):gsub("^0[xX]", "")
    if h:find("%X") then return nil end
    if #h == 3 then h = h:gsub(".", function(ch) return ch .. ch end) end
    local a = 255
    if #h == 8 then a = tonumber(h:sub(1, 2), 16); h = h:sub(3) end
    if #h ~= 6 then return nil end
    return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, a / 255
end

function L.ToHex(r, g, b, a)
    return ("%02x%02x%02x%02x"):format(Byte(a or 1), Byte(r), Byte(g), Byte(b))
end

function L.HSVToRGB(h, s, v)
    h, s, v = Clamp(h, 0, 1), Clamp(s, 0, 1), Clamp(v, 0, 1)
    if s == 0 then return v, v, v end
    local i = math.floor(h * 6)
    local f = h * 6 - i
    local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    i = i % 6
    if i == 0 then return v, t, p elseif i == 1 then return q, v, p elseif i == 2 then return p, v, t
    elseif i == 3 then return p, q, v elseif i == 4 then return t, p, v end
    return v, p, q
end

function L.RGBToHSV(r, g, b)
    local max, min = math.max(r, g, b), math.min(r, g, b)
    local d = max - min
    local h = 0
    if d > 0 then
        if max == r then h = ((g - b) / d) % 6 elseif max == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
        h = h / 6
    end
    return h, max == 0 and 0 or d / max, max
end

-- A list of hex strings, newest first, no duplicates (compared without case), at most `max`. Returns a new list.
function L.Push(list, hex, max)
    local out, key = { hex }, hex:lower()
    for _, v in ipairs(list or {}) do
        if type(v) == "string" and v:lower() ~= key and #out < max then out[#out + 1] = v end
    end
    return out
end

function L.Remove(list, hex)
    local out, key = {}, hex:lower()
    for _, v in ipairs(list or {}) do if type(v) == "string" and v:lower() ~= key then out[#out + 1] = v end end
    return out
end

-- Palette: canonical tokens by name (docs/design-system/tokens.json), opaque.
CP.Palette = {
    { "Antique gold", "ffc3a16a" }, { "Aged brass", "ff8e7450" }, { "Warm ivory", "ffeae3d5" },
    { "Muted silver", "ffa4a39f" }, { "Moonlit slate", "ff293b46" }, { "Warm surface", "ff2b251e" },
    { "Elevated surface", "ff252729" }, { "Surface", "ff1c1e20" }, { "Background", "ff141618" },
    { "Iron divider", "ff343537" },
}

---------------------------------------------------------------------------
-- Saved favorites and recents (account-wide, bounded, one place)
---------------------------------------------------------------------------
local function Held() return R.Persist ~= nil and R.Persist.IsHeld("TwichUIDB") end

local function Store(create)
    if Held() or type(TwichUIDB) ~= "table" then return nil end
    if type(TwichUIDB.ui) ~= "table" then
        if not create then return nil end
        TwichUIDB.ui = {}
    end
    local s = TwichUIDB.ui.colorPicker
    if type(s) ~= "table" then
        if not create then return nil end
        s = { favorites = {}, recents = {} }
        TwichUIDB.ui.colorPicker = s
    end
    if type(s.favorites) ~= "table" then s.favorites = {} end
    if type(s.recents) ~= "table" then s.recents = {} end
    return s
end

local function Copy(list, max)
    local out = {}
    for _, v in ipairs(list or {}) do
        if type(v) == "string" and L.ParseHex(v) and #out < max then out[#out + 1] = v end
    end
    return out
end

function CP.Favorites() local s = Store(false); return Copy(s and s.favorites, CP.MAX_FAVORITES) end
function CP.Recents() local s = Store(false); return Copy(s and s.recents, CP.MAX_RECENTS) end
function CP.IsFavorite(hex)
    for _, v in ipairs(CP.Favorites()) do if v:lower() == hex:lower() then return true end end
    return false
end
function CP.ToggleFavorite(hex)
    local s = Store(true)
    if not s then return false end
    if CP.IsFavorite(hex) then s.favorites = L.Remove(s.favorites, hex)
    else s.favorites = L.Push(s.favorites, hex, CP.MAX_FAVORITES) end
    return true
end
-- A color the player confirmed (OK), not each step of a drag.
function CP.AddRecent(hex)
    local s = Store(true)
    if s then s.recents = L.Push(s.recents, hex, CP.MAX_RECENTS) end
end

---------------------------------------------------------------------------
-- The frame (built the first time it is opened, then reused)
---------------------------------------------------------------------------
local W, SV, BAR = 244, 150, 14
local frame, session

local function Sw(parent, size)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(size, size)
    Wg.Surface(b, pal.well, 1, pal.control, 0.9)
    b.fill = Wg.Solid(b, "ARTWORK", { 1, 1, 1 }, 1)
    b.fill:SetPoint("TOPLEFT", 2, -2); b.fill:SetPoint("BOTTOMRIGHT", -2, 2)
    return b
end

local function Paint(b, hex)
    local r, g, bl, a = L.ParseHex(hex)
    if r then b.fill:SetColorTexture(r, g, bl, 1) end
    b.hex = hex
    b:SetShown(r ~= nil)
end

local function Build()
    local f = CreateFrame("Frame", "TwichUISettingsColorPicker", UIParent, "BackdropTemplate")
    f:SetSize(W, 372)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true)
    Wg.Surface(f, pal.stone or pal.well, 0.98, pal.bronze or pal.bronzeLo, 1)
    f.title = Wg.Text(f, "body"); f.title:SetPoint("TOPLEFT", 12, -10); f.title:SetText("Choose a color")
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

    -- saturation / value square over the hue color
    f.sv = CreateFrame("Frame", nil, f); f.sv:SetSize(SV, SV); f.sv:SetPoint("TOPLEFT", 12, -34); f.sv:EnableMouse(true)
    f.svBase = Wg.Solid(f.sv, "BACKGROUND", { 1, 0, 0 }, 1); f.svBase:SetAllPoints()
    local white = f.sv:CreateTexture(nil, "ARTWORK"); white:SetAllPoints(); Wg.Fade(white, { 1, 1, 1 }, 1, 0, "HORIZONTAL")
    local black = f.sv:CreateTexture(nil, "OVERLAY"); black:SetAllPoints(); Wg.Fade(black, { 0, 0, 0 }, 0, 1, "VERTICAL")
    f.svDot = f.sv:CreateTexture(nil, "OVERLAY", nil, 2); f.svDot:SetSize(8, 8); f.svDot:SetColorTexture(1, 1, 1, 1)
    -- hue bar (six gradient steps) and opacity bar
    f.hue = CreateFrame("Frame", nil, f); f.hue:SetSize(BAR, SV); f.hue:SetPoint("TOPLEFT", f.sv, "TOPRIGHT", 10, 0); f.hue:EnableMouse(true)
    local stops = { { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 }, { 0, 1, 1 }, { 0, 0, 1 }, { 1, 0, 1 }, { 1, 0, 0 } }
    for i = 1, 6 do
        local t = f.hue:CreateTexture(nil, "ARTWORK")
        t:SetPoint("TOPLEFT", 0, -(i - 1) * SV / 6); t:SetPoint("TOPRIGHT", 0, -(i - 1) * SV / 6); t:SetHeight(SV / 6)
        local a, b = stops[i], stops[i + 1]
        t:SetColorTexture(1, 1, 1, 1)
        if t.SetGradient and CreateColor then
            if not pcall(t.SetGradient, t, "VERTICAL", CreateColor(b[1], b[2], b[3], 1), CreateColor(a[1], a[2], a[3], 1)) then t:SetColorTexture(a[1], a[2], a[3], 1) end
        else t:SetColorTexture(a[1], a[2], a[3], 1) end
    end
    f.hueMark = f.hue:CreateTexture(nil, "OVERLAY"); f.hueMark:SetSize(BAR + 4, 2); f.hueMark:SetColorTexture(1, 1, 1, 1)
    f.alpha = CreateFrame("Frame", nil, f); f.alpha:SetSize(BAR, SV); f.alpha:SetPoint("TOPLEFT", f.hue, "TOPRIGHT", 8, 0); f.alpha:EnableMouse(true)
    f.alphaFill = f.alpha:CreateTexture(nil, "ARTWORK"); f.alphaFill:SetAllPoints()
    f.alphaMark = f.alpha:CreateTexture(nil, "OVERLAY"); f.alphaMark:SetSize(BAR + 4, 2); f.alphaMark:SetColorTexture(1, 1, 1, 1)

    -- current / previous, hex
    f.cur = Sw(f, 22); f.cur:SetPoint("TOPLEFT", f.sv, "BOTTOMLEFT", 0, -10); f.cur:SetFrameLevel(f:GetFrameLevel() + 2)
    f.prev = Sw(f, 22); f.prev:SetPoint("LEFT", f.cur, "RIGHT", 4, 0)
    f.curLabel = Wg.Text(f, "meta"); f.curLabel:SetPoint("LEFT", f.prev, "RIGHT", 6, 0); f.curLabel:SetText("New / Previous")
    f.hexBox = Wg.EditBox(f, 86, 22); f.hexBox:SetPoint("TOPRIGHT", f.alpha, "BOTTOMRIGHT", 0, -10)
    f.hexBox:SetMaxLetters(9); f.hexBox:SetAutoFocus(false)
    f.star = Wg.Button(f, "Favorite", 60, nil, function() end); f.star:SetPoint("TOPRIGHT", f.hexBox, "BOTTOMRIGHT", 0, -4)

    -- named palette, favorites, recents: rows of small swatches
    f.rows = {}
    local function Row(key, label, y)
        local row = { cells = {} }
        row.label = Wg.Text(f, "meta"); row.label:SetPoint("TOPLEFT", 12, y); row.label:SetText(label)
        for i = 1, 12 do
            local b = Sw(f, 16); b:SetPoint("TOPLEFT", 12 + (i - 1) * 19, y - 14)
            b.row = key
            row.cells[i] = b
        end
        f.rows[key] = row
    end
    Row("palette", "TwichUI palette", -250); Row("favorites", "Favorites", -286); Row("recents", "Recent", -322)
    -- actions
    f.ok = Wg.Button(f, "Apply", 70, "primary", function() end); f.ok:SetPoint("BOTTOMRIGHT", -12, 8)
    f.cancel = Wg.Button(f, "Cancel", 70, nil, function() end); f.cancel:SetPoint("RIGHT", f.ok, "LEFT", -6, 0)
    f:SetHeight(372 + 24)
    f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "TwichUISettingsColorPicker") end   -- Esc cancels
    return f
end

local function SetColor(s, h, sat, v, a, fromHex)
    s.h, s.s, s.v, s.a = h, sat, v, a
    local r, g, b = L.HSVToRGB(h, sat, v)
    local f = s.f
    local hr, hg, hb = L.HSVToRGB(h, 1, 1)
    f.svBase:SetColorTexture(hr, hg, hb, 1)
    f.svDot:ClearAllPoints(); f.svDot:SetPoint("CENTER", f.sv, "BOTTOMLEFT", sat * SV, v * SV)
    f.hueMark:ClearAllPoints(); f.hueMark:SetPoint("CENTER", f.hue, "TOP", 0, -h * SV)
    f.alphaFill:SetColorTexture(r, g, b, 1)
    f.alphaMark:ClearAllPoints(); f.alphaMark:SetPoint("CENTER", f.alpha, "TOP", 0, -(1 - a) * SV)
    local hex = L.ToHex(r, g, b, s.allowAlpha and a or 1)
    s.hex = hex
    Paint(f.cur, hex)
    if not fromHex then f.hexBox:SetText(hex) end
    f.star:SetText(CP.IsFavorite(hex) and "Unfavorite" or "Favorite")
    s.push(hex)
end

local function Refill(s)
    local f = s.f
    local lists = { palette = {}, favorites = CP.Favorites(), recents = CP.Recents() }
    for i, p in ipairs(CP.Palette) do lists.palette[i] = p[2] end
    for key, row in pairs(f.rows) do
        for i, cell in ipairs(row.cells) do
            local hex = lists[key][i]
            if hex then Paint(cell, hex) else cell.hex = nil; cell:Hide() end
            cell:SetScript("OnClick", function(self)
                local r, g, b, a = L.ParseHex(self.hex)
                if r then local h, sat, v = L.RGBToHSV(r, g, b); SetColor(s, h, sat, v, s.allowAlpha and a or s.a) end
            end)
            if key == "palette" and CP.Palette[i] then
                cell:SetScript("OnEnter", function(self)
                    if R.Interact and R.Interact.ShowTip then R.Interact.ShowTip(self, CP.Palette[i][1], CP.Palette[i][2]:sub(3)) end
                end)
                cell:SetScript("OnLeave", function() if R.Interact and R.Interact.HideTip then R.Interact.HideTip() end end)
            end
        end
    end
end

local function Drag(region, onMove)
    region:SetScript("OnMouseDown", function(self)
        local function Move()
            local x, y = GetCursorPosition()
            local sc = self:GetEffectiveScale()
            local left, bottom, w, h = self:GetLeft(), self:GetBottom(), self:GetWidth(), self:GetHeight()
            if not left then return end
            onMove(Clamp((x / sc - left) / w, 0, 1), Clamp((y / sc - bottom) / h, 0, 1))
        end
        Move()
        self:SetScript("OnUpdate", Move)   -- only while the button is down
    end)
    region:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    region:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
end

-- The hook Wg.ColorPicker.Open uses: show the picker for edit e (already registered there). Returns the frame getter.
-- api = { preview(r, g, b, a), restore(), confirm() } supplied by Widgets.lua so the edit rules stay in one place.
function CP.Show(e, api, hex, allowAlpha, anchor)
    frame = frame or Build()
    local f = frame
    local r, g, b, a = L.ParseHex(hex)
    r, g, b, a = r or 1, g or 1, b or 1, a or 1
    local s = { f = f, allowAlpha = allowAlpha and true or false }
    session = s
    s.push = function(newHex)
        if s.opening then return end
        local nr, ng, nb, na = L.ParseHex(newHex)
        api.preview(nr, ng, nb, s.allowAlpha and na or nil)
    end
    s.opening = true
    local h, sat, v = L.RGBToHSV(r, g, b)
    Paint(f.prev, L.ToHex(r, g, b, a))
    f.alpha:SetShown(s.allowAlpha); f.alphaMark:SetShown(s.allowAlpha)
    SetColor(s, h, sat, v, s.allowAlpha and a or 1)
    s.opening = false
    Refill(s)
    Drag(f.sv, function(x, y) SetColor(s, s.h, x, y, s.a) end)
    Drag(f.hue, function(_, y) SetColor(s, 1 - y, s.s, s.v, s.a) end)
    Drag(f.alpha, function(_, y) SetColor(s, s.h, s.s, s.v, y) end)
    f.prev:SetScript("OnClick", function() SetColor(s, h, sat, v, s.allowAlpha and a or 1) end)
    f.hexBox:SetScript("OnEnterPressed", function(self)
        local hr, hg, hb, ha = L.ParseHex(self:GetText())
        if hr then local hh, hs, hv = L.RGBToHSV(hr, hg, hb); SetColor(s, hh, hs, hv, s.allowAlpha and ha or s.a) else self:SetText(s.hex) end
        self:ClearFocus()
    end)
    f.hexBox:SetScript("OnEscapePressed", function(self) self:SetText(s.hex); self:ClearFocus() end)
    f.star:SetScript("OnClick", function() CP.ToggleFavorite(s.hex); Refill(s); f.star:SetText(CP.IsFavorite(s.hex) and "Unfavorite" or "Favorite") end)
    f.ok:SetScript("OnClick", function() CP.AddRecent(s.hex); api.confirm(); f:Hide() end)
    f.cancel:SetScript("OnClick", function() api.restore(); f:Hide() end)
    f:SetScript("OnHide", function() if session == s then session = nil end; api.hidden() end)
    f:ClearAllPoints()
    if anchor and anchor.GetCenter then f:SetPoint("LEFT", anchor, "RIGHT", 24, 0) else f:SetPoint("CENTER") end
    f:Show()
    return f
end

function CP.Frame() return frame end
function CP.Shown() return frame ~= nil and frame:IsShown() end
