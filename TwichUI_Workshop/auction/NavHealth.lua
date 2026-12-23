-- Is the Auction House left navigation really usable? A.Presentation() and the
-- preview's OnShow ask this. It reads cheap frame getters on our own six frames
-- only, never IsShown() alone. A failing window is recorded (before anything is
-- changed), repaired once per opening, and if still unusable is reported as not
-- usable so AuctionHost restores Blizzard's Auction House.
local R, W = TwichUI, TwichUI.Workshop
local A = W and W.AuctionUI
if not A then return end

-- The five destinations Window.lua must have built, with their labels.
A.NAV = {
    { "browse", "Browse" }, { "shopping", "Shopping" }, { "lists", "Lists" },
    { "sell", "Sell" }, { "owned", "My Auctions" },
}
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local MAX_LEVEL = 10000

local function Call(object, method, ...)
    local fn = object and object[method]
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, object, ...)
    if ok then return a, b, c, d end
end
local function Finite(n) return type(n) == "number" and n == n and math.abs(n) < math.huge end
local function Alpha(frame)
    local alpha, depth = 1, 0
    while frame and depth < 32 do
        alpha = alpha * (Call(frame, "GetAlpha") or 1)
        frame, depth = Call(frame, "GetParent"), depth + 1
    end
    return alpha
end
-- Left, bottom, right, top in screen units; nil when the client has not resolved them.
local function Rect(frame)
    local k = Call(frame, "GetEffectiveScale")
    local l, b, r, t = Call(frame, "GetLeft"), Call(frame, "GetBottom"), Call(frame, "GetRight"), Call(frame, "GetTop")
    if Finite(k) and Finite(l) and Finite(b) and Finite(r) and Finite(t) then return l * k, b * k, r * k, t * k end
end

local function CheckFrame(frame, parent, root, minWidth, minHeight)
    if not frame then return "missing" end
    if Call(frame, "GetParent") ~= parent then return "wrong-parent" end
    if not Call(frame, "IsShown") or not Call(frame, "IsVisible") then return "hidden" end
    if Alpha(frame) < 0.1 then return "transparent" end
    local width, height = Call(frame, "GetWidth"), Call(frame, "GetHeight")
    if minWidth and Finite(width) and width < minWidth then return "too-narrow" end
    if minHeight and Finite(height) and height < minHeight then return "too-short" end
    local l, b, r, t = Rect(frame)
    local rl, rb, rr, rt = Rect(root)
    if not l then return "unresolved-geometry" end
    if minHeight and (r - l <= 1 or t - b <= 1) then return "zero-size" end
    if rl then
        local x, y = (l + r) / 2, (b + t) / 2
        if x < rl - 1 or x > rr + 1 or y < rb - 1 or y > rt + 1 then return "outside-window" end
    end
    local strata, rootStrata = STRATA[Call(frame, "GetFrameStrata") or ""], STRATA[Call(root, "GetFrameStrata") or ""]
    if strata and rootStrata and strata < rootStrata then return "behind-window-strata" end
    local level, rootLevel = Call(frame, "GetFrameLevel"), Call(root, "GetFrameLevel")
    if level and rootLevel and (level < rootLevel or level >= MAX_LEVEL) then return "bad-frame-level" end
end

local function CheckText(text, label)
    if not text then return "missing-text" end
    if Call(text, "GetText") ~= label then return "wrong-text" end
    if Call(text, "IsShown") == false then return "text-hidden" end
    if (Call(text, "GetAlpha") or 1) < 0.1 then return "text-transparent" end
    local _, _, _, a = Call(text, "GetTextColor")
    if Finite(a) and a < 0.1 then return "text-transparent" end
    local width = Call(text, "GetStringWidth")
    if Finite(width) and width <= 0 then return "font-not-drawing" end
end

