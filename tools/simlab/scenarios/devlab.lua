-- One view of the Developer Lab for tools/simlab/devlab.sh; DEVLAB = { tab, scenario, at } is set ahead of this file.
local R = TwichUI
local say = rawget(_G, "A_Print") or print
A_Admin.SetManualClock(GetTime())
local errors = {}
seterrorhandler(function(e) errors[#errors + 1] = tostring(e) end)
if DEVLAB.scale ~= 1 then UIParent:SetScale(DEVLAB.scale) end
R.RunCommand("dev")
local DL = R.DevLab
if not (DL and DL.Window) then say("DEVLAB fail not loaded") return end
if DEVLAB.scenario then DL.Window.Select(DEVLAB.scenario) end
if DEVLAB.tab ~= "scenarios" then DL.Window.Open(DEVLAB.tab) end
if DEVLAB.at and DEVLAB.tab == "scenarios" then DL.Window.Seek(DEVLAB.at) end
if DEVLAB.run then _G.Lab = Lab; local ok, e = pcall(loadstring(DEVLAB.run)); if not ok then say("DEVLAB error " .. tostring(e)) end end
for _ = 1, 10 do Lab.Settle(.25) end
say("DEVLAB ok " .. tostring(#errors) .. " errors")
for i, e in ipairs(errors) do if i <= 8 then say("DEVLAB error " .. e:sub(1, 500)) end end
for i, e in ipairs(R.RecentFaults or {}) do say("DEVLAB fault " .. e) end
