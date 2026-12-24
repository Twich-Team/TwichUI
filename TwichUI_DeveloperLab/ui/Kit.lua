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

-- the game's own art for a recorded spell key ("spell:123") or item
function UI.SpellIcon(spell, item)
    local texture = item and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)
    local id = spell == "mending" and R.EchoesSpell and R.EchoesSpell.CAST_ID or tonumber((tostring(spell):match("^spell:(%d+)$")))
    if not texture and id and C_Spell and C_Spell.GetSpellTexture then texture = C_Spell.GetSpellTexture(id) end
    return texture or "Interface\\Icons\\INV_Misc_QuestionMark"
end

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

---------------------------------------------------------------------------
-- Pages: cards with a heading and aligned rows, status art, and the same content as plain text to copy
---------------------------------------------------------------------------
local STATUS = { ok = "status_success", bad = "status_failure", warn = "status_warning", wait = "status_pending",
    unknown = "status_unknown" }

function UI.Status(parent, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size or 16, size or 16)
    function t:Set(key)
        local art = STATUS[key]
        if art then self:SetTexture(D.Asset("Controls/" .. art)) end
        self:SetShown(art ~= nil)
    end
    return t
end

local ROW = 26

-- cols = { { x, width }, ... } from the card's left edge. Rows are pooled: Begin, Row..., End (returns the height).
function UI.Card(parent, title, width, cols)
    local card = UI.Panel(parent, width, 60)
    local head = UI.Text(card, title, "sidebarCategory", "accentText", 14)
    head:SetPoint("TOPLEFT", 14, -10); head:SetWidth(width - 28)
    card.head = head
    local rule = UI.Fill(card, "separator", 1, "BORDER")
    rule:ClearAllPoints(); rule:SetPoint("TOPLEFT", 10, -36); rule:SetPoint("TOPRIGHT", -10, -36); rule:SetHeight(1)
    card.cols, card.rows, card.n, card.y = cols, {}, 0, 42

    function card:Begin() self.n, self.y = 0, 42 end

    -- cells = { "text", ... }; opts = { status, color = { per column }, head, click }
    function card:Row(cells, opts)
        opts = opts or {}
        self.n = self.n + 1
        local row = self.rows[self.n]
        if not row then
            row = CreateFrame("Button", nil, self)
            row:SetSize(width - 16, ROW)
            row.stripe = UI.Fill(row, "bodyText", 0.035, "BACKGROUND")
            row.icon = UI.Status(row, 16)
            row.icon:SetPoint("LEFT", 6, 0)
            row.cells = {}
            for i, col in ipairs(self.cols) do
                local fs = UI.Text(row, "", "body", "bodyText", 12)
                fs:SetPoint("LEFT", col[1] - 8, 0); fs:SetWidth(col[2]); fs:SetWordWrap(false)
                row.cells[i] = fs
            end
            row:SetScript("OnClick", function(r) if r.click then r.click() end end)
            self.rows[self.n] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 8, -self.y)
        row.stripe:SetShown(self.n % 2 == 0)
        row.icon:Set(opts.status)
        row.click = opts.click
        row:EnableMouse(opts.click ~= nil)
        for i, fs in ipairs(row.cells) do
            fs:SetText(cells[i] or "")
            UI.Paint(fs, opts.head and "supportText" or opts.color and opts.color[i] or "bodyText")
        end
        row:Show()
        self.y = self.y + ROW
        return row
    end

    function card:End()
        for i = self.n + 1, #self.rows do self.rows[i]:Hide() end
        self:SetHeight(self.y + 10)
        return self.y + 10
    end

    return card
end

-- a page under its toolbar: cards in a scrolling column, or the plain text of them to copy
function UI.Page(panel, top)
    local page = {}
    local width, height = panel:GetWidth(), panel:GetHeight() - top
    local cards, content = UI.Scroll(panel)
    cards:SetPoint("TOPLEFT", 0, -top); cards:SetSize(width - 14, height)
    content:SetWidth(width - 14)
    local well = UI.Panel(panel, width, height)
    well:SetPoint("TOPLEFT", 0, -top)
    local box = UI.CopyBox(well)
    box:SetPoint("TOPLEFT", 6, -6); box:SetPoint("BOTTOMRIGHT", -14, 6)
    well:Hide()
    page.content, page.width, page.box = content, width - 14, box

    function page:ShowCards() well:Hide(); cards:Show(); self.text = false end
    function page:ShowText(value, select)
        cards:Hide(); well:Show(); self.text = true
        box:SetCopyText(value)
        if select then box:SelectAll() end
    end
    -- stacks { card, ... } and sizes the scroll; pairs side by side are { left, right }
    function page:Stack(list)
        local y = 0
        for _, item in ipairs(list) do
            local group = item.Begin and { item } or item
            local x, tallest = 0, 0
            for _, card in ipairs(group) do
                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", x, -y)
                x = x + card:GetWidth() + 12
                tallest = math.max(tallest, card:GetHeight())
            end
            y = y + tallest + 12
        end
        content:SetHeight(math.max(1, y))
    end
    return page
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
