-- TwichUI: Navigation, the frame
-- A compact frame while navigating: the destination's name, the next instruction, the distances (each labelled with what
-- it measures), the state when it isn't simply "following", and two controls: Stop and Recalculate. The arrow can sit in
-- it (Arrow attached) or on its own.
--   Distances: "Route" is what is left along the route; "Next" is the distance to its next corner; "Straight" is the
--     straight line to the destination. With no route only the straight line is given, and said to be one. No travel time
--     is shown: mounts, speed and the way you walk make any figure a guess.
--   Click-through: locked (the default), only the two buttons take the mouse; unlocked, the frame can be dragged and its
--     place is kept (ui.navigation.position, this screen's, not shared). Reset position in the settings puts it back.
--     With "Use EllesmereUI Unlock Mode" on and EllesmereUI there (nav/Unlock.lua), that mover places it instead: the frame
--     is anchored to the mover's stand-in, the same saved place, and dragging it here is off.
--   Look: the frame's background and border are a MenuStyle look (ui.navigationLook: works without EllesmereUI); text in
--     the chosen font, size and colours; a teal accent rule across the top. Nothing flashes; state changes are words.
--   Theme: "classic" is the look above. "wayfarer" draws a leather panel with a bronze frame instead (media/nav/, cut by
--     tools/make_nav_wayfarer_art.py from assets/nav-wayfarer-source.png): nine textures on this same frame, behind the text,
--     made the first time the theme is used and only shown while it is chosen. The Classic background and border are cleared
--     then and drawn again when it is switched back. Only the look's two opacities still apply. Appearance only.
--   Text is set only when it changed, and the layout redone only when the look or a line's height changed. Updated on
--     Nav.lua's events (four times a second at most while moving), never per frame.
-- The settings preview is a second frame from the same code (NF.New(true)): it shows sample values, says "Preview", and
-- never touches navigation.

local R = TwichUI
local NV, NP = R.Nav, R.NavPrefs
local NF = {}
R.NavFrame = NF

local WIDTH = 250
local PAD = 8

-- The Wayfarer theme's pieces (tools/make_nav_wayfarer_art.py): the art's texels are two to a UI unit, so a 30 texel corner
-- is 15 units and a 16 texel rail is 8; the leather tiles at its own size, one texel to a unit.
local ATLAS = R.PATH .. [[media\nav\wayfarer.tga]]
local LEATHER = R.PATH .. [[media\nav\wayfarer-leather.tga]]
local CORNER, RAIL, WAY_INSET = 15, 8, 10      -- content sits WAY_INSET in (Classic's is PAD): the rail, then a little leather
local CELL, ATLAS_W = 32, 256                  -- eight cells in a row: tl tr bl br, top bottom, left right

local function Piece(f, cell, ox, oy, w, h, sub)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, sub)
    t:SetTexture(ATLAS)
    t:SetTexCoord((cell * CELL + ox) / ATLAS_W, (cell * CELL + ox + w) / ATLAS_W, oy / CELL, (oy + h) / CELL)
    return t
end

-- The nine textures, made once for a frame. Under the text (they are this frame's own background layer).
local function Shell(f)
    local s = f.wayfarer
    if s then return s end
    s = { frame = {} }
    f.wayfarer = s
    s.center = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    s.center:SetTexture(LEATHER, "REPEAT", "REPEAT")
    s.center:SetHorizTile(true)
    s.center:SetVertTile(true)
    s.center:SetPoint("TOPLEFT", f, "TOPLEFT", RAIL - 1, -(RAIL - 1))       -- a unit under the rails: no gap at any scale
    s.center:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(RAIL - 1), RAIL - 1)
    local list = s.frame
    local function Add(t) list[#list + 1] = t return t end
    local top = Add(Piece(f, 4, 12, 8, 8, 16, -7))
    top:SetHeight(RAIL)
    top:SetPoint("TOPLEFT", f, "TOPLEFT", CORNER, 0)
    top:SetPoint("TOPRIGHT", f, "TOPRIGHT", -CORNER, 0)
    local bottom = Add(Piece(f, 5, 12, 8, 8, 16, -7))
    bottom:SetHeight(RAIL)
    bottom:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", CORNER, 0)
    bottom:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -CORNER, 0)
    local left = Add(Piece(f, 6, 8, 12, 16, 8, -7))
    left:SetWidth(RAIL)
    left:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -CORNER)
    left:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, CORNER)
    local right = Add(Piece(f, 7, 8, 12, 16, 8, -7))
    right:SetWidth(RAIL)
    right:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -CORNER)
    right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, CORNER)
    for cell, where in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local c = Add(Piece(f, cell - 1, 1, 1, 30, 30, -6))
        c:SetSize(CORNER, CORNER)
        c:SetPoint(where, f, where, 0, 0)
    end
    return s
