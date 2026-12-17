-- Development companion. Keep public chart IDs and aggregate evidence only.
local A = TwichUI.Adventure
if not A or not A.DungeonPosition then return end
local P = A.DungeonPosition
local Plain = A.Ids.Plain
local clock = GetTimePreciseSec or GetTime
local frame = CreateFrame("Frame")
local evidence, current, ticker, contextTimer
local MAX_FACTS, MAX_REPORTS = 160, 4
local observer = {}
A.NavigationEvidence = observer

local function Count(key)
    if not evidence then return end
    if current then key = current.id .. "." .. key end
    local old = evidence.facts[key]
    if not old and evidence.keys >= MAX_FACTS then
        evidence.dropped = evidence.dropped + 1
        return
    end
    if not old then evidence.keys = evidence.keys + 1 end
    evidence.facts[key] = (old or 0) + 1
end

local function ErrorCount()
    local grab = BugGrabber
    if not (grab and grab.GetDB and grab.GetSessionId) then return end
    local ok, count = pcall(function()
        local session, n = grab:GetSessionId(), 0
        for _, err in ipairs(grab:GetDB() or {}) do
            if err.session == session and type(err.message) == "string" and err.message:find("!!!TwichUI", 1, true) then
                n = n + (tonumber(err.counter) or 1)
            end
        end
        return n
    end)
    if ok then return count end
end

local function FloorID(id)
    id = Plain(id)
    if type(id) == "number" and id > 0 and id < 100000000 and id % 1 == 0 then return tostring(id) end
end

local function ObserveFloor(source, id)
    local floor = FloorID(id)
    if not floor then return end
    local last = current.floors[source]
    if last ~= floor then
        Count(source .. ".floor." .. floor)
        if last then Count(source .. ".transition." .. last .. "-" .. floor) end
        current.floors[source] = floor
    end
end

