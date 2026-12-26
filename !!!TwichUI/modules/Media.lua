-- TwichUI: media
-- Registers fonts, sounds and borders with LibSharedMedia so EllesmereUI, BigWigs,
-- GTFO-style dropdowns and any other LSM-aware addon can pick them. It never
-- changes a font, border or sound by itself.
local R = TwichUI

local FONTS = {
    ["Alegreya Sans"]            = "AlegreyaSans-Regular.ttf",
    ["Alegreya Sans Medium"]     = "AlegreyaSans-Medium.ttf",
    ["Alegreya Sans Bold"]       = "AlegreyaSans-Bold.ttf",
    ["Alegreya Sans SC Bold"]    = "AlegreyaSansSC-Bold.ttf",
    ["Alegreya"]                 = "Alegreya-Regular.ttf",
    ["Barlow SemiCond Medium"]   = "BarlowSemiCondensed-Medium.ttf",
    ["Barlow SemiCond SemiBold"] = "BarlowSemiCondensed-SemiBold.ttf",
    ["Cinzel"]                   = "Cinzel-SemiBold.ttf",
    ["Spectral"]                 = "Spectral-Regular.ttf",
    ["Spectral Medium"]          = "Spectral-Medium.ttf",
    ["Spectral SemiBold"]        = "Spectral-SemiBold.ttf",
    ["Spectral Bold"]            = "Spectral-Bold.ttf",
}

local SOUNDS = {
    ["Fallen Toll"]      = "Fallen_Toll.ogg",
    ["Single Knell"]     = "Single_Knell.ogg",
    ["Light Fades"]      = "Light_Fades.ogg",
    ["GTFO High Damage"] = "GTFO_High.ogg",
    ["GTFO Low Damage"]  = "GTFO_Low.ogg",
    ["GTFO Fail"]        = "GTFO_Fail.ogg",
    ["TwichUI Notification"] = "TwichUI_Notification.mp3",
    ["TwichUI Friend"]   = "TwichUI_Friend.ogg",
    ["TwichUI Map Pin"]  = "TwichUI_MapPin.mp3",
    ["TwichUI Drums"]    = "TwichUI_Drums.mp3",
    ["TwichUI Success"]  = "TwichUI_Success.mp3",
    ["TwichUI Error"]    = "TwichUI_Error.ogg",
}
-- The supplied Quiet Forged interaction sounds use the same media authority.
-- Their categories are separate from gameplay-alert choices, and the optional
-- quieter mix avoids changing any of the player's global audio CVars.
local FEEDBACK = {}
for _, group in ipairs({
    { "Forged Click", "forged-click", .486 },
    { "Artisan Latch", "artisan-latch", .607 },
    { "Gilded Confirmation", "gilded-confirmation", .607 },
}) do
    for variant = 1, 4 do
        local name = group[1] .. " " .. variant
        local file = "quiet-forged\\" .. group[2] .. "-" .. variant
        SOUNDS[name] = file .. ".ogg"
        FEEDBACK[name] = { group = group[1], soft = file .. "-soft.ogg", duration = group[3] }
    end
end
R.MediaFeedbackSounds = FEEDBACK

