-- A pair of inert Test Lab fixtures. No unit APIs or secure frames participate.
local R = TwichUI
local C, Theme = R.DesignComponents, R.DesignTheme
local V, E = R.TestLab.HeartForgeView, R.TestLab.HeartForgeEffects
local M = R.Experience and R.Experience.Motion
local P = {}
R.TestLab.HeartForgePlayback = P

local clock = "heart-forge-playback"
local panels, panel, stateLabel, playhead, active
local scenes = {
    { "rest", "Ready", 1, 82, 86, 0, 0 },
    { "combat", "Combat entry", .9, 82, 86, 0, 0, combat = true },
    { "damage", "Damage", 1.1, 54, 79, 0, 0, combat = true, damageFrom = 82 },
    { "incoming", "Incoming heal", 1.1, 54, 74, 0, 25, combat = true },
    { "recovery", "Recovery", .8, 79, 70, 0, 0, combat = true },
    { "shield", "Shield applied", 1.2, 79, 64, 34, 0, combat = true, ward = true },
    { "critical", "Critical health", 1.2, 17, 60, 0, 0, combat = true, damageFrom = 79 },
    { "casting", "Casting", 1.7, 17, 55, 0, 0, combat = true, casting = "Greater Heal" },
    { "complete", "Cast completed", .8, 66, 55, 0, 0, combat = true, settle = true },
    { "channel", "Channeling", 1.45, 66, 46, 0, 0, combat = true, channel = "Mind Flay" },
    { "interrupt", "Channel interrupted", 1, 66, 46, 0, 0, combat = true },
    { "exit", "Combat exit", 1, 66, 46, 0, 0 },
}
local total = 0
for _, scene in ipairs(scenes) do
    scene.start = total
    total = total + scene[3]
end

local function Paint(set, scene, previous, instant)
    local health, power, shield, incoming = unpack(scene, 4, 7)
    local vitals, cast, reduced = set.vitals, set.cast, set.reduced
    vitals.health:SetValue(health)
    vitals.healthText:SetFormattedText("%d / %d", health * 50, 5000)
    vitals.power:SetValue(power)
    vitals.shield:SetValue(shield)
    vitals.incoming:SetValue(incoming)
    E.LastStand(vitals, math.max(0, math.min(1, (25 - health) / 5)))
    E.ClearEcho(vitals)
    if scene.damageFrom then E.PreviewDamage(vitals, scene.damageFrom / 100, health / 100, reduced) end
    if scene.ward then E.Ward(vitals, reduced) else E.ResetWard(vitals) end
    if instant or not previous or scene.combat ~= previous.combat then
        E.Soul(vitals, scene.combat, reduced, instant)
    end
    local spell = scene.casting or scene.channel
    if spell then
        E.ClearCast(cast)
        cast.caption:SetText(spell)
        cast.bar:Show()
        cast:Show()
        E.CastEdge(cast, true, reduced)
    else
        E.EndCast(cast, scene.settle, reduced)
    end
end

local function At(which, seconds, instant)
    local scene = scenes[which]
    if instant or active ~= which then
        local previous = scenes[active]
        active = which
        stateLabel:SetText(scene[2])
        for _, set in ipairs(panels) do Paint(set, scene, previous, instant) end
    end
    if scene.casting or scene.channel then
        local progress = seconds / scene[3]
        if scene.channel then progress = 1 - progress end
        for _, set in ipairs(panels) do
            set.cast.bar:SetValue(100 * progress)
            V.SetSyntheticCastEdge(set.cast, progress)
        end
    end
end

local function Seek(which)
    M.Cancel(panel, clock)
    local scene = scenes[which]
    At(which, (scene.casting or scene.channel) and scene[3] * .57 or 0, true)
end

local function Play()
    M.Cancel(panel, clock)
    playhead = 0
    At(1, 0, true)
    M.Clock(panel, clock, function(_, dt)
        playhead = playhead + dt
        local which = active
        while scenes[which + 1] and playhead >= scenes[which + 1].start do which = which + 1 end
        At(which, playhead - scenes[which].start)
        return playhead < total
    end)
end

local function Make()
    local theme, profile = Theme.New(), V.profiles.signature
    panel = C.Panel(theme, UIParent, true)
    panel:SetSize(2 * profile.width + 66, 237)
    panel:SetFrameStrata("HIGH")
    panel:SetPoint("CENTER")
    local heading = C.Text(theme, panel, "sectionTitle", "Heart Forge · Synthetic playback")
    heading:SetPoint("TOPLEFT", 19, -15)
    stateLabel = C.Text(theme, panel, "body", "", "accentText")
    stateLabel:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -7)
    local cuesLabel = C.Text(theme, panel, "supporting", "Damage trail is preview-only. Shield and healing strips show separate quantities.")
    cuesLabel:SetPoint("BOTTOMLEFT", 19, 13)
    local close = C.Button(theme, panel, "Close", 72, "secondary", function() panel:Hide() end, 24)
    close:SetPoint("TOPRIGHT", -16, -13)
    local nextScene = C.Button(theme, panel, "Next", 68, "secondary", function() Seek(active % #scenes + 1) end, 24)
    nextScene:SetPoint("RIGHT", close, "LEFT", -6, 0)
    local play = C.Button(theme, panel, "Play", 68, "primary", Play, 24)
    play:SetPoint("RIGHT", nextScene, "LEFT", -6, 0)
    panels = {}
    for i, label in ipairs({ "Shared motion policy", "Reduced motion" }) do
        local x = 19 + (i - 1) * (profile.width + 28)
        local title = C.Text(theme, panel, "body", label, "bodyText")
        title:SetPoint("TOPLEFT", x, -76)
        local vitals = V.Vitals(panel, theme, false, profile)
        vitals:SetPoint("TOPLEFT", x, -100)
        V.SetClass(vitals, "PRIEST")
        V.SetPowerColor(vitals, R.ClassBarResources.Color("MANA"))
        vitals.awake:SetVertexColor(R.ClassBarResources.ClassColor("PRIEST"))
        for _, bar in ipairs({ vitals.health, vitals.power, vitals.shield, vitals.incoming }) do
            bar:SetMinMaxValues(0, 100)
        end
        V.MakeEcho(vitals)
        vitals:Show()
        local cast = V.Cast(panel, theme, profile)
        cast:SetPoint("TOPLEFT", x + (profile.width - profile.castWidth) / 2, -163)
        cast.bar:SetMinMaxValues(0, 100)
        pcall(V.CastEdge, cast, true)
        panels[i] = { vitals = vitals, cast = cast, reduced = i == 2 }
    end
    panel:HookScript("OnHide", function()
        M.Cancel(panel, clock)
        for _, set in ipairs(panels) do
            E.ResetVitals(set.vitals)
            E.EndCast(set.cast, false, set.reduced)
        end
    end)
end

function P.Show(mode)
    if mode == "hide" then if panel then panel:Hide() end; return end
    if not panel then Make() end
    panel:Show()
    if mode == "play" then Play(); return end
    if mode == "" then Seek(1); return end
    for i, scene in ipairs(scenes) do
        if scene[1] == mode then Seek(i); return end
    end
    R.Print("Heart Forge playback: play, hide, rest, combat, damage, incoming, recovery, shield, critical, casting, complete, channel, interrupt, exit.")
end
