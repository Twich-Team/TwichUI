-- Auraweave's public native input path. Never retain or query an aura button,
-- its regions, aura values, or native layout. See docs/auraweave-native-sources.md.
local R = TwichUI
local C = R.AuraweaveConfig
local N = {}
R.AuraweaveNative = N

local holder, container, initialized, failed
local styles, width
local pending, queued, revision = false, false, 0
local active, reloadRequired = false, false
local startupReady, startupQueued = false, false
local targetListening, TargetChanged = false, nil
local capability, lastError = "not-initialized", nil
local scopes = { "harmful", "helpful" }
local styleKeys = { "preset", "height", "opacity", "track", "backgroundOpacity", "brightness",
    "border", "icon", "iconSide", "name", "duration", "stacks", "fontSize", "palette" }
local required = { "AddAuraGroup", "SetUnit", "SetEnabled", "UpdateAllAuras", "SetEditModePreviewEnabled",
    "SetAuraProcessingPolicy", "SetAuraGroupEnabled", "SetAuraGroupFilterString", "SetAuraGroupCandidateFilters",
    "SetAuraGroupMaxFrameCount", "SetAuraGroupSortMethod", "SetAuraGroupLayout", "SetFlowLayoutAxis",
    "SetFlowLayoutAnchorPoint", "SetFlowLayoutGrowthDirection", "SetFlowLayoutMaximumLineSize" }

local function Combat() return InCombatLockdown and InCombatLockdown() end
local function Enabled() return R:Enabled("auraweave") end
local function WatchTarget(on)
    if targetListening == on then return end
    targetListening = on
    if on then R:On("PLAYER_TARGET_CHANGED", TargetChanged)
    else R:Off("PLAYER_TARGET_CHANGED", TargetChanged) end
end
local function Fault(phase, err)
    lastError, capability, failed = phase, "unavailable", true
    active = false
    pending, queued = false, false
    revision = revision + 1
    -- Stable diagnostic code above; actual exception goes to the established error
    -- collector, without inspecting a secret value or replacing the error handler.
    if container then pcall(container.SetEnabled, container, false) end
    if holder then holder:Hide() end
    if R.Fault then R.Fault("Auraweave " .. phase, err) end
end

local function Constants()
    return AuraContainerSortMethod and AuraContainerSortMethod.Expiration ~= nil
        and AuraContainerSortMethod.Name ~= nil and AuraContainerSortMethod.Default ~= nil
        and AuraContainerSortDirection and AuraContainerSortDirection.Normal ~= nil
        and AuraContainerSortDirection.Reverse ~= nil
        and CustomAuraContainerAuraProcessingPolicy and CustomAuraContainerAuraProcessingPolicy.None ~= nil
        and Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime ~= nil
        and AnchorUtil and AnchorUtil.FlowLayoutAxis and AnchorUtil.FlowLayoutAxis.Vertical ~= nil
        and AnchorUtil.FlowDirection and AnchorUtil.FlowDirection.Up ~= nil
        and AnchorUtil.FlowDirection.Down ~= nil and AnchorUtil.FlowDirection.Right ~= nil
end

local function Filter(scope)
    return (scope == "harmful" and "HARMFUL" or "HELPFUL") .. (C.Get("onlyMine") and "|PLAYER" or "")
        .. (scope == "harmful" and "|INCLUDE_NAME_PLATE_ONLY" or "")
end
local function Candidates()
    -- A non-nil maximum excludes permanent auras and caps ORIGINAL duration.
    -- Turning timedOnly off removes this filter, admitting permanent auras.
    return C.Get("timedOnly") and { maxDuration = C.Get("maxDuration") } or {}
end
local function Sort()
    local key = C.Get("sort")
    local method = key == "name" and AuraContainerSortMethod.Name
        or key == "index" and AuraContainerSortMethod.Default or AuraContainerSortMethod.Expiration
    return method, C.Get("descending") and AuraContainerSortDirection.Reverse or AuraContainerSortDirection.Normal
end
local function Layout(scope, index)
    return { layoutIndex = index, elementWidth = width, elementHeight = styles[scope].height,
        elementSpacing = C.Get("spacing", scope), groupSpacing = 0, forceNewLine = false }
end

