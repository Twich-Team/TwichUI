-- Synthetic model of the existing guided request/runner. This proves the
-- observer contract and cleanup, never real pointer movement or native pixels.
local n,now,callback,active,done=0,0,nil,false,nil
local function Same(a,b,why) n=n+1;assert(a==b,(why or "value")..": "..tostring(a).." ~= "..tostring(b)) end
local function Frame(parent,x,y,w,h)
    return {parent=parent,shown=true,x=x,y=y,w=w,h=h,GetParent=function(s)return s.parent end,
        IsVisible=function(s)return s.shown and (not s.parent or s.parent:IsVisible())end,
        IsShown=function(s)return s.shown end,Show=function(s)s.shown=true end,Hide=function(s)s.shown=false end,
        GetRect=function(s)return s.x,s.y,s.w,s.h end,GetHeight=function(s)return s.h end,GetEffectiveScale=function()return 1 end,
        GetScript=function()error("observer must never dispatch a feature handler")end,
        SetFocus=function()error("observer must never force focus")end}
end
local ui=Frame(nil,0,0,1920,1080)
local root=Frame(ui,60,70,1000,700)
local row=Frame(root,100,100,600,44)
row.pic=Frame(row,108,106,32,32);row.qty=Frame(row,600,110,40,20);row.mark=Frame(row,520,106,28,28)
local search=Frame(root,100,500,300,32);search.focus=false
search.HasFocus=function(s)return s.focus end
search.GetFont=function()return "Interface\\AddOns\\!!!TwichUI\\media\\design-v1\\Fonts\\SourceSans3-Regular.ttf",15 end
search.designFocus={asset="Controls/text_field",shown=false,state="normal",pieces={{},{},{}}}
local state={hover=false,selected=false,textureAlpha=0,pointerEnters=0,pointerLeaves=0,baseAlpha=1,opacity=0}
row.quietForgedRow={variant="row",ReviewDetails=function()return state end}
local x,y,scroll,focus,tip=20,20,0,nil,false
row.IsMouseOver=function()return x>=100 and x<=700 and y>=100 and y<=144 end
row.pic.IsMouseOver=row.IsMouseOver;row.mark.IsMouseOver=row.IsMouseOver
search.IsMouseOver=function()return x>=100 and x<=400 and y>=500 and y<=532 end
local page={search=search,list={scroll={GetVerticalScroll=function()return scroll end},rows={row}}}
local review
local A={IsShown=function()return root.shown end,Frame=function()return root end,Page=function()return page end,Mode=function()return "browse" end,
    ReviewFrame=function()return nil end,Snapshot=function()return {events=2,rows=1,timers=0}end}
local TL={cases={},Window={Frame=function()return nil end,OnDone=function()end}}
TL.Case=function(c)TL.cases[c.id]=c end
TL.Runner={Now=function()return now end,Active=function()return active end,
    Start=function(cases,opts)Same(opts.cats[1],"visual-modernization","existing collector suite");callback=cases[1];done=opts.onDone;active=true;return true end,
    Stop=function()active=false;if done then local d=done;done=nil;d({})end;return true end}
