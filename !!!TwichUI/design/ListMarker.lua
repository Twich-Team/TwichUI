-- Shared Forged Bookmark control. Membership changes the authored silhouette;
-- the common icon feedback controller owns interaction independently.
local R = TwichUI
local D, C = R.DesignTheme, R.DesignComponents

function C.ListMarker(ctx, parent, size, opts)
    opts = opts or {}
    local b = C.Frame(ctx, "Button", parent)
    b:SetSize(opts.hitWidth or math.max(size, 28), opts.hitHeight or math.max(size, 28))
    b:RegisterForClicks("LeftButtonUp")
    b:SetMotionScriptsWhileDisabled(true)
    local canvas = C.Frame(ctx, "Frame", b)
    canvas:SetSize(size, size)
    canvas:SetPoint("CENTER")
    canvas:EnableMouse(false)
    local icon = canvas:CreateTexture(nil, "ARTWORK")
    b.icon = icon
    local feedback = C.SliderThumbFeedback(ctx, b, icon)
    local listed = opts.listed == true
    local tooltip, path, sourcePixels
    local function Layout()
        local key = "Controls/list_marker_" .. (listed and "filled" or "outline")
        path, sourcePixels = C.SquareArt(ctx, icon, canvas, key, false)
        b.art = path
    end
    local function Paint()
        icon:SetDesaturated(not b:IsEnabled())
        b.interaction = b:IsEnabled() and feedback:State() or "disabled"
        b.motion = b.interaction == "hover" and 1 or 0
        if b.onStateChanged then b.onStateChanged(b) end
    end
    function b:SetListed(on)
        on = on == true
        if on == listed and path then return end
        listed = on
        Layout()
    end
    function b:IsListed() return listed end
    function b:SetMarkerVisible(on)
        b.visible = on == true
        icon:SetShown(b.visible)
    end
    function b:SetFocused(on) feedback:Focus(on == true); Paint() end
    function b:SetHovered(on) self.hovered=on==true; feedback:Hover(self.hovered); Paint() end
    function b:Rest()
        feedback:Reset()
        b.hovered = false
        Paint()
    end
    function b:DismissTooltip() if tooltip then tooltip:Close() end end
    function b:ShowTooltip()
        if not (opts.title or opts.text or opts.secondary) then return end
        if not tooltip then
            -- Only a hovered marker acquires a floating tooltip. Virtual rows
            -- reuse it when rebound and dismiss it before a different identity.
            tooltip = C.Tooltip(ctx, b, {title=opts.title,text=opts.text,secondary=opts.secondary,width=opts.tooltipWidth})
            b.listMarkerTooltip = tooltip
        end
        return tooltip:Open()
    end
    function b:SetReviewState(state)
        self:SetEnabled(state ~= "disabled")
        feedback:Reset()
        self.hovered = state == "hover"
        feedback:Hover(self.hovered)
        feedback:Press(state == "pressed")
        feedback:Focus(state == "focused")
        Paint()
    end
    function b:ReviewDetails()
        return {listed=listed, interaction=b.interaction, logical=size,
            physical=size * D.PixelsPerUnit(canvas), sourcePixels=sourcePixels,
            texture=icon:GetTexture() or path, artWidth=icon:GetWidth(), visible=b.visible,
            alpha=icon:GetAlpha(), hitWidth=b:GetWidth(), hitHeight=b:GetHeight()}
    end
    b:SetScript("OnEnter",function()
        b.hovered=true; feedback:Hover(true); Paint()
        if not tooltip then b:ShowTooltip() end
    end)
    b:SetScript("OnLeave",function()
        b.hovered=false; feedback:Hover(false); feedback:Press(false); Paint()
        b:DismissTooltip()
    end)
    b:SetScript("OnMouseDown",function() if b:IsEnabled() then feedback:Press(true); Paint() end end)
    b:SetScript("OnMouseUp",function() feedback:Press(false); Paint() end)
    b:SetScript("OnDisable",function() feedback:Reset(); Paint() end)
    b:SetScript("OnEnable",function() feedback:Reset(); Paint() end)
    b:SetScript("OnHide",function() b:Rest(); b:DismissTooltip() end)
    b:SetScript("OnClick",function(self)
        if self:IsEnabled() and opts.onClick then self:DismissTooltip(); opts.onClick(self) end
    end)
    b:HookScript("OnShow",Layout)
    canvas:HookScript("OnSizeChanged",Layout)
    ctx:Bind(b,function() Layout(); Paint() end)
    b:SetMarkerVisible(true)
    return b
end