-- Stable profile IDs, measured durations and baked levels from the Sonic Identity manifest.
-- Keep one-shot ambience out of ordinary gameplay and interface-click selectors.
local TIMEFLOW = {
    ["timeflow.convergence.a01"] = { label = "Temporal Convergence · A01", duration = 0.83 },
    ["timeflow.convergence.b01"] = { label = "Temporal Convergence · B01", duration = 0.845 },
    ["timeflow.convergence.a02"] = { label = "Temporal Convergence · A02", duration = 0.87 },
    ["timeflow.convergence.b02"] = { label = "Temporal Convergence · B02", duration = 0.855 },
    ["timeflow.convergence.a03"] = { label = "Temporal Convergence · A03", duration = 0.905 },
    ["timeflow.convergence.b03"] = { label = "Temporal Convergence · B03", duration = 0.995 },
    ["timeflow.convergence.a04"] = { label = "Temporal Convergence · A04", duration = 0.92 },
    ["timeflow.convergence.b04"] = { label = "Temporal Convergence · B04", duration = 0.885 },
    ["timeflow.ascendant.01"] = { label = "Ascendant · 01", duration = 1.145 },
    ["timeflow.ascendant.02"] = { label = "Ascendant · 02", duration = 1.06 },
    ["timeflow.ascendant.03"] = { label = "Ascendant · 03", duration = 1.175 },
    ["timeflow.ascendant.04"] = { label = "Ascendant · 04", duration = 1.165 },
    ["timeflow.alignment.01"] = { label = "Temporal Alignment · 01", duration = 1.06 },
    ["timeflow.alignment.02"] = { label = "Temporal Alignment · 02", duration = 1.08 },
    ["timeflow.alignment.03"] = { label = "Temporal Alignment · 03", duration = 1.075 },
    ["timeflow.alignment.04"] = { label = "Temporal Alignment · 04", duration = 1.075 },
    ["timeflow.approaching_now.01"] = { label = "Approaching NOW · 01", duration = 0.8015 },
    ["timeflow.approaching_now.02"] = { label = "Approaching NOW · 02", duration = 0.79 },
    ["timeflow.approaching_now.03"] = { label = "Approaching NOW · 03", duration = 0.77 },
    ["timeflow.approaching_now.04"] = { label = "Approaching NOW · 04", duration = 0.745 },
    ["timeflow.conduit.01"] = { label = "Space-Time Conduit · 01", duration = 14.65, ambient = true },
    ["timeflow.conduit.02"] = { label = "Space-Time Conduit · 02", duration = 14.65, ambient = true },
    ["timeflow.conduit.03"] = { label = "Space-Time Conduit · 03", duration = 14.65, ambient = true },
    ["timeflow.conduit.04"] = { label = "Space-Time Conduit · 04", duration = 14.65, ambient = true },
}
R.MediaTimeflowSounds = TIMEFLOW
for id, spec in pairs(TIMEFLOW) do
    local group, variant = id:match("^timeflow%.([%w_]+)%.(%w+)$")
    local base = "timeflow\\" .. group .. "\\" .. group .. "_" .. variant
    spec.normal, spec.quiet, spec.subtle = base .. ".ogg", base .. "_quiet.ogg", base .. "_subtle.ogg"
end
-- Border (edge) files: eight 32 px cells in a 256x32 image, the layout Blizzard's backdrop draws. Built from
-- the paintings in assets/ by tools/make_border_texture.py. The name is ASCII like the rest of the
-- UI's labels; it is also what a consumer stores in its own settings, so it must not change once released.
local BORDERS = {
    ["TwichUI - Aged Bronze"]   = "aged-bronze.tga",
    ["TwichUI - Rounded Bronze"] = "rounded-bronze.tga",
    ["TwichUI - Gilt Bronze"]    = "gilt-bronze.tga",
    ["TwichUI - Dark Umber"]     = "dark-umber.tga",
    ["TwichUI - Leather & Bronze"] = "leather-bronze.tga",
    ["TwichUI - Steel & Bronze"]   = "steel-bronze.tga",
}
R.MediaFonts, R.MediaSounds, R.MediaBorders = FONTS, SOUNDS, BORDERS

-- Action-button fit for the Leather & Bronze border. EllesmereUI draws a LibSharedMedia edge file exactly on the button,
-- inside its bounds, so the whole band would lie over the ability art. Its per-size registry (the table behind
-- RegisterBorderDefaults("actionbars")) moves this one style outward instead, by 40% of each step's edge (12/16/24/32),
-- leaving about a pixel and a half of the band over the icon's rim at the thin step (the band is about half of the edge). Nothing else in the table is touched; a style absent from it
-- gets EllesmereUI's own defaults, so every other border keeps its geometry.
local LEATHER_KEY = "sm:TwichUI - Leather & Bronze"
local function Off(o) return { offsetX = o, offsetY = o, shiftX = 0, shiftY = 0 } end
function R:FitLeatherBorder()
    local t = type(EllesmereUI) == "table" and EllesmereUI.BORDER_DEFAULTS_BUTTONS
    if type(t) ~= "table" or t[LEATHER_KEY] then return end
    t[LEATHER_KEY] = {
        defaultSize = "thin",
        sizes = { none = Off(0), thin = Off(5), normal = Off(6), heavy = Off(10), strong = Off(13) },
    }
