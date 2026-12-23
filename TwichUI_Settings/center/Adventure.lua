local R = TwichUI
local S = R.SettingsCenter
local U, C = S.Components, R.DesignComponents
local A = R.Adventure
local K = R.SettingsKit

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

-- The run summary card as your two choices shape it, with made-up results.
local function SummarySample(parent,width,w)
    local card=U.Panel(parent,0,0,width,392,"worked_iron")
    local banner=card:CreateTexture(nil,"ARTWORK")
    U.Place(banner,card,8,8,width-16,104)
    banner:SetTexture(R.PATH..[[media\adventure\banner-deadmines.tga]])
    U.Text(card,"Run Summary","sectionTitle",18,18,width-36)
    U.Text(card,"The Deadmines","heading",18,84,width-36)
    local lines={{"Bosses defeated","6 of 6"},{"Quests progressed","3"},{"Gold looted","1g 42s"},{"Items","4"},{"Deaths","1"},{"Time","34:10"}}
    for i,line in ipairs(lines) do
        local y=124+(i-1)*30
        U.Text(card,line[1],"body",20,y,width-150)
        local value=U.Text(card,line[2],"controlLabel",width-130,y,110); value:SetJustifyH("RIGHT")
    end
    local nudge=U.Text(card,"Rate the people you ran with. Only you see it.","supporting",20,310,width-40)
    local rate=U.Button(card,"Rate group",20,344,width-40,function() end,"secondary",30)
    rate:EnableMouse(false)
    local off=U.Text(card,"The summary card is off.","supporting",20,372,width-40); off:SetJustifyH("CENTER")
    U.OnRefresh(parent,function()
        local shown=A.Store.Get("summaryShown")
        off:SetShown(not shown)
        for _,region in ipairs({card:GetRegions()}) do if region~=off then region:SetAlpha(shown and 1 or .35) end end
        rate:SetAlpha(shown and 1 or .35)
        nudge:SetShown(A.Store.Get("reviewReminder")==true)
    end)
    return card
end

