-- TwichUI: profiles
-- Named sets of TwichUI's options. Any character on the account can use any of them; each character remembers
-- its own choice; characters that choose the same profile share it, on purpose. docs/profiles.md has the
-- design, which saved fields belong to a profile, and the checks still to make in the game.
--
-- Where things are (TwichUIDB from schema 2; Persist.lua checks the shape when it loads):
--   modules, ui, gear    the profile in use, where every feature and the settings window already read and write.
--                        They stay the same tables all session, so changing profile changes what is in them,
--                        never which tables they are, and nothing holding on to one sees another profile's.
--   profiles[name]       every other profile, a copy of its own: { modules = {}, ui = {}, gear = {} }
--   profileState         { live = the profile modules, ui and gear hold, newCharacters = the one a character
--                        without a choice of its own uses }
--   profileKeys[char]    "Name - Realm" = the profile that character uses
--
-- Never part of a profile, and never changed by anything here: the account-wide entries in ACCOUNT below, the
-- gear entries not in GEAR, and the rest of TwichUIDB (map pins and kept pins, the party pin session, sharing
-- records and the sending method, the welcome marker, the first-install setup record), and the other saved variables (the Journey Chronicle,
-- backups, Undo copies, your saved setup). Other addons' settings, RestedXP's included, are
-- never touched by a profile change: TwichUI's own options for them are.
--
-- What changes the options in use (a switch, Copy settings from, Reset) is refused in combat, checked here
-- when it runs, not only by the settings window. It is done as one step: every copy is made first, then plain
-- assignments put it in place, then each feature is told once (Apply). Nothing waits for later but what
-- always does: a switch whose feature needs a reload asks for one, as it does when clicked.

local R = TwichUI
local P = R.Persist
local PF = {}
R.Profiles = PF

-- Account-wide entries inside the profile groups: left where they are by every profile operation.
PF.ACCOUNT = {
    modules = {
        restedxpSkin = true,      -- turning it on or off chooses RestedXP's own theme (a RestedXP setting)
    },
    ui = {
        showAdvanced = true,      -- removed (Persist.lua deletes it on load): kept out of profiles so an old copy never travels in one
        easyFishingClient = true, -- removed with Easy Fishing (Persist.lua deletes it on load): kept out of profiles for the same reason
        reduceSettingsMotion = true, -- how the settings window itself moves: no fades
        uiFeedbackEnabled = true, -- interface audio is an account accessibility/preference choice
        uiFeedbackVolume = true,
        uiFeedbackSelect = true,
        uiFeedbackWindow = true,
        uiFeedbackConfirm = true,
        uiFeedbackCancel = true,
        uiFeedbackWarning = true,
        settingsWindow = true,    -- where the settings window sits
        restedxpSkinState = true, -- the RestedXP theme to go back to: a record of RestedXP's setting, not a choice
        mageSell = true,          -- the never-sell list: a protection, which no profile change may lift
        guideWaypoint = true,     -- the waypoint each character placed: a record per character
        guideAuto = true,         -- whether each character's RestedXP guide was hidden by TwichUI: a record per character
        guideTracker = true,      -- the quest tracker Visibility each profile had before the guide set it to Mouseover: a record, not a choice
        restockAck = true,        -- your confirmation that vendor restocking may buy without asking: no profile change may give it
        flightAck = true,         -- automatic-flight consent belongs to this account, never to a copied/switched profile
        mapToolsIntro = true,     -- that the map tool bar's once-only note was seen: a record, not a choice
        navTravel = true,         -- each character's Hearthstone bind point, for navigation: a record per character
        cozyBagOffer = true,      -- each character's Cozy Sleeping Bag offer record (card shown, button hidden, bag got): a record per character
        barGlowsMemory = true,    -- the aspect, seal, tracking or weapon buff each character used last, and the blessing it gave each class: a record per character
    },
}
-- The gear entries that are a profile's. The rest stay account-wide: stat weights and priorities are kept
-- per class and talent tree, and the tree choice per character.
PF.GEAR = { glancePossible = true, futureLevels = true, reveal = true, strictness = true, bagStyle = true }

local GROUPS = { "modules", "ui", "gear" }

local function InProfile(group, key)
    if group == "gear" then return PF.GEAR[key] == true end
    return not PF.ACCOUNT[group][key]
end

local function PlainKey(k) local t = type(k) return t == "string" or t == "number" end
local function PlainValue(v) local t = type(v) return t == "string" or t == "number" or t == "boolean" or t == "table" end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local available, why = false, "loading"   -- why: "loading", "future", "failed", "damaged", "no-character"
local me                                  -- "Name - Realm", once known
local missing                             -- the name of a chosen profile that was gone at login, to tell once
local generation = 0                      -- bumped by every profile change (for callbacks that must not run stale)
local identityReason, selectionHold, recoveryPlan, recoverySerial = nil, nil, nil, 0
local importToken
local recoveryHoldReason

local function Store()
    local db = TwichUIDB
    if type(db) ~= "table" then return nil end
    local state, profiles, keys = db.profileState, db.profiles, db.profileKeys
    if type(state) == "table" and type(profiles) == "table" and type(keys) == "table" and type(state.live) == "string" then
        return db, state, profiles, keys
    end
end

-- Whether a usable profile has this exact name.
local function SupportedProfile(data)
    if type(data)~="table" then return false end
    for key in pairs(data) do
        if key~="modules" and key~="ui" and key~="gear" then return false end
    end
    for _,group in ipairs(GROUPS) do
        if data[group]~=nil and type(data[group])~="table" then return false end
    end
    return true
end
local function Exists(name)
    local _, state, profiles = Store()
    if not state or type(name) ~= "string" then return false end
    if name == state.live then return true end
    return SupportedProfile(profiles[name]) and P.ProfileName(name) == name
end

-- Whether a profile has this name, in any case ("raid" and "Raid" are the same name). except: a name to
-- leave out (the profile being renamed).
local function Taken(name, except)
    local lower = name:lower()
    local _,state,profiles=Store()
    if not state then return true end
    if state.live~=except and state.live:lower()==lower then return true end
    -- Unreadable and unsupported entries are evidence, not free names.
    for other in pairs(profiles) do
        if type(other)=="string" and other~=except and other:lower()==lower then return true end
    end
    return false
