-- Auraweave's public native input path. Never retain or query an aura button,
-- its regions, aura values, or native layout. See docs/auraweave-native-sources.md.
local R = TwichUI
local C = R.AuraweaveConfig

-- One instance for the target bars and one for the player bars. They share the groups, filters and drawing.
local function Make(spec)
local N = {}
R[spec.field] = N
local function Stored(key, scope) return C.Get(key, scope) end
local Read = Stored   -- N.Query reads other settings for one call
local function Get(name, scope) return Read(spec.key(name), scope) end

local holder, container, initialized, failed
local styles, width
local groups -- the native groups, fixed when the container is built
local pending, queued, revision = false, false, 0
local active, reloadRequired = false, false
local startupReady, startupQueued = false, false
local targetListening, TargetChanged = false, nil
local capability, lastError = "not-initialized", nil
local motionCapabilities, durationCapabilities, effectFallback = {}, {}, nil
local scopes = { "harmful", "helpful" }
-- Immutable initializer appearance is compared using the actual schema, so new
-- font/material fields cannot silently miss the live-application notice.
local function Baked(key) return C.SCOPED[key] and key~="spacing" and key~="groupSpacing" end
local required = { "AddAuraGroup", "SetUnit", "SetEnabled", "UpdateAllAuras", "SetEditModePreviewEnabled",
    "SetAuraProcessingPolicy", "SetAuraGroupEnabled", "SetAuraGroupFilterString", "SetAuraGroupCandidateFilters",
    "SetAuraGroupMaxFrameCount", "SetAuraGroupSortMethod", "SetAuraGroupLayout", "SetFlowLayoutAxis",
    "SetFlowLayoutAnchorPoint", "SetFlowLayoutGrowthDirection", "SetFlowLayoutMaximumLineSize" }

local function Combat() return InCombatLockdown and InCombatLockdown() end
local function Enabled() return spec.enabled() end
local function WatchTarget(on)
    if targetListening == on then return end
    targetListening = on
    if not spec.follows then return end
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

local function Filter(scope, anyone)
    return (scope == "harmful" and "HARMFUL" or "HELPFUL") .. (Get("onlyMine") and not anyone and "|PLAYER" or "")
        .. (scope == "harmful" and "|INCLUDE_NAME_PLATE_ONLY" or "")
end
-- The player bar's own lists. An effect the player added passes every filter; one they removed never shows.
local function Own(key)
    local media = R.AuraweaveMedia
    return spec.lists and media and media.PlayerSpells and media.PlayerSpells(key) or {}
end
local function Wanted(group, added)
    if group.added then return true end
    for _, id in ipairs(group.custom and group.ids or {}) do
        if added[id] then return true end
    end
    return false
end
local function Candidates(group)
    -- A non-nil maximum excludes permanent auras and caps ORIGINAL duration.
    -- Turning timedOnly off removes this filter, admitting permanent auras.
    local out=Get("timedOnly") and {maxDuration=Get("maxDuration")} or {}
    local list=Read(group.scope.."HiddenSpells")
    local typed=list and list~="none" and C.SpellMap(list) or {}
    local hidden
    for id in pairs(typed) do hidden=hidden or {}; hidden[id]=true end
    local defaults=R.AuraweaveIgnores and R.AuraweaveIgnores.Hidden(group.scope)
    if defaults then
        hidden=hidden or {}
        for id in pairs(defaults) do hidden[id]=true end
    end
    local added, removed = Own("playerAddedSpells"), Own("playerRemovedSpells")
    if next(removed) then
        hidden = hidden or {}
        for id in pairs(removed) do hidden[id] = true end
    end
    for id in pairs(added) do
        if hidden then hidden[id] = nil end
        if typed[id] then typed[id] = nil end
    end
    if Wanted(group, added) then out = {} end   -- no length limit on what was asked for by name
    if group.added then
        local include = {}
        for id in pairs(added) do include[id] = true end
        for _, other in ipairs(groups) do
            if other.scope == group.scope and other.custom then
                for _, id in ipairs(other.ids) do include[id] = nil end
            end
        end
        out.includeSpellIDs = include
        return out
    end
    if group.ids then
        -- A color group. The game tests exact spells only where it allows it (debuffs on enemies, buffs on
        -- friends); elsewhere this group stays empty and the aura shows in the plain group of its kind.
        local include={}
        for _,id in ipairs(group.ids) do
            -- A spell the player colored is wanted, so only their own hidden list removes it.
            if not (hidden and hidden[id] and (not group.custom or typed[id] or removed[id])) then include[id]=true end
        end
        if not group.custom then
            for id in pairs(added) do include[id]=nil end
            for _,other in ipairs(groups) do
                if other.scope==group.scope and other.custom then
                    for _,id in ipairs(other.ids) do include[id]=nil end
                end
            end
        end
        out.includeSpellIDs=include
        return out
    end
    local exclude
    if group.scope == "helpful" and next(added) then
        exclude = {}
        for id in pairs(added) do exclude[id] = true end
    end
    for _,other in ipairs(groups) do
        if other.scope==group.scope and other.ids then
            exclude=exclude or {}
            for _,id in ipairs(other.ids) do exclude[id]=true end
        end
    end
    if hidden then
        exclude=exclude or {}
        for id in pairs(hidden) do exclude[id]=true end
    end
    out.excludeSpellIDs=exclude
    return out
