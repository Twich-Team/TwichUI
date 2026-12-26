-- Only plain, made-up durations enter this controller. All drawing goes
-- through AuraweaveAppearance and TimeflowView, as in the HUD.
local R=TwichUI
if not R.Experience then return end
local M, A, E, P=R.Experience.Motion, R.AuraweaveAppearance, R.AuraweaveEffects, R.AuraweavePainted
local F=R.TimeflowFeedback
local Demo={}
Demo.__index=Demo
R.TestLab.LivingSimulation=Demo

local lengths={12,15,9,17,19,14,11,16}
local cooldowns={{3,12},{8,20},{16,30}}
local cycle=22
-- One ordered cursor keeps pause, time scaling and one-shot events separate.
local script={
    {1.5,"stack",3},{2.3,"stack",7},{3.2,"stack",3},{4.6,"refresh",1},
    {5.5,"stack",5},{6.4,"refresh",3},{7.2,"start",1,6},{8.5,"stack",2},
    {9.6,"start",2,3.6},{10.3,"apply",3},{12,"stack",4},{13.7,"apply",7,5},
    {15.5,"stack",7},{17.3,"apply",1,3},
}
function Demo.New(page,rows,rails,samples,pose)
    local d=setmetatable({page=page,rows=rows,rails=rails,pose=pose,samples=samples,auras={},entries={},
        auraIDs={1,2,3,4,5,6,7,8},audio=false,level=R.TimeflowConfig.Get("soundLevel"),live=false,playing=false,loop=true,ambient=true,frozen=false,rate=1,selection=0,spell=1,
        target=1,elapsed=0,cursor=1,tail=0,important={false,true,false}},Demo)
    for i=1,8 do d.auras[i]={} end
    for i,spec in ipairs(cooldowns) do d.entries[i]=rails[1].sample:Entry(i,spec) end
    return d
end

function Demo:SetDensity(dense)
    for n=9,16 do
        local id=n+2 -- slots 9 and 10 are the material comparisons
        if dense then
            self.auraIDs[n]=id
            self.auras[id]=self.auras[id] or {}
        else
            self.auraIDs[n]=nil
            local row=self.rows[id]
            if row then row.host:Hide(); row.label:Hide() end
        end
    end
    local cdCount=dense and 24 or 3
    for i=#self.entries,cdCount+1,-1 do self.entries[i]=nil end
    for i=#self.entries+1,cdCount do
        self.entries[i]=self.rails[1].sample:Entry(i,{4+(i%7)*.7,12+(i%13)})
    end
    self:Reset()
end

