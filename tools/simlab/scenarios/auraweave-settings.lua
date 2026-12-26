-- Focused simulator check. Pass the file in DEVLAB_RUN with DEVLAB_EXTRA=TwichUI_TestLab.
-- Only the simulator supplies cursor data. No real spellbook or profile is required.
local R = TwichUI
R.DevLab.Window.Toggle()
assert(C_AddOns.LoadAddOn("TwichUI_TestLab"))
assert(R:OpenSettings("auraweave"))
local S, P, C = R.SettingsCenter, R.AuraweaveSettings, R.AuraweaveConfig
local w, motion = S.Workspace(), R.Experience.Motion
local initial = C.Get("customSpells")
local function Focus(tab, ids)
    for _, id in ipairs(ids) do
        assert(w:FocusSetting(id) and w.combatActiveTab == tab, id)
    end
end
Focus("spells", { P.customAppearance, P.playerEffects, P.spells[1].id, P.spells[2].id })
Focus("overview", { "auraweaveMaxDuration", "auraweavePlayerMaxDuration", "auraweaveHelpfulLimit" })
Focus("visibility", { "auraweavePlayerWidth", "auraweaveWidth" })
Focus("appearance", { "auraweaveSpellColors", "auraweaveCrestIntensity", "auraweaveBoundaryStyle", "auraweaveScope", "auraweavePreset" })
w.review.auraPlayback(false)
motion.Advance(.25)
assert(not motion.Running(R.AuraweavePainted, "painted-preview"))
w.review.auraPlayback(true)
motion.Advance(.3)
assert(motion.Running(R.AuraweavePainted, "painted-preview"))
S.Close()
S.reviewPrivacy = true
local plan = R.TestLab.MigrationReview.SettingsCleanPlan("auraweave")
assert(#plan == 9)
for _, pose in ipairs(plan) do
    local frame, _, why, details = pose.open()
    assert(frame, pose.id .. " " .. tostring(why))
    assert(details.visible(), pose.id)
    local d = S.ReviewDiagnostics()
    assert(d.combat and d.combat.tabs == 4 and d.combat.unmapped == "", pose.id)
    if pose.id == "auraweave-search" then
        assert(d.focusedVisible and d.focusedRow == P.customAppearance, "search focus")
    end
    S.Close()
    assert(not motion.Running(R.AuraweavePainted, "painted-preview"), "hidden animation")
end
assert(C.Get("customSpells") == initial)
S.reviewPrivacy = false
assert(R:OpenSettings("auraweave"))
w = S.Workspace()
assert(w.review.auraCustom())
local selector, cursor = w.focus[P.customAppearance], GetCursorInfo
GetCursorInfo = function() return "spell", nil, nil, 139 end
local drag = selector:GetScript("OnReceiveDrag")
assert(drag(selector) and drag(selector))
GetCursorInfo = cursor
local function List() return C.CustomList(C.Get("customSpells")) end
assert(#List() == 1 and List()[1].ids[1] == 139, "duplicate spell")
local function Find(root, match)
    if not root:IsVisible() then return end
    if match(root) then return root end
    for _, child in ipairs({root:GetChildren()}) do
        local result = Find(child, match)
        if result then return result end
    end
end
local function Click(text)
    local button = Find(w, function(f)
        if not f:IsObjectType("Button") or not f:GetScript("OnClick") then return end
        for _, region in ipairs({f:GetRegions()}) do
            if region.GetText and region:GetText() == text then return true end
        end
    end)
    assert(button, text)
    button:GetScript("OnClick")(button)
end
Click("Poison")
assert(List()[1].theme == "paintedpoison")
local swatch = assert(Find(w, function(f) return f.Picker and f.Open and f._CommitColor end))
local popup = swatch:Open()
assert(popup:SetHex("71B9FF") and popup:AcceptColor())
assert(List()[1].tinted and List()[1].color == "FF71B9FF")
Click("Reset tint")
assert(not List()[1].tinted and List()[1].theme == "paintedpoison")
A_Print("DEVLAB Auraweave settings checks passed")
