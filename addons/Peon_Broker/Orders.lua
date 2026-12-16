-- Peon_Broker - Orders.lua
-- Ab 0.183 (Konzept docs/konzepte/broker/Peon_Broker_Einkaufsliste_Rezept.md, Bauabschnitt 1, KarloDerBaer 16.12.2026):
-- Auftraege = Rezept mal Anzahl. Peon_Profession legt sie ueber mod:AddOrder an (Knopf "Auf die Liste" im
-- Berufsfenster). Gespeichert accountweit, nur im Spiel (kein Abgleich mit dem Manager):
--   acc.orders    = { { id, r = Rezept, out = Ergebnis, name, n = Stueck je Herstellung, m = { [itemID] = Menge je
--                     Herstellung }, o = { itemID, ... } Reihenfolge, count = Anzahl, t = angelegt } }
--   acc.orderWays = { [itemID] = { way = { q, base, t } } }   gekauft fuer Auftraege, noch nicht im Vorrat (wie it.way)
-- Bedarf: gleiche Zutaten aus allen Auftraegen werden zusammengezaehlt und einmal gegen Vorrat und unterwegs gerechnet.
-- In der Ansicht bekommt der aeltere Auftrag den Vorrat zuerst, so ist die Summe von Fehlt je Zeile das, was zu kaufen ist.
-- Die Ansicht "Nach Rezept" steht im Reiter Listen ganz oben in der Liste der Listen (Buy.lua).

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local O = {}
ns.Orders = O

O.LIST_ID = "orders"   -- Kennung fuer Einkaufen und Fehlt (Buy.NeedFor, Quick.FromList)
O.COUNT_MAX = 999

local function Num(v) return type(v) == "number" and v == v and not Peon.IsSecret(v) end

function O.List()
    local a = mod.acc
    if type(a) ~= "table" then return {} end
    if type(a.orders) ~= "table" then a.orders = {} end
    return a.orders
end

function O.Ways()
    local a = mod.acc
    if type(a) ~= "table" then return {} end
    if type(a.orderWays) ~= "table" then a.orderWays = {} end
    return a.orderWays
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

