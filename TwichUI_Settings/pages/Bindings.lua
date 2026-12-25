-- TwichUI settings: Key bindings. The Settings Center draws it (center/Bindings.lua); this names it for the navigation
-- and search.
local R = TwichUI
local K = R.SettingsKit

K.Page({
    key = "bindings", icon = "quickKeybind", name = "Key bindings", order = 8, group = "interface",
    description = "Give a key a spell, item or macro without using a bar slot, and bind your bar buttons by pointing at them.",
    keywords = "bind bindings keybind hotkey clicked clique mouseover click cast heal modifier macro quick bind action bars",
    build = function()
        K.Header("Quick bind", "Point at a button on TwichUI's action bars and press a key.")
        K.Button("Quick bind", "Start quick bind", function() if R.QuickBind then R.QuickBind.Command() end end,
            "Same as typing /tui bind. Out of combat only.")
    end,
})
