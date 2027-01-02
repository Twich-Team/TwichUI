local R = TwichUI
local K, S = R.SettingsKit, R.SettingsCenter
local U, C = S.Components, R.DesignComponents

local function Section(...)
    local names = {}
    for _, name in ipairs({...}) do names[name] = true end
    return function(row) return row.section and names[row.section:GetName()] == true end
end

local function Group(title, ...)
    return {title=title, rows={Section(...)}}
end

local function Register(key, spec)
    S.Register(key, function(w) U.Workspace(w, spec) end)
end

local function RowValue(id, fallback)
    local row = K.rowsById[id]
    local setting = row and row:GetSetting()
    local value = setting and setting:GetValue()
    if value == nil then return fallback end
    return value
end

-- A private mock of the three movable HUD pieces at their configured sizes and
-- row count. It never creates or moves the live HUD.
local function FishingHud(parent, width, height, w)
    local media = [[Interface\AddOns\TwichUI_Fishing\media\]]
    U.Text(parent, "Your HUD at its chosen sizes. Click a piece to design it.", "supporting", 0, 0, width)
    local function Piece(boxW, boxH, target)
        local piece = CreateFrame("Button", nil, parent)
        piece:SetSize(boxW, boxH)
        piece.cue = U.PreviewCue(piece, w.ctx)
        piece:SetScript("OnClick", function() U.Go("fishingHud", target) end)
        return piece
    end
    local function Art(owner, x, y, aw, ah, file, u, v)
        local t = owner:CreateTexture(nil, "ARTWORK")
        t:SetPoint("TOPLEFT", x, -y); t:SetSize(aw, ah)
        t:SetTexture(media .. file); t:SetTexCoord(0, u, 0, v)
        return t
    end
    local cast = Piece(232, 44, "fishingCastScale")
    Art(cast, 0, 0, 232, 40, "castbar", 1, 85/128)
    Art(cast, 46, 17, 110, 8, "castfill", (357/512) * .65, 18/32)
    U.Text(cast, "Fishing…", "supporting", 56, 2, 120)
    local toast = Piece(142, 52, "fishingToastScale")
    Art(toast, 0, 0, 142, 52, "toast", 352/512, 98/128)
    local fish = toast:CreateTexture(nil, "OVERLAY")
    fish:SetPoint("LEFT", 9, 0); fish:SetSize(30, 30); fish:SetTexture([[Interface\Icons\INV_Misc_Fish_19]])
    fish:SetTexCoord(.08, .92, .08, .92)
    U.Text(toast, "+1 fish", "controlLabel", 48, 18, 90)
    local list = Piece(210, 100, "fishingListScale")
    U.Text(list, "This Session", "controlLabel", 8, 4, 190)
    local lines = {}
    for i = 1, 12 do
        local icon = list:CreateTexture(nil, "ARTWORK")
        icon:SetSize(13, 13); icon:SetPoint("TOPLEFT", 8, -(26 + (i - 1) * 15))
        icon:SetTexture([[Interface\Icons\INV_Misc_Fish_]] .. (i % 2 == 0 and "02" or "19"))
        icon:SetTexCoord(.08, .92, .08, .92)
        local name = U.Text(list, "Sample catch " .. i .. "   x" .. (13 - i), "supporting", 28, 25 + (i - 1) * 15, 176)
        lines[i] = {icon, name}
    end
    local worth = U.Text(list, "Estimated value  4g 12s", "supporting", 8, 0, 194)
    local labels = {}
    for _, key in ipairs({"cast", "toast", "list"}) do labels[key] = U.Text(parent, "", "supporting", 0, 0, width) end
    local pieces = {
        {key="cast", frame=cast, y=42, name="Cast bar", toggle="fishingCastBar", scale="fishingCastScale"},
        {key="toast", frame=toast, y=132, name="Catch notification", toggle="fishingToasts", scale="fishingToastScale"},
        {key="list", frame=list, y=238, name="Catch list", toggle="fishingList", scale="fishingListScale"},
    }
    local last, active = {}, nil
    local function Paint()
        local rows = math.max(3, math.min(12, tonumber(RowValue("fishingRows", 6)) or 6))
        for i, line in ipairs(lines) do line[1]:SetShown(i <= rows); line[2]:SetShown(i <= rows) end
        local value = RowValue("fishingValueArea", true)
        worth:SetShown(value and true or false)
        U.Place(worth, list, 8, 28 + rows * 15, 194)
        list:SetHeight(34 + rows * 15 + (value and 18 or 0))
        for _, piece in ipairs(pieces) do
            local percent = tonumber(RowValue(piece.scale, 100)) or 100
            local on = RowValue(piece.toggle, true) and true or false
            local signature = percent .. "/" .. tostring(on) .. (piece.key == "list" and "/" .. rows .. "/" .. tostring(value) .. tostring(RowValue("fishingSort", "")) or "")
            if last[piece.key] and last[piece.key] ~= signature then active = piece.key end
            last[piece.key] = signature
            local scale = percent / 100
            if piece.key == "list" then scale = math.min(scale, (height - piece.y - 4) / list:GetHeight()) end
            piece.frame:SetScale(scale)
            piece.frame:ClearAllPoints()
            piece.frame:SetPoint("TOP", parent, "TOP", 0, -piece.y / scale)
            piece.frame:SetAlpha(on and 1 or .3)
            piece.frame.cue(active == piece.key)
            U.Place(labels[piece.key], parent, 0, piece.y - 19, width)
            labels[piece.key]:SetText(piece.name .. " · " .. percent .. "%" .. (on and "" or " · Off"))
        end
    end
    function w:OnPreviewSettingFocus(id)
        for _, piece in ipairs(pieces) do
            if id == piece.scale or id == piece.toggle then active = piece.key; Paint() end
        end
    end
    U.OnRefresh(parent, Paint); Paint()
end

