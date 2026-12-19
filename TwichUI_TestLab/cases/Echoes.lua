-- TwichUI Test Lab: Echoes of Faith native display (category "echoes"; docs/echoes-of-faith.md, "Native display")
-- Read only. Facts about what THIS client exposes for Prayer of Mending, plus a layout check on mock values.
-- The mock preview proves layout only; it says nothing about combat tracking. For that, follow the steps in the doc.

local R = TwichUI
local TL = R.TestLab

TL.Category{ id = "echoes", label = "Echoes of Faith", blurb = "What the client exposes for Prayer of Mending, and the native display layout (read only)" }

TL.Case{ id = "echoes.native.facts", cat = "echoes", class = "readonly", budget = 3, run = function(t)
    local N = R.EchoesNative
    if not N then t:Note("Echoes of Faith native tracker is not loaded."); t:Check(true, "read"); return end
    local d = N.Diagnostics()
    t:Fact("echoes.api.auraInstanceIDs", tostring(d.api.ids))
    t:Fact("echoes.api.auraDuration", tostring(d.api.duration))
    t:Fact("echoes.api.auraCount", tostring(d.api.count))
    t:Fact("echoes.api.cooldownFromDurationObject", tostring(d.api.cooldownWidget))
    t:Fact("echoes.aurasHiddenNow", tostring(d.aurasHidden))
    for id, row in pairs(d.spells) do
        t:Fact("echoes.spell." .. id .. ".auraSecret", tostring(row.secret) .. " / " .. tostring(row.secrecy))
    end
    t:Fact("echoes.native.status", tostring(d.status) .. (d.reason and (" (" .. d.reason .. ")") or ""))
    t:Fact("echoes.native.timerAndCount", tostring(d.hasTimer) .. " / " .. tostring(d.hasCount))
    t:Check(true, "read")
end }

TL.Case{ id = "echoes.native.layout", cat = "echoes", class = "readonly", budget = 3, run = function(t)
    local N = R.EchoesNative
    if not N then t:Note("Echoes of Faith native tracker is not loaded."); t:Check(true, "read"); return end
    t:Note("Mock values (30s, 3 charges): proves layout only, not tracking.")
    local wasOn = N.IsPreview()
    N.Preview(true)
    local f = _G.TwichUIEchoesNative
    t:Check(f and f:IsShown() and true or false, "mock preview shows beside the portrait")
    if not wasOn then N.Preview(false) end
end }

TL.Case{ id = "echoes.slots.facts", cat = "echoes", class = "readonly", budget = 3, run = function(t)
    local X = R.EchoesSlots
    if not X then t:Note("Echoes of Faith slots are not loaded."); t:Check(true, "read"); return end
    local d = X.Diagnostics()
    t:Fact("echoes.slots.status", tostring(d.status) .. (d.why and (" (" .. d.why .. ")") or ""))
    for unit, state in pairs(d.units) do t:Fact("echoes.slots." .. unit, tostring(state)) end
    t:Fact("echoes.slots.auraContainerTemplate", tostring(_G.CustomAuraContainerTemplate ~= nil or C_AuraContainerUtil ~= nil))
    t:Check(true, "read")
end }

TL.Case{ id = "echoes.dawn.facts", cat = "echoes", class = "readonly", budget = 3, run = function(t)
    local D = R.EchoesDawn
    if not D then t:Note("Dawnweaver is not loaded."); t:Check(true, "read"); return end
    local art = D.Art()
    t:Fact("echoes.dawn.theme", tostring(R.EchoesConfig.Get("theme")) .. ", running " .. tostring(D.Running()))
    t:Fact("echoes.dawn.ppu", ("%.3f physical px per unit"):format(D.ppu or 0))
    if art then
        local w = art:GetWidth() or 0
        t:Fact("echoes.dawn.borderUnits", ("%.1f"):format(w))
        t:Fact("echoes.dawn.borderVariant", tostring(D.Path("border", w * (D.ppu or 1))):gsub("^.*\\", ""))
    end
    local errs = D.Errors()
    t:Fact("echoes.dawn.layerErrors", #errs == 0 and "none" or table.concat(errs, " | "))
    t:Check(true, "read")
end }
