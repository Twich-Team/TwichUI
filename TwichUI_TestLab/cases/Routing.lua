local R = TwichUI
local TL = R.TestLab
local Routing = TL.Routing

TL.Case{ id = "adventure.routing.chart-viewport", cat = "adventure", class = "pure", run = function(t)
    local adventure = R.Adventure
    local viewport = adventure.Cartography
    local art = adventure.Reference.cartography[229][1002295]
    local full = math.min(640 / art.width, 360 / art.height)
    local fit = viewport.Viewport(640, 360, art.width, art.height, 1, 0, 0, art)
    t:Check(fit > 3 * full, "the documented compact room uses the available map area")
    local scale, _, _, ox, oy = viewport.Viewport(600, 400, 1000, 800, 2, -10, 20)
    local x, y = 102, 55
    local originalX, originalY = (x - ox) / scale, (y - oy) / scale
    local panX = viewport.ZoomAnchor(2, 2.5, -10, x)
    local panY = viewport.ZoomAnchor(2, 2.5, 20, y)
    scale, _, _, ox, oy = viewport.Viewport(600, 400, 1000, 800, 2.5, panX, panY)
    t:Check(math.abs((x - ox) / scale - originalX) < .001 and math.abs((y - oy) / scale - originalY) < .001,
        "zoom around the cursor retains the same route or player point")
end }

TL.Case{ id = "adventure.routing.marked-playback", cat = "adventure", class = "pure", run = function(t)
    local points = { { x = .125, y = .25 }, { x = .625, y = .75 }, { x = .75, y = .375 } }
    local preview = R.Adventure.Routing
    local function sample(route, index, progress)
        return preview.PreviewSample(preview.PreviewLeg(route, index, 1002, 668), progress)
    end
    local x, y = sample(points, 1, .5)
    t:Check(x == .375 and y == .5, "the production preview interpolates between deliberate stops")
    x, y = sample(points, 3, .5)
    t:Check(x == .75 and y == .375, "the preview stops at the final mark")
    t:Check(sample(points, 4, 0) == nil, "a missing point cannot be rendered")
    local bent = { { x = .2, y = .2 }, { x = .6, y = .6, via = { { .2, .6 } } } }
    x, y = sample(bent, 1, .25)
    t:Check(x == .2 and y > .2 and y < .6, "preview follows the first corridor instead of cutting the corner")
    x, y = sample(bent, 1, .9)
    t:Check(x > .2 and x < .6 and y == .6, "preview follows the second corridor after the turn")
end }

TL.Case{ id = "adventure.routing.position-projection", cat = "adventure", class = "pure", run = function(t)
    local position = R.Adventure.DungeonPosition
    local sample = { instance = 36, mapID = 291, status = "live", timestamp = 10,
        source = "ui-map", confidence = "direct", x = .4, y = .5, facing = .9 }
    local binding = { instance = 36, mapID = 291 }
    local x, y, heading, point = position.Project(sample, binding, 10)
    t:Check(x == .4 and y == .5 and heading == .9, "use the exact native floor coordinate and facing")
    t:Check(not position.Project(sample, { instance = 36, mapID = 292 }, 10), "keep player marker off other floors")
    t:Check(not position.Project(sample, binding, 11), "never display stale position")
    local crop = position.BindMap(36, { 291, "Deadmines", {}, 100, 100, nil, nil, { 25, 25, 75, 75 } }, true)
    local cx, cy = position.Project(sample, crop, 10)
    t:Check(cx and math.abs(cx - .3) < 1e-6 and cy == .5, "native crops translate the marker into the actual painted region")
    t:Check(not position.BindMap(36, { 291, "Overhead", {}, 100, 100, pieces = {} }, false),
        "a custom overhead alone cannot provide live coordinates")
    if not point then return end
    local target = { instance = 36, floor = 291, key = "turn", kind = "turn", x = .5, y = .5, radius = .02, verified = true }
    local state, advance = position.AdvanceCandidate(nil, point, target, 10)
    t:Check(state and state.armed and not advance, "observe the approach before counting arrival")
    for i = 1, 3 do
        point.x, point.timestamp = .5, 10 + i * .25
        state, advance = position.AdvanceCandidate(state, point, target, point.timestamp)
        t:Check(advance == (i == 3), "only the third independent in-range sample advances the cue")
    end
    target.kind = "boss"
    state = position.AdvanceCandidate(state, point, target, point.timestamp)
    t:Check(not state, "position cannot complete a boss objective")
    local transition = { instance = 36, floor = 291, toFloor = 292, x = .5, y = .5, verified = true }
    local approach = position.AdvanceTransition(nil, point, transition, point.timestamp)
    point.floor, point.timestamp = 292, point.timestamp + .25
    t:Check(not position.AdvanceTransition(nil, point, transition, point.timestamp), "starting downstairs cannot complete an unobserved transfer")
    approach, advance = position.AdvanceTransition(approach, point, transition, point.timestamp)
    t:Check(approach and not advance, "wait for independent destination samples")
    point.timestamp = point.timestamp + .25
    _, advance = position.AdvanceTransition(approach, point, transition, point.timestamp)
    t:Check(advance, "confirm only the exact destination after its approach")
end }

