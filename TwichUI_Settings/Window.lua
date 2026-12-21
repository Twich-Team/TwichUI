-- TwichUI Settings: the settings window
-- One window, made the first time it opens: a header (title, search, close), the pages on the left grouped by
-- what they are for, the page on the right, and a footer with the profile in use and any reload a change waits
-- for. A page's rows are made the first time the page is shown and kept for the session; a page is drawn again
-- (values, what is greyed out and why) each time it is shown and after a change. Nothing runs while it is shut.
--
-- Size: the window is 936 x 660 until the player drags the grip in its bottom right corner. The width and height are
-- the window's own (never its scale); the header, the pages' list and the footer keep their size and the page area
-- takes the difference. The page shown is laid out again at the new width as it is dragged (nothing is rebuilt);
-- other pages are fitted when they are next shown. The size is saved once, when the drag ends.
--
-- Esc: the dropdown list first, then the window (the search box, while typing, clears itself first). The window
-- never takes keys while no box has focus, so play keys keep working with it open.

local R = TwichUI
local K = R.SettingsKit
local Wg = R.SettingsWidgets
local Search = R.SettingsSearch
local I = R.Interact
local S = R.ChronicleStyle
local Cards, Previews, Home, Icons = R.SettingsCards, R.SettingsPreviews, R.SettingsHome, R.Icons
local pal = Wg.pal
local Motion = Wg.Motion
local M = R.SettingsMaterial   -- the leather and bronze (Material.lua); this window only
local Design = R.SettingsDesign
local Companion = R.SettingsCompanion
local QA = R.SettingsQuick   -- which features this character opens most (QuickAccess.lua)
local T = Motion.TIME   -- every duration used here is in Widgets.lua's table
local Perf = R.Perf     -- TwichUI Diagnostics' scopes (they do nothing unless it is recording)
local UI = {}

local WIDTH, HEIGHT = 936, 660
local HEADER_H, FOOTER_H, NAV_W, PAD = 54, 38, 212, 14
-- The frame (FrameLook.lua) takes a few units at each edge for its rails: the header and footer sit inside them, and the page area
-- begins this far from the top and bottom of the window.
local F = R.FrameLook
local _, _, CR, CB = F.ContentInsets()
local RL, RT, RR = F.RailInsets()
local PAGE_TOP, PAGE_BOTTOM_Y = HEADER_H + 12, FOOTER_H + CB
-- The page area is a recessed well (Material.lua): the pages sit WELL_L in from its left edge, WELL_T from its top and bottom, and the
-- scroll bar (24 wide) and WELL_R - 24 beside it take the right; the pages keep their 644 wide room.
local WELL_L, WELL_R, WELL_T = 12, 28, 10
local CONTENT_W = WIDTH - PAD - NAV_W - 12 - WELL_L - WELL_R - PAD
-- The scroll frame fills the well inside its outline (1 unit), so a page's header can run to the well's edges; the page itself sits
-- SHIFT_X / SHIFT_Y in from the scroll frame's top left, which is where it sat before, and the bottom keeps its WELL_T.
local SHIFT_X, SHIFT_Y, EDGE_R = WELL_L - 1, WELL_T - 1, WELL_R - 1
-- Narrower than the first size would crowd the rows (a label and its 236 px control) and the pages' own frames, which
-- are laid out for that width; shorter than this leaves the page area too small to read a card. Larger: the screen.
local MIN_W, MIN_H = WIDTH, 480
local SCREEN_MARGIN = 24
local GRIP = 16
local CONTROL_W = 236
local ROW_MIN, SECTION_PAD, GAP = 30, 14, 14
local SECTION_GLYPH = 26   -- a section's own icon (K.Accent)
local RESET_H, PAGE_BOTTOM = 52, 12   -- the page's own Reset area, and the room under the last thing on a page
local NAV_ROW, NAV_GROUP = 38, 30   -- (30 and 24 before the leather pass)
local NAV_ICON = 24   -- a page's icon beside its name in the list (the 32 px file)
local TAB_H = 28
local HOST_H = 540
local HIGHLIGHT_SECONDS = 2.5

local win, nav, scroll, content, resultsView, footer, searchBox, pageArea
local state = { views = {}, results = {}, selected = 1, suspend = 0, navItems = {}, scrollOf = {}, w = CONTENT_W }

-- Developer review can alias identifying profile/character labels without
-- changing the underlying IDs or any saved assignment. Cleared by Lab cleanup.
function UI.ReviewPrivacy() return state.reviewLabels ~= nil end
function UI.ReviewLabel(kind, value)
    local maps = state.reviewLabels
    if not maps or not value then return value end
    local map = maps[kind]
    if not map then return value end
    if not map.names[value] then
        map.count = map.count + 1
        map.names[value] = (kind == "profile" and "Profile " or "Character ") .. map.count
    end
    return map.names[value]
end
function UI.SetReviewPrivacy(on)
    if on and not R.TestLab then return false end
    state.reviewLabels = on and {profile={count=0,names={}}, character={count=0,names={}}} or nil
    if UI.IsShown and UI.IsShown() then
        local view = state.views.profiles
        if view and view.hosted and view.hosted.Refresh then view.hosted.Refresh() end
        UI.Refresh()
    end
    return true
end

-- The profile in use and who else uses it, in words: the footer and the top of a page of feature cards say the
-- same. nil when profiles aren't available.
local function ProfileShare()
    local P = R.Profiles
    local current = P and P.Current and P.Current()
    if not current then return nil end
    local others = #P.UsedBy(current, true)
    return UI.ReviewLabel("profile",current), others == 0 and "used only by this character"
        or ("shared with " .. (others == 1 and "1 other character" or (others .. " other characters")))
end

local function Place()
    local saved = TwichUIDB.ui.settingsWindow
    win:ClearAllPoints()
    if type(saved) == "table" and type(saved.point) == "string" and type(saved.relativePoint) == "string"
        and type(saved.x) == "number" and type(saved.y) == "number" and saved.x == saved.x and saved.y == saved.y then
        win:SetPoint(saved.point, UIParent, saved.relativePoint, saved.x, saved.y)
    else
        win:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    end
end

