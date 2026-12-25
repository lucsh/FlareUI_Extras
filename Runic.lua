-- Runic: gold ring and health frame, a stone power bar and a gem.
-- Gemstone (gemOnly): no power bar. The player's portrait gives way to a big gem that fills with the power; the
-- others keep theirs, with a small gem that fills.
-- The target has no gem in either.
-- The art is this addon's own (Runic/, cut by tools/art.py). FlareUI's bars, texts, portrait and ring are given that art and its places.
-- All numbers are pixels of the design's mockup, from the middle of the health bar, with the portrait on
-- the left; k scales them so that the bar is as long as FlareUI made it.
local _, ns = ...
local Tex, Centre, CutToShape = ns.Tex, ns.Centre, ns.CutToShape
local WHITE = { 1, 1, 1 }

local HEALTH = { w = 719, h = 101 }
-- lift: how far the health bar sits above the frame's middle; body: the bars with their frames, top to bottom;
-- ringY: the ring's middle, which the badge and the gem follow
local RUNIC = { lift = 54.5, body = 244, ringY = -32.5 }
local GEMSTONE = { lift = 0, body = 135, ringY = 0 }
local RING = { x = -493.5, size = 310, hole = 246 }
local BADGE = { x = -593.5, down = 110, size = 107 }
local LEVEL = 38             -- the level's font size: two digits inside the badge's rim (74 wide)
local GEM = { x = -340.5, down = 86, w = 88, h = 104, frameW = 150, frameH = 169 }
local BIG = { w = 187, h = 216, frameW = 320, frameH = 361 }
local POWER = { x = 44.5, y = -116, w = 658, h = 63 }
local BARE = { x = 26.5, w = 694 }   -- without a gem over its end, the bar fills the stone frame up to the ring

local function Art(name) return "Interface\\AddOns\\FlareUI_Extras\\Runic\\" .. name .. ".tga" end

--------------------------------------------------
-- THE GEM: the power as a number in its colour; combo points for a rogue, and a druid with energy
--------------------------------------------------
local COMBO = { 1, 0.35, 0.2 }

local function ShowsCombo(f)
    if f.fuiUnit ~= "player" or f.fuiSample then return false end
    local _, class = UnitClass("player")
    if class == "ROGUE" then return true end
    return class == "DRUID" and ns.Plain((UnitPowerType("player"))) == Enum.PowerType.Energy
end

-- Most enemies have no power at all: 0 would say nothing. true: none; false: some; nil: the game hides it
local function NoPower(f)
    if f.fuiUnit == "player" then return false end
    local max = UnitPowerMax(f.fuiUnit)
    if issecretvalue and issecretvalue(max) then return nil end
    return (max or 0) <= 0
end

-- hidden: the game itself fades the number out at 0 (its answer can be secret too: only handed on)
local fadeAtZero
local function FadeAtZero(unit, ...)
    local regions = { ... }
    local ok = pcall(function()
        if not fadeAtZero then
            local curve = C_CurveUtil.CreateCurve()
            curve:SetType(Enum.LuaCurveType.Step)
            curve:AddPoint(0, 0)
            curve:AddPoint(0.0001, 1)
            fadeAtZero = curve
        end
        for _, region in ipairs(regions) do region:SetAlpha(UnitPowerPercent(unit, nil, false, fadeAtZero)) end
    end)
    if not ok then for _, region in ipairs(regions) do region:SetAlpha(1) end end
end

local function HasGem(f) return f.fuiUnit ~= "target" end

