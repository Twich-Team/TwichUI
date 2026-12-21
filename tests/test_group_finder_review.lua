-- The native review uses the production browser with scratch-only listings.
dofile(TESTS .. "mi_mock.lua")
local c = MIClient("Review", { files = {}, db = { modules = {}, groupFinder = { sentinel = true } } })
local R = c.TwichUI
local function Load(path)
    local chunk = assert(loadfile(ROOT .. path .. ".lua"))
    setfenv(chunk, c); chunk("!!!TwichUI", {})
end
local function Frame(kind, name, parent)
    local f = MIFake(kind, parent)
    f.SetFrameLevel = function(self, value) self.frameLevel = value end
    f.GetFrameLevel = function(self) return self.frameLevel or 1 end
    f.IsObjectType = function(self, kind) return self.kind == kind end
    f.GetTexture = function(self) return self.texture end
    f.CreateTexture = function(self) return Frame("Texture", nil, self) end
    f.CreateFontString = function(self) return Frame("FontString", nil, self) end
    f.CreateAnimationGroup = function() return { CreateAnimation = function() return MIFake("Animation") end, Stop = function() end } end
    f.SetMinMaxValues = function(self, lo, hi) self.minimum, self.maximum = lo, hi end
    f.GetValue = function(self) return self.value or 0 end
    f.SetValue = function(self, value) self.value = value; self:Fire("OnValueChanged", value) end
    f.SetThumbTexture = function(self, texture)
        if type(texture) == "string" then self.thumb = Frame("Texture", nil, self); self.thumb:SetTexture(texture)
        else self.thumb = texture end
        self.ThumbTexture = self.thumb
    end
    f.GetThumbTexture = function(self) return self.thumb end
    if name then c[name] = f end
    return f
end
c.CreateFrame = Frame; c.UIParent = Frame("Frame"); c.UIParent:SetSize(1280, 720)
c.UISpecialFrames = {}; c.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
c.TwichUI.MenuStyle = { Fonts = { Usable = function() return true end } }
Load("chronicle/Style"); Load("Look"); Load("FrameLook"); Load("CraftLook")
for _, file in ipairs({ "Tokens", "Theme", "Components", "Interaction", "Production", "LegacyMigration" }) do Load("design/" .. file) end
Load("groupfinder/Art"); Load("groupfinder/Data"); Load("groupfinder/Model"); Load("groupfinder/Controller")
Load("groupfinder/Window")
local GF, actions = R.GroupFinder, 0
local W = GF.Window
local handlers = {}
for _, action in ipairs({ "Refresh", "Select", "Contact", "SetMode", "SetOption", "ChangeFilter", "SetActivities", "ReturnToNative", "OnWindowHidden" }) do
    handlers[action] = GF[action]
    GF[action] = function() actions = actions + 1; error("review reached the controller: " .. action) end
end
local originalRows, originalMode, originalDB = GF.rows, GF.mode, c.TwichUIDB.groupFinder
local activities, rows = {}, {}
for i = 1, 10 do
    activities[i] = { id = i, name = "Dungeon " .. i, minLevel = 45, maxLevel = 60 }
    rows[i] = { id = i, identity = "sample-" .. i, activityName = activities[i].name, activities = { i }, leader = "Sample " .. i,
        zone = "Burning Steppes", level = 60, capacity = 5, numMembers = 1, filled = { TANK = 1 }, openings = { TANK = 0, HEALER = 1, DAMAGER = 3 },
        roster = { { name = "Sample " .. i, role = "TANK", class = "WARRIOR" } } }
end
activities[10].minLevel, activities[10].maxLevel = 10, 20
local fixture = { activities = activities, rows = rows, level = 60 }
assert(not W.ShowReview(fixture), "fixture requires the developer addon")
R.TestLab = {}
local frame = assert(W.ShowReview(fixture))
assert(frame == c.TwichUIGroupFinder and frame:IsVisible() and not W.IsShown(), "controller treats the reviewed production window as closed")
assert(W.visibleRows == 8 and frame.detail.title:GetText() == "Dungeon 1")
assert(not frame.detail.whisper:IsEnabled())
local previousRight = 0
for _, role in ipairs({ "TANK", "HEALER", "DAMAGER", "auto" }) do
    local button = frame.myRoles[role]
    local x = button.points[1][2]
    assert(x >= previousRight, role .. " stays clear of the previous role button")
    assert(button:GetWidth() >= R.DesignComponents.TextWidth(button.text) + (role == "auto" and 12 or 30),
        role .. " includes space for its full label, role artwork and padding")
    previousRight = x + button:GetWidth()
end
assert(frame.detail.slots[1].sharedRow, "the occupied party row uses the shared row interaction")
assert(frame.detail.slots[1].icon:IsShown(), "occupied party rows retain role artwork")
frame.refresh:Fire("OnClick"); frame.tabs.players:Fire("OnClick"); frame.search:Fire("OnTextChanged", true)
assert(actions == 0 and GF.rows == originalRows and GF.mode == originalMode and c.TwichUIDB.groupFinder == originalDB)
W.HideReview(); assert(not frame:IsShown())
assert(W.ShowReview(fixture, "dropdown") == frame and W.popup:IsVisible())
local dungeon = W.controls["dungeon-1"]
assert(dungeon.sharedRow.variant == "dropdown" and dungeon.sharedRow:ReviewDetails().selected,
    "checked dungeons use canonical dropdown row state")
assert(dungeon.mark.sharedCheck:GetValue() and dungeon.mark.sharedCheck:IsShown(), "checked dungeons show the shared checkbox")
local suggested = W.controls["dungeon-level"]
assert(suggested.mark.sharedCheck:GetMixed() and suggested.sharedRow:ReviewDetails().selected,
    "the partly selected suggested scope uses the mixed checkbox and selected row state")
dungeon:Fire("OnClick")
frame:Hide(); assert(not W.popup:IsShown() and actions == 0, "closing the review cleans the popup without controller lifecycle")
assert(W.ShowReview(fixture, "focused-input") == frame and frame.search:HasFocus())
W.HideReview(); assert(not frame.search:HasFocus() and not W.IsShown())
assert(GF.rows == originalRows and GF.mode == originalMode and c.TwichUIDB.groupFinder == originalDB and actions == 0)
assert(originalDB.sentinel and originalDB.groups == nil and originalDB.options == nil, "fixture did not initialize or change saved filters")
for key, callback in pairs(handlers) do GF[key] = callback end
GF.filters = GF.Model.Defaults()
W.Show(); assert(W.IsShown() and W.visibleRows == 0 and GF.rows == originalRows, "normal browser reopens with its original controller data")
W.Hide(); assert(not W.IsShown())
local host = Frame("Frame", nil, c.UIParent); host:SetSize(1060, 700)
W.Show(host); W.Hide(); assert(W.IsEmbedded() and frame:GetParent() == host)
assert(W.ShowReview(fixture) == frame and not W.IsEmbedded())
W.HideReview(); assert(W.IsEmbedded() and frame:GetParent() == host and not W.IsShown(), "review restores the hidden browser's embedding")
print("test_group_finder_review: OK")
