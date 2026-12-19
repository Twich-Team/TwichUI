-- TwichUI settings: Echoes of Faith (echoes/). The switch, where and when the temporary debug tracker shows and how it
-- looks, a simulated preview that runs the same model without a Priest or a fight, and a status line for the live tracker.
-- Nothing here reads a unit; the page only calls echoes/Config.lua and the engine's own functions.

local R = TwichUI
local K = R.SettingsKit

local function Echo() return R.Echoes end
local function Cfg() return R.EchoesConfig end
local function On() return R:Enabled("echoesOfFaith") end
local function Available() return Echo() ~= nil and Cfg() ~= nil end

local function StateWords()
    local s = Echo().GetState()
    local words = s.status == "active" and ("Active on " .. ((s.recipient and s.recipient.name) or "someone")) or (s.status == "idle" and "No prayer active" or "Not known yet")
    local c = s.confidence == "verified" and "verified" or (s.confidence == "estimated" and "estimated" or "unknown")
    return words .. " (" .. c .. (Echo().IsPreview() and ", simulated" or "") .. ")"
end

-- (the cup is Healer Watch's spare icon, borrowed until the feature has artwork of its own)
K.Page({
    key = "echoesOfFaith", name = "Echoes of Faith", icon = "healerWatchDrink", order = 97, group = "addons",
    description = "Follow your own Prayer of Mending: who has it, how many charges are left, how long it lasts and when you can cast it again.",
    keywords = "priest prayer of mending echoes faith charges jump tracker healer cooldown debug",
    overview = { label = "Echoes of Faith", tip = "Your own Prayer of Mending, tracked.", status = function() return K.OnOff(On()) end },
    when = Available,
    build = function()
        local E, C = Echo(), Cfg()
        K.Header("Echoes of Faith", "Follows only your own Prayer of Mending, for Priests. This first version shows a plain debug tracker so the tracking can be checked in the game; the artwork comes later. It only reads and shows: it never casts or acts for you.")
        local main = K.Toggle("echoesOfFaith", "Enable Echoes of Faith",
            "Off by default. Watches your Prayer of Mending casts and your group's helpful auras. Does nothing on a character that is not a Priest, except the simulated preview below.")
        local resettable = {}
        local function Setting(key, label)
            local kind = type(C.DEFAULTS[key])
            local s = K.Proxy("echoes" .. key:sub(1, 1):upper() .. key:sub(2),
                kind == "boolean" and K.BOOL or (kind == "string" and K.STRING or K.NUMBER), label, C.DEFAULTS[key],
                function() return C.Get(key) end, function(v) C.Set(key, v) end)
            if s then resettable[#resettable + 1] = { setting = s, default = C.DEFAULTS[key] } end
            return s
        end
        K.Status("Tracking now", StateWords, function()
            if not On() then return "Echoes of Faith is off." end
            if not E.Available() then return "This character is not a Priest: only the simulated preview works." end
            local s = E.GetState()
            if s.stale then return "The game is hiding auras right now: what you see is the last reading, not confirmed." end
            if s.confidence == "estimated" then return "Worked out from your cast and a timer, not confirmed by the game." end
            return "Verified means the game's own aura data said so just now."
        end)

        K.Header("Portrait display", "A plain, opt-in icon by your player portrait that keeps working in combat: the game's own timer and charge count, shown only when the game confirms your Prayer of Mending. A question mark means it cannot be verified right now. It never guesses from casts. /tui eof native prints brief diagnostics.")
        K.Under(K.Checkbox(Setting("nativeDisplay", "Show beside the player portrait"),
            "Shows the spell icon with the game's countdown and charge count while your Prayer of Mending is confirmed. Scale and opacity below apply to it too."), main, On)

        K.Under(K.Checkbox(Setting("slotDisplay", "Use the game's native aura slots (experimental)"),
            "Replaces the portrait display above with the game's own aura containers for you and your party. The game draws the icon, countdown and charges itself, so it can keep working in combat. /tui eof slots reports what it can."), main, On)

        K.Under(K.Dropdown(Setting("theme", "Slot theme"), function() return C.CHOICES.theme end,
            "Plain boxes, or the Dawnweaver ornament: a border around a Priest's portrait with five crystals the game lights to match your charges. Needs the native aura slots. Dawnweaver replaces the Class Portrait Priest art while on; switch back to Plain to get it back."), main, On)

        K.Header("Tracker", "A plain panel for checking the tracking. Use Unlock to move it, then drag.")
        K.Under(K.Dropdown(Setting("visibility", "Show"), function() return C.CHOICES.visibility end,
            "Always, only in combat, or only out of combat. The simulated preview always shows."), main, On)
        K.Under(K.Checkbox(Setting("hideIdle", "Hide when no prayer is active"),
            "Hides the panel until you have a Prayer of Mending out. Off by default so you can see the idle and unknown states."), main, On)
        K.Under(K.Checkbox(Setting("debug", "Debug mode"),
            "Adds a line saying where each reading came from (aura, cast, last reading), whether the game lets addons read auras and how many other Priests' prayers were seen."), main, On)
        K.Under(K.Checkbox(Setting("unlocked", "Unlock to move"),
            "Lets you drag the tracker. Lock it again when you are done. Moving is not possible in combat."), main, On)
        K.Under(K.Slider(Setting("scale", "Scale (%)"), 50, 200, "Size of the tracker."), main, On)
        K.Under(K.Slider(Setting("opacity", "Opacity (%)"), 20, 100, "How solid the tracker is."), main, On)
        K.Under(K.Button("Tracker position", "Reset", function() C.ResetPlace() end, "Puts the tracker back where it starts."), main, On)

        K.Header("Simulated preview", "Runs the same tracking model on made-up events, so you can see a cast, a jump, a used charge, hidden auras, an expiry and the cooldown finishing without a group or a fight. Nothing is read from the game and nothing is cast.")
        K.Button("Preview", "Start / stop", function()
            if E.IsPreview() then R.EchoesSim.Stop() else R.EchoesSim.Start() end
            if K.RefreshValues then K.RefreshValues() end
        end, "Shows the tracker with simulated data until you stop it or close settings.")
        for _, a in ipairs(R.EchoesSim.ACTIONS) do
            K.Button(a[2], "Run", function()
                local ok, why = R.EchoesSim.Do(a[1])
                if not ok and why then R.Print("Echoes of Faith: %s", why) end
                if K.RefreshValues then K.RefreshValues() end
            end, a[3])
        end

        K.Header("What is verified", "The tracker says how sure it is. Verified: read from the game's aura data just now. Estimated: worked out from your own cast and a timer, or the last reading while the game hides auras. Unknown: nothing to go on. The maximum number of charges is not given by the game's aura data, so it is shown as assumed (marked *) until a higher count is seen.")
        K.ResetButton("Echoes of Faith settings", resettable, C.ResetSettings,
            "Restores scale, opacity, visibility and the other choices. Keeps the switch and the place.")
    end,
})

-- the simulation belongs to this window: it ends with it
if R.OnSettingsClosed then
    R.OnSettingsClosed(function() if R.EchoesSim and R.EchoesSim.Active() then R.EchoesSim.Stop() end end)
end
