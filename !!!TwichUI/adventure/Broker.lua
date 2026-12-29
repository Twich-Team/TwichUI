-- Adventure Center: an optional LibDataBroker source, "TwichUI Readiness". TwichUI does not bundle LibDataBroker: the
-- object is made only when another addon provides it, and everything works without it.
local R = TwichUI
local A = R.Adventure
local B = {}
A.Broker = B

local NAME = "TwichUI Readiness"
local obj

local function Check()
    local _, profile, suggested = A.Readiness.Current()
    return profile, suggested, A.Readiness.Evaluate(profile)
end

local function Text()
    if not A.active then return "Adventure Center off" end
    local profile, _, e = Check()
    if not profile then return "Readiness unavailable" end
    local state, _, percent = A.UI.ReadinessState(e)
    if (e.unknownRequired or 0) > 0 then return state end
    if not percent then return profile.name end
    return percent .. "% ready" .. (#e.withdraw > 0 and (" · bank " .. #e.withdraw) or "")
        .. (#e.shop > 0 and (" · short " .. #e.shop) or "")
end

local function Tooltip(tip)
    tip:AddLine("Adventure Readiness", 1, 1, 1)
    if not A.active then tip:AddLine("Adventure Center is turned off.", .7, .7, .7) return end
    local profile, suggested, e = Check()
    if not profile then tip:AddLine("Readiness unavailable.", .7, .7, .7) return end
    tip:AddLine(A.UI.Plain(profile.name) .. (suggested and " · automatic" or ""), .86, .70, .40)
    local unknown = e.unknownRequired or 0
    if unknown > 0 then
        local state, color = A.UI.ReadinessState(e)
        tip:AddLine(state .. " · " .. unknown .. " required unavailable", unpack(color))
    end
    for _, row in ipairs(e.rows) do
        if row.status ~= "ready" then
            local name = A.UI.ItemName(row.item, row.name)
            local what = row.unconfirmed and "item unconfirmed" or row.status == "withdraw" and ("withdraw " .. row.withdraw) or row.status == "acquire" and ("acquire " .. row.deficit)
                or row.deficit and (row.bankPartial and ("up to " .. row.deficit .. " short · incomplete bank") or ("short " .. row.deficit .. " · bank unknown"))
                or "unknown"
            tip:AddDoubleLine(A.UI.Plain(name), what, .85, .80, .70, .85, .80, .70)
        end
    end
    for _, c in ipairs(e.checks) do
        if not c.ok and not c.info then tip:AddDoubleLine(A.UI.Plain(c.label), c.unknown and "unknown" or "not yet", .85, .80, .70, .85, .80, .70) end
    end
    local bank = A.Readiness.Bank()
    tip:AddLine(bank.age and ("Bank read " .. A.UI.Ago(time() - bank.age) .. (bank.stale and " · may be out of date" or ""))
        or "Open your bank to record its supplies.", .72, .66, .57)
    tip:AddLine("Click: open Readiness", .8, .7, .3)
end

function B.Refresh()
    if not obj then
        local LDB = LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)
        if not LDB then B.UpdateTracker(); return end
        obj = LDB:NewDataObject(NAME, {
            type = "data source", label = "Readiness", icon = R.PATH .. [[media\adventure\broker-readiness.tga]], text = "Readiness",
            OnClick = function() A.Toggle("readiness") end,
            OnTooltipShow = Tooltip,
        })
    end
    local ldb = LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)
    if ldb then B.RefreshTracker(ldb) end
    B.Update()
end
function B.Update()
    B.UpdateTracker()
    if not obj then return end
    local ok, text = pcall(Text)
    obj.text = ok and text or "Readiness"
end
function B.Exists() return obj ~= nil end

R:On("ADDON_LOADED", function(name) if not obj and LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true) then B.Refresh() end end)

-- Native LDB text stays usable on hosts that do not parse texture escapes.
-- Hosts can opt into trackerState/hidden and CreateTrackerView for the fully painted feed.
local L, S, UI = A.TrackerLayout, A.Store, A.UI
local tracker, trackerTicker, painted
local trackerViews = setmetatable({}, { __mode = "k" })
local trackerName = "TwichUI Dungeon Tracker"
local hostLabels = { nextBoss = "Next boss", deaths = "Deaths", wipes = "Wipes", xp = "XP",
    quests = "Quests", loot = "Loot", wish = "Wishlist" }
