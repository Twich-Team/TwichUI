-- Adventure Center: the real window, pages, tracker and summary card, with synthetic Forever data. The full path:
-- wishlist a drop -> see it on a Group Finder listing and a boss medallion -> track the kill -> review the run and rate a
-- teammate -> see the rating on a later listing. Instance, roster, loot and listing data are synthetic; no server query,
-- secure action, taint or reload persistence is tested here.
local R, params = TwichUI, SIMLAB_PARAMS or {}
local A = assert(R.Adventure, "Adventure Center loaded")
local GF = assert(R.GroupFinder, "Group Finder loaded")
A_Admin.SetManualClock(GetTime())
Lab.Solo()
R:SetEnabled("guildLocations", false)
local pose = params.pose or "overview"
local function Event(event, ...) A_Admin.FireEvent(event, ...); Lab.Settle(.15) end
-- The Adventure Center is off by default; every pose but the one that checks it off needs it on from the start.
if pose ~= "disabled" then R:SetEnabled("adventureCenter", true) end

-- The populated fixture fires real encounter events. The simulator omits
-- Blizzard's item overlay APIs used by its unrelated loot toast.
if BossBanner then BossBanner:UnregisterEvent("ENCOUNTER_LOOT_RECEIVED") end

if pose == "small-rail-labels" then
    Lab.Step("fit all Adventure Center navigation labels at reduced viewport", function()
        R:SetEnabled("adventureCenter", true)
        A.Open("journal", { instance = 389, tab = "overview" })
        Lab.Settle(.2)
        local window = assert(A.Window.frame)
        Lab.Check("layout", "window is visible at the compact viewport", true, window:IsVisible())
        for id, button in pairs(window.nav) do
            Lab.Check("layout", "full navigation label fits for " .. id, true,
                R.DesignComponents.TextWidth(button.text) <= button.text:GetWidth() and not button.text:IsTruncated())
        end
    end)
    Lab.Finish(); return
end

