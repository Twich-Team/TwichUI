-- Auraweave's media adapter. Saved names and ARGB colors stay configuration;
-- only registered media paths and ordinary numeric RGBA channels reach rendering.
local R = TwichUI
local M = {}
R.AuraweaveMedia = M
M.MEDIA = R.PATH .. [[media\auraweave\]]
M.FILLS = {
    living = [[fill\living_ink.tga]], minimal = [[fill\minimal.tga]],
    shadow = [[fill\shadow_ink.tga]], holy = [[fill\holy_ink.tga]],
    fire = [[fill\fire_ink.tga]], nature = [[fill\nature_ink.tga]],
    frost = [[fill\frost_ink.tga]], arcane = [[fill\arcane_ink.tga]],
    physical = [[fill\physical_ink.tga]],
}
M.TRACKS = {
    charcoal = [[track\charcoal.tga]], graphite = [[track\graphite.tga]],
    warm_leather = [[track\warm_leather.tga]], brushed_metal = [[track\brushed_metal.tga]],
}
local PALETTES = {
    shadow = "FFB11CF2", holy = "FFFFC23C", fire = "FFFF9408", nature = "FF3CDB1C",
    frost = "FF79CDEB", arcane = "FF9B8CEB", physical = "FFC89478", neutral = "FFE8DFD0",
}
local FILL_CHOICES = {
    {"auto","Follow appearance"}, {"living","Living Ink"}, {"minimal","Minimal"},
    {"shadow","Shadow"}, {"holy","Holy"}, {"fire","Fire"}, {"nature","Nature"},
    {"frost","Frost"}, {"arcane","Arcane"}, {"physical","Physical"},
}
local TRACK_CHOICES = {
    {"charcoal","Charcoal"}, {"graphite","Graphite"},
    {"warm_leather","Warm leather"}, {"brushed_metal","Brushed metal"},
}
local function ValidColor(v)
    return type(v) == "string" and #v == 8 and v:match("^%x+$") ~= nil
end
function M.Color(argb, fallback)
    local c = ValidColor(argb) and argb or (ValidColor(fallback) and fallback or "FFFFFFFF")
    return tonumber(c:sub(3,4),16)/255, tonumber(c:sub(5,6),16)/255,
        tonumber(c:sub(7,8),16)/255, tonumber(c:sub(1,2),16)/255
end
-- Spells that get their own color while the player keeps the default colors. Everything not listed keeps the
-- color for its kind (debuffs purple, buffs green), so only the other families are needed. All ranks are listed.
local SPELL_COLORS = {
    harmful = {
        { "fire", { 14914,15261,15262,15263,15264,15265,15266,15267, -- Holy Fire
            348,707,1094,2941,11665,11667,11668,25309, -- Immolate
            8050,8052,8053,10447,10448,29228 } }, -- Flame Shock
        { "nature", { 1978,13549,13550,13551,13552,13553,13554,13555,25295, -- Serpent Sting
            5570,24974,24975,24976,24977 } }, -- Insect Swarm
    },
    helpful = {
        { "holy", { 17,592,600,3747,6065,6066,10898,10899,10900,10901 } }, -- Power Word: Shield
    },
}
-- The families to split a kind into, or none when the player chose a color or the minimal look.
function M.SpellFamilies(style, polarity)
    local C = R.AuraweaveConfig
    local key = polarity == "helpful" and "helpfulColor" or "harmfulColor"
    if not style or style.spellColors == false or style.fillTexture == "minimal"
        or (style.palette and style.palette ~= "group")
        or (C and style[key] and style[key] ~= C.DEFAULTS[key]) then return {} end
    return SPELL_COLORS[polarity] or {}
end
function M.FamilyStyle(style, family)
    local out = {}
    for key, value in pairs(style) do out[key] = value end
    out.palette = family
    return out
