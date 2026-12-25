local f = assert(io.open("tools/tests/visibility-fades.lua"))
local source = f:read("*a") f:close()
local cut = assert(source:find("assert%(vis:ShouldLoad"), "FlareUI's test setup has changed")
local ui, env, ns, vis, db, profile, state, edit, holders, a, b, frame, Widget, moduleEvents =
    assert(loadstring(source:sub(1, cut - 1) .. "\nreturn ui, env, ns, vis, db, profile, state, edit, holders, a, b, frame, Widget, moduleEvents", "=fade-setup"))()
local viewer = env.BuffIconCooldownViewer
vis:Init() ui:flushTimers()

local errors = {}
env.geterrorhandler = function() return function(e) errors[#errors + 1] = e end end
env.CopyTable = function(t) local c = {} for k, v in pairs(t) do c[k] = v end return c end
local account, callbacks = "Main", {}
ns.db.GetCurrentProfile = function() return account end
ns.db.RegisterCallback = function(_, event, fn) callbacks[event] = fn end
ns.Copy = { modules = {}, sections = {}, rows = {} }
ui:load("Settings/Registry.lua", ns)
env.FlareUI = ns
local addon = { db = {}, Profile = function() return account end }
local chunk = assert(loadfile(ADDON_DIR .. "/AutoFade.lua"))
setfenv(chunk, env)("FlareUI_Extras", addon)

local driver = assert(ui:find(function(w) return w.groups and w.groupOf end))
local function tick(dt)
    for _ = 1, 10 do
        ui.time = env.GetTime() + dt / 10
        if driver.scripts.OnUpdate then driver:RunScript("OnUpdate", dt / 10) end
    end
end
local function near(x, y) return math.abs(x - y) < 0.01 end
local function fight(on)
    local name = on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED"
    if not on then ui.combat = false end   -- (the client's lockdown starts after its event and ends before it)
    vis[moduleEvents[name]](vis, name)     -- (FlareUI hears it first)
    ui:emit(name)
    ui.combat = on
    tick(1)
end
local function target(on)
    state.target = on
    vis[moduleEvents.PLAYER_TARGET_CHANGED](vis, "PLAYER_TARGET_CHANGED")
    tick(1)
end

-- off: FlareUI's own fading, as it was
tick(1)
local before = { a:GetAlpha(), b:GetAlpha(), holders.player:GetAlpha(), viewer:GetAlpha() }
local function same()
    return near(a:GetAlpha(), before[1]) and near(b:GetAlpha(), before[2]) and near(holders.player:GetAlpha(), before[3])
        and near(viewer:GetAlpha(), before[4])
end
assert(addon.AutoFade.Start())
tick(1)
assert(same(), "off changes nothing")

local S = ns.Settings
local function set(key, value) S.rows["autofade." .. key]:Set(value) assert(#errors == 0, errors[1]) tick(1) end
assert(S.rows["autofade.bar1"]:IsDisabled() and not S.rows["autofade.on"]:IsDisabled())

-- on: 30% with nothing going on; back in a fight, with a target, under the mouse, each by itself
set("on", true)
assert(near(a:GetAlpha(), 0.3) and near(b:GetAlpha(), 0.3) and near(holders.player:GetAlpha(), 0.3), a:GetAlpha())
fight(true) assert(a:GetAlpha() == 1 and holders.player:GetAlpha() == 1)
fight(false) assert(near(a:GetAlpha(), 0.3))
target(true) assert(a:GetAlpha() == 1 and holders.player:GetAlpha() == 1)
target(false) assert(near(a:GetAlpha(), 0.3))
a.mouseOver = true tick(1)
assert(a:GetAlpha() == 1 and near(b:GetAlpha(), 0.3), "only the bar pointed at, although FlareUI has the two in a group")
a.mouseOver = false tick(1)
assert(near(a:GetAlpha(), 0.3))
-- Edit Mode shows everything, and its dialogs show FlareUI's own choices
env.EditModeManagerFrame:Show() tick(1)
assert(a:GetAlpha() == 1)
env.EditModeManagerFrame:Hide() tick(1)
assert(near(a:GetAlpha(), 0.3) and vis:GetGroup("bar1") == 1 and vis:GetMinAlpha("bar1") == 20)
-- set to Never in FlareUI: hidden for good, ticked or not
set("uf_target", true) target(true)
assert(holders.target:GetAlpha() == 0)
target(false)

-- Fade in Combat Too
set("bar2.combat", true)
fight(true) assert(a:GetAlpha() == 1 and near(b:GetAlpha(), 0.3), "bar 2 stays faded in the fight")
state.target = true tick(1) assert(near(b:GetAlpha(), 0.3), "with a target too")
b.mouseOver = true tick(1) assert(b:GetAlpha() == 1)
b.mouseOver = false
fight(false) assert(b:GetAlpha() == 1, "out of the fight, the target brings it back")
-- Stay Faded With a Target
set("ignoreTarget", true)
assert(near(a:GetAlpha(), 0.3) and near(b:GetAlpha(), 0.3))
fight(true) assert(a:GetAlpha() == 1)
fight(false) target(false)

-- opacity; an unticked element; the pet by its own tick
set("opacity", 0) assert(a:GetAlpha() == 0)
set("uf_pet", false) assert(not S.rows["autofade.uf_pet"]:IsDisabled() and S.rows["autofade.uf_pet.combat"]:IsDisabled())
assert(holders.pet:GetAlpha() == 1 and holders.player:GetAlpha() == 0)
set("cdm_buffs", true) assert(viewer:GetAlpha() == 0)

-- 100% saved by an earlier version still fades
addon.db.fades.Main.opacity = 100
vis:Refresh() tick(1) assert(near(a:GetAlpha(), 0.9) and S.rows["autofade.opacity"]:Get() == 90)
set("opacity", 0)
-- Fade Delay: after a target, the mouse and a fight; also when Fade in Combat Too makes the fight's end read the rules anew
set("ignoreTarget", false) set("delay", 3)
target(true) target(false) assert(a:GetAlpha() == 1, "waits") tick(1) assert(a:GetAlpha() == 1)
tick(2) assert(a:GetAlpha() == 0, "then fades")
a.mouseOver = true tick(1) a.mouseOver = false tick(2) assert(a:GetAlpha() == 1) tick(2) assert(a:GetAlpha() == 0)
assert(S.rows["autofade.bar2.combat"]:Get())
fight(true) assert(a:GetAlpha() == 1 and b:GetAlpha() == 0)
local after, timers = env.C_Timer.After, {}
env.C_Timer.After = function(s, fn) if s == 3 then timers[#timers + 1] = fn else return after(s, fn) end end
fight(false) assert(a:GetAlpha() == 1 and b:GetAlpha() == 0, "held after the fight") tick(1) assert(a:GetAlpha() == 1)
fight(true) fight(false) assert(#timers == 2)
timers[1]() tick(1) assert(a:GetAlpha() == 1, "an older fight's wait no longer counts")
timers[2]() tick(1) assert(a:GetAlpha() == 0, "then fades")
env.C_Timer.After = after
set("bar2.combat", false)
fight(true) fight(false) assert(a:GetAlpha() == 1) tick(3) assert(a:GetAlpha() == 0)
set("delay", 0)

-- the chat and the damage meter, which ask at any time
local chat = env.ChatFrame1
set("opacity", 30)
assert(near(chat:GetAlpha(), 0.3) and vis:GetShow("chat") == "mouseover,combat,hastarget" and vis:GetMinAlpha("meter") == 30, chat:GetAlpha())
assert(not vis:ElementShown("meter") and vis:HasToken("meter", "mouseover") and not vis:HasToken("chat", "messages"))
local told = ns.DamageMeter.updated
fight(true) ui:flushTimers()
assert(chat:GetAlpha() == 1 and vis:ElementShown("meter") and ns.DamageMeter.updated > told, "back in a fight, the meter told")
fight(false) assert(near(chat:GetAlpha(), 0.3) and not vis:ElementShown("meter"))
target(true) assert(chat:GetAlpha() == 1 and vis:ElementShown("meter")) target(false)
state.typing = true tick(1) assert(chat:GetAlpha() == 1, "typing shows the chat") state.typing = nil tick(1)
set("chatMessages", true)
assert(vis:HasToken("chat", "messages") and vis:GetFadeDelay("chat") == 5 and vis:GetFadeDelay("meter") == 0)
set("chatMessages", false)
set("meter.combat", true)
fight(true) assert(not vis:ElementShown("meter") and chat:GetAlpha() == 1) fight(false)
-- their Edit Mode dialogs show FlareUI's own choices
env.EditModeManagerFrame:Show()
assert(vis:GetShow("chat") == "mouseover,combat,messages" and vis:GetMinAlpha("chat") == 20)
env.EditModeManagerFrame:Hide() tick(1)
set("chat", false) assert(vis:GetShow("chat") == "mouseover,combat,messages") set("chat", true)

-- off again, and another profile: FlareUI's own fading is back untouched
set("on", false)
assert(same(), "FlareUI's own choices are back")
assert(vis:GetShow("chat") == "mouseover,combat,messages" and vis:GetShow("meter") == "mouseover")
assert(db.elements.bar1.group == 1 and db.groups[1].minAlpha == 20 and db.elements.uf_player.minAlpha == 15)
set("on", true)
account = "Alt" callbacks.OnProfileChanged() ui:flushTimers() tick(1)
assert(same() and S.rows["autofade.on"]:Get() == false)
account = "Main"

-- the page in FlareUI's real settings window
local setup = dofile("tools/tests/fixtures/settings-addon.lua")
local ui2, ns2 = setup()
local calls = 0
ns2.Visibility = {}
for _, n in ipairs({ "Refresh", "GetShow", "GetGroup", "GetMinAlpha", "GetFadeIn", "GetFadeOut", "GetFadeDelay", "PetLinked" }) do
    ns2.Visibility[n] = function() calls = calls + 1 end
end
ns2.Settings:Module{ key = "about", group = "top" }
ns2.db.profile.actionbars = { enabled = true }
ui2:load("Settings/PadNav.lua", ns2)
ui2:load("Settings/Panel.lua", ns2)
ui2.env.FlareUI = ns2
ui2.env.C_AddOns.IsAddOnLoaded = function(name) return name == "Conceal" end
local addon2 = { db = {}, Profile = function() return "Default" end }
local chunk2 = assert(loadfile(ADDON_DIR .. "/AutoFade.lua"))
setfenv(chunk2, ui2.env)("FlareUI_Extras", addon2)
assert(addon2.AutoFade.Start())
ns2.SettingsPanel:Open("autofade")
local function shown(key) return ui2:find(function(w) return w.row == ns2.Settings.rows["autofade." .. key] and w:IsVisible() end) end
for _, key in ipairs({ "conceal", "on", "opacity", "delay", "fadeIn", "fadeOut", "ignoreTarget", "bar1", "bar1.combat", "quest" }) do
    assert(shown(key), key .. " is on the page")
end
local order = {}
for _, section in ipairs(ns2.Settings.modules.autofade:Sections()) do
    for _, row in ipairs(section.rows) do order[#order + 1] = row.key:sub(10) end
end
assert(order[1] == "conceal" and order[2] == "on", "the switch on top")
for i, key in ipairs(order) do
    if key:find("%.combat$") then assert(order[i - 1] .. ".combat" == key, key .. " beside its element") end
end
assert(ns2.Settings:Search("conceal")[1], "found by search")
print("autofade: ok")
