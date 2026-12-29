-- TwichUI action bars: how a button is drawn. The Design Studio's own sockets, cooldown and highlight masks and
-- lettering, on a gameplay button. The same drawing serves the real bars, the settings' bar designer and Unlock Mode, so
-- what is previewed is what is played with. Textures and lettering only: no scripts, no attributes, no OnUpdate.
--
-- Everything takes v, a bar's settings as A.Values(id) gives them.
--   K.Attach(frame)          the art, once for each frame (a CheckButton of the game's, or K.Cell's)
--   K.Fit(frame, v, variant) fits and styles it, with an optional explicit art variant
--   K.FitSocket(frame, v, variant) reapplies the art and icon fit without resetting cooldown widgets
--   K.Text(v)                the lettering as three descriptors { font, color, position, justifyH }: key, count, name
--   K.Letters(frame, v)      puts that lettering on frame.HotKey, .Count and .Name
--   K.Plate(host, v)         the panel behind a whole bar
--   K.Cell(parent)           a button to look at: the same parts, nothing to click
--   K.Sample(parent, id)     { Update(self, v, scene, options), ClearPose(self) }: a whole bar of cells

local R = TwichUI
local D, C, G = R.DesignTheme, R.DesignComponents, R.GameplayLook
local K = {}
R.ActionBarLook = K
K.DefaultSocketVariant = "spellcraft-r3"

-- frame setting -> the Design Studio's action button trim (C.Socket's three variants).
local SOCKETS = { iron = "Gameplay/icon_socket_dark_iron", brass = "Gameplay/icon_socket_antique_brass", minimal = "Gameplay/icon_socket_minimal_charcoal" }
local ACTIVE, SHADE = "Gameplay/icon_socket_active", "Gameplay/cooldown_mask"
-- The trims' pictures have two clear or faint pixels of 64 around the metal. They are cut off, so that the metal is the
-- button's edge and buttons without spacing touch. Bed and inset are measured on what is left.
local CLEAR = C.TRIM_CLEAR
local BED = 2 / 60   -- the dark bed reaches under the rim this far, so the world never shows between metal and icon
local INSET = 4 / 60
local MINIMAL_INSET = 2.55 / 60  -- the candidate's thinner charcoal cross-section
local CHAMFER_INSET = 2.6 / 60  -- the corner of a square icon and bed must stay inside the candidate miter
local function Grow(v, variant)
    local weight = C.TRIM_WEIGHTS[v.trimWeight] or C.TRIM_WEIGHTS.slim
    return variant == "spellcraft-r3" and weight.r3Grow or weight.grow
end
local function Inset(v, variant)
    return C.TRIM_VARIANTS[variant] and v.frame == "minimal" and MINIMAL_INSET or INSET
end
local BASE = 40               -- the button size the lettering's design sizes are meant for
K.OUT_OF_RANGE, K.NO_POWER, K.UNUSABLE = { 0.8, 0.1, 0.1 }, { 0.5, 0.5, 1.0 }, { 0.4, 0.4, 0.4 }   -- the library's own

local context
local function Context()
    context = context or D.New()
    return context
end

local function Rgb(argb)
    return tonumber(argb:sub(3, 4), 16) / 255, tonumber(argb:sub(5, 6), 16) / 255, tonumber(argb:sub(7, 8), 16) / 255
end

---------------------------------------------------------------------------
-- Lettering
---------------------------------------------------------------------------
local function Face(v, label)
    local own = D.Font(D.Tokens.typography.gameplayValue.font)
    local chosen = label and v[label .. "Font"] or "bar"
    if chosen == "bar" then chosen = v.font end
    if chosen == "default" or not (R.MenuStyle and R.MenuStyle.Fonts) then return own end
    return (R.MenuStyle.Fonts.Resolve(chosen, own)) or own
