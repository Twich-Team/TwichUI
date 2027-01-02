-- What one unit's cast bar is doing, and how a cast ended. No frames and no client calls.
--
-- The client reports an ending as several events in no promised order, so each is only noted; Resolve reads them
-- together once they have all arrived. Events about any other cast (by castBarID) are ignored, so a late one can
-- never clear a newer cast.
--
--   flow:Begin(mode, id)            a cast or channel started
--   flow:Event(kind, id, byOther)   "succeeded", "stopped", "failed" or "interrupted"; true when it needs resolving
--   flow:Resolve()                  nil, "success", "interrupted", "failed", "cancelled" or "done"
--   flow:Keep()                     the client says it is still going: forget the notes of an ending
--
-- "interrupted" is only said when the client names who did it. "done" is the end of a channel: the client gives no
-- way to tell a finished one from one the player broke off.
local V = TwichUI.PersonalVitals

local F = {}
F.__index = F
V.CastFlow = F

function F.New() return setmetatable({ active = false }, F) end

function F:Keep()
    self.stopped, self.failed, self.interrupted, self.byOther = nil, nil, nil, nil
end

function F:Begin(mode, id)
    self:Keep()
    self.succeeded = nil
    self.mode, self.id, self.active, self.outcome = mode, id, true, nil
end

function F:Reset()
    self:Keep()
    self.succeeded = nil
    self.mode, self.id, self.active, self.outcome = nil, nil, false, nil
end

function F:Event(kind, id, byOther)
    if not self.active then
        -- the reason can follow the stop: a quiet dismissal may still turn out to be an interruption or a failure
        if self.outcome ~= "cancelled" and self.outcome ~= "done" then return false end
        if self.id == nil or id ~= self.id then return false end
        if not (kind == "failed" or (kind == "interrupted" and byOther)) then return false end
        self.active, self.outcome = true, nil
    elseif self.id ~= nil and id ~= self.id then
        return false
    end
    -- a channel "succeeds" as it starts
    if kind == "succeeded" and self.mode == "channel" then return false end
    self[kind] = true
    if byOther then self.byOther = true end
    return true
end

function F:Resolve()
    if not self.active then return nil end
    local outcome
    if self.byOther then outcome = "interrupted"
    elseif self.failed then outcome = "failed"
    elseif self.succeeded then outcome = "success"
    elseif self.stopped or self.interrupted then outcome = self.mode == "channel" and "done" or "cancelled"
    else return nil end
    self:Keep()
    self.succeeded = nil
    self.active, self.outcome = false, outcome
    return outcome
end
