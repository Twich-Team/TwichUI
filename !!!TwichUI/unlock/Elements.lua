-- TwichUI Unlock Mode: the existing features' registrations. Each entry only says how to read, preview and save its
-- place and the few layout settings it really has, through the feature's own API; the editor has no feature code.
-- Adding a feature (action bars, unit frames, ...) means adding one Register call, here or in the feature's own file.

local R = TwichUI
local U = R.Unlock

local function ScreenSize() return UIParent:GetWidth(), UIParent:GetHeight() end
local function On(key) return function() return R:Enabled(key) end end

local function Owned(unlock)
    return function()
        if unlock and unlock() and unlock().Drives and unlock().Drives() then
            return { position = "EllesmereUI", locked = true,
                note = "EllesmereUI's Unlock Mode places this. Move it there, or turn that option off on its settings page." }
        end
        return { position = "TwichUI", locked = false }
    end
end

-- A number setting of a feature with Get/Set/LIMITS/DEFAULTS.
local function Number(src, key, label, step)
    return { key = key, label = label, kind = "number", min = src().LIMITS[key][1], max = src().LIMITS[key][2],
        step = step or 1, default = src().DEFAULTS[key],
        get = function() return src().Get(key) end, set = function(v) src().Set(key, v) end }
end
local function Choice(src, key, label, options)
    return { key = key, label = label, kind = "choice", options = options, default = src().DEFAULTS[key],
        get = function() return src().Get(key) end, set = function(v) src().Set(key, v) end }
end
local DIRECTION = { { "horizontal", "Across" }, { "vertical", "Down" } }

local function WithOverride(src, keys, v, fn)
    local over = {}
    for _, key in ipairs(keys) do over[key] = v[key] end
    src().override = over
    local ok, a, b = pcall(fn)
    src().override = nil
    if not ok then R.Fault("unlock preview", a) return nil end
    return a, b
end

-- A plain square of game art with a border: a stand-in that does nothing.
local function Icons(parent, textures)
    local host = CreateFrame("Frame", nil, parent)
    host:SetAllPoints()
    local made = {}
    for i, path in ipairs(textures) do
        local t = host:CreateTexture(nil, "ARTWORK")
        t:SetTexture(path)
        t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        made[i] = t
    end
    return host, made
end

---------------------------------------------------------------------------
-- Marker bar
---------------------------------------------------------------------------
local MB = function() return R.MarkerBar end
if R.MarkerBar then
    local KEYS = { "iconSize", "spacing", "scale" }
    local function Size(v)
        local shown = #MB().Items()
        local size, gap = v.iconSize, v.spacing
        local pad = 6
        local w = pad * 2 + shown * size + math.max(0, shown - 1) * gap
        return w * v.scale / 100, (pad * 2 + size) * v.scale / 100
    end
    U.Register({
        id = "twichui.markerBar", name = "Marker bar", category = "Combat", icon = "markers", page = "markersBar",
        enabled = On("markersBar"),
        position = function() return MB().Position() end,
        setPosition = function(x, y) MB().SetPosition(x, y) end,
        default = function() return MB().POSITION_DEFAULT.x, MB().POSITION_DEFAULT.y end,
        size = Size,
        note = function()
            if MB().Get("where") == "nameplate" then return "This is its fixed place, used in combat and when no nameplate is shown." end
        end,
        fields = { Number(MB, "iconSize", "Icon size"), Number(MB, "spacing", "Spacing"), Number(MB, "scale", "Scale %", 5) },
        preview = function(parent)
            local sample = MB().Sample(parent)
            return { Update = function(_, v)
                return WithOverride(MB, KEYS, v, function()
                    sample.Update()
                    sample.root:SetScale(v.scale / 100)
                    return true
                end)
            end }
        end,
    })
end