-- Auftrag anlegen. x = { r, out, name, n, mats (siehe O.Mats), o, count }. Gleiches Rezept: die Anzahl wird nicht
-- kleiner (wie bisher die Wunschmenge in "Material"), die Zutaten kommen neu aus dem Rezept.
-- Rueckgabe: Auftrag, neu (true) oder nil bei falschen Angaben
function O.Add(x)
    if type(x) ~= "table" then return nil end
    local r, out = tonumber(x.r), tonumber(x.out)
    local m, o = O.Mats(x.mats or x.m, x.o)
    if not (r or out) or not next(m) then return nil end
    local count = math.max(1, math.min(O.COUNT_MAX, math.floor(tonumber(x.count) or 1)))
    local list = O.List()
    local e, isNew
    for _, have in ipairs(list) do
        if (r and have.r == r) or (not r and have.out == out) then e = have end
    end
    if not e then
        e = { id = ("o%.0f_%d"):format(time(), math.random(1, 1000000)), t = time(), count = 0 }
        list[#list + 1] = e
        isNew = true
    end
    e.r, e.out = r, out
    e.name = (type(x.name) == "string" and x.name ~= "" and x.name) or e.name or (out and ns.GetItemInfo(out)) or tostring(r)
    e.n = tonumber(x.n) or e.n or 1
    e.m, e.o = m, o
    e.count = math.max(tonumber(e.count) or 0, count)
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

function O.SetCount(id, count)
    local e = O.Find(id)
    count = math.floor(tonumber(count) or 0)
    if not e or count < 1 then return false end
    count = math.min(O.COUNT_MAX, count)
    if e.count == count then return false end
    e.count = count
    O.Changed()
    return true
end

function O.Changed()
    local B = ns.Buy
    if B and B.view then B.Refresh() elseif B then B.UpdateBadge() end
end

-- Bedarf aller Auftraege: { [id] = Stueck }, Reihenfolge der ersten Nennung
function O.Need()
    local need, order = {}, {}
    for _, e in ipairs(O.List()) do
        for _, id in ipairs(type(e.o) == "table" and e.o or {}) do
            local q = type(e.m) == "table" and tonumber(e.m[id])
            if q then
                if not need[id] then order[#order + 1] = id end
                need[id] = (need[id] or 0) + q * (tonumber(e.count) or 1)
            end
        end
    end
    return need, order
end

function O.Stock(id) return ns.Buy.Stock(id) end

function O.Way(id, stock)
    local w = O.Ways()[id]
    if not w then return 0 end
    local left = ns.Buy.Way(w, id, stock)
    if not w.way then O.Ways()[id] = nil end
    return left
end

-- Was fuer alle Auftraege zusammen noch fehlt (nil, wenn kein Auftrag den Gegenstand braucht)
function O.Missing(key)
    local id = ns.Data.ItemID(key)
    local need = id and O.Need()[id]
    if not need then return nil end
    local stock = O.Stock(id)
    return math.max(0, need - stock - O.Way(id, stock))
end

-- Kauf verbuchen (aus Buy.OnPurchase): hoechstens was den Auftraegen fehlt. Rueckgabe: verbuchte Menge
function O.OnPurchase(id, qty)
    if not (Num(id) and Num(qty) and qty > 0) then return 0 end
    local miss = O.Missing(id)
    if not miss or miss <= 0 then return 0 end
    local n = math.min(miss, qty)
    local ways = O.Ways()
    local w = ways[id]
    if w and type(w.way) == "table" then w.way.q, w.way.t = w.way.q + n, time()
    else ways[id] = { way = { q = n, base = O.Stock(id), t = time() } } end
    return n
end

-- Zeilen der Ansicht: je Auftrag eine Kopfzeile, darunter seine Zutaten. pos haelt die Reihenfolge.
-- Kopfzeile: kind "order", wish = Anzahl, need = Zahl der Zutaten, die noch fehlen, cost = etwa die Kosten dafuer.
-- Zutat: kind "mat", wish = Bedarf dieses Auftrags, need = was ihm nach Vorrat und unterwegs noch fehlt.
function O.Rows(price)
    local rows, pool, pos = {}, {}, 0
    local list = {}
    for _, e in ipairs(O.List()) do list[#list + 1] = e end
    table.sort(list, function(a, b) return (tonumber(a.t) or 0) < (tonumber(b.t) or 0) end)
    local function Pool(id)
        if pool[id] == nil then
            local stock = O.Stock(id)
            pool[id] = stock + O.Way(id, stock)
        end
        return pool[id]
    end
    for _, e in ipairs(list) do
        pos = pos + 1
        local head = { kind = "order", order = e.id, key = e.out, pos = pos, wish = e.count, need = 0,
                       name = (e.name or "?") .. " x" .. tostring(e.count or 1) }
        rows[#rows + 1] = head
        local missing, cost, noPrice = 0, 0, false
        for _, id in ipairs(type(e.o) == "table" and e.o or {}) do
            local q = type(e.m) == "table" and tonumber(e.m[id])
            if q then
                pos = pos + 1
                local want = q * (tonumber(e.count) or 1)
                local have = Pool(id)
                local take = math.min(have, want)
                pool[id] = have - take
                local r = { kind = "mat", order = e.id, key = id, pos = pos, wish = want, need = want - take }
                r.done = r.need == 0
                if r.need > 0 then
                    missing = missing + 1
                    local p = price and price(id)
                    if p then cost = cost + p * r.need else noPrice = true end
                end
                rows[#rows + 1] = r
            end
        end
        head.need = missing
        head.cost = missing > 0 and cost or nil
        head.costPart = noPrice
        head.done = missing == 0
    end
    return rows
end

---------------------------------------------------------------------------
-- Schnittstelle fuer Peon_Profession (ab 0.183): broker:AddOrder({ r, out, name, n, mats, count })
---------------------------------------------------------------------------
function mod:AddOrder(x)
    local e, isNew = O.Add(x)
    if not e then return nil end
    return e.count, isNew
end
