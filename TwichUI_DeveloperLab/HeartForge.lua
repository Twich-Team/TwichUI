-- Developer's Forge entry point. The Test Lab owns the experimental frames.
local R = TwichUI
R.DevLab.commands = R.DevLab.commands or {}
R.DevLab.commands.heartforge = function(arg)
    local lab = R.TestLab
    if not (lab and lab.HeartForge) then
        if InCombatLockdown() then return R.Print("Heart Forge: load the Test Lab out of combat.") end
        if C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn("TwichUI_TestLab") end
        lab = R.TestLab
    end
    if lab and lab.HeartForge then return lab.HeartForge.Command(arg) end
    R.Print("Heart Forge: the staged Test Lab is unavailable.")
end
