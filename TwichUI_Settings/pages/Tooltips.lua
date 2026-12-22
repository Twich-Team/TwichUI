-- Interface > Tooltips. The new Settings Center gathers the tooltip presentation settings here; their definitions,
-- ids and saved values stay on the pages that declare them (Gear comparison, Adventure Center, Workshop).
local R = TwichUI
local K = R.SettingsKit

K.Page({
    key = "tooltips", name = "Tooltips", icon = "workspaceInterface", group = "interface", order = 70,
    description = "What TwichUI adds to item and player tooltips, and how it looks.",
    keywords = "tooltip tooltips upgrade hint reveal shift rating player item worth designer",
    build = function() end,
})
