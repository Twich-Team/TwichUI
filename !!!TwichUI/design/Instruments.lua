-- Gameplay instrument surfaces and typography shared by the HUD and Design Studio.
local R = TwichUI
local D, C = R.DesignTheme, R.DesignComponents
local G = D.Tokens.geometry
local FRAME = "Gameplay/Databars/Frames/"
local GLYPH = "Gameplay/Databars/Glyphs/"

C.InstrumentStyle = {
    font = "bodySemibold", spacing = D.Tokens.spacing.xxs, padding = D.Tokens.spacing.sm, iconSize = G.iconSmall,
    alignment = "CENTER", border = "forged", opacity = 1,
}

-- A borderless instrument field inside the shoulder-free reading area.
-- The shared search service restores its toolbar offsets when dismissed.
function C.InstrumentSearch(ctx, host, box, edit, left, right)
    local height = math.min(20, host:GetHeight() - 4)
    local size = math.min(14, height)
    box:SetHeight(height)
    box:SetPoint("LEFT", host, "LEFT", left, 0)
    box:SetPoint("RIGHT", host, "RIGHT", -right, 0)
    box.bg:Hide()
    for _, edge in ipairs(box.line) do edge:Hide() end
    local glyph = box.magnifier or box:CreateTexture(nil, "ARTWORK")
    box.magnifier = glyph
    C.PaintInstrumentIcon(ctx, host, glyph, "forged_search", size, "accentText")
    glyph:SetPoint("LEFT", 0, 0)
    box.clear:SetHeight(height)
    for _, field in ipairs({ edit, box.hint }) do
        field:ClearAllPoints()
        field:SetPoint("TOPLEFT", box, "TOPLEFT", size + 5, 0)
        field:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -18, 0)
    end
    box.hint:SetText(box:GetWidth() < 205 and "Find…" or "Find NPCs or vendors…")
end

local function Color(ctx, role)
    return { ctx:Color(role) }
end

-- Each full-height canvas shares a bottom baseline with its neighbors. Only
-- the invariant spans can grow. UVs continue through every seam in physical px.
local TILE = 128
local ART = "Gameplay/Databars/Refinement/Frames/"
local EMBER = "Gameplay/Databars/LivingEmber/"
local TEMPERED = "Gameplay/Databars/TemperedAwakening/"
local finishes = { ["living-ember"] = EMBER, obsidian = "Gameplay/Databars/ObsidianForge/", tempered = TEMPERED }
local forgeParts = { connected_center = "center", connected_wing = "wing",
    connected_shoulder_left = "shoulder_left", connected_shoulder_right = "shoulder_right" }
local connected = { "connected_left", "connected_wing", "connected_shoulder_left", "connected_center",
    "connected_shoulder_right", "connected_wing", "connected_right" }
local flatRail = { "connected_left", "connected_wing", "connected_right" }
local straightRail = { "connected_wing", "connected_shoulder_left", "connected_center",
    "connected_shoulder_right", "connected_wing" }
local straightFlat = { "connected_wing" }
local floating = { "floating_left", "floating_span", "floating_right" }
local ribbon = { "ribbon_left", "ribbon_span", "ribbon_right" }

local function TintOf(texture)
    if texture and texture.GetVertexColor then
        local r, g, b = texture:GetVertexColor()
        if r and g and b then return ("%.2f,%.2f,%.2f"):format(r, g, b) end
    end
    return "unavailable"
end

local function Geometry(kind, width, height, ppu, center, flat, terminals, shift)
    if kind == "rail" then return { "rail" }, { width } end
    if kind == "connected" then
        local decorative = terminals == "decorative"
        local cap = decorative and D.SnapLength(height * .75, ppu) or 0
        if flat then
            if decorative then return flatRail, { cap, width - 2 * cap, cap } end
            return straightFlat, { width }
        end
        local left, right = D.SnapLength(height * 187/140, ppu), D.SnapLength(height * 184/140, ppu)
        local flat = D.SnapLength(center - left - right, ppu)
        local centerX = width / 2 + (shift or 0)
        local start = math.max(cap, math.min(width - left - flat - right - cap, centerX - left - flat / 2))
        local wing = D.SnapLength(start, ppu) - cap
        local otherWing = width - 2 * cap - wing - flat - left - right
        if decorative then return connected, { cap, wing, left, flat, right, otherWing, cap } end
        return straightRail, { wing, left, flat, right, otherWing }
    end
    local cap = C.SliceCap(width, height, kind == "ribbon" and .82 or .72, ppu)
    return kind == "ribbon" and ribbon or floating, { cap, width - 2 * cap, cap }
end