-- the numbers can be secret: only handed on to the text
local function FillGem(skin)
    local gem, f = skin.Gem, skin.f
    if not gem then return end
    if not HasGem(f) then
        gem:Hide()
        if ns.styles[skin.style].gemOnly then f.Power:SetAlpha(0) end   -- (there the bar is the gem)
        if skin.Runes then skin.Runes:SetVertexColor(f.Power:GetStatusBarColor()) end
        return
    end
    local combo, gemOnly = ShowsCombo(f), ns.styles[skin.style].gemOnly
    -- the gem is the only place for the power: combo points go on a line under it
    gem.Sub:SetShown(gemOnly and combo)
    if gemOnly and combo then
        gem.Sub:SetFormattedText("%d", GetComboPoints("player", "target"))
        combo = false
    end
    local r, g, b = f.Power:GetStatusBarColor()
    if combo then r, g, b = COMBO[1], COMBO[2], COMBO[3] end
    local sample = f.fuiSample or (FlareUI.EditPreviewing() and not UnitExists(f.fuiUnit))
    local none = false
    if not sample then none = NoPower(f) end
    if none then r, g, b = f.Health:GetStatusBarColor() end
    gem.Stone:SetVertexColor(r, g, b)
    gem.Text:SetAlpha(1)
    if gemOnly then   -- (no power: no gem)
        gem:SetAlpha(none and 0 or 1)
        f.Power:SetAlpha(none and 0 or 1)
    end
    if skin.Runes then skin.Runes:SetVertexColor(f.Power:GetStatusBarColor()) end
    if sample then
        -- a preview: FlareUI's sample, a share of 3000. Never the real power: one secret number in the settings
        -- window makes its scroll range secret, which FlareUI compares.
        -- (none yet while the bar still holds a real one: the sample's follows at once)
        local share = skin.power
        gem.Text:SetText(share and FlareUI.ShortNumber(math.floor(share * 3000 + 0.5)) or "")
    elseif combo then
        gem.Text:SetFormattedText("%d", GetComboPoints("player", "target"))
    elseif none then
        gem.Text:SetText("")
    else
        gem.Text:SetText(FlareUI.ShortNumber(UnitPower(f.fuiUnit)))
        if none == nil then 
            if gemOnly then FadeAtZero(f.fuiUnit, gem, f.Power) else FadeAtZero(f.fuiUnit, gem.Text) end
        end
    end
end

local function BuildGem(skin, f)
    local gem = CreateFrame("Frame", nil, f)
    gem.Stone = gem:CreateTexture(nil, "ARTWORK", nil, 0)
    gem.Stone:SetTexture(Art("Gem"))
    gem.Frame = gem:CreateTexture(nil, "ARTWORK", nil, 1)
    gem.Frame:SetTexture(Art("GemFrame"))
    gem.Text = gem:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    gem.Sub = gem:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    gem.Sub:SetTextColor(COMBO[1], COMBO[2], COMBO[3])
    gem.Sub:Hide()
    skin.Gem = gem
end

local function GemFont(f, text, size, k)
    local font = f.PowerText:GetFont()
    if font then text:SetFont(font, math.max(8, math.floor(size * k + 0.5)), "OUTLINE") end
end

--------------------------------------------------
-- THE FRAME WITH A PORTRAIT
--------------------------------------------------
local function ShapeHealth(skin, f, k, sx, look)
    local health = f.Health
    local side = sx > 0 and "" or "Flipped"
    local l, r = sx > 0 and 0 or 1, sx > 0 and 1 or 0
    Centre(health, HEALTH.w * k, HEALTH.h * k, f, 0, look.lift * k)
    health:SetStatusBarTexture(Art("HealthFill" .. side))
    health.bg:SetTexture(Art("HealthFill" .. side))
    CutToShape(skin, f, Art("HealthFill" .. side))

    -- the frame: over the bars, under the texts, where FlareUI's own border was
    local front = skin.Front
    if not front then
        front = CreateFrame("Frame", nil, f)
        front:SetAllPoints(f)
        skin.Front = front
    end
    front:SetFrameLevel(f:GetFrameLevel() + 4)
    local case = Tex(skin, "Case", front, "ARTWORK", 0)
    case:SetTexture(Art("HealthFrame"))
    case:SetTexCoord(l, r, 0, 1)
    Centre(case, 760 * k, 135 * k, health, sx * -4.5 * k, 0)
    local ornament = Tex(skin, "Ornament", front, "ARTWORK", -1)
    ornament:SetTexture(Art("Ornament"))
    ornament:SetTexCoord(l, r, 0, 1)
    Centre(ornament, 60 * k, 108 * k, health, sx * 397.5 * k, 0)
end

local function ShapePower(skin, f, k, sx, look)
    local health, power, front = f.Health, f.Power, skin.Front
    local side = sx > 0 and "" or "Flipped"
    local l, r = sx > 0 and 0 or 1, sx > 0 and 1 or 0
    local bar = HasGem(f) and POWER or BARE
    Centre(power, bar.w * k, POWER.h * k, health, sx * bar.x * k, POWER.y * k)
    power:SetStatusBarTexture(Art("PowerFill" .. side))
    power.bg:SetTexture(Art("PowerFill" .. side))

    local stone = Tex(skin, "Stone", front, "ARTWORK", 1)
    stone:SetTexture(Art("PowerFrame"))
    stone:SetTexCoord(l, r, 0, 1)
    Centre(stone, 735 * k, 121 * k, health, sx * 28 * k, POWER.y * k)

    -- faint runes on the filled part
    if not skin.RuneClip then
        skin.RuneClip = CreateFrame("Frame", nil, power)
        skin.RuneClip:SetClipsChildren(true)
        skin.Runes = skin.RuneClip:CreateTexture(nil, "ARTWORK")
        skin.Runes:SetTexture(Art("Runes"))
        skin.Runes:SetBlendMode("ADD")
        skin.Runes:SetAlpha(0.45)
    end
    skin.RuneClip:SetFrameLevel(power:GetFrameLevel() + 1)
    skin.RuneClip:ClearAllPoints()
    skin.RuneClip:SetAllPoints(power:GetStatusBarTexture())
    Centre(skin.Runes, 200 * k, 50 * k, power, sx * 40 * k, 0)

    if not skin.Gem then BuildGem(skin, f) end
    local gem = skin.Gem
    gem:SetFrameLevel(f:GetFrameLevel() + 12)   -- (over the ring)
    Centre(gem, GEM.frameW * k, GEM.frameH * k, health, sx * GEM.x * k, (look.ringY - GEM.down) * k)
    Centre(gem.Frame, GEM.frameW * k, GEM.frameH * k, gem)
    Centre(gem.Stone, GEM.w * k, GEM.h * k, gem)
    gem.Text:ClearAllPoints()
    gem.Text:SetPoint("CENTER", gem, "CENTER", 0, 0)
    GemFont(f, gem.Text, 34, k)

    -- no power bar (Power Height 0): no stone and no gem either
    local shown = power:IsShown()
    stone:SetShown(shown)
    gem:SetShown(shown)
    FillGem(skin)
end

-- Gemstone: FlareUI's power bar is the gem itself, filling upwards. big: in the portrait's place
local function ShapeGem(skin, f, k, sx, look, big)
    local power, size = f.Power, big and BIG or GEM
    local x = sx * (big and RING.x or GEM.x)
    local y = look.ringY - (big and 0 or GEM.down)
    local art = big and "GemBig" or "Gem"
    ns.Vertical(f, size.w, x, y, k)
    power:SetSize(size.w * k, size.h * k)
    power:SetFrameLevel(f:GetFrameLevel() + (big and 9 or 12))   -- (big: under its frame, which is the ring's art)
    power:SetStatusBarTexture(Art(art))
    local back = Tex(skin, "GemBack", power, "BACKGROUND", -7)
    back:SetTexture(Art(art))
    back:SetVertexColor(0.16, 0.16, 0.18)
    back:SetAllPoints(power)
    -- FlareUI's power texts are for a bar's length: the number in the gem stands for them
    for _, key in ipairs({ "PowerText", "PowerTextLeft", "PowerTextMid" }) do ns.Hide(f[key], true) end

    if not skin.Gem then BuildGem(skin, f) end
    local gem = skin.Gem
    gem:SetFrameLevel(f:GetFrameLevel() + 13)
    Centre(gem, size.frameW * k, size.frameH * k, power)
    gem.Stone:Hide()
    gem.Frame:SetShown(not big)
    Centre(gem.Frame, size.frameW * k, size.frameH * k, gem)
    GemFont(f, gem.Text, big and 60 or 34, k)
    GemFont(f, gem.Sub, 40, k)
    gem.Text:ClearAllPoints()
    gem.Text:SetPoint("CENTER", gem, "CENTER", 0, ShowsCombo(f) and 14 * k or 0)
    gem.Sub:ClearAllPoints()
    gem.Sub:SetPoint("CENTER", gem, "CENTER", 0, -42 * k)
    gem:SetShown(power:IsShown())
    FillGem(skin)
end

-- asGem: the ring's art is the big gem's frame, so that FlareUI's combat and resting glow pulses on it
local function ShapeRing(skin, f, k, sx, look, asGem)
    local art = Art(asGem and "GemFrameBig" or "Ring")
    local artW, artH = asGem and BIG.frameW or RING.size, asGem and BIG.frameH or RING.size
    local ring, health = f.RingFrame, f.Health
    local s = RING.size * k / ring:GetWidth()   -- the whole ring scales: FlareUI's icons and dragon keep their fit
    ring:SetScale(s)
    ring:ClearAllPoints()
    ring:SetPoint("CENTER", health, "CENTER", sx * RING.x * k / s, look.ringY * k / s)
    ring.Centre:ClearAllPoints()
    ring.Centre:SetPoint("CENTER", ring, "CENTER")
    for region in pairs(ring.BarHoleCut or {}) do region:RemoveMaskTexture(ring.BarHole) end
    ring.BarHoleCut = nil

    ring.Art:SetTexture(art)
    ring.Art:SetTexCoord(0, 1, 0, 1)
    ring.Art:SetVertexColor(1, 1, 1)
    Centre(ring.Art, artW * k / s, artH * k / s, ring.Centre)
    ring.Tint:SetTexture(art)
    ring.Tint:SetTexCoord(0, 1, 0, 1)
    ring.TintMask:SetSize(artH * k / s, artH * k / s)
    for holder in pairs(ring.DispelTints or {}) do
        -- (a copy inside an aura button can be locked while a secret aura is in it)
        pcall(function()
            holder.Tex:SetTexture(art)
            holder.Tex:SetTexCoord(0, 1, 0, 1)
            holder.Mask:SetSize(artH * k / s, artH * k / s)
        end)
    end
    Centre(f.Portrait, RING.hole * k, RING.hole * k, ring.Centre)
    Centre(ring.PortraitBack, RING.hole * k, RING.hole * k, ring.Centre)

    local disc = ring.Disc
    disc.Tex:SetTexture(Art("Badge"))
    disc.Tex:SetTexCoord(0, 1, 0, 1)
    disc.Tex:SetVertexColor(1, 1, 1, 1)
    -- the number and the skull are FlareUI's size, for a larger disc
    local was = disc:GetWidth()
    local path, _, flags = f.Level:GetFont()
    if path then FlareUI.SetFontUnscaled(f.Level, path, LEVEL * k / s, flags or "") end
    if ring.Skull and was > 0 then
        local w, h = ring.Skull:GetSize()
        local fit = BADGE.size * k / s / was
        ring.Skull:SetSize(w * fit, h * fit)
    end
    Centre(disc, BADGE.size * k / s, BADGE.size * k / s, health, sx * BADGE.x * k / s, (look.ringY - BADGE.down) * k / s)
    if ring.DiscHole then ring.DiscHole:SetSize(BADGE.size * k * 0.6, BADGE.size * k * 0.6) end
    ns.Hide(ring.Corner, true)
    ns.Hide(f.Portrait, asGem)

    -- the click areas are protected: between fights only
    if ring.Hit and not InCombatLockdown() then
        for hit, spot in pairs({ [ring.Hit] = RING, [ring.DiscHit] = BADGE }) do
            hit:ClearAllPoints()
            hit:SetSize(spot.size * k, spot.size * k)
            hit:SetPoint("CENTER", f, "CENTER", sx * spot.x * k, (look.lift + look.ringY - (spot.down or 0)) * k)
        end
    end
end

--------------------------------------------------
-- THE FRAMES WITHOUT A PORTRAIT: FlareUI's bars where they are, in the gold frame at any size
--------------------------------------------------
local function ShapeSmall(skin, f)
    f.Health:SetStatusBarTexture(Art("HealthFill"))
    f.Health.bg:SetTexture(Art("HealthFill"))
    local front = skin.Front
    if not front then
        front = CreateFrame("Frame", nil, f)
        front:SetAllPoints(f)
        skin.Front = front
    end
    front:SetFrameLevel(f:GetFrameLevel() + 4)
    local case = Tex(skin, "Case", front, "ARTWORK", 0)
    case:SetTexture(Art("SmallFrame"))
    case:SetTextureSliceMargins(9, 9, 9, 9)
    case:SetAllPoints(f)
    local hl = f.TargetHighlight
    if hl then
        local lit = Tex(skin, "Lit", hl, "ARTWORK", 0)
        lit:SetTexture(Art("SmallFrame"))
        lit:SetTextureSliceMargins(9, 9, 9, 9)
        lit:SetBlendMode("ADD")
        lit:SetAllPoints(f)
    end
end

local function ShapeAs(look, gemOnly)
    return function(skin, f)
        local ring = f.RingFrame
        if not (ring and ring:IsShown()) then return ShapeSmall(skin, f) end
        local k = ns.BarLength(f) / HEALTH.w
        if k <= 0 then return end
        skin.k = k
        local sx = ns.RingSide(skin, ring) == "LEFT" and 1 or -1
        -- as tall as the bars, so that clicks, auras and the cast bar fit round them. Tiles keep the height
        -- FlareUI stacks them by.
        if not f.TargetHighlight and not InCombatLockdown() then f:SetHeight(look.body * k) end
        ShapeHealth(skin, f, k, sx, look)
        -- (with the power bar off, the player's portrait stays)
        local asGem = gemOnly and f == skin.playerFrame and f.Power:IsShown()
        if gemOnly then ShapeGem(skin, f, k, sx, look, asGem) else ShapePower(skin, f, k, sx, look) end
        ShapeRing(skin, f, k, sx, look, asGem)
    end
end

local function Hook(skin, f)
    local function Fill() FillGem(skin) end
    -- the value last given to the bar, when it is no secret: read back, the bar can call any value secret
    skin.power = ns.Plain(f.Power:GetValue())
    hooksecurefunc(f.Power, "SetValue", function(_, value)
        skin.power = ns.Plain(value)
        FillGem(skin)
    end)
    hooksecurefunc(f.Power, "SetStatusBarColor", Fill)
    hooksecurefunc(f.Health, "SetStatusBarColor", Fill)   -- (an enemy without power)
    skin.Refresh = FillGem
end

-- reach: from the middle of the frame: left, right, up, down
ns.styles.runic = {
    label = "Runic",
    about = "Runic: a gold ring and health bar, a stone power bar and a gem",
    rest = WHITE,
    reach = { player = { 655, 435, 180, 155 }, other = { 435, 655, 180, 155 } },
    Shape = ShapeAs(RUNIC, false), Hook = Hook,
}
ns.styles.gemstone = {
    label = "Gemstone",
    about = "Gemstone: Runic without a power bar; your portrait is a gem that fills with your power",
    gemOnly = true,
    rest = WHITE,
    reach = { player = { 655, 435, 185, 185 }, other = { 435, 655, 160, 175 } },
    Shape = ShapeAs(GEMSTONE, true), Hook = Hook,
}
