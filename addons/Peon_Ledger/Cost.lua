-- Peon_Ledger - Cost.lua
-- Kostenrechnung. Ab 0.20 (Konzept Peon_Ledger_Durchschnitt.md, KarloDerBaer 16.12.2026): Durchschnittskosten je
-- Charakter statt Posten. Je Charakter und Gegenstand ein Bestand mit Kosten (Felder n, k, b, a, hf, hn, s, siehe
-- unten), Kosten je Stueck = k / n. Ein Abgang nimmt von jedem Feld seinen Anteil mit. Bestand 0 heisst Kosten 0.
-- Die Einstellung Reihenfolge (neueste oder aelteste zuerst, ab 0.14.3) entfaellt.
-- Post an eigene Twinks nimmt den Anteil mit, er liegt bis zum Abholen in st.transit[Empfaenger].
--
-- Gerechnet wird durch Nachspielen: Anfangsbestand (Inventur je Charakter und Ort, Startbestand mit Kosten 0) und
-- alle Bewegungen (Moves.lua) in zeitlicher Reihenfolge. Das Ergebnis wird zwischengespeichert und bei jeder neuen
-- Bewegung verworfen (ns.Cost.dirty). Werden Bewegungen nach 90 Tagen zu Wochensummen, uebernimmt Absorb ihren Stand
-- vorher in realms[Realm].lotBase (ab 0.20 in der Form C.BASE_V, aeltere Staende rechnet C.ConvertBase einmal um).
--
-- fee[itemID] = Einzahlung laufender Auktionen (ab 0.21, Konzept D). Verkauft: Sie kommt mit dem Erloes zurueck und ist
-- weder Kosten noch Gewinn. Abgelaufen oder abgebrochen: Sie ist verloren und kommt mit den Abbruchkosten in die Kosten
-- k des Gegenstands, ohne Bestand ist sie sofort Verlust (r.lost). Bis 0.20 offene Gebuehren fuer den naechsten Verkauf.
-- res[Eintrag] = Ergebnis je Bewegung: { sale, cost, fee, profit, miss, special } | { use } | { unit } | { general } | { mat } | { gone }
--
-- Ab 0.15 (Konzept Peon_Ledger_Buch_AH.md): b = Beute in Stueck, a = Kosten aus Kaeufen im Auktionshaus. Hergestelltes
-- bekommt den Beuteanteil nach Marktwert des erbeuteten Materials gegen die Kosten des gekauften. Ein Verkauf teilt
-- sich nach dem Beuteanteil der Stuecke: Handelsteil (Handelsgewinn) und Beuteteil (Verkauf Beute). Ab 0.22 ist der
-- Gewinn Erloes minus Kosten, der Beuteanteil teilt ihn nur noch fuer die Zeilen "davon Handel" und "davon Beute" auf.
-- Ab 0.17 (Konzept Peon_Broker_Marktvergleich.md, KarloDerBaer 20.11.2026): Markttausch. Bewegungen im Auktionshaus
-- tragen das Haus (e.h = "f" eigene Fraktion, "n" neutral, Moves.lua), der Bestand zaehlt die gekauften Stueck je Haus
-- (hf, hn). Wird ein Stueck im anderen Haus verkauft, als es gekauft wurde, ist es ein Markttausch: Der Verkauf traegt
-- dann swap = { n, profit } (Stueck und ihr Anteil am Handelsgewinn), das Buch zeigt ihn als eigene graue Zeile.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local C = {}
ns.Cost = C

C.CRAFT_CARRY = 30     -- Sekunden: Material und Ergebnis beim Herstellen gehoeren zusammen
C.MATCH_DAYS = 7       -- Gold eines Auktionskaufs und Gegenstand aus der Post
C.dirty = true

local function Num(v) return type(v) == "number" and not Peon.IsSecret(v) end

-- Marktwert je Stueck: Zeile 1 des Broker-Tooltips, sonst Haendlerpreis; nil wenn unbekannt
-- ab 0.17.2: waehrend einer Rechnung (C.mv) je Gegenstand nur einmal fragen. Beim Nachspielen kamen dieselben
-- Gegenstaende hunderte Male (echte Daten: 483 Abfragen fuer 21 Gegenstaende), jede Abfrage geht an Broker.
function C.MarketValue(id)
    local mv = C.mv
    if mv and id ~= nil and mv[id] ~= nil then return mv[id] or nil end
    local v = ns.Value and ns.Value(id, 1)
    if not (Num(v) and v > 0) then
        local p = ns.Moves.SellPrice and ns.Moves.SellPrice(id)
        v = (Num(p) and p > 0) and p or nil
    end
    if mv and id ~= nil then mv[id] = v or false end
    return v
end

-- fn mit gemerkten Marktwerten ausfuehren (verschachtelt: der aeussere Aufruf merkt)
function C.WithValues(fn, ...)
    if C.mv then return fn(...) end
    C.mv = {}
    local r = { pcall(fn, ...) }
    C.mv = nil
    if not r[1] then error(r[2], 0) end
    return unpack(r, 2, table.maxn(r))
end

---------------------------------------------------------------------------
-- Bestand mit Kosten (ab 0.20, Konzept Peon_Ledger_Durchschnitt.md)
---------------------------------------------------------------------------
-- Je Charakter und Gegenstand ein Eintrag st.chars[Name].stock[itemID] = { n, k, b, a, hf, hn, s, at }:
--   n = Stueck, k = Kosten aller Stuecke zusammen (Kupfer), b = davon Beute in Stueck, a = davon Kosten aus Kaeufen im
--   Auktionshaus, hf / hn = Stueck aus Kaeufen im eigenen / neutralen Haus (Markttausch), s = Stueck aus dem
--   Startbestand, at = Zeit des letzten Kaufs im Auktionshaus (fuer "davon in laufenden Auktionen" im Buch).
-- Durchschnitt = k / n. Ein Abgang von q Stueck nimmt von jedem Feld den Anteil q / n mit. Faellt n auf 0, ist der
-- Eintrag weg (alle Felder 0).
local function NewState()
    return { chars = {}, transit = {}, craft = {}, trade = {}, res = {}, general = 0, seq = 0, touch = {}, touchAll = {}, at = {} }
end

-- Tabellen eines Charakters (ohne den Teilstand zu wechseln)
local function Char(st, c)
    c = c or "?"
    local x = st.chars[c]
    if not x then x = { stock = {}, fee = {}, buy = {}, soldQ = {}, pre = {}, listed = {} }; st.chars[c] = x end
    x.listed = x.listed or {}
    return x
end

-- Teilstand eines Charakters waehlen: st.stock, st.fee, st.buy, st.soldQ, st.pre zeigen auf seine Tabellen
local function Sub(st, c)
    c = c or "?"
    local x = Char(st, c)
    st.stock, st.fee, st.buy, st.soldQ, st.pre, st.cur = x.stock, x.fee, x.buy, x.soldQ, x.pre, c
    st.listed = x.listed
    return x
end
C.Sub = Sub

C.FIELDS = { "n", "k", "b", "a", "hf", "hn", "s" }
local FIELDS = C.FIELDS

-- Stueck des aktuellen Charakters (ab 0.16.3)
local function Stock(st, id)
    local rec = id and st.stock[id]
    return rec and rec.n or 0
end

-- Teil eines Eintrags dazulegen (Felder wie oben, fehlende = 0). into = Tabelle je itemID
local function Merge(into, id, part)
    if not id or type(part) ~= "table" or not Num(part.n) or part.n <= 0 then return nil end
    local rec = into[id]
    if not rec then rec = { n = 0, k = 0, b = 0, a = 0, hf = 0, hn = 0, s = 0 }; into[id] = rec end
    for _, f in ipairs(FIELDS) do
        local v = part[f]
        if Num(v) and v ~= 0 then rec[f] = (rec[f] or 0) + v end
    end
    if Num(part.at) and part.at > (rec.at or 0) then rec.at = part.at end
    if rec.b > rec.n then rec.b = rec.n end
    return rec
end
C.Merge = Merge

