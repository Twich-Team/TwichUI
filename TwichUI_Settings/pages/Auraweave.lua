-- Auraweave's settings rows. Every value is registered once here, for search, reset and profile refresh; the
-- workspace and design canvas in center/Auraweave.lua present them. "Style applies to" is a view of this session:
-- it chooses whether appearance rows read and write the shared style or one group's override.
local R, K = TwichUI, TwichUI.SettingsKit
local Page = { scope = "all" }
R.AuraweaveSettings = Page

local function C() return R.AuraweaveConfig end
local function Status()
    local N = R.AuraweaveNative
    return N and N.Status and N.Status() or { capability = "unavailable", fallback = "Native renderer is unavailable this session." }
end
Page.Status = Status
local function StatusLabel()
    if C() and not C().CanEdit() then return "Read-only profile" end
    local s = Status()
    local player = R.AuraweavePlayerNative and R.AuraweavePlayerNative.Status()
    if s.pending or player and player.pending then return "Waiting for combat to end" end
    if s.reloadRequired or player and player.reloadRequired then return "Reload to apply changes" end
    if not R:Enabled("auraweave") then return "Off · preview available" end
    return s.available and "Running" or "Unavailable in this session"
end
local function StatusDetail()
    local s, notes = Status(), {}
    if s.fallback then notes[#notes + 1] = s.fallback end
    if s.reloadRequired then notes[#notes + 1] = "Reload outside combat so live bars take the saved style." end
    if s.lastError then notes[#notes + 1] = "Native status: " .. s.lastError end
    if #notes == 0 then return "The game draws live timing, stacks and filtering." end
    return table.concat(notes, " ")
end
local function Editable() return C().CanEdit() end

-- Where the canvas and the workspace put a row.
Page.objects, Page.sections, Page.headings = {}, {}, {}
local current
local function Id(key) return "auraweave" .. key:sub(1, 1):upper() .. key:sub(2) end
Page.Id = Id

local function Choices(key, value)
    local media = R.AuraweaveMedia
    local source
    if key:find("fontFamily", 1, true) or key:find("FontFamily", 1, true) then source = media and media.FontChoices(value)
    elseif key == "fillTexture" then source = media and media.FillChoices(value)
    elseif key == "track" then source = media and media.TrackChoices(value)
    elseif key == "palette" then source = media and media.PaletteChoices() end
    if not source then
        local name = key:find("FontAlign$") and "fontAlign" or key:find("FontOutline$") and "fontOutline" or key
        source = C().CHOICES[name]
    end
    local out = {}
    for i, v in ipairs(source or {}) do out[i] = { v.value or v[1], v.label or v[2] } end
    return out
end

-- Real textures and typefaces in the pickers, resolved through Auraweave's own media adapter.
local function Media(row, key, scoped)
    local media = R.AuraweaveMedia
    local font = key:find("fontFamily", 1, true) or key:find("FontFamily", 1, true)
    if not media or not (font or key == "fillTexture" or key == "track") then return end
    row.media = { kind = font and "font" or "texture", options = { onlyEntries = true, default = C().DEFAULTS[key], entries = function()
        local out, valid = {}, 0
        local scope = scoped and Page.scope or "all"
        for _, choice in ipairs(row.choices()) do
            local path
            if font then path = media.Font(choice.value)
            elseif key == "track" then path = media.Track(choice.value)
            else path = media.Fill(choice.value, C().Snapshot(scope), scope == "helpful" and "helpful" or "harmful") end
            if path then valid = valid + 1 end
            out[#out + 1] = { id = choice.value, name = choice.label, path = path, category = font and "Available" or "Materials" }
        end
        return out, valid
    end } }
end

-- spec: key, label, kind ("check", "slider", "color", "choice"), tip, object (canvas), section, when
local function Row(object, key, label, kind, tip, when, alias, heading, get, set)
    if C().DEFAULTS[key] == nil then return end
    local scoped = C().SCOPED[key] == true
    local setting = K.Proxy(Id(alias or key), type(C().DEFAULTS[key]), label, C().DEFAULTS[key],
        get or function() return C().Get(key, scoped and Page.scope or "all") end,
        set or function(v) C().Set(key, v, scoped and Page.scope or "all") end)
    local row
    if kind == "check" then row = K.Checkbox(setting, tip)
    elseif kind == "slider" then
        local limits = C().LIMITS[key]
        row = K.Slider(setting, limits[1], limits[2], tip)
    elseif kind == "color" then row = K.Swatch(setting, tip)
    else row = K.Dropdown(setting, function() return Choices(key, setting:GetValue()) end, tip) end
    if not row then return end
    row:AddModifyPredicate(Editable)
    if when then row:AddShownPredicate(when) end
    Media(row, key, scoped)
    if heading then Page.headings[row.id] = heading end
    if object then Page.objects[row.id] = object else
        Page.sections[current] = Page.sections[current] or {}
        table.insert(Page.sections[current], row.id)
    end
    return row
end

-- A reason also tells CombatWorkspace that configuring a disabled feature
-- must not bypass this field's dependency.
local function Depends(row, key, expected, reason)
    K.Under(row, K.rowsById[Id(key)], function() return C().Get(key) == expected end, reason)
end

local function Button(label, text, tip, click)
    local row = K.Button(label, text, click, tip)
    row:AddModifyPredicate(Editable)
    return row
end
local function Restore(section, what)
    local target = section == "design" and Page.scope or "all"
    local generation = R.Profiles.Generation()
    R.Interact.Confirm("TWICHUI_AURAWEAVE_RESET", "Restore " .. what .. "? The enable switch stays as it is.", function()
        if generation ~= R.Profiles.Generation() or R.SettingsCenter.reviewPrivacy or not C().CanEdit() then return end
        C().Reset(section, target)
        R.SettingsCenter.Refresh()
    end, { accept = "Restore defaults" })
end

local function Build()
    K.Header("Auraweave")
    local master = K.Toggle("auraweave", "Enable Auraweave", "Compact bars for the effects on your target. The preview works while it is off.")
    master:AddModifyPredicate(Editable)
    local status = K.Status("Live bars", StatusLabel, StatusDetail)
    Page.master, Page.statusRow = master.id, status.id
    local preset = K.Proxy("auraweavePreset", K.STRING, "Appearance preset", C().DEFAULTS.preset,
        function() return C().Get("preset", Page.scope) end,
        function(v) C().ApplyPreset(v, Page.scope) end)
    local presetRow = K.Dropdown(preset, function() return Choices("preset") end,
        "Changes appearance only. Filters and position stay as they are.")
    presetRow:AddModifyPredicate(Editable)
    Page.objects[presetRow.id], Page.headings[presetRow.id] = "whole", "Base appearance"
    local scope = K.Proxy("auraweaveScope", K.STRING, "Style applies to", "all",
        function() return Page.scope end, function(v) Page.SetScope(v) end)
    K.Dropdown(scope, function() return { { "all", "All bars" }, { "helpful", "Helpful only" }, { "harmful", "Harmful only" }, { "player", "Player bars" } } end,
        "Helpful and harmful bars inherit the shared style until you change something for one of them.")

    -- Design canvas
    Page.inheritPresentation=Button("Use preset tuning","Use preset tuning",
        "Clear custom material and motion choices for the selected style scope.",function()
            local scope, generation = Page.scope, R.Profiles.Generation()
            local label = scope == "all" and "the shared style" or scope .. " bars"
            R.Interact.Confirm("TWICHUI_AURAWEAVE_USE_PRESET","Clear custom material and motion tuning for " .. label .. "?",function()
                if generation ~= R.Profiles.Generation() or R.SettingsCenter.reviewPrivacy or not C().CanEdit() then return end
                C().InheritPresentation(scope)
                R.SettingsCenter.Refresh()
            end,{accept="Use preset"})
        end).id
    local function Custom() return C().Get("palette", Page.scope) == "custom" end
    Row("whole", "height", "Bar height", "slider", "Text and icons fit inside the row.")
    Page.headings[Id("height")] = "Size and spacing"
    Row("whole", "spacing", "Space between bars", "slider")
    Page.headings[Id("spacing")] = "Size and spacing"
    Row("whole", "groupSpacing", "Space between groups", "slider")
    Page.headings[Id("groupSpacing")] = "Size and spacing"
    Row("whole", "opacity", "Overall opacity", "slider", "Includes icons and text.")
    Page.headings[Id("opacity")] = "Size and spacing"
    -- Text for every bar, and the bar's background, sit in the whole design's own panel.
    Row("whole", "backgroundOpacity", "Bar background opacity", "slider", "The strip behind the empty part of each bar. 0 removes it.", nil, "barBackgroundOpacity", "Bar background")
    Row("whole", "backgroundColor", "Bar background color", "color", nil, nil, "barBackgroundColor", "Bar background")
    Row("whole", "fillBackOpacity", "Fill background opacity", "slider", "The dark behind the glow on the filled side. 0 leaves only the light.", nil, "barFillBackOpacity", "Fill background")
    Row("whole", "fillBackColor", "Fill background color", "color", nil, nil, "barFillBackColor", "Fill background")
    local function Shared(key, label, kind, tip)
        Row("whole", key, label, kind, tip, nil, nil, "Text")
    end
    Shared("fontFamily", "Font", "choice")
    Shared("fontSize", "Text size", "slider")
    Shared("fontColor", "Text color", "color")
    Shared("fontOutline", "Text border", "choice", "A dark line round each letter.")
    Shared("fontShadow", "Text shadow", "check")
    Shared("fontShadowColor", "Shadow color", "color")
    Shared("fontPlate", "Text background", "slider", "A soft plate behind each piece of text. 0 is none. It fills the text's slot.")
    Shared("fontPlateColor", "Text background color", "color")
    Shared("fontAlign", "Text alignment", "choice")
    Row("whole", "stackPlace", "Stack count position", "choice", "Its own place, or with the spell name. After the name, very long names can reach the time left; before it, they shorten.", nil, "barStackPlace", "Text")

    Row("whole", "motion", "Motion", "choice")
    Page.headings[Id("motion")] = "Motion and ink"
    Row("fill","boundaryStyle","Painted edge","choice",
        "Living Edge adds a school accent. Contained Energy keeps a small light. Ethereal softens the fill and hides the track and border.",nil,nil,"Material")
    local materials = Row("fill","materialTheme","Painted material","choice",
        "Choose the base material. Spell overrides take priority. Set Fill texture to Follow appearance to use painted materials.",nil,nil,"Material")
    materials.media = { kind="texture", options={onlyEntries=true, default="legacy", entries=function()
        local entries={}
        for _,choice in ipairs(C().CHOICES.materialTheme) do
            local id,label=choice[1],choice[2]
            entries[#entries+1]={ id=id, name=label, path=id~="legacy" and
                R.LivingInterface.PaintedPath("auraweave/" .. (id=="auto" and "holy" or id) .. "/body") or nil }
        end
        return entries
    end} }
    local tuning=false
    Page.revealTuning = function() tuning = true end
    local toggle=K.Proxy(Id("edgeTuning"),"boolean","Fine-tune living edges",false,
        function() return tuning end,function(value)
            tuning=value
            C_Timer.After(0,function() R.SettingsCenter.Refresh() end)
        end)
    local expand=K.Checkbox(toggle,"Show the individual painted edge controls.")
    Page.objects[expand.id]="whole"
    Row("whole","edgePreset","Accent style","choice",
        "Controls the strength and number of secondary accents.",function() return tuning end,nil,"Motion and ink")
    Page.tuningRows = { [Id("edgePreset")] = true }
    local function Edge(key,label,tip)
        Page.tuningRows[Id(key)] = true
        Row("whole",key,label,"slider",tip,function() return tuning end,nil,"Motion and ink")
    end
    Edge("crestSize","Edge light size (%)","Width of the soft light inside the remaining fill.")
    Edge("crestIntensity","Edge light opacity (%)","Painted edge opacity, independent of the body and track.")
    Edge("edgeParticles","Motes per edge","Maximum of two per row, within the global particle budget.")
    Edge("eventIntensity","Event intensity (%)","Local application, renewal and stack accents. Native cues depend on the client.")
    Edge("dissolveOpacity","Dissolve (%)","Residual wisps on expiration where a removal is known. The live client owns removal.")
    Row("whole", "motionSpeed", "Material speed (%)", "slider", "Speed of painted artwork only. Aura durations stay the same.")
    Page.headings[Id("motionSpeed")] = "Motion and ink"
    Row("whole", "effectOpacity", "Magic opacity", "slider", "Light, detail and particles on painted spells. Independent of the material and empty track.")
    Page.headings[Id("effectOpacity")] = "Motion and ink"
    Row("whole", "motionIntensity", "Motion strength", "slider")
    Page.headings[Id("motionIntensity")] = "Motion and ink"
    Row("whole", "reducedMotion", "Reduce motion", "check", "Keeps the art still: no drifting, flash or pulse.")
    Page.headings[Id("reducedMotion")] = "Motion and ink"
    Row("whole", "fxTheme", "Ink theme", "choice", "Built-in ink only. Minimal and shared textures keep their own art.")
    Page.headings[Id("fxTheme")] = "Motion and ink"
    Row("whole", "edgeGlow", "Luminous edge", "check")
    Page.headings[Id("edgeGlow")] = "Motion and ink"
    Row("whole", "wisps", "Flowing ink", "check")
    Page.headings[Id("wisps")] = "Motion and ink"
    Row("whole", "motes", "Sparse motes", "check")
    Page.headings[Id("motes")] = "Motion and ink"
    Row("whole", "assignmentFlash", "Flash on a new effect", "check", "Painted player auras show a brief sweep on assignment. Painted target auras stay quiet when switching targets.")
    Page.headings[Id("assignmentFlash")] = "Motion and ink"
    Row("whole", "endFlash", "Flash when an effect runs out", "check", "Painted spells soften into a steady glow during the client’s refresh window when available. Other styles use their usual ending effect.")
    Page.headings[Id("endFlash")] = "Motion and ink"
    Row("fill", "fillTexture", "Fill texture", "choice")
    Row("fill", "palette", "Fill color", "choice", "Helpful / harmful uses the two group colors.")
    Row("fill", "spellColors", "Color by spell", "check", "Gives known spells, such as Holy Fire and Power Word: Shield, their own color while the default colors are kept.")
    Row("fill", "fillColor", "Custom color", "color", nil, Custom)
    Row("fill", "helpfulColor", "Helpful color", "color")
    Row("fill", "harmfulColor", "Harmful color", "color")
    Row("fill", "brightness", "Fill brightness", "slider")
    Row("fill", "fillOpacity", "Fill opacity", "slider", "Opacity of the painted material. Magic opacity controls the accents.")
    Row("fill", "effectOpacity", "Magic opacity", "slider", "Detail, light and particles on painted spells.", nil, "fillEffectOpacity")
    Row("fill", "fillDirection", "Drain direction", "choice")
    Row("fill", "fillBackOpacity", "Fill background opacity", "slider", "The dark behind the glow. 0 leaves only the light.")
    Row("fill", "fillBackColor", "Fill background color", "color")

    Row("background", "track", "Background texture", "choice")
    Row("background", "backgroundColor", "Background color", "color")
    Row("background", "backgroundOpacity", "Background opacity", "slider")

    Row("border", "border", "Show border", "check")
    Row("border", "borderMaterial", "Border style", "choice")
    Row("border", "borderColor", "Border color", "color")
    Row("border", "borderThickness", "Border thickness", "slider")

    Row("icon", "icon", "Show spell icon", "check")
    Row("icon", "iconSide", "Icon side", "choice")
    Row("icon", "iconSize", "Icon size", "slider", "0 matches the bar height.")
    Row("icon", "iconGap", "Space beside icon", "slider")
    Row("icon", "iconInset", "Icon crop", "slider")
    Row("icon", "iconBorder", "Frame the icon", "check")
    Row("icon", "iconBorderThickness", "Frame thickness", "slider")
    Row("icon", "iconBorderColor", "Frame color", "color")

    for _, region in ipairs({ { "name", "Name", "Show spell name" }, { "duration", "Time", "Show time left" },
        { "stacks", "Stacks", "Show stack count" } }) do
        local key, label = region[1], region[2]
        Row(key, key, region[3], "check")
        if key == "stacks" then
            Row(key, "stackPlace", "Stack count position", "choice", "Its own place, or with the spell name. After the name, very long names can reach the time left; before it, they shorten.")
        end
        Row(key, key .. "Style", "Its own text style", "check", "Off follows the text settings for all bars. Changing anything below turns it on.")
        -- Always editable: a part shows the shared value until it is changed, which gives it its own copy.
        local SUFFIXES = { "FontFamily", "FontSize", "FontColor", "FontOutline", "FontShadow", "FontShadowColor",
            "FontPlate", "FontPlateColor", "FontAlign" }
        local function Shared(suffix)
            if suffix == "FontAlign" then return key == "name" and "left" or "right" end
            return C().Get(suffix:sub(1, 1):lower() .. suffix:sub(2), Page.scope)
        end
        local function Part(suffix, name, kind, tip)
            Row(key, key .. suffix, label .. " " .. name, kind, tip, nil, nil, nil,
                function()
                    if C().Get(key .. "Style", Page.scope) == true then return C().Get(key .. suffix, Page.scope) end
                    return Shared(suffix)
                end,
                function(v)
                    C().BeginEdit()
                    if C().Get(key .. "Style", Page.scope) ~= true then
                        for _, other in ipairs(SUFFIXES) do C().Set(key .. other, Shared(other), Page.scope) end
                        C().Set(key .. "Style", true, Page.scope)
                    end
                    C().Set(key .. suffix, v, Page.scope)
                    C().EndEdit()
                end)
        end
        Part("FontFamily", "font", "choice")
        Part("FontSize", "size", "slider")
        Part("FontColor", "color", "color")
        Part("FontOutline", "border", "choice", "A dark line round each letter.")
        Part("FontShadow", "shadow", "check")
        Part("FontShadowColor", "shadow color", "color")
        Part("FontPlate", "background", "slider", "A soft plate behind the text. 0 is none. It fills the text's slot.")
        Part("FontPlateColor", "background color", "color")
        Part("FontAlign", "alignment", "choice")
    end
    Row("duration", "durationFormat", "Time format", "choice")
    Row("duration", "lowTimeColorEnabled", "Warn when time is low", "check")
    Row("duration", "warningSeconds", "Warn below (seconds)", "slider")
    Row("duration", "lowTimeColor", "Warning color", "color")
    Page.restoreStyle = Button("Restore this style", "Restore style", "A group goes back to following the shared style. Filters and position stay.",
        function() Restore("design", Page.scope == "all" and "the shared appearance" or "inherited styling for " .. Page.scope .. " bars") end).id

    -- Which effects
    K.Header("Effects to show")
    current = "show"
    Row(nil, "harmful", "Harmful effects", "check", "Damage over time, curses and debuffs.")
    Depends(Row(nil, "harmfulLimit", "Most harmful bars", "slider"), "harmful", true,
        "Enable this group of effects to change its limit.")
    Row(nil, "helpful", "Helpful effects", "check", "Healing, shields and buffs.")
    Depends(Row(nil, "helpfulLimit", "Most helpful bars", "slider"), "helpful", true,
        "Enable this group of effects to change its limit.")
    current = "filter"
    Row(nil, "onlyMine", "Only my effects", "check", "Yours, your pet's and your vehicle's.")
    Row(nil, "timedOnly", "Only timed effects", "check", "Off also shows permanent effects, without a timer.")
    Depends(Row(nil, "maxDuration", "Longest duration (seconds)", "slider", "Compares the full duration, not the time left."), "timedOnly", true,
        "Enable timed effects only to set a maximum duration.")
    Row(nil, "sort", "Order bars by", "choice")
    Row(nil, "descending", "Reverse the order", "check")
    Page.restoreFilters = Button("Restore filters", "Restore filters", "Effects, limits, order and hidden spells.",
        function() Restore("auras", "target filters, shared ordering and hidden spell rules") end).id

    -- Placement
    K.Header("Placement")
    current = "place"
    Row(nil, "anchor", "Attach to", "choice", "Automatic uses a supported target frame, or your manual place.")
    Row(nil, "matchWidth", "Match the target frame's width", "check")
    Depends(Row(nil, "width", "Width", "slider", "Used when the width is not matched."), "matchWidth", false,
        "Turn off frame width matching to edit the width.")
    Row(nil, "grow", "Grow bars", "choice")
    Row(nil, "x", "Move left or right", "slider")
    Row(nil, "y", "Move up or down", "slider")
    Row(nil, "scale", "Scale (%)", "slider")
    local PLACES = { ellesmere = "Ellesmere's target frame", blizzard = "Blizzard's target frame", manual = "Your own place" }
    local anchor = K.Status("Attached to", function() return PLACES[Status().anchor] or "Not placed yet" end)
    table.insert(Page.sections.place, anchor.id)
    local function Mover(id, label, position)
        local layout = R.Unlock and R.Unlock.Get and R.Unlock.Get(id) and R.Unlock.Open
        local move = Button(label, layout and "Unlock & Layout" or "Move", "Opens TwichUI's mover. Not available in combat.", function()
            if InCombatLockdown() or R.SettingsCenter.reviewPrivacy or not C().CanEdit() then return end
            local ok, why
            if layout then ok, why = layout(id)
            elseif position and position.Edit then ok, why = position.Edit() end
            if not ok then R.Print("Auraweave position: %s", why or "the mover is unavailable right now.") end
        end)
        move:AddModifyPredicate(function() return not InCombatLockdown() end)
        return move.id
    end
    table.insert(Page.sections.place, Mover("twichui.auraweaveTarget", "Move on screen", R.AuraweavePosition))
    local reset = Button("Restore position", "Restore position", nil, function() Restore("position", "the position") end)
    table.insert(Page.sections.place, reset.id)

    -- The bars above the player's frame
    K.Header("Player bars")
    current = "player"
    Row(nil, "playerEnabled", "Bars above my unit frame", "check", "A second set of bars for effects on you, such as your shields and heals.")
    Row(nil, "playerHelpful", "Helpful effects on me", "check")
    Depends(Row(nil, "playerHelpfulLimit", "Most helpful bars", "slider"), "playerHelpful", true,
        "Enable this group of effects to change its limit.")
    Row(nil, "playerHarmful", "Harmful effects on me", "check")
    Depends(Row(nil, "playerHarmfulLimit", "Most harmful bars", "slider"), "playerHarmful", true,
        "Enable this group of effects to change its limit.")
    Row(nil, "playerOnlyMine", "Only my own casts", "check", "Off also shows what others cast on you.")
    Row(nil, "playerTimedOnly", "Only timed effects", "check", "Off also shows permanent effects, without a timer.")
    Depends(Row(nil, "playerMaxDuration", "Longest duration (seconds)", "slider", "Compares the full duration, not the time left."), "playerTimedOnly", true,
        "Enable timed effects only to set a maximum duration.")

    K.Header("Player bar placement")
    current = "playerPlace"
    Row(nil, "playerAnchor", "Attach to", "choice", "Automatic uses your EllesmereUI or Blizzard player frame.")
    Row(nil, "playerMatchWidth", "Match the player frame's width", "check")
    Depends(Row(nil, "playerWidth", "Width", "slider", "Used when the width is not matched."), "playerMatchWidth", false,
        "Turn off frame width matching to edit the width.")
    Row(nil, "playerGrow", "Grow bars", "choice")
    Row(nil, "playerX", "Move left or right", "slider")
    Row(nil, "playerY", "Move up or down", "slider")
    Row(nil, "playerScale", "Scale (%)", "slider")
    table.insert(Page.sections.playerPlace, Mover("twichui.auraweavePlayer", "Move player bars", R.AuraweavePlayerPosition))
    local playerReset = Button("Restore player bars", "Restore", "Player bar filters and position.",
        function() Restore("player", "player filters, spell lists and position") end)
    Page.restorePlayer = playerReset.id

    -- Hidden spells (typed lists): searchable here, edited in the workspace.
    Page.spells = {}
    for _, entry in ipairs({ { "helpfulHiddenSpells", "Hidden helpful spell IDs" }, { "harmfulHiddenSpells", "Hidden harmful spell IDs" } }) do
        local key = entry[1]
        local row = K.Status(entry[2], function()
            local v = C().Get(key)
            return v == "none" and "None" or v
        end)
        Page.spells[#Page.spells + 1] = { key = key, id = row.id, label = entry[2] }
    end
    -- Append the new action after the existing generated row IDs.
    local resetPlayerPosition = Button("Restore player position", "Restore position", "Keep all player filters and spell rules.",
        function() Restore("playerPosition", "the player bar position") end)
    table.insert(Page.sections.playerPlace, resetPlayerPosition.id)
    Page.customAppearance = K.Status("Custom spell appearance", function()
        return #(C().CustomList(C().Get("customSpells")) or {}) .. " of " .. C().CUSTOM_LIMIT
    end).id
    Page.playerEffects = K.Status("Player buff visibility rules", function() return "Add, remove or restore buffs" end).id
end

function Page.SetScope(id)
    if id ~= "all" and id ~= "helpful" and id ~= "harmful" and id ~= "player" then return false end
    Page.scope = id
    if Page.OnScope then Page.OnScope(id) end
    C_Timer.After(0, function() if R.SettingsCenter and R.SettingsCenter.Refresh then R.SettingsCenter.Refresh() end end)
    return true
end

K.Page({
    key = "auraweave", name = "Auraweave — Target Aura Bars", nav = "Auraweave", icon = "auraweave", group = "addons", order = 98,
    description = "Compact ink bars for the effects on your target, and on you if you want them.",
    keywords = "auraweave aura target buff debuff living ink helpful harmful duration stacks bars texture font border motion position hidden spells share",
    overview = { label = "Auraweave — Target Aura Bars", tip = "Compact target aura bars with Living Ink artwork and native timing.", status = StatusLabel },
    when = function() return C() ~= nil end,
    build = Build,
})
