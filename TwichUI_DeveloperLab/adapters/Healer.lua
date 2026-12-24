-- TwichUI Developer Lab: Healer Watch. The production decisions (healer/Logic.lua) on made-up observations built the
-- way Watch.lua builds them: restricted mana is "secret" and never low, unreadable auras are "hidden", not "no".
-- Settings are the shipped defaults, so a scenario gives the same answer for everyone.
local R = TwichUI
local DL = R.DevLab

local function New(run)
    local HL, HW = assert(R.HealerLogic, "Healer Watch is not loaded"), R.HealerWatch
    local world = run.world
    local cfg = DL.Copy(HW.DEFAULTS)
    cfg.scope = "anywhere"
    local thresholds = HW.NormalizeThresholds(cfg.lowAt, cfg.lowClear, cfg.criticalAt, cfg.criticalClear)
    local phrases = { { text = "oom", mode = "word" }, { text = "drinking", mode = "word" }, { text = "need mana", mode = "word" } }
    local self = {}
    local chat, band, last

    local function Selection()
        local list = {}
        for _, token in ipairs(world.order) do
            local u, who = world.units[token], world:Who(token)
            if not u.pet then
                list[#list + 1] = { guid = u.guid, name = who.name or u.name, unit = token, role = u.role, isPlayer = token == "player" }
            end
        end
        return HL.Resolve(list)
    end

    local function Observe(sel)
        if not sel.unit then return nil end
        local u = world.units[sel.unit]
        local obs = { life = u.dead and "dead" or u.offline and "offline" or "alive" }
        if world.restrict.power then obs.mana = { state = "secret" }
        elseif u.powerMax and u.powerMax > 0 then
            obs.mana = { state = "ok", cur = u.power, max = u.powerMax, pct = u.power / u.powerMax * 100 }
        else obs.mana = { state = "unknown" } end
        if world.restrict.auras then obs.drink = { state = "hidden" }
        else obs.drink = { state = world:FindAura(sel.unit, "drink") and "yes" or "no" } end
        if chat and chat.unit == sel.unit then obs.chat = chat end
        band = HL.NextBand(band, obs.mana.state == "ok" and obs.mana.pct or nil, thresholds)
        obs.band = band
        return obs
    end

    local function Look()
        local sel = Selection()
        local obs = Observe(sel)
        local view = HL.Present(sel, obs, cfg, world.now)
        local shown, reason = HL.Visible({ enabled = true, scopeActive = true, inCombat = world.combat, sel = sel, obs = obs,
            now = world.now, playerRole = world.units.player and world.units.player.role }, cfg)
        return { view = view, shown = shown, reason = reason, band = band or "unknown", healer = sel.name,
            drinking = view.drinking or false, chat = view.chat or false, status = view.status }
    end

    local function Note()
        local v = Look()
        local summary = (v.healer or "no healer") .. " · " .. (v.shown and "shown" or "hidden") .. " · " .. (v.status ~= "" and v.status or v.band)
        if summary ~= last then
            last = summary
            run:Log("feature", summary, { event = "healer" })
        end
    end

    function self.apply(_, e)
        if e.kind == "chat" then
            local norm = HL.Normalize(e.text)
            local _, phrase = HL.Match(e.text, phrases)
            if phrase or norm == "" then
                chat = { unit = e.unit, phrase = phrase and phrase.text or "", excerpt = HL.Excerpt(e.text, 40), at = world.now }
            end
        elseif e.kind == "reload" then chat, band = nil, nil end
    end
    function self.tick() if run.tick % 5 == 0 then Note() end end
    self.state = Look
    function self.describe(_, v)
        return {
            { "Watching", v.healer or "nobody" },
            { "Panel", v.shown and "shown" or "hidden", v.shown and "success" or "supportText" },
            { "Why", v.reason },
            { "Mana band", v.band, v.band == "critical" and "error" or v.band == "low" and "warning" or nil },
            { "Mana text", v.view.manaText or (v.view.manaSecret and "drawn by the game") or "none" },
            { "Drinking", v.drinking and "confirmed" or v.view.drinkHidden and "cannot be seen" or "no" },
            { "Message", v.view.chatText or "none" },
        }
    end
    return self
end

DL.Adapter{ id = "healer", title = "Healer Watch", new = New }
