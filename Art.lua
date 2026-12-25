-- AzeriteUI's artwork may not be redistributed (its licence covers the code only), so none is shipped
-- here: it is loaded from the player's own copy. The files of a disabled addon still load.
local _, ns = ...

local SOURCES = { "AzeriteUI6", "TSFrames" }   -- (both hold every file used here, under the same names)

function ns.FindArt()
    for _, name in ipairs(SOURCES) do
        if C_AddOns.DoesAddOnExist(name) then
            ns.artPath = "Interface\\AddOns\\" .. name .. "\\Assets\\"
            return name
        end
    end
end

ns.styles = {}   -- by their saved names; each file adds its own (Shape.lua, Runic.lua)

function ns.Art(name) return ns.artPath .. name .. ".tga" end

ns.UI_GREY = { 192 / 255, 192 / 255, 192 / 255 }       -- AzeriteUI's tint on all its metal
ns.MANA_ORB = { 135 / 255, 125 / 255, 1 }

-- Values can be secret in a fight: nil when this one is
function ns.Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
