-- Navigation smoke examples for the addon-wide runner: Home and Profiles are configuration
-- pages outside Quick Access visit tracking. Opening them never activates any profile action.
local R = TwichUI
local function Pose(key)
    return {
        id = key,
        open = function()
            if not R:OpenSettings(key) then return nil, "TwichUI Settings did not load" end
            return R.SettingsUI.Frame()
        end,
        visible = function() return R.SettingsUI.IsPageActive(key) end,
    }
end

R.TestLab.Visual.Register("settings", {
    label = "Native visual checks: Settings",
    ready = function()
        local ui = R.SettingsUI
        if ui and ui.IsShown() or R.RemindersPlacement and R.RemindersPlacement.Active() then
            return false, "Close TwichUI Settings and exit any placement preview before the sweep."
        end
        return true
    end,
    poses = { Pose("overview"), Pose("profiles") },
    finish = function() R:CloseSettings() end,
    manual = { "Physical input, protected actions and profile changes need separate player-driven coverage when in scope." },
})