end
-- where a corner's lettering sits: a direction inwards and a side to line up with
local SIDE = { TOPLEFT = { 1, -1, "LEFT" }, TOP = { 0, -1, "CENTER" }, TOPRIGHT = { -1, -1, "RIGHT" }, CENTER = { 0, 0, "CENTER" },
    BOTTOMLEFT = { 1, 1, "LEFT" }, BOTTOM = { 0, 1, "CENTER" }, BOTTOMRIGHT = { -1, 1, "RIGHT" } }
-- What sets lettering off from the icon: the font's own flags, and how far its shadow falls for a size. An outline keeps
-- the hairline that makes it crisp; a shadow asked for is wide enough to be seen as one.
local FLAGS = { OUTLINE = "OUTLINE", THICKOUTLINE = "THICKOUTLINE", OUTLINESHADOW = "OUTLINE", SHADOW = "", NONE = "" }
local function Edge(edge, points)
    if edge == "SHADOW" or edge == "OUTLINESHADOW" then return FLAGS[edge], math.max(1.5, points / 8) end
    return FLAGS[edge], edge == "NONE" and 0 or 1
end
local Shadow = function(target, far) C.TextShadow(target, far) end
-- Scaled with the button, but never below what can be read; then its font flags and how far its shadow falls.
local function Weight(v, label, design)
    local points = math.max(9, math.floor(design * v.size / BASE * v[label .. "Size"] / 100 + 0.5))
    local outline = v[label .. "Outline"]
    if outline == "bar" then outline = v.outline end
    return points, Edge(outline, points)
end
local function Letter(v, label, design, variant)
    local points, flags, far = Weight(v, label, design)
    local corner = v[label .. "Corner"]
    local side = SIDE[corner]
    local inset = Inset(v, variant) * Grow(v, variant)
    if variant == "spellcraft-r3" then inset = math.max(inset, CHAMFER_INSET) end
    local clear = v.frame == "none" and 2 or math.ceil(v.size * inset)   -- off the metal, on the icon
    local r, g, b = Rgb(v[label .. "Color"])
    return { font = { font = Face(v, label), size = points, flags = flags }, shadow = far, color = { r, g, b },
        position = { anchor = corner, relAnchor = corner, offsetX = side[1] * clear + v[label .. "X"], offsetY = side[2] * (clear - 1) + v[label .. "Y"] }, justifyH = side[3] }
end
function K.Text(v, variant)
    local design = D.Tokens.typography.gameplayValue.size
    return Letter(v, "key", design, variant), Letter(v, "count", design, variant), Letter(v, "name", design * 0.8, variant)
end
local function Write(region, frame, letter, width)
    if not region then return end
    region:SetFont(letter.font.font, letter.font.size, letter.font.flags)
    region:SetTextColor(1, 1, 1)   -- guardrail: allow local-style -- the template's own gold would dull the chosen color
    region:SetVertexColor(letter.color[1], letter.color[2], letter.color[3])
    region:SetJustifyH(letter.justifyH)
    region:ClearAllPoints()
    region:SetPoint(letter.position.anchor, frame, letter.position.relAnchor, letter.position.offsetX, letter.position.offsetY)
    if width then region:SetWidth(width) end
end
function K.Letters(frame, v)
    local key, count, name = K.Text(v, frame.twichSocketVariant)
    Write(frame.HotKey, frame, key)
    Write(frame.Count, frame, count)
    Write(frame.Name, frame, name, v.size - 6)
end

---------------------------------------------------------------------------
-- The button
---------------------------------------------------------------------------
local function Over(texture, anchor)
    texture:ClearAllPoints()
    texture:SetAllPoints(anchor)
end

