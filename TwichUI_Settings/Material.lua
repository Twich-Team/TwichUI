-- TwichUI Settings: the materials of the settings window (the "style v2" look)
-- Leather and bronze for THIS window only: nothing here changes Look.lua or FrameLook.lua, so the sharing window, the guild bank
-- panel and every other TwichUI window keep the look they have. Each function dresses one thing the settings window already made
-- (its shell, a list, a card, a button) with textures; it never takes the mouse, never reads or writes saved data, and nothing
-- here runs per frame. Original style-v2 files are preserved; opt-in quiet materials are derived by tools/make_reminder_materials.py.
--
--   M.Tile(host, layer, sub, which, alpha, tint)   a tiled material texture ("dark" or "warm") over the whole host
--   M.Edge(host, which, size)                      a bronze edge ("window" or "control") on a frame of its own over the host's edge
--   M.Window(win)           the shell: dark leather interior and the thin bronze window frame (instead of the guild-bank rails)
--   M.Band(strip)           the header or footer: a faint chestnut warmth on the leather
--   M.Nav(nav)              the page list: pressed-in leather with a bronze edge
--   M.NavItem(item)         the chosen row's rounded gold-edged face (item.sel) and its hover (item.hover)
--   M.Header(frame, content, shiftY)   a page header: a leather band across the page area with a seam; :Fit(bottom)
--   M.Well(host)            the content well: a dark recessed container with small rounded corners
--   M.Slice(host, kind)     a rounded container drawn from a nine-slice sheet ("recess" or "raised"); M.Grain lays leather over it
--   M.Card(frame, lines)    a raised rounded card: walnut, fine leather, light upper edge, darker lower edge
--   M.SelectedRow(row)      replaces row.sel with a chestnut surface and bronze hairlines (row.sel:SetShown still works)
--   M.Field(editBox)        a recessed input: the leather darkened under the field's own shade
--   M.Face(button, kind)    a leather face under a button's bevel ("secondary" or "primary"; "danger" is left rust)

local R = TwichUI
local Wg = R.SettingsWidgets
local pal = Wg.pal
local M = {}
R.SettingsMaterial = M
-- The primitives a load-on-demand window shares (tile, slice, quiet grain, panel face, fonts, nav row, segment, switch, search, scroll
-- rail) live in the core's CraftLook.lua so the Workshop can use them without this addon; this table keeps its names for them.
local CL = R.CraftLook

local FILE = CL.FILE
M.FILE = FILE

