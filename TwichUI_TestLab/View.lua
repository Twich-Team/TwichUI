-- TwichUI Test Lab: the words for a result (R.TestLab.View)
-- PURE presentation logic: it turns one of the runner's records into the word, duration and details the Developer Lab shows. No frame,
-- no game call, no clock, no saved value, and it never changes a record. It invents nothing: a detail is what the case recorded, and a
-- field the case did not record is simply absent.
--
--   V.Kind(r), V.Word(r), V.Duration(ms)
--   V.Details(r)                        what the details panel shows for one result

local R = TwichUI
local TL = R.TestLab
local V = {}
TL.View = V

local RP = TL.Report

local KIND_WORD = { synthetic = "Synthetic", client = "Client", guided = "Guided" }
V.KIND_WORD = KIND_WORD
V.KIND_NOTE = {
    synthetic = "Our code, run in this game's Lua on made-up data.",
    client = "Observed in this game client.",
    guided = "Observed with your help (a pointer probe).",
}
local WORD = { pass = "Pass", fail = "Fail", error = "Error", skipped = "Skipped", timeout = "Timeout", stopped = "Stopped", pending = "Waiting", running = "Running" }
-- A guided case is not a function that is running: it is waiting for a person, or the person skipped it, or the observation was cancelled part
-- way. The words say which, so a skipped step is never mistaken for a completed measurement.
local GUIDED_WORD = { running = "Your turn", skipped = "Skipped", stopped = "Cancelled", pass = "Measured" }

---------------------------------------------------------------------------
-- Words
---------------------------------------------------------------------------
function V.Kind(r)
    if r.class == "guided" or r.label == "guided" then return "guided" end
    if r.label == "synthetic" or (r.label == nil and r.class == "pure") then return "synthetic" end
    return "client"
end

function V.Word(r)
    if r.class == "guided" or r.label == "guided" then
        if r.status == "stopped" and r.ms == nil then return "Not run" end
        if GUIDED_WORD[r.status] then return GUIDED_WORD[r.status] end
    end
    return WORD[r.status] or tostring(r.status)
end

function V.Duration(ms)
    if type(ms) ~= "number" or ms ~= ms then return "" end
    if ms < 1000 then return ("%.1f ms"):format(ms) end
    if ms < 60000 then return ("%.2f s"):format(ms / 1000) end
    local s = math.floor(ms / 1000 + 0.5)
    return ("%d min %02d s"):format(math.floor(s / 60), s % 60)
end

local function Plural(n, one, many) return n == 1 and one or many end

---------------------------------------------------------------------------
-- The details of one result
---------------------------------------------------------------------------
-- Seeds named in the evidence ("seed 7100008"): quoted from what the case wrote, never guessed. At most four.
function V.Seeds(texts)
    local out, seen = {}, {}
    for _, text in ipairs(texts) do
        for n in tostring(text):gmatch("[Ss]eed (%d+)") do
            if not seen[n] and #out < 4 then seen[n] = true; out[#out + 1] = n end
        end
    end
    return out
end

local MAX_FACTS = 14

function V.Details(r)
    local d = { id = r.id, status = r.status, word = V.Word(r), kind = V.Kind(r), ms = r.ms, checks = r.checks, facts = {}, notes = {}, fails = {} }
    d.kindWord, d.kindNote = KIND_WORD[d.kind], V.KIND_NOTE[d.kind]
    d.duration = V.Duration(r.ms)
    for _, f in ipairs(r.fails or {}) do d.fails[#d.fails + 1] = RP.Clean(f, 400) end
    for i, f in ipairs(r.facts or {}) do
        if i > MAX_FACTS then d.moreFacts = #r.facts - MAX_FACTS break end
        d.facts[#d.facts + 1] = { RP.Clean(f[1], 60), RP.Clean(f[2], 80) }
    end
    for _, n in ipairs(r.notes or {}) do d.notes[#d.notes + 1] = RP.Clean(n, 400) end
    local detail = r.detail and RP.Clean(r.detail, 400) or nil
    local s = r.status
    if s == "fail" then
        d.headline = d.fails[1] or detail or "A check failed."
        if r.failed and r.failed > #d.fails then d.hidden = r.failed - #d.fails end   -- the case records at most 8 failure lines
    elseif s == "pass" then
        d.headline = r.checks and r.checks > 0 and ("%d %s passed."):format(r.checks, Plural(r.checks, "check", "checks")) or "Passed."
        if detail then d.body = detail end   -- a late note, for one
    elseif s == "error" then
        d.headline, d.body = "The case raised an error before it finished.", detail
    elseif s == "timeout" then
        d.headline = detail or "The case did not finish within its budget."
    elseif s == "skipped" then
        d.headline = detail or "Skipped."
    elseif s == "stopped" then
        d.headline = detail or "It did not run to the end."
    elseif s == "running" then
        d.headline = d.kind == "guided" and "Waiting for you: follow the prompt at the top of the screen." or "Running now."
    else
        d.headline = "Waiting to run."
    end
    local sources = { d.headline }
    for _, f in ipairs(d.fails) do sources[#sources + 1] = f end
    for _, n in ipairs(d.notes) do sources[#sources + 1] = n end
    d.seeds = V.Seeds(sources)
    return d
end
