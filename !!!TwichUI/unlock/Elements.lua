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

---------------------------------------------------------------------------
-- Samples: each feature's own renderer, drawn with made-up content. A sample's Update(sample, v) draws the draft's
-- settings and returns the size it takes on screen. Nothing in a sample can be clicked.
---------------------------------------------------------------------------
-- Runs fn with the feature's Get answering from the draft for the keys the editor is changing.
local function WithDraft(src, v, keys, fn)
    local get = src.Get
    src.Get = function(key, ...)
        if keys[key] and v[key] ~= nil then return v[key] end
        return get(key, ...)
    end
    local ok, a, b = pcall(fn)
    src.Get = get
    if not ok then error(a, 0) end
    return a, b
end

local function Deaden(frame)
    if frame.EnableMouse then frame:EnableMouse(false) end
    for _, child in ipairs({ frame:GetChildren() }) do Deaden(child) end
end

-- A spec.preview from make(holder) -> draw(v) -> width, height (at the holder's scale 1) and an optional scale.
local function Sampler(make)
    return function(parent)
        local holder = CreateFrame("Frame", nil, parent)
        holder:SetPoint("TOPLEFT")
        local draw = make(holder)
        return { Update = function(_, v)
            local w, h, scale = draw(v)
            scale = scale or 1
            holder:SetSize(w, h)
            holder:SetScale(scale)
            Deaden(holder)
            return w * scale, h * scale
        end }
    end
end

-- A spec.size taken from a second, hidden copy of the sample; fallback(v) when it cannot be drawn.
local stage
local function Measured(preview, fallback)
    local probe
    return function(v)
        if probe == nil then
            stage = stage or CreateFrame("Frame", nil, UIParent)
            stage:Hide()
            local ok, made = pcall(preview, stage)
            probe = ok and made or false
        end
        if probe then
            local ok, w, h = pcall(probe.Update, probe, v)
            if ok and type(w) == "number" and w > 1 and type(h) == "number" and h > 1 then return w, h end
        end
        return fallback(v)
    end
end

local function Keys(...)
    local set = {}
    for i = 1, select("#", ...) do set[select(i, ...)] = true end
    return set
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
        fields = { Number(FD, "size", "Button size"), Number(FD, "spacing", "Spacing"), Choice(FD, "layout", "Button direction", DIRECTION) },
        preview = Sampler(function(holder)
            local buttons = {}
            local art = { [[Interface\Icons\INV_Misc_Food_15]], [[Interface\Icons\INV_Drink_07]] }
            local keys = Keys("size")
            return function(v)
                local down = v.layout == "vertical"
                local _, _, shown = FD().Footprint()
                shown = math.max(1, shown or 1)
                for i = shown + 1, #buttons do buttons[i]:Hide() end
                for i = 1, shown do
                    local texture = art[(i - 1) % #art + 1]
                    buttons[i] = WithDraft(FD(), v, keys, function() return FD().DrawSample(holder, buttons[i], texture, 5) end)
                    local at = (i - 1) * (v.size + v.spacing)
                    buttons[i]:Show()
                    buttons[i]:ClearAllPoints()
                    buttons[i]:SetSize(v.size, v.size)
                    buttons[i]:SetPoint("TOPLEFT", holder, "TOPLEFT", down and 0 or at, down and -at or 0)
                end
                local long = shown * v.size + (shown - 1) * v.spacing
                return down and v.size or long, down and long or v.size
            end
        end),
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
            Choice(CB, "layout", "Button direction", DIRECTION) },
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
        preview = R.BuffBackList and Sampler(function(holder)
            local sample = R.BuffBackList.CreateDesignSample(holder)
            local keys = Keys("growth", "width", "rowHeight", "spacing", "maxRows", "opacity")
            return function(v)
                local w, h = WithDraft(BB(), v, keys, function()
                    local w, h = sample.Draw("default")
                    local fw, fh = BB().Footprint()
                    return w or fw, h or fh
                end)
                sample.frame:SetSize(w, h)
                sample.frame:SetAlpha(v.opacity / 100)
                return w, h, v.scale / 100
            end
        end),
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
    local Card = R.LootCards and Sampler(function(holder)
        local card
        return function(v)
            card = card or R.LootCards.NewCard(holder, { preview = true })
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT")
            R.LootCards.Draw(card, R.LootCards.SampleView("manual"))
            return card:GetWidth(), card:GetHeight(), v.scale / 100
        end
    end)
    local Size = Measured(Card, function(v) return 384 * v.scale / 100, 150 * v.scale / 100 end)
    local function Height(v) local _, h = Size(v) return h end
    U.Register({
        id = "twichui.lootRolls", name = "Loot roll cards", category = "Inventory & Economy", icon = "lootRolls", page = "lootRolls",
        enabled = On("lootRolls"),
        position = function() return LR().Place() end,
        setPosition = function(x, y) LR().SetPlace(x, y) end,
        default = function() return LR().DEFAULTS.x, LR().DEFAULTS.y end,
        offset = function(v) return 0, (v.growth == "up" and 1 or -1) * Height(v) / 2 end,
        size = Size,
        preview = Card,
        fields = { Choice(LR, "growth", "Stack grows", { { "down", "Downwards" }, { "up", "Upwards" } }),
            Number(LR, "scale", "Scale %", 5), Number(LR, "spacing", "Spacing"), Number(LR, "maxCards", "Cards shown") },
    })
end

---------------------------------------------------------------------------
-- Timeflow
---------------------------------------------------------------------------
local TF = function() return R.TimeflowConfig end
local TimeflowPreview = Sampler(function(holder)
    local view = R.TimeflowView.New(holder)
    local sample = R.TimeflowSample.New(view)
    return function(v)
        view:SetStyle(R.Timeflow.Style({ width = v.width, laneHeight = v.laneHeight, iconSize = v.iconSize, direction = v.direction }))
        sample:Load("several")
        view.frame:ClearAllPoints()
        view.frame:SetPoint("CENTER", holder, "CENTER")
        return view.g.width, view.g.height, v.frameScale / 100
    end
end)
if R.TimeflowConfig then
    U.Register({
        id = "twichui.timeflow", name = "Timeflow", category = "Combat", icon = "timeflow", page = "timeflow",
        enabled = On("timeflow"),
        position = function() return TF().Get("x"), TF().Get("y") end,
        setPosition = function(x, y) TF().Set("x", U.Round(x)) TF().Set("y", U.Round(y)) end,
        default = function() return TF().DEFAULTS.x, TF().DEFAULTS.y end,
        size = Measured(TimeflowPreview, function(v) return v.width * v.frameScale / 100, 80 * v.frameScale / 100 end),
        preview = TimeflowPreview,
        fields = { Choice(TF, "direction", "Timeline direction", { { "left", "Right to left" }, { "right", "Left to right" } }),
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
local function PointPlace(spec, src, setPlace, w, h, extra, preview)
    local function Fixed(v) return w * v.scale / 100, h * v.scale / 100 end
    local Size = preview and Measured(preview, Fixed) or Fixed
    spec.preview = preview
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
        { Number(HW, "width", "Width", 5), Number(HW, "barHeight", "Bar height"), Number(HW, "textSize", "Text size") },
        R.HealerDisplay and R.HealerWatcher and Sampler(function(holder)
            local surface = R.HealerDisplay.NewSurface(holder)
            surface:SetPoint("TOPLEFT")
            return function(v)
                local cfg = {}
                for k, value in pairs(R.HealerWatcher.Config()) do cfg[k] = value end
                for _, k in ipairs({ "width", "barHeight", "textSize", "opacity" }) do if v[k] then cfg[k] = v[k] end end
                cfg.scale = v.scale
                local w, h, fit = R.HealerDisplay.DrawSurface(surface, R.HealerWatcher.ScenarioView("normal"), cfg, 9000, 9000)
                surface:SetScale(1)
                return w, h, fit
            end
        end))
end
if R.EchoesConfig then
    local EC = function() return R.EchoesConfig end
    PointPlace({ id = "twichui.echoesTracker", name = "Echoes of Faith tracker", category = "Combat", icon = "echoesOfFaith",
        page = "echoesOfFaith" }, EC, function() return R.EchoesConfig.SetPlace end, 252, 96, nil,
        R.EchoesDisplay and R.EchoesModel and R.EchoesSim and Sampler(function(holder)
            local panel = R.EchoesDisplay.Create(holder)
            return function(v)
                -- a Prayer of Mending with four charges left, on a made-up ally
                local M, model, now = R.EchoesModel, R.EchoesModel.New(), 100
                local person = R.EchoesSim.PEOPLE[1]
                M.Cast(model, now - 5, person)
                M.Observe(model, now, { readable = true, ownCount = 1, others = 0, own = { guid = person.guid,
                    name = person.name, unit = person.unit, charges = 4, duration = 30, expiresAt = now + 25 } })
                local cfg = R.EchoesConfig.Snapshot()
                cfg.opacity = v.opacity or cfg.opacity
                R.EchoesDisplay.Render(panel, M.View(model, now), cfg)
                panel:ClearAllPoints()
                panel:SetPoint("TOPLEFT")
                panel:SetScale(1)
                panel:SetAlpha(cfg.opacity / 100)
                panel:Show()
                return panel:GetWidth(), panel:GetHeight(), v.scale / 100
            end
        end))
end

---------------------------------------------------------------------------
-- Class resource bars, cozy bag button, dungeon tracker
---------------------------------------------------------------------------
local RC = function() return R.ClassBars end
-- The bars a group draws for this character, first one first, and the box they fill (before scale).
local function Rows(group, v)
    local slots = group == "aux" and { "secondary", "tertiary" }
        or v.placement == "separate" and { "primary" } or { "primary", "secondary", "tertiary" }
    local class = select(2, UnitClass("player"))
    local mine = {}
    for _, slot in ipairs(RC().SlotsFor(class)) do mine[slot] = true end
    local rows, width, height = {}, 0, 0
    local gap = v.gap or RC().Get("gap")
    for _, slot in ipairs(slots) do
        if mine[slot] and RC().Get(slot .. "On") then
            local row = { slot = slot, width = v[slot .. "Width"] or RC().Get(slot .. "Width"),
                height = v[slot .. "Height"] or RC().Get(slot .. "Height") }
            rows[#rows + 1] = row
            width = math.max(width, row.width)
            height = height + row.height + (#rows > 1 and gap or 0)
        end
    end
    if not rows[1] then   -- this class has none here: a box of the usual size, to place for another character
        local slot = group == "aux" and "secondary" or "primary"
        width, height = v[slot .. "Width"] or RC().Get(slot .. "Width"), v[slot .. "Height"] or RC().Get(slot .. "Height")
    end
    return rows, width, height
end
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
                local rows, width, height = Rows(key, v)
                local s = v.scale / 100
                return width * s, height * s
            end,
            offset = function(v)
                local rows, _, height = Rows(key, v)
                if not rows[1] then return 0, 0 end
                local down = key == "aux" or v.placement ~= "above"
                return 0, (down and -1 or 1) * (height - rows[1].height) / 2 * v.scale / 100
            end,
            preview = R.ClassBarFrame and Sampler(function(holder)
                local bars = {}
                return function(v)
                    local rows, width, height = Rows(key, v)
                    local down = key == "aux" or v.placement ~= "above"
                    local at, used = 0, {}
                    for _, row in ipairs(rows) do
                        local bar = bars[row.slot] or R.ClassBarFrame.New(holder, row.slot)
                        bars[row.slot], used[row.slot] = bar, true
                        local segmented = row.slot == "secondary"
                        local view = { key = segmented and "COMBO_POINTS" or "ENERGY", kind = segmented and "segmented" or "continuous",
                            max = segmented and 5 or 100, cur = segmented and 3 or 70, ok = true }
                        view.token = view.key
                        local style = {}
                        for k, value in pairs(RC().Style(row.slot, view, select(2, UnitClass("player")))) do style[k] = value end
                        style.width, style.height = row.width, row.height
                        bar:Configure(style)
                        bar:SetState(view.cur, view.max, true)
                        bar.frame:ClearAllPoints()
                        if down then bar.frame:SetPoint("TOP", holder, "TOP", 0, -at)
                        else bar.frame:SetPoint("BOTTOM", holder, "BOTTOM", 0, at) end
                        bar.frame:SetAlpha(v.opacity / 100)
                        bar.frame:Show()
                        at = at + row.height + (v.gap or RC().Get("gap"))
                    end
                    for slot, bar in pairs(bars) do if not used[slot] then bar.frame:Hide() end end
                    return width, height, v.scale / 100
                end
            end),
            fields = key == "aux" and { Number(RC, "secondaryWidth", "Width", 5), Number(RC, "secondaryHeight", "Height"),
                    Number(RC, "scale", "Scale % (both bars)", 5), Number(RC, "opacity", "Opacity % (both bars)", 5) }
                or { Choice(RC, "placement", "Second bar", { { "below", "Below" }, { "above", "Above" }, { "separate", "Separate" } }),
                    Number(RC, "primaryWidth", "Width", 5), Number(RC, "primaryHeight", "Height"), Number(RC, "gap", "Gap"),
                    Number(RC, "scale", "Scale %", 5), Number(RC, "opacity", "Opacity %", 5) },
        })
    end
end

local CZ = function() return R.CozyBagButton end
local CozySample = R.CozyBagButton and R.CozyBagButton.Sample and Sampler(function(holder)
    local sample = R.CozyBagButton.Sample(holder)
    sample.frame:SetPoint("TOPLEFT")
    local keys = Keys("size", "label", "opacity")
    return function(v) return WithDraft(CZ(), v, keys, sample.Update) end
end)
if R.CozyBagButton then
    U.Register({
        id = "twichui.cozyBagButton", name = "Sleeping Bag guide button", category = "Adventure", icon = "sleepingBag", page = "cozyBag",
        position = function() local x, y = CZ().Position() return x, y end,
        setPosition = function(x, y) CZ().SetPosition(U.Round(x), U.Round(y)) end,
        default = function() local w = ScreenSize() return -(w / 2) + 60, 140 end,
        size = Measured(CozySample, function(v) return v.size, v.size end),
        preview = CozySample,
        fields = { Choice(CZ, "label", "Show", { { "icon", "Icon only" }, { "name", "Icon and name" } }),
            Number(CZ, "size", "Button size"), Number(CZ, "opacity", "Opacity %", 5) },
    })
end

if R.Adventure and R.Adventure.Tracker then
    local T, Store = R.Adventure.Tracker, R.Adventure.Store
    local function Scale() return Store.Get("trackerScale") end
    local A = R.Adventure
    -- the tracker as it is drawn in a dungeon, with a sample run; its buttons do nothing
    local Preview = A.TrackerLayout and A.TrackerLayout.View and Sampler(function(holder)
        local L = A.TrackerLayout
        local face = R.CraftLook.PanelFace(holder, "walnut")
        local custom = CreateFrame("Frame", nil, holder, "BackdropTemplate")
        custom:SetAllPoints()
        local quiet = function() end
        local view = L.View(holder, { step = quiet, map = quiet, toggleMap = quiet, bosses = quiet }, T.StyleSampleText)
        view:SetFrameLevel(holder:GetFrameLevel() + 3)
        return function(v)
            local data = L.Preview()
            if data.route and not data.routeIndex then
                local step, total = data.route:match("^(%d+)/(%d+)")
                data.routeIndex, data.routeTotal = tonumber(step) or 1, tonumber(total) or 1
            end
            local w, h = view:Paint((L.Get("floating")), data, UIParent:GetWidth() - 44)
            local pad = Store.Get("trackerPadding")
            view:ClearAllPoints()
            view:SetPoint("TOPLEFT", pad, -pad)
            local look = Store.Get("trackerCustomLook") and T.Look
            custom:SetShown(look and true or false)
            if look then
                look.Apply(custom)
                if R.FrameLook then R.FrameLook.Frame(custom, look, Store.Get("trackerFrameScale")) end
            end
            L.Backdrop(face, look and 0 or Store.Get("trackerOpacity") / 100)
            return math.max(24, w + 2 * pad), math.max(24, h + 2 * pad), v.scale / 100
        end
    end)
    U.Register({
        id = "twichui.dungeonTracker", name = "Dungeon tracker", category = "Adventure", icon = "workspaceAdventure", page = "adventureTracker",
        -- its saved place is in the tracker's own (scaled) units
        position = function()
            if Store.Get("trackerX") and Store.Get("trackerY") then
                local x, y = T.Position()
                return x * Scale(), y * Scale()
            end
            -- never moved: 96 below the top of the screen, at the tracker's own scale
            local _, sh = ScreenSize()
            local _, h = U.Get("twichui.dungeonTracker").size({ scale = U.Round(Scale() * 100) })
            return 0, sh / 2 - 96 * Scale() - h / 2
        end,
        setPosition = function(x, y, v) local s = v and v.scale / 100 or Scale() T.SetPosition(U.Round(x / s), U.Round(y / s)) end,
        default = function()
            local _, sh = ScreenSize()
            local _, h = U.Get("twichui.dungeonTracker").size({ scale = U.Round(Scale() * 100) })
            return 0, sh / 2 - 96 * Scale() - h / 2
        end,
        size = Measured(Preview, function(v) return 260 * v.scale / 100, 220 * v.scale / 100 end),
        preview = Preview,
        fields = { { key = "scale", label = "Scale %", kind = "number", min = 60, max = 160, step = 5, default = 86,
            get = function() return U.Round(Scale() * 100) end, set = function(value) Store.Set("trackerScale", value / 100) end } },
    })
end

---------------------------------------------------------------------------
-- Navigation arrow (on its own; with "Arrow attached" it sits in the navigation frame and has no place of its own)
---------------------------------------------------------------------------
if R.NavArrow and R.NavPrefs then
    local NP, NA = R.NavPrefs, R.NavArrow
    -- the saved offsets are scaled by the interface scale when the arrow is placed (nav/Arrow.lua PlaceOwn)
    local function Ui() local s = UIParent:GetScale() return s and s > 0 and s or 1 end
    local function Size(v) return 46 * v.arrowScale / 100, 56 * v.arrowScale / 100 end
    U.Register({
        id = "twichui.navigationArrow", name = "Navigation arrow", category = "Adventure", icon = "navigation", page = "navigation",
        enabled = function() return R:Enabled("navigation") and NP.Get("arrow") and not NP.Get("arrowAttached") end,
        position = function()
            local p = NP.Get("arrowPosition")
            if p then return p.x * Ui(), p.y * Ui() end
            return 0, 220
        end,
        setPosition = function(x, y) NP.Set("arrowPosition", { x = U.Round(x / Ui()), y = U.Round(y / Ui()) }) end,
        default = function() return 0, 220 end,
        size = Size,
        owner = Owned(function() return R.NavUnlock end),
        note = function()
            if NP.Get("arrowAttached") then return "The arrow is attached to the navigation frame, so this place is not in use." end
        end,
        fields = { { key = "arrowScale", label = "Scale %", kind = "number", min = NP.LIMITS.arrowScale[1],
            max = NP.LIMITS.arrowScale[2], step = 5, default = NP.DEFAULTS.arrowScale,
            get = function() return NP.Get("arrowScale") end, set = function(v) NP.Set("arrowScale", v) end } },
        preview = Sampler(function(holder)
            local arrow, draw = NA.Sample(holder)
            arrow:ClearAllPoints()
            arrow:SetPoint("CENTER", holder, "CENTER")
            return function(v)
                draw()
                return 46, 56, v.arrowScale / 100
            end
        end),
    })
end

---------------------------------------------------------------------------
-- Auraweave: target and player bars. Saved as offsets from the frame they are attached to, or from the screen's
-- centre when placed by hand; moving one here places it by hand.
---------------------------------------------------------------------------
local AW = R.AuraweaveConfig
local function Auraweave(id, name, P, key, on)
    if not (AW and P and P.Sample) then return end
    local function Name(part) return key(part) end
    local function Keys3() return Keys(Name("width"), Name("scale"), Name("grow")) end
    local function Field(part, label, step)
        local k = Name(part)
        return { key = k, label = label, kind = "number", min = AW.LIMITS[k][1], max = AW.LIMITS[k][2], step = step,
            default = AW.DEFAULTS[k], get = function() return AW.Get(k) end, set = function(v) AW.Set(k, v) end }
    end
    local function Drawn(v) return WithDraft(AW, v, Keys3(), P.Footprint) end
    local function Size(v)
        local w, h = Drawn(v)
        local s = v[Name("scale")] / 100
        return w * s, h * s
    end
    -- the screen offsets of the bars' centre for a resolved anchor
    local function Center(x, y, scale, grow, h)
        local r = P.Resolve()
        local bx, by = 0, 0
        if not r.manual then
            local f = r.frame
            local fx, fy = f:GetCenter()
            local edge = grow == "up" and f:GetTop() or f:GetBottom()
            local ux, uy = UIParent:GetCenter()
            local ratio = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
            if fx and fy and edge and ux then bx, by = fx * ratio - ux, edge * ratio - uy end
        end
        local s = scale / 100
        return bx + x * s, by + y * s + (grow == "up" and h / 2 or -h / 2)
    end
    U.Register({
        id = id, name = name, category = "Combat", icon = "auraweave", page = "auraweave",
        enabled = on,
        position = function()
            local v = { [Name("width")] = AW.Get(Name("width")), [Name("scale")] = AW.Get(Name("scale")), [Name("grow")] = AW.Get(Name("grow")) }
            local _, h = Size(v)
            return Center(AW.Get(Name("x")), AW.Get(Name("y")), v[Name("scale")], v[Name("grow")], h)
        end,
        setPosition = function(cx, cy, v, old)
            -- only its size changed: an attached set of bars stays attached
            if old and v.x == old.x and v.y == old.y and not P.Resolve().manual then return end
            local _, h = Size(v)
            local s = v[Name("scale")] / 100
            local x = U.Round(cx / s)
            local y = U.Round((cy + (v[Name("grow")] == "up" and -h / 2 or h / 2)) / s)
            AW.BeginEdit()
            AW.Set(Name("anchor"), "manual") AW.Set(Name("x"), x) AW.Set(Name("y"), y)
            AW.EndEdit()
        end,
        default = function() return 0, 6 end,
        size = Size,
        owner = function()
            if not AW.CanEdit() then return { position = "a newer TwichUI", locked = true, note = "This Auraweave profile is read-only." } end
            local r = P.Resolve()
            return { position = "TwichUI", locked = false, note = not r.manual
                and ("Attached to the " .. (r.label == "ellesmere" and "EllesmereUI" or "Blizzard") .. " unit frame. Moving it here places it on its own.") or nil }
        end,
        fields = { Field("width", "Width", 5), Field("scale", "Scale %", 5),
            { key = Name("grow"), label = "Bars grow", kind = "choice", options = { { "up", "Up" }, { "down", "Down" } },
                default = AW.DEFAULTS[Name("grow")], get = function() return AW.Get(Name("grow")) end,
                set = function(v) AW.Set(Name("grow"), v) end } },
        preview = Sampler(function(holder)
            local draw = P.Sample(holder)
            return function(v)
                local w, h = WithDraft(AW, v, Keys3(), draw)
                return w, h, v[Name("scale")] / 100
            end
        end),
    })
end
Auraweave("twichui.auraweaveTarget", "Auraweave target", R.AuraweavePosition, function(part) return part end, On("auraweave"))
Auraweave("twichui.auraweavePlayer", "Auraweave player", R.AuraweavePlayerPosition,
    function(part) return "player" .. part:sub(1, 1):upper() .. part:sub(2) end,
    function() return R:Enabled("auraweave") and AW.Get("playerEnabled") == true end)

---------------------------------------------------------------------------
-- Where each element really is, and its live frames
---------------------------------------------------------------------------
-- A frame's centre as an offset from the screen's centre, in screen units.
local function Placed(unlock)
    return function()
        local u = unlock()
        if u and u.Drives and u.Drives() and u.Offset then return u.Offset() end
    end
end
local LIVE = {
    ["twichui.foodDrink"] = Placed(function() return R.FoodDrink.Unlock end),
    ["twichui.campingBar"] = Placed(function() return R.Camping.Unlock end),
    ["twichui.sleepingBagBar"] = Placed(function() return R.CampingRest.Unlock end),
    ["twichui.returnTheFavor"] = Placed(function() return R.BuffBackUnlock end),
}

local function Named(...)
    local names = { ... }
    return function()
        local out = {}
        for _, name in ipairs(names) do out[#out + 1] = _G[name] end
        return out
    end
end
-- the frames hidden while their sample stands in their place
local FRAMES = {
    ["twichui.markerBar"] = Named("TwichUIMarkerBarNear", "TwichUIMarkerBarFixed"),
    ["twichui.foodDrink"] = function() return { R.FoodDrink.Frame() } end,
    ["twichui.campingBar"] = function() return { R.Camping.Frame and R.Camping.Frame() } end,
    ["twichui.sleepingBagBar"] = Named("TwichUICampingRest"),
    ["twichui.returnTheFavor"] = function() return { R.BuffBackList and R.BuffBackList.Frame() } end,
    ["twichui.lootRolls"] = Named("TwichUILootCards"),
    ["twichui.timeflow"] = Named("TwichUITimeflow"),
    ["twichui.healerWatch"] = function() return { R.HealerDisplay and R.HealerDisplay.Frame() } end,
    ["twichui.echoesTracker"] = function() return { R.EchoesDisplay and R.EchoesDisplay.Frame() } end,
    ["twichui.classBars.main"] = function() return { (R.ClassBars.Frames and R.ClassBars.Frames()) } end,
    ["twichui.classBars.aux"] = function()
        if not R.ClassBars.Frames then return {} end
        local _, aux = R.ClassBars.Frames()
        return { aux }
    end,
    ["twichui.cozyBagButton"] = Named("TwichUICozyBagButton"),
    ["twichui.dungeonTracker"] = Named("TwichUIAdventureTracker"),
    ["twichui.navigationArrow"] = Named("TwichUINavigationArrow"),
    ["twichui.auraweaveTarget"] = function() return { R.AuraweavePosition.Frame() } end,
    ["twichui.auraweavePlayer"] = function() return { R.AuraweavePlayerPosition.Frame() } end,
}

-- An element's x, y in the editor are its box's centre. offset(v) says how far that is from the point its feature
-- saves; another addon's placement, where there is one, is read from that addon's anchor.
for _, spec in ipairs(U.Elements()) do
    spec.frames = FRAMES[spec.id]
    local offset, live = spec.offset, LIVE[spec.id]
    if offset or live then
        local position, set, default = spec.position, spec.setPosition, spec.default
        local function Shift(v)
            if offset then return offset(v) end
            return 0, 0
        end
        local function Current(fallback)
            local v = {}
            for _, f in ipairs(spec.fields) do
                if fallback then v[f.key] = f.default else v[f.key] = f.get() end
            end
            return v
        end
        spec.position = function()
            local x, y
            if live then x, y = live() end
            if not x then x, y = position() end
            local dx, dy = Shift(Current())
            return x + dx, y + dy
        end
        spec.default = function()
            local x, y = default()
            local dx, dy = Shift(Current(true))
            return x + dx, y + dy
        end
        spec.setPosition = function(x, y, v, old)
            local dx, dy = Shift(v or Current())
            set(x - dx, y - dy, v, old)
        end
    end
end
