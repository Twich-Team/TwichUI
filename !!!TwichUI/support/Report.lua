-- TwichUI Support Center: the report format. One schema for what is copied, what is sent and what arrives.
-- A received report is another player's text: every field is checked and cut to size, and nothing in it is ever run.

local R = TwichUI
local S = R.Support
local P = {}
S.Report = P
P.SCHEMA = 1

local LIMIT = { message = 2000, stack = 6000, note = 500, crumb = 120, short = 120 }

local function When(t)
    if not t or t <= 0 or not date then return "not recorded" end
    return date("!%Y-%m-%d %H:%M:%S UTC", t)
end
P.When = When

local KINDS = { lua = "Lua error", blocked = "Blocked action", forbidden = "Forbidden action" }

function P.Summary(inc)
    if inc.test then return "A test error you raised on purpose. Nothing is wrong." end
    if inc.ownership == "other" then
        local who = inc.feature or inc.module or "another addon"
        if inc.kind == "blocked" or inc.kind == "forbidden" then return "The game stopped an action " .. who .. " tried to take." end
        return "An error in " .. who .. ", which isn't part of TwichUI."
    end
    if inc.kind == "blocked" or inc.kind == "forbidden" then return "The game stopped an action TwichUI tried to take." end
    if inc.during then return "Something went wrong during: " .. inc.during .. "." end
    return "An unexpected error occurred."
end

