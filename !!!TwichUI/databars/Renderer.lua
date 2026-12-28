-- The same frame factory serves live HUD roots and isolated Design Studio specimens.
-- Live updates repaint values only. Geometry is solved when a layout or its available size changes.
local R = TwichUI
local D = R.Databars
local C, Theme = R.DesignComponents, R.DesignTheme
local DEFAULT = C.InstrumentStyle
local fallbackIcons = {
    money = "coins", currency = "currency", item_quantity = "currency", bags = "bags",
    durability = "durability", fps = "fps", home_latency = "latency", world_latency = "latency",
    local_clock = "clock", server_clock = "clock", zone = "location", subzone = "location",
    coordinates = "location", adaptive_centerpiece = "location", xp = "xp", watched_reputation = "reputation", hearthstone = "hearth",
    mail = "mail", social = "social", friends = "social", guild = "social", micromenu = "micromenu",
    launcher = "launcher", module_launcher = "launcher", micro_menu = "micromenu", dungeon = "dungeon",
}
local coordinateProvider = { provider = "coordinates" }
local function Compact(provider, data, validity, text, format)
    if validity ~= "ready" then
        if validity == "restricted" then return "Locked" end
        return validity == "loading" and "Wait" or "N/A"
    end
    if not data then return end
    if provider == "money" then
        local gold = math.floor(data.copper / 10000)
        if gold >= 1000000 then return ("%.1fM g"):format(math.floor(gold / 100000) / 10) end
        if gold >= 10000 then return ("%dk g"):format(math.floor(gold / 1000)) end
        if gold > 0 then return gold .. "g" end
        return data.copper .. "c"
    end
    if provider == "fps" then return ("%.0ffps"):format(data.amount) end
    if provider == "world_latency" or provider == "home_latency" then return (text:gsub(" ms", "ms")) end
    if provider == "local_clock" or provider == "server_clock" then
        if format == "12h" then return text:gsub(" ", "") end
        return ("%02d:%02d"):format(data.hour, data.minute)
    end
    if provider == "bags" then
        if format == "free" then return ("%d free"):format(data.free) end
        if format == "total" then return tostring(data.total) end
        return ("%d/%d"):format(data.amount, data.total)
    end
    if provider == "item_quantity" or provider == "currency" then return tostring(data.amount) end
    if provider == "xp" or provider == "watched_reputation" then
        return data.capped and "Max" or ("%d%%"):format(math.floor(100 * data.amount / data.total))
    end
end

local function DungeonText(data, format)
    if not data then return end
    local progress = data.required > 0 and ("%d / %d"):format(data.killed, data.required)
    if format == "name" then return data.name end
    if format == "progress" then return progress or "No kill target" end
    if format == "time" then return data.time end
    progress = progress and progress .. " · " or ""
    return data.name .. " · " .. progress .. data.time, progress .. data.time
end
local condensedBags = { provider = "bags", format = "compact" }

local function Locked() return InCombatLockdown and InCombatLockdown() end
local function HoverPresence(policy) return policy and (policy.mode == "mouse" or policy.hoverOpacity ~= nil) end

local function Plain(text)
    return text and text:gsub("[%c]", function(c) return c == "\n" and c or " " end):gsub("|", "||")
end

local function Place(frame, parent, rect)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    frame:SetSize(rect.w, rect.h)
end

