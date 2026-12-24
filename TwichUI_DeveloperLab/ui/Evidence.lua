-- TwichUI Developer Lab: evidence. The report of the scenario on screen, to copy, keep or photograph.
local R = TwichUI
local DL = R.DevLab
local UI, W = DL.UI, DL.Window
local page, note, view = nil, nil, "run"
local summary, table_, suite

local Environment = DL.History.Environment

local function Text()
    local run = W.Run()
    if not run then return "Choose a scenario first." end
    if view == "json" then return DL.Export.Json(DL.Export.Evidence(run, Environment())) end
    return DL.Export.Text(run, Environment())
end

local function Ms(v) return v and ("%.2f ms"):format(v) or "-" end

local function Summary(status, title, detail)
    summary:Begin()
    summary:Row({ title }, { status = status, color = { "titleText" } })
    summary:Row({ detail }, { color = { "supportText" } })
    summary:Row({ Environment() }, { color = { "supportText" } })
    summary:Row({ DL.Export.DISCLAIMER }, { color = { "supportText" } })
    summary:End()
end

-- the scenario on screen: one row for each check
local function DrawRun()
    local run = W.Run()
    suite:Hide(); table_:Show()
    if not run then
        Summary("unknown", "No scenario chosen yet", "Open the Scenarios tab, or press All scenarios.")
        table_:Begin(); table_:End()
    else
        local s = run:Summary()
        local bad = s.failed > 0 or s.errors > 0
        Summary(bad and "bad" or s.waiting > 0 and "wait" or "ok", run.scenario.title,
            ("%d passed, %d failed, %d not reached, %d errors. Played %.1f of %.0f s."):format(s.passed, s.failed, s.waiting,
                s.errors, run.time, run.scenario.duration))
        table_:Begin()
        table_:Row({ "Time", "Check", "Result" }, { head = true })
        for i, c in ipairs(run.scenario.checks or {}) do
            local r = run.results[i]
            table_:Row({ ("%.1f s"):format(c.at), c.label, not r and "not reached" or r.ok and "passed" or ("got " .. r.got) },
                { status = not r and "wait" or r.ok and "ok" or "bad",
                    color = { "supportText", "bodyText", not r and "supportText" or r.ok and "success" or "error" } })
        end
        for _, e in ipairs(run.errors) do
            table_:Row({ ("%.1f s"):format(e.t), e.where, e.err }, { status = "bad", color = { "supportText", "error", "error" } })
        end
        table_:End()
    end
    page:Stack({ summary, table_ })
end

-- every scenario: one row each, clicking it opens the scenario
-- what the number above is made of, and anything that did not load
local function Counts(record)
    local recorded = 0
    for _, r in ipairs(record.results) do if r.id:find("^recording%.") then recorded = recorded + 1 end end
    local text = recorded > 0 and ((record.scenarios - recorded) .. " built in and " .. recorded .. " from your recordings. ") or ""
    local missing = record.notLoaded or {}
    if #missing > 0 then text = text .. "Not loaded: " .. table.concat(missing, "; ") .. ". " end
    return text
end

local function DrawSuite()
    local record = view == "suite" and DL.lastSuite
    if not record then return DrawRun() end
    table_:Hide(); suite:Show()
    Summary(record.problems == 0 and "ok" or "bad",
        record.problems == 0 and ("All " .. record.scenarios .. " scenarios passed")
            or (record.problems .. " of " .. record.scenarios .. " scenarios have problems"),
        Counts(record) .. "Saved at " .. record.at .. ". /reload writes it to disk.")
    suite:Begin()
    suite:Row({ "Scenario", "Passed", "Failed", "Not reached", "Errors", "Logic time", "Worst step", "Memory" }, { head = true })
    for _, r in ipairs(record.results) do
        local ok = r.failed == 0 and r.errorCount == 0 and r.notReached == 0
        local p = r.perf or {}
        local def = DL.scenarios[r.id]
        suite:Row({ def and def.title or r.id, tostring(r.passed), tostring(r.failed), tostring(r.notReached),
            tostring(r.errorCount), Ms(p.logicMs), Ms(p.maxTickMs), p.memoryKB and ("%.0f KB"):format(p.memoryKB) or "not measured" },
            { status = ok and "ok" or "bad",
                color = { "bodyText", "bodyText", r.failed > 0 and "error" or "supportText",
                    r.notReached > 0 and "warning" or "supportText", r.errorCount > 0 and "error" or "supportText" },
                click = def and function() W.Show("scenarios"); W.Select(r.id); W.ToEnd() end })
    end
    suite:End()
    page:Stack({ summary, suite })
end

local function Refresh()
    if view == "text" or view == "json" then page:ShowText(Text()) return end
    page:ShowCards()
    DrawSuite()
end

local function Saved()
    TwichUIDeveloperLabDB = type(TwichUIDeveloperLabDB) == "table" and TwichUIDeveloperLabDB or {}
    TwichUIDeveloperLabDB.evidence = TwichUIDeveloperLabDB.evidence or {}
    return TwichUIDeveloperLabDB.evidence
end

function DL.SaveEvidence()
    local run = W.Run()
    if not run then return false end
    local list = Saved()
    list[#list + 1] = DL.Export.Json(DL.Export.Evidence(run, Environment()))
    while #list > 20 do table.remove(list, 1) end
    return true, #list
end

function DL.RunAll()
    local _, _, _, record = DL.History.Suite(Environment())
    DL.lastSuite, view = record, "suite"
    Refresh()
end

UI.Tab{ id = "evidence", label = "Evidence",
    build = function(panel)
        local x = 0
        local function Add(label, w, fn, variant)
            local b = UI.Button(panel, label, w, fn, variant)
            b:SetPoint("TOPLEFT", x, 0)
            x = x + w + 6
            return b
        end
        Add("All scenarios", 130, function() DL.RunAll() end, "primary")
        Add("This scenario", 130, function() view = "run"; Refresh() end)
        Add("Run to end", 110, function()
            if W.Run() then W.Run():Finish(); DL.History.Check(W.Run()) end
            view = "run"; Refresh()
        end)
        Add("Text report", 110, function() view = "text"; Refresh(); page.box:SelectAll(); note:SetText("Ctrl+C copies.") end)
        Add("JSON", 80, function() view = "json"; Refresh(); page.box:SelectAll(); note:SetText("Ctrl+C copies.") end)
        Add("Screenshot", 110, function()
            if not Screenshot then note:SetText("Not on this client.") return end
            note:SetText("")
            Screenshot()   -- the client writes it to its Screenshots folder
        end)
        Add("Keep JSON", 110, function()
            local ok, n = DL.SaveEvidence()
            note:SetText(ok and (n .. " kept. /reload writes it to disk.") or "Nothing to keep.")
        end)
        note = UI.Text(panel, "", "supporting", "supportText", 12)
        note:SetPoint("TOPLEFT", x + 8, -7)
        page = UI.Page(panel, 40)
        local w = page.width
        summary = UI.Card(page.content, "Result", w, { { 36, w - 60 } })
        table_ = UI.Card(page.content, "Checks", w, { { 36, 80 }, { 124, 560 }, { 700, w - 720 } })
        suite = UI.Card(page.content, "Scenarios", w, { { 36, 380 }, { 430, 80 }, { 520, 80 }, { 610, 110 }, { 730, 80 },
            { 830, 140 }, { 990, 140 }, { 1150, 140 } })
    end,
    show = function() note:SetText(""); Refresh() end }
