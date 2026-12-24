-- TwichUI settings: Echoes of Faith (echoes/). The switch, where and when the temporary debug tracker shows and how it
-- looks, a preview that plays made-up events on screen without a Priest or a fight, and a status line for the live tracker.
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
    return words .. " (" .. c .. (Echo().IsPreview() and ", preview" or "") .. ")"
end

-- (the cup is Healer Watch's spare icon, borrowed until the feature has artwork of its own)
K.Page({
    key = "echoesOfFaith", name = "Echoes of Faith", icon = "echoesOfFaith", order = 97, group = "addons",
    description = "Follow your own Prayer of Mending: who has it, how many charges are left, how long it lasts and when you can cast it again.",
    keywords = "priest prayer of mending echoes faith charges jump tracker healer cooldown debug divine messenger sprite wisp orb party raid frame",
    overview = { label = "Echoes of Faith", tip = "Your own Prayer of Mending, tracked.", status = function() return K.OnOff(On()) end },
    when = Available,
    build = function()
        local E, C = Echo(), Cfg()
        K.Header("Echoes of Faith", "Follows only your own Prayer of Mending, for Priests. It only reads and shows: it never casts or acts for you.")
        local main = K.Toggle("echoesOfFaith", "Enable Echoes of Faith",
            "Off by default. Watches your Prayer of Mending casts and your group's helpful auras. Does nothing on a character that is not a Priest, except the previews on this page.")
        local resettable = {}
        local function Setting(key, label)
            local kind = type(C.DEFAULTS[key])
            local s = K.Proxy("echoes" .. key:sub(1, 1):upper() .. key:sub(2),
                kind == "boolean" and K.BOOL or (kind == "string" and K.STRING or K.NUMBER), label, C.DEFAULTS[key],
                function() return C.Get(key) end, function(v)
                    C.Set(key, v)
                    if key:find("^sound") and R.EchoesSound then R.EchoesSound.Play(v) end
                end)
            if s then resettable[#resettable + 1] = { setting = s, default = C.DEFAULTS[key] } end
            return s
        end
        K.Status("Tracking now", StateWords, function()
            if not On() then return "Echoes of Faith is off." end
            if not E.Available() then return "This character is not a Priest: only the previews work." end
            local s = E.GetState()
            if s.stale then return "The game is hiding auras right now: what you see is the last reading, not confirmed." end
            if s.confidence == "estimated" then return "Worked out from your cast and a timer, not confirmed by the game." end
            return "Verified means the game's own aura data said so just now."
        end)

        K.Header("Portrait display", "A plain, opt-in icon by your player portrait that keeps working in combat: the game's own timer and charge count, shown only when the game confirms your Prayer of Mending. A question mark means it cannot be verified right now. It never guesses from casts. /tui eof native prints brief diagnostics.")
        K.Under(K.Checkbox(Setting("nativeDisplay", "Show beside the player portrait"),
            "Shows the spell icon with the game's countdown and charge count while your Prayer of Mending is confirmed. Scale and opacity below apply to it too."), main, On)

        K.Under(K.Checkbox(Setting("slotDisplay", "Use the game's aura slots (experimental)"),
            "Replaces the portrait display above with the game's own aura containers for you and your party. The game draws the icon, countdown and charges itself, so it can keep working in combat. /tui eof slots reports what it can."), main, On)

        K.Under(K.Dropdown(Setting("theme", "Slot theme"), function() return C.CHOICES.theme end,
            "Plain boxes, or the Dawnweaver ornament: a border around a Priest's portrait with five crystals the game lights to match your charges. Needs the game's aura slots. Dawnweaver replaces the Class Portrait Priest art while on; switch back to Plain to get it back."), main, On)

        K.Header("Holy Light effects (Dawnweaver)", "Soft light on the Dawnweaver art. Crystal glow and the cast illumination are drawn by the game, so they work in combat. The burst when a charge is spent, the last-charge pulse, the cooldown shimmer and the embers only play when the game has confirmed the change, never from a guess, so they stay off in fights where auras are hidden. Intensity 0 turns every effect off; the lit crystals stay.")
        K.Under(K.Checkbox(Setting("vfx", "Animations"), "Master switch for every Holy Light effect."), main, On)
        K.Under(K.Slider(Setting("vfxIntensity", "Animation intensity (%)"), 0, 100, "How strong the effects are. 0 is none at all."), main, On)
        K.Under(K.Checkbox(Setting("vfxAmbient", "Crystal radiance"), "Slow breathing glow inside each lit crystal (drawn by the game)."), main, On)
        K.Under(K.Checkbox(Setting("vfxDust", "Drifting embers"), "Occasional painted flecks from lit crystals, at most three at once. Only while the charges are confirmed."), main, On)
        K.Under(K.Checkbox(Setting("vfxCast", "Cast illumination"), "Light flows across the crest and the crystals swell in turn when a prayer lands (drawn by the game)."), main, On)
        K.Under(K.Checkbox(Setting("vfxBurst", "Spent-charge burst"), "A short burst at the crystal that was just spent. Only when the game confirmed the change."), main, On)
        K.Under(K.Checkbox(Setting("vfxFinal", "Last-charge pulse"), "The last lit crystal breathes gently. Only while the charges are confirmed."), main, On)
        K.Under(K.Checkbox(Setting("vfxReady", "Cooldown-ready shimmer"), "One soft shimmer across the crest when the spell is confirmed ready."), main, On)
        K.Under(K.Checkbox(Setting("reducedMotion", "Reduced motion"), "No looping or travelling motion: a soft steady glow and plain fades."), main, On)
        K.Button("Dawnweaver preview", "Start / stop", function()
            if R.EchoesDawn then R.EchoesDawn.TogglePreview() end
            if K.RefreshValues then K.RefreshValues() end
        end, "Plays a made-up Prayer of Mending on your screen, with the Dawnweaver art: a cast, jumps, spent charges and the cooldown finishing. Press again to stop.")
        K.Button("Holy Light effects", "Restore defaults", function() C.ResetVfx() end, "Puts the effect settings back to their defaults. Other settings are kept.")

        K.Header("Sounds", "A sound for the moments worth hearing, each off until you pick one. They play only for what the game confirmed, never for a guess, so fights that hide auras stay quiet apart from the recipient dying or leaving.")
        local function Sound(key, label, tip)
            local s = Setting(key, label)
            K.Under(K.Dropdown(s, function()
                local list, now = { { C.NO_SOUND, "No sound" } }, s:GetValue()
                for _, c in ipairs(R:SoundChoices(now ~= C.NO_SOUND and now or nil)) do list[#list + 1] = c end
                return list
            end, tip .. " Choosing one plays it."), main, On)
        end
        Sound("soundJump", "Prayer jumps", "When the prayer moves to someone else.")
        Sound("soundLast", "Last charge", "When one charge is left.")
        Sound("soundExpired", "Ran out unused", "When the prayer runs out with charges left.")
        Sound("soundLost", "Recipient lost", "When the player holding it dies or leaves the group.")

        K.Header("Divine Messenger", "A sprite of holy light on the party frame that holds your Prayer of Mending. It moves to the next frame when the prayer jumps. The game decides where it shows, so it never guesses a recipient. Changes to real frames made in combat apply after combat.")
        K.Under(K.Checkbox(Setting("messengerEnabled", "Show the sprite"),
            "Off by default. Shows your own Prayer of Mending on EllesmereUI or Blizzard party frames. Needs Echoes of Faith on, on a Priest."), main, On)
        K.Status("Sprite", function()
            local M = R.EchoesMessenger
            local d = M and M.Diagnostics()
            if not d then return "Unavailable" end
            if not (On() and C.Get("messengerEnabled")) then return "Off" end
            if d.pending then return "After combat" end
            return d.status == "ready" and "On your frames" or "No frames yet"
        end, function()
            if not On() then return "Enable Echoes of Faith to show it on your frames." end
            if not E.Available() then return "This character is not a Priest. The preview still works." end
            return "Frames it does not support show nothing."
        end)
        K.Checkbox(Setting("messengerParty", "Show in parties"), "Include party frames, and your own frame when the layout has one in the party.")
        K.Checkbox(Setting("messengerRaid", "Show in raids (experimental)"), "Include raid frames. Not yet checked in game.")
        K.Checkbox(Setting("messengerPets", "Include pet frames (experimental)"), "Include pet frames when the layout has them. Not yet checked in game.")
        K.Dropdown(Setting("messengerPlacement", "Place the sprite"), function() return C.CHOICES.messengerPlacement end,
            "Beside one edge of the frame, or on top of it.")
        K.Dropdown(Setting("messengerSide", "Attachment side"), function() return C.CHOICES.messengerSide end,
            "Which outer edge of the frame it floats beside."):AddShownPredicate(function() return C.Get("messengerPlacement") == "outside" end)
        K.Dropdown(Setting("messengerPoint", "Position on the frame"), function() return C.CHOICES.messengerPoint end,
            "The center, an edge or a corner of the frame."):AddShownPredicate(function() return C.Get("messengerPlacement") == "overlay" end)
        K.Slider(Setting("messengerSize", "Sprite size"), C.LIMITS.messengerSize[1], C.LIMITS.messengerSize[2], "Size of the artwork.")
        K.Slider(Setting("messengerX", "Horizontal offset"), C.LIMITS.messengerX[1], C.LIMITS.messengerX[2], "Positive values move right.")
        K.Slider(Setting("messengerY", "Vertical offset"), C.LIMITS.messengerY[1], C.LIMITS.messengerY[2], "Positive values move up.")
        K.Button("Sprite position", "Reset", C.ResetMessengerPlacement, "Back beside the left edge with no offset. Keeps size and effects.")
        K.Slider(Setting("messengerIntensity", "Glow intensity (%)"), 0, 100, "Strength of the halo, ribbons and arrival light. The core stays visible at zero.")
        K.Checkbox(Setting("messengerAmbient", "Ambient effects"), "A gentle hover and flowing light, where the game supports it.")
        K.Checkbox(Setting("messengerArrival", "Arrival animation"), "A short burst of light when the prayer lands on a frame.")
        K.Checkbox(Setting("messengerCount", "Show remaining charges"), "The game draws the charge count beside the sprite.")
        K.Checkbox(Setting("messengerReducedMotion", "Reduce sprite motion"), "A steady core and faint halo only.")
        K.Button("Sprite defaults", "Restore defaults", C.ResetMessenger, "Restores only the sprite's settings, including its switch and position.")

        K.Header("Tracker", "A plain panel for checking the tracking. Use Unlock to move it, then drag.")
        K.Under(K.Dropdown(Setting("visibility", "Show"), function() return C.CHOICES.visibility end,
            "Always, only in combat, or only out of combat. The on-screen preview always shows."), main, On)
        K.Under(K.Checkbox(Setting("hideIdle", "Hide when no prayer is active"),
            "Hides the panel until you have a Prayer of Mending out. Off by default so you can see the idle and unknown states."), main, On)
        K.Under(K.Checkbox(Setting("debug", "Debug mode"),
            "Adds a line saying where each reading came from (aura, cast, last reading), whether the game lets addons read auras and how many other Priests' prayers were seen."), main, On)
        K.Under(K.Checkbox(Setting("unlocked", "Unlock to move"),
            "Lets you drag the tracker. Lock it again when you are done. Moving is not possible in combat."), main, On)
        K.Under(K.Slider(Setting("scale", "Scale (%)"), 50, 200, "Size of the tracker."), main, On)
        K.Under(K.Slider(Setting("opacity", "Opacity (%)"), 20, 100, "How solid the tracker is."), main, On)
        K.Under(K.Button("Tracker position", "Reset", function() C.ResetPlace() end, "Puts the tracker back where it starts."), main, On)

        -- the panel's text: only shown while the panel is what draws (neither native display is on)
        local function Panel(row)
            if row then row:AddShownPredicate(function() return not (C.Get("nativeDisplay") or C.Get("slotDisplay")) end) end
            return row
        end
        local function Fonts()
            local out, lib = { { "default", "TwichUI (default)" } }, LibStub and LibStub("LibSharedMedia-3.0", true)
            for _, name in ipairs(lib and lib:List("font") or {}) do out[#out + 1] = { name, name } end
            return out
        end
        local font = Panel(K.Dropdown(Setting("textFont", "Font"), Fonts, "The typeface on the tracker panel."))
        if font then
            font.media = { kind = "font", options = { onlyEntries = true, default = "default", entries = function()
                local out, lib = {}, LibStub and LibStub("LibSharedMedia-3.0", true)
                for _, entry in ipairs(Fonts()) do
                    local path = entry[1] == "default" and R.SpellMenu.FONTS.row or lib and lib:Fetch("font", entry[1], true)
                    out[#out + 1] = { id = entry[1], name = entry[2], path = path, category = "Available" }
                end
                return out, #out
            end } }
        end
        Panel(K.Slider(Setting("textSize", "Text size"), C.LIMITS.textSize[1], C.LIMITS.textSize[2], "Size of the text on the tracker panel. The name is a little larger."))
        Panel(K.Dropdown(Setting("textAlign", "Alignment"), function() return C.CHOICES.textAlign end, "Where the name and status lines sit."))
        Panel(K.Checkbox(Setting("textCustomColor", "Use my own text color"), "Off uses TwichUI's colors. The status line keeps its color, which says how sure the reading is."))
        Panel(K.Swatch(Setting("textColor", "Text color"), "The color of the name, charges and timers."))
        if K.rowsById.echoesTextColor then K.rowsById.echoesTextColor:AddShownPredicate(function() return C.Get("textCustomColor") end) end
        Panel(K.Dropdown(Setting("textOutline", "Text outline"), function() return C.CHOICES.textOutline end, "A border around each letter."))
        Panel(K.Checkbox(Setting("textShadow", "Text shadow"), "A drop shadow behind the text."))
        Panel(K.Swatch(Setting("textShadowColor", "Shadow color"), "The color of the drop shadow."))
        if K.rowsById.echoesTextShadowColor then K.rowsById.echoesTextShadowColor:AddShownPredicate(function() return C.Get("textShadow") end) end

        K.Header("What is verified", "The tracker says how sure it is. Verified: read from the game's aura data just now. Estimated: worked out from your own cast and a timer, or the last reading while the game hides auras. Unknown: nothing to go on. The maximum number of charges is not given by the game's aura data, so it is shown as assumed (marked *) until a higher count is seen.")
        K.ResetButton("Echoes of Faith settings", resettable, C.ResetSettings,
            "Restores scale, opacity, visibility and the other choices. Keeps the switch and the place.")
    end,
})

-- the simulation belongs to this window: it ends with it
if R.OnSettingsClosed then
    R.OnSettingsClosed(function() if R.EchoesSim and R.EchoesSim.Active() then R.EchoesSim.Stop() end end)
end
