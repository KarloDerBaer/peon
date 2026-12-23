-- Peon_Broker - Radar.lua
-- Neuaufbau N6 (ab 0.64, Konzept Peon_Broker_Neuaufbau.md, Abschnitte 4.4 und 6.1): Radar in der Grundform.
--   Seite Radar: schlanke Liste der Chancen (Gegenstand, Gewinn, Art, Risiko, Stand). Ein Klick oeffnet die Chance
--     auf der Seite Fokus (Focus.lua), dort stehen alle Angaben und der Kaufknopf.
--   Arten: "Haendler" (Angebote unter dem Haendlerpreis, sicherer Gewinn) und ab 0.65 (H1) "Aufkauf" (Massenware bis
--     zu einer Preisstufe kaufen, zum Preis der naechsten Stufe einstellen, Buyout.lua).
--   Chancen kommen aus der Datenbank (Komplettscan, Stand vom Manager, gespeicherte Live-Ergebnisse). Von selbst
--     wird nichts live nachgeprueft, jede Zeile zeigt das Alter ihres Stands.
--   Radar-Scan (Knopf, nur solange die Seite Radar offen ist): prueft reihum die gezeigten Chancen live.
--     Was weg ist, wird grau mit Grund und verschwindet nach R.GONE_TIME Sekunden.
--   Fokus: genau ein Gegenstand wird regelmaessig neu abgefragt (R.SetFocus), solange die Seite Fokus offen ist.
--   Kaufen (R.BuyStep): Massenware erst Preis vom Spiel, dann bestaetigen. Einzelgegenstaende je Klick eine Auktion.
-- Der Kern (Treffer rechnen, Abfragen, Kaufen) stammt aus dem Radar 0.14 bis 0.57.
-- Ab 0.105 (KarloDerBaer 19.11.2026) hat das Radar keine eigene Seite mehr. Seine Treffer stehen mit den Chancen des
-- Managers in einer Liste im Reiter Chancen (Chances.lua), dort sind auch Scan-Knopf und Einstellungen. R.Shown()
-- heisst deshalb: der Reiter Chancen ist zu sehen.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod
local W = ns.Window

local R = {}
ns.Radar = R

R.INTERVAL  = 0.65   -- Sekunden zwischen zwei Abfragen (~92 pro Minute, Grenze des Spiels: 100)
R.TICK      = 0.1    -- Sekunden: so oft nachsehen, ob die naechste Abfrage raus kann (ab 0.15)
R.SKIP_AFTER = 2     -- Gegenstand nach so vielen Abfragen ohne Antwort in Folge fuer diese Sitzung auslassen
R.WAIT      = 1      -- Sekunden: so lange auf eine Antwort warten (Antworten kommen nach ~0,2 s; ab 0.14.5 1 statt 2)
R.RECHECK   = 15     -- Sekunden: Treffer spaetestens so oft nachpruefen
R.FRESH     = 10     -- Sekunden: so alt darf die Pruefung vor einem Kauf sein (Einzelgegenstand)
R.NEW_TIME  = 60     -- Sekunden: so lange gilt ein Treffer als "neu" (gruen)
-- Abstand der Abfragen im Fokus in Sekunden. Ab 0.70 aus focusRate (Abfragen je Minute, 2 bis 90, Vorgabe 12).
function R.FocusEvery() return 60 / math.max(1, tonumber(mod.db.focusRate) or 12) end
function R.PriceTol() return (tonumber(mod.db.focusPriceTol) or 1) / 100 end
R.PRICE_TOL = 0.01   -- ab 0.66: Gesamtpreis des Spiels mehr als 1 % ueber dem erwarteten -> Warnung vor dem zweiten Klick
-- Arten im Radar (N6 nur Haendler, ab 0.65 dazu Aufkauf, ab 0.71 je Art abschaltbar: radarVendorOn, radarBuyoutOn)
R.KIND_ON = setmetatable({}, { __index = function(_, k)
    if k == "vendor" then return mod.db.radarVendorOn ~= false end
    if k == "buyout" then return mod.db.radarBuyoutOn ~= false end
    if k == "spec" then return true end   -- ab 0.93: Kandidaten vom Peon Manager (Spec.lua), ab 0.96 im Reiter Chancen
    return nil
end })
R.GONE_TIME = 30     -- Sekunden: so lange bleibt ein weggefallener Treffer grau mit Grund in der Liste (ab 0.20)
R.LOG_MAX   = 200    -- so viele weggefallene Treffer merkt sich das Radar-Protokoll (PeonBrokerDB.radarLog)
R.CONFIRM_AFTER = 3  -- Sekunden: "keine Angebote" nach so langer Zeit nochmal pruefen, erst dann weg (ab 0.20.1)
R.DOT = "Interface\\AddOns\\Peon_Broker\\Media\\dot_new"   -- Punkt vor neuen Treffern (ab 0.19, eigene Datei)
-- Warnton bei neuen Treffern (ab 0.19 waehlbar; wie Peon_Fishing, Kanal "Master")
R.SOUNDS = {
    { key = "raid",  kit = "RAID_WARNING",          id = 8959 },
    { key = "ready", kit = "READY_CHECK",           id = 8960 },
    { key = "alarm", kit = "ALARM_CLOCK_WARNING_3", id = 12889 },
    { key = "tell",  kit = "TELL_MESSAGE",          id = 3081 },
    -- ab 0.111 mehr Auswahl (Wunsch KarloDerBaer). Name aus SOUNDKIT, sonst die Nummer.
    { key = "coin",    kit = "LOOT_WINDOW_COIN_SOUND",  id = 120 },
    { key = "levelup", kit = "LEVEL_UP",                id = 888 },
    { key = "queue",   kit = "PVP_THROUGH_QUEUE",       id = 8459 },
    { key = "ping",    kit = "MAP_PING",                id = 3175 },
    { key = "boss",    kit = "RAID_BOSS_EMOTE_WARNING", id = 12197 },
    { key = "auction", kit = "AUCTION_WINDOW_OPEN",     id = 5274 },
}