-- Anteil q / n eines Eintrags herausnehmen. Rueckgabe: Teil (gleiche Felder), Stueck ohne Bestand. Faellt n auf 0,
-- wird der Eintrag geloescht (Bestand 0 heisst Kosten 0, der ganze Rest geht mit diesem Abgang).
local function Split(into, id, q)
    local rec = id and into[id]
    q = (Num(q) and q > 0) and q or 0
    local part = { n = 0, k = 0, b = 0, a = 0, hf = 0, hn = 0, s = 0 }
    if not rec or (rec.n or 0) <= 0 then
        if rec then into[id] = nil end
        return part, q
    end
    local got = math.min(q, rec.n)
    if got >= rec.n - 1e-9 then
        for _, f in ipairs(FIELDS) do part[f] = rec[f] or 0 end
        part.at = rec.at
        into[id] = nil
    else
        local fr = got / rec.n
        for _, f in ipairs(FIELDS) do
            if f ~= "n" then
                local v = (rec[f] or 0) * fr
                part[f] = v
                rec[f] = (rec[f] or 0) - v
            end
        end
        part.n = got
        rec.n = rec.n - got   -- Stueck ohne Rundungsrest
        part.at = rec.at
    end
    return part, q - got
end
C.Split = Split

-- n Stueck dazulegen: unit = Kosten je Stueck, start = aus dem Startbestand, bshare = Beuteanteil 0..1 (nil: Kosten 0
-- ist Beute, sonst gekauft), aunit = AH-Kosten je Stueck, h = Haus des Kaufs ("f", "n")
local function Put(st, id, n, unit, start, bshare, aunit, h)
    if not id or not Num(n) or n <= 0 then return nil end
    unit = (Num(unit) and unit > 0) and unit or 0
    if not Num(bshare) then bshare = unit <= 0 and 1 or 0 end
    aunit = (Num(aunit) and aunit > 0) and aunit or 0
    local part = { n = n, k = unit * n, b = n * math.min(1, math.max(0, bshare)), a = aunit * n, s = start and n or 0 }
    if h == "f" then part.hf = n elseif h == "n" then part.hn = n end
    if aunit > 0 then part.at = st.now end
    return Merge(st.stock, id, part)
end
C.Put = Put

-- n Stueck entnehmen; Rueckgabe: Kosten zusammen, Stueck ohne Bestand, Beute in Stueck, AH-Kosten zusammen, Stueck
-- aus dem Startbestand, ab 0.17 Stueck aus einem anderen Haus als C.saleHouse (Markttausch, nur waehrend eines
-- Verkaufs gesetzt)
local function Take(st, id, n)
    local part, left = Split(st.stock, id, n)
    local house, sw = C.saleHouse, 0
    if house == "f" then sw = part.hn elseif house == "n" then sw = part.hf end
    return part.k, left, part.b, part.a, part.s, sw
end
C.Take = Take

-- Bestand weg ohne Verkauf (ab 0.16.3): verbraucht, hergestellt, zerstoert, gehandelt, an andere verschickt. Ist
-- danach kein Stueck mehr da, kann auch keins mehr im Auktionshaus stehen: Die Einzahlungen sind verloren und mindern
-- den Handelsgewinn (r.lost).
local function LoseFee(st, id, r)
    if not id or Stock(st, id) > 0 then return end
    local open = st.fee[id]
    if not Num(open) or open < 0.5 then return end
    st.fee[id] = nil
    st.listed[id] = nil
    r.lost = (r.lost or 0) + open
end

-- Einzahlung fuer q Stueck, die das Auktionshaus verlassen (verkauft, abgelaufen, abgebrochen, ab 0.15): anteilig nach
-- den Stueck, die dort stehen (eingestellt minus zurueck minus verkauft). Rueckgabe Betrag (aus st.fee entnommen).
local function TakeFee(st, id, q)
    local open = st.fee[id] or 0
    local listed = st.listed[id] or 0
    q = math.max(q or 1, 1)
    local part = (listed > q) and open * q / listed or open
    st.fee[id] = (open - part > 0.5) and (open - part) or nil
    st.listed[id] = math.max(0, listed - q)
    return part
end

-- Verlorene Gebuehren (ab 0.21, Konzept D): in die Kosten k des Gegenstands, der Durchschnitt steigt. Ohne Bestand sind
-- sie sofort Verlust. Rueckgabe Ergebnis fuer die Bewegung: { feeK } oder { lost }
local function LoseInto(st, id, amount)
    if not Num(amount) or amount < 0.5 then return nil end
    local rec = id and st.stock[id]
    if rec and rec.n > 0 then
        rec.k = rec.k + amount
        rec.a = (rec.a or 0) + amount   -- das Gold floss im Auktionshaus (Ueberleitung im Buch)
        return { feeK = amount }
    end
    return { lost = amount }
end

-- Beuteanteil und AH-Kosten eines Postens bis 0.19 (nur noch fuer den Uebergang von lotBase). Alte Posten ohne b:
-- Kosten 0 ist Beute, sonst gekauft. Alte Posten ohne a: Kosten gelten als Kauf im Auktionshaus.
local function LB(lot) if Num(lot.b) then return lot.b end return (lot.c or 0) <= 0 and 1 or 0 end
local function LA(lot) if Num(lot.a) then return lot.a end return (lot.c or 0) * (1 - LB(lot)) end
C.LB, C.LA = LB, LA

-- Einzahlung, die mit einem Verkauf zurueckkam (ab 0.15): Rechnung mit Brutto und Anteil, sonst 0
function C.Deposit(e)
    if type(e) ~= "table" or e.est or not Num(e.gross) or not Num(e.m) or e.m <= 0 then return 0 end
    return math.max(0, e.m - e.gross + (Num(e.cut) and e.cut or 0))
end

-- Ergebnis eines Verkaufs (ab 0.15): cnt = verkaufte Stueck, cost/miss/loot/acost aus Take. Stueck ohne Bestand
-- zaehlen als Beute. Ab 0.22 (Konzept C): Gewinn = Erloes - Kosten (profit), Beute zaehlt voll. Nur fuer das Buch
-- teilt er sich nach dem Beuteanteil lam = Beute in Stueck / Stueck: Handel (m - dep) * (1 - lam) - cost = trade,
-- Beute (m - dep) * lam = loot. Die Kosten gehoeren ganz zum Handel.
-- Ab 0.21 (Konzept D): paid = Einzahlung dieser Auktion (aus fee entnommen), dep = Einzahlung zurueck. Die Einzahlung
-- ist weder Kosten noch Gewinn: Erloes ist m - dep. Ohne Rechnung (dep 0) gilt die entnommene Einzahlung als zurueck.
local function SaleResult(m, cnt, cost, miss, loot, acost, paid, dep)
    cnt = math.max(cnt or 1, 1)
    cost, miss, paid, dep = cost or 0, miss or 0, paid or 0, dep or 0
    if dep <= 0 then dep = math.min(paid, math.max(0, m)) end
    local lam = math.min(1, math.max(0, ((loot or 0) + miss) / cnt))
    if lam > 0.999 and cost < 0.5 then lam = 1 end
    if lam < 0.001 then lam = 0 end
    local rev = m - dep
    local r = { cost = cost, acost = acost or 0, fee = 0, paid = paid, dep = dep, miss = miss, lootShare = lam,
                loot = rev * lam, trade = rev * (1 - lam) - cost, profit = rev - cost, sale = true }
    return r
end
C.SaleResult = SaleResult

-- ab 0.17: Markttausch an einem Verkaufsergebnis vermerken. sw = Stueck aus dem anderen Haus, cnt = verkaufte Stueck.
-- Anteil am Handel nach Stueck im Handelsteil (gekaufte Stueck, ohne Beute)
function C.MarkSwap(r, sw, cnt)
    if type(r) ~= "table" or not Num(sw) or sw <= 0 then return r end
    local tradeN = math.max(cnt or 1, 1) * (1 - (r.lootShare or 0))
    local share = tradeN > 0 and math.min(1, sw / tradeN) or 0
    r.swap = { n = sw, profit = (r.trade or r.profit or 0) * share }
    return r
end

-- Beitrag einer Bewegung zum Gewinn im Auktionshaus (ab 0.15, ab 0.22 Gewinn statt Handelsgewinn): ganzer Gewinn
-- eines Verkaufs im Auktionshaus (Beute zaehlt voll), beim Haendler nur der Handelsteil (gekaufte Ware an Haendler, die
-- Beute dort zaehlt zum Spielalltag), Abbruchkosten ohne Gegenstand, Verluste
function C.TradeProfit(r)
    if type(r) ~= "table" then return 0 end
    if r.general then return -r.general end
    if r.vendor then return r.trade or r.profit or 0 end
    if r.lootShare then return r.profit or 0 end
    -- ab 0.16.3: Gebuehren ohne Bestand (lost), ab 0.20 Kosten, deren Bestand ohne Abgang weg ist (gone)
    if r.lost or r.gone then return -(r.lost or 0) - (r.gone or 0) end
    return 0
