-- The layered ink over a bar. Recording stand-ins only: no native clipping, mask or animation playback is proved.
local checks=0
local function Check(ok,why) checks=checks+1; assert(ok,why) end
local nodes,groups={},{}
local allowed={SetPoint=true,SetAllPoints=true,ClearAllPoints=true,SetSize=true,SetTexture=true,SetVertexColor=true,
    SetAlpha=true,SetBlendMode=true,SetTexCoord=true,AddMaskTexture=true,SetFrameLevel=true,EnableMouse=true,
    SetStatusBarColor=true}
local function Node(kind,parent)
    local n={kind=kind,parent=parent,shown=true}
    nodes[#nodes+1]=n
    return setmetatable(n,{__index=function(_,method)
        if method=="SetShown" then return function(self,v) self.shown=v and true or false end
        elseif method=="GetFrameLevel" then return function() return 1 end
        elseif method=="CreateTexture" then return function(self) return Node("Texture",self) end
        elseif method=="CreateMaskTexture" then return function(self) return Node("Mask",self) end
        elseif method=="GetStatusBarTexture" then return function(self) local f=rawget(self,"fillTexture") or Node("Fill",self); rawset(self,"fillTexture",f); return f end
        elseif method=="CreateAnimationGroup" then return function()
            local g={plays=0}; groups[#groups+1]=g
            function g:SetLooping(v) self.looping=v end
            function g:SetToFinalAlpha() end
            function g:Play() self.plays=self.plays+1; self.playing=true end
            function g:Stop() self.playing=false end
            function g:IsPlaying() return self.playing==true end
            function g:CreateAnimation()
                return setmetatable({},{__index=function() return function() end end})
            end
            return g
        end
        elseif allowed[method] then return function() end
        elseif type(method)=="string" and not method:match("^[A-Z]") then return nil end
        error("unexpected effect API/readback: "..tostring(method))
    end})
end
local env=setmetatable({TwichUI={PATH=[[Interface\AddOns\!!!TwichUI\]]},CreateFrame=function(_,_,parent) return Node("Frame",parent) end},
    {__index=_G}); env._G=env
for _,name in ipairs({"Config","Media","Effects"}) do
    local chunk=assert(loadfile(ROOT.."auraweave/"..name..".lua")); setfenv(chunk,env); chunk()
end
local C,E=env.TwichUI.AuraweaveConfig,env.TwichUI.AuraweaveEffects
local function Regions(context)
    return {context=context,preview=context~="native",bar=Node("StatusBar"),geometry={barWidth=220,height=18}}
end
for _,context in ipairs({"native","preview"}) do
    local r=Regions(context)
    env.TwichUI.Fault=function(_,e) error(e) end
    local fx=E.Apply(r,240,C.Snapshot("helpful"),"helpful")
    Check(fx and r.fx==fx,"layers built for "..context)
    local built=#nodes
    for _=1,20 do E.Apply(r,240,C.Snapshot("harmful"),"harmful") end
    Check(#nodes==built,"restyling reuses every layer "..context)
    Check(fx.finish.shown,"finishing flare on by default "..context)
end
for _,choice in ipairs({{motion="static"},{reducedMotion=true},{motionIntensity=0},{endFlash=false}}) do
    local style=C.Snapshot("harmful")
    for key,value in pairs(choice) do style[key]=value end
    local r=Regions("preview")
    E.Apply(r,240,style,"harmful")
    Check(not r.fx.finish.shown,"no finishing flare with motion off or the setting off")
    if choice.endFlash==nil then
        local anim=E.Animations(r)
        Check(#anim.shown==0 and #anim.assigned==0,"a still bar makes no animations")
    end
end
-- The preview helpers never start or stop anything on a live bar.
local native=Regions("native")
E.Apply(native,240,C.Snapshot("helpful"),"helpful")
local before=#groups
E.Play(native); E.Flash(native); E.Ending(native,true); E.Stop(native)
Check(#groups==before,"preview playback leaves native bars alone")
local preview=Regions("preview")
E.Apply(preview,240,C.Snapshot("helpful"),"helpful")
E.Play(preview)
local made=#groups
Check(made>before and preview.fx.played.shown[1].plays==1,"the preview plays its own groups")
E.Play(preview); E.Stop(preview)
Check(#groups==made,"playing again allocates nothing")
local file=assert(io.open(ROOT.."auraweave/Effects.lua")); local source=file:read("*a"); file:close()
for _,pattern in ipairs({"C_UnitAuras",":GetAura",":GetValue",":GetText",":GetWidth",":GetHeight",":GetAlpha",
    "OnUpdate","COMBAT_LOG","hooksecurefunc","NewTicker"}) do
    Check(not source:find(pattern),"no aura readback or polling in effects: "..pattern)
end
print("PASSED Auraweave effects: "..checks.." checks (recording stand-ins only)")
