-- Peon_Warhorn - Search.lua
-- Suche in Blizzards Gruppensuche (C_LFGList) und Lesen der Ergebnisse.
-- Gepruefte Regeln (Warhorn 0.1.0, 17.11.2026):
--   * C_LFGList.Search geht nur nach Klick oder Tastendruck des Spielers. S.Search wird darum nur aus
--     Knopf, Taste oder Chatbefehl aufgerufen, nie aus einem Zeitgeber.
--   * Aenderungen an gefundenen Eintraegen liefert das Spiel von selbst (LFG_LIST_SEARCH_RESULT_UPDATED).
--   * Sucht Blizzards eigenes Fenster, kommt das Ergebnis ebenso hier an.
-- Jeder Wert wird vor dem Benutzen mit Peon.IsSecret geprueft. Eintraege mit geheimen Werten bekommen secret = true.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local S = {
    entries   = {},      -- [resultID] = Eintrag
    list      = {},      -- Eintraege in der Reihenfolge des Spiels
    seen      = {},      -- resultIDs der vorigen Suche (fuer "neu")
    lastSearch = nil,    -- Zeit der letzten Antwort
    searching = false,
    status    = nil,     -- nil, "failed", "combat", "error", "blocked"
    listeners = {},
}
ns.Search = S

S.MAX_MEMBERS = 40
S.ROLES = { "TANK", "HEALER", "DAMAGER" }
S.ROLE_KEY = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }

local function Secret(v) return Peon.IsSecret(v) end
local function Now() return GetTime and GetTime() or 0 end

