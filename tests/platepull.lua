-- FlareUI's nameplate test up to its settled live plate, then Pull Distance on that plate
local f = assert(io.open("tools/tests/nameplates-states.lua"))
local source = f:read("*a") f:close()
source = source:sub(1, assert(source:find("-- Quest Progress font", 1, true), "FlareUI's test setup has changed") - 1)
local addon, account = { db = {} }, "Main"
function EXTRAS(ns, env)
    env.FlareUI = ns
    ns.db.GetCurrentProfile = function() return account end
    env.C_Item = env.C_Item or {}
    env.C_Item.IsItemInRange = function(id, unit) return RANGE(id, unit) end
    for _, file in ipairs({ "Shape", "PlatePull" }) do
        setfenv(assert(loadfile(ADDON_DIR .. "/" .. file .. ".lua")), env)("FlareUI_Extras", addon)
    end
end
local n source, n = source:gsub('ui:load%("Modules/Nameplates.lua", ns%)', '%0\nEXTRAS(ns, env)', 1)
assert(n == 1)
local ui, ns, env, NP, live, token, secret, TypeRow = assert(loadstring(source ..
    "\nreturn ui, ns, env, plates, live, token, secret", "=plate-setup"))()
local PP = addon.PlatePull
assert(PP.usable)
env.issecretvalue = function(v) return v == secret end

-- the world: how far it is, what the game answers
local yards, level, fighting, reaction, stealth, silent = 100, 10, false, 2, false, false
local REACH = { [8149] = 5, [17626] = 10, [4559] = 15, [10645] = 20, [13289] = 25, [835] = 30, [18904] = 35, [4945] = 40 }
function RANGE(id) if silent then return nil end if yards == "hidden" then return secret end return yards <= REACH[id] end
env.UnitLevel = function(unit) return unit == "player" and 10 or level end
env.UnitAffectingCombat = function() return fighting end
env.UnitIsDeadOrGhost = function() return false end
env.UnitOnTaxi = function() return false end
env.UnitReaction = function() return reaction end
env.IsStealthed = function() return stealth end
env.InCombatLockdown = function() return ui.combat or false end

-- the rule
assert(PP.Radius(10, 10) == 20 and PP.Radius(10, 13) == 23 and PP.Radius(10, 7) == 17 and PP.Radius(60, 1) == 5 and PP.Radius(10, 60) == 45)
assert(PP.Radius(10, -1) == 30, "a skull")

-- the settings, with FlareUI's threat text
ns.Copy = { modules = {}, sections = {}, rows = {} }
ui:load("Settings/Registry.lua", ns)
local S, friendly = ns.Settings, false
S:Module{ key = "np", tabs = { { key = "general" }, { key = "extras" } } }
S:Row{ key = "np.threatPercent", kind = "dropdown", choices = { "off" }, tab = "extras", section = "np.threatSection", get = function() return "off" end }
S:Row{ key = "np.comboPoints", tab = "extras", section = "np.marks", hidden = function() return friendly end }
PP.Start()
local when, side, margin = S.rows["np.pullwhen"], S.rows["np.pullside"], S.rows["np.pullmargin"]
assert(when:Get() == "off" and margin:Get() == 5 and side:Get() == "right" and not when:IsHidden())
friendly = true assert(when:IsHidden()) friendly = false

local function text() local q = live.fuxPull return q and q.box:IsShown() and q.text:GetText() or nil end
local function at(y) yards = y PP.Update() return text() end
live.threatBoxShown = false
assert(live.kind == "enemyNpc" and at(12) == nil and not live.fuxPull, "off: nothing made")

-- frames made on a plate in a fight are forbidden: none then, all of them after it
ui.combat = true when:Set("always") assert(at(12) == nil and not live.fuxPull)
ui.combat = false
local driver = ui:find(function(w) return w.scripts.OnEvent and w:IsEventRegistered("NAME_PLATE_UNIT_REMOVED") and not w:IsEventRegistered("PLAYER_TARGET_CHANGED") end)
driver:RunScript("OnEvent", "PLAYER_REGEN_ENABLED")
local spare = 0
for _, q in pairs(NP.Pool()) do assert(q.fuxPull and not q.fuxPull.box:IsShown()) spare = spare + 1 end
assert(spare > 1 and live.fuxPull)
assert(at(50) == nil, "out of reach")
assert(at(38) == "15+" and at(26) == "5+" and at(24) == "<5" and at(20) == "!" and at(3) == "!")
level = 12 assert(at(24) == "<3" and at(28) == "<8" and at(33) == "8+") level = 10
margin:Set(8) assert(at(28) == "<10") margin:Set(5) assert(at(28) == "5+")
-- only an enemy that would come by itself, and isn't fighting
fighting = true assert(at(12) == nil) fighting = false
reaction = 4 assert(at(12) == nil, "neutral") reaction = 2
stealth = true assert(at(12) == nil) stealth = false
-- the game hides something or says nothing: no guess
assert(at("hidden") == nil) reaction = secret assert(at(12) == nil) reaction = 2
fighting = secret assert(at(12) == nil) fighting = false
level = secret assert(at(12) == nil) level = 10
silent = true assert(at(12) == nil) silent = false

-- its place: beside the bar, FlareUI's other things past it, and FlareUI's own threat box left as it was
assert(at(24) == "<5")
local box, own = live.fuxPull.box, live.threatBox
local point, rel = box:GetPoint(1)
assert(point == "LEFT" and rel == live.box and live.rightOf == box and live.threatBox == own and not live.threatBoxShown)
side:Set("left")
point, rel = box:GetPoint(1)
assert(point == "RIGHT" and rel == (live.levelSide ~= "right" and live.levelAnchor or live.box) and live.leftOf == box and live.rightOf == live.box)
side:Set("right")
-- threat has the place in a fight
live.threatBoxShown = true NP.PlaceSides(live)
assert(not box:IsShown() and live.rightOf ~= box) live.threatBoxShown = false NP.PlaceSides(live)
assert(box:IsShown() and live.rightOf == box)
-- the plate's look again after a settings change
NP.Layout(live) live.threatBoxShown = false PP.Update() NP.PlaceSides(live)
assert(text() == "<5" and box:GetHeight() == live.boxH)
-- gone: its room too
assert(at(50) == nil and live.rightOf == live.box)

-- a plate given to another enemy starts empty
assert(at(12) == "!")
driver:RunScript("OnEvent", "NAME_PLATE_UNIT_REMOVED", token)
assert(text() == nil)

-- out of combat only
when:Set("calm") assert(at(12) == "!") ui.combat = true assert(at(12) == nil) when:Set("always") assert(at(12) == "!") ui.combat = false
-- the settings' preview shows an example
local p = NP.Build(env.UIParent, true)
p.kind, p.tdb = "enemyNpc", NP.TypeDB("enemyNpc") NP.Layout(p)
assert(p.fuxPull and p.fuxPull.text:GetText() == "<5" and p.fuxPull.box:IsShown())
-- per profile; off: gone at once
account = "Alt" assert(when:Get() == "off") account = "Main"
when:Set("off") assert(text() == nil and not driver:IsShown())
NP.Layout(p) assert(not p.fuxPull.box:IsShown())
print("platepull: ok")
