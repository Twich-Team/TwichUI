-- TwichUI action bars: how a button is drawn. The Design Studio's own socket (dark iron, a brass one around an action
-- in use), its cooldown and highlight masks and its lettering, on a gameplay button. The same drawing serves the real
-- bars and Unlock Mode's sample, so what is previewed is what is played with. Textures only: no scripts, no attributes.

local R = TwichUI
local D, C, G = R.DesignTheme, R.DesignComponents, R.GameplayLook
local K = {}
R.ActionBarLook = K

local SOCKET, ACTIVE = "Gameplay/icon_socket_dark_iron", "Gameplay/icon_socket_antique_brass"
local INSET = 6 / 64          -- the socket art's rim, as the Design Studio's socket insets its icon
local BASE = 40               -- the button size the lettering's design sizes are meant for
local context
local function Context()
    context = context or D.New()
    return context
end

-- The lettering, scaled with the button but never below what can be read.
local function Letter(size, color, flags)
    local spec = D.Tokens.typography.gameplayValue
    local points = math.max(10, math.floor(spec.size * size / BASE + 0.5))
    return { font = { font = D.Font(spec.font), size = points, flags = flags or "OUTLINE" },
        color = { Context():Color(color) } }
end
function K.Text(size)
    local hotkey, count, name = Letter(size, "supportText"), Letter(size, "titleText"), Letter(size * 0.8, "supportText")
    hotkey.position = { anchor = "TOPRIGHT", relAnchor = "TOPRIGHT", offsetX = -4, offsetY = -4 }
    hotkey.justifyH = "RIGHT"
    count.position = { anchor = "BOTTOMRIGHT", relAnchor = "BOTTOMRIGHT", offsetX = -4, offsetY = 4 }
    count.justifyH = "RIGHT"
    name.position = { anchor = "BOTTOM", relAnchor = "BOTTOM", offsetX = 0, offsetY = 4 }
    name.justifyH = "CENTER"
    return hotkey, count, name
end

local function Over(texture, anchor)
    texture:ClearAllPoints()
    texture:SetAllPoints(anchor)
end

-- Puts the socket art on a frame with an icon texture. Once for each frame.
function K.Attach(frame)
    if frame.twichSocket then return end
    frame.twichBed = G.Art(frame, "Materials/charcoal_panel", "BACKGROUND", -8)
    frame.twichSocket = G.Art(frame, SOCKET, "OVERLAY", -1)
    if frame.IconMask then frame.icon:RemoveMaskTexture(frame.IconMask) end
    for _, key in ipairs({ "SlotBackground", "SlotArt", "NormalTexture" }) do
        if frame[key] then frame[key]:SetAlpha(0) end
    end
    if frame.HighlightTexture then
        frame.HighlightTexture:SetTexture(D.Asset("Gameplay/highlight_mask"))
    end
    if frame.PushedTexture then
        frame.PushedTexture:SetTexture(D.Asset("Gameplay/icon_socket_pressed"))
        frame.PushedTexture:SetDrawLayer("OVERLAY", 0)
    end
    if frame.CheckedTexture then
        frame.CheckedTexture:SetTexture(D.Asset(ACTIVE))
        frame.CheckedTexture:SetBlendMode("BLEND")
        frame.CheckedTexture:SetDrawLayer("OVERLAY", 0)
    end
    if frame.cooldown then
        frame.cooldown:SetDrawEdge(false)
        frame.cooldown:SetSwipeTexture(D.Asset("Gameplay/cooldown_mask"), 0, 0, 0, 0.72)
    end
end

-- Fits the art to the frame's size, on whole screen pixels. After every change of size.
function K.Fit(frame, size)
    local ppu = D.PixelsPerUnit(frame)
    local inset = math.ceil(size * INSET * ppu) / ppu
    local icon = frame.icon
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
    icon:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    Over(frame.twichBed, icon)
    C.SquareArt(Context(), frame.twichSocket, frame, SOCKET, false)
    for _, key in ipairs({ "HighlightTexture", "Border", "Flash" }) do
        if frame[key] then Over(frame[key], icon) end
    end
    for _, key in ipairs({ "PushedTexture", "CheckedTexture", "NewActionTexture", "SpellHighlightTexture" }) do
        if frame[key] then Over(frame[key], frame) end
    end
    for _, key in ipairs({ "cooldown", "chargeCooldown", "lossOfControlCooldown" }) do
        if frame[key] then Over(frame[key], icon) end
    end
end

-- Unlock Mode's sample of a bar: the player's own icons in the same sockets, nothing to click.
function K.Sample(parent, id)
    local A = R.ActionBars
    local cells = {}
    return { Update = function(_, v)
        local bar = A.byId[id]
        for n = 1, A.PER_BAR do
            local cell = cells[n]
            if not cell then
                cell = CreateFrame("Frame", nil, parent)
                cell.icon = cell:CreateTexture(nil, "ARTWORK")
                K.Attach(cell)
                cells[n] = cell
            end
            cell:SetShown(n <= v.buttons)
            if n <= v.buttons then
                local x, y = A.Cell(n, v)
                cell:SetSize(v.size, v.size)
                cell:ClearAllPoints()
                cell:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
                local record = R.ActionButtons.Get(id .. "." .. n)
                local slot = record and R.ActionButtons.Slot(record) or (bar.page - 1) * A.PER_BAR + n
                local art = C_ActionBar and C_ActionBar.GetActionTexture and C_ActionBar.GetActionTexture(slot)
                cell.icon:SetTexture(art)
                cell.icon:SetShown(art ~= nil)
                K.Fit(cell, v.size)
                cell:SetAlpha((art or v.empties) and 1 or 0.35)   -- a hidden empty slot still shows where it is
            end
        end
        return A.Footprint(v)
    end }
end
