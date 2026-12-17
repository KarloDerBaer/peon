-- Peon_Profession - Cooldowns.lua
-- Ab 0.12.0 (Konzept docs/konzepte/profession/Peon_Profession_Cooldowns.md, KarloDerBaer 17.12.2026):
-- Abklingzeiten von Rezepten fuer alle eigenen Charaktere. Gespeichert fuer das ganze Konto:
--   cdRecipes[recipeID]    = { dur = Sekunden, day = true (endet zum Tageswechsel), prof = Beruf, out, name }
--   cds[Charakter][recipeID] = { ready = Uhrzeit (time(), 0 = bereit), seen = wann gelesen }
--   cdBell[Charakter .. "/" .. recipeID] = false   Glocke aus (Vorgabe an)
--   cdDone[Charakter .. "/" .. recipeID] = ready   schon gemeldet fuer diese Bereitschaft
-- Charakter ist der Schluessel aus Codex.Me() (Name-Regelsatz), wie bei den Rezepten im Codex.
-- Erkannt wird beim Lesen des Berufsfensters (Measure.ReadAll), nach dem Herstellen und beim Einloggen. Die Zeiten
-- des Spiels zaehlen ab dem Start des Rechners (GetTime), gespeichert wird die echte Uhrzeit.
--
-- Schnittstelle (Profession.lua): mod:Cooldown(recipeID), mod:CraftsUntil(recipeID, bis, nurIch)

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local CD = {}
ns.Cooldowns = CD

CD.TICK = 30          -- Sekunden zwischen zwei Blicken auf die gespeicherten Zeiten (keine Abfrage ans Spiel)
CD.GCD = 2            -- kuerzere Abklingzeiten sind die globale Abklingzeit nach dem Zaubern, keine des Rezepts
CD.AFTER_CAST = 0.5   -- Sekunden nach dem Herstellen, bis die Abklingzeit gelesen wird
CD.DAY = 86400

local function Num(v) return type(v) == "number" and v == v and not Peon.IsSecret(v) end
local function Str(v) return type(v) == "string" and v ~= "" and not Peon.IsSecret(v) end
local function TS() return rawget(_G, "C_TradeSkillUI") end
local function Tbl(t, k)
    local v = t[k]
    if type(v) ~= "table" then v = {}; t[k] = v end
    return v
end
local function DB(name) return Tbl(mod.db, name) end
local function Now() return time() end

function CD.Me() return ns.Codex and ns.Codex.Me() end

-- Name ohne Regelsatz ("Name-Regelsatz" -> "Name")
function CD.Short(who)
    if not Str(who) then return "?" end
    return who:match("^([^-]+)") or who
end

---------------------------------------------------------------------------
-- Lesen aus dem Spiel
---------------------------------------------------------------------------

-- Restzeit eines Rezepts in Sekunden (0 = bereit), dazu ob sie zum Tageswechsel endet. nil = das Spiel sagt nichts.
-- Erst C_TradeSkillUI.GetRecipeCooldown (Berufsfenster), sonst die Abklingzeit des Zaubers (Rezeptnummer = Zauber).
function CD.Remaining(id)
    local ts = TS()
    if ts and ts.GetRecipeCooldown then
        local ok, cd, isDay = pcall(ts.GetRecipeCooldown, id)
        if ok and Num(cd) then return math.max(0, cd), isDay == true end
    end
    local start, dur
    local CS = rawget(_G, "C_Spell")
    if CS and CS.GetSpellCooldown then
        local ok, info = pcall(CS.GetSpellCooldown, id)
        if ok and type(info) == "table" then start, dur = info.startTime, info.duration end
    end
    if start == nil then
        local GSC = rawget(_G, "GetSpellCooldown")
        if type(GSC) == "function" then
            local ok, s, d = pcall(GSC, id)
            if ok then start, dur = s, d end
        end
    end
    if not (Num(start) and Num(dur)) then return nil end
    if dur <= CD.GCD or start <= 0 then return 0, false end
    local now = GetTime and GetTime() or 0
    return math.max(0, start + dur - now), false
end

-- volle Dauer der Abklingzeit in Sekunden (nil = unbekannt)
function CD.BaseDuration(id)
    for _, f in ipairs({ rawget(_G, "GetSpellBaseCooldown"), rawget(_G, "C_Spell") and rawget(_G, "C_Spell").GetSpellBaseCooldown }) do
        if type(f) == "function" then
            local ok, ms = pcall(f, id)
            if ok and Num(ms) and ms > CD.GCD * 1000 then return math.floor(ms / 1000 + 0.5) end
        end
    end
    return nil