local function FishingSample(parent, width, height, w)
    local row = K.rowsById.fishingMode
    if not row or not row.choicePreview then return end
    local views = CreateFrame("Frame", nil, parent)
    U.Place(views, parent, 0, 0, width, height)
    local hud = CreateFrame("Frame", nil, parent)
    U.Place(hud, parent, 0, 0, width, height)
    -- the chosen view is shown large, the other two beneath and above it for comparison
    local chosenHeight=math.min(236,math.floor((height-16)*.44))
    local otherHeight=math.floor((height-16-chosenHeight)/2)
    local tiles={}
    local function Differences(value)
        local parts=R.Fishing and R.Fishing.Present and R.Fishing.Present.Parts(value)
        if not parts then return "" end
        local out={}
        if parts.camera then out[#out+1]="closer camera" end
        if parts.fade then out[#out+1]="faded interface" end
        if parts.list then out[#out+1]="catch list" end
        if #out==0 then out[1]=parts.castbar and "cast bar and catches" or "your interface as it is" end
        local words=table.concat(out," · ")
        return words:sub(1,1):upper()..words:sub(2)
    end
    for i, mode in ipairs({{"immersive","Immersive"},{"compact","Compact"},{"classic","Classic"}}) do
        local value = mode[1]
        local card = U.Card(views, 0, (i-1)*(otherHeight+8), width, otherHeight, function()
            if not S.reviewPrivacy and row:Enabled() and row:Shown() then row:GetSetting():SetValue(value); w:Refresh() end
        end, function() return row:GetSetting():GetValue() == value end)
        U.Text(card,mode[2],"controlLabel",12,8,width-30)
        local about=U.Text(card,"","muted",104,9,width-142)
        about:SetJustifyH("RIGHT"); about:SetWordWrap(false)
        tiles[i]={card=card,value=value,about=about,resize=row.choicePreview(card,value)}
    end
    U.OnRefresh(views,function()
        local chosen,y=row:GetSetting():GetValue(),0
        for _,tile in ipairs(tiles) do
            local h=tile.value==chosen and chosenHeight or otherHeight
            U.Place(tile.card,views,0,y,width,h)
            tile.about:SetText(Differences(tile.value))
            if tile.resize then tile.resize(width,h) end
            y=y+h+8
        end
    end)
    FishingHud(hud, width, height, w)
    w.reached = w.reached or {}; w.reached.fishingMode = views
    function w:OnPreviewTabChanged(key)
        views:SetShown(key ~= "hud"); hud:SetShown(key == "hud")
    end
    hud:Hide()
end

-- The game's own zone sheets plus that zone's pieces, cropped to fill a sample.
local function ZoneArt(parent, width, height, mapID, unexplored)
    mapID = mapID or 1429
    local clip = CreateFrame("Frame", nil, parent)
    U.Place(clip, parent, 0, 0, width, height)
    clip:SetClipsChildren(true)
    -- the art's own size and tile grid, as the map itself reads it
    local function Grid(id)
        local ok, layers = pcall(function() return C_Map.GetMapArtLayers(id) end)
        local layer = ok and type(layers) == "table" and layers[1] or nil
        local w, h = layer and layer.layerWidth or 1002, layer and layer.layerHeight or 668
        local tw, th = layer and layer.tileWidth or 256, layer and layer.tileHeight or 256
        local got, files = pcall(function() return C_Map.GetMapArtLayerTextures(id, 1) end)
        local count = math.ceil(w / tw) * math.ceil(h / th)
        if got and type(files) == "table" and #files >= count then return files, w, h, tw, th end
    end
    local files, mw, mh, tw, th = Grid(mapID)
    if not files and mapID ~= 1429 then
        mapID = 1429   -- a zone the client does have, never a painting
        files, mw, mh, tw, th = Grid(mapID)
    end
    local art
    if files then
        local ok, id = pcall(function() return C_Map.GetMapArtID(mapID) end)
        art = ok and id or nil
    else
        -- Elwynn's own twelve tiles, by path; 2153 is its art in this client
        files, mw, mh, tw, th, art = {}, 1002, 668, 256, 256, 2153
        for i = 1, 12 do files[i] = [[Interface\WorldMap\Elwynn\Elwynn]] .. i end
    end
    local canvas = CreateFrame("Frame", nil, clip)
    canvas:SetSize(mw, mh)
    canvas:SetScale(math.max(width / mw, height / mh))
    canvas:SetPoint("CENTER")
    local function Piece(file, x, y, pw, ph, fw, fh, layer)
        local tex = canvas:CreateTexture(nil, "ARTWORK", nil, layer)
        tex:SetPoint("TOPLEFT", x, -y); tex:SetSize(pw, ph)
        tex:SetTexture(file); tex:SetTexCoord(0, pw / fw, 0, ph / fh)
    end
    local columns = math.ceil(mw / tw)
    for i = 1, columns * math.ceil(mh / th) do
        local x, y = ((i - 1) % columns) * tw, math.floor((i - 1) / columns) * th
        Piece(files[i], x, y, math.min(tw, mw - x), math.min(th, mh - y), tw, th, 0)
    end
    -- the explored pieces (towns, roads, forest) over the bare sheet, from the map's own data
    local Reveal = not unexplored and R.MapArt and R.MapArt.Reveal
    local reveal = Reveal and art and Reveal(art) or {}
    if Reveal and #reveal == 0 and mapID == 1429 then reveal = Reveal(2153) end
    local function Edge(total, index, count)
        if index < count then return 256, 256 end
        local size = total % 256
        if size == 0 then size = 256 end
        local file = 16
        while file < size do file = file * 2 end
        return size, file
    end
    for _, piece in ipairs(reveal) do
        local columns, lines = math.ceil(piece.w / 256), math.ceil(piece.h / 256)
        for j = 1, lines do
            local ph, fh = Edge(piece.h, j, lines)
            for k = 1, columns do
                local pw, fw = Edge(piece.w, k, columns)
                local file = piece.files[(j - 1) * columns + k]
                if file then Piece(file, piece.x + 256 * (k - 1), piece.y + 256 * (j - 1), pw, ph, fw, fh, 1) end
            end
        end
    end
    return clip
end
U.ZoneArt = ZoneArt

-- Markers for the zone sample, each built from the art and the sizes the real map draws them with. A click goes to the
-- control that styles that marker.
local function MapTip(marker, title, line)
    marker:SetScript("OnEnter", function(self)
        self.over = true
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        GameTooltip:AddLine(line, .78, .74, .66, true)
        GameTooltip:Show()
    end)
    marker:SetScript("OnLeave", function(self) self.over = false; GameTooltip:Hide() end)
end

local function NpcMarkers(panel, width, height, w)
    local NK, NP, NMAP = R.NpcKinds, R.NpcPrefs, R.NpcMap
    if not (NK and NP and NMAP) then return function() end end
    local markers = {}
    for _, spot in ipairs({
        { "reagents", "Ysolde", .09, .16 }, { "ammo", "Dunmar", .25, .28 }, { "repair", "Brom", .41, .14 }, { "trade", "Wenna", .57, .27 },
        { "food", "Hollis", .73, .15 }, { "recipes", "Corwin", .89, .29 },
        { "bags", "Sella", .12, .50 }, { "vendor", "Mira", .28, .62 }, { "classTrainer", "Tamsin", .44, .48 }, { "profTrainer", "Oren", .60, .61 },
        { "petTrainer", "Ragna", .76, .49 }, { "innkeeper", "Farley", .91, .62 },
        { "banker", "Aldous", .09, .82 }, { "auctioneer", "Piret", .25, .84 }, { "flight", "Gryth", .42, .80 }, { "stable", "Jory", .58, .86 },
        { "guild", "Bettine", .74, .80 }, { "spirit", "Spirit healer", .89, .86 } }) do
        local kind = NK.BY_ID[spot[1]]
        local marker = CreateFrame("Button", nil, panel)
        marker.icon = marker:CreateTexture(nil, "ARTWORK"); marker.icon:SetAllPoints()
        marker.icon:SetTexture(kind.icon)
        marker:SetPoint("CENTER", panel, "TOPLEFT", width * spot[3], -height * spot[4])
        marker.label = marker:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
        marker.label:SetPoint("TOP", marker, "BOTTOM", 0, 1); marker.label:SetText(spot[2])
        if R.PinsLook and R.PinsLook.MapText then R.PinsLook.MapText.Apply(marker.label, 140) end
        MapTip(marker, spot[2], kind.noun .. ". Click for this kind's setting.")
        local rowId = "npcMapShow" .. kind.id:sub(1, 1):upper() .. kind.id:sub(2)
        marker:SetScript("OnClick", function() if not S.reviewPrivacy then S.Open(w.page, rowId) end end)
        markers[#markers + 1] = { marker = marker, kind = kind }
    end
    return function()
        -- npcs/Map.lua's SIZE, half as large again so the small sample reads
        local size = 20.7 * 1.5 * NP.Get("iconSize") / 100
        for _, item in ipairs(markers) do
            item.marker:SetShown(NP.Shown(item.kind.id) and true or false)
            item.marker:SetSize(size, size)
            item.marker.label:SetShown(NP.Get("labels") and true or false)
            NMAP.Backdrop(item.marker, item.kind.icon)
        end
    end
end

local function GuildMarkers(panel, width, height)
    local GM = R.GuildLoc and R.GuildLoc.Map
    if not (GM and GM.ArtFor) then return function() end end
    local markers = {}
    for _, spot in ipairs({ { "Arcanebloom", "MAGE", .25, .32 }, { "Stoneshield", "WARRIOR", .68, .55 }, { "Briarfang", "PRIEST", .42, .72 } }) do
        local marker = CreateFrame("Button", nil, panel)
        marker.icon = marker:CreateTexture(nil, "ARTWORK"); marker.icon:SetAllPoints()
        marker.icon:SetTexture(GM.ArtFor({ class = spot[2] }))
        marker:SetSize(20, 20)   -- guildloc/Map.lua's SIZE
        marker:SetPoint("CENTER", panel, "TOPLEFT", width * spot[3], -height * spot[4])
        marker.label = marker:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
        marker.label:SetPoint("TOP", marker, "BOTTOM", 0, 1); marker.label:SetText(spot[1])
        if R.PinsLook and R.PinsLook.MapText then R.PinsLook.MapText.Apply(marker.label, 140) end
        MapTip(marker, spot[1], "A guildmate, shown by class. Click to style map names.")
        marker:HookScript("OnEnter", function(self) self.label:Show() end)
        marker:HookScript("OnLeave", function(self) self.label:SetShown(R.PinsLook and R.PinsLook.Pref("labels") == "always") end)
        marker:SetScript("OnClick", function() if not S.reviewPrivacy then U.Go("pinsLook") end end)
        markers[#markers + 1] = marker
    end
    return function()
        local always = R.PinsLook and R.PinsLook.Pref("labels") == "always"
        for _, marker in ipairs(markers) do marker.label:SetShown(marker.over or always) end
    end
end

local function PinMarkers(panel, width, height, w)
    local PM, PN = R.PinsMap, R.Pins
    if not (PM and PM.NewPinArt and PN) then return function() end end
    local markers = {}
    for i, spot in ipairs({ { "Crossroads", "gold", .25, .30 }, { "Training", "moss", .68, .52 }, { "Meeting point", "gold", .44, .70, true } }) do
        local marker = PM.NewPinArt(panel)
        -- larger than on the map, so a sample pin and its name are found at a glance
        marker:SetScale(1.6)
        marker:SetPoint("CENTER", panel, "TOPLEFT", width * spot[3] / 1.6, -height * spot[4] / 1.6)
        local c = PN.ColorRGB(spot[2])
        marker.icon:SetVertexColor(c[1], c[2], c[3], 1)
        marker.glow:Hide()
        marker.badge:SetShown(spot[5] == true); marker.badgeEdge:SetShown(spot[5] == true)
        marker.label:SetText(spot[1])
        MapTip(marker, spot[1], (spot[5] and "A group pin." or "A personal pin.") .. " Click to style map names.")
        marker:HookScript("OnEnter", function(self) self.label:Show() end)
        marker:HookScript("OnLeave", function(self) self.label:SetShown(w.page == "pinsLook" or R.PinsLook.Pref("labels") == "always") end)
        marker:SetScript("OnClick", function()
            if S.reviewPrivacy then return end
            if w.page == "pinsLook" then w:SelectCombatTab("map") else U.Go("pinsLook") end
        end)
        markers[i] = marker
    end
    return function()
        -- the look page styles the names, so it shows them whatever the map is set to
        local always = w.page == "pinsLook" or R.PinsLook.Pref("labels") == "always"
        for _, marker in ipairs(markers) do
            R.PinsLook.MapText.Apply(marker.label, 140)
            marker.label:SetShown(marker.over or always)
        end
    end
end

local function PingMarker(panel, width, height)
    local V = R.MapPingView
    if not (V and V.CreateSample) then return function() end end
    local ping = V.CreateSample(panel, "Arcanebloom")
    ping:SetScale(1.6)
    ping:SetPoint("CENTER", panel, "TOPLEFT", width * .52 / 1.6, -height * .45 / 1.6)
    return function() R.PinsLook.MapText.Apply(ping.label) end
end

local function MapSample(parent,width,height,kind,w)
    -- a map-shaped window in the middle of the space: a wide strip shows too little of a zone to read
    local boxWidth = math.floor(math.min(width, height * 2))
    local holder = U.Panel(parent,math.floor((width - boxWidth) / 2),0,boxWidth,height,"worked_iron")
    width = boxWidth
    local art = ZoneArt(holder,width,height)
    art:SetAlpha(.85)
    local panel = CreateFrame("Frame",nil,holder)
    panel:SetAllPoints(); panel:SetFrameLevel(art:GetFrameLevel()+10)
    local build = kind == "npc" and NpcMarkers or kind == "guild" and GuildMarkers or kind == "ping" and PingMarker or PinMarkers
    local Paint = build(panel, width, height, w)
    U.OnRefresh(parent,Paint); Paint()
    return holder
end

local function PinSample(parent,width,height,w)
    local map=MapSample(parent,width,math.min(280,height),"pin",w)
    if w.page=="pinsLook" then
        local PL=R.PinsLook
        local panel=CreateFrame("Frame",nil,parent,"BackdropTemplate")
        U.Place(panel,parent,8,10,width-16,250)
        local texts={}
        for i,role in ipairs({"title","name","meta","name","meta","name","meta"}) do
            texts[i]=PL.Text(panel,"GameFontNormal",role)
        end
        local selected="map"
        local function Paint()
            if selected=="map" then return end
            local look=selected=="manager" and PL.Look or selected=="new" and PL.EditorLook or PL.MenuLook
            local inset=math.max(12,PL.Surface(look,panel)+5)
            local data=selected=="new" and {"New pin","Meeting point","Name","Elwynn Forest","Location","Personal pin","Color"}
                or selected=="broker" and {"Map Pins","Crossroads","Elwynn Forest","Training","Stormwind City","Meeting point","Group pin"}
                or {"Your pins","Crossroads","Elwynn Forest","Training","Stormwind City","Meeting point","Group pin"}
            local rowHeight=math.max(30,PL.RowHeight())
            local y=inset
            for i,text in ipairs(texts) do
                text:SetText(data[i]);U.Place(text,panel,inset,y,width-16-2*inset)
                y=y+(i==1 and rowHeight+8 or i%2==0 and rowHeight*.54 or rowHeight*.8)
            end
        end
        function w:OnPreviewTabChanged(key)
            selected=key;map:SetShown(key=="map");panel:SetShown(key~="map");Paint()
        end
        U.OnRefresh(parent,Paint);w:OnPreviewTabChanged("map")
    end
end
-- The map at full size; the picker below chooses what is on it.
local function NpcSample(parent,width,height,w) MapSample(parent,width,height,"npc",w) end
local function PingSample(parent,width,height,w) MapSample(parent,width,height,"ping",w) end
-- The map, and under it what the current sharing choice means for who sees whom.
local GUILD_STATES={
    sharing="Sharing: guildmates see where you are, and you see them.",
    invisible="Invisible: you see guildmates who share. Your position is not sent.",
    off="Off: nothing is sent or received.",
}
local function GuildSample(parent,width,height,w)
    local holder=MapSample(parent,width,height-52,"guild",w)
    if holder.rim then holder.rim:SetAlpha(0) end   -- the pane already frames the map
    local line=U.Text(parent,"","body",4,height-42,width-8)
    local function Paint()
        local GL=R.GuildLoc
        line:SetText(GL and GUILD_STATES[GL.State()] or GUILD_STATES.off)
    end
    U.OnRefresh(parent,Paint); Paint()
end

local function ChronicleSample(parent,width,height)
    local A, style = R.ChronicleAppearance, R.ChronicleStyle
    if not (A and style) then return end
    A.Prepare()
    local palette=A.palette
    -- the journal at its own type sizes is small text in a side panel: the sample is shown a third larger
    local zoom=1.35
    width,height=math.floor((width-24)/zoom)+24,math.floor(height/zoom)
    local pageW=width-24
    local page=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    page:SetScale(zoom)
    U.Place(page,parent,12/zoom,0,pageW,height)
    style.Frame(page,pageW,height,palette)
    style.Header(page,40,palette)
    local function Label(owner,template,role,color,text)
        local fs=A.Text(owner,template,role,color)
        fs:SetText(text);fs:SetWordWrap(true)
        return fs
    end
    local title=Label(page,"GameFontNormalLarge","title",palette.titleText,"Journey Chronicle")
    local button=style.Button(page,"Write a note",96,"primary",function() end,palette)
    button:EnableMouse(false)
    A.Track(button.text,"GameFontNormalSmall","control")
    local well=CreateFrame("Frame",nil,page,"BackdropTemplate")
    well:SetClipsChildren(true)
    style.Well(well,pageW,height,palette)
    local track=well:CreateTexture(nil,"ARTWORK")
    local thumb=well:CreateTexture(nil,"OVERLAY")
    local days={Label(well,"GameFontHighlightSmall","meta",palette.stone,"Today"),Label(well,"GameFontHighlightSmall","meta",palette.stone,"Yesterday")}
    local function Entry(kind,day,head,note,meta)
        local row=CreateFrame("Frame",nil,well)
        style.RowArt(row,palette)
        return {kind=kind,day=day,row=row,marker=style.Marker(row,palette),
            head=Label(row,"GameFontNormal","heading",palette.text,head),
            note=Label(row,"GameFontHighlightSmall","body",palette.textDim,note),
            meta=Label(row,"GameFontHighlightSmall","meta",palette.stone,meta),clock=meta}
    end
    local entries={
        Entry("level",1,"Reached level 24","A new rank, earned on the road.","Duskwood"),
        Entry("note",1,"A note of your own","The bridge at dusk is worth the walk.","Note · Duskwood"),
        Entry("zone",2,"Arrived in a new zone","Westfall","Sentinel Hill"),
    }
    local function Paint()
        A.Sync(); A.Prepare()
        local inset=A.Surface(page)
        local titleH=math.max(16,title:GetStringHeight() or 16)
        local headH=math.max(36,titleH+18)
        style.PaintHeader(page,palette,inset,headH)
        U.Place(title,page,inset+10,inset+math.floor((headH-titleH)/2),pageW-2*inset-126)
        button:ClearAllPoints(); button:SetPoint("TOPRIGHT",page,"TOPRIGHT",-inset-8,-inset-math.floor((headH-24)/2)); button:Repaint()
        local wellW,wellH=pageW-2*inset-12,math.max(60,height-2*inset-headH-14)
        U.Place(well,page,inset+6,inset+headH+8,wellW,wellH)
        style.PaintWell(well,palette)
        track:ClearAllPoints(); track:SetPoint("TOPRIGHT",-3,-4); track:SetPoint("BOTTOMRIGHT",-3,4); track:SetWidth(5)
        track:SetColorTexture(palette.track[1],palette.track[2],palette.track[3],.35)
        thumb:ClearAllPoints(); thumb:SetPoint("TOPRIGHT",-3,-6); thumb:SetSize(5,math.floor(wellH*.4))
        thumb:SetColorTexture(palette.thumb[1],palette.thumb[2],palette.thumb[3],1)
        local hours24=R.Chronicle and R.Chronicle.Clock and tostring(R.Chronicle.Clock())=="24"
        local times=hours24 and {"15:45","14:02","21:18"} or {"3:45 PM","2:02 PM","9:18 PM"}
        local y,shownDay=6,0
        for i,entry in ipairs(entries) do
            if entry.day~=shownDay then
                shownDay=entry.day
                U.Place(days[shownDay],well,8,y,wellW-24)
                y=y+math.max(12,days[shownDay]:GetStringHeight() or 12)+4
            end
            style.PaintRow(entry.row,palette)
            entry.row.hover:SetShown(i==2)
            style.SetMarker(entry.marker,entry.kind,nil,palette)
            entry.meta:SetText(times[i].." · "..entry.clock)
            local textW,h=wellW-52,7
            for _,text in ipairs({entry.head,entry.note,entry.meta}) do
                U.Place(text,entry.row,34,h,textW)
                h=h+math.max(11,text:GetStringHeight() or 11)+3
            end
            h=math.max(36,h+5)
            U.Place(entry.row,well,2,y,wellW-12,h)
            y=y+h+2
        end
    end
    U.OnRefresh(parent,Paint); Paint()
end

local function NavigationSample(parent,width,height,w)
    local NF,NP=R.NavFrame,R.NavPrefs
    if not (NF and NP) then return end
    local preview=NF.New(true,"TwichUISettingsCenterNavigationSample"..w.page)
    local f=preview.f
    f:SetParent(parent);f:SetClampedToScreen(false)
    f:SetFrameStrata(parent:GetFrameStrata());f:SetFrameLevel(parent:GetFrameLevel()+5)   -- it was drawing behind the window
    f:ClearAllPoints();f:SetPoint("TOP",parent,"TOP",0,-10)
    local arrow=parent:CreateTexture(nil,"ARTWORK")
    arrow:SetTexture(R.NavArrow and R.NavArrow.Texture(parent,40) or R.PATH..[[media\textures\nav-arrow-forged]])
    local distance=U.Text(parent,"40 yd","body",(width-80)/2,140,80)
    distance:SetJustifyH("CENTER")
    local function RouteOnMap(y,mapH)
        local holder=U.Panel(parent,0,y,width,mapH,"worked_iron")
        local art=ZoneArt(holder,width,mapH)
        local over=CreateFrame("Frame",nil,holder)
        over:SetAllPoints(); over:SetFrameLevel(art:GetFrameLevel()+10)
        local painter=R.NavPaint.New(over)
        return holder,function()
            local xs,ys={},{}
            for i,p in ipairs({{.09,.76},{.22,.46},{.41,.58},{.6,.3},{.76,.62},{.92,.34}}) do xs[i],ys[i]=width*p[1],-mapH*p[2] end
            local r,g,b=NP.Rgb(NP.Get("trailColor"));local a=NP.Get("trailOpacity")/100;local thickness=NP.Get("trailWidth")
            painter:Begin()
            if NP.Get("trailStyle")=="dots" then
                local dx,dy={},{}
                local n=R.NavPaint.Ants(xs,ys,#xs,12,0,200,dx,dy)
                for i=1,n do painter:Dot(dx[i],dy[i],thickness+3,r,g,b,a) end
            else
                for i=1,#xs-1 do painter:Line(xs[i],ys[i],xs[i+1],ys[i+1],r,g,b,a,thickness) end
            end
            painter:End()
        end
    end
    local trail,paintTrail=RouteOnMap(0,height)
    local strip,paintStrip=RouteOnMap(164,height-164)
    local mode="overview"
    local function Paint()
        local showTrail=mode=="trail"
        trail:SetShown(showTrail);strip:SetShown(not showTrail)
        f:SetShown(not showTrail);arrow:SetShown(not showTrail);distance:SetShown(not showTrail)
        if showTrail then
            paintTrail()
        else
            preview:Style();preview:Update(NF.SAMPLE)
            f:SetScale(math.min(f:GetScale(),(width-12)/f:GetWidth(),90/f:GetHeight()))
            local size=math.min(52,30*NP.Get("arrowScale")/100)
            arrow:SetSize(size,size);arrow:ClearAllPoints();arrow:SetPoint("CENTER",parent,"TOP",0,-120)
            arrow:SetRotation(math.rad(35));arrow:SetVertexColor(NP.Rgb(NP.Get("arrowColor")))
            preview:Show()
            paintStrip()
        end
    end
    function w:OnPreviewTabChanged(key) mode=key;Paint() end
    U.OnRefresh(parent,Paint);Paint()
end

-- Adventure features keep their original route identity and dedicate the left
-- inspector to a single task while the adjacent gameplay sample stays visible.
local function Tab(key,label,...)
    return {key=key,label=label,groups={...}}
end
local function Rows(title,...)
    return {title=title,rows={...}}
end
local function AdventurePage(key,spec)
    S.Register(key,function(w)
        U.ConfigurationWorkspace(w,spec)
    end)
end

AdventurePage("fishing",{
    previewTitle="Fishing Mode · choose your view",preview=FishingSample,previewHeight=570,
    tabs={
        -- the view is chosen on the pictures beside the settings, so its dropdown is not repeated here
        Tab("overview","Overview",{title="Start fishing",rows={function(row) return Section("Fishing","Fishing Mode")(row) and row:GetName()~="Presentation" end}},Group("Your session","Fishing session","Fishing keys")),
        Tab("assistance","Assistance",Group("Equipment and catches","Fishing assistance","Lures and containers"),Group("Catch estimates","Estimated values")),
        Tab("presentation","Presentation",Group("Camera and transitions","Camera","Presentation effects"),Group("Interface fading","Interface fading","Interface integrations")),
        Tab("hud","HUD",Group("On-screen information","Fishing HUD","HUD sizing and placement")),
    },
})
-- the automatic moments, each under the icon its entries wear in the journal
local MOMENTS={
    {"chronicleLevels","level","New level"},{"chronicleZones","zone","New places"},
    {"chronicleBosses","boss","Encounter victories"},{"chronicleDeaths","death","Falling in battle"},
    {"chronicleGold","gold","Gold milestones"},{"chronicleRiding","riding","Riding ranks"},
    {"chronicleProfessions","profession","Professions"},
}
local function MomentPicker(parent,width,w)
    local art,items=R.ChronicleStyle and R.ChronicleStyle.icons or {},{}
    for _,moment in ipairs(MOMENTS) do
        local row=K.rowsById[moment[1]]
        if row then items[#items+1]={row=moment[1],art=art[moment[2]],label=moment[3],tip=row:GetTooltip()} end
    end
    return U.MarkerPicker(parent,width,w,{{label="Moments to remember",items=items,states={"Recorded","Not recorded"}}})
end
local overview=Tab("overview","Overview",Rows("Your Chronicle","chronicle","chronicle:journey-chronicle","welcomeBack",
    "chronicleClock","chronicleChat","chronicleSound"))
overview.build,overview.ids=MomentPicker,{}
for _,moment in ipairs(MOMENTS) do overview.ids[#overview.ids+1]=moment[1] end
AdventurePage("chronicle",{
    selector={"chronicle:chronicle-appearance"},
    previewTitle="Your private journal · sample entry",preview=ChronicleSample,previewHeight=520,previewWidth=500,
    tabs={
        overview,
    },
})
-- image fitting and spacing are for fine tuning, so they sit apart from the choice of surface
local function Fitting(row)
    return row.id:match("BgTiling$") or row.id:match("BgTileSize$") or row.id:match("BgInset$") or row.id=="chroniclePadding"
end
local surface=Group("Journal surface","The Chronicle window","Background","Border")
local inSurface=surface.rows[1]
surface.rows={function(row) return inSurface(row) and not Fitting(row) end}
AdventurePage("chronicleLook",{
    previewTitle="Sample Chronicle entry",preview=ChronicleSample,previewHeight=420,
    tabs={
        Tab("surface","Surface",surface,{title="Texture fitting and spacing",rows={function(row) return Fitting(row)~=nil and Fitting(row)~=false end}}),
        Tab("type","Typography",Group("Text and spacing","Typography")),
        Tab("details","Accents",Group("Entry details","Controls and accents")),
    },
})
local function PinStatus(frame,width,w)
    local panel=U.Panel(frame,0,0,width,156)
    local head=U.Text(panel,"","sectionTitle",14,10,width-28)
    local body=U.Text(panel,"","body",14,40,width-28)
    local open=U.Button(panel,"Manage saved pins",14,114,math.min(220,width-28),function()
        if S.reviewPrivacy or not R.PinsWindow then return end
        K.CloseOptions(); R.PinsWindow.Show()
    end,"primary",30)
    local function Paint()
        local PN,PL=R.Pins,R.PinsLook
        if not PN then return end
        local on=R:Enabled("partyPins")
        local saved=PN.LocalPins()
        local shared=PN.SharedCount and PN.SharedCount() or 0
        head:SetText(("%d saved %s · %d party %s now"):format(#saved,#saved==1 and "pin" or "pins",shared,shared==1 and "pin" or "pins"))
        local lines={}
        if not on then lines[1]="Party pins is off. Saved pins are kept and return when you turn it on."
        elseif #saved==0 then
            local click
            for _,choice in ipairs(PL and PL.CLICKS or {}) do if choice[1]==PL.Pref("localClick") then click=choice[2] end end
            lines[1]="No saved pins yet."..(click and (" "..click.." the world map to place one.") or "")
        elseif S.reviewPrivacy then lines[1]="Saved pin names are hidden during review."
        else
            for i=#saved,math.max(1,#saved-2),-1 do
                lines[#lines+1]=tostring(saved[i].name or "Pin").."  ·  "..(PN.Describe(saved[i]) or "")
            end
        end
        body:SetText(table.concat(lines,"\n"))
        open:SetEnabled(on and R.PinsWindow~=nil)
    end
    if R.Pins then R.Pins.OnChange(function() if panel:IsVisible() then Paint() end end) end
    U.OnRefresh(frame,Paint);Paint()
    return 156
end

AdventurePage("pins",{
    selector={"pins:pin-appearance"},
    previewTitle="Sample personal and group pins",preview=PinSample,previewHeight=300,
    tabs={
        {key="overview",label="Overview",build=PinStatus,buildFirst=true,
            groups={Group("Pin features","Party pins","Waypoint commands"),Group("Place and find pins","Placing and showing")}},
        Tab("alerts","Alerts",Group("Data bar and alerts","Data bar","Sound")),
    },
})
AdventurePage("pings",{
    previewTitle="Sample group map marker",preview=PingSample,previewHeight=300,
    tabs={
        Tab("sending","Sending",Group("Sending and receiving","Map pings")),
        Tab("alerts","Alerts",Group("Incoming alert","Marker and sound")),
        Tab("activity","Activity",Group("Recent activity","Recent pings","Try and reset")),
    },
})
AdventurePage("pinsLook",{
    previewTitle="Pin appearance preview",preview=PinSample,previewHeight=300,
    tabs={
        Tab("map","Map names",Group("Map names","Map text")),
        Tab("manager","Pin window",Group("Pin manager","Window appearance")),
        Tab("new","New pin",Group("Create and rename pins","New pin window appearance")),
        Tab("broker","Data bar",Group("Data bar menu","Data bar menu appearance")),
    },
})
AdventurePage("navigation",{
    previewTitle="Sample route instruction",preview=NavigationSample,previewHeight=330,
    tabs={
        Tab("overview","Overview",Group("Start navigating","Navigation","How to start"),Group("On-screen guidance","What it shows")),
        Tab("travel","Travel",Group("Travel options","Getting there"),Group("Flight behavior","Flights")),
        Tab("arrival","Arrival",Group("Arrival and rerouting","Arriving and leaving the route")),
    },
})
local function RowId(kind) return "npcMapShow" .. kind.id:sub(1, 1):upper() .. kind.id:sub(2) end
local function NpcPicker(parent, width, w)
    local NK = R.NpcKinds
    local sections = {}
    for _, section in ipairs(NK.SECTIONS) do
        local items = {}
        for _, kind in ipairs(NK.LIST) do
            if kind.section == section.id then
                -- the same painting the marker wears, at full size
                items[#items + 1] = { row = RowId(kind), art = (kind.icon:gsub("%-small$", "")), label = kind.label, tip = kind.tip }
            end
        end
        sections[#sections + 1] = { label = section.label, items = items, extra = section.id == "trainers" and "npcMapTrainerClass" or nil }
    end
    return U.MarkerPicker(parent, width, w, sections)
end
Register("npcs",{
    previewTitle="Your map, with the markers you chose",preview=NpcSample,previewHeight=340,
    quickTitle="How they show",quick={Section("How they show")},
    claimed=function()
        local ids = { "npcMapTrainerClass" }
        for _, kind in ipairs(R.NpcKinds.LIST) do ids[#ids + 1] = RowId(kind) end
        return ids
    end,
    collection=NpcPicker,
    groups={{title="Markers",rows={"npcMap","npcs:your-list"}}},
})
Register("npcsList",{
    quick={"npcsList:in-your-list","npcMapReceive"},
    groups={Group("Manage who receives records","Sharing"),Group("Remove records","Remove"),
        Group("Troubleshooting","Checking what the game reports")},
})
Register("guildLocations",{
    intro="Choose what guildmates can see and how often your position updates.",
    previewTitle="Example guild map markers",preview=GuildSample,previewHeight=300,
    quick={"guildLocationsState","guildLocationsInterval"},
    groups={Group("Connection and current status","Right now")},
})
-- Without the provider only the preferences that can be set ahead are offered,
-- collapsed behind one plain explanation.
local function RestedXPNotice(parent,width,w,state)
    local panel=U.Panel(parent,0,0,width,128)
    local disabled=state.addon=="disabled"
    U.Text(panel,disabled and "RestedXP Guides is turned off" or "RestedXP Guides is not installed","sectionTitle",16,14,width-32)
    U.Text(panel,disabled and "Enable it in your AddOns list and reload to use the guide look, waypoint and auto-hide features."
        or "Install RestedXP Guides and reload to use the guide look, waypoint and auto-hide features.","body",16,48,width-32)
    U.Text(panel,"Nothing here is running. Your preferences are kept and can be set in advance below.","supporting",16,92,width-32)
    -- what installing it would add, at a glance
    local features={{"guide","Guide look","The guide window, text and timers in TwichUI's look."},
        {"navigation","Waypoint arrow","The arrow and map waypoint styled to match."},
        {"diagTimeline","Auto-hide","The guide steps aside in combat and other busy moments."}}
    local each=math.floor((width-24)/3)
    -- plain summaries: nothing here is a button, so nothing is boxed like one
    for i,feature in ipairs(features) do
        local x=(i-1)*(each+12)
        local art=parent:CreateTexture(nil,"ARTWORK")
        R.Icons.Apply(art,feature[1],32);U.Place(art,parent,x+4,144,32,32)
        U.Text(parent,feature[2],"controlLabel",x+46,152,each-50)
        U.Text(parent,feature[3],"supporting",x+4,186,each-12)
    end
    return 232
end

S.Register("restedxp",function(w)
    local RS=R.RestedXPSkin
    local state=RS and RS.Status()
    if state and not state.loaded and (state.addon=="missing" or state.addon=="disabled") then
        U.Workspace(w,{
            collection=function(parent,width,owner) return RestedXPNotice(parent,width,owner,state) end,
            detailLabel="Set preferences in advance",
        })
        return
    end
    U.Workspace(w,{
        intro="Customize the installed RestedXP guide and its waypoint arrow.",
        quick={"restedxpSkin","restedxp:restedxp-availability","restedxp:guide-window-look","restedxp:twichui-look-in-restedxp"},
        groups={Group("Guide and quest tracker visibility","Map waypoint","Show and hide automatically","EllesmereUI quest tracker"),
            Group("Reading the guide","Text","Current step","Header and footer","Text size","Spacing","Scroll bar"),
            Group("Guide window","Window background and border"),Group("Waypoint","Waypoint arrow"),
            Group("Timers","Timer bars","Timer bar background and border")},
    })
end)

-- Records, filters, one record's details, and the send and delete actions, all
-- through npcs/Knowledge.lua. Every question holds to the set named when asked.
local function KnowledgeCollection(parent,width,w)
    local KN=R.NpcKnowledge
    local listW=math.floor((width-12)*.58)
    local detailW=width-listW-12
    local PAGE=8
    local flt={text="",map=nil,kind=nil,source="any"}
    local start,selected,clearMap=1,nil,nil
    local list={}
    local refresh

    local top=U.Panel(parent,0,0,width,88)
    local search=C.Input(w.ctx,top,width-160,"",function(value,_,user)
        if not user then return end
        flt.text=value;start=1;refresh()
    end)
    U.Place(search,top,12,10,width-160,32)
    U.Hint(search,"Search by name, place or what they sell")
    local function Choices(kind)
        return function()
            local out={}
            if kind=="map" or kind=="clear" then
                out[1]={label=kind=="map" and "Every area" or "Choose an area",value="all"}
                for _,z in ipairs(KN.Zones()) do out[#out+1]={label=("%s (%d)"):format(z.name,z.count),value=z.map} end
            elseif kind=="kind" then
                out[1]={label="Every service",value="all"}
                for _,k in ipairs(KN.Kinds()) do out[#out+1]={label=("%s (%d)"):format(k.label,k.count),value=k.id} end
            else
                for _,source in ipairs(KN.SOURCES) do out[#out+1]={label=source[2],value=source[1]} end
            end
            return out
        end
    end
    local third=math.floor((width-24-16)/3)
    local function Filter(kind,x,apply)
        local d=C.Dropdown(w.ctx,top,third,Choices(kind),kind=="source" and "any" or "all",function(value) apply(value);start=1;refresh() end,{maxRows=10,searchable=kind=="map"})
        U.Place(d,top,x,48,third,30)
        return d
    end
    local area=Filter("map",12,function(value) flt.map=value~="all" and value or nil end)
    local service=Filter("kind",20+third,function(value) flt.kind=value~="all" and value or nil end)
    local source=Filter("source",28+2*third,function(value) flt.source=value end)
    U.Button(top,"Reset filters",width-140,10,128,function()
        flt.text,flt.map,flt.kind,flt.source="",nil,nil,"any"
        search:SetText("");area:SetValue("all");service:SetValue("all");source:SetValue("any")
        start=1;refresh()
    end,"secondary",32)

    local records=U.Panel(parent,0,0,listW,PAGE*44+52)
    local rows={}
    for i=1,PAGE do
        local row=U.QuietCard(records,8,8+(i-1)*44,listW-16,42)
        row.name=U.Text(row,"","body",8,3,listW*.58)
        row.zone=U.Text(row,"","supporting",8,23,listW*.58)
        row.role=U.Text(row,"","supporting",listW*.62,12,listW*.36-16)
        row.name:SetMaxLines(1);row.zone:SetMaxLines(1);row.role:SetMaxLines(2)
        row:SetScript("OnClick",function(self) if self.entry then selected=self.entry;refresh() end end)
        rows[i]=row
    end
    local summary=U.Text(records,"","supporting",16,PAGE*44+22,listW-220)
    -- the empty list says what would fill it
    local nothing=U.Text(records,"","body",40,150,listW-80)
    nothing:SetJustifyH("CENTER")
    local previous=U.Button(records,"Previous",listW-200,PAGE*44+16,92,function() start=math.max(1,start-PAGE);refresh() end,"secondary",28)
    local following=U.Button(records,"Next",listW-102,PAGE*44+16,90,function() start=start+PAGE;refresh() end,"secondary",28)

    local detail=U.Panel(parent,0,0,detailW,PAGE*44+52)
    local name=U.Text(detail,"","sectionTitle",14,12,detailW-28)
    local facts=U.Text(detail,"","body",14,66,detailW-28)
    name:SetMaxLines(2);facts:SetMaxLines(11)
    local AUDIENCES={{"party","Group"},{"guild","Guild"},{"whisper","Player…"}}
    local function ShareRow(panel,x,y,span,entries,scope,out)
        local buttons={}
        local each=math.floor((span-12)/3)
        for i,entry in ipairs(AUDIENCES) do
            local audience=entry[1]
            local b=U.Button(panel,entry[2],x+(i-1)*(each+6),y,each,function()
                if S.reviewPrivacy or KN.Unavailable(audience) then return end
                local set=entries()
                if #set>0 then KN.Share(set,audience,scope(#set)) end
            end,"secondary",28)
            C.Tooltip(w.ctx,b,{title="Send to "..(audience=="party" and "your group" or audience=="guild" and "your guild" or "a player"),
                text=function() return KN.Unavailable(audience) or "They choose whether to add what you send." end})
            buttons[#buttons+1]={button=b,audience=audience}
            if out then out[#out+1]=b end
        end
        return function(has)
            for _,item in ipairs(buttons) do item.button:SetEnabled(has and not KN.Unavailable(item.audience)) end
        end
    end
    local sendLabel=U.Text(detail,"Send this record","supporting",14,PAGE*44-70,detailW-28)
    local sendButtons={}
    local sendOne=ShareRow(detail,14,PAGE*44-50,detailW-28,function()
        return selected and KN.Row(selected) and {selected} or {}
    end,function() local row=KN.Row(selected);return row and row.name or "this NPC" end,sendButtons)
    local function Present(entry)
        for _,other in ipairs(R.NpcStore.Entries()) do if rawequal(other,entry) then return true end end
        return false,"It's no longer in your list."
    end
    local function Confirm(text,accept,action,valid)
        U.Confirm(w,text,function()
            if not valid or valid() then action() end
            refresh()
        end,{title="Delete records",accept=accept})
    end
    local forgetOne=U.Button(detail,"Delete this record…",14,PAGE*44+14,detailW-28,function()
        local entry=selected
        local row=entry and KN.Row(entry)
        if not row then return end
        Confirm(("Delete %s in %s?\n\nOnly this record is removed. It can be noted again when you deal with it or another user sends it."):format(row.name,row.zone),
            "Delete",function() KN.Forget({entry}) end,function() return Present(entry) end)
    end,"destructive",30)

    local bulk=U.Panel(parent,0,0,width,118)
    U.Section(bulk,"The records shown",14,10,listW-28)
    local shownCount=U.Text(bulk,"","supporting",14,40,listW-28)
    local sendAll=ShareRow(bulk,14,72,math.min(300,listW-180),function() return KN.Entries(list) end,
        function(n) return ("the %d records shown"):format(n) end)
    local forgetAll=U.Button(bulk,"Delete filtered…",14+math.min(300,listW-180)+10,72,150,function()
        if not KN.Active(flt) or #list==0 then return end
        local set=KN.Entries(list)
        Confirm(("Delete the %d records these filters show (%s)?\n\nOnly these go. Your settings and pins are unchanged."):format(#set,KN.Describe(flt)),
            "Delete "..#set,function() KN.Forget(set) end)
    end,"destructive",28)
    U.Section(bulk,"Clear an area",listW+12,10,detailW-24)
    local clearArea=C.Dropdown(w.ctx,bulk,detailW-24,Choices("clear"),"all",function(value)
        clearMap=value~="all" and value or nil;refresh()
    end,{maxRows=10,searchable=true})
    U.Place(clearArea,bulk,listW+12,38,detailW-24,30)
    local clear=U.Button(bulk,"Clear area…",listW+12,76,detailW-24,function()
        if not clearMap then return end
        local set=KN.AreaEntries(clearMap)
        if #set==0 then return end
        local zone=KN.ZoneName(clearMap)
        Confirm(("Clear everything noted in %s?\n\nAll %d records on that map go, whatever the filters show. Other areas stay."):format(zone,#set),
            "Clear "..#set,function() KN.Forget(set);clearMap=nil;clearArea:SetValue("all") end)
    end,"destructive",30)

    refresh=function()
        list=KN.Filter(flt)
        start=math.max(1,math.min(start,math.max(1,math.floor((#list-1)/PAGE)*PAGE+1)))
        local row=selected and KN.Row(selected)
        local visible=false
        for _,item in ipairs(list) do if item==row then visible=true;break end end
        if not visible then selected,row=nil,nil end
        for i,line in ipairs(rows) do
            local value=list[start+i-1]
            line:SetShown(value~=nil);line.entry=value and value.e
            if value then
                line:SetSelected(value.e==selected)
                line.name:SetText(value.name);line.zone:SetText(value.zone.." · "..KN.SourceWord(value));line.role:SetText(value.role)
            end
        end
        local total=KN.Total()
        summary:SetText(#list>0 and ("%d–%d of %d"):format(start,math.min(start+PAGE-1,#list),#list)
            or total==0 and "Nothing noted yet." or "No records match these filters.")
        nothing:SetText(#list>0 and "" or total==0 and "Vendors, trainers and services you deal with are written down here, along with any that other TwichUI users send you."
            or "Nothing matches. Reset filters to see every record.")
        previous:SetEnabled(start>1);following:SetEnabled(start+PAGE-1<#list)
        if row then
            local d=KN.Details(row)
            name:SetText(row.name)
            local text={}
            if d.title then text[#text+1]='"'..d.title..'"' end
            text[#text+1]=table.concat(d.roles,", ")
            text[#text+1]=d.place
            text[#text+1]=d.stock and (d.faction.." · "..d.stock) or d.faction
            text[#text+1]=table.concat(d.sources," ")
            facts:SetText(table.concat(text,"\n"))
        else
            name:SetText("No record selected")
            facts:SetText("Choose a record to see where it stands, what it offers and how it became known.")
        end
        -- actions for a record only when there is one
        sendLabel:SetShown(row~=nil);for _,b in ipairs(sendButtons) do b:SetShown(row~=nil) end
        sendOne(row~=nil);forgetOne:SetShown(row~=nil);forgetOne:SetEnabled(row~=nil)
        shownCount:SetText(("%d of %d records%s"):format(#list,total,KN.Active(flt) and "" or " · filter to delete a set"))
        sendAll(#list>0);forgetAll:SetEnabled(#list>0 and KN.Active(flt)==true)
        clear:SetEnabled(clearMap~=nil)
    end
    U.Place(records,parent,0,96);U.Place(detail,parent,listW+12,96)
    -- Sending or deleting many records at once is occasional work: it opens on request.
    local bulkY,open=96+PAGE*44+60,false
    U.Place(bulk,parent,0,bulkY+40);bulk:Hide()
    local many
    many=U.Button(parent,"Send or delete many records ›",0,bulkY,math.min(width,300),function()
        open=not open
        bulk:SetShown(open);many:SetLabel(open and "‹ Send or delete many records" or "Send or delete many records ›")
        parent:SetHeight(bulkY+(open and 158 or 36));S.Refresh()
    end,"secondary",32)
    if R.NpcStore.OnChange then R.NpcStore.OnChange(function() if top:IsVisible() then refresh() end end) end
    local function Events() refresh() end
    top:SetScript("OnEvent",Events)
    top:SetScript("OnShow",function(self) self:RegisterEvent("GROUP_ROSTER_UPDATE");self:RegisterEvent("PLAYER_GUILD_UPDATE") end)
    top:SetScript("OnHide",function(self) self:UnregisterAllEvents() end)
    if top:IsVisible() then top:GetScript("OnShow")(top) end
    U.OnRefresh(parent,refresh);refresh()
    w.review=w.review or {}
    w.review.selectRecord=function() selected=list[start] and list[start].e;refresh();return selected~=nil end
    return bulkY+36
end

Register("npcsKnowledge",{
    intro="Search the vendors, trainers and services you have recorded or received from other users.",
    collection=KnowledgeCollection,
    fallback=false,
})
