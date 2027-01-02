-- TwichUI: Navigation, the direction arrow
-- An arrow that points where to walk next: ahead along the route (Nav.Target), stopping at bends, not at the destination through
-- whatever is in between. Turned by the bearing from you to that target (in continent yards, Nav.lua's checked frame)
-- less the way you face (GetPlayerFacing, counter-clockwise from north, as the bearing), so up on the arrow is ahead.
--   No route but on the destination's continent: the arrow points straight at the destination, drawn in stone grey and
--     labelled "Direct bearing, not a route". Arrived, calculating, no position or no facing: no arrow, a word instead.
--   On its own (movable when the frame is unlocked; ui.navigation.arrowPosition) or in the frame (Arrow attached).
--     Scaled by Arrow size. Takes no mouse input when locked.
--   Turned at most 30 times a second, only while shown; the distance under it is set only when it changes by a yard.
--   An adaptive centerpiece showing the next step hosts the arrow itself (NA.Host); while one is visible, the arrow here
--   and the frame (nav/Frame.lua) stay away.
-- The picture is media/textures/nav-arrow-forged (pointing up, padded to turn; tools/make_nav_arrow_art.py), shipped at
-- 128, 64 and 32 px. An addon texture has no smaller copies of itself, so drawing a large one small makes its edge
-- ragged: NA.Texture picks the size nearest what is really drawn. Its colour is the chosen one, white by default
-- (no tint, the art's own); a direct bearing is still drawn grey.

local R = TwichUI
local NV, NP = R.Nav, R.NavPrefs
local NA = {}
R.NavArrow = NA

local TEXTURE = R.PATH .. [[media\textures\nav-arrow-forged]]
local SIZES = { { 32, "-tiny" }, { 64, "-small" } }   -- else the 128
local STOP = R.PATH .. [[media\textures\nav-stop-gold]]
local STOP_SIZES = { { 16, "-tiny" }, { 32, "-small" } }   -- else the 64
local SIZE = 40
local EVERY = 1 / 30
local TURN_TIME = 0.12       -- seconds: ease route-bearing changes, while facing stays immediate
local STONE = { 0.62, 0.60, 0.56 }

-- The file for an arrow `units` wide on `region`: the smallest that is not stretched by more than about a sixth.
local function Sized(base, sizes, region, units)
    local scale = region and region.GetEffectiveScale and region:GetEffectiveScale()
    local _, height
    if GetPhysicalScreenSize then _, height = GetPhysicalScreenSize() end
    local pixels = units * (scale or 1) * (height or 768) / 768
    for _, size in ipairs(sizes) do
        if pixels * 0.85 <= size[1] then return base .. size[2] end
    end
    return base
end

function NA.Texture(region, units) return Sized(TEXTURE, SIZES, region, units) end

-- The Stop navigation X the centerpiece shows.
function NA.StopTexture(region, units) return Sized(STOP, STOP_SIZES, region, units) end

local function NewArrow(parent, name)
    local h = CreateFrame("Frame", name, parent)
    h:SetSize(SIZE + 20, SIZE + 30)
    h:EnableMouse(false)
    h.tex = h:CreateTexture(nil, "ARTWORK")
    h.tex:SetSize(SIZE, SIZE)
    h.tex:SetPoint("TOP", h, "TOP", 0, 0)
    h.dist = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h.dist:SetPoint("TOP", h.tex, "BOTTOM", 0, -1)
    h.label = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h.label:SetPoint("TOP", h.dist, "BOTTOM", 0, -1)
    h.label:SetWidth(SIZE * 3)
    h.label:SetWordWrap(true)
    h.last = {}
    h:Hide()
    return h
end

local function Style(h)
    h.tex:SetTexture(NA.Texture(h, SIZE))
    local font, size = NP.Font(), NP.Get("textSize")
    h.dist:SetFont(font, math.max(9, size - 1), "OUTLINE")
    h.label:SetFont(font, math.max(9, size - 2), "")
    local r, g, b = NP.Rgb(NP.Get("textColor"))
    h.dist:SetTextColor(r, g, b)
    h.label:SetTextColor(r * 0.8, g * 0.8, b * 0.8)
    h.last = {}
end

local function SetText(h, fs, key, text)
    if h.last[key] ~= text then
        h.last[key] = text
        fs:SetText(text or "")
    end
end

-- Draws one state. kind: "route", "direct", or nil (no arrow: `word` says why).
local function Show(h, angle, kind, dist, word)
    if kind and angle then
        h.tex:Show()
        h.tex:SetRotation(angle)
        if h.last.kind ~= kind then
            h.last.kind = kind
            if kind == "direct" then
                h.tex:SetVertexColor(STONE[1], STONE[2], STONE[3], 0.9)
            else
                local r, g, b = NP.Rgb(NP.Get("arrowColor"))
                h.tex:SetVertexColor(r, g, b, 1)
            end
        end
        SetText(h, h.dist, "dist", dist and NV.Yards(dist) or "")
        SetText(h, h.label, "label", kind == "direct" and "Direct bearing, not a route" or (word or ""))
    else
        h.tex:Hide()
        h.last.kind = nil
        SetText(h, h.dist, "dist", word or "")
        SetText(h, h.label, "label", "")
    end
end

---------------------------------------------------------------------------
-- The real arrow
---------------------------------------------------------------------------
local own, inFrame                -- the arrow on its own, and the one in the frame (each made when first needed)
local active                      -- the one in use
local ticking, wait = false, 0
local hosts = {}                  -- textures a databar turns as its arrow
local wasHosted = false
local steer = {}                  -- the eased bearing, and what it belongs to

local function Visible(texture)
    if not texture:IsVisible() then return false end
    local parent = texture.GetParent and texture:GetParent()
    return not (parent and parent.GetEffectiveAlpha and parent:GetEffectiveAlpha() <= 0)
end

-- Whether a databar is showing navigation right now.
function NA.Hosted()
    for texture in pairs(hosts) do
        if Visible(texture) then return true end
    end
    return false
end

local function Wanted() return NV.Enabled() and NP.Get("arrow") and NV.Active() end

local WORDS = { calculating = "Calculating…", recalculating = nil, loading = "Loading…", unavailable = "No position",
    arrived = "Arrived" }

local function TurnHosts(angle, kind)
    for texture in pairs(hosts) do
        if angle then
            texture:SetRotation(angle)
            if kind == "direct" then texture:SetVertexColor(STONE[1], STONE[2], STONE[3], 0.9)
            else
                local r, g, b = NP.Rgb(NP.Get("arrowColor"))
                texture:SetVertexColor(r, g, b, 1)
            end
        else
            texture:SetVertexColor(1, 1, 1, 0)   -- no direction to give: an arrow left pointing would mislead
        end
    end
end

-- The way to point now: angle, kind, the distance for the label; or nil and the word that says why.
local function Steer(dt)
    local snap = NV.Snapshot()
    if steer.destination ~= snap.dest or steer.route ~= snap.route then
        steer.bearing = nil
        steer.destination, steer.route = snap.dest, snap.route
    end
    local tx, ty, kind = NV.Target()
    local ok, _, px, py = NV.Position()
    if snap.state == "arrived" then return nil, nil, nil, "Arrived" end
    if not (tx and ok) then steer.bearing = nil return nil, nil, nil, WORDS[snap.state] or "No route" end
    local facing = NV.Readable(GetPlayerFacing())
    if not facing then steer.bearing = nil return nil, nil, nil, "Facing unavailable" end
    -- Steering looks ahead; the label still measures progress to the next route waypoint.
    local d = kind == "route" and snap.toNext or math.sqrt((tx - px) ^ 2 + (ty - py) ^ 2)
    local bearing = NV.Bearing(px, py, tx, ty)
    if kind == "route" and steer.bearing then
        local turn = (bearing - steer.bearing + math.pi) % (2 * math.pi) - math.pi
        bearing = steer.bearing + turn * (1 - math.exp(-dt / TURN_TIME))
    end
    steer.bearing = kind == "route" and bearing or nil
    return bearing - facing, kind, math.floor(d + 0.5)
end

local function Tick(elapsed)
    wait = wait + elapsed
    if wait < EVERY then return end
    local dt = wait
    wait = 0
    if next(hosts) and NA.Hosted() ~= wasHosted then NA.Changed() end   -- the databar was hidden or shown again
    local shown = active and active:IsShown()
    if not (shown or next(hosts)) then return end
    local angle, kind, d, word = Steer(dt)
    TurnHosts(angle, kind)
    if shown then Show(active, angle, kind, d, word) end
end

local function Hide(h)
    if not h then return end
    h:Hide()
end

local function SetTicking(on)
    if on and not ticking then NV.AddTicker(Tick) ticking = true
    elseif not on and ticking then NV.RemoveTicker(Tick) ticking = false end
end

local function PlaceOwn()
    own:ClearAllPoints()
    local p = NP.Get("arrowPosition")
    local s = UIParent:GetScale() / own:GetScale()
    if p then own:SetPoint("CENTER", UIParent, "CENTER", p.x * s, p.y * s)
    else own:SetPoint("CENTER", UIParent, "CENTER", 0, 220 / own:GetScale()) end
end

local function MakeOwn()
    if own then return own end
    own = NewArrow(UIParent, "TwichUINavigationArrow")
    own:SetFrameStrata("MEDIUM")
    own:SetClampedToScreen(true)
    own:SetMovable(true)
    own:SetScript("OnDragStart", function(f) if not NP.Get("locked") then f:StartMoving() end end)
    own:SetScript("OnDragStop", function(f)
        f:StopMovingOrSizing()
        local cx, cy = f:GetCenter()
        local ux, uy = UIParent:GetCenter()
        -- the saved place is the offset from the screen's middle divided by the interface scale, as PlaceOwn reads it
        local own, ui = f:GetScale(), UIParent:GetScale()
        if cx and ux then
            NP.Set("arrowPosition", { x = math.floor((cx * own - ux) / ui + 0.5), y = math.floor((cy * own - uy) / ui + 0.5) })
        end
    end)
    return own
end

-- The frame (NavFrame) tells the arrow where it is; with Arrow attached, the arrow sits in it.
function NA.Attach(frameObj)
    if not frameObj then return end
    if not inFrame then
        inFrame = NewArrow(frameObj.f, nil)
        inFrame:SetScale(0.8)
    end
    NA.Refresh(frameObj)
end

function NA.Refresh(frameObj)
    frameObj = frameObj or (R.NavFrame and R.NavFrame.Main())
    local attached = NP.Get("arrowAttached") and NP.Get("frame") and frameObj ~= nil
    local navigating = NV.Enabled() and NV.Active()
    wasHosted = NA.Hosted()
    if not navigating then steer.bearing, steer.route, steer.destination = nil, nil, nil end
    if not Wanted() or wasHosted then
        Hide(own)
        Hide(inFrame)
        if frameObj then frameObj.arrowSlot = nil end
        active = nil
        SetTicking(navigating and next(hosts) ~= nil)
        return
    end
    if attached then
        Hide(own)
        if not inFrame then inFrame = NewArrow(frameObj.f, nil) inFrame:SetScale(0.8) end
        Style(inFrame)
        frameObj.arrowSlot = inFrame
        inFrame:Show()
        frameObj.dirty = true
        active = inFrame
    else
        Hide(inFrame)
        if frameObj then frameObj.arrowSlot = nil; frameObj.dirty = true end
        MakeOwn()
        own:SetScale(NP.Get("arrowScale") / 100)
        Style(own)
        local unlocked = not NP.Get("locked")
        own:EnableMouse(unlocked)
        if unlocked then own:RegisterForDrag("LeftButton") else own:RegisterForDrag() end
        PlaceOwn()
        own:Show()
        active = own
    end
    wait = EVERY
    SetTicking(true)
end

-- The databar started or stopped showing navigation: the arrow and the frame make way, or come back.
function NA.Changed()
    NA.Refresh()
    if R.NavFrame then R.NavFrame.Refresh() end
end

function NA.Host(texture)
    if hosts[texture] then return end
    hosts[texture] = true
    wait = EVERY
    NA.Changed()
end

function NA.Unhost(texture)
    if not hosts[texture] then return end
    hosts[texture] = nil
    NA.Changed()
end

NV.Subscribe(function(event)
    if event == "prefs" or event == "state" or event == "destination" or event == "route" then NA.Refresh() end
end)

---------------------------------------------------------------------------
-- The preview: the same arrow, still, labelled
---------------------------------------------------------------------------
local previewArrow

function NA.AttachPreview(frameObj)
    if not previewArrow then previewArrow = NewArrow(frameObj.f, nil) end
    local attached = NP.Get("arrowAttached")
    previewArrow:SetParent(attached and frameObj.f or UIParent)
    previewArrow:SetScale(attached and 0.8 or NP.Get("arrowScale") / 100)
    previewArrow:SetFrameStrata("DIALOG")
    Style(previewArrow)
    previewArrow.last = {}
    Show(previewArrow, math.rad(35), "route", 40)
    SetText(previewArrow, previewArrow.label, "label", attached and "" or "Preview")
    if attached then
        frameObj.arrowSlot = previewArrow
        frameObj.dirty = true
    else
        frameObj.arrowSlot = nil
        previewArrow:ClearAllPoints()
        previewArrow:SetPoint("TOP", frameObj.f, "BOTTOM", 0, -10)
    end
    previewArrow:Show()
    frameObj:Layout()
end

function NA.HidePreview() if previewArrow then previewArrow:Hide() end end

-- A separate arrow for the settings picture. Returns it and a function that draws it with the current look.
function NA.Sample(parent)
    local h = NewArrow(parent, nil)
    return h, function()
        Style(h)
        h.last = {}
        Show(h, math.rad(35), "route", 40)
        h:Show()
    end
end

-- The arrow's size in screen units (its scale applied), for Unlock Mode.
function NA.Footprint()
    local scale = NP.Get("arrowScale") / 100
    return (SIZE + 20) * scale, (SIZE + 30) * scale
end

function NA.Diagnostics()
    return { ticking = ticking, attached = active ~= nil and active == inFrame, shown = active ~= nil and active:IsShown() or false }
end
