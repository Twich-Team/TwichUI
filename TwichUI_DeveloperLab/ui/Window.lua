-- TwichUI Developer Lab: the window. Header with tabs; the Scenarios workspace is scenarios, stage, inspector and a
-- timeline with transport controls. Nothing runs while the window is closed or paused.
local R = TwichUI
local DL = R.DevLab
local UI = DL.UI
local W = {}
DL.Window = W

local WIDTH, HEIGHT = 1500, 920
local RAIL, SIDE = 300, 340
local CENTER = WIDTH - RAIL - SIDE - 48
local STAGE_H = 470
local ZOOMS = { 0.75, 1.25 }   -- least and most, times the fitted size

local frame, panels, tabs, current = nil, {}, nil, "scenarios"
local TAB_HELP = { scenarios = "Replay simulated fights and your own recordings.", record = "Record what the game shows you during a real fight.",
    inspector = "What the game will and will not tell an addon right now.", health = "Errors and performance.",
    evidence = "Saved runs and reports to export." }
local S = { buttons = {}, checks = {}, state = {} }   -- the scenarios workspace
local run

function W.Run() return run end

---------------------------------------------------------------------------
-- Scenarios: drawing
---------------------------------------------------------------------------
local TONE = { event = "accentText", feature = "success", check = "supportText", error = "error", marker = "warning" }

-- a recorded fight's event list reads as what happened, with the game's icons
local function Told(e)
    local names = run.instance.names or {}
    local function Icon(spell, item) return "|T" .. tostring(UI.SpellIcon(spell, item)) .. ":15:15:0:0:64:64:5:59:5:59|t " end
    local raw = e.raw
    if not raw then return e.kind == "check" and e.text or nil end
    if raw.kind == "cast" then
        return Icon(raw.spell, raw.item) .. (raw.item and ("Used " .. (raw.itemName or raw.name or "an item")) or (raw.name or raw.spell))
    elseif raw.kind == "aura" then
        return Icon(raw.spell) .. "Gained " .. (raw.name or raw.spell)
    elseif raw.kind == "unaura" then
        return Icon(raw.spell) .. "Lost " .. ((run.instance.auraNames or {})[raw.spell] or raw.spell)
    elseif raw.kind == "cooldown" and not raw.hidden and (raw.duration or 0) == 0 then
        return Icon(raw.spell) .. (names[raw.spell] or raw.spell) .. " is ready"
    elseif raw.kind == "combat" then
        return raw.on and "Pull starts" or "Combat ends"
    elseif raw.kind == "restrict" and raw.auras ~= nil then
        return raw.auras and "The game hides auras from addons" or "Auras are readable again"
    elseif raw.kind == "death" then return "A death"
    end
end

