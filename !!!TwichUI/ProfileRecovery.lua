-- Profile-only recovery copies and bounded identity/audit metadata.
-- Reads never initialize or repair SavedVariables.
local R = TwichUI
local V = {}
R.ProfileRecovery = V

V.VERSION = 1
V.MAX_SNAPSHOTS = 4
V.MAX_SNAPSHOT_BYTES = 128 * 1024
V.MAX_TOTAL_BYTES = 512 * 1024
V.MAX_DEPTH = 20
V.MAX_NODES = 20000
V.MAX_HISTORY = 32
V.MAX_IDENTITIES = 512

local GROUPS = { modules = true, ui = true, gear = true }
local ROOT_FIELDS = { version = true, nextID = true, snapshots = true, history = true, identities = true }
local SNAPSHOT_FIELDS = { id = true, kind = true, name = true, at = true, assignment = true, data = true, bytes = true }
local HISTORY_FIELDS = { kind = true, at = true, info = true }
local BINDING_FIELDS = { key = true, profile = true }
local INFO_FIELDS = {
    code = true, reason = true, key = true, guid = true, profile = true, from = true, to = true,
    old = true, new = true, character = true, previous = true, target = true, name = true,
    snapshot = true, snapshotID = true, schema = true, outcome = true, status = true, assigned = true, at = true,
}
local MAX_ID = 2 ^ 53 - 1

local function Plain(value)
    return not (issecretvalue and issecretvalue(value))
end

local function Finite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function Whole(value, low, high)
    return Plain(value) and Finite(value) and value % 1 == 0 and value >= low and value <= high
end

local function Text(value, limit)
    return Plain(value) and type(value) == "string" and #value > 0 and #value <= limit and not value:find("[%c|]")
end

local function PlainTable(value)
    return Plain(value) and type(value) == "table" and getmetatable(value) == nil
end

local function OnlyFields(value, fields)
    if not PlainTable(value) then return false end
    for k in pairs(value) do if not Plain(k) or not fields[k] then return false end end
    return true
end

local function ValidProfile(data)
    if not OnlyFields(data, GROUPS) then return false end
    for group in pairs(GROUPS) do if not PlainTable(data[group]) then return false end end
    return true
end

local function ValidKind(kind)
    return Text(kind, 64) and kind:match("^[%w_%-]+$") ~= nil
end

local function ValidGUID(guid)
    return Text(guid, 80) and guid:match("^Player%-%d+%-%x+$") ~= nil
end

local function ValidInfo(info)
    if not OnlyFields(info, INFO_FIELDS) then return false end
    for _, value in pairs(info) do
        if not Plain(value) then return false end
        local t = type(value)
        if t == "number" then
            if not Finite(value) then return false end
        elseif t ~= "boolean" and not Text(value, 160) then return false end
    end
    return true
end

local function ValidAssignment(value)
    return Plain(value) and (value == nil or Text(value, 160) or ValidInfo(value))
end

local function Now()
    local at = time and time() or 0
    return Whole(at, 0, MAX_ID) and at or 0
end

-- Conservative logical storage accounting. Each scalar/key/table/entry pays
-- overhead; strings reserve four bytes per byte for SavedVariables escaping.
local function Charge(state, bytes)
    state.nodes = state.nodes + 1
    state.bytes = state.bytes + bytes
    return state.nodes <= V.MAX_NODES and state.bytes <= state.limit
end

