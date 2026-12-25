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
-- /tui dev obs start [mode] [name] | stop | pause | resume | mark [note] | note <text> | key <KEY> | status
local function Obs(rest)
    local O = DL.Observatory
    local word, more = rest:match("^(%S*)%s*(.-)$")
    word = word:lower()
    local function Say(ok, good, why) R.Print("Observatory: " .. (ok and good or tostring(why)) .. ".") end
    if word == "start" then
        local mode, name = more:match("^(%S*)%s*(.-)$")
        if mode ~= "" and not O.Mode(mode:lower()) then mode, name = "", more end
        local ok, why = O.Start(mode:lower(), name)
        Say(ok, "recording. /tui dev obs mark <what you saw>, /tui dev obs stop", why)
    elseif word == "stop" then
        Say(O.Stop(), "stopped; /reload or log out before you export", "nothing is recording")
    elseif word == "pause" then Say(O.Pause(), "paused", "nothing is recording")
    elseif word == "resume" then Say(O.Resume(), "recording again", "nothing is paused")
    elseif word == "mark" then
        local ok, mark = O.Mark(more)
        Say(ok, ok and ("bookmark " .. mark.id) or "", mark)
    elseif word == "note" then
        local ok, why = O.Note(more)
        Say(ok, "note kept", why)
    elseif word == "key" then
        local ok, why = O.SetKey(more)
        Say(ok, more ~= "" and ("bookmark key " .. more:upper()) or "bookmark key cleared", why)
    elseif word == "status" then
        local snap = O.Snapshot()
        R.Print("Observatory: %s%s.", O.State(), snap and snap.live and (" (" .. snap.mode .. ", " .. math.floor(snap.seconds) .. " s)") or "")
    else DL.Window.Open("observatory") end
end
DL.commands.obs = Obs
DL.commands.probe = function()
    local p = DL.Observatory.Probe()
    R.Print("Developer Lab probe: %d names checked, %d missing, %d unknown events, %d missing templates. Kept for the export.",
        p.checked, #p.missing, #p.badEvents, #p.missingTemplates)
end
-- the remembered bookmark key, once this addon's saved data is there
R:On("ADDON_LOADED", function(name)
    if name == "TwichUI_DeveloperLab" and DL.Observatory then DL.Observatory.ApplyKey() end
end)

DL.commands.help = function()
    R.Print("/tui dev: open the Developer Lab. /tui dev run <scenario> | record | mark <what happened> | stop | inspect | inspector | health | evidence | tests | obs [start|stop|pause|resume|mark|note|key|status] | probe")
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