end
local function Plain(scope) return { key = scope, scope = scope } end
local function FilterFor(group) return Filter(group.scope, spec.lists and Wanted(group, Own("playerAddedSpells"))) end
-- the added effects have their own few places; the others share their kind's limit
local ADDED_LIMIT = 8
local function Limit(group)
    if not group.added then return Get(group.scope .. "Limit") end
    local n = #(C.IdList(Read("playerAddedSpells")) or {})
    return math.max(1, math.min(ADDED_LIMIT, n))
end
local function Shown(group)
    if group.added then return #(C.IdList(Read("playerAddedSpells")) or {}) > 0 end
    return Get(group.scope)
end
-- What the plain groups ask the game for, without building anything: the same filters and candidates the container is
-- given. `read` answers instead of the saved settings. Color groups are left out. Used by the Developer Lab.
function N.Query(read)
    local kept = groups
    Read = read or Stored
    groups = { Plain("harmful"), Plain("helpful") }
    local ok, out = pcall(function()
        local list = {}
        for _, group in ipairs(groups) do
            list[group.scope] = { filter = Filter(group.scope), candidates = Candidates(group), limit = Get(group.scope .. "Limit"),
                sort = Read("sort"), descending = Read("descending") and true or false }
        end
        return list
    end)
    groups, Read = kept, Stored
    if not ok then error(out, 0) end
    return out
end
local function Sort()
    local key = C.Get("sort")
    local method = key == "name" and AuraContainerSortMethod.Name
        or key == "index" and AuraContainerSortMethod.Default or AuraContainerSortMethod.Expiration
    return method, C.Get("descending") and AuraContainerSortDirection.Reverse or AuraContainerSortDirection.Normal
end
local function Layout(group, index)
    local scope = group.scope
    return { layoutIndex = index, elementWidth = width, elementHeight = styles[scope].height,
        elementSpacing = spec.style(scope).spacing,
        -- color groups of one kind stay together; the wider gap is between helpful and harmful
        groupSpacing = spec.style(scope)[group.ids and "spacing" or "groupSpacing"], forceNewLine = false }
end

local function OptionalFault(phase, err)
    if R.Fault then pcall(R.Fault, "Auraweave optional " .. phase, err) end
end
local function RecordMotion(scope, result)
    local previous = motionCapabilities[scope]
    local fallback = result.sourceSupported == false
    result.fallback = fallback or (previous and previous.fallback) or false
    result.partialFallback = result.fallback and (result.nativeShownAlpha == true
        or (previous and (previous.nativeShownAlpha == true or previous.partialFallback == true))) or false
    result.fallbackReason = fallback and result.reason or (previous and previous.fallbackReason)
    motionCapabilities[scope] = result
    if fallback then effectFallback = effectFallback or "motion-static-fallback" end
