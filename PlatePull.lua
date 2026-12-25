-- Pull Distance: beside the plate of an enemy that hasn't noticed you, how many yards are left before it does, in the
-- place and the look of FlareUI's threat box. Once it fights there is nothing left to warn about, and its threat has
-- that place.
-- The game doesn't tell the distance to an enemy, only whether it is in the range of an item: so it is known in steps.
local _, ns = ...
local PP = {}
ns.PlatePull = PP
local flare = FlareUI
local NP = flare.Nameplates
local Plain = ns.Plain

-- { yards, item }: enemies can be measured with these, owned or not
local STEPS = { { 5, 8149 }, { 10, 17626 }, { 15, 4559 }, { 20, 10645 }, { 25, 13289 }, { 30, 835 }, { 35, 18904 }, { 40, 4945 } }
local SAFE, NEAR, PULL = { 0.35, 0.9, 0.4 }, { 1, 0.82, 0.15 }, { 1, 0.27, 0.22 }
local EVERY = 0.2
local KINDS = { enemyNpc = true, minor = true }   -- FlareUI's Enemy NPC and Minor Enemy
local DEFAULT = { when = "off", side = "right", margin = 5 }

local function Get(key)
    local own = ns.db and ns.db.pull and ns.db.pull[ns.Profile()]
    if own and own[key] ~= nil then return own[key] end
    return DEFAULT[key]
end

--------------------------------------------------
-- HOW FAR
--------------------------------------------------
-- Classic's rule: 20 yards at your own level, one more or less for each level between you, 5 to 45
function PP.Radius(mine, its)
    if its < 0 then its = mine + 10 end   -- (a skull: ten levels or more)
    return math.max(5, math.min(45, 20 + its - mine))
end

-- further than the first, no further than the second; nil: out of reach, or no answer
function PP.Distance(unit)
    local over = 0
    for _, step in ipairs(STEPS) do
        local ok, near = pcall(C_Item.IsItemInRange, step[2], unit)
        near = ok and Plain(near)   -- (nil: no answer for this one)
        if near == true or near == 1 then return over, step[1] end
        if near == false or near == 0 then over = step[1] end
    end
end

-- the text and its colour. "10+": at least ten yards left; "<5": less than five; "!": in its reach
function PP.Say(radius, over, upTo, margin)
    if upTo <= radius then return "!", PULL end
    local left = over - radius
    if left >= math.max(margin, 1) then return left .. "+", SAFE end
    return "<" .. upTo - radius, NEAR
end

local function Read(unit)
    if Plain(UnitAffectingCombat(unit)) ~= false or Plain(UnitIsDeadOrGhost(unit)) ~= false then return end
    local reaction = Plain(UnitReaction(unit, "player"))
    if not reaction or reaction > 2 then return end   -- (only hostile ones attack by themselves)
    local mine, its = Plain(UnitLevel("player")), Plain(UnitLevel(unit))
    if not (mine and its) then return end
    local over, upTo = PP.Distance(unit)
    if over then return PP.Say(PP.Radius(mine, its), over, upTo, Get("margin")) end
end

--------------------------------------------------
-- THE BOX
--------------------------------------------------
local shown = {}   -- unit -> FlareUI's plate with a box

-- as FlareUI's threat box: the plate's own background and border, as tall as the bar
local function Dress(p)
    local pull, h = p.fuxPull, p.boxH or p.box:GetHeight()
    local font, size, flags = p.level:GetFont()
    if not font then font, size, flags = p.name:GetFont() end
    if font then pull.text:SetFont(font, size, flags or "") end
    local w = Plain(pull.text:GetStringWidth()) or 0
    pull.w = math.max(h, math.floor(w + 8.5))
    pull.box:SetSize(pull.w, h)
    local inset = p.bgInset or 0
    NP.Background(pull.box, inset, p.bgCut or inset, ((p.tdb and p.tdb.bgOpacity) or 90) / 100)
    pull.border:SetShown(p.edgeFile and true or false)
    if p.edgeFile then
        pull.border:SetBackdrop({ edgeFile = p.edgeFile, edgeSize = p.edgeSize })
        local c = flare.BORDER_COLOR
        if pull.color == PULL then pull.border:SetBackdropBorderColor(PULL[1], PULL[2], PULL[3], 1)
        else pull.border:SetBackdropBorderColor(c.r, c.g, c.b, c.a) end
    end
end

