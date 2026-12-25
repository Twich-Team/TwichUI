-- TwichUI Support Center: error capture, grouping and history (docs/support-center.md).
-- One service for every TwichUI module. It only listens: the client's own error window is post-hooked
-- (hooksecurefunc), BugGrabber is listened to through its own event, and no error handler is replaced.
-- AddLuaErrorHandler would be the additive way, but on Forever it asserts issecure(), so addons can't call it.
-- Local variable dumps are never read or kept.

local R = TwichUI
local S = {}
R.Support = S

local VERSION = 1
local MAX_MESSAGE, MAX_STACK, MAX_CRUMBS, MAX_PENDING = 2000, 6000, 20, 30
local BURST, BURST_WINDOW = 25, 10          -- full captures allowed per window; repeats of a known error are only counted
S.SCHEMA = VERSION

local DEFAULTS = {
    capture = true,          -- record TwichUI's errors
    others = false,          -- also record other addons' errors, each under its own name
    notify = true,           -- show the notice for a new one
    combat = "defer",        -- "defer" the notice until combat ends, or "show"
    place = "top",           -- "top", "topright" or "bottomright"
    at = nil,                -- { x, y } of its centre once moved in Unlock Mode
    sound = true,
    soundName = "TwichUI Error",
    keep = 50,               -- incidents kept
    recipient = nil,         -- "First Last" or "Name-Realm"
    receive = true,          -- take reports other players send
}
S.DEFAULTS = DEFAULTS

-- Session only
S.ignored, S.muted, S.dropped, S.source = {}, false, 0, "none"
S.heard = { game = 0, grabber = 0 }
local crumbs, pending, recent, listeners = {}, {}, {}, {}
S.RECENT_MAX = 200
local db                                      -- TwichUISupportDB once loaded

local function Now() return (time and time()) or 0 end
S.Now = Now
local function Wipe(t) for k in pairs(t) do t[k] = nil end end   -- also runs offline (the Developer Lab)
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end

-- A value as text, or nil when it is restricted or can't be read. Never compares a secret.
local function Safe(v, max)
    if Secret(v) then return nil end
    if type(v) ~= "string" then
        local ok, s = pcall(tostring, v)
        if not ok or Secret(s) then return nil end
        v = s
    end
    if max and #v > max then v = v:sub(1, max) .. " [cut]" end
    return v
end
S.Safe = Safe

-- Takes out what identifies a person or an account.
local function Scrub(text)
    if not text then return text end
    text = text:gsub("WTF[/\\]Account[/\\][^:\"']+", "WTF/Account/<account>")
    text = text:gsub("Player%-%d+%-%x+", "Player-<guid>")
    text = text:gsub("[%a\128-\255]+#%d%d%d%d+", "<battletag>")
    local me = UnitName and UnitName("player")
    if type(me) == "string" and not Secret(me) and #me > 2 then
        text = text:gsub(me:gsub("(%W)", "%%%1"), "<player>")
    end
    return text
end
S.Scrub = Scrub

