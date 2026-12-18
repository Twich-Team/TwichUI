-- Owner-started native screenshot checks for the shared atlas texture renderer.
local R = TwichUI
local TL, A = R.TestLab, R.Adventure
if not A or not A.Cartography then return end
local Live, Atlas = TL.Live, A.Cartography
local Review = {}
TL.Cartography = Review

local board, active, openedJournal, openedPopout
local COLUMNS, ROWS, CELL_W, CELL_H = 4, 3, 160, 114
local CELLS = COLUMNS * ROWS
local DIAGNOSTIC_ART = [[Interface\AddOns\TwichUI_TestLab\]]

local function BuildBoard()
    board = CreateFrame("Frame", nil, UIParent)
    board:SetSize(COLUMNS * CELL_W, ROWS * CELL_H)
    board:SetPoint("CENTER")
    board:SetFrameStrata("FULLSCREEN_DIALOG")
    board:EnableMouse(true)
    local background = board:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(.035, .045, .055, 1)
    local corners = {
        { "TOPLEFT", 1, 0, 1 }, { "TOPRIGHT", 0, 1, 0 },
        { "BOTTOMLEFT", 0, 96 / 255, 1 }, { "BOTTOMRIGHT", 1, 1, 0 },
    }
    for _, corner in ipairs(corners) do
        local dot = board:CreateTexture(nil, "OVERLAY")
        dot:SetSize(12, 12)
        dot:SetPoint("CENTER", board, corner[1])
        dot:SetColorTexture(corner[2], corner[3], corner[4], 1)
    end
    board.cells = {}
    for i = 1, CELLS do
        local cell = CreateFrame("Frame", nil, board)
        cell:SetSize(CELL_W, CELL_H)
        cell:SetPoint("TOPLEFT", ((i - 1) % COLUMNS) * CELL_W, -math.floor((i - 1) / COLUMNS) * CELL_H)
        cell.art = cell:CreateTexture(nil, "ARTWORK")
        cell.label = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        cell.label:SetPoint("TOP", cell, "TOP", 0, -100)
        board.cells[i] = cell
    end
    board:Hide()
end