local function Build(p)
    local box = CreateFrame("Frame", nil, p.threatBox:GetParent())
    box:SetFrameLevel(p.threatBox:GetFrameLevel())
    local border = CreateFrame("Frame", nil, box, "BackdropTemplate")
    border:SetAllPoints(box)
    border:SetFrameLevel(p.threatBoxBorder:GetFrameLevel())
    local top = CreateFrame("Frame", nil, box)
    top:SetAllPoints(box)
    top:SetFrameLevel(border:GetFrameLevel() + 1)
    local text = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("CENTER", box, "CENTER", 0, 0)
    box:Hide()
    p.fuxPull = { box = box, border = border, text = text }
    -- (FlareUI draws a plate's frames in one batch, or lifted one by one: these are new)
    p.liftDirty = true
    if p.unit and NP.LiftPlate then NP.LiftPlate(p) end
end

-- Frames made on a nameplate in a fight come out forbidden: made ahead for every plate FlareUI has (BuildAll), and
-- never in a fight
local function Ready(p)
    if not p.fuxPull and not InCombatLockdown() then Build(p) end
    return p.fuxPull and true or false
end

local function BuildAll()
    if Get("when") == "off" or InCombatLockdown() then return end
    for _, p in pairs(NP.Pool()) do Ready(p) end
end

local function Say(p, text, color)
    if not p.fuxPull then
        if not text or not Ready(p) then return end
    end
    local pull = p.fuxPull
    if pull.said == text and pull.color == color then return end
    local was = pull.said and true or false
    pull.said, pull.color = text, color
    if text then
        pull.text:SetText(text)
        pull.text:SetTextColor(color[1], color[2], color[3])
        Dress(p)
    end
    -- (what sits further out moves only when the box comes or goes; its own anchor carries it when it grows)
    if was ~= (text and true or false) then NP.PlaceSides(p) end
end

local function Clear(unit)
    local p = shown[unit]
    shown[unit] = nil
    if p then Say(p) end
end

--------------------------------------------------
-- ITS PLACE: FlareUI's threat box is the outermost beside the bar, and the quest mark, the raid marker, the arrows
-- and the big auras go past it. While this box shows, FlareUI places them past it by the same rule.
--------------------------------------------------
PP.usable = NP and NP.PlaceSides and NP.LayoutThreat and NP.Background and NP.HeldPlates and NP.Pool and NP.Build and C_Item
    and C_Item.IsItemInRange and true or false
if PP.usable then
    local place, layout, build = NP.PlaceSides, NP.LayoutThreat, NP.Build
    function NP.Build(...)   -- (a plate FlareUI adds later)
        local p = build(...)
        if ns.db and ns.db.pull and Get("when") ~= "off" then Ready(p) end
        return p
    end
    function NP.PlaceSides(p, ...)
        local pull = p.fuxPull
        if not pull then return place(p, ...) end
        local on = pull.said and not p.threatBoxShown and not p.nameOnly and not p.hiddenPlate
        pull.box:SetShown(on and true or false)
        if not on then return place(p, ...) end
        local side = Get("side")
        local inner = (p.classAnchor and p.classSide == side and p.classAnchor)
            or (p.levelAnchor and p.levelSide == side and p.levelAnchor) or p.box
        pull.box:ClearAllPoints()
        if side == "left" then pull.box:SetPoint("RIGHT", inner, "LEFT", -1, 0)
        else pull.box:SetPoint("LEFT", inner, "RIGHT", 1, 0) end
        local box, was, at = p.threatBox, p.threatBoxShown, p.threatSide
        p.threatBox, p.threatBoxShown, p.threatSide = pull.box, true, side
        local ok, err = pcall(place, p, ...)
        p.threatBox, p.threatBoxShown, p.threatSide = box, was, at
        if not ok then geterrorhandler()(err) end
    end
    -- a new size, font or border (FlareUI places the sides right after). The settings' preview shows an example.
    function NP.LayoutThreat(p, ...)
        local a = layout(p, ...)
        if p.sample then
            if Get("when") ~= "off" and p.kind == "enemyNpc" then Say(p, "<5", NEAR) else Say(p) end
        end
        if p.fuxPull and p.fuxPull.said then Dress(p) end
        return a
    end
end

--------------------------------------------------
-- WATCHING
--------------------------------------------------
local driver = CreateFrame("Frame")
driver:Hide()

-- Stealth has rules of its own, and nothing notices the dead or a taxi
local function Watching()
    local when = Get("when")
    if when == "off" or (when == "calm" and InCombatLockdown()) then return false end
    return not (UnitIsDeadOrGhost("player") or UnitOnTaxi("player") or (IsStealthed and IsStealthed()))
end

function PP.Update()
    local seen = {}
    if Watching() then
        for _, p in pairs(NP.HeldPlates()) do
            local unit = p.unit
            if unit and KINDS[p.kind] and not p.nameOnly and not p.hiddenPlate then
                local text, color = Read(unit)
                if text then
                    seen[unit] = true
                    if shown[unit] and shown[unit] ~= p then Clear(unit) end
                    shown[unit] = p
                    Say(p, text, color)
                end
            end
        end
    end
    for unit in pairs(shown) do if not seen[unit] then Clear(unit) end end
end

driver:SetScript("OnUpdate", function(self, elapsed)
    self.wait = (self.wait or 0) - elapsed
    if self.wait > 0 then return end
    self.wait = EVERY
    PP.Update()
end)
-- a plate that goes to another enemy starts empty
driver:SetScript("OnEvent", function(self, event, unit)
    if event == "NAME_PLATE_UNIT_REMOVED" then Clear(unit)
    elseif event == "PLAYER_REGEN_ENABLED" then BuildAll() end
    self.wait = 0
end)

local function Apply()
    local on = Get("when") ~= "off"
    driver:SetShown(on)
    for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
        if on then driver:RegisterEvent(event) else driver:UnregisterEvent(event) end
    end
    if on and C_Item.RequestLoadItemDataByID then
        for _, step in ipairs(STEPS) do pcall(C_Item.RequestLoadItemDataByID, step[2]) end
    end
    BuildAll()
    PP.Update()
    for _, p in pairs(shown) do NP.PlaceSides(p) end   -- (the other side)
end

--------------------------------------------------
-- SETTINGS: FlareUI's Nameplates page, with its threat text
--------------------------------------------------
function PP.Start()
    local S, copy = flare.Settings, flare.Copy
    local beside = S and S.rows and S.rows["np.threatPercent"]
    if not (PP.usable and beside and S.Row and copy and copy.rows) then return end
    ns.db.pull = ns.db.pull or {}
    local npc, enemy = S.rows["np.rarityIcon"], S.rows["np.comboPoints"]
    -- (shown on an enemy NPC's page: the one with both of these)
    local function Elsewhere() return (npc and npc:IsHidden()) or (enemy and enemy:IsHidden()) or false end
    local function Off() return Get("when") == "off" end
    local function Row(key, def, text)
        def.key, def.tab, def.section = "np.pull" .. key, beside.tab, beside.section
        def.get = function() return Get(key) end
        def.set = function(value)
            local all, name = ns.db.pull, ns.Profile()
            all[name] = all[name] or {}
            all[name][key] = value
            Apply()
        end
        def.resetValue = function() return DEFAULT[key] end
        def.hidden = Elsewhere
        copy.rows[def.key] = text
        S:Row(def)
    end
    Row("when", { kind = "choice", rank = 10, choices = { { "off", "Off" }, { "calm", "Out of Combat" }, { "always", "Always" } } },
        { label = "Pull Distance", tags = { "aggro range", "body pull", "proximity", "yards" },
            desc = "Beside enemies that haven't noticed you: about how many yards you can still go before they attack.\n* 10+ in green: at least 10 yards left\n* <5 in yellow: less than 5 yards left\n* ! in red: close enough to attack you\n* Always: in a fight too, on the enemies that aren't part of it",
            tip = "An estimate, from its level and yours, in steps of 5 yards. Not shown while you are stealthed." })
    Row("side", { kind = "choice", rank = 11, choices = { { "left", "Left" }, { "right", "Right" } }, disabled = Off },
        { label = "Pull Distance Side", desc = "The side of the plate it shows on, past the level box if that sits there." })
    local yards = {}
    for i = 0, 15 do yards[#yards + 1] = { i, i .. " yd" } end
    Row("margin", { kind = "range", rank = 12, choices = yards, disabled = Off },
        { label = "Pull Distance Margin", tags = { "safety", "aggro" }, desc = "With fewer yards left than this, the number turns yellow." })
    if flare.db.RegisterCallback then
        flare.db.RegisterCallback(PP, "OnProfileChanged", Apply)
        flare.db.RegisterCallback(PP, "OnProfileReset", function() ns.db.pull[ns.Profile()] = nil Apply() end)
        flare.db.RegisterCallback(PP, "OnProfileCopied", function(_, _, from)
            local own = ns.db.pull[from]
            ns.db.pull[ns.Profile()] = own and { when = own.when, side = own.side, margin = own.margin } or nil
            Apply()
        end)
    end
    Apply()
end
