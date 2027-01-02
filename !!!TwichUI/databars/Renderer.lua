-- The same frame factory serves live HUD roots and isolated Design Studio specimens.
-- Only content-sized readings queue a new layout when their measured width changes.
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
local metricIcons = { boss = "forged_boss_progress", clock = "forged_elapsed_time", death = "forged_death_count", honor = "forged_honor_earned" }
local function MetricArt(metric, size)
    local key = C.SupplementalGlyph(metricIcons[metric], size)
    return key and Theme.Asset(key)
end
local awakeningColors = {
    world = { .86, .72, .49 }, city = { .94, .82, .60 }, dungeon = { .91, .67, .33 },
    raid = { .91, .60, .34 }, encounter = { .91, .60, .34 }, activity = { .55, .72, .76 },
}
local forgeColors = {
    world = { .867, .706, .502 }, city = { .910, .827, .647 }, dungeon = { .851, .620, .341 },
    raid = { .867, .529, .235 }, encounter = { .773, .482, .322 }, activity = { .510, .714, .788 },
}
local coordinateProvider = { provider = "coordinates" }
local function Compact(provider, data, validity, text, format, coinSuffixes)
    if validity ~= "ready" then
        if validity == "restricted" then return "Locked" end
        return validity == "loading" and "Wait" or "N/A"
    end
    if not data then return end
    if provider == "money" then
        local suffix = coinSuffixes or D.MoneyLetters
        local gold = math.floor(data.copper / 10000)
        if gold >= 1000000 then return ("%.1fM %s"):format(math.floor(gold / 100000) / 10, suffix.gold) end
        if gold >= 10000 then return ("%dk %s"):format(math.floor(gold / 1000), suffix.gold) end
        if gold > 0 then return gold .. suffix.gold end
        return data.copper .. suffix.copper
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
    if provider == "currency" and data.cap then return ("%d/%d"):format(data.amount, data.cap) end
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

