-- One capture of the Personal Vitals settings work: the Interface cards, then the editor's selections, examples,
-- menus, edits, undo, hidden parts and Behavior view. The player's own vitals settings are put back afterwards.
local R = TwichUI
local TL = R.TestLab
local Live = TL.Live
local Review = {}
TL.PersonalVitalsReview = Review

local SUITE = "personal-vitals-settings"
local capturing

local function Id(key) return "personalVitals" .. key:sub(1, 1):upper() .. key:sub(2) end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = Copy(v) end
    return out
end

-- The Personal Vitals card among the Settings window's descendants: the one with art and that title. Never start
-- higher: UIParent's children include forbidden frames, which an addon may not even ask for their children.
local function FindCard(frame)
    if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
    if frame.art and frame:IsVisible() then
        for _, region in ipairs({ frame:GetRegions() }) do
            if region.GetText and region:GetText() == "Personal Vitals" then return frame end
        end
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        local found = FindCard(child)
        if found then return found end
    end
end

local function Poses(S)
    local groups = { {}, {}, {} }
    local poses = groups[1]
    local function Pose(name, prepare) poses[#poses + 1] = { name = name, prepare = prepare } end
    local function State(state, ...)
        local ok = S.ReviewState(state, ...)
        return ok
    end
    local function Open() S.Open("personalVitals"); return State("canvas") end
    local function Scene(key) return function() Open(); return State("vitalsScene", key) end end

    Pose("interface-cards", function() S.Open("category:interface"); return true end)
    Pose("interface-cards-end", function() S.Open("category:interface"); S.ScrollToBottom(); return true end)
    Pose("card-hover", function()
        S.Open("category:interface"); S.ScrollToTop()
        local card = FindCard(S.Frame())
        local enter = card and card:GetScript("OnEnter")
        if enter then enter(card) end
        return enter ~= nil
    end)
    Pose("page", function() Open(); return State("vitalsScene", "shield") end)
    Pose("select-whole", function() Open(); return State("selectWhole") end)
    for _, part in ipairs({ "health", "power", "values", "class", "ward", "cast" }) do
        Pose("select-" .. part, function()
            Open(); State("vitalsScene", part == "cast" and "casting" or "shield")
            -- by object, as "Select part" does: "values" and a hidden part have no drawn part of their own
            return State("selectObject", part)
        end)
    end
    poses = groups[2]
    for _, key in ipairs({ "idle", "partial", "critical", "incoming", "shield", "casting", "channel", "interrupted" }) do
        Pose("example-" .. key, Scene(key))
    end
    Pose("class-menu", function() Open(); return State("openSample", "class") end)
    for _, class in ipairs({ "WARRIOR", "ROGUE" }) do
        Pose("class-" .. class:lower(), function() Open(); State("vitalsScene", "idle"); return State("vitalsClass", class) end)
    end
    Pose("palette-menu", function() Open(); State("selectWhole"); return State("openField", Id("palette")) end)
    Pose("material-menu", function() Open(); State("selectObject", "health"); return State("openField", Id("healthMaterial")) end)
    Pose("parts-menu", function() Open(); return State("openParts") end)
    Pose("inspector-scrolled", function() Open(); State("vitalsScene", "casting"); State("selectObject", "cast"); return State("scrollInspector", 1) end)
    poses = groups[3]
    Pose("customized", function()
        Open(); State("vitalsScene", "shield"); State("selectWhole")
        State("write", Id("palette"), "theme")
        State("write", Id("width"), 400)
        State("selectObject", "values")
        return State("write", Id("fontSize"), 16)
    end)
    Pose("undone", function() State("undo"); State("undo"); State("undo"); return true end)
    Pose("redone", function() State("redo"); State("redo"); State("redo"); return true end)
    Pose("reopened", function() S.Close(); return Open() and State("vitalsScene", "shield") end)
    Pose("hidden-cast", function()
        Open(); State("vitalsScene", "casting"); State("selectObject", "cast")
        return State("write", Id("showCast"), false)
    end)
    Pose("hidden-cast-selected", function() Open(); State("canvas"); return State("selectObject", "cast") end)
    Pose("reset", function() R.PersonalVitals.Config.Reset(); S.Refresh(); return State("selectWhole") end)
    Pose("behaviour", function() Open(); return State("behaviour") end)
    return groups
end

local number, first = 0, nil

Review.Poses = Poses   -- for the simulator, which draws them without capturing

local function Run(t, group)
    if capturing ~= SUITE then t:Skip("Start with /tui dev heartforge review capture vitals.") end
    local S, V = R.SettingsCenter, R.PersonalVitals
    V.Config.Reset()
    local groups = Poses(S)
    local poses = groups[group]
    if group == 1 then
        local width, height = GetPhysicalScreenSize()
        t:Fact("physical.width", width)
        t:Fact("physical.height", height)
        t:Fact("ui.scale", UIParent:GetEffectiveScale())
        t:Fact("capture.expected", #groups[1] + #groups[2] + #groups[3])
    end
    for _, pose in ipairs(poses) do
        -- one pose that fails costs that screen, not the rest of its group
        local before = debugprofilestop()
        local ran, done = pcall(pose.prepare)
        -- the whole pose in one call (open, select, write): what the slow frames in the report are made of
        t:Fact("prepare.ms." .. pose.name, ("%.1f"):format(debugprofilestop() - before))
        if not ran then t:Fact("error." .. pose.name, tostring(done)) end
        t:Check(ran and done ~= false, "pose prepared: " .. pose.name)
        t:Wait(.25)
        first = first or (V.Renderer.created > 0 and V.Renderer.created) or nil
        number = number + 1
        if Live.Capture(t, number, pose.name, nil, function() return S.IsShown() and not InCombatLockdown() end, true,
            nil, ("pose.%02d"):format(number)) == false then return end
        if pose.name == "customized" or pose.name == "undone" or pose.name == "redone" or pose.name == "reopened"
            or pose.name == "reset" then
            local saved = TwichUIDB.ui.personalVitals or {}
            t:Fact("saved." .. pose.name, ("palette=%s width=%s fontSize=%s"):format(tostring(saved.palette),
                tostring(saved.width), tostring(saved.fontSize)))
        end
    end
    if group == #groups then
        t:Fact("renderer.created.first", first or 0)
        t:Fact("renderer.created.last", V.Renderer.created)
        t:Check(first == V.Renderer.created, "the same renderer served every pose")
        Live.Diagnostics(t)
    end
end

local function Start()
    if TL.Runner.Active() then return false end
    if not R.SettingsCenter then R:OpenSettings("personalVitals") end
    if not R.SettingsCenter then return false end
    if R.SettingsCenter.IsShown() then R.SettingsCenter.Close() end
    if not Live.Begin("PERSONAL VITALS") then return false end
    capturing, number, first = SUITE, 0, nil
    local kept = Copy(TwichUIDB.ui.personalVitals)
    -- runs however the capture ends, so the player's own settings always go back
    local function Done(summary)
        capturing = nil
        TwichUIDB.ui.personalVitals = kept
        R.PersonalVitals.Config.Notify()
        R.SettingsCenter.Close()
        local result = Live.End()
        if summary then Live.Finish(summary, result) end
    end
    local ok = TL.Runner.Start(TL.Select({ [SUITE] = true }), { cats = { SUITE }, onDone = Done })
    if not ok then Done() end
    return ok
end

function Review.Capture()
    if not Live.Request(Start) then R.Print("Personal Vitals capture needs an idle Test Lab outside combat.") end
end

TL.Category { id = SUITE, label = "Personal Vitals settings", optin = true }
for group, name in ipairs({ "selection", "examples", "edits" }) do
    TL.Case { id = SUITE .. "." .. group .. "." .. name, cat = SUITE, class = "owned", budget = 60,
        run = function(t) Run(t, group) end }
end
