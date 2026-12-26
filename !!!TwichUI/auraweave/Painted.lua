-- Only native groups touch adopted art. No duration, fill bounds, aura data or
-- per-button callback enters the motion driver. Only previews have readable crops.
local R = TwichUI
local P = {}
R.AuraweavePainted = P

local function Sprite(fx, name, layer, blend)
    if not fx[name] then
        local texture = fx.clip:CreateTexture(nil,"ARTWORK",nil,layer)
        texture:Hide()
        texture:SetBlendMode(blend or "ADD")
        texture:AddMaskTexture(fx.mask)
        fx[name] = texture
    end
    return fx[name]
end

-- A single Animation Core channel serves all unrestricted preview textures.
-- Sampling each cell explicitly also works in renderers that accept FlipBook
-- settings but cannot display the animation. No live button is registered here.
local previews, last = {}, 0
local function Sample(fx, frame)
    local sheet = fx.style.previewSheet
    local col, row = frame%sheet.columns, math.floor(frame/sheet.columns)
    local x, y = col/sheet.columns+sheet.insetX, row/sheet.rows+sheet.insetY
    -- Exactly one complete guarded cell. Depletion changes the clip only.
    fx.loop:SetTexCoord(fx.style.reverse and x+sheet.spanX or x,
        fx.style.reverse and x or x+sheet.spanX,y,y+sheet.spanY)
    fx.cell = frame
end

function P.Crop(fx, fraction)
    fx.fraction=fraction
end

local function Advance(_, now)
    local elapsed = (now-last)%1
    last = now
    for fx in pairs(previews) do
        local s=fx.style
        fx.phase=((fx.phase or 0)+elapsed*s.rate)%1
        local cell=math.floor(fx.phase*s.previewSheet.frames)
        if cell~=fx.cell then Sample(fx,cell) end
    end
end
function P.Start(fx)
    if fx.ambientPaused or fx.style.comparison or not fx.style.previewSheet then return end
    local motion=R.Experience.Motion
    previews[fx]=true
    if not motion.Running(P,"painted-preview") then
        last=0
        motion.Play(P,"painted-preview",{duration=1,ease="linear",loop=true,moves=true,
            rank=motion.RANK.decorative,apply=Advance})
    end
end
function P.Stop(fx)
    if not previews[fx] then return end
    previews[fx]=nil
    if not next(previews) then R.Experience.Motion.Cancel(P,"painted-preview") end
end

local function Sheet(fx, regions, style, path, s)
    local spec = R.Experience.Assets.Get("living-interface-v2/" .. path .. "body_loop" .. (style.paintTint and "_tint" or ""))
    local sheet = spec.sheet
    local geometry, paint = regions.geometry, regions.paint
    local alpha = paint.fillAlpha
    local tex = Sprite(fx,"loop",0,spec.blend)
    local group
    tex:ClearAllPoints()
    tex:SetVertexColor(paint.r,paint.g,paint.b)
    tex:SetAlpha(0) -- an unbound or stopped flipbook cannot expose a grid
    if tex:SetTexture(R.Experience.Assets.Path(spec)) == false then return end
    if regions.preview then
        if not fx.phase and fx.living then fx.phase=fx.living.phase; fx.cell=math.floor(fx.phase*sheet.frames) end
        s.previewSheet = sheet
        s.rate = R.Experience.Resolve().time/(s.recipe.cycle*s.pace)
        tex:SetAllPoints(regions.bar)
        Sample(fx,fx.cell or 0)
        tex:SetAlpha(alpha)
    else
        -- Expand the independent sheet beneath the native mask so its 2px
        -- guard plus half a texel on each side are outside the visible area.
        local cellW, cellH = spec.width/sheet.columns, spec.height/sheet.rows
        local inset = 2*sheet.guard+1
        tex:SetTexCoord(s.reverse and 1 or 0,s.reverse and 0 or 1,0,1)
        tex:SetPoint("CENTER",regions.bar,"CENTER")
        tex:SetSize(geometry.barWidth*cellW/(cellW-inset),geometry.height*cellH/(cellH-inset))
        group = R.Experience.Motion.NativeTrack(fx.groups,"loop",tex,{
            sheet=sheet, duration=s.recipe.cycle*s.pace, from=alpha, to=alpha,
        })
    end
    -- Draw one straight-alpha body. On live buttons the still is muted
    -- only after the client accepts the native animation binding.
    if regions.preview then regions.bar:SetStatusBarColor(paint.r,paint.g,paint.b,0) end
    tex:Show()
    return group
