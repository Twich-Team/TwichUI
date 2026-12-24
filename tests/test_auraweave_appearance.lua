-- Config/geometry and skin regression only. Not a native frame or combat proof.
local repo = REPO or "../"
local checks, created, fontCalls = 0, {}, 0
local function Check(ok, msg)
    checks=checks+1
    if not ok then error("Auraweave appearance: "..msg,2) end
end
local function Near(a,b) return math.abs(a-b)<0.00001 end
local allowed = {
    SetSize=true, SetAlpha=true, SetPoint=true, SetShown=true, SetTexCoord=true,
    SetTextColor=true, SetShadowColor=true, SetShadowOffset=true, SetJustifyH=true,
    SetJustifyV=true, SetWordWrap=true, SetNonSpaceWrap=true, SetWidth=true, SetHeight=true,
    SetColorTexture=true, SetTexture=true, SetVertexColor=true, SetOrientation=true,
    SetReverseFill=true, SetStatusBarTexture=true, SetParent=true, SetClipsChildren=true, SetStatusBarColor=true, SetFrameLevel=true,
}
local function Frame(kind,parent)
    local f={kind=kind,parent=parent,calls={},points={}}
    created[#created+1]=f
    return setmetatable(f,{__index=function(_,method)
        if method=="CreateTexture" or method=="CreateFontString" then
            return function(self,name,layer,template)
                Check(name==nil,"all regions anonymous")
                local region=Frame(method=="CreateTexture" and "Texture" or "FontString",self)
                region.layer,region.template=layer,template
                return region
            end
        elseif method=="GetFrameLevel" then return function() return 1 end
        elseif method=="ClearAllPoints" then return function(self) self.points={} end
        elseif method=="SetAllPoints" then return function(self,target) self.points={{"ALL",target}} end
        elseif method=="SetFont" then return function(self,face,size,flags)
            self.calls.SetFont={face,size,flags}
            return face~="rejected-font"
        end
        elseif allowed[method] then return function(self,...)
            self.calls[method]={...}
            if method=="SetPoint" then self.points[#self.points+1]={...} end
        end end
        -- Any data/geometry readback, aura timer setup or updater registration fails.
        error("Unexpected API: "..tostring(method))
    end})
end
CreateFrame=function(kind,name,parent)
    Check((kind=="StatusBar" or kind=="Frame") and name==nil,"only the anonymous bar and its text frame constructed")
    return Frame(kind,parent)
end
local locale="enUS"
GetLocale=function() return locale end
GameFontHighlightSmall={GetFont=function() return "locale-game-font",10,"" end}
TwichUI={PATH=[[Interface\AddOns\!!!TwichUI\]],MenuStyle={Fonts={Resolve=function(id,fallback)
    fontCalls=fontCalls+1
    Check((id=="Alegreya Sans Medium" or id=="Other Font") and fallback=="locale-game-font","existing font/media convention")
    return "existing-body-font"
end}}}
TwichUIDB={ui={}}
dofile(ROOT.."auraweave/Config.lua")
dofile(ROOT.."auraweave/Media.lua")
dofile(ROOT.."auraweave/Appearance.lua")
local C,A=TwichUI.AuraweaveConfig,TwichUI.AuraweaveAppearance
local s=C.Snapshot("harmful")
local p=Frame("NativeInitializerParent")
local r=A.Create(p,240,s,"harmful")
Check(next(TwichUIDB.ui)==nil,"building and previewing appearance never persists configuration")
for _,key in ipairs({"bar","icon","name","time","stacks","track"}) do Check(type(r[key])=="table","contract: "..key) end
Check(r.bar.parent==p and r.track.parent==r.bar,"native descendant ownership")
Check(r.top.parent==r.bar and r.name.parent==r.top and r.name.layer=="OVERLAY","text above the native fill and its effects")
Check(r.name.template=="GameFontHighlightSmall","locale-aware game fallback template")
Check(r.bar.calls.SetStatusBarTexture[1]:find("fill\\living_ink.tga",1,true)~=nil,"group default uses shared Living Ink")
Check(r.bar.calls.SetOrientation[1]=="HORIZONTAL" and r.bar.calls.SetReverseFill[1]==false,"ordinary left-to-right fill; engine controls remaining time")
Check(Near(r.bar.calls.SetStatusBarColor[1],177/255),"authored harmful tint at full brightness")
Check(Near(r.track.calls.SetAlpha[1],.35),"track-only opacity")
Check(r.name.calls.SetTextColor[4]==1 and r.name.calls.SetFont[1]=="existing-body-font","readable independent text")
Check(r.edges[1].calls.SetShown[1]==false,"borderless default")
Check(r.geometry.height==18 and r.geometry.zones.icon.w==18,"18px native icon and row")
Check(r.geometry.barX==20 and r.geometry.barWidth==220,"icon inside total width with 2px gap")
local before=#created
local function Geometry(g)
    Check(g.width>=100 and g.height>=14,"bounded outer geometry")
    local z=g.zones
    for _,key in ipairs({"icon","name","time","stacks","fill","track"}) do
        local q=z[key]
        Check(q.x>=0 and q.y>=0 and q.x+q.w<=g.width and q.y+q.h<=g.height,"zone within one-line rectangle: "..key)
    end
    Check(g.fontSize<=g.height-4,"font fits row height")
    if z.name.shown and z.stacks.shown then Check(z.name.x+z.name.w<=z.stacks.x-3,"name/stack separated") end
    if z.name.shown and z.time.shown then Check(z.name.x+z.name.w<=z.time.x-3,"name/time separated") end
    if z.stacks.shown and z.time.shown then Check(z.stacks.x+z.stacks.w<=z.time.x-3,"stack/time separated") end
    if z.icon.shown then Check(z.icon.x+z.icon.w<=z.fill.x-2 or z.fill.x+z.fill.w<=z.icon.x-2,"icon disjoint from ink and text") end
end
-- Boundaries cross product: largest supported text/row and narrow target, both icon
-- sides, and every independent icon/name/time/stack visibility combination.
for _,width in ipairs({100,240,700}) do
    for _,height in ipairs({14,18,32,48}) do
        for _,fontSize in ipairs({6,11,32}) do
            for _,side in ipairs({"left","right"}) do
                for mask=0,15 do
                    local cfg=C.Snapshot()
                    cfg.height,cfg.fontSize,cfg.iconSide=height,fontSize,side
                    cfg.icon=mask%2==1
                    cfg.name=math.floor(mask/2)%2==1
                    cfg.duration=math.floor(mask/4)%2==1
                    cfg.stacks=math.floor(mask/8)%2==1
                    local g=A.Layout(width,cfg)
                    Geometry(g)
                    A.Apply(r,width,cfg,"harmful")
                    for _,key in ipairs({"icon","name","time","stacks"}) do
                        Check(r[key].calls.SetShown[1]==g.zones[key].shown,"hide/re-enable "..key)
                    end
                end
            end
        end
    end
end
Check(#created==before,"preview updates reuse every region; no timers or additional frames")
local noIcon=C.Snapshot(); noIcon.icon=false
Check(A.Layout(240,noIcon).barX==0 and A.Layout(240,noIcon).barWidth==240,"icon-off text reflow")
local full=A.Layout(240,C.Snapshot())
local noTime=C.Snapshot(); noTime.duration=false
local noStacks=C.Snapshot(); noStacks.stacks=false
Check(A.Layout(240,noTime).zones.name.w>full.zones.name.w,"duration-off text reflow")
Check(A.Layout(240,noStacks).zones.name.w>full.zones.name.w,"stacks-off text reflow")
for _,motion in ipairs({"static","subtle","enhanced"}) do
    for _,reduced in ipairs({true,false}) do
        local cfg=C.Snapshot(); cfg.motion,cfg.reducedMotion=motion,reduced
        Check(A.Resolve(cfg,"harmful").motion=="static","truthful static fallback for every motion choice")
    end
end
for _,palette in ipairs(C.CHOICES.palette) do
    local cfg=C.Snapshot(); cfg.palette=palette[1]
    local paint=A.Resolve(cfg,"helpful")
    local file=io.open(repo.."!!!TwichUI/media/auraweave/"..paint.fill:sub(#A.MEDIA+1):gsub("\\","/"),"rb")
    Check(file~=nil,"every configured static fill exists"); if file then file:close() end
end
for _,track in ipairs(C.CHOICES.track) do
    local cfg=C.Snapshot(); cfg.track=track[1]
    Check(A.Resolve(cfg).track:find(track[1]..".tga",1,true)~=nil,"track selection")
end
local useful=A.Resolve(s,"helpful")
Check(Near(useful.r,60/255) and Near(useful.g,219/255),"fixed helpful palette")
s.preset="minimal"
Check(A.Resolve(s).fill:find("minimal.tga",1,true)~=nil,"minimal precomposed fill")
C.ApplyPreset("bronze"); s=C.Snapshot(); A.Apply(r,240,s,"helpful")
Check(r.edges[1].calls.SetShown[1] and r.edges[1].calls.SetHeight[1]==1,"optional one pixel bronze")
s.border=false; A.Apply(r,240,s,"helpful")
Check(not r.edges[1].calls.SetShown[1],"explicit border toggle can disable Fine Bronze edge")
s.palette="holy"
Check(A.Resolve(s).fill:find("holy_ink.tga",1,true)~=nil,"explicit palette selects its static variant")
s.palette="neutral"
Check(A.Resolve(s).fill:find("living_ink.tga",1,true)~=nil,"neutral shared fill")
-- Per-region inheritance, ARGB conversion and media resolution exercise the
-- real shared binder while the stand-ins reject all aura/value/layout getters.
local M=TwichUI.AuraweaveMedia
local refined=C.Snapshot()
refined.palette="custom"; refined.fillColor="80402010"; refined.fillOpacity=50; refined.brightness=100
refined.backgroundColor="C0102030"; refined.backgroundOpacity=0
refined.fillDirection="reverse"; refined.fontColor="FF112233"; refined.fontAlign="center"
refined.durationStyle=true; refined.durationFontColor="80446688"; refined.durationFontSize=32
refined.durationFontOutline="thick"; refined.durationFontShadow=false; refined.durationFontAlign="left"
refined.stacksStyle=true; refined.stacksFontColor="FF778899"; refined.stacksFontSize=6
refined.nameStyle=false; refined.nameFontColor="FFFF0000"
A.Apply(r,100,refined,"harmful")
Check(Near(r.bar.calls.SetStatusBarColor[1],64/255),"custom fill ARGB red")
Check(Near(r.bar.calls.SetStatusBarColor[4],128/255*.5),"custom fill ARGB alpha composes with independent fill opacity")
Check(r.bar.calls.SetReverseFill[1],"supported reverse fill direction reaches native initializer")
Check(r.track.calls.SetAlpha[1]==0 and Near(r.track.calls.SetVertexColor[4],192/255),"independent track alpha and ARGB")
Check(Near(r.name.calls.SetTextColor[1],17/255),"disabled region style inherits shared color")
Check(Near(r.time.calls.SetTextColor[1],68/255) and Near(r.time.calls.SetTextColor[4],128/255),"independent duration ARGB")
Check(r.time.calls.SetFont[3]=="THICKOUTLINE" and r.time.calls.SetJustifyH[1]=="LEFT","independent outline/alignment")
Check(r.name.calls.SetJustifyH[1]=="CENTER" and r.stacks.calls.SetJustifyH[1]=="RIGHT","shared name alignment and independent stack default")
Check(r.time.calls.SetShadowColor[4]==0 and r.time.calls.SetShadowOffset[1]==0,"independent shadow disabled")
Check(r.time.calls.SetFont[2]<=refined.height-4 and r.stacks.calls.SetFont[2]==6,"independent faces fit fixed row")
for _,side in ipairs({"left","right"}) do
    for _,size in ipairs({0,8,48}) do
        refined.iconSize,refined.iconGap,refined.iconSide,refined.iconInset=size,16,side,20
        A.Apply(r,100,refined,"helpful")
        local g=r.geometry
        for _,key in ipairs({"icon","name","time","stacks","fill","track","border"}) do
            local z=g.zones[key]
            Check(z.x>=0 and z.y>=0 and z.x+z.w<=g.width and z.y+z.h<=g.height,"new geometry stays within row "..key)
        end
        Check(g.zones.name.x+g.zones.name.w<=g.zones.stacks.x-3,"large requested icon cannot consume text slots")
        Check(Near(r.icon.calls.SetTexCoord[1],.2) and Near(r.icon.calls.SetTexCoord[2],.8),"configured crop is bounded")
    end
end
local originalFonts=TwichUI.MenuStyle.Fonts
TwichUI.MenuStyle.StatusBars={Resolve=function(name)
    if name=="Registered Ink" then return "Interface\\Registered\\Ink","ok" end
end}
local external,externalState=M.Fill("Registered Ink",refined,"helpful")
Check(external=="Interface\\Registered\\Ink" and externalState=="ok","registered statusbar selection uses existing adapter")
local missing,missingState=M.Fill("Missing Ink",refined,"helpful")
Check(type(missing)=="string" and missingState=="missing","missing media safely falls back")
Check(M.FillChoices("Missing Ink")[#M.FillChoices("Missing Ink")][1]=="Missing Ink","missing fill remains selectable and visible")
Check(M.FontChoices("Missing Font")[#M.FontChoices("Missing Font")][1]=="Missing Font","missing font selection retained")
Check(next(TwichUIDB.ui)=="auraweave","media lookups persist no new settings")
local oldFrameCount=#created
for _=1,30 do A.Apply(r,100,refined,"helpful") end
Check(#created==oldFrameCount,"all refinement edits reuse existing native/preview regions")
TwichUI.MenuStyle.Fonts=originalFonts
for _,loc in ipairs({"koKR","zhCN","zhTW","ruRU"}) do
    locale=loc; local old=fontCalls; A.Apply(r,240,s,"helpful")
    Check(fontCalls==old and r.name.calls.SetFont[1]=="locale-game-font","non-Western locale keeps native font: "..loc)
end
locale="enUS"
TwichUI.MenuStyle.Fonts.Resolve=function() return "rejected-font" end
A.Apply(r,240,s,"helpful")
Check(r.name.calls.SetFont[1]=="locale-game-font","failed selected font reverts to game face")
TwichUI.MenuStyle=nil; A.Apply(r,240,s,"helpful")
Check(r.name.calls.SetFont[1]=="locale-game-font","standalone locale-safe fallback")
C.Set("brightness",80,"harmful")
Check(A.Style("harmful").brightness==80 and A.Style("helpful").brightness==100,"resolved config scopes")
for key,value in pairs(A) do Check(type(value)=="function" or key=="MEDIA","no global native instance references: "..key) end
do -- Text backgrounds follow the words.
    local plated=C.Snapshot("harmful")
    plated.nameStyle,plated.durationStyle,plated.fontPlate=false,false,60
    local parent=Frame("PlateParent")
    local rg=A.Create(parent,220,plated,"harmful","preview")
    local plate=rg.plates.name
    Check(plate.points[1][2]==rg.name and plate.points[2][2]==rg.name,"the name plate hugs the name")
    Check(rg.name.calls.SetParent[1]==rg.nameClip and rg.name.calls.SetWidth[1]==0,"a long name is clipped, not stretched")
    Check(rg.plates.time.points[1][2]==rg.time,"the time plate hugs the time")
    plated.fontPlate=0
    A.Apply(rg,220,plated,"harmful")
    Check(rg.name.calls.SetParent[1]==rg.top,"without a plate the name returns to its slot")
end
print("PASSED: Auraweave appearance: "..checks.." checks (unit-tested; no native client proof)")
