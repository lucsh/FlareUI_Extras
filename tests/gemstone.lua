env.FlareUI_ExtrasDB = nil
load()
Ring.ChooseStyle("gemstone")
local events = load()
assert(addon.active == "gemstone")
local function gem(f)
    for _, c in ipairs(f.children) do if c.Stone and c.Text then return c end end
end
-- the player: the big gem in the portrait's place, FlareUI's own power bar filling it
assert(art(player.Power:GetStatusBarTexture()) == "GemBig" and player.Power.SetOrientationValue == "VERTICAL")
assert(art(player.RingFrame.Art) == "GemFrameBig" and not player.Portrait:GetParent():IsShown())
assert(gem(player).Text:GetText() == "48" and not gem(player).Frame:IsShown() and not gem(player).Sub:IsShown())
assert(not player.PowerText:GetParent():IsShown())
-- the target: its portrait, a small gem
assert(art(target.Power:GetStatusBarTexture()) == "Gem" and art(target.RingFrame.Art) == "Ring")
assert(target.Portrait:GetParent() == target and gem(target).Frame:IsShown())
-- no stone bar anywhere
for _, w in ipairs(ui.widgets) do assert(art(w) ~= "PowerFrame") end

-- a target without power: no gem
local realMax = env.UnitPowerMax
env.UnitPowerMax = function() return 0 end
target.Power:SetValue(0)
assert(gem(target):GetAlpha() == 0 and target.Power:GetAlpha() == 0 and player.Power:GetAlpha() == 1)
env.UnitPowerMax = realMax
target.Power:SetValue(65)
assert(gem(target):GetAlpha() == 1 and target.Power:GetAlpha() == 1)

-- a rogue: energy, and the combo points under it
state.player.class, env.ComboPoints = "ROGUE", 3
events:RunScript("OnEvent", "UNIT_POWER_UPDATE", "player", "COMBO_POINTS")
assert(gem(player).Text:GetText() == "48" and gem(player).Sub:IsShown() and gem(player).Sub:GetText() == "3")
state.player.class = "MAGE"

local h, s = player:GetHeight(), player.RingFrame:GetScale()
UF:Refresh() ui:flushTimers() UF:Refresh() ui:flushTimers()
assert(#errors == 0, errors[1])
assert(math.abs(player:GetHeight() - h) < 0.01 and math.abs(player.RingFrame:GetScale() - s) < 0.001, "stable")
assert(art(player.Power:GetStatusBarTexture()) == "GemBig" and not player.Portrait:GetParent():IsShown())

local sample = UF.CreateSample(env.CreateFrame("Frame", nil, env.UIParent), "player")
local realPower = env.UnitPower
env.UnitPower = function() return "hidden" end
local e = UF.DrawSample(sample, "gemstone", { preset = true })
env.UnitPower = realPower
assert(#errors == 0, errors[1])
assert(e.width > 0 and tonumber(gem(sample.dressed.gemstone).Text:GetText()))
-- leaving Edit Mode: the target is gone and its frame turns to a sample, health colour first, while the power bar
-- still holds the real, secret number (and the client may go on calling its value secret)
local was, editing = state.target, ns.EditPreviewing
env.UnitPowerMax = function() return "hidden" end
target.Power:SetValue("hidden")
state.target, ns.EditPreviewing = nil, function() return true end
target.Health:SetStatusBarColor(0.5, 0.5, 0.5)
assert(gem(target).Text:GetText() == "")
local getValue = Widget.GetValue
function Widget:GetValue() return "hidden" end
target.Power:SetValue(0.5)
assert(gem(target).Text:GetText() == "1500", gem(target).Text:GetText())
Widget.GetValue, state.target, ns.EditPreviewing = getValue, was, editing
print("gemstone: ok")
