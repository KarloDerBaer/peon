-- Peon_Warhorn - Taint.lua
-- Ab 0.6.2 (Fehlerbericht 87 in peon-fehler): Messung, welche Werte von Blizzards Gruppensuche ein Addon
-- beruehrt hat. Nach dem Eintragen sucht Blizzard selbst nach dem eigenen Eintrag (LFGParentFrame_SearchActiveEntry).
-- Liest es dabei einen Wert, den ein Addon geschrieben hat, sperrt das Spiel die Suche (ADDON_ACTION_BLOCKED Search).
-- Welcher Weg von Warhorn den Wert beruehrt, zeigt diese Messung:
--   * /warhorn taint: jetzt messen und ausgeben
--   * mit /peon debug warhorn: nach Oeffnen, Reiterwechsel, "Kommentar bei Blizzard", Eintragen und Austragen
--   * immer: beim Laden von Blizzards Gruppensuche und wenn das Spiel Warhorn etwas sperrt
-- Ergebnis in PeonWarhornDB.taint (nach /reload in SavedVariables\Peon_Warhorn.lua). Nur lesen, nichts aendern.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local T = {}
ns.Taint = T

T.LFG_ADDON = "Blizzard_GroupFinder_VanillaStyle"
T.MAX_LOG   = 30     -- so viele Messungen bleiben gespeichert
T.MAX_KEYS  = 300    -- so viele Felder je Tabelle hoechstens
T.MAX_PRINT = 25     -- so viele Zeilen gibt /warhorn taint hoechstens aus

-- Tabellen, deren Felder geprueft werden (Name, Weg dorthin)
T.TABLES = {
    { "LFGParentFrame", { "LFGParentFrame" } },
    { "LFGBrowseFrame", { "LFGBrowseFrame" } },
    { "CategoryDropdown", { "LFGBrowseFrame", "CategoryDropdown" } },
    { "ActivityDropdown", { "LFGBrowseFrame", "ActivityDropdown" } },
    { "ActivityDropdown.selectedValues", { "LFGBrowseFrame", "ActivityDropdown", "selectedValues" } },
    { "LFGListingFrame", { "LFGListingFrame" } },
}
-- Globale Namen, die Blizzards Suche nach dem Eintragen nutzt
T.GLOBALS = { "LFGParentFrame", "LFGBrowseFrame", "LFGListingFrame", "PENDING_LISTING_UPDATE", "LFGBrowse_DoSearch",
    "LFGParentFrame_SearchActiveEntry", "LFGVanilla_ToggleFrame", "LFGVanilla_ShowFrame", "LFGParentFrameTab2_OnClick" }

local function Secret(v) return Peon.IsSecret(v) end

local function Resolve(path)
    local t = rawget(_G, path[1])
    for i = 2, #path do
        if type(t) ~= "table" then return nil end
        t = rawget(t, path[i])
    end
    return type(t) == "table" and t or nil
end

local function Loaded()
    return rawget(_G, "LFGParentFrame") ~= nil or rawget(_G, "LFGBrowseFrame") ~= nil
end