end

-- Ergebnis fuer einen Charakter und ein Rezept speichern. rem = Restzeit (0 = bereit)
function CD.Store(who, id, rem)
    if not (Str(who) and Num(id) and Num(rem)) then return end
    local e = Tbl(Tbl(DB("cds"), who), id)
    e.ready = rem > 0 and math.floor(Now() + rem + 0.5) or 0
    e.seen = Now()
end

-- Beim Lesen des Berufsfensters (Measure.ReadAll): Rezepte mit Abklingzeit erkennen und ihre Zeiten merken.
-- key = Beruf, list = { [recipeID] = Rezept }. Rueckgabe: Zahl der Rezepte mit Abklingzeit
function CD.Scan(key, list)
    local me = CD.Me()
    if not (me and type(list) == "table") then return 0 end
    local recs, n = DB("cdRecipes"), 0
    for id, rec in pairs(list) do
        if Num(id) then
            local rem, isDay = CD.Remaining(id)
            local base = CD.BaseDuration(id)
            local info = recs[id]
            if info or base or isDay or (rem and rem > CD.GCD) then
                info = info or {}
                recs[id] = info
                info.prof = key
                info.out = type(rec) == "table" and rec.out or info.out
                info.name = type(rec) == "table" and rec.name or info.name or ns.SpellName(id)
                if base then info.dur = base end
                if isDay then info.day = true; info.dur = info.dur or CD.DAY end
                if rem then CD.Store(me, id, rem) end
                n = n + 1
            end
        end
    end
    CD.Changed()
    return n
end

