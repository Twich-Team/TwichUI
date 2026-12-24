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
-- Compatibility contract for the development-only Settings Center capture.
local UI = { VisualReviewProtocol = 5 }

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
local ROW_MIN, SECTION_PAD, GAP = 32, 16, 15
local SECTION_GLYPH = 28   -- a section's own icon (K.Accent)
local RESET_H, PAGE_BOTTOM = 52, 12   -- the page's own Reset area, and the room under the last thing on a page
local NAV_ROW, NAV_GROUP = 30, 34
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

local anchors={TOPLEFT=true,TOP=true,TOPRIGHT=true,LEFT=true,CENTER=true,RIGHT=true,BOTTOMLEFT=true,BOTTOM=true,BOTTOMRIGHT=true}
local function FinitePlace(value) return type(value)=="number" and value==value and math.abs(value)<math.huge end

-- Both Settings presentations use the existing profile-scoped position.
-- A display or scale change clamps the visible frame without rewriting it.
function UI.ClampWindowPlace(frame)
    if not frame or not UIParent then return end
    local x,y=frame:GetCenter()
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local scale=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
    if not (FinitePlace(x) and FinitePlace(y) and FinitePlace(sw) and FinitePlace(sh) and scale>0) then return end
    local halfW,halfH=frame:GetWidth()*scale/2,frame:GetHeight()*scale/2
    local function Clamp(pos,size,half)
        local lo=math.min(size/2,half+8);local hi=math.max(size/2,size-half-8)
        return math.max(lo,math.min(hi,pos))
    end
    local cx,cy=Clamp(x*scale,sw,halfW),Clamp(y*scale,sh,halfH)
    if math.abs(cx-x*scale)>.5 or math.abs(cy-y*scale)>.5 then
        frame:ClearAllPoints();frame:SetPoint("CENTER",UIParent,"CENTER",(cx-sw/2)/scale,(cy-sh/2)/scale)
    end
end

