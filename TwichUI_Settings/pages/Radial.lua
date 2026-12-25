-- TwichUI settings: Radial menu. The Settings Center draws it (center/Radial.lua); this names it for the navigation and
-- search.
local R = TwichUI
local K = R.SettingsKit

K.Page({
    key = "radial", icon = "diagOperations", name = "Radial menu", order = 9, group = "interface",
    description = "Hold one key to see up to eight of your own choices around the pointer; move and let go to use one.",
    keywords = "radial wheel ring quickdraw menu key bindings mount hearthstone potion shortcut",
    build = function()
        K.Header("Radial menu", "Off until you turn it on and choose what is in it.")
        K.ProxyToggle("TWICHUI_radial", "Use the radial menu", nil, false,
            function() return R.Radial ~= nil and R.Radial.Get().on end,
            function(on) if R.Radial then R.Radial.SetOn(on) end end)
    end,
})
