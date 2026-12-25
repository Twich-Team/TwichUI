-- Loads a staged Retail development build (tools/client_build.py) on a stand-in client, in .toc order, and drives it:
-- login with TwichUI's action bars on, the slash commands, every settings page and the two tool addons. Run by
-- tests/test_retail_build.py:  lua5.1 tests/retail_load.lua <stage> [<wow-ui-retail>]
--
-- With the Retail interface source, only the C_ functions and events its API documentation lists exist, so a call or
-- a registration Retail does not have fails here. Everything else is a stand-in: nothing here is proof about taint,
-- combat, secure actions, hidden values or how anything looks.
local STAGE, SOURCE = assert(arg[1], "the stage folder"), arg[2]
local HERE = arg[0]:match("^(.*)[/\\]") or "."
ROOT = STAGE .. "/!!!TwichUI/"
dofile(HERE .. "/harness.lua")

local problems, seen = {}, {}
local function Problem(text)
    if not seen[text] then seen[text] = true problems[#problems + 1] = text end
end

---------------------------------------------------------------------------
-- What Retail documents
---------------------------------------------------------------------------
local namespaces, events = {}, nil
if SOURCE then
    events = {}
    local folder = SOURCE .. "/Interface/AddOns/Blizzard_APIDocumentationGenerated/"
    for name in io.popen("ls '" .. folder .. "'"):lines() do
        local chunk = name:match("%.lua$") and loadfile(folder .. name)
        if chunk then
            setfenv(chunk, setmetatable({ APIDocumentation = { AddDocumentationTable = function(_, t)
                for _, e in ipairs(t.Events or {}) do events[e.LiteralName] = true end
                if t.Namespace then
                    local space = namespaces[t.Namespace] or {}
                    namespaces[t.Namespace] = space
                    for _, f in ipairs(t.Functions or {}) do space[f.Name] = true end
                end
            end } }, { __index = function() return setmetatable({}, { __index = function() return setmetatable({}, { __index = function() return 0 end }) end }) end }))
            pcall(chunk)
        end
    end
    assert(namespaces.C_ActionBar and events.PLAYER_LOGIN, "the Retail API documentation was not read")
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
local frames = {}
local VERBS = { "Set", "Get", "Is", "Has", "Can", "Create", "Enable", "Disable", "Register", "Unregister", "Clear", "Start",
    "Stop", "Lock", "Unlock", "Raise", "Lower", "Add", "Remove", "Play", "Pause", "Finish", "Restart", "Apply", "Reset",
    "Hook", "Click", "Highlight", "Unhighlight", "Scroll", "Insert", "Adjust", "Show", "Hide", "Update", "Init",
    "Enumerate", "Num", "Rotate", "Calculate", "Does", "Execute", "Wrap", "Unwrap", "Force", "Release", "Acquire" }
local client

local function Frame(kind, name, parent, template)
    local f = { kind = kind, name = name, parent = parent, template = template or "", scripts = {}, hooks = {},
        events = {}, attributes = {}, shown = true, width = 100, height = 20, children = {}, points = {} }
    setmetatable(f, { __index = function(self, key)
        -- fields a template may or may not bring, never methods
        if type(key) ~= "string" or key == "ScrollBar" or key == "ScrollChild" or key == "SpellCastAnimFrame"
            or key == "InterruptDisplay" or key == "TargetReticleAnimFrame" then return nil end
        if (key:find("Texture$") or key:find("Frame$") or key:find("Bar$")) and not key:find("^[SGC]et")
            and not key:find("^Create") and not key:find("^Clear")
            and not key:find("^Add") and not key:find("^Remove") then return nil end
        for _, verb in ipairs(VERBS) do
            if key:sub(1, #verb) == verb then
                if verb == "Create" then return function(_, n) return Frame(key:sub(7), n, self) end end
                if verb == "Get" then
                    if key:find("Texture$") or key:find("FontString$") or key:find("Region$") then
                        return function() self["_" .. key] = self["_" .. key] or Frame("Texture", nil, self) return self["_" .. key] end
                    end
                    return function() return 0 end
                end
                if verb == "Is" or verb == "Has" or verb == "Can" or verb == "Does" then return function() return false end end
                return function() end
            end
        end
    end })
    if parent and rawget(parent, "children") then parent.children[#parent.children + 1] = f end
    if name then client[name] = f end
    return f
end

local methods = {}
function methods.SetScript(f, n, fn) f.scripts[n] = fn end
function methods.GetScript(f, n) return f.scripts[n] end
function methods.HasScript() return true end
function methods.HookScript(f, n, fn) f.hooks[n] = f.hooks[n] or {} table.insert(f.hooks[n], fn) end
function methods.RegisterEvent(f, e)
    if events and not events[e] then error("Retail has no event " .. tostring(e), 2) end
    f.events[e] = true
end
function methods.RegisterUnitEvent(f, e) methods.RegisterEvent(f, e) end
function methods.UnregisterEvent(f, e) f.events[e] = nil end
function methods.UnregisterAllEvents(f) f.events = {} end
function methods.IsEventRegistered(f, e) return f.events[e] == true end
local function Run(f, script, ...)
    if f.scripts[script] then f.scripts[script](f, ...) end
    for _, h in ipairs(f.hooks[script] or {}) do h(f, ...) end
end
function methods.Show(f) if not f.shown then f.shown = true Run(f, "OnShow") end end
function methods.Hide(f) if f.shown then f.shown = false Run(f, "OnHide") end end
function methods.SetShown(f, on) if on then methods.Show(f) else methods.Hide(f) end end
function methods.IsShown(f) return f.shown end
function methods.IsVisible(f) return f.shown end
function methods.SetAttribute(f, k, v)
    f.attributes[k] = v
    -- what the button library's secure snippet does on the real client (snippets do not run here): a button takes
    -- the kind of the state it is in
    local state = type(k) == "string" and k:match("^labtype%-(.+)$")
    if state and tostring(f.attributes.state) == state then f.attributes.type = v end
    Run(f, "OnAttributeChanged", k, v)
end
function methods.GetAttribute(f, k) return f.attributes[k] end
function methods.GetName(f) return f.name end
function methods.GetParent(f) return f.parent end
function methods.SetParent(f, p) f.parent = p end
function methods.GetChildren(f) return unpack(f.children) end
function methods.GetObjectType(f) return f.kind end
function methods.IsProtected() return true, true end
function methods.SetSize(f, w, h) f.width, f.height = w, h or w end
function methods.GetSize(f) return f.width, f.height end
function methods.SetWidth(f, w) f.width = w end
function methods.SetHeight(f, h) f.height = h end
function methods.GetWidth(f) return f.width end
function methods.GetHeight(f) return f.height end
function methods.SetPoint(f, ...) f.points[#f.points + 1] = { ... } end
function methods.ClearAllPoints(f) f.points = {} end
function methods.GetNumPoints(f) return #f.points end
function methods.GetPoint(f, i) return unpack(f.points[i or 1] or { "CENTER", nil, "CENTER", 0, 0 }) end
function methods.GetCenter() return 960, 540 end
function methods.GetLeft() return 0 end
function methods.GetRight(f) return f.width end
function methods.GetTop(f) return f.height end
function methods.GetBottom() return 0 end
function methods.GetRect(f) return 0, 0, f.width, f.height end
function methods.GetScale() return 1 end
function methods.GetEffectiveScale() return 1 end
function methods.GetAlpha(f) return f.alpha or 1 end
function methods.SetAlpha(f, a) f.alpha = a end
function methods.GetFrameLevel() return 1 end
function methods.GetFrameStrata() return "MEDIUM" end
function methods.GetID(f) return f.id or 0 end
function methods.SetID(f, id) f.id = id end
function methods.SetText(f, t) f.text = t Run(f, "OnTextChanged", false) end
function methods.GetText(f) return f.text or "" end
function methods.SetFormattedText(f, fmt, ...) f.text = fmt:format(...) end
function methods.GetStringWidth() return 100 end
function methods.GetUnboundedStringWidth() return 100 end
function methods.GetStringHeight() return 12 end
function methods.GetLineHeight() return 12 end
function methods.GetNumLines() return 1 end
function methods.GetFont(f) return f.font or "Fonts\\FRIZQT__.TTF", f.fontSize or 12, "" end
function methods.SetFont(f, path, size) f.font, f.fontSize = path, size return true end
function methods.GetTextColor() return 1, 1, 1, 1 end
function methods.GetVertexColor() return 1, 1, 1, 1 end
function methods.GetColor() return 1, 1, 1, 1 end
function methods.IsEnabled(f) return f.enabled ~= false end
function methods.SetEnabled(f, on) f.enabled = on and true or false end
function methods.SetChecked(f, v) f.checked = v end
function methods.GetChecked(f) return f.checked end
function methods.SetValue(f, v) f.value = v end
function methods.GetValue(f) return f.value or 0 end
function methods.GetMinMaxValues() return 0, 1 end
function methods.GetVerticalScroll() return 0 end
function methods.GetVerticalScrollRange() return 0 end
function methods.GetNumRegions() return 0 end
function methods.GetRegions() end
function methods.SetScrollChild(f, child) f.scrollChild = child end
function methods.GetScrollChild(f) return f.scrollChild end

local made = Frame
Frame = function(kind, name, parent, template)
    local f = made(kind, name, parent, template)
    for k, v in pairs(methods) do rawset(f, k, v) end
    return f
end
-- the parts the game's button templates bring
local PARTS = { "icon", "Icon", "cooldown", "Count", "HotKey", "Name", "Flash", "Border", "NormalTexture", "IconMask",
    "SlotBackground", "SlotArt", "NewActionTexture", "SpellHighlightTexture", "AutoCastOverlay", "Arrow", "BorderShadow",
    "FlyoutArrowContainer", "FlyoutBorderShadow", "FlyoutArrow", "FlyoutBorder", "SpellHighlightAnim", "levelLinkLockIcon", "BottomDivider", "RightDivider", "LevelLinkLockIcon", "cooldownContainer",
    "CheckedTexture", "HighlightTexture",
    "PushedTexture", "Glow", "chargeCooldown", "lossOfControlCooldown" }

---------------------------------------------------------------------------
-- The client
---------------------------------------------------------------------------
local printed = {}
local function Nothing() end
local function Prepare(env)
    client = env
    env.CreateFrame = function(kind, name, parent, template)
        local f = Frame(kind, name, parent, template)
        if type(template) == "string" and template:find("Button") then
            for _, part in ipairs(PARTS) do rawset(f, part, Frame("Texture", nil, nil)) end
        end
        frames[#frames + 1] = f
        return f
    end
    env.CreateFont = function(name) return Frame("Font", name) end
    env.CreateColor = function(r, g, b, a)
        return { r = r, g = g, b = b, a = a, GetRGB = function() return r, g, b end, GetRGBA = function() return r, g, b, a end,
            WrapTextInColorCode = function(_, t) return t end }
    end
    env.CreateFromMixins = function(...)
        local out = {}
        for i = 1, select("#", ...) do for k, v in pairs((select(i, ...)) or {}) do out[k] = v end end
        return out
    end
    env.Mixin = function(out, ...)
        for i = 1, select("#", ...) do for k, v in pairs((select(i, ...)) or {}) do out[k] = v end end
        return out
    end
    env.UIParent = Frame("Frame", "UIParent")
    env.UIParent.width, env.UIParent.height = 1920, 1080
    env.WorldFrame = Frame("Frame", "WorldFrame")
    env.GameTooltip = Frame("GameTooltip", "GameTooltip")
    for _, font in ipairs({ "GameFontNormal", "GameFontNormalSmall", "GameFontNormalLarge", "GameFontHighlight",
        "GameFontHighlightSmall", "GameFontDisable", "GameFontDisableSmall", "ChatFontNormal", "NumberFontNormal",
        "NumberFontNormalSmallGray", "GameFontHighlightSmallOutline", "NumberFontNormalSmall", "NumberFontNormal",
        "GameFontHighlightLarge", "GameFontNormalHuge", "SystemFont_Shadow_Small" }) do env[font] = Frame("Font", font) end
    -- the game's own bars, as Blizzard_ActionBar names them
    for _, name in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
        "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar", "MainMenuBarVehicleLeaveButton" }) do
        Frame("Frame", name, env.UIParent)
    end
    env.CooldownFrame_Set, env.CooldownFrame_Clear = Nothing, Nothing
    env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    env.WOW_PROJECT_ID, env.WOW_PROJECT_MAINLINE = 1, 1
    env.GetBuildInfo = function() return "12.1.7", "71586", "Dec 2026", 120107 end
    env.UnitClass = function() return "Warrior", "WARRIOR", 1 end
    env.UnitRace = function() return "Human", "Human", 1 end
    env.UnitLevel = function() return 80 end
    env.UnitExists = function(u) return u == "player" end
    env.UnitFullName = function() return "Tester", "Realm" end
    env.IsLoggedIn = function() return true end
    env.IsInInstance = function() return false, "none" end
    env.IsMounted, env.IsResting = function() return false end, function() return false end
    env.UnitAffectingCombat = function() return false end
    env.GetCursorPosition = function() return 0, 0 end
    env.GetPhysicalScreenSize = function() return 1920, 1080 end
    env.GetScreenWidth, env.GetScreenHeight = function() return 1920 end, function() return 1080 end
    env.GetCursorInfo, env.GetActionInfo = Nothing, Nothing
    env.PickupAction, env.PickupPetAction, env.PickupSpell, env.ClearCursor = Nothing, Nothing, Nothing, Nothing
    env.GetBindingKey = function(command) if command == "ACTIONBUTTON1" then return "1" end end
    env.GetBindingAction = function() return "" end
    env.GetBindingText = function(k) return k end
    env.SetOverrideBindingClick, env.ClearOverrideBindings, env.SetOverrideBinding = Nothing, Nothing, Nothing
    env.RegisterStateDriver, env.UnregisterStateDriver = Nothing, Nothing
    env.RegisterUnitWatch, env.UnregisterUnitWatch = Nothing, Nothing
    env.SecureHandlerSetFrameRef, env.SecureHandlerWrapScript, env.SecureHandlerExecute = Nothing, Nothing, Nothing
    env.GetActionBarToggles = function() return true, true, false, false, false, false, false end
    env.GetCVar = function() return "0" end
    env.GetCVarBool = function() return false end
    env.SetCVar = Nothing
    env.GetNumShapeshiftForms = function() return 2 end
    env.GetShapeshiftFormInfo = function(n) return 100 + n, n == 1, true, 2457 end
    env.GetShapeshiftFormCooldown = function() return 0, 0, 1 end
    env.GetPetActionInfo = Nothing
    env.GetPetActionCooldown = function() return 0, 0, 1 end
    env.GetPetActionSlotUsable = function() return true end
    env.IsModifiedClick = function() return false end
    env.IsShiftKeyDown, env.IsControlKeyDown, env.IsAltKeyDown = function() return false end, function() return false end, function() return false end
    env.issecretvalue = function() return false end
    env.canaccessvalue = function() return true end
    env.GetErrorCallstackHeight = Nothing
    env.debuglocals = function() return "" end
    env.debugprofilestop = function() return 0 end
    env.collectgarbage = collectgarbage
    env.UpdateAddOnMemoryUsage, env.GetAddOnMemoryUsage = Nothing, function() return 0 end
    env.PlaySound, env.PlaySoundFile, env.StopSound = Nothing, function() return true end, Nothing
    env.StaticPopupDialogs, env.UISpecialFrames = {}, {}
    env.StaticPopup_Show, env.StaticPopup_Hide = Nothing, Nothing
    env.print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
    env.geterrorhandler = function() return function(e) Problem("error handler: " .. tostring(e)) end end
    env.seterrorhandler = Nothing
    env.securecall = function(f, ...) return f(...) end
    env.strsplit = function(sep, s)
        local out = {}
        for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
        return unpack(out)
    end
    env.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
    env.tContains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
    env.CopyTable = function(t) local o = {} for k, v in pairs(t) do o[k] = type(v) == "table" and env.CopyTable(v) or v end return o end
    env.RAID_CLASS_COLORS = { WARRIOR = env.CreateColor(.78, .61, .43, 1) }
    env.Enum = setmetatable({}, { __index = function(t, k) local v = setmetatable({}, { __index = function() return 0 end }) t[k] = v return v end })
    env.Settings = { RegisterCanvasLayoutCategory = function() return { GetID = function() return 1 end } end,
        RegisterAddOnCategory = Nothing }
    env.FireEvent = function(e, ...)
        for _, f in ipairs(frames) do if f.events[e] then Run(f, "OnEvent", e, ...) end end
    end

    -- C_ functions: exactly those Retail documents, answering nothing unless the stand-in says otherwise
    local own = { C_Timer = env.C_Timer, C_AddOns = env.C_AddOns, C_ChatInfo = env.C_ChatInfo }
    for name, space in pairs(namespaces) do
        local t = own[name] or (name:find("^C_") and {}) or nil
        if not t then t = {} name = "_unused" end
        for fn in pairs(space) do if not t[fn] then t[fn] = Nothing end end
        env[name] = t
    end
    -- Without the Retail source nothing says which functions exist. What the action bars and their library need
    -- answers nothing then, instead of missing.
    if not SOURCE then
        for _, name in ipairs({ "C_ActionBar", "C_LevelLink" }) do
            env[name] = setmetatable({}, { __index = function() return Nothing end })
        end
    end
end

local function Toc(addon)
    local files = {}
    for line in io.lines(STAGE .. "/" .. addon .. "/" .. addon .. ".toc") do
        line = line:gsub("\r", ""):gsub("%s+$", "")
        if line ~= "" and not line:find("^#") then files[#files + 1] = (line:gsub("\\", "/")) end
    end
    return files
end
local META = {}
for line in io.lines(STAGE .. "/!!!TwichUI/!!!TwichUI.toc") do
    local k, v = line:match("^## ([%w%-]+): (.*)$")
    if k then META[k] = v end
end

local ADDONS = { "!!!TwichUI", "TwichUI_Settings", "TwichUI_Diagnostics", "TwichUI_DeveloperLab" }
local c = MakeClient("Tester", ADDONS, { files = Toc("!!!TwichUI"), prepare = Prepare })
c.C_AddOns.GetAddOnMetadata = function(_, field) return META[field] end
c.C_AddOns.LoadAddOn = function(name)
    if c.LOADED[name] then return true end
    for _, addon in ipairs(ADDONS) do
        if addon == name then
            for _, f in ipairs(Toc(name)) do
                local chunk = assert(loadfile(STAGE .. "/" .. name .. "/" .. f))
                setfenv(chunk, c)
                chunk(name, {})
            end
            c.LOADED[name] = true
            c.FireEvent("ADDON_LOADED", name)
            return true
        end
    end
    return false, "MISSING"
end

local function Step(what, fn)
    local ok, err = xpcall(fn, debug.traceback)
    if not ok then Problem(what .. ": " .. tostring(err)) end
    for _ = 1, 3 do
        local ran, why = xpcall(FlushTimers, debug.traceback)
        if not ran then Problem(what .. " (timer): " .. tostring(why)) end
    end
    local R = c.TwichUI
    for i, fault in ipairs(R.RecentFaults) do Problem(what .. ": " .. fault) R.RecentFaults[i] = nil end
end

c.TwichUIDB = { modules = { actionBars = true, partyPins = true } }
local R = c.TwichUI
c.LOADED["!!!TwichUI"] = true
Step("ADDON_LOADED", function() c.FireEvent("ADDON_LOADED", "!!!TwichUI") end)
Step("PLAYER_LOGIN", function() c.FireEvent("PLAYER_LOGIN") end)
Step("PLAYER_ENTERING_WORLD", function() c.FireEvent("PLAYER_ENTERING_WORLD", true, false) end)
-- saved data from an older copy starts with its features off; then the player turns the bars on
if R:Enabled("actionBars") or R:Enabled("partyPins") then Problem("older saved switches were left on") end
if not (c.TwichUIDB.retailHarness and c.TwichUIDB.retailHarness.before.partyPins) then Problem("the old switches were not kept") end
Step("bars on", function() R:SetEnabled("actionBars", true) end)
Step("events", function()
    for _, e in ipairs({ "UPDATE_BINDINGS", "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID", "UPDATE_SHAPESHIFT_FORMS",
        "UPDATE_SHAPESHIFT_COOLDOWN", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_UPDATE_COOLDOWN", "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",
        "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
        c.FireEvent(e, 1)
    end
end)

assert(R.Client and R.Client.flavor == "retail", "the adapter did not identify the client")
if R.ActionBars.status ~= "running" then Problem("action bars are " .. tostring(R.ActionBars.StatusText())) end
for _, key in ipairs({ "partyPins", "reminders", "barGlows", "npcMap", "setupSharing", "chronicle" }) do
    if R.DEFAULT_MODULES[key] then Problem("on by default in Retail: " .. key) end
end

local commands = { "help", "bars status", "bind", "bind", "unlock", "unlock", "support", "support status", "diagnostics",
    "perf", "layout", "profile diagnose", "version", "share", "dev" }
-- and every command the core knows, the left-out features' too: each must answer, not fail
for line in io.lines(ROOT .. "Core.lua") do
    local name = line:match('^%s*{ name = "([%w?]+)", usage')
    if name then commands[#commands + 1] = name end
end
for _, command in ipairs(commands) do Step("/tui " .. command, function() R.RunCommand(command) end) end

Step("settings", function() R:OpenSettings() end)
local opened = 0
if R.SettingsKit then
    local keys = {}
    for _, page in ipairs(R.SettingsKit.list) do
        if page.failed then Problem("settings page did not describe: " .. page.key) end
        keys[#keys + 1] = page.key
    end
    for _, group in ipairs(R.SettingsCenter.categories) do keys[#keys + 1] = "category:" .. group.key end
    for _, key in ipairs({ "explore", "whatsNew", "layoutStudio", "interfaceOwnership" }) do keys[#keys + 1] = key end
    for _, key in ipairs(keys) do
        Step("page " .. key, function() R:OpenSettings(key) opened = opened + 1 end)
    end
else
    Problem("the settings window did not load")
end
for _, addon in ipairs(ADDONS) do
    if addon ~= "!!!TwichUI" and not c.LOADED[addon] then Problem("never loaded: " .. addon) end
end
for _, group in ipairs(R.SettingsCenter and R.SettingsCenter.categories or {}) do
    local used = group.key == "home"
    for _, page in ipairs(R.SettingsKit.list) do used = used or page.group == group.key end
    if not used then Problem("a settings group with no page: " .. group.key) end
end
Step("bars off", function() R.RunCommand("bars off") end)

for _, line in ipairs(printed) do
    if line:find("can't do", 1, true) or line:find("Retail DEVELOPMENT", 1, true) then print(line) end
    if line:find("could not start", 1, true) then Problem(line) end
end
print(("pages opened: %d; action bars: %s; documentation: %s"):format(opened, R.ActionBars.StatusText(), SOURCE and "Retail" or "none"))
if #problems > 0 then
    print(#problems .. " problem(s):")
    for i = 1, math.min(#problems, 25) do print(" - " .. problems[i]:sub(1, 900)) end
    os.exit(1)
end
print("OK")
