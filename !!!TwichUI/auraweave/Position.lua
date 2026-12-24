-- Independent root + a separate, simulated mover. Only provider configuration
-- geometry is read, out of combat. No native aura frame geometry is ever queried.
-- One instance for the target bars and one for the player bars.
local R = TwichUI
local C = R.AuraweaveConfig

local function Make(spec)
local function Get(name) return C.Get(spec.key(name)) end
local P = {}
R[spec.field] = P
local selected, resolved = "manual", nil
local holder, heldWidth, heldHeight, pending
local mover, editing, staged, suspended, hooked
local queued = false
local samples = {}
local placed
local editGeneration

local function Combat() return InCombatLockdown and InCombatLockdown() end
local function ProfileGeneration()
    return R.Profiles and R.Profiles.Generation and R.Profiles.Generation() or 0
end
local function Plain(v) return not (issecretvalue and issecretvalue(v)) end
local function Number(v) return Plain(v) and type(v) == "number" and v == v and v > -math.huge and v < math.huge end
local function Frame(f)
    return Plain(f) and type(f) == "table" and type(f.GetWidth) == "function"
        and type(f.GetEffectiveScale) == "function" and not (f.IsForbidden and f:IsForbidden())
end
local function Manual(reason)
    return { frame = UIParent, label = "manual", width = Get("width"), manual = true, fallback = reason }
end
local function Provider(frame, label)
    if not Frame(frame) then return end
    local w, scale, rootScale = frame:GetWidth(), frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not Number(w) or w <= 0 or not Number(scale) or scale <= 0 or not Number(rootScale) or rootScale <= 0 then return end
    -- Match physical width across provider/UI/module scales. Values outside the
    -- supported design range use the explicit configured width, never clamping
    -- a restricted value or consulting aura layout.
    local matching = w * scale / rootScale / (Get("scale") / 100)
    local limits = C.LIMITS.width
    local canMatch = matching >= limits[1] and matching <= limits[2]
    return { frame = frame, label = label, width = Get("matchWidth") and canMatch and matching or Get("width"),
        manual = false, fallback = Get("matchWidth") and not canMatch and "provider-width-out-of-range" or nil }
end
function P.Resolve()
    if Combat() then return resolved or Manual("combat-awaiting-anchor") end
    local choice = Get("anchor")
    local result
    if choice == "auto" or choice == "ellesmere" then
        local ok, frame = pcall(spec.ellesmere)
        if ok then
            local good, value = pcall(Provider, frame, "ellesmere")
            if good then result = value end
        end
    end
    if not result and (choice == "auto" or choice == "blizzard") then
        local frame = _G[spec.blizzard]
        local ok, value = pcall(function()
            if not Frame(frame) or type(frame.GetAttribute) ~= "function" then return end
            local unit = frame:GetAttribute("unit")
            if Plain(unit) and unit == spec.unit then return Provider(frame, "blizzard") end
        end)
        if ok then result = value end
    end
    result = result or Manual(choice ~= "manual" and "requested-target-frame-unavailable" or nil)
    selected, resolved = result.label, result
    return result
end
function P.Status() return selected end
function P.Frame() return holder end   -- the live root, once native bars have been placed
function P.Fallback() return resolved and resolved.fallback or nil end

local function Place(frame, width, height, resolution, x, y)
    frame:SetScale(Get("scale") / 100)
    frame:SetSize(width, height)
    frame:ClearAllPoints()
    local up = Get("grow") == "up"
    local point = up and "BOTTOM" or "TOP"
    frame:SetPoint(point, resolution.frame, resolution.manual and "CENTER" or (up and "TOP" or "BOTTOM"), x, y)