end

-- Draws the theme's shell (or hides it). Classic's background and border are cleared while it shows; the look draws them again
-- on the next Style when the theme is Classic. Opacity is the look's own: the background's for the leather, the border's for the frame.
local function ApplyShell(f, on)
    local s = on and Shell(f) or f.wayfarer
    if not s then return end
    if on then
        if f.twichBorders then R.Borders.Hide(f.twichBorders) end
        if f.ClearBackdrop then f:ClearBackdrop() end
        local bevel = f.twichBevel
        if bevel then bevel.top:Hide(); bevel.bottom:Hide() end
        s.center:SetAlpha(NP.Look.Get("bgOpacity") / 100)
        for _, t in ipairs(s.frame) do t:SetAlpha(NP.Look.Get("borderOpacity") / 100) end
    end
    s.center:SetShown(on)
    for _, t in ipairs(s.frame) do t:SetShown(on) end
end

local function Width() return math.floor(WIDTH * NP.Get("textSize") / 12 + 0.5) end

local STATE_WORDS = {
    loading = "Loading walking maps…", calculating = "Calculating route…", recalculating = "Recalculating route…",
    unavailable = "Position unavailable", noroute = "No way there", arrived = "Arrived",
}

local Frame = {}
Frame.__index = Frame

local function Paint(fs, hex, mult)
    local r, g, b = NP.Rgb(hex)
    mult = mult or 1
    fs:SetTextColor(r * mult, g * mult, b * mult)
end

local function NewButton(parent, label, onClick, tip)
    local b = CreateFrame("Button", nil, parent)
    b:RegisterForClicks("LeftButtonUp")
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.label:SetPoint("CENTER")
    b.label:SetText(label)
    b:SetScript("OnClick", onClick)
    if R.GameplayLook then
        b.face = R.GameplayLook.Slice(b, "Controls/button_neutral", 18)
        b.face:Tint(0.82, 0.98)
        b:HookScript("OnMouseDown", function(self) self.face:Tint(0.68) end)
        b:HookScript("OnMouseUp", function(self) self.face:Tint(self:IsMouseOver() and 1 or 0.82) end)
    end
    b:SetScript("OnEnter", function(self)
        if self.face then self.face:Tint(1) end
        local r, g, bl = NP.Rgb(NP.Get("accentColor"))
        self.label:SetTextColor(math.min(1, r + 0.25), math.min(1, g + 0.25), math.min(1, bl + 0.25))
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(label, 1, 1, 1)
        GameTooltip:AddLine(tip, 0.80, 0.78, 0.72, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        if self.face then self.face:Tint(0.82) end
        Paint(self.label, NP.Get("textColor"), 0.8)
        GameTooltip:Hide()
    end)
    return b
end

function NF.New(preview, previewName)
    local self = setmetatable({ preview = preview, last = {} }, Frame)
    local f = CreateFrame("Frame", preview and (previewName or "TwichUINavigationPreview") or "TwichUINavigation", UIParent, "BackdropTemplate")
    self.f = f
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(false)
    f:Hide()
    f.accent = f:CreateTexture(nil, "ARTWORK")
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)
    f.line = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.line:SetJustifyH("LEFT")
    f.line:SetWordWrap(true)
    f.meta = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.meta:SetJustifyH("LEFT")
    f.meta:SetWordWrap(true)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.note:SetJustifyH("LEFT")
    f.note:SetWordWrap(true)
    if not preview then
        f.stop = NewButton(f, "Stop", function() NV.Stop("stopped") end, "Ends navigation. Your pins and waypoint are not changed.")
        f.again = NewButton(f, "Recalculate", function() NV.Recalculate() end, "Plans the route again from where you are now.")
        f:SetScript("OnDragStart", function(fr) if not NP.Get("locked") then fr:StartMoving() end end)
        f:SetScript("OnDragStop", function(fr)
            fr:StopMovingOrSizing()
            local cx, cy = fr:GetCenter()
            local ux, uy = UIParent:GetCenter()
            local s = fr:GetScale() / UIParent:GetScale()
            if cx and ux then NP.Set("position", { x = math.floor(cx * s - ux + 0.5), y = math.floor(cy * s - uy + 0.5) }) end
        end)
    else
        f.tag = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        f.tag:SetText("Preview")
    end
    self.dirty = true
    return self