end

-- Handy for GTFO, which takes a file path: /gtfo custom1 <path>
function R:SoundPath(file) return R.PATH .. [[media\sounds\]] .. file end

-- The settings window's click sound. Not in the sound lists: it is the window's, not a choice. A second click inside
-- a moment shares the first one's sound.
local menuSoundUntil = 0
function R:PlayMenuSound()
    if R.UIFeedback then return R.UIFeedback.Play("select") end
    if not PlaySoundFile or not GetTime then return false end
    local now = GetTime()
    if now < menuSoundUntil then return false end
    menuSoundUntil = now + 0.1
    return PlaySoundFile(R:SoundPath("TwichUI_Menu.ogg"), "SFX") and true or false
end

-- The first-run welcome's sound, played once as the welcome appears. Not in the sound lists either.
function R:PlayWelcomeSound()
    if not PlaySoundFile then return false end
    return PlaySoundFile(R:SoundPath("TwichUI_Welcome.mp3"), "SFX") and true or false
end

-- What to hand PlaySoundFile for a sound name: TwichUI's own by its file (found without LibSharedMedia,
-- and whether or not the module below registered them), then LibSharedMedia's list. nil when it isn't there.
function R:ResolveSound(name, level)
    if level == "off" then return end
    local cue = TIMEFLOW[name]
    if cue then return self:SoundPath(cue[level] or cue.normal) end
    local file = SOUNDS[name]
    if level == "soft" and FEEDBACK[name] then file = FEEDBACK[name].soft end
    if file then return R:SoundPath(file) end
    local lib = LibStub and LibStub("LibSharedMedia-3.0", true)
    if lib and lib.Fetch then return lib:Fetch("sound", name, true) end
    return nil
end

-- { { name, label }, ... } for a sound dropdown: TwichUI's sounds, then every other LibSharedMedia sound.
-- current stays listed, marked, when it has gone. The interaction-sound
-- choices are not mixed into the gameplay-alert list.
function R:SoundChoices(current, category)
    local list, seen = {}, {}
    if category == "timeflow" or category == "conduit" then
        for id, spec in pairs(TIMEFLOW) do
            if (category == "conduit") == (spec.ambient == true) then
                list[#list + 1], seen[id] = { id, spec.label }, true
            end
        end
        table.sort(list, function(a,b) return a[2] < b[2] end)
        if category == "conduit" then return list end
        table.insert(list, 1, { "None", "Silent" })
        seen.None = true
    end
    local own = {}
    for name in pairs(SOUNDS) do
        if (category == "ui") == (FEEDBACK[name] ~= nil) then own[#own + 1] = name end
    end
    table.sort(own)
    for _, name in ipairs(own) do
        seen[name] = true
        list[#list + 1] = { name, name }
    end
    if category == "ui" then table.insert(list, 1, { "None", "None" }); return list end
    local lib = LibStub and LibStub("LibSharedMedia-3.0", true)
    local names = lib and lib.List and lib:List("sound") or {}
    for _, name in ipairs(names) do
        if name ~= "None" and not seen[name] and not FEEDBACK[name] then
            seen[name] = true
            list[#list + 1] = { name, name }
        end
    end
    if current and not seen[current] then list[#list + 1] = { current, FEEDBACK[current] and current or current .. " (not available)" } end
    return list
end

R:OnInit(function()
    if not R:Enabled("media") then return end
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not LSM then return end
    for name, file in pairs(FONTS) do
        LSM:Register(LSM.MediaType.FONT, name, R.PATH .. [[media\fonts\]] .. file, LSM.LOCALE_BIT_western)
    end
    for name, file in pairs(SOUNDS) do
        LSM:Register(LSM.MediaType.SOUND, name, R:SoundPath(file))
    end
    for name, file in pairs(BORDERS) do
        LSM:Register(LSM.MediaType.BORDER, name, R.PATH .. [[media\borders\]] .. file)
    end
    R.mediaRegistered = true
end)

-- EllesmereUI loads after TwichUI; by login its tables exist whichever order its modules came in.
R:On("PLAYER_LOGIN", function() R:FitLeatherBorder() end)