end
local function PlaceHeld()
    if not holder then return end
    local resolution = P.Resolve()
    local x, y, scale, grow = Get("x"), Get("y"), Get("scale"), Get("grow")
    -- Config and native subscribe to the same notifications. Only actual
    -- differences in safe inputs may write the shared root's geometry, so a
    -- combat flush or event-turn handoff cannot lay it out several times.
    if placed and placed.holder == holder and placed.width == heldWidth and placed.height == heldHeight
        and placed.frame == resolution.frame and placed.manual == resolution.manual and placed.x == x
        and placed.y == y and placed.scale == scale and placed.grow == grow then return end
    Place(holder, heldWidth, heldHeight, resolution, x, y)
    placed = { holder = holder, width = heldWidth, height = heldHeight, frame = resolution.frame,
        manual = resolution.manual, x = x, y = y, scale = scale, grow = grow }
end
function P.Place(frame, width, height)
    holder, heldWidth, heldHeight = frame, width, height
    if Combat() then pending = true; return false, "combat" end
    pending = false
    if R.Perf and R.Perf.Call then R.Perf.Call("auraweave.position", PlaceHeld) else PlaceHeld() end
    return true
end

local function SampleCounts()
    return Get("harmful") and math.min(3,Get("harmfulLimit")) or 0,
        Get("helpful") and math.min(3,Get("helpfulLimit")) or 0
end
local function Size()
    -- A bounded placement schematic, not a native active-aura count or footprint readback.
    local harmful,helpful=SampleCounts()
    local h=0
    if harmful>0 then h=harmful*spec.style("harmful").height+(harmful-1)*spec.style("harmful").spacing end
    if helpful>0 then
        if harmful>0 then h=h+spec.style("helpful").groupSpacing end
        h=h+helpful*spec.style("helpful").height+(helpful-1)*spec.style("helpful").spacing
    end
    return P.Resolve().width,math.max(18,h)
end
-- Six static examples, with the exact shared media/skin binder. These are
-- separate owned frames, never native instances and never a live aura claim.
local function DrawSamples(host, samples, w)
    local a = R.AuraweaveAppearance
    if not a then return end
    local names = { "Shadow Word: Pain", "Vampiric Touch", "Devouring Plague", "Renew", "Power Word: Shield", "Prayer of Mending" }
    local icons = { "Spell_Shadow_ShadowWordPain", "Spell_Holy_Stoicism", "Spell_Shadow_DevouringPlague",
        "Spell_Holy_Renew", "Spell_Holy_PowerWordShield", "Spell_Holy_PrayerOfMendingtga" }
    local offset = 0
    local harmful,helpful=SampleCounts()
    for i=harmful+helpful+1,#samples do samples[i].frame:Hide() end
    for i=1,harmful+helpful do
        local scope=i<=harmful and "harmful" or "helpful"
        local example=i<=harmful and i or (3+i-harmful)
        if i==harmful+1 and harmful>0 then
            offset=offset-spec.style("harmful").spacing+spec.style("helpful").groupSpacing
        end
        local style = spec.style(scope)
        style.motion,style.reducedMotion="static",true
        local sample = samples[i]
        if not sample then
            local f = CreateFrame("Frame", nil, host)
            f:EnableMouse(false)
            sample = { frame = f, regions = a.Create(f, w, style, scope) }; samples[i] = sample
        else a.Apply(sample.regions, w, style, scope) end
        sample.frame:Show()
        local point = Get("grow") == "up" and "BOTTOMLEFT" or "TOPLEFT"
        sample.frame:ClearAllPoints()
        sample.frame:SetPoint(point, host, point, 0, point == "BOTTOMLEFT" and offset or -offset)
        sample.regions.icon:SetTexture("Interface\\Icons\\" .. icons[example])
        sample.regions.name:SetText(names[example]); sample.regions.time:SetText((example * 3) .. "s")
        sample.regions.stacks:SetText(i == 3 and "3" or "")
        sample.regions.bar:SetMinMaxValues(0, 1); sample.regions.bar:SetValue(1 - i * 0.1)
        offset = offset + style.height + style.spacing
    end
end
local function PlaceMover()
    local w, h = Size()
    Place(mover, w, h, staged and Manual() or P.Resolve(), staged and staged.x or Get("x"), staged and staged.y or Get("y"))
    DrawSamples(mover, samples, w)
