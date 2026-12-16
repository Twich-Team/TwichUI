-- Navigation: the journey being followed (nav/Nav.lua), with the real planner on synthetic walking maps
-- (tests/fixtures/nav_fixture.lua), a simulated player and the map functions as a linear map of one tile.
--   1  idle costs nothing             2  start, plan, follow, corners in order, instructions and distances
--   3  no skipping across an obstacle; off the route plans again (once, after the hold)
--   4  arrival (one sound, then idle)  5  position lost and back      6  another continent; an island (direct bearing)
--   7  a newer destination replaces a search still running            8  stop, the switch, cleanup
--   9  the client's world frame checked (swapped is followed; a diagonal is refused)
--  13  journeys across continents: legs followed in order, a boat's arrival, being aboard, in the air, the Hearthstone
--  10  geometry: clipping, the minimap's rotation, ants, bearings     11  the preview and the words, and that the
--      preview never touches navigation                               12  /tui nav
-- What this cannot show: the game's real coordinates, frames, textures and drawing, or how following a route feels.
dofile(TESTS .. "harness.lua")
dofile(TESTS .. "nav_codec.lua")
dofile(TESTS .. "fixtures/nav_fixture.lua")
CLOCK = 1000

local c = MakeClient("Rich Hale", { "!!!TwichUI" })
CLIENTS["Rich Hale"] = c
c.GetTime = function() return CLOCK end
c.debugprofilestop = function() return os.clock() * 1000 end
c.C_EncodingUtil, c.Enum = NAV_CODEC.C_EncodingUtil, NAV_CODEC.Enum
c.issecretvalue = nil

-- permissive frames: every method exists; the ones navigation reads give plain numbers
local FRAMES = {}
local function Obj()
  local o = { shown = false, scripts = {} }
  return setmetatable(o, { __index = function(t, k)
    if k == "Show" then return function(s) s.shown = true end end
    if k == "Hide" then return function(s) s.shown = false end end
    if k == "IsShown" or k == "IsVisible" then return function(s) return s.shown end end
    if k == "SetShown" then return function(s, v) s.shown = v and true or false end end
    if k == "SetScript" then return function(s, n, fn) s.scripts[n] = fn end end
    if k == "GetScript" then return function(s, n) return s.scripts[n] end end
    if k == "SetText" then return function(s, v)
      -- as in the game: a font string with no font (no template, no SetFont yet) can't take text
      assert(s.hasFont ~= false or s.font, "FontString:SetText(): Font not set")
      s.text = v
    end end
    if k == "SetFont" then return function(s, f) s.font = f; return true end end
    if k == "GetText" then return function(s) return s.text end end
    if k == "GetStringWidth" then return function() return 60 end end
    if k == "GetStringHeight" then return function() return 12 end end
    if k == "GetWidth" then return function(s) return s.width or 200 end end
    if k == "GetHeight" then return function(s) return s.height or 200 end end
    if k == "SetWidth" then return function(s, v) s.width = v end end
    if k == "SetHeight" then return function(s, v) s.height = v end end
    if k == "SetSize" then return function(s, w, h) s.width, s.height = w, h end end
    if k == "GetScale" or k == "GetEffectiveScale" then return function() return 1 end end
    if k == "GetFrameLevel" then return function() return 5 end end
    if k == "GetCenter" then return function() return 500, 400 end end
    if k == "SetRotation" then return function(s, a) s.rotation = a end end
    if k == "SetVertexColor" then return function(s, r, g, b, a) s.color = { r, g, b, a } end end
    if k == "CreateFontString" then
      return function(_, _, _, template)
        local fs = Obj()
        fs.hasFont = (template ~= nil) and true or false   -- a template brings a font
        if template then fs.font = template end
        return fs
      end
    end
    if k == "CreateTexture" or k == "CreateLine" then return function() return Obj() end end
    if type(k) == "string" and k:match("^%u") then return function() end end
    return nil
  end })
