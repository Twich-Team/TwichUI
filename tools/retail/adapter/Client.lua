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