end
-- For Unlock Mode: the space the bars take (before scale), and the example bars drawn into a frame of its own.
P.Footprint = Size
function P.Sample(host)
    local own = {}
    return function()
        local w, h = Size()
        DrawSamples(host, own, w)
        return w, h
    end
end
function P.Finish(save)
    if not editing then return end
    local changed = save and staged and not Combat() and editGeneration == ProfileGeneration()
    local value = staged
    editing, staged = false, nil
    editGeneration = nil
    if mover then mover:StopMovingOrSizing(); mover:Hide() end
    if changed then
        C.BeginEdit()
        C.Set(spec.key("anchor"), "manual"); C.Set(spec.key("x"), value.x); C.Set(spec.key("y"), value.y)
        C.EndEdit()
    end
    if suspended and R.SettingsUI and R.SettingsUI.SuspendForPlacement then
        R.SettingsUI.SuspendForPlacement(false)
    end
    suspended = false
end
local function BuildMover()
    if mover then return end
    mover = CreateFrame("Frame", nil, UIParent)
    mover:SetFrameStrata("DIALOG")
    mover:SetMovable(true); mover:EnableMouse(true); mover:EnableKeyboard(true)
    mover:SetClampedToScreen(true); mover:RegisterForDrag("LeftButton")
    if mover.SetDontSavePosition then mover:SetDontSavePosition(true) end
    local track = mover:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints(); track:SetColorTexture(0.06, 0.045, 0.035, 0.95)
    local handle = CreateFrame("Frame", nil, mover)
    handle:SetPoint("BOTTOMLEFT", mover, "TOPLEFT", 0, 3); handle:SetSize(240, 44)
    handle:EnableMouse(true); handle:RegisterForDrag("LeftButton")
    local face = handle:CreateTexture(nil, "BACKGROUND")
    face:SetAllPoints(); face:SetColorTexture(0.16, 0.11, 0.07, 0.95)
    local label = handle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("CENTER"); label:SetText(spec.title .. " · sample placement\nDrag or use arrows · Shift for larger steps\nEnter/right-click saves · Esc cancels")
    mover:SetScript("OnDragStart", function(self) if not Combat() then self:StartMoving() end end)
    local function DragStop(self)
        self:StopMovingOrSizing()
        if Combat() then P.Finish(false); return end
        local x, y = self:GetCenter()
        local ux, uy = UIParent:GetCenter()
        local s, us = self:GetEffectiveScale(), UIParent:GetEffectiveScale()
        local _, h = Size() -- configured mock footprint, never a native measurement
        if not (Number(x) and Number(y) and Number(ux) and Number(uy) and Number(s) and Number(us) and us > 0) then
            PlaceMover(); return
        end
        x = math.floor((x * s - ux * us) / us / (Get("scale") / 100) + 0.5)
        y = math.floor((y * s - uy * us) / us / (Get("scale") / 100)
            + (Get("grow") == "up" and -h / 2 or h / 2) + 0.5)
        if C.Valid(spec.key("x"), x) and C.Valid(spec.key("y"), y) then staged = { x = x, y = y } end
        PlaceMover()
    end
    mover:SetScript("OnDragStop", DragStop)
    handle:SetScript("OnDragStart", function() if not Combat() then mover:StartMoving() end end)
    handle:SetScript("OnDragStop", function() DragStop(mover) end)
    handle:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then P.Finish(true) end end)
    mover:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then P.Finish(true) end end)
    mover:SetScript("OnKeyDown", function(self, key)
        local nudges={LEFT={-1,0},RIGHT={1,0},UP={0,1},DOWN={0,-1}}
        local nudge=nudges[key]
        self:SetPropagateKeyboardInput(key~="ESCAPE" and key~="ENTER" and not nudge)
        if key=="ESCAPE" then P.Finish(false)
        elseif key=="ENTER" then P.Finish(true)
        elseif nudge and not Combat() then
            if not staged then DragStop(self) end
            if staged then
                local step=IsShiftKeyDown and IsShiftKeyDown() and 10 or 1
                local x,y=staged.x+nudge[1]*step,staged.y+nudge[2]*step
                if C.Valid(spec.key("x"),x) and C.Valid(spec.key("y"),y) then staged={x=x,y=y};PlaceMover() end
            end
        end
    end)
    mover:Hide()
