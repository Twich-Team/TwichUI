-- Design canvases for the combat workspaces on the shared editor (docs/v2.5-canvas-adapters.md). Each adapter draws
-- with the feature's own renderer on an isolated surface: no secure frames, no live units, no saved sample state.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents

local builders = {}
S.CombatBuilders = builders   -- a feature with its own file adds its adapter here

-- A workspace tab's canvas. w is the workspace that hosts it.
function S.CombatDesign(name, w)
    return function(pane, height)
        pane.allowInactiveConfig = w.allowInactiveConfig
        builders[name](pane, height - 48, w)
        pane:HookScript("OnShow", function() C_Timer.After(0, function() if pane:IsVisible() then w:Refresh() end end) end)
        -- capture poses: a selected part, and the finished design with no editing marks
        local function Open() return w:SelectCombatTab("appearance") end
        w.review.design = function(key)
            Open()
            if key == "whole" then return pane.review.selectWhole() end
            return pane.review.selectPart(key)
        end
        if pane.review.barDesigner then
            w.review.barDesigner = function(id, part)
                Open()
                return pane.review.barDesigner(id, part)
            end
        end
        -- "SCENE:part": a sample situation first, then a selected part
        w.review.designScene = function(key)
            local scene, part = tostring(key):match("^(%w+):(.+)$")
            Open()
            if not (scene and pane.setScene) then return false end
            pane.setScene(scene)
            w:Refresh()
            return pane.review.selectPart(part)
        end
        w.review.designClean = function()
            Open()
            if pane.review.clean then return pane.review.clean() end
            return pane.review.canvas() or true
        end
    end
end

-- A region drawn by a renderer, as a selectable part measured from the composition's top left.
local function Add(parts, host, region, key, object, title, level, factor)
    if not (region and region:IsShown()) then return end
    local left, top, x, y = host:GetLeft(), host:GetTop(), region:GetLeft(), region:GetTop()
    local width, height = region:GetWidth(), region:GetHeight()
    if not (left and top and x and y) or width < 1 or height < 1 then return end
    factor = factor or 1
    parts[#parts + 1] = { key = key, object = object, title = title, level = level,
        x = (x - left) * factor, y = (top - y) * factor, w = width * factor, h = height * factor }
end

local function Scenes(list, first)
    local scene = first or list[1][1]
    return { list = list, get = function() return scene end, set = function(key) scene = key end }, function() return scene end
end

