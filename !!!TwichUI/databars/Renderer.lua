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
    coordinates = "location", xp = "xp", watched_reputation = "reputation", hearthstone = "hearth",
    mail = "mail", social = "social", friends = "social", guild = "social", micromenu = "micromenu",
    launcher = "launcher", module_launcher = "launcher", micro_menu = "micromenu", dungeon = "dungeon",
}
local coordinateProvider = { provider = "coordinates" }
local function Compact(provider, data, validity, text)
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
    if provider == "local_clock" or provider == "server_clock" then return ("%02d:%02d"):format(data.hour, data.minute) end
    if provider == "bags" then return ("%d/%d"):format(data.amount, data.total) end
    if provider == "item_quantity" or provider == "currency" then return tostring(data.amount) end
    if provider == "xp" or provider == "watched_reputation" then
        return data.capped and "Max" or ("%d%%"):format(math.floor(100 * data.amount / data.total))
    end
end

local function DungeonText(data)
    if not data then return end
    local progress = data.required > 0 and ("%d / %d · "):format(data.killed, data.required) or ""
    return data.name .. " · " .. progress .. data.time, progress .. data.time
end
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
    if cell.dungeon then return DungeonText(cell.dungeon) end
    local sample = cell.sample
    local data = sample and sample.data
    if not data then
        if sample and sample.reason == "no-watched-faction" then return "No watched faction." end
        if sample and sample.reason == "no-durable-equipment" then return "No durable equipment." end
        return cell.fullValue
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
    return cell.fullValue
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
    local light, statusLight, divider, progress, satinTrack, customTrack
    local state, tooltip, menu, art, artSize, artTint, faceState

    local function Inset()
        local kind, style = cell.rect.kind, cell.rect.style
        local caps = cell.rect.shoulder or (kind == "bare" or kind == "rail") and 0
            or frame:GetHeight() * (kind == "ribbon" and .42 or .25)
        return caps + style.padding
    end
    local function PositionContent(showIcon, showAlert, showProgress)
        local style = cell.rect.style
        local inset = Inset()
        local y = showProgress and progress:GetHeight() / 2 or 0
        local offset = inset
        local shift = showProgress and 0 or cell.extra
        icon:ClearAllPoints(); alert:ClearAllPoints(); value:ClearAllPoints()
        if showIcon then
            icon:SetSize(style.iconSize, style.iconSize)
            if cell.instance.display == "icon" then icon:SetPoint("CENTER", frame, "CENTER", 0, y)
            else icon:SetPoint("LEFT", frame, "LEFT", inset + shift, 0) end
            offset = offset + style.iconSize + style.spacing
        end
        local alertWidth = showAlert and alert:GetWidth() + style.spacing or 0
        if showAlert then alert:SetPoint("RIGHT", frame, "RIGHT", -inset - (style.alignment == "CENTER" and shift or 0), y) end
        local labelInset = showProgress and style.alignment == "CENTER" and (offset - inset) / 2 or 0
        value:SetPoint("LEFT", frame, "LEFT", offset - labelInset, y)
        value:SetWidth(math.max(1, frame:GetWidth() - offset - inset - alertWidth))
        if showProgress then
            progress:ClearAllPoints()
            local bottom = math.floor((frame:GetHeight() - progress:GetHeight() - cell.fontHeight) / 2)
            progress:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", offset, bottom)
            progress:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, bottom)
        end
    end

    function cell:Paint()
        local instance, rect, sample = self.instance, self.rect, self.sample
        if not instance or not rect or instance.provider == "separator" or instance.provider == "spacer" then return end
        local style, data = rect.style, sample and sample.data
        local rawState = Severity(instance.provider, sample and sample.status == "ready" and data)
        local display = rawState and instance.provider == "bags" and not instance.format and condensedBags
        local text, validity, nativeIcon = D.Present(display or instance, sample)
        local base, short, condensed = text or ""
        if self.dungeon then
            text, short = DungeonText(self.dungeon)
            condensed = text:gsub("(%d) / (%d)", "%1/%2")
            base, validity, nativeIcon = self.dungeon.name, "ready", "dungeon"
        elseif self.coordinates and self.coordinates.status == "ready" and validity == "ready" then
            text = base .. "  ·  " .. D.Present(coordinateProvider, self.coordinates)
        end
        self.fullValue = text or base
        local fallback = self.dungeon and "dungeon" or fallbackIcons[instance.provider]
        if instance.provider == "hearthstone" and not nativeIcon and C_Item and C_Item.GetItemIconByID then
            nativeIcon = D.Whole(C_Item.GetItemIconByID(6948), 1, 2147483647)
        end
        local nextArt = instance.display ~= "text" and (style.icon or nativeIcon or fallback) or nil
        local nextState = validity == "ready" and (rawState or (review and sample and sample.cue)) or nil
        local color = nextState == "critical" and "error" or nextState == "warning" and "warning"
            or validity ~= "ready" and "supportText" or "bodyText"
        local showText = instance.display ~= "icon" or not nextArt or nextArt == "off" or validity ~= "ready"
        local percent = data and validity == "ready" and rect.kind == "ribbon"
            and (data.capped and 100 or data.total and data.total > 0 and data.amount and 100 * data.amount / data.total)
        if nextArt ~= art or style.iconSize ~= artSize or style.iconTint ~= artTint or self.geometry ~= rect then
            self.iconKey, self.iconVariant = C.PaintInstrumentIcon(ctx, frame, icon, nextArt, style.iconSize,
                style.iconTint, nextArt and fallback, style.iconFinish)
            art, artSize, artTint = nextArt, style.iconSize, style.iconTint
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
        local budget = rect.w - 2 * Inset() - (alertShown and alert:GetWidth() + style.spacing or 0) - 2
        local iconWidth = iconShown and style.iconSize + style.spacing or 0
        local function Fits(candidate, width)
            if not candidate or candidate == "" then return false end
            value:SetWidth(math.max(1, width + 2))
            value:SetText(Plain(candidate))
            return C.TextWidth(value) <= width and not value:IsTruncated()
        end
        if showText then
            local available = budget - iconWidth
            if not Fits(text, available) and not Fits(condensed, available)
                and not (base ~= text and Fits(base, available)) then
                short = short or Compact(instance.provider, data, validity, base)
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
        if not light and phase == "rest" then state = phase; return end
        if not light then light, cell.hoverLight = C.InstrumentIllumination(ctx, frame, icon, alert) end
        state = phase
        light(phase, still)
    end
    local function Tooltip()
        if Locked() or not CanInteract() or cell.instance.tooltip == "off" then return false end
        if not tooltip then
            tooltip = C.Tooltip(ctx, frame, {
                width = 218, canOpen = function()
                    return not Locked() and CanInteract() and cell.instance.tooltip ~= "off" and (not menu or not menu:IsMenuOpen())
                end,
                title = function()
                    if cell.dungeon then return "Dungeon Tracker" end
                    local provider = D.providers[cell.instance.provider]
                    return provider and provider.label or "Instrument"
                end,
                text = function() return Plain(cell.instance.tooltip == "compact" and cell.value or Details(cell)) end,
                secondary = function()
                    if cell.instance.provider == "money" then return review and "Gold Ledger · Preview" or "Click to open Gold Ledger." end
                end,
            })
        end
        return tooltip:Open()
    end
    local function Menu()
        if Locked() then return false end
        if tooltip then tooltip:Close() end
        if not menu then
            menu = C.ContextMenu(ctx, frame, 232, {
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
        if statusLight then statusLight("dormant", true); faceState = nil end
        if tooltip then tooltip:Close() end
        if menu then menu:CloseMenu() end
    end)

    function cell:Layout(instance, rect)
        self.instance, self.rect = instance, rect
        if self.pointer and light then Hover("rest", true) end
        Place(frame, root, rect)
        self.face:Set(rect.housed and "bare" or rect.kind, rect.style)
        local separator = instance.provider == "separator"
        if separator and not divider then divider = C.InstrumentDivider(ctx, frame) end
        if divider then divider:SetShown(separator) end
        if separator or instance.provider == "spacer" then
            value:Hide(); alert:Hide(); icon:Hide()
            if progress then progress:Hide() end
            art, artSize, self.hasArt = nil, nil, false
            if statusLight then statusLight("dormant", true); faceState = nil end
        else self:Paint() end
        frame:Show()
    end
    function cell:Review(stateWanted)
        if not review then return end
        if stateWanted == "tooltip" then Hover("hover", true); return Tooltip() end
        if stateWanted == "menu" then Hover("hover", true); return Menu() end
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
        local popup = menu and menu:IsMenuOpen() and menu:ReviewDetails()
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
        if cell.stopDungeon then cell.stopDungeon(); cell.stopDungeon = nil end
        cell.sample, cell.coordinates, cell.dungeon = nil, nil, nil
    end
    local function Start(cell)
        local node = cell.instance
        if not node then return end
        if options.review then
            cell.sample = samples and (samples[node.id] or samples[node.provider])
            cell.coordinates = node.coordinates and samples and samples.coordinates
            cell.dungeon = node.dungeon and samples and samples.dungeon
        elseif not cell.stop then
            local function Changed(sample) cell.sample = sample; cell:Paint() end
            cell.stop, cell.sample = D.Subscribe(node, Changed)
            local broker = R.Adventure and R.Adventure.Broker
            if node.dungeon and not cell.stopDungeon and broker and broker.ObserveTracker then
                cell.stopDungeon = broker.ObserveTracker(function(data) cell.dungeon = data; cell:Paint() end)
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
        if Locked() or not bar or root:GetWidth() <= 0 or root:GetHeight() <= 0 then return end
        local layout = D.Layout.Plan(bar, root:GetWidth(), root:GetHeight(), DEFAULT, Theme.PixelsPerUnit(root),
            options.hud and UIParent:GetWidth())
        view.layout = layout
        for index, rect in ipairs(layout.shells) do
            local frame = surfaces[index]
            if not frame then
                frame = C.Frame(ctx, "Frame", root)
                frame.face = C.InstrumentSurface(ctx, frame)
                surfaces[index] = frame
            end
            Place(frame, root, rect)
            if options.hud then frame:SetFrameStrata("BACKGROUND") end
            frame:SetFrameLevel(root:GetFrameLevel())
            frame.face:Set(rect.kind, rect.style, rect.centerWidth)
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
    function view:Surface(index)
        local shell = surfaces[index]
        if shell and shell:IsShown() then return shell.face:Details() end
    end
    return view
end
