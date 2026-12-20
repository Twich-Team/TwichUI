-- Magic Inventory's review, interface buttons and bag chooser (inventory/Window.lua, inventory/Picker.lua) with
-- stand-in frames:
--   * opening a mailbox or bank shows a small button with the count and nothing else: no review, no chat, no move;
--   * the review names the exact recipient, says what each action does, lets an entry be left out of this operation
--     without touching the rule, and its actions are the player's (prepare, send, deposit);
--   * an empty state that offers Manage rules; the button goes with the interface;
--   * opening and closing again and again makes no new frames or listeners;
--   * choosing from bags names kinds of item only, never moves anything; Cancel and Esc change nothing.
dofile(TESTS .. "mi_mock.lua")

local failures = 0
local function Check(cond, msg) if not cond then failures = failures + 1; print("FAIL: " .. msg) end end

local c = MIClient("Rich", {
  db = { modules = { magicInventory = true } },
  beforeFiles = function(cl)
    cl.CreateFrame = function(kind, name, parent) local fr = MIFake(kind, parent); if name then cl[name] = fr end return fr end
    cl.UIParent = MIFake("Frame"); cl.UIParent.w, cl.UIParent.h = 1920, 1080
    cl.GameTooltip = MIFake("GameTooltip")
    for _, file in ipairs({ "chronicle/Style.lua", "Look.lua", "FrameLook.lua" }) do
      local chunk = assert(loadfile(ROOT .. file)); setfenv(chunk, cl); chunk("!!!TwichUI", {})
    end
  end,
  files = MI_FILES,
})
local R = c.TwichUI
local MI = R.MagicInventory
local Run, Win, Pick = MI.Run, MI.Window, MI.Picker
local opened
R.OpenSettings = function(_, key) opened = key end
c.MailFrame = MIFake("Frame"); c.MailFrame.shown = false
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
local function FindButton(frame, pattern)
  for _, ch in ipairs(frame.children or {}) do
    if ch.shown ~= false then
      if ch.text and type(ch.text) == "table" and ch.text.text and ch.text.text:find(pattern) then return ch end
      local hit = FindButton(ch, pattern)
      if hit then return hit end
    end
  end
end
local function Click(b) b.scripts.OnClick(b, "LeftButton") end

c.TwichUIDB.ui = c.TwichUIDB.ui or {}
local slots = {}
for i = 1, 13 do slots[i] = { 2589, 20 } end
slots[14] = { 2447, 10 }
c.Bags({ [0] = { size = 16, slots = slots } })
local alt = MI.AddDest("mail", "Bank alt")
MI.SetRecipient(alt, "Bankalt")
MI.SaveRule({ name = "Cloth to bank alt", kind = "mail", dest = alt, enabled = true, cats = { "7:5" } })
MI.SaveRule({ name = "Herbs to bank", kind = "bank", enabled = true, cats = { "7:9" } })