TL.Case{ id = "adventure.routing.position-capability", cat = "adventure", class = "readonly", run = function(t)
    local position = R.Adventure.DungeonPosition
    local sample = position.Read()
    t:Fact("routing.position", sample.status)
    t:Fact("routing.position.reason", sample.reason or "native")
    t:Fact("routing.position.source", sample.source or "unavailable")
    t:Fact("routing.position.facing", sample.facing and "available" or "unavailable")
    if sample.status == "unavailable" then
        t:Check(not sample.x and not sample.y and not sample.facing and not sample.world,
            "unavailable result carries no private coordinates")
    else
        local adventure = R.Adventure
        local instance = adventure.Content.ForInstance(sample.instance)
        local floor
        if instance then
            local data, _, _, _, overhead = adventure.Journal.MapPresentation(instance)
            local bindings = position.FloorBindings(sample.instance, data and data.floors or overhead and { overhead })
            floor = position.MatchFloor(sample, bindings)
        end
        t:Fact("routing.position.projected-floor", floor or "unavailable")
        t:Check(not sample.restriction and (sample.source == "ui-map" and sample.mapID or sample.source == "world" and sample.world),
            "only a supported unrestricted native source reaches the projection service")
    end
end }

TL.Case{ id = "adventure.routing.preview", cat = "adventure", class = "pure", run = function(t)
    local instance = { instance = 123, availability = "available" }
    local map = { floors = { { 11, "Upper", { 111, 222 } }, { 12, "Lower", { 333, 444 } } } }
    local route = { name = "Two floors", instanceID = 123, floors = { [11] = { 111, 222 }, [12] = { 333, 444 } }, points = {
        { floor = 11, x = 0, y = 0, kind = "start" },
        { floor = 11, x = 1, y = 0.5, kind = "pull", note = "First group" },
        { floor = 12, x = 0, y = 1, kind = "transition" },
        { floor = 12, x = 1, y = 1, kind = "finish" },
    } }
    local preview = Routing.Validate(route, instance, map)
    if not t:Check(preview, "accept an ordered two-floor route") then return end
    local floor, x, y, step = Routing.Sample(preview, 1.5)
    t:Check(floor == 11 and x == 0.5 and y == 0.25 and step == 1, "animate between points on one floor")
    floor, x, y = Routing.Sample(preview, 2.5)
    t:Check(floor == 11 and x == 1 and y == 0.5, "hold the origin until the floor changes")
    floor, x, y, step = Routing.Sample(preview, 3)
    t:Check(floor == 12 and x == 0 and y == 1 and step == 3, "land on the next floor at its entry point")
    floor, x = Routing.Sample(preview, 99)
    t:Check(floor == 12 and x == 1, "clamp at the end of the route")
    for _, invalid in ipairs({ 0 / 0, math.huge - math.huge, math.huge, -math.huge, "2" }) do
        t:Check(Routing.Sample(preview, invalid) == nil, "reject an invalid playback position")
    end

    instance.availability = "announced"
    local _, reason = Routing.Validate(route, instance, map)
    t:Check(reason == "instance unavailable", "exclude an announced instance")
    instance.availability = "available"
    local _, missingMap = Routing.Validate(route, instance)
    t:Check(missingMap == "map unavailable", "reject a preview with missing floor art")
    route.floors[11] = { 222, 111 }
    local _, mismatchedTiles = Routing.Validate(route, instance, map)
    t:Check(mismatchedTiles == "floor artwork mismatch", "reject a changed tile order")
    route.floors[11] = { 111, 222 }
    route.points[3].kind = "turn"
    local _, missingTransition, index = Routing.Validate(route, instance, map)
    t:Check(missingTransition == "invalid floor transition" and index == 3, "locate the implicit floor jump")
    route.points[2].x = 2
    local _, offMap, badPoint = Routing.Validate(route, instance, map)
    t:Check(offMap == "invalid route point" and badPoint == 2, "reject coordinates past the map edge")
    route.points[2].x = math.huge - math.huge
    local _, malformed = Routing.Validate(route, instance, map)
    t:Check(malformed == "invalid route point", "reject a malformed map coordinate")
    floor, x = Routing.Sample(preview, 2)
    t:Check(floor == 11 and x == 1, "the preview owns a copy of the validated points")
end }
