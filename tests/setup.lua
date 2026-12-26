-- FlareUI's live test sets up its frames (it stops at UF:Init()); this addon then runs on them.
local f = assert(io.open("tools/tests/unitframes-live.lua"))
local source = f:read("*a") f:close()
local cut = assert(source:find("UF:Init%(%)"), "FlareUI's test setup has changed")
-- FlareUI Style, with a focus frame too
source = source:sub(1, cut - 1)
    :gsub("local focusDb = {.-}\n", 'local focusDb = { enabled = true, width = 110, height = 30, powerHeight = 8, rangeCheck = false }\n')
    :gsub("focus = focusDb }", "focus = focusDb, targettarget = { enabled = true, width = 100, height = 24, powerHeight = 4, rangeCheck = false } }", 1)
    :gsub("styleStart = true,", "styleStart = true, foreverStyle = true, plateStyle = false,", 1)
local ui, ns, env, UF, state, Widget = assert(loadstring(source .. "\nreturn ui, ns, env, UF, state, Widget", "=live-setup"))()

-- what this addon calls that the doubles lack
local editMode = env.LibStub("FlareEditMode")
editMode.IsInEditMode = editMode.IsInEditMode or function() return false end
for _, name in ipairs({ "SetOrientation", "SetDegrees" }) do
    if not Widget[name] then Widget[name] = function(self, v) self[name .. "Value"] = v end end
end
function Widget:SetDrawLayer(layer, sub) self.layer, self.sub = layer, sub end
-- a width from its anchors, as the client gives it (the doubles know only the sizes that were set)
local plainWidth = Widget.GetWidth
local function side(point) return point:find("LEFT") and "l" or point:find("RIGHT") and "r" end
local function edge(self, want, depth)
    if depth > 12 then return end
    if self.allPoints then return edge(self.allPoints, want, depth + 1) end
    if self.fuiUnit then return want == "l" and 0 or self.width end
    for _, p in ipairs(self.points) do
        if side(p[1]) == want then
            local rel, relPoint, x = p[2], p[3], p[4]
            if type(rel) ~= "table" then rel, relPoint, x = self.parent, p[1], p[2] end
            local at = side(relPoint or p[1])
            local base = at and edge(rel, at, depth + 1)
            return base and base + (type(x) == "number" and x or 0)
        end
    end
end
function Widget:GetWidth()
    if not self.region and #self.points >= 2 then
        local l, r = edge(self, "l", 0), edge(self, "r", 0)
        -- (a settings sample has no place on the screen while it is drawn: the client says 0)
        local top = self
        while top and not top.fuiSample do top = top.parent end
        if top and side(self.points[1][1]) then return 0 end
        if l and r then return r - l end
    end
    return plainWidth(self)
end
local setScale = Widget.SetScale
function Widget:SetScale(v) assert(v > 0, "Scale must be > 0") return setScale(self, v) end
local ACCOUNT = "Main"
ns.db.GetCurrentProfile = function() return ACCOUNT end
local dbCallbacks = {}
function ns.db.RegisterCallback(owner, event, handler)
    dbCallbacks[event] = dbCallbacks[event] or {}
    dbCallbacks[event][owner] = handler
end
local function fireDb(event, ...) for _, h in pairs(dbCallbacks[event] or {}) do h(event, ns.db, ...) end end

local errors, chat = {}, {}
env.geterrorhandler = function() return function(e) errors[#errors + 1] = e end end
env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, t) chat[#chat + 1] = t end }
env.SlashCmdList = env.SlashCmdList or {}
env._G = env
env.C_Timer.NewTicker = function() end
env.Enum.PowerType.Rage, env.Enum.PowerType.Energy = 1, 3
env.UnitPowerType = function() return state.power or 0 end
env.issecretvalue = function(v) return v == "hidden" end
state.targettarget = { name = "Juniper", health = 70, power = 20, level = 40, online = true }
state.focus = { name = "Wolf", health = 50, power = 20, level = 40, online = true, hostile = true }

-- FlareUI 7.4.6: values through a curve on the unit's percent
env.Enum.LuaCurveType = env.Enum.LuaCurveType or { Linear = 0, Step = 1 }
env.C_CurveUtil = { CreateCurve = function()
    return { points = {}, SetType = function() end, AddPoint = function(self, x, y) table.insert(self.points, { x, y }) end }
end }
local function Along(curve, x)
    local p = type(curve) == "table" and curve.points
    if not p then return x * 100 end
    for i = 2, #p do
        if x <= p[i][1] then return p[i - 1][2] + (p[i][2] - p[i - 1][2]) * (x - p[i - 1][1]) / (p[i][1] - p[i - 1][1]) end
    end
    return p[#p][2]
end
env.UnitHealthPercent = function(unit, _, curve) return Along(curve, env.UnitHealth(unit) / env.UnitHealthMax(unit)) end
env.UnitPowerPercent = function(unit, _, _, curve) return Along(curve, env.UnitPower(unit) / env.UnitPowerMax(unit)) end

UF:Init()
ui:flushTimers()
local Ring = ns.UFRing
assert(Ring.Style() == "flareui", Ring.Style())
env.FlareUI = ns

-- the settings row, as FlareUI declares it
ns.Settings = { rows = { ["uf.frameStyle"] = { choices = { "flareui", "forever", "addon" } } } }
ns.Copy = { rows = { ["uf.frameStyle"] = { desc = "Styles" } } }

local row = ns.Settings.rows["uf.frameStyle"]
local addon = {}
env.AbbreviateNumbers = tostring
env.ComboPoints = 0
env.GetComboPoints = function() return env.ComboPoints end
Widget.SetTextureSliceMargins = Widget.SetTextureSliceMargins or function() end
local clean = { UF.CreateSample, UF.DrawSample, Ring.ChooseStyle, Ring.ChosenStyle, Ring.BarStart }
-- a reload: FlareUI's own functions again, then the addon's files as the TOC lists them
local function load()
    addon = {}
    UF.CreateSample, UF.DrawSample, Ring.ChooseStyle, Ring.ChosenStyle, Ring.BarStart = unpack(clean, 1, 5)
    for i = 4, 5 do row.choices[i] = nil end
    for line in io.lines(ADDON_DIR .. "/FlareUI_Extras.toc") do
        local file = line:match("^(%w+%.lua)%s*$")
        if file then
            local chunk = assert(loadfile(ADDON_DIR .. "/" .. file))
            setfenv(chunk, env)
            chunk("FlareUI_Extras", addon)
        end
    end
    local frame
    for i = #ui.widgets, 1, -1 do
        if ui.widgets[i].events.PLAYER_LOGIN and ui.widgets[i].scripts.OnEvent then frame = ui.widgets[i] break end
    end
    frame:RunScript("OnEvent", "PLAYER_LOGIN")
    ui:flushTimers()
    assert(#errors == 0, errors[1])
    return frame
end

local player, target, focus = UF:GetUnitButton("player"), UF:GetUnitButton("target"), UF:GetUnitButton("focus")
assert(player and target and focus and player.RingFrame:IsShown())
local function art(tex) return (tostring(tex:GetTexture()):match("([^\\]+)%.tga$")) end