local function CenterPreview(parent,width,height,w)
    local summary=SummarySample(parent,width,w)
    local tank=U.Panel(parent,0,0,width,420,"worked_iron")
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
    -- The window fills the preview's width (under 660 wide it shows a little smaller, so dragging has room)
    local SCALE=1
    local function Fit(vw,vh) return math.min((width-16)/math.max(vw,660),320/vh) end
    local grip=CreateFrame("Button",nil,tank)
    grip:SetSize(18,18); grip:SetPoint("CENTER",mapArea,"BOTTOMRIGHT",-5,5); grip:SetFrameLevel(mapArea:GetFrameLevel()+20)
    -- two strokes into the corner, the window's resize mark
    for _,size in ipairs({{12,2},{2,12}}) do
        local mark=grip:CreateTexture(nil,"OVERLAY")
        mark:SetPoint("BOTTOMRIGHT",-3,3); mark:SetSize(size[1],size[2]); mark:SetColorTexture(.82,.68,.38,1)
    end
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
        if not grip:GetScript("OnUpdate") then SCALE=Fit(sw:GetValue(),sh:GetValue()) end
        local mw,mh=math.floor(sw:GetValue()*SCALE),math.floor(sh:GetValue()*SCALE)
        U.Place(mapArea,tank,8+math.floor((width-16-mw)/2),44,mw,mh)
        U.Place(note,tank,12,52+mh,width-24); U.Place(readout,tank,12,74+mh,width-24)
        readout:SetText(("Map window %d × %d · drag the corner to resize"):format(sw:GetValue(),sh:GetValue()))
        PaintTank()
    end
    local function Clamp(v,lo,hi) return math.max(lo,math.min(hi,math.floor(v/10+.5)*10)) end
    local function Stop() grip:SetScript("OnUpdate",nil); PaintSize() end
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
    local recruiting=false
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
        if recruiting then
            local row=K.rowsById.groupFinder_recruitHealer
            local setting=row and row:GetSetting()
            badges:SetText(setting and setting:GetValue()==true and "Matches your recruit choice: Healers"
                or "Not a match: you are not asking about healers")
        else
            badges:SetText(#active>0 and table.concat(active,"  ·  ") or "Nothing extra is shown on this listing")
        end
    end
    U.OnRefresh(parent,PaintListing);PaintListing()
    local preview=U.Button(parent,"Open Group Finder preview",0,312,width,function()
        if not S.reviewPrivacy and R.GroupFinder and R.GroupFinder.Window then R.GroupFinder.Window.ShowPreview() end
    end,"primary",36)
    function w:OnPreviewTabChanged(key)
        local isGroup=key=="group" or key=="recruitment"
        summary:SetShown(key=="overview")
        tank:SetShown(key=="tank")
        listings:SetShown(isGroup);preview:SetShown(isGroup)
        recruiting=key=="recruitment";PaintListing()
    end
    w:OnPreviewTabChanged("overview")
end

local function Ids(...)
    local out={}
    for _,id in ipairs({...}) do if K.rowsById[id] then out[#out+1]=id end end
    return out
end
-- Choices a player scans by picture: the same tiles as the map's marker picker.
local function Picker(sections,ids)
    return function(parent,width,w)
        local kept={}
        for _,section in ipairs(sections) do
            local items={}
            for _,item in ipairs(section.items) do if K.rowsById[item.row] then items[#items+1]=item end end
            if #items>0 then kept[#kept+1]={label=section.label,items=items,states={"On","Off"}} end
        end
        if #kept==0 then parent:SetHeight(1); return 1 end
        return U.MarkerPicker(parent,width,w,kept)
    end
end
local function Role(row,name,art) return {row="groupFinder_"..row,label=name,art=R.PATH..[[media\groupfinder\role-]]..art..".tga",tip="Tell me when a matching listing offers this role."} end
local BADGES={{label="Show on listings",items={
    {row="adventureBadgeRecommend",label="Suggested dungeons",art=R.Icons.Path("explore",64),tip="Level-appropriate and upcoming dungeons above the list."},
    {row="adventureBadgeWishlist",label="Wishlist drops",art=R.Icons.Path("lootRolls",64),tip="A star on listings whose dungeon drops something on your wishlist."},
    {row="adventureBadgeRating",label="People you met",art=R.Icons.Path("profilesSharing",64),tip="Your private rating or shared runs beside a leader you know."},
}}}
local ROLES={{label="Tell me about",items={Role("recruitTank","Tanks","tank"),Role("recruitHealer","Healers","healer"),Role("recruitDamage","Damage","damage")}}}
local function Rows(...) return {...} end
S.Register("adventure", function(w)
    U.ConfigurationWorkspace(w,{
        previewTitle="What you see",preview=CenterPreview,previewHeight=520,previewWidth=460,
        tabs={
            {key="overview",label="After a run",groups={
                {title="Adventure Center",rows=Rows("adventureCenter",function(row) return row.kind=="button" and row:GetName()=="Adventure Center" end)},
                {title="When a run ends",rows=Rows("adventureSummaryShown","adventureReviewReminder")},
            }},
            {key="group",label="Finding groups",buildFirst=true,
                build=Picker(BADGES),ids=Ids("adventureBadgeRecommend","adventureBadgeWishlist","adventureBadgeRating"),
                groups={{title="Keep results current",rows=Rows("groupFinder_liveUpdates","groupFinder_liveInterval")}}},
            {key="recruitment",label="Recruiting",buildFirst=true,
                build=Picker(ROLES),ids=Ids("groupFinder_recruitTank","groupFinder_recruitHealer","groupFinder_recruitDamage","adventure:group-finder-preview"),
                groups={
                    {title="Find recruits",rows=Rows("groupFinder_recruitAlerts","groupFinder_recruitSound")},
                    {title="How a match stands out",rows=Rows("groupFinder_recruitHighlight","groupFinder_recruitPrioritize","groupFinder_recruitMotion")},
                }},
            {key="tank",label="Dungeon map",groups={
                {title="Guidance",rows=Rows("adventure:dungeon-routes","routeAutoProgress","routeMapFollowFloor","routeMapFollow")},
                {title="Look",rows=Rows("routeMapScale","routeMapOpacity","routeMapWidth","routeMapHeight")},
                {title="When you are not using it",rows=Rows("routeMapLocked","routeMapFade","routeMapFadeDelay")},
            }},
        },
    })
end)
