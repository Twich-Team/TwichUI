-- Timeflow's workspace. Every preview is the live renderer on made-up cooldowns (timeflow/Sample.lua): no game
-- cooldown is read and nothing about a sample is saved.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local NAMES = { now = "NOW marker", rail = "Rail and lanes", icon = "Ability icons", ticks = "Time marks" }

local function Still()
    local motion = R.SettingsWidgets and R.SettingsWidgets.Motion
    return R.TimeflowConfig.Get("reducedMotion") or (motion and motion.Enabled and not motion.Enabled()) or false
end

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
        holder:SetSize(view.g.width, view.g.height)
        return view.g.width, view.g.height
    end
    holder:SetScript("OnUpdate", function(_, elapsed)
        if stage.playing and not S.reviewPrivacy and not Still() and view.g then
            sample:Advance(math.min(elapsed, 0.1))
        end
    end)
    return stage
end

---------------------------------------------------------------------------
-- Design canvas
---------------------------------------------------------------------------
function S.CombatBuilders.timeflow(pane, height)
    local Page = R.TimeflowSettings
    local scene = "several"
    local stage
    S.VisualEditor(pane, {
        page = "timeflow", name = "Timeline", whole = "Whole display", height = height, single = true,
        margins = { 70, 60 }, maxFit = 2.5,
        include = function(row) return Page.objects[row.id] ~= nil end,
        headings = function(row) return Page.headings[row.id] end,
        tool = function() return false end,
        classify = function(row) return Page.objects[row.id] end,
        objectName = function(key) return NAMES[key] end,
        surfaceNote = "Select a part of the preview to edit it.",
        scenarios = { list = R.TimeflowSample.SCENARIOS, get = function() return scene end,
            set = function(key) scene = key end },
        render = function(box)
            stage = Stage(box)
            stage.holder:SetPoint("TOPLEFT")
            return {
                scale = function() return R.TimeflowConfig.Get("frameScale") / 100 end,
                update = function()
                    stage.scenario = scene
                    local w, h = stage.draw()
                    return w, h, stage.view:Parts()
                end,
            }
        end,
    })
end