-- Rezepte mit Abklingzeit, die der eingeloggte Charakter kann
function CD.Mine()
    local out = {}
    for id, info in pairs(DB("cdRecipes")) do
        local known = type(info) == "table" and mod.db.known and mod.db.known[info.prof]
        if type(known) == "table" and known[id] then out[#out + 1] = id end
    end
    return out
end

-- Abklingzeiten des eingeloggten Charakters neu lesen (nach dem Herstellen und beim Einloggen)
function CD.ReadMine()
    local me = CD.Me()
    if not me then return 0 end
    local n = 0
    for _, id in ipairs(CD.Mine()) do
        local rem, isDay = CD.Remaining(id)
        if rem then
            local info = DB("cdRecipes")[id]
            if not info.dur then
                info.dur = CD.BaseDuration(id) or (isDay and CD.DAY) or (rem > CD.GCD and math.floor(rem + 0.5)) or nil
            end
            if isDay then info.day = true end
            CD.Store(me, id, rem)
            n = n + 1
        end
    end
    CD.Changed()
    return n
end

-- Herstellen: bei einem Rezept mit Abklingzeit kurz danach alle des Charakters lesen (geteilte Abklingzeiten).
-- Ein erlerntes Rezept, das noch nicht als "mit Abklingzeit" bekannt ist, wird dabei einmal geprueft.
function CD.OnCast(unit, spellID)
    if unit ~= "player" or not Num(spellID) then return end
    local recs = DB("cdRecipes")
    local isRecipe = recs[spellID] ~= nil
    local prof
    if not isRecipe then
        for key, list in pairs(mod.db.known or {}) do
            if type(list) == "table" and list[spellID] then prof = key end
        end
        if not prof then return end
    end
    local function Run()
        if not isRecipe then
            local rem = CD.Remaining(spellID)
            local base = CD.BaseDuration(spellID)
            if not (base or (rem and rem > CD.GCD)) then return end
            local rec = mod.db.known[prof][spellID]
            recs[spellID] = { prof = prof, out = type(rec) == "table" and rec.out or nil,
                              name = type(rec) == "table" and rec.name or ns.SpellName(spellID),
                              dur = base or math.floor(rem + 0.5) }
        end
        mod:Call("Abklingzeiten", CD.ReadMine)
    end
    if C_Timer and C_Timer.After then C_Timer.After(CD.AFTER_CAST, Run) else Run() end
end

---------------------------------------------------------------------------
-- Rechnen
---------------------------------------------------------------------------

-- Charaktere, die ein Rezept koennen (Codex), dazu alle mit gespeicherter Zeit
function CD.Chars(id)
    local info = DB("cdRecipes")[id]
    local set = {}
    local rec = info and DB("recipes")[info.prof] and DB("recipes")[info.prof][id]
    if type(rec) == "table" and type(rec.by) == "table" then for who in pairs(rec.by) do set[who] = true end end
    for who, list in pairs(DB("cds")) do
        if type(list) == "table" and list[id] then set[who] = true end
    end
    local me = CD.Me()
    local known = info and mod.db.known and mod.db.known[info.prof]
    if me and type(known) == "table" and known[id] then set[me] = true end
    local out = {}
    for who in pairs(set) do out[#out + 1] = who end
    table.sort(out)
    return out
end

-- { dur, day, prof, name, out, chars = { { who, name, ready, known, me } } } oder nil ohne Abklingzeit
function CD.Info(id)
    id = tonumber(id)
    local info = id and DB("cdRecipes")[id]
    if type(info) ~= "table" then return nil end
    local me = CD.Me()
    local chars = {}
    for _, who in ipairs(CD.Chars(id)) do
        local e = DB("cds")[who] and DB("cds")[who][id]
        chars[#chars + 1] = { who = who, name = CD.Short(who), me = who == me,
                              known = type(e) == "table" and Num(e.ready), ready = type(e) == "table" and Num(e.ready) and e.ready or 0 }
    end
    return { dur = info.dur, day = info.day, prof = info.prof, name = info.name, out = info.out, chars = chars }
end

-- Wie oft laesst sich ein Rezept bis zur Uhrzeit bis herstellen? bis = nil: ohne Grenze (Rueckgabe nil).
-- onlyMe = nur der eingeloggte Charakter. Rueckgabe: Anzahl (nil = ohne Grenze), je Charakter { who, name, n, ready },
-- naechste Bereitschaft nach jetzt (Uhrzeit oder nil)
function CD.CraftsUntil(id, bis, onlyMe)
    local info = CD.Info(id)
    if not info then return nil end
    local now = Now()
    local dur = Num(info.dur) and info.dur > 0 and info.dur or (info.day and CD.DAY) or nil
    local total, list, nextReady = 0, {}, nil
    for _, c in ipairs(info.chars) do
        if not onlyMe or c.me then
            local r = math.max(c.ready or 0, now)
            if r > now and (not nextReady or r < nextReady) then nextReady = r end
            local n
            if bis == nil then n = nil
            elseif r > bis then n = 0
            elseif dur then n = 1 + math.floor((bis - r) / dur)
            else n = 1 end
            list[#list + 1] = { who = c.who, name = c.name, n = n, ready = c.ready, known = c.known }
            if n then total = total + n end
        end
    end
    if bis == nil then return nil, list, nextReady end
    return total, list, nextReady
end

---------------------------------------------------------------------------
-- Texte
---------------------------------------------------------------------------

-- "bereit", "in 38 Min.", "um 15:40", "morgen 09:15", "18.12. 09:15", "unbekannt"
function CD.When(ready, known)
    if known == false then return L.CD_UNKNOWN end
    local now = Now()
    if not Num(ready) or ready <= now then return L.CD_READY end
    local rem = ready - now
    if rem < 3600 then return L.CD_IN_MIN:format(math.max(1, math.ceil(rem / 60))) end
    local d0, d1 = date("*t", now), date("*t", ready)
    local hm = date("%H:%M", ready)
    if d0.year == d1.year and d0.yday == d1.yday then return L.CD_AT:format(hm) end
    if d0.year == d1.year and d1.yday == d0.yday + 1 then return L.CD_TOMORROW:format(hm) end
    return date("%d.%m. ", ready) .. hm
end

-- Dauer: "1 Std.", "30 Min.", "1 Tag", "Tageswechsel"
function CD.DurText(dur, day)
    if day then return L.CD_DAY_RESET end
    if not Num(dur) then return "?" end
    if dur >= CD.DAY and dur % CD.DAY == 0 then return L.CD_DAYS:format(dur / CD.DAY) end
    if dur >= 3600 then
        local h, m = math.floor(dur / 3600), math.floor((dur % 3600) / 60)
        return m > 0 and L.CD_HOURS_MIN:format(h, m) or L.CD_HOURS:format(h)
    end
    return L.CD_MIN:format(math.max(1, math.floor(dur / 60 + 0.5)))
end

---------------------------------------------------------------------------
-- Meldung, wenn ein Rezept wieder bereit ist
---------------------------------------------------------------------------

function CD.BellKey(who, id) return tostring(who) .. "/" .. tostring(id) end
function CD.BellOn(who, id) return DB("cdBell")[CD.BellKey(who, id)] ~= false end
function CD.SetBell(who, id, on)
    if on then DB("cdBell")[CD.BellKey(who, id)] = nil else DB("cdBell")[CD.BellKey(who, id)] = false end
    CD.Changed()
end

-- Was ist seit der letzten Meldung bereit geworden? { { who, id, name, prof } }. Markiert sie als gemeldet.
function CD.Due()
    local now, me, out = Now(), CD.Me(), {}
    local done, recs = DB("cdDone"), DB("cdRecipes")
    for who, list in pairs(DB("cds")) do
        if type(list) == "table" then
            for id, e in pairs(list) do
                if type(e) == "table" and Num(e.ready) and e.ready > 0 and e.ready <= now and recs[id] then
                    local k = CD.BellKey(who, id)
                    if done[k] ~= e.ready then
                        done[k] = e.ready
                        local mine = who == me
                        if mod.db.cdWarn ~= false and (mine or mod.db.cdWarnAlts ~= false) and CD.BellOn(who, id) then
                            out[#out + 1] = { who = who, id = id, name = recs[id].name or ns.SpellName(id) or ("#" .. id), prof = recs[id].prof }
                        end
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.who .. a.name < b.who .. b.name end)
    return out
end

function CD.Sound()
    if not PlaySound then return end
    local key = mod.db.stepSoundKey or "ready"
    for _, s in ipairs(ns.Measure and ns.Measure.SOUNDS or {}) do
        if s.key == key then pcall(PlaySound, (SOUNDKIT and SOUNDKIT[s.kit]) or s.id, "Master"); return end
    end
end

function CD.Center(text)
    if mod.db.cdCenter ~= true then return end
    local RN, RW = rawget(_G, "RaidNotice_AddMessage"), rawget(_G, "RaidWarningFrame")
    if type(RN) == "function" and RW then
        local info = rawget(_G, "ChatTypeInfo") and ChatTypeInfo["RAID_WARNING"]
        if pcall(RN, RW, text, info or { r = 1, g = 0.82, b = 0 }) then return end
    end
    local UE = rawget(_G, "UIErrorsFrame")
    if UE and UE.AddMessage then pcall(UE.AddMessage, UE, text, 1, 0.82, 0) end
end

-- Meldung fuer alles, was bereit wurde. summary = beim Einloggen mehrere zusammenfassen
function CD.Check(summary)
    local due = CD.Due()
    if #due == 0 then return 0 end
    local function Line(d) return L.CD_DUE:format(d.name, CD.Short(d.who), ns.ProfName(d.prof) or "?") end
    if summary and #due > 1 then
        mod:Print(L.CD_MANY:format(#due))
    else
        for _, d in ipairs(due) do mod:Print(Line(d)) end
    end
    CD.Sound()
    CD.Center(#due > 1 and L.CD_MANY:format(#due) or Line(due[1]))
    CD.Changed()
    return #due
end

function CD.Changed()
    if ns.Window and ns.Window.IsOpen and ns.Window.IsOpen() and ns.Window.current == "cooldowns" then ns.Window.Refresh() end
end

function CD.Init()
    pcall(mod.RegisterEvent, mod, "UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID) CD.OnCast(unit, spellID) end)
    local function Start()
        mod:Call("Abklingzeiten", CD.ReadMine)
        mod:Call("Abklingzeiten", CD.Check, true)
        if C_Timer and C_Timer.NewTicker then
            CD.ticker = C_Timer.NewTicker(CD.TICK, function() mod:Call("Abklingzeiten", CD.Check, false) end)
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(3, Start) else Start() end
end

-- /prof vergessen: Zeiten dieses Charakters herausnehmen
function CD.ForgetMe()
    local me = CD.Me()
    if me then DB("cds")[me] = nil end
end

---------------------------------------------------------------------------
-- Reiter Abklingzeiten im Fenster (Window.lua): je Rezept und Charakter eine Zeile, bereite oben
---------------------------------------------------------------------------
local GREY, GREEN = "|cff999999", "|cff8ccf4d"

function CD.Build(c)
    local U, W = Peon.UI, ns.Window
    local p = U.Panel(c, "list", true)
    p:SetPoint("TOPLEFT", c, "TOPLEFT", W.x0, -U.TOP)
    p:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -U.EDGE - 1, U.BOTTOM)
    CD.table = U.Table(p, {
        icon = true, sortKey = "when", empty = L.CD_EMPTY,
        columns = {
            { key = "rname", title = L.CD_COL_RECIPE },
            { key = "cname", title = L.CD_COL_CHAR, width = 110 },
            { key = "pname", title = L.CD_COL_PROF, width = 110 },
            { key = "durT", title = L.CD_COL_DUR, width = 100, align = "RIGHT", sort = function(i) return i.dur or 0 end },
            { key = "when", title = L.CD_COL_READY, width = 110, align = "RIGHT", sort = function(i) return i.sort end,
              format = function(_, i) return i.whenT end },
            { key = "bell", title = L.CD_COL_BELL, width = 70, align = "CENTER", nosort = true,
              format = function(v) return v and L.CD_BELL_ON or (GREY .. L.CD_BELL_OFF .. "|r") end,
              button = function(i) return i.bell and L.CD_BELL_ON or L.CD_BELL_OFF end,   -- Knopf ab Kern-API 32
              onButton = function(i) mod:Call("Abklingzeiten", CD.SetBell, i.who, i.id, not i.bell) end },
        },
        onEnter = function(row, i)
            if not (GameTooltip and i) then return end
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            if i.out and GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, i.out)
            else GameTooltip:SetText(i.rname or "?", 1, 0.82, 0) end
            GameTooltip:AddLine(L.CD_TIP_BELL, 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
        end,
    })
end

-- Zeilen: { id, who, rname, cname, pname, dur, durT, whenT, sort, bell, out, icon }
function CD.Rows()
    local rows, now = {}, Now()
    for id, info in pairs(DB("cdRecipes")) do
        local ci = CD.Info(id)
        for _, c in ipairs(ci and ci.chars or {}) do
            local ready = c.known and (c.ready or 0) or nil
            local isReady = c.known and ready <= now
            local whenT = CD.When(ready, c.known)
            if isReady then whenT = GREEN .. whenT .. "|r" elseif not c.known then whenT = GREY .. whenT .. "|r" end
            rows[#rows + 1] = {
                id = id, who = c.who, out = info.out,
                rname = info.name or ns.SpellName(id) or ("#" .. tostring(id)),
                cname = c.me and (GREEN .. c.name .. "|r") or c.name,
                pname = ns.ProfName(info.prof),
                dur = info.dur, durT = CD.DurText(info.dur, info.day),
                whenT = whenT, sort = isReady and 0 or (ready or now + 10 * CD.DAY),
                bell = CD.BellOn(c.who, id),
                icon = info.out and ns.ItemIcon(info.out) or ns.SpellIcon(id),
            }
        end
    end
    return rows
end

function CD.Fill()
    local W = ns.Window
    if W.title then W.title:SetText(L.TAB_CD) end
    if W.progress then W.progress:Set(0, "") end
    local rows = CD.Rows()
    if CD.table then CD.table:SetData(rows) end
    local ready = 0
    for _, r in ipairs(rows) do if r.sort == 0 then ready = ready + 1 end end
    local how = mod.db.cdWarn == false and L.CD_STATUS_OFF or (mod.db.cdCenter and L.CD_STATUS_CENTER or L.CD_STATUS_ON)
    if W.status and W.status.SetText then W.status:SetText(L.CD_STATUS:format(#rows, ready, how)) end
    if W.status and W.status.money then W.status.money:SetAmount(0) end
    return rows
end

---------------------------------------------------------------------------
-- /prof pruefen: was das Spiel zu Abklingzeiten sagt
---------------------------------------------------------------------------
function CD.ProbeLines()
    local out = {}
    local ts, CS = TS(), rawget(_G, "C_Spell")
    out[#out + 1] = ("Abklingzeit: GetRecipeCooldown %s, C_Spell.GetSpellCooldown %s, GetSpellCooldown %s, GetSpellBaseCooldown %s")
        :format(ts and ts.GetRecipeCooldown and "da" or "fehlt", CS and CS.GetSpellCooldown and "da" or "fehlt",
            type(rawget(_G, "GetSpellCooldown")) == "function" and "da" or "fehlt",
            type(rawget(_G, "GetSpellBaseCooldown")) == "function" and "da" or "fehlt")
    local n = 0
    for id, info in pairs(DB("cdRecipes")) do
        n = n + 1
        if n <= 8 then
            local rem, isDay = CD.Remaining(id)
            local raw = "-"
            if ts and ts.GetRecipeCooldown then
                local ok, a, b, c, d = pcall(ts.GetRecipeCooldown, id)
                raw = ok and (tostring(a) .. "/" .. tostring(b) .. "/" .. tostring(c) .. "/" .. tostring(d)) or "Fehler"
            end
            out[#out + 1] = ("  %s (%s): Rest %s, Tag %s, Dauer %s, Basis %s, roh %s"):format(tostring(info.name), tostring(id),
                tostring(rem), tostring(isDay), tostring(info.dur), tostring(CD.BaseDuration(id)), raw)
        end
    end
    out[#out + 1] = ("Abklingzeit: %d Rezepte bekannt, %d beim eingeloggten Charakter"):format(n, #CD.Mine())
    return out
end