--- ok, and a list of "frame: what is wrong" (empty when healthy).
function A.NavHealth()
    local root = A.Frame()
    local nav = root and root.nav
    local problems = {}
    local function Add(name, why) if why then problems[#problems + 1] = name .. ": " .. why end end
    Add("navigation", CheckFrame(nav, root, root, 40))
    for _, d in ipairs(A.NAV) do
        local button = A.nav[d[1]]
        local why = CheckFrame(button, nav, root, 40, 16)
        if not why and Call(button, "IsMouseEnabled") == false then why = "mouse-disabled" end
        if not why and Call(button, "IsEnabled") == false then why = "disabled" end
        Add(d[1], why or CheckText(button.text, d[2]))
    end
    return #problems == 0, problems
end

-- Reapply our own layout and styling to frames that already exist. Creates
-- nothing, so a missing button cannot be repaired and falls through to Blizzard.
local function Repair()
    local root = A.Frame()
    local nav = root and root.nav
    if not nav then return end
    if (Call(root, "GetFrameLevel") or 0) > MAX_LEVEL - 100 then Call(root, "SetFrameLevel", 10) end
    local level, strata = Call(root, "GetFrameLevel") or 1, Call(root, "GetFrameStrata")
    local function Place(frame, parent, depth)
        Call(frame, "SetParent", parent)
        Call(frame, "SetAlpha", 1)
        Call(frame, "Show")
        if strata then Call(frame, "SetFrameStrata", strata) end
        Call(frame, "SetFrameLevel", level + depth)
    end
    Place(nav, root, 2)
    Call(nav, "ClearAllPoints")
    Call(nav, "SetPoint", "TOPLEFT", root, "TOPLEFT", 10, -62)
    Call(nav, "SetPoint", "BOTTOMLEFT", root, "BOTTOMLEFT", 10, 10)
    Call(nav, "SetWidth", 150)
    for i, d in ipairs(A.NAV) do
        local button = A.nav[d[1]]
        if button then
            Place(button, nav, 3)
            Call(button, "ClearAllPoints")
            Call(button, "SetPoint", "TOPLEFT", nav, "TOPLEFT", 6, -6 - (i - 1) * 42)
            Call(button, "SetPoint", "TOPRIGHT", nav, "TOPRIGHT", -6, -6 - (i - 1) * 42)
            Call(button, "SetHeight", 38)
            Call(button, "EnableMouse", true)
            Call(button, "Enable")
            local text = button.text
            if text then
                Call(text, "SetAlpha", 1)
                Call(text, "Show")
                Call(text, "SetText", d[2])
                if CheckText(text, d[2]) then
                    -- The crafted font or colour is not drawing: use the game's own.
                    if GameFontNormal then Call(text, "SetFontObject", GameFontNormal) end
                    Call(text, "SetTextColor", 1, 0.82, 0, 1)
                    Call(text, "SetText", d[2])
                end
            end
        end
    end
end

local repaired -- the opening (epoch) already repaired
--- Checks, records and repairs. Returns usable, why.
function A.EnsureNavigation(opening)
    local ran, ok, problems = pcall(A.NavHealth)
    if not ran then R.Fault("auction navigation check", ok); return true end -- never fail on our own check
    if ok then return true end
    local why = table.concat(problems, "; ")
    if repaired ~= opening then
        repaired = opening
        local diag = R.AHDiagnose
        if diag then diag.Capture("navigation check failed, before repair: " .. why) end
        local fine, err = pcall(Repair)
        if not fine then R.Fault("auction navigation repair", err) end
        local again
        ran, again, problems = pcall(A.NavHealth)
        ok = ran and again
        why = ok and why or table.concat(ran and problems or { "check-failed" }, "; ")
        if diag then diag.Note(ok and "repair succeeded" or ("repair failed: " .. why)) end
        R.Print("The Auction House navigation had a problem" .. (ok and " and TwichUI repaired it." or ".")
            .. " Please type /tui ahdiagnose and send the report.")
    end
    return ok, why
end
