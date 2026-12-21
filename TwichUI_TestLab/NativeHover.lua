-- Guided, read-only pointer evidence over the real AH. Shared natural handlers
-- notify this observer; it never invokes a feature handler or sets visual state.
local R=TwichUI
local TL=R.TestLab
local N={}
TL.NativeHover=N
local session,last
local MAX_OBSERVATIONS=64
local function Now() return TL.Runner.Now() end
local function Auction() return R.Workshop and R.Workshop.AuctionUI end
local function InOwner(frame,owner)
    while frame do if frame==owner then return true end;frame=frame:GetParent() end
    return false
end
local function Rect(frame)
    if not frame or type(frame.GetRect)~="function" then return nil end
    local x,y,w,h=frame:GetRect()
    if type(x)~="number" or type(y)~="number" or type(w)~="number" or type(h)~="number" then return nil end
    return x,y,w,h
end
local function RectText(frame)
    local x,y,w,h=Rect(frame)
    return x and ("%.1f,%.1f,%.1f,%.1f"):format(x,y,w,h) or "unavailable"
end
local function Cursor()
    if type(GetCursorPosition)~="function" then return nil end
    local x,y=GetCursorPosition()
    if type(x)=="number" and type(y)=="number" then return x,y end
end
local function Contains(frame,x,y)
    local l,b,w,h=Rect(frame)
    if not l or not x then return nil end
    local scale=frame:GetEffectiveScale()
    return x>=l*scale and x<=(l+w)*scale and y>=b*scale and y<=(b+h)*scale
end
local function MouseOver(frame)
    if not frame or type(frame.IsMouseOver)~="function" then return nil end
    local ok,value=pcall(frame.IsMouseOver,frame)
    return ok and type(value)=="boolean" and value or false
