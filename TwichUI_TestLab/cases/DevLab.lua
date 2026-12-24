-- TwichUI Test Lab: the Developer Lab's scenarios as one check, so a Test Lab report covers them too. They run on made-up
-- data through the Developer Lab's own runner (docs/developer-lab.md); this adds no second framework.

local R = TwichUI
local TL = R.TestLab

TL.Category{ id = "devlab", label = "Developer Lab", blurb = "Every Developer Lab scenario, played to its end on made-up data" }

TL.Case{ id = "devlab.scenarios", cat = "devlab", class = "readonly", budget = 3, run = function(t)
    if not R.DevLab and C_AddOns and C_AddOns.DoesAddOnExist and C_AddOns.DoesAddOnExist("TwichUI_DeveloperLab")
        and not (InCombatLockdown and InCombatLockdown()) then
        C_AddOns.LoadAddOn("TwichUI_DeveloperLab")
    end
    local DL = R.DevLab
    if not (DL and DL.scenarioOrder) then t:Note("The Developer Lab is not installed or not loaded."); t:Check(true, "read"); return end
    for _, id in ipairs(DL.scenarioOrder) do
        local run = DL.NewRun(id)
        run:Finish()
        local s = run:Summary()
        run:Close()
        t:Check(s.failed == 0 and s.waiting == 0 and s.errors == 0, id)
    end
end }
