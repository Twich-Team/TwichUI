-- TwichUI settings: the Workshop's "What's it worth?" tooltip designer (hosted by the Workshop page)
-- A small list of the lines a tooltip section can hold, and a mockup of the tooltip. Drag a line into the mockup to add it, drag a row of
-- the mockup to move it, or use the buttons: click a line to add it, click a row to select it, then Move up / Move down / Remove, and
-- Always / Hold Shift for when it shows. "Enable tooltip" turns the section off; "Reset layout" puts the short default back.
--
-- ONE BUILDER: the mockup is made by the same code as the real tooltip (TwichUI_Workshop/WorthLayout.lua: WL.Rows, WL.Style, WL.COLORS),
-- over made-up items (WL.Example) that are labelled as preview data. Nothing is scanned or read from the game, and nothing here changes
-- a figure: the layout only chooses which lines appear, in what order, and when.
--
-- LOAD ON DEMAND: unless login loading was explicitly enabled, the Workshop loads only when asked. The invitation button loads it
-- through its normal safe launcher (never in combat, opens no window). Hovering an item never loads anything.
--
-- THE DRAG is the same virtual drag Magic Inventory's editor uses (MagicInventoryDrag.lua): a label follows the pointer while the button
-- is held and where it is let go decides; the game's cursor is never touched; letting go outside the mockup changes nothing. Every
-- drag has a click alternative. The handlers (D.Drop, D.GapAt ...) are reachable without a pointer, so they can be driven by tests; real
-- pointer-driven dragging has to be checked in the game (docs/workshop.md, "What's it worth?").
--
-- A bounded draft/undo history lives only in this editor. Save validates and atomically applies the active profile layout.

local R = TwichUI
local function NewDesigner(profileHook, onHeightChanged)
local D = {}

local W = 644
local LIST_W, COL_X, MOCK_W = 232, 276, 348
local SIDE_W = 104
local INNER, PAD_IN, ROW_H = MOCK_W - 24, 12, 20
local TOP = 64                          -- where the body starts under the header
local AMBER = { 0.93, 0.72, 0.38 }
local NEWER = "These settings were saved by a newer TwichUI, so they are left alone."

local function Wg() return R.SettingsWidgets end
local function WL()
    local l = R.WorkshopLauncher
    if l and l.Enabled and not l.Enabled() then return nil end
    return R.Workshop and R.Workshop.WorthLayout
end
local function Launcher() return R.WorkshopLauncher end
local function DragKit() local P = R.MagicInventoryPage return P and P.Drag end

local f, built
local shiftMode = false      -- the preview: false = Normal, true = Hold Shift
local exampleKey = "ordinary"
local selected               -- the id of the selected line, or nil
local said, saidTone         -- what just happened, or why it did not
local height = 120
local model                  -- the last mockup drawn: { sec, layout, tops, bottoms, gaps }
local rows, listButtons = {}, {}
local queued = false

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------
local function Say(text, tone) said, saidTone = text, tone end

local function Tip(frame, title, text)
    frame:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        if text then GameTooltip:AddLine(text, 0.8, 0.8, 0.8, true) end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

local function Toggle(parent, label, w, onClick)
    if R.SettingsMaterial then
        local b = R.SettingsMaterial.Segment(parent, label, w, onClick)
        b.SetOn = b.SetSelected
        return b
    end
    local F = R.FrameLook
    if F and F.Ready() then return F.Toggle(parent, label, w, onClick) end
    return R.ChronicleStyle.Toggle(parent, label, w, onClick, Wg().pal)
end

local draftLines   -- (set by Draft) the entries of the current draft, so a heading can be named by its words
local function Label(id)
    local L = WL()
    local t = L and L.BY_ID[id]
    if t then return t.label end
    local kind = L and L.SeparatorOf(id)
    if kind == "text" then
        for _, e in ipairs(draftLines or {}) do if e.id == id then return "Heading \"" .. tostring(e.text) .. "\"" end end
        return "Text heading"
    end
    local sp = kind and L.SEPARATOR_BY_KIND[kind]
    return sp and sp.label or tostring(id)
end

local function Relayout()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        if onHeightChanged then
            if f and f:IsVisible() then onHeightChanged(height) end
        else
            local UI = R.SettingsUI
            if UI and UI.Refresh then UI.Refresh() end
        end
    end)
end

function D.Height() return height end
function D.Mode() return shiftMode end
function D.Selected() return selected end
function D.Said() return said, saidTone end
function D.Model() return model end
function D.Row(i) return rows[i] end              -- the i-th row of the mockup (a Button), for tests and the simulator
function D.ListButton(i) return listButtons[i] end

-- Drafts belong to the active profile. No preview operation writes saved data.
local draft, base, owner
local undo, redo = {}, {}
local resetPending = false
local query = ""
local function Copy(v)
    local out = { enabled = v.enabled, lines = {} }
    for i, e in ipairs(v.lines) do out.lines[i] = { id = e.id, when = e.when, text = e.text, color = e.color } end
    return out
end
local function Equal(a, b)
    if a.enabled ~= b.enabled or #a.lines ~= #b.lines then return false end
    for i, e in ipairs(a.lines) do
        local o = b.lines[i]
        if e.id ~= o.id or e.when ~= o.when or e.text ~= o.text or e.color ~= o.color then return false end
    end
    return true
end
function D.Draft()
    local L = WL()
    if not L then return nil end
    local ui = TwichUIDB and TwichUIDB.ui
    if not draft or owner ~= ui then
        draft, base, owner = L.Get(), L.Get(), ui
        undo, redo, selected, resetPending = {}, {}, nil, false
    elseif Equal(draft, base) and not Equal(base, L.Get()) then
        draft, base, undo, redo = L.Get(), L.Get(), {}, {}
    end
    draftLines = draft.lines
    return Copy(draft)
