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
    if S.reviewPrivacy then return out end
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
    for _, id in ipairs(not S.reviewPrivacy and R.AuraweaveConfig.IdList(R.AuraweaveConfig.Get("playerAddedSpells")) or {}) do Add(id) end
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
        if data.permanent then
            A.SetPreviewValue(regions, 1)
            regions.time:SetText("")
            if E then E.Ending(regions, false) end
            return
        end
        local remaining = data.start - elapsed % data.start
        A.SetPreviewValue(regions,remaining / data.length)
        regions.time:SetText(Time(remaining, style.durationFormat))
        local warn = style.lowTimeColorEnabled and remaining <= style.warningSeconds
        local text = A.TextStyle(style, "time")
        if warn then regions.time:SetTextColor(R.AuraweaveMedia.Color(style.lowTimeColor))
        else regions.time:SetTextColor(text.r, text.g, text.b, text.a) end
        -- The same timer wrap cannot be both a refresh and a new application.
        local wrapped = row.last and remaining > row.last + .5
        if E then
            if wrapped and regions.usesPainted and regions.painted then regions.painted.window=nil end
            E.Ending(regions, remaining / data.length <= .3)
            if wrapped then E.Flash(regions) end
        end
        row.last = remaining
    end
    local function Still()
        local motion = R.SettingsWidgets and R.SettingsWidgets.Motion
        return motion and motion.Enabled and not motion.Enabled()
    end
    local motion, playing = R.Experience.Motion, true
    local function Tick(_, step)
        elapsed = elapsed + step
        for _, row in ipairs(live) do Animate(row) end
    end
    local function Pause(regions, paused)
        if regions.usesPainted then R.AuraweavePainted.Pause(regions, paused, paused)
        else
            local fx = E.Layers(regions)
            for _, groups in pairs(fx and fx.played or {}) do motion.PauseGroups(groups, paused) end
        end
    end
    local function Sync()
        if playing and frame:IsVisible() and #live > 0 then motion.Clock(frame, "sample", Tick)
        else motion.Cancel(frame, "sample") end
    end
    frame:HookScript("OnHide", function()
        Sync()
        for _, row in ipairs(live) do E.Stop(row.regions) end
    end)
    frame:HookScript("OnShow", function()
        Sync()
        for _, row in ipairs(live) do
            if not Still() then E.Play(row.regions); Pause(row.regions, not playing) end
        end
    end)
    function frame:Playback(parent, x, y)
        local bar
        local function Play(restart)
            playing = restart or not playing
            if restart then elapsed = 0 end
            for _, row in ipairs(live) do
                local regions = row.regions
                if restart then
                    row.last = nil
                    E.Stop(regions)
                    if regions.usesPainted and regions.painted then
                        regions.painted.phase, regions.painted.cell, regions.painted.fraction = 0, 0, nil
                    end
                    if not Still() then E.Play(regions); E.Flash(regions) end
                    Animate(row)
                end
                Pause(regions, not playing)
            end
            Sync()
            bar:Refresh()
        end
        bar = U.PreviewToolbar(parent, x, y, 68, {
            play = function() Play(false) end, replay = function() Play(true) end,
            playing = function() return playing end,
        })
        return Play
    end
    local function Draw(scene, as, resolvedWidth)
        local player = as == "player" or not as and R.AuraweaveSettings.scope == "player"
        local Look = player and Config.PlayerSnapshot or Config.Snapshot
        local styles = { harmful = Look("harmful"), helpful = Look("helpful") }
        local prefix = player and "player" or ""
        local matched = Config.Get(player and "playerMatchWidth" or "matchWidth")
        local width = resolvedWidth or matched and 240 or Config.Get(player and "playerWidth" or "width")
        local wanted = {}
        -- The sample leads with the player's own colored spells, so their colors show without a fight.
        local function Samples(polarity)
            local out, media = {}, R.AuraweaveMedia
            for _, entry in ipairs(not S.reviewPrivacy and media and media.CustomSpells and media.CustomSpells(polarity) or {}) do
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
            if asked or (scene == "mixed" or scene == "expiring") and (not as or Config.Get(key)) then
                local samples = player and polarity == "helpful" and PlayerSamples(Samples(polarity)) or Samples(polarity)
                if as then
                    local timed = Config.Get(player and "playerTimedOnly" or "timedOnly")
                    local max = Config.Get(player and "playerMaxDuration" or "maxDuration")
                    if not Config.Get(player and "playerOnlyMine" or "onlyMine") then
                        samples[#samples + 1] = polarity == "helpful"
                            and { "Rejuvenation", "Spell_Nature_Rejuvenation", 12, 7, 1, 774 }
                            or { "Corruption", "Spell_Shadow_AbominationExplosion", 18, 8, 1, 172 }
                    end
                    if not timed and polarity == "helpful" then
                        samples[#samples + 1] = { "Inner Fire", "Spell_Holy_InnerFire", 1, math.huge, 1, 588, permanent = true }
                    end
                    local hidden = Config.SpellMap(Config.Get(polarity .. "HiddenSpells")) or {}
                    local ignored = R.AuraweaveIgnores.Hidden(polarity) or {}
                    for i = #samples, 1, -1 do
                        local id = samples[i][6]
                        local added = player and polarity == "helpful" and PlayerState(id) == "added"
                        if not added and (player and polarity == "helpful" and PlayerState(id) == "removed" or timed and samples[i][3] > max or
                            not (player and polarity == "harmful") and (hidden[id] or ignored[id])) then
                            table.remove(samples, i)
                        end
                    end
                    local order, reverse = Config.Get("sort"), Config.Get("descending")
                    if order ~= "index" then
                        local index = order == "name" and 1 or 4
                        table.sort(samples, function(a, b) return a[index] < b[index] end)
                    end
                    if reverse then
                        for i = 1, math.floor(#samples / 2) do
                            local j = #samples + 1 - i
                            samples[i], samples[j] = samples[j], samples[i]
                        end
                    end
                end
                for i = 1, math.min(#samples, Config.Get(key .. "Limit")) do
                    local s = samples[i]
                    wanted[#wanted + 1] = { polarity = polarity, name = s[1], icon = type(s[2]) == "number" and C_Spell.GetSpellTexture(s[2]) or Icon(s[2]), length = s[3], permanent = s.permanent,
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
                if Still() or not frame:IsVisible() then E.Stop(regions)
                else
                    E.Play(regions)
                    if landed then E.Flash(regions) end
                end
            end
            Animate(row)
            if not playing then Pause(regions, true) end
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
        Sync()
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
    auraweaveHarmfulColor = true, auraweaveBrightness = true, auraweaveFillOpacity = true, auraweaveFillEffectOpacity = true, auraweaveTrack = true }
local function Tool(id, object)
    if id == "auraweaveBoundaryStyle" then return false end -- Keep both material choices together in Bar fill.
    if id:find("Font") or id:find("Style$") and not id:find("BorderMaterial") or id == "auraweaveLowTimeColor" then return "text" end
    if object == "border" or id:find("IconBorder") then return "border" end
    if FILL[id] or id:find("Background") or id:find("FillBack") then return "fill" end
    if LAYOUT[id] then return "layout" end
    return false
end
-- Comparable compositions use one spell, fraction and size. Applying a presentation
-- leaves explicit tuning and per-spell overrides alone.
local function Presets(parent, width, w)
    local Page, Config, A = R.AuraweaveSettings, R.AuraweaveConfig, R.AuraweaveAppearance
    local each = math.floor((width - 16) / 3)
    local descriptions = {
        restrained = "Still paint and quieter effects.",
        living = "Flowing ink with subtle accents.",
        ascendant = "Layered light and dissipation.",
    }
    for i, choice in ipairs(Config.CHOICES.presentation) do
        local id, name = choice[1], choice[2]
        local tile = U.Card(parent, (i - 1) * (each + 8), 0, each, 68, function()
            local scope = Page.scope
            if not Config.CanEdit() then return end
            U.Confirm(w, "Apply " .. name .. " to " .. (scope == "all" and "the shared style" or scope .. " bars")
                .. "? Custom tuning and spell overrides stay in place.", function()
                if S.reviewPrivacy or not Config.CanEdit() or scope ~= Page.scope then return end
                Config.Set("presentation", id, scope)
                S.Refresh()
            end)
        end, function() return Config.Get("presentation", Page.scope) == id end)
        U.Text(tile, name, "controlLabel", 13, 9, 110)
        U.Text(tile, descriptions[id], "caption", 118, 10, each - 152):SetWordWrap(false)
        local host = U.Place(CreateFrame("Frame", nil, tile), tile, 14, 35, each - 28, 20)
        local regions
        U.OnRefresh(parent, function()
            if not parent:IsVisible() then return end
            local style = Page.scope == "player" and Config.PlayerSnapshot("helpful") or Config.Snapshot(Page.scope)
            for key, value in pairs(Config.PRESENTATIONS[id]) do style[key] = value end
            style.preset, style.fillTexture, style.height, style.opacity = "living", "auto", 20, 100
            style.reducedMotion = true
            regions = regions or A.Create(host, each - 28, style, "helpful", "preview")
            A.Apply(regions, each - 28, style, "helpful")
            local spell = SAMPLES.helpful[1]
            regions.bar:SetMinMaxValues(0, 1); A.SetPreviewValue(regions, .7)
            regions.icon:SetTexture(Icon(spell[2])); regions.name:SetText(spell[1])
            regions.time:SetText("10.5s"); regions.stacks:SetText("")
            tile:SetEnabled(not S.reviewPrivacy and Config.CanEdit())
        end)
    end
end

function S.CombatBuilders.auraweave(outer, height, w)
    local Page, Config = R.AuraweaveSettings, R.AuraweaveConfig
    local function Scene(scope) return scope == "all" and "mixed" or scope == "player" and "helpful" or scope end
    local scene = Scene(Page.scope)
    Presets(outer, outer.width, w)
    local pane = U.Place(C.Frame(w.ctx, "Frame", outer), outer, 0, 76, outer.width, height - 28)
    pane.ctx, pane.width, pane.page, pane.review = outer.ctx, outer.width, outer.page, outer.review
    pane.focus, pane.refreshers, pane.allowInactiveConfig = outer.focus, outer.refreshers, outer.allowInactiveConfig
    local picker = C.Dropdown(pane.ctx, pane, 182, { { value = "all", label = "Shared style" },
        { value = "helpful", label = "Helpful only" }, { value = "harmful", label = "Harmful only" },
        { value = "player", label = "Player bars" } }, Page.scope, Page.SetScope)
    U.Place(picker, pane, 276, 4)
    local inheritance = U.Text(pane, "", "caption", 469, 11, pane.width - 789)
    U.OnRefresh(pane, function()
        local count = 0
        for key in pairs(Config.SCOPED) do if Config.HasOverride(key, Page.scope) then count = count + 1 end end
        local source = Page.scope == "player" and "helpful / harmful" or "shared"
        inheritance:SetText(Page.scope == "all" and "Default for all groups" or
            (count == 0 and "Inherits " .. source or count .. " overrides · inherits " .. source))
    end)
    Page.OnScope = function(scope)
        scene = Scene(scope)
        picker:SetValue(scope)
    end
    local function Action(id, x, width)
        return U.Field(pane, id, x, 2, width, { label = "", labelWidth = 1, controlWidth = width })
    end
    local tuning = Action(Page.inheritPresentation, pane.width - 312, 168)
    local reset = Action(Page.restoreStyle, pane.width - 136, 136)
    local items = {
        { "icon", NAMES.icon, Icon("Spell_Holy_Renew") }, { "name", NAMES.name, Icon("INV_Scroll_03") },
        { "duration", NAMES.duration, Icon("INV_Misc_PocketWatch_01") }, { "stacks", NAMES.stacks, Icon("INV_Misc_Herb_Felblossom") },
    }
    local function Show(id, on)
        if not S.reviewPrivacy and Config.CanEdit() then K.rowsById[Page.Id(id)]:GetSetting():SetValue(on) end
    end
    S.VisualEditor(pane, {
        page = "auraweave", name = "Aura bars", whole = "All bars", height = height - 116, single = true,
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
                    if not S.reviewPrivacy and Config.CanEdit() then Config.PlayerEffect(part.spell, "remove"); S.Refresh() end
                end } }
        end,
        partNote = "These settings apply to every bar in the chosen style.",
        -- a change of style view starts a new undo history, so an undo never lands in another group
        values = { auraweaveScopeView = { GetValue = function() return Page.scope end, SetValue = function() end } },
        scenarios = { noPlay = true, list = SCENES, get = function() return scene end, set = function(key) scene = key end },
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
            w.review.auraPlayback = sample:Playback(pane, 198, 4)
            return {
                scale = function() return Config.Get(Page.scope == "player" and "playerScale" or "scale") / 100 end,
                update = function() return Draw(scene) end,
            }
        end,
    })
    outer.canvasRows = {}
    for id, object in pairs(pane.canvasRows) do outer.canvasRows[id] = object end
    local header = { auraweaveScope = picker, [Page.inheritPresentation] = tuning, [Page.restoreStyle] = reset }
    for id, control in pairs(header) do outer.canvasRows[id], outer.focus[id] = "whole", control end
    outer.selectRow = function(id)
        if header[id] then return true end
        if Page.tuningRows[id] then Page.revealTuning() end
        return pane.selectRow(id)
    end
    outer.setScene = function(key) scene = key end
    outer.VisualReviewDetails = pane.VisualReviewDetails
end

local function Preview(parent, width, height, w)
    local note = U.Text(parent, "", "caption", 0, 6, width - 78)
    local stage = U.Panel(parent, 0, 44, width, math.min(314, height - 148), "worked_iron")
    stage:SetClipsChildren(true)
    local landmark = U.Panel(stage, 0, 0, 240, 42, "worked_iron")
    local label = U.Text(landmark, "", "controlLabel", 0, 12, 240)
    label:SetJustifyH("CENTER")
    local summary = U.Text(parent, "", "supporting", 0, stage:GetHeight() + 62, width)
    local holder = CreateFrame("Frame", nil, stage)
    local sample, Draw = Sample(holder)
    sample:SetPoint("CENTER")
    sample:Playback(parent, width - 68, 0)
    local hits = {}
    local function Hit(i)
        local hit = CreateFrame("Button", nil, holder)
        hit:SetFrameLevel(holder:GetFrameLevel() + 20)
        hit:RegisterForClicks("RightButtonUp")
        hit.menu = C.ContextMenu(w.ctx, hit, 240, function()
            local id = hit.spell
            if not id then return {} end
            return { { label = "Remove " .. SpellName(id) .. " from your player bar", destructive = true, action = function()
                if not S.reviewPrivacy and R.AuraweaveConfig.CanEdit() then R.AuraweaveConfig.PlayerEffect(id, "remove"); S.Refresh() end
            end } }
        end)
        hit:SetScript("OnClick", function() hit.menu:OpenMenu() end)
        hits[i] = hit
        return hit
    end
    U.OnRefresh(parent, function()
        if not parent:IsVisible() then return end
        local Config = R.AuraweaveConfig
        local mine, placement = w.auraGroup == "player", w.combatActiveTab == "visibility"
        local group = mine and "Player" or "Target"
        local function Get(key) return Config.Get(mine and "player" .. key:gsub("^%l", string.upper) or key) end
        local position = mine and R.AuraweavePlayerPosition or R.AuraweavePosition
        local anchor = placement and position.Resolve()
        local wide, tall, parts = Draw("mixed", mine and "player" or "target", anchor and anchor.width)
        local scale = Get("scale") / 100
        local active = Get("helpful") or Get("harmful")
        local h = stage:GetHeight()
        note:SetText(group .. " bars · simulated" .. (mine and not Config.Get("playerEnabled") and " · off" or ""))
        holder:ClearAllPoints()
        landmark:SetShown(placement)
        if placement then
            local x, y, up = Get("x"), Get("y"), Get("grow") == "up"
            local name = ({ ellesmere = "EllesmereUI", blizzard = "Blizzard", manual = "Screen center" })[anchor.label]
            local unit = anchor.manual and name or name .. " · " .. group
            local fit = math.min(1, (width - 24) / (math.max(240, wide * scale) + 2 * math.abs(x) * scale),
                (h - 36) / (42 + (tall + math.abs(y)) * scale))
            landmark:ClearAllPoints()
            landmark:SetScale(fit)
            landmark:SetPoint("CENTER", stage, "CENTER", 0, ((up and -tall or tall) - y) * scale / 2)
            label:SetText(unit)
            holder:SetScale(scale * fit)
            holder:SetPoint(up and "BOTTOM" or "TOP", landmark, anchor.manual and "CENTER" or up and "TOP" or "BOTTOM", x, y)
            summary:SetText(unit .. "  ·  " .. math.floor(wide) .. " px  ·  " .. Get("scale") .. "% scale"
                .. (anchor.fallback and "\nThe requested frame or width is unavailable. Using a fallback." or "")
                .. "\nIllustrative frame. Use Unlock & Layout for exact placement.")
        else
            holder:SetScale(math.min(scale, (width - 28) / wide, (h - 28) / tall))
            holder:SetPoint("CENTER")
            summary:SetText(not active and "Enable helpful or harmful effects to see a sample." or
                #parts == 0 and "No sample spells match these filters." or
                (mine and "Right-click a helpful sample to remove it from your player bars." or
                "Simulated spells show your current style and group limits. Live effects depend on your filters."))
        end
        holder:SetSize(wide, tall)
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
    end)
    w.OnPreviewTabChanged = function() w:Refresh() end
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
                    if not S.reviewPrivacy and Config.CanEdit() then Ignores.SetShown(key, value); S.Refresh() end
                end, { on = "Shown on the bars", off = "Hidden from the bars", text = group[3] })
                U.Place(switch, parent, x + cell - E.SWITCH_W, row + 1)
                local function Paint()
                    switch:SetValue(Ignores.IsShown(key))
                    switch:SetEnabled(not S.reviewPrivacy and Config.CanEdit())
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
    local note = U.Text(parent, "Enter up to 12 IDs per list, separated by commas. Press Enter to save. Some enemy buffs and friendly debuffs cannot be identified.",
        "caption", 0, 30, width)
    local top = 30 + math.max(30, note:GetStringHeight()) + 10
    for i, entry in ipairs(Page.spells) do
        local y = top + (i - 1) * 62
        U.Text(parent, entry.label, "controlLabel", 0, y, width)
        local box, generation
        box = C.Input(w.ctx, parent, width, "", function() end)
        box:SetMaxLetters(100)
        U.Place(box, parent, 0, y + 22)
        w.focus[entry.id] = box
        local function Paint()
            local v = S.reviewPrivacy and "none" or Config.Get(entry.key)
            if generation ~= R.Profiles.Generation() then box:ClearFocus(); generation = R.Profiles.Generation() end
            if not box:HasFocus() then box:SetText(v == "none" and "" or v) end
            box:SetEnabled(not S.reviewPrivacy and Config.CanEdit())
        end
        box:SetScript("OnEnterPressed", function()
            if not S.reviewPrivacy and Config.CanEdit() and generation == R.Profiles.Generation() and not Config.Set(entry.key, box:GetText() or "") then
                R.Print("Use unique spell IDs separated by commas, 12 at most.")
            end
            box:ClearFocus(); Paint(); S.Refresh()
        end)
        box:SetScript("OnEscapePressed", function() box:ClearFocus(); Paint() end)
        U.OnRefresh(parent, Paint)
        Paint()
    end
    return DefaultIgnores(parent, width, w, top + #Page.spells * 62 + 8)
end

-- Only the selected preview moves. Thumbnails share the production painter and stay still.
local function SpellSample(parent, x, y, width, height, animated)
    local A, E = R.AuraweaveAppearance, R.AuraweaveEffects
    local host = U.Place(CreateFrame("Frame", nil, parent), parent, x, y, width, height)
    local regions
    host:HookScript("OnHide", function() if regions and animated then E.Stop(regions) end end)
    return function(entry, material)
        local id = entry.ids[1]
        local polarity = entry.kind == "d" and "harmful" or "helpful"
        local style = R.AuraweaveMedia.CustomStyle(R.AuraweaveConfig.Snapshot(polarity),
            material and { theme = material, color = entry.color } or entry)
        style.height, style.stacks = height, false
        if not animated then style.name, style.duration, style.icon, style.reducedMotion = false, false, false, true end
        regions = regions or A.Create(host, width, style, polarity, "preview")
        A.Apply(regions, width, style, polarity)
        regions.icon:SetTexture(SpellIcon(id)); regions.name:SetText(SpellName(id))
        regions.time:SetText("8.4s"); regions.stacks:SetText("")
        regions.bar:SetMinMaxValues(0, 1); A.SetPreviewValue(regions, animated and .72 or .88)
        if animated and host:IsVisible() then E.Play(regions) end
    end
end

local function SpellColors(parent, width, w)
    local Config, Media = R.AuraweaveConfig, R.AuraweaveMedia
    local left = math.min(358, math.floor(width * .35))
    local right = width - left - 26
    local selected, generation, selector, Paint, search
    local function List()
        if S.reviewPrivacy then
            return {
                { ids = { 139 }, kind = "h", theme = "paintedholy", color = "FFFFCA81", tinted = true },
                { ids = { 589 }, kind = "d", theme = "paintedshadow", color = "FFFFFFFF" },
            }
        end
        return Config.CustomList(Config.Get("customSpells")) or {}
    end
    local function Editable() return not S.reviewPrivacy and Config.CanEdit() end
    local said = U.Text(parent, "", "caption", 0, 62, left)
    local function Add(entity)
        if not Editable() or not entity then return end
        local list = List()
        for _, entry in ipairs(list) do
            for _, id in ipairs(entry.ids) do
                if id == entity.id then
                    selected = entry.ids[1]
                    said:SetText("Already customized. Selected its existing rule.")
                    search:SetText(""); S.Refresh()
                    return
                end
            end
        end
        if #list >= Config.CUSTOM_LIMIT then said:SetText("All eight slots are in use. Remove a rule first."); return end
        local harmful = C_Spell and C_Spell.IsSpellHarmful and C_Spell.IsSpellHarmful(entity.id)
        local helpful = C_Spell and C_Spell.IsSpellHelpful and C_Spell.IsSpellHelpful(entity.id)
        local kind = harmful and not helpful and "d" or helpful and not harmful and "h" or "a"
        list[#list + 1] = { ids = { entity.id }, kind = kind, theme = "custom", color = "FF3FB8FF" }
        if Config.SetCustomList(list) then
            selected = entity.id
            search:SetText("")
            said:SetText("Added " .. SpellName(selected) .. ". Choose a material or color.")
            S.Refresh()
        else said:SetText("That spell could not be added.") end
    end
    selector = U.Place(C.EntitySelector(parent, { ctx = w.ctx, kinds = { "spell" }, width = left,
        prompt = "Drag or choose a spell", onSelect = function(entity) Add(entity); selector:SetValue(nil) end }), parent, 0, 0)
    w.focus[R.AuraweaveSettings.customAppearance] = selector
    search = U.Place(C.Input(w.ctx, parent, left, "", function() if Paint then Paint() end end), parent, 0, 100)
    U.Hint(search, "Filter by spell name or ID")
    local empty = U.Text(parent, "", "supporting", 0, 152, left)
    local detail = U.Place(C.Frame(w.ctx, "Frame", parent), parent, left + 26, 0, right, 480)
    local intro = U.Text(parent, "Choose a spell to give it a material or color. Other spells keep their automatic appearance.",
        "supporting", left + 26, 24, right)
    local function Change(field, value)
        if not Editable() or generation ~= R.Profiles.Generation() then return end
        local list = List()
        for i, entry in ipairs(list) do
            if entry.ids[1] == selected then
                if field == "remove" then table.remove(list, i); selected = nil
                elseif field == "color" then
                    entry.color = value
                    if Config.CanTint(entry.theme) then entry.tinted = true else entry.theme = "custom" end
                elseif field == "theme" then
                    entry.theme = value
                    if not Config.CanTint(value) then entry.tinted = nil end
                else entry.tinted = nil end
                if Config.SetCustomList(list) then said:SetText(""); S.Refresh() end
                return
            end
        end
    end
    local materialPicker={onlyEntries=true,default="custom",entries=function()
        local entries={}
        for _,choice in ipairs(Config.CUSTOM_THEMES) do
            local id,label=choice[1],choice[2]
            local paint=Config.PAINTED[id]
            local path
            if paint then path=R.LivingInterface.PaintedPath("auraweave/" .. paint .. "/body")
            elseif Media.FILLS[id] then path=Media.MEDIA .. Media.FILLS[id]
            elseif R.LivingInterface.AURAS[id] then path=R.LivingInterface.Path("underlay/fill_"..R.LivingInterface.AURAS[id].fill) end
            entries[#entries+1]={id=id,name=label,path=path}
        end
        return entries
    end}

    local title = U.Text(detail, "", "heading", 0, 6, right - 180)
    title:SetWordWrap(false)
    local description = U.Text(detail, "", "caption", 0, 37, right)
    local remove = U.Button(detail, "Restore automatic", right - 174, 0, 174, function()
        local id = selected
        U.Confirm(w, "Remove the custom appearance for " .. SpellName(id) .. " and return to automatic styling?",
            function() if selected == id then Change("remove") end end, { accept = "Remove" })
    end)
    local stage = U.Panel(detail, 0, 66, right, 88, "worked_iron")
    local size = math.min(376, right - 32)
    local preview = SpellSample(stage, (right - size) / 2, 30, size, 28, true)
    U.Section(detail, "Painted materials", 0, 174, right)
    local tiles, labels = {}, {}
    local cell = math.floor((right - 24) / 4)
    local current
    for _, choice in ipairs(Config.CUSTOM_THEMES) do
        local key, name = choice[1], choice[2]
        labels[key] = name
        if Config.PAINTED[key] then
            local i = #tiles
            local tile = U.Card(detail, i % 4 * (cell + 8), 208 + math.floor(i / 4) * 74, cell, 66,
                function() Change("theme", key) end, function() return current == key end)
            U.Text(tile, name:gsub("^Painted ", ""), "controlLabel", 12, 9, cell - 35)
            tiles[i + 1] = { frame = tile, sample = SpellSample(tile, 12, 36, cell - 24, 16), key = key }
        end
    end
    U.Text(detail, "All materials and inks", "controlLabel", 0, 371, right * .41)
    local tintLabel = U.Text(detail, "Tint", "controlLabel", right * .43, 371, 160)
    local theme = U.Place(C.MediaSelector(w.ctx, detail, right * .41, "texture", "custom",
        function(value) Change("theme", value) end, materialPicker), detail, 0, 396)
    local color = U.Place(C.ColorPicker(w.ctx, detail, math.max(142, right * .26), {
        value = { 1, 1, 1, 1 }, alpha = false, commit = function(r, g, b)
            Change("color", ("FF%02X%02X%02X"):format(r * 255 + .5, g * 255 + .5, b * 255 + .5))
        end }), detail, right * .43, 396)
    local reset = U.Button(detail, "Reset tint", right - 120, 396, 120, function() Change("reset") end)
    local help = U.Text(detail, "", "caption", 0, 443, right)
    local rows = {}
    local function Row(i)
        local row = {}
        row.frame = U.Card(parent, 0, 142 + (i - 1) * 63, left, 59, function()
            selected = row.id; said:SetText(""); S.Refresh()
        end, function() return selected == row.id end)
        row.icon = U.Place(C.Icon(w.ctx, row.frame, 32, 134400), row.frame, 10, 13, 32, 32)
        row.name = U.Text(row.frame, "", "controlLabel", 50, 9, left - 84)
        row.name:SetWordWrap(false)
        row.summary = U.Text(row.frame, "", "caption", 50, 32, left - 174)
        row.summary:SetWordWrap(false)
        row.sample = SpellSample(row.frame, left - 118, 33, 100, 14)
        rows[i] = row
        return row
    end
    Paint = function()
        if not parent:IsVisible() then return end
        if generation ~= R.Profiles.Generation() or parent.reviewing ~= S.reviewPrivacy then
            parent.reviewing = S.reviewPrivacy
            generation, selected = R.Profiles.Generation(), nil
            said:SetText("")
            if search:GetText() ~= "" then search:SetText("") end
        end
        local list, query, visible, chosen = List(), search:GetText():lower(), 0, nil
        for _, entry in ipairs(list) do
            local id = entry.ids[1]
            if id == selected then chosen = entry end
            if SpellName(id):lower():find(query, 1, true) or table.concat(entry.ids, " "):find(query, 1, true) then
                visible = visible + 1
                local row = rows[visible] or Row(visible)
                row.id = id
                row.name:SetText(SpellName(id)); row.icon:SetIcon(SpellIcon(id))
                row.summary:SetText(labels[entry.theme] .. (entry.tinted and " · tinted" or ""))
                row.frame:Show(); row.sample(entry)
            end
        end
        for i = visible + 1, #rows do rows[i].frame:Hide() end
        parent:SetHeight(math.max(480, 142 + visible * 63))
        empty:SetText(visible > 0 and "" or #list == 0 and "No custom spells yet." or "No matches.")
        chosen = chosen or list[1]
        detail:SetShown(chosen ~= nil); intro:SetShown(not chosen)
        if not chosen then selected, current = nil, nil; return end
        selected, current = chosen.ids[1], chosen.theme
        for i = 1, visible do rows[i].frame:SetSelected(rows[i].id == selected) end
        title:SetText(SpellName(selected))
        local scope = ({ h = "Helpful", d = "Harmful", a = "Both kinds" })[chosen.kind]
        if S.reviewPrivacy then scope = "Simulated · " .. scope end
        local ranks = #chosen.ids > 1 and (" +" .. (#chosen.ids - 1) .. " ranks") or ""
        description:SetText(scope .. " · Spell ID " .. selected .. ranks .. " · Target and player bars")
        preview(chosen)
        for _, tile in ipairs(tiles) do
            tile.frame:SetSelected(current == tile.key)
            tile.frame:SetEnabled(Editable()); tile.sample(chosen, tile.key)
        end
        theme:SetValue(current)
        local pilot = R.LivingInterface.AURAS[current]
        local default = pilot and pilot.color or Config.PAINTED[current] and "FFFFFFFF"
        local r, g, b = Media.Color(default and not chosen.tinted and default or chosen.color)
        color:SetValue(r, g, b, 1)
        reset:SetShown(Config.CanTint(current) and chosen.tinted == true)
        for _, control in ipairs({ theme, color, reset, remove }) do control:SetEnabled(Editable()) end
        tintLabel:SetText(Config.CanTint(current) and "Material tint" or "Custom color")
        help:SetText(Config.CanTint(current) and "Tint keeps the painted detail. Reset tint restores the original colors."
            or current == "custom" and "This color applies only to the selected spell rule."
            or "Picking a color replaces this ink with My color.")
    end
    parent:HookScript("OnShow", Paint)
    U.OnRefresh(parent, Paint)
    return 480
end

-- The player bar's effects in one place: what it shows, what was taken off it, and adding one.
local function PlayerEffects(parent, width, w)
    local Config = R.AuraweaveConfig
    local ROWS, ROW = 9, 40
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
    w.focus[R.AuraweaveSettings.playerEffects] = add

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
    local page, Paint = 1, nil
    local function Fill(rows, x, list)
        for i = 1, ROWS do
            local entry = list[(page - 1) * ROWS + i]
            if entry then
                rows[i] = rows[i] or Row(x, i)
                local row, id = rows[i], entry.id
                row.icon:SetIcon(SpellIcon(id))
                row.name:SetText(SpellName(id)); row.note:SetText(entry.note)
                local cross = entry.what == "remove"   -- the close button takes off; the other choices are spelled out
                if not cross then row.button:SetLabel(entry.label) end
                row.button:SetShown(not cross); row.cross:SetShown(cross)
                row.button:SetEnabled(not S.reviewPrivacy and Config.CanEdit()); row.cross:SetEnabled(not S.reviewPrivacy and Config.CanEdit())
                row.verb, row.act = entry.verb, function() Do(id, entry.what, entry.done) end
                row.frame:Show()
            elseif rows[i] then rows[i].act = nil; rows[i].frame:Hide() end
        end
    end
    local nav = listTop + 28 + ROWS * ROW
    local prev = U.Button(parent, "Previous", 0, nav, 110, function() page = page - 1; Paint() end)
    local nextPage = U.Button(parent, "Next", width - 110, nav, 110, function() page = page + 1; Paint() end)
    local number = U.Text(parent, "", "caption", 120, nav + 8, width - 240)
    number:SetJustifyH("CENTER")
    Paint = function()
        if not parent:IsVisible() then return end
        local left, right, listed = {}, {}, {}
        local function Taken(id)
            return { id = id, note = "Removed by you", label = "Bring back", verb = "Bring back", what = "restore",
                done = " follows your filters again." }
        end
        local function Kept(id, why)
            return { id = id, note = why, label = "Remove", verb = "Remove from player bar", what = "remove",
                done = " was removed from the player bar." }
        end
        for _, id in ipairs(not S.reviewPrivacy and Config.IdList(Config.Get("playerAddedSpells")) or {}) do
            listed[id] = true; left[#left + 1] = Kept(id, "Always shown")
        end
        for _, id in ipairs(not S.reviewPrivacy and Config.IdList(Config.Get("playerRemovedSpells")) or {}) do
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
        local pages = math.max(1, math.ceil(math.max(#left, #right) / ROWS))
        page = math.max(1, math.min(page, pages))
        prev:SetShown(pages > 1); nextPage:SetShown(pages > 1)
        prev:SetEnabled(page > 1); nextPage:SetEnabled(page < pages)
        number:SetText(pages > 1 and ("Page " .. page .. " of " .. pages) or "")
        Fill(shown, 0, left); Fill(gone, half + 16, right)
        none:SetText(#left == 0 and "No buffs on you right now." or "")
        noneGone:SetShown(#right == 0)
    end
    parent:HookScript("OnShow", Paint)
    U.OnRefresh(parent, Paint)
    Paint()
    return nav + 38
end

local function Spells(parent, width, w)
    local Page = R.AuraweaveSettings
    local function View(fn, x, size)
        local f = U.Place(C.Frame(w.ctx, "Frame", parent), parent, x, 50, size, 1)
        f:Hide()
        f:SetHeight(fn(f, size, w))
        return f
    end
    local half = math.floor((width - 26) / 2)
    local custom = View(SpellColors, 0, width)
    local rules = View(HiddenSpells, 0, half)
    local player = View(PlayerEffects, half + 26, half)
    custom:HookScript("OnSizeChanged", function() if custom:IsShown() then parent:SetHeight(50 + custom:GetHeight()) end end)
    local strip
    local function Show(key)
        local show = key == "rules"
        strip:SetValue(key)
        custom:SetShown(not show); rules:SetShown(show); player:SetShown(show)
        parent:SetHeight(50 + (show and math.max(rules:GetHeight(), player:GetHeight()) or custom:GetHeight()))
    end
    strip = U.Place(C.Segmented(w.ctx, parent, 410, {
        { value = "custom", label = "Custom appearance" }, { value = "rules", label = "Visibility rules" },
    }, "custom", Show), parent, 0, 0)
    local function Rules() Show("rules") end
    w.auraRoutes[Page.playerEffects] = Rules
    for _, spell in ipairs(Page.spells) do w.auraRoutes[spell.id] = Rules end
    w.auraRoutes[Page.customAppearance] = function() Show("custom") end
    w.review.auraRules = function() w:SelectCombatTab("spells"); Rules(); return true end
    w.review.auraCustom = function() w:SelectCombatTab("spells"); Show("custom"); return true end
    Show("custom")
end

-- Task selection is transient. Both views share ordering, never each other's filters.
local function Groups(parent, width, w, placement)
    local Page, Config = R.AuraweaveSettings, R.AuraweaveConfig
    local half = math.floor((width - 20) / 2)
    local panes, summaries = {}, {}
    for i, key in ipairs({ "target", "player" }) do
        local mine = key == "player"
        local function Select() w.auraGroup = key; w:Refresh() end
        local tile = U.Card(parent, (i - 1) * (half + 20), 0, half, 64, Select,
            function() return w.auraGroup == key end)
        U.Text(tile, mine and "Player bars" or "Target bars", "controlLabel", 14, 10, half - 48)
        summaries[key] = U.Text(tile, "", "caption", 14, 34, half - 26)
        local pane = U.Place(C.Frame(w.ctx, "Frame", parent), parent, 0, 78, width, 1)
        panes[key] = pane
        local function Field(id, x, y, span, label, cw)
            w.auraRoutes[id] = Select
            return U.Field(pane, id, x, y, span, { label = label, controlWidth = cw })
        end
        local function Id(name) return Page.Id(mine and "player" .. name:gsub("^%l", string.upper) or name) end
        if placement then
            local ids = mine and Page.sections.playerPlace or Page.sections.place
            U.Section(pane, "Anchor and size", 0, 0, width)
            Field(Id("anchor"), 0, 32, width, "Attach to")
            Field(Id("matchWidth"), 0, 74, width, "Match unit frame width")
            Field(Id("width"), 0, 116, width, "Custom width (px)")
            Field(Id("scale"), 0, 158, width, "Scale (%)")
            U.Section(pane, "Growth and offset", 0, 208, width)
            Field(Id("grow"), 0, 240, width, "Grow bars")
            Field(Id("x"), 0, 282, width, "Horizontal offset")
            Field(Id("y"), 0, 324, width, "Vertical offset")
            if not mine then Field(ids[8], 0, 368, width) end
            Field(ids[#ids - 1], 0, 414, half, "", half)
            Field(ids[#ids], half + 20, 414, half, "", half)
            pane:SetHeight(460)
        else
            if mine then Field(Id("enabled"), 0, 0, width, "Enable player bars")
            else U.Text(pane, "The master switch controls both groups. Turn off both effects below to hide target bars.",
                "caption", 0, 5, width) end
            U.Section(pane, "Effects and limits", 0, 46, width)
            for j, name in ipairs({ "helpful", "harmful" }) do
                local y = 78 + (j - 1) * 42
                Field(Id(name), 0, y, half, j == 1 and "Helpful effects" or "Harmful effects")
                Field(Id(name .. "Limit"), half + 20, y, half, "Limit", math.min(214, half - 66))
            end
            U.Section(pane, "Filters", 0, 170, width)
            Field(Id("onlyMine"), 0, 202, half, "Only my effects")
            Field(Id("timedOnly"), half + 20, 202, half, "Only timed effects")
            U.Button(pane, "Edit visibility rules", 0, 250, 202, function() w.review.auraRules() end)
            U.Text(pane, mine and "Choose individual buffs. The game restricts debuffs on you."
                or "Manage hidden spells and long buffs.", "caption", 216, 255, width - 216)
            local advanced = U.Place(C.Frame(w.ctx, "Frame", pane), pane, 0, 336, width, 86)
            local disclosure
            local function Expand(open)
                advanced:SetShown(open)
                disclosure:SetExpanded(open)
                pane:SetHeight(open and 426 or 336)
                if w.auraTrackingLayout then w.auraTrackingLayout() end
            end
            disclosure = U.Place(C.Disclosure(w.ctx, pane, width, "Advanced filters and reset", false, Expand), pane, 0, 296)
            local reset = mine and Page.restorePlayer or Page.restoreFilters
            U.Field(advanced, Id("maxDuration"), 0, 0, width, { label = "Maximum duration (seconds)" })
            U.Field(advanced, reset, 0, 42, width, { label = mine and "Player filters, lists and position" or "Target filters, order and hidden rules" })
            local function Reveal() Expand(true); Select() end
            w.auraRoutes[Id("maxDuration")], w.auraRoutes[reset] = Reveal, Reveal
            Expand(false)
        end
    end
    local order
    if not placement then
        order = C.Frame(w.ctx, "Frame", parent)
        U.Section(order, "Order for both groups", 0, 0, width)
        U.Field(order, "auraweaveSort", 0, 34, half, { label = "Sort by", controlWidth = half - 82 })
        U.Field(order, "auraweaveDescending", half + 20, 34, half, { label = "Reverse order" })
    end
    local function Layout()
        for key, pane in pairs(panes) do
            local mine = key == "player"
            local helpful = Config.Get(mine and "playerHelpful" or "helpful")
            local harmful = Config.Get(mine and "playerHarmful" or "harmful")
            local state = helpful and harmful and "Helpful and harmful" or helpful and "Helpful only" or harmful and "Harmful only" or "No effects"
            summaries[key]:SetText((mine and not Config.Get("playerEnabled") and "Off · " or "") .. state)
            pane:SetShown(key == w.auraGroup)
        end
        local h = 78 + panes[w.auraGroup]:GetHeight()
        if order then U.Place(order, parent, 0, h + 8, width, 74) end
        parent:SetHeight(h + (order and 88 or 0))
    end
    if order then w.auraTrackingLayout = Layout end
    U.OnRefresh(parent, Layout)
    Layout()
end

S.Register("auraweave", function(w)
    local Page = R.AuraweaveSettings
    w.auraRoutes, w.auraGroup = {}, "target"
    local inset = math.min(440, w.width - 548)
    U.CombatWorkspace(w, {
        previewTitle = "Simulated preview", previewWidth = 380, preview = Preview, tabInset = inset,
        tabs = {
            { key = "overview", label = "Tracking", build = Groups },
            { key = "appearance", label = "Appearance", canvas = S.CombatDesign("auraweave", w) },
            { key = "spells", label = "Spells", full = true, build = Spells },
            { key = "visibility", label = "Placement", build = function(parent, width, workspace) Groups(parent, width, workspace, true) end },
        },
    })
    local allowInactive = w.allowInactiveConfig
    w.allowInactiveConfig = function(row)
        return R.AuraweaveConfig.CanEdit() and allowInactive(row)
    end
    local master = U.Field(w, Page.master, w.width - inset + 12, 0, 188, { label = "Enable Auraweave" })
    local status = U.Field(w, Page.statusRow, w.width - inset + 208, 0, inset - 208, {
        label = "", labelWidth = 1, controlWidth = inset - 208,
    })
    w.reached = { [Page.master] = master, [Page.statusRow] = status }
    C.Tooltip(w.ctx, status, { title = "Live bars", text = K.rowsById[Page.statusRow].detail })
    local selectTab = w.SelectCombatTab
    function w:SelectCombatTab(key)
        if key == "player" then self.auraGroup = "player"; key = "overview"; self:Refresh()
        elseif key == "behavior" or key == "tracking" then key = "overview"
        elseif key == "placement" then key = "visibility" end
        return selectTab(self, key)
    end
    w.review.combatTab = function(key) return w:SelectCombatTab(key) end
    w.review.auraGroup = function(pose)
        local tab, group = pose:match("^(%a+):(%a+)$")
        if group ~= "target" and group ~= "player" then return false end
        w.auraGroup = group
        w:Refresh()
        return w:SelectCombatTab(tab)
    end
    function w:OnPreviewSettingFocus(id)
        if self.auraRoutes[id] then self.auraRoutes[id]() end
    end
end)