local function Texture(path, size)
    return ("|T%s:%d:%d|t"):format(path, size, size)
end

function B.TrackerText(layout, data, rich)
    local rows, lines = L.Rows(layout), {}
    local progressShown
    for i = 1, 4 do
        local row, segments = rows[i], { Left = {}, Center = {}, Right = {} }
        for _, part in ipairs(row or {}) do
            local id = part.id
            local value = id ~= "map" and L.Value(id, data) or nil
            local icon = L.BY_ID[id][4]
            local size = math.floor(part.size * .14)
            if rich and id == "bar" and data.required > 0 then
                local filled = math.min(8, math.floor(8 * data.killed / data.required + .5))
                value = "|cffe0b05c" .. ("■"):rep(filled) .. "|r" .. ("□"):rep(8 - filled)
            elseif rich and id == "portraits" and #data.bosses > 0 then
                local portraits = {}
                for j = 1, math.min(part.count, #data.bosses) do
                    portraits[#portraits + 1] = Texture(data.bosses[j].kill and UI.DONE or UI.TODO, size)
                end
                if #data.bosses > part.count then portraits[#portraits + 1] = "+" .. (#data.bosses - part.count) end
                value = table.concat(portraits, " ")
            elseif rich and part.icon and icon then
                value = (value or id == "emblem") and Texture(icon, size) .. (value and " " .. value or "") or nil
            end
            if value then
                local label = part.label and id ~= "name" and L.BY_ID[id][2]
                    or (not rich or not part.icon) and hostLabels[id]
                local group = segments[part.align or layout.align]
                group[#group + 1] = { text = (label and label .. " " or "") .. value,
                    progress = not rich and (id == "bosses" or id == "bar" or id == "portraits") }
            end
        end
        local ordered = {}
        for _, alignment in ipairs(L.ALIGN) do
            for _, segment in ipairs(segments[alignment]) do
                if not segment.progress or not progressShown then
                    ordered[#ordered + 1] = segment.text
                    if segment.progress then progressShown = true end
                end
            end
        end
        if #ordered > 0 then lines[#lines + 1] = table.concat(ordered, " · ") end
    end
    return #lines > 0 and table.concat(lines, "  /  ") or "Dungeon Tracker"
end

local function ActiveRun()
    if not S.Get("trackerBrokerShown") then return end
    return L.Current()
end

function B.TrackerState()
    local run = ActiveRun()
    if run then return "running", run end
    if A.active and S.Get("trackerBrokerShown") and S.Get("trackerBrokerOutside") then return "idle" end
    return "hidden"
end

local function TrackerTooltip(tip)
    tip:AddLine("Dungeon Tracker", 1, 1, 1)
    local run = ActiveRun()
    if run then
        local data = A.Tracker.Snapshot(run)
        tip:AddLine(B.TrackerText(L.Get("broker"), data, S.Get("trackerBrokerRich")), .94, .86, .68, true)
        for _, row in ipairs(data.bosses) do
            tip:AddDoubleLine(UI.Plain(row.boss.name), row.kill and "Defeated" or "Pending")
        end
        if data.route and data.routeNote then tip:AddLine(data.routeNote, .83, .77, .67, true) end
        tip:AddLine("Click to open this dungeon in the Adventure Journal.", .8, .7, .3, true)
    else
        tip:AddLine("No tracked dungeon or raid in progress.", .83, .77, .67)
        tip:AddLine("Click to open Tracker settings.", .8, .7, .3)
    end
end

local function PaintTrackerHost(host, frame, timerOnly)
    if timerOnly then
        if host.rendered == frame then host.view:SetElapsed(frame.data.time) end
        return
    end
    if host.rendered == frame then return end
    host.rendered = frame
    host:SetShown(frame.state ~= "hidden")
    if frame.state == "hidden" then return end
    host.view:SetShown(frame.data ~= nil)
    host.idle:SetShown(frame.data == nil)
    local width, height = 124, 17
    if frame.data then width, height = host.view:Paint(frame.layout, frame.data, 600) end
    host:SetSize(width + 18, height + 14)
    host:SetScale(S.Get("trackerBrokerScale"))
    L.Backdrop(host.face, S.Get("trackerBrokerOpacity") / 100)
end

local function TrackerFrame(state, run)
    return { state = state, run = run, layout = run and L.Get("broker"), data = run and A.Tracker.Snapshot(run) }
end

function B.CreateTrackerView(parent)
    local host = CreateFrame("Frame", nil, parent)
    host.face = R.CraftLook.PanelFace(host, "walnut")
    host.view = L.View(host)
    host.view:SetPoint("TOPLEFT", 9, -7)
    host.idle = UI.Text(host, 13)
    host.idle:SetPoint("CENTER")
    host.idle:SetText("No active dungeon")
    function host:RefreshTracker()
        local state, run = B.TrackerState()
        local frame = painted and painted.state == state and painted.run == run and painted or TrackerFrame(state, run)
        PaintTrackerHost(self, frame)
    end
    trackerViews[host] = true
    host:RefreshTracker()
    return host
end

local function TrackerTick() B.UpdateTracker(true) end

-- Native consumers share the broker snapshot and its single elapsed-time ticker,
-- even when no external LibDataBroker host is installed.
local observers = {}
local function Tick(enabled)
    if enabled and not trackerTicker and C_Timer and C_Timer.NewTicker then
        trackerTicker = C_Timer.NewTicker(1, TrackerTick)
    elseif not enabled and trackerTicker then
        trackerTicker:Cancel()
        trackerTicker = nil
    end
end

function B.ObserveTracker(listener, independent)
    observers[listener] = independent and "run" or true
    B.UpdateTracker()
    return function()
        if not observers[listener] then return end
        observers[listener] = nil
        if not next(observers) then B.UpdateTracker() end
    end
end

function B.UpdateTracker(timerOnly)
    local observing = next(observers) ~= nil
    if not tracker and not observing then Tick(false); painted = nil; return end
    local state, run = B.TrackerState()
    local shared = run
    if not shared and A.active then
        for _, mode in pairs(observers) do if mode == "run" then shared = L.Current(); break end end
    end
    timerOnly = timerOnly == true and shared ~= nil and shared.state == "active"
        and painted and painted.run == shared and painted.state == state
    if timerOnly then
        painted.data.time = UI.Duration(A.Runs.Elapsed(shared))
    else
        painted = TrackerFrame(state, shared)
    end
    local hostFrame = run == shared and painted or TrackerFrame(state, nil)
    for host in pairs(trackerViews) do PaintTrackerHost(host, hostFrame, timerOnly and hostFrame == painted) end
    local _, timer
    if run then _, timer = L.Index(painted.layout, "time") end
    Tick(shared and shared.state == "active" and (observing or (timer and timer.visible)))
    for listener, mode in pairs(observers) do
        local data = (mode == "run" or run) and painted.data or nil
        local ok, err = pcall(listener, data)
        if not ok then R.Fault("Adventure tracker observer", err) end
    end
    if not tracker then return end
    local oldState, oldText, oldRich = tracker.trackerState, tracker.text, tracker.richText
    tracker.trackerState = state
    tracker.hidden = state == "hidden"
    if run then
        local layout, data = painted.layout, painted.data
        tracker.text = B.TrackerText(layout, data)
        tracker.richText = S.Get("trackerBrokerRich") and B.TrackerText(layout, data, true) or tracker.text
    else
        tracker.text = state == "idle" and "No active dungeon" or ""
        tracker.richText = tracker.text
    end
    -- LDB only notifies hosts when an attribute changes. A painted view can change
    -- its layout, appearance or encounter portraits while its published text stays the same.
    if not timerOnly and next(trackerViews) and state ~= "hidden"
        and oldState == state and oldText == tracker.text and oldRich == tracker.richText then
        tracker.viewRevision = (tracker.viewRevision or 0) + 1
    end
end

function B.RefreshTracker(ldb)
    if not tracker then
        tracker = ldb:NewDataObject(trackerName, {
            type = "data source", label = "Dungeon Tracker", icon = UI.Art("tracker", 16), text = "",
            OnTooltipShow = TrackerTooltip,
            OnClick = function()
                local run = ActiveRun()
                local inst = run and A.Runs.Content(run)
                if inst then A.Open("journal", { instance = inst.id })
                elseif R.OpenSettings then R:OpenSettings("adventureTracker") end
            end,
            CreateTrackerView = B.CreateTrackerView,
        })
    end
    B.UpdateTracker()
end

function B.TrackerExists() return tracker ~= nil end

S.OnChange("trackerBroker", function(key)
    if key ~= "trackerBrokerCustomLayout" and key:find("^trackerBroker") then B.UpdateTracker() end
end)
