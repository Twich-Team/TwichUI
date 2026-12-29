-- Spellcraft in the Action Bars workspace. A sample is never an action button.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local ENLARGED, ACTUAL = "spellcraft.workshop.enlarged", "spellcraft.workshop.actual"
local FALLBACK_ICON = 135940
local REVIEW_SPELL = -2
local CHARGES, SAMPLE_SIZE, ACTUAL_SLOT = 3, 76, 2

local function Plain(value, kind)
    return not (issecretvalue and issecretvalue(value)) and type(value) == kind and value or nil
end

-- Browse the configured action slots, including the visible pages on our live bars.
-- Assigned spells remain editable if the player moves them off a bar.
local function EffectLabel(choice, recipes)
    if not choice then return "Inherited", "Uses the bar's feedback settings." end
    if choice.recipe == "none" then return "Disabled", "Spell imbuement is off for this action." end
    local recipe = recipes[choice.recipe]
    if not recipe then return "Unavailable", "The saved effect is unavailable on this client." end
    return recipe.name, "Explicitly assigned effect."
end

local function Catalog()
    local A, B, P = R.ActionBars, R.ActionButtons, R.SpellcraftConfig
    if S.reviewPrivacy then
        return {
            [-1] = { id = -1, name = "Holy sample", icon = 135940, onBar = true },
            [REVIEW_SPELL] = { id = REVIEW_SPELL, name = "Fire sample", icon = 135810, onBar = true,
                choice = { recipe = "fire", trigger = "ready" } },
            [-3] = { id = -3, name = "Frost sample", icon = 135846, onBar = true, choice = { recipe = "none" } },
            [-4] = { id = -4, name = "Nature sample", icon = 136097, onBar = true },
            [-5] = { id = -5, name = "Missing effect", icon = FALLBACK_ICON, onBar = true,
                choice = { recipe = "review-unavailable", trigger = "ready" } },
        }
    end
    local byID, slots = {}, {}
    local function Add(id, onBar)
        if not P.SpellID(id) then return end
        local row = byID[id]
        if not row then
            local icon = C_Spell and C_Spell.GetSpellTexture and Plain(C_Spell.GetSpellTexture(id), "number")
            local name = C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(id), "string")
            row = { id = id, name = name or ("Spell " .. id), icon = icon or FALLBACK_ICON }
            byID[id] = row
        end
        if onBar then row.onBar = true end
    end
    local function Read(slot)
        if not slot or slots[slot] then return end
        slots[slot] = true
        Add(B.DirectSpell(slot), true)
    end
    if B.live then
        B.Each(function(record) if not record.reads then Read(B.Slot(record)) end end)
    end
    for _, bar in ipairs(A.BARS) do
        if bar.page then
            local start = (bar.page - 1) * A.PER_BAR
            for i = 1, bar.count do Read(start + i) end
        end
    end
    for _, id in ipairs(P.Assigned()) do Add(id) end
    return byID
end

local function Choices(entries)
    local list = {}
    for i, entry in ipairs(entries) do list[i] = { value = entry[1], label = entry[2] } end
    return list
end

