-- Development-only Auraweave acceptance catalog. No aura values or native
-- display geometry are read. The optional sweep visits addon-owned Settings.
local R = TwichUI
local TL, Review = R.TestLab, {}
TL.AuraweaveReview = Review
local active
local pages = {
    { "auraweave", "Design" }, { "auraweaveAuras", "Auras" },
    { "auraweavePosition", "Position" }, { "auraweaveProfiles", "Profiles" },
}

TL.Category{ id = "auraweave", label = "Auraweave capability facts",
    blurb = "Configuration and public capability summary only; no aura inspection or gameplay qualification." }
TL.Case{ id = "auraweave.integration.facts", cat = "auraweave", class = "readonly", budget = 3, run = function(t)
    local N = R.AuraweaveNative
    if not N or type(N.Status) ~= "function" then t:Skip("Auraweave native module is unavailable in this build.") end
    -- Status is explicitly a plain, non-aura contract. Never dump arbitrary tables.
    local status = N.Status()
    t:Check(type(status) == "table", "public capability summary is available")
    if type(status) == "table" then
        for _, key in ipairs({ "capability", "anchor", "pending", "fallback", "reloadRequired" }) do
            local value = status[key]
            if type(value) == "boolean" or type(value) == "string" then
                t:Fact("auraweave." .. key, type(value) == "string" and value:sub(1, 180) or value)
            end
        end
    end
    t:Fact("auraweave.live.acceptance", "pending owner gameplay qualification")
    t:Note("Facts do not prove native drain, combat safety, retargeting, EUI anchoring or visuals. See docs/auraweave.md.")
end }

TL.Category{ id = "auraweave-review", label = "Auraweave Studio native review", optin = true,
    blurb = "Owner-started four-page native capture; start with TwichUI.TestLab.AuraweaveReview.Start(). No configuration edits." }
TL.Case{ id = "auraweave.review.studio", cat = "auraweave-review", class = "readonly", budget = 35, run = function(t)
    if not active then t:Skip("Start through TwichUI.TestLab.AuraweaveReview.Start().") end
    local Live = TL.Live
    for number, page in ipairs(pages) do
        if InCombatLockdown() then TL.Runner.Stop("combat"); return end
        local ok = R:OpenSettings(page[1])
        t:Check(ok == true, "opened " .. page[2] .. " in existing Settings")
        if not ok then return end
        local UI = R.SettingsUI
        t:Wait(.7)
        local function Visible()
            return active and not InCombatLockdown() and UI.IsPageActive(page[1])
        end
        if not t:Check(Visible(), "requested Studio tab is visible") then return end
        local frame = UI.Frame()
        -- Only the independent Settings window is inspected, never native rows.
        local truncated = Live.Layout(t, frame, frame, "auraweave." .. page[2]:lower())
        Live.Capture(t, number, "auraweave-" .. page[2]:lower(), truncated, Visible)
        if not Visible() then return end
    end
    t:Fact("auraweave.visual.verdict", "pending owner screenshot review; preview values are simulated")
    Live.Diagnostics(t)
end }

function Review.Start()
    local UI, Live = R.SettingsUI, TL.Live
    if TL.Runner.Active() or InCombatLockdown() or (UI and UI.IsShown()) or not Live then return false end
    if not R.AuraweaveConfig then return false end
    if not Live.Begin("AW") then return false end
    active = true
    local lab = TL.Window.Frame()
    if lab then lab:Hide() end
    local function Done(summary)
        active = nil
        if R.SettingsUI and R.SettingsUI.IsShown() then R.SettingsUI.Close() end
        Live.End()
        TL.Window.Show()
        if summary then TL.Window.OnDone(summary) end
    end
    local ok = TL.Runner.Start(TL.Select({ ["auraweave-review"] = true }), {
        cats = { "auraweave-review" }, onDone = Done,
    })
    if not ok then Done() end
    return ok
end