local function LogText()
    local out, n = {}, #run.log
    if run.scenario.adapter == "replay" then
        for i = n, 1, -1 do
            local line = Told(run.log[i])
            if line then table.insert(out, 1, ("%5.1fs   %s"):format(run.log[i].t, line)) end
            if #out >= 8 then break end
        end
        return table.concat(out, "\n")
    end
    for i = math.max(1, n - 5), n do
        local e = run.log[i]
        local mark = e.kind == "feature" and "feature says" or e.kind == "event" and "world" or e.kind
        out[#out + 1] = ("%6.1fs   %-13s %s"):format(e.t, mark, e.text)
    end
    return table.concat(out, "\n")
end

local function DrawTimeline(t)
    local width = t.track:GetWidth()
    local total = run.scenario.duration
    t.head:ClearAllPoints()
    t.head:SetPoint("CENTER", t.track, "LEFT", run.time / total * width, 0)
    t.done:SetWidth(math.max(1, run.time / total * width))
    for i, m in ipairs(t.checkMarks) do
        local r = run.results[i]
        if m:IsShown() then
            if not r then m:SetColorTexture(0.45, 0.45, 0.43, 1)
            elseif r.ok then m:SetColorTexture(0.47, 0.65, 0.47, 1)
            else m:SetColorTexture(0.85, 0.52, 0.48, 1) end
        end
    end
end

local function DrawInspector()
    local state = run:State()
    local inst = run.instance
    local rows = inst.describe and inst:describe(state) or {}
    for i, row in ipairs(S.state) do
        local d = rows[i]
        row.label:SetText(d and d[1] or "")
        row.value:SetText(d and tostring(d[2]) or "")
        if d then UI.Paint(row.value, d[3] or "bodyText") end
    end
    local y = 0
    for i, row in ipairs(S.checks) do
        local c = run.scenario.checks and run.scenario.checks[i]
        if c then
            local r = run.results[i]
            row:Show()
            row.art.wait:SetShown(not r)
            row.art.pass:SetShown(r ~= nil and r.ok)
            row.art.fail:SetShown(r ~= nil and not r.ok)
            row.label:SetText(c.label .. (r and not r.ok and ("  (got " .. r.got .. ")") or ""))
            UI.Paint(row.label, r and "bodyText" or "supportText")
            local h = math.max(18, (row.label:GetStringHeight() or 14) + 6)
            row:SetHeight(h)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            y = y + h
        else row:Hide() end
    end
    S.checkContent:SetHeight(math.max(1, y))
    local s = run:Summary()
    S.summary:SetText(("%d passed · %d failed · %d to come%s"):format(s.passed, s.failed, s.waiting,
        s.errors > 0 and (" · " .. s.errors .. " errors") or ""))
    UI.Paint(S.summary, (s.failed > 0 or s.errors > 0) and "error" or "supportText")
end

local DrawBar   -- the collapsed bar, built further down

local function Draw()
    if not run or not (W.collapsed or (frame:IsShown() and current == "scenarios")) then return end
    local def = UI.stages[run.scenario.adapter]
    local stage = S.stages[run.scenario.adapter]
    for id, other in pairs(S.stages) do other:GetParent():SetShown(id == run.scenario.adapter) end
    if def and stage then
        local from = debugprofilestop and debugprofilestop()
        local ok, err = pcall(def.render, stage, run)
        if from then
            local ms, p = debugprofilestop() - from, run.perf
            p.renders, p.renderMs, p.maxRenderMs = (p.renders or 0) + 1, (p.renderMs or 0) + ms, math.max(p.maxRenderMs or 0, ms)
        end
        if not ok then R.Fault("developer lab stage", err) end
    end
    if W.collapsed then DrawBar() return end
    DrawTimeline(S.timeline)
    DrawInspector()
    S.log:SetText(LogText())
    S.time:SetText(("%.1f / %.0f s"):format(run.time, run.scenario.duration))
    S.play:SetLabel(run.playing and "Pause" or "Play")
end

-- whichever of the two is on screen drives the replay
local function Host() return W.collapsed and S.bar or frame end

local function OnUpdate(self, elapsed)
    if not run then return end
    local was = run.playing
    local p, ms = run.perf, elapsed * 1000
    p.frames, p.frameMs, p.maxFrameMs = (p.frames or 0) + 1, (p.frameMs or 0) + ms, math.max(p.maxFrameMs or 0, ms)
    p.slowFrames = (p.slowFrames or 0) + (ms > 33 and 1 or 0)
    if run:Update(elapsed) or was ~= run.playing then Draw() end
    DL.History.Check(run)
    if not run.playing then self:SetScript("OnUpdate", nil) end
end

local function Sync()
    if S.bar then S.bar:SetScript("OnUpdate", nil) end
    frame:SetScript("OnUpdate", nil)
    if run and run.playing then Host():SetScript("OnUpdate", OnUpdate) end
    Draw()
    DL.History.Check(run)
end

function W.Play()
    if not run then return end
    if run.playing then run:Pause() else run:Play() end
    Sync()
end
function W.Seek(t) if run then run.playing = false; run:Seek(t); Sync() end end
function W.Step(back) if run then if back then run:StepBack() else run:Step() end Sync() end end
function W.Restart()
    if run then run.playing, run.reported = false, false; run:Reset(); DL.History.Watch(run); Sync() end
end
function W.ToEnd() if run then run:Finish(); Sync() end end

local function CycleSpeed()
    local speeds = DL.SPEEDS
    local at = 3
    for i, v in ipairs(speeds) do if run and v == run.speed then at = i end end
    W.speed = speeds[at % #speeds + 1]
    if run then run.speed = W.speed end
    S.speed:SetLabel(W.speed .. "×")
    if S.bar then S.bar.speed:SetLabel(W.speed .. "×") end
end

local function BuildTimelineMarks(t)
    local width = t.track:GetWidth()
    local total = run.scenario.duration
    local function Mark(pool, i, w, h, y)
        local m = pool[i]
        if not m then m = UI.Swatch(t, 1, 1, 1, 1, "OVERLAY"); pool[i] = m end
        m:SetSize(w, h)
        m:Show()
        return m, y
    end
    local n = 0
    for _, e in ipairs(run.scenario.events) do
        n = n + 1
        local cast = run.scenario.adapter == "replay" and e.kind == "cast"
        local m = Mark(t.eventMarks, n, cast and 15 or 2, cast and 15 or 10)
        m:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        if cast then m:SetTexture(UI.SpellIcon(e.spell, e.item))
        elseif run.scenario.adapter == "replay" and e.kind ~= "combat" then m:Hide()
        elseif e.kind == "restrict" or e.silent then m:SetColorTexture(0.78, 0.65, 0.42, 1)
        elseif e.kind == "marker" then m:SetColorTexture(0.85, 0.52, 0.48, 1)
        else m:SetColorTexture(0.64, 0.55, 0.38, 0.8) end
        m:ClearAllPoints()
        m:SetPoint("BOTTOM", t.track, "LEFT", e.at / total * width, 6)
    end
    for i = n + 1, #t.eventMarks do t.eventMarks[i]:Hide() end
    local checks = run.scenario.checks or {}
    for i, c in ipairs(checks) do
        local m = Mark(t.checkMarks, i, 6, 6)
        m:ClearAllPoints()
        m:SetPoint("TOP", t.track, "LEFT", c.at / total * width, -7)
    end
    for i = #checks + 1, #t.checkMarks do t.checkMarks[i]:Hide() end
    local pulls = 0
    t.pulls = t.pulls or {}
    for _, e in ipairs(run.scenario.adapter == "replay" and run.scenario.events or {}) do
        if e.kind == "combat" and e.on then
            pulls = pulls + 1
            local label = t.pulls[pulls]
            if not label then label = UI.Text(t, "", "supporting", "accentText", 9); t.pulls[pulls] = label end
            label:SetText("Pull " .. pulls)
            label:ClearAllPoints()
            label:SetPoint("BOTTOMLEFT", t.track, "LEFT", e.at / total * width, 22)
            label:Show()
        end
    end
    for i = pulls + 1, #t.pulls do t.pulls[i]:Hide() end
    local step = total > 45 and 10 or 5
    for i = 1, 20 do
        local label = t.labels[i]
        local at = (i - 1) * step
        if at <= total then
            if not label then label = UI.Text(t, "", "supporting", "supportText", 10); t.labels[i] = label end
            label:SetText(at .. "s")
            label:ClearAllPoints()
            label:SetPoint("TOP", t.track, "LEFT", at / total * width, -16)
            label:Show()
        elseif label then label:Hide() end
    end
end

local ROW_H = { head = 32, item = 26 }

local function Collapsed()
    TwichUIDeveloperLabDB = type(TwichUIDeveloperLabDB) == "table" and TwichUIDeveloperLabDB or {}
    TwichUIDeveloperLabDB.collapsed = TwichUIDeveloperLabDB.collapsed or {}
    return TwichUIDeveloperLabDB.collapsed
end

function W.Select(id)
    if run then DL.History.Check(run, true); run:Close() end
    run = assert(DL.NewRun(id))
    DL.History.Watch(run)
    run.speed = W.speed or 1
    local s = run.scenario
    if Collapsed()[s.category] then Collapsed()[s.category] = nil; W.RefreshList() end
    for sid, b in pairs(S.buttons) do b:SetSelected(sid == id) end
    S.title:SetText(s.title)
    S.blurb:SetText(s.summary)
    local def = UI.stages[s.adapter]
    if def and not S.stages[s.adapter] then
        -- each stage is drawn at its own design size, then fitted to the canvas
        local host = UI.Frame(S.stage)
        host:SetSize(def.width or 700, def.height or 390)
        host:SetPoint("CENTER")
        local ok, stage = pcall(def.build, host)
        if ok then S.stages[s.adapter] = stage else R.Fault("developer lab stage", stage) end
    end
    W.Fit()
    S.noStage:SetShown(not (def and S.stages[s.adapter]))
    BuildTimelineMarks(S.timeline)
    W.selected = id
    Sync()
end

function W.Fit()
    local stage = run and S.stages[run.scenario.adapter]
    local host = stage and stage:GetParent()
    if not host then return end
    local fit = math.min((CENTER - 16) / host:GetWidth(), (STAGE_H - 16) / host:GetHeight())
    host:SetScale(fit * S.zoom)
    S.zoomLabel:SetLabel(S.zoom == 1 and "Fit" or ("%d%%"):format(S.zoom * 100 + 0.5))
end

local CATEGORY = { recordings = "Your recordings", examples = "Example recording", fixtures = "Regression fixtures" }

-- a section heading or a scenario, drawn like the Settings Center's sidebar
local function ListRow(parent, kind, click)
    local ctx = UI.Context()
    local b = UI.Frame(parent, "Button")
    b:SetSize(RAIL - 30, ROW_H[kind])
    local wash = UI.Fill(b, "frameAccent", 0.16, "BACKGROUND"); wash:Hide()
    local hover = UI.Fill(b, "bodyText", 0.06, "BORDER"); hover:Hide()
    local text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetJustifyH("LEFT"); text:SetWordWrap(false)
    text:SetPoint("LEFT", kind == "head" and 8 or 18, 0); text:SetPoint("RIGHT", kind == "head" and -28 or -2, 0)
    local selected = false
    local function Paint()
        local head = kind == "head"
        ctx:Font(text, head and "sidebarCategory" or selected and "sidebarFeatureSelected" or "sidebarFeature",
            (head or selected) and "titleText" or "bodyText")
    end
    ctx:Bind(b, Paint)
    Paint()
    if kind == "head" then
        b.chevron = R.DesignComponents.Art(ctx, b, "Controls/dropdown_chevron", "OVERLAY")
        b.chevron:SetSize(11, 8); b.chevron:SetPoint("RIGHT", -10, 0)
        local rule = UI.Fill(b, "separator", 1, "BORDER")
        rule:ClearAllPoints(); rule:SetPoint("BOTTOMLEFT", 8, 0); rule:SetPoint("BOTTOMRIGHT", -8, 0); rule:SetHeight(1)
    end
    function b:SetLabel(value) text:SetText(value) end
    function b:SetSelected(on) selected = on == true; wash:SetShown(selected); Paint() end
    b:SetScript("OnEnter", function() hover:Show() end)
    b:SetScript("OnLeave", function() hover:Hide() end)
    b:SetScript("OnHide", function() hover:Hide() end)
    b:SetScript("OnClick", function() if R.UIFeedback then R.UIFeedback.Play("select") end; click() end)
    return b
end

-- after the kept recordings change, stay on the one that was open, wherever it moved to
local function Changed(open)
    W.RefreshList()
    for i, rec in ipairs(DL.Session.List()) do
        if rec == open then W.Select("recording." .. i) return end
    end
    if run and DL.scenarios[run.scenario.id] ~= run.scenario then W.Select(DL.scenarioOrder[1]) end
end

-- one small panel beside a recording: what to do, the new name, or "are you sure"
local function Menu(row, index, mode)
    local m = S.menu
    if not m then
        m = UI.Panel(frame, 220, 76)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:EnableMouse(true)
        UI.Fill(m, "inputBackground", 1, "BACKGROUND")
        m.text = UI.Text(m, "", "supporting", "titleText", 12)
        m.text:SetPoint("TOPLEFT", 10, -8); m.text:SetWidth(200); m.text:SetWordWrap(false)
        m.edit = CreateFrame("EditBox", nil, m)
        m.edit:SetPoint("TOPLEFT", 10, -8); m.edit:SetSize(200, 22)
        m.edit:SetFontObject("GameFontHighlight"); m.edit:SetAutoFocus(false); m.edit:SetMaxLetters(40)
        UI.Fill(m.edit, "separator", 0.5, "BACKGROUND")
        m.yes = UI.Button(m, "", 96, function() m.run() end, "primary")
        m.yes:SetPoint("BOTTOMLEFT", 10, 8)
        m.no = UI.Button(m, "", 96, function() m.other() end)
        m.no:SetPoint("BOTTOMRIGHT", -10, 8)
        m.edit:SetScript("OnEnterPressed", function() m.run() end)
        m.edit:SetScript("OnEscapePressed", function() m:Hide() end)
        m:SetScript("OnHide", function() m.edit:ClearFocus() end)
        S.menu = m
    end
    local rec = DL.Session.List()[index]
    if not rec then return end
    local open
    if run then
        local i = tonumber((run.scenario.id:match("^recording%.(%d+)$")))
        open = i and DL.Session.List()[i]
    end
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", row, "TOPRIGHT", 4, 0)
    local name = DL.Fixture.Title(rec)
    m.edit:SetShown(mode == "rename")
    m.text:SetShown(mode ~= "rename")
    if mode == "rename" then
        m.edit:SetText(name); m.edit:SetFocus(); m.edit:HighlightText()
        m.yes:SetLabel("Save"); m.no:SetLabel("Cancel")
        m.run = function() DL.Session.Rename(index, m.edit:GetText()); m:Hide(); Changed(open) end
        m.other = function() m:Hide() end
    elseif mode == "delete" then
        m.text:SetText("Delete " .. name .. "?")
        m.yes:SetLabel("Delete"); m.no:SetLabel("Keep")
        m.run = function() DL.Session.Delete(index); m:Hide(); Changed(open) end
        m.other = function() m:Hide() end
    else
        m.text:SetText(name)
        m.yes:SetLabel("Rename"); m.no:SetLabel("Delete")
        m.run = function() Menu(row, index, "rename") end
        m.other = function() Menu(row, index, "delete") end
    end
    m:Show()
end

local function Own(row, id)
    local index = tonumber((id:match("^recording%.(%d+)$")))
    if not index then return end
    local x = UI.Frame(row, "Button")
    x:SetSize(20, 20); x:SetPoint("RIGHT", -2, 0)
    local mark = UI.Text(x, "×", "body", "titleText", 16)
    mark:SetPoint("CENTER")
    x:Hide()
    x:SetScript("OnClick", function() Menu(row, index, "delete") end)
    row:HookScript("OnEnter", function() x:Show() end)
    row:HookScript("OnLeave", function() if not x:IsMouseOver() then x:Hide() end end)
    x:SetScript("OnLeave", function() if not row:IsMouseOver() then x:Hide() end end)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(_, button)
        if button == "RightButton" then Menu(row, index, "choose") return end
        if S.menu then S.menu:Hide() end
        W.Select(id)
    end)
end

function W.RefreshList()
    local y, heads, last = 0, S.heads, nil
    local used, h, collapsed = {}, 0, Collapsed()
    -- your own recordings first, where they are found
    -- then one heading per feature, however the files happened to register them
    local ids, order, group = {}, { "recordings", "examples" }, { recordings = {}, examples = {} }
    for _, id in ipairs(DL.scenarioOrder) do
        local c = DL.scenarios[id].category
        if not group[c] then group[c] = {}; order[#order + 1] = c end
        group[c][#group[c] + 1] = id
    end
    for _, c in ipairs(order) do
        for _, id in ipairs(group[c]) do ids[#ids + 1] = id end
    end
    for _, id in ipairs(ids) do
        local s = DL.scenarios[id]
        if s.category ~= last then
            last, h = s.category, h + 1
            local head = heads[h]
            if not head then
                head = ListRow(S.listContent, "head", function()
                    local c = Collapsed()
                    c[heads[head.index].category] = not c[heads[head.index].category] or nil
                    W.RefreshList()
                end)
                head.index = h
                heads[h] = head
            end
            local adapter = DL.adapters[s.category]
            head.category = s.category
            head:SetLabel(adapter and adapter.title or CATEGORY[s.category] or s.category)
            head.chevron:SetRotation(collapsed[s.category] and math.pi / 2 or 0)
            head:ClearAllPoints()
            head:SetPoint("TOPLEFT", 2, -(y + 4))
            head:Show()
            y = y + ROW_H.head + 6
        end
        local b = S.buttons[id]
        if not b then
            b = ListRow(S.listContent, "item", function() W.Select(id) end)
            S.buttons[id] = b
            Own(b, id)
        end
        b:SetLabel(s.title)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 2, -y)
        b:SetShown(not collapsed[s.category])
        used[id] = true
        if not collapsed[s.category] then y = y + ROW_H.item end
    end
    for id, b in pairs(S.buttons) do if not used[id] then b:Hide() end end
    for i = h + 1, #heads do heads[i]:Hide() end
    S.listContent:SetHeight(y + 8)
end

local function Scrub(t)
    local x = GetCursorPosition() / t:GetEffectiveScale()
    local left = t.track:GetLeft()
    if not left then return end
    local at = math.max(0, math.min(1, (x - left) / t.track:GetWidth())) * run.scenario.duration
    W.Seek(at)
end

local function MakeTimeline(parent, width)
    local t = UI.Frame(parent)
    t:SetSize(width, 44)
    t.track = UI.Frame(t)
    t.track:SetPoint("LEFT", 10, 4); t.track:SetPoint("RIGHT", -10, 4)
    t.track:SetWidth(width - 20); t.track:SetHeight(4)
    UI.Fill(t.track, "separator", 1)
    t.done = UI.Swatch(t.track, 0.76, 0.64, 0.42, 1)
    t.done:SetPoint("LEFT"); t.done:SetHeight(4)
    t.head = UI.Swatch(t, 0.92, 0.89, 0.84, 1, "OVERLAY", 3)
    t.head:SetSize(3, 22)
    t.eventMarks, t.checkMarks, t.labels = {}, {}, {}
    t:EnableMouse(true)
    t:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or not run then return end
        Scrub(self)
        self:SetScript("OnUpdate", function()
            if not IsMouseButtonDown("LeftButton") then self:SetScript("OnUpdate", nil) return end
            Scrub(self)
        end)
    end)
    t:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    return t
end

local function BuildScenarios(panel)
    local list = UI.Panel(panel, RAIL, panel:GetHeight())
    list:SetPoint("TOPLEFT")
    local scroll, content = UI.Scroll(list)
    scroll:SetPoint("TOPLEFT", 6, -8); scroll:SetPoint("BOTTOMRIGHT", -14, 8)
    content:SetWidth(RAIL - 20)
    S.listContent, S.heads = content, {}

    local x = RAIL + 12
    S.title = UI.Text(panel, "", "sectionTitle", "titleText")
    S.title:SetPoint("TOPLEFT", x, -4); S.title:SetWidth(CENTER)
    S.blurb = UI.Text(panel, "", "supporting", "supportText", 13)
    S.blurb:SetPoint("TOPLEFT", x, -34)
    S.blurb:SetSize(CENTER, 32)
    S.blurb:SetJustifyV("TOP")

    S.stage = UI.Panel(panel, CENTER, STAGE_H)
    S.stage:SetPoint("TOPLEFT", x, -70)
    S.stages, S.zoom = {}, 1
    S.stage:SetClipsChildren(true)
    for i = 1, math.floor(CENTER / 24) do
        local line = UI.Fill(S.stage, "bodyText", 0.035, "BORDER")
        line:ClearAllPoints(); line:SetPoint("TOPLEFT", i * 24, 0); line:SetPoint("BOTTOMLEFT", i * 24, 0); line:SetWidth(1)
    end
    for i = 1, math.floor(STAGE_H / 24) do
        local line = UI.Fill(S.stage, "bodyText", 0.035, "BORDER")
        line:ClearAllPoints(); line:SetPoint("TOPLEFT", 0, -i * 24); line:SetPoint("TOPRIGHT", 0, -i * 24); line:SetHeight(1)
    end
    local zoom = UI.Frame(S.stage)
    zoom:SetSize(150, 28); zoom:SetPoint("BOTTOMRIGHT", -8, 8)
    zoom:SetFrameLevel(S.stage:GetFrameLevel() + 30)
    local function Zoom(to) S.zoom = math.max(ZOOMS[1], math.min(ZOOMS[2], to)); W.Fit() end
    local minus = UI.Button(zoom, "−", 34, function() Zoom(S.zoom - 0.125) end)
    minus:SetPoint("LEFT")
    S.zoomLabel = UI.Button(zoom, "Fit", 70, function() Zoom(1) end)
    S.zoomLabel:SetPoint("LEFT", minus, "RIGHT", 4, 0)
    local plus = UI.Button(zoom, "+", 34, function() Zoom(S.zoom + 0.125) end)
    plus:SetPoint("LEFT", S.zoomLabel, "RIGHT", 4, 0)
    S.noStage = UI.Text(S.stage, "This scenario has no preview; its state is on the right.", "supporting", "supportText", 13)
    S.noStage:SetPoint("CENTER")

    local bar = UI.Frame(panel)
    bar:SetSize(CENTER, 30)
    bar:SetPoint("TOPLEFT", x, -(70 + STAGE_H + 10))
    local bx = 0
    local function Add(label, w, fn, variant)
        local b = UI.Button(bar, label, w, fn, variant)
        b:SetPoint("LEFT", bx, 0)
        bx = bx + w + 6
        return b
    end
    Add("Restart", 80, W.Restart)
    Add("Step back", 92, function() W.Step(true) end)
    S.play = Add("Play", 90, W.Play, "primary")
    Add("Step", 70, function() W.Step() end)
    Add("To end", 80, W.ToEnd)
    S.speed = Add("1×", 56, CycleSpeed)
    S.time = UI.Text(bar, "", "body", "bodyText", 13)
    S.time:SetPoint("RIGHT", -4, 0)

    local t = MakeTimeline(panel, CENTER)
    t:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -14)
    S.timeline = t

    S.log = UI.Text(panel, "", "table", "supportText", 12)
    S.log:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 4, -8)
    S.log:SetSize(CENTER - 8, panel:GetHeight() - (70 + STAGE_H + 10 + 30 + 14 + 44 + 8) - 22)
    S.log:SetJustifyV("TOP")
    S.log:SetSpacing(4)
    local saved = UI.Text(panel, "Finished runs are saved automatically. /reload or logging out writes them to disk.",
        "supporting", "supportText", 11)
    saved:SetPoint("BOTTOMLEFT", x + 4, 4); saved:SetWidth(CENTER - 8)

    local side = UI.Panel(panel, SIDE, panel:GetHeight())
    side:SetPoint("TOPRIGHT")
    local h = UI.Text(side, "What the feature knows", "sidebarCategory", "accentText", 14)
    h:SetPoint("TOPLEFT", 12, -10); h:SetWidth(SIDE - 24)
    for i = 1, 9 do
        local row = {}
        row.label = UI.Text(side, "", "supporting", "supportText", 12)
        row.label:SetPoint("TOPLEFT", 12, -(40 + (i - 1) * 26))
        row.label:SetWidth(112)
        row.value = UI.Text(side, "", "body", "bodyText", 12)
        row.value:SetPoint("TOPLEFT", 128, -(40 + (i - 1) * 26))
        row.value:SetWidth(SIDE - 138); row.value:SetWordWrap(false)
        S.state[i] = row
    end
    local c = UI.Text(side, "Checks", "sidebarCategory", "accentText", 14)
    c:SetPoint("TOPLEFT", 12, -284); c:SetWidth(SIDE - 24)
    S.summary = UI.Text(side, "", "supporting", "supportText", 11)
    S.summary:SetPoint("TOPLEFT", 12, -308); S.summary:SetWidth(SIDE - 24)
    local checks, checkContent = UI.Scroll(side)
    checks:SetPoint("TOPLEFT", 12, -332); checks:SetPoint("BOTTOMRIGHT", -14, 8)
    checkContent:SetWidth(SIDE - 30)
    S.checkContent = checkContent
    for i = 1, 24 do
        local row = UI.Frame(checkContent)
        row:SetSize(SIDE - 30, 18)
        row.art = {}
        for key, art in pairs({ wait = "status_pending", pass = "status_success", fail = "status_failure" }) do
            local t = R.DesignComponents.Art(UI.Context(), row, "Controls/" .. art, "ARTWORK")
            t:SetSize(16, 16); t:SetPoint("TOPLEFT", 0, -1); t:Hide()
            row.art[key] = t
        end
        row.label = UI.Text(row, "", "supporting", "supportText", 12)
        row.label:SetPoint("TOPLEFT", 24, -2)
        row.label:SetWidth(SIDE - 56)
        S.checks[i] = row
    end
