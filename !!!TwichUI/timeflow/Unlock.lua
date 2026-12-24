-- Timeflow in EllesmereUI's Unlock Mode (optional, "Use EllesmereUI Unlock Mode"), through its public
-- registration API only, as camping/Unlock.lua does: a plain stand-in is moved, and the rail takes its place.
-- Registered once per session and never unregistered (that would delete the player's anchor links).
local R = TwichUI
local C = R.TimeflowConfig
local U = {}
R.TimeflowUnlock = U

local KEY = "TwichUI_Timeflow"
local stand, registered, failed

local function Api()
    local e = EllesmereUI
    if type(e) == "table" and type(e.RegisterUnlockElements) == "function" and type(e.MakeUnlockElement) == "function" then return e end
end
local function Wanted() return R:Enabled("timeflow") and C.Get("unlockMode") == true end

local function Footprint()
    local view = R.Timeflow and R.Timeflow.view
    if view and view.g then return math.floor(view.g.width + 0.5), math.floor(view.g.height + 0.5) end
    return C.Get("width"), 80
end

local function PlaceStand()
    if not stand then return end
    stand:SetSize(Footprint())
    stand:ClearAllPoints()
    stand:SetPoint("CENTER", UIParent, "CENTER", C.Get("x"), C.Get("y"))
end

local function Save(_, point, relPoint, x, y)
    if not Wanted() or point ~= "CENTER" or (relPoint or point) ~= "CENTER" or type(x) ~= "number" or type(y) ~= "number" then return end
    C.Set("x", math.floor(x + 0.5))
    C.Set("y", math.floor(y + 0.5))
end

local function Register()
    if registered or failed then return end
    local e = Api()
    if not e then return end
    stand = CreateFrame("Frame", nil, UIParent)
    PlaceStand()
    local ok, err = pcall(function()
        e:RegisterUnlockElements({ e.MakeUnlockElement({
            key = KEY, label = "TwichUI Timeflow", group = "TwichUI", order = 908, noResize = true,
            getFrame = function() return stand end,
            getSize = Footprint,
            isHidden = function() return not Wanted() end,
            savePos = Save,
            loadPos = function() return { point = "CENTER", relPoint = "CENTER", x = C.Get("x"), y = C.Get("y") } end,
            clearPos = function() C.Set("x", C.DEFAULTS.x); C.Set("y", C.DEFAULTS.y) end,
            applyPos = PlaceStand,
        }) })
    end)
    if not ok then
        failed = true
        if R.Diag and R.Diag.Error then R.Diag.Error("timeflow-unlock", err) end
        return
    end
    registered = true
end

function U.Refresh()
    if Wanted() then Register() end
    PlaceStand()
end

function U.Status()
    if C.Get("unlockMode") ~= true then return "off" end
    if not Api() then return "no-eui" end
    if failed then return "register-failed" end
    if not registered then return "waiting" end
    return "active"
end

R:On("ADDON_LOADED", function(name) if name == "EllesmereUI" and Wanted() then U.Refresh() end end)
