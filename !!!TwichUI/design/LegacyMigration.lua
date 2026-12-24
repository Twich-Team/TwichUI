-- Compatibility entry points for existing addon-owned controls. Keep their
-- geometry, state setters and callbacks while using the approved components.
local R = TwichUI
local Q, C = R.QuietForged, R.DesignComponents
local A = {}
R.LegacyDesign = A

local function Variant(kind)
    if kind == "danger" or kind == "destructive" then return "destructive" end
    if kind == "confirmation" or kind == "primary" then return "primary" end
    if kind == "dropdown" or kind == "drop" then return "dropdown" end
    if kind == "nav" or kind == "navigation" then return "nav" end
    if kind == "segment" then return "segment" end
    if kind == "tab" then return "tab" end
    return "secondary"
end

local function Key(variant)
    if variant == "destructive" or variant == "primary" then return "Controls/button_primary" end
    if variant == "dropdown" then return "Controls/text_field" end
    return "Controls/button_neutral"
end

function A.Control(control, kind)
    if control.twichCraft and control.twichCraft.quietForged then
        control.twichCraft.Retype(kind)
        return control.twichCraft
    end
    local variant = Variant(kind)
    local isField = kind == "field" or control.IsObjectType and control:IsObjectType("EditBox")
    local skin = isField and Q.Input(control) or Q.Button(control, variant)
    local adapter = { quietForged = true, parts = skin }
    local selected = false
    local function Paint()
        if isField then control.designInput.Refresh(); return end
        skin.variant = variant
        skin:SetArt(selected and variant~="tab" and variant~="segment" and "Controls/nav_selected" or Key(variant))
        skin:SetSelected(selected)
        skin:RefreshFeedback()
    end
    function adapter.Retype(role)
        if isField then return end
        variant = Variant(role)
        if role == "segment" or role=="tab" or role=="nav" or role=="navigation" then
            function control:SetSelected(on)
                self.twichSelected = on == true
                selected = self.twichSelected
                Paint()
            end
        end
        Paint()
    end
    function adapter:SetSkin(name)
        selected = name == "selection" or name == "selection-hot"
        Paint()
    end
    function adapter:SetTint(r,g,b,a) for _, t in ipairs(skin) do t:SetVertexColor(r,g,b,a or 1) end end
    function adapter:SetAlpha(a) for _, t in ipairs(skin) do t:SetAlpha(a) end end
    function adapter:SetShown(on) skin:SetShown(on) end
    adapter.Refresh = Paint
    control.twichCraft = adapter
    control.quietForgedLegacyControl = true
    adapter.Retype(kind)
    return adapter
end

function A.Button(parent, label, width, kind, click, height)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width, height or 24)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.text:SetText(label or "")
    b.text:SetPoint("CENTER")
    b.text:SetJustifyH("CENTER")
    b.text:SetWordWrap(false)
    b.text:SetWidth(math.max(1, width - 6))
    b.designOwnedClickSound=true
    b:SetScript("OnClick", function(self, ...)
        if not self:IsEnabled() then return end
        if R.UIFeedback then R.UIFeedback.Play(self.designSoundEvent or (label=="×" and "close" or "select")) end
        if click then click(self, ...) end
    end)
    b:SetMotionScriptsWhileDisabled(true)
    A.Control(b, kind)
    b:HookScript("OnSizeChanged", function()
        if not b.craftLabelInset then b.text:SetWidth(math.max(1, b:GetWidth() - 6)) end
        b.quietForgedButton:SetHeight(b:GetHeight())
    end)
    b.Repaint = function() b.twichCraft.Refresh() end
    function b:Restyle() self:Repaint() end
    return b
end

function A.Input(parent, width, height)
    local b = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    b:SetSize(width, height or 22)
    b:SetAutoFocus(false)
    b:SetFontObject("GameFontHighlightSmall")
    b:SetTextInsets(6, 6, 0, 0)
    b:SetScript("OnEscapePressed", b.ClearFocus)
    b:SetScript("OnEnterPressed", b.ClearFocus)
    A.Control(b, "field")
    b.PaintEdge = b.designInput.Refresh
    return b
end

function A.Check(parent, onToggle, pill, width, height)
    local b = C.Check(Q.Context(parent), parent, "", false, onToggle, pill, {
        externalState = true, compact = true, width = width, height = height,
    })
    function b:SetChecked(on) self:SetValue(not not on, false) end
    function b:GetChecked() return self:GetValue() end
    -- the drawing's own enable, held now: a caller may replace SetEnabled with one that calls SetActive
    local enable = b.SetEnabled
    function b:SetActive(on) enable(self, not not on) end
    return b
end
function A.Tab(parent, label, width, onClick)
    return A.Button(parent, label, width or 130, "tab", onClick, 26)
end
function A.Toggle(parent, label, width, onClick)
    local b = A.Button(parent, label, width, "segment", onClick, 22)
    function b:SetOn(on) self:SetSelected(on) end
    return b
end

local function Group(parts)
    local group = { parts = parts }
    function group:SetShown(on) for _, t in ipairs(parts) do t:SetShown(on) end end
    function group:SetAlpha(a) for _, t in ipairs(parts) do t:SetAlpha(a) end end
    function group:SetTint(r,g,b,a) for _, t in ipairs(parts) do t:SetVertexColor(r,g,b,a or 1) end end
    return group
end

function A.PanelFace(frame, kind)
    if frame.quietForgedLegacyPanel then return frame.quietForgedLegacyPanel end
    local ctx = Q.Context(frame)
    local well = kind == "espresso" or kind == "editor" or kind == "canvas" or kind == "well"
    local art, backing = C.Material(ctx, frame, well and "worked_iron" or "charcoal_panel", "panel")
    local fill = Group({art, backing})
    local parts = {}
    for _, edge in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
        local t = C.Fill(ctx, frame, "separator", .8, "BORDER")
        t:ClearAllPoints()
        if edge == "TOP" or edge == "BOTTOM" then
            t:SetHeight(1); t:SetPoint(edge.."LEFT"); t:SetPoint(edge.."RIGHT")
        else
            t:SetWidth(1); t:SetPoint("TOP"..edge); t:SetPoint("BOTTOM"..edge)
        end
        parts[#parts+1] = t
    end
    fill.rim = Group(parts)
    frame.quietForgedLegacyPanel = fill
    return fill
end

function A.NavItem(item)
    local skin = Q.Navigation(item)
    item.sel = { SetShown = function(_, v) skin:SetSelected(v) end }
    function item.sel:Show() self:SetShown(true) end
    function item.sel:Hide() self:SetShown(false) end
    item.hover = item.hover or {SetAlpha=function() end,SetShown=function() end,Show=function() end,Hide=function() end}
end

function A.ScrollRail(scroll, active, motion)
    if motion then motion(scroll, active) end
    if scroll.quietForgedSharedScroll and scroll.materialRail then return scroll.materialRail.Fit end
    Q.Scroll(scroll,{shared=true})
    local rail={}
    function rail.Fit(contentHeight)
        local child=scroll.GetScrollChild and scroll:GetScrollChild()
        local total=contentHeight or child and child:GetHeight() or scroll:GetHeight()+math.max(0,scroll:GetVerticalScrollRange() or 0)
        scroll.ScrollBar:SetMetrics(math.max(0,total),math.max(0,scroll:GetHeight()),scroll:GetVerticalScroll())
    end
    function rail:SetShown() end
    scroll.materialRail=rail
    return rail.Fit
end