end

UI.Tab{ id = "scenarios", label = "Scenarios", build = BuildScenarios,
    show = function()
        W.RefreshList()
        if not (run and DL.scenarios[run.scenario.id] == run.scenario) then   -- a deleted recording renumbers the rest W.Select(W.selected and DL.scenarios[W.selected] and W.selected or DL.scenarioOrder[1])
        else S.buttons[run.scenario.id]:SetSelected(true); Sync() end
    end,
    hide = function() if run then run:Pause(); frame:SetScript("OnUpdate", nil) end end }

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- Collapsed: a small bar, so the game and the copies on your screen can be watched while the replay plays
---------------------------------------------------------------------------
local BAR_W = 800

local function SavedBar()
    TwichUIDeveloperLabDB = type(TwichUIDeveloperLabDB) == "table" and TwichUIDeveloperLabDB or {}
    return TwichUIDeveloperLabDB.bar
end

function DrawBar()
    local bar = S.bar
    DrawTimeline(bar.timeline)
    bar.play:SetLabel(run.playing and "Pause" or "Play")
    bar.time:SetText(("%.1f / %.0f s"):format(run.time, run.scenario.duration))
    local x = -116
    for _, f in ipairs(DL.ReplayFeatures(run)) do
        local b = bar.features[f.key]
        b:SetShown(f.offered)
        if f.offered then
            b:SetSelected(f.on)
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", x, -8)
            x = x - b:GetWidth() - 6
        end
    end
    bar.title:SetWidth(math.max(80, BAR_W + x - 16))