---------------------------------------------------------------------------
-- The sample beside the tabs
---------------------------------------------------------------------------
local function Preview(parent, width, height)
    local note = U.Text(parent, "Sample cooldowns. Not your live timers.", "caption", 0, 0, width)
    local panel = U.Panel(parent, 0, 28, width, math.min(230, height - 40), "worked_iron")
    local stage = Stage(panel, { background = 0, dockSide = "above" })
    stage.holder:SetPoint("CENTER")
    U.OnRefresh(parent, function()
        local w, h = stage.draw(math.max(220, width - 36))
        stage.sample:Seek(1.2)
        stage.holder:SetScale(math.min(1, (width - 24) / w, (panel:GetHeight() - 24) / h))
        note:SetText(R:Enabled("timeflow") and "Sample cooldowns. Not your live timers."
            or "Timeflow is off: this is how it will look.")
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
        { value = "tracked", label = "Tracked" }, { value = "off", label = "Not tracked" } }, filter,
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

    local headTop = top + 124
    local laneW, readyW = 106, 134
    local nameW = math.max(70, width - 36 - laneW - readyW - 2 * E.SWITCH_W - 40)
    local xLane = 36 + nameW + 8
    local xReady = xLane + laneW + 8
    local xTime = xReady + readyW + 8
    local xTrack = xTime + E.SWITCH_W + 8
    for _, head in ipairs({ { "Ability", 0 }, { "Lane", xLane }, { "When ready", xReady }, { "Time", xTime }, { "Track", xTrack } }) do
        U.Text(parent, head[1], "caption", head[2], headTop, 100)
    end
    local listTop = headTop + 20
    local empty = U.Text(parent, "", "body", 0, listTop + 6, width)

    local lanes, behaviors = {}, {}
    for i, lane in ipairs(Config.LANES) do lanes[i] = { value = lane[1], label = lane[2] } end
    for i, behavior in ipairs(Config.BEHAVIORS) do behaviors[i] = { value = behavior[1], label = behavior[2] } end

    local rows = {}
    local function Change(row, field, value)
        if S.reviewPrivacy or not row.entry then return end
        Config.SetRule(row.entry.name, field, value)
        S.Refresh()
    end
    local function Row(i)
        local row = {}
        local f = C.Frame(w.ctx, "Frame", parent)
        U.Place(f, parent, 0, listTop + (i - 1) * ROW, width, ROW - 4)
        row.frame = f
        row.icon = f:CreateTexture(nil, "ARTWORK")
        row.icon:SetTexCoord(.07, .93, .07, .93)
        U.Place(row.icon, f, 0, 3, 28, 28)
        row.name = U.Text(f, "", "body", 36, 9, nameW)
        row.name:SetWordWrap(false)
        row.lane = U.Place(C.Dropdown(w.ctx, f, laneW, lanes, "core", function(v) Change(row, "lane", v) end), f, xLane, 2)
        row.ready = U.Place(C.Dropdown(w.ctx, f, readyW, behaviors, "pulse", function(v) Change(row, "ready", v) end), f, xReady, 2)
        row.time = E.Switch(f, w.ctx, function(v) Change(row, "countdown", v) end,
            { on = "Countdown shown", off = "No countdown", text = "Countdown text for this ability." })
        U.Place(row.time, f, xTime, 6)
        row.track = E.Switch(f, w.ctx, function(v) Change(row, "track", v) end,
            { on = "On the timeline", off = "Not tracked", text = "Whether this ability appears on Timeflow." })
        U.Place(row.track, f, xTrack, 6)
        return row
    end

    function paint()
        local list = {}
        for _, e in ipairs(Catalog.Build(false)) do
            if (filter == "all" or (filter == "tracked") == e.tracked)
                and (query == "" or e.name:lower():find(query, 1, true)) then
                list[#list + 1] = e
            end
        end
        local shown = math.min(#list, 60)
        for i = 1, shown do
            rows[i] = rows[i] or Row(i)
            local row, e = rows[i], list[i]
            row.entry = e
            row.icon:SetTexture(e.icon or 134400)
            row.name:SetText(e.name)
            row.lane:SetValue(e.lane)
            row.ready:SetValue(e.ready)
            row.time:SetValue(e.countdown)
            row.track:SetValue(e.tracked)
            for _, control in ipairs({ row.lane, row.ready, row.time, row.track }) do
                if control.SetEnabled then control:SetEnabled(Config.CanEdit()) end
            end
            row.frame:Show()
        end
        for i = shown + 1, #rows do rows[i].frame:Hide(); rows[i].entry = nil end
        empty:SetText(shown > 0 and "" or "No abilities with a cooldown were found. Add one above, or learn more spells.")
        local tracked = #Catalog.Tracked()
        if not said:GetText() or said:GetText() == "" or said:GetText():find("on the timeline") then
            said:SetText(("%d of %d abilities on the timeline."):format(tracked, Catalog.MAX))
        end
        parent:SetHeight(listTop + math.max(1, shown) * ROW + 8)
    end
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
        play:SetText(stage.playing and "Pause" or "Play")
    end)
    U.Button(parent, "Restart", 316, top, 90, function() restart() end)

    local panel = U.Panel(parent, 0, top + 42, width, 200, "worked_iron")
    stage = Stage(panel)
    stage.holder:SetPoint("CENTER")
    function restart()
        local ww, hh = stage.draw(math.max(240, math.min(width - 90, R.TimeflowConfig.Get("width"))))
        stage.holder:SetScale(math.min(1.4, (width - 70) / ww, 176 / hh))
    end
    U.OnRefresh(parent, restart)
    w.review = w.review or {}
    w.review.timeflowScene = function(key)
        local scene, at = tostring(key):match("^(%a+):([%d%.]+)$")
        stage.scenario, stage.playing = scene or key, false
        pick:SetValue(stage.scenario)
        restart()
        stage.sample:Seek(tonumber(at) or 0)
        return true
    end
    return top + 252
end

S.Register("timeflow", function(w)
    local Page = R.TimeflowSettings
    U.CombatWorkspace(w, {
        previewTitle = "Timeline sample", previewWidth = 340, preview = Preview,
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
