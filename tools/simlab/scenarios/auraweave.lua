-- Construction and handler-level selection only; no pointer hit-test or native
-- aura APIs are replaced or fed fake data.
-- Studio owns simulated sample playback; it must remain separate from live tracking.
local R, P = TwichUI, SIMLAB_PARAMS or {}
A_Admin.SetManualClock(GetTime())
Lab.Solo()
local pages = { design = "auraweave", auras = "auraweaveAuras",
    position = "auraweavePosition", profiles = "auraweaveProfiles" }
local C = R.AuraweaveConfig
local baseline, wasEnabled
Lab.Step("integration-contract", function()
    assert(C, "Auraweave configuration loaded from core TOC")
    baseline = Lab.Digest(C.Snapshot())
    wasEnabled = R:Enabled("auraweave")
    Lab.Check("init", "native-namespace", "table", type(R.AuraweaveNative))
    Lab.Check("init", "appearance-namespace", "table", type(R.AuraweaveAppearance))
    Lab.Check("init", "position-namespace", "table", type(R.AuraweavePosition))
    Lab.Check("init", "native-status-api", "function", type(R.AuraweaveNative.Status))
end)
Lab.Step("open-studio-page", function()
    local key = assert(pages[P.pose or "design"], "known Auraweave pose")
    local ok, why, view = Lab.Open(key)
    Lab.Check("construct", "page-opened", true, ok == true)
    Lab.Check("construct", "requested-page", key, R.SettingsUI.Selected())
    Lab.Check("construct", "view-created", true, view ~= nil)
    Lab.Check("construct", "settings-visible", true, R.SettingsUI.IsShown() == true)
    Lab.Check("state", "opening-preserves-config", baseline, Lab.Digest(C.Snapshot()))
    Lab.Check("state", "opening-preserves-switch", wasEnabled, R:Enabled("auraweave"))
    Lab.Say("qualification", "simulated Studio only; native combat, real fonts, EUI anchoring and game duration drain NOT established")
end)
if (P.pose or "design") == "design" then
    Lab.Step("select-preview-fill", function()
        local studio = R.AuraweaveStudio
        local preview = studio.Frame().preview
        local row = assert(preview.rows[1], "simulated row was constructed")
        row.hits.fill:Click() -- addon-owned sample only, never a native aura button
        Lab.Settle(.2)
        Lab.Check("interact", "fill-opens-inspector", "fill", studio.Part())
        Lab.Check("interact", "fill-control-shown", true, R.SettingsKit.rowsById.auraweavePalette:Shown())
        Lab.Check("interact", "other-inspector-hidden", false, R.SettingsKit.rowsById.auraweaveHeight:Shown())
        Lab.Check("state", "selection-preserves-config", baseline, Lab.Digest(C.Snapshot()))
    end)
end
Lab.Finish()