function UI.RestoreWindowPlace(frame,defaultY)
    local saved = TwichUIDB and TwichUIDB.ui and TwichUIDB.ui.settingsWindow
    frame:ClearAllPoints()
    if type(saved)=="table" and anchors[saved.point] and anchors[saved.relativePoint]
        and FinitePlace(saved.x) and FinitePlace(saved.y) then
        frame:SetPoint(saved.point, UIParent, saved.relativePoint, saved.x, saved.y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", defaultY or 20)
    end
    UI.ClampWindowPlace(frame)
end
local function Place() UI.RestoreWindowPlace(win,20) end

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
function UI.SaveWindowPlace(frame,sized,preserveSize)
    if not (TwichUIDB and TwichUIDB.ui and R.Profiles.Available()) then return end
    UI.ClampWindowPlace(frame)
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    if not (anchors[point] and anchors[relativePoint] and FinitePlace(x) and FinitePlace(y)) then return end
    local record = { point = point, relativePoint = relativePoint, x = x, y = y }
    if sized then record.w, record.h = math.floor(frame:GetWidth() + 0.5), math.floor(frame:GetHeight() + 0.5)
    elseif preserveSize then
        local prior=TwichUIDB.ui.settingsWindow
        if type(prior)=="table" then record.w,record.h=prior.w,prior.h end
    end
    TwichUIDB.ui.settingsWindow = record
end
local function SavePlace() UI.SaveWindowPlace(win,state.sized,false) end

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
    if not Design.IsReference() then Design.Font(v.label, "control") end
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
        v.control = Design.VisualToggle(f, row)
        v.visualToggle = v.control ~= nil
        v.control = v.control or Wg.Checkbox(f, function(on) setting:SetValue(on) end)
        Put(v.control, -6)
        -- the whole row is the checkbox's label
        f:SetScript("OnClick", function()
            if row:Enabled() then setting:SetValue(not setting:GetValue()) end
        end)
        if not v.visualToggle then
            f:HookScript("OnEnter", function() v.control:SetHot(true) end)
            f:HookScript("OnLeave", function() v.control:SetHot(false) end)
        end
    elseif kind == "dropdown" then
        local C, Q = R.DesignComponents, R.QuietForged
        v.strip = Design.ChoiceStrip(f, row)
        if v.strip then
            v.control = v.strip
            if v.strip.fullWidth then
                v.strip:Fit(math.max(120, width - indent - 16))
                v.label:SetWidth(math.max(1, width - indent - 16))
                v.reason:SetWidth(math.max(1, width - indent - 16))
            else
                controlX = width - v.strip:GetWidth() - 8
                v.label:SetWidth(math.max(1, controlX - indent - 16))
                v.reason:SetWidth(math.max(1, controlX - indent - 16))
            end
        elseif row.media and C and C.MediaSelector and Q and Q.Context then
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
        if row.largeSwatch then v.control:SetSize(76, 24); v.largeSwatch = true end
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
    if v.control and not v.strip and not Design.IsReference() and (kind == "button" or kind == "dropdown") then
        v.control:SetHeight(math.max(26, v.control:GetHeight()))
    end
    if row.extra and v.control then
        local ok, extra = pcall(row.extra, f, v.control)
        if ok then v.extra = extra else R.Fault("settings row " .. row.id, extra) end
    end

    if v.control then
        LinkTip(f, v.control)
        if v.control.slider then LinkTip(f, v.control.slider) end
    end

    -- Label measurements include dependency indent, keeping each group aligned
    -- even when the window is much wider than its configuration controls.
    function v.LabelDemand()
        if v.strip and v.strip.fullWidth then return 156 end
        local label = row:GetName() or ""
        if kind == "link" then label = label:gsub("%s%s%s.*$", "") end
        if v.label:GetText() ~= label then v.label:SetText(label) end
        local w = v.label.GetUnboundedStringWidth and v.label:GetUnboundedStringWidth() or v.label:GetStringWidth()
        return (w or 0) + indent + 26
    end
    function v.Resize(newWidth, paired, demand)
        local fullChoice = v.strip and v.strip.fullWidth
        if v.strip and v.strip.Fit then
            v.strip:Fit(math.max(120, fullChoice and newWidth - indent - 16 or math.floor(newWidth * .62)))
        end
        local reserve = (v.strip or v.visualToggle or v.largeSwatch) and (v.control:GetWidth() + 12) or (kind == "checkbox" or kind == "swatch") and 62 or CONTROL_W
        if v.paired == paired and width == newWidth and v.demand == demand and v.fitted then return end
        v.paired, v.fitted, v.demand = paired, true, demand
        width = newWidth
        f:SetWidth(width)
        if not v.strip and (kind == "dropdown" or kind == "slider") then
            reserve = math.max(144, math.min(300, math.floor(width * .43)))
            v.control:SetWidth(reserve - 8)
        elseif kind == "status" and v.status then
            reserve = math.max(150, math.min(400, math.floor(width * .45)))
            v.status:SetWidth(reserve - 12)
        end
        controlX = fullChoice and indent + 6 or (Design.IsReference() and math.max(indent + 48, width - reserve)
            or Design.ControlColumn(width, demand, reserve, indent))
        local labelWidth = fullChoice and width - indent - 16 or controlX - indent - 16
        v.label:SetWidth(math.max(1, labelWidth))
        v.reason:SetWidth(math.max(1, labelWidth))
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
            local measured = v.control.text.GetUnboundedStringWidth and v.control.text:GetUnboundedStringWidth() or v.control.text:GetStringWidth()
            local available = math.max(88, width - controlX - 8)
            v.control:SetWidth(math.min(available, math.max(110, measured + 28)))
            v.control.text:SetWidth(math.max(1, v.control:GetWidth() - 14))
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
        if v.strip and v.strip.fullWidth then
            v.strip:ClearAllPoints()
            v.strip:SetPoint("TOPLEFT", f, "TOPLEFT", indent + 6, -h)
            h = h + v.strip:GetHeight() + 10
        elseif v.strip then h = math.max(h, v.strip:GetHeight() + 8) end
        if v.visualToggle then h = math.max(h, v.control:GetHeight() + 10) end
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
            b = Design.Segment(strip, label, 24, navigate, TAB_H - 2)
            b.text:SetWidth(0)
            b:SetWidth(b.text:GetStringWidth() + 28)
            b.text:SetWidth(b:GetWidth() - 12)
        else
            b = Design.Segment(strip, label, 110, navigate, TAB_H - 2)
            b.text:SetWidth(0)
            b:SetSize(b.text:GetStringWidth() + 28, TAB_H - 2)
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
    local visible, previousReason = 0, nil
    local width = sec.card:GetWidth() - SECTION_PAD * 2 + 8
    local gap = 16
    local half = math.floor((width - gap) / 2)
    local demand = 156
    for _, v in ipairs(rows) do
        if v.LabelDemand and v.row:Shown() then demand = math.max(demand, v.LabelDemand()) end
    end
    local function Place(v, x, paired)
        v.Resize(paired and half or width, paired, demand)
        v.frame:ClearAllPoints()
        v.frame:SetPoint("TOPLEFT", sec.card, "TOPLEFT", SECTION_PAD - 4 + x, -inner)
        v.y = sec.top + inner
        local height = v.Refresh()
        local reason = not v.row:Enabled() and v.reason and v.reason:GetText() or nil
        if reason and reason ~= "" and reason == previousReason and not Design.IsReference() then
            v.reason:Hide()
            height = math.max(ROW_MIN, v.label:GetStringHeight() + 16,
                (v.strip or v.visualToggle) and v.control:GetHeight() + 10 or 0)
            if v.strip and v.strip.fullWidth then
                v.strip:ClearAllPoints()
                v.strip:SetPoint("TOPLEFT", v.frame, "TOPLEFT", v.row.parent and 24 or 6, -(v.label:GetStringHeight() + 16))
                height = v.label:GetStringHeight() + 26 + v.strip:GetHeight()
            end
            v.frame:SetHeight(height)
        end
        previousReason = reason
        v.frame:Show()
        visible = visible + 1
        return height
    end
    -- Pair only adjacent peer switches or swatches. A prerequisite, a control with
    -- extra artwork, and a labelled action always keep their own full-width row.
    local i = 1
    while i <= #rows do
        local v, peer = rows[i], rows[i + 1]
        local kind = v.row.kind
        if not v.row:Shown() then
            v.frame:Hide()
            v.y = nil
        elseif half >= 290 and (kind == "checkbox" or kind == "swatch") and peer and peer.row.kind == kind
            and v.row.parent == peer.row.parent and not v.badge and not peer.badge
            and (not v.extra and not peer.extra or v.largeSwatch and peer.largeSwatch) and peer.row:Shown() and not Design.IsReference() then
            local h = Place(v, 0, true)
            inner = inner + math.max(h, Place(peer, half + gap, true))
            i = i + 1
        else
            inner = inner + Place(v, 0)
        end
        i = i + 1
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
    local experience = Design.Experience(page)
    view.experience = experience
    local tabs = experience and {} or K.Tabs(page.key)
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
    if page.def.materialHeader then Design.Font(view.title, "page") end
    if not page.def.hero and Icons and root.def.icon then
        view.titleIcon = chrome:CreateTexture(nil, "ARTWORK")
        view.titleIcon:SetSize(39, 39)
        view.titleIcon:SetPoint("TOPLEFT", 2, -2)
        if Icons.Apply(view.titleIcon, root.def.icon, 36) then
            view.title:SetPoint("TOPLEFT", 49, -4)
        else
            view.titleIcon:Hide()
            view.title:SetPoint("TOPLEFT", 2, -4)
        end
    else
        view.title:SetPoint("TOPLEFT", 2, -4)
    end
    view.title:SetText((experience or #tabs > 0) and root.name or (page.group == "home" and page.nav or page.name))
    if experience then
        for _, entry in ipairs(experience) do
            if entry.auxiliary then
                local auxiliary = page.key == entry.route
                if auxiliary then view.title:SetText(page.name) end
                view.auxiliarySeparate = not auxiliary
                view.auxiliaryButton = Wg.Button(chrome, auxiliary and "Back to reminders" or entry[1], 164, "secondary", function()
                    UI.Navigate(auxiliary and root.key or entry.route)
                end)
                view.auxiliaryButton:SetPoint("TOPRIGHT", -2, -44)
            end
        end
    end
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
        Design.Font(view.title, "compactTitle")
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
        I.Tip(view.sampleButton, "Live sample", "An isolated example using your settings. Dock it beside the window when there is room. Leaving the page or searching closes it.")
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
                sec.collapsible = not experience and (header.settingsSecondary == true or Design.Secondary(page, label)) and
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
            RefreshDiscovery = function() UI.Refresh() end,
            Reveal = function(item) UI.RevealFrame(item) end,
        }, page.def.hero)
    end
    -- a page of feature cards says which profile its changes are saved in, and who else that profile is for
    if (view.hasCards or experience) and not page.def.compact then
        view.scope = Wg.Text(experience and chrome or frame, "meta")
        view.scope:SetWidth(CONTENT_W - 8)
    end

    local tasks = Design.Tasks(page)
    if tasks then
        view.tasks, view.task = tasks, tasks[1][1]
    end
    local destinations = tasks
    if experience then
        destinations = {}
        for _, entry in ipairs(experience) do if not entry.auxiliary then destinations[#destinations + 1] = entry end end
    end
    if destinations and #destinations > 1 then
        view.destinations = destinations
        view.taskbar = CreateFrame("Frame", nil, view.chrome or frame)
        view.taskbar:SetHeight(30)
        view.taskButtons = {}
        for i, entry in ipairs(destinations) do
            local button = Design.Segment(view.taskbar, entry[1], 140, function()
                if experience then UI.Navigate(entry.route, nil, entry[1]); return end
                view.task = entry[1]
                Layout(view)
                if scroll.StopMotion then scroll:StopMotion() end
                scroll:SetVerticalScroll(0)
            end, experience and 32 or nil)
            view.taskButtons[i] = button
        end
    end

    if page.def.previewInspector then
        local card = CreateFrame("Frame", nil, frame, "BackdropTemplate")
        Wg.Panel(card)
        local title = Wg.Text(card, "heading")
        title:SetPoint("TOPLEFT", SECTION_PAD, -SECTION_PAD)
        local caption = Wg.Text(card, "small")
        caption:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
        caption:SetText("Selected component · changes apply immediately")
        card:Hide()
        view.inspector = { card = card, title = title, caption = caption, rows = {}, moved = {} }
        view.inspectionPart = Design.InspectorPart(page)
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
        text:SetText("")
        text:Hide()
        local button = Wg.Button(view.reset, experience and "Reset all page settings" or "Reset this page", experience and 190 or 140, "secondary", function()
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
        I.Tip(button, "Restore this page's defaults", "Review the affected settings before confirming. Other pages and saved feature records are preserved.")
        view.reset.button = button
        if page.def.materialHeader then
            M.ReminderControl(button, "action")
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
    local statusPage = view.experience and K.Root(page.key) or page
    if statusPage.def.overview and statusPage.def.overview.status then ok, status = pcall(statusPage.def.overview.status) end
    view.status:SetText(ok and status or "")
    local y = page.def.compact and 31 or (4 + (view.title:GetStringHeight() or 18) + 6)
    if view.titleIcon and view.titleIcon:IsShown() then y = math.max(40, y) end
    local titleBottom = y
    local hasDesc = view.desc:GetText() ~= ""
    local function Desc()
        view.desc:ClearAllPoints()
        view.desc:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -y)
        if view.sampleButton then
            view.desc:SetWidth(view.w - 150)
            view.sampleButton:ClearAllPoints(); view.sampleButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -y)
        end
        if view.auxiliaryButton and not view.auxiliarySeparate then
            view.desc:SetWidth(view.w - 178)
            view.auxiliaryButton:ClearAllPoints(); view.auxiliaryButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -y)
            y = y + math.max(0, view.auxiliaryButton:GetHeight() - (view.desc:GetStringHeight() or 12) - 10)
        elseif view.auxiliarySeparate then
            -- Reminders' primary switch occupies the upper-right header lane.
            view.desc:SetWidth(view.w - 238)
        end
        if hasDesc then y = y + (view.desc:GetStringHeight() or 12) + 10 else y = y + 4 end
        if view.auxiliarySeparate then
            y = math.max(68, y)
            view.auxiliaryButton:ClearAllPoints(); view.auxiliaryButton:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -y)
            y = y + view.auxiliaryButton:GetHeight() + 8
        end
        if view.scope then
            local current, shared = ProfileShare()
            view.scope:SetText(Design.ExperienceScope(page, view.task) or (current and ("Saved in the profile \"%s\", %s."):format(current, shared)
                or "Profiles aren't available right now."))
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
        local x, top, total = 0, 0, 0
        for _, button in ipairs(view.taskButtons) do
            button.text:SetWidth(0)
            local needed = math.min(view.w, math.max(112, button.text:GetStringWidth() + 32))
            button.taskWidth = needed
            total = total + needed + 6
        end
        local spare = math.max(0, math.min(72, math.floor((view.w + 6 - total) / #view.destinations)))
        for i, button in ipairs(view.taskButtons) do
            local width = button.taskWidth + spare
            if x + width > view.w then x, top = 0, top + 38 end
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", x, -top)
            button:SetSize(width, 32)
            button.text:SetWidth(width - 12)
            local destination = view.destinations[i]
            button:SetSelected(view.task == destination[1] and (not destination.route or destination.route == page.key))
            x = x + width + 6
        end
        view.taskbar:SetHeight(top + 34)
        y = y + top + 44
    end
    -- Keep the live sample within fixed chrome above the scrolling inspector.
    if view.sampleButton and view.chrome then y = y + Companion.Layout(view, y, true) end
    if view.hosted and page.def.experiencePinnedHost and view.chrome then
        view.hostedPinned = Design.HostVisible(page, view.task)
        view.hosted:SetShown(view.hostedPinned)
        if view.hostedPinned then
            local h = HostHeight(page)
            view.hosted:SetParent(view.chrome)
            view.hosted:ClearAllPoints(); view.hosted:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
            view.hosted:SetSize(view.w, h)
            y = y + h + GAP
        end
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
    if view.sampleButton and not view.chrome then y = y + Companion.Layout(view, y) end
    local previewFirst = Design.PreviewFirst(page) or page.def.experienceHost ~= nil
    local after = view.hosted and not previewFirst and page.def.hostAfter or nil
    local function PlaceHost(gap)
        if not Design.HostVisible(page, view.task) then view.hosted:Hide(); return end
        local h = HostHeight(page)
        view.hosted:ClearAllPoints()
        view.hosted:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
        view.hosted:SetHeight(h)
        view.hosted:Show()
        y = y + h + gap
    end
    if view.hosted and not view.hostedPinned and not after then PlaceHost(previewFirst and GAP or 0) end
    local placed = false
    local sectionGap = view.qol and view.cardRenderer.gap or GAP
    local sections = view.sections
    if view.experience and view.task then
        view.sectionOrders = view.sectionOrders or {}
        if not view.sectionOrders[view.task] then view.sectionOrders[view.task] = Design.ExperienceSections(page, view.task, sections) end
        sections = view.sectionOrders[view.task]
    end
    local columns = Design.ColumnCount(page, view.w, sections)
    local columnWidth = math.floor((view.w - sectionGap * (columns - 1)) / columns)
    local column, rowTop, rowBottom = 0, y, y
    local function FinishRow()
        if column > 0 then y = rowBottom; column = 0 end
    end
    local function FitSection(sec, width)
        sec.card:SetWidth(width)
        if sec.title and not sec.isCard then
            local trailing = sec.collapsible and 116 or 40
            local leading = sec.glyph and SECTION_GLYPH + 8 or 0
            sec.title:SetWidth(math.max(80, width - SECTION_PAD * 2 - trailing - leading))
        end
        if sec.desc and not sec.isCard then
            -- Untitled sections place their description alongside the help button.
            local trailing = not sec.titled and sec.help and sec.help:GetWidth() + 8 or 0
            sec.desc:SetWidth(math.max(1, width - SECTION_PAD * 2 - trailing))
        end
    end
    local function Active(sec)
        local active = (not sec.header or sec.header:Shown()) and (not view.tasks or Design.TaskFor(page, sec.header and sec.header:GetName()) == view.task)
        if page.key == "overview" and view.hero then active=active and view.hero.shown=="home" and view.hero.utilities end
        return active
    end
    -- The selected component uses the very same controls as the page. A
    -- compact display keeps the ordinary layout and exact setting focus.
    local bodyWidth, inspectorBottom = view.w, y
    local inspector = view.inspector
    if inspector then
        local part = view.inspectionPart
        local selected, rows = {}, {}
        if part and view.w >= 780 and view.task == page.def.previewInspector.destination then
            local function Include(id)
                local v = view.rows[id]
                if v and not selected[v] and not v.strip and Active(v.section) and v.row:Shown() then
                    selected[v] = true
                    rows[#rows + 1] = v
                end
            end
            Include(part.row)
            for _, id in ipairs(part.rows or {}) do Include(id) end
        end
        for v in pairs(inspector.moved) do
            if not selected[v] then v.frame:SetParent(v.section.card) end
        end
        inspector.moved = selected
        inspector.rows = rows
        inspector.card:SetShown(#rows > 0)
        if #rows > 0 then
            local inspectorWidth = math.max(320, math.min(430, math.floor(view.w * .36)))
            bodyWidth = view.w - inspectorWidth - sectionGap
            inspector.card:SetWidth(inspectorWidth)
            inspector.card:ClearAllPoints()
            inspector.card:SetPoint("TOPLEFT", frame, "TOPLEFT", bodyWidth + sectionGap, -y)
            inspector.title:SetText(part.label)
            inspector.title:SetWidth(inspectorWidth - SECTION_PAD * 2)
            inspector.caption:SetWidth(inspectorWidth - SECTION_PAD * 2)
            inspector.top = y
            for _, v in ipairs(rows) do if v.frame:GetParent() ~= inspector.card then v.frame:SetParent(inspector.card) end end
            local start = SECTION_PAD + (inspector.title:GetStringHeight() or 20) + (inspector.caption:GetStringHeight() or 13) + 14
            local height = UI.PlaceRows(inspector, rows, start) + SECTION_PAD
            inspector.card:SetHeight(height)
            inspectorBottom = y + height + sectionGap
        end
        columns = Design.ColumnCount(page, bodyWidth, sections)
        columnWidth = math.floor((bodyWidth - sectionGap * (columns - 1)) / columns)
    end
    -- Adjacent ordinary sections share a layout row. Full-width hosted and
    -- feature-card content keeps its own bounds and order.
    for index, sec in ipairs(sections) do
        local active = Active(sec)
        local ordinaryRows = sec.rows
        if inspector and next(inspector.moved) then
            ordinaryRows = {}
            for _, row in ipairs(sec.rows) do
                if not inspector.moved[row] then ordinaryRows[#ordinaryRows + 1] = row end
            end
            if #ordinaryRows == 0 and #sec.rows > 0 then active = false end
        end
        if not active then
            sec.card:Hide()
            for _, row in ipairs(ordinaryRows) do row.frame:Hide(); row.y = nil end
        else
        local card, inner = sec.card, SECTION_PAD
        local visible = 0
        local nextSection = sections[index + 1]
        local lane = columns > 1 and Design.ColumnSection(page, sec)
            and (column > 0 or nextSection and Active(nextSection) and Design.ColumnSection(page, nextSection))
        if not lane then FinishRow() end
        if lane and column == 0 then rowTop, rowBottom = y, y end
        if lane then y = rowTop end
        local x = lane and column * (columnWidth + sectionGap) or 0
        FitSection(sec, lane and columnWidth or Design.FormPanelWidth(page, sec, bodyWidth))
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
            sec.title:SetText(homeHelp and "Need a hand?" or Design.SectionTitle(page, sec.header:GetName() or ""))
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
            local showDesc = not homeHelp and (not sec.collapsible or sec.expanded) and Design.InlineSectionHelp(page, sec.header, sec, desc)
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
                inner, shown = UI.PlaceRows(sec, ordinaryRows, inner)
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
            card:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
            card:SetHeight(inner)
            y = y + inner + sectionGap
            if lane then
                rowBottom = math.max(rowBottom, y)
                column = column + 1
                if column == columns then FinishRow() end
            end
            placed = true
        end
        if after and sec.header and sec.header:GetName() == after then
            FinishRow()
            PlaceHost(GAP)
            after = nil
        end
        end
    end
    FinishRow()
    if after then   -- the section it follows isn't on the page: after the last one
        PlaceHost(GAP)
        placed = true
    end
    if inspector and inspector.card:IsShown() then y = math.max(y, inspectorBottom); placed = true end
    if placed then y = y - sectionGap end   -- the gap belongs between two things, not after the last
    if view.reset then
        local show = page.key ~= "overview" or not view.hero or (view.hero.shown == "home" and view.hero.utilities)
        view.reset:SetShown(show)
        if show then
            view.reset:ClearAllPoints()
            view.reset:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(y + 12))
            y = y + 12 + RESET_H
        end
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
    if item.badge then
        local badge = R.SettingsDiscovery and R.SettingsDiscovery.Badge(item.page.key)
        item.badge:SetShown(badge ~= nil)
    end
end

local function PaintNav()
    if state.LayoutNav then state.LayoutNav() end
    if state.PaintGroupBadges then state.PaintGroupBadges() end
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
function UI.Navigate(key, rowId, destination)
    -- Exact-setting callers keep their route when a Home utility moves into
    -- the Global Appearance workspace.
    local requested = rowId and K.rowsById[rowId]
    if key == "overview" and requested and requested.page == "globalAppearance" then key = requested.page end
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
    local previousView = state.views[page.key]
    local requestedSection = requested and (requested.kind == "header" and requested or requested.section)
    local newDestination = destination or (requestedSection and Design.TaskFor(page, requestedSection:GetName()))
    local switchingDestination = previousView and previousView.experience and newDestination and previousView.task ~= newDestination
    if changed then
        if Companion then Companion.Hide() end
    end
    if changed or switchingDestination then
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
    if view.experience and view.tasks then
        if destination then
            for _, entry in ipairs(view.tasks) do if entry[1] == destination then view.task = destination; break end end
        elseif changed and not rowId and visitKind ~= "restore" then view.task = view.tasks[1][1] end
    end
    for k, other in pairs(state.views) do
        other.frame:SetShown(k == page.key)
        if other.chrome then other.chrome:SetShown(k == page.key) end
        -- a page left (or interrupted mid-arrival) goes back to full opacity, so it is never found dim later
        if k ~= page.key and other.fade then other.fade:Set(1) end
    end
    local row = rowId and K.rowsById[rowId]
    if row and row.page ~= page.key then row = nil end
    if row and view.inspector then
        view.inspectionPart = Design.InspectorPart(page, row.id) or view.inspectionPart
    end
    -- a card's rule asked for by search or a link: its card opens first, so the row can be shown and marked
    if row and view.qol then view.cardRenderer.Reveal(view, nil, row)
    elseif row and row.ruleOf and Cards then Cards.Reveal(view, view.sectionsById[row.ruleOf.id], row) end
    if row then
        if page.key == "overview" and view.hero then view.hero.shown="home";view.hero.utilities=true end
        local target = view.rows[row.id]
        local section = target and target.section or view.sectionsById[SectionId(page, row.kind == "header" and row or row.section)]
        if section and section.collapsible then section.expanded = true end
        if section and view.tasks then view.task = Design.TaskFor(page, section.header and section.header:GetName()) end
    end
    if page.def.onShow then
        local ok, err = pcall(page.def.onShow)
        if not ok then R.Fault("settings page " .. page.key, err) end
    end
    if R.SettingsDiscovery and visitKind ~= "restore" and not UI.ReviewPrivacy() then
        R.SettingsDiscovery.Visit(page.key, row and row.id)
    end
    Layout(view)
    if Companion and Companion.FocusRow and row then Companion.FocusRow(page.key, row.id) end
    -- Quick access learns from a visit the player made: not the window returning to its last page, not the same feature
    -- again (a tab of it, a row on it), and only for a feature (Home and the configuration pages are not offered).
    if QA and visitKind ~= "restore" and not UI.ReviewPrivacy() then
        local root = K.Root(page.key)
        if root and (visitKind == "open" or fromRoot ~= root) and QA.Eligible(root) and QA.Visit(root.key)
            and state.RefreshQuick then
            state.RefreshQuick()
        end
    end
    if state.LayoutNav and (changed or rowId or visitKind == "open") then state.LayoutNav(false, true) end
    PaintNav()
    -- a page returned to is where it was left; a row asked for is scrolled to below
    if destination and visitKind ~= "restore" then ScrollTo(0)
    elseif arriving and not row then ScrollTo(state.scrollOf[page.key] or 0) end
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
    list:SetPoint("TOPLEFT", 6, -110)
    list:SetPoint("BOTTOMRIGHT", -6, 52)
    list:EnableMouseWheel(true)
    local child = CreateFrame("Frame", nil, list)
    child:SetWidth(NAV_W - 12)
    list:SetScrollChild(child)
    local byKey, quickRows, groups = {}, {}, {}
    local shortLabels={classBars="Class resource bars",sharing="Sharing",cozyBag="Cozy Bag",targetArt="Target portrait",classPortrait="Class portrait"}
    local function MakeItem(page, shortcut)
        local pinned = page.group == "home"
        local item = CreateFrame("Button", nil, pinned and nav or child)
        item.pinned = pinned
        item:SetHeight(NAV_ROW)
        item.page, item.shortcut = page, shortcut
        item.icon = item:CreateTexture(nil, "ARTWORK")
        item.icon:SetSize(NAV_ICON, NAV_ICON)
        local indent = pinned and 8 or 20
        if page.key == "mapToolbar" or page.key == "worldMap" then indent = 30 end
        item.icon:SetPoint("LEFT", indent, 0)
        item.icon:SetShown(Icons and page.def.icon and Icons.Apply(item.icon, page.def.icon, NAV_ICON) and true or false)
        item.text = Wg.Text(item, "body")
        M.ReminderFont(item.text, pinned and 15 or 14, pinned)
        item.text:SetPoint("LEFT", indent + NAV_ICON + 7, 0)
        item.text:SetPoint("RIGHT", -6, 0)
        item.text:SetWordWrap(true)
        item.text:SetText(shortLabels[page.key] or page.nav)
        I.Tip(item, page.name, function()
            local badge = R.SettingsDiscovery and R.SettingsDiscovery.Badge(page.key)
            local description = page.def.description or ""
            return badge and (description .. "\n\n" .. badge .. " · See What's New") or description
        end)
        item:SetScript("OnClick", function(self) UI.Navigate(self.page.key) end)
        M.NavItem(item)
        item.badge = Wg.Text(item, "meta")
        item.badge:SetPoint("RIGHT", -8, 0)
        item.badge:SetWidth(10)
        item.badge:SetJustifyH("CENTER")
        item.badge:SetText("•")
        Wg.Color(item.badge, pal.bronzeText)
        item.labelWidth = NAV_W - 12 - indent - NAV_ICON - 30
        item.text:SetWidth(item.labelWidth)
        item.text:ClearAllPoints()
        item.text:SetPoint("LEFT", indent + NAV_ICON + 7, 0)
        item.navHeight=math.max(NAV_ROW,math.ceil((item.text:GetStringHeight() or 15)+6))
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
            groups[#groups + 1] = { key = category.key, icon = category.icon, label = category.label, pages = pages, expanded = false }
        end
    end
    local maps = {key="maps", icon="mapsNavigation", label="Maps", pages={}, expanded=true}
    for _, key in ipairs({"mapToolbar", "worldMap"}) do if byKey[key] then maps.pages[#maps.pages+1]=byKey[key].page end end
    local function Heading(group)
        local button = CreateFrame("Button", nil, child)
        button:SetHeight(NAV_GROUP)
        group.frame = button
        local text = Wg.Text(button, "body")
        M.ReminderFont(text, 14, true)
        local indent = group == maps and 20 or 8
        local labelX = group.icon and indent + 30 or indent
        if group.icon then
            local icon = button:CreateTexture(nil, "ARTWORK")
            icon:SetSize(24,24); icon:SetPoint("LEFT",indent,0); Icons.Apply(icon,group.icon,24)
        end
        text:SetPoint("LEFT", labelX, 0)
        group.labelWidth = NAV_W-12-labelX-22
        text:SetWidth(group.labelWidth); text:SetWordWrap(true)
        text:SetText(group.label)
        group.text, button.text = text, text
        if group.pages then
            group.arrow = Wg.Text(button, "body")
            group.arrow:SetPoint("RIGHT", -8, 0)
            group.badge = Wg.Text(button, "meta")
            group.badge:SetPoint("RIGHT", group.arrow, "LEFT", -6, 0)
            group.badge:SetWidth(10)
            group.badge:SetJustifyH("CENTER")
            group.badge:SetText("•")
            Wg.Color(group.badge, pal.bronzeText)
            text:SetWidth(group.labelWidth - 10)
            button:SetScript("OnClick", function()
                group.expanded = not group.expanded
                if group.expanded and group ~= maps then
                    for _, other in ipairs(groups) do if other ~= group then other.expanded = false end end
                end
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
    Heading(maps)
    state.PaintGroupBadges = function()
        for _, group in ipairs(groups) do
            local badge = R.SettingsDiscovery and R.SettingsDiscovery.GroupBadge(group.key)
            group.badge:SetShown(badge ~= nil)
        end
    end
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
                if changed and root.group ~= "home" then group.expanded = group.key == root.group
                elseif group.key == root.group and not group.expanded then group.expanded, force = true, true end
            end
            if (root.key == "mapToolbar" or root.key == "worldMap") and not maps.expanded then maps.expanded,force=true,true end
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
        local pinnedY = 8
        for _, page in ipairs(K.GroupPages("home")) do
            local item = byKey[page.key]
            item:ClearAllPoints(); item:SetPoint("TOPLEFT",nav,"TOPLEFT",6,-pinnedY);item:SetPoint("TOPRIGHT",nav,"TOPRIGHT",-6,-pinnedY)
            item.navTop = pinnedY - 110; item:Show();pinnedY=pinnedY+item.navHeight
        end
        list:ClearAllPoints();list:SetPoint("TOPLEFT", 6, -pinnedY-6);list:SetPoint("BOTTOMRIGHT",-6,52)
        maps.frame:Hide()
        quick.frame:SetShown(#quick.keys > 0)
        if #quick.keys > 0 then
            Place(quick.frame, quick.height)
            for _, key in ipairs(quick.keys) do Place(quickRows[key], quickRows[key].navHeight) end
        end
        for _, group in ipairs(groups) do
            Place(group.frame, group.height)
            group.frame.sel:Hide()
            group.arrow:SetText(group.expanded and "−" or "+")
            Wg.Color(group.text, group.expanded and pal.bronzeText or pal.text)
            Wg.Color(group.arrow, group.expanded and pal.bronzeText or pal.textDim)
            if group.expanded then
                local mapsPlaced = false
                for _, page in ipairs(group.pages) do
                    if page.key == "mapToolbar" or page.key == "worldMap" then
                        if not mapsPlaced then
                            Place(maps.frame,maps.height); mapsPlaced=true
                            maps.arrow:SetText(maps.expanded and "−" or "+")
                            maps.frame.sel:Hide()
                            Wg.Color(maps.text, maps.expanded and pal.bronzeText or pal.text)
                            Wg.Color(maps.arrow, maps.expanded and pal.bronzeText or pal.textDim)
                            maps.badge:Hide()
                            if maps.expanded then for _, map in ipairs(maps.pages) do Place(byKey[map.key],byKey[map.key].navHeight) end end
                        end
                    else Place(byKey[page.key], byKey[page.key].navHeight) end
                end
            end
        end
        child:SetHeight(y + 4)
        local most = math.max(0, child:GetHeight() - list:GetHeight())
        local offset = math.min(most, list:GetVerticalScroll())
        local selected = root and byKey[root.key]
        local height = list:GetHeight()
        if (changed or reveal) and selected and not selected.pinned and selected:IsShown() and height > 0 then
            if selected.navTop < offset then offset = selected.navTop
            elseif selected.navTop + selected.navHeight > offset + height then offset = selected.navTop + selected.navHeight - height end
        end
        list:SetVerticalScroll(math.max(0, math.min(most, offset)))
    end
    local all = Wg.Button(nav, R.LayoutsLauncher and "Layout setup" or "All features...", NAV_W - 12, "secondary")
    all:SetPoint("BOTTOMLEFT", 6, 8); all:SetPoint("BOTTOMRIGHT", -6, 8); all:SetHeight(38)
    all.craftLabelInset = 40
    M.ReminderFont(all.text, 15)
    local layoutIcon=all:CreateTexture(nil,"OVERLAY");layoutIcon:SetSize(24,24);layoutIcon:SetPoint("LEFT",8,0);Icons.Apply(layoutIcon,"settingsLayout",24)
    R.SettingsCraft.Control(all, "action")
    all.text:ClearAllPoints()
    all.text:SetPoint("LEFT", 40, 0)
    all.text:SetWidth(NAV_W - 62)
    all.text:SetJustifyH("LEFT")
    all:SetScript("OnClick", function()
        if R.LayoutsLauncher and K.OpenLayoutSetup then K.OpenLayoutSetup() else UI.Navigate("explore"); ScrollTo(0) end
    end)
    I.Tip(all, R.LayoutsLauncher and "Layout setup" or "All features", R.LayoutsLauncher and "Open the layout setup workflow." or "Browse every TwichUI feature.")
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
local PaintSelection

local function ResultListWidth()
    return state.w >= 600 and math.floor(state.w * .64)-10 or state.w
end

local function ResultWidth(row)
    local width = ResultListWidth()
    row:SetWidth(width)
    row.label:SetWidth(width-60)
    row.context:SetWidth(width-60)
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
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(26, 26)
    row.icon:SetPoint("TOPLEFT", 10, -8)
    row.label = Wg.Text(row, "body")
    row.label:SetPoint("TOPLEFT", 46, -6)
    row.label:SetWidth(CONTENT_W - 220)
    row.label:SetWordWrap(true);row.label:SetMaxLines(2)
    row.context = Wg.Text(row, "meta")
    row.context:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -3)
    row.context:SetWidth(CONTENT_W - 220)
    row.context:SetWordWrap(true);row.context:SetMaxLines(2)
    M.MaterialHover(row, function() return not row.selected end)
    row:HookScript("OnEnter", function(self)
        if state.searching and self.result then state.selected=i;PaintSelection() end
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

PaintSelection = function()
    for i, row in ipairs(resultRows) do
        local selected = row:IsShown() and i == state.selected
        row.selected = selected
        row.bar:SetShown(selected)
        row.sel:SetShown(selected)
        row.bg:SetColorTexture(0, 0, 0, 0)
    end
    local detail=resultsView.detail
    if not detail then return end
    local result=state.results[state.selected]
    detail:SetShown(result~=nil and state.w>=600)
    if not result then return end
    local e=result.entry
    detail.title:SetText(Search.Highlight(e.label, state.resultQuery))
    detail.context:SetText(Search.Highlight(e.breadcrumb, state.resultQuery))
    Icons.Apply(detail.icon,e.icon,40)
    detail.description:SetText(R.SettingsDesign.Summary(e.desc or K.pages[e.page].def.description or ""))
    local setting=e.row and e.row.data and e.row.data.setting
    local ok,value=false,nil
    if setting and not UI.ReviewPrivacy() then ok,value=pcall(K.ValueText,setting) end
    detail.note:SetText(Search.Note(e) or (ok and value and ("Current: "..value)) or "")
end

local function DrawResults(query)
    local pt = Perf.on and Perf.Start("settings.search")
    if state.resultQuery~=query then state.resultQuery=query;state.expandedResults=false end
    local results=Search.Run(query)
    local groups=Search.Groups(results,state.expandedResults)
    state.results,state.selected={},1
    local y=4
    resultsView.title:SetText("Search: "..query:gsub("|","||"));resultsView.title:SetWidth(ResultListWidth()-8);resultsView.title:SetWordWrap(true)
    resultsView.help:SetText(#results==0 and "No matches. Try a feature or setting name." or (#results.." matches · Enter to open · ↑ ↓ to select"))
    y=y+(resultsView.title:GetStringHeight() or 16)+4+(resultsView.help:GetStringHeight() or 12)+14
    local width=ResultListWidth()
    local detail=resultsView.detail
    if not detail then
        detail=CreateFrame("Frame",nil,resultsView,"BackdropTemplate");resultsView.detail=detail
        if R.QuietForged then R.QuietForged.Panel(detail) else M.PanelFace(detail,"card") end
        detail.icon=detail:CreateTexture(nil,"ARTWORK");detail.icon:SetSize(40,40);detail.icon:SetPoint("TOP",0,-12)
        detail.title=Wg.Text(detail,"title");detail.title:SetPoint("TOPLEFT",12,-62);detail.title:SetWordWrap(true);detail.title:SetMaxLines(2)
        detail.context=Wg.Text(detail,"meta");detail.context:SetPoint("TOPLEFT",detail.title,"BOTTOMLEFT",0,-5);detail.context:SetWordWrap(true)
        detail.description=Wg.Text(detail,"body");detail.description:SetPoint("TOPLEFT",detail.context,"BOTTOMLEFT",0,-13);detail.description:SetWordWrap(true);detail.description:SetMaxLines(4)
        detail.note=Wg.Text(detail,"small");detail.note:SetPoint("TOPLEFT",detail.description,"BOTTOMLEFT",0,-12);detail.note:SetWordWrap(true);detail.note:SetMaxLines(3)
        detail.open=Wg.Button(detail,"Open result",132,"secondary",function() UI.Go(state.results[state.selected]) end)
        detail.open:SetScript("OnClick",function() UI.Go(state.results[state.selected]) end)
        detail.open:SetPoint("BOTTOMLEFT",12,12)
    end
    local dw=state.w-width-14
    detail:ClearAllPoints();detail:SetPoint("TOPLEFT",width+14,-y)
    detail:SetSize(math.max(1,dw),300)
    for _,fs in ipairs({detail.title,detail.context,detail.description,detail.note}) do fs:SetWidth(math.max(1,dw-24)) end
    resultsView.groupHeadings=resultsView.groupHeadings or {}
    for groupIndex,group in ipairs(groups) do
        local heading=resultsView.groupHeadings[groupIndex]
        if not heading then heading=Wg.Text(resultsView,"heading");resultsView.groupHeadings[groupIndex]=heading end
        heading:SetText(group.name.."  ("..group.count..")")
        heading:ClearAllPoints();heading:SetPoint("TOPLEFT",4,-y);heading:Show();y=y+25
        for _,result in ipairs(group.results) do
            local i=#state.results+1;state.results[i]=result
            local row=ResultRow(i);local e=result.entry
            row.result=result;ResultWidth(row)
            row.label:SetText(Search.Highlight(e.label,query))
            row.context:SetText(Search.Highlight(e.breadcrumb or e.context, query))
            row.icon:SetShown(Icons and e.icon and Icons.Apply(row.icon,e.icon,26) and true or false)
            row:SetHeight(math.max(42,row.label:GetStringHeight()+row.context:GetStringHeight()+12))
            row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-y);row:Show();y=y+row:GetHeight()+2
        end
        y=y+8
    end
    for i=#groups+1,#resultsView.groupHeadings do resultsView.groupHeadings[i]:Hide() end
    for i=#state.results+1,#resultRows do resultRows[i]:Hide() end
    if not resultsView.more then
        resultsView.more=Wg.Button(resultsView,"Show all matches",180,"secondary")
    end
    local hidden=#state.results<#results
    resultsView.more:SetShown(hidden or (state.expandedResults and #results>0))
    if resultsView.more:IsShown() then
        resultsView.more:SetScript("OnClick",function() state.expandedResults=not state.expandedResults;DrawResults(state.resultQuery) end)
        if resultsView.more.SetLabel then resultsView.more:SetLabel(state.expandedResults and "Show fewer matches" or "Show all matches")
        else resultsView.more.text:SetText(state.expandedResults and "Show fewer matches" or "Show all matches") end
        resultsView.more:ClearAllPoints()
        if state.w>=600 then resultsView.more:SetPoint("TOPRIGHT",0,-4)
        else resultsView.more:SetPoint("TOPLEFT",0,-y);y=y+38 end
    end
    if #state.results>0 and state.w>=600 then y=math.max(y,356) end
    resultsView:SetHeight(y+8);content:SetHeight(y+8+SHIFT_Y)
    scroll:SetVerticalScroll(0);PaintSelection()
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
        state.resultQuery=nil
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
        if heightChanged and not state.searching and view and (view.sampleButton or view.page.def.layoutOnHeightChange) then Layout(view) end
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
    UI.Navigate(key, row and row.id or nil, timing and timing.destination)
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
    PaintNav()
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