local TRIGGERS = Choices({ { "ready", "Own cooldown ends" }, { "charge", "Charge returns" }, { "proc", "Native proc begins" } })
local SCENES = Choices({ { "idle", "Resting" }, { "cooldown", "Own cooldown" }, { "charges", "Spell charges" }, { "proc", "Native proc" } })
local GROUNDS = Choices({ { "dark", "Dark" }, { "bright", "Bright" } })
local MATERIALS = Choices({ { "iron", "Dark Iron" }, { "brass", "Antique Brass" }, { "minimal", "Minimal Charcoal" }, { "none", "No trim" } })
local WEIGHTS = Choices({ { "slim", "Slim" }, { "medium", "Medium" }, { "broad", "Broad" } })
local EVENTS = { "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }

local function LivingPreview(parent, width, w, y, editable, selection)
    local D, A = R.BarGlowDraw, R.ActionBars
    local ctx = w.ctx
    local bar = A.SHARED
    local part = math.floor((width - 36) / 3)
    local choices = Choices(R.BarGlows.LOOKS)
    choices[#choices + 1] = { value = "none", label = "Off" }
    local motions = Choices({ { "moving", "Moving" }, { "breathing", "Breathing" }, { "still", "Static" } })
    U.Section(parent, "Living Highlights", 0, y, width)
    U.Text(parent, "Shared proc style", "controlLabel", 0, y + 36, part)
    local look = C.Dropdown(ctx, parent, part, choices, A.Get(bar, "proc"), function(value)
        if editable() then A.Set(bar, "proc", value); S.Refresh() end
    end)
    U.Place(look, parent, 0, y + 57)
    U.Text(parent, "Motion", "controlLabel", 0, y + 95, part)
    local motion = C.Dropdown(ctx, parent, part, motions, A.Get(bar, "procMotion"), function(value)
        if editable() then A.Set(bar, "procMotion", value); S.Refresh() end
    end)
    U.Place(motion, parent, 0, y + 116)

    local surface = U.Panel(parent, part + 18, y + 34, part, 153, "worked_iron")
    local comparison = C.HighlightComparison(ctx, surface, part)
    comparison:SetPoint("TOP", 0, -4)
    local status = U.Text(surface, "Resting", "supporting", 8, 126, part - 16)
    status:SetJustifyH("CENTER")

    local active, overlap = false, 0
    local function Paint(immediate)
        local cell = comparison:PremiumButton()
        if not cell then return end
        local values = A.Values(bar)
        local proc = active and R.ActionBarEffects.Style(values)
        if proc then D.Request("highlightPreviewProc", cell, proc)
        else D.Release("highlightPreviewProc", cell, immediate) end
        local shared = { opacity = 100, size = 100, speed = 100, motion = values.procMotion,
            color = values.procColor, thickness = 2 }
        if active and overlap >= 1 then
            shared.look = "living-fire"
            D.Request("highlightPreviewRule", cell, shared)
        else D.Release("highlightPreviewRule", cell, immediate) end
        if active and overlap == 2 then
            D.Request("highlightPreviewReminder", cell, { look = "living-signal", color = shared.color,
                opacity = 100, size = 100, speed = 100, motion = shared.motion, thickness = 2 })
        else D.Release("highlightPreviewReminder", cell, immediate) end
        status:SetText(not active and "Resting" or overlap == 2 and "Reminder"
            or overlap == 1 and "Action Bar Glow" or proc and "Proc active" or "Proc style off")
    end

    local start, stop, nextOwner
    local function Controls()
        start:SetEnabled(not active)
        stop:SetEnabled(active)
        nextOwner:SetEnabled(active)
    end
    local right = 2 * (part + 18)
    local half = math.floor((part - 8) / 2)
    start = U.Button(parent, "Start", right, y + 36, half, function()
        active, overlap = true, 0
        Paint(); Controls()
    end)
    stop = U.Button(parent, "End", right + half + 8, y + 36, half, function()
        active, overlap = false, 0
        Paint(); Controls()
    end)
    nextOwner = U.Button(parent, "Cycle overlapping glows", right, y + 72, part, function()
        overlap = (overlap + 1) % 3
        Paint()
    end)
    local test = C.HighlightTestButton(ctx, parent, part, function()
        return R.ActionBarEffects.Style(A.Values(bar)), { spell = selection() }
    end)
    U.Place(test, parent, right, y + 112)
    if R.Interact then R.Interact.Tip(test, "Test Highlight", "Temporarily light a real action button without changing your settings.") end
    Controls()

    parent:HookScript("OnHide", function()
        active, overlap = false, 0
        Paint(true); Controls()
    end)
    return function()
        local values = A.Values(bar)
        look:SetValue(values.proc); look:SetEnabled(editable())
        motion:SetValue(values.procMotion); motion:SetEnabled(editable())
        test:SetEnabled(not S.reviewPrivacy and not InCombatLockdown())
        comparison:Configure(values)
        Paint()
    end
end

function S.SpellcraftWorkshop(parent, width, w)
    local A, K, X = R.ActionBars, R.ActionBarLook, R.Experience
    local Light, Embers = R.ActionBarLight, R.ActionBarCharges
    local P, Imbuement, ctx = R.SpellcraftConfig, R.Spellcraft, w.ctx
    local columnSpace = width - 36
    local leftWidth, middleWidth = math.floor(columnSpace * .29), math.floor(columnSpace * .40)
    local middle, right = leftWidth + 18, leftWidth + middleWidth + 36
    local rightWidth = width - right
    local byID, selected, assigned = {}, nil, false
    local generation, reviewing, audition, previewReduced
    local scene, previewRecipe = "idle", Imbuement.Recipes[1] and Imbuement.Recipes[1].id
    local chargeCount = CHARGES
    local Refresh, Redraw, Select, Rebuild, Play, ChargeStep
    local function Assignment(id)
        if S.reviewPrivacy then return byID[id] and byID[id].choice end
        return P.Get(id)
    end
    local function Editable()
        return not S.reviewPrivacy and not InCombatLockdown() and R.Profiles.Available()
    end
    local function Stop()
        Imbuement.StopPreview(ENLARGED)
        Imbuement.StopPreview(ACTUAL)
    end
    local function Write(change, audition)
        if not Editable() then return end
        change()
        Stop()
        S.Refresh()
        if audition then Play() end
    end

    U.Section(parent, "Spells", 0, 0, leftWidth)
    U.Place(C.Segmented(ctx, parent, leftWidth, Choices({ { "bars", "On bars" }, { "assigned", "Assignments" } }), "bars", function(value)
        assigned = value == "assigned"
        Rebuild()
    end), parent, 0, 34)
    local tableView
    local search = C.Input(ctx, parent, leftWidth, "", function(value) if tableView then tableView:SetQuery(value) end end)
    U.Place(search, parent, 0, 74); U.Hint(search, "Search spells")
    tableView = C.Table(ctx, parent, {
        { key = "name", label = "Spell", icon = true, min = 148, fraction = 1 },
        { key = "status", label = "Imbuement", min = 112, fraction = 1 },
    }, 9, function(row) Select(row and row.id) end, { rowTooltip = function(row)
        return (row.name .. "\n" .. row.status .. "\n" .. row.assignmentNote
            .. (row.onBar and "" or " The spell is off the bars.")):gsub("|", "||")
    end })
    U.Place(tableView, parent, 0, 115, leftWidth)

    U.Section(parent, "Spellcraft preview", middle, 0, middleWidth)
    local previewName = U.Text(parent, "", "body", middle, 33, middleWidth)
    local surface = U.Panel(parent, middle, 65, middleWidth, 184, "worked_iron")
    local bright = C.Fill(ctx, surface, "warmIvory", 1, "BACKGROUND")
    bright:Hide()
    local main, row = C.Frame(ctx, "Frame", surface), C.Frame(ctx, "Frame", surface)
    main:SetPoint("TOP", surface, "TOP", 0, -22)
    row:SetPoint("BOTTOM", surface, "BOTTOM", 0, 24)
    local portrait, neighbours = K.Sample(main, "bar1", true), K.Sample(row, "bar1", true)
    local half = math.floor((middleWidth - 8) / 2)
    U.Place(C.Segmented(ctx, parent, half, GROUNDS, "dark", function(value) bright:SetShown(value == "bright") end), parent, middle, 258)
    local scenario = C.Dropdown(ctx, parent, middleWidth - half - 8, SCENES, scene, function(value)
        Stop(); scene, chargeCount = value, CHARGES; Redraw()
    end)
    U.Place(scenario, parent, middle + half + 8, 258)
    local previewNote = U.Text(parent, "", "supporting", middle, 293, middleWidth)

    local options = { { value = "inherit", label = "Inherit bar feedback" }, { value = "none", label = "Disable imbuement" } }
    for _, entry in ipairs(Imbuement.Recipes) do
        options[#options + 1] = { value = entry.id, label = entry.name }
    end
    local effectChoice, triggerChoice, play
    U.Section(parent, "Selected spell assignment", right, 525, rightWidth)
    U.Text(parent, "Trigger", "controlLabel", right, 608, rightWidth)
    effectChoice = C.Dropdown(ctx, parent, rightWidth, options, "inherit", function(value)
        previewRecipe, audition = value, nil
        local id = selected
        if id and P.CanEdit() and Editable() then
            local choice = P.Get(id)
            local assignment
            if value ~= "inherit" then assignment = { recipe = value, trigger = choice and choice.trigger or "ready" } end
            Write(function() P.Set(id, assignment) end, true)
        else
            Stop(); Redraw()
        end
    end)
    triggerChoice = C.Dropdown(ctx, parent, rightWidth, TRIGGERS, "ready", function(value)
        local id = selected
        local choice = id and P.Get(id)
        if choice and choice.recipe ~= "none" then
            Write(function() P.Set(id, { recipe = choice.recipe, trigger = value }) end)
        end
    end)
    U.Place(effectChoice, parent, right, 558); U.Place(triggerChoice, parent, right, 630)
    local buttonWidth = math.floor((middleWidth - 16) / 3)
    play = U.Button(parent, "Play effect", middle, 540, buttonWidth, function() Play() end, "primary")
    local spend = U.Button(parent, "Spend charge", middle + buttonWidth + 8, 540, buttonWidth, function() ChargeStep(-1) end)
    local restore = U.Button(parent, "Restore charge", middle + 2 * (buttonWidth + 8), 540, buttonWidth, function() ChargeStep(1) end)
    local effectNote = U.Text(parent, "", "supporting", middle, 619, middleWidth)

    local tiles = {}
    local FAMILIES = { holy="Holy", shadow="Shadow", fire="Fire", frost="Frost", nature="Nature",
        arcane="Arcane", blood="Blood", poison="Poison" }
    U.Section(parent, "Effect library", middle, 324, middleWidth)
    local tileWidth = math.floor((middleWidth - 18) / 4)
    local auditionLabel = U.Text(parent, "", "supporting", middle, 510, middleWidth)
    local function StoreRecipe(recipe)
        if not selected or not P.CanEdit() then return end
        local id, choice = selected, P.Get(selected)
        if recipe == "inherit" or recipe == "none" then audition = nil end
        Write(function()
            if recipe == "inherit" then P.Set(id, nil)
            else P.Set(id, { recipe = recipe, trigger = choice and choice.trigger or "ready" }) end
        end)
    end
    for i, family in ipairs(Imbuement.Recipes) do
        local id = family.id
        local tile = U.Card(parent, middle + ((i - 1) % 4) * (tileWidth + 6), 357 + math.floor((i - 1) / 4) * 74,
            tileWidth, 67, function()
                Stop(); audition = id; Redraw()
                local view = X.Resolve("actionbars")
                if not view.reduced then Play() end
            end)
        local art = C.Art(ctx, tile, "Settings/effect-library/" .. id)
        local artWidth = math.min(tileWidth - 10, 62)
        art:SetSize(artWidth, artWidth / 2)
        art:SetPoint("TOP", 0, -6)
        local name = C.Text(ctx, tile, "controlLabel", FAMILIES[id])
        name:SetPoint("BOTTOM", 0, 8)
        if R.Interact then R.Interact.Tip(tile, family.name, "Preview this family. Use Assign preview to save it to the selected spell.") end
        tiles[id] = tile
    end
    local assign = U.Button(parent, "Assign preview", middle, 581, buttonWidth, function()
        if audition then StoreRecipe(audition) end
    end)
    local reset = U.Button(parent, "Reset to default", middle + buttonWidth + 8, 581, buttonWidth, function() StoreRecipe("inherit") end)
    local disable = U.Button(parent, "Disable effect", middle + 2 * (buttonWidth + 8), 581, buttonWidth, function() StoreRecipe("none") end)

    U.Section(parent, "Shared button look", right, 0, rightWidth)
    local function BarChoice(label, key, values, y)
        U.Text(parent, label, "controlLabel", right, y, rightWidth)
        local drop = C.Dropdown(ctx, parent, rightWidth, values, A.Get(A.SHARED, key), function(value)
            Write(function() A.Set(A.SHARED, key, value) end)
        end)
        return U.Place(drop, parent, right, y + 22)
    end
    local function Toggle(label, y, get, set, audition)
        local control = C.Check(ctx, parent, label, get(), function(value) Write(function() set(value) end, audition) end,
            true, { externalState = true })
        return U.Place(control, parent, right, y, rightWidth)
    end
    local material = BarChoice("Material", "frame", MATERIALS, 35)
    local weight = BarChoice("Border weight", "trimWeight", WEIGHTS, 103)
    local awake = Toggle("Cooldown Awakening", 175, function() return A.Get(A.SHARED, "cooldownAwakening") end,
        function(value) A.Set(A.SHARED, "cooldownAwakening", value) end)
    local charges = Toggle("Charge Embers", 218, function() return A.Get(A.SHARED, "chargeEmbers") end,
        function(value) A.Set(A.SHARED, "chargeEmbers", value) end)
    U.Text(parent, "Applies to bars using the shared look.", "supporting", right, 266, rightWidth)
    U.Section(parent, "Effect behavior", right, 319, rightWidth)
    local motion = Toggle("Reduce motion globally", 353, function() return X.Get("reducedMotion") end,
        function(value) X.Set("reducedMotion", value) end, true)
    U.Text(parent, "Spellcraft intensity", "controlLabel", right, 401, rightWidth)
    local intensity = C.NumericSlider(ctx, parent, rightWidth, 0, 100, 1, P.Intensity() * 100, function(value)
        Write(function() P.SetIntensity(value) end, true)
    end, nil, "%")
    U.Place(intensity, parent, right, 423)
    local policyNote = U.Text(parent, "", "supporting", right, 467, rightWidth)

    local function DrawOne(sample, holder, size, buttons, index, current, variant)
        local v = A.Values(A.SHARED)
        v.size, v.buttons, v.perLine = size, buttons, buttons
        v.plate, v.nameShow, v.empties = "none", false, true
        if sample.cells[index] then Light.ClearPose(sample.cells[index]) end
        local sw, sh = sample:Update(v, current, { variant = variant, isolated = true })
        holder:SetSize(sw, sh)
        local cell, item = sample.cells[index], byID[selected]
        cell.icon:SetTexture(item and item.icon or FALLBACK_ICON)
        if current == "cooldown" and v.cooldownLight and v.cooldownAwakening then
            local view = X.Resolve("actionbars")
            if not view.reduced and view.illumination > 0 then Light.Pose(cell, variant, v.frame, v.trimWeight, 35) end
        end
    end

    local function PaintCharges(from, phase)
        local large, actual = portrait.cells[1], neighbours.cells[ACTUAL_SLOT]
        local shown = scene == "charges"
        spend:SetShown(shown); restore:SetShown(shown)
        if shown then
            spend:SetEnabled(chargeCount > 0)
            restore:SetEnabled(chargeCount < CHARGES)
            local count = tostring(chargeCount)
            large.Count:SetText(count); actual.Count:SetText(count)
            local values = A.Values(A.SHARED)
            Embers.Pose(large, chargeCount, CHARGES, SAMPLE_SIZE, from, phase, values)
            local fits = Embers.Pose(actual, chargeCount, CHARGES, values.size, from, phase, values)
            local detail = fits and "enlarged above, actual size below" or "pips need more space at actual size"
            previewNote:SetText(("Simulated %d/%d charges · %s"):format(chargeCount, CHARGES, detail))
        else
            Embers.Clear(large); Embers.Clear(actual)
            previewNote:SetText("Simulated states · enlarged above, actual size below")
        end
    end

    ChargeStep = function(change)
        if scene ~= "charges" then return end
        local from = chargeCount
        chargeCount = math.max(0, math.min(CHARGES, from + change))
        if chargeCount ~= from then PaintCharges(from) end
    end

    local function PreviewRecipe()
        local item = byID[selected]
        local assignment = item and Assignment(selected)
        local recipe = audition or item and assignment and assignment.recipe or (not item and previewRecipe)
        return recipe, item, assignment
    end

    Redraw = function()
        local recipe, item, choice = PreviewRecipe()
        local view, strength = X.Resolve("actionbars"), P.Intensity()
        previewName:SetText(item and item.name or "Sample action")
        local variant = K.DefaultSocketVariant
        DrawOne(portrait, main, SAMPLE_SIZE, 1, 1, scene == "charges" and "idle" or scene, variant)
        DrawOne(neighbours, row, A.Get(A.SHARED, "size"), 3, ACTUAL_SLOT, "idle", variant)
        PaintCharges()
        for id, tile in pairs(tiles) do tile:SetSelected(id == recipe) end
        local preview = recipe and Imbuement.ByID[recipe]
        auditionLabel:SetText(preview and ("Preview · " .. preview.name) or "Choose a family to preview it")
        local editable = item ~= nil and Editable() and P.CanEdit()
        assign:SetEnabled(editable and audition ~= nil)
        reset:SetEnabled(editable and choice ~= nil)
        disable:SetEnabled(editable and (not choice or choice.recipe ~= "none"))
        effectChoice:SetValue(item and (choice and choice.recipe or "inherit") or (previewRecipe or "inherit"))
        triggerChoice:SetValue(choice and choice.trigger or "ready")
        effectChoice:SetEnabled(not item or (Editable() and P.CanEdit()))
        triggerChoice:SetEnabled(choice ~= nil and choice.recipe ~= "none" and Editable() and P.CanEdit())
        play:SetEnabled(recipe and Imbuement.ByID[recipe] ~= nil and view.decorative and view.illumination > 0 and strength > 0 or false)
        local _, assignmentNote = EffectLabel(choice, Imbuement.ByID)
        effectNote:SetText(item and not item.onBar and ("Off bars. " .. assignmentNote) or item and assignmentNote
            or "Select a spell to assign a recipe. The sample can play any family here.")
        policyNote:SetText(not view.decorative and "Decorative effects are off in Experience settings."
            or view.illumination <= 0 and "Action bar illumination is off."
            or strength == 0 and "Imbuements are off at 0% intensity."
            or previewReduced and "Reduced-motion review sample."
            or view.reduced and "Reduced motion simplifies the preview and live effects."
            or "Adjust intensity to replay the selected effect.")
    end

    Rebuild = function()
        local rows = {}
        for id, item in pairs(byID) do
            local choice = Assignment(id)
            if (assigned and choice) or (not assigned and item.onBar) then
                item.status, item.assignmentNote = EffectLabel(choice, Imbuement.ByID)
                rows[#rows + 1] = item
            end
        end
        local first = tableView.first
        tableView:SetItems(rows)
        if first and first > 1 then tableView:Scroll(1 - first) end
    end

    Select = function(id) Stop(); selected, chargeCount, audition = id, CHARGES, nil; Redraw() end
    Play = function(forced, options)
        local recipe = forced or PreviewRecipe()
        local strength = options and options.intensity or P.Intensity()
        if previewReduced and not options then options = { reduced = true } end
        Stop()
        if not (recipe and Imbuement.ByID[recipe] and strength > 0 and X.Resolve("actionbars").decorative) then return false end
        local actual = Imbuement.Preview(neighbours.cells[ACTUAL_SLOT], recipe, ACTUAL, strength, options)
        local enlarged = Imbuement.Preview(portrait.cells[1], recipe, ENLARGED, strength, options)
        return actual or enlarged
    end

    local function ReadCatalog()
        if InCombatLockdown() then return end
        byID = Catalog()
        generation, reviewing = R.Profiles.Generation(), S.reviewPrivacy
    end

    local refreshHighlights
    if R.GlowStyles and R.BarGlowDraw then refreshHighlights = LivingPreview(parent, width, w, 690, Editable, function() return selected end) end
    Refresh = function()
        if not parent:IsVisible() then return end
        if generation ~= R.Profiles.Generation() or reviewing ~= S.reviewPrivacy then
            Stop(); audition = nil; ReadCatalog()
        end
        local enabled = Editable()
        material:SetValue(A.Get(A.SHARED, "frame")); weight:SetValue(A.Get(A.SHARED, "trimWeight"))
        awake:SetValue(A.Get(A.SHARED, "cooldownAwakening")); charges:SetValue(A.Get(A.SHARED, "chargeEmbers"))
        motion:SetValue(X.Get("reducedMotion")); intensity:SetValue(P.Intensity() * 100)
        for _, control in ipairs({ material, weight, awake, charges, motion }) do control:SetEnabled(enabled) end
        intensity:SetEnabled(enabled and P.CanEdit())
        Rebuild(); Redraw()
        if refreshHighlights then refreshHighlights() end
    end

    local function UpdateCatalog()
        Stop()
        ReadCatalog()
        Refresh()
    end
    parent:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then Stop(); Refresh() else UpdateCatalog() end
    end)
    parent:HookScript("OnShow", function(self)
        for _, event in ipairs(EVENTS) do self:RegisterEvent(event) end
        UpdateCatalog()
    end)
    parent:HookScript("OnHide", function(self)
        self:UnregisterAllEvents()
        audition, previewReduced = nil, nil
        Stop()
        if portrait.cells[1] then
            Light.ClearPose(portrait.cells[1])
            Embers.Clear(portrait.cells[1])
            Embers.Clear(neighbours.cells[ACTUAL_SLOT])
        end
        portrait:ClearPose(); neighbours:ClearPose()
    end)
    U.OnRefresh(w, Refresh)

    function w:ReviewSpellcraft(pose, recipe, charge, effect)
        if not R.TestLab or not parent:IsVisible() then return nil end
        if S.reviewPrivacy then
            UpdateCatalog()
            search:SetText("")
            tableView:SetSelection(effect and effect.spell or REVIEW_SPELL)
        end
        if pose then
            scene, chargeCount = pose, charge and charge.count or CHARGES - 1
            scenario:SetValue(scene)
        end
        previewReduced = effect and effect.reduced or nil
        audition = recipe
        Stop(); Redraw()
        if pose == "charges" and charge then PaintCharges(charge.from, charge.phase) end
        if recipe then Play(recipe, effect) end
        return surface
    end
    return math.max(refreshHighlights and 875 or 690, 115 + tableView:GetHeight())
end
