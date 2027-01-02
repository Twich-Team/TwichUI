-- Development-only native component gallery. The shared theme/factories live in the core.
local R = TwichUI
local TL = R.TestLab
local D, C = R.DesignTheme, R.DesignComponents
local Spellcraft = TL.SpellcraftReview
local Highlights = TL.LivingHighlightsGallery
local Databars = TL.DatabarReview
local Materials = TL.StatusBarGallery
local Awakening = TL.AwakeningGallery
local function NewStudio(NAME)
local Studio = {}
local review = {}
local pages = { "Foundations", "Containers", "Controls", "Data Display", "Gameplay Samples", "Motion", "Living Forge", "Living Interface", "Aura Comparison", "Timeflow", "Living Pilot", "Interaction", "Media & Color", "Editor Patterns", "Layout Lab", "Diagnostics" }
if Spellcraft then table.insert(pages, 6, "Spellcraft") end
if Databars and Databars.Available() then table.insert(pages, 6, "Instruments") end
if Materials then table.insert(pages, 7, "Status Bar Materials") end
if Awakening then table.insert(pages, 7, "Forged Awakening") end
if Highlights and Highlights.Available() then table.insert(pages, 7, "Living Highlights") end
local builders, built, nav, resetPaths = {}, {}, {}, {}
local ctx, root, scroll, content, compare, navScroll, navBody, feedback, exportPanel, exportText
local footer, lower, title, subtitle
local current = "Foundations"
local builds = 0

local function Text(p, title, role, color)
    local t = C.Text(ctx, p, role or "body", title, color)
    local style = role or "body"
    t:SetWordWrap(false); t:SetJustifyV("TOP")
    t:SetHeight(math.max(D.Tokens.typography[style].lineHeight, ctx:Get("typography." .. style .. ".size") + 5))
    return t
end

local function At(frame, p, x, y)
    frame:SetPoint("TOPLEFT", p, "TOPLEFT", x or 0, -y)
    if frame.IsObjectType and frame:IsObjectType("FontString") then frame:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -y) end
    return frame
end

local function Span(t, p, x, y, right)
    At(t, p, x, y); t:SetPoint("TOPRIGHT", p, "TOPRIGHT", -(right or 0), -y)
    return t
end

local function Heading(p, title, y)
    Span(Text(p, title, "sectionTitle", "titleText"), p, 0, y)
    local line = C.Divider(ctx, p); At(line, p, 0, y + 31); line:SetPoint("RIGHT", p, "RIGHT"); line:SetAlpha(.5)
end

local function Button(p, text, x, y, w, fn, kind)
    return At(C.Button(ctx, p, text, w, kind or "secondary", fn), p, x, y)
end

local function Info(p, text, y)
    local t = Span(Text(p, text, "supporting", "supportText"), p, 0, y)
    t:SetWordWrap(true); t:SetHeight(42)
    return t
end

local function TuneNumber(p, title, path, x, y, width, lo, hi, step)
    local value = At(Text(p, "", "controlLabel"), p, x, y)
    local syncing = false
    local slider = At(C.Slider(ctx, p, width, lo, hi, step, ctx:Get(path), function(v)
        if not syncing and v ~= ctx:Get(path) and not ctx.canonical then ctx:Set(path, v) end
    end), p, x, y + 25)
    ctx:Bind(p, function()
        if syncing then return end
        syncing = true
        local v = ctx:Get(path); value:SetText(title .. "  " .. string.format("%.2f", v))
        slider:SetValue(v)
        if slider.SetEnabled then slider:SetEnabled(not ctx.canonical) end
        syncing = false
    end)
    return slider
end

local function TrackPaths(name, paths) resetPaths[name] = paths end

function builders.Foundations(p)
    Heading(p, "Core palette", 0)
    local keys = { "background", "surface", "elevatedSurface", "warmSurface", "agedBrass", "antiqueGold", "moonlitSlate", "ironDivider", "warmIvory", "mutedSilver" }
    for i, key in ipairs(keys) do
        local y = 42 + (i - 1) * 36
        local swatch = At(C.Frame(ctx, "Frame", p), p, 0, y); swatch:SetSize(70, 28); C.Fill(ctx, swatch, key)
        local t = At(Text(p, "", "controlLabel"), p, 82, y + 5)
        ctx:Bind(p, function() t:SetText(key .. "    " .. ctx:Hex(key)) end)
    end
    Heading(p, "Typography", 420)
    local roles = { "windowTitle", "sectionTitle", "navigation", "controlLabel", "body", "table", "tableHeader", "supporting", "tooltip", "gameplayName", "gameplayValue" }
    for i, role in ipairs(roles) do
        local y = 460 + (i - 1) * 57
        local spec = D.Tokens.typography[role]
        local stamp = Span(Text(p, "", "supporting", "supportText"), p, 0, y)
        local sample = Span(Text(p, "Arielinde — Emberweave Staff · 478,960 / 12.75", role), p, 0, y + 20)
        ctx:Bind(p, function()
            local status, actual, size = ctx:FontStatus(sample)
            stamp:SetText(role .. " · " .. (size and string.format("%.0f",size) or "?") .. " · " .. (actual and actual:match("[^/\\]+$") or "unavailable")
                .. (status == "assigned" and "" or " · " .. tostring(status)))
            sample:SetHeight(math.max(spec.lineHeight, ctx:Get("typography." .. role .. ".size") + 5))
        end)
    end
    Info(p, "À bientôt · Straße · Łódź · Ελληνικά · Кириллица · 日本語 · 中文 · 한글", 1095)
    Heading(p, "Material tiles and opacity", 1140)
    local materials = { "worked_iron", "charcoal_leather", "charcoal_panel", "warm_charcoal_bronze" }
    for i, material in ipairs(materials) do
        local y = 1183 + (i - 1) * 160
        At(Text(p, material, "controlLabel"), p, 0, y)
        local one = At(C.Frame(ctx, "Frame", p), p, 0, y + 26); one:SetSize(64, 64)
        local art = C.Art(ctx, one, "Materials/" .. material); art:SetAllPoints()
        local two = At(C.Frame(ctx, "Frame", p), p, 76, y + 26); two:SetSize(128, 128)
        local art2 = C.Art(ctx, two, "Materials/" .. material); art2:SetAllPoints()
        local tiled = At(C.Panel(ctx, p, false, material), p, 216, y + 26); tiled:SetPoint("RIGHT", p, "RIGHT"); tiled:SetHeight(128)
    end
    Heading(p, "Material scale specimen", 1840)
    Info(p, "128 logical (kit 1×) and 256 logical (kit 2×) · compare with the tiled swatches above.", 1880)
    local materialOne = At(C.Panel(ctx, p, true), p, 0, 1920); materialOne:SetSize(128, 128)
    local materialTwo = At(C.Panel(ctx, p, true), p, 140, 1920); materialTwo:SetSize(256, 256)
    local artOne = C.Art(ctx, materialOne, "Materials/charcoal_panel"); artOne:SetPoint("TOPLEFT",4,-4); artOne:SetPoint("BOTTOMRIGHT",-4,4)
    local artTwo = C.Art(ctx, materialTwo, "Materials/charcoal_panel"); artTwo:SetPoint("TOPLEFT",4,-4); artTwo:SetPoint("BOTTOMRIGHT",-4,4)
    ctx:Bind(p, function()
        local path = D.Asset("Materials/" .. ctx:Get("material.window"))
        artOne:SetTexture(path); artTwo:SetTexture(path)
    end)
    Heading(p, "Background opacity", 2200)
    review.backgrounds={}
    local backdrops = { { .07, .08, .10 }, { .92, .83, .74 }, { .43, .29, .16 } }
    for i, rgb in ipairs(backdrops) do
        local host = At(C.Frame(ctx, "Frame", p), p, 0, 2240 + (i - 1) * 94)
        host:SetPoint("RIGHT", p, "RIGHT"); host:SetHeight(86); review.backgrounds[i]=host
        local back = host:CreateTexture(nil, "BACKGROUND"); back:SetAllPoints(); back:SetColorTexture(unpack(rgb))
        if i == 3 then
            for j = 1, 8 do
                local stripe = host:CreateTexture(nil, "BACKGROUND", nil, 1); stripe:SetColorTexture(.64, .52, .22, .8)
                stripe:SetSize(24, 86); stripe:SetPoint("LEFT", 22 + (j - 1) * 48, 0)
            end
        end
        local panel = At(C.Panel(ctx, host, false, nil, "gameplayOverlay"), host, 12, 10)
        panel:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -12, 10)
        At(Text(panel, ({ "Dark", "Bright", "Busy" })[i] .. " scene · Body text  12.75", "body"), panel, 12, 16)
    end
    Heading(p, "Scratch theme tuning", 2540)
    At(Text(p, "Body text hex", "controlLabel"), p, 0, 2581)
    local color = At(C.Input(ctx, p, 150, ctx:Hex("bodyText"), function(v, valid, user)
        if valid and user and not ctx.canonical then ctx:Set("palette.warmIvory", v:upper()) end
    end, function(v) return D.Valid("palette.warmIvory", v) end), p, 0, 2607)
    ctx:Bind(p, function()
        if ctx.canonical then color:ClearFocus() end
        color:SetEnabled(not ctx.canonical)
        if not color:HasFocus() then color:SetText(ctx:Hex("bodyText")) end
    end)
    At(Text(p, "Window material", "controlLabel"), p, 172, 2581)
    local drop = At(C.Dropdown(ctx, p, 192, materials, ctx:Get("material.window"), function(v) if not ctx.canonical then ctx:Set("material.window", v) end end), p, 172, 2607)
    ctx:Bind(p, function() drop:SetValue(ctx:Get("material.window")); drop:SetEnabled(not ctx.canonical) end)
    TuneNumber(p, "Window opacity", "opacity.window", 0, 2650, 156, .65, 1, .01)
    TuneNumber(p, "Body size", "typography.body.size", 172, 2650, 160, 13, 26, 1)
    TuneNumber(p, "Spacing lg", "spacing.lg", 0, 2710, 156, 4, 32, 1)
    local rhythm = At(C.Frame(ctx, "Frame", p), p, 172, 2720); rhythm:SetSize(150, 30)
    local left = C.Text(ctx, rhythm, "body", "A"); left:SetPoint("LEFT")
    local right = C.Text(ctx, rhythm, "body", "B")
    ctx:Bind(p, function() right:ClearAllPoints(); right:SetPoint("LEFT", left, "RIGHT", ctx:Get("spacing.lg"), 0) end)
    TrackPaths("Foundations", { "palette.warmIvory", "material.window", "opacity.window", "typography.body.size", "spacing.lg" })
    return 2780
end

function builders.Containers(p)
    Heading(p, "Modular window", 0)
    Info(p, "Resize the specimen. Inspect the corners, rail joins and material grain.", 39)
    local sample = At(C.Panel(ctx, p, true), p, 0, 100); sample:SetSize(400, 245)
    local reveal=C.BindReveal(ctx,sample)
    Span(Text(sample, "Adventure Center", "windowTitle"), sample, 22, 22, 56)
    local close = C.Button(ctx, sample, "×", 32, "secondary", function() sample:Hide() end)
    close:SetPoint("TOPRIGHT", sample, "TOPRIGHT", -16, -16)
    local divider = C.Divider(ctx, sample); At(divider, sample, 18, 61); divider:SetPoint("RIGHT", -18, 0)
    Span(Text(sample, "Daily objectives", "sectionTitle"), sample, 22, 74, 22)
    local sf, sc = C.Scroll(ctx, sample); sf:SetPoint("TOPLEFT", 22, -108); sf:SetPoint("BOTTOMRIGHT", -35, 19)
    sc:SetHeight(220)
    for i = 1, 6 do At(C.Check(ctx, sc, "Objective " .. i, i % 2 == 0), sc, 0, (i - 1) * 34) end
    local after, composition
    local function Resize(w, h)
        sample:SetSize(math.max(240, math.min(w, p:GetWidth())), h); sample:Show();reveal()
        if after then
            local y=100+h+26; after:ClearAllPoints(); after:SetPoint("TOPLEFT",p,"TOPLEFT",0,-y); after:SetWidth(p:GetWidth()); review.panelY=y
            review.compositionY=y+525; composition:ClearAllPoints(); composition:SetPoint("TOPLEFT",p,"TOPLEFT",0,-review.compositionY); composition:SetWidth(p:GetWidth())
            if p:GetHeight()~=review.compositionY+760 then p:SetHeight(review.compositionY+760) end
        end
        ctx:Refresh()
    end
    review.frame = Resize; review.sample = sample
    Button(p, "Compact", 0, 60, 104, function() Resize(300, 220) end)
    Button(p, "Wide", 112, 60, 104, function() Resize(640, 235) end)
    Button(p, "Tall", 224, 60, 104, function() Resize(380, 390) end)
    p:HookScript("OnSizeChanged", function() Resize(math.min(sample:GetWidth(), p:GetWidth()), sample:GetHeight()) end)
    after=C.Frame(ctx,"Frame",p); after:SetHeight(520)
    Heading(after, "Panel, tooltip and popover", 0)
    local panel = At(C.Panel(ctx, after, false, "charcoal_leather"), after, 0, 42); panel:SetSize(320, 90)
    At(Text(panel, "A quiet secondary surface", "sectionTitle"), panel, 12, 12)
    local hover = Button(panel, "Hover for details", 12, 45, 168, nil)
    local tip=C.Tooltip(ctx,hover,{title="Emberweave Staff",text="Synthetic item details",icon=135145,width=264,color="accentText"})
    local pop
    local trigger=Button(after,"Open popover",0,180,160,function() if pop:IsShown() then pop:Close() else pop:Open() end end)
    pop=C.Popover(ctx,trigger,{title="Confirm a mock action?",text="This is an isolated gallery sample.",actionLabel="Confirm",width=310})
    review.tip,review.pop=tip,pop
    p:HookScript("OnHide", function() tip:Hide(); pop:Hide() end)
    -- the map pins' card in its three uses, on the instruments' surface
    Heading(after, "Map pin card", 236)
    local function Card(x, spec, choose)
        local card=C.MapCard(ctx,after,choose); At(card,after,x,270); card:SetCard(spec); card:Show(); return card
    end
    review.mapCards={
        Card(0,{title="Morley Bates",icon=133971,detail="Fungus Vendor",notes={"Sells food and drink"},footer="Click for actions"}),
        Card(280,{items={{icon=136241,title="Arthur Moore",detail="Leatherworking trainer"},
            {icon=134366,title="Killian Hagey",detail="Skinning trainer"}}},function() end),
        Card(560,{title="Salazar Bloch",icon=133744,detail="Book Dealer",actions={
            {label="Show items for sale",icon=R.PATH..[[media\npcs\menu-vendor-stock]]},
            {label="Set waypoint",icon=R.PATH..[[media\npcs\menu-set-waypoint]]},
            {label="Pin this place",icon=R.PATH..[[media\npcs\menu-pin-place]],enabled=false},
            {label="Forget this NPC",icon=R.PATH..[[media\npcs\menu-forget-npc]],danger=true}}}),
    }
    composition=C.Frame(ctx,"Frame",p); composition:SetHeight(760)
    Heading(composition,"Auction House composition",0)
    local auction=C.Panel(ctx,composition,true); At(auction,composition,0,42); auction:SetPoint("TOPRIGHT",composition,"TOPRIGHT",0,-42); auction:SetHeight(314)
    review.auctionComposition=auction
    At(Text(auction,"Auction House", "windowTitle"),auction,18,14)
    local browse=At(C.Button(ctx,auction,"Browse",142,"nav",nil),auction,14,55); browse:SetIcon(133784); browse:SetSelected(true)
    At(C.Button(ctx,auction,"Weapons",142,"nav",nil),auction,14,93)
    At(C.Button(ctx,auction,"Armor",142,"nav",nil),auction,14,131)
    At(C.Input(ctx,auction,180,"Search items…",nil),auction,170,55)
    local mini=C.Table(ctx,auction,{{key="name",label="Item",fraction=.7,min=125,icon=true},{key="price",label="Price",fraction=.3,min=72,numeric=true,coin=true}},3,nil,{sortKey="price"})
    mini:SetPoint("TOPLEFT",170,-100); mini:SetPoint("TOPRIGHT",-16,-100)
    -- Include the table footer and the inner window margin in the measured composition height.
    auction:SetHeight(100+mini:GetHeight()+22)
    mini:SetItems({{id=1,name="Iron axe",icon=132400,price=141},{id=2,name="Mooncloth",icon=132889,price=2100},{id=3,name="Staff",icon=135145,price=10442}})
    Heading(composition,"Reminders composition",375)
    review.remindersY=375
    local rem=C.Panel(ctx,composition,true); At(rem,composition,0,415); rem:SetPoint("TOPRIGHT",composition,"TOPRIGHT",0,-415); rem:SetHeight(300)
    review.remindersComposition=rem
    At(Text(rem,"Reminders", "windowTitle"),rem,18,16)
    local chosen=At(C.Button(ctx,rem,"Low health",146,"nav",nil),rem,14,58); chosen:SetSelected(true)
    At(C.Button(ctx,rem,"Ready check",146,"nav",nil),rem,14,96)
    At(C.Check(ctx,rem,"Enabled",true,nil,true),rem,170,62)
    At(C.Dropdown(ctx,rem,160,{"Icon","Text","Both"},"Both",nil),rem,170,106)
    local navRule=C.Frame(ctx,"Frame",rem); navRule:SetWidth(1); navRule:SetPoint("TOPLEFT",161,-56); navRule:SetPoint("BOTTOMLEFT",161,18); C.Fill(ctx,navRule,"separator",.5)
    local settingsRule=C.Frame(ctx,"Frame",rem); C.Fill(ctx,settingsRule,"separator",.55)
    local preview=C.Floating(ctx,rem); preview:SetPoint("BOTTOMRIGHT",rem,"BOTTOMRIGHT",-18,18)
    At(Text(preview,"Live preview", "sectionTitle"),preview,12,10)
    local scene=C.Frame(ctx,"Frame",preview); scene:SetSize(160,52); scene:SetPoint("CENTER",preview,"CENTER",0,-14)
    At(C.Socket(ctx,scene,44,135940),scene,0,4); At(Text(scene,"Low health", "body"),scene,56,17)
    local function PlacePreview()
        local side=rem:GetWidth()>=660
        preview:ClearAllPoints(); preview:SetPoint("TOPLEFT",rem,"TOPLEFT",side and 414 or 170,side and -57 or -156); preview:SetPoint("BOTTOMRIGHT",rem,"BOTTOMRIGHT",-18,18)
        settingsRule:ClearAllPoints()
        if side then settingsRule:SetWidth(1); settingsRule:SetPoint("TOPLEFT",rem,"TOPLEFT",402,-56); settingsRule:SetPoint("BOTTOMLEFT",rem,"BOTTOMLEFT",402,18)
        else settingsRule:SetHeight(1); settingsRule:SetPoint("TOPLEFT",rem,"TOPLEFT",170,-145); settingsRule:SetPoint("TOPRIGHT",rem,"TOPRIGHT",-18,-145) end
    end
    rem:HookScript("OnSizeChanged",PlacePreview); PlacePreview()
    Resize(400,245)
    return p:GetHeight()
