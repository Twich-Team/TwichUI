-- Made-up cooldowns for previews and the Developer Lab: plain numbers on the live renderer. It reads nothing
-- about the game's cooldowns and saves nothing. It shows layout and motion, not the client's combat behavior.
local R = TwichUI
local Sample = {}
R.TimeflowSample = Sample

Sample.SCENARIOS = {
    { "several", "Several cooldowns" }, { "simultaneous", "Ready at the same time" }, { "overlap", "Crowded icons" },
    { "shortlong", "Short and long" }, { "reset", "A cooldown reset" }, { "charges", "Charges" },
    { "linger", "Temporal Linger" }, { "dock", "Ready dock" }, { "held", "Waiting to start" },
}
-- icons the client ships, so a preview works for any character
local ICONS = { "Spell_Holy_PrayerOfMendingtga", "Spell_Holy_PowerWordShield", "Spell_Holy_SearingLight",
    "Spell_Shadow_PsychicScream", "Spell_Magic_LesserInvisibilty", "Spell_Frost_WindWalkOn", "Spell_Holy_Restoration",
    "Spell_Nature_Lightning" }
local LANE = { "core", "defensive", "core", "utility", "utility", "core", "defensive", "utility" }

-- { seconds left, length, lane, ready, extra }
local SETS = {   -- plain scenario data, also read by the Developer Lab
    several = { { 3, 12 }, { 8, 30 }, { 14, 20 }, { 33, 60 }, { 87, 180 } },
    simultaneous = { { 3, 10 }, { 3, 10 }, { 3, 10 }, { 20, 30 } },
    overlap = { { 9, 30 }, { 10, 30 }, { 11, 30 }, { 12, 30 }, { 13, 30 }, { 40, 60 } },
    shortlong = { { 2, 6 }, { 5, 8 }, { 75, 90 }, { 280, 300 } },
    reset = { { 24, 30 }, { 50, 60 }, { 6, 12 } },
    charges = { { 6, 10, stacks = 1 }, { 26, 30, stacks = 0 }, { 45, 60 } },
    dock = { { 1.5, 15, ready = "dock" }, { 4, 20, ready = "dock" }, { 7, 30, ready = "dock" }, { 36, 45 } },
    linger = { { 1.45, 8 }, { 1.70, 10 }, { 1.65, 12 }, { 1.80, 14 } },
    held = { { 0, 30, held = true }, { 12, 30 }, { 44, 60 } },
}

Sample.SETS = SETS

-- Same demonstration on Canvas and both Studio rails. The third cooldown
-- bridges a short gap, the fourth catches the retracting filaments.
function Sample.LingerTimes(seconds, close)
    local specs = SETS.linger
    local third = .3 + specs[2][1] + math.min(.7, seconds*.5)
    local fourth = third + specs[3][1] + seconds + close*.49
    return {0, .3, third, fourth}, fourth + specs[4][1] + seconds + close + .95
end

local Methods = {}

-- tracked: optional catalog entries whose icons, lanes and ready behavior the sample borrows
function Sample.New(view, tracked)
    return setmetatable({ view = view, entries = {}, time = 0, tracked = tracked }, { __index = Methods })
end

function Methods:Entry(i, spec)
    local own = self.tracked and self.tracked[(i - 1) % math.max(1, #self.tracked) + 1]
    if own and i > #self.tracked then own = nil end
    return {
        key = "sample:" .. i, index = i, texture = own and own.icon or ("Interface\\Icons\\" .. ICONS[(i - 1) % #ICONS + 1]),
        lane = own and own.lane or LANE[(i - 1) % #LANE + 1], ready = spec.ready or (own and own.ready) or "pulse",
        countdown = not own or own.countdown, outline = own and own.outline, shadow = own and own.shadow, stacks = spec.stacks, length = spec[2], start = spec[1],
        state = spec.held and "held" or "riding", preview = spec[1],
    }
end

function Methods:Load(scenario)
    self.scenario = SETS[scenario] and scenario or "several"
    self.view:Clear()
    self.time, self.entries = 0, {}
    self.arrivals, self.cycle = nil, nil
    if self.scenario == "linger" then
        local style = self.view.style
        self.arrivals, self.cycle = Sample.LingerTimes(style and style.lingerDuration or 2, .42)
        self.cycle = math.ceil(self.cycle)
    end
    for i, spec in ipairs(SETS[self.scenario]) do
        local e = self:Entry(i, spec)
        self.entries[i] = e
        if self.arrivals then
            e.ready = "pulse"
            if i > 1 then e.state = "waiting" end
        end
        if e.state == "held" then self.view:Held(e)
        elseif e.state == "riding" then self.view:Ride(e) end
    end
    return self
end

-- steps the made-up clock; finished abilities complete once, wait, then start over
function Methods:Advance(elapsed)
    self.time = self.time + elapsed
    local view = self.view
    for i, e in ipairs(self.entries) do
        if self.arrivals then
            local at = self.arrivals[i]
            if e.state == "waiting" and self.time >= at then
                e.state, e.preview = "riding", e.start
                view:Ride(e)
            end
            if e.state == "riding" then
                e.preview = math.max(0, at + e.start - self.time)
                if e.preview == 0 then
                    e.state = "idle"
                    view:Idle(e)
                    if not self.seeking then view:Complete(e)
                    elseif view.BeginLinger then view:BeginLinger() end
                else view:Place(view.slots[e.key]) end
            end
        elseif e.state == "riding" then
            e.preview = e.preview - elapsed
            if self.scenario == "reset" and i == 1 and not e.wasReset and self.time > 3 then
                e.wasReset, e.preview = true, 8
            end
            if e.preview <= 0 then
                e.preview, e.state, e.rest = 0, "idle", e.ready == "dock" and 6 or 3
                view:Idle(e)
                view:Complete(e)
            else
                view:Place(view.slots[e.key])
            end
        elseif e.state == "idle" then
            e.rest = e.rest - elapsed
            if e.rest <= 0 then
                e.state, e.preview, e.wasReset = "riding", e.length, nil
                view:Ride(e)
            end
        end
    end
    view:Update(elapsed)
end

-- plays up to a moment, so a still picture can show it
function Methods:Seek(seconds)
    self:Load(self.scenario)
    local step = 0.05
    local p = self.arrivals and self.view.chronomancy
    local u = p and p.unfold
    if self.cycle then seconds = math.min(seconds,self.cycle) end
    self.seeking = true
    for _ = 1, math.floor(seconds / step + 0.5) do
        self:Advance(step)
        if u and u.animate and (u.target==1 or u.progress>0) then R.TimeflowUnfolding.Advance(p,step) end
    end
    self.seeking = nil
    if u then R.TimeflowUnfolding.Draw(p,self.view.frame,self.view.g) end
end
