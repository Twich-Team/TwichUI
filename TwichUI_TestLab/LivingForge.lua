-- Design Studio page "Living Forge" (/tui dev design): the heating button borders with their thickness and heat choices,
-- the light states, movement, surroundings, sound, presets and travelling effects, on samples only. Nothing here reads
-- or changes combat, and leaving the page puts the player's own settings back.
local R = TwichUI
local TL = R.TestLab
local D, C = R.DesignTheme, R.DesignComponents
TL.LivingForge = {}
local X, M, K, A, F, N, P   -- bound when the page is built: a harness without them still gets the Studio

local ctx
local UI = {}
function UI.Context() return ctx end
function UI.Text(parent, text, role, color)
    local fs = C.Text(ctx, parent, role or "body", text or "", color)
    fs:SetJustifyH("LEFT")
    return fs
end
function UI.Frame(parent) return C.Frame(ctx, "Frame", parent) end
function UI.Panel(parent, w, h)
    local f = C.Panel(ctx, parent, false, nil, "panel")
    f:SetSize(w, h)
    return f
end
function UI.Fill(parent, role, alpha, layer) return C.Fill(ctx, parent, role, alpha, layer) end
function UI.Button(parent, label, width, click) return C.Button(ctx, parent, label, width, nil, click, 28) end

local OWNER = "studio.forge"
local ICONS = { "Interface\\Icons\\Spell_Holy_FlashHeal", "Interface\\Icons\\Spell_Holy_PowerWordShield",
    "Interface\\Icons\\Spell_Holy_Renew", "Interface\\Icons\\Spell_Holy_PrayerOfHealing02" }
local view = { page = "borders", preset = "refined", reduced = false, strength = 100, easing = "smooth", duration = 600,
    sound = nil, facts = { combat = false, resting = true, place = "none", target = false, mounted = false }, over = false }
local pages, panel = {}, nil
local lights = {}

local function Label(parent, text, x, y, role, color, width)
    local fs = UI.Text(parent, text, role or "body", color)
    fs:SetPoint("TOPLEFT", x, -y)
    fs:SetWidth(width or 640)
    fs:SetHeight(18)
    if width then fs:SetWordWrap(true) fs:SetHeight(64) fs:SetJustifyV("TOP") end
    fs:SetText(text or "")   -- measured again in the role's own face
    return fs
end

