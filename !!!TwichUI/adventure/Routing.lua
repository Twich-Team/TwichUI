local R = TwichUI
local A = R.Adventure
local Routing = {}
A.Routing = Routing

local RAGEFIRE, FLOOR = 389, 213
local stops = {
    { "Oggleflint", "Take the right-hand branch into the trogg caves. Check nearby for the lost satchel if it is in your quest log." },
    { "Taragaman the Hungerer", "Continue into the open lava cavern. Give the tank room to recover from knockback." },
    { "Jergosh the Invoker", "Head to the lower Searing Blade chamber and clear room before pulling the warlock." },
    { "Bazzalan", "Look for the ramp beside Jergosh's chamber. Your group can take these last two bosses in either order." },
}
local STEP_SECONDS = 3
local CUE = { pull = "Pull", boss = "Boss", quest = "Quest", transition = "Floor change", passage = "Passage", drop = "Drop",
    turn = "Turn", jump = "Jump", optional = "Optional", start = "Start", finish = "Finish" }
Routing.PANEL_WIDTH = 244
Routing.RAGEFIRE_FLOOR = FLOOR

function Routing.Finite(value)
    value = A.Ids.Plain(value)
    -- Forever can compare a NaN as equal to itself. Inspect its numeric representation before comparing it.
    return type(value) == "number" and tostring(value):find("^[%d%.eE%+%-]+$") ~= nil
end

local function Unit(value)
    return Routing.Finite(value) and value >= 0 and value <= 1
end

function Routing.Available(inst, floor)
    return floor == FLOOR and inst and inst.id == RAGEFIRE and A.Content.IsAvailable(inst)
end