function S.OnChange(fn) S.listeners[#S.listeners + 1] = fn end
local function Notify(what)
    for _, fn in ipairs(S.listeners) do mod:Call("Liste", fn, what) end
end
S.Notify = Notify

local function Try(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end

---------------------------------------------------------------------------
-- Kategorien und Aktivitaeten
---------------------------------------------------------------------------
-- Aktivitaeten des eigenen Eintrags als Menge (die blendet der Stufenfilter nie aus, wie bei Blizzard)
local function ActiveSet()
    local set = {}
    local api = C_LFGList
    local ok, has = Try(api and api.HasActiveEntryInfo)
    if not ok or has ~= true then return set end
    local okI, info = Try(api.GetActiveEntryInfo)
    if okI and type(info) == "table" and not Secret(info) and type(info.activityIDs) == "table" and not Secret(info.activityIDs) then
        for _, id in ipairs(info.activityIDs) do if not Secret(id) then set[id] = true end end
    end
    return set
end

-- Passt die Aktivitaet zur Stufe des Charakters? Wie Blizzards LFGUtil_GetFilteredActivities (nachgelesen im
-- Zweig forever, Blizzard_LFGVanilla_ParentFrame.lua): ausgeblendet, wenn die empfohlene Mindeststufe ueber oder
-- die empfohlene Hoechststufe unter der eigenen Stufe liegt. Unlesbare Werte blenden nichts aus.
function S.FitsLevel(id, level)
    local ok, a = Try(C_LFGList and C_LFGList.GetActivityInfoTable, id)
    if not ok or type(a) ~= "table" or Secret(a) then return true end
    local lo, hi = a.minLevelSuggestion, a.maxLevelSuggestion
    if Secret(lo) or Secret(hi) then return true end
    if type(lo) == "number" and lo > 0 and lo > level then return false end
    if type(hi) == "number" and hi > 0 and hi < level then return false end
    return true
end

-- ab 0.7.0: Schalter "Alle Stufen anzeigen" (PeonWarhornDB.allLevels, Wunsch KarloDerBaer). Bis 0.6.4 kam die
-- Liste aus Blizzards LFGUtil_GetFilteredActivities und folgte damit Blizzards CVar disableSuggestedLevelActivityFilter.
-- Warhorn setzt diese CVar nicht: Auf CVAR_UPDATE bauen Blizzards Such- und Eintragen-Seite ihre Auswahl neu auf
-- (ResetDropdowns, UpdateActivities), das liefe im Namen von Warhorn wie bei Fehlerbericht 87. Darum filtert Warhorn
-- selbst nach derselben Regel und merkt sich den eigenen Schalter.
function S.Activities(categoryID)
    if type(categoryID) ~= "number" or categoryID <= 0 then return {} end
    local ok, list = Try(C_LFGList and C_LFGList.GetAvailableActivities, categoryID)
    if not ok or type(list) ~= "table" or Secret(list) then return {} end
    local level = UnitLevel and UnitLevel("player")
    local all = (mod.db and mod.db.allLevels) or type(level) ~= "number" or Secret(level) or level <= 0
    local keep = not all and ActiveSet() or nil
    local out = {}
    for _, id in ipairs(list) do
        if type(id) == "number" and not Secret(id) and (all or keep[id] or S.FitsLevel(id, level)) then out[#out + 1] = id end
    end
    return out
end

-- Gewaehlte Aktivitaeten auf die sichtbaren kuerzen (nach dem Umschalten von "Alle Stufen anzeigen")
local function Prune(acts, cat)
    if type(acts) ~= "table" then return false end
    local vis = {}
    for _, id in ipairs(S.Activities(cat)) do vis[id] = true end
    local removed = false
    for i = #acts, 1, -1 do
        if not vis[acts[i]] then table.remove(acts, i); removed = true end
    end
    return removed
end

function S.SetAllLevels(on)
    local db = mod.db
    if not db then return end
    db.allLevels = on and true or false
    Prune(db.activities, db.category)
    S.EnsureSelection()
    if Prune(db.lActivities, db.lCategory) and ns.Listing then ns.Listing.dirty = true end
    Notify("selection")
end

-- { { id, name }, ... } nur Kategorien mit Aktivitaeten (wie Blizzards Auswahl)
function S.Categories()
    local out = {}
    local ok, cats = Try(C_LFGList and C_LFGList.GetAvailableCategories)
    if not ok or type(cats) ~= "table" or Secret(cats) then return out end
    for _, id in ipairs(cats) do
        if type(id) == "number" and not Secret(id) and #S.Activities(id) > 0 then
            local okI, info = Try(C_LFGList.GetLfgCategoryInfo, id)
            local name = okI and type(info) == "table" and not Secret(info.name) and info.name or tostring(id)
            out[#out + 1] = { id, name }
        end
    end
    return out
end

local actNames = {}
function S.ActivityName(id)
    if type(id) ~= "number" or Secret(id) then return "?" end
    if actNames[id] then return actNames[id] end
    local ok, info = Try(C_LFGList and C_LFGList.GetActivityInfoTable, id)
    local name
    if ok and type(info) == "table" and not Secret(info) then
        local okN, n = Try(LFGUtil_GetActivityInfoName, info)
        if okN and type(n) == "string" and not Secret(n) then name = n end
        name = name or (not Secret(info.fullName) and info.fullName) or (not Secret(info.shortName) and info.shortName)
    end
    name = type(name) == "string" and name or tostring(id)
    actNames[id] = name
    return name
end

-- ab 0.5.1: Namen mehrerer Aktivitaeten als Aufzaehlung ("A, B und C"), ab S.LIST_MAX Namen "und n weitere"
S.LIST_MAX = 4
function S.ActivityList(ids)
    if type(ids) ~= "table" or Secret(ids) then return "" end
    local names = {}
    for _, id in ipairs(ids) do
        if type(id) == "number" and not Secret(id) then names[#names + 1] = S.ActivityName(id) end
    end
    local n = #names
    if n == 0 then return "" end
    if n == 1 then return names[1] end
    if n > S.LIST_MAX then
        local first = {}
        for i = 1, S.LIST_MAX - 1 do first[i] = names[i] end
        return table.concat(first, ", ") .. L.LIST_AND .. L.LIST_MORE:format(n - (S.LIST_MAX - 1))
    end
    return table.concat(names, ", ", 1, n - 1) .. L.LIST_AND .. names[n]
end

-- Gewaehlte Kategorie und Aktivitaeten; beim ersten Mal aus Blizzards Auswahl, sonst die erste Kategorie
function S.EnsureSelection()
    local db = mod.db
    if not db then return end
    if type(db.category) ~= "number" or db.category <= 0 or #S.Activities(db.category) == 0 then
        local cat
        local dd = _G.LFGBrowseFrame and LFGBrowseFrame.CategoryDropdown
        if dd and dd.GetValue then
            local ok, v = Try(dd.GetValue, dd)
            if ok and type(v) == "number" and not Secret(v) and v > 0 then cat = v end
        end
        if not cat then
            local cats = S.Categories()
            cat = cats[1] and cats[1][1]
        end
        db.category = cat or 0
        db.activities = {}
        local add = _G.LFGBrowseFrame and LFGBrowseFrame.ActivityDropdown
        local sel = add and add.selectedValues
        if cat and type(sel) == "table" and not Secret(sel) then
            for _, id in ipairs(sel) do if type(id) == "number" and not Secret(id) then db.activities[#db.activities + 1] = id end end
        end
    end
end

-- quiet: ohne Meldung an die Anzeige (ab 0.5.3, der Aufrufer meldet selbst, siehe Window.ChangeCategory)
function S.SetCategory(id, quiet)
    local db = mod.db
    if not db or db.category == id then return end
    db.category = id
    db.activities = {}
    if not quiet then Notify("selection") end
end

function S.IsActivitySelected(id)
    for _, a in ipairs(mod.db.activities or {}) do if a == id then return true end end
    return false
end

function S.ToggleActivity(id)
    local acts = mod.db.activities
    for i, a in ipairs(acts) do
        if a == id then table.remove(acts, i); Notify("selection"); return end
    end
    acts[#acts + 1] = id
    Notify("selection")
end

-- ab 0.7.0 (Wunsch KarloDerBaer): Nach "Eintragen" stellt Warhorn die Suche auf den eigenen Eintrag, wie Blizzards
-- Auswahl "Eigener Eintrag" (LFGBrowseMixin:SearchActiveEntry): Kategorie und Aktivitaeten des Eintrags, nur die
-- der ersten Kategorie. Dazu der Reiter, in dem der Eintrag steht (allein Mitspieler, in der Gruppe Gruppen).
-- Warhorn sucht dabei nicht selbst: Blizzard sucht nach dem Eintragen schon nach dem eigenen Eintrag
-- (LFGParentFrame_SearchActiveEntry), die Ergebnisse kommen hier an. Eine Suche aus dem Ereignis wuerde blockiert.
function S.SelectOwn()
    local db = mod.db
    local api = C_LFGList
    if not (db and api) then return false end
    local ok, has = Try(api.HasActiveEntryInfo)
    if not ok or has ~= true then return false end
    local okI, info = Try(api.GetActiveEntryInfo)
    if not okI or type(info) ~= "table" or Secret(info) or type(info.activityIDs) ~= "table" or Secret(info.activityIDs) then return false end
    local cat, acts = nil, {}
    for _, id in ipairs(info.activityIDs) do
        if type(id) == "number" and not Secret(id) then
            local okA, a = Try(api.GetActivityInfoTable, id)
            local c = okA and type(a) == "table" and not Secret(a) and not Secret(a.categoryID) and a.categoryID or nil
            if type(c) == "number" then
                cat = cat or c
                if c == cat then acts[#acts + 1] = id end
            end
        end
    end
    if not cat then return false end
    db.category, db.activities = cat, acts
    db.tab = (IsInGroup and IsInGroup()) and "groups" or "players"
    Notify("own")
    return true
end

---------------------------------------------------------------------------
-- Suchen (nur aus Klick, Taste oder Chatbefehl)
---------------------------------------------------------------------------
function S.Search()
    if Peon.InCombat() then
        S.status = "combat"
        Notify("status")
        return false
    end
    if not (C_LFGList and type(C_LFGList.Search) == "function") then
        S.status = "error"
        Notify("status")
        return false
    end
    S.EnsureSelection()
    local db = mod.db
    local cat = db and db.category or 0
    if cat <= 0 then
        S.status = "error"
        Notify("status")
        return false
    end
    local acts = (#db.activities > 0) and db.activities or S.Activities(cat)
    S.inCall, S.blockedNow = true, false
    local ok, err = pcall(C_LFGList.Search, cat, 0, 0, nil, false, nil, acts)
    S.inCall = false
    if S.blockedNow then
        -- ab 0.5.3: Das Spiel hat den Aufruf blockiert (ADDON_ACTION_BLOCKED). Ohne das hier hinge "Suche laeuft".
        mod:Dbg("Suche blockiert")
        S.searching = false
        S.status = "blocked"
        Notify("status")
        return false
    end
    if not ok then
        mod:Dbg("Suche Fehler: " .. tostring(Secret(err) and "<geheim>" or err))
        S.status = "error"
        Notify("status")
        return false
    end
    S.searching = true
    S.status = nil
    mod:Dbg("Suche Kategorie " .. cat .. ", " .. #acts .. " Aktivitaeten")
    Notify("status")
    return true
end

---------------------------------------------------------------------------
-- Ergebnisse lesen
---------------------------------------------------------------------------
local function Num(e, v)
    if Secret(v) then e.secret = true return nil end
    return type(v) == "number" and v or nil
end
local function Str(e, v)
    if Secret(v) then e.secret = true return nil end
    return type(v) == "string" and v or nil
end
local function Bool(e, v)
    if Secret(v) then e.secret = true return nil end
    return v == true
end

local function ReadMember(e, p)
    if Secret(p) or type(p) ~= "table" then e.secret = true return nil end
    local m = {
        name = Str(e, p.name), class = Str(e, p.classFilename), className = Str(e, p.className),
        level = Num(e, p.level), role = Str(e, p.assignedRole), isLeader = Bool(e, p.isLeader), roles = {},
    }
    local r = p.lfgRoles
    if Secret(r) then
        e.secret = true
    elseif type(r) == "table" then
        m.roles.tank, m.roles.healer, m.roles.dps = Bool(e, r.tank), Bool(e, r.healer), Bool(e, r.dps)
    end
    return m
end

function S.Read(id)
    if Secret(id) or type(id) ~= "number" then return nil end
    local api = C_LFGList
    local ok, info = Try(api.GetSearchResultInfo, id)
    if not ok or type(info) ~= "table" or Secret(info) then return nil end
    local e = {
        id = id, members = {}, classes = {}, count = { TANK = 0, HEALER = 0, DAMAGER = 0 },
        free = { TANK = 0, HEALER = 0, DAMAGER = 0 }, activityIDs = {}, readAt = Now(), secret = false,
    }
    e.numMembers = Num(e, info.numMembers) or 0
    e.isSolo = e.numMembers == 1
    e.age = Num(e, info.age) or 0
    e.isDelisted = Bool(e, info.isDelisted)
    e.hasSelf = Bool(e, info.hasSelf)
    e.leaderName = Str(e, info.leaderName)
    e.comment = Str(e, info.comment)
    local acts = info.activityIDs
    if Secret(acts) then e.secret = true
    elseif type(acts) == "table" then
        for _, a in ipairs(acts) do
            local n = Num(e, a)
            if n then e.activityIDs[#e.activityIDs + 1] = n end
        end
    end
    local okC, c = Try(api.GetSearchResultMemberCounts, id)
    if okC and type(c) == "table" and not Secret(c) then
        for _, role in ipairs(S.ROLES) do
            e.count[role] = Num(e, c[role]) or 0
            e.free[role] = Num(e, c[role .. "_REMAINING"]) or 0
        end
    elseif okC then
        e.secret = true
    end
    for i = 1, math.min(e.numMembers, S.MAX_MEMBERS) do
        local okP, p = Try(api.GetSearchResultPlayerInfo, id, i)
        local m = okP and ReadMember(e, p) or nil
        if m then
            e.members[#e.members + 1] = m
            if m.class then e.classes[m.class] = (e.classes[m.class] or 0) + 1 end
            if m.level then
                e.levelMin = math.min(e.levelMin or m.level, m.level)
                e.levelMax = math.max(e.levelMax or m.level, m.level)
            end
            if m.isLeader then e.leader = m end
        end
    end
    e.leader = e.leader or e.members[1]
    if e.leader then
        e.leaderClass, e.leaderLevel = e.leader.class, e.leader.level
        e.leaderName = e.leaderName or e.leader.name
    end
    -- Rollen eines Einzelspielers: was er spielen moechte, sonst die zugewiesene Rolle
    if e.isSolo and e.members[1] then
        local m = e.members[1]
        e.playerRoles = { tank = m.roles.tank, healer = m.roles.healer, dps = m.roles.dps }
        if not (m.roles.tank or m.roles.healer or m.roles.dps) and m.role and S.ROLE_KEY[m.role] then
            e.playerRoles[S.ROLE_KEY[m.role]] = true
        end
    end
    -- Text der Aktivitaet: eine mit Namen, mehrere als Anzahl (Namen im Tooltip)
    if #e.activityIDs == 1 then
        e.activityText = S.ActivityName(e.activityIDs[1])
    elseif #e.activityIDs > 1 then
        e.activityText = L.ACT_SOME:format(#e.activityIDs)
    else
        e.activityText = "?"
    end
    return e
end

-- Alter jetzt (Alter beim Lesen plus die Zeit seitdem)
function S.Age(e)
    return (e.age or 0) + math.max(0, Now() - (e.readAt or Now()))
end

function S.ReadAll()
    local ok, total, ids = Try(C_LFGList and C_LFGList.GetSearchResults)
    local old = S.entries
    S.entries, S.list = {}, {}
    local first = S.lastSearch == nil
    if ok and type(ids) == "table" and not Secret(ids) then
        for _, id in ipairs(ids) do
            local e = S.Read(id)
            if e then
                e.isNew = not first and not old[id] and not S.seen[id]
                S.entries[id] = e
                S.list[#S.list + 1] = e
            end
        end
    end
    S.seen = {}
    for id in pairs(S.entries) do S.seen[id] = true end
    S.total = #S.list
end

---------------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------------
mod:RegisterEvent("LFG_LIST_SEARCH_RESULTS_RECEIVED", function()
    S.ReadAll()
    S.searching = false
    S.status = nil
    S.lastSearch = Now()
    mod:Dbg("Ergebnisse: " .. tostring(S.total))
    Notify("results")
end)

-- Kategorien kommen vom Server, kurz nach dem Anmelden kann die Liste noch leer sein (in 0.2.0 blieb die
-- Auswahl dann leer). Sobald das Spiel sie meldet, wird eine fehlende Auswahl nachgeholt.
mod:RegisterEvent("LFG_LIST_AVAILABILITY_UPDATE", function()
    local before = mod.db and mod.db.category
    S.EnsureSelection()
    if mod.db and mod.db.category ~= before then Notify("selection") end
end)

-- ab 0.5.3: Blockiert das Spiel die Suche, bleibt sie nicht haengen. Der Hinweis verweist auf den Knopf Suchen.
-- Meist kommt das Ereignis noch waehrend des Aufrufs (S.inCall), sonst gleich danach.
local function OnBlocked(event, addon)
    if Secret(addon) or addon ~= ADDON_NAME then return end
    if S.inCall then
        S.blockedNow = true
    elseif S.searching then
        S.searching = false
        S.status = "blocked"
        Notify("status")
    end
end
mod:RegisterEvent("ADDON_ACTION_BLOCKED", OnBlocked)
mod:RegisterEvent("ADDON_ACTION_FORBIDDEN", OnBlocked)

mod:RegisterEvent("LFG_LIST_SEARCH_FAILED", function(event, reason)
    S.searching = false
    S.status = "failed"
    mod:Dbg("Suche abgelehnt: " .. tostring(Secret(reason) and "<geheim>" or reason))
    Notify("status")
end)

mod:RegisterEvent("LFG_LIST_SEARCH_RESULT_UPDATED", function(event, id)
    if Secret(id) or not S.entries[id] then return end
    local old = S.entries[id]
    local e = S.Read(id)
    if not e then
        old.isDelisted = true
    else
        e.isNew = old.isNew
        S.entries[id] = e
        for i, x in ipairs(S.list) do if x == old then S.list[i] = e end end
    end
    Notify("update")
end)
