-- TwichUI Developer Lab: the few pieces the window and the stages share, all drawn with the Quiet Forged components.
local R = TwichUI
local DL = R.DevLab
local D, C = R.DesignTheme, R.DesignComponents
local UI = { stages = {}, tabs = {}, tabOrder = {} }
DL.UI = UI

function UI.Context()
    if not UI.ctx then
        D.RegisterFonts()
        UI.ctx = D.New(R.DesignAppearance and R.DesignAppearance.Overrides())
    end
    return UI.ctx
end

-- sizes are given for a dense tool; the shared type scale reads larger, so every one is lifted toward it
function UI.Text(parent, text, role, color, size)
    size = size and size + 2
    local ctx = UI.Context()
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetJustifyH("LEFT")
    fs:SetText(text or "")
    ctx:Bind(parent, function() ctx:Font(fs, role or "body", color, size) end)
    ctx:Font(fs, role or "body", color, size)
    return fs
end

function UI.Paint(fs, role) fs:SetTextColor(UI.Context():Color(role)) end

function UI.Frame(parent, kind) return C.Frame(UI.Context(), kind or "Frame", parent) end

function UI.Panel(parent, w, h)
    local f = C.Panel(UI.Context(), parent, false, nil, "panel")
    f:SetSize(w, h)
    local edge = C.Fill(UI.Context(), f, "separator", 1, "BORDER")
    edge:ClearAllPoints()
    edge:SetPoint("TOPLEFT"); edge:SetPoint("TOPRIGHT"); edge:SetHeight(1)
    return f
end

function UI.Fill(parent, role, alpha, layer) return C.Fill(UI.Context(), parent, role, alpha, layer) end

function UI.Swatch(parent, r, g, b, a, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetColorTexture(r, g, b, a or 1)
    return t
end

function UI.Button(parent, label, width, click, variant)
    return C.Button(UI.Context(), parent, label, width, variant, click, 28)
end

-- a plain status bar whose fill is a colored texture, so it needs no art file
function UI.Bar(parent)
    local bar = CreateFrame("StatusBar", nil, parent)
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetColorTexture(1, 1, 1, 1)
    bar:SetStatusBarTexture(fill)
    return bar
end

function UI.Scroll(parent) return C.Scroll(UI.Context(), parent) end

-- a multi-line box whose text can be selected and copied
function UI.CopyBox(parent)
    local scroll, content = UI.Scroll(parent)
    local box = CreateFrame("EditBox", nil, content)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetMaxLetters(0)
    box:SetPoint("TOPLEFT", 8, -8)
    box:SetFontObject("GameFontHighlight")
    box:SetJustifyH("LEFT")
    box:SetScript("OnEscapePressed", box.ClearFocus)
    scroll:HookScript("OnHide", function() box:ClearFocus() end)
    local measure = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    measure:Hide()
    local function Size(text)
        local width = math.max(100, scroll:GetWidth() - 16)
        box:SetWidth(width)
        measure:SetWidth(width)
        measure:SetText(text)
        local h = math.max(20, (measure:GetStringHeight() or 0) + 24)
        box:SetHeight(h)
        content:SetHeight(h + 16)
    end
    function scroll:SetCopyText(text)
        box:SetText(text)
        box:SetCursorPosition(0)
        Size(text)
        self:SetVerticalScroll(0)
    end
    function scroll:SelectAll() box:SetFocus(); box:HighlightText() end
    return scroll
end

-- id: adapter id; def = { build(parent) -> stage, render(stage, run) }
function UI.Stage(id, def) UI.stages[id] = def end

-- def = { id, label, build(panel), show(panel), hide(panel) }
function UI.Tab(def)
    if not UI.tabs[def.id] then UI.tabOrder[#UI.tabOrder + 1] = def.id end
    UI.tabs[def.id] = def
end

local CLASS_FALLBACK = { PRIEST = { 1, 1, 1 }, WARRIOR = { 0.78, 0.61, 0.43 }, MAGE = { 0.25, 0.78, 0.92 },
    ROGUE = { 1, 0.96, 0.41 }, HUNTER = { 0.67, 0.83, 0.45 }, PALADIN = { 0.96, 0.55, 0.73 },
    DRUID = { 1, 0.49, 0.04 }, SHAMAN = { 0, 0.44, 0.87 }, WARLOCK = { 0.53, 0.53, 0.93 } }
function UI.ClassColor(class)
    local c = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    local f = CLASS_FALLBACK[class]
    if f then return f[1], f[2], f[3] end
    return 0.6, 0.6, 0.6
end
