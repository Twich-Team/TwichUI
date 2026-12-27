-- Gameplay instrument surfaces and typography shared by the HUD and Design Studio.
local R = TwichUI
local D, C = R.DesignTheme, R.DesignComponents
local G = D.Tokens.geometry
local FRAME = "Gameplay/Databars/Frames/"
local GLYPH = "Gameplay/Databars/Glyphs/"

C.InstrumentStyle = {
    font = "bodyRegular", spacing = D.Tokens.spacing.xxs, padding = D.Tokens.spacing.sm, iconSize = G.iconSmall,
    alignment = "CENTER", border = "forged", opacity = 1,
}

local function Color(ctx, role)
    return { ctx:Color(role) }
end

-- The 256px material repeats every 128 physical pixels. Only the uniform
-- shade/lip profiles and the straight spans of the nine-slice rim stretch.
local TILE = 128
local cuts = { 0, 12/64, 52/64, 1 }
local rimSlice = { x = cuts, y = cuts }
local function Corner(host)
    local ppu = D.PixelsPerUnit(host)
    local height = host:GetHeight() * ppu
    local limit = math.floor(math.min(host:GetWidth() * ppu, height) / 2)
    return math.min(limit, math.max(6, math.min(9, math.floor(height * .24 + .5)))) / ppu
end

local function TintOf(texture)
    if texture and texture.GetVertexColor then
        local r, g, b = texture:GetVertexColor()
        if r and g and b then return ("%.2f,%.2f,%.2f"):format(r, g, b) end
    end
    return "unavailable"
end

function C.InstrumentSurface(ctx, host)
    local face = {}
    local kind, style, rim, rimKey, shade, lip, grain, wash
    local tileKey, u, v, inset, rimCorner
    local function Paint()
        local rail = kind == "rail"
        local framed = kind and kind ~= "bare"
        if not framed and not grain then return end
        local border = framed and style.border ~= "off"
        local material = framed and style.material ~= "off"
        if not grain then
            grain = host:CreateTexture(nil, "BACKGROUND", nil, 0)
            wash = host:CreateTexture(nil, "BACKGROUND", nil, 1)
        end
        local ppu = D.PixelsPerUnit(host)
        local corner = rail and 0 or Corner(host)
        -- At the chamfer the inner rectangle starts under opaque rim texels.
        inset = math.ceil(corner * ppu * .44) / ppu
        local width, height = host:GetWidth() - 2 * inset, host:GetHeight() - 2 * inset
        material = material and width > 0 and height > 0
        grain:SetShown(material)
        wash:SetShown(material and style.gradient ~= "off" and (not rail or style.gradient ~= nil))
        if material then
            local name = D.Materials[style.material] and style.material or "warm_charcoal_bronze"
            local key = "Materials/" .. name
            if tileKey ~= key then
                local accepted = grain:SetTexture(D.Asset(key), "REPEAT", "REPEAT")
                ctx.assets[key] = accepted == false and "rejected" or "assigned; visual check pending"
                -- REPEAT wraps explicit UVs. Forever's automatic tile flags
                -- replace them with logical size / source size on layout.
                tileKey = key
            end
            grain:ClearAllPoints()
            grain:SetPoint("TOPLEFT", host, "TOPLEFT", inset, -inset)
            grain:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -inset, inset)
            u, v = width * ppu / TILE, height * ppu / TILE
            grain:SetTexCoord(0, u, 0, v)
            grain:SetAlpha(style.opacity)
            if wash:IsShown() then
                wash:SetAllPoints(grain)
                local r,g,b = ctx:Color(style.gradient == "cool" and "focus" or "primaryActionBackground")
                local dr,dg,db = ctx:Color("inputBackground")
                if CreateColor and wash.SetGradient then
                    wash:SetColorTexture(1, 1, 1, 1)
                    wash:SetGradient("VERTICAL", CreateColor(dr,dg,db,.34 * style.opacity),
                        CreateColor(r,g,b,.46 * style.opacity))
                else wash:SetColorTexture(r,g,b,.12 * style.opacity) end
            end
        end
        local alpha = border and (style.border == "quiet" and .58 or 1) or 0
        if rail and not shade then
            shade = C.Art(ctx, host, FRAME .. "quiet_rail_shade", "BACKGROUND", 2)
            shade:SetAllPoints(host)
            lip = C.Art(ctx, host, FRAME .. "quiet_rail_lip", "BACKGROUND", 3)
            lip:SetPoint("BOTTOMLEFT"); lip:SetPoint("BOTTOMRIGHT")
        end
        if shade then
            shade:SetShown(rail and material)
            lip:SetShown(rail and border)
            if rail then
                shade:SetAlpha(style.opacity)
                lip:SetHeight(math.min(host:GetHeight(), 3 / ppu))
                lip:SetAlpha(alpha)
            end
        end
        if border and not rail then
            local key = FRAME .. (kind == "centerpiece" and "raised_rim" or "floating_rim")
                .. (style.trimColor and "_neutral" or "")
            if not rim then rim = C.Nine(ctx, host, key, Corner, "BACKGROUND", 3, rimSlice)
            else
                if rimKey ~= key then rim:SetArt(key) end
                if rimCorner ~= corner then rim:RefreshGeometry() end
            end
            rimKey, rimCorner = key, corner
            local tint = style.trimColor
            if tint then rim:Color(tint[1], tint[2], tint[3], alpha) else rim:Color(1, 1, 1, alpha) end
        end
        if rim then rim:SetShown(border and not rail) end
    end
    ctx:Bind(host, Paint)
    function face:Set(nextKind, nextStyle)
        kind, style = nextKind, nextStyle
        Paint()
    end
    function face:Details()
        if not kind or kind == "bare" then return {} end
        local rail = kind == "rail"
        local key = style.border ~= "off" and (rail and FRAME .. "quiet_rail_lip" or rimKey)
        local edge = key and (rail and lip or rim.pieces[1].art)
        local function Cap(index)
            if rail or not key then return 0 end
            local width = rim.pieces[index].art:GetWidth()
            return width and width > 0 and width or Corner(host)
        end
        local cap, rightCap = Cap(1), Cap(3)
        local actualU, actualV
        if grain.GetTexCoord then
            local _, _, _, _, right, _, _, bottom = grain:GetTexCoord()
            actualU, actualV = right, bottom
        end
        return { trim = key, tint = TintOf(edge), material = grain:IsShown() and tileKey,
            uvSource = actualU and actualV and "readback" or "requested",
            shadePath = rail and shade:GetTexture(),
            path = edge and edge:GetTexture(), materialPath = grain:GetTexture(),
            cap = cap, center = host:GetWidth() - cap - rightCap, rightCap = rightCap,
            inset = inset, repeatsX = actualU or u, repeatsY = actualV or v,
            lip = rail and lip:GetHeight(), ppu = D.PixelsPerUnit(host) }
    end
    return face