end

-- The look, the fonts and the place. Called when a preference or the profile changed, not per update.
function Frame:Style()
    local f = self.f
    f:SetScale(NP.Get("frameScale") / 100)          -- before the border: it is drawn for the frame's scale
    local inset
    if NP.Get("theme") == "wayfarer" then
        ApplyShell(f, true)
        inset = WAY_INSET
    else
        ApplyShell(f, false)
        inset = math.max(PAD, math.ceil(NP.Look.ApplyInset(f) + 4))
    end
    self.inset = inset
    local font, size = NP.Font(), NP.Get("textSize")
    f.title:SetFont(font, size + 1, "")
    f.line:SetFont(font, size + 1, "")
    f.meta:SetFont(font, math.max(9, size - 1), "")
    f.note:SetFont(font, math.max(9, size - 1), "")
    Paint(f.title, NP.Get("titleColor"))
    Paint(f.line, NP.Get("textColor"))
    Paint(f.meta, NP.Get("textColor"), 0.78)
    Paint(f.note, NP.Get("textColor"), 0.78)
    local ar, ag, ab = NP.Rgb(NP.Get("accentColor"))
    f.accent:SetColorTexture(ar, ag, ab, 0.9)
    for _, b in ipairs({ f.stop, f.again }) do
        b.label:SetFont(font, math.max(9, size - 1), "")
        Paint(b.label, NP.Get("textColor"), 0.8)
        b:SetSize(math.ceil(b.label:GetStringWidth() + 8), size + 6)
        if b.face then b.face:SetHeight(size + 6) end
    end
    if f.tag then
        f.tag:SetFont(font, math.max(9, size - 2), "")
        f.tag:SetTextColor(ar, ag, ab)
    end
    f:SetWidth(Width())
    if not self.preview then
        local unlocked = not NP.Get("locked") and not (R.NavUnlock and R.NavUnlock.Drives("frame"))   -- or EllesmereUI moves it
        f:EnableMouse(unlocked)                        -- locked: only the buttons take the mouse
        if unlocked then f:RegisterForDrag("LeftButton") else f:RegisterForDrag() end
        self:Place()
    end
    self.dirty = true
    self.last = {}
end

function Frame:Place()
    local f = self.f
    f:ClearAllPoints()
    local stand = R.NavUnlock and R.NavUnlock.Anchor("frame")
    if stand then                                    -- EllesmereUI's Unlock Mode moves the stand-in; centre on it
        f:SetPoint("CENTER", stand, "CENTER", 0, 0)
        return
    end
    local p = NP.Get("position")
    if p then
        local s = UIParent:GetScale() / f:GetScale()
        f:SetPoint("CENTER", UIParent, "CENTER", p.x * s, p.y * s)
    else
        f:SetPoint("TOP", UIParent, "TOP", 0, -140 / f:GetScale())
    end
end

local function Set(self, fs, key, text)
    if self.last[key] ~= text then
        self.last[key] = text
        fs:SetText(text or "")
        self.dirty = true
    end
end

