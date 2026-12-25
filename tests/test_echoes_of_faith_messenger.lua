-- Divine Messenger adapters and controller against synthetic public unit frames.
-- Native aura data/render state is deliberately inaccessible. These checks prove
-- wiring, allocation and lifecycle boundaries, not native combat acceptance.
local ROOT = ROOT or "../!!!TwichUI/"
local checks = 0
local function Check(ok, why) checks = checks + 1; assert(ok, why) end
local function Load(c, file)
    local fn = assert(loadfile(ROOT .. file)); setfenv(fn, c); return fn()
end
local function Context()
    local c = setmetatable({}, { __index = _G }); c._G = c
    c.TwichUI = {}
    c.blockedTables, c.secretTables = {}, {}
    c.issecretvalue = function(v) return type(v) == "table" and rawget(v, "secret") == true end
    c.canaccesstable = function(v) return type(v) == "table" and not c.blockedTables[v] end
    c.issecrettable = function(v) return type(v) == "table" and c.secretTables[v] == true end
    return c
end

do
    local c = Context()
    local world = { raid = false, compact = false, hooks = 0 }
    c.IsInRaid = function() return world.raid end
    c.GetCVarBool = function() return world.compact end
    c.hooksecurefunc = function() world.hooks = world.hooks + 1 end
    local function Frame(unit)
        local frame = { unit = unit, scripts = {}, hookCount = 0 }
        function frame:GetObjectType() return "Button" end
        function frame:GetParent() return nil end
        function frame:IsForbidden() return false end
        function frame:GetAttribute() return self.attribute end
        function frame:CreateTexture() error("providers never draw") end
        function frame:HookScript(key, fn)
            self.hookCount = self.hookCount + 1
            local old = self.scripts[key]
            self.scripts[key] = function(...) if old then old(...) end; fn(...) end
        end
        function frame:IsShown() error("providers never inspect visibility") end
        function frame:GetAlpha() error("providers never inspect alpha") end
        return frame
    end
    Load(c, "echoes/MessengerProviders.lua")
    local P = c.TwichUI.EchoesMessengerProviders
    for _, unit in ipairs({ "player", "pet", "party1", "party4", "partypet4", "raid1", "raid40", "raidpet40" }) do
        Check(P.ValidUnit(unit), "valid group token " .. unit)
    end
    for _, unit in ipairs({ "target", "focus", "nameplate1", "party0", "party5", "raid0", "raid41", "raidpet41", "none", "" }) do
        Check(not P.ValidUnit(unit), "unsupported token " .. unit)
    end
    Check(not P.ValidUnit({ secret = true }), "secret token is rejected")
    local player, party, pet = Frame("player"), Frame("party1"), Frame("pet")
    c.PlayerFrame, c.PartyMemberFrame1, c.PetFrame = player, party, pet
    local list, provider = P.Collect()
    Check(provider == "blizzard" and #list == 3, "regular real frame shells discovered without aura scans")
    Check(P.Current(list[1]), "regular layout selected from public configuration")
    world.compact = true
    Check(not P.Current(list[1]), "regular self frame suppressed for compact layout")
    world.raid = true
    Check(not P.Current(list[1]), "regular self frame suppressed in raid")
    world.raid, world.compact = false, false
    party.attribute = "party2"
    Check(P.Unit(party) == "party2", "current public unit attribute wins over cached frame unit")
    party.attribute = { secret = true }
    Check(P.Unit(party) == nil, "secret unit attribute never falls back to an old recipient token")
    party.attribute, party.displayedUnit = nil, { secret = true }
    Check(P.Unit(party) == nil, "secret displayed token is unknown")
    party.displayedUnit = nil
    local observed, global = 0, 0
    P.Subscribe(function() global = global + 1 end)
    local watch = function() observed = observed + 1 end
    P.Watch(party, watch); P.Watch(party, watch); P.Collect()
    Check(party.hookCount == 2, "layout/unit hooks installed once per provider shell")
    party.scripts.OnAttributeChanged(party, "unit")
    Check(observed == 1 and global == 1, "public rebinding notifies each subscriber once")
    party.scripts.OnAttributeChanged(party, "unrelated")
    Check(observed == 1, "unrelated attributes cause no recipient rebind")
    local eui, parked = Frame("party1"), Frame()
    c.ERFPartyHeader = { eui, parked }
    c.ERFPartySelfButton = eui
    c.ERFFlatHeader = { eui }
    list, provider = P.Collect()
    Check(provider == "ellesmere" and #list == 2, "actual EUI frame shells take priority and duplicate frame references deduplicate")
    Check(list[2].unit == "none", "parked secure shell is collected before first combat assignment")
    Check(P.Current(list[1]), "EUI native header parent selects its layout")
    for _, record in ipairs(list) do Check(record.frame ~= player and record.frame ~= party, "EUI selection does not add default duplicate frames") end
    eui.attribute = "party3"
    Check(P.Unit(eui) == "party3", "recycled frame resolves current public binding")
    local opaque = setmetatable({}, { __index = function() error("unreadable external table traversed") end })
    c.blockedTables[opaque] = true
    c.ERFPartyHeader, c.ERFPartySelfButton, c.ERFFlatHeader = opaque, nil, nil
    c.EllesmereUI = opaque
    local ok, readable = pcall(P.Collect)
    Check(ok and #readable == 3, "opaque external addon namespace and frame collection are not indexed or traversed")
    c.blockedTables[opaque] = nil; c.secretTables[opaque] = true
    ok, readable = pcall(P.Collect)
    Check(ok and #readable == 3, "secret external table is rejected before frame collection traversal")
end

local function Controller(options)
    options = options or {}
    local c = Context()
    local w = { combat = false, enabled = true, available = true, raid = false,
        created = 0, containers = {}, records = {}, collected = 0, errors = {},
        applied = 0, layouts = 0, suspended = 0, events = {}, notifications = {} }
    local R = c.TwichUI
    R.PATH, R.Profiles = "P\\", {}
    function R:On(event, fn) w.events[event] = fn end
    function R:OnInit(fn) w.init = fn end
    function R.Fault(area, err) w.errors[#w.errors + 1] = area .. ": " .. tostring(err) end
    function R.Print() end
    R.Echoes = { Enabled = function() return w.enabled end, Available = function() return w.available end }
    c.TwichUIDB = { modules = {}, ui = {} }
    c.InCombatLockdown = function() return w.combat end
    c.IsInRaid = function() return w.raid end
    c.C_Secrets = { ShouldAurasBeSecret = function() return w.restricted == true end }
    c.C_Timer = setmetatable({}, { __index = function() error("messenger must not poll or schedule aura scans") end })
    c.C_UnitAuras = setmetatable({}, { __index = function() error("native recipient renderer must not scan aura data") end })
    local function OOC() assert(not w.combat, "combat created objects or changed layout/art/visibility") end
    local function Frame(parent, kind)
        local f = { parent = parent, kind = kind, scripts = {}, shown = false }
        function f:SetSize(x, y) OOC(); self.width, self.height = x, y end
        function f:SetPoint(...) OOC(); self.point = { ... } end
        function f:ClearAllPoints() OOC(); self.point = nil end
        function f:SetFrameLevel(level) OOC(); self.level = level end
        function f:SetFrameStrata(strata) OOC(); self.strata = strata end
        function f:EnableMouse(on) OOC(); self.mouse = on end
        function f:Show() OOC(); self.shown = true end
        function f:Hide() OOC(); self.shown = false end
        function f:GetFrameLevel() return 5 end
        function f:GetEffectiveScale() return 1 end
        function f:SetAlpha(alpha) OOC(); self.alpha = alpha end
        function f:SetText(text) self.text = text end
        function f:SetApplicationCount(text, config) self.count, self.countConfig = text, config end
        function f:CreateFontString() OOC(); return Frame(self, "FontString") end
        function f:CreateTexture() OOC(); return Frame(self, "Texture") end
        function f:SetAllPoints() OOC() end
        function f:SetColorTexture() OOC() end
        function f:IsShown() error("must never inspect native render visibility") end
        function f:GetAlpha() error("must never inspect native render alpha") end
        function f:GetScript() error("must never extract native callbacks") end
        return f
    end
    c.UIParent = Frame()
    c.CreateFrame = function(kind, name, parent, template)
        OOC(); w.created = w.created + 1
        if kind == "AuraContainer" and options.unsupported then error("AuraContainer unavailable") end
        local f = Frame(parent, kind)
        if kind == "AuraContainer" then
            f.template, f.slotFlags, f.slots = template, {}, {}
            function f:SetUnit(unit) self.unit = unit; self.rebinds = (self.rebinds or 0) + 1 end
            function f:SetEnabled(on) self.enabled = on end
            function f:SetAuraSlotEnabled(key, on) self.slotFlags[key] = on end
            function f:AddAuraSlot(key, filter, config)
                OOC(); assert(not self.slots[key], "duplicate native aura slot")
                local button = Frame(self, "CustomAuraButton")
                self.slots[key] = { filter = filter, config = config, button = button }
                config.initializeFrame(button)
                return button
            end
            w.containers[#w.containers + 1] = f
        end
        return f
    end
    local P = {}
    R.EchoesMessengerProviders = P
    function P.Collect() OOC(); w.collected = w.collected + 1; return w.records, "fixture" end
    function P.Current(record) return record.frame.current ~= false end
    function P.Unit(frame) return frame.unit end
    function P.Subscribe(fn) w.notifications[#w.notifications + 1] = fn end
    function P.Watch() end
    function w.Notify(frame) for _, fn in ipairs(w.notifications) do fn(frame) end end
    local A = {}
    R.EchoesMessengerArt = A
    function A.Ppu() return 1 end
    function A.Build(button, opts) OOC(); return { button = button, preview = opts.preview, capabilities = { ambient = true, arrival = true } } end
    function A.Apply() OOC(); assert(not w.restricted, "restricted aura art must remain untouched"); w.applied = w.applied + 1; return true end
    function A.Layout() OOC(); assert(not w.restricted, "restricted aura layout must remain untouched"); w.layouts = w.layouts + 1 end
    function A.Suspend(art) assert(art.preview or not w.combat, "do not manipulate adopted live animations in combat"); w.suspended = w.suspended + 1 end
    function A.PreviewArrival() end
    function w.Record(unit, kind)
        local frame = Frame(nil, "UnitFrame"); frame.unit = unit
        local record = { frame = frame, unit = unit or "none", kind = kind or "party", provider = "fixture" }
        w.records[#w.records + 1] = record
        return frame
    end
    Load(c, "echoes/Spell.lua"); Load(c, "echoes/Config.lua"); R.EchoesConfig.SPRITE_PAUSED = options.paused == true
    Load(c, "echoes/Messenger.lua")
    return c, w, R.EchoesMessenger, R.EchoesConfig
end

do
    -- the temporary pause: a saved "on" starts nothing
    local _, w, M, C = Controller({ paused = true })
    w.Record("party1")
    C.Set("messengerEnabled", true)
    M.Refresh(); if w.init then w.init() end
    Check(M.Preview(true) == false and w.created == 0 and w.collected == 0, "paused sprite creates and discovers nothing")
    Check(next(w.events) == nil and #w.notifications == 0, "paused sprite listens to nothing")
    Check(C.Get("messengerEnabled") == true, "the saved choice is kept")
end

do
    local c, w, M, C = Controller()
    local active, parked = w.Record("party1"), w.Record()
    Check(#w.containers == 0, "disabled feature has no native aura allocations")
    w.combat = true; C.Set("messengerEnabled", true)
    Check(M.Diagnostics().pending and #w.containers == 0 and #w.errors == 0, "first enable during combat waits for safe construction")
    w.combat = false; M.Refresh()
    local first, dormant = M.Entries()[active], M.Entries()[parked]
    Check(M.Diagnostics().status == "ready" and #w.containers == 2 and #w.errors == 0, "out of combat prepares real and parked unit-frame shells")
    Check(first.host.parent == active and first.host.mouse == false and first.container.mouse == false, "overlay follows actual provider frame and never intercepts input")
    local slot = first.container.slots.messenger
    Check(first.container.template == "CustomAuraContainerTemplate" and slot.filter == "HELPFUL|PLAYER", "native own-helpful-aura container contract")
    local ids = slot.config.candidateFilters.includeSpellIDs
    Check(ids[401877] == true and ids[1240848] == true and ids[1240849] == true
        and ids[41635] == nil and ids[1240826] == nil and ids[1240827] == nil and ids[1240828] == nil,
        "source-supported buff ranks are native candidates; cast ranks and old candidates excluded")
    Check(slot.button.count == first.count and slot.button.countConfig.minDisplayCount == 1, "remaining charges supplied directly to native count region")
    Check(dormant.host.shown and not dormant.bound and not dormant.container.slotFlags.messenger, "parked shell stays ready while its empty native slot is disabled")
    local existingCollected, existingLayouts, existingCreated = w.collected, w.layouts, w.created
    w.Notify(active)
    Check(w.collected == existingCollected and w.layouts == existingLayouts + 1 and w.created == existingCreated,
        "known provider frame notification lays out only that entry without full discovery or allocations")
    local created, collected, layouts = w.created, w.collected, w.layouts
    w.combat = true; parked.unit = "party2"; w.Notify()
    Check(dormant.bound and dormant.container.unit == "party2" and dormant.container.slotFlags.messenger, "first combat recipient frame assignment binds through native public unit setter")
    Check(w.created == created and w.collected == collected and w.layouts == layouts and #w.errors == 0, "combat assignment creates no objects and changes no layout or art")
    C.Set("messengerParty", false); active.unit = "party3"; w.Notify()
    Check(not first.bound and not first.container.slotFlags.messenger, "disabled party visibility clears native assignment during combat")
    C.Set("messengerParty", true)
    Check(first.bound and first.container.unit == "party3", "re-enable uses latest frame token after rebinding while suppressed")
    active.unit = nil; w.Notify()
    Check(not first.bound and not first.container.slotFlags.messenger, "unknown current token clears slot instead of falling back to previous recipient binding")
    active.unit = "party3"; w.Notify()
    C.Set("messengerEnabled", false)
    Check(not first.container.slotFlags.messenger and not dormant.container.slotFlags.messenger and M.Diagnostics().status == "off" and #w.errors == 0, "combat disable clears native slots without inspecting or manipulating adopted render state")
    C.Set("messengerEnabled", true); C.Set("messengerSize", 36)
    Check(w.created == created and w.layouts == layouts and M.Diagnostics().pending, "combat appearance change remains deferred")
    w.combat = false; M.Refresh()
    Check(first.host.width == 36 and w.applied == 2 and w.created == created, "deferred appearance updates reuse existing renderers")
    local before = w.created
    w.records = { w.records[2] }; M.Refresh()
    Check(not first.bound and not first.container.slotFlags.messenger and not first.host.shown, "removed frame clears assignment and hides safe overlay")
    w.records[#w.records + 1] = { frame = active, unit = active.unit, kind = "party", provider = "fixture" }; M.Refresh()
    Check(first.bound and w.created == before, "returning provider frame reuses the retained slot")
    local d = M.Diagnostics()
    Check(d.entries == 2 and d.bound == 2 and d.flight == false and d.units == nil and d.recipient == nil and #w.errors == 0,
        "diagnostics count configuration only, with no inferred recipient information")
    Check(w.events.UNIT_AURA == nil and w.events.PLAYER_REGEN_ENABLED ~= nil, "native engine alone owns aura events; controller listens to lifecycle events")
    w.enabled = false; M.Refresh()
    Check(M.Diagnostics().status == "off" and not first.container.enabled, "Echoes master disable suspends messenger independently of settings UI")
end

do
    local _, w, M, C = Controller()
    w.Record("party1"); C.Set("messengerEnabled", true)
    local allocated, layouts, applied = w.created, w.layouts, w.applied
    w.restricted = true; C.Set("messengerSize", 32)
    Check(M.Diagnostics().pending and w.created == allocated and w.layouts == layouts and w.applied == applied and #w.errors == 0,
        "aura restrictions outside combat defer adopted art and layout without disrupting native binding")
    w.restricted = false; w.events.ADDON_RESTRICTION_STATE_CHANGED()
    Check(not M.Diagnostics().pending and w.applied == applied + 1, "restriction end applies queued appearance through existing renderer")
end

do
    local _, w, M, C = Controller()
    local frame = w.Record("party1")
    C.Set("messengerEnabled", true)
    local entry = M.Entries()[frame]
    local originalSize, objects = entry.host.width, w.created
    local outside = {
        LEFT = { "RIGHT", "LEFT", -3, 0 }, RIGHT = { "LEFT", "RIGHT", 3, 0 },
        TOP = { "BOTTOM", "TOP", 0, 3 }, BOTTOM = { "TOP", "BOTTOM", 0, -3 },
    }
    for side, expected in pairs(outside) do
        C.Set("messengerSide", side)
        local point = entry.host.point
        Check(point[1] == expected[1] and point[2] == frame and point[3] == expected[2]
            and point[4] == expected[3] and point[5] == expected[4],
            "legacy outside placement retains its own edge, gap and frame target: " .. side)
    end
    C.Set("messengerSide", "RIGHT"); C.Set("messengerPlacement", "overlay")
    C.Set("messengerX", 8); C.Set("messengerY", -5)
    for _, anchor in ipairs({ "CENTER", "LEFT", "RIGHT", "TOP", "BOTTOM", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        C.Set("messengerPoint", anchor)
        local point = entry.host.point
        Check(point[1] == anchor and point[2] == frame and point[3] == anchor and point[4] == 8 and point[5] == -5,
            "live recipient host applies overlay anchor and configured offsets: " .. anchor)
    end
    Check(C.Get("messengerSide") == "RIGHT" and entry.host.width == originalSize and w.created == objects,
        "changing overlay anchor preserves saved outside side and renderer size without allocations")
    local position, layouts = entry.host.point, w.layouts
    w.combat = true
    C.Set("messengerPoint", "BOTTOMLEFT"); C.Set("messengerX", -11); C.Set("messengerY", 13)
    Check(entry.host.point == position and w.layouts == layouts and w.created == objects and M.Diagnostics().pending and #w.errors == 0,
        "overlay anchor and offsets defer during combat without changing protected-relative layout")
    w.combat = false; w.events.PLAYER_REGEN_ENABLED()
    local point = entry.host.point
    Check(point[1] == "BOTTOMLEFT" and point[3] == "BOTTOMLEFT" and point[4] == -11 and point[5] == 13 and w.created == objects,
        "combat end applies last saved overlay geometry through reused live recipient host")
    C.Set("messengerPlacement", "outside")
    point = entry.host.point
    Check(point[1] == "LEFT" and point[3] == "RIGHT" and point[4] == -8 and point[5] == 13,
        "returning outside restores previous side while retaining independent offsets")
end

do
    local _, w, M, C = Controller({ unsupported = true })
    w.Record("party1"); C.Set("messengerEnabled", true)
    local allocated = w.created
    M.Refresh(); M.Refresh()
    Check(M.Diagnostics().status == "unsupported" and M.Diagnostics().failed == 1 and w.created == allocated and #w.errors == 0,
        "unsupported native API retains one failed setup without repeated allocations or uncaught errors")
    Check(M.Diagnostics().reason:find("AuraContainer unavailable", 1, true) ~= nil,
        "setup diagnostics retain the native failure rather than a provider label")
end

do
    local _, w, M, C = Controller()
    w.raid = true; C.Set("messengerRaid", true)
    for i = 1, 40 do w.Record("raid" .. i, "raid") end
    C.Set("messengerEnabled", true)
    local allocated = w.created
    for _ = 1, 8 do w.Notify() end
    Check(M.Diagnostics().bound == 40 and #w.containers == 40 and w.created == allocated, "representative raid reuses one native slot per real unit-frame shell across layout notifications")
    local oneEach = true
    for _, native in ipairs(w.containers) do
        local count = 0; for _ in pairs(native.slots) do count = count + 1 end
        if count ~= 1 then oneEach = false end
    end
    Check(oneEach, "every raid recipient renderer has exactly one native slot")
end

print("ECHOES MESSENGER TESTS PASSED (" .. checks .. " checks)")
