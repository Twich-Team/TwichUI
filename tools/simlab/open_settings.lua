-- Simulator lab fixture (docs/simulator-lab.md): opens one real settings page through TwichUI's one entry point,
-- R:OpenSettings, and says what it found. Run by tools/simlab/smoke.sh with --exec-lua; never packaged or loaded by
-- the game. It reads state and opens the window, the same way /tui does; it builds nothing of its own.
local PAGE = SIMLAB_PAGE or "qol"

-- The simulator's A_Print reaches stdout; plain print goes to the chat frame in the screenshot command.
local Out = rawget(_G, "A_Print") or print
local function Say(...)
    local parts = { "SIMLAB" }
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    Out(table.concat(parts, " "))
end

local R = rawget(_G, "TwichUI")
Say("core", R ~= nil)
if not R then return end

local life = R.Life and R.Life.Snapshot() or {}
Say("life", "savedVariables=" .. tostring(life.savedVariables), "configReady=" .. tostring(life.configReady),
    "hooksRun=" .. tostring(life.hooksRun), "hookFailures=" .. tostring(life.hookFailures),
    "loggedIn=" .. tostring(life.loggedIn), "inWorld=" .. tostring(life.inWorld))
for code, count in pairs(life.notes or {}) do Say("note", code, count) end

local ok, why = R:OpenSettings(PAGE)
Say("open", PAGE, ok, why)

local UI = R.SettingsUI
Say("companion", UI ~= nil, "loaded=" .. tostring(C_AddOns.IsAddOnLoaded("TwichUI_Settings")))
if not UI then return end

-- Pages rebuilt for the Settings Center open there; the rest still open in the previous window.
local center = R.SettingsCenter
if center and center.IsShown() then UI = center end
local win = UI.Frame()
local function Window(label)
    Say(label, win ~= nil, win and win:GetName(), "shown=" .. tostring(win and win:IsShown()),
        "alpha=" .. tostring(win and win:GetAlpha()),
        "size=" .. tostring(win and win:GetWidth()) .. "x" .. tostring(win and win:GetHeight()))
end
Window("window-opening")

-- The window fades in on OnUpdate, and the screenshot command runs only a few ticks after this script. Upstream's
-- manual clock lets that same fade finish, in steps the size of frames (one long step is cut short by the fader).
-- Read-only evidence for the one native capability absent in Forever v0.1.37. Do not replace the API or its ticker.
local voice = C_VoiceChat and C_VoiceChat.CanAccessSettings
local native = type(voice) == "function" and debug.getinfo(voice, "S").what == "C"
local voiceOK, voiceError = pcall(voice)
Say("voice-capability", "native=" .. tostring(native), "unavailable=" .. tostring(not voiceOK and
    voiceError == "C_VoiceChat.CanAccessSettings: settings access has not been supplied"))
A_Admin.SetManualClock(GetTime())
Say("smoke-clock", "begin")
Say("tick", "t=" .. tostring(GetTime()))
-- Six seconds covers a native 5 s ticker regardless of startup phase; do not shorten the window to avoid it.
for _ = 1, 120 do
    A_Admin.AdvanceTime(0.05)
    Say("tick", "t=" .. tostring(GetTime()))
end
Say("smoke-clock", "end")
Window("window-settled")

local stats = R.SettingsUI.Stats()
Say("stats", "described=" .. tostring(stats.described), "drawn=" .. tostring(stats.drawn),
    "searchIndex=" .. tostring(stats.searchIndex))
Say("page", (UI.Selected()))
local view, list
if UI == center then view = center.Workspace(); list = view and view.focus else view = UI.View(PAGE); list = view and view.rows end
local rows = 0
for _ in pairs(list or {}) do rows = rows + 1 end
Say("view", view ~= nil, "rows=" .. rows)
