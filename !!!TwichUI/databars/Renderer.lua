-- The same frame factory serves live HUD roots and isolated Design Studio specimens.
-- Live updates repaint values only. Geometry is solved when a layout or its available size changes.
local R = TwichUI
local D = R.Databars
local C, Theme = R.DesignComponents, R.DesignTheme
local DEFAULT = C.InstrumentStyle
local fallbackIcons = {
    money = "coins", currency = "currency", item_quantity = "magicInventory", bags = "magicInventory",
    durability = "gearComparison", fps = "fps", home_latency = "latency", world_latency = "latency",
    local_clock = "clock", server_clock = "clock", zone = "navigation", subzone = "navigation",
    coordinates = "navigation", xp = "xp", watched_reputation = "workspaceAdventure",
}
local coordinateProvider = { provider = "coordinates" }
local condensedGold = { provider = "money", format = "whole_gold" }
local condensedBags = { provider = "bags", format = "compact" }

local function Locked() return InCombatLockdown and InCombatLockdown() end

local function Plain(text)
    return text and text:gsub("[%c]", function(c) return c == "\n" and c or " " end):gsub("|", "||")
end

local function Place(frame, parent, rect)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    frame:SetSize(rect.w, rect.h)
end

local function Severity(provider, data)
    if not data then return end
    if provider == "durability" and data.lowest then
        if data.lowest <= 10 then return "critical" end
        if data.lowest <= 30 then return "warning" end
    elseif provider == "bags" and data.free then
        if data.free <= 1 then return "critical" end
        if data.free <= 4 then return "warning" end
    end
end

local function Details(cell)
    local sample = cell.sample
    local data = sample and sample.data
    if not data then
        if sample and sample.reason == "no-watched-faction" then return "No watched faction." end
        if sample and sample.reason == "no-durable-equipment" then return "No durable equipment." end
        return cell.value
    end
    local p = cell.instance.provider
    if p == "money" then return D.Present({ provider = p }, sample) end
    if p == "bags" then return ("%d free of %d slots"):format(data.free, data.total) end
    if p == "durability" then return ("Lowest %d%%\nWeighted %d%%"):format(data.lowest, 100 * data.amount / data.total) end
    if p == "item_quantity" then return ("%s\n%d carried"):format(data.name, data.amount) end
    if p == "currency" and data.cap and data.capAmount then
        return ("%s: %d\nCap progress: %d / %d"):format(data.name, data.amount, data.capAmount, data.cap)
    end
    if p == "home_latency" or p == "world_latency" then
        local a, b = D.Present({ provider = "home_latency" }, sample), D.Present({ provider = "world_latency" }, sample)
        return "Home " .. a .. "\nWorld " .. b
    end
    if p == "xp" and data.total then
        local amount = ("%d / %d XP"):format(data.amount, data.total)
        return data.rested and (amount .. ("\n%d rested XP"):format(data.rested)) or amount
    end
    if p == "watched_reputation" and data.total then
        return ("%s\n%d / %d"):format(data.rank or data.name, data.amount, data.total)
    end
    return cell.value
end

local function OpenGold(review)
    if not review and not Locked() and R.OpenSettings then R:OpenSettings("goldLedger") end
end

