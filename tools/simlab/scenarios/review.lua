-- One pose of the Test Lab's native capture plan, so a simulator render carries the same id as the native
-- screenshot it stands beside. Run by tools/simlab/review.sh; REVIEW is set ahead of this file.
local R = TwichUI
local say = rawget(_G, "A_Print") or print
A_Admin.SetManualClock(GetTime())
local errors = {}
seterrorhandler(function(e) errors[#errors + 1] = tostring(e) end)
local function Settle(n) for _ = 1, n do Lab.Settle(.25) end end

if not C_AddOns.LoadAddOn("TwichUI_Settings") then say("REVIEW fail no settings") return end
if not C_AddOns.LoadAddOn("TwichUI_TestLab") then say("REVIEW fail no test lab") return end
if not R.SettingsKit.described then R.SettingsKit.Describe() end
R.SettingsCenter.reviewPrivacy = true
R.SettingsCenter.noGrain = true   -- the simulator samples past a repeated texture
if REVIEW.scale ~= 1 then UIParent:SetScale(REVIEW.scale) end
local plan = R.TestLab.MigrationReview.SettingsCleanPlan(REVIEW.group)
if REVIEW.list then
    for i, pose in ipairs(plan) do say(("REVIEW pose %d %s-%s %s"):format(i, pose.category, pose.id, tostring(pose.page))) end
    return
end
local pose = plan[REVIEW.index]
if not pose then say("REVIEW fail no pose") return end
-- The native captures were taken with the Workshop on. Without it the Tooltip Designer has no lines of its own to
-- select, so for those poses it is loaded here, in the lab only.
if pose.id:find("tooltip", 1, true) then
    R.WorkshopLauncher.Enabled = function() return true end
    local loaded, why = R.WorkshopLauncher.Load()
    if not loaded then say("REVIEW error workshop " .. tostring(why)) end
end
local ok, frame, origin, why, review = pcall(pose.open)
if not ok then say("REVIEW fail " .. tostring(frame):sub(1, 600))
elseif not frame then say("REVIEW pending " .. tostring(why))
else
    Settle(8)
    if review and review.prepare then pcall(review.prepare, { Fact = function() end, Check = function() end, Note = function() end }) end
    Settle(4)
    say("REVIEW ok " .. pose.category .. "-" .. pose.id)
end
for _, e in ipairs(errors) do
    if not e:find("C_VoiceChat", 1, true) then say("REVIEW error " .. e:sub(1, 600)) end
end