local function Cell(ctx, root, review, contextChanged, capture)
    local frame = C.Frame(ctx, "Button", root)
    frame:Hide()
    local cell = { frame = frame, face = C.InstrumentSurface(ctx, frame) }
    local value, formatText = C.InstrumentText(ctx, frame)
    local icon = frame:CreateTexture(nil, "ARTWORK", nil, 2)
    local alert = C.StatusIcon(ctx, frame, "warning", 11)
    alert:Hide()
    local light, statusLight, divider, progress, satinTrack, customTrack
    local state, tooltip, menu, details, popover, copy, art, artSize, artTint, faceState
    local alpha, contentFade = 1, nil
    local cellFade = ctx:Fader(frame, function(value)
        frame:SetAlpha(value)
        local changed = (alpha > 0) ~= (value > 0)
        alpha = value
        if changed and cell.Pointer then cell:Pointer(cell.pointer) end
    end, 1)
    local extraStops, extraSamples = {}, {}
    local secure, UpdateSecure, RefreshInteractions, OpenReadout, Invoke

    local function Inset()
        local kind, style = cell.rect.kind, cell.rect.style
        if cell.rect.insetLeft then
            return cell.rect.insetLeft + style.padding, cell.rect.insetRight + style.padding
        end
        local caps = (kind == "bare" or kind == "rail") and 0
            or frame:GetHeight() * (kind == "ribbon" and .42 or .25)
        return caps + style.padding, caps + style.padding
    end
    local function PositionContent(showIcon, showAlert, showProgress)
        local style = cell.rect.style
        local inset, right = Inset()
        local y = showProgress and progress:GetHeight() / 2 or 0
        local offset = inset
        local shift = showProgress and 0 or cell.extra
        icon:ClearAllPoints(); alert:ClearAllPoints(); value:ClearAllPoints()
        if showIcon then
            icon:SetSize(style.iconSize, style.iconSize)
            if cell.instance.display == "icon" then icon:SetPoint("CENTER", frame, "CENTER", (inset - right) / 2, y)
            else icon:SetPoint("LEFT", frame, "LEFT", inset + shift, 0) end
            offset = offset + style.iconSize + style.spacing
        end
        local alertWidth = showAlert and alert:GetWidth() + style.spacing or 0
        if showAlert then alert:SetPoint("RIGHT", frame, "RIGHT", -right - (style.alignment == "CENTER" and shift or 0), y) end
        local labelInset = showProgress and style.alignment == "CENTER" and (offset - inset) / 2 or 0
        value:SetPoint("LEFT", frame, "LEFT", offset - labelInset, y)
        value:SetWidth(math.max(1, frame:GetWidth() - offset - right - alertWidth))
        if showProgress then
            progress:ClearAllPoints()
            local bottom = math.floor((frame:GetHeight() - progress:GetHeight() - cell.fontHeight) / 2)
            progress:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", offset, bottom)
            progress:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -right, bottom)
        end
    end

    function cell:Paint()
        local instance, rect, sample = self.instance, self.rect, self.sample
        if not instance or not rect or instance.provider == "separator" or instance.provider == "spacer" then return end
        local style, data = rect.style, sample and sample.data
        local rawState = sample and sample.status == "ready" and D.Attention(instance, data)
        local display = rawState and instance.provider == "bags" and not instance.format and condensedBags
        local text, validity, nativeIcon = D.Present(display or instance, sample)
        local base, short, condensed = text or ""
        local provider = D.providers[instance.provider]
        if provider and provider.compact and data then
            local title
            condensed, short, title = provider.compact(data)
            base = title or base
        end
        if self.dungeon then
            text, short = DungeonText(self.dungeon, instance.format)
            condensed = text:gsub("(%d) / (%d)", "%1/%2")
            base, validity, nativeIcon = self.dungeon.name, "ready", "dungeon"
        elseif self.coordinates and self.coordinates.status == "ready" and validity == "ready" then
            text = base .. "  ·  " .. D.Present(coordinateProvider, self.coordinates)
        end
        self.fullValue = text or base
        local fallback = self.dungeon and "dungeon" or fallbackIcons[instance.provider]
        local nextArt = instance.display ~= "text" and (style.icon or nativeIcon or fallback) or nil
        local nextState = validity == "ready" and (rawState or (review and sample and sample.cue)) or nil
        local color = nextState == "critical" and "error" or nextState == "warning" and "warning"
            or validity ~= "ready" and "supportText" or "bodyText"
        local showText = instance.display ~= "icon" or not nextArt or nextArt == "off" or validity ~= "ready"
        local percent = data and validity == "ready" and rect.kind == "ribbon"
            and (data.capped and 100 or data.total and data.total > 0 and data.amount and 100 * data.amount / data.total)
        local tint = style.iconColor or style.iconTint
        if nextArt ~= art or style.iconSize ~= artSize or tint ~= artTint or self.geometry ~= rect then
            self.iconKey, self.iconVariant = C.PaintInstrumentIcon(ctx, frame, icon, nextArt, style.iconSize,
                tint, nextArt and fallback, style.iconFinish)
            art, artSize, artTint = nextArt, style.iconSize, tint
            self.hasArt = icon:IsShown()
        end
        local iconShown = self.hasArt == true
        showText = showText or not iconShown
        local alertShown = nextState == "critical" or nextState == "warning"
        if alertShown and nextState ~= faceState then alert:SetStatus(nextState == "critical" and "failure" or "warning") end
        alert:SetShown(alertShown)
        if style ~= self.textStyle or color ~= self.textColor then
            formatText(style, color)
            self.textStyle, self.textColor = style, color
        end
        -- Fit whole strings using the assigned native font, including user-selected
        -- fonts and locale fallback. No live reading changes the width of another cell.
        local left, right = Inset()
        local budget = rect.w - left - right - (alertShown and alert:GetWidth() + style.spacing or 0) - 2
        local iconWidth = iconShown and style.iconSize + style.spacing or 0
        local function Fits(candidate, width)
            if not candidate or candidate == "" then return false end
            value:SetWidth(math.max(1, width + 2))
            value:SetText(Plain(candidate))
            return C.TextWidth(value) <= width and not value:IsTruncated()
        end
        if showText then
            local available = budget - iconWidth
            if not Fits(text, available) and not Fits(condensed, available) and not Fits(short, available)
                and not (base ~= text and Fits(base, available)) then
                short = short or Compact(instance.provider, data, validity, base, instance.format)
                if not Fits(short, available) then
                    iconShown = false
                    if not Fits(text, budget) and not Fits(base, budget) and not Fits(short, budget) then
                        local marker = validity == "restricted" and "Lock" or "—"
                        if not Fits(marker, budget) then value:SetText("") end
                    end
                end
            end
        end
        self.value = showText and value:GetText() or self.fullValue
        icon:SetShown(iconShown)
        if icon.SetDesaturated then icon:SetDesaturated(validity ~= "ready") end
        value:SetShown(showText)
        self.fontHeight = style.fontSize or ctx:Get("typography.gameplayValue.size")
        local hasProgress = type(percent) == "number" and rect.h >= self.fontHeight + 25
            and budget - (iconShown and iconWidth or 0) >= 24
        if hasProgress then
            local custom = style.fill == "Blizzard" or style.fill == "Gameplay/status_fill_neutral"
            if custom and not customTrack then customTrack = C.InstrumentProgress(ctx, frame, true) end
            if not custom and not satinTrack then satinTrack = C.InstrumentProgress(ctx, frame, false) end
            local selected = custom and customTrack or satinTrack
            if progress and selected ~= progress then progress:Hide() end
            progress = selected
            progress:Paint(math.min(100, math.max(0, percent)), style.fill, instance.provider, style.fillColor)
        end
        if progress then progress:SetShown(hasProgress) end
        local changed = self.geometry ~= rect or self.iconShown ~= iconShown or self.alertShown ~= alertShown
            or self.hasProgress ~= hasProgress
        if (iconShown or alertShown) and showText and not hasProgress then
            local free = math.max(0, budget - (iconShown and iconWidth or 0) - C.TextWidth(value))
            local extra = style.alignment == "LEFT" and 0 or style.alignment == "RIGHT" and free or free / 2
            extra = Theme.SnapLength(extra, Theme.PixelsPerUnit(frame))
            if extra ~= self.extra then self.extra, changed = extra, true end
        else self.extra = 0 end
        if changed then
            PositionContent(iconShown, alertShown, hasProgress)
            self.geometry, self.iconShown, self.alertShown, self.hasProgress = rect, iconShown, alertShown, hasProgress
        end
        if faceState ~= nextState or changed then
            if nextState and not statusLight then statusLight, self.cueLight = C.InstrumentIllumination(ctx, frame, icon, alert) end
            if statusLight then statusLight(nextState or "dormant", review or not frame:IsVisible()) end
            faceState = nextState
        end
        if RefreshInteractions then RefreshInteractions() end
    end

    function cell:TransitionReading(before, after)
        if not (self.instance.provider == "adaptive_centerpiece" and self.instance.adaptiveTransition ~= "instant"
            and before and after and before.context ~= after.context and not ctx:Get("motion.reduced")) then return end
        if not contentFade then
            contentFade = ctx:Fader(frame, function(opacity) value:SetAlpha(opacity); icon:SetAlpha(opacity) end, 1)
        end
        contentFade:Set(.45)
        ctx:Motion(contentFade, 1, "hover")
    end

    local function CanInteract()
        return not cell.inputSuspended and cell.pointer and alpha > 0 and cell.instance and cell.instance.provider ~= "separator" and cell.instance.provider ~= "spacer"
    end
    local function ActionEnabled(id)
        if id == "menu" then
            local actions = D.Actions(cell.instance)
            return actions and #actions > 0
        end
        local action = D.ActionInfo(id)
        return action and (review or action.available(cell)) or false
    end
    local function Clickable()
        return ActionEnabled(D.ResolveClick(cell.instance, "LeftButton", cell.sample))
            or ActionEnabled(D.ResolveClick(cell.instance, "RightButton", cell.sample))
    end
    local function StopDetails()
        for provider, stop in pairs(extraStops) do stop(); extraStops[provider] = nil end
        wipe(extraSamples)
    end
    function cell:DetailSample(provider)
        local instance = { provider = provider }
        local key = D.SourceKey(D.providers[provider], instance)
        if self.instance.provider == provider or key and key == D.SourceKey(D.providers[self.instance.provider], self.instance) then
            return self.sample
        end
        if provider == "coordinates" and self.coordinates then return self.coordinates end
        if review then return self.reviewSamples and self.reviewSamples[provider] end
        return extraSamples[provider] or D.Peek(instance)
    end
    local function StartDetails()
        if review then return end
        local spec = D.InteractionSpec(cell.instance)
        if not spec then return end
        local ownSource = D.SourceKey(D.providers[cell.instance.provider], cell.instance)
        for _, provider in ipairs(spec.detailSources or { spec.hoverSource }) do
            local instance = { provider = provider }
            if not extraStops[provider] and not (provider == "coordinates" and cell.coordinates)
                and ownSource ~= D.SourceKey(D.providers[provider], instance) then
                extraStops[provider], extraSamples[provider] = D.Subscribe(instance, function(sample)
                    extraSamples[provider] = sample
                    RefreshInteractions()
                end)
            end
        end
    end
    function cell:CloseInteractions()
        if tooltip then tooltip:Close() end
        if menu then menu:CloseMenu() end
        if details then details:Hide() end
        if popover then popover:Close() end
        if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
        StopDetails()
    end
    function cell:Pointer(enabled)
        self.pointer = enabled
        local interact = CanInteract()
        local click = interact and Clickable() == true or false
        local reveal = enabled and not self.inputSuspended and HoverPresence(self.presence)
        local motion = reveal == true or interact and (click or self.instance.tooltip ~= "off") or false
        if (not Locked() or frame.IsProtected and not frame:IsProtected()) and (click ~= self.mouseClick or motion ~= self.mouseMotion) then
            frame:EnableMouse(motion)
            if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(click) end
            if frame.SetMouseMotionEnabled then frame:SetMouseMotionEnabled(motion) end
            self.mouseClick, self.mouseMotion = click, motion
        end
        if not interact and not self.inputSuspended then self:CloseInteractions() end
        if UpdateSecure then UpdateSecure(interact) end
    end
    function cell:Context(live, still)
        local instance, sample = self.instance, self.sample
        local policy = not review and self.presence
        local relevant = not (sample and (sample.status == "empty" or
            instance.provider == "mail" and sample.data and sample.data.pending == false)
            or instance and instance.provider == "dungeon" and not self.dungeon)
        local nextAlpha = D.ContextAlpha(policy, live, relevant)
        if nextAlpha ~= self.targetAlpha then
            self.targetAlpha = nextAlpha
            if still then cellFade:Set(nextAlpha) else ctx:Motion(cellFade, nextAlpha, "hover") end
        end
    end
    local function Hover(phase, still)
        if not light and phase == "rest" then state = phase; return end
        if not light then light, cell.hoverLight = C.InstrumentIllumination(ctx, frame, icon, alert) end
        state = phase
        light(phase, still)
    end
    local function Title()
        if cell.dungeon then return "Dungeon Tracker" end
        local provider = D.providers[cell.instance.provider]
        return provider and provider.label or "Instrument"
    end
    local function DetailText()
        return Plain(cell.dungeon and DungeonText(cell.dungeon) or D.Details(cell, review))
    end
    local function PaintReadoutIcon(region, key, size)
        return C.PaintInstrumentIcon(ctx, frame, region, key, size) ~= nil
    end
    local function RichSpec()
        local spec = D.InteractionSpec(cell.instance)
        return spec and spec.readout and spec
    end
    local function Readout(expanded)
        local compact = not expanded and cell.instance.tooltip == "compact"
        local model = D.Readout(cell, review, compact, expanded)
        model.title, model.primary, model.summary = Plain(model.title), Plain(model.primary), Plain(model.summary)
        model.icon = model.icon or fallbackIcons[cell.instance.provider]
        for _, section in ipairs(model.sections or {}) do
            for _, row in ipairs(section) do row.label, row.value = Plain(row.label), Plain(row.value) end
        end
        if expanded then
            model.sections = model.sections or {}
            for _, group in ipairs(D.ReadoutCommands(cell.instance, cell.sample)) do
                local section = { title = group.title }
                for _, command in ipairs(group) do
                    local id, key, label = command[1], command[2], command[3]
                    section[#section + 1] = { id = id, label = label or D.ActionInfo(id).label, icon = key,
                        disabled = not ActionEnabled(id), run = function() popover:Close(); Invoke(id, true) end }
                end
                model.sections[#model.sections + 1] = section
            end
        end
        return model
    end
    local function Tooltip()
        if Locked() or not CanInteract() or cell.instance.tooltip == "off" then return false end
        if ctx.instrumentPopover then return false end
        local rich = RichSpec()
        if rich and cell.instance.provider == "micro_menu" then return false end
        if cell.instance.tooltip ~= "compact" then StartDetails() end
        if rich then
            if not tooltip then tooltip = C.ReadoutPanel(ctx, frame, { width = 318, paintIcon = PaintReadoutIcon }) end
            return tooltip:Open(Readout(false))
        end
        if not tooltip then
            tooltip = C.Tooltip(ctx, frame, {
                width = 248, canOpen = function()
                    return not Locked() and CanInteract() and cell.instance.tooltip ~= "off"
                        and not ctx.instrumentPopover and (not menu or not menu:IsMenuOpen()) and (not details or not details:IsShown())
                end,
                title = Title,
                text = function() return cell.instance.tooltip == "compact" and Plain(cell.fullValue) or DetailText() end,
                secondary = function()
                    local id = D.ResolveClick(cell.instance, "LeftButton", cell.sample)
                    local action = D.ActionInfo(id)
                    if action and ActionEnabled(id) then return "Click to " .. action.label:sub(1, 1):lower() .. action.label:sub(2) .. "." end
                    if id == "menu" then return "Click for options." end
                    if D.ResolveClick(cell.instance, "RightButton", cell.sample) == "menu" and ActionEnabled("menu") then
                        return "Right-click for options."
                    end
                end,
            })
        end
        return tooltip:Open()
    end
    function OpenReadout()
        if Locked() or not CanInteract() then return false end
        if not popover then
            popover = C.ReadoutPanel(ctx, frame, { width = 330, interactive = true, paintIcon = PaintReadoutIcon })
            popover:HookScript("OnShow", function()
                ctx.instrumentPopover = popover
                cell.interactionPinned = true
                if contextChanged then contextChanged(cell) end
            end)
            popover:HookScript("OnHide", function()
                if ctx.instrumentPopover == popover then ctx.instrumentPopover = nil end
                cell.interactionPinned = nil
                StopDetails()
                if contextChanged then contextChanged(cell) end
            end)
        end
        StartDetails()
        return popover:Open(Readout(true))
    end
    function RefreshInteractions()
        if Locked() then
            if (tooltip and tooltip:IsShown()) or (popover and popover:IsShown()) then cell:CloseInteractions() end
        elseif popover and popover:IsShown() then OpenReadout()
        elseif tooltip and tooltip:IsShown() then Tooltip() end
    end
    function cell:ShowDetails(copyCoordinates)
        if not copyCoordinates and RichSpec() then return OpenReadout() end
        if tooltip then tooltip:Close() end
        if not details then
            details = C.Floating(ctx, root)
            details:EnableMouse(true)
            local popup = details
            popup:SetWidth(248)
            popup.title = C.Text(ctx, popup, "controlLabel", "", "titleText")
            popup.title:SetPoint("TOPLEFT", 12, -12)
            popup.body = C.Text(ctx, popup, "tooltip", "", "bodyText")
            popup.body:SetPoint("TOPLEFT", 12, -36)
            popup.body:SetWidth(224)
            popup.body:SetWordWrap(true)
            copy = C.Input(ctx, popup, 224)
            copy:SetPoint("TOPLEFT", 12, -36)
            copy:SetScript("OnEscapePressed", function() popup:Hide() end)
            popup:HookScript("OnHide", function() copy:ClearFocus() end)
            C.BindFloatingDismissal(ctx, popup, frame)
            popup:Hide()
        end
        details.title:SetText(copyCoordinates and "Copy coordinates" or Title())
        copy:SetShown(copyCoordinates)
        details.body:SetShown(not copyCoordinates)
        details.body:SetText(copyCoordinates and "" or DetailText() or "")
        details:SetHeight(copyCoordinates and 82 or 48 + details.body:GetStringHeight())
        C.PlaceFloating(details, frame, nil, 6)
        C.OpenFloating(ctx, details, frame)
        ctx:Refresh(details)
        if copyCoordinates then copy:SetText(self.fullValue); copy:SetFocus(); copy:HighlightText() end
    end
    function Invoke(id, hasFeedback)
        if Locked() or not CanInteract() or not ActionEnabled(id) then return end
        local action = D.ActionInfo(id)
        if action.secure then return end
        if not review then
            if not hasFeedback and R.Experience.Audio then R.Experience.Audio.Play("click") end
            action.run(cell)
        end
    end
    local function Menu()
        if Locked() or not CanInteract() or not ActionEnabled("menu") then return false end
        if RichSpec() then
            if popover and popover:IsShown() then popover:Close(); return true end
            return OpenReadout()
        end
        if tooltip then tooltip:Close() end
        if not menu then
            menu = C.ContextMenu(ctx, frame, 232, function()
                local entries = {}
                for _, id in ipairs(D.Actions(cell.instance) or {}) do
                    local action = D.ActionInfo(id)
                    if not action.secure then
                        entries[#entries + 1] = { label = action.label, disabled = not ActionEnabled(id),
                            action = function() Invoke(id) end }
                    end
                end
                return entries
            end)
        end
        menu:OpenMenu()
        return menu:IsMenuOpen()
    end
    local function Click(_, button)
        if Locked() or not CanInteract() then return end
        local id = D.ResolveClick(cell.instance, button, cell.sample)
        if id == "menu" then
            if Menu() and not review and R.Experience.Audio then R.Experience.Audio.Play("click") end
        else Invoke(id) end
    end
    local function Enter()
        cell.over = true
        if contextChanged then contextChanged(cell) end
        if CanInteract() then Hover("hover"); Tooltip() end
    end
    local function Leave()
        cell.over = nil
        if contextChanged then contextChanged(cell) end
        if light then Hover("rest") end
        if tooltip then tooltip:Close() end
        if not popover or not popover:IsShown() then StopDetails() end
    end
    local function Down()
        if CanInteract() and Clickable() and not Locked() then Hover("pressed") end
    end
    local function Up()
        if state == "pressed" then Hover(frame:IsMouseOver() and "hover" or "rest") end
    end
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame:SetScript("OnClick", Click)
    frame:SetScript("OnEnter", Enter)
    frame:SetScript("OnLeave", Leave)
    frame:SetScript("OnMouseDown", Down)
    frame:SetScript("OnMouseUp", Up)

    local armed
    function UpdateSecure(interact)
        if review or Locked() then return end
        local left = interact and D.ResolveClick(cell.instance, "LeftButton", cell.sample) == "hearth" and ActionEnabled("hearth")
        local right = interact and D.ResolveClick(cell.instance, "RightButton", cell.sample) == "hearth" and ActionEnabled("hearth")
        local nextArmed = left and (right and 3 or 1) or right and 2 or 0
        if nextArmed == (armed or 0) then return end
        if not secure then
            secure = C.Frame(ctx, "Button", frame, nil, "SecureActionButtonTemplate")
            secure:SetAllPoints(frame)
            secure:SetFrameLevel(frame:GetFrameLevel() + 1)
            secure:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            secure:SetAttribute("useOnKeyDown", false)
            secure:SetAttribute("item", "item:6948")
            secure:SetScript("PostClick", Click)
            secure:HookScript("OnEnter", Enter)
            secure:HookScript("OnLeave", Leave)
            secure:HookScript("OnMouseDown", Down)
            secure:HookScript("OnMouseUp", Up)
        end
        if armed and armed > 0 then UnregisterStateDriver(secure, "visibility") end
        secure:SetAttribute("type1", left and "item" or nil)
        secure:SetAttribute("type2", right and "item" or nil)
        armed = nextArmed
        if armed > 0 then RegisterStateDriver(secure, "visibility", "[combat] hide; show")
        else secure:Hide() end
    end
    frame:HookScript("OnHide", function()
        cell.over = nil
        if light then Hover("rest", true) end
        if statusLight then statusLight("dormant", true); faceState = nil end
        cell:CloseInteractions()
    end)

    function cell:Layout(instance, rect)
        local old = self.rect
        if self.instance ~= instance or old and (old.x ~= rect.x or old.y ~= rect.y or old.w ~= rect.w or old.h ~= rect.h) then
            self:CloseInteractions()
        end
        self.instance, self.rect = instance, rect
        if self.pointer and light then Hover("rest", true) end
        Place(frame, root, rect)
        self.face:Set(rect.housed and "bare" or rect.kind, rect.style)
        local separator = instance.provider == "separator"
        if separator and not divider then divider = C.InstrumentDivider(ctx, frame) end
        if divider then
            divider:SetShown(separator)
            if separator then divider:SetInstrumentStyle(rect.style) end
        end
        if separator or instance.provider == "spacer" then
            value:Hide(); alert:Hide(); icon:Hide()
            if progress then progress:Hide() end
            art, artSize, self.hasArt = nil, nil, false
            if statusLight then statusLight("dormant", true); faceState = nil end
        else self:Paint() end
        frame:Show()
    end
    function cell:Review(stateWanted, action)
        if not (review or capture) then return end
        if stateWanted == "tooltip" then Hover("hover", true); return Tooltip() end
        if stateWanted == "menu" then Hover("hover", true); return Menu() end
        if stateWanted == "actionHover" then return popover and popover:IsShown() and popover:ReviewActionHover(action) end
        Hover(stateWanted, true)
        return state == stateWanted
    end
    function cell:ReviewDetails()
        local surface = self.face:Details()
        local amount, fillPath, filled, track
        if progress and progress:IsShown() then amount, fillPath, filled, track = progress:Reading() end
        local font, fontSize = value:GetFont()
        local glow = self.hoverLight and self.hoverLight:IsShown() and self.hoverLight or self.cueLight
        local reason = self.instance.display == "text" and "text-only" or self.hasArt and "width" or self.iconVariant
        local popup = popover and popover:IsShown() and popover:ReviewDetails()
            or menu and menu:IsMenuOpen() and menu:ReviewDetails()
        local reading = tooltip and tooltip:IsShown() and tooltip:ReviewDetails()
        local panel = popup or reading
        return { width = frame:GetWidth(), height = frame:GetHeight(), value = self.value, state = faceState or state or "rest",
            cap = surface.cap, center = surface.center, rightCap = surface.rightCap, surface = surface,
            font = font, fontSize = fontSize, track = track,
            glow = glow and glow:IsShown() and glow:GetAlpha() or 0,
            glowPixels = glow and glow:GetWidth() * Theme.PixelsPerUnit(frame) or 0,
            glyph = C.InstrumentIconDetails(frame, icon, self.iconKey, self.iconVariant, reason),
            progress = amount, fillPath = fillPath, filled = filled, icon = icon:IsShown(),
            truncated = value:IsShown() and value:IsTruncated(), trim = surface.trim, marker = alert:IsShown(),
            pressed = state == "pressed", hover = state == "hover", dungeon = self.dungeon ~= nil,
            tooltipStrata = tooltip and tooltip:GetFrameStrata(),
            menuStrata = popup and popup.menuStrata, menuClips = popup and popup.truncatedRows,
            panelReadouts = popup and popup.readouts or reading and reading.readouts, panelActions = popup and popup.actions,
            panelClips = popup and popup.truncatedRows or reading and reading.truncatedRows,
            panelBounds = panel and panel.bounds, panelShell = panel and panel.shell, panelMaterial = panel and panel.material,
            tooltip = tooltip and tooltip:IsShown(), menu = popup ~= nil }
    end
    return cell
end

function D.CreateView(parent, ctx, options)
    options = options or {}
    local root = C.Frame(ctx or Theme.New(), "Frame", parent)
    ctx = ctx or R.QuietForged.Context(root)
    root:Hide()
    local view = { frame = root, cells = {} }
    local surfaces, dividers, active = {}, {}, {}
    local bar, dock, samples, presence, shown, inputSuspended, viewportOffset, edgeContact
    local placement, settingPlacement, worldPlacement
    local live = {}
    local function ContextCell(cell, still)
        live.over = HoverPresence(cell.presence) and (cell.over or cell.interactionPinned) or nil
        if not live.over and HoverPresence(cell.presence) and not cell.instance.presence then
            for _, sibling in pairs(active) do
                if sibling.instance.group == cell.instance.group and (sibling.over or sibling.interactionPinned) then
                    live.over = true
                    break
                end
            end
        end
        cell:Context(live, still)
        live.over = nil
    end
    local function PointerChanged(cell)
        if bar and HoverPresence(bar.presence) then
            view:SetContext(live.state, live.facts)
        else
            ContextCell(cell)
            local group = cell.instance.group
            if bar and bar.groupPresence and HoverPresence(bar.groupPresence[group]) then
                for _, sibling in pairs(active) do
                    if sibling ~= cell and sibling.instance.group == group and not sibling.instance.presence then ContextCell(sibling) end
                end
            end
        end
    end
    local function Stop(cell)
        if cell.stop then cell.stop(); cell.stop = nil end
        if cell.stopCoordinates then cell.stopCoordinates(); cell.stopCoordinates = nil end
        if cell.stopDungeon then cell.stopDungeon(); cell.stopDungeon = nil end
        cell.sample, cell.coordinates, cell.dungeon = nil, nil, nil
    end
    local function Start(cell)
        local node = cell.instance
        if not node then return end
        if options.review then
            cell.reviewSamples = samples
            cell.sample = samples and (samples[node.id] or samples[node.provider])
            cell.coordinates = node.coordinates and samples and samples.coordinates
            cell.dungeon = samples and (node.provider == "dungeon" and (samples.dungeonAvailable or samples.dungeon)
                or node.dungeon and samples.dungeon)
        elseif not cell.stop then
            local function Changed(sample)
                local before = cell.sample and cell.sample.data
                cell.sample = sample
                cell:Paint()
                cell:TransitionReading(before, sample and sample.data)
                cell:Pointer(cell.pointer)
                if cell.presence and cell.presence.mode == "relevant" then ContextCell(cell) end
            end
            cell.stop, cell.sample = D.Subscribe(node, Changed)
            local broker = R.Adventure and R.Adventure.Broker
            if (node.dungeon or node.provider == "dungeon") and not cell.stopDungeon and broker and broker.ObserveTracker then
                cell.stopDungeon = broker.ObserveTracker(function(data)
                    cell.dungeon = data
                    cell:Paint()
                    if cell.presence and cell.presence.mode == "relevant" then ContextCell(cell) end
                end, node.provider == "dungeon")
            end
            if node.coordinates and not cell.stopCoordinates then
                local function ChangedCoordinates(sample) cell.coordinates = sample; cell:Paint() end
                cell.stopCoordinates, cell.coordinates = D.Subscribe(coordinateProvider, ChangedCoordinates)
            end
        end
        cell:Paint()
        if options.review and cell.sample and cell.sample.interaction then
            if cell.sample.interaction == "rest" then cell:Review("pressed") end
            cell:Review(cell.sample.interaction)
        end
    end
    local function Layout()
        if settingPlacement or Locked() or not bar or root:GetWidth() <= 0 or root:GetHeight() <= 0 then return end
        local layout = placement and D.Layout.PlanPlacement(bar, placement, DEFAULT)
            or D.Layout.Plan(bar, root:GetWidth(), root:GetHeight(), DEFAULT, Theme.PixelsPerUnit(root),
            options.hud and UIParent:GetWidth(), dock, viewportOffset)
        view.layout = layout
        for index, rect in ipairs(layout.shells) do
            local frame = surfaces[index]
            if not frame then
                frame = C.Frame(ctx, "Frame", root)
                frame.face = C.InstrumentSurface(ctx, frame)
                surfaces[index] = frame
            end
            local edge = edgeContact and index == 1 and bar.arrangement == "continuous" and not rect.vertical and dock
            if edge then
                rect.h = Theme.SnapLength(rect.h, placement and placement.ppu or Theme.PixelsPerUnit(root))
                rect.y = edge == "top" and 0 or root:GetHeight() - rect.h
            end
            Place(frame, root, rect)
            if options.hud then frame:SetFrameStrata("BACKGROUND") end
            frame:SetFrameLevel(root:GetFrameLevel())
            frame.face:Set(rect.kind, rect.style, rect.centerWidth, rect.flipped, rect.flat, rect.terminals,
                rect.centerShift, edge, placement and placement.ppu)
            frame:Show()
        end
        for index = #layout.shells + 1, #surfaces do surfaces[index]:Hide() end
        for index, rect in ipairs(layout.dividers) do
            local frame = dividers[index]
            if not frame then
                frame = C.Frame(ctx, "Frame", root)
                frame.art = C.InstrumentDivider(ctx, frame)
                dividers[index] = frame
            end
            Place(frame, root, rect)
            frame:Show()
        end
        for index = #layout.dividers + 1, #dividers do dividers[index]:Hide() end
        for index, instance in ipairs(bar.instances) do
            local rect = layout.nodes[instance.id]
            local cell = view.cells[index]
            if rect then
                if not cell then
                    cell = Cell(ctx, root, options.review, options.hud and PointerChanged, options.capture)
                    view.cells[index] = cell
                end
                if cell.instance ~= instance then Stop(cell) end
                cell.presence = D.InstrumentPresence(bar, instance)
                cell.inputSuspended = inputSuspended
                cell.frame:SetFrameLevel(root:GetFrameLevel() + (rect.kind == "centerpiece" and 3 or 2))
                cell:Layout(instance, rect)
                cell:Pointer(shown and (presence or 1) > 0)
                if shown then Start(cell) end
                if options.hud then ContextCell(cell, true) end
                active[instance.id] = cell
            elseif cell then
                Stop(cell); cell.frame:Hide()
            end
        end
        for index, cell in pairs(view.cells) do
            if index > #bar.instances then Stop(cell); cell.frame:Hide() end
        end
        for id, cell in pairs(active) do
            if not layout.nodes[id] or cell.instance.id ~= id then active[id] = nil end
        end
    end
    local function Show()
        shown = true
        if Locked() then
            for _, cell in pairs(active) do cell:Pointer((presence or 1) > 0); Start(cell) end
        else Layout() end
    end
    local function Hide()
        shown = false
        for _, cell in pairs(active) do cell:Pointer(false); Stop(cell) end
    end
    root:HookScript("OnShow", Show)
    root:HookScript("OnHide", Hide)
    root:HookScript("OnSizeChanged", Layout)
    local function SetRootPointer()
        if options.hud and root.SetMouseMotionEnabled and not Locked() then
            local reveal = not inputSuspended and bar and HoverPresence(bar.presence) or false
            root:EnableMouse(reveal)
            root:SetMouseClickEnabled(false)
            root:SetMouseMotionEnabled(reveal)
        end
    end
    function view:SetInputSuspended(suspended)
        inputSuspended = suspended or nil
        SetRootPointer()
        for _, cell in pairs(active) do
            cell.inputSuspended = inputSuspended
            cell:Pointer(cell.pointer)
        end
    end
    function view:SetBar(nextBar)
        bar = nextBar
        SetRootPointer()
        Layout()
    end
    function view:SetPlacement(nextBar, place, world)
        bar, placement, worldPlacement = nextBar, place, world
        dock, viewportOffset, edgeContact = place.dock, place.shift, place.edge
        settingPlacement = true
        root:SetSize(place.width, place.height)
        settingPlacement = nil
        SetRootPointer()
        Layout()
    end
    function view:SetDock(nextDock, offset, flushEdge)
        if not placement and dock == nextDock and viewportOffset == offset and edgeContact == flushEdge then return end
        placement = nil
        dock, viewportOffset, edgeContact = nextDock, offset, flushEdge
        Layout()
    end
    function view:SetSamples(nextSamples)
        if options.review then samples = nextSamples; if shown then for _, cell in pairs(active) do Start(cell) end end end
    end
    function view:Find(id) return active[id] end
    function view:CloseInteractions()
        for _, cell in pairs(active) do cell:CloseInteractions() end
    end
    function view:RefreshInteractionBounds()
        for _, cell in pairs(active) do cell:Pointer(cell.pointer) end
    end
    local fade = ctx:Fader(root, function(alpha)
        root:SetAlpha(alpha)
        local enabled = alpha > 0
        if enabled ~= ((presence or 1) > 0) then
            for _, cell in pairs(active) do cell:Pointer(shown and enabled) end
        end
        presence = alpha
    end, 1)
    function view:Presence(policy, live, still)
        local alpha = R.Experience.Presence.Alpha(policy, live)
        if still then fade:Set(alpha) else ctx:Motion(fade, alpha, "hover") end
    end
    local targetAlpha
    function view:SetContext(state, facts, still)
        live.state, live.facts, live.combat = state, facts, state and state.combat
        if bar and HoverPresence(bar.presence) then
            live.over = root:IsMouseOver()
            if not live.over then
                for _, cell in pairs(active) do
                    if cell.interactionPinned then live.over = true; break end
                end
            end
        end
        local alpha = D.ContextAlpha(bar and bar.presence, live)
        live.over = nil
        if still or alpha ~= targetAlpha then
            targetAlpha = alpha
            if still then fade:Set(alpha) else ctx:Motion(fade, alpha, "hover") end
        end
        for _, cell in pairs(active) do ContextCell(cell, still) end
    end
    if options.hud then
        local function Reveal()
            if shown and bar and HoverPresence(bar.presence) then view:SetContext(live.state, live.facts) end
        end
        root:HookScript("OnEnter", Reveal)
        root:HookScript("OnLeave", Reveal)
    end
    function view:Geometry() return view.layout end
    function view:AnchorMeasurements()
        if not (placement and view.layout and view.layout.anchors) then return end
        local vertical = bar.orientation == "vertical"
        local origin = vertical and placement.top or placement.left
        local rootEdge = vertical and root:GetTop() or root:GetLeft()
        if not rootEdge then return end
        local renderedOrigin, scale = origin, 1
        if worldPlacement then
            scale = root:GetEffectiveScale() / UIParent:GetEffectiveScale()
            renderedOrigin = vertical and UIParent:GetTop() - rootEdge * scale or rootEdge * scale - UIParent:GetLeft()
        end
        local rows = {}
        for _, anchor in ipairs(view.layout.anchors) do
            local first, last = active[anchor.first], active[anchor.last]
            local a, b
            if first and last then
                if vertical then
                    local top, bottom = first.frame:GetTop(), last.frame:GetBottom()
                    if top and bottom then a, b = rootEdge - top, rootEdge - bottom end
                else
                    local left, right = first.frame:GetLeft(), last.frame:GetRight()
                    if left and right then a, b = left - rootEdge, right - rootEdge end
                    if anchor.key == "centerpiece" and surfaces[1] then
                        local center = surfaces[1].face:ConnectedCenter()
                        if center then a, b = center - rootEdge, center - rootEdge end
                    end
                end
            end
            rows[#rows + 1] = { key = anchor.key, percent = anchor.percent, offset = anchor.offset,
                requested = (origin + anchor.requested) * placement.ppu, resolved = (origin + anchor.resolved) * placement.ppu,
                actual = a and (renderedOrigin + (a + (b - a) * anchor.fraction) * scale) * placement.ppu }
        end
        return rows
    end
    function view:Surface(index)
        local shell = surfaces[index]
        if shell and shell:IsShown() then return shell.face:Details() end
    end
    return view
end