local function Cell(ctx, root, review)
    local frame = C.Frame(ctx, "Button", root)
    frame:Hide()
    local cell = { frame = frame, face = C.InstrumentSurface(ctx, frame) }
    local value, formatText = C.InstrumentText(ctx, frame)
    local icon = frame:CreateTexture(nil, "ARTWORK", nil, 2)
    local alert = C.StatusIcon(ctx, frame, "warning", 11)
    alert:Hide()
    local light, divider, progress
    local state, tooltip, menu, art, artSize, artTint, faceState

    local function Inset()
        local kind, style = cell.rect.kind, cell.rect.style
        local caps = kind == "bare" and 0 or frame:GetHeight() / 2
        return caps + style.padding
    end
    local function PositionContent(showIcon, showAlert, showProgress)
        local style = cell.rect.style
        local inset = Inset()
        local y = showProgress and 3 or 0
        local offset = inset
        icon:ClearAllPoints(); alert:ClearAllPoints(); value:ClearAllPoints()
        if showIcon then
            icon:SetSize(style.iconSize, style.iconSize)
            if cell.instance.display == "icon" then icon:SetPoint("CENTER", frame, "CENTER", 0, y)
            else icon:SetPoint("LEFT", frame, "LEFT", inset, y) end
            offset = offset + style.iconSize + style.spacing
        end
        local alertWidth = showAlert and alert:GetWidth() + style.spacing or 0
        if showAlert then alert:SetPoint("RIGHT", frame, "RIGHT", -inset, y) end
        value:SetPoint("LEFT", frame, "LEFT", offset, y)
        value:SetPoint("RIGHT", frame, "RIGHT", -math.min(inset + alertWidth, math.max(1, frame:GetWidth() - offset - 1)), y)
        if progress then
            progress:ClearAllPoints()
            progress:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", inset, 4)
            progress:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, 4)
        end
    end

    function cell:Paint()
        local instance, rect, sample = self.instance, self.rect, self.sample
        if not instance or not rect or instance.provider == "separator" or instance.provider == "spacer" then return end
        local style, data = rect.style, sample and sample.data
        local rawState = Severity(instance.provider, sample and sample.status == "ready" and data)
        local display = rawState and instance.provider == "bags" and not instance.format and condensedBags or self.displayInstance
        local text, validity, nativeIcon = D.Present(display or instance, sample)
        if rect.w >= 192 and self.coordinates and self.coordinates.status == "ready" and validity == "ready" then
            text = text .. "  ·  " .. D.Present(coordinateProvider, self.coordinates)
        end
        local nextArt = instance.display ~= "text" and (style.icon or nativeIcon or fallbackIcons[instance.provider]) or nil
        local nextState = validity == "ready" and rawState or nil
        local color = nextState == "critical" and "error" or nextState == "warning" and "warning"
            or validity ~= "ready" and "supportText" or "bodyText"
        local showText = instance.display ~= "icon" or not nextArt or nextArt == "off" or validity ~= "ready"
        local percent = data and validity == "ready" and rect.kind == "ribbon"
            and (data.capped and 100 or data.total and data.total > 0 and data.amount and 100 * data.amount / data.total)
        if nextArt ~= art or style.iconSize ~= artSize or style.iconTint ~= artTint then
            C.PaintInstrumentIcon(ctx, frame, icon, nextArt, style.iconSize, style.iconTint)
            art, artSize, artTint = nextArt, style.iconSize, style.iconTint
        end
        local iconShown = icon:IsShown()
        local alertShown = nextState ~= nil
        if alertShown and nextState ~= faceState then alert:SetStatus(nextState == "critical" and "failure" or "warning") end
        if percent then
            if not progress then progress = C.InstrumentProgress(ctx, frame) end
            progress:Paint(math.min(100, math.max(0, percent)), style.fill, instance.provider)
        end
        if progress then progress:SetShown(percent ~= nil and percent ~= false) end
        alert:SetShown(alertShown)
        self.face:SetState(nextState)
        faceState = nextState
        if style ~= self.textStyle or color ~= self.textColor then
            formatText(style, color)
            self.textStyle, self.textColor = style, color
        end
        if self.value ~= text then self.value = text; value:SetText(Plain(text) or "") end
        value:SetShown(showText)
        local geometry = self.geometry
        local hasProgress = type(percent) == "number"
        if geometry ~= rect or self.iconShown ~= iconShown or self.alertShown ~= alertShown or self.hasProgress ~= hasProgress then
            PositionContent(iconShown, alertShown, hasProgress)
            self.geometry, self.iconShown, self.alertShown, self.hasProgress = rect, iconShown, alertShown, hasProgress
        end
        if tooltip and tooltip:IsShown() then
            if Locked() then tooltip:Close() else tooltip:Open() end
        end
    end

    local function CanInteract()
        return cell.pointer and cell.instance and cell.instance.provider ~= "separator" and cell.instance.provider ~= "spacer"
    end
    function cell:Pointer(enabled)
        self.pointer = enabled
        local interact = CanInteract()
        local click = interact and self.instance.provider == "money"
        if not Locked() then
            frame:EnableMouse(interact and (click or self.instance.tooltip ~= "off") or false)
            if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(click == true) end
            if frame.SetMouseMotionEnabled then
                frame:SetMouseMotionEnabled(interact and (click or self.instance.tooltip ~= "off") or false)
            end
        end
        if not interact then
            if tooltip then tooltip:Close() end
            if menu then menu:CloseMenu() end
        end
    end

    local function Hover(phase, still)
        if not light then light = C.InstrumentIllumination(ctx, frame, review) end
        state = phase
        light(phase, still)
    end
    local function Tooltip()
        if Locked() or not CanInteract() or cell.instance.tooltip == "off" then return false end
        if not tooltip then
            tooltip = C.Tooltip(ctx, frame, {
                width = 218, canOpen = function()
                    return CanInteract() and cell.instance.tooltip ~= "off" and (not menu or not menu:IsMenuOpen())
                end,
                title = function()
                    local provider = D.providers[cell.instance.provider]
                    return provider and provider.label or "Instrument"
                end,
                text = function() return Plain(cell.instance.tooltip == "compact" and cell.value or Details(cell)) end,
                secondary = function()
                    if cell.instance.provider == "money" then return "Click to open Gold Ledger." end
                end,
            })
        end
        return tooltip:Open()
    end
    local function Menu()
        if Locked() then return false end
        if tooltip then tooltip:Close() end
        if not menu then
            menu = C.ContextMenu(ctx, frame, 190, {
                { label = "Open Gold Ledger", action = function() OpenGold(review) end },
            })
        end
        menu:OpenMenu()
        return menu:IsMenuOpen()
    end
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame:SetScript("OnClick", function(_, button)
        if not CanInteract() or cell.instance.provider ~= "money" then return end
        if button == "RightButton" then Menu() else OpenGold(review) end
    end)
    frame:SetScript("OnEnter", function() if CanInteract() then Hover("hover"); Tooltip() end end)
    frame:SetScript("OnLeave", function() if light then Hover("rest") end end)
    frame:SetScript("OnMouseDown", function() if CanInteract() and cell.instance.provider == "money" then Hover("pressed") end end)
    frame:SetScript("OnMouseUp", function()
        if state == "pressed" then Hover(frame:IsMouseOver() and "hover" or "rest") end
    end)
    frame:HookScript("OnHide", function()
        if light then Hover("rest", true) end
        if tooltip then tooltip:Close() end
        if menu then menu:CloseMenu() end
    end)

    function cell:Layout(instance, rect)
        self.instance, self.rect = instance, rect
        local scale = (rect.style.fontSize or 13) / 13
        self.displayInstance = nil
        if instance.provider == "money" and instance.format == "compact" and rect.w < 95 * scale then
            self.displayInstance = condensedGold
        elseif instance.provider == "bags" and not instance.format and rect.w < 75 * scale then
            self.displayInstance = condensedBags
        end
        Place(frame, root, rect)
        self.face:Set(rect.kind, rect.style, rect.h, false)
        local separator = instance.provider == "separator"
        if separator and not divider then divider = C.InstrumentDivider(ctx, frame) end
        if divider then divider:SetShown(separator) end
        if separator or instance.provider == "spacer" then
            value:Hide(); alert:Hide(); icon:Hide()
            if progress then progress:Hide() end
            art, artSize = nil, nil
        else self:Paint() end
        frame:Show()
    end
    function cell:Review(stateWanted)
        if not review then return end
        if stateWanted == "tooltip" then Hover("hover", true); return Tooltip() end
        if stateWanted == "menu" then Hover("hover", true); return Menu() end
        Hover(stateWanted, true)
    end
    function cell:ReviewDetails()
        local left, center, right = self.face:Cap()
        return { width = frame:GetWidth(), height = frame:GetHeight(), value = self.value, state = faceState or state or "rest",
            cap = left and left:GetWidth(), center = center and center:GetWidth(), rightCap = right and right:GetWidth(),
            progress = progress and progress:IsShown() and progress.value, icon = icon:IsShown(),
            tooltip = tooltip and tooltip:IsShown(), menu = menu and menu:IsMenuOpen() }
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
    local bar, samples, presence, shown
    local function Stop(cell)
        if cell.stop then cell.stop(); cell.stop = nil end
        if cell.stopCoordinates then cell.stopCoordinates(); cell.stopCoordinates = nil end
        cell.sample, cell.coordinates = nil, nil
    end
    local function Start(cell)
        local node = cell.instance
        if not node then return end
        if options.review then
            cell.sample = samples and (samples[node.id] or samples[node.provider])
            cell.coordinates = node.coordinates and samples and samples.coordinates
        elseif not cell.stop then
            local function Changed(sample) cell.sample = sample; cell:Paint() end
            cell.stop, cell.sample = D.Subscribe(node, Changed)
            if node.coordinates then
                local function ChangedCoordinates(sample) cell.coordinates = sample; cell:Paint() end
                cell.stopCoordinates, cell.coordinates = D.Subscribe(coordinateProvider, ChangedCoordinates)
            end
        end
        cell:Paint()
    end
    local function Layout()
        if Locked() or not bar or root:GetWidth() <= 0 or root:GetHeight() <= 0 then return end
        local layout = D.Layout.Plan(bar, root:GetWidth(), root:GetHeight(), DEFAULT)
        view.layout = layout
        for index, rect in ipairs(layout.shells) do
            local frame = surfaces[index]
            if not frame then
                frame = C.Frame(ctx, "Frame", root)
                frame.face = C.InstrumentSurface(ctx, frame)
                surfaces[index] = frame
            end
            Place(frame, root, rect)
            frame:SetFrameLevel(root:GetFrameLevel())
            frame.face:Set(rect.kind, rect.style, rect.vertical and rect.w or rect.h, rect.vertical)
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
            if rect.vertical then frame.art:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
            else frame.art:SetTexCoord(0, 1, 0, 1) end
            frame:Show()
        end
        for index = #layout.dividers + 1, #dividers do dividers[index]:Hide() end
        for index, instance in ipairs(bar.instances) do
            local rect = layout.nodes[instance.id]
            local cell = view.cells[index]
            if rect then
                if not cell then cell = Cell(ctx, root, options.review); view.cells[index] = cell end
                if cell.instance ~= instance then Stop(cell) end
                cell.frame:SetFrameLevel(root:GetFrameLevel() + (rect.kind == "centerpiece" and 3 or 2))
                cell:Layout(instance, rect)
                cell:Pointer(shown and (presence or 1) > 0)
                if shown then Start(cell) end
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
    function view:SetBar(nextBar) bar = nextBar; Layout() end
    function view:SetSamples(nextSamples)
        if options.review then samples = nextSamples; if shown then for _, cell in pairs(active) do Start(cell) end end end
    end
    function view:Find(id) return active[id] end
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
    function view:Geometry() return view.layout end
    return view
end
