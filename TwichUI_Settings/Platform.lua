-- Settings capabilities belong to existing page descriptors. Registration is
-- inert, even for a provider that would require a separate load-on-demand addon.
local R = TwichUI
local K = R.SettingsKit

local contracts = {
    sharing = { "open" },                          -- existing consent/review window
    layout = { "open" },                           -- existing setup or placement controller
    preset = { "validate", "plan", "review" },     -- scoped, versioned composition
    ownership = { "inspect", "review", "suspend" }, -- one manager for an independent surface
}

function K.RegisterCapability(feature, kind, id, adapter)
    local page = assert(K.pages[feature], "unknown settings feature")
    local contract = assert(contracts[kind], "unknown capability")
    assert(type(id) == "string" and id ~= "" and type(adapter) == "table", "invalid capability")
    assert(type(adapter.available) == "function", "missing availability check")
    for _, method in ipairs(contract) do
        assert(type(adapter[method]) == "function", "missing " .. method)
    end
    if kind == "sharing" or kind == "preset" then
        assert(type(adapter.version) == "number" and adapter.version >= 1 and adapter.version % 1 == 0,
            "missing schema or protocol version")
    end
    if kind == "ownership" then
        for _, other in pairs(K.pages) do
            local caps = other.def.capabilities
            assert(not (caps and caps.ownership and caps.ownership[id]), "surface already managed")
        end
    end
    local def = page.def
    def.capabilities = def.capabilities or {}
    local group = def.capabilities[kind] or {}
    assert(not group[id], "duplicate capability")
    group[id] = adapter
    def.capabilities[kind] = group
    return adapter
end

function K.Capability(feature, kind, id)
    local page = K.pages[feature]
    local caps = page and not page.failed and page.def.capabilities
    local group = caps and caps[kind]
    local adapter = group and group[id]
    if adapter and adapter.available() then return adapter end
end

function K.OpenLayoutSetup()
    local layout = K.Capability("overview", "layout", "setup")
    if not layout then
        R.Print("Layout setup is unavailable. Check TwichUI Layouts and Layout Setup in your AddOns list.")
        return false, "UNAVAILABLE"
    end
    local ok, reason = layout.open()
    if ok then K.CloseOptions() end
    return ok, reason
end
