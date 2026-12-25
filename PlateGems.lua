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

local points = setmetatable({}, { __mode = "k" })    -- FlareUI's point -> { count, size, seen }

local function On() return ns.db and ns.db.plateGems and ns.db.plateGems[ns.Profile()] or false end

-- A gained point lights up white for a moment, stone and all
local function BuildFlash(stone, level)
    local flash = CreateFrame("Frame", nil, stone)
    flash:SetFrameLevel(level)
    flash:SetAlpha(0)
    for key, art in pairs({ gem = "GemPoint", frame = "GemPointFrame" }) do
        flash[key] = flash:CreateTexture(nil, "OVERLAY")
        flash[key]:SetTexture(Art(art))
        flash[key]:SetBlendMode("ADD")
    end
    flash.gem:SetVertexColor(1, 0.85, 0.7)
    flash.anim = flash:CreateAnimationGroup()
    for order, step in ipairs({ { 0, 1, 0.1 }, { 1, 0, 0.5 } }) do
        local a = flash.anim:CreateAnimation("Alpha")
        a:SetFromAlpha(step[1])
        a:SetToAlpha(step[2])
        a:SetDuration(step[3])
        a:SetOrder(order)
    end
    return flash
end

local function Flash(stone)
    -- (FlareUI shows its row only after setting the points: nothing plays on a hidden frame)
    if not stone:IsVisible() then stone.waiting = true return end
    stone.flash.anim:Stop()
    stone.flash.anim:Play()
end

local function Build(p)
    local stone = CreateFrame("Frame", nil, p)
    -- gem and frame are both bars, full or empty by their range: a point you don't have shows nothing, and the count,
    -- which can be secret, is only handed on
    local function Bar(art, level)
        local bar = CreateFrame("StatusBar", nil, stone)
        bar:SetFrameLevel(stone:GetFrameLevel() + level)
        bar:SetStatusBarTexture(Art(art))
        bar:SetMinMaxValues(p.index - 1, p.index)
        return bar
    end
    stone.lit, stone.frame = Bar("GemPoint", 1), Bar("GemPointFrame", 2)
    stone.lit:SetStatusBarColor(COLOR[1], COLOR[2], COLOR[3])
    stone.flash = BuildFlash(stone, stone:GetFrameLevel() + 3)
    stone:SetScript("OnShow", function()
        if not stone.waiting then return end
        stone.waiting = nil
        Flash(stone)
    end)
    -- FlareUI doesn't tell its points of a count of 0, it hides them. (Hidden for another reason, as a plate off the
    -- screen, they keep their count, and don't flash when they are back.)
    stone:SetScript("OnHide", function()
        stone.waiting = nil
        stone.flash.anim:Stop()
        if ns.Plain(GetComboPoints("player", "target")) == 0 then points[p].seen = 0 end
    end)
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
    ns.Centre(stone.frame, w, FRAME.h * k, stone)
    ns.Centre(stone.lit, GEM.w * k, GEM.h * k, stone)
    ns.Centre(stone.flash, w, FRAME.h * k, stone)
    ns.Centre(stone.flash.gem, GEM.w * k * 1.2, GEM.h * k * 1.2, stone.flash)
    ns.Centre(stone.flash.frame, w * 1.2, FRAME.h * k * 1.2, stone.flash)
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
    p.fuxStone.frame:SetValue(kept.count)
    p.fuxStone:Show()
end

local create, resize, set = flare.CreateComboPoint, flare.SizeComboPoint, flare.SetComboPoint
PG.usable = create and resize and set and flare.ComboPointStep and true or false
-- (now, not at login: FlareUI makes points as soon as a plate needs them)
if PG.usable then
    function flare.CreateComboPoint(parent, i, size, black, ...)
        local p = create(parent, i, size, black, ...)
        if not black and p and p.gem and p.index then
            points[p] = { count = 0, size = size, seen = 0 }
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
    function flare.SetComboPoint(p, count, animate, ...)
        set(p, count, animate, ...)
        local kept = points[p]
        if kept then
            kept.count = count
            Dress(p)
            -- animate: FlareUI's word that this isn't a new target. A hidden count can't be compared: no flash
            local now, seen = ns.Plain(count), kept.seen
            kept.seen = now
            if animate and now and seen and On() and seen < p.index and p.index <= now then Flash(p.fuxStone) end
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
            desc = "Combo points on nameplates as gems in stone frames, like the gem of the Runic frame style. Only the points you have are shown. For every type of plate. If they look small, raise Combo Point Scale on FlareUI's Nameplates page." }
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
