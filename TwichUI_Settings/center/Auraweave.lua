-- Auraweave's workspace. The samples are drawn by the bars' own appearance renderer on an isolated surface:
-- no units, no live effects, no native aura objects, and nothing about the sample is saved.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local SAMPLES = {
    harmful = { { "Shadow Word: Pain", "Spell_Shadow_ShadowWordPain", 18, 12, 1, 589 }, { "Holy Fire", "Spell_Holy_SearingLight", 10, 5, 1, 14914 } },
    helpful = { { "Renew", "Spell_Holy_Renew", 15, 11, 3, 139 }, { "Power Word: Shield", "Spell_Holy_PowerWordShield", 30, 17, 1, 17 } },
}
local SCENES = { { "mixed", "Both kinds" }, { "harmful", "Harmful effects" }, { "helpful", "Helpful effects" }, { "expiring", "About to expire" } }
local NAMES = { icon = "Spell icon", name = "Spell name", duration = "Time left", stacks = "Stack count", fill = "Bar fill" }
local ZONES = { icon = "icon", name = "name", duration = "time", stacks = "stacks" }

local function Icon(name) return "Interface\\Icons\\" .. name end

local function Time(seconds, format)
    if format == "decimal" then return ("%.1f"):format(seconds) end
    local whole = math.ceil(seconds)
    if format == "seconds" then return tostring(whole) end
    if format == "twoUnits" then return ("%dm %ds"):format(math.floor(whole / 60), whole % 60) end
    return whole .. "s"
end

-- A stack of sample bars. Draw(scene) lays them out and returns width, height and the clickable parts.
---------------------------------------------------------------------------
-- What the player bar shows: your own lists, and the buffs on you now
---------------------------------------------------------------------------
local function SpellName(id)
    return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or ("Spell " .. id)
end
local function SpellIcon(id)
    return C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id) or 134400
