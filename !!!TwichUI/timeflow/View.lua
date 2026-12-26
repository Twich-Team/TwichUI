-- Timeflow's one renderer, used by the live rail and by every preview.
--
-- A live icon is anchored to the fill edge of its own invisible StatusBar, fed the client's (possibly hidden)
-- remaining time through a curve: the client places it, and nothing here ever reads that position back. A preview
-- entry carries a plain number instead (entry.preview) and is placed by the same scale in Lua.
-- Completion effects start at the fixed NOW position, never at an icon's.
local R = TwichUI
local S = R.TimeflowStyle
local V = {}
R.TimeflowView = V

local ART = R.PATH .. [[media\timeflow\]]
local FLAT = "Interface\\Buttons\\WHITE8X8"
local MOTES = 10
local CROP = 0.07

local function Tex(parent, layer, file, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    if file then t:SetTexture(ART .. file) end
    return t
end
local function Additive(t) if t.SetBlendMode then t:SetBlendMode("ADD") end return t end
-- Travelling art moves a few pixels a second. Left snapped to the pixel grid it hops from pixel to pixel.
local function Glide(...)
    for i = 1, select("#", ...) do
        local t = select(i, ...)
        if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
    end
end
local function Tint(t, c, a) t:SetVertexColor(c[1], c[2], c[3], a or 1) end
local function Hex(value)
    local a, r, g, b = value:match("^(%x%x)(%x%x)(%x%x)(%x%x)$")
    if not a then return 1, 1, 1, 1 end
    return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, tonumber(a, 16) / 255
end

local function FontPath(name)
    local lib = LibStub and LibStub("LibSharedMedia-3.0", true)
    return lib and lib.Fetch and lib:Fetch("font", name, true) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

-- seconds up to two minutes, then minutes and seconds: "87s", "2m 30s"
function V.FormatSeconds(seconds)
    seconds = math.ceil(seconds)
    if seconds <= 120 then return seconds .. "s" end
    local m, s = math.floor(seconds / 60), seconds % 60
    return s > 0 and (m .. "m " .. s .. "s") or (m .. "m")
end

local formatter
local function Formatter()
    if formatter == nil then
        formatter = false
        pcall(function()
            local f = C_StringUtil.CreateSecondsFormatter()
            f:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
            f:SetDesiredUnitCount(2)
            f:SetMinInterval(Enum.SecondsFormatterInterval.Seconds)
            local limit = C_CurveUtil.CreateCurve()
            limit:SetType(Enum.LuaCurveType.Step)
            limit:AddPoint(0, Enum.SecondsFormatterInterval.Seconds)
            limit:AddPoint(121, Enum.SecondsFormatterInterval.Minutes)
            f:SetMaxIntervalCurve(limit)
            f:SetCanRoundUpLastUnit(true)
            formatter = f
        end)
    end
    return formatter or nil
end

local Methods = {}

function V.DockStep(style, size)
    return math.max(size + math.max(3, style.iconGap + 2), (math.max(7, style.fontSize - 3)) * 4)
end
-- room a side dock needs beyond the rail's history end, for a rail with this many lanes
function V.Reach(style, lanes)
    if not (style.dock and style.dockSide == "before") then return 0 end
    local size = math.floor(style.iconSize * 0.92)
    return 14 + (lanes > 1 and 2 or 3) * V.DockStep(style, size)
end

local OUTLINES = { none = "", outline = "OUTLINE", thick = "THICKOUTLINE" }

-- every piece of Timeflow text takes an outline and a shadow; the shadow color is shared
local function Letter(text, style, font, size, outline, shadow)
    text:SetFont(font, size, OUTLINES[outline] or "OUTLINE")
    local r, g, b, a = Hex(style.textShadowColor)
    text:SetShadowColor(r, g, b, shadow and a or 0)
    text:SetShadowOffset(shadow and 1 or 0, shadow and -1 or 0)
end

local function Label(view, parent, size, part)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    view.labels[#view.labels + 1] = { fs, size, part }
    return fs
end

function V.New(parent)
    local view = setmetatable({ slots = {}, free = {}, entries = {}, effects = {}, freeEffects = {}, docked = {},
        dock = {}, lanes = {}, ticks = {}, labels = {}, clock = 0, pulse = 0 }, { __index = Methods })
    local f = CreateFrame("Frame", nil, parent)
    view.frame = f
    view.back = Tex(f, "BACKGROUND", "panel.tga")
    view.history = Additive(Tex(f, "BORDER", "wisp.tga"))
    view.beam = Additive(Tex(f, "OVERLAY", "now.tga", 1))
    view.beamGlow = Additive(Tex(f, "OVERLAY", "glow.tga"))
    view.nowText = Label(view, f, 1, "now")
    view.nowText:SetText("NOW")
    view.top = CreateFrame("Frame", nil, f)    -- effects above the icons
    view.top:SetAllPoints()
    view.top:SetFrameLevel(f:GetFrameLevel() + 20)
    view.laneLayer = CreateFrame("Frame", nil, f)    -- lane names stay readable over a ready burst
    view.laneLayer:SetAllPoints()
    view.laneLayer:SetFrameLevel(f:GetFrameLevel() + 24)
    return view
end

---------------------------------------------------------------------------
-- Geometry
---------------------------------------------------------------------------
function Methods:X(fraction)
    local g = self.g
    local x = g.nowX + fraction * g.future
    if g.mirrored then return g.width - x end
    return x
end
-- sign of "toward the past" on screen
function Methods:Past() return self.g.mirrored and 1 or -1 end

local function Lane(view, i)
    local lane = view.lanes[i]
    if not lane then
        local f = view.frame
        lane = { rail = Additive(Tex(f, "ARTWORK", "strand.tga")), line = f:CreateTexture(nil, "ARTWORK"),
            glyph = Tex(view.laneLayer, "ARTWORK"), name = Label(view, view.laneLayer, 0, "lane"), cross = Additive(Tex(f, "OVERLAY", "glow.tga")) }
        view.lanes[i] = lane
    end
    return lane
end

local CHRONO = "timeflow/chronomancy/"
local WHITE = {1, 1, 1}
local function Art(tex, role, color, alpha, neutral, painted)
    local resolve = painted and R.LivingInterface.PaintedPath or R.LivingInterface.Path
    local loaded = tex:SetTexture(resolve(role, not neutral and color ~= WHITE))
    Tint(tex, color)
    tex:SetAlpha(alpha)
    tex:SetShown(loaded ~= false and alpha > 0)
    if loaded == false and not tex.missingPilotArt then
        tex.missingPilotArt = true
        if R.Fault then R.Fault("Timeflow artwork", "Could not load " .. role) end
    end
    return loaded ~= false
end

function Methods:StopChronomancy()
    local p = self.chronomancy
    if not p then return end
    R.Experience.Motion.Cancel(self.frame, "chronomancy-flow")
    R.Experience.Motion.Cancel(self.frame, "chronomancy-ready")
    R.Experience.Motion.Cancel(self.frame, "chronomancy-presence")
    for _, tex in ipairs(p.ready) do tex:Hide() end
    -- A cancelled ready channel has no done callback. Clear the lens
    -- deformation before this same frame is shown again.
    if p.painted then
        for _,lane in ipairs(p.lanes) do
            if lane.well then lane.well.surge=0 end
        end
    end
    p.cooloff, p.busy, p.flowRefused, p.presenceTarget = 0, nil, nil, nil
end

local function ChronicleFrame(view)
    local f = view.frame
    local p = { ready = {}, lanes = {}, cooloff = 0, parent = CreateFrame("Frame", nil, f) }
    p.parent:SetAllPoints(f)
    p.parent:SetFrameLevel(f:GetFrameLevel())
    p.parent:EnableMouse(false)
    p.orbit = Additive(Tex(p.parent, "ARTWORK", nil, 1))
    p.glow = Additive(Tex(p.parent, "ARTWORK", nil, 2))
    p.star = Additive(Tex(p.parent, "OVERLAY", nil, 0))
    f:HookScript("OnHide", function() view:StopChronomancy() end)
    f:HookScript("OnShow", function() view:ChronomancyActivity() end)
    return p
end

local Current, Now = R.TimeflowCurrent, R.TimeflowConvergence
local function FocusTexture(p,depth)
    local tex=Additive(Tex(p.parent,"ARTWORK",nil,depth))
    Glide(tex)
    return tex
end

function Methods:ChronomancyStyle()
    local L, f, g, style = R.LivingInterface, self.frame, self.g, self.style
    self:StopChronomancy()
    local painted = style.themeKey == "painted"
    if not L or (not painted and style.themeKey ~= "chronomancy") then
        if self.chronomancy then self.chronomancy.parent:Hide() end
        self.chronomancyActive = false
        self.history:SetTexture(ART .. "wisp.tga")
        self.history:SetAlpha(1)
        self.beam:Show(); self.beamGlow:Show()
        return
    end
    local p = self.chronomancy or ChronicleFrame(self)
    self.chronomancy, self.chronomancyActive = p, true
    local layers = painted and Current.layers or L.RAIL
    p.painted, p.speed = painted, (style.currentSpeed or 100)/100
    p.style, p.moving = L.Policy("timeflow",style)
    p.visible = style.previewLayers or {}
    p.spread = style.currentSpread or 18
    p.flowing = p.moving and style.ambientMotion ~= false
    p.wake = (style.wakeIntensity or 100)/100
    p.release = painted and L.PAINTED_READY or L.READY
    if p.moving and style.flashes and style.intensity>0 then
        for i = #p.ready+1, #p.release do
            p.ready[i] = Additive(Tex(p.parent, "OVERLAY", nil, 2))
            p.ready[i]:Hide()
        end
    end
    p.orbit:SetRotation(0)
    p.presenceTarget = nil
    p.presence = painted and 1 or nil
    p.parent:SetAlpha(p.presence or 1)
    p.parent:Show()
    p.strength = style.intensity / 100
    p.alpha = style.railOpacity / 100
    p.color = style.nowColor ~= "theme" and self.nowColor or WHITE
    p.now, p.y = self:X(0), (g.railY[1]+g.railY[g.count])/2
    local first, last = self:X(0), self:X(1)
    local w = math.max(1, math.abs(last-first))
    p.center, p.direction, p.width = (first+last)/2, g.mirrored and 1 or -1, w

    if painted then Now.Configure(p,g,style) end
    local hasFocus = true
    for i = 1, math.max(g.count, #p.lanes) do
        local lane = p.lanes[i] or {}
        p.lanes[i] = lane
        -- The old strand's soft alpha acts only as a shadow under the
        -- painted current, preserving its silhouette against bright terrain.
        if painted and i<=g.count then
            lane.shift, lane.scale, lane.enabled = lane.shift or {}, lane.scale or {}, lane.enabled or {}
            lane.shade = lane.shade or Tex(p.parent,"BACKGROUND","strand.tga",0)
            lane.shade:ClearAllPoints()
            if style.unfolding then
                lane.shade:SetTexture(ART.."strand.tga","REPEAT","CLAMP")
                lane.shade:SetPoint(g.mirrored and "RIGHT" or "LEFT",f,"TOPLEFT",p.now,-g.railY[i])
                lane.shade:SetHeight(p.spread*1.7)
                Glide(lane.shade)
            else
                if p.unfold then lane.shade:SetTexCoord(0,1,0,1) end
                lane.shade:SetSize(w,p.spread*1.7)
                lane.shade:SetPoint("CENTER",f,"TOPLEFT",p.center,-g.railY[i])
            end
            local sr,sg,sb,sa=Hex(style.textShadowColor)
            lane.shade:SetVertexColor(sr,sg,sb,.43*p.alpha*sa)
        end
        local hero = false
        for n = 1, math.max(#lane,#layers) do
            local tex, row = lane[n], layers[n]
            if i > g.count or not row then
                if tex then tex:Hide() end
            else
                if not tex then
                    tex = Additive(Tex(p.parent,"BACKGROUND",nil,math.min(7,n)))
                    Glide(tex)
                    lane[n] = tex
                end
                tex:ClearAllPoints()
                tex:SetPoint("CENTER",f,"TOPLEFT",p.center,-g.railY[i])
                local left, right = g.mirrored and 1 or 0, g.mirrored and 0 or 1
                if painted then
                    local flip = row.height<0
                    tex:SetSize(row.width or (style.unfolding and 1 or w),math.abs(row.height)*(row.path and not row.lift and .68 or 1))
                    tex:SetTexCoord(left,right,flip and 1 or 0,flip and 0 or 1)
                    if row.past then
                        tex:SetWidth(math.min(row.width,math.max(1,g.nowX-g.gutter)*1.15))
                        tex:SetTexCoord(right,left,0,1)
                    end
                    local role = row.lift and row.role or CHRONO .. row.role
                    local enabled = p.visible[row.key]~=false
                    if row.key=="wake" and p.wake==0 then enabled=false end
                    if row.turns and style.ambientMotion==false and not (style.unfolding and n<=3) then enabled=false end
                    if row.lag and p.visible.solo then enabled=false end
                    if row.key=="focus" then enabled = enabled and p.focusOn and p.visible.feeds~=false end
                    if row.lift then
                        enabled = enabled and style.particles and p.style.particles >= (i-1)*2+n-7
                            and p.moving and p.strength>0
                    end
                    local loaded = Art(tex,role,p.color,row.alpha*p.alpha,row.lift,not row.legacy and not row.lift)
                    if n==1 then hero=loaded end
                    lane.enabled[n] = enabled and loaded
                    tex:SetShown(lane.enabled[n] and not (style.unfolding and n<=3))
                else
                    tex:SetSize(w,row[2])
                    tex:SetTexCoord(left,right,0,1)
                    local loaded = Art(tex, CHRONO .. row[1], p.color, row[3]*p.alpha)
                    if row[1]=="core" then hero=loaded end
                end
            end
        end
        if lane.shade then lane.shade:SetShown(painted and hero and p.visible.woven~=false) end
        if painted and i<=g.count then
            if not Now.Setup(p,lane,i,f,g,FocusTexture,Art) then hasFocus=false end
        elseif lane.well then Now.Hide(lane) end
        if i <= g.count then
            self.lanes[i].rail:SetShown(not hero)
            self.lanes[i].line:SetAlpha(hero and (painted and 0 or .18) or 1)
            self.lanes[i].cross:SetAlpha(hero and (painted and 0 or .30) or 1)
        end
    end
    if style.unfolding or p.unfold then R.TimeflowUnfolding.Configure(self,Art) end
    if style.history > 0 then
        if Art(self.history,CHRONO .. "veil",p.color,p.alpha*.35) == false then
            self.history:SetTexture(ART .. "wisp.tga")
            self.history:Show()
        end
    end
    if painted and p.visible.wake==false then self.history:Hide() end
    local function AtNow(tex, role, size, alpha)
        tex:SetSize(size,size)
        tex:ClearAllPoints()
        tex:SetPoint("CENTER",f,"TOPLEFT",p.now,-p.y)
        return Art(tex,role,p.color,alpha*p.alpha)
    end
    if painted then
        p.star:Hide(); p.orbit:Hide(); p.glow:Hide()
        Current.Draw(p,f,g,p.phase or 0)
    else
        hasFocus=AtNow(p.star,CHRONO .. "convergence",42,.92)
        AtNow(p.orbit,CHRONO .. "orbit",37,.34)
        AtNow(p.glow,"shared/glow",36,.28)
    end
    self.beam:SetShown(not hasFocus)
    self.beamGlow:SetShown(not hasFocus)
    self.pulse = 0
    p.busy, p.flowRefused = nil, nil
    self:ChronomancyActivity()
end

-- One Animation Core channel, even with several lanes and staggered streams.
function Methods:ChronomancyActivity(busy)
    if not self.chronomancyActive then return end
    local p, f, g = self.chronomancy, self.frame, self.g
    if not f:IsVisible() then return end
    if busy == nil then
        busy = self.style.previewCurrent==true
        for _, slot in pairs(self.slots) do
            if slot.entry and (slot.entry.state == "riding" or self.style.temporal and slot.entry.state == "held") then busy = true; break end
        end
    end
    local Motion = R.Experience.Motion
    if p.unfold then return R.TimeflowUnfolding.Activity(self,busy) end
    if p.painted then
        local target = (busy or p.cooloff>0) and 1 or (self.style.idleIntensity or 100)/100
        if target~=p.presenceTarget then
            p.presenceTarget=target
            if p.moving and p.busy~=nil then
                Motion.Play(f,"chronomancy-presence",{from=p.presence,to=target,duration=.45,ease="inout",
                    rank=Motion.RANK.decorative,apply=function(_,v) p.presence=v; p.parent:SetAlpha(v) end})
            else
                p.presence=target
                p.parent:SetAlpha(target)
            end
        end
        -- One decorative clock even in multi-lane mode. Hold the ribbon
        -- phase when idle. NOW has its own cadence independent of rail width.
        local animate=p.flowing and p.strength>0 and p.alpha>0 and (busy or p.focusOn)
        if busy==p.busy and (not animate or p.flowRefused or Motion.Running(f,"chronomancy-flow")) then return end
        p.busy = busy
        if animate then
            if not p.flowRefused and not Motion.Running(f,"chronomancy-flow") then
                local last=0
                p.flowRefused = not Motion.Play(f,"chronomancy-flow",{
                    duration=60, ease="linear", loop=true, moves=true,
                    rank=Motion.RANK.decorative, apply=function(_,value)
                        local elapsed=((value-last)%1)*60
                        last=value
                        p.artTime=p.artTime+elapsed
                        p.orbitTime=p.orbitTime+elapsed*p.orbital
                        if p.busy then
                            p.phase=((p.phase or 0)+elapsed*27*p.speed/(4*p.width))%1
                            Current.Draw(p,f,g,p.phase)
                        else
                            for i=1,g.count do Now.Draw(p,p.lanes[i],i,f) end
                        end
                    end,
                })
            end
        else
            Motion.Cancel(f,"chronomancy-flow")
            p.flowRefused=nil
        end
        return
    end
    if busy == p.busy and (not busy or not p.moving or p.strength==0 or p.flowRefused
        or Motion.Running(f,"chronomancy-flow")) then return end
    if busy ~= p.busy then
        p.busy = busy
        local from, target = p.presence or .66, busy and 1 or .66
        if p.moving and p.strength > 0 then
            Motion.Play(f,"chronomancy-presence",{from=from,to=target,duration=.32,rank=Motion.RANK.decorative,
                apply=function(_, value) p.presence=value; p.parent:SetAlpha(value) end})
        else p.presence=target; p.parent:SetAlpha(target) end
    end
    local function Flow(_, v)
        local dx = p.direction * 7 * v * p.strength
        for i = 1, g.count do
            local lane, y = p.lanes[i], -g.railY[i]
            lane[2]:SetPoint("CENTER",f,"TOPLEFT",p.center + dx*.55,y)
            lane[3]:SetPoint("CENTER",f,"TOPLEFT",p.center + dx,y)
            lane[1]:SetAlpha(p.alpha*(.35 + .12*v*p.strength))
        end
        p.orbit:SetRotation(v*.23*p.strength)
    end
    if busy and p.moving and p.strength > 0 then
        if not Motion.Running(f,"chronomancy-flow") and not p.flowRefused then
            p.flowRefused = not Motion.Play(f,"chronomancy-flow",{from=0,to=1,duration=6.4,ease="there",
                loop=true,moves=true,rank=Motion.RANK.decorative,apply=Flow})
        end
    else
        Motion.Cancel(f,"chronomancy-flow")
        p.flowRefused = nil
        Flow(f,0)
    end
end

function Methods:ChronomancyReady(entry)
    local p = self.chronomancy
    local f, style, g = self.frame, self.style, self.g
    if p.unfold and p.unfold.progress==0 then return end
    if not p.moving or p.strength == 0 or p.alpha == 0 or not f:IsVisible()
        or not style.flashes or entry.ready == "fade" or entry.ready == "sound" then return end
    local Motion = R.Experience.Motion
    if p.style.flash<=0 then return end
    if p.cooloff>0 or Motion.Running(f,"chronomancy-ready") then
        -- Promote a simultaneous important arrival without replaying the flash.
        if p.painted then p.emphasis=math.max(p.emphasis or 1,entry.ready=="important" and 1.28 or 1.1) end
        return
    end
    p.emphasis=entry.ready=="important" and 1.28 or 1
    local displayEmphasis,lastTime=p.emphasis,0
    if p.painted and (p.visible.ready==false or p.releaseGain==0) then return end
    local channel = p.painted and self:LaneOf(entry) or 1
    local y = p.painted and g.railY[channel] or p.y
    local duration=p.painted and .60 or .52
    local scale=p.painted and p.diameter/36 or 1
    local gain=p.painted and p.releaseGain or 1
    p.cooloff = (duration+.01)*p.style.time
    for i, spec in ipairs(p.release) do
        local tex = p.ready[i]
        tex:ClearAllPoints()
        tex:SetPoint("CENTER",f,"TOPLEFT",p.now,-y)
        p.ready[i]:Hide()
        local particles = style.particles and p.style.particles > 0
            and (not p.painted or style.convergenceParticles~=0)
        local enabled = i < 3 or spec.inward or (particles and (i == 3 or p.style.preset == "cinematic"))
        tex:SetTexCoord(spec.inward and g.mirrored and 1 or 0,spec.inward and g.mirrored and 0 or 1,0,1)
        tex.readyArt = enabled and Art(tex,spec[1],p.color,1,i==4,spec.inward)
        tex:Hide()
    end
    Motion.Play(f,"chronomancy-ready",{from=0,to=duration,duration=duration,ease="linear",moves=true,rank=Motion.RANK.decorative,
        apply=function(_, time)
            -- A late important arrival promotes the current response gradually.
            displayEmphasis=displayEmphasis+(p.emphasis-displayEmphasis)*math.min(1,(time-lastTime)/.08)
            lastTime=time
            if p.painted then Now.Release(p,p.lanes[channel],channel,f,time/duration) end
            for i, spec in ipairs(p.release) do
                local tex = p.ready[i]
                local age = time-(spec.delay or 0)
                if tex.readyArt and age>=0 and age < spec[4] then
                    local t = age/spec[4]
                    local size = spec[2]+(spec[3]-spec[2])*Motion.EASE.out(t)
                    if not spec.inward then size=size*displayEmphasis*scale end
                    local fade = i == 1 and Motion.EASE.there(t) or 1-t
                    if spec.inward then
                        Current.Arrival(tex,p,f,p.lanes[channel],-y,size,t)
                        fade=Motion.EASE.there(t)
                    elseif p.painted and i==1 then
                        tex:SetSize(size*.77,size*1.28)
                    elseif p.painted and i==2 then
                        tex:SetSize(size*1.18,size*.94)
                    else
                        tex:SetSize(size,size)
                    end
                    if p.painted and i==1 then
                        -- A quick point of light, then a longer fall into the ripple.
                        fade = t<.36 and Motion.EASE.out(t/.36) or (1-(t-.36)/.64)^2
                    end
                    if p.painted and not spec.inward and i>1 then
                        fade=math.min(1,t*6)*(1-Motion.EASE.inout(t))
                    end
                    if p.painted and i==2 then fade=fade*(style.rippleIntensity or 85)/100 end
                    tex:SetAlpha(math.min(1,fade*spec[5]*p.strength*p.alpha*p.style.flash*gain))
                    tex:Show()
                else tex:Hide() end
            end
        end,
        done=function()
            p.cooloff=0
            if p.painted then Now.Release(p,p.lanes[channel],channel,f,1) end
            for _, tex in ipairs(p.ready) do tex:Hide() end
        end})
end

function Methods:SetStyle(style)
    if self.guideAlpha then self:Guides(1) end
    self.style = style
    local f = self.frame
    local command = style.lanes and #style.lanes > 0
    local count = command and #style.lanes or 1
    -- Positions are never readable, so crowding is handled by fixed rows per ability: each row up is one text
    -- line higher and drawn behind, so every icon's countdown (on its top edge) stays visible.
    local rows = style.layering == "triple" and 3 or style.layering == "stagger" and 2 or 1
    local step = style.fontSize + 3
    -- One row: countdown under the icon. Two: under the lower, over the raised, never on the art.
    -- Three: the middle row has no free side, so all sit on the icon's top edge over a dark plate.
    local onIcon = rows > 2
    local textRoom = (not onIcon and style.countdown) and style.fontSize + 8 or 8
    local headRoom = (rows == 2 and style.countdown) and step or 0
    local laneHeight = math.max(style.laneHeight, style.iconSize + textRoom + (rows - 1) * step + headRoom + 3)
    local top = style.nowLabel and style.nowSize + 7 or 4
    local foot = style.ticks and style.tickLength + style.tickSize + 8 or 4
    local width = style.width
    -- lanes keep their names, the past icons and NOW in separate columns
    local gutter = command and math.floor(style.fontSize * 5.6) + 22 or 0
    local nowX = math.floor(width * style.nowPosition / 100 + 0.5)
    if command then nowX = gutter + math.max(style.history, 8) + math.floor(style.iconSize / 2) + 6 end
    local g = { width = width, height = top + count * laneHeight + foot, nowX = nowX, top = top, laneHeight = laneHeight,
        future = width - nowX - math.floor(style.iconSize / 2) - 10, mirrored = style.direction == "right",
        count = count, textRoom = textRoom, rows = rows, step = step, gutter = gutter, railY = {}, index = {} }
    self.g = g
    self.points = S.Points(style.scale, style.horizon)
    if C_CurveUtil and C_CurveUtil.CreateCurve then
        local curve = C_CurveUtil.CreateCurve()
        if Enum and Enum.LuaCurveType and Enum.LuaCurveType.Linear then curve:SetType(Enum.LuaCurveType.Linear) end
        for _, p in ipairs(self.points) do curve:AddPoint(p[1], p[2]) end
        self.curve = curve
    end
    f:SetSize(width, g.height)

    local theme = style.theme
    self.back:ClearAllPoints()
    self.back:SetPoint("TOPLEFT", f, "TOPLEFT", -18, 10)
    self.back:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 18, -10)
    self.back:SetVertexColor(0.035, 0.033, 0.032, style.background / 100)
    self.back:SetShown(style.background > 0)

    local nowColor = theme.now
    if style.nowColor ~= "theme" then local r, gg, b = Hex(style.nowColor) nowColor = { r, gg, b } end
    self.nowColor = nowColor

    local railAlpha = style.railOpacity / 100
    for i = 1, math.max(count, #self.lanes) do
        local lane = Lane(self, i)
        local shown = i <= count
        local info = command and style.lanes[i]
        if info then g.index[info.id] = i end
        for _, part in ipairs({ lane.rail, lane.line, lane.glyph, lane.name, lane.cross }) do part:SetShown(shown) end
        if shown then
            lane.line:SetAlpha(1); lane.cross:SetAlpha(1)
            local y = top + (i - 1) * laneHeight + laneHeight - textRoom + 1
            g.railY[i] = y
            local color = info and S.LANE_COLORS[info.id] or theme.rail
            local left, right = self:X(0), self:X(1)
            if left > right then left, right = right, left end
            right = right + (g.mirrored and 0 or math.floor(style.iconSize / 2) + 6)
            left = left - (g.mirrored and math.floor(style.iconSize / 2) + 6 or 0)
            lane.rail:ClearAllPoints()
            lane.rail:SetPoint("TOPLEFT", f, "TOPLEFT", left, -(y - 8))
            lane.rail:SetSize(right - left, 16)
            lane.rail:SetTexCoord(0, (right - left) / 512, 0, 1)
            if lane.rail.SetHorizTile then lane.rail:SetTexture(ART .. "strand.tga", "REPEAT", "CLAMP") end
            Tint(lane.rail, color, railAlpha)
            lane.line:ClearAllPoints()
            lane.line:SetPoint("TOPLEFT", f, "TOPLEFT", left, -y)
            lane.line:SetSize(right - left, 1)
            lane.line:SetColorTexture(color[1], color[2], color[3], 0.55 * railAlpha)
            lane.cross:ClearAllPoints()
            lane.cross:SetSize(13, 13)
            lane.cross:SetPoint("CENTER", f, "TOPLEFT", self:X(0), -y)
            Tint(lane.cross, nowColor, 0.6)
            -- lane marks sit in the history corner, above the trail
            local show = info ~= nil
            lane.glyph:SetShown(show)
            lane.name:SetShown(show)
            if show then
                lane.glyph:SetTexture(ART .. "lane-" .. info.id .. ".tga")
                Tint(lane.glyph, color, 0.95)
                lane.glyph:SetSize(12, 12)
                lane.glyph:ClearAllPoints()
                lane.name:ClearAllPoints()
                lane.name:SetTextColor(color[1], color[2], color[3], 1)
                lane.name:SetText(info.label)
                local edge = g.mirrored and "TOPRIGHT" or "TOPLEFT"
                local side = g.mirrored and "RIGHT" or "LEFT"
                local sign = g.mirrored and -1 or 1
                lane.glyph:SetPoint(side, f, edge, sign * 2, -(y - 4))
                lane.name:SetPoint(side, f, edge, sign * 18, -(y - 4))
            end
        end
    end

    -- history trail behind NOW, one wisp across all lanes
    local reach = math.max(1, math.min(style.history, nowX - gutter - 2))
    self.history:ClearAllPoints()
    self.history:SetShown(style.history > 0)
    self.history:SetSize(reach, math.min(48, count * laneHeight))
    self.history:SetPoint(g.mirrored and "LEFT" or "RIGHT", f, "TOPLEFT", self:X(0),
        -(g.railY[1] + g.railY[count]) / 2)
    if g.mirrored then self.history:SetTexCoord(1, 0, 0, 1) else self.history:SetTexCoord(0, 1, 0, 1) end
    Tint(self.history, theme.rail, 0.55 * railAlpha)

    local first, last = g.railY[1], g.railY[count]
    local beamHeight = (last - first) + laneHeight + 18
    self.beam:ClearAllPoints()
    self.beam:SetSize(beamHeight / 2, beamHeight)
    self.beam:SetPoint("CENTER", f, "TOPLEFT", self:X(0), -((first + last) / 2 - (laneHeight - textRoom) / 3))
    Tint(self.beam, nowColor, 1)
    self.beamGlow:ClearAllPoints()
    self.beamGlow:SetSize(24, 24)
    self.beamGlow:SetPoint("CENTER", f, "TOPLEFT", self:X(0), -last)
    Tint(self.beamGlow, theme.glow, 0.32)

    local font = FontPath(style.font)
    for _, entry in ipairs(self.labels) do
        local part = entry[3]
        Letter(entry[1], style, font, math.max(8, style.fontSize + entry[2]), style[part .. "Outline"], style[part .. "Shadow"])
    end
    Letter(self.nowText, style, font, style.nowSize, style.nowOutline, style.nowShadow)
    self.nowText:SetText(style.nowText)
    self.nowText:ClearAllPoints()
    self.nowText:SetPoint("TOP", f, "TOPLEFT", self:X(0), -1)
    self.nowText:SetTextColor(nowColor[1], nowColor[2], nowColor[3], 1)
    self.nowText:SetWidth(style.nowSize * 6)
    self.nowText:SetShown(style.nowLabel)

    local hidden = { finish = not style.tickEnd }
    for _, seconds in ipairs({ 5, 10, 15, 30, 60, 120, 180 }) do hidden[seconds] = not style["tick" .. seconds] end
    local marks = style.ticks and S.Ticks(style.scale, style.horizon, 30 / math.max(60, g.future), hidden) or {}
    local tickFont = style.tickFont == "same" and font or FontPath(style.tickFont)
    local tickAlpha = style.tickOpacity / 100
    local r, gg, b = Hex(style.tickColor)
    for i = 1, math.max(#marks, #self.ticks) do
        local tick = self.ticks[i]
        if not tick then
            tick = { line = f:CreateTexture(nil, "ARTWORK"), text = Label(self, f, -2, "tick") }
            self.ticks[i] = tick
        end
        local mark = marks[i]
        tick.line:SetShown(mark ~= nil)
        tick.text:SetShown(mark ~= nil and style.tickText)
        Letter(tick.text, style, tickFont, style.tickSize, style.tickOutline, style.tickShadow)
        if mark then
            local x = self:X(mark.at)
            tick.line:ClearAllPoints()
            local below = last + textRoom - 4
            local length = style.tickLength
            tick.line:SetSize(1, math.max(1, length))
            tick.line:SetPoint("TOP", f, "TOPLEFT", x, -(style.tickPosition == "on" and last - length / 2 or below))
            tick.line:SetColorTexture(theme.rail[1], theme.rail[2], theme.rail[3], tickAlpha)
            tick.line:SetShown(length > 0)
            tick.text:ClearAllPoints()
            tick.text:SetPoint("TOP", f, "TOPLEFT", x, -(below + length + 1))
            tick.text:SetTextColor(r, gg, b, tickAlpha)
            tick.text:SetText(mark.label)
        end
    end
    self.marks = marks

    for _, slot in pairs(self.slots) do
        slot.wantSize, slot.curSize, slot.curLift, slot.wantLift, slot.grouped = nil
        self:Dress(slot)
    end
    self:Arrange(true)
    for _, slot in pairs(self.slots) do self:Place(slot) end
    self:LayoutDock()
    if R.LivingInterface then self:ChronomancyStyle() end
end

---------------------------------------------------------------------------
-- Slots: one per ability on screen, pooled
---------------------------------------------------------------------------
local function IconSet(parent)
    local icon = CreateFrame("Frame", nil, parent)
    local art = icon:CreateTexture(nil, "ARTWORK")
    art:SetAllPoints()
    art:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
    local border = icon:CreateTexture(nil, "OVERLAY")
    return icon, art, border
end

-- the Design Studio's action sockets: their material edge covers the icon's own edge
local SOCKETS = { iron = "Gameplay/icon_socket_dark_iron", antique = "Gameplay/icon_socket_antique_brass",
    charcoal = "Gameplay/icon_socket_minimal_charcoal" }

local function Border(art, border, kind, size)
    local D = R.DesignTheme
    local socket = SOCKETS[kind] and D and D.Asset and SOCKETS[kind]
    local inset = socket and size * 3 / 64 or 0
    art:ClearAllPoints()
    art:SetPoint("TOPLEFT", inset, -inset)
    art:SetPoint("BOTTOMRIGHT", -inset, inset)
    border:ClearAllPoints()
    border:SetShown(socket and true or false)
    if socket then
        -- the pre-filtered small copies keep the edge clean at icon sizes
        border:SetTexture(D.Asset(D.SizedAsset(socket, size * 1.5)))
        border:SetPoint("TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", 1, -1)
    end
end

-- an ability's countdown text: its own outline and shadow where it has them, else the ones for all
function Methods:TextStyle(slot, force)
    local style, entry = self.style, slot.entry
    local outline = entry and entry.outline or style.textOutline
    local shadow = style.textShadow
    if entry and entry.shadow ~= nil then shadow = entry.shadow end
    if not force and slot.outline == outline and slot.shadow == shadow then return end
    slot.outline, slot.shadow = outline, shadow
    Letter(slot.text, style, FontPath(style.font), style.fontSize, outline, shadow)
    -- the charge count is the icon's text too
    Letter(slot.count, style, FontPath(style.font), math.max(8, style.fontSize - 1), outline, shadow)
end

function Methods:Dress(slot)
    local style = self.style
    local size = slot.wantSize and slot.curSize or style.iconSize
    slot.icon:SetSize(size, size)
    Border(slot.art, slot.border, style.iconBorder, size)
    slot.framed = size
    local font = FontPath(style.font)
    self:TextStyle(slot, true)
    local r, g, b = Hex(style.textColor)
    slot.text:SetTextColor(r, g, b, 1)
    self:PlaceText(slot)
end

function Methods:PlaceText(slot)
    local g = self.g
    if not g then return end
    self:TextStyle(slot)   -- an ability's own choice can change while it rides
    local text, icon = slot.text, slot.icon
    text:ClearAllPoints()
    local gap = self.chronomancyActive and self.chronomancy.painted and (self.style.timerGap or 2) or 0
    if g.rows > 2 then text:SetPoint("TOP", icon, "TOP", 0, -1)
    elseif g.rows == 2 and (slot.row or 0) > 0 then text:SetPoint("BOTTOM", icon, "TOP", 0, 2+gap)
    else text:SetPoint("TOP", icon, "BOTTOM", 0, -5-gap) end
    slot.plate:ClearAllPoints()
    slot.plate:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, 0)
    slot.plate:SetPoint("TOPRIGHT", icon, "TOPRIGHT", 0, 0)
    slot.plate:SetHeight(self.style.fontSize + 3)
    slot.plate:SetShown(g.rows > 2 and self.style.countdown and slot.entry and slot.entry.countdown ~= false or false)
end

-- which fixed row an ability uses; 0 sits on the rail
function Methods:Row(slot)
    local g = self.g
    if g.rows < 2 then
        slot.row, slot.lift, slot.size = 0, 0, self.style.iconSize
    elseif slot.wantSize then
        slot.lift, slot.size = slot.curLift, slot.curSize
    else   -- nothing to judge crowding by (an item, a cooldown running since before a reload): a fixed row
        local row = ((slot.entry.index or slot.serial) - 1) % g.rows
        slot.row, slot.lift, slot.size = row, row * g.step, self.style.iconSize
    end
    slot.icon:SetSize(slot.size, slot.size)
    if slot.framed ~= slot.size then   -- a socket's inset follows the icon
        slot.framed = slot.size
        Border(slot.art, slot.border, self.style.iconBorder, slot.size)
    end
    self:PlaceText(slot)
end

function Methods:Slot(entry)
    local slot = self.slots[entry.key]
    if not slot then
        slot = table.remove(self.free)
        if not slot then
            slot = {}
            local bar = CreateFrame("StatusBar", nil, self.frame)
            bar:SetStatusBarTexture(FLAT)
            bar:SetStatusBarColor(0, 0, 0, 0)
            bar:SetMinMaxValues(0, 1)
            slot.bar = bar
            slot.icon, slot.art, slot.border = IconSet(self.frame)
            slot.text = slot.icon:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            slot.count = slot.icon:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            slot.count:SetPoint("BOTTOMRIGHT", 2, -2)
            -- dark backing for a countdown drawn on the icon
            slot.plate = slot.icon:CreateTexture(nil, "ARTWORK", nil, 3)
            slot.plate:SetColorTexture(0, 0, 0, 0.72)
            -- a fine stem from the icon down to the rail
            slot.pin = slot.icon:CreateTexture(nil, "BACKGROUND")
            slot.pin:SetPoint("TOP", slot.icon, "BOTTOM", 0, -1)
            slot.gem = Additive(Tex(slot.icon, "OVERLAY", "diamond.tga", 2))
            slot.gem:SetSize(8, 8)
            slot.gem:SetPoint("CENTER", slot.pin, "BOTTOM", 0, 0)
            -- the icon rides the bar's fill edge, so the fill must not be snapped either
            Glide(bar:GetStatusBarTexture(), slot.art, slot.border, slot.plate, slot.pin, slot.gem)
            self.serial = (self.serial or 0) + 1
            slot.serial = self.serial
        end
        self.slots[entry.key] = slot
    end
    -- a ride is re-sent on every cooldown event: restyle the slot only when it changes hands
    local fresh = slot.entry ~= entry
    slot.entry = entry
    if fresh then slot.wantSize, slot.curSize, slot.curLift, slot.wantLift, slot.grouped, slot.row = nil end
    slot.art:SetTexture(entry.texture)
    if fresh then self:Dress(slot) end
    return slot
end

local function Opacity(style) return (style.iconOpacity or 100) / 100 end

---------------------------------------------------------------------------
-- Crowding. Icons that would sit on each other shrink and stack. Positions on screen are never read back: the
-- guess comes from a remaining time the game is not hiding, else from when we saw the cooldown start and how long
-- it takes. It only moves icons up, down and in size; along the rail the client still places them.
---------------------------------------------------------------------------
local function Secret(v) return issecretvalue and issecretvalue(v) or false end
local function Remaining(entry, now)
    if entry.state == "held" then return math.huge end
    if entry.preview then return entry.preview end
    local dur = entry.dur
    if dur and dur.GetRemainingDuration then
        local ok, value = pcall(dur.GetRemainingDuration, dur)
        if ok and not Secret(value) and type(value) == "number" then return value end
    end
    local length = entry.learned or entry.length
    if entry.fromStart and entry.since and length and length > 0 then return math.max(0, length - (now - entry.since)) end
end

-- the size stacked icons take, so a full stack is no taller than the rows already reserved
function V.StackSize(iconSize, rows, step)
    return math.floor((iconSize + (rows - 1) * (step - 2)) / rows)
end

local function Sooner(a, b)
    if a.remaining ~= b.remaining then return a.remaining < b.remaining end
    return (a.entry.index or a.serial) < (b.entry.index or b.serial)
end

function Methods:Arrange(snap)
    local g, style = self.g, self.style
    self.sinceArrange = 0
    if not g or g.rows < 2 then return end
    local now = GetTime and GetTime() or 0
    local lists = self.lists or {}
    self.lists = lists
    for i = 1, math.max(g.count, #lists) do
        lists[i] = lists[i] or {}
        wipe(lists[i])
    end
    for _, slot in pairs(self.slots) do
        local entry = slot.entry
        if entry and (entry.state == "riding" or entry.state == "held") and not (style.lanes and #style.lanes > 0 and not g.index[entry.lane]) then
            slot.remaining = Remaining(entry, now)
            if slot.remaining then
                slot.at = (slot.remaining == math.huge and 1 or S.Fraction(self.points, slot.remaining)) * g.future
                table.insert(lists[g.index[entry.lane] or 1], slot)
            else
                slot.row, slot.wantLift, slot.wantSize, slot.curLift, slot.curSize = nil, nil, nil, nil, nil
            end
        end
    end
    local full, small = style.iconSize, V.StackSize(style.iconSize, g.rows, g.step)
    local last = {}
    for _, list in ipairs(lists) do
        table.sort(list, Sooner)
        local from = 1
        while from <= #list do
            -- a group runs while neighbours are closer than an icon; one already grouped holds on a little longer
            local to = from
            while list[to + 1] and list[to + 1].at - list[to].at < full + (list[to + 1].grouped and 5 or 1) do to = to + 1 end
            wipe(last)
            for i = from, to do
                local slot = list[i]
                local row = 0
                if to > from then
                    local best
                    for r = 0, g.rows - 1 do
                        if not last[r] or slot.at - last[r] >= small + 1 then row = r; best = true; break end
                    end
                    if not best then
                        for r = 1, g.rows - 1 do if (last[r] or -1e9) < (last[row] or -1e9) then row = r end end
                    end
                    last[row] = slot.at
                end
                slot.grouped = to > from
                slot.row = row
                slot.wantSize = to > from and small or full
                slot.wantLift = to > from and row * (small + 2) or 0
                if snap or not slot.curSize then slot.curSize, slot.curLift = slot.wantSize, slot.wantLift end
            end
            from = to + 1
        end
    end
end

-- glides icons to their place in the stack; returns true while one is still moving
function Methods:Settle(elapsed)
    local busy = false
    local k = self.style.reducedMotion and 1 or math.min(1, elapsed * 12)
    for _, slot in pairs(self.slots) do
        if slot.entry and slot.wantSize and (slot.curSize ~= slot.wantSize or slot.curLift ~= slot.wantLift) then
            slot.curSize = slot.curSize + (slot.wantSize - slot.curSize) * k
            slot.curLift = slot.curLift + (slot.wantLift - slot.curLift) * k
            if math.abs(slot.curSize - slot.wantSize) < 0.2 and math.abs(slot.curLift - slot.wantLift) < 0.2 then
                slot.curSize, slot.curLift = slot.wantSize, slot.wantLift
            else busy = true end
            self:Place(slot)
        end
    end
    return busy
end

local function Unbind(slot)
    if slot.binding then slot.binding:SetEnabled(false) end
    slot.text:SetText("")
    slot.count:SetText("")
end

function Methods:Drop(key)
    local slot = self.slots[key]
    if not slot then return end
    Unbind(slot)
    slot.bar:Hide()
    slot.icon:Hide()
    slot.entry = nil
    slot.wantSize, slot.curSize, slot.curLift, slot.wantLift, slot.grouped = nil
    self.slots[key] = nil
    self.free[#self.free + 1] = slot
end

function Methods:LaneOf(entry) return self.g.index[entry.lane] or 1 end
local function Hidden(view, entry)
    return view.style.lanes and #view.style.lanes > 0 and not view.g.index[entry.lane]
end

function Methods:Feed(slot)
    local entry = slot.entry
    if entry.dur and self.curve then
        slot.bar:SetValue(entry.dur:EvaluateRemainingDuration(self.curve))
    end
end

-- anchors a slot for its entry's state
function Methods:Place(slot)
    local entry, g, style = slot.entry, self.g, self.style
    if not entry or not g then return end
    local i = self:LaneOf(entry)
    self:Row(slot)
    local rail = style.theme.rail
    slot.pin:SetSize(1, slot.lift + 3)
    slot.pin:SetColorTexture(rail[1], rail[2], rail[3], 0.75)
    Tint(slot.gem, style.theme.now, 0.95)
    -- a waiting ability is not on the clock yet, so it has no mark on the rail
    slot.gem:SetShown(entry.state ~= "held")
    slot.pin:SetShown(entry.state ~= "held")
    local y = g.railY[i] - slot.size / 2 - 3 - slot.lift
    local f, icon, bar = self.frame, slot.icon, slot.bar
    if Hidden(self, entry) or entry.state == "idle" then
        icon:Hide()
        bar:Hide()
        return
    end
    icon:ClearAllPoints()
    icon:SetFrameLevel(f:GetFrameLevel() + 2 + (g.rows - 1 - (slot.row or 0)) * 4 + slot.serial % 4)
    if entry.state == "held" then
        Unbind(slot)
        bar:Hide()
        icon:SetPoint("CENTER", f, "TOPLEFT", self:X(1), -y)
        icon:SetAlpha(0.45 * Opacity(style))
        slot.text:SetText(style.countdown and "held" or "")
    elseif entry.preview then
        bar:Hide()
        local at = S.Fraction(self.points, entry.preview)
        icon:SetPoint("CENTER", f, "TOPLEFT", self:X(at), -y)
        icon:SetAlpha(Opacity(style))
        slot.text:SetText(style.countdown and entry.countdown ~= false and V.FormatSeconds(entry.preview) or "")
        slot.count:SetText(entry.stacks and tostring(entry.stacks) or "")
    else
        bar:ClearAllPoints()
        bar:SetSize(g.future, 1)
        bar:SetPoint(g.mirrored and "RIGHT" or "LEFT", f, "TOPLEFT", self:X(0), -y)
        if bar.SetReverseFill then bar:SetReverseFill(g.mirrored) end
        bar:Show()
        self:Feed(slot)
        icon:SetPoint("CENTER", bar:GetStatusBarTexture(), g.mirrored and "LEFT" or "RIGHT", 0, 0)
        icon:SetAlpha(Opacity(style))
    end
    icon:Show()
end

local function Bind(view, slot)
    local entry = slot.entry
    if not (view.style.countdown and entry.countdown ~= false) then
        if slot.binding then slot.binding:SetEnabled(false) end
        slot.text:SetText("")
        return
    end
    if not slot.binding then
        slot.binding = C_DurationUtil.CreateDurationTextBinding()
        slot.binding:SetFontString(slot.text)
        local f = Formatter()
        if f then slot.binding:SetFormatter(f) end
    end
    slot.binding:SetDuration(entry.dur)
    slot.binding:SetEnabled(true)
end

-- Only the live view and explicit linger demonstrations opt into this
-- lifecycle. A real completion starts the hold, never a sweep or a hide.
function Methods:Guides(alpha)
    if self.guideAlpha == alpha then return end
    self.guideAlpha = alpha
    self.back:SetAlpha(alpha)
    self.nowText:SetAlpha(alpha)
    for _, tick in ipairs(self.ticks) do
        tick.line:SetAlpha(alpha)
        tick.text:SetAlpha(alpha)
    end
    for _, lane in ipairs(self.lanes) do
        lane.glyph:SetAlpha(alpha)
        lane.name:SetAlpha(alpha)
    end
end

function Methods:ResetTemporal()
    self.lingerLeft = nil
    local p = self.chronomancyActive and self.chronomancy
    local u = p and p.unfold
    if u then
        u.progress, u.target, u.calm, u.idle = 0, 0, 0, 0
        p.busy = nil
        p.parent:SetAlpha(0)
        u.history:SetAlpha(0)
    end
end

function Methods:Retaining()
    local u = self.chronomancyActive and self.chronomancy.unfold
    return self.lingerLeft ~= nil or (u and u.progress > 0)
end

local function Arrive(view)
    view.lingerLeft = nil
    if view.style.temporal then view:ChronomancyActivity(true) end
end

function Methods:Ride(entry)
    Arrive(self)
    self:Undock(entry.key)
    local slot = self:Slot(entry)
    slot.bar:SetMinMaxValues(0, 1)
    self:Arrange()
    self:Place(slot)
    if entry.dur then
        local ok, err = pcall(Bind, self, slot)
        if not ok then self.lastError = tostring(err) end
    end
    if entry.charges and C_Spell and C_Spell.GetSpellDisplayCount then
        -- the client's own count text, shown without ever being read
        pcall(function() slot.count:SetText(C_Spell.GetSpellDisplayCount(entry.id)) end)
    end
end

function Methods:Held(entry)
    Arrive(self)
    self:Undock(entry.key)
    local slot = self:Slot(entry)
    self:Arrange()
    self:Place(slot)
end

function Methods:Idle(entry)
    local slot = self.slots[entry.key]
    if not slot then return end
    Unbind(slot)
    slot.bar:Hide()
    slot.icon:Hide()
    slot.wantSize, slot.curSize, slot.curLift, slot.wantLift, slot.grouped = nil
end

---------------------------------------------------------------------------
-- Ready dock: abilities that stay until used again
---------------------------------------------------------------------------
function Methods:LayoutDock()
    local g, style, f = self.g, self.style, self.frame
    local lanes = g.count > 1 and style.dockSide == "before"
    local size = math.floor(style.iconSize * 0.92)
    if lanes then size = math.min(size, g.laneHeight - 4) end
    local shown, perLane = 0, {}
    for i = 1, math.max(#self.docked, #self.dock) do
        local entry = self.docked[i]
        local button = self.dock[i]
        if entry and style.dock and not Hidden(self, entry) then
            if not button then
                button = {}
                button.icon, button.art, button.border = IconSet(f)
                button.glow = Additive(Tex(button.icon, "OVERLAY", "glow.tga", 2))
                button.glow:SetSize(10, 10)
                button.glow:SetPoint("CENTER", button.icon, "TOP", 0, 4)
                button.label = button.icon:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                button.label:SetPoint("TOP", button.icon, "BOTTOM", 0, -2)
                self.dock[i] = button
            end
            shown = shown + 1
            local lane = self:LaneOf(entry)
            local place = shown
            if lanes then perLane[lane] = (perLane[lane] or 0) + 1; place = perLane[lane] end
            -- READY sits under each icon, so the step is at least as wide as the word
            local step = (place - 1) * V.DockStep(style, size)
            local sign = self:Past()
            button.icon:SetSize(size, size)
            Border(button.art, button.border, style.iconBorder, size)
            button.art:SetTexture(entry.texture)
            Tint(button.glow, style.theme.glow, 0.95)
            button.icon:ClearAllPoints()
            if style.dockSide == "before" then
                local edge = g.mirrored and "LEFT" or "RIGHT"
                local y = lanes and g.railY[lane] - 4 or g.railY[g.count] - size / 2
                button.icon:SetPoint(edge, f, g.mirrored and "TOPRIGHT" or "TOPLEFT", sign * (14 + step), -y)
            else
                local x = self:X(0) - sign * step
                if style.dockSide == "above" then button.icon:SetPoint("BOTTOM", f, "TOPLEFT", x, 6)
                else button.icon:SetPoint("TOP", f, "BOTTOMLEFT", x, -6) end
            end
            Letter(button.label, style, FontPath(style.font), math.max(7, style.fontSize - 3), style.dockOutline, style.dockShadow)
            button.label:SetTextColor(style.theme.mote[1], style.theme.mote[2], style.theme.mote[3], 0.9)
            button.label:SetText("READY")
            button.label:SetShown(style.dockLabel)
            button.size = size
            if entry.arriving then entry.arriving = nil; button.age = style.reducedMotion and nil or 0 end
            if not button.age then button.icon:SetAlpha(Opacity(style)) end
            button.icon:Show()
            button.entry = entry
        elseif button then
            button.icon:Hide()
            button.entry = nil
        end
    end
    self.dockShown = shown
end

function Methods:Dock(entry)
    for _, e in ipairs(self.docked) do if e.key == entry.key then return end end
    entry.arriving = true
    self.docked[#self.docked + 1] = entry
    self:LayoutDock()
end
function Methods:Undock(key)
    for i, e in ipairs(self.docked) do
        if e.key == key then
            table.remove(self.docked, i)
            self:LayoutDock()
            return
        end
    end
end

---------------------------------------------------------------------------
-- Completion effects, pooled and advanced by Update
---------------------------------------------------------------------------
local function MakeEffect(view)
    local top = view.top
    local e = { motes = {} }
    e.icon, e.art, e.border = IconSet(top)
    e.burst = Additive(Tex(top, "OVERLAY", "burst.tga"))
    e.flash = Additive(Tex(top, "OVERLAY", "glow.tga", 1))
    for i = 1, MOTES do e.motes[i] = { tex = Additive(Tex(top, "OVERLAY", nil, 2)) } end
    return e
end

local function HideEffect(e)
    e.icon:Hide()
    e.burst:Hide()
    e.flash:Hide()
    for _, m in ipairs(e.motes) do m.tex:Hide() end
end

-- One Animation Core clock per rail while afterimages are visible. Slots
-- stay separated throughout the fade, including the very first frame.
local function ExitTick(view,dt)
    local active=false
    for i=#view.effects,1,-1 do
        local e=view.effects[i]
        if e.exit then
            e.t=e.t+dt
            if e.t>=e.life or not view.frame:IsVisible() then
                HideEffect(e)
                view.freeEffects[#view.freeEffects+1]=table.remove(view.effects,i)
            else
                view:Draw(e)
                active=true
            end
        end
    end
    return active
end

local function ExitSlot(view,y)
    local g=view.g
    local room=g.nowX-g.gutter-3
    local size=math.min(math.floor(view.style.iconSize*.84),math.max(14,math.floor(room/3)-3))
    local capacity=math.min(3,math.floor(room/(size+3)))
    for slot=1,capacity do
        local free=true
        for _,e in ipairs(view.effects) do
            if e.railY==y and e.exit==slot then free=false; break end
        end
        if free then return slot,size end
    end
end

function Methods:BeginLinger()
    if self.style.temporal and self.frame:IsVisible() and self.style.lingerDuration > 0 then
        for _, slot in pairs(self.slots) do
            if slot.entry and slot.entry.state ~= "idle" then return end
        end
        self.lingerLeft = self.style.lingerDuration
    end
end

function Methods:Complete(entry)
    self:BeginLinger()
    if Hidden(self, entry) then return end
    local style, g = self.style, self.g
    if style.temporal and not self.frame:IsVisible() then
        if entry.ready == "dock" and style.dock then self:Dock(entry) end
        return
    end
    if self.chronomancyActive then self:ChronomancyReady(entry) end
    local i = self:LaneOf(entry)
    local slot,size
    local compact=self.chronomancyActive and self.chronomancy.painted
    -- Legacy themes retain their single-icon burst. If a second finish
    -- joins it, move the pair into the same coordinated exit as Painted.
    if not compact and R.Experience then
        for _,other in ipairs(self.effects) do
            if other.railY==g.railY[i] and (other.exit or other.t<.15) then
                compact=true
                if not other.exit then
                    local first,small=ExitSlot(self,other.railY)
                    if first then
                        HideEffect(other)
                        other.exit,other.exitSize,other.life=first,small,.785
                        self:Draw(other)
                        R.Experience.Motion.Clock(self,"timeflow-exit",ExitTick)
                    end
                end
                break
            end
        end
    end
    if compact then
        slot,size=ExitSlot(self,g.railY[i])
        if not slot and entry.ready=="important" then
            -- A packed exit can give an ordinary afterimage's place to a
            -- priority ability. No live slot or timeline anchor is moved.
            for index=#self.effects,1,-1 do
                local other=self.effects[index]
                if other.exit and other.railY==g.railY[i] and other.accent==1 then
                    slot,size=other.exit,other.exitSize
                    HideEffect(other)
                    self.freeEffects[#self.freeEffects+1]=table.remove(self.effects,index)
                    break
                end
            end
        end
        if not slot then
            if entry.ready=="dock" and style.dock then self:Dock(entry) end
            return
        end
    end
    local e = table.remove(self.freeEffects) or MakeEffect(self)
    e.exit,e.exitSize=slot,size
    e.accent = entry.ready=="important" and 1.2 or 1
    e.x, e.y = self:X(0), g.railY[i] - style.iconSize / 2 - 3
    e.railY = g.railY[i]
    e.t, e.life = 0, slot and (.73+.055*slot) or 1.2
    e.pop = entry.ready ~= "fade" and entry.ready ~= "sound" and not style.reducedMotion
    e.flare = not slot and e.pop and style.flashes and not self.chronomancyActive
    e.slide = not style.reducedMotion
    e.art:SetTexture(entry.texture)
    Border(e.art, e.border, style.iconBorder, style.iconSize)
    Tint(e.burst, style.theme.glow)
    Tint(e.flash, style.theme.now)
    local count = 0
    if not slot and style.particles and e.pop and not self.chronomancyActive then count = math.floor(MOTES * style.intensity / 100 + 0.5) end
    for n, m in ipairs(e.motes) do
        m.on = n <= count
        if m.on then
            -- fixed spread, so the same effect looks the same in a preview
            local angle = (n * 2.399963) % (2 * math.pi)
            local speed = 16 + (n * 7) % 19
            m.vx, m.vy = math.cos(angle) * speed, math.abs(math.sin(angle)) * speed * 0.8 + 6
            m.size = 5 + (n % 3) * 2
            m.tex:SetTexture(ART .. style.theme.particle .. ".tga")
            Tint(m.tex, style.theme.mote)
        end
    end
    self.effects[#self.effects + 1] = e
    if slot then R.Experience.Motion.Clock(self,"timeflow-exit",ExitTick) end
    if e.flare then self.pulse = 1 end
    self:Draw(e)
    if entry.ready == "dock" and style.dock then self:Dock(entry) end
end

local function Ease(t) return 1 - (1 - t) * (1 - t) end

function Methods:Draw(e)
    local style, f, t = self.style, self.frame, e.t
    if e.exit then
        local ease=R.Experience.Motion.EASE
        local fade=ease.inout(math.max(0,(t-.18)/(e.life-.18)))
        local offset=(e.exit-.5)*(e.exitSize+3)+2
        if e.slide then offset=offset+2*ease.out(t/e.life) end
        e.icon:SetSize(e.exitSize,e.exitSize)
        e.icon:ClearAllPoints()
        e.icon:SetPoint("CENTER",f,"TOPLEFT",e.x+self:Past()*offset,-e.y)
        e.icon:SetAlpha((1-fade)*Opacity(style))
        if e.art.SetDesaturated then e.art:SetDesaturated(false) end
        e.icon:Show()
        return
    end
    local size = style.iconSize
    local hold = e.pop and 0.22 or 0.05
    local p = math.min(1, math.max(0, (t - hold) / (e.life - hold)))
    local scale = 1
    if e.pop and t < hold then scale = 1 + 0.38 * Ease(t / hold)
    elseif e.pop then scale = 1 + 0.38 * math.max(0, 1 - (t - hold) / 0.2) end
    local room = math.max(0, math.min(style.history, self.g.nowX - self.g.gutter - size / 2))
    if e.pop then scale=1+(scale-1)*e.accent end
    local x = e.x + (e.slide and self:Past() * room*Ease(p) or 0)
    e.icon:SetSize(size * scale, size * scale)
    e.icon:ClearAllPoints()
    e.icon:SetPoint("CENTER", f, "TOPLEFT", x, -e.y)
    e.icon:SetAlpha((1 - p * p) * Opacity(style))
    if e.art.SetDesaturation then e.art:SetDesaturation(p) end
    e.icon:Show()
    local strength = style.intensity / 100
    local function Burst(tex, from, to, life, alpha)
        local k = t / life
        if not e.flare or k >= 1 then tex:Hide() return end
        local width = size * (from + (to - from) * Ease(k))
        tex:SetSize(width, width)
        tex:ClearAllPoints()
        tex:SetPoint("CENTER", f, "TOPLEFT", e.x, -e.y)
        tex:SetAlpha((1 - k) * alpha * strength)
        tex:Show()
    end
    Burst(e.burst, 1.2, 3.2, 0.6, 1)
    Burst(e.flash, 1.6, 2.6, 0.35, 1)
    for _, m in ipairs(e.motes) do
        local k = t / e.life
        if m.on and k < 1 then
            m.tex:SetSize(m.size, m.size)
            m.tex:ClearAllPoints()
            m.tex:SetPoint("CENTER", f, "TOPLEFT", e.x + m.vx * t + style.theme.drift * t * t,
                -(e.railY - m.vy * t + (style.theme.particle == "leaf" and 20 * t * t or 0)))
            m.tex:SetAlpha((1 - k) * strength)
            m.tex:Show()
        else m.tex:Hide() end
    end
end

-- advances effects and feeds live bars; returns true while it needs to run again
function Methods:Update(elapsed, hidden)
    local busy, riding = false, false
    for _, slot in pairs(self.slots) do
        if self.style.temporal and slot.entry and slot.entry.state == "held" then
            riding = true
        elseif slot.entry and slot.entry.state == "riding" then
            riding = true
            if slot.entry.dur then
                if not hidden then self:Feed(slot) end    -- nothing to move while the rail is not shown
                busy = true
            end
        end
    end
    if self.lingerLeft then
        self.lingerLeft = self.lingerLeft - elapsed
        if self.lingerLeft <= 1e-6 or hidden then self.lingerLeft = nil end
        busy = busy or self.lingerLeft ~= nil
    end
    if self.chronomancyActive then
        local p = self.chronomancy
        p.cooloff = math.max(0, p.cooloff - elapsed)
        if not hidden then self:ChronomancyActivity(riding or self.style.previewCurrent==true) end
        busy = busy or p.cooloff > 0 or (not hidden and p.unfold and p.unfold.target == 0 and p.unfold.progress > 0)
    end
    if not hidden then
        self.sinceArrange = (self.sinceArrange or 0) + elapsed
        if self.sinceArrange >= 0.1 then self:Arrange() end
        if self:Settle(elapsed) then busy = true end
    end
    for i = #self.effects, 1, -1 do
        local e = self.effects[i]
        if not e.exit then e.t = e.t + elapsed end
        if e.exit then
            busy = true
        elseif e.t >= e.life then
            HideEffect(e)
            table.remove(self.effects, i)
            self.freeEffects[#self.freeEffects + 1] = e
        else
            self:Draw(e)
            busy = true
        end
    end
    -- an arrival in the dock settles in from slightly larger
    for _, button in ipairs(self.dock) do
        if button.age then
            button.age = button.age + elapsed
            local k = math.min(1, button.age / 0.35)
            local size = button.size * (1 + 0.45 * (1 - Ease(k)))
            button.icon:SetSize(size, size)
            button.icon:SetAlpha(Ease(k) * Opacity(self.style))
            if k >= 1 then button.age = nil else busy = true end
        end
    end
    if self.pulse > 0 then
        self.pulse = math.max(0, self.pulse - elapsed * 1.8)
        self.beamGlow:SetSize(24 + 30 * self.pulse, 24 + 30 * self.pulse)
        self.beamGlow:SetAlpha(0.32 + 0.68 * self.pulse)
        busy = true
    end
    return busy
end

function Methods:ClearEffects()
    if R.Experience then R.Experience.Motion.Cancel(self,"timeflow-exit") end
    for i = #self.effects, 1, -1 do
        HideEffect(self.effects[i])
        self.freeEffects[#self.freeEffects + 1] = table.remove(self.effects, i)
    end
    self.pulse = 0
end

function Methods:Clear()
    self:ClearEffects()
    self.lingerLeft = nil
    if self.intake then R.TimeflowFeedback.Cancel(self) end
    self:StopChronomancy()
    if self.style and self.style.temporal then self:ResetTemporal() end
    for key in pairs(self.slots) do self:Drop(key) end
    wipe(self.docked)
    if self.g then self:LayoutDock() end
end

-- how far the dock may reach past the rail's history end, so previews can leave room for it
function Methods:Overhang()
    return V.Reach(self.style, self.g.count)
end

-- clickable areas for the design canvas, in this view's top-left coordinates
function Methods:Parts()
    local g, style, parts = self.g, self.style, {}
    local function Add(key, object, title, x, y, w, h, level)
        parts[#parts + 1] = { key = key, object = object, title = title, x = x, y = y, w = w, h = h, level = level }
    end
    Add("now", "now", "NOW marker", self:X(0) - 9, 0, 18, g.height - 4, 14)
    for i = 1, g.count do
        local left = math.min(self:X(0), self:X(1))
        Add("rail:" .. i, "rail", "Rail and lanes", left + 10, g.railY[i] - 5, math.abs(self:X(1) - self:X(0)) - 10, 10, 11)
    end
    local n = 0
    for _, slot in pairs(self.slots) do
        local entry = slot.entry
        if entry and entry.preview and entry.state ~= "idle" and not Hidden(self, entry) then
            n = n + 1
            local x = self:X(S.Fraction(self.points, entry.preview))
            local y = g.railY[self:LaneOf(entry)] - slot.size - 3 - slot.lift
            Add("icon:" .. n, "icon", "Ability icons", x - slot.size / 2, y, slot.size, slot.size, 13)
        end
    end
    local over = self:Overhang()
    if over > 0 then
        Add("dock", "dock", "Ready dock", g.mirrored and g.width + 6 or -over, g.railY[1] - style.iconSize,
            over - 6, g.railY[g.count] - g.railY[1] + style.iconSize + 6, 12)
    end
    -- kept while hidden, so the marks can be switched back on from the canvas
    local tall = style.ticks and style.tickSize + style.tickLength + 2 or 8
    Add("ticks", "ticks", "Time marks", math.min(self:X(0), self:X(1)) + 10, g.height - tall,
        math.abs(self:X(1) - self:X(0)), tall, 12)
    return parts
end