function K.Attach(frame)
    if frame.twichSocket then return end
    frame.twichBed = G.Art(frame, "Materials/charcoal_panel", "BACKGROUND", -8)
    frame.twichSocket = G.Art(frame, SOCKETS.iron, "OVERLAY", -1)
    if frame.IconMask then frame.icon:RemoveMaskTexture(frame.IconMask) end
    for _, key in ipairs({ "SlotBackground", "SlotArt", "NormalTexture" }) do
        if frame[key] then frame[key]:SetAlpha(0) end
    end
    if frame.HighlightTexture then frame.HighlightTexture:SetTexture(D.Asset("Gameplay/highlight_mask")) end
    if frame.PushedTexture then
        frame.PushedTexture:SetTexture(D.Asset(SHADE))   -- the icon darkens under the finger, on any rim
        frame.PushedTexture:SetVertexColor(0, 0, 0, 0.45)   -- guardrail: allow local-style -- the cooldown's own black
        frame.PushedTexture:SetDrawLayer("OVERLAY", 0)
    end
    if frame.CheckedTexture then
        frame.CheckedTexture:SetBlendMode("BLEND")
        frame.CheckedTexture:SetDrawLayer("OVERLAY", 0)
    end
end

-- The cooldown widget takes its numbers' font by the name of a font object: one for each size and face in use.
local numberFonts, numberCount = {}, 0
local function NumberFont(v)
    local size, face = math.max(9, math.floor(v.size * 0.42 * v.numbersSize / 100 + 0.5)), Face(v)
    local flags, far = Edge(v.outline, size)
    local key = face .. size .. flags .. far
    if not numberFonts[key] then
        numberCount = numberCount + 1
        local name = "TwichUIActionBarNumbers" .. numberCount
        local font = CreateFont(name)
        font:SetFont(face, size, flags)
        font:SetTextColor(Context():Color("bodyText"))
        Shadow(font, far)
        numberFonts[key] = name
    end
    return numberFonts[key]
end

-- A thin line inside the rim in an item's quality color; nil takes it away. Common things have none.
function K.Quality(frame, quality)
    local line = frame.twichQuality
    if not quality or quality < 2 then
        if line then line:Hide() end
        return
    end
    if not line then
        line = G.Art(frame, "Gameplay/cooldown_rim", "OVERLAY", 1)
        line:SetAllPoints(frame.icon)
        line:SetDesaturated(true)
        line:SetBlendMode("ADD")
        frame.twichQuality = line
    end
    local r, g, b = C_Item.GetItemQualityColor(quality)
    line:SetVertexColor(r, g, b)
    line:Show()
end

-- A trim over the whole button. Each side goes to the nearest pixel by itself: a size that is not a whole number of
-- pixels would otherwise leave a gap between some neighbours.
local function TrimArt(texture, art)
    if texture.designArtKey ~= art then
        texture:SetTexture(art)
        texture.designArtKey = art
    end
end

local function Trim(texture, frame, key, ppu, art)
    if art then
        -- set once: a new layout reuses it, and the approved picture still comes back when it is asked for
        TrimArt(texture, art)
    else
        C.SquareArt(Context(), texture, frame, key, false)
    end
    texture:SetTexCoord(CLEAR, 1 - CLEAR, CLEAR, 1 - CLEAR)
    local left, right, bottom, top = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
    if not (left and right and bottom and top) then Over(texture, frame) return end
    local x1, x2 = D.SnapLength(left, ppu), D.SnapLength(right, ppu)
    local y1, y2 = D.SnapLength(bottom, ppu), D.SnapLength(top, ppu)
    texture:ClearAllPoints()
    texture:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", x1 - left, y1 - bottom)
    texture:SetPoint("TOPRIGHT", frame, "TOPRIGHT", x2 - right, y2 - top)
    return math.max(x2 - x1, y2 - y1) * ppu
end

