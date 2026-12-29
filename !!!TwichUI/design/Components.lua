-- Shared native candidate component factories; all appearance comes from the explicit theme context.
local R = TwichUI
local D = R.DesignTheme
local C = {}
R.DesignComponents = C
local G = D.Tokens.geometry

function C.Frame(ctx, kind, parent, name, template)
    local f = CreateFrame(kind or "Frame", name, parent, template)
    ctx.frames = ctx.frames + 1
    return f
end

local function SetArt(ctx, texture, key, tile)
    local path = assert(D.Asset(key), key)
    local result
    if tile then result = texture:SetTexture(path, "REPEAT", "REPEAT")
    else result = texture:SetTexture(path) end
    ctx.assets[key] = result == false and "rejected" or (result == true and "accepted" or "assigned; visual check pending")
end

function C.Art(ctx, parent, key, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    SetArt(ctx, t, key)
    return t
end

-- The editor glyphs have nominal square art inside POT storage. Their source
-- manifest specifies nearest physical size (ties larger) and a cropped region
-- for 12/24px variants. The existing SizedAsset policy is for other artwork.
local editorSizes = { 12, 16, 24, 32 }
function C.EditorGlyphSpec(id, physicalSize)
    if type(id) ~= "string" or type(physicalSize) ~= "number" or physicalSize ~= physicalSize or physicalSize <= 0 then return end
    local nominal = editorSizes[1]
    for i = 2, #editorSizes do
        local candidate = editorSizes[i]
        if math.abs(physicalSize - candidate) <= math.abs(physicalSize - nominal) then nominal = candidate end
    end
    local key = "Editor/" .. id .. "_" .. nominal
    if not D.Asset(key) then return end
    local inset = (nominal == 12 or nominal == 24) and .125 or 0
    return key, nominal, inset
end

function C.PaintEditorGlyph(ctx, texture, parent, id, logicalSize, role)
    local ppu = D.PixelsPerUnit(parent)
    local key, nominal, inset = C.EditorGlyphSpec(id, logicalSize * ppu)
    if not key then
        texture:SetTexture(nil)
        texture:SetTexCoord(0, 1, 0, 1)
        return false
    end
    SetArt(ctx, texture, key)
    texture:SetTexCoord(inset, 1 - inset, inset, 1 - inset)
    local size = D.SnapLength(logicalSize, ppu)
    texture:SetSize(size, size)
    texture:SetVertexColor(ctx:Color(role or "bodyText"))
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(true) end
    return true, nominal
end

-- Consumers keep the ordinary button text, hit target and input state.
-- Rebinding this region always resets UV coordinates and semantic tint.
function C.EditorGlyph(ctx, parent, id, logicalSize, role)
    local texture = parent:CreateTexture(nil, "OVERLAY")
    local function Paint()
        return C.PaintEditorGlyph(ctx, texture, parent, id, logicalSize, role)
    end
    ctx:Bind(parent, Paint)
    return texture, function(nextID, nextRole)
        id, role = nextID, nextRole or role
        return Paint()
    end
end

function C.Text(ctx, parent, role, label, color)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetJustifyH("LEFT")
    ctx:Bind(parent, function() ctx:Font(fs, role, color) end)
    fs:SetText(label or "")
    return fs
end

-- Semantic artwork for evaluation, readiness and validation. Pair with a
-- concise label or tooltip; the shape and color both communicate the state.
local statusColors={success="success",failure="error",pending="warning",unknown="supportText",warning="warning"}
function C.StatusIcon(ctx,parent,state,size)
    local icon=parent:CreateTexture(nil,"OVERLAY")
    size=size or 18
    local function Paint()
        SetArt(ctx,icon,"Controls/status_"..state)
        icon:SetVertexColor(ctx:Color(statusColors[state]))
        local snapped=D.SnapLength(size,D.PixelsPerUnit(parent))
        icon:SetSize(snapped,snapped)
        if icon.SetTexelSnappingBias then icon:SetTexelSnappingBias(0) end
        if icon.SetSnapToPixelGrid then icon:SetSnapToPixelGrid(true) end
    end
    state=statusColors[state] and state or "unknown"
    function icon:SetStatus(nextState)
        state=statusColors[nextState] and nextState or "unknown"
        Paint()
    end
    ctx:Bind(parent,Paint)
    return icon
end

function C.TextWidth(fs)
    local ok, width = pcall(fs.GetUnboundedStringWidth, fs)
    if not ok or type(width) ~= "number" then width = fs:GetStringWidth() end
    return math.ceil(width or 0)
end

function C.Fill(ctx, parent, role, alpha, layer)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetAllPoints()
    local painted
    ctx:Bind(parent, function()
        -- A repaint keeps the opacity the owner set since: in the client a vertex color's alpha and the region's alpha
        -- are one value, so repainting a hidden hover fill would otherwise light it up.
        local keep = painted and t:GetAlpha()
        painted = true
        -- a window with its own materials may paint the fill itself (the client lightens flat dark colors)
        if not (ctx.fill and ctx:fill(t, role, alpha or 1)) then
            local r, g, b = ctx:Color(role)
            t:SetColorTexture(r, g, b, alpha or 1)
        end
        if keep then t:SetAlpha(keep) end
    end)
    return t
end

function C.Material(ctx, parent, material, opacity)
    local surface = opacity or "window"
    local backing
    if surface ~= "gameplayOverlay" then backing = C.Fill(ctx, parent, surface == "window" and "windowBackground" or "panelBackground", 1) end
    local texture = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
    texture:SetAllPoints()
    ctx:Bind(parent, function()
        SetArt(ctx, texture, "Materials/" .. (material or ctx:Get("material.window")), true)
        texture:SetHorizTile(true)
        texture:SetVertTile(true)
        local strength = ctx.materialStrength and ctx.materialStrength[surface] or 1
        texture:SetAlpha(ctx:Get("opacity." .. surface) * strength)
        local shade = surface == "window" and .83 or .94
        texture:SetVertexColor(shade, shade, shade)
    end)
    return texture, backing
end

-- Fixed size corner canvases; rails anchor between neighboring corners and stretch on one axis.
function C.Border(ctx, parent, cornerSize)
    local corners, rails = {}, {}
    local points = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
    for i, key in ipairs({ "ul", "ur", "ll", "lr" }) do
        local t = C.Art(ctx, parent, "Frames/corner_" .. key, "BORDER", 2)
        local size = cornerSize or G.windowSliceLogical
        t:SetSize(size, size)
        t:SetPoint(points[i], parent, points[i])
        corners[i] = t
    end
    local function Rail(key, a, ap, b, bp)
        local t = C.Art(ctx, parent, "Frames/edge_" .. key, "BORDER", 1)
        t:SetPoint("TOPLEFT", a, ap)
        t:SetPoint("BOTTOMRIGHT", b, bp)
        rails[#rails + 1] = t
    end
    Rail("top", corners[1], "TOPRIGHT", corners[2], "BOTTOMLEFT")
    Rail("bottom", corners[3], "TOPRIGHT", corners[4], "BOTTOMLEFT")
    Rail("left", corners[1], "BOTTOMLEFT", corners[3], "TOPRIGHT")
    Rail("right", corners[2], "BOTTOMLEFT", corners[4], "TOPRIGHT")
    return corners, rails
end

function C.Panel(ctx, parent, framed, material, opacity)
    local f = C.Frame(ctx, "Frame", parent)
    C.Material(ctx, f, material, opacity or (framed and "window" or "panel"))
    if framed then C.Border(ctx, f) end
    return f
end

-- Quiet, opaque floating surfaces for menus, tooltips and small popovers.
function C.Floating(ctx, parent, existing, variant)
    local f=existing or C.Frame(ctx,"Frame",parent)
    if variant == "instrument" then
        local material, backing = C.Material(ctx, f, D.DefaultMaterial, "tooltip")
        local corners, rails = C.Border(ctx, f, G.instrumentCorner)
        local function Layout()
            local scale = D.PixelsPerUnit(f)
            local size = D.SnapLength(G.instrumentCorner, scale)
            local inset = D.SnapLength(1, scale)
            for _, art in ipairs(corners) do art:SetSize(size, size) end
            for _, art in ipairs({ backing, material }) do
                art:ClearAllPoints()
                art:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -inset)
                art:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, inset)
            end
            f.surfaceCorner = size
        end
        f.surfaceAsset, f.surfaceMaterial = "Frames/corner_ul", "Materials/" .. D.DefaultMaterial
        f.surfaceBorder = { corners[1], corners[2], corners[3], corners[4], rails[1], rails[2], rails[3], rails[4] }
        f:HookScript("OnShow", Layout)
        Layout()
        return f
    end
    -- The authored rim has transparent chamfers and an antialiased outer edge.
    -- Keep the opaque backing and material inside that silhouette. The eight
    -- rim slices stay fixed at the corners as the surface grows.
    local backing=C.Fill(ctx,f,"inputBackground",1,"BACKGROUND")
    local material=f:CreateTexture(nil,"BACKGROUND",nil,1)
    SetArt(ctx,material,"Materials/charcoal_panel",true)
    material:SetHorizTile(true);material:SetVertTile(true)
    material:SetVertexColor(.72,.72,.72);material:SetAlpha(ctx.materialStrength and .06 or .5)
    local interior={backing,material}
    local cutsX,cutsY={0,12/256,244/256,1},{0,12/64,52/64,1}
    local pieces={}
    for y=1,3 do for x=1,3 do
        if x~=2 or y~=2 then
            local art=C.Art(ctx,f,"Controls/button_neutral","BORDER",2)
            art:SetTexCoord(cutsX[x],cutsX[x+1],cutsY[y],cutsY[y+1])
            art:SetVertexColor(.94,.89,.80)
            if art.SetTexelSnappingBias then art:SetTexelSnappingBias(0) end
            if art.SetSnapToPixelGrid then art:SetSnapToPixelGrid(true) end
            pieces[#pieces+1]={art=art,x=x,y=y}
        end
    end end
    local function Layout()
        local ppu=D.PixelsPerUnit(f)
        local corner=D.SnapLength(6,ppu)
        local offsets={0,corner,-corner,0}
        for _,piece in ipairs(pieces) do
            local art,x,y=piece.art,piece.x,piece.y
            art:ClearAllPoints()
            local function Point(point,ix,iy)
                art:SetPoint(point,f,(iy<=2 and "TOP" or "BOTTOM")..(ix<=2 and "LEFT" or "RIGHT"),offsets[ix],-offsets[iy])
            end
            Point("TOPLEFT",x,y);Point("BOTTOMRIGHT",x+1,y+1)
        end
        -- At half the corner slice, all four chamfers are safely inside the
        -- painted rim. Derive both interior layers from the same snapped geometry.
        local inset=corner/2
        for _,texture in ipairs(interior) do
            texture:ClearAllPoints()
            texture:SetPoint("TOPLEFT",f,"TOPLEFT",inset,-inset)
            texture:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-inset,inset)
        end
        f.surfaceCorner=corner
    end
    f.surfaceBorder=pieces;f.surfaceAsset="Controls/button_neutral"
    f:HookScript("OnSizeChanged",Layout);f:HookScript("OnShow",Layout);Layout()
    return f
end

-- The registered popup owner is independent of the underlying clipping parent.
-- All interactive floating surfaces occupy the gallery's stratum with stable
-- nesting levels, while explanatory tooltips have their own higher stratum.
function C.FloatingOwner(anchor)
    local f = anchor
    while f and f ~= UIParent do
        if f.designFloatingKind then return f end
        f = f:GetParent()
    end
end

function C.FloatingSpace(popup, anchor, gap)
    gap = gap or 4
    local scale = popup:GetEffectiveScale()
    local relative = anchor:GetEffectiveScale() / scale
    local screenScale = UIParent:GetEffectiveScale() / scale
    local w,h = UIParent:GetWidth()*screenScale, UIParent:GetHeight()*screenScale
    local bottom, top, left, right = anchor:GetBottom(),anchor:GetTop(),anchor:GetLeft(),anchor:GetRight()
    return w,h, top and math.max(0,h-top*relative-gap) or h, bottom and math.max(0,bottom*relative-gap) or h,
        left and math.max(0,left*relative-gap) or w, right and math.max(0,w-right*relative-gap) or w
end

function C.PlaceFloating(popup, anchor, side, gap)
    gap = gap or 4
    local _,_,above,below,left,right = C.FloatingSpace(popup, anchor, gap)
    if not side then side = below < popup:GetHeight() and above > below and "above" or "below" end
    popup:ClearAllPoints(); popup:SetClampedToScreen(true)
    if side == "above" then popup:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, gap)
    elseif side == "right" then popup:SetPoint("TOPLEFT", anchor, "TOPRIGHT", gap, 0)
    elseif side == "left" then popup:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -gap, 0)
    else popup:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -gap) end
    return side
end

-- Keeps an already placed popup inside the window that owns it, moving it (never resizing it) off any edge it
-- crosses. A popup larger than the window, or one owned by the screen itself, is left to the screen clamp.
function C.KeepInside(popup, anchor, host, side, gap)
    if not host or host == UIParent or not host:GetLeft() or not anchor:GetLeft() then return end
    gap = gap or 4
    local scale = popup:GetEffectiveScale()
    local a, h = anchor:GetEffectiveScale() / scale, host:GetEffectiveScale() / scale
    local left, right, top, bottom = anchor:GetLeft() * a, anchor:GetRight() * a, anchor:GetTop() * a, anchor:GetBottom() * a
    -- a comfortable margin: more at the bottom, where the window has its own footer
    local hl, hr, ht, hb = host:GetLeft() * h + 10, host:GetRight() * h - 10, host:GetTop() * h - 10, host:GetBottom() * h + 40
    local width, height = popup:GetWidth(), popup:GetHeight()
    if width > hr - hl or height > ht - hb then return end
    local x, y = left, bottom - gap
    if side == "above" then y = top + gap + height
    elseif side == "right" then x, y = right + gap, top
    elseif side == "left" then x, y = left - gap - width, top end
    local cx, cy = math.max(hl, math.min(hr - width, x)), math.max(hb + height, math.min(ht, y))
    if cx == x and cy == y then return end
    popup:ClearAllPoints()
    popup:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", cx - left, cy - bottom)
end

-- Places a popup that hangs from `anchor` so that it leaves `avoid` (screen pixels: left, right, top, bottom, the
-- thing being edited) visible: under the control when that is clear, otherwise to either side of it or below it.
-- Returns false when it has nothing to work with, leaving the popup where it was.
function C.PlaceClear(popup, anchor, host, avoidLeft, avoidRight, avoidTop, avoidBottom, rightLimit)
    if not avoidLeft or not host or host == UIParent or not host:GetLeft() or not anchor:GetLeft() then return false end
    local scale = popup:GetEffectiveScale()
    local a, h = anchor:GetEffectiveScale() / scale, host:GetEffectiveScale() / scale
    local left, bottom = anchor:GetLeft() * a, anchor:GetBottom() * a
    local hl, hr, ht, hb = host:GetLeft() * h + 10, host:GetRight() * h - 10, host:GetTop() * h - 10, host:GetBottom() * h + 40
    local al, ar, at, ab = avoidLeft / scale, avoidRight / scale, avoidTop / scale, avoidBottom / scale
    local width, height = popup:GetWidth(), popup:GetHeight()
    if width > hr - hl or height > ht - hb then return false end
    -- an inspector beside the preview stays readable while there is room left of it
    if rightLimit and rightLimit / scale - 8 - hl >= width then hr = math.min(hr, rightLimit / scale - 8) end
    local under = bottom - 6
    local best, bestCover
    for _, try in ipairs({ { left, under }, { ar + 12, under }, { al - 12 - width, under }, { left, ab - 12 } }) do
        local x, y = math.max(hl, math.min(hr - width, try[1])), math.max(hb + height, math.min(ht, try[2]))
        local cover = math.max(0, math.min(x + width, ar) - math.max(x, al)) * math.max(0, math.min(y, at) - math.max(y - height, ab))
        if not bestCover or cover < bestCover then best, bestCover = { x, y }, cover end
        if cover == 0 then break end
    end
    popup:ClearAllPoints()
    popup:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", best[1] - left, best[2] - bottom)
    return true
end

local function OwnedBy(frame, popup)
    while frame do if frame == popup then return true end; frame = frame.designFloatingOwner end
    return false
end

function C.MouseInFloating(ctx, popup, anchor)
    if popup:IsMouseOver() or (anchor and anchor:IsMouseOver()) then return true end
    for _, child in ipairs(ctx.popups) do
        if child ~= popup and child:IsShown() and OwnedBy(child.designFloatingOwner, popup) and child:IsMouseOver() then return true end
    end
    return false
