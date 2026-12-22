local R = TwichUI
local S = R.SettingsCenter
local U, C = S.Components, R.DesignComponents
local A = R.Adventure

local function Fields(parent, ids, x, y, width)
    for _, id in ipairs(ids) do
        local _, h = U.Field(parent, id, x, y, width)
        y = y + (h or 36) + 6
    end
end

local function Sample(w, parent, width, height, select, thumbnail, bindDrag)
    local L, Store = A.TrackerLayout, A.Store
    local box = CreateFrame("Frame", nil, parent)
    box:SetPoint("CENTER")
    local face = R.CraftLook.PanelFace(box, "walnut")
    local custom = CreateFrame("Frame", nil, box, "BackdropTemplate")
    custom:SetAllPoints()
    local target = "floating"
    local view = L.View(box, nil, function(fs)
        if target == "floating" and A.Tracker.StyleSampleText then
            A.Tracker.StyleSampleText(fs)
        elseif fs.twichColor then
            fs:SetTextColor(unpack(fs.twichColor))
            fs.twichColor = nil
        end
    end)
    view:SetPoint("CENTER")
    local hits = {}
    local panX, panY = 0, 0
    local function Paint(layout, stage, surface, selected, zoom, pan)
        target = surface
        local sw, sh = view:Paint(layout, L.Preview(stage), math.max(320,width - 40))
        local padding = target == "floating" and Store.Get("trackerPadding") or 6
        local fw, fh = sw + 2 * padding, sh + 2 * padding
        local prefix = target == "floating" and "tracker" or "trackerBroker"
        local inset = thumbnail and 8 or 16
        local fit = math.min((width - inset) / math.max(1, fw), (height - inset) / math.max(1, fh), thumbnail and 2 or 3)
        local scale = zoom == 0 and Store.Get(prefix .. "Scale") or fit * (zoom or 1)
        box:SetSize(math.max(1, fw * scale), math.max(1, fh * scale))
        view:SetScale(scale)
        box:ClearAllPoints()
        local dx, dy = 0, 0
        local part = selected and view.parts[selected]
        if zoom ~= nil and zoom ~= 1 then
            local spillX, spillY = math.max(0,(fw * scale - width) / 2), math.max(0,(fh * scale - height) / 2)
            if pan then
                dx,dy=spillX*pan[1],spillY*pan[2]
            elseif part and part:IsShown() then
            local _, _, _, x, y = part:GetPoint()
            dx = math.max(-spillX,math.min(spillX,(sw/2 - x - part:GetWidth()/2)*scale))
            dy = math.max(-spillY,math.min(spillY,(-sh/2 - y + part:GetHeight()/2)*scale))
            end
            if pan then pan[1]=spillX>0 and dx/spillX or 0; pan[2]=spillY>0 and dy/spillY or 0 end
        end
        panX,panY = 0,0
        if zoom and zoom~=1 then
            local maxX,maxY=math.max(0,(fw*scale-width)/2),math.max(0,(fh*scale-height)/2)
            panX=maxX>0 and dx/maxX or 0; panY=maxY>0 and dy/maxY or 0
        end
        box:SetPoint("CENTER",parent,"CENTER",dx,dy)
        local look = target == "floating" and Store.Get("trackerCustomLook") and A.Tracker.Look
        custom:SetShown(look and true or false)
        if look then look.Apply(custom) end
        L.Backdrop(face, look and 0 or Store.Get(prefix .. "Opacity") / 100)
        for id, part in pairs(view.parts) do
            if select then
                local hit = hits[id]
                if not hit then
                    hit = CreateFrame("Button", nil, part)
                    hit:SetAllPoints(part)
                    hit:SetFrameLevel(part:GetFrameLevel() + 5)
                    hit.skin = C.RowState(w.ctx, hit)
                    hit.paintSelected=U.PreviewCue(hit,w.ctx)
                    local component = id
                    hit:SetScript("OnClick", function() select(component) end)
                    if bindDrag then bindDrag(hit,component) end
                    hits[id] = hit
                end
                hit.skin:SetSelected(selected == id)
                hit.paintSelected(selected == id and part:IsShown())
                hit:SetShown(part:IsShown())
            elseif thumbnail then
                part:EnableMouse(false)
                if part.medals then
                    for _, tile in ipairs(part.medals) do tile:EnableMouse(false) end
                    part.more:EnableMouse(false)
                end
                if part.button then part.button:EnableMouse(false) end
            end
        end
    end
    return Paint, hits, function() return panX,panY end, function(shown) box:SetShown(shown) end
end

local function SectionRows(...)
    local names={}
    for _,name in ipairs({...}) do names[name]=true end
    return function(row) return row.section and names[row.section:GetName()] end
end
local function Group(title,...)
    return {title=title,rows={SectionRows(...)}}
end
local function Tab(key,label,...)
    return {key=key,label=label,groups={...}}
end

