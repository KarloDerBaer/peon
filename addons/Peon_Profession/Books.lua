-- Peon_Profession - Books.lua
-- Orte auf der Karte fuer den Codex: Name des Gebiets, Ort als Text, Wegpunkt (Blizzards Kartenmarkierung,
-- C_Map.SetUserWaypoint). Ab 0.3.0 kamen hier auch die Buecher fuer den Rang Experte (Erste Hilfe, Kochkunst, Angeln)
-- mit Haendler fuer den Guide dazu. Die sind ab 0.12.0 mit den Guides entfernt (KarloDerBaer, 17.12.2026).

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local K = {}
ns.Books = K

function K.ZoneName(map)
    local CM = rawget(_G, "C_Map")
    if CM and CM.GetMapInfo then
        local ok, info = pcall(CM.GetMapInfo, map)
        if ok and type(info) == "table" and type(info.name) == "string" then return info.name end
    end
    return "#" .. tostring(map)
end

-- "Deneb Walker, Arathihochland (27.1, 58.8)"
function K.Place(v)
    return ("%s, %s (%.1f, %.1f)"):format(v.name, K.ZoneName(v.map), v.x, v.y)
end

-- Wegpunkt auf der Karte setzen (wie ein Klick des Spielers auf die Karte, kein geschuetzter Aufruf)
function K.Waypoint(v)
    if type(v) ~= "table" then return false end
    local CM, P = rawget(_G, "C_Map"), rawget(_G, "UiMapPoint")
    if not (CM and CM.SetUserWaypoint and P and P.CreateFromCoordinates) then mod:Print(L.WAYPOINT_NONE); return false end
    if CM.CanSetUserWaypointOnMap then
        local ok, can = pcall(CM.CanSetUserWaypointOnMap, v.map)
        if not ok or not can then mod:Print(L.WAYPOINT_NONE); return false end
    end
    local ok = pcall(function()
        CM.SetUserWaypoint(P.CreateFromCoordinates(v.map, v.x / 100, v.y / 100))
        local ST = rawget(_G, "C_SuperTrack")
        if ST and ST.SetSuperTrackedUserWaypoint then ST.SetSuperTrackedUserWaypoint(true) end
    end)
    if ok then mod:Print(L.WAYPOINT_SET:format(K.Place(v))) else mod:Print(L.WAYPOINT_NONE) end
    return ok
end
