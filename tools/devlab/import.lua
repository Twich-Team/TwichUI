-- Developer Lab: turns the recordings in a SavedVariables file into regression fixtures.
--   lua5.1 tools/devlab/import.lua <.../SavedVariables/TwichUI_DeveloperLab.lua> [name]
-- Writes tests/fixtures/devlab/<name>-N.lua, each frozen to what the current code concludes. Read them before committing.
local root = (arg[0]:match("^(.*)tools/devlab/[^/]*$")) or "./"
local path = assert(arg[1], "give the SavedVariables file")
local name = (arg[2] or "recording"):gsub("[^%w%-_]", "")
-- the file is data: run it with no access to anything
local env = {}
local chunk = assert(loadfile(path))
setfenv(chunk, env)
chunk()
local db = env.TwichUIDeveloperLabDB
assert(type(db) == "table" and type(db.recordings) == "table", "no recordings in that file")
local DL = dofile(root .. "tools/devlab/load.lua")(root)
for i, rec in ipairs(db.recordings) do
    local def = assert(DL.Fixture.Scenario(rec, ("fixture.%s-%d"):format(name, i), rec.created))
    local frozen = assert(DL.Fixture.Freeze(def))
    frozen.category = "fixtures"
    local out = root .. ("tests/fixtures/devlab/%s-%d.lua"):format(name, i)
    local f = assert(io.open(out, "w")); f:write(DL.Fixture.Lua(frozen)); f:close()
    print(("wrote %s (%d events, %d checks)"):format(out, #frozen.events, #frozen.checks))
end