end
local function Initializer(scope, family, custom, ClaimMote)
    local style, fixedWidth = styles[scope], width
    if custom then style = R.AuraweaveMedia.CustomStyle(style, custom)
    elseif family then style = R.AuraweaveMedia.FamilyStyle(style, family) end
    -- The client also assigns every existing aura on target acquisition.
    -- Only the player pool has a stable unit for assignment accents.
    if R.AuraweaveMedia and R.AuraweaveMedia.BaseStyle then style = R.AuraweaveMedia.BaseStyle(style,scope) end
    if style.painted and spec.unit=="target" then
        local targetStyle = {}
        for key,value in pairs(style) do targetStyle[key] = value end
        targetStyle.assignmentFlash = false
        style = targetStyle
    end
    local durationOptions, durationAccepted, hasPaintedMote
    if style.duration and R.AuraweaveMotion and R.AuraweaveMotion.DurationOptions then
        local ok,result,summary=pcall(R.AuraweaveMotion.DurationOptions,style)
        if ok then
            durationOptions=result; durationCapabilities[scope]=summary
            if summary and (summary.formatterReason=="native-formatter-unavailable"
                or summary.warningReason=="native-color-curve-unavailable") then
                summary.fallback=true
                effectFallback=effectFallback or "duration-style-fallback"
            end
        else
            effectFallback=effectFallback or "duration-style-fallback"
            durationCapabilities[scope]={fallback=true,format="native",lowTimeColor=false,
                formatterReason="native-style-unavailable",clientQualified=false}
            OptionalFault("duration style",result)
        end
    end
    local countOptions
    if style.stacks and style.name and (style.stackPlace=="name" or style.stackPlace=="before") then
        local made,formatter=pcall(function()
            local f=C_StringUtil.CreateNumericRuleFormatter()
            f:SetBreakpoints({{threshold=0,format=""},
                {threshold=2,format=style.stackPlace=="before" and "(%d) " or "(%d)"}})
            return f
        end)
        if made then countOptions={formatter=formatter}
        else effectFallback=effectFallback or "stack-format-fallback"; OptionalFault("stack format",formatter) end
    end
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
            local mote = false
            if style.motes~=false and style.painted and not hasPaintedMote then
                -- Reserve at most one slot per painted spell group so a deep
                -- pool for one spell cannot consume every other material's light.
                local count=style.edgeParticles or 1
                if count>0 and style.edgePreset~="restrained" then
                    mote = ClaimMote(style.painted,count>1)
                end
                hasPaintedMote = mote
            elseif style.pilotMaterial and style.motes~=false and style.height>=18 then
                mote = ClaimMote()
            end
            local regions = R.AuraweaveAppearance.Create(button, fixedWidth, style, scope, "native", mote)
            -- Optional animation setup consumes only newly created references.
            -- Failure must not replace or disable the owner's working aura path.
            if R.AuraweaveMotion and R.AuraweaveMotion.BindNative then
                local bound,result=pcall(R.AuraweaveMotion.BindNative,button,regions,style,scope)
                if bound and type(result)=="table" then RecordMotion(scope,result) else
                    RecordMotion(scope,{mode="static",reason="native-motion-unavailable",
                        sourceSupported=false,clientQualified=false})
                    OptionalFault("motion",result)
                end
            else RecordMotion(scope,{mode="static",reason="native-motion-unavailable",
                sourceSupported=false,clientQualified=false}) end
            regions.bar:EnableMouse(false)
            if style.icon then button:SetIcon(assert(regions.icon)) end
            if style.name then button:SetSpellName(assert(regions.name)) end
            if style.duration then
                local text=assert(regions.time)
                if durationOptions then
                    local bound,why=pcall(button.SetDurationText,button,text,durationOptions)
                    if not bound then
                        -- Public nil-options binding restores native defaults.
                        -- Retry only the baseline, once, before adoption finishes.
                        effectFallback=effectFallback or "duration-binding-fallback"
                        local summary=durationCapabilities[scope] or {}
                        summary.fallback,summary.binderFallback=true,true
                        summary.partialFallback=durationAccepted==true
                        summary.format,summary.lowTimeColor="native",false
                        summary.formatterReason,summary.warningReason="native-binding-fallback","native-binding-fallback"
                        durationCapabilities[scope]=summary
                        OptionalFault("duration binding",why)
                        button:SetDurationText(text)
                    else
                        durationAccepted=true
                        local summary=durationCapabilities[scope]
                        if summary and summary.binderFallback then summary.partialFallback=true end
                    end
                else button:SetDurationText(text) end
            end
            if style.stacks then
                local count=assert(regions.stacks)
                if not (countOptions and pcall(button.SetApplicationCount,button,count,countOptions)) then button:SetApplicationCount(count) end
            end
            button:SetDurationBar(assert(regions.bar), { direction = Enum.StatusBarTimerDirection.RemainingTime })
        end)
        if not ok then
            Fault("button-binding-failed", err)
            error(err) -- preserve the real failure through native securecallfunction
        end
    end
end

