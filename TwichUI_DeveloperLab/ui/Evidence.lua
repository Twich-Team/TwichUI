-- TwichUI Developer Lab: evidence. The report of the scenario on screen, to copy, keep or photograph.
local R = TwichUI
local DL = R.DevLab
local UI, W = DL.UI, DL.Window
local box, note, mode = nil, nil, "text"

local function Environment()
    local version, build = "?", "?"
    if GetBuildInfo then local v, b = GetBuildInfo(); version, build = v, b end
    return ("in game %s build %s, TwichUI %s"):format(version, build,
        (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("!!!TwichUI", "Version")) or "?")
end

local function Text()
    local run = W.Run()
    if not run then return "Choose a scenario first." end
    if mode == "json" then return DL.Export.Json(DL.Export.Evidence(run, Environment())) end
    return DL.Export.Text(run, Environment())
end

local function Refresh() box:SetCopyText(Text()) end

local function Saved()
    TwichUIDeveloperLabDB = type(TwichUIDeveloperLabDB) == "table" and TwichUIDeveloperLabDB or {}
    TwichUIDeveloperLabDB.evidence = TwichUIDeveloperLabDB.evidence or {}
    return TwichUIDeveloperLabDB.evidence
end

function DL.SaveEvidence()
    local run = W.Run()
    if not run then return false end
    local list = Saved()
    list[#list + 1] = DL.Export.Json(DL.Export.Evidence(run, Environment()))
    while #list > 20 do table.remove(list, 1) end
    return true, #list
end

UI.Tab{ id = "evidence", label = "Evidence",
    build = function(panel)
        local x = 0
        local function Add(label, w, fn, variant)
            local b = UI.Button(panel, label, w, fn, variant)
            b:SetPoint("TOPLEFT", x, 0)
            x = x + w + 6
            return b
        end
        Add("Text report", 110, function() mode = "text"; Refresh() end)
        Add("JSON", 80, function() mode = "json"; Refresh() end)
        Add("Select all", 100, function() box:SelectAll(); note:SetText("Press Ctrl+C to copy.") end)
        Add("Run to end", 110, function()
            if W.Run() then W.Run():Finish() end   -- none yet when opened straight from /tui dev evidence
            Refresh()
        end)
        Add("All scenarios", 130, function()
            mode = "text"
            box:SetCopyText((DL.Export.Suite(Environment())))
        end)
        Add("Screenshot", 110, function()
            if not Screenshot then note:SetText("Not on this client.") return end
            note:SetText("")
            Screenshot()   -- the client writes it to its Screenshots folder
        end)
        Add("Keep in saved data", 160, function()
            local ok, n = DL.SaveEvidence()
            note:SetText(ok and (n .. " kept. Written to disk at /reload or logout.") or "Nothing to keep.")
        end, "primary")
        note = UI.Text(panel, "", "supporting", "supportText", 12)
        note:SetPoint("TOPLEFT", x + 8, -7)
        local well = UI.Panel(panel, panel:GetWidth(), panel:GetHeight() - 40)
        well:SetPoint("TOPLEFT", 0, -38)
        box = UI.CopyBox(well)
        box:SetPoint("TOPLEFT", 6, -6); box:SetPoint("BOTTOMRIGHT", -14, 6)
    end,
    show = function() note:SetText(""); Refresh() end }