end

---------------------------------------------------------------------------
-- Ereignisse: Anfangsbestand + Bewegungen, zeitlich geordnet
---------------------------------------------------------------------------
-- Reihenfolge innerhalb derselben Sekunde: Anfangsbestand, Abgaenge (Material, gegebene Ware, Gold raus),
-- Gold rein, Zugaenge - so kennt ein Ergebnis die Kosten seines Materials
local function Class(e)
    if e.start then return 0 end
    if (e.n and e.n < 0) or (not e.n and (e.m or 0) < 0) then return 1 end
    if not e.n and (e.m or 0) > 0 then return 2 end
    return 3
end

function C.StartEvents(fromT)
    local ev = {}
    for name, c in pairs(ns.Inventory.RealmData().chars) do
        local s = c.start
        if type(s) == "table" and type(s.places) == "table" then
            for place, p in pairs(s.places) do
                -- Post gehoert erst beim Nehmen dazu (ab 0.7.2): Briefkasten und "unterwegs" nicht als Anfangsbestand
                local t = type(p) == "table" and place ~= "mail" and place ~= "transit" and (p.t or s.t) or nil
                if t and t >= fromT and type(p.items) == "table" then
                    for id, n in pairs(p.items) do
                        if Num(id) and Num(n) and n > 0 then ev[#ev + 1] = { start = true, t = t, c = name, id = id, n = n, s = s } end
                    end
                end
            end
        end
    end
    return ev
end

-- ab 0.19.3: Art (Class) einmal je Ereignis vorab, nicht in jedem Vergleich (echte Daten: ein Fuenftel der Zeit)
local function Sorted(ev)
    for i, e in ipairs(ev) do e.__i = i; e.__c = Class(e.e or e) end
    table.sort(ev, function(a, b)
        local ta, tb = a.t or 0, b.t or 0
        if ta ~= tb then return ta < tb end
        local ca, cb = a.__c, b.__c
        if ca ~= cb then return ca < cb end
        return a.__i < b.__i
    end)
    return ev
end

-- Marktwert beim Start einfrieren (beim ersten Rechnen gemerkt: start.v[itemID])
local function StartValue(s, id)
    if type(s.v) ~= "table" then s.v = {} end
    local v = s.v[id]
    if v == nil then
        v = C.MarketValue(id)
        if v then s.v[id] = v end
    end
    return v or 0
end

---------------------------------------------------------------------------
-- Eine Bewegung nachspielen
---------------------------------------------------------------------------
local function PopBuy(st, id, t, n)
    -- ab 0.15: Kaeufe mit Menge (q) zusammenzaehlen, bis die angekommenen Stueck erreicht sind. Vorher bekam ein
    -- Schwung aus der Post (z. B. 21 + 1 + 85 + 1 Stueck) nur den Preis des ersten Kaufs.
    -- ab 0.17.1: abgelaufene Gebote vorn entfernen (die Liste ist nach Zeit geordnet, sie passen nie wieder).
    -- Vorher blieben sie stehen und jede Suche lief ueber alle, bei vielen Geboten wurde das Nachspielen zu lang.
    local limit = C.MATCH_DAYS * 86400
    local drop = 0
    while st.buy[drop + 1] and t - st.buy[drop + 1].t > limit do drop = drop + 1 end
    if drop > 0 then
        local rest = {}
        for i = drop + 1, #st.buy do rest[#rest + 1] = st.buy[i] end
        for i = #st.buy, 1, -1 do st.buy[i] = nil end
        for i, p in ipairs(rest) do st.buy[i] = p end
    end
    -- ab 0.17.3: offene Kaeufe des Gegenstands als ein Topf (Gold P, Stueck Q). Kommen n Stueck, tragen sie den
    -- Durchschnitt P / Q, jeder Kauf gibt den Anteil n / Q ab. Sind es mehr Stueck als Q, nehmen sie alles Gold.
    -- Vorher bekam jede Lieferung die Kaeufe der Reihe nach, bis die Menge passte. Beim Schnellkauf traegt die
    -- Zahlung aber oft die Menge des naechsten Kaufs (Moves.lua bis 0.17.2), dann landeten teure Zahlungen bei
    -- wenigen Stueck (echte Daten Magiestoff: 5 bis 8 Silber je Stueck bei gekauften 3,1 Silber im Schnitt).
    if Num(n) and n > 0 then
        local paid, q, h = 0, 0, nil
        for _, p in ipairs(st.buy) do
            if t - p.t <= limit and p.id == id and Num(p.q) and p.q > 0 then
                if h == nil then h = p.h end   -- ab 0.17: Haus des Kaufs
                paid, q = paid + p.m, q + p.q
            end
        end
        if q > 0 then
            local f = math.min(1, n / q)
            local i = 1
            while i <= #st.buy do
                local p = st.buy[i]
                if t - p.t <= limit and p.id == id and Num(p.q) and p.q > 0 then
                    p.m, p.q = p.m * (1 - f), p.q * (1 - f)
                    if p.q < 0.001 then table.remove(st.buy, i) else i = i + 1 end
                else
                    i = i + 1
                end
            end
            st.popH = h
            return paid * f, h
        end
    end
    local best
    for i, p in ipairs(st.buy) do
        if t - p.t <= C.MATCH_DAYS * 86400 and (p.id == id) then best = i; break end
    end
    if not best then
        for i, p in ipairs(st.buy) do
            if t - p.t <= C.MATCH_DAYS * 86400 and p.id == nil then best = i; break end
        end
    end
    if not best then return nil end
    local p = table.remove(st.buy, best)
    return p.m, p.h
end

local function Use(st, e, id, n)
    local cost, _, _, acost = Take(st, id, n)
    st.res[e] = { use = cost, acost = acost }
    LoseFee(st, id, st.res[e])
end

-- Beuteanteil aus Wert der Beute und Kosten (ab 0.15): ohne beides ist es Beute
local function Share(lv, cost)
    if lv + cost <= 0 then return 1 end
    return lv / (lv + cost)
end

local function Craft(st, e, id, n)
    local pool = st.craft[e.c]
    if not pool or (e.t or 0) - pool.t > C.CRAFT_CARRY then
        pool = { cost = 0, lv = 0, acost = 0, t = e.t or 0, wait = {}, start = true }
        st.craft[e.c] = pool
    end
    pool.t = e.t or 0
    if n < 0 then
        local cost, miss, loot, acost, sn = Take(st, id, -n)
        if (sn or 0) < (-n - (miss or 0)) or (miss or 0) > 0 then pool.start = false end   -- ab 0.14.5: nicht nur Startbestand
        -- ab 0.15: Wert des erbeuteten Materials (Marktwert, sonst Haendlerpreis)
        local lv = ((loot or 0) + (miss or 0)) > 0 and ((loot or 0) + (miss or 0)) * (C.MarketValue(id) or 0) or 0
        pool.used = true
        st.res[e] = { mat = cost }
        LoseFee(st, id, st.res[e])
        if #pool.wait > 0 then
            -- Ergebnis kam schon vorher (anderer Schub): Kosten nachtragen
            local pieces = 0
            for _, w in ipairs(pool.wait) do pieces = pieces + w.n end
            for _, w in ipairs(pool.wait) do
                local part = w.n / pieces
                w.cost, w.lv = w.cost + cost * part, w.lv + lv * part
                -- ab 0.20: Kosten in den Bestand des Ergebnisses (dort, wo es jetzt liegt), Beute nach dem neuen Anteil
                local rec = Char(st, w.c).stock[w.id]
                if rec and rec.n > 0 then
                    rec.k = rec.k + cost * part
                    rec.a = (rec.a or 0) + acost * part
                    local nb = w.n * Share(w.lv, w.cost)
                    rec.b = math.min(rec.n, math.max(0, (rec.b or 0) - w.b + nb))
                    w.b = nb
                end
                if st.res[w.e] then st.res[w.e].unit = (st.res[w.e].unit or 0) + cost * part / w.n end
            end
        else
            pool.cost, pool.lv, pool.acost = pool.cost + cost, pool.lv + lv, pool.acost + acost
        end
    elseif n > 0 then
        if pool.cost > 0 then
            local unit = pool.cost / n
            Put(st, id, n, unit, nil, Share(pool.lv, pool.cost), pool.acost / n)
            st.res[e] = { unit = unit }
            pool.cost, pool.lv, pool.acost, pool.wait, pool.start, pool.used = 0, 0, 0, {}, true, nil
        elseif pool.start and pool.used then
            Put(st, id, n, 0, true)   -- nur aus Startbestand hergestellt: bleibt Startbestand
            st.res[e] = { unit = 0, start = true }
            pool.lv, pool.acost, pool.wait, pool.used = 0, 0, {}, nil
        else
            local rec = Put(st, id, n, 0)
            st.res[e] = { unit = 0 }
            if rec then pool.wait[#pool.wait + 1] = { c = st.cur, id = id, n = n, e = e, cost = 0, lv = pool.lv, b = n } end
            pool.lv, pool.acost = 0, 0
        end
    end
end

-- Handel: gegebene Ware und Gold = Gegenwert des Erhaltenen (nach Marktwert verteilt); nur Gold erhalten = Verkauf
local function Trade(st, e, id, n, m, groups)
    local key = tostring(e.c) .. "|" .. tostring(e.t)
    local g = st.trade[key]
    if not g then g = { give = 0, got = 0, acost = 0 }; st.trade[key] = g end
    if id and n < 0 then
        local cost, _, _, acost = Take(st, id, -n)
        g.give, g.acost = g.give + cost, (g.acost or 0) + acost
        st.res[e] = { use = 0, traded = true }
        LoseFee(st, id, st.res[e])
    elseif not id and m < 0 then
        g.give = g.give - m
    elseif not id and m > 0 then
        g.got = g.got + m
        local recv = groups[key]
        if not recv or recv.mv == 0 then
            -- nur Gold erhalten: Verkauf an einen Spieler. Ab 0.15 Spielerhandel, kein Handelsgewinn
            st.res[e] = { player = true, cost = g.give, acost = g.acost or 0, profit = m - g.give }
            g.give, g.acost = 0, 0
        end
    elseif id and n > 0 then
        local recv = groups[key]
        local value = math.max(0, g.give - g.got)
        local share = 0
        if recv and recv.mv > 0 then share = value * (C.MarketValue(id) or 0) * n / recv.mv end
        Put(st, id, n, share / n, nil, nil, 0)
        st.res[e] = { unit = share / n }
    end
end

-- Post an/von eigenen Twinks (ab 0.9): Der Anteil wandert mit allen Feldern zum Empfaenger (ab 0.20 statt Posten).
-- Bis zum Abholen liegt er bei ihm unter st.transit[Empfaenger][itemID] (gleiche Felder wie der Bestand).
local function Twink(st, e, id, n)
    if not id or n == 0 then return end
    if n < 0 then
        local part, left = Split(st.stock, id, -n)
        if left > 0 then part.n, part.b = part.n + left, part.b + left end   -- ohne Bestand: Kosten 0 (wie beim Verkauf)
        local to = e.x
        if type(to) ~= "string" or to == "" then return end
        -- ab 0.21: Einzahlungen bleiben bei den Auktionen des Absenders (0.16.3 bis 0.20 wanderten offene Gebuehren mit)
        local tr = st.transit[to]
        if not tr then tr = {}; st.transit[to] = tr end
        Merge(tr, id, part)
    else
        local tr = st.transit[st.cur]
        local part, left = Split(tr or {}, id, n)
        Merge(st.stock, id, part)
        if tr and not next(tr) then st.transit[st.cur] = nil end
        if left > 0 then
            -- Versand vor Beginn der Aufzeichnung: Startbestand, Kosten 0 (ab 0.14.5)
            Put(st, id, left, 0, true)
        end
    end
end

function C.Apply(st, e, groups)
    Sub(st, e.c)
    st.now = e.t or 0
    if e.start then
        Put(st, e.id, e.n, 0, true)   -- ab 0.14.5 Kosten 0 (vorher Marktwert beim Start)
        return
    end
    local k, id, n, m = e.k, e.id, e.n or 0, e.m or 0
    if k == "twink" then Twink(st, e, id, n); return end
    if k == "aucfix" then return end   -- ab 0.15: gepaarte Abweichung durch Einstellen, aendert keinen Bestand
    if k == "posted" or k == "ahback" or k == "ahreturn" then   -- Umbuchung
        -- ab 0.15: Stueck im Auktionshaus zaehlen (Einzahlung anteilig je Stueck)
        if id and k == "posted" and n < 0 then st.listed[id] = (st.listed[id] or 0) - n
        elseif id and n > 0 then
            -- ab 0.21: abgelaufen oder abgebrochen, die Einzahlung dieser Stueck ist verloren und geht in die Kosten
            st.res[e] = LoseInto(st, id, TakeFee(st, id, n))
        end
        return
    end
    if k == "diff" or k == "fix" then
        -- ab 0.14: Abweichung der Kontrollrechnung und Korrektur. Mehr: Startbestand, Kosten 0 (wie Beute). Weniger:
        -- der Anteil geht ab. Ab 0.20: Ist danach kein Stueck mehr da, sind die restlichen Kosten Verlust (r.gone).
        if id and n > 0 then Put(st, id, n, 0, true)
        elseif id and n < 0 then
            local cost = Take(st, id, -n)
            if not st.stock[id] and cost >= 0.5 then st.res[e] = { gone = cost } end
        end
        return
    end
    if k == "ahfee" then
        -- Einzahlung: laeuft mit der Auktion (ab 0.21). Abbruchkosten sind sofort verloren und gehen in die Kosten,
        -- ohne Gegenstand bleiben sie eine Ausgabe (general).
        if id and e.x == L.MV_X_CANCEL then st.res[e] = LoseInto(st, id, -m)
        elseif id then st.fee[id] = (st.fee[id] or 0) - m
        else st.res[e] = { general = -m } end
        return
    end
    if k == "ahbuy" then
        if id and n > 0 then
            local paid, h = nil, e.h
            if m < 0 then
                -- ab 0.17.3: Zahlung mit Ware in einer Zeile kommt in den Topf der offenen Kaeufe. Vorher trugen die
                -- gelieferten n Stueck das ganze Gold, auch wenn der Kauf mehr Stueck (q) umfasste.
                st.buy[#st.buy + 1] = { m = -m, id = id, t = e.t or 0, q = math.max(Num(e.q) and e.q or n, n), h = e.h }
            end
            paid, h = PopBuy(st, id, e.t or 0, n)
            if m < 0 then h = e.h or h end
            st.popH = nil
            local unit = paid and paid / n or 0
            Put(st, id, n, unit, nil, nil, unit, h or e.h)   -- ab 0.15: Kosten aus dem Auktionshaus, ab 0.17 mit Haus
            st.res[e] = { unit = paid and paid / n or 0 }
        elseif n == 0 and m < 0 then
            st.buy[#st.buy + 1] = { m = -m, id = id, t = e.t or 0, q = Num(e.q) and e.q or nil, h = e.h }
        elseif n == 0 and m > 0 then
            -- Gebot zurueck (ueberboten): passenden Kauf aus der Warteschlange nehmen
            for i, p in ipairs(st.buy) do if p.m == m then table.remove(st.buy, i); break end end
        end
        return
    end
    if k == "vendor" or k == "buyback" then
        if id and n > 0 then
            local unit = m < 0 and -m / n or 0
            Put(st, id, n, unit, nil, nil, 0)
            st.res[e] = { unit = unit }
        elseif id and n < 0 then
            -- ab 0.15: Handelsteil zaehlt als "Ware an Haendler" zum Handelsgewinn, Beuteteil zum Haendler
            -- ab 0.21 ohne Gebuehren (verlorene stecken in den Kosten, laufende gehoeren zur Auktion)
            local cost, miss, loot, acost = Take(st, id, -n)
            local got = m > 0 and m or 0
            st.res[e] = SaleResult(got, -n, cost, miss, loot, acost, 0, 0)
            st.res[e].vendor = true
            LoseFee(st, id, st.res[e])
        end
        return
    end
    if k == "ahsold" then
        C.saleHouse = e.h   -- ab 0.17: Markttausch erkennen (Take zaehlt Stueck aus dem anderen Haus)
        local ok, err = pcall(C.ApplySale, st, e, id, n, m)
        C.saleHouse = nil
        if not ok then error(err, 0) end
        return
    end
    if k == "craft" then if id and n ~= 0 then Craft(st, e, id, n) end return end
    if k == "trade" then Trade(st, e, id, n, m, groups); return end
    if k == "mail" then
        if id and n > 0 then
            local unit = Num(e.paid) and e.paid / n or 0   -- Nachnahme
            Put(st, id, n, unit, nil, nil, 0)
            st.res[e] = { unit = unit }
        elseif id and n < 0 then
            Use(st, e, id, -n)                             -- Post an andere: wie Verbrauch
        end
        return
    end
    -- Beute, Quest, Sonstiges, Benutzt, Zerstoert
    if id and n > 0 then
        Put(st, id, n, 0)
        st.res[e] = { unit = 0 }
    elseif id and n < 0 then
        Use(st, e, id, -n)
    end
end

-- Vorgemerkte Kosten von Stueck, die die Auktionsliste schon als verkauft gemeldet hat (soldQ), fuer bis zu q
-- Stueck nehmen. Rueckgabe: cost, loot, acost, sw, genommene Stueck (ab 0.18.1 eigene Funktion)
function C.TakeSoldQ(st, id, q)
    local cost, loot, acost, sw, left = 0, 0, 0, 0, q
    local sq = st.soldQ[id]
    while sq and left > 0 and sq[1] do
        local s = sq[1]
        local kk = math.min(left, s.n)
        local f = s.n > 0 and kk / s.n or 0
        local part, lpart, apart, spart = s.cost * f, (s.loot or 0) * f, (s.acost or 0) * f, (s.sw or 0) * f
        cost, loot, acost, sw = cost + part, loot + lpart, acost + apart, sw + spart
        s.cost, s.loot, s.acost, s.sw = s.cost - part, (s.loot or 0) - lpart, (s.acost or 0) - apart, (s.sw or 0) - spart
        s.n, left = s.n - kk, left - kk
        if s.n <= 0 then table.remove(sq, 1) end
    end
    return cost, loot, acost, sw, q - left
end

-- Verkauf im Auktionshaus (bis 0.16 Teil von C.Apply)
function C.ApplySale(st, e, id, n, m)
    do
        if e.sp and m > 0 then
            -- ab 0.14.2: Sondereinnahme (Auktion von vor dem Neustart): Ware geht, kein Handelsgewinn
            local cost = 0
            if id then
                local cnt = (n < 0 and -n) or 0
                if cnt == 0 then
                    -- Ware schon ueber die Auktionsliste weg (soldQ) oder noch nicht: wie ein Verkauf vormerken
                    local q = e.q or 1
                    local sq = st.soldQ[id]
                    while sq and q > 0 and sq[1] do
                        local s = sq[1]
                        local k2 = math.min(q, s.n)
                        s.n, q = s.n - k2, q - k2
                        if s.n <= 0 then table.remove(sq, 1) end
                    end
                    if q > 0 then cost = Take(st, id, q); st.pre[id] = (st.pre[id] or 0) + q end
                else
                    local pre = st.pre[id] or 0
                    local use = math.min(pre, cnt)
                    st.pre[id] = pre - use
                    if cnt - use > 0 then cost = Take(st, id, cnt - use) end
                end
            end
            -- ab 0.15: Verkauf Beute (Auktion von vor dem Neustart des Buchs), ab 0.22 voller Gewinn (Kosten 0)
            st.res[e] = { special = m, loot = m, lootShare = 1, cost = cost, acost = 0, fee = 0, dep = 0, trade = 0, profit = m - cost, sale = true }
        elseif id and n < 0 and m > 0 then
            -- ab 0.14 (Erfassung an der Quelle): Rechnung mit Ware und Erloes in einer Zeile
            local cnt = -n
            local pre = st.pre[id] or 0
            local use = math.min(pre, cnt)
            st.pre[id] = pre - use
            local cost, miss, loot, acost = 0, 0, use, 0   -- vorgemerkte Stueck ohne Kosten zaehlen als Beute
            local sw = 0
            if cnt - use > 0 then
                local l2
                local _s
                cost, miss, l2, acost, _s, sw = Take(st, id, cnt - use)
                loot = loot + l2
            end
            -- ab 0.18.1: Rechnung ueber mehr Stueck, als sie selbst abgibt. Den Rest hat die Auktionsliste schon als
            -- Abgang gemeldet (Moves.SaleItems), seine Kosten liegen vorgemerkt in soldQ.
            local q = Num(e.q) and e.q > cnt and e.q or cnt
            if q > cnt then
                local c2, l3, a3, s3 = C.TakeSoldQ(st, id, q - cnt)
                cost, loot, acost, sw = cost + c2, loot + l3, acost + a3, sw + s3
            end
            st.res[e] = C.MarkSwap(SaleResult(m, q, cost, miss, loot, acost, TakeFee(st, id, q), C.Deposit(e)), sw, q)
        elseif id and n < 0 then
            -- Gegenstand weg (Auktionsliste): Kosten fuer den Erloes vormerken
            local cnt = -n
            local pre = st.pre[id] or 0
            local use = math.min(pre, cnt)
            st.pre[id] = pre - use
            cnt = cnt - use
            if cnt > 0 then
                local cost, miss, loot, acost, _, sw = Take(st, id, cnt)
                local sq = st.soldQ[id]
                if not sq then sq = {}; st.soldQ[id] = sq end
                sq[#sq + 1] = { n = cnt, cost = cost, loot = loot + miss, acost = acost, sw = sw }
            end
        elseif m > 0 then
            if not id then
                -- ab 0.15: ohne Gegenstand keine Kosten bekannt, zaehlt als Beute (ab 0.22 voller Gewinn)
                st.res[e] = SaleResult(m, e.q or 1, 0, e.q or 1, 0, 0, 0, C.Deposit(e))
                st.res[e].noitem = true
                return
            end
            local q = e.q or 1
            local cost, loot, acost, sw, got = C.TakeSoldQ(st, id, q)
            local left = q - got
            local miss = 0
            if left > 0 then
                -- Auktionsliste kam (noch) nicht: jetzt aus dem Bestand nehmen und fuer spaeter vormerken
                local c2, mm, l2, a2, _, s2 = Take(st, id, left)
                cost, miss, loot, acost, sw = cost + c2, mm, loot + l2, acost + a2, sw + (s2 or 0)
                st.pre[id] = (st.pre[id] or 0) + (left - mm)
            end
            st.res[e] = C.MarkSwap(SaleResult(m, q, cost, miss, loot, acost, TakeFee(st, id, q), C.Deposit(e)), sw, q)
        end
    end
end

-- Gruppen fuer den Handel: erhaltene Ware je Handel (Marktwert zum Verteilen)
local function TradeGroups(list)
    local g = {}
    for _, e in ipairs(list) do
        if e.k == "trade" and e.id and (e.n or 0) > 0 then
            local key = tostring(e.c) .. "|" .. tostring(e.t)
            local x = g[key]
            if not x then x = { mv = 0 }; g[key] = x end
            x.mv = x.mv + (C.MarketValue(e.id) or 0) * e.n
        end
    end
    return g
end

-- Uebergang (ab 0.20): Posten bis 0.19 ({ { t, n, c, s, b, a, h }, ... } je Gegenstand) zu einem Bestand mit Kosten
-- zusammenzaehlen. Startbestand kostet 0 (ab 0.14.5) und ist Beute.
local function FromLots(q)
    local rec = { n = 0, k = 0, b = 0, a = 0, hf = 0, hn = 0, s = 0 }
    for _, lot in ipairs(type(q) == "table" and q or {}) do
        local n = Num(lot.n) and lot.n or 0
        if n > 0 then
            local c = (lot.s or not Num(lot.c)) and 0 or lot.c
            rec.n, rec.k = rec.n + n, rec.k + n * c
            rec.b = rec.b + n * ((lot.s or c <= 0) and 1 or math.min(1, math.max(0, LB(lot))))
            if not lot.s then rec.a = rec.a + n * math.max(0, LA(lot)) end
            if lot.h == "f" then rec.hf = rec.hf + n elseif lot.h == "n" then rec.hn = rec.hn + n end
            if lot.s then rec.s = rec.s + n end
        end
    end
    return rec.n > 0 and rec or nil
end
C.FromLots = FromLots

local function StockFromLots(src)
    local out = {}
    for id, q in pairs(type(src) == "table" and src or {}) do out[id] = FromLots(q) end
    return out
end

-- lotBase einmal in die neue Form umrechnen (ab 0.20): { v = 2, untilT, chars = { [Name] = { stock, fee, listed } },
-- transit = { [Empfaenger] = { [itemID] = Bestand } } }. Altes Format bis 0.8 (accountweit: lots, fee) geht an den
-- eingeloggten Charakter.
-- Ab 0.21 (v = 3): Offene Gebuehren bis 0.20 gehen in die Kosten des Gegenstands. Nur was zu Stueck im Auktionshaus
-- gehoeren kann (listed), bleibt Einzahlung laufender Auktionen.
C.BASE_V = 3
local function FeesIntoCost(x)
    local keep = {}
    for id, f in pairs(type(x.fee) == "table" and x.fee or {}) do
        if Num(f) and f >= 0.5 then
            local rec = x.stock[id]
            if Num(x.listed[id]) and x.listed[id] > 0 then keep[id] = f
            elseif rec and Num(rec.n) and rec.n > 0 then rec.k, rec.a = (rec.k or 0) + f, (rec.a or 0) + f end
        end
    end
    x.fee = keep
end

function C.ConvertBase(base)
    if type(base) ~= "table" or base.v == C.BASE_V then return base end
    if base.v == 2 then
        for _, x in pairs(type(base.chars) == "table" and base.chars or {}) do
            if type(x) == "table" then
                x.stock = type(x.stock) == "table" and x.stock or {}
                x.listed = type(x.listed) == "table" and x.listed or {}
                FeesIntoCost(x)
            end
        end
        base.v = C.BASE_V
        return base
    end
    local out = { v = C.BASE_V, untilT = base.untilT, chars = {}, transit = {} }
    if type(base.chars) == "table" then
        for c, x in pairs(base.chars) do
            if type(x) == "table" then
                out.chars[c] = { stock = StockFromLots(x.lots), fee = type(x.fee) == "table" and x.fee or {},
                                 listed = type(x.listed) == "table" and x.listed or {} }
            end
        end
        for to, tr in pairs(type(base.transit) == "table" and base.transit or {}) do out.transit[to] = StockFromLots(tr) end
    elseif type(base.lots) == "table" then
        out.chars[ns.CharName()] = { stock = StockFromLots(base.lots), fee = type(base.fee) == "table" and base.fee or {}, listed = {} }
    end
    for _, x in pairs(out.chars) do FeesIntoCost(x) end
    return out
end

local function CopyStock(src, into)
    for id, rec in pairs(type(src) == "table" and src or {}) do
        if type(rec) == "table" then into[id] = nil; Merge(into, id, rec) end
    end
end

-- Stand aus lotBase uebernehmen (ab 0.20 nur noch die neue Form, C.ConvertBase)
local function LoadBase(st, base)
    if not base then return 0 end
    for c, x in pairs(type(base.chars) == "table" and base.chars or {}) do
        local sub = Sub(st, c)
        CopyStock(x.stock, sub.stock)
        for id, f in pairs(type(x.fee) == "table" and x.fee or {}) do sub.fee[id] = f end
        for id, f in pairs(type(x.listed) == "table" and x.listed or {}) do sub.listed[id] = f end   -- ab 0.15
    end
    for to, tr in pairs(type(base.transit) == "table" and base.transit or {}) do
        st.transit[to] = {}
        CopyStock(tr, st.transit[to])
    end
    return base.untilT or 0
end

-- gespeicherten Stand lesen, beim ersten Mal in die neue Form umrechnen (ab 0.20)
local function Base(r)
    local base = type(r.lotBase) == "table" and r.lotBase or nil
    if base and base.v ~= C.BASE_V then
        base = C.ConvertBase(base)
        r.lotBase = base
    end
    return base
end

-- ab 0.17.2: was eine Bewegung beruehrt, fuer das Nachtragen (C.Add). touch["Charakter|itemID"] und touchAll[Charakter]
-- (Herstellen und Handel wirken auf mehrere Gegenstaende) = laufende Nummer der letzten Bewegung, at[Eintrag] = seine
-- Nummer. lastT, lastClass = Zeit und Rang (Class) der letzten Bewegung.
local function Touch(st, e)
    st.seq = (st.seq or 0) + 1
    local s, c = st.seq, tostring(e.c or "?")
    if not e.start then st.at[e] = s end
    if e.k == "craft" or e.k == "trade" then st.touchAll[c] = s end
    if e.id then
        st.touch[c .. "|" .. tostring(e.id)] = s
        if e.k == "twink" and type(e.x) == "string" then st.touch[e.x .. "|" .. tostring(e.id)] = s end   -- Gebuehren wandern mit
    end
    st.lastT, st.lastClass = e.t or 0, Class(e)
end

-- Alles nachspielen: Stand aus lotBase + Anfangsbestand ab untilT + Bewegungen
-- observer(st, x) (ab 0.9, fuer den Tagesverlauf): nach jedem Ereignis aufgerufen
function C.Replay(observer)
    return C.WithValues(C.ReplayNow, observer)
end

-- pause (ab 0.19.3): wird nach dem Sortieren und alle C.STEP Ereignisse aufgerufen (Nachspielen in Haeppchen, C.Job)
function C.ReplayNow(observer, pause)
    local r = ns.Inventory.RealmData()
    local base = Base(r)
    local st = NewState()
    local fromT = LoadBase(st, base)
    local ev = C.StartEvents(fromT)
    local moves = ns.Moves.List()
    for _, e in ipairs(moves) do ev[#ev + 1] = { e = e, t = e.t or 0 } end
    Sorted(ev)
    if pause then pause() end
    local groups = TradeGroups(moves)
    local step = C.STEP
    for i, x in ipairs(ev) do
        local e = x.start and x or x.e
        C.Apply(st, e, groups)
        Touch(st, e)
        if observer then observer(st, e) end
        if pause and i % step == 0 then pause() end
    end
    st.moves = moves
    return st, fromT
end

-- ab 0.17.2: Im Kampf nimmt der Tooltip (C.lenient) einen veralteten Stand, statt alles nachzuspielen. Neu gerechnet
-- wird danach im Hintergrund (C.Soon).
-- ab 0.19.3 auch ausserhalb des Kampfs (Fehlerbericht "script ran too long" im Tooltip): Gibt es einen Stand, zeigt der
-- Tooltip ihn, bis die Rechnung im Hintergrund fertig ist (sonst hoechstens C.LATER Sek. plus ein paar Bilder).
-- Laeuft gerade eine Rechnung im Hintergrund (C.job), rechnet C.State sie zu Ende, statt von vorn zu beginnen.
function C.State()
    if C.dirty and C.state and C.lenient and C.realm == ns.Realm() then
        C.Soon()
        return C.state
    end
    if C.dirty or not C.state or C.realm ~= ns.Realm() then
        local job = C.job
        if job and C.JobValid(job) and C.RunJob(job, true) == "done" then return C.state end
        C.job = nil
        C.state = C.Replay()
        C.realm = ns.Realm()
        C.dirty = false
    end
    return C.state
end

-- ab 0.17.2: Nachtragen. Eine neue Bewegung wird auf den gespeicherten Stand angewendet, statt alles neu nachzuspielen
-- (Fehlerberichte "script ran too long" im Tooltip, etwa beim Pluendern im Dungeon). Das geht nur fuer Arten, deren
-- Eintrag nach dem Anlegen nicht mehr ergaenzt wird (C.ADD_KINDS), und nur wenn die Bewegung zeitlich hinter allem
-- liegt, was schon gerechnet ist. Waechst ein Tageseintrag (Beute, Benutzt: Moves.Add zaehlt dazu), kommt nur der
-- Zuwachs dazu, wenn seit seiner letzten Rechnung nichts anderes denselben Gegenstand dieses Charakters beruehrt hat.
-- Dann ist das Ergebnis dasselbe wie beim vollen Nachspielen. Sonst Rueckgabe false: voll neu rechnen (C.dirty).
-- Ab 0.19.1 auch Herstellen: vorher rechnete jedes hergestellte Stueck 2 Sekunden spaeter den ganzen Verlauf neu
-- (kurzes Ruckeln bei jedem Verband). Moves.Flush verbucht Abgaenge vor Zugaengen, wie das Nachspielen sortiert.
C.ADD_KINDS = { loot = true, use = true, quest = true, destroy = true, craft = true }

local function Grow(st, e, dn, dm, oldT)
    local seq = st.at[e]
    if not seq or (e.k ~= "loot" and e.k ~= "use") then return false end
    local c = tostring(e.c or "?")
    if e.id and (st.touch[c .. "|" .. tostring(e.id)] or 0) > seq then return false end
    if (st.touchAll[c] or 0) > seq then return false end
    local p = { t = e.t, c = e.c, k = e.k, id = e.id, n = dn ~= 0 and dn or nil, m = dm ~= 0 and dm or nil }
    C.Apply(st, p, {})
    local new = st.res[p]
    st.res[p] = nil
    if new then
        local old = st.res[e]
        if not old then st.res[e] = new
        else for k, v in pairs(new) do if Num(v) then old[k] = (Num(old[k]) and old[k] or 0) + v end end end
    end
    return true
end

function C.Add(e, dn, dm, oldT)
    local st = C.state
    if type(e) ~= "table" or not C.ADD_KINDS[e.k] then return false end
    if C.dirty or not st or C.realm ~= ns.Realm() or st.moves ~= ns.Moves.List() then return false end
    local t, cl = e.t or 0, Class(e)
    if t < (st.lastT or 0) or (t == st.lastT and cl < (st.lastClass or 0)) then return false end
    if dn ~= nil or dm ~= nil then
        if not Grow(st, e, dn or 0, dm or 0, oldT) then return false end
    else
        if st.at[e] then return false end
        C.Apply(st, e, {})
    end
    Touch(st, e)
    return true
end

function C.Invalidate() C.dirty = true; C.Changed() end

-- ab 0.19.3: Zaehler fuer Aenderungen an den Daten der Rechnung (Bewegungen, Anfangsbestand, Einstellungen). Eine
-- Rechnung im Hintergrund, waehrend der sich etwas aendert, wird verworfen.
C.gen = 0
function C.Changed() C.gen = C.gen + 1 end

-- ab 0.17.1: nach einer neuen Bewegung kurz danach im Hintergrund neu rechnen statt erst beim naechsten Tooltip.
-- Mehrere Bewegungen kurz hintereinander (Beute, Post) ergeben nur eine Rechnung. Im Kampf wird der Beginn verschoben.
-- Ab 0.19.3 in Haeppchen (C.Job): je Bild C.STEP Ereignisse. Vorher lief die ganze Rechnung am Stueck (echte Daten:
-- 19.047 Bewegungen, ausserhalb des Spiels 65 ms) und konnte mit "script ran too long" abbrechen.
C.LATER = 2
C.STEP = 1000
function C.Soon()
    if C.pending then return end
    local CT = rawget(_G, "C_Timer")
    if not (CT and CT.After) then return end
    C.pending = true
    CT.After(C.LATER, function()
        C.pending = nil
        if not C.dirty then return end
        if C.job and C.JobValid(C.job) then return end   -- laeuft schon
        local cl = rawget(_G, "InCombatLockdown")
        if cl and cl() then C.Soon() return end
        C.Drive(C.StartJob())
    end)
end

-- Rechnung im Hintergrund anlegen (Coroutine ueber C.ReplayNow, haelt nach jedem Happen an)
function C.StartJob()
    local job = { gen = C.gen, realm = ns.Realm(), mv = {} }
    job.co = coroutine.create(function() return C.ReplayNow(nil, coroutine.yield) end)
    C.job = job
    return job
end

-- Passt die Rechnung noch zu den Daten (nichts geaendert, gleicher Realm)?
function C.JobValid(job)
    return job.gen == C.gen and job.realm == ns.Realm()
end

-- Einen Happen rechnen, mit all = true bis zum Ende. Rueckgabe "busy" (geht weiter), "done" (Stand uebernommen),
-- "stale" (Daten haben sich geaendert, verworfen), "error" (Fehler, beim naechsten Bedarf rechnet C.State am Stueck)
function C.RunJob(job, all)
    if C.job ~= job then return "stale" end
    if not C.JobValid(job) then C.job = nil; return "stale" end
    local keep = C.mv
    C.mv = job.mv   -- Marktwerte je Gegenstand einmal je Rechnung (C.WithValues), auch ueber mehrere Bilder
    local ok, st, fromT
    repeat
        ok, st, fromT = coroutine.resume(job.co)
    until not all or not ok or coroutine.status(job.co) == "dead"
    C.mv = keep
    if not ok then
        C.job = nil
        mod:Dbg("Kosten im Hintergrund: " .. tostring(st))
        return "error"
    end
    if coroutine.status(job.co) ~= "dead" then return "busy" end
    C.job = nil
    if not C.JobValid(job) then return "stale" end
    if C.dirty then C.state, C.realm, C.dirty = st, job.realm, false end
    return "done"
end

-- Happen fuer Happen, je Bild einer (C_Timer.After mit 0 Sek. = naechstes Bild)
function C.Drive(job)
    local CT = rawget(_G, "C_Timer")
    local function Step()
        if C.job ~= job then return end
        local r = C.RunJob(job)
        if r == "busy" then CT.After(0, Step)
        elseif r == "stale" and C.dirty then C.Soon() end
    end
    Step()
end

-- Vor dem Zusammenfassen alter Bewegungen (Moves.Prune): ihren Stand in lotBase uebernehmen
function C.Absorb(old, limit)
    return C.WithValues(C.AbsorbNow, old, limit)
end

function C.AbsorbNow(old, limit)
    local r = ns.Inventory.RealmData()
    local base = Base(r)
    local st = NewState()
    local fromT = LoadBase(st, base)
    local ev = {}
    for _, x in ipairs(C.StartEvents(fromT)) do if x.t < limit then ev[#ev + 1] = x end end
    for _, e in ipairs(old) do ev[#ev + 1] = { e = e, t = e.t or 0 } end
    Sorted(ev)
    local groups = TradeGroups(old)
    for _, x in ipairs(ev) do
        if x.start then C.Apply(st, x, groups) else C.Apply(st, x.e, groups) end
    end
    local chars = {}
    for c, x in pairs(st.chars) do chars[c] = { stock = x.stock, fee = x.fee, listed = x.listed } end
    r.lotBase = { v = C.BASE_V, untilT = limit, chars = chars, transit = st.transit }
    C.dirty = true
    C.Changed()
end

-- Buch zuruecksetzen mit Kosten (ab 0.14.1): Bestand passend zum neuen Anfangsbestand. Je Charakter und Gegenstand so
-- viele Stueck, wie er jetzt hat (Taschen, Bank, Auktionen, Ausruestung), alles Startbestand mit Kosten 0 (ab 0.14.5).
-- "Unterwegs" (Post an Twinks) bleibt passend zum Ort transit. Rueckgabe lotBase mit untilT nach dem Anfangsbestand.
C.CARRY_PLACES = { "bags", "bank", "auctions", "equip" }
local function Fit(want)
    return { n = want, k = 0, b = want, a = 0, hf = 0, hn = 0, s = want }
end

function C.CarryOver(st, t)
    local r = ns.Inventory.RealmData()
    local chars, transit = {}, {}
    for name, c in pairs(r.chars) do
        local hold = {}
        for _, place in ipairs(C.CARRY_PLACES) do
            local p = c.start and c.start.places and c.start.places[place]
            if type(p) == "table" and type(p.items) == "table" then
                for id, n in pairs(p.items) do if Num(n) and n > 0 then hold[id] = (hold[id] or 0) + n end end
            end
        end
        local old = st.chars and st.chars[name]
        local stock = {}
        for id, n in pairs(hold) do stock[id] = Fit(n) end
        local fee = {}
        for id, f in pairs(old and old.fee or {}) do if hold[id] then fee[id] = f end end
        chars[name] = { stock = stock, fee = fee }
        local tr = c.places and c.places.transit
        if type(tr) == "table" and type(tr.items) == "table" and st.transit and st.transit[name] then
            local q = {}
            for id, n in pairs(tr.items) do if Num(n) and n > 0 then q[id] = Fit(n) end end
            transit[name] = q
        end
    end
    return { v = C.BASE_V, untilT = t + 1, chars = chars, transit = transit }
end

---------------------------------------------------------------------------
-- Abfragen
---------------------------------------------------------------------------
-- Was kostete der Verkauf von n Stueck jetzt? (ohne etwas zu entnehmen, ab 0.14.3 fuer das Postfenster)
-- Rueckgabe wie Take: Kosten, Stueck ohne Bestand, Beute in Stueck, AH-Kosten (ab 0.20 Anteil n / Bestand)
function C.Peek(id, n, char)
    local st = C.State()
    local x = st.chars[char or ns.CharName()]
    local rec = x and x.stock[id]
    n = n or 0
    if not rec or rec.n <= 0 then return 0, n, 0, 0 end
    local got = math.min(n, rec.n)
    local f = got / rec.n
    return rec.k * f, n - got, (rec.b or 0) * f, (rec.a or 0) * f
end

-- Bestand mit Kosten eines Gegenstands (ab 0.20): eigener Bestand und "unterwegs" (Post an diesen Twink) zusammen.
-- char: nil = eingeloggter Charakter, "*" = alle Charaktere. Rueckgabe Summe der Felder oder nil ohne Stueck
local function Sum(st, id, char)
    local out = { n = 0, k = 0, b = 0, a = 0, hf = 0, hn = 0, s = 0 }
    local function add(rec)
        if type(rec) ~= "table" then return end
        for _, f in ipairs(FIELDS) do out[f] = out[f] + (rec[f] or 0) end
    end
    for c, x in pairs(st.chars) do if char == "*" or c == char then add(x.stock[id]) end end
    for c, tr in pairs(st.transit) do if char == "*" or c == char then add(tr[id]) end end
    if out.n <= 0 then return nil end
    return out
end
C.Sum = Sum

-- Kosten eines Gegenstands (ab 0.9 je Charakter): { avg, n, value, sn, loot, acost, next }. Ab 0.20 gibt es nur
-- noch den Durchschnitt (Kosten / Stueck), next ist derselbe Wert (fuer aeltere Aufrufer).
function C.Info(id, char)
    char = char or ns.CharName()
    local x = Sum(C.State(), id, char)
    if not x then return nil end
    local avg = x.k / x.n
    return { next = avg, avg = avg, n = x.n, value = x.k, sn = x.s, loot = x.b, acost = x.a }
end

-- Kosten je Charakter: { { name, info }, ... } (nur Charaktere mit Bestand)
function C.ByChar(id)
    local st, list, seen = C.State(), {}, {}
    for c in pairs(st.chars) do seen[c] = true end
    for c in pairs(st.transit) do seen[c] = true end
    for c in pairs(seen) do
        local info = C.Info(id, c)
        if info then list[#list + 1] = { name = c, info = info } end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

-- Einzahlung laufender Auktionen (ab 0.21, ersetzt die offenen Gebuehren von 0.16): char wie bei C.Info ("*" = alle
-- Charaktere). Rueckgabe Betrag oder nil ohne Einzahlung. Verlorene Gebuehren stecken in den Kosten je Stueck.
function C.Running(id, char)
    char = char or ns.CharName()
    local st, sum = C.State(), 0
    for c, x in pairs(st.chars) do
        if char == "*" or c == char then
            local f = x.fee and x.fee[id]
            if Num(f) and f > 0 then sum = sum + f end
        end
    end
    if sum < 0.5 then return nil end
    return sum
end

function C.Result(e) return C.State().res[e] end

-- AH-Kosten der Stueck in laufenden Auktionen (ab 0.15, fuer "davon in laufenden Auktionen" im Buch): je Charakter
-- so viele Stueck wie unter Auktionen stehen, zu ihrem Anteil der AH-Kosten. Ab 0.20 ohne Posten: nur Bestaende, deren
-- letzter Kauf im Auktionshaus ab from war (at).
function C.ListedValue(from, char)
    local st, v = C.State(), 0
    for name, c in pairs(ns.Inventory.RealmData().chars) do
        local x = st.chars[name]
        local p = type(c) == "table" and type(c.places) == "table" and c.places.auctions
        if x and type(p) == "table" and type(p.items) == "table" and (char == nil or char == "*" or char == name) then
            for id, n in pairs(p.items) do
                local rec = x.stock[id]
                if rec and rec.n > 0 and Num(n) and n > 0 and (rec.at or 0) >= (from or 0) then
                    v = v + math.min(n, rec.n) * (rec.a or 0) / rec.n
                end
            end
        end
    end
    return v
end

-- Lagerwert aller Gegenstaende (char: nil/"*" = alle Charaktere, sonst nur dieser)
function C.TotalValue(char)
    local st, v = C.State(), 0
    local function sum(t) for _, rec in pairs(t or {}) do v = v + (rec.k or 0) end end
    for c, x in pairs(st.chars) do if char == nil or char == "*" or c == char then sum(x.stock) end end
    for c, tr in pairs(st.transit) do if char == nil or char == "*" or c == char then sum(tr) end end
    return v
end

-- Tooltip-Text: "Kosten 2s" (ab 0.20 der Durchschnitt), nil ohne Bestand (char wie bei C.Info)
function C.Text(id, char)
    local info = C.Info(id, char)
    if not info then return nil end
    return L.COST_TT:format(ns.Money(math.floor(info.avg + 0.5)))
end

---------------------------------------------------------------------------
-- Tagesverlauf eines Gegenstands (ab 0.9, Reiter "Gegenstand", Konzept Peon_Ledger_Gegenstand.md G4)
---------------------------------------------------------------------------
-- Tag wie in Brokers Daten (Mitternacht nach PC-Uhr), damit beide Diagramme dieselben Tage haben
function C.DayOf(t)
    local d = date("*t", t or time())
    return math.floor(time({ year = d.year, month = d.month, day = d.day, hour = 12 }) / 86400)
end

-- Rueckgabe { days = { [Tag] = { n, avg, loot, buyN, buyV, sellN, sellV } }, first, last }; n/avg = Stand am Ende des Tages
-- (Stueck mit Posten inkl. "unterwegs", Kosten Ø je Stueck), buy/sell: Stueck und Gold (Preis je Stueck = V / N).
-- char: nil = eingeloggter Charakter, "*" = alle. Neu gerechnet bei jedem Aufruf (nur fuer den gezeigten Gegenstand).
function C.ItemDays(id, char)
    char = char or ns.CharName()
    local days, first, last = {}, nil, nil
    local function Mine(c) return char == "*" or c == char end
    local function Stand(st)
        local x = Sum(st, id, char)
        if not x then return 0, nil end
        return x.n, x.k / x.n
    end
    local function D(day)
        local r = days[day]
        if not r then r = {}; days[day] = r end
        if not first or day < first then first = day end
        if not last or day > last then last = day end
        return r
    end
    local st0 = C.Replay(function(st, e)
        if e.id ~= id then return end
        local r = D(C.DayOf(e.t))
        r.n, r.avg = Stand(st)
        if e.start or not Mine(e.c) then return end
        local k, n, m = e.k, e.n or 0, e.m or 0
        if k == "loot" and n > 0 then r.loot = (r.loot or 0) + n
        elseif (k == "ahbuy" or k == "vendor" or k == "buyback") and n > 0 then
            local res = st.res[e]
            local unit = res and res.unit
            if Num(unit) and unit > 0 then r.buyN, r.buyV = (r.buyN or 0) + n, (r.buyV or 0) + unit * n end
        elseif k == "ahsold" and m > 0 then
            local q = e.q or 1
            local gross = Num(e.gross) and e.gross or m
            r.sellN, r.sellV = (r.sellN or 0) + q, (r.sellV or 0) + gross
        elseif k == "vendor" and n < 0 and m > 0 then
            r.sellN, r.sellV = (r.sellN or 0) + (-n), (r.sellV or 0) + m
        end
    end)
    -- heute: aktueller Stand (auch ohne Bewegung heute)
    local n, avg = Stand(st0)
    if n > 0 or first then
        local r = D(C.DayOf(time()))
        r.n, r.avg = n, avg
    end
    return { days = days, first = first, last = last }
end

