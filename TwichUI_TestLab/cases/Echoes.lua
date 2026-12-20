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

-- Messenger diagnostics describe addon-owned setup only. Never ask a native slot whether it is visible,
-- or inspect a native animation: those answers are not a recipient-tracking interface.
TL.Case{ id = "echoes.messenger.facts", cat = "echoes", class = "readonly", budget = 3, run = function(t)
    local M = R.EchoesMessenger
    if not (M and M.Diagnostics) then t:Skip("Divine Messenger is not loaded.") end
    local d = M.Diagnostics()
    t:Note("Setup metadata only. No aura identity, charge, native visibility or animation progress is read.")
    t:Fact("echoes.messenger.status", tostring(d.status))
    t:Fact("echoes.messenger.clientAcceptance", "pending manual gameplay tests")
    for _, key in ipairs({ "running", "pending", "entries", "bound", "failed", "ambient", "arrival", "count", "flight", "trackerTableRefused", "portraitTableRefused" }) do
        local value = d[key]
        if type(value) == "number" or type(value) == "boolean" or type(value) == "string" then
            t:Fact("echoes.messenger." .. key, value)
        end
    end
    for provider, count in pairs(d.providers or {}) do
        t:Fact("echoes.messenger.provider." .. provider, count)
    end
    t:Check(type(d.status) == "string", "messenger reports setup status")
end }

TL.Case{ id = "echoes.messenger.layout", cat = "echoes", class = "readonly", budget = 3, run = function(t)
    local M = R.EchoesMessenger
    if not (M and M.Preview and M.IsPreview and M.PreviewFrame) then t:Skip("Divine Messenger preview is not loaded.") end
    t:Note("SYNTHETIC: made-up recipient frame and artwork. Checks layout only, never combat application or bounces.")
    local wasOn = M.IsPreview()
    local ok = pcall(function()
        M.Preview(true)
        local f = M.PreviewFrame()
        t:Check(M.IsPreview() and f ~= nil, "synthetic messenger preview starts")
        if not f then return end
        local l, b, width, height = f:GetRect()
        local scale = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
        t:Check(l and b and width and height and width > 0 and height > 0 and
            l * scale >= -1 and b * scale >= -1 and (l + width) * scale <= UIParent:GetWidth() + 1 and
            (b + height) * scale <= UIParent:GetHeight() + 1, "synthetic messenger preview fits UIParent")
        t:Fact("echoes.messenger.preview.width", width)
        t:Fact("echoes.messenger.preview.height", height)
    end)
    if not wasOn then M.Preview(false) end
    t:Check(ok, "synthetic layout completed without a Lua error")
    t:Check(M.IsPreview() == wasOn, "preview state restored after layout check")
end }

-- Owner opens the redesigned settings page first. Only settings-owned frames
-- are inspected; the live native aura slots are never traversed.
TL.Case{ id = "echoes.settings.layout", cat = "echoes", class = "readonly", budget = 3, run = function(t)
    local UI, K, companion = R.SettingsUI, R.SettingsKit, R.SettingsCompanion
    if not (UI and UI.IsShown() and UI.Selected() == "echoesOfFaith") then
        t:Skip("Open TwichUI Settings > Echoes of Faith before this settings layout check.")
    end
    local view = UI.View("echoesOfFaith")
    t:Check(view and view.taskButtons and #view.taskButtons == 4, "four focused Echoes tasks are available")
    for _, id in ipairs({ "echoesMessengerPlacement", "echoesMessengerPoint", "echoesMessengerSide", "echoesMessengerX", "echoesMessengerY" }) do
        t:Check(K.rowsById[id] ~= nil, "placement control registered: " .. id)
    end
    if TL.Live then TL.Live.Layout(t, UI.Frame(), UI.Frame(), "echoes.settings") end
    if companion and companion.Active() == "echoesOfFaith" and companion.Frame() then
        if TL.Live then TL.Live.Layout(t, companion.Frame(), companion.Frame(), "echoes.sample") end
        t:Note("The live sample uses made-up recipients and charges; native combat tracking is not tested.")
    else
        t:Note("The contextual sample is hidden. Choose Show sample to inspect its layout too.")
    end
end }
