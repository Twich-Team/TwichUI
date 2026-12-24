dofile(TESTS .. "harness.lua")
local c = MakeClient("Rich", {"!!!TwichUI","Foo"})
-- permissive UI mocks
local labels = {}
local function Obj()
  local o = {text = "", checked = false, shown = true}
  return setmetatable(o, {__index = function(t, k)
    if k == "GetText" then return function(s) return s.text end end
    if k == "SetText" then return function(s, v) s.text = v or ""; labels[s] = s.text end end
    if k == "GetChecked" then return function(s) return s.checked end end
    if k == "SetChecked" then return function(s, v) s.checked = v end end
    if k == "IsShown" then return function(s) return s.shown end end
    if k == "Show" then return function(s) s.shown = true end end
    if k == "Hide" then return function(s) s.shown = false end end
    if k == "SetShown" then return function(s, v) s.shown = v end end
    if k == "HasFocus" then return function() return false end end
    if k == "CreateFontString" or k == "CreateTexture" then return function() return Obj() end end
    if k == "ScrollBar" or k == "ThumbTexture" or k == "ScrollUpButton" or k == "ScrollDownButton" then local sb = Obj(); rawset(t, k, sb); return sb end
    if type(k) == "string" and k:find("^%l") then return nil end   -- a field never set is nil, as on a real frame
    return function() end
  end})
