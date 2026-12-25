-- not picked: the option is there, the frames are untouched
load()
assert(#row.choices == 6 and row.choices[4][1] == "runic" and row.choices[5][1] == "gemstone" and row.choices[6][2] == "Azerite", "the new styles")
assert(ns.Copy.rows["uf.frameStyle"].desc:find("Azerite"))
assert(not addon.active and player.Border:GetParent() == player and art(player.Health:GetStatusBarTexture()) ~= "hp_cap_bar")

-- picking it: shown as picked, drawn only after the reload
Ring.ChooseStyle("azerite")
assert(Ring.ChosenStyle() == "azerite" and Ring.Style() == "flareui" and Ring.choice == nil)
assert(player.Border:GetParent() == player, "nothing changes before the reload")
Ring.ChooseStyle("forever")
assert(Ring.ChosenStyle() == "forever")
Ring.ChooseStyle("flareui")
assert(Ring.ChosenStyle() == "flareui")
Ring.ChooseStyle("azerite")
-- the pick belongs to FlareUI's profile
ACCOUNT = "Alt" assert(Ring.ChosenStyle() == "flareui") 
fireDb("OnProfileCopied", "Main") assert(Ring.ChosenStyle() == "azerite")
fireDb("OnProfileReset") assert(Ring.ChosenStyle() == "flareui")
ACCOUNT = "Main" assert(Ring.ChosenStyle() == "azerite")

-- after the reload
local events = load()
assert(addon.active, "active")
local hidden = player.Border:GetParent()
assert(player.Health:GetWidth() < player:GetWidth() and player.Health:GetWidth() > player:GetWidth() * 0.8,
    "the bar keeps FlareUI's length: " .. player.Health:GetWidth())
assert(hidden ~= player and not hidden:IsShown() and target.Separator:GetParent() == hidden)
for _, f in ipairs({ player, target, focus }) do
    assert(art(f.Health:GetStatusBarTexture()) == (f == player and "hp_cap_bar" or "Clear"), f.fuiUnit)
    assert(f:GetBackdrop() == nil)
    assert(f.Name:GetParent() ~= hidden and f.HealthText:GetParent() ~= hidden, "FlareUI's texts stay")
    assert(f.RingFrame.BarHoleCut == nil)
end
-- a frame without a ring: the small bar, its power a line along the foot
local tot = UF:GetUnitButton("targettarget")
assert(tot and not (tot.RingFrame and tot.RingFrame:IsShown()) and art(tot.Health:GetStatusBarTexture()) == "cast_bar")
assert(tot.Power:GetHeight() <= 4 and tot.Border:GetParent() == hidden)
-- the player's power: the mana orb in the portrait's place; the target keeps its portrait and gets a crystal
assert(art(player.Power:GetStatusBarTexture()) == "orb2" and player.Power.SetOrientationValue == "VERTICAL")
assert(art(player.RingFrame.Art) == "orb_case_hi" and player.Portrait:GetParent() == hidden)
assert(art(target.Power:GetStatusBarTexture()) == "power_crystal_small_front")
assert(art(target.RingFrame.Art) == "portrait_frame_hi" and target.Portrait:GetParent() == target)
assert(player.Power.barColor[1] == addon.MANA_ORB[1])

-- the target's flipped fill follows FlareUI's colour
target.Health:SetStatusBarColor(0.1, 0.9, 0.3)
local flipped
for _, c in ipairs(target.Health.children) do
    if c.Fill and c.allPoints == target.Health:GetStatusBarTexture() then flipped = c.Fill end
end
assert(flipped and art(flipped) == "hp_cap_bar" and flipped.color[2] == 0.9 and flipped.coords[1] == 1)

-- FlareUI goes on driving the same bar
state.player.health = 40
UF:Refresh()
ui:flushTimers()
assert(#errors == 0, errors[1])
assert(player.Health:GetValue() == 40, "FlareUI fills the bar")
assert(art(player.Health:GetStatusBarTexture()) == "hp_cap_bar", "dressed again after a full layout")
assert(player.Border:GetParent() == hidden)

-- another resource, in a fight
ui.combat = true
state.power = 1
events:RunScript("OnEvent", "UNIT_DISPLAYPOWER", "player")
assert(art(player.Power:GetStatusBarTexture()) == "power-crystal-ice-front-cropped" and art(player.RingFrame.Art) == "pw_crystal_case")
state.power = "hidden"
events:RunScript("OnEvent", "UNIT_DISPLAYPOWER", "player")
assert(art(player.Power:GetStatusBarTexture()) == "power_crystal_front_cropped", "a secret type: the plain crystal")
assert(player.Power.barColor[1] == 0.1 and player.Power.barColor[3] == 0.8, "the crystal in FlareUI's power colour, not the orb's")
state.power = 0
events:RunScript("OnEvent", "UNIT_DISPLAYPOWER", "player")
ui.combat = false
assert(art(player.Power:GetStatusBarTexture()) == "orb2" and #errors == 0, errors[1])

-- threat goes on the case
player.Border:SetBackdropBorderColor(1, 0, 0, 1)
local case
for _, r in ipairs(player.Health.regions) do if art(r) == "hp_cap_case" then case = r end end
assert(case and case.color[1] == 1 and case.color[2] == 0, "threat colours the case")
local rest = ns.BORDER_COLOR
player.Border:SetBackdropBorderColor(rest.r, rest.g, rest.b, 1)
assert(case.color[1] == case.color[2], "grey at rest")

-- fitting again moves nothing
local w1, s1 = player.Health:GetWidth(), player.RingFrame:GetScale()
events:RunScript("OnEvent", "PLAYER_REGEN_ENABLED")
ui:flushTimers()
assert(math.abs(player.Health:GetWidth() - w1) < 0.01 and math.abs(player.RingFrame:GetScale() - s1) < 0.001, "stable")

-- the settings cards: each style in its own look, on one canvas
local canvas = env.CreateFrame("Frame", nil, env.UIParent)
local sample = UF.CreateSample(canvas, "player")
local e = UF.DrawSample(sample, "azerite", { preset = true })
assert(#errors == 0, errors[1])
assert(e and e.width > 0 and sample.dressed.azerite:IsShown() and not sample.plain:IsShown())
assert(art(sample.Health:GetStatusBarTexture()) == "hp_cap_bar")
e = UF.DrawSample(sample, "flareui", { preset = true })
assert(e and sample.plain:IsShown() and not sample.dressed.azerite:IsShown() and art(sample.Health:GetStatusBarTexture()) ~= "hp_cap_bar")
UF.DrawSample(sample, "flareui")
assert(sample.dressed.azerite:IsShown(), "the other previews show the style in use")
UF.DrawSample(sample, "forever", { preset = true })
assert(sample.plain:IsShown() and #errors == 0, errors[1])

-- no art for Azerite: Runic alone, and a word when Azerite was picked
env.C_AddOns.DoesAddOnExist = function() return false end
load()
assert(#row.choices == 5 and row.choices[4][1] == "runic" and not addon.active and chat[#chat]:find("needs AzeriteUI6"))
assert(Ring.ChosenStyle() == "flareui")
print("azerite: ok")