local captures,exports={},0
TL.Report={Build=function()return "synthetic reporter contract" end}
TL.Live={Export=function(_,text)exports=exports+1;Same(text,"synthetic reporter contract","command-only export uses existing reporter")end,Begin=function()return true end,End=function()end,Diagnostics=function()end,Finish=function(sum) TL.Live.Export(sum,TL.Report.Build(sum)) end,
    Capture=function(t,i,label,clip,visible,measure,before,key,opts)
        assert(visible());Same(opts.ready(),true,label.." is a genuinely observed state in this model")
        before();captures[#captures+1]=label;return true
    end}
local request,status,sample,step,count
local function OwnerEnter()
    state.hover=true;state.textureAlpha=.18;state.opacity=.18;state.pointerEnters=state.pointerEnters+1
    TL.ObserveRowPointer(row,"enter",row,row.quietForgedRow)
end
TL.Guided={Begin=function(req)
    request=req;status="waiting";sample=nil;step=tonumber(req.title:match("(%d)/5"));count=0;return true
end,End=function()request=nil;status="idle"end,Status=function()return status,sample end,
    Retry=function()status="waiting";return false end,
    Poll=function()
        if not request then return end
        count=count+1
        if step==1 then
            local points={{240,120},{120,120},{620,120},{530,120}}
            x,y=unpack(points[math.min(count,#points)])
            if count==1 then OwnerEnter() end
            if count<4 then return end
        elseif step==2 then
            x,y=900,40;state.hover=false;state.textureAlpha=0;state.opacity=0;state.pointerLeaves=state.pointerLeaves+1
            TL.ObserveRowPointer(row,"leave",row,row.quietForgedRow)
        elseif step==3 then
            x,y=240,120;state.selected=true;scroll=44;tip=true;OwnerEnter()
        elseif step==4 then
            x,y=110,510;search.focus=true;search.designFocus.shown=true;search.designFocus.state="focus";focus=search
        elseif step==5 then
            x,y=900,40;search.focus=false;search.designFocus.shown=false;search.designFocus.state="normal";focus=nil
        end
        sample=request.capture("key");status="sample"
    end}
local R={TestLab=TL,Workshop={AuctionUI=A,AuctionActions={Review=function()return review end}},Print=function()end}
local env=setmetatable({TwichUI=R,UIParent=ui,GetCursorPosition=function()return x,y end,
    GetPhysicalScreenSize=function()return 1920,1080 end,GetCurrentKeyBoardFocus=function()return focus end,
    GetMouseFoci=function()return row:IsMouseOver() and {row} or search:IsMouseOver() and {search} or {root} end,
    GameTooltip={IsShown=function()return tip end,GetOwner=function()return row end},InCombatLockdown=function()return false end},{__index=_G})
local code=assert(loadfile(REPO.."TwichUI_TestLab/NativeHover.lua"));setfenv(code,env);code()
local N=TL.NativeHover
Same(N.Snapshot().active,false);Same(N.Start(),true)
-- A notification without corroborating physical model coordinates is rejected.
TL.ObserveRowPointer(row,"enter",row,row.quietForgedRow)
Same(N.Snapshot().observations,0)
local facts={}
local t={Fact=function(_,key,value)facts[key]=value end,Note=function()end,Check=function(_,ok,why)assert(ok,why)end,
    Skip=function(_,why)error("unexpected incomplete model: "..why)end,Wait=function(_,seconds)now=now+seconds end}
callback.run(t)
Same(#captures,4);Same(captures[1],"physical-row-hover");Same(captures[2],"physical-row-leave")
Same(facts["physical.coverage.icon"],"observed");Same(facts["physical.coverage.number"],"observed")
Same(facts["physical.coverage.bookmark"],"observed");Same(facts["physical.coverage.selected"],"observed")
Same(facts["physical.coverage.scroll"],"observed");Same(facts["physical.coverage.tooltip"],"observed")
Same(facts["pointer.rejected"],1)
Same(facts["physical.result"],"observed native input states; owner visual acceptance pending")
TL.Runner.Stop();Same(N.Snapshot().active,false);Same(N.Snapshot().timers,0);Same(N.Snapshot().listeners,0)
local observations=N.Snapshot().observations;TL.ObserveRowPointer(row,"enter",row,row.quietForgedRow);Same(N.Snapshot().observations,observations,"idle callbacks do no work")
review={};Same(N.Start(),false,"transaction review blocks observation")
review=nil;Same(N.Start(),true);Same(N.Stop(),true);Same(N.Snapshot().active,false,"cancel releases observer")
local countBefore=#captures
TL.Guided.Begin=function()request=nil;status="skipped";return true end
Same(N.Start(),true)
local partial={}
local pt={Fact=function(_,key,value)partial[key]=value end,Note=function()end,Wait=t.Wait,Check=t.Check,
    Skip=function(_,why)error("PENDING: "..why)end}
local ok,why=pcall(callback.run,pt)
Same(ok,false);Same(tostring(why):find("PENDING",1,true)~=nil,true,"incomplete input is skipped, never passed")
Same(partial["physical.result"],"partial; missing steps remain pending")
Same(partial["capture.expected"],0);Same(#captures,countBefore,"no fabricated screenshots for missing states")
TL.Runner.Stop();Same(exports,3,"scratch evidence exported even when Lab window was never constructed")

-- The narrowly scoped input review reads actual pointer/focus and three slices;
-- no row event or feature handler is needed. An owner interaction is modeled.
TL.Guided.Begin=function(req)
    request=req;status="waiting";sample=nil
    step=tonumber(req.title:match("(%d)/3"));return true
end
TL.Guided.Poll=function()
    x,y=900,40;search.focus=false;focus=nil;search.designFocus.state="normal"
    if step==2 then x,y=110,510;search.designFocus.state="hover" end
    if step==3 then x,y=110,510;search.focus=true;search.designFocus.state="focus";focus=search end
    sample=request.capture("key");status="sample"
end
Same(N.Start("auction-inputs"),true)
callback.run(t)
Same(captures[#captures-2],"ah-search-normal")
Same(captures[#captures-1],"ah-search-hover")
Same(captures[#captures],"ah-search-focus")
Same(facts["p3.actual"],true)
Same(facts["p3.pieces"],3)
TL.Runner.Stop()
Same(exports,4)
print("PASSED: guided native-hover observer "..n.." checks (synthetic model only)")
