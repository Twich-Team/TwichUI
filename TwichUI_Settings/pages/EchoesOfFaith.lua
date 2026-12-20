-- Echoes of Faith settings: one stable page, grouped by the display being adjusted.
-- All preferences belong to echoes/Config.lua. Samples are private, made-up scenes.
local R, K = TwichUI, TwichUI.SettingsKit
local function Echo() return R.Echoes end
local function Cfg() return R.EchoesConfig end
local function On() return R:Enabled("echoesOfFaith") end
local function Available() return Echo() ~= nil and Cfg() ~= nil end

local function StateWords()
    local s = Echo().GetState()
    local words = s.status == "active" and ("Active on " .. ((s.recipient and s.recipient.name) or "someone"))
        or (s.status == "idle" and "No prayer active" or "Not known yet")
    local confidence = s.confidence == "verified" and "verified" or (s.confidence == "estimated" and "estimated" or "unknown")
    return words .. " (" .. confidence .. (Echo().IsPreview() and ", simulated" or "") .. ")"
end
local function PauseSample()
    local companion = R.SettingsCompanion
    if companion and companion.HideEchoesPreview then companion.HideEchoesPreview() end
end
local function Refresh() if K.RefreshValues then K.RefreshValues() end end

K.Page({
    key = "echoesOfFaith", name = "Echoes of Faith", icon = "echoesOfFaith", order = 97, group = "addons",
    description = "A living prayer beside its recipient, Dawnweaver around your portrait, and tools to check your own Prayer of Mending.",
    keywords = "priest prayer of mending echoes faith charges jump tracker healer cooldown debug divine messenger wisp orb party raid center centre corner overlay position preview",
    overview = { label = "Echoes of Faith", tip = "Your own Prayer of Mending, in a display you choose.", status = function() return K.OnOff(On()) end },
    when = Available,
    build = function()
        local E, C = Echo(), Cfg()
        local resettable = {}
        local function Setting(key, label)
            local kind = type(C.DEFAULTS[key])
            local setting = K.Proxy("echoes" .. key:sub(1, 1):upper() .. key:sub(2),
                kind == "boolean" and K.BOOL or (kind == "string" and K.STRING or K.NUMBER), label, C.DEFAULTS[key],
                function() return C.Get(key) end, function(value) C.Set(key, value) end)
            if setting then resettable[#resettable + 1] = { setting = setting, default = C.DEFAULTS[key] } end
            return setting
        end
        local function Live() return On() and E.Available() end
        local function LiveReason() return E.Available() and "Enable Echoes of Faith on Overview first." or "Live displays are available on a Priest. You can still customize and preview their appearance." end
        local function Enable(row, parent) return K.Under(row, parent, Live, LiveReason) end
        local function Open(row) if R.SettingsUI then R.SettingsUI.Navigate("echoesOfFaith", row) end end
        local function Card(title, what, summary, details)
            return K.Card({ title = title, icon = "echoesOfFaith", what = what, summary = summary,
                switch = false, inline = true, details = details })
        end

        K.Card({ title = "Echoes of Faith", icon = "echoesOfFaith", inline = true,
            what = "Give your own Prayer of Mending a place in your interface.",
            summary = function() return On() and "Enabled" or "Off · your choices are kept" end,
            consequence = "Live displays are for Priests. The sample works for every character, even while this is off.",
            details = { { "What does it track?", "Only your own Prayer of Mending. Divine Messenger and Dawnweaver use the game's aura display; the separate tracking panel labels any estimated or unknown information." } },
        })
        local main = K.Toggle("echoesOfFaith", "Enable Echoes of Faith", "Turn the live feature on for a Priest. Turning it off keeps every appearance and placement preference. Samples remain available without enabling anything.")
        main:AddModifyPredicate(E.Available)
        main.why = "Live tracking is available on a Priest. Appearance choices and samples work on every character."
        Card("Your displays", "Choose a display to customize. Divine Messenger and Dawnweaver can appear together.", function()
            return (C.Get("messengerEnabled") and "Messenger on" or "Messenger off") .. " · " .. (C.Get("slotDisplay") and C.Get("theme") == "dawnweaver" and "Dawnweaver selected" or "Portrait choices available")
        end)
        K.Button("Divine Messenger", "Customize", function() Open("echoesMessengerSize") end,
            "Open Messenger placement, size and light effects. Watch the isolated sample while making changes.")
        K.Button("Dawnweaver", "Customize", function() Open("echoesTheme") end,
            "Open the portrait ornament, its crystal glow and other Holy Light effects. Existing portrait choices are kept.")
        K.Button("Tracking and tests", "Open tools", function() Open("echoesDebug") end,
            "Open the plain tracking panel, original simulations and read-only diagnostics. These tools are separate from the visual sample.")

        K.Card({ title = "Divine Messenger", icon = "echoesOfFaith", inline = true,
            what = "A small companion of holy light follows the prayer's recipient.",
            summary = function() return C.Get("messengerEnabled") and "Enabled · customize below" or "Off · sample remains available" end,
            consequence = "Changes to real unit frames wait until combat ends. The sample updates while you customize.",
            details = {
                { "Which frames work?", "Supported Blizzard and EllesmereUI group frames. Other layouts show no messenger. Party behavior, raid layouts and pets still need acceptance in your installed client." },
                { "Does it fly between frames?", "Flight is unavailable while recipient transitions are restricted. The game hides the old messenger and shows the new one. Unsupported animations fall back to steady artwork." },
            },
        })
        local messenger = Enable(K.Checkbox(Setting("messengerEnabled", "Enable Divine Messenger"),
            "Show your own prayer beside or over its recipient's supported frame. This is independent of Dawnweaver and the portrait display."), main)
        K.Status("Messenger display", function()
            local M = R.EchoesMessenger
            local d = M and M.Diagnostics and M.Diagnostics()
            if not C.Get("messengerEnabled") or not On() then return "Off" end
            if not E.Available() then return "Priest required" end
            if d and d.pending then return "Changes waiting for combat to end" end
            return d and d.status == "ready" and "Supported frames attached" or "Waiting for supported frames"
        end, function() return "The live sample uses made-up values. It never enables tracking or proves combat behavior." end)
        Card("Where it appears", "Choose the groups and recipients that can show a messenger.")
        K.Checkbox(Setting("messengerParty", "Show in parties"), "Include supported party frames and your own frame when the layout provides one. This choice is kept while the feature is off.")
        K.Checkbox(Setting("messengerRaid", "Show in raids (experimental)"), "Include supported raid frames. Off by default while in-game raid acceptance is pending.")
        K.Checkbox(Setting("messengerPets", "Include pet frames (experimental)"), "Include valid pet recipients when the layout has a supported pet frame. A pet never places its messenger on a player's frame.")
        Card("Position", "Place the messenger outside a frame or directly over a chosen point.", function()
            return (C.Get("messengerPlacement") == "overlay" and "On the frame" or "Outside the frame") .. (" · size %d"):format(C.Get("messengerSize"))
        end)
        K.Dropdown(Setting("messengerPlacement", "Place the messenger"), function() return C.CHOICES.messengerPlacement end,
            "Outside the frame keeps the artwork beside an edge. On the frame places it over the center, an edge or a corner. Keep health text and healing indicators clear.")
        local side = K.Dropdown(Setting("messengerSide", "Attachment side"), function() return C.CHOICES.messengerSide end,
            "Which outer edge the messenger floats beside. Your choice stays saved when you switch to placement on the frame.")
        side:AddShownPredicate(function() return C.Get("messengerPlacement") == "outside" end)
        local point = K.Dropdown(Setting("messengerPoint", "Position on the frame"), function() return C.CHOICES.messengerPoint end,
            "Place the messenger over the center, one of four edges or one of four corners. Artwork passes clicks through; avoid covering useful healing information.")
        point:AddShownPredicate(function() return C.Get("messengerPlacement") == "overlay" end)
        K.Slider(Setting("messengerSize", "Messenger size"), C.LIMITS.messengerSize[1], C.LIMITS.messengerSize[2],
            "Size of the square artwork. The default 28 gives a luminous core roughly 21 by 19 UI units. The live sample shows the same size and placement.")
        K.Slider(Setting("messengerX", "Horizontal offset"), C.LIMITS.messengerX[1], C.LIMITS.messengerX[2],
            "Nudge left or right from the selected attachment point. Positive values move right. A zero offset uses the chosen point exactly.")
        K.Slider(Setting("messengerY", "Vertical offset"), C.LIMITS.messengerY[1], C.LIMITS.messengerY[2],
            "Nudge up or down from the selected attachment point. Positive values move up. Changes to live frames apply after combat.")
        K.Button("Messenger position", "Reset position", function() C.ResetMessengerPlacement() end,
            "Restore placement beside the left edge and zero offsets. Keeps messenger size, light effects, visibility choices and its enable switch.")
        Card("Light and motion", "Tune the glow while keeping the prayer easy to see.")
        K.Slider(Setting("messengerIntensity", "Glow intensity (%)"), 0, 100, "Strength of the halo, ribbons and arrival light. At zero, the readable core stays visible.")
        K.Checkbox(Setting("messengerAmbient", "Ambient effects"), "Subtle hovering light and slowly flowing ribbons. The game plays these only for an active messenger, when native animations are available.")
        K.Checkbox(Setting("messengerArrival", "Arrival animation"), "A brief materialization when the game assigns the prayer, if arrival animation is supported. No jump or expiry is guessed.")
        local arrival = K.Button("Arrival sample", "Replay arrival", function()
            local companion = R.SettingsCompanion
            if not (companion and companion.PlayEchoesArrival and companion.PlayEchoesArrival()) then
                R.Print("Show the Messenger sample with glow above zero to replay its arrival outside combat.")
            end
        end, "Replay the arrival light on the private Messenger sample beside these settings. Uses made-up artwork only and never enables or changes live tracking. Requires Arrival animation with Reduce messenger motion off.")
        arrival:AddModifyPredicate(function() return C.Get("messengerArrival") and not C.Get("messengerReducedMotion") end)
        arrival.why = "Turn on Arrival animation and turn off Reduce messenger motion to replay this private sample."
        K.Checkbox(Setting("messengerCount", "Show remaining charges"), "Let the game draw the remaining charge count beside the messenger. The isolated sample uses the charge count selected beside these settings.")
        K.Checkbox(Setting("messengerReducedMotion", "Reduce messenger motion"), "Use a steady core and faint static halo. Stops messenger ambient and arrival motion without changing Dawnweaver.")
        K.Status("Flight between frames", function() return "Unavailable" end, function() return "Recipient transitions must be confirmed before a travelling effect can be supported." end,
            "The game controls recipient visibility. The messenger never travels to a guessed destination.")
        K.Header("Messenger defaults", "Restore just this display when you want a fresh start.")
        K.Button("Divine Messenger defaults", "Restore defaults", C.ResetMessenger,
            "Restore every Divine Messenger preference, including its enable switch and position. Keep Dawnweaver, the tracking panel and their preferences.")

        Card("Portrait display", "Dawnweaver lights five crystals around your player portrait.", function()
            return C.Get("slotDisplay") and (C.Get("theme") == "dawnweaver" and "Dawnweaver" or "Plain aura slots") or (C.Get("nativeDisplay") and "Plain portrait icon" or "Portrait display off")
        end, {
            { "How do the portrait options interact?", "Native aura slots take priority over the plain portrait icon. Choose Dawnweaver for the ornament or Plain for the original boxes. Dawnweaver replaces the Class Portrait Priest decoration only while active." },
            { "What happens to hidden aura information?", "The game draws native slots and charges without exposing them to addon Lua. The plain portrait icon shows a question mark when its aura cannot be verified. Neither display guesses from a cast." },
        })
        Enable(K.Checkbox(Setting("nativeDisplay", "Show beside the player portrait"), "Keep the original plain spell icon, countdown and charge count beside the portrait. Native aura slots below take priority when both are selected."), main)
        Enable(K.Checkbox(Setting("slotDisplay", "Use the game's native aura slots (experimental)"), "Use the game's aura display for yourself and your party. Choose Dawnweaver below for the ornament, or Plain for the original boxes."), main)
        K.Dropdown(Setting("theme", "Slot theme"), function() return C.CHOICES.theme end,
            "Choose Plain boxes or Dawnweaver artwork. The ornament needs native aura slots enabled for live use. Customize either choice without enabling tracking.")
        Card("Holy Light effects", "Add gentle light to the Dawnweaver artwork.", function()
            return C.Get("vfx") and (C.Get("reducedMotion") and "Reduced motion" or ("Intensity %d%%"):format(C.Get("vfxIntensity"))) or "Effects off"
        end, { { "Which effects can play during combat?", "The game controls crystal radiance and arrival illumination. Spent-charge bursts, the last-charge pulse, cooldown shimmer and embers need a confirmed change, so they stay off when those readings are hidden." } })
        K.Checkbox(Setting("vfx", "Animations"), "Master switch for Dawnweaver's Holy Light effects. Lit crystals remain readable when effects are off.")
        K.Slider(Setting("vfxIntensity", "Animation intensity (%)"), 0, 100, "Strength of Dawnweaver effects. Zero turns the extra light off while keeping the charge crystals.")
        for _, effect in ipairs({
            { "vfxAmbient", "Crystal radiance", "Slow breathing light inside each lit crystal, drawn by the game." },
            { "vfxDust", "Drifting embers", "Occasional painted flecks from confirmed lit crystals, at most three at once." },
            { "vfxCast", "Cast illumination", "A short crest illumination and crystal swell when the game assigns a prayer." },
            { "vfxBurst", "Spent-charge burst", "A brief burst where a charge was spent, only when the change is confirmed." },
            { "vfxFinal", "Last-charge pulse", "A gentle pulse from the last confirmed lit crystal." },
            { "vfxReady", "Cooldown-ready shimmer", "A soft crest shimmer when the spell is confirmed ready." },
            { "reducedMotion", "Reduced motion", "Keep a steady glow and simple fades without looping or travelling motion." },
        }) do K.Checkbox(Setting(effect[1], effect[2]), effect[3]) end
        K.Header("Dawnweaver defaults", "Restore Holy Light effects without changing your portrait or other display choices.")
        K.Button("Holy Light effects", "Restore defaults", C.ResetVfx, "Restore Dawnweaver effect preferences only, including its Reduced motion choice. Other settings are kept.")

        Card("Tracking panel", "The original plain panel labels what is confirmed, estimated or unknown.", nil, {
            { "What does estimated mean?", "Estimated information comes from a cast and timer, or from the last reading while auras are hidden. It is never presented as a confirmed recipient. This panel is separate from Divine Messenger." },
        })
        K.Status("Tracking now", StateWords, function()
            if not On() then return "Echoes of Faith is off." end
            if not E.Available() then return "Priest required for live readings. Simulated tests still work." end
            return "Verified means the game's aura data confirmed the reading. Estimated and unknown states remain labelled."
        end)
        K.Dropdown(Setting("visibility", "Show"), function() return C.CHOICES.visibility end, "Show the tracking panel always, only in combat or only outside combat. The original simulated preview always shows.")
        K.Checkbox(Setting("hideIdle", "Hide when no prayer is active"), "Hide the plain panel until a prayer is active. Off by default so idle and unknown states remain visible.")
        K.Checkbox(Setting("debug", "Debug mode"), "Add each reading's source, whether auras are readable and how many other priests' prayers were seen. Estimates remain labelled.")
        Enable(K.Checkbox(Setting("unlocked", "Unlock to move"), "Drag the tracking panel while unlocked and outside combat. Lock it again when finished."), main)
        K.Slider(Setting("scale", "Scale (%)"), 50, 200, "Size of the tracking panel and plain portrait display. Divine Messenger has its own size choice.")
        K.Slider(Setting("opacity", "Opacity (%)"), 20, 100, "Opacity of the tracking panel and plain portrait display. Does not change Divine Messenger.")
        K.Button("Tracker position", "Reset", C.ResetPlace, "Restore the tracking panel's original position. Keep every display, appearance and visibility preference.")
        Card("Simulated tests", "Try the original tracking model with made-up events.", nil, {
            { "How is this different from the live sample?", "The sample beside settings is private artwork only. These original tests run a separate tracking model and can show its plain panel or on-screen Dawnweaver art. Neither proves live combat behavior." },
        })
        K.Button("Messenger preview", function() return R.EchoesMessenger and R.EchoesMessenger.IsPreview() and "Stop" or "Show on screen" end, function()
            PauseSample()
            if R.EchoesMessenger then R.EchoesMessenger.Preview() end
            Refresh()
        end, "Show or hide the original floating Messenger sample with made-up values. The side sample is hidden to keep the two previews separate. Ends when settings close.")
        K.Button("Dawnweaver preview", function() return E.IsPreview() and "Stop" or "Show on screen" end, function()
            PauseSample()
            if R.EchoesDawn then R.EchoesDawn.TogglePreview() end
            Refresh()
        end, "Show the original on-screen Dawnweaver art using simulated Prayer of Mending events. Use Cast, Jump and the other actions below to drive it.")
        K.Button("Preview", function() return E.IsPreview() and "Stop" or "Start" end, function()
            PauseSample()
            if E.IsPreview() then R.EchoesSim.Stop() else R.EchoesSim.Start() end
            Refresh()
        end, "Start or stop the original tracking-panel simulation. It uses made-up data until stopped or settings close.")
        for _, action in ipairs(R.EchoesSim.ACTIONS) do
            K.Button(action[2], "Run", function()
                PauseSample()
                local ok, why = R.EchoesSim.Do(action[1])
                if not ok and why then R.Print("Echoes of Faith: %s", why) end
                Refresh()
            end, action[3])
        end
        Card("Diagnostics and compatibility", "Read local setup details when checking a problem.", nil, {
            { "What still needs testing?", "First application in combat, bounces, recasts, expiration, multiple priests and all supported group layouts need real-client acceptance. A successful artwork sample establishes appearance only." },
            { "Why can an animation be absent?", "Native animation methods vary by client. The messenger keeps accurate static artwork when an optional effect is unavailable. Restricted values are never recovered from visibility or animation state." },
        })
        K.Button("Messenger diagnostics", "Print details", function() if R.EchoesMessenger then R.EchoesMessenger.PrintDiagnostics() end end,
            "Print local Messenger setup and capability details in your chat. Reads setup metadata, never native aura visibility or hidden recipients.")
        K.Button("Portrait diagnostics", "Print details", function() if R.EchoesNative then R.EchoesNative.PrintDiagnostics() end end,
            "Run the existing plain portrait display diagnostic. This is an owner-requested read-only report, not a combat compatibility test.")
        K.Button("Aura slot diagnostics", "Print details", function() if R.EchoesSlots then R.EchoesSlots.PrintDiagnostics(true) end end,
            "Run the existing native-slot diagnostic report. No hidden recipient is inferred from slot visibility.")
        K.Button("Prayer of Mending probe", "Print details", function() if R.EchoesTracker then R.EchoesTracker.Probe() end end,
            "Run the existing spell and aura probe to inspect what the installed client allows this character to read. Nothing is cast or changed.")
        K.Header("Reset", "Each reset states its scope. Your master enable switch and tracking-panel position are kept.")
        K.ResetButton("Echoes of Faith settings", resettable, C.ResetSettings,
            "Restore all display and appearance preferences, including Messenger placement and its enable switch. Keep the master feature switch and tracking-panel position.")
    end,
})

if R.OnSettingsClosed then
    R.OnSettingsClosed(function()
        if R.EchoesSim and R.EchoesSim.Active() then R.EchoesSim.Stop() end
        if R.EchoesMessenger then R.EchoesMessenger.Preview(false) end
    end)
end