local function CenterPreview(parent,width,height,w)
    local tracker=U.Panel(parent,0,0,width,300,"worked_iron")
    local sample=Sample(w,tracker,width,300)
    local function PaintTracker() sample(A.TrackerLayout.Get("floating"),"During run","floating") end
    U.OnRefresh(parent,PaintTracker);PaintTracker()
    local edit=U.Button(parent,"Edit tracker layout",0,312,width,function() U.Go("adventureTracker") end,"primary",36)
    local appearance=U.Button(parent,"Tracker appearance",0,356,width,function() U.Go("adventureTrackerLook") end,"secondary",34)
    local tank=U.Panel(parent,0,0,width,390,"worked_iron")
    local map=tank:CreateTexture(nil,"ARTWORK")
    local title=U.Text(tank,"Dungeon map","sectionTitle",12,10,width-24)
    if A.Cartography and A.Content then
        for _,instance in ipairs(A.Content.Available()) do
            local atlas=A.Cartography.MapData(instance)
            local floor=atlas and atlas.floors[1]
            local art=floor and A.Cartography.Paint(map,instance.instance,floor)
            if art then
                local scale=math.min((width-24)/floor[4],(318)/floor[5])
                map:SetSize(floor[4]*scale,floor[5]*scale)
                map:SetPoint("CENTER",tank,"CENTER",0,3)
                title:SetText(instance.name or floor[2]);break
            end
        end
    end
    U.Text(tank,"Atlas artwork · example floor","supporting",12,356,width-24)
    local function PaintTank()
        map:SetAlpha(A.Store.Get("routeMapOpacity")/100)
        tank:SetAlpha(A.Store.Get("routeMapFade") and .88 or 1)
    end
    U.OnRefresh(parent,PaintTank);PaintTank()
    local listings=U.Panel(parent,0,0,width,300,"worked_iron")
    U.Text(listings,"Example group listing","sectionTitle",14,12,width-28)
    local banner=listings:CreateTexture(nil,"ARTWORK")
    U.Place(banner,listings,14,48,width-28,94)
    banner:SetTexture(R.PATH..[[media\groupfinder\deadmines.tga]])
    banner:SetTexCoord(0,1,.22,.78)
    U.Text(listings,"The Deadmines","heading",22,104,width-44)
    U.Text(listings,"Looking for a healer","body",14,154,width-28)
    for i,role in ipairs({"tank","healer","damage","damage","damage"}) do
        local icon=listings:CreateTexture(nil,"ARTWORK")
        U.Place(icon,listings,14+(i-1)*39,185,30,30)
        icon:SetTexture(R.PATH..[[media\groupfinder\role-]]..role..".tga")
        icon:SetAlpha(i==2 and .5 or 1)
    end
    local badges=U.Text(listings,"","supporting",14,237,width-28)
    local function PaintListing()
        local active={}
        if A.Store.Get("badgeRecommend") then active[#active+1]="Suggested dungeon" end
        if A.Store.Get("badgeWishlist") then active[#active+1]="Wishlist drops" end
        if A.Store.Get("badgeRating") then active[#active+1]="Met before" end
        badges:SetText(table.concat(active,"  ·  "))
    end
    U.OnRefresh(parent,PaintListing);PaintListing()
    local preview=U.Button(parent,"Open Group Finder preview",0,312,width,function()
        if not S.reviewPrivacy and R.GroupFinder and R.GroupFinder.Window then R.GroupFinder.Window.ShowPreview() end
    end,"primary",36)
    function w:OnPreviewTabChanged(key)
        local isTank=key=="tank"
        local isTracker=key=="overview"
        local isGroup=key=="group" or key=="recruitment"
        tracker:SetShown(isTracker);edit:SetShown(isTracker);appearance:SetShown(isTracker)
        tank:SetShown(isTank)
        listings:SetShown(isGroup);preview:SetShown(key=="group")
    end
    w:OnPreviewTabChanged("overview")
end

S.Register("adventure", function(w)
    U.ConfigurationWorkspace(w,{
        previewTitle="Gameplay preview",preview=CenterPreview,previewHeight=520,
        tabs={
            Tab("overview","Overview",Group("Adventure Center","Adventure Center"),Group("After a run","After a run"),Group("Private player journal","Player Journal")),
            Tab("group","Group Finder",Group("Listing suggestions","Group Finder")),
            Tab("recruitment","Recruitment",Group("Matching recruits","Recruitment alerts"),Group("Notifications and samples","Sounds","Preview listings")),
            Tab("tank","Tank Assist",Group("Guidance","Tank Assist"),Group("Map appearance","Dungeon map appearance")),
        },
    })
end)

local function LayoutKey(target)
    return target == "floating" and "trackerLayout" or "trackerBrokerLayout",
        target == "floating" and "trackerCustomLayout" or "trackerBrokerCustomLayout"
end

local function LayoutSignature(layout)
    if not layout then return "" end
    local words={layout.preset,tostring(layout.spacing),layout.align,tostring(layout.single)}
    for _,part in ipairs(layout.items) do
        for _,key in ipairs({"id","row","align","size","label","icon","visible","count"}) do
            words[#words+1]=tostring(part[key])
        end
    end
    return table.concat(words,"/")
end

local function Snapshot(target)
    local L,Store=A.TrackerLayout,A.Store
    local key, customKey=LayoutKey(target)
    local current,saved=L.Get(target)
    local raw,rawCustom=Store.Get(key),Store.Get(customKey)
    local custom=L.Custom(target)
    return {
        layout=current, saved=saved, custom=custom,
        available=not (type(raw)=="table" and (tonumber(raw.version) or 0)>1),
        customAvailable=not (type(rawCustom)=="table" and (tonumber(rawCustom.version) or 0)>1),
        profile=R.Profiles and R.Profiles.Generation() or 0,
        signature=LayoutSignature(current).."|"..tostring(saved).."|"..LayoutSignature(custom),
    }
end

local function SameSnapshot(a,b)
    return a and b and a.profile==b.profile and a.signature==b.signature and a.available==b.available and a.customAvailable==b.customAvailable
end

local function NewHistory()
    local histories={}
    local function Sync(target)
        local actual=Snapshot(target)
        local h=histories[target]
        if not h or not SameSnapshot(h.current,actual) then
            h={current=actual,undo={},redo={}}
            histories[target]=h
        end
        return h
    end
    local function Push(stack,value)
        stack[#stack+1]=value
        if #stack>30 then table.remove(stack,1) end
    end
    local function Commit(target,nextLayout)
        if S.reviewPrivacy or (R.Profiles and not R.Profiles.Available()) or (R.Persist and R.Persist.IsHeld("TwichUIDB")) then return false end
        nextLayout=A.TrackerLayout.Normalize(nextLayout)
        local h=Sync(target)
        if not h.current.available or not nextLayout then return false end
        if LayoutSignature(h.current.layout)==LayoutSignature(nextLayout) then return false end
        if not A.TrackerLayout.Save(target,nextLayout) then return false end
        Push(h.undo,h.current)
        h.redo={}
        h.current=Snapshot(target)
        histories[target]=h
        return true
    end
    local function Travel(target,from,to)
        if S.reviewPrivacy or (R.Profiles and not R.Profiles.Available()) or (R.Persist and R.Persist.IsHeld("TwichUIDB")) then return false end
        local h=Sync(target)
        local previous=h[from][#h[from]]
        if not previous or not h.current.available then return false end
        local key,customKey=LayoutKey(target)
        -- Store.Set preserves the previous explicit/default layout and its separate custom preset.
        if not A.Store.Set(key,previous.saved and previous.layout or false) then return false end
        if h.current.customAvailable and previous.customAvailable then
            A.Store.Set(customKey,previous.custom or false)
        end
        Push(h[to],h.current)
        table.remove(h[from])
        h.current=Snapshot(target)
        histories[target]=h
        return true
    end
    return {Sync=Sync,Commit=Commit,Undo=function(t) return Travel(t,"undo","redo") end,
        Redo=function(t) return Travel(t,"redo","undo") end}
end

S.Register("adventureTracker", function(w)
    local L, Store = A.TrackerLayout, A.Store
    local target, stage, zoom = "floating", "During run", 1
    local hostKind="Painted layout"
    local pan
    local layout = L.Get(target)
    local selected = L.Index(layout, "portraits") and "portraits" or (layout.items[1] and layout.items[1].id or "name")
    local width = w.width
    local left, right = math.floor(width * .18), math.floor(width * .22)
    local middle = width - left - right - 24
    local mx, rx = left + 12, left + middle + 24
    local sync, refresh = {}, nil
    local history = NewHistory()
    local cancelDrag = function() end
    local function Select(id)
        if not L.BY_ID[id] then return false end
        selected = id; pan=nil
        refresh()
        return true
    end
    local function Save(change)
        local nextLayout = L.Normalize(L.Get(target))
        if change(nextLayout) == false then return false end
        if LayoutSignature(L.Normalize(nextLayout))==LayoutSignature(L.Get(target)) then return false end
        nextLayout.preset = "Custom"
        local changed=history.Commit(target,nextLayout)
        refresh()
        return changed
    end
    local function Part()
        local _, item = L.Index(layout, selected)
        return item or {row = 1, size = 100, count = 5, visible = true, icon = true}
    end
    local function Configure(key, value)
        Save(function(nextLayout)
            local _, part = L.Index(nextLayout, selected)
            if not part then return false end
            if key == "row" then
                if part.row==value and (value==1 or not nextLayout.single) then return false end
                local before
                for _, other in ipairs(nextLayout.items) do
                    if other.row > value and other.id ~= selected then before = other.id; break end
                end
                L.Move(nextLayout, selected, before, value)
                if value > 1 then nextLayout.single = false end
            elseif part[key]~=value then part[key] = value else return false end
        end)
    end
    local function MoveTo(id,destination)
        if not L.BY_ID[id] or not destination then return false end
        selected=id
        return Save(function(value)
            local _, part=L.Index(value,id)
            local row=destination.row or (part and part.row) or 1
            local before=destination.before
            if destination.kind=="row" then
                if part and part.row==row and (row==1 or not value.single) then return false end
                for _, other in ipairs(value.items) do
                    if other.row>row and other.id~=id then before=other.id; break end
                end
            elseif destination.kind=="align" and part then
                if (part.align or value.align)==destination.align then return false end
                part.align=destination.align
                return true
            end
            local moved=L.Move(value,id,before,row)
            local _, updated=L.Index(value,id)
            local changed=moved
            if row>1 and value.single then value.single=false; changed=true end
            if updated and destination.align and (updated.align or value.align)~=destination.align then
                updated.align=destination.align; changed=true
            end
            return changed
        end)
    end

    local drag = R.MagicInventoryPage and R.MagicInventoryPage.Drag
    local ghost,source,origin,heldSurface,dragStart,reviewDrag
    local findDestination, showDestination, bindDrag
    local function ClearGhost()
        source,origin,heldSurface,dragStart,reviewDrag=nil,nil,nil,nil,nil
        if ghost then ghost:EnableKeyboard(false); ghost:Hide() end
        if showDestination then showDestination(nil) end
    end
    cancelDrag=function()
        if source and drag and drag.Active() and drag.Source()==source and not reviewDrag then drag.Cancel() end
        ClearGhost()
    end
    local function Ghost(id)
        if not ghost then
            ghost=C.Floating(w.ctx,UIParent)
            ghost:SetSize(206,34);ghost:SetFrameStrata("TOOLTIP")
            ghost:EnableMouse(false)
            ghost.icon=ghost:CreateTexture(nil,"ARTWORK");ghost.icon:SetSize(23,23);ghost.icon:SetPoint("LEFT",8,0)
            ghost.text=C.Text(w.ctx,ghost,"controlLabel","")
            ghost.text:SetPoint("LEFT",ghost.icon,"RIGHT",8,0);ghost.text:SetPoint("RIGHT",-6,0)
            ghost.text:SetWordWrap(false)
            ghost:HookScript("OnUpdate",function()
                if source and not reviewDrag and IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
                    drag.Stop();ClearGhost()
                end
            end)
            ghost:SetScript("OnKeyDown",function(self,key)
                if not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(key~="ESCAPE") end
                if key=="ESCAPE" then cancelDrag() end
            end)
        end
        ghost.icon:SetTexture(L.BY_ID[id][4]);ghost.text:SetText(L.BY_ID[id][2])
        return ghost
    end
    bindDrag=function(button,id)
        if not drag then return end
        button:RegisterForDrag("LeftButton")
        button:SetScript("OnDragStart",function()
            cancelDrag()
            Select(id)
            source,origin,heldSurface,dragStart=id,button,target,Snapshot(target)
            local art=Ghost(id)
            art:EnableKeyboard(true)
            drag.Start({src=id,ghost=art,ghostOffset={12,-12},
                find=function()
                    if heldSurface~=target or not SameSnapshot(dragStart,Snapshot(target)) or not w:IsVisible() then return end
                    return findDestination(id)
                end,
                hover=function(destination) if showDestination then showDestination(destination) end end,
                drop=function(component,destination)
                    local valid=heldSurface==target and SameSnapshot(dragStart,Snapshot(target))
                    ClearGhost()
                    if valid then MoveTo(component,destination) end
                end,
                cancel=ClearGhost,
            })
        end)
        button:SetScript("OnDragStop",function()
            if origin==button and source and not reviewDrag then drag.Stop();ClearGhost() end
        end)
    end
    w:HookScript("OnHide",cancelDrag)
    local function Drop(parent, title, x, y, available, values, getter, changed)
        U.Text(parent, title, "supporting", x, y, available)
        local b = C.Dropdown(w.ctx, parent, available, values, getter(), changed, {height = 29})
        U.Place(b, parent, x, y + 20, available, 29)
        sync[#sync + 1] = function() b:SetValue(getter()) end
        return b
    end
    local function Check(parent, title, x, y, available, getter, changed)
        local b = C.Check(w.ctx, parent, title, getter(), changed)
        U.Place(b, parent, x, y, available, 28)
        sync[#sync + 1] = function() b:SetValue(getter()) end
        return b
    end
    local function Slider(parent, title, x, y, available, lo, hi, getter, changed, unit)
        U.Text(parent, title, "supporting", x, y, available)
        local b = C.NumericSlider(w.ctx, parent, available, lo, hi, 1, getter(), changed, nil, unit)
        U.Place(b, parent, x, y + 20, available, 30)
        sync[#sync + 1] = function() b:SetValue(getter()) end
    end
    Drop(w, "Tracker surface", 0, 40, left, {{label="In-game tracker",value="floating"}, {label="Data Broker",value="broker"}}, function() return target end,
        function(v) cancelDrag(); target = v; pan=nil; refresh() end)
    Drop(w, "Sample run", mx, 40, middle, L.SAMPLE_STAGES, function() return stage end, function(v) stage = v; refresh() end)
    U.Button(w, "Tracker appearance", rx, 60, right, function() U.Go("adventureTrackerLook") end)
    local collection = U.Panel(w, 0, 105, left, 525)
    U.Section(collection, "Elements", 12, 11, left - 24)
    local scroll, body = C.Scroll(w.ctx, collection)
    U.Place(scroll, collection, 6, 44, left - 26, 443)
    local rows, y, previous = {}, 0, nil
    for _, spec in ipairs(L.COMPONENTS) do
        if spec[3] ~= previous then
            U.Text(body, spec[3], "supporting", 9, y + 4, left - 44)
            y, previous = y + 25, spec[3]
        end
        local id = spec[1]
        local row = CreateFrame("Button", nil, body)
        U.Place(row, body, 0, y, left - 26, 34)
        local skin = C.RowState(w.ctx, row)
        local grip=C.DragHandle(w.ctx,row,24);grip:SetPoint("LEFT",2,0)
        bindDrag(grip,id)
        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(19, 19); icon:SetPoint("LEFT", 29, 0); icon:SetTexture(spec[4])
        local label = U.Text(row, spec[2], "body", 54, 5, left - 94)
        label:SetMaxLines(2)
        local marker = U.Text(row, "", "supporting", left - 46, 6, 24)
        row:SetScript("OnClick", function() Select(id) end)
        bindDrag(row,id)
        rows[id] = {skin=skin, marker=marker, label=label}
        y = y + 35
    end
    body:SetHeight(y)
    local count = U.Text(collection, "", "supporting", 12, 495, left - 24)
    local center = U.Panel(w, mx, 105, middle, 525)
    U.Section(center, "Live tracker preview", 12, 11, middle - 24)
    local zoomLabel = U.Text(center, "", "supporting", 12, 44, middle-210)
    local function SetZoom(value) zoom = value; pan=nil; refresh() end
    local fitButton = U.Button(center, "Fit", middle-292, 37, 51, function() SetZoom(1) end, "secondary", 27)
    local actualButton = U.Button(center, "Actual", middle-236, 37, 80, function() SetZoom(0) end, "secondary", 27)
    U.Button(center, "-", middle-151, 37, 32, function() SetZoom(math.max(1, zoom-.25)) end, "secondary", 27)
    U.Button(center, "+", middle-115, 37, 32, function() SetZoom(math.min(2.5, zoom+.25)) end, "secondary", 27)
    local detailButton = U.Button(center, "Detail", middle-79, 37, 67, function() SetZoom(1.75) end, "secondary", 27)
    local viewport = U.Panel(center, 12, 72, middle - 24, 300, "worked_iron")
    viewport:SetClipsChildren(true)
    for i = 1, 7 do
        local line = C.Fill(w.ctx, viewport, "separator", .16, "ARTWORK")
        line:ClearAllPoints(); line:SetPoint("TOPLEFT", (middle-24)*i/8, -3); line:SetPoint("BOTTOMLEFT", (middle-24)*i/8, 3); line:SetWidth(1)
    end
    for i = 1, 5 do
        local line = C.Fill(w.ctx, viewport, "separator", .16, "ARTWORK")
        line:ClearAllPoints(); line:SetPoint("TOPLEFT", 3, -50*i); line:SetPoint("TOPRIGHT", -3, -50*i); line:SetHeight(1)
    end
    local paint,hits,getPan,showPaint=Sample(w,viewport,middle-24,300,Select,nil,bindDrag)
    local brokerText=U.Text(viewport,"","body",24,0,middle-72)
    brokerText:ClearAllPoints(); brokerText:SetPoint("CENTER"); brokerText:SetJustifyH("CENTER")
    local hostPicker=C.Dropdown(w.ctx,center,math.min(230,middle-224),{"Painted layout","Standard text","Inline icons"},hostKind,function(value)
        hostKind=value; cancelDrag(); refresh()
    end)
    U.Place(hostPicker,center,middle-math.min(230,middle-224)-12,5)

    local previewHint = U.Text(center, "", "supporting", 12, 381, middle-24)
    local destinations,dropCue,shownDestination={},nil,nil
    local mark=CreateFrame("Frame",nil,viewport)
    mark:SetFrameLevel(viewport:GetFrameLevel()+60);mark:SetWidth(3)
    C.Fill(w.ctx,mark,"focus",1,"OVERLAY");mark:Hide()
    U.Text(center,"Move to row","supporting",12,421,99)
    U.Text(center,"Align element","supporting",12,459,99)
    local function Destination(x,y,bw,label,destination)
        local button=U.Button(center,label,x,y,bw,function() MoveTo(selected,destination) end,"secondary",28)
        destination.button=button
        destination.cue=C.FocusOutline(w.ctx,button,"Controls/button_neutral")
        destinations[#destinations+1]=destination
        return button
    end
    local area=middle-125
    for i=1,4 do
        local bw=(area-15)/4
        Destination(113+(i-1)*(bw+5),416,bw,tostring(i),{kind="row",row=i})
    end
    for i,alignment in ipairs(L.ALIGN) do
        local bw=(area-10)/3
        Destination(113+(i-1)*(bw+5),454,bw,alignment,{kind="align",align=alignment})
    end
    local function PreviewDestination(id,other,after)
        local index,part=L.Index(layout,other)
        if not part or other==id then return end
        local before=other
        if after then
            before=nil
            for i=index+1,#layout.items do
                if layout.items[i].id~=id then before=layout.items[i].id;break end
            end
        end
        return {kind="preview",hit=hits[other],before=before,row=layout.single and 1 or part.row,align=part.align or layout.align,
            other=other,after=after}
    end
    findDestination=function(id)
        for _,destination in ipairs(destinations) do
            if destination.button:IsMouseOver() then return destination end
        end
        if not viewport:IsMouseOver() then return end
        local x=GetCursorPosition()
        for other,hit in pairs(hits) do
            if other~=id and hit:IsVisible() and hit:IsMouseOver() then
                return PreviewDestination(id,other,x/hit:GetEffectiveScale()>hit:GetLeft()+hit:GetWidth()/2)
            end
        end
    end
    showDestination=function(destination)
        if shownDestination==destination and destination~=nil then return end
        shownDestination=destination
        if ghost then ghost.text:SetTextColor(w.ctx:Color(destination and "bodyText" or "error")) end
        if dropCue then dropCue(false);dropCue=nil end
        mark:Hide()
        if destination then
            if destination.hit then
                local hit=destination.hit
                mark:ClearAllPoints()
                local edge=destination.after and "RIGHT" or "LEFT"
                mark:SetPoint("TOP",hit,"TOP"..edge,0,2)
                mark:SetPoint("BOTTOM",hit,"BOTTOM"..edge,0,-2)
                mark:Show()
            else
                dropCue=destination.cue
                if dropCue then dropCue(true) end
            end
        end
        if source then
            local action="Release over a component, row or alignment."
            if destination then
                if destination.kind=="row" then action="Drop in row "..destination.row
                elseif destination.kind=="align" then action="Drop to align "..destination.align:lower()
                else action="Drop "..(destination.after and "after " or "before ")..L.BY_ID[destination.other][2] end
            end
            previewHint:SetText(action)
        else previewHint:SetText("Drag an element onto the preview, a row or an alignment.") end
    end
    local panButtons={}
    local function Pan(dx,dy)
        if zoom==1 then return end
        if not pan then pan={getPan()} end
        pan[1]=math.max(-1,math.min(1,pan[1]+dx))
        pan[2]=math.max(-1,math.min(1,pan[2]+dy))
        refresh()
    end
    for i,command in ipairs({{"<",.5,0},{">",-.5,0},{"^",0,-.5},{"v",0,.5}}) do
        panButtons[i]=U.Button(center,command[1],middle-150+(i-1)*34,490,30,function() Pan(command[2],command[3]) end,"secondary",25)
    end
    U.Text(center,"Pan when zoomed", "supporting",12,495,middle-175)
    local presets=U.Panel(w,0,105,width,274)
    U.Section(presets,"Layout presets",12,12,width-200)
    local undo=U.Button(w,"Undo",width-158,0,70,function() cancelDrag();history.Undo(target);refresh() end,"secondary",30)
    local redo=U.Button(w,"Redo",width-82,0,70,function() cancelDrag();history.Redo(target);refresh() end,"secondary",30)
    U.Button(presets, "Copy other surface", width-178, 8, 166, function()
        local copy = L.Normalize(L.Get(target == "floating" and "broker" or "floating"))
        copy.preset = "Custom"; history.Commit(target,copy); refresh()
    end)
    local presetButtons, presetSamples, presetLabels, tileW = {}, {}, {}, (width - 44) / 3
    for i,preset in ipairs(L.PRESETS) do
        local name=preset
        local card=U.Card(presets,12+((i-1)%3)*(tileW+10),47+math.floor((i-1)/3)*110,tileW,102,function()
            local result=name=="Custom" and (layout.preset=="Custom" and layout or L.Custom(target)) or L.Preset(name)
            if result then history.Commit(target,result); pan=nil; refresh() end
        end)
        presetButtons[name]=card
        local art=CreateFrame("Frame",nil,card)
        U.Place(art,card,8,8,tileW-16,67)
        presetSamples[name]=Sample(w,art,tileW-16,67,nil,true)
        local label=U.Text(card,name,"controlLabel",8,79,tileW-16)
        label:SetJustifyH("CENTER"); presetLabels[name]=label
    end
    local inspector = U.Panel(w, rx, 105, right, 525)
    U.Section(inspector, "Selected element", 12, 11, right - 24)
    local title = U.Text(inspector, "", "sectionTitle", 12, 42, right - 24)
    local state = U.Text(inspector, "", "supporting", 12, 70, right - 24)
    local interior = CreateFrame("Frame", nil, inspector)
    U.Place(interior, inspector, 12, 104, right - 24, 368)
    local inner = right - 24
    local half = (inner - 8) / 2
    local nums, sizes, counts = {}, {}, {}
    for i = 1, 4 do nums[i] = {label="Row " .. i, value=i} end
    for _, i in ipairs({75,90,100,115,125,140}) do sizes[#sizes+1] = {label=i .. "%",value=i} end
    for i = 1, 7 do counts[i] = {label=tostring(i),value=i} end
    Drop(interior, "Row", 0, 0, half, nums, function() return Part().row end, function(v) Configure("row",v) end)
    Drop(interior, "Scale", half + 8, 0, half, sizes, function() return Part().size end, function(v) Configure("size",v) end)
    Drop(interior, "Alignment", 0, 60, inner, L.ALIGN, function() return Part().align or layout.align end, function(v) Configure("align",v) end)
    local displayControls = {}
    for i, entry in ipairs({{"visible","Visible"},{"label","Show label"},{"icon","Show icon"}}) do
        local key = entry[1]
        displayControls[key] = Check(interior, entry[2], 0, 117 + (i - 1)*32, inner, function() return Part()[key] end, function(v) Configure(key,v) end)
    end
    local countWrap = CreateFrame("Frame", nil, interior)
    U.Place(countWrap, interior, 0, 214, inner, 52)
    Drop(countWrap, "Portrait count", 0, 0, inner, counts, function() return Part().count end, function(v) Configure("count",v) end)
    local function Shift(delta)
        Save(function(value)
            local index = L.Index(value, selected)
            if not index then return false end
            for i = index + delta, delta < 0 and 1 or #value.items, delta do
                if value.single or value.items[i].row == value.items[index].row then
                    value.items[i], value.items[index] = value.items[index], value.items[i]
                    return
                end
            end
            return false
        end)
    end
    U.Button(interior, "Move earlier", 0, 275, half, function() Shift(-1) end)
    U.Button(interior, "Move later", half+8, 275, half, function() Shift(1) end)
    local membership = U.Button(inspector, "", 12, 479, inner, function()
        Save(function(value)
            local index = L.Index(value, selected)
            if index then table.remove(value.items,index)
            else return L.Move(value,selected,nil,value.items[#value.items] and value.items[#value.items].row or 1) end
        end)
    end)
    local absent = U.Text(inspector, "Add this element to configure it in the tracker.", "body", 12, 115, inner)
    local options = U.Panel(w, 0, 105, width, 258)
    U.Section(options, "Layout & visibility", 12, 12, width - 24)
    local col = (width - 56)/3
    local function Key(suffix) return (target == "floating" and "tracker" or "trackerBroker") .. suffix end
    local function SetOption(key,value) if not S.reviewPrivacy and (not R.Profiles or R.Profiles.Available()) then Store.Set(key,value) end; refresh() end
    Slider(options,"Scale",12,49,col,60,160,function() return math.floor(Store.Get(Key("Scale"))*100+.5) end,function(v) SetOption(Key("Scale"),v/100) end,"%")
    Slider(options,"Opacity",12,119,col,0,100,function() return Store.Get(Key("Opacity")) end,function(v) SetOption(Key("Opacity"),v) end,"%")
    Slider(options,"Element spacing",col+28,49,col,2,24,function() return layout.spacing end,function(v) Save(function(value) value.spacing=v end) end)
    Drop(options,"Alignment",col+28,119,col,L.ALIGN,function() return layout.align end,function(v) Save(function(value) value.align=v end) end)
    Drop(options,"Layout flow",col+28,187,col,{"Horizontal","Multiple rows"},function() return layout.single and "Horizontal" or "Multiple rows" end,
        function(v) Save(function(value) value.single=v=="Horizontal" end) end)
    local floating, broker = {}, {}
    for i, pair in ipairs({{"trackerShown","Show during runs"},{"trackerHoverOnly","Show on mouseover"},{"trackerLocked","Lock in place"},
        {"trackerBrokerShown","Enable tracker feed"},{"trackerBrokerOutside","Show outside runs"},{"trackerBrokerRich","Rich broker details"}}) do
        local key = pair[1]
        local b = Check(options,pair[2],2*col+44,49+((i-1)%3)*35,col,function() return Store.Get(key) end,function(v) SetOption(key,v) end)
        local group = i <= 3 and floating or broker
        group[#group+1] = b
    end
    local editorView,strip="canvas",nil
    local function SetView(key)
        if key~="canvas" and key~="presets" and key~="visibility" then return false end
        if editorView~=key then cancelDrag() end
        editorView=key
        collection:SetShown(key=="canvas");center:SetShown(key=="canvas");inspector:SetShown(key=="canvas")
        presets:SetShown(key=="presets");options:SetShown(key=="visibility")
        if strip then strip:SetValue(key) end
        if S.ReflowText then S.ReflowText() end
        return true
    end
    strip=C.Tabs(w.ctx,w,math.min(500,width-180),{{value="canvas",label="Layout"},{value="presets",label="Presets"},{value="visibility",label="Visibility & spacing"}},"canvas",SetView)
    U.Place(strip,w,0,0)
    SetView("canvas")
    w:SetHeight(640)
    refresh = function()
        layout = L.Get(target)
        local stack=history.Sync(target)
        undo:SetEnabled(#stack.undo>0);redo:SetEnabled(#stack.redo>0)
        if source and (heldSurface~=target or not SameSnapshot(dragStart,stack.current)) then cancelDrag() end
        local _, item = L.Index(layout, selected)
        for id, row in pairs(rows) do
            local index, element = L.Index(layout,id)
            row.skin:SetSelected(id == selected)
            row.marker:SetText(index and (element.visible and tostring(index) or "—") or "+")
            row.label:SetAlpha(element and (element.visible and 1 or .65) or .65)
        end
        count:SetText(#layout.items .. " elements in layout")
        for name, button in pairs(presetButtons) do
            button:SetSelected(name == layout.preset)
            local candidate = name == "Custom" and (layout.preset=="Custom" and layout or L.Custom(target)) or L.Preset(name)
            presetSamples[name](candidate or {items={},spacing=8,align="Left"}, "During run", target)
            presetLabels[name]:SetText(name == "Custom" and not candidate and "No saved custom" or name)
            button:SetEnabled(candidate ~= nil)
        end
        title:SetText(L.BY_ID[selected][2])
        state:SetText(item and ("Row " .. item.row .. (item.visible and " · Visible" or " · Hidden")) or "Available element")
        interior:SetShown(item ~= nil); absent:SetShown(item == nil)
        local textual = selected ~= "name" and selected ~= "emblem" and selected ~= "map" and selected ~= "bar" and selected ~= "portraits"
        displayControls.label:SetShown(textual)
        displayControls.icon:SetShown(textual and selected ~= "route" or selected == "name")
        countWrap:SetShown(selected == "portraits")
        if selected == "portraits" then
            U.Place(countWrap,interior,0,153,inner,52)
        end
        membership:SetLabel(item and "Remove element" or "Add element")
        for _, fn in ipairs(sync) do fn() end
        for _, check in ipairs(floating) do check:SetShown(target=="floating") end
        for _, check in ipairs(broker) do check:SetShown(target=="broker") end
        local textMode=target=="broker" and hostKind~="Painted layout"
        hostPicker:SetShown(target=="broker")
        hostPicker:SetValue(hostKind)
        brokerText:SetShown(textMode)
        showPaint(not textMode)
        if textMode then
            brokerText:SetText(A.Broker.TrackerText(layout,L.Preview(stage),hostKind=="Inline icons" and Store.Get("trackerBrokerRich")))
        else paint(layout,stage,target,selected,zoom,pan) end
        for _,button in ipairs(panButtons) do button:SetEnabled(zoom~=1 and not textMode) end
        zoomLabel:SetWidth(middle-310)
        zoomLabel:SetText(zoom==0 and "Actual scale" or (zoom==1 and "Fit to canvas" or ("%d%% of fit"):format(zoom*100)))
        actualButton:SetSelected(zoom==0)
        fitButton:SetSelected(zoom==1)
        detailButton:SetSelected(zoom==1.75)
        for _,destination in ipairs(destinations) do
            destination.button:SetSelected(item~=nil and (destination.kind=="row" and destination.row==(layout.single and 1 or item.row) or destination.kind=="align" and destination.align==(item.align or layout.align)))
        end
        if not source then previewHint:SetText(textMode and "Text host sample. Use painted layout for direct placement." or "Drag an element onto the preview, a row or an alignment.") end
    end
    U.OnRefresh(w,refresh)
    refresh()
    w.review.trackerView=SetView
    w.review.selectPortraits = function() SetView("canvas");return Select("portraits") end
    w.review.selectBossProgress = function() SetView("canvas");return Select("bosses") end
    w.review.sampleComplete = function() SetView("canvas");stage="Final boss defeated"; refresh(); return true end
    w.review.selectElement = function(id) SetView("canvas");return Select(id) end
    w.review.zoomDetail = function() SetView("canvas");SetZoom(1.75); return true end
    w.review.zoomFit = function() SetView("canvas");SetZoom(1); return true end
    w.review.zoomActual = function() SetView("canvas");SetZoom(0); return true end
    w.review.dragComponent = function(id,other,after)
        SetView("canvas")
        id=id or "bosses";other=other or "portraits"
        if not L.BY_ID[id] or not hits[other] then return false end
        cancelDrag();Select(id)
        local destination=PreviewDestination(id,other,after==true)
        if not destination or not destination.hit:IsVisible() then return false end
        source,heldSurface,dragStart,reviewDrag=id,target,Snapshot(target),true
        local art=Ghost(id);art:ClearAllPoints();art:SetPoint("BOTTOMLEFT",destination.hit,"TOPRIGHT",10,8)
        art:Show();showDestination(destination)
        return true
    end
    w.review.dragToRow = function(id,row)
        SetView("canvas")
        id=id or "bosses";row=tonumber(row) or 2
        if not L.BY_ID[id] or not destinations[row] or row<1 or row>4 then return false end
        cancelDrag();Select(id)
        source,heldSurface,dragStart,reviewDrag=id,target,Snapshot(target),true
        local destination=destinations[row]
        local art=Ghost(id);art:ClearAllPoints();art:SetPoint("BOTTOM",destination.button,"TOP",0,4)
        art:Show();showDestination(destination)
        return true
    end
    w.review.cancelDrag = function() cancelDrag();return true end
    function w:TrackerReviewDetails()
        local stack=history.Sync(target)
        return {surface=target,selected=selected,layoutSignature=stack.current.signature,
            undo=#stack.undo,redo=#stack.redo,dragging=source~=nil,source=source or "",
            ghost=ghost and ghost:IsShown() or false,insertion=mark:IsShown(),
            destination=shownDestination and (shownDestination.other or shownDestination.row or shownDestination.align) or ""}
    end
end)

S.Register("adventureTrackerLook", function(w)
    local function Preview(parent,width,height)
        local stage,selected="During run","name"
        local viewport=U.Panel(parent,0,0,width,300,"worked_iron")
        local sample=Sample(w,viewport,width,300,function(id)
            selected=id; w:SelectCombatTab("text");w:Refresh()
        end)
        local changes=C.Dropdown(w.ctx,parent,width,A.TrackerLayout.SAMPLE_STAGES,stage,function(value) stage=value;w:Refresh() end)
        U.Place(changes,parent,0,312,width,32)
        U.Button(parent,"Edit tracker layout",0,356,width,function() U.Go("adventureTracker") end,"primary",35)
        local function Paint() sample(A.TrackerLayout.Get("floating"),stage,"floating",selected) end
        U.OnRefresh(parent,Paint);Paint()
    end
    U.ConfigurationWorkspace(w,{
        previewTitle="Floating tracker · sample run",preview=Preview,previewHeight=460,
        tabs={
            Tab("frame","Frame",Group("Tracker surface","Frame")),
            Tab("text","Text",Group("Typography","Text")),
            Tab("position","Position",Group("Screen placement","Position","Layer")),
        },
    })
    w.review.selectText=function() return w:SelectCombatTab("text") end
    w.review.selectFrame=function() return w:SelectCombatTab("frame") end
end)
