-- Finds FlareUI's unit frames and reshapes them (Shape.lua) after each layout FlareUI does.
local _, ns = ...

local skins = {}   -- FlareUI frame -> skin (live frames)

--------------------------------------------------
-- WHAT AZERITEUI HAS NO PLACE FOR
-- The rectangular border and backdrop, dividers, and FlareUI's dragon. Moved onto a hidden frame: their
-- anchors stay, and FlareUI goes on setting them as before.
--------------------------------------------------
local attic = CreateFrame("Frame")
attic:Hide()
local hidden, homes = {}, {}

function ns.Hide(region, hide)
    if not region then return end
    if homes[region] == nil then
        if not hide then return end
        homes[region] = region:GetParent()
        hooksecurefunc(region, "SetParent", function(self, parent)
            if parent == attic then return end
            homes[self] = parent
            if hidden[self] then self:SetParent(attic) end
        end)
    end
    if (hidden[region] or false) == (hide and true or false) then return end
    hidden[region] = hide and true or nil
    region:SetParent(hide and attic or homes[region])
end

local GONE = { "Border", "Separator", "PortraitDivider", "ShiftMana", "ShiftManaSeparator" }

--------------------------------------------------
-- BADGES
--------------------------------------------------
local PVP = { Alliance = "icon_badges_alliance", Horde = "icon_badges_horde" }
local RANK = { worldboss = "icon_badges_boss", elite = "icon_classification_elite",
    rare = "icon_classification_rare", rareelite = "icon_classification_rare" }

-- FlareUI picks the crest and shows it; its art is swapped as it is set
local function PvPArt(icon, atlas)
    local side = type(atlas) == "string" and (atlas:find("Alliance") and "Alliance" or atlas:find("Horde") and "Horde")
    if not side then return end
    icon:SetTexture(ns.Art(PVP[side]))
    icon:SetTexCoord(0, 1, 0, 1)
end

-- where FlareUI would show its dragon
local function DrawRank(skin, shown)
    local rank = skin.Rank
    if not rank then return end
    local unit = skin.f.fuiUnit
    local art = shown and (RANK[ns.Plain(UnitClassification(unit)) or ""] or "icon_classification_elite")
    if art then rank:SetTexture(ns.Art(art)) end
    rank:SetShown(art and true or false)
end

--------------------------------------------------
-- FITTING
--------------------------------------------------
function ns.Fit(skin)
    local f = skin.f
    if skin.fitting then return end
    skin.fitting = true
    local ok, err = pcall(function()
        for _, key in ipairs(GONE) do ns.Hide(f[key], true) end
        local style = ns.styles[skin.style]
        if (style.borrowed or style.gemOnly) and f.Power.fuiManaCost then ns.Hide(f.Power.fuiManaCost:GetParent(), true) end   -- (a flat strip: wrong on an orb)
        if f.TargetHighlight then
            ns.Hide(f.TargetHighlight.Border, true)
            ns.Hide(f.TargetHighlight.Border2, true)
        end
        if not InCombatLockdown() then f:SetBackdrop(nil) end
        style.Shape(skin, f)
        ns.CaseColor(skin)
        if f.RingFrame then DrawRank(skin, f.RingFrame.Boss:IsShown()) end
    end)
    skin.fitting = nil
    if not ok then geterrorhandler()(err) end
end

local Fit = ns.Fit
local function QueueFit(skin)
    if skin.fitting or skin.queued then return end
    skin.queued = true
    C_Timer.After(0, function()
        skin.queued = nil
        Fit(skin)
    end)
end

-- FlareUI's threat and combat colour, which it puts on the border, goes on the case
function ns.CaseColor(skin, r, g, b)
    local rest, grey = FlareUI.BORDER_COLOR, ns.styles[skin.style].rest   -- (its bronze: no threat, no fight)
    if not r then r, g, b = skin.f.Border:GetBackdropBorderColor() end
    if not r or (math.abs(r - rest.r) + math.abs(g - rest.g) + math.abs(b - rest.b)) < 0.02 then
        r, g, b = grey[1], grey[2], grey[3]
    end
    if skin.Case then skin.Case:SetVertexColor(r, g, b) end
end

-- the skin of one frame, with the hooks that keep its art on (live frames and settings samples)
function ns.NewSkin(f, name)
    local isPlayer = f.fuiUnit == "player" and not f.TargetHighlight
    local style = ns.styles[name]
    local skin = { f = f, style = name, playerFrame = isPlayer and f or nil, side = "RIGHT" }
    hooksecurefunc(f.Border, "SetBackdropBorderColor", function(_, r, g, b) ns.CaseColor(skin, r, g, b) end)
    if style.Hook then style.Hook(skin, f) end
    if style.borrowed and f.PvPIcon then hooksecurefunc(f.PvPIcon, "SetAtlas", PvPArt) end
    local ring = f.RingFrame
    if ring then
        hooksecurefunc(ring.Boss, "SetShown", function(_, shown) DrawRank(skin, shown) end)
        hooksecurefunc(ring.Boss, "Hide", function() DrawRank(skin, false) end)
    end
    if isPlayer then
        skin.powerColor = { f.Power:GetStatusBarColor() }
        hooksecurefunc(f.Power, "SetStatusBarColor", function(_, r, g, b)
            if skin.isResource then ns.ColorResource(skin, f, r, g, b) end
        end)
    end
    return skin