end
-- A spell's name stands for every rank the spellbook lists, so a new rank keeps the player's color.
local function Ranks(ids)
    local name = C_Spell and C_Spell.GetSpellName
    local book = C_SpellBook
    local out, have = {}, {}
    for _, id in ipairs(ids) do out[#out + 1], have[id] = id, true end
    if not (name and book and book.GetNumSpellBookSkillLines) then return out end
    local wanted = name(ids[1])
    if not wanted then return out end
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    for line = 1, book.GetNumSpellBookSkillLines() or 0 do
        local info = book.GetSpellBookSkillLineInfo(line)
        for index = (info and info.itemIndexOffset or 0) + 1, (info and info.itemIndexOffset or 0) + (info and info.numSpellBookItems or 0) do
            local item = book.GetSpellBookItemInfo(index, bank)
            local id = item and item.spellID
            if id and not have[id] and item.name == wanted then out[#out + 1], have[id] = id, true end
        end
    end
    return out
end
M.Ranks = Ranks
-- The spells on one of the player bar's lists, with every rank in the spellbook.
function M.PlayerSpells(key)
    local C = R.AuraweaveConfig
    local out = {}
    for _, id in ipairs(C and C.IdList(C.Get(key)) or {}) do
        for _, rank in ipairs(Ranks({ id })) do out[rank] = true end
    end
    return out
end
-- The player's colored spells for one kind of effect, in the order added.
function M.CustomSpells(polarity)
    local C = R.AuraweaveConfig
    local out, letter = {}, polarity == "helpful" and "h" or "d"
    for _, entry in ipairs(C and C.CustomList(C.Get("customSpells")) or {}) do
        if entry.kind == letter or entry.kind == "a" then
            out[#out + 1] = { ids = Ranks(entry.ids), theme = entry.theme, color = entry.color, tinted = entry.tinted }
        end
    end
    return out
end
function M.CustomStyle(style, entry)
    local out = M.FamilyStyle(style, entry.theme)
    out.materialTheme = "legacy" -- explicit spell art always takes precedence
    if entry.theme == "custom" then out.fillColor = entry.color end
    local painted = R.AuraweaveConfig.PAINTED[entry.theme]
    if painted then
        out.painted = painted
        out.paintTint = entry.tinted and entry.color or nil
    elseif R.LivingInterface and R.LivingInterface.AURAS[entry.theme] then
        out.pilotMaterial = entry.theme
        out.pilotTint = entry.tinted and entry.color or nil
    end
    return out
end
function M.BaseStyle(style, polarity)
    local material = style.materialTheme
    if not R.LivingInterface or style.painted or style.pilotMaterial or not material or material == "legacy"
        or style.fillTexture ~= "auto" or style.preset == "minimal" then return style end
    local C = R.AuraweaveConfig
    if material == "auto" then
        local family = style.palette
        material = C.PAINTED["painted" .. (family or "")] and family or (polarity == "helpful" and "holy" or "shadow")
    end
    local colorKey = polarity == "helpful" and "helpfulColor" or "harmfulColor"
    local tint
    if style.palette == "custom" then tint = style.fillColor
    elseif style[colorKey] ~= C.DEFAULTS[colorKey] then tint = style[colorKey] end
    local resolved = M.FamilyStyle(style, style.palette)
    resolved.painted, resolved.paintTint = material, tint
    return resolved
end

function M.ForSpell(style, polarity, spellID)
    for _, entry in ipairs(M.CustomSpells(polarity)) do
        for _, id in ipairs(entry.ids) do
            if id == spellID then return M.CustomStyle(style, entry) end
        end
    end
    for _, entry in ipairs(M.SpellFamilies(style, polarity)) do
        for _, id in ipairs(entry[2]) do
            if id == spellID then return M.FamilyStyle(style, entry[1]) end
        end
    end
    return style
end

function M.Palette(style, polarity)
    local s = style or {}
    local c = PALETTES[s.palette]
    if s.palette == "custom" then c = s.fillColor or "FFFFFFFF"
    elseif not c then
        c = polarity == "helpful" and (s.helpfulColor or PALETTES.holy)
            or (s.harmfulColor or PALETTES.shadow)
    end
    return M.Color(c, polarity == "helpful" and PALETTES.holy or PALETTES.shadow)
end
function M.PaletteChoices()
    return {{"group","Helpful / harmful"}, {"shadow","Shadow"}, {"holy","Holy"},
        {"fire","Fire"}, {"nature","Nature"}, {"frost","Frost"}, {"arcane","Arcane"},
        {"physical","Physical"}, {"neutral","Neutral"}, {"custom","Custom color"}}
end
local function CopyChoices(first, current)
    local out, found = {}, false
    for _, entry in ipairs(first) do
        out[#out+1] = {entry[1],entry[2]}
        found = found or entry[1] == current
    end
    if current and not found then out[#out+1] = {current,current .. " (not available)"} end
    return out
end
function M.Font(id)
    local base = rawget(_G,"GameFontHighlightSmall")
    -- Read only the global game FontObject, never an aura-owned font string.
    local fallback = base and base.GetFont and base:GetFont() or rawget(_G,"STANDARD_TEXT_FONT")
    local fonts = R.MenuStyle and R.MenuStyle.Fonts
    local choice = id or "readable"
    if choice == "readable" then
        local locale = GetLocale and GetLocale()
        if locale == "koKR" or locale == "zhCN" or locale == "zhTW" or locale == "ruRU" then
            return fallback, "locale", fallback
        end
        choice = "Alegreya Sans Bold"
    end
    if choice == "default" or choice == "inherit" then return fallback,"default",fallback end
    if fonts and fonts.Resolve then
        local face, state = fonts.Resolve(choice,fallback)
        return face or fallback, state or "ok", fallback
    end
    return fallback,"missing",fallback
end
function M.FontChoices(current)
    local first = {{"readable","Alegreya Sans Bold (default)"}, {"default","Game font"}}
    local fonts = R.MenuStyle and R.MenuStyle.Fonts
    return fonts and fonts.Choices and fonts.Choices(current or "readable",first)
        or CopyChoices(first,current or "readable")
end
function M.Fill(id, style, polarity, context)
    local s = style or {}
    local choice = id or s.fillTexture or "auto"
    local base = s.preset == "minimal" and "minimal" or (M.FILLS[s.palette] and s.palette) or "living"
    local builtin = choice == "auto" and base or (M.FILLS[choice] and choice)
    if builtin then
        local effects = R.AuraweaveEffects
        local materialStyle = s
        if effects and effects.NativeTexture and choice ~= (s.fillTexture or "auto") then
            -- A gallery asks for an explicit candidate with the current style.
            -- Tell the compositor which candidate it is drawing, without saving it.
            materialStyle = {}
            for key,value in pairs(s) do materialStyle[key] = value end
            materialStyle.fillTexture = choice
        end
        local composed = effects and effects.NativeTexture and effects.NativeTexture(materialStyle,polarity,builtin)
        return composed or (M.MEDIA .. M.FILLS[builtin]), "builtin", builtin
    end
    local bars = R.MenuStyle and R.MenuStyle.StatusBars
    local path, state
    if bars and bars.Resolve then path,state = bars.Resolve(choice) end
    if path then return path,state or "ok" end
    -- Keep the saved name intact; never interpret it as an arbitrary file path.
    local pathFallback = M.Fill(base,s,polarity,context)
    return pathFallback,"missing",base
end
function M.FillChoices(current)
    local bars = R.MenuStyle and R.MenuStyle.StatusBars
    return bars and bars.Choices and bars.Choices(current or "auto",FILL_CHOICES)
        or CopyChoices(FILL_CHOICES,current or "auto")
end
function M.Track(id)
    local found = M.TRACKS[id or "charcoal"]
    return M.MEDIA .. (found or M.TRACKS.charcoal), found and "builtin" or "missing"
end
function M.TrackChoices(current) return CopyChoices(TRACK_CHOICES,current or "charcoal") end
function M.Subscribe(fn)
    if type(fn) ~= "function" then return end
    local ms = R.MenuStyle
    if ms and ms.Fonts and ms.Fonts.Subscribe then ms.Fonts.Subscribe(fn) end
    if ms and ms.StatusBars and ms.StatusBars.Subscribe then ms.StatusBars.Subscribe(fn) end
end
