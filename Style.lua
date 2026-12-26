-- This addon's styles as more Frame Styles in FlareUI's settings.
-- To FlareUI they are FlareUI Style (ring, layout and saved setup are that style's); this addon remembers,
-- per FlareUI profile, which one was picked, and dresses the frames after the reload.
local _, ns = ...
local ORDER = { "runic", "gemstone" }
local flare = FlareUI   -- FlareUI's own namespace, which it makes global (Core.lua)

local Profile = ns.Profile

-- picked in this profile (FlareUI's own part of the pick can still be waiting for the reload)
function ns.Picked()
    local name = ns.db and ns.db.profiles[Profile()]
    return ns.styles[name or ""] and name or nil
end
local function Remember(name) if ns.db then ns.db.profiles[Profile()] = name end end

-- the style the frames were made in: a pick counts from the next reload
function ns.ReadStyle()
    local name = ns.Picked()
    ns.active = name and flare.UFRing.Style() == "flareui" and name or nil
    return ns.active
end

-- FlareUI Style's bars start filling where FlareUI's ring stops covering them (7.4.6). These styles have the ring
-- elsewhere, and a gem for a bar: nothing is covered.
local function Dressed(f)
    if f.fuiSample then return f.fuxDressed end
    if ns.db then return ns.active end
    -- (FlareUI's first layout, before this addon has started)
    local saved = FlareUI_ExtrasDB and FlareUI_ExtrasDB.profiles
    return saved and ns.styles[saved[Profile()] or ""]
end
do
    local ring = flare and flare.UFRing
    local start = ring and ring.BarStart
    if start then
        function ring.BarStart(f, ...)
            if Dressed(f) then return 0 end
            return start(f, ...)
        end
    end
end
-- a frame laid out before that was known
function ns.PlainBars(f)
    local set = flare.UnitFrames.SetBarStarts
    if set and (f.Health.fuiStart or f.Power.fuiStart) then set(f, "LEFT", "LEFT", f:GetWidth(), f:GetHeight(), 0, false, 0) end
end

function ns.HookStyle()
    local ring = flare and flare.UFRing
    local settings = flare and flare.Settings
    local row = settings and settings.rows and settings.rows["uf.frameStyle"]
    if not (ring and ring.ChooseStyle and ring.ChosenStyle and ring.Style and row and type(row.choices) == "table") then
        return false
    end

    local copy = flare.Copy and flare.Copy.rows and flare.Copy.rows["uf.frameStyle"]
    for _, name in ipairs(ORDER) do
        row.choices[#row.choices + 1] = { name, ns.styles[name].label }
        if copy and copy.desc then copy.desc = copy.desc .. "\n* " .. ns.styles[name].about end
    end

    local choose, chosen = ring.ChooseStyle, ring.ChosenStyle
    function ring.ChooseStyle(style)
        local own = ns.styles[style] and style or nil
        Remember(own)
        return choose(own and "flareui" or style)
    end
    function ring.ChosenStyle()
        local style, own = chosen(), ns.Picked()
        return style == "flareui" and own or style
    end

    if flare.db and flare.db.RegisterCallback then
        flare.db.RegisterCallback(ns, "OnProfileReset", function() Remember(nil) end)
        flare.db.RegisterCallback(ns, "OnProfileCopied", function(_, _, from) Remember(ns.db.profiles[from]) end)
    end
    ns.HookSamples()
    return true
end

--------------------------------------------------
-- THE SETTINGS' SAMPLES
-- FlareUI draws one sample frame in any style. Each style here gets one of its own beside it, so nothing has
-- to be undressed again.
--------------------------------------------------
function ns.HookSamples()
    local UF = flare.UnitFrames
    if not (UF and UF.CreateSample and UF.DrawSample) then return end
    local create, draw = UF.CreateSample, UF.DrawSample

    function UF.CreateSample(parent, unit)
        local plain = create(parent, unit)
        if not plain then return nil end
        local box = CreateFrame("Frame", nil, parent)
        box.fuiUnit, box.fuiSample, box.plain = unit, true, plain
        box.dressed, box.skins = {}, {}
        plain:SetParent(box)
        return box
    end

    function UF.DrawSample(box, style, opts)
        if not box.plain then return draw(box, style, opts) end
        -- the previews of other settings ask for the style in use, which FlareUI knows as FlareUI Style; those of
        -- Frame Style itself (its cards and the large one) mean the style they name
        local spec = flare.SettingsPreview and flare.SettingsPreview.activeSpec
        local named = opts and opts.preset or spec and spec.key == "uf.frameStyle"
        if style == "flareui" and ns.active and not named then style = ns.active end
        local own = ns.styles[style]
        if own and not box.dressed[style] then
            box.dressed[style] = create(box, box.fuiUnit)
            box.dressed[style].fuxDressed = true
        end
        local f = own and box.dressed[style] or box.plain
        box.plain:SetShown(f == box.plain)
        for _, other in pairs(box.dressed) do other:SetShown(other == f) end
        box.Health, box.Power = f.Health, f.Power   -- (Pick Your Colours recolours these)

        local extent = draw(f, own and "flareui" or style, opts)
        if not extent then return nil end
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", box, "TOPLEFT")
        box:SetSize(f:GetSize())
        if not own then return extent end

        -- (once drawn: FlareUI makes the ring as it lays the frame out)
        local skin = box.skins[style] or ns.NewSkin(f, style)
        box.skins[style] = skin
        ns.Fit(skin)
        local w, h = f:GetSize()
        box:SetSize(w, h)
        local ring = f.RingFrame
        if not (ring and ring:IsShown() and skin.k) then return extent end
        local reach, k = own.reach[box.fuiUnit] or own.reach.other, skin.k
        return { width = (reach[1] + reach[2]) * k, height = (reach[3] + reach[4]) * k,
            left = reach[1] * k - w / 2, top = reach[3] * k - h / 2 }
    end
end
