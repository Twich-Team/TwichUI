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
