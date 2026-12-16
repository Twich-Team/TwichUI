-- Exact source edges, layered branches, shared prerequisites and source cycles.
dofile(TESTS .. "harness.lua")
local c = MakeClient("Moofasa", { "!!!TwichUI" })
c.TwichUI.Adventure = {}
local chunk = assert(loadfile(ROOT .. "adventure/QuestGraph.lua"))
setfenv(chunk, c)
chunk()
local G = c.TwichUI.Adventure.QuestGraph

local function Entry(requires, nextQuest)
    return { requires = requires, data = { next = nextQuest } }
end

local after, before = G.Index({
    [10] = Entry(nil, 11),
    [11] = Entry({ 10 }, 12),
    [12] = Entry(),
    [13] = Entry({ 11 }),
    [14] = Entry({ 12, 13 }),
    [15] = Entry({ 11 }),
    [30] = Entry({ 31 }),
})
local graph = G.Build(14, after, before, 2)
assert(#graph.order == 6 and #graph.edges == 6 and graph.unresolved == 0)
assert(graph.nodes[10].row == 0 and graph.nodes[11].row == 1)
assert(graph.nodes[12].row == graph.nodes[13].row and graph.nodes[12].column == 0 and graph.nodes[13].column == 1)
assert(graph.nodes[15].row == 3 and graph.nodes[15].columns == 1)
assert(graph.nodes[14].row > graph.nodes[12].row and graph.nodes[14].row > graph.nodes[13].row)
assert(after[10][11].required and not after[11][12].required, "an authored requirement overrides a duplicate follow-up")
assert(graph.nodes[30] == nil and G.Build(99, after, before, 2) == nil)
assert(G.Build(31, after, before, 2).nodes[30].row == 1, "unknown earlier steps still connect to known details")

after, before = G.Index({
    [1] = Entry({ 2 }),
    [2] = Entry({ 1 }, 3),
    [3] = Entry(nil, 3),
})
graph = G.Build(1, after, before, 2)
assert(#graph.order == 3 and #graph.edges == 2 and graph.unresolved == 1)
assert(graph.nodes[3].row == 2 and graph.edges[2].from == 2 and graph.edges[2].to == 3)
print("adventure quest graph: OK")