end

local function LightColor(name)
    local hex = D.Tokens.light[name]
    return tonumber(hex:sub(2, 3), 16) / 255, tonumber(hex:sub(4, 5), 16) / 255, tonumber(hex:sub(6, 7), 16) / 255
end

-- Reuse the Living Forge falloff. The light follows the icon or the action area,
-- independently of the housing.
function C.InstrumentIllumination(ctx, host, anchor, marker)
    local assets = R.Experience.Assets
    local spec = assets and assets.Get("glow")
    local wash = host:CreateTexture(nil, "ARTWORK", nil, -1)
    if spec then wash:SetTexture(assets.Path(spec)); wash:SetBlendMode(spec.blend) end
    wash:Hide()
    local fader = ctx:Fader(host, function(alpha) wash:SetAlpha(alpha); wash:SetShown(alpha > 0) end, 0)
    return function(state, snap)
        local light = C.LIGHT_STATES[state] or C.LIGHT_STATES.dormant
        local settings = R.Experience.Resolve and R.Experience.Resolve()
        local strength = settings and settings.illumination or 1
        local point = anchor and anchor:IsShown() and anchor or marker and marker:IsShown() and marker or host
        local h = host:GetHeight()
        wash:ClearAllPoints()
        wash:SetPoint("CENTER", point)
        wash:SetSize(math.min(host:GetWidth(), h * (anchor and 1.55 or 3.5)), h)
        if state == "warning" then wash:SetVertexColor(ctx:Color("warning"))
        elseif state == "critical" then wash:SetVertexColor(LightColor("ember"))
        else wash:SetVertexColor(LightColor("champagne")) end
        local alpha = light.mix * (anchor and .52 or state == "pressed" and .42 or .21) * strength
        if anchor and point == host then alpha = 0 end
        if snap then fader:Set(alpha) else ctx:Motion(fader, alpha, "hover") end
    end
end

