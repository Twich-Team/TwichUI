-- Shared interaction patterns for the development style context. All state belongs to the caller.
local R = TwichUI
local C, D = R.DesignComponents, R.DesignTheme
local G, S = D.Tokens.geometry, D.Tokens.spacing

local function Edge(ctx, parent, role, alpha)
    local parts = {}
    for i, p in ipairs({ {"TOPLEFT", "TOPRIGHT", true}, {"BOTTOMLEFT", "BOTTOMRIGHT", true}, {"TOPLEFT", "BOTTOMLEFT"}, {"TOPRIGHT", "BOTTOMRIGHT"} }) do
        local t = C.Fill(ctx, parent, role, alpha or 1, "OVERLAY")
        t:ClearAllPoints(); t:SetPoint(p[1]); t:SetPoint(p[2]); if p[3] then t:SetHeight(1) else t:SetWidth(1) end
        parts[i] = t
    end
    return function(on) for _, t in ipairs(parts) do t:SetShown(on) end end
end

local function Art(ctx, parent, icon, size, illustrated)
    local t = D.Asset(icon) and C.Art(ctx, parent, icon, "ARTWORK") or parent:CreateTexture(nil, "ARTWORK")
    if not D.Asset(icon) then t:SetTexture(icon) end
    t:SetSize(size, size)
    if not illustrated and type(icon) == "number" then t:SetTexCoord(.08, .92, .08, .92) end
    return t
end

local function Host(parent)
    while parent:GetParent() and parent:GetParent() ~= UIParent do parent = parent:GetParent() end
    return parent
end

