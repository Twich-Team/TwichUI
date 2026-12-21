-- Synthetic color-picker transaction checks. Native gradient, focus and pointer behavior require client review.
dofile(TESTS .. "mi_mock.lua")
local core = ROOT .. "design/"
local function Load(c, file)
    local chunk = assert(loadfile(file)); setfenv(chunk, c); chunk("!!!TwichUI", {})
end
local function Same(a, b, label) assert(a == b, (label or "value") .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
local c = MIClient("Design", { files = {}, db = { modules = {}, ui = { sentinel = "preserve" } } })
c.UISpecialFrames = {}
local function Frame(kind, name, parent)
    local f = MIFake(kind, parent)
    f.IsEventRegistered = function(self, event) return self.events[event] == true end
    f.UnregisterAllEvents = function(self) self.events = {} end
    f.SetMinMaxValues = function(self, lo, hi) self.min, self.max = lo, hi end
    f.SetValue = function(self, v)
        if self.min then v = math.max(self.min, math.min(self.max, v)) end
        if self.value ~= v then self.value = v; self:Fire("OnValueChanged", v) end
    end
    f.GetValue = function(self) return self.value end
    f.SetThumbTexture = function(self, texture) self.thumb = texture end
    f.GetThumbTexture = function(self) return self.thumb end
    f.GetTexture = function(self) return self.texture end
    f.SetTexCoord = function(self, ...) self.coords = { ... } end
    f.SetColorTexture = function(self, ...) self.rgba = { ... } end
    f.SetFont = function(self, path, size) self.fontPath, self.fontSize = path, size end -- native may return nil
    f.GetFont = function(self) return self.fontPath or "Fonts\\FRIZQT__.TTF", self.fontSize or 12, "" end
    f.SetText = function(self, t) self.text = tostring(t or ""); self:Fire("OnTextChanged", false) end
    f.Disable = function(self) self:SetEnabled(false) end
    f.Enable = function(self) self:SetEnabled(true) end
    f.CreateTexture = function(self) return Frame("Texture", nil, self) end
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
Load(c, core .. "Tokens.lua"); Load(c, core .. "Theme.lua"); Load(c, core .. "Components.lua")
Load(c, core .. "Interaction.lua")
Load(c, core .. "ColorPicker.lua")
Same(MI_MADE, before, "candidate creates no frames at load")
local D, C = c.TwichUI.DesignTheme, c.TwichUI.DesignComponents
local ctx = D.New()
-- Record the real shared tooltip attachments, then exercise their hover handlers
-- and inspect the actual populated text regions rather than a parallel label API.
local tooltipRecords, makeTooltip = {}, C.Tooltip
C.Tooltip = function(context, anchor, config)
    local tip = makeTooltip(context, anchor, config)
    tooltipRecords[#tooltipRecords+1] = { anchor = anchor, config = config, tip = tip }
    return tip
end
local function CheckTooltip(title, text)
    for _, record in ipairs(tooltipRecords) do
        local name = record.config.title
        if type(name) == "function" then name = name(record.anchor) end
        if name == title and record.anchor:IsVisible() then
            record.anchor:Fire("OnEnter")
            assert(record.tip:IsShown(), "shared tooltip opens: " .. title)
            local lines = {}
            for _, region in ipairs(record.tip.children) do
                if region.kind == "FontString" and region:IsShown() then lines[region:GetText()] = true end
            end
            assert(lines[title] and lines[text], "tooltip has its exact title and value: " .. title)
            record.anchor:Fire("OnLeave"); assert(not record.tip:IsShown())
            return record.anchor
        end
    end
    error("missing visible tooltip: " .. title)
end
local function Texel(key, x, y)
    local path = D.Asset(key):gsub("^.*media\\", ROOT .. "media/"):gsub("\\", "/")
    local file = assert(io.open(path, "rb"), path)
    local data = file:read("*a"); file:close()
    local width = data:byte(13) + 256 * data:byte(14)
    local height = data:byte(15) + 256 * data:byte(16)
    assert(data:byte(3) == 2 and data:byte(17) == 32 and data:byte(18) == 0x28)
    assert(x < width and y < height)
    local blue, green, red, alpha = data:byte(19 + 4 * (y * width + x), 22 + 4 * (y * width + x))
    return ("%d,%d,%d,%d"):format(red, green, blue, alpha)
end
Same(Texel("Controls/color_white_ramp", 0, 0), "255,255,255,255", "SV left is opaque white")
Same(Texel("Controls/color_white_ramp", 255, 0), "255,255,255,0", "SV right reveals hue")
Same(Texel("Controls/color_black_ramp", 0, 0), "0,0,0,0", "SV top is clear")
Same(Texel("Controls/color_black_ramp", 0, 255), "0,0,0,255", "SV bottom black")
Same(Texel("Controls/color_hue", 0, 0), "255,0,0,255"); Same(Texel("Controls/color_hue", 0, 85), "0,255,0,255")
Same(Texel("Controls/color_hue", 0, 170), "0,0,255,255"); Same(Texel("Controls/color_hue", 0, 255), "255,0,0,255")
Same(Texel("Controls/color_checker", 0, 0), Texel("Controls/color_checker", 8, 8))
Same(Texel("Controls/color_checker", 0, 8), Texel("Controls/color_checker", 8, 0))
assert(Texel("Controls/color_checker", 0, 0) ~= Texel("Controls/color_checker", 8, 0))
local previews, commits = {}, {}
local function RGBA(r,g,b,a) return {r,g,b,a} end
local previewAnchor = c.CreateFrame("Frame", nil, c.UIParent)
previewAnchor.GetLeft=function() return 100 end; previewAnchor.GetRight=function() return 250 end
previewAnchor.GetTop=function() return 500 end; previewAnchor.GetBottom=function() return 350 end
local trigger = C.ColorPicker(ctx, c.UIParent, 180, {
    value = {1, .4, .2, 1}, default = {.2, .6, .4, .2}, previewAnchor=previewAnchor,
    preview = function(...) previews[#previews+1] = RGBA(...) end,
    commit = function(...) commits[#commits+1] = RGBA(...) end,
})
Same(trigger:Picker(), nil, "popup is lazy")
local picker = trigger:Open()
Same(picker:ReviewDetails().current, "#FF6633FF")
local initial=picker:ReviewDetails(); Same(initial.collection,"TwichUI"); Same(initial.expanded,false); Same(initial.popupWidth,380)
assert(initial.popupHeight>=380 and initial.popupHeight<=440)
local reposition = CheckTooltip("Reset position", "Place the picker beside the active control or preview.")
Same(reposition:GetWidth(),27,"compact shared reset-position icon")
Same(reposition.text:GetText(),"","no truncated reset label")
local hasResetArt
for _, region in ipairs(reposition.children) do if region:GetTexture() == [[Interface\Buttons\UI-RefreshButton]] then hasResetArt=true end end
assert(hasResetArt,"uses existing native reset icon artwork")
CheckTooltip("Moonlit slate", "#293B46"); CheckTooltip("Aged brass", ctx:Hex("agedBrass"))
Same(initial.savePinned,true, "Save action is outside the scrolling body")
Same(initial.placement,"right"); Same(initial.remembered,false)
assert(picker:IsEventRegistered("DISPLAY_SIZE_CHANGED")); assert(not picker:IsEventRegistered("GLOBAL_MOUSE_DOWN"))
assert(picker:SetCollection("Favorites")); Same(picker:ReviewDetails().collection,"Favorites"); Same(picker:ReviewDetails().current,"#FF6633FF")
assert(picker:SetCollection("Recent")); Same(picker:ReviewDetails().collection,"Recent")
assert(picker:SetExpanded(true)); assert(picker:ReviewDetails().popupHeight>initial.popupHeight); assert(picker:ReviewDetails().popupHeight<=448)
assert(picker:SetExpanded(false)); Same(picker:ReviewDetails().popupHeight,initial.popupHeight)
local peerAnchor = C.Button(ctx,c.UIParent,"Another control",150,"secondary",nil)
local peer = C.Floating(ctx,c.UIParent); peer:SetSize(150,100); peer:Hide(); ctx.popups[#ctx.popups+1] = peer
C.OpenFloating(ctx,peer,peerAnchor,"popup"); assert(peer:IsShown()); assert(picker:ReviewDetails().open,"peer popup does not cancel utility")
peer:Hide()
local titleBar
for _, child in ipairs(picker.children) do if child:GetScript("OnDragStart") then titleBar=child; break end end
assert(titleBar,"title bar has actual native drag callbacks")
picker.StartMoving=function(self) self.moving=true end; picker.StopMovingOrSizing=function(self) self.moving=false end
titleBar:Fire("OnDragStart"); assert(picker.moving)
picker.GetLeft=function() return 2000 end; picker.GetBottom=function() return -50 end
titleBar:Fire("OnDragStop"); assert(not picker.moving)
Same(picker:ReviewDetails().positionLeft,1280-380-8); Same(picker:ReviewDetails().positionBottom,8)
picker.GetLeft=nil; picker.GetBottom=nil
picker:Cancel(); assert(not picker:IsEventRegistered("DISPLAY_SIZE_CHANGED")); assert(trigger:Open()==picker)
Same(picker:ReviewDetails().placement,"remembered"); Same(picker:ReviewDetails().positionLeft,1280-380-8)
reposition:Fire("OnClick"); Same(picker:ReviewDetails().remembered,false); Same(picker:ReviewDetails().placement,"right")

-- Model the two real target aspect ratios as logical viewport dimensions, then
-- simulate the event-driven re-clamp while the picker is open. Rendering and
-- physical pointer responsiveness are still native-client checks.
local function Viewport(physicalWidth, physicalHeight, logicalWidth, logicalHeight, scale)
    c.GetPhysicalScreenSize = function() return physicalWidth, physicalHeight end
    c.UIParent:SetSize(logicalWidth, logicalHeight)
    c.UIParent.GetEffectiveScale = function() return scale end
    picker.GetEffectiveScale = function() return scale end
    previewAnchor.GetEffectiveScale = function() return scale end
end
local function CheckUpperCorner(logicalWidth, logicalHeight)
    local detail = picker:ReviewDetails()
    Same(detail.popupWidth,380); Same(detail.popupHeight,initial.popupHeight)
    Same(detail.positionLeft,logicalWidth-detail.popupWidth-8); Same(detail.positionBottom,logicalHeight-detail.popupHeight-8)
    assert(detail.savePinned and detail.open and detail.remembered)
end
Viewport(3440,1440,3440/1.2,1200,.64)
picker:Fire("OnEvent","DISPLAY_SIZE_CHANGED"); picker:SetPosition(100000,100000); CheckUpperCorner(3440/1.2,1200)
Viewport(1920,1080,1600,900,.64)
picker:Fire("OnEvent","DISPLAY_SIZE_CHANGED"); CheckUpperCorner(1600,900)
Viewport(1920,1080,1280,720,.8)
picker:Fire("OnEvent","UI_SCALE_CHANGED"); CheckUpperCorner(1280,720)
picker:Cancel(); assert(trigger:Open()==picker); CheckUpperCorner(1280,720)
reposition:Fire("OnClick"); Same(picker:ReviewDetails().remembered,false); Same(picker:ReviewDetails().placement,"right")
c.UIParent.GetEffectiveScale=nil; picker.GetEffectiveScale=nil; previewAnchor.GetEffectiveScale=nil

assert(picker:SelectPalette("moonlitSlate")); Same(picker:ReviewDetails().current,"#293B46FF", "authoritative active palette token")
for n = 0, 255 do
    local hexValue = ("#%02X%02X%02X%02X"):format(n, 255 - n, (n * 17) % 256, n)
    assert(picker:SetHex(hexValue)); Same(picker:ReviewDetails().current, hexValue, "full 8-bit RGBA roundtrip")
end
assert(picker:SetOpacity(0)); Same(picker:ReviewDetails().opacity, 0)
assert(picker:SetOpacity(.5)); Same(picker:ReviewDetails().opacity,128/255)
assert(picker:SetOpacity(1)); Same(picker:ReviewDetails().opacity,1)
assert(picker:SetHSV(.66,0,1)); local detail = picker:ReviewDetails(); Same(detail.current,"#FFFFFFFF"); Same(detail.markerX,0); Same(detail.markerY,detail.svHeight)
assert(picker:SetHSV(.5,1,1)); detail=picker:ReviewDetails(); Same(detail.current,"#00FFFFFF"); Same(detail.markerX,detail.svWidth); Same(detail.markerY,detail.svHeight)
assert(picker:SetHSV(.5,1,0)); detail=picker:ReviewDetails(); Same(detail.current,"#000000FF"); Same(detail.markerY,0)
assert(picker:SetHex("#293B4680")); Same(picker:ReviewDetails().opacity, 128/255)
Same(trigger:ReviewDetails().committed, "#FF6633FF", "preview must not commit")
assert(not picker:SetHex("#293B")); Same(picker:ReviewDetails().current, "#293B4680")
assert(picker:SaveFavorite("Custom slate")); assert(picker:SaveFavorite("Renamed"))
Same(picker:ReviewDetails().collection,"Favorites")
CheckTooltip("Renamed","#293B4680")
Same(picker:ReviewDetails().favorites, 1); Same(#commits,0); Same(picker:ReviewDetails().recent,0)
Same(ctx.colorLibrary.favorites[1].name,"Renamed")
ctx:Set("palette.moonlitSlate", "#305060")
assert(picker:SelectPalette("moonlitSlate")); Same(picker:ReviewDetails().current,"#30506080")
CheckTooltip("Moonlit slate","#305060")
Same(picker:ReviewDetails().collection,"TwichUI")
assert(picker:SelectFavorite(1)); Same(picker:ReviewDetails().current,"#293B4680")
Same(picker:ReviewDetails().collection,"Favorites")
assert(picker:SetHex("#112233")); Same(picker:ReviewDetails().current,"#11223380", "RGB input preserves alpha")
assert(picker:AcceptColor()); Same(#commits,1); assert(not picker:AcceptColor()); Same(#commits,1)
Same(trigger:ReviewDetails().committed,"#11223380"); Same(trigger:ReviewDetails().recent,1)
assert(trigger:Open() == picker); assert(picker:SelectRecent(1)); assert(picker:SetHSV(.5,1,1)); Same(picker:ReviewDetails().current,"#00FFFF80")
Same(picker:ReviewDetails().collection,"Recent")
CheckTooltip("Recent color","#11223380")
assert(picker:SetOpacity(1)); Same(picker:ReviewDetails().current,"#00FFFFFF")
assert(picker:Cancel()); Same(#commits,1); Same(previews[#previews][4],128/255); Same(previews[#previews][1],17/255)
Same(trigger:ReviewDetails().recent,1); Same(trigger:ReviewDetails().favorites,1)
assert(trigger:Open()); assert(picker:Reset()); Same(picker:ReviewDetails().current,"#33996633")
ctx:ClosePopovers(); Same(picker:ReviewDetails().open,false); Same(#commits,1)
-- a host that keeps the library hears every change to it (settings persists favorites and recents this way)
local heard = 0; ctx.colorLibraryChanged = function(lib) heard = heard + 1; assert(lib.favorites and lib.recent) end
assert(trigger:Open()); assert(picker:RemoveFavorite(1)); Same(picker:ReviewDetails().favorites,0); Same(heard,1)
assert(picker:SaveFavorite("Heard")); Same(heard,2); assert(picker:AcceptColor()); Same(heard,3)
ctx.colorLibraryChanged = nil
assert(trigger:Open()); assert(picker:RemoveFavorite(1)); Same(picker:ReviewDetails().favorites,0)
trigger:Hide(); Same(picker:ReviewDetails().open,false)
trigger:Show(); trigger:ResetReview(); Same(trigger:ReviewDetails().committed,"#FF6633FF"); Same(trigger:ReviewDetails().recent,0)
local opaque = C.ColorPicker(ctx, c.UIParent, 180, { value={.2,.2,.3,.5}, alpha=false })
assert(opaque:Open() == picker); assert(picker:SetHex("#948F9000")); Same(picker:ReviewDetails().current,"#948F9080")
assert(not picker:SetOpacity(0)); picker:Cancel()
local exact = C.ColorPicker(ctx, c.UIParent, 180, { value={.1234,.2345,.3456,.4567}, default={.7,.8,.9}, preview=function(...) previews[#previews+1]=RGBA(...) end })
assert(exact:Open()); assert(picker:SetHex("#123456")); Same(picker:ReviewDetails().opacity,.4567)
assert(picker:Reset()); Same(picker:ReviewDetails().opacity,.4567); picker:Cancel(); Same(previews[#previews][1],.1234); Same(previews[#previews][4],.4567)
assert(exact:Open()); assert(picker:SetHex("#AC795A80")); assert(picker:SaveFavorite("Warm copper")); assert(picker:AcceptColor())
assert(exact:Open()); assert(picker:SelectRecent(1)); CheckTooltip("Warm copper","#AC795A80")
assert(picker:RemoveFavorite(1)); assert(picker:Cancel())
assert(exact:Open())
for i=1,9 do assert(picker:SetRGBA(i/10,.1,.2,.5)); assert(picker:SaveFavorite("Color "..i)) end
Same(picker:ReviewDetails().favorites,9)
local wideColumns = picker:ReviewDetails().favoriteColumns; picker:Cancel()
c.UIParent:SetSize(330,600); assert(exact:Open()); detail = picker:ReviewDetails()
assert(detail.popupWidth <= 314 and detail.favoriteColumns < wideColumns and detail.recentColumns < 5)
assert(picker:SelectFavorite(9)); Same(picker:ReviewDetails().current,"#E61A3380")
assert(picker:RemoveFavorite(9)); Same(picker:ReviewDetails().favorites,8)
picker:Cancel()
assert(c.TwichUIDB.ui.sentinel == "preserve")
print("PASSED design color picker transactions")
