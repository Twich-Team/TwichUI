-- Shared Quiet Forged fills. Native status bars keep ownership of the value;
-- the optional finish attaches only to the filled area of our ordinary widgets.
local R = TwichUI
local C, Theme = R.DesignComponents, R.DesignTheme
local M = {
    materials = {
        { "forged_satin", "Forged Satin" }, { "gilded_enamel", "Gilded Enamel" }, { "living_vitals", "Living Vitals" },
        { "quiet_ink", "Quiet Ink" }, { "living_ink", "Living Ink" }, { "enchanted_ink", "Enchanted Ink" },
        { "refined_satin", "Refined Satin" }, { "forged_pigment", "Forged Pigment" },
    },
    tracks = { { "charcoal_track", "Charcoal Track" }, { "graphite_track", "Graphite Track" } },
    finishes = { { "top_light", "Top Light" }, { "bottom_shade", "Bottom Shade" }, { "ink_filament", "Ink Filament" } },
}
R.StatusBarMaterials = M
local root = Theme.Root .. [[StatusBars\]]
local files, trackFiles, finishFiles = {}, {}, {}
for _, row in ipairs(M.materials) do
    files[row[1]] = root .. row[1] .. ".tga"
    files["twui.status." .. row[1]] = files[row[1]]
end
for _, row in ipairs(M.tracks) do trackFiles[row[1]] = root .. row[1] .. ".tga" end
for _, row in ipairs(M.finishes) do finishFiles[row[1]] = root .. row[1] .. ".tga" end

function M.Path(id) return files[id] end
R:OnInit(function()
    local media = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not (media and R:Enabled("media")) then return end
    for _, row in ipairs(M.materials) do media:Register("statusbar", row[2], M.Path(row[1])) end
end)

function M.Attach(frame, bar, fill, defaultPath)
    local material, finish, motion, finishName, backdrop, layer, offset
    local function Refresh()
        if not layer then return end
        local lo, hi = bar:GetMinMaxValues()
        local portion = hi > lo and math.max(0, math.min(1, (bar:GetValue() - lo) / (hi - lo))) or 0
        layer:SetShown(finish ~= nil and portion > 0)
        if finish and portion > 0 then
            local invert = bar.GetReverseFill and bar:GetReverseFill()
            local origin = invert and 1 - portion or 0
            local pad = offset or 0
            layer:SetTexCoord(origin * (1 - pad), (origin + portion) * (1 - pad) + pad, 0, 1)
        end
    end
    local function Stop()
        if motion then motion.Cancel(frame, "status-finish") end
        offset = nil
        if layer then layer:SetAlpha(.44); Refresh() end
    end
    function frame:SetMaterial(id, track, overlay, style)
        local path = M.Path(id)
        if not path and not material and not backdrop then return end
        if path ~= material then
            if bar:SetStatusBarTexture(path or defaultPath) == false then
                bar:SetStatusBarTexture(defaultPath)
                path = nil
            end
            material = path
        end
        if not backdrop then
            backdrop = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
            backdrop:SetAllPoints(bar)
            layer = bar:CreateTexture(nil, "OVERLAY")
            bar:HookScript("OnValueChanged", Refresh)
            frame:HookScript("OnHide", Stop)
        end
        backdrop:SetShown(material ~= nil)
        if material then
            backdrop:SetTexture(trackFiles[track] or trackFiles.charcoal_track)
            backdrop:SetVertexColor(unpack(style and style.trackTint or { 1, 1, 1 }))
            backdrop:SetAlpha(style and style.trackOpacity or 1)
        end
        local nextFinish = material and finishFiles[overlay]
        if nextFinish ~= finish then
            finish, finishName = nextFinish, overlay
            if finish then layer:SetTexture(finish); layer:SetAlpha(.44) end
        end
        fill = bar:GetStatusBarTexture()
        if fill then layer:SetAllPoints(fill) end
        Refresh()
    end
    function frame:ReplayMaterial(policy)
        local X = R.Experience
        if not (X and X.Motion and layer and finish and finishName == "ink_filament" and self:IsVisible()) then return false end
        local view = policy or X.Resolve()
        if view.reduced or not view.decorative then Stop(); return false end
        motion = X.Motion
        return motion.Play(self, "status-finish", { duration = .65, moves = true, ease = "linear",
            apply = function(_, p)
                if X.Reduced() then Stop(); return end
                offset = .12 * math.sin(math.pi * p)
                layer:SetAlpha(.44 + .12 * math.sin(math.pi * p))
                Refresh()
            end,
            done = function() offset = nil; layer:SetAlpha(.44); Refresh() end })
    end
end
