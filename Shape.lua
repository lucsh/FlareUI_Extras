-- What the styles share: FlareUI's own regions, given other art, sizes and places. FlareUI still fills, colours,
-- shows and hides them. Nothing here reads a health or power value.
local _, ns = ...
local EDGE = 4   -- FlareUI's INSET

ns.styles = {}   -- by their saved names (Runic.lua)

-- FlareUI's profile: this addon keeps its choices by its name
function ns.Profile()
    return FlareUI.db and FlareUI.db.GetCurrentProfile and FlareUI.db:GetCurrentProfile() or "Default"
end

-- Values can be secret in a fight: nil when this one is
function ns.Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function Tex(skin, key, parent, layer, sub)
    local t = skin[key]
    if not t then
        t = parent:CreateTexture(nil, layer, nil, sub)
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

--------------------------------------------------
-- THE POWER BAR AS A GEM
--------------------------------------------------
-- The sparks FlareUI runs along the power bar (global cooldown, five second rule) run along the health
-- bar instead: there is no "along" on a gem.
local function MoveSpark(f, holder)
    if not holder or holder.FlareExtras then return end
    holder.FlareExtras = true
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