-- The colored spells (with their ranks) are fixed into the groups when the container is built.
local builtCustom
local function CustomSignature()
    local parts = {}
    local media = R.AuraweaveMedia
    for _, scope in ipairs(scopes) do
        for _, entry in ipairs(media and media.CustomSpells and media.CustomSpells(scope) or {}) do
            parts[#parts+1] = scope .. table.concat(entry.ids, ".") .. entry.theme .. entry.color .. (entry.tinted and "/t" or "")
        end
    end
    return table.concat(parts, ";")
end

-- Frames can never be destroyed, so a retired container is kept under the look it was built with. Undoing an
-- edit, or going back and forth between two looks, brings it back instead of building another.
local retired, built = {}, nil
local function PilotPolicy()
    if not R.LivingInterface then return "" end
    local spells = C.Get("customSpells")
    local painted = spells:find("/living", 1, true) or spells:find("/painted", 1, true)
    if not painted then
        for _,scope in ipairs(scopes) do
            if R.AuraweaveMedia.BaseStyle and R.AuraweaveMedia.BaseStyle(spec.style(scope),scope).painted then painted=true; break end
        end
    end
    if not painted then return "" end
    local policy = R.Experience.Resolve("auraweave")
    return table.concat({policy.time, policy.particles, policy.illumination, policy.flash,
        tostring(policy.decorative), tostring(policy.reduced)}, "/")
end

local builtPolicy
local paintedBuilds, MAX_PAINTED_BUILDS = 0, 12
local function Signature()
    local parts = { tostring(R[spec.position].Resolve().width), CustomSignature(), PilotPolicy() }
    local keys = {}
    for key in pairs(C.SCOPED) do if Baked(key) then keys[#keys+1] = key end end
    table.sort(keys)
    for _, scope in ipairs(scopes) do
        local now = spec.style(scope)
        for _, key in ipairs(keys) do parts[#parts+1] = tostring(now[key]) end
    end
    return table.concat(parts, "\31")
end

local function Build(signature, pilotPolicy)
    built = signature
    builtPolicy = pilotPolicy
    local kept = retired[built]
    if kept then
        retired[built] = nil
        holder, container, styles, width, groups, builtCustom = unpack(kept, 1, 6)
        motionCapabilities, durationCapabilities, effectFallback = unpack(kept, 7, 9)
        initialized = true
        pcall(container.UpdateAllAuras, container)
        return
    end
    -- One container per look. No abandoned pool per edit or toggle.
    if pilotPolicy ~= "" then paintedBuilds = paintedBuilds + 1 end
    holder = CreateFrame("Frame", nil, UIParent)
    holder:EnableMouse(false)
    holder:Hide()
    container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    if R.Support and R.Support.Watch then R.Support.Watch("Auraweave", container) end
    for _, method in ipairs(required) do
        assert(type(container[method]) == "function", "Native aura container method unavailable: " .. method)
    end
    container:SetEnabled(false)
    container:EnableMouse(false)
    container:SetEditModePreviewEnabled(false) -- native Edit Mode samples must never look like live auras
    container:SetUnit(spec.unit) -- nil is NOT accepted by this public API; disable via SetEnabled(false)
    container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
    styles = { helpful = spec.style("helpful"), harmful = spec.style("harmful") }
    width = R[spec.position].Resolve().width
    local method, direction = Sort()
    groups = {}
    for _, scope in ipairs(scopes) do
        groups[#groups+1] = Plain(scope)
        if spec.lists and scope == "helpful" then groups[#groups+1] = { key = "helpful-added", scope = scope, added = true } end
        local media = R.AuraweaveMedia
        for i, entry in ipairs(media and media.CustomSpells and media.CustomSpells(scope) or {}) do
            groups[#groups+1] = { key = scope .. "-custom" .. i, scope = scope, ids = entry.ids, custom = entry }
        end
        for _, entry in ipairs(media and media.SpellFamilies and media.SpellFamilies(styles[scope], scope) or {}) do
            groups[#groups+1] = { key = scope .. "-" .. entry[1], scope = scope, family = entry[1], ids = entry[2] }
        end
    end
    -- Reserve one sprite per painted spell group before optional glints.
    -- Neither a deep pool nor a secondary sparkle can exhaust another
    -- material's reservation. Retired holders stay hidden.
    local remaining, reserved = 8, 0
    local reserve = {}
    local L=R.LivingInterface
    if L and R.Experience then
        remaining=math.min(remaining,R.Experience.Resolve("auraweave").particles)
        for _,group in ipairs(groups) do
            local style = styles[group.scope]
            if group.custom then style = R.AuraweaveMedia.CustomStyle(style,group.custom) end
            if R.AuraweaveMedia.BaseStyle(style,group.scope).painted and style.motes and style.edgeParticles > 0
                and style.edgePreset ~= "restrained" and style.motion ~= "static" and not style.reducedMotion then
                reserve[group] = true
                reserved = reserved + 1
            end
        end
    end
    local function ClaimMote(group,second)
        local booked = reserve[group]
        if remaining <= 0 or (not booked and remaining <= reserved) then return false end
        remaining = remaining - 1
        if booked then
            reserve[group] = nil
            reserved = reserved - 1
            if remaining>reserved and second then
                remaining=remaining-1
                return 2
            end
        end
        return true
    end
    for index, group in ipairs(groups) do
        local scope = group.scope
        container:AddAuraGroup(group.key, FilterFor(group), {
            initializeFrame = Initializer(scope, group.family, group.custom, function(_,second) return ClaimMote(group,second) end), candidateFilters = Candidates(group),
            maxFrameCount = Limit(group), sortMethod = method, sortDirection = direction,
            layout = Layout(group, index),
        })
        assert(not failed, "Native aura initialization failed")
    end
    builtCustom = CustomSignature()
    initialized = true
end

local function ChangedStyle()
    if PilotPolicy() ~= builtPolicy then return true end
    if math.abs(R[spec.position].Resolve().width - width) > 0.5 then return true end
    if CustomSignature() ~= builtCustom then return true end
    for _, scope in ipairs(scopes) do
        local now = spec.style(scope)
        for key in pairs(C.SCOPED) do
            if Baked(key) and now[key] ~= styles[scope][key] then return true end
        end
    end
    return false
end

-- A live button takes its look once, while the game creates it, and is closed to the addon afterwards. A new look
-- therefore needs new buttons: the old container is switched off and hidden (frames cannot be destroyed) and a
-- new one built. Edits are gathered until they settle, so dragging a slider builds once.
local SETTLE = 0.4
local editing, edits = false, 0
local rebuilds = 0
local function Retire()
    pcall(container.SetEnabled, container, false)
    holder:Hide()
    retired[built] = { holder, container, styles, width, groups, builtCustom,
        motionCapabilities, durationCapabilities, effectFallback }
    holder, container, initialized = nil, nil, false
    motionCapabilities, durationCapabilities, effectFallback = {}, {}, nil
    rebuilds = rebuilds + 1
end

local function Configure()
    WatchTarget(Enabled() and C.CanEdit() and true or false)
    if not Enabled() then
        pending, active = false, false
        if container then container:SetEnabled(false) end
        if holder then holder:Hide() end
        R[spec.position].Refresh()
        return
    end
    if not C.CanEdit() then
        pending,active=false,false
        capability,lastError="configuration-held","newer-or-held-profile"
        if container then container:SetEnabled(false) end
        if holder then holder:Hide() end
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
    reloadRequired = false
    if not initialized or (not editing and ChangedStyle()) then
        local signature, policy = Signature(), PilotPolicy()
        -- Native buttons cannot be restyled or reclaimed. Reuse old looks, but
        -- bound the number of new painted pools that live tuning can leave behind.
        if initialized and policy ~= "" and paintedBuilds >= MAX_PAINTED_BUILDS and not retired[signature] then
            reloadRequired = true
        else
            if initialized then Retire() end
            Build(signature,policy)
        end
    end
    local method, direction = Sort()
    -- All of these are documented inbound setters; they reuse the same two pools.
    for index, group in ipairs(groups) do
        local key, scope = group.key, group.scope
        container:SetAuraGroupFilterString(key, FilterFor(group))
        container:SetAuraGroupCandidateFilters(key, Candidates(group))
        container:SetAuraGroupMaxFrameCount(key, Limit(group))
        container:SetAuraGroupSortMethod(key, method, direction)
        container:SetAuraGroupLayout(key, Layout(group, index))
        container:SetAuraGroupEnabled(key, Shown(group))
    end
    local up = Get("grow") == "up"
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
    R[spec.position].Place(holder, width, 1)
    container:SetEnabled(true)
    holder:Show()
    active, capability, lastError = true, "ready", nil
    R[spec.position].Refresh()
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

local motionFields={"mode","sourceSupported","clientQualified","groups","animations","shownGroups",
    "nativeShownAlpha","assignmentGroups","assignmentSupported","assignmentReason","requestedMode","reason",
    "fallback","partialFallback","fallbackReason"}
local durationFields={"requestedFormat","format","formatterCreated","lowTimeColor","warningSeconds",
    "clientQualified","formatterReason","warningReason","fallback","binderFallback","partialFallback"}
local function CapabilitySnapshot(source, fields)
    local copy={}
    for _,scope in ipairs(scopes) do
        local summary=source[scope]
        if summary then
            local out={};copy[scope]=out
            for _,key in ipairs(fields) do
                local value=summary[key]
                if type(value)=="string" or type(value)=="boolean" or type(value)=="number" then out[key]=value end
            end
        end
    end
    return copy
end
function N.Status()
    return { enabled = Enabled() and true or false, active = active, capability = capability,
        available = capability == "ready", pending = pending, reloadRequired = reloadRequired,
        anchor = R[spec.position].Status(), anchorFallback = R[spec.position].Fallback(), lastError = lastError,
        motion = CapabilitySnapshot(motionCapabilities,motionFields), duration = CapabilitySnapshot(durationCapabilities,durationFields), effectFallback = effectFallback,
        fallback = capability == "ready" and (effectFallback and "Native tracking with optional visual fallback."
            or "Native ink configured; decorative rendering still needs owner-client acceptance.")
            or "Native target bars are unavailable or disabled; no substitute timers are displayed." }
end
function N.Command(arg)
    arg = type(arg) == "string" and arg:lower():match("^%s*(.-)%s*$") or ""
    if arg == "status" then
        local s = N.Status()
        R.Print("Auraweave: %s; anchor %s; pending %s; reload %s. %s", s.capability, s.anchor,
            s.pending and "yes" or "no", s.reloadRequired and "yes" or "no", s.lastError or s.fallback)
    elseif arg == "move" then return R[spec.position].Edit()
    else R:OpenSettings("auraweave") end -- preview is Studio's explicitly simulated view
end

local restyles = { [spec.key("width")] = true, [spec.key("matchWidth")] = true, customSpells = true }
C.Subscribe(function(key)
    if key and (Baked(key) or restyles[key]) and initialized and Enabled() and C_Timer and C_Timer.After then
        edits = edits + 1
        local latest = edits
        editing = true
        C_Timer.After(SETTLE, function()
            if latest ~= edits then return end
            editing = false
            -- in combat this only marks the change; it is built when combat ends
            Queue()
        end)
        return
    end
    Queue()
end)
R:OnInit(function()
    if R.Experience then
        R.Experience.OnChange(function(key)
            if key ~= "preview" and initialized and Enabled() and PilotPolicy() ~= builtPolicy then Queue() end
        end)
    end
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
-- A newly learned rank joins the player's color.
R:On("SPELLS_CHANGED", function() if Enabled() and C.Get("customSpells") ~= "none" then Queue() end end)
R:On("UI_SCALE_CHANGED", function() if Enabled() then Queue() end end)
R:On("DISPLAY_SIZE_CHANGED", function() if Enabled() then Queue() end end)
if spec.gauge and R.Perf and R.Perf.Gauge then
    R.Perf.Gauge("auraweave.nativeContainers", { label = "Auraweave owned container", unit = "count", kind = "pool", read = function() return container and 1 or 0 end })
    R.Perf.Gauge("auraweave.nativeGroups", { label = "Auraweave configured groups", unit = "count", kind = "pool", read = function() return initialized and 2 or 0 end })
    R.Perf.Gauge("auraweave.pending", { label = "Auraweave configuration pending", unit = "count", kind = "state", read = function() return pending and 1 or 0 end })
    R.Perf.Gauge("auraweave.targetListener", { label = "Auraweave target listener", unit = "count", kind = "listeners", read = function() return targetListening and 1 or 0 end })
end
return N
end

Make({ field = "AuraweaveNative", unit = "target", position = "AuraweavePosition", follows = true, gauge = true,
    enabled = function() return R:Enabled("auraweave") end,
    style = function(scope) return C.Snapshot(scope) end,
    key = function(name) return name end })
local player = Make({ field = "AuraweavePlayerNative", unit = "player", position = "AuraweavePlayerPosition", lists = true,
    enabled = function() return R:Enabled("auraweave") and C.Get("playerEnabled") end,
    style = function(scope) return C.PlayerSnapshot(scope) end,
    -- The kinds of effect, their limits and filters have their own values; hidden spells and order are shared.
    key = function(name)
        if name == "sort" or name == "descending" then return name end
        return "player" .. name:sub(1, 1):upper() .. name:sub(2)
    end })
-- The one on/off switch covers both sets of bars.
local Target = R.AuraweaveNative.Refresh
R.AuraweaveNative.Refresh = function() Target(); player.Refresh() end
