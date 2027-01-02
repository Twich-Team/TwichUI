-- Synthetic factory/layout and gallery lifecycle checks. Native visuals, focus and clipping require the owner sweep.
dofile(TESTS .. "mi_mock.lua")
local core = ROOT .. "design/"
local base = ROOT .. "../TwichUI_TestLab/"
local function Load(c, file)
    local chunk = assert(loadfile(file)); setfenv(chunk, c); chunk("!!!TwichUI", {})
end
local function Same(a, b, label) assert(a == b, (label or "value") .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
local c = MIClient("Design", { files = {}, db = { modules = {}, ui = { sentinel = "preserve" } } })
c.UISpecialFrames = {}
local function Frame(kind, name, parent)
    local f = MIFake(kind, parent)
    f.SetFrameStrata = function(self, strata) self.strata = strata end
    f.IsEventRegistered = function(self, event) return self.events[event] == true end
    f.UnregisterAllEvents = function(self) self.events = {} end
    f.GetMinMaxValues = function(self) return self.min, self.max end
    f.SetMinMaxValues = function(self, lo, hi) self.min, self.max = lo, hi end
    f.SetValue = function(self, v)
        if self.min then v = math.max(self.min, math.min(self.max, v)) end
        if self.value ~= v then self.value = v; self:Fire("OnValueChanged", v) end
    end
    f.GetValue = function(self) return self.value end
    f.SetThumbTexture = function(self, texture) self.thumb = texture end
    f.GetThumbTexture = function(self) return self.thumb end
    f.GetTexture = function(self) return self.texture end
    f.SetVertexColor = function(self, ...) self.vertex = { ... } end
    f.GetVertexColor = function(self) return unpack(self.vertex or { 1, 1, 1, 1 }) end
    f.CreateAnimationGroup = function(self)
        local rotation = {}
        function rotation:SetDegrees(degrees) self.degrees = degrees end
        function rotation:SetDuration(duration) self.duration = duration end
        function rotation:SetOrder() end
        function rotation:SetOrigin(point) self.origin = point end
        function rotation:SetSmoothing(smoothing) self.smoothing = smoothing end
        function rotation:SetStartDelay(delay) self.startDelay = delay end
        function rotation:SetEndDelay(delay) self.endDelay = delay end
        function rotation:GetProgress() return 0 end
        function rotation:GetSmoothProgress() return 0 end
        function rotation:GetDegrees() return self.degrees end
        local group = { playing = false, rotation = rotation }
        function group:CreateAnimation(kind) Same(kind, "Rotation"); return self.rotation end
        function group:SetLooping(mode) self.loop = mode end
        function group:IsPlaying() return self.playing end
        function group:Play() self.playing = true end
        function group:Stop() self.playing = false end
        function group:GetElapsed() return 0 end
        self.group = group
        return group
    end
    f.SetTexCoord = function(self, ...) self.coords = { ... } end
    f.SetColorTexture = function(self, ...) self.rgba = { ... } end
    f.SetFont = function(self, path, size) self.fontPath, self.fontSize = path, size end -- native may return nil
    f.GetFont = function(self) return self.fontPath or "Fonts\\FRIZQT__.TTF", self.fontSize or 12, "" end
    f.SetText = function(self, t)
        if kind == "FontString" then assert(type(t) ~= "boolean", "FontString:SetText requires text") end
        self.text = tostring(t or ""); self:Fire("OnTextChanged", false)
    end
    f.Disable = function(self) self:SetEnabled(false) end
    f.Enable = function(self) self:SetEnabled(true) end
    f.CreateTexture = function(self) return Frame("Texture", nil, self) end
    f.CreateMaskTexture = function(self) return Frame("MaskTexture", nil, self) end
    f.AddMaskTexture = function(self, mask) assert(not self.mask); self.mask = mask end
    f.RemoveMaskTexture = function(self, mask) Same(self.mask, mask); self.mask = nil end
    f.GetNumMaskTextures = function(self) return self.mask and 1 or 0 end
    f.CreateFontString = function(self) return Frame("FontString", nil, self) end
    f.SetSize = function(self, w, h) local changed = self.w ~= w or self.h ~= h; self.w, self.h = w, h; if changed then self:Fire("OnSizeChanged", w, h) end end
    f.SetWidth = function(self, w) self:SetSize(w, self.h) end
    f.SetHeight = function(self, h) self:SetSize(self.w, h) end
    if name then c[name] = f end
    return f
end
c.CreateFrame = Frame
c.UIParent = Frame("Frame"); c.UIParent:SetSize(1280, 720)
c.GetPhysicalScreenSize = function() return 1920, 1080 end
c.GetTime = function() return 100 end
c.GetBuildInfo = function() return "1.60.1", "71542" end
c.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
c.TwichUI.MenuStyle = { Fonts = { Usable = function() return true end } }
Load(c, ROOT .. "chronicle/Style.lua"); Load(c, ROOT .. "Look.lua")
local before = MI_MADE
Load(c, core .. "Tokens.lua"); Load(c, core .. "Theme.lua"); Load(c, core .. "Components.lua"); Load(c, core .. "Keycap.lua"); Load(c, core .. "Pieces.lua")
Load(c, core .. "Interaction.lua"); Load(c, core .. "ListMarker.lua"); Load(c, core .. "MapStack.lua"); Load(c, core .. "MediaSelectors.lua"); Load(c, core .. "ColorPicker.lua"); Load(c, core .. "Production.lua")
Same(MI_MADE, before, "core candidate creates no frames at load")
local D, C = c.TwichUI.DesignTheme, c.TwichUI.DesignComponents
local tokens = D.Tokens
local count = 0
for key in pairs(tokens.assets) do
    count = count + 1
    local path = D.Asset(key):gsub("^.*media\\", ROOT .. "media/"):gsub("\\", "/")
    local f = assert(io.open(path, "rb"), path); local h = f:read(18); f:close()
    Same(h:byte(3), 2, "TGA uncompressed truecolor"); Same(h:byte(17), 32, "TGA 32 bit")
end
Same(count, 852, "registered Quiet Forged artwork including denomination coins")
do
    local ctx = D.New()
    local keycap = C.Keycap(ctx, c.UIParent, 96, 30)
    keycap:SetKeycap("Ctrl+F", "override", "Native command held underneath")
    Same(keycap.state, "override")
    Same(keycap:GetWidth(), 96)
    assert(keycap.description:find("Intentional override", 1, true))
    assert(ctx.assets["Settings/keycaps/override"])
    keycap:SetSelected(true)
    assert(ctx.assets["Settings/keycaps/selected"])
    keycap:SetFocused(true)
    assert(ctx.assets["Settings/keycaps/focus"])
    keycap:SetKeycap("Ctrl+F", "missing")
    Same(keycap.state, "disabled", "unknown state cannot look available")
end
for _, material in ipairs({ "iron", "brass", "minimal" }) do
    for _, weight in ipairs({ "slim", "medium", "broad" }) do
        local mask
        for _, tone in ipairs({ "neutral", "bright", "warm", "forged", "cold" }) do
            local key = "Light/Spellcraft/R3/" .. material .. "_" .. weight .. "_" .. tone
            local path = D.Asset(key):gsub("^.*media\\", ROOT .. "media/"):gsub("\\", "/")
            local f = assert(io.open(path, "rb"), path)
            local bytes = f:read("*a"); f:close()
            Same(bytes:sub(13, 18), string.char(64, 0, 64, 0, 32, 40), "R3 format and orientation")
            Same(#bytes, 18 + 64 * 64 * 4, "R3 byte count")
            local alpha = bytes:sub(19):gsub("...(.)", "%1")
            if material == "iron" and tone == "neutral" then
                local shadow, face, highlight = false, false, false
                for i = 19, #bytes, 4 do
                    local b, g, r, a = bytes:byte(i, i + 3)
                    if a > 0 then
                        assert(r >= 0x15 and g >= 0x17 and b >= 0x19, "neutral Iron preserves its inner lip floor")
                        assert(r <= 0x48 and g <= 0x4B and b <= 0x4E, "neutral Iron includes no silver highlights")
                        shadow = shadow or r <= 0x22
                        face = face or r == 0x2C
                        highlight = highlight or r >= 0x44
                    end
                end
                assert(shadow and face and highlight, "neutral Iron retains contrast across the bevel and metal face")
            end
            Same(alpha:byte(32 * 64 + 33), 0, "R3 keeps the icon aperture transparent")
            mask = mask or alpha
            Same(alpha, mask, "Awakening tones have identical coverage")
        end
    end
end
for key in pairs(tokens.fontFiles) do
    local path = D.Font(key):gsub("^.*media\\", ROOT .. "media/"):gsub("\\", "/")
    local f = assert(io.open(path, "rb"), path); Same(f:read(4), string.char(0, 1, 0, 0), "TrueType header"); f:close()
end
local ctx = D.New({ ["palette.warmIvory"] = "#FFFFFF" }, { ["palette.warmIvory"] = "#EEEEEE" })
Same(ctx:Hex("bodyText"), "#EEEEEE", "feature beats global")
assert(ctx:Set("palette.warmIvory", "#AABBCC")); Same(ctx:Hex("bodyText"), "#AABBCC")
assert(not ctx:Set("opacity.window", 0)); assert(not ctx:Set("palette.warmIvory", "bad")); assert(not ctx:Set("motionMs.hover", 1000))
ctx:Compare(true); Same(ctx:Hex("bodyText"), "#EAE3D5"); ctx:Compare(false)
ctx:Set("opacity.window", .95); Same(ctx:Export(), "schemaVersion=1\npreset=twichui-quiet-forged\nopacity.window=0.95\npalette.warmIvory=#AABBCC")
ctx:Reset({ "palette.warmIvory" }); Same(ctx:Hex("bodyText"), "#EEEEEE"); ctx:Reset(); Same(ctx:Get("opacity.window"), .98)
-- Physical-size selection reuses approved artwork rather than overscaling every original.
Same(D.PixelsPerUnit(c.UIParent),1.5)
Same(D.SizedAsset("Loading/forged_ring_arc",16),"Loading/forged_ring_arc_16")
Same(D.SizedAsset("Loading/forged_ring_arc",30),"Loading/forged_ring_arc_32")
Same(D.SizedAsset("Loading/forged_ring_arc",220),"Loading/forged_ring_arc")
local artCtx = D.New()
local hourglass = C.Loading(artCtx,c.UIParent,20,"turning_hourglass")
local loadingGroup = artCtx.loadingGroups[1]
Same(loadingGroup.loop,"BOUNCE"); Same(loadingGroup.rotation.degrees,180)
Same(loadingGroup.rotation.duration,.35); Same(loadingGroup.rotation.startDelay,.4); Same(loadingGroup.rotation.endDelay,.4)
Same(hourglass:ReviewDetails().sourcePixels,32); Same(hourglass:ReviewDetails().animation,"elapsed")
artCtx:Set("motion.reduced",true); Same(loadingGroup:IsPlaying(),false)
artCtx:Set("motion.reduced",false); Same(loadingGroup:IsPlaying(),true)
hourglass:Hide(); Same(loadingGroup:IsPlaying(),false); hourglass:Show(); Same(loadingGroup:IsPlaying(),true)
hourglass:SetReviewStationary(true); Same(loadingGroup:IsPlaying(),false)
hourglass:SetReviewStationary(false); Same(loadingGroup:IsPlaying(),true)
hourglass:SetPhase(.25); Same(hourglass:ReviewDetails().animation,"posed")
hourglass:SetActive(true); Same(hourglass:ReviewDetails().animation,"elapsed")
hourglass:SetActive(false); Same(loadingGroup:IsPlaying(),false)
local slider = C.Slider(artCtx,c.UIParent,160,0,180,10,120)
assert(slider:ReviewDetails().thumbVisible); Same(slider:ReviewDetails().thumbX,92)
slider:SetValue(0); Same(slider:ReviewDetails().thumbX,0)
slider:SetValue(180); Same(slider:ReviewDetails().thumbX,138)
slider:Disable(); assert(slider:ReviewDetails().thumbVisible); slider:Enable()
-- Both physical sizes use the same state controller and original silhouettes.
local clicked=0
local marker=C.ListMarker(artCtx,c.UIParent,16,{onClick=function() clicked=clicked+1 end})
Same(marker:ReviewDetails().sourcePixels,32,"16 logical at 1.5 UI pixels")
assert(marker:ReviewDetails().texture:find("list_marker_outline_32.tga",1,true))
local spacious=C.ListMarker(artCtx,c.UIParent,24,{listed=true})
Same(spacious:ReviewDetails().sourcePixels,64,"24 logical at 1.5 UI pixels")
assert(spacious:ReviewDetails().texture:find("list_marker_filled_64.tga",1,true))
for _,listed in ipairs({false,true}) do
    marker:SetListed(listed)
    for _,state in ipairs({"normal","hover","pressed","focused","disabled"}) do
        marker:SetReviewState(state)
        local facts=marker:ReviewDetails()
        Same(facts.interaction,state);Same(facts.listed,listed);Same(facts.artWidth,16)
        assert(facts.texture:find(listed and "list_marker_filled" or "list_marker_outline",1,true))
    end
end
marker:Fire("OnClick");Same(clicked,0,"disabled marker cannot invoke chooser")
marker:SetReviewState("normal");marker:Fire("OnClick");Same(clicked,1)
marker:SetReviewState("hover");marker:Hide();Same(marker:ReviewDetails().interaction,"normal")
marker:Show()
c.GetPhysicalScreenSize=function() return 1280,720 end
marker:SetListed(false);Same(marker:ReviewDetails().sourcePixels,16)
c.GetPhysicalScreenSize=function() return 1920,1080 end
marker:Hide()
local socket = C.Socket(artCtx,c.UIParent,48,132223,"antique_brass")
local socketFacts = socket:ReviewDetails()
assert(socketFacts.socket:find("icon_socket_antique_brass.tga",1,true)); assert(socketFacts.iconInset >= 4.5)
socket:SetState("selected","1","8"); socket:Fire("OnEnter"); Same(socket:ReviewDetails().state,"selected")
Same(socket:ReviewDetails().keybind,"1"); Same(socket:ReviewDetails().count,"8")
socket:SetState("empty"); Same(socket:ReviewDetails().iconVisible,false)
socket:SetState("cooldown"); Same(socket:ReviewDetails().cooldownVisible,true); socket:Hide(); Same(socket:ReviewDetails().cooldownVisible,false)
for _, height in ipairs({ 10, 24 }) do
    local outer, fill = C.Progress(artCtx,c.UIParent,200,height,{.26,.67,.22},0)
    local facts = outer:ReviewDetails()
    Same(facts.inset,height*6/32); assert(facts.edgeLevel > facts.barLevel)
    for _, value in ipairs({0,1,25,50,99,100}) do fill:SetValue(value); Same(outer:ReviewDetails().value,value) end
end
-- Read the actual assigned path, including a nil-returning successful setter, and detect silent fallback.
local heading = C.Text(ctx, c.UIParent, "windowTitle", "Window title")
Same(ctx:FontStatus(heading), "assigned"); Same(heading:GetFont(), D.Font("headingSemibold"))
local body = C.Text(ctx, c.UIParent, "body", "Body")
Same(ctx:FontStatus(body), "assigned"); Same(body:GetFont(), D.Font("bodyRegular"))
heading:SetFont(c.STANDARD_TEXT_FONT,25)
Same(ctx:FontAudit().windowTitle.failed,1,"external overwrite detected")
ctx:Refresh(); Same(ctx:FontAudit().windowTitle.assigned,1,"refresh restores requested face")
local broken = Frame("FontString", nil, c.UIParent)
broken.SetFont = function(self, path, size) self.fontPath, self.fontSize = c.STANDARD_TEXT_FONT, size; return true end
ctx:Font(broken,"sectionTitle"); Same(ctx:FontStatus(broken),"assignment mismatch","silent native fallback reported")
local rejected = Frame("FontString", nil, c.UIParent)
rejected.SetFont = function(self,path,size) if path == c.STANDARD_TEXT_FONT then self.fontPath,self.fontSize=path,size; return true end return false end
ctx:Font(rejected,"navigation"); Same(ctx:FontStatus(rejected),"font rejected")
local status,path = ctx:FontStatus(rejected); Same(path,c.STANDARD_TEXT_FONT)

for _, display in ipairs({ {1920,1080,1}, {2560,1440,1}, {3440,1440,1}, {5120,1440,1}, {1920,1080,1.5} }) do
    local w, h = display[1]/display[3], display[2]/display[3]
    local l = D.Layout(w,h,display[3]); assert(l.windowWidth <= w-32 and l.windowHeight <= h-32)
    Same(l.centerX,w/2); Same(l.centerY,h/2-130); Same(l.edgeX,w-16)
end
local button = C.Button(ctx, c.UIParent, "Test", 120, "primary")
button:SetText("Changed")
assert(button.text:GetText() == "Changed", "a button's words change on the label that is seen")
button:Fire("OnEnter"); Same(ctx:Active(), 1); button:Fire("OnLeave"); ctx:Stop(); Same(ctx:Active(),0)
ctx:Set("motion.reduced", true); button:Fire("OnEnter"); Same(ctx:Active(),0)
local values = {}
local toggle = C.Check(ctx, c.UIParent, "Mock", false, function(v) values[#values+1] = v end, true)
toggle:Fire("OnClick"); Same(toggle:GetValue(), true); Same(values[1], true)
toggle:Fire("OnClick"); Same(toggle:GetValue(), false)
local dropdown = C.Dropdown(ctx, c.UIParent, 160, { "One", "Two" }, "One", function(v) values[#values+1] = v end)
dropdown:Fire("OnClick"); Same(ctx.popups[1]:IsShown(), true)
local menu = dropdown:ReviewDetails()
Same(menu.popupWidth, 160, "short menu matches the trigger")
Same(menu.scrollbarShown, false, "short menu has no gutter")
Same(menu.selectedRows, 1); Same(menu.focusRows, 0, "opening does not duplicate selection")
ctx:ClosePopovers(); Same(ctx.popups[1]:IsShown(), false)
local searchable = C.Dropdown(ctx, c.UIParent, 200, {
    { label = "Cloth", icon = "category-art", illustrated = true }, { label = "Leather", icon = 134252 },
    { label = "Ore", disabled = true }, "Herbs", "Gems", "Coins",
}, "Leather", function(v) values[#values+1] = v end, { searchable = true, maxRows = 3 })
searchable:OpenMenu(); menu = searchable:ReviewDetails()
Same(menu.scrollbarShown, true); Same(menu.searchFocused, true); Same(menu.selectedRows, 1)
Same(menu.viewportWidth, 200 - 10 - tokens.geometry.scrollbarWidth - tokens.geometry.scrollbarGap)
local scrollableHeight = menu.popupHeight
searchable:ReviewSearch("herbs"); menu = searchable:ReviewDetails()
Same(menu.scrollbarShown, false); Same(menu.visibleRows, 1); Same(menu.viewportWidth, 190)
assert(menu.popupHeight < scrollableHeight, "filter shrinks menu height")
searchable:ReviewSearch("zzz"); menu = searchable:ReviewDetails()
Same(menu.visibleRows, 0); Same(menu.scrollbarShown, false); Same(menu.viewportHeight, tokens.geometry.controlHeight)
searchable:ReviewSearch(""); Same(searchable:ReviewDetails().scrollbarShown, true)
local searchBox
for _, child in ipairs(ctx.popups[#ctx.popups].children) do if child.kind == "EditBox" then searchBox = child; break end end
assert(searchBox); searchBox:Fire("OnArrowPressed", "DOWN")
menu = searchable:ReviewDetails(); Same(menu.focusRows, 1); Same(menu.selectedRows, 1); Same(menu.keyboardIndex, 4, "keyboard skips disabled entries")
searchBox:Fire("OnEnterPressed"); Same(values[#values], "Herbs"); Same(searchable:ReviewDetails().popupShown, false)
Same(searchBox:HasFocus(), false, "closing search releases keyboard focus")
searchable:OpenMenu(); searchable:Hide(); Same(searchable:ReviewDetails().popupShown, false, "hiding trigger closes its popup")
local edgeMenu = C.Dropdown(ctx, c.UIParent, 110, { "Short", "A deliberately much longer menu option" }, "Short", nil)
edgeMenu.GetBottom = function() return 25 end
edgeMenu.GetTop = function() return 57 end
edgeMenu:OpenMenu(); menu = edgeMenu:ReviewDetails()
Same(menu.placement, "above", "opens above a trigger near the screen bottom")
assert(menu.popupWidth > 110, "long labels widen the popup")
ctx:ClosePopovers()
-- The very same scrollbar is used by scroll frames and pooled tabular rows. Proportional sizing,
-- minimum thumb and top-origin movement work without a polling handler.
local changes = 0
local bar = C.Scrollbar(ctx, c.UIParent, function(v) changes = changes + 1; values.last = v end)
bar:SetSize(14,200); bar:SetMetrics(1000,100,0)
Same(bar:GetThumbTexture():GetHeight(),tokens.geometry.scrollbarMinThumb)
Same(bar:GetValue(),0); Same(changes,0,"programmatic range does not call consumer")
bar:MoveBy(3); Same(values.last,3); Same(changes,1)
bar:SetMetrics(8,4,1); Same(bar:GetThumbTexture():GetHeight(),100); Same(bar:GetValue(),1); Same(changes,1)
bar:SetMetrics(4,4,0); Same(bar:IsShown(),false); Same(bar:GetScript("OnUpdate"),nil)
local scrollArea, scrollContent = C.Scroll(ctx,c.UIParent)
scrollArea:SetSize(250,200); scrollContent:SetHeight(500); Same(scrollArea.ScrollBar:IsShown(),true)
scrollContent:SetHeight(100); Same(scrollArea.ScrollBar:IsShown(),false,"short content hides the scrollbar")
-- Native scroll clipping gets one cancellable settled-layout refresh, even when
-- several regions change during a single reflow.
scrollArea:RefreshLayout()
local previousTimer, clipRefreshes, scheduled, canceled, flush = c.C_Timer, 0, 0, 0, nil
c.C_Timer = { NewTimer=function(_, callback)
    scheduled,flush=scheduled+1,callback
    return {Cancel=function() canceled=canceled+1 end}
end }
scrollArea.UpdateScrollChildRect=function() clipRefreshes=clipRefreshes+1 end
scrollArea:RequestLayout(); scrollArea:RequestLayout()
Same(scheduled,1,"coalesced native viewport refresh")
flush(); Same(clipRefreshes,1,"settled child rect refreshed")
scrollArea:RequestLayout(); scrollArea:Hide()
Same(canceled,1,"hidden viewport cancels pending layout refresh")
c.C_Timer=previousTimer
scrollArea:Show(); scrollArea:RefreshLayout()
local function Coins(v) return C.CoinText(v) end
do
    local small = C.ForgedCoinSuffixes(13, 26)
    local medium = C.ForgedCoinSuffixes(20, 47)
    local large = C.ForgedCoinSuffixes(28, 88)
    for _, kind in ipairs({ "gold", "silver", "copper" }) do
        assert(small[kind]:find("Currency\\" .. kind .. "_32.tga:13:13:0:0|t", 1, true))
        assert(medium[kind]:find("Currency\\" .. kind .. "_64.tga:20:20:0:0|t", 1, true))
        assert(large[kind]:find("Currency\\" .. kind .. "_128.tga:28:28:0:0|t", 1, true))
    end
end
c.C_CurrencyInfo = nil
assert(Coins(72):find("72 ",1,true) and Coins(72):find("CopperIcon",1,true) and not Coins(72):find("SilverIcon",1,true))
assert(Coins(110):find("SilverIcon",1,true) and Coins(110):find("CopperIcon",1,true) and not Coins(110):find("GoldIcon",1,true))
assert(Coins(10203):find("GoldIcon",1,true) and Coins(10203):find("SilverIcon",1,true) and Coins(10203):find("CopperIcon",1,true))
Same(Coins(-1), ""); Same(Coins(.5), "")
c.C_CurrencyInfo = { GetCoinTextureString = function(n,size) return tostring(n) .. "|TNativeCoin:14|t" end }
Same(Coins(72),"72|TNativeCoin:14|t")
local forgedBalance = C.CoinText(10203, 13, "forged", 26)
for _, kind in ipairs({ "gold", "silver", "copper" }) do
    assert(forgedBalance:find("Currency\\" .. kind .. "_32.tga", 1, true))
end
c.C_CurrencyInfo=nil
local money = C.MoneyCell(ctx,c.UIParent)
local function Denominations()
    local n=0; for _, child in ipairs(money.children) do if child.kind == "Texture" and child:IsShown() then n=n+1 end end; return n
end
money:SetAmount(72); Same(Denominations(),1,"copper only")
money:SetAmount(110); Same(Denominations(),2,"silver and copper")
money:SetAmount(10203); Same(Denominations(),3,"all denominations")
local data = {
    { id=1, name="Cheap", price=72 }, { id=2, name="Middle", price=110 }, { id=3, name="Expensive", price=10203 },
}
local grid = C.Table(ctx,c.UIParent,{
    {key="name",label="Item",fraction=.7,min=140,icon=true},
    {key="price",label="Lowest price",shortLabel="Price",labelWidth=132,fraction=.3,min=100,numeric=true,coin=true},
},2,nil,{sortKey="price"})
grid:SetItems(data)
assert(not grid:ReviewDetails().layoutReady and not grid.rows[1]:IsShown(),"unresolved table width cannot publish detached artwork")
grid:SetWidth(620)
Same(grid:ReviewDetails().populated,2,"resolved geometry publishes pooled rows")
Same(grid.rows[1].item.id,1); Same(grid.rows[1].icon:GetWidth(),tokens.geometry.tableIconSize)
local state=grid.rows[1].visualState
Same(state.wash.rgba[4],1,"hover tint must have opaque intrinsic alpha")
ctx:Set("motion.reduced",true);grid.rows[1]:Fire("OnEnter")
assert(state.wash:GetAlpha()*state.wash.rgba[4]>.17,"rendered wash combines nonzero texture and object alpha")
grid.rows[1]:Fire("OnLeave");Same(state.wash:GetAlpha(),0,"leave clears actual rendered wash")
local field=C.Input(ctx,c.UIParent,280,"Focus geometry")
field:Fire("OnEditFocusGained")
assert(field.designFocus.shown and #field.designFocus.pieces==3 and field.designFocus.asset=="Controls/text_field_focus","focus samples the real control silhouette")
Same(field.designFocus.capX,field:GetHeight()/2);Same(field.designFocus.capY,0)
field:Fire("OnEditFocusLost");assert(not field.designFocus.shown,"blur hides authored rim")
local oldHook=c.hooksecurefunc
c.hooksecurefunc=function(object,key,callback)
 local original=object[key]
 object[key]=function(...) local values={original(...)};callback(...);return unpack(values) end
end
for _,width in ipairs({96,280,520}) do
 local input=C.Input(ctx,c.UIParent,width,"2",nil,function(value) return tonumber(value) and tonumber(value)>0 end)
 input:Fire("OnEditFocusGained");Same(input:GetWidth(),width,"focus never changes hit bounds")
 Same(input.designFocus.capX,16);Same(input.designFocus.capY,0)
 input:SetText("-1");assert(input:ReviewDetails().invalid and input.designFocus.shown and input.designFocus.asset=="Controls/text_field_invalid","invalid overrides focus without losing caret")
 input:Disable();assert(not input.designFocus.shown and input.designFocus.asset=="Controls/text_field_disabled","disabled overrides invalid/focus")
 input:Enable();assert(not input.designFocus.shown and input.designFocus.asset=="Controls/text_field_invalid","enable preserves validation without stealing focus")
 input:SetText("2");input:Fire("OnEnter");assert(input.designFocus.asset=="Controls/text_field_hover")
 input:Fire("OnLeave");assert(input.designFocus.asset=="Controls/text_field")
 local surface=input.designInput.surface;input:Fire("OnEditFocusGained");input:Fire("OnEditFocusLost");assert(input.designInput.surface==surface,"states reuse same textures")
end
c.hooksecurefunc=oldHook
ctx:Set("motion.reduced",false)
Same(grid.rows[1]:GetHeight(),tokens.geometry.tableRowHeight); Same(grid.headings[1].arrow:IsShown(),false); Same(grid.headings[2].arrow:IsShown(),true)
Same(grid.headings[2].arrow.coords[3],1,"upward ascending arrow")
grid.headings[2]:Fire("OnClick"); Same(grid.rows[1].item.id,3); Same(grid.headings[2].arrow.coords[3],0,"downward descending arrow")
grid:Scroll(-1); Same(grid.first,2); Same(grid.rows[1].item.id,2)
local scrolled = grid:ReviewDetails()
assert(scrolled.first==2 and scrolled.last==3 and scrolled.populated==2 and scrolled.headings==2 and scrolled.badParents==0,"scrolled result/header ownership stays complete")
grid:SetSelection(2); Same(grid.rows[1].selection:IsShown(),true)
grid:SetQuery("cheap"); Same(grid.first,1); Same(grid.rows[1].item.id,1); Same(grid.scrollbar:IsShown(),false)
local recycled=grid.rows[2]; assert(not recycled:IsShown() and not recycled.icon:IsShown() and recycled.cells[1]:GetText()=="","hidden row clears artwork and label")
for _, part in ipairs(recycled.cells[2].children) do assert(not part:IsShown(),"hidden row clears coin regions") end
grid:SetQuery(""); grid:SetCapacity(1); Same(grid.rows[2]:IsShown(),false); grid:SetCapacity(2); Same(grid.rows[2]:IsShown(),true)
grid:SetDense(true); Same(grid.rows[1]:GetHeight(),tokens.geometry.denseTableRowHeight); Same(grid.rows[1].icon:GetWidth(),tokens.geometry.denseTableIconSize)
local denseAnchors=grid.rows[1].points
grid:SetDense(true); Same(grid.rows[1].points,denseAnchors,"unchanged density keeps native row anchors")
grid:SetDense(false); Same(grid:ReviewDetails().populated,2,"density round trip retains both rows")
grid:SetWidth(240); Same(grid.headings[2].text:GetText(),"Price","short heading retained at narrow widths")

local panel = C.Frame(ctx, "Frame", c.UIParent); panel:SetSize(420, 300)
local corners, rails = C.Border(ctx, panel); Same(#corners,4); Same(#rails,4)
for _, corner in ipairs(corners) do Same(corner:GetWidth(),32); Same(corner:GetHeight(),32) end
panel:SetSize(640,384); for _, corner in ipairs(corners) do Same(corner:GetWidth(),32) end
Load(c,ROOT.."modules/Media.lua"); Load(c,ROOT.."reminders/ArtData.lua"); Load(c,ROOT.."artwork/Catalog.lua")
dofile(TESTS.."design_media_checks.lua")(c,C,D.New())
local registered, captured = {}, {}
local factBytes, captureClock, captureFacts = 0, 0, {}
local labFrame = Frame("Frame",nil,c.UIParent)
c.TwichUI.TestLab = {
    Category=function() end, Case=function(case) registered[#registered+1]=case end,
    Select=function() return registered end,
    Live={ Begin=function() return true end, End=function() end, Layout=function() return 0,1,1 end,
        Settle=function(t,options)
            assert(options.seconds>=.3 and options.frames>=3 and options.signature and options.ready)
            local before=options.signature(); t:Wait(options.seconds)
            local okay=options.visible() and options.ready() and before==options.signature()
            return okay,{status=okay and "stable" or "timeout",elapsed=options.seconds,frames=3,changes=0,stableFrames=3}
        end,
        Capture=function(t,i,id,_,visible,_,beforeCapture,factPrefix,options)
            assert(visible()); options.visible=visible
            local stable=c.TwichUI.TestLab.Live.Settle(t,options)
            assert(beforeCapture()~=false); captured[i]=id
            t:Fact(("capture.pose.%02d"):format(i),id)
            t:Fact(("capture.epoch.%02d"):format(i),1797783868+i)
            local key=factPrefix or id
            t:Fact(key..".capture","success,1.00,120.00")
            if options.report then t:Fact(key..".settle",(stable and "stable" or "timeout")..","..math.floor(options.seconds*1000+.5)..",3,0,3") end
        end, Diagnostics=function() end, Finish=function() end },
    Runner={ Active=function() return false end, Now=function() return captureClock end, Stop=function() error("unexpected stop") end,
        Start=function(cases,opts)
            factBytes,captureClock,captureFacts=0,0,{}
            captured={}
            local t={Wait=function(_,s) captureClock=captureClock+s end, Fact=function(_,k,v)
                k=tostring(k):sub(1,60); v=tostring(v):sub(1,60)
                factBytes=factBytes+#k+#v+2; captureFacts[k]=v
            end,Check=function() end}
            for _,case in ipairs(cases) do case.run(t) end
            opts.onDone({}); return true
        end },
}
c.IsInInstance=function() return false end; c.IsMounted=function() return false end; c.IsResting=function() return false end
Load(c,ROOT.."reminders/Conditions.lua"); Load(c,ROOT.."reminders/Evaluate.lua")
before = MI_MADE
for _,page in ipairs({"SpellcraftReview","DesignExpansion","LivingForge","LivingInterface","LivingSimulation","PaintedInterface","AuraComparison","TimeflowReview","DesignStudio"}) do
    Load(c,base..page..".lua")
end
Same(MI_MADE, before, "studio addon lazy load")
local studio = c.TwichUI.TestLab.DesignStudio
c.C_AddOns = { DoesAddOnExist = function() return false end }
assert(not D.OpenStudio(), "entry absent without the development addon")
local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}; for k,v in pairs(value) do result[k] = Copy(v) end; return result
end
local function Equal(a,b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for k,v in pairs(a) do if not Equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
local profile = Copy(c.TwichUIDB)
Same(studio.Stats().frames,0)
c.C_AddOns.DoesAddOnExist = function(name) return name == "TwichUI_TestLab" end
local lab = c.TwichUI.TestLab; c.TwichUI.TestLab = nil
c.C_AddOns.LoadAddOn = function(name) Same(name, "TwichUI_TestLab"); c.TwichUI.TestLab = lab; return true end
local delivered, loads=nil,0
local dispatch=c.SlashCmdList.TWICHUILAB
c.C_AddOns.LoadAddOn=function(name)
    Same(name,"TwichUI_TestLab"); loads=loads+1; c.TwichUI.TestLab=lab
    c.SlashCmdList.TWICHUILAB=function(command) delivered=command end
    return true
end
assert(D.RunLabCommand("modern capture reminders candidate"))
Same(delivered,"modern capture reminders candidate"); Same(loads,1)
Same(studio.Stats().visible,false,"capture loader does not open Design Studio")
assert(D.RunLabCommand("modern capture auction candidate")); Same(loads,1,"loaded Lab reused")
c.SlashCmdList.TWICHUILAB=dispatch
assert(D.OpenStudio(), "explicit entry lazily loads the development companion"); Same(studio.Stats().visible,true)
local printOriginal = c.TwichUI.Print
local notice
c.TwichUI.Print = function(text) notice = text end
c.TwichUI.ActionBarLook = { Sample = function() error("the older core must not create Spellcraft samples") end }
assert(studio.Page("Spellcraft") and studio.Page("Motion"), "the mixed-build Spellcraft page can be opened and left")
Same(studio.CapturePoseCount("spellcraft"), 0, "the mixed build offers no Spellcraft captures")
Same(studio.Capture("spellcraft"), false, "capture rejects the mixed build")
Same(notice, lab.SpellcraftReview.Unavailable, "capture explains how to fix the mixed build")
c.TwichUI.ActionBarLook, c.TwichUI.Print = nil, printOriginal
for _, name in ipairs(studio.Pages()) do assert(studio.Page(name), name) end
local seen = studio.Stats(); Same(seen.pages,#studio.Pages()); assert(seen.pages==17 and seen.frames > 100)
local _,inputMatrix=studio.InputMatrix()
Same(#inputMatrix,3)
for i,row in ipairs(inputMatrix) do
    Same(row.fields[1].designFocus.state,"normal")
    Same(row.fields[2].designFocus.state,"invalid")
    Same(row.fields[3].designFocus.state,"disabled")
    Same(row.fields[1]:GetHeight(),i==3 and 22 or 32)
    Same(#row.fields[1].designFocus.pieces,3)
end

local fonts = studio.Context():FontAudit()
for _, role in ipairs({ "windowTitle", "sectionTitle", "navigation", "body", "table", "tableHeader" }) do
    assert(fonts[role] and fonts[role].assigned > 0, role); Same(fonts[role].failed,0,role)
end
local scratch = studio.Context(); scratch:Set("palette.warmIvory", "#FFFFFF"); scratch:Compare(true); scratch:Compare(false); scratch:Reset()
studio.Close(); Same(studio.Stats().active,0); Same(studio.Stats().listening,false)
for i=1,3 do studio.Show(); for _, name in ipairs(studio.Pages()) do studio.Page(name) end; studio.Close() end
Same(studio.Stats().frames,seen.frames); Same(studio.Stats().pages,seen.pages); Same(studio.Stats().listening,false)
assert(Equal(c.TwichUIDB, profile), "entire synthetic profile is unchanged")
studio.Show(); studio.Page("Motion"); labFrame:Show(); local original=studio.Frame(); local originalCtx=studio.Context()
originalCtx:Set("palette.warmIvory","#FFFFFF")
assert(studio.Capture()); Same(#captured,studio.CapturePoseCount()); Same(captured[1],"foundations"); Same(captured[#captured],"diagnostics")
Same(captureFacts["capture.mode"],"full")
Same(captureFacts["hourglass-elapsed-turn.animation.mode"],"elapsed native playback")
Same(captureFacts["hourglass-elapsed-turn.animation.elapsedMs"],"580")
Same(captureFacts["loading-reduced-motion.animation.mode"],"reduced motion")
local function PoseFact(id,field,group)
    for i,pose in ipairs(captured) do if pose==id then return captureFacts[("p%02d.s.%s.%s"):format(i,field,group or "all")] end end
end
Same(PoseFact("color-picker-open","collection"),"TwichUI")
Same(PoseFact("color-picker-expanded","expanded"),"true")
Same(PoseFact("color-picker-repositioned","remembered"),"true")
Same(PoseFact("color-save-favorite","collection"),"Favorites")
Same(PoseFact("color-recent-applied","collection"),"Recent")
Same(PoseFact("color-hex-alpha","current"),"#AC795A80")
Same(PoseFact("color-save-favorite","favorites"),"1")
Same(PoseFact("color-palette-select","current"),"#293B46FF")
Same(PoseFact("color-favorite-select","favoriteMatch"),"1")
Same(PoseFact("color-recent-applied","recentMatch"),"1")
Same(PoseFact("color-cancel-restored","committed"),"#AC795A80")
Same(PoseFact("editor-nested-rule","status"),"hidden")
Same(PoseFact("editor-rule-match","status"),"showing")
Same(PoseFact("media-font","chosen"),"headingSemibold")
Same(PoseFact("media-texture","chosen"),"Gameplay/status_fill_neutral")
Same(PoseFact("media-artwork","chosen"),"art:shield")
Same(#captured,99)
Same(PoseFact("slider-handle-hover","thumbState","1"),"1:hover")
Same(PoseFact("slider-handle-pressed","lowerState","1"),"2:pressed")
Same(PoseFact("range-upper-hover","upperState","1"),"2:hover")
Same(PoseFact("range-overlap-lower-pressed","lowerState","1"),"2:pressed")
Same(PoseFact("range-overlap-pressed","upperState","1"),"2:pressed")
Same(PoseFact("destructive-button-states","variant"),"destructive")
Same(PoseFact("interaction-context-submenu","submenuDepth"),"1")
Same(PoseFact("interaction-menu-tooltip","strata","1"),"2:TOOLTIP")
Same(PoseFact("media-artwork-tooltip","tooltipStrata"),"TOOLTIP")
Same(PoseFact("media-artwork-tooltip","tooltipAnchorVisible"),"true")
Same(PoseFact("media-artwork-tooltip","tooltipEntry"),"art:shield")
Same(PoseFact("data-scrolled","first"),"6")
Same(PoseFact("data-scrolled","badParents"),"0")
Same(PoseFact("media-artwork-tooltip","popupStrata"),"FULLSCREEN_DIALOG")
Same(PoseFact("color-hsv-red-full","rgbaBytes"),"255,0,0,255")
Same(PoseFact("color-hsv-blue-transparent","opacity"),"0")
Same(PoseFact("color-hsv-black","rgbaBytes"),"0,0,0,255")
Same(PoseFact("color-favorite-removed","favorites"),"0")
Same(PoseFact("editor-inspector","widthText","1"),"1:265 px")
Same(PoseFact("editor-inspector","previewWidth","1"),"1:265")
Same(PoseFact("editor-artwork-progress","artworkVisible","1"),"2:true")
Same(PoseFact("editor-progress-zero","percent","1"),"1:0")
Same(PoseFact("editor-progress-full","percent","1"),"1:100")
Same(PoseFact("editor-progress-unknown","percent","1"),"1:unknown")
Same(captureFacts["texture.Editor/play.assigned"],"12,16,24,32")
Same(captureFacts["texture.Editor/inherited.assigned"],"12,16,24,32")
assert(factBytes<60000, -- a growth tripwire; the report itself now allows 1,024,000 bytes
   "mock capture facts leave room for true client geometry and report header: "..factBytes)
Same(studio.Frame(),original); Same(studio.Context(),originalCtx); Same(originalCtx:Hex("bodyText"),"#FFFFFF"); Same(original:IsShown(),true); Same(original:GetAlpha(),1); Same(labFrame:IsShown(),true)
local count=MI_MADE; assert(studio.Capture()); Same(MI_MADE,count,"review gallery frame reuse")
assert(studio.Capture("focused")); Same(#captured,studio.CapturePoseCount("focused")); Same(#captured,16)
Same(captureFacts["capture.mode"],"focused"); Same(captureFacts["capture.expected"],"16")
Same(captured[1],"data-normal"); Same(captured[9],"data-scrolled-repeat"); Same(captured[10],"tooltip-repeat")
Same(captured[11],"data-refresh-reopened"); Same(captureFacts["p11.reopened"],"true")
Same(captured[#captured],"color-picker-repositioned")
Same(PoseFact("data-scrolled-repeat","first"),"6")
Same(PoseFact("data-refresh-reopened","total"),"14")
Same(PoseFact("data-empty","message"),"No results")
Same(PoseFact("data-loading","message"),"Searching auctions…")
Same(PoseFact("data-error","message"),"Unable to load")
Same(captureFacts["p09.settle.request.ms"],"750")
Same(captureFacts["p10.settle.request.ms"],"750")
Same(captureFacts["p11.settle.request.ms"],"750")
assert(captureFacts["p03.control.search"]:find("^true,1%.00"),"search control logical evidence recorded")
Same(captureFacts["data-loading.animation.elapsedMs"],"250")
Same(captureFacts["data-refresh-reopened.animation.elapsedMs"],"250")
Same(PoseFact("media-artwork-tooltip-edge","tooltipEntry"),"art:shield")
for i=1,#captured do assert(captureFacts[("p%02d.settle"):format(i)]:find("^stable"),"focused pose settles: "..captured[i]) end
Same(studio.Frame(),original); Same(studio.Context(),originalCtx); Same(original:IsShown(),true); Same(original:GetAlpha(),1); Same(labFrame:IsShown(),true)
local compare=lab.DesignComparison
for _,mode in ipairs({"table-asc","table-desc","bookmarks","modal"}) do
    local frame,component,prepare=compare.Open(mode)
    assert(frame~=original and frame:IsShown() and component:IsShown(),"isolated parity specimen "..mode)
    if prepare then prepare() end
    if mode=="modal" then assert(component.blocker:IsShown(),"shared modal specimen blocker") end
    if mode=="bookmarks" then Same(component:ReviewDetails().logical,16,"compact marker native logical size") end
end
compare.Close()
Same(studio.Frame(),original);Same(original:IsShown(),true);Same(originalCtx:Hex("bodyText"),"#FFFFFF")
assert(Equal(c.TwichUIDB, profile),"capture leaves synthetic profile unchanged")

do
    Load(c, ROOT .. "actionbars/Config.lua")
    c.TwichUI.Experience = { Reduced = function() return false end }
    Load(c, ROOT .. "experience/Presence.lua")
    local presence = c.TwichUI.Experience.Presence
    local utility = { mode = "living", full = 1, quiet = .35, rules = presence.UTILITY }
    Same(presence.Alpha(utility, { facts = { place = "other" } }), .675, "utility dims in other known instances")
    Same(presence.Alpha(utility, { facts = { place = "other", vehicle = true } }), 1, "vehicle mode keeps the utility wing visible")
    local samples = {}
    c.TwichUI.ActionBarLook = { DefaultSocketVariant = "spellcraft-r3", Sample = function(host, id)
        local sample = { cells = {}, host = host, updates = 0 }
        assert(not samples[id], "one sample per action group")
        samples[id] = sample
        function sample:Update(values, scene, options)
            assert(scene == "idle" and options.isolated and options.variant == "spellcraft-r3")
            self.values, self.updates = values, self.updates + 1
            for i = 1, values.buttons do self.cells[i] = self.cells[i] or Frame("Frame", nil, host) end
        end
        function sample:ClearPose() self.cleared = true end
        return sample
    end }
    Load(c, base .. "SpellcraftLayouts.lua")
    local layoutCtx = D.New()
    local host = C.Frame(layoutCtx, "Frame", c.UIParent)
    host:SetSize(816, 560)
    local layout = lab.SpellcraftLayouts.Build(layoutCtx, host)
    layout:Layout()
    layout:Show()
    Same(#samples.bar1.cells, 12)
    Same(samples.bar1.values.size, 28)
    Same(samples.bar3, nil, "compact contains only the two primary rows")
    local primary, secondary = samples.bar1.host.points, samples.bar2.host.points
    layout:ShowArrangement("expanded", "sanctuary")
    Same(samples.bar4.values.perLine, 6)
    Same(samples.bar5.values.perLine, 6)
    Same(samples.bar4.host:GetAlpha(), 1)
    Same(samples.bar5.host:GetAlpha(), .35)
    layout.children[#layout.children]:ReviewChoose(3)
    layoutCtx:Stop()
    Same(samples.bar4.host:GetAlpha(), .675)
    Same(samples.bar5.host:GetAlpha(), 1)
    layout:ShowArrangement("stacked", "combat")
    Same(samples.bar3.host:IsVisible(), true)
    assert(samples.bar4.cleared and not samples.bar4.host:IsVisible(), "unused wings release their pose")
    layout:ShowArrangement("hybrid", "combat")
    Same(samples.bar5.values.perLine, 1)
    Same(samples.bar1.host.points, primary)
    Same(samples.bar2.host.points, secondary)
    Same(samples.bar1.updates, 1, "layout and context switches reuse the core renderer")
    Same(samples.bar1.host:GetAlpha(), 1)
    host:SetWidth(710)
    layout:Layout()
    assert(samples.bar1.values.size < 28, "narrower previews fit the whole arrangement")
    assert(Equal(c.TwichUIDB, profile), "layout inspection leaves the player profile unchanged")
end

do
    local motion, played, poses, held = {}, {}, {}, {}
    c.TwichUI.Experience.Motion = motion
    c.TwichUI.Experience.Resolve = function() return { preset = "refined", illumination = 1, decorative = true } end
    c.TwichUI.Experience.Effects = { Stats = function() return { inUse = 0 } end }
    motion.Cancel = function() end
    c.TwichUI.SpellcraftConfig = { Intensity = function() return 1 end }
    local choices = {}
    for i = 1, 8 do choices[i] = { id = "school" .. i, name = "School " .. i, peak = .12 + .01 * i, duration = .5 + .02 * i } end
    c.TwichUI.Spellcraft = { Recipes = choices,
        Preview = function(cell, id, owner, intensity, opts)
            held[owner] = true
            played[#played + 1] = { id = id, size = cell:GetWidth(), time = opts.time, intensity = intensity }
            return true
        end,
        StopPreview = function(owner) held[owner] = nil end }
    c.TwichUI.ActionBarCharges = {
        Pose = function(cell, current, _, width, from, phase)
            poses[#poses + 1] = { icon = cell.fixture, current = current, width = width, from = from, phase = phase }
            return true
        end,
        Clear = function() end }
    c.TwichUI.ActionBarLook.Sample = function(parent)
        local cell = Frame("Frame", nil, parent)
        cell.Count = Frame("FontString", nil, cell)
        return { cells = { cell }, Update = function(self, values, _, opts)
            for i = 1, values.buttons do
                self.cells[i] = self.cells[i] or Frame("Frame", nil, parent)
                self.cells[i]:SetSize(values.size, values.size)
            end
            cell.fixture = opts.iconIndex
        end }
    end
    Load(c, base .. "SpellcraftEffectsReview.lua")
    local host = Frame("Frame", nil, c.UIParent)
    local gallery = lab.SpellcraftEffectsReview
    local fx = gallery.Imbuement(D.New(), host)
    fx:ShowGround("Bright"); fx:Show()
    Same(fx:HoldImbuement("peak"), 8)
    for i, event in ipairs(played) do Same(event.size, 40); Same(event.time, choices[i].peak) end
    fx:SetSizePose(70)
    Same(fx:HoldImbuement("decay"), 8)
    Same(played[9].size, 70)
    Same(played[9].time, choices[1].peak + .16)
    fx:Hide(); Same(next(held), nil, "hiding the gallery releases every held stage")
    local dense = gallery.Dense(D.New(), host)
    local previous = {}
    for _, choice in ipairs(choices) do previous[choice.id] = { peak = .1 } end
    lab.SpellcraftBefore = previous
    local phases, seen, denseSchools = {}, {}, {}
    for _, pose in ipairs(lab.SpellcraftReview.elementalPoses) do
        assert(not seen[pose.id], "each native capture has a unique name")
        seen[pose.id] = true
        if pose.effectSize then
            local row = pose.spellcraft == "Dense effects"
            local grid = row and dense or fx
            grid:ShowGround(pose.ground)
            grid:Show()
            grid:SetSizePose(pose.effectSize)
            local first = #played
            Same(grid:HoldImbuement(pose.effectPhase, pose.schoolOffset), row and 4 or 8)
            for j = first + 1, #played do
                local event = played[j]
                Same(event.size, pose.effectSize)
                local choice = choices[j - first + (pose.schoolOffset or 0)]
                if row then denseSchools[event.size .. event.id] = true end
                if pose.effectPhase == "before" then
                    Same(event.id, previous[choice.id])
                    Same(event.time, .1)
                else
                    Same(event.id, choice.id)
                    Same(event.time, choice.duration * pose.effectPhase / 100)
                    if pose.ground == "Dark" and pose.effectSize == 40 then phases[pose.effectPhase] = true end
                end
            end
            grid:Hide()
            Same(next(held), nil, "no held poses after closing")
        end
    end
    for _, percent in ipairs({ 0, 16, 32, 46, 60, 76, 91, 100 }) do assert(phases[percent]) end
    for _, size in ipairs({ 28, 32, 40 }) do
        for _, choice in ipairs(choices) do assert(denseSchools[size .. choice.id]) end
    end
    assert(seen["spellcraft-layouts-expanded"] and seen["spellcraft-layouts-hybrid-combat"])
    local charges = gallery.Embers(D.New(), host)
    charges:ShowGround("Busy"); charges:Show(); charges:StageEmbers("rekindle")
    for _, pose in ipairs(poses) do Same(pose.icon, 6, "charge comparisons keep one spell icon") end
    local peak = poses[#poses - 2]
    Same(peak.current, 2); Same(peak.from, 1); Same(peak.phase, .24)
    Same(peak.width, 28); Same(poses[#poses].width, 40)
    charges:Hide()
end

do
    Load(c, core .. "Illumination.lua")
    Load(c, core .. "Instruments.lua")
    for _, file in ipairs({ "Registry", "Snapshots", "Native", "Progress", "Adaptive", "Extras", "Interactions", "Config", "Layout", "Presets", "Renderer" }) do
        Load(c, ROOT .. "databars/" .. file .. ".lua")
    end
    Load(c, ROOT .. "experience/Presence.lua")
    Load(c, base .. "DatabarReview.lua")
    local databars = c.TwichUI.Databars
    local parent = Frame("Frame", nil, c.UIParent); parent:SetSize(1000, 400)
    -- Forever recomputes UVs at the source texture's logical size when
    -- automatic tiling is enabled, even after an explicit SetTexCoord.
    local surfaceHost = Frame("Frame", nil, parent)
    local rims = {}
    surfaceHost:SetSize(812, 22)
    surfaceHost.CreateTexture = function(self, _, _, _, sublevel)
        local texture = Frame("Texture", nil, self)
        if sublevel == 2 then rims[#rims + 1] = texture end
        function texture:SetGradient(_, lower, upper) self.lower, self.upper = lower, upper end
        function texture:SetHorizTile(on) self.autoX = on end
        function texture:SetVertTile(on) self.autoY = on end
        function texture:GetTexCoord()
            local right = self.autoX and surfaceHost:GetWidth() / 256 or self.coords[2]
            local bottom = self.autoY and surfaceHost:GetHeight() / 256 or self.coords[4]
            return 0, 0, 0, bottom, right, 0, right, bottom
        end
        return texture
    end
    local surface = C.InstrumentSurface(D.New(), surfaceHost)
    surface:Set("rail", C.InstrumentStyle)
    Same(surface:Details().repeatsX * 128, 812 * 1.5)
    Same(surface:Details().repeatsY * 128, 22 * 1.5)

    c.CreateColor = function(...) return { ... } end
    surfaceHost:SetHeight(36)
    surface:Set("connected", C.InstrumentStyle, 360, false, false, "decorative")
    local decorative = surface:Details()
    surface:Set("connected", C.InstrumentStyle, 360, true, false, "flush")
    local straight = surface:Details()
    Same(#straight.pieces, 5)
    Same(straight.pieces[1].name, "connected_wing")
    Same(straight.pieces[5].name, "connected_wing")
    Same(straight.cap, 0)
    assert(math.abs(straight.pieces[1].width - decorative.pieces[1].width - decorative.pieces[2].width) < .001)
    Same(straight.pieces[2].width, decorative.pieces[3].width)
    Same(straight.pieces[4].width, decorative.pieces[5].width)
    assert(math.abs(straight.pieces[5].width - decorative.pieces[6].width - decorative.pieces[7].width) < .001)
    assert(rims[1].upper[1] < .4 and rims[1].upper[1] < rims[1].lower[1], "reflected upper seam is muted")
    Same(rims[2].upper[1], rims[1].upper[1], "the shoulder and wing share a grade at their seam")
    surface:Set("connected", C.InstrumentStyle, 360, true, true, "borderless")
    local borderless = surface:Details()
    Same(#borderless.pieces, 1)
    Same(borderless.pieces[1].width, 812)
    assert(not borderless.pieces[1].trimShown and borderless.pieces[1].masked)
    surface:Set("connected", C.InstrumentStyle, 360, false, false, "decorative")
    Same(rims[1].upper[1], 1, "reused rim returns to the authored grade")
    assert(surface:Details().pieces[1].trimShown)
    c.CreateColor = nil

    local ctx, icon = D.New(), parent:CreateTexture()
    local function Glyph(source, size, tint, fallback)
        local key, variant = C.PaintInstrumentIcon(ctx, parent, icon, source, size or 12, tint, fallback)
        return C.InstrumentIconDetails(parent, icon, key, variant)
    end
    Same(Glyph("bags").key, "Gameplay/Databars/Refinement/Glyphs/bags_gold_32")
    Same(Glyph("fps", 24).key, "Gameplay/Databars/Refinement/Glyphs/fps_gold")
    Same(Glyph("location", 12, "warning").key, "Gameplay/Databars/Glyphs/location_neutral_32")
    Same(Glyph("coins").tint, "1.00,1.00,1.00")
    Same(Glyph(134414).path, 134414)
    c.GetFileIDFromPath = function(path)
        Same(path, [[Interface\Icons\INV_Misc_Rune_01]])
        return 134414
    end
    Same(Glyph("Interface/Icons/INV_Misc_Rune_01").path, 134414)
    Same(Glyph("Interface/AddOns/Other/art").reason, "unresolved")
    Same(Glyph("off", 12, nil, "coins").reason, "off")
    Same(Glyph(-1, 12, nil, "currency").key, "Gameplay/Databars/Refinement/Glyphs/currency_gold_32")
    c.GetFileIDFromPath = nil
    local brass, finish = C.PaintInstrumentIcon(ctx, parent, icon, "bags", 12, nil, nil, "brass")
    Same(brass, "Gameplay/Databars/Glyphs/bags_brass_32")
    Same(finish, "brass")
    local track, status = C.Progress(ctx, parent, 400, 16, {1,1,1}, 0, false,
        "Gameplay/Databars/Refinement/Frames/satin")
    status:SetSize(396,12)
    for _, amount in ipairs({0, .1, 68, 100, 0}) do
        status:SetValue(amount)
        local reading = track:ReviewDetails()
        assert(math.abs(reading.fillEndpoint - 396 * amount / 100) < .001)
        Same(track.fillFrame:IsShown(), amount > 0)
        if amount == .1 then
            assert(not track.fillSlices[2]:IsShown())
            assert(math.abs(track.fillSlices[1]:GetWidth() * 2 - reading.fillEndpoint) < .001)
        end
    end
    local registry = c.TwichUI.Icons
    c.TwichUI.Icons = { Get = function(key) return key == "myOverride" end,
        Apply = function(texture, key) texture:SetTexture(key) end }
    Same(Glyph("myOverride").variant, "registry")
    c.TwichUI.Icons = registry
    local review = c.TwichUI.TestLab.DatabarReview.Build(D.New(), parent)
    local checks = { Check = function(_, value, label)
        assert(value, label)
    end, Fact = function() end }
    for _, pose in ipairs(c.TwichUI.TestLab.DatabarReview.poses) do
        local fixture = review(pose.databar, pose.overlay)
        if pose.overlay then assert(fixture:ShowOverlay()) end
        fixture:CheckFixture(checks, pose.id)
    end
    local view = databars.CreateView(parent, D.New(), { review = true })
    view.frame:SetSize(960, 36)
    view:SetBar(databars.CombatLens().bars[1])
    view:SetSamples({ money = { status = "ready", data = { copper = 750 } } })
    view.frame:Show()
    local gold = assert(view:Find("instrument-8"))
    local dimensions = gold.frame:GetWidth()
    local rail = view:Surface(1)
    Same(rail.kind, "connected")
    Same(#rail.pieces, 7)
    Same(rail.cap * rail.ppu, 41)
    Same(rail.pieces[3].width * rail.ppu, 72)
    Same(rail.pieces[5].width * rail.ppu, 71)
    Same(rail.tint, "1.00,1.00,1.00")
    Same(rail.repeatsX * 128, 960 * rail.ppu)
    Same(gold:ReviewDetails().glyph.key, "Gameplay/Databars/Refinement/Glyphs/coins_gold_32")
    Same(gold:ReviewDetails().value, "0g 07s 50c")
    view:SetSamples({ money = { status = "ready", data = { copper = 1234567890 } } })
    Same(gold.frame:GetWidth(), dimensions, "larger money values retain the authored width")
    Same(gold:ReviewDetails().value, "123456g 78s")
    view.frame:SetWidth(655)
    view:SetSamples({ world_latency = { status = "restricted" }, fps = { status = "ready", data = { amount = 162 } },
        money = { status = "ready", data = { copper = 1234567890 } },
        dungeon = { name = "Ragefire Chasm", killed = 2, required = 8, time = "04:23" } })
    local fps = view:Find("instrument-4"):ReviewDetails()
    assert(fps.value:match("^162%s*fps$") and not fps.truncated)
    local latency = view:Find("instrument-3"):ReviewDetails()
    assert((latency.value == "Locked" or latency.value == "Restricted") and not latency.truncated)
    assert(gold:ReviewDetails().value:find("123") and not gold:ReviewDetails().truncated)
    assert(math.abs(view:Surface(1).repeatsX * 128 - 655 * rail.ppu) < .001)
    local center = view:Find("instrument-5"):ReviewDetails()
    assert(center.dungeon)
    Same(center.glyph.key, "Gameplay/Databars/Refinement/Glyphs/dungeon_gold_32")
    Same(center.trim, nil, "connected center uses only the shared rail")
    view:SetSamples({ zone = { status = "ready", data = { zone = "Durotar" } } })
    Same(view:Find("instrument-5"):ReviewDetails().value, "Durotar")
    Same(view:Find("instrument-5"):ReviewDetails().glyph.key, "Gameplay/Databars/Refinement/Glyphs/location_gold_32")
    local savedStudy = databars.Config.Normalize({ bars = { {
        railMaterial = "tempered", presentation = "rail", arrangement = "continuous", height = 24,
        instances = { { id = "adaptive", provider = "adaptive_centerpiece", adaptiveTransition = "tempered", width = 370 } },
    } } }).bars[1]
    local node = savedStudy.instances[1]
    local world = databars.Adaptive.Preview(node, "world")
    local city = databars.Adaptive.Preview(node, "city")
    view.frame:SetWidth(960)
    view:SetReviewBar(savedStudy, { [node.id] = world })
    local bronze = view:Surface(1)
    assert(bronze and bronze.kind == "connected" and bronze.material ~= "Tempered")
    Same(savedStudy.railMaterial, "tempered", "production applies Bronze without rewriting the saved study")
    Same(node.adaptiveTransition, "tempered")
    local adaptive = assert(view:Find(node.id))
    local effects = c.TwichUI.Experience.Effects
    local previousPlay = effects.Play
    local previousMotion = c.TwichUI.Experience.Motion
    Load(c, ROOT .. "experience/Motion.lua")
    effects.Play = function() error("production transition launched a decorative recipe") end
    assert(adaptive:ReviewAwakening(world, city, { at = .075 }))
    effects.Play = previousPlay
    Same(adaptive.sample, city, "actions see the new reading immediately")
    local fade = adaptive:ReviewDetails()
    assert(fade.readingFade and fade.outgoingAlpha > 0 and fade.incomingAlpha > 0 and fade.incomingAlpha < 1)
    adaptive:CancelAwakening()
    Same(adaptive:ReviewDetails().incomingAlpha, 1)
    assert(not adaptive:ReviewDetails().readingFade)
    assert(adaptive:ReviewAwakening(world, city, { policy = { reduced = true } }))
    assert(not adaptive:ReviewDetails().readingFade and adaptive.sample == city)
    c.TwichUI.Experience.Motion = previousMotion
    -- A boss fight renders with its health text, from a preview number and from the live (hidden) value.
    local fight = databars.Adaptive.Preview(node, "encounter")
    Same(fight.data.healthSample, 64)
    view:SetReviewBar(savedStudy, { [node.id] = fight })
    local saved = { c.UnitExists, c.UnitHealthPercent, c.CurveConstants }
    c.UnitExists, c.UnitHealthPercent = function(unit) return unit == "boss1" end, function() return 41 end
    c.CurveConstants = { ScaleTo100 = {} }
    fight.data.healthSample = nil
    view:SetReviewBar(savedStudy, { [node.id] = fight })
    c.UnitExists, c.UnitHealthPercent, c.CurveConstants = saved[1], saved[2], saved[3]
    -- The Undermine Real coin takes the icon's place, and the next reading gets an ordinary icon back.
    view:SetReviewBar(savedStudy, { [node.id] = databars.Adaptive.Preview(node, "real_found") })
    Same(view:Find(node.id):ReviewDetails().glyph.key, "undermine_real")
    view:SetReviewBar(savedStudy, { [node.id] = world })
    assert(view:Find(node.id):ReviewDetails().glyph.key ~= "undermine_real")
    local instrument = databars.Config.Normalize({bars={{arrangement="floating",height=36,presentation="instrument",
        instances={{provider="durability",id="instrument-12",width=154}}}}}).bars[1]
    view:SetBar(instrument)
    local condition = view:Find("instrument-12")
    for _, pair in ipairs({{82,"rest"},{28,"warning"},{8,"critical"},{82,"rest"}}) do
        view:SetSamples({durability={status="ready",data={lowest=pair[1],amount=pair[1],total=100}}})
        local detail = condition:ReviewDetails()
        Same(detail.trim,"Gameplay/Databars/Refinement/Frames/floating_left_rim")
        Same(detail.state,pair[2])
        Same(detail.marker,pair[1] < 30)
        Same(detail.cap,26)
        Same(detail.rightCap,26)
    end
    instrument.style.trimColor = {.4,.5,.6}
    view:SetBar(instrument)
    Same(condition:ReviewDetails().trim, "Gameplay/Databars/Refinement/Frames/floating_left_rim_neutral")
    instrument.style.trimColor = false
    view:SetBar(instrument)
    Same(condition:ReviewDetails().trim, "Gameplay/Databars/Refinement/Frames/floating_left_rim")
    view:Presence({ mode = "mouse", full = 1, rest = .4 }, {}, true)
    Same(view.frame:GetAlpha(), .4)
    view.frame:Hide()

    local subscriptions, removals = 0, 0
    databars.Subscribe = function()
        subscriptions = subscriptions + 1
        return function() removals = removals + 1 end
    end
    local trackerSubscribers = 0
    c.TwichUI.Adventure = { Broker = { ObserveTracker = function(callback)
        trackerSubscribers = trackerSubscribers + 1
        callback({ name="Dungeon", killed=1, required=3, time="2:54" })
        return function() trackerSubscribers = trackerSubscribers - 1 end
    end } }
    local live = databars.CreateView(parent, D.New())
    live.frame:SetSize(960, 36)
    live:SetBar(databars.CombatLens().bars[1])
    Same(subscriptions, 0)
    live.frame:Show()
    Same(subscriptions, 8, "seven instruments and one shared coordinate readout")
    live.frame:SetWidth(1200)
    Same(subscriptions, 8, "resizing retains the live subscriptions")
    Same(trackerSubscribers, 1)
    assert(live:Find("instrument-5"):ReviewDetails().dungeon)
    live.frame:Hide()
    Same(trackerSubscribers, 0)
    Same(removals, 8, "hiding releases the live subscriptions")
    c.TwichUI.Ownership = { Register = function() end }
    c.TwichUI.Profiles = { OnApply = function() end, Current = function() return "Test profile" end }
    local reviewTimer
    c.C_Timer = { NewTimer = function(delay, callback)
        if delay == 90 then
            reviewTimer = callback
            return { Cancel = function() reviewTimer = nil end }
        end
        return { Cancel = function() end }
    end }
    Load(c, ROOT .. "databars/HUD.lua")
    local auras = Frame("Frame", nil, c.UIParent)
    c.EllesmereUIPlayerAuraBars_Buffs = auras
    function auras:GetTop() return 700 end
    function auras:GetBottom() return 652 end
    function auras:GetLeft() return 1020 end
    function auras:GetRight() return 1160 end
    local bar = databars.CombatLens().bars[1]
    local span = databars.HUDSize(bar, 33)
    assert((1280 + span) / 2 < auras:GetLeft(), "live Gold clears the replacement buff row")
    assert(databars.HUDSize(bar, 100) > span, "only overlapping rows reserve space")
    bar.placement = "anchored"
    local independent, _, shift = databars.HUDBounds(bar, 33)
    assert(independent > span and shift < 0, "right-edge avoidance leaves the left edge available")
    bar.safeArea = "full"
    local full, _, center = databars.HUDBounds(bar, 33)
    Same(full, 1280); Same(center, 0)
    bar.safeArea, bar.dock = "automatic", "top"
    local placed = databars.ResolveHUDPlacement(bar, 1)
    Same(placed.width, 1280, "automatic avoidance retains the full docked canvas")
    Same(placed.left, 0, "the docked origin stays at the screen edge")
    assert(placed.safeRight > placed.safeLeft, "the production placement records the right-side obstruction")
    bar.dock = nil
    c.TwichUIDB.ui.unlockAnchors = { ["twichui.databar." .. bar.id] = { to = "screen:TOP", point = "TOP", rel = "TOP", y = 0 } }
    local unlock = databars.ResolveHUDPlacement(bar, 1)
    Same(unlock.dock, "top"); Same(unlock.docking, "unlock"); Same(unlock.offset, 0); assert(unlock.edge)
    c.TwichUIDB.ui.unlockAnchors["twichui.databar." .. bar.id].y = -4
    assert(databars.ResolveHUDPlacement(bar, 1).offset > 0, "an intentional Unlock offset is retained")
    c.TwichUIDB.ui.unlockAnchors = nil
    bar.placement, bar.safeArea = nil, nil
    auras:Hide()
    assert(databars.HUDSize(bar, 33) > span, "hidden replacement releases the inset")
    local neighbor = Frame("Frame", nil, c.UIParent)
    c.EllesmereUIDataBarsBar1 = neighbor
    neighbor.GetTop = function() return 720 end
    neighbor.GetBottom = function() return 699 end
    Same(databars.DockInset("top"), 29, "review reserves a visible third-party top bar")
    Same(databars.DockInset("bottom"), 0, "the opposite edge stays clear")
    neighbor.GetTop = function() return 20 end
    neighbor.GetBottom = function() return 0 end
    Same(databars.DockInset("bottom"), 28, "review also reserves an occupied bottom edge")
    neighbor:Hide()
    Same(databars.DockInset("bottom"), 0, "a hidden bar leaves no inset")

    local function AssertRecovery()
        local before = databars.ReviewHUDState()
        local release = assert(databars.BeginHUDReview())
        assert(not databars.BeginHUDReview(), "only the current capture can mute the HUD")
        return before, release
    end
    local saved, release = AssertRecovery()
    release(); release()
    Same(reviewTimer, nil, "idempotent release removes the watchdog")
    local watched = AssertRecovery()
    assert(reviewTimer)
    reviewTimer()
    Same(reviewTimer, nil)
    Same(databars.ReviewHUDState().layout, watched.layout)
    Same(databars.ReviewHUDState().positions, saved.positions)
    local lab = c.TwichUI.TestLab
    local reviewPanels = lab.DatabarReview
    local galleryCapture = lab.Live.Capture
    local queued, capturedPanels, finished = {}, {}, false
    local values = {
        money = { copper = 2483612 }, durability = { lowest = 28, amount = 110, total = 200,
            slots = { { slot = 1, percent = 82 }, { slot = 5, percent = 28 } } },
        fps = { amount = 162 }, world_latency = { home = 38, world = 46 },
        local_clock = { hour = 8, minute = 55 }, server_clock = { hour = 9, minute = 55 },
        bags = { amount = 64, total = 80, free = 16 }, xp = { level = 24, amount = 68, total = 100, rested = 12 },
        watched_reputation = { name = "Durotar Supply and Logistics", rank = "Honored", amount = 900, total = 12000 },
        zone = { zone = "Durotar" }, item_quantity = { name = "Hearthstone", amount = 1 },
        hearthstone = { name = "Hearthstone", remaining = 0 }, friends = { amount = 0 }, mail = { pending = false },
    }
    databars.Subscribe = function(instance, deliver)
        local value = values[instance.provider]
        if value then queued[deliver] = { status = "ready", data = value } end
        return function() queued[deliver] = nil end
    end
    databars.Peek = function() end
    c.ToggleCharacter = function() end
    c.ToggleAllBags = function() end
    c.ToggleWorldMap = function() end
    c.ToggleFriendsFrame = function() end
    lab.Live.Capture = function(_, i, name, _, visible, _, beforeCapture, _, options)
        assert(visible(), "the HUD is visible before its first sample")
        if not name:find("quick-access", 1, true) and not name:find("launcher-popover", 1, true) then
            local ready, reason = options.ready()
            Same(ready, false, "the first sample is asynchronous")
            Same(reason, "waiting for live instrument reading")
        end
        for deliver, sample in pairs(queued) do queued[deliver] = nil; deliver(sample) end
        assert(options.ready(), "the real renderer opens the panel once the live sample arrives: " .. name)
        assert(options.ready(), "the panel stays open across readiness samples: " .. name)
        if name:find("reputation-tooltip", 1, true) then assert(beforeCapture()) end
        capturedPanels[i] = name
        return true
    end
    lab.Live.Finish = function() finished = true end
    registered = {}
    Load(c, core .. "StatusBars.lua")
    Load(c, base .. "StatusBarGallery.lua")
    Load(c, base .. "DesignStudio.lua")
    local gameplayCapture = lab.Live.Capture
    lab.Live.Capture = galleryCapture
    assert(lab.DesignStudio.Capture("databars", "materials"))
    assert(finished, "materials capture reaches report finalization")
    Same(captureFacts["capture.expected"], "4")
    Same(table.concat(captured, ","), "materials-identical-65,materials-empty,materials-full,materials-reduced-ink")
    lab.Live.Capture = gameplayCapture
    finished = false
    assert(lab.DesignStudio.Capture("databars", "interactions"))
    assert(finished, "interaction-only capture reaches report finalization")
    Same(captureFacts["capture.expected"], "7")
    Same(captureFacts["pose.setup.max.ms"], nil, "interaction-only capture has no gallery setup timing")
    Same(#capturedPanels, reviewPanels.GameplayCount("interactions"))
    Same(#capturedPanels, 7)
    Same(capturedPanels[1], "combat-lens-native-top-gold-tooltip")
    Same(capturedPanels[7], "combat-lens-native-floating-quick-access")
    Same(next(queued), nil, "capture teardown releases any pending samples")
    finished, capturedPanels = false, {}
    assert(lab.DesignStudio.Capture("databars", "providers"))
    assert(finished, "provider capture reaches report finalization")
    Same(captureFacts["capture.expected"], "9")
    Same(#capturedPanels, reviewPanels.GameplayCount("providers"))
    Same(capturedPanels[1], "combat-lens-native-bottom-bags-popover")
    Same(capturedPanels[9], "combat-lens-native-floating-launcher-popover")
    Same(captureFacts["db.reputation-tooltip.panel.clips"], "0", "report identifies the panel checked for clipping")
    Same(next(queued), nil, "provider capture teardown releases pending samples")

    finished, capturedPanels = false, {}
    lab.Live.Capture = function(_, i, name, _, visible, _, check)
        assert(visible(), "the scratch arrangement is visible")
        assert(check())
        capturedPanels[i] = name
        return true
    end
    assert(lab.DesignStudio.Capture("databars", "layouts"))
    assert(finished)
    Same(captureFacts["capture.expected"], "7")
    Same(captureFacts["capture.hud.configuration-preserved"], "true")
    Same(captureFacts["capture.hud.visibility-restored"], "true")
    Same(capturedPanels[1], "rail-edge-to-edge")
    Same(capturedPanels[5], "floating-and-vertical")
    Same(capturedPanels[6], "flush-top-dock")
    Same(capturedPanels[7], "flush-bottom-dock")

    local cleanup
    lab.Live.Capture = function() error("interrupted capture") end
    local ok = pcall(reviewPanels.Gameplay, {}, 1, function(fn) cleanup = fn end, "layouts")
    assert(not ok and cleanup and reviewTimer)
    cleanup()
    Same(reviewTimer, nil, "capture error cleanup releases the HUD")

    local ownerLayout = databars.CombatLens()
    local ownerBar = ownerLayout.bars[1]
    ownerBar.dock, ownerBar.dockOffset = "top", 0
    local alpha, ownerView = 1, {}
    databars.GetLayout = function() return ownerLayout end
    databars.HUDView = function(id) if id == ownerBar.id and alpha > 0 then return ownerView end end
    databars.ReviewHUDState = function() return { layout = ownerLayout, profile = "Test profile", alpha = alpha } end
    databars.BeginHUDReview = function()
        alpha = 0
        return function() alpha = 1 end
    end
    lab.Live.Capture = function(_, i, name, _, visible, _, check)
        assert(visible(), "edge pose is visible")
        if check then assert(check()) end
        capturedPanels[i] = name
        -- Native Live.Capture returns nil after an acknowledged screenshot.
    end
    finished, capturedPanels = false, {}
    assert(lab.DesignStudio.Capture("databars", "edge"))
    assert(finished)
    Same(captureFacts["capture.expected"], "4")
    Same(table.concat(capturedPanels, ","), "owner-edge-top,edge-background,designer-dock-top,designer-dock-bottom")
    Same(alpha, 1, "the edge sweep restores the owner's HUD")

    local anchor = { key = "instrument-2", percent = 0, offset = 0, requested = 0, resolved = 0, actual = 0 }
    ownerView.AnchorMeasurements = function() return { anchor } end
    ownerBar.placement = "anchored"
    local settingsOpen
    c.TwichUI.SettingsCenter = {
        IsShown = function() return settingsOpen end, Close = function() settingsOpen = nil end,
        ReviewState = function() return true end, Selected = function() return "databarDesigner" end,
        Workspace = function() return { DatabarPlacementMeasurements = ownerView.AnchorMeasurements } end,
    }
    c.TwichUI.OpenSettings = function() settingsOpen = true; return true end
    finished, capturedPanels = false, {}
    assert(lab.DesignStudio.Capture("databars", "parity"))
    assert(finished and not settingsOpen)
    Same(table.concat(capturedPanels, ","), "owner-live-applied-data-bar,owner-designer-with-live-data-bar")

    ownerBar.instances[1].provider = "adaptive_centerpiece"
    local observed = { sample = { status = "ready", data = { context = "world", text = "Durotar" } } }
    ownerView.Find = function() return observed end
    finished, capturedPanels = false, {}
    assert(lab.DesignStudio.Capture("databars", "adaptive"))
    assert(finished and not settingsOpen)
    Same(#capturedPanels, 8)
    Same(capturedPanels[1], "adaptive-observed-live-hud")
    Same(capturedPanels[8], "adaptive-simulated-fallback")
end

do
    local message
    local hud = { enabled = true, profile = "profile", layout = "layout", positions = "positions" }
    local checksums = { profile = 1, layout = 2521368613, positions = 4293984240 }
    local libs = {
        LibSerialize = { SerializeEx = function(_, opts, value) assert(opts.stable); return value end },
        LibDeflate = { Adler32 = function(_, bytes) return checksums[bytes] end },
    }
    local client = setmetatable({
        LibStub = function(name) return libs[name] end,
        TwichUI = {
            TestLab = {}, Print = function(text) message = text end,
            Databars = { ReviewHUDState = function() return hud end, VisibleHUD = function() return true end },
        },
    }, { __index = _G })
    Load(client, base .. "DatabarReview.lua")
    local format = string.format
    string.format = function(pattern, ...)
        if pattern == "%d:%d" then assert(select(2, ...) <= 2147483647, "Forever signed integer overflow") end
        return format(pattern, ...)
    end
    local review = client.TwichUI.TestLab.DatabarReview
    local marked, err = pcall(review.Persistence, "mark")
    string.format = format
    assert(marked, err)
    Same(client.TwichUITestLabDatabarPersistence.layout, "6:2521368613")
    Same(client.TwichUITestLabDatabarPersistence.positions, "9:4293984240")
    review.Persistence("check")
    assert(message:find("Reload the UI", 1, true))
    Load(client, base .. "DatabarReview.lua")
    client.TwichUI.TestLab.DatabarReview.Persistence("check")
    assert(message:find("persistence passed", 1, true))
end
print("PASSED: Design Studio theme, assets, layouts, control states, expansion pages and reuse")

-- The core slash forwarder must exist before the load-on-demand Lab is opened.
local bootstrap=MakeClient("Bootstrap",{"!!!TwichUI"})
bootstrap.C_AddOns.DoesAddOnExist=function(name) return name=="TwichUI_TestLab" end
Load(bootstrap,ROOT.."Core.lua")
local forwarded
bootstrap.TwichUI.DesignTheme={RunLabCommand=function(command) forwarded=command end}
Same(bootstrap.SLASH_TWICHUILAB1,"/tuilab")
bootstrap.SlashCmdList.TWICHUILAB("modern capture reminders candidate")
Same(forwarded,"modern capture reminders candidate")
bootstrap.TwichUI.RunCommand("dev capture reminders candidate")
Same(forwarded,"modern capture reminders candidate")