local function Walk(value, state, depth, copy)
    if depth > V.MAX_DEPTH or not Plain(value) then return false, "unsafe" end
    local t = type(value)
    if t == "string" then
        if not Charge(state, 4 * #value + 12) then return false, "limit" end
    elseif t == "number" then
        if not Finite(value) then return false, "unsafe" end
        if not Charge(state, 36) then return false, "limit" end
    elseif t == "boolean" then
        if not Charge(state, 12) then return false, "limit" end
    elseif t == "table" then
        if not PlainTable(value) or state.active[value] then return false, "unsafe" end
        if not Charge(state, 24) then return false, "limit" end
        state.active[value] = true
        local out = copy and {} or nil
        for k, v in pairs(value) do
            local kt = type(k)
            if kt ~= "string" and kt ~= "number" and kt ~= "boolean" then return false, "unsafe" end
            if not Charge(state, 12) then return false, "limit" end
            local good, why = Walk(k, state, depth + 1, false)
            if not good then return false, why end
            local ok, item = Walk(v, state, depth + 1, copy)
            if not ok then return false, item end
            if copy then out[k] = item end
        end
        state.active[value] = nil
        return true, out
    else
        return false, "unsafe"
    end
    return true, value
end

-- Includes the record's metadata and an allowance for the byte-count field.
local function Measure(snapshot, copy)
    local state = { nodes = 0, bytes = 64, limit = V.MAX_SNAPSHOT_BYTES, active = {} }
    local ok, result = Walk(snapshot, state, 0, copy)
    if not ok then return nil, result end
    return state.bytes, result
end

local function ValidArray(t, maximum)
    if not PlainTable(t) then return false end
    local n = 0
    for k in pairs(t) do
        if not Whole(k, 1, maximum) then return false end
        n = n + 1
    end
    for i = 1, n do
        local value = rawget(t, i)
        if not Plain(value) or value == nil then return false end
    end
    return true
end

local function WithoutBytes(record)
    return { id = record.id, kind = record.kind, name = record.name, at = record.at,
        assignment = record.assignment, data = record.data }
end

local function ValidSnapshot(record)
    if not OnlyFields(record, SNAPSHOT_FIELDS) or not Whole(record.id, 1, MAX_ID)
        or not ValidKind(record.kind) or not Text(record.name, 160)
        or not Whole(record.at, 0, MAX_ID) or not ValidAssignment(record.assignment)
        or not ValidProfile(record.data) or not Whole(record.bytes, 1, V.MAX_SNAPSHOT_BYTES) then return false end
    local bytes = Measure(WithoutBytes(record), false)
    return bytes == record.bytes
end

local function NewRoot()
    return { version = V.VERSION, nextID = 1, snapshots = {}, history = {}, identities = {} }
end

-- Existing malformed or newer recovery roots are never repaired in place.
-- Validate the bounded existing root before permitting any modification.
local function Root()
    local db = TwichUIDB
    if not PlainTable(db) then return nil, "unavailable" end
    if R.Persist and R.Persist.IsHeld and R.Persist.IsHeld("TwichUIDB") then return nil, "held" end
    local root = rawget(db, "profileRecovery")
    if not Plain(root) then return nil, "damaged" end
    if root == nil then return NewRoot(), nil, db end
    if not PlainTable(root) then return nil, "damaged" end
    if Whole(root.version, V.VERSION + 1, MAX_ID) then return nil, "future" end
    if not OnlyFields(root, ROOT_FIELDS) or not Plain(root.version) or root.version ~= V.VERSION
        or not Whole(root.nextID, 1, MAX_ID)
        or not ValidArray(root.snapshots, V.MAX_SNAPSHOTS)
        or not ValidArray(root.history, V.MAX_HISTORY)
        or not PlainTable(root.identities) then return nil, "damaged" end

    local total, last = 0, 0
    for _, record in ipairs(root.snapshots) do
        if not ValidSnapshot(record) or record.id <= last or record.id >= root.nextID then return nil, "damaged" end
        last = record.id
        total = total + record.bytes
        if total > V.MAX_TOTAL_BYTES then return nil, "damaged" end
    end
    for _, event in ipairs(root.history) do
        if not OnlyFields(event, HISTORY_FIELDS) or not ValidKind(event.kind)
            or not Whole(event.at, 0, MAX_ID) or not ValidInfo(event.info) then return nil, "damaged" end
    end
    local count, keys = 0, {}
    for guid, binding in pairs(root.identities) do
        count = count + 1
        if count > V.MAX_IDENTITIES or not ValidGUID(guid) or not OnlyFields(binding, BINDING_FIELDS)
            or not Text(binding.key, 160) or not Text(binding.profile, 160) or keys[binding.key] then return nil, "damaged" end
        keys[binding.key] = true
    end
    return root, nil, db
end

-- The only write publishes a fully prepared replacement.
local function Commit(db, root, field, value, nextID)
    db.profileRecovery = {
        version = V.VERSION,
        nextID = nextID or root.nextID,
        snapshots = field == "snapshots" and value or root.snapshots,
        history = field == "history" and value or root.history,
        identities = field == "identities" and value or root.identities,
    }
end

function V.Capture(kind, name, data, assignment)
    if not ValidKind(kind) or not Text(name, 160) or not ValidProfile(data) or not ValidAssignment(assignment) then
        return false, "unsafe"
    end
    local root, why, db = Root()
    if not root then return false, why end
    if root.nextID >= MAX_ID then return false, "limit" end
    local id = root.nextID
    local bytes, record = Measure({ id = id, kind = kind, name = name, at = Now(), assignment = assignment, data = data }, true)
    if not bytes then return false, record end
    record.bytes = bytes

    local snapshots, total = {}, bytes
    for _, old in ipairs(root.snapshots) do
        snapshots[#snapshots + 1] = old
        total = total + old.bytes
    end
    -- Expire only recovery captures. The actual profiles are never touched.
    while #snapshots >= V.MAX_SNAPSHOTS or total > V.MAX_TOTAL_BYTES do
        local old = table.remove(snapshots, 1)
        total = total - old.bytes
    end
    snapshots[#snapshots + 1] = record
    Commit(db, root, "snapshots", snapshots, id + 1)
    return true, id
end

local function Metadata(record)
    local assignment
    if type(record.assignment) == "table" then
        assignment = {}
        for k, value in pairs(record.assignment) do assignment[k] = value end
    else assignment = record.assignment end
    return { id = record.id, kind = record.kind, name = record.name, at = record.at,
        assignment = assignment, bytes = record.bytes }
end

-- Newest first; never expose any live snapshot table or option values.
function V.List()
    local root, why = Root()
    local list = {}
    if not root then return list, why end
    for i = #root.snapshots, 1, -1 do list[#list + 1] = Metadata(root.snapshots[i]) end
    return list
end

function V.Snapshot(id)
    if not Whole(id, 1, MAX_ID) then return nil, "unsafe" end
    local root, why = Root()
    if not root then return nil, why end
    for _, record in ipairs(root.snapshots) do
        if record.id == id then
            local bytes, out = Measure(WithoutBytes(record), true)
            if not bytes then return nil, out end
            out.bytes = bytes
            return out
        end
    end
    return nil, "missing"
end

function V.Record(kind, info)
    if not ValidKind(kind) or not ValidInfo(info) then return false, "unsafe" end
    local root, why, db = Root()
    if not root then return false, why end
    local data = {}
    for k, value in pairs(info) do data[k] = value end
    local history = {}
    local first = math.max(1, #root.history - V.MAX_HISTORY + 2)
    for i = first, #root.history do history[#history + 1] = root.history[i] end
    history[#history + 1] = { kind = kind, at = Now(), info = data }
    Commit(db, root, "history", history)
    return true
end

function V.History()
    local root, why = Root()
    local out = {}
    if not root then return out, why end
    for i = #root.history, 1, -1 do
        local record, info = root.history[i], {}
        for k, value in pairs(record.info) do info[k] = value end
        out[#out + 1] = { kind = record.kind, at = record.at, info = info }
    end
    return out
end

function V.Binding(guid)
    if not ValidGUID(guid) then return nil, "unsafe" end
    local root, why = Root()
    if not root then return nil, why end
    local binding = root.identities[guid]
    if binding then return { key = binding.key, profile = binding.profile } end
    return nil, "missing"
end

-- Associates only an explicitly resolved identity. No guessing, eviction,
-- or mutation of the canonical profile mapping.
local function BindingPlan(guid, key, profile)
    if not ValidGUID(guid) or not Text(key, 160) or not Text(profile, 160) then return nil, "unsafe" end
    local root, why, db = Root()
    if not root then return nil, why end
    local existing = root.identities[guid]
    local count = 0
    for g, binding in pairs(root.identities) do
        if g ~= guid and binding.key == key then return nil, "conflict" end
        count = count + 1
    end
    if not existing and count >= V.MAX_IDENTITIES then return nil, "limit" end
    return root, nil, db
end

-- A preflight for the canonical profile transaction. An empty recovery root
-- stays absent and validation uses the exact same checks as the commit.
function V.CanBind(guid, key, profile)
    local root, why = BindingPlan(guid, key, profile)
    return root ~= nil, why
end

function V.Bind(guid, key, profile)
    local root, why, db = BindingPlan(guid, key, profile)
    if not root then return false, why end
    local existing = root.identities[guid]
    if existing and existing.key == key and existing.profile == profile then return true end
    local identities = {}
    for g, binding in pairs(root.identities) do identities[g] = binding end
    identities[guid] = { key = key, profile = profile }
    Commit(db, root, "identities", identities)
    return true
end

-- Rename follows a successful explicit canonical profile rename. Historical
-- captures and audit records retain what was true at capture time.
function V.RenameHints(old, new)
    if not Text(old, 160) or not Text(new, 160) then return false, "unsafe" end
    local root, why, db = Root()
    if not root then return false, why end
    local identities, changed = {}, false
    for guid, binding in pairs(root.identities) do
        if binding.profile == old then
            identities[guid] = { key = binding.key, profile = new }
            changed = true
        else identities[guid] = binding end
    end
    if changed then Commit(db, root, "identities", identities) end
    return true
end

-- An explicit Forget retires its identity hint too, so a later recreated
-- character is not blocked by a deliberately removed association.
function V.ForgetHints(key)
    if not Text(key, 160) then return false, "unsafe" end
    local root, why, db = Root()
    if not root then return false, why end
    local identities = {}
    for guid, binding in pairs(root.identities) do
        if binding.key ~= key then identities[guid] = binding end
    end
    Commit(db, root, "identities", identities)
    return true
end
