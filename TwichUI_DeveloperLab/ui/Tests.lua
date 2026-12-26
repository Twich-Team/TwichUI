-- TwichUI Developer Lab: the in-game tests. It drives the Test Lab's own registry and runner (R.TestLab, loaded on first use); there is
-- no second test framework here, only the page.
local R = TwichUI
local DL = R.DevLab
local UI, W = DL.UI, DL.Window

local T = {}
DL.Tests = T

local LAB = "TwichUI_TestLab"
local RAIL, DETAIL, TOP = 300, 420, 110
local STATUS = { pass = "ok", fail = "bad", error = "bad", timeout = "bad", skipped = "unknown", stopped = "wait", pending = "wait", running = "warn" }
local COLOR = { pass = "success", fail = "error", error = "error", timeout = "error", skipped = "supportText", stopped = "supportText" }
-- groups that only a screenshot capture drives: they are offered as captures, not as tests
local CAPTURED = { adventure = true, tracker = true, ["tracker-designer"] = true, navigation = true, atlas = true,
    ["design-studio"] = true, ["migration-review"] = true, ["visual-modernization"] = true }
local CAPTURES = "captures"

local page, view = {}, { group = nil, query = "", filter = "all", results = {}, byId = {}, pick = nil }

local function Lab() return R.TestLab end

local function Load()
    if Lab() then return true end
    if InCombatLockdown and InCombatLockdown() then return false, "Leave combat first: the tests are loaded outside it." end
    if not (C_AddOns and C_AddOns.LoadAddOn) then return false, "This client cannot load addons on demand." end
    local ok, loaded, why = pcall(C_AddOns.LoadAddOn, LAB)
    if ok and loaded and Lab() then return true end
    return false, "The Test Lab is not installed or not turned on (" .. tostring(ok and why or loaded) .. ")."
end

