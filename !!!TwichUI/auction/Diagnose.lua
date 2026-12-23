-- /tui ahdiagnose: a read-only report on the TwichUI Auction House window, for a
-- player to copy and send. It changes nothing, reads no saved data, and holds no
-- character, realm, guild or chat text. Core, so it works when the Workshop did
-- not load; the window is built from game templates only, so it does not depend
-- on the styling being investigated.
local R = TwichUI
local D = {}
R.AHDiagnose = D
D.BUILD = "ahdiag-1 (based on v2.4.0)"
local captured, notes = nil, {}

local out
local function Add(...) out[#out + 1] = table.concat({ ... }) end
local function Call(object, method, ...)
    local fn = object and object[method]
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e = pcall(fn, object, ...)
    if ok then return a, b, c, d, e end
end
local function Global(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end
local function N(v) return type(v) == "number" and ((math.floor(v * 100 + 0.5) / 100) .. "") or tostring(v) end
local function Name(f)
    if not f then return "nil" end
    local name = Call(f, "GetDebugName") or Call(f, "GetName")
    return tostring(name or (Call(f, "GetObjectType") or "frame") .. ":unnamed"):sub(-90)
end
local function EffectiveAlpha(f)
    local alpha, depth = 1, 0
    while f and depth < 32 do alpha, f, depth = alpha * (Call(f, "GetAlpha") or 1), Call(f, "GetParent"), depth + 1 end
    return alpha
end
local function Rect(f)
    local k = Call(f, "GetEffectiveScale")
    local l, b, r, t = Call(f, "GetLeft"), Call(f, "GetBottom"), Call(f, "GetRight"), Call(f, "GetTop")
    if k and l and b and r and t then return l * k, b * k, r * k, t * k end
end
local function Frame(label, f)
    if not f then Add(label, ": MISSING") return end
    Add(label, ": ", Name(f), " shown=", tostring(Call(f, "IsShown")), " visible=", tostring(Call(f, "IsVisible")),
        " alpha=", N(Call(f, "GetAlpha")), " effAlpha=", N(EffectiveAlpha(f)), " size=", N(Call(f, "GetWidth")), "x", N(Call(f, "GetHeight")),
        " strata=", tostring(Call(f, "GetFrameStrata")), " level=", N(Call(f, "GetFrameLevel")), " scale=", N(Call(f, "GetEffectiveScale")),
        " mouse=", tostring(Call(f, "IsMouseEnabled")), " enabled=", tostring(Call(f, "IsEnabled")))
    local l, b, r, t = Rect(f)
    local points = {}
    for i = 1, math.min(Call(f, "GetNumPoints") or 0, 4) do
        local p, rel, rp, x, y = Call(f, "GetPoint", i)
        points[#points + 1] = tostring(p) .. ">" .. (rel == Call(f, "GetParent") and "parent" or Name(rel)) .. "." .. tostring(rp) .. " " .. N(x) .. "," .. N(y)
    end
    Add("    screen=", l and (N(l) .. "," .. N(b) .. " to " .. N(r) .. "," .. N(t)) or "UNRESOLVED", " anchors=", table.concat(points, " | "))
end

local function Version(name)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return tostring(Global(get, name, "Version") or "?")
end
local function Environment()
    Add("[client]")
    local version, build, _, toc = Global(GetBuildInfo)
    local pw, ph = Global(GetPhysicalScreenSize)
    Add("game ", tostring(version), " build ", tostring(build), " interface ", tostring(toc), " locale ", tostring(Global(GetLocale)))
    Add("resolution ", N(pw), "x", N(ph), " UIParent ", N(Call(UIParent, "GetWidth")), "x", N(Call(UIParent, "GetHeight")),
        " uiScale=", N(Call(UIParent, "GetEffectiveScale")))
    local cvar = C_CVar and C_CVar.GetCVar or GetCVar
    Add("cvars useUiScale=", tostring(Global(cvar, "useUiScale")), " uiScale=", tostring(Global(cvar, "uiScale")),
        " renderScale=", tostring(Global(cvar, "renderScale")), " combat=", tostring(Global(InCombatLockdown)))
    Add("[addons loaded]")
    local api = C_AddOns or {}
    local list = {}
    for i = 1, math.min(Global(api.GetNumAddOns or GetNumAddOns) or 0, 300) do
        local name = Global(api.GetAddOnInfo or GetAddOnInfo, i)
        if name and Global(api.IsAddOnLoaded or IsAddOnLoaded, name) then list[#list + 1] = name .. " " .. Version(name) end
    end
    Add(table.concat(list, ", "))
    Add("TwichUI core ", Version("!!!TwichUI"), ", Workshop ", Version("TwichUI_Workshop"), ", Settings ", Version("TwichUI_Settings"))
end

local function HostState()
    Add("[auction host]")
    local H = R.AuctionHost
    if not H then Add("MISSING") return end
    local ok, s = pcall(H.Snapshot)
    if not ok then Add("snapshot failed: ", tostring(s)) return end
    for _, k in ipairs({ "state", "reason", "enabled", "visiting", "leased", "visit", "failedVisit", "failed", "restoreFailed", "activations" }) do
        Add(k, "=", tostring(s[k]))
    end
    local o = s.opening or {}
    for _, k in ipairs({ "load", "build", "parking", "failure", "failureState", "watchdog", "restoreReason", "restoration" }) do
        if o[k] ~= nil then Add("opening.", k, "=", tostring(o[k])) end
    end
    if o.custom then Add("opening.custom why=", tostring(o.custom.why), " navigation=", tostring(o.custom.navigation), " error=", tostring(o.custom.error)) end
end

-- Visible frames drawn at or above the navigation that cover it and are not part of it.
local function Occluders(root, nav)
    Add("[frames covering the navigation]")
    local l, b, r, t = Rect(nav)
    if not l or type(EnumerateFrames) ~= "function" then Add("not available") return end
    local order = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
    local strata, level = order[Call(nav, "GetFrameStrata") or ""] or 4, Call(nav, "GetFrameLevel") or 0
    local f, scanned, found = Global(EnumerateFrames), 0, 0
    while f and scanned < 30000 and found < 25 do
        scanned = scanned + 1
        if not (f.IsForbidden and f:IsForbidden()) and f ~= nav and f ~= root and Call(f, "IsVisible") then
            local s = order[Call(f, "GetFrameStrata") or ""] or 0
            if s > strata or s == strata and (Call(f, "GetFrameLevel") or 0) >= level then
                local fl, fb, fr, ft = Rect(f)
                if fl and fl < r and fr > l and fb < t and ft > b then
                    local inside, p, depth = false, f, 0
                    while p and depth < 16 do
                        if p == nav then inside = true break end
                        p, depth = Call(p, "GetParent"), depth + 1
                    end
                    if not inside then
                        found = found + 1
                        Frame("cover " .. found, f)
                    end
                end
            end
        end
        f = Global(EnumerateFrames, f)
    end
    Add("scanned ", scanned, ", covering ", found)
end

local function WindowState()
    Add("[window]")
    local W = R.Workshop
    local A = W and W.AuctionUI
    Add("Workshop=", tostring(W ~= nil), " AuctionUI=", tostring(A ~= nil), " ready=", tostring(A and A.ready or false),
        " QuietForged=", tostring(R.QuietForged ~= nil), " DesignComponents=", tostring(R.DesignComponents ~= nil),
        " NavHealth=", tostring(A and A.NavHealth ~= nil or false))
    if not A then return end
    local root = A.Frame()
    if not root then Add("window not built yet: open the Auction House first") return end
    Add("context=", tostring(A.Context()), " page=", tostring(A.Mode()))
    local f, depth = root, 0
    while f and depth < 8 do Frame("ancestor " .. depth, f) f, depth = Call(f, "GetParent"), depth + 1 end
    local nav = root.nav
    Frame("navigation", nav)
    Frame("content", root.content)
    local count = 0
    for _ in pairs(A.nav) do count = count + 1 end
    Add("buttons expected=5 actual=", count, " navigation children=", select("#", Call(nav, "GetChildren")))
    local ctx = root.quietForgedContext
    for _, key in ipairs({ "browse", "shopping", "lists", "sell", "owned" }) do
        local b = A.nav[key]
        Frame("button " .. key, b)
        if b then
            local text = b.text
            local file, size = Call(text, "GetFont")
            local cr, cg, cb, ca = Call(text, "GetTextColor")
            local status
            for _, c in pairs({ b.quietForgedContext, ctx }) do
                if c.FontStatus and not status then status = Call(c, "FontStatus", text) end
            end
            Add("    text='", tostring(Call(text, "GetText")), "' shown=", tostring(Call(text, "IsShown")), " alpha=", N(Call(text, "GetAlpha")),
                " width=", N(Call(text, "GetStringWidth")), " color=", N(cr), ",", N(cg), ",", N(cb), ",", N(ca))
            Add("    font=", tostring(file), " ", N(size), " status=", tostring(status), " art=", tostring(Call(b.art, "GetTexture")),
                " styled=", tostring(b.quietForgedRow ~= nil), " selected=", tostring(b.on))
        end
    end
    local assets, shown = {}, {}
    for _, c in ipairs({ ctx, nav and nav.quietForgedContext, A.nav.browse and A.nav.browse.quietForgedContext }) do
        for key, state in pairs(c and c.assets or {}) do
            if not shown[key] and state == "rejected" then shown[key] = true assets[#assets + 1] = key end
        end
    end
    Add("rejected textures: ", #assets == 0 and "none" or table.concat(assets, ", "))
    if A.NavHealth then
        local ok, healthy, problems = pcall(A.NavHealth)
        Add("navigation check: ", not ok and ("ERROR " .. tostring(healthy)) or healthy and "passed" or table.concat(problems, "; "))
    end
    local ok, s = pcall(function() return R.AuctionHost.Presentation(root, true) end)
    if ok and s then Add("window geometry: ", tostring(s.why), " usable=", tostring(s.usable)) end
    if nav then Occluders(root, nav) end
end

local function Faults()
    Add("[errors TwichUI caught this session]")
    local list = R.RecentFaults or {}
    if #list == 0 then Add("none") end
    for _, e in ipairs(list) do Add(e) end
end

local extras = {}
--- Another feature can add its own section: fn(add) calls add("text", ...) once
--- per line. Same rules as above: read only, no names, realms, guilds or chat.
--- Registering the same title again replaces it.
function D.Register(title, fn)
    for _, e in ipairs(extras) do if e.title == title then e.fn = fn return end end
    extras[#extras + 1] = { title = title, fn = fn }
end

-- The search thread's lines, when that build has them.
D.Register("Search", function(add)
    local report = R.Workshop and R.Workshop.AuctionSearchReport
    if type(report) ~= "function" then add("not available in this build") return end
    for _, line in ipairs(report() or {}) do add(tostring(line)) end
end)

--- The report as one string. Reading only.
function D.Report(reason)
    local previous = out
    out = {}
    Add("TwichUI Auction House report, ", D.BUILD)
    Add("reason: ", reason or "requested by player")
    for _, section in ipairs({ Environment, HostState, WindowState, Faults }) do
        local ok, err = pcall(section)
        if not ok then Add("section failed: ", tostring(err)) end
    end
    for _, e in ipairs(extras) do
        Add("[", e.title, "]")
        local ok, err = pcall(e.fn, Add)
        if not ok then Add("section failed: ", tostring(err)) end
    end
    local text = table.concat(out, "\n"):gsub("|", "||")
    out = previous
    return text
end

-- Called before any repair, so the failing state is what gets reported.
function D.Capture(reason)
    local ok, text = pcall(D.Report, reason)
    if ok then captured, notes = text, {} end
end
function D.Note(text) notes[#notes + 1] = (text:gsub("|", "||")) end
function D.Captured() return captured end

local window
local function Window()
    if window then return window end
    local ok, f = pcall(CreateFrame, "Frame", "TwichUIAHDiagnoseWindow", UIParent, "BasicFrameTemplateWithInset")
    if not ok then
        -- Without the game's template, a plain dark box with its own close button.
        f = CreateFrame("Frame", nil, UIParent)
        local back = f:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints() back:SetColorTexture(0, 0, 0, 0.95)
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT") close:SetScript("OnClick", function() f:Hide() end)
    end
    f:SetSize(640, 440) f:SetPoint("CENTER") f:SetFrameStrata("FULLSCREEN_DIALOG") f:SetToplevel(true)
    f:EnableMouse(true) f:SetMovable(true) f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving) f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local help = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    help:SetPoint("TOPLEFT", 14, -32) help:SetPoint("TOPRIGHT", -14, -32)
    help:SetText("The report is selected. Press Ctrl+C (Cmd+C on a Mac), then paste it into your message.")
    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -56) scroll:SetPoint("BOTTOMRIGHT", -32, 14)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true) edit:SetAutoFocus(false) edit:SetMaxLetters(0)
    edit:SetFontObject("ChatFontSmall") edit:SetWidth(590)
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    scroll:SetScrollChild(edit)
    f.edit = edit
    window = f
    return f
end

function D.Show()
    local text = D.Report()
    if captured then
        text = text .. "\n\n===== captured earlier, when the check failed =====\n" .. captured .. "\n" .. table.concat(notes, "\n")
    end
    local f = Window()
    f:Show() f:Raise()
    f.edit:SetText(text)
    f.edit:SetCursorPosition(0)
    f.edit:SetFocus()
    f.edit:HighlightText()
end