local function Charts()
    local list = {}
    for instance, sheets in pairs(A.Reference.cartography) do
        for id, art in pairs(sheets) do
            local floor = Atlas.AdoptFloor(instance, id)
            if floor then list[#list + 1] = { instance = instance, floor = floor, art = art, label = art.title } end
        end
    end
    table.sort(list, function(a, b)
        if a.instance ~= b.instance then return a.instance < b.instance end
        return a.floor[1] < b.floor[1]
    end)
    return list
end

local function Paint(first, rows)
    for index, cell in ipairs(board.cells) do
        local entry = rows[first + index - 1]
        cell:SetShown(entry ~= nil)
        if entry then
            local art = entry.art
            local scale = math.min(144 / art.width, 90 / art.height)
            cell.art:ClearAllPoints()
            cell.art:SetPoint("CENTER", cell, "TOP", 0, -53)
            cell.art:SetSize(art.width * scale, art.height * scale)
            cell.label:SetText(entry.label)
            if entry.path then
                cell.art:SetTexture(entry.path)
                cell.art:SetTexCoord(0, (art.pixelsWide or art.width) / art.textureWidth,
                    0, (art.pixelsHigh or art.height) / art.textureHeight)
                cell.art:Show()
            else
                Atlas.Paint(cell.art, entry.instance, entry.floor)
            end
        end
    end
    board:Show()
end

local function EvidenceMatrix(charts)
    local shaper, wailing
    for _, entry in ipairs(charts) do
        if entry.art.art == "shapers-terrace" then shaper = entry end
        if entry.art.art == "wailing-caverns" then wailing = entry end
    end
    return {
        { art = { width = 1024, height = 512, textureWidth = 1024, textureHeight = 512 },
            path = R.PATH .. [[media\adventure\tank-assist-chart.tga]], label = "Known backdrop" },
        { art = shaper.art, path = DIAGNOSTIC_ART .. [[media\cartography\baseline-shaper.tga]], label = "Shaper RLE · single" },
        { art = shaper.art, path = DIAGNOSTIC_ART .. [[media\\cartography\\baseline-shaper.tga]], label = "Shaper RLE · doubled" },
        { art = shaper.art, instance = shaper.instance, floor = shaper.floor, label = "Shaper raw · single" },
        { art = wailing.art, path = DIAGNOSTIC_ART .. [[media\cartography\baseline-wailing.tga]], label = "Wailing RLE · single" },
        { art = wailing.art, path = DIAGNOSTIC_ART .. [[media\\cartography\\baseline-wailing.tga]], label = "Wailing RLE · doubled" },
        { art = wailing.art, instance = wailing.instance, floor = wailing.floor, label = "Wailing raw · single" },
        { art = shaper.art, path = R.PATH .. [[media\\adventure\\cartography\\shapers-terrace.tga]], label = "Shaper raw · doubled" },
    }
end

TL.Category{ id = "atlas", label = "Atlas art visibility live", optin = true }
TL.Case{ id = "atlas.live.visibility", cat = "atlas", class = "readonly", budget = 28, run = function(t)
    if not active then t:Skip("Start through /tuilab atlas.") end
    local charts = Charts()
    if not t:Check(#charts == 34, "the audited build supplies all 34 atlas entries") then return end
    local function Safe() return active and not InCombatLockdown() and not A.Runs.inside end
    local function BoardVisible() return Safe() and board:IsVisible() end
    for page = 1, 3 do
        Paint((page - 1) * CELLS + 1, charts)
        Live.Capture(t, page, "atlas-grid-" .. page, 0, BoardVisible)
        if not BoardVisible() then return end
    end
    Paint(1, EvidenceMatrix(charts))
    Live.Capture(t, 4, "atlas-texture-controls", 0, BoardVisible)
    board:Hide()
    if not Safe() then return end
    local inst = A.Content.Instance(3001)
    A.Open("journal", { instance = 3001, tab = "map", mapFloor = 1030011 })
    openedJournal = true
    t:Yield()
    local function JournalVisible()
        return Safe() and A.Window.IsShown() and A.Journal.map.atlasArt and A.Journal.map.atlasArt.art == "shapers-terrace"
    end
    if not t:Check(JournalVisible(), "the reported Shaper chart is selected in Journal") then return end
    Live.Capture(t, 5, "shaper-journal", 0, JournalVisible)
    A.Window.Hide()
    openedJournal = false
    if not Safe() then return end
    local pop = A.Routing.ShowPopout(inst, 1030011)
    openedPopout = pop ~= nil
    local function TankVisible()
        return Safe() and pop and pop:IsVisible() and pop.atlasArt and pop.atlasArt.art == "shapers-terrace"
    end
    if not t:Check(TankVisible(), "the reported Shaper chart is selected in Dungeon Routes") then return end
    Live.Capture(t, 6, "shaper-tank-assist", 0, TankVisible)
    t:Fact("atlas.visual-verdict", "pending native screenshot pixel comparison")
    Live.Diagnostics(t)
end }

function Review.Active() return active == true end

function Review.Start()
    if TL.Runner.Active() or A.Window.IsShown() or A.Routing.Popout() or A.Runs.inside or not Live.Begin("ATLAS") then
        R.Print("Start /tuilab atlas outside a dungeon and combat with both map windows closed.")
        return false
    end
    active = true
    if not board then BuildBoard() end
    board:SetScale(math.min(1, (UIParent:GetWidth() - 24) / board:GetWidth(), (UIParent:GetHeight() - 64) / board:GetHeight()))
    if TL.Window.Frame() then TL.Window.Frame():Hide() end
    local function Done(summary)
        board:Hide()
        if openedJournal then A.Window.Hide() end
        if openedPopout then A.Routing.ClosePopout() end
        active, openedJournal, openedPopout = nil, nil, nil
        Live.End()
        if summary then TL.Window.OnDone(summary); R.Print("Atlas captures finished. The native images are ready for pixel verification.") end
    end
    local ok = TL.Runner.Start(TL.Select({ atlas = true }), { cats = { "atlas" }, onDone = Done })
    if not ok then Done() end
    return ok
end
