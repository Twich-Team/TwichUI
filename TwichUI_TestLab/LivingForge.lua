-- Design Studio page "Living Forge" (/tui dev design): the button highlights and glows, the light states, movement, surroundings, sound, presets and travelling effects, on samples only. Nothing here reads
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
-- The effects layer goes over the Studio while it is open: the window is in FULLSCREEN_DIALOG and comes to the front when
-- clicked, which hid everything that travelled in the same strata.
local OVER_STUDIO = "TOOLTIP"
local AUTO = 1.6   -- seconds between the travelling sample's own sparks
local ICONS = { "Interface\\Icons\\Spell_Holy_FlashHeal", "Interface\\Icons\\Spell_Holy_PowerWordShield",
    "Interface\\Icons\\Spell_Holy_Renew", "Interface\\Icons\\Spell_Holy_PrayerOfHealing02" }
local view = { page = "stage", preset = "refined", reduced = false, strength = 100, easing = "smooth", duration = 600,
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

-- Why nothing can travel or grow right now, in words, or nil. The gallery says so rather than sit still.
local function Still()
    local v = X.Resolve()
    if v.reduced then return "Reduced motion is on, so nothing travels or grows (Presets page, or TwichUI's Appearance settings)." end
    if v.preset == "competitive" then return "The Competitive preset has no travelling effects. Pick Refined or Cinematic on the Presets page." end
    if not v.decorative then return "Decorative effects are turned off, so nothing travels." end
    if v.travel == 0 then return "Particles are set to none, so nothing travels." end
end

-- A button to look at: the same socket, icon and light an action button gets.
local function Sample(parent, size, icon, x, y, weight)
    local cell = R.ActionBarLook.Cell(parent)
    cell:SetSize(size, size)
    cell:SetPoint("TOPLEFT", x, -y)
    local v = {}
    for key, value in pairs(R.ActionBars.Values("bar1")) do v[key] = value end
    v.size = size
    v.trimWeight = weight or v.trimWeight
    R.ActionBarLook.Fit(cell, v)
    cell.icon:SetTexture(icon or ICONS[1])
    cell.light = C.Illumination(cell, cell.icon, { kind = v.frame, weight = v.trimWeight })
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
-- Highlights: every way a button asks for attention, drawn by the bars' own glow code on real buttons
---------------------------------------------------------------------------
local GLOW_OWNER = "studio.highlights"
local COLORS = { gold = "ffffd36a", red = "ffff5a2a", blue = "ff4fa3ff", jade = "ff5fd08f", violet = "ff9b8ceb" }
view.glowColor, view.glowMotion = "gold", "moving"
pages.highlights = function(p)
    local G, BG, Catalog = R.BarGlowDraw, R.BarGlows, R.BarGlowCatalog
    local size = R.ActionBars.Values("bar1").size
    local looks, kinds = {}, {}
    local function Row(x, y, label, n)
        local cell = Sample(p, size, ICONS[1 + n % 4], x + 28, y)
        local text = Label(p, label, x, y + size + 6, "supporting", "supportText", 100)
        text:SetHeight(34)
        return cell
    end
    local function Paint()
        for _, entry in ipairs(looks) do
            G.Request(GLOW_OWNER, entry.cell, { look = entry.look, color = COLORS[view.glowColor], opacity = 100, size = 100,
                speed = 100, motion = view.glowMotion, thickness = 2 })
        end
        for _, entry in ipairs(kinds) do G.Request(GLOW_OWNER, entry.cell, entry.style) end
    end
    Label(p, "Glow styles (procs and Action Bar Glows can use each of them)", 0, 0, "controlLabel")
    Choice(p, 0, 28, 420, { { value = "gold", label = "Gold" }, { value = "red", label = "Red" }, { value = "blue", label = "Blue" },
        { value = "jade", label = "Jade" }, { value = "violet", label = "Violet" } }, view.glowColor, function(v) view.glowColor = v Paint() end)
    Choice(p, 440, 28, 360, { { value = "moving", label = "Moving" }, { value = "breathing", label = "Breathing" },
        { value = "still", label = "Still" } }, view.glowMotion, function(v) view.glowMotion = v Paint() end)
    for i, look in ipairs({ "proc", "ants", "soft", "pixel" }) do
        local name
        for _, choice in ipairs(BG and BG.LOOKS or {}) do if choice[1] == look then name = choice[2] end end
        looks[#looks + 1] = { look = look, cell = Row((i - 1) * 105, 76, name or look, i) }
    end
    Label(p, "Action Bar Glows, as each kind ships", 0, 168, "controlLabel")
    local n = 0
    for _, kind in ipairs(Catalog and Catalog.TYPE_ORDER or {}) do
        local default = BG and BG.TYPE_DEFAULTS[kind]
        if default and n < 8 then
            kinds[#kinds + 1] = { style = default, cell = Row(n * 105, 200, Catalog.TYPE_INFO[kind].label, n) }
            n = n + 1
        end
    end
    Label(p, "The button's own states", 0, 296, "controlLabel")
    local hover, checked, pressed = Row(0, 328, "Pointer", 1), Row(105, 328, "Checked", 2), Row(210, 328, "Pressed", 3)
    local cooled, shimmer, pulse = Row(315, 328, "Ready: glow", 4), Row(420, 328, "Ready: shimmer", 1), Row(525, 328, "Ready: pulse", 2)
    local cooling = Row(630, 328, "On cooldown", 3)
    local COLD = R.ActionBarLight and R.ActionBarLight.COLD
    if COLD then cooling.twichSocket:SetVertexColor(COLD[1], COLD[2], COLD[3]) end
    hover.light:SetState("hover", 0)
    checked.light:SetState("selected", 0)
    local flashes = {}
    local function Band(cell, moving)
        flashes[cell] = flashes[cell] or C.CooldownFlash(cell, cell.icon)
        flashes[cell]:Play(moving, size)
    end
    Button(p, 0, 420, "Play press and ready", 190, function()
        pressed.light:Flash("pressed")
        cooled.light:Flash("ready")
        Band(shimmer, true)
        Band(pulse, false)
    end)
    Label(p, "Border thickness: resting, then glowing (Settings > Action Bars)", 0, 462, "controlLabel")
    for i, key in ipairs(C.TRIM_WEIGHT_ORDER) do
        local x = (i - 1) * 210
        Sample(p, size, ICONS[1 + i % 4], x, 490, key)
        Sample(p, size, ICONS[1 + i % 4], x + size + 6, 490, key).light:SetState("hover", 0)
        Label(p, C.TRIM_WEIGHTS[key].name, x + 2 * size + 18, 490 + size / 2 - 9, "supporting", "supportText", 90):SetHeight(18)
    end
    p.refresh = Paint
    p:HookScript("OnHide", function() G.ReleaseOwner(GLOW_OWNER) end)
end

---------------------------------------------------------------------------
-- Materials
---------------------------------------------------------------------------
pages.materials = function(p)
    Label(p, "Each state at 40 and 64: the trim itself changes color. Same art, same thickness.", 0, 0, "supporting", "supportText")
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
    local note = Label(p, "", 0, 262, "supporting", "warning", 800)
    p.refresh = function()
        note:SetText(X.Resolve().reduced and Still() or "Press a button to play it. Reduced motion skips anything that travels or grows.")
    end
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
        if not handle then
            result:SetText(Still() or why == "budget" and ("Not travelling: " .. X.Resolve().travel .. " are already in flight, the most this preset allows.")
                or "Not travelling: " .. tostring(why))
        end
    end
    Button(p, 0, 370, "Curved", 110, function() Send("studio.destination") end)
    Button(p, 120, 370, "Straight", 110, function() Send("studio.destination", nil, 0) end)
    Button(p, 240, 370, "Five at once", 130, function() for i = 1, 5 do Send("studio.destination", nil, i * 0.08) end end)
    Button(p, 380, 370, "Missing, with fallback", 200, function() Send("datatext.nothing", { "studio.destination" }) end)
    Button(p, 590, 370, "Missing", 110, function() Send("datatext.nothing") end)
    -- it moves by itself while the page is open, so there is never anything to guess at
    local ticker
    local function Play()
        local why = Still()
        if why then result:SetText(why) return end
        Send("studio.destination")
    end
    local function Run(on)
        if ticker then ticker:Cancel() ticker = nil end
        if on then ticker = C_Timer.NewTicker(AUTO, Play) end
    end
    p:HookScript("OnShow", function() Run(true) end)
    p:HookScript("OnHide", function() Run(false) end)
    p.refresh = function()
        if not ticker then Run(true) end
        Play()
    end
end

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
TL.LivingForge.pages = pages
TL.LivingForge.kit = { UI = UI, Label = Label, Sample = Sample, Button = Button, Choice = Choice, Toggle = Toggle, ICONS = ICONS,
    Still = function() return Still() end }
local ORDER = { { value = "stage", label = "Stage" }, { value = "highlights", label = "Highlights" }, { value = "materials", label = "States" }, { value = "motion", label = "Movement" },
    { value = "context", label = "Surroundings" }, { value = "sound", label = "Sound" }, { value = "presets", label = "Presets" },
    { value = "travel", label = "Travelling" } }
local HEIGHT = 560

local function Show(page)
    page = pages[page] and page or "highlights"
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
    F.Raise(OVER_STUDIO)
    Show(view.page)
end
local function Leave()
    if R.BarGlowDraw then R.BarGlowDraw.ReleaseOwner("studio.highlights") end
    M.StopAll()
    F.CancelAll()
    F.Raise()
    N.Release(OWNER)
    N.Release("studio.stage")
    X.Preview()
    for _, id in ipairs({ "travel", "stage" }) do   -- their anchors are made again with the page
        if panel.pages[id] then
            panel.pages[id]:Hide()
            panel.pages[id] = nil
        end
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
