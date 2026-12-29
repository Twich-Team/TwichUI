local R = TwichUI
local TL, C = R.TestLab, R.DesignComponents
local library = R.StatusBarMaterials
if not library then return end
local G = {}
TL.StatusBarGallery = G

G.poses = {
    { page = "Status Bar Materials", id = "materials-identical-65", materialPose = { fill = 65 } },
    { page = "Status Bar Materials", id = "materials-empty", materialPose = { fill = 0, size = 4 } },
    { page = "Status Bar Materials", id = "materials-full", materialPose = { fill = 100, size = 24, track = "graphite_track", finish = "top_light" } },
    { page = "Status Bar Materials", id = "materials-reduced-ink", materialPose = { fill = 72, size = 14, finish = "ink_filament", reduced = true } },
}
function G.Build(ctx, page)
    local variants, bars = {}, {}
    local level, size, material, track, finish, reduced = 65, 14, "living_ink", "charcoal_track", "none", false
    local tint = { ctx:Color("success") }
    local function Put(f, x, y) f:SetPoint("TOPLEFT", x, -y); return f end
    local function Text(label, x, y, role)
        local text = C.Text(ctx, page, role or "controlLabel", label)
        return Put(text, x, y)
    end
    local function Paint()
        local pixels = R.DesignTheme.PixelsPerUnit(page)
        for _, item in ipairs(variants) do
            local id = item.material or material
            item.frame:SetHeight((item.size or size) / pixels)
            item.frame:SetMaterial(id, track, finish)
            item.bar:SetStatusBarColor(unpack(item.tint or tint))
            item.bar:SetValue(item.level or level)
            if item.text then item.text:SetText(("%d%%"):format(item.level or level)) end
        end
    end
    local function Add(x, y, width, spec)
        local value = spec.level or level
        local label = spec.label and ("%d%%"):format(value) or false
        local frame, bar, text = C.Progress(ctx, page, width, spec.size or size, spec.tint or tint, value, label)
        Put(frame, x, y)
        spec.frame, spec.bar, spec.text = frame, bar, text
        variants[#variants + 1] = spec
        return frame
    end
    local function Menu(entries, value, changed, x, y, width)
        local options = {}
        for _, row in ipairs(entries) do options[#options + 1] = { value = row[1], label = row[2] } end
        return Put(C.Dropdown(ctx, page, width or 146, options, value, function(v) changed(v); Paint() end), x, y)
    end
    Text("Fill (%)", 0, 0)
    local slider = Put(C.Slider(ctx, page, 184, 0, 100, 1, level, function(v) level = v; Paint() end), 0, 25)
    Text("Tint", 205, 0)
    local color = Put(C.ColorPicker(ctx, page, 120, { alpha = false, commit = function(r, g, b) tint = { r, g, b }; Paint() end }), 205, 25)
    color:SetValue(unpack(tint))
    Text("Height", 346, 0)
    local aspect = Menu({ { 4, "4 px" }, { 8, "8 px" }, { 14, "14 px" }, { 24, "24 px" } }, size, function(v) size = v end, 346, 25, 94)
    local trackMenu = Menu(library.tracks, track, function(v) track = v end, 0, 70)
    local finishes = { { "none", "No finish" }, unpack(library.finishes) }
    local finishMenu = Menu(finishes, finish, function(v) finish = v end, 162, 70)
    local function Replay()
        local policy = R.Experience.Compose(nil, "refined", reduced or R.Experience.Reduced())
        for _, item in ipairs(variants) do item.frame:ReplayMaterial(policy) end
    end
    Put(C.Button(ctx, page, "Replay finish", 125, "secondary", Replay), 324, 70)
    local reduce = Put(C.Check(ctx, page, "Reduced motion", false, function(on) reduced = on; Replay() end, false), 0, 109)
    for i, row in ipairs(library.materials) do
        local y = 155 + (i - 1) * 31
        Text(row[2], 0, y)
        bars[i] = Add(160, y, 280, { material = row[1] })
    end
    Text("Gameplay-scale previews", 0, 386, "sectionTitle")
    local examples = {
        { "Durability", "forged_satin", 70, 4, "success" }, { "Reputation", "gilded_enamel", 43, 8, "accentText" },
        { "Mana", "living_vitals", 82, 14, "focus" }, { "Aura", "living_ink", 60, 18, "success" },
        { "Comparison", "refined_satin", 28, 24, "warning" },
    }
    for i, row in ipairs(examples) do
        local y = 421 + (i - 1) * 32
        Text(row[1], 0, y)
        Add(100, y, 168, { material = row[2], level = row[3], size = row[4], tint = { ctx:Color(row[5]) } })
    end
    local trial = Add(295, 471, 145, { label = true })
    Menu(library.materials, material, function(v) material = v end, 295, 422, 145)
    Paint()
    local function Pose(pose)
        level, size, track, finish, reduced = pose.fill or 65, pose.size or 14, pose.track or "charcoal_track", pose.finish or "none", pose.reduced or false
        slider:SetValue(level); aspect:SetValue(size); trackMenu:SetValue(track); finishMenu:SetValue(finish); reduce:SetValue(reduced)
        Paint()
        return trial, bars
    end
    return Pose, 603
end
