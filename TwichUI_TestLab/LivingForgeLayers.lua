-- Design Studio page "Living Forge", Layers tab: one recipe taken apart. Leave layers out, put other art in, see what it
-- costs, and copy it out as text. It plays on the shared engine like everywhere else, with the choices passed to
-- F.Play; nothing registered is changed and nothing is saved.
local R = TwichUI
local TL = R.TestLab
local C = R.DesignComponents

local OWNER = "studio.layers"
local MAX_LAYERS = 6
local state = { recipe = "coins", without = {}, art = {}, loop = false, background = "dark" }
TL.LivingForge.layers = state

local function Build(p)
    local kit = TL.LivingForge.kit
    local X, F, N = R.Experience, R.Experience.Effects, R.Experience.Anchors
    local S, UI, Label, Button, Toggle = X.Assets, kit.UI, kit.Label, kit.Button, kit.Toggle
    local handle, ticker

    local stage = UI.Panel(p, 320, 250)
    stage:SetPoint("TOPLEFT", 0, -44)
    local light = UI.Fill(stage, "bodyText", 0.85, "BORDER")
    local from, to = UI.Frame(stage), UI.Frame(stage)
    from:SetSize(48, 48) from:SetPoint("BOTTOMLEFT", 24, 24)
    to:SetSize(48, 48) to:SetPoint("TOPRIGHT", -24, -24)
    local centre = UI.Frame(stage)
    centre:SetSize(48, 48) centre:SetPoint("CENTER")
    N.Register("layers.from", { owner = OWNER, frame = from })
    N.Register("layers.to", { owner = OWNER, frame = to })
    N.Register("layers.at", { owner = OWNER, frame = centre })

    local about = Label(p, "", 0, 302, "supporting", "supportText", 320)
    about:SetHeight(120)
    local column = 336
    Label(p, "Layers (switch one off to see what it adds)", column, 44, "controlLabel", nil, 500):SetHeight(18)
    local rows = {}

    local function Stop()
        F.CancelOwner(OWNER)
        handle = nil
        if ticker then ticker:Cancel() ticker = nil end
    end
    local function Play()
        Stop()
        local recipe = F.RECIPES[state.recipe]
        local opts = { owner = OWNER, unit = 40, without = state.without, art = state.art }
        if recipe.travel then opts.from, opts.to = "layers.from", "layers.to" else opts.at = "layers.at" end
        local why
        handle, why = F.Play(state.recipe, opts)
        if not handle then about:SetText(kit.Still() or ("Not played: " .. tostring(why))) end
        if state.loop then
            local _, _, seconds = F.Cost(state.recipe)
            ticker = C_Timer.NewTicker(seconds * X.Resolve().time + 0.4, function() if p:IsVisible() then Play() end end)
        end
    end

    local function Describe()
        local recipe = F.RECIPES[state.recipe]
        local sprites, particles, seconds = F.Cost(state.recipe)
        local art = {}
        for _, l in ipairs(recipe.layers) do
            local id = state.art[l.art] or l.art
            local spec = S.LIST[id]
            art[id] = spec and spec.status or "unknown"
        end
        local names = {}
        for id, status in pairs(art) do names[#names + 1] = id .. " (" .. status .. ")" end
        table.sort(names)
        about:SetText(("%s\nStatus: %s. Up to %d sprites, %d of them particles, %.2f s.\nArt: %s"):format(recipe.description or "",
            recipe.status, sprites, particles, seconds, table.concat(names, ", ")))
    end

    local function Refresh()
        local recipe = F.RECIPES[state.recipe]
        for i, row in ipairs(rows) do
            local layer = recipe.layers[i]
            row.check:SetShown(layer ~= nil)
            row.art:SetShown(layer ~= nil)
            row.note:SetShown(layer ~= nil)
            if layer then
                row.check:SetChecked(not state.without[i])
                row.art:SetValue(state.art[layer.art] or layer.art)
                row.note:SetText(("%s, %d sprite%s, from %.2f s for %.2f s"):format(layer.path, layer.count or 1,
                    (layer.count or 1) > 1 and "s" or "", layer.delay or 0, layer.life))
            end
        end
        light:SetShown(state.background == "light")
        Describe()
    end

    local assets = {}
    for _, id in ipairs(S.ORDER) do assets[#assets + 1] = { value = id, label = id } end
    for i = 1, MAX_LAYERS do
        local y = 68 + (i - 1) * 52
        local row = {}
        row.check = Toggle(p, column, y + 4, "Layer " .. i, true, function(on)
            state.without[i] = not on or nil
            Play()
        end)
        row.art = C.Dropdown(UI.Context(), p, 200, assets, assets[1].value, function(v)
            local layer = F.RECIPES[state.recipe].layers[i]
            if layer then state.art[layer.art] = v ~= layer.art and v or nil Refresh() Play() end
        end)
        row.art:SetPoint("TOPLEFT", column + 130, -y)
        row.note = Label(p, "", column + 342, y + 6, "supporting", "supportText", 160)
        row.note:SetHeight(36)
        rows[i] = row
    end

    local entries = {}
    for _, id in ipairs(F.ORDER) do entries[#entries + 1] = { value = id, label = F.RECIPES[id].name } end
    local drop = C.Dropdown(UI.Context(), p, 320, entries, state.recipe, function(v)
        state.recipe, state.without, state.art = v, {}, {}
        Refresh()
        Play()
    end)
    drop:SetPoint("TOPLEFT", 0, 0)
    Button(p, column, 0, "Play", 76, Play)
    Button(p, column + 84, 0, "Stop", 76, Stop)
    Toggle(p, column + 176, 4, "Loop", state.loop, function(v) state.loop = v if v then Play() else Stop() end end)
    Toggle(p, column + 270, 4, "Light background", state.background == "light", function(v)
        state.background = v and "light" or "dark"
        Refresh()
    end)

    local out
    Button(p, 0, 428, "Reset to shipped", 156, function()
        state.without, state.art = {}, {}
        if out then out:Hide() end
        Refresh()
        Play()
    end)
    Button(p, 164, 428, "Export recipe", 156, function()
        local text = F.Export(state.recipe, { without = state.without, art = state.art })
        if not out then
            out = C.TextArea(UI.Context(), p, 500, 116, text)
            out:SetPoint("TOPLEFT", column, -386)
        end
        out.input:SetText(text)
        out:Show()
    end)

    p.refresh = function() Refresh() Play() end
    p:HookScript("OnHide", function() Stop() if out then out:Hide() end end)
end

TL.LivingForge.pages.layers = Build
