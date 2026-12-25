-- Developer Lab: the Performance Observatory tab. It reads the recorder while it is on screen (every two seconds while
-- recording) and draws nothing otherwise. "Measured" figures are the client's or timed; "estimated" ones are marked.
local R = TwichUI
local DL = R.DevLab
local UI, W, O = DL.UI, DL.Window, DL.Observatory

local ROWS = 8
local view = {}
local ticker

local function Ms(v) if not v then return "not available" end return v >= 100 and ("%.0f ms"):format(v) or ("%.2f ms"):format(v) end
local function KB(v) if not v then return "not available" end return v >= 1024 and ("%.1f MB"):format(v / 1024) or ("%.0f KB"):format(v) end
local function Clock(s) s = math.floor(s or 0) return ("%d:%02d"):format(math.floor(s / 60), s % 60) end

-- the cards' content, from a snapshot: { { card title, head, rows = { { cells..., status } } } }
local function Sections(snap)
    local f = snap and snap.frames
    local frames = { head = { "Frame time", "Value", "Kind" }, rows = {} }
    local function Row(list, a, b, c, status) list.rows[#list.rows + 1] = { a, b, c, status = status } end
    Row(frames, "Frames per second, now", GetFramerate and ("%.0f"):format(GetFramerate()) or "not available", "client")
    Row(frames, "Average over the session", f and ("%.1f fps"):format(f.avgFps) or "no recording", "measured")
    Row(frames, "Typical frame (p50)", f and Ms(f.p50) or "-", "estimated, within 19%")
    Row(frames, "95th and 99th percentile", f and (Ms(f.p95) .. "  ·  " .. Ms(f.p99)) or "-", "estimated, within 19%")
    Row(frames, "1% low", f and ("%.0f fps"):format(f.low1) or "-", "estimated: slowest 1% of frames")
    Row(frames, "Worst frame", f and Ms(f.max) or "-", "measured")
    Row(frames, "Long frames (50 ms or more)", snap and tostring(snap.spikes or 0) or "-", "measured", snap and (snap.spikes or 0) > 0 and "warn" or nil)

    local modules = { head = { "Module", "Own time", "Per second", "Calls", "Worst call", "Costliest operation" }, rows = {} }
    for i, m in ipairs(snap and snap.modules or {}) do
        if i > ROWS then break end
        modules.rows[i] = { m.name, Ms(m.self), Ms(m.self / math.max(1, snap.seconds)), tostring(m.calls), Ms(m.max), tostring(m.top or "") }
    end
    if not modules.rows[1] then
        modules.rows[1] = { snap and snap.mode == "passive" and "Passive mode times no operations." or "Nothing timed yet." }
    end

    local resources = { head = { "Resources", "Value", "Kind" }, rows = {} }
    local m, first = snap and snap.memory, snap and snap.memoryStart
    Row(resources, "TwichUI core memory", m and KB(m.core) or "-", "sampled")
    Row(resources, "Whole-UI Lua heap", m and KB(m.heap) or "-", "sampled")
    Row(resources, "Heap change since start", m and first and m.heap and first.heap and KB(m.heap - first.heap) or "-", "sampled")
    local P, metric = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    for _, entry in ipairs({ { "!!!TwichUI", "core" }, { "TwichUI_DeveloperLab", "Developer Lab" }, { "TwichUI_Diagnostics", "Diagnostics" } }) do
        local value = "not available"
        if P and metric and P.GetAddOnMetric then
            local ok, v = pcall(P.GetAddOnMetric, entry[1], metric.RecentAverageTime)
            if ok and type(v) == "number" and not (issecretvalue and issecretvalue(v)) then value = Ms(v) end
        end
        Row(resources, "Client CPU per frame, " .. entry[2], value, "client profiler")
    end

    local errors = { head = { "Errors and blocked actions", "Times" }, rows = {} }
    for i, e in ipairs(snap and snap.errors or {}) do
        if i > ROWS then break end
        errors.rows[i] = { ("%s: %s"):format(tostring(e.kind), tostring(e.text)), tostring(e.n), status = "bad" }
    end
    if not errors.rows[1] then errors.rows[1] = { "None from TwichUI.", "", status = snap and "ok" or "unknown" } end
    if snap and (snap.blocked or 0) > 0 then
        errors.rows[#errors.rows + 1] = { "Blocked actions blamed on other addons", tostring(snap.blocked), status = "warn" }
    end

    local marks = { head = { "Bookmark", "At", "Context", "Note" }, rows = {} }
    local session = O.Live() or O.DB().sessions[#O.DB().sessions]
    local list = session and session.bookmarks or {}
    for i = math.max(1, #list - ROWS + 1), #list do
        local b = list[i]
        marks.rows[#marks.rows + 1] = { "#" .. b.id, Clock(b.t), (b.combat and "combat, " or "") .. tostring(b.context.instance or "?"), b.note or "" }
    end
    if not marks.rows[1] then marks.rows[1] = { "None yet.", "", "", "/tui dev obs mark <what you saw>" } end

    local timeline = { head = { "At", "Kind", "Detail" }, rows = {} }
    local events = session and session.timeline or {}
    for i = math.max(1, #events - ROWS + 1), #events do
        local e = events[i]
        timeline.rows[#timeline.rows + 1] = { Clock(e.t), e.cat .. ": " .. e.kind, e.detail or "" }
    end
    if not timeline.rows[1] then timeline.rows[1] = { "", "No events yet.", "" } end
    return { frames = frames, modules = modules, resources = resources, errors = errors, marks = marks, timeline = timeline }
end

local TITLES = { frames = "Frames", modules = "Where TwichUI's time goes (nested work counted once)", resources = "Memory and client CPU",
    errors = "Errors", marks = "Bookmarks", timeline = "Session timeline (latest)" }
local ORDER = { "frames", "modules", "resources", "errors", "marks", "timeline" }

local function Plaintext(sections, snap)
    local out = { snap and ("%s (%s, %s)"):format(snap.name, snap.mode, Clock(snap.seconds)) or "No recording." }
    for _, key in ipairs(ORDER) do
        out[#out + 1] = "\n" .. TITLES[key]
        for _, row in ipairs(sections[key].rows) do out[#out + 1] = "  " .. table.concat(row, " | ") end
    end
    return table.concat(out, "\n")
end

local function Series(tl, field)
    local points = {}
    for i = 1, tl and tl.n or 0 do
        local v = tl[field] and tl[field][i]
        if v then points[#points + 1] = { tl.t[i], v } end
    end
    return points
end

local function Draw()
    if not view.page then return end
    local snap = O.Snapshot()
    local state = O.State()
    local mode = O.Mode(view.mode)
    view.start:SetLabel(state == "stopped" and "Start" or "Stop")
    view.pause:SetLabel(state == "paused" and "Resume" or "Pause")
    local key = O.DB().settings.markKey
    view.status:SetText(state == "stopped"
        and (mode.what .. " " .. mode.cost .. (snap and ("  Showing the last saved session: " .. snap.name .. ".") or ""))
        or ("%s %s · %s · %s · mark: %s"):format(state == "paused" and "Paused" or "Recording", Clock(snap and snap.seconds), snap.mode, snap.name,
            key or "/tui dev obs mark"))
    local sections = Sections(snap)
    view.sections, view.snap = sections, snap
    for _, k in ipairs(ORDER) do
        local card, data = view.cards[k], sections[k]
        card:Begin()
        card:Row(data.head, { head = true })
        for _, row in ipairs(data.rows) do card:Row(row, { status = row.status }) end
        card:End()
    end
    local tl = snap and snap.timeline
    local seconds = function(v) return Clock(v) end
    view.charts.frame:SetData({ { label = "Worst frame each second", points = Series(tl, "dtMax") } },
        { formatX = seconds, formatY = Ms, empty = "Start a recording." })
    view.charts.work:SetData({ { label = "TwichUI timed work each second", points = Series(tl, "work") } },
        { formatX = seconds, formatY = Ms, empty = "Nothing timed." })
    view.charts.heap:SetData({ { label = "Lua heap", points = Series(tl, "heap") } },
        { formatX = seconds, formatY = KB, zero = false, empty = "Start a recording." })
    local c = view.cards
    view.page:Stack({ { c.frames, c.modules }, view.chartPanel, { c.resources, c.errors }, { c.marks, c.timeline } })
    if view.page.text then view.page:ShowText(Plaintext(sections, snap)) end
end

local function Tick()
    local pt = R.Perf.on and R.Perf.Start("devlab.observatory")
    Draw()
    if pt then R.Perf.Stop(pt) end
end

local function StopTicker() if ticker then ticker:Cancel(); ticker = nil end end
local function Sync()
    StopTicker()
    local frame = W.Frame()
    if not (frame and frame:IsShown() and view.panel and view.panel:IsShown()) then return end
    Draw()
    if O.State() == "recording" and C_Timer.NewTicker then ticker = C_Timer.NewTicker(2, Tick) end
end
O.OnChange(Sync)

local function Report(ok, why) if not ok then R.Print("Observatory: " .. tostring(why) .. ".") end end

UI.Tab{ id = "observatory", label = "Observatory",
    build = function(panel)
        view.panel = panel
        local ctx, C = UI.Context(), R.DesignComponents
        view.mode = O.DB().settings.mode or "diagnostic"
        local entries = {}
        for _, m in ipairs(O.MODES) do entries[#entries + 1] = { value = m.key, label = m.name, tooltip = m.what .. " " .. m.cost } end
        local modes = C.Segmented(ctx, panel, 360, entries, view.mode, function(v)
            view.mode = v; O.DB().settings.mode = v; Draw()
        end, { height = 28 })
        modes:SetPoint("TOPLEFT", 0, 0)
        view.name = C.Input(ctx, panel, 240, "", function() end)
        view.name:SetPoint("TOPLEFT", 370, 0)
        view.name:SetMaxLetters(60)
        local x = 620
        local function Add(label, width, click, variant)
            local b = UI.Button(panel, label, width, click, variant)
            b:SetPoint("TOPLEFT", x, 0)
            x = x + width + 6
            return b
        end
        view.start = Add("Start", 100, function()
            if O.State() == "stopped" then Report(O.Start(view.mode, view.name:GetText())) else O.Stop() end
        end, "primary")
        view.pause = Add("Pause", 100, function() if O.State() == "paused" then O.Resume() else O.Pause() end end)
        Add("Bookmark", 110, function() Report(O.Mark()) end)
        local shot
        local function ShotLabel() return O.DB().settings.screenshot == false and "Screenshot: off" or "Screenshot: on" end
        shot = Add(ShotLabel(), 150, function()
            O.DB().settings.screenshot = O.DB().settings.screenshot == false
            shot:SetLabel(ShotLabel())
        end)
        local copy
        copy = Add("Copy as text", 130, function()
            if view.page.text then view.page:ShowCards(); copy:SetLabel("Copy as text")
            else view.page:ShowText(Plaintext(view.sections, view.snap), true); copy:SetLabel("Show cards") end
        end)
        view.status = UI.Text(panel, "", "supporting", "supportText")
        view.status:SetPoint("TOPLEFT", 4, -36)
        view.status:SetWidth(panel:GetWidth() - 8)
        view.status:SetWordWrap(false)

        view.page = UI.Page(panel, 56)
        local w, content = view.page.width, view.page.content
        local left = 560
        local right = w - left - 12
        view.cards = {
            frames = UI.Card(content, TITLES.frames, left, { { 36, 230 }, { 270, 150 }, { 420, 130 } }),
            modules = UI.Card(content, TITLES.modules, right, { { 36, 220 }, { 264, 90 }, { 360, 90 }, { 456, 70 }, { 532, 90 }, { 628, right - 640 } }),
            resources = UI.Card(content, TITLES.resources, left, { { 36, 250 }, { 290, 130 }, { 420, 130 } }),
            errors = UI.Card(content, TITLES.errors, right, { { 36, right - 140 }, { right - 90, 70 } }),
            marks = UI.Card(content, TITLES.marks, left, { { 36, 40 }, { 80, 60 }, { 144, 170 }, { 318, left - 330 } }),
            timeline = UI.Card(content, TITLES.timeline, right, { { 36, 60 }, { 100, 220 }, { 326, right - 340 } }),
        }
        local charts = UI.Panel(content, w, 210)
        charts.Begin = true   -- one item of its own row
        view.chartPanel, view.charts = charts, {}
        local each = math.floor((w - 48) / 3)
        for i, key in ipairs({ "frame", "work", "heap" }) do
            local chart = C.LineChart(ctx, charts, each, 180)
            chart:SetPoint("TOPLEFT", 12 + (i - 1) * (each + 12), -16)
            view.charts[key] = chart
        end
    end,
    show = function() Sync() end,
    hide = function() StopTicker() end }