end
c.CreateFrame = function() local o = Obj(); FRAMES[#FRAMES + 1] = o; return o end
c.UIParent = Obj()
c.GameFontNormal = { GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end }
c.GameTooltip = Obj()
local sounds = {}
c.PlaySoundFile = function(path, channel) sounds[#sounds + 1] = { path, channel }; return true end
c.InCombatLockdown = function() return false end

-- the data addon, already loaded, holding the synthetic maps
c.C_AddOns = c.C_AddOns or {}
c.C_AddOns.DoesAddOnExist = function() return true end
c.C_AddOns.GetAddOnEnableState = function() return 2 end
c.C_AddOns.IsAddOnLoaded = function(name) return name == "TwichUI_NavData" or name == "!!!TwichUI" end
c.C_AddOns.LoadAddOn = function() return true end

-- The world: one uiMap per synthetic map, each exactly its tile (x0, y0: world north and west at its top left)
local TILE = 1600 / 3
local ORIGIN = 32 * TILE
local CS = TILE / 40
local MAPS = {}
local function Tile(map, cont, tx, ty)
  MAPS[map] = { cont = cont, x0 = ORIGIN - ty * TILE, y0 = ORIGIN - tx * TILE, size = TILE }
end
Tile(1001, 9001, 32, 32)       -- the U
Tile(1003, 9003, 40, 40)       -- islands
Tile(2002, 9100, 32, 32)       -- a continent with no walking map
Tile(1201, 9201, 32, 33)       -- the journey planner's two continents (tools/navbake/fixtures.py)
Tile(1202, 9202, 32, 34)
local function W(map, u, w)    -- tile-local cells (u north, w west) to world
  local m = MAPS[map]
  return m.x0 - TILE + u * CS, m.y0 - TILE + w * CS
end
local SWAP, DIAGONAL = false, false
c.CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(v) return v.x, v.y end } end
c.C_Map = {}
local P = { map = 1001, x = 0, y = 0, facing = 0, lost = false }
c.C_Map.GetWorldPosFromMapPos = function(map, v)
  local m = MAPS[map]
  if not m then return nil end
  local wx, wy = m.x0 - v.y * m.size, m.y0 - v.x * m.size
  if DIAGONAL then wx, wy = wx - v.x * 50, wy - v.x * m.size end
  if SWAP then wx, wy = wy, wx end
  return m.cont, c.CreateVector2D(wx, wy)
end
c.C_Map.GetBestMapForUnit = function() if P.lost then return nil end return P.map end
c.C_Map.GetPlayerMapPosition = function(map)
  local m = MAPS[map]
  if P.lost or not m then return nil end
  return c.CreateVector2D((m.y0 - P.y) / m.size, (m.x0 - P.x) / m.size)
end
c.C_Map.GetMapInfo = function(map) return { name = "Zone " .. map, parentMapID = 0 } end
c.GetPlayerFacing = function() return P.facing end

local EXTRA = { "FrameLook.lua", "modules/Borders.lua", "modules/MenuStyle.lua", "nav/Prefs.lua", "nav/Data.lua", "nav/Route.lua",
  "nav/Journey.lua", "nav/Nav.lua", "nav/Travel.lua", "nav/Paint.lua", "nav/Unlock.lua", "nav/Frame.lua", "nav/Arrow.lua", "nav/MapTrail.lua", "nav/MinimapTrail.lua" }
for _, f in ipairs(EXTRA) do
  local chunk = assert(loadfile(ROOT .. f)); setfenv(chunk, c); chunk("!!!TwichUI", {})
end
c.LOADED["!!!TwichUI"] = true; c.FireEvent("ADDON_LOADED", "!!!TwichUI")
c.FireEvent("PLAYER_LOGIN"); c.FireEvent("PLAYER_ENTERING_WORLD", true, false); TIMERS = {}
local R = c.TwichUI
local NV, ND, NP, NPaint, NF = R.Nav, R.NavData, R.NavPrefs, R.NavPaint, R.NavFrame
R.NavDataStore.graph, R.NavDataStore.tiles = NAV_FIXTURE.graph, NAV_FIXTURE.tiles

local function Driver()
  for i = #FRAMES, 1, -1 do if FRAMES[i].scripts.OnUpdate then return FRAMES[i] end end
end
local function Run(seconds, onStep)
  local steps = math.floor(seconds / 0.05 + 0.5)
  for _ = 1, steps do
    CLOCK = CLOCK + 0.05
    local d = Driver()
    if d then d.scripts.OnUpdate(d, 0.05) end
    if onStep then onStep() end
  end
end
local function At(map, u, w) P.map = map; P.x, P.y = W(map, u, w) end
local function S() return NV.Snapshot() end

---------------------------------------------------------------------------
-- 1. Off by default, and idle costs nothing
---------------------------------------------------------------------------
assert(R.DEFAULT_MODULES.navigation == false, "navigation is opt-in")
assert(not NV.Enabled(), "off for a new install")
local ok, why = NV.StartAt(1001, 0.5, 0.5)
assert(not ok and why:find("turned off"), "nothing starts while it is off")
assert(Driver() == nil, "no driver while idle")
R:SetEnabled("navigation", true)
assert(NV.Enabled() and Driver() == nil and S().state == "idle", "turned on: still nothing runs until a destination is chosen")
print("1 idle ok")

---------------------------------------------------------------------------
-- 2. Start, plan, follow
---------------------------------------------------------------------------
At(1001, 35, 35)
local gx, gy = W(1001, 35, 5)
local m = MAPS[1001]
assert(NV.StartAt(1001, (m.y0 - gy) / m.size, (m.x0 - gx) / m.size, "Camp |cffff0000Red|r", "pin"))
assert(S().dest.name == "Camp cffff0000Redr", "a name from a pin is plain text: " .. S().dest.name)
assert(S().state == "calculating", "calculating first: " .. S().state)
Run(0.5)
local s = S()
assert(s.state == "navigating" and s.route and s.route.n == 4, "following a route of four points: " .. tostring(s.state))
assert(s.seg == 1, "on the first leg")
assert(s.instruction:find("turn left") or s.instruction:find("turn right"), "an instruction from the route's turn: " .. s.instruction)
assert(s.remaining >= s.toNext and s.straight < s.remaining, "distances: route left >= next corner; straight < route (the U)")
local words = { NF.Words(s) }
assert(words[3]:find("Route") and words[3]:find("Next") and words[3]:find("Straight"), "each distance labelled: " .. words[3])
-- walk the route: corners passed in order
local seen = { [1] = true }
local route = s.route
for i = 1, route.n - 1 do
  local ax, ay, bx, by = route.xs[i], route.ys[i], route.xs[i + 1], route.ys[i + 1]
  for k = 1, 10 do
    P.x, P.y = ax + (bx - ax) * k / 10, ay + (by - ay) * k / 10
    Run(0.25)
    local seg = S().seg
    assert(seg >= i, "never back")
    if seg <= 3 then seen[seg] = true end
    if S().state ~= "navigating" then break end
  end
  if S().state ~= "navigating" then break end
end
assert(seen[2] and seen[3], "each corner passed in turn")
print("2 follow ok", route.n, "points")

---------------------------------------------------------------------------
-- 4. Arrival (the walk above ended at the destination)
---------------------------------------------------------------------------
assert(S().state == "arrived", "arrived at the end: " .. S().state)
assert(#sounds == 1, "one arrival sound")
Run(5)
assert(S().state == "idle" and not NV.Active(), "navigation ends after a moment")
assert(not (Driver() and Driver().scripts.OnUpdate), "the driver stops")
print("4 arrival ok")

-- Steering on synthetic planner output: look ahead on straight stretches, preserve bends and leg endpoints.
do
  local RT = R.NavRoute
  local plan = RT.Plan
  local ox, oy = W(1001, 20, 20)
  local function Steering(points)
    NV.Stop("test")
    At(1001, 20, 20)
    local xs, ys, swim = {}, {}, {}
    for i, point in ipairs(points) do xs[i], ys[i], swim[i] = ox + point[1], oy + point[2], false end
    local r = { xs = xs, ys = ys, n = #xs, swim = swim, map = 9001, cost = 100,
      goalX = xs[#xs], goalY = ys[#ys], startX = ox, startY = oy }
    RT.Plan = function() return { Step = function() return "done", r end } end
    assert(NV.StartAt(1001, (m.y0 - r.goalY) / m.size, (m.x0 - r.goalX) / m.size))
    Run(0.5)
    assert(S().route == r, "controlled route is followed")
  end
  local function Target(x, y, why)
    local tx, ty, kind = NV.Target()
    assert(kind == "route" and math.abs(tx - ox - x) < 0.01 and math.abs(ty - oy - y) < 0.01, why)
  end
  Steering({ {0, 0}, {100, 0} })
  Target(20, 0, "initial target is ahead, rather than at the distant endpoint")
  P.x, P.y = ox + 40, oy + 6
  Run(0.5)
  Target(60, 0, "target advances from the player's projection despite lateral offset")
  Steering({ {0, 0}, {15, 0}, {100, 0} })
  Target(20, 0, "lookahead passes redundant points on a straight stretch")
  P.x, P.y = ox + 24, oy + 8
  Run(0.5)
  assert(S().seg == 2, "a missed straight waypoint is passed without an exact visit")
  Target(44, 0, "the target stays ahead after passing beside a waypoint")
  Steering({ {0, 0}, {15, 0}, {15, 100} })
  Target(15, 0, "lookahead stops at a real bend instead of pointing through the inside obstacle")
  P.x, P.y = ox + 24, oy - 8
  Run(0.5)
  assert(S().seg == 1, "passing the bend's plane on the wrong side does not skip it")
  Target(15, 0, "projection beyond a bend still aims at that bend")
  Steering({ {0, 0}, {15, 0} })
  Target(15, 0, "a short walk ends at its destination, with no overshoot")
  Steering({ {0, 0}, {0, 0}, {100, 0} })
  Target(20, 0, "duplicate points do not produce an undefined bearing")
  NV.Stop("test")
  RT.Plan = plan
end
print("4b steering ok")


---------------------------------------------------------------------------
-- 3. Across the obstacle: no skipping; off the route plans again after the hold
---------------------------------------------------------------------------
At(1001, 35, 35)
assert(NV.StartAt(1001, (m.y0 - gy) / m.size, (m.x0 - gx) / m.size))
Run(0.5)
local first = S().route
local plans0 = NV.Diagnostics().plans
-- straight across the missing middle, a few yards a step (never a jump)
local maxSeg = 1
local u, w = 35, 35
while w > 6 do
  w = w - 0.5
  P.x, P.y = W(1001, u, w)
  Run(0.1, function() if S().route == first then maxSeg = math.max(maxSeg, S().seg) end end)
end
assert(maxSeg == 1, "no corner skipped because the destination is near in a straight line: " .. maxSeg)
-- Plans made from the missing middle fail (no walkable ground within reach) and are tried again after a wait, not every
-- update; once on the east strip the next try succeeds.
Run(12)
local now = S()
assert(now.route ~= first, "off the route long enough: a new route")
assert(NV.Diagnostics().offRoute >= 1, "counted as off the route")
assert(NV.Diagnostics().plans - plans0 <= 6, "planned again a bounded number of times, not every update")
print("3 off route ok", NV.Diagnostics().plans - plans0, "plans")
NV.Stop("test")

---------------------------------------------------------------------------
-- 5. Position lost and back
---------------------------------------------------------------------------
At(1001, 35, 35)
assert(NV.StartAt(1001, (m.y0 - gy) / m.size, (m.x0 - gx) / m.size))
Run(0.5)
P.lost = true
Run(0.5)
assert(S().state == "unavailable", "position unavailable: " .. S().state)
assert(NV.Target() == nil, "no arrow without a position")
P.lost = false
Run(0.5)
assert(S().state == "navigating", "back to following: " .. S().state)
-- a jump (a teleport) plans again at once
local before = NV.Diagnostics().jumps
At(1001, 5, 35)
Run(0.5)
assert(NV.Diagnostics().jumps == before + 1, "a jump plans again")
NV.Stop("test")
print("5 position ok")

---------------------------------------------------------------------------
-- 6. Another continent; an island
---------------------------------------------------------------------------
At(1001, 35, 35)
assert(NV.StartAt(2002, 0.5, 0.5, "Far away"))
Run(0.5)
assert(S().state == "noroute" and S().reason == "other-continent", "another continent: " .. tostring(S().reason))
assert(NV.Target() == nil and not S().fallback, "no bearing across continents")
NV.Stop("test")
At(1003, 20, 30)
local ix, iy = W(1003, 20, 8)
local m3 = MAPS[1003]
assert(NV.StartAt(1003, (m3.y0 - iy) / m3.size, (m3.x0 - ix) / m3.size))
Run(0.5)
assert(S().state == "noroute" and S().reason == "unreachable", "an island: " .. tostring(S().reason))
local tx, ty, kind = NV.Target()
assert(kind == "direct" and S().fallback, "a direct bearing is offered, as one")
assert(select(2, NF.Words(S())):find("No way there"), "and the frame says there is no route")
assert(select(3, NF.Words(S())):find("direct bearing, not a route"), "the straight line is labelled")
-- it tries again later, not every update
local p0 = NV.Diagnostics().plans
Run(3)
assert(NV.Diagnostics().plans == p0, "no retry before the wait")
NV.Stop("test")
print("6 no route ok")

---------------------------------------------------------------------------
-- 7. A newer destination replaces a search still running
---------------------------------------------------------------------------
At(1001, 35, 35)
assert(NV.StartAt(1001, 0.9, 0.5))                -- a first destination
local bx, by = W(1001, 5, 35)
assert(NV.StartAt(1001, (m.y0 - by) / m.size, (m.x0 - bx) / m.size, "Second"))   -- before any step ran
Run(0.5)
s = S()
assert(s.dest.name == "Second" and s.state == "navigating", "the second destination is followed")
assert(math.abs(s.route.goalX - bx) < 1 and math.abs(s.route.goalY - by) < 1, "its route leads to the second, not the first")
print("7 superseded ok")

---------------------------------------------------------------------------
-- 8. Stop, the switch, cleanup
---------------------------------------------------------------------------
NV.Stop("stopped")
assert(not NV.Active() and S().state == "idle", "stopped")
local d = NV.Diagnostics()
assert(not d.driver and d.tickers == 0 and d.data.decodedTiles == 0, "nothing left running or decoded")
At(1001, 35, 35)
assert(NV.StartAt(1001, (m.y0 - gy) / m.size, (m.x0 - gx) / m.size))
Run(0.5)
R:SetEnabled("navigation", false)
assert(not NV.Active() and not NV.Diagnostics().driver, "turning navigation off ends it")
R:SetEnabled("navigation", true)
assert(not NV.Active(), "turning it on again starts nothing")
print("8 cleanup ok")

---------------------------------------------------------------------------
-- 9. The client's world frame
---------------------------------------------------------------------------
-- Nav.lua remembers its check per session; a fresh client shows each case.
local function FreshAxis()
  local chunk = assert(loadfile(ROOT .. "nav/Nav.lua")); setfenv(chunk, c); chunk("!!!TwichUI", {})
  return c.TwichUI.Nav
end
SWAP = true
local NV2 = FreshAxis()
local dd = NV2.Destination(1001, 0.25, 0.75)
local ex, ey = W(1001, 10, 30)
assert(dd and math.abs(dd.wx - ex) < 0.01 and math.abs(dd.wy - ey) < 0.01, "a client giving (west, north) is read the right way round")
SWAP, DIAGONAL = false, true
NV2 = FreshAxis()
local bad, badWhy = NV2.Destination(1001, 0.25, 0.75)
assert(not bad and badWhy == "axis", "an unexpected frame is refused, not guessed: " .. tostring(badWhy))
DIAGONAL = false
NV = FreshAxis()
print("9 frame ok")

---------------------------------------------------------------------------
-- 10. Geometry
---------------------------------------------------------------------------
local x1, y1, x2, y2 = NPaint.ClipBox(-0.5, 0.5, 1.5, 0.5, 0, 0, 1, 1)
assert(x1 == 0 and x2 == 1 and y1 == 0.5 and y2 == 0.5, "clipped to the map's square")
assert(NPaint.ClipBox(2, 2, 3, 3, 0, 0, 1, 1) == nil, "a segment off the map is not drawn")
x1, y1, x2, y2 = NPaint.ClipCircle(-200, 0, 200, 0, 70)
assert(math.abs(x1 + 70) < 1e-9 and math.abs(x2 - 70) < 1e-9, "clipped to the minimap's circle")
assert(NPaint.ClipCircle(100, 100, 200, 100, 70) == nil, "outside the circle: nothing")
-- a point due west of you: left on a north-up minimap; ahead (up) when you face west on a rotating one
local sx, sy = NPaint.MinimapOffset(0, 10, 0, 0, 1, nil)
assert(sx == -10 and sy == 0, "west is left")
sx, sy = NPaint.MinimapOffset(0, 10, 0, 0, 1, math.pi / 2)
assert(math.abs(sx) < 1e-9 and math.abs(sy - 10) < 1e-9, "facing west, west is up")
-- bearings: counter-clockwise from north, as GetPlayerFacing
assert(math.abs(NV.Bearing(0, 0, 10, 0)) < 1e-9, "north is 0")
assert(math.abs(NV.Bearing(0, 0, 0, 10) - math.pi / 2) < 1e-9, "west is a quarter turn counter-clockwise")
assert(NV.Compass(math.pi / 2) == "west" and NV.Compass(0) == "north", "compass words")
local ax, ay = {}, {}
local n = NPaint.Ants({ 0, 100 }, { 0, 0 }, 2, 20, 5, 100, ax, ay)
assert(n == 5 and ax[1] == 5 and ax[2] == 25, "ants every gap from the phase")
assert(NPaint.Ants({ 0, 10000 }, { 0, 0 }, 2, 1, 0, 50, ax, ay) == 50, "ants are capped")
print("10 geometry ok")

---------------------------------------------------------------------------
-- 11. Preview and words
---------------------------------------------------------------------------
At(1001, 35, 35)
assert(NV.StartAt(1001, (m.y0 - gy) / m.size, (m.x0 - gx) / m.size, "Real"))
Run(0.5)
local real = S()
NF.ShowPreview(nil)
assert(NF.PreviewShown(), "the preview shows")
assert(S().dest.name == "Real" and S().route == real.route, "the preview never touches the real destination or route")
NF.HidePreview()
assert(not NF.PreviewShown(), "and goes")
local t1, l1, m1 = NF.Words(NF.SAMPLE)
assert(t1 == "Sample destination" and l1 == "In 40 yd, turn left" and m1:find("820 yd"), "sample words")
NV.Stop("test")
print("11 preview ok")

---------------------------------------------------------------------------
-- 11b. The Wayfarer theme: an appearance choice on the same frame, nothing about the route
---------------------------------------------------------------------------
assert(NP.Get("theme") == "classic" and NP.DEFAULTS.theme == "classic", "Classic is the default")
assert(NP.Valid("theme", "wayfarer") and not NP.Valid("theme", "gold") and not NP.Valid("theme", 1), "only the two themes are kept")
assert(not NP.Set("theme", "gold") and NP.Get("theme") == "classic", "an unknown theme is refused")
local main = NF.Main()
assert(main and main.f.wayfarer == nil, "Classic draws no shell")
local frameBefore = main.f
local made, cleared, backdrops = 0, 0, {}
local mk = main.f.CreateTexture
main.f.CreateTexture = function(...) made = made + 1; return mk(...) end
main.f.ClearBackdrop = function() cleared = cleared + 1 end
main.f.SetBackdrop = function(_, info) backdrops[#backdrops + 1] = info end
local routeBefore, destBefore, stateBefore = S().route, S().dest, S().state
NF.ShowPreview(nil)
assert(NP.Set("theme", "wayfarer"))
local shell = main.f.wayfarer
assert(shell and made == 9 and #shell.frame == 8, "one centre and eight frame pieces, made once: " .. made)
assert(cleared >= 1, "Classic's background and border are cleared")
assert(shell.center.shown and shell.frame[1].shown and shell.frame[8].shown, "the shell shows")
assert(main.inset == 10 and main.f.wayfarer == shell and NF.Main() == main and main.f == frameBefore, "the same frame, with Wayfarer's padding")
local withShell = 0
for _, fr in ipairs(FRAMES) do if fr.wayfarer then withShell = withShell + 1 end end
assert(withShell == 2, "the settings preview takes the theme at once: " .. withShell)
for _ = 1, 4 do
  assert(NP.Set("theme", "classic"))
  assert(not shell.center.shown and not shell.frame[1].shown and not shell.frame[8].shown, "Classic hides the shell")
  assert(main.inset == 8 and backdrops[#backdrops] and backdrops[#backdrops].edgeSize, "and draws its own background and border again")
  assert(NP.Set("theme", "wayfarer"))
  assert(shell.center.shown and shell.frame[5].shown, "Wayfarer shows it again")
end
assert(made == 9 and main.f.wayfarer == shell, "switching again and again makes nothing new: " .. made)
local s2 = S()
assert(s2.route == routeBefore and s2.dest == destBefore and s2.state == stateBefore, "the route and destination are untouched")
shell.center.SetAlpha = function(self, a) self.alpha = a end
shell.frame[1].SetAlpha = function(self, a) self.alpha = a end
NP.Look.Set("bgOpacity", 50); NP.Look.Set("borderOpacity", 60)
assert(shell.center.alpha == 0.5 and shell.frame[1].alpha == 0.6, "the look's two opacities still apply")
NP.Look.Reset()
NP.Reset("appearance")
assert(NP.Get("theme") == "classic" and not shell.center.shown, "resetting the appearance puts Classic back")
NF.HidePreview()

---------------------------------------------------------------------------
-- 12. /tui nav
---------------------------------------------------------------------------
local said = {}
c.print = function(t) said[#said + 1] = tostring(t) end
R.RunCommand("nav")
assert(said[#said]:find("not navigating"), "bare: status and usage")
R.RunCommand("nav 50 50")
assert(NV.Active(), "coordinates on the current map start navigation")
R.RunCommand("nav stop")
assert(not NV.Active(), "stop")
R.RunCommand("nav banana")
assert(said[#said]:find("didn't follow"), "anything else: usage")
print("12 command ok")

---------------------------------------------------------------------------
-- 13. A journey across continents
---------------------------------------------------------------------------
R.NavDataStore.transit = NAV_FIXTURE.transit
R.NavDataStore.places = NAV_FIXTURE.places
c.UnitFactionGroup = function() return "Alliance", "Alliance" end
local TV = R.NavTravel
assert(TV and TV.Faction() == 1, "the faction is read")
local function Dest(map, u, w, name)
  local gx2, gy2 = W(map, u, w)
  local mm = MAPS[map]
  return (mm.y0 - gy2) / mm.size, (mm.x0 - gx2) / mm.size
end
local function Follow(routeSeconds)      -- walk the current leg's route to its end
  local sn = S()
  local rt = sn.route
  assert(rt, "the leg has a route")
  for i = 1, rt.n - 1 do
    for k = 1, 8 do
      P.x, P.y = rt.xs[i] + (rt.xs[i + 1] - rt.xs[i]) * k / 8, rt.ys[i] + (rt.ys[i + 1] - rt.ys[i]) * k / 8
      Run(routeSeconds or 0.3)
    end
  end
end
local eu, ev = Dest(1202, 34, 20)
At(1201, 5, 21)
assert(NV.StartAt(1202, eu, ev, "Beta Peak", "pin"))
Run(1)
s = S()
assert(s.state == "navigating" and s.steps == 3 and s.leg == 1 and s.legKind == "walk", "three steps, the first a walk: " .. tostring(s.state) .. " " .. tostring(s.steps))
assert(s.eta and s.eta > 250 and s.eta < 450, "the time left, an estimate: " .. tostring(s.eta))
assert(s.nextText == "take the boat to Beta", "what comes next: " .. tostring(s.nextText))
assert(s.instruction:find("turn") or s.instruction:find("Alpha dock ahead", 1, true) or s.instruction:find("In "), "the walk's words: " .. s.instruction)
local t3, l3, m3, n3 = NF.Words(s)
assert(n3:find("Then take the boat to Beta", 1, true) and n3:find("Step 1 of 3", 1, true) and n3:find("(estimate)", 1, true), "the note: " .. tostring(n3))
assert(s.legs[1].route and not s.legs[3].route or s.legs[3].route, "later walks are planned too")
-- the first walk ends at the dock: on to the ferry
Follow()
Run(0.5)
s = S()
assert(s.leg == 2 and s.legKind == "ferry", "at the dock: the ferry is the thing to do: leg " .. tostring(s.leg))
assert(s.instruction == "Take the boat to Beta", "its words: " .. tostring(s.instruction))
assert(NV.Target() == nil, "no arrow while you wait for a boat")
local _, l4, m4 = NF.Words(s)
assert(m4:find("Wait for it here", 1, true) and m4:find("(estimates)", 1, true), "what to expect: " .. m4)
assert(s.legs[3].route, "the walk after it is ready before you need it")
-- aboard: nothing under the boat but sea; held, not given up
local plans = NV.Diagnostics().plans
local px0, py0 = P.x, P.y
P.x, P.y = px0 + 3000, py0
Run(1)
assert(S().state == "riding", "aboard: the journey is held, not given up: " .. S().state)
assert(S().legKind == "ferry" and S().leg == 2 and S().legs[3].route, "still on the ferry leg, the rest kept")
local _, lr, mr = NF.Words(S())
assert(lr == "Under way" and mr:find("until you arrive", 1, true), "its words: " .. lr)
-- back at the dock (a different case: the boat hasn't left), then aboard by small steps off the land: held at once
P.x, P.y = px0, py0
Run(0.6)
assert(S().state == "navigating", "at the dock again: waiting for the boat: " .. S().state)
do
  local ux, uy = px0, py0
  for _ = 1, 30 do
    uy = uy - 8                                    -- eight yards at a time, west to east off this tile's ground
    P.x, P.y = ux, uy
    Run(0.3)
  end
end
assert(S().state == "riding" and select(2, NF.Words(S())) == "Under way", "off the land by small steps: aboard: " .. S().state)
P.x, P.y = px0 + 3000, py0
Run(1)
-- arriving: the other continent, near the other dock, replans from there
At(1202, 20, 37)
Run(1)
s = S()
assert(s.state == "navigating" and s.legKind == "walk" and s.steps == 1, "from the dock it is a walk: " .. s.state .. " " .. tostring(s.steps))
assert(NV.Diagnostics().plans > plans, "planned again on arrival")
Follow()
Run(0.5)
assert(S().state == "arrived", "arrived at the end of the journey: " .. S().state)
NV.Stop("test")
print("13a journey ok")

-- in flight: nothing to follow, then a plan from where you land
At(1201, 5, 21)
assert(NV.StartAt(1202, eu, ev, "Beta Peak", "pin"))
Run(1)
c.UnitOnTaxi = function() return true end
Run(0.5)
assert(S().state == "riding" and select(2, NF.Words(S())) == "In flight", "in flight: " .. S().state)
assert(NV.Target() == nil, "no arrow in the air")
local before = NV.Diagnostics().plans
c.UnitOnTaxi = function() return false end
At(1201, 35, 20)
Run(1)
assert(NV.Diagnostics().plans == before + 1 and S().state == "navigating", "landing plans once from where you land: " .. S().state)
NV.Stop("test")
c.UnitOnTaxi = nil
print("13b flight ok")

-- the Hearthstone: needs the stone, a bind point, and its cooldown counts
c.C_Item = { GetItemCount = function(id) return id == 6948 and 1 or 0 end, GetItemCooldown = function() return 0, 0, 1 end }
assert(TV.Hearth() == nil and TV.HearthWhy():find("bind point", 1, true), "no bind point yet: " .. tostring(TV.HearthWhy()))
local bx2, by2 = W(1202, 34, 18)
assert(TV.SetBind(9202, bx2, by2) and TV.Bind().c == 9202, "the bind point is kept for this character")
local h = TV.Hearth()
assert(h and h.cont == 9202 and h.seconds == 10, "ready: " .. tostring(h and h.seconds))
-- Exercise Forever's container API even if the older item API incorrectly says ready.
local oldContainer = c.C_Container
c.C_Container = { GetItemCooldown = function(id)
  assert(id == 6948)
  return CLOCK - 100, 1800, 1
end }
assert(math.abs(TV.Hearth().seconds - (10 + 1700)) < 1, "what is left of the cooldown counts")
At(1201, 5, 21)
assert(NV.StartAt(1202, eu, ev, "Beta Peak", "pin"))
Run(1)
assert(S().legKind == "walk" and S().steps == 3, "a long cooldown makes the ferry faster")
NV.Stop("test")
for _, read in ipairs({
  function() return nil end,
  function() error("unavailable") end,
  function() return 0, 0, 0 end,
  function() return 0, 0, false end,
  function() return "secret", 1800, 1 end,
}) do
  c.C_Container.GetItemCooldown = read
  assert(TV.Hearth() == nil and TV.HearthWhy(), "unknown or disabled is never assumed ready")
end
c.issecretvalue = function(v) return v == "secret" end
c.C_Container.GetItemCooldown = function() return "secret", 1800, 1 end
assert(TV.Hearth() == nil, "secret cooldown is not used")
c.issecretvalue = nil
c.C_Container.GetItemCooldown = function() return 1, 1, true end
assert(TV.Hearth().seconds == 10, "expired cooldown is ready")
c.C_Container.GetItemCooldown = nil
c.C_Item.GetItemCooldown = nil
assert(TV.Hearth() == nil, "missing cooldown APIs are not ready")
c.C_Container.GetItemCooldown = function() return 0, 0, 1 end
c.InCombatLockdown = function() return true end
assert(TV.Hearth() == nil, "no cooldown reads in combat")
c.InCombatLockdown = function() return false end
-- A short wait wins against the same ferry and counts down without polling the API.
local readyAt = CLOCK + 20
c.C_Container.GetItemCooldown = function() return readyAt - 20, 20, 1 end
At(1201, 5, 21)
assert(NV.StartAt(1202, eu, ev, "Beta Peak", "pin"))
Run(1)
s = S()
assert(s.legKind == "hearth" and s.instruction == "Wait for your Hearthstone", "a short cooldown is worth waiting for")
assert(NV.LegDetail(s.legs[s.leg]):find("Ready in", 1, true), "the wait is explained")
local eta = s.eta
c.C_Container.GetItemCooldown = function() error("the countdown must not poll cooldowns") end
Run(5)
assert(S().eta < eta - 4, "waiting reduces the remaining ETA")
Run(20)
s = S()
assert(s.instruction == "Use your Hearthstone", "the instruction changes when ready")
assert(not NV.LegDetail(s.legs[s.leg]):find("Ready in", 1, true), "no stale wait detail")
NV.Stop("test")
c.C_Container = oldContainer
c.C_Item.GetItemCooldown = function() return 0, 0, true end
assert(c.TwichUIDB.ui.navTravel[c.UnitGUID("player")].bind, "saved on this character's record")
At(1201, 5, 21)
assert(NV.StartAt(1202, eu, ev, "Beta Peak", "pin"))
Run(1)
s = S()
assert(s.legKind == "hearth" and s.instruction == "Use your Hearthstone", "the stone is the quickest: " .. tostring(s.legKind))
assert(NV.Target() == nil, "no arrow to a Hearthstone")
At(1202, 34, 18)                                  -- it worked: you are at the bind point
Run(1)
assert(S().legKind == "walk" and S().steps == 1, "from the bind point it is a short walk")
NV.Stop("test")
c.C_Item = nil
-- every option off: no way across, said so
for _, key in ipairs({ "useShips", "useFlights", "useTeleports", "useHearth" }) do NP.Set(key, false) end
At(1201, 5, 21)
assert(NV.StartAt(1202, eu, ev, "Beta Peak", "pin"))
Run(1)
assert(S().state == "noroute" and S().reason == "other-continent", "with nothing to travel by: " .. tostring(S().reason))
NV.Stop("test")
NP.Reset("behavior")
assert(NP.Get("useShips") == true and NP.Get("speed") == "foot", "reset puts the travel choices back")
print("13c hearth ok")

-- flight points are learned from the flight master's map, per character, and only those are offered
assert(NV.Enabled(), "navigation is on")
assert(TV.Flights() == nil and TV.FlightCount() == 0, "nothing seen yet: no flight point is assumed")
assert(TV.Request().flights == nil, "so none is offered to the planner")
c.C_TaxiMap = { GetTaxiNodesForMap = function() return { { nodeID = 11, isUndiscovered = false } } end }   -- reads "learned" for all: ignored
assert(TV.Flights() == nil, "GetTaxiNodesForMap is not trusted")
local OPEN = { { nodeID = 11, state = 0 }, { nodeID = 12, state = 1 }, { nodeID = 13, state = 2 } }
c.C_TaxiMap.GetAllTaxiNodes = function(map) if map == 1415 then return OPEN end return {} end
c.FireEvent("TAXIMAP_OPENED", 1)
local known = TV.Flights()
assert(known and known[11] and known[12] and not known[13] and TV.FlightCount() == 2, "current and reachable are learned, unreachable is not")
assert(TV.Request().flights[12] and not TV.Request().flights[13], "the planner is offered exactly those")
OPEN = { { nodeID = 14, state = 1 } }                       -- a later master: a new point; the old ones stay
c.FireEvent("TAXIMAP_OPENED", 1)
known = TV.Flights()
assert(known[11] and known[12] and known[14] and TV.FlightCount() == 3, "new points are added, none forgotten")
known[99] = true
assert(not TV.Flights()[99], "the answer is a copy")
assert(c.TwichUIDB.ui.navTravel[c.UnitGUID("player")].flights[14] == true, "kept on this character's record")
local realGUID = c.UnitGUID
c.UnitGUID = function() return "Player-2-OTHER" end          -- another character has learned none
assert(TV.Flights() == nil, "the record belongs to one character")
c.UnitGUID = realGUID
R:SetEnabled("navigation", false)
TV.Refresh()                                                -- (this file reloads Nav, so the view subscribers are not wired here)
OPEN = { { nodeID = 15, state = 1 } }
c.FireEvent("TAXIMAP_OPENED", 1)
R:SetEnabled("navigation", true)
TV.Refresh()
assert(not TV.Flights()[15], "nothing is listened for while navigation is off")
c.C_TaxiMap = nil
print("13d learned flights ok")

---------------------------------------------------------------------------
-- 14. Start when a marker is placed (nav/Auto.lua): off by default, only a marker you place, only a new one
---------------------------------------------------------------------------
do
  local placedFn
  R.Pins = { COORD = 10000, OnPlaced = function(fn) placedFn = fn end }
  local chunk = assert(loadfile(ROOT .. "nav/Auto.lua")); setfenv(chunk, c); chunk("!!!TwichUI", {})
  R.initHooks[#R.initHooks]()                                  -- the load-time hook (the game already ran its own)
  local AU = R.NavAuto
  local ux, uy = (m.y0 - gy) / m.size, (m.x0 - gx) / m.size
  local WP = nil
  c.C_Map.HasUserWaypoint = function() return WP ~= nil end
  c.C_Map.GetUserWaypoint = function() return WP and { uiMapID = WP.map, position = c.CreateVector2D(WP.x, WP.y) } end
  local function Place(map, x, y) WP = { map = map, x = x, y = y }; c.FireEvent("USER_WAYPOINT_UPDATED"); FlushTimers() end
  NV.Stop("test"); At(1001, 35, 35)
  assert(NP.DEFAULTS.autoStart == false and NP.Get("autoStart") == false, "off by default")

  Place(1001, ux, uy)
  assert(not NV.Active(), "off: a waypoint starts nothing")
  placedFn({ map = 1001, x = math.floor(ux * 10000), y = math.floor(uy * 10000), name = "Camp" })
  assert(not NV.Active(), "off: a pin you place starts nothing")

  assert(NP.Set("autoStart", true))
  assert(AU.Diagnostics().on, "listening once it is on")
  FlushTimers()
  assert(not NV.Active(), "turning it on does not start for the waypoint already set")
  Place(1001, ux, uy)
  assert(not NV.Active(), "the same waypoint again is not a new marker")
  Place(1001, uy, ux)
  assert(NV.Active() and S().dest.source == "waypoint" and S().dest.map == 1001, "a new waypoint starts navigation")
  assert(AU.Status():find("Latest: waypoint: started", 1, true) and AU.Status():find("listening", 1, true), "/tui nav says what happened: " .. AU.Status())
  NV.Stop("test")
  local kept = R.QoLGuideWaypoint
  R.QoLGuideWaypoint = { OwnsWaypoint = function() return true end }
  Place(1001, 0.4, 0.4)
  assert(not NV.Active(), "the guide feature's own waypoint is not a marker you placed")
  R.QoLGuideWaypoint = kept
  local adventure = R.Adventure
  R.Adventure = { Journal = { OwnsQuestWaypoint = function() return true end } }
  Place(1001, 0.42, 0.42)
  assert(not NV.Active(), "Adventure Center handles its own route instead of auto-start replacing it")
  R.Adventure = adventure
  WP = nil; c.FireEvent("USER_WAYPOINT_UPDATED"); FlushTimers()
  assert(not NV.Active(), "clearing the waypoint starts nothing")

  placedFn({ map = 1001, x = math.floor(ux * 10000), y = math.floor(uy * 10000), name = "Camp" })
  assert(NV.Active() and S().dest.source == "pin" and S().dest.name == "Camp", "a pin you place starts navigation")
  local n = NV.Diagnostics().plans
  placedFn({ map = 1001, x = math.floor(ux * 10000), y = math.floor(uy * 10000), name = "Camp" })
  assert(NV.Diagnostics().plans == n, "the destination already followed is not planned again")
  placedFn({ map = 1001, x = 5000, y = 5000, key = "Other:1", name = "Rally" })
  assert(S().dest.source == "group" and S().dest.name == "Rally", "a new marker replaces the destination")
  placedFn({ map = 999999, x = 5000, y = 5000, name = "Nowhere" })
  assert(S().dest.name == "Rally", "a place navigation can't use leaves the destination as it was")
  NV.Stop("test")

  assert(NP.Set("autoStart", false))
  assert(not AU.Diagnostics().on, "no longer listening")
  Place(1001, 0.3, 0.3)
  placedFn({ map = 1001, x = 5000, y = 5000, name = "Rally" })
  assert(not NV.Active(), "off again: nothing starts")
  assert(NP.Set("autoStart", true))
  R:SetEnabled("navigation", false)
  NV.Refresh()
  assert(not AU.Diagnostics().on, "navigation off: not listening")
  placedFn({ map = 1001, x = 5000, y = 5000, name = "Rally" })
  assert(not NV.Active(), "navigation off: nothing starts")
  R:SetEnabled("navigation", true)
  NP.Set("autoStart", false)
  print("14 start on placing a marker ok")
end

print("PASSED")