function K.FitSocket(frame, v, variant)
    local ppu = D.PixelsPerUnit(frame)
    local plain = v.frame == "none"
    variant = C.TRIM_VARIANTS[variant] and C.TRIM_KINDS[v.frame] and variant or nil
    frame.twichSocketVariant = variant
    frame.twichSocketKind, frame.twichSocketWeight = v.frame, v.trimWeight
    -- Reserve this corner only with the usual lettering placements and no custom offsets.
    frame.twichSignalCorner = v.keyCorner == "TOPLEFT" and v.countCorner == "BOTTOMRIGHT"
        and not v.nameShow and v.keyX == 0 and v.keyY == 0 and v.countX == 0 and v.countY == 0
    local socket = frame.twichSocket
    socket:SetShown(not plain)
    local pixels, cornerPixels = v.size * ppu, v.size * ppu + 1
    if not plain then
        local snapped = Trim(socket, frame, SOCKETS[v.frame], ppu, C.TrimArt(v.frame, v.trimWeight, variant))
        if variant == "spellcraft-r3" then
            pixels = snapped and math.floor(snapped + 0.5) or pixels
            cornerPixels = pixels
        end
    end
    local grow = Grow(v, variant)
    local rim = pixels * Inset(v, variant) * grow
    local corner = variant and math.ceil(cornerPixels * CHAMFER_INSET) or 0
    local edge = grow == 1 and math.ceil(rim) or math.floor(rim + 0.5)
    -- R3's icon meets the underside of the authored lip. Its snapped corners stay inside the miter.
    if variant == "spellcraft-r3" then edge = math.floor(rim) end
    local inset = plain and 0 or math.max(corner, edge) / ppu
    local icon, cut = frame.icon, v.zoom / 100
    local face = variant and frame.twichSocket or frame
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", face, "TOPLEFT", inset, -inset)
    icon:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -inset, inset)
    icon:SetTexCoord(cut, 1 - cut, cut, 1 - cut)
    if plain then Over(frame.twichBed, icon) else
        local under = math.max(corner, math.floor(pixels * BED * grow)) / ppu
        frame.twichBed:ClearAllPoints()
        frame.twichBed:SetPoint("TOPLEFT", face, "TOPLEFT", under, -under)
        frame.twichBed:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -under, under)
    end
    -- A soft contact shadow on the icon surface, above the icon and below the rim and cooldowns.
    if variant == "spellcraft-refined" then
        if not frame.twichContactShadow then
            local shadow = G.Art(frame, "Light/Spellcraft/Refined/contact_shadow", "ARTWORK", 1)
            shadow:SetAllPoints(icon)
            frame.twichContactShadow = shadow
        end
        frame.twichContactShadow:Show()
    elseif frame.twichContactShadow then
        frame.twichContactShadow:Hide()
    end
    if frame.CheckedTexture then
        local checked = variant and C.TrimArt(v.frame, v.trimWeight, variant, "forged") or C.TrimArt("active", v.trimWeight)
        Trim(frame.CheckedTexture, frame, ACTIVE, ppu, checked)
    end
end

local HOVER = { none = 0, soft = 0.55, bright = 1 }
function K.Fit(frame, v, variant)
    K.FitSocket(frame, v, variant)
    if R.BarGlowDraw and R.BarGlowDraw.Refresh then R.BarGlowDraw.Refresh(frame) end
    local icon = frame.icon
    -- the library writes the lettering of a real button, but knows no shadow
    -- only the shadow distance is needed here: no table of lettering for each button
    local design = D.Tokens.typography.gameplayValue.size
    local hotKey, count, name = frame.HotKey, frame.Count, frame.Name
    if hotKey then local _, _, far = Weight(v, "key", design) Shadow(hotKey, far) end
    if count then local _, _, far = Weight(v, "count", design) Shadow(count, far) end
    if name then local _, _, far = Weight(v, "name", design * 0.8) Shadow(name, far) end
    for _, key in ipairs({ "HighlightTexture", "PushedTexture", "Border", "Flash" }) do
        if frame[key] then Over(frame[key], icon) end
    end
    for _, key in ipairs({ "NewActionTexture", "SpellHighlightTexture", "AutoCastOverlay" }) do
        if frame[key] then Over(frame[key], frame) end
    end
    if frame.HighlightTexture then frame.HighlightTexture:SetAlpha(HOVER[v.hover]) end
    for _, key in ipairs({ "cooldown", "chargeCooldown", "lossOfControlCooldown" }) do
        if frame[key] then Over(frame[key], icon) end
    end
    if frame.cooldown then
        frame.cooldown:SetDrawEdge(v.edge)
        frame.cooldown:SetReverse(v.reverse)
        frame.cooldown:SetCountdownFont(NumberFont(v))
        frame.cooldown:SetSwipeTexture(D.Asset("Gameplay/cooldown_mask"), 0, 0, 0, v.swipe / 100)
    end