---------------------------------------------------------------------------
-- Food and drink buttons
---------------------------------------------------------------------------
local FD = function() return R.FoodDrink end
if R.FoodDrink then
    local function Size(v)
        local _, _, shown = FD().Footprint()
        return FD().FootprintFor(math.max(1, shown), v.size, v.spacing, v.layout == "vertical")
    end
    U.Register({
        id = "twichui.foodDrink", name = "Food & Drink buttons", category = "Quality of Life", icon = "foodAndDrink", page = "food",
        enabled = On("foodDrink"),
        position = function() return FD().Placement() end,
        setPosition = function(x, y) FD().SetPosition(x, y) end,
        default = function()
            local saved = TwichUIDB.ui.foodDrinkPosition
            TwichUIDB.ui.foodDrinkPosition = nil
            local x, y = FD().Position()
            TwichUIDB.ui.foodDrinkPosition = saved
            return x, y
        end,
        size = Size,
        owner = Owned(function() return R.FoodDrink.Unlock end),
        fields = { Number(FD, "size", "Button size"), Number(FD, "spacing", "Spacing"), Choice(FD, "layout", "Direction", DIRECTION) },
        preview = function(parent)
            local host, icons = Icons(parent, { [[Interface\Icons\INV_Misc_Food_15]], [[Interface\Icons\INV_Drink_07]] })
            return { Update = function(_, v)
                local down = v.layout == "vertical"
                for i, t in ipairs(icons) do
                    t:ClearAllPoints()
                    t:SetSize(v.size, v.size)
                    local at = (i - 1) * (v.size + v.spacing)
                    t:SetPoint("TOPLEFT", host, "TOPLEFT", down and 0 or at, down and -at or 0)
                end
            end }
        end,
    })
end

