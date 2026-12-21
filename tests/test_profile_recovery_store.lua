-- Synthetic profile-only captures, retention, metadata and GUID bindings.
-- This test never opens or reads a real SavedVariables file.
local client = setmetatable({
    TwichUI = {},
    TwichUIDB = { profiles = { Existing = { ui = { old = true } } }, profileKeys = { ["Example - Realm"] = "Existing" } },
    time = function() return 12345 end,
}, { __index = _G })
local chunk = assert(loadfile(ROOT .. "ProfileRecovery.lua"))
setfenv(chunk, client)
chunk()
local V = assert(client.TwichUI.ProfileRecovery)

assert(#V.List() == 0 and #V.History() == 0 and not V.Binding("Player-1-A"))
assert(client.TwichUIDB.profileRecovery == nil, "read operations must not initialize SavedVariables")

local profile = {
    modules = { enabled = false, disabled = true },
    ui = { empty = "", zero = 0, none = {}, unknown = { future = { [false] = "false key", [7] = false } } },
    gear = { option = false },
}
local assignment = { key = "Example - Realm", previous = "Existing", profile = "New", code = "test" }
local shared = { selected = false }
profile.ui.first, profile.ui.second = shared, shared
local ok, id = V.Capture("reset", "Existing", profile, assignment)
assert(ok and id == 1)
profile.modules.enabled = true
profile.ui.unknown.future[7] = true
shared.selected, assignment.profile = true, "Changed"
local snapshot = assert(V.Snapshot(id))
assert(snapshot.data.modules.enabled == false and snapshot.data.ui.zero == 0 and snapshot.data.ui.empty == "")
assert(next(snapshot.data.ui.none) == nil and snapshot.data.ui.unknown.future[7] == false)
assert(snapshot.data.ui.unknown.future[false] == "false key" and snapshot.data.gear.option == false)
assert(snapshot.data.ui.first.selected == false and snapshot.data.ui.second.selected == false)
assert(snapshot.data.ui.first ~= snapshot.data.ui.second, "copy must not retain mutable aliases")
assert(snapshot.assignment.profile == "New")
snapshot.data.modules.enabled = true
snapshot.assignment.profile = "changed"
local meta = V.List()[1]
assert(meta.id == id and meta.kind == "reset" and meta.name == "Existing" and meta.at == 12345)
assert(meta.data == nil and meta.assignment.profile == "New")
meta.assignment.profile = "changed"
assert(V.Snapshot(id).data.modules.enabled == false and V.Snapshot(id).assignment.profile == "New")

-- Unsafe values, cycles, nonplain tables, large and very deep values must
-- refuse without changing even the recovery table identity or prior contents.
local root = client.TwichUIDB.profileRecovery
local function Refused(data, assignmentValue)
    local success = V.Capture("reset", "Existing", data, assignmentValue)
    assert(not success and client.TwichUIDB.profileRecovery == root)
    assert(#V.List() == 1 and V.Snapshot(id).data.modules.enabled == false)
end
local cycle = {}; cycle.self = cycle
local unsafe = { modules = {}, ui = { cycle = cycle }, gear = {} }
Refused(unsafe)
Refused({ modules = {}, ui = { f = function() end }, gear = {} })
Refused({ modules = {}, ui = { [function() end] = true }, gear = {} })
Refused({ modules = {}, ui = setmetatable({}, {}), gear = {} })
Refused({ modules = {}, ui = { n = math.huge }, gear = {} })
Refused({ modules = {}, ui = { n = 0 / 0 }, gear = {} })
Refused({ modules = {}, ui = { huge = string.rep("x", V.MAX_SNAPSHOT_BYTES) }, gear = {} })
Refused({ modules = {}, ui = {}, gear = {}, unrelated = {} })
Refused({ modules = {}, ui = {}, gear = {} }, { settings = { arbitrary = true } })
local deep = {}; local cursor = deep
for _ = 1, V.MAX_DEPTH + 2 do cursor.next = {}; cursor = cursor.next end
Refused({ modules = {}, ui = deep, gear = {} })
local wide = {}
for i = 1, V.MAX_NODES + 1 do wide[i] = i end
Refused({ modules = {}, ui = wide, gear = {} })
assert(not V.Record("map", { key = "Example - Realm", values = {} }) and client.TwichUIDB.profileRecovery == root)

for i = 2, V.MAX_SNAPSHOTS + 1 do
    local success, nextID = V.Capture("copy", "Existing", profile)
    assert(success and nextID == i)
end
local list = V.List()
assert(#list == V.MAX_SNAPSHOTS and list[1].id == V.MAX_SNAPSHOTS + 1 and not V.Snapshot(1))
local bytes = 0
for _, item in ipairs(list) do
    assert(item.data == nil and item.bytes <= V.MAX_SNAPSHOT_BYTES)
    bytes = bytes + item.bytes
end
assert(bytes <= V.MAX_TOTAL_BYTES)
assert(client.TwichUIDB.profiles.Existing.ui.old and client.TwichUIDB.profileKeys["Example - Realm"] == "Existing",
    "retention must never delete or reassign actual profiles")

-- Audit/history contains only compact metadata; returned entries do not
-- alias the original or accept arbitrary options as metadata.
for i = 1, V.MAX_HISTORY + 1 do
    assert(V.Record("assignment", { key = "Example - Realm", profile = "Existing", schema = i, assigned = false }))
end
assert(#V.History() == V.MAX_HISTORY and V.History()[1].info.schema == V.MAX_HISTORY + 1)
assert(V.History()[1].info.assigned == false and V.History()[V.MAX_HISTORY].info.schema == 2)
local history = V.History()
history[1].info.profile = "changed"
assert(V.History()[1].info.profile == "Existing")

-- Identity hints do not write the canonical profile mapping or manufacture
-- a name-only binding. A conflicting GUID or exhausted limit is refused.
client.TwichUIDB.profileRecovery = nil
assert(not V.CanBind("Example", "Example - Realm", "Existing"))
assert(not V.Bind("Example", "Example - Realm", "Existing"))
assert(V.CanBind("Player-1-A", "Example - Realm", "Existing"))
assert(client.TwichUIDB.profileRecovery == nil, "preflight cannot initialize the recovery store")
assert(V.Bind("Player-1-A", "Example - Realm", "Existing"))
local binding = assert(V.Binding("Player-1-A"))
binding.profile = "changed"
assert(V.Binding("Player-1-A").profile == "Existing")
local boundRoot = client.TwichUIDB.profileRecovery
local canBind, why = V.CanBind("Player-1-B", "Example - Realm", "Other")
assert(not canBind and why == "conflict" and client.TwichUIDB.profileRecovery == boundRoot)
assert(not V.Bind("Player-1-B", "Example - Realm", "Other"))
assert(V.Binding("Player-1-A").profile == "Existing" and not V.Binding("Player-1-B"))
assert(V.CanBind("Player-1-A", "Example - Realm", "Other") and client.TwichUIDB.profileRecovery == boundRoot)
assert(V.RenameHints("Existing", "Renamed"))
assert(V.Binding("Player-1-A").profile == "Renamed")
assert(client.TwichUIDB.profileKeys["Example - Realm"] == "Existing",
    "the identity service does not perform profile assignment or rename")
for i = 2, V.MAX_IDENTITIES do
    assert(V.Bind(("Player-2-%x"):format(i), "Example" .. i .. " - Realm", "Existing"))
end
local full = client.TwichUIDB.profileRecovery
assert(not V.CanBind("Player-2-FFFF", "Another - Realm", "Other") and client.TwichUIDB.profileRecovery == full)
assert(not V.Bind("Player-2-FFFF", "Another - Realm", "Other") and client.TwichUIDB.profileRecovery == full)
assert(V.Bind("Player-1-A", "Example - Realm", "Existing"), "existing explicit associations can be updated at capacity")

-- A future or malformed recovery root is evidence, not something to repair
-- silently. Every mutating operation must refuse without replacing it.
local function CheckHeld(bad)
    client.TwichUIDB.profileRecovery = bad
    assert(not V.Capture("reset", "Existing", profile) and client.TwichUIDB.profileRecovery == bad)
    assert(not V.Record("map", { key = "Example - Realm" }) and client.TwichUIDB.profileRecovery == bad)
    assert(not V.CanBind("Player-1-A", "Example - Realm", "Existing") and client.TwichUIDB.profileRecovery == bad)
    assert(not V.Bind("Player-1-A", "Example - Realm", "Existing") and client.TwichUIDB.profileRecovery == bad)
    assert(not V.RenameHints("Existing", "New") and client.TwichUIDB.profileRecovery == bad)
    assert(not V.Binding("Player-1-A") and client.TwichUIDB.profileRecovery == bad)
end
CheckHeld({ version = V.VERSION + 1, unknown = { kept = false } })
CheckHeld({ version = V.VERSION, nextID = 1, snapshots = { [2] = {} }, history = {}, identities = {} })
CheckHeld({ version = V.VERSION, nextID = 1, snapshots = {}, history = {}, identities = { ["Player-1-A"] = {} } })
CheckHeld({ version = V.VERSION, nextID = 1, snapshots = {}, history = {}, identities = {}, unknown = true })
client.TwichUIDB.profileRecovery = nil
assert(V.Capture("reset", "Existing", profile))
local damaged = client.TwichUIDB.profileRecovery
damaged.snapshots[1].bytes = 1
CheckHeld(damaged)
client.TwichUIDB.profileRecovery = nil
client.TwichUI.Persist = { IsHeld = function() return true end }
assert(not V.Capture("reset", "Existing", profile))
assert(not V.CanBind("Player-1-A", "Example - Realm", "Existing"))
assert(not V.Bind("Player-1-A", "Example - Realm", "Existing"))
assert(client.TwichUIDB.profileRecovery == nil)

print("PROFILE RECOVERY STORE OK")
