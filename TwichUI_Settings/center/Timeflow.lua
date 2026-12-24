-- Timeflow's workspace. Every preview is the live renderer on made-up cooldowns (timeflow/Sample.lua): no game
-- cooldown is read and nothing about a sample is saved.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local NAMES = { dock = "Ready dock", now = "NOW marker", rail = "Rail and lanes", icon = "Ability icons", ticks = "Time marks" }

local function Still()
    local motion = R.SettingsWidgets and R.SettingsWidgets.Motion
    return R.TimeflowConfig.Get("reducedMotion") or (motion and motion.Enabled and not motion.Enabled()) or false
end

-- which ability the Abilities tab has open, shared with the panel beside it
local state = {}

local function Borrow()
    local K2 = R.TimeflowCatalog
    if not K2 then return nil end
    local list = K2.Build(false)
    local out = {}
    for _, e in ipairs(list) do if e.tracked and e.icon then out[#out + 1] = e end end
    return #out > 0 and out or nil
end

-- a sample on its own surface; draw(width) restyles and returns its size
local function Stage(parent, overrides)
    local holder = CreateFrame("Frame", nil, parent)
    local view = R.TimeflowView.New(holder)
    view.frame:SetPoint("TOPLEFT")
    local sample = R.TimeflowSample.New(view, Borrow())
    local stage = { holder = holder, view = view, sample = sample, playing = true, scenario = "several" }
    function stage.draw(width, extra)
        local o = {}
        for k, v in pairs(overrides or {}) do o[k] = v end
        for k, v in pairs(extra or {}) do o[k] = v end
        if width then o.width = width end
        view:SetStyle(R.Timeflow.Style(o))
        sample:Load(stage.scenario)
        -- the dock can sit outside the rail: the holder includes it, so nothing is cut off
        local over = view:Overhang()
        stage.left = view.g.mirrored and 0 or over
        view.frame:ClearAllPoints()
        view.frame:SetPoint("TOPLEFT", stage.left, 0)
        holder:SetSize(view.g.width + over, view.g.height)
        return view.g.width + over, view.g.height
    end
    holder:SetScript("OnUpdate", function(_, elapsed)
        if stage.playing and not S.reviewPrivacy and not Still() and view.g then
            sample:Advance(math.min(elapsed, 0.1))
        end
    end)
    return stage
end

-- what a word processor would keep in its toolbar; the rest is Timeflow's own and stays beside the canvas
local TOOL = {
    font = "text", fontSize = "text", textColor = "text", textOutline = "text", textShadow = "text", textShadowColor = "text", nowText = "text", nowSize = "text",
    theme = "fill", background = "fill", nowColor = "fill", iconOpacity = "fill", railOpacity = "fill",
    iconBorder = "border",
    nowOutline = "text", nowShadow = "text", tickOutline = "text", tickShadow = "text",
    dockOutline = "text", dockShadow = "text", laneOutline = "text", laneShadow = "text",
    ticks = "text", tickText = "text", tickFont = "text", tickSize = "text", tickColor = "text", tickOpacity = "fill",
    width = "layout", iconSize = "layout", laneHeight = "layout", frameScale = "layout", iconGap = "layout",
}

---------------------------------------------------------------------------
-- Design canvas
---------------------------------------------------------------------------
function S.CombatBuilders.timeflow(pane, height)
    local Page = R.TimeflowSettings
    local scene = "several"
    local stage, sync
    local LOOP = 30
    S.VisualEditor(pane, {
        page = "timeflow", name = "Timeline", whole = "Whole display", height = height - 44, single = true,
        margins = { 70, 60 }, maxFit = 2.5,
        include = function(row) return Page.objects[row.id] ~= nil end,
        headings = function(row) return Page.headings[row.id] end,
        tool = function(row) return TOOL[Page.keys[row.id]] or false end,
        keepTools = true, toolTitles = { fill = "Color and opacity", layout = "Size and spacing" },
        classify = function(row) return Page.objects[row.id] end,
        objectName = function(key) return NAMES[key] end,
        surfaceNote = "Select a part of the preview to edit it.",
        scenarios = { list = R.TimeflowSample.SCENARIOS, get = function() return scene end,
            set = function(key) scene = key end, noPlay = true },
        render = function(box)
            stage = Stage(box)
            stage.holder:SetPoint("TOPLEFT")
            return {
                scale = function() return R.TimeflowConfig.Get("frameScale") / 100 end,
                update = function()
                    stage.scenario = scene
                    local w, h = stage.draw()
                    if sync then sync() end
                    local parts = stage.view:Parts()
                    for _, part in ipairs(parts) do part.x = part.x + stage.left end
                    return w, h, parts
                end,
            }
        end,
    })
    -- playback: pause, restart and scrub the made-up 30 second loop
    local bar = CreateFrame("Frame", nil, pane)
    U.Place(bar, pane, 0, height + 32, pane.width - 312, 30)
    local play, slider, clock
    local syncing = false
    play = U.Button(bar, "Pause", 0, 0, 76, function()
        stage.playing = not stage.playing
        play:SetLabel(stage.playing and "Pause" or "Play")
    end, "secondary", 28)
    U.Button(bar, "Reset", 82, 0, 76, function() stage.sample:Seek(0); sync() end, "secondary", 28)
    clock = U.Text(bar, "0:00 / 0:30", "caption", 168, 7, 74)
    slider = R.DesignComponents.Slider(pane.ctx, bar, math.max(120, pane.width - 312 - 252), 0, LOOP, 1, 0, function(value)
        if syncing or not stage then return end
        stage.playing = false
        play:SetLabel("Play")
        stage.sample:Seek(value)
        sync()
    end)
    slider:SetPoint("LEFT", bar, "LEFT", 246, 0)
    function sync()
        local at = math.floor((stage.sample.time or 0) % LOOP)
        syncing = true; slider:SetValue(at); syncing = false
        clock:SetText(("0:%02d / 0:%02d"):format(at, LOOP))
    end
    bar:SetScript("OnUpdate", function() if stage and stage.playing and stage.view.g then sync() end end)
end

---------------------------------------------------------------------------
-- Beside the tabs: the sample, or the chosen ability on the Abilities tab
---------------------------------------------------------------------------
local function Choices(list)
    local out = {}
    for i, entry in ipairs(list) do out[i] = { value = entry[1], label = entry[2] } end
    return out
end

local function Detail(parent, width, w)
    local Config, E = R.TimeflowConfig, U.RuleEditor
    local panel = CreateFrame("Frame", nil, parent)
    U.Place(panel, parent, 0, -34, width, 462)
    local icon = U.Place(C.Icon(w.ctx, panel, 48, 134400), panel, 0, 4)
    local name = U.Text(panel, "", "sectionTitle", 60, 16, width - 60)
    local function Change(field, value)
        local e = state.ability
        if S.reviewPrivacy or not e then return end
        Config.SetRule(e.name, field, value)
        S.Refresh()
    end
    U.Text(panel, "Lane", "body", 0, 76, 100)
    local laneChoices = Choices(Config.LANES)
    local lane = U.Place(C.Dropdown(w.ctx, panel, width - 120, laneChoices, "core",
        function(v) Change("lane", v) end), panel, 120, 70)
    U.Text(panel, "When ready", "body", 0, 116, 110)
    local ready = U.Place(C.Dropdown(w.ctx, panel, width - 120, Choices(Config.BEHAVIORS), "pulse",
        function(v) Change("ready", v) end), panel, 120, 110)
    U.Text(panel, "Countdown text", "body", 0, 158, 200)
    local countdown = E.Switch(panel, w.ctx, function(v) Change("countdown", v) end,
        { on = "Countdown shown", off = "No countdown", text = "Countdown text for this ability." })
    U.Place(countdown, panel, width - E.SWITCH_W, 154)
    -- this ability's countdown text; "Same as others" clears it
    local function Own(label, y, choices, field, stored)
        U.Text(panel, label, "body", 0, y + 6, 110)
        return U.Place(C.Dropdown(w.ctx, panel, width - 120, choices, "same", function(v)
            Change(field, stored(v))
        end), panel, 120, y)
    end
    local outline = Own("Text outline", 186, { { value = "same", label = "Same as others" }, { value = "none", label = "None" },
        { value = "outline", label = "Outline" }, { value = "thick", label = "Thick outline" } }, "outline",
        function(v) if v ~= "same" then return v end end)
    local shadow = Own("Text shadow", 226, { { value = "same", label = "Same as others" }, { value = "on", label = "Shadow" },
        { value = "off", label = "No shadow" } }, "shadow", function(v) if v ~= "same" then return v == "on" end end)
    U.Text(panel, "Preview", "caption", 0, 306, width)
    local surface = U.Panel(panel, 0, 322, width, 100, "worked_iron")
    local holder = CreateFrame("Frame", nil, surface)
    local view = R.TimeflowView.New(holder)
    view.frame:SetPoint("TOPLEFT")
    holder:SetPoint("CENTER")
    local sounds = E.Switch(panel, w.ctx, function(v) Change("sound", v) end,
        { on = "Plays a sound when ready", off = "Silent", text = "A sound when this ability is ready." })
    U.Text(panel, "Ready sound", "body", 0, 270, 200)
    U.Place(sounds, panel, width - E.SWITCH_W, 266)
    local sample, style
    local function Show()
        local e = state.ability
        if not e then return end
        style = R.Timeflow.Style({ width = 300, background = 0, dockSide = "above", nowPosition = 16, history = 40,
            ticks = false })
        view:SetStyle(style)
        sample = R.TimeflowSample.New(view, { e })
        view:Clear()
        sample.entries, sample.time, sample.scenario = {}, 0, "several"
        local made = sample:Entry(1, { 6, 30 })
        made.lane, made.ready, made.countdown = e.lane, e.ready, e.countdown
        made.outline, made.shadow = e.outline, e.shadow
        sample.entries[1] = made
        view:Ride(made)
        holder:SetSize(view.g.width, view.g.height)
        holder:SetScale(math.min(1, (width - 16) / view.g.width, 86 / view.g.height))
    end
    holder:SetScript("OnUpdate", function(_, elapsed)
        if sample and not S.reviewPrivacy and not Still() then sample:Advance(math.min(elapsed, 0.1)) end
    end)
    U.Button(panel, "Preview completion", 0, 430, width, function()
        if not sample or not sample.entries[1] then return end
        Show()
        local e = sample.entries[1]
        e.preview, e.state, e.rest = 0, "idle", 4
        view:Idle(e)
        view:Complete(e)
    end)
    function panel:Show_(e)
        icon:SetIcon(e.icon or 134400)
        name:SetText(e.name)
        for i, entry in ipairs(Config.LANES) do laneChoices[i].label = Config.LaneName(entry[1]) end
        lane:SetValue(e.lane)
        ready:SetValue(e.ready)
        countdown:SetValue(e.countdown)
        sounds:SetValue(e.sound and true or false)
        outline:SetValue(e.outline or "same")
        shadow:SetValue(e.shadow == nil and "same" or e.shadow and "on" or "off")
        for _, control in ipairs({ lane, ready, countdown, outline, shadow, sounds }) do
            if control.SetEnabled then control:SetEnabled(Config.CanEdit()) end
        end
        Show()
    end
    return panel
end

local function Preview(parent, width, height, w)
    local sampleArea = CreateFrame("Frame", nil, parent)
    U.Place(sampleArea, parent, 0, 0, width, height)
    U.Section(sampleArea, "Timeline sample", 0, -34, width)
    local note = U.Text(sampleArea, "Sample cooldowns. Not your live timers.", "caption", 0, 0, width)
    local panel = U.Panel(sampleArea, 0, 28, width, math.min(230, height - 40), "worked_iron")
    local stage = Stage(panel, { background = 0, dockSide = "above" })
    stage.holder:SetPoint("CENTER")
    local detail
    local function Which()
        local e = state.open and state.ability
        if e then detail = detail or Detail(parent, width, w) end
        sampleArea:SetShown(not e)
        if detail then
            detail:SetShown(e and true or false)
            if e then detail:Show_(e) end
        end
    end
    state.show = Which
    U.OnRefresh(parent, function()
        local ww, hh = stage.draw(math.max(220, width - 36))
        stage.sample:Seek(1.2)
        stage.holder:SetScale(math.min(1, (width - 24) / ww, (panel:GetHeight() - 24) / hh))
        note:SetText(R:Enabled("timeflow") and "Sample cooldowns. Not your live timers."
            or "Timeflow is off: this is how it will look.")
        Which()
    end)
end

local PRESET_NOTES = { minimal = "A thin rail and small icons.", precision = "Countdowns, marks and a ready dock.",
    command = "Core, Defensive and Utility lanes." }

local function Presets(parent, width, w)
    local Config = R.TimeflowConfig
    U.Section(parent, "Presets", 0, 0, width)
    local y = 30
    for _, choice in ipairs(Config.CHOICES.preset) do
        local id = choice[1]
        local tall = id == "command" and 184 or 136
        local tile = U.Tile(parent, 0, y, width, tall, choice[2], PRESET_NOTES[id], nil, function()
            if not S.reviewPrivacy and Config.CanEdit() then Config.ApplyPreset(id); S.Refresh() end
        end, function() return Config.Get("preset") == id end)
        if id == "minimal" then w.focus.timeflowPreset = tile end
        local overrides = { preset = id, dock = false, fontSize = 10, nowPosition = 14, history = 40 }
        for key, value in pairs(Config.PRESETS[id]) do
            if overrides[key] == nil then overrides[key] = value end
        end
        local stage = Stage(tile, overrides)
        stage.playing = false
        stage.holder:SetPoint("BOTTOM", 0, 8)
        U.OnRefresh(parent, function()
            local ww, hh = stage.draw(math.min(width - 40, 460))
            stage.sample:Seek(0.5)
            stage.holder:SetScale(math.min(1, (width - 30) / ww, (tall - 64) / hh))
            tile:SetEnabled(Config.CanEdit())
        end)
        y = y + tall + 8
    end
    return y
end

---------------------------------------------------------------------------
-- Tracked abilities
---------------------------------------------------------------------------
local ROW = 40
local function Abilities(parent, width, w)
    local Config, Catalog, E = R.TimeflowConfig, R.TimeflowCatalog, U.RuleEditor
    local query, filter = "", "all"
    U.Section(parent, "Your abilities", 0, 0, width)
    local intro = U.Text(parent, "Choose what travels on the timeline, its lane, and what happens when it is ready.",
        "caption", 0, 28, width)
    local top = 30 + math.max(28, intro:GetStringHeight()) + 8
    local paint

    local search = C.Input(w.ctx, parent, math.floor(width * 0.55), "", function() end)
    U.Place(search, parent, 0, top)
    U.Hint(search, "Search abilities")
    search:SetScript("OnTextChanged", function(self, user)
        if user then query = (self:GetText() or ""):lower(); paint() end
    end)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    local filterWidth = width - math.floor(width * 0.55) - 8
    local pick = C.Dropdown(w.ctx, parent, filterWidth, { { value = "all", label = "All with a cooldown" },
        { value = "tracked", label = "Tracked" }, { value = "off", label = "Not tracked" }, { value = "removed", label = "Removed" } }, filter,
        function(value) filter = value; paint() end)
    U.Place(pick, parent, math.floor(width * 0.55) + 8, top)

    local add
    local said = U.Text(parent, "", "supporting", 0, top + 100, width)
    add = U.Place(C.EntitySelector(parent, { ctx = w.ctx, kinds = { "spell" }, width = math.min(width, 360),
        prompt = "Add a spell: drag or choose", onSelect = function(entity)
            if S.reviewPrivacy or not entity or not Config.CanEdit() then return end
            local name = Catalog.Add(entity.id)
            said:SetText(name and (name .. " is now tracked.") or "That spell could not be added.")
            add:SetValue(nil)
            S.Refresh()
        end }), parent, 0, top + 42)
    w.focus.timeflowAbilities = add
    local suggest = U.Button(parent, "Use suggested set", width - 190, top + 40, 170, function()
        if S.reviewPrivacy or not Config.CanEdit() then return end
        Catalog.Build(false)
        local n = Catalog.Suggest()
        said:SetText(n > 0 and ("%d of your class's cooldowns are now tracked and sorted into lanes."):format(n)
            or "None of the suggested cooldowns are in your spellbook yet.")
        S.Refresh()
    end, "secondary", 28)
    U.Place(suggest, parent, width - 190, top + 40, 190, 28)
    C.Tooltip(w.ctx, suggest, { title = "Tracks your class's usual cooldowns. Your own lanes and removals stay. English names only.",
        width = 260 })
    local items = U.Button(parent, "Add trinkets and potions", width - 190, top + 72, 190, function()
        if S.reviewPrivacy or not Config.CanEdit() then return end
        local found = Catalog.AddItems()
        said:SetText(#found > 0 and ("Added " .. table.concat(found, ", ") .. ".")
            or "No on-use trinket is equipped and no potion is in your bags.")
        S.Refresh()
    end, "secondary", 28)
    C.Tooltip(w.ctx, items, { title = "Your equipped on-use trinkets and the potions in your bags. No action bar needed.",
        width = 260 })

    local headTop = top + 124
    local laneW, readyW = 106, 134
    local nameW = math.max(70, width - 36 - laneW - readyW - E.SWITCH_W - 32 - 30)
    local xLane = 36 + nameW + 8
    local xReady = xLane + laneW + 8
    local xTrack = xReady + readyW + 8
    C.HeaderSurface(w.ctx, parent, headTop - 4, 22)
    for _, head in ipairs({ { "Ability", 0 }, { "Lane", xLane }, { "When ready", xReady }, { "Track", xTrack } }) do
        U.Text(parent, head[1], "tableHeader", head[2], headTop, 100)
    end
    local listTop = headTop + 20
    local empty = C.EmptyState(w.ctx, parent, {})
    U.Place(empty, parent, 0, listTop - 40)
    empty:SetWidth(width)

    local lanes, behaviors = {}, {}
    for i, lane in ipairs(Config.LANES) do lanes[i] = { value = lane[1], label = lane[2] } end
    for i, behavior in ipairs(Config.BEHAVIORS) do behaviors[i] = { value = behavior[1], label = behavior[2] } end

    -- lane names, under the list
    local namesTitle = U.Text(parent, "Lane names", "caption", 0, listTop, 120)
    local names = {}
    for i, lane in ipairs(Config.LANES) do
        local key = Config.LaneKey(lane[1])
        local box = C.Input(w.ctx, parent, 150, Config.Get(key), function() end)
        box:SetMaxLetters(16)
        box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        box:HookScript("OnEditFocusLost", function(self)
            if S.reviewPrivacy or not Config.CanEdit() then return end
            local text = (self:GetText() or ""):match("^%s*(.-)%s*$")
            if text == "" or not Config.Valid(key, text) then text = Config.DEFAULTS[key] end
            if text ~= Config.Get(key) then Config.Set(key, text); S.Refresh() end
        end)
        names[i] = box
    end
    local rows = {}
    local function Change(row, field, value)
        if S.reviewPrivacy or not row.entry then return end
        Config.SetRule(row.entry.name, field, value)
        S.Refresh()
    end
    local function SetRemoved(row, gone)
        local e = row.entry
        if S.reviewPrivacy or not e or not Config.CanEdit() then return end
        if gone and state.ability == e then state.ability = nil end
        Catalog.Remove(e.name, gone)
        said:SetText(gone and (e.name .. " was removed. Choose \"Removed\" above to put it back.")
            or (e.name .. " is back on the list."))
        S.Refresh()
    end
    local function Menu(row)
        local e = row.entry
        if not e then return {} end
        if e.removed then return { { label = "Put back on the list", action = function() SetRemoved(row, false) end } } end
        return {
            { label = e.tracked and "Stop tracking" or "Track", action = function() Change(row, "track", not e.tracked) end },
            { label = "Remove from the list", destructive = true, action = function() SetRemoved(row, true) end },
        }
    end
    local function Row(i)
        local row = {}
        local f = C.Frame(w.ctx, "Frame", parent)
        U.Place(f, parent, 0, listTop + (i - 1) * ROW, width, ROW - 4)
        row.frame = f
        -- choosing a row opens that ability beside the table
        row.state = C.RowState(w.ctx, f, { managed = true, variant = "category" })
        row.pick = CreateFrame("Button", nil, f)
        U.Place(row.pick, f, 0, 0, xLane - 4, ROW - 4)
        row.pick:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.pick:SetScript("OnEnter", function() row.state:SetHot(true) end)
        row.pick:SetScript("OnLeave", function() row.state:SetHot(false) end)
        row.pick:SetScript("OnClick", function(_, button)
            if button == "RightButton" then row.menu:OpenMenu(); return end
            state.ability = row.entry
            paint()
        end)
        row.icon = U.Place(C.Icon(w.ctx, f, 28, 134400), f, 0, 3)
        row.name = U.Text(f, "", "body", 36, 9, nameW)
        row.name:SetWordWrap(false)
        row.lane = U.Place(C.Dropdown(w.ctx, f, laneW, lanes, "core", function(v) Change(row, "lane", v) end), f, xLane, 2)
        row.ready = U.Place(C.Dropdown(w.ctx, f, readyW, behaviors, "pulse", function(v) Change(row, "ready", v) end), f, xReady, 2)
        row.track = E.Switch(f, w.ctx, function(v) Change(row, "track", v) end,
            { on = "On the timeline", off = "Not tracked", text = "Whether this ability appears on Timeflow." })
        U.Place(row.track, f, xTrack, 6)
        row.menu = C.ContextMenu(w.ctx, row.pick, 220, function() return Menu(row) end)
        row.drop = U.Place(C.CloseButton(w.ctx, f, function()
            if row.entry then SetRemoved(row, not row.entry.removed) end
        end, 24), f, width - 24, 6)
        C.Tooltip(w.ctx, row.drop, { title = "Remove from the list, or put it back", width = 230 })
        return row
    end

    function paint()
        local list = {}
        for _, e in ipairs(Catalog.Build(false)) do
            if (filter == "removed") == (e.removed == true) and (filter == "all" or filter == "removed" or (filter == "tracked") == e.tracked)
                and (query == "" or e.name:lower():find(query, 1, true)) then
                list[#list + 1] = e
            end
        end
        local shown = math.min(#list, 60)
        local chosen = state.ability and state.ability.name
        state.ability = nil
        for _, e in ipairs(list) do if e.name == chosen then state.ability = e end end
        state.ability = state.ability or list[1]
        for i = 1, shown do
            rows[i] = rows[i] or Row(i)
            local row, e = rows[i], list[i]
            row.entry = e
            row.icon:SetIcon(e.icon or 134400)
            row.name:SetText(e.name)
            row.lane:SetValue(e.lane)
            row.ready:SetValue(e.ready)
            row.state:SetSelected(state.ability == e)
            row.track:SetValue(e.tracked)
            row.track:SetShown(not e.removed)
            row.drop:SetLabel(e.removed and "+" or "×")
            row.drop:SetEnabled(Config.CanEdit())
            for _, control in ipairs({ row.lane, row.ready, row.track }) do
                if control.SetEnabled then control:SetEnabled(Config.CanEdit()) end
            end
            row.frame:Show()
        end
        for i = shown + 1, #rows do rows[i].frame:Hide(); rows[i].entry = nil end
        empty:SetShown(shown == 0)
        if shown == 0 then
            empty:SetContent(filter == "removed" and "Nothing removed" or "No abilities here",
                filter == "removed" and "Abilities you remove from the list wait here."
                or "Add a spell above, or choose another filter.")
        end
        local tracked = #Catalog.Tracked()
        if not said:GetText() or said:GetText() == "" or said:GetText():find("on the timeline") then
            said:SetText(("%d of %d abilities on the timeline."):format(tracked, Catalog.MAX))
        end
        local below = listTop + (shown > 0 and shown * ROW or 150) + 10
        U.Place(namesTitle, parent, 0, below)
        for i, lane in ipairs(Config.LANES) do
            local text = Config.LaneName(lane[1])
            lanes[i].label = text
            U.Place(names[i], parent, (i - 1) * 158, below + 20)
            if not names[i]:HasFocus() then names[i]:SetText(text) end
            names[i]:SetEnabled(Config.CanEdit())
        end
        for i = 1, shown do rows[i].lane:SetValue(list[i].lane) end
        parent:SetHeight(below + 60)
        if state.show then state.show() end
    end
    parent:HookScript("OnShow", function() state.open = true; paint() end)
    parent:HookScript("OnHide", function()
        state.open = false
        if state.show then state.show() end
    end)
    state.open = parent:IsVisible()
    U.OnRefresh(parent, paint)
    paint()
    return parent:GetHeight()
end

---------------------------------------------------------------------------
-- Simulation: the sample at a chosen moment, or playing
---------------------------------------------------------------------------
local function Simulation(parent, width, w)
    U.Section(parent, "Try it", 0, 0, width)
    local note = U.Text(parent, "Made-up cooldowns on the real renderer. This shows layout and motion, not how the game behaves in combat.",
        "caption", 0, 30, width)
    local top = 30 + math.max(30, note:GetStringHeight()) + 8
    local stage, restart
    local options = {}
    for i, s in ipairs(R.TimeflowSample.SCENARIOS) do options[i] = { value = s[1], label = s[2] } end
    local pick = C.Dropdown(w.ctx, parent, 210, options, "several", function(value) stage.scenario = value; restart() end)
    U.Place(pick, parent, 0, top)
    local play
    play = U.Button(parent, "Pause", 218, top, 90, function()
        stage.playing = not stage.playing
        play:SetLabel(stage.playing and "Pause" or "Play")
    end)
    U.Button(parent, "Restart", 316, top, 90, function() restart() end)

    local panel = U.Panel(parent, 0, top + 42, width, 200, "worked_iron")
    stage = Stage(panel)
    stage.holder:SetPoint("CENTER")
    function restart()
        local ww, hh = stage.draw(math.max(240, math.min(width - 90, R.TimeflowConfig.Get("width"))))
        stage.holder:SetScale(math.min(1.4, (width - 40) / ww, 176 / hh))
    end
    U.OnRefresh(parent, restart)
    w.review = w.review or {}
    w.review.timeflowScene = function(key)
        local scene, at = tostring(key):match("^(%a+):([%d%.]+)$")
        stage.scenario, stage.playing = scene or key, false
        pick:SetValue(stage.scenario)
        play:SetLabel("Play")
        restart()
        stage.sample:Seek(tonumber(at) or 0)
        return true
    end
    return top + 252
end

S.Register("timeflow", function(w)
    state = {}
    local Page = R.TimeflowSettings
    U.CombatWorkspace(w, {
        previewTitle = "", previewWidth = 340,
        preview = function(parent, width, height) return Preview(parent, width, height, w) end,
        tabs = {
            { key = "overview", label = "Overview", build = Presets, groups = {
                { title = "Display", rows = { Page.master, Page.statusRow } },
            } },
            { key = "abilities", label = "Abilities", build = Abilities, buildFirst = true, groups = {
                { title = "Automatic tracking", rows = Page.sections.abilities },
            } },
            { key = "appearance", label = "Design", canvas = S.CombatDesign("timeflow", w) },
            { key = "behavior", label = "Effects", groups = {
                { title = "Readiness effects", rows = Page.sections.effects },
                { title = "Sound", rows = Page.sections.sound },
            } },
            { key = "visibility", label = "Visibility & layout", groups = {
                { title = "When it shows", rows = Page.sections.visibility },
                { title = "Placement", rows = Page.sections.place },
            } },
            { key = "layout", label = "Simulation", build = Simulation },
        },
    })
end)
