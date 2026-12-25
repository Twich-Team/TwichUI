-- Loads the Developer Lab offline: the production pure modules it drives, then the files of its .toc up to the UI.
-- Returns a function that builds a fresh, isolated TwichUI table per call.
local function Load(repo)
    repo = repo or "./"
    local R = { PATH = "", Fault = function(where, err) error(where .. ": " .. tostring(err), 0) end, Print = function() end,
        OnInit = function() end, On = function() end, Off = function() end,
        Profiles = { OnApply = function() end, OnChange = function() end },
        MenuStyle = { MODERN = {}, New = function() return { Subscribe = function() end } end,
            StatusBars = { Subscribe = function() end } }, Enabled = function() return true end }
    local env = setmetatable({ TwichUI = R }, { __index = _G })
    env._G = env
    local function Run(path)
        local chunk = assert(loadfile(repo .. path))
        setfenv(chunk, env)
        chunk()
    end
    Run("!!!TwichUI/echoes/Model.lua")
    Run("!!!TwichUI/timeflow/Sample.lua")
    Run("!!!TwichUI/timeflow/Style.lua")
    env.unpack = unpack
    -- Party deaths: only its rule is used; registering its notification card is stubbed
    R.Notify = R.Notify or { Register = function() end }
    Run("!!!TwichUI/modules/PartyDeath.lua")
    -- Support Center: the real capture, report and transfer rules, run in a private copy (Support.Sandbox)
    R.Share = R.Share or { handlers = {}, REPORT_TYPES = {} }
    for _, file in ipairs({ "Capture", "Report", "Share" }) do Run("!!!TwichUI/support/" .. file .. ".lua") end
    for _, file in ipairs({ "healer/Config", "healer/Logic", "glows/Catalog", "glows/Config", "glows/Logic",
        "glows/Draw", "actionbars/Config", "actionbars/Share", "actionbars/Registry", "actionbars/Bars", "actionbars/Effects",
        "auraweave/Config", "auraweave/Ignores", "auraweave/Native" }) do Run("!!!TwichUI/" .. file .. ".lua") end
    for line in io.lines(repo .. "TwichUI_DeveloperLab/TwichUI_DeveloperLab.toc") do
        local file = line:gsub("%s+$", "")
        if file:match("^[%w\\]+%.lua$") and not file:match("^ui\\") and file ~= "Main.lua" and not file:match("Session%.lua$") then
            Run("TwichUI_DeveloperLab/" .. file:gsub("\\", "/"))
        end
    end
    -- regression fixtures exported from recordings
    local list = io.popen and io.popen("ls '" .. repo .. "tests/fixtures/devlab/' 2>/dev/null")
    if list then
        for file in list:lines() do if file:match("%.lua$") then Run("tests/fixtures/devlab/" .. file) end end
        list:close()
    end
    return R.DevLab, R, env
end
return Load