end

local function BuildBar()
    local ctx = UI.Context()
    local bar = R.DesignComponents.Panel(ctx, UIParent, true)
    bar:SetSize(BAR_W, 142)
    local at = SavedBar()
    if at then bar:SetPoint(at.point, UIParent, at.point, at.x, at.y) else bar:SetPoint("TOP", 0, -90) end
    bar:SetFrameStrata("DIALOG")
    bar:SetToplevel(true)
    bar:EnableMouse(true)
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", bar.StartMoving)
    bar:SetScript("OnDragStop", function()
        bar:StopMovingOrSizing()
        SavedBar()
        local point, _, _, x, y = bar:GetPoint()
        TwichUIDeveloperLabDB.bar = { point = point, x = x, y = y }
    end)
    bar.title = UI.Text(bar, "", "sectionTitle", "titleText", 13)
    bar.title:SetPoint("TOPLEFT", 14, -13); bar.title:SetWordWrap(false)
    local close = R.DesignComponents.CloseButton(ctx, bar, function() W.CloseBar() end, 26)
    close:SetPoint("TOPRIGHT", -8, -8)
    local expand = UI.Button(bar, "Expand", 70, function() W.Expand() end)
    expand:SetPoint("TOPRIGHT", -40, -8)
    local x = 12
    local function Add(label, w, fn, variant)
        local b = UI.Button(bar, label, w, fn, variant)
        b:SetPoint("TOPLEFT", x, -44)
        x = x + w + 6
        return b
    end
    Add("Restart", 80, W.Restart)
    Add("Step back", 92, function() W.Step(true) end)
    bar.play = Add("Play", 90, W.Play, "primary")
    Add("Step", 70, function() W.Step() end)
    bar.speed = Add((W.speed or 1) .. "×", 56, CycleSpeed)
    bar.time = UI.Text(bar, "", "body", "bodyText", 13)
    bar.time:SetPoint("TOPRIGHT", -16, -50)
    bar.features = {}
    for _, f in ipairs({ { "screen", "On my screen", 130 }, { "timeflow", "Timeflow", 92 }, { "buffs", "Buffs", 70 },
        { "echoes", "Echoes", 80 }, { "healer", "Healer", 80 } }) do
        local key = f[1]
        bar.features[key] = UI.Button(bar, f[2], f[3], function() DL.ToggleReplayFeature(key); Draw() end)
    end
    bar.timeline = MakeTimeline(bar, BAR_W - 24)
    bar.timeline:SetPoint("TOPLEFT", 12, -92)
    bar:Hide()
    S.bar = bar