-- The report of one incident, as plain data.
function P.Build(inc, note)
    local builds = {}
    for version, b in pairs(inc.builds or {}) do
        builds[#builds + 1] = { version = version, count = b.count, first = b.first, last = b.last }
    end
    table.sort(builds, function(a, b) return (a.first or 0) < (b.first or 0) end)
    while #builds > 10 do table.remove(builds, 1) end
    local crumbs = {}
    for i, c in ipairs(inc.crumbs or {}) do crumbs[i] = { t = c.t, text = c.text } end
    return {
        schema = P.SCHEMA, test = inc.test or nil, id = inc.fp .. "-" .. tostring(inc.first or 0), fp = inc.fp, kind = inc.kind, ownership = inc.ownership,
        module = inc.module, file = inc.file, line = inc.line, feature = inc.feature, during = inc.during, context = inc.context,
        message = inc.message, stack = inc.stack, count = inc.count, first = inc.first, last = inc.last,
        version = inc.version, build = inc.build, addonVersion = inc.addonVersion, client = inc.client, combat = inc.combat == true,
        instance = inc.instance, builds = builds, crumbs = crumbs,
        note = note and note ~= "" and S.Scrub(note:sub(1, LIMIT.note)) or nil,
    }
end

local function Str(v, max, lines)
    if type(v) ~= "string" then return nil end
    if #v > max then v = v:sub(1, max) end
    return (v:gsub(lines and "[%z\1-\8\11-\31]" or "%c", " "))
end
local function Num(v)
    if type(v) == "number" and v == v and v >= 0 and v < 1e12 then return math.floor(v) end
end

-- Checks a report that arrived. Returns a clean copy of only the fields above, or nil and why.
function P.Clean(r)
    if type(r) ~= "table" then return nil, "malformed" end
    if r.schema ~= P.SCHEMA then return nil, "version" end
    local id, fp = Str(r.id, 40), Str(r.fp, 16)
    if not id or not id:match("^%x+%-%d+$") or not fp or not fp:match("^%x+$") then return nil, "malformed" end
    local message = Str(r.message, LIMIT.message, true)
    if not message or message == "" then return nil, "malformed" end
    local out = {
        schema = P.SCHEMA, test = r.test == true or nil, id = id, fp = fp, message = message,
        stack = Str(r.stack, LIMIT.stack, true), note = Str(r.note, LIMIT.note, true),
        kind = KINDS[r.kind] and r.kind or "lua", ownership = (r.ownership == "unknown" or r.ownership == "other") and r.ownership or "ours",
        line = Num(r.line), count = math.max(1, math.min(1000000, Num(r.count) or 1)),
        first = Num(r.first), last = Num(r.last), combat = r.combat == true, builds = {}, crumbs = {},
    }
    for _, key in ipairs({ "module", "file", "feature", "during", "context", "version", "build", "addonVersion", "client", "instance" }) do
        out[key] = Str(r[key], LIMIT.short)
    end
    out.feature = out.feature or (out.ownership == "other" and "Another addon" or "TwichUI")
    if type(r.builds) == "table" then
        for i = 1, 10 do
            local b = r.builds[i]
            if type(b) ~= "table" then break end
            out.builds[i] = { version = Str(b.version, LIMIT.short) or "unknown", count = Num(b.count) or 1, first = Num(b.first), last = Num(b.last) }
        end
    end
    if type(r.crumbs) == "table" then
        for i = 1, 20 do
            local c = r.crumbs[i]
            if type(c) ~= "table" then break end
            out.crumbs[i] = { t = Num(c.t), text = Str(c.text, LIMIT.crumb) or "" }
        end
    end
    return out
end

local function Missing(v) if v == nil or v == "" then return "not available" end return tostring(v) end

-- Plain text a person or a coding agent can read.
function P.Format(r, from)
    local L = {}
    local function Add(...) L[#L + 1] = (...):format(select(2, ...)) end
    Add(r.ownership == "other" and "## Addon error report (not TwichUI) %s" or "## TwichUI error report %s", Missing(r.fp))
    Add("Report schema: %s", P.SCHEMA)
    if r.test then Add("TEST: this error was raised on purpose from the Support Center. There is nothing to fix.") end
    if from then Add("Reported by: %s", from) end
    Add("Kind: %s", KINDS[r.kind] or "Lua error")
    Add("Feature: %s", Missing(r.feature))
    Add("Source: %s %s%s", Missing(r.module), Missing(r.file), r.line and (":" .. r.line) or "")
    Add("Attribution: %s", r.ownership == "unknown" and "unclear (TwichUI is in the call stack; fault not established)"
        or r.ownership == "other" and "another addon, not TwichUI" or "TwichUI")
    if r.addonVersion then Add("Addon version: %s", r.addonVersion) end
    if r.during then Add("Caught during: %s", r.during) end
    if r.context then Add("Running at the time: %s", r.context) end
    Add("TwichUI version: %s (build: %s)", Missing(r.version), Missing(r.build))
    Add("Game client: %s", Missing(r.client))
    Add("Occurrences: %s", Missing(r.count))
    Add("First seen: %s", When(r.first))
    Add("Last seen: %s", When(r.last))
    Add("In combat at first occurrence: %s%s", r.combat and "yes" or "no", r.instance and (" (instance: " .. r.instance .. ")") or "")
    for _, b in ipairs(r.builds or {}) do
        Add("- version %s: %d time%s, %s to %s", tostring(b.version), b.count or 1, (b.count or 1) == 1 and "" or "s", When(b.first), When(b.last))
    end
    if r.note then Add(""); Add("Player note: %s", r.note) end
    Add(""); Add("### Message"); Add("```"); Add("%s", r.message); Add("```")
    Add("### Stack"); Add("```"); Add("%s", r.stack or "[no stack was available]"); Add("```")
    if r.crumbs and #r.crumbs > 0 then
        Add("### Before it happened")
        for _, c in ipairs(r.crumbs) do Add("- %s %s", When(c.t), c.text) end
    end
    return table.concat(L, "\n")
end

-- Several reports in one export. list: { { report, from } ... }
function P.FormatAll(list)
    local out = { ("# TwichUI consolidated error report: %d incident%s"):format(#list, #list == 1 and "" or "s") }
    for _, e in ipairs(list) do out[#out + 1] = P.Format(e.report, e.from) end
    return table.concat(out, "\n\n")
end