local function Cell(ctx, root, review, contextChanged, capture, research)
    local frame = C.Frame(ctx, "Button", root)
    frame:Hide()
    local cell = { frame = frame, face = C.InstrumentSurface(ctx, frame) }
    local value, formatText = C.InstrumentText(ctx, frame)
    local valueOverlay
    local icon = frame:CreateTexture(nil, "ARTWORK", nil, 2)
    local alert = C.StatusIcon(ctx, frame, "warning", 11)
    alert:Hide()
    local light, statusLight, divider, progress, satinTrack, customTrack
    local state, tooltip, menu, details, popover, copy, art, artSize, artTint, faceState
    local alpha = 1
    local cellFade = ctx:Fader(frame, function(value)
        frame:SetAlpha(value)
        local changed = (alpha > 0) ~= (value > 0)
        alpha = value
        if changed and cell.Pointer then cell:Pointer(cell.pointer) end
    end, 1)
    local extraStops, extraSamples = {}, {}
    local secure, UpdateSecure, RefreshInteractions, OpenReadout, Invoke, CoverRows, Click, Leave, Down, Up
    local citySearch, popoverConfig, AnimateSearch, navStop
    -- Boss health sits in its own text. The game hides the number from addons, so it goes straight from the API
    -- to the font string: never compared, joined or measured.
    local health, formatHealth, healthTicker, healthReserve

    local function ReadHealth()
        if not (UnitExists and UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100) then return end
        for i = 1, 5 do
            local unit = "boss" .. i
            local exists = UnitExists(unit)
            if not (issecretvalue and issecretvalue(exists)) and exists then
                health:SetFormattedText("%.0f%%", UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
                return true
            end
        end
    end
    local function StopHealth()
        if healthTicker then healthTicker:Cancel(); healthTicker = nil end
        if health then health:Hide() end
    end
    local function HealthTick()
        if not healthReserve or not frame:IsVisible() then return StopHealth() end
        health:SetShown(ReadHealth() == true)
    end
    local function ShowHealth(data, style, color)
        local wanted = data and data.bossHealth and cell.instance.provider == "adaptive_centerpiece"
        if not wanted then healthReserve = nil; StopHealth(); return end
        if not health then health, formatHealth = C.InstrumentText(ctx, frame) end
        formatHealth(style, color)
        health:SetJustifyH("RIGHT")
        healthReserve = math.ceil((style.fontSize or 13) * 3)
        health:SetWidth(healthReserve)
        if data.healthSample then
            if healthTicker then healthTicker:Cancel(); healthTicker = nil end
            health:SetFormattedText("%.0f%%", data.healthSample); health:Show()
        else
            health:SetShown(ReadHealth() == true)
            if not healthTicker and C_Timer and C_Timer.NewTicker then healthTicker = C_Timer.NewTicker(.2, HealthTick) end
        end
    end

    -- The Undermine Real coin: it turns once, rests face up, and turns again. Without motion (or the sheet) it is the
    -- still face; without either picture the words stand alone.
    local coinFrame, coinOn
    local function CoinSpec(id)
        local X = R.Experience
        return X and X.Assets and X.Assets.Get(id)
    end
    local function CoinFrame(spec, index)
        if index == coinFrame then return end
        coinFrame = index
        icon:SetTexCoord(R.Experience.Assets.Coords(spec.sheet, index))
    end
    local function CoinStill()
        local spec = CoinSpec("undermineRealStill")
        coinFrame = nil
        if not spec or icon:SetTexture(R.Experience.Assets.Path(spec)) == false then return false end
        icon:SetTexCoord(0, 1, 0, 1)
        return true
    end
    local function StopCoin()
        local motion = R.Experience and R.Experience.Motion
        if motion then motion.Cancel(icon, "real-coin") end
    end
    local function ClearCoin()
        if not coinOn then return false end
        coinOn, coinFrame = nil, nil
        StopCoin()
        icon:SetTexture(nil)
        icon:SetTexCoord(0, 1, 0, 1)
        icon:SetVertexColor(1, 1, 1, 1)
        return true
    end
    local function ShowCoin(size)
        local X = R.Experience
        coinOn = true
        icon:SetSize(size, size)
        icon:SetVertexColor(1, 1, 1, 1)
        if icon.SetBlendMode then icon:SetBlendMode("BLEND") end
        icon:Show()
        local sheet = CoinSpec("undermineRealTurn")
        if X and X.Motion and sheet and not X.Reduced() and frame:IsVisible() then
            if X.Motion.Running(icon, "real-coin") then return true end
            coinFrame = nil
            if icon:SetTexture(X.Assets.Path(sheet)) ~= false then
                CoinFrame(sheet, 0)
                if X.Motion.Play(icon, "real-coin", { from = 0, to = 1, duration = 4, loop = true, ease = "linear",
                    rank = X.Motion.RANK.decorative, apply = function(_, p)
                        if X.Reduced() then StopCoin(); CoinStill(); return end
                        CoinFrame(sheet, p < 1 / 3 and math.floor(p * 96) or 0)
                    end }) then return true end
            end
        end
        StopCoin()
        return CoinStill()
    end

    -- The direction arrow takes the icon's place while navigation has a way to point (nav/Arrow.lua turns it).
    local arrowOn
    local function ClearArrow()
        if not arrowOn then return false end
        arrowOn = nil
        if R.NavArrow then R.NavArrow.Unhost(icon) end
        icon:SetRotation(0)
        icon:SetTexture(nil)
        icon:SetVertexColor(1, 1, 1, 1)
        return true
    end
    local function ShowArrow(size, navigation)
        arrowOn = true
        icon:SetTexture(R.NavArrow and R.NavArrow.Texture(frame, size) or R.PATH .. [[media\textures\nav-arrow-forged-tiny]])
        icon:SetTexCoord(0, 1, 0, 1)
        icon:SetSize(size, size)
        icon:Show()
        if navigation.sample or review or cell.samplePreview then
            icon:SetRotation(math.rad(35))
            icon:SetVertexColor(R.NavPrefs.Rgb(R.NavPrefs.Get("arrowColor")))
        elseif R.NavArrow then R.NavArrow.Host(icon) end
        return true
    end

    local function SearchInsets()
        local rect = cell.rect
        local caps = 0
        if not rect.insetLeft and rect.kind ~= "bare" and rect.kind ~= "rail" then
            caps = C.SliceCap(rect.w, rect.h, rect.kind == "ribbon" and .82 or .72, Theme.PixelsPerUnit(frame))
        end
        return (rect.insetLeft or caps) + rect.style.padding, (rect.insetRight or caps) + rect.style.padding
    end
    local function Inset()
        local kind, style = cell.rect.kind, cell.rect.style
        local extra = (cell.citySearch and not cell.inlineSearch and 20 or 0) + (healthReserve or 0)
            + (cell.stopShown and 20 or 0)
        if cell.rect.insetLeft then
            return cell.rect.insetLeft + style.padding, cell.rect.insetRight + style.padding + extra
        end
        local caps = (kind == "bare" or kind == "rail") and 0
            or frame:GetHeight() * (kind == "ribbon" and .42 or .25)
        return caps + style.padding, caps + style.padding + extra
    end
    local function PositionContent(showIcon, showAlert, showProgress)
        local style = cell.paintStyle or cell.rect.style
        local inset, right = Inset()
        local placement = cell.instance.progressText or "above"
        local y = showProgress and progress:GetHeight() / 2 or 0
        if placement == "below" then y = -y elseif placement == "inside" or not value:IsShown() then y = 0 end
        local offset = inset
        local shift = showProgress and 0 or cell.extra
        icon:ClearAllPoints(); alert:ClearAllPoints(); value:ClearAllPoints()
        if showIcon then
            icon:SetSize(style.iconSize, style.iconSize)
            if cell.iconAlone and not showProgress then icon:SetPoint("CENTER", frame, "CENTER", (inset - right) / 2, y)
            else icon:SetPoint("LEFT", frame, "LEFT", inset + shift, 0) end
            offset = offset + style.iconSize + style.spacing
        end
        local alertWidth = showAlert and alert:GetWidth() + style.spacing or 0
        if showAlert then alert:SetPoint("RIGHT", frame, "RIGHT", -right - (style.alignment == "CENTER" and shift or 0), y) end
        local labelInset = showProgress and not D.InstrumentTrackWidth(cell.instance) and style.alignment == "CENTER"
            and (offset - inset) / 2 or 0
        value:SetPoint("LEFT", frame, "LEFT", offset - labelInset, y)
        value:SetWidth(math.max(1, frame:GetWidth() - offset - right - alertWidth))
        if showProgress then
            progress:ClearAllPoints()
            local height = progress:GetHeight()
            local textHeight = value:IsShown() and placement ~= "inside" and cell.fontHeight or 0
            if placement == "below" then textHeight = -textHeight end
            local bottom = math.floor((frame:GetHeight() - height - textHeight) / 2)
            local width = math.max(1, frame:GetWidth() - offset - right - alertWidth)
            local requested = D.InstrumentTrackWidth(cell.instance)
            local drawWidth = math.min(width, requested or width)
            local spare = width - drawWidth
            local shift = style.alignment == "RIGHT" and spare or style.alignment == "CENTER" and spare / 2 or 0
            progress:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", offset + shift, bottom)
            progress:SetWidth(drawWidth)
        end
    end

    function cell:OpenInlineSearch(preview)
        local search = R.NpcSearchBar
        if Locked() or not (search and search.OpenInline and self.citySearch) then return false end
        if preview then
            if not review and not capture then return false end
        elseif review or not self.pointer or self.inputSuspended then return false end
        if self.readingFade then self:CancelAwakening() end
        if tooltip then tooltip:Close() end
        if popover then popover:Close() end
        local left, right = SearchInsets()
        if search.OpenInline(frame, function()
            self.inlineSearch = nil
            if frame:IsShown() then
                self:Paint()
                AnimateSearch(self, function(opacity) value:SetAlpha(opacity); icon:SetAlpha(opacity) end)
            end
        end, preview, left, right, ctx) then
            self.inlineSearch = true
            self:Paint()
            AnimateSearch(self, function(opacity) search.InlineAlpha(frame, opacity) end)
            return true
        end
        return false
    end

    cell.ctx = ctx   -- for actions that open a shared panel of their own
    function cell:Paint()
        local instance, rect = self.instance, self.rect
        local presentation = self.awakening and self.awakening.outgoing
        local sample = presentation or self.sample
        if not instance or not rect or instance.provider == "separator" or instance.provider == "spacer" then return end
        local style, data = rect.style, sample and sample.data
        -- the city, boat and zeppelin glyphs fill their canvas, so they sit at 14 units unless a size was chosen
        if data and data.glyph and instance.provider == "adaptive_centerpiece" and not style.authoredIcon then
            rect.glyphStyle = rect.glyphStyle or setmetatable({ iconSize = 14, spacing = 3 }, { __index = style })
            style = rect.glyphStyle
        end
        if data and data.coin and instance.provider == "adaptive_centerpiece" and not style.authoredIcon then
            rect.coinStyle = rect.coinStyle or setmetatable({ iconSize = 16, spacing = 3 }, { __index = rect.style })
            style = rect.coinStyle
        end
        local navigation = data and instance.provider == "adaptive_centerpiece" and data.navigation or nil
        if navigation and navigation.arrow then
            rect.arrowStyle = rect.arrowStyle or setmetatable({ iconSize = math.max(12, math.min(24, rect.h - 4)), spacing = 5 },
                { __index = rect.style })
            style = rect.arrowStyle
        end
        self.paintStyle = style
        -- a bare X at the right while there is navigation to stop: no backing, the art alone
        local stoppable = navigation ~= nil and rect.w >= 90 and rect.h >= 16
        if stoppable and not navStop then
            navStop = C.Frame(ctx, "Button", frame)
            navStop:SetSize(20, 20)
            navStop:RegisterForClicks("LeftButtonUp")
            local glyph = navStop:CreateTexture(nil, "ARTWORK")
            glyph:SetSize(13, 13)
            glyph:SetPoint("CENTER")
            navStop.glyph = glyph
            local function Shade(level) glyph:SetVertexColor(level, level, level, 1) end
            navStop:SetScript("OnEnter", function(button)
                Shade(1)
                GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
                GameTooltip:SetText("Stop navigation")
                GameTooltip:Show()
            end)
            navStop:SetScript("OnLeave", function() Shade(.85); GameTooltip:Hide() end)
            navStop:SetScript("OnMouseDown", function() Shade(.65) end)
            navStop:SetScript("OnMouseUp", function(button) Shade(button:IsMouseOver() and 1 or .85) end)
            navStop:SetScript("OnClick", function()
                GameTooltip:Hide()
                if R.Nav then R.Nav.Stop("stopped") end
            end)
            Shade(.85)
        end
        local stopMoved = (self.stopShown or false) ~= stoppable
        self.stopShown = stoppable
        if navStop then
            navStop:SetShown(stoppable and not self.inlineSearch)
            navStop:EnableMouse(stoppable and not review and self.pointer and not self.inputSuspended or false)
            if stoppable then
                navStop.glyph:SetTexture(R.NavArrow and R.NavArrow.StopTexture(frame, 13)
                    or R.PATH .. [[media\textures\nav-stop-gold-tiny]])
                local _, right = SearchInsets()
                navStop:ClearAllPoints()
                navStop:SetPoint("RIGHT", frame, "RIGHT", -right, 0)
            end
        end
        local search = R.NpcSearchBar
        local leftPad, rightPad = 0, 0
        if instance.provider == "adaptive_centerpiece" then leftPad, rightPad = SearchInsets() end
        local actionData = self.sample and self.sample.data
        local city = instance.provider == "adaptive_centerpiece" and actionData and actionData.inlineSearch
            and rect.w - leftPad - rightPad >= 90 and rect.h >= 16 and (self.samplePreview or search and search.CanInline and search.CanInline())
        self.citySearch = city
        if not city and self.inlineSearch and search then search.CloseInline(frame) end
        if city and not citySearch then
            citySearch = C.Frame(ctx, "Button", frame)
            citySearch:SetSize(20, 20)
            citySearch:RegisterForClicks("LeftButtonUp")
            local glyph = citySearch:CreateTexture(nil, "ARTWORK")
            C.PaintInstrumentIcon(ctx, frame, glyph, "forged_search", 14, "accentText")
            if not glyph:IsShown() then glyph:SetAtlas("common-search-magnifyingglass"); glyph:Show() end
            glyph:SetSize(13, 13)
            glyph:SetPoint("CENTER")
            glyph:SetVertexColor(ctx:Color("accentText"))
            citySearch:SetScript("OnClick", function() cell:OpenInlineSearch() end)
        end
        if citySearch then
            citySearch:SetShown(city and not self.inlineSearch or false)
            citySearch:EnableMouse(city and not review and self.pointer and not self.inputSuspended or false)
            if city then
                citySearch:ClearAllPoints()
                -- left of the Stop X while a city is being navigated, so the two never sit on each other
                citySearch:SetPoint("RIGHT", frame, "RIGHT", -rightPad - (self.stopShown and 20 or 0), 0)
            end
        end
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
        if data and instance.provider == "mail" then
            short = data.pending and "New" or "None"
        elseif data and instance.provider == "profession" then
            local skill = D.LearnedProfession(instance, data)
            local cd = skill and D.SelectedCooldown(instance, skill)
            if cd and instance.professionCooldown ~= "off" and instance.recipeStatus ~= "off" then
                condensed, short = instance.recipeName ~= "off" and (cd.name .. " · " .. cd.value) or cd.value, cd.value
            elseif skill then
                condensed = text:gsub(" / ", "/")
                short = instance.professionSkill ~= "off" and skill.skill and tostring(skill.skill)
                    or instance.professionName ~= "off" and skill.name or nil
            else short = instance.professionID and "Missing" or "Choose" end
        end
        if self.dungeon then
            text, short = DungeonText(self.dungeon, instance.format)
            condensed = text:gsub("(%d) / (%d)", "%1/%2")
            base, validity, nativeIcon = self.dungeon.name, "ready", "dungeon"
        elseif self.coordinates and self.coordinates.status == "ready" and validity == "ready" then
            text = base .. "  ·  " .. D.Present(coordinateProvider, self.coordinates)
        end
        self.fullValue = text or base
        local coinSuffixes
        if instance.provider == "money" and validity == "ready" and instance.moneyDenominations == "forged" then
            local size = math.floor(style.fontSize or ctx:Get("typography.gameplayValue.size"))
            coinSuffixes = C.ForgedCoinSuffixes(size, size * Theme.PixelsPerUnit(frame))
            text = provider.format(instance, data, coinSuffixes)
            base = text
        end
        local fallback = self.dungeon and "dungeon" or fallbackIcons[instance.provider]
        local themed, finish = style.icon, style.iconFinish
        local supplied = D.ReadingArtwork and D.ReadingArtwork(instance, data)
        if instance.provider == "mail" then
            local override = data and (data.pending and instance.mailPresentIcon or not data.pending and instance.mailEmptyIcon)
            themed = override or themed or supplied
        elseif instance.currencyIconMode == "native" or instance.professionIconMode == "native" or instance.travelIconMode == "native" then
            themed = nil
        else themed = themed or supplied end
        local nextArt = D.InstrumentShowsIcon(instance) and (themed or nativeIcon or fallback) or nil
        local nextState = validity == "ready" and (rawState or (review and sample and sample.cue)) or nil
        local color = D.InstrumentTextColor(instance, data, validity, nextState)
        if data and data.emphasis then color = "warning" end
        local showText = (navigation or instance.display ~= "icon" or not nextArt or nextArt == "off" or validity ~= "ready")
            and (text ~= "" or validity ~= "ready")
        local percent
        local skill = data and instance.provider == "profession" and D.LearnedProfession(instance, data)
        local cd = skill and instance.professionCooldown ~= "off" and D.SelectedCooldown(instance, skill)
        local mode = instance.reputationDisplay
        if cd and instance.progressBar == "on" then
            percent = cd.progress
        elseif data and validity == "ready" and (mode == "bar" or mode == "combined"
            or not mode and instance.progressBar ~= "off" and (rect.kind == "ribbon" or instance.progressBar == "on")) then
            if data.cap and data.capAmount then percent = math.min(100, 100 * data.capAmount / data.cap)
            elseif data.capped then percent = 100
            elseif data.total and data.total > 0 and data.amount then percent = 100 * data.amount / data.total end
        end
        local tint = style.iconColor or style.iconTint
        local coin = data and data.coin and nextArt and nextArt ~= "off" and instance.provider == "adaptive_centerpiece"
        if not coin and ClearCoin() then art = false end   -- a reused texture starts clean
        local arrow = navigation and navigation.arrow
        if not arrow and ClearArrow() then art = false end
        if arrow then
            self.hasArt = ShowArrow(style.iconSize, navigation)
            self.iconKey, self.iconVariant, art = "navigation_arrow", "authored", false
        elseif coin then
            -- the coin takes the painted glyph's place; if neither picture loads the words stand alone
            self.hasArt = ShowCoin(style.iconSize)
            self.iconKey, self.iconVariant, art = "undermine_real", "authored", false
        elseif nextArt ~= art or style.iconSize ~= artSize or tint ~= artTint or finish ~= self.artFinish or self.geometry ~= rect then
            self.iconKey, self.iconVariant = C.PaintInstrumentIcon(ctx, frame, icon, nextArt, style.iconSize,
                tint, nextArt and (nativeIcon or fallback), finish)
            -- the painted city gate, beside the city's name, from the file nearest the pixels drawn
            if nextArt == "forged_context_city" and instance.provider == "adaptive_centerpiece" and not tint then
                local pixels = style.iconSize * Theme.PixelsPerUnit(frame)
                local size = pixels * .85 <= 16 and "-tiny" or pixels * .85 <= 32 and "-small" or ""
                icon:SetTexture(R.PATH .. [[media\textures\city-gate]] .. size)
                icon:SetTexCoord(0, 1, 0, 1)
                icon:Show()
                self.iconKey, self.iconVariant = "city_gate", "authored"
            end
            self.artFinish = finish
            art, artSize, artTint = nextArt, style.iconSize, tint
            self.hasArt = icon:IsShown()
        end
        local iconShown = self.hasArt == true
        showText = showText or not iconShown and text ~= ""
        local badge = skill and D.ProfessionReady(instance, skill) and "success"
            or nextState == "critical" and "failure" or nextState == "warning" and "warning"
        local alertShown = not not badge
        if badge and badge ~= self.badge then alert:SetStatus(badge) end
        self.badge = badge
        alert:SetShown(alertShown)
        if style ~= self.textStyle or color ~= self.textColor then
            formatText(style, color)
            self.textStyle, self.textColor = style, color
        end
        ShowHealth(data, style, color)
        if health and healthReserve then
            health:ClearAllPoints()
            local _, right = Inset()
            health:SetPoint("RIGHT", frame, "RIGHT", healthReserve - right, 0)
        end
        -- Fit whole strings using the assigned native font, including user-selected
        -- fonts and locale fallback. Use the current resolved cell as the hard limit.
        local left, right = Inset()
        local budget = rect.w - left - right - (alertShown and alert:GetWidth() + style.spacing or 0) - 2
        local iconWidth = iconShown and style.iconSize + style.spacing or 0
        local function Fits(candidate, width, decorated)
            if not candidate or candidate == "" then return false end
            value:SetWidth(math.max(1, width + 2))
            value:SetText((decorated or coinSuffixes) and candidate or Plain(candidate))
            return C.TextWidth(value) <= width and not value:IsTruncated()
        end
        if showText then
            local available = budget - iconWidth
            local fitted
            if coinSuffixes and iconShown and not Fits(text, available) and Fits(text, budget) then
                iconShown, fitted = false, true
            end
            if instance.provider == "adaptive_centerpiece" and data and data.metrics and #data.metrics > 0 then
                local metrics = { Plain(data.title) }
                local size = math.floor(style.fontSize or 13)
                for _, metric in ipairs(data.metrics) do
                    local path = MetricArt(metric.icon, size * Theme.PixelsPerUnit(frame))
                    if path then metrics[#metrics + 1] = ("|T%s:%d:%d:0:0|t %s"):format(path, size, size, Plain(metric.value)) end
                end
                while #metrics > 1 do
                    if Fits(table.concat(metrics, "   "), available, true) then fitted = true; break end
                    table.remove(metrics)
                end
                fitted = fitted or Fits(data.title, available)
            end
            -- a step too long for the bar is cut short; the arrow stays
            if navigation and not Fits(text, available) then
                value:SetWidth(math.max(1, available))
                value:SetText(Plain(text))
                fitted = true
            end
            if not fitted and not Fits(text, available) and not Fits(condensed, available) and not Fits(short, available)
                and not (base ~= text and Fits(base, available)) then
                if instance.provider ~= "watched_reputation" then
                    short = short or Compact(instance.provider, data, validity, base, instance.format, coinSuffixes)
                end
                if not Fits(short, available) then
                    iconShown = false
                    if not Fits(text, budget) and not Fits(base, budget) and not Fits(short, budget) then
                        if self.hasArt and (budget >= style.iconSize or rect.compactIcon)
                            and (rect.compactIcon or instance.provider == "mail" or instance.provider == "profession"
                                or instance.provider == "hearthstone" and validity == "ready") then
                            iconShown, showText = true, false
                            if budget < style.iconSize then alertShown = false; alert:Hide() end
                        else
                            local marker = validity == "restricted" and "Lock" or "—"
                            if not Fits(marker, budget) then value:SetText("") end
                        end
                    end
                end
            end
        end
        self.iconAlone = iconShown and not showText
        self.value = showText and value:GetText() or self.fullValue
        icon:SetShown(iconShown and not self.inlineSearch)
        if icon.SetDesaturated then icon:SetDesaturated(validity ~= "ready") end
        value:SetShown(showText and not self.inlineSearch)
        self.fontHeight = style.fontSize or ctx:Get("typography.gameplayValue.size")
        local compactTrack = rect.h < self.fontHeight + 25
        local explicitProgress = D.InstrumentTrackWidth(instance) ~= nil
        local hasProgress = type(percent) == "number" and (explicitProgress or not compactTrack
            or instance.progressBar == "on" and rect.h >= self.fontHeight + 8)
            and budget - (iconShown and iconWidth or 0) >= 22
        if hasProgress then
            local custom = style.fill == "Blizzard" or style.fill == "Gameplay/status_fill_neutral"
                or R.StatusBarMaterials and R.StatusBarMaterials.Path(style.fill) ~= nil
            if custom and not customTrack then customTrack = C.InstrumentProgress(ctx, frame, true) end
            if not custom and not satinTrack then satinTrack = C.InstrumentProgress(ctx, frame, false) end
            local selected = custom and customTrack or satinTrack
            if progress and selected ~= progress then progress:Hide() end
            progress = selected
            local height = not showText and math.min(10, rect.h - 2)
                or instance.progressText == "inside" and math.min(self.fontHeight + 4, rect.h)
                or compactTrack and 4 or Theme.Tokens.geometry.iconSmall
            progress:SetHeight(height)
            if progress.track then
                for _, slice in ipairs(progress.track) do slice:SetAlpha(instance.progressTrack == "off" and 0 or 1) end
            end
            if progress.edge then
                for _, slice in ipairs(progress.edge) do slice:SetAlpha(instance.progressTrack == "off" and 0 or 1) end
            end
            progress:Paint(math.min(100, math.max(0, percent)), style.fill, instance.provider, style.fillColor)
        end
        if progress then progress:SetShown(hasProgress) end
        if hasProgress and instance.progressText == "inside" and value.SetParent then
            if not valueOverlay then
                valueOverlay = C.Frame(ctx, "Frame", frame)
                valueOverlay:SetAllPoints(frame)
                valueOverlay:SetFrameLevel(frame:GetFrameLevel() + 5)
                value:SetParent(valueOverlay)
            end
        end
        local reserved = self.healthReserve ~= healthReserve
        self.healthReserve = healthReserve
        local changed = reserved or stopMoved or self.geometry ~= rect or self.iconShown ~= iconShown or self.alertShown ~= alertShown
            or self.wasIconAlone ~= self.iconAlone
            or self.hasProgress ~= hasProgress or self.positionedStyle ~= style
        self.positionedStyle = style
        if self.progressHasLabel ~= showText then self.progressHasLabel, changed = showText, true end
        if (iconShown or alertShown) and showText and not hasProgress then
            local free = math.max(0, budget - (iconShown and iconWidth or 0) - C.TextWidth(value))
            local extra = style.alignment == "LEFT" and 0 or style.alignment == "RIGHT" and free or free / 2
            extra = Theme.SnapLength(extra, Theme.PixelsPerUnit(frame))
            if extra ~= self.extra then self.extra, changed = extra, true end
        else self.extra = 0 end
        if changed then
            self.wasIconAlone = self.iconAlone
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

    local function ReadingAlpha(opacity)
        value:SetAlpha(opacity)
        icon:SetAlpha(opacity)
        if citySearch then citySearch:SetAlpha(opacity) end
        if navStop then navStop:SetAlpha(opacity) end
    end
    function AnimateSearch(owner, apply)
        local X = R.Experience
        if not X or not X.Motion then apply(1); return end
        X.Motion.Cancel(owner, "city-search")
        X.Motion.Play(owner, "city-search", { from = .45, to = 1, duration = .24,
            moves = true, rank = X.Motion.RANK.interaction, apply = function(_, opacity) apply(opacity) end,
            done = function() apply(1) end })
    end
    local oldText, styleOldText, oldIcon
    local function FinishReadingFade()
        if not cell.readingFade then return end
        cell.readingFade = nil
        value:SetAlpha(1)
        icon:SetAlpha(1)
        oldText:Hide()
        oldText:SetText("")
        oldIcon:Hide()
        oldIcon:SetTexture(nil)
    end

    local function CopyBox(source, target)
        target:ClearAllPoints()
        local point, relative, anchor, x, y = source:GetPoint(1)
        if point then target:SetPoint(point, relative, anchor, x, y) end
        target:SetSize(source:GetWidth(), source:GetHeight())
        target:SetShown(source:IsShown() and point ~= nil)
    end

    local function FadeReading(nextSample, options)
        local X = R.Experience
        local motion = X and X.Motion
        if not motion or X.Reduced() or ctx:Get("motion.reduced") or options and (options.instant
            or options.policy and options.policy.reduced) or not options and cell.instance.adaptiveTransition == "instant" then
            cell:CancelAwakening()
            cell:CloseInteractions()
            return false
        end
        cell:CancelAwakening()
        cell:CloseInteractions()
        motion.Cancel(cell, "city-search")
        if not oldText then
            oldText, styleOldText = C.InstrumentText(ctx, frame)
            oldIcon = frame:CreateTexture(nil, "ARTWORK", nil, 2)
        end
        styleOldText(cell.rect.style, cell.textColor or "bodyText")
        oldText:SetText(value:GetText() or "")
        CopyBox(value, oldText)

        local atlas = icon.GetAtlas and icon:GetAtlas()
        if atlas and atlas ~= "" then oldIcon:SetAtlas(atlas) else oldIcon:SetTexture(icon:GetTexture()) end
        local a, b, c, d, e, f, g, h = icon:GetTexCoord()
        if h then oldIcon:SetTexCoord(a, b, c, d, e, f, g, h)
        elseif d then oldIcon:SetTexCoord(a, b, c, d)
        else oldIcon:SetTexCoord(0, 1, 0, 1) end
        oldIcon:SetVertexColor(icon:GetVertexColor())
        if oldIcon.SetDesaturated and icon.IsDesaturated then oldIcon:SetDesaturated(icon:IsDesaturated()) end
        CopyBox(icon, oldIcon)

        cell.readingFade = true
        cell.sample = nextSample
        cell:Paint()
        cell:Pointer(cell.pointer)
        local function Apply(_, elapsed)
            if X.Reduced() or ctx:Get("motion.reduced") then elapsed = .18 end
            local outgoing = 1 - motion.EASE.inout(math.min(1, elapsed / .12))
            local incoming = motion.EASE.out(math.min(1, elapsed / .18))
            oldText:SetAlpha(outgoing)
            oldIcon:SetAlpha(outgoing)
            value:SetAlpha(incoming)
            icon:SetAlpha(incoming)
            cell.readingFadeTime = elapsed
        end
        if options and type(options.at) == "number" then
            Apply(frame, math.max(0, math.min(.18, options.at)))
        else
            local played = motion.Play(frame, "adaptive-reading", { duration = .18, to = .18,
                ease = "linear", apply = Apply, done = FinishReadingFade })
            if not played then FinishReadingFade() end
        end
        return true
    end

    local function FinishAwakening()
        local transition = cell.awakening
        if not transition then return end
        cell.awakening = nil
        if transition.surface.awakeningOwner == cell then
            transition.surface.awakeningOwner = nil
            transition.surface:ClearAwakening()
        end
        cell.sample = transition.next
        ReadingAlpha(1)
        cell:Paint()
        cell:Pointer(cell.pointer)
    end
    function cell:CancelAwakening()
        if self.readingFade then
            R.Experience.Motion.Cancel(frame, "adaptive-reading")
            FinishReadingFade()
        end
        local transition = self.awakening
        if transition then
            local effects = R.Experience.Effects
            effects.Cancel(transition.handle)
            FinishAwakening()
        end
    end
    function cell:Wake(nextSample, override)
        local current, nextData = self.sample and self.sample.data, nextSample and nextSample.data
        if self.awakening and not override then
            self.awakening.next = nextSample
            if not nextData or self.awakening.context ~= nextData.context then
                self:CancelAwakening()
            elseif self.awakening.incoming or self.awakening.outgoing then
                self.sample = nextSample
                self:Paint()
                self:Pointer(self.pointer)
            end
            return true
        end
        if not (self.instance.provider == "adaptive_centerpiece" and current and nextData and current.context ~= nextData.context
            and frame:IsVisible()) then return false end
        if not (research and override and not override.contentOnly) then return FadeReading(nextSample, override) end
        local X = R.Experience
        local effects = X and X.Effects
        if not (effects and effects.AwakeningState) then return false end
        self:CancelAwakening()
        self:CloseInteractions()
        X.Motion.Cancel(self, "city-search")
        local surface = self.centerSurface or self.face
        local transition = { next = nextSample, context = nextData.context, surface = surface }
        self.awakening = transition
        local colors = surface.obsidian and forgeColors or awakeningColors
        local color = colors[nextData.context] or colors.world
        local ember = surface.finish == "living-ember"
        local tempered = surface.finish == "tempered"
        if tempered then
            transition.outgoing = self.sample
            self.sample = nextSample
        end
        local recipe = tempered and "databars.tempered-awakening.v1" or ember and "databars.living-ember.v1"
            or surface.obsidian and "databars.obsidian.awakening2" or "databars.awakening"
        transition.handle = effects.Play(recipe, { owner = self, module = "databars",
            preview = override ~= nil, previewTime = override and override.at, policy = override and override.policy,
            without = override and override.without, intensity = override and override.intensity,
            visible = function() return frame:IsVisible() end,
            surface = function(phase, strength, handle)
                if self.awakening ~= transition then return end
                self.awakeningPhase = phase.time
                transition.incoming = phase.incoming
                if phase.incoming and (transition.outgoing or self.sample ~= transition.next) then
                    transition.outgoing = nil
                    self.sample = transition.next
                    self:Paint()
                    self:Pointer(self.pointer)
                end
                ReadingAlpha(phase.reading)
                if not surface.awakeningOwner or surface.awakeningOwner == self then
                    surface.awakeningOwner = self
                    if tempered then surface:DrawTempered(phase, strength, handle)
                    elseif ember then surface:DrawLivingEmber(phase, strength, handle)
                    else surface:DrawAwakening(phase, color, strength) end
                end
            end,
            onDone = FinishAwakening,
        })
        if not transition.handle then FinishAwakening()
        elseif tempered and transition.outgoing then
            self:Paint()
            self:Pointer(self.pointer)
        end
        return true
    end
    function cell:AwakeningReading()
        return self.awakening and self.awakening.outgoing or self.sample
    end
    function cell:PauseAwakening(pause)
        if review or capture then
            if self.awakening then R.Experience.Effects.Pause(self.awakening.handle, pause)
            elseif self.readingFade then R.Experience.Motion.Pause(frame, "adaptive-reading", pause) end
        end
    end
    function cell:ReviewAwakening(from, to, override)
        if not (review or capture) then return end
        self:CancelAwakening()
        self.sample = from
        self:Paint()
        if self:Wake(to, override or {}) then return true end
        self.sample = to
        self:Paint()
        self:Pointer(self.pointer)
        return true
    end

    local function CanInteract()
        return (not cell.awakening or cell.sample == cell.awakening.next)
            and not cell.inputSuspended and cell.pointer and alpha > 0 and cell.instance and cell.instance.provider ~= "separator" and cell.instance.provider ~= "spacer"
    end
    local function ActionEnabled(id)
        if id == "menu" then
            local actions = D.Actions(cell.instance)
            return actions and #actions > 0
        end
        local action = D.ActionInfo(id)
        if id == "free_slot" and cell.instance.freeSlot ~= "on" then return false end
        return action ~= nil and (review or not not action.available(cell))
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
        if self.samplePreview then return self.reviewSamples and self.reviewSamples[provider] end
        return extraSamples[provider] or D.Peek(instance)
    end
    local function StartDetails()
        if cell.samplePreview then return end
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
        self.bagProposal = nil
        local search = R.NpcSearchBar
        if self.inlineSearch and search then search.CloseInline(frame) end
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
        if citySearch then citySearch:EnableMouse(interact and not review and self.citySearch or false) end
        if navStop then navStop:EnableMouse(interact and not review and self.stopShown or false) end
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
        return Plain(cell.dungeon and DungeonText(cell.dungeon) or D.Details(cell, cell.samplePreview))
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
        local current = cell.instance
        if expanded and cell.quick then
            local owner = D.MenuOwner(cell.bar, current)
            current = { provider = "micro_menu", menuEntries = owner.menuEntries }
        end
        local model = D.Readout(current == cell.instance and cell or { instance = current }, cell.samplePreview, compact, expanded)
        model.title, model.primary, model.summary = Plain(model.title), Plain(model.primary), Plain(model.summary)
        model.pattern = current.provider == "micro_menu" and "menu"
            or (expanded and "popover" or (model.primary or #(model.sections or {}) > 1) and "data" or "compact")
        if cell.samplePreview and capture then
            model.sections = model.sections or {}
            table.insert(model.sections, 1, { { label = "Review sample" } })
        end
        local provider = current.provider
        if D.ReadingArtwork then model.icon = D.ReadingArtwork(current, cell.sample and cell.sample.data) or model.icon end
        model.icon = model.icon or fallbackIcons[provider]
        for _, section in ipairs(model.sections or {}) do
            for _, row in ipairs(section) do row.label, row.value = Plain(row.label), Plain(row.value) end
        end
        model.sections = model.sections or {}
        if not expanded then
            local shortcuts = {}
            for _, button in ipairs({ "LeftButton", "RightButton" }) do
                local id = D.ResolveClick(cell.instance, button, cell.sample)
                local action = D.ActionInfo(id)
                if (id == "menu" or action) and ActionEnabled(id) then
                    local label = id == "menu" and "Open " .. (cell.instance.provider == "micro_menu" and "quick access" or "details") or action.label
                    shortcuts[#shortcuts + 1] = { label = button == "LeftButton" and "Left click" or "Right click", value = label }
                end
            end
            if #shortcuts > 0 then model.sections[#model.sections + 1] = shortcuts end
        else
            local commands = D.ReadoutCommands(current, cell.sample)
            if cell.bagProposal then
                commands = cell.bagProposal.item and { { { "bag_pickup", "bags" }, { "bag_cancel", "launcher" } } }
                    or { { { "bag_cancel", "launcher" } } }
            end
            for _, group in ipairs(commands) do
                local section = { title = group.title }
                for _, command in ipairs(group) do
                    local id, key, label = command[1], command[2], command[3]
                    local available = ActionEnabled(id)
                    if cell.quick and review then available = not not D.ActionInfo(id).available(cell) end
                    if available or model.pattern ~= "menu" or capture or id == "sharing" and command[4] then
                        section[#section + 1] = { id = id, label = label or D.ActionInfo(id).label, icon = (D.ActionArtwork and D.ActionArtwork(id, command[4])) or key,
                            state = command[4], disabled = not available,
                            run = function()
                                if not command[4] then popover:Close() end
                                Invoke(id, true)
                                if command[4] and popover:IsShown() then OpenReadout() end
                            end }
                    end
                end
                if #section > 0 then model.sections[#model.sections + 1] = section end
            end
        end
        if model.ranked then
            for _, row in ipairs(model.ranked) do row.label, row.value = Plain(row.label), Plain(row.value) end
            model.sections[#model.sections + 1] = model.ranked
        end
        return model
    end
    local function Tooltip()
        if Locked() or cell.inlineSearch or not CanInteract() or cell.instance.tooltip == "off" then return false end
        if ctx.instrumentPopover then return false end
        local rich = RichSpec()

        if cell.instance.tooltip ~= "compact" then StartDetails() end
        if rich then
            if not tooltip then tooltip = C.ReadoutPanel(ctx, frame, { width = 290, paintIcon = PaintReadoutIcon }) end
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
    -- Rows are pooled by the shared panel, so each hover reads the row's current action.
    function CoverRows(parent)
        if not (D.Opener and parent.GetChildren) then return end
        for _, child in ipairs({ parent:GetChildren() }) do
            local button = child.button
            if button and not button.twichOpenerHook then
                button.twichOpenerHook = true
                button:HookScript("OnEnter", function()
                    local target = not (review or capture or cell.samplePreview) and button:IsEnabled()
                        and child.actionID and D.Opener(child.actionID)
                    if not target then return end
                    D.Cover(button, target, nil, {
                        enter = function() if button.SetReadoutHover then button:SetReadoutHover(true) end end,
                        leave = function() if button.SetReadoutHover then button:SetReadoutHover(false) end end,
                        click = function(mouse) if mouse == "LeftButton" then button:Click() end end,
                    })
                end)
            end
            CoverRows(child)
        end
    end
    function OpenReadout()
        if Locked() or not CanInteract() then return false end
        local provider = cell.instance.provider
        local wide = provider == "fps" or provider == "home_latency" or provider == "world_latency"
        local width = wide and 390 or 304
        if not popover then
            popoverConfig = { width = width, interactive = true, paintIcon = PaintReadoutIcon }
            popover = C.ReadoutPanel(ctx, frame, popoverConfig)
            popover:HookScript("OnShow", function()
                ctx.instrumentPopover = popover
                cell.interactionPinned = true
                if contextChanged then contextChanged(cell) end
            end)
            popover:HookScript("OnHide", function()
                if ctx.instrumentPopover == popover then ctx.instrumentPopover = nil end
                cell.interactionPinned, cell.quick = nil, nil
                StopDetails()
                if contextChanged then contextChanged(cell) end
            end)
        end
        popoverConfig.width = width
        StartDetails()
        local opened = popover:Open(Readout(true))
        CoverRows(popover)
        return opened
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
    function Invoke(id, hasFeedback, button)
        if Locked() or not CanInteract() or not ActionEnabled(id) then return end
        local action = D.ActionInfo(id)
        if action.secure then return end
        if not review and not capture and not cell.samplePreview then
            if not hasFeedback and R.Experience.Audio then R.Experience.Audio.Play("click") end
            -- The secure cover has already opened the window; never open it from addon code.
            if D.Opener and D.Opener(id) then
                if not D.clickingCover and R.Print then R.Print("Click this with the mouse to open it.") end
            else action.run(cell, button) end
        end
    end
    function cell:QuickAccess()
        if Locked() or not CanInteract() then return false end
        if popover and popover:IsShown() then popover:Close(); return true end
        if tooltip then tooltip:Close() end
        self.quick = true
        local opened = OpenReadout()
        if not opened then self.quick = nil end
        return opened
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
    function Click(_, button)
        if Locked() or not CanInteract() then return end
        local id = D.ResolveClick(cell.instance, button, cell.sample)
        if id == "menu" then
            if Menu() and not review and R.Experience.Audio then R.Experience.Audio.Play("click") end
        else Invoke(id, false, button) end
    end
    local function Opener(button)
        local id = D.ResolveClick(cell.instance, button, cell.sample)
        return id ~= "menu" and ActionEnabled(id) and D.Opener(id) or nil
    end
    local function Enter()
        cell.over = true
        if contextChanged then contextChanged(cell) end
        if CanInteract() then Hover("hover"); Tooltip() end
        -- A cell with a secure item button carries its own opener attributes.
        if D.Opener and CanInteract() and not (review or capture or cell.samplePreview or secure and secure:IsShown()) then
            D.Cover(frame, Opener("LeftButton"), Opener("RightButton"),
                { enter = Enter, leave = Leave, down = Down, up = Up, click = function(b) Click(frame, b) end })
        end
    end
    function Leave()
        cell.over = nil
        if contextChanged then contextChanged(cell) end
        if light then Hover("rest") end
        if tooltip then tooltip:Close() end
        if not popover or not popover:IsShown() then StopDetails() end
    end
    function Down()
        if CanInteract() and Clickable() and not Locked() then Hover("pressed") end
    end
    function Up()
        if state == "pressed" then Hover(frame:IsMouseOver() and "hover" or "rest") end
    end
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame:SetScript("OnClick", Click)
    frame:SetScript("OnEnter", Enter)
    frame:SetScript("OnLeave", Leave)
    frame:SetScript("OnMouseDown", Down)
    frame:SetScript("OnMouseUp", Up)

    local armed, armedItem
    function UpdateSecure(interact)
        if review or capture or Locked() then return end
        local item = interact and not cell.samplePreview and D.SecureItem(cell) or nil
        local left = item and D.ActionInfo(D.ResolveClick(cell.instance, "LeftButton", cell.sample))
        local right = item and D.ActionInfo(D.ResolveClick(cell.instance, "RightButton", cell.sample))
        left, right = left and left.secure, right and right.secure
        local nextArmed = left and (right and 3 or 1) or right and 2 or 0
        -- Match the Forever camping bar: pass the localized carried item
        -- name to SecureCmdItemParse, with an item string for quantity rows.
        local nextItem = nextArmed > 0 and (cell.instance.provider == "hearthstone"
            and cell.sample.data.name or ("item:" .. item)) or nil
        if secure and nextArmed > 0 and secure:GetFrameLevel() ~= frame:GetFrameLevel() + 1 then
            secure:SetFrameLevel(frame:GetFrameLevel() + 1)
        end
        if nextArmed == (armed or 0) and nextItem == armedItem then return end
        if not secure then
            secure = C.Frame(ctx, "Button", frame, nil, "SecureActionButtonTemplate")
            secure:SetAllPoints(frame)
            secure:EnableMouse(true)
            secure:SetFrameLevel(frame:GetFrameLevel() + 1)
            secure:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            secure:SetAttribute("useOnKeyDown", false)
            secure:SetScript("PostClick", Click)
            secure:HookScript("OnEnter", Enter)
            secure:HookScript("OnLeave", Leave)
            secure:HookScript("OnMouseDown", Down)
            secure:HookScript("OnMouseUp", Up)
        end
        if armed and armed > 0 then UnregisterStateDriver(secure, "visibility") end
        local openLeft = nextArmed > 0 and not left and D.Opener and Opener("LeftButton") or nil
        local openRight = nextArmed > 0 and not right and D.Opener and Opener("RightButton") or nil
        secure:SetAttribute("type1", left and "item" or openLeft and "click" or nil)
        secure:SetAttribute("type2", right and "item" or openRight and "click" or nil)
        secure:SetAttribute("clickbutton1", openLeft)
        secure:SetAttribute("clickbutton2", openRight)
        secure:SetAttribute("item", nextItem)
        armed, armedItem = nextArmed, nextItem
        if armed > 0 then RegisterStateDriver(secure, "visibility", "[combat] hide; show")
        else secure:Hide() end
    end
    frame:HookScript("OnHide", function()
        cell.over = nil
        if light then Hover("rest", true) end
        if statusLight then statusLight("dormant", true); faceState = nil end
        cell:CancelAwakening()
        if R.Experience and R.Experience.Motion then R.Experience.Motion.Cancel(cell, "city-search") end
        cell:CloseInteractions()
    end)

    function cell:Layout(instance, rect)
        local old = self.rect
        local scale = Theme.PixelsPerUnit(frame)
        if self.instance ~= instance or old and (old.x ~= rect.x or old.y ~= rect.y or old.w ~= rect.w or old.h ~= rect.h
            or self.layoutScale ~= scale) then
            self:CancelAwakening()
            self:CloseInteractions()
        end
        self.instance, self.rect, self.layoutScale = instance, rect, scale
        if self.pointer and light then Hover("rest", true) end
        Place(frame, root, rect)
        self.face:Set(rect.housed and "bare" or rect.kind, rect.style, nil, nil, nil, nil, nil, nil, nil, not rect.housed)
        local separator = instance.provider == "separator"
        if separator and not divider then divider = C.InstrumentDivider(ctx, frame) end
        if divider then
            divider:SetShown(separator)
            if separator then divider:SetInstrumentStyle(rect.style) end
        end
        if separator or instance.provider == "spacer" then
            value:Hide(); alert:Hide(); icon:Hide()
            if navStop then navStop:Hide() end
            self.stopShown = nil
            if progress then progress:Hide() end
            art, artSize, self.hasArt = nil, nil, false
            if statusLight then statusLight("dormant", true); faceState = nil end
        else self:Paint() end
        frame:Show()
    end
    function cell:Review(stateWanted, action)
        if not (review or capture) then return end
        if stateWanted == "bagProposal" and self.samplePreview then self.bagProposal = action; return true end
        if stateWanted == "inlineSearch" then return self:OpenInlineSearch(true) end
        if stateWanted == "tooltip" then Hover("hover", true); return Tooltip() end
        if stateWanted == "quickAccess" then return self:QuickAccess() end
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
            readingFade = self.readingFade, readingFadeTime = self.readingFade and self.readingFadeTime,
            outgoingAlpha = self.readingFade and oldText:GetAlpha() or 0, incomingAlpha = value:GetAlpha(),
            pressed = state == "pressed", hover = state == "hover", dungeon = self.dungeon ~= nil,
            tooltipStrata = tooltip and tooltip:GetFrameStrata(),
            menuStrata = popup and popup.menuStrata, menuClips = popup and popup.truncatedRows,
            panelReadouts = popup and popup.readouts or reading and reading.readouts, panelActions = popup and popup.actions,
            panelClips = popup and popup.truncatedRows or reading and reading.truncatedRows,
            panelClipDetails = panel and panel.clipDetails,
            panelBounds = panel and panel.bounds, panelShell = panel and panel.shell, panelMaterial = panel and panel.material,
            tooltip = tooltip and tooltip:IsShown(), menu = popup ~= nil }
    end
    return cell
end

function D.CreateView(parent, ctx, options)
    options = options or {}
    local research = options.research and R.TestLab and (options.review or options.capture)
    local root = C.Frame(ctx or Theme.New(), "Frame", parent)
    ctx = ctx or R.QuietForged.Context(root)
    root:Hide()
    local view = { frame = root, cells = {} }
    local surfaces, dividers, active = {}, {}, {}
    local bar, dock, samples, presence, shown, inputSuspended, viewportOffset, edgeContact
    local placement, settingPlacement, worldPlacement, sampleAll
    local live, naturalWidths = {}, {}
    local Layout, layoutQueued, measurement, formatMeasurement
    local function Measure(cell)
        local node = cell.instance
        if node.width or not (node.provider == "watched_reputation" and node.contentWidth ~= "off"
            or node.provider == "xp" and node.contentWidth == "on"
            or node.provider == "profession" or node.provider == "mail" or node.provider == "money" and node.positionAlign == "finish") then return end
        local text = D.Present(node, cell.sample)
        text = Plain(text) or ""
        local skill = node.provider == "profession" and D.LearnedProfession(node, cell.sample and cell.sample.data)
        local ready = skill and D.ProfessionReady(node, skill) or false
        if cell.measuredReady ~= ready then cell.measuredText = nil; cell.measuredReady = ready end
        if cell.measuredText == text and cell.measuredStyle == cell.rect.style.font and cell.measuredSize == cell.rect.style.fontSize
            and naturalWidths[node.id] ~= nil then return end
        cell.measuredText, cell.measuredStyle, cell.measuredSize = text, cell.rect.style.font, cell.rect.style.fontSize
        if not measurement then
            measurement, formatMeasurement = C.InstrumentText(ctx, root)
            measurement:Hide()
        end
        formatMeasurement(cell.rect.style, "bodyText")
        measurement:SetText(text)
        local width = math.ceil(C.TextWidth(measurement)) + (ready and 11 + cell.rect.style.spacing or 0)
        if naturalWidths[node.id] == width then return end
        naturalWidths[node.id] = width
        if layoutQueued then return end
        layoutQueued = true
        C_Timer.After(0, function()
            layoutQueued = nil
            if shown and not Locked() then
                Layout()
                if options.geometryChanged then options.geometryChanged() end
            end
        end)
    end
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
        cell:CancelAwakening()
        if cell.stop then cell.stop(); cell.stop = nil end
        if cell.stopCoordinates then cell.stopCoordinates(); cell.stopCoordinates = nil end
        if cell.stopDungeon then cell.stopDungeon(); cell.stopDungeon = nil end
        cell.sample, cell.coordinates, cell.dungeon, cell.samplePreview, cell.reviewSamples = nil, nil, nil, nil, nil
    end
    local function Start(cell)
        local node = cell.instance
        if not node then return end
        local example = samples and (samples[node.id] or samples[node.provider])
        local simulated = (options.review and (not options.livePreview or sampleAll or example ~= nil))
            or options.capture and example ~= nil or false
        if simulated ~= (cell.samplePreview == true) then Stop(cell) end
        cell.samplePreview = simulated
        if simulated then
            cell.reviewSamples = samples
            cell.sample = example
            cell.coordinates = node.coordinates and samples and samples.coordinates
            cell.dungeon = samples and (node.provider == "dungeon" and (samples.dungeonAvailable or samples.dungeon)
                or node.dungeon and samples.dungeon)
        elseif not cell.stop then
            local function Changed(sample)
                if node.provider == "adaptive_centerpiece" and cell:Wake(sample) then return end
                cell.sample = sample
                Measure(cell)
                cell:Paint()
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
        Measure(cell)
        cell:Paint()
        -- Subscribe can return a ready cached sample without a callback.
        -- Arm (or disarm a reused cell) after binding that sample as well.
        cell:Pointer(cell.pointer)
        if options.review and cell.sample and cell.sample.interaction then
            if cell.sample.interaction == "rest" then cell:Review("pressed") end
            cell:Review(cell.sample.interaction)
        end
    end
    function Layout()
        if settingPlacement or Locked() or not bar or root:GetWidth() <= 0 or root:GetHeight() <= 0 then return end
        local layout = placement and D.Layout.PlanPlacement(bar, placement, DEFAULT, naturalWidths)
            or D.Layout.Plan(bar, root:GetWidth(), root:GetHeight(), DEFAULT, Theme.PixelsPerUnit(root),
            options.hud and UIParent:GetWidth(), dock, viewportOffset, nil, naturalWidths)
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
                rect.centerShift, edge, placement and placement.ppu, true, research and bar.railMaterial or nil)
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
                    cell = Cell(ctx, root, options.review, options.hud and PointerChanged, options.capture, research)
                    view.cells[index] = cell
                end
                if cell.instance ~= instance then Stop(cell) end
                cell.bar = bar
                cell.presence = D.InstrumentPresence(bar, instance)
                cell.inputSuspended = inputSuspended
                cell.frame:SetFrameLevel(root:GetFrameLevel() + (rect.kind == "centerpiece" and 3 or 2))
                local housing = rect.housed and layout.shells[1] and layout.shells[1].kind == "connected" and surfaces[1].face or nil
                if cell.centerSurface ~= housing then cell:CancelAwakening(); cell.centerSurface = housing end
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
            if suspended then cell:CancelAwakening() end
            cell.inputSuspended = inputSuspended
            cell:Pointer(cell.pointer)
        end
    end
    function view:SetBar(nextBar)
        bar = nextBar
        SetRootPointer()
        Layout()
    end
    function view:SetReviewBar(nextBar, nextSamples)
        if not (options.review or options.capture) then return end
        samples, sampleAll = nextSamples, nil
        self:SetBar(nextBar)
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
    function view:SetSamples(nextSamples, all)
        if options.review or options.capture then
            samples, sampleAll = nextSamples, all
            if shown then for _, cell in pairs(active) do Start(cell) end end
        end
    end
    function view:Find(id) return active[id] end
    function view:CancelAwakenings()
        for _, cell in pairs(active) do cell:CancelAwakening() end
    end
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
    function view:ContentWidths() return naturalWidths end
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