end

function W.Collapse()
    if not run then return end
    if not S.bar then BuildBar() end
    W.collapsed = true
    if S.menu then S.menu:Hide() end
    if run.scenario.adapter == "replay" then DL.ScreenReplay(true) end
    S.bar.title:SetText(run.scenario.title)
    BuildTimelineMarks(S.bar.timeline)
    S.bar:Show()
    frame:Hide()
    Sync()
end

function W.Expand()
    if not W.collapsed then return end
    W.collapsed = false
    S.bar:SetScript("OnUpdate", nil)
    S.bar:Hide()
    current = "scenarios"
    frame:Show()
    Sync()
end

function W.CloseBar()
    W.collapsed = false
    if run then run:Pause() end
    S.bar:SetScript("OnUpdate", nil)
    S.bar:Hide()
    DL.ScreenReplay(false)
end

function W.Show(id)
    if not frame then return end
    local def = UI.tabs[id]
    if not def then return end
    if current ~= id and UI.tabs[current] and UI.tabs[current].hide and panels[current] then UI.tabs[current].hide(panels[current]) end
    current = id
    for key, p in pairs(panels) do p:SetShown(key == id) end
    if not panels[id] then
        local p = UI.Frame(frame.body)
        p:SetAllPoints()
        p:SetSize(WIDTH - 24, HEIGHT - 76)
        panels[id] = p
        def.build(p)
    end
    panels[id]:Show()
    tabs:SetValue(id)
    if def.show then def.show(panels[id]) end
