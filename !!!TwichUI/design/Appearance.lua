-- Optional profile-scoped Quiet Forged preferences. Other contexts retain
-- canonical defaults unless explicitly given these overrides.
local R = TwichUI
local D = R.DesignTheme
local A = {}
D.Appearance = A
R.DesignAppearance = A
A.Fields = {
    {path="palette.surface", id="themeSurface", label="Surface", default=D.Tokens.palette.surface, kind="color"},
    {path="palette.antiqueGold", id="themeAccent", label="Accent", default=D.Tokens.palette.antiqueGold, kind="color"},
    {path="palette.moonlitSlate", id="themeSelection", label="Selection", default=D.Tokens.palette.moonlitSlate, kind="color"},
    {path="palette.warmIvory", id="themeText", label="Text", default=D.Tokens.palette.warmIvory, kind="color"},
    {path="derivedPaletteProposed.success", id="themeSuccess", label="Ready", default=D.Tokens.derivedPaletteProposed.success, kind="color"},
    {path="derivedPaletteProposed.warning", id="themeWarning", label="Warning", default=D.Tokens.derivedPaletteProposed.warning, kind="color"},
    {path="font.heading", id="themeHeadingFont", label="Heading font", default="headingSemibold", kind="font"},
    {path="font.body", id="themeBodyFont", label="Body font", default="bodyRegular", kind="font"},
    {path="material.window", id="themeWindowMaterial", label="Window material", default="Materials/"..D.DefaultMaterial, kind="material"},
}
local fields = {}
for _, field in ipairs(A.Fields) do fields[field.path] = field end

local function Store()
    local db = TwichUIDB
    if type(db) ~= "table" or type(db.ui) ~= "table" then return nil, false end
    local root = db.ui.designAppearance
    if root == nil then return nil, true end
    if type(root) ~= "table" or getmetatable(root) or root.version ~= 1
        or type(root.overrides) ~= "table" or getmetatable(root.overrides) then return nil, false end
    return root, true
end
function A.CanEdit()
    local _, valid = Store()
    return valid and R.Profiles and R.Profiles.Available() and not R.Persist.IsHeld("TwichUIDB")
        and not (InCombatLockdown and InCombatLockdown())
end
function A.Stored(path)
    local root = Store()
    if fields[path] and root then return root.overrides[path] end
end
function A.Override(path)
    local value = A.Stored(path)
    if fields[path] and value ~= nil and D.Valid(path, value) then return value end
end
function A.Get(path)
    local field = fields[path]
    if not field then return nil end
    local value = A.Override(path)
    if path == "material.window" and value then return "Materials/" .. value end
    -- Retain an unavailable registered font choice for the media selector's
    -- missing-media state. The theme resolver still falls back to Quiet Forged.
    local stored = A.Stored(path)
    if field.kind == "font" and not value and type(stored) == "string" and #stored <= 120 and not stored:find("[%c|]") then return stored end
    return value or field.default
end
function A.Overrides()
    local out = {}
    for _, field in ipairs(A.Fields) do out[field.path] = A.Override(field.path) end
    return out
end
local function Refresh()
    if R.QuietForged and R.QuietForged.RefreshTheme then R.QuietForged.RefreshTheme() end
end
function A.Set(path, value)
    local field = fields[path]
    if not field or not A.CanEdit() then return false end
    if value == field.default then value = nil end
    if path == "material.window" and type(value)=="string" then value=value:match("^Materials/(.+)$") or value end
    if value ~= nil and not D.Valid(path,value) then return false end
    if path == "material.window" and value==D.DefaultMaterial then value=nil end
    local root = Store()
    if not root then
        if value == nil then return true end
        root = {version=1, overrides={}}
        TwichUIDB.ui.designAppearance = root
    end
    if root.overrides[path] == value then return true end
    root.overrides[path] = value
    Refresh()
    return true
end
function A.Reset()
    if not A.CanEdit() then return false end
    local root = Store()
    if root then
        for _, field in ipairs(A.Fields) do root.overrides[field.path] = nil end
        Refresh()
    end
    return true
end

-- Stable names resolve through existing registries, never arbitrary paths.
function A.FontPath(value)
    if type(value) ~= "string" then return nil end
    local bundled = D.Font(value)
    if bundled then return bundled end
    local file = R.MediaFonts and R.MediaFonts[value]
    if file then return R.PATH .. [[media\fonts\]] .. file end
    if value == "Friz Quadrata TT" then return STANDARD_TEXT_FONT end
end
function A.FontChoices()
    local labels = {headingMedium="Alegreya Medium",headingSemibold="Alegreya Semibold",bodyRegular="Source Sans 3 Regular",bodySemibold="Source Sans 3 Semibold"}
    local out = {}
    for value,label in pairs(labels) do out[#out+1]={value,label} end
    for name in pairs(R.MediaFonts or {}) do out[#out+1]={name,name} end
    if STANDARD_TEXT_FONT then out[#out+1]={"Friz Quadrata TT","Game font"} end
    table.sort(out,function(a,b) return a[2]<b[2] end)
    return out
end
