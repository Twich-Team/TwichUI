dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")
-- V2.5 directory (TwichUI_Settings/Directory.lua): every top-level page has one explicit category that exists,
-- tabs follow their parent, and every page the window lists falls in exactly one sidebar category.
local c, S = SettingsClient({})
local K = c.TwichUI.SettingsKit
local valid = { home = true }
for _, cat in ipairs(K.CATEGORIES) do valid[cat.key] = true end
local count = 0
for _, page in ipairs(K.SidebarOrder()) do
  assert(K.CATEGORY_OF[page.key], "page '" .. page.key .. "' has no explicit V2.5 category")
  assert(valid[K.CategoryOf(page)], "page '" .. page.key .. "' maps to an unknown category")
  count = count + 1
end
for key, cat in pairs(K.CATEGORY_OF) do assert(valid[cat], key .. " maps to unknown category " .. cat) end
for _, page in pairs(K.pages) do
  if page.parent and K.pages[page.parent] then
    assert(K.CategoryOf(page) == K.CategoryOf(K.pages[page.parent]), page.key .. " must follow its parent's category")
  end
end
assert(count > 20, "the directory sees the registered pages")
print("PASSED")
