-- Development review uses the actual gameplay renderers and only synthetic state.
local R = TwichUI
local TL, C = R.TestLab, R.DesignComponents
local A, E = R.AuraweaveAppearance, R.AuraweaveEffects
local Media = R.AuraweaveMedia
local Gallery = {}
TL.LivingInterface = Gallery

local MATERIALS = {
    { "Holy · current ink", "holy", "Spell_Holy_PowerWordShield", "helpful" },
    { "Holy · Living", "livingholy", "Spell_Holy_PowerWordShield", "helpful" },
    { "Blood · Living", "livingblood", "Ability_Rogue_Rupture", "harmful" },
    { "Poison · Living", "livingpoison", "Ability_Poisons", "harmful" },
}

function Gallery.Build(ctx, page)
    local width, height, reverse, tinted, reduced = 240, 18, false, false, false
    local preset, scenario, rail = "refined", "simultaneous", "precision"
    local elapsed, playing = 0, true
    local rows, samples = {}, {}
    local function Place(frame, x, y)
        frame:SetPoint("TOPLEFT",page,"TOPLEFT",x,-y)
        return frame
    end
    local function Text(label, role, y)
        return Place(C.Text(ctx,page,role,label),0,y)
    end
    local function Choice(options, value, x, y, wide, change)
        return Place(C.Dropdown(ctx,page,wide,options,value,change),x,y)
    end
    local function Button(label, x, y, wide, click)
        return Place(C.Button(ctx,page,label,wide,"secondary",click),x,y)
    end
    local function Opt(label, value) return {label=label,value=value} end
    local function AuraAt(t, flash)
        for i, row in ipairs(rows) do
            local age = (t + (i-1)*.65) % 11
            local remaining = age < 3.5 and 7.5-age or 9.8-age
            local reset = row.age and (age < row.age or (age >= 3.5 and row.age < 3.5))
            local wasVisible = row.host:IsShown()
            local shown = age < (i == 4 and 8 or 9.8)
            local regions = row.regions
            row.host:SetShown(shown)
            A.SetPreviewValue(regions,math.max(0,remaining)/9)
            regions.time:SetText(("%.1fs"):format(math.max(0,remaining)))
            local stacks = age < 2 and 1 or age < 3.5 and 3 or 2
            regions.stacks:SetText(stacks > 1 and tostring(stacks) or "")
            if shown then
                if not wasVisible then E.Play(regions) end
                if flash and (reset or not wasVisible) then E.Flash(regions) end
                E.Ending(regions,remaining <= 2)
            elseif wasVisible then E.Stop(regions) end
            row.age = age
        end
    end
    local function Replay()
        elapsed = 0
        for i, material in ipairs(MATERIALS) do
            local polarity = material[4]
            local style = Media.CustomStyle(R.AuraweaveConfig.Snapshot(polarity),
                {theme=material[2],color="FF71B9FF",tinted=tinted})
            style.height, style.fillDirection = height, reverse and "reverse" or "normal"
            style.duration, style.stacks, style.name, style.icon = true,true,true,true
            style.motion, style.motionIntensity, style.reducedMotion = "enhanced",60,reduced
            style.opacity, style.fillOpacity, style.forgePreset = 100,100,preset
            style.edgeGlow, style.wisps, style.motes, style.endFlash = true,true,true,true
            local row = rows[i]
            if not row then
                local host = Place(C.Frame(ctx,"Frame",page),0,142+(i-1)*38)
                row = { host=host, regions=A.Create(host,width,style,polarity,"preview") }
                rows[i] = row
            end
            row.age = nil
            row.host:Show()
            A.RestylePreview(row.regions,width,style,polarity)
            row.regions.name:SetText(material[1])
            row.regions.icon:SetTexture("Interface\\Icons\\" .. material[3])
            row.regions.bar:SetMinMaxValues(0,1)
            E.Play(row.regions)
        end
        AuraAt(0, false)
        for i, slot in ipairs(samples) do
            local style = R.Timeflow.Style({
                theme=i==1 and "neutral" or "chronomancy", nowColor=tinted and "FF8FD3FF" or "theme",
                preset=rail, reducedMotion=reduced, forgePreset=preset, horizon=scenario=="shortlong" and 300 or 30,
                scale=scenario=="shortlong" and "linear" or "adaptive", railOpacity=100,
                width=500, background=0, intensity=85, flashes=true, particles=true, dock=true,
                laneCore=true, laneUtility=true, laneDefensive=true,
            })
            slot.view:SetStyle(style)
            slot.sample:Load(scenario)
        end
    end

    Text("Living Interface", "sectionTitle", 0)
    Text("Simulation · gameplay renderers with sample auras and cooldowns", "supporting", 33)
    Button("Replay",0,59,86,function() playing=true; Replay() end)
    Button("Reverse fill",94,59,110,function() reverse=not reverse; Replay() end)
    local tintChoice = Choice({Opt("Material color",false),Opt("Frost tint",true)},false,212,59,146,function(v) tinted=v; Replay() end)
    local presetChoice = Choice({Opt("Quiet", "competitive"),Opt("Living", "refined"),Opt("Enchanting", "cinematic")},
        preset,366,59,122,function(v) preset=v; Replay() end)
    local motionChoice = Choice({Opt("Motion on",false),Opt("Reduced motion",true)},false,496,59,145,function(v) reduced=v; Replay() end)
    Text("Auraweave", "sectionTitle", 103)
    local widthChoice = Choice({Opt("120 px",120),Opt("240 px",240),Opt("420 px",420)},width,212,98,103,function(v) width=v; Replay() end)
    local heightChoice = Choice({Opt("14 px",14),Opt("18 px",18),Opt("24 px",24),Opt("32 px",32)},height,323,98,103,function(v) height=v; Replay() end)

    Text("Timeflow", "sectionTitle", 298)
    local scenarioChoice = Choice({Opt("Simultaneous ready","simultaneous"),Opt("Staggered ready","several"),Opt("Short and long","shortlong"),
        Opt("Ready dock","dock"),Opt("Waiting to start","held")},scenario,155,295,185,function(v) scenario=v; Replay() end)
    local railChoice = Choice({Opt("One lane","precision"),Opt("Three lanes","command")},rail,348,295,144,function(v)
        rail=v; Replay(); page:SetHeight(v=="command" and 960 or 650)
    end)
    local pilotLabel = Text("Chronomancy · pilot", "supporting", 500)
    for i, label in ipairs({"Quiet Forged · current", "Chronomancy · pilot"}) do
        local host = Place(C.Frame(ctx,"Frame",page),16,i==1 and 350 or 486)
        if i==1 then Text(label,"supporting",328) end
        local view = R.TimeflowView.New(host)
        view.frame:SetPoint("TOPLEFT",host,"TOPLEFT")
        host:SetSize(500,1)
        samples[i] = { view=view, sample=R.TimeflowSample.New(view), host=host }
    end
    local function Layout()
        local y = rail=="command" and 625 or 461
        pilotLabel:ClearAllPoints()
        Place(pilotLabel,0,y)
        samples[2].host:ClearAllPoints()
        Place(samples[2].host,16,y+25)
    end
    page:HookScript("OnSizeChanged",Layout)
    local function Advance(dt)
        if not playing then return end
        elapsed=elapsed+dt
        AuraAt(elapsed,true)
        for _, slot in ipairs(samples) do slot.sample:Advance(dt) end
    end
    page:SetScript("OnUpdate",function(_,dt) Advance(dt) end)
    page:HookScript("OnHide",function()
        for _, row in ipairs(rows) do E.Stop(row.regions) end
        for _, slot in ipairs(samples) do slot.view:Clear() end
    end)
    page:HookScript("OnShow",Replay)
    Gallery.Replay = Replay
    -- The simulator can seek to a specific frame before taking a review capture.
    Gallery.Seek = function(seconds, pose)
        if pose then
            width, height = pose.width or width, pose.height or height
            tinted, reduced, reverse = pose.tinted == true, pose.reduced == true, pose.reverse == true
            preset, scenario, rail = pose.preset or preset, pose.scenario or scenario, pose.rail or rail
            widthChoice:SetValue(width); heightChoice:SetValue(height)
            tintChoice:SetValue(tinted); motionChoice:SetValue(reduced); presetChoice:SetValue(preset)
            scenarioChoice:SetValue(scenario); railChoice:SetValue(rail)
            page:SetHeight(rail=="command" and 960 or 650)
        end
        Replay()
        playing=true
        local motion = R.Experience.Motion
        for _=1,math.floor(seconds*60+.5) do
            Advance(1/60)
            motion.Advance(1/60)
        end
        for _, slot in ipairs(samples) do
            for _, channel in ipairs({"chronomancy-flow","chronomancy-presence","chronomancy-ready"}) do
                motion.Pause(slot.view.frame,channel,true)
            end
        end
        playing=false
    end
    Replay()
    Layout()
    return 650
end