-- the groups offered here, in the registry's order
local function Groups()
    local TL, out = Lab(), {}
    for _, id in ipairs(TL.categoryOrder) do
        local cat = TL.categories[id]
        if not CAPTURED[id] and TL.Count(id) > 0 then out[#out + 1] = cat end
    end
    return out
end
T.Groups = Groups

-- every case of the chosen group, or of every group that runs without being asked for
local function Cases(group)
    local TL = Lab()
    local cat = group and TL.categories[group]
    if cat and cat.manual then   -- never part of a group run: its cases are listed here and run one at a time
        local out = {}
        for _, id in ipairs(TL.caseOrder) do if TL.cases[id].cat == group then out[#out + 1] = TL.cases[id] end end
        return out
    end
    return TL.Select(group and { [group] = true } or nil)
end

local function Tally(list)
    local t = { total = 0, pass = 0, failed = 0, skipped = 0, unavailable = 0, waiting = 0 }
    for _, c in ipairs(list) do
        local r = view.byId[c.id]
        t.total = t.total + 1
        local s = r and r.status
        if s == "pass" then t.pass = t.pass + 1
        elseif s == "fail" or s == "error" or s == "timeout" then t.failed = t.failed + 1
        elseif s == "skipped" then
            if r.unavailable then t.unavailable = t.unavailable + 1 else t.skipped = t.skipped + 1 end
        else t.waiting = t.waiting + 1 end
    end
    return t
end

local function Failed(r) return r and (r.status == "fail" or r.status == "error" or r.status == "timeout") end

local function Matches(case)
    local r = view.byId[case.id]
    if view.filter == "failed" and not Failed(r) then return false end
    if view.filter == "pass" and not (r and r.status == "pass") then return false end
    if view.filter == "skipped" and not (r and r.status == "skipped" and not r.unavailable) then return false end
    if view.filter == "unavailable" and not (r and r.unavailable) then return false end
    local text = (case.id .. " " .. (r and tostring(r.detail or "") or "")):lower()
    for word in view.query:lower():gmatch("%S+") do
        if not text:find(word, 1, true) then return false end
    end
    return true
end

local function Word(r)
    if not r then return "Not run" end
    return r.unavailable and "Unavailable" or Lab().View.Word(r)
end

local function Capture(id)
    for _, c in ipairs(Lab().Live.captures) do if c.id == id then return c end end
end

local function DrawDetails()
    local d, lines = page.details, {}
    local capture = view.group == CAPTURES and Capture(view.capture)
    page.start:SetShown(capture ~= nil and capture ~= false)
    if view.group == CAPTURES then
        page.runOne:SetShown(false)
        d.title:SetText(capture and capture.label or "Details")
        d.body:SetText(capture and (capture.about .. "\n\nThe Lab steps aside while it runs and returns when it ends. After a successful automated sweep, click Reload UI when prompted. Use /tuilab autoreload off to skip the prompt.\n\n/tuilab " .. capture.command)
            or "Pick a capture to see what it needs.")
        d.content:SetHeight(math.max(1, (d.body:GetStringHeight() or 0) + 16))
        return
    end
    local case = view.pick and Lab().cases[view.pick]
    page.runOne:SetShown(case ~= nil)
    if not case then
        local cat = view.group and Lab().categories[view.group]
        d.title:SetText(cat and cat.label or "Details")
        d.body:SetText((cat and cat.blurb ~= "" and (cat.blurb .. "\n\n") or "") .. "Pick a test to see what it checked.")
    else
        d.title:SetText(case.id)
        local r = view.byId[case.id]
        if not r or r.status == "pending" then
            lines[1] = "Not run yet."
        else
            local x = Lab().View.Details(r)
            lines[#lines + 1] = Word(r) .. (x.duration ~= "" and (" in " .. x.duration) or "") .. ". " .. x.kindNote
            lines[#lines + 1] = x.headline
            if x.body then lines[#lines + 1] = x.body end
            for i = 2, #x.fails do lines[#lines + 1] = "Also: " .. x.fails[i] end
            if x.hidden then lines[#lines + 1] = x.hidden .. " more failures were not recorded." end
            for _, note in ipairs(x.notes) do lines[#lines + 1] = note end
            for _, f in ipairs(x.facts) do lines[#lines + 1] = f[1] .. ": " .. f[2] end
        end
        if case.about then lines[#lines + 1] = case.about end
        if r and r.status == "pass" and case.after then lines[#lines + 1] = case.after end
        d.body:SetText(table.concat(lines, "\n\n"))
    end
    d.content:SetHeight(math.max(1, (d.body:GetStringHeight() or 0) + 16))
end

local function Draw()
    if not (page.panel and Lab()) then return end
    local running = Lab().Runner.Active()
    -- groups
    local rows = { { id = false, label = "All tests", list = Cases() } }
    for _, cat in ipairs(Groups()) do rows[#rows + 1] = { id = cat.id, label = cat.label, list = Cases(cat.id) } end
    rows[#rows + 1] = { id = CAPTURES, label = "Screenshot captures", list = {}, count = #Lab().Live.captures }
    for i, g in ipairs(rows) do
        local row = page.groups[i] or page.NewGroup(i)
        local t = Tally(g.list)
        row.group = g.id or nil
        row.label:SetText(g.label)
        row.count:SetText(g.count and tostring(g.count) or t.waiting == t.total and tostring(t.total) or (t.pass .. " / " .. t.total))
        UI.Paint(row.count, t.failed > 0 and "error" or (t.total > 0 and t.pass == t.total) and "success" or "supportText")
        row.state:SetSelected(view.group == row.group)
        row:Show()
    end
    for i = #rows + 1, #page.groups do page.groups[i]:Hide() end
    page.groupContent:SetHeight(math.max(1, #rows * 28))
    -- tests
    local list = view.group == CAPTURES and {} or Cases(view.group)
    local card = page.card
    card:Begin()
    local shown = 0
    for _, case in ipairs(list) do
        if Matches(case) then
            shown = shown + 1
            local r = view.byId[case.id]
            local status = r and r.status or "pending"
            local id = case.id
            card:Row({ id, Word(r), r and Lab().View.Duration(r.ms) or "" }, { status = STATUS[status], selected = view.pick == id,
                color = { "bodyText", COLOR[status] or "supportText", "supportText" },
                click = function() view.pick = id; Draw() end })
        end
    end
    if view.group == CAPTURES then
        for _, c in ipairs(Lab().Live.captures) do
            local id = c.id
            card:Row({ c.label }, { selected = view.capture == id, color = { "bodyText", "supportText" },
                click = function() view.capture = id; Draw() end })
        end
    elseif shown == 0 then card:Row({ "No test matches." }, { color = { "supportText" } }) end
    card:End()
    page.content:SetHeight(math.max(1, card:GetHeight()))
    -- summary
    local t = Tally(list)
    local done = t.total - t.waiting
    page.bar:SetValue(t.total > 0 and done / t.total * 100 or 0)
    if view.group == CAPTURES then
        page.summary:SetText("Screenshot captures")
    elseif running then
        page.summary:SetText(("Running: %d of %d"):format(done, t.total))
    elseif done == 0 then
        page.summary:SetText(("%d tests, not run yet."):format(t.total))
    else
        page.summary:SetText(("%d passed, %d failed, %d skipped, %d unavailable%s"):format(t.pass, t.failed, t.skipped, t.unavailable,
            t.waiting > 0 and (", " .. t.waiting .. " not run") or ""))
    end
    UI.Paint(page.summary, t.failed > 0 and "error" or "bodyText")
    page.run:SetLabel(view.group and "Run group" or "Run all")
    local manual = view.group and Lab().categories[view.group] and Lab().categories[view.group].manual
    page.run:SetEnabled(not running and view.group ~= CAPTURES and not manual)
    page.start:SetEnabled(not running)
    page.stop:SetEnabled(running)
    local any = false
    for _, r in pairs(view.byId) do if Failed(r) then any = true break end end
    page.again:SetEnabled(any and not running)
    page.runOne:SetEnabled(not running)
    DrawDetails()
end

-- the report box takes the place of the three columns under the toolbar
local function ShowCopy(shown)
    if not page.copy then return end
    page.copy:SetShown(shown)
    for _, column in ipairs(page.columns) do column:SetShown(not shown) end
end

local function Keep(results)
    for _, r in ipairs(results or {}) do view.byId[r.id] = r end
end

local WHY = { running = "A test run is already going.", combat = "The tests do not run in combat.", empty = "Nothing to run." }

-- hides the Lab so it is not in a picture or over a prompt; returns how to bring it back
local function Aside()
    local frame = W.Frame()
    if not (frame and frame:IsShown()) then return function() end end
    frame:Hide()
    return function() frame:Show(); W.Show("tests") end
end

-- starts one of the Test Lab's screenshot captures; its report and evidence are written as they always were
function T.Capture(id)
    local ok, why = Load()
    if not ok then page.note:SetText(why) return false end
    local capture = Capture(id)
    if not capture or Lab().Runner.Active() then page.note:SetText(WHY.running) return false end
    local live = Lab().Live
    local back = Aside()
    live.listener = function(sum)
        live.listener = nil
        Keep(sum.results)
        DL.History.Tests(sum)
        back()
        page.note:SetText("Capture ended. See chat for reload status.")
    end
    live.Request(capture.start)
    if Lab().Runner.Active() then return true end
    live.listener = nil
    back()
    page.note:SetText("The capture did not start. The chat window says why.")
    return false
end

function T.Run(list, cats)
    ShowCopy(false)
    local ok, why = Load()
    if not ok then page.note:SetText(why) return false end
    list = list or Cases(view.group)
    local asks = false
    for _, c in ipairs(list) do view.byId[c.id] = nil; asks = asks or c.class == "guided" end
    local back = asks and Aside() or function() end
    if not cats then   -- the report and the saved evidence are named after the groups that ran
        cats = {}
        local seen = {}
        for _, c in ipairs(list) do if not seen[c.cat] then seen[c.cat] = true; cats[#cats + 1] = c.cat end end
    end
    local started, reason = Lab().Runner.Start(list, { cats = cats,
        onProgress = function(p) Keep(p.results); if page.panel:IsVisible() then Draw() end end,
        onDone = function(sum)
            Keep(sum.results)
            DL.History.Tests(sum)
            local lab = Lab()   -- the same saved evidence an ordinary run has always written
            if lab.Report and lab.Live then lab.Live.Export(sum, lab.Report.Build(sum)) end
            back()
            page.note:SetText(sum.ended == "complete" and "Saved with the Lab's runs. /reload writes them to disk."
                or "Stopped early: " .. tostring(sum.ended) .. ".")
            if page.panel:IsVisible() then Draw() end
        end })
    if not started then back() end
    page.note:SetText(started and "" or WHY[reason] or tostring(reason))
    Draw()
    return started
end

-- the runner's last run as text to select and copy (a run started by a capture command counts too)
local function Copy(failures)
    local lab = Lab()
    local sum = lab and lab.Runner.last
    if not sum then page.note:SetText("There is no report yet: run the tests first.") return false end
    local text, n
    if failures then
        text, n = lab.Report.BuildFailures(sum)
        if n == 0 then page.note:SetText("Nothing to copy: nothing failed in the last run.") return false end
    else
        text = lab.Report.Build(sum)
    end
    ShowCopy(true)
    page.copy.box:SetCopyText(text)
    page.copy.box:SelectAll()
    page.note:SetText("Selected. Press Ctrl+C, then paste it where it is needed.")
    return true
end
function T.CopyReport() return Copy(false) end
function T.CopyFailures() return Copy(true) end

function T.RunFailed()
    local list = {}
    for _, id in ipairs(Lab().caseOrder) do if Failed(view.byId[id]) then list[#list + 1] = Lab().cases[id] end end
    return T.Run(list)
end

function T.Stop() if Lab() then Lab().Runner.Stop("user") end end
function T.Closed() if Lab() and page.panel then Lab().Runner.Stop("closed") end end
function T.Results() return view.byId end

local function Build(panel)
    local ctx, C = UI.Context(), R.DesignComponents
    page.panel = panel
    local width, height = panel:GetWidth(), panel:GetHeight()
    local x = 0
    local function Add(label, w, fn, variant)
        local b = UI.Button(panel, label, w, fn, variant)
        b:SetPoint("TOPLEFT", x, 0)
        x = x + w + 6
        return b
    end
    page.run = Add("Run all", 110, function() T.Run() end, "primary")
    page.again = Add("Re-run failed", 130, function() T.RunFailed() end)
    page.stop = Add("Stop", 80, T.Stop)
    page.report = Add("Copy report", 120, function() T.CopyReport() end)
    page.failures = Add("Copy failures", 130, function() T.CopyFailures() end)
    local chips = C.Segmented(ctx, panel, 700, { { value = "all", label = "All" }, { value = "failed", label = "Failed" },
        { value = "pass", label = "Passed" }, { value = "skipped", label = "Skipped" }, { value = "unavailable", label = "Unavailable" } }, view.filter,
        function(v) view.filter = v; Draw() end, { height = 28 })
    chips:SetPoint("TOPLEFT", 0, -36)
    local search = C.Input(ctx, panel, 260, "", function(text) view.query = text or ""; Draw() end)
    search:SetPoint("TOPRIGHT", 0, -36)
    local find = UI.Text(panel, "Search", "supporting", "supportText"); find:SetWidth(56); find:SetJustifyH("RIGHT")
    find:SetPoint("RIGHT", search, "LEFT", -8, 0)
    local bar, fill = C.Progress(ctx, panel, width, 18, { .53, .40, .25 }, 0, false)
    bar:SetPoint("TOPLEFT", 0, -74)
    page.bar = fill
    page.summary = UI.Text(panel, "", "controlLabel", "bodyText")
    page.summary:SetPoint("TOPLEFT", 2, -96); page.summary:SetWidth(width / 2)
    page.note = UI.Text(panel, "", "supporting", "supportText")
    page.note:SetPoint("TOPRIGHT", -2, -96); page.note:SetWidth(width / 2 - 8); page.note:SetJustifyH("RIGHT")

    local top = TOP + 10
    local rail = UI.Panel(panel, RAIL, height - top)
    rail:SetPoint("TOPLEFT", 0, -top)
    local scroll, content = UI.Scroll(rail)
    scroll:SetPoint("TOPLEFT", 6, -8); scroll:SetPoint("BOTTOMRIGHT", -14, 8)
    content:SetWidth(RAIL - 20)
    page.groupContent, page.groups = content, {}
    page.NewGroup = function(i)
        local row = UI.Frame(content, "Button")
        row:SetSize(RAIL - 24, 26)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * 28)
        row.state = C.RowState(ctx, row, { variant = "navigation" })
        row.label = UI.Text(row, "", "body", "bodyText")
        row.label:SetPoint("LEFT", 16, 0); row.label:SetWidth(RAIL - 80); row.label:SetWordWrap(false)
        row.count = UI.Text(row, "", "supporting", "supportText")
        row.count:SetPoint("RIGHT", -6, 0); row.count:SetWidth(52); row.count:SetJustifyH("RIGHT")
        row:SetScript("OnClick", function(self)
            if R.UIFeedback then R.UIFeedback.Play("select") end
            view.group = self.group; Draw()
        end)
        page.groups[i] = row
        return row
    end

    local listWidth = width - RAIL - DETAIL - 24
    local results, inner = UI.Scroll(panel)
    results:SetPoint("TOPLEFT", RAIL + 12, -top); results:SetSize(listWidth - 14, height - top)
    inner:SetWidth(listWidth - 14)
    page.content = inner
    page.card = UI.Card(inner, "Tests", listWidth - 14, { { 36, listWidth - 250 }, { listWidth - 200, 90 }, { listWidth - 104, 80 } })
    page.card:SetPoint("TOPLEFT")

    local side = UI.Panel(panel, DETAIL, height - top)
    side:SetPoint("TOPRIGHT", 0, -top)
    local d = {}
    d.title = UI.Text(side, "", "sidebarCategory", "accentText")
    d.title:SetPoint("TOPLEFT", 14, -10); d.title:SetWidth(DETAIL - 28)
    local rule = C.Divider(ctx, side)
    rule:SetPoint("TOPLEFT", 10, -40); rule:SetPoint("TOPRIGHT", -10, -40); rule:SetAlpha(0.5)
    local ds, dc = UI.Scroll(side)
    ds:SetPoint("TOPLEFT", 14, -50); ds:SetPoint("BOTTOMRIGHT", -16, 48)
    dc:SetWidth(DETAIL - 36)
    d.content = dc
    d.body = UI.Text(dc, "", "body", "bodyText")
    d.body:SetPoint("TOPLEFT"); d.body:SetWidth(DETAIL - 40); d.body:SetWordWrap(true); d.body:SetJustifyV("TOP")
    page.details = d
    page.runOne = UI.Button(side, "Run this test", 150, function()
        if view.pick then T.Run({ Lab().cases[view.pick] }) end
    end)
    page.runOne:SetPoint("BOTTOMLEFT", 12, 10)
    page.start = UI.Button(side, "Start capture", 150, function()
        if view.capture then T.Capture(view.capture) end
    end, "primary")
    page.start:SetPoint("BOTTOMLEFT", 12, 10)
    page.start:Hide()

    local copy = UI.Panel(panel, width, height - top)
    copy:SetPoint("TOPLEFT", 0, -top)
    copy:SetFrameLevel(panel:GetFrameLevel() + 20)
    copy:EnableMouse(true)
    copy.box = UI.CopyBox(copy)
    copy.box:SetPoint("TOPLEFT", 12, -46); copy.box:SetSize(width - 36, height - top - 58)
    UI.Button(copy, "Close", 90, function() ShowCopy(false) end):SetPoint("TOPRIGHT", -10, -10)
    copy:Hide()
    page.copy = copy
    page.columns = { rail, results, side }

    page.empty = C.EmptyState(ctx, panel, { title = "Tests are not available", text = "" })
    page.empty:Hide()
end

UI.Tab{ id = "tests", label = "Tests", build = Build,
    show = function()
        local ok, why = Load()
        page.empty:SetShown(not ok)
        page.run:SetEnabled(ok); page.again:SetEnabled(false); page.stop:SetEnabled(false); page.runOne:SetShown(false); page.start:SetShown(false); ShowCopy(false)
        if ok then Draw() else page.empty:SetContent("Tests are not available", why) end
    end }
