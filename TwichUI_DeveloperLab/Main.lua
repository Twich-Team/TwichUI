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
    R.Print("/tui dev: open the Developer Lab. /tui dev run <scenario>, /tui dev evidence")
end
DL.commands.evidence = function() DL.Window.Open("evidence") end

function DL.Command(arg)
    local word, rest = (arg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    local fn = DL.commands[word:lower()] or DL.commands.help
    local ok, err = pcall(fn, rest)
    if not ok then R.Fault("developer lab", err) end
end
