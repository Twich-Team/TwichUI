-- Gameplay instrument surfaces and typography shared by the HUD and Design Studio.
local R = TwichUI
local D, C = R.DesignTheme, R.DesignComponents
local G = D.Tokens.geometry
local FRAME = "Gameplay/Databars/Frames/"
local GLYPH = "Gameplay/Databars/Glyphs/"

C.InstrumentStyle = {
    font = "bodyRegular", spacing = D.Tokens.spacing.xxs, padding = D.Tokens.spacing.sm, iconSize = 16,
    alignment = "CENTER", border = "forged", opacity = .94,
}

local function Color(ctx, role)
    return { ctx:Color(role) }
end

-- A different material or gradient is an inset treatment. The chamfer and its transparent
-- corners stay the supplied three-slice artwork at every length.
function C.InstrumentSurface(ctx, host)
    local body, trim, veneer, wash
    local kind, style, thickness, vertical, state
    local function Paint()
        if not kind or kind == "bare" then
            if body then body:SetShown(false); trim:SetShown(false); veneer:Hide(); wash:Hide() end
            return
        end
        body:SetShown(true)
        body:Tint(1, style.opacity)
        trim:SetShown(style.border ~= "off")
        local role = state == "critical" and "error" or state == "warning" and "warning" or "frameAccent"
        trim:Tint(1, style.border == "quiet" and .64 or .96, Color(ctx, role))
        local material = D.Materials[style.material] and D.Asset("Materials/" .. style.material)
        veneer:SetShown(material ~= nil)
        if material then
            veneer:SetTexture(material, "REPEAT", "REPEAT")
            veneer:SetHorizTile(true); veneer:SetVertTile(true)
            veneer:SetAlpha(.53 * style.opacity)
        end
        wash:SetShown(style.gradient ~= nil and style.gradient ~= "off")
        if wash:IsShown() then
            local tint = style.gradient == "warm" and "frameAccent" or "focus"
            local r, g, b = ctx:Color(tint)
            wash:SetColorTexture(1, 1, 1, 1)
            if CreateColor and wash.SetGradient then
                wash:SetGradient("VERTICAL", CreateColor(r, g, b, 0), CreateColor(r, g, b, .24 * style.opacity))
            else wash:SetColorTexture(r, g, b, .12 * style.opacity) end
        end
    end
    ctx:Bind(host, Paint)
    local face = {}
    function face:Set(nextKind, nextStyle, crossSize, nextVertical)
        style, thickness, vertical = nextStyle, crossSize, nextVertical == true
        if nextKind == "bare" then kind = nextKind; Paint(); return end
        if not body then
            body = C.Slice(ctx, host, FRAME .. nextKind .. "_body", thickness, "BACKGROUND", { snap = true })
            trim = C.Slice(ctx, host, FRAME .. nextKind .. "_trim", thickness, "BACKGROUND", { snap = true, sub = 3 })
            veneer = host:CreateTexture(nil, "BACKGROUND", nil, 1)
            wash = host:CreateTexture(nil, "BACKGROUND", nil, 2)
        elseif kind ~= nextKind then
            body:SetArt(FRAME .. nextKind .. "_body")
            trim:SetArt(FRAME .. nextKind .. "_trim")
        end
        kind = nextKind
        body:SetAxis(vertical); trim:SetAxis(vertical)
        body:SetHeight(thickness); trim:SetHeight(thickness)
        local inset = math.max(G.borderPixel, thickness / 8)
        local x, y = vertical and inset or thickness / 2, vertical and thickness / 2 or inset
        veneer:ClearAllPoints()
        veneer:SetPoint("TOPLEFT", host, "TOPLEFT", x, -y)
        veneer:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -x, y)
        wash:SetAllPoints(veneer)
        Paint()
    end
    function face:SetState(nextState)
        if state ~= nextState then state = nextState; Paint() end
    end
    function face:Cap()
        if body then return body[1], body[2], body[3] end
    end
    return face
end

function C.InstrumentIllumination(ctx, host, review)
    local wash = C.Fill(ctx, host, "frameAccent", 1, "ARTWORK")
    local inset = D.Tokens.spacing.xxs
    wash:ClearAllPoints()
    wash:SetPoint("TOPLEFT", host, "TOPLEFT", inset, -inset)
    wash:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -inset, inset)
    wash:SetAlpha(0); wash:Hide()
    local fader = ctx:Fader(host, function(alpha) wash:SetAlpha(alpha); wash:SetShown(alpha > 0) end, 0)
    return function(state, snap)
        local light = C.LIGHT_STATES[state] or C.LIGHT_STATES.dormant
        local experience = not review and R.Experience and R.Experience.Resolve and R.Experience.Resolve()
        local strength = experience and experience.illumination or 1
        local alpha = light.mix * (state == "pressed" and .24 or .17) * strength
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

function C.PaintInstrumentIcon(ctx, host, texture, icon, size, tint)
    if type(icon) == "string" then
        local key = D.SizedAsset(GLYPH .. icon .. "_neutral", size * D.PixelsPerUnit(host))
        if D.Asset(key) then
            texture:SetTexture(D.Asset(key))
            texture:SetTexCoord(0, 1, 0, 1)
            texture:SetVertexColor(ctx:Color(tint or "accentText"))
            texture:Show()
            return
        end
        if R.Icons and R.Icons.Get(icon) then
            R.Icons.Apply(texture, icon, size)
            texture:Show()
            return
        end
        icon = nil
    end
    if type(icon) == "number" or type(icon) == "string" then
        texture:SetTexture(icon)
        texture:SetTexCoord(.06, .94, .06, .94)
        texture:SetVertexColor(1, 1, 1, 1)
        texture:Show()
    else texture:Hide() end
end

function C.InstrumentProgress(ctx, host)
    local track, bar = C.Progress(ctx, host, 1, 6, Color(ctx, "frameAccent"), 0, false)
    function track:Paint(value, fill, provider)
        local key = fill == "Blizzard" and [[Interface\TargetingFrame\UI-StatusBar]]
            or fill == "Gameplay/status_fill_neutral" and D.Asset(fill)
            or D.Asset("Gameplay/status_fill_neutral")
        if self.fillPath ~= key then bar:SetStatusBarTexture(key); self.fillPath = key end
        if self.value ~= value then bar:SetValue(value); self.value = value end
        if self.provider ~= provider then
            local hex = D.Tokens.light[provider == "xp" and "violet" or "jade"]
            bar:SetStatusBarColor(tonumber(hex:sub(2, 3), 16) / 255, tonumber(hex:sub(4, 5), 16) / 255,
                tonumber(hex:sub(6, 7), 16) / 255)
            self.provider = provider
        end
    end
    return track
end

function C.InstrumentDivider(ctx, host)
    local art = C.Art(ctx, host, FRAME .. "separator_trim", "ARTWORK")
    art:SetAllPoints()
    ctx:Bind(host, function() art:SetVertexColor(ctx:Color("frameAccent")); art:SetAlpha(.68) end)
    return art
end