-- The sizes the window can take on a screen (UIParent's units) at a scale, in the window's own units:
-- minimum width and height, then maximum width and height. The maximum leaves a margin; the minimum wins on a
-- screen too small for it (FitScale then shrinks the window as it always has).
function UI.SizeBounds(screenW, screenH, scale)
    local function Usable(n) return type(n) == "number" and n == n and n > 0 and n < math.huge end
    if not Usable(scale) then scale = 1 end
    local maxW = Usable(screenW) and math.max(MIN_W, math.floor(screenW / scale) - SCREEN_MARGIN * 2) or math.huge
    local maxH = Usable(screenH) and math.max(MIN_H, math.floor(screenH / scale) - SCREEN_MARGIN * 2) or math.huge
    return MIN_W, MIN_H, maxW, maxH
end

-- A width and height (saved, or dragged to) brought inside those bounds, whole numbers. Not a number (or not
-- finite): the first size, for that side only.
function UI.ClampSize(w, h, screenW, screenH, scale)
    local function Finite(n) return type(n) == "number" and n == n and n > -math.huge and n < math.huge end
    local minW, minH, maxW, maxH = UI.SizeBounds(screenW, screenH, scale)
    if not Finite(w) then w = WIDTH end
    if not Finite(h) then h = HEIGHT end
    w = math.max(minW, math.min(maxW, w))
    h = math.max(minH, math.min(maxH, h))
    return math.floor(w + 0.5), math.floor(h + 0.5)
end

-- The scale the first size fits the screen at (1 unless the screen is small): from the first size, not the
-- current one, so a larger window never shrinks itself.
local function WindowScale()
    return R.FitScale(WIDTH, HEIGHT, UIParent:GetWidth(), UIParent:GetHeight())
end

local function SavedSize()
    local saved = TwichUIDB.ui.settingsWindow
    if type(saved) == "table" and type(saved.w) == "number" and type(saved.h) == "number" then return saved.w, saved.h end
end

-- Where the window is, and (once the player has sized it) how large. The size is only written when there is one,
-- so a window never sized keeps following the first size.
local function SavePlace()
    local point, _, relativePoint, x, y = win:GetPoint(1)
    if not point then return end
    local record = { point = point, relativePoint = relativePoint, x = x, y = y }
    if state.sized then record.w, record.h = math.floor(win:GetWidth() + 0.5), math.floor(win:GetHeight() + 0.5) end
    TwichUIDB.ui.settingsWindow = record
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function ShowTipOf(frame)
    local fn = frame:GetScript("OnEnter")
    if fn then fn(frame) end
end

local function LinkTip(frame, control)
    control:HookScript("OnEnter", function() ShowTipOf(frame) end)
    control:HookScript("OnLeave", function() I.HideTip(frame) end)
end

local function ButtonText(row)
    local text = row.data.buttonText
    if type(text) == "function" then text = text() end
    return text or ""
end

-- The label of a dropdown's value (looked up again only when the value changes).
local function ChoiceLabel(v, value)
    if v.lastValue == value and v.lastLabel then return v.lastLabel end
    local label
    for _, choice in ipairs(v.row.choices and v.row.choices() or {}) do
        if choice.value == value then label = choice.label break end
    end
    v.lastValue, v.lastLabel = value, label or tostring(value or "")
    return v.lastLabel
end

-- The colors a row's note can take (K.Note): quiet by default, bronze for a change waiting on a reload, the
-- warning color for something chosen that can't work as set. The words say the same, so color is never the
-- only signal.
local TONE = { reload = pal.bronzeText, warn = pal.danger.text }

-- The line a row shows under its label when it is not greyed out, and its tone: a pending reload first (read
-- from Switches.lua, the one record of it), then the row's own note.
local function Note(row)
    if row.switch and R.Switches.IsPending(row.switch) then
        return "Reload your UI to apply this change.", "reload"
    end
    if row.note then
        local ok, text, tone = pcall(row.note)
        if ok and type(text) == "string" and text ~= "" then return text, tone end
    end
    return nil
end

-- What a color swatch opens (Widgets.lua's ColorPicker.Status): EllesmereUI's picker when it is there, else the
-- game's own. Not an error either way.
local PICKER_NOTE = {
    twichui = "Opens TwichUI's color picker with favorite and recent colors.",
    ready = "Opens EllesmereUI's color picker.",
    ["on-demand"] = "Opens EllesmereUI's color picker, which loads the first time you click.",
    ["load-failed"] = "EllesmereUI's color picker couldn't be loaded, so the game's own color picker is used. Colors are saved the same way.",
    unsupported = "Opens the game's own color picker (EllesmereUI's isn't available). Colors are saved the same way.",
}

local function MakeRow(parent, row, width)
    local v = { row = row }
    local f = CreateFrame("Button", nil, parent)
    f:SetWidth(width)
    f:SetHeight(ROW_MIN)
    v.frame = f
    f.bg = Wg.Solid(f, "BACKGROUND", pal.text, 0)   -- the landing highlight from a search result
    f.bg:SetAllPoints()
    local wash = Wg.Solid(f, "BACKGROUND", pal.text, 0.04)   -- the pointer's wash, eased
    wash:SetAllPoints()
    v.wash = Motion.Fader(function(x) wash:SetAlpha(x) end, 0)
    local indent = row.parent and 18 or 0
    if row.parent then
        -- the rail a child setting hangs from: the whole height of the row, so rows in a run join up
        local guide = Wg.Solid(f, "BORDER", pal.bronzeLo, 0.7)
        guide:SetWidth(1)
        guide:SetPoint("TOPLEFT", 7, 0)
        guide:SetPoint("BOTTOMLEFT", 7, 0)
    end
    local labelW = width - CONTROL_W - indent - 16
    v.label = Wg.Text(f, "body")
    v.label:SetPoint("TOPLEFT", indent + 6, -8)
    v.label:SetWidth(labelW)
    v.label:SetWordWrap(true)
    v.reason = Wg.Text(f, "meta")
    v.reason:SetPoint("TOPLEFT", v.label, "BOTTOMLEFT", 0, -3)
    v.reason:SetWidth(labelW)
    if row.badge then
        v.badge = Wg.Tag(f, row.badge)   -- information, not an action: flat, with no edge
    end

    local setting = row.data.setting
    local controlX = width - CONTROL_W
    local kind = row.kind
    -- the controls sit in a column at the right: put again when the row's width changes (Resize below)
    local placed = {}
    local function Put(frame, dy)
        frame:SetPoint("TOPLEFT", f, "TOPLEFT", controlX, dy)
        placed[#placed + 1] = { frame = frame, dy = dy }
    end

    -- The tooltip first (a script set later would drop hooks added before it), then each kind's own hover.
    I.Tip(f, nil, function()
        local tip = row:GetTooltip()
        if kind == "swatch" then
            -- which picker a click opens, read now (nothing is loaded or asked of EllesmereUI to say it)
            local note = PICKER_NOTE[Wg.ColorPicker.Status()]
            if note then tip = (tip and (tip .. "\n\n") or "") .. note end
        end
        if kind ~= "link" then
            local why = not row:Enabled() and row:DisabledReason() or nil
            if why and tip and tip:lower():find(why:lower(), 1, true) then why = nil end   -- said already
            return tip, why
        end
        return tip
    end)
    local show = f:GetScript("OnEnter")
    f:SetScript("OnEnter", function(self)
        -- the tooltip's title is the row's label as it is now
        self.twichuiTip.title = (row:GetName() or ""):gsub("%s%s%s.*$", "")
        -- (a row greyed out gets none: it does nothing)
        if kind == "link" or (kind == "checkbox" and row:Enabled()) then v.wash:To(1, T.hover) end
        show(self)
    end)
    f:HookScript("OnLeave", function() v.wash:To(0, T.hover) end)
    f:HookScript("OnHide", function() v.wash:Set(0) end)
    if kind == "checkbox" then
        v.control = Wg.Checkbox(f, function(on) setting:SetValue(on) end)
        Put(v.control, -6)
        -- the whole row is the checkbox's label
        f:SetScript("OnClick", function()
            if row:Enabled() then setting:SetValue(not setting:GetValue()) end
        end)
        f:HookScript("OnEnter", function() v.control:SetHot(true) end)
        f:HookScript("OnLeave", function() v.control:SetHot(false) end)
    elseif kind == "dropdown" then
        local C, Q = R.DesignComponents, R.QuietForged
        if row.media and C and C.MediaSelector and Q and Q.Context then
            local options = {}
            for key, value in pairs(row.media.options or {}) do options[key] = value end
            options.allowed = {}
            for _, choice in ipairs(row.choices()) do
                if choice.value ~= nil then options.allowed[choice.value] = true end
            end
            v.control = C.MediaSelector(Q.Context(f), f, CONTROL_W - 8, row.media.kind,
                setting:GetValue(), function(value) setting:SetValue(value) end, options)
            v.media = true
        else
            v.control = Wg.Dropdown(f, CONTROL_W - 8, function(value) setting:SetValue(value) end)
            v.control:SetChoices(row.choices)
        end
        Put(v.control, -4)
    elseif kind == "slider" then
        v.control = Wg.Slider(f, CONTROL_W - 8, function(value) setting:SetValue(value) end)
        v.control:SetRange(row.options.min, row.options.max, row.options.step)
        Put(v.control, -4)
    elseif kind == "swatch" then
        v.control = Wg.Swatch(f, function(hex) setting:SetValue(hex) end)
        if row.previewColor and v.control.SetColorRGB then
            local original=v.control.SetColorRGB
            function v.control:SetColorRGB(r,g,b)
                original(self,r,g,b)
                row.previewColor(r,g,b)
            end
        end
        Put(v.control, -6)
    elseif kind == "button" then
        v.control = Wg.Button(f, ButtonText(row), 110, row.reset and "danger" or "secondary", function()
            if row:Enabled() and row.click then row.click() end
        end)
        Put(v.control, -4)
    elseif kind == "status" then
        v.status = Wg.Text(f, "small")
        Put(v.status, -9)
        v.status:SetWidth(CONTROL_W - 8)
        v.status:SetWordWrap(true)
    elseif kind == "link" then
        v.status = Wg.Text(f, "small")
        Put(v.status, -9)
        v.status:SetWidth(CONTROL_W - 30)
        v.status:SetWordWrap(false)
        v.chevron = Wg.Text(f, "meta")
        v.chevron:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -9)
        v.chevron:SetText("Open")
        f:SetScript("OnClick", function() if row.click then row.click() end end)
        f:HookScript("OnEnter", function() Wg.Color(v.chevron, pal.tealHi) end)
        f:HookScript("OnLeave", function() Wg.Color(v.chevron, pal.stone) end)
    end
    if row.extra and v.control then
        local ok, extra = pcall(row.extra, f, v.control)
        if ok then v.extra = extra else R.Fault("settings row " .. row.id, extra) end
    end

    if v.control then
        LinkTip(f, v.control)
        if v.control.slider then LinkTip(f, v.control.slider) end
    end

    -- The row's width changed (the window was resized): the label takes the room the controls leave, and the
    -- controls keep their column at the right. Heights follow in Refresh.
    function v.Resize(newWidth)
        width = newWidth
        f:SetWidth(width)
        labelW = width - CONTROL_W - indent - 16
        v.label:SetWidth(labelW)
        v.reason:SetWidth(labelW)
        controlX = width - CONTROL_W
        for _, p in ipairs(placed) do
            p.frame:ClearAllPoints()
            p.frame:SetPoint("TOPLEFT", f, "TOPLEFT", controlX, p.dy)
        end
    end

    -- What it shows now. Cheap: values and states only.
    function v.RefreshValue()
        local enabled = row:Enabled()
        if kind == "checkbox" then
            v.control:SetChecked(setting:GetValue() and true or false)
            v.control:SetActive(enabled)
        elseif kind == "dropdown" then
            local value = setting:GetValue()
            if v.media then
                v.control:SetValue(value)
                v.control:SetEnabled(enabled)
            else
                v.control:SetValue(value, ChoiceLabel(v, value))
                v.control:SetActive(enabled)
            end
        elseif kind == "slider" then
            v.control:SetValue(setting:GetValue() or row.options.min)
            v.control:SetActive(enabled)
        elseif kind == "swatch" then
            v.control:SetValue(setting:GetValue())
            v.control:SetActive(enabled)
        elseif kind == "button" then
            local text = ButtonText(row)
            v.control.text:SetText(text)
            v.control:SetWidth(math.min(CONTROL_W - 8, math.max(110, v.control.text:GetStringWidth() + 28)))
            v.control:SetEnabled(enabled)
        elseif kind == "link" then
            local ok, status = pcall(row.status or function() return "" end)
            v.status:SetText(ok and status or "")
        elseif kind == "status" then
            local ok, text = pcall(row.value or function() return "" end)
            v.status:SetText(ok and tostring(text or "") or "")
            local toneOk, tone = true, nil
            if row.tone then toneOk, tone = pcall(row.tone) end
            local c = pal.text
            if toneOk and tone == "ok" then c = pal.sage
            elseif toneOk and tone == "warn" then c = pal.danger.text
            elseif toneOk and tone == "quiet" then c = pal.stone end
            Wg.Color(v.status, c)
        end
        if v.extra and row.refreshExtra then pcall(row.refreshExtra, v.extra) end
        return enabled
    end

    -- Everything, and its height (which can change with the label or the reason).
    function v.Refresh()
        v.lastLabel = nil   -- a choice's label can change (a tree's name in "Automatic (...)", a renamed profile)
        local enabled = v.RefreshValue()
        local label = row:GetName() or ""
        if kind == "link" then label = label:gsub("%s%s%s.*$", "") end
        v.label:SetText(label)
        Wg.Color(v.label, (enabled or kind == "link") and pal.text or pal.stone)
        local reason = kind ~= "link" and kind ~= "status" and not enabled and row:DisabledReason() or nil
        if kind == "status" and row.detail then
            local ok, text = pcall(row.detail)
            if ok and type(text) == "string" and text ~= "" then reason = text end
        end
        -- Not greyed out: a change waiting on a reload, or the row's own note (a fallback in use, an
        -- integration missing). A greyed-out row says why it is greyed out instead.
        local tone, noted
        if not reason and kind ~= "link" and kind ~= "status" then
            reason, tone = Note(row)
            noted = reason ~= nil
        end
        v.reason:SetText(reason or "")
        Wg.Color(v.reason, TONE[tone] or (noted and pal.textDim or pal.stone))
        v.reason:SetShown(reason ~= nil)
        if v.badge then
            v.badge:ClearAllPoints()
            v.badge:SetPoint("LEFT", v.label, "LEFT", math.min(v.label:GetStringWidth(), v.label:GetWidth()) + 8, 0)
        end
        local h = (v.label:GetStringHeight() or 12) + 16
        if reason then h = h + (v.reason:GetStringHeight() or 10) + 3 end
        if kind == "status" then h = math.max(h, (v.status:GetStringHeight() or 12) + 18) end   -- a value that wraps
        f:SetHeight(math.max(ROW_MIN, h))
        return f:GetHeight()
    end
    if Companion and Companion.BindRow then
        Companion.BindRow(row.page, row.id, f)
        if v.control then
            Companion.BindRow(row.page, row.id, v.control)
            if v.control.slider then Companion.BindRow(row.page, row.id, v.control.slider) end
        end
    end
    return v
end

---------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------
local function SectionId(page, header) return header and header.id or (page.key .. ":intro") end

-- A page's own frame (def.host) is HOST_H tall and comes before its rows, unless the page gives def.hostHeight
-- and def.hostAfter (the name of the section it follows: rows on either side of it, such as a switch above a
-- list and its keys below). hostHeight may be a function: the frame's height now, read each time the page is laid
-- out (a frame whose content grows asks for that with R.SettingsUI.Refresh()).
local function HostHeight(page)
    local h = page.def.hostHeight
    if type(h) == "function" then
        local ok, v = pcall(h)
        h = ok and v or nil
    end
    return (type(h) == "number" and h > 0) and h or HOST_H
end

-- A feature's notice (its K.Page def's notice: { tag, text }): a rust card above each of its pages, tabs included.
-- The tag is a chip, the words sit under it, and a thin rust edge runs down the left. Its height is set in Layout.
local NOTICE_PAD, NOTICE_EDGE, NOTICE_TAG_H, NOTICE_GAP = 12, 3, 15, 8
local function Notice(parent, notice)
    local card = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    M.PanelFace(card, "card")
    card:SetWidth(CONTENT_W)
    local edge = Wg.Solid(card, "ARTWORK", pal.bronzeText, 1)
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetWidth(NOTICE_EDGE)
    card.tag = Wg.Tag(card, notice.tag:upper())
    card.tag:SetPoint("TOPLEFT", NOTICE_PAD + NOTICE_EDGE, -NOTICE_PAD)
    Wg.Color(card.tag.text, pal.bronzeText)
    card.body = Wg.Text(card, "body")
    card.body:SetPoint("TOPLEFT", NOTICE_PAD + NOTICE_EDGE, -NOTICE_PAD - NOTICE_TAG_H - NOTICE_GAP)
    card.body:SetWidth(CONTENT_W - NOTICE_PAD * 2 - NOTICE_EDGE)
    card.body:SetText(notice.text)
    Wg.Color(card.body, pal.text)
    return card
end

-- A feature's tabs: one per page of the family (Look's Tab: the shown one has a faint bronze fill and a bar on
-- the rule below). Choosing one goes to that page (a stable page key, as search and direct links use); its rows
-- are made the first time.
local function TabStrip(parent, tabs, current, compact)
    local strip = CreateFrame("Frame", nil, parent)
    strip:SetHeight(TAB_H)
    strip:SetWidth(CONTENT_W)
    local x = 0
    for _, tab in ipairs(tabs) do
        local selected = tab.key == current
        local label = K.TabLabel(tab)
        local navigate = not selected and function() UI.Navigate(tab.key) end or nil
        local b
        if compact then
            b = M.Segment(strip, label, 24, navigate)
            b.text:SetWidth(0)
            b:SetWidth(b.text:GetStringWidth() + 28)
            b.text:SetWidth(b:GetWidth() - 12)
        else
            b = M.Segment(strip, label, 24, navigate)
            b:SetSize(b.text:GetStringWidth() + 24, TAB_H - 2)
            b.text:SetWidth(b:GetWidth() - 12)
        end
        b:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x, compact and 2 or 0)
        b:SetSelected(selected)
        x = x + b:GetWidth() + 2
    end
    return strip
end

local Layout   -- (below)