---------------------------------------------------------------------------
-- Opening a mailbox: a button with a count, nothing else
---------------------------------------------------------------------------
c.MailFrame.shown = true
Flush()
c.R_OUT = {}
c.OpenMail()
Flush()
local mailButton = c.TwichUI.MagicInventory.Window and (function()
  for _, ch in ipairs(c.UIParent.children) do
    if ch.text and type(ch.text) == "table" and ch.text.text and ch.text.text:find("^Magic Inventory") then return ch end
  end
end)()
Check(mailButton and mailButton.shown, "a Magic Inventory button appears at the mailbox")
Check(mailButton and mailButton.text.text == "Magic Inventory \194\183 13 stacks", "with the count: " .. tostring(mailButton and mailButton.text.text))
Check(not Win.IsShown(), "the review doesn't open by itself")
Check(#c.PICKUPS == 0 and c.SENDMAIL_CALLS == 0, "nothing moves when the mailbox opens")
Check(#c.R_OUT == 0, "and nothing is said in chat: " .. tostring(c.R_OUT[1]))
-- placed outside the mailbox window
local p = mailButton.points[1]
Check(p and p[1] == "BOTTOMRIGHT" and p[2] == c.MailFrame and p[3] == "TOPRIGHT", "above the mailbox's top right corner, covering none of its controls")

---------------------------------------------------------------------------
-- The review
---------------------------------------------------------------------------
Click(mailButton)
Flush()
local f = c.TwichUIMagicInventory
Check(Win.IsShown() and Win.Context() == "mail", "the review opens for the mailbox")
Check(Has(f, "Send by mail to Bankalt"), "the exact recipient is shown")
Check(Has(f, "13 stacks.*2 mails.*one recipient per mail"), "stacks, mails, one recipient per mail")
Check(Has(f, "Reserved by \"Herbs to bank\""), "herbs are shown reserved by the bank rule")
Check(Has(f, "No money is sent and C.O.D. is never used"), "says no money and no C.O.D.")
local prep = FindButton(f, "^Prepare mail 1 of 2 to Bankalt$")
Check(prep ~= nil, "the action names what it does")
-- The captured preview intentionally clips rows at the viewport boundary.
-- All shown row actions must have a full rectangle within the content, and
-- the last one must be reachable through the native scroll range.
local content = f.content
local scroll = content:GetParent()
local lastActionTop, lastActionBottom = 0, 0
for _, row in ipairs(content.children) do
  if row:IsShown() and row.points[1] then
    local y = -(row.points[1][5] or 0)
    for _, action in pairs({ action = row.action, toggle = row.toggle }) do
      if action:IsShown() then
        local pos = action.points[1]
        local bottom = -(pos[3] or 0) + action:GetHeight()
        Check(bottom <= row:GetHeight(), "action bottom fits its scroll row")
        Check(action:GetWidth() - (pos[2] or 0) <= row:GetWidth(), "action fits row width")
        if y + bottom > lastActionBottom then
          lastActionTop, lastActionBottom = y + bottom - action:GetHeight(), y + bottom
        end
      end
    end
  end
end
Check(lastActionBottom > 64, "fixture contains an offscreen actionable row")
local viewportHeight = scroll:GetHeight()
scroll:SetHeight(64)
local targetOffset = lastActionBottom - scroll:GetHeight()
Check(targetOffset <= scroll:GetVerticalScrollRange(), "scroll range extends through the last action")
scroll:SetVerticalScroll(targetOffset)
Check(lastActionTop >= scroll:GetVerticalScroll() and lastActionBottom <= scroll:GetVerticalScroll() + scroll:GetHeight(),
  "the last row action is fully visible when scrolled into view")
scroll:SetVerticalScroll(0)
scroll:SetHeight(viewportHeight)

-- leave one entry out of this operation
local leave = FindButton(f, "^Leave out$")
Click(leave)
Flush()
Check(Has(f, "Left out this time %(your rule is unchanged%)"), "an entry can be left out")
local plan = Win.Plan()
Check(plan.groups[1].stacks == 0 or plan.groups[1].stacks == 13 - 13, "the left-out entry isn't counted: " .. tostring(plan.groups[1].stacks))
Check(#MI.Rule(MI.Rules()[1].id).cats == 1 and MI.Rules()[1].enabled, "the rule itself is unchanged")
Click(FindButton(f, "^Include$"))
Flush()
plan = Win.Plan()
Check(plan.groups[1].stacks == 13, "and put back")
-- prepare and send by the player's clicks
Click(FindButton(f, "^Prepare mail 1 of 2 to Bankalt$"))
Flush()
Check(Run.Current() and Run.Current().state == "ready", "prepared")
Check(c.SENDMAIL_CALLS == 0, "nothing sent yet")
local send = FindButton(f, "^Send mail 1 of 2 to Bankalt$")
Check(send ~= nil, "the next action says send, and to whom")
Check(Has(f, "Postage for this mail"), "the game's postage is shown")
Click(send)
Check(c.SENDMAIL_CALLS == 1 and c.LAST_SEND.to == "Bankalt", "sent by the click, to Bankalt")
c.AnswerSend("success")
Flush()
Check(FindButton(f, "^Prepare mail 2 of 2 to Bankalt$") ~= nil, "then the next mail is offered, not sent")
Run.Stop()
Flush()
Check(Has(f, "Last transfer") and Has(f, "What was done stays done"), "the results say what was done stays done")

-- repeated opening and closing makes nothing new
local frames, listeners = Win.FrameCount(), Run.ListenerCount()
for _ = 1, 5 do
  f:Hide(); Flush()
  Win.Show(); Flush()
end
Check(Win.FrameCount() == frames, "no new frames after reopening: " .. frames .. " -> " .. Win.FrameCount())
Check(Run.ListenerCount() == listeners, "no new listeners")
Check(#c.UISpecialFrames == 1, "Esc registered once")

-- closing the mailbox puts the button and the review away
c.MailFrame.shown = false
c.CloseMail()
Flush()
Check(not mailButton.shown, "the button goes with the mailbox")
Check(not Win.IsShown(), "and the review too")
c.MailFrame.shown = true
for _ = 1, 3 do c.OpenMail(); Flush(); c.CloseMail(); Flush() end
Check(Win.FrameCount() == frames, "opening the mailbox again and again makes no new frames")

-- the game's window can appear a moment after its event: the button still comes
c.MailFrame.shown = false
c.OpenMail()
Check(not mailButton.shown, "no window yet: no button yet")
c.MailFrame.shown = true
Flush()
Check(mailButton.shown and mailButton.points[1][2] == c.MailFrame, "the window appeared: the button is on it")
c.CloseMail()
Flush()

-- with EllesmereUI's Blizzard skin on, the button is embedded in the window's title strip and belongs to the window
c.C_AddOns = { IsAddOnLoaded = function(n) return n == "EllesmereUIBlizzardSkin" end }
c.OpenMail(); Flush()
local ep = mailButton.points[1]
Check(ep and ep[1] == "TOP" and ep[2] == c.MailFrame and ep[3] == "TOP" and ep[5] < 0,
  "skinned mailbox: the button is centred under the title, above the list")
Check(mailButton.parent == c.MailFrame, "and belongs to the window")
c.C_AddOns = nil
c.CloseMail(); Flush(); c.OpenMail(); Flush()
local up = mailButton.points[1]
Check(up and up[1] == "BOTTOMRIGHT" and mailButton.parent == c.UIParent, "skin off: back above the corner on the screen")
c.CloseMail()
Flush()

---------------------------------------------------------------------------
-- The bank drawn by another addon: the button still has a place; the deposit is the player's
---------------------------------------------------------------------------
c.BankFrame = MIFake("Frame"); c.BankFrame.shown = false
c.Bags({ [0] = { size = 16, slots = { [1] = { 2447, 20 } } }, [6] = { size = 4 } })
c.PICKUPS = {}
c.OpenBank()
Flush()
local bankButton
for _, ch in ipairs(c.UIParent.children) do
  if ch ~= mailButton and ch.text and type(ch.text) == "table" and ch.text.text and ch.text.text:find("^Magic Inventory") then bankButton = ch end
end
Check(bankButton and bankButton.shown and bankButton.points[1][2] == c.UIParent, "with the game's bank window hidden the button sits at the top of the screen")
Click(bankButton)
Flush()
Check(Has(f, "Deposit 20") and FindButton(f, "^Run rules$"), "compact review offers one Run rules action")
Check(#c.PICKUPS == 0, "nothing moved before the click")
Click(FindButton(f, "^Run rules$"))
c.Settle()
Flush()
Check(Run.Last() and #Run.Last().results.confirmed == 1, "deposited by the click")
c.CloseBank()
Flush()

-- EllesmereUI Bags' own bank window: the button belongs to it and sits above its top right corner
c.EUI_BankFrame = MIFake("Frame"); c.EUI_BankFrame.shown = true
c.OpenBank()
Flush()
local eb = bankButton.points[1]
Check(bankButton.shown and bankButton.parent == c.EUI_BankFrame and eb[1] == "CENTER" and eb[2] == c.EUI_BankFrame and eb[3] == "TOP" and eb[5] < 0,
  "EllesmereUI's bank: the button is in its header")
c.CloseBank()
Flush()
c.EUI_BankFrame = nil

---------------------------------------------------------------------------
-- Empty state
---------------------------------------------------------------------------
c.TwichUIDB.ui.magicInventory = nil
MI.Changed()
c.OpenMail()
Flush()
Win.Show()
Flush()
Check(Has(f, "Nothing to mail from here") and Has(f, "Manage rules opens them"), "an empty state that points at Manage rules")
Click(FindButton(f, "^Manage rules$"))
Check(opened == "magicInventory", "Manage rules opens the settings page")
c.CloseMail()
Flush()
-- the settings' preview moves nothing and has no live action
Win.Show(true)
Flush()
Check(Win.Context() == nil and Has(f, "Preview"), "a preview from the settings")
f:Hide()

---------------------------------------------------------------------------
-- Choosing from bags
---------------------------------------------------------------------------
c.Bags({ [0] = { size = 16, slots = { [1] = { 2589, 20 }, [2] = { 2589, 5 }, [3] = { 2447, 3 } } } })
c.PICKUPS = {}
local got
Check(Pick.Open({ purpose = "Test", selected = {}, onDone = function(set) got = set end }), "opens")
Check(Pick.CellCount() == 2, "one square per kind of item, not per stack")
Pick.Toggle(2589)
Pick.Done()
Check(got and got[2589] and not got[2447], "Done hands back the chosen kinds")
Check(#c.PICKUPS == 0 and c.CURSOR == nil, "nothing was picked up")
got = nil
Pick.Open({ selected = { [2447] = true }, onDone = function(set) got = set end })
Pick.Toggle(2589)
Pick.Cancel()
Check(got == nil, "Cancel changes nothing")
Pick.Open({ selected = {}, onDone = function(set) got = set end })
Pick.Toggle(2589)
c.TwichUIMagicInventoryPicker:Hide()   -- Esc
Check(got == nil and not Pick.IsShown(), "Esc changes nothing")
for _ = 1, 4 do Pick.Open({ selected = {}, onDone = function() end }); Pick.Cancel() end
Check(Pick.CellCount() == 2, "reopening reuses the squares")

-- the shared framed look: opening, redrawing and closing again make no frame, texture or hook
local function Weight(fr)
  local n = 1
  for _, list in pairs(fr.hooks or {}) do n = n + #list end
  for _, ch in ipairs(fr.children or {}) do n = n + Weight(ch) end
  return n
end
local pw, ww = c.TwichUIMagicInventoryPicker, c.TwichUIMagicInventory
Check(pw and pw.shell and ww and ww.shell, "the window and the picker are drawn on the shared shell")
Win.Show(true); Flush()
local pBefore, wBefore = Weight(pw), Weight(ww)
for _ = 1, 4 do
  Pick.Open({ selected = {}, onDone = function() end }); Pick.Cancel()
  Win.Hide(); Win.Show(true); Flush(); Win.Refresh(); Flush()
end
Check(Weight(pw) == pBefore, "reopening the picker adds no frame, texture or hook")
Check(Weight(ww) == wBefore, "reopening and redrawing the review adds no frame, texture or hook")

-- Forever 1.60.1 crate identity: https://eternadex.com/en/item/248682/
local crate = 248682
c.ITEMS[crate] = { name = "Waylaid Crate: Apprentice Herbs", class = 0, maxStack = 5 }
c.UNLOADED[crate] = true
c.Bags({ [0] = { slots = { { crate, 1 }, { 2589, 5 } } } })
local function FindWidget(frame, match)
  if frame:IsShown() then
    if match(frame) then return frame end
    for _, child in ipairs(frame.children) do
      local found = FindWidget(child, match)
      if found then return found end
    end
  end
end
local function Cell(id)
  return FindWidget(pw, function(widget) return widget.item and widget.item.id == id end)
end
local function Search(query)
  local box = assert(FindWidget(pw, function(widget) return widget.kind == "EditBox" end))
  box:SetText(query)
  box:Fire("OnTextChanged")
end

local ruleID
Pick.Open({ onDone = function(set)
  ruleID = MI.SaveRule({ name = "Crate selection", kind = "bank", include = set })
end })
Search("WAYLAID")
local crateCell = Cell(crate)
Check(crateCell and not Cell(2589), "a carried crate whose hyperlink has a name can be searched before full facts load")
if crateCell then Click(crateCell) end
Pick.Done()
local rule = ruleID and MI.Rule(ruleID)
Check(rule and rule.include[crate] and not rule.include[2589], "Done retains the chosen crate's ID in the saved rule")

-- A carried slot with only an identity is still selectable and can become searchable in place.
local containerInfo = c.C_Container.GetContainerItemInfo
c.C_Container.GetContainerItemInfo = function(bag, slot)
  local info = containerInfo(bag, slot)
  if info and info.itemID == crate then info.hyperlink, info.iconFileID = nil, nil end
  return info
end
c.C_Item.GetItemNameByID = function(id)
  local item = c.ITEMS[id]
  if item and not c.UNLOADED[id] then return item.name end
end
c.C_Item.GetItemIconByID = function(id)
  if id == crate and not c.UNLOADED[id] then return 1000 + id end
end
local selected = rule and rule.include or { [crate] = true }
c.REQUESTED[crate] = nil
Pick.Open({ selected = selected, onDone = function(set) got = set end })
crateCell = Cell(crate)
Check(crateCell and crateCell.icon.texture == [[Interface\Icons\INV_Misc_QuestionMark]], "missing crate metadata uses a safe icon placeholder")
Check(crateCell and crateCell.check:IsShown() and Cell(2589), "saved crate stays selected beside ordinary carried items")
Check(c.REQUESTED[crate] == 1 and pw.events.ITEM_DATA_LOAD_RESULT, "the picker requests missing metadata once while open")
Search("linen")
Check(Cell(2589) and not Cell(crate), "ordinary items remain searchable")
if Cell(2589) then Cell(2589):Fire("OnEnter") end
Search("apprentice")
Check(not Cell(crate), "an unknown name does not match a name search")
c.UNLOADED[crate] = nil
pw:Fire("OnEvent", "ITEM_DATA_LOAD_RESULT", crate, true)
crateCell = Cell(crate)
Check(crateCell and crateCell.check:IsShown() and crateCell.icon.texture == 1000 + crate,
  "loaded metadata refreshes the current search and preserves selection")
Check(not c.GameTooltip:IsShown(), "metadata refresh hides the tooltip before reusing its cell")
Pick.Done()
Check(got and got[crate] and not got[2589], "reopening and completing the picker retains the selection")
Check(not next(pw.events), "the closed picker releases item load listeners")

c.Bags({})
Pick.Open({ selected = selected, onDone = function(set) got = set end })
Check(not Cell(crate) and Has(pw, "Your bags are empty"), "un-carried crates are not added to an empty picker")
Pick.Done()
Check(got[crate], "a saved selection survives an empty bag")
Check(#c.PICKUPS == 0 and c.CURSOR == nil, "selecting a crate does not touch any bag item")

if failures == 0 then print("PASSED test_magic_inventory_ui") else print(failures .. " failures") os.exit(1) end