end

local function BindSheet(fx,regions,style,path,s,paint)
    if s.sheet and not fx.unsupported then
        local ok, group = pcall(Sheet,fx,regions,style,path,s)
        if ok then s.loop = group
        else
            fx.unsupported = true
            s.previewSheet = nil
            if fx.loop then fx.loop:Hide() end
            regions.bar:SetStatusBarColor(paint.r,paint.g,paint.b,paint.fillAlpha)
            if R.Fault then R.Fault("Auraweave flipbook",group) end
        end
    end
end

function P.Style(fx, regions, style, path, accent, gain, policy, moving)
    local L, paint = R.LivingInterface, regions.paint
    local strength = (style.motionIntensity or 50)/100
    if style.motion == "subtle" then strength = strength*.6 end
    local still = not moving or style.motion=="static" or strength<=0 or paint.opacity==0
    local recipe = L.PAINTED[style.painted]
    local s = {
        painted=style.painted, recipe=recipe, strength=strength, still=still, edgePreset=style.edgePreset,
        pace=policy.time*100/(style.motionSpeed or 100), gain=gain, reverse=paint.reverse,
        wisps=style.wisps~=false and gain>0, edge=style.edgeGlow~=false and gain>0,
    }
    local visible = style.previewLayers or {}
    s.unit = math.min(1.3,regions.geometry.height/18)
    s.light = s.edge and visible.light~=false
    s.edge = s.edge and visible.crest~=false
    s.wisps = s.wisps and visible.detailArt~=false
    if s.wisps and not still then fx.detail:SetAlpha(gain*(.23-.09*strength)) end
    s.particle = visible.particle~=false and not still and style.motes~=false and policy.particles>0 and gain>0
        and (regions.preview or regions.pilotMote) or false
    s.assign = visible.events~=false and not still and gain>0 and style.edgeGlow~=false and style.assignmentFlash~=false and policy.flash>0
    s.flash = policy.flash
    s.previewEvents = regions.preview and visible.events~=false and not still and gain>0 and policy.flash>0
    s.sheet = visible.loop~=false and not still and paint.fillAlpha>0 and style.wisps~=false
    s.ending = visible.events~=false and not still and gain>0 and style.edgeGlow~=false and style.endFlash~=false and policy.flash>0
    s.budget=regions.preview and policy.particles or (regions.pilotMote==2 and 2 or 1)
    -- Dedicated Studio rows use this same painted fill and guarded sheet.
    -- Their inspection clock owns every pose, including one-shot effects.
    s.treatment = regions.preview and style.previewTreatment or style.boundaryStyle or "living"
    if regions.preview and style.previewTreatment then
        s.comparison=style.previewTreatment
        fx.style=s
        if fx.loop then fx.loop:Hide() end
        BindSheet(fx,regions,style,path,s,paint)
        R.AuraweaveEdges.Boundary(fx,regions,s,accent)
        return
    end
    R.AuraweaveEdges.Style(fx,regions,style,s,path,visible)
    R.AuraweaveEdges.Boundary(fx,regions,s,accent)
    -- Only changes to animation parameters warrant restarting native groups.
    local key = table.concat({style.painted,s.edgePreset or "living",s.pace,strength,gain,paint.fillAlpha,policy.flash,
        tostring(still),tostring(s.sheet),tostring(s.reverse),tostring(s.wisps),tostring(s.edge),tostring(s.particle),s.treatment,tostring(s.assign),tostring(s.ending),tostring(s.light),tostring(s.previewEvents),s.unit,
        regions.geometry.height,tostring(s.accent),tostring(s.a),tostring(s.b),
        tostring(s.stack),tostring(s.refresh),tostring(s.window),
        tostring(s.expire),tostring(s.shed),tostring(s.dust),tostring(s.eventGain),tostring(s.dissolve)},":")
    if fx.key ~= key then
        if regions.preview then R.AuraweaveEffects.Stop(regions) end
        fx.key, fx.played, fx.window = key, nil, nil
    end
    fx.style = s
    if fx.loop then fx.loop:Hide() end
    if regions.preview and not fx.hooked then
        fx.hooked=true
        regions.parent:HookScript("OnHide",function()
            if regions.usesPainted then R.AuraweaveEffects.Stop(regions) end
        end)
        regions.parent:HookScript("OnShow",function()
            if regions.usesPainted then R.AuraweaveEffects.Play(regions) end
        end)
    end
    BindSheet(fx,regions,style,path,s,paint)
    -- A tint swap can miss its sheet without changing any motion parameters.
    -- Retire the old preview before the shared clock samples the new style.
    if regions.preview and not s.previewSheet then P.Stop(fx) end
    -- A static or reduced-motion bar uses a full-width still under the
    -- same moving mask as the sheet. Keep the StatusBar as the fallback.
    if fx.still then fx.still:Hide() end
    if not s.loop and not s.previewSheet and paint.fillAlpha>0 then
        local body=Sprite(fx,"still",0,"BLEND")
        body:ClearAllPoints()
        body:SetAllPoints(regions.bar)
        if body:SetTexture(paint.fill)~=false then
            body:SetTexCoord(s.reverse and 1 or 0,s.reverse and 0 or 1,0,1)
            body:SetVertexColor(paint.r,paint.g,paint.b)
            body:SetAlpha(paint.fillAlpha)
            body:Show()
            regions.bar:SetStatusBarColor(paint.r,paint.g,paint.b,0)
        end
    end