end

local function Build()
    local ctx = UI.Context()
    local C = R.DesignComponents
    frame = C.Panel(ctx, UIParent, true)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    local crest = frame:CreateTexture(nil, "ARTWORK")
    crest:SetSize(36, 36); crest:SetPoint("TOPLEFT", 18, -12); crest:SetTexture(R.ICON)
    local title = UI.Text(frame, "Developer Lab", "windowTitle", "titleText", 23)
    title:SetPoint("LEFT", crest, "RIGHT", 10, 0); title:SetWidth(220)
    local badge = UI.Text(frame, "SIMULATED DATA", "supporting", "warning", 11)
    badge:SetPoint("LEFT", title, "RIGHT", 6, -2); badge:SetWidth(130)
    local entries = {}
    for _, id in ipairs({ "scenarios", "record", "inspector", "health", "evidence" }) do
        if UI.tabs[id] then entries[#entries + 1] = { value = id, label = UI.tabs[id].label, tooltip = TAB_HELP[id] } end
    end
    tabs = C.Tabs(ctx, frame, 570, entries, current, W.Show)
    tabs:SetPoint("TOPLEFT", 430, -14)
    local close = C.CloseButton(ctx, frame, function() frame:Hide() end, 30)
    close:SetPoint("TOPRIGHT", -12, -12)
    local collapse = UI.Button(frame, "Collapse", 90, function()
        if current ~= "scenarios" then W.Show("scenarios") end
        W.Collapse()
    end)
    collapse:SetPoint("TOPRIGHT", -50, -14)
    frame.body = UI.Frame(frame)
    frame.body:SetPoint("TOPLEFT", 12, -60)
    frame.body:SetSize(WIDTH - 24, HEIGHT - 76)
    frame:SetScript("OnShow", function(self) R.FitToScreen(self); W.Show(current) end)
    frame:SetScript("OnHide", function(self)
        self:StopMovingOrSizing()
        self:SetScript("OnUpdate", nil)
        if S.menu then S.menu:Hide() end
        if W.collapsed then return end
        if UI.tabs[current] and UI.tabs[current].hide and panels[current] then UI.tabs[current].hide(panels[current]) end
    end)
    -- never simulate over a real fight
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:SetScript("OnEvent", function() if run then run:Pause(); Sync() end end)
    if UISpecialFrames then
        _G.TwichUIDeveloperLab = frame
        UISpecialFrames[#UISpecialFrames + 1] = "TwichUIDeveloperLab"
    end
end

function W.Open(tab)
    if not frame then Build() end
    if W.collapsed then W.Expand() end
    if tab then current = tab end
    if frame:IsShown() then W.Show(current) else frame:Show() end
end
function W.Toggle() if W.collapsed then W.Expand() elseif frame and frame:IsShown() then frame:Hide() else W.Open() end end
function W.Frame() return frame end
