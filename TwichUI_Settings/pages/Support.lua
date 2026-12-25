-- TwichUI settings: Support Center (support/). The rows here are its preferences, so search finds them; the
-- workspace itself is center/Support.lua.

local R = TwichUI
local K = R.SettingsKit
local S = R.Support
if not S then return end

local function Toggle(key, variable, label, tip)
    return K.ProxyToggle(variable, label, tip, S.DEFAULTS[key], function() return S.Get(key) end, function(v) S.Set(key, v) end)
end
local function Choice(key, variable, label, tip, varType, options)
    return K.Choice(variable, label, tip, varType or K.STRING, S.DEFAULTS[key], function() return S.Get(key) end, function(v) S.Set(key, v) end, options)
end

local function Sounds()
    local LSM = LibStub("LibSharedMedia-3.0", true)
    local out = {}
    for _, name in ipairs(LSM and LSM:List("sound") or {}) do out[#out + 1] = { name, name } end
    return out
end

K.Page({
    key = "support", icon = "troubleshooting", name = "Support Center", order = 105, group = "config",
    description = "Errors TwichUI ran into, what they were, and sending them to someone who can fix them.",
    keywords = "support error bug report crash lua stack send recipient inbox received journal performance memory cpu",
    overview = {
        label = "Support Center", tip = "Errors TwichUI ran into, and sending them on.",
        status = function()
            local n = S.Unread()
            return n > 0 and (n .. " new") or (R.GREY .. "No new errors|r")
        end,
    },
    build = function()
        local rows = {}
        S.rows = rows
        K.Header("Error capture")
        rows.capture = Toggle("capture", "supportCapture", "Capture TwichUI errors", "Records errors from TwichUI's own code on this computer. Nothing is sent unless you press Send.")
        rows.others = Toggle("others", "supportOthers", "Also catch other addons' errors", "Off unless you turn it on. Each is named for the addon it came from, never as a TwichUI error.")
        rows.keep = Choice("keep", "supportKeep", "Incidents to keep", "Older ones are removed first.", K.NUMBER,
            { { 20, "20" }, { 50, "50" }, { 100, "100" }, { 200, "200" } })
        K.Header("Notifications")
        rows.notify = Toggle("notify", "supportNotify", "Show a notice for a new error", "A compact card. It never takes your keyboard or stops you playing.")
        rows.combat = Choice("combat", "supportCombat", "During combat", "When to show a notice for an error that happens in a fight.", K.STRING,
            { { "defer", "Wait until combat ends" }, { "show", "Show it right away" } })
        rows.place = K.Choice("supportPlace", "Notice position", "Where the card appears. To put it anywhere else, move it in Unlock Mode.",
            K.STRING, S.DEFAULTS.place, function() return S.Get("place") end, function(v) S.Set("at", nil); S.Set("place", v) end,
            { { "top", "Top centre" }, { "topright", "Top right" }, { "bottomright", "Bottom right" } })
        rows.sound = Toggle("sound", "supportSound", "Play a sound", "Once for a new error, not for repeats.")
        rows.soundName = Choice("soundName", "supportSoundName", "Error sound", "Any registered sound.", K.STRING, Sounds)
        rows.raise = K.Button("Test the Support Center", "Raise a real error", function()
            K.CloseOptions()   -- so the notice is in view
            S.RaiseTestError()
        end, "Throws a real, harmless Lua error from TwichUI so you can see the notice, hear the sound, find it in the journal and send it. Same as /tui support test.")
        rows.test = K.Button("Sound preview", "Play", function() S.PlaySound() end, "Plays the chosen error sound.")
        rows.mute = K.ProxyToggle("supportMute", "Mute all notices until reload", "Errors are still recorded.", false,
            function() return S.muted end, function(v) S.Mute(v) end)
        K.Header("Reports from others")
        rows.receive = Toggle("receive", "supportReceive", "Accept error reports", "Lets other TwichUI players send you a report when they choose to. A report is only ever read, never run.")
    end,
})
