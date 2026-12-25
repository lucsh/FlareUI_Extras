-- Gem Combo Points: the combo points on nameplates as Runic's gem in its stone frame.
-- FlareUI makes, sizes and counts its points through three functions (Core.lua 3); each point on a nameplate gets a
-- gem of its own beside FlareUI's two looks. (The resource bar asks for its points with a black socket: left alone.)
local _, ns = ...
local flare = FlareUI
local PG = {}
ns.PlateGems = PG

local COLOR = { 1, 0.35, 0.2 }                       -- (as Runic's gem shows combo points)
local FRAME, GEM = { w = 150, h = 169 }, { w = 88, h = 104 }   -- the art's proportions
local function Art(name) return "Interface\\AddOns\\FlareUI_Extras\\Runic\\" .. name .. ".tga" end

local points = setmetatable({}, { __mode = "k" })    -- FlareUI's point -> { count, size }

local function On() return ns.db and ns.db.plateGems and ns.db.plateGems[ns.Profile()] or false end

local function Build(p)
    local stone = CreateFrame("Frame", nil, p)
    local socket = stone:CreateTexture(nil, "BACKGROUND")
    socket:SetTexture(Art("GemPoint"))
    socket:SetVertexColor(0.1, 0.1, 0.12)
    -- full or empty by its range: the count can be secret, and is only handed on
    local lit = CreateFrame("StatusBar", nil, stone)
    lit:SetStatusBarTexture(Art("GemPoint"))
    lit:SetStatusBarColor(COLOR[1], COLOR[2], COLOR[3])
    lit:SetMinMaxValues(p.index - 1, p.index)
    local top = CreateFrame("Frame", nil, stone)
    top:SetAllPoints()
    top:SetFrameLevel(lit:GetFrameLevel() + 1)
    local frame = top:CreateTexture(nil, "ARTWORK")
    frame:SetTexture(Art("GemPointFrame"))
    frame:SetAllPoints()
    stone.socket, stone.lit = socket, lit
    return stone
end

local function Size(p, size)
    local stone = p.fuxStone
    if not stone then return end
    local w = flare.ComboPointStep(size) - 1         -- (as wide as FlareUI's spacing lets it be)
    local k = w / FRAME.w
    stone:SetSize(w, FRAME.h * k)
    stone:ClearAllPoints()
    stone:SetPoint("TOP", p, "TOP")                  -- (it is taller: down, away from the health bar)
    ns.Centre(stone.socket, GEM.w * k, GEM.h * k, stone)
    ns.Centre(stone.lit, GEM.w * k, GEM.h * k, stone)
end

-- after FlareUI drew its point
local function Dress(p)
    local kept = points[p]
    if not kept then return end
    if not On() then
        if p.fuxStone then p.fuxStone:Hide() end
        return
    end
    if not p.fuxStone then
        p.fuxStone = Build(p)
        Size(p, kept.size)
    end
    p.gem:Hide()
    if p.blizz then p.blizz:Hide() end
    p.fuxStone.lit:SetValue(kept.count)
    p.fuxStone:Show()
end

local create, resize, set = flare.CreateComboPoint, flare.SizeComboPoint, flare.SetComboPoint
PG.usable = create and resize and set and flare.ComboPointStep and true or false
-- (now, not at login: FlareUI makes points as soon as a plate needs them)
if PG.usable then
    function flare.CreateComboPoint(parent, i, size, black, ...)
        local p = create(parent, i, size, black, ...)
        if not black and p and p.gem and p.index then
            points[p] = { count = 0, size = size }
            Dress(p)
        end
        return p
    end
    function flare.SizeComboPoint(p, size, ...)
        resize(p, size, ...)
        if points[p] then
            points[p].size = size
            Size(p, size)
        end
    end
    function flare.SetComboPoint(p, count, ...)
        set(p, count, ...)
        if points[p] then
            points[p].count = count
            Dress(p)
        end
    end
end

-- FlareUI's own look comes back by drawing the point again
local function DrawAll()
    for p, kept in pairs(points) do flare.SetComboPoint(p, kept.count, false) end
end

local function Set(on)
    ns.db.plateGems[ns.Profile()] = on and true or nil
    DrawAll()
end

function PG.Start()
    local S, copy = flare.Settings, flare.Copy
    if not (PG.usable and S and S.rows and S.Row and copy and copy.rows) then return end
    ns.db.plateGems = ns.db.plateGems or {}
    -- beside each of FlareUI's two switches: its own plates', and Blizzard's plates'
    for key, beside in pairs({ ["np.comboGems"] = S.rows["np.comboPoints"], ["qol.comboGems"] = S.rows["qol.plateCombo"] }) do
        copy.rows[key] = { label = "Gem Combo Points", tags = { "runic", "gem" },
            desc = "Combo points on nameplates as gems in stone frames, like the gem of the Runic frame style. For every type of plate. If they look small, raise Combo Point Scale on FlareUI's Nameplates page." }
        S:Row{ key = key, tab = beside.tab, section = beside.section, half = true,
            get = On, set = Set, resetValue = function() return false end,
            hidden = function() return beside:IsHidden() or not beside:Get() end,
            disabled = beside.disabled }
    end
    if flare.db.RegisterCallback then
        flare.db.RegisterCallback(PG, "OnProfileChanged", DrawAll)
        flare.db.RegisterCallback(PG, "OnProfileReset", function() Set(false) end)
        flare.db.RegisterCallback(PG, "OnProfileCopied", function(_, _, from) Set(ns.db.plateGems[from]) end)
    end
    DrawAll()
end
