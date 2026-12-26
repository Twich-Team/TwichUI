local R = TwichUI
local A = R.Adventure
local UI, Routing, Recorder = A.UI, A.Routing, A.RouteRecording
local width = Routing.PANEL_WIDTH
local secondsPerStop = 2
local routeArrow = R.PATH .. [[media\textures\nav-arrow-bronze]]
local routeDot = R.PATH .. [[media\textures\nav-dot]]
local routeSkull = R.PATH .. [[media\reminders\gallery\reminder-curse-skull-small.tga]]

local function MakeLeg(x, y, width, height, bends, finishX, finishY)
    local leg = { { x, y, 0 }, length = 0 }
    local function Add(x, y)
        local last = leg[#leg]
        local dx, dy = (x - last[1]) * width, (y - last[2]) * height
        local length = math.sqrt(dx * dx + dy * dy)
        if length > 0 then
            leg.length = leg.length + length
            leg[#leg + 1] = { x, y, leg.length }
        end
    end
    for _, bend in ipairs(bends or {}) do Add(bend[1], bend[2]) end
    if finishX then Add(finishX, finishY) end
    return leg
end

function Routing.PreviewLeg(points, index, width, height)
    local point = points[index]
    if not point or point.x == nil then return end
    local following = points[index + 1]
    if not following or following.breakBefore or following.x == nil or following.floor ~= point.floor
        or (point.landmark or following.landmark) and following.walkFromPrevious ~= true then
        return MakeLeg(point.x, point.y, width, height)
    end
    return MakeLeg(point.x, point.y, width, height, following.via, following.x, following.y)
end

function Routing.PreviewContinuation(point, width, height)
    local path = point and point.continuation
    if path then return MakeLeg(path[1][1], path[1][2], width, height, path) end
end

function Routing.PreviewSample(leg, progress, width, height)
    if not leg then return end
    local distance = math.max(0, math.min(progress, 1)) * leg.length
    for i = 2, #leg do
        local a, b = leg[i - 1], leg[i]
        if distance <= b[3] then
            local fraction = (distance - a[3]) / (b[3] - a[3])
            local dx, dy = b[1] - a[1], b[2] - a[2]
            local angle = width and math.atan2(-dx * width, -dy * height)
            return a[1] + dx * fraction, a[2] + dy * fraction, angle
        end
    end
    local last = leg[#leg]
    return last[1], last[2]
end

function Routing.DirectionCount(length, scale, active)
    local rendered = length * scale
    if rendered < (active and 37 or 58) then return 0 end
    return math.min(active and 5 or 2, math.max(1, math.floor(rendered / (active and 56 or 110))))
end

local function MarkerVisual(point)
    if point.boss then return routeSkull, 28, point.optional and { .85, .53, .23 } or { .78, .21, .17 } end
    if point.kind == "start" then return UI.Emblem("overview", 24), 26, { .57, .75, .34 } end
    if point.kind == "quest" then return UI.Emblem("quests", 24), 22, { .48, .64, .79 } end
    if point.kind == "jump" or point.kind == "drop" or point.kind == "passage" or point.toFloor then
        return UI.Emblem("progression", 24), 25, { .95, .69, .35 }
    end
    return routeDot, 17, { .77, .60, .31 }
end

local function PausesPreview(point)
    return point and (point.toFloor or point.continuation or point.kind == "drop" or point.kind == "passage" or point.kind == "jump")
end

-- A circle for "somewhere along here": centred half way along the path, wide enough to read as a region and never so
-- wide it covers the floor. Points are fractions of the map; the radius is in map units.
function Routing.ApproximateArea(path, width, height)
    if #path < 2 then return end
    local total, lengths = 0, {}
    for i = 2, #path do
        local dx, dy = (path[i][1] - path[i - 1][1]) * width, (path[i][2] - path[i - 1][2]) * height
        lengths[i] = math.sqrt(dx * dx + dy * dy)
        total = total + lengths[i]
    end
    local half, x, y = total / 2, path[1][1], path[1][2]
    for i = 2, #path do
        if lengths[i] >= half then
            local t = lengths[i] > 0 and half / lengths[i] or 0
            x = path[i - 1][1] + (path[i][1] - path[i - 1][1]) * t
            y = path[i - 1][2] + (path[i][2] - path[i - 1][2]) * t
            break
        end
        half = half - lengths[i]
    end
    local far = 0
    for _, point in ipairs(path) do
        local dx, dy = (point[1] - x) * width, (point[2] - y) * height
        far = math.max(far, math.sqrt(dx * dx + dy * dy))
    end
    return x, y, math.max(width * .06, math.min(width * .15, far))
end

-- The class badge the guild map uses for a player, so the traveller on the route reads as you.
local function ClassSigil()
    local token = UnitClass and select(2, UnitClass("player"))
    local known = { WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true, SHAMAN = true, MAGE = true,
        WARLOCK = true, DRUID = true }
    return R.PATH .. (known[token] and ([[media\guildloc\class-]] .. token .. "-small") or [[media\icon]])
end

function Routing.NewTankPanel(parent, canvas, showFloor, openStep, options)
    options = options or {}
    local panel = CreateFrame("Frame", nil, parent)
    panel.face = R.CraftLook.PanelFace(panel, "walnut")
    panel:SetWidth(width)
    panel:Hide()
    panel.step, panel.includeDetours = 1, true
    local overlay = CreateFrame("Frame", nil, canvas)
    overlay:SetAllPoints()
    local strokeLayer = overlay
    if options.strokeParent then
        -- The line endpoints follow the zoomed map. Keeping the strokes in the viewport
        -- preserves their thickness independently of the canvas zoom and native tile size.
        strokeLayer = CreateFrame("Frame", nil, options.strokeParent)
        strokeLayer:SetAllPoints()
        strokeLayer:SetFrameLevel(canvas:GetFrameLevel() + 1)
        overlay:SetFrameLevel(canvas:GetFrameLevel() + 2)
    end
    local painter = R.NavPaint.New(strokeLayer)
    local anchors = {}
    panel.mapPainter = painter
    local mapClick = CreateFrame("Button", nil, canvas)
    panel.mapClick = mapClick
    mapClick:SetAllPoints()
    mapClick:Hide()
    local cursorAnchor = CreateFrame("Frame", nil, overlay)
    cursorAnchor:SetSize(1, 1)
    local cursor = strokeLayer:CreateTexture(nil, "OVERLAY", nil, 6)
    cursor:SetPoint("CENTER", cursorAnchor, "CENTER")
    cursor:SetTexture(ClassSigil())
    cursor:SetSize(28, 28)
    cursor:Hide()
    -- A sigil does not point anywhere, so a short trail behind it shows which way it is going.
    local trail = {}
    for i = 1, 3 do   -- fainter, smaller copies behind
        local anchor = CreateFrame("Frame", nil, overlay)
        anchor:SetSize(1, 1)
        local dot = strokeLayer:CreateTexture(nil, "OVERLAY", nil, 5)
        dot:SetTexture(ClassSigil())
        dot:SetAlpha(.7 - (i - 1) * .2)
        dot:SetSize(24 - i * 4, 24 - i * 4)
        dot:SetPoint("CENTER", anchor, "CENTER")
        dot:Hide()
        trail[i] = { anchor = anchor, dot = dot }
    end
    local function HideTrail()
        for _, mark in ipairs(trail) do mark.dot:Hide() end
    end
    local function Position(region, x, y, offset)
        region:ClearAllPoints()
        region:SetPoint("CENTER", canvas, "TOPLEFT", x * canvas:GetWidth() + (offset or 0), -y * canvas:GetHeight())
    end
    local function Text(size, y, height, color)
        local label = UI.Text(panel, size, size >= 16, color, true)
        label:SetPoint("TOPLEFT", 12, -y)
        label:SetSize(width - 24, height)
        label:SetJustifyV("TOP")
        return label
    end
    if not options.overlay then Text(17, 11, 24, UI.GOLD):SetText("Dungeon Routes") end
    panel.status = Text(13, 36, 42, UI.MUTED)
    panel.caption = Text(15, 136, 21, UI.GOLD)
    local noteScroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    noteScroll:SetPoint("TOPLEFT", 12, -158)
    noteScroll:SetSize(width - 43, 106)
    local noteBody = CreateFrame("Frame", nil, noteScroll)
    noteBody:SetSize(noteScroll:GetWidth(), 1)
    noteScroll:SetScrollChild(noteBody)
    if R.QuietForged then R.QuietForged.Scroll(noteScroll, { shared = true }) else R.CraftLook.ScrollRail(noteScroll) end
    panel.noteScroll = noteScroll
    panel.note = UI.Text(noteBody, options.overlay and 13 or 14, false, UI.IVORY, true)
    panel.note:SetPoint("TOPLEFT")
    panel.note:SetWidth(noteBody:GetWidth())
    panel.note:SetJustifyV("TOP")
    local function SetNote(text)
        panel.note:SetHeight(0)
        UI.Set(panel.note, text)
        local height = math.max(18, math.ceil(panel.note:GetStringHeight()) + 2)
        panel.note:SetHeight(height)
        noteBody:SetHeight(height)
        noteScroll:SetVerticalScroll(0)
        if noteScroll.materialRail then noteScroll.materialRail.Fit(height) end
    end
    function panel.ResizeNote()
        local text = panel.note:GetText()
        SetNote(text)
    end
    panel.input = UI.Edit(panel, 12, 105, width - 24, "Instruction for next stop", nil, false, A.Store.LIMITS.routeNote)

    local function RestingPlaybackLabel()
        local point = panel.points and panel.points[panel.step]
        panel.play:SetText(PausesPreview(point) and "Continue" or "Play")
    end
    local function Stop()
        panel.playing = false
        panel:SetScript("OnUpdate", nil)
        if options.overlay then cursor:Hide() end
        HideTrail()
        RestingPlaybackLabel()
    end
    local geometry
    local function DrawMap()
        painter:Begin()
        local points = panel.points
        local mapWidth, mapHeight = canvas:GetWidth(), canvas:GetHeight()
        local scale = panel.symbolScale or 1
        local glyphScale = options.strokeParent and 1 or scale
        if not geometry or geometry.points ~= points or geometry.floor ~= panel.floor
            or geometry.width ~= mapWidth or geometry.height ~= mapHeight then
            geometry = { points = points, floor = panel.floor, width = mapWidth, height = mapHeight, order = {}, legs = {} }
            for i = 1, #points - 1 do
                if points[i].floor == panel.floor then
                    local leg = Routing.PreviewContinuation(points[i], mapWidth, mapHeight)
                        or Routing.PreviewLeg(points, i, mapWidth, mapHeight)
                    if leg then
                        geometry.legs[i] = leg
                        if leg.length > 0 then geometry.order[#geometry.order + 1] = i end
                    end
                end
            end
        end
        local activeLeg = geometry.legs[panel.step]
        local usedAnchors = 0
        local function Anchor(x, y, offset)
            usedAnchors = usedAnchors + 1
            local anchor = anchors[usedAnchors]
            if not anchor then
                anchor = CreateFrame("Frame", nil, overlay)
                anchor:SetSize(1, 1)
                anchors[usedAnchors] = anchor
            end
            Position(anchor, x, y, offset)
            return anchor
        end
        local function Stroke(vertices, thickness, r, g, b, alpha)
            for i = 2, #vertices do
                painter:Line(0, 0, 0, 0, r, g, b, alpha, thickness, vertices[i - 1], vertices[i])
            end
        end
        panel.arrows = panel.arrows or {}
        local arrowCount, activeArrowCount = 0, 0
        local ctx = R.QuietForged.Context(parent)
        local function DrawLeg(leg, active, past)
            local r, g, b = ctx:Color(past and "success" or "accentText")
            if active then r, g, b = ctx:Color("bodyText") end
            local vertices = {}
            for i, point in ipairs(leg) do vertices[i] = Anchor(point[1], point[2]) end
            Stroke(vertices, active and 8 or 5, active and .58 or .14, active and .25 or .10, .04, .96)
            Stroke(vertices, active and 4 or 2.5, r, g, b, .99)
            if not options.overlay or past then return end
            local count = Routing.DirectionCount(leg.length, scale, active)
            if not active then count = math.min(count, 64 - arrowCount) end
            for slot = 1, count do
                arrowCount = arrowCount + 1
                local arrow = panel.arrows[arrowCount]
                if not arrow then
                    arrow = strokeLayer:CreateTexture(nil, "OVERLAY", nil, 4)
                    arrow:SetTexture(routeArrow)
                    panel.arrows[arrowCount] = arrow
                end
                arrow.active = active
                if active then activeArrowCount = activeArrowCount + 1 end
                local x, y, angle = Routing.PreviewSample(leg, slot / (count + 1), mapWidth, mapHeight)
                arrow:SetSize((active and 21 or 15) / glyphScale, (active and 21 or 15) / glyphScale)
                arrow:SetVertexColor(r, g, b, active and 1 or .78)
                if arrow.SetRotation then arrow:SetRotation(angle) end
                arrow:ClearAllPoints()
                arrow:SetPoint("CENTER", Anchor(x, y), "CENTER")
                arrow:Show()
            end
        end
        -- The stretch between the last boss killed and the next one: a soft band under the path, not a position.
        local stretch = panel.stretch
        local gold, path = UI.GOLD, {}
        for index = stretch and stretch[1] or 1, stretch and stretch[2] - 1 or 0 do
            local leg = geometry.legs[index]
            if leg and leg.length > 0 then
                local vertices = {}
                for i, point in ipairs(leg) do
                    vertices[i] = Anchor(point[1], point[2])
                    path[#path + 1] = point
                end
                Stroke(vertices, 14, gold[1], gold[2], gold[3], .22)
            end
        end
        local x, y, radius = Routing.ApproximateArea(path, mapWidth, mapHeight)
        panel.area = x and { x, y, radius } or nil
        panel.haze = panel.haze or {}
        for ring, size in ipairs({ 1, .9, .8, .7 }) do   -- faint stacked discs give the circle a soft edge
            local disc = panel.haze[ring]
            if not disc and x then
                disc = strokeLayer:CreateTexture(nil, "BACKGROUND", nil, -8 + ring)
                disc:SetTexture([[Interface\CharacterFrame\TempPortraitAlphaMask]])   -- smooth at any size
                disc:SetVertexColor(gold[1], gold[2], gold[3], .11)
                panel.haze[ring] = disc
            end
            if disc and x then
                local width = radius * 2 * size * (options.strokeParent and scale or 1)
                disc:SetSize(width, width)
                disc:ClearAllPoints(); disc:SetPoint("CENTER", Anchor(x, y), "CENTER")
                disc:Show()
            elseif disc then
                disc:Hide()
            end
        end
        for _, index in ipairs(geometry.order) do
            if index ~= panel.step then DrawLeg(geometry.legs[index], false, index < panel.step) end
        end
        if activeLeg and activeLeg.length > 0 then DrawLeg(activeLeg, true) end
        for i = arrowCount + 1, #panel.arrows do panel.arrows[i]:Hide() end
        panel.activeArrowCount = activeArrowCount
        panel.previewLeg = activeLeg
        panel.markers = panel.markers or {}
        local used, occupied = 0, {}
        for i, point in ipairs(points) do
            if point.floor == panel.floor and point.x and not point.hideMarker then
                local x, y = point.x, point.y
                if point.mapPin then x, y = unpack(point.mapPin) end
                if options.overlay then
                    used = used + 1
                    local marker = panel.markers[used]
                    if not marker then
                        marker = CreateFrame("Button", nil, strokeLayer)
                        marker.rim, marker.sizeRim = A.Cartography.MarkerDisc(marker, -4)
                        marker.back, marker.sizeBack = A.Cartography.MarkerDisc(marker, -2)
                        marker.back:SetVertexColor(.13, .08, .06)
                        marker.icon = marker:CreateTexture(nil, "OVERLAY")
                        marker.icon:SetPoint("CENTER")
                        marker:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                        marker:SetScript("OnClick", function(self, button)
                            if button == "RightButton" then
                                if options.onContext then options.onContext(self, self.point) end
                            else
                                panel:ChooseStop(self.index)
                            end
                        end)
                        UI.Tip(marker, function(self) return self.point.name end, function(self)
                            local note = self.point.note
                            if not (self.point.boss or self.point.quest) then return note end
                            return (note and (note .. "\n\n") or "") .. "Right-click for more."
                        end)
                        panel.markers[used] = marker
                    end
                    marker.index, marker.point = i, point
                    local texture, size, tint = MarkerVisual(point)
                    local active = i == panel.step
                    -- Icons grow with the zoom (up to twice the size), so a close look shows what each one is.
                    local grow = panel.symbolGrow or 1
                    local outer = (size + (active and 5 or 0)) * grow / glyphScale
                    marker:SetSize(outer, outer)
                    marker.sizeRim(outer); marker.sizeBack((size - 4) * grow / glyphScale)
                    -- A plain stop is a small round dot; the other icons carry their own margin.
                    local dot = texture == routeDot
                    if dot then texture = A.Cartography.CIRCLE end
                    local inner = (size - 10) * (dot and .6 or 1) * grow / glyphScale
                    marker.icon:SetSize(inner, inner)
                    if active then marker.rim:SetVertexColor(1, .84, .43)
                    else marker.rim:SetVertexColor(unpack(tint)) end
                    marker.icon:SetTexture(texture)
                    marker.icon:SetVertexColor(1, .96, .85, i < panel.step and .70 or 1)
                    local key = ("%.6f:%.6f"):format(x, y)
                    local shared = occupied[key] or 0
                    occupied[key] = shared + 1
                    local offset = shared % 2 == 1 and math.ceil(shared / 2) or -shared / 2
                    marker:ClearAllPoints()
                    marker:SetPoint("CENTER", Anchor(x, y, offset * 17 * grow / scale), "CENTER")
                    marker:Show()
                else
                    painter:Dot(x * mapWidth, -y * mapHeight, 15, point.source == "native" and .58 or .96, .76, .33, 1)
                end
            end
        end
        for i = used + 1, #panel.markers do panel.markers[i]:Hide() end
        painter:End()
        strokeLayer:Show()
        overlay:Show()
    end
    function panel:RevealArea()
        local haze = self.haze
        if not haze then return end
        R.Experience.Motion.Play(haze, "area", { duration = .5, ease = "out", rank = R.Experience.Motion.RANK.environment,
            apply = function(discs, value) for _, disc in ipairs(discs) do disc:SetAlpha(value) end end })
    end
    function panel:Redraw()
        if self.points and self:IsShown() then DrawMap() end
    end
    function panel:SizeMapSymbols(scale)
        if not options.overlay or self.symbolScale == scale then return end
        self.symbolScale = scale
        cursor:SetSize(30, 30)
        if self.points and self:IsShown() then DrawMap() end
    end
    local function TrackFloor(floor)
        if floor == panel.floor then return true end
        if not floor or not showFloor or not showFloor(floor) then return false end
        panel.floor = floor
        return true
    end
    local LayoutPanel
    local function Select(index, keepFloor)
        local points = panel.points
        panel.step = math.max(1, math.min(index, #points))
        local point = points[panel.step]
        local onFloor = point and (panel.plan and panel.plan.textOnly or point.floor == panel.floor
            or not keepFloor and TrackFloor(point.floor))
        DrawMap()
        HideTrail()
        cursor:SetShown(onFloor and point.x ~= nil and (not options.overlay or panel.playing) or false)
        if point then
            if cursor:IsShown() then Position(cursorAnchor, point.x, point.y) end
            local cue = Routing.Cue(point.kind) or (point.source == "native" and "Native" or "Manual")
            panel.caption:SetText(("%d of %d · %s"):format(panel.step, #points, cue))
            local text = (not options.overlay and point.name and (point.name .. "\n") or "")
                .. (point.approach and (point.approach .. "\n\n") or "")
                .. (point.note or "Continue to the marked stop.")
            local others = panel.step == 1 and panel.plan and panel.plan.otherEncounters
            if others then
                text = text .. "\n\nSee the TwichUI guide for " .. table.concat(others, ", ") .. "."
            end
            SetNote(onFloor and text or ((keepFloor and "Route continues on another floor.\n" or "Map floor unavailable.\n") .. text))
        else
            panel.caption:SetText(options.overlay and "Atlas" or "First stop")
            SetNote(options.overlay and "No route guidance for this map." or "Add an instruction and mark your first stopping point.")
        end
        panel.back:SetEnabled(panel.step > 1)
        panel.next:SetEnabled(panel.step < #points)
        if not panel.playing then RestingPlaybackLabel() end
        panel.stepSelect:Refresh()
        panel.details:SetShown(point and (point.boss or point.quest or point.toFloor) and true or false)
        panel.details:SetText(point and point.toFloor and "Show destination floor"
            or point and point.quest and "Open quest plan" or "View encounter")
        if LayoutPanel then LayoutPanel() end
        if options.onSelect then options.onSelect(panel, point) end
    end
    local function Button(label, x, y, w, action, kind)
        return UI.Button(panel, label, x, y, w, 26, action, kind)
    end
    local function Choose(index)
        Stop()
        panel.elapsed = nil
        Select(index)
        if options.onStep then options.onStep(panel.step) end
    end
    panel.ChooseStop = function(_, index) Choose(index) end
    panel.back = Button("Back", 12, 103, 62, function() Choose(panel.step - 1) end)
    panel.play = Button("Play", 81, 103, 82, function()
        if panel.playing then Stop(); panel.play:SetText("Resume"); return end
        if options.onPlay then options.onPlay() end
        if panel.step == #panel.points then Select(1) end
        local point = panel.points[panel.step]
        if PausesPreview(point) and not point.continuation then
            Select(panel.step + 1)
        end
        panel.playing = true
        panel.play:SetText("Pause")
        if options.overlay and panel.previewLeg and panel.previewLeg.length > 0 then cursor:Show() end
        local passed = panel.elapsed or 0
        panel:SetScript("OnUpdate", function(_, elapsed)
            passed = passed + elapsed
            -- One press walks one step: stop on the next mark and wait there for the player.
            if passed >= secondsPerStop then
                panel.elapsed = nil
                Select(panel.step + 1)
                Stop()
                return
            end
            panel.elapsed = passed
            if cursor:IsShown() and not (R.NavPrefs and R.NavPrefs.ReducedMotion()) then
                local progress = passed / secondsPerStop
                local x, y = Routing.PreviewSample(panel.previewLeg, progress, canvas:GetWidth(), canvas:GetHeight())
                if x then
                    Position(cursorAnchor, x, y)
                    for i, mark in ipairs(trail) do
                        local behind = progress - i * .07
                        local bx, by
                        if behind > 0 then
                            bx, by = Routing.PreviewSample(panel.previewLeg, behind, canvas:GetWidth(), canvas:GetHeight())
                        end
                        if bx then Position(mark.anchor, bx, by) end
                        mark.dot:SetShown(bx ~= nil)
                    end
                end
            end
        end)
    end, "confirmation")
    panel.next = Button("Next", 170, 103, 62, function() Choose(panel.step + 1) end)
    function panel:Restart() Choose(1) end
    function panel.StopChoices()
        local choices = {}
        for i, point in ipairs(panel.points or {}) do
            local cue = Routing.Cue(point.kind)
            choices[i] = { text = ("%d. %s%s"):format(i, cue and (cue .. ": ") or "", point.name or ("Stop " .. i)),
                checked = panel.step == i, action = function() Choose(i) end }
        end
        return choices
    end
    panel.stepSelect = UI.Dropdown(panel, 12, 367, 220, function()
        local point = panel.points and panel.points[panel.step]
        return point and (point.name or ("Stop " .. panel.step)) or "Choose stop"
    end, panel.StopChoices, "Route stops")
    panel.details = Button("View encounter", 12, 302, 220, function()
        local point = panel.points[panel.step]
        if point.toFloor then
            Stop()
            local nextPoint = panel.points[panel.step + 1]
            if nextPoint and nextPoint.floor == point.toFloor then Choose(panel.step + 1)
            end
        elseif openStep then
            openStep(point)
        end
    end)
    panel.detours = UI.Segment(panel, "Quest detours", 12, 335, 220, function()
        panel.includeDetours = not panel.includeDetours
        panel.step = 1
        panel:Refresh()
    end)
    function panel.RouteChoices()
        local choices = {}
        local function Add(name, mode)
            choices[#choices + 1] = { text = name, checked = panel.mode == mode, action = function()
                if options.onPlanChanged then options.onPlanChanged() end
                panel.mode, panel.step, panel.message = mode, 1, nil
                panel:Refresh()
            end }
        end
        for _, named in ipairs(A.RouteData.MappedChoices and A.RouteData.MappedChoices(panel.inst) or {}) do
            Add(named.title, "mapped:" .. named.id)
        end
        if A.RouteData.Get(panel.inst) then Add("TwichUI guide", "prebuilt") end
        if panel.savedRoute then Add("Private route", "recorded") end
        if options.bossPreview and Routing.Available(panel.inst, panel.floor) then
            choices[#choices + 1] = { text = "Boss order", action = options.bossPreview }
        end
        if not options.overlay and panel.canRecord then
            choices[#choices + 1] = { text = "Record a private route", action = function() panel:StartPrivateRecording() end }
        end
        return choices
    end
    panel.choose = UI.Dropdown(panel, 12, 75, 220, function()
        return panel.mode == "recorded" and "Private route" or panel.plan and panel.plan.title or "TwichUI guide"
    end, panel.RouteChoices, "Choose a route")

    local function Act(action, message, ...)
        local ok, why = action(...)
        panel.message = ok and message or why
        panel.confirm:Hide()
        mapClick:Hide()
        if ok then panel.input:SetText(""); panel.input:ClearFocus() end
        panel:Refresh()
    end
    function panel:StartPrivateRecording()
        Act(Recorder.Start, "Add stops in order as you play.", panel.inst, panel.floor)
    end
    panel.record = Button("Route options", 12, 75, 106, function(button)
        local entries = {
            { text = "Record a private route", disabled = not panel.canRecord, action = function() panel:StartPrivateRecording() end },
        }
        if options.bossPreview and Routing.Available(panel.inst, panel.floor) then
            entries[#entries + 1] = { text = "Boss order", action = options.bossPreview }
        end
        UI.Menu(button, "Route options", entries, 196)
    end)
    panel.track = Button("Start Guidance", 12, 269, 106, function()
        local ok = A.Tracker.StartRoute(panel.mode, panel.includeDetours, panel.inst, panel.step)
        panel.message = ok and "Route instructions are open in Dungeon Tracker." or "Enter this dungeon with the Dungeon Tracker visible."
        panel:Refresh()
        if ok and options.onStart then options.onStart() end
    end)
    panel.pop = Button("Pop Out Map", 126, 269, 106, function()
        Routing.ShowPopout(panel.inst, panel.floor, panel.mode, panel.step, panel.includeDetours)
    end)
    -- Journal layout, top to bottom: route picker, step caption, instruction text (fills the free space),
    -- then the action buttons, the transport row and the stop dropdown anchored to the bottom edge.
    -- Draft recording keeps the original fixed layout, and the pop-out map arranges its own panel.
    function LayoutPanel()
        if options.overlay then return end
        local gap, inner = 6, width - 24
        local function Bottom(region, y, x, w)
            region:ClearAllPoints()
            region:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", x or 12, y)
            if w then region:SetWidth(w) end
        end
        if panel.input:IsShown() then
            panel.caption:ClearAllPoints(); panel.caption:SetPoint("TOPLEFT", 12, -136)
            panel.noteScroll:ClearAllPoints(); panel.noteScroll:SetPoint("TOPLEFT", 12, -158)
            panel.noteScroll:SetSize(width - 43, 106)
            return
        end
        local half, third = (inner - gap) / 2, (inner - 2 * gap) / 3
        local y = 12
        Bottom(panel.stepSelect, y, 12, inner); if panel.stepSelect:IsShown() then y = y + 32 end
        Bottom(panel.back, y, 12, third)
        Bottom(panel.play, y, 12 + third + gap, third)
        Bottom(panel.next, y, 12 + 2 * (third + gap), third); if panel.back:IsShown() then y = y + 32 end
        Bottom(panel.track, y, 12, half)
        Bottom(panel.pop, y, 12 + half + gap, half); if panel.track:IsShown() then y = y + 32 end
        if panel.detours:IsShown() then Bottom(panel.detours, y, 12, inner); y = y + 32 end
        if panel.details:IsShown() then Bottom(panel.details, y, 12, inner); y = y + 32 end
        local top = panel.choose:IsShown() and 108 or (panel.record:IsShown() and 108 or 82)
        panel.caption:ClearAllPoints(); panel.caption:SetPoint("TOPLEFT", 12, -top)
        panel.noteScroll:ClearAllPoints()
        panel.noteScroll:SetPoint("TOPLEFT", 12, -(top + 24))
        panel.noteScroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -31, y + 2)
        noteBody:SetWidth(width - 43)
        panel.note:SetWidth(width - 43)
        panel.ResizeNote()
    end
    panel.here = Button("Mark here", 12, 269, 106, function()
        Act(Recorder.MarkHere, "Stop added from your native map position.", panel.input:GetText())
    end)
    panel.manual = Button("Mark on map", 126, 269, 106, function()
        panel.confirm:Hide()
        mapClick:SetShown(not mapClick:IsShown())
        panel.status:SetText(mapClick:IsShown() and "Click your known position on the dungeon map." or "Map marking cancelled.")
    end)
    mapClick:SetScript("OnClick", function()
        local x, y = GetCursorPosition()
        local scale = canvas:GetEffectiveScale()
        local left, top = canvas:GetLeft(), canvas:GetTop()
        if left and top and scale > 0 then
            Act(Recorder.MarkMap, "Manual stop added.", (x / scale - left) / canvas:GetWidth(),
                (top - y / scale) / canvas:GetHeight(), panel.input:GetText())
        end
    end)
    panel.save = Button("Save route", 12, 302, 106, function()
        mapClick:Hide()
        local draft = not options.overlay and Recorder.Draft()
        if draft and draft.replaces then
            panel.status:SetText("Replace your existing saved route with this draft?")
            panel.confirm:Show()
            return
        end
        panel.mode = "recorded"
        Act(Recorder.Save, "Route saved locally.")
    end, "confirmation")
    panel.discard = Button("Discard draft", 126, 302, 106, function()
        Act(Recorder.Cancel, "Draft discarded.")
    end)
    panel.confirm = Button("Replace saved route", 12, 335, width - 24, function()
        panel.mode = "recorded"
        Act(Recorder.Save, "Saved route replaced.", true)
    end, "danger")
    panel.confirm:Hide()
    panel.undo = Button("Undo last mark", 12, 367, 134, function()
        Act(Recorder.Undo, "Last mark removed.")
    end)
    UI.Tip(panel.record, "Record a private route", function() return panel.startReason end)
    UI.Tip(panel.track, "Show route instructions in Dungeon Tracker", "Available during an active run in this dungeon with Dungeon Tracker visible.")
    UI.Tip(panel.stepSelect, "Route stops", function()
        local source = panel.plan and panel.plan.source
        local point = panel.points and panel.points[panel.step]
        return (point and point.note or "") .. (source and ("\nSource · " .. source.name) or "")
    end)

    function panel:Refresh(keepFloor, keepStep)
        Stop()
        self.elapsed = nil
        local draft = Recorder.Draft()
        if draft and (draft.instance ~= self.inst.instance or draft.floor ~= self.floor) then draft = nil end
        local floor = Recorder.Floor(self.inst)
        local saved = floor and floor == self.floor and Recorder.Get(self.inst.instance, floor)
        local prebuilt = not draft and A.RouteData.Get(self.inst)
        self.savedRoute = saved
        if self.mode == "recorded" and not saved then self.mode = Routing.DefaultMode(self.inst) end
        if not prebuilt and saved then self.mode = "recorded" end
        local full = not draft and self.mode ~= "recorded" and Routing.Plan(self.inst, true, self.mode)
        if not full and prebuilt and self.mode ~= "recorded" then
            self.mode = "prebuilt"
            full = Routing.Plan(self.inst, true, self.mode)
        end
        local hasDetours = false
        for _, point in ipairs(full and full.steps or {}) do
            if point.kind == "quest" and point.optional then hasDetours = true; break end
        end
        self.plan = full and (self.includeDetours and full or Routing.Plan(self.inst, false, self.mode))
        local marked = draft or self.mode == "recorded" and saved
        self.points = marked and marked.points or self.plan and self.plan.steps or {}
        geometry = nil
        for _, point in ipairs(self.points) do
            if marked then
                point.floor = marked.floor
            else
                local pin = (not self.plan.landmarkFloor or self.floor == self.plan.landmarkFloor) and point.pin
                point.x, point.y = pin and pin[1] or nil, pin and pin[2] or nil
                point.landmark = self.plan.coverage ~= "waypoints" or point.pinSource == "client"
            end
        end
        local start, reason = Recorder.CanStart(self.inst, self.floor)
        self.canRecord, self.startReason = start == true, reason
        self.status:SetText(self.message or (draft and "Add stops in order as you play."
            or self.plan and (self.plan.title .. (self.plan.textOnly and not self.floor and "\nLandmarks · No floor map"
                or self.plan.approximate and "\nApproximate route · Confirm junctions"
                or self.plan.hasMapGaps and "\nPartial map · Some passages uncharted"
                or self.plan.coverage == "waypoints" and "\nMap guide · Corridor preview"
                or self.plan.partialGeometry and "\nSome corridor segments verified" or "\nLandmarks · No drawn path"))
            or marked and "Private route · Your marked stops."
            or reason))
        self.choose:SetShown(not draft and #self.RouteChoices() > 1); self.choose:Refresh()
        local bossPreview = options.bossPreview and Routing.Available(self.inst, self.floor)
        self.record:SetShown(not options.overlay and not draft and (bossPreview or floor ~= nil and floor == self.floor)
            and (bossPreview or not prebuilt or start == true) and not self.choose:IsShown())
        self.record:SetEnabled(start == true or bossPreview == true)
        self.record:ClearAllPoints()
        self.record:SetPoint("TOPLEFT", 12, -75)
        self.track:SetShown(not draft and #self.points > 0)
        self.track:SetEnabled(A.Tracker.CanStartRoute(self.inst))
        self.pop:SetShown(not options.overlay and not draft and #self.points > 0)
        for _, button in ipairs({ self.input, self.here, self.manual, self.save, self.discard, self.undo }) do button:SetShown(draft ~= nil) end
        for _, button in ipairs({ self.back, self.play, self.next, self.stepSelect }) do button:SetShown(not draft and #self.points > 0) end
        self.detours:SetShown(not draft and self.plan and hasDetours or false); self.detours:Select(self.includeDetours)
        self.save:SetEnabled(#self.points >= 2)
        self.undo:SetEnabled(#self.points > 0)
        self.caption:SetShown(draft ~= nil or #self.points > 0)
        self.noteScroll:SetShown(self.caption:IsShown())
        if keepFloor and not keepStep and not draft then
            for index, point in ipairs(self.points) do
                if point.floor == self.floor then self.step = index; break end
            end
        end
        Select(draft and #self.points or self.step, keepFloor)
    end

    panel:SetScript("OnHide", function(self)
        Stop()
        self.confirm:Hide()
        mapClick:Hide()
        cursor:Hide()
        strokeLayer:Hide()
        overlay:Hide()
        self.message, self.step, self.needsRefresh, self.elapsed = nil, 1, true, nil
    end)
    function panel:ShowRoute(inst, floor, keepFloor, keepStep)
        local changedInstance, changedFloor = self.inst ~= inst, self.floor ~= floor
        if changedInstance then self.mode, self.step, self.message = Routing.DefaultMode(inst), 1, nil end
        self.inst, self.floor = inst, floor
        if not self:IsShown() or self.needsRefresh or changedInstance or changedFloor then
            if changedFloor and not changedInstance and not keepStep and self.plan then
                for i, point in ipairs(self.points) do if point.floor == floor then self.step = i; break end end
            end
            self:Show()
            self:Refresh(keepFloor, keepStep)
            self.needsRefresh = false
        else
            local canRecord, reason = Recorder.CanStart(inst, floor)
            if (canRecord == true) ~= self.canRecord and not self.playing then
                self.message = nil
                self:Refresh(keepFloor, keepStep)
            elseif self.track:IsShown() then
                self.track:SetEnabled(A.Tracker.CanStartRoute(inst))
            end
        end
    end

    function panel:ShowTrackerStep(mode, step, includeDetours, keepFloor, keepStep)
        self.mode, self.step, self.includeDetours = mode, step, includeDetours
        self:Refresh(keepFloor, keepStep)
    end
    return panel
end

local popout
local MAP_W, MAP_H = 1002, 668

-- The strip names the floor only when that says something: a floor that is just the dungeon's own name is left blank
-- (and drops out of the longer labels).
local function FloorLabel(map, name, suffix)
    local same = map.inst and (name == map.inst.name or name == nil)
    if suffix then return same and suffix or (name .. " · " .. suffix) end
    return same and "" or name
end

local function PaintPopout(map, id)
    local selected
    for _, floor in ipairs(map.floors) do
        if floor[1] == id then selected = floor; break end
    end
    if id and not selected and (not map.backdrop or map.backdrop[1] ~= id) then return false end
    map.floor = selected
    map.landmarkMode = map.browseStops or (selected and selected.unavailable) or not (selected or map.backdrop)
    local floor = not map.landmarkMode and (selected or map.backdrop)
    map.atlasArt = A.Cartography.Paint(map.atlasTexture, map.inst.instance, floor)
    map.atlasFloor = map.atlasArt and floor
    A.Cartography.PaintLandmarks(map, map.canvas, map.inst, nil, nil, false)
    map.canvas:SetShown(not map.landmarkMode)
    map.mapControls:SetShown(floor ~= nil and not map.landmarkMode and not map.compact)
    map.stops:SetShown(map.landmarkMode == true)
    map.approachToggle:SetShown(not (selected and selected.unavailable) and (selected ~= nil or map.backdrop ~= nil))
    map.approachToggle:SetText(map.landmarkMode and (map.hasInterior and "Dungeon map" or "Entrance map") or "Route stops")
    map.guidance:SetPoint("RIGHT", map.approachToggle:IsShown() and -209 or -105, 0)
    map.floorName:SetPoint("RIGHT", map.approachToggle:IsShown() and -319 or -217, 0)
    local selectableFloors = #map.floors > 1 and not map.landmarkMode
    map.floorSelect:SetShown(selectableFloors)
    map.floorName:SetShown(not selectableFloors)
    map.positionBinding = floor and (selected or map.backdropKind == "minimap")
        and A.DungeonPosition.BindMap(map.inst.instance, floor, selected ~= nil and not floor.atlasOnly) or nil
    if not floor then
        for _, tile in ipairs(map.tiles) do tile:Hide() end
        if map.twin then map.twin:Hide() end
        if not map.browseStops or not (selected or map.backdrop) then map.canvas:SetSize(MAP_W, MAP_H) end
        local label = selected and selected.unavailable and selected[2] or nil
        map.floorName:SetText(label and FloorLabel(map, label, "Interior map unavailable")
            or map.hasInterior and "Route stops" or "Route stops · Interior map unavailable")
        return true
    end
    local width, height, tileWidth, tileHeight = floor[4] or MAP_W, floor[5] or MAP_H, floor[6] or 256, floor[7] or 256
    local left, top, right, bottom = 0, 0, width, height
    if floor[8] then left, top, right, bottom = unpack(floor[8]) end
    local columns = math.ceil(width / tileWidth)
    map.canvas:SetSize(right - left, bottom - top)
    local tileCount = map.atlasArt and 0 or #floor[3]
    for i = 1, tileCount do
        local file = floor[3][i]
        local texture = map.tiles[i] or map.canvas:CreateTexture(nil, "ARTWORK")
        map.tiles[i] = texture
        local piece = floor.pieces and floor.pieces[i]
        texture.file = nil
        if piece then
            local x, y, w, h = unpack(piece)
            texture:ClearAllPoints(); texture:SetPoint("TOPLEFT", x, -y); texture:SetSize(w, h)
            A.Journal.PaintMapPiece(texture, file, piece)
            texture:Show()
        else
            local x, y = (i - 1) % columns * tileWidth, math.floor((i - 1) / columns) * tileHeight
            local x0, y0, x1, y1 = math.max(x, left), math.max(y, top), math.min(x + tileWidth, right), math.min(y + tileHeight, bottom)
            local visible = file ~= 0 and x1 > x0 and y1 > y0
            if visible then
                texture:ClearAllPoints(); texture:SetPoint("TOPLEFT", map.canvas, "TOPLEFT", x0 - left, top - y0); texture:SetSize(x1 - x0, y1 - y0)
                texture.file = file
                texture:SetTexture(file); texture:SetDrawLayer("ARTWORK", 0)
                texture:SetTexCoord((x0 - x) / tileWidth, (x1 - x) / tileWidth, (y0 - y) / tileHeight, (y1 - y) / tileHeight)
            end
            texture:SetShown(visible)
        end
    end
    for i = tileCount + 1, #map.tiles do map.tiles[i]:Hide() end
    -- The live client can leave the first tile of this window undrawn, so a second copy of it sits underneath.
    local first = tileCount > 0 and map.tiles[1]
    if first and first:IsShown() and first.file then
        local twin = map.twin or map.canvas:CreateTexture(nil, "ARTWORK", nil, -1)
        map.twin = twin
        twin:ClearAllPoints(); twin:SetAllPoints(first)
        twin:SetTexture(first.file); twin:SetTexCoord(first:GetTexCoord()); twin:Show()
    elseif map.twin then
        map.twin:Hide()
    end
    if map.atlasArt then
        map.floorName:SetText(map.atlasArt.detail)
    elseif selected then
        map.floorName:SetText(FloorLabel(map, floor[2]))
    elseif map.backdropKind == "approach" then
        map.floorName:SetText(FloorLabel(map, floor[2], "Entrance approach · Interior unavailable"))
    elseif map.inst.id == 43 then
        map.floorName:SetText("Dungeon overhead · Landmark guide")
    elseif floor.pieces then
        map.floorName:SetText(FloorLabel(map, floor[2], "Overhead excerpt · No live route overlay"))
    else
        map.floorName:SetText(FloorLabel(map, floor[2], "Dungeon overhead"))
    end
    return true
end

local FADED_ALPHA = .35

local function SetOpacity(frame, opacity)
    frame.face:SetAlpha(opacity)
    frame.face.rim:SetAlpha(opacity > 0 and math.min(1, opacity + .2) or 0)
end

local function OpenRouteStep(inst, point)
    local quest = point.quest and A.Content.QuestByID(point.quest)
    if quest then
        A.Open("journal", { instance = quest.instance.id, tab = "quests", questID = point.quest, questTree = true })
    elseif point.boss then
        A.Open("journal", { instance = inst.id, tab = "bosses", boss = point.boss })
    end
end

local function BuildPopout()
    local store = A.Store
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetFrameStrata("DIALOG"); frame:SetClampedToScreen(true); frame:EnableMouse(true)
    frame:SetMovable(true); frame:SetResizable(true); frame:SetResizeBounds(480, 340, 960, 800)
    frame.face = R.CraftLook.PanelFace(frame, "espresso")
    -- No header: the window is meant to stay up while playing. The strip above the map drags it, the gear holds every
    -- former header action, and a small close box sits in the top corner.
    local function MakeDraggable(handle)
        handle:EnableMouse(true); handle:RegisterForDrag("LeftButton")
        handle:SetScript("OnDragStart", function() if not store.Get("routeMapLocked") then frame:StartMoving() end end)
        handle:SetScript("OnDragStop", function()
            if not store.Get("routeMapLocked") then frame:FinishMove() end
        end)
    end
    function frame:FinishMove()
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        local cx, cy = UIParent:GetCenter()
        local scale = self:GetScale()
        if x and y and cx and cy then
            store.Set("routeMapX", x * scale - cx); store.Set("routeMapY", y * scale - cy)
        end
    end
    frame.tiles = {}
    frame.view = CreateFrame("Frame", nil, frame)
    frame.view:SetPoint("TOPLEFT", 8, -8); frame.view:SetPoint("BOTTOMRIGHT", -8, 116)
    if frame.view.SetClipsChildren then frame.view:SetClipsChildren(true) end
    frame.view:EnableMouse(true); frame.view:EnableMouseWheel(true)
    frame.view.face = R.CraftLook.PanelFace(frame.view, "espresso")
    frame.chart = frame.view:CreateTexture(nil, "BACKGROUND", nil, 2)
    frame.chart:SetPoint("TOPLEFT", 2, -2); frame.chart:SetPoint("BOTTOMRIGHT", -2, 2)
    frame.chart:SetTexture(UI.ADV .. "tank-assist-chart")
    frame.mapViewport = CreateFrame("Frame", nil, frame.view)
    frame.mapViewport:SetPoint("TOPLEFT", 6, -33); frame.mapViewport:SetPoint("BOTTOMRIGHT", -42, 7)
    if frame.mapViewport.SetClipsChildren then frame.mapViewport:SetClipsChildren(true) end
    frame.canvas = CreateFrame("Frame", nil, frame.mapViewport)
    frame.canvas:SetPoint("CENTER"); frame.canvas:SetSize(MAP_W, MAP_H)
    frame.atlasTexture = frame.canvas:CreateTexture(nil, "ARTWORK")
    frame.atlasTexture:SetAllPoints(); frame.atlasTexture:Hide()
    frame.openAtlasBoss = function(key)
        A.Window.Open("journal", { instance = frame.inst.id, tab = "bosses", boss = key })
        frame:Hide()
    end
    local strip = CreateFrame("Frame", nil, frame.view)
    strip:SetPoint("TOPLEFT", 7, -7); strip:SetPoint("TOPRIGHT", -34, -7); strip:SetHeight(24)
    strip:SetFrameLevel(frame.canvas:GetFrameLevel() + 8)
    frame.strip = strip
    frame.floorName = UI.Text(strip, 14, "strong", UI.IVORY)
    frame.floorName:SetPoint("LEFT", 7, 0); frame.floorName:SetPoint("RIGHT", -7, 0)
    MakeDraggable(strip)   -- no panel behind it: the buttons float over the view
    local close = R.FrameLook.Close(frame.view, function() frame:Hide() end)
    close:SetSize(22, 22); close:SetPoint("TOPRIGHT", -6, -8)
    close:SetFrameLevel(strip:GetFrameLevel() + 3)
    frame.close = close
    UI.Tip(close, "Close")

    frame.zoom, frame.panX, frame.panY = 1, 0, 0
    function frame:Transform()
        local scale = A.Cartography.Layout(self, self.mapViewport, self.canvas)
        if scale and self.symbolScale ~= scale then
            self.symbolScale = scale
            self.symbolGrow = math.max(1, math.min(2, math.sqrt(self.zoom or 1)))
            if self.panel then
                self.panel.symbolGrow = self.symbolGrow
                self.panel:SizeMapSymbols(scale)
            end
            local size = 24 * self.symbolGrow / scale
            for _, marker in ipairs(self.atlasMarkers or {}) do marker:SetSize(size, size) end
        end
    end
    function frame:ResetView()
        self.zoom, self.panX, self.panY = 1, 0, 0
        self:Transform()
    end
    local function Pointer()
        local x, y = GetCursorPosition()
        local unit = frame.view:GetEffectiveScale()
        return x / unit, y / unit
    end
    function frame:Zoom(delta, underPointer)
        local x, y
        if underPointer then
            local cx, cy = self.mapViewport:GetCenter()
            if cx and cy then
                x, y = Pointer()
                x, y = x - cx, y - cy
            end
        end
        A.Cartography.Zoom(self, delta, x, y)
        self:Transform()
    end
    frame.mapViewport:SetScript("OnSizeChanged", function() frame:Transform() end)
    frame.canvas:SetScript("OnSizeChanged", function() frame:Transform() end)
    frame.view:SetScript("OnMouseWheel", function(_, delta) if not frame.landmarkMode then frame:Zoom(delta, true) end end)
    frame.view:SetScript("OnMouseDown", function(view, button)
        if button ~= "LeftButton" or frame.landmarkMode then return end
        if frame.compact and frame.zoom <= 1 then
            if not store.Get("routeMapLocked") then frame.moving = true; frame:StartMoving() end
            return
        end
        local lastX, lastY = Pointer()
        view:SetScript("OnUpdate", function(self)
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then self:SetScript("OnUpdate", nil); return end
            local x, y = Pointer()
            if x == lastX and y == lastY then return end
            frame.panX, frame.panY = frame.panX + x - lastX, frame.panY + y - lastY
            frame:Transform()
            lastX, lastY = x, y
        end)
    end)
    frame.view:SetScript("OnMouseUp", function(view)
        view:SetScript("OnUpdate", nil)
        if frame.moving then frame.moving = false; frame:FinishMove() end
    end)
    local mapControls = CreateFrame("Frame", nil, frame.view)
    frame.mapControls = mapControls
    mapControls:SetPoint("TOPRIGHT", -6, -36); mapControls:SetSize(34, 126)
    mapControls:SetFrameLevel(frame.canvas:GetFrameLevel() + 8)
    frame.zoomIn = UI.Button(mapControls, "+", 1, 0, 32, 28, function() frame:Zoom(1) end)
    frame.zoomOut = UI.Button(mapControls, "−", 1, 31, 32, 28, function() frame:Zoom(-1) end)
    frame.fit = UI.Button(mapControls, "Fit", 1, 62, 32, 28, function() frame:ResetView() end)
    frame.center = UI.IconButton(mapControls, R.PATH .. [[media\textures\maptool-navigate]], 29, function() frame:CenterPosition() end)
    frame.center:SetPoint("TOPLEFT", 2, -93)
    UI.Tip(frame.fit, "Fit the floor", "Zoom out farther to see the full illustration.")

    local stopHeight = 30
    frame.stops = UI.List(frame.view, 6, 37, 500, 634, {
        rowHeight = stopHeight,
        build = function(row)
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetPoint("LEFT", 10, 0); row.icon:SetSize(20, 20)
            row.sequence = UI.Text(row, 13, "strong", UI.MUTED)
            row.sequence:SetPoint("LEFT", 38, 0); row.sequence:SetWidth(24)
            row.label = UI.Text(row, 15, "strong", UI.IVORY)
            row.label:SetPoint("LEFT", 66, 0); UI.FillWidth(row.label, row, 178)
            row.kind = UI.Text(row, 13, false, UI.MUTED)
            row.kind:SetPoint("RIGHT", -10, 0); row.kind:SetWidth(98); row.kind:SetJustifyH("RIGHT")
        end,
        selected = function(point) return point == frame.panel.points[frame.panel.step] end,
        paint = function(row, point, index)
            row.routeStep = index
            local icon = MarkerVisual(point)
            local boss = point.boss and A.Content.BossByKey(frame.inst, point.boss)
            if boss then UI.EncounterPortrait(row.icon, boss, frame.inst)
            else row.icon:SetTexture(icon or UI.Emblem("overview")) end
            UI.Set(row.sequence, tostring(index))
            UI.Set(row.label, point.name)
            UI.Set(row.kind, Routing.Cue(point.kind) or "Landmark")
        end,
        click = function(_, _, row) frame.panel:ChooseStop(row.routeStep) end,
    })
    frame.stops:SetPoint("TOPLEFT", frame.view, "TOPLEFT", 6, -38)
    function frame:SizeStops()
        local width = self.view:GetWidth() - 12
        if width < 190 then return end
        self.stops:SetWidth(width)
        for _, row in ipairs(self.stops.rows) do row:SetWidth(width - 14) end
        self.stops:SetVisibleRows(math.floor((self.view:GetHeight() - 46) / stopHeight))
        if self.landmarkMode then self.stops:Paint() end
    end
    function frame:PaintStops()
        if not self.landmarkMode then return end
        self.stops:SetData(self.panel.points, nil, self.panel.step)
    end
    frame.view:SetScript("OnSizeChanged", function() frame:SizeStops() end)
    frame.stops:Hide()

    frame.approachToggle = UI.Button(strip, "Route stops", nil, nil, 98, 24, function()
        local floor = frame.floor and frame.floor[1]
        frame.browseStops = not frame.browseStops
        if PaintPopout(frame, floor) then
            frame:Transform()
            frame:PaintStops()
            frame:Position(A.DungeonPosition and A.DungeonPosition.Snapshot())
        end
    end)
    frame.gear = UI.IconButton(strip, "", 22, nil, "Route map options",
        "Dungeon, guide actions, appearance and behavior.")
    UI.Icon(frame.gear.icon, "reminderTest", 22); UI.Icon(frame.gear.hl, "reminderTest", 22)   -- "Checklist" in the art picker
    frame.gear:SetPoint("RIGHT", -1, 0)
    frame.collapse = UI.Button(strip, "Compact", nil, nil, 74, 24, function() frame:SetCompact(true) end)
    frame.collapse:SetPoint("RIGHT", frame.gear, "LEFT", -4, 0)
    UI.Tip(frame.collapse, "Compact view", "Shrink to the map, with the next boss and step controls on top of it.")
    frame.approachToggle:SetPoint("RIGHT", frame.collapse, "LEFT", -4, 0)
    UI.Tip(frame.approachToggle, function()
        if not frame.landmarkMode then return "Browse all route stops" end
        return frame.hasInterior and "Return to the dungeon map" or "View the outdoor entrance"
    end, "Switch views without changing your selected stop.")

    local player = A.Cartography.PlayerMarker(frame.mapViewport, frame.canvas)
    frame.player = player
    local areaCard = CreateFrame("Frame", nil, frame.view)
    areaCard.face = R.CraftLook.PanelFace(areaCard, "espresso")
    areaCard:SetPoint("BOTTOMLEFT", 7, 7); areaCard:SetPoint("BOTTOMRIGHT", -12, 7); areaCard:SetHeight(20)
    areaCard:SetFrameLevel(frame.canvas:GetFrameLevel() + 8)
    frame.areaLabel = UI.Text(areaCard, 14, "strong", UI.IVORY)
    frame.areaLabel:SetPoint("LEFT", 7, 0)
    frame.positionStatus = UI.Text(areaCard, 13, false, UI.MUTED)
    frame.positionStatus:SetPoint("RIGHT", -7, 0)
    areaCard:Hide()
    UI.Tip(frame.center, function()
        if frame.playerX then return "Center on player" end
        return "Find player on the map"
    end, "Resume following the player’s floor when an exact position is available.")
    function frame:PositionFloor(id)
        if not PaintPopout(self, id) then return false end
        self:ResetView()
        self.panel.floor = id
        self.panel:Refresh(true, true)
        self.floorSelect:Refresh()
        return true
    end
    function frame:CenterPosition()
        self.positionFloorHeld, self.positionFloorState = false, nil
        if not self.playerX and self.positionBindings and not self.landmarkMode then
            local service = A.DungeonPosition
            local sample = service.Snapshot()
            local floor = service.MatchFloor(sample, self.positionBindings)
            if floor and self:PositionFloor(floor) then self:Position(sample, true) end
        end
        if not self.playerX then return self:ResetView() end
        A.Cartography.Center(self, self.canvas, self.playerX, self.playerY)
        self:Transform()
    end
    function frame:Position(sample, skipFloorFollow)
        local service = A.DungeonPosition
        local x, y, facing, liveFloor, point, reportedFloor, selectedID
        if service and self.positionBindings then
            liveFloor, point = service.MatchFloor(sample, self.positionBindings)
            reportedFloor = service.ReportedFloor(sample, self.positionBindings)
            local playerFloor = liveFloor or reportedFloor
            local selected = self.floor or self.backdrop
            selectedID = selected and selected[1]
            if playerFloor and playerFloor ~= selectedID and not skipFloorFollow and not self.positionFloorHeld
                and not self.landmarkMode and store.Get("routeMapFollowFloor") then
                local nextFloor
                self.positionFloorState, nextFloor = service.FollowFloor(sample, self.positionBindings, self.positionFloorState)
                if nextFloor and self:PositionFloor(nextFloor) then selectedID = nextFloor end
            elseif not skipFloorFollow then
                self.positionFloorState = nil
            end
            self.onPlayerFloor = liveFloor ~= nil and liveFloor == selectedID
        end
        if self.positionBinding and self.onPlayerFloor and not self.landmarkMode then
            x, y, facing = point.x, point.y, point.facing
        end
        self.playerX, self.playerY = x, y
        A.Cartography.PaintPlayer(player, self.canvas, x, y, facing, "tank", selectedID)
        self.center:SetShown(player:IsShown() or liveFloor ~= nil)   -- nothing to find without a position
        local status, area
        if not player:IsShown() and sample and self.inst and sample.instance == self.inst.instance and not self.landmarkMode then
            status = service.MapStatus(sample, liveFloor, reportedFloor, selectedID)
            area = service.AreaLabel(sample, self.inst.instance)
        end
        local showArea = not self.compact and (status ~= nil or area ~= nil or self.stretchText ~= nil)
        if showArea ~= areaCard:IsShown() then
            areaCard:SetShown(showArea)
            if not self.compact then self.mapViewport:SetPoint("BOTTOMRIGHT", -42, showArea and 31 or 7) end
        end
        if self.stretchText and not player:IsShown() and not self.landmarkMode then
            status, area = nil, self.stretchText
            if not self.compact and not areaCard:IsShown() then
                areaCard:Show()
                self.mapViewport:SetPoint("BOTTOMRIGHT", -42, 31)
            end
        end
        UI.Set(self.positionStatus, status or "")
        UI.Set(self.areaLabel, area or "")
        self.areaLabel:SetShown(area ~= nil)
        self.areaLabel:SetPoint("RIGHT", self.positionStatus, "LEFT", -10, 0)
        if player:IsShown() then
            if store.Get("routeMapFollow") and not self.view:GetScript("OnUpdate") then
                A.Cartography.Center(self, self.canvas, self.playerX, self.playerY)
                self:Transform()
            end
        end
    end

    -- Boss kills are all the game tells us about where the group has got to inside a dungeon.
    local function CurrentRun(inst)
        local runs = A.Runs
        local run = runs and runs.inside and runs.Current()
        local content = run and inst and runs.Content(run)
        if content and content.id == inst.id then return run end
    end
    function frame:Killed(point)
        local run = point.boss and CurrentRun(self.inst)
        local boss = run and A.Content.BossByKey(self.inst, point.boss)
        local kill = boss and A.Runs.BossKill(run, boss)
        if kill then return kill, boss, run end
        return nil, boss
    end
    function frame:FollowKills()
        local panel = self.panel
        local points = panel.points or {}
        local latest, latestKill, latestBoss, run
        for i, point in ipairs(points) do
            local kill, boss, current = self:Killed(point)
            if kill and (not latestKill or kill.t >= latestKill.t) then latest, latestKill, latestBoss, run = i, kill, boss, current end
        end
        local target
        if latest then
            for _, from in ipairs({ latest + 1, 1 }) do
                for i = from, #points do
                    if points[i].boss and not self:Killed(points[i]) then target = i; break end
                end
                if target then break end
            end
        end
        local nextBoss = target and A.Content.BossByKey(self.inst, points[target].boss)
        panel.stretch = target and { math.min(latest, target), math.max(latest, target) } or nil
        self.stretchText = nextBoss and ("Roughly between %s and %s"):format(latestBoss.name, nextBoss.name) or nil
        local key = latest and ("%s:%d:%s"):format(tostring(run.id), latest, tostring(latestKill.t))
        local moved = key ~= self.killKey
        self.killKey = key
        -- A new kill moves the step to that boss once, so Play shows the way on from there; the step controls are the
        -- player's until the next one. While the window
        -- follows the Dungeon Tracker, the Tracker owns the step.
        if moved and key and not self.follow then panel:ChooseStop(latest)
        else panel:Redraw() end
        if moved and key then panel:RevealArea() end
        self:Position(A.DungeonPosition and A.DungeonPosition.Snapshot(), true)
    end

    -- Right-click on a map icon: what the Adventure Journal knows about it.
    function frame.openMarkerMenu(marker, point)
        local inst = frame.inst
        local boss = point.boss and A.Content.BossByKey(inst, point.boss)
        local function Journal(tab, key)
            A.Open("journal", { instance = inst.id, tab = tab, boss = key })
        end
        local entries = {}
        if boss then
            entries[1] = { text = boss.name, header = true }
            entries[2] = { text = "Boss description", action = function() Journal("bosses", boss.key) end }
            entries[3] = { text = "Loot table", action = function() Journal("loot", boss.key) end }
        elseif point.quest then
            entries[1] = { text = "Quest plan", action = function() OpenRouteStep(inst, point) end }
        else
            return
        end
        entries[#entries + 1] = { text = "Adventure Guide", action = function() Journal("overview") end }
        UI.Menu(marker, "Map icon", entries, 236)
    end

    frame.panel = Routing.NewTankPanel(frame, frame.canvas, function(id)
        if not PaintPopout(frame, id) then return false end
        frame:ResetView()
        frame.floorSelect:Refresh()
        frame:Position(A.DungeonPosition and A.DungeonPosition.Snapshot(), true)
        return true
    end, function(point) OpenRouteStep(frame.inst, point); frame:Hide() end, {
        overlay = true,
        strokeParent = frame.mapViewport,
        onContext = function(marker, point) frame.openMarkerMenu(marker, point) end,
        onStep = function(step) if frame.follow then A.Tracker.SetRouteStep(step) end end,
        onPlay = function() frame.follow = false; frame:UpdateGuidance() end,
        onPlanChanged = function() frame.follow = false end,
        onStart = function() frame.follow = true; Routing.SyncPopout() end,
        onSelect = function(panel, point)
            local atlasFloor = frame.atlasFloor
            local hasRoutePins = A.Cartography.HasRoutePins(panel, atlasFloor)
            A.Cartography.PaintLandmarks(frame, frame.canvas, frame.inst, atlasFloor, frame.atlasArt,
                not frame.landmarkMode and not hasRoutePins, frame.openAtlasBoss)
            frame:SetAtlasOnly(frame.atlasArt ~= nil and #panel.points == 0)
            if not frame.landmarkMode and panel.plan and (panel.plan.approximate or panel.plan.hasMapGaps) then
                local name = frame.floor and FloorLabel(frame, frame.floor[2]) or ""
                local prefix = panel.plan.approximate and "Approximate route" or "Partial route"
                frame.floorName:SetText(name ~= "" and (prefix .. " · " .. name) or prefix)
            elseif not frame.landmarkMode and frame.inst.id == 43 and frame.backdropKind == "minimap" and frame.backdrop then
                frame.floorName:SetText(frame.atlasArt and frame.atlasArt.detail or panel.plan and panel.plan.partialGeometry
                    and "Dungeon overhead · Verified corridor segments" or "Dungeon overhead · Landmark guide")
            elseif not frame.landmarkMode then
                if frame.atlasArt then frame.floorName:SetText(frame.atlasArt.detail)
                elseif frame.floor then frame.floorName:SetText(FloorLabel(frame, frame.floor[2])) end
            end
            frame.floorSelect:Refresh()
            local upcoming
            for i = panel.step, #panel.points do
                if panel.points[i].boss and not frame:Killed(panel.points[i]) then upcoming = panel.points[i]; break end
            end
            UI.Set(frame.boss, upcoming and upcoming.name or "No further bosses listed")
            local boss = upcoming and A.Content.BossByKey(frame.inst, upcoming.boss)
            frame.bossIcon:SetShown(boss ~= nil)
            if boss then UI.EncounterPortrait(frame.bossIcon, boss, frame.inst) end
            frame.upcoming = upcoming
            UI.Set(frame.miniBoss, upcoming and upcoming.name or "")
            frame.miniBossIcon:SetShown(boss ~= nil)
            if boss then UI.EncounterPortrait(frame.miniBossIcon, boss, frame.inst) end
            frame.miniCaption:SetText(("Step %d of %d"):format(point and panel.step or 0, #panel.points))
            frame:SizeMiniBoss()
            local icon = point and MarkerVisual(point)
            frame.pullIcon:SetShown(icon ~= nil)
            if icon then frame.pullIcon:SetTexture(icon) end
            UI.Set(frame.pullLabel, point and point.name or "Current instruction")
            local canRead = point and (point.boss or point.quest or point.toFloor) and true or false
            frame.stepDetails:SetShown(canRead)
            if canRead then frame.stepDetails:SetText(point.toFloor and "Next floor" or point.quest and "Quest" or "Boss") end
            frame.pullLabel:SetPoint("RIGHT", canRead and -81 or -8, 0)
            frame:PaintStops()
            panel.caption:SetText(("Step %d of %d"):format(point and panel.step or 0, #panel.points))
            frame.progress:SetValue((panel.step - 1) / math.max(1, #panel.points - 1) * 100)
            frame:UpdateGuidance()
        end,
    })
    local panel = frame.panel
    panel:ClearAllPoints(); panel:SetPoint("BOTTOMLEFT", 8, 8); panel:SetPoint("BOTTOMRIGHT", -8, 8); panel:SetHeight(100)
    local function Place(region, point, relative, relativePoint, x, y, w, h)
        region:ClearAllPoints(); region:SetPoint(point, relative, relativePoint, x, y)
        if w then region:SetWidth(w) end
        if h then region:SetHeight(h) end
    end
    local guidance = CreateFrame("Frame", nil, panel)
    guidance:SetPoint("TOPLEFT", 7, -6); guidance:SetPoint("BOTTOMRIGHT", panel, "BOTTOM", 4, 7)
    local bossCard = CreateFrame("Frame", nil, panel)
    bossCard:SetPoint("TOPLEFT", guidance, "TOPRIGHT", 6, 0)
    bossCard:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -151, 7)
    guidance.face = R.CraftLook.PanelFace(guidance, "card")
    bossCard.face = R.CraftLook.PanelFace(bossCard, "card")
    frame.pullIcon = guidance:CreateTexture(nil, "ARTWORK")
    frame.pullIcon:SetPoint("TOPLEFT", 7, -4); frame.pullIcon:SetSize(20, 20)
    frame.pullLabel = UI.Text(guidance, 16, "strong", UI.GOLD)
    frame.pullLabel:SetPoint("TOPLEFT", 31, -5); frame.pullLabel:SetPoint("RIGHT", -8, 0)
    frame.stepDetails = UI.Button(guidance, "Details", nil, nil, 68, 22, function()
        panel.details:GetScript("OnClick")(panel.details, "LeftButton")
    end)
    frame.stepDetails:SetPoint("TOPRIGHT", -6, -4)
    frame.stepDetails:Hide()
    UI.Tip(frame.stepDetails, function() return panel.details:GetText() end)
    UI.Tip(guidance, function() return frame.pullLabel:GetText() end, function() return panel.note:GetText() end)
    local heading = UI.Text(bossCard, 16, true, UI.GOLD); heading:SetPoint("TOPLEFT", 8, -5); heading:SetText("Next Boss")
    frame.bossIcon = bossCard:CreateTexture(nil, "ARTWORK")
    frame.bossIcon:SetPoint("TOPLEFT", 8, -28); frame.bossIcon:SetSize(33, 33)
    frame.boss = UI.Text(bossCard, 16, "strong", UI.IVORY, true)
    frame.boss:SetPoint("TOPLEFT", 47, -26); frame.boss:SetHeight(60)
    UI.FillWidth(frame.boss, bossCard, 53)
    frame.boss:SetJustifyV("TOP")
    panel.noteScroll:SetParent(guidance)
    Place(panel.noteScroll, "TOPLEFT", guidance, "TOPLEFT", 8, -27)
    panel.noteScroll:SetPoint("BOTTOMRIGHT", guidance, "BOTTOMRIGHT", -18, 4)
    local function NoteWidth(_, w)
        local child = panel.noteScroll:GetScrollChild()
        child:SetWidth(math.max(1, w)); panel.note:SetWidth(math.max(1, w))
        if panel.inst and panel:IsShown() then panel.ResizeNote() end
    end
    panel.noteScroll:SetScript("OnSizeChanged", NoteWidth)
    local controls = CreateFrame("Frame", nil, panel)
    controls:SetPoint("TOPRIGHT", -6, -6); controls:SetPoint("BOTTOMRIGHT", -6, 7); controls:SetWidth(139)
    controls.face = R.CraftLook.PanelFace(controls, "card")
    panel.caption:Hide()
    panel.caption = UI.Text(controls, 16, "strong", UI.IVORY)
    panel.caption:SetPoint("TOPLEFT", 5, -4); panel.caption:SetSize(129, 17)
    panel.caption:SetJustifyH("CENTER")
    local progressContext = R.QuietForged.Context(frame)
    frame.progressTrack, frame.progress = R.DesignComponents.Progress(progressContext, controls, 125, 9,
        { progressContext:Color("accentText") }, 0, false)
    frame.progressTrack:SetPoint("TOPLEFT", 7, -22)
    frame.guidance = UI.Button(strip, "Track run", nil, nil, 104, 24, function()
        if frame.follow then
            frame.follow = false
            frame:UpdateGuidance()
        elseif panel.track:IsEnabled() then
            panel.track:GetScript("OnClick")(panel.track, "LeftButton")
            frame:UpdateGuidance()
        end
    end, "confirmation")
    frame.guidance:SetPoint("RIGHT", frame.approachToggle, "LEFT", -4, 0)
    UI.Tip(frame.guidance, "Follow in Dungeon Tracker", function()
        if frame.follow then return "Return this window to preview. Dungeon Tracker keeps its route." end
        return "Start at this stop during a tracked run in this dungeon."
    end)
    function frame:UpdateGuidance()
        self.guidance:SetText(self.follow and "Following" or "Track run")
        self.guidance:SetEnabled(self.follow or A.Tracker.CanStartRoute(self.inst))
    end
    for _, button in ipairs({ panel.back, panel.play, panel.next }) do button:SetParent(controls) end
    Place(panel.back, "BOTTOMLEFT", controls, "BOTTOMLEFT", 5, 6, 27, 29); panel.back:SetText("‹")
    Place(panel.play, "BOTTOMLEFT", controls, "BOTTOMLEFT", 34, 6, 71, 29)
    Place(panel.next, "BOTTOMRIGHT", controls, "BOTTOMRIGHT", -5, 6, 27, 29); panel.next:SetText("›")
    UI.Tip(panel.back, "Previous route stop")
    UI.Tip(panel.next, "Next route stop")
    -- Keep the Journal-only controls off the compact surface. Route actions remain in the header menu.
    local hidden = CreateFrame("Frame", nil, panel)
    hidden:Hide()
    for _, widget in ipairs({ panel.status, panel.choose, panel.stepSelect, panel.details, panel.detours, panel.track }) do
        widget:SetParent(hidden)
    end

    local atlasNote, SizeGuidance   -- built below
    -- Compact view: the window is the map, with the next boss and the step controls laid over it.
    local function Overlay(height)
        local card = CreateFrame("Frame", nil, frame)
        card.face = R.CraftLook.PanelFace(card, "card")
        card:SetHeight(height); card:SetFrameLevel(frame.canvas:GetFrameLevel() + 12)
        card:EnableMouse(true); card:Hide()
        return card
    end
    local miniBoss = Overlay(30)
    miniBoss:SetPoint("TOPLEFT", 7, -7)
    MakeDraggable(miniBoss)
    frame.miniBossIcon = miniBoss:CreateTexture(nil, "ARTWORK")
    frame.miniBossIcon:SetPoint("LEFT", 4, 0); frame.miniBossIcon:SetSize(24, 24)
    frame.miniBoss = UI.Text(miniBoss, 13, "strong", UI.IVORY)
    frame.miniBoss:SetPoint("LEFT", 33, 0); frame.miniBoss:SetPoint("RIGHT", -6, 0)
    UI.Tip(miniBoss, "Next boss", function()
        local name = frame.upcoming and frame.upcoming.name
        return frame.stretchText and name and (name .. "\n" .. frame.stretchText) or name
    end)
    local miniSteps = Overlay(36)
    miniSteps:SetWidth(218); miniSteps:SetPoint("BOTTOM", 0, 7)
    MakeDraggable(miniSteps)
    frame.miniCaption = UI.Text(miniSteps, 13, "strong", UI.IVORY)
    frame.miniCaption:SetPoint("RIGHT", -38, 0); frame.miniCaption:SetWidth(74); frame.miniCaption:SetJustifyH("CENTER")
    UI.Tip(miniSteps, function() return frame.pullLabel:GetText() end, function() return panel.note:GetText() end)
    local expand = UI.Button(frame, "Expand", nil, nil, 66, 22, function() frame:SetCompact(false) end)
    expand:SetPoint("TOPRIGHT", close, "TOPLEFT", -4, 0)
    expand:SetFrameLevel(frame.canvas:GetFrameLevel() + 12); expand:Hide()
    frame.expand, frame.miniBossCard, frame.miniSteps = expand, miniBoss, miniSteps

    local function PlaceSteps(compact)
        for _, button in ipairs({ panel.back, panel.play, panel.next }) do button:SetParent(compact and miniSteps or controls) end
        if compact then
            Place(panel.back, "LEFT", miniSteps, "LEFT", 4, 0, 27, 28)
            Place(panel.play, "LEFT", miniSteps, "LEFT", 33, 0, 68, 28)
            Place(panel.next, "RIGHT", miniSteps, "RIGHT", -4, 0, 27, 28)
        else
            Place(panel.back, "BOTTOMLEFT", controls, "BOTTOMLEFT", 5, 6, 27, 29)
            Place(panel.play, "BOTTOMLEFT", controls, "BOTTOMLEFT", 34, 6, 71, 29)
            Place(panel.next, "BOTTOMRIGHT", controls, "BOTTOMRIGHT", -5, 6, 27, 29)
        end
    end
    function frame:SizeMiniBoss()
        miniBoss:SetShown(self.compact == true and not self.atlasOnly and self.upcoming ~= nil)
        local text = self.miniBoss:GetStringWidth() or 0
        miniBoss:SetWidth(math.max(80, math.min(text + 44, self:GetWidth() - 118)))
    end
    -- Everything the two views arrange differently. SetAtlasOnly ends here, so a repaint cannot bring a card back.
    function frame:Arrange()
        local compact, atlasOnly = self.compact, self.atlasOnly
        strip:SetShown(not compact)
        expand:SetShown(compact == true)
        miniSteps:SetShown(compact == true and not atlasOnly)
        self:SizeMiniBoss()
        self.view:ClearAllPoints()
        self.mapViewport:ClearAllPoints()
        if compact then
            self.view:SetPoint("TOPLEFT", 3, -3); self.view:SetPoint("BOTTOMRIGHT", -3, 3)
            self.mapViewport:SetPoint("TOPLEFT", 2, -2)
            self.mapViewport:SetPoint("BOTTOMRIGHT", -2, atlasOnly and 2 or 38)   -- the step controls sit below the map
            areaCard:Hide(); atlasNote:Hide(); self.mapControls:Hide()
            panel.face:SetShown(false); panel.face.rim:SetShown(false); guidance:Hide(); bossCard:Hide(); controls:Hide()
        else
            self.view:SetPoint("TOPLEFT", 8, -8); self.view:SetPoint("BOTTOMRIGHT", -8, atlasOnly and 38 or 116)
            self.mapViewport:SetPoint("TOPLEFT", 6, -33)
            self.mapViewport:SetPoint("BOTTOMRIGHT", -42, areaCard:IsShown() and 31 or 7)
            panel.face:SetShown(not atlasOnly); panel.face.rim:SetShown(not atlasOnly)
            guidance:SetShown(not atlasOnly); controls:SetShown(not atlasOnly); atlasNote:SetShown(atlasOnly == true)
            self.mapControls:SetShown(self.canvas:IsShown() and self.floor ~= nil or self.canvas:IsShown() and self.backdrop ~= nil)
            SizeGuidance()
        end
    end
    local function Fit()
        local compact = frame.compact
        if compact then frame:SetResizeBounds(270, 180, 640, 520) else frame:SetResizeBounds(480, 340, 960, 800) end
        frame:SetSize(store.Get(compact and "routeMapMiniWidth" or "routeMapWidth"),
            store.Get(compact and "routeMapMiniHeight" or "routeMapHeight"))
    end
    function frame:SetCompact(compact)
        if compact == (self.compact == true) then return end
        local x, y = self:GetCenter()
        local ux = UIParent:GetCenter()
        local width, height, scale = self:GetWidth(), self:GetHeight(), self:GetScale()
        store.Set("routeMapCompact", compact)
        self.compact = compact
        PlaceSteps(compact)
        Fit()
        -- The top edge and the side nearer the screen edge stay where they are.
        if x and y and ux then
            local side = x * scale >= ux and 1 or -1
            x, y = x + side * (width - self:GetWidth()) / 2, y + (height - self:GetHeight()) / 2
            local cx, cy = UIParent:GetCenter()
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "CENTER", (x * scale - cx) / scale, (y * scale - cy) / scale)
            store.Set("routeMapX", x * scale - cx); store.Set("routeMapY", y * scale - cy)
        end
        if compact and self.hasInterior then self.browseStops = false end
        PaintPopout(self, self.floor and self.floor[1] or self.backdrop and self.backdrop[1])
        self:Arrange()
        self:ResetView()
        panel:Refresh(true, true)
        self:Position(A.DungeonPosition and A.DungeonPosition.Snapshot(), true)
    end
    frame.RestoreSize = function()
        frame.compact = store.Get("routeMapCompact") == true
        PlaceSteps(frame.compact)
        Fit()
        frame:Arrange()
    end

    -- The shared Design Studio grip, kept above the map and every card so the whole of it takes the pointer.
    local resize = R.DesignComponents.ResizeGrip(R.QuietForged.Context(frame), frame, function(sizing)
        if sizing then
            if store.Get("routeMapLocked") then return end
            frame.sizing = true
            frame:StartSizing("BOTTOMRIGHT")
        elseif frame.sizing then
            frame.sizing = false
            frame:FinishMove()   -- resizing moves the centre the position is saved by
            store.Set(frame.compact and "routeMapMiniWidth" or "routeMapWidth", math.floor(frame:GetWidth() + .5))
            store.Set(frame.compact and "routeMapMiniHeight" or "routeMapHeight", math.floor(frame:GetHeight() + .5))
        end
    end)
    resize:SetSize(22, 22); resize:SetPoint("BOTTOMRIGHT", -1, 1)
    resize:SetFrameLevel(frame:GetFrameLevel() + 40)
    frame.resize = resize
    local material = { frame, panel, frame.view, guidance, bossCard, controls, areaCard, frame.miniBossCard, frame.miniSteps }
    local function Appearance()
        frame:SetScale(store.Get("routeMapScale"))
        local opacity = store.Get("routeMapOpacity") / 100
        for _, surface in ipairs(material) do SetOpacity(surface, opacity) end
        frame.chart:SetAlpha(opacity)
        resize:SetShown(not store.Get("routeMapLocked"))
        -- Idle fade: after routeMapFadeDelay seconds without the pointer over the window (or a pan in progress) it eases
        -- down to a faint level; the pointer coming back brings it up quickly.
        local idle, level = 0, 1
        local Motion = R.Experience.Motion
        Motion.Cancel(frame, "fade")
        frame:SetAlpha(1)
        frame:SetScript("OnUpdate", store.Get("routeMapFade") and function(self, elapsed)
            if self:IsMouseOver() or self.view:GetScript("OnUpdate") or UI.MenuShown() then idle = 0
            else idle = idle + elapsed end
            local faded = idle >= store.Get("routeMapFadeDelay")
            local target = faded and FADED_ALPHA or 1
            if level ~= target then
                level = target
                Motion.Play(self, "fade", { from = self:GetAlpha(), to = target, duration = faded and .8 or .15,
                    ease = "out", rank = Motion.RANK.environment,
                    apply = function(owner, value) owner:SetAlpha(value) end })
            end
        end or nil)
    end

    local function OpenAppearance(button)
        local entries = {
            { text = "Opacity", header = true },
        }
        for _, value in ipairs({ 0, 40, 75, 100 }) do
            entries[#entries + 1] = { text = value .. "%", checked = store.Get("routeMapOpacity") == value,
                action = function() store.Set("routeMapOpacity", value); Appearance() end }
        end
        entries[#entries + 1] = { text = "Scale", header = true }
        for _, value in ipairs({ .65, .8, 1, 1.25 }) do
            entries[#entries + 1] = { text = math.floor(value * 100) .. "%", checked = store.Get("routeMapScale") == value,
                action = function() store.Set("routeMapScale", value); Appearance() end }
        end
        entries[#entries + 1] = { text = "Window size", header = true }
        for _, preset in ipairs({ { "Compact", 520, 360 }, { "Standard", 640, 430 }, { "Large", 860, 600 } }) do
            local label, width, height = unpack(preset)
            entries[#entries + 1] = { text = label, checked = frame:GetWidth() == width and frame:GetHeight() == height,
                action = function() frame:SetSize(width, height); store.Set("routeMapWidth", width); store.Set("routeMapHeight", height) end }
        end
        entries[#entries + 1] = { text = "Fade after", header = true }
        for _, seconds in ipairs({ 3, 6, 10, 20, 30 }) do
            entries[#entries + 1] = { text = seconds .. " seconds", checked = store.Get("routeMapFadeDelay") == seconds,
                action = function() store.Set("routeMapFadeDelay", seconds); store.Set("routeMapFade", true); Appearance() end }
        end
        for _, option in ipairs({ { "Fade when idle", "routeMapFade" }, { "Lock position and size", "routeMapLocked" },
            { "Follow player floor", "routeMapFollowFloor" }, { "Center on player when positioned", "routeMapFollow" },
            { "Advance at verified route stops", "routeAutoProgress" } }) do
            local label, key = unpack(option)
            entries[#entries + 1] = { text = label, checked = store.Get(key),
                action = function()
                    store.Set(key, not store.Get(key))
                    if key == "routeMapFollowFloor" then frame.positionFloorHeld, frame.positionFloorState = false, nil end
                    if key == "routeAutoProgress" then A.Tracker.Update() end
                    Appearance()
                end }
        end
        UI.Menu(button, "Map appearance", entries, 204)
    end
    local function OpenJournal()
        A.Open("journal", { instance = frame.inst.id, tab = "map", tankAssist = not frame.atlasOnly,
            trackerRoute = frame.follow, mapFloor = frame.floor and frame.floor[1] })
        frame:Hide()
    end
    frame.OpenJournal = OpenJournal
    frame.restart = UI.Button(hidden, "Restart", nil, nil, 60, 26, function()
        frame.follow = false
        panel:Restart()
    end)
    local function Activate(widget)
        if widget:IsEnabled() then widget:GetScript("OnClick")(widget, "LeftButton") end
    end
    local function OpenGuide(button)
        local entries = {
            { text = "Restart preview", action = function() Activate(frame.restart) end },
            { text = "Choose route stop", disabled = #panel.points < 2, keep = true,
                action = function() UI.Menu(button, "Route stops", panel.StopChoices(), 278) end },
            { text = "Start Dungeon Tracker guidance", disabled = not panel.track:IsEnabled(), action = function() Activate(panel.track) end },
            { text = "Quest detours", disabled = not panel.detours:IsShown(), checked = panel.includeDetours, action = function() Activate(panel.detours) end },
            { text = panel.details:GetText(), disabled = not panel.details:IsShown(), action = function() Activate(panel.details) end },
        }
        if panel.choose:IsShown() then
            entries[#entries + 1] = { text = "Choose route", keep = true,
                action = function() UI.Menu(button, "Choose route", panel.RouteChoices(), 278) end }
        end
        UI.Menu(button, "Guide actions", entries, 209)
    end
    local function PickDungeon(button)
        local entries = {}
        for _, inst in ipairs(A.Content.Available()) do
            if A.RouteData.Get(inst) or A.Cartography.MapData(inst) then
                entries[#entries + 1] = { text = inst.name, checked = inst == frame.inst, action = function() Routing.ShowPopout(inst) end }
            end
        end
        UI.Menu(button, "Dungeon or raid", entries, 240)
    end
    frame.gear:SetScript("OnClick", function(button)
        UI.Menu(button, "Dungeon Routes", {
            { text = "Dungeon: " .. (frame.inst and frame.inst.name or "—"), keep = true, action = function() PickDungeon(button) end },
            { text = "Guide actions", keep = true, disabled = frame.atlasOnly, action = function() OpenGuide(button) end },
            { text = "Appearance and behavior", keep = true, action = function() OpenAppearance(button) end },
            { text = "Open in Adventure Journal", action = OpenJournal },
        }, 230)
    end)
    frame.floorSelect = UI.Dropdown(strip, 0, 0, 150, function()
        local plan = panel.plan
        local status = plan and (plan.approximate and "Approx. · " or plan.hasMapGaps and "Partial · ") or ""
        return status .. (frame.floor and frame.floor[2] or "Floor")
    end, function()
        local entries = {}
        for _, floor in ipairs(frame.floors) do
            local id, label = floor[1], floor[2]
            entries[#entries + 1] = { text = label, checked = frame.floor and frame.floor[1] == id, action = function()
                if PaintPopout(frame, id) then
                    frame.follow = false
                    frame.positionFloorHeld, frame.positionFloorState = true, nil
                    frame:ResetView()
                    panel:ShowRoute(frame.inst, id, true)
                    local mode = A.RouteData.MappedModeForFloor(frame.inst, id, panel.mode)
                    if mode and mode ~= panel.mode then panel:ShowTrackerStep(mode, 1, panel.includeDetours, true) end
                    frame.floorSelect:Refresh()
                    frame:Position(A.DungeonPosition and A.DungeonPosition.Snapshot(), true)
                end
            end }
        end
        return entries
    end, "Map floor")
    frame.floorSelect:SetPoint("LEFT", strip, "LEFT")
    UI.Tip(frame.floorSelect, "Map floor", function() return frame.floor and frame.floor[2] end)
    atlasNote = UI.Text(frame, 14, false, UI.MUTED)
    atlasNote:SetPoint("BOTTOMLEFT", 12, 12); atlasNote:SetPoint("BOTTOMRIGHT", -12, 12)
    atlasNote:SetText("Atlas reference · No verified route guidance")
    atlasNote:Hide()
    function SizeGuidance()
        local width = frame:GetWidth()
        local narrow = width < 620
        frame.floorSelect:SetWidth(math.max(1, math.min(246, width - 373)))
        bossCard:SetShown(not frame.atlasOnly and not narrow and not frame.compact)
        guidance:SetPoint("BOTTOMRIGHT", panel, narrow and "BOTTOMRIGHT" or "BOTTOM", narrow and -151 or 4, 7)
    end
    frame:HookScript("OnSizeChanged", SizeGuidance)
    function frame:SetAtlasOnly(atlasOnly)
        self.atlasOnly = atlasOnly
        self.view:SetPoint("BOTTOMRIGHT", -8, atlasOnly and 38 or 116)
        self.guidance:SetShown(not atlasOnly)
        self.approachToggle:SetShown(not atlasOnly and not (self.floor and self.floor.unavailable)
            and (self.floor ~= nil or self.backdrop ~= nil))
        panel.face:SetShown(not atlasOnly)
        panel.face.rim:SetShown(not atlasOnly)
        guidance:SetShown(not atlasOnly)
        controls:SetShown(not atlasOnly)
        atlasNote:SetShown(atlasOnly)
        SizeGuidance()
        self:Arrange()
    end
    frame.ApplyAppearance = Appearance
    frame:SetScript("OnHide", function(self)
        if A.Tracker and A.Tracker.Update then A.Tracker.Update({}) end   -- the bar's map button says "Dungeon map" again
        self:SetScript("OnUpdate", nil); self.view:SetScript("OnUpdate", nil); self.follow = false
        self.panel:Hide()
        if A.DungeonPosition then A.DungeonPosition.Unsubscribe(self) end
        self:Position()
    end)
    frame.RestoreSize()
    Appearance()
    local x, y, scale = store.Get("routeMapX"), store.Get("routeMapY"), frame:GetScale()
    frame:SetPoint("CENTER", UIParent, "CENTER", (x or 210) / scale, (y or 0) / scale)
    return frame
end

function Routing.ShowPopout(inst, floor, mode, step, detours)
    if not inst then return end
    local data, _, _, approach, minimap = A.Journal.MapPresentation(inst)
    if not (data or A.RouteData.Get(inst)) then return end
    popout = popout or BuildPopout()
    popout.inst, popout.floors = inst, data and data.floors or {}
    local backdrop = minimap or approach
    popout.backdrop, popout.backdropKind = backdrop, minimap and "minimap" or "approach"
    popout.hasInterior = data ~= nil or minimap ~= nil
    popout.browseStops = not popout.hasInterior
    popout.positionFloorHeld, popout.positionFloorState, popout.onPlayerFloor = floor ~= nil, nil, false
    popout.killKey, popout.stretchText, popout.panel.stretch = nil, nil, nil
    popout.positionBindings = A.DungeonPosition.FloorBindings(inst.instance, data and data.floors or minimap and { minimap } or {})
    local activeMode, activeStep, activeDetours = A.Tracker.RoutePreview(inst)
    local chosen = #popout.floors > 0 and (floor or popout.floors[1][1]) or minimap and minimap[1] or nil
    if not PaintPopout(popout, chosen) then
        chosen = popout.floors[1] and popout.floors[1][1] or minimap and minimap[1] or nil
        if not PaintPopout(popout, chosen) then return end
    end
    popout.floorSelect:Refresh()
    popout:Show()
    -- The first map tile (top-left) stays undrawn after the window opens in the live client until the pointer crosses
    -- the map, although the same tiles draw in the Journal. Cause not found, so the map is nudged through a redraw a few
    -- times as the window settles: tiles reshown, canvas reshown, clipping reapplied.
    if C_Timer and C_Timer.After then
        for _, delay in ipairs({ .05, .3, .9 }) do
            C_Timer.After(delay, function()
                if not (popout and popout:IsShown() and popout.inst == inst and not popout.landmarkMode) then return end
                for _, tile in ipairs(popout.tiles) do
                    if tile:IsShown() then
                        -- Ask for the picture again: showing the same texture twice did not bring a missing one back.
                        if tile.file then tile:SetTexture(nil); tile:SetTexture(tile.file) end
                        tile:Hide(); tile:Show()
                    end
                end
                popout.canvas:Hide(); popout.canvas:Show()
                if popout.mapViewport.SetClipsChildren then
                    popout.mapViewport:SetClipsChildren(false); popout.mapViewport:SetClipsChildren(true)
                end
                popout:Transform()
            end)
        end
    end
    if A.Tracker and A.Tracker.Update then A.Tracker.Update({}) end
    popout.ApplyAppearance()
    popout:ResetView()
    popout.panel:ShowRoute(inst, chosen, true)
    popout.follow = activeMode ~= nil
    local floorMode = floor and A.RouteData.MappedModeForFloor(inst, chosen, popout.panel.mode)
    popout.panel:ShowTrackerStep(activeMode or mode or floorMode or Routing.DefaultMode(inst), activeStep or step or 1,
        activeMode and activeDetours ~= false or not activeMode and detours ~= false,
        floor ~= nil and not activeStep and not step)
    if A.DungeonPosition then
        A.DungeonPosition.Subscribe(popout, function(sample) popout:Position(sample) end)
        popout:Position(A.DungeonPosition.Snapshot())
    end
    popout:FollowKills()
    return popout
end

-- Whether a dungeon has any popout content (an interior map, an entrance map or a recorded route).
function Routing.PopoutAvailable(inst)
    if not inst then return false end
    local data = A.Journal.MapPresentation(inst)
    return (data or A.RouteData.Get(inst)) and true or false
end

-- Development aid: /twichroutes tiles prints what the popout's map tiles and anything drawn over them look like.
-- Added to chase a first tile that is blank in the live client; harmless when unused.
SLASH_TWICHROUTES1 = "/twichroutes"
SlashCmdList.TWICHROUTES = function()
    local p = popout
    if not (p and p:IsShown()) then print("Dungeon Routes: open the popout first."); return end
    local function Alpha(f)
        local a = f.GetEffectiveAlpha and f:GetEffectiveAlpha() or f:GetAlpha() * (f:GetParent() and f:GetParent():GetEffectiveAlpha() or 1)
        return a
    end
    local function Rect(f)
        local l, b, w, h = f:GetRect()
        return l and string.format("%.0f,%.0f %.0fx%.0f", l, b, w, h) or "-"
    end
    print(("canvas %s scale %.3f eff %.3f; viewport %s; tiles %d; floor %s"):format(Rect(p.canvas), p.canvas:GetScale(),
        p.canvas:GetEffectiveScale(), Rect(p.mapViewport), #p.tiles, tostring(p.floor and p.floor[1])))
    for i, t in ipairs(p.tiles) do
        if i <= 5 or not t:IsShown() then
            local pt, rel, relPt, px, py = t:GetPoint(1)
            print(("tile %d points=%d first=%s>%s %.0f,%.0f size=%.0fx%.0f"):format(i, t:GetNumPoints(), tostring(pt),
                tostring(rel and rel:GetObjectType()), px or 0, py or 0, t:GetWidth(), t:GetHeight()))
            print(("tile %d shown=%s vis=%s tex=%s loaded=%s alpha=%.2f layer=%s rect=%s"):format(i, tostring(t:IsShown()),
                tostring(t:IsVisible()), tostring(t:GetTexture()), tostring(t.IsObjectLoaded and t:IsObjectLoaded()),
                Alpha(t), tostring(select(1, t:GetDrawLayer())), Rect(t)))
        end
    end
    local t1 = p.tiles[1]
    local l, b, w, h
    if t1 then l, b, w, h = t1:GetRect() end
    local function Over(f, label)
        local fl, fb, fw, fh = f:GetRect()
        if f:IsVisible() and fl and l and w and fl < l + w and fl + fw > l and fb < b + h and fb + fh > b then
            print(("over tile 1: %s level=%d strata=%s alpha=%.2f rect=%s"):format(label, f.GetFrameLevel and f:GetFrameLevel() or f:GetParent():GetFrameLevel(), (f.GetFrameStrata and f or f:GetParent()):GetFrameStrata(),
                Alpha(f), Rect(f)))
        end
    end
    for _, parent in ipairs({ p.view, p.mapViewport, p.canvas, p }) do
        for _, child in ipairs({ parent:GetChildren() }) do Over(child, (parent == p and "frame" or "child") .. ":" .. tostring(child:GetObjectType())) end
        for _, region in ipairs({ parent:GetRegions() }) do
            if region ~= t1 and region.GetTexture then Over(region, "region of " .. tostring(parent:GetObjectType()) .. " tex=" .. tostring(region:GetTexture())) end
        end
    end
end

function Routing.SyncPopout()
    if not (popout and popout:IsShown()) then return end
    popout:UpdateGuidance()
    popout:FollowKills()
    if not popout.follow then return end
    local mode, step, detours = A.Tracker.RoutePreview(popout.inst)
    if not mode then popout:Hide()
    elseif step ~= popout.panel.step or mode ~= popout.panel.mode or detours ~= popout.panel.includeDetours then
        popout.panel:ShowTrackerStep(mode, step, detours, popout.onPlayerFloor, popout.onPlayerFloor)
    end
end

-- Settings and the map's own menu use the same saved preferences. Only
-- update an already-created map; the settings workspace never starts guidance.
function Routing.RefreshPopoutPreferences(key)
    if key=="routeAutoProgress" and A.Tracker then A.Tracker.Update() end
    if not popout then return end
    if (key=="routeMapWidth" or key=="routeMapHeight") and not popout.compact then
        popout:SetSize(A.Store.Get("routeMapWidth"),A.Store.Get("routeMapHeight"))
    end
    if key=="routeMapFollowFloor" then popout.positionFloorHeld,popout.positionFloorState=false,nil end
    if popout:IsShown() then popout.ApplyAppearance() end
end

function Routing.ClosePopout()
    if popout then popout:Hide() end
end

function Routing.Popout()
    return popout and popout:IsShown() and popout or nil
end