---------------------------------------------------------------------------
-- Camping bar and sleeping bag bar
---------------------------------------------------------------------------
local CB = function() return R.Camping end
if R.Camping then
    local KEYS = { "size", "spacing", "perLine", "layout" }
    local function Count() return math.max(4, CB().Count and CB().Count() or 0) end
    U.Register({
        id = "twichui.campingBar", name = "Camping bar", category = "Adventure", icon = "camping", page = "camping",
        enabled = On("campingBar"),
        position = function() return CB().Placement() end,
        setPosition = function(x, y) CB().SetPosition(x, y) end,
        default = function() return 0, -170 end,
        size = function(v) return R.CampingState.Footprint(Count(), v.size, v.spacing, v.perLine, v.layout == "vertical") end,
        owner = Owned(function() return R.Camping.Unlock end),
        fields = { Number(CB, "size", "Button size"), Number(CB, "spacing", "Spacing"), Number(CB, "perLine", "Buttons per line"),
            Choice(CB, "layout", "Direction", DIRECTION) },
        preview = function(parent)
            local sample = CB().Sample(parent)
            local art = { [[Interface\Icons\Spell_Fire_Fire]], [[Interface\Icons\INV_Fabric_Linen_01]],
                [[Interface\Icons\INV_Misc_Food_15]], [[Interface\Icons\INV_Drink_07]] }
            return { Update = function(_, v)
                local list = {}
                for i = 1, Count() do list[i] = { icon = art[(i - 1) % #art + 1], state = "ready" } end
                WithOverride(CB, KEYS, v, function() return sample.Update(list) end)
            end }
        end,
    })
end
local RB = function() return R.CampingRest end
if R.CampingRest and R.Camping then
    local KEYS = { "restWidth", "restHeight" }
    U.Register({
        id = "twichui.sleepingBagBar", name = "Sleeping bag bar", category = "Adventure", icon = "camping", page = "camping",
        enabled = On("campingBar"),
        position = function() return RB().Placement() end,
        setPosition = function(x, y) RB().SetPosition(x, y) end,
        default = function() return 0, -215 end,
        size = function(v) return v.restWidth, v.restHeight end,
        owner = Owned(function() return R.CampingRest.Unlock end),
        fields = { Number(CB, "restWidth", "Width", 5), Number(CB, "restHeight", "Height") },
        preview = function(parent)
            local sample = RB().Sample(parent)
            return { Update = function(_, v) WithOverride(CB, KEYS, v, sample.Update) end }
        end,
    })
end

---------------------------------------------------------------------------
-- Return the Favor
---------------------------------------------------------------------------
local BB = function() return R.BuffBack end
if R.BuffBack then
    U.Register({
        id = "twichui.returnTheFavor", name = "Return the Favor", category = "Quality of Life", icon = "qualityOfLife", page = "buffBack",
        enabled = On("buffBack"),
        position = function() return BB().Place() end,
        setPosition = function(x, y) BB().SetPlace(x, y) end,
        default = function() return BB().DEFAULTS.x, BB().DEFAULTS.y end,
        owner = Owned(function() return R.BuffBackUnlock end),
        size = function(v)
            local h = v.maxRows * v.rowHeight + (v.maxRows - 1) * v.spacing
            return v.width * v.scale / 100, h * v.scale / 100
        end,
        fields = { Choice(BB, "growth", "List grows", { { "down", "Downwards" }, { "up", "Upwards" } }),
            Number(BB, "width", "Width", 5), Number(BB, "rowHeight", "Row height"), Number(BB, "spacing", "Spacing"),
            Number(BB, "maxRows", "Names shown"), Number(BB, "scale", "Scale %", 5), Number(BB, "opacity", "Opacity %", 5) },
    })
end

---------------------------------------------------------------------------
-- Loot roll cards: the saved place is the TOP centre of the stack.
---------------------------------------------------------------------------
local LR = function() return R.LootRolls end
if R.LootRolls then
    local function Height(v) return 110 * v.scale / 100 end
    U.Register({
        id = "twichui.lootRolls", name = "Loot roll cards", category = "Inventory & Economy", icon = "lootRolls", page = "lootRolls",
        enabled = On("lootRolls"),
        position = function()
            local x, y = LR().Place()
            return x, y - Height({ scale = LR().Get("scale") }) / 2
        end,
        setPosition = function(x, y, v) LR().SetPlace(x, y + Height(v) / 2) end,
        default = function() return LR().DEFAULTS.x, LR().DEFAULTS.y - Height({ scale = LR().DEFAULTS.scale }) / 2 end,
        size = function(v) return 320 * v.scale / 100, Height(v) end,
        fields = { Choice(LR, "growth", "Stack grows", { { "down", "Downwards" }, { "up", "Upwards" } }),
            Number(LR, "scale", "Scale %", 5), Number(LR, "spacing", "Spacing"), Number(LR, "maxCards", "Cards shown") },
    })
end

---------------------------------------------------------------------------
-- Timeflow
---------------------------------------------------------------------------
local TF = function() return R.TimeflowConfig end
if R.TimeflowConfig then
    U.Register({
        id = "twichui.timeflow", name = "Timeflow", category = "Combat", icon = "timeflow", page = "timeflow",
        enabled = On("timeflow"),
        position = function() return TF().Get("x"), TF().Get("y") end,
        setPosition = function(x, y) TF().Set("x", U.Round(x)) TF().Set("y", U.Round(y)) end,
        default = function() return TF().DEFAULTS.x, TF().DEFAULTS.y end,
        size = function(v)
            local view = R.Timeflow and R.Timeflow.view
            local w, h = v.width, 80
            if view and view.g then h = view.g.height end
            return w * v.frameScale / 100, h * v.frameScale / 100
        end,
        fields = { Choice(TF, "direction", "Direction", { { "left", "Right to left" }, { "right", "Left to right" } }),
            Number(TF, "width", "Width", 10), Number(TF, "laneHeight", "Lane height", 2), Number(TF, "iconSize", "Icon size", 2),
            Number(TF, "frameScale", "Scale %", 5) },
        owner = Owned(function()
            return { Drives = function()
                return TF().Get("unlockMode") == true and EllesmereUI ~= nil and EllesmereUI.RegisterUnlockElements ~= nil
            end }
        end),
    })
end

---------------------------------------------------------------------------
-- Healer Watch and Echoes of Faith: saved as a point of the screen plus an offset to the same point of the panel.
---------------------------------------------------------------------------
local function PointPlace(spec, src, setPlace, w, h, extra)
    local function Size(v) return w * v.scale / 100, h * v.scale / 100 end
    local function ToCenter(point, x, y, scale)
        local sw, sh = ScreenSize()
        local ew, eh = Size({ scale = scale })
        local px, py = U.PointOf(0, 0, sw, sh, point)
        return U.CenterFor(px + x, py + y, ew, eh, point)
    end
    spec.position = function() return ToCenter(src().Get("point"), src().Get("x"), src().Get("y"), src().Get("scale")) end
    spec.default = function() local d = src().DEFAULTS return ToCenter(d.point, d.x, d.y, d.scale) end
    spec.size = Size
    spec.setPosition = function(cx, cy, v)
        local point = src().Get("point")
        local sw, sh = ScreenSize()
        local ew, eh = Size(v)
        local px, py = U.PointOf(cx, cy, ew, eh, point)
        local sx, sy = U.PointOf(0, 0, sw, sh, point)
        setPlace()(point, U.Round(px - sx), U.Round(py - sy))
    end
    spec.fields = { Number(src, "scale", "Scale %", 5), Number(src, "opacity", "Opacity %", 5) }
    for _, field in ipairs(extra or {}) do spec.fields[#spec.fields + 1] = field end
    return U.Register(spec)
end
if R.HealerWatch then
    local HW = function() return R.HealerWatch end
    PointPlace({ id = "twichui.healerWatch", name = "Healer Watch", category = "Combat", icon = "healerWatch",
        page = "healerWatch", enabled = On("healerWatch") }, HW, function() return R.HealerWatch.SetPlace end, 220, 72,
        { Number(HW, "width", "Width", 5), Number(HW, "barHeight", "Bar height"), Number(HW, "textSize", "Text size") })
end
if R.EchoesConfig then
    local EC = function() return R.EchoesConfig end
    PointPlace({ id = "twichui.echoesTracker", name = "Echoes of Faith tracker", category = "Combat", icon = "echoesOfFaith",
        page = "echoesOfFaith" }, EC, function() return R.EchoesConfig.SetPlace end, 252, 96)
end

---------------------------------------------------------------------------
-- Class resource bars, cozy bag button, dungeon tracker
---------------------------------------------------------------------------
local RC = function() return R.ClassBars end
if R.ClassBars then
    for _, group in ipairs({ { "main", "Class resource bars" }, { "aux", "Second resource bar" } }) do
        local key = group[1]
        U.Register({
            id = "twichui.classBars." .. key, name = group[2], category = "Combat", icon = "classResources", page = "classBars",
            enabled = On("classBars"),
            position = function() return RC().Position(key) end,
            setPosition = function(x, y) RC().SetPosition(key, U.Round(x), U.Round(y)) end,
            default = function() local d = RC().DEFAULT_POSITION[key] return d[1], d[2] end,
            size = function(v)
                local s = v.scale / 100
                if key == "aux" then return v.secondaryWidth * s, v.secondaryHeight * s end
                return v.primaryWidth * s, v.primaryHeight * s
            end,
            fields = key == "aux" and { Number(RC, "secondaryWidth", "Width", 5), Number(RC, "secondaryHeight", "Height"),
                    Number(RC, "scale", "Scale % (both bars)", 5), Number(RC, "opacity", "Opacity % (both bars)", 5) }
                or { Choice(RC, "placement", "Second bar", { { "below", "Below" }, { "above", "Above" }, { "separate", "Separate" } }),
                    Number(RC, "primaryWidth", "Width", 5), Number(RC, "primaryHeight", "Height"), Number(RC, "gap", "Gap"),
                    Number(RC, "scale", "Scale %", 5), Number(RC, "opacity", "Opacity %", 5) },
        })
    end
end

local CZ = function() return R.CozyBagButton end
if R.CozyBagButton then
    U.Register({
        id = "twichui.cozyBagButton", name = "Sleeping Bag guide button", category = "Adventure", icon = "sleepingBag", page = "cozyBag",
        position = function() local x, y = CZ().Position() return x, y end,
        setPosition = function(x, y) CZ().SetPosition(U.Round(x), U.Round(y)) end,
        default = function() local w = ScreenSize() return -(w / 2) + 60, 140 end,
        size = function(v) return v.size, v.size end,
        fields = { Choice(CZ, "label", "Show", { { "icon", "Icon only" }, { "name", "Icon and name" } }),
            Number(CZ, "size", "Button size"), Number(CZ, "opacity", "Opacity %", 5) },
    })
end

if R.Adventure and R.Adventure.Tracker then
    local T, Store = R.Adventure.Tracker, R.Adventure.Store
    local function Scale() return Store.Get("trackerScale") end
    U.Register({
        id = "twichui.dungeonTracker", name = "Dungeon tracker", category = "Adventure", icon = "workspaceAdventure", page = "adventureTracker",
        -- its saved place is in the tracker's own (scaled) units
        position = function() local x, y = T.Position() return x * Scale(), y * Scale() end,
        setPosition = function(x, y, v) local s = v and v.scale / 100 or Scale() T.SetPosition(U.Round(x / s), U.Round(y / s)) end,
        default = function() local _, h = ScreenSize() return 0, h / 2 - 128 * Scale() end,
        size = function(v) return 260 * v.scale / 100, 220 * v.scale / 100 end,
        fields = { { key = "scale", label = "Scale %", kind = "number", min = 60, max = 160, step = 5, default = 86,
            get = function() return U.Round(Scale() * 100) end, set = function(value) Store.Set("trackerScale", value / 100) end } },
    })
end
