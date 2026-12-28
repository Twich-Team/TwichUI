-- Simulator only. Prepend tools/simlab/scenarios/lib.lua. Run in a clean
-- no-saved-vars client. Mouse positions and inventory samples are simulated.
A_Admin.SetManualClock(GetTime())
Lab.Solo()
local R, width, height = TwichUI, GetPhysicalScreenSize()
local D = R.Databars
assert(C_AddOns.LoadAddOn("TwichUI_Settings"))
local ui = R.SettingsCenter
GetProfessions = function() return 1, 2 end
GetProfessionInfo = function(slot)
    if slot == 1 then return "Tailoring", 136249, 251, 300, nil, nil, 197 end
    return "Enchanting", 136244, 260, 300, nil, nil, 333
end
HasNewMail = function() return false end
local coins = 663349
GetMoney = function() return coins end
C_VoiceChat.CanAccessSettings = function() return false end
local barLayout = D.CombatLens()
local bar = barLayout.bars[1]
bar.instances[7].width = nil -- allow Gold to grow with the sample
bar.fullWidth = true
bar.instances[4].width = 374
local fakeAura = CreateFrame("Frame", nil, UIParent)
fakeAura:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0, -5)
fakeAura:SetSize(UIParent:GetWidth() * .22, 49)
EllesmereUIPlayerAuraBars_Buffs = fakeAura
assert(D.SetLayout(barLayout), "set test Classic layout")
TwichUIDB.ui.databarPositions = { [bar.id] = { x = 0, top = 0, dock = "top" } }
R:SetEnabled("databars", true)
assert(ui.Open("databarDesigner"), "open Designer")
Lab.Settle(.35)
local function Button(root,label)
    if root:GetObjectType()=="Button" and root:IsVisible() and root.text and root.text.GetText and root.text:GetText()==label then return root end
    for _,child in ipairs({root:GetChildren()}) do
        local b=Button(child,label)
        if b then return b end
    end
end
local function Find(root,label)
    return assert(Button(root,label),label)
end
local before = TwichUIDB.ui.databars
local menu = Find(ui.Frame(),"Classic groups")
menu:OpenMenu()
menu:ReviewChoose(1)
assert(TwichUIDB.ui.databars == before, "conversion only edits a draft")
Lab.Settle(.4)
local stage, library = ui.Workspace().review.databarStage()
stage:Fit()

local oldCursor, oldButton = GetCursorPosition, IsMouseButtonDown
local function Drag(id, x)
    local button = assert(stage:Hit(id), id)
    local host = stage.frame
    local scale = host:GetEffectiveScale()
    local px, py = button:GetCenter()
    GetCursorPosition = function() return px * scale, py * scale end
    IsMouseButtonDown = function() return true end
    assert(button:IsVisible(), "missing drag origin " .. id)
    button:GetScript("OnDragStart")(button)
    px, py = host:GetLeft() + x, host:GetTop() - stage.top - stage.contentHeight * stage.scale / 2
    Lab.Settle(.04)
    assert(R.MagicInventoryPage.Drag.Active(), "active drag " .. id)
    button:GetScript("OnDragStop")(button)
    GetCursorPosition, IsMouseButtonDown = oldCursor, oldButton
    Lab.Settle(.1)
end
Drag("instrument-8",stage.width-2)
stage:SetZoom(.55, 0, stage.height / 2)
-- Zoom about the left side and drop into the viewport gutter.
Drag("instrument-2",2)
stage:Fit()
assert(TwichUIDB.ui.databars == before, "drag only edits draft")
local function Add(label)
    library:Search(label)
    Lab.Settle(.15)
    local function Tile(parent)
        for _,region in ipairs({parent:GetRegions()}) do
            if region.GetText and region:GetText()==label and parent:GetObjectType()=="Button" and parent:GetScript("OnDragStart") then return parent end
        end
        for _,child in ipairs({parent:GetChildren()}) do
            local tile = Tile(child)
            if tile then return tile end
        end
    end
    assert(Tile(library.frame),label):Click()
    Lab.Settle(.25)
