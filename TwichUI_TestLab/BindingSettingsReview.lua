-- Native Settings Center evidence with read-only review fixtures.
local R = TwichUI
local TL = R.TestLab
local Live = TL.Live
local Review, session = {}, nil
TL.BindingSettingsReview = Review

local poses = {
    { "overview-materials", "actionBars", "overview", "iron" },
    { "overview-expanded", "actionBars", "overview", "brass", "expanded" },
    { "designer-shared", "actionBars", "designer", "shared" },
    { "designer-selection", "actionBars", "designer", "bar1", "key:1" },
    { "workshop-library", "actionBars", "workshop", "fire" },
    { "workshop-inherited", "actionBars", "workshop", nil, -1 },
    { "workshop-disabled", "actionBars", "workshop", nil, -3 },
    { "workshop-reduced", "actionBars", "workshop", "holy", -1, true },
    { "bindings-editor", "bindings", "bindings", "editor" },
    { "bindings-conditions", "bindings", "bindings", "conditions" },
    { "bindings-organization", "bindings", "bindings", "organization" },
    { "bindings-override", "bindings", "bindings", "override" },
    { "keyboard-base", "bindings", "bindings", "map" },
    { "keyboard-combined", "bindings", "bindings", "modifiers" },
    { "keyboard-mouse", "bindings", "bindings", "mouse" },
    { "quick-bind-conflict", "bindings", "quick", true },
    { "quick-bind-cancelled", "bindings", "quick", false },
}
Review.PoseCount = #poses

local function Show(center, pose)
    local surface, ok
    if session.quick then session.quick:Hide(); session.quick = nil end
    center.Open(pose[2])
    center.ScrollToTop()
    if pose[3] == "overview" then
        center.ReviewState("combatTab", "overview")
        ok = center.ReviewState("barOverview", pose[4], pose[5])
        center.ReviewState("barScene", pose[5] and "cooldown" or "idle")
    elseif pose[3] == "designer" then
        ok = center.ReviewState("barDesigner", pose[4] == "shared" and R.ActionBars.SHARED or pose[4], pose[5])
    elseif pose[3] == "workshop" then
        center.ReviewState("combatTab", "spellcraft")
        local w = center.Workspace()
        if w and w.ReviewSpellcraft then
            surface = w:ReviewSpellcraft("idle", pose[4], nil, { time = pose[6] and .045 or .24,
                intensity = 1, spell = pose[5], reduced = pose[6] })
            ok = surface ~= nil
        end
    else
        ok = center.ReviewState("bindingSettings", "editor")
        if pose[3] == "quick" then
            local w = center.Workspace()
            if w and R.QuickBind.ReviewGuide then
                local quick = session.guides[pose[4] and 1 or 2]
                if not quick then
                    quick = R.QuickBind.ReviewGuide(center.Frame(), w.ctx, pose[4])
                    session.guides[pose[4] and 1 or 2] = quick
                end
                session.quick = quick
                if quick then quick:Show() end
                ok = quick ~= nil
            end
        else ok = center.ReviewState("bindingSettings", pose[4]) end
    end
    return ok, surface
end