-- The words for a snapshot (Nav.Snapshot(), or the preview's sample). Returns title, line, meta, note.
function NF.Words(s)
    local dest = s.dest
    local title = dest and dest.name or ""
    local line, meta, note = "", "", nil
    local Y, J = NV.Yards, R.NavJourney
    local legs = s.legs
    local L = legs and legs[s.leg or 1] or nil
    -- the lines about the journey as a whole: what comes next, the step, the time left (an estimate)
    local function Journey(first)
        local parts = {}
        if first then parts[#parts + 1] = first end
        if s.nextText then parts[#parts + 1] = "Then " .. s.nextText end
        if (s.steps or 0) > 1 and s.eta and J then
            parts[#parts + 1] = ("Step %d of %d · %s in all (estimate)"):format(s.leg or 1, s.steps, J.Minutes(s.eta))
        end
        return #parts > 0 and table.concat(parts, "\n") or nil
    end
    if s.state == "navigating" or (s.state == "recalculating" and (s.route or L)) then
        line = s.instruction or ""
        if L and L.kind ~= "walk" then
            meta = NV.LegDetail(L)
        else
            local bits = { ("Route %s"):format(Y(s.remaining or 0)), ("Next %s"):format(Y(s.toNext or 0)) }
            if s.straight then bits[#bits + 1] = ("Straight %s"):format(Y(s.straight)) end
            meta = table.concat(bits, "  ·  ")
        end
        note = Journey(s.state == "recalculating" and "Recalculating route…" or nil)
    elseif s.state == "riding" then
        line = (s.reason == "taxi") and "In flight" or "Under way"
        meta = (s.reason == "taxi") and "Nothing to follow until you land." or "Nothing to follow until you arrive."
        note = Journey(s.instruction)
    elseif s.state == "noroute" then
        line = "No way there"
        note = NV.ReasonText(s.reason)
        if s.fallback then meta = ("Straight line %s (a direct bearing, not a route)"):format(Y(s.straight or 0)) end
    elseif s.state == "arrived" then
        line = "Arrived"
    elseif s.state == "loading" and s.reason == "combat" then
        line = STATE_WORDS.loading
        note = NV.ReasonText("combat")
    else
        line = STATE_WORDS[s.state] or ""
        if s.state == "unavailable" then note = "Navigation continues when your position can be read again." end
    end
    return title, line, meta, note
end

function Frame:Update(s)
    local f = self.f
    local title, line, meta, note = NF.Words(s)
    Set(self, f.title, "title", title)
    Set(self, f.line, "line", line)
    Set(self, f.meta, "meta", meta)
    Set(self, f.note, "note", note)
    if f.again then
        local can = s.dest ~= nil and s.state ~= "calculating" and s.state ~= "recalculating" and s.state ~= "arrived"
        if self.last.again ~= can then self.last.again = can; f.again:SetShown(can); self.dirty = true end
    end
    if self.dirty then self:Layout() end
end

function Frame:Layout()
    self.dirty = false
    local f = self.f
    local inset = self.inset or PAD
    local w = f:GetWidth()
    local left = inset
    local attached = self.arrowSlot ~= nil and self.arrowSlot:IsShown()
    local slot = self.arrowSlot
    local slotScale = attached and slot:GetScale() or 1
    local arrowW = attached and (slot:GetWidth() * slotScale + 8) or 0
    -- the arrow's box is taller than what it shows (room for a label); use what is drawn, at its scale
    local slotH = 0
    if attached then
        slotH = slot:GetHeight()
        if slot.tex and slot.dist then
            slotH = slot.tex:GetHeight() + 1 + (slot.dist:GetStringHeight() or 0)
            if slot.label and (slot.label:GetText() or "") ~= "" then slotH = slotH + 1 + (slot.label:GetStringHeight() or 0) end
        end
        slotH = slotH * slotScale
    end
    -- the accent rule across the top; the content starts below it
    f.accent:ClearAllPoints()
    f.accent:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -inset)
    f.accent:SetPoint("TOPRIGHT", f, "TOPRIGHT", -inset, -inset)
    f.accent:SetHeight(2)
    -- the controls, top right
    local right = inset
    local top = -(inset + 2 + 6)
    for _, b in ipairs({ f.stop, f.again }) do
        if b and b:IsShown() then
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -right, top + 2)
            right = right + b:GetWidth() + 2
        end
    end
    if f.tag then
        f.tag:ClearAllPoints()
        f.tag:SetPoint("TOPRIGHT", f, "TOPRIGHT", -inset, top)
        right = right + (f.tag:GetStringWidth() or 40) + 6
    end
    f.title:ClearAllPoints()
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", left, top)
    f.title:SetWidth(math.max(40, w - left - right - 4))
    local y = top - (f.title:GetStringHeight() or 14) - 4
    if attached then
        self.arrowSlot:ClearAllPoints()
        self.arrowSlot:SetPoint("TOPLEFT", f, "TOPLEFT", left / slotScale, y / slotScale)
    end
    local textW = w - left - inset - arrowW
    for _, fs in ipairs({ f.line, f.meta, f.note }) do
        fs:ClearAllPoints()
        fs:SetWidth(textW)
        if (fs:GetText() or "") ~= "" then
            fs:SetPoint("TOPLEFT", f, "TOPLEFT", left + arrowW, y)
            fs:Show()
            y = y - (fs:GetStringHeight() or 12) - 3
        else
            fs:Hide()
        end
    end
    local h = -y + inset
    if attached then h = math.max(h, -(top - (f.title:GetStringHeight() or 14) - 4) + slotH + inset) end
    f:SetHeight(math.ceil(h))
    if not self.preview and R.NavUnlock then R.NavUnlock.Sync() end   -- the mover's stand-in is as tall as the frame
end

function Frame:Show() self.f:Show() end
function Frame:Hide() self.f:Hide() end
function Frame:IsShown() return self.f:IsShown() end

---------------------------------------------------------------------------
-- The real frame
---------------------------------------------------------------------------
local main, preview

local function Wanted()
    return NV.Enabled() and NP.Get("frame") and NV.Active()
end

function NF.Main() return main end

-- The frame's size in screen units (its scale applied), for the Unlock Mode stand-in (nav/Unlock.lua): the real size once
-- the frame has been laid out, else what a destination, an instruction and a distance line typically take.
function NF.Footprint()
    local scale = NP.Get("frameScale") / 100
    local h = main and main.f:GetHeight() or 0
    if not (h and h > 0) then h = 2 * PAD + 8 + 4 * (NP.Get("textSize") + 4) end
    return Width() * scale, h * scale
end

function NF.Refresh()
    if not Wanted() then
        if main then main:Hide() end
        return
    end
    if not main then
        main = NF.New(false)
        main:Style()
    end
    if R.NavArrow then R.NavArrow.Attach(main) end
    main:Update(NV.Snapshot())
    main:Show()
end

NV.Subscribe(function(event)
    if event == "prefs" then
        if main then main:Style() end
        if preview and preview:IsShown() then preview:Style(); preview:Update(NF.SAMPLE) end   -- a chosen theme shows at once
        NF.Refresh()
    elseif event == "position" then
        return
    elseif main and main:IsShown() and NV.Active() then
        main:Update(NV.Snapshot())
    else
        NF.Refresh()
    end
end)

---------------------------------------------------------------------------
-- The preview (settings): sample values from the real renderer, labelled, never navigating
---------------------------------------------------------------------------
NF.SAMPLE = {
    state = "navigating", dest = { name = "Sample destination" }, instruction = "In 40 yd, turn left",
    remaining = 820, toNext = 40, straight = 610, seg = 1,
}

function NF.ShowPreview(anchor)
    if not preview then preview = NF.New(true) end
    preview:Style()
    if R.NavArrow then R.NavArrow.AttachPreview(preview) end
    preview:Update(NF.SAMPLE)
    local f = preview.f
    f:ClearAllPoints()
    if anchor then f:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 12, 0) else f:SetPoint("CENTER", UIParent, "CENTER", 0, 120) end
    f:SetFrameStrata("DIALOG")
    preview:Show()
end

function NF.HidePreview()
    if preview then preview:Hide() end
    if R.NavArrow then R.NavArrow.HidePreview() end
end

function NF.PreviewShown() return preview ~= nil and preview:IsShown() end

if R.OnSettingsClosed then R.OnSettingsClosed(NF.HidePreview) end