-- Auswahl fuer Einstellungen und Optionen: { { Schluessel, Text }, ... }
function R.SoundChoices()
    local out = {}
    for _, s in ipairs(R.SOUNDS) do out[#out + 1] = { s.key, L["SOUND_" .. s.key:upper()] or s.key } end
    return out
end

local GREY, ORANGE, GREEN, RED, GOLD = "|cff999999", "|cffff9933", "|cff60e060", "|cffff5555", "|cffffd100"
local function Money(v) return ns.Tooltip.Money(v) end
local function AHApi() return rawget(_G, "C_AuctionHouse") end
local function AHOpen() return ns.Scan.ahOpen and AHApi() ~= nil end
local function Num(v) return type(v) == "number" and not Peon.IsSecret(v) end
local function Now() return GetTime and GetTime() or time() end

R.entries = {}    -- [Schluessel] = Treffer
R.misses = {}     -- [Schluessel] = Abfragen ohne Antwort in Folge (diese Sitzung)
R.skip = {}       -- [Schluessel] = true: in dieser Sitzung auslassen
R.gone = {}       -- [Schluessel] = weggefallener Treffer (grau, mit Grund; ab 0.20)
-- Zaehler fuer die Anzeige und zur Fehlersuche (auch in PeonBrokerDB.radarStats, nach /reload lesbar)
local function NewStats()
    return { sent = 0, gameSent = 0, answered = 0, ansTime = 0, timeouts = 0, notReady = 0, dropped = 0, queued = 0, errors = 0,
             cached = 0, waitReady = 0, skipped = 0, t0 = Now(), lastTimeouts = {}, timeoutLog = {}, log = {} }
end
R.stats = NewStats()

---------------------------------------------------------------------------
-- Treffer
---------------------------------------------------------------------------
local function Cost(rows, limit)
    local _, cost = ns.Data.BelowLimit(rows, limit)
    return cost
end

-- Treffer aus Preisstufen bauen (Scan oder live); nil, wenn kein Schnaeppchen (mehr)
function R.Evaluate(key, rows, live, commodity)
    local D = ns.Data
    local market = D.Market()
    local e = market and market.items[key]
    local hp = ns.VendorPrice(D.ItemID(key))
    -- ab 0.65: aus D.Deal nur noch die Art Haendler (die alte Art "unter dem ueblichen Preis" entfaellt), dazu der
    -- Aufkauf. Je Gegenstand zaehlt die Chance mit dem hoeheren Gewinn.
    local deal = R.KIND_ON.vendor and D.Deal(e, rows, hp, R.VendorOnly(), D.Day(), key) or nil
    local bo = R.KIND_ON.buyout and ns.Buyout and ns.Buyout.Find(e, rows, key, R.Budget(), commodity) or nil
    if bo and (not deal or bo.gain > deal.gain) then deal = bo end
    -- ab 0.93: Spekulation vom Peon Manager (Spec.lua), live geprueft wie jede andere Art
    local sp = R.KIND_ON.spec and ns.Spec and ns.Spec.Find(e, rows, key) or nil
    if sp and (not deal or sp.gain > deal.gain) then deal = sp end
    if not deal then return nil end
    deal.key = key
    deal.name = (type(e) == "table" and e.nm) or D.ItemName(key, e)
    deal.quality = type(e) == "table" and e.ql or nil
    -- ab 0.57: Name noch nicht im Spiel geladen: Nummer zeigen, Daten anfordern, Name kommt mit GET_ITEM_INFO_RECEIVED
    if not deal.name then
        deal.name, deal.noName = tostring(key), true
        R.RequestName(D.ItemID(key))
    end
    deal.icon = ns.Buy.Icon(D.ItemID(key))
    deal.scans = type(e) == "table" and D.ScanCount(e, tonumber(mod.db.dealDays) or 7) or 0
    deal.cost = D.CostOf(rows, deal.qty)
    deal.rows = rows
    deal.live = live
    deal.commodity = commodity
    if commodity == nil then deal.commodity = D.IsCommodity(key) end
    if deal.commodity then
        -- Stapel (ab 0.17): Stapelgroesse des Spiels, hoechstens die Menge des Schnaeppchens
        local stack = select(8, ns.GetItemInfo(D.ItemID(key)))
        stack = (type(stack) == "number" and stack > 1) and stack or 20
        deal.stackQty = math.min(stack, deal.qty)
        if deal.stackQty > 1 then deal.stackGain = math.floor(deal.net * deal.stackQty - D.CostOf(rows, deal.stackQty)) end
    else
        for _, r in ipairs(rows) do
            if r.price <= deal.limit and r.ids and r.ids[1] then deal.auctionID, deal.price = r.ids[1], r.price; break end
        end
    end
    return deal
end

-- Einstellungen fuer D.Deal nur mit der Art Haendler (ab 0.65)
function R.VendorOnly()
    if not R.vendorDb then
        R.vendorDb = setmetatable({ radarKind = "vendor" }, { __index = function(_, k) return mod.db[k] end })
    end
    return R.vendorDb
end

-- Beim Oeffnen: Treffer aus der Datenbank (Scan und gespeicherte Live-Ergebnisse), hoechstens radarMaxAge Min. alt
function R.MaxAge()
    local m = tonumber(mod.db.radarMaxAge) or 60
    if m <= 0 then return nil end
    return m * 60
end

function R.LoadFromScan()
    local keep, before = {}, R.entries
    -- live gepruefte Treffer bleiben so lange wie die Treffer aus der Datenbank (ab 0.20; vorher nur 5 Min.)
    local keepAge = R.MaxAge() or math.huge
    for key, d in pairs(R.entries) do
        if d.live and d.checked and Now() - d.checked <= keepAge then keep[key] = d end
    end
    R.entries = keep
    local D, db = ns.Data, mod.db
    local market = D.Market()
    R.loaded = { market = market, scan = market and market.lastScan, age = R.MaxAge(), t = Now() }   -- ab 0.56: fuer R.LoadIfStale
    if not market then return end
    local maxAge = R.MaxAge()
    local now = time()
    for key, e in pairs(market.items) do
        -- ab 0.28: Varianten (Ausruestung mit Zusatz) nur mit gelerntem Suchschluessel, sonst waeren sie nicht pruefbar
        if not R.entries[key] and type(e) == "table" and e.lv and not e.gone and e.m and ns.Buy.KnownKey(key) then
            local seen = D.Seen(e)
            if seen and (not maxAge or now - seen <= maxAge) then
                local hp = ns.VendorPrice(D.ItemID(key))
                -- Vorauswahl: unter dem Haendlerpreis (genaue Pruefung in D.Deal) oder Massenware mit mehreren
                -- Preisstufen (Aufkauf, ab 0.65)
                if (hp and e.m < hp) or (ns.Buyout and ns.Buyout.Candidate(e, key)) then
                    local d = R.Evaluate(key, D.ParseLevels(e.lv), false, nil)
                    if d and R.KIND_ON[d.kind] then d.checked = nil; d.seenT = seen; R.entries[key] = d end
                end
            end
        end
    end
    -- ab 0.93: Spekulation vom Peon Manager. Ohne eigene Preisstufen mit den Werten des Managers, bis Erneuern live prueft
    if R.KIND_ON.spec and ns.Spec then
        for key, x in pairs(ns.Spec.All()) do
            if not R.entries[key] and ns.Spec.FIND[x.mk] and ns.Buy.KnownKey(key) then
                local e = market.items[key]
                local d = type(e) == "table" and type(e.lv) == "string" and not e.gone and R.Evaluate(key, D.ParseLevels(e.lv), false, nil) or nil
                if not d or d.kind ~= "spec" then
                    d = ns.Spec.FromManager(key, x)
                    d.key = key
                    d.name = (type(e) == "table" and e.nm) or D.ItemName(key, e)
                    d.quality = type(e) == "table" and e.ql or nil
                    if not d.name then d.name, d.noName = tostring(key), true; R.RequestName(D.ItemID(key)) end
                    d.icon = ns.Buy.Icon(D.ItemID(key))
                    d.commodity = false
                end
                d.checked = nil; d.seenT = x.t
                R.entries[key] = d
            end
        end
    end
    -- was vorher in der Liste stand und jetzt fehlt: grau mit Grund (ab 0.20)
    for key, old in pairs(before) do
        if not R.entries[key] then R.MarkGone(old, L.RADAR_GONE_RELOAD) end
    end
end

---------------------------------------------------------------------------
-- Weggefallene Treffer (ab 0.20, Wunsch von KarloDerBaer 02.10.2026): nicht mehr stillschweigend entfernen,
-- sondern R.GONE_TIME Sek. grau mit Grund zeigen und im Radar-Protokoll (PeonBrokerDB.radarLog) vermerken.
---------------------------------------------------------------------------
function R.Log(key, name, why, extra)
    if not mod:IsDebug() then return end   -- ab 0.28 nur mit /broker debug
    local acc = mod.acc
    if type(acc.radarLog) ~= "table" then acc.radarLog = {} end
    local log = acc.radarLog
    log[#log + 1] = { t = time(), key = key, name = name, why = why, extra = extra }
    while #log > R.LOG_MAX do table.remove(log, 1) end
end

function R.MarkGone(old, why, extra)
    if type(old) ~= "table" or old.key == nil then return end
    local g = {}
    for k, v in pairs(old) do g[k] = v end
    g.gone, g.goneWhy, g.goneUntil, g.flashUntil, g.newUntil = true, why, Now() + R.GONE_TIME, nil, nil
    R.gone[old.key] = g
    R.Log(old.key, old.name, why, extra)
    mod:Dbg(("Radar: weg %s - %s %s"):format(tostring(old.key), tostring(why), tostring(extra or "")))
end

-- Grund, warum ein Treffer nach einer Live-Pruefung kein Schnaeppchen mehr ist
function R.GoneReason(old, rows)
    local lv = ns.Data.Available(rows or {})
    if #lv == 0 then return L.RADAR_GONE_EMPTY end
    local cheapest = lv[1].price
    if old.kind == "vendor" then
        if cheapest >= (old.ref or 0) then return L.RADAR_GONE_SOLD:format(Money(cheapest)) end
        return L.RADAR_GONE_SMALL
    end
    if old.limit and cheapest > old.limit then return L.RADAR_GONE_SOLD:format(Money(cheapest)) end
    return L.RADAR_GONE_MARGIN
end

-- Gold des Charakters; kann ich mir mindestens ein Stueck leisten? (ab 0.17)
function R.Money()
    local ok, m = pcall(GetMoney)
    if ok and Num(m) then return m end
    return nil
end

-- Gold, das der Radar ausgeben darf: Gold minus Goldreserve (ab 0.19); nil = unbekannt (dann ohne Grenze)
function R.Budget(money)
    money = money or R.Money()
    if not money then return nil end
    -- ab 0.140: Haken vor der Goldreserve (radarReserveOn), aus = keine Reserve
    local reserve = mod.db.radarReserveOn ~= false and (tonumber(mod.db.radarReserve) or 0) * 10000 or 0
    return math.max(0, money - reserve)
end

-- So viele Stueck des Schnaeppchens bekomme ich fuer budget (guenstigste zuerst)
function R.QtyFor(d, budget)
    local want = d.qty or 1
    if not budget then return want end
    local got, cost = 0, 0
    for _, l in ipairs(ns.Data.Available(d.rows or {})) do
        if got >= want then break end
        local take = math.min(l.qty, want - got)
        local can = l.price > 0 and math.floor((budget - cost) / l.price) or take
        local t = math.max(0, math.min(take, can))
        got, cost = got + t, cost + t * l.price
        if t < take then break end
    end
    return got
end

-- Mindestgewinn je Art (Haendler in Kupfer, Markt in Silber gespeichert)
function R.MinGain(kind)
    if kind == "vendor" then return tonumber(mod.db.dealMinVendor) or 10 end
    return (tonumber(mod.db.dealMinMarket) or 50) * 100
end

-- Hoechster Gewinn mit meinem Gold (ab 0.19): { gain, qty, cost }. Zwischen zwei Preisstufen ist der Gewinn
-- eine Gerade, deshalb genuegen als Kandidaten: 1 Stueck, jedes Stufenende und die Menge, die das Gold hergibt.
function R.Best(d, budget)
    local cap = R.QtyFor(d, budget)
    if cap < 1 then return { qty = 0, cost = 0 } end
    local cands, n = { 1, cap }, 0
    for _, l in ipairs(ns.Data.Available(d.rows or {})) do
        n = n + l.qty
        if n >= cap then break end
        cands[#cands + 1] = n
    end
    local best
    for _, q in ipairs(cands) do
        local g, c, got = ns.Data.ProfitOf(d, q)
        if g and (not best or g > best.gain or (g == best.gain and got < best.qty)) then best = { gain = g, qty = got, cost = c } end
    end
    return best or { qty = 0, cost = 0 }
end

-- Gewinn mit meinem Gold berechnen und merken; cant = lohnt sich mit meinem Gold nicht (unter dem Mindestgewinn)
function R.Annotate(d, budget)
    if d.kind == "spec" and d.mgrOnly then
        -- ab 0.93: Werte des Managers, bis Erneuern live prueft
        d.best = { gain = d.gain, qty = d.qty, cost = d.cost }
        d.cant = budget ~= nil and d.cost > budget
        d.showGain = d.gain
        return d
    end
    if d.kind == "buyout" then
        -- Aufkauf (ab 0.65): ganze Stelle oder nichts, mit neuem Gold neu gerechnet
        local ok = d.gone or ns.Buyout.Refit(d, budget)
        d.best = { gain = d.gain, qty = ok and d.qty or 0, cost = d.cost }
        d.cant = not ok
        d.showGain = d.gain
        return d
    end
    d.best = R.Best(d, budget)
    d.cant = not d.best.gain or d.best.gain <= 0 or d.best.gain < R.MinGain(d.kind)
    d.showGain = d.best.gain or d.gain
    return d
end

-- Sichtbar: Art im Radar und, wenn nicht anders eingestellt, nur was sich mit meinem Gold lohnt
function R.Visible(d, budget)
    if not R.KIND_ON[d.kind] then return false end
    if d.kind == "spec" then return false end   -- ab 0.96: Kandidaten vom Manager zeigt der Reiter Chancen (Chances.lua)
    if budget == nil then budget = R.Budget() end
    R.Annotate(d, budget)
    if not mod.db.radarShowExpensive and d.cant then return false end
    return true
end

-- Risiko einer Chance fuer die Ampel in der Liste: "low", "mid", "high" (Grundform, die Regeln fuer den
-- Aufkauf kommen mit H1). Haendler-Chancen sind sicher, solange der Stand frisch ist.
R.RISK_OLD = 1800   -- Sekunden: aelterer, nie live gepruefter Stand gilt als mittleres Risiko
function R.Risk(d)
    if not d or d.gone then return nil end
    local seen = d.live and d.checked and (Now() - d.checked) or (d.seenT and (time() - d.seenT)) or nil
    if d.kind == "buyout" then
        local level, why = ns.Buyout.Risk(d, seen, R.Budget())
        d.riskWhy = why
        return level
    end
    d.riskWhy = nil
    if d.kind == "spec" then
        -- ab 0.93: Risiko des Managers, ein alter, nie live gepruefter Stand ist mindestens mittel
        local r = d.mgrRisk or "mid"
        if (not seen or seen > R.RISK_OLD) and r == "low" then r = "mid" end
        return r
    end
    if not seen or seen > R.RISK_OLD then return "mid" end
    return "low"
end

function R.Rows()
    local rows, budget, vis = {}, R.Budget(), {}
    for key, d in pairs(R.entries) do
        if R.Visible(d, budget) then
            d.risk = R.Risk(d)
            rows[#rows + 1] = d; vis[key] = true
        end
    end
    -- vorher sichtbar, jetzt nicht mehr (Gold/Mindestgewinn): grau mit Grund (ab 0.20)
    for key in pairs(R.lastVisible or {}) do
        local d = R.entries[key]
        if not vis[key] and d and not R.gone[key] then R.MarkGone(d, L.RADAR_GONE_GOLD) end
    end
    R.lastVisible = vis
    local now = Now()
    for key, g in pairs(R.gone) do
        -- die graue Zeile des Gegenstands im Fokus bleibt, solange er dort steht
        local keep = R.focus and R.focus.key == key
        if vis[key] or (now > (g.goneUntil or 0) and not keep) then R.gone[key] = nil else rows[#rows + 1] = g end
    end
    return rows
end

---------------------------------------------------------------------------
-- Radar-Scan
---------------------------------------------------------------------------
-- Ab 0.71 (KarloDerBaer, 12.11.2026) teilen sich zwei Aufgaben die etwa 92 Abfragen je Minute:
--   Erneuern   Solange die Seite Radar offen ist (Einstellung radarRenew, Vorgabe an), wird jede gezeigte Moeglichkeit
--              spaetestens nach radarRenewSec Sekunden live geprueft. Reicht das Budget nicht, wird der Abstand
--              laenger, hoechstens radarRenewMax Sekunden.
--   Radar-Scan (Knopf mit Auswahl) sucht neue Moeglichkeiten: Beobachten (immer wieder die Beobachtung), Massenware
--              (alle bekannten Massenwaren in zufaelliger Reihenfolge) oder Alles (alle bekannten Gegenstaende).
--              Er bekommt, was das Erneuern uebrig laesst, mindestens aber radarSearchPct Prozent.
R.PER_MIN = 60 / R.INTERVAL

-- Gegenstandsdaten im Spiel geladen? Sonst anfordern (Vermutung 0.16: sonst schickt das Spiel die Abfrage nicht ab)
function R.ItemReady(key)
    local ci = rawget(_G, "C_Item")
    if not (ci and ci.IsItemDataCachedByID) then return true end
    local id = ns.Data.ItemID(key)
    local ok, cached = pcall(ci.IsItemDataCachedByID, id)
    if not ok or cached then return true end
    if ci.RequestLoadItemDataByID then pcall(ci.RequestLoadItemDataByID, id) end
    return false
end

-- Erneuern aktiv? Nur auf der Seite Radar oder (ab 0.96) Chancen am Auktionator
function R.ChancesShown() return ns.Chances ~= nil and ns.Chances.Shown() end
function R.Renewing()
    return mod.db.radarRenew ~= false and AHOpen() and R.Shown()
end

-- Anteil des Radar-Scans (0 bis 1)
function R.SearchShare() return (tonumber(mod.db.radarSearchPct) or 20) / 100 end

-- Abstand fuer das Erneuern: so kurz wie eingestellt, so lang wie noetig, hoechstens radarRenewMax
function R.RenewInterval(n)
    local minS = tonumber(mod.db.radarRenewSec) or 60
    local maxS = math.max(minS, tonumber(mod.db.radarRenewMax) or 120)
    local cap = R.PER_MIN * (R.running and (1 - R.SearchShare()) or 1)
    local need = cap > 0 and (n or 0) * 60 / cap or maxS
    return math.max(minS, math.min(maxS, need))
end

-- Naechste gezeigte Moeglichkeit, die dran ist (am laengsten nicht geprueft zuerst), sonst nil.
-- Ab 0.105 eine Liste: Chancen des Managers (Zeit der Pruefung aus Chances.checked) und Treffer des Radars, die
-- keine Chance des Managers sind (Zeit d.checked).
function R.NextRenew()
    local C = ns.Chances
    local cands, seen = {}, {}
    -- ab 0.119: Chancen des Managers aus anderen Unterreitern sind auch keine Treffer des Radars
    for _, key in ipairs(C and C.Keys("all") or {}) do seen[key] = true end
    for _, key in ipairs(C and C.Keys() or {}) do
        if not R.skip[key] then
            local c = C.checked[key]
            cands[#cands + 1] = { key = key, t = c and c.t or -1e9 }
            seen[key] = true
        end
    end
    local budget = R.Budget()
    for key, d in pairs(R.entries) do
        -- ab 0.119: nur Treffer der offenen Liste (Unterreiter in Chancen)
        if not seen[key] and (not C or C.EntryTab(d) == C.Tab()) and R.Visible(d, budget) and ns.Buy.KnownKey(key)
           and not R.skip[key] and (d.loadWait or 0) < 30 then
            cands[#cands + 1] = { key = key, t = d.checked or -1e9 }
        end
    end
    local every = R.RenewInterval(#cands)
    R.renewEvery = every
    local now, best = Now(), nil
    for _, c in ipairs(cands) do
        if now - c.t >= every and (not best or c.t < best.t) then best = c end
    end
    return best and best.key or nil
end

-- Gegenstaende fuer den Radar-Scan je Auswahl
function R.SearchKeys(mode)
    local keys, D = {}, ns.Data
    if mode == "watch" then
        for key in pairs(ns.Watch and ns.Watch.Store() or {}) do keys[#keys + 1] = key end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        return keys
    end
    -- ab 0.96: "Alle pruefen" im Reiter Chancen: nur die Kandidaten des Managers, eine Runde (ersetzt "Vom Manager")
    if mode == "mgronly" then
        return ns.Chances and ns.Chances.Keys() or {}
    end
    -- ab 0.127: "Alle pruefen" im Unterreiter Markttausch, nur die Zeilen fuer das Haus, an dem man steht (Trade.lua)
    if mode == "trade" then
        return ns.Trade and ns.Trade.Keys() or {}
    end
    local market = D.Market()
    if not market then return keys end
    for key, e in pairs(market.items) do
        if type(e) == "table" and ns.Buy.KnownKey(key) and (mode == "all" or D.IsCommodity(key)) then keys[#keys + 1] = key end
    end
    return keys
end

local function Shuffle(t)
    for i = #t, 2, -1 do
        local j = math.random(i)
        t[i], t[j] = t[j], t[i]
    end
    return t
end

-- Naechster Gegenstand des Radar-Scans (oder nil). peek = nur nachsehen, nicht weiterzaehlen
function R.NextSearch(peek)
    if not R.running then return nil end
    local mode = R.forceMode or mod.db.radarScanMode or "watch"
    local sc = R.search
    if not sc or sc.mode ~= mode then
        sc = { mode = mode, keys = {}, index = 0, rounds = 0, done = 0 }
        R.search = sc
    end
    for _ = 1, 50 do
        if sc.index >= #sc.keys then
            if (mode == "mgronly" or mode == "trade") and sc.rounds >= 1 then   -- ab 0.96: eine Runde, dann fertig (ab 0.127 auch Markttausch)
                if not peek then R.Stop() end
                return nil
            end
            sc.keys = (mode == "watch" or mode == "mgronly" or mode == "trade") and R.SearchKeys(mode) or Shuffle(R.SearchKeys(mode))
            sc.index, sc.rounds = 0, sc.rounds + 1
            if #sc.keys == 0 then return nil end
        end
        local key = sc.keys[sc.index + 1]
        if R.skip[key] or not R.ItemReady(key) then
            sc.index = sc.index + 1   -- ungeladene Daten werden angefordert und kommen in der naechsten Runde dran
        else
            if not peek then sc.index, sc.done = sc.index + 1, sc.done + 1 end
            return key
        end
    end
    return nil
end

-- Beobachten (ab 0.83, KarloDerBaer 12.11.2026): Solange der Reiter Beobachten am Auktionator offen ist, fragt Broker
-- alle beobachteten Gegenstaende reihum ab, so schnell es geht, der am laengsten nicht gepruefte zuerst.
-- Jede Antwort aktualisiert den Preis und prueft die Alarme (Kaufen bis, Zielpreis).
R.watchSent = {}   -- key -> Zeit der letzten Abfrage (Reihenfolge)
R.watchAt = {}     -- key -> Zeit der letzten Antwort (Spalte Stand)
function R.WatchShown()
    return ns.WatchPage ~= nil and ns.WatchPage.Shown ~= nil and ns.WatchPage.Shown()
end

function R.Watching()
    return AHOpen() and R.WatchShown() and next(ns.Watch and ns.Watch.Store() or {}) ~= nil
end

-- Naechster beobachteter Gegenstand (am laengsten nicht abgefragt zuerst), sonst nil
function R.NextWatch()
    local best, bestT
    for key in pairs(ns.Watch.Store()) do
        -- ab 0.119: nur die Liste Aufkauf (Schnellkauf prueft QuickChances.lua)
        if ns.Buy.KnownKey(key) and not R.skip[key] and ns.Watch.InBuyout(key) then
            local t = R.watchSent[key] or -1e9
            if not best or t < bestT or (t == bestT and tostring(key) < tostring(best)) then best, bestT = key, t end
        end
    end
    if best ~= nil then R.watchSent[best] = Now(); R.watchCur = best end
    return best
end

-- Abfrage-Schleife: laeuft fuer Fokus, Erneuern, Radar-Scan, Beobachten und die zweite Pruefung "keine Angebote"
function R.Wake()
    if R.loop or not AHOpen() or ns.Scan.state then return end
    if not (R.running or R.focus or R.soon or R.Renewing() or R.Watching() or (ns.Trade and ns.Trade.Active())) then return end
    R.loop = true
    R.gen = (R.gen or 0) + 1
    R.Schedule()
end

-- Radar-Scan an (Knopf)
function R.Start()
    if R.running or not AHOpen() or ns.Scan.state then return end
    R.running = true
    R.search = nil
    R.mix = { renew = 0, search = 0 }
    R.stats = NewStats()
    R.stats.started = date and date("%Y-%m-%d %H:%M:%S") or nil
    mod.acc.radarStats = mod:IsDebug() and R.stats or nil   -- ab 0.28 nur mit /broker debug gespeichert
    mod:Dbg("Radar-Scan gestartet: " .. tostring(mod.db.radarScanMode))
    R.UpdateView()
    R.Wake()
end

-- Radar-Scan aus (Knopf). Erneuern laeuft weiter, solange die Seite offen ist
function R.Stop()
    if not R.running then return end
    R.running = false
    R.forceMode = nil
    R.UpdateView()
end

-- Reiter verlassen oder Auktionshaus zu: alles anhalten
function R.Halt()
    R.running = false
    R.forceMode = nil
    R.loop = false
    R.pending = nil
    if R.focus and ns.Measure then ns.Measure.Stop() end   -- ab 0.66: letzte Messung merken
    R.focus = nil
    R.UpdateView()
end

-- Voller Scan (Broker-Scan) gestartet (ab 0.19): Radar-Scan beenden, keine Abfragen waehrend des Scans
function R.OnFullScan()
    R.running = false
    R.loop = false
    R.pending = nil
    R.UpdateView()
end

-- Fokus (ab 0.64): genau ein Gegenstand wird regelmaessig neu abgefragt, solange die Seite Fokus offen ist.
-- key = nil beendet den Fokus. Der Gegenstand muss keine Chance sein.
function R.SetFocus(key)
    local M = ns.Measure
    if M then   -- ab 0.66: Messung fuer diesen Gegenstand, ein anderer beginnt neu, "Jetzt pruefen" misst weiter
        if key == nil then M.Stop()
        elseif not M.cur or M.cur.key ~= key then M.Start(key) end
    end
    R.focus = key ~= nil and { key = key, at = 0 } or nil
    R.Wake()
end

-- Abfrage fuer den Gegenstand im Fokus (wie Blizzards "Neu laden"); true = gesendet
-- ab 0.69: die erste Abfrage (und nach einer Abfrage ohne Antwort) ist eine normale Suche. "Neu laden" schickt das
-- Spiel nur ab, wenn es fuer den Gegenstand schon Ergebnisse hat (Flitzdistel aus dem Menue blieb ohne Messung).
function R.SendFocus()
    local f = R.focus
    f.at = Now() + R.FocusEvery()
    local ok = R.Send(f.key, nil, f.answered and true or false)
    if ok and R.pending then R.pending.focus = true end   -- Antwort geht in die Messung (ab 0.66)
    return ok
end

function R.Schedule()
    if not (R.loop and C_Timer) then return end
    local gen = R.gen
    C_Timer.After(R.TICK, function() if R.gen == gen then R.Tick() end end)
end

-- Naechster Gegenstand: zuerst die zweite Pruefung nach "keine Angebote", dann Erneuern und Radar-Scan im
-- Verhaeltnis (der Radar-Scan bekommt mindestens radarSearchPct Prozent). Rueckgabe key, Art ("soon", "renew", "search")
function R.NextKey()
    -- zweite Pruefung nach "keine Angebote" (ab 0.20.1)
    local soon = R.soon
    if soon and R.entries[soon.key] and Now() >= soon.at then R.soon = nil; return soon.key, "soon" end
    if soon and not R.entries[soon.key] then R.soon = nil end
    -- ab 0.119: Liste Schnellkauf offen (Chancen oder Beobachten): nur deren Pruefung (QuickChances.lua)
    local QC = ns.QuickChances
    if QC and QC.Source() then
        local qk = QC.Next()
        if qk ~= nil then return qk, "probe" end
        return nil
    end
    -- ab 0.128: Liste Markttausch offen (Chancen oder Beobachten): ihre Zeilen fuer das Haus hier reihum (Trade.lua)
    local T = ns.Trade
    if T and T.Active() then
        local tk = T.NextKey()
        if tk ~= nil then return tk, "trade" end
    end
    if R.Watching() then   -- ab 0.83: Reiter Beobachten offen, nur die Beobachtung
        local wk = R.NextWatch()
        if wk ~= nil then return wk, "watch" end
    end
    local rk = R.Renewing() and R.NextRenew() or nil
    local sk = R.running and R.NextSearch(true) or nil
    local mix = R.mix or { renew = 0, search = 0 }
    R.mix = mix
    local useSearch = sk ~= nil and (rk == nil or mix.search < R.SearchShare() * (mix.renew + mix.search + 1))
    if useSearch then
        sk = R.NextSearch()
        mix.search = mix.search + 1
    elseif rk ~= nil then
        mix.renew = mix.renew + 1
    end
    if mix.renew + mix.search > 200 then mix.renew, mix.search = mix.renew / 2, mix.search / 2 end
    if useSearch then return sk, "search" end
    if rk ~= nil then return rk, "renew" end
    return nil
end

-- ab 0.74: Laeuft gerade ein Kauf (eigener oder in Blizzards Fenster)? Dann schickt Broker keine Abfragen.
-- Vermutung zu "Interner Auktionsfehler" (KarloDerBaer 12.11.2026, kam schon vor dem Neuaufbau): Eine Suche
-- zwischen Preis holen und Bestaetigen stoert den Kauf. Erkannt ueber die Ereignisse des Spiels, ohne Blizzards
-- Funktionen anzufassen: COMMODITY_PRICE_UPDATED (Preis da) bis COMMODITY_PURCHASE_SUCCEEDED/FAILED.
R.QUOTE_WAIT = 3   -- Sekunden: so lange auf den Preis des Spiels nach dem Start eines Kaufs warten (ab 0.130.3)
R.BUY_HOLD = 15   -- Sekunden: so lange gilt ein Kauf in Blizzards Fenster nach dem Preis als laufend (ohne Abschluss-Ereignis)
-- ab 0.166.1: Wartezeit auf das Ergebnis nach Bestaetigung oder Gebot. Kaufprotokoll 27.11.2026 (12 Kaeufe): Die
-- Bestaetigung wartet 0,5 bis 1,0 Sek. auf die Bremse des Spiels, ist sie abgeschickt, kommt das Ergebnis nach 0,08
-- bis 0,23 Sek. Bisher 20 Sek., in denen keine Abfrage lief, wenn das Spiel die Bestaetigung verworfen hatte
-- (AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED, danach weder Erfolg noch Fehlschlag).
R.RESULT_WAIT = 2   -- Sekunden ab dem Aufruf (Bremse und Antwort)
R.SENT_WAIT = 1     -- Sekunden, sobald das Spiel die Nachricht abgeschickt hat

-- Anschluss fuer ein Kaufprotokoll (ab 0.118, Wunsch KarloDerBaer). Broker zeichnet selbst nichts auf und speichert
-- nichts: Das private Peon_Debug setzt mod.traceHook = function(text) und schreibt die Zeilen in seine eigenen Daten.
-- Ohne Abnehmer kehrt R.Trace sofort zurueck. (0.110 bis 0.114.1 lag das Protokoll in Broker selbst.)
function R.Trace(fmt, ...)
    local hook = mod.traceHook
    if type(hook) ~= "function" then return end
    local ok, text = pcall(string.format, fmt, ...)
    pcall(hook, ok and text or tostring(fmt))
end
local function B2S(v) if v == nil then return "-" end return tostring(v) end
function ns.Buying()
    if R.job then return true end
    return (R.buyUntil or 0) > Now()
end

-- ab 0.178.1 (Fehlerbericht 90): Jede Abfrage an das Auktionshaus loest sofort AUCTION_HOUSE_THROTTLED_MESSAGE_SENT
-- aus. Ist Blizzards Verkaufsfenster offen, prueft es dann seinen Knopf "Auktion erstellen" (CanPostItem, nachgelesen
-- im Zweig forever, Blizzard_AuctionHouseSellFrame.lua). Liegt ein Gegenstand darin und ist das Mengenfeld leer,
-- liefert Blizzards GetQuantity nil und der Vergleich "quantity < 1" bricht mit einem Fehler ab. Solange das so ist,
-- schickt Broker keine Abfrage. Gelesen wird nur, nichts in Blizzards Fenster geschrieben.
-- ab 0.198 (Obsidian KarloDerBaer 23.12.2026): Der Fehler kam trotzdem, in Zeile 477 vergleicht Blizzard das Gold mit
-- der Einstellgebuehr. Liefert GetDepositAmount nil, bricht das genauso ab. Jetzt zaehlt auch die Gebuehr.
-- Hoechstens ns.SELL_BLOCK_MAX Sekunden am Stueck: Der Gegenstand kann in Blizzards Fenster liegen bleiben, waehrend
-- man auf einer Seite von Broker ist, und Einkaufen darf dann nicht dauerhaft ohne Preise sein.
ns.SELL_BLOCK_MAX = 10
local sellBlockSince
local function SellFrameBad()
    local A = ns.Advice
    local sf = A and A.ActiveSellFrame and A.ActiveSellFrame()
    if type(sf) ~= "table" or type(sf.GetItem) ~= "function" or type(sf.GetQuantity) ~= "function" then return false end
    local okI, loc = pcall(sf.GetItem, sf)
    if not okI or type(loc) ~= "table" then return false end
    if type(loc.IsValid) == "function" then
        local okV, valid = pcall(loc.IsValid, loc)
        if not okV or valid ~= true then return false end
    end
    local okQ, q = pcall(sf.GetQuantity, sf)
    if not okQ or type(q) ~= "number" or Peon.IsSecret(q) then return true end
    if type(sf.GetDepositAmount) ~= "function" then return false end
    local okD, dep = pcall(sf.GetDepositAmount, sf)
    return not okD or type(dep) ~= "number" or Peon.IsSecret(dep)
end

function ns.SellFrameBlocks()
    if not SellFrameBad() then sellBlockSince = nil; return false end
    sellBlockSince = sellBlockSince or Now()
    return Now() - sellBlockSince < ns.SELL_BLOCK_MAX
end

-- Fehlermeldung des Auktionshauses merken (/broker pruefen fehler): was lief gerade?
R.ERR_KEEP = 20
function R.LogAHError(code)
    local acc = mod.acc
    if type(acc.ahErrors) ~= "table" then acc.ahErrors = {} end
    local list = acc.ahErrors
    list[#list + 1] = {
        t = time(), code = code ~= nil and tostring(code) or nil,
        sinceSend = R.lastSend and math.floor((Now() - R.lastSend) * 10 + 0.5) / 10 or nil,
        pending = R.pending and tostring(R.pending.key) or nil, focus = R.focus and tostring(R.focus.key) or nil,
        job = R.job and R.job.stage or nil, buying = (R.buyUntil or 0) > Now() or nil,
        scan = R.running or nil,
    }
    while #list > R.ERR_KEEP do table.remove(list, 1) end
end

function R.ErrorReport()
    local list = mod.acc.ahErrors
    if type(list) ~= "table" or #list == 0 then mod:Print(L.AHERR_NONE); return end
    mod:Print(L.AHERR_HEAD:format(#list))
    for i = math.max(1, #list - 9), #list do
        local e = list[i]
        mod:Print(L.AHERR_LINE:format(date and date("%H:%M:%S", e.t) or tostring(e.t), tostring(e.code or "-"),
            e.sinceSend and tostring(e.sinceSend) or "-", e.pending or "-", e.job or (e.buying and "Kauf") or "-"))
    end
end

function R.Tick()
    if not R.loop then return end
    if ns.Buying() and not R.job then R.Schedule(); return end   -- ab 0.74: fremder Kauf laeuft, warten
    -- ab 0.114: Kaufknopf im Schnellkauf frei -> kurz keine Abfrage (Bremse des Spiels frei halten)
    if not R.job and R.focus and ns.Quick and ns.Quick.HoldQueries(R.focus.key) then R.Schedule(); return end
    if not R.job and (R.quietUntil or 0) > Now() then R.Schedule(); return end   -- ab 0.179.1: Gebot kam in eine belegte Leitung
    if not (AHOpen() and R.Active()) then R.Halt(); return end
    -- der Scan laeuft nur, solange der Reiter Chancen zu sehen ist (ab 0.105, vorher die Seite Radar)
    if R.running and not R.Shown() then R.running = false end
    if ns.Scan.state then R.OnFullScan(); return end
    local ah = AHApi()
    local st = R.stats
    if R.pending and R.pending.browse and Now() - R.pending.sent >= ns.Buy.KEY_WAIT + 3 then R.pending = nil end   -- Sicherung
    if R.pending and not R.pending.browse and Now() - R.pending.sent >= R.WAIT then
        -- keine Antwort. Beobachtet (0.14.4): das Spiel schickt manche Abfragen gar nicht ab oder meldet kein
        -- neues Ergebnis, vermutlich weil es fuer den Gegenstand schon Ergebnisse hat. Dann diese lesen.
        local p = R.pending
        R.pending = nil
        -- ab 0.69: ohne Antwort im Fokus den anderen Weg versuchen (Suche <-> Neu laden)
        if p.focus and R.focus and R.focus.key == p.key then R.focus.answered = not R.focus.answered end
        if p.probe and ns.QuickChances then ns.QuickChances.OnTimeout(p) end   -- ab 0.119: dasselbe fuer die Pruefung
        if not p.forBuy and R.FromCache(p) then
            st.cached = (st.cached or 0) + 1
        else
            st.timeouts = st.timeouts + 1
            table.insert(st.lastTimeouts, tostring(p.key))
            while #st.lastTimeouts > 20 do table.remove(st.lastTimeouts, 1) end
            if #st.timeoutLog < 30 then
                st.timeoutLog[#st.timeoutLog + 1] = tostring(p.key) .. (p.notCached and " ungeladen " or " ") .. table.concat(p.ev or {}, ",")
            end
            -- wiederholt ohne Antwort: fuer diese Sitzung auslassen
            R.misses[p.key] = (R.misses[p.key] or 0) + 1
            if R.misses[p.key] >= R.SKIP_AFTER and not R.skip[p.key] then
                R.skip[p.key] = true
                st.skipped = (st.skipped or 0) + 1
            end
        end
    end
    local busy = R.pending ~= nil
    local now = Now()
    local due = now - (R.lastSend or 0) >= R.INTERVAL
    local ready = not ah.IsThrottledMessageSystemReady or ah.IsThrottledMessageSystemReady()
    if ready and ns.SellFrameBlocks() then   -- ab 0.178.1: Blizzards Verkaufsfenster mit leerem Mengenfeld
        ready = false
        st.sellBlocked = (st.sellBlocked or 0) + 1
    end
    if not busy and due and not ready then st.waitReady = (st.waitReady or 0) + (now - (R.lastTick or now)) end
    R.lastTick = now
    if not busy and due and ready and not R.job and R.focus and now >= R.focus.at and R.ItemReady(R.focus.key) then
        R.SendFocus()
    elseif not busy and due and ready and not R.job then
        -- ab 0.102.0: Chance mit Varianten ohne gelernten Schluessel: zuerst ueber die Browse-Suche lernen
        local lk = R.ChancesShown() and ns.Chances.NextLearn() or nil
        local key
        if lk ~= nil and R.ItemReady(lk) and R.LearnChance(lk) then
            R.Schedule()
            return
        end
        local kind
        key, kind = R.NextKey()
        if key ~= nil and not R.ItemReady(key) then
            -- Daten erst laden (Treffer: hoechstens ~3 s lang, dann uebersprungen)
            local d = R.entries[key]
            if d then d.loadWait = (d.loadWait or 0) + 1 end
            R.stats.notCached = (R.stats.notCached or 0) + 1
        elseif key ~= nil and kind == "probe" then
            ns.QuickChances.Send(key)   -- ab 0.119: Pruefung der Chancen im Schnellkauf
        elseif key ~= nil then
            R.Send(key)
        elseif not R.running and not R.focus and not R.soon and not R.Renewing() and not R.Watching() and not (ns.Trade and ns.Trade.Active()) then
            R.watchCur = nil
            R.loop = false
            R.UpdateView()
            return
        end
    end
    R.Schedule()
end

-- refresh = true (ab 0.20.2, gewaehlter Treffer): wie Blizzards "Neu laden" (Refresh...SearchResults); eine normale
-- Suche schickt das Spiel nicht ab, wenn es fuer den Gegenstand schon Ergebnisse hat - Blizzard-Fenster blieb dann alt
function R.Send(key, forBuy, refresh)
    local ah = AHApi()
    local itemKey = ns.Buy.ItemKeyFor(key)
    local order = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0
    R.pending = { key = key, itemID = itemKey.itemID, itemKey = itemKey, sent = Now(), forBuy = forBuy, ev = {} }
    local ci = rawget(_G, "C_Item")
    if ci and ci.IsItemDataCachedByID then
        local okc, c = pcall(ci.IsItemDataCachedByID, itemKey.itemID)
        if okc and not c then R.pending.notCached = true end
    end
    R.lastSend = Now()
    local d = R.entries[key]
    if d and not d.live then d.tries = (d.tries or 0) + 1 end
    local ok
    local refreshFn = refresh and (ns.Data.IsCommodity(key) and ah.RefreshCommoditySearchResults or ah.RefreshItemSearchResults)
    if refreshFn then
        ok = pcall(refreshFn, ns.Data.IsCommodity(key) and itemKey.itemID or itemKey)
    end
    if not ok then
        ok = pcall(ah.SendSearchQuery or ah.SendSellSearchQuery, itemKey, { { sortOrder = order, reverseSort = false } }, true)
    end
    R.stats.sent = R.stats.sent + 1
    R.lastKey = key
    R.Trace("send key=%s refresh=%s forBuy=%s ok=%s", B2S(key), B2S(refresh), B2S(forBuy), B2S(ok))
    -- Protokoll der ersten 30 Abfragen (Fehlersuche 0.14.4)
    local log = R.stats.log
    if log and #log < 30 then
        local f = rawget(_G, "AuctionHouseFrame")
        local mode = type(f) == "table" and f.GetDisplayMode and select(2, pcall(f.GetDisplayMode, f)) or nil
        R.lastLog = { key = tostring(key), t = math.floor((Now() - R.stats.t0) * 10) / 10, ok = ok,
            ready = ah.IsThrottledMessageSystemReady and ah.IsThrottledMessageSystemReady() or false,
            mode = type(mode) == "table" and "table" or tostring(mode), sent = false, answered = false }
        log[#log + 1] = R.lastLog
    else
        R.lastLog = nil
    end
    if not ok then R.pending = nil end
    return ok
end

local function OnResults(commodity, arg)
    local p = R.pending
    if not p or p.browse then return end
    local id = commodity and arg or (type(arg) == "table" and arg.itemID)
    if id ~= p.itemID then return end
    local rows = commodity and ns.Live.ReadCommodity(p.itemID) or ns.Buy.ReadItemRows(type(arg) == "table" and arg or p.itemKey, p.key)
    -- leer, aber das Spiel laedt noch (nicht vollstaendig): weiter warten (ab 0.20.1; KarloDerBaer 02.10.2026:
    -- Ausruestung stand als "weg", obwohl das Angebot noch da war)
    if #rows == 0 and (rows.partial or rows.foreign) then
        p.loading = (p.loading or 0) + 1
        R.stats.loading = (R.stats.loading or 0) + 1
        return
    end
    R.pending = nil
    R.misses[p.key] = nil
    R.stats.answered = R.stats.answered + 1
    if R.lastLog and R.lastLog.key == tostring(p.key) then R.lastLog.answered = true end
    R.stats.ansTime = R.stats.ansTime + (Now() - p.sent)
    p.evKey = type(arg) == "table" and ns.Live.KeyText(arg) or tostring(arg)
    R.Apply(p, rows, commodity)
end

-- Ohne Antwort: vorhandene Ergebnisse des Spiels lesen (nur wenn es welche gibt)
function R.FromCache(p)
    -- beide Arten versuchen (unsere Vermutung zur Warenart kann falsch sein)
    for _, commodity in ipairs({ true, false }) do
        local ok, rows = pcall(function()
            if commodity then return ns.Live.ReadCommodity(p.itemID) end
            return ns.Buy.ReadItemRows(p.itemKey, p.key)
        end)
        if ok and type(rows) == "table" and #rows > 0 then
            R.misses[p.key] = nil
            R.Apply(p, rows, commodity, true)
            return true
        end
    end
    return false
end

-- Ergebnis auswerten: Treffer neu, bestaetigt oder weg
-- cached = Ergebnisse, die das Spiel schon hatte (ohne Antwort auf unsere Abfrage, ab 0.20): koennen alt sein,
-- deshalb nicht in die Datenbank und kein Grund, einen Treffer zu entfernen
function R.Apply(p, rows, commodity, cached)
    if not cached then
        R.ClearFail(p.key, p.sent)   -- ab 0.167: neue Kaufmoeglichkeit, Fehlschlag weg
        ns.Buy.live[p.key] = { rows = rows, t = time(), commodity = commodity }
        R.Perf("daten", ns.Data.ApplyLive, p.key, rows, time())
    end
    -- ab 0.83: beobachteter Gegenstand: Stand merken, Alarme pruefen, Liste neu zeigen
    if ns.Watch and ns.Watch.Is(p.key) then
        R.watchAt[p.key] = Now()
        if not cached then mod:Call("Beobachtung", ns.Watch.Check, { p.key }) end
        if ns.WatchPage and ns.WatchPage.Shown and ns.WatchPage.Shown() then mod:Call("Beobachten", ns.WatchPage.Refresh) end
    end
    if ns.Trade and not cached then mod:Call("Markttausch", ns.Trade.OnAnswer, p.key) end   -- ab 0.128
    if rows.partial then R.stats.partial = (R.stats.partial or 0) + 1 end
    -- ab 0.66 (H2): Antwort auf die Abfrage im Fokus in die Messung
    if p.focus and R.focus and R.focus.key == p.key and not cached then
        R.focus.answered = true   -- ab 0.69: ab jetzt reicht "Neu laden"
        if ns.Measure then ns.Measure.Add(p.key, rows, Now()) end
    end
    -- ab 0.119: Antwort einer Pruefung im Schnellkauf (Chancen oder Beobachten)
    if p.probe and not cached and ns.QuickChances then ns.QuickChances.OnAnswer(p.key, rows, Now()) end
    local old = R.entries[p.key]
    local d = R.Perf("rechnen", R.Evaluate, p.key, rows, true, commodity)
    if d and not R.KIND_ON[d.kind] then d = nil end   -- Art nicht im Radar
    if ns.Chances and not cached then ns.Chances.Note(p.key, d, rows) end   -- ab 0.96: Zustand im Reiter Chancen
    local hidden = false
    if not d and cached then R.Refresh(); return end
    -- keine Angebote mehr: erst nach einer zweiten Pruefung glauben (ab 0.20.1)
    if not d and not hidden and old and not old.emptySeen and #ns.Data.Available(rows) == 0 then
        old.emptySeen = true
        R.soon = { key = p.key, at = Now() + R.CONFIRM_AFTER }
        R.stats.emptyOnce = (R.stats.emptyOnce or 0) + 1
        R.Wake()
        R.Refresh()
        return
    end
    if d then
        d.checked = Now()
        if old then d.newUntil, d.flashUntil = old.newUntil, old.flashUntil end
        if not old and R.Visible(d) then
            d.newUntil = Now() + R.NEW_TIME
            d.flashUntil = Now() + (tonumber(mod.db.radarFlash) or 5)
            if mod.db.radarSound then R.PlayAlert() end
            mod:Dbg("Radar: neuer Treffer " .. tostring(p.key))
        end
        R.entries[p.key] = d
        R.gone[p.key] = nil
    else
        -- keine Angebote, Einzelgegenstand: erst mit dem Schluessel des Spiels nochmal suchen (ab 0.24, Feedback #5)
        if old and not hidden and not commodity and not rows.partial and #ns.Data.Available(rows) == 0 and R.TryOtherKey(p, old, rows) then
            R.Refresh()
            return
        end
        if old and not hidden then
            local lv = ns.Data.Available(rows)
            R.MarkGone(old, R.GoneReason(old, rows), ("vorher %s x%s, jetzt %s%s, %d Stufen, Schluessel %s"):format(tostring(old.offer), tostring(old.qty),
                tostring(lv[1] and lv[1].price or "-"), rows.partial and " (Teil)" or "", #rows, tostring(p.evKey or "-")))
        end
        R.entries[p.key] = nil
    end
    if p.forBuy then R.lastChecked = p.key end
    R.Refresh()
end

-- Einzelgegenstand ohne Angebote: Schluessel ueber die Browse-Suche finden (je Gegenstand einmal je Sitzung).
-- Gefunden: gleich nochmal mit diesem Schluessel pruefen; sonst wie bisher "weg".
R.keyTries = {}
function R.TryOtherKey(p, old, rows)
    if (R.keyTries[p.key] or 0) >= 1 then return false end
    R.keyTries[p.key] = (R.keyTries[p.key] or 0) + 1
    ns.Buy.ForgetKey(p.key)   -- ein frueher gemerkter Schluessel hat nichts geliefert
    local job = { key = p.key, itemID = p.itemID, sent = Now(), ev = {}, browse = true }
    R.pending = job
    R.lastSend = Now()
    local started = ns.Buy.FindKey(p.key, function(found)
        if R.pending == job then R.pending = nil end
        local d = R.entries[p.key]
        if found and d then
            d.emptySeen = nil
            R.soon = { key = p.key, at = Now() }
            R.stats.altKeys = (R.stats.altKeys or 0) + 1
            R.Wake()
        elseif d then
            R.MarkGone(d, R.GoneReason(d, rows), ("vorher %s x%s, auch ueber die Suche nichts gefunden"):format(tostring(d.offer), tostring(d.qty)))
            R.entries[p.key] = nil
        end
        R.Refresh()
    end)
    if not started then
        if R.pending == job then R.pending = nil end
        return false
    end
    return true
end

-- Chance mit Varianten ohne gelernten Suchschluessel (ab 0.102.0, Rueckmeldung KarloDerBaer 17.11.2026): Solche
-- Chancen konnte Broker nicht gezielt abfragen, sie blieben "ungeprueft", auch wenn sie laengst weg waren.
-- Die Browse-Suche nach dem Grundnamen liefert alle Varianten mit ihren Schluesseln:
--   Variante dabei   Schluessel gelernt, ab jetzt pruefen Erneuern und "Alle pruefen" sie wie jede andere Chance
--   nichts gefunden  oder alle Varianten mit Namen und diese nicht dabei: weg
--   sonst            (Namen vom Spiel noch nicht geladen) spaeter nochmal (Chances.lua C.NextLearn)
function R.LearnChance(key)
    local C = ns.Chances
    C.learnAt[key] = Now()
    C.learnTries[key] = (C.learnTries[key] or 0) + 1
    local job = { key = key, itemID = ns.Data.ItemID(key), sent = Now(), ev = {}, browse = true }
    R.pending = job
    R.lastSend = Now()
    local started = ns.Buy.FindKey(key, function(_, found)
        if R.pending == job then R.pending = nil end
        if ns.Buy.KnownKey(key) then
            C.learnTries[key] = nil
            mod:Dbg("Chancen: Schluessel gelernt " .. tostring(key))
        elseif #(found or {}) == 0 or C.AllNamed(found) then
            C.learnTries[key] = C.LEARN_TRIES   -- weg, nicht nochmal suchen
            C.Note(key, nil, {})
        end
        if C.Shown() then C.Refresh() end
    end)
    if not started and R.pending == job then R.pending = nil end
    return started
end

-- Warnton (ab 0.19 waehlbar, Kanal "Master" - hoerbar auch bei "Nur Warnton")
function R.PlayAlert(key)
    key = key or mod.db.radarSoundKey or "raid"
    if not PlaySound then return end
    for _, s in ipairs(R.SOUNDS) do
        if s.key == key then
            local id = (SOUNDKIT and SOUNDKIT[s.kit]) or s.id
            pcall(PlaySound, id, "Master")
            return
        end
    end
end

---------------------------------------------------------------------------
-- Kaufen
---------------------------------------------------------------------------
-- Menge fuer "Stapel": Stapelgroesse, hoechstens die Schnaeppchen-Menge
function R.StackQty(d)
    if not d or not d.commodity then return 1 end
    return math.min(d.stackQty or 1, d.qty or 1)
end

-- Menge je Art des Kaufs: "best" = was mit meinem Gold den hoechsten Gewinn bringt (Kaufknopf im Fokus),
-- "one" = 1 Stueck, "stack" = ab Gewinn bzw. bis ein Stapel, sonst alle des Schnaeppchens
function R.ModeQty(d, mode)
    if not d or d.gone then return 0 end
    if mode == "one" then return 1 end
    if mode == "best" then return (d.best and d.best.qty) or 0 end
    if mode == "stack" then
        local minQ = R.MinProfitQty(d)
        if minQ and minQ > 1 then return minQ end
        if d.commodity then return R.StackQty(d) end
        return 0
    end
    return d.qty or 1
end

-- kleinste Menge mit Gewinn (Markt: sonst verkauft das naechste Angebot billiger als ich gekauft habe)
function R.MinProfitQty(d)
    if not d then return nil end
    for n = 1, d.qty or 1 do
        local g = ns.Data.ProfitOf(d, n)
        if g and g > 0 then return n end
    end
    return nil
end

-- Auktionen fuer n Einzelgegenstaende, guenstigste zuerst: { { id, price }, ... }
function R.AuctionQueue(d, n)
    local q, rows = {}, {}
    for _, r in ipairs(d.rows or {}) do rows[#rows + 1] = r end
    table.sort(rows, function(a, b) return a.price < b.price end)
    for _, r in ipairs(rows) do
        for _, id in ipairs(r.ids or {}) do
            if #q >= n then return q end
            if not R.IsDead(id) then q[#q + 1] = { id = id, price = r.price } end   -- ab 0.179
        end
    end
    return q
end

---------------------------------------------------------------------------
-- ab 0.104 (Rueckmeldung KarloDerBaer 19.11.2026): Nach einem Kauf oder wenn das Angebot schon weg war, rechnete
-- der Kaufknopf bis zur naechsten Antwort mit den alten Preisstufen. Schnelles Nachklicken startete denselben
-- veralteten Kauf, das Spiel nannte einen hoeheren Preis, Broker brach ab. Mit eigenem Ziel fragte der Fokus danach
-- nicht einmal sofort neu ab. Jetzt:
--   gekauft   die gekaufte Menge kommt sofort aus den Stufen, gleich neu abfragen
--   weg       die guenstigste fremde Stufe faellt sofort weg, gleich neu abfragen, und der Stand gilt als veraltet:
--             der Kaufknopf zeigt "prueft ..." bis zur naechsten Antwort (hoechstens R.STALE_MAX Sekunden)
---------------------------------------------------------------------------
R.STALE_MAX = 3

local function CopyRows(rows)
    local out = {}
    for k, v in pairs(rows) do if type(k) ~= "number" then out[k] = v end end
    for i, r in ipairs(rows) do
        local c = {}
        for k, v in pairs(r) do c[k] = v end
        out[i] = c
    end
    return out
end

-- Kopie der Stufen ohne n Stueck der guenstigsten fremden Angebote (n = nil: die guenstigste fremde Stufe ganz)
function R.TakeRows(rows, n)
    local out = CopyRows(rows or {})
    local order = {}
    for _, r in ipairs(out) do if Num(r.price) and Num(r.qty) then order[#order + 1] = r end end
    table.sort(order, function(a, b) return a.price < b.price end)
    for _, r in ipairs(order) do
        if n ~= nil and n <= 0 then break end
        local free = r.qty - math.min(r.own or 0, r.qty)
        if free > 0 then
            local take = n == nil and free or math.min(free, n)
            r.qty = r.qty - take
            if n == nil then break end
            n = n - take
        end
    end
    return out
end

-- Stufen von key nach einem Kauf (n Stueck) oder "weg" (n = nil, stale = true) anpassen und gleich neu abfragen
function R.AfterBuy(key, n, stale)
    local B = ns.Buy
    local lv = B.live and B.live[key]
    if type(lv) == "table" and type(lv.rows) == "table" and (n == nil or n > 0) then
        local rows = R.TakeRows(lv.rows, n)
        B.live[key] = { rows = rows, t = lv.t, commodity = lv.commodity }
        local d = R.entries[key]
        if d and d.rows == lv.rows then d.rows = rows end
        lv = B.live[key]
    end
    if stale and type(lv) == "table" then
        lv.staleAt = Now()
        if C_Timer then C_Timer.After(R.STALE_MAX + 0.1, function() R.UpdateView() end) end
    end
    if R.focus and R.focus.key == key then R.focus.at = 0 end
    R.Wake()
end

-- Wartet der Stand von key auf eine frische Antwort?
function R.IsStale(key)
    local lv = key ~= nil and ns.Buy.live and ns.Buy.live[key]
    return type(lv) == "table" and lv.staleAt ~= nil and Now() - lv.staleAt < R.STALE_MAX
end

---------------------------------------------------------------------------
-- ab 0.179 (KarloDerBaer 13.12.2026): Einzelauktionen, die es nicht mehr gibt. Laut Kaufprotokoll lieferte das Spiel
-- nach einem Kauf anderer minutenlang dieselbe alte Liste. Jeder Klick bot auf dieselbe Auktion, das Spiel antwortete
-- nicht oder mit "Gegenstand nicht gefunden", und der Direktkauf kam nie weiter. Jetzt merkt sich Broker eine solche
-- Auktion R.DEAD_KEEP Sekunden lang und laesst sie aus den Stufen weg (Buy.ReadItemRows), der naechste Klick nimmt das
-- naechste Angebot. Tot ist eine Auktion nach einem dieser Fehler oder nach R.DEAD_TRIES Kaeufen ohne Antwort.
---------------------------------------------------------------------------
R.DEAD_KEEP = 600
R.DEAD_TRIES = 2
R.BID_QUIET = 1.5   -- ab 0.179.1: so lange keine Abfrage, nachdem ein Gebot in eine belegte Leitung kam
R.dead = {}      -- [auctionID] = Zeitpunkt
R.noAnswer = {}  -- [auctionID] = Kaeufe ohne Antwort

function R.MarkDead(id)
    if id == nil then return end
    R.dead[id] = Now()
    R.noAnswer[id] = nil
    R.Trace("dead auction=%s", B2S(id))
end

function R.IsDead(id)
    local t = id ~= nil and R.dead[id]
    if not t then return false end
    if Now() - t > R.DEAD_KEEP then R.dead[id] = nil; return false end
    return true
end

-- Fehlercodes des Spiels, nach denen eine Auktion nicht mehr zu kaufen ist (Werte aus Forever, Enum.AuctionHouseError)
function R.GoneCode(code)
    if not Num(code) then return false end
    local E = Enum and Enum.AuctionHouseError or {}
    for _, name in ipairs({ "ItemNotFound", "ItemNotAvailable", "AuctionNotFound" }) do
        if E[name] == code then return true end
    end
    return E.ItemNotFound == nil and code == 4
end

-- Auktion, auf die der Kauf gerade wartet (Einzelgegenstand), oder nil
local function WaitingAuction(job)
    if not (job and job.items and job.stage == "wait" and job.queue) then return nil end
    local a = job.queue[job.idx]
    return a and a.id or nil
end

local function JobTimer(job, sec)
    job.stamp = (job.stamp or 0) + 1
    local stamp = job.stamp
    if C_Timer then
        C_Timer.After(sec, function() if R.job == job and job.stamp == stamp then
            R.Trace("timeout")
            -- ab 0.179.1 nur, wenn das Gebot wirklich abgeschickt wurde (job.sent). Verworfene Gebote sagen nichts
            -- ueber die Auktion (Kaufprotokoll 23:52 Uhr: Auktion faelschlich als weg gemerkt).
            local id = job.sent and WaitingAuction(job) or nil
            if id ~= nil then
                R.noAnswer[id] = (R.noAnswer[id] or 0) + 1
                if R.noAnswer[id] >= R.DEAD_TRIES then R.MarkDead(id) end
            end
            job.failWhy = job.failWhy or "timeout"; R.FinishJob(job.done and job.done > 0) end end)
    end
end

-- ab 0.167 (KarloDerBaer 27.11.2026): Ein fehlgeschlagener Kauf steht kurz auf dem Kaufknopf (R.FAIL_SHOW Sekunden),
-- mit Grund: price (Preis nicht mehr verfuegbar), gone (Angebot nicht mehr da), timeout (keine Antwort des Spiels),
-- busy (Spiel ausgelastet), sonst allgemein. Der Knopf bleibt dabei frei. Die erste Antwort auf eine Abfrage, die nach
-- dem Fehlschlag abging, nimmt den Text sofort weg (R.ClearFail, meist nach hoechstens 0,7 Sek.). Dazu ein Ton, wenn
-- eingeschaltet (quickFailAlarm, quickFailSound).
R.FAIL_SHOW = 2.5
R.failNote = nil   -- { key, why, t, untilT }
function R.NoteFail(key, why)
    local t = Now()
    R.failNote = { key = key, why = why or "other", t = t, untilT = t + R.FAIL_SHOW }
    if mod.db.quickFailAlarm ~= false then R.PlayAlert(mod.db.quickFailSound or "raid") end
    if C_Timer then C_Timer.After(R.FAIL_SHOW + 0.05, function() R.UpdateView() end) end
end

-- Neue Antwort fuer key (Abfrage abgeschickt um sent): Fehlschlag nicht mehr zeigen
function R.ClearFail(key, sent)
    local f = R.failNote
    if f and f.key == key and (sent == nil or sent >= f.t) then R.failNote = nil end
end

-- Text des Fehlschlags fuer key, solange er gezeigt wird, sonst nil
function R.FailText(key)
    local f = R.failNote
    if not (f and key ~= nil and f.key == key and Now() < f.untilT) then return nil end
    return L["BUY_FAIL_" .. f.why:upper()] or L.BUY_FAIL_OTHER
end

-- Ein Klick: je nach Stand pruefen, Kauf starten oder bestaetigen
function R.BuyStep(d, mode)
    mode = mode or "one"
    if not d or d.gone or not AHOpen() then return end
    if Peon.InCombat and Peon.InCombat() then mod:Print(L.SELL_COMBAT); return end
    local ah = AHApi()
    local job = R.job
    -- Massenware: zweiter Klick bestaetigt
    R.Trace("click key=%s mode=%s job=%s stale=%s pending=%s", B2S(d.key), B2S(mode), B2S(job and job.stage), B2S(R.IsStale(d.key)),
        B2S(R.pending and math.floor((Now() - R.pending.sent) * 100) / 100))
    if job and job.stage == "confirm" and job.key == d.key and job.mode == mode then
        job.stage = "wait"
        local ok = pcall(ah.ConfirmCommoditiesPurchase, job.id, job.qty)
        R.Trace("confirm2 qty=%s ok=%s", B2S(job.qty), B2S(ok))
        if not ok then R.job = nil; mod:Print(L.BUY_FAILED) else JobTimer(job, R.RESULT_WAIT) end
        R.UpdateView()
        return
    end
    -- Einzelgegenstaende: naechste Auktion (ein Klick je Auktion, ab 0.19)
    if job and job.stage == "next" and job.key == d.key and job.mode == mode then
        job.idx = job.idx + 1
        local a = job.queue[job.idx]
        job.stage, job.sent = "wait", nil
        local ok = pcall(ah.PlaceBid, a.id, a.price)
        if not ok then job.failWhy = "gone"; R.FinishJob(job.done > 0); mod:Print(L.BUY_FAILED); return end
        JobTimer(job, R.RESULT_WAIT)
        R.UpdateView()
        return
    end
    if job then return end
    if R.IsStale(d.key) then return end   -- ab 0.104: erst die frische Antwort abwarten
    local id = ns.Data.ItemID(d.key)
    local qty = R.ModeQty(d, mode)
    if qty < 1 then return end
    if d.commodity then
        -- Der Preis vom Spiel ist die Pruefung, ob das guenstige Angebot noch da ist; Grenze = Preis des teuersten Stuecks
        local _, got, lastPrice = ns.Data.CostOf(d.rows or {}, qty)
        if got < 1 then R.MarkGone(d, L.RADAR_GONE_EMPTY); R.entries[d.key] = nil; R.Refresh(); return end
        local ready = not ah.IsThrottledMessageSystemReady or ah.IsThrottledMessageSystemReady()
        local ok = pcall(ah.StartCommoditiesPurchase, id, got)
        R.Trace("start id=%s qty=%s limit=%s ok=%s ready=%s", B2S(id), B2S(got), B2S(lastPrice), B2S(ok), B2S(ready))
        if not ok then mod:Print(L.BUY_FAILED); return end
        local expect = ns.Data.CostOf(d.rows or {}, got)
        R.job = { key = d.key, id = id, qty = got, limit = lastPrice, name = d.name, stage = "quote", kind = d.kind, mode = mode, t = Now(), done = 0,
                  expect = expect, target = d.ref, rows = d.rows }   -- ab 0.167 rows fuer den Smart-Teilkauf
    else
        -- Einzelgegenstand: nur mit frischer Pruefung kaufen, sonst erst pruefen
        if not d.live or not d.checked or Now() - d.checked > R.FRESH then
            R.Send(d.key, true)
            R.checking = d.key
            R.UpdateView()
            return
        end
        local queue = R.AuctionQueue(d, qty)
        if #queue == 0 then R.Send(d.key, true); R.UpdateView(); return end
        -- ab 0.179.1 (Kaufprotokoll 13.12.2026, 23:51 Uhr): Laeuft gerade eine Abfrage, verwirft das Spiel das Gebot
        -- ohne Antwort (kein ..._MESSAGE_QUEUED, Kauf nach 2 Sek. abgebrochen). Ein Kauf von Massenware wird dagegen
        -- in die Warteschlange gestellt. Ein Gebot geht nur aus einem echten Klick, vormerken geht nicht. Deshalb jetzt
        -- kein Gebot in eine belegte Leitung: der Knopf sagt "nochmal" und die Abfragen pausieren kurz, damit der
        -- naechste Klick durchgeht.
        local ready = not ah.IsThrottledMessageSystemReady or ah.IsThrottledMessageSystemReady()
        local busy = R.pending ~= nil and Now() - (R.pending.sent or 0) < R.BID_QUIET
        if busy or not ready then
            R.Trace("bid busy pending=%s ready=%s", B2S(busy), B2S(ready))
            R.quietUntil = Now() + R.BID_QUIET
            R.NoteFail(d.key, "busy")
            R.UpdateView()
            return
        end
        local ok = pcall(ah.PlaceBid, queue[1].id, queue[1].price)
        if not ok then mod:Print(L.BUY_FAILED); return end
        R.job = { key = d.key, items = true, queue = queue, idx = 1, qty = #queue, done = 0, cost = 0, name = d.name,
                  stage = "wait", kind = d.kind, mode = mode, t = Now(), target = d.ref }
    end
    R.job.quick = d.quick   -- ab 0.104: Kauf aus dem Schnellkauf (Bilanz)
    R.job.direct = (d.quick and d.buyKind == "normal") or nil   -- ab 0.179: Direktkauf (Menge statt Preisziel)
    -- ab 0.112 (Schnellkauf): mit "Durchschnitt zaehlt" gilt der Preis des Spiels, solange der Durchschnitt je Stueck
    -- hoechstens Kaufen bis ist, ohne Warnung. Max. Gold begrenzt den Gesamtpreis.
    if d.commodity and Num(d.avgLimit) then R.job.limit, R.job.avg = math.max(R.job.limit or 0, d.avgLimit), true end
    if Num(d.goldCap) then R.job.goldCap = d.goldCap end
    R.Trace("job limit=%s avg=%s gold=%s", B2S(R.job.limit), B2S(R.job.avg), B2S(R.job.goldCap))
    -- ab 0.130.3: Auf den Preis des Spiels nur R.QUOTE_WAIT Sek. warten (er kommt nach 0,15 bis 1,2 Sek.). Bisher
    -- 20 Sek., in denen weder Abfragen noch Klicks gingen, wenn das Spiel die Anfrage verworfen hatte.
    JobTimer(R.job, R.job.stage == "quote" and R.QUOTE_WAIT or R.RESULT_WAIT)
    R.UpdateView()
end

function R.OnPriceUpdated(unitPrice, totalPrice)
    local job = R.job
    R.Trace("quote unit=%s total=%s job=%s limit=%s", B2S(unitPrice), B2S(totalPrice), B2S(job and job.stage), B2S(job and job.limit))
    if not job or job.stage ~= "quote" then return end
    local tooHigh = Num(unitPrice) and unitPrice > job.limit
    local overGold = Num(job.goldCap) and Num(totalPrice) and totalPrice > job.goldCap
    -- ab 0.179 (KarloDerBaer 13.12.2026): Der Direktkauf kauft eine Menge, kein Preisziel. Laut Kaufprotokoll lieferte
    -- das Spiel minutenlang dieselbe alte Liste (11 Stueck zu 400), sein Preis war aber 409. Bis 0.178 brach jeder
    -- Klick mit "das guenstige Angebot ist weg" ab. Jetzt gilt im Direktkauf der Preis des Spiels: liegt der
    -- Gesamtpreis hoechstens um die Preistoleranz ueber dem erwarteten, kauft der Klick sofort, sonst kommt die
    -- Warnung mit dem neuen Preis und ein zweiter Klick kauft. Mehr als das eigene Gold geht nie raus (goldCap).
    if tooHigh and not overGold and job.direct then
        R.Trace("direct higher unit=%s limit=%s", B2S(unitPrice), B2S(job.limit))
        tooHigh = false
    end
    if tooHigh or overGold then
        -- nicht mehr so guenstig: Treffer neu pruefen lassen. Ab 0.111.1 ohne CancelCommoditiesPurchase (Versuch,
        -- KarloDerBaer 19.11.2026): laut Kaufprotokoll folgte jedem Abbruch 0,1 Sek. spaeter der Fehler Code 10
        -- ("Interner Auktionshausfehler"). Der Preis verfaellt ohne Bestaetigung von selbst.
        R.Trace("toohigh nocancel")
        R.buyUntil = nil
        R.NoteFail(job.key, "price")   -- ab 0.167
        if ns.Quick and ns.Quick.PortionLearn then ns.Quick.PortionLearn(job, "high", unitPrice) end   -- ab 0.167
        ns.Say("buy", L.RADAR_GONE:format(job.name))
        R.MarkGone(R.entries[job.key], L.RADAR_GONE_PRICE:format(Money(unitPrice)))
        R.entries[job.key] = nil
        R.job = nil
        if ns.Quick and ns.Quick.OnFailed then ns.Quick.OnFailed(job) end   -- ab 0.111
        R.AfterBuy(job.key, nil, true)   -- ab 0.104
        R.Refresh()
        return
    end
    job.total, job.unit = totalPrice, unitPrice
    -- ab 0.66: Gesamtpreis hoeher als erwartet -> Warnung vor dem zweiten Klick (Konzept 6.1)
    job.warn = (not job.avg and Num(totalPrice) and Num(job.expect) and job.expect > 0 and totalPrice > job.expect * (1 + R.PriceTol())) or nil
    job.stage = "confirm"
    JobTimer(job, 20)   -- ab 0.130.3: Zeit fuer den zweiten Klick (nur mit Warnung), danach R.RESULT_WAIT
    -- ab 0.91: Kauf aus dem Fokus mit einem Klick (Fehlerbericht 24). Nur der Start des Kaufs braucht einen echten
    -- Klick (StartCommoditiesPurchase HasRestrictions), die Bestaetigung nicht (AuctionHouseDocumentation.lua, Zweig
    -- forever). Ist der Gesamtpreis hoeher als erwartet, bleibt es beim zweiten Klick mit Warnung.
    if job.mode == "best" and not job.warn then   -- ab 0.182 ohne Pakete
        job.stage = "wait"
        local ok = pcall(AHApi().ConfirmCommoditiesPurchase, job.id, job.qty)
        R.Trace("confirm qty=%s ok=%s", B2S(job.qty), B2S(ok))
        if not ok then R.job = nil; mod:Print(L.BUY_FAILED) else JobTimer(job, R.RESULT_WAIT) end
    end
    R.UpdateView()
end

-- Kauf fertig (oder abgebrochen): fuers Buch vermerken, Haendlerware merken, Rest neu pruefen lassen
function R.FinishJob(ok)
    local job = R.job
    if not job then return end
    R.job = nil
    R.Trace("finish ok=%s stage=%s", B2S(ok), B2S(job.stage))
    if ns.Quick then ns.Quick.hold = nil end   -- ab 0.114: nach dem Kauf sofort wieder abfragen
    local n = job.items and job.done or (ok and job.qty or 0)
    if n == 0 and ns.Quick and ns.Quick.OnFailed then ns.Quick.OnFailed(job) end   -- ab 0.111
    if n == 0 then R.NoteFail(job.key, job.failWhy) end   -- ab 0.167
    local cost = job.items and job.cost or (job.total or job.price)
    if n > 0 then
        ns.Say("buy", L.BUY_DONE:format(n, job.name, cost and Money(cost) or "?"))
        if ns.Quick then ns.Quick.OnBought(job, n, cost) end   -- ab 0.104
        -- ab 0.67 (H3): ein Aufkauf wird ein Posten zum Einstellen (kommt per Post)
        -- ab 0.70 auch ein Kauf mit eigenem Ziel im Fokus
        -- ab 0.91 nur, wenn fuer den Gegenstand eingeschaltet (Lots.Wanted, Standard aus)
        -- ab 0.97.1 jede Art ausser Haendlerware: Kaeufe aus Chancen (spec) und Markt-Schnaeppchen fehlten, obwohl
        -- der Haken im Fokus gesetzt war
        -- ab 0.106 nicht aus dem Schnellkauf (dort gibt es den Haken nicht)
        if job.kind ~= "vendor" and not job.quick and ns.Lots and ns.Lots.Wanted(job.key) then ns.Lots.Add(job.key, n, cost, job.target, "radar") end
    end
    -- Rest pruefen lassen: Treffer bleibt, bis die naechste Abfrage zeigt, was noch da ist
    local d = R.entries[job.key]
    if n > 0 and d and (d.qty or 0) > n then
        d.qty, d.live, d.tries, d.checked = d.qty - n, false, 0, nil
        if R.focus and R.focus.key == job.key then R.focus.at = 0 end
        R.Wake()
    elseif n > 0 or not ok then
        if d and not ok then d.live, d.tries, d.checked = false, 0, nil; R.Wake()
        else
            if d and n > 0 then R.MarkGone(d, L.RADAR_GONE_BOUGHT) end
            R.entries[job.key] = nil
        end
    end
    -- ab 0.104: Stufen sofort anpassen (Einzelgegenstaende sind schon aus den Stufen genommen), gleich neu abfragen.
    -- Fehlgeschlagen: Stand gilt als veraltet, bis die naechste Antwort da ist.
    R.AfterBuy(job.key, (not job.items and ok) and n or 0, not ok)
    R.Refresh()
end

-- Massenware gekauft / fehlgeschlagen; Einzelgegenstand: eine Auktion gekauft (auctionID)
function R.OnBought(ok, auctionID)
    local job = R.job
    if not job then return end
    if job.items then
        if not ok then job.failWhy = "gone"; R.FinishJob(false); mod:Print(L.BUY_FAILED); return end
        local a = job.queue[job.idx]
        if job.stage ~= "wait" or (auctionID ~= nil and a and a.id ~= auctionID) then return end   -- nicht unsere Auktion
        job.done, job.cost = job.done + 1, job.cost + (a and a.price or 0)
        -- gekaufte Auktion aus den Stufen nehmen, damit Kosten und Gewinn der Knoepfe stimmen
        local d = R.entries[job.key]
        if d and a then
            for _, r in ipairs(d.rows or {}) do
                for i, id in ipairs(r.ids or {}) do
                    if id == a.id then table.remove(r.ids, i); r.qty = math.max(0, r.qty - 1); break end
                end
            end
        end
        if job.idx < #job.queue then
            job.stage = "next"
            JobTimer(job, 60)
            R.Refresh()
        else
            R.FinishJob(true)
        end
        return
    end
    if not ok then mod:Print(L.BUY_FAILED); job.failWhy = "gone" end
    -- ab 0.167: Smart-Teilkauf lernt aus Kauf und Fehlschlag nach der Bestaetigung
    if ns.Quick and ns.Quick.PortionLearn and job.stage == "wait" then ns.Quick.PortionLearn(job, ok and "won" or "lost") end
    R.FinishJob(ok)
end

function R.OnError(code)
    if R.job then
        local job = R.job
        if R.GoneCode(code) then R.MarkDead(WaitingAuction(job)) end   -- ab 0.179
        job.failWhy = job.failWhy or "gone"
        R.FinishJob(job.items and job.done > 0)
        mod:Print(L.BUY_FAILED)
        R.Refresh()
    end
end

---------------------------------------------------------------------------
-- Anzeige
---------------------------------------------------------------------------
-- ab 0.69: die Liste nur neu fuellen, wenn sie zu sehen ist (im Fokus kostete das bei jeder Antwort Zeit).
-- Ab 0.105 ist das die gemeinsame Liste im Reiter Chancen.
function R.Refresh()
    local C = ns.Chances
    -- ab 0.120: nur die Zeilen des offenen Unterreiters (bis 0.119 standen hier alle, auch Spekulationen im Aufkauf)
    if C and C.list and C.Shown() then
        local tab = C.Tab()
        if tab ~= "quick" then R.Perf("liste", function() C.list:SetData(C.TabRows(tab)) end) end
    end
    R.UpdateView()
end

---------------------------------------------------------------------------
-- Zeitmessung (ab 0.69): wie lange brauchen die Teile je Antwort? /broker pruefen zeit zeigt und leert sie.
---------------------------------------------------------------------------
R.perf = {}
function R.Perf(name, fn, ...)
    local clock = rawget(_G, "debugprofilestop")
    if not clock then return fn(...) end
    local t0 = clock()
    local a, b, c = fn(...)
    local ms = clock() - t0
    local p = R.perf[name]
    if not p then p = { n = 0, sum = 0, max = 0 }; R.perf[name] = p end
    p.n, p.sum = p.n + 1, p.sum + ms
    if ms > p.max then p.max = ms end
    return a, b, c
end

function R.PerfReport()
    local names = {}
    for k in pairs(R.perf) do names[#names + 1] = k end
    table.sort(names)
    if #names == 0 then mod:Print(L.PERF_NONE); return end
    mod:Print(L.PERF_HEAD)
    for _, k in ipairs(names) do
        local p = R.perf[k]
        mod:Print(L.PERF_LINE:format(k, p.n, p.sum / math.max(1, p.n), p.max))
    end
    R.perf = {}
end

function R.SignedMoney(v)
    if not v then return "" end
    if v < 0 then return RED .. "−" .. Money(-v) .. "|r" end
    return GREEN .. "+" .. Money(v) .. "|r"
end

-- Text des Kaufknopfs, solange ein Kauf laeuft (Bestaetigen / Weiter)
function R.JobText(job)
    if job.stage == "confirm" then return L.RADAR_CONFIRM_SHORT end
    if job.stage == "next" then return L.RADAR_BTN_NEXT:format(#job.queue - job.idx) end
    return L.RADAR_BUYING
end

-- Stand in der oberen Zeile
-- Auswahl des Radar-Scans (ab 0.71)
function R.MODES()
    return { { "watch", L.RADAR_MODE_WATCH }, { "mass", L.RADAR_MODE_MASS }, { "all", L.RADAR_MODE_ALL } }
end

function R.ModeText()
    for _, m in ipairs(R.MODES()) do if m[1] == (mod.db.radarScanMode or "watch") then return m[2] end end
    return L.RADAR_MODE_WATCH
end

function R.StatusText()
    local st
    if ns.Scan.state then
        st = ORANGE .. L.RADAR_FULLSCAN .. "|r"
    elseif R.running then
        local mins = math.max(1 / 60, (Now() - R.stats.t0) / 60)
        local sc = R.search
        st = GREEN .. L.RADAR_SCAN_STATUS:format(R.ModeText(), math.floor(R.stats.sent / mins + 0.5), sc and sc.done or 0,
            sc and #sc.keys or 0) .. "|r"
    else
        local market = ns.Data.Market()
        local at = market and ns.Data.DataAt(market)
        if not at then st = ORANGE .. L.MM_NO_SCAN .. "|r"
        else st = GREY .. L.RADAR_STAND:format(ns.Scan.Age(at)) .. "|r" end
    end
    if R.renewEvery and R.Renewing() and not ns.Scan.state then
        st = st .. "  " .. GREY .. L.RADAR_RENEW_STATUS:format(math.floor(R.renewEvery + 0.5)) .. "|r"
    end
    if not AHOpen() then st = st .. "  " .. ORANGE .. L.ST_NOT_LIVE .. "|r" end
    return st
end

function R.UpdateView()
    if ns.Focus and ns.Focus.Update and ns.Focus.Shown() then R.Perf("fokus", ns.Focus.Update) end
    if ns.SellPage and ns.SellPage.Shown() then R.Perf("verkaufen", ns.SellPage.Update) end   -- ab 0.141
    if ns.Chances and ns.Chances.UpdateView then ns.Chances.UpdateView() end   -- ab 0.105: Scan-Knopf und Stand dort
end

-- kurze Altersangabe fuer die Spalte "Gesehen": "12 s", "40 Min.", "3 Std.", "2 T."
function R.ShortAge(sec)
    if type(sec) ~= "number" then return L.RADAR_SCAN end
    sec = math.max(0, math.floor(sec))
    if sec < 60 then return L.RADAR_AGO:format(sec) end
    if sec < 3600 then return L.RADAR_AGO_MIN:format(math.floor(sec / 60)) end
    if sec < 48 * 3600 then return L.RADAR_AGO_H:format(math.floor(sec / 3600)) end
    return L.RADAR_AGO_D:format(math.floor(sec / 86400))
end

function R.RequestName(id)
    if not id or not (C_Item and C_Item.RequestLoadItemDataByID) then return end
    R.nameWait = R.nameWait or {}
    if R.nameWait[id] then return end
    R.nameWait[id] = true
    pcall(C_Item.RequestLoadItemDataByID, id)
end

function R.OnItemInfo(id)
    if not R.nameWait or not R.nameWait[id] then return end
    R.nameWait[id] = nil
    local D, changed = ns.Data, false
    for _, tbl in ipairs({ R.entries, R.gone }) do
        for key, d in pairs(tbl or {}) do
            if d.noName and D.ItemID(key) == id then
                local name = D.ItemName(key, D.Lookup(key))
                if name then
                    d.name, d.noName = name, nil
                    if not d.quality and C_Item and C_Item.GetItemQualityByID then
                        local ok, q = pcall(C_Item.GetItemQualityByID, id)
                        if ok and type(q) == "number" then d.quality = q end
                    end
                    d.icon = d.icon or ns.Buy.Icon(id)
                    changed = true
                end
            end
        end
    end
    if changed and ns.Chances and ns.Chances.list and not R.nameRefresh then
        -- mehrere Namen kommen meist kurz nacheinander: einmal gesammelt auffrischen
        R.nameRefresh = true
        local function Go() R.nameRefresh = nil; R.Refresh() end
        if C_Timer and C_Timer.After then C_Timer.After(0.2, Go) else Go() end
    end
end

-- Tooltip einer Zeile (ab 0.57): Blizzards normaler Tooltip mit Brokers Zeilen (Umschalt fuer mehr), darunter die
-- Angaben des Radars. Die Radar-Zeilen haengt Tooltip.lua bei jedem Neuaufbau unten an (T.SetExtra), auch nach Umschalt.
function R.RowTooltip(row, r)
    W.ShowItemTooltip(row, r.key, function(tt) R.TipLines(tt, r) end)   -- ab 0.131 der gemeinsame Weg
end

function R.TipLines(GameTooltip, r)
    -- ab 0.120: die Art (die Spalte Art im Reiter Chancen entfaellt)
    local kind = L["RADAR_KIND_" .. tostring(r.kind):upper()]
    if kind then GameTooltip:AddLine(kind, 1, 0.82, 0) end
    if r.kind == "market" then
        GameTooltip:AddLine(L.RADAR_TT_DATA:format(r.scans or 0, tonumber(mod.db.dealDays) or 7), 0.7, 0.7, 0.7)
        GameTooltip:AddLine(L.RADAR_TT_RESALE2:format(Money(r.ref or 0)), 0.7, 0.7, 0.7)
        -- Absatz (ab 0.26): Menge hoechstens Absatz je Std. x dealHold
        if r.sales and r.salesCap then
            GameTooltip:AddLine(L.RADAR_TT_SALES:format(ns.Sales.PerHourText(r.sales), r.salesCap, tonumber(mod.db.dealHold) or 48), 0.7, 0.7, 0.7)
        elseif r.salesUnknown then
            GameTooltip:AddLine(L.RADAR_TT_NOSALES, 1, 0.6, 0.2)
        end
    elseif r.kind == "buyout" then
        GameTooltip:AddLine(L.RADAR_TT_BUYOUT:format(Money(r.limit or 0), Money(r.ref or 0)), 0.7, 0.7, 0.7)
        GameTooltip:AddLine(L.RADAR_TT_SELLS:format(ns.Buyout.HoursText(r.hours)), 0.7, 0.7, 0.7)
        for _, w in ipairs(r.riskWhy or {}) do GameTooltip:AddLine("- " .. w, 1, 0.82, 0) end
    else
        GameTooltip:AddLine(L.RADAR_TT_VENDOR:format(Money(r.ref or 0)), 0.7, 0.7, 0.7)
    end
    if r.best and r.best.qty > 0 and r.best.qty < (r.qty or 0) then
        GameTooltip:AddLine(L.RADAR_TT_MINE:format(r.best.qty, Money(r.best.cost or 0), Money(r.best.gain or 0)), 0.7, 0.7, 0.7)
    end
    GameTooltip:AddLine(L.RADAR_TT_TOTAL:format(r.qty or 0, Money(r.cost or 0), Money(r.gain or 0)), 0.7, 0.7, 0.7)
    if r.cant then GameTooltip:AddLine(L.RADAR_TT_CANT2, 1, 0.5, 0.2) end
    if r.gone then GameTooltip:AddLine(L.RADAR_TT_GONE:format(tostring(r.goneWhy)), 1, 0.6, 0.2, true) end
end

R.RISK_COLOR = { low = GREEN, mid = "|cffffd100", high = RED }

-- Reiter geoeffnet: Treffer aus dem Scan laden und gleich einmal live pruefen
-- Ab 0.56: Treffer nur neu aus der Datenbank laden, wenn es einen neuen Scan gibt (oder Markt bzw. Altersgrenze
-- gewechselt haben). Das Laden geht alle Gegenstaende des Marktes durch und liess den Wechsel auf den Reiter haengen.
-- Bis 0.56 zusaetzlich alle 2 Minuten, ab 0.57 nur noch nach einem Scan (KarloDerBaer). Live gepruefte Treffer
-- aktualisiert der Radar-Scan ohnehin selbst.
function R.LoadIfStale()
    local market = ns.Data.Market()
    local l = R.loaded
    if l and l.market == market and l.scan == (market and market.lastScan) and l.age == R.MaxAge() then return false end
    R.LoadFromScan()
    return true
end

-- Reiter Chancen geoeffnet: Treffer aus der Datenbank, ohne Live-Pruefung
function R.Open()
    R.LoadIfStale()
    R.Refresh()
    R.Wake()   -- ab 0.71: Erneuern der gezeigten Moeglichkeiten
end

function R.Init()
    -- "Nur Warnton" (0.16 bis 0.63) entfaellt. Nach einem Absturz gemerkte Tonwerte einmal zurueckstellen.
    local saved = mod.acc.radarMuteSaved
    if type(saved) == "table" then
        local cv = rawget(_G, "C_CVar")
        for name, value in pairs(saved) do
            if cv and cv.SetCVar then pcall(cv.SetCVar, name, value) elseif SetCVar then pcall(SetCVar, name, value) end
        end
        mod.acc.radarMuteSaved = nil
    end
    pcall(mod.RegisterEvent, mod, "GET_ITEM_INFO_RECEIVED", function(_, id) mod:Call("Radar", R.OnItemInfo, id) end)   -- ab 0.57
    mod:RegisterEvent("PLAYER_MONEY", function() if R.Active() then R.Refresh() end end)
    mod:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED", function(_, itemID) OnResults(true, itemID) end)
    mod:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED", function(_, itemKey) OnResults(false, itemKey) end)
    -- weitere Teile der Ergebnisse (ab 0.20.1)
    pcall(mod.RegisterEvent, mod, "COMMODITY_SEARCH_RESULTS_ADDED", function(_, itemID) OnResults(true, itemID) end)
    pcall(mod.RegisterEvent, mod, "ITEM_SEARCH_RESULTS_ADDED", function(_, itemKey) OnResults(false, itemKey) end)
    mod:RegisterEvent("COMMODITY_PRICE_UPDATED", function(_, unit, total)
        -- ab 0.166.1 nur fuer Kaeufe in Blizzards Fenster. Eigene Kaeufe haelt R.job mit eigener Wartezeit, die
        -- 15 Sek. hielten sonst die Abfragen an, wenn kein Ergebnis kam.
        if not R.job then R.buyUntil = Now() + R.BUY_HOLD end
        R.OnPriceUpdated(unit, total)
    end)
    mod:RegisterEvent("COMMODITY_PURCHASE_SUCCEEDED", function() R.Trace("ev purchase_ok"); R.buyUntil = nil; R.OnBought(true) end)
    mod:RegisterEvent("COMMODITY_PURCHASE_FAILED", function() R.Trace("ev purchase_failed"); R.buyUntil = nil; R.OnBought(false) end)
    mod:RegisterEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", function(_, auctionID) R.OnBought(true, auctionID) end)
    mod:RegisterEvent("AUCTION_HOUSE_SHOW_ERROR", function(_, code)
        R.Trace("ev error code=%s job=%s pending=%s", B2S(code), B2S(R.job and R.job.stage),
            B2S(R.pending and math.floor((Now() - R.pending.sent) * 100) / 100))
        R.stats.errors = R.stats.errors + 1; R.LogAHError(code); R.OnError(code)
        -- ab 0.130.2 (Kaufprotokoll 21.11.2026): Nach einem fehlgeschlagenen Kauf beantwortet das Spiel das folgende
        -- "Neu laden" mit diesem Fehler. Bisher wartete der Fokus 1 Sek. und schaltete dann auf die Suche um. Die
        -- lieferte die alte Liste mit den laengst verkauften billigen Angeboten, der Kaufknopf wurde frei und der
        -- naechste Klick war zu teuer. Jetzt gilt die Abfrage als beendet, der Fokus bleibt bei Neu laden.
        local p = R.pending
        if p and p.focus and not p.browse and not p.forBuy then
            R.Trace("focus retry")
            R.pending = nil
        end
    end)
    -- Bremse des Spiels (aus dem modernen Auktionshaus; in Forever unbekannt, deshalb geschuetzt)
    pcall(mod.RegisterEvent, mod, "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function()
        R.stats.dropped = R.stats.dropped + 1
        if R.pending then R.pending = nil end
        -- ab 0.130.3 (Kaufprotokoll 22.11.2026): Bei belegter Bremse stellt das Spiel den Start des Kaufs in die
        -- Warteschlange und kann ihn dort verwerfen. Dann kommt nie ein Preis, der Kauf hing 20 Sek. und mit ihm
        -- alle Abfragen. Jetzt gilt er sofort als fehlgeschlagen, der Fokus fragt gleich neu ab.
        local job = R.job
        if job and job.stage == "quote" then
            R.Trace("dropped quote")
            job.failWhy = "busy"
            R.FinishJob(false)
            mod:Print(L.BUY_FAILED)
            R.Refresh()
        end
    end)
    -- Fehlersuche: welche Ereignisse kamen waehrend einer Abfrage (landet bei "ohne Antwort" in radarStats.timeoutLog)
    local short = { AUCTION_HOUSE_THROTTLED_MESSAGE_SENT = "S", AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED = "R",
        AUCTION_HOUSE_THROTTLED_SYSTEM_READY = "B", AUCTION_HOUSE_NEW_RESULTS_RECEIVED = "N",
        COMMODITY_SEARCH_RESULTS_UPDATED = "C", ITEM_SEARCH_RESULTS_UPDATED = "I",
        COMMODITY_SEARCH_RESULTS_ADDED = "CA", ITEM_SEARCH_RESULTS_ADDED = "IA" }
    for ev, tag in pairs(short) do
        pcall(mod.RegisterEvent, mod, ev, function(_, arg)
            local p = R.pending
            if not p or #p.ev >= 12 then return end
            local id = type(arg) == "table" and arg.itemID or arg
            p.ev[#p.ev + 1] = id ~= nil and (tag .. ":" .. tostring(id)) or tag
            -- neues Ergebnis fuer genau diesen Gegenstand, aber kein ..._RESULTS_UPDATED: nachsehen
            if tag == "N" and id == p.itemID and C_Timer then
                C_Timer.After(0.2, function() if R.pending == p and not p.forBuy and R.FromCache(p) then
                    R.pending = nil; R.stats.cached = (R.stats.cached or 0) + 1 end end)
            end
        end)
    end
    mod:RegisterEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_SENT", function()
        -- ab 0.166.1: Bestaetigung oder Gebot ist unterwegs, das Ergebnis kommt gleich (Broker fragt solange nichts ab)
        local job = R.job
        if job and job.stage == "wait" and not job.sent then
            job.sent = true
            JobTimer(job, R.SENT_WAIT)
        end
        if R.pending then
            R.stats.gameSent = (R.stats.gameSent or 0) + 1
            if R.lastLog then R.lastLog.sent = true end
        end
    end)
    pcall(mod.RegisterEvent, mod, "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED", function() R.stats.queued = R.stats.queued + 1 end)
    mod:RegisterEvent("AUCTION_HOUSE_CLOSED", function() R.Halt(); R.job = nil; R.buyUntil = nil end)
    mod:On("SCAN_DONE", function()
        if R.Shown() then R.Open() elseif R.Active() then R.LoadIfStale(); R.Refresh() end
    end)
end

---------------------------------------------------------------------------
-- R.Shown() = die Liste des Radars ist zu sehen, ab 0.105 im Reiter Chancen. R.Active() = Chancen, Fokus oder
-- Beobachten ist zu sehen (dann laufen Abfragen).
---------------------------------------------------------------------------
function R.Shown()
    return R.ChancesShown()
end

function R.Active()
    -- ab 0.142: auch die Seite Verkaufen (vorher hielt die Abfrage dort sofort wieder an)
    return R.Shown() or (ns.Focus ~= nil and ns.Focus.Shown()) or R.WatchShown() or (ns.SellPage ~= nil and ns.SellPage.Shown())
end

-- Treffer, die das Radar gerade zeigen wuerde (fuer die Zahl am Reiter)
function R.CountHits()
    local n, budget = 0, R.Budget()
    for _, d in pairs(R.entries) do
        if R.Visible(d, budget) then n = n + 1 end
    end
    return n
end

-- Naechste Chance nach der im Fokus (hoechster Gewinn zuerst, am Ende wieder von vorn)
function R.NextChance(key)
    local rows, budget = {}, R.Budget()
    for _, d in pairs(R.entries) do
        if R.Visible(d, budget) and not d.cant then rows[#rows + 1] = d end
    end
    table.sort(rows, function(a, b)
        if (a.showGain or 0) ~= (b.showGain or 0) then return (a.showGain or 0) > (b.showGain or 0) end
        return tostring(a.key) < tostring(b.key)
    end)
    if #rows == 0 then return nil end
    for i, d in ipairs(rows) do
        if d.key == key then return rows[(i % #rows) + 1] end
    end
    return rows[1]
end

-- Tastenbelegungen (Bindings.xml): Chance im Fokus kaufen, naechste Chance in den Fokus
function PeonBroker_RadarBuy()
    local F = ns.Focus
    if not (F and F.Shown() and F.key ~= nil) then return end
    F.Buy()   -- ab 0.104: genau das, was der Kaufknopf zeigt (vorher nur Chancen aus dem Radar)
end

-- ab 0.167 (Wunsch KarloDerBaer): Lockangebot einstellen, wie der Knopf Einstellen im Einkaufen. Ein Tastendruck
-- zaehlt fuer das Spiel wie ein Klick (Einstellen braucht einen echten Klick).
function PeonBroker_BaitPost()
    local F = ns.Focus
    if not (F and F.Shown() and F.key ~= nil and ns.Quick and ns.Quick.On()) then return end
    local b = F.quick and F.quick.post
    if b and b.IsEnabled and not b:IsEnabled() then return end
    mod:Call("Schnellkauf", ns.Quick.Post)
end

-- ab 0.167: naechster oder vorheriger Gegenstand aus Beobachten im Einkaufen (Side.WatchStep)
function PeonBroker_WatchStep(dir)
    if ns.Side and ns.Side.WatchStep then return ns.Side.WatchStep(tonumber(dir) or 1) end
end

function PeonBroker_RadarNext()
    if not R.Active() then return end
    local d = R.NextChance(ns.Focus and ns.Focus.key)
    if d then mod:Call("Sprung", ns.Go.Focus, d) end
end