if pose == "atlas-visibility-sweep" then
    Lab.Step("rehearse the owner-started atlas visibility sweep", function()
        GetBuildInfo = function() return "1.60.1", "71427" end
        local captured = 0
        Screenshot = function() captured = captured + 1; A_Admin.FireEvent("SCREENSHOT_SUCCEEDED") end
        Lab.Check("construct", "the development addon loads", true, C_AddOns.LoadAddOn("TwichUI_TestLab") == true)
        local lab = R.TestLab
        Lab.Check("state", "the sweep starts outside instances", true, lab.Cartography.Start())
        Lab.Settle(12)
        Lab.Check("state", "three atlas pages, a control and both visible map surfaces were captured", 6, captured)
        Lab.Check("state", "the sweep terminates", false, lab.Cartography.Active())
        Lab.Check("state", "Journal is closed during cleanup", false, A.Window.IsShown())
        Lab.Check("state", "Dungeon Routes is closed during cleanup", nil, A.Routing.Popout())
        local report = lab.Runner.last
        Lab.Check("state", "the dedicated suite has one readonly case", 1, #report.results)
        Lab.Check("state", "the suite passed its screenshot workflow checks", "pass", report.results[1].status)
        A.Routing.ShowPopout(A.Content.Instance(3001), 1030011)
    end)
    Lab.Finish(); return
end

local atlasInstance, atlasFloor, atlasView = pose:match("^cartography%-(%d+)%-(%d+)%-(%a+)$")
if atlasInstance then
    Lab.Step("inspect a registered chart in Journal and Dungeon Routes", function()
        GetBuildInfo = function() return "1.60.1", "71427" end
        local instance, floor = tonumber(atlasInstance), tonumber(atlasFloor)
        local inst = assert(A.Content.Instance(instance))
        local art = assert(A.Reference.cartography[inst.instance][floor])
        Lab.Check("state", "only available instances are covered", true, A.Content.IsAvailable(inst))
        A.Open("journal", { instance = instance, tab = "map" })
        Lab.Settle(.2)
        local journal = A.Journal.map
        if journal.atlasFloor and journal.atlasFloor[1] ~= floor or not journal.atlasFloor then
            local selectMenu, menu = A.UI.Menu
            A.UI.Menu = function(...)
                menu = selectMenu(...)
                return menu
            end
            journal.select:Click()
            A.UI.Menu = selectMenu
            for index, source in ipairs(journal.data and journal.data.floors or {}) do
                if source[1] == floor and menu then menu.items[index]:Click(); break end
            end
        end
        Lab.Check("construct", "Journal paints the chosen original chart", true,
            journal.atlasArt == art and journal.atlasTexture:IsVisible())
        Lab.Check("layout", "Journal uses the surveyed coordinate dimensions", true,
            math.abs(journal.page:GetWidth() - art.width) < .01 and math.abs(journal.page:GetHeight() - art.height) < .01)
        Lab.Check("state", "chart replaces underlying raw source tiles", false, journal.tiles[1]:IsVisible())
        local observed = A.Reference.cartographyLandmarks[floor]
        if observed and #observed > 0 then
            local aligned = true
            for index, point in ipairs(observed) do
                local marker = journal.atlasMarkers[index]
                local _, _, _, x, y = marker:GetPoint()
                aligned = aligned and marker:IsVisible() and math.abs(x / art.width - point.pin[1]) < .001
                    and math.abs(-y / art.height - point.pin[2]) < .001
            end
            Lab.Check("layout", "the map pins use separately surveyed anchors", true, aligned)
        end
        if floor == 1002295 then
            local chart = journal.page
            local full = math.min(journal.viewport:GetWidth() / art.width, journal.viewport:GetHeight() / art.height)
            Lab.Check("layout", "the compact hall fits its surveyed footprint in Journal", true, chart:GetScale() > 3 * full)
        elseif floor == 1002296 then
            local marker = journal.atlasMarkers[1]
            local _, _, _, x, y = marker:GetPoint()
            local size = marker:GetWidth() * marker:GetEffectiveScale()
            journal.zoomIn:Click()
            local _, _, _, zoomX, zoomY = marker:GetPoint()
            Lab.Check("layout", "Journal zoom retains the map anchor and screen size of encounter pins", true,
                math.abs(zoomX - x) < .005 and math.abs(zoomY - y) < .005
                    and math.abs(marker:GetWidth() * marker:GetEffectiveScale() - size) < .05)
            journal.fit:Click()
        end
        local pop = assert(A.Routing.ShowPopout(inst, floor))
        Lab.Settle(.15)
        Lab.Check("construct", "Dungeon Routes paints the same chart", true, pop.atlasArt == art and pop.atlasTexture:IsVisible())
        local wing = ({ [302] = "graveyard", [303] = "library", [304] = "armory", [305] = "cathedral" })[floor]
        if instance == 189 and wing then
            Lab.Check("state", "the selected wing opens its own route", "mapped:sm_" .. wing .. ":default", pop.panel.mode)
        elseif floor == 317 then
            Lab.Check("state", "the Main Gate starts with the standard living route",
                "mapped:stratholme:default:living", pop.panel.mode)
            for _, choice in ipairs(pop.panel.RouteChoices()) do
                if choice.text == "Living side with detours" then choice.action(); break end
            end
            local sideBoss = A.Content.BossByEncounter(inst, 472)
            local reached = false
            for index, step in ipairs(pop.panel.points) do
                if step.boss == sideBoss.key then
                    pop.panel:ChooseStop(index)
                    reached = pop.panel.previewLeg and pop.panel.previewLeg.length > 0
                    break
                end
            end
            Lab.Check("state", "the alternate route draws the Unforgiven detour in the living wing", true,
                reached and pop.panel.mode == "mapped:stratholme:living-detours" and pop.floor[1] == 317)
        elseif floor == 318 then
            Lab.Check("state", "the service gate opens the separately mapped undead route",
                "mapped:stratholme:default:undead", pop.panel.mode)
        elseif floor == 1029592 then
            local lyn = A.Content.BossByEncounter(inst, 3310)
            local reached = false
            for index, step in ipairs(pop.panel.points) do
                if step.boss == lyn.key then
                    pop.panel:ChooseStop(index - 1)
                    reached = pop.panel.previewLeg and pop.panel.previewLeg.length > 0
                    break
                end
            end
            Lab.Check("state", "the sewer opens the collision-reviewed walk to the ritual chamber", true,
                reached and pop.panel.mode == "mapped:dalaran:underbelly-ritual" and pop.floor[1] == 1029592)
            Lab.Check("state", "the exact sewer detour clears the default route's approximation label", false,
                pop.floorSelect:GetText():find("Approx.", 1, true) ~= nil)
        elseif floor == 1029702 then
            Lab.Check("state", "the lower city chart opens its own mapped detour",
                "mapped:drownedcity:primeval", pop.panel.mode)
        end
        Lab.Check("layout", "Dungeon Routes keeps the same chart aspect", true,
            math.abs(pop.canvas:GetWidth() - art.width) < .01 and math.abs(pop.canvas:GetHeight() - art.height) < .01)
        Lab.Check("state", "chart alone never authorizes unsupported live coordinates", false, pop.player:IsShown())
        if inst.kind == "raid" then
            Lab.Check("layout", "unrouted raids use the atlas view without route controls", true,
                pop.atlasOnly and not pop.guidance:IsShown() and not pop.approachToggle:IsShown())
            pop.OpenJournal()
            Lab.Settle(.1)
            Lab.Check("state", "the Journal link returns to the displayed raid floor", true,
                journal.atlasFloor and journal.atlasFloor[1] == floor)
            pop = assert(A.Routing.ShowPopout(inst, floor))
            if floor == 1029812 then
                pop.atlasMarkers[1]:Click()
                Lab.Settle(.1)
                Lab.Check("state", "the chart pin opens the exact encounter", true,
                    A.Journal.tab == "bosses" and A.Journal.boss
                        and A.Journal.boss.key == A.Content.BossByEncounter(inst, 3345).key)
                A.Open("journal", { instance = instance, tab = "map", mapFloor = floor })
                pop = assert(A.Routing.ShowPopout(inst, floor))
            end
        end
        pop.zoomIn:Click()
        Lab.Check("state", "zoom keeps the registered atlas floor", true, pop.atlasArt == art and pop.zoom > 1)
        if floor == 1002295 then
            local width, height = pop:GetWidth(), pop:GetHeight()
            pop.panX, pop.panY = 100000, -100000
            pop:Transform()
            Lab.Check("layout", "Dungeon Routes pan cannot reveal beyond the sheet", true,
                math.abs(pop.panX) < 100000 and math.abs(pop.panY) < 100000)
            pop:SetSize(width - 90, height + 60)
            Lab.Check("layout", "resizing retains the surveyed canvas", true,
                math.abs(pop.canvas:GetWidth() - art.width) < .01 and math.abs(pop.canvas:GetHeight() - art.height) < .01)
            pop:SetSize(width, height)
        end
        pop.fit:Click()
        Lab.Check("state", "fit restores zoom without dropping the original map", true, pop.atlasArt == art and pop.zoom == 1)
        if atlasView == "journal" then pop:Hide()
        else
            A.Window.Hide()
            if instance == 43 then pop.panel:ChooseStop(6) end
        end
    end)
    Lab.Finish(); return
end

if pose == "navigation-world-floors" then
    Lab.Step("follow two exact illustrated floors without disturbing deliberate browsing", function()
        GetBuildInfo = function() return "1.60.1", "71427" end
        GetInstanceInfo = function() return "Scarlet Monastery", "party", 1, "Normal", 5, 0, false, 189 end
        C_Map.GetBestMapForUnit = function() return nil end
        C_Map.GetPlayerMapPosition = function() return nil end
        local coordinates = { 1829.9792168, 1251.5220214, 112.6087942, 189 }
        UnitPosition = function() return unpack(coordinates) end
        GetPlayerFacing = function() return .5 end
        Event("PLAYER_ENTERING_WORLD", false, false)
        local inst = A.Content.Instance(189)
        A.Open("journal", { instance = 189, tab = "map", tankAssist = true })
        local pop = assert(A.Routing.ShowPopout(inst))
        Lab.Settle(.5)
        Lab.Check("state", "the first world sample belongs to the Graveyard", true,
            pop.player:IsShown() and pop.floor[1] == 302 and math.abs(pop.playerX - .51041667) < .001)
        coordinates = { 203.9753889, -312.3591949, 31.7943268, 189 }
        Lab.Settle(.75)
        Lab.Check("layout", "Dungeon Routes follows the independently registered Library floor", 303, pop.floor[1])
        Lab.Check("layout", "Dungeon Routes projects the Library sample after the floor changes", true,
            pop.player:IsShown() and math.abs(pop.playerX - .46875) < .001)
        Lab.Check("layout", "Journal follows the independently registered Library floor", 303, A.Journal.map.atlasFloor[1])
        Lab.Check("layout", "Journal shows the same player marker", true, A.Journal.map.playerPin:IsShown())
        local create, menu = A.UI.Menu
        A.UI.Menu = function(...) menu = create(...); return menu end
        pop.floorSelect:Click()
        A.UI.Menu = create
        for i, chart in ipairs(pop.floors) do if chart[1] == 302 then menu.items[i]:Click(); break end end
        Lab.Settle(.75)
        Lab.Check("state", "explicitly browsing another floor holds that view", true,
            pop.floor[1] == 302 and not pop.player:IsShown())
        pop.center:Click()
        Lab.Settle(.5)
        Lab.Check("state", "the locate control returns to the actual floor", true, pop.floor[1] == 303 and pop.player:IsShown())
        A.Store.Set("routeMapFollowFloor", false)
        coordinates = { 1829.9792168, 1251.5220214, 112.6087942, 189 }
        Lab.Settle(.75)
        Lab.Check("state", "the disabled preference holds both views without misplacing the marker", true,
            pop.floor[1] == 303 and not pop.player:IsShown() and A.Journal.map.atlasFloor[1] == 303)
        A.Store.Set("routeMapFollowFloor", true)
        Lab.Settle(.75)
        Lab.Check("state", "following resumes when enabled again", true,
            pop.floor[1] == 302 and pop.player:IsShown() and A.Journal.map.atlasFloor[1] == 302)
        A.Window.Hide()
    end)
    Lab.Finish(); return
end

if pose == "navigation-spire-chart" then
    Lab.Step("recover a uniquely readable Spire floor when map identity is missing", function()
        GetBuildInfo = function() return "1.60.1", "71427" end
        GetInstanceInfo = function() return "Blackrock Spire", "party", 1, "Normal", 5, 0, false, 229 end
        C_RestrictedActions.IsAddOnRestrictionActive = function(kind) return kind == Enum.AddOnRestrictionType.Map end
        C_Map.GetBestMapForUnit = function() return nil end
        C_Minimap = C_Minimap or {}
        C_Minimap.GetUiMapID = function() return nil end
        UnitPosition = function() end
        GetPlayerFacing = function() return math.pi / 2 end
        local ambiguous
        C_Map.GetPlayerMapPosition = function(id)
            if id == 252 or ambiguous and id == 253 then return { x = .54, y = .58 } end
        end
        Event("PLAYER_ENTERING_WORLD", false, false)
        local sample = A.DungeonPosition.Read()
        Lab.Check("state", "the ordinary exact-floor API supplies the point", "exact-chart", sample.mapSource)
        Lab.Check("state", "the exact reply identifies the existing Hordemar chart", 252, sample.mapID)
        Lab.Check("state", "the recovered sample carries facing", math.pi / 2, sample.facing)
        local pop = A.Routing.ShowPopout(A.Content.Instance(229), sample.mapID)
        Lab.Settle(.5)
        Lab.Check("layout", "mapped Lower Spire floor displays the marker", true, pop.floor[1] == 252 and pop.player:IsShown())
        ambiguous = true
        Event("ZONE_CHANGED_INDOORS")
        Lab.Settle(.5)
        Lab.Check("state", "two valid chart replies suppress position", "ambiguous charts", A.DungeonPosition.Snapshot().chartRead)
        Lab.Check("layout", "Dungeon Routes hides the ambiguous marker", false, pop.player:IsShown())
        ambiguous = false
        Event("ZONE_CHANGED_INDOORS")
        Lab.Settle(.5)
        Lab.Check("layout", "the marker recovers when the source is unique again", true, pop.player:IsShown())
        A.Open("journal", { instance = 229, tab = "map", mapFloor = 252 })
        Lab.Settle(.5)
        Lab.Check("layout", "Journal uses the same recovered point", true, A.Journal.map.playerPin:IsShown())
        Lab.Check("layout", "the view preserves the chart-relative position", .58, A.Journal.map.playerY)
    end)
    Lab.Finish(); return
end

if pose == "navigation-passive" then
    Lab.Step("passively record normal Dire Maul activity", function()
        Lab.Check("state", "observer is loaded without asking for a Test Lab window", true, A.NavigationEvidence ~= nil and R.TestLab == nil)
        local dungeon, floor = false, 235
        GetBuildInfo = function() return "1.60.1", "71427" end
        GetInstanceInfo = function()
            if dungeon then return "Private fixture label", "party", 1, "Normal", 5, 0, false, 429 end
            return "Fixture outdoors", "none"
        end
        C_Map.GetBestMapForUnit = function() return floor end
        C_Map.GetPlayerMapPosition = function() return { x = .618765, y = .41765 } end
        GetPlayerFacing = function() return math.pi / 2 end
        Event("PLAYER_ENTERING_WORLD", false, false)
        Lab.Settle(1)
        Lab.Check("state", "outside activity creates no evidence", nil, TwichUITestLabPassiveDB)
        dungeon = true
        Event("PLAYER_ENTERING_WORLD", false, false)
        Lab.Settle(1)
        local map = A.Routing.ShowPopout(A.Content.Instance(429))
        Lab.Settle(1)
        Lab.Check("construct", "the player marker is visible on the correct chart", true, map.player:IsVisible() and map.floor[1] == 235)
        floor = 236
        Event("ZONE_CHANGED_INDOORS")
        Lab.Settle(1)
        Lab.Check("construct", "the regular map switches floors", 236, map.floor[1])
        Lab.Check("state", "the normal tracker starts an authored route", true, A.Tracker.StartRoute("prebuilt"))
        A.Tracker.StepRoute(1)
        Event("BOSS_KILL", 0, "Guard Mol'dar")
        Event("PLAYER_LOGOUT")
        local row = TwichUITestLabPassiveDB.reports[1]
        local report = row.reportHex:gsub("..", function(hex) return string.char(tonumber(hex, 16)) end)
        Lab.Check("state", "logout persists a passive report", "navigation-passive", row.suite)
        Lab.Check("state", "the report records position and facing availability", true,
            report:find("429.position.live=", 1, true) ~= nil and report:find("429.facing.available=", 1, true) ~= nil)
        Lab.Check("state", "the report records actual marker geometry and floor switches", true,
            report:find("429.tank.marker.aligned=", 1, true) ~= nil and report:find("429.tank.transition.235-236=", 1, true) ~= nil)
        Lab.Check("state", "tracker route changes are attributed", true, report:find("429.route.manual.advance=", 1, true) ~= nil)
        Lab.Check("state", "the report observes route start and encounter recognition", true,
            report:find("429.route.started=", 1, true) ~= nil and report:find("429.encounter.recognized=", 1, true) ~= nil)
        Lab.Check("state", "coordinates and names are absent from the scratch report", true,
            not report:find("618765", 1, true) and not report:find("Private fixture label", 1, true))
    end)
    Lab.Finish(); return
end

if pose == "navigation-restricted-floor" then
    Lab.Step("follow only public floor metadata inside restricted Dire Maul", function()
        GetBuildInfo = function() return "1.60.1", "71427" end
        GetInstanceInfo = function() return "Dire Maul", "party", 1, "Normal", 5, 0, false, 429 end
        local originalRestricted = C_RestrictedActions.IsAddOnRestrictionActive
        C_RestrictedActions.IsAddOnRestrictionActive = function(kind)
            return kind == Enum.AddOnRestrictionType.Map or (originalRestricted and originalRestricted(kind)) or false
        end
        C_Minimap = C_Minimap or {}
        local nativeFloor, coordinateReads, readable = 235, 0, false
        C_Minimap.GetUiMapID = function() return nativeFloor end
        local readingPosition, readPosition = false, A.DungeonPosition.Read
        A.DungeonPosition.Read = function(...)
            readingPosition = true
            local sample = readPosition(...)
            readingPosition = false
            return sample
        end
        local function MockAdventureRead(original, result)
            return function(...)
                if readingPosition then
                    if result then coordinateReads = coordinateReads + 1 end
                    if readable then return result end
                    return
                end
                if original then return original(...) end
            end
        end
        C_Map.GetBestMapForUnit = MockAdventureRead(C_Map.GetBestMapForUnit)
        C_Map.GetPlayerMapPosition = MockAdventureRead(C_Map.GetPlayerMapPosition, { x = .62, y = .41 })
        GetPlayerFacing = MockAdventureRead(GetPlayerFacing, math.pi / 2)
        local inst = A.Content.Instance(429)
        A.Store.Set("routeMapFollowFloor", true)
        Event("PLAYER_ENTERING_WORLD", false, false)
        local pop = A.Routing.ShowPopout(inst)
        Lab.Settle(1)
        Lab.Check("layout", "Dungeon Routes follows the public native floor ID", 235, pop.floor[1])
        Lab.Check("state", "floor metadata does not draw a player or heading", false, pop.player:IsShown())
        Lab.Check("state", "Dungeon Routes says nothing about a missing position", "", pop.positionStatus:GetText() or "")
        nativeFloor = 236
        Event("ZONE_CHANGED_INDOORS")
        Lab.Settle(1)
        Lab.Check("layout", "an indoor change switches the chart", 236, pop.floor[1])
        Lab.Check("state", "no readable point stops polling instead of repeatedly probing the client", true,
            coordinateReads > 0 and coordinateReads <= 3)
        A.Open("journal", { instance = 429, tab = "map", tankAssist = true })
        Lab.Settle(1)
        Lab.Check("layout", "Journal follows the same floor", 236, A.Journal.map.viewFloor)
        Lab.Check("state", "Journal keeps the player marker hidden", false, A.Journal.map.playerPin:IsShown())
        readable = true
        Event("ZONE_CHANGED_INDOORS")
        Lab.Settle(1)
        Lab.Check("layout", "Dungeon Routes paints an ordinary coordinate even with the map flag active", true,
            pop.player:IsShown() and math.abs(pop.playerX - .62) < .001)
        Lab.Check("layout", "Journal projects the same direct reading", true,
            A.Journal.map.playerPin:IsShown() and math.abs(A.Journal.map.playerY - .41) < .001)
        Lab.Check("state", "the plain native facing is retained with the ordinary position", math.pi / 2, A.DungeonPosition.Snapshot().facing)
        A.Window.Hide()
    end)
    Lab.Finish(); return
end

if pose == "live-navigation-flow" or pose == "navigation-live-sweep" then
    Lab.Step("follow native positions and a calibrated illustrated chart through the run tracker", function()
        GetBuildInfo = function() return "1.60.1", "71427" end
        local name, instance, mapID = "Ragefire Chasm", 389, 213
        local x, y, restricted, worldRead = .55, .45, false, false
        local worldCoordinates = { -162.67, 132.74, -73.7, 43 }
        local restriction = C_RestrictedActions.IsAddOnRestrictionActive
        C_RestrictedActions.IsAddOnRestrictionActive = function(kind)
            if kind == Enum.AddOnRestrictionType.Map then return restricted end
            return restriction and restriction(kind) or false
        end
        GetInstanceInfo = function() return name, "party", 1, "Normal", 5, 0, false, instance end
        C_Map.GetBestMapForUnit = function() return mapID end
        C_Map.GetPlayerMapPosition = function(id)
            if id == mapID and not restricted then return { GetXY = function() return x, y end } end
        end
        UnitPosition = function()
            if worldRead then return unpack(worldCoordinates) end
        end
        GetPlayerFacing = function() return math.pi / 2 end
        local tracker = A.Tracker
        local function Start(which, expected)
            Event("PLAYER_ENTERING_WORLD", false, false)
            Lab.Check("state", "the fixture starts the expected real run", expected, A.Runs.Current().instance)
            Lab.Check("state", "the run loads the authored route", true, tracker.StartRoute("prebuilt"))
            local plan = assert(A.Routing.Plan(A.Content.Instance(expected), true, "prebuilt"))
            for i, stop in ipairs(plan.steps) do if stop[which] then tracker.SetRouteStep(i); return i end end
            error("Missing fixture route stop " .. which)
        end
        local step = Start("arrivalRadius", 389)
        tracker.OpenRouteMap()
        local pop = assert(A.Routing.Popout())
        Lab.Settle(.3)
        Lab.Check("layout", "the official Ragefire floor paints its direct marker", true,
            pop.player:IsVisible() and math.abs(pop.playerX - x) < .001)
        restricted = true
        Event("ADDON_RESTRICTION_STATE_CHANGED", Enum.AddOnRestrictionType.Map)
        x, y = .519, .449
        Lab.Settle(1)
        Lab.Check("state", "a restriction hides the marker and disarms progress", true,
            not pop.player:IsShown() and tracker.RouteState() == step)
        restricted = false
        Event("ADDON_RESTRICTION_STATE_CHANGED", Enum.AddOnRestrictionType.Map)
        x, y = .55, .45
        Lab.Settle(.5)
        x, y = .519, .449
        Lab.Settle(1)
        Lab.Check("state", "ordinary coordinates advance the verified travel cue once", step + 1, tracker.RouteState())
        Lab.Settle(.8)
        Lab.Check("state", "position alone cannot complete the following boss", step + 1, tracker.RouteState())
        name, instance, mapID, x, y = "Deadmines", 36, 291, .629, .584
        step = Start("verifiedTransition", 36)
        tracker.OpenRouteMap()
        pop = assert(A.Routing.Popout())
        Lab.Settle(.5)
        mapID, x, y = 292, .111, .728
        Event("ZONE_CHANGED_INDOORS")
        Lab.Settle(.75)
        Lab.Check("state", "the real destination floor advances the route checkpoint", step + 1, tracker.RouteState())
        Lab.Check("layout", "Dungeon Routes shows the destination floor's actual player marker", true,
            pop.floor and pop.floor[1] == 292 and pop.player:IsVisible() and math.abs(pop.playerX - x) < .001)
        tracker.CloseRoute()
        name, instance, mapID, worldRead = "Wailing Caverns", 43, nil, true
        Event("PLAYER_ENTERING_WORLD", false, false)
        local inst = A.Content.Instance(43)
        A.Open("journal", { instance = 43, tab = "map" })
        pop = assert(A.Routing.ShowPopout(inst))
        Lab.Settle(.5)
        local map = A.Journal.map
        Lab.Check("layout", "original Wailing canvas projects the known world entrance", true,
            pop.atlasArt and pop.player:IsShown() and math.abs(pop.playerX - .447322) < .001
                and math.abs(pop.playerY - .605217) < .001)
        Lab.Check("state", "the exact atlas frame also paints the Journal marker", true,
            map.atlasArt and map.playerPin:IsShown())
        pop.zoomIn:Click()
        pop.panX, pop.panY = 100, -80
        pop:Transform()
        pop:SetSize(620, 490)
        Lab.Check("layout", "camera transforms never alter normalized positioning", true,
            pop.player:IsShown() and math.abs(pop.playerX - .447322) < .001
                and math.abs(pop.playerY - .605217) < .001)
        pop.center:Click()
        local wailing = assert(A.Routing.Plan(inst, true, "prebuilt"))
        local fork
        for index, point in ipairs(wailing.steps) do if point.worldArrival then fork = index; break end end
        Lab.Check("state", "Wailing uses a reviewed three-dimensional travel cue", true, fork ~= nil and tracker.StartRoute("prebuilt"))
        tracker.SetRouteStep(fork)
        worldCoordinates = { -23.1, 156.4, -104.9, 43 }
        Lab.Settle(.5)
        worldCoordinates = { -25.8, 145.5, -69.3, 43 }
        Lab.Settle(.9)
        Lab.Check("state", "the same map point on another elevation cannot advance the cue", fork, tracker.RouteState())
        worldCoordinates = { -23.1, 156.4, -104.9, 43 }
        Lab.Settle(.5)
        worldCoordinates = { -25.8, 145.5, -104.9, 43 }
        Lab.Settle(.9)
        Lab.Check("state", "walking into the verified lower fork advances the Wailing guide", fork + 1, tracker.RouteState())
        tracker.CloseRoute()
        worldCoordinates = { -162.67, 132.74, -73.7, 43 }
        Lab.Settle(.5)
        A.Window.Hide()
        if pose == "navigation-live-sweep" then
            A.Routing.ClosePopout()
            local captures = 0
            Screenshot = function() captures = captures + 1; A_Admin.FireEvent("SCREENSHOT_SUCCEEDED") end
            Lab.Check("state", "Test Lab loads for navigation", true, C_AddOns.LoadAddOn("TwichUI_TestLab") == true)
            local lab, run = R.TestLab, A.Runs.Current()
            Lab.Check("state", "the supported navigation sweep starts on the active run", true, lab.Adventure.StartNavigation())
            Lab.Settle(5)
            for _, result in ipairs(lab.Runner.last.results) do
                Lab.Check("sweep", result.id .. " " .. tostring(result.detail or ""), "pass", result.status)
            end
            Lab.Check("state", "both native capture requests are acknowledged", 2, captures)
            Lab.Check("state", "the sweep leaves the active run intact", true, A.Runs.Current() == run)
            A.Routing.ShowPopout(inst)
        end
    end)
    Lab.Finish(); return
end

if pose == "tank-assist-mapped-run" then
    Lab.Step("follow and resume a mapped route inside a disposable dungeon run", function()
        GetBuildInfo = function() return "1.60.1", "71427" end
        GetInstanceInfo = function() return "Gnomeregan", "party", 1, "Normal", 5, 0, false, 90 end
        local inst, tracker = A.Content.Instance(90), A.Tracker
        Event("PLAYER_ENTERING_WORLD", false, false)
        local run = A.Runs.Current()
        Lab.Check("state", "a Gnomeregan run is active", true, run and run.instance == 90 and A.Runs.inside == true)
        Lab.Check("state", "starting guidance chooses a prebuilt map without private data", true, tracker.StartRoute())
        local mode = tracker.RoutePreview(inst)
        Lab.Check("state", "the tracked route identifies its selected map variant", true, mode and mode:match("^mapped:gnomeregan:") ~= nil)
        local plan, transition = A.Routing.Plan(inst, true, mode)
        for i, point in ipairs(plan.steps) do if point.toFloor == 227 then transition = i; break end end
        tracker.SetRouteStep(transition)
        Lab.Check("state", "the floor transition is kept as the run checkpoint", true,
            run.tankAssist and run.tankAssist.step == transition and run.tankAssist.mode == mode)
        tracker.CloseRoute()
        Lab.Check("state", "reopening the same run keeps that route and stop", true,
            tracker.StartRoute() and tracker.RouteState() == transition)
        tracker.OpenRouteMap()
        local pop = A.Routing.Popout()
        Lab.Check("construct", "the tracker handoff opens the matching mapped stop", true,
            pop and pop.panel.mode == mode and pop.floor[1] == 226 and pop.panel.step == transition)
        pop.panel.next:Click()
        Lab.Check("state", "next advances the run to the authentic Dormitory floor", true,
            pop.floor[1] == 227 and tracker.RouteState() == transition + 1)
        Lab.Check("construct", "the floating tracker still owns the run", true, tracker.IsShown() and A.Runs.Current() == run)
    end)
    Lab.Finish(); return
end

if pose == "tank-assist-mapped-pull" then
    Lab.Step("read a known pull plan on the mapped Alcaz route", function()
        GetBuildInfo = function() return "1.60.1", "71427" end
        local inst = A.Content.Instance(2994)
        local pop = assert(A.Routing.ShowPopout(inst, nil, A.Routing.DefaultMode(inst)))
        Lab.Check("construct", "the standalone map opens", true, pop:IsVisible())
        Lab.Check("construct", "the registered chart is visible", true,
            pop.atlasTexture:IsVisible() or pop.tiles[1] and pop.tiles[1]:IsVisible())
        local found
        for i, stop in ipairs(pop.panel.points) do
            if stop.name == "Overseer Wrex" then
                pop.panel:ChooseStop(i)
                found = stop
                break
            end
        end
        local note = pop.panel.note:GetText()
        Lab.Check("data", "the boss retains its path anchor and a distinct map marker", true,
            found and found.pin ~= nil and found.mapPin ~= nil)
        Lab.Check("construct", "the guidance remains accessible without changing the selected floor", true,
            found and found.floor == pop.floor[1])
        Lab.Check("data", "a compact tracker can use the original brief boss note", true,
            found and found.note:find("three side rooms", 1, true) == nil)
        Lab.Check("text", "the map presents the room-clear plan before the boss note", true,
            found and note:find("Wrex's three side rooms", 1, true) == 1
                and note:find("Overseer's Keyring", 1, true) ~= nil)
        Lab.Check("layout", "the actionable first line fits the guidance viewport", true,
            pop.panel.note:IsVisible() and pop.panel.noteScroll:GetHeight() >= 35)
        Lab.Check("control", "the usual previous and next stops remain available", true,
            pop.panel.back:IsEnabled() and pop.panel.next:IsEnabled())
    end)
    Lab.Finish(); return
end

if pose == "tank-assist-mapped" or pose == "tank-assist-mapped-forever" then
    Lab.Step("exercise a mapped route on its reviewed native artwork inventory", function()
        GetBuildInfo = function() return "1.60.1", "71427" end
        local RData, Routing, Content = A.RouteData, A.Routing, A.Content
        local forever = pose == "tank-assist-mapped-forever"
        local inst = Content.Instance(forever and 3065 or 189)
        local choices = RData.MappedChoices(inst)
        Lab.Check("data", "layout has the expected number of published variants", forever and 1 or 4, #choices)
        local chosen = choices[forever and 1 or 2]
        local mode = "mapped:" .. chosen.id
        local plan = Routing.Plan(inst, true, mode)
        Lab.Check("data", "the published variant has a bounded native route", true, #plan.steps >= 4 and #plan.steps < 120)
        Lab.Check("data", "Forever routes distinguish recorded estimates", forever, plan.approximate)
        local map = RData.MapData(inst)
        Lab.Check("data", "map composition describes native pieces", true, map.floors[1].overhead == true and #map.floors[1].pieces >= 10)
        local pop = assert(Routing.ShowPopout(inst, nil, mode))
        Lab.Check("construct", "the route opens at the source floor of this variant", true, pop:IsVisible() and pop.floor[1] == plan.floors[1])
        Lab.Check("state", "the player-selected variant is retained by the popout", mode, pop.panel.mode)
        local longest, length = 1, 0
        for index = 1, #pop.panel.points - 1 do
            local leg = Routing.PreviewLeg(pop.panel.points, index, pop.canvas:GetWidth(), pop.canvas:GetHeight())
            if leg and leg.length > length then longest, length = index, leg.length end
        end
        pop.panel:ChooseStop(longest)
        Lab.Check("construct", "the drawn preview follows bends along its map", true, pop.panel.previewLeg and pop.panel.previewLeg.length > 20)
        local atlas = A.Cartography.Art(pop.inst.instance, pop.floor)
        if atlas then
            Lab.Check("construct", "registered illustrated map is bound to the standalone canvas", true,
                pop.atlasArt == atlas and pop.atlasTexture:IsVisible())
        else
            Lab.Check("construct", "native map tiles are bound to the standalone canvas", true, pop.tiles[1] and pop.tiles[1]:IsVisible())
        end
        pop.panel.play:Click()
        Lab.Settle(.5)
        Lab.Check("interact", "preview playback follows the selected variant", true, pop.panel.playing)
    end)
    Lab.Finish(); return
end

if pose == "tracker-designer" or pose == "tracker-designer-wide" or pose == "tracker-designer-broker" or pose == "tracker-designer-inline"
    or pose == "tracker-designer-host-text" or pose == "tracker-designer-inspector" or pose == "tracker-designer-sweep" then
    Lab.BUDGET = 22
    Lab.Step("exercise the Tracker designer", function()
        if pose == "tracker-designer-sweep" then
            local captures = 0
            Screenshot = function()
                captures = captures + 1
                A_Admin.FireEvent("SCREENSHOT_SUCCEEDED")
            end
            Lab.Check("init", "Test Lab loads", true, C_AddOns.LoadAddOn("TwichUI_TestLab") == true)
            local tl = R.TestLab
            Lab.Check("init", "owner starts the Designer suite", true, tl.Adventure.StartDesigner())
            for _ = 1, 44 do
                if not tl.Runner.Active() then break end
                Lab.Settle(.5)
            end
            for _, row in ipairs(tl.Runner.last and tl.Runner.last.results or {}) do
                Lab.Check("sweep", row.id .. " " .. tostring(row.detail or ""), "pass", row.status)
            end
            Lab.Check("state", "four native capture requests include the editor and text fallback", 4, captures)
            Lab.Check("state", "design session lease released", false, tl.Adventure.DesignerActive())
            local scratch = TwichUITestLabEvidenceDB
            Lab.Check("state", "development report belongs to the designer suite", "tracker-designer",
                scratch and scratch.reports and scratch.reports[1] and scratch.reports[1].suite)
            Lab.Check("construct", "Settings is closed after the evidence pass", false, R.SettingsUI.IsShown())
            return
        end
        if pose == "tracker-designer-wide" then TwichUIDB.ui.settingsWindow = { w = 1220, h = 801 } end
        R:OpenSettings("adventureTracker")
        Lab.Settle(.2)
        local designer = R.AdventureTrackerDesigner
        local frame = designer.Frame()
        Lab.Check("construct", "settings hosts the tracker builder", true, frame:IsVisible())
        Lab.Check("construct", "sample renders actual layout", true, frame.sample.parts.portraits:IsVisible())
        designer.BeginDemo()
        designer.Preset("Tank")
        designer.Move("quests", "route", 2)
        designer.Configure("portraits", "count", 3)
        Lab.Check("construct", "route notes and overflow display", true, frame.sample.parts.route:IsVisible() and frame.sample.parts.portraits.more:IsVisible())
        Lab.Check("state", "live saved data untouched", false, A.Store.Get("trackerLayout"))
        Lab.Check("construct", "portrait limit is applied", false, frame.sample.parts.portraits.medals[4]:IsShown())
        Lab.Check("construct", "appearance keeps visible material", true, frame.appearance:IsVisible())
        Lab.Check("construct", "component library remains visible", true, frame.library:IsVisible())
        Lab.Check("state", "editing changes only the active draft", "Custom", designer.Layout().preset)
        Lab.Check("state", "arrow reorder stays in the component's row", false, designer.Shift("quests", -1))
        Lab.Check("state", "arrow reorder can move a peer later in the same row", true, designer.Shift("quests", 1))
        Lab.Check("state", "the other direction restores the same row order", true, designer.Shift("quests", -1))
        Lab.Check("state", "a row destination accepts a dragged component", true,
            frame:DropComponent("quests", frame.destinations[4]))
        local _, moved = A.TrackerLayout.Index(designer.Layout(), "quests")
        Lab.Check("state", "moving between rows preserves the component identity", 4, moved and moved.row)
        Lab.Check("state", "the preview can follow a completed run", true, designer.Sample("Final boss defeated")
            and frame.sample.parts.portraits.medals[3].defeat:IsVisible() and not frame.sample.parts.route:IsShown())
        Lab.Check("state", "the opening preview has no defeated portraits", true, designer.Sample("Start of run")
            and not frame.sample.parts.portraits.medals[1].defeat:IsShown())
        designer.Sample("During run")
        designer.Move("quests", "route", 2)
        frame.rows[1]:Click()
        Lab.Check("construct", "component inspector leaves the builder accessible", true,
            frame.editor:IsVisible() and frame.list:IsVisible() and not frame.library:IsShown()
            and frame.editor:GetLeft() > frame.builder:GetRight())
        frame.editor.close:Click()
        Lab.Check("construct", "component inspector returns to builder", false, frame.editor:IsShown())
        Lab.Check("layout", "the compact workspace keeps multiple component rows usable", true,
            frame.list:GetHeight() >= 90)
        Lab.Check("layout", "row destinations leave room for the builder heading", true,
            frame.destinations[1]:GetLeft() >= frame.builderTitle:GetRight() + 5)
        if pose == "tracker-designer-inspector" then
            designer.Preset("Compact")
            frame.rows[4]:Click()
            Lab.Check("construct", "portrait count and its sample are visible together", true,
                frame.editor.count:IsVisible() and frame.sample.parts.portraits:IsVisible())
            return
        end
        if pose == "tracker-designer-wide" then
            designer.Preset("Detailed")
            Lab.Check("layout", "a tall workspace keeps the detailed preview readable", true, frame.sample:GetScale() >= .9)
            designer.Preset("Compact")
            Lab.Check("layout", "taller Settings exposes four builder rows together", true,
                frame.list:GetHeight() >= 120 and frame.rows[4]:GetBottom() >= frame.list:GetBottom())
            Lab.Check("construct", "Compact preview shows the elapsed time and the portrait row", true,
                frame.sample.parts.time:IsVisible() and frame.sample.parts.portraits:IsVisible())
        end
        if pose == "tracker-designer-broker" or pose == "tracker-designer-host-text" or pose == "tracker-designer-inline" then
            designer.Target("broker")
            Lab.Check("state", "broker retained separate default", "Minimal", designer.Layout().preset)
            local archived = A.TrackerLayout.Preset("Minimal")
            archived.preset = "Custom"
            A.Store.Set("trackerBrokerCustomLayout", archived)
            designer.Preset("Detailed")
            designer.Preset("Custom")
            Lab.Check("state", "isolated Custom ignores the player's archived layout", true,
                A.TrackerLayout.Index(designer.Layout(), "portraits") ~= nil and A.Store.Get("trackerBrokerCustomLayout") == archived)
            Lab.Check("layout", "the overflowing builder exposes a scrollbar inside its hit region", true,
                frame.list:GetVerticalScrollRange() > 0 and frame.list.ScrollBar:IsVisible()
                and frame.list.ScrollBar:GetRight() <= frame.list:GetRight() + 1)
            designer.Preset("Questing")
            designer.Move("time", "name")
            Lab.Check("construct", "broker shows its own rows and timer", true, frame.sample.parts.time:IsVisible() and frame.sample.parts.quests:IsVisible())
            Lab.Check("state", "no broker run claimed while outside", "hidden", A.Broker.TrackerState())
            if pose == "tracker-designer-host-text" then
                designer.BrokerPreview("Standard text")
                Lab.Check("layout", "plain preview replaces the painted sample", true, frame.samplePlain:IsVisible() and not frame.sample:IsVisible())
                Lab.Check("state", "preview matches the standard feed text", A.Broker.TrackerText(designer.Layout(), frame.sampleData), frame.samplePlain:GetText())
            elseif pose == "tracker-designer-inline" then
                local plain = A.Broker.TrackerText(designer.Layout(), frame.sampleData)
                local rich = A.Broker.TrackerText(designer.Layout(), frame.sampleData, true)
                designer.BrokerPreview("Inline icons")
                Lab.Check("state", "inline preview uses the compatible broker text", rich, frame.samplePlain:GetText())
                local toggle = frame.appearance.switches.broker[3][2]
                toggle:Click()
                Lab.Check("state", "disabling rich detail previews the plain fallback", plain, frame.samplePlain:GetText())
                toggle:Click()
                Lab.Check("state", "inline icons can be restored without changing the layout", rich, frame.samplePlain:GetText())
                local scale, opacity = frame.appearance.scale.slider, frame.appearance.opacity.slider
                local oldScale, oldOpacity = scale:GetValue(), opacity:GetValue()
                scale:SetValue(60); opacity:SetValue(0)
                Lab.Check("layout", "host text ignores the scale and background of the painted view", true,
                    frame.samplePlain:GetHeight() >= frame.samplePlain:GetStringHeight()
                        and frame.sampleBox.face.parts[1]:GetAlpha() == 1)
                scale:SetValue(oldScale); opacity:SetValue(oldOpacity)
            end
        end
    end)
    Lab.Finish(); return
end

if pose == "live-sweep" or pose == "live-acceptance" then
    Lab.BUDGET = 115 -- Each native pose uses a separate filename second.
    Lab.Step("rehearse the development-only client sweep", function()
        local combined = pose == "live-acceptance"
        local requests, seconds = 0, {}
        Screenshot = function()
            requests = requests + 1
            seconds[math.floor(GetTime())] = true
            A_Admin.FireEvent("SCREENSHOT_SUCCEEDED")
        end
        GetBuildInfo = function() return "1.60.1", "71427" end
        Lab.Check("init", "Test Lab loads", true, C_AddOns.LoadAddOn("TwichUI_TestLab") == true)
        local tl = R.TestLab
        if not tl then return end
        Lab.Check("state", "live sweep starts only on request", false, tl.Adventure.Active())
        local start = combined and tl.Adventure.StartAcceptance or tl.Adventure.Start
        Lab.Check("state", "explicit start opens the sweep", true, start())
        for _ = 1, 220 do
            if not tl.Runner.Active() then break end
            Lab.Settle(.5)
        end
        local last = tl.Runner.last
        if last then
            for _, record in ipairs(last.results) do
                Lab.Check("sweep", record.id .. " " .. tostring(record.detail or ""), "pass", record.status)
            end
        end
        Lab.Check("state", "requested an image for every pose", combined and tl.Adventure.AcceptancePoseCount() or tl.Adventure.PoseCount(), requests)
        local uniqueSeconds = 0
        for _ in pairs(seconds) do uniqueSeconds = uniqueSeconds + 1 end
        Lab.Check("state", "native requests use distinct filename seconds", requests, uniqueSeconds)
        Lab.Check("state", "finished without an active runner", false, tl.Runner.Active())
        Lab.Check("state", "release sweep observer lease", false, tl.Adventure.Active())
        Lab.Check("construct", "report available after the sweep", true, tl.Window.Frame():IsShown())
        local scratch = TwichUITestLabEvidenceDB
        local suite = combined and "adventure-acceptance" or "adventure"
        Lab.Check("state", "report exported to the Lab's scratch table", true, scratch
            and scratch.schema == 2 and scratch.reports[1].suite == suite and #scratch.reports[1].reportHex > 100)
        Lab.Check("construct", "Adventure Center restored to closed", false, A.Window.IsShown())
        if combined then
            local label = ("capture.pose.%02d"):format(requests)
            local report = tl.Report.Build(last)
            Lab.Check("state", "the final Designer pose is numbered after the Adventure captures", true,
                report:find(label .. "=tracker-broker-text", 1, true) ~= nil)
            Lab.Check("state", "combined suite restores the Designer and releases capture leases", true,
                not tl.Adventure.DesignerActive() and not tl.Adventure.AcceptanceActive() and not R.SettingsUI.IsShown())
            return
        end
        Lab.Check("state", "Designer starts after Adventure in the same session", true, tl.Adventure.StartDesigner())
        for _ = 1, 12 do
            if not tl.Runner.Active() then break end
            Lab.Settle(.5)
        end
        local retained = TwichUITestLabEvidenceDB.reports
        Lab.Check("state", "both suite reports survive before a single scratch save", true, #retained == 2
            and retained[1].suite == "tracker-designer" and retained[2].suite == "adventure")
    end)
    Lab.Finish(); return
end

if pose == "ragefire-route" or pose == "ragefire-route-markers" then
    local marks = pose == "ragefire-route-markers"
    C_EncounterJournal = C_EncounterJournal or {}
    C_EncounterJournal.GetEncountersOnMap = function()
        return marks and { { encounterID = 2732, mapX = .57, mapY = .39 },
            { encounterID = 2733, mapX = .41, mapY = .57 } } or {}
    end
    Lab.Step("Ragefire boss order", function()
        local J = A.Journal
        local function Click(widget)
            widget:GetScript("OnClick")(widget, "LeftButton")
        end
        local function OpenBossOrder()
            Click(J.map.tankToggle)
            local menu, showMenu = nil, A.UI.Menu
            A.UI.Menu = function(...)
                menu = showMenu(...)
                return menu
            end
            Click(J.map.tank.choose)
            A.UI.Menu = showMenu
            for _, row in ipairs(menu and menu.items or {}) do
                if row:IsVisible() and row.text:GetText() == "Boss order" then
                    Click(row)
                    return true
                end
            end
            A.UI.CloseMenu()
            return false
        end
        A.Open("journal", { instance = 389, tab = "map" })
        Lab.Settle(.2)
        Lab.Check("construct", "route button on Ragefire's native floor", true, J.map.tankToggle:IsVisible())
        local width = J.map.view:GetWidth()
        Lab.Check("state", "preview starts closed", nil, J.RoutePreviewState())
        Lab.Check("control", "Boss order opens through the visible route chooser", true, OpenBossOrder())
        local step, total, pins = J.RoutePreviewState()
        Lab.Check("state", "starts with Oggleflint", 1, step)
        Lab.Check("state", "four suggested stops", 4, total)
        Lab.Check("state", "only pins supplied by the fixture are present", marks and 2 or 0, pins)
        local panel = J.map.preview
        Lab.Check("layout", "preview leaves map space without overlap", true, J.map.view:GetWidth() < width)
        Lab.Check("state", "first marker visibility follows the client answer", marks, panel.pins[1]:IsVisible())
        Lab.Check("state", "unknown third marker stays hidden", false, panel.pins[3]:IsVisible())
        Click(panel.next)
        Lab.Check("state", "Next advances the selected boss", 2, J.RoutePreviewState())
        Click(panel.back)
        Lab.Check("state", "Back returns to Oggleflint", 1, J.RoutePreviewState())
        Click(panel.rows[3])
        Lab.Check("state", "select a named stop directly", 3, J.RoutePreviewState())
        Click(panel.play)
        local _, _, _, playing = J.RoutePreviewState()
        Lab.Check("state", "Play starts the preview", true, playing)
        Lab.Settle(3.2)
        local last, _, _, playing = J.RoutePreviewState()
        Lab.Check("state", "playback moves to the final stop", 4, last)
        Lab.Check("state", "playback stops at the final stop", false, playing)
        Click(panel.rows[2])
        Click(panel.detailButton)
        Lab.Check("state", "opens the selected encounter tab", "bosses", J.tab)
        Lab.Check("state", "pins hide outside Map", false, panel.pins[1]:IsVisible())
        Lab.Check("state", "opens the expected encounter", "Taragaman the Hungerer", J.boss and J.boss.name)
        A.Open("journal", { instance = 389, tab = "map" })
        Click(J.map.toggle)
        Lab.Check("layout", "close restores the full-width map", width, J.map.view:GetWidth())
        Lab.Check("control", "Boss order can be opened again after closing", true, OpenBossOrder())
        Click(J.map.preview.rows[2])
        Lab.Settle(.2)
    end)
    Lab.Finish(); return
end

-- Synthetic Group Finder catalog with low-level activities and three endgame listings.
local activities = {
    [101] = { fullName = "Blackrock Depths", shortName = "Blackrock Depths", categoryID = 2, maxNumPlayers = 5, useDungeonRoleExpectations = true, minLevelSuggestion = 52, maxLevelSuggestion = 60, mapID = 1584 },
    [102] = { fullName = "Scholomance", shortName = "Scholomance", categoryID = 2, maxNumPlayers = 5, useDungeonRoleExpectations = true, minLevelSuggestion = 58, maxLevelSuggestion = 60, mapID = 2057 },
    [103] = { fullName = "Ragefire Chasm", categoryID = 2, maxNumPlayers = 5, useDungeonRoleExpectations = true, minLevelSuggestion = 13, maxLevelSuggestion = 18, mapID = 389 },
    [104] = { fullName = "Wailing Caverns", categoryID = 2, maxNumPlayers = 5, useDungeonRoleExpectations = true, minLevelSuggestion = 15, maxLevelSuggestion = 24, mapID = 43 },
    [105] = { fullName = "Ruins of Lordaeron", categoryID = 2, maxNumPlayers = 5, useDungeonRoleExpectations = true, minLevelSuggestion = 15, maxLevelSuggestion = 22, mapID = 2999 },
}
if pose == "fresh-finder-upper-spire" then
    activities[812] = { fullName = "Lower Blackrock Spire", mapID = 229, maxNumPlayers = 5,
        useDungeonRoleExpectations = true, minLevelSuggestion = 55, maxLevelSuggestion = 60 }
    activities[837] = { fullName = "Upper Blackrock Spire", mapID = 229, maxNumPlayers = 10,
        useDungeonRoleExpectations = false, minLevelSuggestion = 59, maxLevelSuggestion = 60 }
end
local function Member(name, class, role) return { name = name, level = 60, areaName = "Searing Gorge", className = class, classFilename = class:upper(), assignedRole = role,
    lfgRoles = { tank = role == "TANK", healer = role == "HEALER", dps = role == "DAMAGER" }, isLeader = false } end
local results = {
    [1] = { members = { Member("Stoneward Ironhide", "Warrior", "TANK"), Member("Rookblade Vessmark", "Rogue", "DAMAGER") }, acts = { 101 }, open = { 0, 1, 2 },
        title = "Emperor quest clear", note = "Taking the lift, then the throne room. First-timers welcome.", friendly = true },
    [2] = { members = { Member("Ashfen Greymantle", "Warrior", "TANK"), Member("Frostfern Hale", "Mage", "DAMAGER"), Member("Wildarrow Pike", "Hunter", "DAMAGER") }, acts = { 102 }, open = { 0, 1, 1 } },
    [3] = { members = { Member("Dawnmend Brightwater", "Priest", "HEALER"), Member("Emberweft Coil", "Mage", "DAMAGER") }, acts = { 101 }, open = { 1, 0, 2 } },
}
for _, r in pairs(results) do r.members[1].isLeader = true end
local ids, searches = { 1, 2, 3 }, 0
local api = C_LFGList or {}
C_LFGList = api
api.GetAvailableCategories = function() return { 2 } end
api.GetLfgCategoryInfo = function(id) if id == 2 then return { name = "Dungeons" } end end
api.GetAvailableActivities = function(id)
    if id ~= 2 then return {} end
    if activities[837] then return { 101, 102, 103, 104, 105, 812, 837 } end
    return { 101, 102, 103, 104, 105 }
end
api.GetAvailableActivityGroups = function() return {} end
api.GetActivityInfoTable = function(id) return activities[id] end
api.GetSearchResults = function() return #ids, ids end
api.GetFilteredSearchResults = api.GetSearchResults
api.GetSearchResultInfo = function(id)
    local r = results[id]
    return r and { searchResultID = id, activityIDs = r.acts, leaderName = r.members[1].name, name = r.title or "",
        comment = r.note or "", censored = false, voiceChat = "", voiceMode = 0,
        numMembers = #r.members, hasSelf = false, isDelisted = false, age = 20 * id, partyGUID = "Party-Synthetic-" .. id, numBNetFriends = 0,
        numCharFriends = 0, numGuildMates = 0, playstyle = 0, generalPlaystyle = 0, newPlayerFriendly = r.friendly == true }
end
api.GetSearchResultPlayerInfo = function(id, i) return results[id] and results[id].members[i] end
api.GetSearchResultLeaderInfo = function(id) return results[id] and results[id].members[1] end
api.GetSearchResultMemberCounts = function(id) local o = results[id].open; return { TANK_REMAINING = o[1], HEALER_REMAINING = o[2], DAMAGER_REMAINING = o[3] } end
api.GetActiveEntryInfo = function() return nil end
api.HasActiveEntryInfo = function() return false end
api.Search = function() searches = searches + 1 end
C_LFGListRoles = { GetRoles = function() return { tank = true, healer = false, dps = false } end }
UnitLevel = function() return 56 end
InCombatLockdown = function() return false end

-- Synthetic item answers: use reference names and slots, fixture level requirements and representative native icons.
-- The simulator's default item database calls every item "Unknown". These answers exercise the real item row renderer.
local CONSUMABLES = { [13446] = "Major Healing Potion", [14530] = "Heavy Runecloth Bandage", [13444] = "Major Mana Potion",
    [929] = "Healing Potion", [3385] = "Lesser Mana Potion", [4541] = "Freshly Baked Bread", [1179] = "Ice Cold Milk" }
local EQUIPMENT = {
    Head = { "HEAD", "INV_Helmet_25" }, Neck = { "NECK", "INV_Jewelry_Necklace_10" },
    Shoulder = { "SHOULDER", "INV_Shoulder_11" }, Back = { "CLOAK", "INV_Misc_Cape_11" },
    Chest = { "CHEST", "INV_Chest_Cloth_13" }, Wrist = { "WRIST", "INV_Bracer_07" },
    Hands = { "HAND", "INV_Gauntlets_05" }, Waist = { "WAIST", "INV_Belt_09" },
    Legs = { "LEGS", "INV_Pants_Cloth_07" }, Feet = { "FEET", "INV_Boots_Cloth_03" },
    Ring = { "FINGER", "INV_Jewelry_Ring_17" }, Trinket = { "TRINKET", "INV_Misc_Orb_05" },
    ["One-hand"] = { "WEAPON", "INV_Weapon_ShortBlade_05", 2 }, ["Two-hand"] = { "2HWEAPON", "INV_Hammer_10", 2 },
    ["Main hand"] = { "WEAPONMAINHAND", "INV_Sword_14", 2 }, ["Off hand"] = { "WEAPONOFFHAND", "INV_Weapon_ShortBlade_05", 2 },
    ["Held in off-hand"] = { "HOLDABLE", "INV_Misc_Book_08" }, Shield = { "SHIELD", "INV_Shield_09" },
    Ranged = { "RANGED", "INV_Weapon_Bow_07", 2 },
}
local ITEM_ART = { [13446] = "INV_Potion_54", [14530] = "INV_Misc_Bandage_12", [13444] = "INV_Potion_76", [14145] = "INV_Sword_14",
    [929] = "INV_Potion_51", [3385] = "INV_Potion_71", [4541] = "INV_Misc_Food_11", [1179] = "INV_Drink_Milk_02" }
local ARMOR_ID = { Cloth = 1, Leather = 2, Mail = 3, Plate = 4 }
local realItemInfo = C_Item and C_Item.GetItemInfo
C_Item = C_Item or {}
C_Item.GetItemInfo = function(query)
    local id = type(query) == "number" and query or type(query) == "string" and (tonumber(query) or tonumber(query:match("item:(%d+)")))
    local ref = A.Content.Item(id)
    local name = ref and ref.name or CONSUMABLES[id]
    if pose == "fresh-journal-loot" and id == 14148 then name = "Crystalline Cuffs" end
    if not name then return realItemInfo and realItemInfo(query) end
    local slot = ref and EQUIPMENT[ref.slot]
    local source = ref and ref.sources[1]
    local inst = source and source.instance and A.Content.Instance(source.instance)
    local min = inst and inst.levels and math.max(1, inst.levels[1] - 2) or 55
    local classID = slot and (slot[3] or 4) or 0
    local quality = ref and (ref.quality or 3) or 1
    local link = "|cffa335ee|Hitem:" .. id .. "::|h[" .. name .. "]|h|r"
    local icon = ITEM_ART[id] or (slot and slot[2]) or "INV_Misc_Gem_01"
    return name, link, quality, min + 4, min, classID == 2 and "Weapon" or classID == 4 and "Armor" or "Consumable",
        ref and (ref.armor or ref.slot or "Miscellaneous") or "Supply", 20, slot and "INVTYPE_" .. slot[1] or "",
        [[Interface\Icons\]] .. icon, 100, classID, ref and ARMOR_ID[ref.armor] or 0
end
C_Item.GetItemCount = function(id) if id == 13446 then return 2 end if id == 14530 then return 10 end return 0 end

-- Synthetic instance and roster.
local where = { inside = false }
local realInstanceInfo = GetInstanceInfo
GetInstanceInfo = function()
    if where.inside then
        if where.short then return "Ragefire Chasm", "party", 1, "Normal", 5, 0, false, 389 end
        if where.spire then return "Blackrock Spire", "party", 1, "Normal", 10, 0, false, 229 end
        return "Blackrock Depths", "party", 1, "Normal", 5, 0, false, 230
    end
    return realInstanceInfo()
end
local party = false
local realExists, realUnitName, realGUID, realClass = UnitExists, GetUnitName, UnitGUID, UnitClass
UnitExists = function(u) if party and u == "party1" then return true end return realExists(u) end
GetUnitName = function(u, full) if party and u == "party1" then return "Dawnmend Brightwater" end return realUnitName(u, full) end
UnitGUID = function(u) if party and u == "party1" then return "Player-0-00000001" end return realGUID(u) end
UnitClass = function(u) if party and u == "party1" then return "Priest", "PRIEST", 5 end return realClass(u) end
GetNumGroupMembers = function() return party and 2 or 0 end
IsInGroup = function() return party end
IsInRaid = function() return false end

local W = A.Window
if pose == "tank-assist-wailing-overhead" or pose == "tank-assist-position" then
    Lab.Step("compact route evidence", function()
        local wailing = pose == "tank-assist-wailing-overhead"
        if wailing then GetBuildInfo = function() return "1.60.1", "71427" end end
        local inst = A.Content.Instance(wailing and 43 or 389)
        local pop = A.Routing.ShowPopout(inst)
        Lab.Settle(.1)
        Lab.Check("construct", "standalone map and playback footer are visible", true, pop and pop:IsVisible() and pop.panel.play:IsVisible())
        Lab.Check("layout", "map occupies most of the window", true, pop.view:GetHeight() > pop:GetHeight() * .6)
        Lab.Check("state", "player marker starts hidden", false, pop.player:IsShown())
        pop.zoomIn:Click()
        Lab.Check("state", "zoom changes the shared canvas", 1.25, pop.zoom)
        pop.panX = 9999
        pop:Transform()
        Lab.Check("state", "pan clamps to the art bounds", true, pop.panX < 9999 and pop.panX >= 0)
        pop.fit:Click()
        Lab.Check("state", "fit clears pan at initial zoom", true, pop.zoom == 1 and pop.panX == 0 and pop.panY == 0)
        Lab.Check("layout", "fit leaves room for the map header and zoom controls", true,
            pop.mapViewport:GetTop() < pop.view:GetTop() - 30 and pop.mapViewport:GetRight() < pop.zoomIn:GetLeft())
        if wailing then
            Lab.Check("state", "all native Wailing overhead tiles identified", 47, #pop.backdrop[3])
            local observed = 0
            for _, point in ipairs(pop.panel.points) do if point.pinSource == "observed" then observed = observed + 1 end end
            Lab.Check("state", "all observed boss landmarks including the river remain", 8, observed)
            Lab.Check("state", "the verified entrance continues to the first ritual ledge", true,
                pop.panel.plan.partialGeometry and pop.panel.previewLeg and pop.panel.previewLeg.length > 0)
            pop.panel:ChooseStop(3)
            Lab.Check("state", "the western branch follows the winding climb", 31, #pop.panel.previewLeg)
            pop.panel:ChooseStop(1)
            for _ = 1, 5 do pop.panel.next:Click() end
            Lab.Check("state", "current cue is the eastern Lord Pythas landmark", "Lord Pythas", pop.panel.points[pop.panel.step].name)
            Lab.Check("state", "the validated eastern corridor has all ten bends", 12, #pop.panel.previewLeg)
            Lab.Check("construct", "the active corridor uses outlined lines and repeated arrows", true,
                pop.panel.mapPainter:Counts() > 0 and pop.panel.activeArrowCount >= 2)
            local marker = pop.panel.markers[6]
            local skull = pop:CreateTexture(nil, "ARTWORK")
            skull:Hide(); skull:SetTexture(R.PATH .. [[media\reminders\gallery\reminder-curse-skull-small.tga]])
            Lab.Check("construct", "an encounter marker uses the skull texture", true,
                marker:IsVisible() and marker.point.boss ~= nil and skull:GetTexture() ~= nil and
                marker.icon:GetTexture() == skull:GetTexture())
            local viewportSize = marker:GetWidth() * marker:GetEffectiveScale()
            pop.zoomIn:Click()
            Lab.Check("layout", "markers retain a readable fixed screen size when zooming", true,
                math.abs(marker:GetWidth() * marker:GetEffectiveScale() - viewportSize) < .05)
            pop.fit:Click()
            pop.panel.next:Click()
            Lab.Check("state", "Skum continues west through the southern passage", 8, #pop.panel.previewLeg)
            pop.panel.next:Click()
            Lab.Check("state", "the jump breaks the ordinary walk and offers a separate continuation", true,
                A.Routing.PreviewLeg(pop.panel.points, 8, 100, 100).length == 0
                and #pop.panel.previewLeg == 6 and pop.panel.play:GetText() == "Continue")
            pop.panel.back:Click()
            pop.panel.play:Click()
            Lab.Settle(2.05)
            Lab.Check("state", "full playback waits at the jump until the player continues", true,
                pop.panel.step == 8 and not pop.panel.playing and pop.panel.play:GetText() == "Continue")
            pop.panel.play:Click()
            Lab.Settle(2.05)
            Lab.Check("state", "continue previews only the far corridor before reaching Serpentis", true,
                pop.panel.step == 9 and pop.panel.points[9].name == "Lord Serpentis")
            pop.panel:ShowTrackerStep("prebuilt", 9, false)
            Lab.Check("state", "the upper corridor survives omitting the co-located quest", true, pop.panel.previewLeg and pop.panel.previewLeg.length > 0)
            pop.panel:ShowTrackerStep("prebuilt", 12, true)
            Lab.Check("state", "the central stream return is a split corridor", 8, #pop.panel.previewLeg)
            pop.panel:ShowTrackerStep("prebuilt", 13, true)
            Lab.Check("state", "the first escort corridor continues to the final ritual chamber", 13, #pop.panel.previewLeg)
            pop.panel:ShowTrackerStep("prebuilt", 6, true)
        else
            local position = { instance = 389, mapID = 213, x = .655, y = .32, facing = math.pi / 4,
                confidence = "direct", source = "ui-map", status = "live", timestamp = GetTime() }
            pop:Position(position)
            Lab.Check("state", "synthetic matching floor displays the player marker", true, pop.player:IsShown())
            local routeLayer = pop.panel.mapPainter.parent
            Lab.Check("layout", "the player glyph renders above route markers in the clipped viewport", true,
                pop.player:GetParent() == pop.mapViewport and pop.player:GetFrameLevel() > routeLayer:GetFrameLevel() + 1
                    and pop.player.arrow:IsShown())
            local physicalSize = pop.player:GetWidth() * pop.player:GetEffectiveScale()
            pop.zoomIn:Click()
            Lab.Check("layout", "zoom preserves the player's screen size", true,
                math.abs(pop.player:GetWidth() * pop.player:GetEffectiveScale() - physicalSize) < .05)
            pop.fit:Click()
            position.timestamp = position.timestamp - 10
            pop:Position(position)
            Lab.Check("state", "stale position removes the marker", false, pop.player:IsShown())
            pop:Position({ instance = 389, status = "unavailable", reason = "restricted", area = "Searing Blade Chamber" })
            Lab.Check("state", "the popout uses an available native area as text", true,
                pop.areaLabel:IsVisible() and pop.areaLabel:GetText() == "Current area · Searing Blade Chamber")
            Lab.Check("state", "an area must never show a fake position marker", false, pop.player:IsShown())
            position.timestamp = GetTime()
            pop:Position(position)
            Lab.Check("state", "direct position is used when it becomes available", true,
                pop.player:IsShown() and not pop.areaLabel:IsVisible())
            pop.panel.next:Click()
            Lab.Check("state", "route advances by manual request", 2, pop.panel.step)
        end
    end)
    Lab.Finish(); return
end

if pose == "dungeon-area-cue" then
    Lab.Step("present native area text without a coordinate", function()
        A.Open("journal", { instance = 389, tab = "map" })
        Lab.Settle(.1)
        local map = A.Journal.map
        local area = { instance = 389, status = "unavailable", reason = "restricted", area = "Test cavern" }
        map.onPosition(area)
        Lab.Check("state", "map caption begins with the available named area", true,
            map.caption:GetText():find("Current area · Test cavern", 1, true) == 1)
        Lab.Check("state", "an area never paints a player marker", false, map.playerPin:IsShown())
        area.instance = 36
        map.onPosition(area)
        Lab.Check("state", "another dungeon never inherits this area", false,
            map.caption:GetText():find("Test cavern", 1, true) ~= nil)
        area.instance = 389
        map.onPosition(area)
        local pop = A.Routing.ShowPopout(A.Content.Instance(389))
        A.Window.Hide()
        local step = pop.panel.step
        Lab.Check("state", "outside the run the live area cue starts hidden", false, pop.areaLabel:IsVisible())
        pop:Position(area)
        Lab.Check("text", "Dungeon Routes repeats the same plain area cue", "Current area · Test cavern", pop.areaLabel:GetText())
        Lab.Check("construct", "the compact area's cue renders without a fabricated location", true,
            pop.areaLabel:IsVisible() and not pop.player:IsShown())
        Lab.Check("state", "named area updates never advance a route", step, pop.panel.step)
        pop:Position({ status = "unavailable", reason = "floor", instance = 389 })
        Lab.Check("state", "an unavailable area clears the compact cue", false, pop.areaLabel:IsVisible())
        pop:Position(area)
        Lab.Settle(.1)
    end)
    Lab.Finish(); return
end

if pose == "tank-assist-razorfen-downs" then
    Lab.Step("Razorfen Downs prebuilt guide", function()
        local pop = A.Routing.ShowPopout(A.Content.Instance(129))
        local panel = pop and pop.panel
        Lab.Check("construct", "the native Razorfen floor hosts the guide", 300, pop and pop.floor[1])
        Lab.Check("construct", "the first native floor tile is visible", true, pop.tiles[1]:IsVisible())
        Lab.Check("state", "the route starts at the thorn tunnel", "Thorn tunnel", panel.points[1].name)
        Lab.Check("state", "the guide includes eight cues", 8, panel and #panel.points)
        Lab.Check("state", "the guide draws no inferred walking geometry", 0, panel.mapPainter:Counts())
        panel:ChooseStop(4)
        Lab.Check("state", "preparation identifies Scourge of the Downs", 3523, panel.points[panel.step].quest)
        panel.next:Click()
        Lab.Check("state", "the escort checkpoint identifies Extinguishing the Idol", 3525, panel.points[panel.step].quest)
        panel:ChooseStop(8)
        Lab.Check("construct", "the final boss and mapped instruction remain visible", true,
            pop.boss:IsVisible() and pop.boss:GetText() == "Amnennar the Coldbringer")
        Lab.Check("construct", "the final stop disables further advance", false, panel.next:IsEnabled())
    end)
    Lab.Finish(); return
end

if pose == "tank-assist-blackfathom" then
    Lab.Step("Blackfathom prebuilt landmark guide", function()
        local inst = A.Content.Instance(48)
        local pop = A.Routing.ShowPopout(inst)
        local panel = pop and pop.panel
        Lab.Check("construct", "route opens in the compact window", true, pop and pop:IsVisible() and panel:IsVisible())
        Lab.Check("state", "starts at the flooded cavern", "Flooded first cavern", panel.points[1].name)
        Lab.Check("state", "complete order includes the quest detours", 11, #panel.points)
        Lab.Check("state", "there is no inferred walking geometry", true, panel.plan.coverage == "landmarks" and not panel.plan.partialGeometry and #panel.markers == 0)
        Lab.Check("state", "the first NPC detour uses the indexed quest ID", 1198, panel.points[4].quest)
        Lab.Check("state", "the core detour uses the indexed quest ID", 6921, panel.points[8].quest)
        panel:ShowTrackerStep("prebuilt", 8, false)
        Lab.Check("state", "the braziers remain after skipping the optional quest notes", "Four altar fires", panel.points[8].name)
        panel.next:Click()
        Lab.Check("state", "the final step reaches the verified hydra encounter", "Aku'mai", panel.points[panel.step].name)
        panel.back:Click()
    end)
    Lab.Finish(); return
end

if pose == "tank-assist-zulfarrak" or pose == "tank-assist-popout" then
    Lab.Step("inspect a prebuilt route in the standalone map", function()
        local zf = pose == "tank-assist-zulfarrak"
        local instance, floor = zf and 209 or 36, zf and 219 or 291
        A.Open("journal", { instance = instance, tab = "map", tankAssist = true })
        local panel = A.Journal.map.tank
        Lab.Check("construct", "preview opens the native dungeon art", floor, panel.floor)
        Lab.Check("construct", "Pop Out Map action is visible", true, panel.pop:IsVisible())
        panel.pop:Click()
        local route = A.Routing.Popout()
        W.Hide()
        Lab.Check("construct", "standalone map stays visible when the Journal closes", true, route:IsVisible() and route.panel:IsVisible())
        Lab.Check("construct", "the standalone frame is movable and resizable", true, route:IsMovable() and route:IsResizable())
        Lab.Check("state", "standalone Tracker action explains why preview is the only option outside a run", false, route.guidance:IsEnabled())
        route.approachToggle:Click()
        Lab.Check("construct", "drawn routes also have an ordered list of selectable stops", true,
            route.stops:IsVisible() and not route.canvas:IsShown())
        local oldFloor = route.floor
        route.stops.rows[2]:Click()
        route.approachToggle:Click()
        Lab.Check("state", "switching back to the map keeps the chosen stop and floor", true,
            route.panel.step == 2 and route.floor == oldFloor and route.canvas:IsVisible())
        route:SetSize(560, 460)
        Lab.Settle(.15)
        Lab.Check("layout", "compact layout gives the instruction at least 300 units", true, route.panel.noteScroll:GetWidth() > 300)
        Lab.Check("layout", "compact layout keeps the step caption inside the window", true, route.panel.caption:GetRight() < route:GetRight())
        route:SetSize(760, 515)
        route.restart:Click()
        route.panel.play:Click()
        Lab.Settle(.8)
        route.panel.play:Click()
        Lab.Check("state", "pausing preserves the elapsed motion", true,
            not route.panel.playing and route.panel.elapsed and route.panel.elapsed > 0 and route.panel.play:GetText() == "Resume")
        route.panel.play:Click()
        Lab.Settle(1.35)
        Lab.Check("state", "resuming advances the same segment", 2, route.panel.step)
        route.restart:Click()
        Lab.Check("state", "restart returns to the entrance and stops playback", true, route.panel.step == 1 and not route.panel.playing)
        A.Store.Set("routeMapOpacity", 40)
        A.Store.Set("routeMapScale", .8)
        route.ApplyAppearance()
        Lab.Check("layout", "opacity changes the material only", true,
            math.abs(route.face.parts[1]:GetAlpha() - .4) < .002
            and math.abs(route.view.face.parts[1]:GetAlpha() - .4) < .002 and route.panel.note:GetAlpha() == 1)
        A.Store.Set("routeMapOpacity", 0)
        route.ApplyAppearance()
        Lab.Check("layout", "zero opacity clears the underlay and preserves the map and footer text", true,
            route.chart:GetAlpha() == 0 and route.view.face.parts[1]:GetAlpha() == 0
            and route.tiles[1]:GetAlpha() == 1 and route.panel.caption:GetAlpha() == 1)
        Lab.Check("layout", "map scale changes independently of Tracker", true, math.abs(route:GetScale() - .8) < .002)
        for _ = 1, zf and 4 or 5 do route.panel.next:Click() end
        if zf then
            Lab.Check("state", "Zul’Farrak route reaches the verified pyramid cue", "Defend the pyramid stairs", route.panel.points[route.panel.step].name)
        else
            route.panel.details:Click()
            Lab.Check("state", "the standalone art changes floors at the Foundry", 292, route.floor[1])
        end
        A.Store.Set("routeMapOpacity", 75); A.Store.Set("routeMapScale", 1)
        route.ApplyAppearance()
    end)
    Lab.Finish(); return
end

if pose == "tank-assist-ragefire-popout" or pose == "tank-assist-compact" then
    Lab.Step("open the standalone map over play", function()
        local route = assert(A.Routing.ShowPopout(A.Content.Instance(389), 213))
        W.Hide()
        Lab.Settle(.3)
        if pose == "tank-assist-ragefire-popout" then
            Lab.Check("layout", "the step text leaves room for its scroll bar", true,
                route.panel.noteScroll:GetRight() < route.panel.noteScroll.ScrollBar:GetRight())
            return
        end
        local width = route:GetWidth()
        route.collapse:Click()
        Lab.Settle(.3)
        Lab.Check("construct", "compact view keeps the step controls over the map", true,
            route.compact and route.panel.next:IsVisible() and route.miniBossCard:IsVisible() and route.canvas:IsVisible())
        Lab.Check("state", "compact view is smaller", true, route:GetWidth() < width)
        route.panel.next:Click()
        Lab.Check("state", "stepping works in compact view", 2, route.panel.step)
        route.expand:Click()
        Lab.Check("construct", "expanding restores the full window", true,
            not route.compact and route:GetWidth() == width and route.gear:IsVisible() and route.panel.next:IsVisible())
        route.collapse:Click()
        Lab.Settle(.3)
        Lab.Check("layout", "the resize grip sits above the map and its cards", true,
            route.resize:IsVisible() and route.resize:GetFrameLevel() > route.miniSteps:GetFrameLevel()
            and route.miniSteps:GetRight() <= route.resize:GetLeft())
    end)
    Lab.Finish(); return
end

if pose == "tank-assist-kills" then
    Lab.Step("follow boss kills on the standalone map", function()
        R:SetEnabled("adventureCenter", true)
        A.Open("journal", { instance = 389, tab = "map" })
        Lab.Settle(.15)
        where.inside, where.short = true, true
        Event("PLAYER_ENTERING_WORLD", false, false)
        local inst = A.Content.Instance(389)
        local route = assert(A.Routing.ShowPopout(inst, 213))
        W.Hide()
        Lab.Settle(.3)
        Lab.Check("state", "no band before the first kill", nil, route.panel.stretch)
        local run = assert(A.Runs.Current(), "no run")
        local boss = A.Content.Boss(A.Runs.Content(run), "Oggleflint")
        run.kills[boss.key] = { t = time() }
        A.Tracker.Update({ kill = true })
        Lab.Settle(.3)
        Lab.Check("state", "the step moves to the killed boss", 3, route.panel.step)
        Lab.Check("construct", "the stretch to the next boss is marked", true,
            route.panel.stretch ~= nil and route.stretchText == "Roughly between Oggleflint and Taragaman the Hungerer")
        route.panel.back:Click()
        A.Tracker.Update({ kill = true })
        Lab.Check("state", "a manual step holds until the next kill", 2, route.panel.step)
        route.panel.next:Click()
        local function BossIcon()
            for _, marker in ipairs(route.panel.markers) do
                local boss = marker:IsShown() and marker.point.boss and A.Content.BossByKey(route.inst, marker.point.boss)
                if boss and boss.name == "Taragaman the Hungerer" then return marker end
            end
        end
        local small = assert(BossIcon(), "no boss icon"):GetWidth()
        route:Zoom(4)
        Lab.Settle(.2)
        Lab.Check("layout", "icons grow when zoomed in", true, BossIcon():GetWidth() > small * 1.4)
        BossIcon():Click("RightButton")
        Lab.Settle(.2)
        Lab.Check("construct", "right-click keeps the step", 3, route.panel.step)
        A.UI.CloseMenu()
        route:ResetView()
        route.panel.next:Click()
        local from = route.panel.step
        route.panel.play:Click()
        Lab.Settle(4.4)
        Lab.Check("state", "one press of Play walks one step", from + 1, route.panel.step)
        Lab.Check("state", "and waits there", false, route.panel.playing and true or false)
    end)
    Lab.Finish(); return
end

if pose == "progression-key-guide" then
    Lab.Step("follow a verified key source from progression", function()
        A.Open("progression")
        local pg = A.Progression
        Lab.Check("construct", "the long-term milestone tab is visible", true, pg.longTab:IsVisible())
        pg.longTab:Click()
        Lab.Check("construct", "key milestones are visible", true, pg.keyList:IsVisible() and #pg.keyList.data > 0)
        local index
        for i, data in ipairs(pg.keyList.data) do if data.key.item == 11000 then index = i; break end end
        local item = index and pg.keyList.data[index]
        Lab.Check("state", "Shadowforge Key is available as a milestone", 11000, item and item.key.item)
        local quest = item and pg.KeyGuide(item, "Horde")
        Lab.Check("state", "the key guide uses the exact rewarded quest", 3802, quest and quest.quest.id)
        pg.keyList:ScrollTo(index)
        local row = pg.keyList.rows[index - pg.keyList.offset]
        row:Click()
        Lab.Check("construct", "the exact key requirement opens", true, pg.guide:IsVisible() and pg.guide.title:GetText() == "Shadowforge Key")
        pg.guide.action:Click()
        Lab.Check("state", "the key guide opens the exact quest's Journey", true,
            W.page == "journal" and A.Journal.questID == 3802 and A.Journal.questTree.want)
        A.Open("progression"); pg.longTab:Click(); pg.keyList:ScrollTo(index); pg.keyList.rows[index - pg.keyList.offset]:Click()
        Lab.Check("construct", "milestone callout reopens without changing completion", true, pg.guide:IsVisible())
        Lab.Check("construct", "the key requirement fits", true, pg.guide.nextStep:GetStringHeight() <= pg.guide.nextStep:GetHeight())
    end)
    Lab.Finish(); return
end

if pose == "tank-assist-prebuilt" or pose == "tank-assist-ragefire-path"
    or pose == "tank-assist-active-path" or pose == "tank-assist-foundry" then
    Lab.Step("browse and activate prebuilt route guidance", function()
        local J, T = A.Journal, A.Tracker
        A.Open("journal", { instance = 389, tab = "map", tankAssist = true })
        Lab.Settle(.15)
        local panel = J.map.tank
        Lab.Check("state", "Ragefire has nine source-checked cues", 9, #panel.points)
        Lab.Check("state", "the mapped entrance leg follows multiple bends", true, panel.previewLeg and #panel.previewLeg > 2)
        panel.detours:Click()
        Lab.Check("state", "the optional quest can be skipped", 8, #panel.points)
        panel.detours:Click()
        panel.play:Click()
        Lab.Settle(2.2)
        Lab.Check("state", "preview animates cue progression", 2, panel.step)
        Lab.Check("state", "second cue is a pull", "pull", panel.points[panel.step].kind)
        panel.play:Click()
        if pose == "tank-assist-ragefire-path" then
            panel.next:Click()
            panel.next:Click()
            Lab.Check("state", "the mapped quest detour opens at the Oggleflint stop", 5722, panel.points[panel.step].quest)
            Lab.Check("construct", "the quest plan is available from the preview", true, panel.details:IsShown())
            Lab.Check("construct", "the quest cue fits without scrolling",
                true, panel.note:GetStringHeight() <= panel.noteScroll:GetHeight())
            Lab.Check("state", "the route stays on the native Ragefire floor", 213, panel.floor)
            return
        end
        where.inside, where.short = true, true
        Event("PLAYER_ENTERING_WORLD", false, false)
        Lab.Check("state", "prebuilt route can start on the actual tracked run", true, T.StartRoute("prebuilt", false))
        local step, length = T.RouteState()
        Lab.Check("state", "Tracker honours the chosen detours", true, step == 1 and length == 8)
        T.StepRoute(1)
        local frame = _G.TwichUIAdventureTracker
        Lab.Check("construct", "Tracker shows the selected pull cue", true, frame.route.title:GetText():find("Pull", 1, true) ~= nil)
        T.StepRoute(1)
        local run = A.Runs.Current()
        local oggleflint = A.Content.Boss(A.Runs.Content(run), "Oggleflint")
        run.kills[oggleflint.key] = { t = time() }
        T.Update({ kill = true })
        Lab.Check("state", "a confirmed defeat advances past the active boss", 4, T.RouteState())
        frame.route.map:Click()
        Lab.Settle(.15)
        local pop = A.Routing.Popout()
        Lab.Check("construct", "Map opens the standalone guidance", true, pop and pop:IsVisible())
        Lab.Check("state", "standalone guidance follows the tracker step", 4, pop.panel.step)
        Lab.Check("state", "the standalone map exposes the following state", true,
            pop.guidance:IsEnabled() and pop.guidance:GetText() == "Following")
        pop.guidance:Click()
        Lab.Check("state", "leaving preview follow does not discard the active tracker route", true,
            not pop.follow and T.RouteState() == 4 and pop.guidance:GetText() == "Track run")
        pop.guidance:Click()
        Lab.Check("state", "the map can reconnect directly at the selected live stop", true,
            pop.follow and T.RouteState() == 4)
        pop.panel.next:Click()
        Lab.Check("state", "standalone next advances the tracker", 5, T.RouteState())
        frame.route.back:Click()
        Lab.Check("state", "tracker back advances the standalone map", 4, pop.panel.step)
        -- the bar's "Dungeon map" button shows and hides the popout for the current dungeon
        local inst = A.Runs.Content(A.Runs.Current())
        Lab.Check("state", "the snapshot offers the map button for this dungeon", "Map", T.Snapshot(A.Runs.Current()).map)
        Lab.Check("state", "the snapshot says the map is open", true, T.Snapshot(A.Runs.Current()).mapOpen)
        T.ToggleDungeonMap()
        Lab.Check("state", "the bar button hides the open map", nil, A.Routing.Popout())
        T.ToggleDungeonMap()
        Lab.Check("state", "the bar button shows it again for the same dungeon", inst, A.Routing.Popout() and A.Routing.Popout().inst)
        pop = A.Routing.Popout()
        pop.OpenJournal()
        Lab.Check("state", "the live map opens to the active Tracker cue", 4, panel.step)
        Lab.Check("state", "the live map preserves Tracker quest detour choice", false, panel.includeDetours)
        T.CloseRoute()
        Lab.Check("state", "guidance restarts only on request", nil, T.RouteState())
        Lab.Check("state", "the same run resumes its matching prebuilt stop on request", true,
            T.StartRoute("prebuilt", false) and T.RouteState() == 4)
        if pose == "tank-assist-active-path" then
            W.Hide()
            A.Store.Set("trackerCompact", true)
            T.Update({ settings = true })
            Lab.Check("construct", "prebuilt guidance stays visible on the compact Tracker",
                true, frame.route:IsVisible() and frame.route.map:IsVisible())
            Lab.Check("construct", "the entire active instruction fits above the frame edge",
                true, frame.route.note:GetStringHeight() <= frame.route.note:GetHeight())
            return
        end
        A.Open("journal", { instance = 36, tab = "map", tankAssist = true })
        Lab.Settle(.15)
        Lab.Check("state", "Tracker action requires the same dungeon", false, panel.track:IsEnabled())
        Lab.Check("state", "Deadmines starts on the first authentic floor", 291, panel.floor)
        for _ = 1, 4 do panel.next:Click() end
        panel.play:Click()
        Lab.Settle(2.2)
        Lab.Check("state", "playback pauses at the floor transition", true, not panel.playing and panel.floor == 291)
        Lab.Check("construct", "the floor transition cue fits without scrolling",
            true, panel.note:GetStringHeight() <= panel.noteScroll:GetHeight())
        Lab.Check("state", "selected transition starts from the original floor", 292, panel.points[panel.step].toFloor)
        if pose == "tank-assist-foundry" then return end
        panel.details:Click()
        Lab.Check("state", "transition opens the next native floor", 292, J.map.data.floors[J.floor][1])
        panel.back:Click()
        Lab.Check("state", "moving backwards returns to the origin floor", 291, panel.floor)
        panel.details:Click()
    end)
    Lab.Finish(); return
end

if pose == "tank-assist-spire-wings" or pose == "tank-assist-gnomeregan-transition" or pose == "tank-assist-alcaz-sequence"
    or pose == "tank-assist-scarlet-wings" then
    Lab.Step("verify dungeon-specific route stops and guidance", function()
        local T, C = A.Tracker, A.Content
        local id = ({ ["tank-assist-spire-wings"] = 1229, ["tank-assist-gnomeregan-transition"] = 90,
            ["tank-assist-alcaz-sequence"] = 2994, ["tank-assist-scarlet-wings"] = 189 })[pose]
        local inst = C.Instance(id)
        for _, candidate in ipairs(C.Available()) do
            if candidate.kind == "dungeon" then Lab.Check("data", candidate.name .. " has a prebuilt route", true, A.RouteData.Get(candidate) ~= nil) end
        end
        if id == 1229 then
            GetSubZoneText = function() return "" end
            GetMinimapZoneText = function() return "" end
            where.inside, where.spire = true, true
            Event("PLAYER_ENTERING_WORLD", false, false)
            local run = A.Runs.Current()
            Lab.Check("state", "entry resolves to the shared game map", 229, run and run.instance)
            Lab.Check("state", "the proper wing can be chosen without any prior boss kill", true, T.CanStartRoute(inst))
            Lab.Check("state", "guidance starts at the selected Upper Spire stop", true,
                T.StartRoute("prebuilt", true, inst, 4) and T.RouteState() == 4)
            T.CloseRoute()
            Lab.Check("state", "the run's checkpoint resumes the explicitly chosen wing before a kill", true,
                T.StartRoute() and T.RoutePreview(inst) == "prebuilt" and T.RouteState() == 4)
            T.OpenRouteMap()
            local pop = A.Routing.Popout()
            Lab.Check("state", "the opened map follows Upper Spire", true, pop and pop.inst == inst and pop.panel.step == 4)
            Event("BOSS_KILL", nil, "Highlord Omokk")
            Lab.Check("state", "a confirmed Lower encounter disambiguates the wing", 229, A.Runs.Content(run).id)
            Lab.Check("state", "guidance switches to the verified wing", "prebuilt", T.RoutePreview(C.Instance(229)))
            Lab.Check("state", "another wing and other dungeons cannot be selected after the kill", false,
                T.CanStartRoute(inst) or T.CanStartRoute(C.Instance(389)))
            T.OpenRouteMap()
            Lab.Check("state", "the map follows the corrected wing", 229, A.Routing.Popout().inst.id)
            return
        end
        local pop = A.Routing.ShowPopout(inst)
        Lab.Check("construct", "standalone route is visible", true, pop and pop:IsVisible())
        if not pop then return end
        local panel = pop.panel
        local stops = panel.StopChoices()
        Lab.Check("state", "every ordered landmark is selectable", #panel.points, #stops)
        if id == 90 then
            stops[4].action()
            Lab.Check("state", "transition origin has a native floor and labels next floor", true,
                pop.floor[1] == 226 and panel.points[4].toFloor == 227 and panel.play:GetText() == "Continue")
            panel.play:Click()
            Lab.Check("state", "transition opens the next floor's authentic art", true,
                panel.step == 5 and pop.floor[1] == 227)
            panel:ChooseStop(4)
        elseif id == 2994 then
            Lab.Check("construct", "landmark list fills the viewport when interior art is unavailable", true,
                pop.stops:IsVisible() and not pop.canvas:IsShown() and pop.stops.data == panel.points)
            panel:ChooseStop(4)
            panel.play:Click()
            Lab.Settle(2.2)
            Lab.Check("state", "playback pauses for the security stairs", true, panel.step == 5 and not panel.playing)
            panel.play:Click()
            Lab.Check("state", "Continue previews the following encounter", 6, panel.step)
            pop.stops:ScrollTo(8)
            pop.stops.rows[8 - pop.stops.offset]:Click()
            Lab.Check("state", "the quest detour comes before the key drop", true,
                panel.points[8].quest == 96335 and panel.points[9].boss ~= nil)
        else
            pop.stops:ScrollTo(9)
            pop.stops.rows[9 - pop.stops.offset]:Click()
            Lab.Check("state", "chooses the locked Armory route directly", true, panel.step == 9
                and panel.note:GetText():find("Scarlet Key", 1, true) ~= nil)
            Lab.Check("state", "Library and Cathedral have separate entries", true,
                stops[5].text:find("Library", 1, true) and stops[11].text:find("Cathedral", 1, true) ~= nil)
        end
        Lab.Check("state", "no unverified coordinates are drawn", nil, panel.points[panel.step].x)
        Lab.Check("construct", "the cue has a visible caption and a scrollable instruction",
            true, panel.caption:IsVisible() and panel.noteScroll:IsVisible() and panel.note:GetText() ~= "")
    end)
    Lab.Finish(); return
end

if pose == "tank-assist-record" or pose == "tank-assist-preview" or pose == "tank-assist-tracker" then
    Lab.Step("record, preview, and use an owner-marked Ragefire route", function()
        local J, T, recorder = A.Journal, A.Tracker, A.RouteRecording
        A.Open("journal", { instance = 389, tab = "map", tankAssist = true })
        Lab.Settle(.15)
        local panel = J.map.tank
        Lab.Check("state", "recording is disabled outside Ragefire", false, panel.canRecord)
        where.inside, where.short = true, true
        Event("PLAYER_ENTERING_WORLD", false, false)
        A.Open("journal", { instance = 389, tab = "map", tankAssist = true })
        Lab.Settle(.15)
        Lab.Check("construct", "the route recorder and its map are visible together", true, panel:IsVisible() and J.map.view:IsVisible())
        Lab.Check("state", "recording is enabled in Ragefire", true, panel.canRecord)
        panel:StartPrivateRecording()
        Lab.Check("state", "recording begins with an unsaved draft", true, recorder.Draft() ~= nil and not A.Store.HasRoute())
        C_Map.GetBestMapForUnit = function() return 213 end
        C_Map.GetPlayerMapPosition = function()
            return { GetXY = function() return .38, .47 end }
        end
        panel.input:SetText("Wait here for the group.")
        panel.here:Click()
        Lab.Check("state", "one mark cannot be saved", false, panel.save:IsEnabled())
        C_Map.GetPlayerMapPosition = function() return nil end
        panel.here:Click()
        Lab.Check("state", "a withheld position suggests marking the map", true,
            panel.status:GetText():find("manual mark", 1, true) ~= nil)
        panel.manual:Click()
        local map = J.map.page
        local scale = map:GetEffectiveScale()
        GetCursorPosition = function()
            return (map:GetLeft() + map:GetWidth() * .52) * scale, (map:GetTop() - map:GetHeight() * .55) * scale
        end
        panel.input:SetText("Gather on the far side before pulling.")
        panel.mapClick:GetScript("OnClick")()
        Lab.Check("state", "native and manual marks retain their origin", true,
            panel.points[1].source == "native" and panel.points[2].source == "manual")
        local mark = panel.points[2]
        Lab.Check("state", "a scaled map click maps to the correct point", true,
            math.abs(mark.x - .52) < .0001 and math.abs(mark.y - .55) < .0001 and not panel.mapClick:IsShown())
        Lab.Check("state", "the second mark enables saving", true, panel.save:IsEnabled())
        if pose == "tank-assist-record" then return end
        panel.save:Click()
        Lab.Check("state", "save opens the private route preview", true,
            recorder.Get(389, 213) ~= nil and panel.mode == "recorded" and #panel.points == 2 and panel.play:IsVisible())
        panel.play:Click()
        Lab.Settle(2.2)
        Lab.Check("state", "playback stops on the final mark", true, panel.step == 2 and not panel.playing)
        if pose == "tank-assist-preview" then return end
        panel.back:Click()
        panel.track:Click()
        local currentStep, routeLength = T.RouteState()
        Lab.Check("state", "Tracker opens at the selected private instruction", true, currentStep == 1 and routeLength == 2)
        Lab.Settle(.2)
        local tracker = _G.TwichUIAdventureTracker
        tracker.route.next:Click()
        Lab.Check("state", "Tracker advances on an explicit click", 2, T.RouteState())
        Lab.Check("construct", "Tracker shows the saved instruction", "Gather on the far side before pulling.", tracker.route.note:GetText())
        W.Hide()
        where.inside = false
        Event("PLAYER_ENTERING_WORLD", false, false)
        Lab.Check("state", "leaving Ragefire closes navigation", nil, T.RouteState())
        where.inside = true
        Event("PLAYER_ENTERING_WORLD", false, false)
        Lab.Check("state", "re-entry does not restart Dungeon Routes", nil, T.RouteState())
        Lab.Check("state", "default activation succeeds with an existing private recording", true, T.StartRoute())
        local _, defaultLength, defaultTitle = T.RouteState()
        Lab.Check("state", "default activation still selects the prebuilt route",
            true, defaultLength == 9 and defaultTitle == "Ragefire full clear")
        Lab.Check("state", "a new explicit request can use the saved route", true, T.StartRoute("recorded"))
        _G.TwichUIAdventureTracker.route.next:Click()
        A.Store.Set("trackerCompact", true)
        A.Store.Set("trackerOpacity", 0)
        Lab.Check("state", "appearance changes preserve the current route step", 2, T.RouteState())
        Lab.Check("construct", "floating compact tracker retains route instructions", true, tracker.route:IsVisible()
            and tracker.medals[1]:IsVisible() and tracker.route.face.parts[1]:GetAlpha() == 0 and tracker.route.note:GetAlpha() == 1)
    end)
    Lab.Finish(); return
end

if pose == "tracker-broker-running" then
    local nativeTime = time
    local epoch, clockStart = nativeTime(), GetTime()
    -- Run timestamps use wall time in the client. Advance them with this fixture's manual clock.
    time = function(date)
        if date then return nativeTime(date) end
        return epoch + math.floor(GetTime() - clockStart)
    end
    Lab.Step("render the painted Data Broker during a disposable run", function()
        local L, Store, broker = A.TrackerLayout, A.Store, A.Broker
        Store.Set("summaryShown", false)
        Store.Set("trackerShown", false)
        where.inside, where.short, party = true, true, true
        Event("PLAYER_ENTERING_WORLD", false, false)
        local run = A.Runs.Current()
        run.started = run.started - 88
        local inst = A.Runs.Content(run)
        local source
        local ldb = LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)
        if ldb then
            broker.RefreshTracker(ldb)
            source = ldb:GetDataObjectByName("TwichUI Dungeon Tracker")
        else
            broker.RefreshTracker({ NewDataObject = function(_, _, data) source = data; return data end })
        end
        L.Save("broker", L.Preset("Compact"))
        local host = assert(source.CreateTrackerView(UIParent))
        host:SetFrameStrata("DIALOG")
        host:SetPoint("CENTER", UIParent, "CENTER", 0, 155)
        Lab.Check("construct", "painted host subscribes to an already-running dungeon", true, host:IsVisible())
        Lab.Check("state", "standard feed identifies the same tracked adventure", true,
            source.text:find(run.name, 1, true) ~= nil and source.trackerState == "running")
        Lab.Check("state", "standard text states boss progress once", 1, select(2, source.text:gsub("0/%d+ bosses", "")))
        local timer = host.view.parts.time
        local before = timer.text:GetText()
        Lab.Settle(1.2)
        Lab.Check("state", "the painted host timer advances with the active run", true, timer.text:GetText() ~= before)
        Lab.Check("state", "the painted host keeps the same timer entry on a clock tick", true, host.view.parts.time == timer)
        Event("BOSS_KILL", 0, inst.bosses[1].name)
        Lab.Check("construct", "a defeat repaints the broker without a host callback", true,
            host.view.parts.portraits.medals[1].defeat:IsVisible())
        Store.Set("trackerBrokerOpacity", 0)
        Lab.Check("construct", "zero opacity leaves broker artwork visible", true,
            host.face.parts[1]:GetAlpha() == 0 and host.view.parts.portraits:IsVisible())
        Store.Set("trackerBrokerShown", false)
        Lab.Check("state", "a disabled feed hides both presentations", true, not host:IsShown() and source.hidden and source.text == "")
        Store.Set("trackerBrokerShown", true)
        Store.Set("trackerBrokerOpacity", 75)
        Lab.Check("state", "reopening preserves the same tracked run and rendered defeat", true,
            host:IsVisible() and A.Runs.Current() == run and host.view.parts.portraits.medals[1].defeat:IsVisible())
    end)
    time = nativeTime
    Lab.Finish(); return
end

if pose == "tracker-custom-run" then
    Lab.Step("render a customized Tracker in a disposable run", function()
        local L, Store = A.TrackerLayout, A.Store
        local tracker = A.Tracker
        Store.Set("summaryShown", false)
        where.inside, where.short, party = true, true, true
        Event("PLAYER_ENTERING_WORLD", false, false)
        local run, frame = A.Runs.Current(), _G.TwichUIAdventureTracker
        local inst = A.Runs.Content(run)
        Event("BOSS_KILL", 0, inst.bosses[1].name)
        local layout = L.Preset("Tank")
        L.Move(layout, "time", "portraits", 1)
        L.Move(layout, "bar", "route", 2)
        Lab.Check("state", "saved Tracker layout becomes active", true, L.Save("floating", layout))
        Lab.Check("construct", "custom view replaces the legacy display", true, frame.layout:IsVisible() and not frame.bosses:IsShown())
        Lab.Check("construct", "recorded boss defeat is rendered", true, frame.layout.parts.portraits.medals[1].defeat:IsShown())
        Lab.Check("construct", "unbeaten boss remains unmarked", false, frame.layout.parts.portraits.medals[2].defeat:IsShown())
        Lab.Check("state", "the timer is active in this composition", true, tracker.TickerActive())
        Lab.Check("state", "Dungeon Routes starts with the customized layout", true, tracker.StartRoute())
        local step = tracker.RouteState()
        frame.layout.parts.route.next:Click()
        Lab.Check("state", "navigation control advances the same run step", step + 1, tracker.RouteState())
        local routeNote = frame.layout.parts.route.note
        Lab.Check("layout", "long Dungeon Routes instructions wrap under the title and stay inside the route component", true,
            routeNote:GetStringHeight() > select(2, routeNote:GetFont())
            and routeNote:GetStringHeight() + 24 <= frame.layout.parts.route:GetHeight())
        Store.Set("trackerOpacity", 0)
        Lab.Check("construct", "floating opacity leaves portraits readable", true, frame.face.parts[1]:GetAlpha() == 0
            and frame.layout.parts.portraits:GetAlpha() == 1)
        Store.Set("trackerScale", .8)
        Lab.Check("state", "custom scale previews immediately", true, math.abs(frame:GetScale() - .8) < .001)
        Lab.Check("state", "the original run object survives edits", run, A.Runs.Current())
        Lab.Check("state", "the broker reads the same run", "running", A.Broker.TrackerState())
        local tile = frame.layout.parts.portraits.medals[1]
        local menu = tile:GetScript("OnMouseUp")(tile, "RightButton")
        local wasSingle = L.Get("floating").single
        menu.items[1]:Click()
        Lab.Check("state", "right-click mode action updates the custom layout", not wasSingle, L.Get("floating").single)
        Lab.Check("state", "custom mode change keeps Dungeon Routes on the same step", step + 1, tracker.RouteState())
        L.Save("floating", layout)
    end)
    Lab.Finish(); return
end

if pose:find("^tracker%-compact%-") or pose == "tracker-live-sweep" or pose == "tracker-context-menu" then
    Lab.Step("compact portraits and immediate, independent appearance controls", function()
        local store, tracker = A.Store, A.Tracker
        local long = pose == "tracker-compact-overflow"
        local clear = pose == "tracker-compact-clear"
        local killed = pose == "tracker-compact-start" and 0 or clear and 4 or 2
        store.Set("trackerCompact", true)
        store.Set("summaryShown", false)
        where.inside, where.short, party = true, not long, true
        Event("PLAYER_ENTERING_WORLD", false, false)
        local run = A.Runs.Current()
        local inst = A.Runs.Content(run)
        run.started, run.gold = run.started - (killed == 0 and 96 or 468), killed == 0 and 0 or 134200
        run.deaths = killed == 0 and 0 or 24
        for i = 1, killed do Event("BOSS_KILL", 0, inst.bosses[i].name) end
        local objectives = {}
        for i = 1, 5 do objectives[i] = { id = 100000 + i, was = false, complete = killed > 0 and i <= 3 } end
        run.quests = { done = killed == 0 and 0 or 3, total = 5, list = objectives }
        tracker.Update({})
        local frame = _G.TwichUIAdventureTracker
        local count, required, total = A.Runs.Progress(run)
        Lab.Check("state", "tracked kills match the fixture", killed, count)
        Lab.Check("state", "clear only follows the complete roster", clear, run.completedAt ~= nil)
        Lab.Check("construct", "compact status shows the actual boss count", count .. " / " .. required .. " bosses" .. (clear and " · clear" or ""), frame.progress:GetText())
        Lab.Check("construct", "progress fills only for recorded kills", count > 0, frame.bar.fill:IsShown())
        if count > 0 then
            Lab.Check("layout", "fill width follows the tracked ratio within the recessed track", true,
                math.abs(frame.bar.fill:GetWidth() / frame.bar.track:GetWidth() - count / required) < .002)
        end
        Lab.Check("construct", "compact row height", 54, frame:GetHeight())
        Lab.Check("construct", "large art is absent, small emblem remains", true, not frame.artRim:IsShown() and frame.emblem:IsShown())
        Lab.Check("construct", "short or long portrait roster", true, frame.medals[math.min(total, 5)]:IsVisible()
            and (not frame.medals[math.min(total, 5) + 1]:IsVisible()))
        Lab.Check("construct", "portrait framing aligns on the main row", true,
            frame.medals[1]:GetTop() <= frame:GetTop() and frame.medals[1]:GetBottom() >= frame:GetBottom())
        Lab.Check("construct", "defeated X follows the actual kill", count > 0, frame.medals[1].defeated:IsShown())
        if count > 0 then
            local medal = frame.medals[1]
            Lab.Check("construct", "defeat X leaves the encounter portrait visible", true,
                medal.defeated:GetWidth() < medal:GetWidth() and medal.defeated:GetAlpha() > .6
                and medal.defeated:GetAlpha() < .85 and medal.portrait:GetAlpha() >= .94 and medal.fallback:GetAlpha() >= .94)
        end
        Lab.Check("construct", "no check seals on compact portraits", false, frame.medals[1].done:IsShown())
        Lab.Check("construct", "compact gold and objectives use actual values", killed == 0 and "0c · 0/5" or "13g 42s · 3/5",
            frame.stats.gold.text:GetText() .. " · " .. frame.stats.quests.text:GetText())
        Lab.Check("construct", "compact stats are frameless", false, frame.stats.gold.face.parts[1]:IsShown())
        Lab.Check("construct", "compact optional overflow matches the actual roster", long, frame.more:IsVisible())
        if long then Lab.Check("state", "overflow count is the number of other encounters", "+" .. (total - 5), frame.more:GetText()) end
        Lab.Check("construct", "tracker does not reserve inline controls", true, frame.menu == nil and frame.mode == nil)
        local medal = frame.medals[1]
        local menu = medal:GetScript("OnMouseUp")(medal, "RightButton")
        Lab.Check("construct", "right-clicking a portrait opens the styled menu without removing hover scripts", true,
            menu and menu:IsVisible() and menu.owner == frame and medal:GetScript("OnEnter") ~= nil)
        Lab.Check("construct", "context action describes the next mode", "Expand tracker", menu.items[1].text:GetText())
        menu.items[2]:Click()
        local p = tracker.AppearanceFrame()
        Lab.Check("construct", "context settings opens the appearance flyout and dismisses the menu", true,
            p and p:IsVisible() and not menu:IsShown())
        Lab.Check("construct", "settings preview defaults to 40 percent", 40, p.sliders.trackerOpacity.slider:GetValue())
        p.sliders.trackerOpacity.slider:SetValue(0)
        Lab.Check("construct", "zero fades only the background", true,
            frame.face.parts[1]:GetAlpha() == 0 and frame.face.rim.parts[1]:GetAlpha() == 0
            and frame.name:GetAlpha() == 1 and frame.medals[1]:GetAlpha() == 1 and frame.stats.gold.icon:GetAlpha() == 1)
        p.sliders.trackerOpacity.slider:SetValue(100)
        Lab.Check("construct", "100 restores opaque materials", 1, frame.face.parts[1]:GetAlpha())
        p.sliders.trackerScale.slider:SetValue(80)
        Lab.Check("state", "scale slider previews immediately", true, math.abs(frame:GetScale() - .8) < .001)
        p.expanded:Click()
        Lab.Check("construct", "expanded mode restores large art and stat backplates", true,
            frame.artRim:IsVisible() and frame.stats.gold.face.parts[1]:IsShown() and frame:GetHeight() == 137)
        frame:GetScript("OnMouseUp")(frame, "RightButton")
        Lab.Check("construct", "expanded tracker offers collapse", "Collapse tracker", menu.items[1].text:GetText())
        menu.items[1]:Click()
        Lab.Check("construct", "mode action returns to compact", 54, frame:GetHeight())
        Lab.Check("state", "changing presentation keeps the same recorded run", run, A.Runs.Current())
        p.toggles.statTime:Click()
        p.toggles.statQuests:Click()
        p.toggles.statWipes:Click()
        p.toggles.trackerProgress:Click()
        p.toggles.trackerEmblem:Click()
        Lab.Check("construct", "metric and element toggles take effect immediately", true, not frame.stats.time:IsShown()
            and not tracker.TickerActive() and not frame.stats.quests:IsShown() and frame.stats.wipes:IsVisible()
            and not frame.bar:IsShown() and not frame.emblem:IsShown())
        Lab.Check("layout", "metrics follow the last visible boss or overflow", true,
            frame.stats.gold:GetLeft() > (long and frame.more:GetRight() or frame.medals[total]:GetRight()))
        tracker.SetAppearanceShown(false)
        frame:GetScript("OnMouseUp")(frame, "RightButton")
        frame:GetScript("OnMouseUp")(frame, "RightButton")
        Lab.Check("construct", "second right-click dismisses the menu", false, menu:IsShown())
        -- Leave each screenshot at its named state after exercising settings.
        store.Set("trackerOpacity", long and 0 or clear and 100 or 40)
        store.Set("trackerScale", clear and .8 or 1)
        if not long then
            for _, key in ipairs({ "statTime", "statQuests", "trackerProgress", "trackerEmblem" }) do store.Set(key, true) end
            store.Set("statWipes", false)
        end
        if pose == "tracker-compact-partial" then tracker.SetAppearanceShown(true) end
        if pose == "tracker-context-menu" then frame:GetScript("OnMouseUp")(frame, "RightButton") end
        if pose == "tracker-live-sweep" then
            local captures = 0
            Screenshot = function() captures = captures + 1; A_Admin.FireEvent("SCREENSHOT_SUCCEEDED") end
            Lab.Check("state", "Test Lab loads", true, C_AddOns.LoadAddOn("TwichUI_TestLab") == true)
            local lab = R.TestLab
            Lab.Check("state", "owner-started active run snapshot opens", true, lab.Adventure.StartTracker())
            Lab.Settle(6)
            for _, result in ipairs(lab.Runner.last.results) do
                Lab.Check("sweep", result.id .. " " .. tostring(result.detail or ""), "pass", result.status)
            end
            Lab.Check("state", "three native capture requests are acknowledged", 3, captures)
            Lab.Check("state", "snapshot closes its settings panel and keeps the active run", true,
                not tracker.AppearanceFrame():IsShown() and A.Runs.Current() == run)
        end
    end)
    Lab.Finish(); return
end

if pose == "quest-playflow" or pose == "quest-crafting-fee" then
    Lab.Step("prepare an Alliance character for Wailing Caverns", function()
        local journal, level = A.Journal, 12
        UnitLevel = function() return level end
        UnitFactionGroup = function() return "Alliance", "Alliance" end
        local active = false
        C_QuestLog.IsOnQuest = function(id) return active and id == 1486 end
        C_QuestLog.ReadyForTurnIn = function() return false end
        C_QuestLog.IsQuestFlaggedCompleted = function() return false end
        C_QuestLog.GetQuestObjectives = function(id)
            if active and id == 1486 then
                return { { text = "Deviate Hides collected: 4/20", numFulfilled = 4, numRequired = 20, finished = false } }
            end
        end
        C_GossipInfo = C_GossipInfo or {}
        C_GossipInfo.GetAvailableQuests = function() return level > 15 and { { questID = 1487 } } or {} end
        if C_QuestLine then C_QuestLine.GetAvailableQuestLines = function() return {} end end
        local function Open(id)
            A.Open("journal", { instance = 43, tab = "quests", questID = id })
        end
        Open(914)
        Lab.Check("state", "the Alliance cannot pick up Nara's Horde quest", "Horde only", journal.questStatus:GetText())
        Lab.Check("construct", "an unavailable quest offers no travel action", true,
            not journal.questPickupCard.hit:IsEnabled() and not journal.questWaypointButton:IsShown())
        local function Search(text)
            journal.questSearch:SetText(text)
            journal.questSearch:GetScript("OnTextChanged")(journal.questSearch, true)
        end
        Search("Leaders of the Fang")
        Lab.Check("state", "searching an opposite-faction quest preserves its actionable availability explanation", true,
            journal.questID == 914 and journal.questStatus:GetText() == "Horde only"
            and journal.questQuery == "Leaders of the Fang" and journal.questScroll:IsVisible())
        Search("")
        A.Open("journal", { instance = 229, tab = "quests", questID = 5067 })
        Lab.Check("construct", "the sourced item reward sits below a separately identified quest fee", true,
            journal.questID == 5067 and journal.questRewardCost:IsVisible()
            and journal.questRewardCost:GetText() == "Listed fee · 50g 00s"
            and journal.questRewards[1].item == 12756
            and journal.questRewardCost:GetTop() > journal.questRewards[1]:GetTop())
        Open(1486)
        Lab.Check("state", "a low-level player sees the minimum before pursuing a quest", "Requires level 13", journal.questStatus:GetText())
        Lab.Check("construct", "a blocked quest gives its level requirement once and skips the inactive action card", true,
            not journal.nextCard:IsShown() and journal.questLevels:GetText() == "Quest level 17")
        level, active = 18, true
        A.Recommend.Invalidate()
        Open(1487)
        Lab.Check("state", "the exact giver's live offer confirms a pickup", "Available to pick up", journal.questStatus:GetText())
        Lab.Check("construct", "the confirmed quest identifies its giver", "Pick up from Ebru", journal.questNext:GetText())
        Open(6981)
        Lab.Check("construct", "the uncollected starter points to its exact loot entry", "Find the starter item", journal.questWaypointButton:GetText())
        Lab.Check("construct", "future hand-in stays visible without offering a premature pin", true,
            journal.questTurnInCard:IsVisible() and not journal.questTurnInCard.hit:IsEnabled())
        journal.questWaypointButton:Click()
        Lab.Check("state", "starter opens the exact source in Loot Index", true,
            W.page == "loot" and A.LootIndex.f.item == 10441 and A.LootIndex.f.instance == 43)
        Lab.Check("state", "viewing item sources does not set quest guidance", nil, journal.QuestTravel())
        W.Frame().back:Click()
        Lab.Check("state", "Back restores the exact item-started quest", true, W.page == "journal" and journal.questID == 6981)
        Open(1486)
        Lab.Check("construct", "the in-log quest presents its measured objective progress", true,
            journal.questProgress:IsVisible() and journal.questProgress.fraction == .2
            and not journal.questGoalsTitle:IsShown())
        Lab.Check("construct", "the exact active objective is the next step, before the person's locations", true,
            journal.questNext:GetText() == "Deviate Hides collected: 4/20"
            and journal.questNext:GetTop() > journal.questPickupCard:GetTop())
        Lab.Check("construct", "the active quest gives the sourced destination context when no pin is available", true,
            journal.questTravelHint:GetText():find("Wailing Caverns", 1, true) ~= nil
            and not journal.questWaypointButton:IsShown())
        if pose == "quest-crafting-fee" then
            A.Open("journal", { instance = 229, tab = "quests", questID = 5067 })
            Lab.Check("construct", "renders the fee in the quest reward section", "Costs and rewards",
                journal.questRewardHeading:GetText())
        end
    end)
    Lab.Finish(); return
end

local function ReadinessBroker()
    local lib = LibStub:GetLibrary("LibDataBroker-1.1", true)
    if not lib then
        lib = LibStub:NewLibrary("LibDataBroker-1.1", 1)
        lib.objects = {}
        function lib:NewDataObject(name, object) self.objects[name] = object; return object end
        function lib:GetDataObjectByName(name) return self.objects[name] end
    end
    A.Broker.Refresh()
    return lib:GetDataObjectByName("TwichUI Readiness")
end

local function HasVisibleText(frame, text)
    if not frame:IsVisible() then return false end
    for _, region in ipairs({ frame:GetRegions() }) do
        if region.GetText and region:IsVisible() and region:GetText() == text then return true end
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        if HasVisibleText(child, text) then return true end
    end
    return false
end

local function GFRows()
    local out = {}
    local frame = GF.Window.frame
    for _, child in ipairs({ frame.list:GetChildren() }) do if child.result and child:IsShown() then out[child.result.leader or "?"] = child end end
    return out
end
local function Search()
    local frame = GF.Window.frame
    frame.refresh:Click()
    Event("LFG_LIST_SEARCH_RESULTS_RECEIVED")
end

-- New addon records with either a level 14 Tauren Druid or an endgame character.
if pose:find("^fresh") then
    local standings = {
        [81] = { factionID = 81, name = "Thunder Bluff", reaction = 5, currentReactionThreshold = 3000,
            nextReactionThreshold = 9000, currentStanding = 4200, description = "Your standing with Thunder Bluff." },
        [609] = { factionID = 609, name = "Cenarion Circle", reaction = 4, currentReactionThreshold = 0,
            nextReactionThreshold = 3000, currentStanding = 2000 },
    }
    C_Reputation.GetFactionDataByID = function(id) return standings[id] end
    C_Reputation.GetNumFactions = function() return 2 end
    C_Reputation.GetFactionDataByIndex = function(i) return standings[({ 81, 609 })[i]] end
    local high = pose == "fresh-endgame"
    UnitLevel = function() return high and 60 or 14 end
    UnitXP = function() return high and 0 or 6296 end
    UnitXPMax = function() return high and 0 or 12900 end
    UnitRace = function() return "Tauren", "Tauren", 6 end
    UnitSex = function() return 2 end
    UnitClass = function(u) return "Druid", "DRUID", 11 end
    UnitFactionGroup = function() return "Horde", "Horde" end
    local realName = UnitName
    UnitName = function(u) if u == "player" then return "Moofasa" end return realName(u) end
    local log = {
        { isHeader = true, title = "Orgrimmar" },
        { questID = 5723, title = "Testing an Enemy's Strength" },
        { questID = 5722, title = "Searching for the Lost Satchel" },
    }
    local hasQuests = pose == "fresh-quests" or pose == "fresh-journal" or pose == "fresh-progression"
    C_QuestLog.GetNumQuestLogEntries = function() return hasQuests and #log or 0 end
    C_QuestLog.GetInfo = function(i) return hasQuests and log[i] end
    C_QuestLog.IsComplete = function() return false end
    C_QuestLog.IsQuestFlaggedCompleted = function() return false end
    A.Recommend.Invalidate()
    Lab.Step("fresh install: useful at once, nothing fabricated", function()
        A.Open("overview"); Lab.Settle(.4)
        if pose == "fresh" then
            local link = W.pages.overview.host.tankLink
            Lab.Check("construct", "Dungeon Routes is visible on the first-use dashboard", true, link:IsVisible())
            link:Click()
            local map = A.Routing.Popout()
            Lab.Check("state", "the dashboard opens the top leveling route without recording", true,
                map and map.inst.id == 389 and map.panel.points[1].kind == "start")
            A.Routing.ClosePopout()
            A.Open("overview")
            local oldXP, journey = UnitXP, A.Recommend.Journey
            local fullPaints = 0
            A.Recommend.Journey = function(...) fullPaints = fullPaints + 1; return journey(...) end
            UnitXP = function() return 7500 end
            Event("PLAYER_XP_UPDATE", "player")
            Lab.Check("state", "XP event updates the shown Overview milestone", true,
                HasVisibleText(W.pages.overview.host, "58% to next level"))
            Lab.Check("state", "isolated XP avoids repainting recommendations", 0, fullPaints)
            UnitXP, A.Recommend.Journey = oldXP, journey
            Event("PLAYER_XP_UPDATE", "player")
        end
        local overview = W.pages.overview.host
        Lab.Check("state", "Next milestones card is hidden at max level only", not high, overview.goalsCard:IsShown())
        if high then
            local _, _, _, _, goalsY = overview.goalsCard:GetPoint()
            local _, _, _, _, linksY = overview.linksCard:GetPoint()
            Lab.Check("state", "Quick links moves up into the freed space", goalsY, linksY)
        end
        local top = A.Recommend.Journey(3)
        Lab.Check("construct", "window shown", true, W.IsShown())
        Lab.Check("construct", "outside-run control hidden", false, W.Frame().where:IsShown())
        Lab.Check("state", "three itinerary entries for a brand-new character", 3, #top)
        Lab.Check("state", "every suggestion has a reason", true, top[1] and #top[1].reasons > 0)
        Lab.Check("state", "first recommendation suits the current level", "in", top[1] and top[1].fits)
        if not high then
            Lab.Check("state", "level 14 sees Ragefire Chasm first", 389, top[1] and top[1].instance.id)
            Lab.Check("state", "Ruins of Lordaeron is the next upcoming adventure", true,
                top[2] and top[2].instance.id == 2999 and top[2].upcoming)
            Lab.Check("state", "Wailing Caverns follows the Ruins", true, top[3] and top[3].instance.id == 43 and top[3].upcoming)
            Lab.Check("state", "dungeon quests found by ID under a zone header", hasQuests and 2 or 0, top[1].quests or 0)
        end
        Lab.Check("state", "no runs recorded", 0, #A.Store.DB().runs)
        local _, profile, suggested = A.Readiness.Current()
        Lab.Check("state", "a suggested readiness profile without setup", true, suggested == true and #profile.items >= 3)
        if not high then
            for _, item in ipairs(profile.items) do assert(item.item ~= 13446 and item.item ~= 13452, "level 14 has no raid potions") end
        end
        local e = A.Readiness.Evaluate(profile)
        Lab.Check("state", "unknown never counts as ready", true, e.met <= e.required - (e.unknownRequired or 0))
        Lab.Check("state", "global search finds a boss", "boss", (A.Search.Find("Bazzalan")[1] or {}).kind)
        Lab.Check("state", "Loot Index default is populated", true, #A.Loot.Search({}) > 100)
        A.Open("journal"); Lab.Settle(.2)
        Lab.Check("construct", "Journal opens on an instance overview", true, W.pages.journal.host:IsShown())
        local targets = {
            ["fresh-finder"] = { "groupFinder" },
            ["fresh-finder-levels"] = { "groupFinder" },
            ["fresh-finder-list-myself"] = { "groupFinder" },
            ["fresh-finder-upper-spire"] = { "groupFinder" },
            ["fresh-journal"] = { "journal", { instance = 389, tab = "overview" } },
            ["fresh-bosses"] = { "journal", { instance = 389, tab = "bosses", boss = "389:2" } },
            ["fresh-wailing-route"] = { "journal", { instance = 43, tab = "map", tankAssist = true } },
            ["fresh-stockade-route"] = { "journal", { instance = 34, tab = "map", tankAssist = true } },
            ["fresh-shadowfang-route"] = { "journal", { instance = 33, tab = "map", tankAssist = true } },
            ["fresh-hall-route"] = { "journal", { instance = 3065, tab = "map", tankAssist = true } },
            ["fresh-scholomance-portraits"] = { "journal", { instance = 289, tab = "bosses",
                boss = A.Content.Boss(A.Content.Instance(289), "Kirtonos").key } },
            ["fresh-onyxia-portrait"] = { "journal", { instance = 249, tab = "bosses" } },
            ["fresh-hyjal-portraits"] = { "journal", { instance = 2981, tab = "bosses",
                boss = A.Content.Boss(A.Content.Instance(2981), "The Wild King").key } },
            ["fresh-barrow-portraits"] = { "journal", { instance = 3052, tab = "bosses",
                boss = A.Content.Boss(A.Content.Instance(3052), "Torment of the Sayaad").key } },
            ["fresh-maraudon-portraits"] = { "journal", { instance = 349, tab = "bosses",
                boss = A.Content.Boss(A.Content.Instance(349), "Razorlash").key } },
            ["fresh-compact-boss-note"] = { "journal", { instance = 389, tab = "bosses", boss = "389:2" } },
            ["fresh-loot"] = { "loot" },
            ["fresh-readiness"] = { "readiness" },
            ["fresh-journal-loot"] = { "journal", { instance = 389, tab = "loot" } },
            ["fresh-loot-recorded"] = { "loot", { instance = 34, item = 252814, reset = true,
                boss = A.Content.Boss(A.Content.Instance(34), "Bazil Thredd").key } },
            ["fresh-loot-treasure"] = { "loot", { instance = 429, item = 18414, reset = true } },
            ["fresh-loot-earlier"] = { "loot", { instance = 36, item = 872, reset = true } },
            ["fresh-loot-polestar"] = { "loot", { instance = 36, item = 273086, reset = true } },
            ["fresh-aquanis-circlet"] = { "loot", { instance = 48, item = 253980, reset = true } },
            ["fresh-loot-ragefire-recipe"] = { "loot", { instance = 389, item = 253910, reset = true } },
            ["fresh-loot-starter"] = { "loot", { instance = 2998, item = 270866, reset = true } },
            ["fresh-loot-assembly"] = { "loot", { instance = 209, item = 9372, reset = true } },
            ["fresh-loot-pool"] = { "loot", { instance = 90, item = 251353, reset = true } },
            ["fresh-loot-objective"] = { "loot", { instance = 3065, item = 274286, reset = true } },
            ["fresh-loot-quest-reward"] = { "loot", { instance = 230, item = 270119, kind = "quest", reset = true } },
            ["fresh-ragefire-chain"] = { "journal", { instance = 389, tab = "quests", questID = 5761 } },
            ["fresh-wailing-quest-planner"] = { "journal", { instance = 43, tab = "quests", questID = 914 } },
            ["fresh-compact-wailing-quests"] = { "journal", { instance = 43, tab = "quests", questID = 914 } },
            ["fresh-quest-checklist"] = { "journal", { instance = 389, tab = "quests", questID = 5723 } },
            ["fresh-quest-tree"] = { "journal", { instance = 389, tab = "quests", questID = 5761 } },
            ["fresh-compact-quest-tree"] = { "journal", { instance = 389, tab = "quests", questID = 5761 } },
            ["fresh-hall-tree"] = { "journal", { instance = 3065, tab = "quests", questID = 96393 } },
            ["fresh-hall-quests"] = { "journal", { instance = 3065, tab = "quests", questID = 96403 } },
            ["fresh-hall-bosses"] = { "journal", { instance = 3065, tab = "bosses" } },
            ["fresh-hall-map"] = { "journal", { instance = 3065, tab = "map" } },
            ["fresh-hall-minimap"] = { "journal", { instance = 3065, tab = "map" } },
            ["fresh-ruins-minimap"] = { "journal", { instance = 2999, tab = "map" } },
            ["fresh-excavation-minimap"] = { "journal", { instance = 2998, tab = "map" } },
            ["fresh-dalaran-minimap"] = { "journal", { instance = 2959, tab = "map" } },
            ["fresh-drowned-excerpt"] = { "journal", { instance = 2970, tab = "map" } },
            ["fresh-archive"] = { "journal", { instance = 533, tab = "overview" } },
            ["fresh-watchers"] = { "reputation", { faction = 2819 } },
            ["fresh-gnomeregan"] = { "journal", { instance = 90, tab = "overview" } },
            ["fresh-uldaman"] = { "journal", { instance = 70, tab = "overview" } },
            ["fresh-players"] = { "players" },
            ["fresh-history"] = { "history" },
            ["fresh-progression"] = { "progression" },
            ["fresh-reputation"] = { "reputation" },
        }
        if pose == "fresh-broker" then
            local obj = ReadinessBroker()
            Lab.Check("construct", "broker source registered", true, A.Broker.Exists() and obj ~= nil)
            local lib = LibStub:GetLibrary("LibDataBroker-1.1", true)
            Lab.Check("construct", "Readiness and Dungeon Tracker have independent broker names", true,
                obj ~= lib:GetDataObjectByName("TwichUI Dungeon Tracker"))
            Lab.Check("construct", "broker uses new shield", R.PATH .. [[media\adventure\broker-readiness.tga]], obj.icon)
            local lines = {}
            obj.OnTooltipShow({
                AddLine = function(_, text) lines[#lines + 1] = text end,
                AddDoubleLine = function(_, first, second) lines[#lines + 1] = first .. " " .. second end,
            })
            Lab.Check("construct", "broker describes Readiness", "Adventure Readiness", lines[1])
            obj.OnClick()
            Lab.Check("construct", "broker click opens Readiness", "readiness", W.page)
            obj.OnClick()
            Lab.Check("construct", "second click hides Readiness", false, W.IsShown())
            A.Open("readiness")
            local sample = CreateFrame("Frame", nil, UIParent)
            sample:SetPoint("TOP", W.Frame(), "BOTTOM", 0, -5); sample:SetSize(300, 34)
            sample:SetFrameStrata("DIALOG")
            for i, size in ipairs({ 16, 24, 32 }) do
                local tex = sample:CreateTexture(nil, "ARTWORK")
                tex:SetTexture(obj.icon); tex:SetSize(size, size); tex:SetPoint("LEFT", (i - 1) * 46, 0)
            end
            local name = sample:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            name:SetPoint("LEFT", 132, 0); name:SetText("Readiness · " .. obj.text)
        else
            local dest = targets[pose] or { "overview" }
            if pose == "fresh-wailing-quest-planner" or pose == "fresh-compact-wailing-quests" then
                C_QuestLog.IsOnQuest = function(id) return id == 1486 or id == 1491 end
                C_QuestLog.ReadyForTurnIn = function(id) return id == 1491 end
                C_QuestLog.IsQuestFlaggedCompleted = function() return false end
                C_QuestLog.GetQuestObjectives = function(id)
                    if id == 1486 then return { { finished = false, text = "Deviate Hides collected: 4/20", numFulfilled = 4, numRequired = 20 } } end
                    if id == 1491 then return { { finished = true, text = "Wailing Essence collected: 6/6" } } end
                end
                C_QuestLine = { GetAvailableQuestLines = function(id)
                    return id == 1413 and { { questID = 1487, isQuestStart = true },
                        { questID = 959, isQuestStart = true }, { questID = 870, isQuestStart = true } } or {}
                end }
                local getMap = C_Map.GetMapInfo
                C_Map.GetMapInfo = function(id)
                    if id == 1413 then return { name = "The Barrens", mapType = 3 } end
                    if id == 1456 then return { name = "Thunder Bluff", mapType = 3 } end
                    return getMap(id)
                end
                C_Map.CanSetUserWaypointOnMap = function(id) return id == 1413 or id == 1456 end
                local point
                C_Map.GetUserWaypoint = function() return point end
                C_Map.SetUserWaypoint = function(value) point = value; return true end
                C_Map.ClearUserWaypoint = function() point = nil end
                UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { uiMapID = map, position = CreateVector2D(x, y) } end }
            end
            if pose == "fresh-quest-checklist" then
                C_QuestLog.IsOnQuest = function(id) return id == 5722 or id == 5723 end
                C_QuestLog.ReadyForTurnIn = function(id) return id == 5723 end
                C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 5728 end
                C_QuestLog.GetQuestObjectives = function(id)
                    if id == 5723 then return { { finished = true, text = "Ragefire Troggs slain: 8/8" },
                        { finished = true, text = "Ragefire Shaman slain: 8/8" } } end
                    if id == 5722 then return { { finished = true, text = "Locate Maur Grimtotem" },
                        { finished = false, text = "Recover the lost satchel" } } end
                end
                C_QuestLog.GetNextWaypoint = function(id) return id == 5723 and 1456 or 1454, .43, .56 end
                C_QuestLog.GetNextWaypointText = function(id) return id == 5723 and "Rahauro, Thunder Bluff" or "Ragefire Chasm" end
                C_QuestLine = { GetAvailableQuestLines = function(map) return map == 1454 and { { questID = 5726, isQuestStart = true } } or {} end }
                local getMap = C_Map.GetMapInfo
                local names = { [1454] = "Orgrimmar", [1456] = "Thunder Bluff" }
                C_Map.GetMapInfo = function(id) return names[id] and { name = names[id], mapType = 3 } or getMap(id) end
                local native, route
                C_Map.CanSetUserWaypointOnMap = function(id) return names[id] ~= nil end
                C_Map.GetUserWaypoint = function() return native end
                C_Map.HasUserWaypoint = function() return native ~= nil end
                C_Map.SetUserWaypoint = function(point) native = point; return true end
                C_Map.ClearUserWaypoint = function() native = nil end
                UiMapPoint = { CreateFromCoordinates = function(map, x, y)
                    return { uiMapID = map, position = CreateVector2D(x, y) }
                end }
                R.Nav.CanNavigate = function(map) return names[map] ~= nil end
                R.Nav.StartAt = function(map, x, y, name, source)
                    route = { state = "planning", dest = { map = map, x = x, y = y, name = name, source = source } }
                    return true
                end
                R.Nav.Snapshot = function() return route or { state = "idle" } end
                R.Nav.Stop = function() route = nil end
                R:SetEnabled("partyPins", true)
            end
            if pose == "fresh-quest-tree" or pose == "fresh-compact-quest-tree" then
                C_QuestLog.IsQuestFlaggedCompleted = function(id)
                    if id == 5727 then return nil end
                    return id == 5726
                end
                C_Map.CanSetUserWaypointOnMap = function(mapID) return mapID == 1454 end
                C_Map.SetUserWaypoint = function() error("the quest tree pose must stay read-only") end
                UiMapPoint = { CreateFromCoordinates = function() error("the quest tree pose must stay read-only") end }
            end
            local minimapCounts = { ["fresh-hall-minimap"] = 6, ["fresh-ruins-minimap"] = 9,
                ["fresh-excavation-minimap"] = 35, ["fresh-dalaran-minimap"] = 25, ["fresh-drowned-excerpt"] = 9 }
            -- These poses cover the earlier approved overhead renderer under its pinned build.
            -- Mapped poses separately exercise the 71427 artwork and the new import.
            if minimapCounts[pose] or pose == "fresh-hall-route" then GetBuildInfo = function() return "1.60.1", "71346" end end
            if pose == "fresh-hall-map" or pose == "fresh-hall-minimap" then
                local getMapInfo = C_Map.GetMapInfo
                C_EncounterJournal = C_EncounterJournal or {}
                C_EncounterJournal.GetInstanceForGameMap = function(id) return id == 3065 and 100 or nil end
                C_EncounterJournal.GetDungeonEntrancesForMap = function(id)
                    if id == 1455 then
                        return { { journalInstanceID = 100, position = { GetXY = function() return .43, .52 end } } }
                    end
                end
                C_Map.GetMapInfo = function(id)
                    if id == 1455 then return { name = "Ironforge", mapType = 3 } end
                    return getMapInfo and getMapInfo(id)
                end
                C_Map.OpenWorldMap = function() error("read-only map screenshot") end
                local getLayers, getTextures = C_Map.GetMapArtLayers, C_Map.GetMapArtLayerTextures
                C_Map.GetMapArtLayers = function(id)
                    if id == 1455 then
                        return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } }
                    end
                    return getLayers and getLayers(id)
                end
                C_Map.GetMapArtLayerTextures = function(id, index)
                    if id == 1455 and index == 1 then
                        return { 8062942, 8062946, 8062947, 8062948, 8062949, 8062950,
                            8062951, 8062952, 8062953, 8062943, 8062944, 8062945 }
                    end
                    return getTextures and getTextures(id, index)
                end
            elseif pose == "fresh-wailing-route" then
                -- The simulator's older UI map APIs do not expose this exact client layer.
                -- Build 71346 UiMap, UiMapXMapArt, UiMapArtTile and UiMapAssignment.
                local mapInfo, layers, textures = C_Map.GetMapInfo, C_Map.GetMapArtLayers, C_Map.GetMapArtLayerTextures
                C_Map.GetMapInfo = function(id)
                    if id == 1413 then return { name = "The Barrens", mapType = 3 } end
                    if id == 279 then return { name = "Wailing Caverns", mapType = 4 } end
                    return mapInfo and mapInfo(id)
                end
                C_Map.GetMapArtLayers = function(id)
                    if id == 1413 then
                        return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } }
                    end
                    return layers and layers(id)
                end
                C_Map.GetMapArtLayerTextures = function(id, index)
                    if id == 1413 and index == 1 then
                        return { 8095987, 8095991, 8095992, 8095993, 8095994, 8095995,
                            8095996, 8095997, 8095998, 8095988, 8095989, 8095990 }
                    end
                    return textures and textures(id, index)
                end
                C_Map.GetMapChildrenInfo = function() return { { mapID = 279, name = "Wailing Caverns" } } end
                C_Map.OpenWorldMap = function() error("read-only map screenshot") end
                local previous = R.MapView.MapFrame
                R.MapView.MapFrame = function(id)
                    if id ~= 1413 then return previous(id) end
                    local frame = R.MapViewMath.MapFrame(1612.5, 2622.9165, 1612.5, -7510.4165, -5143.75, 2622.9165)
                    frame.cont = 1
                    return frame
                end
            end
            local fullLookups, getItem
            if pose == "fresh-archive" then
                fullLookups, getItem = {}, A.Items.Get
                A.Items.Get = function(id, ...)
                    fullLookups[id] = true
                    return getItem(id, ...)
                end
            end
            A.Open(dest[1], dest[2])
            if getItem then
                A.Items.Get = getItem
                local checked, visible = 0, 0
                for _ in pairs(fullLookups) do checked = checked + 1 end
                for _, icon in ipairs(A.Journal.rewards) do
                    if icon:IsVisible() then
                        visible = visible + 1
                        Lab.Check("state", "shown reward uses full item facts", true, fullLookups[icon.item])
                    end
                end
                Lab.Check("state", "archive overview does not fully fetch the encounter loot table", true,
                    visible > 0 and checked <= #A.Journal.rewards)
            end
            Lab.Check("construct", "fresh destination shown", dest[1], W.page)
            if pose == "fresh-quests" then
                Lab.Check("construct", "automatic profile uses a short overview label", true,
                    HasVisibleText(W.pages.overview.host, "Suggested profile"))
            elseif pose == "fresh-readiness" then
                Lab.Check("construct", "new profile action uses a short label", true, HasVisibleText(W.pages.readiness.host, "New"))
            elseif pose == "fresh-finder" then
                Lab.Check("construct", "idle Group Finder hides its result count", false, GF.Window.frame.count:IsShown())
            elseif pose == "fresh-finder-upper-spire" then
                local upper, lower = A.Content.Instance(1229), A.Content.Instance(229)
                Lab.Check("state", "shared map does not combine the two Spire scopes", true,
                    W.ActivitiesFor(upper)[837] and not W.ActivitiesFor(upper)[812]
                    and W.ActivitiesFor(lower)[812] and not W.ActivitiesFor(lower)[837])
                local finder = GF.Window.frame
                finder.activities:Click()
                Lab.Check("construct", "Dungeon Scope shows ten-player Upper and five-player Lower", true,
                    GF.Window.controls["dungeon-837"]:IsVisible() and GF.Window.controls["dungeon-812"]:IsVisible())
                local members = {
                    Member("Fireward Stoneforge", "Warrior", "TANK"),
                    Member("Ashbark Stonepelt", "Warrior", "TANK"),
                    Member("Dawnmend Brightwater", "Priest", "HEALER"),
                    Member("Eveningfern Skyfall", "Druid", "HEALER"),
                    Member("Rookblade Vessmark", "Rogue", "DAMAGER"),
                    Member("Frostfern Hale", "Mage", "DAMAGER"),
                    Member("Wildarrow Pike", "Hunter", "DAMAGER"),
                }
                members[1].isLeader = true
                results[7], ids = { members = members, acts = { 837 }, open = { 0, 0, 0 } }, { 7 }
                W.FindGroups(upper)
                GF.ChangeFilter("needsRole", false)
                Search()
                Lab.Check("state", "Upper scope accepts a seven-player result", true, #GF.rows == 1 and GF.rows[1].capacity == 10)
                GF.Select(7)
                Lab.Check("construct", "detail shows actual capacity and additional members", true,
                    finder.detail.section:GetText() == "Party  7 / 10" and finder.detail.slots[5].text:GetText() == "+3 more members")
                local row = GFRows()[members[1].name]
                Lab.Check("layout", "listing title clears the occupancy count", true,
                    row.leader:GetRight() + 6 < row.count:GetRight() - row.count:GetStringWidth())
                finder.detail.slots[5]:Click()
                Lab.Check("construct", "overflow opens the full reported roster", "party-roster", GF.Window.menuKind)
                finder.activities:Click()
                local picker = GF.Window.controls["picker-search"]
                local hint = GF.Window.popup.searchHint
                Lab.Check("layout", "empty scope search shows its placeholder", true, hint:IsShown())
                picker:SetText("Blackrock Spire")
                picker:GetScript("OnTextChanged")(picker, true)
                Lab.Check("layout", "entered text clears the overlapping placeholder", false, hint:IsShown())
            elseif pose == "fresh-finder-list-myself" then
                local finder = GF.Window.frame
                finder.tabs.listing:Click()
                local panel = finder.listing
                Lab.Check("construct", "the Adventure Center tab opens List Myself", true, GF.Window.IsListingShown())
                Lab.Check("layout", "the listing form has no underlying browsing labels or rows", false,
                    finder.activityLabel:IsShown() or finder.searchLabel:IsShown() or finder.list:IsShown() or finder.detail:IsShown())
                Lab.Check("layout", "embedded listing actions fit inside the Adventure Center", true,
                    panel:GetBottom() >= W.Frame():GetBottom() and panel.notesButton:GetRight() <= W.Frame():GetRight()
                        and panel.publish:GetBottom() >= panel:GetBottom())
                finder.tabs.groups:Click()
                Lab.Check("construct", "returning to the browser restores its filters and result list", true,
                    finder.activityLabel:IsShown() and finder.searchLabel:IsShown() and finder.list:IsShown())
                finder.tabs.listing:Click()
            elseif pose == "fresh-hall-route" then
                local journal = A.Journal
                local panel = journal.map.tank
                Lab.Check("construct", "Hall route and overhead map can be used together", true,
                    panel:IsVisible() and journal.map.minimap ~= nil and panel.floor == nil)
                Lab.Check("state", "guide holds no walking position for overhead art", true,
                    panel.plan.textOnly and not panel.points[1].x)
                for _ = 1, 8 do panel.next:Click() end
                Lab.Check("state", "Durgen has the exact quest detour", 96393, panel.points[panel.step].quest)
            elseif pose == "fresh-shadowfang-route" then
                local panel = A.Journal.map.tank
                Lab.Check("construct", "Shadowfang instructions and the courtyard are visible", true,
                    panel:IsVisible() and panel.floor == 310 and A.Journal.map.view:IsVisible())
                Lab.Check("construct", "the room cue does not claim a missing map", nil,
                    panel.note:GetText():find("Map floor unavailable", 1, true))
                local instructions = A.Routing.Instructions(A.Journal.selected, nil, "prebuilt")
                Lab.Check("state", "Tracker can load all Shadowfang instructions without floor pins", 14, #instructions)
                for _ = 1, 11 do panel.next:Click() end
                Lab.Check("state", "selected the Book of Ur detour", 1013, panel.points[panel.step].quest)
            elseif pose == "fresh-wailing-route" or pose == "fresh-stockade-route" then
                local panel = A.Journal.map.tank
                Lab.Check("construct", "contextual route action reveals Dungeon Routes", true, panel:IsVisible())
                Lab.Check("construct", "the route note uses the shared scroll rail", true, panel.noteScroll.materialRail ~= nil)
                if pose == "fresh-wailing-route" then
                    Lab.Check("state", "text guide does not attach coordinates", true, panel.plan.textOnly and not panel.points[1].x)
                    local map = A.Journal.map
                    Lab.Check("construct", "native Barrens art supports the entrance", 1413, map.approach and map.approach[1])
                    Lab.Check("construct", "the verified Wailing exterior point is shown", "map inventory",
                        map.entrancePin:IsShown() and map.entrancePin.source)
                    for _ = 1, 7 do panel.next:Click() end
                    Lab.Check("state", "step eight describes the crossing", "Upper ledge gap", panel.points[panel.step].name)
                    local steps, title = A.Routing.Instructions(A.Journal.selected, nil, "prebuilt")
                    Lab.Check("state", "tracker can load all instructions without a floor", 14, title and #steps)
                else
                    Lab.Check("state", "Stockade uses its native floor", 225, panel.floor)
                    panel.next:Click()
                    panel.next:Click()
                    Lab.Check("state", "the left cell block is the first branch", "Left cell block", panel.points[panel.step].name)
                end
                Lab.Check("construct", "the full instruction is laid out", false, panel.note:IsTruncated())
                Lab.Check("construct", "changing steps scrolls to the start of the instruction", 0, panel.noteScroll:GetVerticalScroll())
            elseif pose == "fresh-onyxia-portrait" or pose == "fresh-maraudon-portraits" or pose == "fresh-scholomance-portraits" then
                local name = pose == "fresh-onyxia-portrait" and "Onyxia"
                    or pose == "fresh-maraudon-portraits" and "Razorlash" or "Kirtonos the Herald"
                Lab.Check("construct", "rendered the expected encounter", name, A.Journal.boss.name)
                Lab.Check("construct", "uses a source-checked client portrait", "client", A.Journal.bossPortrait.encounterPortrait)
            elseif pose == "fresh-compact-boss-note" then
                W.Frame():SetScale(W.Frame():GetScale() * .8)
                Lab.Settle(.15)
                local note = A.Journal.bossNote
                Lab.Check("state", "the compact view selects Taragaman", "Taragaman the Hungerer", A.Journal.boss.name)
                Lab.Check("construct", "compact overview shows both mechanics", "Burns nearby players.\nKnocks his current target back.", note:GetText())
                Lab.Check("construct", "both lines fit at reduced scale", false, note:IsTruncated())
                Lab.Check("construct", "a single player drop uses the singular provenance label", true,
                    A.Journal.bossLootTitle:GetText():find(", 1 player record,", 1, true) ~= nil)
            elseif pose == "fresh-wailing-quest-planner" or pose == "fresh-compact-wailing-quests" then
                local journal = A.Journal
                local openedMap
                C_Map.OpenWorldMap = function(map) openedMap = map end
                journal.Paint()
                Lab.Check("construct", "the banner names the Dungeon Quests workspace", true,
                    journal.meta:GetText():find("Dungeon quests", 1, true) ~= nil)
                for _, state in ipairs({ "turnin", "active", "available", "locked", "unavailable", "unknown" }) do
                    local _, counts = journal.QuestChecklist(journal.QuestRows(journal.selected), "", {}, true)
                    Lab.Check("state", "Wailing includes " .. state, true, (counts[state] or 0) > 0)
                end
                local hit = journal.questPickupCard.hit
                Lab.Check("construct", "blocked pickup cannot supersede prerequisites", false, hit:IsEnabled())
                Lab.Check("construct", "earliest prerequisite is named in Next Step", true,
                    journal.questNext:GetText():find("The Forgotten Pools", 1, true) ~= nil
                    and journal.questTravelHint:GetText():find("Tonga Runetotem", 1, true) ~= nil)
                Lab.Check("construct", "waypoint and exact quest links are both offered", true,
                    journal.questStepButton:IsVisible() and journal.questWaypointButton:IsVisible())
                Lab.Check("construct", "map preview sits beside the prerequisite without covering it", true,
                    journal.questMapButton:IsVisible() and journal.questMapButton:GetLeft() > journal.questStepButton:GetRight())
                Lab.Check("construct", "primary view-prerequisite label fits before the travel action", true,
                    journal.questStepButton:GetRight() < journal.questWaypointButton:GetLeft()
                    and not journal.questStepButton.text:IsTruncated())
                Lab.Check("construct", "the next-step image is bound to the recorded giver", 3914, journal.questDestination.questPortrait)
                journal.questMapButton:Click()
                Lab.Check("state", "map preview opens the known zone without marking or rerouting", true,
                    openedMap == 1413 and journal.QuestTravel() == nil)
                journal.questStepButton:Click()
                Lab.Check("state", "prerequisite navigation opens The Forgotten Pools", 870, journal.questID)
                Lab.Check("construct", "the prior quest explains the confirmed requirement it clears", true,
                    journal.questRewardPurpose:GetText():find("Required for The Stagnant Oasis", 1, true) ~= nil)
                Lab.Check("construct", "the entire NPC pickup card is clickable", true, hit:IsVisible() and hit:IsEnabled())
                hit:Click()
                Lab.Check("state", "the click sets the exact Barrens waypoint", 1413, C_Map.GetUserWaypoint() and C_Map.GetUserWaypoint().uiMapID)
                Lab.Check("state", "the click uses Tonga's coordinate", .5226, C_Map.GetUserWaypoint() and C_Map.GetUserWaypoint().position.x)
                journal.questCancelButton:Click()
                local picker, banner, tab = journal.instancePicker, journal.bannerFrame, journal.tabs.quests
                local headerLeft = tab:GetLeft()
                journal.tabs.overview:Click()
                Lab.Check("construct", "shared navigation and instance artwork remain visible", true, picker:IsVisible() and banner:IsVisible())
                tab:Click()
                Lab.Check("construct", "the same tabs stay in the same place", headerLeft, tab:GetLeft())
                A.Open("journal", { instance = 43, tab = "quests", questID = 914 })
                if pose == "fresh-compact-wailing-quests" then W.Frame():SetScale(W.Frame():GetScale() * .8) end
                local readyChip = journal.questCountChips[1]
                journal.questCards[1]:Click()
                readyChip:Click()
                Lab.Check("construct", "a quest summary chip opens its populated section", "turnin", journal.questCards[1].quest.state)
                Lab.Check("construct", "the expanded state has a distinct painted quest icon on its first row", true,
                    journal.questCards[2].emblem:IsVisible())
                journal.quests:SetVerticalScroll(0)
                for _, row in ipairs(journal.questCards) do
                    if row:IsVisible() and row.action:IsShown() then
                        Lab.Check("construct", "quest rows provide enough wrapping height", true,
                            row:GetHeight() >= row.action:GetStringHeight() + 6)
                    end
                end
                Lab.Check("construct", "the same giver has one location card", true,
                    journal.questPickupCard:IsVisible() and not journal.questTurnInCard:IsShown())
                local initialCompletion = C_QuestLog.IsQuestFlaggedCompleted
                local initialReady = C_QuestLog.ReadyForTurnIn
                C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 870 or id == 877 or initialCompletion(id) end
                C_QuestLog.ReadyForTurnIn = function(id) return id == 880 or initialReady(id) end
                A.Open("journal", { instance = 43, tab = "quests", questID = 914 })
                local waypointReads, originalWaypoint = 0, C_QuestLog.GetNextWaypoint
                C_QuestLog.GetNextWaypoint = function(id)
                    if id == 880 then waypointReads = waypointReads + 1 end
                    if originalWaypoint then return originalWaypoint(id) end
                end
                journal.Paint()
                C_QuestLog.GetNextWaypoint = originalWaypoint
                Lab.Check("state", "the shared prerequisite map reading is reused within one paint", 1, waypointReads)
                local turnIn
                for _, card in ipairs(journal.questCards) do
                    if card.quest.id == 880 then turnIn = card; break end
                end
                Lab.Check("construct", "the ready reference quest offers its directly verified pin", true,
                    turnIn and turnIn.pin:IsVisible())
                turnIn.pin:Click()
                local pinned = C_Map.GetUserWaypoint()
                Lab.Check("state", "the inline pin selects the actual quest and places its verified waypoint", true,
                    journal.questID == 880 and pinned and pinned.uiMapID == 1413 and pinned.position.x == .5226)
                journal.questCancelButton:Click()
                A.Open("journal", { instance = 43, tab = "quests", questID = 914 })
                Lab.Check("construct", "ready prerequisite names its hand-in", "Turn in Altered Beings first", journal.questNext:GetText())
                Lab.Check("construct", "ready prerequisite names its quest receiver", true,
                    journal.questTravelHint:GetText():find("Tonga Runetotem", 1, true) ~= nil)
                journal.questWaypointButton:Click()
                local nextPoint = C_Map.GetUserWaypoint()
                Lab.Check("state", "prerequisite click reaches the verified receiver", true,
                    nextPoint and nextPoint.uiMapID == 1413 and nextPoint.position.x == .5226)
                journal.questCancelButton:Click()
                A.Open("journal", { instance = 43, tab = "quests", questID = 880 })
                A.Open("journal", { instance = 43, tab = "quests", questID = 914 })
                local first, second = journal.questRewards[1], journal.questRewards[2]
                Lab.Check("layout", "reward choices precede the optional details", true,
                    second:IsShown() and second:GetTop() > journal.questPrereq:GetTop()
                    and math.abs(first:GetTop() - second:GetTop()) < 1)
                Lab.Check("layout", "a blocked profile can inspect rewards before future pickup details", true,
                    first:GetTop() > journal.questPickupCard:GetTop())
                A.Loot.SetWished(6505, true)
                journal.Paint()
                Lab.Check("construct", "the reward section signals a relevant wishlist item", true,
                    journal.questRewardPurpose:IsVisible()
                    and journal.questRewardPurpose:GetText():find("Wishlist choice · Crescent Staff", 1, true) ~= nil
                    and journal.questRewardPurpose:GetTop() > journal.questRewards[1]:GetTop())
                local hides
                for _, row in ipairs(journal.questCards) do
                    if row:IsShown() and row.quest.id == 1486 then
                        hides = row.detail:GetText()
                        Lab.Check("construct", "the row includes a visible measured progress rail", true,
                            row.progress:IsShown() and row.progress.fraction == .2)
                    end
                end
                Lab.Check("construct", "checklist shows the exact collection count", true, hides and hides:find("4/20", 1, true) ~= nil)
                journal.quests:SetVerticalScroll(0)
            elseif pose == "fresh-quest-checklist" then
                local journal = A.Journal
                local _, counts = journal.QuestChecklist(journal.QuestRows(journal.selected), "", {}, true)
                for _, state in ipairs({ "turnin", "active", "available", "locked", "complete", "unknown" }) do
                    Lab.Check("state", "checklist contains " .. state, true, counts[state] and counts[state] > 0)
                end
                Lab.Check("construct", "ready quest has next step and completed objectives", true,
                    journal.nextCard:IsVisible() and journal.questGoalsTitle:GetText():find("2/2", 1, true) ~= nil)
                Lab.Check("construct", "context labels the distinct route waypoint", "Navigate to quest waypoint", journal.questWaypointButton:GetText())
                Lab.Check("construct", "current quest-log route is distinguished from the listed NPC", true,
                    journal.questTravelHint:GetText():find("Quest log waypoint", 1, true) ~= nil
                    and journal.questPickupCard.location:GetText():find("70.6, 31.4", 1, true) ~= nil)
                journal.questWaypointButton:Click()
                local pin = journal.QuestTravel().pin
                Lab.Check("state", "the button saves the TwichUI pin", 1456, R.Pins.FindLocal(pin).map)
                Lab.Check("state", "the button starts guidance to the same map", 1456, R.Nav.Snapshot().dest.map)
                Lab.Check("state", "guidance uses the live waypoint coordinates", .43, R.Nav.Snapshot().dest.x)
                Lab.Check("state", "the game reads back the new waypoint", 1456, C_Map.GetUserWaypoint().uiMapID)
                A.Open("journal", { instance = 389, tab = "quests", questID = 5722 })
                Lab.Check("construct", "active quest offers objective guidance", "Navigate to objective", journal.questWaypointButton:GetText())
                Lab.Check("state", "the simulator establishes a different owned navigation destination", true,
                    R.Nav.StartAt(1456, .41, .48, "Existing destination", "map"))
                journal.Paint()
                Lab.Check("construct", "the primary action discloses replacing an existing route", "Switch route", journal.questWaypointButton:GetText())
                journal.questWaypointButton:Click()
                Lab.Check("state", "replacing guidance moves the same addon pin", 1454, R.Pins.FindLocal(pin).map)
                journal.questCancelButton:Click()
                Lab.Check("state", "cancelling removes only the owned guidance", true,
                    not R.Pins.FindLocal(pin) and not R.Nav.Snapshot().dest and not C_Map.GetUserWaypoint())
                A.Open("journal", { instance = 389, tab = "map" })
                Lab.Check("construct", "other tabs restore the instance catalogue", true,
                    journal.cat:IsVisible() and journal.panels.map:IsVisible() and not journal.questWorkspace:IsShown())
                A.Open("journal", { instance = 389, tab = "quests", questID = 5723 })
                journal.questCompleted:Click()
            elseif pose == "fresh-ragefire-chain" then
                local journal = A.Journal
                journal.tabs.overview:Click()
                Lab.Check("construct", "full dungeon catalogue label fits", false, journal.seg.dungeon.text:IsTruncated())
                Lab.Check("construct", "full archive catalogue label fits", false, journal.seg.reference.text:IsTruncated())
                Lab.Check("construct", "full raid catalogue label fits", false, journal.seg.raid.text:IsTruncated())
                journal.tabs.quests:Click()
                local go = journal.questStepButton:IsShown() and journal.questStepButton or journal.questWaypointButton
                Lab.Check("state", "Next Step leads to the earliest unmet prerequisite", 5726,
                    go.entry and go.entry.quest.id or go.step and go.step.entry.quest.id)
                Lab.Check("construct", "the checklist is the default", true, journal.quests:IsVisible() and journal.nextCard:IsVisible())
                go:Click()
                Lab.Check("state", "prerequisite opens the exact earliest quest", 5726, journal.questID)
                A.Open("journal", { instance = 389, tab = "quests", questID = 5727 })
                if not journal.questDetailsOpen then journal.questPrereq:Click() end
                Lab.Check("construct", "prerequisite disclosure keeps exact identities", 5726, journal.questChain[1].entry.quest.id)
                A.Open("journal", { instance = 389, tab = "quests", questID = 5761 })
            elseif pose == "fresh-quest-tree" or pose == "fresh-compact-quest-tree" then
                local journal, tree = A.Journal, A.Journal.questTree
                if pose == "fresh-compact-quest-tree" then W.Frame():SetScale(W.Frame():GetScale() * .8) end
                Lab.Check("construct", "Quest Journey is available for linked quests", true, journal.questTreeToggle:IsEnabled())
                journal.questTreeToggle:Click()
                Lab.Check("construct", "Journey and details appear together", true, tree.scroll:IsVisible() and journal.questScroll:IsVisible())
                Lab.Check("state", "Journey retains the selected quest", 5761, journal.questID)
                Lab.Check("state", "parallel branches share one visual column", tree.graph.nodes[5728].x, tree.graph.nodes[5761].x)
                Lab.Check("state", "parallel branches occupy different vertical lanes", true, tree.graph.nodes[5728].y ~= tree.graph.nodes[5761].y)
                Lab.Check("state", "quest edges advance from left to right", true, tree.graph.nodes[5726].x < tree.graph.nodes[5727].x)
                Lab.Check("construct", "independent live progress status", "Completed", tree.nodes[5726].status:GetText())
                Lab.Check("construct", "unknown status remains explicit", "Unknown", tree.nodes[5727].status:GetText())
                Lab.Check("construct", "the earliest unresolved prerequisite is marked without claiming availability", true,
                    tree.nodes[5727].chapter:GetText() == "Check first" and tree.nodes[5727].accent:IsShown())
                Lab.Check("construct", "directed branch connectors are drawn", true, #tree.arrows == #tree.graph.edges)
                for id, node in pairs(tree.nodes) do
                    Lab.Check("construct", "journey quest label fits for " .. id, false, node.label:IsTruncated())
                end
                if tree.forward:IsEnabled() then
                    local previous = tree.pan
                    tree.forward:Click()
                    Lab.Check("construct", "long journeys page horizontally", true, tree.pan > previous and tree.back:IsEnabled())
                    tree.back:Click()
                end
                local graph = tree.graph
                tree.nodes[5727]:Click()
                Lab.Check("state", "clicking a Journey node opens the exact quest", 5727, journal.questID)
                Lab.Check("state", "same Journey stays visible when navigating", true, tree.active and tree.graph == graph)
                Lab.Check("construct", "the newly selected node is highlighted", true, tree.nodes[5727].twichSelected)
                journal.questListToggle:Click()
                Lab.Check("construct", "the checklist remains accessible with the same quest selected", true, journal.quests:IsVisible() and journal.questID == 5727)
                journal.questTreeToggle:Click()
                tree.nodes[5761]:Click()
                Lab.Check("construct", "a prerequisite redirects guidance away from premature pickup", true,
                    journal.questWaypointButton:IsVisible() and not journal.questPickupCard.hit:IsEnabled())
                local completion = C_QuestLog.IsQuestFlaggedCompleted
                C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 5726 or id == 5727 end
                journal.Paint()
                local go = journal.questWaypointButton
                Lab.Check("construct", "shared pickup and turn-in location offers a single action", true,
                    go:IsVisible() and not journal.questTurnInCard:IsShown())
                Lab.Check("state", "known waypoint is read only in this pose", 1454, go.point and go.point[1])
                C_QuestLog.IsQuestFlaggedCompleted = completion
                journal.Paint()
            elseif pose == "fresh-hall-tree" then
                local journal, tree = A.Journal, A.Journal.questTree
                journal.questTreeToggle:Click()
                Lab.Check("state", "Hall displays its exact starter and successor", true, tree.nodes[96391] ~= nil and tree.nodes[96393] ~= nil)
                tree.nodes[96391]:Click()
                Lab.Check("state", "Hall starter opens the Dark Iron Map step", 96391, journal.questID)
                Lab.Check("construct", "known item-start acquisition is visible", true,
                    journal.questPickupCard.location:IsVisible() and journal.questPickupCard.location:GetText():find("Dark Iron Map", 1, true) ~= nil)
            elseif pose == "fresh-hall-quests" then
                local journal = A.Journal
                Lab.Check("state", "exact Hall quest detail opens", 96403, journal.questID)
                Lab.Check("construct", "Hall pickup names its NPC and location", true,
                    journal.questPickupCard.location:IsVisible() and journal.questPickupCard.location:GetText():find("Thom Filch", 1, true) ~= nil
                        and journal.questWaypointButton.point and journal.questWaypointButton.point[1] == 1455)
                Lab.Check("construct", "choice rewards are labelled", true, journal.questChoiceTitle:IsShown())
                A.Open("journal", { instance = 3065, tab = "quests", questID = 96393 })
                if not journal.questDetailsOpen then journal.questPrereq:Click() end
                Lab.Check("state", "the Hall's quest starter opens from the chain", 96391, journal.questChain[1].entry.quest.id)
                journal.questChain[1]:Click()
                Lab.Check("state", "the Dark Iron Map starts the quest", 96391, journal.questID)
                A.Open("journal", { instance = 3065, tab = "quests", questID = 96403 })
            elseif pose == "fresh-hall-bosses" then
                Lab.Check("state", "the Forever encounter name takes precedence", "Infurnus", A.Content.Boss(A.Journal.selected, "Infurnus").name)
            elseif pose == "fresh-hyjal-portraits" then
                local journal = A.Journal
                local portrait = journal.bossPortrait
                Lab.Check("construct", "Hyjal encounter detail shows its portrait region", true, portrait:IsVisible())
                Lab.Check("state", "the selected group shows its reviewed member", "Valdrus Blackthorne", portrait.encounterMember)
                local selected, visible = journal.boss, false
                for _, row in ipairs(journal.bossList.rows) do
                    if row.data == selected and row:IsVisible() and row.sel.parts[1]:IsShown() then visible = true end
                end
                Lab.Check("construct", "the exact encounter link reveals the selected roster row", true, visible)
                journal.bossList:ScrollTo(1)
                journal.Paint()
                Lab.Check("state", "ordinary repaints respect manual roster scrolling", true,
                    journal.bossList.offset == 0 and journal.boss == selected)
                A.Open("journal", { instance = 2981, tab = "bosses", boss = selected.key })
                local pinned, count = A.Reference.portraits[2981], 0
                for _, boss in ipairs(journal.selected.bosses) do
                    if pinned[A.Content.Normalize(boss.name)] then count = count + 1 end
                end
                Lab.Check("state", "the thirteen canonical Hyjal encounters have exact display mappings", 13, count)
            elseif pose == "fresh-barrow-portraits" then
                local journal = A.Journal
                local encounter = A.Content.BossByEncounter(journal.selected, 3488)
                Lab.Check("construct", "Barrow encounter detail shows its portrait region", true, journal.bossPortrait:IsVisible())
                Lab.Check("state", "the selected encounter identifies Darlissa", "Darlissa", journal.bossPortrait.encounterMember)
                Lab.Check("state", "all standard Barrow bosses plus the bonus are present", 9, #journal.selected.bosses)
                Lab.Check("state", "the verified bonus challenge keeps its optional distinction", "Optional challenge", A.Content.EncounterStatus(encounter))
            elseif pose == "fresh-aquanis-circlet" then
                local item = A.LootIndex.list.rows[1]
                Lab.Check("construct", "circlet row names the exact boss", "Baron Aquanis", item.source:GetText())
                Lab.Check("construct", "circlet row names the observed evidence", "Player records", item.provText:GetText())
                Lab.Check("construct", "circlet tooltip credits the recorder", true,
                    item.icon.extra:find("Forever Drop Tables", 1, true) ~= nil)
            elseif minimapCounts[pose] then
                local map, count = A.Journal.map, 0
                for _, tile in ipairs(map.tiles) do if tile:IsShown() then count = count + 1 end end
                Lab.Check("state", "only verified local tile IDs are drawn", minimapCounts[pose], count)
                Lab.Check("state", "the current dungeon's minimap is selected", dest[2].instance, map.minimap and map.minimap[1])
                Lab.Check("construct", "the canvas identifies an overhead view", true, map.view:IsShown()
                    and map.caption:GetText():find(pose == "fresh-drowned-excerpt" and "Overhead excerpt" or "Overhead view", 1, true) ~= nil)
                Lab.Check("state", "the minimap supplies no floor plan or boss preview", true, map.data == nil and not map.toggle:IsShown())
                if map.tankToggle:IsShown() then
                    Lab.Check("state", "a guide on this map uses landmarks independently of the artwork", true,
                        A.Journal.SetTankAssist(true) and map.tank.plan.textOnly)
                    A.Journal.SetTankAssist(false)
                end
                if pose == "fresh-hall-minimap" then
                    Lab.Check("construct", "empty perimeter is cropped at the reviewed pixel bounds", true,
                        map.page:GetWidth() == 306 and map.page:GetHeight() == 406)
                    Lab.Check("construct", "interior art never shows an exterior entrance pin", false, map.entrancePin:IsShown())
                    map.mode:Click()
                    Lab.Check("state", "separate approach option uses Ironforge", 1455, map.approach and map.approach[1])
                    Lab.Check("state", "the switch clears the overhead scene", nil, map.minimap)
                    Lab.Check("construct", "the exterior draws the exact client entrance", "journal",
                        map.entrancePin:IsShown() and map.entrancePin.source)
                    map.mode:Click()
                    Lab.Check("state", "the toggle restores the authentic overhead scene", 3065, map.minimap and map.minimap[1])
                    Lab.Check("construct", "switching back hides the entrance pin", false, map.entrancePin:IsShown())
                elseif pose == "fresh-drowned-excerpt" then
                    Lab.Check("construct", "excerpt pieces use the native model XY positions", true,
                        map.page:GetWidth() == 280 and map.page:GetHeight() == 542
                            and map.tiles[1]:GetWidth() == 69 and map.tiles[1]:GetHeight() == 68)
                    Lab.Check("construct", "the excerpt is visibly labeled with its area name", true,
                        map.caption:GetText():find("Ataal'Byzal", 1, true) ~= nil and not map.entrancePin:IsShown())
                end
            elseif pose == "fresh-hall-map" then
                local map = A.Journal.map
                Lab.Check("state", "the Hall approach identifies Ironforge", 1455, map.approach and map.approach[1])
                Lab.Check("construct", "the fallback renders authentic exterior tiles", true, map.view:IsShown())
                Lab.Check("state", "the exterior stays distinct from interior data", nil, map.data)
                Lab.Check("construct", "the approach caption explains the missing interior", true,
                    map.caption:GetText():find("Interior unavailable", 1, true) ~= nil)
                Lab.Check("construct", "the fallback offers the native world map", "Open world map", map.route:GetText())
                Lab.Check("construct", "the native entrance is marked on the approach", "journal",
                    map.entrancePin:IsShown() and map.entrancePin.source)
                C_EncounterJournal.GetDungeonEntrancesForMap = function() return {} end
                A.Open("journal", dest[2])
                Lab.Check("construct", "a reference approach is labeled as approximate", "openmap",
                    map.entrancePin:IsShown() and map.entrancePin.source)
                Lab.Check("construct", "the visible caption identifies that approximate mark", true,
                    map.caption:GetText():find("Approximate approach marked.", 1, true) ~= nil)
            elseif pose == "fresh-archive" then
                Lab.Check("state", "unavailable raid opens the archive", "reference", A.Journal.kind)
                Lab.Check("state", "archived raid cannot open preparations", false, A.Journal.tabs.prep:IsEnabled())
                local labels = {}
                for _, row in ipairs(A.Journal.list.rows) do
                    if row.data and row:IsShown() then
                        labels[row.data.availability] = row.level:GetText()
                        Lab.Check("construct", "archive subtitle fits for " .. row.data.name, false, row.level:IsTruncated())
                    end
                end
                Lab.Check("construct", "Archive identifies realm uncertainty", "Unconfirmed", labels.unconfirmed)
                Lab.Check("construct", "Archive identifies unsupported content", "Unsupported", labels.unsupported)
            elseif pose == "fresh-watchers" then
                Lab.Check("state", "The Watchers catalog includes sourced rewards", true,
                    #A.Loot.Search({ faction = 2819, kind = "reputation", browse = true }) >= 5)
            elseif pose == "fresh-gnomeregan" or pose == "fresh-uldaman" then
                local banner = A.UI.BannerPath(A.Journal.selected)
                Lab.Check("construct", "dedicated instance landscape selected", true,
                    banner:find(pose:sub(7), 1, true) ~= nil and A.Journal.banner:IsVisible())
                if pose == "fresh-uldaman" then
                    local portrait
                    for _, tile in ipairs(A.Journal.previewBosses) do
                        if tile:IsVisible() and tile.boss.name == "The Lost Dwarves" then portrait = tile.art; break end
                    end
                    Lab.Check("state", "the encounter portrait depicts Baelog", "Baelog", portrait and portrait.encounterMember)
                end
            elseif pose == "fresh-journal-loot" then
                local item
                for _, row in ipairs(A.Journal.loot.rows) do
                    if row.data and row.data.item == 14148 then item = row; break end
                end
                Lab.Check("construct", "sourced row shows the client identity", "Crystalline Cuffs", item and item.name:GetText())
                Lab.Check("construct", "source marks the entry as reference", "Forever reference", item and item.provText:GetText())
                Lab.Check("construct", "provenance tooltip credits the source", true, item
                    and item.icon.extra:find("AllTheThings", 1, true) ~= nil)
            elseif pose == "fresh-loot-recorded" or pose == "fresh-loot-treasure" then
                local playerRecord = pose == "fresh-loot-recorded"
                local expected = dest[2].item
                local item = A.LootIndex.list.rows[1]
                Lab.Check("state", "exact loot route opens the matching item", expected, item.data and item.data.item)
                Lab.Check("construct", "loot row shows the exact source",
                    playerRecord and "Bazil Thredd" or "Knot Thimblejack's Cache", item.source:GetText())
                Lab.Check("construct", "loot row shows the evidence label",
                    playerRecord and "Player records" or "Forever reference", item.provText:GetText())
                Lab.Check("construct", "item tooltip credits its reference", true,
                    item.icon.extra:find(playerRecord and "Efficient Games" or "AllTheThings", 1, true) ~= nil)
            elseif pose == "fresh-loot-earlier" then
                local item = A.LootIndex.list.rows[1]
                Lab.Check("state", "exact loot filter opens Rockslicer", 872, item.data and item.data.item)
                Lab.Check("construct", "earlier roll shows the exact boss", "Rhahk'Zor", item.source:GetText())
                Lab.Check("construct", "earlier roll has a distinct source label", "Earlier records", item.provText:GetText())
                Lab.Check("construct", "earlier tooltip retains the source build", true,
                    item.icon.extra:find("Efficient Games · Build 71139", 1, true) ~= nil)
                item.star:Click()
                Lab.Check("state", "earlier drops can still be wishlisted", true, A.Loot.IsWished(872))
                Lab.Check("state", "an older-only drop is excluded from automatic dungeon matches", 0, A.Loot.WishedCount(36))
            elseif pose == "fresh-loot-starter" then
                local item = A.LootIndex.list.rows[1]
                Lab.Check("construct", "starter item retains its actual boss", "Relic Guardian", item.source:GetText())
                Lab.Check("construct", "the starter item explains what it does", 1, item.kind:GetText():find("Quest starter", 1, true))
                Lab.Check("construct", "the tooltip names the quest it starts", true,
                    item.icon.extra:find("Starts Elder Knowledge.", 1, true) ~= nil)
            elseif pose == "fresh-loot-quest-reward" then
                local item = A.LootIndex.list.rows[1]
                Lab.Check("state", "reward is attributed to the exact quest", 7201, item.data.questID)
                Lab.Check("construct", "reward row links the originating quest", "The Last Element", item.source:GetText())
                Lab.Check("construct", "reward row credits the player records", "Player records", item.provText:GetText())
            elseif pose == "fresh-loot-assembly" then
                local item = A.LootIndex.list.rows[1]
                Lab.Check("construct", "assembly has a visibly distinct source", "Assemble from drops", item.source:GetText())
                Lab.Check("construct", "assembly tooltip gives the two components", true,
                    item.icon.extra:find("Jang'thraze the Protector + Sang'thraze the Deflector", 1, true) ~= nil)
            elseif pose == "fresh-loot-pool" then
                local item = A.LootIndex.list.rows[1]
                Lab.Check("construct", "shared recipe leaves the individual boss open", "Shared recipe pool", item.source:GetText())
                Lab.Check("state", "shared pool row has no boss association", nil, item.data.boss)
                Lab.Check("construct", "shared pool tooltip explains the evidence", true,
                    item.icon.extra:find("AllTheThings lists this recipe in a pool", 1, true) ~= nil)
            elseif pose == "fresh-loot-ragefire-recipe" then
                local row = A.LootIndex.list.rows[1]
                Lab.Check("state", "Ragefire recipe uses the confirmed item ID", 253910, row.data and row.data.item)
                Lab.Check("construct", "Ragefire recipe identifies its exact source", "Bazzalan", row.source:GetText())
                Lab.Check("construct", "Ragefire recipe displays current player evidence", "Player records", row.provText:GetText())
            elseif pose == "fresh-loot-polestar" then
                local item = A.LootIndex.list.rows[1]
                Lab.Check("construct", "recorded blueprint identifies its exact source", "Gilnid", item.source:GetText())
                Lab.Check("construct", "recorded blueprint displays earlier evidence", "Earlier records", item.provText:GetText())
                Lab.Check("construct", "item tooltip credits the recording source and age", true,
                    item.icon.extra:find("Polestar Recorder · Snapshot through 2026-11-20", 1, true) ~= nil)
            elseif pose == "fresh-loot-objective" then
                local item = A.LootIndex.list.rows[1]
                Lab.Check("construct", "quest objective identifies its source boss", "Durgen Dirgehammer", item.source:GetText())
                Lab.Check("construct", "quest objective gets a distinct type", 1, item.kind:GetText():find("Quest objective", 1, true))
                Lab.Check("construct", "quest loot explains its eligibility", true,
                    item.icon.extra:find("Quest loot while eligible for Old Ironforge Incursion.", 1, true) ~= nil)
            end
            if pose == "fresh-finder-levels" then
                local tank = Member("Ashbark Stonepelt", "Warrior", "TANK")
                tank.level, tank.areaName, tank.isLeader = 14, "Orgrimmar", true
                local healer = Member("Eveningfern Skyfall", "Druid", "HEALER")
                healer.level, healer.areaName = 14, "Orgrimmar"
                results[5] = { members = { tank, healer }, acts = { 103 }, open = { 0, 0, 3 } }
                ids[#ids + 1] = 5
                GF.SetMode("groups")
                GF.SetActivities({ [101] = true, [102] = true, [103] = true })
                GF.ChangeFilter("needsRole", false)
                Search()
                Lab.Check("state", "current-level group ranked first", tank.name, GF.rows[1] and GF.rows[1].leader)
                Lab.Check("state", "higher groups still visible", true, GFRows()["Stoneward Ironhide"] ~= nil)
                local preview = GF.Window.frame.detail
                local beforeSelection = searches
                Lab.Check("construct", "top group is visible before any contact target is selected", true,
                    preview.candidate == GF.rows[1] and GF.selected == nil and preview.select:IsVisible() and not preview.whisper:IsShown())
                preview.select:Click()
                Lab.Check("state", "explicit preview selection keeps the current search", true,
                    GF.selected and GF.selected.id == 5 and searches == beforeSelection)
                Lab.Check("construct", "level-appropriate listing has Journal navigation", true, GF.Window.frame.detail.journal:IsShown())
                local before = searches
                GF.SetContextActivities({ [103] = true })
                local detail = GF.Window.frame.detail
                Lab.Check("construct", "an unselected single-dungeon scope displays artwork and browse context", true,
                    detail.hero:IsVisible() and detail.title:GetText() == "Ragefire Chasm" and detail.journal:IsVisible()
                    and not detail.whisper:IsShown())
                Lab.Check("state", "opening a dungeon context leaves searching under player control", before, searches)
            end
            if pose == "fresh-loot" then
                local index = A.LootIndex
                local nearby, relevant = #index.list.data, true
                for _, row in ipairs(index.list.data) do relevant = relevant and A.Loot.AroundLevel(row, 14, "Horde") end
                Lab.Check("state", "fresh loot shows gear for nearby Horde dungeons", true, nearby > 0 and relevant)
                Lab.Check("state", "loot for the current level precedes future gear", 389, index.list.data[1] and index.list.data[1].instance)
                index.all:Click()
                Lab.Check("state", "browse all removes the character filters", true, not index.f.near and #index.list.data > nearby)
                A.Open("loot", { mode = "dungeon", reset = true, near = true, usable = true })
            end
        end
        Lab.Settle(.3)
    end)
    Lab.Finish(); return
end

Lab.Step("turned on and listening", function()
    R:SetEnabled("adventureCenter", true)   -- off by default
    Lab.Check("init", "switch on", true, R:Enabled("adventureCenter"))
    Lab.Check("init", "listening", true, A.active and A.ListenerCount() > 10)
    Lab.Check("init", "no tracker outside instances", false, A.Tracker.IsShown())
end)

Lab.Step("wishlist a drop and see it on a listing", function()
    A.Store.Set("badgeWishlist", true); A.Store.Set("badgeRating", true)
    A.Loot.SetWished(11684, true)                  -- Emperor Dagran Thaurissan's drop (reference data)
    LFGBrowseFrame = LFGBrowseFrame or CreateFrame("Frame", nil, UIParent)
    Event("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
    local entry
    for _, child in ipairs({ LFGBrowseFrame:GetChildren() }) do
        if child.text and child.text.GetText and child.text:GetText() == "TwichUI Browse" then entry = child end
    end
    assert(entry, "native Browse entry"):Click()      -- Blizzard's entry point opens the Adventure Center's Group Finder page
    Lab.Settle(.3)
    GF.SetMode("groups")
    GF.SetActivities({ [101] = true, [102] = true })
    GF.ChangeFilter("needsRole", false)
    Lab.Check("construct", "Adventure Center shown", true, W.IsShown())
    Lab.Check("construct", "Group Finder embedded", true, GF.Window.IsEmbedded() and GF.Window.IsShown())
    Lab.Check("state", "opening never searches", 0, searches)
    Search()
    local rows = GFRows()
    local info = A.Items.Get(11684, "Ironfoe")
    local brd = rows["Stoneward Ironhide"]
    Lab.Check("state", "listings loaded", true, brd ~= nil and rows["Ashfen Greymantle"] ~= nil)
    Lab.Check("construct", "BRD listing shows the wishlist badge", "1", brd and brd.wishText:IsShown() and brd.wishText:GetText())
    local scholo = rows["Ashfen Greymantle"]
    Lab.Check("construct", "Scholomance listing has no badge", false, scholo and scholo.badges:IsShown())
    Lab.Check("construct", "recommendation card for BRD", "Blackrock Depths", A.Recommend.Top(1)[1] and A.Recommend.Top(1)[1].instance.name)
end)

if pose == "tracker-short" or pose == "tracker-clear" then
    Lab.Step("short dungeon progress and defeated portraits", function()
        W.Hide()
        where.inside, where.short, party = true, true, true
        Event("PLAYER_ENTERING_WORLD", false, false)
        local short = A.Runs.Current()
        local inst = A.Runs.Content(short)
        Lab.Check("state", "track Ragefire Chasm", 389, short.instance)
        local clear = pose == "tracker-clear"
        for i, boss in ipairs(inst.bosses) do
            if clear or i <= 2 then Event("BOSS_KILL", 0, boss.name) end
        end
        short.started, short.gold = short.started - 792, 12827
        A.Tracker.Update({})
        Lab.Settle(.3)
        local frame = _G.TwichUIAdventureTracker
        Lab.Check("construct", "tracker remains visible", true, frame:IsShown())
        Lab.Check("construct", "short roster uses large portraits", 51, frame.medals[1]:GetWidth())
        Lab.Check("construct", "short roster has no overflow button", false, frame.more:IsShown())
        Lab.Check("construct", "defeated seal appears", true, frame.medals[1].done:IsShown())
        Lab.Check("state", "clear state follows required encounters", clear, short.completedAt ~= nil)
        if clear then
            local overlay = _G.TwichUIAdventureSummary
            Lab.Check("construct", "automatic summary leaves the tracker visible",
                true, overlay:IsShown() and overlay:GetTop() <= frame:GetBottom())
            overlay:Hide()
        end
    end)
    Lab.Finish(); return
end

local run
Lab.Step("track the run: entry, kill, loot, death", function()
    W.Hide()
    where.inside = true
    Event("PLAYER_ENTERING_WORLD", false, false)
    party = true; A.Runs.UpdateParty()
    run = A.Runs.Current()
    Lab.Check("state", "run started in BRD", 230, run and run.instance)
    Lab.Settle(.3)
    Lab.Check("construct", "tracker shown", true, A.Tracker.IsShown())
    Event("BOSS_KILL", 227, "High Interrogator Gerstahn")
    -- ENCOUNTER_END goes to TwichUI's handler directly: Blizzard's PTR feedback addon also handles the event and needs the
    -- Encounter Journal, which the simulator does not load.
    A.Runs.EncounterEnd(227, "High Interrogator Gerstahn", 1, 5, 1); Lab.Settle(.15)
    Event("BOSS_KILL", 0, "Emperor Dagran Thaurissan")
    Event("ENCOUNTER_LOOT_RECEIVED", 0, 11684, "|cffa335ee|Hitem:11684::|h[Ironfoe]|h|r", 1, UnitName("player"), "WARRIOR")
    Event("PLAYER_DEAD")
    local kills = 0 for _ in pairs(run.kills) do kills = kills + 1 end
    Lab.Check("state", "two bosses, no duplicate", 2, kills)
    Lab.Check("state", "wishlist drop no longer possible", 0, A.Runs.WishRemaining(run))
    Lab.Check("state", "loot attributed to the Emperor", true, run.loot[1] and run.loot[1].boss ~= nil)
    Lab.Settle(.3)
    local medal = _G.TwichUIAdventureTracker and select(1, _G.TwichUIAdventureTracker:GetChildren())
    Lab.Check("construct", "tracker width fits its contents", true, _G.TwichUIAdventureTracker:GetWidth() >= 500)
end)

if pose == "tracker" or pose == "small-tracker" then
    Lab.Step("long-dungeon tracker and compact layout", function()
        local frame = _G.TwichUIAdventureTracker
        Lab.Check("construct", "long roster has explicit overflow", true, frame.more:IsShown())
        run.started, run.gold = run.started - 1238, 78625
        if pose == "small-tracker" then A.Store.Set("trackerCompact", true) end
        A.Tracker.Update({})
        Lab.Check("construct", "compact setting controls presentation height", pose == "small-tracker" and 54 or 137, frame:GetHeight())
        Lab.Check("construct", "compact and expanded both retain the portrait strip", true, frame.medals[1]:IsVisible())
        Lab.Settle(.5)
    end)
    Lab.Finish(); return
end

if pose == "tracker-look-compact" then
    Lab.Step("show the compact bar with a route", function()
        A.Store.Set("trackerCompact", true)
        A.Tracker.Update({ settings = true })
        Lab.Settle(.3)
        Lab.Check("construct", "compact bar is shown", true, A.Tracker.IsShown())
    end)
    Lab.Finish(); return
end

Lab.Step("leave: the summary card, then rate a teammate", function()
    where.inside = false
    Event("PLAYER_ENTERING_WORLD", false, false)
    Lab.Settle(.3)
    Lab.Check("construct", "summary shown on leaving", true, A.Tracker.SummaryShown())
    Lab.Check("construct", "tracker hidden outside", false, A.Tracker.IsShown())
    local summary = _G.TwichUIAdventureSummary
    Lab.Check("construct", "Rate group enabled", true, summary.rate:IsEnabled())
    summary.rate:Click()
    Lab.Settle(.3)
    Lab.Check("construct", "Players page opened on the run", "players", W.page)
    -- The run is still open (re-entry within the hour continues it), so rate through the page's stars on the run's member.
    A.Players.Ensure(run.party[1])
    Lab.Check("state", "teammate recorded by full name", "Dawnmend Brightwater", run.party[1] and run.party[1].key)
    A.Players.Review("Dawnmend Brightwater", 4, { Reliable = true }, "Kept us alive in the Grim Guzzler")
    Lab.Settle(.2)
end)

Lab.Step("the rating appears on a later listing", function()
    party = false
    A.Open("groupFinder")
    Lab.Settle(.2)
    Search()
    local rows = GFRows()
    local dawn = rows["Dawnmend Brightwater"]
    Lab.Check("construct", "rated leader marked as a personal rating", "My 4/5", dawn and dawn.metText:IsShown() and dawn.metText:GetText())
    Lab.Check("construct", "unknown leader unmarked", false, rows["Stoneward Ironhide"] and rows["Stoneward Ironhide"].metText:IsShown())
    Lab.Check("state", "no automatic contact or search beyond clicks", 2, searches)
end)

Lab.Step("readiness: bags, bank, deficit", function()
    local pid = A.Readiness.AddTemplate(1)
    A.Readiness.SetActive(pid)
    local char = A.Store.Char()
    char.bank = { t = time() - 5 * 86400, items = { [13446] = 2, [14530] = 20 } }   -- an old reading: stale on purpose
    local _, profile = A.Readiness.Active()
    local e = A.Readiness.Evaluate(profile)
    local potion
    for _, row in ipairs(e.rows) do if row.item == 13446 then potion = row end end
    Lab.Check("state", "stale bank flagged", true, potion and potion.bankStale)
    Lab.Check("state", "deficit after bags and bank", "acquire", potion and potion.status)
end)

local pages = { overview = "overview", finder = "groupFinder", ["finder-preview"] = "groupFinder", ["dense-finder"] = "groupFinder", ["ready-complete"] = "readiness", ["ready-unknown"] = "readiness", ["small-readiness"] = "readiness", ["journal-loot"] = "journal", recruit = "groupFinder", journal = "journal", loot = "loot", readiness = "readiness", players = "players", small = "journal", ["small-overview"] = "overview",
    history = "history", progression = "progression", reputation = "reputation", lootboss = "loot", bosses = "journal", map = "journal" }
pages["recruit-inbox"] = "groupFinder"
local completeRun
Lab.Step("preserve a resumed partial run and record a separate clear", function()
    local historyPose = pose == "history" or pose == "history-delete"
    if pose ~= "overview" and pose ~= "progression" and not historyPose and pose ~= "journal-history" and pose ~= "complete-summary"
        and pose ~= "small-overview" and pose ~= "players" then return end
    where.inside, party = true, true
    Event("PLAYER_ENTERING_WORLD", false, true)
    Lab.Check("state", "reload flag resumes the same run", run.id, A.Runs.Current().id)
    A.Runs.OnReset("Blackrock Depths")
    Lab.Check("state", "reset preserves the partial outcome", "partial", run.state)
    Event("PLAYER_ENTERING_WORLD", false, false)
    local clear = A.Runs.Current()
    completeRun = clear
    assert(clear.id ~= run.id, "reset starts a separate run")
    clear.started = clear.started - 2481
    clear.gold = 124550
    for _, boss in ipairs(A.Runs.Content(clear).bosses) do Event("BOSS_KILL", 0, boss.name) end
    Event("ENCOUNTER_LOOT_RECEIVED", 0, 11684, "|cffa335ee|Hitem:11684::|h[Ironfoe]|h|r", 1, UnitName("player"), "PALADIN")
    A.Runs.OnReset("Blackrock Depths")
    where.inside, party = false, false
    Event("PLAYER_ENTERING_WORLD", false, false)
    Lab.Check("state", "all required kills produce a complete record", "complete", clear.state)
    Lab.Check("state", "both runs appear in history", 2, #A.Runs.History({ instance = 230 }))
    if not historyPose and pose ~= "players" then return end
    local companions = {
        { key = "Mirella Oakbloom", name = "Mirella Oakbloom", class = "DRUID" },
        { key = "Rookblade Vessmark", name = "Rookblade Vessmark", class = "ROGUE" },
        { key = "Emberweft Coil", name = "Emberweft Coil", class = "MAGE" },
    }
    for i, id in ipairs({ 33, 289, 329 }) do
        local inst = A.Content.Instance(id)
        local db = A.Store.DB()
        local started = time() - 86400 * i
        local record = { id = db.nextRun, name = inst.name, content = id, instance = id, kind = "party",
            state = i == 2 and "partial" or "complete", started = started, last = started + 1740 + i * 180,
            char = clear.char, kills = {}, party = companions, loot = {}, deaths = i - 1, gold = 62300 + i * 1900, xp = 0, flags = {} }
        for j, boss in ipairs(inst.bosses) do
            if not boss.optional and not boss.rare and (record.state == "complete" or j <= 2) then
                record.kills[boss.key] = { name = boss.name, t = started + 100 * j }
            end
        end
        db.nextRun = db.nextRun + 1
        table.insert(db.runs, 1, record)
        A.Players.RecordRun(record)
    end
    for i, player in ipairs(companions) do
        A.Players.Review(player.key, 6 - i, {}, i == 1 and "Helpful with route choices and quest stops." or nil)
    end
    A.Loot.SetWished(11815, true)
    A.Loot.SetWished(12583, true)
    Lab.Check("state", "dense run fixture records five runs", 5, #A.Runs.History())
    Lab.Check("state", "fixture teammate shares three runs", 3, #A.Players.Get(companions[1].key).runs)
end)
Lab.Step("show the page for this capture", function()
    A.Tracker.Hide()
    local summary = _G.TwichUIAdventureSummary
    if summary then summary:Hide() end
    if pose == "summary" or pose == "complete-summary" then A.Tracker.ShowSummary(completeRun or run); Lab.Settle(.3); return end
    if pose == "reputation" or pose == "progression" then
        local standings = {
            [59] = { factionID = 59, name = "Thorium Brotherhood", reaction = 6, currentReactionThreshold = 9000,
                nextReactionThreshold = 21000, currentStanding = 15700 },
            [72] = { factionID = 72, name = "Stormwind", reaction = 5, currentReactionThreshold = 3000,
                nextReactionThreshold = 9000, currentStanding = 4850, description = "Your standing with Stormwind." },
        }
        C_Reputation.GetFactionDataByID = function(id) return standings[id] end
        C_Reputation.GetNumFactions = function() return 2 end
        C_Reputation.GetFactionDataByIndex = function(i) return standings[({ 59, 72 })[i]] end
        A.Recommend.Invalidate("reputation")
    end
    A.Open(pages[pose] or "overview", pose == "journal" and 230 or pose == "small" and 230 or nil)
    if pose == "history" or pose == "history-delete" then
        A.Open("history", { run = run.id })
        local frames, count = { W.pages.history.host }, 0
        for _, frame in ipairs(frames) do
            if frame:IsVisible() then
                for _, region in ipairs({ frame:GetRegions() }) do
                    if region:IsObjectType("FontString") and region:IsVisible() and region:GetText() == "Unrecorded" then
                        count = count + 1
                        Lab.Check("layout", "unrecorded label fits", true, region:GetWidth() >= region:GetStringWidth())
                        local list = frame:GetParent()
                        Lab.Check("layout", "full encounter row fits the viewport", true,
                            frame:GetBottom() >= list:GetBottom() - 1)
                    end
                end
                for _, child in ipairs({ frame:GetChildren() }) do frames[#frames + 1] = child end
            end
        end
        Lab.Check("layout", "partial run displays unrecorded encounters", true, count > 0)
        local history = A.History
        Lab.Check("layout", "long encounter roster keeps remaining encounters scrollable",
            true, #history.bosses.data > history.bosses.visible and history.bosses.slider:IsVisible())
        history.bosses:ScrollTo(#history.bosses.data)
        local final = history.bosses.rows[history.bosses.visible]
        Lab.Check("layout", "last encounter is reachable and stays inside its card",
            true, final.data == history.bosses.data[#history.bosses.data] and final:GetBottom() >= history.encounters:GetBottom())
        history.bosses:ScrollTo(1)
        history.actions:Click()
        history.actionMenu.items[1]:Click()
        Lab.Check("construct", "run deletion requires confirmation for the selected record",
            true, history.confirm:IsVisible() and history.deleteRun == run and A.Runs.ByID(run.id) == run)
        Lab.Check("layout", "the dialog and both buttons render above Adventure Center", true,
            history.confirm:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and history.delete:GetFrameStrata() == history.confirm:GetFrameStrata()
            and history.cancelDelete:GetFrameStrata() == history.confirm:GetFrameStrata())
        history.cancelDelete:Click()
        Lab.Check("state", "cancel keeps the selected run", run, A.Runs.ByID(run.id))
        local other
        for _, row in ipairs(history.list.rows) do
            if row:IsVisible() and row.data ~= run and A.Runs.CanDelete(row.data) then other = row; break end
        end
        local record = assert(other.data)
        other:Click("RightButton")
        Lab.Check("construct", "right-click uses the clicked row", true, history.actionMenu.owner == other and history.run == record)
        history.actionMenu.items[1]:Click()
        Lab.Check("state", "the right-click action asks before deleting", record, history.deleteRun)
        if pose == "history-delete" then
            history.delete:Click()
            Lab.Check("state", "confirm removes only the targeted synthetic record", true,
                not A.Runs.ByID(record.id) and A.Runs.ByID(run.id) == run)
            history.actions:Click()
            history.actionMenu.items[1]:Click()
        else
            history.cancelDelete:Click()
        end
    end
    if pose == "dense-finder" then
        for i, name in ipairs({ "Mistglen Ford", "Oakstar Thorne", "Helmfell Ash", "Nettleward Pine", "Greymark Vell", "Tidepetal Aster", "Northwind Rune" }) do
            local lead = Member(name, i % 2 == 0 and "Druid" or "Warrior", "TANK")
            lead.isLeader, lead.level = true, 53 + i
            local id = i + 4
            results[id] = { members = { lead, Member("Roadward Vale", "Mage", "DAMAGER") }, acts = { i % 2 == 0 and 102 or 101 }, open = { 0, 1, 2 } }
            ids[#ids + 1] = id
        end
        Search(); GF.Select(3)
        Lab.Check("state", "ten listings in crowd fixture", 10, #GF.rows)
        Lab.Check("construct", "overflow listings can be scrolled", true, GF.Window.frame.slider:IsShown())
        local page = W.pages.groupFinder.host
        local initial = GF.Window.RowCount()
        Lab.Check("layout", "suggested dungeons leave more results visible by default", false, page.suggestionShelf:IsShown())
        page.suggestionsButton:Click()
        Lab.Check("layout", "players can open the illustrated suggestion shelf", true,
            page.suggestionShelf:IsVisible() and GF.Window.RowCount() < initial)
        page.suggestionsButton:Click()
        Lab.Check("layout", "closing suggestions restores the result viewport", initial, GF.Window.RowCount())
    end
    if pose == "finder" then
        local before = searches
        local expected = W.ActivitiesFor(A.Content.Instance(230))
        W.FindGroups(A.Content.Instance(230))
        Lab.Check("state", "Journal search uses listing scope", true, GF.HasContext() and expected[101] and GF.filters.activities[101] and not GF.filters.activities[102])
        Lab.Check("state", "Journal shortcut does not search", before, searches)
        GF.Window.frame.back:Click()
        Lab.Check("state", "saved browse restores both dungeons", true, not GF.HasContext() and GF.filters.activities[101] and GF.filters.activities[102])
        GF.Select(1)
        Lab.Check("construct", "listing offers its Journal", true, GF.Window.frame.detail.journal:IsShown())
        Lab.Check("construct", "listing offers preparation", true, GF.Window.frame.detail.prep:IsShown())
        local browser = GF.Window.frame
        Lab.Check("layout", "the listing visibly separates leader from activity", true,
            browser.list.leader:IsVisible() and browser.list.leader:GetLeft() > browser.list.heading:GetLeft())
        Lab.Check("layout", "the selected listing places a larger landscape above its leader", true,
            browser.detail.hero:IsVisible() and browser.detail.hero:GetHeight() >= 100
                and browser.detail.meta:GetTop() <= browser.detail.hero:GetBottom())
        Lab.Check("construct", "the selected listing keeps its supported whisper action", "Whisper leader", browser.detail.whisper.text:GetText())
        Lab.Check("construct", "party context shows the original public note and newcomer flag", true,
            browser.detail.note:IsVisible() and browser.detail.note:GetText() == results[1].note
                and browser.detail.matches:GetText():find("New-player friendly", 1, true) ~= nil)
        Lab.Check("layout", "listing note fits between the final party slot and the newcomer and wishlist line", true,
            browser.detail.note:GetTop() <= browser.detail.slots[5]:GetBottom()
                and browser.detail.note:GetBottom() >= browser.detail.matches:GetTop())
        GF.ChangeFilter("search", "throne room")
        Lab.Check("state", "search can find a party by its advertised goal", true, #GF.rows == 1 and GF.rows[1].id == 1)
        GF.ChangeFilter("search", "")
        GF.Window.frame.detail.journal:Click()
        Lab.Check("state", "open selected listing in Journal", "journal", W.page)
        A.Open("groupFinder"); GF.Select(1)
    end
    if pose == "recruit" or pose == "recruit-inbox" then
        GF.Window.frame.tabs.players:Click()
        GF.SetActivities({ [101] = true, [102] = true })
        GF.SetOption("liveInterval", 1); GF.SetOption("recruitAlerts", true); GF.SetOption("recruitPrioritize", true)
        Search()
        local before = searches
        local candidate = Member("Mirella Oakbloom", "Druid", "HEALER")
        candidate.isLeader, candidate.level, candidate.specName = true, 57, "Restoration"
        results[4] = { members = { candidate }, acts = { 101, 102 }, open = { 1, 0, 3 } }
        local another = Member("Sage Fernstep", "Priest", "HEALER")
        another.isLeader, another.level = true, 56
        results[5] = { members = { another }, acts = { 101 }, open = { 1, 0, 3 } }
        ids[#ids + 1], ids[#ids + 2] = 4, 5
        Event("LFG_LIST_SEARCH_RESULT_UPDATED", 4)
        Event("LFG_LIST_SEARCH_RESULT_UPDATED", 5)
        Lab.Check("construct", "native batch update starts the live indicator", "Updating…", GF.Window.frame.live:GetText())
        Lab.Settle(1.1)
        local review = GF.Window.frame.recruitNotice
        Lab.Check("construct", "new matches are pinned beside the mode controls", true,
            review:IsVisible() and review.text:GetText() == "Review 2 new recruits"
                and review:GetBottom() >= GF.Window.frame.filterFace:GetTop())
        review:Click()
        local option = GF.Window.controls["recruit-result-5"]
        Lab.Check("construct", "the inbox lets the player choose either live match", true, option and option:IsVisible())
        if pose == "recruit-inbox" then return end
        option:Click()
        Lab.Check("state", "only the chosen match is acknowledged", true, GF.selected.id == 5 and GF.RecruitUnread() == 1)
        review:Click()
        Lab.Check("construct", "reviewing both clears the unread notice", false, review:IsShown())
        Lab.Check("state", "live listing updates did not send another search", before, searches)
        Lab.Check("state", "recruitment finds the solo listing", "Mirella Oakbloom", GF.selected and GF.selected.leader)
        Lab.Check("state", "recruitment displays the matching role", "Matches Healer", GF.selected and GF.selected.recruitMatch)
        Lab.Check("construct", "recruitment offers the native invite button", true, GF.Window.frame.detail.invite:IsShown())
        Lab.Check("construct", "recruitment shows current party capacity", true, GF.Window.frame.detail.partyInfo:IsShown())
        Lab.Check("construct", "recruitment inspector shows public specialization", "Level 57 Druid · Restoration", GF.Window.frame.detail.meta:GetText())
    end
    if pose == "finder-preview" then
        local original = GF.snapshot
        local p = GF.Window.ShowPreview()
        p.role[2]:Click()
        p.refresh:Click()
        Lab.Check("construct", "preview refresh indicator", "Updating…", p.indicator:GetText())
        Lab.Check("construct", "native-style role samples distinguish openings", true, #p.composition.entries == 5 and p.composition.entries[2].open)
        Lab.Check("construct", "the preview displays painted role badges at the larger size", true,
            p.composition.slots[1].icon.finderArt == "painted" and p.composition.slots[1].icon:GetWidth() >= 34)
        local tip = GF.Window.MemberTooltip(p.sample, { record = true, rating = p.sample.rating, runs = p.sample.runs })
        Lab.Check("construct", "sample tooltip shows reliable specialization and a private rating", true,
            tip and tip:find("Specialization · Holy", 1, true) ~= nil and tip:find("2/5", 1, true) ~= nil)
        Lab.Check("state", "preview is isolated from production listings", true, GF.snapshot == original)
        Lab.Settle(1)
        Lab.Check("construct", "an updated preview displays the recruitment review control", true,
            p.notice:IsVisible() and p.notice.text:GetText() == "Review 1 new recruit")
    end
    if pose == "reputation" then
        A.Open("reputation", { faction = 59 })
        local found = A.Content.Item(17051)
        Lab.Check("state", "Forever beta reputation reward carries provenance", "foreverbeta", found and found.sources[1].provenance)
        Lab.Check("state", "curated standing is read on the current character", 6, A.Recommend.Standing(59))
        Lab.Check("state", "unavailable standing remains unknown", nil, A.Recommend.Standing(749))
    end
    if pose == "progression" then
        local host = W.pages.progression.host
        local tabs = {}
        for _, part in ipairs({ host:GetChildren() }) do
            if part.text and part.text.GetText then tabs[part.text:GetText()] = part end
        end
        local function KeysVisible()
            for _, section in ipairs({ host:GetChildren() }) do
                for _, card in ipairs({ section:GetChildren() }) do
                    if card.title and card.title:GetText() == "Keys and attunements" then return card:IsVisible() end
                end
            end
            return false
        end
        Lab.Check("construct", "near-term progression keeps attunements out of the initial view", false, KeysVisible())
        assert(tabs["Long-term milestones"]):Click()
        Lab.Check("construct", "long-term milestone tab shows attunements", true, KeysVisible())
        assert(tabs["Next steps"]):Click()
    end
    if pose == "loot" then A.Open("loot", { instance = 409, reset = true }) end
    if pose == "journal-loot" then A.Open("journal", { instance = 230, tab = "loot" }) end
    if pose == "ready-complete" or pose == "ready-unknown" then
        local pending = pose == "ready-unknown"
        local count = C_Item.GetItemCount
        C_Item.GetItemCount = function(id, ...)
            if id == 13446 and pending then return nil end
            if id == 13446 or id == 13444 then return 24 end
            return count(id, ...)
        end
        A.Open("readiness")
        local _, profile = A.Readiness.Current()
        local e = A.Readiness.Evaluate(profile)
        Lab.Check("state", "all readable checks passed", 100, e.percent)
        Lab.Check("construct", "Readiness gauge shows 100% only when every required check is readable", not pending,
            HasVisibleText(W.pages.readiness.host, "100%"))
        Lab.Check("construct", "Readiness labels pending checks", pending, HasVisibleText(W.pages.readiness.host, "Checks pending"))
        Lab.Check("construct", "broker displays either pending status or the complete score",
            pending and "Checks pending" or "100% ready", ReadinessBroker().text)
        A.Open("overview")
        Lab.Check("construct", "Overview gauge shows 100% only when every required check is readable", not pending,
            HasVisibleText(W.pages.overview.host, "100%"))
        Lab.Check("construct", "Overview labels pending checks", pending, HasVisibleText(W.pages.overview.host, "Checks pending"))
        if pending then
            local instance = A.Content.Instance(389)
            local prep = A.Readiness.Evaluate(A.Readiness.Suggest(instance))
            A.Open("journal", { instance = instance.id, tab = "prep" })
            Lab.Check("fixture", "Journal suggestion includes an unreadable required check", true, (prep.unknownRequired or 0) > 0)
            Lab.Check("construct", "Journal shows status in place of the score", (A.UI.ReadinessState(prep)), A.Journal.prepPercent:GetText())
        end
        A.Open("readiness")
    end
    if pose == "bosses" then A.Open("journal", { instance = 230, tab = "bosses", boss = "230:12" }) end
    if pose == "journal-quests" then
        A.Open("journal", { instance = 230, tab = "quests", quest = "Attunement to the Core" })
        Lab.Check("state", "the quest entered from another page stays selected", "Attunement to the Core", A.Journal.questName)
        Lab.Check("construct", "quest objective is visible before disclosure", true, A.Journal.questGoal:IsVisible())
        if not A.Journal.questDetailsOpen then A.Journal.questPrereq:Click() end
        Lab.Check("construct", "quest source is visible after opening details", true, A.Journal.questSource:IsVisible())
    end
    if pose == "journal-prep" then
        A.Open("journal", { instance = 230, tab = "prep" })
        Lab.Check("construct", "preparation tab has context", true, A.Journal.prepKeysText:GetText():find("Shadowforge Key", 1, true) ~= nil)
        Lab.Check("construct", "suggested supply row is visible", true, A.Journal.prepSupplyRows[1]:IsVisible())
        A.Journal.prepCard.action:Click()
        Lab.Check("state", "preparation leads directly to Readiness", "readiness", W.page)
        A.Open("journal", { instance = 2959, tab = "prep" })
        Lab.Check("state", "verified access displays the Alliance starting point", true,
            A.Journal.prepText:GetText():find("Emissary Jacques", 1, true) ~= nil)
        Lab.Check("state", "unverified full-clear criteria are presented", true,
            A.Journal.prepText:GetText():find("Full completion criteria", 1, true) ~= nil)
        A.Open("journal", { instance = 230, tab = "prep" })
    end
    if pose == "journal-history" then
        A.Open("journal", { instance = 230, tab = "history" })
        Lab.Check("construct", "instance history contains recorded runs", true, #A.Journal.history.data > 0)
        A.Journal.history.rows[1]:Click()
        Lab.Check("state", "a recorded run opens Run History", "history", W.page)
        A.Open("journal", { instance = 230, tab = "history" })
    end
    if pose == "map" then
        A.Open("journal", { instance = 33, tab = "map" })
        A.Journal.floor = 7; A.Journal.Paint()
        local seventh = R.MapExploreData.dungeons[33].floors[7][2]
        Lab.Check("construct", "the map picker covers the seventh floor", seventh, A.Journal.map.select.text:GetText())
        A.Open("journal", { instance = 389, tab = "map" })
    end
    if pose == "lootboss" then
        -- A boss filter set from the Journal is visible and removable (the old index applied it invisibly).
        A.Open("loot", { instance = 389, boss = "389:1", reset = true })
        Lab.Settle(.2)
        local chips = A.LootIndex.chips.chips
        local labels = {}
        for _, c in ipairs(chips) do if c:IsShown() then labels[#labels + 1] = c.text:GetText() end end
        Lab.Check("construct", "boss filter shown as a chip", true, table.concat(labels, "|"):find("Boss: Oggleflint", 1, true) ~= nil)
        chips[2]:Click(); Lab.Settle(.2)
        Lab.Check("state", "removing the chip clears the boss filter", nil, A.LootIndex.f.boss)
        A.Open("loot", { item = 14151, reset = true })
        local index = A.LootIndex
        Lab.Check("state", "exact item route keeps the selected ID", 14151, index.list.data[1] and index.list.data[1].item)
        local row = index.list.rows[1]
        row.star:Click(); Lab.Settle(.2)
        Lab.Check("state", "the loot row shares the account wishlist", true, A.Loot.IsWished(14151))
        row:Click()
        Lab.Check("state", "loot source opens its exact encounter", "389:3", A.Journal.boss and A.Journal.boss.key)
        A.Open("loot", { instance = 389, reset = true })
    end
    Lab.Settle(.4)
    local frame = W.Frame()
    if pose:find("^small") then frame:SetScale(.72) end
    Lab.Check("construct", "window shown for capture", true, frame:IsShown())
    Lab.Check("construct", "window inside the screen", true, frame:GetLeft() * frame:GetEffectiveScale() >= -1 and frame:GetRight() * frame:GetEffectiveScale() <= UIParent:GetRight() * UIParent:GetEffectiveScale() + 1)
end)

Lab.Step("turn it off: standalone Group Finder, nothing listening", function()
    if pose ~= "disabled" then return end
    R:SetEnabled("adventureCenter", false)
    Lab.Settle(.2)
    Lab.Check("state", "no listeners", 0, A.ListenerCount())
    Lab.Check("construct", "window hidden", false, W.IsShown())
    GF.Open()
    Lab.Settle(.3)
    Lab.Check("construct", "Group Finder standalone", false, GF.Window.IsEmbedded())
    Lab.Check("construct", "standalone window shown", true, GF.Window.IsShown())
end)
Lab.Settle(.3)
Lab.Finish()
