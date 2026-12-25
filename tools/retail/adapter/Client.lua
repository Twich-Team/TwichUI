-- DEVELOPMENT ONLY: the Retail build's adapter (tools/retail). It is injected right after
-- Core.lua by tools/client_build.py and is in no Forever build. WoW: Forever is the only supported game.

local R = TwichUI

R.Client = { flavor = "retail", development = true, interface = select(4, GetBuildInfo()) }

-- Only what is meant to be tried in Retail may be on by itself: the fonts and sounds. Everything else, the action
-- bars included, waits for the player (/tui bars on).
local ON = { media = true }
for key, value in pairs(R.DEFAULT_MODULES) do
    if value == true and not ON[key] then R.DEFAULT_MODULES[key] = false end
end

-- An older TwichUI copy may have left saved data in Retail with features switched on. The first time this build
-- runs, the switches in use are turned off (media aside) and what they were is kept in TwichUIDB.retailHarness.
-- Nothing else saved is changed, and what the player turns on afterwards stays on.
R:OnInit(function()
    if type(TwichUIDB.retailHarness) == "table" then return end
    local before, off = {}, 0
    for key, value in pairs(TwichUIDB.modules) do
        before[key] = value
        if value == true and not ON[key] then TwichUIDB.modules[key] = false off = off + 1 end
    end
    TwichUIDB.retailHarness = { before = before }
    if off > 0 then R.Print("older saved settings had %d features on; they are off for the Retail test build.", off) end
end)