end

-- The global cooldown sweeps lighter than a spell's own, so the two are told apart at a glance.
local GLOBAL = { same = 1, soft = 0.45, none = 0 }
function K.Swipe(frame, v, global)
    frame.cooldown:SetSwipeColor(0, 0, 0, v.swipe / 100 * (global and GLOBAL[v.global] or 1))
end

-- Whether cooldowns count down in numbers: true, false, or nil for the game's own setting.
function K.Numbers(v)
    if v.numbers == "game" then return nil end
    return v.numbers == "on"
end

---------------------------------------------------------------------------
-- The panel behind a bar: a frame of TwichUI's own under the buttons, made the first time a bar wants one.
---------------------------------------------------------------------------
function K.Plate(host, v)
    local plate = host.twichPlate
    if v.plate == "none" then
        if plate then plate:Hide() end
        return
    end
    if not plate then
        plate = CreateFrame("Frame", nil, host)
        plate:SetFrameLevel(math.max(0, host:GetFrameLevel() - 1))
        plate:EnableMouse(false)
        C.Floating(Context(), plate, plate)
        host.twichPlate = plate
    end
    plate:ClearAllPoints()
    plate:SetPoint("TOPLEFT", host, "TOPLEFT", -v.platePadding, v.platePadding)
    plate:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", v.platePadding, -v.platePadding)
    plate:SetAlpha(v.plateOpacity / 100)
    plate:Show()
end

---------------------------------------------------------------------------
-- Samples
---------------------------------------------------------------------------
function K.Cell(parent)
    local cell = CreateFrame("Frame", nil, parent)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    cell.cooldown = CreateFrame("Cooldown", nil, cell, "CooldownFrameTemplate")
    -- lettering over the cooldown, as on the game's own button
    local over = CreateFrame("Frame", nil, cell)
    over:SetAllPoints()
    over:SetFrameLevel(cell:GetFrameLevel() + 4)
    for _, key in ipairs({ "HotKey", "Count", "Name" }) do
        cell[key] = over:CreateFontString(nil, "OVERLAY")
        cell[key]:SetWordWrap(false)
    end
    cell.PushedTexture = cell:CreateTexture(nil, "OVERLAY")
    cell.CheckedTexture = cell:CreateTexture(nil, "OVERLAY")
    K.Attach(cell)
    if R.BarGlowDraw and R.BarGlowDraw.Sample then R.BarGlowDraw.Sample(cell) end
    cell.PushedTexture:Hide()
    cell.CheckedTexture:Hide()
    return cell
end

-- The situations a sample can show. Each says what one cell does; nil draws it at rest. Nothing is read from the game.
local STOOD = 0.35   -- how far through a sample cooldown stands
K.SCENES = {
    { "idle", "Ready" }, { "cooldown", "On cooldown" }, { "global", "Global cooldown" }, { "active", "In use" },
    { "pressed", "Pressed" }, { "proc", "Proc" }, { "ready", "Cooldown just ended" }, { "range", "Out of range" }, { "power", "Not enough power" }, { "unusable", "Not usable" },
    { "charges", "Charges, stacks and items" }, { "page", "Another page" }, { "empty", "Empty slots" },
}
local SAMPLE_LIGHT = { illumination = 1 }
local function PoseMaterial(cell, v, scene, some, cooling)
    local variant, socket = cell.twichSocketVariant, cell.twichSocket
    local state = "dormant"
    if scene == "hover" or scene == "hoverSelected" then state = "hover"
    elseif scene == "pressed" and some then state = "pressed"
    elseif scene == "ready" and some then state = "ready"
    elseif not variant and (scene == "active" or scene == "selected" or scene == "cooldownSelected") and some then state = "selected" end
    if not v.light and not (state == "ready" and v.cooldownLight) then state = "dormant" end
    if not cell.twichSampleLight and state ~= "dormant" then
        cell.twichSampleLight = C.Illumination(cell, cell.icon, { preview = SAMPLE_LIGHT })
    end
    if cell.twichSampleLight then
        cell.twichSampleLight:SetLook(v.frame, v.trimWeight or "slim", variant)
        cell.twichSampleLight:Snap(state)
    end
    cell.twichSocketRestArt = nil
    if cooling and variant then
        cell.twichSocketRestArt = socket.designArtKey
        TrimArt(socket, C.TrimArt(v.frame, v.trimWeight, variant, "cold"))
    end
    R.ActionBarLight.Paint(socket, nil, cooling and not variant and 1 or 0)