end

function C.IsTopFloating(ctx, popup)
    for _, child in ipairs(ctx.popups) do
        if child ~= popup and child:IsShown() and child.designFloatingKind ~= "tooltip" and OwnedBy(child.designFloatingOwner, popup) then return false end
    end
    return true
end

function C.OpenFloating(ctx, popup, anchor, kind, keep)
    kind = kind or "popup"
    local owner = C.FloatingOwner(anchor)
    if owner == popup then owner = popup.designFloatingOwner end
    if kind == "tooltip" or kind == "drag" then
        if kind=="tooltip" and ctx.activeDrag and ctx.activeDrag:IsShown() then return false end
        local peer=ctx.activeTooltip
        if peer and peer~=popup and peer:IsShown() then peer:Hide() end
        if kind=="tooltip" then ctx.activeTooltip=popup else ctx.activeDrag=popup end
        if not popup.designOverlayHook then
            popup.designOverlayHook=true
            popup:HookScript("OnHide",function(self)
                if ctx.activeTooltip==self then ctx.activeTooltip=nil end
                if ctx.activeDrag==self then ctx.activeDrag=nil end
            end)
        end
    elseif not keep then ctx:ClosePopovers(anchor, popup) end
    popup.designFloatingKind, popup.designFloatingOwner = kind, owner
    if kind ~= "tooltip" and kind ~= "drag" and GetCurrentKeyBoardFocus then
        local focus = GetCurrentKeyBoardFocus()
        if focus and (focus == anchor or (owner and OwnedBy(C.FloatingOwner(focus), owner))) then
            popup.designRestoreFocus = focus
            if focus.ClearFocus then focus:ClearFocus() end
        end
        if not popup.designFocusHook then
            popup.designFocusHook = true
            popup:HookScript("OnHide", function(self)
                local previous = self.designRestoreFocus; self.designRestoreFocus = nil
                if previous and previous:IsVisible() and previous.SetFocus then previous:SetFocus() end
            end)
        end
    end
    popup:SetFrameStrata((kind == "tooltip" or kind == "drag") and "TOOLTIP" or "FULLSCREEN_DIALOG")
    local level = owner and owner:GetFrameLevel()+32 or popup:GetParent():GetFrameLevel()+64
    popup:SetFrameLevel(level)
    popup:SetClampedToScreen(true); popup:Show(); return true
end

function C.Divider(ctx, parent, role, alpha)
    local f = C.Frame(ctx, "Frame", parent)
    f:SetHeight(1)
    C.Fill(ctx, f, role or "separator", alpha)
    return f
end

-- Round the authored cap before clamping. Subpixel progress never gains width.
function C.SliceCap(width, height, ratio, ppu)
    local cap = D.SnapLength(height * ratio, ppu)
    return math.min(cap, width / 2)
end

-- Three native textures, height-derived caps. Never stretch caps to fit the available horizontal space.
function C.Slice(ctx, parent, key, height, layer, options)
    local left = C.Art(ctx, parent, key .. "_left", layer or "BACKGROUND", options and options.sub)
    local middle = options and options.span or "center"
    local center = C.Art(ctx, parent, key .. "_" .. middle, layer or "BACKGROUND", options and options.sub)
    local right = C.Art(ctx, parent, key .. "_right", layer or "BACKGROUND", options and options.sub)
    local s = { left, center, right }
    local vertical
    function s:SetAxis(rotate)
        if vertical == rotate then return end
        vertical = rotate
        for _, part in ipairs(self) do
            part:ClearAllPoints()
            if vertical then part:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
            else part:SetTexCoord(0, 1, 0, 1) end
        end
        if vertical then
            left:SetPoint("TOP", parent, "TOP"); right:SetPoint("BOTTOM", parent, "BOTTOM")
            center:SetPoint("TOPLEFT", left, "BOTTOMLEFT"); center:SetPoint("BOTTOMRIGHT", right, "TOPRIGHT")
        else
            left:SetPoint("LEFT", parent, "LEFT"); right:SetPoint("RIGHT", parent, "RIGHT")
            center:SetPoint("TOPLEFT", left, "TOPRIGHT"); center:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
        end
        self:SetHeight(height)
    end
    function s:SetHeight(h, capWidth)
        height = h
        local cap = capWidth or h / 2
        if not capWidth and options and options.snap then cap = D.SnapLength(cap, D.PixelsPerUnit(parent)) end
        if vertical then left:SetSize(h, cap); right:SetSize(h, cap)
        else left:SetSize(cap, h); right:SetSize(cap, h) end
    end
    function s:SetArt(nextKey)
        for i, suffix in ipairs({ "left", middle, "right" }) do SetArt(ctx, self[i], nextKey .. "_" .. suffix) end
    end
    function s:SetShown(on) for _, t in ipairs(self) do t:SetShown(on) end end
    function s:Tint(brightness, alpha, tint)
        local r,g,b=brightness,brightness,brightness
        if tint then r,g,b=r*tint[1],g*tint[2],b*tint[3] end
        for _, t in ipairs(self) do t:SetVertexColor(r, g, b, alpha or 1) end
    end
    if options and options.snap then
        for _, part in ipairs(s) do
            if part.SetTexelSnappingBias then part:SetTexelSnappingBias(0) end
            if part.SetSnapToPixelGrid then part:SetSnapToPixelGrid(true) end
        end
    end
    s:SetAxis(false)
    return s
end

