-- The player's private draft lives in this module until Save. Only explicit marks read positions.
local R = TwichUI
local A = R.Adventure
local Recorder = {}
A.RouteRecording = Recorder

local recordable = { [34] = 225, [389] = 213 }
local draft
local function Inside(instanceID)
    if not GetInstanceInfo then return false end
    local ok, _, kind, _, _, _, _, _, id = pcall(GetInstanceInfo)
    return ok and A.Ids.Plain(kind) == "party" and A.Routing.Finite(id) and id == instanceID
end

function Recorder.Floor(inst)
    if type(inst) ~= "table" or inst.id ~= inst.instance or inst.kind ~= "dungeon" or not A.Content.IsAvailable(inst) then return end
    local expected = recordable[inst.instance]
    if not expected then return end
    -- An authenticated single floor also permits deliberate marks on its map when the client withholds a position.
    local data = R.MapExploreData and R.MapExploreData.dungeons and R.MapExploreData.dungeons[inst.instance]
    local floors = data and data.floors
    local floor = type(floors) == "table" and #floors == 1 and floors[1]
    if type(floor) == "table" and floor[1] == expected and type(floor[3]) == "table" and #floor[3] == 12 then
        return expected
    end
end

function Recorder.CanStart(inst, floor)
    if draft then return false, "Save or discard the active draft first." end
    local expected = Recorder.Floor(inst)
    if not expected or floor ~= expected then return false, "Open the confirmed dungeon floor to record a route." end
    if not Inside(inst.instance) then return false, "Enter " .. inst.name .. " to record a route." end
    if InCombatLockdown and InCombatLockdown() then return false, "Wait until combat ends to start recording." end
    A.Store.DB()
    if not A.Store.Writable() then return false, "The saved Adventure Center data is unavailable for editing." end
    return true
end

function Recorder.Start(inst, floor)
    local ok, reason = Recorder.CanStart(inst, floor)
    if not ok then return false, reason end
    draft = { instance = inst.instance, floor = floor, points = {} }
    return true
end

local function CanMark()
    if not draft then return false, "Start a route draft first." end
    local inst = A.Content.Instance(draft.instance)
    if Recorder.Floor(inst) ~= draft.floor then return false, "The confirmed dungeon floor is unavailable." end
    if not Inside(draft.instance) then return false, "Return to " .. inst.name .. " to add a mark." end
    if InCombatLockdown and InCombatLockdown() then return false, "Wait until combat ends to add a mark." end
    if #draft.points >= A.Store.LIMITS.routePoints then return false, "This draft has reached its mark limit." end
    return true
end

local function Add(x, y, source, note)
    local mark, reason = A.Store.RoutePoint(x, y, source, note)
    if not mark then return false, reason end
    local previous = draft.points[#draft.points]
    if previous and previous.x == x and previous.y == y then return false, "The last mark is already at that spot." end
    draft.points[#draft.points + 1] = mark
    return true
end

function Recorder.MarkHere(note)
    local allowed, reason = CanMark()
    if not allowed then return false, reason end
    local position = A.DungeonPosition
    local x, y = position.Project(position.Read(draft.floor), { instance = draft.instance, mapID = draft.floor })
    if x == nil then return false, "Your position is unavailable. Click the dungeon map to place a manual mark." end
    return Add(x, y, "native", note)
end

-- x and y are normalized in the authenticated map canvas, not the surrounding viewport.
function Recorder.MarkMap(x, y, note)
    local allowed, reason = CanMark()
    if not allowed then return false, reason end
    return Add(x, y, "manual", note)
end

function Recorder.Undo()
    if not draft or #draft.points == 0 then return false, "There are no marks to undo." end
    table.remove(draft.points)
    return true
end

function Recorder.Save(replace)
    if not draft then return false, "There is no active route draft." end
    if #draft.points < 2 then return false, "Add at least two distinct marks before saving." end
    local ok, reason = A.Store.SaveRoute(draft, replace)
    if ok then draft = nil end
    return ok, reason
end

function Recorder.Cancel()
    draft = nil
    return true
end

function Recorder.Draft()
    if not draft then return end
    local copy = { instance = draft.instance, floor = draft.floor, replaces = A.Store.HasRoute(), points = {} }
    for i, point in ipairs(draft.points) do
        copy.points[i] = { x = point.x, y = point.y, source = point.source, note = point.note }
    end
    return copy
end

function Recorder.Get(instanceID, floor)
    if not floor or Recorder.Floor(A.Content.Instance(instanceID)) ~= floor then return end
    local saved = A.Store.Route()
    if saved and saved.instance == instanceID and saved.floor == floor then return saved end
end