end

local function ClearIsolatedPose(cell)
    if not cell.twichIsolatedPose then return end
    cell.twichIsolatedPose = nil
    if cell.twichSampleLight then cell.twichSampleLight:Snap("dormant") end
    if R.ActionBarEffects then R.ActionBarEffects.Pose(cell) end
    if cell.twichSocketRestArt then TrimArt(cell.twichSocket, cell.twichSocketRestArt) end
    cell.twichSocketRestArt = nil
    R.ActionBarLight.Paint(cell.twichSocket, nil, 0)
    cell.CheckedTexture:Hide()
    cell.PushedTexture:Hide()
    cell.cooldown:Clear()
    cell.cooldown:Hide()
end

local function Pose(cell, v, scene, n, isolated)
    local icon = cell.icon
    local some = n % 3 == 1 or scene == "range" or scene == "power" or scene == "unusable"
    local selected = scene == "active" or isolated and (scene == "selected" or scene == "cooldownSelected" or scene == "hoverSelected")
    local cooling = isolated and scene == "cooldownAll"
        or (scene == "cooldown" or isolated and scene == "cooldownSelected") and some
    local charges = scene == "charges" or isolated and scene == "chargesProc"
    icon:SetVertexColor(1, 1, 1)   -- guardrail: allow local-style -- a tint for a player-owned state is reset to plain
    cell.PushedTexture:SetShown(scene == "pressed" and (n == 1 or isolated and some) or false)
    cell.CheckedTexture:SetShown(selected and some or false)
    local key = K.Text(v, cell.twichSocketVariant)
    cell.HotKey:SetVertexColor(key.color[1], key.color[2], key.color[3])
    if scene == "range" then
        if v.range == "button" then icon:SetVertexColor(unpack(K.OUT_OF_RANGE)) else cell.HotKey:SetVertexColor(unpack(K.OUT_OF_RANGE)) end
    elseif scene == "power" then icon:SetVertexColor(unpack(K.NO_POWER))
    elseif scene == "unusable" then icon:SetVertexColor(unpack(K.UNUSABLE)) end
    -- a cooldown that stands still: started in the past and paused, so nothing ticks while a preview is open
    local length = scene == "global" and 1.5 or cooling and 60 or nil
    K.Swipe(cell, v, scene == "global")
    K.Quality(cell, charges and v.quality and n % 4 == 0 and 2 + n / 4 or nil)
    if length then
        cell.cooldown:SetCooldown(GetTime() - length * STOOD, length)
        if cell.cooldown.Pause then cell.cooldown:Pause() end
        local numbers = K.Numbers(v)
        if numbers == nil then numbers = isolated or GetCVarBool and GetCVarBool("countdownForCooldowns") end
        cell.cooldown:SetHideCountdownNumbers(scene == "global" or not numbers)
        cell.cooldown:Show()
    else
        cell.cooldown:Clear()
        cell.cooldown:Hide()
    end
    if isolated then
        cell.twichIsolatedPose = true
        PoseMaterial(cell, v, scene, some, cooling and v.cooldownLight)
    end
    if R.ActionBarEffects then
        local effect = (scene == "proc" or isolated and scene == "chargesProc") and some and "proc"
            or not isolated and scene == "ready" and some and "ready" or nil
        R.ActionBarEffects.Pose(cell, effect, v)
    end
end

