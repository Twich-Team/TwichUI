-- Build a quest tree from explicit prerequisite and follow-up links. The graph
-- stays independent of quest progress and can be reused while selecting a step.
local A = TwichUI.Adventure
local Graph = {}
A.QuestGraph = Graph

function Graph.Index(entries)
    local outgoing, incoming = {}, {}
    local function Link(from, to, required)
        if from == to then return end
        outgoing[from], incoming[to] = outgoing[from] or {}, incoming[to] or {}
        local edge = outgoing[from][to]
        if edge then
            edge.required = edge.required or required
        else
            edge = { from = from, to = to, required = required }
            outgoing[from][to], incoming[to][from] = edge, edge
        end
    end
    for id, entry in pairs(entries) do
        for _, earlier in ipairs(entry.requires or {}) do Link(earlier, id, true) end
        if entry.data.next then Link(id, entry.data.next, false) end
    end
    return outgoing, incoming
end

function Graph.Build(id, outgoing, incoming, columns)
    if not id or not (outgoing[id] or incoming[id]) then return nil end
    local ids, seen = { id }, { [id] = true }
    local function Discover(links)
        for neighbour in pairs(links or {}) do
            if not seen[neighbour] then
                seen[neighbour] = true
                ids[#ids + 1] = neighbour
            end
        end
    end
    local cursor = 1
    while cursor <= #ids do
        local node = ids[cursor]
        Discover(incoming[node])
        Discover(outgoing[node])
        cursor = cursor + 1
    end
    table.sort(ids)

    local result = { nodes = {}, order = {}, edges = {}, rows = 0, unresolved = 0 }
    local pending, ready = {}, {}
    for _, node in ipairs(ids) do
        local count = 0
        for _ in pairs(incoming[node] or {}) do count = count + 1 end
        pending[node] = count
        if count == 0 then ready[#ready + 1] = node end
    end
    while #result.order < #ids do
        if #ready == 0 then
            -- A contradictory source relationship must remain visible without
            -- keeping the valid nodes trapped in an unrenderable cycle.
            for _, node in ipairs(ids) do
                if not result.nodes[node] then ready[1] = node; break end
            end
        end
        local nextRow = {}
        for i, node in ipairs(ready) do
            local first = math.floor((i - 1) / columns) * columns
            local info = { id = node, row = result.rows + math.floor((i - 1) / columns),
                column = i - first - 1, columns = math.min(columns, #ready - first) }
            result.order[#result.order + 1], result.nodes[node] = info, info
        end
        result.rows = result.rows + math.ceil(#ready / columns)
        for _, node in ipairs(ready) do
            for dependant in pairs(outgoing[node] or {}) do
                pending[dependant] = pending[dependant] - 1
                if pending[dependant] == 0 and not result.nodes[dependant] then nextRow[#nextRow + 1] = dependant end
            end
        end
        table.sort(nextRow)
        ready = nextRow
    end

    for _, from in ipairs(ids) do
        for to, edge in pairs(outgoing[from] or {}) do
            if result.nodes[from].row < result.nodes[to].row then
                result.edges[#result.edges + 1] = edge
            else
                result.unresolved = result.unresolved + 1
            end
        end
    end
    table.sort(result.edges, function(a, b) return a.from == b.from and a.to < b.to or a.from < b.from end)
    return result
end
