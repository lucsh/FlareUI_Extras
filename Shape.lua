-- FlareUI's own regions, given AzeriteUI's art, sizes and places. FlareUI still fills, colours, shows
-- and hides them. Nothing here reads a health or power value.
-- The numbers are AzeriteUI's own sizes and offsets (Lars Norberg, MIT), measured from the middle of
-- the health bar and scaled so that the bar is as long as FlareUI made it.
local _, ns = ...
local GREY = ns.UI_GREY
local EDGE = 4   -- FlareUI's INSET

local BIG = {      -- frames with a portrait ring
    bar = "hp_cap_bar", w = 386, h = 40,
    case = "hp_cap_case", caseW = 716, caseH = 188, caseX = 2, caseY = 0, caseLayer = "BORDER",
}
local SMALL = {    -- frames without one
    bar = "cast_bar", w = 113, h = 14,
    case = "cast_back", caseW = 193, caseH = 93, caseX = 2, caseY = -1, caseLayer = "BACKGROUND",
}

local function Tex(skin, key, parent, art, layer, sub)
    local t = skin[key]
    if not t then
        t = parent:CreateTexture(nil, layer, nil, sub)
        if art then t:SetTexture(ns.Art(art)) end
        skin[key] = t
    end
    return t
end

ns.Tex = Tex

local function Centre(region, w, h, rel, x, y)
    region:ClearAllPoints()
    region:SetSize(w, h)
    region:SetPoint("CENTER", rel, "CENTER", x or 0, y or 0)
end

ns.Centre = Centre

-- The length FlareUI gave the bar: its heals and shields are laid out for that. A bar held only by its
-- anchors is 0 wide until its frame has a place on the screen (a settings sample, as it is drawn): then the
-- frame's own width, less FlareUI's edge on both sides.
function ns.BarLength(f)
    local length = not f.fuiSample and f.Health:GetWidth() or 0
    return length > 0 and length or f:GetWidth() - 2 * EDGE
end

-- the side FlareUI has the ring on, as it last placed it (kept: the styles place it again)
function ns.RingSide(skin, ring)
    local _, _, side = ring:GetPoint(1)
    if side == "LEFT" or side == "RIGHT" then skin.side = side end
    return skin.side
end

