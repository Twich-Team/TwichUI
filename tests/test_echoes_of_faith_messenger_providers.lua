-- Original source-shaped frame fixtures. No native combat/taint certification.
local root = ROOT or '../!!!TwichUI/'
local checks = 0
local function check(value, why) checks = checks + 1; assert(value, why) end
local function Client()
    local c = { raid = false, compact = false, hookCount = 0, created = 0 }
    setmetatable(c, { __index = _G }); c._G = c
    c.TwichUI = {}
    local inaccessible, secretContents = {}, {}
    c.issecretvalue = function(v) return type(v) == 'table' and rawget(v, 'secret') == true end
    c.canaccesstable = function(v) return inaccessible[v] ~= true end
    c.issecrettable = function(v) return secretContents[v] == true end
    c.Block = function(v) inaccessible[v] = true; return v end
    c.SecretContents = function(v) secretContents[v] = true; return v end
    function c.Opaque()
        return c.Block(setmetatable({}, { __index = function() error('inaccessible external table indexed') end }))
    end
    c.pairs = function(v)
        assert(not inaccessible[v] and not secretContents[v], 'opaque external table must not be iterated')
        return pairs(v)
    end
    c.ipairs = function(v)
        assert(not inaccessible[v] and not secretContents[v], 'opaque external list must not be iterated')
        return ipairs(v)
    end
    c.IsInRaid = function() return c.raid end
    c.EditModeManagerFrame = { UseRaidStylePartyFrames = function() return c.compact end }
    c.CreateFrame = function() c.created = c.created + 1; error('adapter must not create frames') end
    c.hooksecurefunc = function(object, method, after)
        c.hookCount = c.hookCount + 1
        local before = object[method]
        object[method] = function(...) before(...); after(...) end
    end
    function c.Frame(unit)
        local frame = { attribute = unit, scripts = {}, hookCount = 0 }
        function frame:GetObjectType() return 'Button' end
        function frame:GetParent() return c.UIParent end
        function frame:GetAttribute() return self.attribute end
        function frame:IsForbidden() return self.forbidden or false end
        function frame:CreateTexture() error('read-only adapter') end
        function frame:HookScript(script, fn)
            self.hookCount = self.hookCount + 1
            self.scripts[script] = self.scripts[script] or {}
            table.insert(self.scripts[script], fn)
        end
        function frame:Emit(script, ...)
            for _, fn in ipairs(self.scripts[script] or {}) do fn(self, ...) end
        end
        function frame:IsShown() error('must not inspect visibility') end
        function frame:IsVisible() error('must not inspect visibility') end
        function frame:GetAlpha() error('must not inspect alpha') end
        function frame:SetAttribute() error('must not write protected attributes') end
        function frame:SetPoint() error('must not write provider layout') end
        function frame:SetSize() error('must not write provider layout') end
        return frame
    end
    local fn = assert(loadfile(root .. 'echoes/MessengerProviders.lua')); setfenv(fn, c); fn()
    return c, c.TwichUI.EchoesMessengerProviders
end

local function Record(records, frame)
    for _, record in ipairs(records) do if record.frame == frame then return record end end
end

