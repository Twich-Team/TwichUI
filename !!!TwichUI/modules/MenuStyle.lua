-- TwichUI: frame appearance (broker menus, and the refreshments panel)
-- A look a player can set for some of TwichUI's own frames: background texture, color and opacity,
-- and border texture, thickness, color and opacity. R.MenuStyle is the look of every menu TwichUI
-- opens from a data bar launcher (Mage Travel, Mage Conjuring), saved in TwichUIDB.ui.brokerMenu;
-- MenuStyle.New(savedKey, defaults) makes another, separately saved look with the same choices
-- (the refreshments panel's, in TwichUIDB.ui.refreshmentsStyle). Only the values the player has
-- changed are saved, so a default can still be improved later. Not part of configuration sharing or
-- backups, like the rest of TwichUI's own settings.
-- Apply(frame) draws the look on a BackdropTemplate frame. The background and the border are the
-- backdrop's own pieces, each with its own color and alpha, so neither opacity touches the menu's
-- text, icons or buttons, or the other piece. Textures are named by a stable id, never a list
-- position:
--   "none"       nothing is drawn;
--   "solid"      a flat color (background) or a plain line (border);
--   "<name>"     one of the game's own textures listed in BUILTIN below, or any texture the
--                LibSharedMedia "background" / "border" lists have (any addon's, also ones added
--                after TwichUI loads);
--   "eui:<key>"  for a border, one of EllesmereUI's own border textures, such as Pixels Textured,
--                drawn by its own API through modules/Borders.lua as the Food and Drink buttons do;
--                for a background, one of the textures EllesmereUI offers for its own backgrounds
--                (its chat background, its bars: Melli, Plating, Glass, Pixels Background ...), read
--                from its EllesmereUI.BuildBarTextureTables. Listed and drawn only while EllesmereUI
--                is installed; nothing of its is copied;
--   "bar:<name>" (backgrounds only) a texture in LibSharedMedia's "statusbar" list, which
--                EllesmereUI also offers as backgrounds.
-- EllesmereUI's and the status bar textures are stretched over the frame and tinted by the color,
-- as EllesmereUI draws them; the game's and LibSharedMedia's backgrounds repeat.
-- A saved name that is no longer there is drawn as "solid" and stays saved and listed, marked
-- "(not available)", until the player picks.
-- A look may also name three optional settings (a look that doesn't keeps the behaviour above):
--   bgTiling   "auto" (as above), "tile" or "stretch": how a textured background fills the frame;
--   bgTileSize the size a tiled background repeats at, in pixels;
--   bgInset    how far the background sits in from the frame's edge, in pixels.
-- A look may add border ids of its own (options.extraBorders, { id, label } pairs); such a border is
-- drawn by the look's owner, Apply only draws no edge for it and says so (its second result).
-- options.sources labels the textures EllesmereUI offers, so a list says where each comes from.
-- R.MenuStyle.Fonts is the font side of the same idea: LibSharedMedia's fonts, by stable name.
-- R.MenuStyle.StatusBars is the same for the textures a bar's fill is drawn with.

local R = TwichUI

local WHITE = [[Interface\Buttons\WHITE8x8]]
local TILE = 64   -- how big a textured background is repeated, in pixels

-- The menus' defaults are the look they had before this was a setting: the Chronicle's umber
-- (a little lighter, as its popovers are) with a thin bronze line.
local MENU_DEFAULTS = {
    bgTexture = "solid", bgColor = "ff2b2117", bgOpacity = 100,
    borderTexture = "solid", borderColor = "ff8c6e38", borderOpacity = 95, borderSize = 1,
}
-- Border thickness is in screen pixels. A textured border needs a few to read at all, and a frame
-- keeps its text clear of a thick one, so the limit is modest.
local LIMITS = {
    bgOpacity = { 0, 100 }, borderOpacity = { 0, 100 }, borderSize = { 0, 16 },
    bgTileSize = { 16, 256 }, bgInset = { 0, 16 },
}
-- What a look gets for the optional settings it does not name in its own defaults.
local OPTIONAL_DEFAULTS = { bgTiling = "auto", bgTileSize = TILE, bgInset = 0 }
local TILINGS = { auto = true, tile = true, stretch = true }

-- The game's own textures, by LibSharedMedia's usual names. Each path is one Blizzard's own
-- interface code (the Forever branch of the UI source) draws, so the client has it. Nothing is
-- copied from another addon.
local BUILTIN = {
    background = {
        -- The material behind the settings dialog.
        { "Quiet Forged", [[Interface\AddOns\!!!TwichUI\media\design-v1\Materials\charcoal_panel.tga]] },
        { "Blizzard Tooltip", [[Interface\Tooltips\UI-Tooltip-Background]] },
        { "Blizzard Dialog Background", [[Interface\DialogFrame\UI-DialogBox-Background]] },
        { "Blizzard Dialog Background Dark", [[Interface\DialogFrame\UI-DialogBox-Background-Dark]] },
        { "Blizzard Marble", [[Interface\FrameGeneral\UI-Background-Marble]] },
        { "Blizzard Rock", [[Interface\FrameGeneral\UI-Background-Rock]] },
    },
    border = {
        { "Blizzard Tooltip", [[Interface\Tooltips\UI-Tooltip-Border]] },
        { "Blizzard Dialog", [[Interface\DialogFrame\UI-DialogBox-Border]] },
        { "Blizzard Dialog Gold", [[Interface\DialogFrame\UI-DialogBox-Gold-Border]] },
    },
}
local builtinPath = {}
for kind, list in pairs(BUILTIN) do
    builtinPath[kind] = {}
    for _, entry in ipairs(list) do builtinPath[kind][entry[1]] = entry[2] end
end

local function SharedMedia() return LibStub and LibStub("LibSharedMedia-3.0", true) end

local BAR_PREFIX = "bar:"
-- Names some media packs register as status bars that are icons, not textures (EllesmereUI leaves
-- them out of its lists too).
local NOT_TEXTURES = { play_icon = true, stop_icon = true, user_icon = true, users_icon = true }

local function BarName(id)
    if type(id) == "string" and id:sub(1, #BAR_PREFIX) == BAR_PREFIX then return id:sub(#BAR_PREFIX + 1) end
end

-- The textures EllesmereUI offers for its own backgrounds, read once it is loaded:
-- { path = { [key] = file }, list = { { "eui:<key>", name }, ... } } in its order, or nil without it.
local euiBackgrounds
local function EllesmereBackgrounds()
    local e = EllesmereUI
    if not (type(e) == "table" and type(e.BuildBarTextureTables) == "function") then return nil end
    if euiBackgrounds and euiBackgrounds.source == e then return euiBackgrounds end
    local ok, files, names, order = pcall(e.BuildBarTextureTables, true)
    if not (ok and type(files) == "table" and type(order) == "table") then return nil end
    local out = { source = e, path = {}, list = {} }
    for _, key in ipairs(order) do
        local file = files[key]
        if type(key) == "string" and key ~= "none" and type(file) == "string" and file ~= "" then
            out.path[key] = file
            local name = type(names) == "table" and names[key]
            out.list[#out.list + 1] = { R.Borders.EUI_PREFIX .. key, type(name) == "string" and name or key }
        end
    end
    euiBackgrounds = out
    return out
end

---------------------------------------------------------------------------
-- Values, colors and textures: the same for every look.
---------------------------------------------------------------------------
local function Valid(key, value)
    local limit = LIMITS[key]
    if limit then
        return type(value) == "number" and value == value and value >= limit[1] and value <= limit[2]
            and math.floor(value) == value
    elseif key == "bgTexture" or key == "borderTexture" then return R.Borders.ValidName(value)
    elseif key == "bgTiling" then return type(value) == "string" and TILINGS[value] == true
    elseif key == "bgColor" or key == "borderColor" then
        return type(value) == "string" and value:match("^%x%x%x%x%x%x%x%x$") ~= nil
    end
    return false
end

-- "AARRGGBB" as r, g, b in 0-1. The alpha part is ignored: opacity is its own setting.
local function ParseColor(hex)
    if not Valid("bgColor", hex) then return nil end
    local function part(i) return tonumber(hex:sub(i, i + 1), 16) / 255 end
    return part(3), part(5), part(7)
end

-- The file for a texture id of a kind ("background" or "border"), and what became of it:
-- "ok", "none" (nothing to draw), "eui" (an EllesmereUI border, drawn by it; no file), or
-- "missing" (the saved name isn't available now; the plain line or color is drawn instead). The shared-media table is read directly rather than through
-- Fetch, which would hand back a global override for the whole kind.
-- A third result, true, means the texture is stretched over the frame rather than repeated.
local function Resolve(kind, id)
    if id == "none" or id == "None" then return nil, "none" end
    if id == "solid" then return WHITE, "ok" end
    local euiKey = R.Borders.EllesmereKey(id)
    if euiKey and kind == "border" then
        local e = R.Borders.Ellesmere()
        if e and e.ResolveBorderTexture(euiKey) then return nil, "eui" end
        return WHITE, "missing"
    end
    if euiKey then
        local eb = EllesmereBackgrounds()
        local file = eb and eb.path[euiKey]
        if file then return file, "ok", true end
        return WHITE, "missing"
    end
    local barName = kind == "background" and BarName(id)
    if barName then
        local LSM = SharedMedia()
        local list = LSM and LSM:HashTable("statusbar")
        local file = list and list[barName]
        if (type(file) == "string" and file ~= "") or (type(file) == "number" and file > 0) then return file, "ok", true end
        return WHITE, "missing"
    end
    local path = builtinPath[kind] and builtinPath[kind][id]
    if not path then
        local LSM = SharedMedia()
        local list = LSM and LSM:HashTable(kind)
        path = list and list[id]
    end
    if (type(path) == "string" and path ~= "") or (type(path) == "number" and path > 0) then return path, "ok" end
    return WHITE, "missing"
end

-- LibSharedMedia's own list carries Blizzard textures from other versions of the game, which
-- this client may not have; only the ones in BUILTIN are offered.
local function Offered(kind, name)
    if name == "None" or name == "Solid" or not R.Borders.ValidName(name) then return false end
    if builtinPath[kind][name] then return false end   -- listed first, from BUILTIN
    return not name:find("^Blizzard ")
end

-- { { id, label }, ... } for a texture choice of a kind: the look's own extras, None, Solid, the
-- game's own, EllesmereUI's (while it is installed), then every LibSharedMedia entry of that kind,
-- sorted. The saved choice stays listed, marked, if it's gone.
-- extras: { { id, label }, ... } listed first. sources: label what EllesmereUI and the status bar
-- list offer, so the list says where a texture comes from.
local SOURCE_EUI, SOURCE_BAR = "  (EllesmereUI)", "  (status bar)"

local function Choices(kind, current, extras, sources)
    local list = {}
    for _, extra in ipairs(extras or {}) do list[#list + 1] = { extra[1], extra[2] } end
    list[#list + 1] = { "none", "None" }
    list[#list + 1] = { "solid", kind == "border" and "Solid line" or "Solid color" }
    for _, entry in ipairs(BUILTIN[kind]) do list[#list + 1] = { entry[1], entry[1] } end
    local files = {}   -- files already listed, so the same texture isn't offered twice under two names
    local named = {}   -- names already listed (without a source label)
    for _, choice in ipairs(list) do named[choice[2]] = true end
    if kind == "border" then
        for _, choice in ipairs(R.Borders.EllesmereChoices()) do
            if not builtinPath.border[choice[2]] then
                list[#list + 1] = sources and { choice[1], choice[2] .. SOURCE_EUI } or choice   -- not a name listed above
                named[choice[2]] = true
            end
        end
    else
        local eb = EllesmereBackgrounds()
        for _, choice in ipairs(eb and eb.list or {}) do
            list[#list + 1] = sources and { choice[1], choice[2] .. SOURCE_EUI } or choice
            named[choice[2]] = true
            files[eb.path[R.Borders.EllesmereKey(choice[1])]] = true
        end
    end
    local LSM = SharedMedia()
    local names = LSM and LSM:HashTable(kind)
    local sorted = {}
    for name in pairs(names or {}) do
        if Offered(kind, name) then sorted[#sorted + 1] = name end
    end
    table.sort(sorted)
    for _, name in ipairs(sorted) do list[#list + 1] = { name, name }; named[name] = true end
    if kind == "background" then
        -- Status bar textures, as EllesmereUI offers them for its backgrounds.
        local bars = LSM and LSM:HashTable("statusbar")
        local barNames = {}
        for name, file in pairs(bars or {}) do
            if Offered(kind, name) and not NOT_TEXTURES[name] and not named[name] and not files[file] then
                barNames[#barNames + 1] = name
            end
        end
        table.sort(barNames)
        for _, name in ipairs(barNames) do
            list[#list + 1] = { BAR_PREFIX .. name, sources and (name .. SOURCE_BAR) or name }
        end
    end
    for _, choice in ipairs(list) do if choice[1] == current then return list end end
    list[#list + 1] = { current, (R.Borders.EllesmereKey(current) or BarName(current) or current) .. " (not available)" }
    return list
end

-- UI units for some screen pixels at a frame's scale, so a 1-pixel line is one pixel at any UI
-- scale (a plain 1 is a blur or a skipped line at many scales). Worked out directly: the client's
-- PixelUtil.ConvertPixelsToUIForRegion rounds a size in UI units to a whole number of pixels, which is
-- 0 (no line at all) for a frame scaled below about half.
local function Pixels(frame, pixels)
    if pixels <= 0 then return 0 end
    if GetPhysicalScreenSize and frame and frame.GetEffectiveScale then
        local _, height = GetPhysicalScreenSize()
        local scale = frame:GetEffectiveScale()
        if type(height) == "number" and height > 0 and type(scale) == "number" and scale > 0 then
            return pixels * (768 / height) / scale
        end
    end
    return pixels
end

---------------------------------------------------------------------------
-- One look, saved in TwichUIDB.ui[savedKey]. defaults: a value for each of bgTexture, bgColor,
-- bgOpacity, borderTexture, borderColor, borderOpacity and borderSize (and, if the look uses them,
-- bgTiling, bgTileSize and bgInset). options: nil, or { extraBorders = { { id, label }, ... },
-- sources = true } (see the top of this file).
---------------------------------------------------------------------------
local looks = {}   -- each look's Notify, for a profile change (Profiles.lua)

local function New(savedKey, defaults, options)
    local extraBorders = options and options.extraBorders or nil
    local sources = options and options.sources or false
    local custom = {}   -- id -> true for the borders the look's owner draws
    for _, extra in ipairs(extraBorders or {}) do custom[extra[1]] = true end
    local MS = { DEFAULTS = defaults, LIMITS = LIMITS, ParseColor = ParseColor, Resolve = Resolve, Choices = Choices }
    function MS.IsCustomBorder(id) return custom[id] == true end
    local rules = { defaultSize = defaults.borderSize, defaultColor = defaults.borderColor,
        solidMax = 4, texturedMin = 8, texturedSeed = 12, maxSize = LIMITS.borderSize[2] }

    local function Saved()
        local saved = TwichUIDB and TwichUIDB.ui and TwichUIDB.ui[savedKey]
        return type(saved) == "table" and saved or nil
    end

    -- Read through Get, which falls back to the default for anything invalid.
    function MS.Get(key)
        local saved = Saved()
        local value = saved and saved[key]
        if Valid(key, value) then return value end
        local default = defaults[key]
        if default == nil then default = OPTIONAL_DEFAULTS[key] end
        return default
    end

    local subscribers = {}

    -- fn() is called after any of this look's settings changes (a frame or a preview redraws itself).
    function MS.Subscribe(fn) subscribers[#subscribers + 1] = fn end

    local function Notify()
        for _, fn in ipairs(subscribers) do
            local ok, err = pcall(fn)
            if not ok then geterrorhandler()(err) end
        end
    end
    looks[#looks + 1] = Notify

    -- Saves one setting (an invalid value is refused) and redraws.
    function MS.Set(key, value)
        if not Valid(key, value) then return false end
        TwichUIDB.ui = TwichUIDB.ui or {}
        if type(TwichUIDB.ui[savedKey]) ~= "table" then TwichUIDB.ui[savedKey] = {} end
        local saved = TwichUIDB.ui[savedKey]
        if saved[key] == value then return true end   -- the same value again changes nothing and redraws nothing
        -- a new border texture gets a thickness that suits it, unless the player set their own
        if key == "borderTexture" and value ~= "none" and not custom[value] then
            local size, color = MS.Get("borderSize"), MS.Get("borderColor")
            local newSize, newColor = R.Borders.Reseed(MS.Get("borderTexture"), value, size, color, rules)
            if newSize ~= size then saved.borderSize = newSize end
            if newColor ~= color then saved.borderColor = newColor end
        end
        saved[key] = value
        Notify()
        return true
    end

    -- Puts this whole look back to its defaults; nothing else of TwichUI's is touched.
    function MS.Reset()
        if TwichUIDB and TwichUIDB.ui then TwichUIDB.ui[savedKey] = nil end
        Notify()
    end

    function MS.BackgroundChoices() return Choices("background", MS.Get("bgTexture"), nil, sources) end
    function MS.BorderChoices() return Choices("border", MS.Get("borderTexture"), extraBorders, sources) end

    -- Whether the chosen background is an image that can be tiled or stretched (a plain color and
    -- None are neither), so a page can leave out the controls that would do nothing.
    function MS.BackgroundIsImage()
        local path, state = Resolve("background", MS.Get("bgTexture"))
        return state == "ok" and path ~= nil and path ~= WHITE
    end

    -- Media added after TwichUI loaded (another addon's pack): a saved choice that was waiting for
    -- it can now be drawn. The lists above are read afresh whenever a dropdown opens.
    R:OnInit(function()
        local LSM = SharedMedia()
        if not (LSM and LSM.RegisterCallback) then return end
        LSM.RegisterCallback(MS, "LibSharedMedia_Registered", function(_, kind, name)
            local bg = MS.Get("bgTexture")
            if (kind == "background" and name == bg) or (kind == "statusbar" and BAR_PREFIX .. name == bg)
                or (kind == "border" and name == MS.Get("borderTexture")) then
                Notify()
            end
        end)
    end)

    -- Draws the player's look on a BackdropTemplate frame: its backdrop (the background, and the
    -- border drawn inside the frame's edge) and, for the plain line, a faint highlight and shade just
    -- inside it as the Chronicle's popovers have. Only changes the frame's own pieces, never its
    -- children. Returns how far the border reaches in from the frame's edge, in UI units, so the
    -- caller can keep its content clear of it, and what was drawn for the border: "line", "texture",
    -- "eui", "none" (nothing), "custom" (one of the look's extra borders, which its owner draws) or
    -- "missing" (the saved name is not available, and the plain line is drawn).
    function MS.Apply(frame)
        local bgPath, _, stretch = Resolve("background", MS.Get("bgTexture"))
        local borderName = MS.Get("borderTexture")
        local edgePath, edgeState
        if custom[borderName] then
            edgePath, edgeState = nil, "custom"
        else
            edgePath, edgeState = Resolve("border", borderName)
        end
        local size = MS.Get("borderSize")
        local br, bg, bb = ParseColor(MS.Get("borderColor"))
        local alpha = MS.Get("borderOpacity") / 100

        -- EllesmereUI's border is drawn by it on a frame of ours; if it can't be, the plain line is. Like the
        -- line, it is the chosen number of screen pixels on a scaled frame too (RestedXP's window scale).
        local store = frame.twichBorders
        if not store then
            store = {}
            frame.twichBorders = store
        end
        if edgeState == "eui" and size > 0 then
            if R.Borders.Draw(store, frame, borderName, size, br, bg, bb, alpha, nil, true) ~= "ellesmere" then
                edgePath, edgeState = WHITE, "missing"
            end
        else
            R.Borders.Hide(store)
        end
        local eui = edgeState == "eui" and size > 0

        local edge = (edgePath or eui) and Pixels(frame, size) or 0
        local line = edge > 0 and edgePath == WHITE

        local info = {}
        if bgPath then
            info.bgFile = bgPath
            -- a flat color is neither tiled nor stretched; an image follows the look's tiling choice
            -- ("auto": EllesmereUI's and the status bar textures stretch, the rest repeat)
            local tiling = MS.Get("bgTiling")
            if bgPath == WHITE then info.tile = false
            elseif tiling == "tile" then info.tile = true
            elseif tiling == "stretch" then info.tile = false
            else info.tile = not stretch end
            info.tileSize = info.tile and Pixels(frame, MS.Get("bgTileSize")) or nil
            -- a textured border's corners are rounded: keep the background off them
            local inset = (edge > 0 and not line and not eui) and math.floor(edge / 4) or 0
            inset = math.max(inset, Pixels(frame, MS.Get("bgInset")))
            info.insets = { left = inset, right = inset, top = inset, bottom = inset }
        end
        if edge > 0 and edgePath then info.edgeFile = edgePath end
        info.edgeSize = (edge > 0 and edgePath) and edge or 1
        frame:SetBackdrop(info)   -- with neither, this clears the backdrop

        local r, g, b = ParseColor(MS.Get("bgColor"))
        frame:SetBackdropColor(r, g, b, MS.Get("bgOpacity") / 100)
        frame:SetBackdropBorderColor(br, bg, bb, alpha)

        local bevel = frame.twichBevel
        if not bevel then
            bevel = { top = frame:CreateTexture(nil, "BORDER"), bottom = frame:CreateTexture(nil, "BORDER") }
            frame.twichBevel = bevel
        end
        local hair = Pixels(frame, 1)
        bevel.top:SetColorTexture(0.79, 0.64, 0.29, 0.14 * alpha)
        bevel.bottom:SetColorTexture(0, 0, 0, 0.45 * alpha)
        for _, side in ipairs({ "top", "bottom" }) do
            local t = bevel[side]
            local up = side == "top"
            t:ClearAllPoints()
            t:SetHeight(hair)
            t:SetPoint(up and "TOPLEFT" or "BOTTOMLEFT", edge, up and -edge or edge)
            t:SetPoint(up and "TOPRIGHT" or "BOTTOMRIGHT", -edge, up and -edge or edge)
            t:SetShown(line)
        end
        local drawn
        if edgeState == "custom" then drawn = "custom"
        elseif edgeState == "none" then drawn = "none"
        elseif eui then drawn = "eui"
        elseif edgeState == "missing" then drawn = "missing"
        elseif line then drawn = "line"
        elseif edge > 0 then drawn = "texture"
        else drawn = "none" end   -- a size of 0
        return edge, drawn
    end

    -- Apply, for a frame that lays content out inside its border: the same drawing, but the first result is how
    -- far content must sit in from the edge, which is not always how thick the border is. An EllesmereUI texture
    -- is drawn in a cell as thick as the setting, centred on the frame's edge, and only a part of that cell is line
    -- (Pixels Textured: the line starts about a third of the way in), so clearing the whole cell leaves a wide
    -- empty margin that grows with the thickness. For one, the result is the line's reach (Borders.Inside), in
    -- the same units as Apply's. Anything else is Apply's answer. Draw first, then use the result.
    function MS.ApplyInset(frame)
        local edge, drawn = MS.Apply(frame)
        if drawn == "eui" then
            local size = MS.Get("borderSize")
            if size > 0 then edge = edge * (R.Borders.Inside(MS.Get("borderTexture"), size) / size) end
        end
        return edge, drawn
    end

    return MS
end

---------------------------------------------------------------------------
-- Fonts: LibSharedMedia's "font" list, by stable name. A saved name that is no longer there is drawn
-- with the caller's own font and stays saved (and listed, marked) until the player picks. The list is
-- built when asked for and kept until a font is registered, which is the one thing that changes it.
---------------------------------------------------------------------------
local Fonts = {}
local fontRest                       -- { { name, label }, ... } of every LibSharedMedia font, grouped and sorted
local fontUsable, fontUsableCount = {}, 0
local fontProbe
local fontSubscribers = {}
local FONT_CACHE = 16

-- Whether the game can draw a font file: asked once per file, with one hidden string, and the answers
-- kept for a few files only.
function Fonts.Usable(path)
    local known = fontUsable[path]
    if known ~= nil then return known end
    if not fontProbe then
        local holder = CreateFrame("Frame")
        holder:Hide()
        fontProbe = holder:CreateFontString()
    end
    local ok, result = pcall(fontProbe.SetFont, fontProbe, path, 12, "")
    local good = ok and result ~= false
    if fontUsableCount >= FONT_CACHE then
        for k in pairs(fontUsable) do fontUsable[k] = nil end
        fontUsableCount = 0
    end
    fontUsable[path] = good
    fontUsableCount = fontUsableCount + 1
    return good
end

-- The file for a saved font name, and what became of it: "ok", "default" (the name says to use the
-- caller's own: "default" or "inherit"), or "missing" (it isn't there or can't be drawn; the caller's
-- own is returned). fallback: the caller's own font file.
function Fonts.Resolve(id, fallback)
    if id == "default" or id == "inherit" then return fallback, "default" end
    local LSM = SharedMedia()
    local list = LSM and LSM:HashTable("font")
    local path = list and list[id]
    if type(path) == "string" and path ~= "" and Fonts.Usable(path) then return path, "ok" end
    return fallback, "missing"
end

-- Who a font name comes from, where that is known: "TwichUI", "EllesmereUI" or nil.
local function FontSource(name)
    local mine = R.MediaFonts
    if type(mine) == "table" and mine[name] then return "TwichUI" end
    local e = rawget(_G, "EllesmereUI")
    if type(e) == "table" then
        local files, game = e.FONT_FILES, e.FONT_BLIZZARD
        if (type(files) == "table" and files[name]) or (type(game) == "table" and game[name]) then return "EllesmereUI" end
    end
end

local function BuildFontRest()
    local LSM = SharedMedia()
    local names = LSM and LSM:HashTable("font")
    local groups = { TwichUI = {}, EllesmereUI = {}, other = {} }
    for name in pairs(names or {}) do
        if name ~= "default" and name ~= "inherit" and R.Borders.ValidName(name) then
            local g = groups[FontSource(name) or "other"]
            g[#g + 1] = name
        end
    end
    local out = {}
    for _, key in ipairs({ "TwichUI", "EllesmereUI", "other" }) do
        table.sort(groups[key])
        for _, name in ipairs(groups[key]) do
            out[#out + 1] = { name, key == "other" and name or (name .. "  (" .. key .. ")") }
        end
    end
    return out
end

-- { { id, label }, ... }: first (the caller's own entries, such as { "default", "Game font" }), then
-- TwichUI's fonts, EllesmereUI's, and every other LibSharedMedia font. current stays listed, marked, if gone.
function Fonts.Choices(current, first)
    fontRest = fontRest or BuildFontRest()
    local list = {}
    for _, entry in ipairs(first or {}) do list[#list + 1] = entry end
    for _, entry in ipairs(fontRest) do list[#list + 1] = entry end
    for _, entry in ipairs(list) do if entry[1] == current then return list end end
    list[#list + 1] = { current, tostring(current) .. " (not available)" }
    return list
end

-- fn(name) is called after LibSharedMedia registers a font (the list and what can be drawn may have changed).
function Fonts.Subscribe(fn) fontSubscribers[#fontSubscribers + 1] = fn end

-- What the font code has kept (for the troubleshooting report).
function Fonts.Stats()
    return { listed = fontRest ~= nil and #fontRest or 0, probed = fontUsableCount, subscribers = #fontSubscribers }
end

R:OnInit(function()
    local LSM = SharedMedia()
    if not (LSM and LSM.RegisterCallback) then return end
    LSM.RegisterCallback(Fonts, "LibSharedMedia_Registered", function(_, kind, name)
        if kind ~= "font" then return end
        fontRest = nil
        for k in pairs(fontUsable) do fontUsable[k] = nil end
        fontUsableCount = 0
        for _, fn in ipairs(fontSubscribers) do
            local ok, err = pcall(fn, name)
            if not ok then geterrorhandler()(err) end
        end
    end)
end)

---------------------------------------------------------------------------
-- Status bar textures: the textures a bar's fill is drawn with, by stable id. "solid" is a flat fill,
-- "eui:<key>" one of the textures EllesmereUI offers for its own bars (listed and drawn only while it is
-- installed; nothing of its is copied), and any other id is a LibSharedMedia "statusbar" name, so a pack
-- another addon registers appears here too. A saved id that is no longer there resolves to nothing and
-- the caller draws its own; the choice stays saved and listed, marked, until the player picks.
---------------------------------------------------------------------------
local StatusBars = {}
local barSubscribers = {}

-- The file for an id and what became of it: "ok", or "missing" (and no file: the caller's own is drawn).
function StatusBars.Resolve(id)
    local material = R.StatusBarMaterials and R.StatusBarMaterials.Path(id)
    if material then return material, "ok" end
    if id == "solid" then return WHITE, "ok" end
    local euiKey = R.Borders.EllesmereKey(id)
    if euiKey then
        local eb = EllesmereBackgrounds()
        local file = eb and eb.path[euiKey]
        if file then return file, "ok" end
        return nil, "missing"
    end
    local LSM = SharedMedia()
    local list = LSM and LSM:HashTable("statusbar")
    local file = list and list[id]
    if (type(file) == "string" and file ~= "") or (type(file) == "number" and file > 0) then return file, "ok" end
    return nil, "missing"
end

-- { { id, label }, ... }: first (the caller's own entries), a flat fill, EllesmereUI's textures, then every
-- LibSharedMedia status bar texture sorted by name. current stays listed, marked, if it has gone.
function StatusBars.Choices(current, first)
    local list, named, files = {}, {}, {}
    for _, entry in ipairs(first or {}) do list[#list + 1] = entry; named[entry[2]] = true end
    list[#list + 1] = { "solid", "Flat color" }
    named["Flat color"] = true
    local materials = R.StatusBarMaterials
    for _, item in ipairs(materials and materials.materials or {}) do
        list[#list + 1] = { "twui.status." .. item[1], item[2] }
        named[item[2]], files[materials.Path(item[1])] = true, true
    end
    local eb = EllesmereBackgrounds()
    for _, choice in ipairs(eb and eb.list or {}) do
        list[#list + 1] = { choice[1], choice[2] .. SOURCE_EUI }
        named[choice[2]] = true
        files[eb.path[R.Borders.EllesmereKey(choice[1])]] = true
    end
    local LSM = SharedMedia()
    local names = LSM and LSM:HashTable("statusbar")
    local sorted = {}
    for name, file in pairs(names or {}) do
        if R.Borders.ValidName(name) and name ~= "None" and name ~= "Solid" and not NOT_TEXTURES[name]
            and not name:find("^Blizzard ") and not named[name] and not files[file] then
            sorted[#sorted + 1] = name
        end
    end
    table.sort(sorted)
    for _, name in ipairs(sorted) do list[#list + 1] = { name, name } end
    for _, entry in ipairs(list) do if entry[1] == current then return list end end
    list[#list + 1] = { current, (R.Borders.EllesmereKey(current) or tostring(current)) .. " (not available)" }
    return list
end

-- fn(name) is called after LibSharedMedia registers a status bar texture.
function StatusBars.Subscribe(fn) barSubscribers[#barSubscribers + 1] = fn end

R:OnInit(function()
    local LSM = SharedMedia()
    if not (LSM and LSM.RegisterCallback) then return end
    LSM.RegisterCallback(StatusBars, "LibSharedMedia_Registered", function(_, kind, name)
        if kind ~= "statusbar" then return end
        for _, fn in ipairs(barSubscribers) do
            local ok, err = pcall(fn, name)
            if not ok then geterrorhandler()(err) end
        end
    end)
end)

-- The broker menus' look, as it always was; New makes others.
-- A profile change: every look redraws once for what is saved now.
R.Profiles.OnApply("look", "menu-looks", function()
    for _, notify in ipairs(looks) do notify() end
end)

local MS = New("brokerMenu", MENU_DEFAULTS)
MS.New = New
MS.Fonts = Fonts
MS.StatusBars = StatusBars
R.MenuStyle = MS