end
function P.Edit()
    if not C.CanEdit() then return false,"This Auraweave profile is read-only." end
    if Combat() then return false, "Leave combat to place Auraweave." end
    if editing then P.Finish(true); return true end
    BuildMover()
    editing = true
    editGeneration = ProfileGeneration()
    PlaceMover(); mover:Show()
    if R.SettingsUI and R.SettingsUI.IsShown and R.SettingsUI.IsShown() and R.SettingsUI.SuspendForPlacement then
        suspended = true; R.SettingsUI.SuspendForPlacement(true)
    end
    return true
end
local function Enter() if spec.enabled() and not editing then P.Edit() end end
local function Exit() P.Finish(true) end
function P.Refresh()
    queued = false
    local enabled = spec.enabled()
    if EventRegistry and EventRegistry.RegisterCallback then
        if enabled and not hooked then
            EventRegistry:RegisterCallback("EditMode.Enter", Enter, P)
            EventRegistry:RegisterCallback("EditMode.Exit", Exit, P)
            hooked = true
        elseif not enabled and hooked then
            EventRegistry:UnregisterCallback("EditMode.Enter", P)
            EventRegistry:UnregisterCallback("EditMode.Exit", P)
            hooked = false
        end
    end
    if not enabled then pending = false; P.Finish(false); return end
    if Combat() then pending = true; return end
    pending = false
    if holder then P.Place(holder, heldWidth, heldHeight) end
    if editing then PlaceMover() end
end
local positionKeys = {}
for _,name in ipairs({"anchor","matchWidth","width","x","y","grow","scale"}) do positionKeys[spec.key(name)]=true end
if spec.switch then positionKeys[spec.switch]=true end
local function Queue(key)
    if key and not positionKeys[key] and not editing then return end
    if Combat() then pending = spec.enabled() and true or false; return end
    if queued then return end
    queued = true
    if C_Timer and C_Timer.After then C_Timer.After(0, function() if queued then P.Refresh() end end)
    else P.Refresh() end
end
C.Subscribe(Queue)
R:OnInit(P.Refresh)
R:On("PLAYER_LOGIN", P.Refresh)
R:On("PLAYER_REGEN_DISABLED", function() P.Finish(false) end)
R:On("PLAYER_LEAVING_WORLD", function() P.Finish(false) end)
R:On("PLAYER_REGEN_ENABLED", function() if pending then P.Refresh() end end)
if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("layout", spec.id, function() P.Finish(false) end)
end
if R.Profiles and R.Profiles.OnChange then
    R.Profiles.OnChange(function(kind) if kind == "duplicate" then P.Finish(false) end end)
end
if spec.gauge and R.Perf and R.Perf.Gauge then
    R.Perf.Gauge("auraweave.movers", { label = "Auraweave placement frame", unit = "count", kind = "pool", read = function() return mover and 1 or 0 end })
end
return P
end

Make({ field = "AuraweavePosition", unit = "target", blizzard = "TargetFrame", id = "auraweave-position",
    title = "Auraweave", gauge = true,
    ellesmere = function() return R.TargetArtEllesmere.Find() end,
    enabled = function() return R:Enabled("auraweave") end,
    style = function(scope) return C.Snapshot(scope) end,
    key = function(name) return name end })
Make({ field = "AuraweavePlayerPosition", unit = "player", blizzard = "PlayerFrame",
    id = "auraweave-player-position", title = "Auraweave player bars", switch = "playerEnabled",
    ellesmere = function() return _G.EllesmereUIUnitFrames_Player end,
    enabled = function() return R:Enabled("auraweave") and C.Get("playerEnabled") end,
    style = function(scope) return C.PlayerSnapshot(scope) end,
    key = function(name) return "player" .. name:sub(1, 1):upper() .. name:sub(2) end })