end
local function Foci(row)
    if type(GetMouseFoci)~="function" then return nil,"unavailable" end
    local ok,list=pcall(GetMouseFoci)
    if not ok or type(list)~="table" then return nil,"unavailable" end
    for i=1,math.min(8,#list) do if InOwner(list[i],row) then return true,"native-foci" end end
    return false,"native-foci"
end
local function Region(row,x,y)
    if row.mark and Contains(row.mark,x,y) then return "bookmark" end
    if row.pic and Contains(row.pic,x,y) then return "icon" end
    for _,key in ipairs({"qty","quantity","need","have","missing","unit","total","amount","cost"}) do
        if row[key] and Contains(row[key],x,y) then return "number" end
    end
    if row.more and Contains(row.more,x,y) then return "control" end
    return "center"
end
local function Safe()
    if not session or InCombatLockdown and InCombatLockdown() then return false end
    if session.kind=="studio-inputs" then return session.frame:IsVisible() end
    local a=Auction()
    if not a or not a.IsShown() or not a.Frame():IsVisible() then return false end
    if session.mode and a.Mode()~=session.mode then return false end
    local review=a.ReviewFrame and a.ReviewFrame()
    local actions=R.Workshop.AuctionActions
    return not (review and review:IsShown()) and not (actions and actions.Review and actions.Review())
end
local function Page()
    local a=Auction();return a and a.Page(a.Mode())
end
local function State(row)
    local skin=row and row.quietForgedRow
    return skin and skin.ReviewDetails and skin:ReviewDetails() or {}
end
local function Record(record)
    local s=session
    if not s then return end
    local key=table.concat({record.page or "",record.event or "sample",record.region or "",tostring(record.selected),tostring(record.hover)},":")
    s.coverage[record.region or "unknown"]=true
    if record.selected and record.hover then s.coverage.selected=true end
    if record.hover and not record.selected then s.coverage.unselected=true end
    if record.tooltip then s.coverage.tooltip=true end
    if record.scroll and math.abs(record.scroll-s.initialScroll)>.1 then s.coverage.scroll=true end
    if key~=s.previous and #s.observations<MAX_OBSERVATIONS then
        record.at=Now()-s.started;s.observations[#s.observations+1]=record;s.previous=key
    end
end
local function ReadRow(row,event,target)
    if not session or not row or not row:IsVisible() or not InOwner(row,session.frame) then return nil end
    local skin=row.quietForgedRow
    if not skin or skin.variant~="row" then return nil end
    local x,y=Cursor();if not x then return nil end
    local inside=Contains(row,x,y)
    local over=MouseOver(row) or target and MouseOver(target)
    local focus,source=Foci(row)
    if inside==nil then return nil end
    local p=Page()
    local viewport=p and p.list and p.list.scroll
    local withinViewport=viewport and Contains(viewport,x,y)
    local native=inside and over and focus~=false and withinViewport~=false
    local d=State(row)
    local scroll=p and p.list and p.list.scroll:GetVerticalScroll() or 0
    local tip=GameTooltip and GameTooltip.IsShown and GameTooltip:IsShown() and GameTooltip.GetOwner and InOwner(GameTooltip:GetOwner(),row)
    local record={event=event or "sample",region=native and Region(row,x,y) or "outside",selected=d.selected==true,
        hover=d.hover==true,opacity=d.opacity or 0,textureAlpha=d.textureAlpha or 0,baseAlpha=d.baseAlpha or "unavailable",pointerEnters=d.pointerEnters or 0,
        pointerLeaves=d.pointerLeaves or 0,x=x,y=y,native=native==true,foci=source,tooltip=tip==true,scroll=scroll,
        rect=RectText(row),viewport=RectText(viewport),withinViewport=withinViewport==nil and "unavailable" or withinViewport,page=Auction().Mode(),
        context=Auction().Context and Auction().Context() or "unavailable",rowSource=row.data and row.data.source or "feature-owned",data=p and p.visualReview and "synthetic-data" or "real-feature-state"}
    return record
end
-- Called only by the common natural row/child OnEnter/OnLeave paths. A call
-- without matching native pointer/geometry is rejected, not counted as input.
function TL.ObserveRowPointer(row,event,target,skin)
    if not Safe() or session.kind then return end
    local record=ReadRow(row,event,target)
    if not record or event=="enter" and not record.native then session.rejected=session.rejected+1;return end
    if event=="leave" and record.native then
        record.event="child-transition"
    elseif event=="leave" then session.leftRow=row end
    session.row=row
    if event=="enter" then session.natural[row]=true end
    Record(record)
end
local function SampleRow()
    local s=session
    if not s or not s.row or not s.natural[s.row] then return nil end
    local record=ReadRow(s.row,nil,s.row)
    if record then Record(record) end
    return record
end
local function Input()
    local p=Page();local field=p and p.search
    if not (field and field.designFocus) then return nil end
    return field
end
local function FocusState(field)
    if not field or not field:IsVisible() then return nil end
    local meta=field.designFocus or {}
    local focused=field.HasFocus and field:HasFocus()==true
    local actual=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    local file,size
    if field.GetFont then file,size=field:GetFont() end
    local pointer,source=Foci(field)
    return {font=file or "unavailable",fontSize=size or 0,focused=focused,actual=actual==field,asset=meta.asset or "unavailable",shown=meta.shown==true,
        state=meta.state or "unavailable",native=MouseOver(field)==true and pointer~=false,foci=source,
        enabled=not field.IsEnabled or field:IsEnabled(),physicalHeight=field:GetHeight()*field:GetEffectiveScale(),
        pieces=meta.pieces and #meta.pieces or 0,rect=RectText(field),capX=meta.capX or 0,capY=meta.capY or 0}
end
local function Facts(t,prefix,record)
    for key,value in pairs(record or {}) do
        if type(value)=="string" or type(value)=="number" or type(value)=="boolean" then t:Fact(prefix.."."..key,value) end
    end
end
local function Await(t,index,title,lines,seconds,read,valid)
    local s=session
    if Now()>=s.deadline then t:Fact("guided."..index,"pending: observation deadline");return nil end
    local limit=math.min(s.deadline,Now()+seconds)
    local heading=s.kind and ("Input review %d/%d"):format(index,s.stepCount) or ("AH physical review %d/5"):format(index)
    local ok,why=TL.Guided.Begin{title=heading.." · "..title,lines=lines,
        capture=function(source)
            local record=read()
            return {source=source,record=record,valid=record and valid(record) or false}
        end}
    if not ok then t:Fact("guided."..index,"pending: "..tostring(why));return nil end
    while session and Now()<limit and Safe() do
        if not s.kind then SampleRow() end
        TL.Guided.Poll()
        local status,sample,err=TL.Guided.Status()
        if status=="sample" then
            if sample and sample.source~="button" and sample.valid then
                TL.Guided.End();Facts(t,"physical."..index,sample.record)
                t:Fact("guided."..index,"observed from "..sample.source)
                return sample.record
            end
            if not TL.Guided.Retry("Native target/state not observed. Move physically, hold, then press F9 or use countdown.") then break end
        elseif status=="skipped" or status=="idle" then break
        elseif status=="failed" then t:Fact("guided."..index..".error",tostring(err));break end
        t:Wait(.05)
    end
    TL.Guided.End();t:Fact("guided."..index,"pending: skipped, unavailable or timed out")
    return nil
end
local function Capture(t,label,ready,read)
    if not Safe() then return false end
    local s=session;s.captures=s.captures+1
    R.Print("Hold the pointer/focus steady while the native screenshot is captured.")
    return TL.Live.Capture(t,s.captures,label,nil,Safe,true,function()
        Facts(t,"p"..s.captures,read())
        return true
    end,"p"..s.captures,{seconds=.2,frames=3,timeout=2,report=true,ready=ready,
        signature=function()
            if s.kind then
                local r=read()
                return r and (r.rect..":"..r.state..":"..tostring(r.focused)..":"..tostring(r.native))
            end
            local p=Page();return RectText(s.frame)..":"..Auction().Mode()..":"..tostring(p and p.selected)
        end})
end
TL.Case{id="visual-modernization.native-pointer",cat="visual-modernization",class="guided",budget=120,run=function(t)
    if not session then t:Skip("Start the developer AH physical-hover review explicitly.") end
    local s=session
    t:Fact("evidence.kind","native-client-screenshot");t:Fact("capture.surface","auction");t:Fact("capture.phase","pointer-guided")
    t:Fact("capture.mode","focused");t:Fact("pointer.evidence","natural row events + native pointer reads; no forced poses")
    t:Note("This observer never invokes row/focus handlers, changes hover/focus, navigates, or performs a transaction. User input is retained.")
    local metadata=C_AddOns and C_AddOns.GetAddOnMetadata
    t:Fact("source.revision",metadata and metadata("TwichUI_TestLab","X-TwichUI-Revision") or "unavailable")
    if GetPhysicalScreenSize then local w,h=GetPhysicalScreenSize();t:Fact("physical.width",w);t:Fact("physical.height",h) end
    t:Fact("effective.scale",UIParent:GetEffectiveScale())
    local ctx=R.QuietForged and R.QuietForged.Context(s.frame)
    if ctx then t:Fact("theme.hoverBackground",ctx:Hex("hoverBackground"));t:Fact("theme.focus",ctx:Hex("focus")) end
    local hover=Await(t,1,"Unselected row",{
        "Move outside the table, then onto an UNSELECTED result. Do not click Buy or the bookmark.",
        "Move across its center, icon, quantity/price and bookmark. Hold on the row and press F9 (or use Sample in 5 s)."},25,
        SampleRow,function(r) return r.native and r.hover and not r.selected and r.pointerEnters>0 end)
    if hover then
        s.hoverRow=s.row
        Capture(t,"physical-row-hover",function() local r=ReadRow(s.hoverRow);return r and r.native and r.hover and r.textureAlpha>.15 end,function() return ReadRow(s.hoverRow) end)
    end
    local leave=Await(t,2,"Leave the row",{
        "Move completely outside the result row and its buttons. Do not click any auction action.",
        "Wait for the wash to clear, then press F9 or use the countdown."},12,
        function() return ReadRow(s.hoverRow or s.row) end,function(r) return not r.native and not r.hover and r.pointerLeaves>0 end)
    if leave then Capture(t,"physical-row-leave",function() local r=ReadRow(s.hoverRow or s.row);return r and not r.native and not r.hover and r.textureAlpha<.01 end,function() return ReadRow(s.hoverRow or s.row) end) end
    Await(t,3,"Selected row and scroll",{
        "If available, select a result with a normal row click, then move across its icon/price/bookmark and scroll once.",
        "Keep purchases, posting, cancellation and membership actions untouched. Hold over the selected row and press F9; skip if unsupported."},18,
        SampleRow,function(r) return r.native and r.hover and r.selected end)
    local focus=Await(t,4,"Search focus",{
        "Click the current page's search field WITHOUT typing. Its authored blue focus rim should follow the control.",
        "Press F9 while focused, or start the countdown then return to the field. Tab/shift-Tab may be used normally."},15,
        function() return FocusState(Input()) end,function(r) return r.focused and r.actual and r.state=="focus" and r.pieces==3 end)
    if focus then
        s.focused=Input()
        Capture(t,"physical-search-focus",function() local r=FocusState(s.focused);return r and r.focused and r.actual and r.state=="focus" and r.pieces==3 end,function() return FocusState(s.focused) end)
    end
    local blur=Await(t,5,"Search blur",{
        "Leave the search field with Tab or click a blank area of the AH window; do not type or invoke an auction action.",
        "Hold the resulting state and press F9/countdown. The prior field's focus rim should be gone."},10,
        function() return FocusState(s.focused) end,function(r) return not r.focused and not r.actual and (r.state=="normal" or r.state=="hover") end)
    if blur then Capture(t,"physical-search-blur",function() local r=FocusState(s.focused);return r and not r.focused and not r.actual and (r.state=="normal" or r.state=="hover") end,function() return FocusState(s.focused) end) end
    TL.Guided.End()
    t:Fact("capture.expected",s.captures);t:Fact("pointer.observations",#s.observations);t:Fact("pointer.rejected",s.rejected)
    local pending={}
    for _,key in ipairs({"center","icon","number","bookmark","unselected","selected","outside","scroll","tooltip"}) do
        t:Fact("physical.coverage."..key,s.coverage[key] and "observed" or "pending/unavailable")
        if not s.coverage[key] then pending[#pending+1]=key end
    end
    for i,record in ipairs(s.observations) do
        t:Fact("pointer."..i,table.concat({record.page,record.event or "sample",record.region,tostring(record.hover),string.format("%.3f",record.textureAlpha),tostring(record.selected)},","))
    end
    t:Fact("observer.timers",0);t:Fact("observer.listeners",0)
    if TL.Guided.Snapshot then Facts(t,"guided.cleanup",TL.Guided.Snapshot()) end
    t:Fact("interface.lifecycle","owner-open state retained; closed counts not claimed")
    local a=Auction();if a.Snapshot then Facts(t,"interface.after",a.Snapshot()) end
    TL.Live.Diagnostics(t)
    if hover and hover.foci~="native-foci" then
        pending[#pending+1]="native occlusion/foci support"
        t:Note("GetMouseFoci was unavailable: natural events and native geometry were observed, but occlusion remains pending.")
    end
    if not hover or not leave or not focus or not blur or #pending>0 then
        t:Fact("physical.result","partial; missing steps remain pending")
        t:Skip("Physical review incomplete: missing regions/states are pending, never inferred from synthetic poses.")
    end
    t:Fact("physical.result","observed native input states; owner visual acceptance pending")
end}

-- Only owner-visible fields are sampled. Every interactive capture requires
-- actual native pointer/focus observations and the corresponding baked state.
TL.Case{id="visual-modernization.input-states",cat="visual-modernization",class="guided",budget=240,run=function(t)
    if not session or not session.kind then t:Skip("Start the focused input-state review explicitly.") end
    local s=session
    t:Fact("capture.surface",s.kind);t:Fact("capture.phase","pointer-guided");t:Fact("capture.mode","focused")
    t:Fact("evidence.kind","native-client-screenshot")
    local metadata=C_AddOns and C_AddOns.GetAddOnMetadata
    t:Fact("source.revision",metadata and metadata("TwichUI_TestLab","X-TwichUI-Revision") or "unavailable")
    if GetPhysicalScreenSize then local w,h=GetPhysicalScreenSize();t:Fact("physical.width",w);t:Fact("physical.height",h) end
    t:Fact("effective.scale",UIParent:GetEffectiveScale())
    local function Observe(index,label,field,wanted,lines)
        local function Read() return FocusState(field) end
        local function Valid(r)
            if not r or r.pieces~=3 or r.state~=wanted then return false end
            if wanted=="focus" then return r.focused and r.actual end
            if wanted=="hover" then return r.native and not r.focused end
            return not r.focused and not r.actual and not r.native
        end
        if Await(t,index,label,lines,20,Read,Valid) then
            return Capture(t,label,function()return Valid(Read())end,Read)
        end
        return false
    end
    local complete=true
    local i=0
    for _,sample in ipairs(s.inputs) do
        if not Safe() then complete=false;break end
        local field,label=sample.field,sample.label
        if sample.invalid then
            local invalid,disabled=FocusState(sample.invalid),FocusState(sample.disabled)
            Facts(t,label..".invalid",invalid);Facts(t,label..".disabled",disabled)
            local valid=invalid and invalid.state=="invalid" and invalid.pieces==3 and disabled and disabled.state=="disabled" and disabled.pieces==3
            t:Check(valid,"Invalid and disabled specimens use baked surfaces")
            complete=not not valid and complete
        end
        for _,pose in ipairs({
            {"normal",{"Move clear of "..label.." and press Escape to clear its focus if needed.","Press F9 or use the countdown when the field is at rest."}},
            {"hover",{"Move over "..label.." without clicking.","Hold the pointer over the field and press F9 or use the countdown."}},
            {"focus",{"Click or Tab into "..label..". Keep the text unchanged.","Press F9 or use the countdown while the caret is visible."}},
        }) do
            i=i+1
            if not Observe(i,label.."-"..pose[1],field,pose[1],pose[2]) then complete=false end
        end
    end
    t:Fact("capture.expected",s.captures);TL.Live.Diagnostics(t)
    if not complete then t:Skip("Input-state review incomplete; unavailable native observations remain pending.") end
end}
function N.Start(kind)
    local a=Auction()
    if session or TL.Runner.Active() then return false end
    local studio=kind=="studio-inputs"
    if not studio and (not a or not a.IsShown()) then return false end
    local review=a and a.ReviewFrame and a.ReviewFrame()
    local actions=R.Workshop and R.Workshop.AuctionActions
    if InCombatLockdown and InCombatLockdown() or review and review:IsShown() or actions and actions.Review and actions.Review() then
        R.Print("Close the transaction review and leave combat before physical UI observation.");return false
    end
    if not TL.Guided or not TL.Live.Begin("POINTER") then return false end
    local p=a and a.Page(a.Mode())
    local frame,inputs
    if studio then
        local matrix
        frame,matrix=TL.DesignStudio.InputMatrix()
        inputs={}
        for i,row in ipairs(matrix) do inputs[i]={label=({"search","numeric","compact-numeric"})[i],field=row.fields[1],invalid=row.fields[2],disabled=row.fields[3]} end
    elseif kind=="auction-inputs" then
        frame=a.Frame()
        if a.Mode()=="sell" then
            inputs={{label="sell-quantity",field=p.quantity},{label="sell-price",field=p.money and p.money.gold}}
        else
            inputs={{label="ah-search",field=p.search}}
        end
    else frame=a.Frame() end
    local lab=TL.Window and TL.Window.Frame and TL.Window.Frame()
    session={frame=frame,kind=kind,mode=kind=="auction-inputs" and a.Mode() or nil,inputs=inputs,stepCount=inputs and #inputs*3 or 5,
        started=Now(),deadline=Now()+(kind and 240 or 90),observations={},coverage={},natural={},rejected=0,captures=0,
        initialScroll=p and p.list and p.list.scroll:GetVerticalScroll() or 0,lab=lab,labShown=lab and lab:IsShown()}
    if session.labShown then lab:Hide() end
    local function Done(summary)
        local s=session
        TL.Guided.End();TL.Live.End()
        last={active=false,observations=s and #s.observations or 0,captures=s and s.captures or 0,timers=0,listeners=0}
        session=nil
        if s and s.labShown then s.lab:Show() end
        if summary and TL.Window and TL.Window.OnDone then TL.Window.OnDone(summary) end
        -- A command can start the observer before the optional Lab window was
        -- ever constructed. Export through the same scratch reporter in that case.
        if summary and not (TL.Window and TL.Window.Frame and TL.Window.Frame()) and TL.Report and TL.Report.Build then
            TL.Live.Export(summary,TL.Report.Build(summary))
        end
        R.Print("Physical UI observation ended. Missing steps remain pending. /reload, then package the latest native run.")
    end
    local case=kind and "visual-modernization.input-states" or "visual-modernization.native-pointer"
    local ok=TL.Runner.Start({TL.cases[case]},{cats={"visual-modernization"},cap=kind and 240 or 120,onDone=Done})
    if not ok then Done() end
    return ok
end
function N.Stop() if not session then return false end;return TL.Runner.Stop("user") end
function N.Snapshot()
    return session and {active=true,observations=#session.observations,captures=session.captures,timers=0,listeners=0} or last or {active=false,timers=0,listeners=0}
end
