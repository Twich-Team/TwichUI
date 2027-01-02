-- Map and combat workspaces. Settings are routed through their canonical row
-- descriptors; examples have their own frames and never acquire live units.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local function Register(key, spec)
    S.Register(key, function(w) U.Workspace(w, spec) end)
end

-- Select an appearance part either on the sample or from the inspector.
-- Keep every canonical control on a stable, searchable tab, including resets.
local function Studio(key,spec)
    S.Register(key,function(w)
        local page=K.pages[key]; w.hasWorkspace=true
        local width=w.width
        local left=math.floor((width-14)*.56)
        local right=width-left-14
        local top=0
        local used={}
        for _,id in ipairs(spec.claimed or {}) do used[id]=true end
        local function Add(parent,id,x,y,fw)
            if not K.rowsById[id] or used[id] then return 0 end
            local f,h=U.Field(parent,id,x,y,fw)
            if f then used[id]=true; return h+7,f end
            return 0
        end
        for i,id in ipairs(spec.quick or {}) do
            local fw=(width-12*(#spec.quick-1))/#spec.quick
            Add(w,id,(i-1)*(fw+12),4,fw)
            top=48
        end
        if page.children and #page.children>0 then
            local bw=math.min(200,(width-12*(#page.children-1))/#page.children)
            for i,child in ipairs(page.children) do
                local route=child.key
                U.Button(w,child.nav or child.name,(i-1)*(bw+12),top,bw,function() U.Go(route) end)
            end
            top=top+43
        end
        local canvas=U.Panel(w,0,top,left,372)
        U.Section(canvas,spec.previewTitle or "Preview",14,12,left-28)
        local viewport=U.Panel(canvas,12,45,left-24,314,"worked_iron")
        local inspector=U.Panel(w,left+14,top,right,372)
        local heading=U.Section(inspector,"Appearance inspector",14,12,right-28)
        local tabs,byId={},{}
        local note=U.Text(inspector,"These frames fit the portrait by themselves. There is nothing to adjust.","supporting",14,46,right-28)
        local all={}
        for _,group in ipairs(type(spec.groups)=="function" and spec.groups() or spec.groups or {}) do
            local tab={title=group.title,rows={}}
            for _,id in ipairs(group.rows) do
                if type(id)=="string" and id:sub(1,1)~="~" then tab.rows[#tab.rows+1]=id
                else
                    for _,row in ipairs(page.rows) do
                        if type(id)=="function" and id(row) or type(id)=="string" and row.id:lower():find(id:sub(2):lower(),1,true) then
                            tab.rows[#tab.rows+1]=row.id
                        end
                    end
                end
            end
            all[#all+1]=tab
        end
        local tabUsed={}
        for _,tab in ipairs(all) do for _,id in ipairs(tab.rows) do tabUsed[id]=true end end
        local extra={title="More settings",rows={}}
        for _,row in ipairs(page.rows) do
            if not used[row.id] and not tabUsed[row.id] and ({checkbox=true,dropdown=true,slider=true,swatch=true,button=true,status=true,link=true})[row.kind] then
                extra.rows[#extra.rows+1]=row.id
            end
        end
        if #extra.rows>0 then all[#all+1]=extra end
        local active=1
        local collection,bodyY
        local function Layout()
            local shown={}
            for i,t in ipairs(tabs) do
                for _,entry in ipairs(t.fields) do if entry.row:Shown() then shown[#shown+1]=i; break end end
            end
            local activeShown=false
            for _,i in ipairs(shown) do if i==active then activeShown=true end end
            if not activeShown then active=shown[1] or active end
            local each=(right-28-(#shown-1)*6)/math.max(1,#shown)
            for _,t in ipairs(tabs) do t.button:Hide() end
            for n,i in ipairs(shown) do
                local button=tabs[i].button
                U.Place(button,inspector,14+(n-1)*(each+6),42,each,30); button:Show()
            end
            note:SetShown(#shown==0)
            local tab=tabs[active]
            local y=0
            for i,t in ipairs(tabs) do
                t.button:SetSelected(i==active)
                if t.body then t.body:SetShown(i==active) end
            end
            if tab then
                for _,entry in ipairs(tab.fields) do
                    local visible=entry.row:Shown()
                    entry.frame:SetShown(visible)
                    if visible then U.Place(entry.frame,tab.body,0,y); y=y+entry.height end
                end
                tab.body:SetHeight(math.max(1,y))
            end
            -- With nothing to adjust, the artwork choices take the inspector's place instead of leaving it empty.
            local inside=false
            if spec.inlineCollection and collection then
                inside=true
                for _,t in ipairs(tabs) do
                    for _,entry in ipairs(t.fields) do if entry.row:Shown() and entry.row.kind~="status" then inside=false end end
                end
                collection:SetParent(inside and inspector or w)
                collection:SetWidth(inside and right-28 or width)
                collection:SetFrameLevel((inside and inspector or w):GetFrameLevel()+3)
                heading:SetShown(not inside)
                if not inside then collection:Redraw() end
            end
            if inside then
                for _,t in ipairs(tabs) do t.button:Hide() end
                note:Hide()
                U.Place(collection,inspector,14,12)
                collection:Redraw()
                local under=12+collection:GetHeight()+12
                if tab then U.Place(tab.body,inspector,14,under,right-28) end
                inspector:SetHeight(math.max(372,under+y+14))
                canvas:SetHeight(372)
                w:SetHeight(top+inspector:GetHeight()+12)
                return
            end
            if tab then U.Place(tab.body,inspector,14,bodyY,right-28) end
            local panelH=math.max(372,(bodyY or 118)+y+14)
            inspector:SetHeight(panelH)
            local bottom=top+panelH+12
            if collection then U.Place(collection,w,0,bottom); bottom=bottom+collection:GetHeight()+12 end
            w:SetHeight(bottom)
        end
        local function Select(i)
            if not tabs[i] then return false end
            active=i; Layout(); return true
        end
        for i,tab in ipairs(all) do
            local fields={}
            local body=CreateFrame("Frame",nil,inspector)
            U.Place(body,inspector,14,118,right-28,1)
            for _,id in ipairs(tab.rows) do
                local h,f=Add(body,id,0,0,right-28)
                if f then
                    byId[id]=#tabs+1
                    fields[#fields+1]={frame=f,row=K.rowsById[id],height=h}
                end
            end
            if #fields>0 then
                local n=#tabs+1
                local button=U.Button(inspector,tab.title,14,42,100,function() Select(n) end,"secondary",30)
                tabs[n]={body=body,fields=fields,button=button}
            end
        end
        bodyY=84
        for _,tab in ipairs(tabs) do U.Place(tab.body,inspector,14,bodyY,right-28) end
        w.hasAppearanceInspector=true
        w.selectRow=function(id) if byId[id] then Select(byId[id]) end end
        w.review.selectInspector=function(i) return Select(tonumber(i) or 1) end
        spec.preview(viewport,left-24,314,w)
        if spec.collection then
            collection=CreateFrame("Frame",nil,w); collection:SetSize(width,1)
            spec.collection(collection,width,w)
        end
        U.OnRefresh(w,Layout); Layout()
    end)
end

-- The places as they read on the map: the real marker art at the chosen size and opacity, over the world map's own
-- card painting. Clicking a kind turns it off or on; nothing here opens or moves the map.
local function PlacesPreview(parent, width, height, w)
    local MXP = R.MapExplorePrefs
    if not MXP then return end
    local art = U.ZoneArt(parent, width, height - 26, 1415)   -- the Eastern Kingdoms sheet; the caption sits under it
    local layer = CreateFrame("Frame", nil, parent)
    layer:SetAllPoints(); layer:SetFrameLevel(art:GetFrameLevel() + 10)
    local note = U.Text(parent, "", "supporting", 4, height - 18, width - 8)
    note:SetJustifyH("CENTER")
    local places = {
        { "mapExploreDungeons", "dungeons", "dungeon", "Dungeon", .20, .30 },
        { "mapExploreDungeons", "dungeons", "raid", "Raid", .50, .22 },
        { "mapExploreCaves", "caves", "cave", "Cave", .78, .36 },
        { "mapExploreTravel", "travel", "boat", "Boat", .34, .62 },
        { "mapExploreTravel", "travel", "zeppelin", "Zeppelin", .66, .64 },
    }
    for _, place in ipairs(places) do
        local id, pref, kind, name, u, v = unpack(place)
        local hit = CreateFrame("Button", nil, layer)
        hit:SetPoint("CENTER", parent, "TOPLEFT", u * width, -v * height); hit:SetSize(44, 44)
        hit.icon = hit:CreateTexture(nil, "ARTWORK")
        hit.icon:SetPoint("CENTER"); hit.icon:SetSize(32, 32); hit.icon:SetTexture(R.MapPlaces.Art(kind))
        hit.label = U.Text(hit, name, "controlLabel", -28, 42, 100); hit.label:SetJustifyH("CENTER")
        hit.label:SetShadowColor(0, 0, 0, 1); hit.label:SetShadowOffset(1, -1)
        hit:SetScript("OnClick", function()
            local row = K.rowsById[id]
            local setting = row and row:GetSetting()
            if setting and row:Enabled() then setting:SetValue(not setting:GetValue()); w:Refresh() end
        end)
        R.Interact.Tip(hit, name, "Click to show or hide this kind of place.")
        U.OnRefresh(parent, function()
            local shown = MXP.Get(pref)
            local size = 30 * MXP.Get("iconSize") / 100
            hit.icon:SetSize(size, size)
            hit.icon:SetDesaturated(not shown)
            hit.icon:SetAlpha(shown and MXP.Get("iconOpacity") / 100 or .3)
            hit.label:SetShown(shown and MXP.Get("labels"))
            note:SetText(R:Enabled("mapExplore") and "An example, not your map." or "An example. Map exploration is off, so none of these show yet.")
        end)
    end
end

-- How the two halves of the map choices look: explored ground beside unexplored ground, and the zoom buttons.
local function ZoomPreview(parent, width, height, w)
    local MXP = R.MapExplorePrefs
    if not MXP then return end
    -- the captions sit under the map, so the map stage carries only what the game would show
    local stage = parent
    height = height - 24
    local art = U.ZoneArt(parent, width, height)
    local half = math.floor(width * .45)
    -- the unexplored sheet at the same size and place as the explored one, clipped to the right
    local window = CreateFrame("Frame", nil, parent)
    window:SetPoint("TOPRIGHT"); window:SetSize(half, height)
    window:SetClipsChildren(true); window:SetFrameLevel(art:GetFrameLevel() + 3)
    local bare = U.ZoneArt(window, width, height, 1429, true)
    bare:ClearAllPoints(); bare:SetPoint("TOPRIGHT", window, "TOPRIGHT")
    local top = CreateFrame("Frame", nil, parent)
    top:SetAllPoints(); top:SetFrameLevel(window:GetFrameLevel() + 10)
    local veil = top:CreateTexture(nil, "BACKGROUND")
    veil:SetPoint("TOPRIGHT"); veil:SetSize(half, height)
    parent = top
    -- Elwynn's places by name, where they sit on its map: the example still reads as a zone if the client gives
    -- no explored pieces, and the names stop where "Hidden" stops the ground.
    local scale = math.max(width / 1002, height / 668)
    local names = {}
    for _, place in ipairs({ { "Stormwind", .27, .34 }, { "Northshire", .49, .41 }, { "Goldshire", .42, .65 },
        { "Tower of Azora", .65, .69 }, { "Eastvale", .82, .65 } }) do
        local name = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
        local x = width / 2 + (place[2] - .5) * 1002 * scale
        name:SetPoint("CENTER", parent, "TOPLEFT", x, -(height / 2 + (place[3] - .5) * 668 * scale))
        name:SetText(place[1])
        names[#names + 1] = { text = name, x = x }
    end
    local side = U.Text(stage, "", "caption", math.floor(width / 2), height + 8, math.floor(width / 2) - 4)
    side:SetJustifyH("RIGHT")
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetPoint("TOPRIGHT", -10, -(height - 36)); bar:SetSize(214, 26)
    for i, text in ipairs({ "+", "-", "World", "Back" }) do
        local b = U.Button(bar, text, ({ 0, 30, 60, 124 })[i], 0, ({ 28, 28, 62, 56 })[i], function() end, "secondary", 26)
        b:EnableMouse(false)
    end
    local zoom = U.Text(stage, "", "caption", 4, height + 8, 160)
    local cycle = CreateFrame("Button", nil, parent)
    cycle:SetAllPoints(veil)
    cycle:SetScript("OnClick", function()
        local row = K.rowsById.mapExploreUnexplored
        local setting = row and row:GetSetting()
        if not setting or not row:Enabled() then return end
        local choices = MXP.UNEXPLORED
        for i, choice in ipairs(choices) do
            if choice[1] == setting:GetValue() then setting:SetValue(choices[i % #choices + 1][1]); break end
        end
        w:Refresh()
    end)
    R.Interact.Tip(cycle, "Unexplored ground", "Click to try the next choice.")
    U.OnRefresh(parent, function()
        local choice = MXP.Get("unexplored")
        local label = ""
        for _, entry in ipairs(MXP.UNEXPLORED) do if entry[1] == choice then label = entry[2] end end
        veil:SetColorTexture(0, 0, 0, choice == "dim" and .55 or 0)
        -- hidden ground is the parchment sheet itself; shown and dimmed ground keeps the explored pieces
        window:SetShown(choice == "hide" or choice == "hidden")
        for _, name in ipairs(names) do name.text:SetShown(not window:IsShown() or name.x < width - half) end
        side:SetText("Unexplored: " .. label)
        bar:SetShown(MXP.Get("controls"))
        zoom:SetText(("Up to %dx zoom"):format(MXP.Get("maxZoom")))
    end)
end

Register("worldMap", {
    intro = "Experimental seamless map exploration. Switch it off to restore the game's world map.",
    quick = { "mapExplore", "worldMap:status", "mapExploreMaxZoom" },
    groups = {
        { title = "Control zoom and movement", rows = { "mapExploreWheelStep", "mapExploreSmooth", "mapExploreControls", "worldMap:current-view" } },
        { title = "Reveal terrain", rows = { "mapExploreUnexplored", "mapExploreDetail", "mapExploreDetailStrength", "~reset map exploration" } },
    },
    previewTitle = "Example", previewHeight = 340, preview = ZoomPreview,
})
Register("worldMapPlaces", {
    intro = "Choose the built-in places to explore. Clicking a marker on the real map inspects its destination.",
    quick = { "mapExploreDungeons", "mapExploreCaves", "mapExploreTravel" },
    groups = {
        { title = "Recognize a place at a glance", rows = { "mapExploreLabels", "mapExploreIconSize", "mapExploreIconOpacity" } },
        { title = "Use the map", rows = { "worldMapPlaces:map-exploration", "~worldMapPlaces:built-in-coverage", "worldMapPlaces:inspect-a-place", "worldMapPlaces:pin-or-navigate", "worldMapPlaces:cave-markers" } },
    },
    previewTitle = "Places on the map", previewHeight = 340, preview = PlacesPreview,
})

-- Which sample enemy a design is judged on.
local function EnemyOf(id)
    return id:match("^boss") and "boss" or id:match("^elite") and "elite" or "rare"
end
local function TargetPreview(parent, width, height, w)
    local TA, D = R.TargetArt, R.TargetArtDisplay
    parent:SetClipsChildren(true)
    local sample = U.UnitFrameSample(parent, "RIGHT")
    sample:SetFrameLevel(parent:GetFrameLevel() + 3)   -- room for artwork that draws behind it
    sample:SetPoint("CENTER")
    local holder = CreateFrame("Frame", nil, sample)
    holder:SetAllPoints()
    local art = holder:CreateTexture(nil, "OVERLAY")
    local caption = U.Text(parent, "", "caption", 12, 10, width - 24)
    caption:SetJustifyH("CENTER")
    local live = U.Button(parent, "On my target", width - 152, height - 40, 140, function()
        if D.PreviewActive() then D.PreviewStop() else D.PreviewStart() end
        w:Refresh()
    end)
    local hit = CreateFrame("Button", nil, sample)
    hit:SetAllPoints(sample.portrait); hit:SetFrameLevel(sample:GetFrameLevel() + 9)
    hit:SetScript("OnClick", function() w.selectRow("targetArtTuneX") end)
    R.Interact.Tip(hit, "Decorated target", "Click to adjust the selected artwork.")
    U.OnRefresh(parent, function()
        local modern = TA.Get("style") == "modern"
        local id = D.PreviewArt()
        if modern and not TA.MODERN[id] then id = "boss"; D.SetPreviewArt(id) end
        local kind = EnemyOf(id)
        local enemy = U.SAMPLE_ENEMIES[kind]
        U.EnemyPortraitTexture(sample.portrait, kind)
        sample:Set(enemy.name, enemy.level, .70, .16, .13, .12, .32, .72)
        local p = modern and TA.ModernPlacement(id, U.UNIT_PORTRAIT, U.UNIT_PORTRAIT, {}) or TA.Placement(id, U.UNIT_PORTRAIT, nil, {})
        art:SetTexture((modern and TA.MODERN[id] or TA.ART[id]).path)
        art:SetTexCoord(p.l, p.r, p.t, p.b); art:SetSize(p.w, p.h); art:ClearAllPoints()
        if modern then art:SetPoint("CENTER", sample.portrait, "CENTER", p.x, p.y)
        else art:SetPoint(p.point, sample, p.relPoint, p.x, p.y) end
        art:SetAlpha(modern and 1 or TA.Get("opacity") / 100)
        -- as live: the modern frames sit behind the unit frame, and no art ever covers the name or level
        local behind = modern or TA.Get("layer") == "behind"
        holder:SetFrameLevel(math.max(0, sample:GetFrameLevel() + (behind and -1 or 3)))
        local ax, ay
        if modern then ax, ay = (181 - U.UNIT_PORTRAIT) / 2 + p.x, p.y
        else   -- the dragon's point on the frame's point, from the frame's centre
            local function At(point, w, h)
                return point:find("LEFT") and -w / 2 or point:find("RIGHT") and w / 2 or 0,
                    point:find("TOP") and h / 2 or point:find("BOTTOM") and -h / 2 or 0
            end
            local rx, ry = At(p.relPoint, 181, U.UNIT_PORTRAIT)
            local ox, oy = At(p.point, p.w, p.h)
            ax, ay = rx - ox + p.x, ry - oy + p.y
        end
        U.FitPortraitSample(sample, parent, width, height, 2, 36, 48, ax, ay,
            U.PortraitArtBox(modern and ("modern/" .. id) or "", p.w, p.h))
        caption:SetText(TA.ART[id].label .. " on " .. enemy.name)
        live:SetEnabled(R:Enabled("targetArt") and not InCombatLockdown())
        live:SetLabel(D.PreviewActive() and "Stop preview" or "On my target")
    end)
    w.review.selectRare = function() D.SetPreviewArt("rare"); w:Refresh(); return true end
end
-- The designs, each as it sits on a portrait, so they can be told apart at a glance.
local function TargetGallery(parent, width, w)
    local TA, D = R.TargetArt, R.TargetArtDisplay
    U.Section(parent, "Artwork", 0, 0, 260)
    local columns, tileWidth, tileHeight = 3, math.floor((width - 24) / 3), 176
    local tiles = {}
    for i, id in ipairs(TA.ART_ORDER) do
        local tile = U.Card(parent, 0, 0, tileWidth, tileHeight, function()
            if D.SetPreviewArt(id) then w:Refresh() end
        end, function() return D.PreviewArt() == id end)
        local face = tile:CreateTexture(nil, "ARTWORK")
        local art = tile:CreateTexture(nil, "ARTWORK", nil, 2)
        local name = U.Text(tile, TA.ART[id].label, "controlLabel", 8, tileHeight - 28, tileWidth - 16)
        name:SetJustifyH("CENTER")
        tiles[i] = { id = id, tile = tile, face = face, art = art, name = name }
    end
    local function Draw()
        local modern = TA.Get("style") == "modern"
        local count = 0
        tileWidth = math.floor((parent:GetWidth() - 24) / 3)
        for _, entry in ipairs(tiles) do
            local id = entry.id
            local visible = not modern or TA.MODERN[id] ~= nil
            entry.tile:SetShown(visible)
            if visible then
                U.Place(entry.tile, parent, (count % columns) * (tileWidth + 12), 30 + math.floor(count / columns) * (tileHeight + 8), tileWidth, tileHeight)
                entry.art:ClearAllPoints(); entry.face:ClearAllPoints()
                U.Place(entry.name, entry.tile, 8, tileHeight - 28, tileWidth - 16)
                entry.face:SetShown(modern)
                if modern then
                    local P = math.floor(46 * math.min(1, (tileWidth - 8) / 170))   -- the artwork stays inside its tile
                    local p = TA.ModernPlacement(id, P, P, {})
                    U.EnemyPortraitTexture(entry.face, EnemyOf(id))
                    local l, r, b, t = U.PortraitArtBox("modern/" .. id, p.w, p.h)
                    entry.face:SetSize(P, P)
                    entry.face:SetPoint("CENTER", entry.tile, "TOP", -(p.x + (l + r) / 2), -(tileHeight - 30) / 2 - (p.y + (b + t) / 2))
                    entry.art:SetTexture(TA.MODERN[id].path); entry.art:SetTexCoord(0, 1, 0, 1)
                    entry.art:SetSize(p.w, p.h); entry.art:SetPoint("CENTER", entry.face, "CENTER", p.x, p.y)
                else
                    local a = TA.ART[id]
                    local fit = math.min((tileWidth - 24) / a.width, (tileHeight - 46) / a.height)
                    entry.art:SetTexture(a.path)
                    entry.art:SetTexCoord(0, a.width / TA.TEXTURE_SIZE, 0, a.height / TA.TEXTURE_SIZE)
                    entry.art:SetSize(a.width * fit, a.height * fit)
                    entry.art:SetPoint("CENTER", entry.tile, "TOP", 0, -(tileHeight - 30) / 2)
                end
                entry.tile:SetSelected(id == D.PreviewArt()); count = count + 1
            end
        end
        parent:SetHeight(30 + math.ceil(count / columns) * (tileHeight + 8))
    end
    parent.Redraw = Draw
    U.OnRefresh(parent, Draw); Draw()
end
Studio("targetArt", {
    inlineCollection = true,
    quick = { "targetArt", "targetArtStyle", "targetArt:automatic-fit" },
    previewTitle = "Target artwork sample", preview = TargetPreview, collection=TargetGallery, fallback=false,
    groups = {
        {title = "Enemy types", rows = {"targetArtMapBoss","targetArtMapWorldboss","targetArtMapRareelite","targetArtMapElite","targetArtMapRare"}},
        {title = "Frame fit",rows={"targetArtOpacity","targetArtScale","targetArtFramePoint","targetArtArtPoint","targetArtX","targetArtY","targetArtMirror","targetArtLayer","targetArtHideEllesmere"}},
        {title = "Artwork tuning",rows={"targetArtTuneX","targetArtTuneY","targetArtTuneScale","targetArt:put-this-artwork-back"}},
    },
})
local function PlayerSample(parent, width, height, w)
    local sample = U.UnitFrameSample(parent, "LEFT")
    sample:SetFrameLevel(parent:GetFrameLevel() + 3)
    sample:SetPoint("CENTER")
    local holder = CreateFrame("Frame", nil, sample)
    holder:SetAllPoints()
    local art = holder:CreateTexture(nil, "ARTWORK")
    local hit = CreateFrame("Button", nil, sample)
    hit:SetAllPoints(sample.portrait); hit:SetFrameLevel(sample:GetFrameLevel() + 9)
    hit:SetScript("OnClick", function() w.selectRow("classPortraitsize") end)
    R.Interact.Tip(hit, "Player portrait", "Click to adjust size and position.")
    U.OnRefresh(parent, function()
        local D = R.ClassPortrait
        local className, class = UnitClass("player")
        local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        U.PlayerPortraitTexture(sample.portrait)
        -- the class colour, deepened so the white name reads on the pale ones too
        sample:Set(UnitName("player") or className, tostring(UnitLevel("player") or ""),
            (color and color.r or .2) * .6, (color and color.g or .6) * .6, (color and color.b or .25) * .6, .12, .32, .72)
        local size, x, y = D.Placement(class, U.UNIT_PORTRAIT, U.UNIT_PORTRAIT)
        art:SetShown(size ~= nil)
        if size then
            art:SetTexture(D.TexturePath(class)); art:SetSize(size, size); art:ClearAllPoints()
            art:SetPoint("CENTER", sample.portrait, "CENTER", x, y)
        end
        holder:SetFrameLevel(math.max(0, sample:GetFrameLevel() + (D.Get("above") and 3 or -1)))
        local key = (D.Get("artwork") == "slim" and "slim/" or "class/") .. tostring(class)
        U.FitPortraitSample(sample, parent, width, height, 2.2, 12, 12, size and (U.UNIT_PORTRAIT - 181) / 2 + x or 0, size and y or 0,
            U.PortraitArtBox(key, size or 0, size or 0))
    end)
end
-- The two designs for this class, each as it sits on your portrait.
local function PlayerGallery(parent, width, w)
    local D = R.ClassPortrait
    U.Section(parent, "Artwork", 0, 0, width)
    local choices = D.CHOICES.artwork
    local tileWidth, tileHeight = math.floor((width - 12 * (#choices - 1)) / #choices), 196
    local tiles = {}
    for i, choice in ipairs(choices) do
        local id = choice[1]
        local tile = U.Card(parent, (i - 1) * (tileWidth + 12), 30, tileWidth, tileHeight, function()
            local row = K.rowsById.classPortraitartwork
            if not S.reviewPrivacy and row and row:Enabled() and row:Shown() then row:GetSetting():SetValue(id); w:Refresh() end
        end, function() return D.Get("artwork") == id end)
        local face = tile:CreateTexture(nil, "ARTWORK")
        face:SetSize(56, 56); face:SetPoint("CENTER", tile, "TOP", 0, -(tileHeight - 30) / 2)
        local art = tile:CreateTexture(nil, "ARTWORK", nil, 2)
        local name = U.Text(tile, choice[2], "controlLabel", 8, tileHeight - 28, tileWidth - 16)
        name:SetJustifyH("CENTER")
        tiles[i] = { id = id, tile = tile, face = face, art = art }
    end
    parent:SetHeight(30 + tileHeight)
    U.OnRefresh(parent, function()
        local class = select(2, UnitClass("player"))
        for _, entry in ipairs(tiles) do
            -- the same fit as the live portrait, asked about this design rather than the chosen one
            local function Get(key) if key == "artwork" then return entry.id end return D.DEFAULTS[key] end
            local size, x, y = D.Placement(class, 56, 56, Get)
            U.PlayerPortraitTexture(entry.face)
            entry.art:SetShown(size ~= nil)
            if size then
                entry.art:SetTexture(R.PATH .. "media\\classportrait\\" .. (entry.id == "slim" and "slim\\" or "") .. class)
                entry.art:SetSize(size, size); entry.art:ClearAllPoints()
                entry.art:SetPoint("CENTER", entry.face, "CENTER", x, y)
                local l, r, b, t = U.PortraitArtBox((entry.id == "slim" and "slim/" or "class/") .. class, size, size)
                entry.face:ClearAllPoints()
                entry.face:SetPoint("CENTER", entry.tile, "TOP", -(x + (l + r) / 2), -(tileHeight - 30) / 2 - (y + (b + t) / 2))
            end
        end
    end)
    w.focus.classPortraitartwork = parent
    w.reached = w.reached or {}; w.reached.classPortraitartwork = parent
end
Studio("classPortrait", {
    quick = {"classPortraitenabled","classPortraitautomatic"},
    claimed = { "classPortraitartwork" },
    previewTitle = "Your portrait", preview = PlayerSample, collection = PlayerGallery, fallback = false,
    groups = {
        {title = "Fit and align", rows={"classPortraitsize","classPortraitx","classPortraity","classPortrait:reset-to-automatic"}},
        {title = "Layer and preview", rows={"classPortraitabove","classPortraitstrata","classPortrait:show-decoration-preview","classPortrait:ellesmereui","classPortrait:player-class"}},
    },
})