end
PF.NameTaken=Taken

local function IdentityText(value)
    return not (issecretvalue and issecretvalue(value)) and type(value)=="string" and value~=""
        and #value<=160 and not value:find("[%c|]") and value~=UNKNOWNOBJECT
end
local function Identity()
    local name=UnitName and UnitName("player")
    local realm=GetRealmName and GetRealmName()
    -- Forever has surnames: UnitFullName's second result is not realm
    -- evidence. With no realm API value, use only a verified GUID binding.
    local guid=UnitGUID and UnitGUID("player")
    return IdentityText(name) and name or nil,IdentityText(realm) and realm or nil,
        IdentityText(guid) and guid or nil
end
-- Workshop's existing character record is corroborating ownership evidence
-- only when the exact stable player GUID is recorded for one legacy key.
-- Names, surnames and the live configuration are not evidence.
local function ValidPlayerGUID(guid)
    return IdentityText(guid) and guid:match("^Player%-%d+%-%x+$")~=nil
end
local function WorkshopAssociation(guid,name)
    if not ValidPlayerGUID(guid) then return nil end
    local db, _, _, keys=Store()
    local ws=db and db.workshop
    if type(ws)~="table" or ws.v~=1 or type(ws.chars)~="table" then return nil end
    local found,count,foreign=nil,0,false
    for key,record in pairs(ws.chars) do
        count=count+1
        if count>512 then return nil,"limit" end
        local owner=type(record)=="table" and record.guid
        if ValidPlayerGUID(owner) then
            if owner==guid then
                if found or not IdentityText(key) then return nil,"identity-conflict" end
                found=key
            elseif IdentityText(key) and name and (key==name or key:sub(1,#name+3)==name.." - ") then
                foreign=true
            end
        end
    end
    if not found then return nil,foreign and "identity-conflict" or nil end
    local profile=keys[found]
    if not Exists(profile) then return nil,"assignment-missing" end
    local V=R.ProfileRecovery
    if not V or not V.CanBind then return nil,"recovery-unavailable" end
    local ok,reason=V.CanBind(guid,found,profile)
    if not ok then return nil,reason end
    return found,nil,profile
end

local function CharacterKey()
    local name,realm,guid=Identity()
    if not name then identityReason="no-character";return nil end
    local V=R.ProfileRecovery
    local binding=guid and V and V.Binding(guid)
    local _,state,_,keys=Store()
    -- A verified GUID wins over display names and historical server labels.
    if binding then
        if Exists(binding.profile) and keys and keys[binding.key]==binding.profile then
            identityReason=nil;return binding.key
        end
        identityReason="assignment-missing";return nil
    end
    if realm then
        local key=name.." - "..realm
        if guid and V and V.CanBind and state then
            local ok,code=V.CanBind(guid,key,keys[key] or state.newCharacters)
            if not ok and code=="conflict" then identityReason="identity-conflict";return nil end
        end
        if binding and binding.key~=key and keys and keys[key] and keys[key]~=binding.profile then
            identityReason="identity-conflict";return nil
        end
        identityReason=nil;return key
    end
    if guid and V and state then
        local legacy,reason=WorkshopAssociation(guid,name)
        if legacy then identityReason=nil;return legacy end
        if reason then identityReason=reason;return nil end
        local chosen
        for key,profile in pairs(keys) do
            if type(key)=="string" and (key==name or key:sub(1,#name+3)==name.." - ") then
                local owns,reason=V.CanBind(guid,key,profile)
                if not owns and reason=="conflict" then identityReason="identity-conflict";return nil end
                if not Exists(profile) or (chosen and chosen~=profile) then identityReason="assignment-missing";return nil end
                chosen=profile
            end
        end
        if V.CanBind(guid,name,chosen or state.newCharacters) then identityReason=nil;return name end
    end
    -- Names, the globally live profile and alphabetic order do not establish
    -- cross-realm identity. Preserve every old association until resolved.
    identityReason="identity";return nil
end

---------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------
-- Whether profiles can be used this session; when not, a reason code (see PF.Explain).
function PF.Available() return available, why end
-- A readable original configuration is held awaiting safe association.
-- Schema failures/newer files require diagnosis before profile recovery.
function PF.NeedsRecovery()
    if available or not selectionHold then return false,why end
    local _,state,profiles=Store()
    if not state or profiles[state.live]~=nil then return false,why end
    return true,recoveryHoldReason or why
end

-- Read-only summary for the recovery guide. The held profile is the original
-- configuration, not evidence that it belongs to the current character.
function PF.RecoveryDetails()
    local needed, reason = PF.NeedsRecovery()
    if not needed then return nil end
    local _, state = Store()
    return { preserved = state.live, reason = reason }
end

-- The profile this character uses (nil until it is known).
function PF.Current()
    local _, state = Store()
    return available and state and state.live or nil
end

-- This character, as profiles know it: "Name - Realm".
function PF.Character() return me end

-- Whether a stored "Name - Realm" means whoever is playing. A character can have been saved under another server
-- label than the one it is known by now: the live label counts, and so does a same-named label that this character's
-- profile is assigned to and no other character's GUID holds. Nothing stored is changed.
function PF.IsThisCharacter(key)
    if not IdentityText(key) then return false end
    if key==me then return true end
    local name,realm,guid=Identity()
    if not name then return false end
    if realm and key==name.." - "..realm then return true end
    if key~=name and key:sub(1,#name+3)~=name.." - " then return false end
    local _,state,_,keys=Store()
    if not state or not keys or keys[key]~=state.live then return false end
    local V=R.ProfileRecovery
    if guid and V and V.CanBind then
        local _,reason=V.CanBind(guid,key,keys[key])
        if reason=="conflict" then return false end
    end
    return true
end

-- The stored association is an identity, not a player-facing label. Keep the
-- actual key for every lookup, including historical Forever server labels.
function PF.CharacterDisplayName(identity)
    if not IdentityText(identity) then return "Unknown character" end
    local name = identity:match("^(.-)%s+%-%s+") or identity:match("^([^%s%-]+)%-[^%s]+$") or identity
    return name ~= "" and name or "Unknown character"
end

-- Every usable profile name, sorted without regard to case.
function PF.List()
    local _, state, profiles = Store()
    if not state then return {} end
    local list = { state.live }
    for name, data in pairs(profiles) do
        if SupportedProfile(data) and P.ProfileName(name) == name and name ~= state.live then list[#list + 1] = name end
    end
    table.sort(list, function(a, b)
        local la, lb = a:lower(), b:lower()
        if la ~= lb then return la < lb end
        return a < b
    end)
    return list
end

PF.Exists = Exists

-- The characters whose choice is name, sorted; this character left out when othersOnly.
function PF.UsedBy(name, othersOnly)
    local _, _, _, keys = Store()
    local list = {}
    if not keys then return list end
    for char, chosen in pairs(keys) do
        if type(char)=="string" and chosen == name and not (othersOnly and char == me) then list[#list + 1] = char end
    end
    table.sort(list)
    return list
end

-- The profile a character with no choice of its own starts with.
function PF.NewCharacterProfile()
    local _, state = Store()
    return state and state.newCharacters
end

-- Read only, for /tui diagnostics: counts, never names.
function PF.Snapshot()
    local _, state = Store()
    local current = PF.Current()
    return {
        available = available, reason = why, profiles = state and #PF.List() or 0,
        sharedWith = current and #PF.UsedBy(current, true) or 0, generation = generation,
    }
end

---------------------------------------------------------------------------
-- Copies. Each one shares no table with what it was made from: a profile is never another's, the defaults'
-- or the live tables' alias.
---------------------------------------------------------------------------
-- What the live tables hold of the profile in use.
local function Extract()
    local db = TwichUIDB
    local out = {}
    for _, group in ipairs(GROUPS) do
        local copy, src = {}, db[group]
        if type(src) == "table" then
            for k, v in pairs(src) do
                if PlainKey(k) and PlainValue(v) and InProfile(group, k) then copy[k] = P.DeepCopy(v) end
            end
        end
        out[group] = copy
    end
    return out
end

-- What the live tables will hold for a stored profile (or for nil: a new one). What it leaves out takes its
-- default, as for a new installation.
local function Prepare(data)
    local out = {}
    for _, group in ipairs(GROUPS) do
        local copy = {}
        local src = type(data) == "table" and type(data[group]) == "table" and data[group] or nil
        if src then
            for k, v in pairs(src) do
                if PlainKey(k) and PlainValue(v) and InProfile(group, k) then copy[k] = P.DeepCopy(v) end
            end
        end
        out[group] = copy
    end
    for k, v in pairs(R.DEFAULT_MODULES or {}) do
        if InProfile("modules", k) and type(out.modules[k]) ~= "boolean" then out.modules[k] = v end
    end
    local gearDefaults = R.GearPrefs and R.GearPrefs.DEFAULTS
    for k, v in pairs(gearDefaults or {}) do
        if InProfile("gear", k) and out.gear[k] == nil then out.gear[k] = v end
    end
    return out
end

-- Puts a prepared profile into the live tables, in place. Plain assignments only; account-wide entries stay.
local function Commit(incoming)
    local db = TwichUIDB
    for _, group in ipairs(GROUPS) do
        if type(db[group]) ~= "table" then db[group] = {} end
        local live = db[group]
        for k in pairs(live) do
            if InProfile(group, k) then live[k] = nil end
        end
        for k, v in pairs(incoming[group]) do live[k] = v end
    end
end

local function RecoveryData(data)
    local out={};for key,value in pairs(data) do out[key]=value end
    -- Older partial profile records omit empty groups. Add only those missing
    -- containers; retain every existing field and let recovery reject unsafe data.
    for _,group in ipairs(GROUPS) do if out[group]==nil then out[group]={} end end
    return out
end
local function Protect(kind, name, data)
    local V=R.ProfileRecovery
    if not V then return false,"recovery-unavailable" end
    local _,state=Store()
    return V.Capture(kind,name or (state and state.live),RecoveryData(data or Extract()),
        {key=me,previous=state and state.live})
end

local function BindCurrent()
    local _,_,guid=Identity()
    if guid and me and R.ProfileRecovery then
        R.ProfileRecovery.Bind(guid,me,PF.Current())
    end
end

local function HoldSelection()
    if selectionHold then return end
    selectionHold=Extract()
    local ok,code=Protect("identity-pending",nil,selectionHold)
    recoveryHoldReason=not ok and code or nil
end
local function ReleaseSelection()
    if not selectionHold then return false end
    Commit(selectionHold);selectionHold=nil;return true
end
PF.BeforeSave=ReleaseSelection

local function Equal(a,b,seen)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    seen=seen or {};if seen[a]==b then return true end;seen[a]=b
    for k,v in pairs(a) do if not Equal(v,b[k],seen) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end

-- This character moves to another stored profile: the one in use is stored, the other one is put in place.
local function Swap(target)
    local _, state, profiles, keys = Store()
    local outgoing = Extract()
    local incoming = Prepare(profiles[target])
    profiles[target] = nil
    profiles[state.live] = outgoing
    Commit(incoming)
    state.live = target
    keys[me] = target
end

---------------------------------------------------------------------------
-- Telling the addon. Each feature registers what a profile change means for it, once, in one of three
-- phases, after the on/off switches have been settled through the options:
--   look    colors, fonts, textures and the like of what is drawn
--   layout  sizes and places
--   views   texts and windows that show settings
-- fn reads the settings as they are now; it must not change one.
---------------------------------------------------------------------------
local PHASES = { "look", "layout", "views" }
local appliers = { look = {}, layout = {}, views = {} }
local registered = {}
local listeners = {}

function PF.OnApply(phase, name, fn)
    assert(appliers[phase], "a profile phase: look, layout or views")
    if registered[name] then return end
    registered[name] = true
    local list = appliers[phase]
    list[#list + 1] = { name = name, fn = fn }
end

-- fn(kind) after anything about profiles changed (their list, names, which one is in use), for what shows them.
function PF.OnChange(fn) listeners[#listeners + 1] = fn end

local function Changed(kind)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, kind)
        if not ok then R.Fault("profiles view", err) end
    end
end

-- Every feature follows the options now in place. Returns the names of the parts that failed (each one was
-- reported to the error handler); the others were still told.
local function Apply()
    generation = generation + 1
    local failed = {}
    for _, key in ipairs(R.Switches.Sync()) do failed[#failed + 1] = "switch " .. key end
    for _, phase in ipairs(PHASES) do
        for _, entry in ipairs(appliers[phase]) do
            local ok, err = pcall(entry.fn)
            if not ok then
                failed[#failed + 1] = entry.name
                R.Fault("profile " .. entry.name, err)
            end
        end
    end
    -- an open settings window shows the new values (one that was never opened has nothing to redraw)
    local UI = R.SettingsUI
    if UI and UI.RefreshValues then
        local ok, err = pcall(UI.RefreshValues)
        if not ok then R.Fault("profile settings window", err) end
    end
    return failed
end

local function Finish(kind)
    local failed = Apply()
    local info = { failed = failed, reload = R.Switches.ReloadPending() }
    if #failed > 0 and R.Life then R.Life.Note("profile-apply-failed") end
    if R.ProfileRecovery then R.ProfileRecovery.Record(kind,{profile=PF.Current(),key=me,
        code=#failed>0 and "apply-failed" or "applied"}) end
    BindCurrent()
    Changed(kind)
    return true, kind, info
end

-- Every feature follows the options now in place, after something other than a profile operation changed
-- them as a whole (importing a shared configuration: setup/TwichConfig.lua). The same steps as a profile
-- change; the caller has already written the values, in place, with plain assignments.
-- Returns true, kind, { failed, reload }.
function PF.Refresh(kind)
    return Finish(kind or "refresh")
end

---------------------------------------------------------------------------
-- Operations. Each returns true, what was done, { failed, reload }, or false and a reason code (PF.Explain).
---------------------------------------------------------------------------
local function Guard(changesOptions,allowImport)
    if not available then return false, why end
    local _,state,profiles=Store()
    if not state or profiles[state.live]~=nil then return false,"damaged" end
    if importToken and not allowImport then return false,"busy" end
    if changesOptions and InCombatLockdown and InCombatLockdown() then return false, "combat" end
    return true
end

-- An import may briefly duplicate the current profile. The importing service
-- owns its exact settings rollback; this token owns only profile bookkeeping.
function PF.BeginImport()
    local ok,code=Guard(true);if not ok then return nil,code end
    if importToken then return nil,"busy" end
    local saved,reason=Protect("import");if not saved then return nil,reason end
    local _,state,profiles,keys=Store()
    local refs={};for k,v in pairs(profiles) do refs[k]=v end
    importToken={state=P.DeepCopy(state),profiles=refs,keys=P.DeepCopy(keys),me=me,generation=generation}
    return importToken
end
function PF.RollbackImport(token,restoreConfig)
    if token~=importToken or me~=token.me or generation<token.generation or generation>token.generation+1 then
        return false,"stale-import"
    end
    local _,state,profiles,keys=Store();if not state then return false,"damaged" end
    if generation==token.generation+1 and (state.live~=token.duplicate or keys[me]~=state.live or profiles[token.state.live]==nil) then return false,"stale-import" end
    if restoreConfig then local ok,err=pcall(restoreConfig);if not ok then return false,"rollback-failed" end end
    for k in pairs(state) do state[k]=nil end;for k,v in pairs(token.state) do state[k]=v end
    for k in pairs(profiles) do profiles[k]=nil end;for k,v in pairs(token.profiles) do profiles[k]=v end
    for k in pairs(keys) do keys[k]=nil end;for k,v in pairs(token.keys) do keys[k]=v end
    if token.duplicate then generation=generation+1 end
    BindCurrent()
    Changed("import-rollback")
    return true
end
function PF.EndImport(token) if token==importToken then importToken=nil end end

-- A name for a new or renamed profile: trimmed, checked, and not one already in use (in any case).
local function NewName(raw, except)
    local name, reason = P.ProfileName(raw)
    if not name then return nil, reason end
    if Taken(name, except) then return nil, "taken" end
    return name
end

-- This character uses another profile.
function PF.Switch(name)
    local ok, code = Guard(true)
    if not ok then return false, code end
    if not Exists(name) then return false, "not-found" end
    if name == PF.Current() then return false, "same" end
    local saved,reason=Protect("switch");if not saved then return false,reason end
    Swap(name)
    return Finish("switch")
end

-- A new profile with the default options; this character uses it.
function PF.Create(raw)
    local ok, code = Guard(true)
    if not ok then return false, code end
    local name, reason = NewName(raw)
    if not name then return false, reason end
    local saved,code=Protect("create");if not saved then return false,code end
    local _, state, profiles, keys = Store()
    local outgoing = Extract()
    local incoming = Prepare(nil)
    profiles[state.live] = outgoing
    Commit(incoming)
    state.live = name
    keys[me] = name
    return Finish("create")
end

-- A new, independent copy of the profile in use; this character uses it. No option changes, so nothing is
-- applied: the one being left is stored as a copy and the live tables keep their values under the new name.
function PF.Duplicate(raw)
    local ok, code = Guard(true,true)
    if not ok then return false, code end
    local name, reason = NewName(raw)
    if not name then return false, reason end
    if importToken and importToken.duplicate then return false,"busy" end
    if not importToken then local saved,code=Protect("duplicate");if not saved then return false,code end end
    local _, state, profiles, keys = Store()
    profiles[state.live] = Extract()
    state.live = name
    keys[me] = name
    if importToken then importToken.duplicate=name end
    generation = generation + 1
    BindCurrent()
    Changed("duplicate")
    return true, "duplicate", { failed = {}, reload = false }
end

-- The profile in use takes a copy of another's options and keeps its own name (and its other users).
function PF.CopyFrom(source)
    local ok, code = Guard(true)
    if not ok then return false, code end
    if not Exists(source) then return false, "not-found" end
    if source == PF.Current() then return false, "same" end
    local saved,reason=Protect("copy");if not saved then return false,reason end
    local _, _, profiles = Store()
    Commit(Prepare(profiles[source]))
    return Finish("copy")
end

-- The profile in use goes back to the default options.
function PF.Reset()
    local ok, code = Guard(true)
    if not ok then return false, code end
    local saved,reason=Protect("reset");if not saved then return false,reason end
    Commit(Prepare(nil))
    return Finish("reset")
end

-- A new name for a profile. Every character's choice, and the one for new characters, follow it. Changes no
-- option, so it is allowed in combat.
function PF.Rename(old, raw)
    local ok, code = Guard(false)
    if not ok then return false, code end
    if not Exists(old) then return false, "not-found" end
    local name, reason = NewName(raw, old)
    if not name then return false, reason end
    if name == old then return false, "unchanged" end
    local _, state, profiles, keys = Store()
    local saved,code=Protect("rename",old,old==state.live and Extract() or profiles[old])
    if not saved then return false,code end
    if old == state.live then
        state.live = name
    else
        profiles[name] = profiles[old]
        profiles[old] = nil
    end
    if state.newCharacters == old then state.newCharacters = name end
    for char, chosen in pairs(keys) do
        if chosen == old then keys[char] = name end
    end
    if R.ProfileRecovery then R.ProfileRecovery.RenameHints(old,name) end
    Changed("rename")
    return true, "rename", { name = name }
end

-- Removes a profile no one uses. Refused for the one in use, the one new characters start with, and one any
-- character has chosen (third value: those characters). Changes no option, so it is allowed in combat.
function PF.Delete(name)
    local ok, code = Guard(false)
    if not ok then return false, code end
    if not Exists(name) then return false, "not-found" end
    local _, state, profiles = Store()
    if name == state.live then return false, "current" end
    if name == state.newCharacters then return false, "new-characters" end
    local users = PF.UsedBy(name)
    if #users > 0 then return false, "in-use", users end
    local saved,code=Protect("delete",name,profiles[name]);if not saved then return false,code end
    profiles[name] = nil
    Changed("delete")
    return true, "delete"
end

-- Chooses the profile that a character with no choice of its own starts with. Changes no option and no
-- character's choice, so it is allowed in combat.
function PF.SetNewCharacterProfile(name)
    local ok, code = Guard(false)
    if not ok then return false, code end
    if not Exists(name) then return false, "not-found" end
    local _, state = Store()
    if state.newCharacters == name then return false, "unchanged" end
    state.newCharacters = name
    Changed("default")
    return true, "default", { name = name }
end

-- Forgets which profile another character chose, so that a profile only it used can be deleted. The
-- character then starts with the profile new characters use, as one with no choice does. Refused for this
-- character (its choice is the profile in use), and for a name that isn't a recorded choice. Changes no
-- option, so it is allowed in combat. Used by the Saved Data Explorer's advanced cleanup.
function PF.Forget(char)
    local ok, code = Guard(false)
    if not ok then return false, code end
    local _, state, profiles, keys = Store()
    if type(char) ~= "string" or keys[char] == nil then return false, "not-found" end
    if char == me then return false, "this-character" end
    local V=R.ProfileRecovery
    if not V then return false,"recovery-unavailable" end
    local chosen=keys[char]
    local payload=chosen==state.live and Extract() or (Exists(chosen) and profiles[chosen] or Extract())
    local saved,reason=V.Capture("forget",Exists(chosen) and chosen or state.live,RecoveryData(payload),
        {key=char,previous=type(chosen)=="string" and chosen or "unreadable"})
    if not saved then return false,reason end
    local retired,code=V.ForgetHints(char);if not retired then return false,code end
    keys[char] = nil
    Changed("forget")
    return true, "forget"
end

---------------------------------------------------------------------------
-- Words for the codes above, for chat and the options page.
---------------------------------------------------------------------------
local EXPLAIN = {
    identity = "The client has not supplied a reliable character identity. Existing assignments are preserved.",
    ["identity-conflict"] = "Character identities conflict. Existing assignments are preserved; inspect diagnostics before recovery.",
    ["missing-profile"] = "The assigned profile is missing. Its assignment was preserved; inspect recovery copies before choosing another.",
    ["assignment-missing"] = "An older character assignment needs confirmation. Choose the profile you recognize.",
    ["recovery-unavailable"] = "Recovery is unavailable; profile changes are blocked to preserve settings.",
    ["stale-recovery"] = "The recovery preview changed. Create a fresh preview before confirming.",
    limit = "The recovery copy would exceed its safety budget. No profile was changed.",
    unsafe = "The recovery copy or character association could not be validated. No profile was changed.",
    conflict = "This character key belongs to a different verified character. No profile was changed.",
    combat = "Profile changes are unavailable during combat.",
    loading = "Profiles aren't ready yet. Try again in a moment.",
    future = "Profiles aren't available this session: your saved settings were made by a newer TwichUI.",
    failed = "Profiles aren't available this session: TwichUI couldn't upgrade its saved settings. It will try again next time.",
    damaged = "Profiles aren't available this session: their saved data couldn't be read.",
    ["no-character"] = "Profiles aren't available this session: the game didn't say which character this is.",
    empty = "Type a name for the profile.",
    long = ("Profile names can be up to %d characters."):format(P.PROFILE_NAME_MAX),
    characters = "Profile names can't contain | or control characters.",
    taken = "There is already a profile with that name.",
    ["not-found"] = "That profile doesn't exist any more.",
    same = "This character is already using that profile.",
    unchanged = "That is already its name.",
    current = "The profile you are using can't be deleted. Switch to another one first.",
    ["new-characters"] = "New characters start with this profile, so it can't be deleted.",
    ["in-use"] = "Another character uses this profile, so it can't be deleted.",
    ["this-character"] = "This character's choice is the profile in use. Switch profile instead.",
}

function PF.Explain(code, users)
    if code == "in-use" and type(users) == "table" and #users > 0 then
        local shown = {}
        for i = 1, math.min(#users, 5) do shown[i] = PF.CharacterDisplayName(users[i]) end
        local more = #users > 5 and (" and %d more"):format(#users - 5) or ""
        return ("It can't be deleted while %s use%s it. Switch %s to another profile first."):format(
            table.concat(shown, ", ") .. more, #users == 1 and "s" or "", #users == 1 and "that character" or "those characters")
    end
    return EXPLAIN[code] or "That couldn't be done."
end

---------------------------------------------------------------------------
-- Choosing this character's profile when the saved variables load
---------------------------------------------------------------------------
-- The profile this character should use: its own choice, or (none yet, or gone) the one for new characters.
local function Choice()
    local _, state, profiles, keys = Store()
    if profiles[state.live]~=nil then return nil,"damaged" end
    local chosen = keys[me]
    if chosen ~= nil and not Exists(chosen) then
        if missing~=chosen then P.Repair("profile-selection-missing") end
        missing = chosen
        return nil,"missing-profile"
    end
    if chosen then return chosen end
    local name,_,guid=Identity()
    local binding=guid and R.ProfileRecovery and R.ProfileRecovery.Binding(guid)
    if binding then
        if Exists(binding.profile) and keys[binding.key]==binding.profile then return binding.profile end
        return nil,"assignment-missing"
    end
    if me==name then
        local target
        for key,profile in pairs(keys) do
            if type(key)=="string" and key:sub(1,#name+3)==name.." - " then
                if not Exists(profile) or (target and target~=profile) then return nil,"assignment-missing" end
                target=profile
            end
        end
        if target then return target end
    end
    for key in pairs(keys) do
        if type(key)=="string" and name and key~=me and (key==name or key:sub(1,#name+3)==name.." - ") then
            return nil,"assignment-missing"
        end
    end
    if not Exists(state.newCharacters) then return nil,"missing-profile" end
    return state.newCharacters
end

local SelectLate, OnLogin
local announcedRecovery

local function NotifyRecovery()
    local needed,reason=PF.NeedsRecovery()
    if not needed then announcedRecovery=nil;return end
    if announcedRecovery==reason then return end
    announcedRecovery=reason
    Changed("recovery-needed")
end

local function AfterCombat()
    R:Off("PLAYER_REGEN_ENABLED", AfterCombat)
    OnLogin()
end

-- Known only after login (the game didn't say who this is at load): switched like any change, out of combat.
-- Until then the session runs on the profile in use, and profile actions wait ("loading").
function SelectLate()
    local target,reason = Choice()
    if not target then available,why=false,reason;HoldSelection();NotifyRecovery();return false,reason end
    local _, state, _, keys = Store()
    if InCombatLockdown and InCombatLockdown() then
        R:On("PLAYER_REGEN_ENABLED", AfterCombat)   -- one registration, however often this runs
        return false,"combat"
    end
    local switched=target~=state.live
    if switched then
        local ok,code=Protect("login-select",nil,selectionHold);if not ok then available,why=false,code;HoldSelection();NotifyRecovery();return false,code end
    end
    local held=ReleaseSelection()
    if switched then
        Swap(target)
    else keys[me]=target end
    available, why = true, nil
    BindCurrent()
    if held or switched then return Finish("select") end
    Changed("select")
    return true,"select"
end

OnLogin = function()
    if available then return end
    me = CharacterKey()
    if not me then
        why=identityReason or "identity";HoldSelection();NotifyRecovery()
        return
    end
    SelectLate()
end

-- A guided surface may retry after identity becomes available. The login
-- path already tries this before any realm-free name fallback.
function PF.TryAutomaticRecovery()
    if available then return true,"same" end
    if not PF.NeedsRecovery() then return false,why end
    if InCombatLockdown and InCombatLockdown() then return false,"combat" end
    local name,realm,guid=Identity()
    if not name then return false,"identity" end
    local V=R.ProfileRecovery
    local binding=guid and V and V.Binding(guid)
    if binding then
        local _,_,_,keys=Store()
        if not Exists(binding.profile) or keys[binding.key]~=binding.profile then return false,"assignment-missing" end
        me=binding.key
    elseif realm then
        -- If a reliable realm arrived late, retry only an exact existing
        -- association, never a default that happens to be live.
        local key=CharacterKey()
        local _,_,_,keys=Store()
        if not key or not Exists(keys[key]) then return false,identityReason or "assignment-missing" end
        me=key
    else
        local key,reason=WorkshopAssociation(guid,name)
        if not key then return false,reason or recoveryHoldReason or why or "identity" end
        me=key
    end
    return SelectLate()
end

-- Called once by Core.lua as soon as Persist.lua has loaded the saved variables, before any feature starts.
-- Only data moves here: the features read the result when they start, as on any load.
function PF.Load()
    local outcome = P.Report().main.outcome
    if outcome == "future" or outcome == "failed" then why = outcome return end
    if outcome ~= "fresh" and outcome ~= "current" and outcome ~= "migrated" then why = "damaged" return end
    if not Store() then why = "damaged" return end
    R:On("PLAYER_LOGIN",OnLogin)
    R:On("PLAYER_ENTERING_WORLD",OnLogin)
    me = CharacterKey()
    if not me then
        why=identityReason or "identity";HoldSelection()
        return
    end
    local target,reason = Choice()
    if not target then why=reason;HoldSelection();return end
    local _, state, _, keys = Store()
    if InCombatLockdown and InCombatLockdown() then
        why="combat";HoldSelection()
        R:On("PLAYER_REGEN_ENABLED",AfterCombat)
        return
    end
    if target ~= state.live then
        local ok,code=Protect("login-select");if not ok then why=code;HoldSelection();return end
        Swap(target)
    else keys[me]=target end
    available, why = true, nil
    BindCurrent()
end

-- Says once, at login, when this character's profile was gone and it now uses another.
R:On("PLAYER_LOGIN", function()
    if not available then
        return
    end
    if not missing then return end
    local now = PF.Current()
    if now then
        R.Print("this character's profile \"%s\" no longer exists, so it uses \"%s\". Choose another in /tui options (Profiles).", missing, now)
    end
    missing = nil
end)

-- For callbacks that must notice a profile change since they were scheduled.
function PF.Generation() return generation end

-- Preview holds only a session token. Confirmation reassociates the verified
-- character with an existing profile; no existing profile is overwritten.
function PF.PreviewRecovery(name,explicitKey)
    if InCombatLockdown and InCombatLockdown() then return false,"combat" end
    local db,state,profiles,keys=Store()
    local outcome=P.Report().main.outcome
    if not db or (outcome~="current" and outcome~="migrated" and outcome~="fresh") then return false,"damaged" end
    if profiles[state.live]~=nil then return false,"damaged" end
    if not Exists(name) then return false,"not-found" end
    local player,realm,guid=Identity()
    if not player or not guid then return false,"identity" end
    local V=R.ProfileRecovery
    local binding=V and V.Binding(guid)
    local key=realm and (player.." - "..realm) or explicitKey or (binding and binding.key) or (player.." - "..guid)
    if not IdentityText(key) or (realm and explicitKey and explicitKey~=key)
        or (not realm and explicitKey and (not keys[key] or not (key==player or key:sub(1,#player+3)==player.." - "))) then return false,"identity" end
    if V and V.CanBind then local ok,code=V.CanBind(guid,key,name);if not ok then return false,code end end
    local source=selectionHold or Extract()
    local target=name==state.live and source or profiles[name]
    recoverySerial=recoverySerial+1
    recoveryPlan={id=recoverySerial,key=key,name=name,guid=guid,player=player,realm=realm,
        source=P.DeepCopy(source),target=P.DeepCopy(target),keys=P.DeepCopy(keys),state=P.DeepCopy(state),
        binding=V and V.Binding(guid),live=state.live,generation=generation}
    return true,recoverySerial,{profile=name,key=key,sharedWith=#PF.UsedBy(name),operation="reassociate",preserved=state.live,
        sameProfile=name==state.live}
end

function PF.CancelRecovery(token)
    if recoveryPlan and recoveryPlan.id == token then recoveryPlan = nil end
end

function PF.ConfirmRecovery(token)
    local plan=recoveryPlan
    if not plan or token~=plan.id then return false,"stale-recovery" end
    if InCombatLockdown and InCombatLockdown() then return false,"combat" end
    if plan.restore then
        local name,realm,guid=Identity()
        local V=R.ProfileRecovery;local snapshot=V and V.Snapshot(plan.snapshot)
        local db,state,_,keys=Store()
        if name~=plan.player or realm~=plan.realm or guid~=plan.guid or generation~=plan.generation
            or not db or not Equal(state,plan.state) or not Equal(keys,plan.keys)
            or not Equal(V and V.Binding(guid),plan.binding)
            or not Equal(Extract(),plan.source) or not Equal(snapshot,plan.target) or Exists(plan.name) then
            recoveryPlan=nil;return false,"stale-recovery"
        end
        recoveryPlan=nil;return PF.RestoreSnapshot(plan.snapshot,plan.name)
    end
    local db,state,profiles,keys=Store();local name,realm,guid=Identity()
    if not db or profiles[state.live]~=nil or name~=plan.player or realm~=plan.realm or guid~=plan.guid or generation~=plan.generation
        or not Equal(state,plan.state) or not Equal(keys,plan.keys) or not Equal(selectionHold or Extract(),plan.source)
        or not Equal(R.ProfileRecovery and R.ProfileRecovery.Binding(guid),plan.binding)
        or not Equal(plan.name==state.live and (selectionHold or Extract()) or profiles[plan.name],plan.target) then
        recoveryPlan=nil;return false,"stale-recovery"
    end
    local V=R.ProfileRecovery
    if not V then return false,"recovery-unavailable" end
    if V.CanBind then local ok,code=V.CanBind(guid,plan.key,plan.name);if not ok then return false,code end end
    -- Reconnecting the already-preserved profile to a new identity does not
    -- replace profile contents or an existing different assignment. A second
    -- full recovery copy is unnecessary and must not block that operation.
    local associationOnly = selectionHold and plan.name == state.live
        and (keys[plan.key] == nil or keys[plan.key] == plan.name)
    if not associationOnly then
        local ok,code=V.Capture("reassociate",state.live,RecoveryData(selectionHold or plan.source),
            {key=plan.key,previous=keys[plan.key],from=state.live,to=plan.name})
        if not ok then return false,code end
    end
    local bound,reason=V.Bind(guid,plan.key,plan.name)
    if not bound then return false,reason end
    ReleaseSelection()
    me=plan.key
    if plan.name~=state.live then Swap(plan.name) else keys[me]=plan.name end
    available,why=true,nil
    recoveryPlan=nil
    return Finish("reassociate")
end

-- The guided Settings action is an explicit profile choice. Retain the
-- existing preview/confirm staleness and backup checks for each click.
function PF.RecoverProfile(name)
    if not PF.NeedsRecovery() then return false,why or "same" end
    local ok,token=PF.PreviewRecovery(name)
    if not ok then return false,token end
    return PF.ConfirmRecovery(token)
end

function PF.RestoreSnapshot(id,raw)
    local ok,code=Guard(true);if not ok then return false,code end
    local name,reason=NewName(raw);if not name then return false,reason end
    local V=R.ProfileRecovery;local snapshot=V and V.Snapshot(id)
    if not snapshot then return false,"not-found" end
    local saved,why=Protect("restore-snapshot");if not saved then return false,why end
    local _,state,profiles,keys=Store()
    local incoming=Prepare(snapshot.data)
    profiles[state.live]=Extract();Commit(incoming);state.live=name;keys[me]=name
    return Finish("restore-snapshot")
end

function PF.PreviewSnapshot(id,raw)
    local ok,code=Guard(true);if not ok then return false,code end
    local name,reason=NewName(raw);if not name then return false,reason end
    local V=R.ProfileRecovery;local snapshot=V and V.Snapshot(id)
    if not snapshot then return false,"not-found" end
    local player,realm,guid=Identity()
    local _,state,_,keys=Store()
    recoverySerial=recoverySerial+1
    recoveryPlan={id=recoverySerial,restore=true,snapshot=id,name=name,player=player,realm=realm,guid=guid,
        generation=generation,source=Extract(),target=snapshot,state=P.DeepCopy(state),keys=P.DeepCopy(keys),
        binding=V and V.Binding(guid)}
    -- Review exactly the prepared profile that ConfirmRecovery would apply. Return counts
    -- of differing top-level choices only; snapshot data and account preferences stay private.
    local incoming, changes = Prepare(snapshot.data), {}
    for _, group in ipairs(GROUPS) do
        local current, target = recoveryPlan.source[group], incoming[group]
        local count = 0
        for key, value in pairs(current) do
            if not Equal(value, target[key]) then count = count + 1 end
        end
        for key in pairs(target) do
            if current[key] == nil then count = count + 1 end
        end
        changes[group] = count
    end
    return true,recoverySerial,{profile=name,key=me,operation="restore-as-new",changes=changes}
end

local function SafeLabel(value)
    return tostring(value or "unknown"):gsub("[%c]","?"):gsub("|","||"):sub(1,160)
end
local function DiagnosticKeys()
    local _,_,_,keys=Store();local out={}
    for key in pairs(keys or {}) do if type(key)=="string" then out[#out+1]=key end end
    table.sort(out);return out
end

-- Read-only, bounded and anonymous by default. No setting values, character
-- notes, raw errors or GUIDs are included. Names are an explicit local opt-in.
function PF.DiagnosticLines(reveal)
    local db,state,_,keys=Store();local V=R.ProfileRecovery
    local names=PF.List();local labels={};local lines={"Profile diagnostics (read-only)"}
    local get=(C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version=get and get(R.ADDON or "!!!TwichUI","Version") or "unknown"
    lines[#lines+1]="Addon version: "..SafeLabel(version).."; settings schema: "..tostring(P.SCHEMA)
    local report=P.Report().main
    lines[#lines+1]="Load: "..SafeLabel(report.outcome).."; stored schema: "..SafeLabel(report.stored)
    if report.failedStep then lines[#lines+1]="Failed migration step: "..SafeLabel(report.failedStep) end
    local player,realm,guid=Identity()
    lines[#lines+1]="Client identity: name="..(player and "available" or "pending")
        .."; realm="..(realm and "available" or "pending").."; GUID="..(guid and "available" or "pending")
    if reveal then lines[#lines+1]="Client character: "..SafeLabel(player).."; realm: "..SafeLabel(realm) end
    local raw=type(TwichUIDB)=="table" and TwichUIDB or {}
    local recovery=type(raw.profileRecovery)=="table" and raw.profileRecovery or {}
    lines[#lines+1]="Recovery schema: "..SafeLabel(recovery.version or "not initialized")
    for i,name in ipairs(names) do labels[name]=reveal and SafeLabel(name) or ("profile "..i) end
    lines[#lines+1]="Identity: "..(available and "resolved" or SafeLabel(why)).."; edits: "..(available and "available" or "locked")
    lines[#lines+1]="Resolved profile: "..(labels[PF.Current()] or "none").."; preserved live configuration: "..(state and labels[state.live] or "unavailable")
    if reveal then lines[#lines+1]="Current character key: "..SafeLabel(me).." (names included; share privately)" end
    local orphaned=0
    for i,name in ipairs(names) do
        local used=#PF.UsedBy(name)
        local orphan=used==0 and state and name~=state.live and name~=state.newCharacters
        if orphan then orphaned=orphaned+1 end
        if i<=64 then lines[#lines+1]=i..": "..labels[name].."; assignments="..used..(orphan and "; recoverable unassigned profile" or "") end
    end
    lines[#lines+1]="Profiles: "..#names.."; unassigned recovery candidates: "..orphaned
    local keyList=DiagnosticKeys()
    for i=1,math.min(64,#keyList) do
        local key=keyList[i]
        lines[#lines+1]="key "..i..": "..(reveal and SafeLabel(key) or ("character "..i)).." -> "..(labels[keys[key]] or "missing/unreadable profile")
    end
    local copies=V and V.List() or {}
    for _,snapshot in ipairs(copies) do lines[#lines+1]="snapshot "..snapshot.id..": "..SafeLabel(snapshot.kind).."; "..(labels[snapshot.name] or "earlier profile") end
    lines[#lines+1]="Backups: "..#copies.." (at most 4; disk persistence requires normal client save)"
    if recoveryHoldReason then lines[#lines+1]="Pending safety-copy status: "..SafeLabel(recoveryHoldReason) end
    lines[#lines+1]="Scopes: profile modules/ui/gear; account protections excluded; feature records and per-character data stay separate."
    local errors=0
    for _,event in ipairs(V and V.History() or {}) do
        if event.info and event.info.code=="apply-failed" then errors=errors+1 end
    end
    lines[#lines+1]="Recent profile apply failures recorded: "..errors
    lines[#lines+1]="Next: preserve WTF and .bak with the game closed; inspect names privately; preview recovery before confirming."
    if P.IsHeld("TwichUIDB") then lines[#lines+1]="Original database is held unchanged; update/migration diagnosis is required before profile operations." end
    return lines
end

function PF.Command(arg)
    local action,rest=(arg or ""):match("^%s*(%S*)%s*(.-)%s*$");action=action:lower()
    if action=="diagnose" then
        local reveal=rest:lower()=="names"
        if R.DiagWindow and R.DiagWindow.ShowProfileReport then R.DiagWindow.ShowProfileReport(reveal)
        else for _,line in ipairs(PF.DiagnosticLines(reveal)) do R.Print("%s",line) end end
        return
    end
    local ok,token,summary
    if action=="recover" then
        local index,keyIndex=rest:match("^(%d+)%s+for%s+(%d+)$")
        index=tonumber(index or rest:match("^(%d+)$"))
        local name=index and PF.List()[index]
        ok,token,summary=PF.PreviewRecovery(name,keyIndex and DiagnosticKeys()[tonumber(keyIndex)])
    elseif action=="restore" then
        local id,name=rest:match("^(%d+)%s+(.+)$")
        ok,token,summary=PF.PreviewSnapshot(tonumber(id),name)
    elseif action=="confirm" then
        local success,code=PF.ConfirmRecovery(tonumber(rest))
        R.Print("%s",success and "Profile recovery applied in memory. Verify the settings before a normal client save; backups do not guarantee crash durability." or PF.Explain(code))
        return
    else
        R.Print("/tui profile diagnose [names] | recover <profile number> [for <key number>] | restore <snapshot ID> <new name> | confirm <preview number>")
        return
    end
    if not ok then R.Print("%s",PF.Explain(token));return end
    R.Print("Preview only: %s -> %s (%s). No existing profile will be overwritten. Confirm with /tui profile confirm %d.",
        SafeLabel(summary.key),SafeLabel(summary.profile),summary.operation,token)
end
