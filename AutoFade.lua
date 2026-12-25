-- Auto Fade: one switch and a list of elements that fade while you are out of combat with no target.
-- FlareUI's own fader (Modules/Visibility.lua) does the fading. While it reads its settings (Refresh), the ticked
-- elements answer with this page's rule instead of their own; nothing of FlareUI's is saved over, so its Edit Mode
-- choices are back as soon as this is off.
local _, ns = ...
local flare = FlareUI
local AF = {}
ns.AutoFade = AF

local function On(path)
    return function()
        local node = flare.db and flare.db.profile
        for part in path:gmatch("[^.]+") do node = type(node) == "table" and node[part] or nil end
        return node and true or false
    end
end
local function Cooldowns()
    local cdm = flare.CooldownManager
    return cdm and cdm.Started and cdm.Started() and cdm.Enabled() and true or false
end
local BARS, FRAMES, AURAS, SWING = On("actionbars.enabled"), On("unitframes.enabled"), On("auras.enabled"), On("unitframes.resource.enabled")

-- live: it fades itself and asks for its settings at any time, not only while the fader reads them; it waits its
-- Fade Delay itself too
-- key: FlareUI's name for it; on: ticked until changed; part: the FlareUI module that has to be on
local SECTIONS = {
    { key = "frames", title = "Unit Frames and Auras",
        { key = "uf_player", label = "Player Frame", on = true, part = FRAMES },
        { key = "uf_pet", label = "Pet Frame", on = true, part = FRAMES },
        { key = "uf_target", label = "Target Frame", part = FRAMES, gone = true },
        { key = "uf_focus", label = "Focus Frame", part = FRAMES, gone = true },
        { key = "buffs", label = "Buffs", part = AURAS },
        { key = "debuffs", label = "Debuffs", part = AURAS },
        { key = "rb_swingMain", label = "Main Hand Swing Timer", part = SWING },
        { key = "rb_swingOff", label = "Off Hand Swing Timer", part = SWING },
        { key = "rb_swingRanged", label = "Ranged Swing Timer", part = SWING } },
    { key = "bars", title = "Action Bars",
        { key = "bar1", label = "Action Bar 1", on = true, part = BARS },
        { key = "bar2", label = "Action Bar 2", on = true, part = BARS },
        { key = "bar3", label = "Action Bar 3", on = true, part = BARS },
        { key = "bar4", label = "Action Bar 4", on = true, part = BARS },
        { key = "bar5", label = "Action Bar 5", on = true, part = BARS },
        { key = "bar6", label = "Action Bar 6", on = true, part = BARS },
        { key = "bar7", label = "Action Bar 7", on = true, part = BARS },
        { key = "bar8", label = "Action Bar 8", on = true, part = BARS },
        { key = "pet", label = "Pet Bar", on = true, part = BARS },
        { key = "stance", label = "Stance Bar", on = true, part = BARS },
        { key = "totem", label = "Totem Bar", on = true, part = BARS } },
    { key = "cooldowns", title = "Cooldown Manager",
        { key = "cdm_essential", label = "Essential Cooldowns", part = Cooldowns },
        { key = "cdm_utility", label = "Utility Cooldowns", part = Cooldowns },
        { key = "cdm_buffs", label = "Tracked Buffs", part = Cooldowns } },
    { key = "rest", title = "Everything Else",
        { key = "chat", label = "Chat", on = true, live = true, part = On("chat.enabled") },
        { key = "meter", label = "Damage Meter", on = true, live = true, part = On("damagemeter.enabled") },
        { key = "menu", label = "Micro Menu", part = BARS },
        { key = "bags", label = "Bag Bar", part = BARS },
        { key = "xp", label = "XP Bar", part = BARS },
        { key = "minimap", label = "Minimap", part = On("minimap.enabled") },
        { key = "quest", label = "Quest Tracker", part = On("objectivetracker.enabled") } },
}
local MAX_OPACITY = 90   -- (any higher and nothing seems to fade)
local DEFAULTS = { on = false, opacity = 30, delay = 0, fadeIn = "fast", fadeOut = "fast", ignoreTarget = false, chatMessages = false }
local LIVE = {}
local CHAT_WAIT = 5        -- seconds a new line keeps the chat up, at least (FlareUI's own default)
for _, section in ipairs(SECTIONS) do
    for _, e in ipairs(section) do DEFAULTS[e.key], DEFAULTS[e.key .. ".combat"], LIVE[e.key] = e.on or false, false, e.live end
end

--------------------------------------------------
-- SAVED CHOICES, one set per FlareUI profile; only what differs from the defaults
--------------------------------------------------
local function Profile()
    return flare.db and flare.db.GetCurrentProfile and flare.db:GetCurrentProfile() or "Default"
end
local function Get(key)
    local saved = ns.db.fades[Profile()]
    local value = saved and saved[key]
    if value == nil then return DEFAULTS[key] end
    if key == "opacity" then return math.min(value, MAX_OPACITY) end
    return value
end
local function Set(key, value)
    local saved = ns.db.fades[Profile()] or {}
    ns.db.fades[Profile()] = saved
    if value == DEFAULTS[key] then value = nil end
    saved[key] = value
    flare.Visibility:Refresh()
end
AF.Get, AF.Set = Get, Set

--------------------------------------------------
-- THE RULE
--------------------------------------------------
local reading = false      -- FlareUI's fader is reading its settings
local fighting = false     -- (from the event itself: InCombatLockdown follows a moment later)

-- FlareUI's Fade Delay starts over whenever it reads its settings, which the end of a fight brings about with Fade in
-- Combat Too: held then for the delay, by a rule that is true out of combat
local holding = false

local function Rule(key)
    local show = "mouseover"
    if key == "chat" and Get("chatMessages") then show = show .. ",messages" end
    if Get(key .. ".combat") and (fighting or InCombatLockdown()) then return show end
    if not Get(key .. ".combat") then show = show .. ",combat" end
    if not LIVE[key] and not Get(key .. ".combat") and Get("delay") > 0 and (holding or fighting and not InCombatLockdown()) then
        show = show .. ",nocombat"
    end
    if not Get("ignoreTarget") then show = show .. ",hastarget" end
    return show
end

local function HookFader()
    local V = flare.Visibility
    local own = {}
    for _, name in ipairs({ "Refresh", "GetShow", "GetGroup", "GetMinAlpha", "GetFadeIn", "GetFadeOut", "GetFadeDelay", "PetLinked" }) do
        if type(V[name]) ~= "function" then return false end
        own[name] = V[name]
    end
    -- (an element FlareUI is told to hide for good stays hidden)
    local function Ours(key)
        if not reading then
            -- (in Edit Mode, whose dialogs read and change FlareUI's own choices, those are the answer)
            if not (LIVE[key] and Get("on")) or EditModeManagerFrame and EditModeManagerFrame:IsShown() then return false end
        end
        return DEFAULTS[key] ~= nil and Get(key) and own.GetShow(V, key) ~= "never"
    end
    local function Answer(name, value)
        V[name] = function(self, key, ...)
            if Ours(key) then return value(key) end
            return own[name](self, key, ...)
        end
    end
    Answer("GetShow", Rule)
    Answer("GetGroup", function() return 0 end)   -- (each comes back by itself under the mouse)
    Answer("GetMinAlpha", function() return Get("opacity") end)
    Answer("GetFadeIn", function() return Get("fadeIn") end)
    Answer("GetFadeOut", function() return Get("fadeOut") end)
    Answer("GetFadeDelay", function(key)
        if key == "chat" and Get("chatMessages") then return math.max(Get("delay"), CHAT_WAIT) end
        return Get("delay")
    end)
    -- the pet frame has a tick of its own here
    function V:PetLinked() return not (Ours("uf_player") or Ours("uf_pet")) and own.PetLinked(self) end

    function V:Refresh(...)
        local before = reading
        reading = Get("on")
        local ok, err = pcall(own.Refresh, self, ...)
        reading = before
        if not ok then geterrorhandler()(err) end
    end
    return true
end

-- Fade in Combat Too: the rule itself changes as a fight starts and ends
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    fighting = event == "PLAYER_REGEN_DISABLED"
    holding = false
    if not Get("on") then return end
    for _, section in ipairs(SECTIONS) do
        for _, e in ipairs(section) do
            if Get(e.key) and Get(e.key .. ".combat") then
                if not fighting and Get("delay") > 0 then
                    local this = {}
                    holding = this
                    C_Timer.After(Get("delay"), function()
                        if holding ~= this then return end   -- (another fight since)
                        holding = false
                        flare.Visibility:Refresh()
                    end)
                end
                return flare.Visibility:Refresh()
            end
        end
    end
end)

--------------------------------------------------
-- THE SETTINGS PAGE
--------------------------------------------------
local function AddPage()
    local S, copy = flare.Settings, flare.Copy
    copy.modules.autofade = { title = "Auto Fade",
        desc = "Fades parts of your screen while you're out of combat with no target. They come back in combat, with a target, or under the mouse." }

    local function Row(key, section, text, def)
        def.key, def.section, def.module = "autofade." .. key, "autofade." .. section, "autofade"
        def.get = def.get or function() return Get(key) end
        def.set = def.set or function(value) Set(key, value) end
        def.resetValue = function() return DEFAULTS[key] end
        copy.rows[def.key] = text
        S:Row(def)
    end
    local function Off() return not Get("on") end

    S:Module{ key = "autofade", group = "interface", order = 26,
        navIcon = "Interface\\Icons\\Ability_Stealth", navIconRound = "ring" }
    copy.sections["autofade.main"] = "Fading"
    S:Row{ key = "autofade.conceal", module = "autofade", section = "autofade.main", kind = "text", rank = -2,
        hidden = function() return not C_AddOns.IsAddOnLoaded("Conceal") end }
    copy.rows["autofade.conceal"] = { label = "Conceal is on too",
        text = "The Conceal addon fades some of the same things. Use only one of the two." }
    Row("on", "main", { label = "Turn On Auto Fade", tags = { "conceal", "hide", "fade", "out of combat" },
        desc = "Fades everything ticked below. It takes the place of those elements' own fading in Edit Mode, which is kept and comes back when you turn this off. Anything set to Never there stays hidden." }, { lead = true })
    local opacities = {}
    for i = 0, MAX_OPACITY, 5 do opacities[#opacities + 1] = { i, i .. "%" } end
    Row("opacity", "main", { label = "Opacity When Faded", tags = { "transparency", "alpha" }, desc = "How visible things stay once they have faded. Lower fades more: at 0% they disappear. The target and focus frames always fade out completely." },
        { kind = "range", choices = opacities, disabled = Off })
    local delays = { { 0, "None" } }
    for i = 1, 20 do delays[#delays + 1] = { i / 2, i / 2 .. " s" } end
    Row("delay", "main", { label = "Fade Delay", tags = { "wait", "time" },
        desc = "How long things stay after combat ends, your target is gone or the mouse moves away, before they start to fade. The focus frame and the swing timers don't wait." },
        { kind = "range", choices = delays, disabled = Off })
    local speeds = { { "instant", "Instant" }, { "fast", "Fast" }, { "slow", "Slow" } }
    Row("fadeIn", "main", { label = "Show Speed", desc = "How fast they come back.\n* Fast: 0.2 seconds\n* Slow: 0.4 seconds" },
        { kind = "choice", choices = speeds, disabled = Off })
    Row("fadeOut", "main", { label = "Hide Speed", desc = "How fast they fade away.\n* Fast: 0.2 seconds\n* Slow: 0.4 seconds\n* Slower: fades to about half over 2 seconds, then 2 seconds later fades out" },
        { kind = "choice", choices = { speeds[1], speeds[2], speeds[3], { "slower", "Slower" } }, disabled = Off })
    Row("ignoreTarget", "main", { label = "Stay Faded With a Target", tags = { "action targeting" },
        desc = "A target no longer brings anything back, only combat and the mouse do. For action targeting, where you nearly always have a target." },
        { disabled = Off })

    for _, section in ipairs(SECTIONS) do
        copy.sections["autofade." .. section.key] = section.title
        for _, e in ipairs(section) do
            local function Unusable() return Off() or not e.part() end
            Row(e.key, section.key, { label = e.label,
                desc = "Fades out of combat with no target." .. (e.gone and " Without a target of your own it fades out completely." or "")
                    .. "\nGreyed out while FlareUI's settings for it are turned off." }, { half = true, disabled = Unusable })
            Row(e.key .. ".combat", section.key, { label = "Fade in Combat Too",
                desc = e.label .. " stays faded in combat, even with a target. Point at it to see it." },
                { half = true, disabled = function() return Unusable() or not Get(e.key) end })
            if e.key == "chat" then
                Row("chatMessages", section.key, { label = "Show Chat for New Messages", tags = { "whisper" },
                    desc = "A new line brings the chat back for at least 5 seconds. In a busy channel it may hardly ever fade. The chat then stays at least 5 seconds after combat too." },
                    { disabled = function() return Unusable() or not Get("chat") end })
            end
        end
    end
end

function AF.Start()
    local V, S, copy = flare.Visibility, flare.Settings, flare.Copy
    if not (V and S and S.Module and S.Row and copy and copy.modules and copy.sections and copy.rows) then return false end
    ns.db.fades = ns.db.fades or {}
    if not HookFader() then return false end
    AddPage()
    if flare.db.RegisterCallback then
        local function Again() C_Timer.After(0, function() V:Refresh() end) end
        flare.db.RegisterCallback(AF, "OnProfileChanged", Again)
        flare.db.RegisterCallback(AF, "OnProfileReset", function() ns.db.fades[Profile()] = nil Again() end)
        flare.db.RegisterCallback(AF, "OnProfileCopied", function(_, _, from)
            local saved = ns.db.fades[from]
            ns.db.fades[Profile()] = saved and CopyTable(saved) or nil
            Again()
        end)
    end
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    if Get("on") then V:Refresh() end
    return true
end