-- The window's width changed: a page made already takes the new content width (state.w). Widths only; Layout, which
-- calls this, places everything again. A hosted frame is given the width and keeps its own layout inside it.
local function ApplyWidth(view)
    local w = state.w
    view.w = w
    view.frame:SetWidth(w)
    if view.chrome then view.chrome:SetWidth(w) end
    view.desc:SetWidth(w - 8)
    if view.failed then view.failed:SetWidth(w - 8) end
    if view.tabs then view.tabs:SetWidth(w) end
    if view.notice then
        view.notice:SetWidth(w)
        view.notice.body:SetWidth(w - NOTICE_PAD * 2 - NOTICE_EDGE)
    end
    if view.hosted then view.hosted:SetWidth(w) end
    if view.hostFooter then view.hostFooter:SetWidth(w) end
    for _, sec in ipairs(view.sections) do
        sec.card:SetWidth(w)
        if sec.title then sec.title:SetWidth(w - SECTION_PAD * 2 - 90) end
        if sec.desc and not sec.isCard then sec.desc:SetWidth(w - SECTION_PAD * 2) end
        if sec.isCard then view.cardRenderer.Resize(sec, w, UI.cardEnv) end
        for _, v in ipairs(sec.rows) do v.Resize(w - SECTION_PAD * 2 + 8) end
    end
    if view.hero then view.hero:Resize(w) end
    if view.scope then view.scope:SetWidth(w - 8) end
    if view.reset then
        view.reset:SetWidth(w)
        view.reset.text:SetWidth(w - 170)
    end
end

-- Places a section's rows from `inner` down, drawing each as it goes; a row not shown with the current choices
-- is hidden. Returns the new `inner` and how many rows are shown. A feature card places its rules through this too.
function UI.PlaceRows(sec, rows, inner)
    local visible = 0
    local previousReason
    for _, v in ipairs(rows) do
        if v.row:Shown() then
            v.frame:ClearAllPoints()
            v.frame:SetPoint("TOPLEFT", sec.card, "TOPLEFT", SECTION_PAD - 4, -inner)
            v.y = sec.top + inner
            local height = v.Refresh()
            local reason = not v.row:Enabled() and v.reason and v.reason:GetText() or nil
            if reason and reason ~= "" and reason == previousReason and not Design.IsReference() then
                -- A disabled group explains its prerequisite once. Every row retains its complete tooltip.
                v.reason:Hide()
                height = math.max(ROW_MIN, v.label:GetStringHeight() + 16)
                v.frame:SetHeight(height)
            end
            previousReason = reason
            inner = inner + height
            v.frame:Show()
            visible = visible + 1
        else
            v.frame:Hide()
            v.y = nil
        end
    end
    return inner, visible
end

-- What a feature card (Cards.lua) is given to draw with: the window's own row placing, row notes and tones.
UI.cardEnv = {
    PAD = SECTION_PAD,
    TONE = TONE,
    Note = Note,
    PlaceRows = function(sec, rows, inner) return (UI.PlaceRows(sec, rows, inner)) end,
    Relayout = function()
        local view = state.views[state.page]
        if view and not state.searching then Layout(view) end
    end,
}