-- Texture contribution, tint and base colour are set apart on purpose. The material's own grain is gentle (about +-4 of 255 at full
-- strength), so a surface keeps its character only if the grain is laid at a high alpha with a tint that brings its brightness down
-- to the colour wanted: alpha says how much leather shows, the tint says how bright it is, and the flat colour under it (the base, or a
-- sheet's baked fill) the rest. Loudest grain to quietest: the header and footer, a card, the page list, the window behind the well, a
-- button, a field, the well.
local LEVEL = {
    band = 0.50,                          -- header and footer
    bandWarm = 0.10,
    shell = 0.55, shellTint = 0.75,       -- the window behind the content well: dark espresso
    nav = 0.55, navTint = 0.85,           -- the page list: darker than the window
    well = 0.35, wellTint = 0.60,         -- the content well: near-black, only a trace of grain
    card = 0.60, cardTint = { 0.70, 0.83, 0.96 },   -- a card: walnut, fine leather, the orange taken out of the warm material
    field = 0.50, fieldTint = 0.55,       -- an input: dark and nearly smooth
    face = 0.26, facePrimary = 0.32, faceTint = { 0.80, 0.85, 0.90 },   -- a button's face
    row = 0.20, rowWash = 0.06,           -- the chosen row: a localized warm emphasis by colour, little grain, a thin gold wash
    navRow = 0.30,                        -- the chosen page: grain over its raised face
    navGold = { 0.95, 0.72, 0.35, 0.90 }, -- ... and the antique gold laid over the sheet (ADD): face to chestnut, outline to bronze
    header = 0.50, headerTint = { 0.62, 0.74, 0.86 }, headerBase = { 0.100, 0.076, 0.058 },   -- a page's header: a step warmer than the well
}
M.LEVEL = LEVEL
local CORNER = 6   -- a rounded container's corner, in units (12 texels of its 32 texel sheet)

M.Tile = CL.Tile

-- A frame of its own (a texture cannot draw a backdrop edge) laid over the host (a child frame sits above its parent); it takes no mouse. `size` is the edge's units.
function M.Edge(host, which, size)
    local e = CreateFrame("Frame", nil, host, "BackdropTemplate")
    e:SetAllPoints(host)
    e:SetBackdrop({ edgeFile = FILE[which], edgeSize = size })
    return e
end

-- A rounded container drawn from a nine-slice sheet (`kind`: "recess" or "raised"): four corners at their own size and the edges and
-- middle stretched. The sheet's fill is part of its alpha shape, so no square fill shows at a corner and nothing assumes the colour
-- behind it. `ins` = { left, top, right, bottom } sets it that many units inside the host. Returns the nine textures.
M.Slice = CL.Slice

-- Grain over a rounded container: three tiled rectangles in a plus shape (the corners' squares are left out), inside its 1 unit line.
-- Grain at a corner's outer square would stand outside the curve, so none is drawn there. `ins` as for Slice.
function M.Grain(host, which, alpha, tint, sub, ins, layer)
    local C = CORNER
    local il, it, ir, ib = 0, 0, 0, 0
    if ins then il, it, ir, ib = ins[1], ins[2], ins[3], ins[4] end
    local parts = {}
    local function Piece(l, t, r, b)
        local g = M.Tile(host, layer or "BACKGROUND", sub or 1, which, alpha, tint)
        g:ClearAllPoints()
        g:SetPoint("TOPLEFT", host, "TOPLEFT", il + l, -(it + t))
        g:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -(ir + r), ib + b)
        parts[#parts + 1] = g
    end
    Piece(1, C, 1, C)       -- the middle band, the full width
    Piece(C, 1, C, 0)       -- the top strip and ...
    Piece(C, 0, C, 1)       -- ... the bottom strip, between the corners
    return parts
end


-- Hollow nine-slice rims add relief without repainting the material or changing input geometry.
function M.Rim(host, frame, corner, ins)
    return R.SettingsCraft.Sheet(host, frame and "frame" or "inset-rim",
        { layer = "OVERLAY", sub = 3, corner = corner or (frame and 24 or 8), inset = ins or 0 })
end

-- The content well: one dark recessed rounded container behind the page area, the cards inside it.
function M.Well(host)
    M.Slice(host, "recess", "BACKGROUND", 0)
    M.Grain(host, "dark", 0.50, { 0.91, 0.96, 1.00 }, 1)
end

function M.Window(win)
    local shell = win.shell
    if shell.grain then shell.grain:Hide() end   -- the rock grain gives way to the leather
    M.Tile(shell, "BACKGROUND", -4, "dark", 1, { 0.90, 0.94, 0.98 }):SetAllPoints(shell.interior)
end

function M.Band(strip)
    M.Tile(strip, "BACKGROUND", -4, "dark", 1, { 0.90, 0.94, 0.98 })
    return M.Tile(strip, "BACKGROUND", -3, "warm", 0.04, LEVEL.cardTint)
end

function M.Nav(nav)
    nav:SetBackdropColor(0.075, 0.060, 0.048, 1)
    nav:SetBackdropBorderColor(0, 0, 0, 0)
    M.Tile(nav, "BACKGROUND", 1, "dark", 1, { 0.90, 0.94, 0.98 })
    -- the window frame stays the strongest line: the list's own edge is held back
    M.Edge(nav, "control", 8):SetBackdropBorderColor(0.72, 0.60, 0.48, 0.55)
end

-- A page-list row: a small rounded raised face for the chosen one, a fainter one under the pointer. The chosen row is the raised sheet
-- (walnut, a light along its upper edge, a darker lower edge) with the same sheet laid again with ADD blending in antique gold: that
-- warms the face to chestnut and lifts the sheet's baked outline to a richer bronze, so one rounded shape carries all of it.
-- item.sel and item.hover are Groups (SetShown / SetAlpha); Window.lua drives them.
M.NavItem = CL.NavItem

-- The header of a page: a band of leather across the top of the page area (it is part of the scrolling page, so it goes with it),
-- with the two top corners stepped to the well's curve (a 2 unit and a 1 unit inset, the inner radius being 4), and a quiet
-- seam under it. `content` is the scroll child the band spans; `shiftY` how far the page frame sits below its top.
function M.Header(frame, content, shiftY, material)
    if R.QuietForged and R.DesignComponents then
        local C,Q=R.DesignComponents,R.QuietForged
        local ctx=Q.Context(frame)
        local seam=C.Fill(ctx,frame,"separator",.75,"ARTWORK")
        local h={}
        function h:Fit(bottom)
            seam:ClearAllPoints();seam:SetHeight(1)
            seam:SetPoint("TOPLEFT",frame,"TOPLEFT",0,-bottom)
            seam:SetPoint("TOPRIGHT",frame,"TOPRIGHT",0,-bottom)
        end
        return h
    end
    local h = { rects = {} }
    local function Rect(l, top, bottomInFrame)
        local solid = Wg.Solid(frame, "BACKGROUND", LEVEL.headerBase, material and 0 or 1)
        local grain = M.Tile(frame, "BACKGROUND", 1, material and "grain-header" or "warm",
            material and 1 or LEVEL.header, material and { 1, 1, 1 } or LEVEL.headerTint)
        for _, t in ipairs({ solid, grain }) do
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", content, "TOPLEFT", l, -top)
        end
        h.rects[#h.rects + 1] = { solid, grain, l = l, top = top, bottom = bottomInFrame }
    end
    Rect(2, 0); Rect(1, 1); Rect(0, 2, true)
    h.dark = Wg.Solid(frame, "ARTWORK", pal.ink, 0.55)
    h.lit = Wg.Solid(frame, "ARTWORK", pal.bronzeHi, 0.16)
    function h:Fit(bottom)   -- bottom: where the band ends, in the page frame's units
        local y = shiftY + bottom
        for i, r in ipairs(self.rects) do
            local stop = (i < #self.rects) and (r.top + 1) or y
            for _, t in ipairs({ r[1], r[2] }) do
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", content, "TOPLEFT", r.l, -r.top)
                t:SetPoint("BOTTOMRIGHT", content, "TOPRIGHT", -r.l, -stop)
            end
        end
        self.dark:ClearAllPoints()
        self.dark:SetHeight(1)
        self.dark:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        self.dark:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
        self.lit:ClearAllPoints()
        self.lit:SetHeight(1)
        self.lit:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(y + 1))
        self.lit:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -(y + 1))
    end
    return h
end

-- A raised card: a rounded sheet (walnut, a light along its upper edge, a darker lower edge, a restrained bronze outline) with fine
-- leather over it. `lines` is what Wg.Panel returned (its square inner shade lines, which would show at a rounded corner): they are put away,
-- and so are the frame's own square fill and border.
function M.Card(frame, lines)
    if frame.twichSettingsPanel then return end
    for _, t in pairs(lines or {}) do t:Hide() end
    frame:SetBackdropColor(0, 0, 0, 0)
    frame:SetBackdropBorderColor(0, 0, 0, 0)
    if R.SettingsDesign and not R.SettingsDesign.IsReference() then
        -- SettingsWidgets.Panel already installed the canonical surface. Do not paint a second face/grain.
        if not frame.twichSettingsPanel then frame.twichSettingsPanel = M.PanelFace(frame, "walnut") end
        return
    end
    M.Slice(frame, "raised", "BACKGROUND", 0)
    M.Grain(frame, "warm", LEVEL.card, LEVEL.cardTint, 1)
end

function M.SelectedRow(row)
    local base = Wg.Solid(row, "BACKGROUND", { 0.27, 0.18, 0.10 }, 0.62)   -- chestnut by colour
    base:SetAllPoints()
    local tile = M.Tile(row, "BACKGROUND", 2, "warm", LEVEL.row)
    local wash = row:CreateTexture(nil, "BACKGROUND", nil, 3)   -- a gold wash fading to the right
    wash:SetAllPoints()
    Wg.Fade(wash, pal.teal, LEVEL.rowWash, 0, "HORIZONTAL")
    local top = Wg.Solid(row, "BACKGROUND", pal.tealHi, 0.20)   -- the lit and the shaded edge of the chosen row
    top:SetHeight(1)
    top:SetPoint("TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", 0, 0)
    local low = Wg.Solid(row, "BACKGROUND", pal.ink, 0.55)
    low:SetHeight(1)
    low:SetPoint("BOTTOMLEFT", 0, 0)
    low:SetPoint("BOTTOMRIGHT", 0, 0)
    local parts = { base, tile, wash, top, low }
    for _, p in ipairs(parts) do p:Hide() end
    row.sel = {
        SetShown = function(_, shown) for _, p in ipairs(parts) do p:SetShown(shown) end end,
        Show = function() for _, p in ipairs(parts) do p:Show() end end,
        Hide = function() for _, p in ipairs(parts) do p:Hide() end end,
    }
end

function M.Field(eb)
    M.Tile(eb, "ARTWORK", -2, "dark", LEVEL.field, LEVEL.fieldTint)
end

function M.Face(b, kind)
    if kind == "danger" then return end   -- Delete and Reset stay plain rust: no material may soften what they do
    local primary = kind == "primary"
    local t = M.Tile(b, "ARTWORK", -1, "warm", primary and LEVEL.facePrimary or LEVEL.face, LEVEL.faceTint)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", 1, -1)
    t:SetPoint("BOTTOMRIGHT", -1, 1)
    b.twichMaterial = t
    -- unavailable: the leather goes quiet with the face
    b:HookScript("OnDisable", function() t:SetAlpha(0.12) end)
    b:HookScript("OnEnable", function() t:SetAlpha(1) end)
    if not b:IsEnabled() then t:SetAlpha(0.12) end
end

-- Opt-in Reminders companions retain the illustrated frame, with quiet leather and a shallow inner rim.
-- Nothing about other FrameLook consumers changes.
function M.Companion(frame, neutral)
    return M.WorkspaceFrame(frame)
end

-- These materials are opt-in; original style-v2 files and unrelated consumers are untouched.
M.QuietTile = CL.QuietTile

function M.HeaderBand(frame, height)
    local band = M.QuietTile(frame, "header", "BACKGROUND", -5)
    band:ClearAllPoints()
    band:SetPoint("TOPLEFT", 9, -9)
    band:SetPoint("TOPRIGHT", -9, -9)
    band:SetHeight(height - 9)
    local seam = Wg.Solid(frame, "BORDER", { 0.29, 0.23, 0.16 }, 0.50)
    seam:SetHeight(1)
    seam:SetPoint("TOPLEFT", 12, -height)
    seam:SetPoint("TOPRIGHT", -12, -height)
end

function M.CalibrateSettings(win, on)
    if win and win.settingsCenterNative then win.craftActive=true; return end
    if not win or not win.materialHosts then return end
    win.craftActive = on and true or false
    if not win.quietMaterials and on then
        win.quietMaterials = {}
        for _, entry in ipairs(win.materialHosts) do
            local tile = M.QuietTile(entry[1], entry[2], "BACKGROUND", entry[3])
            tile:SetAllPoints(entry[4] or entry[1])
            win.quietMaterials[#win.quietMaterials + 1] = tile
        end
    end
    if on and not win.quietFrame then
        win.quietFrame = R.SettingsCraft.Frame(win.shell)
    end
    R.SettingsCraft.LegacyRails(win.shell, not on)
    if win.quietFrame then win.quietFrame:SetShown(on and true or false) end
    for _, tile in ipairs(win.quietMaterials or {}) do tile:SetShown(on and true or false) end
    local e = win.craftElements
    if e and on and not e.original then
        e.original = {}
        e.originalSize = {}
        for _, key in ipairs({ "brand", "subtitle", "search", "hint", "close" }) do
            local target = key == "close" and e.close.text or e[key]
            e.original[key] = { target:GetFont() }
            e.originalSize[key] = { target:GetWidth(), target:GetHeight() }
        end
        e.closeSize = { e.close:GetWidth(), e.close:GetHeight() }
        local function Active() return win.craftActive end
        e.searchArt = R.SettingsCraft.Control(e.search, "field", Active)
        e.closeArt = R.SettingsCraft.Control(e.close, nil, Active)
    end
    if e and e.original then
        e.crest:SetSize(on and 44 or 24, on and 44 or 24)
        e.search:SetSize(on and 280 or 260, on and 30 or 24)
        e.close:SetSize(on and 28 or e.closeSize[1], on and 28 or e.closeSize[2])
        if on then
            M.ReminderFont(e.brand, 25, true, "serif")
            e.brand:SetSize(110, 34)
            M.ReminderFont(e.subtitle, 14)
            e.subtitle:SetSize(68, 20)
            M.ReminderFont(e.search, 14, true)
            M.ReminderFont(e.hint, 14)
            e.hint:SetSize(226, 22)
            M.ReminderFont(e.close.text, 16, true)
        else
            for key, font in pairs(e.original) do
                local target = key == "close" and e.close.text or e[key]
                if font[1] then target:SetFont(unpack(font)) end
                if key ~= "search" and key ~= "close" then target:SetSize(unpack(e.originalSize[key])) end
            end
        end
        e.searchArt.Refresh(); e.closeArt.Refresh()
    end
end

function M.WorkspaceFrame(frame)
    local shell = R.FrameLook.Shell(frame, { below = true, bare = true })
    local grain = M.QuietTile(frame, "outer", "BACKGROUND", -7)
    grain:ClearAllPoints()
    grain:SetPoint("TOPLEFT", 3, -3)
    grain:SetPoint("BOTTOMRIGHT", -3, 3)
    R.SettingsCraft.LegacyRails(shell, false)
    R.SettingsCraft.Frame(shell)
    frame.workspaceGrain = grain
    return shell
end

function M.FrameConnector(parent, size)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(size, size)
    frame:SetFrameLevel((parent:GetFrameLevel() or 0) + 3)
    frame:EnableMouse(false)
    local texture = frame:CreateTexture(nil, "ARTWORK")
    texture:SetAllPoints()
    texture:SetTexture(R.PATH .. [[media\reminders\connector]] .. (size <= 64 and "-small.tga" or ".tga"))
    return frame
end

function M.MaterialHover(frame, when)
    local parts = R.SettingsCraft.Sheet(frame, "selection-hot", { layer = "BACKGROUND", sub = 2, corner = 10 })
    parts:SetAlpha(0.22)
    parts:Hide()
    local rim = R.SettingsCraft.Sheet(frame, "hover-rim", { layer = "OVERLAY", sub = 3 })
    rim:Hide()
    local function Paint(shown)
        local active = shown and frame:IsEnabled() and (not when or when())
        parts:SetShown(active)
        rim:SetShown(active)
    end
    frame:HookScript("OnEnter", function() Paint(true) end)
    frame:HookScript("OnLeave", function() Paint(false) end)
    frame:HookScript("OnHide", function() Paint(false) end)
    frame:HookScript("OnDisable", function() Paint(false) end)
end

function M.MenuStyle(menu, on)
    menu.materialMode = on
    if not menu.materialBackground and not on then return end
    if not menu.materialBackground then
        local bg = CreateFrame("Frame", nil, menu)
        bg:SetAllPoints()
        bg:SetFrameLevel(menu:GetFrameLevel() or 0)
        M.PanelFace(bg, "espresso")
        menu.materialBackground = bg
        local track = Wg.Solid(bg, "ARTWORK", { 0.055, 0.043, 0.031 }, 1)
        track:SetWidth(5)
        track:SetPoint("TOPRIGHT", -4, -4)
        track:SetPoint("BOTTOMRIGHT", -4, 4)
        local bevel = Wg.Solid(bg, "OVERLAY", pal.bronzeText, 0.32)
        bevel:SetWidth(1)
        bevel:SetPoint("TOPLEFT", menu.thumb, "TOPLEFT")
        bevel:SetPoint("BOTTOMLEFT", menu.thumb, "BOTTOMLEFT")
        menu.materialTrack, menu.materialThumbBevel = track, bevel
        menu.materialThumb = bg:CreateTexture(nil, "OVERLAY")
        R.SettingsCraft.Thumb(menu.materialThumb)
        menu.materialThumb:SetAllPoints(menu.thumb)
        for _, row in ipairs(menu.rows) do
            row.materialSelected = R.SettingsCraft.Sheet(row, "selection", { layer = "BACKGROUND", sub = 1, corner = 8 })
            M.MaterialHover(row, function() return menu.materialMode end)
            row.materialFont = { row.text:GetFont() }
        end
    end
    menu.materialBackground:SetShown(on)
    menu.materialTrack:SetShown(on and #menu.choices > #menu.rows)
    menu.materialThumbBevel:SetShown(on and #menu.choices > #menu.rows)
    if on then
        menu:SetBackdropColor(0, 0, 0, 0)
        menu:SetBackdropBorderColor(0, 0, 0, 0)
    else
        menu:SetBackdropColor(pal.bg[1] * 1.12, pal.bg[2] * 1.12, pal.bg[3] * 1.12, 1)
        menu:SetBackdropBorderColor(pal.control[1], pal.control[2], pal.control[3], 1)
    end
    for _, piece in pairs(menu.twichPopover or {}) do piece:SetShown(not on) end
    for _, row in ipairs(menu.rows) do
        row.materialSelected:SetShown(false)
        row.hover:SetAlpha(on and 0 or 1)
        if on then M.ReminderFont(row.text, 13)
        elseif row.materialFont[1] then row.text:SetFont(unpack(row.materialFont)) end
        local c = on and pal.bronzeText or pal.teal
        row.mark:SetColorTexture(c[1], c[2], c[3], 1)
    end
    local c = on and pal.bronzeText or pal.thumb
    menu.thumb:SetColorTexture(c[1], c[2], c[3], 0.8)
    menu.thumb:SetWidth(on and 7 or 3)
    menu.thumb:SetAlpha(on and 0 or 1)
    menu.materialThumb:SetShown(on and #menu.choices > #menu.rows)
end

-- Reminders uses darker editing wells and warmer movable cards over the same leather.
-- Non-overlapping strips preserve the rounded corners and avoid multiple grain layers.
M.QuietGrain = CL.QuietGrain
M.PanelFace = CL.PanelFace
M.SearchDecoration = CL.SearchDecoration

-- Skin the existing slider geometry. The native bar retains its full hit and drag region; the settings window adds its wheel easing.
function M.ScrollRail(scroll, active)
    return CL.ScrollRail(scroll, active, Wg.ScrollMotion)
end

function M.DashedBorder(frame, width, height)
    local dashes = {}
    local function Side(edge, length, horizontal)
        local count = math.floor((length - 4) / 8)
        for i = 1, count do
            local dash = Wg.Solid(frame, "OVERLAY", { 0.68, 0.54, 0.35 }, 1)
            dash:SetSize(horizontal and 5 or 1, horizontal and 1 or 5)
            local offset = (i - (count + 1) / 2) * 8
            dash:SetPoint(edge, frame, edge, horizontal and offset or 0, horizontal and 0 or offset)
            dashes[#dashes + 1] = dash
        end
    end
    Side("TOP", width, true); Side("BOTTOM", width, true)
    Side("LEFT", height, false); Side("RIGHT", height, false)
    local function Paint()
        local alpha = frame.dropHot and 1 or (frame:IsMouseOver() and 0.84 or 0.55)
        for _, dash in ipairs(dashes) do dash:SetAlpha(alpha) end
    end
    function frame:SetDropHot(value) self.dropHot = value; Paint() end
    frame:HookScript("OnEnter", Paint)
    frame:HookScript("OnLeave", Paint)
    Paint()
end

-- Texture chevrons avoid font-dependent disclosure glyphs. The native button
-- retains its callback, hit region and painted interaction states.
function M.Disclosure(button)
    button.craftLabelInset = 24
    local right = M.ReminderFont(Wg.Text(button, "body"), 16, true)
    right:SetPoint("LEFT", 10, 0); right:SetText("›")
    local down = Wg.Chevron(button, button, "LEFT", 13, 0, true, pal.bronzeText)
    function button:SetExpanded(open)
        right:SetShown(not open)
        for _, piece in ipairs(down) do piece:SetShown(open and true or false) end
    end
    button:SetExpanded(false)
end

-- Rounded Reminders controls, opt-in: keep their existing scripts, labels and state handling.
M.ReminderControl = CL.Dress

-- A local help surface for opt-in material controls. It does not alter the game's tooltip.
-- It sits at the mouse pointer and follows it while shown (only when the pointer moves; nothing runs while hidden). The
-- pointer is read in screen pixels, so neither a scrolled list nor the workspace's scale can move it away from the mouse.
local help
local TIP_DX, TIP_DY = 16, 14   -- from the pointer's tip, in the help's own units

local function FollowCursor(force)
    if not help then return end
    local x, y = GetCursorPosition()
    if not (x and y) then return end
    if not force and x == help.cursorX and y == help.cursorY then return end
    help.cursorX, help.cursorY = x, y
    local s = help:GetEffectiveScale()
    local screenTop = UIParent:GetHeight() * UIParent:GetEffectiveScale()
    help:ClearAllPoints()
    if y + (help:GetHeight() + TIP_DY + 4) * s > screenTop then
        -- no room above the pointer: just below it, clear of the pointer's own arrow
        help:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s + TIP_DX, y / s - TIP_DY - 10)
    else
        help:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / s + TIP_DX, y / s + TIP_DY)
    end
end

function M.ContextTip(owner, title, body)
    owner:HookScript("OnEnter", function()
        if not help then
            help = CreateFrame("Frame", nil, UIParent)
            help:SetFrameStrata("TOOLTIP")
            help:SetClampedToScreen(true)
            help:EnableMouse(false)
            help:SetWidth(246)
            M.PanelFace(help, "espresso")
            help.title = M.ReminderFont(Wg.Text(help, "heading"), 14, true)
            help.title:SetPoint("TOPLEFT", 12, -10)
            help.title:SetWidth(222)
            help.body = M.ReminderFont(Wg.Text(help, "body"), 13)
            help.body:SetPoint("TOPLEFT", 12, -31)
            help.body:SetWidth(222)
            help:SetScript("OnUpdate", function() FollowCursor(false) end)
        end
        help.owner = owner
        help:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
        help.title:SetText(title)
        local bodyText, extra = body
        if type(body) == "function" then bodyText, extra = body(owner) end
        help.body:SetText((bodyText or "") .. (extra and "\n" .. extra or ""))
        help:SetHeight(43 + help.body:GetStringHeight())
        FollowCursor(true)
        help:Show()
    end)
    local function Hide()
        if help and help.owner == owner then help:Hide(); help.owner = nil end
    end
    owner:HookScript("OnLeave", Hide)
    owner:HookScript("OnHide", Hide)
end

M.ReminderFont = CL.Font
M.Segment = CL.Segment

-- Same contract as the settings checkbox, with separate hit, track and thumb regions.
M.Pill = CL.Pill

function M.ReminderRow(row)
    row.sel = R.SettingsCraft.Sheet(row, "selection", { layer = "BACKGROUND", sub = 1, corner = 12 })
    row.sel:SetShown(false)
end

local shifted
-- Dock beside settings in physical coordinates. If the pair fits but neither current side has room, temporarily
-- move settings (no saved placement write). Otherwise show an accessible centred overlay with a Back/close action.
function M.RestoreCompanionAnchor()
    if not shifted then return end
    local a, p = shifted.anchor, shifted.point
    local point, relative, relativePoint, x, y = a:GetPoint(1)
    if point == "TOPLEFT" and relative == UIParent and relativePoint == "TOPLEFT"
        and math.abs(x - shifted.x) < 0.1 and math.abs(y - shifted.y) < 0.1 then
        a:ClearAllPoints()
        a:SetPoint(unpack(p, 1, 5))
    end
    shifted = nil
end
function M.PlaceCompanion(frame, context)
    frame:ClearAllPoints()
    if shifted and shifted.owner ~= frame then M.RestoreCompanionAnchor() end
    local a = R.SettingsAnchor and R.SettingsAnchor()
    local us = UIParent:GetEffectiveScale() or 1
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local scale = a and a:GetEffectiveScale() / us or 1
    if frame.companionHeight then
        frame:SetHeight(math.max(300, math.min(frame.companionHeight, (sh - 24) / scale)))
    end
    scale = math.min(scale, (sw - 24) / frame:GetWidth(), (sh - 24) / frame:GetHeight())
    frame:SetScale(scale)
    frame.placement = "overlay"
    if a then
        local left, right, top = a:GetLeft(), a:GetRight(), a:GetTop()
        local as = a:GetEffectiveScale() / us
        if type(left) == "number" and type(right) == "number" and type(top) == "number" then
            local fw = (frame:GetWidth() + 8) * scale
            local function DockRight(anchor, anchorRight, placement, offset)
                local shift = math.max(0, anchorRight + fw - (sw - 12))
                if left * as - shift < 12 then return false end
                if shift > 0 then
                    if not shifted then shifted = { anchor = a, owner = frame, point = { a:GetPoint(1) } } end
                    shifted.x, shifted.y = left * as - shift, -(sh - top * as)
                    a:ClearAllPoints(); a:SetPoint("TOPLEFT", UIParent, "TOPLEFT", shifted.x, shifted.y)
                end
                frame:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, offset or 0)
                frame.placement = placement
                return true
            end
            if right * as + fw <= sw - 12 then
                frame:SetPoint("TOPLEFT", a, "TOPRIGHT", 8, 0); frame.placement = "right"; return
            elseif left * as - fw >= 12 then
                frame:SetPoint("TOPRIGHT", a, "TOPLEFT", -8, 0); frame.placement = "left"; return
            end
            if DockRight(a, right * as, "right") then return end
            local contextRight = context and context:GetRight()
            local contextTop = context and context:GetTop()
            if contextRight and contextTop then
                local contextScale = context:GetEffectiveScale() / us
                local offset = (top * as - contextTop * contextScale) / scale
                if DockRight(context, contextRight * contextScale, "context", offset) then return end
            end
        end
    end
    if shifted then M.RestoreCompanionAnchor() end
    if frame.minimized then frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -12, -12)
    else frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
end

-- Feature-scoped adapters retain the reminder editor's existing contracts.
local RM = setmetatable({}, { __index = M })
local RW = setmetatable({}, { __index = Wg })
M.ReminderUI, M.ReminderWidgets = RM, RW
local Q, C = R.QuietForged, R.DesignComponents
if Q and C then
    local roles = { title = "windowTitle", brand = "windowTitle", heading = "sectionTitle",
        small = "supporting", meta = "supporting", body = "body" }
    RW.pal = setmetatable({
        text = Q.Color("bodyText"), textDim = Q.Color("supportText"),
        bronzeText = Q.Color("accentText"), bronzeLo = Q.Color("separator"),
        sage = Q.Color("success"), stone = Q.Color("disabledForeground"),
        teal = Q.Color("accentText"), tealHi = Q.Color("accentText"),
        tealLo = Q.Color("selectionBackground"),
    }, { __index = pal })
    function RW.Text(parent, kind, layer)
        return Q.Font(R.Look.Text(parent, kind, layer), roles[kind] or "body")
    end
    function RM.ReminderFont(fs, size, ivory, role)
        local color = { fs:GetTextColor() }
        Q.Font(fs, (role == "serif" or size >= 17) and "sectionTitle" or "body", size)
        if not ivory and color[1] then fs:SetTextColor(unpack(color)) end
        return fs
    end
    local function Button(parent, label, width, variant, onClick, height)
        local b = C.Button(Q.Context(parent), parent, label, width, variant, onClick, height or 24)
        b.quietForgedReminderNative = true
        Q.Font(b.text, "controlLabel", 14)
        b.text:ClearAllPoints()
        b.text:SetPoint("CENTER")
        b.text:SetWidth(math.max(1, width - 9))
        function b:SetActive(on) self:SetEnabled(on == true) end
        return b
    end
    function RW.Button(parent, label, width, kind, onClick)
        return Button(parent, label, width, kind == "danger" and "destructive" or kind == "primary" and "primary" or "secondary", onClick)
    end
    function RM.Segment(parent, label, width, onClick, height)
        return Button(parent, label, width, "secondary", onClick, height)
    end
    function RW.Dropdown(parent, width, onPick, compact)
        local b = Button(parent, compact and "···" or "", width, compact and "secondary" or "dropdown",
            function(self) self:OpenMenu() end)
        b.onPick, b.compactMenu, b.active = onPick, compact == true, true
        b.quietForgedReminderMenu = true
        if not compact then
            b.text:ClearAllPoints()
            b.text:SetPoint("LEFT", 7, 0)
            b.text:SetJustifyH("LEFT")
            b.text:SetWidth(math.max(1, width - 28))
            b:HookScript("OnSizeChanged", function() b.text:SetWidth(math.max(1, b:GetWidth() - 28)) end)
            local arrow = C.Art(Q.Context(parent), b, "Controls/dropdown_chevron", "OVERLAY")
            arrow:SetSize(14, 10); arrow:SetPoint("RIGHT", -6, 0)
        end
        function b:OpenMenu() if self.active then Wg.OpenMenu(self) end end
        function b:SetChoices(choices)
            self.choices = type(choices) == "function" and choices or function() return choices end
        end
        function b:SetValue(value, label)
            self.value = value
            self.text:SetText(label or tostring(value or ""))
        end
        function b:SetActive(on)
            self.active = on == true; self:SetEnabled(self.active)
            if not self.active then Wg.CloseMenu(self) end
        end
        b:HookScript("OnHide", function() Wg.CloseMenu(b) end)
        return b
    end
    function RW.ContextMenu(owner, choices, onPick)
        owner.quietForgedReminderMenu = true
        return Wg.ContextMenu(owner, choices, onPick)
    end
    -- Keep the single settings menu and its native input, choice callbacks
    -- and font previews, switching paint only for scoped reminder controls.
    function M.ReminderMenuStyle(menu, on)
        if not on then
            if menu.quietReminderBackground and menu.quietReminderBackground:IsShown() then
                menu.quietReminderBackground:Hide()
                for _, row in ipairs(menu.rows) do
                    row.quietReminderSelected:Hide()
                    row.materialSelected = row.legacyReminderSelected
                    if row.quietReminderPriorFont then row.text:SetFont(unpack(row.quietReminderPriorFont)) end
                end
            end
            return
        end
        M.MenuStyle(menu, false)
        if not menu.quietReminderBackground then
            local bg = CreateFrame("Frame", nil, menu)
            bg:SetAllPoints(menu); bg:SetFrameLevel(menu:GetFrameLevel())
            C.Floating(Q.Context(menu), menu, bg)
            menu.quietReminderBackground = bg
            for _, row in ipairs(menu.rows) do
                row.quietReminderPriorFont = { row.text:GetFont() }
                row.quietReminderSelected = C.Fill(Q.Context(menu), row, "selectionBackground", .8)
            end
        end
        menu.quietReminderBackground:Show()
        menu.materialMode = true
        menu:SetBackdropColor(0, 0, 0, 0)
        menu:SetBackdropBorderColor(0, 0, 0, 0)
        for _, piece in pairs(menu.twichPopover or {}) do piece:Hide() end
        for _, row in ipairs(menu.rows) do
            if row.materialSelected ~= row.quietReminderSelected then row.legacyReminderSelected = row.materialSelected end
            row.materialSelected = row.quietReminderSelected
            row.materialSelected:Hide(); row.hover:SetAlpha(1)
            Q.Font(row.text, "body", 14)
            row.mark:SetColorTexture(unpack(Q.Color("frameAccent")))
        end
    end
    function RW.EditBox(parent, width, height)
        local box = CreateFrame("EditBox", nil, parent)
        box:SetSize(width, height or 22)
        box:SetAutoFocus(false)
        box:SetTextInsets(6, 6, 0, 0)
        box:SetScript("OnEscapePressed", box.ClearFocus)
        box:SetScript("OnEnterPressed", box.ClearFocus)
        Q.Field(box)
        Q.Font(box, "body", 14)
        box.quietForgedReminderNative = true
        return box
    end
    function RM.ReminderControl(control, kind)
        if not control or control.quietForgedReminderNative or control.quietForgedButton or control.quietForgedField then return end
        if kind == "field" then Q.Field(control)
        else
            Q.Button(control, kind == "confirmation" and "primary" or kind == "danger" and "destructive" or kind == "dropdown" and "dropdown" or "secondary")
            if control.text then Q.Font(control.text, "controlLabel", 14) end
        end
    end
    function RM.PanelFace(frame, kind)
        if kind == "canvas" then
            local bg = CreateFrame("Frame", nil, frame)
            bg:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
            bg:SetAllPoints(frame)
            Q.Panel(bg, "well")
            return bg
        end
        return Q.Panel(frame, (kind == "espresso" or kind == "well" or kind == "editor") and "well" or nil)
    end
    function RW.Panel(frame) Q.Panel(frame); return {} end
    function RW.Well(frame) Q.Panel(frame, "well"); return {} end
    function RM.Card(frame, lines)
        for _, line in pairs(lines or {}) do line:Hide() end
        Q.Panel(frame)
    end
    function RM.QuietTile(frame, role, layer, sub)
        local texture = C.Art(Q.Context(frame), frame, "Materials/charcoal_panel", layer or "BACKGROUND", sub or 0)
        texture:SetAllPoints(frame)
        texture:SetHorizTile(true)
        texture:SetVertTile(true)
        return texture
    end
    function RM.WorkspaceFrame(frame, hollow)
        local skin = Q.Window(frame, { bare = hollow == true })
        if hollow then frame.workspaceGrain = RM.QuietTile(frame, "outer", "BACKGROUND", -7) end
        return skin
    end
    function RM.Companion(frame, hollow) return RM.WorkspaceFrame(frame, hollow) end
    function RM.HeaderBand(frame, height)
        local seam = C.Fill(Q.Context(frame), frame, "separator", .8, "BORDER")
        seam:ClearAllPoints()
        seam:SetPoint("TOPLEFT", 12, -height)
        seam:SetPoint("TOPRIGHT", -12, -height)
        seam:SetHeight(1)
    end
    function RM.ReminderRow(row) row.sel = Q.Row(row).sel end
    function RM.MaterialHover(frame, when)
        if frame.quietForgedRow then return end
        local skin = Q.Row(frame, { managed = when ~= nil })
        skin:SetStripe(false)
        if when then
            frame:HookScript("OnEnter", function() skin:SetHot(when() and frame:IsEnabled()) end)
            frame:HookScript("OnLeave", function() skin:SetHot(false) end)
        end
    end
    function RM.ScrollRail(scroll, active)
        if scroll.quietReminderFit then return scroll.quietReminderFit end
        Q.Scroll(scroll, { shared = true })
        local bar = scroll.ScrollBar
        local full
        local function Fit()
            if not full then return end
            local height = math.max(0, scroll:GetHeight())
            local position = math.min(scroll:GetVerticalScroll(), math.max(0, full - height))
            if position ~= scroll:GetVerticalScroll() then scroll:SetVerticalScroll(position) end
            bar:SetMetrics(full, height, position)
        end
        scroll:HookScript("OnSizeChanged", Fit)
        scroll.quietReminderFit = function(contentHeight) full = contentHeight; Fit() end
        return scroll.quietReminderFit
    end
    function RW.Scroll(parent, contentWidth)
        local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
        scroll.scrollBarHideable = 1
        if type(ScrollFrame_OnScrollRangeChanged) == "function" then pcall(ScrollFrame_OnScrollRangeChanged, scroll) end
        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(contentWidth, 1)
        scroll:SetScrollChild(content)
        local fit = RM.ScrollRail(scroll)
        if fit then content:HookScript("OnSizeChanged", function() fit(content:GetHeight()) end) end
        return scroll, content
    end
    function RM.ContextTip(owner, title, body)
        return C.Tooltip(Q.Context(owner), owner, { title = title, width = 246,
            text = function()
                local a, b = body
                if type(body) == "function" then a, b = body(owner) end
                return (a or "") .. (b and "\n" .. b or "")
            end })
    end
end
