-- Magic Inventory's settings page (TwichUI_Settings/pages/MagicInventory.lua) with stand-in frames:
--   * the rule list in plain words (items, destination, keep), the template list, an empty state;
--   * a template opens the goal-based private builder; it saves turned off while its recipient isn't chosen, and says why;
--   * the recipient is set for this character only, exactly as typed (in the game's capitalization), then the rule
--     can be turned on; the Never transfer list and a rule's lists come from the bag chooser without moving anything;
--   * deleting asks first; redrawing again and again makes no new controls.
dofile(TESTS .. "mi_mock.lua")
-- Record native ownership changes for the chip draw-order regression. Layering itself is simulator/client evidence.
local OriginalFake = MIFake
MIFake = function(kind, parent)
  local object = OriginalFake(kind, parent)
  object.SetParent = function(self, owner) self.parent = owner end
  object.GetParent = function(self) return self.parent end
  object.CreateMaskTexture = function(self) return MIFake("MaskTexture", self) end
  object.AddMaskTexture = function(self, mask) self.appliedMask = mask end
  object.RemoveMaskTexture = function(self) self.appliedMask = nil end
  return object
end

local failures = 0
local function Check(cond, msg) if not cond then failures = failures + 1; print("FAIL: " .. msg) end end

local c = MIClient("Rich", {
  db = { modules = { magicInventory = true } },
  beforeFiles = function(cl)
    cl.CreateFrame = function(kind, name, parent) local fr = MIFake(kind, parent); if name then cl[name] = fr end return fr end
    cl.UIParent = MIFake("Frame"); cl.UIParent.w, cl.UIParent.h = 1920, 1080
    cl.GameTooltip = MIFake("GameTooltip")
    cl.C_Item.GetItemIconByID = function(id) if cl.ITEMS[id] then return 1000 + id end end
    cl.C_Item.GetItemNameByID = function(id) if cl.ITEMS[id] then return cl.ITEMS[id].name end end
    for _, file in ipairs({ "chronicle/Style.lua", "Look.lua", "FrameLook.lua", "CraftLook.lua", "Icons.lua", "reminders/ArtData.lua", "artwork/Catalog.lua" }) do
      local chunk = assert(loadfile(ROOT .. file)); setfenv(chunk, cl); chunk("!!!TwichUI", {})
    end
  end,
  files = MI_FILES,
})
c.StaticPopupDialogs = {}
c.StaticPopup_Show = function(name, text) c.POPUP = { name = name, text = text }; return {} end
for _, file in ipairs({ "../TwichUI_Settings/Kit.lua", "../TwichUI_Settings/Widgets.lua", "../TwichUI_Settings/Material.lua", "../TwichUI_Settings/Craft.lua", "../TwichUI_Settings/ArtworkPicker.lua", "../TwichUI_Settings/pages/MagicInventory.lua", "../TwichUI_Settings/pages/MagicInventoryDrag.lua", "../TwichUI_Settings/pages/MagicInventoryGuild.lua" }) do
  local chunk = assert(loadfile(ROOT .. file)); setfenv(chunk, c); chunk("TwichUI_Settings", {})
end
TIP = {}
c.GameTooltip.SetText = function(_, t) TIP[#TIP + 1] = t end
c.GameTooltip.AddLine = function(_, t) TIP[#TIP + 1] = t end
local R = c.TwichUI
local MI = R.MagicInventory
local P = R.MagicInventoryPage
local function Flush() for _ = 1, 6 do FlushTimers() end end
local function Texts(frame, out)
  out = out or {}
  if type(frame.text) == "string" and frame.text ~= "" then out[#out + 1] = frame.text end
  for _, ch in ipairs(frame.children or {}) do if ch.shown ~= false then Texts(ch, out) end end
  return out
end
local function Has(frame, pattern)
  for _, t in ipairs(Texts(frame)) do if t:find(pattern) then return true end end
  return false
end
local function Click(key) local b = P.Control(key); Check(b and b.shown, "control " .. key .. " is there"); if b then b.scripts.OnClick(b, "LeftButton") end; Flush() end

c.TwichUIDB.ui = c.TwichUIDB.ui or {}
local f = P.Frame()
f:Hide(); f:Show()
Flush()
Check(Has(f, "^Your rules$") and Has(f, "No rules yet"), "an empty list says how to start")
Check(P.Task() == "rules" and not Has(f, "^Never transfer$"), "rules are the initial focused task")
Check(P.SetTask("destinations"), "destination task is available"); Flush()
Check(Has(f, "^Mail recipients$"), "recipients have their own view")
P.SetTask("protected"); Flush()
Check(Has(f, "^Never transfer$"), "protected items have their own view")
P.SetTask("rules"); Flush()

-- a template opens the editor
Click("newRule")
Check(#P.Control("newRule").choices() == #MI.TEMPLATES, "primary New rule retains every supported template")
P.Control("newRule").onPick("cloth")
R.SettingsWidgets.CloseMenu()
Flush()
Check(P.Editing() ~= nil and Has(f, "^New rule$"), "the editor opens")
local editorFooter = P.Control("eSave"):GetParent()
Check(editorFooter:IsShown() and P.Control("builderDelete"):GetParent() == editorFooter
  and P.Control("builderDuplicate"):GetParent() == editorFooter and P.Control("eCancel"):GetParent() == editorFooter,
  "all rule actions share the editor footer")
Check(not P.Control("builderDelete").enabled and not P.Control("builderDuplicate").enabled,
  "new rule keeps Delete and Duplicate visible but disabled")
Check(Has(f, "^What items%?$") and Has(f, "^Rule review$"), "cohesive builder sections")
local builderHeight = P.Height()
Click("moreItemFilters")
Check(P.Control("filterEditor"):IsShown() and P.Height() == builderHeight, "focused filters do not expand or displace the builder")
local qualityArt = {}
for i = 1, 6 do qualityArt[P.Control("e1q" .. i .. "art").tex.texture] = true end
local qualityArtCount = 0; for _ in pairs(qualityArt) do qualityArtCount = qualityArtCount + 1 end
Check(qualityArtCount == 6, "all six quality choices have distinct artwork")
Check(not P.Control("e1cat1") or not P.Control("e1cat1").shown, "category catalog is a separate focused tab")
Click("filterTabcategories")
Check(P.Control("e1cat1mark").shown, "the template category has an explicit selected indicator")
Check(Has(f, "^Cloth"), "named as the game names it")
local categorySearch = P.Control("filterCategorySearch")
categorySearch:SetText("zzzznoexistingcategory"); categorySearch.scripts.OnTextChanged(categorySearch); Flush()
Check(P.Control("filterNoCategories").shown and P.Editing().cats[1] ~= nil, "empty category search preserves the selection")
categorySearch:SetText(""); categorySearch.scripts.OnTextChanged(categorySearch); Flush()
Click("filterDone")
Check(not P.Control("filterEditor").shown and P.Editing() ~= nil, "Done retains only the private draft")
local equipmentBefore = P.Editing().equip
Click("quickCategory3")
Check(P.Control("filterEditor").shown and P.Editing().equip == equipmentBefore, "equipment artwork opens the existing editor without changing the draft")
Click("filterDone")
Check(#MI.Dests() == 0, "a template makes no destination before Save")
Check(P.Control("recipientBox") and P.Control("recipientBox").shown and Has(f, "^Recipient character$"), "Mail to... shows the recipient field inline")
Click("advancedDestination")
Check(P.Control("reviewLabel2").text == "Recipient:" and P.Control("reviewValue2").text:find("Not chosen yet") and Has(f, "Needs attention"), "the review names the missing recipient")
Check(Has(f, "Needs attention"), "and says it can't be turned on yet")
TIP = {}; P.Control("reviewPanel").scripts.OnEnter(P.Control("reviewPanel"))
Check(table.concat(TIP, " "):find("Whether a player can receive these", 1, true), "review help is honest about recipients")
Click("eSave")
Check(P.Editing() == nil and not editorFooter:IsShown(), "saving returns to the list and hides the footer")
local rule = MI.Rules()[1]
Check(rule and rule.name == "Cloth to bank alt" and rule.enabled == false and rule.keep == 20 and rule.dest == nil and #MI.Dests() == 0, "saved turned off, keeping 20 of each, with no empty destination made")
Check(Has(f, "Cloth to bank alt") and Has(f, "^Cloth") and Has(f, "Keep 20"), "a rule card says what it matches and what it keeps")
Check(Has(f, "Mail") and Has(f, "^Add recipient$") and Has(f, "No recipient on this character"), "the missing recipient and its fix are visible without hover")
local row1 = P.Control("tr1")
Check(P.SelectedRule() == rule.id and P.Control("inspectedRule").shown, "saving selects the saved rule by ID")
Click("tr1")
Check(not P.SelectedRule() and not P.Control("inspectedRule").shown, "the inspector collapses in place")
Click("tr1")
Check(P.SelectedRule() == rule.id and not P.Editing() and not MI.Rule(rule.id).enabled, "inspection does not edit or enable a rule")
Check(P.Control("rule1action"):GetParent() == P.Control("rule1actionbadge"), "chip text is owned by its surface, above the surface artwork")
Check(P.Control("rule1action").text == "Mail", "disabled rule behavior remains readable")
row1.scripts.OnEnter(row1)
local tipText = table.concat(TIP, "\n")
Check(tipText:find("Items: Cloth") and tipText:find("Keep: 20 of each matching item") and tipText:find("type the recipient character"), "the row's tooltip says it plainly, and what it needs")
row1.scripts.OnLeave(row1)

-- Filtering retains absolute priorities and cannot reorder hidden rules.
local savedBeforeFilter = MI.Rules()[1].id
local search = P.Control("findRule")
search:SetText("no matching rules"); search.scripts.OnTextChanged(search); Flush()
Check(not P.Control("inspectedRule").shown, "a filtered selection never exposes details of an absent row")
Click("clearRuleFilters")
Check(P.SelectedRule() == rule.id and P.Control("inspectedRule").shown, "clearing filters restores the same selection")
search:SetText("Cloth"); search.scripts.OnTextChanged(search); Flush()
Check(P.Control("tr1").index == 1, "filtered priority stays absolute")
P.StartRuleDrag(P.Control("tr1")); Check(not P.Drag.Active(), "filtered drag is rejected")
search:SetText(""); search.scripts.OnTextChanged(search); Flush()
Check(MI.Rules()[1].id == savedBeforeFilter, "search never changes order")

-- turning it on is refused, with the reason
local box = P.Control("rule1on")
box.scripts.OnClick(box, "LeftButton"); Flush()
Check(not MI.Rules()[1].enabled and Has(f, "Type the recipient character's name"), "refused with the reason")

-- the recipient, for this character only, typed from the rule itself
Click("rule1fix")
Check(P.Editing() and P.Editing().id == rule.id and P.Control("recipientBox").shown, "Add recipient opens the rule at its recipient field")
local rbox = P.Control("recipientBox"); rbox:SetText("bankalt"); rbox.scripts.OnTextChanged(rbox); Flush()
Check(P.Control("reviewValue2").text == "Bankalt" and Has(f, "Mail matching items %(Cloth%) to Bankalt%. Keep 20 of each"), "the review says it plainly, with the exact recipient")
Click("eSave")
rule = MI.Rules()[1]
local where = MI.Resolve(rule.dest)
Check(where and where.recipient == "Bankalt" and not where.shared, "the recipient is set here, in the game's capitalization")
Check(Has(f, "Mails to Bankalt from this character"), "and the page says exactly who")
Check(rule.enabled == false, "saving a recipient doesn't turn the rule on")
P.SetTask("destinations"); Flush()
local rb
P.SetTask("rules"); Flush()
box = P.Control("rule1on")
box.scripts.OnClick(box, "LeftButton"); Flush()
Check(MI.Rules()[1].enabled, "now it can be turned on")
P.SetTask("destinations"); Flush()
rb = P.Control("dest1box"); rb:SetText("Bad Name2")
Click("dest1set")
Check(MI.Resolve(rule.dest).recipient == "Bankalt" and Has(f, "only letters"), "a name that isn't one is refused and the old one kept")

-- the Never transfer list through the bag chooser: kinds only, nothing moves
P.SetTask("protected"); Flush()
c.Bags({ [0] = { size = 16, slots = { [1] = { 2589, 20 }, [2] = { 2447, 5 } } } })
Click("neverPick")
Check(MI.Picker.IsShown(), "the bag chooser opens")
MI.Picker.Toggle(2447)
MI.Picker.Done()
Flush()
Check(MI.IsNever(2447) and not MI.IsNever(2589), "the chosen kind is on the Never transfer list")
Check(#c.PICKUPS == 0, "nothing was picked up")

-- redrawing makes no new controls
local n = P.ControlCount()
for _ = 1, 5 do P.QueueRefresh(); Flush(); f:Hide(); f:Show(); Flush() end
Check(P.ControlCount() == n, "no new controls after redrawing: " .. n .. " -> " .. P.ControlCount())

-- editing then cancelling changes nothing
local before = MI.Rules()[1].name
P.SetTask("rules"); Flush()
Click("rule1edit")
Check(not P.SetTask("destinations"), "a private editor requires Save or Cancel before changing tasks")
P.Control("eName"):SetText("Something else")
P.Control("eName").scripts.OnTextChanged(P.Control("eName"))
Click("eCancel")
Check(MI.Rules()[1].name == before, "Cancel keeps the rule as it was")

-- delete asks first
Click("rule1more")
P.Control("rule1more").onPick("delete"); Flush()
Check(c.POPUP and c.POPUP.text:find("Cloth to bank alt") and c.POPUP.text:find("no items move"), "deleting asks, saying what it changes")
Check(#MI.Rules() == 1, "nothing deleted before the answer")
c.StaticPopupDialogs.TWICHUI_MI_RULE_DELETE.OnAccept()
Flush()
Check(#MI.Rules() == 0, "deleted after the answer")

---------------------------------------------------------------------------
-- The guild bank: a tab chosen from what the bank showed, a target stack size, and the read-only placement previews
---------------------------------------------------------------------------
c.GUILD.name = "Night Owls"
c.GUILD.tabs = {
  [1] = { name = "Gear", icon = 5, withdraw = -1, slots = {} },
  [2] = { name = "Cloth", icon = 133, withdraw = -1, slots = { [2] = { id = 2589, count = 8 } } },
}
c.Bags({ [0] = { size = 16, slots = { [1] = { 2589, 20 }, [2] = { 2589, 15 } } } })
c.OpenGuildBank()
c.GUILD.current = 2
c.FireEvent("GUILDBANKBAGSLOTS_CHANGED")
local gdest = MI.AddDest("guild", "Cloth tab")
P.SetTask("destinations")
Flush()
local di
for i, d in ipairs(MI.Dests()) do if d.id == gdest then di = i end end
local tabsKey = "dest" .. di .. "tabs"
Check(P.Control(tabsKey) ~= nil, "a guild destination offers a tab chooser")
P.Control(tabsKey).onPick(2)
Flush()
local gw = MI.Resolve(gdest)
Check(gw and gw.tab == 2 and gw.tabName == "Cloth" and gw.tabIcon == 133 and gw.guild == "Night Owls", "a tab chosen from the tabs the bank showed: its guild, number, name and icon are kept")
Check(Has(f, "tab 2 .*Cloth"), "and shown with its name")
c.CloseGuildBank()
Flush()
P.Control(tabsKey).onPick(1)
Flush()
Check(MI.Resolve(gdest).tab == 1 and MI.Resolve(gdest).tabName == "Gear", "with the bank closed a tab can still be chosen by name (from when it was last open)")
P.Control(tabsKey).onPick(2)
Flush()
-- the target stack size in the editor
P.NewFromTemplate("custom")
Flush()
Click("advancedDestination"); Click("e2kguild")
Click("advancedLimits")
Check(P.Control("e3stackN") ~= nil and Has(f, "^Target stack size$"), "a guild bank rule has a Target stack size")
local sb = P.Control("e3stackN")
sb:SetText("25"); sb.scripts.OnEnterPressed(sb); Flush()
Check(P.Editing().stack == 25, "a typed size is kept")
sb = P.Control("e3stackN"); sb:SetText("abc"); sb.scripts.OnEnterPressed(sb); Flush()
Check(P.Editing().stack == 25 and Has(f, "whole number from 0 to"), "text that isn't a number is refused and the size kept")
sb = P.Control("e3stackN"); sb:SetText("99999"); sb.scripts.OnEnterPressed(sb); Flush()
Check(P.Editing().stack == 25, "a size above the largest is refused")
Click("e3stackOn")
Check(P.Editing().stack == 0, "unticking it means no target")
Click("e3stackOn")
Check(P.Editing().stack == 20, "ticking it starts at 20")
Click("eCancel")

-- a rule that withdraws: the editor asks which way, the keep amount becomes the target, and the words say it never goes over
P.NewFromTemplate("custom")
Flush()
Click("advancedDestination"); Click("e2kbank")
Check(Has(f, "^Which way$") and P.Control("e2fwithdraw") ~= nil and P.Control("e2fbalance") ~= nil, "a bank rule asks which way")
Click("e2fwithdraw")
Check(P.Editing().flow == "withdraw" and P.Editing().keep == 20, "withdrawing starts with a target of 20")
Click("advancedLimits")
Check(Has(f, "^Target in bags$") and Has(f, "never goes over"), "the keep amount is the target, and it says it never goes over")
Flush()
TIP = {}; P.Control("reviewPanel").scripts.OnEnter(P.Control("reviewPanel"))
Check(P.Control("reviewValue3").text == "Withdraw" and table.concat(TIP, " "):find("never more", 1, true), "structured review and help describe withdrawal limits")
Click("eCancel")
do
  local wid = MI.SaveRule({ kind = "bank", name = "Keep 40 milk", enabled = false, cats = { "0:5" }, flow = "balance", keep = 40 })
  Flush()
  Check(Has(f, "Balance") and Has(f, "Bank") and Has(f, "Keep 40"), "the rule card shows balance and its target in words")
  MI.DeleteRule(wid)
  Flush()
end

-- a rule to preview
local cloth = MI.SaveRule({ kind = "guild", name = "Cloth to tab 2", enabled = true, dest = gdest, cats = { "7:5" }, stack = 20 })
Flush()
Check(MI.Rule(cloth).enabled, "the guild rule is on")
TIP = {}
local grow = P.Control("tr1")
grow.scripts.OnEnter(grow)
Check(table.concat(TIP, "\n"):find("Target stack size: 20"), "the row's tooltip shows the target")

-- the table is reordered by dragging a row: the rule lands where it is let go, and letting go elsewhere changes nothing
do
  local extra = MI.SaveRule({ kind = "bank", name = "Herbs to bank", enabled = false, cats = { "7:9" } })
  local third = MI.SaveRule({ kind = "bank", name = "Ore to bank", enabled = false, cats = { "7:7" } })
  Flush()
  local function Names() local out = {} for _, r in ipairs(MI.Rules()) do out[#out + 1] = r.name end return table.concat(out, ",") end
  local before = Names()
  local r1, r3 = P.Control("tr1"), P.Control("tr3")
  r1.scripts.OnDragStart(r1)
  Check(P.Drag.Active() and P.Drag.Source().id == MI.Rules()[1].id, "pressing and moving on a row starts a drag of that rule")
  r1.scripts.OnDragStop(r1); Flush()
  Check(not P.Drag.Active() and Names() == before, "letting go over no row changes nothing")
  r3.IsMouseOver = function() return true end
  r1.scripts.OnDragStart(r1)
  r1.scripts.OnDragStop(r1); Flush()
  r3.IsMouseOver = nil
  Check(Names() == "Herbs to bank,Ore to bank,Cloth to tab 2", "dropping the first rule on the third row puts it third: " .. Names())
  Check(Has(f, "Moved .* to place 3"), "and the page says so")
  r1 = P.Control("tr1")
  r1.IsMouseOver = function() return true end
  P.Control("tr3").scripts.OnDragStart(P.Control("tr3"))
  P.Control("tr3").scripts.OnDragStop(P.Control("tr3")); Flush()
  r1.IsMouseOver = nil
  Check(Names() == before, "dropping the third on the first puts it first again: " .. Names())
  Check(extra and third and #MI.Rules() == 3, "no rule lost or copied by dragging")
  -- the page is hidden mid-drag: the drag is put away
  P.Control("tr1").scripts.OnDragStart(P.Control("tr1"))
  f:Hide(); f:Show(); Flush()
  Check(not P.Drag.Active(), "hiding the page ends a drag")
  MI.DeleteRule(extra); MI.DeleteRule(third); Flush()
end

-- Goal-based controls edit only the private draft and save through the same schema.
local savedCount = #MI.Rules()
P.NewFromTemplate("custom"); Flush()
Click("quickCategory1"); Click("e1cat1")
Check(#P.Editing().cats == 1, "category chooser edits the draft category list")
Click("filterTabfilters"); Click("e1q5"); Click("e1q6")
Check(P.Editing().qualities[3] and P.Editing().qualities[4], "qualities support multiple selected tiles")
Click("e1eq2"); Click("e1b2")
Check(P.Editing().equip == "equipment" and P.Editing().bind == "boe", "equipment and binding are independent exclusive choices")
Click("e1q1")
Check(next(P.Editing().qualities) == nil and P.Editing().bind == "boe" and #P.Editing().cats == 1, "Any quality clears only quality restrictions")
Click("e1q5"); Click("e1q6"); Click("e1eq3"); Click("e1b3")
Check(P.Editing().equip == "other" and P.Editing().bind == "nobind", "changing exclusive choices replaces their stored enum")
Check(#P.FilterSummary(P.Editing()) == 3 and P.Control("activeItemFilters").text:find("Rare"), "main card reflects active draft filters")
Click("filterDone"); Click("moreItemFilters")
Check(P.Control("e1q5mark").shown and P.Control("e1q6mark").shown and P.Control("e1eq3mark").shown, "reopening retains selected qualities and classification")
Click("filterDone")
Click("destinationChoicebank"); Click("flowChoicebalance")
Check(P.Editing().kind == "bank" and P.Editing().flow == "balance", "destination and movement selectors edit the draft")
local originalKeep = P.Editing().keep
Click("keepPlus"); Check(P.Editing().keep == originalKeep + 1, "quantity stepper edits the draft")
P.Editing().include[2589] = true; P.QueueRefresh(); Flush()
Check(P.Control("summaryArt").appliedMask ~= nil, "native item artwork uses the existing portrait silhouette")
Check(P.Control("selectedIncludename").text:find("Linen"), "selected item row includes the resolved name")
Click("excludePick"); MI.Picker.Toggle(2589); MI.Picker.Done(); Flush()
Check(P.Editing().include[2589] and P.Editing().exclude[2589], "rule exclusion overrides without dropping the separate inclusion")
Click("selectedIncluderemove")
Check(not P.Editing().include[2589] and P.Control("summaryArt").appliedMask == nil, "removal restores transparent category art without a stale mask")
Check(#MI.Rules() == savedCount, "draft changes do not allocate a rule")
Click("eCancel"); Check(#MI.Rules() == savedCount, "cancel discards the private changes")

-- Choose whole item families without opening the carried-item picker.
for _, choice in ipairs({
  { MI.WAYLAID_CATEGORY, "waylaid", "All Waylaid crates" },
  { MI.WRITS_CATEGORY, "crafting writs", "All Craftsman's Writs" },
}) do
  local key, query, label = unpack(choice)
  P.NewFromTemplate("custom"); Flush()
  Click("quickCategory1")
  categorySearch:SetText(query); categorySearch.scripts.OnTextChanged(categorySearch); Flush()
  local tile
  for i, cat in ipairs(MI.Categories()) do
    if cat.key == key then tile = "e1cat" .. i end
  end
  Check(tile and Has(f, label), "category search finds " .. label)
  if tile then
    Click(tile)
    Check(P.Control(tile .. "mark").shown and P.Editing().cats[1] == key, "category tile selects " .. label)
    Click("filterDone"); Click("destinationChoicebank"); Click("eSave")
    local saved = MI.Rules()[#MI.Rules()]
    Check(saved and saved.cats[1] == key and not next(saved.include), "Save rule stores " .. label .. " without individual items")
    Click("rule" .. #MI.Rules() .. "edit"); Click("quickCategory1")
    Check(P.Control(tile .. "mark").shown, "reopened rule keeps " .. label .. " selected")
    Click("filterDone"); Click("eCancel")
    if saved and saved.cats[1] == key then MI.DeleteRule(saved.id); Flush() end
  else
    Click("filterDone"); Click("eCancel")
  end
end

-- Legacy-shaped rules round-trip unchanged; all filter actions belong to the same parent transaction.
local function Signature(value)
  if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
  local keys, out = {}, {}
  for key in pairs(value) do keys[#keys + 1] = key end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for _, key in ipairs(keys) do out[#out + 1] = Signature(key) .. "=" .. Signature(value[key]) end
  return "{" .. table.concat(out, ";") .. "}"
end
local legacyId = MI.SaveRule({ name = "Existing filtered rule", kind = "bank", flow = "balance", keep = 12,
  cats = { "7:5" }, qualities = { [3] = true, [4] = true }, equip = "other", bind = "nobind",
  include = { [2589] = true, [9999999] = true }, exclude = { [2447] = true }, enabled = false })
Flush()
local legacy = Signature(MI.Rule(legacyId))
Click("rule" .. #MI.Rules() .. "edit"); Click("moreItemFilters")
Check(P.Control("e1q5mark").shown and P.Control("e1q6mark").shown, "old multi-quality values load into the focused editor")
Click("filterTabinclude")
Check(P.Editing().include[2589] and P.Editing().exclude[2447], "visiting inclusions never changes exclusions")
Check(P.Control("filterIncludeName2").text:find("9999999"), "unresolved inclusions remain visible by their stable item ID")
Click("filterDone"); Click("eSave")
Check(Signature(MI.Rule(legacyId)) == legacy, "untouched legacy rule round-trips every stored field")
Click("rule" .. #MI.Rules() .. "edit"); Click("moreItemFilters"); Click("e1q1"); Click("e1eq2"); Click("e1b2")
P.Control("filterEditor"):Hide(); Flush()
Check(P.Editing() and P.Editing().equip == "equipment" and Signature(MI.Rule(legacyId)) == legacy, "Escape/close retains unsaved filter edits only in the parent draft")
Click("moreItemFilters"); Click("filterCancelRule")
Check(P.Editing() == nil and Signature(MI.Rule(legacyId)) == legacy, "Cancel rule discards all focused-editor edits")
Click("rule" .. #MI.Rules() .. "edit"); Click("moreItemFilters"); Click("e1q1"); Click("e1q4"); Click("e1eq2"); Click("e1b2")
Click("filterSaveRule")
local changed = MI.Rule(legacyId)
Check(changed.id == legacyId and changed.qualities[2] and not changed.qualities[3] and changed.equip == "equipment" and changed.bind == "boe", "Save rule persists selected filter values through the canonical API")
Check(changed.keep == 12 and changed.flow == "balance" and changed.include[2589] and changed.include[9999999] and changed.exclude[2447] and changed.cats[1] == "7:5", "filter saving preserves identity, movement, keep and separate item sets, including unresolved IDs")
Check(MI.Match(changed, MI.ItemFacts(2589), { bound = false }) == "included" and MI.Match(changed, MI.ItemFacts(2447), { bound = false }) == "excluded", "inclusions bypass filters and exclusions still win")
Click("rule" .. #MI.Rules() .. "edit"); Click("moreItemFilters")
f:Hide(); f:Show(); Flush()
Check(not P.Control("filterEditor").shown and not P.Control("filterShade").shown and P.Editing() ~= nil, "leaving the page cleans up the popup without losing the rule draft")
Click("eCancel"); MI.DeleteRule(legacyId); Flush()

P.NewFromTemplate("custom"); Flush()
Click("builderBack")
Check(P.Editing() ~= nil and c.POPUP.name == "TWICHUI_MI_DISCARD_DRAFT", "Back asks before discarding a draft")
c.StaticPopupDialogs.TWICHUI_MI_DISCARD_DRAFT.OnAccept(); Flush()
Check(P.Editing() == nil and #MI.Rules() == savedCount, "discard changes no saved rule")
Click("rule1edit"); Click("builderDuplicate")
Check(P.Editing() and not P.Editing().id and #MI.Rules() == savedCount, "builder duplicate is an independent unsaved draft")
Click("eCancel")

-- Real shared artwork picker: Apply changes only the private rule draft.
do
  local picker = R.SettingsArtworkPicker
  local id = MI.SaveRule({name="Icon identity",kind="bank",cats={"7:5"},include={[2589]=true},enabled=false})
  Flush()
  local function EditRule()
    local _, index = MI.Rule(id)
    Click("rule" .. index .. "edit")
  end
  local function Pick(key)
    for _, tile in ipairs(picker.Frame().tiles) do
      if tile.shown and tile.entry and tile.entry.key == key then tile:Fire("OnClick"); return end
    end
    Check(false, "picker choice is visible: " .. key)
  end
  local function Open()
    Click("chooseRuleIcon")
    Check(picker.Shown() and picker.State(f) and picker.State(f).key == P.Editing(), "chooser is bound to this private draft")
  end
  EditRule()
  Check(P.Control("summaryArt").appliedMask ~= nil, "automatic included-item identity has a portrait mask")
  Open(); Pick("art-herbs")
  Check(not P.Editing().artwork and not MI.Rule(id).artwork, "browsing changes neither draft nor saved rule")
  Check(picker.Apply(f), "picker accepts selected art"); Flush()
  Check(P.Editing().artwork.id == "art-herbs" and not MI.Rule(id).artwork, "picker Apply changes only the draft")
  Check(P.Control("summaryArt").texture == R.PATH .. [[media\icons\magic-herbs]] and not P.Control("summaryArt").appliedMask
      and P.Control("reviewIdentityArt").texture == P.Control("summaryArt").texture, "both builder identities use art and remove the item mask")
  Check(P.Editing().include[2589] and P.Editing().cats[1] == "7:5" and P.Editing().kind == "bank", "artwork never edits matching or behavior")
  Click("eCancel"); Check(not MI.Rule(id).artwork, "rule Cancel discards applied artwork")
  EditRule(); Open(); Pick("art-herbs"); picker.Apply(f); Flush(); Click("eSave")
  local _, index = MI.Rule(id)
  Check(MI.Rule(id).artwork.id == "art-herbs" and P.Control("rule" .. index .. "art").texture == R.PATH .. [[media\icons\magic-herbs]], "rule Save persists the selected list identity")
  EditRule(); Open(); picker.SetSource("game"); picker.TakeItem("6948"); Check(picker.Apply(f), "visual item reference applies"); Flush()
  Check(P.Editing().artwork.id == 6948 and P.Editing().include[2589] and not P.Editing().include[6948]
      and P.Control("summaryArt").appliedMask ~= nil, "item art gets a portrait mask without becoming a matched item")
  f:Hide(); f:Show(); Flush()
  Check(P.Editing().artwork.id == 6948 and MI.Rule(id).artwork.id == "art-herbs", "hide/reopen retains applied unsaved artwork")
  Open(); picker.Frame().automatic:Fire("OnClick")
  Check(P.Editing().artwork.id == 6948 and picker.State(f).candidate.kind == "automatic", "automatic restore is staged")
  picker.Close(f); Flush()
  Check(P.Editing().artwork.id == 6948, "cancelling automatic restore retains the draft choice")
  Open(); picker.Frame().automatic:Fire("OnClick"); picker.Apply(f); Flush()
  Check(not P.Editing().artwork and P.Control("summaryArt").appliedMask ~= nil, "applying automatic restores the included item's default")
  Click("eSave"); Check(not MI.Rule(id).artwork, "saved automatic is absent")
  EditRule(); Open(); Pick("art-herbs"); picker.Apply(f); Flush()
  local sourceDraft = P.Editing()
  Click("builderDuplicate")
  Check(P.Editing() and not P.Editing().id and P.Editing().artwork.id == "art-herbs" and not MI.Rule(id).artwork,
      "builder Duplicate carries independent applied art into an unsaved disabled copy")
  P.Editing().artwork.id = "ammo"
  Check(sourceDraft.artwork.id == "art-herbs", "builder copies share no artwork table with their source draft")
  Click("eCancel"); Check(not MI.Rule(id).artwork, "copy edits cannot touch the saved original")
  -- Valid unavailable references stay saved and visibly fall back; changing rules closes candidates.
  local saved = MI.Rule(id); saved.artwork={kind="icon",id="futureIcon"}; MI.SaveRule(saved); Flush()
  EditRule()
  Check(P.Control("ruleIconStatus").text:find("unavailable",1,true) and P.Control("summaryArt").appliedMask ~= nil, "unavailable art visibly falls back to automatic")
  Open(); Check(picker.State(f).candidate.id == "futureIcon" and not picker.Frame().apply.enabled, "unavailable choice remains selected without becoming applicable")
  picker.Close(f); Flush()
  Open(); Pick("art-herbs"); Click("destinationChoicekeep")
  Check(not picker.Shown() and not P.Editing().artwork.id:find("herbs",1,true), "a behavior change cancels the candidate before changing the rule")
  Open(); Pick("art-herbs"); Click("quickCategory1")
  Check(not picker.Shown(), "opening item criteria cancels the icon session")
  Click("filterDone")
  Open(); Pick("art-herbs"); f:Hide(); f:Show(); Flush()
  Check(not picker.Shown() and P.Editing().artwork.id == "futureIcon", "page hide cancels only the picker candidate")
  -- A direct draft replacement or external deletion cannot receive a late Apply.
  Open(); Pick("art-herbs"); P.Editing().cats={"7:9"}
  Check(not picker.Apply(f) and not picker.Shown() and P.Editing().artwork.id == "futureIcon", "changed automatic context invalidates late Apply")
  Open(); Pick("art-herbs"); MI.DeleteRule(id); Flush()
  Check(not picker.Apply(f) and not picker.Shown(), "a removed saved rule cannot accept a late icon")
  Click("eSave"); Check(P.Editing() and P.Editing().artwork.id == "futureIcon", "failed rule Save retains the artwork draft")
  Click("eCancel")
  P.NewFromTemplate("custom"); Flush(); Open(); Pick("art-herbs"); picker.Apply(f); Flush(); Open()
  Check(R.Profiles.Duplicate("Icon test copy"), "profile duplication succeeds")
  Flush()
  Check(not P.Editing() and not picker.Shown(), "profile duplication discards the old rule draft and picker")
end

-- the guild bank arrangement editor has its own test (test_magic_inventory_editor.lua)
P.SetTask("guild"); Flush()
Check(Has(f, "Guild bank arrangement") and Has(f, "Editing is design only"), "the page leads with the arrangement and says editing is design only")
Check(P.Control("gPreview") ~= nil, "and has one primary action, Preview changes")
n = P.ControlCount()
for _ = 1, 5 do P.QueueRefresh(); Flush(); f:Hide(); f:Show(); Flush() end
Check(P.ControlCount() == n, "redrawing the page makes no new controls: " .. n .. " -> " .. P.ControlCount())
Check(#c.PICKUPS == 0 and c.CURSOR == nil, "and nothing was picked up")

if failures == 0 then print("PASSED test_magic_inventory_settings") else print(failures .. " failures") os.exit(1) end