local function Sample()
    if not current or not A.active then return end
    local started = clock()
    local sample = P.Snapshot()
    local reused = sample.instance == current.id and sample.timestamp and GetTime() - sample.timestamp < 15
    if not reused then sample = P.Read(nil, true) end
    local duration = (clock() - started) * 1000
    evidence.reads = evidence.reads + 1
    evidence.readMS = evidence.readMS + duration
    evidence.maxMS = math.max(evidence.maxMS, duration)
    local fps = Plain(GetFramerate and GetFramerate())
    if type(fps) == "number" and fps > 0 and fps < 10000 then
        evidence.minFPS = math.min(evidence.minFPS or fps, fps)
    end
    if sample.instance ~= current.id then return end
    Count(reused and "sample.shared" or "sample.direct")
    Count("position." .. sample.status)
    Count("facing." .. (sample.facing and "available" or "unavailable"))
    if sample.headingRead then Count("heading-api." .. sample.headingRead) end
    Count("restriction." .. (sample.restriction or "none") .. "." .. (sample.restrictionState or "unspecified"))
    if sample.reason then Count("reason." .. sample.reason) end
    if sample.mapRead then Count("ui-map." .. sample.mapRead) end
    if sample.chartRead then Count("exact-charts." .. sample.chartRead) end
    if sample.worldRead then Count("world." .. sample.worldRead) end
    local floor = P.MatchFloor(sample, current.bindings)
    local reported = P.ReportedFloor(sample, current.bindings)
    Count(floor and "floor.projected" or reported and "floor.metadata" or "floor.unavailable")
    ObserveFloor("projected", floor)
    ObserveFloor("minimap", reported or sample.nativeFloor)
    if sample.status == "live" and not floor then
        Count(#current.bindings == 0 and "binding.missing" or "binding.no-unique-projection")
    end
end

function observer.Marker(view, floor, marker, canvas, x, y, facing)
    if not current or (view ~= "journal" and view ~= "tank") or not canvas:IsVisible() then return end
    ObserveFloor(view, floor)
    if not x or not y then
        Count(view .. (marker:IsShown() and ".marker.unexpected" or ".marker.no-point"))
        return
    end
    local point, relative, corner, dx, dy = marker.anchor:GetPoint()
    local expectedHeading = facing ~= nil
    local aligned = point == "CENTER" and relative == canvas and corner == "TOPLEFT"
        and type(dx) == "number" and type(dy) == "number"
        and math.abs(dx - x * canvas:GetWidth()) < .5 and math.abs(dy + y * canvas:GetHeight()) < .5
    local correct = marker:IsVisible() and aligned and marker.arrow:IsVisible() == expectedHeading
        and marker.dot:IsVisible() == not expectedHeading and marker.ring:IsVisible() == not expectedHeading
    if correct and expectedHeading and marker.arrow.GetRotation then
        local drawn = marker.arrow:GetRotation()
        correct = type(drawn) == "number" and math.abs(math.sin((drawn - facing) / 2)) < .001
    end
    Count(view .. (correct and ".marker.aligned" or ".marker.mismatch"))
end

function observer.Route(source, from, to)
    if not current then return end
    if source ~= "position" and source ~= "floor" and source ~= "boss" and source ~= "manual" then return end
    Count("route." .. source .. (to > from and ".advance" or ".back"))
end

function observer.RouteStarted()
    if current then Count("route.started") end
end

function observer.Encounter(instance, matched, completed)
    if current and current.id == instance then
        Count(matched and "encounter.recognized" or "encounter.unmatched")
        if completed then Count("history.completion-marked") end
    end
end

function observer.Finished(instance, state)
    if current and current.id == instance then Count("history.finalized." .. state) end
end

local function FinishContext()
    if ticker then ticker:Cancel(); ticker = nil end
    if current then
        local after = ErrorCount()
        if after and current.errors then
            evidence.errors = evidence.errors + math.max(0, after - current.errors)
            evidence.errorSessions = evidence.errorSessions + 1
        end
        current = nil
    end
end

local function Context()
    contextTimer = nil
    local ctx = A.active and A.Runs.ReadInstance()
    local id = ctx and ctx.inside and FloorID(ctx.instance)
    if not id then FinishContext(); return end
    if not current or current.id ~= ctx.instance then
        FinishContext()
        evidence = evidence or { facts = {}, keys = 0, dropped = 0, reads = 0, readMS = 0, maxMS = 0,
            errors = 0, errorSessions = 0 }
        local inst = A.Content.ForInstance(ctx.instance, ctx.name)
        local data, overhead
        if inst then
            local chart, _, _, _, fallback = A.Journal.MapPresentation(inst)
            data, overhead = chart, fallback
        end
        current = { id = ctx.instance, floors = {}, errors = ErrorCount(),
            bindings = P.FloorBindings(ctx.instance, data and data.floors or overhead and { overhead }) }
        Count("visits")
        ticker = C_Timer.NewTicker(15, Sample)
    end
    Sample()
end

local function Save()
    FinishContext()
    if not evidence then return end
    local version, build = GetBuildInfo()
    local lines = {
        "TWICHUI-TESTLAB REPORT schema 1",
        ("Forever %s build %s · passive navigation"):format(version, build),
        ("Reads %d · mean %.3f ms · max %.3f ms · minimum sampled FPS %s"):format(evidence.reads,
            evidence.readMS / math.max(evidence.reads, 1), evidence.maxMS, evidence.minFPS and ("%.1f"):format(evidence.minFPS) or "unavailable"),
        "New TwichUI errors from BugGrabber: " .. (evidence.errorSessions > 0 and evidence.errors or "unavailable"),
        "Marker checks cover visible UI state and anchoring, not on-screen pixels.",
        "Suppressed new fact keys: " .. evidence.dropped,
    }
    local keys = {}
    for key in pairs(evidence.facts) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do lines[#lines + 1] = ("%s=%d"):format(key, evidence.facts[key]) end
    local report = table.concat(lines, "\n")
    local previous = TwichUITestLabPassiveDB
    if type(previous) == "table" and type(previous.schema) == "number" and previous.schema > 2 then return end
    local reports = { { finishedAt = time(), suite = "navigation-passive",
        reportHex = report:gsub(".", function(byte) return ("%02x"):format(byte:byte()) end) } }
    if type(previous) == "table" and previous.schema == 2 and type(previous.reports) == "table" then
        for i = 1, MAX_REPORTS - 1 do
            local row = previous.reports[i]
            if type(row) == "table" and row.suite == "navigation-passive"
                and type(row.finishedAt) == "number" and row.finishedAt > 0 and row.finishedAt % 1 == 0
                and type(row.reportHex) == "string" and #row.reportHex <= 32000
                and #row.reportHex % 2 == 0 and not row.reportHex:find("[^a-f0-9]") then
                reports[#reports + 1] = { finishedAt = row.finishedAt, suite = row.suite, reportHex = row.reportHex }
            end
        end
    end
    TwichUITestLabPassiveDB = { schema = 2, reports = reports }
    evidence = nil
end

frame:SetScript("OnEvent", function(_, event, addon)
    if event == "PLAYER_LOGOUT" then Save(); return end
    if event == "PLAYER_LEAVING_WORLD" then
        if contextTimer then contextTimer:Cancel(); contextTimer = nil end
        FinishContext()
        return
    end
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if current and Plain(addon) == "!!!TwichUI" then Count("actions.blocked") end
        return
    end
    if not contextTimer then contextTimer = C_Timer.NewTimer(.5, Context) end
end)
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT", "ZONE_CHANGED_NEW_AREA",
    "ZONE_CHANGED_INDOORS", "PLAYER_REGEN_ENABLED", "ENCOUNTER_END", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
    frame:RegisterEvent(event)
end
