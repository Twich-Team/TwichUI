-- TwichUI Developer Lab: Timeflow scenarios, over the sample sets the feature ships (timeflow/Sample.lua).
local DL = TwichUI.DevLab

local function Row(i, field, value) return "rows." .. i .. "." .. field, value end
local function Check(at, label, field, equals) return { at = at, label = label, field = field, equals = equals } end

DL.Scenario{ id = "timeflow.several", adapter = "timeflow", title = "Several cooldowns", set = "several", events = {}, duration = 40,
    summary = "Five abilities of different lengths coming back one after another.",
    checks = {
        Check(2, "Five cooling down", "riding", 5),
        Check(2, "The shortest has 1 second left", "rows.1.left", 1),
        Check(3.5, "The shortest comes back first", "first", 1),
        Check(10, "The second follows", "rows.2.state", "idle"),
        Check(18, "The first is used again and cools down", "rows.1.state", "riding"),
    } }
DL.Scenario{ id = "timeflow.simultaneous", adapter = "timeflow", title = "Ready at once", set = "simultaneous", events = {}, duration = 24,
    summary = "Three abilities coming back in the same instant.",
    checks = { Check(3.5, "All three came back together", "completed", 3), Check(3.5, "The long one is still going", "riding", 1) } }
DL.Scenario{ id = "timeflow.reset", adapter = "timeflow", title = "A cooldown reset", set = "reset", events = {}, duration = 20,
    summary = "A proc takes the first ability from 21 seconds to 8 while it cools down.",
    checks = { Check(2.5, "Long wait before the proc", "rows.1.left", 21.5), Check(4, "Shortened by the proc", "rows.1.left", 7.1), Check(12, "Came back early", "rows.1.state", "idle") } }
DL.Scenario{ id = "timeflow.charges", adapter = "timeflow", title = "Charges", set = "charges", events = {}, duration = 30,
    summary = "Abilities that hold charges and recharge one at a time.",
    checks = { Check(7, "The first recharge finished", "first", 1), Check(7, "The second still recharging", "rows.2.state", "riding") } }
DL.Scenario{ id = "timeflow.held", adapter = "timeflow", title = "Waiting to start", set = "held", events = {}, duration = 20,
    summary = "A cooldown that only starts once the effect ends.",
    checks = { Check(5, "Held, not counting", "rows.1.state", "held"), Check(13, "The other came back", "first", 2) } }

DL.Scenario{ id = "timeflow.crowded", adapter = "timeflow", title = "Crowded icons", set = "overlap", events = {}, duration = 45,
    summary = "Six abilities ending within seconds of each other: watch that the icons stay readable.",
    checks = { Check(2, "All six cooling down", "riding", 6), Check(9.5, "The first of the crowd is back", "first", 1),
        Check(14, "All five of the crowd have come back", "completed", 5) } }
DL.Scenario{ id = "timeflow.shortlong", adapter = "timeflow", title = "Short and long together", set = "shortlong",
    style = { horizon = 300, scale = "adaptive" }, events = {}, duration = 30,
    summary = "Seconds and minutes on one rail, on the adaptive time scale.",
    checks = { Check(6, "Both short ones are back", "completed", 2), Check(6, "The long ones are still far off", "rows.4.state", "riding"),
        Check(6, "Marks reach five minutes", "lastMark", "5m+") } }
DL.Scenario{ id = "timeflow.dock", adapter = "timeflow", title = "Ready dock", set = "dock", style = { dock = true }, events = {}, duration = 24,
    summary = "Three abilities that wait in the ready dock when they come back.",
    checks = { Check(2, "The first is in the dock", "rows.1.state", "idle"), Check(5, "The second follows", "rows.2.state", "idle"),
        Check(8, "Three are waiting", "completed", 3) } }

local function Look(at, set) return { at = at, kind = "style", set = set } end
local function Theme(events, checks, at, id, name)
    events[#events + 1] = Look(at, { theme = id })
    checks[#checks + 1] = Check(at + 1, name .. " colors", "theme", id)
end
local themeEvents, themeChecks = {}, {}
for i, t in ipairs({ { "priest", "Priest" }, { "druid", "Druid" }, { "mage", "Mage" }, { "warrior", "Warrior" }, { "rogue", "Rogue" },
    { "warlock", "Warlock" }, { "paladin", "Paladin" }, { "hunter", "Hunter" }, { "shaman", "Shaman" }, { "neutral", "Quiet Forged" } }) do
    Theme(themeEvents, themeChecks, (i - 1) * 4, t[1], t[2])
end
DL.Scenario{ id = "timeflow.themes", adapter = "timeflow", title = "Class themes", set = "several", style = { theme = "priest" },
    summary = "Every class theme in turn on the same cooldowns, four seconds each.",
    events = themeEvents, checks = themeChecks, duration = 40 }

DL.Scenario{ id = "timeflow.sizes", adapter = "timeflow", title = "Sizes and presets", set = "several", duration = 24,
    summary = "Small and large sizes, then the three presets.",
    style = { iconSize = 24, width = 360, horizon = 120 },
    events = { Look(5, { iconSize = 44, width = 640 }), Look(10, { preset = "minimal", iconSize = 28, width = 320, horizon = 30 }),
        Look(15, { preset = "command", iconSize = 30, width = 560, horizon = 120 }), Look(20, { preset = "precision" }) },
    checks = { Check(6, "Large", "style.iconSize", 44), Check(11, "Short horizon ends at 30 seconds", "lastMark", "30s+"),
        Check(16, "Long horizon again", "lastMark", "120s+"), Check(22, "Back to Precision", "style.preset", "precision") } }
DL.Scenario{ id = "timeflow.motion", adapter = "timeflow", title = "Reduced motion", set = "several", duration = 24,
    summary = "The same completions with full motion, then with reduced motion.",
    style = { reducedMotion = false },
    events = { Look(9, { reducedMotion = true }) },
    checks = { Check(4, "Full motion", "style.reducedMotion", false), Check(10, "Reduced motion", "style.reducedMotion", true),
        Check(15, "Completions still happen", "rows.3.state", "idle") } }