end

function P.Inspect(regions,seconds,age,refresh,drain)
    local fx=regions.painted
    if not fx or regions.paintFailed or not fx.style.comparison then return end
    local s=fx.style
    if s.previewSheet then
        local cell=math.floor((seconds*s.rate%1)*s.previewSheet.frames)
        if cell~=fx.cell then Sample(fx,cell) end
    end
    R.AuraweaveEdges.Inspect(fx,regions,seconds,age,refresh,drain)
end

function P.Animations(fx, out)
    if fx.style.comparison then return out end
    local s, track = fx.style, R.Experience.Motion.NativeTrack
    local r, pace, strength = s.recipe, s.pace, s.strength
    local function Add(group) out.shown[#out.shown+1] = group end
    local dx = (s.reverse and -1 or 1)*strength
    local dy = s.unit*strength
    if s.loop then Add(s.loop) end
    if s.wisps then
        Add(track(fx.groups,"detail",fx.detail,{loop="BOUNCE",duration=r.beat*pace,
            dx=r.drift[1]*dx,dy=r.drift[2]*dy,
            from=s.gain*(.23-.09*strength),to=s.gain*(.23+.09*strength)}))
    end
    return R.AuraweaveEdges.Animations(fx,out)
end

-- Preview an actual window transition. Live buttons delegate both edges to
-- the client; leaving a refresh window is not proof of a new cast.
function P.Window(fx, ending)
    local active = ending and fx.style.ending or false
    if fx.warm then fx.warm:SetShown(active) end
    local groups = fx.played
    if not groups then return end
    if active and groups.leave then groups.leave[1]:Stop() end
    if active and groups.active then
        if not fx.window then
            for _,group in ipairs(groups.active) do group:Play() end
        end
        if fx.ambientPaused then R.Experience.Motion.PauseGroups(groups.active,true) end
    elseif not active then
        if groups.active then
            for _,group in ipairs(groups.active) do group:Stop() end
        end
        if fx.window and groups.leave then groups.leave[1]:Play() end
    end
    fx.window = active
end

-- Explicit events for unrestricted renderers. Adopted buttons only receive
-- groups through BindNative, never through a timer or an aura data hook.
function P.Cue(regions,key)
    if not regions.preview then return end
    local fx=regions.painted
    local list=fx and fx.played and fx.played[key]
    if list then
        if key=="stack" and list[1]:IsPlaying() then return end
        for _,group in ipairs(list) do group:Stop(); group:Play() end
    end
end

function P.Pause(regions,ambient,events)
    if not regions.preview then return end
    local fx=regions.painted
    if not fx or not fx.played then return end
    if fx.ambientPaused~=ambient then
        fx.ambientPaused=ambient
        if ambient then P.Stop(fx) elseif regions.parent:IsVisible() then P.Start(fx) end
    end
    for key,list in pairs(fx.played) do
        local continuous=key=="shown" or key=="active"
        R.Experience.Motion.PauseGroups(list,(continuous and ambient) or (not continuous and events))
    end
end