end

function builders.Controls(p)
    local left = C.Frame(ctx, "Frame", p); left:SetHeight(500)
    local right = C.Frame(ctx, "Frame", p); right:SetHeight(500)
    Heading(left, "Buttons and navigation", 0)
    local status = Info(left, "Select any enabled control.", 42)
    local function Set(s) status:SetText(s) end
    review.primary = Button(left, "Primary action", 0, 70, 142, function() Set("Primary action delivered immediately") end, "primary")
    Button(left, "Secondary", 150, 70, 112, function() Set("Secondary action delivered") end)
    review.disabled = Button(left, "Disabled", 270, 70, 94); review.disabled:Disable()
    Button(left, "Short", 0, 110, 82, function() Set("Short width") end)
    Button(left, "Medium width", 90, 110, 144, function() Set("Medium width") end)
    local wide = Button(left, "Wide control · inspect cap stability", 0, 150, 320, function() Set("Wide action delivered") end)
    wide:SetPoint("RIGHT", left, "RIGHT")
    local tabs = {}
    for i, name in ipairs({ "General", "Preview", "Details" }) do
        tabs[i] = Button(left, name, (i - 1) * 120, 195, 112, function()
            for j, tab in ipairs(tabs) do tab:SetSelected(i == j) end
            Set(name .. " selected")
        end)
    end
    tabs[1]:SetSelected(true); review.tabs = tabs
    At(C.Navigation(ctx, left, "Selected navigation", 220, function() Set("Navigation selected") end, {height=36,icon=133784,count=12}), left, 0, 240):SetSelected(true)
    review.focusButton=At(C.Button(ctx,left,"Focus",88,"secondary",nil),left,228,240); review.focusButton:SetFocused(true)
    Heading(right, "Fields and switches", 0)
    Info(right, "Edit fields · Tab moves focus · Escape exits.", 42)
    local a = At(C.Input(ctx, right, 316, "Emberweave Staff", function(v, ok, user) if user then Set("Name: " .. v) end end), right, 0, 80)
    local b = At(C.Input(ctx, right, 150, "12.75", function(v, ok, user) if user then Set(ok and ("Value: " .. v) or "Invalid: enter a positive number") end end,
        function(v) local n = tonumber(v); return n and n >= 0 end), right, 0, 120)
    At(Text(right, "Enter a positive number", "supporting", "supportText"), right, 160, 126)
    review.focusField,review.numericField=a,b
    a:SetScript("OnTabPressed", function() b:SetFocus() end); b:SetScript("OnTabPressed", function() a:SetFocus() end)
    At(C.Dropdown(ctx, right, 210, { "All qualities", "Rare", "Epic" }, "All qualities", function(v) Set("Filter: " .. v) end), right, 0, 163)
    At(C.Check(ctx, right, "Enabled switch", true, function(v) Set("Switch: " .. tostring(v)) end, true), right, 0, 215)
    At(C.Check(ctx, right, "Unchecked", false, function(v) Set("Checked: " .. tostring(v)) end), right, 0, 258)
    At(C.Check(ctx, right, "Disabled checked", true), right, 0, 301):Disable()
    At(C.Check(ctx, right, "Disabled switch", false, nil, true), right, 0, 344):Disable()
    local value = At(Text(right, "72%", "controlLabel"), right, 0, 395)
    At(C.Slider(ctx, right, 300, 0, 100, 1, 72, function(v) value:SetText(math.floor(v) .. "%"); Set("Slider: " .. math.floor(v)) end), right, 0, 424)
    Info(right, "Drag the slider or use the mouse wheel over it.", 455)
    Heading(left, "Scrollbar · standard and compact", 294)
    local narrow, narrowEntries = C.Scroll(ctx, left, "compact")
    narrow:SetSize(120, 150); narrow:SetPoint("TOPRIGHT", left, "TOPRIGHT", -(D.Tokens.geometry.scrollbarWidth + D.Tokens.geometry.scrollbarGap), -338)
    narrowEntries:SetHeight(12 * 30)
    for i = 1, 12 do At(Text(narrowEntries, "Compact row " .. i, "supporting"), narrowEntries, 4, (i - 1) * 30 + 6) end
    local specimen, entries = C.Scroll(ctx, left)
    specimen:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -338); specimen:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -(D.Tokens.geometry.scrollbarWidth + D.Tokens.geometry.scrollbarGap + 164), 8)
    entries:SetHeight(12 * 30); review.specimen = specimen
    for i, name in ipairs({ "Weapons", "Armor", "Containers", "Consumables", "Trade Goods", "Recipes", "Gems", "Quest Items", "Miscellaneous", "Mounts", "Companions", "Reagents" }) do
        At(Text(entries, name, "body"), entries, 8, (i - 1) * 30 + 4)
        local rule = C.Divider(ctx, entries); At(rule, entries, 8, i * 30); rule:SetPoint("RIGHT", entries, "RIGHT", -8, 0); rule:SetAlpha(.28)
    end
    local matrix=C.Frame(ctx,"Frame",p); matrix:SetHeight(420)
    Heading(matrix,"Input state specimens",0)
    Info(matrix,"Move over a ready field, click to focus, then use Tab / Shift-Tab or Escape. Invalid examples include the error text.",40)
    review.inputMatrix={}
    local ready={}
    local function Nonempty(v) return #v > 0 end
    local function PositiveNumber(v) local n=tonumber(v); return n and n>0 end
    for i,spec in ipairs({
        {"Search","Copper","",Nonempty,"Search text required",32},
        {"Numeric","12.75","-2",PositiveNumber,"Enter a positive number",32},
        {"Compact numeric","12","0",PositiveNumber,"Enter a positive number",22},
    }) do
        local y=86+(i-1)*104
        At(Text(matrix,spec[1],"controlLabel"),matrix,0,y)
        local row={name=spec[1],fields={}}
        for j,label in ipairs({"Ready","Invalid","Disabled"}) do
            local x=(j-1)*120
            At(Text(matrix,label,"supporting"),matrix,x,y+21)
            local field=At(C.Input(ctx,matrix,112,j==2 and spec[3] or spec[2],nil,spec[4]),matrix,x,y+39)
            field:SetHeight(spec[6])
            if j==3 then field:Disable() end
            row.fields[j]=field
        end
        At(Text(matrix,spec[5],"supporting","error"),matrix,120,y+39+spec[6])
        review.inputMatrix[i]=row
        ready[i]=row.fields[1]
    end
    -- Native Tab transitions on the interactive column, including reverse traversal.
    for i,field in ipairs(ready) do
        field:SetScript("OnTabPressed",function()
            local step=IsShiftKeyDown() and -1 or 1
            ready[(i-1+step)%#ready+1]:SetFocus()
        end)
    end
    local extra=C.Frame(ctx,"Frame",p); extra:SetHeight(1240)
    Heading(extra,"Dropdown variations",0)
    local standard={"All items","Weapons","Armor","Consumables","Trade goods","Miscellaneous"}
    local category=R.PATH..[[media\auction\categories\]]
    local illustrated={{label="Weapons",icon=category.."weapon-two-hand-sword",illustrated=true},{label="Armor",icon=category.."armor-cloth",illustrated=true},{label="Consumables",icon=category.."consumable-flask",illustrated=true},{label="Trade goods",icon=category.."trade-metal-stone",illustrated=true},{label="Miscellaneous",icon=category.."misc-reagents",illustrated=true,disabled=true}}
    local quality={{label="Poor",color={.62,.62,.62}},{label="Common",color={1,1,1}},{label="Uncommon",color={.12,1,0}},{label="Rare",color={0,.44,.87}},{label="Epic",color={.64,.21,.93}}}
    local search={{label="Cloth",icon=132889},{label="Leather",icon=134252},{label="Ore",icon=134572},{label="Herbs",icon=134190},{label="Gems",icon=134105},{label="Enchanting",icon=132924},{label="Cooking",icon=133971},{label="Coins",icon=133784},{label="Miscellaneous",icon=133639}}
    review.dropdowns={}
    for i, spec in ipairs({{"Standard",standard,"Consumables"},{"Illustrated",illustrated,"Weapons"},{"Quality colors",quality,"Uncommon"},{"Searchable",search,"Leather",{searchable=true,maxRows=5,placeholder="Search materials…"}},{"Scrollable menu",search,"Cloth",{maxRows=4}},{"Short menu near edge",{"Icon","Text","Both"},"Both"}}) do
        local y=44+(i-1)*78
        At(Text(extra,spec[1],"controlLabel"),extra,0,y)
        review.dropdowns[i]=At(C.Dropdown(ctx,extra,270,spec[2],spec[3],nil,spec[4]),extra,0,y+24)
    end
    review.dropdownY={}
    local hierarchy={{"all","All Categories","npc:balance-scales",0},{"weapons","Weapons","auction:weapon-two-hand-sword",0},
        {"swords","Swords","auction:weapon-two-hand-sword",1},{"armor","Armor","auction:armor-cloth",0},{"cloth","Cloth","auction:armor-cloth",1}}
    local categoryValue="swords"
    review.dropdowns[7]=At(R.QuietForged.Dropdown(extra,270,function() return hierarchy end,function() return categoryValue end,function(v) categoryValue=v end,{art=true,search=true,maxRows=5,width=300,context=ctx}),extra,0,1644)
    At(Text(extra,"Production searchable category dropdown","controlLabel"),extra,0,1620);review.dropdownY[7]=1644
    local many={Cloth=true,Leather=true}
    review.dropdowns[8]=At(C.Dropdown(ctx,extra,270,search,many,function(v) many=v end,{multiple=true,searchable=true,maxRows=4}),extra,0,1724)
    At(Text(extra,"Multiple selection","controlLabel"),extra,0,1700);review.dropdownY[8]=1724
    Heading(extra,"Loading and progress",530)
    review.loaders={}
    for i, style in ipairs({"forged_ring","arcane_ring","turning_hourglass"}) do
        local x=(i-1)*116
        review.loaders[i]=At(C.Loading(ctx,extra,48,style),extra,x+22,575)
        At(Text(extra,({"Forged Ring","Arcane Ring","Hourglass"})[i],"supporting"),extra,x,630)
    end
    review.loadingY=530
    review.inlineLoader=At(C.Loading(ctx,extra,18),extra,0,670); At(Text(extra,"Refreshing…","body"),extra,26,670)
    At(C.Progress(ctx,extra,320,24,{.53,.40,.25},60,"12 of 20"),extra,0,708)
    review.spinnerY=760
    Heading(extra,"Spinner artwork · logical sizes",review.spinnerY)
    local spinnerSizes={16,20,24,32,48}
    review.smallLoaders,review.stationaryLoaders={},{}
    for j,size in ipairs(spinnerSizes) do
        local t=At(Text(extra,tostring(size).." px","supporting"),extra,112+(j-1)*61,804); t:ClearAllPoints(); t:SetPoint("TOPLEFT",extra,"TOPLEFT",112+(j-1)*61,-804); t:SetWidth(57); t:SetJustifyH("CENTER")
    end
    for i,style in ipairs({"forged_ring","arcane_ring","turning_hourglass"}) do
        for row=1,2 do
            local y=832+((i-1)*2+row-1)*60
            local label=At(Text(extra,({"Forged","Arcane","Hourglass"})[i]..(row==1 and " · still" or " · moving"),"supporting"),extra,0,y+18)
            label:ClearAllPoints(); label:SetPoint("TOPLEFT",extra,"TOPLEFT",0,-y-10); label:SetWidth(106);label:SetHeight(40);label:SetWordWrap(true)
            for j,size in ipairs(spinnerSizes) do
                local loader=At(C.Loading(ctx,extra,size,style),extra,112+(j-1)*61+(57-size)/2,y+(48-size)/2)
                if row==1 then loader:SetReviewStationary(true); review.stationaryLoaders[#review.stationaryLoaders+1]=loader
                else review.smallLoaders[#review.smallLoaders+1]=loader; loader.reviewY=y end
            end
        end
    end
    review.shortScrollY=1210
    local tall, tallContent=C.Scroll(ctx,extra); tall:SetSize(320,86); At(tall,extra,0,review.shortScrollY); tallContent:SetHeight(240)
    for i=1,8 do At(Text(tallContent,"Scroll entry "..i,"body"),tallContent,0,(i-1)*28) end
    review.shortScroll=tall
    review.bookmarksY=1340
    if C.ListMarker then
        Heading(extra,"Forged list markers",review.bookmarksY)
        review.bookmarks={}
        for i,size in ipairs({16,24}) do
            local y=review.bookmarksY+62+(i-1)*46
            At(Text(extra,size.." px","supporting"),extra,0,y+8)
            for j,state in ipairs({{false,"normal"},{true,"normal"},{false,"hover"},{true,"hover"}}) do
                local marker=At(C.ListMarker(ctx,extra,size,{listed=state[1],title="Saved lists",text="Synthetic list membership"}),extra,88+(j-1)*84,y)
                marker:SetReviewState(state[2]);review.bookmarks[#review.bookmarks+1]={button=marker,state=state[2]}
            end
        end
        for j,label in ipairs({"Unset","Set","Unset hover","Set hover"}) do At(Text(extra,label,"supporting"),extra,84+(j-1)*84,review.bookmarksY+38) end
        for j,state in ipairs({"pressed","focused","disabled"}) do
            local y=review.bookmarksY+160
            local label=At(Text(extra,state,"supporting"),extra,20+(j-1)*140,y)
            for i,listed in ipairs({false,true}) do
                local marker=At(C.ListMarker(ctx,extra,16,{listed=listed,title="Saved lists",text="Synthetic interaction state"}),extra,20+(j-1)*140+(i-1)*46,y+26)
                marker:SetReviewState(state);review.bookmarks[#review.bookmarks+1]={button=marker,state=state}
            end
        end
        extra:HookScript("OnShow",function()
            for _,sample in ipairs(review.bookmarks) do sample.button:SetReviewState(sample.state) end
        end)
    end
    if C.LineChart then
        Heading(extra,"Line chart",1860)
        local chart=At(C.LineChart(ctx,extra,420,180),extra,0,1900)
        chart:SetData({{label="Worst",role="supportText",points={{0,22},{10,31},{20,26},{30,74},{40,28},{50,33}}},
            {label="Average",points={{0,16},{10,17},{20,18},{30,24},{40,17},{50,18}}}},
            {formatX=function(x) return x.." s" end,formatY=function(y) return ("%.0f ms"):format(y) end})
        review.lineChart=chart
    end
    local function LoadingVisibility()
        local top=scroll:GetVerticalScroll(); local y=review.extrasY or 520
        local visible=p:IsVisible() and top<y+730 and top+scroll:GetHeight()>y+570
        for _,loader in ipairs(review.loaders) do loader:SetActive(visible) end
        review.inlineLoader:SetActive(visible)
        for _,loader in ipairs(review.smallLoaders) do
            loader:SetActive(p:IsVisible() and top<y+loader.reviewY+48 and top+scroll:GetHeight()>y+loader.reviewY)
        end
    end
    scroll:HookScript("OnVerticalScroll",LoadingVisibility); p:HookScript("OnShow",LoadingVisibility); p:HookScript("OnHide",LoadingVisibility)
    local function Reflow()
        local width = p:GetWidth()
        if width <= 0 then return end
        local side = width >= 800
        local column = side and (width - 18) / 2 or width
        left:ClearAllPoints(); left:SetPoint("TOPLEFT", p, "TOPLEFT"); left:SetWidth(column)
        right:ClearAllPoints()
        if side then right:SetPoint("TOPLEFT", left, "TOPRIGHT", 18, 0)
        else right:SetPoint("TOPLEFT", left, "BOTTOMLEFT", 0, -16) end
        right:SetWidth(column)
        local y = side and 520 or 1020
        review.inputMatrixY=y
        matrix:ClearAllPoints(); matrix:SetPoint("TOPLEFT",p,"TOPLEFT",0,-y); matrix:SetWidth(width)
        y=y+440
        review.extrasY=y; extra:ClearAllPoints(); extra:SetPoint("TOPLEFT",p,"TOPLEFT",0,-y); extra:SetWidth(width)
        local height=y+2110
        if p:GetHeight() ~= height then p:SetHeight(height) end
        LoadingVisibility()
    end
    p:HookScript("OnSizeChanged", Reflow)
    Reflow()
    return p:GetHeight()
end

builders["Data Display"] = function(p)
    Heading(p, "Auction House sample", 0)
    Info(p, "Synthetic items · no auction or market data", 40)
    local tableFrame,items
    At(Text(p, "Search items", "controlLabel"), p, 0, 65)
    local search = At(C.Input(ctx, p, 210, "", function(v) if tableFrame then tableFrame:SetQuery(v) end end), p, 0, 88)
    local quality = At(C.Dropdown(ctx, p, 144, { "All qualities", "Rare only" }, "All qualities", function(v)
        tableFrame:SetFilter(v == "Rare only" and function(item) return item.quality == 3 end or nil)
    end), p, 218, 88)
    local dense = At(C.Check(ctx, p, "Compact rows", false, function(v) tableFrame:SetDense(v) end), p, 370, 88)
    local columns = {
        { key = "name", label = "Item", fraction = .80, min = 132, compactMin = 185, icon = true },
        { key = "reqLevel", label = "Req. level", shortLabel = "Req. lvl", labelWidth = 84, numeric = true, fraction = .04, min = 84, compactMin = 68 },
        { key = "level", label = "Item level", shortLabel = "iLvl", labelWidth = 84, numeric = true, fraction = .04, min = 82, compactMin = 50 },
        { key = "count", label = "Available", shortLabel = "Qty", labelWidth = 84, numeric = true, fraction = .04, min = 80, compactMin = 48 },
        { key = "price", label = "Lowest price", shortLabel = "Price", labelWidth = 132, numeric = true, fraction = .08, min = 145, compactMin = 122, coin = true },
    }
    local detail = Text(p, "Select an item to inspect its full name and exact price.", "supporting", "supportText")
    detail:SetWordWrap(true); detail:SetHeight(40)
    tableFrame = At(C.Table(ctx, p, columns, 8, function(item)
        detail:SetText(item and (item.name .. "  ·  " .. item.count .. " available  ·  " .. C.CoinText(item.price)) or "Select an item to inspect its full name and exact price.")
    end, { sortKey = "price", ascending = true, retry=function() tableFrame:SetItems(items); tableFrame:SetState("ready") end }), p, 0, 134)
    local names = { "Beaten Battle Axe", "Blacksmith Hammer", "Billy Club", "Beatstick", "Arclight Spanner", "Boot Knife", "Blunt Claymore", "Balanced Throwing Dagger", "Battered Mallet", "Bastard Sword", "Blazing Wand", "Frostbloom Signet", "Emberweave Staff of the Ancient Ironbound Adventurer", "Mooncloth Bag" }
    local prices = { 72, 100, 110, 150, 207, 300, 454, 548, 600, 640, 672, 10850, 123405, 128400 }
    local reqLevels = { 3, 1, 4, 3, 0, 3, 12, 3, 14, 1, 12, 24, 40, 0 }
    local levels = { 8, 1, 9, 8, 10, 8, 17, 8, 19, 4, 17, 29, 45, 1 }
    local quantities = { 16, 3, 7, 16, 35, 4, 3, 4, 14, 15, 51, 6, 2, 7 }
    local icons = { 132400, 133057, 133045, 133047, 133708, 135650, 135280, 135641, 133485, 135321, 135139, 133344, 135145, 133639 }
    local qualities = { [11] = 2, [12] = 3, [13] = 4 }
    items = {}
    for i, name in ipairs(names) do
        local q = qualities[i] or 1
        local standard = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
        local color = standard and { standard.r, standard.g, standard.b } or ({ [1] = { 1, 1, 1 }, [2] = { .12, 1, 0 }, [3] = { 0, .44, .87 }, [4] = { .64, .21, .93 } })[q]
        items[i] = { id = i, name = name, reqLevel = reqLevels[i], level = levels[i], count = quantities[i], price = prices[i], quality = q, color = color, icon = icons[i] }
    end
    tableFrame:SetItems(items); tableFrame:SetSelection(4)
    review.grid, review.items, review.dense = tableFrame, items, dense
    tableFrame.reviewControls = {search, quality, dense}
    local states = C.Frame(ctx, "Frame", p); states:SetHeight(32)
    Button(states, "Results", 0, 0, 92, function() tableFrame:SetItems(items); tableFrame:SetState("ready") end)
    Button(states, "Empty", 100, 0, 84, function() tableFrame:SetItems({}); tableFrame:SetState("ready") end)
    Button(states, "Loading", 192, 0, 92, function() tableFrame:SetState("Loading…") end)
    Button(states, "Error", 292, 0, 84, function() tableFrame:SetState("Error: sample request failed") end)
    Button(states, "Refresh", 384, 0, 96, function() tableFrame:SetItems(items); tableFrame:SetState("refreshing") end)
    detail:SetPoint("TOPLEFT", tableFrame, "BOTTOMLEFT", 0, -8); detail:SetPoint("TOPRIGHT", tableFrame, "BOTTOMRIGHT", 0, -8)
    states:SetPoint("TOPLEFT", detail, "BOTTOMLEFT", 0, -12); states:SetPoint("TOPRIGHT", detail, "BOTTOMRIGHT", 0, -12)
    local reflowing, previousCompact = false, nil
    local function Reflow()
        local width = p:GetWidth()
        if width <= 0 or reflowing then return end
        reflowing = true
        local compact = width < 590
        local top = compact and 170 or 134
        if compact ~= previousCompact then
            previousCompact = compact
            dense:ClearAllPoints(); dense:SetPoint("TOPLEFT", p, "TOPLEFT", compact and 0 or 370, compact and -128 or -88)
            tableFrame:ClearAllPoints(); tableFrame:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -top)
        end
        if tableFrame:GetWidth() ~= width then tableFrame:SetWidth(width) end
        local room = scroll:GetHeight() - top - 36 - 24 - 100
        tableFrame:SetCapacity(math.max(3, math.min(8, math.floor(room / tableFrame:GetRowHeight()))))
        local height = top + tableFrame:GetHeight() + 100
        if p:GetHeight() ~= height then p:SetHeight(height) end
        reflowing = false
        scroll:RequestLayout()
    end
    p:HookScript("OnSizeChanged", Reflow); tableFrame:HookScript("OnSizeChanged", Reflow)
    p:HookScript("OnShow", Reflow)
    scroll:HookScript("OnSizeChanged", function() if p:IsVisible() then Reflow() end end)
    Reflow()
    return p:GetHeight()
end

builders["Gameplay Samples"] = function(p)
    Heading(p, "Action socket material and logical size", 0)
    review.socketVariantsY,review.socketStatesY,review.statusMatrixY,review.statusThinY=0,440,670,980
    review.socketSamples,review.statusSamples={},{}
    local icons = { 132223, 135810, 135932, 132110, 135940, 134829 }
    local sockets={"dark_iron","antique_brass","minimal_charcoal"}
    local sizes,positions={24,36,48,80,80},{0,48,108,176,276}
    for j,label in ipairs({"24 px","36 px","48 px","80 px","Empty"}) do
        local t=Text(p,label,"supporting"); t:SetPoint("TOPLEFT",p,"TOPLEFT",positions[j],-42); t:SetWidth(j>=4 and 80 or 56)
    end
    for i, variant in ipairs(sockets) do
        local y=65+(i-1)*122
        At(Text(p,({"Dark Iron · candidate","Antique Brass","Minimal Charcoal"})[i],"controlLabel"),p,0,y)
        for j,size in ipairs(sizes) do
            local button=At(C.Socket(ctx,p,size,icons[1],variant),p,positions[j],y+28+(80-size)/2)
            if j==5 then button:SetState("empty") end
            review.socketSamples[#review.socketSamples+1]=button
        end
    end
    Heading(p,"Action icon states",review.socketStatesY)
    for i, state in ipairs({"normal","empty","hover","pressed","selected","cooldown","disabled"}) do
        local x=((i-1)%4)*91; local y=482+math.floor((i-1)/4)*80
        local button=At(C.Socket(ctx,p,48,icons[1]),p,x,y); button:SetState(state,state=="normal" and "1" or nil,state=="normal" and "12" or nil)
        review.socketSamples[#review.socketSamples+1]=button
        local t=Text(p,state,"supporting"); t:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y-50); t:SetWidth(90)
    end
    local colors={{.26,.67,.22},{.18,.44,.85},{.73,.22,.16},{.53,.40,.25}}
    local function Matrix(y,height,title)
        Heading(p,title,y)
        local step=78
        for i,label in ipairs({"Health","Mana","Resource","Progress"}) do
            local t=Text(p,label,"supporting"); t:SetPoint("TOPLEFT",p,"TOPLEFT",48+(i-1)*step,-y-44); t:SetWidth(step)
        end
        for j,value in ipairs({0,1,25,50,99,100}) do
            local rowY=y+70+(j-1)*36
            local t=Text(p,value.."%","controlLabel"); t:SetPoint("TOPLEFT",p,"TOPLEFT",0,-rowY); t:SetWidth(46)
            for i,color in ipairs(colors) do
                local bar=At(C.Progress(ctx,p,72,height,color,value,""),p,48+(i-1)*step,rowY+(26-height)/2)
                review.statusSamples[#review.statusSamples+1]=bar
            end
        end
    end
    Matrix(review.statusMatrixY,26,"Status bar boundaries · normal")
    Matrix(review.statusThinY,12,"Status bar boundaries · thin")
    Heading(p,"Gameplay value text",1290)
    At(Text(p,"Arielinde · Level 60","gameplayName"),p,0,1332)
    At(C.Progress(ctx,p,330,26,colors[1],78,"478,960 / 614,000"),p,0,1360)
    At(C.Progress(ctx,p,330,24,colors[2],55,"250,000 / 450,000"),p,0,1393)
    At(C.Progress(ctx,p,330,24,colors[3],38,"38 / 100"),p,0,1424)
    Heading(p,"Compact buffs",1478)
    for i=1,4 do At(C.Socket(ctx,p,30,icons[i]),p,(i-1)*36,1518) end
    return 1570
end

if Highlights and Highlights.Available() then
    builders["Living Highlights"] = function(p) return Highlights.Build(ctx, p) end
end

if Spellcraft then
    function builders.Spellcraft(p)
        if not Spellcraft.Available() then
            Info(p, Spellcraft.Unavailable, 0)
            return 48
        end
        review.spellcraft = Spellcraft.Build(ctx, p)
        return p:GetHeight()
    end
end

if Databars and Databars.Available() then
    function builders.Instruments(p)
        local height
        review.databars, height = Databars.Build(ctx, p)
        return height
    end
end

function builders.Motion(p)
    Heading(p, "Immediate response and brief settling", 0)
    Info(p, "Press and hover quickly. The sample value changes as soon as an action is accepted.", 41)
    local state = Info(p, "Action count: 0", 83)
    local count = 0
    Button(p, "Trigger action", 0, 110, 160, function() count = count + 1; state:SetText("Action count: " .. count) end, "primary")
    At(C.Check(ctx, p, "Animated switch", false, function(v) state:SetText(v and "Switch on" or "Switch off") end, true), p, 0, 158)
    local reduced = At(C.Check(ctx, p, "Reduced motion", ctx:Get("motion.reduced"), function(v)
        if not ctx.canonical then ctx:Set("motion.reduced", v); ctx:Stop() end
    end), p, 0, 200)
    ctx:Bind(p, function() reduced:SetValue(ctx:Get("motion.reduced")); reduced:SetEnabled(not ctx.canonical) end)
    local panel = At(C.Panel(ctx, p, true), p, 0, 286); panel:SetSize(330, 120)
    At(Text(panel, "Cancelable preview", "sectionTitle"), panel, 20, 20)
    local fader = ctx:Fader(panel, function(v) panel:SetAlpha(v) end, 1)
    Button(p, "Fade out", 0, 249, 100, function() ctx:Motion(fader, 0, "windowFadeIn") end)
    Button(p, "Fade in", 108, 249, 100, function() ctx:Motion(fader, 1, "windowFadeIn") end)
    Button(p, "Settle now", 216, 249, 110, function() ctx:Stop(); state:SetText("Gallery active animations: " .. ctx:Active()) end)
    Heading(p, "Scratch motion timings (ms)", 438)
    review.motionSliders={
        TuneNumber(p,"Hover","motionMs.hover",0,480,160,0,180,10),
        TuneNumber(p,"Toggle","motionMs.toggle",178,480,160,0,180,10),
        TuneNumber(p,"Window","motionMs.windowFadeIn",0,550,160,0,180,10),
    }
    TrackPaths("Motion", { "motion.reduced", "motionMs.hover", "motionMs.toggle", "motionMs.windowFadeIn" })
    return 620
end

builders["Layout Lab"] = function(p)
    Heading(p, "One logical profile", 0)
    Info(p, "Fixed central offsets and edge-relative anchors. Derived geometry stays local. Simulated viewport diagrams are scaled for inspection.", 40)
    local w, h, scale = 1920, 1080, 1
    local actual = Info(p, "", 88)
    local values = Info(p, "", 216)
    local mock = At(C.Panel(ctx, p, true), p, 0, 280); mock:SetHeight(210); mock:SetPoint("RIGHT", p, "RIGHT")
    local window = C.Frame(ctx, "Frame", mock); C.Fill(ctx, window, "panelBackground")
    local cluster = C.Frame(ctx, "Frame", mock); C.Fill(ctx, cluster, "primaryActionBackground")
    local edge = C.Frame(ctx, "Frame", mock); C.Fill(ctx, edge, "selectionBackground")
    local sidebar = C.Frame(ctx, "Frame", window); C.Fill(ctx, sidebar, "selectionBackground")
    local body = C.Frame(ctx, "Frame", window); C.Fill(ctx, body, "elevatedSurface")
    local preview = C.Frame(ctx, "Frame", window); C.Fill(ctx, preview, "warmSurface")
    local sample = C.Text(ctx, body, "supporting", "Content"); sample:SetPoint("CENTER")
    local c = C.Text(ctx, cluster, "supporting", "Core"); c:SetPoint("CENTER")
    local e = C.Text(ctx, edge, "supporting", "Edge"); e:SetPoint("CENTER")
    local function Draw()
        local result = D.Layout(w / scale, h / scale, scale)
        local ratio = math.min((mock:GetWidth() - 24) / result.width, (mock:GetHeight() - 24) / result.height)
        if ratio <= 0 then return end
        local mw, mh = result.width * ratio, result.height * ratio
        local ww, wh = math.max(40, result.windowWidth * ratio), math.max(30, result.windowHeight * ratio)
        window:SetSize(ww, wh)
        window:ClearAllPoints(); window:SetPoint("CENTER", mock, "CENTER")
        local three, stacked = result.mode == "three columns", result.mode == "stacked"
        sidebar:ClearAllPoints(); body:ClearAllPoints(); preview:ClearAllPoints()
        sidebar:SetPoint("TOPLEFT", window, "TOPLEFT", 2, -2)
        if stacked then
            sidebar:SetSize(ww - 4, math.max(8, wh * .16))
            body:SetPoint("TOPLEFT", sidebar, "BOTTOMLEFT", 0, -2); body:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -2, 2)
        else
            sidebar:SetSize(ww * .2, wh - 4)
            body:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 2, 0)
            body:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", three and -ww * .27 or -2, 2)
        end
        preview:SetShown(three)
        if three then preview:SetPoint("TOPLEFT", body, "TOPRIGHT", 2, 0); preview:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -2, 2) end
        sample:SetShown(ww > 125)
        cluster:SetSize(64, 22); cluster:ClearAllPoints(); cluster:SetPoint("CENTER", mock, "BOTTOMLEFT", (mock:GetWidth() - mw) / 2 + result.centerX * ratio, (mock:GetHeight() - mh) / 2 + result.centerY * ratio)
        edge:SetSize(40, 22); edge:ClearAllPoints(); edge:SetPoint("TOPRIGHT", mock, "BOTTOMLEFT", (mock:GetWidth() - mw) / 2 + result.edgeX * ratio, (mock:GetHeight() - mh) / 2 + result.edgeY * ratio)
        values:SetText(string.format("%d × %d pixels · simulated scale %.2f\nLogical viewport %.0f × %.0f · window %.0f × %.0f · %s", w, h, scale, result.width, result.height, result.windowWidth, result.windowHeight, result.mode))
        actual:SetText(string.format("Actual UIParent %.0f × %.0f logical · effective scale %.3f", UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetEffectiveScale()))
    end
    mock:HookScript("OnSizeChanged", Draw)
    local inputs = {}
    local function Preset(a, b)
        w, h = a, b; inputs[1]:SetText(tostring(w)); inputs[2]:SetText(tostring(h)); Draw()
    end
    for i, pair in ipairs({ { 1920, 1080 }, { 2560, 1440 }, { 3440, 1440 }, { 5120, 1440 } }) do
        Button(p, pair[1] .. "×" .. pair[2], ((i - 1) % 2) * 152, 120 + math.floor((i - 1) / 2) * 36, 144, function() Preset(pair[1], pair[2]) end)
    end
    Heading(p, "Custom simulated viewport", 510)
    local function Positive(v) local n = tonumber(v); return n and n >= 640 and n <= 10000 end
    At(Text(p, "Width", "controlLabel"), p, 0, 556)
    At(Text(p, "Height", "controlLabel"), p, 124, 556)
    inputs[1] = At(C.Input(ctx, p, 112, tostring(w), function(v, valid) if valid then w = tonumber(v); Draw() end end, Positive), p, 0, 579)
    inputs[2] = At(C.Input(ctx, p, 112, tostring(h), function(v, valid) if valid then h = tonumber(v); Draw() end end, Positive), p, 124, 579)
    local scaleText = At(Text(p, "Effective scale 1.00", "controlLabel"), p, 0, 623)
    At(C.Slider(ctx, p, 270, .5, 2, .05, 1, function(v) scale = v; scaleText:SetText(string.format("Effective scale %.2f", v)); Draw() end), p, 0, 647)
    Info(p, "studio-portable-v1 · center 0, −130 · edge inset 16. Preview geometry is derived from the same logical profile.", 685)
    p:HookScript("OnShow", Draw)
    Draw()
    return 745
end

local fontRoles = { "windowTitle", "sectionTitle", "navigation", "controlLabel", "body", "table", "tableHeader", "supporting", "tooltip", "gameplayName", "gameplayValue" }

local function FontPaths(row, basename)
    local paths = {}
    for path in pairs(row.actual) do paths[#paths + 1] = basename and path:match("[^/\\]+$") or path end
    table.sort(paths)
    return table.concat(paths, ", ")
end

function builders.Diagnostics(p)
    Heading(p, "Runtime diagnostics", 0)
    local details = Span(Text(p, "", "body"), p, 0, 41)
    details:SetWordWrap(true); details:SetHeight(272)
    Heading(p, "Font assignment audit", 346)
    Info(p, "Read back from the real text regions. Font glyphs and appearance still need visual inspection.", 386)
    local rows = {}
    for i, role in ipairs(fontRoles) do
        local y = 430 + (i - 1) * 45
        rows[i] = { At(Text(p, role, "controlLabel"), p, 0, y), At(Text(p, "", "supporting", "supportText"), p, 0, y + 20) }
    end
    local function Update()
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        local version, build
        if GetBuildInfo then version, build = GetBuildInfo() end
        local realW, realH
        if GetPhysicalScreenSize then realW, realH = GetPhysicalScreenSize() end
        local revision=C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("TwichUI_TestLab","X-TwichUI-Revision")
        local lines = { "Theme: " .. D.Tokens.themeId .. " · schema 1", "Source: " .. tostring(revision or "unavailable"),
            "Client: " .. tostring(version or "unknown") .. " / " .. tostring(build or "unknown"),
            string.format("UIParent logical %.1f × %.1f · scale %.3f", width, height, UIParent:GetEffectiveScale()),
            "Physical pixels: " .. (realW and (realW .. "×" .. realH) or "unavailable"),
            string.format("Gallery %.1f × %.1f · scale %.3f", root:GetWidth(), root:GetHeight(), root:GetEffectiveScale()),
            "Gallery factory frames created: " .. ctx.frames .. " · cached pages: " .. builds,
            "Gallery active animations: " .. ctx:Active(), "Shared motion count: " .. R.Look.Motion.Count(),
            "Display listeners: " .. (root:IsEventRegistered("DISPLAY_SIZE_CHANGED") and "2 (visible)" or "0 (closed)") }
        if GetAddOnMemoryUsage and UpdateAddOnMemoryUsage and pcall(UpdateAddOnMemoryUsage) then
            local okCore, coreKb = pcall(GetAddOnMemoryUsage, R.ADDON)
            local okLab, labKb = pcall(GetAddOnMemoryUsage, "TwichUI_TestLab")
            if okCore and okLab and type(coreKb) == "number" and type(labKb) == "number" then
                lines[#lines + 1] = string.format("Core / Test Lab memory: %.0f / %.0f KiB (addon totals)", coreKb, labKb)
            end
        end
        details:SetText(table.concat(lines, "\n"))
        local audit = ctx:FontAudit()
        for i, role in ipairs(fontRoles) do
            local row = audit[role]
            local expected = D.Font(D.Tokens.typography[role].font):match("[^/\\]+$")
            rows[i][1]:SetText(role .. " · " .. expected)
            if row then
                local color = row.failed > 0 and "error" or "supportText"
                rows[i][2]:SetTextColor(ctx:Color(color))
                rows[i][2]:SetText(string.format("%d exact · %d locale · %d mismatch · %s", row.assigned, row.locale, row.failed, FontPaths(row, true)))
            else rows[i][2]:SetText("Visit the corresponding specimen to inspect the assigned face.") end
        end
    end
    Button(p, "Refresh diagnostics", 0, 293, 174, Update)
    Heading(p, "All imported texture assignments", 950)
    local keys = {}; for key in pairs(D.Tokens.assets) do keys[#keys + 1] = key end; table.sort(keys)
    for i, key in ipairs(keys) do
        local y = 994 + (i - 1) * 72
        local frame = At(C.Frame(ctx, "Frame", p), p, 0, y); frame:SetSize(64, 64)
        local glyph, nominal = key:match("^Editor/(.-)_(%d+)$")
        if glyph then
            local t = frame:CreateTexture(nil, "ARTWORK"); t:SetPoint("CENTER")
            ctx:Bind(frame, function()
                C.PaintEditorGlyph(ctx, t, frame, glyph, tonumber(nominal) / D.PixelsPerUnit(frame))
            end)
        else
            local t = C.Art(ctx, frame, key); t:SetAllPoints()
        end
        At(Text(p, key, "controlLabel"), p, 76, y + 5)
        At(Text(p, ctx.assets[key], "supporting", "supportText"), p, 76, y + 28)
    end
    p:HookScript("OnShow", Update)
    ctx:Bind(p, Update)
    return 1005 + #keys * 72
end

for _,page in ipairs({"Interaction","Media & Color","Editor Patterns"}) do
    builders[page]=function(p) return TL.DesignExpansion.Build(page,ctx,p,review) end
end

if Materials then
    builders["Status Bar Materials"] = function(p)
        local height
        review.materials, height = Materials.Build(ctx, p)
        return height
    end
end

if Awakening then
    builders["Forged Awakening"] = function(p)
        local height
        review.awakening, height = Awakening.Build(ctx, p)
        return height
    end
end

builders["Living Forge"] = function(p) return TL.LivingForge.Build(ctx, p) end
local function LivingPage(p,build)
    if not (R.Experience and R.AuraweaveAppearance and R.TimeflowView) then
        At(Text(p,"Auraweave and Timeflow are unavailable here.","body"),p,0,0)
        return 40
    end
    return build(ctx,p)
end
builders["Living Interface"] = function(p) return LivingPage(p,TL.LivingInterface.Review) end
builders["Aura Comparison"] = function(p) return LivingPage(p,TL.AuraComparison.Build) end
builders["Timeflow"] = function(p)
    if not (R.TimeflowUnfolding and R.TimeflowView and TL.TimeflowReview) then
        At(Text(p,"Timeflow is unavailable here.","body"),p,0,0)
        return 40
    end
    return TL.TimeflowReview.Build(ctx,p)
end
builders["Living Pilot"] = function(p) return LivingPage(p,TL.LivingInterface.Build) end

local function RevealSection()
    local button = nav[current]
    local top, height = navScroll:GetVerticalScroll(), navScroll:GetHeight()
    if button.sectionY < top then
        navScroll:SetVerticalScroll(button.sectionY)
    elseif button.sectionY + button:GetHeight() > top + height then
        navScroll:SetVerticalScroll(button.sectionY + button:GetHeight() - height)
    end
end

local function Layout()
    local result = D.Layout(UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetEffectiveScale())
    root:SetSize(result.windowWidth, result.windowHeight)
    root:ClearAllPoints(); root:SetPoint("CENTER", UIParent, "CENTER")
    local padding, gap = D.Tokens.spacing.xl, D.Tokens.spacing.sm
    local navWidth = 196
    for _, button in pairs(nav) do navWidth = math.max(navWidth, button:PreferredWidth()) end
    local usable = result.windowWidth - padding * 2
    local actionWidth = 0
    for i, button in ipairs(footer) do
        button:SetWidth(button:PreferredWidth(i == 3 and 114 or 100)); actionWidth = actionWidth + button:GetWidth() + gap
    end
    local twoActionRows = usable < actionWidth - gap
    local separateFeedback = twoActionRows or usable < actionWidth + 180
    local footerHeight = twoActionRows and 126 or (separateFeedback and 86 or 52)
    local actionY = separateFeedback and 20 + D.Tokens.geometry.controlHeight + gap or 20
    local x = padding
    for i, button in ipairs(footer) do
        button:ClearAllPoints()
        if twoActionRows then
            local w = math.max(1, (usable - gap) / 2)
            button:SetWidth(w)
            button:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", padding + ((i - 1) % 2) * (w + gap), actionY + (i <= 2 and 40 or 0))
        else
            button:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", x, actionY); x = x + button:GetWidth() + gap
        end
    end
    feedback:ClearAllPoints(); feedback:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", separateFeedback and padding or x, 20)
    feedback:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -padding, 20)
    lower:ClearAllPoints(); lower:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", padding, footerHeight + 10); lower:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -padding, footerHeight + 10)
    -- Only gaps between sections count. Short windows scroll the sidebar independently.
    local rowHeight = D.Tokens.geometry.navigationRowHeight
    local navHeight = #pages * rowHeight + (#pages - 1) * gap
    local viewport = math.max(1, result.windowHeight - 78 - footerHeight - 20)
    navScroll:SetSize(navWidth, viewport)
    navBody:SetSize(navWidth, navHeight)
    for i, name in ipairs(pages) do
        local button = nav[name]
        button.sectionY = (i - 1) * (rowHeight + gap)
        button:SetWidth(navWidth)
        button:ClearAllPoints(); button:SetPoint("TOPLEFT", navBody, "TOPLEFT", 0, -button.sectionY)
    end
    navScroll:RefreshLayout()
    RevealSection()
    local gutter = D.Tokens.geometry.scrollbarWidth + D.Tokens.geometry.scrollbarGap
    local left = padding + navWidth + D.Tokens.spacing.lg + (navHeight > viewport and gutter or 0)
    local right = padding + gutter
    scroll:ClearAllPoints(); scroll:SetPoint("TOPLEFT", root, "TOPLEFT", left, -78)
    scroll:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -right, footerHeight + 20)
    local available = math.max(1, result.windowWidth - left - right)
    content:SetWidth(available)
    if built[current] then built[current]:SetWidth(available) end
    if exportPanel then exportPanel:SetWidth(math.min(680, result.windowWidth - 48)) end
    ctx:Refresh()
end

function Studio.Page(name)
    if not root or not builders[name] then return false end
    ctx:ClosePopovers()
    if current==name and built[name] and built[name]:IsShown() then
        scroll:SetVerticalScroll(0); scroll:RequestLayout(); return true
    end
    if built[current] then built[current]:Hide() end
    current = name
    RevealSection()
    for key, button in pairs(nav) do button:SetSelected(key == name) end
    local p = built[name]
    if not p then
        p = C.Frame(ctx, "Frame", content); p:SetPoint("TOPLEFT"); p:SetWidth(content:GetWidth())
        built[name] = p; builds = builds + 1
        p:SetHeight(builders[name](p))
        p:HookScript("OnSizeChanged", function(_, _, height) if current == name then content:SetHeight(height) end end)
    end
    content:SetHeight(p:GetHeight()); p:SetWidth(content:GetWidth()); scroll:SetVerticalScroll(0)
    p:Show(); ctx:Refresh(); scroll:RequestLayout()
    return true
end

local function ShowExport()
    local result = D.Layout(UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetEffectiveScale())
    local physical = GetPhysicalScreenSize and { GetPhysicalScreenSize() } or {}
    local intent = D.LayoutIntent
    local data = ctx:Export() .. "\nlayoutProfile=" .. intent.id .. "\nlayoutWindow=" .. intent.windowWidth .. "x" .. intent.windowHeight
        .. "\nlayoutCenter=" .. intent.centerX .. "," .. intent.centerY .. "\nlayoutEdgeMargin=" .. intent.edgeMargin .. "\npage=" .. current .. "\nlogicalViewport=" .. math.floor(result.width) .. "x" .. math.floor(result.height)
        .. "\neffectiveScale=" .. string.format("%.4f", result.scale) .. "\nphysicalViewport=" .. (physical[1] and (physical[1] .. "x" .. physical[2]) or "unknown")
        .. "\ncomparison=" .. (ctx.canonical and "canonical" or "candidate") .. "\nfeedback=" .. feedback:GetText()
    exportText:SetText(data); exportPanel:Show(); ctx:Refresh(exportPanel); exportText:SetFocus(); exportText:HighlightText()
end

local function Build()
    D.RegisterFonts()
    ctx = D.New()
    root = C.Frame(ctx, "Frame", UIParent, NAME)
    root:SetFrameStrata("FULLSCREEN_DIALOG"); root:SetToplevel(true); root:SetClampedToScreen(true); root:EnableMouse(true)
    if root.SetDontSavePosition then root:SetDontSavePosition(true) end
    root:Hide()
    C.Material(ctx, root); C.Border(ctx, root)
    title = Span(Text(root, "TwichUI Design Studio", "windowTitle"), root, 24, 17, 70)
    subtitle = Span(Text(root, "Development · isolated candidate theme", "supporting", "supportText"), root, 24, 48, 70)
    local close = C.CloseButton(ctx, root, function() root:Hide() end)
    close:SetPoint("TOPRIGHT", -20, -20);review.chromeClose=close
    local line = C.Divider(ctx, root); line:SetPoint("TOPLEFT", 24, -67); line:SetPoint("TOPRIGHT", -24, -67); line:SetAlpha(.65)
    navScroll, navBody = C.Scroll(ctx, root, "compact")
    navScroll:SetPoint("TOPLEFT", root, "TOPLEFT", D.Tokens.spacing.xl, -78)
    for _, name in ipairs(pages) do
        nav[name] = C.Button(ctx, navBody, name, 196, "nav", function() Studio.Page(name) end, D.Tokens.geometry.navigationRowHeight)
    end
    scroll, content = C.Scroll(ctx, root)
    lower = C.Divider(ctx, root); lower:SetAlpha(.65)
    local reset = C.Button(ctx, root, "Reset page", 112, "secondary", function() ctx:Reset(resetPaths[current] or {}); ctx:Stop() end)
    local all = C.Button(ctx, root, "Reset all", 108, "secondary", function() ctx:Reset(); ctx:Compare(false); compare:SetLabel("Compare"); ctx:Stop() end)
    compare = C.Button(ctx, root, "Compare", 118, "secondary", function()
        ctx:Compare(not ctx.canonical); ctx:Stop(); compare:SetLabel(ctx.canonical and "Canonical" or "Compare")
    end)
    local export = C.Button(ctx, root, "Export", 108, "primary", ShowExport)
    footer = { reset, all, compare, export }
    feedback = C.Input(ctx, root, 180, "", nil)
    feedback:HookScript("OnEditFocusGained", function() if feedback:GetText() == "Feedback (optional)" then feedback:SetText("") end end)
    feedback:SetText("Feedback (optional)")
    exportPanel = C.Panel(ctx, root, true); exportPanel:SetSize(620, 340); exportPanel:SetPoint("CENTER"); exportPanel:SetFrameStrata("TOOLTIP"); exportPanel:EnableMouse(true); exportPanel:Hide()
    At(Text(exportPanel, "Copy scratch delta", "windowTitle"), exportPanel, 22, 22)
    At(Text(exportPanel, "Ctrl+C to copy · no profile settings are written", "supporting", "supportText"), exportPanel, 22, 60)
    local sf, sc = C.Scroll(ctx, exportPanel); sf:SetPoint("TOPLEFT", 22, -88); sf:SetPoint("BOTTOMRIGHT", -40, 55); sc:SetHeight(450)
    exportText = C.Frame(ctx, "EditBox", sc); exportText:SetMultiLine(true); exportText:SetAutoFocus(false); exportText:SetPoint("TOPLEFT"); exportText:SetPoint("RIGHT", sc, "RIGHT"); exportText:SetHeight(450)
    ctx:Bind(exportText, function() ctx:Font(exportText, "body") end)
    exportText:SetScript("OnEscapePressed", function() exportPanel:Hide() end)
    local dismiss = C.Button(ctx, exportPanel, "Done", 90, "secondary", function() exportPanel:Hide() end); dismiss:SetPoint("BOTTOMRIGHT", -22, 16)
    exportPanel:HookScript("OnHide", function() exportText:ClearFocus() end)
    tinsert(UISpecialFrames, NAME)
    root:SetScript("OnEvent", Layout)
    root:SetScript("OnShow", function()
        root:RegisterEvent("DISPLAY_SIZE_CHANGED"); root:RegisterEvent("UI_SCALE_CHANGED")
        Layout(); Studio.Page(current)
    end)
    root:SetScript("OnHide", function() root:UnregisterAllEvents(); ctx:ClosePopovers(); ctx:Stop(); feedback:ClearFocus(); exportPanel:Hide() end)
end

function Studio.Show()
    if not D or not C then R.Print("Use the Design System development build to open Design Studio."); return end
    if not root then Build() end
    root:Show()
end
function Studio.PreviewTransition(target, transition, bar)
    if not Awakening then return end
    Studio.Show()
    Studio.Page("Forged Awakening")
    review.awakening({ from = target == "world" and "city" or "world", to = target,
        bar = bar, material = "bronze", contentOnly = true, instant = transition == "instant" })
end
function Studio.Close() if root then root:Hide() end end
function Studio.Frame() return root end
function Studio.Stats()
    return { frames = ctx and ctx.frames or 0, pages = builds, active = ctx and ctx:Active() or 0,
        visible = root and root:IsShown() or false, listening = root and root:IsEventRegistered("DISPLAY_SIZE_CHANGED") or false }
end
function Studio.InputMatrix()
    Studio.Show()
    Studio.Page("Controls")
    scroll:SetVerticalScroll(math.min(review.inputMatrixY,scroll:GetVerticalScrollRange()))
    return root,review.inputMatrix
end
function Studio.Context() return ctx end
function Studio.Pages() return pages end

-- Check the shared navigation and footer separately from deliberate long item-name truncation.
function Studio.ChromeClips()
    local clips = {}
    local function Check(text)
        if text:IsVisible() and (text:IsTruncated() or C.TextWidth(text) > text:GetWidth() + 1) then clips[#clips + 1] = text:GetText() end
    end
    Check(title); Check(subtitle)
    for _, button in pairs(nav) do Check(button.text) end
    for _, button in ipairs(footer) do Check(button.text) end
    return clips
end

function Studio.ReviewPose(pose)
    Studio.Page(pose.page)
    local grid = review.grid
    local details, animated
    if pose.awakeningPose then
        local fixture = review.awakening(pose.awakeningPose)
        return root, built[pose.page], fixture, scroll
    end
    if pose.materialPose then
        local fixture, bars = review.materials(pose.materialPose)
        return root, built[pose.page], fixture, scroll, bars
    end
    if pose.databar then
        local fixture = review.databars(pose.databar, pose.overlay)
        return root, built[pose.page], fixture, scroll
    end
    if pose.spellcraft then
        local fixture = review.spellcraft(pose.spellcraft, pose.ground, pose)
        return root, built[pose.page], fixture, scroll
    end
    if pose.expansion then
        details=TL.DesignExpansion.Pose(review,pose,scroll)
        return root,built[pose.page],details and details[1],scroll,details
    end
    if pose.page == "Data Display" then
        review.dense:SetValue(false); grid:SetDense(false); grid:SetItems(review.items); grid:SetState("ready"); grid:SetSelection(4)
        details={grid}
    end
    if pose.page == "Controls" and pose.mode == "scrollbar" then scroll:SetVerticalScroll(math.min(294, scroll:GetVerticalScrollRange())) end
    if pose.mode == "hover" or pose.mode == "pressed" then
        -- Exercise only this addon's own visual handlers. No pointer movement or real click is synthesized.
        local b = review.primary
        b:GetScript("OnEnter")(b)
        if pose.mode == "pressed" then b:GetScript("OnMouseDown")(b) end
    elseif pose.mode == "selected" then
        for i, tab in ipairs(review.tabs) do tab:SetSelected(i == 2) end
    elseif pose.mode == "disabled" then review.primary:Disable()
    elseif pose.mode == "scrollbar" then review.specimen:SetVerticalScroll(math.min(150, review.specimen:GetVerticalScrollRange()))
    elseif pose.mode == "compact" then review.dense:SetValue(true); grid:SetDense(true)
    elseif pose.mode == "scrolled" then grid:Scroll(-5)
    elseif pose.mode == "empty" then grid:SetItems({})
    elseif pose.mode == "loading" then grid:SetState("Loading…"); animated={grid.reviewLoading}
    elseif pose.mode == "error" then grid:SetState("Error: sample request failed")
    elseif pose.mode == "refresh" then grid:SetState("refreshing"); animated={grid.reviewRefresh}
    elseif pose.dropdown then
        local dropdown=review.dropdowns[pose.dropdown]
        local y=review.extrasY+(review.dropdownY and review.dropdownY[pose.dropdown] or ((pose.dropdown-1)*78+68))
        local offset=y-(pose.edge and math.max(0,scroll:GetHeight()-50) or 68)
        scroll:SetVerticalScroll(math.max(0,math.min(offset,scroll:GetVerticalScrollRange())))
        dropdown:OpenMenu()
        if pose.search then dropdown:ReviewSearch(pose.search) end
        if pose.menuScroll then dropdown:ReviewScroll(pose.menuScroll) end
        details={dropdown}
    elseif pose.loading then
        scroll:SetVerticalScroll(math.min(review.extrasY+(review.loadingY or 370),scroll:GetVerticalScrollRange()))
        details=review.loaders
        if pose.loading=="reduced" then ctx:Set("motion.reduced",true)
        else animated=review.loaders end
    elseif pose.mode=="spinner-small" then
        scroll:SetVerticalScroll(math.min(review.extrasY+review.spinnerY+(pose.matrixOffset or 0),scroll:GetVerticalScrollRange()))
        details={}
        for _,loader in ipairs(review.stationaryLoaders) do details[#details+1]=loader end
        for _,loader in ipairs(review.smallLoaders) do details[#details+1]=loader end
        animated=review.smallLoaders
    elseif pose.mode=="socket-variants" or pose.mode=="socket-states" then
        local y=pose.mode=="socket-variants" and review.socketVariantsY or review.socketStatesY
        scroll:SetVerticalScroll(math.min(y,scroll:GetVerticalScrollRange()))
        details={}
        local first,last=pose.mode=="socket-variants" and 1 or 16,pose.mode=="socket-variants" and 15 or #review.socketSamples
        for i=first,last do details[#details+1]=review.socketSamples[i] end
        if pose.mode=="socket-states" then review.socketSamples[21]:SetState("cooldown","3",nil) end
    elseif pose.mode=="status-matrix" or pose.mode=="status-thin" then
        local y=pose.mode=="status-matrix" and review.statusMatrixY or review.statusThinY
        scroll:SetVerticalScroll(math.min(y,scroll:GetVerticalScrollRange()))
        details={}
        local first,last=pose.mode=="status-matrix" and 1 or 25,pose.mode=="status-matrix" and 24 or #review.statusSamples
        for i=first,last do details[#details+1]=review.statusSamples[i] end
    elseif pose.mode=="motion-sliders" then
        scroll:SetVerticalScroll(math.min(438,scroll:GetVerticalScrollRange()))
        details=review.motionSliders
    elseif pose.background then
        for i,host in ipairs(review.backgrounds) do
            host:SetShown(i==pose.background)
            if i==pose.background then host:ClearAllPoints(); host:SetPoint("TOPLEFT",built[pose.page],"TOPLEFT",0,-2240); host:SetPoint("RIGHT",built[pose.page],"RIGHT") end
        end
    elseif pose.mode=="popover" then scroll:SetVerticalScroll(math.min(review.panelY+150,scroll:GetVerticalScrollRange())); details={review.pop}
    elseif pose.mode=="tooltip" then scroll:SetVerticalScroll(math.min(review.panelY,scroll:GetVerticalScrollRange())); details={review.tip}
    elseif pose.mode=="auction-composition" then scroll:SetVerticalScroll(math.min(review.compositionY,scroll:GetVerticalScrollRange())); details={review.auctionComposition}
    elseif pose.mode=="reminders-composition" then scroll:SetVerticalScroll(math.min(review.compositionY+(review.remindersY or 350),scroll:GetVerticalScrollRange())); details={review.remindersComposition}
    elseif pose.mode=="short-scroll" then scroll:SetVerticalScroll(math.min(review.extrasY+(review.shortScrollY or 620),scroll:GetVerticalScrollRange()))
    elseif pose.width then review.frame(pose.width, pose.height) end
    if pose.offset then scroll:SetVerticalScroll(math.min(pose.offset, scroll:GetVerticalScrollRange())) end
    local component = pose.page == "Data Display" and grid or (pose.page == "Containers" and review.sample or (pose.page == "Controls" and (pose.mode == "scrollbar" and review.specimen or review.primary) or nil))
    if details then component=details[1] end
    return root, built[pose.page], component, scroll, details, animated
end

function Studio.ProductionReference(mode)
    Studio.Show()
    Studio.ResetReview()
    if review.chromeClose then
        local leave=review.chromeClose:GetScript("OnLeave");if leave then leave(review.chromeClose) end
    end
    if mode=="table-asc" or mode=="table-desc" then
        Studio.ReviewPose({page="Data Display"})
        local grid=review.grid
        local key,ascending=grid:GetSort()
        local desired=mode=="table-asc"
        if key~="price" or ascending~=desired then
            local header=grid.headings[#grid.headings]
            header:GetScript("OnClick")(header)
            local sort,asc=grid:GetSort()
            if sort~="price" or asc~=desired then header:GetScript("OnClick")(header) end
        end
        local function SetPose()
            local item=grid.visible and grid.visible[2]
            grid:SetSelection(item and item.id)
            if grid.rows[3] and grid.rows[3].visualState then grid.rows[3].visualState:SetHot(true) end
            if not desired and review.chromeClose then
                local enter=review.chromeClose:GetScript("OnEnter");if enter then enter(review.chromeClose) end
            end
        end
        SetPose()
        return root,grid,SetPose
    end
    if mode=="category-dropdown" or mode=="multi-dropdown" then
        Studio.Page("Controls")
        local index=mode=="category-dropdown" and 7 or 8
        scroll:SetVerticalScroll(math.min(review.extrasY+review.dropdownY[index]-60,scroll:GetVerticalScrollRange()))
        local dropdown=review.dropdowns[index]
        local function SetPose() if not dropdown:IsMenuOpen() then dropdown:OpenMenu() end end
        SetPose();return root,dropdown:PopupFrame(),SetPose
    end
    if mode=="focus" then
        Studio.Page("Controls");scroll:SetVerticalScroll(0)
        local field=review.focusField
        local function SetPose()
            field:SetFocus()
        end
        SetPose();return root,field,SetPose
    end
    if mode=="bookmarks" then
        Studio.Page("Controls")
        if not review.bookmarks then return end
        scroll:SetVerticalScroll(math.min(review.extrasY+review.bookmarksY-20,scroll:GetVerticalScrollRange()))
        local function SetPose()
            for _,sample in ipairs(review.bookmarks) do sample.button:SetReviewState(sample.state) end
        end
        SetPose()
        return root,review.bookmarks[1].button,SetPose
    end
    if mode=="modal" then
        Studio.Page("Interaction")
        local interaction=review.interaction
        if not interaction or not interaction.modal then return end
        scroll:SetVerticalScroll(math.min(interaction.sections[3].galleryY or 0,scroll:GetVerticalScrollRange()))
        interaction.modal:Open()
        return root,interaction.modal
    end
end

function Studio.ResetExpansionReview() TL.DesignExpansion.Reset(review) end

function Studio.ResetReview()
    if ctx then ctx:ClosePopovers(); if ctx.scratch["motion.reduced"]~=nil then ctx:Set("motion.reduced",nil) end end
    if current=="Controls" and review.primary then
        review.primary:Enable(); review.primary:GetScript("OnLeave")(review.primary)
        for i, tab in ipairs(review.tabs) do tab:SetSelected(i == 1) end
        review.specimen:SetVerticalScroll(0)
    end
    if current=="Foundations" and review.backgrounds then for i,host in ipairs(review.backgrounds) do host:ClearAllPoints(); host:SetPoint("TOPLEFT",built.Foundations,"TOPLEFT",0,-2240-(i-1)*94); host:SetPoint("RIGHT",built.Foundations,"RIGHT"); host:Show() end end
    if current=="Containers" and review.frame then review.frame(400, 245); review.tip:Hide(); review.pop:Hide() end
    if current=="Interaction" and review.interaction then
        local r=review.interaction; r.reorder:EndDrag(false); r.slider:ResetThumbFeedback(); r.range:ResetThumbFeedback()
    end
    if review.media then review.media.edgeAnchor:Hide() end
    if ctx then ctx:Stop() end
end
return Studio
end

local Studio = NewStudio("TwichUIDesignStudio")
TL.DesignStudio = Studio
-- A second, lazy, reusable gallery instance owns every walkthrough mutation. The normal studio's
-- page, scratch theme, edit text, specimen and scroll offsets are untouched by the review.
local CaptureStudio = NewStudio("TwichUIDesignReview")
TL.DesignComparison={Open=function(mode) return CaptureStudio.ProductionReference(mode) end,
    Close=function() CaptureStudio.ResetReview();CaptureStudio.Close() end}

local session
local poses = {
    { page="Foundations", id="foundations" }, { page="Foundations", id="typography", offset=420 },
    { page="Foundations", id="materials", offset=1140 }, { page="Foundations", id="material-scale", offset=1840 },
    { page="Foundations", id="background-dark", offset=2200, background=1 }, { page="Foundations", id="background-light", offset=2200, background=2 }, {page="Foundations",id="background-busy",offset=2200,background=3},
    { page="Containers", id="containers" }, { page="Containers", id="frame-compact", width=300,height=220 },
    { page="Containers", id="frame-wide", width=640,height=235 }, { page="Containers", id="frame-tall", width=380,height=390 },
    { page="Controls", id="controls-normal" }, { page="Controls", id="controls-hover-rendered", mode="hover" },
    { page="Controls", id="controls-pressed-rendered", mode="pressed" }, { page="Controls", id="controls-selected", mode="selected" },
    { page="Controls", id="controls-disabled", mode="disabled" }, { page="Controls", id="scrollbar-scrolled", mode="scrollbar", offset=294 },
    { page="Data Display", id="data-normal" }, { page="Data Display", id="data-compact", mode="compact" },
    { page="Data Display", id="data-scrolled", mode="scrolled" }, { page="Data Display", id="data-empty", mode="empty" },
    { page="Data Display", id="data-loading", mode="loading" }, { page="Data Display", id="data-error", mode="error" },
    { page="Data Display",id="data-refresh",mode="refresh" },
    { page="Controls",id="dropdown-standard",dropdown=1 },{ page="Controls",id="dropdown-illustrated",dropdown=2 },{ page="Controls",id="dropdown-quality",dropdown=3 },{ page="Controls",id="dropdown-search",dropdown=4 },{ page="Controls",id="dropdown-search-results",dropdown=4,search="leather" },{ page="Controls",id="dropdown-search-empty",dropdown=4,search="zzzz" },
    { page="Controls",id="dropdown-scrollable",dropdown=5 },{page="Controls",id="dropdown-scrollable-scrolled",dropdown=5,menuScroll=100},
    { page="Controls",id="dropdown-edge-short",dropdown=6,edge=true },
    { page="Controls",id="hourglass-elapsed-rest",loading=.15 },{ page="Controls",id="hourglass-elapsed-turn",loading=.58 },{ page="Controls",id="hourglass-elapsed-settled",loading=.92 },
    { page="Controls",id="loading-reduced-motion",loading="reduced" },
    { page="Controls",id="spinner-matrix-top",mode="spinner-small",elapsed=.58 },{page="Controls",id="spinner-matrix-bottom",mode="spinner-small",matrixOffset=260,elapsed=.92},
    { page="Controls",id="short-scrollbar",mode="short-scroll" },
    { page="Gameplay Samples", id="gameplay-samples",mode="socket-variants" },{ page="Gameplay Samples",id="gameplay-states",mode="socket-states" },
    { page="Gameplay Samples",id="status-normal-boundaries",mode="status-matrix" },{ page="Gameplay Samples",id="status-thin-boundaries",mode="status-thin" },
    { page="Gameplay Samples",id="gameplay-buffs",offset=1290 },{ page="Motion", id="motion" },{page="Motion",id="motion-sliders",mode="motion-sliders"},
    { page="Containers",id="tooltip",mode="tooltip" },{ page="Containers",id="popover",mode="popover" },{ page="Containers",id="auction-composition",mode="auction-composition" },{ page="Containers",id="reminders-composition",mode="reminders-composition" },
    { page="Layout Lab", id="layout-lab" },
    { page="Interaction",id="interaction-chips",expansion="chips",section=1 },
    { page="Interaction",id="interaction-tabs-selected",expansion="tabs",section=2 },
    { page="Interaction",id="interaction-context-menu",expansion="context",section=3 },
    { page="Interaction",id="interaction-context-submenu",expansion="context-submenu",section=3 },
    { page="Interaction",id="interaction-menu-tooltip",expansion="context-tooltip",section=3 },
    { page="Interaction",id="interaction-tooltip",expansion="tooltip",section=3 },
    { page="Interaction",id="interaction-confirmation",expansion="confirm",section=3 },
    { page="Interaction",id="interaction-precision",expansion="precision",section=4 },
    { page="Interaction",id="slider-handle-hover",expansion="slider-states",section=4,single="hover",handle=1,state="hover" },
    { page="Interaction",id="slider-handle-pressed",expansion="slider-states",section=4,single="pressed",handle=1,state="pressed" },
    { page="Interaction",id="range-upper-hover",expansion="slider-states",section=4,single="focused",handle=2,state="hover" },
    { page="Interaction",id="range-overlap-lower-pressed",expansion="slider-states",section=4,single="normal",handle=1,state="pressed",overlap=true },
    { page="Interaction",id="range-overlap-pressed",expansion="slider-states",section=4,single="normal",handle=2,state="pressed",overlap=true },
    { page="Interaction",id="destructive-button-states",expansion="destructive-states",section=7 },
    { page="Interaction",id="interaction-drag-valid",expansion="drag-valid",section=5 },
    { page="Interaction",id="interaction-drag-invalid",expansion="drag-invalid",section=5 },
    { page="Interaction",id="interaction-utility",expansion="utility",section=6 },
    { page="Media & Color",id="media-font",expansion="media",media="font",section=1,query="Alegreya",choose="headingSemibold" },
    { page="Media & Color",id="media-sound",expansion="media",media="sound",section=2,choose="TwichUI Success" },
    { page="Media & Color",id="media-texture",expansion="media",media="texture",section=3,category="Status fills",choose="Gameplay/status_fill_neutral" },
    { page="Media & Color",id="media-material",expansion="media",media="texture",section=3,category="Materials",choose="Materials/worked_iron" },
    { page="Media & Color",id="media-artwork",expansion="media",media="artwork",section=4,category="TwichUI art",choose={kind="art",id="shield"} },
    { page="Media & Color",id="media-artwork-tooltip",expansion="media",media="artwork",section=4,category="TwichUI art",choose={kind="art",id="shield"},tooltip=true },
    { page="Media & Color",id="media-artwork-edge",expansion="media",media="artwork",section=4,category="TwichUI art",choose={kind="art",id="shield"},edge=true,query="shield" },
    { page="Media & Color",id="color-picker-open",expansion="color-open" },
    { page="Media & Color",id="color-picker-expanded",expansion="color-expanded" },
    { page="Media & Color",id="color-picker-repositioned",expansion="color-repositioned" },
    { page="Media & Color",id="color-hex-alpha",expansion="color-hex" },
    { page="Media & Color",id="color-hsv-red-full",expansion="color-hsv",hue=0,saturation=1,value=1,opacity=1 },
    { page="Media & Color",id="color-hsv-green-half",expansion="color-hsv",hue=0.33,saturation=.62,value=.58,opacity=.5 },
    { page="Media & Color",id="color-hsv-blue-transparent",expansion="color-hsv",hue=.66,saturation=.8,value=1,opacity=0 },
    { page="Media & Color",id="color-hsv-black",expansion="color-hsv",hue=.66,saturation=1,value=0,opacity=1 },
    { page="Media & Color",id="color-save-favorite",expansion="color-favorite-save" },
    { page="Media & Color",id="color-palette-select",expansion="color-palette" },
    { page="Media & Color",id="color-favorite-select",expansion="color-favorite-select" },
    { page="Media & Color",id="color-recent-applied",expansion="color-recent" },
    { page="Media & Color",id="color-favorite-removed",expansion="color-favorite-remove" },
    { page="Media & Color",id="color-cancel-restored",expansion="color-cancel" },
    { page="Editor Patterns",id="editor-nested-rule",expansion="rule" },
    { page="Editor Patterns",id="editor-rule-match",expansion="rule-match" },
    { page="Editor Patterns",id="editor-rule-undo",expansion="rule-undo" },
    { page="Editor Patterns",id="editor-inspector",expansion="inspector" },
    { page="Editor Patterns",id="editor-artwork-progress",expansion="patterns",score=44 },
    { page="Editor Patterns",id="editor-progress-zero",expansion="patterns",score=0 },
    { page="Editor Patterns",id="editor-progress-full",expansion="patterns",score=50 },
    { page="Editor Patterns",id="editor-progress-unknown",expansion="patterns" },
    { page="Diagnostics", id="diagnostics" },
}
-- Retain the full gallery suite for later qualification, but make the short
-- native stabilization run repeat the affected transitions and reopen the
-- review window once. Each entry retains the same real specimen handlers.
local function FocusedPose(id, changes)
    for _, pose in ipairs(poses) do
        if pose.id == id then
            local copy = {}; for key,value in pairs(pose) do copy[key]=value end
            for key,value in pairs(changes or {}) do copy[key]=value end
            return copy
        end
    end
    error("Unknown focused review pose: "..id)
end
local focusedPoses = {
    FocusedPose("data-normal"), FocusedPose("data-compact"), FocusedPose("data-scrolled"),
    FocusedPose("data-refresh"), FocusedPose("data-empty"), FocusedPose("data-loading"), FocusedPose("data-error"),
    FocusedPose("tooltip"), FocusedPose("data-scrolled",{id="data-scrolled-repeat",settleSeconds=.75}),
    FocusedPose("tooltip",{id="tooltip-repeat",settleSeconds=.75}), FocusedPose("data-refresh",{id="data-refresh-reopened",reopen=true,settleSeconds=.75}),
    FocusedPose("media-artwork-tooltip",{id="media-artwork-tooltip-edge",edge=true,query="shield"}),
    FocusedPose("range-upper-hover"), FocusedPose("color-picker-open"), FocusedPose("color-picker-expanded"), FocusedPose("color-picker-repositioned"),
}
local function CapturePlan(mode, selection)
    if mode == "databars" and Databars and Databars.Available() then
        if selection == "materials" and Materials then return Materials.poses, mode end
        if selection == "awakening" and Awakening then return Awakening.poses, mode end
        if selection == "temperedrims" and Awakening then return Awakening.rimPoses, mode end
        return (selection == "interactions" or selection == "providers" or selection == "instruments" or selection == "instrumentstates" or selection == "layouts"
            or selection == "style" or selection == "parity" or selection == "edge" or selection == "adaptive" or selection == "emberhud" or selection == "temperedhud" or selection == "bronzehud") and {} or Databars.poses, mode
    end
    if mode == "spellcraft" and Spellcraft then
        if selection == "elemental" then return Spellcraft.elementalPoses, mode end
        if selection == "acceptance" then return Spellcraft.acceptancePoses, mode end
        return selection == "iron" and Spellcraft.ironPoses or Spellcraft.poses, mode
    end
    if mode == "focused" then return focusedPoses, mode end
    return poses, "full"
end
local function GameplayCount(mode, selection)
    if mode == "databars" then
        if selection == "materials" or selection == "awakening" or selection == "temperedrims" then return 0 end
        return Databars.GameplayCount(selection)
    end
    local probe = TL.SpellcraftProbe
    if mode ~= "spellcraft" or not probe then return 0 end
    if selection == "acceptance" then return probe.CurrentButton() and 1 or 0 end
    if probe.CanCaptureGameplay() then return 2 end
    if selection == "elemental" and probe.CurrentButton() then return 1 end
    return 0
end
local function CaptureWorkshop(mode, load)
    if mode ~= "spellcraft" then return false end
    local launcher = R.SettingsLauncher
    if load and launcher and not R.SettingsCenter then launcher.Load() end
    local center = R.SettingsCenter
    return center and center.SpellcraftWorkshop and not center.IsShown()
        and (not R.SettingsUI or not R.SettingsUI.IsShown())
end
function Studio.CapturePoseCount(mode, selection)
    if mode == "databars" and (not Databars or not Databars.Available()) then return 0 end
    if mode == "spellcraft" and (not Spellcraft or not Spellcraft.Available()) then return 0 end
    local plan, selected = CapturePlan(mode, selection)
    local gameplay = GameplayCount(selected, selection)
    if selection == "iron" and gameplay == 0 then return 0 end
    return #plan + gameplay + (selection ~= "iron" and selection ~= "acceptance" and CaptureWorkshop(selected) and 2 or 0)
end

local function Rect(frame)
    if not frame or not frame.GetRect then return "unavailable" end
    local x,y,w,h = frame:GetRect()
    if not x or not y or not w or not h then return "unavailable" end
    return string.format("%.1f,%.1f,%.1f,%.1f", x,y,w,h)
end
local function InViewport(frame, viewport)
    if not frame.GetRect then return nil end
    local x,y,w,h=frame:GetRect()
    local vx,vy,vw,vh=viewport:GetRect()
    if not (x and y and w and h and vx and vy and vw and vh) then return nil end
    return x+w>vx and x<vx+vw and y+h>vy and y<vy+vh
end

-- Encode equal specimen properties once with the indices of the corresponding specimens.
-- Matrices contain dozens of specimens, so this keeps the existing bounded report useful.
local function ShortAsset(value)
    if type(value)=="string" and value:sub(1,#D.Root):lower()==D.Root:lower() then return "@"..value:sub(#D.Root+1) end
    return value
end
local runtimeField={active=true,stationary=true,reduced=true,animation=true,phase=true,smoothPhase=true,elapsed=true,inViewport=true,visible=true}
local colorStateField={open=true,current=true,previous=true,committed=true,opacity=true,favorites=true,recent=true,favoriteMatch=true,recentMatch=true,invalid=true,collection=true}
local colorLayoutField={open=true,current=true,collection=true,expanded=true,popupWidth=true,popupHeight=true,placement=true,popupLeft=true,popupBottom=true,remembered=true}
local hsvField={current=true,opacity=true,hue=true,saturation=true,value=true,rgbaBytes=true,markerX=true,markerY=true,invalid=true}
local menuStateField={popupWidth=true,popupHeight=true,popupLeft=true,popupBottom=true,viewportWidth=true,viewportHeight=true,scrollbarShown=true,scroll=true,visibleRows=true,selectedRows=true,focusRows=true,truncatedRows=true,selection=true,selectedIcon=true,placement=true,menuStrata=true,submenuDepth=true,submenuPlacement=true,searchText=true,searchFocused=true,popupShown=true,open=true,strata=true,level=true,anchorLevel=true,ownerLevel=true}
local mediaStateField={kind=true,chosen=true,fallback=true,filter=true,category=true,matches=true,selectionVisible=true,viewportHeight=true,placement=true,popupStrata=true,tooltipShown=true,tooltipStrata=true,tooltipEntry=true,tooltipAnchorVisible=true,thumbnail=true,previewAssigned=true,selectedPath=true}
local sliderStateField={thumbState=true,lowerState=true,upperState=true,focusedHandle=true,value=true,startValue=true,endValue=true,dragging=true}
local destructiveField={variant=true,hover=true,pressed=true,focused=true,enabled=true}
local socketStateField={variant=true,state=true,iconVisible=true,iconAlpha=true,rimAlpha=true,cooldownVisible=true,count=true,keybind=true,inViewport=true}
local ruleUndoField={status=true,undo=true,redo=true,order=true,condition=true,location=true,match=true,locationMatch=true,nestedMatch=true,reason=true}
local tableStateField={total=true,populated=true,headings=true,badParents=true,caption=true}
local progressField={count=true,percent=true,text=true,radialVisible=true,value=true,fillEndpoint=true,artwork=true,artworkVisible=true,visible=true}
local function SpecimenDetails(t, number, samples, viewport, selectedFields)
    local fields={}
    for i,sample in ipairs(samples or {}) do
        local detail=sample.ReviewDetails and sample:ReviewDetails() or {}
        local inViewport=InViewport(sample,viewport)
        detail.inViewport=inViewport==nil and "unknown" or inViewport
        if #samples<=6 then detail.rect=Rect(sample) else detail.size=string.format("%.1f,%.1f",sample:GetWidth(),sample:GetHeight()) end
        for field,value in pairs(detail) do
            if (not selectedFields or selectedFields[field]) and (type(value)=="string" or type(value)=="number" or type(value)=="boolean") then
                value=type(value)=="number" and string.format("%.4g",value) or tostring(value)
                value=ShortAsset(value):gsub("^Interface\\AddOns\\!!!TwichUI\\media\\", "media\\")
                fields[field]=fields[field] or {}
                local values=fields[field]; values[value]=values[value] or {}; values[value][#values[value]+1]=i
            end
        end
    end
    if not samples then return end
    local prefix=("p%02d"):format(number)
    t:Fact(prefix..".sample.count",#samples)
    for field,values in pairs(fields) do
        local ordered={}; for value in pairs(values) do ordered[#ordered+1]=value end; table.sort(ordered)
        local chunks,chunk={},""
        local key=prefix..".s."..field
        local function Push(entry)
            if #chunk+#entry+1>60 then chunks[#chunks+1]=chunk; chunk="" end
            chunk=chunk=="" and entry or chunk..";"..entry
        end
        for _,value in ipairs(ordered) do
            local indices=values[value]
            if #indices==#samples then t:Fact(key..".all",value)
            else
                local ranges,first,last={},nil,nil
                for _,i in ipairs(indices) do
                    if last and i~=last+1 then ranges[#ranges+1]=first==last and tostring(first) or first.."-"..last; first=nil end
                    first,last=first or i,i
                end
                if last then ranges[#ranges+1]=first==last and tostring(first) or first.."-"..last end
                local selection=""
                for _,range in ipairs(ranges) do
                    if #selection+#range+#value+2>60 then Push(selection..":"..value); selection="" end
                    selection=selection=="" and range or selection..","..range
                end
                Push(selection..":"..value)
            end
        end
        if chunk~="" then chunks[#chunks+1]=chunk end
        for i,encoded in ipairs(chunks) do t:Fact(key.."."..i,encoded) end
    end
end
local function Memory(t,key)
    if UpdateAddOnMemoryUsage and GetAddOnMemoryUsage and pcall(UpdateAddOnMemoryUsage) then
        for _, addon in ipairs({R.ADDON,"TwichUI_TestLab"}) do
            local ok,v=pcall(GetAddOnMemoryUsage,addon)
            if ok and type(v)=="number" then t:Fact(key.."."..addon..".kib",v) end
        end
    end
end
-- Geometry and semantic state are intentionally much cheaper to sample than a
-- full region scan. Exclude animation phases: the elapsed animation is started
-- separately immediately before the screenshot.
local stableFields={"first","last","total","capacity","populated","headings","badParents","layoutReady","caption","firstItem","rowHeight","tableState","message",
    "open","shown","popupShown","popupWidth","popupHeight","popupLeft","popupBottom","placement","expanded","remembered","current",
    "tooltipShown","tooltipEntry","tooltipAnchorVisible","anchorVisible","selectionVisible","chosen","filter","category","scroll",
    "thumbState","lowerState","upperState","value","startValue","endValue"}
local function Details(component)
    return component and component.ReviewDetails and component:ReviewDetails() or {}
end
local function EffectiveAlpha(control)
    local alpha=control.GetEffectiveAlpha and control:GetEffectiveAlpha()
    return type(alpha)=="number" and alpha or control:GetAlpha()
end
local function TableReady(component, pose)
    local d=Details(component)
    for _,control in ipairs(component.reviewControls or {}) do
        if not control:IsVisible() or EffectiveAlpha(control)<=0 or control:GetWidth()<=0 or control:GetHeight()<=0
            or C.InScrollViewport(control,false)==false then return false end
    end
    if not d.layoutReady or d.badParents~=0 or d.headings~=#component.headings then return false end
    if pose.mode=="empty" or pose.mode=="loading" or pose.mode=="error" then
        local expected=pose.mode=="empty" and "No results" or pose.mode=="loading" and "Searching auctions…" or "Unable to load"
        return d.total==0 and d.populated==0 and d.message==expected
    end
    if d.total~=14 or d.populated~=d.last-d.first+1 or d.populated<=0 then return false end
    if pose.mode=="scrolled" and d.first<=1 then return false end
    if pose.mode~="scrolled" and d.first~=1 then return false end
    if pose.mode=="compact" and d.rowHeight~=D.Tokens.geometry.denseTableRowHeight then return false end
    if pose.mode=="refresh" and d.caption~="Refreshing…" then return false end
    return true
end
local function PoseProbe(pose,frame,host,component,viewport,samples)
    local function Visible() return frame:IsVisible() and host:IsVisible() end
    local secondary = samples and (pose.expansion=="context-tooltip" or pose.expansion=="slider-states") and samples[2] or nil
    local function Signature()
        local parts={Rect(frame),Rect(host),Rect(viewport),Rect(component),tostring(viewport:GetVerticalScroll()),
            tostring(viewport:GetVerticalScrollRange()),tostring(CaptureStudio.Stats().active)}
        for _, sample in ipairs({component,secondary}) do
            local d=Details(sample)
            for _,key in ipairs(stableFields) do parts[#parts+1]=tostring(d[key]) end
        end
        for _,control in ipairs(component and component.reviewControls or {}) do
            parts[#parts+1]=Rect(control); parts[#parts+1]=tostring(control:IsVisible()); parts[#parts+1]=tostring(EffectiveAlpha(control))
        end
        return table.concat(parts,"|")
    end
    local function Ready(overlay)
        if not Visible() or CaptureStudio.Stats().active~=0 then return false end
        if pose.page=="Data Display" then return TableReady(component,pose) end
        if pose.spellcraft or pose.databar then return C.InScrollViewport(component, true) == true end
        if not overlay then return true end
        local d=Details(component)
        if pose.tooltip then return d.tooltipShown==true and d.tooltipAnchorVisible==true and d.tooltipEntry==d.chosen end
        if pose.mode=="tooltip" or pose.expansion=="tooltip" then return d.open==true and d.anchorVisible~=false end
        if pose.mode=="popover" or pose.expansion=="confirm" then return d.open==true end
        if pose.expansion=="context-tooltip" then local tip=Details(secondary); return tip.open==true and tip.anchorVisible~=false end
        if pose.dropdown or pose.expansion=="context" or pose.expansion=="context-submenu" then return d.popupShown==true end
        if pose.expansion=="media" then return d.shown==true end
        if pose.expansion=="color-expanded" then return d.open==true and d.expanded==true end
        if pose.expansion=="color-repositioned" then return d.open==true and d.remembered==true end
        if pose.expansion and pose.expansion:match("^color%-") then return d.open==(pose.expansion~="color-cancel") end
        if pose.expansion=="slider-states" then
            local range=Details(secondary)
            return (pose.handle==1 and range.lowerState or range.upperState)==pose.state
        end
        return true
    end
    return Visible,Signature,Ready
end

local function WorkshopPose(t, index, charge)
    local center = R.SettingsCenter
    local original, privacy = center.Selected(), center.reviewPrivacy
    center.reviewPrivacy = true
    session.closeWorkshop = function()
        center.Close()
        center.RestoreReviewRoute(original)
        center.reviewPrivacy = privacy
    end
    center.Open("actionBars")
    local workspace = center.Workspace()
    if not (workspace and workspace.SelectCombatTab) then
        t:Check(false, "Spellcraft Workshop workspace could be mounted")
        return false
    end
    workspace:SelectCombatTab("spellcraft")
    local face
    if workspace.ReviewSpellcraft then
        if charge then
            face = workspace:ReviewSpellcraft("charges", nil, { count = 2, from = 1, phase = .24 })
        else
            face = workspace:ReviewSpellcraft("idle", "fire", nil, { time = R.Spellcraft.ByID.fire.peak, intensity = 1 })
        end
    end
    local function Visible() return face and face:IsVisible() and not InCombatLockdown() end
    local key = ("p%02d"):format(index)
    t:Fact(key .. ".evidence", charge and "Workshop held charge return" or "Workshop held Fire peak")
    return TL.Live.Capture(t, index, charge and "spellcraft-workshop-rekindle" or "spellcraft-workshop-fire", nil, Visible, true, nil, key,
        { seconds = .45, frames = 3, signature = function() return Rect(face) end, ready = Visible, report = true }) ~= false
end
local function RunPoses(t, first, last)
    if not session then t:Skip("Start with /tuilab design capture") end
    if first == 1 then
        t:Fact("evidence.kind","native-client-screenshot")
        local metadata=C_AddOns and C_AddOns.GetAddOnMetadata
        t:Fact("source.base", (metadata and metadata("TwichUI_TestLab","X-TwichUI-Source-Base")) or "unavailable")
        t:Fact("source.revision", (metadata and (metadata("TwichUI_TestLab","X-TwichUI-Revision")
            or metadata(R.ADDON,"X-Build"))) or "unavailable")
        t:Fact("logical.width",UIParent:GetWidth()); t:Fact("logical.height",UIParent:GetHeight()); t:Fact("effective.scale",UIParent:GetEffectiveScale())
        if GetPhysicalScreenSize then local w,h=GetPhysicalScreenSize(); t:Fact("physical.width",w); t:Fact("physical.height",h) end
        t:Fact("capture.mode",session.mode); t:Fact("capture.expected",session.expected); Memory(t,"before")
        if session.mode == "databars" then
            local version, build = GetBuildInfo()
            t:Fact("client.version", version); t:Fact("client.build", build)
            t:Fact("capture.selection", session.selection or "full")
            if #session.poses > 0 then t:Fact("capture.fixture", "Combat Lens with isolated sample data") end
            t:Fact("capture.gameplay", "live provider subscriptions on the current gameplay scene")
        end
        if session.mode == "spellcraft" then
            local version, build = GetBuildInfo()
            t:Fact("client.version", version); t:Fact("client.build", build)
            t:Fact("capture.fixture", "stock bar settings; staged states and native icon IDs")
            if session.selection == "elemental" or session.selection == "acceptance" then
                t:Fact("capture.spellcraft.previous", "2b6dab761811 accents")
                t:Fact("capture.spellcraft.candidate", "Elemental Release · distributed socket light")
                t:Fact("capture.spellcraft.socket", R.ActionBarLook.DefaultSocketVariant)
                local order, durations = {}, {}
                for i, choice in ipairs(R.Spellcraft.Recipes) do
                    order[i], durations[i] = choice.id, ("%.0f"):format(choice.duration * 1000)
                end
                t:Fact("capture.spellcraft.order", table.concat(order, ","))
                t:Fact("capture.spellcraft.duration.ms", table.concat(durations, ","))
            else
                t:Fact("capture.spellcraft.previous", "spellcraft-refined")
                t:Fact("capture.spellcraft.candidate", "spellcraft-r3")
            end
            t:Fact("capture.spellcraft.selection", session.selection or "full")
            t:Fact("capture.gameplay", session.gameplay == 2 and "live resting Dark Iron bars"
                or session.gameplay == 1 and "live current bar only" or "unavailable; show resting Dark Iron bars")
            if session.selection ~= "iron" and session.selection ~= "acceptance" then
                t:Fact("capture.workshop", session.captureWorkshop and "native Settings Center with isolated preview" or "unavailable; close Settings before capture")
            end
        end
        if session.mode=="focused" then
            t:Fact("prepare.fields","status,elapsed.ms,frames,changes,stable.frames")
            t:Fact("settle.fields","status,elapsed.ms,frames,changes,stable.frames")
            t:Fact("control.fields","visible,alpha,left,bottom,width,height,assignedTextures")
        end
        t:Fact("texture.root",D.Root)
        t:Fact("metrics.fields","fonts,textures,clip,chrome,animations,loading")
        t:Fact("capture.fields","status,call.ms,ack.ms")
        t:Fact("geometry.repeat","unchanged rectangles and scroll values carry forward")
        CaptureStudio.Show()
        CaptureStudio.ResetExpansionReview()
        if CaptureStudio.Frame().Raise then CaptureStudio.Frame():Raise() end
    end
    for i=first,last do
        local start=TL.Runner.Now()
        CaptureStudio.ResetReview()
        local pose=session.poses[i]
        local factPrefix=("p%02d"):format(i)
        if pose.reopen then
            CaptureStudio.Close(); t:Wait(.05); CaptureStudio.Show()
            t:Fact(factPrefix..".reopened",true)
        end
        local pagesBefore=CaptureStudio.Stats().pages
        local frame,host,component,viewport,samples,animated=CaptureStudio.ReviewPose(pose)
        local setupMs=(TL.Runner.Now()-start)*1000
        if CaptureStudio.Stats().pages~=pagesBefore then t:Fact(factPrefix..".page.build.ms",string.format("%.2f",setupMs)) end
        if setupMs>(session.maxSetupMs or -1) then session.maxSetupMs,session.maxSetupPose=setupMs,pose.id end
        local visible,signature,ready=PoseProbe(pose,frame,host,component,viewport,samples)
        if viewport.RefreshLayout then viewport:RefreshLayout() end
        local settleSeconds=pose.settleSeconds or .45
        local settleOptions={seconds=settleSeconds,frames=3,timeout=3,visible=visible,signature=signature,
            ready=function() return ready(false) end,label=pose.id.." layout"}
        local prepared,prepareMetrics=TL.Live.Settle(t,settleOptions)
        if session.mode=="focused" then
            t:Fact(factPrefix..".settle.request.ms",math.floor(settleSeconds*1000+.5))
            t:Fact(factPrefix..".prepare",string.format("%s,%.2f,%d,%d,%d",prepareMetrics.status,prepareMetrics.elapsed*1000,
                prepareMetrics.frames,prepareMetrics.changes,prepareMetrics.stableFrames))
        end
        if not visible() then TL.Runner.Stop("review window closed"); return end
        t:Check(prepared,pose.id.." layout settled before overlays")
        if pose.databar and pose.overlay then
            t:Check(component:ShowOverlay(), "instrument overlay opened")
        elseif pose.tooltip and component and component.CompleteReviewTooltip then
            t:Check(component:CompleteReviewTooltip(), "visible artwork tooltip anchor")
        elseif pose.mode=="tooltip" or pose.expansion=="tooltip" then
            t:Check(component:Open(), "visible tooltip anchor")
        elseif pose.mode=="popover" then component:Open()
        elseif pose.expansion=="context-tooltip" and samples and samples[2] then
            t:Check(samples[2]:Open(), "visible context tooltip anchor")
        end
        if pose.expansion=="color-open" or pose.expansion=="color-repositioned" then
            local picker=component:Picker()
            picker:ResetPosition()
            if pose.expansion=="color-repositioned" then
                local placement=picker:ReviewDetails().placement
                local left,bottom=picker:MoveBeside(nil,placement=="right" and "left" or "right")
                if left and bottom then picker:SetPosition(left,bottom) end
            end
        end
        -- Hold after layout but before capture settles so newly loaded textures have time to draw.
        if pose.effectPhase then component:HoldImbuement(pose.effectPhase, pose.schoolOffset) end
        -- Sample genuine playback immediately before the native screenshot call. The shared
        -- capture interval elapses first; no deterministic texture rotation is applied here.
        local function BeforeCapture()
            if not visible() then return false end
            local stableBefore=signature()
            local function Scan()
                local layoutStart=TL.Runner.Now()
                local clips,fonts,textures=TL.Live.Layout(t,frame,host,pose.id,nil,true)
                local layoutMs=(TL.Runner.Now()-layoutStart)*1000
                if layoutMs>(session.maxLayoutMs or -1) then session.maxLayoutMs,session.maxLayoutPose=layoutMs,pose.id end
                return clips,fonts,textures
            end
            local clips,fonts,textures=Scan()
            if stableBefore~=signature() and visible() then
                local stable=TL.Live.Settle(t,{seconds=settleSeconds,frames=3,timeout=3,visible=visible,signature=signature,
                    ready=function() return ready(true) end,label=pose.id.." diagnostic recheck"})
                if not visible() then return false end
                stableBefore=signature(); clips,fonts,textures=Scan()
                t:Fact(factPrefix..".scan.retry",stable and "stable" or "timeout")
                t:Check(stable,pose.id.." settled before diagnostic rescan")
            end
            local rootRect,viewRect,scale=Rect(frame),Rect(viewport),frame:GetEffectiveScale()
            if rootRect~=session.rootRect then t:Fact(factPrefix..".window.rect",rootRect); session.rootRect=rootRect end
            if viewRect~=session.viewRect then t:Fact(factPrefix..".viewport.rect",viewRect); session.viewRect=viewRect end
            if scale~=session.scale then t:Fact(factPrefix..".scale",scale); session.scale=scale end
            local pageRect,scrollFact=Rect(host),string.format("%.1f/%.1f",viewport:GetVerticalScroll(),viewport:GetVerticalScrollRange())
            if session.pageRect~=pageRect then t:Fact(factPrefix..".page.rect",pageRect); session.pageRect=pageRect end
            if session.scrollFact~=scrollFact then t:Fact(factPrefix..".scroll",scrollFact); session.scrollFact=scrollFact end
            if component and (not samples or #samples>6) then local rect=Rect(component); if session.componentRect~=rect then t:Fact(factPrefix..".component.rect",rect); session.componentRect=rect end end

            t:Check(stableBefore==signature(),pose.id.." geometry and state unchanged during layout scan")
            if session.mode=="focused" and pose.page=="Data Display" then
                for j,control in ipairs(component.reviewControls) do
                    local count, regions=0,{control:GetRegions()}
                    for _,region in ipairs(regions) do
                        if region:IsVisible() and region:IsObjectType("Texture") and region:GetTexture() then count=count+1 end
                    end
                    local name=({"search","quality","density"})[j]
                    t:Fact(factPrefix..".control."..name,table.concat({tostring(control:IsVisible()),
                        string.format("%.2f",EffectiveAlpha(control)),Rect(control),#regions>0 and count or "unavailable"},","))
                    if j==1 and #regions>0 then t:Check(count>0,"search skin texture regions assigned and logically visible") end
                end
            end
            if component and component.headings and (pose.id=="data-normal" or pose.id=="data-compact") then
                for j,heading in ipairs(component.headings) do t:Fact(pose.id..".header."..j,Rect(heading)) end
                for j,cell in ipairs(component.rows[1].cells) do
                    t:Fact(pose.id..".cell."..j,Rect(cell))
                    local header=component.headings[j].text
                    local right=cell:GetRight(); local headerRight=header:GetRight()
                    if right and headerRight then t:Fact(pose.id..".column."..j..".right.delta",string.format("%.1f",right-headerRight)) end
                end
            end
            if pose.effectPhase then
                t:Fact(factPrefix .. ".imbuement.mode", pose.effectPhase == "before" and "2b6dab761811 reference"
                    or "isolated production recipes")
            elseif animated then
                local active={}
                for _,loader in ipairs(animated) do
                    if loader:IsVisible() and InViewport(loader,viewport)~=false then
                        loader:SetActive(false); loader:SetReviewStationary(false)
                        active[#active+1]=loader
                    end
                end
                local start=TL.Runner.Now()
                for _,loader in ipairs(active) do loader:SetActive(true) end
                t:Wait(pose.elapsed or pose.loading or .25)
                t:Fact(pose.id..".animation.mode","elapsed native playback")
                t:Fact(pose.id..".animation.elapsedMs",math.floor((TL.Runner.Now()-start)*1000+.5))
                if pose.page=="Data Display" and animated[1] then
                    local detail=animated[1]:ReviewDetails()
                    t:Fact(pose.id..".animation.phase",detail.phase)
                    t:Check(detail.animation=="elapsed","native table loader playing during capture")
                end
                if type(pose.loading)=="number" then
                    local hourglass=animated[3]:ReviewDetails()
                    t:Check(hourglass.animation=="elapsed","hourglass group playing during elapsed-time capture")
                end
            elseif pose.loading=="reduced" then t:Fact(pose.id..".animation.mode","reduced motion") end
            if not visible() then return false end
            t:Check(ready(true),pose.id.." expected rendered state and layout")
            local chrome=CaptureStudio.ChromeClips()
            local animations=CaptureStudio.Stats().active
            local loading=0; for _,g in ipairs(CaptureStudio.Context().loadingGroups or {}) do if g:IsPlaying() then loading=loading+1 end end
            t:Fact(factPrefix..".metrics",table.concat({fonts,textures,clips,#chrome,animations,loading},","))
            t:Check(animations==0,pose.id.." animation settled")
            local selectedFields
            if pose.matrixOffset or pose.loading==.58 or pose.loading==.92 or pose.loading=="reduced" then selectedFields=runtimeField end
            if pose.expansion and pose.expansion:match("^color%-") and pose.expansion~="color-open" then selectedFields=colorStateField end
            if pose.expansion=="color-hsv" then selectedFields=hsvField end
            if pose.expansion=="color-expanded" or pose.expansion=="color-repositioned" then selectedFields=colorLayoutField end
            if pose.expansion=="slider-states" then selectedFields=sliderStateField end
            if pose.expansion=="destructive-states" then selectedFields=destructiveField end
            if pose.dropdown and pose.dropdown~=1 then selectedFields=menuStateField end
            if session.mode~="focused" and (pose.id=="dropdown-search-results" or pose.id=="dropdown-search-empty") then
                selectedFields={searchText=true,searchFocused=true,visibleRows=true,selectedRows=true,selection=true,scroll=true,popupShown=true,placement=true,truncatedRows=true}
            end
            if pose.expansion=="context-submenu" or pose.expansion=="context-tooltip" then selectedFields=menuStateField end
            if pose.expansion=="media" and pose.media~="font" then selectedFields=mediaStateField end
            if pose.page=="Data Display" and session.mode~="focused" and (pose.mode=="empty" or pose.mode=="loading" or pose.mode=="error" or pose.mode=="refresh") then selectedFields=tableStateField end
            if pose.id=="gameplay-states" then selectedFields=socketStateField end
            if pose.id=="editor-rule-undo" or pose.id=="editor-rule-match" then selectedFields=ruleUndoField end
            if pose.id:match("^editor%-progress%-") then selectedFields=progressField end
            if pose.spellcraft then component:CheckFixture(t, factPrefix) end
            if pose.databar then component:CheckFixture(t, factPrefix) end
            if pose.awakeningPose then
                local poseData = pose.awakeningPose
                local flip = poseData.dock ~= "bottom"
                local function CheckRims(surface, top, bottom, reference)
                    local wings, ornaments = 0, 0
                    for i, piece in ipairs(surface and surface.pieces or {}) do
                        if piece.name == "connected_wing" then wings = wings + 1 end
                        if piece.worldRim ~= nil then
                            t:Check(piece.worldRim == (flip and bottom or not flip and top), "world-facing rim follows its physical edge")
                        end
                        if piece.screenRim ~= nil then
                            t:Check(piece.screenRim == (flip and top or not flip and bottom), "screen-facing rim follows its physical edge")
                        end
                        if piece.ornament then
                            ornaments = ornaments + 1
                            local base = reference and reference.pieces[i]
                            if base then
                                t:Check(piece.ornamentPath == base.ornamentPath
                                    and table.concat(piece.ornamentUV, ",") == table.concat(base.ornamentUV, ","),
                                    "straight rims preserve the complete ornament texture and UVs")
                                local discrepancy = 0
                                for axis, value in ipairs(piece.ornamentBounds) do
                                    discrepancy = math.max(discrepancy, math.abs(value - base.ornamentBounds[axis]))
                                end
                                local pixels = discrepancy * surface.ppu
                                -- Side-by-side view origins can rasterize on
                                -- different pixel phases. The same-position HUD
                                -- sweep independently requires exact bounds.
                                t:Fact(factPrefix .. ".ornament.bounds.px." .. tostring(i)
                                    .. "." .. tostring(top) .. "." .. tostring(bottom), ("%.4f"):format(pixels))
                                t:Check(pixels <= 1.01, "side-by-side ornament bounds agree within one physical pixel")
                            end
                        end
                    end
                    t:Check(surface and surface.flipped == flip and wings == 2 and ornaments == 3,
                        "both shoulders and center retain their ornament")
                end
                if poseData.matrix then
                    local views = component.awakeningReview()
                    CheckRims(views[1], true, true)
                    CheckRims(views[2], false, true, views[1])
                    CheckRims(views[3], true, false, views[1])
                    CheckRims(views[4], false, false, views[1])
                else
                    t:Fact(factPrefix .. ".motion.nominal.ms", poseData.ms)
                    local time, context, search, active, surface = component.awakeningReview()
                    local tempered = not poseData.material or poseData.material == "tempered"
                    local ember = poseData.material == "living-ember"
                    local obsidian = poseData.material == "obsidian"
                    t:Check(surface and (surface.material == "Tempered") == tempered
                        and (surface.material == "Living Ember") == ember
                        and (surface.material == "Obsidian Forge") == obsidian, "selected rail material is visible")
                    if ember and surface then
                        t:Fact(factPrefix .. ".motion.light", surface.emberLight)
                        local lit = active and poseData.ms > 0 and poseData.ms < 1200
                        t:Check((surface.emberLight > 0) == lit, "Living Ember layers match the held phase")
                        if poseData.noRims then CheckRims(surface, false, false) end
                    end
                    if tempered and surface then
                        t:Fact(factPrefix .. ".motion.heat", surface.temperedHeat)
                        local lit = active and poseData.ms > 0 and poseData.ms < 1100
                        t:Check((surface.temperedHeat > 0) == lit, "Tempered heat matches the held phase")
                        if poseData.noRims then CheckRims(surface, false, false) end
                    end
                    t:Fact(factPrefix .. ".motion.context", context)
                    if poseData.search then t:Check(search, "shared search field is visible") end
                    local policy = R.Experience.Compose("databars", poseData.preset or "refined", poseData.reduced or R.Experience.Reduced())
                    if policy.reduced or not policy.decorative or policy.illumination <= 0 or poseData.interrupt then
                        t:Check(not active and context == (poseData.interrupt and "raid" or (poseData.to or "dungeon")),
                            "the latest reading settles without an active effect")
                    else
                        t:Check(active and math.abs(time * 1000 - poseData.ms) < 1,
                            "the production recipe reached the requested held phase")
                    end
                end
            end
            SpecimenDetails(t,i,samples,viewport,selectedFields)
            return true, stableBefore
        end
        if TL.Live.Capture(t,i,pose.id,nil,visible,true,BeforeCapture,factPrefix,
            {seconds=settleSeconds,frames=3,timeout=3,signature=signature,ready=function() return ready(true) end,report=session.mode~="full"})==false then return end
    end
    if last == #session.poses then
        if session.gameplay > 0 then
            CaptureStudio.Close()
            if session.mode == "databars" then
                if Databars.Gameplay(t, last + 1, function(close) session.closeDatabars = close end, session.selection) == false then return end
            else
                local probe = TL.SpellcraftProbe
                local capture = session.gameplay == 2 and probe.CaptureGameplay or probe.CaptureCurrent
                if capture(t, last + 1) == false then return end
            end
        end
        if session.captureWorkshop then
            CaptureStudio.Close()
            for offset = 1, 0, -1 do
                if not WorkshopPose(t, session.expected - offset, offset == 1) then return end
                session.closeWorkshop()
                session.closeWorkshop = nil
            end
        end
        local ctx=CaptureStudio.Context()
        if session.maxSetupMs then
            t:Fact("pose.setup.max.ms",string.format("%.2f",session.maxSetupMs)); t:Fact("pose.setup.max.pose",session.maxSetupPose)
        end
        if session.maxLayoutMs then
            t:Fact("layout.scan.max.wall.ms",string.format("%.2f",session.maxLayoutMs)); t:Fact("layout.scan.max.pose",session.maxLayoutPose)
        end
        for _,group in ipairs({"palette","derivedPaletteProposed","semantic","geometry","spacing","opacity","motionMs","layout"}) do
            for key,value in pairs(D.Tokens[group]) do if type(value)=="number" or type(value)=="string" and #value<=60 then t:Fact("token."..group.."."..key,ctx:Get(group.."."..key)) end end
        end
        for role,spec in pairs(D.Tokens.typography) do if type(spec)=="table" then t:Fact("token.font."..role,spec.font); t:Fact("token.size."..role,ctx:Get("typography."..role..".size")) end end
        t:Fact("texture.status.legend","assigned=texture path set; visual check pending")
        local assignedInputs, assignedGlyphs, assignedInstruments=0,{},0
        local assignedSockets = { previous = 0, refined = 0, r3 = 0 }
        for key,value in pairs(ctx.assets) do
            local glyph,nominal=key:match("^Editor/(.-)_(%d+)$")
            local socket = key:match("^Light/Spellcraft/(.+)$")
            if key:match("^Controls/text_field") and value=="assigned; visual check pending" then
                assignedInputs=assignedInputs+1
            elseif key:match("^Gameplay/Databars/") and value=="assigned; visual check pending" then
                assignedInstruments = assignedInstruments + 1
            elseif glyph and value=="assigned; visual check pending" then
                assignedGlyphs[glyph]=assignedGlyphs[glyph] or {}
                assignedGlyphs[glyph][#assignedGlyphs[glyph]+1]=tonumber(nominal)
            elseif socket and socket ~= "Refined/contact_shadow" and value=="assigned; visual check pending" then
                local version = socket:match("^R3/") and "r3" or socket:match("^Refined/") and "refined" or "previous"
                assignedSockets[version] = assignedSockets[version] + 1
            else
                t:Fact("texture."..key,value=="assigned; visual check pending" and "assigned" or ShortAsset(value))
            end
        end
        if assignedInstruments > 0 then t:Fact("texture.databars.assigned.count", assignedInstruments) end
        t:Fact("texture.input.assigned.count",assignedInputs)
        for glyph,sizes in pairs(assignedGlyphs) do
            table.sort(sizes)
            t:Fact("texture.Editor/"..glyph..".assigned",table.concat(sizes,","))
        end
        for version, count in pairs(assignedSockets) do
            if count > 0 then t:Fact("texture.spellcraft." .. version .. ".assigned.count", count) end
        end
        for role,row in pairs(ctx:FontAudit()) do
            t:Fact("font."..role..".requested",row.requested:match("[^/\\]+$")); t:Fact("font."..role..".exact",row.assigned); t:Fact("font."..role..".fallback",row.locale); t:Fact("font."..role..".mismatch",row.failed)
            t:Check(row.failed==0,"Font assignment matches for "..role)
        end
        local sizes={}
        for text,record in pairs(ctx.fontRegions) do
            local status,path,size=ctx:FontStatus(text); local value=(path and path:match("[^/\\]+$") or "unknown")..","..tostring(size)..","..tostring(status)
            sizes[record.role]=sizes[record.role] or {}; sizes[record.role][value]=true
        end
        for role,values in pairs(sizes) do local list={}; for v in pairs(values) do list[#list+1]=v end; table.sort(list); for i,v in ipairs(list) do t:Fact("font."..role..".actual."..i,v) end end
        CaptureStudio.ResetReview(); local initial=CaptureStudio.Stats(); Memory(t,"open")
        CaptureStudio.Close(); local closed=CaptureStudio.Stats(); t:Check(closed.active==0 and not closed.listening,"review settled on close")
        CaptureStudio.Show(); CaptureStudio.Close(); local repeated=CaptureStudio.Stats(); t:Check(repeated.frames==initial.frames,"review frame reuse")
        t:Fact("factory.frames",initial.frames); t:Fact("cached.pages",initial.pages); t:Fact("closed.animations",closed.active); t:Fact("closed.listeners",closed.listening); local activeLoading=0; for _,g in ipairs(ctx.loadingGroups or {}) do if g:IsPlaying() then activeLoading=activeLoading+1 end end; t:Fact("closed.loading.animations",activeLoading); t:Check(activeLoading==0,"loading groups stop when closed"); Memory(t,"closed")
        if session.selection == "elemental" or session.selection == "acceptance" then
            local effects = R.Experience.Effects
            local pool, held = effects.Stats(), 0
            effects.Each(function(handle)
                if handle.still and handle.opts.preview and handle.recipe:match("^spellcraft%.") then held = held + 1 end
            end)
            t:Fact("closed.imbuement.held", held)
            for _, key in ipairs({ "made", "inUse", "free", "peak", "budget", "misses" }) do
                t:Fact("closed.pool." .. key, pool[key])
            end
            t:Check(held == 0, "held Spellcraft poses released")
        end
        TL.Live.Diagnostics(t)
    end
end
if D and C and TL.Category and TL.Live then
    TL.Category{ id="design-studio",label="Design Studio native capture",optin=true }
    TL.Case{ id="design-studio.gallery",cat="design-studio",class="owned",budget=60,run=function(t) RunPoses(t,1,13) end }
    TL.Case{ id="design-studio.states",cat="design-studio",class="owned",budget=60,run=function(t) RunPoses(t,14,26) end }
    TL.Case{ id="design-studio.refinements",cat="design-studio",class="owned",budget=60,run=function(t) RunPoses(t,27,39) end }
    TL.Case{ id="design-studio.gameplay",cat="design-studio",class="owned",budget=60,run=function(t) RunPoses(t,40,48) end }
    TL.Case{ id="design-studio.compositions",cat="design-studio",class="owned",budget=60,run=function(t) RunPoses(t,49,52) end }
    TL.Case{ id="design-studio.interaction",cat="design-studio",class="owned",budget=60,run=function(t) RunPoses(t,53,69) end }
    TL.Case{ id="design-studio.selectors",cat="design-studio",class="owned",budget=60,run=function(t) RunPoses(t,70,90) end }
    TL.Case{ id="design-studio.editors",cat="design-studio",class="owned",budget=60,run=function(t) RunPoses(t,91,#poses) end }
    TL.Case{ id="design-studio.focused-table",cat="design-studio",class="owned",budget=60,run=function(t) RunPoses(t,1,8) end }
    TL.Case{ id="design-studio.focused-overlays",cat="design-studio",class="owned",budget=60,run=function(t) RunPoses(t,9,#focusedPoses) end }
    if Spellcraft then
        TL.Case{ id="design-studio.spellcraft",cat="design-studio",class="owned",budget=65,
            run=function(t) RunPoses(t,1,session and #session.poses or #Spellcraft.poses) end }
    end
    if Databars and Databars.Available() then
        TL.Case{ id="design-studio.databars", cat="design-studio", class="owned", budget=65,
            run=function(t) RunPoses(t,1,session and #session.poses or #Databars.poses) end }
    end
end
function Studio.Capture(mode, selection)
    if mode == "databars" and (not Databars or not Databars.Available()) then
        R.Print("The Forged Instruments renderer is unavailable in this build."); return false
    end
    if mode == "spellcraft" and (not Spellcraft or not Spellcraft.Available()) then
        R.Print(Spellcraft and Spellcraft.Unavailable or "Spellcraft review is unavailable in this build.")
        return false
    end
    if not D or not C or session or TL.Runner.Active() or InCombatLockdown() then
        R.Print("Start Design Studio capture outside combat with no active Lab run."); return false
    end
    local plan
    plan, mode = CapturePlan(mode, selection)
    if TL.SpellcraftProbe and TL.SpellcraftProbe.Active() then
        R.Print("Finish the live probe with /tuilab spellcraft stop before starting capture.")
        return false
    end
    if mode == "databars" and selection == "parity" then
        local ready, reason = Databars.CanCaptureParity()
        if not ready then R.Print("%s", reason); return false end
    end
    if mode == "databars" and (selection == "emberhud" or selection == "temperedhud" or selection == "bronzehud") then
        local ready, reason = Databars.CanCaptureCenterpiece()
        if not ready then R.Print("%s", reason); return false end
    end
    if mode == "databars" and selection == "edge" then
        local ready, reason = Databars.CanCaptureEdge()
        if not ready then R.Print("%s", reason); return false end
    end
    if mode == "databars" and selection == "adaptive" and R.SettingsCenter and R.SettingsCenter.IsShown() then
        R.Print("Close Settings before starting the Adaptive Centerpiece capture.")
        return false
    end
    local gameplay = GameplayCount(mode, selection)
    if selection == "iron" and gameplay == 0 then
        R.Print("Show a TwichUI action bar with Dark Iron selected and let one button rest before starting the comparison.")
        return false
    end
    if not TL.Live.Begin("DESIGN") then
        R.Print("Start Design Studio capture outside combat with no active Lab run."); return false
    end
    local normal = Studio.Frame()
    local workshop = selection ~= "iron" and selection ~= "acceptance" and CaptureWorkshop(mode, true)
    local expected = #plan + gameplay + (workshop and 2 or 0)
    R.Print("Design Studio "..mode.." capture starting ("..expected.." screenshots). Use /tuilab autoreload cancel to stay after capture. Keep the mouse outside the gallery.")
    session={ normal=normal, alpha=normal and normal:GetAlpha(), mode=mode, selection=selection, poses=plan, expected=expected,
        gameplay=gameplay, captureWorkshop=workshop }
    if normal and normal:IsShown() then normal:SetAlpha(0) end
    -- The ordinary studio remains in place. The review is a separate top-level overlay.
    -- Keep the pointer outside the review during the sweep; rendered hover/press poses exercise owned handlers only.
    local function Done(summary)
        local clean = true
        local function Restore(fn, ...)
            local ok, err = pcall(fn, ...)
            if not ok then
                clean = false
                if R.Fault then R.Fault("Design Studio capture cleanup", err) end
            end
        end
        if session.mode == "spellcraft" and session.gameplay == 2 then Restore(TL.SpellcraftProbe.RestoreGameplay) end
        if session.closeWorkshop then Restore(session.closeWorkshop) end
        if session.closeDatabars then Restore(session.closeDatabars) end
        Restore(CaptureStudio.ResetReview)
        Restore(CaptureStudio.Close)
        local saved=session; session=nil
        if saved.normal then Restore(saved.normal.SetAlpha, saved.normal, saved.alpha) end
        local run = TL.Live.End()
        if run then run.cleanupFailed = not clean end
        if summary then TL.Live.Finish(summary, run) end
    end
    local cases={}
    for _,case in ipairs(TL.Select({["design-studio"]=true})) do
        local caseMode = "full"
        if case.id == "design-studio.spellcraft" then caseMode = "spellcraft"
        elseif case.id == "design-studio.databars" then caseMode = "databars"
        elseif case.id:find("design-studio.focused-", 1, true) == 1 then caseMode = "focused" end
        if caseMode == mode then cases[#cases + 1] = case end
    end
    local ok=TL.Runner.Start(cases,{cats={"design-studio"},onDone=Done})
    if not ok then Done() end
    return ok
end
function Studio.StopCapture(mode) if session and (not mode or session.mode == mode) then TL.Runner.Stop("user") end end
