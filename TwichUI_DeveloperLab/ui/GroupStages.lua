-- TwichUI Developer Lab: stages for the healer, group, action bar and Auraweave adapters. Each draws with the
-- feature's own renderer where it has one.
local R = TwichUI
local DL = R.DevLab
local UI = DL.UI

local function Party(stage, parent)
    stage.party = UI.Party.Create(stage, parent:GetWidth() - 24, 62, 5)
    stage.party:SetPoint("TOP", 0, -12)
end
local function PowerNote(run)
    return function(token)
        local u = run.world.units[token]
        if run.world:FindAura(token, "drink") then return "Drinking", true end
        if u.powerMax and u.role == "HEALER" then
            return run.world.restrict.power and "Mana hidden" or ("Mana " .. math.floor(u.power / u.powerMax * 100 + 0.5) .. "%"), false
        end
    end
end

UI.Stage("healer", { width = 640, height = 340,
    build = function(parent)
        local stage = UI.Frame(parent)
        stage:SetAllPoints()
        Party(stage, parent)
        stage.surface = R.HealerDisplay.NewSurface(stage)
        stage.surface:SetPoint("CENTER", 0, -30)
        stage.hidden = UI.Text(stage, "", "supporting", "supportText", 13)
        stage.hidden:SetPoint("BOTTOMLEFT", 16, 24); stage.hidden:SetPoint("BOTTOMRIGHT", -16, 24); stage.hidden:SetJustifyH("CENTER")
        return stage
    end,
    render = function(stage, run)
        local v = run:State()
        UI.Party.Render(stage.party, run.world, PowerNote(run))
        local cfg = DL.Copy(R.HealerWatch.DEFAULTS)
        cfg.scale = 150
        R.HealerDisplay.DrawSurface(stage.surface, v.view, cfg, 520, 220)
        stage.surface:SetShown(v.shown)
        stage.hidden:SetText(v.shown and "Healer Watch panel (production renderer)" or ("The panel would be hidden: " .. v.reason))
    end,
})

UI.Stage("world", { width = 640, height = 340,
    build = function(parent)
        local stage = UI.Frame(parent)
        stage:SetAllPoints()
        Party(stage, parent)
        stage.name = UI.Text(stage, "", "sectionTitle", "titleText")
        stage.name:SetPoint("CENTER", 0, 24); stage.name:SetWidth(440); stage.name:SetJustifyH("CENTER")
        stage.bar = UI.Bar(stage)
        stage.bar:SetStatusBarColor(0.55, 0.22, 0.18, 1)
        stage.bar:SetMinMaxValues(0, 100)
        stage.bar:SetSize(440, 18)
        stage.bar:SetPoint("CENTER", 0, -8)
        stage.back = UI.Swatch(stage, 0, 0, 0, 0.55, "BORDER")
        stage.back:SetAllPoints(stage.bar)
        stage.note = UI.Text(stage, "", "supporting", "supportText", 13)
        stage.note:SetPoint("CENTER", 0, -34); stage.note:SetWidth(440); stage.note:SetJustifyH("CENTER")
        return stage
    end,
    render = function(stage, run)
        local v = run:State()
        UI.Party.Render(stage.party, run.world)
        local boss = v.encounter ~= "none"
        stage.bar:SetShown(boss); stage.back:SetShown(boss)
        stage.name:SetText(boss and v.encounter or (v.combat and "In combat" or "Out of combat"))
        stage.bar:SetValue(v.bossHealth)
        stage.note:SetText(boss and ("Phase " .. v.phase .. " · " .. v.bossHealth .. "%") or v.total > 0 and (v.killed .. " of " .. v.total .. " bosses") or "")
    end,
})

local ICONS = { [168] = "Interface\\Icons\\Spell_Frost_FrostArmor02", [1459] = "Interface\\Icons\\Spell_Holy_MagicalSentry",
    [7384] = "Interface\\Icons\\Ability_MeleeDamage", [5308] = "Interface\\Icons\\INV_Sword_48",
    [2687] = "Interface\\Icons\\Ability_Racial_BloodRage" }
