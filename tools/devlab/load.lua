-- Loads the Developer Lab offline: the production pure modules it drives, then the files of its .toc up to the UI.
-- Returns a function that builds a fresh, isolated TwichUI table per call.
local function Load(repo)
    repo = repo or "./"
    local R = { Fault = function(where, err) error(where .. ": " .. tostring(err), 0) end, Print = function() end }
    local env = setmetatable({ TwichUI = R }, { __index = _G })
    env._G = env
    local function Run(path)
        local chunk = assert(loadfile(repo .. path))
        setfenv(chunk, env)
        chunk()
    end
    Run("!!!TwichUI/echoes/Model.lua")
    Run("!!!TwichUI/timeflow/Sample.lua")
    for line in io.lines(repo .. "TwichUI_DeveloperLab/TwichUI_DeveloperLab.toc") do
        local file = line:gsub("%s+$", "")
        if file:match("^[%w\\]+%.lua$") and not file:match("^ui\\") and file ~= "Main.lua" then
            Run("TwichUI_DeveloperLab/" .. file:gsub("\\", "/"))
        end
    end
    return R.DevLab, R, env
end
return Load
