env.FlareUI_ExtrasDB = nil
-- not picked: the options are there, the frames are untouched
load()
assert(#row.choices == 5 and row.choices[4][1] == "runic" and row.choices[5][2] == "Gemstone", "the new styles")
assert(ns.Copy.rows["uf.frameStyle"].desc:find("Runic"))
assert(not addon.active and player.Border:GetParent() == player and art(player.Health:GetStatusBarTexture()) ~= "HealthFill")
-- picking one: shown as picked, drawn only after the reload
Ring.ChooseStyle("runic")
assert(Ring.ChosenStyle() == "runic" and Ring.Style() == "flareui" and Ring.choice == nil)
assert(player.Border:GetParent() == player, "nothing changes before the reload")
Ring.ChooseStyle("forever") assert(Ring.ChosenStyle() == "forever")
Ring.ChooseStyle("flareui") assert(Ring.ChosenStyle() == "flareui")
Ring.ChooseStyle("runic")
-- the pick belongs to FlareUI's profile
ACCOUNT = "Alt" assert(Ring.ChosenStyle() == "flareui")
fireDb("OnProfileCopied", "Main") assert(Ring.ChosenStyle() == "runic")
fireDb("OnProfileReset") assert(Ring.ChosenStyle() == "flareui")
-- a style that is gone (Azerite, up to 0.5): FlareUI's own
env.FlareUI_ExtrasDB.profiles.Alt = "azerite"
assert(Ring.ChosenStyle() == "flareui") load() assert(not addon.active)
ACCOUNT = "Main" assert(Ring.ChosenStyle() == "runic")
local events = load()
assert(addon.active == "runic")
local function near(a, b) return math.abs(a - b) < 0.01 end
local function gem(f)
    for _, c in ipairs(f.children) do if c.Stone and c.Text then return c end end
end

for _, f in ipairs({ player, target, focus }) do
    local side = f == player and "" or "Flipped"
    assert(art(f.Health:GetStatusBarTexture()) == "HealthFill" .. side, f.fuiUnit)
    assert(art(f.Power:GetStatusBarTexture()) == "PowerFill" .. side)
    assert(art(f.RingFrame.Art) == "Ring" and art(f.RingFrame.Disc.Tex) == "Badge")
    assert(f.Portrait:GetParent() == f and f.Border:GetParent() ~= f)
    assert(gem(f) and gem(f):IsShown() == (f ~= target), "the target has no gem")
end
assert(near(target.Power:GetWidth() / target.Health:GetWidth(), 694 / 719), "its bar reaches the ring instead")
assert(near(player.Power:GetWidth() / player.Health:GetWidth(), 658 / 719))
target.Power:SetValue(65) assert(not gem(target):IsShown() and target.Power:GetAlpha() == 1)
assert(near(player.Health:GetWidth(), 212), "FlareUI's length")

-- the bars fill by their plain share: FlareUI (7.4.6) starts them where its own ring ends, which isn't there
local function full(bar) local _, max = bar:GetMinMaxValues() return bar:GetValue() / max end
for _, f in ipairs({ player, target, focus }) do
    assert(not f.Health.fuiStart and not f.Power.fuiStart, f.fuiUnit)
    local power = env.UnitPower(f.fuiUnit) / env.UnitPowerMax(f.fuiUnit)
    assert(near(full(f.Power), power), f.fuiUnit .. ": " .. full(f.Power) .. " for " .. power)
end
-- the gem: FlareUI's power, in its colour
assert(gem(player).Text:GetText() == "48" and gem(player).Stone.color[3] == 0.8)
state.player.power = 31
player.Power:SetValue(31)
assert(gem(player).Text:GetText() == "31")
player.Power:SetStatusBarColor(1, 0, 0)
assert(gem(player).Stone.color[1] == 1 and gem(player).Stone.color[3] == 0)

-- a rogue: combo points
state.player.class, env.ComboPoints = "ROGUE", 4
events:RunScript("OnEvent", "UNIT_POWER_UPDATE", "player", "COMBO_POINTS")
assert(gem(player).Text:GetText() == "4")
-- a druid: only with energy
state.player.class = "DRUID"
events:RunScript("OnEvent", "UNIT_DISPLAYPOWER", "player")
assert(gem(player).Text:GetText() == "31")
state.power = 3
events:RunScript("OnEvent", "UNIT_DISPLAYPOWER", "player")
assert(gem(player).Text:GetText() == "4")
state.power, state.player.class = 0, "MAGE"

-- an enemy without power: no number, the gem in the health bar's colour; with power, the count again
local realMax, realPercent = env.UnitPowerMax, env.UnitPowerPercent
env.UnitPowerMax = function(unit) return unit == "focus" and 0 or 100 end
focus.Health:SetStatusBarColor(0.9, 0.2, 0.1)
assert(gem(focus).Text:GetText() == "" and gem(focus).Stone.color[1] == 0.9)
env.UnitPowerMax = function() return 100 end
focus.Power:SetStatusBarColor(0.1, 0.2, 0.8)
assert(gem(focus).Text:GetText() == "20" and gem(focus).Stone.color[3] == 0.8)
-- the game hides the maximum: nothing compared, its own answer fades the number
env.UnitPowerMax = function() return "hidden" end
env.C_CurveUtil = { CreateCurve = function() return { SetType = function() end, AddPoint = function() end } end }
env.Enum.LuaCurveType = { Step = 1 }
env.UnitPowerPercent = function() return "hidden" end
focus.Power:SetValue(65)
assert(gem(focus).Text.alpha == "hidden" and #errors == 0)
env.UnitPowerMax, env.UnitPowerPercent = realMax, realPercent
focus.Power:SetValue(65)
assert(gem(focus).Text.alpha == 1)

-- the level fits inside the badge's rim, and again after FlareUI lays the level out by itself
local function levelFits(f)
    local ring = f.RingFrame
    local _, size = f.Level:GetFont()
    assert(size * 1.74 < ring.Disc:GetWidth() * 0.69, "level " .. size .. " in a badge of " .. ring.Disc:GetWidth())
    return size
end
local size = levelFits(player)
levelFits(target) levelFits(focus)
local skull = player.RingFrame.Skull:GetWidth()
Ring.LayoutLevel(player)
ui:flushTimers()
assert(math.abs(levelFits(player) - size) < 0.01 and math.abs(player.RingFrame.Skull:GetWidth() - skull) < 0.01)

-- FlareUI lays everything out again, twice: same sizes
UF:Refresh() ui:flushTimers()
local w, h, s = player.Health:GetWidth(), player:GetHeight(), player.RingFrame:GetScale()
UF:Refresh() ui:flushTimers()
assert(#errors == 0, errors[1])
assert(near(player.Health:GetWidth(), w) and near(player:GetHeight(), h) and near(player.RingFrame:GetScale(), s))
assert(art(player.Health:GetStatusBarTexture()) == "HealthFill" and near(h, 244 * 212 / 719))

-- threat goes on the case
local function case(f)
    for _, w in ipairs(ui.widgets) do if art(w) == "HealthFrame" and w.parent and w.parent.parent == f then return w end end
end
player.Border:SetBackdropBorderColor(1, 0, 0, 1)
assert(case(player) and case(player).color[1] == 1 and case(player).color[2] == 0, "threat colours the case")
player.Border:SetBackdropBorderColor(ns.BORDER_COLOR.r, ns.BORDER_COLOR.g, ns.BORDER_COLOR.b, 1)
assert(case(player).color[2] == 1, "its own colour at rest")

-- a fight: protected sizes and click areas wait
ui.combat = true
local setHeight = Widget.SetHeight
function Widget:SetHeight(v) assert(self ~= player, "a protected frame resized in a fight") return setHeight(self, v) end
events:RunScript("OnEvent", "PLAYER_REGEN_ENABLED") ui:flushTimers()
Widget.SetHeight = setHeight
ui.combat = false
assert(#errors == 0, errors[1])

-- a frame without a ring keeps FlareUI's bars in the gold frame
local tot = UF:GetUnitButton("targettarget")
assert(art(tot.Health:GetStatusBarTexture()) == "HealthFill" and not gem(tot))

-- the settings card
local canvas = env.CreateFrame("Frame", nil, env.UIParent)
local sample = UF.CreateSample(canvas, "player")
-- (a secret number in the settings window makes its scroll range secret, which breaks FlareUI's panel)
local realPower = env.UnitPower
env.UnitPower = function() return "hidden" end
local e = UF.DrawSample(sample, "runic", { preset = true })
env.UnitPower = realPower
assert(tonumber(gem(sample.dressed.runic).Text:GetText()), "a preview shows a sample number, never the real one")
assert(#errors == 0, errors[1])
assert(e.width > 0 and e.height > 0 and sample.dressed.runic:IsShown())
UF.DrawSample(sample, "gemstone", { preset = true })
assert(sample.dressed.gemstone:IsShown() and not sample.dressed.runic:IsShown() and #errors == 0, errors[1])
-- FlareUI Style's own preview stays FlareUI's, large or as a card; other settings' previews show the style in use
ns.SettingsPreview = { activeSpec = { key = "uf.frameStyle", value = "flareui" } }
UF.DrawSample(sample, "flareui")
assert(sample.plain:IsShown() and not sample.dressed.runic:IsShown(), "FlareUI Style previewed as itself")
ns.SettingsPreview.activeSpec = { key = "uf.pickColors" }
UF.DrawSample(sample, "flareui")
assert(sample.dressed.runic:IsShown() and not sample.plain:IsShown())
-- leaving Edit Mode: the focus is gone and its frame turns to a sample, health colour first, while the power bar
-- still holds the real, secret number (and the client may go on calling its value secret)
local was, editing = state.focus, ns.EditPreviewing
env.UnitPowerMax = function() return "hidden" end
focus.Power:SetValue("hidden")
state.focus, ns.EditPreviewing = nil, function() return true end
focus.Health:SetStatusBarColor(0.5, 0.5, 0.5)
assert(gem(focus).Text:GetText() == "")
local getValue = Widget.GetValue
function Widget:GetValue() return "hidden" end
focus.Power:SetValue(0.5)
assert(gem(focus).Text:GetText() == "1500", gem(focus).Text:GetText())
Widget.GetValue, state.focus, ns.EditPreviewing = getValue, was, editing
print("runic: ok")
