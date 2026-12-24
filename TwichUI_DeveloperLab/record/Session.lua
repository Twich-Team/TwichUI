-- TwichUI Developer Lab: recording in the game. Opt-in: nothing is registered until you start one, and everything is
-- unregistered when it stops. Recordings are kept in this addon's own saved data and become scenarios to replay.
local R = TwichUI
local DL = R.DevLab
local S = {}
DL.Session = S

S.KEEP = 5
local recorder, frame, ticker

local function Store()
    TwichUIDeveloperLabDB = type(TwichUIDeveloperLabDB) == "table" and TwichUIDeveloperLabDB or {}
    TwichUIDeveloperLabDB.recordings = TwichUIDeveloperLabDB.recordings or {}
    return TwichUIDeveloperLabDB.recordings
end

local function Stamp() return date and date("%Y-%m-%d %H:%M:%S") or "recording" end

-- every kept recording as a scenario in the list
function S.Register()
    for _, id in ipairs({ unpack(DL.scenarioOrder) }) do
        if id:find("^recording%.") then DL.Remove(id) end
    end
    for i, rec in ipairs(Store()) do
        local def = DL.Fixture.Scenario(rec, "recording." .. i, DL.Fixture.Title(rec))
        if def then DL.Scenario(def) end
    end
end

function S.Recording() return recorder ~= nil and recorder.recording end
function S.Count() return recorder and #recorder.events or 0 end
function S.List() return Store() end

function S.Start()
    if S.Recording() then return false, "already recording" end
    recorder = DL.Recorder.New(DL.Recorder.LiveApi())
    recorder:Start()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", function(_, event, ...)
            if event == "PLAYER_LOGOUT" then S.Stop() return end
            local ok, err = pcall(recorder.Handle, recorder, event, ...)
            if not ok then
                S.errors = (S.errors or 0) + 1
                if S.errors == 1 then R.Fault("developer lab recorder", err) end
            end
        end)
    end
    for _, e in ipairs(DL.Recorder.EVENTS) do
        if DL.Recorder.PLAYER_ONLY[e] then pcall(frame.RegisterUnitEvent, frame, e, "player")
        else pcall(frame.RegisterEvent, frame, e) end
    end
    frame:RegisterEvent("PLAYER_LOGOUT")   -- a reload keeps what was recorded
    ticker = C_Timer.NewTimer(DL.Recorder.MAX_SECONDS, function() S.Stop() end)
    return true
end

function S.Mark(label)
    if not S.Recording() then return false, "not recording" end
    recorder:Mark(label)
    return true
end

function S.Stop()
    if not S.Recording() then return false, "not recording" end
    frame:UnregisterAllEvents()
    if ticker then ticker:Cancel(); ticker = nil end
    local rec = recorder:Stop()
    rec.created = Stamp()
    local list = Store()
    list[#list + 1] = rec
    while #list > S.KEEP do table.remove(list, 1) end
    S.Register()
    return true, rec
end

function S.Rename(i, name)
    local rec = Store()[i]
    if not rec then return end
    name = tostring(name or ""):gsub("|", ""):match("^%s*(.-)%s*$"):sub(1, 40)
    rec.title = name ~= "" and name or nil
    S.Register()
end

function S.Delete(i)
    table.remove(Store(), i)
    S.Register()
end

-- the frozen fixture of a kept recording, as Lua source for tests/fixtures/devlab/
function S.FixtureText(i)
    local rec = Store()[i]
    if not rec then return nil end
    local def = DL.Fixture.Scenario(rec, "fixture.recording-" .. i, rec.created)
    local frozen = DL.Fixture.Freeze(def)
    frozen.category = "fixtures"
    return DL.Fixture.Lua(frozen)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name ~= "TwichUI_DeveloperLab" then return end
    self:UnregisterAllEvents()
    S.Register()
end)