end

local function Attach(f)
    if skins[f] or not (f.Health and f.Power and f.Border) then return end
    if f.TargetHighlight and not f.fuiLaid then return end   -- (a tile is laid out a frame after it is built)
    local skin = ns.NewSkin(f, ns.active)
    skins[f] = skin
    -- every layout of FlareUI's re-places the health bar; the ring can be laid out by itself too
    hooksecurefunc(f.Health, "ClearAllPoints", function() QueueFit(skin) end)
    hooksecurefunc(f, "SetSize", function() QueueFit(skin) end)
    if f.RingFrame then
        hooksecurefunc(f.RingFrame, "ClearAllPoints", function() QueueFit(skin) end)
        hooksecurefunc(f.RingFrame.Disc, "SetSize", function() QueueFit(skin) end)   -- (the level by itself)
    end
    Fit(skin)
    if ns.styles[skin.style].borrowed and f.PvPIcon and f.PvPIcon.GetAtlas then PvPArt(f.PvPIcon, f.PvPIcon:GetAtlas()) end
end

--------------------------------------------------
-- FINDING THE FRAMES
--------------------------------------------------
local SINGLE = { "player", "target", "targettarget", "focus", "focustarget", "pet" }
local TILES = { "FlareUI_Party", "FlareUI_Boss" }

local function Say(text) DEFAULT_CHAT_FRAME:AddMessage("|cff8ea6ffFlareUI Extras:|r " .. text) end

function ns.AttachAll()
    if not ns.active or InCombatLockdown() then return end
    for _, unit in ipairs(SINGLE) do
        local f = FlareUI_UnitFramesAPI:GetFrame(unit)
        if f then Attach(f) end
    end
    for _, name in ipairs(TILES) do
        for i = 1, 5 do
            if _G[name .. i] then Attach(_G[name .. i]) end
        end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        FlareUI_ExtrasDB = FlareUI_ExtrasDB or {}
        ns.db = FlareUI_ExtrasDB
        ns.db.profiles = ns.db.profiles or {}
        ns.FindArt()
        if not ns.AutoFade.Start() then Say("Auto Fade is not available: this version of FlareUI fades its frames differently.") end
        if not ns.HookStyle() then
            Say("this version of FlareUI is not supported: its Frame Style setting has changed.")
            return
        end
        if not ns.ReadStyle() then
            if ns.Picked() == "azerite" and not ns.artPath then
                Say("the Azerite style needs AzeriteUI6 or TSFrames in your AddOns folder (it can stay disabled) and a restart of the game.")
            end
            return
        end
        for _, name in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE" }) do
            events:RegisterEvent(name)
        end
        events:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
        events:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")   -- (combo points)
        events:RegisterEvent("PLAYER_TARGET_CHANGED")
        -- FlareUI builds its party and boss frames over the first seconds
        C_Timer.NewTicker(0.5, ns.AttachAll, 60)
    elseif event == "UNIT_DISPLAYPOWER" or event == "UNIT_POWER_UPDATE" or event == "PLAYER_TARGET_CHANGED" then
        for f, skin in pairs(skins) do
            if skin.Refresh then
                if f.fuiUnit == "player" then skin.Refresh(skin) end
            elseif skin.isResource and event == "UNIT_DISPLAYPOWER" then
                ns.ShapeResource(skin, f)
            end
        end
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        -- what a fight held back (click areas, backdrops)
        for _, skin in pairs(skins) do QueueFit(skin) end
    end
    ns.AttachAll()
end)

SLASH_FLAREUIEXTRAS1 = "/fuix"
SLASH_FLAREUIEXTRAS2 = "/fuiaz"   -- (its name before 0.5)
SlashCmdList.FLAREUIEXTRAS = function(msg)
    if not ns.db then return end
    if (msg or ""):lower():match("^%s*crystal%s*$") then
        ns.db.alwaysCrystal = not ns.db.alwaysCrystal or nil
        Say(ns.db.alwaysCrystal and "the crystal for mana too." or "the orb for mana.")
        for _, skin in pairs(skins) do QueueFit(skin) end
        return
    end
    Say("pick Runic, Gemstone or Azerite under Frame Style in FlareUI's Unit Frames settings; fading is on its Auto Fade page. /fuix crystal: a crystal instead of Azerite's mana orb.")
end
