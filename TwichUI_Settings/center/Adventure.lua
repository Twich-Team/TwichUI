local R = TwichUI
local S = R.SettingsCenter
local U, C = S.Components, R.DesignComponents
local A = R.Adventure
local K = R.SettingsKit

local function Fields(parent, ids, x, y, width)
    for _, id in ipairs(ids) do
        local _, h = U.Field(parent, id, x, y, width)
        y = y + (h or 36) + 6
    end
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

-- The same elements re-wrapped into short rows, so a wide one-row tracker can be read.
local function Magnified(layout)
    local copy = A.TrackerLayout.Normalize(layout)
    local row, used = 1, 0
    for _, part in ipairs(copy.items) do
        if part.visible then
            local weight = part.id == "portraits" and 4 or part.id == "route" and 6 or part.id == "name" and 2 or 1
            if used > 0 and used + weight > 6 and row < 4 then row, used = row + 1, 0 end
            part.row, part.align, used = row, "Left", used + weight
        end
    end
    copy.align, copy.single = "Left", false
    return copy
end

-- Route dungeons with drawn paths, shown on their native floor. Read only.
local ROUTE_SAMPLES = { 389, 36, 34, 209 }
local function RouteSamples()
    local out = {}
    local maps = R.MapExploreData and R.MapExploreData.dungeons
    if not (A.Content and A.RouteData and maps) then return out end
    for _, id in ipairs(ROUTE_SAMPLES) do
        local inst = A.Content.Instance(id)
        local plan = inst and A.RouteData.Get(inst)
        for _, floor in ipairs(plan and not plan.textOnly and maps[id] and maps[id].floors or {}) do
            if floor[1] == plan.floors[1] and type(floor[3]) == "table" then
                out[#out + 1] = { label = inst.name or plan.title, value = #out + 1, plan = plan, floor = floor }
                break
            end
        end
    end
    return out
end

local function RouteMap(parent, width, height)
    local canvas = CreateFrame("Frame", nil, parent)
    local over = CreateFrame("Frame", nil, canvas)
    over:SetAllPoints()
    local painter = R.NavPaint and R.NavPaint.New(over)
    local tiles, shown = {}, nil
    local function Show(sample, opacity)
        local floor = sample.floor
        -- the area is the shape of the map window, so it is fitted again when the window's size changes
        local areaW, areaH = parent:GetSize()
        if areaW > 0 and areaH > 0 then width, height = areaW, areaH end
        if shown ~= sample then
            shown = sample
            local w, h, tw, th = floor[4] or 1002, floor[5] or 668, floor[6] or 256, floor[7] or 256
            local left, top, right, bottom = 0, 0, w, h
            if floor[8] then left, top, right, bottom = unpack(floor[8]) end
            local cw, ch = right - left, bottom - top
            local fit = math.min(width / cw, height / ch)
            canvas:SetSize(cw, ch)
            canvas:ClearAllPoints(); canvas:SetPoint("CENTER", parent, "CENTER")
            over:SetFrameLevel(canvas:GetFrameLevel() + 3)
            local columns = math.ceil(w / tw)
            for i, file in ipairs(floor[3]) do
                local tex = tiles[i] or canvas:CreateTexture(nil, "ARTWORK")
                tiles[i] = tex
                local piece = floor.pieces and floor.pieces[i]
                tex:ClearAllPoints()
                if piece and A.Journal then
                    local x, y, pw, ph = unpack(piece)
                    tex:SetPoint("TOPLEFT", x, -y); tex:SetSize(pw, ph)
                    A.Journal.PaintMapPiece(tex, file, piece)
                    tex:Show()
                else
                    local x, y = (i - 1) % columns * tw, math.floor((i - 1) / columns) * th
                    local x0, y0 = math.max(x, left), math.max(y, top)
                    local x1, y1 = math.min(x + tw, right), math.min(y + th, bottom)
                    local visible = file ~= 0 and x1 > x0 and y1 > y0
                    if visible then
                        tex:SetPoint("TOPLEFT", canvas, "TOPLEFT", x0 - left, top - y0); tex:SetSize(x1 - x0, y1 - y0)
                        tex:SetTexture(file)
                        tex:SetTexCoord((x0 - x) / tw, (x1 - x) / tw, (y0 - y) / th, (y1 - y) / th)
                    end
                    tex:SetShown(visible)
                end
            end
            for i = #floor[3] + 1, #tiles do tiles[i]:Hide() end
            if painter then
                painter:Begin()
                local px, py
                for _, step in ipairs(sample.plan.steps) do
                    if step.floor == floor[1] and step.pin then
                        local points = {}
                        for _, bend in ipairs(step.via or {}) do points[#points + 1] = bend end
                        points[#points + 1] = step.pin
                        for _, point in ipairs(points) do
                            local x, y = point[1] * cw, -point[2] * ch
                            if px then painter:Line(px, py, x, y, .96, .72, .28, .95, 2.5 / fit) end
                            px, py = x, y
                        end
                        painter:Dot(px, py, (step.kind == "boss" and 11 or 6) / fit,
                            step.kind == "boss" and .86 or .98, step.kind == "boss" and .34 or .86, .24, 1)
                    end
                end
                painter:End()
            end
        end
        local cw, ch = canvas:GetSize()
        if cw > 0 then canvas:SetScale(math.min(width / cw, height / ch)) end
        for _, tex in ipairs(tiles) do tex:SetAlpha(opacity) end
    end
    return Show
end

local function CenterPreview(parent,width,height,w)
    local tracker=U.Panel(parent,0,0,width,120,"worked_iron")
    local sample=S.TrackerSample(w,tracker,width,120)
    local caption=U.Text(parent,"Magnified · same elements, wrapped here for reading","supporting",0,128,width)
    local close=U.Panel(parent,0,150,width,234,"worked_iron")
    local magnified=S.TrackerSample(w,close,width,234)
    local function PaintTracker()
        local layout=A.TrackerLayout.Get("floating")
        sample:Paint(layout,"During run","floating")
        magnified:Paint(Magnified(layout),"During run","floating")
    end
    U.OnRefresh(parent,PaintTracker);PaintTracker()
    local edit=U.Button(parent,"Dungeon Tracker",0,396,width,function() U.Go("adventureTracker") end,"primary",36)
    local tank=U.Panel(parent,0,0,width,390,"worked_iron")
    local choices=RouteSamples()
    local chosen=1
    local mapArea=CreateFrame("Frame",nil,tank)
    U.Place(mapArea,tank,8,44,width-16,300)
    mapArea:SetClipsChildren(true)   -- a route's lines stay on its map
    local note=U.Text(tank,"","supporting",12,350,width-24)
    local showRoute=RouteMap(mapArea,width-16,300)
    local function PaintTank()
        local example=choices[chosen]
        if example then
            showRoute(example,A.Store.Get("routeMapOpacity")/100)
            note:SetText("Example TwichUI route · "..example.plan.title)
        else note:SetText("No drawn route map is available on this client.") end
        tank:SetAlpha(A.Store.Get("routeMapFade") and .88 or 1)
    end
    if #choices>0 then
        local picker=C.Dropdown(w.ctx,tank,width-24,choices,chosen,function(value) chosen=value;PaintTank() end)
        U.Place(picker,tank,12,8,width-24,30)
    end
    U.OnRefresh(parent,PaintTank);PaintTank()
    -- The preview takes the map window's shape, and its corner is dragged as the window's own is. It writes the
    -- same two settings as the Map width and Map height rows, which stay for exact numbers and keyboard use.
    local SCALE=math.min((width-16)/960,300/800)
    local grip=CreateFrame("Button",nil,tank)
    grip:SetSize(18,18); grip:SetPoint("CENTER",mapArea,"BOTTOMRIGHT",-5,5); grip:SetFrameLevel(mapArea:GetFrameLevel()+20)
    local mark=grip:CreateTexture(nil,"OVERLAY")
    mark:SetPoint("CENTER"); mark:SetSize(10,10); mark:SetColorTexture(.82,.68,.38,1)
    for _,edge in ipairs({{"TOPLEFT","TOPRIGHT"},{"BOTTOMLEFT","BOTTOMRIGHT"},{"TOPLEFT","BOTTOMLEFT"},{"TOPRIGHT","BOTTOMRIGHT"}}) do
        local line=mapArea:CreateTexture(nil,"OVERLAY"); line:SetColorTexture(.82,.68,.38,.7)
        line:SetPoint(edge[1]); line:SetPoint(edge[2]); line:SetSize(1,1)
    end
    local readout=U.Text(tank,"","supporting",12,372,width-24)
    local function Pair()
        local rw,rh=K.rowsById.routeMapWidth,K.rowsById.routeMapHeight
        return rw and rw:GetSetting(),rh and rh:GetSetting(),rw and rw:Enabled()
    end
    local function PaintSize()
        local sw,sh=Pair(); if not sw or not sh then grip:Hide(); return end
        local mw,mh=sw:GetValue()*SCALE,sh:GetValue()*SCALE
        U.Place(mapArea,tank,8+math.floor((width-16-mw)/2),44,mw,mh)
        readout:SetText(("Map window %d × %d · drag the corner to resize"):format(sw:GetValue(),sh:GetValue()))
        PaintTank()
    end
    local function Clamp(v,lo,hi) return math.max(lo,math.min(hi,math.floor(v/10+.5)*10)) end
    local function Stop() grip:SetScript("OnUpdate",nil) end
    grip:SetScript("OnMouseDown",function()
        local sw,sh,on=Pair(); if not sw or not sh or not on then return end
        local x,y=GetCursorPosition(); local w0,h0=sw:GetValue(),sh:GetValue()
        grip:SetScript("OnUpdate",function()
            -- the map is centred, so its corner moves half as far as the width changes
            local cx,cy=GetCursorPosition(); local zoom=tank:GetEffectiveScale()*SCALE
            local nw,nh=Clamp(w0+2*(cx-x)/zoom,480,960),Clamp(h0-(cy-y)/zoom,340,800)
            if nw~=sw:GetValue() then sw:SetValue(nw) end
            if nh~=sh:GetValue() then sh:SetValue(nh) end
            PaintSize()
        end)
    end)
    grip:SetScript("OnMouseUp",Stop); grip:SetScript("OnHide",Stop)
    R.Interact.Tip(grip,"Map window size","Drag to resize. Exact numbers are in the Map width and Map height rows.")
    U.OnRefresh(parent,PaintSize); PaintSize()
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
        tracker:SetShown(isTracker);edit:SetShown(isTracker)
        caption:SetShown(isTracker);close:SetShown(isTracker)
        tank:SetShown(isTank)
        listings:SetShown(isGroup);preview:SetShown(key=="group")
    end
    w:OnPreviewTabChanged("overview")
end

S.Register("adventure", function(w)
    U.ConfigurationWorkspace(w,{
        previewTitle="Gameplay preview",preview=CenterPreview,previewHeight=520,
        tabs={
            Tab("overview","Overview",Group("Adventure Center","Adventure Center"),Group("After a run","After a run")),
            Tab("group","Group Finder",Group("Listing suggestions","Group Finder")),
            Tab("recruitment","Recruitment",Group("Matching recruits","Recruitment alerts"),Group("Notifications and samples","Sounds","Preview listings")),
            Tab("tank","Tank Assist",Group("Guidance","Tank Assist"),Group("Map appearance","Dungeon map appearance")),
        },
    })
end)
