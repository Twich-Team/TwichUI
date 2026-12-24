-- TwichUI Developer Lab: Timeflow. The sample player the settings preview uses (timeflow/Sample.lua) runs on the Lab's
-- clock; here it draws into a listener, and the stage draws the same thing with the production renderer. Sample data
-- only: the client's own cooldowns and their hidden values are what only the game can show.
local R = TwichUI
local DL = R.DevLab

local function New(run)
    local Sample = assert(R.TimeflowSample, "Timeflow sample player is not loaded")
    local self = { completed = {}, riding = 0 }
    local heard = { slots = {} }
    function heard:Clear() end
    function heard:Ride(e) self.slots[e.key] = e end
    function heard:Held(e) self.slots[e.key] = e end
    function heard:Idle() end
    function heard:Place() end
    function heard:Update() end
    local completed = self.completed
    function heard.Complete(_, e)
        local i = tonumber(e.key:match(":(%d+)$"))
        completed[#completed + 1] = i
        run:Log("feature", ("ability %d is ready"):format(i), { event = "ready" })
    end
    local sample = Sample.New(heard):Load(run.scenario.set)
    local last = 0

    -- appearance the scenario asks for, on top of your own settings: "style" events change it while it plays
    local style = {}
    for k, v in pairs(run.scenario.style or {}) do style[k] = v end
    local version = 0
    function self.apply(_, e)
        if e.kind ~= "style" then return end
        for k, v in pairs(e.set or {}) do style[k] = v end
        version = version + 1
    end
    function self.tick()
        local dt = run.time - last
        last = run.time
        if dt > 0 then sample:Advance(dt) end
    end
    function self.state()
        local rows, riding = {}, 0
        for i, e in ipairs(sample.entries) do
            rows[i] = { state = e.state, left = e.preview, length = e.length }
            if e.state == "riding" then riding = riding + 1 end
        end
        local out = { rows = rows, riding = riding, completed = #completed, first = completed[1], style = style, version = version }
        local TS = R.TimeflowStyle
        if TS then
            local me = run.world.units.player
            out.theme = select(2, TS.Theme(style.theme or "neutral", me and me.class, true))
            local marks = TS.Ticks(style.scale or "adaptive", style.horizon or 120)
            out.marks, out.lastMark = #marks, marks[#marks].label
        end
        return out
    end
    function self.describe(_, v)
        local out = { { "Cooling down", v.riding }, { "Came back", v.completed, v.completed > 0 and "success" or nil } }
        if v.style.theme then out[#out + 1] = { "Theme", v.theme } end
        if v.style.horizon then out[#out + 1] = { "Time marks", v.marks .. ", up to " .. v.lastMark } end
        if v.style.reducedMotion ~= nil then out[#out + 1] = { "Motion", v.style.reducedMotion and "reduced" or "full" } end
        for i = 1, math.min(9 - #out, #v.rows) do
            local row = v.rows[i]
            out[#out + 1] = { "Ability " .. i, row.state == "riding" and ("%.1f s"):format(row.left)
                or row.state == "held" and "waiting to start" or "ready", row.state == "idle" and "success" or nil }
        end
        return out
    end
    return self
end

DL.Adapter{ id = "timeflow", title = "Timeflow", new = New }