-- Shared passive dismissal for ordinary popups. Unlike a modal this never
-- covers the display or consumes the click that dismisses the popup.
function C.BindFloatingDismissal(ctx,p,anchor,close)
    if p.designDismissalBound then return end
    p.designDismissalBound=true
    local function CurrentAnchor() return type(anchor)=="function" and anchor() or anchor end
    local function Close() if close then close() else p:Hide() end end
    local function Active(self)
        self:RegisterEvent("GLOBAL_MOUSE_DOWN");self:EnableKeyboard(true)
    end
    p:HookScript("OnEvent",function(_,event)
        if event=="GLOBAL_MOUSE_DOWN" and not C.MouseInFloating(ctx,p,CurrentAnchor()) then Close() end
    end)
    p:HookScript("OnShow",Active)
    p:HookScript("OnHide",function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN");self:EnableKeyboard(false) end)
    p:HookScript("OnKeyDown",function(self,key)
        if not C.IsTopFloating(ctx,p) then return end
        if not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(key~="ESCAPE") end
        if key=="ESCAPE" then Close() end
    end)
    if p:IsShown() then Active(p) end
end

local function Popup(ctx, anchor, width, interactive, shell)
    local p = C.Floating(ctx, Host(anchor), nil, shell); p:SetWidth(width); p:SetClampedToScreen(true)
    p:EnableMouse(interactive == true); p:Hide(); ctx.popups[#ctx.popups + 1] = p
    anchor:HookScript("OnHide", function() p:Hide() end)
    function p:Open()
        local placement = nil
        if not interactive and C.FloatingOwner(anchor) then
            local _,_,_,_,left,right = C.FloatingSpace(self,anchor,8)
            if right >= self:GetWidth() then placement="right" elseif left >= self:GetWidth() then placement="left" end
        end
        C.PlaceFloating(self, anchor, placement, interactive and 4 or 8)
        C.OpenFloating(ctx,self,anchor,interactive and "popup" or "tooltip"); ctx:Refresh(self)
    end
    function p:Close() self:Hide() end
    if interactive then
        C.BindFloatingDismissal(ctx,p,anchor,function() p:Close() end)
    end
    return p
end

-- Explanatory addon tooltip only. Game item links and native tooltips remain untouched.
function C.Tooltip(ctx, anchor, config)
    config = config or {}; local width = config.width or 248
    local p = Popup(ctx, anchor, width, false)
    anchor.designTooltip=p;p.designTooltipAnchor=anchor
    local left = config.icon and 56 or 12
    if config.icon then local icon = Art(ctx, p, config.icon, 34, config.illustrated); icon:SetPoint("TOPLEFT", 12, -12) end
    local lines = {}
    local function Line(role, value, color)
        if not value then return end
        local t = C.Text(ctx, p, role, "", type(color) == "string" and color or "bodyText")
        t:SetWidth(width - left - 12); t:SetWordWrap(true); t:SetJustifyV("TOP")
        if type(color) == "table" then ctx:Bind(p, function() t:SetTextColor(unpack(color)) end) end
        lines[#lines+1] = {text=t, value=value, role=role}
    end
    Line("controlLabel", config.title, config.color or "titleText")
    Line("tooltip", config.text, "bodyText"); Line("supporting", config.secondary, "supportText")
    p.textLines=lines
    local function Update()
        local scale=math.max(.01,p:GetEffectiveScale())
        local available=math.max(64,UIParent:GetWidth()*UIParent:GetEffectiveScale()/scale-16)
        width=math.min(config.width or 248,available);p:SetWidth(width)
        local y = 12
        for _, line in ipairs(lines) do
            local value = line.value; if type(value) == "function" then value = value(anchor) end
            local t = line.text
            t:SetHeight(0);t:SetWidth(math.max(24,width-left-12));t:SetWordWrap(true)
            if t.SetNonSpaceWrap then t:SetNonSpaceWrap(true) end
            if t.SetMaxLines then t:SetMaxLines(0) end
            t:SetText(value or ""); t:SetShown(value ~= nil and value ~= "")
            if t:IsShown() then
                t:ClearAllPoints(); t:SetPoint("TOPLEFT", left, -y)
                local h = math.max(D.Tokens.typography[line.role].lineHeight, t:GetStringHeight() or 0)
                t:SetHeight(h); y = y + h + 3
            end
        end
        p:SetHeight(math.max(config.icon and 58 or 42, y + 9)); return y > 12 or config.icon ~= nil
    end
    local open = p.Open
    function p:Open()
        -- ScrollFrame visibility alone includes rows outside its clipping rect.
        if C.InScrollViewport(anchor,false)==false or (config.canOpen and not config.canOpen(anchor)) or not Update() then
            self:Close(); return false
        end
        open(self); return self:IsShown()
    end
    function p:ReviewDetails() return {open=self:IsShown(), strata=self:GetFrameStrata(), level=self:GetFrameLevel(), anchorLevel=anchor:GetFrameLevel(), ownerLevel=self.designFloatingOwner and self.designFloatingOwner:GetFrameLevel() or 0,
        anchorVisible=C.InScrollViewport(anchor,false)~=false} end
    Update()
    anchor:HookScript("OnEnter", function() p:Open() end); anchor:HookScript("OnLeave", function() p:Close() end)
    return p
end

function C.Popover(ctx, anchor, config)
    config = config or {}; local width = config.width or 252
    local p = Popup(ctx, anchor, width, true); local accepted = false
    local title = C.Text(ctx, p, "controlLabel", config.title or "Confirm action")
    title:SetPoint("TOPLEFT", 12, -12); title:SetWidth(width - 24); title:SetWordWrap(true)
    local body = C.Text(ctx, p, "body", config.text or "", "supportText"); body:SetPoint("TOPLEFT", 12, -36); body:SetWidth(width - 24); body:SetWordWrap(true)
    local height = 86 + (config.text and math.max(0, body:GetStringHeight()) or 0); p:SetHeight(height)
    local w = (width - 32) / 2
    local cancel = C.Button(ctx, p, "Cancel", w, "secondary", function() p:Close() end); cancel:SetPoint("BOTTOMLEFT", 12, 12)
    local action = C.Button(ctx, p, config.actionLabel or "Confirm", w, config.destructive and "destructive" or "primary", function()
        accepted = true; p:Close(); if config.onAction then config.onAction() end
    end); action:SetPoint("BOTTOMRIGHT", -12, 12)
    p:HookScript("OnShow", function() accepted = false end)
    p:HookScript("OnHide", function() if not accepted and config.onCancel then config.onCancel() end end)
    function p:ReviewAction(ok) if ok then action:GetScript("OnClick")(action) else p:Close() end end
    function p:ReviewDetails() return { open = self:IsShown(), accepted = accepted, destructive = config.destructive == true } end
    return p
end

-- Structured readings share the floating surface and the same body layout in
-- passive tooltips and pinned popovers. Only the latter contain buttons.
function C.ReadoutPanel(ctx, anchor, config)
    local interactive = config.interactive == true
    local p = Popup(ctx, anchor, config.width, interactive, "instrument")
    local padding, gap = S.sm, S.xxs or 2
    local title = C.Text(ctx, p, "controlLabel", "", "titleText")
    title:SetJustifyV("TOP")
    local icon = p:CreateTexture(nil, "ARTWORK")
    local divider = C.Divider(ctx, p, "frameAccent", .62)
    local viewport, body
    if interactive then viewport, body = C.Scroll(ctx, p)
    else body = C.Frame(ctx, "Frame", p) end
    local rows = {}
    local ordered, focus, menuPattern, wrappedTitleHeight = {}, nil, false, nil
    local scrollbarWidth = viewport and viewport.ScrollBar:GetWidth() + G.scrollbarGap or 0
    local typeScale = D.Tokens.typography

    local function Text(parent, role, color, justify)
        local t = C.Text(ctx, parent, role, "", color)
        t:SetWordWrap(false)
        t:SetJustifyH(justify or "LEFT")
        return t
    end
    local function PlaceText(t, row, width, left, right)
        t:ClearAllPoints()
        t:SetPoint("LEFT", row, "LEFT", left, 0)
        t:SetWidth(math.max(1, width - left - right))
    end
    local function HeightFor(t, available, intrinsic)
        local wrap = intrinsic > available
        t:SetWordWrap(wrap)
        if wrap then
            if t.SetNonSpaceWrap then t:SetNonSpaceWrap(true) end
            if t.SetMaxLines then t:SetMaxLines(0) end
        end
        local height = math.ceil(t:GetStringHeight() or 0)
        if wrap then t:SetHeight(height) end
        return height, wrap
    end
    local function Row(kind, index)
        rows[kind] = rows[kind] or {}
        local row = rows[kind][index]
        if row then return row end
        row = C.Frame(ctx, "Frame", body)
        if kind == "action" then
            row.button = C.Button(ctx, row, "", 160, "instrumentMenu", function() row.run() end, G.compactControlHeight)
            row.button:SetAllPoints(row)
            row.mark = Text(row.button, "controlLabel", "accentText", "RIGHT")
            row.mark:SetPoint("RIGHT", -S.sm, 0)
            row.mark:SetText("›")
            row.label = row.button.text
            row.icon = row.button:CreateTexture(nil, "ARTWORK")
        elseif kind == "rule" then
            row.rule = C.Divider(ctx, row, "frameAccent", .41)
            row.rule:SetPoint("LEFT"); row.rule:SetPoint("RIGHT")
        else
            local role = kind == "primary" and "controlLabel" or kind == "section" and "controlLabel" or "tooltip"
            local ink = kind == "primary" and "titleText" or kind == "section" and "accentText" or "supportText"
            row.label = Text(row, role, ink)
            if kind == "primary" then
                row.unit = Text(row, "controlLabel", "accentText")
            else
                row.value = Text(row, "gameplayValue", "bodyText", "RIGHT")
                ctx:Bind(row, function() ctx:Font(row.value, "gameplayValue", row.tone or "bodyText") end)
            end
            row.icon = row:CreateTexture(nil, "ARTWORK")
            if kind == "condition" then
                row.track = C.InstrumentProgress(ctx, row, false, S.md)
                ctx:Bind(row, function() if row.track.TintFill then row.track:TintFill(ctx:Color(row.tone or "bodyText")) end end)
            end
        end
        if row.icon then row.icon:SetPoint("LEFT", kind == "action" and S.sm or 0, 0) end
        rows[kind][index] = row
        return row
    end

    local function Measure(model, width)
        local counts, y, readouts, actions = {}, 0, 0, 0
        wipe(ordered)
        local function Add(kind, entry, height)
            local index = (counts[kind] or 0) + 1
            counts[kind] = index
            local row = Row(kind, index)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
            row:SetSize(width, height)
            row:Show()
            y = y + height
            if kind == "rule" then return end
            local hasIcon = config.paintIcon(row.icon, entry.icon, kind == "action" and 18 or 16)
            local left = hasIcon and S.xl or 0
            row.label:SetWidth(0)
            row.label:SetHeight(0)
            row.label:SetWordWrap(false)
            row.label:SetText(entry.label or "")
            local function Extend(textHeight)
                local wanted = math.max(height, textHeight + 2 * gap)
                row:SetHeight(wanted)
                y = y + wanted - height
                return wanted
            end
            if kind == "primary" then
                if entry.coins ~= nil then row.label:SetText(C.CoinText(entry.coins, ctx:Get("typography.supporting.size"))) end
                local wrap = entry.wrap == true and entry.unit == nil
                row.label:SetWordWrap(wrap)
                row.label:SetHeight(0)
                if wrap then
                    row.label:ClearAllPoints()
                    row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -gap)
                    row.label:SetWidth(width)
                    if row.label.SetNonSpaceWrap then row.label:SetNonSpaceWrap(true) end
                    if row.label.SetMaxLines then row.label:SetMaxLines(0) end
                    local textHeight = math.ceil(row.label:GetStringHeight() or 0)
                    local wrappedHeight = math.max(height, textHeight + 2 * gap)
                    row.label:SetHeight(textHeight)
                    row:SetHeight(wrappedHeight)
                    row.wrappedHeight = textHeight
                    y = y + wrappedHeight - height
                else
                    PlaceText(row.label, row, width, 0, 0)
                    row.wrappedHeight = nil
                end
                row.unit:SetText(entry.unit or "")
                row.unit:SetShown(entry.unit ~= nil)
                row.unit:SetPoint("LEFT", row, "LEFT", C.TextWidth(row.label) + S.xs, 0)
                readouts = readouts + 1
            elseif kind == "action" then
                local inset = hasIcon and S.xxl or S.sm
                local intrinsic = C.TextWidth(row.label)
                row.mark:SetText(entry.state or "›")
                local right = entry.state and C.TextWidth(row.mark) + S.md or S.xl
                row.button:SetWidth(width)
                PlaceText(row.label, row.button, width, inset, right)
                row.button:SetHeight(Extend(HeightFor(row.label, width - inset - right, intrinsic)))
                row.run, row.actionID = entry.run, entry.id
                row.button:SetEnabled(not entry.disabled)
                row.button:SetSelected(entry.selected == true)
                row.mark:SetShown(not entry.disabled)
                ordered[#ordered + 1] = row
                actions = actions + 1
            else
                local value = entry.value or ""
                if entry.coins ~= nil then
                    local sign = entry.delta and (entry.coins > 0 and "+" or entry.coins < 0 and "−" or "") or ""
                    value = sign .. C.CoinText(math.abs(entry.coins), ctx:Get("typography.supporting.size"))
                end
                row.value:SetWidth(0)
                row.value:SetHeight(0)
                row.value:SetWordWrap(false)
                row.value:SetText(value)
                row.tone = entry.tone or "bodyText"
                ctx:Font(row.value, "gameplayValue", row.tone)
                local wantedLabel, wantedValue = C.TextWidth(row.label), C.TextWidth(row.value)
                local valueWidth = entry.value and math.min(math.max(width * .48, width - left - wantedLabel - 2 * gap),
                    wantedValue + gap, width - left - 2 * gap) or 0
                if kind == "condition" then
                    if not entry.compactProgress then
                        valueWidth = math.min(width * .42, wantedValue + gap)
                    end
                    local trackWidth = math.min(104, width * .34)
                    row.track:SetWidth(trackWidth)
                    row.track:ClearAllPoints(); row.track:SetPoint("RIGHT", -valueWidth - gap, 0)
                    row.track:Paint(entry.progress, nil, entry.material, { ctx:Color(row.tone) })
                    local reserved = valueWidth + trackWidth + 2 * gap
                    PlaceText(row.label, row, width, left, reserved)
                    PlaceText(row.value, row, width, width - valueWidth, 0)
                    local labelHeight = HeightFor(row.label, width - left - reserved, wantedLabel)
                    local valueHeight = HeightFor(row.value, valueWidth, wantedValue)
                    Extend(math.max(labelHeight, valueHeight))
                else
                    local reserved = valueWidth > 0 and valueWidth + gap or 0
                    PlaceText(row.label, row, width, left, reserved)
                    PlaceText(row.value, row, width, width - valueWidth, 0)
                    local labelHeight = HeightFor(row.label, width - left - reserved, wantedLabel)
                    local valueHeight = valueWidth > 0 and HeightFor(row.value, valueWidth, wantedValue) or 0
                    Extend(math.max(labelHeight, valueHeight))
                end
                row.value:SetShown(valueWidth > 0)
                readouts = readouts + 1
            end
        end
        if model.primary then
            Add("primary", { label = model.primary, unit = model.primaryUnit, coins = model.primaryCoins,
                wrap = model.wrapPrimary }, typeScale.controlLabel.lineHeight)
        end
        if model.summary then Add("caption", { label = model.summary }, typeScale.supporting.lineHeight) end
        local hasContent = y > 0
        for _, section in ipairs(model.sections or {}) do
            local header = true
            for _, entry in ipairs(section) do
                if interactive or not entry.run then
                    if header then
                        if hasContent then
                            if section.title or entry.run then Add("rule", {}, S.xs) else y = y + gap end
                        end
                        if section.title then Add("section", { label = section.title }, typeScale.controlLabel.lineHeight) end
                        header, hasContent = false, true
                    end
                    if entry.run then Add("action", entry, menuPattern and typeScale.controlLabel.lineHeight + gap or G.compactControlHeight - S.xs)
                    else Add(entry.progress and "condition" or "reading", entry, typeScale.tooltip.lineHeight + gap) end
                end
            end
        end
        for kind, pool in pairs(rows) do
            for index = (counts[kind] or 0) + 1, #pool do
                pool[index].run = nil
                pool[index]:Hide()
            end
        end
        p.readouts, p.actions = readouts, actions
        return y
    end

    function p:Render(model)
        local available, screenHeight, above, below = C.FloatingSpace(self, anchor, 4)
        menuPattern = model.pattern == "menu"
        local preferred = model.pattern == "compact" and math.min(config.width, 244) or config.width
        local width = math.min(preferred, available - 2 * padding)
        self:SetWidth(width)
        local hasIcon = config.paintIcon(icon, model.icon, 18)
        icon:SetPoint("TOPLEFT", padding, -padding)
        local titleLeft = padding + (hasIcon and S.xxl or 0)
        local titleWidth = width - titleLeft - padding
        title:SetPoint("TOPLEFT", titleLeft, -padding)
        title:SetWidth(titleWidth)
        title:SetHeight(0)
        title:SetText(model.title)
        local titleHeight, titleWrapped = HeightFor(title, titleWidth, C.TextWidth(title))
        wrappedTitleHeight = titleWrapped and titleHeight or nil
        local header = padding + math.max(typeScale.controlLabel.lineHeight, titleHeight) + gap
        divider:SetPoint("TOPLEFT", padding, -header)
        divider:SetPoint("TOPRIGHT", -padding, -header)
        local innerWidth = width - 2 * padding
        local contentHeight = Measure(model, innerWidth)
        local maxBodyHeight = math.max(G.controlHeight, math.min(screenHeight * (menuPattern and .56 or .48), math.max(above, below) - header - 2 * padding))
        local scrolling = viewport and contentHeight > maxBodyHeight
        if scrolling then contentHeight = Measure(model, innerWidth - scrollbarWidth) end
        local visibleHeight = scrolling and maxBodyHeight or contentHeight
        local region = viewport or body
        region:SetPoint("TOPLEFT", padding, -header - gap)
        region:SetSize(innerWidth - (scrolling and scrollbarWidth or 0), math.max(1, visibleHeight))
        body:SetHeight(math.max(1, contentHeight))
        self:SetHeight(header + gap + visibleHeight + padding)
    end

    local open = p.Open
    function p:Open(model)
        if not model or C.InScrollViewport(anchor, false) == false then self:Close(); return false end
        local wasShown = self:IsShown()
        if viewport and not wasShown then viewport:SetVerticalScroll(0); focus = nil end
        self:Render(model)
        if not wasShown then open(self) else C.PlaceFloating(self, anchor, nil, interactive and 4 or 8) end
        if viewport then viewport:RefreshLayout() end
        return self:IsShown()
    end
    if interactive then
        p:HookScript("OnKeyDown", function(self, key)
            if not menuPattern or not C.IsTopFloating(ctx, p) or #ordered == 0
                or (InCombatLockdown and InCombatLockdown()) then return end
            if key == "UP" or key == "DOWN" then
                self:SetPropagateKeyboardInput(false)
                local step = key == "UP" and -1 or 1
                for offset = 1, #ordered do
                    local at = ((focus or (step < 0 and 1 or 0)) + offset * step - 1) % #ordered + 1
                    if ordered[at].button:IsEnabled() then
                        if focus and ordered[focus] then ordered[focus].button:SetFocused(false) end
                        focus = at
                        ordered[at].button:SetFocused(true)
                        local row = ordered[at]
                        local top = body:GetTop() and row:GetTop() and body:GetTop() - row:GetTop()
                        if top then
                            local scroll = viewport:GetVerticalScroll()
                            local height = viewport:GetHeight()
                            local target = top < scroll and top or math.max(scroll, top + row:GetHeight() - height)
                            viewport:SetVerticalScroll(math.min(target, viewport:GetVerticalScrollRange()))
                        end
                        break
                    end
                end
            elseif (key == "ENTER" or key == "SPACE") and focus and ordered[focus] then
                self:SetPropagateKeyboardInput(false)
                ordered[focus].button:Click()
            end
        end)
        p:HookScript("OnHide", function()
            if focus and ordered[focus] then ordered[focus].button:SetFocused(false) end
        end)
    end
    function p:ReviewActionHover(id)
        local candidate
        for _, row in ipairs(rows.action or {}) do
            if row:IsVisible() and row.button:IsEnabled() then
                candidate = candidate or row
                if row.actionID == id then candidate = row; break end
            end
        end
        if not candidate then return end
        candidate.button:SetReadoutHover(true)
        if candidate.button:ReviewDetails().hover then return candidate.actionID end
    end
    function p:ReviewDetails()
        local titleClipped
        if wrappedTitleHeight then
            titleClipped = title:GetHeight() < wrappedTitleHeight
        else
            titleClipped = title:IsTruncated()
        end
        local clipped = titleClipped and 1 or 0
        for _, pool in pairs(rows) do
            for _, row in ipairs(pool) do
                local labelClipped
                if row.label then
                    if row.wrappedHeight then
                        labelClipped = row.wrappedHeight > row:GetHeight() or row.label:GetHeight() < row.wrappedHeight
                    else
                        labelClipped = row.label:IsTruncated()
                    end
                end
                if row:IsShown() and (labelClipped
                    or row.value and row.value:IsShown() and row.value:IsTruncated()
                    or row.unit and row.unit:IsShown() and C.TextWidth(row.label) + S.sm + C.TextWidth(row.unit) > row:GetWidth()) then
                    clipped = clipped + 1
                end
            end
        end
        local x, y, width, height = self:GetRect()
        local bounds
        if x and y and width and height then
            local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
            local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
            local left, bottom = UIParent:GetLeft() or 0, UIParent:GetBottom() or 0
            if sw > 0 and sh > 0 then
                bounds = ("%.5f,%.5f,%.5f,%.5f"):format((x * scale - left) / sw, (y * scale - bottom) / sh,
                    width * scale / sw, height * scale / sh)
            end
        end
        return { menuStrata = self:GetFrameStrata(), truncatedRows = clipped, bounds = bounds,
            readouts = self.readouts, actions = self.actions, shell = self.surfaceAsset, material = self.surfaceMaterial }
    end
    return p
end

local strataOrder={BACKGROUND=1,LOW=2,MEDIUM=3,HIGH=4,DIALOG=5,FULLSCREEN=6,FULLSCREEN_DIALOG=7,TOOLTIP=8}

-- Modal surfaces share the exact floating border and material. The blocker is
-- limited to the owning TwichUI window, so the world and unrelated windows stay visible.
function C.Modal(ctx, parent, width, height, config)
    config=config or {}
    local blocker=C.Frame(ctx,"Frame",parent); blocker:SetAllPoints(parent); blocker:EnableMouse(true)
    if blocker.EnableMouseWheel then blocker:EnableMouseWheel(true) end
    C.Fill(ctx,blocker,"inputBackground",.58)
    local p=C.Floating(ctx,parent); p:SetSize(width,height); p:SetPoint("CENTER",parent,"CENTER")
    p:SetClampedToScreen(true); p:EnableMouse(true)
    p.designFloatingKind="modal"; p.designFloatingOwner=C.FloatingOwner(parent)
    p.blocker=blocker; ctx.popups[#ctx.popups+1]=p
    local previous, external
    local function InOwner(frame)
        while frame do if frame==parent then return true end; frame=frame:GetParent() end
        return false
    end
    function p:SetExternalModal(active)
        external=active==true
        local strata=parent:GetFrameStrata()
        if not external and (strataOrder[strata] or 0)<strataOrder.DIALOG then strata="DIALOG" end
        blocker:SetFrameStrata(strata); blocker:SetFrameLevel(parent:GetFrameLevel()+48)
        p:SetFrameStrata(strata); p:SetFrameLevel(blocker:GetFrameLevel()+8)
        p:EnableKeyboard(p:IsShown() and not external)
    end
    function p:Open()
        if self:IsShown() then return end
        ctx:ClosePopovers(parent,self)
        self:Show(); ctx:Refresh(self)
    end
    function p:Dismiss()
        if not self:IsShown() then return end
        if config.onDismiss then config.onDismiss() end
        self:Hide()
    end
    function p:Close() self:Hide() end
    p:SetScript("OnKeyDown",function(self,key)
        if external or not C.IsTopFloating(ctx,self) then return end
        local escape=key=="ESCAPE"
        local enter=key=="ENTER" or key=="NUMPADENTER"
        local field=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        local blocked=escape or (enter and not (field and InOwner(field) and field~=previous))
        if not (InCombatLockdown and InCombatLockdown()) and self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(not blocked) end
        if escape then self:Dismiss() end
    end)
    p:HookScript("OnShow",function(self)
        previous=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        if previous and not InOwner(previous) then previous=nil end
        if previous and previous.ClearFocus then previous:ClearFocus() end
        local w,h=parent:GetWidth(),parent:GetHeight()
        self:SetSize(w>1 and math.min(width,math.max(1,w-24)) or width,h>1 and math.min(height,math.max(1,h-24)) or height)
        self:SetExternalModal(false); blocker:Show()
    end)
    p:HookScript("OnHide",function(self)
        blocker:Hide(); self:EnableKeyboard(false); external=false
        if previous and previous:IsVisible() and parent:IsVisible() and previous.SetFocus then previous:SetFocus() end
        previous=nil
    end)
    parent:HookScript("OnHide",function() p:Hide(); blocker:Hide() end)
    p:Hide(); blocker:Hide()
    function p:ReviewDetails() return {open=self:IsShown(),blocker=blocker:IsShown(),strata=self:GetFrameStrata(),level=self:GetFrameLevel(),blockerLevel=blocker:GetFrameLevel(),external=external==true} end
    return p
end

function C.ContextMenu(ctx, anchor, width, entries, config)
    config = config or {}; config.context, config.anchor, config.menuWidth = true, anchor, width
    local controller = C.Dropdown(ctx, anchor, width, entries, nil, nil, config)
    controller:Hide()
    return controller
end

function C.Chip(ctx, parent, width, label, config)
    config = config or {}; local kind = config.kind or "info"
    local hasBody = kind == "selectable" or config.onSelect ~= nil
    local height = 24
    local f = C.Frame(ctx, "Frame", parent); f:SetSize(width, height)
    local b = hasBody and C.Button(ctx, f, label, width, "nav", nil, height) or C.Frame(ctx, "Frame", f)
    local removeWidth = kind == "removable" and 24 or 0
    b:SetPoint("TOPLEFT"); b:SetPoint("BOTTOMRIGHT", -removeWidth, 0)
    local text = hasBody and b.text or C.Text(ctx, b, "body", label, config.color or "bodyText")
    local selected = config.selected == true
    f.text,f.button=text,b
    ctx:Bind(f,function() ctx:Font(text,"supporting",config.color or "bodyText") end)
    function f:SetLabel(value) label=value;text:SetText(value) end
    function f:SetAction(action) config.onSelect=action end
    if not hasBody and kind == "removable" then C.Slice(ctx, f, "Controls/button_neutral", height):Tint(.92) end
    text:ClearAllPoints(); text:SetPoint("LEFT", config.icon and 27 or 8, 0); text:SetPoint("RIGHT", -6, 0); text:SetWordWrap(false)
    if config.icon then local icon = Art(ctx, b, config.icon, 19, config.illustrated); icon:SetPoint("LEFT", 5, 0) end
    if hasBody then
        b:SetScript("OnClick", function()
            if not b:IsEnabled() then return end
            if kind == "selectable" then f:SetSelected(not selected) end
            if config.onSelect then config.onSelect(selected) end
        end)
        b:SetEnabled(not config.disabled)
    end
    local remove
    if removeWidth > 0 then
        remove = C.Button(ctx, f, "×", removeWidth, "nav", function() if config.onRemove then config.onRemove() end end, height)
        remove:SetPoint("RIGHT"); remove.text:ClearAllPoints(); remove.text:SetPoint("CENTER"); remove.text:SetJustifyH("CENTER"); remove:SetEnabled(not config.disabled)
        C.Tooltip(ctx, remove, { title = "Remove " .. label, width = 190 })
    end
    if not hasBody then b:EnableMouse(true) end
    local full = C.Tooltip(ctx, b, { title = label, width = 235 })
    b:HookScript("OnEnter", function() if not text:IsTruncated() then full:Close() end end)
    function f:SetSelected(on) selected = on == true; if hasBody then b:SetSelected(selected) end end
    function f:GetSelected() return selected end
    function f:ReviewSelect() if hasBody then b:GetScript("OnClick")(b) end end
    function f:ReviewRemove() if remove then remove:GetScript("OnClick")(remove) end end
    function f:ReviewDetails() return { label = label, selected = selected, kind = kind, disabled = config.disabled == true, removable = remove ~= nil } end
    f:SetSelected(selected)
    return f
end

local function EntryValue(entry) if entry.value ~= nil then return entry.value end; return entry.label end
local function Entries(entries)
    local list = {}; for i, item in ipairs(entries) do list[i] = type(item) == "table" and item or {label = tostring(item), value = item} end; return list
end

function C.ChipStrip(ctx, parent, width, entries, config)
    config = config or {}; entries = Entries(entries)
    local f = C.Frame(ctx, "Frame", parent); f:SetWidth(width)
    local chips, removed, selection = {}, {}, {}
    local function Layout()
        local x, y = 0, 0
        for i, chip in ipairs(chips) do
            if not removed[i] then
                local w = math.min(f:GetWidth(), entries[i].width or 120)
                if x > 0 and x + w > f:GetWidth() then x, y = 0, y + G.compactControlHeight + S.xs end
                chip:SetWidth(w); chip:ClearAllPoints(); chip:SetPoint("TOPLEFT", x, -y); chip:Show(); x = x + w + S.xs
            else chip:Hide() end
        end
        f:SetHeight(y + G.compactControlHeight)
    end
    for i, entry in ipairs(entries) do
        local value = EntryValue(entry); selection[value] = entry.selected == true
        local kind = entry.kind or config.kind or "selectable"
        chips[i] = C.Chip(ctx, f, entry.width or 120, entry.label, {
            icon=entry.icon, illustrated=entry.illustrated, kind=kind, selected=entry.selected, disabled=entry.disabled,
            onRemove=function() removed[i] = true; selection[value] = nil; Layout(); if config.onRemove then config.onRemove(value) end end,
            onSelect=kind == "selectable" and function(on)
                selection[value] = on
                if on and not config.multi then for j, other in ipairs(chips) do if i ~= j then other:SetSelected(false); selection[EntryValue(entries[j])] = false end end end
                if config.onSelect then config.onSelect(value, on) end
            end or nil,
        })
    end
    f.chips = chips
    function f:Clear() for i, chip in ipairs(chips) do if not removed[i] then chip:SetSelected(false); selection[EntryValue(entries[i])] = false end end; if config.onClear then config.onClear() end end
    function f:ReviewDetails() local n=0; for _, selected in pairs(selection) do if selected then n=n+1 end end; return { selected = n, count = #chips } end
    f:HookScript("OnSizeChanged", Layout); Layout(); return f
end

-- One choice-button renderer for Studio strips and existing production tabs.
function C.BindChoiceButton(ctx,b,label,options)
    if b.designChoice then if options and options.tabs~=nil then b.designChoice:SetTabMode(options.tabs) end;return b.designChoice end
    options=options or {};local h=b:GetHeight()>0 and b:GetHeight() or G.controlHeight
    label=label or C.Text(ctx,b,"controlLabel","")
    b.label,b.text=label,label
    b.selection=C.Slice(ctx,b,"Controls/nav_selected",h-2);b.selection:Tint(.85)
    b.marker=C.Fill(ctx,b,"accentText",.78,"OVERLAY");b.marker:ClearAllPoints();b.marker:SetPoint("BOTTOMLEFT",6,2);b.marker:SetPoint("BOTTOMRIGHT",-6,2);b.marker:SetHeight(options.tabs==false and 1 or 2)
    b.focus=C.Fill(ctx,b,"focus",1,"OVERLAY");b.focus:ClearAllPoints();b.focus:SetPoint("RIGHT",-2,0);b.focus:SetSize(2,math.max(4,h-10));b.focus:Hide()
    local hover=C.Fill(ctx,b,"hoverBackground",.75);hover:SetAlpha(0)
    local pressed=C.Fill(ctx,b,"inputBackground",.42,"ARTWORK");pressed:Hide()
    local selected,focused=false,false
    -- a window with quiet tabs draws them as words over a brass underline; only segmented controls keep a fill
    local plain=ctx.quietTabs and options.tabs~=false
    local fade=ctx:Fader(b,function(v) hover:SetAlpha(plain and v*.3 or v) end,0)
    local skin=options.surface or {}
    local function Paint()
        b.selection:SetShown(selected and not plain);b.marker:SetShown(selected);b.focus:SetShown(focused and b:IsEnabled())
        label:SetTextColor(ctx:Color(not b:IsEnabled() and "disabledForeground" or plain and selected and "accentText" or "bodyText"))
    end
    function skin:SetTabMode(tabs) b.marker:SetHeight(tabs and 2 or 1) end
    function skin:SetSelected(on) selected=on==true;b.choiceSelected=selected;b.twichSelected=selected;Paint() end
    function skin:SetFocused(on) focused=on==true;Paint() end
    function skin:RefreshFeedback() Paint() end
    if not skin.SetArt then function skin:SetArt() end end
    if not skin.SetHeight then function skin:SetHeight() end end
    b:HookScript("OnEnter",function() if b:IsEnabled() and not selected then ctx:Motion(fade,1,"hover") end end)
    b:HookScript("OnLeave",function() ctx:Motion(fade,0,"hover");pressed:Hide() end)
    b:HookScript("OnMouseDown",function() if b:IsEnabled() then pressed:Show() end end)
    b:HookScript("OnMouseUp",function() pressed:Hide() end)
    b:HookScript("OnHide",function() fade:Set(0);pressed:Hide();focused=false;Paint() end)
    b:HookScript("OnDisable",function() fade:Set(0);pressed:Hide();focused=false;Paint() end)
    b:HookScript("OnEnable",Paint)
    b:HookScript("OnSizeChanged",function() b.selection:SetHeight(math.max(1,b:GetHeight()-2));b.focus:SetHeight(math.max(4,b:GetHeight()-10)) end)
    ctx:Bind(b,function() ctx:Font(label,"controlLabel");Paint() end)
    b.designChoice=skin;skin:SetSelected(false)
    return skin
end
function C.Tab(ctx,parent,label,width,click,height)
    local b=C.Frame(ctx,"Button",parent);b:SetSize(width,height or G.controlHeight)
    local text=C.Text(ctx,b,"controlLabel",label);text:SetPoint("LEFT",6,0);text:SetPoint("RIGHT",-6,0);text:SetJustifyH("CENTER");text:SetWordWrap(false)
    local skin=C.Slice(ctx,b,"Controls/button_neutral",b:GetHeight());skin:Tint(.92)
    if ctx.quietTabs then skin:SetShown(false) end
    C.BindChoiceButton(ctx,b,text,{surface=skin,tabs=true})
    b.quietForgedButton=skin
    function b:SetText(value) text:SetText(value) end
    function b:GetText() return text:GetText() end
    b.SetLabel=b.SetText
    function b:SetSelected(on) skin:SetSelected(on) end
    function b:SetOn(on) self:SetSelected(on) end
    function b:PreferredWidth(minimum) return math.max(minimum or 0,C.TextWidth(text)+28) end
    b:SetScript("OnClick",function(self) if self:IsEnabled() and click then if R.UIFeedback then R.UIFeedback.Play("select") end;click(self) end end)
    return b
end
local function ChoiceStrip(ctx, parent, width, entries, value, changed, config, tabs)
    config = config or {}; entries = Entries(entries)
    local height = config.height or G.controlHeight
    local f = C.Frame(ctx, "Frame", parent); f:SetSize(width, height)
    local selected, buttons, focusIndex = {}, {}, nil
    for _, v in ipairs(config.multi and type(value) == "table" and value or {value}) do selected[v] = true end
    local function Value()
        local values = {}; for _, entry in ipairs(entries) do local v = EntryValue(entry); if selected[v] then values[#values + 1] = v end end
        if config.multi then return values end
        return values[1]
    end
    local function Paint()
        for i, b in ipairs(buttons) do
            local yes = selected[EntryValue(entries[i])] == true
            b.designChoice:SetSelected(yes)
            b.designChoice:SetFocused(focusIndex==i)
            if b.icon then b.icon:SetAlpha(b:IsEnabled() and 1 or .45) end
            b.label:SetTextColor(ctx:Color(not b:IsEnabled() and "disabledForeground" or tabs and ctx.quietTabs and yes and "accentText" or "bodyText"))
        end
    end
    local function Focus(index)
        focusIndex=index
        f:EnableKeyboard(index~=nil)
        if index then f:RegisterEvent("GLOBAL_MOUSE_DOWN") else f:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
        Paint()
    end
    local function Choose(i)
        local b,entry=buttons[i],entries[i]
        if not b or not b:IsEnabled() then return end
        if R.UIFeedback then R.UIFeedback.Play("select") end
        local v=EntryValue(entry); local was=selected[v]==true
        if not config.multi then selected={} end
        selected[v]=not config.multi or not was; Paint(); if changed then changed(Value()) end
    end
    for i, entry in ipairs(entries) do
        local b = C.Frame(ctx, "Button", f); b:SetHeight(height); b:SetEnabled(not entry.disabled)
        b.label=C.Text(ctx,b,"controlLabel",entry.label);b.label:SetPoint("LEFT",entry.icon and 30 or 6,0);b.label:SetPoint("RIGHT",-6,0);b.label:SetJustifyH("CENTER");b.label:SetJustifyV("MIDDLE");b.label:SetWordWrap(false)
        C.BindChoiceButton(ctx,b,b.label,{tabs=tabs})
        if entry.icon then b.icon=Art(ctx, b, entry.icon, 22, entry.illustrated); b.icon:SetPoint("LEFT", 6, 0) end
        b:SetScript("OnClick", function()
            if not b:IsEnabled() then return end
            Focus(i); Choose(i)
        end)
        C.Tooltip(ctx, b, {title = entry.label, text = entry.tooltip, width = 200})
        buttons[i] = b
    end
    local surface = C.Slice(ctx, f, "Controls/button_neutral", height); surface:Tint(.92)
    local quiet = tabs and ctx.quietTabs
    if quiet then
        local rule = C.Fill(ctx, f, "separator", .8, "BORDER"); rule:ClearAllPoints()
        rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT"); rule:SetHeight(1)
    end
    local function Layout()
        local w = f:GetWidth() / math.max(1, #buttons)
        local minimum = config.minSegmentWidth or 0
        for i, b in ipairs(buttons) do
            minimum = math.max(minimum, C.TextWidth(b.label) + (entries[i].icon and 36 or 12))
        end
        local rows = math.max(1, math.ceil(#buttons / math.max(1, math.floor(f:GetWidth() / math.max(1, minimum)))))
        local columns = math.max(1, math.ceil(#buttons / rows)); w = f:GetWidth() / columns
        for i, b in ipairs(buttons) do b:ClearAllPoints(); b:SetPoint("TOPLEFT", ((i - 1) % columns) * w, -math.floor((i - 1) / columns) * height); b:SetWidth(w) end
        if f:GetHeight() ~= rows * height then f:SetHeight(rows * height) end
        surface:SetShown(rows == 1 and not quiet)
    end
    function f:SetValue(v) selected = {}; for _, x in ipairs(config.multi and type(v) == "table" and v or {v}) do selected[x] = true end; Paint() end
    function f:GetValue() return Value() end
    function f:ReviewChoose(i) if buttons[i] then buttons[i]:GetScript("OnClick")(buttons[i]) end end
    function f:ReviewDetails() local v = Value(); return { selected = type(v) == "table" and table.concat(v, ",") or tostring(v or ""), count = #buttons, multi = config.multi == true, focusIndex=focusIndex or 0 } end
    f:SetScript("OnEvent",function() if focusIndex and not f:IsMouseOver() then Focus(nil) end end)
    f:SetScript("OnKeyDown",function(self,key)
        local handled=focusIndex and (key=="ESCAPE" or key=="LEFT" or key=="RIGHT" or key=="UP" or key=="DOWN" or key=="ENTER" or key=="SPACE")
        if not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(not handled) end
        if not handled then return end
        if key=="ESCAPE" then Focus(nil)
        elseif key=="ENTER" or key=="SPACE" then Choose(focusIndex)
        else
            local delta=(key=="LEFT" or key=="UP") and -1 or 1
            local nextIndex=focusIndex+delta
            while buttons[nextIndex] and not buttons[nextIndex]:IsEnabled() do nextIndex=nextIndex+delta end
            if buttons[nextIndex] then Focus(nextIndex) end
        end
    end)
    f:HookScript("OnHide",function() Focus(nil) end)
    f.buttons = buttons; f:HookScript("OnSizeChanged", Layout); ctx:Bind(f, function() Paint(); Layout() end); Layout(); return f
end

function C.Tabs(ctx, parent, width, entries, value, changed, config) return ChoiceStrip(ctx, parent, width, entries, value, changed, config, true) end
function C.Segmented(ctx, parent, width, entries, value, changed, config) return ChoiceStrip(ctx, parent, width, entries, value, changed, config, false) end

function C.ChoiceTile(ctx, parent, width, height, entry, changed)
    local b = C.Frame(ctx, "Button", parent); b:SetSize(width,height); C.Material(ctx,b,"charcoal_panel","panel")
    local normal = Edge(ctx,b,"separator",1); normal(true)
    local hover = C.Fill(ctx,b,"hoverBackground",.62,"BORDER"); hover:Hide()
    local wash = C.Fill(ctx,b,"selectionBackground",.85,"BORDER"); wash:Hide()
    local icon = Art(ctx, b, entry.icon or "Controls/checkmark", math.min(width - 16, height - (entry.label and 32 or 16)), entry.illustrated)
    if entry.aspect then   -- wider art keeps its own shape: the square above is what a square picture gets
        local tall = math.min(height - (entry.label and 32 or 16), (width - 12) / entry.aspect)
        icon:SetSize(tall * entry.aspect, tall)
    end
    icon:SetPoint("CENTER", 0, entry.label and 9 or 0)
    local label = C.Text(ctx, b, "supporting", entry.label or ""); label:SetPoint("BOTTOMLEFT", 4, 6); label:SetPoint("BOTTOMRIGHT", -4, 6); label:SetJustifyH("CENTER"); label:SetWordWrap(false)
    local marker = C.Art(ctx, b, "Controls/checkmark", "OVERLAY", 3); marker:SetPoint("TOPRIGHT", -5, -5); marker:SetSize(16, 16)
    local edge = Edge(ctx, b, "frameAccent", .8); local selected = entry.selected == true
    function b:SetSelected(on) selected = on == true; edge(selected); marker:SetShown(selected); wash:SetShown(selected); hover:Hide() end
    function b:GetSelected() return selected end
    b:SetScript("OnClick", function() if b:IsEnabled() then b:SetSelected(not selected); if changed then changed(selected, EntryValue(entry)) end end end)
    b:SetScript("OnEnter",function() hover:SetShown(b:IsEnabled() and not selected) end)
    b:SetScript("OnLeave",function() hover:Hide(); icon:SetAlpha(b:IsEnabled() and 1 or .48) end)
    b:SetScript("OnMouseDown",function() if b:IsEnabled() then icon:SetAlpha(.65) end end)
    b:SetScript("OnMouseUp",function() icon:SetAlpha(b:IsEnabled() and 1 or .48) end)
    b:SetScript("OnDisable",function() hover:Hide(); icon:SetAlpha(.48); label:SetTextColor(ctx:Color("disabledForeground")) end)
    b:SetScript("OnEnable",function() icon:SetAlpha(1); label:SetTextColor(ctx:Color("bodyText")) end)
    function b:ReviewDetails() return { selected = selected, label = entry.label, icon = tostring(entry.icon), illustrated = entry.illustrated == true } end
    b:SetEnabled(not entry.disabled); b:SetSelected(selected); return b
end

-- Value editors commit on Enter or focus loss, return to the committed value on Escape,
-- and keep all intermediate, invalid text visible until editing actually ends.
local function NumberField(ctx, parent, width, lo, hi, value, commit, preview, cancel, unit)
    local function Read(text)
        if unit and unit ~= "" and text:sub(-#unit) == unit then text = text:sub(1, -#unit - 1) end
        local n = tonumber(text); if n and n >= lo and n <= hi then return n end
    end
    local function Format(n) return ("%g"):format(n) .. (unit and unit~="%" and " "..unit or unit or "") end
    local editing = false
    local field = C.Input(ctx, parent, width, Format(value), function(text, valid, user)
        if user and valid and preview then preview(Read(text)) end
    end, function(text) return Read(text) ~= nil end)
    field:SetJustifyH("CENTER")
    function field:SetNumber(n, force)
        if force or not editing then
            self:SetText(Format(n))
            if self.SetCursorPosition then self:SetCursorPosition(0) end
        end
    end
    local function Finish()
        if not editing then return end; editing = false
        local n = field:IsVisible() and Read(field:GetText()); if n then field:SetText(Format(commit(n))) else field:SetText(Format(cancel())) end
    end
    field:HookScript("OnEditFocusGained", function() editing = true end)
    field:HookScript("OnEditFocusLost", Finish)
    field:SetScript("OnEnterPressed", function() Finish(); field:ClearFocus() end)
    field:SetScript("OnEscapePressed", function() editing = false; field:SetText(Format(cancel())); field:ClearFocus() end)
    return field
end

local function Snap(lo, hi, step, n)
    return math.max(lo, math.min(hi, lo + math.floor((n - lo) / step + .5) * step))
end

function C.NumericSlider(ctx, parent, width, lo, hi, step, value, commit, preview, unit)
    local f = C.Frame(ctx, "Frame", parent); f:SetSize(width, G.controlHeight)
    local field, slider, syncing, dragging = nil, nil, false, false
    local now, committed = Snap(lo, hi, step, value), Snap(lo, hi, step, value)
    local function Set(n, notify)
        n = Snap(lo, hi, step, n); local changed = n ~= now; now = n
        syncing = true; if slider then slider:SetValue(n) end; if field then field:SetNumber(n) end; syncing = false
        if changed and notify and preview then preview(n) end
        return n
    end
    local function Commit(n)
        n = Set(n, true)
        if n ~= committed then committed = n; if commit then commit(n) end end
        return n
    end
    local function Cancel() return Set(committed, true) end
    local fieldWidth=math.max(96, 34+math.max(#tostring(lo),#tostring(hi))*9+(unit and #unit*9+6 or 0))
    slider = C.Slider(ctx, f, math.max(30, width - fieldWidth - 8), lo, hi, step, now, function(n)
        if syncing then return end
        if dragging then Set(n, true) else Commit(n) end
    end)
    slider:SetPoint("LEFT", 0, 0)
    slider:HookScript("OnMouseDown", function() dragging = true end)
    slider:HookScript("OnMouseUp", function() if dragging then dragging = false; Commit(now) end end)
    slider:HookScript("OnHide", function() if dragging then dragging = false; Cancel() end end)
    field = NumberField(ctx, f, fieldWidth, lo, hi, now, Commit, function(n) Set(n, true) end, Cancel, unit)
    field:SetPoint("RIGHT"); f:HookScript("OnSizeChanged", function() slider:SetWidth(math.max(30, f:GetWidth() - fieldWidth - 8)) end)
    field:HookScript("OnEditFocusGained", function() slider:SetThumbFocused(true) end)
    field:HookScript("OnEditFocusLost", function() slider:SetThumbFocused(false) end)
    function f:ResetThumbFeedback()
        if dragging then dragging = false; Cancel() end
        slider:ResetThumbFeedback()
    end
    function f:SetValue(n, notify) if notify then return Commit(n) end; committed = Set(n, false); return committed end
    function f:GetValue() return now end
    function f:ReviewPreview(n) Set(n, true) end
    function f:ReviewAccept(n) Commit(n or now) end
    function f:ReviewCancel() Cancel() end
    function f:ReviewDetails() return { value = now, committed = committed, minimum = lo, maximum = hi, unit = unit or "", dragging = dragging, fieldText=field:GetText(), fieldWidth=field:GetWidth(), thumbState=slider:ReviewDetails().thumbState } end
    function f:SetEnabled(enabled)
        slider:SetEnabled(enabled)
        if field.SetEnabled then field:SetEnabled(enabled) elseif enabled and field.Enable then field:Enable() elseif not enabled and field.Disable then field:Disable() end
        if not enabled then field:ClearFocus() end
        self:SetAlpha(enabled and 1 or .55)
    end
    f.slider, f.field = slider, field; return f
end

function C.Stepper(ctx, parent, width, lo, hi, step, value, changed)
    local f = C.Frame(ctx, "Frame", parent); f:SetSize(width, G.controlHeight)
    local now = Snap(lo, hi, step, value)
    local field, minus, plus
    local enabled=true
    local function Set(n, notify)
        n = Snap(lo, hi, step, n); local different = n ~= now; now = n
        if field then field:SetNumber(n) end; if minus then minus:SetEnabled(enabled and n > lo) end; if plus then plus:SetEnabled(enabled and n < hi) end
        if notify and different and changed then changed(n) end; return n
    end
    minus = C.Button(ctx, f, "-", 32, "secondary", function() Set(now - step, true) end); minus:SetPoint("LEFT")
    plus = C.Button(ctx, f, "+", 32, "secondary", function() Set(now + step, true) end); plus:SetPoint("RIGHT")
    field = NumberField(ctx, f, math.max(36, width - 64), lo, hi, now, function(n) return Set(n, true) end, nil, function() return now end)
    field:SetPoint("LEFT", 32, 0); field:SetPoint("RIGHT", -32, 0)
    -- A narrow stepper has no room for the usual text margins: the number would scroll out of sight.
    if width - 64 < 56 then field:SetTextInsets(3, 3, 0, 0) end
    function f:SetValue(n, notify) return Set(n, notify) end
    function f:GetValue() return now end
    function f:ReviewDetails() return { value=now, minimum=lo, maximum=hi, canDecrease=minus:IsEnabled(), canIncrease=plus:IsEnabled() } end
    function f:SetEnabled(on)
        enabled=on==true
        if field.SetEnabled then field:SetEnabled(enabled) elseif enabled and field.Enable then field:Enable() elseif not enabled and field.Disable then field:Disable() end
        if not enabled then field:ClearFocus() end
        self:SetAlpha(enabled and 1 or .55); Set(now,false)
    end
    f.field = field; Set(now, false); return f
end

function C.RangeSlider(ctx, parent, width, lo, hi, step, startValue, endValue, commit, preview)
    local f = C.Frame(ctx, "Frame", parent); f:SetSize(width, G.controlHeight)
    local lower = Snap(lo, hi, step, math.min(startValue, endValue)); local upper = Snap(lo, hi, step, math.max(startValue, endValue))
    local savedLower, savedUpper = lower, upper
    local track = C.Frame(ctx, "Frame", f); track:SetHeight(24); track:SetPoint("LEFT"); track:SetPoint("RIGHT", -128, 0)
    local recessed = C.Art(ctx, track, "Controls/slider_track", "BACKGROUND"); recessed:SetPoint("LEFT"); recessed:SetPoint("RIGHT"); recessed:SetHeight(16)
    local fill = C.Art(ctx, track, "Gameplay/status_fill_neutral", "ARTWORK"); fill:SetHeight(5); fill:SetVertexColor(ctx:Color("agedBrass"))
    local handles, fields, feedback = {}, {}, {}; local dragging, focused
    local function Fraction(n) return (n - lo) / math.max(.001, hi - lo) end
    local function Paint()
        local length = math.max(0, track:GetWidth() - 22)
        local a, b = Fraction(lower) * length, Fraction(upper) * length
        for i, h in ipairs(handles) do h:ClearAllPoints(); h:SetPoint("LEFT", track, "LEFT", i == 1 and a or b, 0) end
        -- Split overlapping hit areas at their midpoint so both remain accessible.
        if handles[1] and handles[2] and handles[1].SetHitRectInsets then
            local overlap = math.max(0, 22 - (b - a)) / 2
            handles[1]:SetHitRectInsets(0, overlap, 0, 0)
            handles[2]:SetHitRectInsets(overlap, 0, 0, 0)
        end
        fill:ClearAllPoints(); fill:SetPoint("LEFT", track, "LEFT", a + 11, 0); fill:SetWidth(math.max(1, b - a)); fill:SetShown(b > a)
        if fields[1] then fields[1]:SetNumber(lower); fields[2]:SetNumber(upper) end
    end
    local function Set(a, b, notify)
        a, b = Snap(lo, hi, step, a), Snap(lo, hi, step, b)
        a = math.min(a, b); local different = a ~= lower or b ~= upper; lower, upper = a, b
        Paint(); if notify and different and preview then preview(lower, upper) end
    end
    local function Commit()
        if savedLower ~= lower or savedUpper ~= upper then savedLower, savedUpper = lower, upper; if commit then commit(lower, upper) end end
    end
    local function Change(i, n) if i == 1 then Set(math.min(n, upper), upper, true) else Set(lower, math.max(n, lower), true) end end
    local function Cancel() Set(savedLower, savedUpper, true) end
    local function Focus(index, listen)
        focused = index
        track:EnableKeyboard(index ~= nil and listen == true)
        if index and listen then track:RegisterEvent("GLOBAL_MOUSE_DOWN") else track:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
        for i, state in ipairs(feedback) do
            state:Focus(index == i)
            handles[i]:SetFrameLevel(track:GetFrameLevel() + (index == i and 3 or i))
        end
    end
    local function Stop(ok)
        track:SetScript("OnUpdate", nil)
        if dragging then feedback[dragging]:Press(false) end
        dragging = nil
        if ok then Commit() else Cancel() end
    end
    local function Follow()
        local x = GetCursorPosition(); local left = track:GetLeft()
        if not left then return end
        local fraction = (x / track:GetEffectiveScale() - left - 11) / math.max(1, track:GetWidth() - 22)
        Change(dragging, lo + fraction * (hi - lo))
    end
    for i = 1, 2 do
        local handle = C.Frame(ctx, "Button", track); handle:SetSize(22, 24); handle:EnableMouseWheel(true)
        local art = C.Art(ctx, handle, "Controls/slider_thumb", "OVERLAY"); art:SetSize(22, 22); art:SetPoint("CENTER")
        local state = C.SliderThumbFeedback(ctx, handle, art)
        feedback[i], handles[i] = state, handle
        handle:SetScript("OnEnter", function() state:Hover(true) end)
        handle:SetScript("OnLeave", function() state:Hover(false) end)
        handle:SetScript("OnMouseDown", function(_, button, reviewOnly)
            if button == "LeftButton" then
                Focus(i, not reviewOnly); state:Press(true)
                if reviewOnly then return end
                dragging = i
                track:SetScript("OnUpdate", function() if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then Stop(false) else Follow() end end)
                Follow()
            end
        end)
        handle:SetScript("OnMouseUp", function() state:Press(false); if dragging == i then Follow(); Stop(true) end end)
        handle:SetScript("OnMouseWheel", function(_, delta) Change(i, (i == 1 and lower or upper) + delta * step); Commit() end)
    end
    for i=1,2 do
        fields[i] = NumberField(ctx, f, 59, lo, hi, i == 1 and lower or upper,
            function(n) Change(i, n); Commit(); return i == 1 and lower or upper end,
            function(n) Change(i, n) end, function() Cancel(); return i == 1 and lower or upper end)
        fields[i]:SetPoint("RIGHT", i == 1 and -63 or 0, 0)
        fields[i]:HookScript("OnEditFocusGained", function() Focus(i, false) end)
        fields[i]:HookScript("OnEditFocusLost", function() if focused == i then Focus(nil) end end)
        fields[i]:SetScript("OnArrowPressed", function(self, key) if key == "UP" or key == "DOWN" then Change(i, (i == 1 and lower or upper) + (key == "UP" and step or -step)); Commit(); self:SetNumber(i == 1 and lower or upper, true) end end)
    end
    function f:SetValues(a,b,notify) Set(a,b,notify); if notify then Commit() else savedLower,savedUpper=lower,upper end end
    function f:GetValues() return lower, upper end
    function f:ReviewPreview(a,b) Set(a,b,true) end
    function f:ReviewAccept() Commit() end
    function f:ReviewCancel() Cancel() end
    function f:ResetThumbFeedback()
        if dragging then Stop(false) end
        Focus(nil); for _, state in ipairs(feedback) do state:Reset() end
    end
    function f:ReviewThumbState(index, state)
        self:ResetThumbFeedback()
        local handle = handles[index]
        if state == "hover" or state == "pressed" then handle:GetScript("OnEnter")(handle) end
        if state == "pressed" then handle:GetScript("OnMouseDown")(handle, "LeftButton", true)
        elseif state == "focused" then Focus(index, false) end
    end
    function f:ReviewDetails() return { startValue = lower, endValue = upper, committedStart = savedLower, committedEnd = savedUpper, minimum = lo, maximum = hi, dragging = dragging or 0,
        lowerState = feedback[1]:State(), upperState = feedback[2]:State(), focusedHandle = focused or 0 } end
    track:SetScript("OnEvent", function() if not track:IsMouseOver() and not dragging then Focus(nil) end end)
    track:SetScript("OnKeyDown", function(self,key)
        local handled=focused and (key=="ESCAPE" or key=="TAB" or key=="LEFT" or key=="RIGHT" or key=="UP" or key=="DOWN")
        if not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(not handled) end
        if not handled then return end
        if key=="ESCAPE" then if dragging then Stop(false) end; Focus(nil)
        elseif not dragging then
            if key=="TAB" then Focus(3-focused, true)
            else Change(focused, (focused==1 and lower or upper) + ((key=="LEFT" or key=="DOWN") and -step or step)); Commit() end
        end
    end)
    track:HookScript("OnSizeChanged", Paint); f:HookScript("OnHide", function() f:ResetThumbFeedback() end); Paint(); return f
end

function C.Disclosure(ctx, parent, width, label, expanded, changed)
    local b = C.Button(ctx, parent, label, width, "secondary", nil, G.compactControlHeight)
    b.text:SetJustifyH("LEFT"); b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 28, 0); b.text:SetPoint("RIGHT", -8, 0)
    local arrow = C.Art(ctx, b, "Controls/dropdown_chevron", "OVERLAY"); arrow:SetSize(14, 10); arrow:SetPoint("LEFT", 8, 0)
    local open = expanded == true
    function b:SetExpanded(on, notify) open = on == true; arrow:SetRotation(open and 0 or math.pi / 2); if notify and changed then changed(open) end end
    function b:GetExpanded() return open end
    b:SetScript("OnClick", function() if b:IsEnabled() then b:SetExpanded(not open, true) end end)
    function b:ReviewDetails() return { expanded = open, label = label } end
    b:SetExpanded(open); return b
end

local function Dots(ctx, parent, columns, rows, role, spacing)
    for y = 1, rows do for x = 1, columns do
        local dot = C.Fill(ctx, parent, role or "accentText", .85, "ARTWORK"); dot:ClearAllPoints(); dot:SetSize(2.5, 2.5)
        dot:SetPoint("CENTER", (x - (columns + 1) / 2) * spacing, ((rows + 1) / 2 - y) * spacing)
    end end
end

function C.IconButton(ctx, parent, size, icon, tooltip, click)
    local b = C.Button(ctx, parent, "", size, "secondary", click, size)
    local t
    if icon == "overflow" then Dots(ctx, b, 1, 3, "accentText", 5)
    elseif icon == "add" or icon == "help" or icon == "remove" then
        t = C.Text(ctx, b, "sectionTitle", icon == "add" and "+" or (icon == "help" and "?" or "x"), "accentText"); t:SetPoint("CENTER")
    elseif icon == "search" then
        t = b:CreateTexture(nil, "ARTWORK"); t:SetAtlas("common-search-magnifyingglass"); t:SetSize(size - 14, size - 14); t:SetPoint("CENTER"); t:SetVertexColor(ctx:Color("accentText"))
    else
        local path = icon == "reset" and [[Interface\Buttons\UI-RefreshButton]] or (icon == "lock" and [[Interface\Buttons\LockButton-Locked-Up]] or icon)
        t = Art(ctx,b,path,math.max(12,size-12),true); t:SetPoint("CENTER")
    end
    if tooltip then C.Tooltip(ctx, b, {title=tooltip,width=200}) end
    return b
end

-- Compact, borderless action for adding a node to a collection or rule tree.
-- bordered: a full-width button that reads as one, for adding to a list the player is looking at
function C.InsertionButton(ctx, parent, width, label, click, bordered)
    local b = C.Frame(ctx, "Button", parent)
    b:SetSize(width, G.compactControlHeight)
    if bordered then
        C.Nine(ctx, b, "Controls/button_neutral", 8)
    end
    local hover = C.Fill(ctx, b, "hoverBackground", .55, bordered and "ARTWORK" or nil)
    hover:Hide()
    local plus = C.Text(ctx, b, "controlLabel", "+", "accentText")
    plus:SetPoint("LEFT", 8, 0)
    local text = C.Text(ctx, b, "controlLabel", label, "accentText")
    text:SetPoint("LEFT", 26, 0); text:SetPoint("RIGHT", -6, 0)
    text:SetWordWrap(false)
    function b:SetLabel(value) text:SetText(value) end
    function b:PreferredWidth() return C.TextWidth(text) + 38 end
    b:SetScript("OnEnter", function() if b:IsEnabled() then hover:Show() end end)
    b:SetScript("OnLeave", function() hover:Hide() end)
    b:SetScript("OnHide", function() hover:Hide() end)
    b:SetScript("OnClick", function(self)
        if self:IsEnabled() and click then
            if R.UIFeedback then R.UIFeedback.Play("select") end
            click(self)
        end
    end)
    return b
end

function C.DragHandle(ctx, parent, size)
    local b = C.Frame(ctx, "Button", parent); b:SetSize(size or 28, G.compactControlHeight)
    local hover = C.Fill(ctx, b, "hoverBackground", .75); hover:Hide(); Dots(ctx, b, 2, 3, "accentText", 5)
    b:SetScript("OnEnter", function() if b:IsEnabled() then hover:Show() end end); b:SetScript("OnLeave", function() hover:Hide() end)
    b:HookScript("OnHide", function() hover:Hide() end)
    return b
end

-- Synthetic reorder transactions: the ghost follows only during an actual pointer drag;
-- a proposed destination never mutates the order until one successful release. config.remove(item, position) gives each
-- row a remove button; config.add(item, position) takes an item dragged or clicked in from outside (BeginAdd, Drop).
function C.ReorderList(ctx, parent, width, entries, changed, config)
    config = config or {}
    local f = C.Frame(ctx, "Frame", parent); f:SetWidth(width)
    local items, rows, source, target, valid = {}, {}, nil, nil, false
    local stride = 38
    local ghost = C.Floating(ctx, Host(parent)); ghost:SetSize(math.min(width, 232), 36); ghost:SetClampedToScreen(true); ghost:EnableMouse(false); ghost:Hide()
    local ghostIcon=ghost:CreateTexture(nil,"ARTWORK"); ghostIcon:SetSize(24,24); ghostIcon:SetPoint("LEFT",7,0)
    local ghostLabel = C.Text(ctx, ghost, "body", ""); ghostLabel:SetPoint("LEFT", 38, 0); ghostLabel:SetPoint("RIGHT", -26, 0); ghostLabel:SetWordWrap(false)
    local ghostInvalid=C.Text(ctx,ghost,"controlLabel","!","error"); ghostInvalid:SetPoint("RIGHT",-8,0); ghostInvalid:Hide()
    local ghostPlace=C.Text(ctx,ghost,"controlLabel","","accentText"); ghostPlace:SetPoint("RIGHT",-8,0)
    ghostLabel:SetPoint("RIGHT",-52,0)
    Edge(ctx,ghost,"accentText",.9)(true)
    local marker = C.Frame(ctx, "Frame", f); marker:SetHeight(4); marker:SetFrameLevel(f:GetFrameLevel() + 4); C.Fill(ctx, marker, "accentText"); marker:Hide()
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        local cap=C.Fill(ctx,marker,"accentText"); cap:ClearAllPoints(); cap:SetSize(4,14); cap:SetPoint(side,marker,side,0,0)
    end
    local insertion = C.Art(ctx,marker,"Controls/dropdown_chevron","OVERLAY"); insertion:SetSize(12,9); insertion:SetPoint("BOTTOM",marker,"TOP",0,-1)
    local pointerDrag = false
    local adding   -- an item dragged in from outside, not in the list yet (config.add)
    local function Paint()
        for i, row in ipairs(rows) do
            local item = items[i]; row:SetShown(item ~= nil)
            if item then
                local moving=source==i
                row.text:SetText(moving and "Moving…" or (item.label or tostring(item.id))); row.text:SetAlpha(moving and .46 or (item.enabled==false and .74 or 1))
                row.icon:SetTexture(item.icon); row.icon:SetShown(item.icon ~= nil); row.icon:SetAlpha(moving and .22 or (item.enabled==false and .65 or 1))
                -- without a picture the words move up into its place
                local textLeft = row.left + (item.icon ~= nil and 32 or 0)
                if row.textLeft ~= textLeft then row.textLeft = textLeft; row.text:SetPoint("LEFT", textLeft, 0) end
                if row.remove then row.remove:SetEnabled(not item.disabled) end
                if row.handle then
                    row.handle:SetEnabled(not item.disabled); row.up:SetEnabled(i > 1 and not item.disabled and not items[i - 1].disabled)
                    row.down:SetEnabled(i < #items and not item.disabled and not items[i + 1].disabled)
                end
                row.selection:SetShown(moving or item.selected==true); row.invalid(target == i and not valid)
                if row.status then
                    row.status:SetShown(item.enabled~=nil or item.verdict~=nil)
                    local status=item.verdict=="met" and "success" or item.verdict=="unmet" and "failure" or item.verdict
                    row.status:SetStatus(status or (item.enabled and "success" or "unknown"))
                end
                if row.editor then
                    row.editor:SetShown(not moving)
                    if not source and config.bindEditor then config.bindEditor(row.editor,item,i) end
                end
            end
        end
        marker:SetShown(source ~= nil and target ~= nil and valid)
        if marker:IsShown() then
            marker:ClearAllPoints()
            local row, after = rows[target], source < target
            -- past the last row: after it, or the top of an empty list
            if not items[target] then row, after = items[#items] and rows[#items] or f, items[#items] ~= nil end
            local p = after and "BOTTOM" or "TOP"
            marker:SetPoint("LEFT", row, p .. "LEFT", 2, after and -2 or 2)
            marker:SetPoint("RIGHT", row, p .. "RIGHT", -2, after and -2 or 2)
        end
        ghostInvalid:SetShown(source~=nil and not valid)
        ghostPlace:SetText(source and valid and target and ("to " .. target) or "")
        ghostLabel:SetTextColor(ctx:Color(valid and "bodyText" or "error"))
    end
    local function Order() local copy={}; for i,item in ipairs(items) do copy[i]=item end; return copy end
    local function Move(from, to)
        if config.hideReorder or not items[from] or not items[to] or from == to or items[from].disabled or items[to].disabled then return false end
        local item=table.remove(items, from); table.insert(items, to, item); Paint(); if changed then changed(Order()) end; return true
    end
    function f:BeginDrag(index)
        if config.hideReorder or not items[index] or items[index].disabled then return false end
        self:EndDrag(false); source, target, valid = index, index, true
        local item=items[index]
        ghostLabel:SetText(item.ghostLabel or item.label or tostring(item.id)); ghostIcon:SetTexture(item.icon); ghostIcon:SetShown(item.icon~=nil)
        ghostLabel:SetPoint("LEFT", item.icon ~= nil and 38 or 10, 0)
        ghost:ClearAllPoints(); ghost:SetPoint("LEFT", rows[index], "RIGHT", 10, 0)
        C.OpenFloating(ctx,ghost,rows[index],"drag"); Paint(); return true
    end
    function f:MoveDrag(index, allowed)
        if not source then return false end
        target = (items[index] or (adding and index == #items + 1)) and index or nil
        valid = target ~= nil and allowed ~= false and not (items[target] and items[target].disabled)
        if rows[target] and items[target] and not pointerDrag then ghost:ClearAllPoints(); ghost:SetPoint("LEFT", rows[target], "RIGHT", 10, 0) end
        Paint(); return valid
    end
    function f:EndDrag(ok)
        local from, to, canMove = source, target, valid
        local added = adding
        adding, source, target, valid, pointerDrag = nil, nil, nil, false, false; ghost:SetScript("OnUpdate", nil); ghost:EnableKeyboard(false); ghost:Hide(); Paint()
        if ok and from and to and canMove then
            if added then config.add(added, to); return true end
            return Move(from, to)
        end
        return false
    end
    function f:Move(index, delta) return Move(index, index + delta) end
    function f:GetEntries() return Order() end
    function f:ReviewDetails() local ids={}; for _, item in ipairs(items) do ids[#ids+1]=tostring(item.id or item.label) end; return {order=table.concat(ids,","),dragSource=source or 0,dragTarget=target or 0,valid=valid,dragging=source~=nil,ghostIcon=source and tostring((items[source] or adding or {}).icon or "") or "",insertionVisible=marker:IsShown()} end
    local function Follow()
        if not f:IsVisible() then f:EndDrag(false); return end
        local px,py=GetCursorPosition(); local scale=f:GetEffectiveScale(); local x,y=px/scale,py/scale
        local gscale=ghost:GetEffectiveScale(); local right=f:GetRight() and f:GetRight()*scale or px
        ghost:ClearAllPoints(); ghost:SetPoint("LEFT",UIParent,"BOTTOMLEFT",math.max(px+28,right+8)/gscale,py/gscale)
        local found
        for i,row in ipairs(rows) do
            local l,r,b,t=row:GetLeft(),row:GetRight(),row:GetBottom(),row:GetTop()
            if items[i] and l and r and b and t and x>=l and x<=r and y>=b and y<=t and C.InScrollViewport(row,false) then found=i; break end
        end
        if adding and not found then
            local l,r,b,t=f:GetLeft(),f:GetRight(),f:GetBottom(),f:GetTop()
            if l and r and b and t and x>=l and x<=r and y>=b-44 and y<=t+8 then found=#items+1 end
        end
        if target ~= found then f:MoveDrag(found,found~=nil) end
    end
    local function Track()
        pointerDrag=true; ghost:EnableKeyboard(true)
        ghost:SetScript("OnUpdate",function() if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then f:EndDrag(false) else Follow() end end)
        Follow()
    end
    -- A drag that starts outside the list, for config.add(item, position). `pointer` follows the mouse.
    function f:BeginAdd(item, pointer)
        if not config.add or not item then return false end
        self:EndDrag(false); adding, source, target, valid = item, #items+1, #items+1, true
        ghostLabel:SetText(item.label or tostring(item.id)); ghostIcon:SetTexture(item.icon); ghostIcon:SetShown(item.icon~=nil)
        ghostLabel:SetPoint("LEFT", item.icon ~= nil and 38 or 10, 0)
        ghost:ClearAllPoints(); ghost:SetPoint("TOPLEFT", f, "TOPRIGHT", 10, 0)
        C.OpenFloating(ctx,ghost,f,"drag"); Paint()
        if pointer then Track() end
        return true
    end
    function f:Drop() if pointerDrag then Follow(); return f:EndDrag(true) end return false end
    local function Row(i)
        local row=C.Frame(ctx,config.onSelect and "Button" or "Frame",f); row:SetPoint("TOPLEFT",0,-(i-1)*stride); row:SetPoint("TOPRIGHT",0,-(i-1)*stride); row:SetHeight(stride-4)
        C.Slice(ctx,row,"Controls/button_neutral",stride-4):Tint(.86)
        row.selection=C.Slice(ctx,row,"Controls/nav_selected",stride-6); row.selection:Tint(.88); row.selection:SetShown(false)
        row.invalid=Edge(ctx,row,"error",.85); row.invalid(false)
        if not config.hideReorder then
        row.handle=C.DragHandle(ctx,row,28); row.handle:SetPoint("LEFT",3,0); row.handle:RegisterForDrag("LeftButton")
        row.handle:SetScript("OnDragStart",function()
            if f:BeginDrag(i) then Track() end
        end)
        row.handle:SetScript("OnDragStop",function() f:Drop() end)
        end
        local left=config.hideReorder and 8 or 36
        local right=(config.hideReorder and 8 or 66)+(config.remove and 28 or 0)
        row.left=left
        row.icon=row:CreateTexture(nil,"ARTWORK"); row.icon:SetSize(24,24); row.icon:SetPoint("LEFT",left,0)
        row.text=C.Text(ctx,row,"body",""); row.text:SetPoint("LEFT",left+32,0); row.text:SetPoint("RIGHT",-(right+(config.editorWidth or 0)),0); row.text:SetWordWrap(false)
        if config.onSelect then
            row.text:SetWordWrap(true); row.text:SetMaxLines(2)
            row.text:SetPoint("RIGHT",-(config.editorWidth or 0)-right-20,0)
            row.status=C.StatusIcon(ctx,row,"unknown",16); row.status:SetPoint("RIGHT",-(config.editorWidth or 0)-right,0)
            row:SetScript("OnClick",function() if items[i] then config.onSelect(items[i],i) end end)
            C.Tooltip(ctx,row,{title=function() return items[i] and items[i].label end, text=function()
                local item=items[i]
                if item and item.verdict then
                    local result=({success="Met",met="Met",failure="Unmet",unmet="Unmet",unknown="Unknown",pending="Pending"})[item.verdict] or "Unknown"
                    return "Example evaluation · "..result
                end
                return item and item.enabled~=nil and (item.enabled and "Enabled · select to edit" or "Disabled · select to edit") or "Select to edit"
            end})
        end
        if config.createEditor then
            row.editor=C.Frame(ctx,"Frame",row); row.editor:SetSize(config.editorWidth or 120,stride-4); row.editor:SetPoint("RIGHT",-right,0)
            config.createEditor(row.editor,i)
        end
        local function MoveButton(delta, x, angle)
            local button=C.Button(ctx,row,"",24,"secondary",function() f:Move(i,delta) end,24); button:SetPoint("RIGHT",x,0)
            local chevron=C.Art(ctx,button,"Controls/dropdown_chevron","OVERLAY"); chevron:SetSize(11,8); chevron:SetPoint("CENTER"); chevron:SetRotation(angle)
            C.Tooltip(ctx,button,{title=delta<0 and "Move up" or "Move down",width=160}); return button
        end
        if not config.hideReorder then
            row.up=MoveButton(-1,-31,math.pi); row.down=MoveButton(1,-4,0)
        end
        if config.remove then
            row.remove=C.Button(ctx,row,"×",24,"secondary",function() if items[i] then config.remove(items[i],i) end end,24)
            row.remove:SetPoint("RIGHT",config.hideReorder and -4 or -58,0)
            C.Tooltip(ctx,row.remove,{title="Remove",width=160})
        end
        return row
    end
    function f:SetEntries(list)
        self:EndDrag(false); items=Entries(list)
        -- Entries are bounded by the caller's explicit synthetic list. Reuse the row pool across edits.
        for i=1,#items do if not rows[i] then rows[i]=Row(i) end end
        f:SetHeight(math.max(1,#items*stride-4)); Paint()
    end
    f.rows=rows
    ghost:SetScript("OnKeyDown",function(self,key)
        if not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(key~="ESCAPE") end
        if key=="ESCAPE" then f:EndDrag(false) end
    end)
    ghost:HookScript("OnHide",function() if source then f:EndDrag(false) end end)
    f:HookScript("OnHide",function() f:EndDrag(false) end); f:SetEntries(entries); return f
end

function C.Splitter(ctx, parent, height, lo, hi, value, changed)
    local b = C.Frame(ctx,"Button",parent); b:SetSize(12,height)
    local rail = C.Fill(ctx,b,"separator",.85,"BACKGROUND"); rail:ClearAllPoints(); rail:SetPoint("TOP",0,0); rail:SetPoint("BOTTOM",0,0); rail:SetWidth(2)
    local hover=C.Fill(ctx,b,"hoverBackground",.7); hover:Hide(); Dots(ctx,b,1,3,"accentText",5)
    local now=math.max(lo,math.min(hi,value)); local start,origin
    function b:SetValue(v,notify) v=math.max(lo,math.min(hi,v)); local old=now; now=v; if old~=v and notify~=false and changed then changed(v) end; return now end
    function b:GetValue() return now end
    local function Follow() local x=GetCursorPosition(); b:SetValue(origin+(x-start)/b:GetEffectiveScale()) end
    local function Stop() start=nil; b:SetScript("OnUpdate",nil); hover:Hide() end
    b:SetScript("OnEnter",function() hover:Show() end); b:SetScript("OnLeave",function() if not start then hover:Hide() end end)
    b:SetScript("OnMouseDown",function(_,button)
        if button=="LeftButton" and b:IsEnabled() then
            start=GetCursorPosition(); origin=now
            b:SetScript("OnUpdate",function() if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then Stop() else Follow() end end)
        end
    end)
    b:SetScript("OnMouseUp",function() if start then Follow(); Stop() end end); b:HookScript("OnHide",Stop)
    function b:ReviewDetails() return { value=now,minimum=lo,maximum=hi,dragging=start~=nil } end
    return b
end

function C.Status(ctx, parent, state, label)
    local f=C.Frame(ctx,"Frame",parent); f:SetSize(220,24)
    local icon=C.Art(ctx,f,"Controls/checkmark","OVERLAY"); icon:SetSize(16,16); icon:SetPoint("LEFT")
    local glyph=C.Text(ctx,f,"controlLabel", "!"); glyph:SetPoint("CENTER",f,"LEFT",8,0)
    local text=C.Text(ctx,f,"body",""); text:SetPoint("LEFT",22,0); text:SetPoint("RIGHT",0,0); text:SetWordWrap(false)
    local statuses={success={"success","Met"},error={"error","Not met"},pending={"warning","Pending"},unknown={"supportText","Unknown"}}
    local current, currentText
    function f:SetStatus(s, message)
        current=statuses[s] and s or "unknown"; local v=statuses[current]; currentText=message or v[2]
        icon:SetShown(current=="success"); glyph:SetShown(current~="success"); glyph:SetText(current=="error" and "x" or (current=="pending" and "!" or "?"))
        icon:SetVertexColor(ctx:Color(v[1])); glyph:SetTextColor(ctx:Color(v[1])); text:SetTextColor(ctx:Color(v[1])); text:SetText(currentText)
    end
    function f:ReviewDetails() return {state=current,text=currentText} end
    f:SetStatus(state,label); ctx:Bind(f,function() f:SetStatus(current,currentText) end); return f
end

function C.DropSlot(ctx, parent, width, height, label)
    local f=C.Frame(ctx,"Frame",parent); f:SetSize(width,height); C.Material(ctx,f,"charcoal_panel","panel")
    local neutral,selected,invalid=Edge(ctx,f,"separator",1),Edge(ctx,f,"frameAccent",.9),Edge(ctx,f,"error",.85)
    local text=C.Text(ctx,f,"body",label or "Drop artwork here","supportText"); text:SetJustifyH("CENTER"); text:SetWordWrap(true)
    local artwork=f:CreateTexture(nil,"ARTWORK"); artwork:SetPoint("TOP",0,-8); artwork:Hide()
    local current,currentText,reference
    local function PaintArtwork()
        local service=R.Artwork
        local shown=current=="valid" and reference and service and service.Draw and service.Draw(artwork,reference,math.max(1,math.min(52,f:GetWidth()-16,f:GetHeight()-34)))
        artwork:SetShown(shown==true)
        text:ClearAllPoints()
        if shown then text:SetPoint("BOTTOMLEFT",8,8); text:SetPoint("BOTTOMRIGHT",-8,8)
        else text:SetPoint("LEFT",8,0); text:SetPoint("RIGHT",-8,0) end
        return shown==true
    end
    function f:SetState(state,message)
        current=state; currentText=message or (state=="valid" and "Valid drop target" or (state=="invalid" and "Invalid drop target" or label or "Drop artwork here"))
        if state~="valid" then reference=nil end
        neutral(state~="valid" and state~="invalid"); selected(state=="valid"); invalid(state=="invalid"); text:SetText(currentText); text:SetTextColor(ctx:Color(state=="invalid" and "error" or (state=="valid" and "accentText" or "supportText")))
        PaintArtwork()
    end
    function f:SetArtwork(ref)
        reference=R.Artwork and R.Artwork.Check and R.Artwork.Check(ref) or nil
        return PaintArtwork()
    end
    function f:ReviewDetails() return {state=current,text=currentText,artwork=reference and (reference.kind..":"..tostring(reference.id)) or "", artworkVisible=artwork:IsShown()} end
    f:HookScript("OnSizeChanged",PaintArtwork)
    f:SetState("empty"); return f
end

-- Generic quiet resize grip. Consumers own the frame's allowed resize bounds.
function C.ResizeGrip(ctx, parent, change)
    local b=C.Frame(ctx,"Button",parent); b:SetSize(24,24); Dots(ctx,b,2,3,"accentText",5)
    local edge=Edge(ctx,b,"frameAccent",.72); edge(false)
    b:SetScript("OnEnter",function() if b:IsEnabled() then edge(true) end end)
    b:SetScript("OnLeave",function() edge(false) end)
    b:SetScript("OnMouseDown",function(_,button) if button=="LeftButton" and b:IsEnabled() and change then edge(true); change(true) end end)
    b:SetScript("OnMouseUp",function() edge(false); if change then change(false) end end); b:HookScript("OnHide",function() edge(false); if change then change(false) end end)
    return b
end

-- A button that takes the next key or mouse button pressed on it, shown chosen while it listens. options.read(input)
-- names the key (nil leaves it listening), options.set(key) takes it, options.done() hears that nothing was taken, and
-- options.blocked() may refuse to start. SetKey(key) shows the current one; Cancel() stops listening.
function C.KeyCapture(ctx, parent, width, options)
    local b, listening, current
    local function Label() b:SetLabel(listening and "Press a key (Escape cancels)" or current or "Set key") end
    local function Stop()
        listening = false
        b:UnregisterEvent("PLAYER_REGEN_DISABLED")
        b:UnregisterEvent("GLOBAL_MOUSE_DOWN")
        b:EnableKeyboard(false); b:EnableMouseWheel(false); b:SetSelected(false); Label()
    end
    local function Take(input)
        if options.blocked and options.blocked() then Stop(); return true end
        local key = options.read(input)
        if not key then return end
        Stop(); options.set(key)
        return true
    end
    local function Cancel() if listening then Stop(); if options.done then options.done() end end end
    b = C.Button(ctx, parent, "Set key", width, "secondary")
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function(_, button)
        if listening then
            if not Take(button) then Cancel() end
        elseif button == "LeftButton" and not (options.blocked and options.blocked()) then
            listening = true
            b:RegisterEvent("PLAYER_REGEN_DISABLED")
            b:RegisterEvent("GLOBAL_MOUSE_DOWN")
            b:SetPropagateKeyboardInput(false)
            b:EnableKeyboard(true); b:EnableMouseWheel(true); b:SetSelected(true); Label()
        end
    end)
    b:SetScript("OnEvent", function(self, event)
        if event == "PLAYER_REGEN_DISABLED" or not self:IsMouseOver() then Cancel() end
    end)
    b:SetScript("OnKeyDown", function(_, key)
        if not listening then return end
        if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then
            if not (InCombatLockdown and InCombatLockdown()) then b:SetPropagateKeyboardInput(true) end
            Cancel()
        elseif key == "ESCAPE" then Cancel()
        else Take(key) end
    end)
    b:SetScript("OnMouseWheel", function(_, delta) if listening then Take(delta > 0 and "up" or "down") end end)
    b:EnableKeyboard(false); b:EnableMouseWheel(false)
    b:HookScript("OnHide", function() if listening then Stop() end end)
    function b:SetKey(key) current = key; if not listening then Label() end end
    b.Cancel = Cancel
    return b
end

-- Several lines of text on the single-line field's own surface. The EditBox is .input; change(text, user) hears edits.
-- The text scrolls inside the box, which keeps its size.
function C.TextArea(ctx, parent, width, height, value, change, hint)
    local f = C.Frame(ctx, "Frame", parent); f:SetSize(width, height); f:EnableMouse(true)
    local skin = C.Nine(ctx, f, "Controls/text_field", 8)
    local scroll = C.Frame(ctx, "ScrollFrame", f)
    scroll:SetPoint("TOPLEFT", 10, -7); scroll:SetPoint("BOTTOMRIGHT", -10, 7)
    local input = C.Frame(ctx, "EditBox", scroll)
    input:SetMultiLine(true); input:SetAutoFocus(false); input:SetWidth(width - 20); input:SetHeight(height - 14)
    input:SetMaxLetters(1000); input:SetJustifyH("LEFT")
    scroll:SetScrollChild(input)
    local words = C.Text(ctx, f, "body", hint or "", "supportText")
    words:SetPoint("TOPLEFT", 10, -7); words:SetPoint("RIGHT", -10, 0); words:SetJustifyH("LEFT"); words:SetWordWrap(true)
    local over, focused, asset = false, false, "Controls/text_field"
    local function Paint()
        local enabled = not input.IsEnabled or input:IsEnabled()
        local state = not enabled and "disabled" or focused and "focus" or over and "hover" or nil
        local key = "Controls/text_field" .. (state and ("_" .. state) or "")
        if key ~= asset then asset = key; skin:SetArt(key) end
        input:SetTextColor(ctx:Color(enabled and "bodyText" or "disabledForeground"))
        words:SetShown(input:GetText() == "" and not focused)
    end
    local function Scroll(to)
        local most = math.max(0, input:GetHeight() - scroll:GetHeight())
        scroll:SetVerticalScroll(math.max(0, math.min(most, to)))
    end
    input:SetScript("OnTextChanged", function(self, user) Paint(); if change then change(self:GetText(), user) end end)
    input:SetScript("OnCursorChanged", function(_, _, y, _, lineHeight)
        local top, seen = scroll:GetVerticalScroll(), scroll:GetHeight()
        if -y < top then Scroll(-y) elseif -y + lineHeight > top + seen then Scroll(-y + lineHeight - seen) end
    end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta) Scroll(scroll:GetVerticalScroll() - delta * 16) end)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    input:HookScript("OnEditFocusGained", function() focused = true; Paint() end)
    input:HookScript("OnEditFocusLost", function() focused = false; Paint() end)
    for _, target in ipairs({ f, input }) do
        target:HookScript("OnEnter", function() over = true; Paint() end)
        target:HookScript("OnLeave", function() over = false; Paint() end)
    end
    f:SetScript("OnMouseDown", function() input:SetFocus() end)
    f:HookScript("OnHide", function() over, focused = false, false; input:ClearFocus(); Paint() end)
    ctx:Bind(f, function() ctx:Font(input, "body"); Paint() end)
    input:SetText(value or "")
    f.input = input
    return f
end