function S.OnChange(fn) listeners[#listeners + 1] = fn end
local function Changed(kind, incident)
    for _, fn in ipairs(listeners) do pcall(fn, kind, incident) end
end
S.Changed = Changed

---------------------------------------------------------------------------
-- Settings and storage (account-wide, outside profiles: TwichUISupportDB)
---------------------------------------------------------------------------
local function Root()
    if db then return db end
    return pending
end

function S.Get(key)
    local t = db and db.settings
    if t and t[key] ~= nil then return t[key] end
    return DEFAULTS[key]
end

function S.Set(key, value)
    if not db then return false end
    db.settings[key] = value
    if key == "keep" then S.Prune() end
    Changed("settings")
    return true
end

function S.Store() return db end
function S.Incidents() return db and db.incidents or pending end

function S.Find(fp)
    for _, inc in ipairs(S.Incidents()) do
        if inc.fp == fp then return inc end
    end
end

function S.Unread()
    local n = 0
    for _, inc in ipairs(S.Incidents()) do
        if not inc.read then n = n + 1 end
    end
    return n
end

function S.Prune()
    local list, keep = S.Incidents(), math.max(5, math.min(200, tonumber(S.Get("keep")) or 50))
    -- other addons' errors make room first, so they never push ours out
    local function Older(a, b)
        if (a.ownership == "other") ~= (b.ownership == "other") then return a.ownership == "other" end
        return (a.last or 0) < (b.last or 0)
    end
    while #list > keep do
        local oldest = 1
        for i = 2, #list do
            if Older(list[i], list[oldest]) then oldest = i end
        end
        table.remove(list, oldest)
    end
end

function S.Remove(fp)
    local list = S.Incidents()
    for i = #list, 1, -1 do
        if list[i].fp == fp then table.remove(list, i) end
    end
    Wipe(recent)
    Changed("incidents")
end

function S.Clear()
    Wipe(S.Incidents()); Wipe(recent); Wipe(S.ignored)
    Changed("incidents")
end

function S.MarkRead(fp, read)
    local inc = S.Find(fp)
    if inc then inc.read = read ~= false; Changed("incidents", inc) end
end

function S.Ignore(fp) S.ignored[fp] = true; Changed("session") end

-- Whether a new incident earns a notice, and whether it may show now.
function S.ShouldNotify(inc)
    return S.Get("notify") and not S.muted and not S.ignored[inc.fp] and (inc.ownership == "ours" or inc.ownership == "other") and inc.kind == "lua"
end
function S.NoticeReady(inCombat) return S.Get("combat") == "show" or not inCombat end
function S.Mute(on) S.muted = on ~= false; Changed("session") end

---------------------------------------------------------------------------
-- Provenance
---------------------------------------------------------------------------
local function Meta(key, addon)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local ok, v = false, nil
    if get then ok, v = pcall(get, addon or R.ADDON, key) end
    return ok and type(v) == "string" and v ~= "" and v or nil
end

-- A release build has its version written into the .toc when it is packaged. A build from the source tree still
-- says 1.0.0 there, so it names the line it is being developed as (X-Release) instead.
local UNSTAMPED = "1.0.0"
function S.Version()
    local version, line = Meta("Version"), Meta("X-Release")
    if version == UNSTAMPED and line then return line .. " development" end
    return version or "unknown"
end
-- The commit: written into the .toc by the deploy step, else the one it writes into the Test Lab's.
function S.Build()
    local build = Meta("X-Build") or Meta("X-TwichUI-Revision", "TwichUI_TestLab")
    return build and build:sub(1, 12) or "not recorded"
end
function S.Client()
    if not GetBuildInfo then return "unknown" end
    local ok, version, build = pcall(GetBuildInfo)
    return ok and ("%s (%s)"):format(tostring(version), tostring(build)) or "unknown"
end

-- A short note of what was going on. Only TwichUI's own, never anything about other players or chat.
function S.Crumb(text)
    text = Safe(text, 120)
    if not text then return end
    if #crumbs >= MAX_CRUMBS then table.remove(crumbs, 1) end
    crumbs[#crumbs + 1] = { t = Now(), text = text }
end

---------------------------------------------------------------------------
-- Attribution
---------------------------------------------------------------------------
local FEATURES = {
    adventure = "Adventure Center", auction = "Auction House", auraweave = "Auraweave", buffback = "Return the Favor",
    camping = "Camping Bar", chronicle = "Journey Chronicle", classbars = "Class Resources",
    classportrait = "Portrait Decorations", design = "Interface", echoes = "Echoes of Faith", execute = "Execute Range",
    gear = "Upgrade Hints", glows = "Action Bar Glows", groupfinder = "Group Finder", guides = "Guides",
    guildloc = "Guild Locations", hazard = "Hazard Alerts", healer = "Healer Watch", inventory = "Magic Inventory",
    loot = "Loot Rolls", map = "World Map", markers = "Markers", nav = "Navigation", npcs = "Vendors & Trainers",
    pins = "Party Pins", qol = "Quality of Life", reminders = "Reminders", setup = "Sharing", support = "Support Center",
    targetart = "Portrait Decorations", timeflow = "Timeflow", unlock = "Unlock Mode",
}
local ADDONS = {
    TwichUI_Settings = "Settings Center", TwichUI_Workshop = "Workshop", TwichUI_Fishing = "Fishing",
    TwichUI_Diagnostics = "Diagnostics",
    TwichUI_NavData = "Navigation", TwichUI_DeveloperLab = "Developer Lab", TwichUI_TestLab = "Test Lab",
}
local function OurAddon(folder) return folder == "!!!TwichUI" or ADDONS[folder] ~= nil end

local function AddOnInfo(folder, key)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if not get then return nil end
    local ok, v = pcall(get, folder, key)
    if not ok or type(v) ~= "string" then return nil end
    v = v:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return v ~= "" and v or nil
end

function S.FeatureName(folder, path)
    local dir = path and path:match("^([%w_]+)[/\\]")
    if folder == "!!!TwichUI" then return FEATURES[dir or ""] or "TwichUI" end
    return ADDONS[folder] or AddOnInfo(folder, "Title") or folder
end

-- Every "AddOns/<folder>/<file>:<line>" in a text, in order. A path the game shortened with "..." is read too.
local function Frames(text, out)
    out = out or {}
    if not text then return out end
    -- a long path is cut from the left ("...ns/!!!TwichUI/..."), which can take "AddOns/" with it
    text = text:gsub("%.%.%.[^\n\"]-(!!!TwichUI[/\\])", "AddOns/%1"):gsub("%.%.%.[^\n\"]-(TwichUI_%w+[/\\])", "AddOns/%1")
    text = text:gsub("%.%.%.[dOns]*[/\\]", "AddOns/"):gsub("AddOns[/\\]AddOns[/\\]", "AddOns/")
    for folder, file, line in text:gmatch("AddOns[/\\]([^/\\\n]+)[/\\]([^:\n\"%]]+%.%a%a%a)[\"%]]*:(%d+)") do
        out[#out + 1] = { folder = folder, file = (file:gsub("\\", "/")), line = tonumber(line) }
    end
    return out
end
S.Frames = Frames

-- Frames that say nothing about who was at fault: the game's own, the shared libraries (another addon may be the
-- one using the copy loaded from our folder) and the two places that pass errors on.
local function Passing(f)
    return f.folder:match("^Blizzard_") or (OurAddon(f.folder) and (f.file:match("^libs/") or f.file:match("^support/Capture")))
end

-- Errors raised where the game shows us no code (its secure environment) have no file or stack; all that names
-- anyone is the client's own "(execution tainted by 'Folder')". The frame it gives back has no file or line.
local function Tainter(message)
    local folder = message and message:match("tainted by '([^'\n]+)'")
    if folder then return { folder = folder } end
end

-- "ours", with the frame it rests on; "unknown" when TwichUI is involved but not provably at fault; nil when not ours.
function S.Attribute(message, stack)
    local at = Frames(message)[1]
    local frames = Frames(stack)
    if at and not Passing(at) then
        if OurAddon(at.folder) then return "ours", at end
        for _, f in ipairs(frames) do
            if OurAddon(f.folder) and not Passing(f) then return "unknown", f end
        end
        return nil
    end
    for _, f in ipairs(frames) do
        if not Passing(f) then
            if OurAddon(f.folder) then
                -- thrown in a library or the game's code, called straight from ours
                return "ours", f
            end
            break
        end
    end
    for _, f in ipairs(frames) do
        if OurAddon(f.folder) and not Passing(f) then return "unknown", f end
    end
    if at then
        if OurAddon(at.folder) then return "unknown", at end
        return nil
    end
    local taint = Tainter(message)
    if taint and OurAddon(taint.folder) then return "ours", taint end
end

-- The frame of the addon that isn't ours where the error was thrown, or that called the game's code. nil when
-- that place is ours, or no addon is involved at all.
function S.OtherAddon(message, stack)
    local at = Frames(message)[1]
    if not at or Passing(at) then
        at = nil
        for _, f in ipairs(Frames(stack)) do
            if not Passing(f) then at = f; break end
        end
    end
    at = at or Tainter(message)
    if at and not OurAddon(at.folder) then return at end
end

---------------------------------------------------------------------------
-- What was running: an error with no stack can't say where it came from, so a new incident notes the restrictions
-- in force and which of our aura containers (the game's code runs inside them) were live.
---------------------------------------------------------------------------
local containers = setmetatable({}, { __mode = "k" })
function S.Watch(label, container) containers[container] = label end

local function Yes(object, method)
    local ok, v = pcall(function() return object[method](object) end)
    return ok and not Secret(v) and v == true
end

function S.Context()
    local parts = {}
    local types, active = Enum and Enum.AddOnRestrictionType, C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive
    if types and active then
        local on = {}
        for name, value in pairs(types) do
            local ok, v = pcall(active, value)
            if ok and not Secret(v) and v == true then on[#on + 1] = name end
        end
        table.sort(on)
        parts[1] = "restricted: " .. (on[1] and table.concat(on, ", ") or "nothing")
    end
    local made, live, labels = {}, {}, {}
    for container, label in pairs(containers) do
        if not made[label] then labels[#labels + 1], made[label], live[label] = label, 0, 0 end
        made[label] = made[label] + 1
        if Yes(container, "IsVisible") and Yes(container, "IsEnabled") then live[label] = live[label] + 1 end
    end
    table.sort(labels)
    for i, label in ipairs(labels) do labels[i] = ("%s %d of %d"):format(label, live[label], made[label]) end
    parts[#parts + 1] = "aura displays live: " .. (labels[1] and table.concat(labels, ", ") or "none made")
    return table.concat(parts, "; ")
end

-- FNV-like hash without bit operations.
local function Hash(text)
    local h = 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 4294967296 end
    return ("%08x"):format(h)
end

local function Normalize(message)
    local t = message:gsub("Interface[/\\]AddOns[/\\]", ""):gsub("%[string \"@?", ""):gsub("\"%]", "")
    t = t:gsub("0x%x+", "#"):gsub("(table: )%x+", "%1#"):gsub("(function: )%x+", "%1#")
    t = t:gsub("'[^'\n]*%d[^'\n]*'", "'#'"):gsub("%d%d%d+", "#")
    return t
end

-- The file and line of ours that a message names, when it names one.
local function Named(message)
    local path, line = message:match("([^%s:\"]+%.lua)\"?%]?:(%d+):")
    if not path or path:find("[/\\]libs[/\\]") then return nil end
    if not (path:find("TwichUI[/\\]") or path:find("TwichUI_%a+[/\\]")) then return nil end
    return path .. ":" .. line
end

function S.Fingerprint(message, stack)
    local parts = { Normalize(message) }
    -- A message that names our file and line says where it broke: the same fault reached by two routes is one.
    -- Otherwise the stack's frames tell faults apart.
    local where = Named(message)
    if where then parts[2] = where end
    local n = 0
    for _, f in ipairs(where and {} or Frames(stack)) do
        if OurAddon(f.folder) and not Passing(f) then
            parts[#parts + 1] = f.folder .. "/" .. f.file .. ":" .. f.line
            n = n + 1
            if n == 3 then break end
        end
    end
    return Hash(table.concat(parts, "|"))
end

---------------------------------------------------------------------------
-- Recording
---------------------------------------------------------------------------
local function Bump(inc)
    local now, version = Now(), S.Version()
    inc.last = now
    inc.count = (inc.count or 0) + 1
    inc.session = (inc.session or 0) + 1
    inc.combatLast = (InCombatLockdown and InCombatLockdown()) and true or false
    local b = inc.builds[version]
    if not b then b = { count = 0, first = now }; inc.builds[version] = b end
    b.count, b.last = b.count + 1, now
    inc.version = version
end

local burstAt, burstCount = 0, 0
local otherAt, otherCount = 0, 0        -- counted apart, so a noisy addon never crowds ours out
local function Allowed(other)
    local now = GetTime and GetTime() or 0
    if other then
        if now - otherAt > BURST_WINDOW then otherAt, otherCount = now, 0 end
        otherCount = otherCount + 1
        return otherCount <= BURST
    end
    if now - burstAt > BURST_WINDOW then burstAt, burstCount = now, 0 end
    burstCount = burstCount + 1
    return burstCount <= BURST
end

local function Wanted(ownership)
    if ownership == "other" then return S.Get("others") end
    return S.Get("capture")
end

local busy = false
-- message, stack: what the client gave. info: { kind, ownership, frame, during } when already known.
local function Record(message, stack, info)
    message = Safe(message, MAX_MESSAGE)
    local hidden = message == nil
    message = message or "[restricted: the game hid this message]"
    stack = Safe(stack, MAX_STACK)

    local key = message .. "\1" .. (stack or "")
    local known = recent[key]
    if known then
        if not Wanted(known.ownership) then return end
        Bump(known)
        Changed("repeat", known)
        return known
    end

    local ownership, frame = info.ownership, info.frame
    if not ownership then ownership, frame = S.Attribute(message, stack) end
    if ownership ~= "ours" then
        -- another addon's error is named for that addon, never for one of our features
        local theirs = S.OtherAddon(message, stack)
        if theirs then ownership, frame = ownership or "other", theirs end
    end
    if not ownership or not Wanted(ownership) then return end
    if not Allowed(ownership == "other") then S.dropped = S.dropped + 1; return end

    local fp = S.Fingerprint(message, stack)
    local inc = S.Find(fp)
    local isNew = not inc
    if isNew then
        local folder = frame and frame.folder or "!!!TwichUI"
        inc = {
            fp = fp, kind = info.kind or "lua", ownership = ownership, module = folder,
            file = frame and frame.file, line = frame and frame.line,
            feature = S.FeatureName(folder, frame and frame.file), during = info.during,
            message = Scrub(message), stack = stack and Scrub(stack), hidden = hidden or nil,
            first = Now(), count = 0, builds = {}, client = S.Client(), build = S.Build(),
            combat = (InCombatLockdown and InCombatLockdown()) and true or false,
            instance = IsInInstance and select(2, IsInInstance()) or nil,
            crumbs = {},
        }
        local ok, context = pcall(S.Context)
        inc.context = ok and context or nil
        if not OurAddon(folder) then inc.addonVersion = AddOnInfo(folder, "Version") end
        if frame and frame.file == "support/Test.lua" then inc.test, inc.feature = true, "Test error" end
        for i, c in ipairs(crumbs) do inc.crumbs[i] = { t = c.t, text = c.text } end
        local list = S.Incidents()
        list[#list + 1] = inc
    end
    Bump(inc)
    local held = 0
    for _ in pairs(recent) do held = held + 1 end
    if held >= S.RECENT_MAX then Wipe(recent) end   -- only a shortcut for repeats: the fingerprint still groups them
    recent[key] = inc
    if isNew then
        S.Prune()
        Changed("new", inc)
    else
        Changed("repeat", inc)
    end
    return inc
end

-- The one way in. Errors inside the capture itself are swallowed: play carries on, and nothing recurses.
-- Returns the incident the error was recorded under, or nothing.
function S.Capture(message, stack, info)
    if busy or not (S.Get("capture") or S.Get("others")) then return end
    busy = true
    local ok, inc = pcall(Record, message, stack, info or {})
    busy = false
    if not ok then S.failures = (S.failures or 0) + 1 return end
    return inc
end

---------------------------------------------------------------------------
-- Sources
---------------------------------------------------------------------------
local hint     -- set while R.Fault passes one of our caught errors on: its source in plain words
do
    local fault = R.Fault
    if fault then
        R.Fault = function(source, err)
            hint = Safe(source, 120)
            local ok, failure = pcall(fault, source, err)
            hint = nil
            if not ok then error(failure, 0) end
        end
    end
end

local function FromClient(message, stack)
    local during = hint
    local info = { during = during }
    if during and message ~= nil and not Secret(message) then
        -- one of our handlers caught it: it is ours even when the game threw it
        local ownership, frame = S.Attribute(Safe(message) or "", Safe(stack) or "")
        info.ownership, info.frame = "ours", ownership and frame or nil
    end
    return S.Capture(message, stack, info)
end

-- The game's own error window stays closed for a TwichUI error recorded here, because the Support Center's notice
-- speaks for it. It still opens for everything else, and again if that notice can't be shown. The window keeps the
-- error either way, and the player's scriptErrors setting is not touched.
local windowOpen, keptShut = false, false

-- S.notice is set by support/Notice.lua once it has loaded; S.noticeFailed once showing it raised an error.
local function NoticeCanSpeak() return S.notice and not S.noticeFailed and S.Get("notify") end

local function KeepShut(frame, inc)
    if not (inc and inc.ownership == "ours" and NoticeCanSpeak()) then return end
    -- the gamepad interface tracks the window's focus, so it is left to the game there
    if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then return end
    frame:Hide()
    windowOpen, keptShut = false, true
end

-- The notice was turned away (or broke): open the window this had closed.
function S.ShowGameErrors()
    local frame = _G.ScriptErrorsFrame
    if keptShut and frame then
        keptShut = false
        frame:Show()
        windowOpen = true
    end
end

do
    local frame = _G.ScriptErrorsFrame
    if hooksecurefunc and frame and frame.DisplayMessageInternal then
        windowOpen = frame.IsShown and frame:IsShown() or false
        if frame.HookScript then frame:HookScript("OnHide", function() windowOpen = false end) end
        local ok = pcall(hooksecurefunc, frame, "DisplayMessageInternal", function(window, message, messageType, stack)
            local was = windowOpen   -- a window the player already has open is never closed under them
            windowOpen = window.IsShown and window:IsShown() or false
            if messageType == 0 then
                S.heard.game = S.heard.game + 1
                local inc = FromClient(message, stack)
                if windowOpen and not was then KeepShut(window, inc) end
            end
        end)
        if ok then S.hooked, S.source = true, "game" end
    end
end

-- BugGrabber takes the client's error handler over, so the error window above hears nothing; BugGrabber itself
-- says what it caught. Current versions announce "BugGrabber.BugGrabbed" on EventRegistry with the error's id
-- (tostring of its table); older ones had their own callbacks and passed the table.
local function GrabbedError(grab, id)
    if type(grab) ~= "table" then return nil end
    if grab.GetErrorByID then
        local e = grab:GetErrorByID(id)
        if e then return e end
    end
    if grab.GetDB then
        local list = grab:GetDB()
        for i = #list, 1, -1 do
            if tostring(list[i]) == id then return list[i] end
        end
    end
end

local function Heard(...)
    for i = 1, select("#", ...) do
        local a = select(i, ...)
        local e
        if type(a) == "table" and a.message ~= nil then
            e = a
        elseif type(a) == "string" and not Secret(a) then
            local ok, found = pcall(GrabbedError, _G.BugGrabber, a)
            e = ok and type(found) == "table" and found or nil
        end
        if e then
            S.heard.grabber = S.heard.grabber + 1
            return FromClient(e.message, e.stack)
        end
    end
end

-- Listened for from the start: the event costs nothing when no BugGrabber is there to send it.
if EventRegistry and EventRegistry.RegisterCallback then
    S.listening = pcall(EventRegistry.RegisterCallback, EventRegistry, "BugGrabber.BugGrabbed", Heard, S)
end

local function CheckGrabber()
    local grab = _G.BugGrabber
    if type(grab) ~= "table" then return end
    local listening = S.listening and (grab.GetErrorByID or grab.GetDB)
    if not listening and grab.RegisterCallback then   -- an old BugGrabber
        if grab.setupCallbacks then pcall(grab.setupCallbacks) end
        listening = pcall(grab.RegisterCallback, S, "BugGrabber_BugGrabbed", Heard)
    end
    S.grabber, S.source = true, listening and "buggrabber" or "none"
end

-- What is attached and whether it has ever been called, for /tui support status.
function S.Status()
    local function OnOff(v) return v and "on" or "off" end
    return {
        ("Capture: TwichUI errors %s, other addons %s. %d in the journal."):format(
            OnOff(S.Get("capture")), OnOff(S.Get("others")), #S.Incidents()),
        ("Game's error window: %s; errors heard from it this session: %d."):format(
            S.hooked and "attached" or "not attached", S.heard.game),
        S.grabber and ("BugGrabber: installed and takes the game's errors; %s; errors heard from it: %d."):format(
            S.source == "buggrabber" and "listening to it" or "could not listen to it", S.heard.grabber)
            or "BugGrabber: not installed.",
    }
end

local function ActionEvent(kind)
    return function(addon, what)
        addon, what = Safe(addon), Safe(what, 200)
        if not addon or addon:match("^Blizzard_") then return end
        S.Capture(("%s action: %s tried to call %s"):format(kind, addon, what or "[restricted]"), nil,
            { kind = kind, ownership = OurAddon(addon) and "ours" or "other", frame = { folder = addon } })
    end
end

R:On("ADDON_ACTION_BLOCKED", ActionEvent("blocked"))
R:On("ADDON_ACTION_FORBIDDEN", ActionEvent("forbidden"))
R:On("PLAYER_LOGIN", CheckGrabber)
R:On("PLAYER_ENTERING_WORLD", function() S.Crumb("Entered the world") end)
R:On("PLAYER_REGEN_DISABLED", function() S.Crumb("Combat started") end)
R:On("PLAYER_REGEN_ENABLED", function() S.Crumb("Combat ended") end)

-- Adds the incidents caught while loading to the saved history.
R:OnInit(function()
    local saved = TwichUISupportDB
    if type(saved) ~= "table" then saved = {} end
    if type(saved.version) == "number" and saved.version > VERSION then
        return   -- made by a newer TwichUI: left as it is, and this session keeps its own in memory
    end
    saved.version = VERSION
    for _, key in ipairs({ "incidents", "inbox", "settings", "blocked" }) do
        if type(saved[key]) ~= "table" then saved[key] = {} end
    end
    for i = #saved.incidents, 1, -1 do
        local inc = saved.incidents[i]
        if type(inc) ~= "table" or type(inc.fp) ~= "string" or type(inc.message) ~= "string" then
            table.remove(saved.incidents, i)
        else
            inc.session = 0
            if type(inc.builds) ~= "table" then inc.builds = {} end
        end
    end
    local early = pending
    TwichUISupportDB, db = saved, saved
    for _, inc in ipairs(early) do
        local old = S.Find(inc.fp)
        if old then
            old.count, old.session, old.last = (old.count or 0) + inc.count, inc.session, inc.last
            for v, b in pairs(inc.builds) do
                local o = old.builds[v]
                if o then o.count, o.last = o.count + b.count, b.last else old.builds[v] = b end
            end
            for k, kept in pairs(recent) do if kept == inc then recent[k] = old end end
        else
            saved.incidents[#saved.incidents + 1] = inc
        end
    end
    Wipe(pending)
    S.Prune()
    Changed("loaded")
end)

---------------------------------------------------------------------------
-- A private copy of the service, for the Developer Lab's made-up errors: its own history, inbox, session choices
-- and transport. Nothing in it reaches the real journal, the notice or another player.
---------------------------------------------------------------------------
function S.Sandbox(transport)
    return { db = { version = VERSION, incidents = {}, inbox = {}, settings = {}, blocked = {} }, recent = {}, ignored = {},
        muted = false, dropped = 0, listeners = {}, reportListeners = {}, rate = {}, transport = assert(transport), burstAt = 0, burstCount = 0, otherAt = 0, otherCount = 0 }
end

function S.In(box, fn)
    local function Swap()
        db, box.db = box.db, db
        recent, box.recent = box.recent, recent
        listeners, box.listeners = box.listeners, listeners
        burstAt, box.burstAt = box.burstAt, burstAt
        burstCount, box.burstCount = box.burstCount, burstCount
        otherAt, box.otherAt = box.otherAt, otherAt
        otherCount, box.otherCount = box.otherCount, otherCount
        for _, key in ipairs({ "ignored", "muted", "dropped", "outgoing", "transport", "rate", "reportListeners" }) do
            S[key], box[key] = box[key], S[key]
        end
    end
    Swap()
    local ok, a, b = pcall(fn)
    Swap()
    if not ok then error(a, 0) end
    return a, b
end

function S.Open(fp, tab)
    S.focus, S.focusTab = fp, tab or (fp and "journal" or nil)
    local ok, why = R:OpenSettings("support")
    Changed("focus")
    return ok, why
end