end
-- The buffs on you now. The game hides some of them from addons, above all in combat; those are left out.
local function ActiveBuffs()
    local out, seen = {}, {}
    local api = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    for i = 1, api and 40 or 0 do
        local ok, id = pcall(function()
            local aura = api("player", i, "HELPFUL")
            if not aura then return false end
            local found = aura.spellId
            if issecretvalue and issecretvalue(found) then return nil end
            return found
        end)
        if ok and id == false then break end
        if ok and type(id) == "number" and not seen[id] then seen[id], out[#out + 1] = true, id end
    end
    return out
end
-- "added", "removed", "ignored" (by the lists under Effects) or "shown"
local function PlayerState(id)
    local Config, Media = R.AuraweaveConfig, R.AuraweaveMedia
    if Media.PlayerSpells("playerRemovedSpells")[id] then return "removed" end
    if Media.PlayerSpells("playerAddedSpells")[id] then return "added" end
    local typed = Config.Get("helpfulHiddenSpells")
    local hidden = R.AuraweaveIgnores and R.AuraweaveIgnores.Hidden("helpful")
    if hidden and hidden[id] or typed ~= "none" and (Config.SpellMap(typed) or {})[id] then return "ignored" end
    return "shown"
end
-- The sample player bar leads with what you added and leaves out what you removed.
local function PlayerSamples(fallback)
    local out, have = {}, {}
    local function Add(id)
        if #out < 4 and not have[id] and PlayerState(id) ~= "removed" then
            have[id] = true
            out[#out + 1] = { SpellName(id), id, 30, 20, 0, id }
        end
    end
    for _, id in ipairs(R.AuraweaveConfig.IdList(R.AuraweaveConfig.Get("playerAddedSpells")) or {}) do Add(id) end
    for _, s in ipairs(fallback) do
        if #out < 2 and not have[s[6]] and PlayerState(s[6]) ~= "removed" then out[#out + 1] = s end
    end
    return out
end

local function Sample(parent)
    local Config, A, E = R.AuraweaveConfig, R.AuraweaveAppearance, R.AuraweaveEffects
    local frame = CreateFrame("Frame", nil, parent)
    local rows, live, elapsed = {}, {}, 0
    local function Row(i, style, polarity)
        if not rows[i] then
            local host = CreateFrame("Frame", nil, frame)
            rows[i] = { host = host, regions = A.Create(host, 240, style, polarity, "preview") }
        end
        return rows[i]
    end
    local function Animate(row)
        local data, style, regions = row.data, row.style, row.regions
        local remaining = data.start - elapsed % data.start
        A.SetPreviewValue(regions,remaining / data.length)
        regions.time:SetText(Time(remaining, style.durationFormat))
        local warn = style.lowTimeColorEnabled and remaining <= style.warningSeconds
        local text = A.TextStyle(style, "time")
        if warn then regions.time:SetTextColor(R.AuraweaveMedia.Color(style.lowTimeColor))
        else regions.time:SetTextColor(text.r, text.g, text.b, text.a) end
        if E then E.Ending(regions, remaining / data.length <= .3) end
        -- a sample that starts over has just been applied again
        if E and row.last and remaining > row.last + .5 then E.Flash(regions) end
        row.last = remaining
    end
    local function Still()
        local motion = R.SettingsWidgets and R.SettingsWidgets.Motion
        return motion and motion.Enabled and not motion.Enabled()
    end
    frame:SetScript("OnUpdate", function(_, step)
        elapsed = elapsed + step
        for _, row in ipairs(live) do Animate(row) end
    end)
    local function Draw(scene, as)
        local player = as == "player" or not as and R.AuraweaveSettings.scope == "player"
        local Look = player and Config.PlayerSnapshot or Config.Snapshot
        local styles = { harmful = Look("harmful"), helpful = Look("helpful") }
        local prefix = player and "player" or ""
        local matched = Config.Get(player and "playerMatchWidth" or "matchWidth")
        local width = matched and 240 or Config.Get(player and "playerWidth" or "width")
        local wanted = {}
        -- The sample leads with the player's own colored spells, so their colors show without a fight.
        local function Samples(polarity)
            local out, media = {}, R.AuraweaveMedia
            for _, entry in ipairs(media and media.CustomSpells and media.CustomSpells(polarity) or {}) do
                local id = entry.ids[1]
                local name = #out < 2 and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
                if name then out[#out + 1] = { name, C_Spell.GetSpellTexture and id or "INV_Misc_QuestionMark", 18, 12, 0, id } end
            end
            for _, s in ipairs(SAMPLES[polarity]) do
                local shown = false
                for _, o in ipairs(out) do shown = shown or o[1] == s[1] end
                if #out < 2 and not shown then out[#out + 1] = s end
            end
            return out
        end
        for _, polarity in ipairs({ "harmful", "helpful" }) do
            local asked = scene == polarity
            local key = player and (polarity == "harmful" and "playerHarmful" or "playerHelpful") or polarity
            if asked or (scene == "mixed" or scene == "expiring") and Config.Get(key) then
                local samples = player and polarity == "helpful" and PlayerSamples(Samples(polarity)) or Samples(polarity)
                for i = 1, math.min(#samples, Config.Get(key .. "Limit")) do
                    local s = samples[i]
                    wanted[#wanted + 1] = { polarity = polarity, name = s[1], icon = type(s[2]) == "number" and C_Spell.GetSpellTexture(s[2]) or Icon(s[2]), length = s[3],
                        start = scene == "expiring" and 2.5 + i * .4 or s[4], stacks = s[5], spell = s[6] }
                end
            end
        end
        local tall, previous = 0, nil
        for i, data in ipairs(wanted) do
            local style = styles[data.polarity]
            if previous then tall = tall + (previous == data.polarity and style.spacing or style.groupSpacing) end
            data.y, previous = tall, data.polarity
            tall = tall + style.height
        end
        local up = Config.Get(prefix == "" and "grow" or "playerGrow") == "up"
        wipe(live)
        local parts = {}
        for i, data in ipairs(wanted) do
            local style = styles[data.polarity]
            local media = R.AuraweaveMedia
            if media and media.ForSpell then style = media.ForSpell(style, data.polarity, data.spell) end
            local row = Row(i, style, data.polarity)
            local landed = row.name ~= data.name or not row.host:IsShown()
            row.data, row.style, row.slot, row.name, row.last = data, style, i, data.name, nil
            local y = up and tall - data.y - style.height or data.y
            row.host:ClearAllPoints()
            row.host:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
            row.host:Show()
            local regions = row.regions
            A.Apply(regions, width, style, data.polarity)
            regions.bar:SetMinMaxValues(0, 1)
            regions.icon:SetTexture(data.icon)
            regions.name:SetText(data.name)
            local joined = regions.geometry.joined
            local count = joined == "before" and "(%d) " or joined and "(%d)" or "%d"
            regions.stacks:SetText(data.stacks > 1 and count:format(data.stacks) or "")
            live[#live + 1] = row
            if E then
                if Still() then E.Stop(regions)
                else
                    E.Play(regions)
                    if landed then E.Flash(regions) end
                end
            end
            Animate(row)
            local g = regions.geometry
            parts[#parts + 1] = { key = "fill:" .. i, object = "fill", title = NAMES.fill, x = g.barX, y = y,
                spell = data.polarity == "helpful" and data.spell or nil,
                w = g.barWidth, h = g.height, level = 11 }
            for key, zone in pairs(ZONES) do
                local z = g.zones[zone]
                if z and z.shown ~= false and style[key] and z.w > 0
                    and (key ~= "stacks" or data.stacks > 1) then
                    local x, wide = z.x, z.w
                    local counted = data.stacks > 1 and regions.stacks:GetStringWidth() or 0
                    if g.joined == "before" then
                        if key == "name" then x, wide = x + counted, math.min(wide - counted, regions.name:GetStringWidth() + 2)
                        elseif key == "stacks" then wide = counted end
                    elseif g.joined then
                        if key == "name" then wide = math.min(wide, regions.name:GetStringWidth() + 2)
                        elseif key == "stacks" then x, wide = x + regions.name:GetStringWidth() + 3, counted end
                    end
                    parts[#parts + 1] = { key = key .. ":" .. i, object = key, element = key, title = NAMES[key],
                        spell = data.polarity == "helpful" and data.spell or nil,
                        x = x, y = y + z.y, w = wide, h = z.h, level = 13 }
                end
            end
        end
        for i = #wanted + 1, #rows do
            if E then E.Stop(rows[i].regions) end
            rows[i].host:Hide()
        end
        frame:SetSize(width, math.max(1, tall))
        return width, math.max(1, tall), parts
    end
    return frame, Draw
end

---------------------------------------------------------------------------
-- Design canvas
---------------------------------------------------------------------------
-- Which toolbar panel holds a setting; false leaves it beside the preview. As in a word processor, the toolbar has
-- what any design has (text, color, border, size and spacing) and the side has what only aura bars have.
local LAYOUT = { auraweaveHeight = true, auraweaveSpacing = true, auraweaveGroupSpacing = true, auraweaveOpacity = true,
    auraweaveIconSide = true, auraweaveIconSize = true, auraweaveIconGap = true, auraweaveIconInset = true }
local FILL = { auraweaveFillTexture = true, auraweavePalette = true, auraweaveFillColor = true, auraweaveHelpfulColor = true,
    auraweaveHarmfulColor = true, auraweaveBrightness = true, auraweaveFillOpacity = true, auraweaveTrack = true }
local function Tool(id, object)
    if id:find("Font") or id:find("Style$") and not id:find("BorderMaterial") or id == "auraweaveLowTimeColor" then return "text" end
    if object == "border" or id:find("IconBorder") then return "border" end
    if FILL[id] or id:find("Background") or id:find("FillBack") then return "fill" end
    if LAYOUT[id] then return "layout" end
    return false
end
function S.CombatBuilders.auraweave(pane, height, w)
    local Page, Config = R.AuraweaveSettings, R.AuraweaveConfig
    local function Scene(scope) return scope == "all" and "mixed" or scope == "player" and "helpful" or scope end
    local scene = Scene(Page.scope)
    local picker = C.Dropdown(pane.ctx, pane, 180, { { value = "all", label = "Style: all bars" },
        { value = "helpful", label = "Style: helpful only" }, { value = "harmful", label = "Style: harmful only" }, { value = "player", label = "Style: player bars" } },
        Page.scope, function(value) Page.SetScope(value) end)
    U.Place(picker, pane, 286, 4)
    C.Tooltip(pane.ctx, picker, { title = "Style applies to",
        text = "Helpful and harmful bars inherit the shared style until you change something for one of them." })
    Page.OnScope = function(scope)
        scene = Scene(scope)
        picker:SetValue(scope)
    end
    local items = {
        { "icon", NAMES.icon, Icon("Spell_Holy_Renew") }, { "name", NAMES.name, Icon("INV_Scroll_03") },
        { "duration", NAMES.duration, Icon("INV_Misc_PocketWatch_01") }, { "stacks", NAMES.stacks, Icon("INV_Misc_Herb_Felblossom") },
    }
    local function Show(id, on) K.rowsById[Page.Id(id)]:GetSetting():SetValue(on) end
    S.VisualEditor(pane, {
        page = "auraweave", name = "Aura bars", whole = "All bars", height = height, single = true,
        margins = { 70, 70 }, maxFit = 3,
        include = function(row) return Page.objects[row.id] ~= nil end,
        headings = function(row) return Page.headings[row.id] end,
        -- text and color settings open from the toolbar, as on the Dungeon Tracker; the rest sits beside the preview
        tool = function(row) return Tool(row.id, Page.objects[row.id]) end,
        keepTools = true,
        align = { name = "auraweaveNameFontAlign", duration = "auraweaveDurationFontAlign", stacks = "auraweaveStacksFontAlign" },
        classify = function(row) return Page.objects[row.id] end,
        objectName = function(key) return NAMES[key] end,
        surfaceNote = "These settings apply to every bar in the chosen style.",
        -- right-click a sample of the player bar to take that effect off it
        partMenu = function(part)
            if Page.scope ~= "player" or not part.spell then return {} end
            return { { label = "Remove " .. SpellName(part.spell) .. " from your player bar", destructive = true,
                action = function()
                    if not S.reviewPrivacy then Config.PlayerEffect(part.spell, "remove"); S.Refresh() end
                end } }
        end,
        partNote = "These settings apply to every bar in the chosen style.",
        -- a change of style view starts a new undo history, so an undo never lands in another group
        values = { auraweaveScopeView = { GetValue = function() return Page.scope end, SetValue = function() end } },
        scenarios = { list = SCENES, get = function() return scene end, set = function(key) scene = key end },
        elements = {
            items = items, title = "On each bar", intro = "Click to add or edit.", used = "Shown",
            addLabel = "Show", removeLabel = "Hide",
            state = function(id) return Config.Get(id, Page.scope) == true, nil, true end,
            name = function(id) return NAMES[id] end, object = function(id) return id end,
            add = function(id) Show(id, true) end, remove = function(id) Show(id, false) end,
        },
        render = function(box)
            local sample, Draw = Sample(box)
            sample:SetPoint("TOPLEFT")
            return {
                scale = function() return Config.Get("scale") / 100 end,
                update = function() return Draw(scene) end,
            }
        end,
    })
end

---------------------------------------------------------------------------
-- The sample beside the other tabs, the presets and hidden spells
---------------------------------------------------------------------------
local function Preview(parent, width, height, w)
    local note = U.Text(parent, "Sample effects on your target. Not live timers.", "caption", 0, 0, width)
    local stage = U.Panel(parent, 0, 28, width, math.min(230, height - 40), "worked_iron")
    local holder = CreateFrame("Frame", nil, stage)
    holder:SetPoint("CENTER")
    local sample, Draw = Sample(holder)
    sample:SetPoint("CENTER")
    -- On the Player bar tab the sample is your own bar, and a right-click takes that effect off it.
    local hits = {}
    local function Hit(i)
        local hit = CreateFrame("Button", nil, holder)
        hit:SetFrameLevel(holder:GetFrameLevel() + 20)
        hit:RegisterForClicks("RightButtonUp")
        hit.menu = C.ContextMenu(w.ctx, hit, 240, function()
            local id = hit.spell
            if not id then return {} end
            return { { label = "Remove " .. SpellName(id) .. " from your player bar", destructive = true, action = function()
                if not S.reviewPrivacy then R.AuraweaveConfig.PlayerEffect(id, "remove"); S.Refresh() end
            end } }
        end)
        hit:SetScript("OnClick", function() hit.menu:OpenMenu() end)
        hits[i] = hit
        return hit
    end
    U.OnRefresh(parent, function()
        local mine = w.combatActiveTab == "player"
        local wide, tall, parts = Draw(mine and "helpful" or "mixed", mine and "player" or nil)
        local scale = math.min(1.5, (width - 28) / wide, (stage:GetHeight() - 28) / tall)
        holder:SetScale(scale); holder:SetSize(wide, tall)
        local used = 0
        for _, part in ipairs(mine and parts or {}) do
            if part.object == "fill" and part.spell then
                used = used + 1
                local hit = hits[used] or Hit(used)
                hit.spell = part.spell
                hit:ClearAllPoints(); hit:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -part.y)
                hit:SetSize(wide, part.h); hit:Show()
            end
        end
        for i = used + 1, #hits do hits[i]:Hide() end
        note:SetText(mine and "A sample of your player bar. Right-click a bar to remove it."
            or R:Enabled("auraweave") and "Sample effects on your target. Not live timers."
            or "Auraweave is off: this is how the bars will look.")
    end)
    w.OnPreviewTabChanged = function() w:Refresh() end
end

local function Presets(parent, width, w)
    local Page, Config = R.AuraweaveSettings, R.AuraweaveConfig
    local A = R.AuraweaveAppearance
    U.Section(parent, "Presets", 0, 0, width)
    local each = math.floor((width - 8) / 2)
    local looks = {
        living = { track = "charcoal", fillTexture = "auto", brightness = 100, border = false, edgeGlow = true, wisps = true, motes = true },
        static = { track = "charcoal", fillTexture = "auto", brightness = 100, border = false, edgeGlow = true, wisps = true, motes = true },
        minimal = { track = "graphite", fillTexture = "minimal", brightness = 55, border = false, edgeGlow = false, wisps = false, motes = false },
        bronze = { track = "warm_leather", fillTexture = "auto", brightness = 100, border = true, borderMaterial = "bronze", iconBorder = true, edgeGlow = true, wisps = true, motes = true },
    }
    for i, choice in ipairs(Config.CHOICES.preset) do
        local id = choice[1]
        local x, y = (i - 1) % 2 * (each + 8), 30 + math.floor((i - 1) / 2) * 88
        local tile = U.Tile(parent, x, y, each, 80, choice[2], "", nil, function()
            local row = K.rowsById.auraweavePreset
            if not S.reviewPrivacy and Config.CanEdit() then row:GetSetting():SetValue(id); S.Refresh() end
        end, function() return Config.Get("preset", Page.scope) == id end)
        if i == 1 then w.focus.auraweavePreset = tile end
        local host = CreateFrame("Frame", nil, tile)
        host:SetPoint("BOTTOMLEFT", 14, 14); host:SetSize(each - 28, 20)
        local regions
        U.OnRefresh(parent, function()
            local polarity = (Page.scope == "helpful" or Page.scope == "player") and "helpful" or "harmful"
            local style = Config.Snapshot(Page.scope)
            for key, value in pairs(looks[id]) do style[key] = value end
            style.preset, style.height, style.opacity = id, 20, 100
            regions = regions or A.Create(host, each - 28, style, polarity, "preview")
            A.Apply(regions, each - 28, style, polarity)
            local s = SAMPLES[polarity][1]
            regions.bar:SetMinMaxValues(0, 1); A.SetPreviewValue(regions,.7)
            regions.icon:SetTexture(Icon(s[2])); regions.name:SetText(s[1]); regions.time:SetText(s[4] .. "s"); regions.stacks:SetText("")
            tile:SetEnabled(Config.CanEdit())
        end)
    end
    return 30 + 2 * 88
end

local CLASSES = { { "ALL", "Everyone" }, { "PRIEST", "Priest" }, { "DRUID", "Druid" }, { "MAGE", "Mage" },
    { "PALADIN", "Paladin" }, { "WARLOCK", "Warlock" }, { "HUNTER", "Hunter" }, { "SHAMAN", "Shaman" },
    { "WARRIOR", "Warrior" }, { "ROGUE", "Rogue" } }

-- The buffs left out by default, each with its icon and a switch. On means it shows on the bars.
local function DefaultIgnores(parent, width, w, top)
    local Ignores, Config, E = R.AuraweaveIgnores, R.AuraweaveConfig, U.RuleEditor
    U.Section(parent, "Hidden by default", 0, top, width)
    local note = U.Text(parent, "Long buffs you rarely need to watch are left off helpful bars. Switch one on to show it. This works on your own and friendly players' buffs.",
        "caption", 0, top + 30, width)
    local y = top + 30 + math.max(30, note:GetStringHeight()) + 8
    local order = {}
    local mine = UnitClass and select(2, UnitClass("player"))
    for _, class in ipairs(CLASSES) do
        if class[1] == "ALL" or class[1] ~= mine then order[#order + 1] = class
        else table.insert(order, 1, class) end
    end
    local columns = width >= 520 and 2 or 1
    local cell = math.floor((width - (columns - 1) * 24) / columns)
    for _, class in ipairs(order) do
        local n = 0
        for _, group in ipairs(Ignores.GROUPS) do
            if group[2] == class[1] then
                if n == 0 then U.Text(parent, class[2], "controlLabel", 0, y, width); y = y + 24 end
                local x, row = (n % columns) * (cell + 24), y + math.floor(n / columns) * 34
                U.Place((C.Icon(w.ctx, parent, 26, group[4])), parent, x, row, 26, 26)
                U.Text(parent, group[3], "body", x + 36, row + 6, cell - 36 - E.SWITCH_W - 8)
                local key = group[1]
                local switch = E.Switch(parent, w.ctx, function(value)
                    if not S.reviewPrivacy then Ignores.SetShown(key, value) end
                end, { on = "Shown on the bars", off = "Hidden from the bars", text = group[3] })
                U.Place(switch, parent, x + cell - E.SWITCH_W, row + 1)
                local function Paint()
                    switch:SetValue(Ignores.IsShown(key))
                    switch:SetEnabled(Config.CanEdit())
                end
                U.OnRefresh(parent, Paint)
                Paint()
                n = n + 1
            end
        end
        if n > 0 then y = y + math.ceil(n / columns) * 34 + 10 end
    end
    return y
end

local function HiddenSpells(parent, width, w)
    local Page, Config = R.AuraweaveSettings, R.AuraweaveConfig
    U.Section(parent, "Also hide by spell ID", 0, 0, width)
    local note = U.Text(parent, "Up to 12 exact spell IDs, separated by commas. The game may not match helpful effects on enemies or harmful effects on friends.",
        "caption", 0, 30, width)
    local top = 30 + math.max(30, note:GetStringHeight()) + 10
    for i, entry in ipairs(Page.spells) do
        local y = top + (i - 1) * 62
        U.Text(parent, entry.label, "controlLabel", 0, y, width)
        local box
        box = C.Input(w.ctx, parent, width, "", function() end)
        box:SetMaxLetters(100)
        U.Place(box, parent, 0, y + 22)
        w.focus[entry.id] = box
        local function Paint()
            local v = Config.Get(entry.key)
            if not box:HasFocus() then box:SetText(v == "none" and "" or v) end
            box:SetEnabled(Config.CanEdit())
        end
        box:SetScript("OnEnterPressed", function()
            if not S.reviewPrivacy and not Config.Set(entry.key, box:GetText() or "") then
                R.Print("Use unique spell IDs separated by commas, 12 at most.")
            end
            box:ClearFocus(); Paint()
        end)
        box:SetScript("OnEscapePressed", function() box:ClearFocus(); Paint() end)
        U.OnRefresh(parent, Paint)
        Paint()
    end
    return DefaultIgnores(parent, width, w, top + #Page.spells * 62 + 8)
end

-- Spells with their own look. Drag one from the spellbook onto the card, or search for it.
local function SpellColors(parent, width, w)
    local Config, Media = R.AuraweaveConfig, R.AuraweaveMedia
    U.Section(parent, "Spell appearance", 0, 0, width)
    local note = U.Text(parent, "Give a spell its own material and color. Drag it from the spellbook or choose it by name. Preview changes appear immediately. Live bars update after edits settle outside combat.",
        "caption", 0, 30, width)
    local top = 30 + math.max(30, note:GetStringHeight()) + 10
    local selector
    local said = U.Text(parent, "", "supporting", 0, top + 62, width)
    local function Add(entity)
        if S.reviewPrivacy or not entity or not Config.CanEdit() then return end
        local list = Config.CustomList(Config.Get("customSpells")) or {}
        for _, entry in ipairs(list) do
            for _, id in ipairs(entry.ids) do
                if id == entity.id then said:SetText("That spell is already in the list."); return end
            end
        end
        if #list >= Config.CUSTOM_LIMIT then said:SetText("The list is full. Remove one first."); return end
        local kind = "a"
        if C_Spell and C_Spell.IsSpellHarmful and C_Spell.IsSpellHarmful(entity.id) then kind = "d"
        elseif C_Spell and C_Spell.IsSpellHelpful and C_Spell.IsSpellHelpful(entity.id) then kind = "h" end
        list[#list + 1] = { ids = { entity.id }, kind = kind, theme = "custom", color = "FF3FB8FF" }
        said:SetText(Config.SetCustomList(list) and "Added. Pick its theme or color." or "That spell could not be added.")
        S.Refresh()
    end
    selector = U.Place(C.EntitySelector(parent, { ctx = w.ctx, kinds = { "spell" }, width = math.min(width, 360),
        prompt = "Drag or choose a spell", onSelect = function(entity) Add(entity); selector:SetValue(nil) end }), parent, 0, top)
    w.focus.auraweaveSpellColors = selector

    local listTop = top + 90
    local rows = {}
    local function Change(index, field, value)
        if S.reviewPrivacy then return end
        local list = Config.CustomList(Config.Get("customSpells")) or {}
        local entry = list[index]
        if not entry then return end
        if field == "remove" then table.remove(list, index)
        else
            entry[field] = value
            if field == "color" then
                if Config.IsPilot(entry.theme) then entry.tinted = true
                else entry.theme = "custom" end
            elseif field == "theme" and not Config.IsPilot(value) then
                entry.tinted = nil
            end
        end
        Config.SetCustomList(list); S.Refresh()
    end
    local options = {}
    for i, theme in ipairs(Config.CUSTOM_THEMES) do options[i] = { label = theme[2], value = theme[1] } end
    local function Row(index)
        local f = C.Frame(w.ctx, "Frame", parent)
        U.Place(f, parent, 0, listTop + (index - 1) * 75, width, 72)
        f.icon = C.Icon(w.ctx, f, 28, 134400)
        U.Place(f.icon, f, 0, 6, 28, 28)
        local nameWidth = math.max(80, width - 38 - 150 - 140 - 90 - 24)
        f.name = U.Text(f, "", "body", 38, 12, nameWidth)
        local x = 38 + nameWidth + 8
        f.theme = U.Place(C.Dropdown(w.ctx, f, 150, options, "custom", function(value) Change(index, "theme", value) end), f, x, 4)
        f.color = U.Place(C.ColorPicker(w.ctx, f, 140, { value = { 1, 1, 1, 1 }, alpha = false, commit = function(r, g, b)
            Change(index, "color", ("FF%02X%02X%02X"):format(r * 255 + .5, g * 255 + .5, b * 255 + .5))
        end }), f, x + 158, 4)
        U.Button(f, "Remove", x + 306, 4, 90, function() Change(index, "remove") end)
        f.sample = C.Frame(w.ctx, "Frame", f)
        f.sample:SetPoint("TOPLEFT", f, "TOPLEFT", 38, -42)
        f.resetTint = U.Button(f, "Reset tint", x + 158, 40, 140, function() Change(index,"tinted",nil) end)
        f:HookScript("OnHide",function()
            if f.regions then R.AuraweaveEffects.Stop(f.regions) end
        end)
        f:HookScript("OnShow",function()
            if f.regions then R.AuraweaveEffects.Play(f.regions) end
        end)
        return f
    end
    local empty = U.Text(parent, "No spells have their own color yet.", "supporting", 0, listTop, width)
    local function Paint()
        local list = Config.CustomList(Config.Get("customSpells")) or {}
        empty:SetShown(#list == 0)
        for i = 1, Config.CUSTOM_LIMIT do
            local entry = list[i]
            if entry then
                rows[i] = rows[i] or Row(i)
                local f, id = rows[i], entry.ids[1]
                f.name:SetText(C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or ("Spell " .. id))
                f.icon:SetIcon(C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id) or 134400)
                f.theme:SetValue(entry.theme)
                local pilot = R.LivingInterface and R.LivingInterface.AURAS[entry.theme]
                local r, g, b = Media.Color(pilot and not entry.tinted and pilot.color or entry.color)
                f.color:SetValue(r, g, b, 1)
                f.resetTint:SetShown(pilot ~= nil and entry.tinted == true)
                local polarity = entry.kind == "d" and "harmful" or "helpful"
                local style = Media.CustomStyle(Config.Snapshot(polarity),entry)
                style.height, style.stacks = 18, false
                local A, E = R.AuraweaveAppearance, R.AuraweaveEffects
                local sampleWidth = math.min(232, width - 178)
                f.regions = f.regions or A.Create(f.sample,sampleWidth,style,polarity,"preview")
                A.Apply(f.regions,sampleWidth,style,polarity)
                f.regions.icon:SetTexture(C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id) or 134400)
                f.regions.name:SetText(f.name:GetText())
                f.regions.time:SetText("8.4s")
                f.regions.bar:SetMinMaxValues(0,1)
                A.SetPreviewValue(f.regions,.72)
                f:Show()
                if f:IsVisible() then E.Play(f.regions) end
            elseif rows[i] then rows[i]:Hide() end
        end
    end
    U.OnRefresh(parent, Paint)
    Paint()
    return listTop + Config.CUSTOM_LIMIT * 75
end

-- The player bar's effects in one place: what it shows, what was taken off it, and adding one.
local function PlayerEffects(parent, width, w)
    local Config = R.AuraweaveConfig
    local ROWS, ROW = 10, 36
    U.Section(parent, "Effects on your player bar", 0, 0, width)
    local note = U.Text(parent, "Buffs that pass your filters show by themselves. Add one to always show it, or remove one so it never does. "
        .. "The target bars are not changed. The game does not let addons choose debuffs on you by name.", "caption", 0, 30, width)
    local top = 30 + math.max(30, note:GetStringHeight()) + 10
    local said = U.Text(parent, "", "supporting", 0, top + 62, width)
    local function Do(id, what, words)
        if S.reviewPrivacy or not Config.CanEdit() then return end
        said:SetText(Config.PlayerEffect(id, what) and (SpellName(id) .. words) or "That list is full. Remove one first.")
        S.Refresh()
    end
    local add
    add = U.Place(C.EntitySelector(parent, { ctx = w.ctx, kinds = { "spell" }, width = math.min(width, 360),
        prompt = "Add an effect",
        suggestions = function()
            local entries = {}
            for _, id in ipairs(ActiveBuffs()) do
                entries[#entries + 1] = { kind = "spell", id = id, note = PlayerState(id) ~= "shown" and PlayerState(id) or nil }
            end
            return { { title = "On you now", entries = entries } }
        end,
        onSelect = function(entity)
            add:SetValue(nil)
            if not entity then return end
            if C_Spell and C_Spell.IsSpellHarmful and C_Spell.IsSpellHarmful(entity.id)
                and not (C_Spell.IsSpellHelpful and C_Spell.IsSpellHelpful(entity.id)) then
                said:SetText("That is a debuff. The game only lets the player bar choose buffs by name.")
                return
            end
            Do(entity.id, "add", " is now always shown.")
        end }), parent, 0, top)
    w.focus.auraweavePlayerEffects = add

    local listTop, half = top + 90, math.floor((width - 16) / 2)
    U.Text(parent, "Shown", "controlLabel", 0, listTop, half)
    U.Text(parent, "Removed or ignored", "controlLabel", half + 16, listTop, half)
    local function Row(x, index)
        local row = {}
        local f = C.Frame(w.ctx, "Button", parent)
        U.Place(f, parent, x, listTop + 24 + (index - 1) * ROW, half, ROW - 4)
        f:RegisterForClicks("RightButtonUp")
        C.RowState(w.ctx, f)
        row.icon = C.Icon(w.ctx, f, 28, 134400)
        U.Place(row.icon, f, 6, 2, 28, 28)
        row.name = U.Text(f, "", "body", 42, 1, half - 152)
        row.name:SetWordWrap(false)
        row.note = U.Text(f, "", "caption", 42, 17, half - 152)
        local function Press() if row.act then row.act() end end
        row.button = U.Button(f, "", half - 100, 3, 100, Press, "secondary", 26)
        row.cross = U.Place(C.CloseButton(w.ctx, f, Press, 26), f, half - 32, 3, 26, 26)
        row.menu = C.ContextMenu(w.ctx, f, 220, function()
            return row.act and { { label = row.verb, action = row.act } } or {}
        end)
        f:SetScript("OnClick", function() row.menu:OpenMenu() end)
        row.frame = f
        return row
    end
    local shown, gone = {}, {}
    local none = U.Text(parent, "", "supporting", 0, listTop + 28, half)
    local noneGone = U.Text(parent, "Nothing removed.", "supporting", half + 16, listTop + 28, half)
    local function Fill(rows, x, list)
        for i = 1, ROWS do
            local entry = list[i]
            if entry then
                rows[i] = rows[i] or Row(x, i)
                local row, id = rows[i], entry.id
                row.icon:SetIcon(SpellIcon(id))
                row.name:SetText(SpellName(id)); row.note:SetText(entry.note)
                local cross = entry.what == "remove"   -- the close button takes off; the other choices are spelled out
                if not cross then row.button:SetLabel(entry.label) end
                row.button:SetShown(not cross); row.cross:SetShown(cross)
                row.button:SetEnabled(Config.CanEdit()); row.cross:SetEnabled(Config.CanEdit())
                row.verb, row.act = entry.verb, function() Do(id, entry.what, entry.done) end
                row.frame:Show()
            elseif rows[i] then rows[i].act = nil; rows[i].frame:Hide() end
        end
    end
    local function Paint()
        local left, right, listed = {}, {}, {}
        local function Taken(id)
            return { id = id, note = "Removed by you", label = "Bring back", verb = "Bring back", what = "restore",
                done = " follows your filters again." }
        end
        local function Kept(id, why)
            return { id = id, note = why, label = "Remove", verb = "Remove from player bar", what = "remove",
                done = " was removed from the player bar." }
        end
        for _, id in ipairs(Config.IdList(Config.Get("playerAddedSpells")) or {}) do
            listed[id] = true; left[#left + 1] = Kept(id, "Always shown")
        end
        for _, id in ipairs(Config.IdList(Config.Get("playerRemovedSpells")) or {}) do
            listed[id] = true; right[#right + 1] = Taken(id)
        end
        for _, id in ipairs(ActiveBuffs()) do
            if not listed[id] then
                local state = PlayerState(id)
                if state == "shown" then left[#left + 1] = Kept(id, "On you now")
                elseif state == "ignored" then
                    right[#right + 1] = { id = id, note = "On the ignore list", label = "Show", verb = "Always show",
                        what = "add", done = " is now always shown." }
                end
            end
        end
        Fill(shown, 0, left); Fill(gone, half + 16, right)
        none:SetText(#left == 0 and "No buffs on you right now." or "")
        noneGone:SetShown(#right == 0)
    end
    U.OnRefresh(parent, Paint)
    Paint()
    return listTop + 24 + ROWS * ROW
end

S.Register("auraweave", function(w)
    local Page = R.AuraweaveSettings
    local ids = {}
    for _, spell in ipairs(Page.spells) do ids[#ids + 1] = spell.id end
    U.CombatWorkspace(w, {
        previewTitle = "Aura bar sample", previewWidth = 380, preview = Preview,
        tabs = {
            { key = "overview", label = "Overview", build = Presets, groups = {
                { title = "Display", rows = { Page.master, Page.statusRow } },
                { title = "Style", rows = { "auraweaveScope", Page.restoreStyle },
                    description = "Presets and the design apply to all bars, or to one group." },
            } },
            { key = "appearance", label = "Design", canvas = S.CombatDesign("auraweave", w) },
            { key = "behavior", label = "Effects", build = HiddenSpells, ids = ids, groups = {
                { title = "Effects to show", rows = Page.sections.show },
                { title = "Filters and order", rows = Page.sections.filter },
                { title = "Reset", rows = { Page.restoreFilters } },
            } },
            { key = "player", label = "Player bar", build = PlayerEffects, groups = {
                { title = "Player bars", rows = Page.sections.player,
                    description = "A second set above your own unit frame, for effects on you. Style them under Design with \"Player bars\"." },
            } },
            { key = "spells", label = "Spell appearance", build = SpellColors },
            { key = "visibility", label = "Position", groups = {
                { title = "Placement", rows = Page.sections.place },
                { title = "Player bar placement", rows = Page.sections.playerPlace,
                    description = "The bars above your own unit frame." },
            } },
        },
    })
end)