local function Assign(ctx, texture, key, repeatUV)
    local path = assert(D.Asset(key), key)
    local accepted
    if repeatUV then
        -- Automatic tile flags replace explicit UVs with logical dimensions in Forever.
        accepted = texture:SetTexture(path, "REPEAT", "REPEAT")
    else accepted = texture:SetTexture(path) end
    ctx.assets[key] = accepted == false and "rejected" or "assigned; visual check pending"
    return accepted ~= false
end

local function Layer(host, sub)
    local art = host:CreateTexture(nil, "BACKGROUND", nil, sub)
    if art.SetTexelSnappingBias then art:SetTexelSnappingBias(0) end
    if art.SetSnapToPixelGrid then art:SetSnapToPixelGrid(true) end
    return art
end

local function Shape(ctx, host, part, name, piece, finish)
    if part.name == name and part.finish == finish then return end
    part.name, part.piece, part.finish = name, piece, finish
    if part.masked then part.grain:RemoveMaskTexture(part.mask); part.masked = false end
    if piece then
        local body = finishes[finish] .. piece .. "_body"
        local detail = finish == "obsidian" and (piece == "center" or piece == "wing")
        if not (detail and D.Asset(body .. "_detail") and Assign(ctx, part.body, body .. "_detail")) then
            Assign(ctx, part.body, body)
        end
        -- The kit already contains the shaped body grain and channel alpha.
        return
    end
    local rail = name == "rail"
    Assign(ctx, part.body, rail and FRAME .. "quiet_rail_shade" or ART .. name .. "_body")
    if rail or not host.CreateMaskTexture or not part.grain.AddMaskTexture then return end
    local mask = part.mask or host:CreateMaskTexture()
    if not mask then return end
    part.mask = mask
    local key = ART .. name .. "_mask"
    local ok = mask:SetTexture(D.Asset(key), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    ctx.assets[key] = ok == false and "rejected" or "assigned; visual check pending"
    if ok == false then return end
    mask:ClearAllPoints()
    mask:SetAllPoints(part.body)
    part.grain:AddMaskTexture(mask)
    part.masked = true
end

local function RimLighting(rim, flipped, tint, alpha)
    local r, g, b = 1, 1, 1
    if tint then r, g, b = tint[1], tint[2], tint[3] end
    -- The reflected upper seam carries the brightest part of the old lower rim.
    -- Cool and mute that seam, keeping the original local glints along the slopes.
    -- Use the same screen-space grade on consecutive slices so their edges match.
    if flipped and rim.SetGradient and CreateColor then
        rim:SetVertexColor(1, 1, 1, 1)
        rim:SetGradient("VERTICAL", CreateColor(r * .54, g * .54, b * .54, alpha),
            CreateColor(r * .36, g * .33, b * .43, alpha))
        rim.relit = true
        return
    end
    if rim.relit then
        local white = CreateColor(1, 1, 1, 1)
        rim:SetGradient("VERTICAL", white, white)
        rim.relit = nil
    end
    if flipped then r, g, b = r * .36, g * .33, b * .43 end
    rim:SetVertexColor(r, g, b, alpha)
end

function C.InstrumentSurface(ctx, host)
    local face, parts, pulses = {}, {}, {}
    local function ClearPulses()
        for _, pair in pairs(pulses) do
            for _, slot in pairs(pair) do
                slot.art:Hide()
                slot.art:SetTexture(nil)
                slot.key = nil
            end
        end
    end
    local kind, style, center, flipped, flat, terminals, widths, count, tileKey, shift, edge, layoutPixels, track
    local lastW, lastH, lastScale
    local function Paint()
        local framed = kind and kind ~= "bare"
        if not framed and not parts[1] then count = 0; return end
        local w, h, ppu = host:GetWidth(), host:GetHeight(), D.PixelsPerUnit(host)
        if face.awakeningOwner and (lastW ~= w or lastH ~= h or lastScale ~= ppu) then
            face.awakeningOwner:CancelAwakening()
        end
        lastW, lastH, lastScale = w, h, ppu
        local names
        if framed then names, widths = Geometry(kind, w, h, layoutPixels or ppu, center, flat, terminals, shift) end
        count = names and #names or 0
        for i = count + 1, #parts do
            local p = parts[i]
            p.body:Hide(); p.grain:Hide(); p.rim:Hide()
            if p.otherRim then p.otherRim:Hide() end
            if p.plaque then p.plaque:Hide() end
            if p.channel then p.channel:Hide() end
            if p.topLip then p.topLip:Hide() end
            if p.awake then for _, texture in pairs(p.awake) do texture:Hide() end end
        end
        if not framed then return end
        local rail = kind == "rail"
        local material, border = style.material ~= "off", style.border ~= "off" and terminals ~= "borderless"
        local opacity = style.opacity * (track and style.backgroundOpacity or 1)
        local tint = track and style.backgroundTint
        local r, g, b = 1, 1, 1
        if tint then r, g, b = unpack(tint) end
        tileKey = "Materials/" .. (D.Materials[style.material] and style.material or "warm_charcoal_bronze")
        local x, topUV, bottomUV = 0, flipped and 1 or 0, flipped and 0 or 1
        if edge and kind == "connected" then
            -- The V4 scanlines at both edges are transparent and then partially
            -- covered. Start at the center of the first opaque scanline, on the
            -- screen-facing edge only. Body, rim and material mask share the UV.
            -- Tempered's screen-facing row is already opaque and contains
            -- its full upper bevel. Keep that row for automatic docking.
            local facingScreen = edge == "top" and flipped or edge == "bottom" and not flipped
            local inset = face.finish == "tempered" and facingScreen and 0 or 2.5 / 64
            if edge == "top" then topUV = flipped and 1 - inset or inset
            else bottomUV = flipped and inset or 1 - inset end
        end
        for i, name in ipairs(names) do
            local p = parts[i]
            if not p then
                p = { body = Layer(host, 0), grain = Layer(host, 1), rim = Layer(host, 2) }
                parts[i] = p
            end
            local piece = face.finish and forgeParts[name] or nil
            local ember = piece and face.finish == "living-ember"
            local tempered = piece and face.finish == "tempered"
            Shape(ctx, host, p, name, piece, face.finish)
            local width = widths[i]
            p.x = x
            local visible = width > 0 and h > 0
            local function Place(texture, below, height)
                texture:ClearAllPoints()
                texture:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", x, below)
                texture:SetSize(math.max(.001, width), math.max(.001, height))
            end
            Place(p.body, 0, h)
            p.topUV, p.bottomUV = topUV, bottomUV
            p.body:SetTexCoord(0, 1, topUV, bottomUV)
            if p.masked then p.mask:SetTexCoord(0, 1, topUV, bottomUV) end
            p.body:SetShown(visible and material)
            p.body:SetVertexColor(r, g, b)
            p.body:SetAlpha(opacity)
            local trimTint = not rail and style.trimColor
            local base = piece and finishes[face.finish] .. piece or ART .. name
            local neutral = trimTint and not ember and not tempered
            local key = rail and FRAME .. "quiet_rail_lip" or base .. (neutral and "_rim_neutral" or "_rim")
            local top = not track or style.topRim ~= "off"
            local bottom = not track or style.bottomRim ~= "off"
            local alpha = style.border == "quiet" and .58 or 1
            local trimHeight = rail and math.min(h, 3 / ppu) or h
            if kind == "connected" then
                if not p.otherRim then p.otherRim = Layer(host, 2) end
                local sculpted = name == "connected_center" or name:find("^connected_shoulder") ~= nil
                local facing = flipped and top or not flipped and bottom
                local opposite = flipped and bottom or not flipped and top
                local function Rim(art, asset, enabled, straightHalf)
                    if not asset then art:Hide(); return end
                    local uvTop, uvBottom, y, height = topUV, bottomUV, 0, h
                    -- The unsplit legacy wings and terminal caps own only
                    -- straight trim. Only those use a horizontal UV boundary.
                    if straightHalf ~= nil then
                        local lo, hi = math.min(topUV, bottomUV), math.max(topUV, bottomUV)
                        local cut = math.max(lo, math.min(hi, 44 / 64))
                        local a, b = straightHalf and lo or cut, straightHalf and cut or hi
                        uvTop, uvBottom = flipped and b or a, flipped and a or b
                        local length = bottomUV - topUV
                        height = h * (uvBottom - uvTop) / length
                        y = h * (bottomUV - uvBottom) / length
                    end
                    if art.asset ~= asset then Assign(ctx, art, asset); art.asset = asset end
                    Place(art, y, height)
                    art:SetTexCoord(0, 1, uvTop, uvBottom)
                    RimLighting(art, flipped and not piece, trimTint, alpha)
                    art:SetShown(visible and border and enabled and height > 0)
                end
                local central = name == "connected_center"
                local authored = tempered or (ember and not sculpted)
                local screen, world, ornament
                if central then
                    ornament = tempered and base .. "_ornament" or ember and base .. "_rim_complete" or key
                elseif sculpted then
                    local spatial = tempered and base or ember and base .. "_rim" or key
                    screen, world, ornament = spatial .. "_rail_screen_edge", spatial .. "_rail_world_edge", spatial .. "_ornament"
                elseif authored then
                    screen, world = base .. "_rail_screen_edge", base .. "_rail_world_edge"
                else
                    screen, world = key, key
                end
                local splitStraight = not sculpted and not authored
                p.key = screen or ornament
                if splitStraight then Rim(p.rim, screen, facing, false)
                else Rim(p.rim, screen, facing) end
                Rim(p.otherRim, world, opposite, splitStraight and true or nil)
                p.railScreen, p.railWorld = screen and p.rim or nil, world and p.otherRim or nil
                if ornament then
                    p.plaque = p.plaque or Layer(host, 2)
                    Rim(p.plaque, ornament, true)
                    p.ornament = p.plaque
                else
                    if p.plaque then p.plaque:Hide() end
                    p.ornament = nil
                end
            else
                if p.otherRim then p.otherRim:Hide() end
                if p.plaque then p.plaque:Hide() end
                p.ornament, p.railScreen, p.railWorld = nil, nil, nil
                if p.rim.asset ~= key then Assign(ctx, p.rim, key); p.rim.asset = key end
                p.key = key
                Place(p.rim, 0, trimHeight)
                p.rim:SetTexCoord(0, 1, topUV, bottomUV)
                p.rim:SetShown(visible and border and (rail and bottom or not rail and (top or bottom)))
                RimLighting(p.rim, flipped and not piece, trimTint, alpha)
            end
            if face.obsidian and piece and piece ~= "wing" then
                if not p.channel then p.channel = Layer(host, 3) end
                if p.channelPiece ~= piece then
                    Assign(ctx, p.channel, base .. "_channel_dormant")
                    p.channelPiece = piece
                end
                p.channel:SetAllPoints(p.body)
                p.channel:SetTexCoord(0, 1, topUV, bottomUV)
                p.channel:SetVertexColor(r, g, b)
                p.channel:SetAlpha(opacity)
                p.channel:SetShown(visible and material)
            elseif p.channel then p.channel:Hide() end
            local straightTop = rail and track and style.topRim == "on"
            if straightTop and not p.topLip then
                p.topLip = Layer(host, 2)
                Assign(ctx, p.topLip, FRAME .. "quiet_rail_lip")
            end
            if p.topLip then
                p.topLip:SetShown(straightTop and visible and border or false)
                if straightTop then
                    Place(p.topLip, h - trimHeight, trimHeight)
                    p.topLip:SetTexCoord(0, 1, 1, 0)
                    p.topLip:SetAlpha(alpha)
                end
            end

            -- A client without masks still gets the authored body through
            -- the chamfers. Restrict grain to the flat interior in that case.
            local inset = not rail and not p.masked
            local span = name == "connected_wing" or name == "connected_center" or name:find("_span$")
            local bottom = inset and D.SnapLength(h * .16, ppu) or 0
            local height = inset and (name == "connected_wing" and h * .27 or h * .64) or h
            if flipped then bottom = h - height - bottom end
            local draw = visible and material and not piece and (not inset or span ~= nil)
            p.grain:SetShown(draw)
            if draw then
                if p.tile ~= tileKey then Assign(ctx, p.grain, tileKey, true); p.tile = tileKey end
                Place(p.grain, bottom, height)
                local u = (x * ppu / TILE) % 1
                p.u, p.v = width * ppu / TILE, height * ppu / TILE
                p.grain:SetTexCoord(u, u + p.u, 0, p.v)
                p.grain:SetAlpha(opacity * (style.gradient == "off" and 1 or rail and .28 or .32))
                if style.gradient == "cool" then
                    local cr, cg, cb = ctx:Color("focus")
                    p.grain:SetVertexColor(cr * r, cg * g, cb * b)
                else p.grain:SetVertexColor(r, g, b) end
            end
            x = x + width
        end
    end
    ctx:Bind(host, Paint)
    function face:Set(nextKind, nextStyle, centerWidth, reflected, flush, terminalStyle, centerShift, contactEdge, geometryPixels, barFace, railMaterial)
        local finish = nextKind == "connected" and finishes[railMaterial] and railMaterial or nil
        local obsidian = finish == "obsidian"
        local nextTerminals = nextKind == "connected" and (terminalStyle or "decorative") or nil
        if self.awakeningOwner and (kind ~= nextKind or flipped ~= reflected or center ~= centerWidth
            or self.finish ~= finish or flat ~= flush or edge ~= contactEdge or shift ~= centerShift
            or terminals ~= nextTerminals or layoutPixels ~= geometryPixels) then
            self.awakeningOwner:CancelAwakening()
        end
        self.finish, self.obsidian = finish, obsidian
        kind, style, center, flipped, flat, shift, edge = nextKind, nextStyle, centerWidth, reflected, flush, centerShift, contactEdge
        layoutPixels, track = geometryPixels, barFace
        terminals = nextTerminals
        Paint()
    end
    function face:ClearAwakening()
        self.emberLight, self.temperedHeat = nil, nil
        ClearPulses()
        for _, p in ipairs(parts) do
            if p.awake then for _, texture in pairs(p.awake) do texture:Hide() end end
        end
    end
    local function Effect(p, id)
        p.awake = p.awake or {}
        if p.awake[id] then return p.awake[id] end
        local art = Layer(host, 3)
        local assets = R.Experience and R.Experience.Assets
        local spec = assets and assets.Get("databars.awakening." .. id)
        if spec then art:SetTexture(assets.Path(spec)); art:SetBlendMode(spec.blend) end
        p.awake[id] = art
        return art
    end
    local function Pulse(p, pair, index, key, alpha, color)
        local slot = pair[index]
        if not key or alpha <= 0 then
            if slot then slot.art:Hide() end
            return
        end
        if not slot then
            slot = { art = Layer(host, 4) }
            pair[index] = slot
        end
        local art = slot.art
        if slot.key ~= key then
            local assets = R.Experience.Assets
            local spec = assets.Get(key)
            slot.key = nil
            if not spec or art:SetTexture(assets.Path(spec)) == false then art:Hide(); return end
            art:SetBlendMode(spec.blend)
            art:SetAllPoints(p.body)
            art:SetTexCoord(0, 1, p.topUV, p.bottomUV)
            slot.key = key
        end
        art:SetVertexColor(unpack(color))
        art:SetAlpha(alpha)
        art:Show()
    end
    local function ObsidianPulse(state, color, strength)
        for i = 1, count do
            local p = parts[i]
            if p.piece and p.piece ~= "wing" then
                local pair = pulses[p.piece]
                if not pair then pair = {}; pulses[p.piece] = pair end
                local light = p.body:IsShown() and strength * p.body:GetAlpha() or 0
                Pulse(p, pair, 1, state.previous[p.piece], light * (1 - state.mix), color)
                Pulse(p, pair, 2, state.following[p.piece], light * state.mix, color)
            end
        end
    end
    function face:DrawTempered(state, strength, handle)
        local F = R.Experience.Effects
        self.temperedHeat = 0
        for i = 1, count do
            local p = parts[i]
            if p.ornament then
                local opacity = p.ornament:IsShown() and strength * p.ornament:GetAlpha() or 0
                local function Draw(slot, key, alpha)
                    local art = F.SurfaceTexture(handle, host, i * 2 + slot, alpha > 0 and key or nil, 3 + slot)
                    if not art then return end
                    art:SetAllPoints(p.ornament)
                    art:SetTexCoord(0, 1, p.topUV, p.bottomUV)
                    art:SetAlpha(alpha)
                    art:Show()
                    self.temperedHeat = self.temperedHeat + alpha
                end
                Draw(0, state.previous[p.piece], opacity * (1 - state.mix))
                Draw(1, state.following[p.piece], opacity * state.mix)
            end
        end
    end
    function face:DrawLivingEmber(state, strength, handle)
        local F = R.Experience.Effects
        for _, slot in pairs(handle.slots) do slot.texture:Hide() end
        self.emberLight = 0
        if state.time <= 0 or state.time >= 1.2 or strength <= 0 then return end
        local function Art(slot, key, alpha, level)
            if not key or alpha <= 0 then return end
            local art = F.SurfaceTexture(handle, host, slot, key, level)
            if not art then return end
            art:SetAlpha(alpha)
            art:Show()
            self.emberLight = self.emberLight + alpha
            return art
        end
        local left, centerPart, right
        for i = 1, count do
            local p = parts[i]
            if p.piece and p.piece ~= "wing" and p.body:IsShown() then
                local part = p.piece
                if part == "shoulder_left" then left = p
                elseif part == "center" then centerPart = p
                else right = p end
                local function Map(channel, index, frame, alpha, sublevel)
                    local art = Art(index, frame[channel][part], alpha * strength * p.body:GetAlpha(), sublevel)
                    if art then
                        art:SetAllPoints(p.body)
                        art:SetTexCoord(0, 1, p.topUV, p.bottomUV)
                    end
                end
                local slot = part == "shoulder_left" and 0 or part == "center" and 4 or 8
                Map("heat", slot + 1, state.previous, 1 - state.mix, 3)
                Map("heat", slot + 2, state.following, state.mix, 3)
                Map("magic", slot + 3, state.previous, 1 - state.mix, 4)
                Map("magic", slot + 4, state.following, state.mix, 4)
            end
        end
        if not (left and centerPart and right) then return end
        local world = flipped and -1 or 1
        local h = centerPart.body:GetHeight()
        local lip = flipped and .06 or .94
        local leftJoin, rightJoin = centerPart.x, right.x
        local midpoint = (leftJoin + rightJoin) / 2
        local function Sprite(slot, name, x, offset, w, height, alpha)
            local art = Art(slot, "databars.living-ember." .. name, strength * alpha * centerPart.body:GetAlpha(), 5)
            if not art then return end
            art:ClearAllPoints()
            art:SetPoint("CENTER", host, "BOTTOMLEFT", x, h * (lip + world * offset))
            art:SetSize(h * w, h * height)
            art:SetTexCoord(0, 1, flipped and 1 or 0, flipped and 0 or 1)
        end
        Sprite(13, "forge_shoulder_glint", leftJoin, -.15, .69, .69, state.shoulder)
        Sprite(14, "forge_shoulder_glint", rightJoin, -.15, .69, .69, state.shoulder)
        Sprite(15, "forge_core_glint", midpoint, -.12, 1.16, 1.16, state.core)
        local drift = state.drift
        Sprite(16, "forge_wisp_left", leftJoin + h * (.25 * drift - .28), .12 * drift, 1.90, .95, state.wisp)
        Sprite(17, "forge_wisp_right", rightJoin - h * (.25 * drift - .28), .12 * drift, 1.90, .95, state.wisp)
        for i = 1, handle.particles do
            local life = (state.time - .260 - (i - 1) * .013) / .510
            if life > 0 and life < 1 then
                local age = life * (2 - life)
                local x = i % 2 == 1 and leftJoin + h * age * .9 or rightJoin - h * age * .9
                local offset = .46 + (i - 1) * .045
                local size = .11 + (i % 4) * .01
                local key = state.motes[(i - 1) % #state.motes + 1]
                local art = Art(17 + i, key, strength * math.sin(math.pi * life) * centerPart.body:GetAlpha(), 5)
                if art then
                    art:ClearAllPoints()
                    art:SetPoint("CENTER", host, "BOTTOMLEFT", x, h * (lip + world * age * offset))
                    art:SetSize(h * size, h * size)
                end
            end
        end
    end
    function face:DrawAwakening(state, color, strength)
        if not count or state.time == 0 or state.time >= .85 or not style then self:ClearAwakening(); return end
        if self.obsidian then
            if state.previous then ObsidianPulse(state, color, strength) end
            return
        end
        local left, right
        for i = 1, count do
            local p = parts[i]
            local belongs = p.name == "connected_center" or p.name:find("^connected_shoulder")
                or p.name:find("^floating_") or p.name:find("^ribbon_")
            if belongs then left, right = left or p.x, p.x + p.body:GetWidth() end
        end
        if not left or right <= left then self:ClearAwakening(); return end
        local travel = state.travel * (right - left) / 2
        -- Light walks in the exact coordinate space shared by the shoulder and
        -- center slices, while masks inherit the same orientation and UV crop.
        for i = 1, count do
            local p = parts[i]
            if p.x >= left and p.x < right then
                local rim = p.ornament or p.rim
                local onRim = rim:IsShown()
                local w, h = p.body:GetWidth(), p.body:GetHeight()
                local midpoint = p.x + w / 2
                local wave = math.max(0, 1 - math.min(math.abs(midpoint - left - travel), math.abs(midpoint - right + travel))
                    / math.max(h, w * .68))
                local shoulder = p.name:find("_shoulder_") or p.name:find("_left$") or p.name:find("_right$")
                local layer = Effect(p, "rim")
                layer:SetAllPoints(rim)
                layer:SetTexture(rim:GetTexture())
                local leftUV, topUV, _, bottomUV, rightUV = rim:GetTexCoord()
                layer:SetTexCoord(leftUV, rightUV, topUV, bottomUV)
                layer:SetBlendMode("ADD")
                layer:SetVertexColor(unpack(color))
                local edgeLight = onRim and strength * (.36 * state.sweep * wave + .22 * state.filament
                    + (shoulder and .26 * state.kindle or .24 * state.resolve)) or 0
                layer:SetAlpha(edgeLight); layer:SetShown(edgeLight > 0)
                local function Masked(id, alpha, x, y, width, height)
                    if not p.masked or alpha <= 0 or width <= 0 then
                        if p.awake[id] then p.awake[id]:Hide() end
                        return
                    end
                    local texture = Effect(p, id)
                    if texture.awakeningMask ~= p.mask and texture.AddMaskTexture then
                        if texture.awakeningMask then texture:RemoveMaskTexture(texture.awakeningMask) end
                        texture:AddMaskTexture(p.mask)
                        texture.awakeningMask = p.mask
                    end
                    if not texture.awakeningMask then return end
                    texture:ClearAllPoints()
                    texture:SetPoint("CENTER", p.body, "BOTTOMLEFT", x, y)
                    texture:SetSize(width, height)
                    texture:SetVertexColor(unpack(color))
                    texture:SetAlpha(alpha * strength)
                    texture:Show()
                end
                local lipY = h * (flipped and .77 or .23)
                Masked("reveal_veil", p.body:IsShown() and .07 * state.veil or 0, w / 2, h / 2, w, h)
                Masked("kindle_point", shoulder and onRim and .45 * state.kindle or 0, w / 2, lipY, h * .48, h * .48)
                Masked("rim_sweep_gradient", onRim and .36 * state.sweep * wave or 0, w / 2, lipY, w, h * .20)
                Masked("filament_long", onRim and .20 * state.filament or 0, w / 2, lipY, w, h * .45)
                Masked("micro_glint", not shoulder and onRim and .42 * state.resolve or 0, w / 2, lipY, h * .55, h * .44)
            elseif p.awake then
                for _, texture in pairs(p.awake) do texture:Hide() end
            end
        end
    end
    function face:Details()
        if not count or count == 0 then return {} end
        local first, ppu = parts[1], D.PixelsPerUnit(host)
        local info = { kind = kind, flipped = flipped, flat = flat, terminals = terminals, edge = edge, pieces = {}, ppu = ppu,
            material = style.material ~= "off" and (self.obsidian and "Obsidian Forge"
                or self.finish == "living-ember" and "Living Ember"
                or self.finish == "tempered" and "Tempered" or tileKey),
            materialPath = self.finish and first.body:GetTexture() or first.grain:GetTexture(),
            trim = first.rim:IsShown() and first.key, emberLight = self.emberLight or 0, temperedHeat = self.temperedHeat or 0,
            path = first.rim:GetTexture(), tint = TintOf(first.rim), repeatsX = 0, cap = 0, rightCap = 0 }
        for i = 1, count do
            local p = parts[i]
            local piece = { name = p.name, width = p.body:GetWidth(), height = p.body:GetHeight(),
                rim = p.key, path = p.rim:GetTexture(), trimShown = p.rim:IsShown(), tint = TintOf(p.rim), masked = p.masked == true,
                maskCount = p.grain.GetNumMaskTextures and p.grain:GetNumMaskTextures(),
                screenRim = p.railScreen and p.railScreen:IsShown(),
                worldRim = p.railWorld and p.railWorld:IsShown(),
                ornament = p.ornament and p.ornament:IsShown(),
                ornamentPath = p.ornament and p.ornament:GetTexture(),
                ornamentTint = p.ornament and TintOf(p.ornament),
                ornamentOpacity = p.ornament and p.ornament:GetAlpha(),
                ornamentUV = p.ornament and { p.ornament:GetTexCoord() },
                ornamentBounds = p.ornament and { p.ornament:GetWidth(), p.ornament:GetHeight(), p.x } }
            if p.piece then
                piece.body = p.body:GetTexture()
                piece.channel = p.channel and p.channel:IsShown() and p.channel:GetTexture()
                piece.pulse = 0
                for _, slot in pairs(pulses[p.piece] or {}) do
                    if slot.art:IsShown() then piece.pulse = piece.pulse + slot.art:GetAlpha() end
                end
            end
            if p.grain:IsShown() then
                local left, top, _, _, right, _, _, bottom = p.grain:GetTexCoord()
                piece.readback = right ~= nil and bottom ~= nil
                piece.u, piece.v = right and right - left or p.u, bottom and bottom - top or p.v
                piece.grainHeight = p.grain:GetHeight()
                info.repeatsX, info.repeatsY = info.repeatsX + piece.u, piece.v
            end
            info.pieces[i] = piece
        end
        if kind == "connected" and terminals ~= "decorative" then
            info.center = info.pieces[(count + 1) / 2].width
        elseif count > 1 then
            info.cap, info.rightCap = info.pieces[1].width, info.pieces[count].width
            info.center = info.pieces[(count + 1) / 2].width
        else info.lip = first.rim:GetHeight() end
        return info
    end
    function face:ConnectedCenter()
        if kind ~= "connected" or flat then return end
        for i = 1, count do
            if parts[i].name == "connected_center" then return parts[i].body:GetCenter() end
        end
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
    local function Illuminate(state, snap)
        local light = C.LIGHT_STATES[state] or C.LIGHT_STATES.dormant
        local settings = R.Experience.Resolve and R.Experience.Resolve()
        local strength = settings and settings.illumination or 1
        local point = anchor and anchor:IsShown() and anchor or marker and marker:IsShown() and marker or host
        local extent = math.min(host:GetHeight(), host:GetWidth(),
            D.SnapLength(point:GetHeight() * 1.28, D.PixelsPerUnit(host)))
        wash:ClearAllPoints()
        wash:SetPoint("CENTER", point)
        wash:SetSize(extent, extent)
        if state == "warning" then wash:SetVertexColor(ctx:Color("warning"))
        elseif state == "critical" then wash:SetVertexColor(LightColor("ember"))
        else wash:SetVertexColor(LightColor("champagne")) end
        local alpha = light.mix * (state == "hover" and .14 or .21) * strength
        if anchor and point == host then alpha = 0 end
        if snap then fader:Set(alpha) else ctx:Motion(fader, alpha, "hover") end
    end
    return Illuminate, wash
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

function C.SupplementalGlyph(key, size, tint)
    if type(key) ~= "string" then return end
    local name = key:match("^forged_([a-z_]+)$")
    if name then return D.SizedAsset("Gameplay/Databars/Supplemental/Glyphs/" .. name .. (tint and "_neutral" or "_gold"), size) end
end

function C.PaintInstrumentIcon(ctx, host, texture, icon, size, tint, fallback, finish)
    local px = size * D.PixelsPerUnit(host)
    texture:SetSize(size, size)
    texture:SetVertexColor(1, 1, 1, 1)
    if icon == "off" then texture:Hide(); return nil, "off" end
    local function ColorIcon()
        if type(tint) == "table" then texture:SetVertexColor(unpack(tint))
        elseif tint then texture:SetVertexColor(ctx:Color(tint)) end
    end
    if type(icon) == "string" and icon:match("^[a-z_]+$") then
        local supplemental = C.SupplementalGlyph(icon, px, tint)
        local variant = tint and "neutral" or finish == "brass" and "brass" or "gold"
        local prefix = variant == "gold" and "Gameplay/Databars/Refinement/Glyphs/" or GLYPH
        local key = supplemental or D.SizedAsset(prefix .. icon .. "_" .. variant, px)
        local path = D.Asset(key)
        if path then
            local ok = texture:SetTexture(path)
            ctx.assets[key] = ok == false and "rejected" or "assigned; visual check pending"
            if ok ~= false then
                texture:SetTexCoord(0, 1, 0, 1)
                ColorIcon()
                texture:Show()
                return key, variant
            end
        end
    end
    if type(icon) == "string" and R.Icons and R.Icons.Get(icon) then
        local drawn = R.Icons.Apply(texture, icon, size)
        ColorIcon()
        texture:Show()
        return drawn or icon, "registry"
    end
    if type(icon) == "string" then
        local key = D.SizedAsset(icon, px)
        local path = D.Asset(key)
        if path and texture:SetTexture(path) ~= false then
            texture:SetTexCoord(0, 1, 0, 1)
            ColorIcon()
            texture:Show()
            return key, "authored"
        end
    end
    local file = NativeFile(icon)
    if file and texture:SetTexture(file) ~= false then
        texture:SetTexCoord(.06, .94, .06, .94)
        ColorIcon()
        texture:Show()
        return file, "native"
    end
    if fallback and fallback ~= icon then
        return C.PaintInstrumentIcon(ctx, host, texture, fallback, size, tint, nil, finish)
    end
    texture:Hide()
    return nil, icon and "unresolved" or "none"
end

function C.InstrumentIconDetails(host, icon, key, variant, reason)
    return { key = key, variant = variant, path = icon:GetTexture(), tint = TintOf(icon),
        pixels = (icon:GetWidth() or 0) * D.PixelsPerUnit(host), reason = icon:IsShown() and "shown" or reason or variant }
end

function C.InstrumentProgress(ctx, host, custom, height)
    local materials = R.StatusBarMaterials
    local capped = not (custom or materials)
    local track, bar = C.Progress(ctx, host, 1, height or G.iconSmall, Color(ctx, "frameAccent"), 0, false,
        capped and ART .. "satin" or nil)
    function track:Paint(value, fill, provider, tint)
        local progression = provider == "xp" or provider == "watched_reputation" or provider == "currency"
        local material = fill or (progression and "gilded_enamel" or provider == "memory" and "refined_satin" or "forged_satin")
        if materials and track.SetMaterial and materials.Path(material) and self.fillPath ~= material then
            track:SetMaterial(material)
            self.fillPath = material
        elseif custom and not (materials and materials.Path(material)) and self.fillPath ~= fill then
            if track.SetMaterial then track:SetMaterial(nil) end
            bar:SetStatusBarTexture(fill == "Blizzard" and [[Interface\TargetingFrame\UI-StatusBar]] or D.Asset(fill))
            self.fillPath = fill
        end
        if bar:GetValue() ~= value then bar:SetValue(value) end
        if self.provider ~= provider or self.tint ~= tint then
            local function PaintColor(...)
                if capped then self:TintFill(...) else bar:SetStatusBarColor(...) end
            end
            if tint then PaintColor(unpack(tint))
            else PaintColor(LightColor(provider == "xp" and "satinViolet" or "satinJade")) end
            self.provider, self.tint = provider, tint
        end
        bar:SetShown(value > 0)
    end
    function track:Reading()
        local details = self:ReviewDetails()
        return bar:GetValue(), details.fill, bar:IsShown(), details
    end
    return track
end

function C.InstrumentDivider(ctx, host)
    local art = C.Art(ctx, host, FRAME .. "separator_trim", "ARTWORK")
    art:SetAllPoints()
    local style
    local function Paint()
        local tint = style and style.trimColor
        if tint then art:SetVertexColor(tint[1], tint[2], tint[3]) else art:SetVertexColor(1, 1, 1) end
        art:SetAlpha(style and style.border == "off" and 0 or .36 * (style and style.opacity or 1))
    end
    function art:SetInstrumentStyle(nextStyle) style = nextStyle; Paint() end
    ctx:Bind(host, Paint)
    return art
end
