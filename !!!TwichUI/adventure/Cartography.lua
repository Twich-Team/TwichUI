local R = TwichUI
local A = R.Adventure
local Atlas = {}
A.Cartography = Atlas

local function Entries(instance)
    return A.Reference.cartography[instance]
end

function Atlas.AdoptFloor(instance, id)
    local records = Entries(instance)
    local art = records and records[id]
    if not art then return end
    local floor = { id, art.title, {}, art.width, art.height }
    floor.positionCalibration, floor.artworkKey, floor.atlasOnly = art.positionCalibration, art.art, true
    return floor
end

function Atlas.MapData(inst)
    local records = Entries(inst.instance)
    local data = { floors = {}, atlas = true }
    for id, art in pairs(records or {}) do
        if art.atlasFloor then
            data.floors[#data.floors + 1] = Atlas.AdoptFloor(inst.instance, id)
        end
    end
    if #data.floors == 0 then return end
    table.sort(data.floors, function(a, b) return a[1] < b[1] end)
    return data
end

function Atlas.Art(instance, floor)
    local records = floor and not floor.unavailable and Entries(instance)
    local art = records and records[floor[1]]
    if art and not floor[8] and floor[4] == art.width and floor[5] == art.height then return art end
end

function Atlas.Paint(texture, instance, floor)
    local art = Atlas.Art(instance, floor)
    if art then
        texture:SetTexture(R.PATH .. [[media\adventure\cartography\]] .. art.art .. ".blp")
        texture:SetTexCoord(0, (art.pixelsWide or art.width) / art.textureWidth,
            0, (art.pixelsHigh or art.height) / art.textureHeight)
    end
    texture:SetShown(art ~= nil)
    return art
end

local function Framing(viewWidth, viewHeight, width, height, art)
    local whole = math.min(viewWidth / width, viewHeight / height)
    local bounds = art and art.footprint
    if not bounds then return whole, whole, 0, 0 end
    local left, top, right, bottom = unpack(bounds)
    local fit = math.min(viewWidth / ((right - left) * 1.18), viewHeight / ((bottom - top) * 1.18))
    fit = math.min(3.7 * whole, math.max(whole, fit))
    if fit == whole then return whole, whole, 0, 0 end
    return fit, whole, (width - left - right) / 2, (top + bottom - height) / 2
end

local function ClampOffset(offset, scaledLength, viewLength)
    local limit = math.max(0, (scaledLength - viewLength) / 2)
    return math.max(-limit, math.min(limit, offset))
end

-- Bounds frame the painted floor without changing the rectangles used by pins and routes.
function Atlas.Viewport(viewWidth, viewHeight, width, height, zoom, panX, panY, art, oldFit)
    local fit, whole, focusX, focusY = Framing(viewWidth, viewHeight, width, height, art)
    local minimumZoom = whole / fit
    zoom = math.max(minimumZoom, math.min(4, zoom))
    local scale = fit * zoom
    local resize = oldFit and fit / oldFit or 1
    focusX, focusY = focusX * scale, focusY * scale
    local offsetX = ClampOffset(panX * resize + focusX, width * scale, viewWidth)
    local offsetY = ClampOffset(panY * resize + focusY, height * scale, viewHeight)
    return scale, offsetX - focusX, offsetY - focusY, offsetX, offsetY, zoom, minimumZoom, fit, focusX, focusY
end

function Atlas.Layout(owner, viewport, canvas)
    local width, height, viewWidth, viewHeight = canvas:GetWidth(), canvas:GetHeight(), viewport:GetWidth(), viewport:GetHeight()
    if math.min(width, height, viewWidth, viewHeight) <= 0 then return end
    local scale, x, y, ox, oy, zoom, minimum, fit, focusX, focusY = Atlas.Viewport(viewWidth, viewHeight,
        width, height, owner.zoom, owner.panX, owner.panY, owner.atlasArt, owner.fitScale)
    owner.panX, owner.panY, owner.zoom, owner.minZoom, owner.fitScale = x, y, zoom, minimum, fit
    owner.focusX, owner.focusY = focusX, focusY
    canvas:SetScale(scale)
    canvas:ClearAllPoints()
    canvas:SetPoint("CENTER", viewport, "CENTER", ox / scale, oy / scale)
    return scale
end

function Atlas.ZoomAnchor(oldZoom, newZoom, pan, pointer)
    return pointer - (pointer - pan) * newZoom / oldZoom
end

function Atlas.Zoom(owner, steps, pointerX, pointerY)
    local zoom = math.max(owner.minZoom or 1, math.min(4, owner.zoom * 1.25 ^ steps))
    owner.panX = Atlas.ZoomAnchor(owner.zoom, zoom, owner.panX, pointerX or 0)
    owner.panY = Atlas.ZoomAnchor(owner.zoom, zoom, owner.panY, pointerY or 0)
    owner.zoom = zoom
end

function Atlas.Center(owner, canvas, x, y)
    local scale = canvas:GetScale()
    owner.panX = (.5 - x) * canvas:GetWidth() * scale - (owner.focusX or 0)
    owner.panY = (y - .5) * canvas:GetHeight() * scale - (owner.focusY or 0)
end

function Atlas.PlaceMarker(marker, canvas, x, y)
    marker:ClearAllPoints()
    marker:SetPoint("CENTER", canvas, "TOPLEFT", x * canvas:GetWidth(), -y * canvas:GetHeight())
end

function Atlas.PlayerMarker(viewport, canvas)
    local marker = CreateFrame("Frame", nil, viewport)
    marker:SetFrameLevel(canvas:GetFrameLevel() + 5)
    marker:SetSize(30, 30)
    marker.anchor = CreateFrame("Frame", nil, canvas)
    marker.anchor:SetSize(1, 1)
    marker:SetPoint("CENTER", marker.anchor, "CENTER")
    marker.arrow = marker:CreateTexture(nil, "OVERLAY")
    marker.arrow:SetAllPoints()
    marker.arrow:SetTexture(R.PATH .. [[media\textures\nav-arrow]])
    marker.arrow:SetVertexColor(.48, .94, 1)
    marker.ring = marker:CreateTexture(nil, "BACKGROUND")
    marker.ring:SetPoint("CENTER"); marker.ring:SetSize(20, 20)
    marker.ring:SetTexture(R.PATH .. [[media\textures\nav-dot]])
    marker.ring:SetVertexColor(.03, .09, .12)
    marker.dot = marker:CreateTexture(nil, "OVERLAY")
    marker.dot:SetPoint("CENTER"); marker.dot:SetSize(14, 14)
    marker.dot:SetTexture(R.PATH .. [[media\textures\nav-dot]])
    marker.dot:SetVertexColor(.48, .94, 1)
    marker:Hide()
    return marker
end

function Atlas.PaintPlayer(marker, canvas, x, y, facing, view, floor)
    marker:SetShown(x ~= nil and y ~= nil)
    if marker:IsShown() then
        Atlas.PlaceMarker(marker.anchor, canvas, x, y)
        local heading = facing ~= nil
        marker.arrow:SetShown(heading)
        marker.ring:SetShown(not heading)
        marker.dot:SetShown(not heading)
        if heading then marker.arrow:SetRotation(facing) end
    end
    if A.NavigationEvidence then A.NavigationEvidence.Marker(view, floor, marker, canvas, x, y, facing) end
end

local glyphs = { boss = R.PATH .. [[media\reminders\gallery\reminder-curse-skull-small.tga]],
    entrance = [[Interface\Icons\INV_Misc_Key_04]], transition = [[Interface\Icons\INV_Misc_Map_01]],
    landmark = [[Interface\Icons\INV_Misc_Map_01]] }

-- The game's own round mask: 128 px with mipmaps, so a marker's backing stays smooth at every zoom. (TwichUI's 16 px
-- route dot turned into blurred rings once the icons grew.)
Atlas.CIRCLE = [[Interface\CharacterFrame\TempPortraitAlphaMask]]
-- A disc with a dark edge, centred on `owner`. Returns the coloured face and a function that sizes both to a marker
-- of that width (the proportions the route dot had).
function Atlas.MarkerDisc(owner, level)
    local edge = owner:CreateTexture(nil, "BACKGROUND", nil, level)
    edge:SetTexture(Atlas.CIRCLE); edge:SetVertexColor(.06, .05, .04, .85); edge:SetPoint("CENTER")
    local face = owner:CreateTexture(nil, "BACKGROUND", nil, level + 1)
    face:SetTexture(Atlas.CIRCLE); face:SetPoint("CENTER")
    return face, function(width)
        edge:SetSize(width * .7, width * .7); face:SetSize(width * .55, width * .55)
    end
end
function Atlas.HasRoutePins(panel, floor)
    for _, stop in ipairs(panel and floor and panel.points or {}) do
        if stop.x and stop.floor == floor[1] and not stop.hideMarker then return true end
    end
    return false
end

function Atlas.PaintLandmarks(owner, canvas, inst, floor, art, visible, openBoss)
    if not owner.atlasMarkers then owner.atlasMarkers = {} end
    local count = 0
    if visible and art then
        local points = art.landmarks or (A.Reference.cartographyLandmarks or {})[floor[1]]
        if art.routeLandmarks then
            local plan = A.RouteData.Get(inst)
            points = plan and plan.steps
        end
        for _, point in ipairs(points or {}) do
            local pin = point.pin
            local kind = point.boss and "boss" or point.kind
            if (point.floor == nil or point.floor == floor[1]) and pin and glyphs[kind] then
                count = count + 1
                local marker = owner.atlasMarkers[count]
                if not marker then
                    marker = CreateFrame("Button", nil, canvas)
                    marker.rim, marker.sizeRim = Atlas.MarkerDisc(marker, 0)
                    marker:HookScript("OnSizeChanged", function(self, width) self.sizeRim(width) end)
                    marker.rim:SetVertexColor(.31, .08, .045, .96)
                    marker.icon = marker:CreateTexture(nil, "OVERLAY")
                    marker.icon:SetPoint("TOPLEFT", marker, "TOPLEFT", 3, -3)
                    marker.icon:SetPoint("BOTTOMRIGHT", marker, "BOTTOMRIGHT", -3, 3)
                    local ui = A.UI
                    ui.Tip(marker, function(self) return self.pointName end,
                        function(self) return self.point.note end)
                    marker:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                    marker:SetScript("OnClick", function(self, button)
                        if button == "RightButton" and self.owner.openMarkerMenu then
                            if self.boss then self.owner.openMarkerMenu(self, { boss = self.boss }) end
                        elseif self.boss and self.openBoss then
                            self.openBoss(self.boss)
                        end
                    end)
                    owner.atlasMarkers[count] = marker
                end
                local boss = point.encounter and A.Content.BossByEncounter(inst, point.encounter)
                    or kind == "boss" and A.Content.Boss(inst, point.name)
                marker.point, marker.boss, marker.openBoss = point, point.boss or boss and boss.key, openBoss
                marker.owner = owner
                marker.pointName = boss and boss.name or point.name
                Atlas.PlaceMarker(marker, canvas, pin[1], pin[2])
                local size = 24 * (owner.symbolGrow or 1) / canvas:GetScale()
                marker:SetSize(size, size); marker.sizeRim(size)
                marker.icon:SetTexture(glyphs[kind])
                marker:Show()
            end
        end
    end
    for i = count + 1, #owner.atlasMarkers do owner.atlasMarkers[i]:Hide() end
end
