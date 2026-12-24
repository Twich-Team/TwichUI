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

    function self.apply() end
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
        return { rows = rows, riding = riding, completed = #completed, first = completed[1] }
    end
    function self.describe(_, v)
        local out = { { "Cooling down", v.riding }, { "Came back", v.completed, v.completed > 0 and "success" or nil } }
        for i = 1, math.min(7, #v.rows) do
            local row = v.rows[i]
            out[#out + 1] = { "Ability " .. i, row.state == "riding" and ("%.1f s"):format(row.left)
                or row.state == "held" and "waiting to start" or "ready", row.state == "idle" and "success" or nil }
        end
        return out
    end
    return self
end

DL.Adapter{ id = "timeflow", title = "Timeflow", new = New }
