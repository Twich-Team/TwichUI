-- Shared theme preferences are profile-scoped and not initialized by reading.
dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")
local c, S = SettingsClient()
local R, db = c.TwichUI, c.TwichUIDB
local D, A, P = R.DesignTheme, R.DesignAppearance, R.Profiles
assert(A and S.K.pages.globalAppearance and not db.ui.designAppearance)
assert(A.Get("palette.surface")==D.Tokens.palette.surface)
assert(next(A.Overrides())==nil and not db.ui.designAppearance)
assert(A.Set("palette.surface","#123456"))
assert(A.Set("font.heading","bodyRegular"))
assert(A.Set("material.window","Materials/worked_iron"))
assert(A.Get("material.window")=="Materials/worked_iron")
local ctx = D.New(A.Overrides())
assert(ctx:Hex("panelBackground")=="#123456" and ctx:Get("material.window")=="worked_iron")
assert(ctx:Get("font.heading")=="bodyRegular" and D.New():Get("font.heading")==nil)
assert(D.New():Hex("panelBackground")==D.Tokens.palette.surface,"approved default context is independent")
assert(not A.Set("font.heading","Interface\\arbitrary.ttf") and not A.Set("palette.surface","invalid"))
local saved = db.ui.designAppearance
assert(saved.overrides["palette.surface"]=="#123456")
local original = P.Current()
assert(P.Create("Second appearance"))
assert(A.Get("palette.surface")==D.Tokens.palette.surface and not db.ui.designAppearance)
assert(P.Switch(original) and A.Get("palette.surface")=="#123456")
local prior = db.ui.designAppearance
c.InCombatLockdown = function() return true end
assert(not A.Set("palette.surface","#ABCDEF") and not A.Reset())
assert(prior.overrides["palette.surface"]=="#123456")
c.InCombatLockdown = function() return false end
prior.overrides.futurePreference="keep"
assert(A.Reset() and A.Get("palette.surface")==D.Tokens.palette.surface)
assert(prior.overrides.futurePreference=="keep","reset preserves unknown values")
assert(A.Get("font.heading")=="headingSemibold" and A.Get("material.window")=="Materials/charcoal_panel")
prior.overrides["font.body"]="Unavailable example font"
assert(A.Get("font.body")=="Unavailable example font" and not A.Override("font.body"))
assert(not D.New(A.Overrides()):Get("font.body"),"missing custom font remains saved and renders canonical fallback")
local future={version=99,overrides={unknown=true}}
db.ui.designAppearance=future
assert(not A.CanEdit() and not A.Set("palette.surface","#123456") and not A.Reset())
assert(db.ui.designAppearance==future and future.overrides.unknown)
print("PASSED test_settings_appearance")