end
Add("Profession")
local skills = Find(ui.Frame(), "Choose a learned profession")
skills:OpenMenu()
skills:ReviewChoose(2)
Lab.Settle(.2)
Add("Mail")
Add("Micro menu")
Find(ui.Frame(), "Edit Quick Access"):Click()
Lab.Settle(.1)
local spellbook = Find(ui.Frame(), "Spellbook")
local character = Find(ui.Frame(), "Character")
local rowX, rowY = spellbook:GetCenter()
local rowScale = character:GetEffectiveScale()
GetCursorPosition = function() return rowX * rowScale, rowY * rowScale end
IsMouseButtonDown = function() return true end
spellbook:GetScript("OnDragStart")(spellbook)
rowX, rowY = character:GetCenter()
rowY = rowY + 6
Lab.Settle(.1)
spellbook:GetScript("OnDragStop")(spellbook)
GetCursorPosition, IsMouseButtonDown = oldCursor, oldButton
Lab.Settle(.1)
assert(spellbook:GetTop() > character:GetTop(), "Quick Access row did not move")
Find(ui.Frame(), "Preview menu"):Click()
Lab.Settle(.1)
Find(ui.Frame(),"Apply draft"):Click()
local saved = D.GetLayout().bars[1]
assert(saved.id == bar.id and #saved.instances == #bar.instances + 3 and saved.placement == "anchored")
assert(saved.centerAnchor == 50 and saved.centerOffset == 0, "converted centerpiece anchor and offset")
Lab.Settle(.25)
local function CheckMenu(layout)
    for _, node in ipairs(layout.instances) do
        if node.provider == "micro_menu" then
            local entries = D.MicroEntries(node)
            assert(entries[1].id == "spellbook" and entries[2].id == "equipment", "menu order lost")
            A_Print("MENU", entries[1].id, entries[2].id)
            return
        end
    end
    error("missing Micro Menu")
end
CheckMenu(saved)
local resolved = D.ResolveHUDPlacement(saved,1)
assert(resolved.safeRight > resolved.width * .20 and resolved.left == 0, "real right-side avoidance")
local function Check(rows,label)
    for _, point in ipairs(rows) do
        if point.key == "centerpiece" then
            assert(math.abs(point.requested-width/2)<.05 and math.abs(point.resolved-width/2)<.05,label.." expected midpoint")
            assert(point.actual and math.abs(point.actual-width/2)<=1.01,label.." rendered midpoint "..tostring(point.actual))
            A_Print(label.." CENTER "..point.actual.." / "..width)
            return
        end
    end
    error("missing "..label.." centerpiece")
end
Check(assert(D.HUDView(saved.id)):AnchorMeasurements(),"HUD")
Check(ui.Workspace().DatabarPlacementMeasurements(),"DESIGNER")
assert(ui.Workspace().DatabarConversion()==saved.id)
local function Verify(label)
    local hud = D.HUDView(saved.id)
    local checked = 0
    for _,point in ipairs(hud:AnchorMeasurements()) do
        if point.key == "instrument-8" or point.key == "instrument-2" or point.key == "centerpiece" then
            checked = checked + 1
            local expected = point.key == "instrument-8" and width or point.key == "instrument-2" and 0 or width/2
            A_Print("PIN", label, point.key, expected, point.actual, point.resolved)
            assert(math.abs(point.actual-expected)<=1.01 and math.abs(point.resolved-expected)<.01)
        end
    end
    assert(checked == 3, "missing anchor")
    for _,node in ipairs(D.GetLayout().bars[1].instances) do
        if node.provider=="mail" or node.provider=="profession" or node.provider=="money" then
            local cell=assert(hud:Find(node.id), node.provider)
            A_Print("READING", node.provider,cell.value,cell.fullValue,cell.hasArt,cell.rect.w)
            assert(cell.value~="—" and cell.value~="")
            if node.provider=="profession" then assert(node.professionID==197 and cell.fullValue:find("251")) end
            if node.provider=="mail" then assert(cell.fullValue=="No new mail" and cell.hasArt) end
        end
    end
end
Verify("draft")
local initialWidth = D.HUDView(saved.id):Find("instrument-8").rect.w
coins=123456789
A_Admin.FireEvent("PLAYER_MONEY")
Lab.Settle(.4)
Verify("wider")
assert(D.HUDView(saved.id):Find("instrument-8").rect.w > initialWidth, "Gold must expand inward")
assert(D.SetLayout(R.Persist.DeepCopy(TwichUIDB.ui.databars)))
Lab.Settle(.3)
Verify("roundtrip")
CheckMenu(D.GetLayout().bars[1])
A_Print("INTERACTIONS PASSED",width,height,UIParent:GetEffectiveScale())