local SAMPLE_KEYS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
-- What the player has there, read without a change to anything; a stand-in where the slot is empty.
local STANDINS = { 135940, 135907, 135924, 135987, 136207, 135871, 135915, 135953, 136090, 135981, 135898, 136149 }
local function Held(bar, n, scene)
    local Small = R.ActionBarSmall
    if bar.kind then return Small and Small.Icon(bar.kind, n) or nil end
    local record = R.ActionButtons.Get(bar.id .. "." .. n)
    local slot = record and R.ActionButtons.Slot(record) or (bar.page - 1) * R.ActionBars.PER_BAR + n
    -- what the first bar turns to: the bar chosen for a held key, else the first stance or form page
    if scene == "page" and bar.pages then
        local other = R.ActionBars.byId[R.ActionBars.Get(bar.id, "turnShift")]
        slot = ((other and other.page or 7) - 1) * R.ActionBars.PER_BAR + n
    end
    local art = C_ActionBar and C_ActionBar.GetActionTexture and C_ActionBar.GetActionTexture(slot)
    if issecretvalue and issecretvalue(art) then art = nil end
    return art
end

-- The first picture on a bar, to know it by.
function K.First(id)
    for n = 1, R.ActionBars.byId[id].count do
        local art = Held(R.ActionBars.byId[id], n)
        if art then return art end
    end
end

-- full: every cell gets a picture, so a look can be judged on an empty bar. An isolated review only uses stand-ins.
-- options.variant picks the art explicitly, and options.iconIndex can vary the first stand-in for matched comparisons.
function K.Sample(parent, id, full)
    local A = R.ActionBars
    local cells, sample = {}, {}
    sample.cells = cells
    function sample.SetBar(_, other) id = other end
    function sample.ClearPose()
        for _, cell in ipairs(cells) do ClearIsolatedPose(cell) end
    end
    function sample.Update(_, v, scene, options)
        local bar = A.byId[id] or A.BARS[1]
        local isolated = options and options.isolated
        local variant = options and options.variant or not isolated and not bar.kind and K.DefaultSocketVariant or nil
        local firstIcon = isolated and options.iconIndex or 1
        for n = 1, A.PER_BAR do
            local cell = cells[n]
            local shown = n <= v.buttons
            if shown and not cell then
                cell = K.Cell(parent)
                cells[n] = cell
            end
            if cell then
                if not shown or not isolated then ClearIsolatedPose(cell) end
                cell:SetShown(shown)
            end
            if shown then
                local x, y = A.Cell(n, v)
                cell:SetSize(v.size, v.size)
                cell:ClearAllPoints()
                cell:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
                local fixture = scene == "page" and #STANDINS + 1 - n or n
                local art = not isolated and Held(bar, n, scene)
                if not art and (full or isolated) then art = STANDINS[(fixture + firstIcon - 2) % #STANDINS + 1] end
                if scene == "empty" and n % 2 == 0 then art = nil end
                cell.icon:SetTexture(art)
                cell.icon:SetShown(art ~= nil)
                K.Fit(cell, v, variant)
                K.Letters(cell, v)
                local L = R.ActionBarLibrary
                local bound = not isolated and L and GetBindingKey and L.KeyText(A.Binding(bar, n), bar.page and R.ActionButtons.Holds((bar.page - 1) * A.PER_BAR + n))
                cell.HotKey:SetText(bound or (not (options and options.realKeys) and (full or isolated)) and SAMPLE_KEYS[n] or "")
                cell.HotKey:SetShown(v.keyShow)
                cell.Count:SetText((full or isolated) and art and (n % 4 == 0 or scene == "charges" or isolated and scene == "chargesProc") and tostring(n % 5 + 1) or "")
                cell.Count:SetShown(v.countShow)
                cell.Name:SetText((full or isolated) and art and n == 2 and "Macro" or "")
                cell.Name:SetShown(v.nameShow)
                cell:SetAlpha((art or v.empties) and 1 or 0.35)   -- a hidden empty slot still shows where it is
                Pose(cell, v, art and scene or nil, n, isolated)
            end
        end
        K.Plate(parent, v)
        return A.Footprint(v)
    end
    return sample
end
