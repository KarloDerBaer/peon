-- Peon_Broker - Orders.lua
-- Ab 0.183 (Konzept docs/konzepte/broker/Peon_Broker_Einkaufsliste_Rezept.md, Bauabschnitt 1, KarloDerBaer 16.12.2026):
-- Auftraege = Rezept mal Anzahl. Peon_Profession legt sie ueber mod:AddOrder an (Knopf "Auf die Liste" im
-- Berufsfenster). Gespeichert je Charakter (ab 0.187, vorher accountweit), nur im Spiel (kein Abgleich mit dem Manager):
--   char.orders    = { { id, r = Rezept, out = Ergebnis, name, n = Stueck je Herstellung, m = { [itemID] = Menge je
--                     Herstellung }, o = { itemID, ... } Reihenfolge, count = Anzahl, t = angelegt } }
--   char.orderWays = { [itemID] = { way = { q, base, t } } }   gekauft fuer Auftraege, noch nicht im Vorrat (wie it.way)
-- Bedarf: gleiche Zutaten aus allen Auftraegen werden zusammengezaehlt und einmal gegen Vorrat und unterwegs gerechnet.
-- In der Ansicht bekommt der aeltere Auftrag den Vorrat zuerst, so ist die Summe von Fehlt je Zeile das, was zu kaufen ist.
-- Die Ansicht "Nach Rezept" steht im Reiter Listen ganz oben in der Liste der Listen (Buy.lua).
-- Ab 0.189 (Konzept Abschnitt 7, KarloDerBaer 16.12.2026): neue Auftraege kommen mit Anzahl 0 (Menge nur in Broker),
-- je Auftrag alts = true (Vorrat der Twinks zaehlt mit, Vorgabe aus), fold = true (Zutaten zugeklappt),
-- made = true (heruntergezaehlt, erst dann heisst Anzahl 0 "fertig"). Vorrat ist nur noch der eigene (Taschen, Bank),
-- der Haken "Twinks mitzaehlen" der Listen gilt hier nicht.
-- Ab 0.191 (Konzept docs/konzepte/broker/Peon_Broker_Nach_Rezept_2.md, KarloDerBaer 17.12.2026):
--   Herstellen ist ohne eigene Wahl immer die Vorgabe, ist Kaufen guenstiger, steht ein Hinweis an der Zeile (cheaper).
--   Herstellen-Zeilen lassen sich trotzdem kaufen: craftNeed[id] zaehlt fuer O.Missing und O.OnPurchase (Kauffehler).
--   Zwischenprodukte lassen sich einzeln zuklappen (e.folds[Pfad] = true, Pfad wie "5001" oder "5001/5003").
--   Rezepte mit Abklingzeit (Profession mod:CraftsUntil): nur so oft herstellen, wie es bis "Fertig bis" geht
--   (e.till: now, h1, h4, day, any, Vorgabe now), den Rest kaufen (Zeile part). Twinks zaehlen nur mit Haken alts.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local O = {}
ns.Orders = O

O.LIST_ID = "orders"   -- Kennung fuer Einkaufen und Fehlt (Buy.NeedFor, Quick.FromList)
O.COUNT_MAX = 999

local function Num(v) return type(v) == "number" and v == v and not Peon.IsSecret(v) end

-- ab 0.187 (KarloDerBaer 16.12.2026): je Charakter in char.orders und char.orderWays (bis 0.186 accountweit in
-- acc.orders und acc.orderWays). Alte Auftraege uebernimmt einmal der erste Charakter, der sich danach einloggt.
function O.Migrate()
    local a, c = mod.acc, mod.char
    if type(a) ~= "table" or type(c) ~= "table" then return false end
    if a.orders == nil and a.orderWays == nil then return false end
    if type(a.orders) == "table" and next(a.orders) and type(c.orders) ~= "table" then c.orders = a.orders end
    if type(a.orderWays) == "table" and next(a.orderWays) and type(c.orderWays) ~= "table" then c.orderWays = a.orderWays end
    a.orders, a.orderWays = nil, nil
    return true
end

-- ab 0.189: Auftraege mit Anzahl 0 aus der Zeit davor sind heruntergezaehlt (nur so kam die 0 zustande)
function O.MigrateMade()
    local c = mod.char
    if type(c) ~= "table" or (tonumber(c.orderV) or 0) >= 2 then return false end
    for _, e in ipairs(type(c.orders) == "table" and c.orders or {}) do
        if (tonumber(e.count) or 0) <= 0 then e.made = true end
    end
    c.orderV = 2
    return true