--------------------------------------------------
-- THE HEALTH BAR
--------------------------------------------------
-- What FlareUI draws over the bar (heals, shields, trail, highlight) is cut to the bar's shape
local function CutToShape(skin, f, art)
    if not skin.mask then
        skin.mask = f:CreateMaskTexture()
        skin.mask:SetAllPoints(f.Health)
        skin.cut = {}
    end
    if skin.maskArt ~= art then
        skin.maskArt = art
        skin.mask:SetTexture(art, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    end
    local function Cut(region)
        if region and not skin.cut[region] then
            skin.cut[region] = true
            region:AddMaskTexture(skin.mask)
        end
    end
    for _, key in ipairs({ "HealBar", "AbsorbBar", "DamageTrail" }) do
        if f[key] then Cut(f[key]:GetStatusBarTexture()) end
    end
    local look = f.Health.fuiLook
    if look then Cut(look.line) Cut(look.glow) end
    Cut(f.Highlight)
    if f.FlareUI_ThreatFlash then Cut(f.FlareUI_ThreatFlash.Tex) end
end

ns.CutToShape = CutToShape

-- The art's pointed end faces away from the portrait. A status bar can't flip its texture, so with the
-- portrait on the right its own fill is clear, and a flipped copy is cut off where that fill ends.
local CLEAR = "Interface\\AddOns\\FlareUI_Extras\\Clear.tga"
local function Flipped(skin, health, shape, flip)
    local clip = skin.FlipClip
    if not flip then
        if clip then clip:Hide() end
        return
    end
    if not clip then
        clip = CreateFrame("Frame", nil, health)
        clip:SetClipsChildren(true)
        clip.Fill = clip:CreateTexture(nil, "ARTWORK")
        clip.Fill:SetTexCoord(1, 0, 0, 1)
        skin.FlipClip = clip
        hooksecurefunc(health, "SetStatusBarColor", function(_, r, g, b, a) clip.Fill:SetVertexColor(r, g, b, a or 1) end)
    end
    clip:SetFrameLevel(health:GetFrameLevel() + 1)
    clip:ClearAllPoints()
    clip:SetAllPoints(health:GetStatusBarTexture())
    clip.Fill:SetTexture(ns.Art(shape.bar))
    clip.Fill:ClearAllPoints()
    clip.Fill:SetAllPoints(health)
    clip.Fill:SetVertexColor(health:GetStatusBarColor())
    clip:Show()
end

local function ShapeHealth(skin, f, shape, k, flip)
    local health = f.Health
    Centre(health, shape.w * k, shape.h * k, f)
    health:SetStatusBarTexture(flip and CLEAR or ns.Art(shape.bar))
    health.bg:SetTexture(ns.Art(shape.bar))
    CutToShape(skin, f, ns.Art(shape.bar))
    Flipped(skin, health, shape, flip)
    local l, r = flip and 1 or 0, flip and 0 or 1
    health.bg:SetTexCoord(l, r, 0, 1)
    skin.mask:SetTexCoord(l, r, 0, 1)

    local case = Tex(skin, "Case", health, nil, shape.caseLayer, -1)
    case:SetTexture(ns.Art(shape.case))
    case:SetDrawLayer(shape.caseLayer, -1)
    case:SetTexCoord(l, r, 0, 1)
    Centre(case, shape.caseW * k, shape.caseH * k, health, (flip and -1 or 1) * shape.caseX * k, shape.caseY * k)

    -- party and boss tiles: lit while it is your target (FlareUI fades TargetHighlight in and out)
    local hl = f.TargetHighlight
    if hl then
        local lit = Tex(skin, "Lit", hl, nil, "ARTWORK", 0)
        lit:SetTexture(ns.Art(shape.case))
        lit:SetBlendMode("ADD")
        lit:SetVertexColor(1, 0.85, 0.5)
        lit:SetTexCoord(l, r, 0, 1)
        lit:ClearAllPoints()
        lit:SetAllPoints(case)
    end
end

--------------------------------------------------
-- THE POWER BAR AS A CRYSTAL OR AN ORB
--------------------------------------------------
-- Its texts, stacked in the middle and above the metal
local function PowerTexts(skin, f, y)
    if not skin.PowerTop then
        skin.PowerTop = CreateFrame("Frame", nil, f)
        skin.PowerTop:SetAllPoints(f.Power)
    end
    skin.PowerTop:SetFrameLevel(f:GetFrameLevel() + 12)
    for i, key in ipairs({ "PowerText", "PowerTextMid", "PowerTextLeft" }) do
        local fs = f[key]
        if fs then
            fs:SetParent(skin.PowerTop)
            fs:ClearAllPoints()
            fs:SetPoint("CENTER", f.Power, "CENTER", 0, y + (i - 1) * 11)
            fs:SetJustifyH("CENTER")
        end
    end
end

-- The sparks FlareUI runs along the power bar (global cooldown, five second rule) run along the health
-- bar instead: there is no "along" on an orb.
local function MoveSpark(f, holder)
    if not holder or holder.FlareAzerite then return end
    holder.FlareAzerite = true
    hooksecurefunc(holder.Spark, "SetPoint", function(self, point, rel, relPoint, x)
        if rel ~= f.Power then return end
        self:SetPoint(point, f.Health, relPoint, (x or 0) * f.Health:GetWidth() / f.Power:GetWidth(), 0)
    end)
    holder:HookScript("OnShow", function()
        local h = f.Health:GetHeight()
        holder.Spark:SetSize(math.max(h, 8), h * 2)
    end)
end

local function Vertical(f, size, x, y, k)
    local power = f.Power
    Centre(power, size * k, size * k, f.Health, x * k, y * k)
    power:SetOrientation("VERTICAL")
    power:SetReverseFill(false)
    power.bg:SetAlpha(0)
    MoveSpark(f, f.FsrSpark)
    MoveSpark(f, f.GcdSpark)
end

ns.Vertical = Vertical

local function SmallCrystal(skin, f, sx, k)
    Vertical(f, 80, sx * 300, -12, k)
    f.Power:SetFrameLevel(f:GetFrameLevel() + 11)
    f.Power:SetStatusBarTexture(ns.Art("power_crystal_small_front"))
    local back = Tex(skin, "CrystalBack", f.Power, nil, "BACKGROUND", -7)
    back:SetTexture(ns.Art("power_crystal_small_back"))
    Centre(back, 80 * k, 80 * k, f.Power)
    PowerTexts(skin, f, -5 * k)
end

-- The orb's liquid: two layers turning against each other over FlareUI's bar, cut off at its level.
-- (The idea and timings are LibOrb's, by Lars Norberg, MIT.)
local function BuildSwirl(skin, power)
    local clip = CreateFrame("Frame", nil, power)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(power:GetFrameLevel())
    local fill = power:GetStatusBarTexture()
    clip:SetPoint("BOTTOMLEFT", power, "BOTTOMLEFT")
    clip:SetPoint("BOTTOMRIGHT", power, "BOTTOMRIGHT")
    clip:SetPoint("TOP", fill, "TOP")
    clip.layers = {}
    for i, way in ipairs({ { -360, 0.25, 0.75 }, { 360, 0.75, 0.25 } }) do
        local t = clip:CreateTexture(nil, "ARTWORK", nil, i)
        t:SetTexture(ns.Art("orb2"))
        t:SetAllPoints(power)
        local turn = t:CreateAnimationGroup()
        local r = turn:CreateAnimation("Rotation")
        r:SetDegrees(way[1])
        r:SetDuration(24)
        turn:SetLooping("REPEAT")
        turn:Play()
        local glow = t:CreateAnimationGroup()
        for order, step in ipairs({ { way[2], way[3], 6 }, { way[3], way[2], 3 } }) do
            local a = glow:CreateAnimation("Alpha")
            a:SetFromAlpha(step[1])
            a:SetToAlpha(step[2])
            a:SetDuration(step[3])
            a:SetOrder(order)
        end
        glow:SetLooping("REPEAT")
        glow:Play()
        clip.layers[i] = t
    end
    skin.Swirl = clip
end

-- The player's: an orb for mana, the ice crystal for rage (empty most of the time out of a fight),
-- the crystal for the rest. Its case is FlareUI's portrait ring with other art, so FlareUI's combat
-- and resting glow pulses on it. Also run when the power type changes, in a fight too.
function ns.ShapeResource(skin, f)
    local k, ring = skin.k, f.RingFrame
    local powerType = ns.Plain((UnitPowerType("player")))
    local kind = "crystal"
    if powerType == Enum.PowerType.Mana and not ns.db.alwaysCrystal then kind = "orb"
    elseif powerType == Enum.PowerType.Rage then kind = "ice" end
    skin.resource = kind

    local power, s = f.Power, skin.ringScale
    local back = Tex(skin, "ResourceBack", power, nil, "BACKGROUND", -7)
    local shade = Tex(skin, "ResourceShade", power, "shade-circle", "OVERLAY", 1)
    shade:SetVertexColor(0, 0, 0)
    shade:SetShown(kind == "orb")
    ring.Art:ClearAllPoints()
    if kind == "orb" then
        Vertical(f, 103, -260.5, 33.5, k)
        power:SetStatusBarTexture(ns.Art("orb2"))
        back:SetTexture(ns.Art("orb-backdrop2"))
        Centre(back, 180 * k, 180 * k, power)
        Centre(shade, 127 * k, 127 * k, power)
        ring.Art:SetTexture(ns.Art("orb_case_hi"))
        ring.Art:SetSize(188 * k / s, 188 * k / s)
        ring.Art:SetPoint("CENTER", power, "CENTER")
        PowerTexts(skin, f, 0)
        if not skin.Swirl then BuildSwirl(skin, power) end
    else
        Vertical(f, 144, -261, 57, k)
        local ice = kind == "ice"
        power:SetStatusBarTexture(ns.Art(ice and "power-crystal-ice-front-cropped" or "power_crystal_front_cropped"))
        back:SetTexture(ns.Art(ice and "power-crystal-ice-back" or "power_crystal_back"))
        Centre(back, 196 * k, 196 * k, power)
        ring.Art:SetTexture(ns.Art("pw_crystal_case"))
        ring.Art:SetSize(198 * k / s, 98 * k / s)
        ring.Art:SetPoint("CENTER", power, "CENTER", 7 * k / s, -67 * k / s)
        PowerTexts(skin, f, -16 * k)
    end
    if skin.Swirl then skin.Swirl:SetShown(kind == "orb") end
    power:SetFrameLevel(f:GetFrameLevel())   -- under the health bar's case
    ring.Tint:SetTexture(ring.Art:GetTexture())
    ns.ColorResource(skin, f)
end

-- after FlareUI colours the power bar (r, g, b: its colour, kept for the crystal): the orb and the ice
-- have colours of their own
function ns.ColorResource(skin, f, r, g, b)
    if skin.coloring then return end
    skin.coloring = true
    if r then skin.powerColor = { r, g, b } end
    if skin.resource == "orb" then
        r, g, b = ns.MANA_ORB[1], ns.MANA_ORB[2], ns.MANA_ORB[3]
        f.Power:SetStatusBarColor(r, g, b)
        for i, layer in ipairs(skin.Swirl.layers) do
            local dim = i == 1 and 1 or 0.8
            layer:SetVertexColor(r * dim, g * dim, b * dim)
        end
    elseif skin.resource == "ice" then
        f.Power:SetStatusBarColor(1, 1, 1, 0.75)
    elseif skin.powerColor then
        f.Power:SetStatusBarColor(skin.powerColor[1], skin.powerColor[2], skin.powerColor[3])
    end
    skin.coloring = nil
end

--------------------------------------------------
-- THE PORTRAIT RING
--------------------------------------------------
-- The whole ring moves and scales, so FlareUI's icons, level disc and combo points on it come along
local RING = 130   -- the painted width of AzeriteUI's ring, in its own units

local function ShapeRing(skin, f, sx, k, resource)
    local ring = f.RingFrame
    local s = RING * k / ring:GetWidth()
    skin.ringScale = s
    local x, y = sx * 250 * k, 12.5 * k
    if resource then x, y = -260.5 * k, 33.5 * k end
    ring:SetScale(s)
    ring.Centre:ClearAllPoints()
    ring.Centre:SetPoint("CENTER", ring, "CENTER")
    ring:ClearAllPoints()
    ring:SetPoint("CENTER", f.Health, "CENTER", x / s, y / s)

    -- the bars end beside the ring here: FlareUI's round cut in them goes
    for region in pairs(ring.BarHoleCut or {}) do region:RemoveMaskTexture(ring.BarHole) end
    ring.BarHoleCut = nil
    if ring.DiscHole then
        local d = ring.Disc:GetWidth() * s * 0.77
        ring.DiscHole:SetSize(d, d)
    end

    ring.Art:SetDesaturated(false)
    ring.Art:SetVertexColor(GREY[1], GREY[2], GREY[3])
    if not resource then
        ring.Art:SetTexture(ns.Art("portrait_frame_hi"))
        if sx > 0 then ring.Art:SetTexCoord(0, 1, 0, 1) else ring.Art:SetTexCoord(1, 0, 0, 1) end
        Centre(ring.Art, 187 * k / s, 187 * k / s, ring.Centre, 0, 0)
        ring.Tint:SetTexture(ring.Art:GetTexture())
        ring.Tint:SetTexCoord(ring.Art:GetTexCoord())

        local portrait = f.Portrait
        Centre(portrait, 95 * k, 95 * k, ring.Centre)
        Centre(ring.PortraitBack, 98 * k, 98 * k, ring.Centre)
        local shade = Tex(skin, "PortraitShade", portrait, "shade-circle", "OVERLAY", 1)
        Centre(shade, 107 * k, 107 * k, portrait)
        local back = Tex(skin, "PortraitBack", portrait, "party_portrait_back", "BACKGROUND", -8)
        back:SetVertexColor(0.5, 0.5, 0.5)
        Centre(back, 173 * k, 173 * k, portrait)
    else
        ring.Art:SetTexCoord(0, 1, 0, 1)
        ring.Tint:SetTexCoord(0, 1, 0, 1)
    end
    -- FlareUI's glow is this same art, cut to a circle: wide enough for the crystal's case too
    local wide = (resource and 200 or 136) * k / s
    ring.TintMask:SetSize(wide, wide)
    for holder in pairs(ring.DispelTints or {}) do
        -- (a copy inside an aura button can be locked while a secret aura is in it)
        pcall(function()
            holder.Tex:SetTexture(ring.Art:GetTexture())
            holder.Tex:SetTexCoord(ring.Art:GetTexCoord())
            holder.Mask:SetSize(wide, wide)
        end)
    end

    -- badges and the combat swords, at the foot of the round part
    local bx, by = resource and -257 * k or sx * 249.5 * k, (resource and -21 or -47) * k
    if f.PvPIcon then Centre(f.PvPIcon, 84 * k / s, 84 * k / s, f.Health, bx / s, by / s) end
    if resource then
        ring.Attack:SetTexture(ns.Art("icon-combat"))
        ring.Attack:SetTexCoord(0, 1, 0, 1)
        Centre(ring.Attack, 80 * k / s, 80 * k / s, f.Health, bx / s, by / s)
    else
        local rank = Tex(skin, "Rank", ring.PvP, nil, "OVERLAY", 0)
        Centre(rank, 84 * k / s, 84 * k / s, f.Health, bx / s, by / s)
    end

    -- the ring's click areas are protected: between fights only (FlareUI doesn't move them in one either)
    if not InCombatLockdown() then
        for _, hit in ipairs({ ring.Hit, ring.DiscHit }) do
            hit:ClearAllPoints()
            hit:SetPoint("CENTER", f, "CENTER", x, y)
        end
    end
end

--------------------------------------------------
-- THE WHOLE FRAME, after each of FlareUI's own layouts
--------------------------------------------------
local function Shape(skin, f)
    local ring = f.RingFrame
    local round = ring and ring:IsShown()
    local shape = round and BIG or SMALL
    local length = ns.BarLength(f)
    if length <= 0 then return end
    local k = length / shape.w
    skin.k = k
    if round then
        local sx = ns.RingSide(skin, ring) == "LEFT" and -1 or 1
        ShapeHealth(skin, f, shape, k, sx > 0)
        -- the player's resource stands where the portrait would; with the power bar off, the portrait does
        local resource = f.fuiUnit == "player" and not f.ctx and f == skin.playerFrame and f.Power:IsShown()
        skin.isResource = resource
        ShapeRing(skin, f, sx, k, resource)
        ns.Hide(f.Portrait, resource)
        ns.Hide(ring.Corner, true)
        ns.Hide(ring.Boss, true)
        if resource then
            ns.ShapeResource(skin, f)
        else
            SmallCrystal(skin, f, sx, k)
        end
    else
        ShapeHealth(skin, f, shape, k, false)
        -- a thin line along the foot of the bar
        Centre(f.Power, 98 * k, math.max(2, 2 * k), f.Health, 0, -9 * k)
        f.Power:SetFrameLevel(f:GetFrameLevel() + 3)
    end
end

ns.styles.azerite = {
    label = "Azerite",
    about = "Azerite: AzeriteUI's bars, orb and crystal",
    borrowed = true,   -- (its art is another addon's: ns.FindArt)
    rest = ns.UI_GREY,
    reach = { player = { 365, 215, 132, 62 }, other = { 215, 345, 100, 92 } },
    Shape = Shape,
}
