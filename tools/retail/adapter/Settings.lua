-- DEVELOPMENT ONLY (Retail build, after the settings window's files): the left-hand list offers only the groups
-- that have a page in this build.

local R = TwichUI
local S, K = R.SettingsCenter, R.SettingsKit

local describe = K.Describe
function K.Describe(...)
    describe(...)
    local used = { home = true }
    for _, page in ipairs(K.list) do used[page.group] = true end
    local kept = {}
    for _, group in ipairs(K.GROUPS) do if used[group.key] then kept[#kept + 1] = group end end
    if S then S.categories = kept end
end