UI.Stage("glows", { width = 440, height = 240,
    build = function(parent)
        local stage = UI.Frame(parent)
        stage:SetAllPoints()
        stage.buttons = {}
        for i = 1, 6 do
            local b = UI.Frame(stage)
            b:SetSize(52, 52)
            b:SetPoint("CENTER", (i - 3.5) * 66, 0)
            UI.Fill(b, "inputBackground", 1, "BACKGROUND")
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
            b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            b.label = UI.Text(b, "", "supporting", "supportText", 8)
            b.label:SetPoint("TOP", b, "BOTTOM", 0, -6); b.label:SetWidth(64); b.label:SetJustifyH("CENTER")
            stage.buttons[i] = b
        end
        local title = UI.Text(stage, "Your action buttons, with the production glow", "supporting", "supportText", 9)
        title:SetPoint("TOP", 0, -24); title:SetWidth(360); title:SetJustifyH("CENTER")
        stage:SetScript("OnHide", function() for _, b in ipairs(stage.buttons) do R.BarGlowDraw.Clear(b) end end)
        return stage
    end,
    render = function(stage, run)
        local v = run:State()
        local lit = {}
        for _, d in ipairs(v.due) do local id = d.spell or d.item; if id then lit[id] = d.kind end end
        for i, b in ipairs(stage.buttons) do
            local id = run.scenario.known and run.scenario.known[i]
            b:SetShown(id ~= nil)
            if id then
                b.icon:SetTexture(ICONS[id] or (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
                b.label:SetText((run.scenario.names[id] or tostring(id)) .. (lit[id] and "\nglowing" or ""))
                if lit[id] then R.BarGlowDraw.Set(b, R.BarGlows.TYPE_DEFAULTS[lit[id]])
                else R.BarGlowDraw.Clear(b) end
            end
        end
    end,
})

UI.Stage("auraweave", { width = 660, height = 320,
    build = function(parent)
        local stage = UI.Frame(parent)
        stage:SetAllPoints()
        stage.groups = {}
        for i, polarity in ipairs({ "harmful", "helpful" }) do
            local g = UI.Frame(stage)
            g:SetSize(280, 260)
            g:SetPoint("TOPLEFT", 40 + (i - 1) * 340, -40)
            local title = UI.Text(g, polarity == "harmful" and "On your target" or "On you", "sidebarCategory", "accentText", 14)
            title:SetPoint("TOPLEFT"); title:SetWidth(200)
            g.polarity, g.bars = polarity, {}
            stage.groups[polarity] = g
        end
        local note = UI.Text(stage, "Production bars and filters. The client's answer to them is emulated: only the game gives it.", "supporting", "warning", 12)
        note:SetPoint("BOTTOMLEFT", 16, 40); note:SetPoint("BOTTOMRIGHT", -16, 40); note:SetJustifyH("CENTER")
        return stage
    end,
    render = function(stage, run)
        local v = run:State()
        for polarity, g in pairs(stage.groups) do
            local style = R.AuraweaveConfig.Snapshot(polarity)
            for i = 1, math.max(#v[polarity], #g.bars) do
                local data, row = v[polarity][i], g.bars[i]
                if data and not row then
                    local holder = UI.Frame(g)
                    holder:SetPoint("TOPLEFT", 0, -30 - (i - 1) * ((style.height or 18) + 4))
                    holder:SetSize(260, style.height or 18)
                    row = { holder = holder, regions = R.AuraweaveAppearance.Create(holder, 260, style, polarity, "preview") }
                    g.bars[i] = row
                end
                if row then
                    row.holder:SetShown(data ~= nil)
                    if data then
                        local r = row.regions
                        r.bar:SetMinMaxValues(0, data.duration or 1)
                        r.bar:SetValue(data.left or data.duration or 1)
                        r.icon:SetTexture((C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(data.spell)) or "Interface\\Icons\\INV_Misc_QuestionMark")
                        r.name:SetText(data.name)
                        r.time:SetText(data.left and ("%.0f"):format(data.left) or "")
                        r.stacks:SetText(data.stacks and tostring(data.stacks) or "")
                    end
                end
            end
        end
    end,
})

---------------------------------------------------------------------------
-- A recorded fight: what was cast, buffs, pulls, and the features it would drive
---------------------------------------------------------------------------
local function Shown()
    TwichUIDeveloperLabDB = type(TwichUIDeveloperLabDB) == "table" and TwichUIDeveloperLabDB or {}
    TwichUIDeveloperLabDB.replayShow = TwichUIDeveloperLabDB.replayShow or { timeflow = true, buffs = true }
    local show = TwichUIDeveloperLabDB.replayShow
    if show.echoes == nil then show.echoes = true end
    if show.healer == nil then show.healer = true end
    return show
end

local function Icon(parent, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return t
end

local function Clock(seconds) return ("%d:%02d"):format(seconds / 60, seconds % 60) end

-- Timeflow as the player has set it up, riding the recorded cooldowns. target is { view, rides }: the stage's
-- own rail, or the copy on the screen
local function DrawTimeflow(target, run, v)
    local view, rides = target.view, target.rides
    local C = R.TimeflowConfig
    if target.run ~= run or run.time < target.time - 0.001 then
        view:Clear()
        wipe(rides)
        if target.run ~= run then
            view:SetStyle(R.Timeflow.Style(target.width and { width = math.min(C.Get("width"), target.width) } or nil))
        end
        target.run, target.time = run, run.time
    end
    local step = run.time - target.time
    target.time = run.time
    local live = {}
    for spell, c in pairs(v.cooldowns) do
        local name = run.instance.names[spell]
        if c.at > run.time and c.length >= C.Get("minCooldown") and not (name and C.Rule(name, "removed")) then
            live[spell] = true
            local e = rides[spell]
            if not e or math.abs(e.endsAt - c.at) > 0.3 then
                local item = nil
                for _, cast in ipairs(v.recent) do if cast.spell == spell then item = cast.item end end
                e = { key = "rec:" .. spell, texture = UI.SpellIcon(spell, item), lane = name and C.Rule(name, "lane") or "core",
                    ready = "pulse", countdown = true, state = "riding", length = c.length, start = c.at - run.time,
                    preview = c.at - run.time, endsAt = c.at }
                rides[spell] = e
                view:Ride(e)
            else
                e.preview = c.at - run.time
                if view.slots[e.key] then view:Place(view.slots[e.key]) end
            end
        end
    end
    for spell, e in pairs(rides) do
        if not live[spell] then
            e.preview, e.state = 0, "idle"
            if run.time >= e.endsAt - 0.15 then view:Idle(e); view:Complete(e) else view:Drop(e.key) end
            rides[spell] = nil
        end
    end
    view:Update(math.min(step, 0.5))
end

---------------------------------------------------------------------------
-- The same replay where your own features sit: copies owned by the Lab, marked as simulated. The real ones are not
-- touched and nothing is saved. They go away with the window, and as soon as you are in combat
---------------------------------------------------------------------------
local screen, onScreen

local function Fighting() return InCombatLockdown and InCombatLockdown() and true or false end

local function ScreenOff()
    onScreen = false
    if screen then
        screen.frame:Hide()
        screen.view:Clear()
        screen.run = nil
        screen.events:UnregisterAllEvents()
        if screen.buffs then screen.buffs.frame:Hide() end
        if screen.echoes then screen.echoes.panel:Hide(); screen.echoes.icon:Hide() end
        if screen.healer then screen.healer:Hide() end
    end
end

local function Mark(frame, text)
    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetText(text)
    label:SetTextColor(0.9, 0.66, 0.34)
    return label
end

-- what your Auraweave player bars would list: the recorded buffs through your own duration limit, hidden spells
-- and count (auraweave/Native.lua's query). Longest-remaining order is left to the game, so they stay as recorded
local function PlayerBars(run, v)
    local A = R.AuraweaveConfig
    local ask = R.AuraweavePlayerNative.Query(function(key) return A.Get(key) end).helpful
    local c, out, shown, extra = ask.candidates, {}, 0, 0
    local media = R.AuraweaveMedia
    local added = media and media.PlayerSpells and media.PlayerSpells("playerAddedSpells") or {}
    for _, a in ipairs(v.buffs) do
        local id = tonumber((tostring(a.spell):match("^spell:(%d+)$")))
        -- an effect you added to the bar passes every filter and has its own few places
        if id and added[id] then
            if extra < 8 then extra = extra + 1; out[#out + 1] = a end
        else
            local keep = not (c.maxDuration and not (a.duration and a.duration > 0 and a.duration <= c.maxDuration))
                and not (id and c.excludeSpellIDs and c.excludeSpellIDs[id])
                and not (id and c.includeSpellIDs and not c.includeSpellIDs[id])
            if keep and shown < ask.limit then shown = shown + 1; out[#out + 1] = a end
        end
    end
    return out
end

-- returns why nothing is drawn, when nothing is
local function DrawScreenBuffs(run, v, show)
    local A = R.AuraweaveConfig
    local b = screen.buffs
    local why
    if not show then why = ""
    elseif not (R:Enabled("auraweave") and A.Get("playerEnabled") and A.Get("playerHelpful")) then
        why = "Auraweave's buff bars are off in your settings."
    end
    if why then
        if b then b.frame:Hide() end
        return why ~= "" and why or nil
    end
    if not b then
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetFrameStrata("HIGH")
        local back = f:CreateTexture(nil, "BACKGROUND")
        back:SetPoint("TOPLEFT", -4, 4); back:SetPoint("BOTTOMRIGHT", 4, -4)
        back:SetColorTexture(0.04, 0.04, 0.04, 0.85)   -- your real bars may be showing underneath
        b = { frame = f, rows = {}, label = Mark(f, "SIMULATED buffs") }
        b.label:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, 6)
        screen.buffs = b
    end
    local style = A.PlayerSnapshot("helpful")
    local list = PlayerBars(run, v)
    -- the same anchor your bars resolve to, placed the way Auraweave places them
    local at = R.AuraweavePlayerPosition.Resolve()
    local up = A.Get("playerGrow") == "up"
    local height = math.max(style.height, #list * (style.height + style.spacing) - style.spacing)
    b.frame:SetScale(A.Get("playerScale") / 100)
    b.frame:SetSize(at.width, height)
    b.frame:ClearAllPoints()
    b.frame:SetPoint(up and "BOTTOM" or "TOP", at.frame, at.manual and "CENTER" or (up and "TOP" or "BOTTOM"),
        A.Get("playerX"), A.Get("playerY"))
    b.frame:SetShown(#list > 0)
    for i = 1, math.max(#list, #b.rows) do
        local a, row = list[i], b.rows[i]
        if a and not row then
            local holder = CreateFrame("Frame", nil, b.frame)
            holder:SetSize(at.width, style.height)
            row = { holder = holder, regions = R.AuraweaveAppearance.Create(holder, at.width, style, "helpful", "preview") }
            b.rows[i] = row
        end
        if row then
            row.holder:SetShown(a ~= nil)
            if a then
                local corner = up and "BOTTOMLEFT" or "TOPLEFT"
                local offset = (i - 1) * (style.height + style.spacing)
                row.holder:ClearAllPoints()
                row.holder:SetPoint(corner, b.frame, corner, 0, up and offset or -offset)
                local parts, left = row.regions, a.expiresAt and math.max(0, a.expiresAt - run.world.now)
                local full = a.duration and a.duration > 0 and a.duration or 1
                parts.bar:SetMinMaxValues(0, full)
                parts.bar:SetValue(left or full)
                parts.icon:SetTexture(UI.SpellIcon(a.spell))
                parts.name:SetText(a.name)
                parts.time:SetText(left and ("%.0f"):format(left) or "")
                parts.stacks:SetText(a.charges and a.charges > 0 and tostring(a.charges) or "")
            end
        end
    end
    if #list == 0 then return "No recorded buff passes your Auraweave filters right now." end
end

-- the Echoes tracker panel where yours is, and its icon beside your portrait, drawn by the production renderers
local function EchoIcon(f, view, playing)
    local active, verified = view.status == "active", view.confidence == "verified"
    f.icon:SetTexture(R.EchoesSpell.Icon())
    f.icon:SetDesaturated(not active or not verified)
    f:SetAlpha(active and 1 or 0.35)
    f.count:SetText(active and view.charges and tostring(view.charges) or "")
    f.note:SetText(active and (view.recipient and view.recipient.name or "?") or "")
    if active and view.remaining and view.duration and view.duration > 0 then
        f.cd:SetCooldown(GetTime() - (view.duration - view.remaining), view.duration)
        if f.cd.Pause and not playing then f.cd:Pause() elseif f.cd.Resume and playing then f.cd:Resume() end
    else f.cd:Clear() end
end

local function DrawScreenEchoes(run, v, show)
    local e = screen.echoes
    if not (show and v.echoes and R:Enabled("echoesOfFaith")) then
        if e then e.panel:Hide(); e.icon:Hide() end
        return show and v.echoes and "Echoes of Faith is off in your settings." or nil
    end
    if not e then
        e = { panel = R.EchoesDisplay.Create(UIParent), icon = R.EchoesNative.Create(UIParent) }
        e.panel:SetFrameStrata("HIGH"); e.icon:SetFrameStrata("HIGH")
        Mark(e.panel, "SIMULATED"):SetPoint("BOTTOM", e.panel, "TOP", 0, 4)
        screen.echoes = e
    end
    local C = R.EchoesConfig
    local cfg = C.Snapshot()
    local scale = cfg.scale / 100
    e.panel:SetScale(scale)
    e.panel:ClearAllPoints()
    e.panel:SetPoint(cfg.point, UIParent, cfg.point, cfg.x / scale, cfg.y / scale)
    R.EchoesDisplay.Render(e.panel, v.echoes, cfg)
    e.panel:Show()
    local _, portrait
    local CP = R.ClassPortraitDisplay
    if CP and CP.Find then _, portrait = CP.Find() end
    e.icon:SetScale(C.Get("scale") / 100)
    e.icon:ClearAllPoints()
    e.icon:SetPoint("LEFT", portrait or _G.PlayerFrame or UIParent, "RIGHT", 6, 0)
    e.icon:Show()
    EchoIcon(e.icon, v.echoes, run.playing)
end

local function HealerLook()
    local cfg = {}
    for key in pairs(R.HealerWatch.DEFAULTS) do cfg[key] = R.HealerWatch.Get(key) end
    return cfg
end

local function DrawScreenHealer(v, show)
    local s = screen.healer
    if not (show and v.healer and v.healer.shown and R:Enabled("healerWatch")) then
        if s then s:Hide() end
        return show and v.healer and not R:Enabled("healerWatch") and "Healer Watch is off in your settings." or nil
    end
    if not s then
        s = R.HealerDisplay.NewSurface(UIParent)
        s:SetFrameStrata("HIGH")
        Mark(s, "SIMULATED"):SetPoint("BOTTOM", s, "TOP", 0, 4)
        screen.healer = s
    end
    local cfg = HealerLook()
    R.HealerDisplay.DrawSurface(s, v.healer.view, cfg, 4000, 4000)
    local scale = s:GetScale()
    s:ClearAllPoints()
    s:SetPoint(cfg.point, UIParent, cfg.point, cfg.x / scale, cfg.y / scale)
    s:Show()
end

local function ScreenOn()
    if Fighting() then return false end
    if not screen then
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(10, 10)
        f:SetFrameStrata("HIGH")
        screen = { frame = f, events = CreateFrame("Frame"), view = R.TimeflowView.New(f), rides = {}, time = 0 }
        screen.view.frame:SetPoint("CENTER", f, "CENTER")
        local label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        label:SetPoint("BOTTOM", f, "CENTER", 0, 70)
        label:SetText("SIMULATED cooldowns")
        label:SetTextColor(0.9, 0.66, 0.34)
    end
    local C = R.TimeflowConfig
    local scale = C.Get("frameScale") / 100
    screen.frame:SetScale(scale)
    screen.frame:ClearAllPoints()
    screen.frame:SetPoint("CENTER", UIParent, "CENTER", C.Get("x") / scale, C.Get("y") / scale)
    screen.events:RegisterEvent("PLAYER_REGEN_DISABLED")
    screen.events:SetScript("OnEvent", function()
        ScreenOff()
        if screen.button then screen.button:SetSelected(false) end
    end)
    screen.frame:Show()
    onScreen = true
    return true
end

-- turns the copies on or off (no argument: the other way round); true when they are on screen afterwards
function DL.ScreenReplay(on)
    if on == nil then on = not onScreen end
    if not on then ScreenOff() elseif not onScreen then ScreenOn() end
    return onScreen == true
end

-- the feature buttons, for the stage and the collapsed bar alike
function DL.ReplayFeatures(run)
    local replay = run.scenario.adapter == "replay"
    local v, show = replay and run:State() or {}, Shown()
    return {
        { key = "healer", offered = v.healer ~= nil, on = show.healer == true },
        { key = "echoes", offered = v.echoes ~= nil, on = show.echoes == true },
        { key = "buffs", offered = replay, on = show.buffs == true },
        { key = "timeflow", offered = replay, on = show.timeflow == true },
        { key = "screen", offered = replay, on = onScreen == true },
    }
end

function DL.ToggleReplayFeature(key)
    if key == "screen" then DL.ScreenReplay() return end
    local show = Shown()
    show[key] = not show[key]
end

UI.Stage("replay", { width = 800, height = 450,
    build = function(parent)
        local stage = UI.Frame(parent)
        stage:SetAllPoints()

        stage.pull = UI.Text(stage, "", "sectionTitle", "titleText", 15)
        stage.pull:SetPoint("TOPLEFT", 16, -12); stage.pull:SetWidth(300)
        local x = -16
        stage.toggles, stage.buttons = {}, {}
        for _, f in ipairs({ { "buffs", "Buffs" }, { "timeflow", "Timeflow" } }) do
            local key, label = f[1], f[2]
            local b
            b = UI.Button(stage, label, 92, function()
                local show = Shown()
                show[key] = not show[key]
                b:SetSelected(show[key])
                stage.redraw()
            end)
            b:SetSelected(Shown()[key])
            b:SetPoint("TOPRIGHT", x, -10)
            x = x - 98
            stage.buttons[key] = b
        end

        stage.screen = UI.Button(stage, "On my screen", 130, function()
            local on = DL.ScreenReplay()
            stage.screen:SetSelected(on)
            stage.redraw()
            if not on and Fighting() then stage.note:SetText("Not while you are in combat.") end
        end)
        stage.screen:SetPoint("TOPRIGHT", x, -10)
        x = x - 136
        -- only offered for a recording that has something for them
        for _, f in ipairs({ { "echoes", "Echoes" }, { "healer", "Healer" } }) do
            local key = f[1]
            local b
            b = UI.Button(stage, f[2], 80, function()
                local show = Shown()
                show[key] = not show[key]
                b:SetSelected(show[key])
                stage.redraw()
            end)
            b:SetSelected(Shown()[key])
            b:SetPoint("TOPRIGHT", x, -10)
            x = x - 86
            stage.toggles[key], stage.buttons[key] = b, b
        end

        stage.echo = R.EchoesDisplay.Create(stage)
        stage.echo:SetPoint("TOPRIGHT", -16, -206)
        stage.echo:SetScale(0.85)
        stage.watch = R.HealerDisplay.NewSurface(stage)
        stage.watch:SetPoint("TOPRIGHT", -16, -206)

        stage.vitals = {}
        for i, part in ipairs({ { "health", "Health", 0.33, 0.60, 0.28 }, { "power", "Mana", 0.27, 0.45, 0.80 } }) do
            local y = -206 - (i - 1) * 18
            local row = { key = part[1], label = part[2] }
            row.back = UI.Swatch(stage, 0, 0, 0, 0.55, "BORDER")
            row.back:SetPoint("TOPLEFT", 16, y); row.back:SetSize(340, 12)
            row.bar = UI.Bar(stage)
            row.bar:SetStatusBarColor(part[3], part[4], part[5], 1)
            row.bar:SetMinMaxValues(0, 100)
            row.bar:SetAllPoints(row.back)
            row.text = UI.Text(stage, "", "supporting", "supportText", 9)
            row.text:SetPoint("LEFT", row.back, "RIGHT", 8, 0); row.text:SetWidth(200)
            stage.vitals[i] = row
        end
        stage.note = UI.Text(stage, "", "supporting", "warning", 10)
        stage.note:SetPoint("TOPLEFT", 16, -244); stage.note:SetWidth(460)

        stage.big = Icon(stage, 64)
        stage.big:SetPoint("TOPLEFT", 16, -52)
        stage.name = UI.Text(stage, "", "sectionTitle", "titleText", 17)
        stage.name:SetPoint("TOPLEFT", 92, -54); stage.name:SetWidth(360)
        stage.how = UI.Text(stage, "", "supporting", "supportText", 11)
        stage.how:SetPoint("TOPLEFT", 92, -80); stage.how:SetWidth(360)
        stage.back = UI.Swatch(stage, 0, 0, 0, 0.55, "BORDER")
        stage.back:SetPoint("TOPLEFT", 92, -100); stage.back:SetSize(340, 12)
        stage.bar = UI.Bar(stage)
        stage.bar:SetStatusBarColor(0.76, 0.64, 0.42, 1)
        stage.bar:SetMinMaxValues(0, 1)
        stage.bar:SetAllPoints(stage.back)

        local head = UI.Text(stage, "Recent casts", "sidebarCategory", "accentText", 11)
        head:SetPoint("TOPLEFT", 16, -132); head:SetWidth(200)
        stage.recent = {}
        for i = 1, 10 do
            local r = { icon = Icon(stage, 36) }
            r.icon:SetPoint("TOPLEFT", 16 + (i - 1) * 44, -152)
            r.age = UI.Text(stage, "", "supporting", "supportText", 8)
            r.age:SetPoint("TOP", r.icon, "BOTTOM", 0, -3); r.age:SetWidth(42); r.age:SetJustifyH("CENTER")
            stage.recent[i] = r
        end

        stage.buffs = UI.Frame(stage)
        stage.buffs:SetSize(270, 190)
        stage.buffs:SetPoint("TOPRIGHT", -16, -50)
        stage.buffsHead = UI.Text(stage.buffs, "Your buffs", "sidebarCategory", "accentText", 11)
        stage.buffsHead:SetPoint("TOPLEFT"); stage.buffsHead:SetWidth(270)
        stage.rows = {}

        stage.lane = UI.Frame(stage)
        stage.lane:SetSize(760, 190)
        stage.lane:SetPoint("BOTTOM", 0, 30)
        stage.view = R.TimeflowView.New(stage.lane)
        stage.view.frame:SetPoint("CENTER")
        stage.rail = { view = stage.view, rides = {}, time = 0, width = 560 }
        stage:SetScript("OnHide", function()
            if DL.Window.collapsed then return end   -- the bar keeps them going
            ScreenOff()
            stage.screen:SetSelected(false)
        end)
        return stage
    end,
    render = function(stage, run)
        local v, show = run:State(), Shown()
        stage.screen:SetSelected(onScreen == true)
        for key, b in pairs(stage.buttons) do b:SetSelected(show[key] == true) end
        stage.redraw = function() UI.stages.replay.render(stage, run) end
        stage.pull:SetText(v.combat and ("Pull " .. v.pull .. " · " .. Clock(v.pullTime)) or "Out of combat")

        local c = v.now
        stage.big:SetShown(c ~= nil)
        local casting = c and (c.cast or c.channel) and run.time >= c.from and run.time < c.to
        if c then
            stage.big:SetTexture(UI.SpellIcon(c.spell, c.item))
            stage.big:SetAlpha((casting or run.time - c.at < 1.5) and 1 or 0.45)
            stage.name:SetText(c.name)
            stage.how:SetText(casting and (c.cast and ("Casting, %.1f s"):format(c.cast) or ("Channeling, %.0f s"):format(c.channel))
                or ("%s %.0f s ago"):format(c.item and "Item used" or "Cast", run.time - c.at))
        else
            stage.name:SetText("Nothing cast yet")
            stage.how:SetText("")
        end
        stage.back:SetShown(casting == true); stage.bar:SetShown(casting == true)
        if casting then
            local part = (run.time - c.from) / math.max(0.1, c.to - c.from)
            stage.bar:SetValue(c.channel and 1 - part or part)
        end

        for i, r in ipairs(stage.recent) do
            local cast = v.recent[#v.recent - i + 1]
            r.icon:SetShown(cast ~= nil)
            r.age:SetText(cast and ("%.0f s"):format(run.time - cast.at) or "")
            if cast then
                r.icon:SetTexture(UI.SpellIcon(cast.spell, cast.item))
                r.icon:SetAlpha(i == 1 and 1 or math.max(0.35, 1 - i * 0.07))
            end
        end

        stage.buffs:SetShown(show.buffs == true)
        if show.buffs then
            stage.buffsHead:SetText(v.hidden and "Your buffs (as last seen: hidden in combat)" or "Your buffs")
            local style = R.AuraweaveConfig.Snapshot("helpful")
            local height = math.min(26, style.height or 18)
            for i = 1, 6 do
                local a, row = v.buffs[i], stage.rows[i]
                if a and not row then
                    local holder = UI.Frame(stage.buffs)
                    holder:SetPoint("TOPLEFT", 0, -20 - (i - 1) * (height + 4))
                    holder:SetSize(260, height)
                    row = { holder = holder, regions = R.AuraweaveAppearance.Create(holder, 260, style, "helpful", "preview") }
                    stage.rows[i] = row
                end
                if row then
                    row.holder:SetShown(a ~= nil)
                    if a then
                        local parts, left = row.regions, a.expiresAt and math.max(0, a.expiresAt - run.world.now)
                        parts.bar:SetMinMaxValues(0, a.duration and a.duration > 0 and a.duration or 1)
                        parts.bar:SetValue(left or (a.duration and a.duration > 0 and a.duration or 1))
                        parts.icon:SetTexture(UI.SpellIcon(a.spell))
                        parts.name:SetText(a.name)
                        parts.time:SetText(left and ("%.0f"):format(left) or "")
                        parts.stacks:SetText(a.charges and a.charges > 0 and tostring(a.charges) or "")
                    end
                end
            end
        end

        local missing = {}
        for _, row in ipairs(stage.vitals) do
            local value = v.vitals[row.key]
            row.back:SetShown(value ~= nil); row.bar:SetShown(value ~= nil)
            if value then
                row.bar:SetValue(value)
                row.text:SetText(("%s %.0f%%"):format(row.label, value))
            else
                row.text:SetText("")
                if v.vitalsHidden[row.key] then missing[#missing + 1] = row.label:lower() end
            end
        end
        stage.note:SetText(not v.vitalsRecorded and "Health and mana were not recorded in this one."
            or #missing > 0 and ("The game hid your " .. table.concat(missing, " and ") .. " here.") or "")

        stage.toggles.echoes:SetShown(v.echoes ~= nil)
        stage.toggles.healer:SetShown(v.healer ~= nil)
        local echoed = show.echoes and v.echoes ~= nil
        stage.echo:SetShown(echoed == true)
        if echoed then R.EchoesDisplay.Render(stage.echo, v.echoes, R.EchoesConfig.Snapshot()) end
        local watched = show.healer and v.healer ~= nil and v.healer.shown and not echoed
        stage.watch:SetShown(watched == true)
        if watched then R.HealerDisplay.DrawSurface(stage.watch, v.healer.view, HealerLook(), 260, 90) end

        stage.lane:SetShown(show.timeflow == true)
        if show.timeflow then DrawTimeflow(stage.rail, run, v) else stage.rail.run = nil end
        if onScreen then
            screen.button = stage.screen
            screen.frame:SetShown(show.timeflow == true)
            if show.timeflow then DrawTimeflow(screen, run, v) else screen.run = nil end
            local why = DrawScreenBuffs(run, v, show.buffs == true)
            why = DrawScreenEchoes(run, v, show.echoes == true) or why
            why = DrawScreenHealer(v, show.healer == true) or why
            if why then stage.note:SetText(why) end
        end
    end,
})