end
function D.Dirty() local v = D.Draft(); return v and not Equal(v, base) or false end
local function Change(v, text)
    D.Draft()
    local ok, why = WL().CanWrite()
    if not ok then Say(why == "newer" and NEWER or "That couldn't be saved.", "warn"); D.Refresh(); return false end
    if not Equal(v, draft) then
        undo[#undo + 1] = Copy(draft)
        if #undo > 50 then table.remove(undo, 1) end
        draft, redo = Copy(v), {}
    end
    resetPending = false
    Say(text)
    D.Refresh()
    return true
end
local function Commit(list, text)
    local v = D.Draft(); if not v then return false end
    v.lines = list
    return Change(v, text)
end
function D.Save()
    if onHeightChanged and R.SettingsCenter.reviewPrivacy then return false end
    local v = D.Draft(); if not v then return false end
    if not Equal(base, WL().Get()) then Say("Your saved layout changed. Cancel to use it before editing again.", "warn"); D.Refresh(); return false end
    local ok, why = WL().Set(v)
    if not ok then Say(why == "newer" and NEWER or "That couldn't be saved.", "warn"); D.Refresh(); return false end
    draft, base, undo, redo = WL().Get(), WL().Get(), {}, {}
    resetPending = false
    Say("Layout saved."); D.Refresh(); return true
end
function D.Cancel()
    draft, base, owner, undo, redo, selected, resetPending = nil, nil, nil, {}, {}, nil, false
    Say("Unsaved changes discarded."); D.Refresh(); return true
end
function D.Undo()
    if #undo == 0 then return false end
    redo[#redo + 1] = Copy(draft); draft = table.remove(undo)
    resetPending = false; D.Refresh(); return true
end
function D.Redo()
    if #redo == 0 then return false end
    undo[#undo + 1] = Copy(draft); draft = table.remove(redo)
    resetPending = false; D.Refresh(); return true
end
function D.Search(text) query = tostring(text or ""):lower():sub(1, 100); D.Refresh() end
function D.ResetPending() return resetPending end

-- at: the place in the layout (nil = the end). A new line shows in the preview you are looking at: Always in the Normal preview, its
-- usual choice in the Hold Shift preview.
function D.AddLine(id, at)
    local L = WL()
    if not L then return false end
    local list = D.Draft().lines
    local t = L.BY_ID[id]
    if not t then return false end
    if L.IndexOf(list, id) then
        selected = id
        Say(t.label .. " is already in the preview.", "warn")
        D.Refresh()
        return false
    end
    local out = L.Add(list, id, at, shiftMode and t.when or "always")
    if not out then return false end
    selected = id
    return Commit(out, "Added " .. t.label .. ".")
end

-- A blank space, divider or text heading ("space", "line", "text"): goes after the selected line, or last.
function D.AddSeparator(kind, at)
    local L = WL()
    if not L or not L.SEPARATOR_BY_KIND[kind] then return false end
    local list = D.Draft().lines
    if at == nil and selected then
        local i = L.IndexOf(list, selected)
        if i then at = i + 1 end
    end
    local out, id = L.AddSeparator(list, kind, at, "always")
    if not out then
        Say("That's the most separators a tooltip can have (" .. L.MAX_SEPARATORS .. "). Remove one first.", "warn")
        D.Refresh()
        return false
    end
    selected = id
    return Commit(out, "Added " .. L.SEPARATOR_BY_KIND[kind].label:lower() .. ".")
end

-- The words and/or colour (hex) of the selected text heading. Empty words are refused; the heading keeps what it had.
function D.SetText(id, text, color)
    local L = WL()
    if not L then return false end
    local out, why = L.SetText(D.Draft().lines, id, text, color)
    if not out then
        if why == "empty" then Say("A heading needs some words. Remove it instead if you don't want it.", "warn"); D.Refresh() end
        return false
    end
    if Equal({ enabled = true, lines = out }, { enabled = true, lines = D.Draft().lines }) then return true end
    return Commit(out, color and "Heading colour changed." or "Heading text changed.")
end

function D.RemoveLine(id)
    local L = WL()
    if not L then return false end
    local out = L.Remove(D.Draft().lines, id)
    if not out then return false end
    if selected == id then selected = nil end
    return Commit(out, "Removed " .. Label(id) .. ".")
end

function D.MoveLine(id, before)
    local L = WL()
    if not L then return false end
    local list = D.Draft().lines
    local out = L.Move(list, id, before)
    if not out then return false end
    local same = true
    for i = 1, #list do if list[i].id ~= out[i].id then same = false break end end
    if same then Say("It stays where it is."); D.Refresh(); return true end
    selected = id
    return Commit(out, "Moved " .. Label(id) .. ".")
end

function D.StepLine(id, dir)
    local L = WL()
    if not L then return false end
    local out = L.Step(D.Draft().lines, id, dir, shiftMode)
    if not out then return false end
    return Commit(out, nil)
end

function D.SetWhen(id, when)
    local L = WL()
    if not L then return false end
    local out = L.SetWhen(D.Draft().lines, id, when)
    if not out then return false end
    local text = when == "always" and (Label(id) .. " shows always.") or (Label(id) .. " shows while you hold Shift.")
    if when == "shift" and not shiftMode then
        shiftMode = true   -- otherwise the row would vanish from the preview you are looking at
        text = text .. " Showing the Hold Shift preview."
    end
    return Commit(out, text)
end

function D.Select(id)
    selected = (selected ~= id) and id or nil
    D.Refresh()
end

function D.SetMode(shift)
    shiftMode = shift == true
    D.Refresh()
end

function D.SetExample(key)
    local L = WL()
    exampleKey = (L and L.EXAMPLE_BY_KEY[key]) and key or "ordinary"
    D.Refresh()
end

function D.SetEnabled(on)
    local v = D.Draft(); if not v or type(on) ~= "boolean" then return false end
    v.enabled = on
    return Change(v, on and "Tooltip enabled in this draft." or "Tooltip disabled in this draft.")
end
function D.ResetLayout(confirm)
    if not WL() then return false end
    local ok, why = WL().CanWrite()
    if not ok then Say(why == "newer" and NEWER or "That couldn't be saved.", "warn"); D.Refresh(); return false end
    if confirm ~= true then resetPending = true; D.Refresh(); return true end
    selected = nil
    return Commit(WL().DefaultLines(), "Default layout restored to the draft. Save to apply it.")
end
function D.KeepEditing() resetPending = false; D.Refresh() end

---------------------------------------------------------------------------
-- Where a drop lands
---------------------------------------------------------------------------
-- The gap (0 = before the first row, n = after the last) nearest to `rel`, the distance down from the top of the mockup.
function D.GapAt(rel)
    if not model then return nil end
    for i = 1, #model.sec.rows do
        if rel < (model.tops[i] + model.bottoms[i]) / 2 then return i - 1 end
    end
    return #model.sec.rows
end

-- The place in the layout a gap means: before the line now shown after it, or after the last line shown.
function D.PositionOf(gap)
    if not model then return nil end
    local rws = model.sec.rows
    if rws[gap + 1] then return rws[gap + 1].index end
    local last = rws[#rws]
    return last and (last.index + 1) or (#model.layout.lines + 1)
end

-- Which gap the pointer is over, or nil when it is not over the mockup.
function D.Find()
    local mock = f and f.mock
    if not (mock and model and GetCursorPosition) then return nil end
    local x, y = GetCursorPosition()
    local scale = mock:GetEffectiveScale() or 1
    if not (x and y and scale > 0) then return nil end
    x, y = x / scale, y / scale
    local l, t, r, b = mock:GetLeft(), mock:GetTop(), mock:GetRight(), mock:GetBottom()
    if not (l and t and r and b) or x < l or x > r or y > t or y < b then return nil end
    return D.GapAt(t - y)
end

local function ShowMarker(gap)
    if not (f and f.marker) then return end
    if gap == nil or not model or model.gaps[gap] == nil then f.marker:Hide() return end
    f.marker:ClearAllPoints()
    f.marker:SetPoint("TOPLEFT", f.mock, "TOPLEFT", 6, -model.gaps[gap])
    f.marker:SetPoint("TOPRIGHT", f.mock, "TOPRIGHT", -6, -model.gaps[gap])
    f.marker:Show()
end

-- Let go over gap `gap`: a line from the list is added there, a row of the mockup is moved there.
function D.Drop(src, gap)
    if type(src) ~= "table" or gap == nil then return false end
    local pos = D.PositionOf(gap)
    if src.kind == "list" then return D.AddLine(src.id, pos) end
    if src.kind == "row" then return D.MoveLine(src.id, pos) end
    return false
end

local function DragCancelled()
    Say("Nothing changed.")
    D.Refresh()
end

function D.StartDrag(src)
    local Dr = DragKit()
    local L = WL()
    if not (Dr and L and model) or not L.CanWrite() then return false end
    if src.kind == "list" and L.IndexOf(model.layout.lines, src.id) then return false end   -- already in the preview
    if src.kind == "row" then
        for _, fr in ipairs(rows) do if fr.rowId == src.id then fr:SetAlpha(0.4) end end   -- the row being carried
    end
    Dr.Start({ src = src, label = Label(src.id), find = D.Find, hover = ShowMarker, drop = D.Drop, cancel = DragCancelled })
    return true
end

---------------------------------------------------------------------------
-- The mockup's rows
---------------------------------------------------------------------------
local function MakeRow(i)
    local fr = CreateFrame("Button", nil, f.mock)
    fr:SetHeight(ROW_H)
    fr.wash = fr:CreateTexture(nil, "BACKGROUND")
    fr.wash:SetAllPoints()
    fr.wash:SetColorTexture(1, 1, 1, 0.07)
    fr.wash:Hide()
    fr.sel = fr:CreateTexture(nil, "BACKGROUND")
    fr.sel:SetAllPoints()
    fr.sel:SetColorTexture(0.80, 0.65, 0.36, 0.22)
    fr.sel:Hide()
    fr.bar = fr:CreateTexture(nil, "ARTWORK")   -- marks a Hold Shift line in the Hold Shift preview
    fr.bar:SetColorTexture(0.80, 0.65, 0.36, 0.9)
    fr.bar:SetPoint("TOPLEFT", -6, -2)
    fr.bar:SetPoint("BOTTOMLEFT", -6, 2)
    fr.bar:SetWidth(2)
    fr.bar:Hide()
    fr.left = fr:CreateFontString(nil, "OVERLAY", "GameTooltipText")
    fr.left:SetJustifyH("LEFT")
    fr.left:SetPoint("TOPLEFT", 0, -1)
    fr.right = fr:CreateFontString(nil, "OVERLAY", "GameTooltipText")
    fr.right:SetJustifyH("RIGHT")
    fr.right:SetPoint("TOPRIGHT", 0, -1)
    fr.wide = fr:CreateFontString(nil, "OVERLAY", "GameTooltipText")
    fr.wide:SetJustifyH("LEFT")
    fr.wide:SetPoint("TOPLEFT", 0, -1)
    fr.wide:SetWidth(INNER)
    fr.rule = fr:CreateTexture(nil, "ARTWORK")   -- a divider line
    fr.rule:SetTexture(R.WorkshopWorthDesignerDivider or "Interface\\COMMON\\UI-TooltipDivider-Transparent")
    fr.rule:SetHeight(8)
    fr.rule:SetPoint("LEFT", 0, 0); fr.rule:SetPoint("RIGHT", 0, 0)
    fr.rule:Hide()
    fr:RegisterForDrag("LeftButton")
    fr:SetScript("OnEnter", function(self) self.wash:Show() end)
    fr:SetScript("OnLeave", function(self) self.wash:Hide() end)
    fr:SetScript("OnClick", function(self) if self.rowId then D.Select(self.rowId) end end)
    fr:SetScript("OnDragStart", function(self) if self.rowId then D.StartDrag({ kind = "row", id = self.rowId }) end end)
    fr:SetScript("OnDragStop", function() local Dr = DragKit() if Dr then Dr.Stop() end end)
    rows[i] = fr
    return fr
end

local function Color(fs, c, a) fs:SetTextColor(c[1], c[2], c[3], a or 1) end

-- Draws one row of the section; returns its height
local function PaintRow(fr, row)
    local L = WL()
    local C = L.COLORS
    fr.rowId, fr.rowIndex = row.id, row.index
    fr.left:Hide(); fr.right:Hide(); fr.wide:Hide()
    local h = ROW_H
    fr.wide:SetWidth(INNER)
    fr.rule:Hide()
    if row.separator == "space" then
        fr.wide:SetText("blank space"); Color(fr.wide, C.quiet, 0.35); fr.wide:Show()
        h = 16
    elseif row.separator == "line" then
        fr.rule:Show()
        h = 16
    elseif not row.line then
        -- a line with nothing to say for this example: it keeps its place so it can still be moved or removed
        fr.wide:SetWidth(INNER)
        fr.wide:SetText("(" .. Label(row.id) .. ": nothing to show for this example)")
        Color(fr.wide, C.quiet, 0.8)
        fr.wide:Show()
        h = math.max(ROW_H, (fr.wide:GetStringHeight() or 12) + 4)
    else
        local kind, a, b = L.Style(row.line)
        if kind == "custom" then
            fr.wide:SetText((a:gsub("||", "|")))
            fr.wide:SetTextColor(b[1], b[2], b[3], 1)
            fr.wide:Show()
            h = math.max(ROW_H, (fr.wide:GetStringHeight() or 12) + 4)
        elseif kind == "double" then
            fr.right:SetText(b)
            Color(fr.right, C.right)
            fr.right:Show()
            fr.left:SetWidth(math.max(60, INNER - (fr.right:GetStringWidth() or 0) - 8))
            fr.left:SetText(a)
            Color(fr.left, C.left)
            fr.left:Show()
            h = math.max(ROW_H, (fr.left:GetStringHeight() or 12) + 4,(fr.right:GetStringHeight() or 12)+4)
        else
            fr.wide:SetText(a)
            Color(fr.wide, C[kind] or C.plain)
            fr.wide:Show()
            h = math.max(ROW_H, (fr.wide:GetStringHeight() or 12) + 4)
        end
    end
    fr.sel:SetShown(row.id == selected)
    fr.bar:SetShown(shiftMode and row.when == "shift")
    fr.wash:Hide()
    fr:SetAlpha(1)
    fr:SetHeight(h)
    return h
end

local function PaintMock(L, layout)
    local mock = f.mock
    local r, ctx = L.Example(exampleKey)
    local sec = L.Rows(r, ctx, layout, shiftMode, true)
    local y = PAD_IN
    if mock.icon then mock.icon:SetTexture((exampleKey == "missing" or exampleKey == "unavailable") and "Interface\\Icons\\INV_Chest_Cloth_17" or "Interface\\Icons\\INV_Misc_Note_01") end
    mock.name:ClearAllPoints(); mock.name:SetPoint("TOPLEFT", PAD_IN + 40, -y - 6)
    y = y + 44   -- the blank line a real tooltip leaves
    local m = { sec = sec, layout = layout, tops = {}, bottoms = {}, gaps = {} }
    m.gaps[0] = y - 1
    for i, row in ipairs(sec.rows) do
        local fr = rows[i] or MakeRow(i)
        fr:ClearAllPoints()
        fr:SetPoint("TOPLEFT", mock, "TOPLEFT", PAD_IN, -y)
        fr:SetWidth(INNER)
        local h = PaintRow(fr, row)
        fr:Show()
        m.tops[i], m.bottoms[i] = y, y + h
        y = y + h
        m.gaps[i] = y
    end
    for i = #sec.rows + 1, #rows do rows[i].rowId = nil; rows[i]:Hide() end
    if #sec.rows == 0 then
        mock.empty:ClearAllPoints(); mock.empty:SetPoint("TOPLEFT", PAD_IN, -y)
        mock.empty:Show()
        y = y + 30
    else
        mock.empty:Hide()
    end
    if sec.hint then
        mock.hint:SetText(sec.hint)
        mock.hint:ClearAllPoints(); mock.hint:SetPoint("TOPLEFT", PAD_IN, -y)
        mock.hint:Show()
        y = y + ROW_H
    else
        mock.hint:Hide()
    end
    y = y + PAD_IN
    mock:SetHeight(math.max(y, 120))
    model = m
    return sec
end

---------------------------------------------------------------------------
-- Painting the whole designer
---------------------------------------------------------------------------
local function At(c, x, y) c:ClearAllPoints(); c:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y) end

local function ShowGroup(on)
    for _, c in ipairs(f.group) do c:SetShown(on) end
    f.invite:SetShown(not on)
    f.inviteButton:SetShown(not on)
end

-- The separators' controls (a text heading's words and colour, and the buttons that add one): need the layout's constants, so made with the list.
local function BuildExtras(L)
    local G = Wg()
    local pal = G.pal
    local function Add(c) f.group[#f.group + 1] = c return c end
    -- a text heading's words and colour
    f.textLabel = Add(G.Text(f, "meta")); f.textLabel:SetText("Heading text")
    f.textBox = Add(G.EditBox(f, MOCK_W, 28)); f.textBox:SetAutoFocus(false)
    f.textBox:SetMaxLetters(60)
    local function CommitText(self)
        if self.entryId and selected == self.entryId then D.SetText(self.entryId, self:GetText()) end
    end
    f.textBox:SetScript("OnEnterPressed", function(self) CommitText(self); self:ClearFocus() end)
    f.textBox:SetScript("OnEditFocusLost", CommitText)
    f.textBox:SetScript("OnEscapePressed", function(self) self:SetText(""); self.entryId = nil; self:ClearFocus(); D.Refresh() end)
    Tip(f.textBox, "Heading text", "The words shown in the tooltip. Press Enter to apply. Leave the default to keep the standard heading.")
    f.colorLabel = Add(G.Text(f, "meta")); f.colorLabel:SetText("Colour")
    f.swatches = {}
    for i, c in ipairs(L.TEXT_COLORS) do
        local sw = Add(CreateFrame("Button", nil, f))
        sw:SetSize(24, 24)
        sw.fill = sw:CreateTexture(nil, "ARTWORK"); sw.fill:SetPoint("TOPLEFT", 3, -3); sw.fill:SetPoint("BOTTOMRIGHT", -3, 3)
        local rgb = L.Hex(c[2])
        sw.fill:SetColorTexture(rgb[1], rgb[2], rgb[3], 1)
        sw.border = sw:CreateTexture(nil, "BACKGROUND"); sw.border:SetAllPoints(); sw.border:SetColorTexture(1, 1, 1, 1); sw.border:Hide()
        sw:SetScript("OnClick", function() if selected then D.SetText(selected, nil, c[2]) end end)
        Tip(sw, (c[1]:gsub("^%l", string.upper)), "Use this colour for the heading.")
        f.swatches[i] = sw
    end

    -- the player's own separators
    f.sepHeader = Add(G.Text(f, "section")); f.sepHeader:SetText("Separators"); G.Color(f.sepHeader, pal.bronzeText)
    f.sepButtons = {}
    for i, sp in ipairs(L.SEPARATORS) do
        local b = Add(G.Button(f, "+  " .. sp.label, LIST_W, "secondary", function() D.AddSeparator(sp.kind) end))
        Tip(b, sp.label, sp.what .. " Added after the selected line, or last.")
        f.sepButtons[i] = b
    end

end

-- The list needs the line types, which the Workshop provides: made the first time the Workshop is loaded.
local function BuildList(L)
    if #listButtons > 0 then return end
    BuildExtras(L)
    local G = Wg()
    local pal = G.pal
    for i, t in ipairs(L.TYPES) do
        local b = CreateFrame("Button", nil, f, "BackdropTemplate")
        b:SetSize(LIST_W, 30)
        b.id = t.id
        G.Well(b)
        if R.SettingsMaterial then R.SettingsMaterial.MaterialHover(b) end
        At(b, 4, TOP + 22 + (i - 1) * 32)
        b.label = G.Text(b, "body")
        b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(20, 20); b.icon:SetPoint("LEFT", 24, 0)
        local icons = { recommend = "guide", vendor = "vendors", auction = "auctionHouse", disenchant = "mage",
            recent = "auctionHouse", marketvalue = "auctionHouse", historical = "reviewChanges", supply = "magicInventory",
            advisorwhy = "guide", advisorevidence = "troubleshooting", quality = "troubleshooting", status = "reminders", source = "navigation", note = "reviewChanges" }
        if R.Icons then R.Icons.Apply(b.icon, icons[t.id] or "guide", 20) else b.icon:Hide() end
        b.label:SetPoint("LEFT", 50, 0)
        b.label:SetWidth(LIST_W - 40)
        b.label:SetWordWrap(false)
        b.grip = G.Text(b, "meta"); b.grip:SetPoint("LEFT", 8, 0); b.grip:SetText("::")
        b.plus = G.Text(b, "body"); b.plus:SetPoint("RIGHT", -10, 0); b.plus:SetText("+")
        b.check = b:CreateTexture(nil, "OVERLAY")
        b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        b.check:SetSize(18, 18)
        b.check:SetPoint("RIGHT", -6, 0)
        b.check:SetDesaturated(true)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnClick", function(self)
            if self.added then D.Select(self.id) else D.AddLine(self.id) end
        end)
        b:SetScript("OnDragStart", function(self) if not self.added then D.StartDrag({ kind = "list", id = self.id }) end end)
        b:SetScript("OnDragStop", function() local Dr = DragKit() if Dr then Dr.Stop() end end)
        b:HookScript("OnEnter", function(self)
            if not R.SettingsMaterial then self:SetBackdropColor(pal.hoverFill[1], pal.hoverFill[2], pal.hoverFill[3], 1) end
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(t.label, 1, 1, 1)
            GameTooltip:AddLine(t.what, 0.8, 0.8, 0.8, true)
            GameTooltip:AddLine(self.hint or "", 0.93, 0.72, 0.38, true)
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function(self)
            if not R.SettingsMaterial then self:SetBackdropColor(pal.well[1], pal.well[2], pal.well[3], 1) end
            if GameTooltip then GameTooltip:Hide() end
        end)
        listButtons[i] = b
        f.group[#f.group + 1] = b
    end
end

function D.Refresh()
    if not f then return end
    if not built then D.Build() end
    local L = WL()
    local G = Wg()
    local pal = G.pal
    local old = height
    W = math.max(500, f:GetWidth() or 644)
    LIST_W = math.floor(W * .40) - 24
    COL_X = LIST_W + 44; MOCK_W = W - COL_X - 20
    INNER = MOCK_W - 24; SIDE_W = math.floor((MOCK_W - 12) / 3)
    At(f.listTitle, 16, 62); f.listTitle:SetWidth(LIST_W)
    local searchY = 62 + math.max(24, f.listTitle:GetStringHeight() or 24) + 12
    At(f.searchLabel, 16, searchY); At(f.search, 16, searchY + 18); f.search:SetWidth(LIST_W)
    At(f.previewTitle, COL_X, 62); f.previewTitle:SetWidth(MOCK_W)
    At(f.modeNormal, COL_X, 104); At(f.modeShift, COL_X + 90, 104)
    At(f.example, COL_X, 142); f.example:SetWidth(MOCK_W)
    At(f.undo, W - 138, 0); At(f.redo, W - 68, 0)
    if not L then
        ShowGroup(false)
        if f.marker then f.marker:Hide() end
        At(f.invite, 4, 4)
        f.invite:SetWidth(W - 8)
        local l = Launcher()
        local enabled = l and (not l.Enabled or l.Enabled())
        f.invite:SetText(enabled and "The tooltip designer needs Workshop. Load it to edit your item information; no window or scan will open."
            or "Enable Workshop — Experimental in General to use the tooltip designer. Your saved layout is kept while Workshop is off.")
        f.inviteButton:SetEnabled(enabled and true or false)
        At(f.inviteButton, 4, 4 + (f.invite:GetStringHeight() or 24) + 10)
        f.said:SetText(said or "")
        f.said:SetWidth(W - 8)
        f.said:Show()
        At(f.said, 4, 4 + (f.invite:GetStringHeight() or 24) + 44)
        G.Color(f.said, saidTone == "warn" and AMBER or pal.textDim)
        height = 100 + ((said and said ~= "") and 20 or 0)
        if height ~= old then Relayout() end
        return
    end
    BuildList(L)
    ShowGroup(true)
    f.said:Show()
    local layout = D.Draft()
    if selected and not L.IndexOf(layout.lines, selected) then selected = nil end

    -- header
    local writable, writeWhy = L.CanWrite()
    f.enable:SetEnabled(writable)
    f.enable:SetChecked(layout.enabled)
    f.reset:SetEnabled(writable and not Equal({ enabled = layout.enabled, lines = L.DefaultLines() }, layout))
    f.undo:SetEnabled(#undo > 0); f.redo:SetEnabled(#redo > 0)
    f.save:SetEnabled(writable and D.Dirty()); f.cancel:SetEnabled(D.Dirty())
    f.modeNormal:SetOn(not shiftMode)
    f.modeShift:SetOn(shiftMode)
    local ex = L.EXAMPLE_BY_KEY[exampleKey] or L.EXAMPLES[1]
    f.example:SetValue(exampleKey, ex.label)

    -- Grouped, searchable catalog. Filtering changes no layout or saved value.
    local groups = {
        { "Recommendations & values", "recommend", "vendor", "auction", "disenchant", "outcomes" },
        { "Market information", "recent", "marketvalue", "historical", "supply", "quality" },
        { "Details & provenance", "advisorwhy", "advisorevidence", "status", "source", "note" },
    }
    local listStart = searchY + 56
    local listY, infoEnd = listStart, nil
    for gi, group in ipairs(groups) do
        local heading, any = f.catalogHeaders[gi], false
        for n = 2, #group do
            local t = L.BY_ID[group[n]]
            if query == "" or (t.label .. " " .. t.what):lower():find(query, 1, true) then any = true end
        end
        heading:SetShown(any)
        if any then At(heading, 16, listY); heading:SetWidth(LIST_W); heading:SetText(group[1]); listY = listY + 26 end
        for n = 2, #group do
            local t = L.BY_ID[group[n]]
            local b = listButtons[t.order]
            local visible = query == "" or (t.label .. " " .. t.what):lower():find(query, 1, true) ~= nil
            b:SetShown(visible)
            if visible then
                local added = L.IndexOf(layout.lines, t.id) ~= nil
                b.id, b.added = t.id, added
                b:SetEnabled(writable)
                At(b, 16, listY); b:SetWidth(LIST_W); b.label:SetWidth(LIST_W - 80)
                b.label:SetText(t.label); G.Color(b.label, added and pal.stone or pal.text)
                b.check:SetShown(added); b.plus:SetShown(not added)
                b.hint = added and "In the preview. Click to select it." or "Click to add it, or drag it into the preview."
                listY = listY + 34
            end
        end
    end
    infoEnd = listY
    -- the player's own separators: always offered (they are not information, so the search leaves them alone)
    At(f.sepHeader, 16, listY + 4); f.sepHeader:SetWidth(LIST_W)
    listY = listY + 30
    for i, sp in ipairs(L.SEPARATORS) do
        local b = f.sepButtons[i]
        b:SetEnabled(writable); b:SetWidth(LIST_W)
        At(b, 16, listY)
        listY = listY + 34
    end
    f.noResults:SetShown(infoEnd == listStart); At(f.noResults, 16, listStart)

    -- the mockup
    local sec = PaintMock(L, layout)
    local mockH = f.mock:GetHeight() or 120
    At(f.mock, COL_X, 184)
    f.mock:SetSize(MOCK_W, mockH)

    -- what the preview is
    f.caption:SetText(sec.empty and "For this example the tooltip would show nothing." or
        (shiftMode and "Preview data: a made-up item. A bar marks lines that show only while you hold Shift." or "Preview data: a made-up item. Nothing is read from your game."))
    At(f.caption, COL_X, 184 + mockH + 10)
    f.caption:SetWidth(MOCK_W)

    -- the selected line
    local entry
    for _, e in ipairs(layout.lines) do if e.id == selected then entry = e end end
    f.selTitle:SetWidth(MOCK_W)
    if entry then
        f.selTitle:SetText(Label(entry.id)); G.Color(f.selTitle, pal.bronzeText)
        f.up:SetEnabled(writable and L.Step(layout.lines, entry.id, -1, shiftMode) ~= nil)
        f.down:SetEnabled(writable and L.Step(layout.lines, entry.id, 1, shiftMode) ~= nil)
        f.remove:SetEnabled(writable)
        f.visLabel:SetText("Shows")
        f.always:SetOn(entry.when == "always"); f.holdShift:SetOn(entry.when == "shift")
    else
        f.selTitle:SetText("Click a preview line to adjust it."); G.Color(f.selTitle, pal.textDim)
    end
    local isText = entry ~= nil and L.SeparatorOf(entry.id) == "text"
    for _, c in ipairs({ f.up, f.down, f.remove, f.visLabel, f.always, f.holdShift }) do c:SetShown(entry ~= nil) end
    f.textLabel:SetShown(isText); f.textBox:SetShown(isText); f.colorLabel:SetShown(isText)
    for _, sw in ipairs(f.swatches) do sw:SetShown(isText) end
    if isText then
        if not f.textBox:HasFocus() and f.textBox:GetText() ~= entry.text then f.textBox:SetText(entry.text) end
        f.textBox:SetEnabled(writable)
        f.textBox.entryId = entry.id
        for i, sw in ipairs(f.swatches) do sw.border:SetShown(L.TEXT_COLORS[i][2] == entry.color); sw:SetEnabled(writable) end
    end
    local sy = 184 + mockH + 16 + math.max(28, f.caption:GetStringHeight() or 12)
    At(f.selTitle, COL_X, sy)
    for i, c in ipairs({ f.up, f.down, f.remove }) do c:SetWidth(SIDE_W); At(c, COL_X + (i - 1) * (SIDE_W + 6), sy + 28) end
    At(f.visLabel, COL_X, sy + 66)
    f.always:SetEnabled(writable); f.holdShift:SetEnabled(writable)
    f.always:SetWidth(96); f.holdShift:SetWidth(100)
    At(f.always, COL_X + 44, sy + 60); At(f.holdShift, COL_X + 146, sy + 60)

    -- the sentence at the bottom
    At(f.textLabel, COL_X, sy + 104); At(f.textBox, COL_X, sy + 122); f.textBox:SetWidth(MOCK_W)
    At(f.colorLabel, COL_X, sy + 160)
    for i, sw in ipairs(f.swatches) do At(sw, COL_X + 44 + (i - 1) * 30, sy + 156) end
    local bottom = math.max(listY + 22, sy + (isText and 196 or (entry and 112 or 44)), 530)
    At(f.reset, 16, bottom); f.reset:SetWidth(LIST_W)
    if onHeightChanged then
        At(f.save, W - 358, 0); At(f.cancel, W - 246, 0)
    else
        At(f.save, COL_X, bottom); At(f.cancel, COL_X + 112, bottom)
    end
    f.confirm:SetShown(resetPending)
    At(f.confirm, COL_X, bottom - 88); f.confirm:SetSize(MOCK_W, 80)
    f.confirmText:SetWidth(MOCK_W - 24)
    local stateText = D.Dirty() and "Unsaved changes" or "Saved layout"
    f.said:SetText(writeWhy == "newer" and NEWER or (stateText .. (said and (" - " .. said) or "")))
    G.Color(f.said, saidTone == "warn" and AMBER or pal.textDim)
    f.said:SetWidth(W - 32); At(f.said, 16, bottom + 42)
    height = bottom + 76
    At(f.catalogPanel, 0, 44); f.catalogPanel:SetSize(COL_X - 16, height - 44)
    At(f.previewPanel, COL_X - 14, 44); f.previewPanel:SetSize(W - COL_X + 14, height - 44)

    if height ~= old then Relayout() end
end

---------------------------------------------------------------------------
-- Building the controls (once)
---------------------------------------------------------------------------
function D.Build()
    if built then return end
    built = true
    local G = Wg()
    local pal = G.pal
    local group = {}
    f.group = group
    local function Add(c) group[#group + 1] = c return c end

    f.catalogPanel = Add(CreateFrame("Frame", nil, f, "BackdropTemplate"))
    f.previewPanel = Add(CreateFrame("Frame", nil, f, "BackdropTemplate"))
    for _, panel in ipairs({ f.catalogPanel, f.previewPanel }) do
        G.Well(panel)
        if R.SettingsMaterial then R.SettingsMaterial.Card(panel) end
        panel:SetFrameLevel(math.max(0, f:GetFrameLevel()))
        panel:EnableMouse(false)
    end
    f.catalogHeaders = {}
    for i = 1, 3 do f.catalogHeaders[i] = Add(G.Text(f, "section")); G.Color(f.catalogHeaders[i], pal.bronzeText) end
    f.noResults = Add(G.Text(f, "small")); f.noResults:SetText("No matching information.")
    f.previewTitle = Add(G.Text(f, "title")); f.previewTitle:SetText("Live tooltip preview")
    f.search = Add(G.EditBox(f, LIST_W, 28)); f.search:SetAutoFocus(false)
    f.search:SetMaxLetters(100)
    f.search:SetScript("OnTextChanged", function(self) D.Search(self:GetText()) end)
    Tip(f.search, "Search information", "Filter available information by name or description. Your layout stays unchanged.")
    f.search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    f.searchLabel = Add(G.Text(f, "meta")); f.searchLabel:SetText("Search information")
    f.undo = Add(G.Button(f, "Undo", 64, "secondary", D.Undo))
    f.redo = Add(G.Button(f, "Redo", 64, "secondary", D.Redo))
    f.save = Add(G.Button(f, "Save layout", 106, "primary", D.Save))
    f.cancel = Add(G.Button(f, "Cancel", 88, "secondary", D.Cancel))
    f.confirm = Add(CreateFrame("Frame", nil, f, "BackdropTemplate")); G.Well(f.confirm)
    f.confirm:SetFrameLevel(f:GetFrameLevel() + 10); f.confirm:EnableMouse(true)
    f.confirmText = G.Text(f.confirm, "small"); f.confirmText:SetPoint("TOPLEFT", 12, -10)
    f.confirmText:SetText("Restore the default layout? Save applies it to your tooltip.")
    f.confirmYes = G.Button(f.confirm, "Restore", 96, "danger", function() D.ResetLayout(true) end)
    f.confirmYes:SetPoint("BOTTOMLEFT", 12, 10)
    f.confirmNo = G.Button(f.confirm, "Keep editing", 108, "secondary", D.KeepEditing)
    f.confirmNo:SetPoint("LEFT", f.confirmYes, "RIGHT", 8, 0)
    -- header
    f.enable = Add(G.Checkbox(f, function(v) D.SetEnabled(v) end))
    At(f.enable, 4, 4)
    f.enableText = Add(G.Text(f, "body"))
    f.enableText:SetText("Enable tooltip")
    f.enableText:SetPoint("LEFT", f.enable, "RIGHT", 8, 0)
    Tip(f.enable, "Enable tooltip", "Off: items show no \"What's it worth?\" section. Your layout is kept either way.")
    f.reset = Add(G.Button(f, "Reset layout", 112, "secondary", function() D.ResetLayout() end))
    At(f.reset, W - 112, 0)
    Tip(f.reset, "Reset layout", "Puts back the short default: the suggestion and the values, with the details under Hold Shift.")
    f.instruction = Add(G.Text(f, "small"))
    f.instruction:SetText("Drag lines into the preview.")
    G.Color(f.instruction, pal.textDim)
    At(f.instruction, 4, 28)

    f.listTitle = Add(G.Text(f, "title"))
    f.listTitle:SetText("Available information")
    At(f.listTitle, 4, TOP)

    -- the preview's choices
    f.modeNormal = Add(Toggle(f, "Normal", 84, function() D.SetMode(false) end))
    At(f.modeNormal, COL_X, TOP)
    f.modeShift = Add(Toggle(f, "Hold Shift", 96, function() D.SetMode(true) end))
    At(f.modeShift, COL_X + 88, TOP)
    Tip(f.modeShift, "Hold Shift", "How the tooltip looks while you hold Shift: the Always lines and the Hold Shift lines, in your order.")
    f.example = Add(G.Dropdown(f, 168, function(value) D.SetExample(value) end))
    f.example:SetChoices(function()
        local out = {}
        for _, e in ipairs(WL().EXAMPLES) do out[#out + 1] = { value = e.key, label = e.label } end
        return out
    end)
    At(f.example, COL_X + 204, TOP)
    f.example:SetWidth(W - COL_X - 204)
    Tip(f.example, "Example", "Which made-up item the preview shows, so you can see how a missing price or an action that can't be done reads.")

    -- the mockup: a tooltip
    f.mock = Add(CreateFrame("Frame", nil, f, "BackdropTemplate"))
    local mock = f.mock
    mock:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    mock:SetBackdropColor(0.07, 0.07, 0.12, 0.96)
    mock:SetBackdropBorderColor(0.62, 0.62, 0.62, 1)
    mock:SetSize(MOCK_W, 160)
    mock.name = mock:CreateFontString(nil, "OVERLAY", "GameTooltipHeaderText")
    mock.name:SetText("Example item")
    mock.name:SetTextColor(0.8, 0.45, 1)
    mock.icon = mock:CreateTexture(nil, "ARTWORK"); mock.icon:SetSize(32, 32); mock.icon:SetPoint("TOPLEFT", 12, -12)
    mock.hint = mock:CreateFontString(nil, "OVERLAY", "GameTooltipText")
    mock.hint:SetTextColor(0.55, 0.55, 0.55)
    mock.empty = mock:CreateFontString(nil, "OVERLAY", "GameTooltipText")
    mock.empty:SetWidth(INNER)
    mock.empty:SetJustifyH("LEFT")
    mock.empty:SetText("Drag lines here.")
    mock.empty:SetTextColor(0.55, 0.55, 0.55)
    f.marker = mock:CreateTexture(nil, "OVERLAY")   -- where a dropped line would go
    f.marker:SetColorTexture(0.80, 0.65, 0.36, 1)
    f.marker:SetHeight(2)
    f.marker:Hide()
    f.caption = Add(G.Text(f, "meta"))
    f.caption:SetJustifyH("LEFT")
    f.caption:SetWordWrap(true)

    -- the selected line
    f.selTitle = Add(G.Text(f, "body"))
    f.selTitle:SetJustifyH("LEFT")
    f.selTitle:SetWordWrap(true)
    f.up = Add(G.Button(f, "Move up", SIDE_W, "secondary", function() if selected then D.StepLine(selected, -1) end end))
    f.down = Add(G.Button(f, "Move down", SIDE_W, "secondary", function() if selected then D.StepLine(selected, 1) end end))
    f.remove = Add(G.Button(f, "Remove", SIDE_W, "secondary", function() if selected then D.RemoveLine(selected) end end))
    f.visLabel = Add(G.Text(f, "meta"))
    f.always = Add(Toggle(f, "Always", SIDE_W, function() if selected then D.SetWhen(selected, "always") end end))
    f.holdShift = Add(Toggle(f, "Hold Shift", SIDE_W, function() if selected then D.SetWhen(selected, "shift") end end))

    -- the status sentence
    f.said = G.Text(f, "small")   -- not in the group: it speaks in both states
    f.said:SetJustifyH("LEFT")
    f.said:SetWordWrap(true)

    -- before the Workshop is loaded
    f.invite = G.Text(f, "body")
    f.invite:SetJustifyH("LEFT")
    f.invite:SetWordWrap(true)
    f.inviteButton = G.Button(f, "Open the designer", 160, "primary", function()
        if onHeightChanged and R.SettingsCenter.reviewPrivacy then return end
        local launcher = Launcher()
        if not launcher then Say("The Workshop can't be loaded here.", "warn") D.Refresh() return end
        local ok, why = launcher.Load()
        if not ok then Say(launcher.Explain(why), "warn") else Say(nil) end
        D.Refresh()
    end)
end

---------------------------------------------------------------------------
-- The hosted frame
---------------------------------------------------------------------------
function D.Frame()
    if f then return f end
    f = CreateFrame("Frame")
    f:SetWidth(W)
    f:Hide()
    f:SetScript("OnSizeChanged", function() if built then D.Refresh() end end)
    f:SetScript("OnShow", function() D.Refresh() end)
    f:SetScript("OnHide", function()
        local Dr = DragKit()
        if Dr and Dr.Active() then Dr.Cancel() end
        if Wg().CloseMenu then Wg().CloseMenu() end
        said = nil
    end)
    return f
end

-- A profile change brings another profile's layout: the selection belongs to the old one.
if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("views", profileHook, function()
        draft, base, owner, undo, redo, selected, resetPending = nil, nil, nil, {}, {}, nil, false
        if not onHeightChanged or (f and f:IsVisible()) then D.Refresh() end
    end)
end

return D
end

R.WorkshopWorthDesigner = NewDesigner("workshop-worth-designer")
R.WorkshopWorthDesigner.New = NewDesigner