TL.Category { id = "spellcraft-settings", label = "Spellcraft Settings native evidence", optin = true }
TL.Case { id = "spellcraft-settings.capture", cat = "spellcraft-settings", class = "owned", budget = 60, run = function(t)
    if not session then t:Skip("Start with /tuilab design capture spellcraft settings.") end
    local center = R.SettingsCenter
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata
    t:Fact("source.revision", metadata and metadata("TwichUI_TestLab", "X-TwichUI-Revision") or "unavailable")
    t:Fact("source.base", metadata and metadata("TwichUI_TestLab", "X-TwichUI-Source-Base") or "unavailable")
    t:Fact("evidence.kind", "native-client-screenshot")
    t:Fact("capture.mode", "spellcraft")
    t:Fact("capture.spellcraft.selection", "settings")
    t:Fact("capture.expected", #poses)
    t:Fact("capture.fixture", "read-only settings; no binding or profile writes")
    t:Fact("effective.scale", UIParent:GetEffectiveScale())
    t:Fact("logical.width", UIParent:GetWidth())
    t:Fact("logical.height", UIParent:GetHeight())
    local pw, ph = GetPhysicalScreenSize()
    t:Fact("physical.width", pw); t:Fact("physical.height", ph)
    for index, pose in ipairs(poses) do
        local ok, surface = Show(center, pose)
        t:Check(ok, "the requested Settings Center review state opened")
        if not ok then return end
        local workspace = center.Workspace()
        if pose[3] == "overview" then
            local detail = workspace.arrangementEvidence
            t:Check(detail and detail.bars >= 1 and (not pose[5] or detail.arrangement == pose[5] and detail.bars == 4),
                "the large preview includes the complete arrangement")
            if detail then
                t:Fact(("p%02d.arrangement.preview"):format(index), detail.arrangement)
                t:Fact(("p%02d.arrangement.bars"):format(index), detail.bars)
            end
        end
        if pose[1]:match("^keyboard") then
            local detail = workspace:BindingMapReviewDetails()
            t:Check(detail and detail.legend == 6, "keyboard legend includes all binding states")
            if pose[4] ~= "map" then
                local expected = pose[4] == "mouse" and "BUTTON3" or "CTRL-SHIFT-F"
                t:Check(detail and detail.selected == expected and detail.edit, "selected key exposes its binding editor")
            end
            if detail then
                t:Fact(("p%02d.keyboard.layer"):format(index), detail.layer == "" and "base" or detail.layer)
                t:Fact(("p%02d.keyboard.state"):format(index), detail.state or "no key selected")
            end
        end
        local function Visible()
            return center.IsShown() and center.Workspace() == workspace and workspace:IsVisible()
                and (not surface or surface:IsVisible()) and not InCombatLockdown()
        end
        local prefix = ("p%02d"):format(index)
        t:Fact(prefix .. ".origin", "read-only production Settings Center")
        if Live.Capture(t, index, "spellcraft-settings-" .. pose[1], nil, Visible, true, function()
            Live.Layout(t, center.Frame(), workspace, prefix, nil, true)
            return true
        end, prefix, { requireUnobstructed = true }) == false then return end
    end
    center.Close()
    if session.quick then session.quick:Hide() end
    local held = 0
    R.Experience.Effects.Each(function(handle)
        if handle.opts.preview and handle.recipe:match("^spellcraft%.") then held = held + 1 end
    end)
    t:Fact("closed.spellcraft.previews", held)
    t:Check(held == 0, "closing settings releases Spellcraft previews")
    Live.Diagnostics(t)
end }

function Review.Start()
    if session or TL.Runner.Active() or InCombatLockdown() then return false end
    if R.SettingsLauncher and not R.SettingsCenter then R.SettingsLauncher.Load() end
    local center = R.SettingsCenter
    if not (center and center.SpellcraftWorkshop and center.ReviewState) or center.IsShown()
        or (R.SettingsUI and R.SettingsUI.IsShown()) or (R.QuickBind and R.QuickBind.open) then
        R.Print("Close Settings and Quick Bind, then start the settings review outside combat.")
        return false
    end
    if not Live.Begin("SETTINGS") then return false end
    local original, privacy = center.Selected(), center.reviewPrivacy
    session = { guides = {} }
    center.reviewPrivacy = true
    local function Done(summary)
        if session.quick then session.quick:Hide() end
        center.Close()
        center.RestoreReviewRoute(original)
        center.reviewPrivacy = privacy
        session = nil
        local run = Live.End()
        if summary then Live.Finish(summary, run) end
    end
    local ok = TL.Runner.Start(TL.Select({ ["spellcraft-settings"] = true }), {
        cats = { "design-studio" }, onDone = Done,
    })
    if not ok then Done() end
    return ok
end