local function BuildView(page)
    local view = { page = page, sections = {}, rows = {}, w = CONTENT_W,
        cardRenderer = page.key == "qol" and R.SettingsQoL or Cards }
    local frame = CreateFrame("Frame", nil, content)
    frame:SetPoint("TOPLEFT", SHIFT_X, -SHIFT_Y)
    frame:SetWidth(CONTENT_W)
    view.frame = frame
    state.views[page.key] = view

    -- the page's own header: title, status, one line of what it is for. A feature with pages under it
    -- (K.Tabs) is titled with the feature's name and shows its tabs between the title and the line, which then
    -- describes the tab shown.
    local tabs = K.Tabs(page.key)
    local root = K.Root(page.key)
    if page.def.materialHeader then
        view.chrome = CreateFrame("Frame", nil, pageArea)
        view.chrome:SetPoint("TOPLEFT", SHIFT_X + 1, -SHIFT_Y - 1)
        view.chrome:SetWidth(state.w)
        view.chrome:SetHeight(76)
    end
    local chrome = view.chrome or frame
    view.header = M.Header(chrome, view.chrome or content, view.chrome and 0 or SHIFT_Y, page.def.materialHeader)   -- the leather band behind the title and tabs
    view.title = Wg.Text(chrome, "title")
    if page.def.materialHeader then M.ReminderFont(view.title, 25, true, "serif") end
    view.title:SetPoint("TOPLEFT", 2, -4)
    view.title:SetText(#tabs > 0 and root.name or (page.group == "home" and page.nav or page.name))
    if #tabs > 0 then view.tabs = TabStrip(chrome, tabs, page.key, root.def.compact) end

    view.status = Wg.Text(chrome, "small")
    view.status:SetPoint("TOPRIGHT", -4, -8)
    view.status:SetJustifyH("RIGHT")
    view.desc = Wg.Text(chrome, "small")
    view.desc:SetWidth(CONTENT_W - 8)
    view.desc:SetText(page.def.designReference and (page.def.description or "") or Design.Intro(page))
    if not page.def.designReference and page.def.description then
        I.Tip(view.chrome or frame, page.name, page.def.description)
    end
    if page.def.compact then
        M.ReminderFont(view.title, 23, true)
        view.title:SetWidth(240)
    end
    view.rule = Wg.Solid(chrome, "BORDER", pal.bronzeLo, 0.75)
    view.rule:SetHeight(1)
    view.rule:SetPoint("LEFT", frame, "LEFT", 0, 0)
    view.rule:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    if view.tabs then view.rule:Hide() end   -- the header's own seam is the tabs' rule
    if Companion and Companion.Supports(page.key) then
        view.sampleButton = Wg.Button(view.chrome or frame, "Hide sample", 128, "secondary", function() Companion.Toggle(view) end)
        view.sampleButton:SetPoint("TOPRIGHT", -2, -44)
        view.desc:SetWidth(CONTENT_W - 150)
        I.Tip(view.sampleButton, "Live sample", "A persistent, isolated example beside these settings. It changes no setting and closes when you leave the page or search.")
    end

    -- a feature's notice, above every one of its pages (its tabs too)
    local root = K.Root(page.key)
    local notice = root and root.def.notice
    if notice then view.notice = Notice(frame, notice) end

    if page.failed then
        view.failed = Wg.Text(frame, "small")
        view.failed:SetWidth(CONTENT_W - 8)
        view.failed:SetText("Part of this page couldn't be built, so some of its settings may be missing. /tui diagnostics has the error. The rest of TwichUI is unaffected.")
        Wg.Color(view.failed, pal.danger.text)
    end

    if page.def.host then
        local ok, hosted = pcall(page.def.host)
        if ok and hosted then
            hosted:SetParent(frame)
            hosted:ClearAllPoints()
            hosted:SetSize(CONTENT_W, HostHeight(page))
            view.hosted = hosted
            if page.def.hostFooter then
                view.hostFooter = page.def.hostFooter()
                view.hostFooter:SetParent(pageArea)
                view.hostFooter:ClearAllPoints()
                view.hostFooter:SetPoint("BOTTOMLEFT", pageArea, "BOTTOMLEFT", WELL_L, WELL_T)
                view.hostFooter:SetWidth(CONTENT_W)
            end
        else
            R.Fault("settings page " .. page.key, hosted)
            view.failed = view.failed or Wg.Text(frame, "small")
            view.failed:SetWidth(CONTENT_W - 8)
            view.failed:SetText("This page couldn't be shown. /tui diagnostics has the error. The rest of TwichUI is unaffected.")
            Wg.Color(view.failed, pal.danger.text)
        end
    end

    -- sections, in the order their headers come; rows in theirs
    local byId = {}
    local function Section(header)
        local id = SectionId(page, header)
        local sec = byId[id]
        if sec then return sec end
        sec = { id = id, header = header, rows = {} }
        byId[id] = sec
        view.sections[#view.sections + 1] = sec
        sec.card = CreateFrame("Frame", nil, frame, "BackdropTemplate")
        sec.panelLines = Wg.Panel(sec.card)
        sec.card:SetWidth(CONTENT_W)
        if header then
            local titled = (header:GetName() or ""):lower() ~= page.name:lower()
            sec.titled = titled
            sec.title = Wg.Text(sec.card, "heading")
            sec.title:SetWidth(CONTENT_W - SECTION_PAD * 2 - 90)
            sec.desc = Wg.Text(sec.card, "small")
            sec.desc:SetWidth(CONTENT_W - SECTION_PAD * 2)
            if header.badge then
                sec.badge = Wg.Text(sec.card, "meta")
                sec.badge:SetText(header.badge)
            end
            if header.card and Cards then
                view.cardRenderer.Build(view, sec, CONTENT_W, UI.cardEnv)
                view.hasCards = true
                M.Card(sec.card, sec.panelLines)   -- a feature card is of one family with the Reminders list and name panels
            elseif header.sectionIcon or header.accent then
                -- K.Accent: a stripe down the card's left edge, a small icon before the title, the title tinted
                local c = header.accent or pal.gold
                sec.accent = c
                sec.stripe = Wg.Solid(sec.card, "ARTWORK", c, 0.75)
                sec.stripe:SetWidth(3)
                sec.stripe:SetPoint("TOPLEFT", sec.card, "TOPLEFT", 1, -1)
                sec.stripe:SetPoint("BOTTOMLEFT", sec.card, "BOTTOMLEFT", 1, 1)
                if header.sectionIcon then
                    sec.glyph = sec.card:CreateTexture(nil, "ARTWORK")
                    sec.glyph:SetSize(SECTION_GLYPH, SECTION_GLYPH)
                    sec.glyph:SetTexture(header.sectionIcon)
                    sec.glyph:SetTexCoord(0.07, 0.93, 0.07, 0.93)
                end
            end
            if not sec.isCard and not page.def.designReference then
                local label = header:GetName() or ""
                sec.collapsible = (header.settingsSecondary == true or Design.Secondary(page, label)) and
                    (header.settingsSecondary == true or not Design.Tasks(page) or page.key == "healerWatch" or label == "Reset" or label == "Fine-tune each artwork")
                sec.expanded = not sec.collapsible
                sec.help = Wg.Button(sec.card, "?", 24, "secondary")
                sec.help:SetPoint("TOPRIGHT", -SECTION_PAD, -10)
                I.Tip(sec.help, label, function() return header:GetTooltip() end)
                if sec.collapsible then
                    sec.titled = true
                    sec.toggle = M.Segment(sec.card, "Show", 64, function()
                        sec.expanded = not sec.expanded
                        Layout(view)
                    end)
                    sec.toggle:SetPoint("TOPRIGHT", -SECTION_PAD - 30, -10)
                end
            end
        end
        return sec
    end
    view.sectionsById = byId
    for _, row in ipairs(page.rows) do
        if row.kind == "header" then
            Section(row)
        else
            local sec = Section(row.section)
            local v
            if row.primaryOf and sec.isCard then
                v = view.cardRenderer.Primary(sec, row, UI.cardEnv)   -- a card's switch is drawn in its head
                sec.primaryView = v
            else
                v = MakeRow(sec.card, row, CONTENT_W - SECTION_PAD * 2 + 8)
                v.rule = sec.isCard and row.ruleOf ~= nil
                if view.qol and row.id ~= "qolResurrectCombat" then v.frame:SetParent(sec.detail) end
                sec.rows[#sec.rows + 1] = v
            end
            v.section = sec
            view.rows[row.id] = v
        end
    end

    if view.qol then frame:HookScript("OnHide", function() view.cardRenderer.Hide(view) end) end

    -- Home's three ways in (Home.lua), above its sections
    if page.def.hero and Home then
        view.hero = Home.Build(frame, CONTENT_W, {
            Navigate = function(key, rowId) UI.Navigate(key, rowId) end,
            Relayout = function() Layout(view) end,
        })
    end
    -- a page of feature cards says which profile its changes are saved in, and who else that profile is for
    if view.hasCards and not page.def.compact then
        view.scope = Wg.Text(frame, "meta")
        view.scope:SetWidth(CONTENT_W - 8)
    end

    local tasks = Design.Tasks(page)
    if tasks then
        view.tasks, view.task = tasks, tasks[1][1]
        view.taskbar = CreateFrame("Frame", nil, view.chrome or frame)
        view.taskbar:SetHeight(30)
        view.taskButtons = {}
        for i, entry in ipairs(tasks) do
            local button = M.Segment(view.taskbar, entry[1], 140, function()
                view.task = entry[1]
                Layout(view)
                if scroll.StopMotion then scroll:StopMotion() end
                scroll:SetVerticalScroll(0)
            end)
            view.taskButtons[i] = button
        end
    end

    -- Reset this page: every setting on it back to its default, after saying exactly what that covers
    if not page.def.hidePageReset and #K.Resettable(page.key) > 0 then
        view.reset = CreateFrame("Frame", nil, frame)
        view.reset:SetSize(CONTENT_W, RESET_H)
        local rule = Wg.Solid(view.reset, "BORDER", pal.bronzeLo, 0.45)   -- neutral: Reset is not the page's headline
        rule:SetHeight(1)
        rule:SetPoint("TOPLEFT", 0, 0)
        rule:SetPoint("TOPRIGHT", 0, 0)
        local text = Wg.Text(view.reset, "small")
        view.reset.text = text
        text:SetPoint("TOPLEFT", 2, -17)
        text:SetWidth(CONTENT_W - 170)
        text:SetText("Reset this page's settings to their defaults. It asks first and lists what would change. Other pages and saved data are unchanged.")
        local button = Wg.Button(view.reset, "Reset this page", 140, "danger", function()
            -- counted now, from the settings as they are: only what differs is changed, and the question says what
            local plan = K.ResetPagePlan(page.key)
            if plan.count == 0 then
                R.Print("everything on the %s page is already at its default.", page.name)
                return
            end
            I.Confirm("TWICHUI_SETTINGS_RESET_PAGE", K.ResetPageText(page, plan),
                function()
                    state.suspend = state.suspend + 1
                    if view.qol then view.cardRenderer.PageReset(view) end
                    local ok, err = pcall(K.ResetPage, page.key)
                    state.suspend = state.suspend - 1
                    if not ok then R.Fault("reset page " .. page.key, err) end
                    Layout(view)
                    UI.RefreshFooter()
                end, { accept = "Reset" })
        end)
        button:SetPoint("TOPRIGHT", -2, -12)
        view.reset.button = button
        if page.def.materialHeader then
            M.ReminderControl(button, "danger")
            M.ReminderFont(button.text, 14)
            button:SetHeight(28)
        end
    end

    -- What arrives when the page does: the cards, the hosted frame, Reset. The title and tabs stay put, so
    -- moving between a feature's tabs changes only what is under them. Alpha only; nothing moves.
    local body = {}
    for _, sec in ipairs(view.sections) do body[#body + 1] = sec.card end
    if view.hero then body[#body + 1] = view.hero.frame end
    if view.hosted then body[#body + 1] = view.hosted end
    if view.reset then body[#body + 1] = view.reset end
    if view.notice then body[#body + 1] = view.notice end
    view.fade = Motion.Fader(function(a)
        for i = 1, #body do body[i]:SetAlpha(a) end
    end, 1)
    return view
end

-- Places every visible row, section and the reset area, top to bottom; draws each row as it goes.
function Layout(view)
    local pt = Perf.on and Perf.Start("settings.page.layout")
    if view.w ~= state.w then ApplyWidth(view) end
    local body, page = view.frame, view.page
    local frame = view.chrome or body
    local ok, status = true, ""
    if page.def.overview and page.def.overview.status then ok, status = pcall(page.def.overview.status) end
    view.status:SetText(ok and status or "")
    local y = page.def.compact and 31 or (4 + (view.title:GetStringHeight() or 18) + 6)
    local titleBottom = y
    local hasDesc = view.desc:GetText() ~= ""
    local function Desc()
        view.desc:ClearAllPoints()
        view.desc:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -y)
        if view.sampleButton then
            view.desc:SetWidth(view.w - 150)
            view.sampleButton:ClearAllPoints(); view.sampleButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -y)
        end
        if hasDesc then y = y + (view.desc:GetStringHeight() or 12) + 10 else y = y + 4 end
        if view.scope then
            local current, shared = ProfileShare()
            view.scope:SetText(current and ("Saved in the profile \"%s\", %s."):format(current, shared)
                or "Profiles aren't available right now.")
            view.scope:ClearAllPoints()
            view.scope:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -(y - 4))
            y = y - 4 + (view.scope:GetStringHeight() or 12) + 10
        end
    end
    local function Rule()
        view.header:Fit(view.tabs and y or titleBottom + 2)   -- the band ends on the tabs' rule, or just under the title
        view.rule:ClearAllPoints()
        view.rule:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
        view.rule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -y)
    end
    if view.tabs then
        -- title, tabs resting on the rule, then the line about the tab shown
        view.tabs:ClearAllPoints()
        view.tabs:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(y + 4))
        y = y + 4 + TAB_H
        Rule()
        y = y + 10
        Desc()
        y = y + (hasDesc and 4 or 0)
    else
        -- title, a little room under the header band, the line about the page, then the rule
        y = y + 6
        Desc()
        Rule()
        y = y + 14
    end
    if view.taskbar then
        view.taskbar:ClearAllPoints()
        view.taskbar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
        view.taskbar:SetWidth(view.w)
        local width = math.floor((view.w - (#view.tasks - 1) * 6) / #view.tasks)
        for i, button in ipairs(view.taskButtons) do
            button:ClearAllPoints(); button:SetPoint("TOPLEFT", (i - 1) * (width + 6), 0)
            button:SetSize(width, 28); button:SetSelected(view.task == view.tasks[i][1])
        end
        y = y + 40
    end
    -- The body has distinct scroll ownership below the title, feature tabs and task strip.
    if view.chrome then
        view.chrome:SetHeight(y)
        view.headerHeight = y + SHIFT_Y
        y, frame = 0, body
    end
    if (view.chrome or view.hostFooter) and state.page == page.key and not state.searching then
        local reserved = view.hostFooter and view.hostFooter:IsShown() and (view.hostFooter:GetHeight() + 8) or 0
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", pageArea, "TOPLEFT", 1, -(view.headerHeight or 0) - 1)
        scroll:SetPoint("BOTTOMRIGHT", pageArea, "BOTTOMRIGHT", -1, WELL_T + reserved)
    end
    if view.notice then
        view.notice:ClearAllPoints()
        view.notice:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
        local h = NOTICE_PAD * 2 + NOTICE_TAG_H + NOTICE_GAP + (view.notice.body:GetStringHeight() or 14)
        view.notice:SetHeight(h)
        y = y + h + 14
    end
    if view.failed then
        view.failed:ClearAllPoints()
        view.failed:SetPoint("TOPLEFT", 2, -y)
        y = y + (view.failed:GetStringHeight() or 12) + 12
    end
    if view.hero then y = y + view.hero:Layout(y) + GAP end
    local after = view.hosted and page.def.hostAfter or nil
    local function PlaceHost(gap)
        if view.tasks and Design.HostTask(page) ~= view.task then view.hosted:Hide(); return end
        local h = HostHeight(page)
        view.hosted:ClearAllPoints()
        view.hosted:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
        view.hosted:SetHeight(h)
        view.hosted:Show()
        y = y + h + gap
    end
    if view.hosted and not after then PlaceHost(0) end
    local placed = false
    local sectionGap = view.qol and view.cardRenderer.gap or GAP
    for _, sec in ipairs(view.sections) do
        local active = (not sec.header or sec.header:Shown()) and (not view.tasks or Design.TaskFor(page, sec.header and sec.header:GetName()) == view.task)
        if not active then
            sec.card:Hide()
            for _, row in ipairs(sec.rows) do row.frame:Hide(); row.y = nil end
        else
        local card, inner = sec.card, SECTION_PAD
        local visible = 0
        if view.qol then y = view.cardRenderer.BeforeSection(view, sec, y) end
        sec.top = y
        local homeHelp = page.key == "overview" and sec.header and sec.header:GetName() == "Help"
        local inHeader = sec.isCard and sec.header.card.inPageHeader and sec.primaryView
        if inHeader then
            Cards.PlaceInHeader(view, sec, UI.cardEnv)
        elseif sec.isCard then
            inner = view.cardRenderer.Layout(view, sec, inner, UI.cardEnv)
            visible = 1
        elseif sec.header and sec.titled then
            sec.title:SetText(homeHelp and "Need a hand?" or sec.header:GetName() or "")
            sec.title:ClearAllPoints()
            local titleX, titleH = SECTION_PAD, sec.title:GetStringHeight() or 14
            if sec.glyph then
                sec.glyph:ClearAllPoints()
                sec.glyph:SetPoint("TOPLEFT", SECTION_PAD, -inner)
                sec.glyph:Show()
                titleX = SECTION_PAD + SECTION_GLYPH + 8
                sec.title:SetPoint("LEFT", sec.card, "TOPLEFT", titleX, -(inner + SECTION_GLYPH / 2))
                titleH = math.max(titleH, SECTION_GLYPH)
            else
                sec.title:SetPoint("TOPLEFT", SECTION_PAD, -inner)
            end
            if sec.accent then Wg.Color(sec.title, sec.accent) end
            sec.title:Show()
            if sec.badge then
                sec.badge:ClearAllPoints()
                sec.badge:SetPoint("LEFT", sec.title, "LEFT", math.min(sec.title:GetStringWidth(), sec.title:GetWidth()) + 10, 0)
            end
            inner = inner + titleH + 4
        elseif sec.title then
            sec.title:Hide()
            if sec.glyph then sec.glyph:Hide() end
            if sec.badge then sec.badge:Hide() end
        end
        if sec.desc and not sec.isCard then
            local desc = sec.header:GetTooltip() or ""
            if not page.def.designReference then desc = Design.SectionSummary(page, sec.header, desc) end
            sec.desc:SetText(desc)
            sec.desc:ClearAllPoints()
            sec.desc:SetPoint("TOPLEFT", SECTION_PAD, -inner)
            local showDesc = not homeHelp and desc ~= "" and (not sec.collapsible or sec.expanded)
            sec.desc:SetShown(showDesc)
            if showDesc then inner = inner + (sec.desc:GetStringHeight() or 12) + 8 end
        end
        if not sec.isCard then
            local shown
            if homeHelp then
                local right = SECTION_PAD
                for i = #sec.rows, 1, -1 do
                    local v = sec.rows[i]
                    v.RefreshValue()
                    local width = math.max(132, v.control.text:GetStringWidth() + 28)
                    v.frame:ClearAllPoints()
                    v.frame:SetPoint("TOPRIGHT", sec.card, "TOPRIGHT", -right, -12)
                    v.frame:SetSize(width, 28)
                    v.control:ClearAllPoints(); v.control:SetPoint("CENTER", v.frame, "CENTER")
                    v.control:SetSize(width, 28)
                    v.label:Hide(); v.reason:Hide(); v.frame:Show()
                    v.y = sec.top
                    right = right + width + 8
                end
                if sec.help then sec.help:Hide() end
                inner, shown = 40, #sec.rows
            elseif sec.collapsible and not sec.expanded then
                shown = 1
                for _, v in ipairs(sec.rows) do v.frame:Hide(); v.y = nil end
            else
                inner, shown = UI.PlaceRows(sec, sec.rows, inner)
            end
            if sec.toggle then
                sec.toggle.text:SetText(sec.expanded and "Hide" or "Show")
                sec.toggle:SetSelected(sec.expanded)
            end
            visible = visible + shown
        end
        inner = inner + SECTION_PAD - 6
        local empty = inHeader or (visible == 0 and not sec.header)
        card:SetShown(not empty)
        if not empty then
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
            card:SetHeight(inner)
            y = y + inner + sectionGap
            placed = true
        end
        if after and sec.header and sec.header:GetName() == after then
            PlaceHost(GAP)
            after = nil
        end
        end
    end
    if after then   -- the section it follows isn't on the page: after the last one
        PlaceHost(GAP)
        placed = true
    end
    if placed then y = y - sectionGap end   -- the gap belongs between two things, not after the last
    if view.reset then
        view.reset:ClearAllPoints()
        view.reset:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(y + 18))
        y = y + 18 + RESET_H
    end
    -- exactly what is drawn, so the scroll range (and its bar) is there only when something is out of view
    frame:SetHeight(y + PAGE_BOTTOM)
    content:SetHeight(y + PAGE_BOTTOM + SHIFT_Y)
    if view.chrome or view.hostFooter then
        -- An accordion can shrink the content while its old bottom is still in view.
        -- Keep the scoped body inside its new bounds instead of retaining blank scroll space.
        local most = math.max(0, content:GetHeight() - scroll:GetHeight())
        if scroll:GetVerticalScroll() > most then
            if scroll.StopMotion then scroll:StopMotion() end
            scroll:SetVerticalScroll(most)
        end
    end
    if view.chrome and scroll.materialRail then scroll.materialRail.Fit(content:GetHeight()) end
    if Companion and state.page == page.key and not state.searching then Companion.Update(view) end
    if pt then Perf.Stop(pt) end
end
UI.Layout = Layout

---------------------------------------------------------------------------
-- Navigation
---------------------------------------------------------------------------
-- A row of the left-hand list: shown (gold, a bar and a lighter band), hovered (ivory, a faint wash) or at rest
-- (muted). A feature stays shown while one of its tabs is.
local function PaintItem(item, selected)
    item.sel:SetShown(selected)
    item.hoverFade:To((item.hovered and not selected) and 1 or 0, T.hover)
    local role = (selected or item.hovered) and "bodyText" or "supportText"
    local Q = R.QuietForged
    Wg.Color(item.text, Q and Q.Color(role) or ((selected or item.hovered) and pal.text or pal.textDim))
    item.icon:SetAlpha((selected or item.hovered) and 1 or 0.82)
end

local function PaintNav()
    if state.LayoutNav then state.LayoutNav() end
    local root = K.Root(state.page)
    for _, item in ipairs(state.navItems) do
        PaintItem(item, not state.searching and root ~= nil and item.page.key == root.key)
    end
end

local function ScrollTo(offset)
    local most = math.max(0, (content:GetHeight() or 0) - (scroll:GetHeight() or 0))
    if scroll.StopMotion then scroll:StopMotion() end
    scroll:SetVerticalScroll(math.max(0, math.min(offset, most)))
end

-- A hosted editor can reveal one of its controls without navigating away or changing a value.
function UI.RevealFrame(frame)
    if not (UI.IsShown() and frame and frame.IsVisible and frame:IsVisible()) then return false end
    local top, base = frame:GetTop(), content:GetTop()
    if type(top) ~= "number" or type(base) ~= "number" then return false end
    local scale = frame:GetEffectiveScale() / content:GetEffectiveScale()
    local y = base - top * scale
    local h, visible, now = frame:GetHeight() * scale, scroll:GetHeight(), scroll:GetVerticalScroll()
    if h > visible or y < now then ScrollTo(y - 12) elseif y + h > now + visible then ScrollTo(y + h - visible + 12) end
    return true
end

-- QoL disclosures reuse this page's existing single scroll and row reveal path.
function UI.cardEnv.Change(view, sec, change)
    if state.page ~= "qol" or state.searching then return end
    local now = scroll:GetVerticalScroll()
    local anchor = sec
    if sec.top + (sec.overviewHeight or 0) < now then
        for _, candidate in ipairs(view.sections) do
            if candidate.top + (candidate.overviewHeight or 0) >= now then anchor = candidate; break end
        end
    end
    local offset = anchor.top - now
    local wasOpen, helpOpen, sampleOpen = sec.open, sec.helpOpen, sec.sampleOpen
    Wg.CloseMenu()
    change()
    Layout(view)
    ScrollTo(anchor.top - offset)
    if sec.open and not wasOpen then
        local first
        for _, row in ipairs(sec.rows) do if row.row.id ~= "qolResurrectCombat" then first = row.frame; break end end
        UI.RevealFrame(first or sec.helpButton)
    elseif sec.helpOpen and not helpOpen then UI.RevealFrame(sec.helpText)
    elseif sec.sampleOpen and not sampleOpen and sec.preview then UI.RevealFrame(sec.preview.frame) end
end

-- Marks a row once: a gold band for a few seconds that then fades (at once where motion is reduced). A newer mark
-- makes an older one's timer stale.
local function Highlight(v)
    state.token = (state.token or 0) + 1
    local token = state.token
    v.highlighted = true
    v.markFade = v.markFade or Motion.Fader(function(a) v.frame.bg:SetAlpha(a) end, 1)
    v.markFade:Set(1)
    v.frame.bg:SetColorTexture(pal.teal[1], pal.teal[2], pal.teal[3], 0.16)
    C_Timer.After(HIGHLIGHT_SECONDS, function()
        if state.token ~= token then return end
        v.highlighted = false
        v.markFade:To(0, T.highlight)
    end)
end

local function ShowResults(on)
    if on and Companion then Companion.Hide() end
    state.searching = on
    if on then
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", pageArea, "TOPLEFT", 1, -1)
        scroll:SetPoint("BOTTOMRIGHT", pageArea, "BOTTOMRIGHT", -1, WELL_T)
    end
    -- Search keeps the originating shell geometry; typing must not resize the focused field.
    M.CalibrateSettings(win, K.pages[state.page] and K.pages[state.page].def.materialHeader)
    resultsView:SetShown(on)
    for key, view in pairs(state.views) do
        view.frame:SetShown(not on and key == state.page)
        if view.chrome then view.chrome:SetShown(not on and key == state.page) end
    end
    PaintNav()
end

-- Goes to a page, and to one of its rows: scrolls to it and marks it briefly. Changes nothing.
function UI.Navigate(key, rowId)
    local page = K.pages[key] or K.pages.overview
    if not page then return end
    Wg.CloseMenu()
    local changed = state.page ~= page.key
    -- how the window came here (UI.Open says: "restore" is the window coming back to where it was left) and where from
    local visitKind, fromRoot = state.visitKind, state.page and K.Root(state.page)
    state.visitKind = nil
    if state.searching then
        state.leavingSearch = true   -- the scroll offset is the results', not the page's
        state.clearing = true
        searchBox:SetText("")
        state.clearing = false
        ShowResults(false)
        changed = true
    end
    if changed then
        if Companion then Companion.Hide() end
        Wg.ColorPicker.Cancel()   -- a color being picked belongs to the page it was opened on
        if Previews then Previews.StopAll() end   -- and a sample playing, to the page it plays on
    end
    local leavingSearch = state.leavingSearch
    state.leavingSearch = nil
    local arriving = state.page ~= page.key or leavingSearch
    -- (the page's offset was kept when the search began: what is scrolled now is the results)
    if state.page ~= page.key and state.page and not leavingSearch then state.scrollOf[state.page] = scroll:GetVerticalScroll() end
    state.page = page.key
    M.CalibrateSettings(win, page.def.materialHeader)
    if not page.def.materialHeader then
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", pageArea, "TOPLEFT", 1, -1)
        scroll:SetPoint("BOTTOMRIGHT", pageArea, "BOTTOMRIGHT", -1, WELL_T)
    end
    if scroll.materialRail then scroll.materialRail:SetShown(page.def.materialHeader == true) end
    local view = state.views[page.key] or Perf.Call("settings.page.build", BuildView, page)
    for k, other in pairs(state.views) do
        other.frame:SetShown(k == page.key)
        if other.chrome then other.chrome:SetShown(k == page.key) end
        -- a page left (or interrupted mid-arrival) goes back to full opacity, so it is never found dim later
        if k ~= page.key and other.fade then other.fade:Set(1) end
    end
    local row = rowId and K.rowsById[rowId]
    if row and row.page ~= page.key then row = nil end
    -- a card's rule asked for by search or a link: its card opens first, so the row can be shown and marked
    if row and view.qol then view.cardRenderer.Reveal(view, nil, row)
    elseif row and row.ruleOf and Cards then Cards.Reveal(view, view.sectionsById[row.ruleOf.id], row) end
    if row then
        local target = view.rows[row.id]
        local section = target and target.section or view.sectionsById[SectionId(page, row.kind == "header" and row or row.section)]
        if section and section.collapsible then section.expanded = true end
        if section and view.tasks then view.task = Design.TaskFor(page, section.header and section.header:GetName()) end
    end
    if page.def.onShow then
        local ok, err = pcall(page.def.onShow)
        if not ok then R.Fault("settings page " .. page.key, err) end
    end
    Layout(view)
    if Companion and Companion.FocusRow and row then Companion.FocusRow(page.key, row.id) end
    -- Quick access learns from a visit the player made: not the window returning to its last page, not the same feature
    -- again (a tab of it, a row on it), and only for a feature (Home and the configuration pages are not offered).
    if QA and visitKind ~= "restore" then
        local root = K.Root(page.key)
        if root and (visitKind == "open" or fromRoot ~= root) and QA.Eligible(root) and QA.Visit(root.key)
            and state.RefreshQuick then
            state.RefreshQuick()
        end
    end
    if state.LayoutNav and (changed or rowId or visitKind == "open") then state.LayoutNav(false, true) end
    PaintNav()
    -- a page returned to is where it was left; a row asked for is scrolled to below
    if arriving and not row then ScrollTo(state.scrollOf[page.key] or 0) end
    -- The new page's content eases in; the page is already there and answering. Not while the window itself
    -- is still opening (one fade, not two), and not for a row on the page already shown.
    if changed and view.fade then
        if Motion.Enabled() and not (state.winFade and state.winFade:Active()) then
            view.fade:Set(0)
            view.fade:To(1, T.page)
        else
            view.fade:Set(1)
        end
    end
    if row then
        local v = view.rows[row.id]
        local y
        if v and v.y then
            y = v.y
            Highlight(v)
        else
            for _, sec in ipairs(view.sections) do
                if sec.id == SectionId(page, row.kind == "header" and row or row.section) and sec.card:IsShown() then
                    local _, _, _, _, top = sec.card:GetPoint(1)
                    y = top and -top or nil
                end
            end
        end
        if y then
            local target = math.max(0, y - 60)
            ScrollTo(target)
            C_Timer.After(0, function() if state.page == page.key then ScrollTo(target) end end)
        end
    end
end

local function BuildNav()
    local list = CreateFrame("ScrollFrame", nil, nav)
    list:SetPoint("TOPLEFT", 6, -8)
    list:SetPoint("BOTTOMRIGHT", -6, 52)
    list:EnableMouseWheel(true)
    local child = CreateFrame("Frame", nil, list)
    child:SetWidth(NAV_W - 12)
    list:SetScrollChild(child)
    local byKey, quickRows, groups = {}, {}, {}
    local shortLabels={classBars="Class bars",sharing="Sharing",cozyBag="Cozy Bag"}
    local function MakeItem(page, shortcut)
        local item = CreateFrame("Button", nil, child)
        item:SetHeight(NAV_ROW)
        item.page, item.shortcut = page, shortcut
        item.icon = item:CreateTexture(nil, "ARTWORK")
        item.icon:SetSize(NAV_ICON, NAV_ICON)
        item.icon:SetPoint("LEFT", 12, 0)
        item.icon:SetShown(Icons and page.def.icon and Icons.Apply(item.icon, page.def.icon, NAV_ICON) and true or false)
        item.text = Wg.Text(item, "body")
        M.ReminderFont(item.text, 15, true)
        item.text:SetPoint("LEFT", 12 + NAV_ICON + 10, 0)
        item.text:SetPoint("RIGHT", -6, 0)
        item.text:SetWordWrap(true)
        item.text:SetText(shortLabels[page.key] or page.nav)
        I.Tip(item, page.name, page.def.description)
        item:SetScript("OnClick", function(self) UI.Navigate(self.page.key) end)
        M.NavItem(item)
        item.text:SetWidth(NAV_W - 62)
        item.navHeight=math.max(NAV_ROW,math.ceil((item.text:GetStringHeight() or 15)+10))
        item:SetHeight(item.navHeight)
        item.hoverFade = Motion.Fader(function(x) item.hover:SetAlpha(x * 0.55) end, 0)
        item:HookScript("OnEnter", function(self) self.hovered = true; PaintNav() end)
        item:HookScript("OnLeave", function(self) self.hovered = false; PaintNav() end)
        item:HookScript("OnHide", function(self) self.hovered = false end)
        state.navItems[#state.navItems + 1] = item
        return item
    end
    for _, page in ipairs(K.SidebarOrder()) do
        byKey[page.key] = MakeItem(page)
    end

    local quick = { label = "Quick access", keys = {} }
    for _, category in ipairs(K.GROUPS) do
        local pages = K.GroupPages(category.key)
        if category.key ~= "home" and #pages > 0 then
            groups[#groups + 1] = { key = category.key, label = category.label, pages = pages, expanded = false }
        end
    end
    local function Heading(group)
        local button = CreateFrame("Button", nil, child)
        button:SetHeight(NAV_GROUP)
        group.frame = button
        local text = Wg.Text(button, "body")
        M.ReminderFont(text, 14, true)
        text:SetPoint("LEFT", 10, 0)
        text:SetWidth(NAV_W-34); text:SetWordWrap(true)
        text:SetText(group.label)
        group.text, button.text = text, text
        if group.pages then
            group.arrow = Wg.Text(button, "body")
            group.arrow:SetPoint("RIGHT", -8, 0)
            button:SetScript("OnClick", function()
                group.expanded = not group.expanded
                state.LayoutNav(true)
            end)
            I.Tip(button, group.label, "Show or hide this category's features.")
            M.NavItem(button)
            if R.QuietForged then R.QuietForged.Font(text,"navigation",14) end
        else
            I.Tip(button, group.label, "Features you visit often or recently.")
        end
        group.height=math.max(NAV_GROUP,math.ceil((text:GetStringHeight() or 14)+8))
        button:SetHeight(group.height)
    end
    Heading(quick)
    for _, group in ipairs(groups) do Heading(group) end
    local quickSig, laidQuick = "", nil
    state.RefreshQuick = function()
        quick.keys = QA.Suggest(function(key) return byKey[key] ~= nil and QA.Eligible(K.pages[key]) end)
        quickSig = table.concat(quick.keys, ",")
        for _, key in ipairs(quick.keys) do
            if not quickRows[key] then quickRows[key] = MakeItem(K.pages[key], true) end
        end
    end
    local lastRoot
    state.LayoutNav = function(force, reveal)
        local root = K.Root(state.page)
        local rootKey = root and root.key or ""
        local changed = lastRoot ~= rootKey
        if (changed or reveal) and root then
            for _, group in ipairs(groups) do
                if group.key == root.group and not group.expanded then
                    group.expanded, force = true, true
                end
            end
        end
        if not force and not changed and laidQuick == quickSig then return end
        lastRoot, laidQuick = rootKey, quickSig
        for _, item in ipairs(state.navItems) do item:Hide() end
        local y = 0
        local function Place(item, height)
            item.navTop = y
            item:ClearAllPoints()
            item:SetPoint("TOPLEFT", 0, -y)
            item:SetPoint("TOPRIGHT", 0, -y)
            item:Show()
            y = y + height
        end
        if byKey.overview then Place(byKey.overview, byKey.overview.navHeight) end
        quick.frame:SetShown(#quick.keys > 0)
        if #quick.keys > 0 then
            Place(quick.frame, quick.height)
            for _, key in ipairs(quick.keys) do Place(quickRows[key], quickRows[key].navHeight) end
        end
        for _, group in ipairs(groups) do
            Place(group.frame, group.height)
            group.frame.sel:SetShown(root ~= nil and group.key == root.group)
            group.arrow:SetText(group.expanded and "−" or "+")
            if group.expanded then
                for _, page in ipairs(group.pages) do Place(byKey[page.key], byKey[page.key].navHeight) end
            end
        end
        child:SetHeight(y + 4)
        local most = math.max(0, child:GetHeight() - list:GetHeight())
        local offset = math.min(most, list:GetVerticalScroll())
        local selected = root and byKey[root.key]
        local height = list:GetHeight()
        if (changed or reveal) and selected and selected:IsShown() and height > 0 then
            if selected.navTop < offset then offset = selected.navTop
            elseif selected.navTop + selected.navHeight > offset + height then offset = selected.navTop + selected.navHeight - height end
        end
        list:SetVerticalScroll(math.max(0, math.min(most, offset)))
    end
    local all = CreateFrame("Button", nil, nav)
    all:SetPoint("BOTTOMLEFT", 6, 8); all:SetPoint("BOTTOMRIGHT", -6, 8); all:SetHeight(38)
    M.MaterialHover(all)
    local text = M.ReminderFont(Wg.Text(all, "body"), 15)
    text:SetPoint("LEFT", 18, 0); text:SetText("All features...")
    all.text = text
    all:SetScript("OnClick", function()
        UI.Navigate("overview")
        local view = state.views.overview
        view.hero.shown = "explore"
        Layout(view)
        ScrollTo(0)
    end)
    I.Tip(all, "All features", "Browse every TwichUI feature, including class tools, map options, profiles and troubleshooting.")
    list:SetScript("OnMouseWheel", function(self, delta)
        local most = math.max(0, child:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(most, self:GetVerticalScroll() - delta * NAV_ROW * 2)))
    end)
    state.RefreshQuick()
    state.LayoutNav()
end

---------------------------------------------------------------------------
-- Search results
---------------------------------------------------------------------------
local resultRows = {}

local function ResultWidth(row)
    row:SetWidth(state.w)
    row.label:SetWidth(state.w - 220)
    row.context:SetWidth(state.w - 220)
    row.desc:SetWidth(state.w - 24)
end

local function ResultRow(i)
    local row = resultRows[i]
    if row then return row end
    row = CreateFrame("Button", nil, resultsView)
    row:SetSize(CONTENT_W, 42)
    row.bg = Wg.Solid(row, "BACKGROUND", pal.teal, 0)
    row.bg:SetAllPoints()
    row.sel = R.SettingsCraft.Sheet(row, "selection", { layer = "BACKGROUND", sub = 2, corner = 10 })
    row.bar = Wg.Solid(row, "ARTWORK", pal.bronzeText, 1)
    row.bar:SetWidth(2)
    row.bar:SetPoint("TOPLEFT", 0, -4)
    row.bar:SetPoint("BOTTOMLEFT", 0, 4)
    row.label = Wg.Text(row, "body")
    row.label:SetPoint("TOPLEFT", 12, -6)
    row.label:SetWidth(CONTENT_W - 220)
    row.label:SetWordWrap(false)
    row.context = Wg.Text(row, "meta")
    row.context:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -3)
    row.context:SetWidth(CONTENT_W - 220)
    row.context:SetWordWrap(false)
    -- what the feature does, in its own sentence (a card's, a section's or a page's), when there is one
    row.desc = Wg.Text(row, "small")
    row.desc:SetPoint("TOPLEFT", row.context, "BOTTOMLEFT", 0, -3)
    row.desc:SetWidth(CONTENT_W - 24)
    row.desc:SetWordWrap(true)
    row.note = Wg.Text(row, "meta")
    row.note:SetPoint("TOPRIGHT", -10, -8)
    row.note:SetWidth(196)
    row.note:SetJustifyH("RIGHT")
    M.MaterialHover(row, function() return not row.selected end)
    row:HookScript("OnEnter", function(self)
        local e = self.result and self.result.entry
        if e and e.desc and GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(e.label)
            GameTooltip:AddLine(e.desc, 0.88, 0.84, 0.76, true)
            GameTooltip:Show()
        end
    end)
    row:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    row:SetScript("OnClick", function(self) UI.Go(self.result) end)
    ResultWidth(row)
    resultRows[i] = row
    return row
end

local function PaintSelection()
    for i, row in ipairs(resultRows) do
        local selected = row:IsShown() and i == state.selected
        row.selected = selected
        row.bar:SetShown(selected)
        row.sel:SetShown(selected)
        row.bg:SetColorTexture(0, 0, 0, 0)
    end
end

local function DrawResults(query)
    local pt = Perf.on and Perf.Start("settings.search")
    local results = Search.Run(query)
    state.results, state.selected = results, 1
    local y = 4
    resultsView.title:SetText(#results == 0
        and ("Nothing matches \"" .. query .. "\".")
        or (#results == 1 and "1 result" or (#results .. " results")))
    resultsView.help:SetText(#results == 0
        and "Try fewer or shorter words, or a feature's name, such as \"pins\", \"chronicle\" or \"sound\"."
        or "Enter opens the highlighted one; Up and Down move between them. Choosing one shows it on its page and changes nothing.")
    y = y + (resultsView.title:GetStringHeight() or 16) + 4 + (resultsView.help:GetStringHeight() or 12) + 14
    local alsoShown = false
    resultsView.also:Hide()
    for i, result in ipairs(results) do
        if result.tipOnly and not alsoShown then
            alsoShown = true
            resultsView.also:ClearAllPoints()
            resultsView.also:SetPoint("TOPLEFT", 4, -y - 4)
            resultsView.also:Show()
            y = y + 24
        end
        local row = ResultRow(i)
        local e = result.entry
        row.result = result
        row.label:SetText(e.label)
        row.context:SetText(e.kind == "page" and ("Page" .. Search.SEP .. (e.context or "")) or e.context)
        row.desc:SetText(R.SettingsDesign.Summary(e.desc))
        row.desc:SetShown(e.desc ~= nil)
        row:SetHeight(e.desc and (46 + row.desc:GetStringHeight()) or 42)
        local note = Search.Note(e)
        row.note:SetText(note or "")
        Wg.Color(row.note, note and pal.danger.text or pal.stone)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:Show()
        y = y + row:GetHeight() + 2
    end
    for i = #results + 1, #resultRows do resultRows[i]:Hide() end
    resultsView:SetHeight(y + 8)
    content:SetHeight(y + 8 + SHIFT_Y)
    scroll:SetVerticalScroll(0)
    PaintSelection()
    if pt then Perf.Stop(pt) end
end

function UI.Go(result)
    if not result then return end
    local e = result.entry
    searchBox:ClearFocus()
    UI.Navigate(e.page, e.row and e.row.id or nil)
end

function UI.SetQuery(text)
    if state.clearing then return end
    text = (text or ""):gsub("^%s+", "")
    if text == "" then
        if state.searching then
            ShowResults(false)
            local view = state.views[state.page]
            if view then
                Layout(view)
                ScrollTo(state.scrollOf[state.page] or 0)
            end
        end
        return
    end
    if not state.searching then
        if state.page then state.scrollOf[state.page] = scroll:GetVerticalScroll() end
        ShowResults(true)
    end
    DrawResults(text)
end

local function MoveSelection(delta)
    local n = #state.results
    if n == 0 then return end
    state.selected = math.max(1, math.min(n, state.selected + delta))
    PaintSelection()
    local row = resultRows[state.selected]
    local _, _, _, _, top = row:GetPoint(1)
    if top then
        local y, visible = -top + SHIFT_Y, scroll:GetHeight()
        local now = scroll:GetVerticalScroll()
        local h = row:GetHeight() + 2
        if y < now then ScrollTo(y) elseif y + h > now + visible then ScrollTo(y + h - visible) end
    end
end

---------------------------------------------------------------------------
-- Footer: the profile in use, and a reload a change waits for
---------------------------------------------------------------------------
function UI.RefreshFooter()
    if not footer then return end
    local current, shared = ProfileShare()
    if current then
        footer.profile.text:SetText("Profile: |c" .. Wg.Hex(pal.text[1], pal.text[2], pal.text[3]) .. current .. "|r" .. Search.SEP .. shared)
    else
        footer.profile.text:SetText("Profiles aren't available right now.")
    end
    local pending = R.Switches.ReloadPending()
    footer.reloadText:SetShown(pending)
    footer.reload:SetShown(pending)
    if pending then footer.reloadText:SetText(UI.ReloadSummary()) end
    local available = win:GetWidth() - PAD * 2 - 4
    local reloadWidth = pending and math.min(available * .5, footer.reloadText:GetStringWidth()) or 0
    footer.reloadText:SetWidth(reloadWidth)
    local profileWidth = math.max(100, available - (pending and (footer.reload:GetWidth() + reloadWidth + 24) or 0))
    footer.profile:SetWidth(math.min(profileWidth, footer.profile.text:GetStringWidth() + 8))
    footer.profile.text:SetWidth(footer.profile:GetWidth() - 8)
end

-- What a pending reload is for, in words, from Switches.lua (the one record of it, which Troubleshooting reads
-- too): the first named, then a count (the footer is narrow; the Reload now tooltip lists them all). Without a
-- name for one, "another setting".
function UI.PendingNames()
    local W, names = R.Switches, {}
    for _, key in ipairs(W.PendingReloads()) do names[#names + 1] = W.ReloadName(key) or "another setting" end
    return names
end

function UI.ReloadSummary()
    local names = UI.PendingNames()
    if #names == 0 then return "" end
    local text = names[1]
    if #names > 1 then text = text .. (" and %d more"):format(#names - 1) end
    return "Reload your UI to apply: " .. text .. "."
end

function UI.ReloadNotice() UI.RefreshFooter() end

local function BuildFooter()
    footer = CreateFrame("Frame", nil, win)
    footer:SetPoint("BOTTOMLEFT", PAD, CB)
    footer:SetPoint("BOTTOMRIGHT", -(PAD + 4), CB)   -- ends before the resize grip
    footer:SetHeight(FOOTER_H - 12)
    if win.settingsCenterNative then R.DesignComponents.Material(R.QuietForged.Context(win),footer,"charcoal_panel","panel")
    else M.Band(footer) end
    local rule = Wg.Solid(win, "BORDER", pal.bronzeLo, 0.6)   -- the footer sits on the frame's interior, under a quiet line
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", footer, "TOPLEFT", 0, 4)
    rule:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, 4)
    footer.profile = CreateFrame("Button", nil, footer)
    footer.profile:SetHeight(20)
    footer.profile:SetPoint("LEFT", 0, 0)
    footer.profile.text = Wg.Text(footer.profile, "small")
    footer.profile.text:SetPoint("LEFT", 4, 0)
    footer.profile.text:SetWordWrap(false)
    footer.profile:SetScript("OnClick", function() UI.Navigate("profiles") end)
    I.Tip(footer.profile, "Profile", function()
        local current, shared = ProfileShare()
        return (current and (current .. " · " .. shared .. "\n\n") or "")
            .. "The saved set of TwichUI options this character uses. Choose another, or make one, on the Profiles page."
    end)
    footer.reload = Wg.Button(footer, "Reload now", 100, "primary", function() ReloadUI() end)
    footer.reload:SetPoint("RIGHT", 0, 0)
    footer.reloadText = Wg.Text(footer, "small")
    footer.reloadText:SetPoint("RIGHT", footer.reload, "LEFT", -10, 0)
    footer.reloadText:SetText("Some changes take effect after you reload your UI.")
    footer.reloadText:SetWordWrap(false)
    Wg.Color(footer.reloadText, pal.bronzeText)
    -- the button reloads only when pressed; the tooltip lists everything that waits
    I.Tip(footer.reload, "Reload now", function()
        local names = UI.PendingNames()
        local list = #names > 0 and ("\n\nWaiting for it: " .. table.concat(names, ", ") .. ".") or ""
        return "Reloads your UI so these changes take effect. TwichUI never reloads for you; turning a change back before you reload clears it." .. list
    end)
    footer:HookScript("OnSizeChanged", UI.RefreshFooter)
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local function BuildSearch(header)
    searchBox = win.settingsCenterNative and M.ReminderWidgets.EditBox(header,280,30) or Wg.EditBox(header, 260, 24)
    searchBox:SetPoint("RIGHT", header, "RIGHT", win.settingsCenterNative and -58 or -40, 0)
    searchBox:SetTextInsets(24, 22, 0, 0)
    searchBox:SetMaxLetters(60)
    local icon = searchBox:CreateTexture(nil, "OVERLAY")
    icon:SetAtlas("common-search-magnifyingglass")   -- the game's own search glass (SearchBoxTemplate's)
    icon:SetSize(14, 14)
    icon:SetPoint("LEFT", 6, -1)
    icon:SetVertexColor(pal.stone[1], pal.stone[2], pal.stone[3])
    local hint = Wg.Text(searchBox, "meta")
    if win.settingsCenterNative then R.QuietForged.Font(hint,"supporting") end
    hint:SetPoint("LEFT", 24, 0)
    hint:SetText("Search settings")
    local clear = CreateFrame("Button", nil, searchBox)
    clear:SetSize(18, 18)
    clear:SetPoint("RIGHT", -3, 0)
    clear.text = Wg.Text(clear, "small")
    clear.text:SetPoint("CENTER", 0, 1)
    clear.text:SetText("x")
    clear:SetScript("OnClick", function() searchBox:SetText(""); searchBox:ClearFocus() end)
    clear:SetScript("OnEnter", function(self) Wg.Color(self.text, pal.tealHi) end)
    clear:SetScript("OnLeave", function(self) Wg.Color(self.text, pal.textDim) end)
    local function Hints()
        local empty = (searchBox:GetText() or "") == ""
        hint:SetShown(empty and not searchBox:HasFocus())
        clear:SetShown(not empty)
    end
    searchBox:SetScript("OnTextChanged", function(self)
        Hints()
        UI.SetQuery(self:GetText())
    end)
    searchBox:HookScript("OnEditFocusGained", Hints)
    searchBox:HookScript("OnEditFocusLost", Hints)
    -- Esc while typing clears the search first; a second Esc lets go of the box.
    searchBox:SetScript("OnEscapePressed", function(self)
        if (self:GetText() or "") ~= "" then self:SetText("") else self:ClearFocus() end
    end)
    searchBox:SetScript("OnEnterPressed", function()
        if state.searching then UI.Go(state.results[state.selected]) end
    end)
    searchBox:SetScript("OnArrowPressed", function(_, key)
        if not state.searching then return end
        if key == "UP" then MoveSelection(-1) elseif key == "DOWN" then MoveSelection(1) end
    end)
    I.Tip(searchBox, "Search settings", "Finds settings on every page by their name, their page and the words in their description. Enter opens the highlighted result; Esc clears the search.")
    Hints()
    return hint
end

---------------------------------------------------------------------------
-- Size
---------------------------------------------------------------------------
-- Sets the window's size and, when the width changed, the page area's: the page shown is laid out again at the new
-- width (its frames are kept, nothing is rebuilt), and the other pages when they are next shown (Layout notices).
-- The scroll frame follows height changes. Hosted workspaces can opt into recalculating their internal viewport.
local function ApplySize(w, h)
    local heightChanged = h ~= win:GetHeight()
    win:SetSize(w, h)
    local cw = w - (WIDTH - CONTENT_W)
    if cw == state.w then
        local view = state.views[state.page]
        if heightChanged and not state.searching and view and view.page.def.layoutOnHeightChange then Layout(view) end
        return
    end
    state.w = cw
    content:SetWidth(cw + SHIFT_X + EDGE_R)
    resultsView:SetWidth(cw)
    resultsView.help:SetWidth(cw - 8)
    for _, row in ipairs(resultRows) do ResultWidth(row) end
    if state.searching then
        local selected, offset = state.selected, scroll:GetVerticalScroll()
        DrawResults(searchBox:GetText() or "")
        state.selected = math.min(selected, #state.results)
        PaintSelection()
        scroll:SetVerticalScroll(math.min(offset, scroll:GetVerticalScrollRange()))
    else
        local view = state.views[state.page]
        if view then Layout(view) end
    end
end

-- The window's scale and size brought in line with the screen as it is now: the saved size (when it is a size
-- at all) or the first size, kept inside the bounds. `current`: keep the size it has (the screen changed while
-- it was open) instead of reading the saved one. Saves nothing.
local function Fit(current)
    local scale = WindowScale()
    if math.abs((win:GetScale() or 1) - scale) > 0.001 then win:SetScale(scale) end
    local w, h
    if current then
        w, h = win:GetWidth(), win:GetHeight()
    else
        w, h = SavedSize()
        state.sized = w ~= nil
    end
    ApplySize(UI.ClampSize(w, h, UIParent:GetWidth(), UIParent:GetHeight(), scale))
end

-- The drag. The window's top left corner stays where it is and the bottom right follows the pointer, the grip
-- under it. Every frame only the window's size is set; the page is laid out again a few times a second, and
-- once more at the end, when the size is saved (not while dragging).
local DRAG_LAYOUT = 0.05

local function StopSizing(grip, keep)
    local drag = state.sizing
    if not drag then return end
    state.sizing = nil
    grip:SetScript("OnUpdate", nil)
    grip.Paint(false)
    if keep and drag.w then   -- (a click that never moved changes and saves nothing)
        ApplySize(drag.w, drag.h)
        state.sized = true
        SavePlace()
    end
end

local function StartSizing(grip)
    if state.sizing then return end
    Wg.CloseMenu()
    I.HideTip(grip)
    local scale = win:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    -- anchored by its top left from here on, so growing moves the right and bottom edges only
    local left, top = win:GetLeft(), win:GetTop()
    if left and top then
        win:ClearAllPoints()
        win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end
    local drag = { x = cx / scale, y = cy / scale, w0 = win:GetWidth(), h0 = win:GetHeight(), since = 0 }
    state.sizing = drag
    grip.Paint(true)
    grip:SetScript("OnUpdate", function(self, elapsed)
        if not IsMouseButtonDown("LeftButton") then   -- the release went elsewhere (focus lost): end it
            StopSizing(self, true)
            return
        end
        local s = win:GetEffectiveScale()
        local px, py = GetCursorPosition()
        local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
        local w, h = UI.ClampSize(drag.w0 + (px / s - drag.x), drag.h0 + (drag.y - py / s), screenW, screenH, win:GetScale())
        -- and not past the screen's right and bottom edges from where the window sits
        local ui = UIParent:GetEffectiveScale()
        local l, t = win:GetLeft(), win:GetTop()
        if l and t then
            w = math.max(MIN_W, math.min(w, screenW * ui / s - l))
            h = math.max(MIN_H, math.min(h, t))
        end
        drag.w, drag.h = w, h
        win:SetSize(w, h)
        drag.since = drag.since + elapsed
        if drag.since >= DRAG_LAYOUT then
            drag.since = 0
            ApplySize(w, h)
        end
    end)
end

-- The grip in the bottom right corner: a small triangle of dots in the frame's bronze. It is the only thing
-- there; the footer ends before it.
local function BuildGrip()
    local grip = CreateFrame("Button", nil, win)
    grip:SetSize(GRIP, GRIP)
    grip:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -CR, CB)
    grip:SetFrameLevel(win:GetFrameLevel() + 20)
    grip:EnableMouse(true)
    local dots = {}
    for c = 0, 2 do
        for r = 0, 2 - c do
            local d = Wg.Solid(grip, "OVERLAY", pal.bronzeText, 0.5)
            d:SetSize(2, 2)
            d:SetPoint("BOTTOMRIGHT", grip, "BOTTOMRIGHT", -(2 + c * 4), 2 + r * 4)
            dots[#dots + 1] = d
        end
    end
    function grip.Paint(lit) for _, d in ipairs(dots) do d:SetAlpha(lit and 1 or 0.5) end end
    grip:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then StartSizing(self) end
    end)
    grip:SetScript("OnMouseUp", function(self) StopSizing(self, true) end)
    I.Tip(grip, nil, "Drag to resize")
    grip:HookScript("OnEnter", function(self) self.Paint(true) end)
    grip:HookScript("OnLeave", function(self) if not state.sizing then self.Paint(false) end end)
    win.grip = grip
end

local function BuildWindow()
    win = CreateFrame("Frame", "TwichUISettingsWindow", UIParent)
    win:SetSize(WIDTH, HEIGHT)
    win:SetFrameStrata("HIGH")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    if win.SetDontSavePosition then win:SetDontSavePosition(true) end
    win:Hide()
    local Q,C=R.QuietForged,R.DesignComponents
    win.settingsCenterNative=Q~=nil and C~=nil
    if win.settingsCenterNative then
        Q.Window(win);win.craftActive=true
    else
        win.shell = F.Shell(win, { below = true, follow = true, legacy = true })
        M.Window(win)
    end

    local header = CreateFrame("Frame", nil, win)
    header:SetPoint("TOPLEFT", RL, -RT)
    header:SetPoint("TOPRIGHT", -RR, -RT)
    header:SetHeight(HEADER_H - 4)
    if win.settingsCenterNative then
        local seam=C.Fill(Q.Context(win),header,"separator",.85,"ARTWORK")
        seam:ClearAllPoints();seam:SetHeight(1);seam:SetPoint("BOTTOMLEFT");seam:SetPoint("BOTTOMRIGHT")
    else
        M.Band(header)
        win.shell:Sheen():Place(header, 0, 0, 0, 0)
        win.shell:Groove():Place(header, "BOTTOM", 0, 0, 0)
    end
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() win:StartMoving() end)
    header:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
        SavePlace()
    end)
    -- the addon's own icon, small, as the sharing and report windows show it
    local crest = header:CreateTexture(nil, "ARTWORK")
    crest:SetSize(24, 24)
    crest:SetPoint("LEFT", 16, 0)
    crest:SetTexture(R.ICON)
    local brand = Wg.Text(header, "brand")
    brand:SetPoint("LEFT", crest, "RIGHT", 8, 0)
    brand:SetText("TwichUI")
    local sub = Wg.Text(header, "meta")
    sub:SetPoint("BOTTOMLEFT", brand, "BOTTOMRIGHT", 10, 2)
    sub:SetText("Settings")
    if win.settingsCenterNative then
        crest:SetSize(40,40);Q.Font(brand,"windowTitle");Q.Font(sub,"sectionTitle",17)
        brand:SetSize(110,34);sub:SetSize(110,24)
    end
    local close = win.settingsCenterNative and C.CloseButton(Q.Context(win),header,function() UI.Close() end) or F.Close(header, function() UI.Close() end)
    close:SetPoint("RIGHT", header, "RIGHT", -10, 0)
    I.Tip(close, "Close", "Closes the settings. Your changes are already saved.")
    local searchHint = BuildSearch(header)
    win.craftElements = { crest = crest, brand = brand, subtitle = sub, search = searchBox, hint = searchHint, close = close }

    nav = CreateFrame("Frame", nil, win, "BackdropTemplate")
    nav:SetPoint("TOPLEFT", PAD, -PAGE_TOP)
    nav:SetPoint("BOTTOMLEFT", PAD, PAGE_BOTTOM_Y)
    nav:SetWidth(NAV_W)
    if win.settingsCenterNative then
        C.Material(Q.Context(win),nav,"charcoal_panel","panel")
        local divider=C.Fill(Q.Context(win),nav,"separator",.75,"ARTWORK")
        divider:ClearAllPoints();divider:SetWidth(1);divider:SetPoint("TOPRIGHT");divider:SetPoint("BOTTOMRIGHT")
    else
        Wg.Surface(nav, pal.nav, 0.97, pal.bronzeLo, 0.5)
        Wg.Recess(nav, 1.3)
        M.Nav(nav)
    end

    local well = CreateFrame("Frame", nil, win)
    well:SetPoint("TOPLEFT", nav, "TOPRIGHT", 12, 0)
    well:SetPoint("BOTTOMRIGHT", -PAD, PAGE_BOTTOM_Y)
    if win.settingsCenterNative then C.Material(Q.Context(win),well,"charcoal_panel","panel") else M.Well(well) end
    local area = CreateFrame("Frame", nil, win)
    area:SetAllPoints(well)
    pageArea = area
    scroll, content = Wg.Scroll(area, CONTENT_W + SHIFT_X + EDGE_R)
    scroll:SetPoint("TOPLEFT", 1, -1)
    scroll:SetPoint("BOTTOMRIGHT", -1, WELL_T)
    -- the bar stays inside the well, at its right edge (it is the template's, anchored outside the scroll frame by default)
    local bar = scroll.ScrollBar
    if type(bar) == "table" and bar.ClearAllPoints then
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -4, -18)
        bar:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", -4, 18)
    end

    M.ScrollRail(scroll, function() return win.craftActive == true end)
    resultsView = CreateFrame("Frame", nil, content)
    resultsView:SetPoint("TOPLEFT", SHIFT_X, -SHIFT_Y)
    resultsView:SetWidth(CONTENT_W)
    resultsView:Hide()
    resultsView.title = Wg.Text(resultsView, "title")
    resultsView.title:SetPoint("TOPLEFT", 2, -4)
    resultsView.help = Wg.Text(resultsView, "small")
    resultsView.help:SetPoint("TOPLEFT", resultsView.title, "BOTTOMLEFT", 0, -4)
    resultsView.help:SetWidth(CONTENT_W - 8)
    resultsView.also = Wg.Text(resultsView, "meta")
    resultsView.also:SetText("ALSO MENTIONED IN")

    BuildNav()
    BuildFooter()
    if not win.settingsCenterNative then
        win.materialHosts = { { win.shell, "outer", -3, win.shell.interior }, { header, "header", -2 },
            { nav, "outer", 2 }, { well, "editor", 3 }, { footer, "header", -2 } }
    end
    BuildGrip()

    -- The window fades in as it opens (opacity only: its position, anchors and scale are the game's and the
    -- player's). Opening is not delayed: the content is built and answering from the first frame.
    state.winFade = Motion.Fader(function(a) win:SetAlpha(state.workspaceVisible and 0 or a) end, 1)
    win:SetScript("OnShow", function()
        Fit(state.placementRestoring == true)
        UI.RefreshFooter()
        if Motion.Enabled() then
            state.winFade:Set(0)
            state.winFade:To(1, T.window)
        else
            state.winFade:Set(1)
        end
    end)
    win:SetScript("OnHide", function()
        if state.placementSuspended then return end
        if Companion then Companion.Hide() end
        -- Closing is immediate; whatever was easing is put where it was going, so a reopened window is never
        -- found dim, and no hover is left lit for a pointer that has gone.
        Motion.Settle()
        StopSizing(win.grip, true)   -- a drag in progress ends where it is, so the window is never found sizing
        if Previews then Previews.StopAll() end
        for _, item in ipairs(state.navItems) do
            item.hovered = false
            item.hoverFade:Set(0)
        end
        Wg.CloseMenu()
        Wg.ColorPicker.Cancel()
        if searchBox:HasFocus() then searchBox:ClearFocus() end
        if GameTooltip and GameTooltip:IsOwned(win) then GameTooltip:Hide() end
        R.SettingsLauncher.Closed()
    end)
    Place()
end

---------------------------------------------------------------------------
-- What the rest of TwichUI calls (SettingsLauncher.lua)
---------------------------------------------------------------------------
function UI.IsShown() return win ~= nil and win:IsShown() end
function UI.IsPageActive(key)
    return UI.IsShown() and not state.searching and state.page == key
end

-- Where the window is: the page shown (a tab, for a feature with tabs) and the left-hand row it sits under.
function UI.Selected()
    local root = K.Root(state.page)
    return state.page, root and root.key or nil
end
function UI.Frame() return win end

-- An opt-in page workspace covers Settings while its page and scroll state remain mounted.
-- Placement deliberately unmounts only visibility, retaining selection and scroll offsets.
function UI.SuspendForPlacement(on, reopen)
    if not win then return end
    if on then
        Wg.CloseMenu(); Wg.ColorPicker.Cancel()
        state.placementSuspended = true
        win:Hide()
    else
        state.placementSuspended = nil
        state.placementRestoring = true
        win:Show()
        state.placementRestoring = nil
        if reopen == false then win:Hide() else UI.Refresh() end
    end
end

function UI.SetWorkspaceVisible(shown)
    if not win then return end
    if shown and not state.workspaceVisible then
        state.workspaceStrata = win:GetFrameStrata()
        win:SetFrameStrata("LOW")
    elseif not shown and state.workspaceVisible then
        win:SetFrameStrata(state.workspaceStrata or "HIGH")
        state.workspaceStrata = nil
    end
    if shown then
        Wg.CloseMenu()
        Wg.ColorPicker.Cancel()
        local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        local owner = focus
        while owner and owner ~= win do owner = owner:GetParent() end
        if owner == win then focus:ClearFocus() end
    end
    state.workspaceVisible = shown and true or nil
    state.winFade:Set(1)
end
-- A page as drawn (its sections, rows, cards, Home's ways in), or nil before it is first shown. Read only: for
-- tests and diagnostics.
function UI.View(key) return state.views[key] end

-- What has been made so far, for /tui diagnostics: pages described, pages drawn (kept until a reload), and
-- whether search has its index. Read only; it builds nothing.
function UI.Stats()
    local drawn = 0
    for _ in pairs(state.views) do drawn = drawn + 1 end
    return { described = #K.list, drawn = drawn, window = win ~= nil, searchIndex = Search.Built() }
end

-- page: a page key (unknown or nil: the start page, or the page shown last time); setting: a setting's name
-- (TWICHUI_ prefix optional) or a row id, to go to and mark.
function UI.Open(page, setting, timing)
    if R.RemindersPlacement and R.RemindersPlacement.Active() then R.RemindersPlacement.Cancel(true) end
    if not K.described then
        local started = timing and timing.now()
        Perf.Call("settings.describe", K.Describe)
        if timing then timing.record("describe", (timing.now() - started) * 1000) end
    end
    if not win then
        local started = timing and timing.now()
        Perf.Call("settings.window.build", BuildWindow)
        if timing then timing.record("shell", (timing.now() - started) * 1000) end
    end
    if type(setting) == "string" then setting = setting:gsub("^TWICHUI_", "") end
    local row = setting and K.rowsById[setting]
    local key
    if row then key = row.page
    elseif page ~= nil then key = K.pages[page] and page or "overview"   -- an unknown page: the start page
    else key = state.page or "overview" end                              -- none named: where it was left
    local wasShown = win:IsShown()
    if not wasShown then
        R:PlayMenuSound()
        if state.RefreshQuick then state.RefreshQuick() end   -- the window opens: look at what has been used
    end
    -- Naming nothing brings the window back to where it was left, which is not a visit to count; asking for a page
    -- (a command, a button elsewhere) is, even for the page that was left.
    state.visitKind = (timing and timing.readOnly or page == nil and not row) and "restore" or (not wasShown and "open" or nil)
    local started = timing and timing.now()
    win:Show()
    win:Raise()
    UI.Navigate(key, row and row.id or nil)
    if timing then timing.record("navigate", (timing.now() - started) * 1000) end
end

function UI.Close()
    if R.RemindersPlacement and R.RemindersPlacement.Active() then R.RemindersPlacement.Cancel(false) end
    if win and win:IsShown() then win:Hide() end
end

function UI.Toggle(page)
    if UI.IsShown() then UI.Close() else UI.Open(page) end
end

-- The page shown, drawn again (after a change somewhere else).
function UI.Refresh()
    if not UI.IsShown() then return end
    if state.searching then
        DrawResults(searchBox:GetText() or "")
    else
        local view = state.views[state.page]
        if view then Layout(view) end
    end
    UI.RefreshFooter()
end
UI.RefreshValues = UI.Refresh

-- A setting changed through its control (or a Reset told it to show its value again): a slider or a color
-- redraws its own row (they change many times a second while dragged); anything else redraws the page, since
-- other rows may be greyed out or shown because of it.
K.onSettingChanged = function(setting)
    if not UI.IsShown() then return end
    if setting.kind:find("^switch:modules") then return end   -- Switches.lua's listener below redraws
    if state.suspend > 0 then return end
    local view = state.views[state.page]
    if not view or state.searching then return end
    if setting.slider or setting.swatch then
        for _, v in pairs(view.rows) do
            if v.row.data.setting == setting and v.frame:IsShown() then v.RefreshValue() end
        end
        return
    end
    Layout(view)
end
K.onRefresh = UI.Refresh
-- Rows greyed out for combat (profile changes, key bindings) follow it: redrawn as it starts and ends. Nothing
-- runs for this while the window is shut.
local function OnCombatChange() if UI.IsShown() then UI.Refresh() end end
-- The screen changed while the window is open (resolution, UI scale): the size it has is brought inside the new bounds.
local function OnScreenChange()
    if win and win:IsShown() and not state.sizing then Fit(true) end
end
R:On("DISPLAY_SIZE_CHANGED", OnScreenChange)
R:On("UI_SCALE_CHANGED", OnScreenChange)
R:On("PLAYER_REGEN_DISABLED", OnCombatChange)
R:On("PLAYER_REGEN_ENABLED", OnCombatChange)
R.Switches.OnChange(function()
    if state.suspend > 0 then return end
    UI.Refresh()
end)

---------------------------------------------------------------------------
-- Esc: the open list, then the Reminders companion (the image picker or the template catalog), then the window. Through the game's UISpecialFrames, as an
-- addon's window should: RegisterGameMenuEscHandler is the game's own, and an addon calling it writes into the
-- game's handler table and re-sorts it from insecure code, which taints the Esc path (SpellStopCasting then
-- reports ADDON_ACTION_FORBIDDEN). The one entry is a stand-in answering the two calls the game makes of a
-- frame there, so the list is put away before the window, and a color picker that is open is left to close
-- first (it is in the same list and closes itself; this entry is first, so it is asked while the picker is up).
---------------------------------------------------------------------------
local ESC_NAME = "TwichUISettingsEsc"
local escape = {}
function escape:IsShown()
    if Wg.ColorPicker.Shown() then return false end
    local picker = R.MagicInventory and R.MagicInventory.Picker
    if picker and picker.IsShown() then return false end -- its own special frame closes first
    return Wg.MenuShown() or UI.IsShown()
end
function escape:Hide()
    local catalog, designer, picker = R.RemindersCatalog, R.RemindersDesigner, R.SettingsArtworkPicker
    if Wg.MenuShown() then
        Wg.CloseMenu()
    elseif R.WorkshopJunkSettings and R.WorkshopJunkSettings.Shown() then
        R.WorkshopJunkSettings.Close()
    elseif R.MagicInventoryPage and R.MagicInventoryPage.CloseItemFilters and R.MagicInventoryPage.CloseItemFilters() then
        -- The focused editor closes without saving or closing its parent rule draft.
    elseif picker and picker.Shown() then
        picker.Close()   -- the candidate is discarded; nothing was written
    elseif catalog and catalog.Shown() then
        catalog.Hide()
    elseif designer and designer.Shown() then
        if not designer.CancelDrag() then designer.RequestClose() end
    elseif R.JunkBuilder and R.JunkBuilder.Shown() then
        if not R.JunkBuilder.CancelDrag() then R.JunkBuilder.RequestClose() end
    else
        UI.Close()
    end
end
if UISpecialFrames then
    _G[ESC_NAME] = escape
    local listed
    for _, name in ipairs(UISpecialFrames) do
        if name == ESC_NAME then listed = true end
    end
    if not listed then tinsert(UISpecialFrames, 1, ESC_NAME) end   -- before the picker: it is asked while the picker is still up
    UI.escape = "special-frames"
end

-- Last: the rest of TwichUI knows the settings window is here once every file of it has loaded.
R.SettingsUI = UI