function C.InstrumentText(ctx, parent)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetWordWrap(false)
    text:SetMaxLines(1)
    text:SetJustifyV("MIDDLE")
    local style, role
    local function Paint()
        if not style then return end
        ctx:Font(text, "gameplayValue", role, style.fontSize, style.font)
        if role == "bodyText" and style.textColor then text:SetTextColor(unpack(style.textColor)) end
        text:SetJustifyH(style.alignment)
        local shadow = style.shadow ~= false
        text:SetShadowColor(0, 0, 0, shadow and 1 or 0)
        text:SetShadowOffset(shadow and 1 or 0, shadow and -1 or 0)
    end
    ctx:Bind(parent, Paint)
    return text, function(nextStyle, nextRole)
        style, role = nextStyle, nextRole
        Paint()
    end
end

-- Only native icon paths verified by the client can bypass the two registries.
local function NativeFile(icon)
    if type(icon) == "number" then
        if icon >= 1 and icon <= 2147483647 and icon % 1 == 0 then return icon end
    elseif type(icon) == "string" and GetFileIDFromPath then
        local path = icon:gsub("/", "\\")
        if path:lower():match("^interface\\icons\\[%w_%-]+%.?%w*$") then
            local ok, file = pcall(GetFileIDFromPath, path)
            if ok and type(file) == "number" and file > 0 then return file end
        end
    end
end

function C.PaintInstrumentIcon(ctx, host, texture, icon, size, tint, fallback)
    local px = size * D.PixelsPerUnit(host)
    texture:SetSize(size, size)
    texture:SetVertexColor(1, 1, 1, 1)
    if icon == "off" then texture:Hide(); return nil, "off" end
    if type(icon) == "string" and icon:match("^[a-z_]+$") then
        local variant = tint and "neutral" or "brass"
        local key = D.SizedAsset(GLYPH .. icon .. "_" .. variant, px)
        local path = D.Asset(key)
        if path then
            local ok = texture:SetTexture(path)
            ctx.assets[key] = ok == false and "rejected" or "assigned; visual check pending"
            if ok ~= false then
                texture:SetTexCoord(0, 1, 0, 1)
                if tint then texture:SetVertexColor(ctx:Color(tint)) end
                texture:Show()
                return key, variant
            end
        end
    end
    if type(icon) == "string" and R.Icons and R.Icons.Get(icon) then
        local drawn = R.Icons.Apply(texture, icon, size)
        texture:Show()
        return drawn or icon, "registry"
    end
    local file = NativeFile(icon)
    if file and texture:SetTexture(file) ~= false then
        texture:SetTexCoord(.06, .94, .06, .94)
        texture:Show()
        return file, "native"
    end
    if fallback and fallback ~= icon then
        return C.PaintInstrumentIcon(ctx, host, texture, fallback, size, tint)
    end
    texture:Hide()
    return nil, icon and "unresolved" or "none"
end

function C.InstrumentIconDetails(host, icon, key, variant, reason)
    return { key = key, variant = variant, path = icon:GetTexture(), tint = TintOf(icon),
        pixels = (icon:GetWidth() or 0) * D.PixelsPerUnit(host), reason = icon:IsShown() and "shown" or reason or variant }
end

function C.InstrumentProgress(ctx, host)
    local track, bar = C.Progress(ctx, host, 1, G.iconSmall, Color(ctx, "frameAccent"), 0, false)
    function track:Paint(value, fill, provider, tint)
        local key = fill == "Blizzard" and [[Interface\TargetingFrame\UI-StatusBar]]
            or fill == "Gameplay/status_fill_neutral" and D.Asset(fill)
            or D.Asset(FRAME .. "progress_fill_neutral")
        if self.fillPath ~= key then bar:SetStatusBarTexture(key); self.fillPath = key end
        if self.value ~= value then bar:SetValue(value); self.value = value end
        if self.provider ~= provider or self.tint ~= tint then
            if tint then bar:SetStatusBarColor(unpack(tint))
            else bar:SetStatusBarColor(LightColor(provider == "xp" and "violet" or "jade")) end
            self.provider, self.tint = provider, tint
        end
        bar:SetShown(value > 0)
    end
    function track:Reading()
        local fill = bar:GetStatusBarTexture()
        return bar:GetValue(), fill and fill:GetTexture() or self.fillPath, bar:IsShown()
    end
    return track
end

function C.InstrumentDivider(ctx, host)
    local art = C.Art(ctx, host, FRAME .. "separator_trim", "ARTWORK")
    art:SetAllPoints()
    ctx:Bind(host, function() art:SetVertexColor(1, 1, 1); art:SetAlpha(.36) end)
    return art
end