-- Alle beruehrten Werte: Liste von Texten "Name.Feld: Addon", sortiert. nil, wenn das Spiel nicht pruefen kann.
function T.Scan()
    local isv = rawget(_G, "issecurevariable")
    if type(isv) ~= "function" then return nil end
    local out, seen = {}, {}
    local function Add(name, by)
        if seen[name] then return end
        seen[name] = true
        out[#out + 1] = name .. ": " .. ((by ~= nil and not Secret(by)) and tostring(by) or "?")
    end
    for _, g in ipairs(T.GLOBALS) do
        local ok, secure, by = pcall(isv, g)
        if ok and secure == false then Add(g, by) end
    end
    for _, def in ipairs(T.TABLES) do
        local t = Resolve(def[2])
        if t then
            local n = 0
            for k in pairs(t) do
                n = n + 1
                if n > T.MAX_KEYS then break end
                if (type(k) == "string" or type(k) == "number") and not Secret(k) then
                    local ok, secure, by = pcall(isv, t, k)
                    if ok and secure == false then Add(def[1] .. "." .. tostring(k), by) end
                end
            end
        end
    end
    table.sort(out)
    return out
end

-- Messen und speichern. label: was gerade passiert ist. force: auch ohne /peon debug warhorn.
function T.Check(label, force)
    if not force and not mod:IsDebug() then return nil end
    local db = mod.db
    if not db then return nil end
    local now = T.Scan()
    if not now then return nil end
    local before = {}
    for _, s in ipairs(T.last or {}) do before[s] = true end
    local new = {}
    for _, s in ipairs(now) do if not before[s] then new[#new + 1] = s end end
    T.last = now
    local e = { label = tostring(label), date = date and date("%Y-%m-%d %H:%M:%S") or "", loaded = Loaded(),
        total = #now, new = new }
    if #new == 0 and #now > 0 then e.new = nil end
    if type(db.taint) ~= "table" then db.taint = {} end
    local log = db.taint
    log[#log + 1] = e
    while #log > T.MAX_LOG do table.remove(log, 1) end
    db.taintNow = now
    mod:Dbg(("Taint nach %s: %d beruehrt, neu %d%s"):format(e.label, #now, #new,
        #new > 0 and (" (" .. table.concat(new, ", ", 1, math.min(#new, 5)) .. (#new > 5 and ", ..." or "") .. ")") or ""))
    return e
end

-- /warhorn taint
function T.Report()
    if not Loaded() then mod:Print(L.TAINT_NOT_LOADED) return end
    local e = T.Check(L.TAINT_CMD_LABEL, true)
    if not e then mod:Print(L.TAINT_NO_API) return end
    local now = mod.db.taintNow or {}
    if #now == 0 then
        mod:Print(L.TAINT_CLEAN)
    else
        mod:Print(L.TAINT_HEAD:format(#now))
        for i = 1, math.min(#now, T.MAX_PRINT) do mod:Print("  " .. now[i]) end
        if #now > T.MAX_PRINT then mod:Print(L.TAINT_MORE:format(#now - T.MAX_PRINT)) end
    end
    mod:Print(L.TAINT_SAVED:format(#(mod.db.taint or {})))
end

-- Funktion von Warhorn so einwickeln, dass danach gemessen wird (nur mit /peon debug warhorn)
function T.Wrap(tbl, name, label)
    local fn = type(tbl) == "table" and tbl[name]
    if type(fn) ~= "function" or tbl["_taint_" .. name] then return false end
    tbl["_taint_" .. name] = fn
    tbl[name] = function(...)
        local res = { fn(...) }
        if mod:IsDebug() then
            local ok, err = pcall(T.Check, label)
            if not ok then mod:Dbg("Taint: Messung fehlgeschlagen: " .. tostring(err)) end
        end
        return unpack(res, 1, table.maxn(res))
    end
    return true
end

function T.Init()
    if ns.Overlay then
        T.Wrap(ns.Overlay, "Toggle", "Oeffnen (/warhorn, Starter)")
        T.Wrap(ns.Overlay, "ShowSearchTab", "Reiter Suchen")
        T.Wrap(ns.Overlay, "ShowBlizzardOnce", "Blizzards Seite zeigen")
    end
    if ns.Listing then
        T.Wrap(ns.Listing, "OpenComment", "Kommentar bei Blizzard")
        T.Wrap(ns.Listing, "Post", "Eintragen")
        T.Wrap(ns.Listing, "Remove", "Austragen")
    end
end

T.Init()

mod:RegisterEvent("ADDON_LOADED", function(_, name)
    if name == T.LFG_ADDON then mod:Call("Taint", T.Check, "Blizzards Gruppensuche geladen", true) end
end)

local function OnBlocked(event, addon, func)
    if Secret(addon) or addon ~= ADDON_NAME then return end
    mod:Call("Taint", T.Check, ("%s %s"):format(event, Secret(func) and "?" or tostring(func)), true)
end
mod:RegisterEvent("ADDON_ACTION_BLOCKED", OnBlocked)
mod:RegisterEvent("ADDON_ACTION_FORBIDDEN", OnBlocked)