-- A rounded surface of any size cut from a control picture: fixed corners, stretched edges and middle.
-- The control art is 256x64 with its rounded rim inside the outer 12px, which these cuts keep whole.
local NINE_X, NINE_Y = { 0, 12 / 256, 244 / 256, 1 }, { 0, 12 / 64, 52 / 64, 1 }
function C.Nine(ctx, parent, key, corner, layer, sub, slice)
    corner = corner or 6
    local s = { pieces = {} }
    local u, v = slice and slice.x or NINE_X, slice and slice.y or NINE_Y
    for y = 1, 3 do for x = 1, 3 do
        local art = C.Art(ctx, parent, key, layer or "BACKGROUND", sub)
        art:SetTexCoord(u[x], u[x + 1], v[y], v[y + 1])
        if art.SetTexelSnappingBias then art:SetTexelSnappingBias(0); art:SetSnapToPixelGrid(true) end
        s.pieces[#s.pieces + 1] = { art = art, x = x, y = y }
    end end
    local function Layout()
        local length = type(corner) == "function" and corner(parent) or corner
        local size = D.SnapLength(length, D.PixelsPerUnit(parent))
        local at = { 0, size, -size, 0 }
        for _, piece in ipairs(s.pieces) do
            local art, x, y = piece.art, piece.x, piece.y
            art:ClearAllPoints()
            local function Point(point, ix, iy)
                art:SetPoint(point, parent, (iy <= 2 and "TOP" or "BOTTOM") .. (ix <= 2 and "LEFT" or "RIGHT"), at[ix], -at[iy])
            end
            Point("TOPLEFT", x, y); Point("BOTTOMRIGHT", x + 1, y + 1)
        end
    end
    -- A scale or art change can alter physical corner sizes without resizing the host.
    s.RefreshGeometry = Layout
    function s:SetArt(nextKey) for _, p in ipairs(self.pieces) do SetArt(ctx, p.art, nextKey) end end
    function s:SetShown(on) for _, p in ipairs(self.pieces) do p.art:SetShown(on) end end
    function s:Color(r, g, b, a) for _, p in ipairs(self.pieces) do p.art:SetVertexColor(r, g, b, a or 1) end end
    -- Softens the outline alone: the edge pieces carry the rim, the middle keeps the surface.
    function s:Rim(alpha) for _, p in ipairs(self.pieces) do if p.x ~= 2 or p.y ~= 2 then p.art:SetAlpha(alpha) end end end
    parent:HookScript("OnSizeChanged", Layout); parent:HookScript("OnShow", Layout); Layout()
    return s
end

-- The focus rim samples the same authored caps as the underlying control.
-- It is allocated on first focus; unfocused pooled rows need no outline textures.
local function Focus(ctx,parent,key)
    key=key or "Controls/text_field"
    local pieces,shown
    local meta={asset=key,shown=false};parent.designFocus=meta
    local function Layout()
        local h=math.max(1,parent:GetHeight())
        local capX,capY=h/2,h*12/64
        local xs,ys={0,capX,-capX,0},{0,capY,-capY,0}
        for _,piece in ipairs(pieces or {}) do
            local t,x,y=piece.art,piece.x,piece.y
            t:ClearAllPoints()
            local function At(point,ix,iy)
                t:SetPoint(point,parent,(iy<=2 and "TOP" or "BOTTOM")..(ix<=2 and "LEFT" or "RIGHT"),xs[ix],-ys[iy])
            end
            At("TOPLEFT",x,y);At("BOTTOMRIGHT",x+1,y+1)
        end
        meta.capX,meta.capY=capX,capY
    end
    local function Paint()
        for _,piece in ipairs(pieces or {}) do
            piece.art:SetVertexColor(ctx:Color("focus"));piece.art:SetShown(shown==true)
        end
    end
    return function(on)
        shown=on==true;meta.shown=shown
        if shown and not pieces then
            pieces={};meta.pieces=pieces
            local u,v={0,32/256,224/256,1},{0,12/64,52/64,1}
            for y=1,3 do for x=1,3 do
                if x~=2 or y~=2 then
                    local t=C.Art(ctx,parent,key,"OVERLAY",2)
                    t:SetTexCoord(u[x],u[x+1],v[y],v[y+1]);t:SetBlendMode("ADD");t:SetAlpha(.65)
                    pieces[#pieces+1]={art=t,x=x,y=y}
                end
            end end
            parent:HookScript("OnSizeChanged",Layout);ctx:Bind(parent,Paint);Layout()
        end
        Paint()
    end
end

local function Interactions(ctx, button, skin, label, variant, preserve)
    local script = preserve and button.HookScript or button.SetScript
    local over, pressed = false, false
    local wash = C.Art(ctx, button, "Gameplay/highlight_mask", "ARTWORK", 1)
    wash:SetPoint("TOPLEFT", 3, -3); wash:SetPoint("BOTTOMRIGHT", -3, 3)
    local function Paint(value)
        -- Compatibility surfaces may acquire their final role after creation.
        local role = skin.variant or variant
        local recessed, destructive = role == "dropdown", role == "destructive"
        local dangerTint = destructive and {1,.60,.69} or nil
        local enabled = button:IsEnabled()
        local cool = destructive and .65 or 1
        wash:SetVertexColor(1, cool, cool)
        local brightness = pressed and .64 or (over and 1 or .94)
        skin:Tint(brightness * (recessed and .78 or 1), enabled and 1 or ctx:Get("opacity.interactionDisabled"), dangerTint)
        local glow = enabled and not pressed and value or 0
        wash:SetAlpha(glow * (recessed and .12 or (destructive and .24 or .48)))
        if enabled and button.labelColor then label:SetTextColor(unpack(button.labelColor)) else label:SetTextColor(ctx:Color(enabled and (destructive and "error" or "bodyText") or "disabledForeground")) end
    end
    local f = ctx:Fader(button, Paint, 0)
    local function Update(key)
        if button.designChoice then return end
        ctx:Motion(f, over and button:IsEnabled() and 1 or 0, key)
        Paint(f.value)
    end
    script(button,"OnEnter", function() over = true; Update("hover") end)
    script(button,"OnLeave", function() over, pressed = false, false; Update("hover") end)
    script(button,"OnMouseDown", function() pressed = true; Update("press") end)
    script(button,"OnMouseUp", function() pressed = false; Update("press") end)
    script(button,"OnDisable", function() over, pressed = false, false; f:Set(0) end)
    script(button,"OnEnable", function() Paint(f.value) end)
    button:HookScript("OnHide", function() over, pressed = false, false; f:Set(0) end)
    ctx:Bind(button, function() Paint(f.value) end)
    function skin:RefreshFeedback() Paint(f.value) end
    return function() return over,pressed end
end

function C.ButtonFeedback(ctx,button,skin,label,variant) return Interactions(ctx,button,skin,label,variant,true) end
C.FocusOutline = Focus

-- Corroborate recycled-row hover with the native hit target, including child
-- buttons, rather than merely testing a rectangle behind a popup or footer.
function C.PointerInside(row)
    if not row:IsVisible() then return false end
    if type(GetMouseFoci)=="function" then
        local ok,targets=pcall(GetMouseFoci)
        if ok and type(targets)=="table" then
            for _,target in ipairs(targets) do
                local depth=0
                while target and depth<24 do
                    if target==row then return true end
                    target=target:GetParent();depth=depth+1
                end
            end
            return false
        end
    end
    return row.IsMouseOver and row:IsMouseOver() and true or false
end

function C.OptionSelection(ctx,parent,height)
    local skin=C.Slice(ctx,parent,"Controls/nav_selected",height,"BACKGROUND")
    function skin:SetOptionState(selected,enabled)
        self:Tint(.87,enabled==false and ctx:Get("opacity.interactionDisabled") or 1)
        self:SetShown(selected==true)
    end
    parent:HookScript("OnSizeChanged",function() skin:SetHeight(math.max(1,parent:GetHeight()-2)) end)
    skin:SetOptionState(false,true)
    return skin
end
function C.RowState(ctx, row, options)
    if row.quietForgedRow then return row.quietForgedRow end
    options=options or {}
    local stripe=C.Fill(ctx,row,"panelBackground",1);stripe:SetAlpha(0)
    local navigation=options.variant=="navigation"
    local dropdown=options.variant=="dropdown"
    local selected=dropdown and C.OptionSelection(ctx,row,math.max(20,row:GetHeight()-2)) or navigation and C.Slice(ctx,row,"Controls/nav_selected",math.max(22,row:GetHeight()),"BACKGROUND")
        or (options.variant=="category" and C.Fill(ctx,row,"categorySelection",1,"BACKGROUND") or C.Art(ctx,row,"Controls/nav_selected_center","BACKGROUND"))
    if not navigation and not dropdown and options.variant~="category" then selected:SetAllPoints(); selected:SetTexCoord(0,1,.15,.85);selected:SetAlpha(.65) end
    selected:SetShown(false)
    local indicator
    if navigation or options.variant==nil then
        indicator=C.Fill(ctx,row,"frameAccent",.9,"OVERLAY")
        indicator:ClearAllPoints(); indicator:SetSize(2,math.max(8,row:GetHeight()-12)); indicator:SetPoint("LEFT",5,0); indicator:Hide()
    end
    local hover=C.Fill(ctx,row,"hoverBackground",1,"BACKGROUND");hover:SetAlpha(0)
    local pressed=C.Fill(ctx,row,"inputBackground",.24,"BACKGROUND"); pressed:Hide()
    local skin={sel=selected,wash=hover,variant=options.variant or "row",pointerEnters=0,pointerLeaves=0}
    local over,down,chosen=false,false,false
    local focus=C.FocusOutline(ctx,row,"Controls/button_neutral")
    local function Enabled() return not row.IsEnabled or row:IsEnabled() end
    local hoverOpacity=dropdown and .8 or .18
    local fade=ctx:Fader(row,function(value) hover:SetAlpha(Enabled() and not (dropdown and chosen) and value*hoverOpacity or 0) end,0)
    local function Paint()
        local alpha=Enabled() and 1 or ctx:Get("opacity.interactionDisabled")
        if dropdown then selected:SetOptionState(chosen,Enabled());hover:SetAlpha(Enabled() and not chosen and fade.value*hoverOpacity or 0)
        elseif navigation then selected:Tint(.94,alpha) else selected:SetAlpha(alpha*(options.variant=="category" and .8 or .65)) end
        selected:SetShown(chosen)
        if indicator then indicator:SetShown(chosen); indicator:SetAlpha(alpha) end
        pressed:SetShown(down and Enabled())
    end
    function skin:SetSelected(on) chosen=on==true; Paint() end
    function skin:SetStripe(on) stripe:SetAlpha(on and .35 or 0) end
    function skin:SetHot(on)
        on=on==true
        if over~=on then over=on; ctx:Motion(fade,over and Enabled() and 1 or 0,"hover") end
    end
    function skin:SyncPointer() self:SetHot(C.PointerInside(row)) end
    function skin:SetFocused(on) focus(on==true and Enabled()) end
    function skin:RecordPointer(event,target)
        if event=="enter" then self.pointerEnters=self.pointerEnters+1 else self.pointerLeaves=self.pointerLeaves+1 end
        local lab=R.TestLab
        if lab and lab.ObserveRowPointer then lab.ObserveRowPointer(row,event,target or row,self) end
    end
    if not options.managed then
        row:HookScript("OnEnter",function() skin:SetHot(true);skin:RecordPointer("enter") end)
        row:HookScript("OnLeave",function() skin:SetHot(false);skin:RecordPointer("leave") end)
    end
    row:HookScript("OnMouseDown",function() down=true; Paint() end)
    row:HookScript("OnMouseUp",function() down=false; Paint() end)
    if row.IsEnabled then
        row:HookScript("OnDisable",function() down=false; focus(false); fade:Set(0); Paint() end)
        row:HookScript("OnEnable",Paint)
    end
    row:HookScript("OnHide",function() over,down=false,false; focus(false); fade:Set(0); Paint() end)
    function skin:Reset() chosen,over,down=false,false,false;focus(false);fade:Set(0);Paint() end
    function skin:ReviewDetails() return {selected=chosen,hover=over,pressed=down,opacity=fade.value*hoverOpacity,textureAlpha=hover:GetAlpha(),baseAlpha=1,pointerEnters=self.pointerEnters,pointerLeaves=self.pointerLeaves,variant=self.variant} end
    skin.marker=indicator
    if indicator then row:HookScript("OnSizeChanged",function() indicator:SetHeight(math.max(8,row:GetHeight()-12)) end) end
    ctx:Bind(row,Paint)
    row.quietForgedRow=skin
    return skin
end

-- Canonical navigation selection, used by new buttons and native-frame adapters.
function C.BindNavigation(ctx,b,skin,text)
    if b.quietForgedNavigation then if text then b.quietForgedNavigation:SetLabelRegion(text) end;return b.quietForgedNavigation end
    local marker=C.Fill(ctx,b,"frameAccent",.9,"OVERLAY");marker:ClearAllPoints();marker:SetPoint("LEFT",5,0);marker:SetSize(2,math.max(8,b:GetHeight()-12));marker:Hide()
    local selected=false
    function skin:SetLabelRegion(region)
        text=region;skin.labelRegion=region
        if text then ctx:Font(text,"navigation") end
    end
    local function ResolveText()
        local current=b.text or b.label or b.Text
        if (type(current)=="table" or type(current)=="userdata") and current~=text then skin:SetLabelRegion(current) end
    end
    function skin:SetSelected(on)
        ResolveText()
        selected=on==true;skin:SetArt("Controls/nav_selected");skin:SetShown(selected);marker:SetShown(selected)
        b.navigationSelected=selected;b.twichSelected=selected
        b.labelColor=nil
        if text then text:SetTextColor(ctx:Color(b:IsEnabled() and "bodyText" or "disabledForeground")) end
    end
    b:HookScript("OnSizeChanged",function()
        skin:SetHeight(math.max(1,b:GetHeight()))
        marker:SetHeight(math.max(8,b:GetHeight()-12))
    end)
    ctx:Bind(b,function() ResolveText();if text then ctx:Font(text,"navigation") end end)
    b:HookScript("OnShow",function() skin:SetSelected(selected) end)
    b:HookScript("OnEnable",function() skin:SetSelected(selected) end)
    b:HookScript("OnDisable",function() skin:SetSelected(selected) end)
    skin:SetSelected(false);b.quietForgedNavigation=skin
    return skin
end
function C.Navigation(ctx,parent,label,width,click,options)
    options=options or {}
    local b=C.Button(ctx,parent,label,width,"nav",click,options.height)
    if options.icon then b:SetIcon(options.icon) end
    if options.count~=nil or options.badge then
        b.badge=C.Text(ctx,b,"supporting",tostring(options.badge or options.count),"supportText")
        b.badge:SetPoint("RIGHT",-10,0);b.text:SetPoint("RIGHT",b.badge,"LEFT",-8,0)
    end
    return b
end
function C.Button(ctx, parent, label, width, variant, click, height)
    local b = C.Frame(ctx, "Button", parent)
    height = height or G.controlHeight
    b:SetSize(width, height)
    local instrument = variant == "instrumentMenu"
    local base = (variant == "primary" or variant == "destructive") and "button_primary"
        or (variant == "dropdown" and "text_field" or "button_neutral")
    local skin = C.Slice(ctx, b, "Controls/" .. base, height)
    if variant == "nav" or instrument then skin:SetShown(false) end
    local text = C.Text(ctx, b, variant == "nav" and "navigation" or "controlLabel", label)
    -- a one-sign button keeps its sign: the usual padding leaves it too little room and the client cuts it to a dot
    local edge = (width or 0) > 0 and width <= 36 and 4 or 10
    local inset = variant == "nav" and 16 or edge
    text:SetPoint("LEFT", inset, 0); text:SetPoint("RIGHT", -edge, 0)
    text:SetJustifyH((variant == "nav" or instrument) and "LEFT" or "CENTER")
    text:SetJustifyV("MIDDLE"); text:SetWordWrap(false)
    text:SetHeight(math.min(height, D.Tokens.typography[variant == "nav" and "navigation" or "controlLabel"].lineHeight + 4))
    local selected
    b.text, b.skin = text, skin
    b.designOwnedClickSound=true
    b.SetLabel = function(_, value) text:SetText(value) end
    b.SetText = b.SetLabel   -- the game's own would fill a second, unseen label
    local focus,focused
    function b:SetFocused(on) focused=on==true; if not focus and on then focus=Focus(ctx,b,"Controls/"..base) end; if focus then focus(on) end end
    local icon
    function b:SetIcon(path)
        if not icon then icon=b:CreateTexture(nil,"ARTWORK"); icon:SetSize(height-12,height-12); icon:SetPoint("LEFT",8,0) end
        icon:SetTexture(path); icon:SetShown(path~=nil); inset=path and height+2 or (variant=="nav" and 16 or 10); text:SetPoint("LEFT",inset,0)
    end
    function b:PreferredWidth(minimum) return math.max(minimum or 0, C.TextWidth(text) + inset + 14) end
    b.SetSelected = function(_, on)
        b.twichSelected = on == true   -- the same record every other selectable control keeps
        skin:SetArt("Controls/" .. (on and "nav_selected" or base))
        if variant == "nav" then skin:SetShown(on == true) end
        if on and not selected then
            selected = C.Fill(ctx, b, "frameAccent", .9, "OVERLAY")
            selected:ClearAllPoints(); selected:SetSize(2, height - 12); selected:SetPoint("LEFT", 5, 0)
        end
        if selected then selected:SetShown(on == true) end
    end
    if variant=="nav" then
        C.BindNavigation(ctx,b,skin,text)
        function b:SetSelected(on) skin:SetSelected(on) end
    end
    b:SetScript("OnClick", function(self) if self:IsEnabled() and click then if R.UIFeedback then R.UIFeedback.Play(self.designSoundEvent or "select") end; click(self) end end)
    if instrument then
        local state = C.RowState(ctx, b, { variant = "dropdown" })
        function b:SetSelected(on) state:SetSelected(on) end
        function b:SetReadoutHover(on) state:SetHot(on) end
        function b:ReviewDetails()
            local details = state:ReviewDetails()
            details.illuminated = self:IsEnabled() and (details.hover or details.pressed or details.selected)
            return details
        end
        return b
    end
    local interaction=Interactions(ctx, b, skin, text, variant)
    if variant=="destructive" then
        b:HookScript("OnDisable",function() b:SetFocused(false) end)
        b:HookScript("OnHide",function() b:SetFocused(false) end)
        function b:ReviewDetails()
            local over,pressed=interaction()
            return {variant=variant,hover=over,pressed=pressed,focused=focused==true,enabled=b:IsEnabled()}
        end
    end
    return b
end

-- Flat header material on the owner's existing frame; no child frame can
-- obscure pooled labels during native scroll/refresh rendering.
-- Immediate interaction, restrained opacity reveal, and the existing shared
-- fader driver/reduced-motion policy. No owner timer or per-frame row script.
function C.BindReveal(ctx,frame)
    if frame.designReveal then return frame.designReveal end
    local fade=ctx:Fader(frame,function(value) frame:SetAlpha(.90+.10*value) end,1)
    local function Reveal()
        fade:Set(0);ctx:Motion(fade,1,"hover")
    end
    frame:HookScript("OnShow",Reveal);frame:HookScript("OnHide",function() fade:Set(1) end)
    frame.designReveal=Reveal
    return Reveal
end

function C.HeaderSurface(ctx,parent,top,height,inset)
    inset=inset or 0
    local band=C.Art(ctx,parent,"Controls/text_field_center","BACKGROUND",2)
    band:SetTexCoord(0,1,.15,.85)
    -- stretched across a whole window this art shows streaks; a quiet shell goes without it
    if ctx.materialStrength then band:SetAlpha(0) end
    local rule=C.Divider(ctx,parent);rule:SetAlpha(.35)
    local surface={band=band,rule=rule}
    function surface:SetOffset(offset)
        local y=top+(offset or 0)
        band:ClearAllPoints();band:SetPoint("TOPLEFT",inset,-y);band:SetPoint("TOPRIGHT",-inset,-y);band:SetHeight(height)
        rule:ClearAllPoints();rule:SetPoint("TOPLEFT",inset,-y-height);rule:SetPoint("TOPRIGHT",-inset,-y-height)
    end
    surface:SetOffset(0)
    return surface
end

function C.HeaderFeedback(ctx,button)
    local wash=C.Fill(ctx,button,"hoverBackground",.18);wash:Hide()
    button:HookScript("OnEnter",function() wash:Show() end)
    button:HookScript("OnLeave",function() wash:Hide() end)
    button:HookScript("OnHide",function() wash:Hide() end)
    return wash
end

function C.SortIndicator(ctx,parent,text,numeric)
    local arrow=C.Art(ctx,parent,"Controls/dropdown_chevron","OVERLAY")
    arrow:SetSize(10,8)
    function arrow:SetState(active,ascending)
        self.active,self.ascending=active==true,ascending==true
        self:SetShown(self.active)
        self:SetTexCoord(0,1,self.ascending and 1 or 0,self.ascending and 0 or 1)
        self:ClearAllPoints()
        if numeric then self:SetPoint("LEFT",text,"RIGHT",6,0)
        else self:SetPoint("LEFT",text,"LEFT",C.TextWidth(text)+6,0) end
    end
    arrow:SetState(false,true)
    return arrow
end

function C.CloseButton(ctx,parent,click,size)
    local b=C.Button(ctx,parent,"×",size or 38,"secondary",click)
    b.text:ClearAllPoints();b.text:SetPoint("CENTER");b.text:SetWidth(size or 38);b.text:SetHeight(size or 38)
    b.text:SetJustifyH("CENTER");b.text:SetJustifyV("MIDDLE")
    function b:PreferredWidth(minimum) return math.max(minimum or 0,self:GetHeight()) end
    b:HookScript("OnSizeChanged",function() b.text:SetWidth(b:GetWidth());b.text:SetHeight(b:GetHeight()) end)
    b.designSoundEvent="close"
    b.designClose=true
    function b:ReviewDetails() return {component="CloseButton",width=self:GetWidth(),height=self:GetHeight(),enabled=self:IsEnabled()} end
    return b
end

-- Complete baked input surfaces, without a focus overlay or material tint.
function C.BindInputFocus(ctx,field,skin)
    if field.designInput then return field.designInput.Refresh end
    skin=skin or C.Slice(ctx,field,"Controls/text_field",math.max(20,field:GetHeight()))
    local over,focused=false,false
    local meta={shown=false,asset="Controls/text_field",pieces=skin,surface=skin}
    field.designFocus=meta
    local function Paint()
        local enabled=not field.IsEnabled or field:IsEnabled()
        local invalid=field.designInvalid and field.designInvalid:IsShown() or false
        local state=not enabled and "disabled" or invalid and "invalid" or focused and "focus" or over and "hover" or "normal"
        local key="Controls/text_field"..(state=="normal" and "" or "_"..state)
        if meta.asset~=key then skin:SetArt(key) end
        skin:Tint(1,1)
        meta.asset,meta.state,meta.shown=key,state,enabled and focused
        meta.capX,meta.capY=field:GetHeight()/2,0
        field:SetTextColor(ctx:Color(enabled and "bodyText" or "disabledForeground"))
    end
    field.designInput={Refresh=Paint,surface=skin}
    field:HookScript("OnEnter",function() over=true;Paint() end)
    field:HookScript("OnLeave",function() over=false;Paint() end)
    field:HookScript("OnEditFocusGained",function() focused=true;Paint() end)
    field:HookScript("OnEditFocusLost",function() focused=false;Paint() end)
    field:HookScript("OnHide",function() over,focused=false,false;field:ClearFocus();Paint() end)
    field:HookScript("OnShow",Paint)
    if hooksecurefunc then
        local function EnabledChanged()
            if field.IsEnabled and not field:IsEnabled() then focused,over=false,false;field:ClearFocus() end
            Paint()
        end
        for _,method in ipairs({"SetEnabled","Disable","Enable"}) do
            if type(field[method])=="function" then hooksecurefunc(field,method,EnabledChanged) end
        end
    end
    field:HookScript("OnSizeChanged",function()
        local h=field:GetHeight();skin[1]:SetSize(h/2,h);skin[3]:SetSize(h/2,h);Paint()
    end)
    ctx:Bind(field,Paint);Paint()
    return Paint
end

function C.InputDetails(field)
    local f=field.designFocus or {}
    return {focused=field:HasFocus()==true,focusShown=f.shown==true,focusAsset=f.asset or "",surfaceState=f.state or "",renderer="baked-three-slice",capX=f.capX or 0,capY=0,
        enabled=not field.IsEnabled or field:IsEnabled(),invalid=field.designInvalid and field.designInvalid:IsShown() or false}
end

function C.Input(ctx, parent, width, value, change, validate)
    local b = C.Frame(ctx, "EditBox", parent)
    b:SetSize(width, G.controlHeight)
    b:SetAutoFocus(false); b:SetTextInsets(10, validate and 22 or 10, 0, 0); b:SetMaxLetters(160)
    b:SetJustifyH("LEFT")
    local skin = C.Slice(ctx, b, "Controls/text_field", G.controlHeight)
    local invalid = C.StatusIcon(ctx,b,"warning",16)
    invalid:SetPoint("RIGHT", -4, 0); invalid:Hide();b.designInvalid=invalid
    ctx:Bind(b, function() ctx:Font(b, "body") end)
    local refresh=C.BindInputFocus(ctx,b,skin)
    local function Changed(self, user)
        local valid = not validate or validate(self:GetText())
        invalid:SetShown(not valid);refresh()
        if change then change(self:GetText(), valid, user) end
    end
    b:SetScript("OnTextChanged", Changed)
    b:SetScript("OnEscapePressed", b.ClearFocus); b:SetScript("OnEnterPressed", b.ClearFocus)
    b:HookScript("OnHide", function() b:ClearFocus() end)
    b:SetText(value or "")
    function b:ReviewDetails() return C.InputDetails(self) end
    return b
end

function C.Check(ctx, parent, label, checked, onChange, toggle, options)
    local b = C.Frame(ctx, "Button", parent)
    local compact = options and options.compact
    local compactWidth = compact and options.width or (toggle and 48 or 24)
    local compactHeight = compact and options.height or 24
    local pill = toggle
    b:SetSize(compact and compactWidth or 220, compact and compactHeight or G.controlHeight)
    local art = C.Art(ctx, b, toggle and "Controls/toggle_off" or "Controls/checkbox")
    art:SetSize(compactWidth, compactHeight); art:SetPoint("LEFT")
    local mark = C.Art(ctx, b, toggle and "Controls/toggle_thumb" or "Controls/checkmark", "OVERLAY")
    local markSize = math.max(1, compactHeight - (toggle and 5 or 2))
    mark:SetSize(markSize, markSize)
    local text
    if not compact then
        text = C.Text(ctx, b, "controlLabel")
        b.text = text
        text:SetPoint("LEFT", art, "RIGHT", 8, 0)
    end
    local function Position(v)
        mark:ClearAllPoints()
        mark:SetPoint("LEFT", art, "LEFT", pill and (3 + v * math.max(0, art:GetWidth() - mark:GetWidth() - 6)) or (art:GetWidth() - mark:GetWidth()) / 2, 0)
    end
    local f = ctx:Fader(b, Position, checked and 1 or 0)
    local value = checked == true
    local mixed,dash=false,nil
    local function Paint(animate)
        if pill then
            SetArt(ctx, art, value and "Controls/toggle_on" or "Controls/toggle_off")
            mark:Show()
            if animate then ctx:Motion(f, value and 1 or 0, "toggle") else f:Set(value and 1 or 0) end
        else mark:SetShown(value and not mixed) end
        if mixed and not dash then dash=C.Fill(ctx,b,"bodyText",1,"OVERLAY");dash:ClearAllPoints();dash:SetPoint("CENTER",art,"CENTER",0,0) end
        if dash then dash:SetSize(math.max(6,art:GetWidth()*.45),2);dash:SetShown(mixed) end
        if text then
            local plain = options and options.plain   -- the box says it; no On or Off words
            text:SetText(label .. (mixed and "  · Mixed" or plain and "" or value and "  · On" or "  · Off"))
        end
        local enabled = b:IsEnabled()
        art:SetAlpha(enabled and 1 or ctx:Get("opacity.interactionDisabled")); mark:SetAlpha(enabled and 1 or .7)
        if dash then dash:SetAlpha(enabled and 1 or .7) end
        if text then text:SetTextColor(ctx:Color(enabled and "bodyText" or "disabledForeground")) end
    end
    function b:SetValue(on, animate) mixed=false;value = on == true; Paint(animate) end
    function b:SetMixed(on) mixed=on==true;Paint(false) end
    function b:SetLabel(value) label=value;Paint(false) end
    function b:GetMixed() return mixed end
    function b:GetValue() return value end
    b:SetScript("OnClick", function()
        if not b:IsEnabled() then return end
        if R.UIFeedback then R.UIFeedback.Play("select") end
        local nextValue = mixed or not value
        if not (options and options.externalState) then b:SetValue(nextValue, true) end
        if onChange then onChange(nextValue) end
    end)
    if compact then
        b:HookScript("OnSizeChanged", function()
            local nextPill = toggle and b:GetWidth() >= 26
            if pill ~= nextPill then
                pill = nextPill
                SetArt(ctx, art, pill and "Controls/toggle_off" or "Controls/checkbox")
                SetArt(ctx, mark, pill and "Controls/toggle_thumb" or "Controls/checkmark")
            end
            art:SetSize(b:GetWidth(), b:GetHeight())
            local size = math.max(1, b:GetHeight() - (pill and 5 or 2))
            mark:SetSize(size, size)
            Position(value and 1 or 0)
            Paint(false)
        end)
    end
    b:SetScript("OnDisable", function() Paint(false) end); b:SetScript("OnEnable", function() Paint(false) end)
    local hot = false
    local function Tint(down)
        local n = down and .72 or hot and 1 or .9
        art:SetVertexColor(n, n, n)
    end
    function b:SetHot(on) hot = on == true; Tint(false) end
    b:SetScript("OnMouseDown", function() Tint(true) end)
    b:SetScript("OnMouseUp", function() Tint(false) end)
    b:SetScript("OnEnter", function() b:SetHot(true) end)
    b:SetScript("OnLeave", function() b:SetHot(false) end)
    b:HookScript("OnHide", function() b:SetHot(false) end)
    ctx:Bind(b, function() Paint(false) end)
    return b
end

-- All thumb states follow the authored artwork's transparent silhouette.
function C.SliderThumbFeedback(ctx, target, art)
    local over, pressed, focused = false, false, false
    local function Paint()
        local r, g, b = .88, .88, .88
        if focused then r, g, b = 1, .91, .67
        elseif over then r, g, b = 1, 1, 1 end
        if pressed then r, g, b = r * .69, g * .69, b * .69 end
        art:SetVertexColor(r, g, b)
        art:SetAlpha(target:IsEnabled() and 1 or ctx:Get("opacity.interactionDisabled"))
    end
    local feedback = {}
    function feedback:Hover(on) over = on; Paint() end
    function feedback:Press(on) pressed = on; Paint() end
    function feedback:Focus(on) focused = on; Paint() end
    function feedback:Reset() over, pressed, focused = false, false, false; Paint() end
    function feedback:State() return pressed and "pressed" or focused and "focused" or over and "hover" or "normal" end
    ctx:Bind(target, Paint)
    return feedback
end

function C.Slider(ctx, parent, width, lo, hi, step, value, change)
    local s = C.Frame(ctx, "Slider", parent)
    s:SetSize(width, 24); s:SetOrientation("HORIZONTAL")
    local track = C.Art(ctx, s, "Controls/slider_track", "BACKGROUND")
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(16)
    local thumb = s:CreateTexture(nil, "ARTWORK")
    thumb:SetSize(22, 22); thumb:SetColorTexture(0, 0, 0, 0); s:SetThumbTexture(thumb)
    local thumbArt = C.Art(ctx, s, "Controls/slider_thumb", "OVERLAY", 2); thumbArt:SetSize(22, 22)
    -- Keep the native thumb as the drag target, but position the visible art directly
    -- from the slider value. The native thumb's anchor may be unset during refresh or
    -- enabling; anchoring a second texture to it can leave that texture invisible.
    s:SetMinMaxValues(lo, hi); s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, delta) if self:IsEnabled() then self:SetValue(math.max(lo, math.min(hi, self:GetValue() + delta * step))) end end)
    local fill = C.Art(ctx, s, "Gameplay/status_fill_neutral", "ARTWORK"); fill:SetHeight(5); fill:SetPoint("LEFT", 11, 0)
    fill:SetVertexColor(ctx:Color("agedBrass"))
    local feedback = C.SliderThumbFeedback(ctx, s, thumbArt)
    local hit = C.Frame(ctx, "Frame", s); hit:SetAllPoints(thumbArt)
    local hover = s
    -- Motion-only child follows the thumb without blocking native slider input.
    if hit.SetMouseClickEnabled and hit.SetMouseMotionEnabled then
        hit:SetMouseClickEnabled(false); hit:SetMouseMotionEnabled(true); hover = hit
    end
    hover:SetScript("OnEnter", function() if s:IsEnabled() then feedback:Hover(true) end end)
    hover:SetScript("OnLeave", function() feedback:Hover(false) end)
    local keyboard = false
    function s:SetThumbFocused(on, listen)
        feedback:Focus(on == true)
        keyboard = on == true and listen == true
        self:EnableKeyboard(keyboard)
        if keyboard then self:RegisterEvent("GLOBAL_MOUSE_DOWN") else self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
    end
    s:SetScript("OnMouseDown", function(_, button)
        if s:IsEnabled() and button == "LeftButton" then s:SetThumbFocused(true, true); feedback:Press(true) end
    end)
    s:SetScript("OnMouseUp", function() feedback:Press(false) end)
    s:SetScript("OnEvent", function() if keyboard and not s:IsMouseOver() then s:SetThumbFocused(false) end end)
    s:SetScript("OnKeyDown", function(self, key)
        local handled = keyboard and (key == "ESCAPE" or key == "LEFT" or key == "RIGHT" or key == "UP" or key == "DOWN")
        if not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(not handled) end
        if not handled then return end
        if key == "ESCAPE" then self:SetThumbFocused(false)
        else self:SetValue(math.max(lo, math.min(hi, self:GetValue() + ((key == "LEFT" or key == "DOWN") and -step or step)))) end
    end)
    function s:ResetThumbFeedback() self:SetThumbFocused(false); feedback:Reset() end
    function s:ReviewThumbState(state)
        self:ResetThumbFeedback()
        if state == "hover" or state == "pressed" then hover:GetScript("OnEnter")(hover) end
        if state == "pressed" then self:GetScript("OnMouseDown")(self, "LeftButton")
        elseif state == "focused" then self:SetThumbFocused(true) end
    end
    s:HookScript("OnHide", function() s:ResetThumbFeedback() end)
    s:HookScript("OnDisable", function() s:ResetThumbFeedback() end)
    local thumbX = 0
    local function Paint(v)
        local fraction = math.max(0, math.min(1, (v - lo) / math.max(hi - lo, .001)))
        thumbX = math.max(0, s:GetWidth() - 22) * fraction
        fill:SetWidth(math.max(1, thumbX)); fill:SetShown(fraction > 0)
        thumbArt:ClearAllPoints(); thumbArt:SetPoint("LEFT", s, "LEFT", thumbX, 0)
        thumbArt:SetAlpha(s:IsEnabled() and 1 or ctx:Get("opacity.interactionDisabled"))
        thumb:Show(); thumbArt:Show()
    end
    s:SetValue(value); Paint(value)
    s:SetScript("OnValueChanged", function(_, v) Paint(v); if change then change(v) end end)
    s:HookScript("OnSizeChanged", function() Paint(s:GetValue()) end)
    s:HookScript("OnShow", function() Paint(s:GetValue()) end)
    s:HookScript("OnEnable", function() Paint(s:GetValue()) end)
    s:HookScript("OnDisable", function() Paint(s:GetValue()) end)
    function s:ReviewDetails()
        return { value = self:GetValue(), minimum = lo, maximum = hi, thumbX = thumbX, thumbWidth = thumbArt:GetWidth(),
            thumbVisible = thumbArt:IsShown(), thumbAlpha = thumbArt:GetAlpha(), thumbState = feedback:State(), visible = self:IsVisible(), enabled = self:IsEnabled(),
            thumbPath = thumbArt:GetTexture() or D.Asset("Controls/slider_thumb"), thumbLayer = thumbArt:GetDrawLayer() or "OVERLAY" }
    end
    return s
