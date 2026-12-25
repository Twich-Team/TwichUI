-- tools/ship-layouts.sh: ship_layouts.lua <SavedVariables/!!!TwichUI.lua> <unlock/Shipped.lua>
-- Applies the releases staged in the saved variables to the shipped file. Both files are data: each is run with no
-- globals at all, and only known keys with plain values are written.
local savedPath, shippedPath = arg[1], arg[2]

local function Die(why) io.stderr:write("ship-layouts: " .. why .. "\n") os.exit(1) end

local function Read(path, env)
    local file = io.open(path, "rb") or Die("can't read " .. path)
    local text = file:read("*a")
    file:close()
    if text:sub(1, 1) == "\27" then Die(path .. " is not a text file") end
    local chunk, err = loadstring(text, "data")
    if not chunk then Die(path .. ": " .. err) end
    setfenv(chunk, env)
    local ok, why = pcall(chunk)
    if not ok then Die(path .. ": " .. why) end
    return env
end

local saved = Read(savedPath, {}).TwichUIDB
local shipped = Read(shippedPath, { TwichUI = {} }).TwichUI.ShippedLayouts or {}
local library = type(saved) == "table" and saved.unlockLibrary
local release = type(library) == "table" and library.release
if type(release) ~= "table" or next(release) == nil then
    Die("nothing has been released. In game: /tui layout author, release a layout, then /reload.")
end

local function Text(v, indent)
    local kind = type(v)
    if kind == "number" then
        if v ~= v or v == math.huge or v == -math.huge then Die("a number is not finite") end
        return ("%.14g"):format(v)
    end
    if kind == "boolean" then return tostring(v) end
    if kind == "string" then return (("%q"):format(v):gsub("\\\n", "\\n")) end
    if kind ~= "table" then Die("unexpected " .. kind .. " in a layout") end
    local keys, list = {}, {}
    for k in pairs(v) do
        if not (type(k) == "number" and k >= 1 and k <= #v and k % 1 == 0) then keys[#keys + 1] = k end
    end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for i = 1, #v do list[#list + 1] = Text(v[i], indent + 1) end
    for _, k in ipairs(keys) do
        local name = type(k) == "string" and k:match("^[%a_][%w_]*$") and k or "[" .. Text(k, 0) .. "]"
        list[#list + 1] = name .. " = " .. Text(v[k], indent + 1)
    end
    if #list == 0 then return "{}" end
    local flat = "{ " .. table.concat(list, ", ") .. " }"
    if #flat + indent * 4 <= 116 and not flat:find("\n", 1, true) then return flat end
    local pad = ("    "):rep(indent + 1)
    return "{\n" .. pad .. table.concat(list, ",\n" .. pad) .. ",\n" .. ("    "):rep(indent) .. "}"
end

local KEYS = { "name", "hint", "v", "screen", "elements", "anchors", "groups", "switches" }
local function Clean(id, entry)
    if type(id) ~= "string" or not id:match("^[%w%-]+$") then Die("bad layout id " .. tostring(id)) end
    if type(entry.name) ~= "string" or type(entry.elements) ~= "table" then Die(id .. " is not a layout") end
    local out = { id = id }
    for _, key in ipairs(KEYS) do
        local value = entry[key]
        if value ~= nil and value ~= "" and not (type(value) == "table" and next(value) == nil) then out[key] = value end
    end
    return out
end

local function Body(entry)
    local copy = {}
    for _, key in ipairs(KEYS) do copy[key] = entry[key] end
    return Text(copy, 0)
end

local out, seen, report = {}, {}, {}
for _, entry in ipairs(shipped) do
    local s = release[entry.id]
    seen[entry.id] = true
    if s == false then report[#report + 1] = "removed  " .. entry.name
    elseif type(s) == "table" then
        local new = Clean(entry.id, s)
        if Body(new) == Body(entry) then out[#out + 1] = entry
        else
            new.revision = (entry.revision or 1) + 1
            out[#out + 1] = new
            report[#report + 1] = ("updated  %s (revision %d)"):format(new.name, new.revision)
        end
    else out[#out + 1] = entry end
end
local ids = {}
for id, s in pairs(release) do
    if not seen[id] and type(s) == "table" then ids[#ids + 1] = id end
end
table.sort(ids)
for _, id in ipairs(ids) do
    local new = Clean(id, release[id])
    new.revision = 1
    out[#out + 1] = new
    report[#report + 1] = "added    " .. new.name
end

if #report == 0 then print("ship-layouts: the shipped file already matches what was released.") os.exit(0) end

local parts = { "-- The layouts that ship with TwichUI. Written by tools/ship-layouts.sh from what was released in Layout Studio",
    "-- (docs/unlock-mode.md). Do not edit by hand.", "TwichUI.ShippedLayouts = {" }
for _, entry in ipairs(out) do parts[#parts + 1] = "    " .. Text(entry, 1) .. "," end
parts[#parts + 1] = "}\n"
local file = io.open(shippedPath, "wb") or Die("can't write " .. shippedPath)
file:write(table.concat(parts, "\n"))
file:close()
for _, line in ipairs(report) do print(line) end
print("Wrote " .. shippedPath .. ". Commit it to ship it.")