local function Initializer(scope)
    local style, fixedWidth = styles[scope], width
    return function(button)
        -- The callback is allowed only during native allocation, before access
        -- restrictions. Binding consumes these objects; nothing escapes this scope.
        local ok, err = pcall(function()
            for _, method in ipairs({ "SetIcon", "SetSpellName", "SetDurationText", "SetApplicationCount", "SetDurationBar" }) do
                assert(type(button[method]) == "function", "Native aura button binder unavailable: " .. method)
            end
            button:SetCancelAuraButtons(nil)
            button:EnableMouse(false) -- public input setter, no scripts or private click hooks
            button:SetSize(fixedWidth, style.height)
            local regions = R.AuraweaveAppearance.Create(button, fixedWidth, style, scope)
            regions.bar:EnableMouse(false)
            if style.icon then button:SetIcon(assert(regions.icon)) end
            if style.name then button:SetSpellName(assert(regions.name)) end
            if style.duration then button:SetDurationText(assert(regions.time)) end
            if style.stacks then button:SetApplicationCount(assert(regions.stacks)) end
            button:SetDurationBar(assert(regions.bar), { direction = Enum.StatusBarTimerDirection.RemainingTime })
        end)
        if not ok then
            Fault("button-binding-failed", err)
            error(err) -- preserve the real failure through native securecallfunction
        end
    end
end

local function Build()
    -- One attempt / one container per session. No abandoned pool per edit or toggle.
    holder = CreateFrame("Frame", nil, UIParent)
    holder:EnableMouse(false)
    holder:Hide()
    container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    for _, method in ipairs(required) do
        assert(type(container[method]) == "function", "Native aura container method unavailable: " .. method)
    end
    container:SetEnabled(false)
    container:EnableMouse(false)
    container:SetEditModePreviewEnabled(false) -- native Edit Mode samples must never look like live auras
    container:SetUnit("target") -- nil is NOT accepted by this public API; disable via SetEnabled(false)
    container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
    styles = { helpful = C.Snapshot("helpful"), harmful = C.Snapshot("harmful") }
    width = R.AuraweavePosition.Resolve().width
    local method, direction = Sort()
    for index, scope in ipairs(scopes) do
        container:AddAuraGroup(scope, Filter(scope), {
            initializeFrame = Initializer(scope), candidateFilters = Candidates(),
            maxFrameCount = C.Get(scope .. "Limit"), sortMethod = method, sortDirection = direction,
            layout = Layout(scope, index),
        })
        assert(not failed, "Native aura initialization failed")
    end
    initialized = true
end

local function ChangedStyle()
    if math.abs(R.AuraweavePosition.Resolve().width - width) > 0.01 then return true end
    for _, scope in ipairs(scopes) do
        for _, key in ipairs(styleKeys) do
            if C.Get(key, scope) ~= styles[scope][key] then return true end
        end
    end
    return false
end

local function Configure()
    WatchTarget(Enabled() and true or false)
    if not Enabled() then
        pending, active = false, false
        if container then container:SetEnabled(false) end
        if holder then holder:Hide() end
        R.AuraweavePosition.Refresh()
        return
    end
    -- EllesmereUI creates its target in its PLAYER_LOGIN handler. Initializing
    -- before the event finishes would bake a manual fallback width every reload.
    if not startupReady then capability = "waiting-login"; return end
    if Combat() then pending = true; return end
    pending = false
    if failed then return end
    if not Constants() or not (R.AuraweaveAppearance and R.AuraweaveAppearance.Create) then
        capability = "unavailable"
        lastError = "native-api-or-appearance-unavailable"
        active = false
        if container then container:SetEnabled(false) end
        if holder then holder:Hide() end
        return
    end
    if not initialized then Build() end
    reloadRequired = ChangedStyle()
    local method, direction = Sort()
    -- All of these are documented inbound setters; they reuse the same two pools.
    for index, scope in ipairs(scopes) do
        container:SetAuraGroupFilterString(scope, Filter(scope))
        container:SetAuraGroupCandidateFilters(scope, Candidates())
        container:SetAuraGroupMaxFrameCount(scope, C.Get(scope .. "Limit"))
        container:SetAuraGroupSortMethod(scope, method, direction)
        container:SetAuraGroupLayout(scope, Layout(scope, index))
        container:SetAuraGroupEnabled(scope, C.Get(scope))
    end
    local up = C.Get("grow") == "up"
    local point = up and "BOTTOMLEFT" or "TOPLEFT"
    container:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Vertical)
    container:SetFlowLayoutAnchorPoint(point)
    container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right,
        up and AnchorUtil.FlowDirection.Up or AnchorUtil.FlowDirection.Down)
    container:SetFlowLayoutMaximumLineSize(nil)
    container:ClearAllPoints()
    container:SetPoint(point, holder, point, 0, 0)
    -- Fixed one-pixel root, sized from config only; native dimensions never flow
    -- back to an untrusted OnSizeChanged/layout callback.
    R.AuraweavePosition.Place(holder, width, 1)
    container:SetEnabled(true)
    holder:Show()
    active, capability, lastError = true, "ready", nil
    R.AuraweavePosition.Refresh()
