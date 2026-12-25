-- Support Center (support/): attribution, grouping, restricted values, session ignore, report validation and the
-- inbox. All errors and reports here are synthetic; nothing is sent to anyone.
dofile(TESTS .. "harness.lua")

local c = MakeClient("Rich", { "!!!TwichUI" })
c.TwichUIDB = { modules = {} }
local SECRET = {}
c.issecretvalue = function(v) return v == SECRET end
c.GetTime = function() return c.NOW or 0 end   -- the burst window follows the test's clock
local events = {}
c.EventRegistry = { RegisterCallback = function(_, name, fn, owner) events[name] = function(...) fn(owner, ...) end end }
for _, f in ipairs({ "Capture", "Report", "Share" }) do
  local chunk = assert(loadfile(ROOT .. "support/" .. f .. ".lua")); setfenv(chunk, c); chunk("!!!TwichUI", {})
end
c.LOADED["!!!TwichUI"] = true; c.FireEvent("ADDON_LOADED", "!!!TwichUI")
local R = c.TwichUI
local S = assert(R.Support, "the service exists")
local P = S.Report
assert(c.TwichUISupportDB and S.Store() == c.TwichUISupportDB, "history is kept account-wide")

local A = "Interface/AddOns/"
local function Stack(...)
    local out = {}
    for _, f in ipairs({ ... }) do out[#out + 1] = "[" .. A .. f .. "]:10: in function <x>" end
    return table.concat(out, "\n")
end

-- Attribution: ours, someone else's, and unclear.
assert(S.Attribute(A .. "!!!TwichUI/auction/Host.lua:42: boom", "") == "ours")
assert(S.Attribute(A .. "Other/x.lua:1: boom", Stack("Other/x.lua")) == nil, "another addon's error is not ours")
assert(S.Attribute(A .. "Other/x.lua:1: boom", Stack("Other/x.lua", "!!!TwichUI/Core.lua")) == "unknown", "only in the stack: unclear")
assert(S.Attribute(A .. "!!!TwichUI/libs/LibStub/LibStub.lua:1: boom", Stack("Other/x.lua", "!!!TwichUI/Core.lua")) == "unknown",
    "a shared library called by another addon is not provably ours")
assert(S.Attribute(A .. "Blizzard_X/y.lua:3: bad argument", Stack("Blizzard_X/y.lua", "TwichUI_Workshop/a.lua")) == "ours")
local taint = "attempted to iterate a table that cannot be accessed while tainted (execution tainted by '!!!TwichUI')"
assert(S.Attribute(taint, "") == "ours", "no file, no stack: the client's taint note names us")
assert(S.Attribute((taint:gsub("!!!TwichUI", "Other")), "") == nil, "tainted by another addon is not ours")
assert(S.Context():find("aura displays live", 1, true), "an incident can say what was running")

-- Grouping: repeats count, they don't pile up.
local msg = A .. "!!!TwichUI/auction/Host.lua:42: attempt to index a nil value"
for _ = 1, 500 do S.Capture(msg, Stack("!!!TwichUI/auction/Host.lua"), {}) end
assert(#S.Incidents() == 1 and S.Incidents()[1].count == 500 and S.Incidents()[1].feature == "Auction House")
S.Capture(A .. "!!!TwichUI/auction/Host.lua:50: something else", "", {})
assert(#S.Incidents() == 2, "a different error in the same feature is its own incident")
S.Capture(A .. "Other/x.lua:1: boom", "", {})
assert(#S.Incidents() == 2)

-- Restricted values never cause a second error.
S.Capture(SECRET, Stack("!!!TwichUI/healer/Watch.lua"), {})
local hidden = S.Incidents()[3]
assert(hidden and hidden.hidden and hidden.message:find("restricted", 1, true))
S.Capture(SECRET, SECRET, {})
assert(#S.Incidents() == 3, "nothing to attribute it by")

-- The history is bounded.
S.Set("keep", 5)
for i = 1, 20 do
    c.NOW = (c.NOW or 0) + 11   -- past the burst window
    S.Capture(A .. "!!!TwichUI/map/View.lua:" .. i .. ": e", "", {})
end
assert(#S.Incidents() <= 5, "kept " .. #S.Incidents())
S.Set("keep", 50)

-- A report is rebuilt from known fields only; bad ones are refused.
local inc = S.Incidents()[1]
local report = P.Build(inc, "what I was doing")
report.extra = "not wanted"
local clean = assert(P.Clean(report))
assert(clean.extra == nil and clean.note == "what I was doing" and clean.fp == inc.fp)
assert(P.Format(clean, "Friend"):find(inc.fp, 1, true))
assert(P.Clean("text") == nil and P.Clean({ schema = 9 }) == nil)
report.id = "../etc"; assert(P.Clean(report) == nil, "a malformed id")
report.id = inc.fp .. "-1"; report.message = string.rep("x", 100000)
assert(#P.Clean(report).message == 2000, "oversized text is cut")

-- The inbox: a retried report is one entry, different reporters are counted apart, and spam stops.
local answers = {}
R.Share.SendControl = function(to, m) answers[#answers + 1] = { to = to, ok = m.ok, code = m.code } end
local function Arrive(from, id)
    local r = P.Build(inc)
    r.id = id or r.id
    R.Share.handlers.errreport(from, { id = r.id, report = r }, "WHISPER")
end
Arrive("Ann-Realm"); Arrive("Ann-Realm"); Arrive("Bo-Realm")
assert(#S.Inbox() == 2 and answers[2].ok == true, "a retry is stored once and still confirmed")
local group = S.InboxGroups()[1]
assert(group.reporterCount == 2 and group.submissions == 2 and group.occurrences == 2 * inc.count)
for i = 1, 20 do Arrive("Spam-Realm", inc.fp .. "-" .. i) end
assert(#S.Inbox() == 12 and answers[#answers].code == "busy")
S.Set("receive", false); Arrive("Cal-Realm")
assert(answers[#answers].code == "off" and #S.Inbox() == 12)

-- BugGrabber takes the client's handler: its event carries an id, and the error is looked up with it.
S.Clear()
local grabbed = { message = msg, stack = Stack("!!!TwichUI/auction/Host.lua") }
c.BugGrabber = { GetErrorByID = function(_, id) if id == tostring(grabbed) then return grabbed end end }
c.FireEvent("PLAYER_LOGIN")
assert(S.source == "buggrabber")
assert(events["BugGrabber.BugGrabbed"], "listening")(tostring(grabbed))
assert(#S.Incidents() == 1 and S.Incidents()[1].ownership == "ours" and S.heard.grabber == 1)
assert(#S.Status() == 3)

-- Other addons: nothing until asked for, then under their own name and never as ours.
S.Clear()
local theirs = A .. "Other/x.lua:1: boom"
S.Capture(theirs, Stack("Other/x.lua"), {}); assert(#S.Incidents() == 0)
S.Set("others", true); c.NOW = (c.NOW or 0) + 11
S.Capture(theirs, Stack("Other/x.lua"), {})
local other = S.Incidents()[1]
assert(other and other.ownership == "other" and other.feature == "Other" and other.module == "Other")
assert(P.Format(P.Build(other)):find("not TwichUI", 1, true) and P.Clean(P.Build(other)).ownership == "other")
S.Set("others", false); S.Capture(theirs, Stack("Other/x.lua"), {}); assert(other.count == 1, "off again")

-- An interrupted send is kept and can be retried; a late answer to an earlier send still counts.
do
    local sent, timers = {}, {}
    S.transport = { PROTOCOL = 2, FullName = function(n) return n end, SameName = function(a, b) return a == b end,
        SelfName = function() return "Rich" end, Short = function(n) return n end, Realmless = function() return false end,
        Blocked = function() return false end, Route = function(to) return { "WHISPER", to } end,
        SendControl = function(_, m) sent[#sent + 1] = m end, After = function(_, fn) timers[#timers + 1] = fn end }
    S.Clear(); c.NOW = (c.NOW or 0) + 11
    S.Capture(msg, Stack("!!!TwichUI/auction/Host.lua"), {})
    S.Capture(A .. "!!!TwichUI/map/View.lua:1: other", "", {})
    local first, second = S.Incidents()[1], S.Incidents()[2]
    assert(S.Send(first.fp, "Friend")); timers[1](); assert(first.delivery.stage == "failed")
    assert(S.Send(first.fp, "Friend"), "retry") ; assert(sent[2].id == sent[1].id, "the same report id, so it is not doubled")
    timers[2]()
    assert(S.Send(second.fp, "Friend"))
    R.Share.handlers.errack("Friend", { id = first.delivery.id, ok = true })
    assert(first.delivery.stage == "delivered" and second.delivery.stage ~= "delivered")
    S.transport, S.outgoing = nil, nil
end

-- Ignore and clear.
S.Ignore(inc.fp); assert(S.ignored[inc.fp])
S.Clear(); assert(#S.Incidents() == 0 and #S.Inbox() == 12, "clearing history keeps received reports")
S.Set("capture", false); S.Capture(msg, "", {}); assert(#S.Incidents() == 0)
-- A reload keeps the journal, the received reports and the choices.
do
    S.Set("capture", true); S.SetRecipient("Veylen Ashby"); c.NOW = (c.NOW or 0) + 11
    S.Capture(msg, Stack("!!!TwichUI/auction/Host.lua"), {})
    local again = MakeClient("Rich", { "!!!TwichUI" })
    again.TwichUIDB, again.TwichUISupportDB = { modules = {} }, c.TwichUISupportDB
    for _, f in ipairs({ "Capture", "Report", "Share" }) do
        local chunk = assert(loadfile(ROOT .. "support/" .. f .. ".lua")); setfenv(chunk, again); chunk("!!!TwichUI", {})
    end
    again.LOADED["!!!TwichUI"] = true; again.FireEvent("ADDON_LOADED", "!!!TwichUI")
    local A2 = again.TwichUI.Support
    assert(#A2.Incidents() == 1 and A2.Incidents()[1].session == 0 and #A2.Inbox() == 12 and A2.Recipient():find("Veylen", 1, true))
end
-- One fault reached two ways is one incident; another line of the same file is another.
do
    S.Set("capture", true); S.Clear(); c.NOW = (c.NOW or 0) + 11
    local bad = A .. "TwichUI_Settings/center/Bindings.lua:570: attempt to call a nil value"
    S.Capture(bad, Stack("TwichUI_Settings/center/Bindings.lua", "TwichUI_Settings/center/Shell.lua"), {})
    S.Capture(bad, Stack("TwichUI_Settings/center/Bindings.lua", "TwichUI_Settings/center/Sidebar.lua"), {})
    assert(#S.Incidents() == 1 and S.Incidents()[1].count == 2)
    S.Capture((bad:gsub(":570:", ":580:")), "", {})
    assert(#S.Incidents() == 2)
end

-- The game's error window: kept shut only for a recorded TwichUI error that our notice can speak for.
do
    local g = MakeClient("Rich", { "!!!TwichUI" })
    g.TwichUIDB = { modules = {} }
    local hooks, window = {}, { shown = false }
    function window:IsShown() return self.shown end
    function window:Show() self.shown = true end
    function window:Hide() self.shown = false; if hooks.OnHide then hooks.OnHide() end end
    function window:HookScript(name, fn) hooks[name] = fn end
    function window:DisplayMessageInternal() end
    g.ScriptErrorsFrame = window
    g.hooksecurefunc = function(target, name, hook)
        local was = target[name]
        target[name] = function(...) was(...); hook(...) end
    end
    window.DisplayMessageInternal = function(self) self.shown = true end   -- as the game: it opens for an error
    for _, f in ipairs({ "Capture", "Report", "Share" }) do
        local chunk = assert(loadfile(ROOT .. "support/" .. f .. ".lua")); setfenv(chunk, g); chunk("!!!TwichUI", {})
    end
    g.LOADED["!!!TwichUI"] = true; g.FireEvent("ADDON_LOADED", "!!!TwichUI")
    local G = g.TwichUI.Support
    local ours = A .. "!!!TwichUI/auction/Host.lua:42: boom"
    local function Raise(message) window:DisplayMessageInternal(message, 0, "") end
    Raise(ours)
    assert(window.shown, "with no notice loaded the game's window is left alone")
    window:Hide(); G.notice = true
    Raise(ours); assert(not window.shown, "a repeat of ours stays shut")
    G.ShowGameErrors(); assert(window.shown, "and opens again if our notice is turned away")
    window:Hide()
    Raise(A .. "Other/x.lua:1: boom"); assert(window.shown, "another addon's error shows")
    Raise(ours); assert(window.shown, "a window already open is not closed under the player")
    window:Hide(); G.noticeFailed = true
    Raise(ours); assert(window.shown, "a broken notice hides nothing")
    window:Hide(); G.noticeFailed = false; G.Set("capture", false)
    Raise(A .. "!!!TwichUI/auction/Host.lua:77: new"); assert(window.shown, "not recorded, not hidden")
end
print("OK support")