local function ReadPins(floor)
    local pins = {}
    if not (C_EncounterJournal and C_EncounterJournal.GetEncountersOnMap) then return pins end
    local ok, list = pcall(C_EncounterJournal.GetEncountersOnMap, floor)
    if not ok or type(A.Ids.Plain(list)) ~= "table" then return pins end
    for i = 1, math.min(#list, 64) do
        local pin = A.Ids.Plain(list[i])
        if type(pin) == "table" then
            local id, x, y = A.Ids.Plain(pin.encounterID), A.Ids.Plain(pin.mapX), A.Ids.Plain(pin.mapY)
            if Routing.Finite(id) and id > 0 and id % 1 == 0 and Unit(x) and Unit(y) then
                -- Omit ambiguity if the client lists an encounter at more than one entrance.
                local previous = pins[id]
                if previous == nil then pins[id] = { x, y }
                elseif previous and (previous[1] ~= x or previous[2] ~= y) then pins[id] = false end
            end
        end
    end
    return pins
end

function Routing.Guide(inst, floor)
    if not Routing.Available(inst, floor) then return end
    local pins, steps, count = ReadPins(floor), {}, 0
    for index, stop in ipairs(stops) do
        local boss = A.Content.Boss(inst, stop[1])
        if not boss then return end
        local pin = pins[boss.referenceEncounter]
        if pin then count = count + 1 end
        steps[index] = { name = boss.name, boss = boss.key, note = stop[2], pin = pin }
    end
    return steps, count
end

function Routing.DefaultFloor(inst)
    local route = A.RouteData and A.RouteData.Get(inst)
    return route and route.floors[1] or Routing.Available(inst, FLOOR) and FLOOR or nil
end

function Routing.Supports(inst, floor)
    if Routing.Available(inst, floor) then return true end
    local route = A.RouteData and A.RouteData.Get(inst)
    if route then
        if route.textOnly then return true end
        for _, id in ipairs(route.floors) do if id == floor then return true end end
    end
    return false
end

function Routing.DefaultMode(inst)
    local choices = A.RouteData and A.RouteData.MappedChoices and A.RouteData.MappedChoices(inst)
    for _, choice in ipairs(choices or {}) do
        if not choice.optional then return "mapped:" .. choice.id end
    end
    return "prebuilt"
end

function Routing.Plan(inst, includeDetours, mode)
    local mapped = type(mode) == "string" and mode:match("^mapped:(.+)$")
    local route
    if mapped then route = A.RouteData.Mapped(inst, mapped)
    else route = A.RouteData and A.RouteData.Get(inst) end
    if not route then return end
    local pins, steps, bosses = {}, {}, {}
    for _, boss in ipairs(inst.bosses) do bosses[boss.key] = boss end
    for _, point in ipairs(route.steps) do
        if point.kind ~= "quest" or not point.optional or includeDetours ~= false then
            if not mapped and point.floor and point.boss and not point.pin then
                local boss = bosses[point.boss]
                if boss then
                    pins[point.floor] = pins[point.floor] or ReadPins(point.floor)
                    point.pin = pins[point.floor][boss.referenceEncounter] or nil
                    if point.pin then point.pinSource = "client" end
                end
            end
            steps[#steps + 1] = point
        end
    end
    route.steps = steps
    return route
end

function Routing.Cue(kind) return CUE[kind] end

function Routing.Instructions(inst, floor, mode, includeDetours)
    local recorder = A.RouteRecording
    local recordedFloor = recorder and recorder.Floor(inst)
    local saved = recordedFloor and recordedFloor == floor and mode == "recorded"
        and recorder.Get(inst.instance, recordedFloor)
    if saved then
        local steps = {}
        for index, point in ipairs(saved.points) do
            steps[index] = { name = "Stop " .. index, note = point.note or "Continue to the marked stop.",
                pin = { point.x, point.y }, source = point.source }
        end
        return steps, "Recorded route"
    end
    if mode == "recorded" then return end
    if mode ~= "guide" then
        local plan = Routing.Plan(inst, includeDetours, mode)
        if plan then return plan.steps, plan.title, plan.landmarkFloor end
        if mode == "prebuilt" or type(mode) == "string" and mode:find("^mapped:") then return end
    end
    if not Routing.Available(inst, floor) then return end
    return Routing.Guide(inst, floor), "Suggested boss order"
end

function Routing.CheckpointMatches(point, saved, landmarkFloor)
    return point.name == saved.name and point.kind == saved.kind and
        (point.floor == saved.floor or saved.floor == nil and landmarkFloor ~= nil and point.floor == landmarkFloor)
end

function Routing.NewPanel(parent, canvas, openBoss)
    local UI = A.UI
    local panel = UI.Panel(parent, "walnut")
    panel:SetWidth(Routing.PANEL_WIDTH)
    panel:Hide()
    panel.rows, panel.pins, panel.step, panel.count = {}, {}, 1, 0

    local function Text(size, top, height, color, title)
        local text = UI.Text(panel, size, title, color, true)
        text:SetPoint("TOPLEFT", 12, -top)
        text:SetWidth(Routing.PANEL_WIDTH - 24); text:SetHeight(height)
        text:SetJustifyV("TOP")
        return text
    end
    Text(17, 11, 22, UI.IVORY, true):SetText("Suggested boss order")
    panel.mapStatus = Text(13, 36, 34, UI.MUTED)
    panel.note = Text(14, 215, 77, UI.IVORY)
    panel.detailButton = UI.Button(panel, "View encounter", 12, 296, Routing.PANEL_WIDTH - 24, 26, function()
        if panel.steps then openBoss(panel.steps[panel.step].boss) end
    end)

    local function Stop(self)
        self.playing = false
        self:SetScript("OnUpdate", nil)
        self.play:SetText("Play")
    end
    local function Select(self, index, automatic)
        if not self.steps then return end
        self.step = math.max(1, math.min(index, #self.steps))
        for i, row in ipairs(self.rows) do
            local active = i == self.step
            row:Select(active)
            self.pins[i]:Select(active)
        end
        UI.Set(self.note, self.steps[self.step].note)
        self.back:SetEnabled(self.step > 1)
        self.next:SetEnabled(self.step < #self.steps)
        if not automatic or self.step == #self.steps then Stop(self) end
    end

    panel.back = UI.Button(panel, "Back", 12, 181, 64, 26, function() Select(panel, panel.step - 1) end)
    panel.play = UI.Button(panel, "Play", 84, 181, 76, 26, function()
        if panel.playing then Stop(panel); return end
        if not panel.steps then return end
        if panel.step == #panel.steps then Select(panel, 1) end
        panel.playing = true
        panel.play:SetText("Pause")
        local passed = 0
        panel:SetScript("OnUpdate", function(self, elapsed)
            passed = passed + elapsed
            if passed < STEP_SECONDS then return end
            passed = 0
            Select(self, self.step + 1, true)
        end)
    end, "confirmation")
    panel.next = UI.Button(panel, "Next", 168, 181, 64, 26, function() Select(panel, panel.step + 1) end)
    for i = 1, #stops do
        local function Jump() Select(panel, i) end
        panel.rows[i] = UI.Segment(panel, "", 12, 68 + (i - 1) * 27, Routing.PANEL_WIDTH - 24, Jump)
        panel.pins[i] = UI.Segment(canvas, tostring(i), nil, nil, 46, Jump)
        panel.pins[i]:SetHeight(39)
        R.CraftLook.Font(panel.pins[i].text, 19, true)
        UI.Tip(panel.pins[i], function() return panel.steps and panel.steps[i].name end)
        panel.pins[i]:Hide()
    end
    panel:SetScript("OnHide", function(self)
        Stop(self)
        for _, pin in ipairs(self.pins) do pin:Hide() end
    end)

    function panel:ShowGuide(inst, floor)
        if not self.steps then
            self.steps, self.count = Routing.Guide(inst, floor)
            if not self.steps then return false end
            UI.Set(self.mapStatus, self.count > 0 and ("%d of %d boss markers from Forever"):format(self.count, #self.steps)
                or "Boss markers unavailable in the game client.")
            for i, step in ipairs(self.steps) do UI.Set(self.rows[i].text, ("%d. %s"):format(i, step.name)) end
            Select(self, 1)
        end
        for i, step in ipairs(self.steps) do
            local pin = self.pins[i]
            if step.pin then
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", canvas, "TOPLEFT", step.pin[1] * canvas:GetWidth(), -step.pin[2] * canvas:GetHeight())
            end
            pin:SetShown(step.pin and true or false)
        end
        self:Show()
        return true
    end

    function panel:CloseGuide()
        self:Hide()
        self.steps, self.step, self.count = nil, 1, 0
    end
    return panel
end
