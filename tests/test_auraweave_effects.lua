-- Known synthetic fill geometry only. Native mode receives precomposed artwork;
-- this test never pretends to exercise native clipping or aura visibility.
local checks,created,writes=0,0,0
local function Check(ok,why) checks=checks+1; assert(ok,why) end
local function Texture()
    created=created+1
    local t={}
    function t:SetTexture(value) writes=writes+1; self.path=value end
    function t:SetBlendMode(value) writes=writes+1; self.blend=value end
    function t:Show() writes=writes+1; self.shown=true end
    function t:Hide() writes=writes+1; self.shown=false end
    function t:SetAlpha(value) writes=writes+1; self.alpha=value end
    function t:SetVertexColor(r,g,b,a) writes=writes+1; self.r,self.g,self.b,self.a=r,g,b,a end
    function t:SetSize(w,h) writes=writes+1; self.w,self.h=w,h end
    function t:SetPoint(_,_,_,x,y) writes=writes+1; self.x,self.y=x,y end
    function t:ClearAllPoints() writes=writes+1 end
    function t:SetTexCoord(l,r,top,bottom) writes=writes+1; self.l,self.right,self.top,self.bottom=l,r,top,bottom end
    return setmetatable(t,{__index=function(_,key) error("unexpected effect API/readback: "..key) end})
end
local env=setmetatable({TwichUI={PATH=[[Interface\AddOns\!!!TwichUI\]]}},{__index=_G}); env._G=env
local chunk=assert(loadfile(ROOT.."auraweave/Effects.lua")); setfenv(chunk,env); chunk()
local E=env.TwichUI.AuraweaveEffects
local style={motion="enhanced",motionIntensity=100,palette="custom",fillColor="80402010",fillOpacity=50,
    brightness=100,edgeGlow=true,wisps=true,motes=true,fxTheme="nature"}
local native={preview=false,bar=setmetatable({},{__index=function() error("native region was touched") end})}
Check(E.Create(native,240,style,"harmful")==nil,"native mode creates no overlay layers")
E.Apply(native,240,style,"harmful"); E.Update(native,{fraction=.5},1); E.Stop(native)
Check(created==0 and writes==0,"native effect helpers never inspect or mutate native frames")
native.context,native.preview="native",true
E.Create(native,240,style,"harmful"); E.Apply(native,240,style,"harmful"); E.Update(native,{fraction=.5},1); E.Stop(native)
Check(created==0 and writes==0,"explicit native context overrides a stale preview flag")
for _,theme in ipairs({"shadow","holy","fire","nature","frost","arcane","physical"}) do
    for bits=0,7 do
        style.fxTheme=theme; style.edgeGlow=bits%2==1; style.wisps=math.floor(bits/2)%2==1; style.motes=bits>=4
        local path=E.NativeTexture(style,"harmful","living")
        local shipped=math.floor(bits/2)%2==1 and theme or "shadow"
        Check(path:find("derived\\"..shipped.."_"..bits..".tga",1,true),"configured static component material")
    end
end
Check(E.NativeTexture(style,"helpful","Registered Media")==nil,"external LSM fill remains selected")
style.edgeGlow,style.wisps,style.motes=true,true,true
local bar={CreateTexture=function() return Texture() end}
local regions={preview=true,bar=bar,geometry={barWidth=220,height=18}}
E.Create(regions,240,style,"harmful")
Check(created==3 and #regions.fx.layers==3,"three bounded preview-only decorative regions")
local sample={fraction=1,remaining=12,slot=1,cue="active",cueAge=10,expired=false}
for _,direction in ipairs({"normal","reverse"}) do
    style.fillDirection=direction; E.Apply(regions,240,style,"harmful")
    for _,fraction in ipairs({.001,.2,.8,1}) do
        sample.fraction=fraction
        for _,cue in ipairs({"active","apply","refresh","stacks","expire"}) do
            sample.cue=cue; sample.cueAge=.2; sample.remaining=cue=="expire" and 2 or 12
            E.Update(regions,sample,2.4)
            local left=direction=="reverse" and 220*(1-fraction) or 0
            local right=direction=="reverse" and 220 or 220*fraction
            for _,t in ipairs(regions.fx.layers) do
                if t.shown then
                    Check(t.x>=left-1e-6 and t.x+t.w<=right+1e-6,"preview art contained in known active fill")
                    Check(t.y==0 and t.h==18,"FX does not occupy extra row space")
                    Check(t.l>=0 and t.right<=1 and t.top>=0 and t.bottom<=1,"bounded atlas UV crop without wrapping")
                    Check(t.alpha>=0 and t.alpha<=.48,"restrained FX alpha")
                end
            end
        end
    end
end
sample.fraction=0; E.Update(regions,sample,3)
for _,t in ipairs(regions.fx.layers) do Check(not t.shown,"zero fill leaves no residual effect") end
sample.fraction=.7; sample.expired=true; E.Update(regions,sample,4)
for _,t in ipairs(regions.fx.layers) do Check(not t.shown,"expired synthetic sample leaves no residual effect") end
for _,mode in ipairs({"static","subtle","enhanced"}) do
    style.motion=mode; style.reducedMotion=mode~="static"
    E.Apply(regions,240,style,"harmful")
    local before=writes
    sample.expired=false; E.Update(regions,sample,5)
    Check(writes==before,"static/reduced effect update performs zero decorative writes")
end
for _=1,20 do E.Apply(regions,240,style,"helpful"); E.Stop(regions) end
Check(created==3,"effect reconfiguration and stop reuse exactly three layers")
print("PASSED Auraweave supplied effects: "..checks.." checks (synthetic geometry only)")
