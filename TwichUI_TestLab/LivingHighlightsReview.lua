-- Native-client evidence with isolated action slots. All conditions are fixtures.
local R = TwichUI
local TL, C = R.TestLab, R.DesignComponents
local Live = TL.Live
local Review = {}
TL.LivingHighlightsReview = Review

local D, M = R.BarGlowDraw, R.Experience and R.Experience.Motion
local frame, rows, status
local PROC, RULE, REMINDER = "highlightPreviewProc", "highlightPreviewRule", "highlightPreviewReminder"
local METAL = R.GlowStyles and R.GlowStyles.METAL
local PALETTES = { METAL, "living-signal", "living-holy", "living-arcane", "living-fire", "living-frost", "living-nature" }

local function Style(look, motion)
    return { look = look, color = "ffe7d3a0", opacity = 100, size = 100,
        speed = 100, motion = motion or "moving", thickness = 2 }
end

local function Label(ctx, text, y, role)
    local label = C.Text(ctx, frame, role, text)
    label:SetPoint("TOP", frame, "TOP", 0, -y)
    return label
end

local function Build()
    if frame then return end
    local ctx, A, K = R.DesignTheme.New(), R.ActionBars, R.ActionBarLook
    frame = C.Frame(ctx, "Frame", UIParent)
    frame:SetFrameStrata("DIALOG")
    frame:SetPoint("CENTER")
    frame:SetSize(510, 316)
    frame:Hide()
    C.Floating(ctx, UIParent, frame)
    Label(ctx, "Living Highlights", 22, "windowTitle")
    status = Label(ctx, "", 58, "body")
    rows = {}
    local ppu = R.DesignTheme.PixelsPerUnit(frame)
    for i, fixture in ipairs({ { 25, "iron", "slim" }, { 32, "brass", "medium" }, { 40, "minimal", "broad" } }) do
        Label(ctx, ("%d px  ·  %s %s"):format(unpack(fixture)), 94 + (i - 1) * 64, "supporting")
        local host = C.Frame(ctx, "Frame", frame)
        host:SetPoint("TOP", frame, "TOP", 0, -111 - (i - 1) * 64)
        local sample = K.Sample(host, "bar1", true)
        local v = {}
        for key, setting in pairs(A.SETTINGS) do v[key] = setting.default end
        v.frame, v.trimWeight = fixture[2], fixture[3]
        v.size, v.spacing = fixture[1] / ppu, 4 / ppu
        v.buttons, v.perLine, v.numbers = #PALETTES + 1, #PALETTES + 1, "on"
        v.keyCorner, v.nameShow = "TOPLEFT", false
        host:SetSize(sample:Update(v, "cooldown", { isolated = true, variant = K.DefaultSocketVariant }))
        rows[i] = sample.cells
    end
end

local function Release(immediate)
    if not rows then return end
    for _, cells in ipairs(rows) do
        D.Release(REMINDER, cells[2], immediate)
        D.Release(RULE, cells[2], immediate)
        for _, cell in ipairs(cells) do D.Release(PROC, cell, immediate) end
    end
end

function Review.Start()
    if not (D and M and METAL and R.ActionBarLook) or TL.Runner.Active() or InCombatLockdown() then return false end
    if not Live.Begin("LIVING HIGHLIGHTS") then return false end
    Build()
    frame:Show()
    local function Done(summary)
        Release(true)
        frame:Hide()
        local run = Live.End()
        if summary then Live.Finish(summary, run) end
    end
    local ok = TL.Runner.Start(TL.Select({ ["living-highlights"] = true }), {
        cats = { "living-highlights" }, onDone = Done,
    })
    if not ok then Done() end
    return ok
end

TL.Category { id = "living-highlights", label = "Living Highlights native evidence", optin = true }
TL.Case { id = "living-highlights.capture", cat = "living-highlights", class = "owned", budget = 45, run = function(t)
    if not frame or not frame:IsShown() then t:Skip("Start with /tuilab design capture highlights.") end
    local meta = C_AddOns and C_AddOns.GetAddOnMetadata
    local w, h = GetPhysicalScreenSize()
    t:Fact("source.revision", meta and meta("!!!TwichUI", "X-Build") or "unavailable")
    t:Fact("capture.expected", 9)
    t:Fact("capture.fixture", "Native client, synthetic claims on production-rendered buttons")
    t:Fact("physical.width", w); t:Fact("physical.height", h)
    local function Capture(i, caption, winner, change)
        status:SetText(caption)
        local function Visible() return frame:IsVisible() and not InCombatLockdown() end
        return Live.Capture(t, i, caption, nil, Visible, true, function()
            if change then for _, cells in ipairs(rows) do change(cells) end end
            for _, cells in ipairs(rows) do
                t:Check(D.WinnerOf(cells[2]) == winner, "expected highlight owns the sample")
            end
            local count, loops = M.Count()
            t:Fact(("pose.%02d.motion"):format(i), ("%d active / %d loops"):format(count, loops))
            return true
        end, ("pose.%02d"):format(i)) ~= false
    end
    if not Capture(1, "Resting", nil) then return end
    if not Capture(2, "Proc activation", PROC, function(cells) D.Request(PROC, cells[2], Style(METAL)) end) then return end
    t:Wait(3.1)
    if not Capture(3, "Proc sustained", PROC) then return end
    if not Capture(4, "Action Bar Glow takes priority", RULE, function(cells) D.Request(RULE, cells[2], Style("living-fire")) end) then return end
    if not Capture(5, "Reminder takes priority", REMINDER, function(cells) D.Request(REMINDER, cells[2], Style("living-signal")) end) then return end
    if not Capture(6, "Lower priority returns", RULE, function(cells) D.Release(REMINDER, cells[2]) end) then return end
    if not Capture(7, "Proc expiry", nil, function(cells) D.Release(RULE, cells[2]); D.Release(PROC, cells[2]) end) then return end
    if not Capture(8, "After expiry", nil) then return end
    if not Capture(9, "Static palette comparison", PROC, function(cells)
        for i, look in ipairs(PALETTES) do D.Request(PROC, cells[i + 1], Style(look, "still")) end
    end) then return end
    Release(true)
    Live.Diagnostics(t)
end }