-- Default layouts coexist as dormant shells. Public layout settings choose one
-- player frame; no visibility probe guesses whether a prayer is present.
do
    local c, P = Client()
    c.PlayerFrame = c.Frame('player'); c.PetFrame = c.Frame('pet')
    c.PartyFrame = { MemberFrame1 = c.Frame('party1') }
    c.PartyFrame.MemberFrame1.PetFrame = c.Frame('partypet1')
    c.CompactPartyFrame = { memberUnitFrames = { c.Frame('player'), c.Frame('party1') }, petUnitFrames = { c.Frame('pet') } }
    local raid, parked, pet, target, flagged = c.Frame('raid1'), c.Frame(), c.Frame('raidpet1'), c.Frame('raid1target'), c.Frame('raid1')
    c.CompactRaidFrameContainer = { frameReservations = {
        raid = { reservations = { ['opaque-unit-key'] = raid }, unusedFrames = { parked } },
        pet = { reservations = { pet = pet }, unusedFrames = {} },
        target = { reservations = { target = target } }, flagged = { reservations = { flagged = flagged } },
    } }
    local records, status = P.Collect()
    check(status == 'blizzard', 'default provider detected')
    check(#records == 10, 'regular, compact and dormant raid shells discovered')
    check(Record(records, parked).unit == 'none', 'dormant shell initialized without guessing')
    check(not Record(records, target) and not Record(records, flagged), 'targets and duplicate main tanks excluded')
    check(P.Current(Record(records, c.PlayerFrame)), 'regular self active by public setting')
    check(not P.Current(Record(records, c.CompactPartyFrame.memberUnitFrames[1])), 'compact self not duplicated')
    c.compact = true
    check(not P.Current(Record(records, c.PlayerFrame)), 'regular self suppressed in compact mode')
    check(P.Current(Record(records, c.CompactPartyFrame.memberUnitFrames[1])), 'compact self used')
    c.raid = true
    check(not P.Current(Record(records, c.CompactPartyFrame.memberUnitFrames[1])), 'party self suppressed in raid')
    check(P.Current(Record(records, raid)), 'raid shell enabled by public group context')
    c.raid = false; c.EditModeManagerFrame = nil
    check(not P.Current(Record(records, c.PlayerFrame)), 'missing layout capability suppresses guessed self placement')
    c.GetCVarBool = function(name) check(name == 'useCompactPartyFrames', 'only public party layout CVar read'); return false end
    check(P.Current(Record(records, c.PlayerFrame)), 'public legacy layout setting supports regular fallback')
    check(c.created == 0, 'discovery allocates no game objects')
end

-- EUI headers take precedence; collect parked shells for first assignments in
-- combat. Native parent visibility handles mutually exclusive EUI layouts.
do
    local c, P = Client()
    c.PlayerFrame = c.Frame('player')
    local member, parked, self = c.Frame('party1'), c.Frame(), c.Frame('player')
    c.ERFPartyHeader = { member, parked }; c.ERFPartySelfButton = self
    c.ERFPartyRaidSelfButton = c.Frame('player') -- deliberately excluded duplicate
    c.ERFGroupHeader1 = { c.Frame('raid1') }
    c.ERFFlatHeader = { c.Frame('raid1') }
    local pet, ownerPet = c.Frame('raidpet1'), c.Frame('partypet1')
    c.EllesmereUI = { _ModuleNS = { EllesmereUIRaidFrames = { _PF = { buttons = { pet }, ownerButtons = { ownerPet } } } } }
    local records, status = P.Collect()
    check(status == 'ellesmere' and #records == 7, 'source-known EUI headers and pets found')
    check(not Record(records, c.PlayerFrame), 'default provider excluded when EUI owns group frames')
    check(not Record(records, c.ERFPartyRaidSelfButton), 'EUI raid self duplicate excluded')
    check(Record(records, parked).unit == 'none', 'unassigned EUI shell collected')
    check(Record(records, pet).kind == 'pet' and Record(records, ownerPet).kind == 'pet', 'both native pet layouts recognized')
    local count, unit = 0
    local unsubscribe = P.Subscribe(function(frame) count = count + 1; unit = P.Unit(frame) end)
    parked.attribute = 'party2'; parked:Emit('OnAttributeChanged', 'unit')
    check(count == 1 and unit == 'party2', 'public reassignment immediately reported')
    parked:Emit('OnAttributeChanged', 'irrelevant')
    check(count == 1, 'unrelated attribute ignored')
    local watch = 0
    local watcher = function(frame) check(frame == member, 'watch belongs to requested frame'); watch = watch + 1 end
    P.Watch(member, watcher); P.Watch(member, watcher)
    member:Emit('OnSizeChanged')
    check(watch == 1, 'watch registration deduplicated')
    unsubscribe(); parked:Emit('OnAttributeChanged', 'unit')
    check(count == 2, 'global listener unsubscribed') -- size callback counted before unsubscribe
    local before = member.hookCount
    for i = 1, 20 do P.Collect() end
    check(member.hookCount == before, 'repeated refresh does not multiply frame hooks')
    check(c.created == 0, 'EUI adapter never allocates game frames')
end

-- Secret/forbidden references and non-group unit tokens are never compared or
-- used as recipient bindings. Public regular/vehicle fields are a safe fallback.
do
    local c, P = Client()
    for _, token in ipairs({ 'player', 'pet', 'party1', 'party4', 'partypet4', 'raid1', 'raid40', 'raidpet40' }) do
        check(P.ValidUnit(token), 'valid group token: ' .. token)
    end
    for _, token in ipairs({ 'target', 'focus', 'nameplate1', 'party0', 'party5', 'raid0', 'raid41', 'party01', 'raid01', 'raid1target', 'none', '' }) do
        check(not P.ValidUnit(token), 'reject nongroup token: ' .. token)
    end
    local secret = { secret = true }
    check(not P.ValidUnit(secret), 'secret token rejected before string operations')
    local frame = c.Frame(secret); frame.unit = 'party1'
    check(P.Unit(frame) == nil, 'secret attribute never replaced with cached token')
    frame.attribute = nil; frame.displayedUnit = secret
    check(P.Unit(frame) == nil, 'secret displayed unit never replaced with old unit')
    frame.displayedUnit = 'partypet1'
    check(P.Unit(frame) == 'partypet1', 'public displayed vehicle token accepted')
    frame.forbidden = true; c.ERFPartyHeader = { frame }
    local records, status = P.Collect()
    check(#records == 0 and status == 'unsupported', 'forbidden provider ignored gracefully')
    check(c.created == 0, 'unsupported discovery has no side effects')
end

-- Native/provider tables can be opaque to tainted code even though the table
-- reference itself is not a secret. No indexing, iteration or fallback through
-- an opaque namespace/pool is attempted. Public unrelated frames remain useful.
do
    local fixtures = {
        function(c, opaque) c.ERFPartyHeader = opaque end,
        function(c, opaque) c.EllesmereUI = opaque end,
        function(c, opaque) c.EllesmereUI = { _ModuleNS = opaque } end,
        function(c, opaque) c.EllesmereUI = { _ModuleNS = { EllesmereUIRaidFrames = opaque } } end,
        function(c, opaque) c.EllesmereUI = { _ModuleNS = { EllesmereUIRaidFrames = { _PF = opaque } } } end,
        function(c, opaque) c.EllesmereUI = { _ModuleNS = { EllesmereUIRaidFrames = { _PF = { buttons = opaque, ownerButtons = opaque } } } } end,
        function(c, opaque) c.PartyFrame = opaque end,
        function(c, opaque) c.CompactPartyFrame = opaque end,
        function(c, opaque) c.CompactPartyFrame = { memberUnitFrames = opaque, petUnitFrames = opaque } end,
        function(c, opaque) c.CompactRaidGroup1 = opaque end,
        function(c, opaque) c.CompactRaidGroup1 = { memberUnitFrames = opaque } end,
        function(c, opaque) c.CompactRaidFrameContainer = opaque end,
        function(c, opaque) c.CompactRaidFrameContainer = { frameReservations = opaque } end,
        function(c, opaque) c.CompactRaidFrameContainer = { frameReservations = { raid = opaque, pet = opaque } } end,
        function(c, opaque) c.CompactRaidFrameContainer = { frameReservations = { raid = { reservations = opaque, unusedFrames = opaque } } } end,
        function(c, opaque) c.PartyFrame = { MemberFrame1 = opaque } end,
    }
    for i, install in ipairs(fixtures) do
        local c, P = Client()
        c.PlayerFrame = c.Frame('player')
        local opaque = c.Opaque()
        check(c.issecretvalue(opaque) == false and c.canaccesstable(opaque) == false,
            'fixture models nonsecret reference with inaccessible contents ' .. i)
        install(c, opaque)
        local records, status = P.Collect()
        check(#records == 1 and records[1].frame == c.PlayerFrame and status == 'blizzard',
            'opaque provider data skipped while public player frame works ' .. i)
    end
end

-- Table-content secrecy is distinct from value secrecy. API refusals or
-- missing access capabilities are unsupported rather than permission to probe.
do
    local c, P = Client()
    local frame = c.Frame('party1')
    c.ERFPartyHeader = { frame }
    c.SecretContents(c.ERFPartyHeader)
    check(c.issecretvalue(c.ERFPartyHeader) == false and c.canaccesstable(c.ERFPartyHeader) == true,
        'secret-content fixture retains plain accessible reference')
    local records = P.Collect()
    check(#records == 0, 'content-secret list never indexed even when access API permits it')
    c.ERFPartyHeader = { frame }
    c.canaccesstable = false
    records = P.Collect()
    check(#records == 1 and records[1].frame == frame, 'issecrettable fallback supports ordinary public frame tables')
    c.issecrettable = false
    records = P.Collect()
    check(#records == 0, 'missing both access capabilities fails closed')
    c.canaccesstable = function() error('API refused') end
    records = P.Collect()
    check(#records == 0, 'refused table access capability fails closed')
end

-- A frame becoming inaccessible after discovery loses its public binding;
-- another readable field is not used to recover information from that frame.
do
    local c, P = Client()
    local frame = c.Frame('party1')
    c.ERFPartyHeader = { frame }
    local records = P.Collect()
    check(#records == 1 and P.Unit(frame) == 'party1', 'public frame metadata and scripts remain supported')
    local calls = 0
    P.Watch(frame, function() calls = calls + 1 end)
    frame.attribute = 'party2'; frame:Emit('OnAttributeChanged', 'unit')
    check(calls == 1 and P.Unit(frame) == 'party2', 'readable frame scripts still report public reassignment')
    c.Block(frame)
    check(P.Unit(frame) == nil and not P.Current(records[1]), 'inaccessible frame yields unknown binding and inactive layout')
    local before = frame.hookCount
    P.Watch(frame, function() error('must not subscribe to inaccessible frame') end)
    check(frame.hookCount == before, 'inaccessible frame metadata/scripts are not touched')
end

-- Representative raid discovery remains bounded and stable across repeats.
do
    local c, P = Client()
    c.ERFFlatHeader = {}
    for i = 1, 40 do c.ERFFlatHeader[i] = c.Frame('raid' .. i) end
    local records = P.Collect()
    check(#records == 40, '40-player flat raid discovered without aura scans')
    local hookCount = 0
    for _, frame in ipairs(c.ERFFlatHeader) do hookCount = hookCount + frame.hookCount end
    for i = 1, 100 do P.Collect() end
    local after = 0
    for _, frame in ipairs(c.ERFFlatHeader) do after = after + frame.hookCount end
    check(after == hookCount and after == 80, 'raid retains exactly two public hooks per frame')
end

print('ECHOES MESSENGER PROVIDERS TESTS PASSED (' .. checks .. ' source-shaped fixture checks; no live client).')