local function AuraDuration(i)
    return lengths[(i-1)%#lengths+1]
end
local function CooldownSeconds(i)
    return cooldowns[i] and cooldowns[i][1] or 4+(i%7)*.7
end

function Demo:Paint(i,force)
    local row, a=self.rows[i], self.auras[i]
    local q=row.regions
    if not q then return end
    if a.left<=0 and not a.fade then
        if row.host:IsShown() then row.host:Hide() end
        return
    end
    if not row.host:IsShown() then row.host:Show(); force=true end
    if force or a.fade then row.host:SetAlpha(a.fade and math.min(1,a.fade/.27) or 1) end
    -- A residual texture is presentation only. Never leave 0.0s, an icon,
    -- a name or an empty track attached to an expired sample.
    if force or a.residual~=(a.fade~=nil) then
        a.residual=a.fade~=nil
        q.top:SetShown(not a.residual)
        q.track:SetShown(not a.residual)
        q.icon:SetShown(not a.residual)
        for _,edge in ipairs(q.iconEdges) do edge:SetAlpha(a.residual and 0 or 1) end
        if q.painted and q.painted.style.living then
            q.painted.living.frame:SetAlpha(a.residual and 0 or 1)
        end
    end
    local fraction=a.left/a.duration
    if force or a.fraction~=fraction then
        A.SetPreviewValue(q,fraction)
        a.fraction=fraction
    end
    local tenth=math.ceil(a.left*10-1e-7)
    if force or tenth~=a.tenth then
        q.time:SetText(("%.1fs"):format(tenth/10))
        a.tenth=tenth
    end
    if force or a.count~=a.drawn then
        q.stacks:SetText(a.count>1 and tostring(a.count) or "")
        a.drawn=a.count
    end
    local window=a.left>0 and fraction<=.23
    if force or window~=a.window then
        if a.left<=0 and q.painted then q.painted.window=nil end
        E.Ending(q,window)
        a.window=window
    end
end

function Demo:Aura(kind,i,duration)
    local a,q=self.auras[i],self.rows[i].regions
    if kind=="expire" then
        if a.left<=0 then return end
        local style=q.painted and q.painted.style
        a.left=0
        if style and style.living then
            a.fade=style.expire and .38 or nil
        else
            a.fade=style and style.ending and (style.recipe.release.life*style.pace+.06) or nil
        end
        self:Paint(i,true)
        if a.fade then P.Cue(q,"expire") end
        self.tail=math.max(self.tail,a.fade or 0)
        return
    end
    if kind=="apply" or a.left<=0 then
        a.duration=duration or AuraDuration(i)
        a.left,a.count,a.fade=a.duration,1,nil
        self.rows[i].host:Show()
        E.Stop(q)
        if q.painted then q.painted.window=nil end
        E.Play(q)
        if kind=="apply" then E.Flash(q) end
    end
    if kind=="stack" then
        a.count=math.min(99,a.count+1)
        P.Cue(q,"stack")
    elseif kind=="refresh" then
        a.left=a.duration
        if q.painted then q.painted.window=nil end
        P.Cue(q,"leave")
    end
    self:Paint(i,true)
end

function Demo:LoadAuras()
    for _,i in ipairs(self.auraIDs) do
        local a=self.auras[i]
        local q=self.rows[i].regions
        if q then
            E.Stop(q)
            if q.painted then q.painted.window=nil end
        end
        local sample=self.samples[i]
        local left=self.pose.low and 1 or tonumber(sample[5]:sub(1,-2))
        local fraction=self.pose.low and .07 or sample[4]
        if self.target==2 then
            left=left*.73
            fraction=fraction*.76
        end
        a.count,a.fade=1,nil
        a.duration=self.live and AuraDuration(i) or left/fraction
        a.left=self.live and a.duration*(self.pose.low and .07 or (self.target==2 and .68 or 1)) or left
        if q then
            self.rows[i].host:Show()
            E.Play(q)
            self:Paint(i,true)
            -- A target or timeline reset is a snapshot, never eight new casts.
        end
    end
end

function Demo:Ride(i,seconds)
    local e=self.entries[i]
    e.preview,e.state=seconds or CooldownSeconds(i),"riding"
    e.ready=self.important[i] and "important" or "pulse"
    if self.pose.cooldowns==true then
        for _,rail in ipairs(self.rails) do rail.view:Ride(e) end
    end
end
function Demo:Complete(i)
    self.previewReady=false
    local e=self.entries[i]
    e.preview,e.state=0,"idle"
    for n,rail in ipairs(self.rails) do
        rail.view:Idle(e)
        if n==1 then F.Complete(rail.view,e,self) else rail.view:Complete(e) end
    end
    self.tail=math.max(self.tail,1.3)
end

function Demo:Populate(rail)
    local view=rail.view
    if self.pose.cooldowns==true then
        for _,e in ipairs(self.entries) do if e.state=="riding" then view:Ride(e) end end
        view:Arrange(true)
    end
end

function Demo:Reset()
    F.Cancel(self.rails[1].view)
    self.elapsed,self.cursor,self.tail,self.target,self.finished=0,1,0,1,false
    for _,rail in ipairs(self.rails) do
        if rail.view.g then rail.view:Clear() end
        rail.width=nil
    end
    for i,e in ipairs(self.entries) do
        e.state,e.preview="riding",CooldownSeconds(i)
        e.ready=self.important[i] and "important" or "pulse"
    end
    self:LoadAuras()
    self.playing=self.live
end

function Demo:Advance(dt)
    for _,i in ipairs(self.auraIDs) do
        local a=self.auras[i]
        if a.left>0 then
            if a.left<=dt+1e-7 then self:Aura("expire",i)
            else a.left=a.left-dt; self:Paint(i) end
        end
    end
    for i,e in ipairs(self.entries) do
        if e.state=="riding" then
            e.preview=e.preview-dt
            if e.preview<1e-7 then
                if self.pose.cooldowns==true then self:Complete(i) else e.state,e.preview="idle",0 end
            elseif self.pose.cooldowns==true then
                for _,rail in ipairs(self.rails) do
                    local v=rail.view
                    if v.slots[e.key] then v:Place(v.slots[e.key]) end
                end
            end
        end
    end
end

function Demo:Tick(dt)
    if self.frozen or not self.page:IsVisible() then return false end
    if self.live and self.playing then
        local remaining=dt*self.rate
        while remaining>1e-8 do
            local step=script[self.cursor]
            local boundary=step and step[1] or cycle
            local delta=math.min(remaining,math.max(0,boundary-self.elapsed))
            if delta>0 then self:Advance(delta) end
            self.elapsed=self.elapsed+delta
            remaining=remaining-delta
            if self.elapsed>=boundary-1e-7 then
                if step then
                    self.cursor=self.cursor+1
                    if step[2]=="start" then self:Ride(step[3],step[4])
                    else self:Aura(step[2],step[3],step[4]) end
                elseif self.loop then
                    self:Reset()
                    self.redraw()
                else
                    self.playing,self.finished=false,true
                    self.status()
                    break
                end
            end
        end
        self.status()
    end
    for _,i in ipairs(self.auraIDs) do
        local a=self.auras[i]
        if a.fade then
            a.fade=a.fade-dt
            if a.fade<=0 then a.fade=nil end
            self:Paint(i)
        end
    end
    self.tail=math.max(0,self.tail-dt)
    for _,rail in ipairs(self.rails) do rail.view:Update(dt) end
    return self.playing or self.tail>0
end

local function Step(page,dt) return page.livingDemo:Tick(dt) end
function Demo:Sync()
    local ambient=self.frozen or not self.ambient
    local held=self.frozen or (self.live and not self.playing and not self.finished)
    for _,row in ipairs(self.rows) do
        if row.regions and row.regions.usesPainted then P.Pause(row.regions,ambient,held) end
    end
    local view=self.rails[1].view
    local f=view.frame
    for _,rail in ipairs(self.rails) do M.Pause(rail.view,"timeflow-exit",held) end
    M.Pause(view,"timeflow-intake",held)
    M.Pause(f,"chronomancy-presence",self.frozen)
    if self.frozen or not self.audio then F.Cancel(view) end
    M.Pause(f,"chronomancy-flow",ambient)
    if not M.Running(f,"chronomancy-ready") then self.previewReady=false end
    M.Pause(f,"chronomancy-ready",self.frozen or (held and not self.previewReady))
    if self.page:IsVisible() and not held and (self.playing or self.tail>0) then
        M.Clock(self.page,"living-simulation",Step)
    else
        M.Cancel(self.page,"living-simulation")
    end
    self.status()
end

function Demo:Action(kind)
    if self.frozen and kind~="freeze" then return end
    if (kind=="start" or kind=="approach" or kind=="complete" or kind=="multiple") and self.pose.cooldowns~=true then
        self.showCooldowns()
    end
    if kind=="freeze" then self.frozen=not self.frozen
    elseif kind=="ambient" then self.ambient=not self.ambient
    elseif kind=="loop" then self.loop=not self.loop
    elseif kind=="play" then
        if not self.live or self.finished then self.live=true; self:Reset(); self.redraw()
        else self.playing=not self.playing; if not self.playing then F.Stop(self.rails[1].view) end end
    elseif kind=="reset" then self:Reset(); self.redraw()
    elseif kind=="target" then self.target=3-self.target; self:LoadAuras()
    elseif kind=="approach" then
        self:Ride(self.spell,R.TimeflowConfig.Get("warningLead"))
        F.Approach(self.rails[1].view,self.entries[self.spell],self)
    elseif kind=="start" then self:Ride(self.spell)
    elseif kind=="complete" then self:Complete(self.spell)
    elseif kind=="multiple" then
        for i=1,#self.entries do self:Complete(i) end
    else
        for _,i in ipairs(self.auraIDs) do
            if self.selection==0 or self.selection==i then self:Aura(kind,i) end
        end
    end
    self:Sync()
end
