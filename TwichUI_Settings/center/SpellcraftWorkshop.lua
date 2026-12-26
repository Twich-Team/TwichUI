-- Spellcraft in the Action Bars workspace. A sample is never an action button.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local OWNER = "spellcraft.workshop"
local FALLBACK_ICON = 135940
local REVIEW_SPELL = -2

local function Plain(value, kind)
    return not (issecretvalue and issecretvalue(value)) and type(value) == kind and value or nil
end

-- Browse the configured action slots, including the visible pages on our live bars.
-- Assigned spells remain editable if the player moves them off a bar.
local function Catalog()
    local A, B, P = R.ActionBars, R.ActionButtons, R.SpellcraftConfig
    if S.reviewPrivacy then
        return {
            [-1] = { id = -1, name = "Holy sample", icon = 135940, onBar = true },
            [REVIEW_SPELL] = { id = REVIEW_SPELL, name = "Fire sample", icon = 135810, onBar = true,
                choice = { recipe = "fire", trigger = "ready" } },
            [-3] = { id = -3, name = "Frost sample", icon = 135846, onBar = true, choice = { recipe = "none" } },
            [-4] = { id = -4, name = "Nature sample", icon = 136097, onBar = true },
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

function S.SpellcraftWorkshop(parent, width, w)
    local A, K, X = R.ActionBars, R.ActionBarLook, R.Experience
    local Light = R.ActionBarLight
    local P, Imbuement, ctx = R.SpellcraftConfig, R.Spellcraft, w.ctx
    local cols = math.floor((width - 36) / 3)
    local left, middle, right = 0, cols + 18, 2 * (cols + 18)
    local middleWidth, rightWidth = cols, width - right
    local byID, selected, assigned = {}, nil, false
    local generation, reviewing
    local scene, previewRecipe = "idle", Imbuement.Recipes[1] and Imbuement.Recipes[1].id
    local Refresh, Redraw, Select, Rebuild, Play
    local function Assignment(id)
        if S.reviewPrivacy then return byID[id] and byID[id].choice end
        return P.Get(id)
    end
    local function Editable()
        return not S.reviewPrivacy and not InCombatLockdown() and R.Profiles.Available()
    end
    local function Stop() Imbuement.StopPreview(OWNER) end
    local function Write(change)
        if not Editable() then return end
        change()
        Stop()
        S.Refresh()
    end

    U.Section(parent, "Spells", left, 0, cols)
    U.Place(C.Segmented(ctx, parent, cols, Choices({ { "bars", "On action bars" }, { "assigned", "Assignments" } }), "bars", function(value)
        assigned = value == "assigned"
        Rebuild()
    end), parent, left, 34)
    local tableView
    local search = C.Input(ctx, parent, cols, "", function(value) if tableView then tableView:SetQuery(value) end end)
    U.Place(search, parent, left, 74); U.Hint(search, "Search spells")
    tableView = C.Table(ctx, parent, {
        { key = "name", label = "Spell", icon = true, min = 120, fraction = 3 },
        { key = "status", label = "Imbuement", min = 98, fraction = 1 },
    }, 9, function(row) Select(row and row.id) end)
    U.Place(tableView, parent, left, 115, cols)

    U.Section(parent, "Spellcraft preview", middle, 0, middleWidth)
    local previewName = U.Text(parent, "", "body", middle, 33, middleWidth)
    local surface = U.Panel(parent, middle, 65, middleWidth, 206, "worked_iron")
    local bright = C.Fill(ctx, surface, "warmIvory", 1, "BACKGROUND")
    bright:Hide()
    local main, row = C.Frame(ctx, "Frame", surface), C.Frame(ctx, "Frame", surface)
    main:SetPoint("TOP", surface, "TOP", 0, -28)
    row:SetPoint("BOTTOM", surface, "BOTTOM", 0, 23)
    local portrait, neighbours = K.Sample(main, "bar1", true), K.Sample(row, "bar1", true)
    local half = math.floor((middleWidth - 8) / 2)
    U.Place(C.Segmented(ctx, parent, half, GROUNDS, "dark", function(value) bright:SetShown(value == "bright") end), parent, middle, 281)
    local scenario = C.Dropdown(ctx, parent, middleWidth - half - 8, SCENES, scene, function(value)
        Stop(); scene = value; Redraw()
    end)
    U.Place(scenario, parent, middle + half + 8, 281)
    U.Text(parent, "Preview states are simulated.", "supporting", middle, 321, middleWidth)

    local names = { inherit = "Inherit bar feedback", none = "Disable imbuement" }
    local options = { { value = "inherit", label = names.inherit }, { value = "none", label = names.none } }
    for _, entry in ipairs(Imbuement.Recipes) do
        names[entry.id] = entry.name
        options[#options + 1] = { value = entry.id, label = entry.name }
    end
    local effectChoice, triggerChoice, play
    U.Text(parent, "Effect family", "controlLabel", middle, 349, half)
    U.Text(parent, "Trigger", "controlLabel", middle + half + 8, 349, middleWidth - half - 8)
    effectChoice = C.Dropdown(ctx, parent, half, options, "inherit", function(value)
        previewRecipe = value
        local id = selected
        if id and P.CanEdit() and Editable() then
            local choice = P.Get(id)
            local assignment
            if value ~= "inherit" then assignment = { recipe = value, trigger = choice and choice.trigger or "ready" } end
            Write(function() P.Set(id, assignment) end)
        else
            Stop(); Redraw()
        end
    end)
    triggerChoice = C.Dropdown(ctx, parent, middleWidth - half - 8, TRIGGERS, "ready", function(value)
        local id = selected
        local choice = id and P.Get(id)
        if choice and choice.recipe ~= "none" then
            Write(function() P.Set(id, { recipe = choice.recipe, trigger = value }) end)
        end
    end)
    U.Place(effectChoice, parent, middle, 371); U.Place(triggerChoice, parent, middle + half + 8, 371)
    play = U.Button(parent, "Play effect", middle, 414, 136, function() Play() end, "primary")
    local effectNote = U.Text(parent, "", "supporting", middle, 455, middleWidth)

    U.Section(parent, "Shared button look", right, 0, rightWidth)
    local function BarChoice(label, key, values, y)
        U.Text(parent, label, "controlLabel", right, y, rightWidth)
        local drop = C.Dropdown(ctx, parent, rightWidth, values, A.Get(A.SHARED, key), function(value)
            Write(function() A.Set(A.SHARED, key, value) end)
        end)
        return U.Place(drop, parent, right, y + 22)
    end
    local function Toggle(label, y, get, set)
        local control = C.Check(ctx, parent, label, get(), function(value) Write(function() set(value) end) end,
            true, { externalState = true })
        return U.Place(control, parent, right, y, rightWidth)
    end
    local material = BarChoice("Material", "frame", MATERIALS, 35)
    local weight = BarChoice("Border weight", "trimWeight", WEIGHTS, 103)
    local awake = Toggle("Forged Awakening", 175, function() return A.Get(A.SHARED, "cooldownAwakening") end,
        function(value) A.Set(A.SHARED, "cooldownAwakening", value) end)
    local charges = Toggle("Charge Embers", 218, function() return A.Get(A.SHARED, "chargeEmbers") end,
        function(value) A.Set(A.SHARED, "chargeEmbers", value) end)
    U.Text(parent, "Applies to bars using the shared look. Native cooldowns and counts remain visible.", "supporting", right, 266, rightWidth)
    U.Section(parent, "Effect behavior", right, 319, rightWidth)
    local motion = Toggle("Reduce motion globally", 353, function() return X.Get("reducedMotion") end,
        function(value) X.Set("reducedMotion", value) end)
    U.Text(parent, "Spellcraft intensity", "controlLabel", right, 401, rightWidth)
    local intensity = C.NumericSlider(ctx, parent, rightWidth, 0, 100, 1, P.Intensity() * 100, function(value)
        Write(function() P.SetIntensity(value) end)
    end, nil, "%")
    U.Place(intensity, parent, right, 423)
    local policyNote = U.Text(parent, "", "supporting", right, 467, rightWidth)

    local function DrawOne(sample, holder, size, buttons, current, variant)
        local v = A.Values(A.SHARED)
        v.size, v.buttons, v.perLine = size, buttons, buttons
        v.plate, v.nameShow, v.empties = "none", false, true
        if sample.cells[1] then Light.ClearPose(sample.cells[1]) end
        local sw, sh = sample:Update(v, current, { variant = variant, isolated = true })
        holder:SetSize(sw, sh)
        local cell, choice = sample.cells[1], byID[selected]
        if choice then cell.icon:SetTexture(choice.icon) end
        if current == "cooldown" and v.cooldownLight and v.cooldownAwakening then
            local view = X.Resolve("actionbars")
            if not view.reduced and view.illumination > 0 then Light.Pose(cell, variant, v.frame, v.trimWeight, 35) end
        end
        local pips = R.ActionBarCharges
        if pips then
            pips.Clear(cell)
            if current == "charges" and v.chargeEmbers then
                pips.Pose(cell, 2, 3, v.size)
                cell.Count:SetText("2")
            end
        end
        return cell
    end

    Redraw = function()
        local item = byID[selected]
        local choice = selected and Assignment(selected)
        local recipe = item and choice and choice.recipe or (not item and previewRecipe)
        previewName:SetText(item and item.name or "Sample action")
        local variant = K.DefaultSocketVariant
        DrawOne(portrait, main, 70, 1, scene, variant)
        DrawOne(neighbours, row, A.Get(A.SHARED, "size"), 3, "idle", variant)
        effectChoice:SetValue(item and (choice and choice.recipe or "inherit") or (previewRecipe or "inherit"))
        triggerChoice:SetValue(choice and choice.trigger or "ready")
        effectChoice:SetEnabled(not item or (Editable() and P.CanEdit()))
        triggerChoice:SetEnabled(choice ~= nil and choice.recipe ~= "none" and Editable() and P.CanEdit())
        play:SetEnabled(type(recipe) == "string" and recipe ~= "none" and recipe ~= "inherit")
        effectNote:SetText(item and (not choice and "Uses the bar's existing feedback." or choice.recipe == "none" and "Spell imbuement is off for this action." or "Plays on the chosen verified cue.")
            or "Select a spell to assign a recipe. The sample can play any family here.")
        local view = X.Resolve("actionbars")
        policyNote:SetText(not view.decorative and "The current experience settings suppress decorative effects."
            or view.reduced and "Reduced motion simplifies decorative effects."
            or "Intensity and accessibility settings apply to playback.")
    end

    Rebuild = function()
        local rows = {}
        for id, item in pairs(byID) do
            local choice = Assignment(id)
            if (assigned and choice) or (not assigned and item.onBar) then
                item.status = not choice and "Inherited" or choice.recipe == "none" and "Disabled" or "Assigned"
                rows[#rows + 1] = item
            end
        end
        local first = tableView.first
        tableView:SetItems(rows)
        if first and first > 1 then tableView:Scroll(1 - first) end
    end

    Select = function(id) Stop(); selected = id; Redraw() end
    Play = function(forced)
        local choice = selected and Assignment(selected)
        local recipe = forced or (selected and choice and choice.recipe) or (not selected and previewRecipe)
        if not recipe or recipe == "none" or recipe == "inherit" then return false end
        Stop()
        return Imbuement.Preview(portrait.cells[1], recipe, OWNER, P.Intensity())
    end

    local function ReadCatalog()
        if InCombatLockdown() then return end
        byID = Catalog()
        generation, reviewing = R.Profiles.Generation(), S.reviewPrivacy
    end

    Refresh = function()
        if not parent:IsVisible() then return end
        if generation ~= R.Profiles.Generation() or reviewing ~= S.reviewPrivacy then ReadCatalog() end
        local enabled = Editable()
        material:SetValue(A.Get(A.SHARED, "frame")); weight:SetValue(A.Get(A.SHARED, "trimWeight"))
        awake:SetValue(A.Get(A.SHARED, "cooldownAwakening")); charges:SetValue(A.Get(A.SHARED, "chargeEmbers"))
        motion:SetValue(X.Get("reducedMotion")); intensity:SetValue(P.Intensity() * 100)
        for _, control in ipairs({ material, weight, awake, charges, motion }) do control:SetEnabled(enabled) end
        intensity:SetEnabled(enabled and P.CanEdit())
        Rebuild(); Redraw()
    end

    local function UpdateCatalog()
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
        Stop()
        if portrait.cells[1] then
            Light.ClearPose(portrait.cells[1])
            if R.ActionBarCharges then R.ActionBarCharges.Clear(portrait.cells[1]) end
        end
        portrait:ClearPose(); neighbours:ClearPose()
    end)
    U.OnRefresh(w, Refresh)

    function w:ReviewSpellcraft(pose, recipe)
        if not R.TestLab or not parent:IsVisible() then return nil end
        if S.reviewPrivacy then
            UpdateCatalog()
            search:SetText("")
            tableView:SetSelection(REVIEW_SPELL)
        end
        if pose then scene = pose; scenario:SetValue(scene) end
        Stop(); Redraw()
        if pose == "charges" and R.ActionBarCharges then R.ActionBarCharges.Pose(portrait.cells[1], 2, 3, 70) end
        if recipe then Play(recipe) end
        return surface
    end
    return math.max(520, 115 + tableView:GetHeight())
end
