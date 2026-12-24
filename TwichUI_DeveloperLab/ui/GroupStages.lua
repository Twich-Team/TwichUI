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