end

function O.List()
    local c = mod.char
    if type(c) ~= "table" then return {} end
    if type(c.orders) ~= "table" then c.orders = {} end
    return c.orders
end

function O.Ways()
    local c = mod.char
    if type(c) ~= "table" then return {} end
    if type(c.orderWays) ~= "table" then c.orderWays = {} end
    return c.orderWays
end

function O.Find(id)
    for i, o in ipairs(O.List()) do if o.id == id then return o, i end end
    return nil
end

-- Zutaten in einheitliche Form: m = { [id] = Menge }, o = Reihenfolge. Erlaubt { { id, q } } oder { [id] = q }.
function O.Mats(mats, order)
    local m, o = {}, {}
    if type(mats) ~= "table" then return m, o end
    local function Put(id, q)
        id, q = tonumber(id), tonumber(q)
        if id and q and q > 0 then
            if not m[id] then o[#o + 1] = id end
            m[id] = (m[id] or 0) + q
        end
    end
    if mats[1] ~= nil then
        for _, x in ipairs(mats) do if type(x) == "table" then Put(x.id, x.q) end end
    else
        local ids = {}
        if type(order) == "table" then for _, id in ipairs(order) do if mats[id] then ids[#ids + 1] = id end end end
        local seen = {}
        for _, id in ipairs(ids) do seen[id] = true end
        local rest = {}
        for id in pairs(mats) do if not seen[id] then rest[#rest + 1] = id end end
        table.sort(rest, function(a, b) return (tonumber(a) or 0) < (tonumber(b) or 0) end)
        for _, id in ipairs(rest) do ids[#ids + 1] = id end
        for _, id in ipairs(ids) do Put(id, mats[id]) end
    end
    return m, o
end

-- Auftrag zu Rezept r (oder Ergebnis out, wenn r fehlt)
function O.FindRecipe(r, out)
    r, out = tonumber(r), tonumber(out)
    for i, e in ipairs(O.List()) do
        if (r and tonumber(e.r) == r) or (not r and out and tonumber(e.out) == out) then return e, i end
    end
    return nil
end

-- Auftrag anlegen. x = { r, out, name, n, mats (siehe O.Mats), o, count }. Gleiches Rezept: die Anzahl wird nicht
-- kleiner (wie bisher die Wunschmenge in "Material"), die Zutaten kommen neu aus dem Rezept.
-- ab 0.189: ohne count Anzahl 0 (Berufsfenster, die Menge wird nur in Broker eingestellt)
-- Rueckgabe: Auftrag, neu (true) oder nil bei falschen Angaben
function O.Add(x)
    if type(x) ~= "table" then return nil end
    local r, out = tonumber(x.r), tonumber(x.out)
    local m, o = O.Mats(x.mats or x.m, x.o)
    if not (r or out) or not next(m) then return nil end
    local count = math.max(0, math.min(O.COUNT_MAX, math.floor(tonumber(x.count) or 0)))
    local list = O.List()
    local e, isNew = O.FindRecipe(r, out), nil
    if not e then
        e = { id = ("o%.0f_%d"):format(time(), math.random(1, 1000000)), t = time(), count = 0 }
        list[#list + 1] = e
        isNew = true
    elseif (tonumber(e.count) or 0) <= 0 then
        e.t = time()   -- ab 0.186: ein fertiger Auftrag kommt wie neu ans Ende
    end
    e.r, e.out = r, out
    e.name = (type(x.name) == "string" and x.name ~= "" and x.name) or e.name or (out and ns.GetItemInfo(out)) or tostring(r)
    e.n = tonumber(x.n) or e.n or 1
    e.m, e.o = m, o
    local before = tonumber(e.count) or 0
    e.count = math.max(before, count)
    if e.count > before then e.made = nil end
    O.Changed()
    return e, isNew or false
end

function O.Remove(id)
    local _, i = O.Find(id)
    if not i then return false end
    table.remove(O.List(), i)
    O.Changed()
    return true
end

-- ab 0.189: Rezept vom Berufsfenster wieder herunternehmen (Haken Einkaufsliste aus)
function O.RemoveRecipe(r, out)
    local e = O.FindRecipe(r, out)
    if not e then return false end
    return O.Remove(e.id)
end

-- ab 0.189 auch 0 (dann "Menge eintragen"). Eine neue Anzahl ueber 0 macht einen fertigen Auftrag wieder aktiv.
function O.SetCount(id, count)
    local e = O.Find(id)
    count = math.floor(tonumber(count) or -1)
    if not e or count < 0 then return false end
    count = math.min(O.COUNT_MAX, count)
    if e.count == count then return false end
    e.count = count
    if count > 0 then e.made = nil end
    O.Changed()
    return true
end

-- ab 0.189: Vorrat der Twinks fuer diesen Auftrag mitzaehlen (Vorgabe aus)
function O.SetAlts(id, on)
    local e = O.Find(id)
    if not e then return false end
    on = on and true or nil
    if e.alts == on then return false end
    e.alts = on
    O.Changed()
    return true
end

-- ab 0.189: Zutaten auf- und zuklappen (fold = true: zu)
function O.SetFold(id, on)
    local e = O.Find(id)
    if not e then return false end
    on = on and true or nil
    if e.fold == on then return false end
    e.fold = on
    O.Changed()
    return true
end

function O.Changed()
    local B = ns.Buy
    if B and B.view then B.Refresh() elseif B then B.UpdateBadge() end
end

-- ab 0.189: nur der eigene Vorrat (Taschen, Bank), die Twinks zaehlen je Auftrag (O.Others)
function O.Stock(id) return ns.Stock.Own(id) end
function O.Others(id) return ns.Stock.OthersAny(id) end

function O.Way(id, stock)
    local w = O.Ways()[id]
    if not w then return 0 end
    local left = ns.Buy.Way(w, id, stock)
    if not w.way then O.Ways()[id] = nil end
    return left
end

-- Preis je Stueck fuer die Rechnung: guenstigstes Angebot (live oder Scan), Haendler wenn guenstiger.
-- Rueckgabe: Preis, vom Haendler (true), live abgefragt (true)
function O.Price(id)
    local B = ns.Buy
    local e = ns.Data.Lookup(id)
    local live = B and B.live and B.live[id]
    local levels = live and live.rows or ns.Data.ParseLevels(type(e) == "table" and e.lv)
    local cheapest
    for _, r in ipairs(levels or {}) do
        if (r.qty - math.min(r.own or 0, r.qty)) > 0 and (not cheapest or r.price < cheapest) then cheapest = r.price end
    end
    local vp = ns.Merchant and ns.Merchant.Price(id)
    if vp and (not cheapest or vp < cheapest) then return vp, true, live ~= nil end
    return cheapest, false, live ~= nil
end

-- ab 0.184 (Bauabschnitt 2): Rezept fuer einen Gegenstand aus Peon_Profession (mod:RecipeFor, ab Profession 0.10.0),
-- Rezepte aller eigenen Charaktere. nil ohne Profession oder ohne Rezept.
O.MAX_DEPTH = 3   -- so viele Stufen Zutaten stehen hoechstens unter dem Auftrag
function O.RecipeFor(id)
    local p = Peon.GetModule and Peon:GetModule("profession")
    if type(p) ~= "table" or type(p.RecipeFor) ~= "function" then return nil end
    local ok, rec = pcall(p.RecipeFor, p, id)
    if ok and type(rec) == "table" and type(rec.m) == "table" and type(rec.o) == "table" then return rec end
    return nil
end

-- Kaufen oder Herstellen: gespeichert je Auftrag in e.how[id] ("buy" oder "craft"). Ohne Wahl der guenstigere Weg:
-- Herstellen, wenn die Zutaten zu Kaufpreisen je Stueck weniger kosten als der Kauf (oder es nichts zu kaufen gibt).
function O.SetHow(orderId, id, how)
    local e = O.Find(orderId)
    id = tonumber(id)
    if not (e and id) or (how ~= "buy" and how ~= "craft" and how ~= nil) then return false end
    if type(e.how) ~= "table" then e.how = {} end
    if e.how[id] == how then return false end
    e.how[id] = how
    if not next(e.how) then e.how = nil end
    O.Changed()
    return true
end

-- ab 0.191: Fertig bis je Auftrag (Abklingzeit). Sekunden ab jetzt, any = ohne Grenze
O.TILL = { { "now", 0 }, { "h1", 3600 }, { "h4", 14400 }, { "day", 86400 }, { "any", nil } }
function O.TillKey(e)
    local k = type(e) == "table" and e.till or nil
    for _, t in ipairs(O.TILL) do if t[1] == k then return k end end
    return "now"
end
-- Uhrzeit, bis zu der hergestellt wird (nil = ohne Grenze)
function O.Deadline(e)
    local k = O.TillKey(e)
    for _, t in ipairs(O.TILL) do if t[1] == k then return t[2] and (time() + t[2]) or nil end end
    return time()
end
function O.SetTill(id, key)
    local e = O.Find(id)
    if not e then return false end
    local ok = false
    for _, t in ipairs(O.TILL) do if t[1] == key then ok = true end end
    if not ok then return false end
    if key == "now" then key = nil end
    if e.till == key then return false end
    e.till = key
    O.Changed()
    return true
end

-- ab 0.191: ein Zwischenprodukt zu- oder aufklappen (path aus O.Plan)
-- ab 0.195: closedByDefault = zugeklappt ist die Vorgabe (Kaufen ist guenstiger), dann wird Aufklappen als false gemerkt
function O.SetFoldPath(id, path, on, closedByDefault)
    local e = O.Find(id)
    if not (e and type(path) == "string") then return false end
    if closedByDefault then
        if on then on = nil else on = false end   -- zugeklappt ist die Vorgabe, offen wird als false gemerkt
    else
        on = on and true or nil
    end
    if type(e.folds) ~= "table" then e.folds = {} end
    if e.folds[path] == on then return false end
    e.folds[path] = on
    if not next(e.folds) then e.folds = nil end
    O.Changed()
    return true
end

-- ab 0.191: Abklingzeiten aus Peon_Profession (ab 0.15.0). nil ohne Profession oder ohne Abklingzeit
local function Prof()
    local p = Peon.GetModule and Peon:GetModule("profession")
    return type(p) == "table" and p or nil
end
function O.Cooldown(r)
    local p = Prof()
    if not (p and type(p.Cooldown) == "function" and r) then return nil end
    local ok, info = pcall(p.Cooldown, p, r)
    return ok and type(info) == "table" and info or nil
end
-- Wie oft bis zur Uhrzeit bis (nil = ohne Grenze), naechste Bereitschaft
function O.CraftsUntil(r, bis, onlyMe)
    local p = Prof()
    if not (p and type(p.CraftsUntil) == "function" and r) or bis == nil then return nil end
    local ok, n, _, nextReady = pcall(p.CraftsUntil, p, r, bis, onlyMe)
    if ok and Num(n) then return n, nextReady end
    return nil
end

function O.CraftUnit(rec, price)
    local sum = 0
    for _, sid in ipairs(rec.o) do
        local p = price(sid)
        if not p then return nil end
        sum = sum + p * rec.m[sid]
    end
    return sum / (tonumber(rec.n) or 1)
end

-- Plan aller Auftraege. Zeilen: je Auftrag eine Kopfzeile, darunter seine Zutaten (depth 1), bei Herstellen deren
-- Zutaten eine Stufe tiefer. pos haelt die Reihenfolge. Der aeltere Auftrag bekommt Vorrat und unterwegs zuerst.
--   Kopfzeile: kind "order", wish = Anzahl, open = Zahl der Zeilen zum Kaufen, die noch fehlen, cost = etwa die Kosten,
--              alts = Twinks zaehlen mit, fold = zugeklappt, fin = fertig hergestellt, zero = Anzahl 0 ohne Herstellen
--   Zutat:     kind "mat", wish = Bedarf, need = was nach Vorrat fehlt, alt = was die Twinks davon abdecken,
--              how = "buy" oder "craft", canCraft, by, crafts = so oft herstellen, auto = ohne eigene Wahl
-- buy[id] = was zu kaufen ist (Summe der Zeilen zum Kaufen), total[id] = Bedarf dieser Zeilen, alt[id] = was davon
-- die Twinks abdecken (Rest bei Twinks). Vorrat der Twinks zaehlt nur fuer Auftraege mit alts, einmal fuer alle.
function O.Plan(price)
    price = price or function(id) return (O.Price(id)) end
    local rows, pool, altPool, pos, recs = {}, {}, {}, 0, {}
    local buy, total, alt, craftNeed = {}, {}, {}, {}
    local function Rec(id)
        if recs[id] == nil then recs[id] = O.RecipeFor(id) or false end
        return recs[id] or nil
    end
    local function Pool(id)
        if pool[id] == nil then
            local stock = O.Stock(id)
            pool[id] = stock + O.Way(id, stock)
        end
        return pool[id]
    end
    local function AltPool(id)
        if altPool[id] == nil then altPool[id] = math.max(0, tonumber(O.Others(id)) or 0) end
        return altPool[id]
    end
    local list = {}
    for _, e in ipairs(O.List()) do list[#list + 1] = e end
    table.sort(list, function(a, b) return (tonumber(a.t) or 0) < (tonumber(b.t) or 0) end)

    -- ab 0.195 (KarloDerBaer 17.12.2026): Zutaten, die ein eigener Charakter herstellen kann, stehen auf jeder Ebene unten
    local function Sorted(ids, depth, seen, e)
        local plain, craft = {}, {}
        for _, id in ipairs(ids) do
            local can = depth < O.MAX_DEPTH and not seen[id] and id ~= e.out and Rec(id) ~= nil
            if can then craft[#craft + 1] = id else plain[#plain + 1] = id end
        end
        for _, id in ipairs(craft) do plain[#plain + 1] = id end
        return plain
    end

    -- eine Zutat mit Bedarf want. Rueckgabe: Kosten, Preis fehlt, Zahl der Zeilen zum Kaufen mit Fehlt
    -- ab 0.191: path = Weg im Baum ("5001/5003"), parent = Pfad der Zeile darueber (nil unter dem Auftrag)
    local function Expand(e, id, want, depth, seen, parent)
        pos = pos + 1
        local path = parent and (parent .. "/" .. tostring(id)) or tostring(id)
        local have = Pool(id)
        local take = math.min(have, want)
        pool[id] = have - take
        local altTake = 0
        if e.alts and want - take > 0 then   -- ab 0.189: Twinks je Auftrag
            local ah = AltPool(id)
            altTake = math.min(ah, want - take)
            altPool[id] = ah - altTake
        end
        local r = { kind = "mat", order = e.id, key = id, pos = pos, depth = depth, wish = want, need = want - take - altTake,
                    alt = altTake, path = path, parent = parent }
        rows[#rows + 1] = r
        local rec = depth < O.MAX_DEPTH and not seen[id] and id ~= e.out and Rec(id) or nil
        local how = "buy"
        if rec then
            r.canCraft, r.by, r.recipe = true, rec.by, rec.r
            r.names, r.profName, r.cd = rec.names, rec.profName, rec.cd   -- ab 0.191 (Profession 0.15.0)
            -- ab 0.191: Herstellen ist die Vorgabe. Ist Kaufen guenstiger, nur ein Hinweis (cheaper, save je Stueck)
            local cu, bp = O.CraftUnit(rec, price), price(id)
            r.craftUnit, r.buyUnit = cu, bp
            if cu and bp and bp < cu then r.cheaper, r.saveUnit = true, cu - bp end
            local own = type(e.how) == "table" and e.how[id] or nil
            if own then how = own
            else
                r.auto = true
                how = "craft"
            end
        end
        r.how = how
        r.done = r.need == 0
        -- ab 0.195: Selbst an, aber Kaufen ist guenstiger: darunter eine Zeile "Kauf guenstiger als Herstellung".
        -- Zugeklappt (Vorgabe) wird das Produkt gekauft, aufgeklappt hergestellt und seine Zutaten gekauft.
        if how == "craft" and r.cheaper and r.need > 0 then
            local f = nil
            if type(e.folds) == "table" then f = e.folds[path] end
            local closed = f ~= false   -- nur ausdruecklich aufgeklappt (false) ist offen
            pos = pos + 1
            rows[#rows + 1] = { kind = "note", order = e.id, key = id, pos = pos, depth = depth + 1, path = path, parent = parent,
                                fold = closed or nil, save = r.saveUnit, qty = r.need }
            if closed then how, r.how, r.cheapBuy = "buy", "buy", true end
        end
        if how == "craft" then
            r.fold = (not r.cheaper) and type(e.folds) == "table" and e.folds[path] == true or nil   -- ab 0.195 klappt bei guenstigerem Kauf die Zeile darunter
            if r.need <= 0 then return 0, false, 0 end
            local n1 = tonumber(rec.n) or 1
            local crafts = math.ceil(r.need / n1)
            -- ab 0.191: Abklingzeit. Ohne Haken Twinks nur der eingeloggte Charakter
            if rec.cd then
                r.till = O.TillKey(e)
                local cap, nextReady = O.CraftsUntil(rec.r, O.Deadline(e), not e.alts)
                r.cap, r.nextReady = cap, nextReady
                if cap and cap < crafts then crafts = math.max(0, cap) end
            end
            local craftQty = math.min(r.need, crafts * n1)
            r.crafts, r.craftQty, r.buyQty = crafts, craftQty, r.need - craftQty
            craftNeed[id] = (craftNeed[id] or 0) + craftQty   -- ab 0.191: trotzdem kaufen (Kauffehler)
            local cost, noPrice, n = 0, false, 0
            if r.buyQty > 0 then
                -- ab 0.191: was die Abklingzeit nicht schafft, wird gekauft (eigene Zeile zum Kaufen)
                pos = pos + 1
                local b = { kind = "mat", part = true, order = e.id, key = id, pos = pos, depth = depth + 1, wish = r.buyQty,
                            need = r.buyQty, alt = 0, how = "buy", path = path .. "/buy", parent = path }
                rows[#rows + 1] = b
                buy[id] = (buy[id] or 0) + r.buyQty
                total[id] = (total[id] or 0) + r.buyQty
                local p = price(id)
                if p then cost = cost + p * r.buyQty else noPrice = true end
                n = n + 1
            end
            if crafts > 0 then
                local sub = {}
                for k, v in pairs(seen) do sub[k] = v end
                sub[id] = true
                for _, sid in ipairs(Sorted(rec.o, depth + 1, sub, e)) do
                    local c, np, k = Expand(e, sid, rec.m[sid] * crafts, depth + 1, sub, path)
                    cost, noPrice, n = cost + c, noPrice or np, n + k
                end
            end
            r.cost = cost
            return cost, noPrice, n
        end
        buy[id] = (buy[id] or 0) + r.need
        total[id] = (total[id] or 0) + want
        if altTake > 0 then alt[id] = (alt[id] or 0) + altTake end
        if r.need <= 0 then return 0, false, 0 end
        local p = price(id)
        if p then return p * r.need, false, 1 end
        return 0, true, 1
    end

    for _, e in ipairs(list) do
        pos = pos + 1
        local head = { kind = "order", order = e.id, key = e.out, pos = pos, wish = e.count, open = 0,
                       name = (e.name or "?") .. " x" .. tostring(e.count or 0), alts = e.alts == true, fold = e.fold == true }
        rows[#rows + 1] = head
        -- ab 0.186: fertig hergestellt (Anzahl 0), grau ohne Zutaten, bleibt stehen bis zum Loeschen.
        -- ab 0.189: Anzahl 0 ohne Herstellen (neu aus dem Berufsfenster) heisst "Menge eintragen"
        if (tonumber(e.count) or 0) <= 0 then
            if e.made then
                head.fin, head.done = true, true
                head.name = (e.name or "?") .. " (" .. L.ORD_FIN_MARK .. ")"
            else
                head.zero = true
                head.name = (e.name or "?") .. " (" .. L.ORD_ZERO_MARK .. ")"
            end
        else
            local cost, noPrice, missing = 0, false, 0
            for _, id in ipairs(Sorted(type(e.o) == "table" and e.o or {}, 1, {}, e)) do
                local q = type(e.m) == "table" and tonumber(e.m[id])
                if q then
                    local c, np, n = Expand(e, id, q * (tonumber(e.count) or 1), 1, {}, nil)
                    cost, noPrice, missing = cost + c, noPrice or np, missing + n
                end
            end
            head.open = missing
            head.cost = missing > 0 and cost or nil
            head.costPart = noPrice
            head.done = missing == 0
        end
    end
    return { rows = rows, buy = buy, total = total, alt = alt, craftNeed = craftNeed }
end

function O.Rows(price) return O.Plan(price).rows end

-- Bedarf aller Zeilen zum Kaufen: { [id] = Stueck }
function O.Need() return O.Plan().total end

-- Was fuer alle Auftraege zusammen noch zu kaufen ist (nil, wenn kein Auftrag den Gegenstand braucht).
-- ab 0.191 auch, was Herstellen-Zeilen fehlt (trotzdem kaufen, Kauffehler bis 0.189)
function O.Missing(key)
    local id = ns.Data.ItemID(key)
    if not id then return nil end
    local p = O.Plan()
    if p.total[id] == nil and p.craftNeed[id] == nil then return nil end
    return (p.buy[id] or 0) + (p.craftNeed[id] or 0)
end

-- ab 0.189: was die Twinks fuer Auftraege mit Haken abdecken (0 ohne)
function O.Rest(key)
    local id = ns.Data.ItemID(key)
    if not id then return 0 end
    return O.Plan().alt[id] or 0
end

-- Kauf verbuchen (aus Buy.OnPurchase): hoechstens was den Auftraegen fehlt, ab 0.189 dazu der Rest bei Twinks
-- (ein Kauf dafuer ersetzt den Vorrat der Twinks). Rueckgabe: verbuchte Menge
-- ab 0.196: pre = eigener Vorrat vor dem Kauf (falls die Ware schon da ist, bevor der Kauf verbucht wird)
function O.OnPurchase(id, qty, pre)
    if not (Num(id) and Num(qty) and qty > 0) then return 0 end
    local p = O.Plan()
    if p.total[id] == nil and p.craftNeed[id] == nil then return 0 end
    local miss = (p.buy[id] or 0) + (p.alt[id] or 0) + (p.craftNeed[id] or 0)   -- ab 0.191 auch Herstellen-Zeilen
    if miss <= 0 then return 0 end
    local n = math.min(miss, qty)
    local ways = O.Ways()
    local w = ways[id]
    -- ab 0.196: schon angekommen (Vorrat seit dem Kauf gestiegen) zaehlt nicht als unterwegs
    local stock = O.Stock(id)
    local q = math.max(0, n - ((Num(pre) and pre < stock) and (stock - pre) or 0))
    if q > 0 and w and type(w.way) == "table" then w.way.q, w.way.t = w.way.q + q, time()
    elseif q > 0 then ways[id] = { way = { q = q, base = stock, t = time() } } end
    return n
end

-- ab 0.186 (Bauabschnitt 4): Herstellen zaehlt den Auftrag herunter. Die Rezeptnummer ist zugleich die Zaubernummer,
-- die UNIT_SPELLCAST_SUCCEEDED je hergestelltem Stueck meldet. Bei 0 bleibt der Auftrag grau stehen.
-- Rueckgabe: der Auftrag oder nil
function O.OnCraft(spellID)
    if not Num(spellID) then return nil end
    for _, e in ipairs(O.List()) do
        local c = tonumber(e.count) or 0
        if tonumber(e.r) == spellID and c > 0 then
            e.count = c - 1
            if e.count == 0 then e.made = true; mod:Print(L.ORD_FINISHED:format(e.name or "?")) end
            O.Changed()
            return e
        end
    end
    return nil
end

function O.Init()
    O.Migrate()   -- ab 0.187
    O.MigrateMade()   -- ab 0.189
    pcall(mod.RegisterEvent, mod, "UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
        if unit == "player" then mod:Call("Auftraege", O.OnCraft, spellID) end
    end)
end

---------------------------------------------------------------------------
-- Schnittstelle fuer Peon_Profession (ab 0.183): broker:AddOrder({ r, out, name, n, mats, count })
-- ab 0.189: ohne count Anzahl 0. Rueckgabe: Anzahl, neu (die Anzahl kann 0 sein, nil = nicht angelegt)
---------------------------------------------------------------------------
function mod:AddOrder(x)
    local e, isNew = O.Add(x)
    if not e then return nil end
    return e.count, isNew
end

-- ab 0.189: steht das Rezept auf der Einkaufsliste? Rueckgabe: Anzahl (auch 0) oder nil
function mod:HasOrder(r, out)
    local e = O.FindRecipe(r, out)
    return e and (tonumber(e.count) or 0) or nil
end

-- ab 0.189: Rezept samt Anzahl von der Einkaufsliste nehmen. Rueckgabe: true, wenn es dort stand
function mod:RemoveOrder(r, out)
    return O.RemoveRecipe(r, out)
end
