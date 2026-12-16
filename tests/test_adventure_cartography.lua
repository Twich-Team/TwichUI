local build = "71427"
GetBuildInfo = function() return "1.60.1", build end
TwichUI = { PATH = "Interface\\AddOns\\!!!TwichUI\\", Adventure = {
    Reference = {}, Ids = { Plain = function(value) return value end },
} }
local A = TwichUI.Adventure
dofile(ROOT .. "adventure/data/Cartography.lua")
dofile(ROOT .. "adventure/data/CartographyLandmarks.lua")
dofile(ROOT .. "adventure/Cartography.lua")

local floor = { 43, "Wailing Caverns", {}, 1841, 1177 }
assert(A.Cartography.Art(43, floor).art == "wailing-caverns")
assert(not A.Cartography.Art(389, floor), "A chart must not cross instance boundaries")
assert(not A.Cartography.Art(43, { 43, "", {}, 1841, 1100 }), "A chart must not stretch onto a different coordinate space")
floor[8] = { 0, 0, 1000, 1000 }
assert(not A.Cartography.Art(43, floor), "A crop needs its own surveyed chart")
floor[8] = nil

local artFile, coords, shown
local texture = {
    SetTexture = function(_, value) artFile = value end,
    SetTexCoord = function(_, ...) coords = { ... } end,
    SetShown = function(_, value) shown = value end,
}
A.Cartography.Paint(texture, 43, floor)
assert(shown and artFile == [[Interface\AddOns\!!!TwichUI\media\adventure\cartography\wailing-caverns.tga]])
assert(coords[1] == 0 and coords[2] == 1841 / 2048 and coords[3] == 0 and coords[4] == 1177 / 2048)
build = "71346"
assert(not A.Cartography.Paint(texture, 43, floor) and not shown, "Atlas art is pinned to the geometry build")
assert(not A.Cartography.AdoptFloor(43, 43))
build = "71427"

local pot = { [16] = true, [32] = true, [64] = true, [128] = true, [256] = true,
    [512] = true, [1024] = true, [2048] = true }
local files = {}
for instance, charts in pairs(A.Reference.cartography) do
    for id, art in pairs(charts) do
        local adopted = assert(A.Cartography.AdoptFloor(instance, id))
        assert(adopted.atlasOnly and A.Cartography.Art(instance, adopted) == art)
        assert(not files[art.art] and art.textureWidth >= (art.pixelsWide or art.width)
            and art.textureHeight >= (art.pixelsHigh or art.height))
        local l, t, r, b = unpack(assert(art.footprint))
        assert(l >= 0 and t >= 0 and r <= art.width and b <= art.height and l < r and t < b, art.art)
        for _, view in ipairs({ { 450, 340 }, { 900, 320 }, { 360, 620 } }) do
            local w, h = unpack(view)
            local scale, _, _, ox, oy, zoom = A.Cartography.Viewport(w, h, art.width, art.height, 1, 0, 0, art)
            local left = w / 2 + (l - art.width / 2) * scale + ox
            local right = w / 2 + (r - art.width / 2) * scale + ox
            local top = h / 2 + (t - art.height / 2) * scale - oy
            local bottom = h / 2 + (b - art.height / 2) * scale - oy
            assert(zoom == 1 and left > -.001 and right <= w + .001 and top > -.001 and bottom <= h + .001,
                "fit preserves the whole documented footprint of " .. art.art)
            local full, _, _, centerX, centerY = A.Cartography.Viewport(w, h, art.width, art.height, 0, 0, 0, art)
            assert(math.abs(full - math.min(w / art.width, h / art.height)) < .001
                and math.abs(centerX) < .001 and math.abs(centerY) < .001, "zoom out fits the complete parchment")
        end
        files[art.art] = true
        local path = ROOT .. "media/adventure/cartography/" .. art.art .. ".tga"
        local stream = assert(io.open(path, "rb"))
        local header = stream:read(18)
        local bytes = stream:seek("end")
        stream:close()
        local wl, wh, hl, hh = header:byte(13, 16)
        assert(wl + 256 * wh == art.textureWidth and hl + 256 * hh == art.textureHeight, path)
        assert(pot[art.textureWidth] and pot[art.textureHeight], "both dimensions must be powers of two: " .. path)
        assert(header:sub(1, 12) == string.char(0, 0, 2) .. string.rep("\0", 9)
            and header:byte(17) == 24 and header:byte(18) == 0, "use native-proven opaque RGB24 TGA: " .. path)
        assert(bytes == 18 + art.textureWidth * art.textureHeight * 3
            or bytes == 44 + art.textureWidth * art.textureHeight * 3, "verify full uncompressed pixel payload: " .. path)
        A.Cartography.Paint(texture, instance, adopted)
        assert(shown and artFile == TwichUI.PATH .. [[media\adventure\cartography\]] .. art.art .. ".tga", path)
        assert(coords[1] == 0 and coords[2] == (art.pixelsWide or art.width) / art.textureWidth
            and coords[3] == 0 and coords[4] == (art.pixelsHigh or art.height) / art.textureHeight, path)
        for _, landmark in ipairs(art.landmarks or A.Reference.cartographyLandmarks[id] or {}) do
            assert(landmark.pin[1] >= 0 and landmark.pin[1] <= 1 and landmark.pin[2] >= 0
                and landmark.pin[2] <= 1 and type(landmark.name) == "string")
        end
    end
end

local s1, _, _, x1, y1, _, _, previousFit = A.Cartography.Viewport(600, 400, 1000, 800, 3, 20, -10)
local s2, _, _, x2, y2 = A.Cartography.Viewport(800, 520, 1000, 800, 3, 20, -10, nil, previousFit)
assert(math.abs(x1 / s1 - x2 / s2) < .001 and math.abs(y1 / s1 - y2 / s2) < .001,
    "resizing retains the same focal chart point")

local raid = A.Reference.cartographyLandmarks
local expected = { [3338] = 1029811, [3349] = 1029814 }
local door = false
for id in pairs(A.Reference.cartography[2981]) do
    for _, landmark in ipairs(raid[id] or {}) do
        if expected[landmark.encounter] then
            assert(expected[landmark.encounter] == id and landmark.kind == "boss")
            expected[landmark.encounter] = nil
        elseif landmark.name == "Old Gloomlurker door" then
            assert(id == 1029811 and landmark.kind == "landmark" and not landmark.encounter)
            door = true
        end
    end
end
assert(not next(expected) and door, "fight areas and the adjoining door keep separate map identities")
print("adventure cartography: OK")