end

function N.Refresh()
    revision = revision + 1
    queued = false
    local ok, err = pcall(function()
        if R.Perf and R.Perf.Call then R.Perf.Call("auraweave.configure", Configure) else Configure() end
    end)
    if not ok and not failed then Fault("configuration-failed", err) end
end

local function Queue()
    if not Enabled() then N.Refresh(); return end
    if Combat() then pending = true; return end
    if queued then return end
    queued = true
    local token = revision
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function() if queued and revision == token then N.Refresh() end end)
    else N.Refresh() end
end

function N.Status()
    return { enabled = Enabled() and true or false, active = active, capability = capability,
        available = capability == "ready", pending = pending, reloadRequired = reloadRequired,
        anchor = R.AuraweavePosition.Status(), anchorFallback = R.AuraweavePosition.Fallback(), lastError = lastError,
        fallback = capability == "ready" and "Static native ink; live decorative motion is not verified."
            or "Native target bars are unavailable or disabled; no substitute timers are displayed." }
end
function N.Command(arg)
    arg = type(arg) == "string" and arg:lower():match("^%s*(.-)%s*$") or ""
    if arg == "status" then
        local s = N.Status()
        R.Print("Auraweave: %s; anchor %s; pending %s; reload %s. %s", s.capability, s.anchor,
            s.pending and "yes" or "no", s.reloadRequired and "yes" or "no", s.lastError or s.fallback)
    elseif arg == "move" then return R.AuraweavePosition.Edit()
    else R:OpenSettings("auraweave") end -- preview is Studio's explicitly simulated view
end

C.Subscribe(function(key)
    if key and C.SCOPED[key] and key ~= "spacing" then
        -- These values are baked at initialization. Editing them must not
        -- repeatedly reparse native auras just to update the reload notice.
        if initialized and not failed then reloadRequired = ChangedStyle() end
        return
    end
    Queue()
end)
local function Startup()
    if startupReady or startupQueued then return end
    startupQueued = true
    local function Ready()
        startupQueued, startupReady = false, true
        N.Refresh()
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, Ready) else Ready() end
end
R:OnInit(function() if IsLoggedIn and IsLoggedIn() then Startup() end end)
R:On("PLAYER_LOGIN", Startup)
R:On("PLAYER_ENTERING_WORLD", function()
    if not startupReady then Startup() elseif Enabled() then N.Refresh() end
end)
local function RefreshTarget()
    if not active or not Enabled() or failed then return end
    -- Public full refresh, also in combat, just like the native TargetFrame.
    -- No target GUID, UNIT_AURA payload, timing cache or aura readback.
    local ok, err = pcall(container.UpdateAllAuras, container)
    if not ok then Fault("target-refresh-failed", err) end
end
R:On("PLAYER_REGEN_DISABLED", RefreshTarget)
R:On("PLAYER_REGEN_ENABLED", function() if pending then N.Refresh() else RefreshTarget() end end)
TargetChanged = function()
    RefreshTarget()
    if Enabled() and not Combat() then Queue() end
end
R:On("PLAYER_LEAVING_WORLD", function()
    revision = revision + 1; queued = false; pending = false
    RefreshTarget()
end)
R:On("ADDON_LOADED", function(name)
    if Enabled() and (name == "Blizzard_AuraContainer" or name == "EllesmereUIUnitFrames" or name == "EllesmereUI") then Queue() end
end)
R:On("UI_SCALE_CHANGED", function() if Enabled() then Queue() end end)
R:On("DISPLAY_SIZE_CHANGED", function() if Enabled() then Queue() end end)
if R.Perf and R.Perf.Gauge then
    R.Perf.Gauge("auraweave.nativeContainers", { label = "Auraweave owned container", unit = "count", kind = "pool", read = function() return container and 1 or 0 end })
    R.Perf.Gauge("auraweave.nativeGroups", { label = "Auraweave configured groups", unit = "count", kind = "pool", read = function() return initialized and 2 or 0 end })
    R.Perf.Gauge("auraweave.pending", { label = "Auraweave configuration pending", unit = "count", kind = "state", read = function() return pending and 1 or 0 end })
    R.Perf.Gauge("auraweave.targetListener", { label = "Auraweave target listener", unit = "count", kind = "listeners", read = function() return targetListening and 1 or 0 end })
end