end
local realCreate = c.CreateFrame
local made = {}
c.tinsert = table.insert; c.CreateFrame = function(kind, name, ...) local o = Obj(); made[#made + 1] = o; local base = realCreate(); for k,v in pairs(base) do rawset(o,k,v) end if name then c[name] = o; rawset(o, "IsShown", function() return true end) end return o end
c.UISpecialFrames = {}
c.GameTooltip = Obj(); c.GameTooltip_Hide = function() end
c.StaticPopupDialogs = {}; c.StaticPopup_Show = function(k, a) c.lastPopup = a; print("popup", k, a) return {} end
c.UnitIsPlayer = function() return false end
c.InCombatLockdown = function() return false end
c.ACCEPT, c.CANCEL = "Accept", "Cancel"
c.Settings = nil
for _, f in ipairs({"chronicle/Style.lua", "Look.lua", "FrameLook.lua", "setup/Window.lua"}) do
  local chunk = assert(loadfile(ROOT..f)); setfenv(chunk, c); chunk("!!!TwichUI", {})
end
c.LOADED["!!!TwichUI"] = true; c.FireEvent("ADDON_LOADED", "!!!TwichUI")
c.TwichUIDB.setup.detected.FooDB = {owner="Foo", bytes=2000}
c.FireEvent("PLAYER_LOGIN")
local W = c.TwichUI.Window
W:Show("share"); W:Show("received")
do
  local function Says(text)
    for _, value in pairs(labels) do if tostring(value):find(text, 1, true) then return true end end
  end
  local share = c.TwichUI.Share
  share.outgoing = { stage = "delivered", target = "Pal-Forever", kind = "layout" }
  W:Show("share")
  assert(Says("confirm receipt") and not Says("has your layout package"))
  share.outgoing.stage = "done"
  W:Refresh()
  assert(Says("has your layout package") and not Says("confirm receipt"))
  share.outgoing = nil
  share.incoming["Pal-Forever"] = { stage = "checking", kind = "layout" }
  W:Show("received")
  assert(Says("Checking the layout package"))
  share.incoming["Pal-Forever"].stage = "done"
  W:Refresh()
  assert(Says("Review it with /tui layout") and not Says("Checking the layout package"))
  share.incoming["Pal-Forever"] = nil
end
c.TwichUIDB.setup.received["Pal-Forever"] = {created=1, version=2, sourceName="Pal", tables={FooDB={owner="Foo", data={}, hash="1"}}, editMode="abc"}
W:Show("received"); W:ShowEditMode()
W:AskAccept("Pal-Forever", {addons=3, bytes=50000})
W:Received("Pal-Forever")
W:Show("addons"); W:ShowChoose(); W:ShowRecommend(); W:ShowParty(); c.TwichUIDB.setup.received["Pal-Forever"].addons = {["cf:1"]={title="Foo", folders={"Foo"}}, ["x"]={title="Bar", folders={"Bar"}}}; W:Show("received"); W:ShowAddonList("recv:Pal-Forever"); W:ShowStorage(); W:ShowChannels(); W:Show("group"); W:Show("backups"); W:Show("mine"); W:Toggle(); W:Toggle()
-- The window and its popups are drawn with the framed look (FrameLook.lua): a shell under the content, the close box and every button in
-- its bevel (never Look's as well), and the sizes padded for the rails
do
  local named, framed = {"TwichUISetupWindow", "TwichUIChooseAddons", "TwichUIRecommend", "TwichUIPartyCheck", "TwichUIAddonList", "TwichUIEuiShare",
    "TwichUIEuiImport", "TwichUITwichImport", "TwichUIBackupTransfer", "TwichUIStorage", "TwichUISendingOptions", "TwichUIEditModeText"}, 0
  for _, name in ipairs(named) do
    local fr = rawget(c, name)
    if fr then
      framed = framed + 1
      assert(fr.shell and fr.shell.corner and fr.shell.interior, name .. " has the framed look's shell")
      assert(fr.twichFade, name .. " fades in, once, through the shared fade")
      if name ~= "TwichUIEditModeText" then assert(fr.closeBox and fr.closeBox.twichLook, name .. " has the framed close box") end
    end
  end
  assert(framed >= 8, "the main window and the popups opened here are all framed (" .. framed .. ")")
  local both = 0
  for _, o in ipairs(made) do if rawget(o, "twichLook") and rawget(o, "twichBevel") then both = both + 1 end end
  assert(both == 0, "no button carries both Look's bevel and the framed look's (" .. both .. ")")
end
-- Import preview: what applying each addon would do.
local ST = c.TwichUI.Setups
local g = ST.PackByAddon(c.TwichUIDB.setup.received["Pal-Forever"])[1]
assert(ST.ApplyEffect(g) == "replace", "an addon that hasn't loaded counts as replacing")
c.LOADED.Foo = true
assert(ST.ApplyEffect(g) == "new", "loaded with no settings: new")
c.FooDB = {scale = 1}
assert(ST.ApplyEffect(g) == "replace", "loaded with settings: replaces")
assert(ST.ApplyEffect({state = "missing", tables = {}}) == "missing")
W:Show("received")
-- Backup export / import panel
local pt = c.TwichUI.Restore.AddImported({name = "Smoke", created = 1, tables = {FooDB = {owner = "Foo", data = {a = 1}}}})
W:Show("backups"); W:ExportBackup(pt)
for _ = 1, 50 do FlushTimers() end
local tp = c.TwichUIBackupTransfer
assert(tp.edit:GetText():find("^TUIBK2:"), "export string shown")
local str = tp.edit:GetText()
W:ImportBackup(); assert(tp.edit:GetText() == "" and tp.PastedText() == nil, "buffer cleared between uses")
-- a paste arrives as one OnChar per character and lands as one string a frame later
for ch in str:gmatch(".") do tp.line.scripts.OnChar(tp.line, ch) end
assert(tp.PastedText() == nil, "still collecting")
tp.line.scripts.OnUpdate(tp.line); tp.line.scripts.OnUpdate(tp.line)
assert(tp.PastedText() == str, "whole paste captured"); tp.check.scripts.OnClick(tp.check)
for _ = 1, 50 do FlushTimers() end
assert(tp.result and tp.result.blocked, "repeat is blocked in the preview")
c.TwichUI.Restore:Delete(pt.id)
tp.check.scripts.OnClick(tp.check)
for _ = 1, 50 do FlushTimers() end
assert(tp.result and not tp.result.blocked)
tp.importBtn.scripts.OnClick(tp.importBtn)
assert(#c.TwichUI.Restore.List() == 1 and not c.reloaded, "imported, not applied")
-- Applying a received setup: the question is about the setup that was on screen. If a different copy
-- arrives (or the setup is deleted) while it is open, accepting applies nothing; the same setup applies once.
do
  local function Button(label)
    -- a button's label is its own text, or (Look's buttons) the text of its label font string
    for _, o in ipairs(made) do
      local t = rawget(o, "text")
      if type(t) == "table" then t = rawget(t, "text") end
      if t == label and o.scripts and o.scripts.OnClick then return o end
    end
    error("no button " .. label)
  end
  W:Show("received")
  local pack = c.TwichUIDB.setup.received["Pal-Forever"]
  local apply = Button("Apply to this character")
  apply.scripts.OnClick(apply)
  assert(c.StaticPopupDialogs.TWICHUI_APPLY and c.lastPopup:find("Pal", 1, true) and c.lastPopup:find("Your UI reloads", 1, true), "it names whose setup: " .. tostring(c.lastPopup))
  local dialog = c.StaticPopupDialogs.TWICHUI_APPLY
  dialog.OnCancel(nil, nil, "clicked"); dialog.OnAccept()
  assert(not c.TwichUIDB.setup.pending and not c.reloaded, "cancelled: nothing queued, no reload")
  apply.scripts.OnClick(apply)
  pack.created = pack.created + 100                      -- a newer copy arrived meanwhile
  c.StaticPopupDialogs.TWICHUI_APPLY.OnAccept()
  assert(not c.TwichUIDB.setup.pending and not c.reloaded, "a different setup than the one reviewed is not applied")
  apply.scripts.OnClick(apply)
  c.TwichUIDB.setup.received["Pal-Forever"] = nil         -- or it was deleted
  c.StaticPopupDialogs.TWICHUI_APPLY.OnAccept()
  assert(not c.TwichUIDB.setup.pending and not c.reloaded, "a deleted setup is not applied")
  c.TwichUIDB.setup.received["Pal-Forever"] = pack
  W:Show("received")
  apply.scripts.OnClick(apply)
  local accept = c.StaticPopupDialogs.TWICHUI_APPLY.OnAccept
  accept(); accept()
  assert(c.TwichUIDB.setup.pending and c.TwichUIDB.setup.pending.mode == "apply" and c.reloaded, "the same setup applies")
  c.TwichUIDB.setup.pending, c.reloaded = nil, false
end
-- EllesmereUI profile sharing: the profile picker and the import review open and work without and with EllesmereUI.
local ES = c.TwichUI.Ellesmere
W:Show("share"); W:ShowEuiShare()
assert(c.TwichUIEuiShare.list.empty:GetText():find("isn't installed"), "picker explains a missing EllesmereUI")
local euiDB = { activeProfile = "Mine", profileOrder = { "Mine", "Raid" }, specProfiles = {}, profiles = { Mine = { addons = {} }, Raid = { addons = {} } } }
local imports = 0
c.EllesmereUI = { IS_FOREVER = true,
  GetProfileList = function() return euiDB.profileOrder, euiDB.profiles end, GetActiveProfileName = function() return euiDB.activeProfile end,
  ExportProfile = function() return "!EUI_smoke0000" end,
  DecodeImportString = function() return { version = 3, type = "full", data = { addons = { EllesmereUIActionBars = { a = 1 } } } } end,
  ImportProfile = function(_, name) imports = imports + 1; euiDB.profiles[name] = { addons = {} }; table.insert(euiDB.profileOrder, 1, name); euiDB.activeProfile = name; return true end,
}
W:Show("share"); W:ShowEuiShare()
assert(#c.TwichUIEuiShare.list.rows >= 3, "picker lists the profiles")
ES.Choose("Raid"); W:Refresh()
c.TwichUIDB.setup.received["Pal-Forever"].eui = { id = "7", name = "Raid", str = "!EUI_smoke0000" }
W:Show("received")
local src = c.TwichUI.Setups.Sources()[1]
W:ShowEuiImport(src)
local ip = c.TwichUIEuiImport
assert(ip.body:GetText():find("Raid %(Pal%)"), "review names the destination profile")
assert(ip.body:GetText():find("Mine"), "review names the profile that stays")
ip.go.scripts.OnClick(ip.go)
c.StaticPopupDialogs.TWICHUI_EUI_IMPORT.OnAccept()
assert(imports == 1 and c.reloaded, "confirmed import runs once and reloads")
assert(euiDB.profiles.Mine and euiDB.profiles.Raid and euiDB.profiles["Raid (Pal)"], "added next to the existing profiles")
print("UI SMOKE OK")
