-- TwichUI Developer Lab: /tui dev
local R = TwichUI
local DL = R.DevLab
DL.commands = DL.commands or {}

DL.commands[""] = function() DL.Window.Toggle() end
DL.commands.run = function(rest)
    if not DL.scenarios[rest] then
        for _, id in ipairs(DL.scenarioOrder) do R.Print("%s  (%s)", id, DL.scenarios[id].title) end
        return
    end
    DL.Window.Open("scenarios"); DL.Window.Select(rest); DL.Window.Play()
end
DL.commands.help = function()
    R.Print("/tui dev: open the Developer Lab. /tui dev run <scenario> | record | mark <what happened> | stop | inspect | inspector | health | evidence | tests")
end
DL.commands.record = function()
    local ok, why = DL.Session.Start()
    R.Print(ok and "Developer Lab: recording. /tui dev mark <what happened>, /tui dev stop." or ("Developer Lab: " .. why .. "."))
end
DL.commands.mark = function(rest)
    local ok, why = DL.Session.Mark(rest ~= "" and rest or "incident")
    R.Print(ok and "Developer Lab: marked." or ("Developer Lab: " .. why .. "."))
end
DL.commands.stop = function()
    local ok, what = DL.Session.Stop()
    R.Print(ok and ("Developer Lab: kept " .. #what.events .. " events. /tui dev opens them under Record.") or ("Developer Lab: " .. what .. "."))
end
DL.commands.inspect = function() DL.InspectNow() end
DL.commands.inspector = function() DL.Window.Open("inspector") end
DL.commands.health = function() DL.Window.Open("health") end
DL.commands.evidence = function() DL.Window.Open("evidence") end
DL.commands.tests = function() DL.Window.Open("tests") end

function DL.Command(arg)
    local word, rest = (arg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    local fn = DL.commands[word:lower()] or DL.commands.help
    local ok, err = pcall(fn, rest)
    if not ok then R.Fault("developer lab", err) end
end
