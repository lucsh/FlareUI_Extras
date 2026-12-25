-- FlareUI's nameplate test up to its combo points, then this addon on FlareUI's own row of points
local f = assert(io.open("tools/tests/nameplate-extras.lua"))
local source = f:read("*a") f:close()
source = source:sub(1, assert(source:find("%-%- IN COMBAT PLATES"), "FlareUI's test setup has changed") - 1)
-- the addon loads after FlareUI's files and before any plate is up
source = source:gsub('local extras = assert', 'EXTRAS(ui, ns, env)\nlocal extras = assert', 1)
local addon = { db = {} }
local account = "Main"
function EXTRAS(ui, ns, env)
    env.FlareUI = ns
    ns.db.GetCurrentProfile = function() return account end
    -- Blizzard's own point, as the client has it
    local make = env.CreateFrame
    env.CreateFrame = function(kind, name, parent, template)
        local w = make(kind, name, parent, template)
        if template == "RogueComboPointTemplate" then
            function w:Setup() end
            function w:SetActive(lit) self.lit = lit end
            w.SetActiveNoAnimation = w.SetActive
        end
        return w
    end
    for _, file in ipairs({ "Shape", "PlateGems" }) do
        setfenv(assert(loadfile(ADDON_DIR .. "/" .. file .. ".lua")), env)("FlareUI_Extras", addon)
    end
end
local ui, ns, env, NP, db, plate, setPoints = assert(loadstring(source ..
    "\nreturn ui, ns, env, NP, db, plate, function(v) points = v end", "=plate-setup"))()
env.issecretvalue = function(v) return v == "hidden" end
env.canaccessvalue = function(v) return v ~= "hidden" end

-- the settings: beside FlareUI's own switches
ns.Copy = { modules = {}, sections = {}, rows = {} }
ui:load("Settings/Registry.lua", ns)
local S, friendly = ns.Settings, false
S:Module{ key = "np", tabs = { { key = "general" }, { key = "extras" } } }
S:Module{ key = "qol", tabs = { { key = "gameplay" } } }
S:Row{ key = "np.comboPoints", tab = "extras", section = "np.marks", half = true,
    get = function() return db.comboPoints end, hidden = function() return friendly end }
S:Row{ key = "np.comboScale", kind = "range", tab = "extras", section = "np.marks", rank = 3.5, get = function() return 100 end }
S:Row{ key = "qol.plateCombo", tab = "gameplay", section = "qol.other", get = function() return false end }
addon.PlateGems.Start()
local row = S.rows["np.comboGems"]
assert(row:IsHidden() and S.rows["qol.comboGems"]:IsHidden(), "nothing to dress with combo points off")

db.comboPoints, NP.ready = true, true
NP.ApplyCombo()
local function gems() return assert(ui:find(function(w) return w:GetParent() == plate and type(w.gems) == "table" end)).gems end
local function look(p) return p.fuxStone and p.fuxStone:IsShown() and "stone" or p.blizz:IsShown() and "blizz" or p.gem:IsShown() and "flare" end
-- off (as installed): FlareUI's points
assert(not row:IsHidden() and row:Get() == false)
friendly = true assert(row:IsHidden()) friendly = false
local keys = {}
for _, r in ipairs(S.SectionRows(S.modules.np.sectionByKey["np.marks"])) do keys[#keys + 1] = r.key end
assert(table.concat(keys, " ") == "np.comboPoints np.comboGems np.comboScale", table.concat(keys, " "))
for _, p in ipairs(gems()) do assert(look(p) == "blizz") end

-- on: at once
row:Set(true)
for i, p in ipairs(gems()) do
    local lit = p.fuxStone.lit
    local low, high = lit:GetMinMaxValues()
    assert(look(p) == "stone" and not p.blizz:IsShown() and not p.gem:IsShown())
    assert(low == i - 1 and high == i and lit:GetValue() == 3, "lit by its range")
    local frame = p.fuxStone.frame
    low, high = frame:GetMinMaxValues()
    assert(low == i - 1 and high == i and frame:GetValue() == 3, "its frame too: an empty point shows nothing")
    assert(#p.fuxStone.regions == 0, "nothing drawn that is always there")
    assert(p.fuxStone:GetWidth() <= ns.ComboPointStep(14), "clear of its neighbour")
end
-- the client tells every frame inside when the row is shown or hidden; the double tells only the row
do
    local function Tell(f, event)
        for _, c in ipairs(f.children) do
            if c:IsShown() then c:RunScript(event) Tell(c, event) end
        end
    end
    local r = gems()[1]:GetParent()
    for name, event in pairs({ Show = "OnShow", Hide = "OnHide" }) do
        local plain = r[name]
        r[name] = function(self)
            local was = self:IsShown()
            plain(self)
            if was ~= self:IsShown() then Tell(self, event) end
        end
    end
end
-- a gained point flashes, by itself
local function flashed()
    local list = {}
    for i, p in ipairs(gems()) do
        local anim = p.fuxStone.flash.anim
        if anim:IsPlaying() then list[#list + 1] = i end
        anim:Stop()
    end
    return table.concat(list, " ")
end
local function gain(n) setPoints(n) ui:emit("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS") end
assert(flashed() == "", "none for being switched on")
gain(4) assert(flashed() == "4")
gain(4) assert(flashed() == "", "none without a gain")
gain(0) assert(flashed() == "")
gain(1) assert(flashed() == "1", "the first one after spending them")
gain(3) assert(flashed() == "2 3", "two at once")
-- the plate leaves the screen and comes back
local ours = NP.PartsFor
NP.PartsFor = function() end NP.ComboPlateChanged()
NP.PartsFor = ours NP.ComboPlateChanged()
assert(gems()[1]:IsVisible() and flashed() == "", "a plate that is back")
-- another target, with points on it
setPoints(5) ui:emit("PLAYER_TARGET_CHANGED") assert(flashed() == "", "a new target")
gain("hidden") assert(flashed() == "") gain(5) assert(flashed() == "", "a hidden count compares with nothing")
assert(gems()[5].fuxStone.lit:GetValue() == 5 and look(gems()[5]) == "stone")
-- a hidden count is handed on as it is
ns.SetComboPoint(gems()[1], "hidden", true)
assert(gems()[1].fuxStone.lit:GetValue() == "hidden" and gems()[1].fuxStone.frame:GetValue() == "hidden" and look(gems()[1]) == "stone")
ns.SetComboPoint(gems()[1], 5, false)
-- FlareUI's size
local w = gems()[1].fuxStone:GetWidth()
ns.SizeComboPoint(gems()[1], 28)
assert(gems()[1].fuxStone:GetWidth() > w * 1.8)
-- the resource bar's points (a black socket) stay FlareUI's
local bar = ns.CreateComboPoint(env.UIParent, 1, 20, true)
ns.SetComboPoint(bar, 1, false)
assert(look(bar) == "blizz" and not bar.fuxStone)
-- a preview made while it is on
local sample = ns.CreateComboPoint(env.UIParent, 2, 14)
ns.SetComboPoint(sample, 3, false)
assert(look(sample) == "stone")

-- off again: FlareUI's, with the count it had
row:Set(false)
assert(look(gems()[1]) == "blizz" and gems()[5].blizz.lit and look(sample) == "blizz")
gain(1) gain(2) row:Set(true) assert(flashed() == "", "none left over from while it was off")
account = "Alt"
assert(row:Get() == false, "each FlareUI profile has its own")
print("plategems: ok")