end

function C.Dropdown(ctx, parent, width, options, value, changed, config)
    config = config or {}
    local sourceOptions=type(options)=="function" and options or nil
    options=sourceOptions and sourceOptions() or options
    local context = config.context == true
    local rowHeight, padding, gap = G.controlHeight, 5, 2
    local entries, rows, visible = {}, {}, {}
    local index, selected, keyboard, placement = 1, value, false, "below"
    local hasIcon, search, placeholder = config.showIcon==true
    for _, option in ipairs(options) do
        local entry = type(option) == "table" and option or { label = option, value = option }
        entries[#entries + 1] = entry
        hasIcon = hasIcon or entry.icon ~= nil
    end
    local rootEntries, stack, capacity = entries, {}, #entries
    if sourceOptions then capacity=math.max(#entries,config.maxRows or 6) end
    local childMenu, childEntry, childCache = nil, nil, {}
    -- A separator in a context menu is a hairline, not an empty row, so entries are placed by summed heights.
    local function RowHeightOf(entry) return context and entry and entry.separator and 9 or rowHeight end
    if context then
        local function Inspect(list, depth)
            capacity = math.max(capacity, #list + (depth > 0 and 1 or 0))
            for _, entry in ipairs(list) do
                hasIcon = hasIcon or entry.icon ~= nil
                if type(entry.children)=="table" then Inspect(entry.children, depth + 1)
                elseif type(entry.children)=="function" and entry.maxEntries then capacity=math.max(capacity,entry.maxEntries+1) end
            end
        end
        Inspect(entries, 0)
        if sourceOptions then capacity=math.max(#entries,config.maxRows or 6) end
    end
    local function EntryValue(entry)
        if entry.value ~= nil then return entry.value end
        return entry.label
    end
    local function PaintIcon(texture, entry)
        local illustrated = entry.illustrated == true
        local size = illustrated and G.iconMedium + 2 or G.iconMedium - 4
        texture:SetSize(size, size)
        if illustrated then texture:SetTexCoord(0, 1, 0, 1)
        else texture:SetTexCoord(.08, .92, .08, .92) end
        texture:SetTexture(entry.icon); texture:SetShown(entry.icon ~= nil)
        texture:SetAlpha(entry.disabled and .55 or 1)
    end
    local overflow = context and config.overflow == true
    local function Open(button) button:OpenMenu() end
    local b
    if overflow then
        b = C.IconButton(ctx, parent, config.height or G.compactControlHeight, "overflow", config.label or "Actions", Open)
        b:SetWidth(width)
    else
        b = C.Button(ctx, parent, value == nil and (config.emptyLabel or "Choose an option") or tostring(value), width, "dropdown", Open, config.height)
        b.text:SetJustifyH("LEFT"); b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", hasIcon and G.iconLarge + 10 or 10, 0); b.text:SetPoint("RIGHT", -28, 0)
        local chevron = C.Art(ctx, b, "Controls/dropdown_chevron", "OVERLAY")
        chevron:SetSize(16, 12); chevron:SetPoint("RIGHT", -8, 0)
    end
    local anchor = config.anchor or b
    local buttonIcon
    if hasIcon and not overflow then
        buttonIcon = b:CreateTexture(nil, "ARTWORK")
        buttonIcon:SetPoint("CENTER", b, "LEFT", 21, 0)
    end
    local function ShowValue(v)
        selected = v
        if context then b:SetLabel(overflow and "" or (config.label or "Actions")); return end
        if config.multiple then
            local labels={}
            for _,entry in ipairs(entries) do if type(v)=="table" and v[EntryValue(entry)] then labels[#labels+1]=entry.label end end
            b:SetLabel(#labels>0 and table.concat(labels,", ") or (config.emptyLabel or "None selected"))
            if buttonIcon then buttonIcon:Hide() end
            return
        end
        if v == nil then
            if buttonIcon then buttonIcon:Hide() end
            b.labelColor = { ctx:Color("supportText") }
            b:SetLabel(config.emptyLabel or "Choose an option")
            b.text:SetTextColor(ctx:Color(b:IsEnabled() and "supportText" or "disabledForeground"))
            return
        end
        for _, entry in ipairs(entries) do
            if EntryValue(entry) == v then
                b:SetLabel(entry.label)
                if buttonIcon then PaintIcon(buttonIcon, entry) end
                b.labelColor = entry.disabled and { ctx:Color("disabledForeground") } or entry.color
                if not b:IsEnabled() or entry.disabled then b.text:SetTextColor(ctx:Color("disabledForeground"))
                elseif entry.color then b.text:SetTextColor(unpack(entry.color))
                else b.text:SetTextColor(ctx:Color("bodyText")) end
                return
            end
        end
        if buttonIcon then buttonIcon:Hide() end
        b.labelColor = nil; b:SetLabel(tostring(v))
    end
    -- The popup is a sibling of the gallery viewport, outside any clipping scroll frame.
    local host = parent
    while host:GetParent() and host:GetParent() ~= UIParent do host = host:GetParent() end
    local popup = C.Floating(ctx, host, config.popupName and C.Frame(ctx, "Frame", host, config.popupName) or nil)
    popup.rows = rows
    popup:SetClampedToScreen(true); popup:EnableMouse(true); popup:Hide()
    ctx.popups[#ctx.popups + 1] = popup
    local top = padding + (config.searchable and (rowHeight + padding) or 0)
    local maxRows = math.max(1, math.min(capacity, config.maxRows or 6))
    local sf, list = C.Scroll(ctx, popup); sf:SetPoint("TOPLEFT", padding, -top)
    local empty = C.Text(ctx, list, "supporting", "No matching options", "supportText")
    empty:SetPoint("LEFT", 8, 0); empty:Hide()
    local Filter
    local function CloseChild()
        if childMenu then childMenu:CloseMenu(); childMenu,childEntry=nil,nil end
    end
    local function Choose(entry, row)
        if not entry or entry.disabled or entry.separator then return end
        if R.UIFeedback then R.UIFeedback.Play("select") end
        if context then
            CloseChild()
            if entry.back then entries = table.remove(stack); Filter("", false); return end
            if entry.children then
                local children=type(entry.children)=="function" and entry.children() or entry.children
                -- Menus own a lazily built descendant outside all scroll clipping.
                -- Only a narrow screen which cannot fit the child beside the
                -- parent uses the familiar in-place Back alternative.
                local _,_,_,_,left,right = C.FloatingSpace(popup, popup, 4)
                local childWidth = math.max(142, math.min(popup:GetWidth(), config.menuWidth or width))
                local side = right >= childWidth and "right" or (left >= childWidth and "left" or nil)
                if side and row then
                    local cached=childCache[entry]
                    if not cached then
                        cached=C.Dropdown(ctx,row,childWidth,entry.children,nil,nil,{context=true,submenu=true,anchor=row,side=side,
                            menuWidth=childWidth,maxRows=config.maxRows,maxEntries=entry.maxEntries,rootClose=config.rootClose or function() popup:Hide() end})
                        cached:Hide(); childCache[entry]=cached
                    end
                    childMenu,childEntry=cached,entry; childMenu:SetMenuSide(side); childMenu:OpenMenu()
                    return
                end
                stack[#stack + 1] = entries
                entries = { { label = "Back", back = true } }
                for _, child in ipairs(children) do entries[#entries + 1] = child end
                Filter("", false)
                return
            end
            if entry.checked ~= nil then entry.checked = not entry.checked end
            if not entry.keep then
                popup:Hide()
                if config.rootClose then config.rootClose() end
            end
            if entry.action then entry.action(entry.checked, entry) end
            if changed then changed(EntryValue(entry), entry) end
            return
        end
        if config.multiple then
            local values={};for k,on in pairs(type(selected)=="table" and selected or {}) do if on then values[k]=true end end
            local key=EntryValue(entry);values[key]=not values[key] or nil;ShowValue(values)
            if changed then changed(values,entry) end
            if row then row.mark:SetShown(values[key]==true);row.selected:SetShown(values[key]==true) end
        else
            ShowValue(EntryValue(entry)); popup:Hide()
            if changed then changed(selected,entry) end
        end
    end
    local leftText = hasIcon and (G.iconLarge + 27) or 27
    local function PaintRow(row, j)
        local entry = row.entry
        if not entry then return end
        if entry.font then
            local ok, result = pcall(row.text.SetFont, row.text, entry.font, 13, "")
            if not ok or result == false then row.text:SetFont(unpack(row.baseFont)) end
            row.previewFont = true
        elseif row.previewFont then
            row.text:SetFont(unpack(row.baseFont))
            row.previewFont = nil
        end
        local chosen = context and entry.checked == true or (not context and (config.multiple and type(selected)=="table" and selected[EntryValue(entry)]==true or not config.multiple and EntryValue(entry) == selected))
        local indent=(entry.depth or 0)*14
        if entry.icon and not row.icon then row.icon=row:CreateTexture(nil,"ARTWORK") end
        local labelLeft=(hasIcon or entry.icon~=nil) and (G.iconLarge+27) or leftText
        row.text:ClearAllPoints();row.text:SetPoint("LEFT",labelLeft+indent,0);row.text:SetPoint("RIGHT",-28,0)
        if row.icon then PaintIcon(row.icon,entry) end
        if row.icon then row.icon:ClearAllPoints();row.icon:SetPoint("CENTER",row,"LEFT",39+indent,0) end
        row.mark:SetShown(chosen); row.selected:SetOptionState(chosen,not entry.disabled)
        row.hover:SetShown(not chosen and not entry.disabled and not entry.separator)
        row.focus:SetShown(keyboard and j == index and not entry.disabled)
        if context and entry.destructive and not entry.disabled then row.text:SetTextColor(ctx:Color("error"))
        elseif entry.color and not entry.disabled then row.text:SetTextColor(unpack(entry.color))
        else row.text:SetTextColor(ctx:Color(entry.disabled and "disabledForeground" or "bodyText")) end
    end
    local function Paint()
        local scrolled, first, above = sf:GetVerticalScroll() or 0, 0, 0
        while visible[first+1] and above+RowHeightOf(visible[first+1])<=scrolled do above=above+RowHeightOf(visible[first+1]); first=first+1 end
        local y=above
        for j, row in ipairs(rows) do
            local absolute=first+j
            local entry = visible[absolute]
            row.entryIndex=absolute
            local tall=RowHeightOf(entry)
            row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-y);row:SetPoint("TOPRIGHT",0,-y);row:SetHeight(tall)
            y=y+tall
            if row.entry~=entry then row.over=entry~=nil and popup:IsVisible() and C.PointerInside(row) or false;row.fade:Set(row.over and 1 or 0) end
            row.entry = entry; row:SetShown(entry ~= nil)
            if entry then
                row.text:SetText(entry.label or "")
                row:SetEnabled(not entry.disabled and not entry.separator)
                if row.icon then PaintIcon(row.icon, entry) end
                if context then
                    row.rule:SetShown(entry.separator == true)
                    row.shortcut:SetText(entry.shortcut or "")
                    row.arrow:SetShown(entry.children ~= nil)
                    row.text:ClearAllPoints(); row.text:SetPoint("LEFT", leftText, 0)
                    row.text:SetPoint("RIGHT", -(entry.children and 24 or math.max(10, C.TextWidth(row.shortcut) + 18)), 0)
                end
                PaintRow(row, absolute)
            end
        end
        empty:SetShown(#visible == 0)
    end
    local measure=C.Text(ctx,popup,"body","");measure:Hide()
    -- Size the list itself to its current viewport; reserve the shared scrollbar gutter only
    -- when there is actual overflow. Keep the popup on the same side while filtering.
    local function Layout(resetPlacement)
        local triggerScale = anchor:GetEffectiveScale()
        local popupScale = popup:GetEffectiveScale()
        local screenScale = UIParent:GetEffectiveScale()
        local screenHeight = UIParent:GetHeight() * screenScale / popupScale
        local screenWidth = UIParent:GetWidth() * screenScale / popupScale
        local wantedRows = math.max(1, math.min(#visible, maxRows))
        local bottom, triggerTop = anchor:GetBottom(), anchor:GetTop()
        local below = bottom and bottom * triggerScale / popupScale - gap or screenHeight
        local above = triggerTop and screenHeight - triggerTop * triggerScale / popupScale - gap or screenHeight
        if resetPlacement then
            placement = below < top + padding + rowHeight * wantedRows and above > below and "above" or "below"
        end
        local side=config.side
        if side then placement=side end
        local available = side and screenHeight-gap*2 or (placement == "above" and above or below)
        local fittedRows = math.max(1, math.floor((available - top - padding) / rowHeight))
        local viewportRows = math.min(wantedRows, fittedRows)
        local scrolling = #visible > viewportRows
        local gutter = scrolling and (G.scrollbarWidth + G.scrollbarGap) or 0
        local menuWidth = math.max(b:GetWidth() * triggerScale / popupScale, config.menuWidth or 0)
        for j = 1, #visible do
            measure:SetText(visible[j].shortcut or "")
            local extra=context and math.max(C.TextWidth(measure)+18,visible[j].children and 24 or 10) or 12
            measure:SetText(visible[j].label or "")
            menuWidth=math.max(menuWidth,C.TextWidth(measure)+leftText+(visible[j].depth or 0)*14+extra+padding*2+gutter)
        end
        if screenWidth > 0 then menuWidth = math.min(menuWidth, screenWidth) end
        if side then
            local _,_,_,_,sideLeft,sideRight = C.FloatingSpace(popup,anchor,10)
            menuWidth = math.min(menuWidth,math.max(1,side=="right" and sideRight or sideLeft))
        end
        local shownHeight, fullHeight = 0, 0
        for j = 1, #visible do
            if j <= viewportRows then shownHeight = shownHeight + RowHeightOf(visible[j]) end
            fullHeight = fullHeight + RowHeightOf(visible[j])
        end
        if #visible == 0 then shownHeight, fullHeight = rowHeight, rowHeight end
        popup:SetSize(menuWidth, top + shownHeight + padding)
        sf:SetSize(math.max(1, menuWidth - padding * 2 - gutter), shownHeight)
        list:SetHeight(fullHeight)
        if search then search:SetWidth(menuWidth - padding * 2) end
        C.PlaceFloating(popup,anchor,placement,side and 10 or gap)
        if config.alignRight and not side then
            popup:ClearAllPoints()
            if placement == "above" then popup:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, gap)
            else popup:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -gap) end
        end
        if context then C.KeepInside(popup, anchor, host, side or placement, side and 10 or gap) end
    end
    local function RevealIndex()
        if not visible[index] then return end
        local offset = sf:GetVerticalScroll()
        local topOfRow = 0
        for i = 1, index - 1 do topOfRow = topOfRow + RowHeightOf(visible[i]) end
        local bottomOfRow = topOfRow + RowHeightOf(visible[index])
        if topOfRow < offset then offset = topOfRow
        elseif bottomOfRow > offset + sf:GetHeight() then offset = bottomOfRow - sf:GetHeight() end
        sf:SetVerticalScroll(math.max(0, math.min(sf:GetVerticalScrollRange() or 0, offset)))
    end
    Filter = function(text, resetPlacement)
        visible = {}
        local needle = (text or ""):lower()
        for _, entry in ipairs(entries) do
            if (entry.label or ""):lower():find(needle, 1, true) then visible[#visible + 1] = entry end
        end
        index, keyboard = 1, false
        while visible[index] and (visible[index].disabled or visible[index].separator) do index = index + 1 end
        if needle == "" and not context then
            for j, entry in ipairs(visible) do
                if not entry.disabled and EntryValue(entry) == selected then index = j; break end
            end
        end
        sf:SetVerticalScroll(0); Paint(); Layout(resetPlacement); RevealIndex()
        if placeholder then placeholder:SetShown(needle == "") end
    end
    local function EnsureRows(n)
    for i = #rows+1, math.min(n,maxRows+1) do
        local row = C.Frame(ctx, "Button", list); row:SetHeight(rowHeight)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * rowHeight); row:SetPoint("TOPRIGHT", 0, -(i - 1) * rowHeight)
        row.hover = C.Fill(ctx, row, "hoverBackground", .8); row.hover:SetAlpha(0)
        row.fade=ctx:Fader(row,function(v) row.hover:SetAlpha(v) end,0)
        row.selected = C.OptionSelection(ctx,row,rowHeight-2)
        row.focus = C.Fill(ctx, row, "focus", 1, "OVERLAY")
        row.focus:ClearAllPoints(); row.focus:SetSize(2, rowHeight - 12); row.focus:SetPoint("RIGHT", -4, 0); row.focus:Hide()
        row.mark = C.Art(ctx, row, "Controls/checkmark", "OVERLAY"); row.mark:SetSize(G.iconSmall, G.iconSmall); row.mark:SetPoint("LEFT", 5, 0)
        if hasIcon then
            row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetPoint("CENTER", row, "LEFT", 39, 0)
        end
        row.text = C.Text(ctx, row, "body", "")
        row.baseFont = { row.text:GetFont() }
        row.text:SetPoint("LEFT", leftText, 0); row.text:SetPoint("RIGHT", -10, 0); row.text:SetWordWrap(false)
        if context then
            row.rule = C.Divider(ctx, row); row.rule:SetPoint("LEFT", 8, 0); row.rule:SetPoint("RIGHT", -8, 0); row.rule:Hide()
            row.shortcut = C.Text(ctx, row, "supporting", "", "supportText"); row.shortcut:SetPoint("RIGHT", -10, 0)
            row.arrow = C.Art(ctx, row, "Controls/dropdown_chevron", "OVERLAY"); row.arrow:SetSize(12, 9); row.arrow:SetPoint("RIGHT", -10, 0); row.arrow:SetRotation(math.pi / 2); row.arrow:Hide()
        end
        row:SetScript("OnEnter", function()
            if childEntry and childEntry~=row.entry then CloseChild(); Paint() end
            row.over = true;ctx:Motion(row.fade,1,"hover"); PaintRow(row, row.entryIndex or i)
            if GameTooltip and row.entry and row.entry.tooltip then
                GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
                GameTooltip:SetText(row.entry.label or "", 1, 1, 1)
                GameTooltip:AddLine(row.entry.tooltip, nil, nil, nil, true)
                GameTooltip:Show()
            end
        end)
        local function HideTip()
            if GameTooltip and GameTooltip:GetOwner() == row then GameTooltip:Hide() end
        end
        row:SetScript("OnLeave", function() row.over = false;ctx:Motion(row.fade,0,"hover"); PaintRow(row, row.entryIndex or i); HideTip() end)
        row:HookScript("OnHide", function() row.over = false;row.fade:Set(0); row.hover:Hide(); HideTip() end)
        row:SetScript("OnClick", function(self) Choose(self.entry,self); PaintRow(self,i) end)
        ctx:Bind(row, function() PaintRow(row, row.entryIndex or i) end)
        rows[i] = row
    end
    end
    EnsureRows(capacity)
    sf:HookScript("OnVerticalScroll",Paint)
    if config.searchable then
        search = C.Input(ctx, popup, width - padding * 2, "", function(text) Filter(text) end)
        search:SetPoint("TOPLEFT", padding, -padding); search:SetTextInsets(29, 8, 0, 0)
        local searchIcon = search:CreateTexture(nil, "ARTWORK")
        searchIcon:SetAtlas("common-search-magnifyingglass"); searchIcon:SetSize(16, 16); searchIcon:SetPoint("LEFT", 8, 0)
        searchIcon:SetVertexColor(ctx:Color("agedBrass"))
        placeholder = C.Text(ctx, search, "body", config.placeholder or "Search options…", "supportText")
        placeholder:SetPoint("LEFT", 29, 0); placeholder:SetPoint("RIGHT", -8, 0); placeholder:SetWordWrap(false)
        search:SetScript("OnArrowPressed", function(_, key)
            if key ~= "UP" and key ~= "DOWN" then return end
            local delta = key == "UP" and -1 or 1
            local nextIndex = index + delta
            while visible[nextIndex] and visible[nextIndex].disabled do nextIndex = nextIndex + delta end
            if visible[nextIndex] then index, keyboard = nextIndex, true; Paint(); RevealIndex() end
        end)
        search:SetScript("OnEnterPressed", function() Choose(visible[index]) end)
        search:SetScript("OnEscapePressed", function() popup:Hide() end)
    end
    function b:OpenMenu()
        if popup:IsShown() then popup:Hide(); return end
        if not self:IsEnabled() then return end
        if sourceOptions then
            rootEntries={}
            for _,entry in ipairs(sourceOptions()) do rootEntries[#rootEntries+1]=entry end
        end
        if sourceOptions then EnsureRows(math.min(#rootEntries,config.maxEntries or 256)) end
        if context or sourceOptions then entries, stack = rootEntries, {} end
        if config.current then ShowValue(config.current()) end
        if search then search:SetText("") end
        Filter("", true); C.OpenFloating(ctx,popup,anchor,config.submenu and "submenu" or "popup"); ctx:Refresh(popup); Layout(true); RevealIndex()
        if search then search:SetFocus() end
    end
    function b:Refresh()
        if sourceOptions then
            rootEntries={};for _,entry in ipairs(sourceOptions()) do rootEntries[#rootEntries+1]=entry end
            entries=rootEntries;EnsureRows(math.min(#entries,config.maxEntries or 256))
        end
        local value=selected;if config.current then value=config.current() end;ShowValue(value)
        if popup:IsShown() then Filter(search and search:GetText() or "") end
    end
    function b:PopupFrame() return popup end
    function b:CloseMenu() popup:Hide() end
    function b:IsMenuOpen() return popup:IsShown() end
    function b:SetMenuSide(side) config.side=side end
    local watched = setmetatable({}, { __mode = "k" })
    function b:SetMenuAnchor(owner, menuWidth, alignRight)
        anchor, config.menuWidth, config.alignRight = owner, menuWidth, alignRight
        popup.owner = owner
        popup:SetScale(owner:GetEffectiveScale() / popup:GetParent():GetEffectiveScale())
        if not watched[owner] then
            owner:HookScript("OnHide", function(self) if anchor == self then popup:Hide() end end)
            watched[owner] = true
        end
    end
    b:HookScript("OnHide", function() popup:Hide() end)
    if anchor ~= b then anchor:HookScript("OnHide", function() popup:Hide() end) end
    b:HookScript("OnDisable", function() popup:Hide() end)
    popup:HookScript("OnHide", function() CloseChild(); if search then search:ClearFocus() end end)
    popup:SetScript("OnEvent", function() if not C.MouseInFloating(ctx,popup,anchor) then popup:Hide() end end)
    popup:HookScript("OnShow", function() popup:RegisterEvent("GLOBAL_MOUSE_DOWN"); if not search then popup:EnableKeyboard(true) end end)
    popup:HookScript("OnHide", function() popup:UnregisterEvent("GLOBAL_MOUSE_DOWN"); if not search then popup:EnableKeyboard(false) end end)
    if not search then
        popup:SetScript("OnKeyDown", function(self, key)
            local handled = key == "ESCAPE" or key == "ENTER" or key == "UP" or key == "DOWN" or key == "LEFT" or key == "RIGHT"
            if not C.IsTopFloating(ctx,popup) then
                if not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(true) end
                return
            end
            if not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(not handled) end
            if key == "ESCAPE" then popup:Hide()
            elseif key == "LEFT" and #stack > 0 then Choose({back = true})
            elseif key == "LEFT" and config.submenu then popup:Hide()
            elseif key == "ENTER" or key == "RIGHT" then Choose(visible[index],rows[index])
            elseif key == "UP" or key == "DOWN" then
                local delta = key == "UP" and -1 or 1
                local nextIndex = index + delta
                while visible[nextIndex] and (visible[nextIndex].disabled or visible[nextIndex].separator) do nextIndex = nextIndex + delta end
                if visible[nextIndex] then index, keyboard = nextIndex, true; Paint(); RevealIndex() end
            end
        end)
    end
    function b:ReviewChoose(i)
        if childMenu and childMenu:IsMenuOpen() then childMenu:ReviewChoose(i) else Choose(visible[i],rows[i]) end
    end
    if context then
        function b:ReviewBack()
            if childMenu and childMenu:IsMenuOpen() then childMenu:CloseMenu(); CloseChild(); Paint()
            elseif #stack>0 then Choose({back=true}) end
        end
    end
    function b:ReviewRow(i) return childMenu and childMenu:IsMenuOpen() and childMenu:ReviewRow(i) or rows[i] end
    function b:SetValue(v) ShowValue(v); popup:Hide() end
    function b:ReviewSearch(v) if search then search:SetText(v) end end
    function b:ReviewScroll(v) sf:SetVerticalScroll(math.max(0, math.min(sf:GetVerticalScrollRange(), v)));Paint() end
    function b:ReviewDetails()
        local selectedRows, focusRows, truncatedRows, selectedIcon = 0, 0, 0, nil
        for j, entry in ipairs(visible) do
            if (context and entry.checked == true) or (not context and (config.multiple and type(selected)=="table" and selected[EntryValue(entry)] or not config.multiple and EntryValue(entry) == selected)) then selectedRows = selectedRows + 1; selectedIcon = entry.icon end
            if keyboard and j == index then focusRows = focusRows + 1 end
            if rows[j] and rows[j].text:IsTruncated() then truncatedRows = truncatedRows + 1 end
        end
        local sub=childMenu and childMenu:IsMenuOpen() and childMenu:ReviewDetails() or nil
        return { popupWidth = popup:GetWidth(), popupHeight = popup:GetHeight(), popupLeft = popup:GetLeft(),
            popupBottom = popup:GetBottom(), popupRight = popup:GetRight(), popupTop = popup:GetTop(),
            viewportWidth = sf:GetWidth(), viewportHeight = sf:GetHeight(), viewportLeft = sf:GetLeft(),
            viewportRight = sf:GetRight(), viewportBottom = sf:GetBottom(), viewportTop = sf:GetTop(),
            scrollbarShown = sf.ScrollBar:IsShown(), scroll = sf:GetVerticalScroll(), visibleRows = #visible,
            selectedRows = selectedRows, focusRows = focusRows, truncatedRows = truncatedRows,
            selection = tostring(selected), selectedIcon = tostring(selectedIcon or ""), keyboardIndex = index,
            placement = placement, menuStrata = popup:GetFrameStrata(), submenuDepth = #stack+(sub and 1+(sub.submenuDepth or 0) or 0), submenuPlacement=sub and sub.placement or (#stack>0 and "in-place" or ""), searchText = search and search:GetText() or "",
            searchFocused = search and search:HasFocus() or false, popupShown = popup:IsShown(), triggerWidth = anchor:GetWidth(),
            selectedArt = D.Asset("Controls/nav_selected_center"), materialArt = D.Asset("Materials/charcoal_panel") }
    end
    ctx:Bind(b, function() ShowValue(selected) end)
    return b
end

-- Square assets share the same prefiltered-size selection and physical-pixel placement.
-- Rotating textures use smooth sampling so the animation cannot jump between snapped texels.
local function Sample(texture, rotating)
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(not rotating) end
end

local function SquareArt(ctx, texture, owner, key, rotating)
    local ppu = D.PixelsPerUnit(owner)
    local size = math.min(owner:GetWidth(), owner:GetHeight())
    local snapped = math.max(1 / ppu, D.SnapLength(size, ppu))
    local asset, pixels = D.SizedAsset(key, snapped * ppu)
    local left, bottom = owner:GetLeft(), owner:GetBottom()
    local x = (owner:GetWidth() - snapped) / 2
    local y = (owner:GetHeight() - snapped) / 2
    if type(left) == "number" then x = D.SnapLength(left + x, ppu) - left end
    if type(bottom) == "number" then y = D.SnapLength(bottom + y, ppu) - bottom end
    texture:ClearAllPoints(); texture:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", x, y)
    texture:SetSize(snapped, snapped)
    if texture.designArtKey ~= asset then SetArt(ctx, texture, asset); texture.designArtKey = asset end
    Sample(texture, rotating)
    return D.Asset(asset), pixels
end

local function TexturePath(texture, fallback)
    local value = texture and texture:GetTexture()
    return value or fallback
end

local function Layer(texture, fallback)
    local layer = texture and texture:GetDrawLayer()
    return layer or fallback
end

-- Native groups run only while their loading specimen is visible and active. The hourglass
-- alternates a smooth half-turn and a pause at each endpoint, rather than continuously spinning.
C.SquareArt = SquareArt

function C.Loading(ctx, parent, size, style)
    local f = C.Frame(ctx, "Frame", parent); f:SetSize(size, size)
    style = style or "forged_ring"
    local hourglass = style == "turning_hourglass"
    local arcKey = "Loading/" .. style .. (hourglass and "" or "_arc")
    local trackKey = not hourglass and "Loading/" .. style .. "_track"
    local track = trackKey and C.Art(ctx, f, trackKey, "BACKGROUND")
    local arc = C.Art(ctx, f, arcKey)
    local arcPath, trackPath, sourcePixels
    local function Layout()
        if track then trackPath = SquareArt(ctx, track, f, trackKey, false) end
        arcPath, sourcePixels = SquareArt(ctx, arc, f, arcKey, true)
    end
    local active, stationary, posed = true, false, nil
    local group = arc.CreateAnimationGroup and arc:CreateAnimationGroup()
    local rotation
    if group then
        rotation = group:CreateAnimation("Rotation")
        rotation:SetDegrees(hourglass and 180 or -360); rotation:SetDuration(hourglass and .35 or 1); rotation:SetOrder(1)
        if hourglass then
            rotation:SetOrigin("CENTER", 0, 0); rotation:SetSmoothing("IN_OUT")
            rotation:SetStartDelay(.4); rotation:SetEndDelay(.4)
        end
        group:SetLooping(hourglass and "BOUNCE" or "REPEAT")
        ctx.loadingGroups = ctx.loadingGroups or {}; ctx.loadingGroups[#ctx.loadingGroups + 1] = group
    end
    local function Stop()
        if group then group:Stop() end
    end
    local function Sync()
        if active and not stationary and posed == nil and f:IsVisible() and not ctx:Get("motion.reduced") and R.Look.Motion.Enabled() then
            if group and not group:IsPlaying() then
                arc:SetRotation(0); group:Play()
            end
        else Stop() end
    end
    f:HookScript("OnShow", function() Layout(); Sync() end)
    f:HookScript("OnHide", Stop)
    f:HookScript("OnSizeChanged", Layout)
    ctx:Bind(f, function() Layout(); Sync() end)
    function f:SetPhase(phase)
        posed = phase; Stop(); arc:SetRotation(phase * 2 * math.pi)
    end
    function f:SetReviewStationary(on)
        stationary = on == true; posed = nil; Stop(); arc:SetRotation(0); Sync()
    end
    function f:SetActive(on)
        active = on == true
        if active then posed = nil end
        Sync()
    end
    function f:ReviewDetails()
        return { style = style, logical = self:GetWidth(), physical = self:GetWidth() * D.PixelsPerUnit(self),
            sourcePixels = sourcePixels or 0, arc = TexturePath(arc, arcPath), arcLayer = Layer(arc, "ARTWORK"),
            arcWidth = arc:GetWidth(), track = TexturePath(track, trackPath) or "none", trackLayer = track and Layer(track, "BACKGROUND") or "none",
            active = active, stationary = stationary, reduced = ctx:Get("motion.reduced") or not R.Look.Motion.Enabled(),
            animation = group and group:IsPlaying() and "elapsed" or (posed ~= nil and "posed" or "stopped"),
            phase = posed or (rotation and rotation:GetProgress()) or 0, smoothPhase = rotation and rotation:GetSmoothProgress() or 0, elapsed = group and group:GetElapsed() or 0,
            degrees = rotation and rotation:GetDegrees() or 0, visible = self:IsVisible() }
    end
    return f
end

-- Optional capped media follows the native StatusBar's value and interior
-- bounds. The fractional tip never rounds up to a complete pair of caps.
local function CappedProgress(ctx, frame, bar, key)
    local fill = C.Frame(ctx, "Frame", bar)
    fill:SetPoint("LEFT", bar)
    local art = C.Slice(ctx, fill, key .. "_fill", frame:GetHeight(), "ARTWORK", { snap = true, span = "span" })
    local function Update()
        local lo, hi = bar:GetMinMaxValues()
        local amount = hi > lo and (bar:GetValue() - lo) / (hi - lo) or 0
        local w, h = bar:GetWidth() * amount, bar:GetHeight()
        fill:SetShown(w > 0 and h > 0)
        if w <= 0 or h <= 0 then return end
        local cap = C.SliceCap(w, h, 1, D.PixelsPerUnit(frame))
        fill:SetSize(w, h)
        art:SetHeight(h, cap)
        art[2]:SetShown(w > 2 * cap)
    end
    bar:HookScript("OnValueChanged", Update)
    bar:HookScript("OnSizeChanged", Update)
    function frame:TintFill(r, g, b) art:Tint(1, 1, { r, g, b }) end
    frame.fillFrame, frame.fillSlices = fill, art
    Update()
end

function C.Progress(ctx, parent, width, height, color, value, label, cappedKey)
    local f = C.Frame(ctx, "Frame", parent); f:SetSize(width, height)
    local track = C.Slice(ctx, f, cappedKey and cappedKey .. "_track" or "Gameplay/status_track", height,
        "BACKGROUND", cappedKey and { snap = true, span = "span" })
    local bar = C.Frame(ctx, "StatusBar", f)
    -- The border comes from a 32-pixel source with a six-pixel interior inset. Use a
    -- proportional inset for thin bars as well. The separately sliced edge covers
    -- the fill corners without placing the opaque original track above the fill.
    local inset = height * (cappedKey and .10 or 6 / 32)
    bar:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -inset); bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, inset)
    local fill, overlay, edge
    bar:SetMinMaxValues(0, 100); bar:SetValue(value)
    if cappedKey then
        CappedProgress(ctx, f, bar, cappedKey)
        f:TintFill(unpack(color))
        local function ResizeTrack()
            local w, h = f:GetWidth(), f:GetHeight()
            local cap = C.SliceCap(w, h, 1, D.PixelsPerUnit(f))
            track:SetHeight(h, cap)
            track[2]:SetShown(w > 2 * cap)
            inset = D.SnapLength(h * .10, D.PixelsPerUnit(f))
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -inset)
            bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, inset)
        end
        f:HookScript("OnSizeChanged", ResizeTrack)
        ResizeTrack()
    else
        local assigned = bar:SetStatusBarTexture(D.Asset("Gameplay/status_fill_neutral"))
        ctx.assets["Gameplay/status_fill_neutral"] = assigned == false and "rejected" or (assigned == true and "accepted" or "assigned; visual check pending")
        bar:SetStatusBarColor(unpack(color))
        fill = bar:GetStatusBarTexture()
        if fill then Sample(fill, true) end
        overlay = C.Frame(ctx, "Frame", f); overlay:SetAllPoints(f); overlay:SetFrameLevel(bar:GetFrameLevel() + 1)
        edge = C.Slice(ctx, overlay, "Gameplay/status_edge", height, "OVERLAY")
    end
    f.track, f.edge = track, edge
    local text
    if label ~= false then
        text = C.Text(ctx, overlay, "gameplayValue", label or tostring(value) .. "%")
        text:SetPoint("CENTER"); text:SetJustifyH("CENTER")
    end
    f:HookScript("OnSizeChanged", function()
        if cappedKey then return end
        local h = f:GetHeight()
        track:SetHeight(h); edge:SetHeight(h)
        inset = h * 6 / 32
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -inset)
        bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, inset)
    end)
    function f:ReviewDetails()
        if cappedKey then
            return { interiorWidth = bar:GetWidth(), interiorHeight = bar:GetHeight(), value = bar:GetValue(),
                fillEndpoint = f.fillFrame:IsShown() and f.fillFrame:GetWidth() or 0,
                fill = f.fillSlices[2]:GetTexture(), track = track[2]:GetTexture() }
        end
        local r, g, b = bar:GetStatusBarColor()
        if type(r) ~= "number" then r, g, b = unpack(color) end
        local currentFill = bar:GetStatusBarTexture()
        local right, left = currentFill and currentFill:GetRight(), bar:GetLeft()
        local endpoint = type(right) == "number" and type(left) == "number" and right - left or "unavailable"
        return { logicalWidth = self:GetWidth(), logicalHeight = self:GetHeight(), inset = inset,
            interiorWidth = bar:GetWidth(), interiorHeight = bar:GetHeight(), fillTextureWidth = fill and fill:GetWidth() or "unavailable",
            fillTextureHeight = fill and fill:GetHeight() or "unavailable", fillEndpoint = endpoint,
            value = bar:GetValue(), color = string.format("%.3f,%.3f,%.3f", r, g, b), visible = self:IsVisible(),
            track = D.Asset("Gameplay/status_track_center"), edge = D.Asset("Gameplay/status_edge_center"),
            fill = TexturePath(currentFill, D.Asset("Gameplay/status_fill_neutral")), fillLayer = Layer(fill, "ARTWORK"),
            barLevel = bar:GetFrameLevel(), edgeLevel = overlay:GetFrameLevel() }
    end
    if not cappedKey and R.StatusBarMaterials then
        R.StatusBarMaterials.Attach(f, bar, fill, D.Asset("Gameplay/status_fill_neutral"))
    end
    return f, bar, text
end

-- The new action sockets have a material edge about six source texels wide. Set the icon
-- behind the aperture and size the inset proportionally, retaining the established table icon.
function C.Icon(ctx, parent, size, icon, socket)
    local frame = C.Frame(ctx, "Frame", parent); frame:SetSize(size, size);frame:EnableMouse(false)
    local socketKey = socket or "Gameplay/icon_socket"
    local art = frame:CreateTexture(nil, "BACKGROUND"); art:SetTexture(icon); Sample(art, false)
    art:SetTexCoord(.08, .92, .08, .92)
    art:SetShown(icon ~= nil)
    local rim = C.Art(ctx, frame, socketKey, "OVERLAY")
    local inset
    local function Layout()
        local ppu = D.PixelsPerUnit(frame)
        inset = socket and math.ceil(frame:GetWidth() * 6 / 64 * ppu) / ppu or 2
        art:ClearAllPoints(); art:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset); art:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
        SquareArt(ctx, rim, frame, socketKey, false)
    end
    frame:HookScript("OnSizeChanged", Layout); frame:HookScript("OnShow", Layout); ctx:Bind(frame, Layout)
    local placeholder
    function frame:SetIcon(value)
        if placeholder then placeholder:Hide() end
        rim:Show(); art:SetTexture(value); art:SetTexCoord(.08,.92,.08,.92); art:SetShown(value~=nil)
    end
    -- A content-state illustration is intentionally unframed, unlike a native
    -- item icon. The same holder preserves layout and resets on selection.
    function frame:SetPlaceholder(draw)
        if not placeholder then placeholder=frame:CreateTexture(nil,"ARTWORK"); placeholder:SetPoint("CENTER") end
        local size=math.min(frame:GetWidth(),frame:GetHeight())
        placeholder:SetSize(size,size); placeholder:SetTexCoord(0,1,0,1)
        placeholder:SetVertexColor(1,1,1); placeholder:SetAlpha(1)
        art:Hide();rim:Hide(); draw(placeholder,size);placeholder:Show()
    end
    function frame:IconInset() return inset end
    return frame, rim, art
end

function C.Socket(ctx, parent, size, icon, variant)
    variant = variant or "dark_iron"
    local b = C.Frame(ctx, "Button", parent); b:SetSize(size, size)
    local inner, rim, art = C.Icon(ctx, b, size, icon, "Gameplay/icon_socket_" .. variant); inner:SetAllPoints(b)
    local cooldown = C.Frame(ctx, "Cooldown", b)
    cooldown:SetPoint("TOPLEFT", art, "TOPLEFT"); cooldown:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT")
    cooldown:SetFrameLevel(inner:GetFrameLevel() + 1)
    cooldown:SetDrawEdge(false); cooldown:SetDrawSwipe(true); cooldown:SetHideCountdownNumbers(false)
    cooldown:SetSwipeTexture(D.Asset("Gameplay/cooldown_mask"), 0, 0, 0, .72); cooldown:Hide()
    local overlay = C.Frame(ctx, "Frame", b); overlay:SetAllPoints(b); overlay:SetFrameLevel(cooldown:GetFrameLevel() + 1)
    local focus = Focus(ctx, overlay)
    local wash = C.Art(ctx, overlay, "Gameplay/highlight_mask", "ARTWORK")
    wash:SetPoint("TOPLEFT", art, "TOPLEFT"); wash:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT"); wash:SetAlpha(.22); wash:Hide()
    local count = C.Text(ctx, overlay, "gameplayValue", ""); count:SetPoint("BOTTOMRIGHT", -4, 4)
    local key = C.Text(ctx, overlay, "gameplayValue", ""); key:SetPoint("TOPLEFT", 4, -4)
    local state, over, down, current = "normal", false, false, "normal"
    local function Cooldown()
        if state == "cooldown" and b:IsVisible() then
            cooldown:SetCooldown(GetTime() - 8, 20); cooldown:Show()
        else cooldown:Clear(); cooldown:Hide() end
    end
    local function Paint()
        current = (state == "disabled" or not b:IsEnabled()) and "disabled" or (down and "pressed" or (over and state == "normal" and "hover" or state))
        focus(current == "selected"); wash:SetShown(current == "hover")
        local brightness = current == "pressed" and .76 or (current == "hover" and 1 or .9)
        rim:SetVertexColor(brightness, brightness, brightness)
        rim:SetAlpha(current == "disabled" and .75 or 1)
        art:SetDesaturated(current == "disabled"); art:SetAlpha(current == "disabled" and .48 or 1)
        art:SetVertexColor(current == "pressed" and .56 or 1, current == "pressed" and .56 or 1, current == "pressed" and .56 or 1)
        inner:SetIcon(state ~= "empty" and icon or nil)
    end
    function b:SetState(nextState, keyText, countText)
        state = nextState; over, down = false, false
        key:SetText(keyText or ""); count:SetText(countText or "")
        Paint(); Cooldown()
    end
    function b:ReviewDetails()
        return { variant = variant, state = current, logical = self:GetWidth(), physical = self:GetWidth() * D.PixelsPerUnit(self),
            socket = TexturePath(rim, D.Asset("Gameplay/icon_socket_" .. variant)), socketLayer = Layer(rim, "OVERLAY"),
            icon = art:IsShown() and TexturePath(art, icon) or "empty", iconLayer = Layer(art, "BACKGROUND"), iconInset = inner:IconInset(),
            iconWidth = art:GetWidth(), iconAlpha = art:GetAlpha(), rimAlpha = rim:GetAlpha(), iconVisible = art:IsShown(),
            cooldownVisible = cooldown:IsShown(), keybind = key:GetText(), count = count:GetText() }
    end
    b:SetScript("OnEnter", function() over = true; Paint() end)
    b:SetScript("OnMouseDown", function() down = true; Paint() end)
    b:SetScript("OnMouseUp", function() down = false; Paint() end)
    b:SetScript("OnLeave", function() over, down = false, false; Paint() end)
    b:HookScript("OnHide", function() over, down = false, false; Cooldown() end)
    b:HookScript("OnShow", function() Paint(); Cooldown() end)
    b:HookScript("OnDisable", Paint); b:HookScript("OnEnable", Paint)
    ctx:Bind(b, Paint)
    return b
end

-- Native vertical slider: Forever's UIPanelScrollBar also maps zero to the top and increasing
-- values to downward movement. Native input handles thumb dragging; no polling or custom drag loop.
function C.VerticalSlices(ctx, bar, anchor, prefix, width, layer)
        local top=C.Art(ctx,bar,"Controls/"..prefix.."_top",layer)
        local middle=C.Art(ctx,bar,"Controls/"..prefix.."_center",layer)
        local bottom=C.Art(ctx,bar,"Controls/"..prefix.."_bottom",layer)
        local cap=width/2
        top:SetPoint("TOPLEFT",anchor,"TOPLEFT"); top:SetPoint("TOPRIGHT",anchor,"TOPRIGHT"); top:SetHeight(cap)
        bottom:SetPoint("BOTTOMLEFT",anchor,"BOTTOMLEFT"); bottom:SetPoint("BOTTOMRIGHT",anchor,"BOTTOMRIGHT"); bottom:SetHeight(cap)
        middle:SetPoint("TOPLEFT",top,"BOTTOMLEFT"); middle:SetPoint("BOTTOMRIGHT",bottom,"TOPRIGHT")
        return top,middle,bottom
    end

-- The one scrollbar look. The slider stays G.scrollbarWidth wide, so it is easy to grab and layouts keep their
-- gutter; only what is drawn is narrow. "standard" for content and tables, "compact" for navigation and narrow panels.
C.SCROLLBAR = { standard = 7, compact = 4 }

-- Skins any vertical slider. Returns the object that owns SetVariant and SetColors.
function C.ScrollRail(ctx, slider, variant)
    local visible = C.SCROLLBAR[variant] or C.SCROLLBAR.standard
    local rail = {}
    local track = slider:CreateTexture(nil, "BACKGROUND")
    local thumb = slider:GetThumbTexture()
    if not thumb then thumb = slider:CreateTexture(nil, "ARTWORK"); thumb:SetSize(visible, G.scrollbarMinThumb); slider:SetThumbTexture(thumb) end
    thumb:SetColorTexture(0, 0, 0, 0)
    local top, middle, bottom = C.VerticalSlices(ctx, slider, thumb, "scrollbar_thumb", visible, "OVERLAY")
    local over, dragging = false, false
    local trackColor, thumbColor
    local white = { 1, 1, 1, 1 }
    local function Paint()
        -- subdued at rest, a little warmer under the pointer and while dragged
        local brightness = dragging and 1.05 or (over and 1 or .8)
        local alpha = (dragging or over) and 1 or .78
        local color = thumbColor or white
        for _, part in ipairs({ top, middle, bottom }) do
            part:SetVertexColor(math.min(1, brightness * color[1]), math.min(1, brightness * color[2]), math.min(1, brightness * color[3]), alpha * (color[4] or 1))
            if part.SetDesaturation then part:SetDesaturation((dragging or over) and .15 or .4) end
        end
        local r, g, b = ctx:Color("agedBrass")
        local t = trackColor or white
        track:SetColorTexture(r * t[1], g * t[2], b * t[3], (over and .2 or .12) * (t[4] or 1))
    end
    local function Size()
        visible = C.SCROLLBAR[variant] or C.SCROLLBAR.standard
        thumb:SetWidth(visible)
        top:SetHeight(visible / 2); bottom:SetHeight(visible / 2)
        track:ClearAllPoints(); track:SetPoint("TOP"); track:SetPoint("BOTTOM"); track:SetWidth(visible)
    end
    function rail:SetVariant(value) variant = value; Size() end
    function rail:SetColors(trackValue, thumbValue) trackColor, thumbColor = trackValue, thumbValue; Paint() end
    slider:HookScript("OnEnter", function() over = true; Paint() end)
    slider:HookScript("OnLeave", function() over = false; Paint() end)
    slider:HookScript("OnMouseDown", function() dragging = true; Paint() end)
    slider:HookScript("OnMouseUp", function() dragging = false; Paint() end)
    slider:HookScript("OnHide", function() over, dragging = false, false; Paint() end)
    ctx:Bind(slider, Paint)
    Size(); Paint()
    return rail
end

function C.Scrollbar(ctx, parent, changed, step, wheelStep, variant)
    local bar = C.Frame(ctx, "Slider", parent)
    bar:SetOrientation("VERTICAL"); bar:SetWidth(G.scrollbarWidth)
    bar:SetValueStep(step or 1)
    if bar.SetObeyStepOnDrag then bar:SetObeyStepOnDrag(true) end
    local rail = C.ScrollRail(ctx, bar, variant)
    local thumb = bar:GetThumbTexture()   -- its height shows how much is in view
    function bar:SetVariant(value) rail:SetVariant(value) end
    function bar:SetColors(track, color) rail:SetColors(track, color) end
    local total, viewport, limit, syncing = 0, 0, 0, false
    local function SizeThumb()
        local height = math.max(1, bar:GetHeight())
        local ratio = total > 0 and math.min(1, viewport / total) or 1
        thumb:SetHeight(math.min(height, math.max(G.scrollbarMinThumb, height * ratio)))
    end
    function bar:SetPosition(value)
        syncing = true
        self:SetValue(math.max(0, math.min(limit, value or 0)))
        syncing = false
    end
    function bar:SetMetrics(length, visible, position)
        total, viewport = math.max(0, length), math.max(0, visible)
        limit = math.max(0, total - viewport)
        if limit<1/math.max(.01,D.PixelsPerUnit(self)) then limit=0 end
        syncing = true; self:SetMinMaxValues(0, math.max(1, limit)); syncing = false
        self:SetPosition(position)
        SizeThumb(); self:SetShown(limit > 0)
    end
    function bar:MoveBy(delta)
        if limit > 0 then self:SetValue(math.max(0, math.min(limit, self:GetValue() + delta))) end
    end
    bar:SetScript("OnSizeChanged", SizeThumb)
    bar:SetScript("OnValueChanged", function(_, value) if not syncing and limit > 0 then changed(value) end end)
    bar:EnableMouseWheel(true)
    bar:SetScript("OnMouseWheel", function(self, delta) self:MoveBy(-delta * (wheelStep or step or 1)) end)
    bar:SetMetrics(0, 0, 0)
    return bar
end

function C.Scroll(ctx, parent, variant)
    local scroll = C.Frame(ctx, "ScrollFrame", parent)
    scroll.designScroll = true
    local content = C.Frame(ctx, "Frame", scroll); content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    local bar = C.Scrollbar(ctx, scroll, function(value) scroll:SetVerticalScroll(value) end, 1, G.tableRowHeight, variant)
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", G.scrollbarGap, 0)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", G.scrollbarGap, 0)
    scroll.ScrollBar = bar
    local updatingRange, refreshing, dirty, pending = false, false, false, nil
    local function CancelLayout()
        if pending then pending:Cancel(); pending = nil end
    end
    local function Range()
        if updatingRange then return end
        updatingRange = true
        local height = math.max(0, scroll:GetHeight())
        local total = math.max(0, content:GetHeight())
        local limit = math.max(0, total - height)
        local position = math.min(limit, scroll:GetVerticalScroll())
        if scroll:GetVerticalScroll() ~= position then scroll:SetVerticalScroll(position) end
        bar:SetMetrics(total, height, position)
        updatingRange = false
    end
    -- Native ScrollFrame draw and clip geometry may lag behind child reanchoring.
    -- Refresh once after a layout transaction, not once per changed row/region.
    -- A hidden viewport defers the update until its next show.
    function scroll:RefreshLayout()
        if refreshing or not self:IsVisible() then dirty = true; return end
        CancelLayout()
        refreshing, dirty = true, false
        if self.UpdateScrollChildRect then self:UpdateScrollChildRect() end
        Range()
        refreshing, dirty = false, false
    end
    function scroll:RequestLayout()
        if refreshing then return end
        dirty = true
        if pending or not self:IsVisible() then return end
        if C_Timer and C_Timer.NewTimer then
            pending = C_Timer.NewTimer(0, function()
                pending = nil
                if dirty and self:IsVisible() then self:RefreshLayout() end
            end)
        else self:RefreshLayout() end
    end
    content:HookScript("OnSizeChanged", function()
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        Range()
        scroll:RequestLayout()
    end)
    scroll:SetScript("OnSizeChanged", function(_, width)
        if content:GetWidth() ~= math.max(1, width) then content:SetWidth(math.max(1, width)) end
        Range(); scroll:RequestLayout()
    end)
    scroll:SetScript("OnScrollRangeChanged", Range)
    scroll:SetScript("OnVerticalScroll", function(_, value) bar:SetPosition(value); scroll:RequestLayout() end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta) bar:MoveBy(-delta * G.tableRowHeight) end)
    scroll:HookScript("OnShow", function() Range(); scroll:RequestLayout() end)
    scroll:HookScript("OnHide", CancelLayout)
    return scroll, content
end

-- Native IsVisible also returns true for a child scrolled out of view. Compare
-- actual rectangles in common screen units when deciding whether a floating
-- detail belongs to a visible anchor. Unknown geometry is reported separately.
function C.InScrollViewport(frame, full)
    if not frame:IsVisible() then return false end
    local function Rect(node)
        local x, y, w, h = node:GetRect()
        if type(x) ~= "number" or type(y) ~= "number" or type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then return end
        local scale = node:GetEffectiveScale()
        return x * scale, y * scale, (x+w) * scale, (y+h) * scale
    end
    local left, bottom, right, top = Rect(frame)
    if not left then return nil end
    local parent = frame:GetParent()
    while parent do
        if parent.designScroll == true then
            local x, y, r, t = Rect(parent)
            if not x then return nil end
            if full then
                if left < x-.5 or bottom < y-.5 or right > r+.5 or top > t+.5 then return false end
            elseif right <= x or left >= r or top <= y or bottom >= t then return false
            else left, bottom, right, top = math.max(left,x), math.max(bottom,y), math.min(right,r), math.min(top,t) end
        end
        parent = parent:GetParent()
    end
    return true
end

-- Whole-copper amounts from a caller's data. Prefer the Forever currency helper, and retain
-- the standard coin artwork on clients that do not provide the helper.
local function CoinParts(copper)
    if (issecretvalue and issecretvalue(copper)) or type(copper) ~= "number" or copper ~= copper
        or copper < 0 or copper > 9007199254740991 or copper ~= math.floor(copper) then return nil end
    return math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
end

local coinArt = { "Interface\\MoneyFrame\\UI-GoldIcon", "Interface\\MoneyFrame\\UI-SilverIcon", "Interface\\MoneyFrame\\UI-CopperIcon" }
local denominations = { "gold", "silver", "copper" }
function C.ForgedCoinSuffixes(size, physicalSize)
    local suffixes = {}
    for i, kind in ipairs(denominations) do
        local path = D.Asset(D.SizedAsset("Currency/" .. kind, physicalSize)) or coinArt[i]
        suffixes[kind] = ("|T%s:%d:%d:0:0|t"):format(path, size, size)
    end
    return suffixes
end

function C.CoinText(copper, size, style, physicalSize)
    local gold, silver, small = CoinParts(copper)
    if gold == nil then return "" end
    size = size or D.Tokens.typography.table.size
    local currency = C_CurrencyInfo
    if style ~= "forged" and currency and currency.GetCoinTextureString then
        local ok, text = pcall(currency.GetCoinTextureString, copper, size)
        if ok and not (issecretvalue and issecretvalue(text)) and type(text) == "string" and text:find("|T", 1, true) then return text end
    end
    local parts = {}
    local forged = style == "forged" and C.ForgedCoinSuffixes(size, physicalSize or size)
    local function Coin(n, index)
        local suffix = forged and forged[denominations[index]] or ("|T%s:%d:%d:0:0|t"):format(coinArt[index], size, size)
        parts[#parts + 1] = ("%.0f %s"):format(n, suffix)
    end
    if gold > 0 then Coin(gold, 1) end
    if silver > 0 then Coin(silver, 2) end
    if small > 0 or #parts == 0 then Coin(small, 3) end
    return table.concat(parts, "  ")
end

-- Actual denomination textures, kept as separate regions so coin artwork is visible even in a
-- renderer that cannot draw inline text markup. Right-align the complete amount as one group.
function C.MoneyCell(ctx, parent)
    local cell = C.Frame(ctx, "Frame", parent); cell:SetHeight(D.Tokens.typography.table.lineHeight + 4)
    local groups = {}
    local amount
    for i, path in ipairs(coinArt) do
        local icon = cell:CreateTexture(nil, "ARTWORK"); icon:SetTexture(path)
        local text = C.Text(ctx, cell, "table", ""); text:SetWordWrap(false); text:SetJustifyH("RIGHT")
        groups[i] = { icon = icon, text = text }
    end
    local function Paint()
        local gold, silver, copper = CoinParts(amount)
        if gold == nil then for _, group in ipairs(groups) do group.icon:Hide(); group.text:Hide() end; return end
        local parts = { gold, silver, copper }
        local x, size = 0, math.max(12, ctx:Get("typography.table.size"))
        for i = 3, 1, -1 do
            local group, value = groups[i], parts[i]
            local show = value > 0 or (i == 3 and amount == 0)
            group.icon:SetShown(show); group.text:SetShown(show)
            if show then
                group.text:SetText(string.format("%.0f", value))
                local width = C.TextWidth(group.text) + 2
                group.icon:SetSize(size, size); group.icon:ClearAllPoints(); group.icon:SetPoint("RIGHT", cell, "RIGHT", -x, 0)
                group.text:ClearAllPoints(); group.text:SetPoint("RIGHT", group.icon, "LEFT", -2, 0); group.text:SetWidth(width)
                x = x + width + size + 7
            end
        end
    end
    function cell:SetAmount(value) if amount ~= value then amount = value; Paint() end end
    ctx:Bind(cell, Paint)
    return cell
end

-- One continuous header, quiet row rules, consistently framed artwork and fixed numeric alignment.
-- Filtering and sorting rebuild the result list; scrolling only repaints the bounded pool.
-- Illustrated empty/unavailable state shared by feature adapters and Studio.
function C.EmptyState(ctx,parent,options)
    options=options or {}
    local f=C.Frame(ctx,"Frame",parent);f:SetSize(420,208);f:SetPoint("CENTER")
    f.art=f:CreateTexture(nil,"ARTWORK");f.art:SetSize(60,60);f.art:SetPoint("TOP",0,0)
    if options.draw then options.draw(f.art,60) end
    f.title=C.Text(ctx,f,"sectionTitle",options.title or "");f.title:SetPoint("TOPLEFT",0,-74);f.title:SetPoint("TOPRIGHT",0,-74);f.title:SetJustifyH("CENTER")
    f.text=C.Text(ctx,f,"body",options.text or "");f.text:SetPoint("TOPLEFT",0,-108);f.text:SetPoint("TOPRIGHT",0,-108);f.text:SetHeight(54);f.text:SetWordWrap(true);f.text:SetJustifyH("CENTER")
    f.action=C.Button(ctx,f,options.actionLabel or "",180,"secondary",options.onAction);f.action:SetPoint("TOP",0,-174);f.action:SetShown(options.onAction~=nil)
    function f:SetContent(title,text) self.title:SetText(title or "");self.text:SetText(text or "") end
    local function Layout() local w=parent:GetWidth();if w>0 then f:SetWidth(math.min(420,math.max(1,w-40))) end end
    parent:HookScript("OnSizeChanged",Layout);Layout()
    return f
end

-- Shared table status presentation. Domain controllers supply state explicitly;
-- descriptive text is never interpreted as a loading or error signal.
function C.DataState(ctx,parent,options)
    options=options or {}
    local f=C.Frame(ctx,"Frame",parent);f:SetSize(290,144);f:SetPoint("CENTER",parent,"CENTER",0,-8);f:Hide()
    f.loader=C.Loading(ctx,f,32);f.loader:SetPoint("TOP",0,-4)
    f.headline=C.Text(ctx,f,"sectionTitle","");f.headline:SetPoint("TOP",0,-40)
    f.detail=C.Text(ctx,f,"supporting","");f.detail:SetPoint("TOPLEFT",0,-65);f.detail:SetPoint("TOPRIGHT",0,-65)
    f.detail:SetHeight(40);f.detail:SetWordWrap(true);f.detail:SetJustifyH("CENTER")
    f.retry=C.Button(ctx,f,"Retry",92,"secondary",options.retry);f.retry:SetPoint("TOP",0,-108);f.retry:Hide()
    function f:SetState(state,title,detail)
        self.headline:SetText(title or "");self.detail:SetText(detail or "")
        self.loader:SetShown(state=="loading");self.retry:SetShown(state=="error" and options.retry~=nil)
        self:SetShown(state~="ready")
    end
    parent:HookScript("OnSizeChanged",function() local w=parent:GetWidth();if w>0 then f:SetWidth(math.min(420,math.max(1,w-28))) end end)
    return f
end

function C.Table(ctx, parent, columns, capacity, choose, options)
    options = options or {}
    local frame = C.Frame(ctx, "Frame", parent)
    local maxCapacity = capacity
    local header = C.Frame(ctx, "Frame", frame); header:SetHeight(G.tableHeaderHeight)
    local gutter = G.scrollbarWidth + G.scrollbarGap
    header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT", -gutter, 0)
    frame.headerSurface=C.HeaderSurface(ctx,header,0,G.tableHeaderHeight)
    local rows, headings = {}, {}
    local sortKey, ascending = options.sortKey or columns[1].key, options.ascending ~= false
    local selected, rowHeight, iconSize = nil, G.tableRowHeight, G.tableIconSize
    local items, query, filter, state, visible = {}, "", nil, "ready", {}
    local first = 1
    local status = C.Text(ctx, frame, "supporting", "", "supportText")
    status:SetPoint("BOTTOMLEFT", 0, 0)
    local layoutWidth, layoutIcon, layoutFont
    local ancestorScroll = parent
    while ancestorScroll and ancestorScroll.designScroll ~= true do ancestorScroll = ancestorScroll:GetParent() end
    local function RefreshViewport()
        if ancestorScroll then ancestorScroll:RequestLayout() end
    end
    local bar
    local message=C.DataState(ctx,frame,{retry=function() if options.retry then options.retry() else frame:SetState("ready") end end})
    local loader,headline,detail,retry=message.loader,message.headline,message.detail,message.retry
    local refresh=C.Loading(ctx,frame,18); refresh:SetPoint("BOTTOMRIGHT",-gutter,2); refresh:Hide()

    local function LayoutCells()
        local width = frame:GetWidth() - gutter
        -- A newly anchored composite table can report zero during its first
        -- layout. Never publish a row or coin anchor against that transient width.
        if width <= 0 then local changed=layoutWidth~=nil; layoutWidth=nil; return changed end
        local fontSize = ctx:Get("typography.tableHeader.size")
        if layoutWidth and math.abs(layoutWidth - width) < .01 and layoutIcon == iconSize and layoutFont == fontSize then return false end
        layoutWidth, layoutIcon, layoutFont = width, iconSize, fontSize
        local compact = width < 650
        local function Minimum(col) return (compact and col.compactMin) or col.min or 0 end
        local minimum, weight = 0, 0
        for _, col in ipairs(columns) do minimum = minimum + Minimum(col); weight = weight + col.fraction end
        local x, pad = 0, compact and 4 or G.tableCellPadding
        for i, col in ipairs(columns) do
            local w = Minimum(col) * math.min(1, width / math.max(1, minimum)) + math.max(0, width - minimum) * col.fraction / weight
            local heading = headings[i]
            heading:ClearAllPoints(); heading:SetPoint("TOPLEFT", header, "TOPLEFT", x, 0); heading:SetSize(w, G.tableHeaderHeight)
            heading.text:SetText(col.label)
            if C.TextWidth(heading.text)>w-pad*2-12 then heading.text:SetText(col.shortLabel or col.label) end
            heading.text:ClearAllPoints(); heading.text:SetPoint("LEFT", pad, 0); heading.text:SetPoint("RIGHT", -pad - 12, 0)
            heading.arrow:SetState(col.key==sortKey,ascending)
            for _, row in ipairs(rows) do
                local cell = row.cells[i]
                local inset = i == 1 and row.icon and iconSize + 16 or pad
                cell:ClearAllPoints(); cell:SetPoint("LEFT", row, "LEFT", x + inset, 0)
                cell:SetWidth(math.max(1, w - inset - pad - 12))
            end
            x = x + w
        end
        return true
    end

    local function PaintHeader()
        for i, col in ipairs(columns) do
            local h = headings[i]
            h.arrow:SetShown(col.key == sortKey)
            h.arrow:SetState(col.key==sortKey,ascending)
            h.text:SetTextColor(ctx:Color(i == 1 and "accentText" or "bodyText"))
        end
    end

    local function PaintRows(force)
        first = math.max(1, math.min(first, math.max(1, #visible - capacity + 1)))
        frame.first = first
        if bar then bar:SetPosition(first - 1) end
        for i, row in ipairs(rows) do
            local item = i <= capacity and visible[first + i - 1] or nil
            local previous = row.item
            row.item = item
            local shown = item ~= nil and layoutWidth ~= nil
            if shown then
                if previous~=item then row.visualState:Reset() end
                row.visualState:SetSelected(item.id == selected)
                if previous ~= item or force or not row:IsShown() then
                    if row.icon then row.icon:SetIcon(item.icon); row.icon:Show() end
                    for j, col in ipairs(columns) do
                        local cell = row.cells[j]
                        local value = item[col.key]
                        if col.coin then cell:SetAmount(value)
                        else
                            cell:SetText(col.format and col.format(value) or tostring(value or ""))
                            if j == 1 and item.color then cell:SetTextColor(unpack(item.color)) else cell:SetTextColor(ctx:Color("bodyText")) end
                        end
                    end
                end
            elseif previous or row:IsShown() then
                -- Clear the child regions before hiding a recycled row. A stale
                -- item texture or coin region must never outlive its row.
                row.visualState:Reset()
                if row.icon then row.icon:SetIcon(nil); row.icon:Hide() end
                for j, col in ipairs(columns) do
                    if col.coin then row.cells[j]:SetAmount(nil) else row.cells[j]:SetText("") end
                end
            end
            row:SetShown(shown)
            if shown and previous~=item then row.visualState:SyncPointer() end
            if previous ~= item and R.Interact and R.Interact.RefreshTip then R.Interact.RefreshTip(row) end
        end
        local loading=state=="Loading…"; local refreshing=state=="refreshing"
        local errorState=state~="ready" and not loading and not refreshing
        local empty=state=="ready" and #visible==0
        message:SetShown(loading or errorState or empty); loader:SetShown(loading); retry:SetShown(errorState)
        headline:SetText(loading and "Searching auctions…" or (errorState and "Unable to load" or "No results"))
        detail:SetText(loading and "Please wait" or (errorState and "The request could not be completed." or "Try a different search or filter."))
        refresh:SetShown(refreshing)
        status:SetText(refreshing and "Refreshing…" or ((state=="ready" and #visible>0) and (first.."–"..math.min(first+capacity-1,#visible).." of "..#visible.." results") or ""))
        RefreshViewport()
    end
    local function Rebuild()
        visible = {}
        if state == "ready" or state == "refreshing" then
            local needle = query:lower()
            for _, item in ipairs(items) do
                if (not filter or filter(item)) and tostring(item[columns[1].key]):lower():find(needle, 1, true) then visible[#visible + 1] = item end
            end
            table.sort(visible, function(a, b)
                if a[sortKey] == b[sortKey] then return a.id < b.id end
                if ascending then return a[sortKey] < b[sortKey] end
                return a[sortKey] > b[sortKey]
            end)
        end
        frame.visible = visible
        if selected then
            local found = false
            for _, item in ipairs(visible) do if item.id == selected then found = true; break end end
            if not found then selected = nil; if choose then choose(nil) end end
        end
        first = 1; bar:SetMetrics(#visible, capacity, 0); PaintHeader(); PaintRows(true)
    end
    for i, col in ipairs(columns) do
        local h = C.Frame(ctx, "Button", header)
        h.text = C.Text(ctx, h, "tableHeader", col.label)
        h.text:SetPoint("LEFT", G.tableCellPadding, 0); h.text:SetPoint("RIGHT", -G.tableCellPadding - 12, 0)
        h.text:SetJustifyH(col.numeric and "RIGHT" or "LEFT"); h.text:SetWordWrap(false)
        h.arrow=C.SortIndicator(ctx,h,h.text,col.numeric)
        h.headerFeedback=C.HeaderFeedback(ctx,h)
        h:SetScript("OnClick", function()
            if sortKey == col.key then ascending = not ascending else sortKey, ascending = col.key, true end
            Rebuild()
        end)
        headings[i] = h
    end
    for i = 1, capacity do
        local row = C.Frame(ctx, "Button", frame); row:SetHeight(rowHeight); row.cells = {}
        row:SetPoint("TOPLEFT", 0, -G.tableHeaderHeight - (i - 1) * rowHeight); row:SetPoint("TOPRIGHT", -gutter, -G.tableHeaderHeight - (i - 1) * rowHeight)
        row.visualState=C.RowState(ctx,row,{managed=true})
        row.selection,row.marker=row.visualState.sel,row.visualState.marker
        if columns[1].icon then row.icon = C.Icon(ctx, row, iconSize); row.icon:SetPoint("LEFT", 6, 0) end
        local divider = C.Divider(ctx, row); divider:SetPoint("BOTTOMLEFT", 6, 0); divider:SetPoint("BOTTOMRIGHT", -6, 0); divider:SetAlpha(.28)
        for j, col in ipairs(columns) do
            if col.coin then row.cells[j] = C.MoneyCell(ctx, row)
            else
                local text = C.Text(ctx, row, "table", "")
                text:SetWordWrap(false); text:SetMaxLines(1); text:SetJustifyH(col.numeric and "RIGHT" or "LEFT")
                row.cells[j] = text
            end
        end
        row:SetScript("OnClick", function(self) if self.item then frame:SetSelection(self.item.id) end end)
        if R.Interact and options.rowTooltip then
            R.Interact.Tip(row, nil, function(self) return self.item and options.rowTooltip(self.item) end)
        elseif R.Interact and R.Interact.TipTruncated then
            R.Interact.TipTruncated(row, row.cells[1], function(self) return self.item and self.item[columns[1].key] end)
        end
        row:HookScript("OnEnter", function() row.visualState:SetHot(true) end); row:HookScript("OnLeave", function() row.visualState:SetHot(false) end)
        row:EnableMouseWheel(true); row:SetScript("OnMouseWheel", function(_, delta) frame:Scroll(delta) end)
        rows[i] = row
    end
    bar = C.Scrollbar(ctx, frame, function(value) first = math.floor(value + .5) + 1; PaintRows() end)
    bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -G.tableHeaderHeight)
    bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 24)
    frame:SetHeight(G.tableHeaderHeight + capacity * rowHeight + 24)
    frame:SetScript("OnSizeChanged", function() if LayoutCells() then PaintRows(true) end end)
    function frame:SetSelection(id)
        local found
        if id ~= nil then for _, item in ipairs(visible) do if item.id == id then found = item; break end end end
        selected = found and id or nil
        PaintRows(); if choose then choose(found) end
    end
    function frame:SetItems(list) items = list; Rebuild() end
    function frame:SetQuery(text) query = text or ""; Rebuild() end
    function frame:SetFilter(fn) filter = fn; Rebuild() end
    function frame:SetState(value) if state ~= value then state = value; Rebuild() end end
    function frame:GetRowHeight() return rowHeight end
    function frame:SetCapacity(count)
        count = math.max(1, math.min(maxCapacity, math.floor(count)))
        if count == capacity then return end
        capacity = count
        first = math.min(first, math.max(1, #visible - capacity + 1))
        self:SetHeight(G.tableHeaderHeight + capacity * rowHeight + 24)
        bar:SetMetrics(#visible, capacity, first - 1); PaintRows()
    end
    function frame:SetDense(dense)
        local nextHeight = dense and G.denseTableRowHeight or G.tableRowHeight
        if nextHeight == rowHeight then return end
        rowHeight = nextHeight
        iconSize = dense and G.denseTableIconSize or G.tableIconSize
        for i, row in ipairs(rows) do
            local y = -G.tableHeaderHeight - (i - 1) * rowHeight
            row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, y); row:SetPoint("TOPRIGHT", -gutter, y); row:SetHeight(rowHeight)
            if row.marker then row.marker:SetHeight(rowHeight - 6) end
            if row.icon then row.icon:SetSize(iconSize, iconSize) end
        end
        self:SetHeight(G.tableHeaderHeight + capacity * rowHeight + 24)
        if LayoutCells() then PaintRows(true) else RefreshViewport() end
    end
    function frame:Scroll(delta) bar:MoveBy(-delta) end
    frame:EnableMouseWheel(true); frame:SetScript("OnMouseWheel", function(self, delta) self:Scroll(delta) end)
    frame.rows, frame.headings, frame.scrollbar = rows, headings, bar
    frame.reviewLoading, frame.reviewRefresh = loader, refresh
    function frame:GetSort() return sortKey, ascending end
    function frame:ReviewDetails()
        local populated, headerVisible, badParents = 0, 0, 0
        for _, heading in ipairs(headings) do if heading:IsVisible() then headerVisible = headerVisible + 1 end end
        for _, row in ipairs(rows) do
            if row:IsVisible() and row.item then populated = populated + 1 end
            if row:GetParent() ~= frame then badParents = badParents + 1 end
            if row.icon and row.icon:GetParent() ~= row then badParents = badParents + 1 end
            for _, cell in ipairs(row.cells) do if cell:GetParent() ~= row then badParents = badParents + 1 end end
        end
        return {first=first, last=math.min(first+capacity-1,#visible), total=#visible, capacity=capacity,
            populated=populated, headings=headerVisible, badParents=badParents, layoutReady=layoutWidth~=nil,
            caption=status:GetText(), firstItem=rows[1].item and rows[1].item.id or "", rowHeight=rowHeight,
            tableState=state, message=message:IsVisible() and headline:GetText() or ""}
    end
    ctx:Bind(frame, function() LayoutCells(); PaintHeader(); PaintRows(true) end)
    Rebuild()
    return frame
end
