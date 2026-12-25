-- Design Studio page "Living Forge", Stage tab: the shared Motion & Effects engine's recipes on simulated parts of the
-- interface, with playback controls. Everything here plays through R.Experience (Recipes, Effects, Motion, Anchors);
-- the scenes only say where things are. Stand-in art is named on screen. Nothing reads or changes the game.
local R = TwichUI
local TL = R.TestLab
local D, C = R.DesignTheme, R.DesignComponents

local OWNER = "studio.stage"
local state = { effect = "ready", speed = 1, intensity = 1, duration = 1, scale = 1, color = "own", background = "dark", loop = false }
TL.LivingForge.stage = state

local SCENES = {
    { value = "ready", label = "When ready: flash, flare, sparks, mist" },
    { value = "coins", label = "Flying coins" },
    { value = "orb", label = "Holy orb, chained" },
    { value = "ability", label = "Ability burst" },
    { value = "progress", label = "Progression energy" },
    { value = "environment", label = "Surroundings change" },
}
local PRESENTATIONS = { "sanctuary", "adventure", "delve", "battle" }

local function Build(p)
    local kit = TL.LivingForge.kit
    local X, M, F, N = R.Experience, R.Experience.Motion, R.Experience.Effects, R.Experience.Anchors
    local UI, Label, Sample, Button, Choice, Toggle, ICONS = kit.UI, kit.Label, kit.Sample, kit.Button, kit.Choice, kit.Toggle, kit.ICONS
    local running, ticker, meter, step = {}, nil, nil, 0

    -- the preview is the page: picker and playback above it, tuning in its own column beside it
    local stage = UI.Panel(p, 560, 340)
    stage:SetPoint("TOPLEFT", 0, -44)
    local light = UI.Fill(stage, "bodyText", 0.85, "BORDER")
    local diagnostics = Label(p, "", 0, 392, "supporting", "supportText", 560)

    local scenes = {}
    local function Scene(id)
        local f = UI.Frame(stage)
        f:SetAllPoints(stage)
        scenes[id] = f
        return f
    end
    local function Anchor(id, frame) N.Register(id, { owner = OWNER, frame = frame }) end
    local function Caption(parent, text, x, y, width)
        local fs = Label(parent, text, x, y, "supporting", "supportText", width or 160)
        fs:SetHeight(32)
        return fs
    end
    local function Box(parent, x, y, w, h, title)
        local f = C.Panel(UI.Context(), parent, true)
        f:SetSize(w, h)
        f:SetPoint("TOPLEFT", x, -y)
        if title then
            local fs = UI.Text(f, title, "controlLabel")
            fs:SetPoint("LEFT", 8, 0)
        end
        return f
    end

    -- when ready: today's flash and the three accents, side by side
    local ready = Scene("ready")
    local readyCells = {}
    for i, entry in ipairs({ { "Flash only" }, { "Flare of light", "ready.flare" }, { "Forge sparks", "ready.sparks" },
        { "Cooling steam", "ready.mist" } }) do
        local x = (i - 1) * 140
        local cell = Sample(ready, 56, ICONS[i], x + 42, 130)
        Anchor("stage.ready" .. i, cell)
        readyCells[i] = { cell = cell, recipe = entry[2] }
        Caption(ready, entry[1], x + 5, 204, 130):SetJustifyH("CENTER")
    end

    local coins = Scene("coins")
    local loot = Sample(coins, 56, "Interface\\Icons\\INV_Misc_Bag_08", 36, 240)
    Anchor("stage.loot", loot)
    local purse = Box(coins, 340, 30, 190, 36)
    local money = UI.Text(purse, C.CoinText(12340000), "controlLabel")
    money:SetPoint("CENTER")
    Anchor("stage.gold", purse)
    local held = 12340000
    Caption(coins, "Source", 36, 304)
    Caption(coins, "Gold display", 340, 72)

    local orb = Scene("orb")
    for i, unit in ipairs({ { "Healer", 20, 250 }, { "Tank", 200, 40 }, { "Ally", 380, 230 } }) do
        Anchor("stage.unit" .. i, Box(orb, unit[2], unit[3], 160, 44, unit[1]))
    end

    local ability = Scene("ability")
    local button = Sample(ability, 64, ICONS[2], 248, 138)
    Anchor("stage.ability", button)

    local progress = Scene("progress")
    local kill = Sample(progress, 56, "Interface\\Icons\\Spell_Holy_Renew", 60, 60)
    Anchor("stage.kill", kill)
    local bar = Box(progress, 40, 270, 480, 16)
    local fill = UI.Fill(bar, "accentText", 0.9, "ARTWORK")
    fill:ClearAllPoints()
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMLEFT", 1, 1)
    local tip = UI.Frame(bar)
    tip:SetSize(16, 16)
    local progressed = 0.35
    local function Fill(value)
        fill:SetWidth(478 * value)
        tip:ClearAllPoints()
        tip:SetPoint("CENTER", bar, "LEFT", 478 * value, 0)
    end
    Fill(progressed)
    Anchor("stage.xp", tip)
    Caption(progress, "Simulated experience bar", 40, 296, 300)

    local environment = Scene("environment")
    local parts, cells = {}, {}
    local row = UI.Frame(environment)
    row:SetPoint("TOPLEFT", 60, -270)
    row:SetSize(440, 44)
    for n = 1, 10 do cells[n] = Sample(row, 40, ICONS[1 + n % 4], (n - 1) * 44, 0) end
    parts[1] = { frame = row, policy = { mode = "living", full = 1, rest = 0, quiet = 0.35, primary = true } }
    for i, spec in ipairs({ { "You", 30, 130 }, { "Target", 370, 130 }, { "Gold", 370, 24 } }) do
        parts[i + 1] = { frame = Box(environment, spec[2], spec[3], 160, 36, spec[1]),
            policy = { mode = "living", full = 1, rest = 0, quiet = 0.45, primary = i < 3 } }
    end
    local where = Label(environment, "", 16, 16, "sectionTitle", nil, 200)
    where:SetHeight(24)
    local function Present(name, seconds)
        local facts = { combat = name == "battle", resting = name == "sanctuary", place = name == "delve" and "dungeon" or "none" }
        where:SetText(X.Context.NAMES[name])
        for _, part in ipairs(parts) do
            local alpha = X.Presence.Alpha(part.policy, { combat = facts.combat, facts = facts })
            M.Play(part.frame, "presence", { from = part.frame:GetAlpha(), to = alpha, duration = seconds, ease = "inout",
                apply = function(f, v) f:SetAlpha(v) end })
        end
        for _, cell in ipairs(cells) do
            R.ActionBarLight.Paint(cell.twichSocket, name, 0)
            cell.light:SetState(name == "battle" and "engaged" or "dormant", seconds)
        end
    end

    local function Options(extra)
        local color
        if state.color ~= "own" then local r, g, b = X.Light(state.color) color = { r, g, b } end
        local o = { color = color, scale = state.scale, intensity = state.intensity, duration = state.duration }
        for key, value in pairs(extra) do o[key] = value end
        return o
    end
    local function Stop()
        for _, handle in ipairs(running) do F.Cancel(handle) end
        F.CancelAll()
        wipe(running)
        if ticker then ticker:Cancel() ticker = nil end
    end
    local said = ""
    local function Report()
        local s = F.Stats()
        local tweens = M.Count()
        diagnostics:SetText(("Sprites in use %d (most at once %d, made %d)  ·  effects held back by the budget %d  ·  tweens running %d%s")
            :format(s.inUse, s.peak, s.made, s.budget, tweens, said ~= "" and ("\n" .. said) or ""))
    end
    local Play
    local function Track(id, extra)
        local handle, why = F.Play(id, Options(extra))
        if handle then
            running[#running + 1] = handle
            if state.speed ~= 1 then F.Rate(handle, state.speed) end
        elseif why ~= "off" or kit.Still() then
            said = kit.Still() or ("Not played: " .. tostring(why))
        end
        return handle
    end
    local function Again() if state.loop and p:IsVisible() then C_Timer.After(0.4, Play) end end
    function Play()
        Stop()
        local standing = F.StandIn(state.effect)
        said = standing[1] and ("Stand-in art: " .. table.concat(standing, ", ") .. ".") or ""
        local effect = state.effect
        if effect == "ready" then
            for i, entry in ipairs(readyCells) do
                entry.cell.light:Flash("ready")
                if entry.recipe then Track(entry.recipe, { at = "stage.ready" .. i }) end
            end
            said = "Stand-in art: ring, glow, ember and dust are borrowed Echoes art."
            if state.loop then ticker = C_Timer.NewTicker(1.6, function() if p:IsVisible() then Play() end end) end
        elseif effect == "coins" then
            Track("coins", { from = "stage.loot", to = "stage.gold", unit = 40, key = "stage",
                onArrive = function()
                    local before = held
                    held = held + 250000
                    M.Number(money, "count", before, held, 0.5, function(v) money:SetText(C.CoinText(v)) end)
                end, onDone = function(done) if done then Again() end end })
        elseif effect == "orb" then
            Track("orb", { from = "stage.unit1", to = "stage.unit2", chain = { "stage.unit3", "stage.unit1" }, unit = 40,
                onDone = function(done) if done then said = "Arrived, and chained on to the next." end end })
            if state.loop then ticker = C_Timer.NewTicker(4, function() if p:IsVisible() then Play() end end) end
        elseif effect == "ability" then
            Track("ability", { at = "stage.ability", onStart = function() button.light:Flash("pressed") end,
                onDone = function(done) if done then button.light:Flash("ready") Again() end end })
        elseif effect == "progress" then
            local from = progressed
            local to = from >= 0.85 and 0.35 or from + 0.2
            Track("progress", { from = "stage.kill", to = "stage.xp", unit = 40, key = "stage",
                onArrive = function()
                    progressed = to
                    M.Play(bar, "fill", { from = from, to = to, duration = 0.6, ease = "out", apply = function(_, v) Fill(v) end })
                end, onDone = function(done) if done then Again() end end })
        else
            step = 0
            local function Next()
                step = step % #PRESENTATIONS + 1
                Present(PRESENTATIONS[step], 0.6 * state.duration / state.speed)
                if step == #PRESENTATIONS and not state.loop and ticker then ticker:Cancel() ticker = nil end
            end
            Next()
            ticker = C_Timer.NewTicker(1.5 / state.speed, function() if p:IsVisible() then Next() end end)
        end
        Report()
    end

    local function Show()
        for id, f in pairs(scenes) do f:SetShown(id == state.effect) end
        light:SetShown(state.background == "light")
    end
    local drop = C.Dropdown(UI.Context(), p, 300, SCENES, state.effect, function(v) state.effect = v Stop() Show() Play() end)
    drop:SetPoint("TOPLEFT", 0, 0)
    Button(p, 312, 0, "Play", 76, Play)
    local paused = false
    Button(p, 396, 0, "Pause", 76, function()
        paused = not paused
        for _, handle in ipairs(running) do F.Pause(handle, paused) end
        Report()
    end)
    Button(p, 480, 0, "Restart", 88, function() paused = false Play() end)
    Toggle(p, 588, 4, "Loop", state.loop, function(v) state.loop = v if v then Play() else Stop() end end)

    local column = 576
    local function Setting(y, label, entries, value, pick)
        Label(p, label, column, y, "controlLabel", nil, 260):SetHeight(18)
        return Choice(p, column, y + 20, 264, entries, value, pick)
    end
    Setting(44, "Speed", { { value = 1, label = "1x" }, { value = 0.5, label = "half" }, { value = 0.25, label = "quarter" } },
        state.speed, function(v) state.speed = v for _, h in ipairs(running) do F.Rate(h, v) end end)
    Setting(104, "Intensity", { { value = 0.6, label = "low" }, { value = 1, label = "normal" }, { value = 1.4, label = "high" } },
        state.intensity, function(v) state.intensity = v Play() end)
    Setting(164, "Duration", { { value = 0.6, label = "short" }, { value = 1, label = "normal" }, { value = 1.6, label = "long" } },
        state.duration, function(v) state.duration = v Play() end)
    Setting(224, "Scale", { { value = 0.75, label = "small" }, { value = 1, label = "normal" }, { value = 1.5, label = "large" } },
        state.scale, function(v) state.scale = v Play() end)
    Label(p, "Color", column, 284, "controlLabel", nil, 260):SetHeight(18)
    local colors = C.Dropdown(UI.Context(), p, 264, { { value = "own", label = "Its own" }, { value = "champagne", label = "Champagne" },
        { value = "forged", label = "Blue" }, { value = "ember", label = "Ember" }, { value = "jade", label = "Jade" } }, state.color,
        function(v) state.color = v Play() end)
    colors:SetPoint("TOPLEFT", column, -304)
    Setting(344, "Background", { { value = "dark", label = "Dark" }, { value = "light", label = "Light" } }, state.background,
        function(v) state.background = v Show() end)

    local out
    Button(p, column, 414, "Stress: ten at once", 264, function()
        Stop()
        state.effect = "ability" drop:SetValue("ability") Show()
        local before = F.Stats().budget
        local clock = debugprofilestop and debugprofilestop()
        local played = 0
        for _ = 1, 10 do if Track("ability", { at = "stage.ability" }) then played = played + 1 end end
        said = ("Ten asked for: %d played, %d held back by the preset%s."):format(played, F.Stats().budget - before,
            clock and (", %.2f ms to start them"):format(debugprofilestop() - clock) or "")
        Report()
    end)
    Button(p, column, 450, "Export settings", 264, function()
        local text = ("recipe=%s speed=%s intensity=%s duration=%s scale=%s color=%s preset=%s"):format(state.effect,
            state.speed, state.intensity, state.duration, state.scale, state.color, X.Resolve().preset)
        if not out then
            out = C.TextArea(UI.Context(), p, 560, 52, text)
            out:SetPoint("TOPLEFT", 0, -446)
        end
        out.input:SetText(text)
        out:Show()
    end)

    Show()
    p.refresh = function()
        Show()
        if not meter then meter = C_Timer.NewTicker(0.25, function() if p:IsVisible() then Report() end end) end
        Play()
    end
    p:HookScript("OnHide", function()
        Stop()
        if meter then meter:Cancel() meter = nil end
    end)
end

TL.LivingForge.pages.stage = Build