-- A button to look at: the same socket, icon and light an action button gets.
local function Sample(parent, size, icon, x, y, weight, heat)
    local cell = R.ActionBarLook.Cell(parent)
    cell:SetSize(size, size)
    cell:SetPoint("TOPLEFT", x, -y)
    local v = {}
    for key, value in pairs(R.ActionBars.Values("bar1")) do v[key] = value end
    v.size, v.trimWeight, v.heat = size, weight or v.trimWeight, heat or v.heat
    R.ActionBarLook.Fit(cell, v)
    cell.icon:SetTexture(icon or ICONS[1])
    cell.light = C.Illumination(cell, cell.icon, { weight = v.trimWeight, style = v.heat })
    lights[#lights + 1] = cell.light
    return cell
end

local function Choice(parent, x, y, width, entries, value, pick)
    local control = C.Segmented(UI.Context(), parent, width, entries, value, pick, { height = 28 })
    control:SetPoint("TOPLEFT", x, -y)
    return control
end
local function Toggle(parent, x, y, label, value, changed)
    local check = C.Check(UI.Context(), parent, label, value, changed)
    check:SetPoint("TOPLEFT", x, -y)
    return check
end
local function Button(parent, x, y, label, width, click)
    local button = UI.Button(parent, label, width, click)
    button:SetPoint("TOPLEFT", x, -y)
    return button
end

---------------------------------------------------------------------------
-- Borders: thickness against heat, on buttons at the size the bars use
---------------------------------------------------------------------------
local STATES = { { "dormant", "Cold" }, { "hover", "Over" }, { "selected", "On" }, { "pressed", "Press" } }
pages.borders = function(p)
    Label(p, "Point at any button to heat it. Rows are border thickness, columns are how the metal takes the heat. On the Action Bars page: Border thickness and Heat.", 0, 0, "supporting", "supportText", 840)
    local size = R.ActionBars.Values("bar1").size
    local step, all = size + 6, {}
    for col, heat in ipairs(C.HEAT_STYLE_ORDER) do
        Label(p, C.HEAT_STYLES[heat].name, 130 + (col - 1) * 240, 70, "controlLabel", nil, nil)
    end
    for row, weight in ipairs(C.TRIM_WEIGHT_ORDER) do
        local y = 100 + (row - 1) * (step + 40)
        Label(p, C.TRIM_WEIGHTS[weight].name, 0, y + size / 2 - 8, "controlLabel")
        for col, heat in ipairs(C.HEAT_STYLE_ORDER) do
            for n, state in ipairs(STATES) do
                local cell = Sample(p, size, ICONS[n], 130 + (col - 1) * 240 + (n - 1) * step, y, weight, heat)
                cell.held = state[1]
                cell.light:SetState(state[1], 0)
                cell:EnableMouse(true)
                cell:SetScript("OnEnter", function(self) self.light:SetState("hover") end)
                cell:SetScript("OnLeave", function(self) self.light:SetState(self.held) end)
                all[#all + 1] = cell
                if row == 1 and col == 1 then Label(p, state[2], 130 + (n - 1) * step - 2, y + size + 4, "supporting", "supportText", nil):SetWidth(step) end
            end
        end
    end
    local y = 100 + 3 * (step + 40) + 8
    local function All(state) for _, cell in ipairs(all) do cell.light:SetState(state or cell.held) end end
    Button(p, 0, y, "Cool all", 120, function() All("dormant") end)
    Button(p, 130, y, "Heat red", 120, function() All("hover") end)
    Button(p, 260, y, "Heat blue", 120, function() All("selected") end)
    Button(p, 390, y, "Flash ready", 120, function() for _, cell in ipairs(all) do cell.light:Flash("ready") end end)
    Button(p, 520, y, "As before", 120, function() All(nil) end)
end

---------------------------------------------------------------------------
-- Materials
---------------------------------------------------------------------------
pages.materials = function(p)
    Label(p, "Each state at 40 and 64: the metal itself heats and cools.", 0, 0, "supporting", "supportText")
    local samples = {}
    for i, name in ipairs(C.LIGHT_ORDER) do
        local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
        local x, y = col * 210, 34 + row * 110
        Label(p, name:gsub("^%l", string.upper), x, y, "controlLabel")
        samples[name] = { Sample(p, 40, ICONS[1 + i % 4], x, y + 28), Sample(p, 64, ICONS[1 + i % 4], x + 56, y + 28) }
        for _, cell in ipairs(samples[name]) do cell.light:SetState(name, 0) end
    end
    Label(p, "Compare", 0, 374, "sectionTitle")
    Label(p, "Resting", 0, 408, "supporting", "supportText")
    Label(p, "Illuminated", 200, 408, "supporting", "supportText")
    local rest, lit = {}, {}
    for i = 1, 4 do
        rest[i] = Sample(p, 40, ICONS[i], (i - 1) * 44, 434)
        lit[i] = Sample(p, 40, ICONS[i], 200 + (i - 1) * 44, 434)
        lit[i].light:SetState("engaged", 0)
    end
    Button(p, 420, 438, "Sweep light", 130, function()
        for i = 1, 4 do
            lit[i].flash = lit[i].flash or C.CooldownFlash(lit[i], lit[i].icon)
            lit[i].flash:Play(true, 40)
        end
    end)
    Button(p, 560, 438, "Flash: ready", 120, function() for i = 1, 4 do lit[i].light:Flash("ready") end end)
    Button(p, 690, 438, "Cross-fade", 120, function()
        view.crossed = not view.crossed
        for i = 1, 4 do lit[i].light:SetState(view.crossed and "focused" or "engaged", view.duration / 1000) end
    end)
end

---------------------------------------------------------------------------
-- Movement
---------------------------------------------------------------------------
pages.motion = function(p)
    Label(p, "Easing", 0, 4, "controlLabel")
    Choice(p, 90, 0, 700, { { value = "linear", label = "Linear" }, { value = "in", label = "In" }, { value = "out", label = "Out" },
        { value = "inout", label = "In-out" }, { value = "smooth", label = "Smooth" }, { value = "overshoot", label = "Overshoot" },
        { value = "spring", label = "Spring" } }, view.easing, function(v) view.easing = v end)
    Label(p, "Duration", 0, 40, "controlLabel")
    Choice(p, 90, 36, 480, { { value = 80, label = "80 ms" }, { value = 140, label = "140" }, { value = 300, label = "300" },
        { value = 600, label = "600" }, { value = 1000, label = "1000" } }, view.duration, function(v) view.duration = v end)
    local track = UI.Panel(p, 840, 90)
    track:SetPoint("TOPLEFT", 0, -84)
    local dot = Sample(track, 40, ICONS[1], 16, 24)
    local fill = UI.Fill(track, "accentText", 0.9, "ARTWORK")
    fill:ClearAllPoints() fill:SetPoint("BOTTOMLEFT", 16, 10) fill:SetSize(1, 3)
    local function Run(channel, from, to, apply, moves)
        M.Play(dot, channel, { from = from, to = to, duration = view.duration / 1000, ease = view.easing, moves = moves, apply = apply })
    end
    local moves = {
        { "Fade", function() Run("fade", 0, 1, function(_, v) dot:SetAlpha(v) end) end },
        { "Move", function() Run("move", 0, 740, function(_, v) dot:SetPoint("TOPLEFT", 16 + v, -24) end, true) end },
        { "Scale", function() Run("scale", 0.6, 1, function(_, v) dot.icon:SetScale(v) end, true) end },
        { "Color", function() dot.light:SetState("dormant", 0) dot.light:SetState("focused", view.duration / 1000) end },
        { "Press", function() dot.light:Flash("pressed") end },
        { "Ready", function() dot.light:Flash("ready") end },
        { "Pulse", function() M.Play(dot, "pulse", { from = 0, to = 1, duration = view.duration / 1000, ease = "there",
            apply = function(_, v) dot:SetAlpha(1 - 0.6 * v) end }) end },
        { "Shimmer", function() dot.flash = dot.flash or C.CooldownFlash(dot, dot.icon) dot.flash:Play(true, 40) end },
        { "Progress", function() Run("fill", 1, 808, function(_, v) fill:SetWidth(v) end) end },
        { "Ripple", function() local x, y = dot:GetCenter() local s = dot:GetEffectiveScale() / UIParent:GetEffectiveScale()
            F.Highlight({ x = x * s, y = y * s, width = 56 * s, height = 56 * s }) end },
    }
    for i, m in ipairs(moves) do Button(p, (i - 1) % 8 * 105, 190 + math.floor((i - 1) / 8) * 34, m[1], 98, m[2]) end
    Label(p, "Reduced motion (on the Presets page) skips anything that travels or grows.", 0, 262, "supporting", "supportText")
end

---------------------------------------------------------------------------
-- Surroundings (simulated)
---------------------------------------------------------------------------
pages.context = function(p)
    Label(p, "Simulated. These switches change this preview only, never what the game or your bars believe.", 0, 0, "supporting", "warning")
    local bars = {}
    local out = Label(p, "", 0, 200, "sectionTitle")
    local why = Label(p, "", 0, 232, "body", "supportText", 700)
    local function Refresh(seconds)
        local f = view.facts
        local state = K.Resolve(f)
        out:SetText(K.NAMES[state.presentation] .. (view.peril and "  (a look only: no fact sets it in game)" or ""))
        local reasons = {}
        for i, bar in ipairs(bars) do
            local alpha, reason = P.Alpha({ mode = "living", full = 1, rest = 0, quiet = 0.35, primary = i == 1 },
                { combat = state.combat, over = view.over, facts = f })
            reasons[#reasons + 1] = ("%s bar: %d%% (%s)"):format(i == 1 and "Main" or "Second", math.floor(alpha * 100 + 0.5), reason)
            local from = bar.holder:GetAlpha()
            M.Play(bar.holder, "presence", { from = from, to = alpha, duration = seconds or 0.6, ease = "inout",
                apply = function(h, v) h:SetAlpha(v) end })
            local material = R.ActionBarLight.MATERIAL[state.presentation] or 1
            for _, cell in ipairs(bar.cells) do
                cell.twichSocket:SetVertexColor(material, material, material)
                cell.light:SetState(view.peril and i == 1 and "warning" or state.combat and "neutral" or "dormant")
            end
        end
        why:SetText(table.concat(reasons, "\n"))
    end
    local function Fact(x, y, label, key, on, off)
        Toggle(p, x, y, label, view.facts[key] == on, function(v) view.facts[key] = v and on or off Refresh() end)
    end
    Fact(0, 30, "Resting", "resting", true, false)
    Fact(180, 30, "In combat", "combat", true, false)
    Fact(360, 30, "In a dungeon", "place", "dungeon", "none")
    Fact(540, 30, "Target", "target", true, false)
    Fact(720, 30, "Mounted", "mounted", true, false)
    Toggle(p, 0, 66, "Pointer over the bar", view.over, function(v) view.over = v Refresh(0.12) end)
    Toggle(p, 260, 66, "Peril look", view.peril, function(v) view.peril = v Refresh() end)
    for i = 1, 2 do
        local holder = UI.Frame(p)
        holder:SetPoint("TOPLEFT", 0, -(96 + (i - 1) * 48))
        holder:SetSize(560, 44)
        local bar = { holder = holder, cells = {} }
        for n = 1, 12 do bar.cells[n] = Sample(holder, 40, ICONS[1 + n % 4], (n - 1) * 44, 0) end
        bars[i] = bar
    end
    p.refresh = function() Refresh(0) end
end

---------------------------------------------------------------------------
-- Sound
---------------------------------------------------------------------------
pages.sound = function(p)
    Label(p, "No new sound files yet: interface clicks are the approved set; gameplay categories play whichever sound you pick.", 0, 0, "supporting", "supportText")
    local result = Label(p, "", 0, 300, "body", "supportText", 700)
    local function Say(category, sound)
        local ok, why = A.Play(category, sound)
        result:SetText(ok and (category .. ": played") or (category .. ": held back (" .. tostring(why) .. ")"))
    end
    Label(p, "Interface", 0, 34, "controlLabel")
    for i, c in ipairs({ "click", "selection", "confirm", "cancel", "error" }) do
        Button(p, (i - 1) * 130, 60, c, 120, function() Say(c) end)
    end
    Label(p, "Gameplay", 0, 108, "controlLabel")
    local entries = {}
    for i, choice in ipairs(R:SoundChoices(nil)) do entries[i] = { value = choice[1], label = choice[2] } end
    view.sound = view.sound or entries[1] and entries[1].value
    local drop = C.Dropdown(UI.Context(), p, 320, entries, view.sound, function(v) view.sound = v end)
    drop:SetPoint("TOPLEFT", 0, -134)
    for i, c in ipairs({ "ready", "proc", "warning", "reward", "currency", "item", "progress", "notification" }) do
        Button(p, ((i - 1) % 4) * 130, 180 + math.floor((i - 1) / 4) * 36, c, 120, function() Say(c, view.sound) end)
    end
    Label(p, "Press one quickly several times to hear the gap. Competitive keeps only proc, warning and notification.", 0, 258, "supporting", "supportText")
end

---------------------------------------------------------------------------
-- Presets
---------------------------------------------------------------------------
pages.presets = function(p)
    Label(p, "The same moment under each preset. The choice here is a preview and is dropped when you leave.", 0, 0, "supporting", "supportText")
    local rows = {}
    for i, id in ipairs({ "competitive", "refined", "cinematic" }) do
        local y = 40 + (i - 1) * 92
        Label(p, X.PRESETS[id].name, 0, y + 10, "controlLabel")
        local cells = {}
        for n = 1, 4 do
            cells[n] = Sample(p, 40, ICONS[n], 140 + (n - 1) * 44, y)
            cells[n].light.preview = X.Compose(nil, id, view.reduced)
        end
        local note = X.PRESETS[id]
        Label(p, ("light %d%%  ·  up to %d effects, %d particles, %d travelling  ·  %s sounds"):format(note.illumination * 100,
            note.effects, note.particles, note.travel, note.sounds), 340, y + 10, "supporting", "supportText")
        rows[i] = { id = id, cells = cells }
    end
    Button(p, 0, 330, "Play the moment", 180, function()
        for _, row in ipairs(rows) do
            for n, cell in ipairs(row.cells) do
                cell.light.preview = X.Compose(nil, row.id, view.reduced)
                cell.light:Flash(n == 1 and "pressed" or n == 2 and "ready" or n == 3 and "warning" or "success")
            end
        end
    end)
    Toggle(p, 200, 334, "Reduced motion", view.reduced, function(v) view.reduced = v X.Preview(view.preset, v) end)
    Label(p, "Preset used by the other pages", 0, 376, "controlLabel")
    Choice(p, 260, 372, 420, { { value = "competitive", label = "Competitive" }, { value = "refined", label = "Refined" },
        { value = "cinematic", label = "Cinematic" } }, view.preset, function(v) view.preset = v X.Preview(v, view.reduced) end)
end

---------------------------------------------------------------------------
-- Travelling effects
---------------------------------------------------------------------------
pages.travel = function(p)
    Label(p, "Infrastructure only: a neutral spark from one named place to another. Gold, experience and healing come later.", 0, 0, "supporting", "supportText")
    local source, dest = Sample(p, 56, "Interface\\Icons\\INV_Misc_Coin_01", 40, 260), Sample(p, 56, "Interface\\Icons\\INV_Misc_Bag_08", 800, 60)
    Label(p, "Source", 40, 322, "supporting", "supportText")
    Label(p, "Destination", 800, 122, "supporting", "supportText")
    N.Register("studio.source", { owner = OWNER, frame = source })
    N.Register("studio.destination", { owner = OWNER, frame = dest })
    local result = Label(p, "", 0, 420, "body", "supportText", 700)
    local function Send(to, fallback, lift)
        local handle, why = F.Travel({ from = "studio.source", to = to, fallback = fallback, lift = lift,
            onArrive = function(at) result:SetText("Arrived at " .. at) dest.light:Flash("ready") end })
        if not handle then result:SetText("Not travelling: " .. tostring(why)) end
    end
    Button(p, 0, 370, "Curved", 110, function() Send("studio.destination") end)
    Button(p, 120, 370, "Straight", 110, function() Send("studio.destination", nil, 0) end)
    Button(p, 240, 370, "Five at once", 130, function() for i = 1, 5 do Send("studio.destination", nil, i * 0.08) end end)
    Button(p, 380, 370, "Missing, with fallback", 200, function() Send("datatext.nothing", { "studio.destination" }) end)
    Button(p, 590, 370, "Missing", 110, function() Send("datatext.nothing") end)
end

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
local ORDER = { { value = "borders", label = "Borders" }, { value = "materials", label = "States" }, { value = "motion", label = "Movement" },
    { value = "context", label = "Surroundings" }, { value = "sound", label = "Sound" }, { value = "presets", label = "Presets" },
    { value = "travel", label = "Travelling" } }
local HEIGHT = 560

local function Show(page)
    view.page = page
    M.StopAll()
    F.CancelAll()
    if not panel.pages[page] then
        local p = UI.Frame(panel)
        p:SetPoint("TOPLEFT", 0, -52)
        p:SetPoint("BOTTOMRIGHT", 0, 0)
        panel.pages[page] = p
        pages[page](p)
    end
    for id, p in pairs(panel.pages) do p:SetShown(id == page) end
    if panel.pages[page].refresh then panel.pages[page].refresh() end
end

local function Enter()
    X.Preview(view.preset, view.reduced)
    F.Raise("FULLSCREEN_DIALOG")
    Show(view.page)
end
local function Leave()
    M.StopAll()
    F.CancelAll()
    F.Raise()
    N.Release(OWNER)
    X.Preview()
    if panel.pages.travel then   -- its anchors are made again with the page
        panel.pages.travel:Hide()
        panel.pages.travel = nil
    end
end

-- The Studio's builder: fills `root` and says how tall it is.
function TL.LivingForge.Build(studio, root)
    ctx, panel = studio, root
    X = R.Experience
    if not (X and R.ActionBarLook and R.ActionBars) then
        UI.Text(root, "The Living Forge is not loaded here.", "body"):SetPoint("TOPLEFT")
        return 40
    end
    M, K, A, F, N, P = X.Motion, X.Context, X.Audio, X.Effects, X.Anchors, X.Presence
    panel.pages = {}
    local tabs = C.Tabs(ctx, panel, 840, ORDER, view.page, Show)
    tabs:SetPoint("TOPLEFT")
    panel.tabs = tabs
    root:HookScript("OnShow", Enter)
    root:HookScript("OnHide", Leave)
    Enter()
    return HEIGHT
end
function TL.LivingForge.Show(page) panel.tabs:SetValue(page) Show(page) end
