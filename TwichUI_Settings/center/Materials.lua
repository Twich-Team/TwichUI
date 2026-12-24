-- The Settings Center's own materials: smooth rounded surfaces with a soft lift. Only the window itself has a grain. The window's theme
-- context sends the shared button, field and selection slices here, so every control in this window shares them;
-- gameplay frames keep the core art. Surfaces come from tools/make_center_materials.py.
local R = TwichUI
local S = R.SettingsCenter
local ROOT = [[Interface\AddOns\TwichUI_Settings\media\center\]]
local CUT, CORNER, OUTSET = 24 / 128, 12, 4   -- the art's corner cut, and its size and shadow margin in units
local U_CUTS = { 0, CUT, 1 - CUT, 1 }
local BAKED = { file = ROOT, u = U_CUTS, v = U_CUTS, corner = CORNER, outset = OUTSET }
-- The chosen state and the primary button are the pictures the design gallery draws (muted slate, gold-brown), cut as
-- nine-slices from its 256x64 art, so the window and the gallery cannot drift apart.
local function Gallery(key)
    return { file = R.DesignTheme.Asset(key), u = { 0, 16 / 256, 240 / 256, 1 }, v = { 0, 16 / 64, 48 / 64, 1 },
        corner = 8, outset = 0 }
end
local SHARED = { selected = Gallery("Controls/nav_selected"), primary = Gallery("Controls/button_primary") }
local KINDS = {
    ["Controls/button_neutral"] = "button", ["Controls/button_primary"] = "primary",
    ["Controls/nav_selected"] = "selected", ["Controls/text_field"] = "field",
    ["Controls/text_field_compact"] = "field",
}
local function Kind(key)
    if not key then return end
    if KINDS[key] then return KINDS[key] end
    local base, state = key:match("^(Controls/text_field.-)_(%a+)$")
    if base and KINDS[base] then
        return (state == "hover" or state == "focus" or state == "invalid") and ("field_" .. state) or "field"
    end
end

--- The fine grain over the window, tiled at its own size so wide areas never smear it.
function S.Grain(parent, ix, iy, layer, sub)
    local grain = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 1)
    grain:SetTexture(ROOT .. "grain", "REPEAT", "REPEAT")
    grain:SetPoint("TOPLEFT", ix, -iy); grain:SetPoint("BOTTOMRIGHT", -ix, iy)
    -- one texel to one screen pixel at any interface scale: stretched grain reads as blotches
    local function Fit()
        local _, screen = GetPhysicalScreenSize()
        local k = (parent:GetEffectiveScale() or 1) * (screen or 768) / 768 / 256
        local w, h = (parent:GetWidth() or 0) - 2 * ix, (parent:GetHeight() or 0) - 2 * iy
        if w > 0 and h > 0 then grain:SetTexCoord(0, w * k, 0, h * k) end
    end
    parent:HookScript("OnSizeChanged", Fit); parent:HookScript("OnShow", Fit); Fit()
    -- the simulator cannot repeat a texture, so its renders go without grain
    if S.noGrain then grain:Hide() end
    return grain
end

--- A nine-slice surface over `parent`; corners keep their size at any width or height. Numbered entries are the
--- textures, so code that walks a three-slice keeps working. inset = { x, y } pulls the shape inside the frame.
function S.Surface(parent, kind, layer, sub, inset)
    local s = {}
    local ix, iy = inset and inset[1] or 0, inset and inset[2] or 0
    for i = 1, 9 do s[i] = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0) end
    local function Shape(name)
        local art = SHARED[name] or BAKED
        local corner, outset, u, v = art.corner, art.outset, art.u, art.v
        local atX = { ix - outset, ix - outset + corner, -(ix - outset + corner), -(ix - outset) }
        local atY = { iy - outset, iy - outset + corner, -(iy - outset + corner), -(iy - outset) }
        for y = 1, 3 do for x = 1, 3 do
            local t = s[(y - 1) * 3 + x]
            t:SetTexture(art == BAKED and ROOT .. name or art.file)
            t:SetTexCoord(u[x], u[x + 1], v[y], v[y + 1])
            t:ClearAllPoints()
            local function Point(point, px, py)
                t:SetPoint(point, parent, (py <= 2 and "TOP" or "BOTTOM") .. (px <= 2 and "LEFT" or "RIGHT"), atX[px], -atY[py])
            end
            Point("TOPLEFT", x, y); Point("BOTTOMRIGHT", x + 1, y + 1)
        end end
    end
    Shape(kind)
    local shown, current = true, kind
    function s:SetKind(nextKind)
        if nextKind == current then return end
        current = nextKind
        Shape(nextKind)
    end
    function s:SetArt(key) self:SetKind(Kind(key) or current) end
    function s:SetShown(on)
        shown = on == true
        for _, t in ipairs(self) do t:SetShown(shown) end
    end
    function s:IsShown() return shown end
    function s:SetHeight() end
    function s:Color(r, g, b, a)
        for _, t in ipairs(self) do t:SetVertexColor(r, g, b, a or 1) end
    end
    function s:Tint(brightness, alpha, tint)
        local r, g, b = brightness, brightness, brightness
        if tint then r, g, b = r * tint[1], g * tint[2], b * tint[3] end
        self:Color(r, g, b, alpha)
    end
    function s:SetAlpha(a)
        for _, t in ipairs(self) do t:SetAlpha(a) end
    end
    function s:Rim() end
    return s
end

-- The client draws SetColorTexture's dark colors far lighter than their values (#101214 arrives near #47), so the
-- window's dark fills come from files. A color the player has changed is left to the core.
local INK = {
    windowBackground = "#141618", panelBackground = "#1c1e20", overlayBackground = "#252729",
    inputBackground = "#101214", selectionBackground = "#293b46", hoverBackground = "#282b2e",
}
function S.Fill(ctx, texture, role, alpha)
    local hex = INK[role]
    if not hex or tostring(ctx:Hex(role)):lower() ~= hex then return false end
    texture:SetTexture(ROOT .. "ink_" .. role)
    texture:SetVertexColor(1, 1, 1, alpha)
    return true
end

--- A fall into the dark laid over artwork. from = "bottom", "top" or "left" names the dark edge.
function S.Shade(texture, from, alpha)
    texture:SetTexture(ROOT .. "shade")
    if from == "left" then texture:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
    elseif from == "top" then texture:SetTexCoord(0, 1, 1, 0)
    else texture:SetTexCoord(0, 1, 0, 1) end
    texture:SetVertexColor(1, 1, 1, alpha)
end

--- Handed to the window's theme context: the core slice factories call it first.
function S.Reskin(_, parent, key, layer, sub)
    local kind = Kind(key)
    if kind then return S.Surface(parent, kind, layer, sub) end
end
