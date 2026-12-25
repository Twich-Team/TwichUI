-- TwichUI: Setup Sharing, sending and receiving in game
--
-- Conversation (addressed messages; see "Routing" for which channel; the
-- player picks Direct, Party or Guild and TwichUI never switches by itself):
--   you    -> friend : offer    what's in your setup, with a fingerprint per addon
--   friend -> you    : reply    accepted? and which parts they don't have yet
--   you    -> friend : incoming how big the transfer is (for their progress bar)
--   you    -> friend : data     just the parts they asked for
--   friend -> you    : done
-- Messages are serialized, compressed and chunked (LibSerialize, LibDeflate,
-- AceComm + ChatThrottleLib). Received data is only ever read as settings;
-- nothing in it is run as code.

local R = TwichUI
local ST = R.Setups
local SH = {}
R.Share = SH

local AceComm = LibStub("AceComm-3.0")
local LibSerialize = LibStub("LibSerialize")
local LibDeflate = LibStub("LibDeflate")

local PREFIX = "TwichUISetup"
local PROTOCOL = 2
-- Bulk data is split across several prefixes: the game throttles each
-- prefix separately (a burst of 10 messages, then about one per second).
local LANES = { "TwichUIData1", "TwichUIData2", "TwichUIData3", "TwichUIData4" }
local LANE_SET = {}
for i, p in ipairs(LANES) do LANE_SET[p] = i end
local OFFER_TIMEOUT = 120      -- seconds to wait for the friend to click Accept
local DATA_TIMEOUT = 60        -- seconds of silence before a transfer is called off
-- An encoded control message, after AceComm has joined its pieces. Anyone can whisper one, and it is
-- decompressed before it can be read, so a longer one is dropped unread. An offer listing 400 settings
-- tables is about 18 KB; the largest legitimate message is an offer, which is checked against this
-- before it is sent.
local MAX_CONTROL = 65536
-- A published layout package, as sent (the packed block: "Z1" and its pieces). Bigger is not offered, not asked about and not
-- unpacked. At the game's addon-message rate this is several minutes of sending; a real package is far smaller.
SH.LAYOUT_MAX_WIRE = 786432
-- A whole setup, as sent. Far above any real one (at the game's addon-message rate this much takes hours); it is
-- there so that a transfer can't grow without end.
SH.SETUP_MAX_WIRE = 8 * 1048576
-- What one control message may unpack to. An honest one compresses a few times over, so MAX_CONTROL of it unpacks
-- to well under this; only one built to expand comes near.
SH.CONTROL_MAX_UNPACKED = 1048576
-- How many control messages one player may make TwichUI open: a burst, then so many a second.
local CONTROL_BURST, CONTROL_REFILL, MAX_SENDERS = 40, 1, 64
local STRANGER_PAUSE = 60      -- seconds strangers' whispers go unread after one that expanded too far

SH.outgoing = nil   -- { target, id, stage, sent, total, started, want }
SH.incoming = {}    -- [sender] = { id, offer, stage, expected, got }
local receivers = 0   -- prefixes whose receiver was registered with AceComm (for /tui diagnostics)

-- For /tui diagnostics while it is tracing: codes only; the other player appears as an anonymous label
-- (`who` is turned into one at once) and nothing of a configuration is ever passed.
-- Anything to or from this character itself is the self-test: it goes through the real code but proves
-- nothing about another player, so it is marked synthetic.
local function Trace(code, detail, who, synthetic)
    local D = R.Diag
    if D and D.Tracing() then
        D.Trace("share", code, detail, who, synthetic or (who ~= nil and SH.SameName(who, SH.SelfName())))
    end
end

-- Records why a transfer ended badly as a code (the reason text names people, so it is not reported).
local function Code(t, code, who)
    t.code = code
    Trace("failed", code, who)
end

local listeners = {}
function SH:OnChange(fn) listeners[#listeners + 1] = fn end
-- Offers are held only while they can still matter. A finished one is kept for a while for the screens
-- that are showing it, an unanswered one for longer, and only so many at once.
SH.HELD_MAX = 16
SH.ENDED_KEPT, SH.ASKING_KEPT = 600, 1800
local ENDED = { done = true, failed = true, declined = true }
local function SweepIncoming()
    local now = GetTime()
    for sender, inc in pairs(SH.incoming) do
        if ENDED[inc.stage] then
            inc.ended = inc.ended or now
            if now - inc.ended > SH.ENDED_KEPT then SH.incoming[sender] = nil end
        elseif inc.stage == "asking" and now - (inc.started or now) > SH.ASKING_KEPT then
            SH.incoming[sender] = nil
        end
    end
end
local function Changed()
    SweepIncoming()
    for _, fn in ipairs(listeners) do pcall(fn) end
end

local function Fail(where, err)
    SH.lastError = ("%s: %s"):format(where, tostring(err))
    SH.errorWhere = where   -- one of a fixed set of phrases, so it can be reported
    if R.Diag then R.Diag.Error("sharing: " .. where, err) end
    R.Print("%sSomething went wrong (%s).|r Type /tui share status and send me the output.", R.RED, where)
    geterrorhandler()(err)
end
SH.Fail = Fail


---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function Encode(t)
    local s = LibSerialize:Serialize(t)
    return LibDeflate:EncodeForWoWAddonChannel(LibDeflate:CompressDeflate(s, { level = 5 }))
end

local function Decode(str)
    local d = LibDeflate:DecodeForWoWAddonChannel(str)
    if not d then return nil end
    d = LibDeflate:DecompressDeflate(d)
    if not d then return nil end
    -- not deserialized: that is the slow, memory-hungry part
    if #d > SH.CONTROL_MAX_UNPACKED then return nil, "bloated" end
    local ok, t = LibSerialize:Deserialize(d)
    if ok and type(t) == "table" then return t end
end

---------------------------------------------------------------------------
-- Big payloads are packed and unpacked a little at a time over several
-- frames, so a large configuration can't freeze the game or trip the game's
-- "script ran too long" limit. Format: "Z1" then "<length>:<piece>" pieces,
-- each piece a separately compressed slice of the serialized data.
---------------------------------------------------------------------------
local SLICE = 32768
local BUDGET_MS = 12
local jobs = {}
local jobFrame = CreateFrame("Frame")
local clock = debugprofilestop or function() return GetTime() * 1000 end

local function RunJobs()
    local start = clock()
    while jobs[1] and clock() - start < BUDGET_MS do
        local job = jobs[1]
        if job.cancelled then
            table.remove(jobs, 1)
        else
            local ok, finished = pcall(job.step)
            if not ok then
                table.remove(jobs, 1)
                pcall(job.fail, finished)
            elseif finished then
                table.remove(jobs, 1)
            end
        end
    end
    if not jobs[1] then jobFrame:SetScript("OnUpdate", nil) end
end
if R.Perf then RunJobs = R.Perf.Wrap("setup.shareJobs", RunJobs) end

-- Returns the job; setting job.cancelled drops it before its next step (nothing is called back).
-- A background job (a preview's size) waits behind every transfer's job, never in front of one.
local function AddJob(step, fail, background)
    local job = { step = step, fail = fail, background = background }
    local at = #jobs + 1
    if not background then
        -- Each job keeps its own place, so one half done simply waits.
        for i, j in ipairs(jobs) do
            if j.background then at = i break end
        end
    end
    table.insert(jobs, at, job)
    jobFrame:SetScript("OnUpdate", RunJobs)
    return job
end

local function EncodeBig(t, done, fail, background)
    local handler = LibSerialize:SerializeAsync(t)
    local serialized, pos, pieces = nil, 1, {}
    return AddJob(function()
        if not serialized then
            local completed, result = handler()
            if completed then serialized = result end
            return false
        end
        if pos > #serialized then
            done("Z1" .. table.concat(pieces))
            return true
        end
        local slice = serialized:sub(pos, pos + SLICE - 1)
        pos = pos + SLICE
        local enc = LibDeflate:EncodeForWoWAddonChannel(LibDeflate:CompressDeflate(slice, { level = 5 }))
        pieces[#pieces + 1] = #enc .. ":" .. enc
        return false
    end, fail, background)
end

-- limits (optional; a layout package, RH-1): { piece = compressed bytes one piece may hold, out = bytes one piece may unpack
-- to, total = bytes all pieces may unpack to }. EncodeBig compresses one SLICE per piece, so an honest piece unpacks to at most
-- SLICE and holds at most a little more than that compressed. A piece over either is refused, and the pieces' total is
-- counted as they unpack, so what is kept is bounded. LibDeflate has no output limit of its own: one piece is checked after
-- it unpacks, so a single hostile piece can still expand once, by at most deflate's ratio (about 1:1032) of its bounded size,
-- before it is refused. That is a bound on the work, not a promise nothing is spent.
local function DecodeBig(str, done, fail, limits)
    if type(str) ~= "string" or str:sub(1, 2) ~= "Z1" then fail("not a TwichUI data block") return end
    local pos, parts, handler, total = 3, {}, nil, 0
    AddJob(function()
        if not handler then
            if pos > #str then
                handler = LibSerialize:DeserializeAsync(table.concat(parts))
                parts = nil
                return false
            end
            local len, from = str:match("^(%d+):()", pos)
            if not len then error("damaged data block") end
            len = tonumber(len)
            local piece = str:sub(from, from + len - 1)
            if #piece ~= len then error("damaged data block") end
            pos = from + len
            local d = LibDeflate:DecodeForWoWAddonChannel(piece)
            if limits and d and #d > limits.piece then error("unpacked data too large") end
            d = d and LibDeflate:DecompressDeflate(d)
            if not d then error("damaged data block") end
            if limits then
                total = total + #d
                if #d > limits.out or total > limits.total then error("unpacked data too large") end
            end
            parts[#parts + 1] = d
            return false
        end
        local completed, success, result = handler()
        if completed then
            if not success or type(result) ~= "table" then error("damaged data block") end
            done(result)
            return true
        end
        return false
    end, fail)
end

local function MyRealm() return GetNormalizedRealmName() or (GetRealmName() or ""):gsub("[%s%-]", "") end

-- Names. On Forever, characters have a first and a last name ("Ranulf
-- Ashenvow") and there are no realms: that full name is what you whisper.
-- UnitName() only returns the first name there; GetUnitName(unit, true)
-- returns the full one. Everywhere else it's "Name" or "Name-Realm".
function SH.SelfName()
    local n = GetUnitName and GetUnitName("player", true)
    if not n or n == "" then n = UnitName("player") end
    return n
end

function SH.Realmless()
    return (SH.SelfName() or ""):find(" ", 1, true) ~= nil
end

-- The form we whisper to and store: "First Last" on Forever, "Name-Realm" elsewhere.
function SH.FullName(name)
    if type(name) ~= "string" then return nil end
    name = name:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
    if name == "" then return nil end
    if SH.Realmless() then
        if name:find(" ", 1, true) then name = name:gsub("%-[^%s%-]+$", "") end
    elseif not name:find("-", 1, true) then
        name = name .. "-" .. MyRealm()
    end
    return name
end

function SH.SameName(a, b)
    a, b = SH.FullName(a), SH.FullName(b)
    return a ~= nil and b ~= nil and a:lower() == b:lower()
end

function SH.NameHint()
    return SH.Realmless() and "Friend's full name (first and last)" or "Friend's name (or Name-Realm)"
end

function SH.Short(name)
    if type(name)~="string" or (issecretvalue and issecretvalue(name)) then return "?" end
    if R.Profiles and R.Profiles.CharacterDisplayName and name:find(" - ",1,true) then return R.Profiles.CharacterDisplayName(name) end
    if not name:find("-",1,true) then return name end
    if SH.Realmless() then return (name:gsub("%-[^%s%-]+$", "")) end
    return Ambiguate(name, "short")
end

-- Midnight-era rules block addon messages during encounters, Mythic+, PvP
-- matches and similar. Check before starting instead of failing halfway.
function SH.Blocked()
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
        local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if ok and locked then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- Routing. The player picks how configurations are sent; TwichUI uses that
-- and nothing else, so a failed Direct send is never quietly repeated over
-- your party or guild.
--   Direct: an addon whisper (distribution "WHISPER") to the named character.
--   Party:  your party, raid or instance group's addon channel.
--   Guild:  your guild's addon channel.
-- Party and Guild messages reach everyone in that group; the recipient's name
-- is inside the message and every other TwichUI ignores it. That filters, it
-- doesn't make the data private.
-- Receiving works on all of them whatever you send with.
---------------------------------------------------------------------------
local function GroupDist()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    return IsInRaid() and "RAID" or "PARTY"
end

local function InMyGroup(name)
    if not IsInGroup() then return false end
    if IsInRaid() then
        for i = 1, 40 do
            if SH.SameName(GetUnitName("raid" .. i, true), name) then return true end
        end
    else
        for i = 1, 4 do
            if SH.SameName(GetUnitName("party" .. i, true), name) then return true end
        end
    end
    return false
end

local function InMyGuild(name)
    if not IsInGuild() or not GetGuildRosterInfo then return false end
    for i = 1, (GetNumGuildMembers() or 0) do
        local n, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
        if SH.SameName(n, name) then return true, online end
    end
    return false
end

-- The three ways to send. DIRECT is the default; the choice is saved in
-- TwichUIDB.shareTransport.
SH.TRANSPORTS = { "DIRECT", "PARTY", "GUILD" }
SH.TRANSPORT_LABEL = { DIRECT = "Direct", PARTY = "Party", GUILD = "Guild" }
SH.TRANSPORT_HELP = {
    DIRECT = "Sends straight to the character you name; only they receive it.",
    PARTY = "Sends over your party or raid's hidden addon channel. Everyone in the group receives the data; only the named friend's TwichUI reads it.",
    GUILD = "Sends over your guild's hidden addon channel. Every online guild member receives the data; only the named friend's TwichUI reads it.",
}
SH.TRANSPORT_EXPLAIN = "Direct sends to the character you name. Party and Guild send over those groups' hidden addon channels instead: no chat text appears, but everyone there receives the data, and it is addressed to one person so other TwichUI users ignore it. That is a filter, not privacy; your settings can include character names. TwichUI only uses the one you pick, and never switches on its own if it fails."

local VALID_TRANSPORT = {}
for _, t in ipairs(SH.TRANSPORTS) do VALID_TRANSPORT[t] = true end

function SH.Transport()
    local t = TwichUIDB and TwichUIDB.shareTransport
    return VALID_TRANSPORT[t] and t or "DIRECT"
end

function SH.SetTransport(t)
    if not VALID_TRANSPORT[t] or not TwichUIDB then return false end
    TwichUIDB.shareTransport = t
    Changed()
    return true
end

-- Where an existing install's transport comes from (the old group and guild switches) is decided once,
-- by the schema 0 -> 1 step in Persist.lua; a new install gets Direct there too.

-- Which arrival channels we read. All of them, whatever we send with: a
-- transfer still has to be addressed to us, and nothing is applied before the
-- player has accepted it and clicked Apply.
local RECEIVABLE = { WHISPER = true, PARTY = true, RAID = true, INSTANCE_CHAT = true, GUILD = true, LOOP = true }
function SH.Receivable(dist) return RECEIVABLE[dist] == true end

-- Tiny group-check messages (version hello, group check, direct-message
-- probe) have their own switch and only ever use the group channel.
SH.DIAG_TYPES = { commtest = true, commtestack = true }   -- see setup/CommTest.lua
SH.GROUP_TYPES = { hello = true, checkreq = true, checkrep = true, probeack = true }
local function AllowedFor(msgType, dist)
    if SH.GROUP_TYPES[msgType] and (dist == "PARTY" or dist == "RAID" or dist == "INSTANCE_CHAT") then
        return R:Enabled("groupCheck")
    end
    if msgType == "probe" and dist == "WHISPER" then return R:Enabled("groupCheck") end
    return SH.Receivable(dist)
end

-- Returns { dist, whisperTarget } or nil, reason. Never falls back to
-- another transport.
function SH.Route(target)
    local who = SH.Short(target)
    local transport = SH.Transport()
    if SH.SameName(target, SH.SelfName()) then
        -- Test on yourself: use the chosen channel when it exists, else stay
        -- on this computer. (You can't whisper yourself.)
        if transport == "PARTY" and IsInGroup() then return { GroupDist() } end
        if transport == "GUILD" and IsInGuild() then return { "GUILD" } end
        return { "LOOP" }
    end
    if transport == "PARTY" then
        if not IsInGroup() then
            return nil, "You chose Party, but you're not in a party or raid. Join a group, or choose Direct or Guild in Sending options."
        end
        if not InMyGroup(target) then
            return nil, ("You chose Party, but %s isn't in your group. Group up with them, or choose Direct or Guild in Sending options."):format(who)
        end
        return { GroupDist() }
    elseif transport == "GUILD" then
        if not IsInGuild() then
            return nil, "You chose Guild, but you're not in a guild. Choose Direct or Party in Sending options."
        end
        local inGuild, online = InMyGuild(target)
        if not inGuild then
            return nil, ("You chose Guild, but %s isn't in your guild. Choose Direct or Party in Sending options."):format(who)
        end
        if online == false then return nil, ("%s isn't online."):format(who) end
        return { "GUILD" }
    end
    return { "WHISPER", target }
end

-- What to tell the player when the game itself refused a send.
local function RefusedReason(route, who)
    local dist = route and route[1]
    if dist == "WHISPER" then
        return ("The game wouldn't send a direct message to %s. Check their name and that they're online. TwichUI hasn't tried anything else; you can choose Party or Guild in Sending options."):format(who)
    elseif dist == "GUILD" then
        return "The game wouldn't send over the guild channel. Check you're still in the guild, then try again."
    end
    return "The game wouldn't send over the group channel. Check you're still in the group, then try again."
end

local function RouteFromArrival(dist, sender)
    if dist == "WHISPER" then return { "WHISPER", sender } end
    return { dist }
end

local OnControl, OnLane   -- set below

-- Control messages (small): addressed with "to". onRefused, if given, is
-- called once if the game refuses to send a piece. (AceComm hands the callback
-- a true/false "the game accepted it" as its 4th argument; that only says the
-- game took the message, not that anyone received it.)
local function Send(target, msg, prio, route, onRefused, onProgress)
    msg.to = (target == "*") and "*" or SH.FullName(target)
    local text = Encode(msg)
    if route[1] == "LOOP" then
        local me = SH.SelfName()
        C_Timer.After(0.1, function()
            if onProgress then onProgress(1) end
            OnControl(PREFIX, text, "LOOP", me)
        end)
        return
    end
    local callback, refused
    if onRefused or onProgress then
        callback = function(_, sent, total, accepted)
            if accepted == false then
                if onRefused and not refused then
                    refused = true
                    onRefused()
                end
            elseif onProgress and not refused and total and total > 0 then
                onProgress(math.min(1, sent / total))
            end
        end
    end
    AceComm:SendCommMessage(PREFIX, text, route[1], route[2], prio or "NORMAL", callback)
end

local function NewId() return ("%d%04d"):format(time(), math.random(0, 9999)) end

-- For other TwichUI modules (group check): send a small control message.
SH.PREFIX, SH.PROTOCOL = PREFIX, PROTOCOL
function SH.SendControl(target, msg, prio, route, onRefused, onProgress) Send(target, msg, prio, route, onRefused, onProgress) end
-- Support Center reports (support/Share.lua): their own "take reports" switch, not the setup sharing one.
SH.REPORT_TYPES = {}
SH.NewId = NewId
SH.GroupDist = GroupDist

---------------------------------------------------------------------------
-- Sending (you)
---------------------------------------------------------------------------
-- Sender watchdog: if nothing has moved for a while, call it failed. Runs
-- only while a send is in progress.
local watchdog
local function StartWatchdog()
    if watchdog then return end
    watchdog = C_Timer.NewTicker(5, function()
        local o = SH.outgoing
        if o and o.stage == "sending" and o.last and GetTime() - o.last > DATA_TIMEOUT then
            o.stage = "failed"; o.reason = "The transfer stalled. Try again; only the missing parts will be sent."
            Code(o, "stalled", o.target)
            Changed()
        elseif o and o.stage == "delivered" and o.last and GetTime() - o.last > DATA_TIMEOUT then
            -- Everything was handed to the game, but no "done" came back.
            o.stage = "failed"
            o.reason = ("Everything was sent, but %s never confirmed it arrived. They may not have received it. Ask them, or try again; you can also choose another way to send in Sending options."):format(SH.Short(o.target))
            Code(o, "no-confirmation", o.target)
            Changed()
        end
        if not o or (o.stage ~= "offered" and o.stage ~= "packing" and o.stage ~= "sending" and o.stage ~= "delivered") then
            watchdog:Cancel()
            watchdog = nil
        end
    end)
end

---------------------------------------------------------------------------
-- What is sent, built without sending. SendTo and SendData use these, and so does the Saved Data
-- Explorer's preview, so the preview is the real message. They read your saved setup and change
-- nothing: no transfer is started, no id is drawn (the caller passes one), nothing is stored.
-- Send() adds the recipient's name ("to") to a control message when it goes out.
---------------------------------------------------------------------------
function SH.BuildOffer(mine, id)
    local list = {}
    for tname, e in pairs(mine.tables) do list[tname] = { owner = e.owner, hash = e.hash } end
    return {
        t = "offer", p = PROTOCOL, id = id, scope = mine.scope, label = mine.label,
        from = SH.SelfName(), created = mine.created, version = mine.version,
        tables = list, em = mine.editModeHash, addons = ST.CountAddons(mine),
        bytes = ST.PackBytes(mine),
        -- TwichUI's own settings: only that they are there (a few numbers, not the settings)
        twichui = R.TwichConfig and R.TwichConfig.OfferInfo(mine.twichui) or nil,
    }
end

-- want: the table names the friend asked for (all of them the first time); wantEM: they asked for the
-- Edit Mode layout. The settings are referenced, not copied: your saved setup is not changed after it
-- is saved (saving again makes a new one).
function SH.BuildData(mine, id, want, wantEM)
    local tables = {}
    for _, tname in ipairs(want or {}) do
        local e = mine.tables[tname]
        if e then tables[tname] = { owner = e.owner, data = e.data, hash = e.hash } end
    end
    local payload = {
        t = "data", p = PROTOCOL, id = id,
        meta = { created = mine.created, version = mine.version, source = mine.source, sourceName = mine.sourceName,
            scope = mine.scope, label = mine.label },
        keep = {}, tables = tables,
    }
    for tname, e in pairs(mine.tables) do payload.keep[tname] = { owner = e.owner, hash = e.hash } end
    if wantEM and mine.editMode then payload.em, payload.emName = mine.editMode, mine.editModeName end
    payload.emHash = mine.editModeHash
    payload.addons = mine.addons
    payload.eui = mine.eui   -- one EllesmereUI profile, as EllesmereUI exported it
    -- TwichUI's own settings, always in full (a few KB, however much else is saved): the group's values the
    -- sender included, by name. Receivers that don't know the field ignore it.
    payload.twichui = mine.twichui
    return payload
end

-- A data payload packed exactly as it is for sending (a few frames' work, behind any transfer's own).
-- Returns a handle whose Cancel() drops the work; done(encoded) is then never called.
function SH.EncodeData(payload, done, fail)
    local job = EncodeBig(payload, done, fail, true)
    return { Cancel = function() job.cancelled = true end }
end

-- The other half: a packed block read back a little at a time (done(table) or fail(err); no return value).
function SH.DecodeData(blob, done, fail, limits) DecodeBig(blob, done, fail, limits) end
-- what a layout package may unpack to (DecodeBig's limits): a piece is one SLICE, and the whole is bounded like a package's text
SH.LAYOUT_DECODE = { piece = SLICE + 1024, out = SLICE, total = 8 * 1048576 }
-- and a whole setup: the same pieces, with room for the largest real configuration many times over
SH.SETUP_DECODE = { piece = SLICE + 1024, out = SLICE, total = 64 * 1048576 }

-- A control message as it goes out (the recipient's name is added first; see Send).
function SH.EncodeControl(msg) return Encode(msg) end

-- How an encoded payload is split over the data lanes: the texts handed to the game, and their total size.
function SH.LanePieces(id, encoded)
    local nLanes = math.max(1, math.min(#LANES, math.ceil(#encoded / 1500)))
    local per = math.ceil(#encoded / nLanes)
    local pieces, total = {}, 0
    for i = 1, nLanes do
        local text = ("%s:%d:%d:"):format(id, i, nLanes) .. encoded:sub((i - 1) * per + 1, i * per)
        pieces[i] = text
        total = total + #text
    end
    return pieces, total
end

-- Returns false, reason if it can't start.
-- selfTest: send to your own character. It goes through the real addon
-- message path, so you can try the whole flow without a friend.
function SH:SendTo(name, selfTest, pack)
    local mine = pack or ST.Mine()
    if not mine or not (next(mine.tables or {}) or mine.eui or mine.twichui) then return false, "Save your configuration first." end
    local target = SH.FullName(name)
    if not target then return false, "Type your friend's name, or target them." end
    if target:find("#", 1, true) then
        return false, "That looks like a Battle.net name. Type the character's name instead."
    end
    if SH.Realmless() and not target:find(" ", 1, true) then
        return false, ("Forever needs the full name, first and last (like %s)."):format(SH.SelfName())
    end
    if SH.SameName(target, SH.SelfName()) and not selfTest then
        return false, "That's you. Use \"Test on myself\" to try it out."
    end
    if SH.Blocked() then return false, "Sharing is blocked here right now (instance restrictions). Try in a city." end
    if SH.outgoing and SH.outgoing.stage ~= "done" and SH.outgoing.stage ~= "failed" then
        return false, "Already sending to " .. SH.Short(SH.outgoing.target) .. "."
    end
    if IsInGuild() and C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
    local route, why = SH.Route(target)
    if not route then return false, why end

    local id = NewId()
    local offer = SH.BuildOffer(mine, id)
    offer.to = target
    if #Encode(offer) > MAX_CONTROL then
        -- a receiver would drop it unread (OnControl), so it is not sent to wait for an answer that can't come
        return false, "Your saved setup lists too many settings to offer at once. Select fewer and save it again."
    end
    local o = { target = target, id = id, stage = "offered", sent = 0, total = 0, started = GetTime(), route = route,
        pack = mine, label = mine.label }
    SH.outgoing = o
    StartWatchdog()
    Send(target, offer, "ALERT", route, function()
        if SH.outgoing == o and o.stage == "offered" then
            o.stage = "failed"; o.reason = RefusedReason(route, SH.Short(target))
            Code(o, "offer-refused-by-game", target)
            Changed()
        end
    end)
    Trace("offer-sent", "route=" .. tostring(route[1]), target, selfTest)
    Changed()
    C_Timer.After(OFFER_TIMEOUT, function()
        if SH.outgoing == o and o.stage == "offered" then
            local how = route[1] == "WHISPER" and "directly" or (route[1] == "GUILD" and "over the guild channel" or "over the group channel")
            o.stage = "failed"; o.reason = ("No answer. The game accepted the offer, but nothing came back. Check %s is online and running a recent TwichUI with configuration sharing on, then try again. TwichUI sent it %s only; you can choose another way in Sending options. (TwichUI versions before this change may only listen on the group or guild channel if their owner switched that on.)"):format(SH.Short(target), how)
            Code(o, "offer-no-answer", target)
            Changed()
        end
    end)
    return true
end

function SH:SendToSelf()
    return SH:SendTo(SH.SelfName(), true)
end

-- Sends a published layout package (a stored entry of TwichUI_Layouts' Store: the exact bytes that were published). The
-- same checks, route and watchdog as a setup; the message types are its own (see "Layout packages" below), and the
-- player's recipient has to answer the offer. Returns false, reason if it can't start.
function SH:SendLayout(name, entry, selfTest)
    local wire = type(entry) == "table" and type(entry.blob) == "string" and LibDeflate:DecodeForPrint(entry.blob) or nil
    if not wire or #wire < 3 then return false, "There is no published layout package to send." end
    if #wire > SH.LAYOUT_MAX_WIRE then return false, "That package is larger than TwichUI sends." end
    local target = SH.FullName(name)
    if not target then return false, "Type your friend's name, or target them." end
    if target:find("#", 1, true) then
        return false, "That looks like a Battle.net name. Type the character's name instead."
    end
    if SH.Realmless() and not target:find(" ", 1, true) then
        return false, ("Forever needs the full name, first and last (like %s)."):format(SH.SelfName())
    end
    if SH.SameName(target, SH.SelfName()) and not selfTest then
        return false, "That's you. Use \"Test on myself\" to try it out."
    end
    if SH.Blocked() then return false, "Sharing is blocked here right now (instance restrictions). Try in a city." end
    if SH.outgoing and SH.outgoing.stage ~= "done" and SH.outgoing.stage ~= "failed" then
        return false, "Already sending to " .. SH.Short(SH.outgoing.target) .. "."
    end
    if IsInGuild() and C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
    local route, why = SH.Route(target)
    if not route then return false, why end

    local id = NewId()
    local offer = { t = "layoutoffer", p = PROTOCOL, id = id, to = target, pkg = entry.id, revision = entry.revision,
        hash = entry.hash, size = #wire, title = entry.title, by = entry.by, variants = entry.variants }
    local o = { target = target, id = id, kind = "layout", stage = "offered", sent = 0, total = 0, started = GetTime(), route = route, entry = entry }
    SH.outgoing = o
    StartWatchdog()
    Send(target, offer, "ALERT", route, function()
        if SH.outgoing == o and o.stage == "offered" then
            o.stage = "failed"; o.reason = RefusedReason(route, SH.Short(target))
            Code(o, "offer-refused-by-game", target)
            Changed()
        end
    end)
    Trace("layout-offer-sent", "route=" .. tostring(route[1]), target, selfTest)
    Changed()
    C_Timer.After(OFFER_TIMEOUT, function()
        if SH.outgoing == o and o.stage == "offered" then
            o.stage = "failed"; o.reason = ("No answer from %s. They may be offline, may not run a TwichUI that receives layout packages, or may not have answered the question yet."):format(SH.Short(target))
            Code(o, "offer-no-answer", target)
            Changed()
        end
    end)
    return true
end

-- Common read-only projection for setup, published layout and reminder sends.
-- Never expose the recipient or payload. Only the remote receipt means done.
local PHASE = {
    offered = "Awaiting acceptance", packing = "Preparing", sending = "Sending",
    delivered = "Awaiting receipt", done = "Received", declined = "Declined",
    failed = "Failed", cancelled = "Cancelled", timeout = "Timed out",
}
function SH.OutgoingStatus(transfer)
    if not transfer then return "idle", "No transfer", 0 end
    local stage, code = transfer.stage, transfer.code
    if stage == "failed" then
        if code == "cancelled" then stage = "cancelled"
        elseif code == "stalled" or code == "offer-no-answer" or code == "no-confirmation" then stage = "timeout"
        elseif code == "declined" or code == "declined-version" or code == "declined-receiving-off" then stage = "declined" end
    end
    local fraction = 0
    if stage == "delivered" or stage == "done" then fraction = 1
    elseif stage == "sending" and (transfer.total or 0) > 0 then
        fraction = math.min(1, math.max(0, (transfer.sent or 0) / transfer.total))
    end
    if not PHASE[stage] then return "unknown", "Unknown", 0 end
    return stage, PHASE[stage], fraction
end

-- /tui share status: what the transfer code thinks is happening (for bug reports).
function SH:Status()
    local P = R.Print
    P("you are %s; sending by %s; self-test route: %s", tostring(SH.SelfName()), SH.TRANSPORT_LABEL[SH.Transport()], (SH.Route(SH.SelfName()) or { "none" })[1])
    local o = SH.outgoing
    if o then
        P("sending to %s: %s via %s (%s/%s bytes)%s", tostring(o.target), tostring(o.stage), tostring(o.route and o.route[1]),
            tostring(o.sent), tostring(o.total), o.reason and (" - " .. o.reason) or "")
    else
        P("not sending anything")
    end
    local any = false
    for sender, inc in pairs(SH.incoming) do
        any = true
        P("from %s: %s via %s (%s/%s bytes)%s", tostring(sender), tostring(inc.stage), tostring(inc.route and inc.route[1]),
            tostring(inc.got), tostring(inc.expected), inc.reason and (" - " .. inc.reason) or "")
    end
    if not any then P("nothing incoming") end
    P("last message: %s", SH.lastSeen or "none")
    if SH.lastDropped then P("last ignored: %s", SH.lastDropped) end
    if SH.lastError then P("%slast error: %s|r", R.RED, SH.lastError) end
end

-- Brings every transfer still in progress to an end, as when sharing is switched off (incomingOnly: just the
-- ones coming in, as when receiving is switched off). Nothing is applied
-- and nothing already received is touched. A waiting offer is answered "not now" so the sender is not
-- left hanging, and its prompt is taken down. Late answers and late results for these transfers are
-- ignored afterwards (each checks that its transfer is still the current one).
local TERMINAL = { done = true, failed = true, declined = true }
function SH:Settle(reason, incomingOnly)
    local o = SH.outgoing
    if o and not incomingOnly and not TERMINAL[o.stage] then
        o.stage = "failed"; o.reason = "Sharing was turned off."
        Code(o, reason or "settled", o.target)
        R.Life.Note("transfer-settled")
    end
    for sender, inc in pairs(SH.incoming) do
        if not TERMINAL[inc.stage] then
            if inc.stage == "asking" then
                pcall(SH.Respond, SH, sender, false)
            end
            if not TERMINAL[inc.stage] then
                inc.stage = "failed"; inc.reason = "Receiving was turned off."
                Code(inc, reason or "settled", sender)
            end
            inc.lanes = nil
            R.Life.Note("transfer-settled")
        end
    end
    if StaticPopup_Hide then StaticPopup_Hide("TWICHUI_LAYOUT_OFFER"); StaticPopup_Hide("TWICHUI_OFFER") end
    if R.ReminderShare then R.ReminderShare.Settle(reason, incomingOnly) end   -- shared reminders are transfers too (reminders/Share.lua)
    Changed()
end

function SH:CancelSend()
    if SH.outgoing then
        SH.outgoing.stage = "failed"; SH.outgoing.reason = "Cancelled."
        Code(SH.outgoing, "cancelled", SH.outgoing.target)
        Changed()
    end
end

local function SendData(o, want, wantEM)
    local payload = SH.BuildData(o.pack or ST.Mine(), o.id, want, wantEM)

    o.stage = "packing"
    o.last = GetTime()
    o.parts = #want
    Changed()
    EncodeBig(payload, function(encoded)
        if SH.outgoing ~= o or o.stage ~= "packing" then return end
        if #encoded > SH.SETUP_MAX_WIRE then
            o.stage, o.reason = "failed", "Your configuration is larger than TwichUI sends. Save fewer addons and try again."
            Code(o, "setup-size", o.target)
            Changed()
            return
        end
        SH.SendLanes(o, encoded)
    end, function(err)
        o.stage = "failed"
        o.reason = "Couldn't package your configuration: " .. tostring(err)
        Code(o, "packaging-failed", o.target)
        Changed()
        Fail("packaging your configuration", err)
    end)
end

function SH.SendLanes(o, encoded)
    local pieces, total = SH.LanePieces(o.id, encoded)
    local nLanes = #pieces
    o.stage = "sending"
    o.last = GetTime()
    o.sent, o.total = 0, total
    Trace("data-handed-to-game", nLanes .. " lanes", o.target)
    local laneSent = {}
    Changed()
    Send(o.target, { t = "incoming", id = o.id, size = total }, "ALERT", o.route)
    for i, text in ipairs(pieces) do
        if o.route[1] == "LOOP" then
            local me = SH.SelfName()
            C_Timer.After(0.2 * i, function()
                OnLane(LANES[i], text, "LOOP", me)
                if SH.outgoing ~= o or o.stage ~= "sending" then return end
                laneSent[i] = #text
                local sent = 0
                for _, v in pairs(laneSent) do sent = sent + v end
                o.sent, o.last = sent, GetTime()
                if sent >= total then o.stage = "delivered" end
                Changed()
            end)
        else
            AceComm:SendCommMessage(LANES[i], text, o.route[1], o.route[2], "BULK", function(lane, sent, _, accepted)
                if SH.outgoing ~= o or o.stage ~= "sending" then return end
                if accepted == false then
                    o.stage = "failed"; o.reason = RefusedReason(o.route, SH.Short(o.target))
                    Code(o, "data-refused-by-game", o.target)
                    Changed()
                    return
                end
                laneSent[lane] = sent
                local s2 = 0
                for _, v in pairs(laneSent) do s2 = s2 + v end
                o.sent, o.last = s2, GetTime()
                if s2 >= total then o.stage = "delivered" end   -- handed to the game; the friend's "done" is the confirmation
                Changed()
            end, i)
        end
    end
end

---------------------------------------------------------------------------
-- Receiving (friend)
---------------------------------------------------------------------------
-- A feature on its own is kept under its own key, so it never replaces the full setup the same friend sent.
local function ReceivedKey(sender, scope)
    if type(scope) ~= "string" or not scope:match("^%a[%w_]*$") or #scope > 40 then return sender, nil end
    return sender .. "#" .. scope, scope
end

local function WantList(sender, offer)
    local have = ST.db.received[(ReceivedKey(sender, offer.scope))]
    local want = {}
    for tname, e in pairs(offer.tables or {}) do
        local mine = have and have.tables[tname]
        if not (mine and mine.hash and mine.hash == e.hash) then want[#want + 1] = tname end
    end
    local wantEM = offer.em ~= nil and not (have and have.editModeHash == offer.em)
    return want, wantEM
end

-- How often each player has offered lately (handlers.offer). One you accept is not nagging, so it is not counted.
local offerRate, offerRated = {}, 0

function SH:Respond(sender, accept, always)
    if not sender then
        -- Fallback: the one configuration waiting for an answer.
        for k, v in pairs(SH.incoming) do if v.stage == "asking" then sender = k end end
    end
    local inc = sender and SH.incoming[sender]
    if not inc or inc.stage ~= "asking" then return end
    if inc.kind == "layout" then return SH.RespondLayout(sender, inc, accept) end   -- never "always": see "Layout packages"
    if always then ST.db.trusted[sender] = true end
    if not accept then
        inc.stage = "declined"
        Send(sender, { t = "reply", id = inc.id, accept = false }, "ALERT", inc.route)
        Changed()
        return
    end
    offerRate[sender] = nil
    local want, wantEM = WantList(sender, inc.offer)
    inc.stage = "waiting"
    inc.parts = #want
    inc.last = GetTime()
    local okSend, err = pcall(Send, sender, { t = "reply", id = inc.id, accept = true, want = want, wantEM = wantEM }, "ALERT", inc.route)
    if not okSend then Fail("sending your answer", err) end
    Changed()
    local id = inc.id
    local function watchdog()
        local cur = SH.incoming[sender]
        if not cur or cur.id ~= id or cur.stage == "done" or cur.stage == "failed" then return end
        if GetTime() - (cur.last or 0) > DATA_TIMEOUT then
            cur.stage = "failed"; cur.reason = "The transfer stopped. Ask them to send again; only the missing parts will be sent."
            Code(cur, "receive-stalled", sender)
            Changed()
        else
            C_Timer.After(5, watchdog)
        end
    end
    C_Timer.After(5, watchdog)
end

-- Settings only, and only what a settings table could be: a valid name (never TwichUI's own data or
-- the global table), an owner, and plain data of bounded depth and size. Whether the name is a settings
-- table here is decided when it is applied, not by what happens to be loaded when it arrives.
local function Validate(t, withData)
    if type(t) ~= "table" then return false end
    for tname, e in pairs(t) do
        if not ST.ValidName(tname) or type(e) ~= "table" or type(e.owner) ~= "string" or #e.owner == 0 or #e.owner > 128 then
            return false
        end
        if withData and e.data ~= nil and not ST.CheckData(e.data) then return false end
    end
    return true
end

-- The newest received setups are kept, and one still waiting to be applied (after a reload, or when its
-- addon loads) is kept however old it is. Applying copies the settings, so nothing applied depends on these.
SH.RECEIVED_KEPT = 10
local function TrimReceived(newest)
    local received, list = ST.db.received, {}
    local waiting = ST.db.pending and ST.db.pending.source
    for key, pack in pairs(received) do
        if key ~= newest then list[#list + 1] = { key = key, at = pack.received or pack.created or 0 } end
    end
    table.sort(list, function(a, b)
        if a.at ~= b.at then return a.at > b.at end
        return a.key < b.key
    end)
    for i = SH.RECEIVED_KEPT, #list do
        if waiting ~= "recv:" .. list[i].key then received[list[i].key] = nil end
    end
end

local function StoreReceived(sender, msg)
    local key, scope = ReceivedKey(sender, msg.meta.scope)
    local old = ST.db.received[key]
    local pack = {
        format = 2,
        created = msg.meta.created, version = msg.meta.version,
        source = msg.meta.source, sourceName = msg.meta.sourceName or SH.Short(sender),
        sender = sender, received = time(),
        tables = {},
    }
    -- keep = the full list in the sender's setup; take new data where sent,
    -- otherwise reuse what we already had (same fingerprint).
    for tname, e in pairs(msg.keep) do
        local sent = msg.tables[tname]
        if sent and type(sent.data) == "table" then
            pack.tables[tname] = { owner = e.owner, hash = e.hash, data = ST.DeepCopy(sent.data) }
        elseif old and old.tables[tname] and old.tables[tname].hash == e.hash then
            pack.tables[tname] = old.tables[tname]
        end
    end
    pack.eui = R.Ellesmere.CleanEntry(msg.eui)   -- nil unless it is a well-formed EllesmereUI profile
    -- TwichUI's own settings: kept only as the fields TwichUI names, each checked (setup/TwichConfig.lua). One
    -- that can't be read is kept as a note saying so, so the review can say why there is nothing to apply.
    if msg.twichui ~= nil and R.TwichConfig then
        local okClean, clean = pcall(R.TwichConfig.CleanEntry, msg.twichui)
        pack.twichui = okClean and clean or { status = "damaged" }
    end
    if msg.em then
        pack.editMode, pack.editModeName, pack.editModeHash = msg.em, msg.emName, msg.emHash
    elseif old and old.editModeHash and old.editModeHash == msg.emHash then
        pack.editMode, pack.editModeName, pack.editModeHash = old.editMode, old.editModeName, old.editModeHash
    end
    -- Recommended addon list: plain text only.
    if type(msg.addons) == "table" then
        pack.addons = {}
        for key, e in pairs(msg.addons) do
            if type(key) == "string" and type(e) == "table" and type(e.title) == "string" then
                local folders = {}
                for _, fo in ipairs(type(e.folders) == "table" and e.folders or {}) do
                    if type(fo) == "string" then folders[#folders + 1] = fo end
                end
                local function str(v) return type(v) == "string" and v or nil end
                pack.addons[key] = { title = e.title, version = str(e.version), curse = str(e.curse),
                    wago = str(e.wago), wowi = str(e.wowi), website = str(e.website), folders = folders }
            end
        end
    end
    ST.CleanPackFields(pack)   -- the same check a saved setup gets at load
    if scope then
        local label = msg.meta.label
        pack.scope = scope
        pack.label = type(label) == "string" and label:gsub("[%c|]", ""):sub(1, 60) or scope
    end
    ST.db.received[key] = pack
    TrimReceived(key)
    return pack
end

---------------------------------------------------------------------------
-- Message handling
---------------------------------------------------------------------------
local handlers = {}
SH.handlers = handlers   -- other modules add their own message types here

-- One player can only offer so often: a few at once, then one every ten seconds.
local function MayOffer(sender, dist)
    if dist == "LOOP" then return true end
    local now = GetTime()
    local b = offerRate[sender]
    if not b then
        if offerRated >= 64 then offerRate, offerRated = {}, 0 end
        b = { tokens = 6, at = now }
        offerRate[sender], offerRated = b, offerRated + 1
    end
    b.tokens = math.min(6, b.tokens + (now - b.at) / 10)
    b.at = now
    if b.tokens < 1 then
        Trace("ignored", "offers-too-fast", sender)
        return false
    end
    b.tokens = b.tokens - 1
    return true
end

-- Room for one more offer: the oldest finished one goes first, then the oldest unanswered one (a player
-- you don't trust before one you do). A transfer under way is never dropped.
local function MakeRoom(sender)
    SweepIncoming()
    if SH.incoming[sender] then return true end
    local held, pick, pickRank, pickAt = 0, nil, nil, nil
    for other, inc in pairs(SH.incoming) do
        held = held + 1
        local rank = ENDED[inc.stage] and 1 or inc.stage == "asking" and (ST.db.trusted[other] and 3 or 2)
        local at = inc.ended or inc.started or 0
        if rank and (not pick or rank < pickRank or (rank == pickRank and at < pickAt)) then
            pick, pickRank, pickAt = other, rank, at
        end
    end
    if held < SH.HELD_MAX then return true end
    if not pick then return false end
    SH.incoming[pick] = nil
    return true
end

local function Count(v) return type(v) == "number" and v >= 0 and v < 2 ^ 31 end

-- What an offer has to look like before it is held or shown.
local function WellFormed(msg)
    return type(msg.id) == "string" and #msg.id <= 24 and Validate(msg.tables)
        and (msg.label == nil or (type(msg.label) == "string" and #msg.label <= 200))
        and (msg.scope == nil or type(msg.scope) == "string")
        and (msg.addons == nil or Count(msg.addons))
        and (msg.bytes == nil or Count(msg.bytes))
end

handlers.offer = function(sender, msg, dist)
    if not MayOffer(sender, dist) then return end
    local route = RouteFromArrival(dist, sender)
    if not R:Enabled("acceptSetups") then
        Send(sender, { t = "reply", id = msg.id, accept = false, reason = "off" }, "ALERT", route)
        return
    end
    if msg.p ~= PROTOCOL then
        Send(sender, { t = "reply", id = msg.id, accept = false, reason = "version" }, "ALERT", route)
        return
    end
    if not WellFormed(msg) then
        SH.lastDropped = ("offer from %s was not well formed"):format(tostring(sender))
        SH.droppedCode = "offer-malformed"
        Trace("ignored", SH.droppedCode, sender)
        return
    end
    if not MakeRoom(sender) then return end
    if msg.addons then msg.addons = math.floor(msg.addons) end
    SH.incoming[sender] = { id = msg.id, offer = msg, stage = "asking", got = 0, expected = 0, route = route, parts = {}, started = GetTime() }
    Trace("offer-received", "via " .. tostring(dist), sender)
    Changed()
    if ST.db.trusted[sender] then
        SH:Respond(sender, true)
    elseif R.Window then
        R.Window:AskAccept(sender, msg)
    end
end

handlers.reply = function(sender, msg)
    local o = SH.outgoing
    if not o or o.id ~= msg.id or not SH.SameName(o.target, sender) then
        SH.lastDropped = ("reply ignored (sending=%s, id %s vs %s, from %s vs %s)"):format(
            tostring(o and o.stage), tostring(o and o.id), tostring(msg.id), tostring(sender), tostring(o and o.target))
        SH.droppedCode = "reply-not-for-current-transfer"
        Trace("ignored", SH.droppedCode, sender)
        return
    end
    if not msg.accept then
        o.stage = "failed"
        o.reason = (msg.reason == "off" and "They've turned off receiving configurations.")
            or (msg.reason == "version" and "They need to update TwichUI.")
            or "They declined."
        Code(o, (msg.reason == "off" and "declined-receiving-off") or (msg.reason == "version" and "declined-version") or "declined", sender)
        Changed()
        return
    end
    if type(msg.want) ~= "table" then
        SH.lastDropped = "reply without a want list"
        SH.droppedCode = "reply-without-want-list"
        Trace("ignored", SH.droppedCode, sender)
        return
    end
    Trace("offer-accepted", nil, sender)
    -- Even when nothing is new we still send the (small) list, so addons you
    -- removed from your setup disappear on their side too.
    local ok, err
    if o.kind == "layout" then ok, err = pcall(SH.SendLayoutData, o) else ok, err = pcall(SendData, o, msg.want, msg.wantEM) end
    if not ok then
        o.stage = "failed"
        o.reason = "Couldn't package your configuration: " .. tostring(err)
        Code(o, "packaging-failed", sender)
        Changed()
        Fail("packaging your configuration", err)
    end
end

handlers.incoming = function(sender, msg)
    local inc = SH.incoming[sender]
    if not inc or inc.id ~= msg.id then return end
    if inc.kind == "layout" then
        -- the announced size is the pieces with their headers; it may not be more than the offer allowed
        local size = tonumber(msg.size)
        if not size or size < 1 or size > SH.LAYOUT_MAX_WIRE + 1024 then
            inc.stage = "failed"; inc.reason = "The package is larger than it said it would be."
            Code(inc, "layout-size", sender)
            Changed()
            return
        end
    elseif (tonumber(msg.size) or 0) > SH.SETUP_MAX_WIRE + 1024 then
        inc.stage = "failed"; inc.reason = "Their configuration is larger than TwichUI takes."
        Code(inc, "setup-size", sender)
        Changed()
        return
    end
    inc.stage = "receiving"
    inc.expected = tonumber(msg.size) or 0
    inc.got = 0
    inc.lanes = inc.lanes or {}
    inc.last = GetTime()
    Changed()
end

handlers.data = function(sender, msg)
    local inc = SH.incoming[sender]
    if not inc or inc.id ~= msg.id or (inc.stage ~= "receiving" and inc.stage ~= "waiting") then return end
    if type(msg.meta) ~= "table" or not Validate(msg.keep) or not Validate(msg.tables, true) then
        inc.stage = "failed"; inc.reason = "The configuration arrived damaged. Ask them to send again."
        Code(inc, "data-invalid", sender)
        Changed()
        return
    end
    StoreReceived(sender, msg)
    Trace("received-and-stored", nil, sender)
    inc.stage = "done"
    inc.got = inc.expected
    Send(sender, { t = "done", id = msg.id }, "ALERT", inc.route)
    Changed()
    if R.Window then R.Window:Received(sender) end
end

handlers.done = function(sender, msg)
    local o = SH.outgoing
    if o and o.id == msg.id and SH.SameName(o.target, sender) then
        o.stage = "done"
        Trace("delivery-confirmed", "the other side answered done", sender)
        Changed()
        if o.kind == "layout" then R.Print("%s has your layout package now. It is stored, not installed: they install it themselves.", SH.Short(sender))
        else R.Print("%s has your addon configuration now.", SH.Short(sender)) end
    end
end

---------------------------------------------------------------------------
-- Layout packages (docs/layouts/publishing.md)
-- A published layout package travels on the same routes, lanes, throttling and watchdogs as a setup, with message types of
-- its own, so a TwichUI that doesn't know them ignores them. What is different, on purpose:
--   * the player is always asked, whatever else they allowed (no "always accept from this player"), and a size over
--     SH.LAYOUT_MAX_WIRE is declined before the question;
--   * receiving only STORES it. The package is checked by TwichUI_Layouts (loaded for that), kept as a copy in the layouts
--     record and never applied, installed or even composed; installing is the layout setup's, behind its own question;
--   * who sent it is the game's word (the sender of the message), never a field of the package: the offer's own name,
--     if any, is ignored, and what the offer says (package, revision, size, fingerprint) must match what arrives;
--   * the bytes sent are the stored copy exactly.
---------------------------------------------------------------------------
local function PlainText(s, max)
    if type(s) == "string" and #s >= 1 and #s <= max and not s:find("[%c|]") then return s end
end

handlers.layoutoffer = function(sender, msg, dist)
    if not MayOffer(sender, dist) then return end
    local route = RouteFromArrival(dist, sender)
    if not R:Enabled("acceptSetups") then
        Send(sender, { t = "reply", id = msg.id, accept = false, reason = "off" }, "ALERT", route)
        return
    end
    if msg.p ~= PROTOCOL then
        Send(sender, { t = "reply", id = msg.id, accept = false, reason = "version" }, "ALERT", route)
        return
    end
    local size = tonumber(msg.size)
    if type(msg.id) ~= "string" or #msg.id > 24 or not size or size % 1 ~= 0 or size < 3
        or type(msg.hash) ~= "string" or #msg.hash > 48 or type(msg.pkg) ~= "string" or #msg.pkg > 64
        or tonumber(msg.revision) == nil then
        SH.lastDropped = ("layout offer from %s was not well formed"):format(tostring(sender))
        SH.droppedCode = "layout-offer-malformed"
        Trace("ignored", SH.droppedCode, sender)
        return
    end
    if size > SH.LAYOUT_MAX_WIRE then
        Send(sender, { t = "reply", id = msg.id, accept = false, reason = "size" }, "ALERT", route)
        Trace("ignored", "layout-offer-too-large", sender)
        return
    end
    local inc = { id = msg.id, kind = "layout", stage = "asking", got = 0, expected = 0, route = route, parts = {}, started = GetTime(),
        offer = { pkg = msg.pkg, revision = tonumber(msg.revision), hash = msg.hash, size = size,
            title = PlainText(msg.title, 80), by = PlainText(msg.by, 40), variants = tonumber(msg.variants) } }
    if not MakeRoom(sender) then return end
    SH.incoming[sender] = inc
    Trace("layout-offer-received", "via " .. tostring(dist), sender)
    Changed()
    local o = inc.offer
    local text = ("%s wants to send you a layout package: \"%s\", revision %d, about %d KB%s.\n\n"
        .. "Receiving only stores it. Nothing is installed or changed until you open the layout setup (/tui layout) and install "
        .. "it yourself, and you can restore your previous setup afterwards. The package is checked first, and discarded if it "
        .. "fails."):format(SH.Short(sender), o.title or o.pkg, o.revision, math.max(1, math.floor(o.size / 1024 + 0.5)),
        o.by and (" (labelled \"" .. o.by .. "\" by its author)") or "")
    R.Interact.Confirm("TWICHUI_LAYOUT_OFFER", text, function() SH:Respond(sender, true) end,
        { accept = "Receive", cancel = "Decline", onCancel = function() SH:Respond(sender, false) end })
    C_Timer.After(OFFER_TIMEOUT, function()
        if SH.incoming[sender] == inc and inc.stage == "asking" then
            if StaticPopup_Hide then StaticPopup_Hide("TWICHUI_LAYOUT_OFFER") end
            pcall(SH.Respond, SH, sender, false)
            inc.reason = "You didn't answer in time."
        end
    end)
end

-- Called by Respond for a layout offer. accept: the player's answer.
function SH.RespondLayout(sender, inc, accept)
    if not accept then
        inc.stage = "declined"
        Send(sender, { t = "reply", id = inc.id, accept = false }, "ALERT", inc.route)
        Changed()
        return
    end
    inc.stage = "waiting"
    inc.parts = 0
    inc.last = GetTime()
    local okSend, err = pcall(Send, sender, { t = "reply", id = inc.id, accept = true, want = {}, wantEM = false }, "ALERT", inc.route)
    if not okSend then Fail("sending your answer", err) end
    Changed()
    local id = inc.id
    local function watchdog()
        local cur = SH.incoming[sender]
        if not cur or cur.id ~= id or TERMINAL[cur.stage] then return end
        if GetTime() - (cur.last or 0) > DATA_TIMEOUT then
            cur.stage = "failed"; cur.reason = "The transfer stopped. Ask them to send again."
            cur.lanes = nil
            Code(cur, "receive-stalled", sender)
            Changed()
        else
            C_Timer.After(5, watchdog)
        end
    end
    C_Timer.After(5, watchdog)
end

-- The sender's side, once the offer was accepted: the stored bytes, exactly, over the lanes.
function SH.SendLayoutData(o)
    local wire = LibDeflate:DecodeForPrint(o.entry.blob)
    if not wire or #wire > SH.LAYOUT_MAX_WIRE then error("the stored package can't be read") end
    o.parts = 1
    SH.SendLanes(o, wire)
end

-- The receiver's side, once the pieces are unpacked: msg = { t = "layoutdata", env }, joined = the bytes as they arrived.
-- Checks and stores it (TwichUI_Layouts), a frame later, so the work is not done inside the message callback.
function SH.LayoutReceived(sender, inc, msg, joined)
    local function Refuse(reason, code)
        inc.stage = "failed"; inc.reason = reason
        Code(inc, code, sender)
        Changed()
    end
    if #joined ~= inc.offer.size then return Refuse("The package that arrived wasn't the size it was offered at.", "layout-size-mismatch") end
    local L = R.LayoutsLauncher
    local loaded, why = L.Load()
    if not loaded then return Refuse(L.Explain(why), "layout-tools-unavailable") end
    inc.stage = "checking"
    Changed()
    -- The check (a whole package validated, about 0.1 s offline in one frame) waits while the player is in combat: what
    -- waits is this one unpacked package per sender, already bounded, and nothing is applied either way (RH-1).
    local function Check()
        if SH.incoming[sender] ~= inc or inc.stage ~= "checking" then return end
        if InCombatLockdown() then
            inc.last, inc.waiting = GetTime(), "combat"   -- not stalled: the watchdog leaves it
            C_Timer.After(2, Check)
            return
        end
        inc.waiting = nil
        local ok, entry, code, problems = pcall(R.Layouts.Receive, msg, joined, { sender = sender, offer = inc.offer })
        if SH.incoming[sender] ~= inc or inc.stage ~= "checking" then return end
        if not ok then
            Refuse("TwichUI couldn't check the package.", "layout-check-error")
            Fail("checking the layout package", entry)
            return
        end
        if not entry then
            -- Receive gives a reason code, and for a package that failed its checks the problems
            local words = problems and R.Layouts.Pub.Explain(problems, 2) or {}
            local why = code == "full" and "There is no room to keep it; remove a stored package first"
                or code == "mismatch" and "It isn't the package that was offered"
                or ("It isn't a usable layout package" .. (#words > 0 and (": " .. table.concat(words, "; ")) or ""))
            Refuse(why .. ". It was discarded.", "layout-" .. tostring(code))
            return
        end
        inc.stage = "done"
        inc.got = inc.expected
        Trace("layout-stored", nil, sender)
        Send(sender, { t = "done", id = inc.id }, "ALERT", inc.route)
        Changed()
        R.Print("Received the layout package \"%s\" (revision %d) from %s. It is stored, and nothing was installed. /tui layout shows it.",
            entry.title or entry.id, entry.revision, SH.Short(sender))
    end
    C_Timer.After(0, Check)
end

-- Unpacking costs time before anything about the message can be checked, and LibDeflate has no output limit, so
-- what is limited is how often one player can ask for it. A player whose message expands too far is not read
-- again this session.
local buckets, senders, bloated, strangersUntil = {}, 0, {}, 0
local function Stranger(sender, dist)
    if dist ~= "WHISPER" then return false end
    if (ST.db and ST.db.trusted[sender]) or SH.incoming[sender] then return false end
    if SH.outgoing and SH.SameName(SH.outgoing.target, sender) then return false end
    return not (InMyGroup(sender) or InMyGuild(sender))
end
local function MayRead(sender, dist)
    if dist == "LOOP" then return true end
    if bloated[sender] then return false, "muted-sender" end
    local now = GetTime()
    if now < strangersUntil and Stranger(sender, dist) then return false, "strangers-paused" end
    local b = buckets[sender]
    if not b then
        if senders >= MAX_SENDERS then buckets, senders = {}, 0 end
        b = { tokens = CONTROL_BURST, at = now }
        buckets[sender], senders = b, senders + 1
    end
    b.tokens = math.min(CONTROL_BURST, b.tokens + (now - b.at) * CONTROL_REFILL)
    b.at = now
    if b.tokens < 1 then return false, "sender-too-fast" end
    b.tokens = b.tokens - 1
    return true
end

-- A value the game hides can't be read or compared, so a message carrying one is left alone.
local function Restricted(a, b, c)
    return issecretvalue and (issecretvalue(a) or issecretvalue(b) or issecretvalue(c)) and true or false
end

OnControl = function(_, text, dist, sender)
    if Restricted(text, dist, sender) then return end
    sender = SH.FullName(sender)
    if type(text) ~= "string" or #text > MAX_CONTROL then
        SH.lastDropped = ("oversized message from %s"):format(tostring(sender))
        SH.droppedCode = "control-too-large"
        Trace("ignored", SH.droppedCode, sender)
        return
    end
    local may, whyNot = MayRead(sender, dist)
    if not may then
        SH.lastDropped = ("unread message from %s (%s)"):format(tostring(sender), whyNot)
        SH.droppedCode = whyNot
        Trace("ignored", whyNot, sender)
        return
    end
    local okDecode, msg, tooBig = pcall(Decode, text)
    if not okDecode then Fail("reading a message", msg) return end
    if tooBig then
        bloated[sender], strangersUntil = true, GetTime() + STRANGER_PAUSE
        SH.lastDropped = ("a message from %s unpacked far larger than any real one"):format(tostring(sender))
        SH.droppedCode = "control-expanded"
        Trace("ignored", SH.droppedCode, sender)
        return
    end
    if not msg or type(msg.t) ~= "string" then
        SH.lastDropped = ("undecodable message from %s (%d bytes)"):format(tostring(sender), #text)
        SH.droppedCode = "undecodable-message"
        Trace("ignored", SH.droppedCode, sender)
        return
    end
    -- TEMPORARY (commtest): diagnostic types ignore the sharing switches; they carry no private data.
    local isDiag = SH.DIAG_TYPES[msg.t]
    local isGroupType = SH.GROUP_TYPES[msg.t] or msg.t == "probe" or isDiag
    if not isGroupType and not SH.REPORT_TYPES[msg.t] and not R:Enabled("setupSharing") then return end
    if not isDiag and not AllowedFor(msg.t, dist) then return end
    SH.lastSeen = ("%s from %s via %s"):format(msg.t, tostring(sender), tostring(dist))
    SH.seenType, SH.seenDist, SH.seenAt = msg.t, dist, GetTime()
    -- Broadcasts (group check) are for everyone except their sender.
    if msg.to == "*" and isGroupType then
        if dist ~= "LOOP" and SH.SameName(sender, SH.SelfName()) then return end
    -- Group and guild messages reach everyone; only handle ones meant for us.
    elseif not SH.SameName(msg.to, SH.SelfName()) then
        SH.lastDropped = ("%s addressed to %s, not you"):format(msg.t, tostring(msg.to))
        SH.droppedCode = "addressed-to-someone-else"
        return
    end
    local h = handlers[msg.t]
    if h then
        local ok, err = pcall(h, sender, msg, dist)
        if not ok then Fail("handling " .. msg.t, err) end
    end
end

-- Data lanes: "<id>:<index>:<count>:<piece>". Pieces are kept only for a
-- transfer we accepted from that sender; everything else is ignored.
OnLane = function(_, text, dist, sender)
    if Restricted(text, dist, sender) then return end
    if not R:Enabled("setupSharing") then return end
    if not SH.Receivable(dist) then return end
    sender = SH.FullName(sender)
    local inc = SH.incoming[sender]
    if not inc or (inc.stage ~= "receiving" and inc.stage ~= "waiting") then return end
    local id, idx, n, rest = text:match("^(%d+):(%d+):(%d+):()")
    if not id or id ~= inc.id then return end
    idx, n = tonumber(idx), tonumber(n)
    if not idx or not n or n < 1 or n > #LANES or idx < 1 or idx > n then return end
    inc.lanes = inc.lanes or {}
    -- bounded as it arrives: one count of pieces, and no more bytes than a transfer of this kind may be
    local layout = inc.kind == "layout"
    if inc.laneCount and inc.laneCount ~= n then return end
    inc.laneCount = n
    local had = inc.lanes[idx] and #inc.lanes[idx] or 0
    inc.laneBytes = (inc.laneBytes or 0) - had + (#text - rest + 1)
    if inc.laneBytes > (layout and SH.LAYOUT_MAX_WIRE or SH.SETUP_MAX_WIRE) + 1024 then
        inc.lanes, inc.stage = nil, "failed"
        inc.reason = layout and "The package is larger than it said it would be." or "Their configuration is larger than TwichUI takes."
        Code(inc, layout and "layout-size" or "setup-size", sender)
        Changed()
        return
    end
    inc.lanes[idx] = text:sub(rest)
    inc.last = GetTime()
    for i = 1, n do if not inc.lanes[i] then return end end
    local joined = table.concat(inc.lanes, "", 1, n)
    inc.lanes = nil
    inc.stage = "unpacking"
    inc.last = GetTime()
    Changed()
    -- The unpacking finishes a few frames later. If the transfer was settled meanwhile (stalled, cancelled,
    -- sharing turned off, a newer offer from the same player), its late result is ignored, not stored.
    local function Current() return SH.incoming[sender] == inc and inc.stage == "unpacking" end
    DecodeBig(joined, function(msg)
        if not Current() then R.Life.Note("cancelled-stale-transfer") Trace("ignored", "late-result-after-settle", sender) return end
        inc.last = GetTime()
        if inc.kind == "layout" then
            if msg.t ~= "layoutdata" then error("damaged data block") end
            local okL, errL = pcall(SH.LayoutReceived, sender, inc, msg, joined)
            if not okL then Fail("storing the layout package", errL) end
            return
        end
        if msg.t ~= "data" then error("damaged data block") end
        inc.stage = "receiving"   -- handlers.data expects an active transfer
        local ok, err = pcall(handlers.data, sender, msg)
        if not ok then Fail("storing the configuration", err) end
    end, function(err)
        if not Current() then R.Life.Note("cancelled-stale-transfer") return end
        inc.stage = "failed"; inc.reason = "The configuration arrived damaged. Ask them to send again."
        if inc.kind == "layout" and tostring(err):find("too large", 1, true) then
            inc.reason = "The package unpacked to more than a layout package can be, so it was discarded."
            Code(inc, "layout-unpack-size", sender)
        else
            Code(inc, "unpack-failed", sender)
        end
        Changed()
        -- a layout package is bounded input from another player: damaged bytes end the transfer and are not raised as an error
        if inc.kind ~= "layout" then Fail("unpacking the configuration", err) end
    end, inc.kind == "layout" and SH.LAYOUT_DECODE or SH.SETUP_DECODE)
end

AceComm:RegisterComm(PREFIX, OnControl)
receivers = receivers + 1
for _, lane in ipairs(LANES) do
    AceComm:RegisterComm(lane, OnLane)
    receivers = receivers + 1
end

-- For /tui diagnostics: the transfer code's state with no names, messages or payloads. Reads only.
-- Other players appear as P1, P2 ... within this snapshot only.
function SH.Snapshot()
    local label = R.Diag and R.Diag.NewLabeler("P") or function() return "P?" end
    local now = GetTime()
    local function Age(t) return t and math.floor(now - t) or nil end
    local snap = {
        transport = SH.Transport(), receivers = receivers, receiversExpected = 1 + #LANES,
        prefixes = {}, blocked = SH.Blocked(), realmless = SH.Realmless(),
        offerTimeout = OFFER_TIMEOUT, dataTimeout = DATA_TIMEOUT, watchdog = watchdog ~= nil,
        incoming = {}, seenType = SH.seenType, seenDist = SH.seenDist, seenAge = Age(SH.seenAt),
        droppedCode = SH.droppedCode, errorWhere = SH.errorWhere,
    }
    local registered = C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered
    for _, prefix in ipairs({ PREFIX, unpack(LANES) }) do
        local state = "unknown"
        if registered then
            local ok, result = pcall(registered, prefix)
            state = ok and (result and "registered" or "not registered") or "unknown"
        end
        snap.prefixes[#snap.prefixes + 1] = { prefix = prefix, state = state }
    end
    local o = SH.outgoing
    if o then
        snap.outgoing = { peer = label(o.target), stage = o.stage, route = o.route and o.route[1], sent = o.sent, total = o.total,
            age = Age(o.started), idle = Age(o.last), code = o.code, selfTest = SH.SameName(o.target, SH.SelfName()) }
    end
    local peers = {}
    for sender in pairs(SH.incoming) do peers[#peers + 1] = sender end
    table.sort(peers)
    for _, sender in ipairs(peers) do
        local inc = SH.incoming[sender]
        snap.incoming[#snap.incoming + 1] = { peer = label(sender), kind = inc.kind or "setup", stage = inc.stage, route = inc.route and inc.route[1],
            got = inc.got, expected = inc.expected, age = Age(inc.started), idle = Age(inc.last), code = inc.code }
    end
    return snap
end

-- Receive progress: count raw chunks on the data lanes as they arrive.
R:On("CHAT_MSG_ADDON", function(prefix, text, _, sender)
    if Restricted(prefix, text, sender) then return end
    if not LANE_SET[prefix] then return end
    local inc = SH.incoming[SH.FullName(sender)]
    if inc and inc.stage == "receiving" then
        inc.got = inc.got + #text
        inc.last = GetTime()
        if not inc.tick or GetTime() - inc.tick > 0.25 then inc.tick = GetTime(); Changed() end
    end
end)

-- "No player named 'X' is currently playing." The game prints one per
-- message chunk. Turn it into a single clear failure and hide the repeats.
local notFoundPattern
if type(ERR_CHAT_PLAYER_NOT_FOUND_S) == "string" then
    notFoundPattern = "^" .. ERR_CHAT_PLAYER_NOT_FOUND_S:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
end
-- ChatFrame_AddMessageEventFilter is only a deprecation fallback on current clients.
local AddMessageEventFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
if notFoundPattern and AddMessageEventFilter then
    AddMessageEventFilter("CHAT_MSG_SYSTEM", function(_, _, msg)
        if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return false end
        local who = msg:match(notFoundPattern)
        if not who then return false end
        if R.Support and R.Support.PlayerNotFound and R.Support.PlayerNotFound(who) then return true end
        local o = SH.outgoing
        if o and SH.SameName(o.target, who) then
            if o.stage == "offered" or o.stage == "sending" then
                o.stage = "failed"
                o.reason = SH.Realmless()
                    and ("Couldn't find %s. Check the full name (first and last) and that they're online."):format(SH.Short(o.target))
                    or ("Couldn't find %s. Check the name and that they're online."):format(SH.Short(o.target))
                Code(o, "player-not-found", o.target)
                Changed()
            end
            return true
        end
        for sender, inc in pairs(SH.incoming) do
            if SH.SameName(sender, who) and inc.stage ~= "done" then return true end
        end
        return false
    end)
end