local function Starts(id, prefix) return id:sub(1, #prefix) == prefix end

---------------------------------------------------------------------------
-- Return the Favor: the list's own sample rows
---------------------------------------------------------------------------
function builders.buffBack(pane, height)
    local BB, L = R.BuffBack, R.BuffBackList
    local scenes, Scene = Scenes({ { "full", "Just buffed" }, { "one", "One name" }, { "none", "Nothing to give back" },
        { "faded", "Time ran out in combat" } })
    local names = { icon = "Buff icon", name = "Player names", spell = "Buff name", back = "Return spell" }
    S.VisualEditor(pane, {
        page = "buffBack", name = "Return the Favor", whole = "Whole list", height = height, single = true,
        partNote = "These settings apply to every name in the list.",
        margins = { 60, 60 }, scenarios = scenes,
        include = function(row)
            local id = row.id
            return Starts(id, "buffBackRow") or id == "buffBackGrowth" or id == "buffBackWidth" or id == "buffBackSpacing" or id == "buffBackRowHeight"
                or id == "buffBackIconSize" or id == "buffBackScale" or id == "buffBackOpacity" or id == "buffBackFont"
                or id == "buffBackTextSize" or id == "buffBackOutline" or id == "buffBackClassColor"
                or id == "buffBackNameColor" or id == "buffBackShowSpellName" or id == "buffBackTextColor"
                or id == "buffBackShowReturn" or id == "buffBackUnlockMode" or id == "buffBack:sample"
                or id == "buffBack:position" or id == "buffBack:return-the-favor-settings"
        end,
        classify = function(row)
            local id = row.id
            if Starts(id, "buffBackRowBg") then return "background" end
            if Starts(id, "buffBackRowBorder") then return "border" end
            if id == "buffBackIconSize" then return "icon" end
            if id == "buffBackFont" or id == "buffBackTextSize" or id == "buffBackOutline" or id == "buffBackClassColor"
                or id == "buffBackNameColor" then return "name" end
            if id == "buffBackShowSpellName" or id == "buffBackTextColor" then return "spell" end
            if id == "buffBackShowReturn" then return "back" end
            return "whole"
        end,
        objectName = function(key) return names[key] or (key == "background" and "Row background") or (key == "border" and "Row border") or nil end,
        quick = { whole = { { "buffBackWidth", "Width" }, { "buffBackScale", "Scale" } } },
        render = function(box)
            local sample = L.CreateDesignSample(box)
            return {
                scale = function() return BB.Get("scale") / 100 end,
                update = function()
                    local width, tall = sample.Draw(Scene())
                    local parts = {}
                    for i, row in ipairs(sample.rows) do
                        if row:IsShown() then
                            for _, key in ipairs({ "icon", "name", "spell", "back" }) do
                                Add(parts, sample.frame, row.skin[key], key .. ":" .. i, key, names[key], 13)
                            end
                        end
                    end
                    return width, tall, parts
                end,
            }
        end,
    })
end

---------------------------------------------------------------------------
-- Class resources: the production bars with sample values
---------------------------------------------------------------------------
function builders.classBars(pane, height, w)
    local CB, Resources, FX = R.ClassBars, R.ClassBarResources, R.ClassBarEffects
    local own = Resources.Plain(select(2, UnitClass("player")))
    local ownPower = Resources.Plain(select(2, UnitPowerType("player"))) or "MANA"
    local list = { { "partial", "Partly filled" }, { "full", "Full" }, { "low", "Low" }, { "empty", "Empty" },
        { "effects", "Effects" } }
    -- another class is only shown when asked for
    local others = { ROGUE = { "ENERGY", "Sample class: Rogue" }, DRUID = { "ENERGY", "Sample class: Druid" },
        WARRIOR = { "RAGE", "Sample class: Warrior" }, MAGE = { "MANA", "Sample class: Mage" } }
    -- the class is its own choice, so changing it keeps the fill state
    local classes = { { value = "own", label = "Your class" } }
    for _, class in ipairs({ "ROGUE", "DRUID", "WARRIOR", "MAGE" }) do
        if class ~= own then classes[#classes + 1] = { value = class, label = others[class][2] } end
    end
    local scenes, Scene = Scenes(list)
    local sampled = "own"
    local classPicker = C.Dropdown(pane.ctx, pane, 210, classes, sampled, function(value) sampled = value; w:Refresh() end)
    S.Components.Place(classPicker, pane, 286, 4)
    pane.setScene = function(key)
        if others[key] then sampled = key; classPicker:SetValue(key) else scenes.set(key) end
    end
    local names = { primary = "Main resource", secondary = "Combo points", tertiary = "Druid mana", text = "Bar text" }
    local FILL = { classBarsTexture = true, classBarsFillStyle = true, classBarsColorSource = true, classBarsColor = true,
        classBarsColor2 = true, classBarsGradientDir = true, classBarsShade = true, classBarsSmoothing = true }
    local TEXT = { classBarsFont = true, classBarsFontSize = true, classBarsFontOutline = true, classBarsTextColor = true,
        classBarsTextPlace = true }
    local function Slot(id)
        for _, slot in ipairs({ "primary", "secondary", "tertiary" }) do
            if Starts(id, "classBars" .. slot:sub(1, 1):upper() .. slot:sub(2)) then return slot end
        end
    end
    -- The look and layout are registered on two pages; the editor reads one list of rows.
    local rows = {}
    for _, key in ipairs({ "classBarsLayout", "classBarsLook" }) do
        for _, row in ipairs(K.pages[key] and K.pages[key].rows or {}) do rows[#rows + 1] = row end
    end
    local bars
    local function Stop()
        for _, bar in pairs(bars or {}) do FX.Stop(bar); bar:Clear(); bar.sampleKey = nil end
    end
    K.pages.classBarsDesign = { rows = rows }   -- only while the editor collects them
    S.VisualEditor(pane, {
        page = "classBarsDesign", name = "Resource bars", whole = "All bars", height = height, single = true,
        margins = { math.max(80, pane.width - 312 - 380), 80 }, scenarios = scenes,   -- enlarged about 160%, not 250%
        include = function(row)
            local id = row.id
            local slot = Slot(id)
            if slot then
                for _, mine in ipairs(CB.SlotsFor(own)) do if mine == slot then return true end end
                return false
            end
            return FILL[id] or TEXT[id] or Starts(id, "classBarsLookBg") or Starts(id, "classBarsLookBorder")
                or id == "classBarsScale" or id == "classBarsOpacity" or id == "classBarsGap" or id == "classBarsPlacement"
                or id == "classBarsSegmentGap" or id == "classBarsLayout:layout" or id == "classBarsLook:fill-and-text"
                or id == "classBarsLook:background-and-border-2"
        end,
        classify = function(row)
            local id = row.id
            if Starts(id, "classBarsLookBg") then return "background" end
            if Starts(id, "classBarsLookBorder") then return "border" end
            if TEXT[id] then return "text" end
            if id == "classBarsSegmentGap" then return "secondary" end
            return Slot(id) or "whole"
        end,
        tool = function(row) if FILL[row.id] then return "fill" end end,
        objectName = function(key) return names[key] end,
        render = function(box)
            local group = CreateFrame("Frame", nil, box)
            group:SetPoint("TOPLEFT")
            bars = {}
            for _, slot in ipairs({ "primary", "secondary", "tertiary" }) do bars[slot] = R.ClassBarFrame.New(group, slot) end
            return {
                scale = function() return CB.Get("scale") / 100 end,
                update = function()
                    local scene = Scene()
                    local other = others[sampled]
                    local class = other and sampled or own
                    local shown, order = {}, CB.SlotsFor(class)
                    local placement, gap = CB.Get("placement"), CB.Get("gap")
                    local level, points = 70, 3
                    if scene == "full" or scene == "effects" then level, points = 100, Resources.COMBO_CAP
                    elseif scene == "low" then level, points = 18, 1
                    elseif scene == "empty" then level, points = 0, 0 end
                    local width, total, drawn = 1, 0, {}
                    for i = 1, #order do
                        local slot = order[placement == "above" and (#order + 1 - i) or i]
                        local bar = bars[slot]
                        local key = slot == "secondary" and "COMBO_POINTS" or slot == "tertiary" and "MANA"
                            or other and other[1] or ownPower
                        local kind = slot == "secondary" and "segmented" or "continuous"
                        local maximum, current = 100, level
                        if kind == "segmented" then maximum, current = Resources.COMBO_CAP, points end
                        local view = { key = key, token = key, kind = kind, max = maximum, cur = current, ok = true }
                        if bar.sampleKey ~= class .. key then
                            bar:Clear(); FX.Reset(bar); bar.sampleKey = class .. key
                        end
                        bar:Configure(CB.Style(slot, view, class))
                        bar:SetState(current, maximum, true)
                        if CB.Get(slot .. "On") then
                            shown[slot] = true
                            if total > 0 then total = total + (placement == "separate" and slot == "secondary" and 18 or gap) end
                            bar.frame:ClearAllPoints()
                            bar.frame:SetPoint("TOP", group, "TOP", 0, -total)
                            bar.frame:Show()
                            width, total = math.max(width, bar.frame:GetWidth()), total + bar.frame:GetHeight()
                            drawn[#drawn + 1] = { slot, bar, view }
                        end
                    end
                    for slot, bar in pairs(bars) do
                        if not shown[slot] then bar.frame:Hide(); FX.Stop(bar) end
                    end
                    total = math.max(1, total)
                    group:SetSize(width, total)
                    group:SetAlpha(CB.Get("opacity") / 100)
                    local parts = {}
                    for _, entry in ipairs(drawn) do
                        local slot, bar = entry[1], entry[2]
                        if box:IsVisible() then
                            FX.Update(bar, entry[3], { class = class }, true)
                            if scene == "effects" then FX.Test(bar, entry[3], { class = class }) end
                        end
                        Add(parts, group, bar.frame, slot, slot, names[slot])
                        local text = bar.text
                        if bar.textHolder:IsShown() and (text:GetText() or "") ~= "" then
                            Add(parts, group, text, "text:" .. slot, "text", names.text, 13)
                        end
                    end
                    return width, total, parts
                end,
            }
        end,
        onHide = Stop,
    })
    K.pages.classBarsDesign = nil
end

---------------------------------------------------------------------------
-- Action bar glows: the real glow drawing on sample action buttons. Which reminder is being styled is the sample
-- situation; each spell's own look stays in Spells and looks.
---------------------------------------------------------------------------
function builders.barGlows(pane, height, w)
    local BG, D, Cat = R.BarGlows, R.BarGlowDraw, R.BarGlowCatalog
    -- the category's look, or one spell's own
    local function Entries(kind)
        local out = { { value = "", label = "Category defaults" } }
        for _, data in ipairs(kind ~= "off" and R.BarGlowsSpellsPage.EntriesOf(kind) or {}) do
            if data.key then out[#out + 1] = { value = data.key, label = data.label, data = data } end
        end
        return out
    end
    local list = {}
    for _, kind in ipairs(Cat.LIST_ORDER) do list[#list + 1] = { kind, Cat.TYPE_INFO[kind].label } end
    list[#list + 1] = { "off", "Not glowing" }
    local scene = BG.sampleKind or list[1][1]
    BG.sampleKind = scene
    local owner, button = "settingsCenterGlowDesign", nil
    local function Release() if button then D.Release(owner, button) end end
    S.VisualEditor(pane, {
        page = "barGlows", name = "Action bar glow", whole = "Action bar", height = height - 56,   -- under the General and Spells selector
        single = true,
        margins = { 100, 100 },
        scenarios = { list = list, get = function() return scene end, set = function(key)
            scene = key
            BG.sampleKey = nil
            if key ~= "off" then BG.sampleKind = key end
        end },
        include = function(row) return Starts(row.id, "barGlowsStyle") end,
        classify = function() return "whole" end,
        quick = { whole = { { "barGlowsStyle_size", "Size" }, { "barGlowsStyle_opacity", "Strength" } } },
        render = function(box)
            local group = CreateFrame("Frame", nil, box)
            group:SetPoint("TOPLEFT")
            local size, gap, buttons = 45, 6, {}
            local icons = { 135932, 135987, 136048, 135995, 135940 }
            group:SetSize(#icons * (size + gap) - gap, size)
            for i, icon in ipairs(icons) do
                local f = CreateFrame("Frame", nil, group)
                if D.Sample then D.Sample(f) end
                f:SetSize(size, size)
                f:SetPoint("TOPLEFT", (i - 1) * (size + gap), 0)
                local art = f:CreateTexture(nil, "BACKGROUND")
                art:SetPoint("TOPLEFT", 2, -2); art:SetPoint("BOTTOMRIGHT", -2, 2)
                art:SetTexture(icon); art:SetTexCoord(0.07, 0.93, 0.07, 0.93)
                if f.CreateMaskTexture and art.AddMaskTexture then   -- the rounded corners the game's buttons have
                    local mask = f:CreateMaskTexture()
                    mask:SetAtlas("UI-HUD-ActionBar-IconFrame-Mask", true)
                    mask:SetPoint("CENTER", art)
                    art:AddMaskTexture(mask)
                end
                local edge = f:CreateTexture(nil, "OVERLAY")
                edge:SetPoint("TOPLEFT"); edge:SetSize(size + 1, size)
                edge:SetAtlas("UI-HUD-ActionBar-IconFrame")   -- the game's own button frame
                buttons[i] = f
            end
            button = buttons[3]
            local icon3 = select(1, buttons[3]:GetRegions())
            local spellPicker = C.Dropdown(pane.ctx, pane, 210, function() return Entries(scene) end, BG.sampleKey or "", function(value)
                BG.sampleKey = value ~= "" and value or nil
                w:Refresh()
            end, { maxRows = 10 })
            S.Components.Place(spellPicker, pane, 286, 4)
            local test
            if C.HighlightTestButton then
                test = C.HighlightTestButton(pane.ctx, pane, 154, function()
                    for _, entry in ipairs(Entries(scene)) do
                        if entry.value == BG.sampleKey and S.HighlightGlowTarget then
                            return BG.Style(scene, BG.sampleKey), S.HighlightGlowTarget(entry.data)
                        end
                    end
                    return BG.Style(scene)
                end)
                S.Components.Place(test, pane, 506, 4)
            end
            return {
                scale = function() return 1 end,
                update = function()
                    if scene ~= "off" then scene = BG.sampleKind end
                    if test then test:SetEnabled(scene ~= "off" and not S.reviewPrivacy and not InCombatLockdown()) end
                    spellPicker:SetValue(BG.sampleKey or ""); spellPicker:Refresh()
                    local texture = icons[3]
                    for _, entry in ipairs(Entries(scene)) do
                        if entry.value == BG.sampleKey and entry.data then
                            local data = entry.data
                            local spell = data.spell or (data.entry and data.entry.spells and data.entry.spells[1])
                            texture = spell and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell) or texture
                        end
                    end
                    icon3:SetTexture(texture)
                    if box:IsVisible() and scene ~= "off" then D.Request(owner, button, BG.Style(scene, BG.sampleKey)) else Release() end
                    local parts = {}
                    Add(parts, group, button, "glow", "whole", "Glowing button")
                    -- the outline sits just outside the button
                    local part, pad = parts[1], 2   -- the button, not the glow's reach: neighbours stay clear
                    if part then part.x, part.y, part.w, part.h = part.x - pad, part.y - pad, part.w + pad * 2, part.h + pad * 2 end
                    return group:GetWidth(), size, parts
                end,
            }
        end,
        onHide = Release,
    })
    pane:HookScript("OnHide", Release)
end

--- A sample target frame and nameplate with the live decoration's parts, on a 186 x 100 group.
--- Returns samples (bar, record, width, height) and Set(fraction).
function S.ExecuteSample(group)
    local U, D = S.Components, R.ExecuteRangeDisplay
    -- tinted like the unit frame sample: a colour texture comes out lighter in the client
    local function Flat(texture, r, g, b, a)
        texture:SetTexture([[Interface\Buttons\WHITE8X8]]); texture:SetVertexColor(r, g, b, a)
    end
    -- the decoration goes on a frame over the whole health bar, whatever the fill shows
    local function Health(fill, x, y, width, tall)
        local bar = CreateFrame("Frame", nil, fill:GetParent())
        bar:SetSize(width, tall)
        bar:SetPoint("TOPLEFT", group, "TOPLEFT", x, -y)
        bar:SetFrameLevel(fill:GetParent():GetFrameLevel())   -- under the frame's words
        return { bar = bar, fill = fill, width = width, height = tall, record = D.CreateDecoration(bar) }
    end
    -- the portrait previews' target frame: portrait on the right, health beside it
    local frame = U.UnitFrameSample(group, "RIGHT")
    frame:SetPoint("TOPLEFT")
    frame.portrait:ClearAllPoints(); frame.portrait:SetPoint("RIGHT", frame, "RIGHT", 4, 0)
    local rim = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
    rim:SetPoint("TOPLEFT", frame.portrait, -2, 2); rim:SetPoint("BOTTOMRIGHT", frame.portrait, 2, -2)
    Flat(rim, 0.55, 0.43, 0.2, 1)
    local well = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
    well:SetAllPoints(frame.portrait); Flat(well, 0.04, 0.04, 0.05, 1)
    frame:Set("Archmage Arugal", "", 1, 1, 1, 0.16, 0.32, 0.75)
    U.EnemyPortraitTexture(frame.portrait, "boss")
    -- the frame's words follow its health texture, so that one stays full width and unseen
    frame.health:SetAlpha(0)
    local under = frame:CreateTexture(nil, "ARTWORK", nil, -1)
    under:SetPoint("TOPLEFT", 1, -1); under:SetSize(181 - 52 - 2, 41)
    Flat(under, 0.16, 0.05, 0.04, 1)
    local health = frame:CreateTexture(nil, "ARTWORK")
    health:SetPoint("TOPLEFT", 1, -1); health:SetHeight(41)
    Flat(health, 0.72, 0.14, 0.11, 1)
    local target = Health(health, 1, 1, 181 - 52 - 2, 41)
    -- a nameplate carries the enemy's name, as the game draws it
    local plateName = group:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
    plateName:SetPoint("BOTTOM", group, "TOPLEFT", 90, -82); plateName:SetText("Shadowfang Worg")
    local holder = CreateFrame("Frame", nil, group)
    holder:SetSize(140, 12); holder:SetPoint("TOPLEFT", 20, -86)
    local edge = holder:CreateTexture(nil, "BACKGROUND", nil, -1)
    edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1)
    Flat(edge, 0, 0, 0, 1)
    local back = holder:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(); Flat(back, 0.16, 0.05, 0.04, 1)
    local fill = holder:CreateTexture(nil, "BORDER")
    fill:SetPoint("TOPLEFT"); fill:SetHeight(12)
    Flat(fill, 0.72, 0.14, 0.11, 1)
    -- the same lit top edge and shaded foot as the unit frame sample
    for _, line in ipairs({ { "TOP", 1, 1, 0.16 }, { "BOTTOM", 0, 3.6, 0.22 } }) do
        local shade = holder:CreateTexture(nil, "ARTWORK")
        Flat(shade, line[2], line[2], line[2], line[4]); shade:SetHeight(math.max(1, line[3]))
        shade:SetPoint(line[1] .. "LEFT"); shade:SetPoint(line[1] .. "RIGHT")
    end
    local plate = Health(fill, 20, 86, 140, 12)
    local samples = { target, plate }
    return { samples = samples, Set = function(fraction)
        frame.level:SetText(("%d%%"):format(math.floor(fraction * 100 + 0.5)))
        for _, sample in ipairs(samples) do sample.fill:SetWidth(math.max(0.01, sample.width * fraction)) end
    end }
end

---------------------------------------------------------------------------
-- Execute range: the live decoration on a sample target frame and nameplate
---------------------------------------------------------------------------
function builders.executeRange(pane, height)
    local D, E = R.ExecuteRangeDisplay, R.ExecuteRange
    local ctx = pane.ctx
    local scenes, Scene = Scenes({ { "within", "Within execute range" }, { "approaching", "Approaching" }, { "above", "Healthy" } })
    local FILL = { executeRangeColor = true, executeRangeOpacity = true, executeRangeTexture = true }
    S.VisualEditor(pane, {
        page = "executeRange", name = "Execute Range", whole = "Enemy frames", height = height, single = true,
        margins = { 80, 80 }, scenarios = scenes,
        include = function(row)
            return FILL[row.id] or row.id == "executeRangeThreshold" or row.id == "executeRangeAppearance"
                or row.id == "executeRange:execute-range-settings"
        end,
        classify = function(row) return FILL[row.id] and "fill" or "whole" end,
        objectName = function(key) return key == "fill" and "Fill" or nil end,
        quick = { whole = { { "executeRangeThreshold", "Threshold" } } },
        render = function(box)
            local group = CreateFrame("Frame", nil, box)
            group:SetPoint("TOPLEFT")
            group:SetSize(186, 100)
            local sample = S.ExecuteSample(group)
            return {
                scale = function() return 1 end,
                update = function()
                    local t = E.Get("threshold") / 100
                    local scene = Scene()
                    local fraction = scene == "within" and t / 2 or scene == "approaching" and math.min(1, t + 0.08)
                        or math.min(1, math.max(t + 0.3, 0.85))
                    sample.Set(fraction)
                    local parts = {}
                    for i, sample in ipairs(sample.samples) do
                        D.Preview(sample.record, sample.width, sample.height, fraction)
                        Add(parts, group, sample.bar, "bar:" .. i, "whole", i == 1 and "Target health" or "Nameplate health")
                        if sample.record.fill:GetAlpha() > 0 then
                            Add(parts, group, sample.record.fill, "fill:" .. i, "fill", i == 1 and "Target fill" or "Nameplate fill", 13)
                        end
                    end
                    return 186, 100, parts
                end,
            }
        end,
    })
end

---------------------------------------------------------------------------
-- Echoes of Faith: the portrait with the Dawnweaver ornament and the plain native displays. The
-- sample is shared with the workspace's side preview.
---------------------------------------------------------------------------
S.EchoesScenes = {
    { key = "full", label = "Five charges", charges = 5 },
    { key = "partial", label = "Three charges", charges = 3 },
    { key = "last", label = "Last charge", charges = 1 },
    { key = "expiring", label = "About to expire", charges = 2, left = 4 },
    { key = "idle", label = "Ready to cast" },
    { key = "hidden", label = "Hidden auras", charges = 3, hidden = true },
    { key = "unknown", label = "Unknown" },
}

function S.EchoesView(scene)
    local M, Sim = R.EchoesModel, R.EchoesSim
    local model, now = M.New(), 100
    if scene.charges then
        local person, left = Sim.PEOPLE[1], scene.left or 25
        M.Cast(model, now - (30 - left), person)
        local aura = { guid = person.guid, name = person.name, unit = person.unit, charges = scene.charges, duration = 30, expiresAt = now + left }
        M.Observe(model, now, { readable = true, own = aura, ownCount = 1, others = 0 })
        M.Cooldown(model, now, { readable = true, start = now - 5, duration = 12, known = true })
        if scene.hidden then M.Observe(model, now, { readable = false }) end
    elseif scene.key == "idle" then
        M.Observe(model, now, { readable = true, ownCount = 0, others = 0 })
        M.Cooldown(model, now, { readable = true, start = 0, duration = 0, known = true })
    else
        M.Observe(model, now, { readable = false })
    end
    return M.View(model, now)
end

function builders.echoesOfFaith(pane, height)
    local D, cfg = R.EchoesDawn, R.EchoesConfig
    local list = {}
    for i, scene in ipairs(S.EchoesScenes) do list[i] = { scene.key, scene.label } end
    local scenes, Scene = Scenes(list, "partial")
    local ORNAMENT = { echoesTheme = true, echoesNativeDisplay = true, echoesSlotDisplay = true }
    local CHARGES = { echoesVfxAmbient = true, echoesVfxDust = true, echoesVfxBurst = true, echoesVfxFinal = true }
    local WHOLE = { echoesScale = true, echoesOpacity = true, echoesVfx = true, echoesVfxIntensity = true,
        echoesReducedMotion = true, echoesVfxCast = true, echoesVfxReady = true,
        ["echoesOfFaith:dawnweaver-preview"] = true, ["echoesOfFaith:holy-light-effects"] = true }
    local names = { ornament = "Portrait ornament", charges = "All charges" }
    S.VisualEditor(pane, {
        page = "echoesOfFaith", name = "Echoes of Faith", whole = "Whole display", height = height, single = true,
        margins = { 60, math.max(80, height - 300) }, scenarios = scenes,   -- the face stays near its own size
        include = function(row) return ORNAMENT[row.id] or CHARGES[row.id] or WHOLE[row.id] end,
        classify = function(row) return ORNAMENT[row.id] and "ornament" or CHARGES[row.id] and "charges" or "whole" end,
        objectName = function(key) return names[key] end,
        quick = { whole = { { "echoesScale", "Scale" }, { "echoesOpacity", "Opacity" } } },
        render = function(box)
            local group = CreateFrame("Frame", nil, box)
            group:SetPoint("TOPLEFT")
            local sample = S.EchoesSample(group)
            return {
                scale = function() return 1 end,
                update = function()
                    local scene
                    for _, entry in ipairs(S.EchoesScenes) do if entry.key == Scene() then scene = entry end end
                    local c, view = cfg.Snapshot(), S.EchoesView(scene)
                    local dawn = c.theme == "dawnweaver"
                    local native = c.slotDisplay or c.nativeDisplay
                    local charges
                    if dawn or native then charges = scene.charges or (scene.key == "idle" and 0 or nil) end
                    local size = math.floor(R.EchoesDawn.G.canvas * 64 / R.EchoesDawn.G.reg.size + 0.5)   -- a real portrait
                    sample.Draw(c, dawn, native, charges, size, false, scene.left)
                    sample.frame:ClearAllPoints(); sample.frame:SetPoint("TOPLEFT", group, "TOPLEFT", 0, 0)
                    local _, _, _, px = sample.portrait:GetPoint(1)
                    local left = dawn and (px or 0) or size / 2 - 24 - 32
                    local width, tall = math.max(size, left + sample.right), size
                    group:SetSize(width, tall)
                    local parts = {}
                    Add(parts, group, sample.portrait, "portrait", "ornament", "Portrait")
                    for i, entry in ipairs(sample.gems) do Add(parts, group, entry.gem, "gem:" .. i, "charges", "Charges", 13)
                        local part = parts[#parts]
                        if part and part.key == "gem:" .. i then   -- a ring of space, so the outline shows around the gem
                            part.x, part.y, part.w, part.h = part.x - 3, part.y - 3, part.w + 6, part.h + 6
                        end
                    end
                    if sample.holder:IsShown() then
                        Add(parts, group, sample.holder.icon, "icon", "ornament", "Aura icon", 13, sample.holder:GetScale())
                    end
                    return width, tall, parts
                end,
            }
        end,
    })
end

-- Divine Messenger: the sprite on a sample party, drawn by the live art on an ordinary frame. Picking another holder
-- (or Play) moves it from frame to frame, as the game does when the prayer jumps.
function builders.echoesMessenger(pane, height)
    local cfg, A = R.EchoesConfig, R.EchoesMessengerArt
    local scenes, Scene = Scenes({ { "1", "On party member 1" }, { "2", "On party member 2" },
        { "3", "On party member 3" }, { "4", "On party member 4" } })
    local art
    local LOOK = { echoesMessengerPlacement = true, echoesMessengerSide = true, echoesMessengerPoint = true,
        echoesMessengerSize = true, echoesMessengerX = true, echoesMessengerY = true, echoesMessengerIntensity = true,
        echoesMessengerAmbient = true, echoesMessengerArrival = true, echoesMessengerCount = true,
        echoesMessengerReducedMotion = true, ["echoesOfFaith:sprite-position"] = true }
    S.VisualEditor(pane, {
        page = "echoesOfFaith", name = "Party frames", whole = "Where it shows", height = height, single = true,
        margins = { 40, 40 }, scenarios = scenes,
        include = function(row) return Starts(row.id, "echoesMessenger") or Starts(row.id, "echoesOfFaith:sprite") end,
        classify = function(row) return LOOK[row.id] and "sprite" or "whole" end,
        objectName = function(key) if key == "sprite" then return "Sprite" end end,
        quick = { sprite = { { "echoesMessengerSize", "Size" }, { "echoesMessengerIntensity", "Glow" } } },
        onHide = function() if art then A.Suspend(art) end end,
        render = function(box)
            local group = CreateFrame("Frame", nil, box)
            group:SetPoint("TOPLEFT")
            local frames = {}
            local classes = { "WARRIOR", "MAGE", "ROGUE", "HUNTER" }   -- sample classes; the fourth is the pet
            for i = 1, 4 do
                local unit = S.Components.UnitFrameSample(group, "LEFT")
                local person = R.EchoesSim.PEOPLE[i]
                local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classes[i]]
                if coords then
                    unit.portrait:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
                    unit.portrait:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
                else
                    unit.portrait:SetAlpha(0)
                end
                unit:Set(person and (person.name:gsub(" %(pet%)$", "")) or ("Member " .. i), "", 0.18, 0.55, 0.2, 0.16, 0.32, 0.75)
                frames[i] = unit
            end
            local host = CreateFrame("Frame", nil, group)
            local button = CreateFrame("Frame", nil, host)
            button:SetPoint("CENTER")
            art = A.Build(button, { preview = true, config = cfg.Snapshot() })
            local count, shown
            if art then
                count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
                R.EchoesNative.Font(count, "gameplayValue")
                count:SetPoint("BOTTOM", button, "BOTTOM", 0, -2)
            end
            return {
                scale = function() return 1 end,
                update = function()
                    local c, holder = cfg.Snapshot(), tonumber(Scene()) or 1
                    local pad, gap = 72, 14
                    local width, tall = frames[1]:GetWidth(), frames[1]:GetHeight()
                    for i, unit in ipairs(frames) do
                        unit:ClearAllPoints()
                        unit:SetPoint("TOPLEFT", group, "TOPLEFT", pad, -(pad + (i - 1) * (tall + gap)))
                    end
                    local w, h = width + pad * 2, pad * 2 + 4 * tall + 3 * gap
                    group:SetSize(w, h)
                    local point, relative, x, y = cfg.MessengerAnchor(c)
                    host:SetSize(c.messengerSize, c.messengerSize)
                    host:ClearAllPoints(); host:SetPoint(point, frames[holder], relative, x, y)
                    host:SetFrameLevel(frames[holder]:GetFrameLevel() + 20)
                    if art then
                        A.Apply(art, c)
                        count:SetText(c.messengerCount and "3" or "")
                        if shown ~= holder then A.PreviewArrival(art) end
                        shown = holder
                    end
                    local parts = {}
                    Add(parts, group, host, "sprite", "sprite", "Sprite", 13)
                    return w, h, parts
                end,
            }
        end,
    })
end

-- Portrait, ornament, charge gems and the plain native displays, built by the same code as the live ones.
function S.EchoesSample(parent)
    local D = R.EchoesDawn
    local group = CreateFrame("Frame", nil, parent)
    group:SetSize(200, 200)
    local portrait = group:CreateTexture(nil, "BACKGROUND", nil, 3)
    local border = group:CreateTexture(nil, "ARTWORK"); border:SetAllPoints()
    local unknown = group:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); R.EchoesNative.Font(unknown, "gameplayName"); unknown:SetText("?")
    local gems = {}
    for i = 1, 5 do
        local gem = group:CreateTexture(nil, "OVERLAY")
        local radiance = group:CreateTexture(nil, "OVERLAY", nil, 1)
        local halo = group:CreateTexture(nil, "OVERLAY", nil, 2)
        radiance:SetBlendMode("ADD"); halo:SetBlendMode("ADD")
        gems[i] = { gem = gem, radiance = radiance, halo = halo }
    end
    -- the player frame the portrait sits in, so the display reads at gameplay scale; the ornament draws over it
    local unit = S.Components.UnitFrameSample(parent, "LEFT")
    unit.portrait:SetAlpha(0)
    unit:SetFrameLevel(parent:GetFrameLevel() + 1)
    unit:Set(UnitName("player") or "You", "", 0.18, 0.55, 0.2, 0.16, 0.32, 0.75)
    group:SetFrameLevel(unit:GetFrameLevel() + 3)
    local holder = R.EchoesNative.Create(group)
    local marks = {}
    for i = 1, 5 do
        local mark = CreateFrame("Frame", nil, holder)
        mark:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", (i - 1) * 14, -16)
        local bar = R.EchoesSlots.NewPip(mark); bar:SetMinMaxValues(i - 1, i)
        marks[i] = { frame = mark, bar = bar }
    end
    local sample = { frame = group, portrait = portrait, gems = gems, holder = holder, unit = unit }
    -- charges nil: the game has not said. size: the ornament's box. fit: fill it, rather than the real portrait size.
    function sample.Draw(c, dawn, native, charges, size, fit, left)
        local lit, g = charges or 0, D.G
        S.Components.PlayerPortraitTexture(portrait)   -- the square inside the game's round portrait
        group:SetSize(size, size)
        local s = size / g.canvas
        local psize = g.reg.size * s
        portrait:ClearAllPoints()
        border:SetShown(dawn); unknown:SetShown(dawn and charges == nil)
        if dawn then
            portrait:SetSize(psize, psize)
            portrait:SetPoint("TOPLEFT", group, "TOPLEFT", g.reg.x * s, -g.reg.y * s)
            border:SetTexture(D.Path("border", size * D.Ppu(group)))
            unknown:ClearAllPoints(); unknown:SetPoint("CENTER", portrait, "CENTER")
        else
            psize = fit and 88 or psize
            portrait:SetSize(psize, psize); portrait:SetPoint("CENTER", group, "CENTER", -24, 8)
        end
        for i, entry in ipairs(gems) do
            local pt, gemSize = g.pips[i], g.gem * s
            local on = dawn and i <= lit
            entry.gem:SetSize(gemSize, gemSize); entry.gem:ClearAllPoints(); entry.gem:SetPoint("CENTER", group, "TOPLEFT", pt[1] * s, -pt[2] * s)
            entry.gem:SetTexture(D.Path("gem", gemSize * D.Ppu(group)))
            entry.gem:SetShown(on)
            for key, part in pairs({ radiance = entry.radiance, halo = entry.halo }) do
                local ps = g[key] * s
                part:SetSize(ps, ps); part:ClearAllPoints(); part:SetPoint("CENTER", entry.gem, "CENTER")
                part:SetTexture(D.Path(key, ps * D.Ppu(group)))
                part:SetAlpha(c.vfxIntensity / 100 * (key == "radiance" and .22 or .125))
                part:SetShown(c.vfx and c.vfxIntensity > 0 and c.vfxAmbient and on)
            end
        end
        -- the frame follows the portrait at any size; a filled ornament preview has no room for it
        local scale = psize / S.Components.UNIT_PORTRAIT
        unit:SetShown(not (fit and dawn))
        unit:SetScale(scale); unit:ClearAllPoints()
        unit:SetPoint("TOPLEFT", portrait, "TOPLEFT", 0, 0)
        sample.right = 181 * scale   -- from the portrait's left edge
        local beside = not dawn and native and ((charges or 0) > 0 or (c.nativeDisplay and not c.slotDisplay and charges == nil))
        holder:SetShown(beside and true or false)
        if beside then
            holder:SetScale(c.scale / 100 * (fit and psize / 64 or 1)); holder:SetAlpha(c.opacity / 100)
            holder:ClearAllPoints(); holder:SetPoint("LEFT", portrait, "RIGHT", 6, 0)
            holder.icon:SetTexture(R.EchoesSpell.Icon())
            holder.icon:SetDesaturated(charges == nil); holder.icon:SetAlpha(charges == nil and .5 or 1)
            if charges then holder.cd:SetCooldown(GetTime() - (30 - (left or 25)), 30) else holder.cd:Clear() end
            holder.count:SetText(charges and tostring(charges) or "")
            holder.note:SetText(charges == nil and "?" or (R.EchoesSim.PEOPLE[1].name or ""))
        end
        for i, mark in ipairs(marks) do
            mark.frame:SetShown(beside and c.slotDisplay == true)
            mark.bar:SetValue(lit)
        end
    end
    return sample
end
