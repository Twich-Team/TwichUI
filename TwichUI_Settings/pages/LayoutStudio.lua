-- TwichUI settings: Layout Studio and Interface ownership. The Settings Center draws them (center/LayoutStudio.lua);
-- these entries name them for the navigation and search.
local R = TwichUI
local K = R.SettingsKit

local function OpenUnlock() if R.Unlock then R.Unlock.Open() end end

K.Page({
    key = "layoutStudio", icon = "settingsLayout", name = "Layout Studio", order = 5, group = "interface",
    description = "Arrange your interface on your own screen, and save, share and apply layouts and presets.",
    keywords = "layout unlock mode move mover position anchor resize snap grid preset profile share import export setup",
    build = function()
        K.Header("Unlock Mode", "Move TwichUI's elements where they are on your screen. Nothing is saved until Save & Lock.")
        K.Button("Unlock Mode", "Open Unlock Mode", OpenUnlock, "Same as typing /tui unlock. Out of combat only.")
    end,
})

K.Page({
    key = "interfaceOwnership", icon = "interfaceOwnership", name = "Interface ownership", order = 6, group = "interface",
    description = "See which addon draws and places each interface piece, and choose where TwichUI offers a choice.",
    keywords = "ellesmere provider replace replacement owner position fallback suspend action bars unit frames nameplates",
    build = function()
        K.Header("Interface ownership", "Which addon provides each interface piece TwichUI takes part in.")
    end,
})
