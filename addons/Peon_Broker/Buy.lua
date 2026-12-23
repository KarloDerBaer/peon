-- Peon_Broker - Buy.lua
-- Reiter "Einkaufsliste" (Bauabschnitt 7, abgestimmt 30.09.2026, Peon_Broker_Einkaufen.md, Rechenmodell Kap. 5):
--   Einkaufslisten (ab 0.34 accountweit und abgeglichen mit dem Peon Manager, Shop.lua; Rabatt x % unter dem Median je Liste,
--   Wunschmenge und optionaler eigener Hoechstpreis je Gegenstand).
--   Schnaeppchen: ab 0.14 eigener Reiter "Radar" (Radar.lua); B.Deals/B.ScanFresh/B.live werden dort genutzt.
-- Anklicken: Live-Abfrage und Anzeige in Blizzards Kaufen-Ansicht. "Kaufen": Rueckfrage mit Preis, dann kaufen.
-- Ab 0.136 (U4, Konzept Peon_Broker_Schlank.md 7, KarloDerBaer 24./25.11.2026): Reiter Listen schlank.
--   Spalten Gegenstand, Brauche, Fehlt, Hoechstpreis, Guenstigstes (mit Hinweis Haendler), x (Zeile loeschen).
--   Jeder Kauf zaehlt sofort, ob aus Brokers Einkaufen oder aus Blizzards Kaufen: Broker liest Gegenstand und Menge
--   beim Bestaetigen des Spiels mit (B.HookPurchases) und merkt sie als "unterwegs" (it.way, nur im Spiel), bis die
--   Ware in Taschen oder Bank ist. Fehlt = Brauche minus Vorrat minus unterwegs (KarloDerBaer 25.11.2026, so bleiben
--   die Listen aus Peon_Profession richtig). Erledigtes wird grau und bleibt stehen, ein Regler setzt Brauche neu.
--   Die Kaufzeile unter der Liste entfaellt, Doppelklick oeffnet das Einkaufen mit der Menge, die noch fehlt.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod
local W = ns.Window

local B = {}
ns.Buy = B

-- ab 0.190 (KarloDerBaer 17.12.2026, Nach Rezept fragt zu langsam ab): Antworten kommen nach etwa 0,2 Sek. (Radar,
-- R.WAIT), bis 0.189 wartete Broker 4 Sek. und pruefte die Bremse des Spiels nur alle 0,5 Sek.
B.LIVE_WAIT = 2     -- Sekunden ohne Antwort, dann vorhandene Ergebnisse des Spiels lesen und weiter
B.RETRY = 0.1       -- Sekunden: so oft nachsehen, ob die Bremse des Spiels wieder frei ist
B.FRESH = 10        -- Sekunden: so frisch abgefragt (auch vom Radar) zaehlt eine Zutat in der Runde als erledigt
local GREY, ORANGE, GREEN, RED = "|cff999999", "|cffff9933", "|cff60e060", "|cffff4040"
B.ADVICE_COLOR = { buy = "|cff60e060", part = "|cffffd100", expensive = "|cffff4040", check = "|cff999999", done = "|cff999999",
                   vendor = "|cff66bbff", sell = "|cff60e0e0" }   -- ab 0.68: HAENDLER, VERKAUFEN
B.ADVICE_ORDER = { sell = 0, buy = 1, part = 2, vendor = 2.5, check = 3, expensive = 4, done = 5 }
local function Money(v) return ns.Tooltip.Money(v) end
local function AHApi() return rawget(_G, "C_AuctionHouse") end
local function AHOpen() return ns.Scan.ahOpen and AHApi() ~= nil end
local function Num(v) return type(v) == "number" and not Peon.IsSecret(v) end
local function Call(obj, name, ...)
    if type(obj) ~= "table" or type(obj[name]) ~= "function" then return false end
    return pcall(obj[name], obj, ...)
end

---------------------------------------------------------------------------
-- Einkaufslisten (accountweit, ab 0.34): acc.lists = { { id, name, pct, u, items = { [Schluessel] = { wish, max, name, q, icon, u } } } },
-- acc.listsGone = Loeschmarken (Shop.lua). Gewaehlte Liste je Charakter (char.listSel).
---------------------------------------------------------------------------
local function Shop() return ns.Shop end

function B.NewId()
    return ("g%.0f_%d"):format(time(), math.random(1, 1000000))
end

function B.Gone()
    local a = mod.acc
    if type(a.listsGone) ~= "table" then a.listsGone = {} end
    local g = a.listsGone
    if type(g.lists) ~= "table" then g.lists = {} end
    if type(g.items) ~= "table" then g.items = {} end
    return g
end

-- Listen dieses Charakters (bis 0.33) einmalig uebernehmen. Gleicher Name: in die vorhandene Liste, nichts geht verloren.
function B.TakeCharLists(lists)
    local c = mod.char
    if type(c) ~= "table" or type(c.lists) ~= "table" then return end
    local now = time()
    for _, old in ipairs(c.lists) do
        if type(old) == "table" then
            local into
            for _, l in ipairs(lists) do if l.name == old.name then into = l end end
            if not into then
                into = { id = B.NewId() .. "_" .. #lists, name = old.name, pct = old.pct or 10, u = now, items = {} }
                lists[#lists + 1] = into
            end
            for key, it in pairs(type(old.items) == "table" and old.items or {}) do
                if not into.items[key] and type(it) == "table" then
                    it.u = now
                    into.items[key] = it
                end
            end
        end
    end
    c.lists = nil
end

function B.Lists()
    local a = mod.acc
    if type(a) ~= "table" then return {} end
    if type(a.lists) ~= "table" then a.lists = {} end
    B.TakeCharLists(a.lists)
    return a.lists
end

function B.CurrentList()
    -- ab 0.49 (U8): Beobachtung als eigene Liste
    -- ab 0.82 hat die Beobachtung einen eigenen Reiter (WatchPage.lua), Einkaufen zeigt nur noch Einkaufslisten
    local lists = B.Lists()
    local i = tonumber(mod.char and mod.char.listSel) or 1
    return lists[i] or lists[1], lists[i] and i or 1
end

function B.NewList(name)
    local lists = B.Lists()
    lists[#lists + 1] = { id = B.NewId(), name = name or L.BUY_LIST_DEFAULT:format(#lists + 1), pct = 10, u = time(), items = {} }
    mod.char.listSel = #lists
    return lists[#lists]
end

function B.DeleteList(i)
    if i == "watch" then return end
    local lists = B.Lists()
    if not lists[i] then return end
    if lists[i].id then B.Gone().lists[lists[i].id] = Shop().NextU(time(), lists[i].u) end
    table.remove(lists, i)
    mod.char.listSel = math.max(1, math.min(i, #lists))
end

function B.AddItem(key, info)
    if key == nil then return false end
    local list = B.CurrentList() or B.NewList()
    if list.watch then return ns.Watch.Add(key, info) end
    local e = list.items[key]
    if not e then
        local gk = tostring(list.id) .. "|" .. tostring(key)
        e = { u = Shop().NextU(time(), B.Gone().items[gk]) }
        B.Gone().items[gk] = nil
    end
    if type(info) == "table" then
        e.name = info.name or e.name
        e.q = info.quality or info.q or e.q
        e.icon = info.icon or e.icon
    end
    list.items[key] = e
    ns.Say("lists", L.BUY_ADDED:format(e.name or tostring(key), list.name))
    if B.view then B.Refresh() end
    return true
end

function B.RemoveItem(list, key)
    if not (list and list.items[key]) then return end
    if list.watch then ns.Watch.Remove(key); return end
    if list.id then B.Gone().items[tostring(list.id) .. "|" .. tostring(key)] = Shop().NextU(time(), list.items[key].u) end
    list.items[key] = nil
end

-- Material aus dem Berufsfenster (ab 0.68, H4, Konzept 6.5): fehlendes Material fuer n Herstellungen auf die Liste
-- "Material" (wird bei Bedarf angelegt). mats = { { id, q (je Herstellung), have (Vorrat), vendor, ah } }.
-- Ziel = q x n, "Fehlt" rechnet die Liste selbst gegen den Vorrat. Was der Haendler guenstiger hat, wird als
-- Haendlerware markiert (v = true, Rat HAENDLER). Rueckgabe: Zahl der Eintraege, Liste
function B.AddMaterials(mats, n)
    n = math.max(1, math.floor(tonumber(n) or 1))
    local lists = B.Lists()
    local list
    for _, l in ipairs(lists) do if l.name == L.CRAFT_LIST_NAME then list = l end end
    if not list then
        list = { id = B.NewId(), name = L.CRAFT_LIST_NAME, pct = 10, u = time(), items = {} }
        lists[#lists + 1] = list
    end
    local added = 0
    for _, m in ipairs(mats or {}) do
        local need = (tonumber(m.q) or 0) * n
        if m.id and need - (tonumber(m.have) or 0) > 0 then
            local e = list.items[m.id]
            if not e then
                local gk = tostring(list.id) .. "|" .. tostring(m.id)
                e = { u = Shop().NextU(time(), B.Gone().items[gk]) }
                B.Gone().items[gk] = nil
            end
            e.name = e.name or ns.GetItemInfo(m.id)
            e.icon = e.icon or B.Icon(m.id)
            e.wish = math.max(tonumber(e.wish) or 0, need)
            e.v = (m.vendor and (not m.ah or m.vendor <= m.ah)) and true or nil
            B.Touch(e, "wish")
            list.items[m.id] = e
            added = added + 1
        end
    end
    if added > 0 then ns.Say("lists", L.CRAFT_LIST_ADDED:format(added, list.name, n)) else mod:Print(L.CRAFT_LIST_NOTHING) end
    if B.view then B.Refresh() end
    return added, list
end

-- Ab 0.94 (fuer Peon_Profession, mod:AddToList): Material auf eine Liste mit festem Namen. mats = { { id, n } }.
-- Die Wunschmenge wird auf n gesetzt (nicht addiert), damit ein erneutes Uebernehmen den Stand ersetzt.
-- Ab 0.95 keepMax (Material aus dem Berufsfenster): Wunschmenge wird nicht kleiner, v markiert Haendlerware.
function B.AddToNamed(name, mats, keepMax)
    local lists = B.Lists()
    local list
    for _, l in ipairs(lists) do if l.name == name then list = l end end
    if not list then
        list = { id = B.NewId(), name = name, pct = 10, u = time(), items = {} }
        lists[#lists + 1] = list
    end
    local added = 0
    for _, m in ipairs(mats) do
        local id, n = tonumber(m.id), math.floor(tonumber(m.n) or 0)
        if id and n > 0 then
            local e = list.items[id]
            if not e then
                local gk = tostring(list.id) .. "|" .. tostring(id)
                e = { u = Shop().NextU(time(), B.Gone().items[gk]) }
                B.Gone().items[gk] = nil
            end
            e.name = e.name or ns.GetItemInfo(id)
            e.icon = e.icon or B.Icon(id)
            if keepMax then
                n = math.max(tonumber(e.wish) or 0, n)
                e.v = m.v and true or nil
            end
            if e.wish ~= n then e.wish = n; B.Touch(e, "wish") end
            list.items[id] = e
            added = added + 1
        end
    end
    if B.view then B.Refresh() end
    return added, list
end

-- Aenderung an einer Liste oder einem Eintrag vermerken (Abgleich mit dem Manager).
-- Ab 0.89 je Wert: f = "name" oder "pct" (Liste), "wish" oder "max" (Eintrag)
function B.Touch(obj, f)
    if not obj then return end
    if f == nil then obj.u = Shop().NextU(time(), obj.u); return end   -- ganzer Eintrag wie bis 0.88
    local spec = (f == "name" or f == "pct") and Shop().LIST_SPEC or Shop().ITEM_SPEC
    Shop().Stamp(obj, spec, f, time())
end

-- Listen aus dem Manager einmischen, die Bridge ruft das beim Laden auf (Data.lua). Rueckgabe: true bei Aenderung
function mod:MergeShop(data)
    local lists = B.Lists()
    local gone = B.Gone()
    Shop().Purge(gone, time())
    local changed = Shop().Merge(lists, gone, data)
    for _, l in ipairs(lists) do
        for key, it in pairs(l.items) do
            if not it.icon then it.icon = B.Icon(ns.Data.ItemID(key)) end
        end
    end
    if changed and B.view then mod:Call("Einkaufsliste", B.Refresh) end
    return changed
end

function B.AddFromLink(link)
    local key = ns.Data.KeyFromLink(link)
    if key == nil then return false end
    local e = ns.Data.Lookup(key)
    return B.AddItem(key, { name = type(link) == "string" and link:match("%[(.-)%]") or ns.Data.ItemName(key, e),
        quality = type(e) == "table" and e.ql or nil, icon = B.Icon(ns.Data.ItemID(key)) })
end

-- Suche nach Namen in den Scan-Daten: exakter Treffer oder erster (alphabetisch), der den Text enthaelt
function B.AddByName(text)
    text = ns.Window.Lower(strtrim and strtrim(text or "") or (text or ""))
    if text == "" then return false end
    local market = ns.Data.Market()
    if not market then mod:Print(L.BUY_NOT_FOUND:format(text)); return false end
    local exact, first
    for key, e in pairs(market.items) do
        local name = type(e) == "table" and e.nm
        if name then
            local ln = ns.Window.Lower(name)
            if ln == text then exact = { key, e } end
            if ln:find(text, 1, true) and (not first or ln < ns.Window.Lower(first[2].nm)) then first = { key, e } end
        end
    end
    local hit = exact or first
    if not hit then mod:Print(L.BUY_NOT_FOUND:format(text)); return false end
    return B.AddItem(hit[1], { name = hit[2].nm, quality = hit[2].ql, icon = B.Icon(ns.Data.ItemID(hit[1])) })
end

function B.Icon(id)
    if id and C_Item and C_Item.GetItemIconByID then
        local ok, i = pcall(C_Item.GetItemIconByID, id)
        if ok and i then return i end
    end
    return nil
end

---------------------------------------------------------------------------
-- ab 0.136 (U4): Gekauftes zaehlt sofort ("unterwegs" bis Taschen oder Bank)
---------------------------------------------------------------------------
-- ab 0.197: 3 statt 30 Tage. Im Spiel kommt Gekauftes sofort in die Taschen (Ledger: Kauf ohne Post), die Frist ist nur
-- ein Rueckfall, falls der Vorrat die Ankunft nie zeigt.
B.WAY_DAYS = 3
B.WAY_MAIL_SEC = 60   -- so lange nach dem Kauf zaehlt ein Briefkasten ohne die Ware noch nicht

-- Vorrat eines Gegenstands (Taschen, Bank, mit Haken auch die anderen Charaktere)
function B.Stock(key)
    local _, _, total = ns.Stock.Counts(ns.Data.ItemID(key), nil)
    return total or 0
end

-- Gekauft, aber noch nicht im Vorrat. it.way = { q = Menge, base = Vorrat zuletzt gesehen, t = Zeit }.
-- ab 0.197 (Fehler 18.12.2026): Was der Vorrat zulegt, ist angekommen und wird sofort von q abgezogen, base wandert mit.
-- Sinkt der Vorrat (verbraucht, etwa beim Herstellen), sinkt nur base. Bis 0.195 rechnete Broker immer gegen den Vorrat
-- beim Kauf: kam die Ware an und wurde gleich verbraucht, bevor Broker neu rechnete, blieb sie 30 Tage "unterwegs".
function B.Way(it, key, stock)
    local w = type(it) == "table" and it.way or nil
    if w == nil then return 0 end
    if type(w) ~= "table" or not Num(w.q) then it.way = nil; return 0 end
    stock = stock or B.Stock(key)
    local base = tonumber(w.base) or 0
    if Num(stock) then
        if stock > base then w.q = w.q - (stock - base) end
        w.base = stock
    end
    if w.q <= 0 or time() - (tonumber(w.t) or 0) > B.WAY_DAYS * 86400 then it.way = nil; return 0 end
    return w.q
end

-- ab 0.197: Briefkasten offen. Was laut Kauf unterwegs ist, aber nicht in der Post liegt (und nicht neu im Vorrat),
-- ist nicht mehr unterwegs. mail[id] = Stueck im Briefkasten.
function B.MailCap(it, id, mail, now)
    local w = type(it) == "table" and it.way
    if type(w) ~= "table" or not Num(w.q) then return false end
    if (now or time()) - (tonumber(w.t) or 0) < B.WAY_MAIL_SEC then return false end
    local inMail = tonumber(mail and mail[id]) or 0
    if w.q <= inMail then return false end
    w.q = inMail
    return true
end

-- Inhalt des Briefkastens je Gegenstand (nur wenn er offen ist), nil ohne Zugriff
function B.MailCounts()
    local num = rawget(_G, "GetInboxNumItems")
    local get = rawget(_G, "GetInboxItem")
    if not (num and get) then return nil end
    local ok, n = pcall(num)
    if not ok or not Num(n) then return nil end
    local out = {}
    local maxA = tonumber(rawget(_G, "ATTACHMENTS_MAX_RECEIVE")) or 16
    for i = 1, n do
        for a = 1, maxA do
            local ok2, _, id, _, count = pcall(get, i, a)
            if ok2 and Num(id) then out[id] = (out[id] or 0) + (Num(count) and count or 1) end
        end
    end
    return out
end

-- ab 0.197: alle "unterwegs" gegen den Vorrat abgleichen (nach jeder Aenderung der Taschen, auch bei geschlossenem
-- Fenster), mit mail zusaetzlich gegen den offenen Briefkasten. Rueckgabe: etwas hat sich geaendert.
function B.SettleWays(mail)
    local changed, now = false, time()
    local D = ns.Data
    for _, l in ipairs(B.Lists()) do
        for key, it in pairs(type(l) == "table" and type(l.items) == "table" and l.items or {}) do
            if type(it) == "table" and it.way ~= nil then
                local before = type(it.way) == "table" and it.way.q
                local stock = B.Stock(key)
                B.Way(it, key, stock)
                if mail and B.MailCap(it, D.ItemID(key), mail, now) then B.Way(it, key, stock) end
                if (type(it.way) == "table" and it.way.q or nil) ~= before then changed = true end
            end
        end
    end
    local O = ns.Orders
    if O then
        local ways = O.Ways()
        for id, w in pairs(ways) do
            local before = type(w) == "table" and type(w.way) == "table" and w.way.q
            local stock = O.Stock(id)
            O.Way(id, stock)
            if mail and ways[id] and B.MailCap(ways[id], id, mail, now) then O.Way(id, stock) end
            local after = ways[id] and type(ways[id].way) == "table" and ways[id].way.q or nil
            if after ~= before then changed = true end
        end
    end
    return changed
end

function B.OnStockChanged(mail)
    if not B.SettleWays(mail) then return end
    if B.view and B.Shown and B.Shown() then B.Refresh() else B.UpdateBadge() end
end

-- Was noch fehlt: Brauche minus Vorrat minus unterwegs (nil ohne Brauche)
function B.Need(it, key, stock)
    if type(it) ~= "table" or not Num(it.wish) then return nil end
    stock = stock or B.Stock(key)
    return math.max(0, it.wish - stock - B.Way(it, key, stock))
end

-- Fehlt fuer einen Gegenstand einer Liste (id der Liste), nil wenn er dort nicht steht
function B.NeedFor(key, listId)
    if listId == "orders" and ns.Orders then return ns.Orders.Missing(key) end   -- ab 0.183: Auftraege (Orders.lua)
    for _, l in ipairs(B.Lists()) do
        if l.id == listId and l.items[key] then return B.Need(l.items[key], key) end
    end
    return nil
end

-- Kauf von id (Gegenstandsnummer) in Menge qty auf die Listen verteilen, die ihn noch brauchen. Die gewaehlte Liste
-- zuerst, jede bekommt hoechstens, was ihr fehlt. Rueckgabe: verbuchte Menge
-- ab 0.197: Vorrat vor dem Kauf (eigener und mit Twinks). Kommt die Ware an, bevor der Kauf verbucht ist, zaehlt sie so
-- trotzdem als angekommen.
function B.StockBefore(id)
    if not Num(id) then return nil end
    local ok1, total = pcall(B.Stock, id)
    local ok2, own = pcall(function() return ns.Orders and ns.Orders.Stock(id) end)
    return { total = ok1 and total or nil, own = ok2 and own or nil }
end

function B.OnPurchase(id, qty, pre)
    if not (Num(id) and Num(qty) and qty > 0) then return 0 end
    local D = ns.Data
    local cur = B.CurrentList()
    local order = { cur }
    for _, l in ipairs(B.Lists()) do if l ~= cur then order[#order + 1] = l end end
    local left, booked = qty, 0
    -- ab 0.183: Auftraege zuerst, wenn die Ansicht Nach Rezept offen ist, sonst nach den Listen
    local O = ns.Orders
    if O and B.OrdersOn() then
        local n = O.OnPurchase(id, left, pre and pre.own)
        left, booked = left - n, booked + n
    end
    for _, l in ipairs(order) do
        for key, it in pairs(type(l) == "table" and l.items or {}) do
            if left > 0 and D.ItemID(key) == id then
                local stock = B.Stock(key)
                local need = B.Need(it, key, stock)
                if need and need > 0 then
                    local n = math.min(need, left)
                    -- ab 0.197: schon angekommen (Vorrat seit dem Kauf gestiegen) zaehlt nicht als unterwegs
                    local w = math.max(0, n - ((pre and Num(pre.total) and pre.total < stock) and (stock - pre.total) or 0))
                    if w > 0 and type(it.way) == "table" then it.way.q, it.way.t = it.way.q + w, time()
                    elseif w > 0 then it.way = { q = w, base = stock, t = time() } end
                    left, booked = left - n, booked + n
                end
            end
        end
    end
    if O and left > 0 and not B.OrdersOn() then
        local n = O.OnPurchase(id, left, pre and pre.own)
        left, booked = left - n, booked + n
    end
    if booked > 0 then
        if B.view then B.Refresh() else B.UpdateBadge() end
    end
    return booked
end

-- Gegenstand einer Auktion, auf die geboten wird (wie Peon_Ledger M.BidItem)
function B.BidItem(auctionID)
    local ah = AHApi()
    if ah and type(ah.GetAuctionInfoByID) == "function" and Num(auctionID) then
        local ok, info = pcall(ah.GetAuctionInfoByID, auctionID)
        if ok and type(info) == "table" and type(info.itemKey) == "table" and Num(info.itemKey.itemID) then return info.itemKey.itemID end
    end
    local f = rawget(_G, "AuctionHouseFrame")
    local buy = type(f) == "table" and rawget(f, "ItemBuyFrame") or nil
    if type(buy) == "table" then
        local k = rawget(buy, "itemKey")
        if type(k) ~= "table" and type(buy.GetItemKey) == "function" then
            local ok, x = pcall(buy.GetItemKey, buy)
            if ok then k = x end
        end
        if type(k) == "table" and Num(k.itemID) then return k.itemID end
    end
    return nil
end

-- Bestaetigen und Bieten mitlesen (Brokers eigene Kaeufe und Blizzards Kaufen gehen beide hier durch)
B.PEND_SEC = 60
function B.HookPurchases()
    local ah = AHApi()
    if B.hooked or not (hooksecurefunc and type(ah) == "table") then return false end
    if type(ah.ConfirmCommoditiesPurchase) ~= "function" or type(ah.PlaceBid) ~= "function" then return false end
    local ok = pcall(function()
        hooksecurefunc(ah, "ConfirmCommoditiesPurchase", function(id, qty)
            B.pendBuy = { id = id, qty = qty, t = time(), pre = B.StockBefore(id) }   -- ab 0.197 mit Vorrat davor
        end)
        hooksecurefunc(ah, "PlaceBid", function(auctionID)
            local bid = B.BidItem(auctionID)
            B.pendBid = { auctionID = auctionID, id = bid, t = time(), pre = B.StockBefore(bid) }
        end)
    end)
    B.hooked = ok
    return ok
end

-- kind "commodity" (Kauf von Massenware gelungen), "failed" (fehlgeschlagen), "item" (Auktion gekauft, arg = Nummer)
function B.OnPurchaseEvent(kind, arg)
    local now = time()
    if kind == "commodity" then
        local p = B.pendBuy
        B.pendBuy = nil
        if p and now - p.t <= B.PEND_SEC then B.OnPurchase(p.id, p.qty, p.pre) end
    elseif kind == "failed" then
        B.pendBuy = nil
    elseif kind == "item" then
        local p = B.pendBid
        if p and now - p.t <= B.PEND_SEC and (arg == nil or p.auctionID == nil or p.auctionID == arg) then
            B.pendBid = nil
            B.OnPurchase(p.id, 1, p.pre)
        end
    end
end

-- Zeilen der aktuellen Liste (F28-F30 mit Scan-Daten bzw. letzter Live-Abfrage)
-- Rat je Zeile (ab 0.49, U8): "buy" genug unter dem Hoechstpreis, "part" nur ein Teil, "expensive" nichts
-- darunter, "check" ohne Stand, "done" Ziel erreicht
function B.Advice(r)
    -- ab 0.68 (H4, Konzept 6.6): Beobachtung mit Grenze nach oben, guenstigstes Angebot darueber
    local now = r.cheapest or r.marketMin
    if r.up and now and now >= r.up then return "sell" end
    if r.need == 0 then return "done" end
    -- ab 0.68 (H4, Konzept 6.4): Haendler hat es guenstiger als das Auktionshaus (oder nur er)
    if r.vendorP and (not r.cheapest or r.vendorP < r.cheapest) then return "vendor" end
    if not r.cheapest and not r.hits then return "check" end
    if (r.hits or 0) <= 0 then return r.cheapest and "expensive" or "check" end
    if r.need and r.hits < r.need then return "part" end
    return "buy"
end

-- ab 0.140: Hoechstpreis eines Eintrags: der Wert in der Liste (aus dem Einkaufen uebernommen), sonst Kaufen bis
-- des Einkaufens aus Beobachten. Der Rabatt der Liste (pct) zaehlt nicht mehr, er bleibt gespeichert.
function B.LimitOf(key, it)
    local v = it and tonumber(it.max)
    if Num(v) and v > 0 then return v end
    local Wt = ns.Watch
    local w = Wt and Wt.Is(key) and Wt.Store()[key]
    if w and Num(w.qlim) and w.qlim > 0 then return w.qlim end
    return nil
end

-- ab 0.140: Listen, in denen key steht (fuer das Einkaufen)
function B.ListsWith(key)
    local out = {}
    if key == nil then return out end
    for _, l in ipairs(B.Lists()) do if type(l.items) == "table" and l.items[key] then out[#out + 1] = l end end
    return out
end

-- ab 0.140: Kaufen bis aus dem Einkaufen in alle Listen mit diesem Gegenstand (nil = leeren)
function B.SetMaxFromShop(key, price)
    local n = 0
    price = (Num(price) and price > 0) and math.floor(price) or nil
    for _, l in ipairs(B.ListsWith(key)) do
        local it = l.items[key]
        if it.max ~= price then it.max = price; B.Touch(it, "max"); n = n + 1 end
    end
    if n > 0 and B.view then B.Refresh() end
    return n
end

-- ab 0.140: Hoechstpreis fuer das Einkaufen: aus der Liste listId (sonst der ersten mit dem Gegenstand)
function B.MaxForShop(key, listId)
    local best
    for _, l in ipairs(B.ListsWith(key)) do
        local v = tonumber(l.items[key].max)
        if Num(v) and v > 0 then
            if l.id == listId then return v end
            best = best or v
        end
    end
    return best
end

-- ab 0.183: Ansicht Nach Rezept offen? (char.listOrders, Orders.lua)
function B.OrdersOn()
    return ns.Orders ~= nil and type(mod.char) == "table" and mod.char.listOrders == true
end

-- ab 0.192 (Nach Rezept 3): das gewaehlte Rezept (char.orderSel), sonst das erste der Liste. nil ohne Rezepte.
function B.OrderSel()
    if not ns.Orders then return nil end
    local list = ns.Orders.List()
    local sel = type(mod.char) == "table" and mod.char.orderSel
    if sel ~= nil and ns.Orders.Find(sel) then return sel end
    local first
    for _, e in ipairs(list) do
        if not first or (tonumber(e.t) or 0) < (tonumber(first.t) or 0) then first = e end
    end
    return first and first.id or nil
end

-- Rezept waehlen (Klick links in der Liste der Rezepte)
function B.SelectOrder(id)
    if type(mod.char) ~= "table" then return end
    mod.char.listOrders = true
    mod.char.orderSel = id
    B.selected = nil
    B.RescanSoon()
    B.Refresh()
end

-- Rezeptzeile (aus Orders.Plan, mit Knopf) eines Rezepts
function B.OrderHead(rows, id)
    for _, r in ipairs(rows) do if r.kind == "order" and r.order == id then return r end end
    return nil
end

-- Zeilen der linken Liste Rezepte: Name mit Symbol, Farbe nach Zustand
function B.RecipeRows(rows)
    local out = {}
    for _, r in ipairs(rows) do
        if r.kind == "order" then
            local e = ns.Orders.Find(r.order)
            out[#out + 1] = { order = r.order, key = r.key, icon = r.icon, name = (e and e.name) or r.name, pos = r.pos,
                              fin = r.fin, zero = r.zero, done = r.done, wish = r.wish, open = r.open, cost = r.cost }
        end
    end
    return out
end

-- Zutaten da von Zutaten gesamt (nur Zeilen zum Kaufen, ohne Rest wegen Abklingzeit doppelt zu zaehlen)
function B.OrderProgress(rows, id)
    local have, all = 0, 0
    for _, r in ipairs(rows) do
        if r.order == id and r.kind == "mat" and r.how ~= "craft" then
            all = all + 1
            if (r.need or 0) <= 0 then have = have + 1 end
        end
    end
    return have, all
end

-- ab 0.183: Zeilen der Ansicht Nach Rezept mit Name, Symbol und Preis wie in den Listen.
-- ab 0.184: Zutaten zum Herstellen gruen markiert, ihre Zutaten eine Stufe tiefer eingerueckt, Preis = Kosten der Zutaten.
-- ab 0.189 (Konzept Abschnitt 7): ohne Preisgrenze. Spalte Status (Guenstig, Normal, Teuer gegen den ueblichen Bereich),
-- Spalte Kaufen mit Knopf je Zutat (act "buy", "ask", "rest") und je Rezept ("all"). Alle Zeilen, auch zugeklappte,
-- die Ansicht filtert mit B.OrderViewRows.
B.ORD_INDENT = "   "
B.FOLD_OPEN = "|TInterface\\Buttons\\UI-MinusButton-Up:14:14|t "
B.FOLD_CLOSED = "|TInterface\\Buttons\\UI-PlusButton-Up:14:14|t "
local GOLD = "|cffffd100"
function B.OrderRows()
    local O = ns.Orders
    local plan = O.Plan()
    local heads = {}
    local group = 0
    for _, r in ipairs(plan.rows) do
        local e = r.key and ns.Data.Lookup(r.key)
        r.icon = B.Icon(r.key)
        -- ab 0.194: Gruppe je Zutat, die direkt zum Rezept gehoert (Trennstrich und Hintergrund im Wechsel)
        if r.kind == "order" then group = 0
        elseif (r.depth or 1) <= 1 then group = group + 1; r.groupTop = group > 1 end
        r.group = group
        if r.kind == "order" then
            heads[r.order] = r
            r.name = (r.fold and B.FOLD_CLOSED or B.FOLD_OPEN) .. r.name
            r.best = r.cost
            r.live = true
        elseif r.kind == "note" then
            -- ab 0.195: Zeile "Kauf guenstiger als Herstellung" unter einer Zutat, klappt deren Zutaten auf und zu
            local save = (Num(r.save) and Num(r.qty)) and (" " .. GREY .. L.ORD_NOTE_SAVE:format(Money(r.save * r.qty)) .. "|r") or ""
            r.name = B.Indent(r.depth) .. (r.fold and B.FOLD_CLOSED or B.FOLD_OPEN) .. GOLD .. L.ORD_NOTE_CHEAPER .. "|r" .. save
        else
            local nm = ns.Data.ItemName(r.key, e) or ns.GetItemInfo(r.key) or ("#" .. tostring(r.key))
            r.lname = W.Lower(nm)
            r.plain = nm
            r.stock = O.Stock(r.key)
            local w = O.Ways()[r.key]
            r.way = w and B.Way(w, r.key, r.stock) or 0
            if r.how == "craft" then
                -- ab 0.191: Plus oder Minus zum Zuklappen, Zahl zum Herstellen, Uhr bei Abklingzeit, Muenze wenn Kaufen
                -- guenstiger ist. Ein Knopf kauft trotzdem (Kauffehler bis 0.189).
                -- ab 0.192 (Nach Rezept 3): ohne Rezeptzeile, die Zutaten beginnen ganz links. Ab 0.194 ohne
                -- "(herstellen)", das zeigt der Haken in der Spalte Selbst
                r.name = B.Indent(r.depth) .. ((not r.cheaper) and (r.fold and B.FOLD_CLOSED or B.FOLD_OPEN) or "") .. nm
                    .. (r.cd and (" " .. B.CD_ICON) or "") .. (r.cheaper and (" " .. B.CHEAP_ICON) or "")
                r.best, r.bestVendor, r.live = r.cost, false, true
                r.cdText = B.CraftCdText(r)
                r.cell, r.act, r.btn = B.CraftCell(r)
            else
                r.name = B.Indent(r.depth) .. ((r.depth or 1) > 1 and (GREY .. B.LEAF .. "|r ") or "") .. nm
                if r.part then r.name = r.name .. " " .. GREY .. L.ORD_PART_MARK .. "|r" end   -- ab 0.191: Rest wegen Abklingzeit
                r.best, r.bestVendor, r.live = O.Price(r.key)
                r.total = plan.total[r.key]
                if r.bestVendor then r.vendorP = r.best end
                r.missing = plan.buy[r.key] or 0
                r.plan = B.OrderPlan(r, r.need)
                r.cell, r.act, r.btn = B.BuyCell(r)
                r.status, r.band = B.StatusOf(r)
            end
        end
    end
    -- Knopf je Rezept: Gesamtpreis der noch fehlenden Zutaten
    for _, h in pairs(heads) do h.cell, h.act, h.btn, h.sum = B.OrderCell(h, plan.rows) end
    for _, r in ipairs(plan.rows) do if r.kind == "mat" then r.priceText = B.PriceText(r) end end   -- ab 0.192
    return plan.rows
end

-- ab 0.194: Spalte Fehlt als "fehlt von gebraucht", blaues + wenn etwas unterwegs ist oder bei Twinks liegt
function B.NeedText(r)
    if not (r and r.kind == "mat") then return "" end
    local need, wish = tonumber(r.need) or 0, tonumber(r.wish) or 0
    local t = L.ORD_NEED_OF:format(need, wish)
    local more = (Num(r.way) and r.way > 0) or (Num(r.alt) and r.alt > 0)
    if more then t = t .. "|cff66bbff+|r" end
    if need <= 0 then return GREY .. t .. "|r" end
    return t
end

-- ab 0.194: Haken Selbst in der Zeile. nil = kein Haken (nicht herstellbar oder Rest wegen Abklingzeit)
function B.SelfCheck(r)
    if not (r and r.kind == "mat" and r.canCraft and not r.part) then return nil end
    return r.how == "craft" or r.cheapBuy == true   -- ab 0.195: Kauf statt Herstellen laesst den Haken an
end

function B.SetSelf(r, on)
    if not (B.OrdersOn() and r and r.kind == "mat" and r.canCraft) then return false end
    return ns.Orders.SetHow(r.order, r.key, (not on) and "buy" or nil)   -- an: zurueck zur Vorgabe Herstellen
end

-- ab 0.192 (Nach Rezept 3): Einrueckung je Ebene, die erste Ebene ohne
function B.Indent(depth) return string.rep(B.ORD_INDENT, math.max(0, (tonumber(depth) or 1) - 1)) end

-- ab 0.192 (Nach Rezept 3, Abschnitt 2): Spalte Preis. Was ein Klick kostet, in der Farbe des Status (gruen guenstig,
-- weiss normal, rot teuer). Herstellen-Zeilen zeigen die Abklingzeit, erledigte grau "erledigt".
B.PRICE_COLOR = { cheap = "|cff60e060", normal = "|cffffffff", expensive = "|cffff4040" }
function B.PriceText(r)
    if not r or r.kind ~= "mat" then return "" end
    if r.how == "craft" then
        if r.cheaper and Num(r.buyUnit) and Num(r.craftQty) and r.craftQty > 0 then   -- ab 0.195: Kauf statt Herstellen
            return GREY .. Money(r.buyUnit * r.craftQty) .. "|r"
        end
        return r.cdText or ""
    end
    if (r.need or 0) <= 0 then
        if (r.alt or 0) > 0 then return "|cff66bbff" .. L.ORD_PRICE_ALTS .. "|r" end
        return GREY .. L.ORD_CELL_DONE .. "|r"
    end
    if r.bestVendor then return "|cff66bbff" .. L.BUY_VENDOR_HINT .. "|r " .. Money(r.best) end
    local p = r.plan
    if p and p.qty > 0 then return (B.PRICE_COLOR[r.status] or "|cffffffff") .. Money(p.cost) .. "|r" end
    if B.live[r.key] then return GREY .. L.ORD_CELL_NONE .. "|r" end
    if Num(r.best) and Num(r.need) then return GREY .. Money(r.best * r.need) .. "|r" end
    return GREY .. "?|r"
end

-- ab 0.191: Zeichen vor einer Zutat, Uhr bei Abklingzeit, Muenze wenn Kaufen guenstiger ist
B.LEAF = "\194\183"   -- Mittelpunkt (in Blizzards Schrift)
B.CD_ICON = "|TInterface\\Icons\\INV_Misc_PocketWatch_01:12:12|t"
B.CHEAP_ICON = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12|t"

-- ohne die Zutaten zugeklappter Rezepte, ab 0.191 auch zugeklappter Zwischenprodukte
-- ab 0.192 (Nach Rezept 3): mit orderId nur die Zutaten dieses Rezepts, ohne Rezeptzeile (die steht links)
function B.OrderViewRows(rows, orderId)
    local out, fold, closed = {}, {}, {}
    for _, r in ipairs(rows or B.OrderRows()) do
        if orderId ~= nil and r.order ~= orderId then   -- anderes Rezept
        elseif r.kind == "order" then fold[r.order] = orderId == nil and r.fold; if orderId == nil then out[#out + 1] = r end
        elseif not fold[r.order] then
            local hidden = false
            local p = r.parent
            while p and not hidden do
                if closed[r.order .. ":" .. p] then hidden = true end
                p = p:match("^(.*)/[^/]+$")
            end
            if r.fold and r.path then closed[r.order .. ":" .. r.path] = true end
            if not hidden then out[#out + 1] = r end
        end
    end
    return out
end

-- ab 0.191: Abklingzeit einer Herstellen-Zeile als kurzer Text fuer die Spalte Status
function B.CraftCdText(r)
    if not r.cd then return nil end
    if r.need and r.need <= 0 then return nil end
    if Num(r.nextReady) and r.nextReady > time() and (r.crafts or 0) <= 0 then
        return "|cffff9933" .. L.ORD_CD_AT:format(date("%H:%M", r.nextReady)) .. "|r"
    end
    return "|cff8ccf4d" .. L.ORD_CD_READY .. "|r"
end

-- ab 0.191: Knopf einer Herstellen-Zeile: trotzdem kaufen (mit Rueckfrage), was hergestellt werden soll
-- ab 0.195 (KarloDerBaer 17.12.2026): nur wenn Kaufen guenstiger ist, und dann mit "Kaufen". Ist Herstellen
-- guenstiger, kein Knopf (kaufen geht dann ueber den Haken Selbst).
function B.CraftCell(r)
    if (r.need or 0) <= 0 or (r.craftQty or 0) <= 0 or not r.cheaper then return "", nil, nil end
    local col = AHOpen() and GOLD or GREY
    return col .. L.ORD_CELL_CRAFTBUY .. "|r", "craftbuy", L.ORD_BTN_BUY_S   -- mit Rueckfrage, Herstellen ist geplant
end

-- Was ein Klick kaufen wuerde: { qty, cost, commodity, auctionID, price }, nil ohne Abfrage. Ab 0.189 ohne Preisgrenze:
-- die guenstigsten Angebote bis need (Vorgabe: was der Zeile fehlt), Einzelstuecke eine Auktion je Klick.
-- limit (ab 0.199, normale Listen): nur Angebote bis zu diesem Preis
function B.OrderPlan(row, need, limit)
    if not (row and row.key) then return nil end
    local live = B.live[row.key]
    if not live then return nil end
    need = need or row.need or 0
    local plan = { qty = 0, cost = 0, commodity = live.commodity, limit = limit }
    if need <= 0 then return plan end
    if live.commodity then
        local left = need
        for _, r in ipairs(live.rows) do
            local q = math.min(left, r.qty - math.min(r.own or 0, r.qty))
            if q > 0 and (not limit or r.price <= limit) then plan.qty, plan.cost, left = plan.qty + q, plan.cost + q * r.price, left - q end
        end
    else
        for _, r in ipairs(live.rows) do
            if r.ids and r.ids[1] and (r.qty - math.min(r.own or 0, r.qty)) > 0 and (not limit or r.price <= limit) then
                plan.auctionID, plan.price, plan.qty, plan.cost = r.ids[1], r.price, 1, r.price
                break
            end
        end
    end
    return plan
end

-- ab 0.189 (7.1): Bewertung des jetzigen Preises gegen den ueblichen Bereich (Data.Band): "cheap", "normal",
-- "expensive" oder nil ohne Bereich oder Preis. Preis = was ein Klick je Stueck zahlt, sonst das Guenstigste.
function B.StatusOf(r)
    if r.bestVendor then return nil end
    local unit
    if r.plan and r.plan.qty > 0 then unit = r.plan.cost / r.plan.qty else unit = r.best end
    if not Num(unit) then return nil end
    local ok, band = pcall(ns.Data.Band, ns.Data.Lookup(r.key), nil, nil, nil, r.key)
    if not (ok and type(band) == "table" and Num(band.low) and Num(band.high)) then return nil end
    if unit < band.low then return "cheap", band end
    if unit > band.high then return "expensive", band end
    return "normal", band
end

B.STATUS_TEXT = { cheap = "|cff60e060", normal = "|cffffffff", expensive = "|cffff4040" }
function B.StatusText(st)
    if not st then return "" end
    local key = st == "cheap" and "ORD_ST_CHEAP" or st == "expensive" and "ORD_ST_EXPENSIVE" or "ORD_ST_NORMAL"
    return B.STATUS_TEXT[st] .. L[key] .. "|r"
end

-- Text und Handlung der Spalte Kaufen fuer eine Zutat zum Kaufen: act "buy" (kaufen), "ask" (abfragen),
-- "rest" (Rest bei Twinks), nil (nichts)
-- ab 0.191 dazu der Text fuer den Knopf (Kern-API 32), nil = kein Knopf
function B.BuyCell(r)
    if r.need <= 0 then
        if (r.alt or 0) > 0 then return "|cff66bbff" .. L.ORD_CELL_REST .. "|r", "rest", L.ORD_BTN_REST end
        return GREY .. L.ORD_CELL_DONE .. "|r", nil
    end
    if r.bestVendor then return "|cff66bbff" .. L.BUY_VENDOR_HINT .. "|r " .. Money(r.best), nil end
    if not B.live[r.key] then return (AHOpen() and GOLD or GREY) .. L.ORD_CELL_ASK .. "|r", "ask", L.ORD_CELL_ASK end
    local p = r.plan
    if p and p.qty > 0 then return GOLD .. L.ORD_CELL_BUY:format(p.qty, Money(p.cost)) .. "|r", "buy", L.ORD_BTN_BUY_S end   -- ab 0.192 ohne Preis
    return GREY .. L.ORD_CELL_NONE .. "|r", "ask"
end

-- ab 0.199 (KarloDerBaer 23.12.2026): direkt kaufen auch in den normalen Listen, wie in den Rezepten. Ein Klick kauft,
-- was fehlt (ohne Brauche 1 Stueck), aber nie ueber dem Hoechstpreis, wenn es einen gibt.
function B.ListPlan(r) return B.OrderPlan(r, r.need or 1, r.limit) end

-- Text, Handlung und Knopf der Spalte Kaufen in einer normalen Liste
function B.ListCell(r)
    if r.need == 0 then return GREY .. L.ORD_CELL_DONE .. "|r" end
    if r.bestVendor then return "" end   -- der Haendler steht schon bei Guenstigstes
    if not B.live[r.key] then return GREY .. L.ORD_CELL_ASK .. "|r", "ask", L.ORD_CELL_ASK end
    if r.plan and r.plan.qty > 0 then return GREY .. L.ORD_BTN_BUY_S .. "|r", "buy", L.ORD_BTN_BUY_S end
    if r.cheapest then return GREY .. L.BUY_CELL_OVER .. "|r" end
    return GREY .. L.ORD_CELL_NONE .. "|r", "ask"
end

-- Knopf Alle kaufen: jeder Klick kauft den naechsten Gegenstand der offenen Liste, dem noch etwas fehlt (von oben nach
-- unten). Eintraege ohne Brauche bleiben aussen vor.
function B.BuyAll()
    if B.OrdersOn() or not B.listTable then return false end
    if not AHOpen() then mod:Print(L.ORD_NEED_AH); return false end
    for _, r in ipairs(B.listTable:GetItems()) do
        if (r.need or 0) > 0 then
            if r.act == "ask" and not B.live[r.key] then
                B.AskRow(r)
                mod:Print(L.ORD_ASKING)
                return false
            end
            if r.act == "buy" then return B.BuyRow(r) end
        end
    end
    mod:Print(L.BUY_NOTHING)
    return false
end

-- Knopf der Rezeptzeile: Gesamtpreis aller noch fehlenden Zutaten (zum Kaufen, nicht vom Haendler). Fehlt eine
-- Abfrage, steht dort "Abfragen" (am Auktionshaus) oder grau etwa die Kosten.
function B.OrderCell(h, rows)
    if h.fin or h.zero then return "", nil end
    local sum, ask, n = 0, false, 0
    for _, r in ipairs(rows) do
        if r.order == h.order and r.kind == "mat" and r.how ~= "craft" and not r.bestVendor and (r.need or 0) > 0 then
            n = n + 1
            if r.plan and r.plan.qty > 0 then sum = sum + r.plan.cost
            elseif not B.live[r.key] then ask = true end
        end
    end
    if n == 0 then return GREY .. L.ORD_CELL_READY .. "|r", nil end
    if ask then
        if AHOpen() then return GOLD .. L.ORD_CELL_ASK .. "|r", "all", L.ORD_CELL_ASK end
        local about = (Num(h.cost) and h.cost > 0) and L.ORD_CELL_ABOUT:format(Money(h.cost)) or L.ORD_CELL_ASK
        return GREY .. about .. "|r", "all", about
    end
    if sum <= 0 then return GREY .. L.ORD_CELL_NONE .. "|r", nil end
    return GOLD .. L.ORD_CELL_ALL:format(Money(sum)) .. "|r", "all", L.ORD_BTN_ALL_S, sum   -- ab 0.192 ohne Preis
end

-- Zutaten, die Nach Rezept abfragen soll: zum Kaufen, mit Fehlt oder Rest bei Twinks, jede einmal, nicht vom Haendler
function B.OrderSearchRows()
    local out, seen = {}, {}
    for _, r in ipairs(B.OrderRows()) do
        if r.kind == "mat" and r.how ~= "craft" and ((r.need or 0) > 0 or (r.alt or 0) > 0) and not r.bestVendor and not seen[r.key] then
            seen[r.key] = true
            out[#out + 1] = r
        end
    end
    return out
end

-- Klick in die Spalte Kaufen
function B.OrderAct(r)
    if not (r and r.act) then return false end
    if r.act == "buy" then return B.BuyRow(r) end
    if r.act == "ask" then return B.AskRow(r) end
    if r.act == "rest" then return B.AskRest(r) end
    if r.act == "all" then return B.BuyOrder(r) end
    if r.act == "craftbuy" then return B.AskCraftBuy(r) end   -- ab 0.191
    return false
end

-- Zeile live abfragen (Knopf Abfragen)
function B.AskRow(r)
    if not AHOpen() then mod:Print(L.ORD_NEED_AH); return false end
    if B.itemList then B.itemList:Select(r) end
    B.Select(r)
    return true
end

-- Eine Zeile kaufen (Knopf in der Spalte Kaufen). plan = anderer Plan (Rest bei Twinks), pre = schon bestaetigt
-- ab 0.191: eine Herstellen-Zeile nur mit festem Plan aus der Rueckfrage (B.AskCraftBuy)
function B.BuyRow(r, plan, pre)
    if not r or (r.kind ~= nil and r.kind ~= "mat") or (r.how == "craft" and not (plan and pre)) then return false end
    if not AHOpen() then mod:Print(L.ORD_NEED_AH); return false end
    B.selected = r
    if B.itemList then B.itemList:Select(r) end
    if not B.live[r.key] then B.Select(r); mod:Print(L.ORD_ASKING); return false end
    if r.kind == nil then plan = B.ListPlan(r) end   -- ab 0.199: Zeile einer normalen Liste
    B.Buy(plan, pre)
    return B.buying ~= nil
end

-- ab 0.189: Knopf eines Rezepts, jeder Klick kauft die naechste fehlende Zutat (ohne Abfrage: erst abfragen)
function B.BuyOrder(h)
    if not (h and h.kind == "order") then return false end
    if not AHOpen() then mod:Print(L.ORD_NEED_AH); return false end
    for _, r in ipairs(B.OrderRows()) do
        if r.order == h.order and r.kind == "mat" and r.how ~= "craft" and not r.bestVendor and (r.need or 0) > 0 then
            if not B.live[r.key] then
                B.AskRow(r)
                mod:Print(L.ORD_ASKING)
                return false
            end
            if r.plan and r.plan.qty > 0 then return B.BuyRow(r) end
        end
    end
    mod:Print(L.BUY_NOTHING)
    return false
end

-- ab 0.189 (7.3): Rest bei Twinks trotzdem kaufen, mit Rueckfrage (Preis, Kaufen, Abbrechen)
function B.AskRest(r)
    if not (r and r.kind == "mat" and (r.alt or 0) > 0) then return false end
    if not AHOpen() then mod:Print(L.ORD_NEED_AH); return false end
    if not B.live[r.key] then B.AskRow(r); mod:Print(L.ORD_ASKING); return false end
    local plan = B.OrderPlan(r, r.alt)
    if not plan or plan.qty < 1 then mod:Print(L.BUY_NOTHING); return false end
    local text = L.ORD_REST_ASK:format(r.alt, r.plain or "?", plan.qty, Money(plan.cost))
    Peon.UI.Confirm(text, L.ORD_REST_YES, CANCEL or L.ORD_REST_NO, function()
        mod:Call("Einkaufen", B.BuyRow, r, plan, true)
    end)
    return true
end

-- ab 0.191 (Kauffehler bis 0.189): eine Zutat, die hergestellt werden soll, trotzdem kaufen. Rueckfrage mit Preis.
function B.AskCraftBuy(r)
    if not (r and r.kind == "mat" and r.how == "craft" and (r.craftQty or 0) > 0) then return false end
    if not AHOpen() then mod:Print(L.ORD_NEED_AH); return false end
    if not B.live[r.key] then B.AskRow(r); mod:Print(L.ORD_ASKING); return false end
    local plan = B.OrderPlan(r, r.craftQty)
    if not plan or plan.qty < 1 then mod:Print(L.BUY_NOTHING); return false end
    local text = L.ORD_CRAFTBUY_ASK:format(r.craftQty, r.plain or "?", plan.qty, Money(plan.cost))
    Peon.UI.Confirm(text, L.ORD_REST_YES, CANCEL or L.ORD_REST_NO, function()
        mod:Call("Einkaufen", B.BuyRow, r, plan, true)
    end)
    return true
end

function B.ListRows(list)
    list = list or B.CurrentList()
    local rows = {}
    if not list then return rows end
    for key, it in pairs(list.items) do
        local e = ns.Data.Lookup(key)
        -- ab 0.140 (KarloDerBaer 26.11.2026): nur noch der Hoechstpreis aus dem Einkaufen (Kaufen bis), ohne Rabatt
        local limit = B.LimitOf(key, it)
        local live = B.live[key]
        local levels = live and live.rows or ns.Data.ParseLevels(type(e) == "table" and e.lv)
        local cheapest
        for _, r in ipairs(levels) do
            if (r.qty - math.min(r.own or 0, r.qty)) > 0 and (not cheapest or r.price < cheapest) then cheapest = r.price end
        end
        local hitQty = limit and ns.Data.BelowLimit(levels, limit) or 0
        -- Vorrat (ab 0.24): Taschen + Bank, mit Umschalter "Vorrat aller Charaktere" auch die Twinks (Ledger)
        local stock = B.Stock(key)
        local way = B.Way(it, key, stock)   -- ab 0.136: gekauft, noch nicht im Vorrat
        local need = B.Need(it, key, stock)   -- ab 0.49: Ziel minus Vorrat, ab 0.136 auch minus unterwegs
        local r = { key = key, name = it.name or ns.Data.ItemName(key, e) or tostring(key), quality = it.q,
            icon = it.icon, wish = it.wish, limit = limit, cheapest = cheapest, hits = hitQty, stock = stock, need = need,
            live = live ~= nil, lname = W.Lower(it.name or ""), list = list.name, watch = list.watch, way = way }
        if not cheapest and type(e) ~= "table" then r.hits = nil end
        r.up = it.up
        r.marketMin = type(e) == "table" and not e.gone and tonumber(e.m) or nil   -- ohne Preisstufen der Stand aus Scan/Live
        if ns.Merchant and not list.watch then
            local vp, vsrc = ns.Merchant.Price(ns.Data.ItemID(key))
            if vp then r.vendorP, r.vendorSrc = vp, vsrc end
        end
        r.advice = B.Advice(r)
        r.done = r.advice == "done"   -- ab 0.136: erledigt, grau
        -- ab 0.136: Guenstigstes mit Hinweis Haendler, wenn ein Haendler guenstiger ist
        r.best, r.bestVendor = cheapest, false
        if r.vendorP and (not cheapest or r.vendorP < cheapest) then r.best, r.bestVendor = r.vendorP, true end
        r.plan = B.ListPlan(r)   -- ab 0.199
        r.cell, r.act, r.btn = B.ListCell(r)
        rows[#rows + 1] = r
    end
    return rows
end

-- Zahl am Reiter Einkaufen (ab 0.49, U8): alle Zeilen aus Einkaufslisten und Beobachtung mit Rat Kaufen oder
-- Teilweise, ohne Blinken
function B.CountBuyable(onlyBuy)
    local n = 0
    local lists = {}
    for _, l in ipairs(B.Lists()) do lists[#lists + 1] = l end
    for _, l in ipairs(lists) do
        for _, r in ipairs(B.ListRows(l)) do
            if r.advice == "buy" or (r.advice == "part" and not onlyBuy) then n = n + 1 end
        end
    end
    return n
end

function B.UpdateBadge()
    local T = ns.AHTabs
    if not (T and T.SetBadge and T.built) then return end
    local mode = T.BadgeMode and T.BadgeMode("buy") or "buypart"   -- ab 0.97 einstellbar
    T.SetBadge("buy", mode ~= "off" and B.CountBuyable(mode == "buy") or nil, false)
end

-- Reiter gerade zu sehen (Broker-Fenster oder Auktionshaus)
function B.Shown()
    local T = ns.AHTabs
    if T and T.current == "buy" then return true end
    if T and T.host and T.host.buy == "ah" then return false end
    return W.IsOpen() and W.current == "buy"
end

---------------------------------------------------------------------------
-- Schnaeppchen (F31-F34)
---------------------------------------------------------------------------
function B.ScanFresh()
    local market = ns.Data.Market()
    if not market or not market.lastScan then return false, nil end
    local age = time() - market.lastScan
    local m = tonumber(mod.db.radarMaxAge) or 60
    return m <= 0 or age <= m * 60, age
end

function B.Deals()
    local rows = {}
    local market = ns.Data.Market()
    if not market or not B.ScanFresh() then return rows end
    local D, db = ns.Data, mod.db
    local today = D.Day()
    local dg = (tonumber(db.dumpPct) or 30) / 100
    for key, e in pairs(market.items) do
        if type(e) == "table" and e.lv and not e.gone and e.m then
            local hp = ns.VendorPrice(D.ItemID(key))
            -- schneller Vorfilter: nur, wenn das guenstigste Angebot unter Haendler- oder Dump-Grenze liegt
            if (hp and e.m < hp) or (e.md and e.m < e.md * (1 - dg)) then
                local live = B.live[key]
                local levels = live and live.rows or D.ParseLevels(e.lv)
                local deal = D.Deal(e, levels, hp, db, today, key)
                if deal then
                    deal.key, deal.e = key, e
                    deal.name = e.nm or D.ItemName(key, e) or tostring(key)
                    deal.quality = e.ql
                    deal.icon = B.Icon(D.ItemID(key))
                    deal.scans = D.ScanCount(e, tonumber(db.dealDays) or 7, today)
                    deal.live = live ~= nil
                    rows[#rows + 1] = deal
                end
            end
        end
    end
    return rows
end

---------------------------------------------------------------------------
-- Live-Abfrage (eine Abfrage zur Zeit; Ergebnis ohne eigene Angebote)
---------------------------------------------------------------------------
B.live = {}   -- [Schluessel] = { rows, t }

---------------------------------------------------------------------------
-- Ersatz-Schluessel (ab 0.24, Feedback #5): Gegenstaende mit Zusatz ("... des Wolfs") fand die Suche mit dem
-- Schluessel aus MakeItemKey(itemID) nicht (0 Angebote, vollstaendig) - der Radar meldete "weg", obwohl die
-- Auktion im Blizzard-Fenster stand. Dann sucht Broker den Gegenstand ueber die Browse-Suche (wie das
-- Suchfeld des Auktionshauses) und merkt sich den Schluessel des Spiels: PeonBrokerDB.itemKeys[itemID] = "Stufe:Zusatz".
-- Protokoll: PeonBrokerDB.keyLog (letzte 30).
---------------------------------------------------------------------------
B.KEY_WAIT = 3   -- Sekunden auf die Browse-Ergebnisse warten

function B.AltKeys()
    local acc = mod.acc
    if type(acc.itemKeys) ~= "table" then acc.itemKeys = {} end
    return acc.itemKeys
end

function B.ForgetKey(key)
    if type(mod.acc.itemKeys) ~= "table" then return end
    if ns.Data.IsVariantKey(key) then mod.acc.itemKeys[key] = nil; return end   -- ab 0.28: Schluessel je Variante
    local id = ns.Data.ItemID(key)
    if id then mod.acc.itemKeys[id] = nil end
end

---------------------------------------------------------------------------
-- Suchschluessel je Variante (ab 0.28): Ausruestung mit Zusatz hat im Spiel je Variante einen eigenen Schluessel
-- (itemSuffix, z. B. 14309). Broker lernt ihn nebenbei: beim Verkaufen (Gegenstand in den Taschen), aus eigenen
-- Auktionen, aus jedem Suchergebnis (auch beim Stoebern im Blizzard-Fenster) und aus der Browse-Suche.
-- PeonBrokerDB.itemKeys["itemID:voller Name"] = "Stufe:Zusatz"
---------------------------------------------------------------------------
function B.LearnKey(key, itemKey)
    if not ns.Data.IsVariantKey(key) or type(itemKey) ~= "table" then return end
    local lvl, suf = itemKey.itemLevel, itemKey.itemSuffix
    if not Num(lvl) or not Num(suf) then return end
    local text = ("%d:%d"):format(lvl, suf)
    local keys = B.AltKeys()
    if keys[key] ~= text then keys[key] = text; mod:Dbg("Schluessel gelernt: " .. tostring(key) .. " = " .. text) end
end

-- Kann Broker den Gegenstand gezielt abfragen? Varianten nur mit gelerntem Schluessel
function B.KnownKey(key)
    if not ns.Data.IsVariantKey(key) then return true end
    return type(mod.acc.itemKeys) == "table" and type(mod.acc.itemKeys[key]) == "string"
end

-- Suchergebnisse eines Gegenstands mit Varianten lesen und die Schluessel lernen (Ereignis des Spiels)
function B.LearnFromResults(itemKey)
    if type(itemKey) ~= "table" or not ns.Data.HasVariants(itemKey.itemID) then return end
    local ah = AHApi()
    if not (ah and ah.GetNumItemSearchResults and ah.GetItemSearchResultInfo) then return end
    local ok, n = pcall(ah.GetNumItemSearchResults, itemKey)
    for i = 1, math.min(ok and tonumber(n) or 0, 50) do
        local okr, r = pcall(ah.GetItemSearchResultInfo, itemKey, i)
        if okr and type(r) == "table" and r.itemLink then
            B.LearnKey(ns.Data.KeyFromLink(r.itemLink), type(r.itemKey) == "table" and r.itemKey or itemKey)
        end
    end
end

local function KeyLog(text)
    mod:Dbg("Schluessel: " .. text)
    if not mod:IsDebug() then return end   -- ab 0.28 nur mit /broker debug
    local acc = mod.acc
    if type(acc.keyLog) ~= "table" then acc.keyLog = {} end
    acc.keyLog[#acc.keyLog + 1] = (date and date("%d.%m. %H:%M:%S ") or "") .. text
    while #acc.keyLog > 30 do table.remove(acc.keyLog, 1) end
end

-- Browse-Suche nach dem Namen; done(gefunden, Liste { itemKey, min, qty }) kommt immer (spaetestens nach KEY_WAIT)
function B.FindKey(key, done)
    local ah = AHApi()
    local id = ns.Data.ItemID(key)
    -- Grundname ohne Zusatz (findet alle Varianten), sonst der Name aus dem Scan
    local name = id and ns.GetItemInfo(id)
    if type(name) ~= "string" or Peon.IsSecret(name) then name = ns.Data.ItemName(key, (ns.Data.Lookup(key))) end
    if not (AHOpen() and ah.SendBrowseQuery and ah.GetBrowseResults and id) then return false end
    if type(name) ~= "string" or name == "" or name == tostring(key) then return false end
    if ns.SellFrameBlocks and ns.SellFrameBlocks() then return false end   -- ab 0.178.1 (Radar.lua)
    local job = { key = key, itemID = id, name = name, done = done }
    B.keyJob = job
    local order = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0
    local ok = pcall(ah.SendBrowseQuery, { searchString = name, sorts = { { sortOrder = order, reverseSort = false } },
                                           filters = {}, itemClassFilters = {} })
    if not ok then B.keyJob = nil; return false end
    if C_Timer then C_Timer.After(B.KEY_WAIT, function() if B.keyJob == job then B.FinishKey(job) end end) end
    return true
end

function B.OnBrowseResults()
    local job = B.keyJob
    if not job then return end
    local ok, list = pcall(AHApi().GetBrowseResults)
    if not ok or type(list) ~= "table" then return end
    local found = {}
    for _, r in ipairs(list) do
        local k = type(r) == "table" and r.itemKey
        if type(k) == "table" and k.itemID == job.itemID and Num(r.totalQuantity) and r.totalQuantity > 0 then
            found[#found + 1] = { itemKey = k, min = Num(r.minPrice) and r.minPrice or nil, qty = r.totalQuantity }
        end
    end
    if #found > 0 then B.FinishKey(job, found) end   -- sonst auf weitere Ergebnisse warten (bis KEY_WAIT)
end

function B.FinishKey(job, found)
    if B.keyJob == job then B.keyJob = nil end
    local best, parts = nil, {}
    for _, f in ipairs(found or {}) do
        parts[#parts + 1] = ("%s/%s %sx%s"):format(tostring(f.itemKey.itemLevel), tostring(f.itemKey.itemSuffix), tostring(f.min), tostring(f.qty))
        if not best or (f.min or math.huge) < (best.min or math.huge) then best = f end
    end
    local std = ""
    local ah = AHApi()
    if ah and ah.MakeItemKey then
        local ok, k = pcall(ah.MakeItemKey, job.itemID)
        if ok and type(k) == "table" then std = (" (Standard %s/%s)"):format(tostring(k.itemLevel), tostring(k.itemSuffix)) end
    end
    KeyLog(("%s %s%s: %s"):format(tostring(job.itemID), job.name, std, best and table.concat(parts, ", ") or "nichts gefunden"))
    local ok = best ~= nil
    if ns.Data.HasVariants(job.itemID) or ns.Data.IsVariantKey(job.key) then   -- ab 0.102.0 auch fuer Chancen mit Varianten-Schluessel
        -- ab 0.28: Varianten - Name je Schluessel vom Spiel (GetItemKeyInfo), so lernt Broker alle auf einmal
        local ah2 = AHApi()
        for _, f in ipairs(found or {}) do
            local okI, info = pcall(ah2.GetItemKeyInfo, f.itemKey)
            local name = okI and type(info) == "table" and info.itemName
            if type(name) == "string" and name ~= "" and not Peon.IsSecret(name) then
                B.LearnKey(ns.Data.VariantKey(job.itemID, name), f.itemKey)
            end
        end
        ok = not ns.Data.IsVariantKey(job.key) or B.KnownKey(job.key)
    elseif best then
        B.AltKeys()[job.itemID] = ("%d:%d"):format(tonumber(best.itemKey.itemLevel) or 0, tonumber(best.itemKey.itemSuffix) or 0)
    end
    if job.done then job.done(ok, found or {}) end
end

function B.ItemKeyFor(key)
    local ah = AHApi()
    local id = ns.Data.ItemID(key)
    local keys = type(mod.acc.itemKeys) == "table" and mod.acc.itemKeys or {}
    local alt
    if ns.Data.IsVariantKey(key) then alt = keys[key] else alt = id and keys[id] end   -- ab 0.28: Schluessel je Variante
    if type(alt) == "string" then
        local lvl, suf = alt:match("^(%-?%d+):(%-?%d+)$")
        if lvl then return { itemID = id, itemLevel = tonumber(lvl), itemSuffix = tonumber(suf), battlePetSpeciesID = 0 } end
    end
    if ah and ah.MakeItemKey then
        local ok, k = pcall(ah.MakeItemKey, id)
        if ok and type(k) == "table" then return k end
    end
    return { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
end

-- Hat das Spiel fuer den Gegenstand schon Suchergebnisse? (ab 0.190) Dann schickt es eine neue Suche oft gar nicht
-- ab (beobachtet im Radar ab 0.20.2), Broker nimmt wie Blizzards "Neu laden" Refresh...SearchResults.
function B.HasResults(commodity, itemKey)
    local ah = AHApi()
    local fn = ah and (commodity and ah.GetNumCommoditySearchResults or ah.GetNumItemSearchResults)
    if type(fn) ~= "function" then return false end
    local ok, n = pcall(fn, commodity and itemKey.itemID or itemKey)
    return ok and type(n) == "number" and not Peon.IsSecret(n) and n > 0
end

B.way = {}   -- ab 0.190: [Schluessel] = "search" nach einem "Neu laden" ohne Antwort (naechstes Mal andersherum)

-- Ohne Antwort (ab 0.190): Ergebnisse lesen, die das Spiel schon hat. Sie koennen aelter sein, darum nicht in die
-- Datenbank, und die naechste Runde fragt die Zutat wieder ab (cached).
function B.FromCache(p)
    for _, commodity in ipairs({ ns.Data.IsCommodity(p.key) and true or false, not ns.Data.IsCommodity(p.key) }) do
        local ok, rows = pcall(function()
            if commodity then return ns.Live.ReadCommodity(p.itemID) end
            return B.ReadItemRows(p.itemKey, p.key)
        end)
        if ok and type(rows) == "table" and #rows > 0 then
            B.live[p.key] = { rows = rows, t = time(), commodity = commodity, cached = true }
            return true
        end
    end
    return false
end

function B.Query(key, done)
    local ah = AHApi()
    if not AHOpen() or not (ah.SendSearchQuery or ah.SendSellSearchQuery) then return false end
    -- ab 0.190 auch, solange eine eigene Abfrage laeuft: Bis 0.189 ueberschrieb eine zweite (Klick auf eine Zeile)
    -- die laufende, deren Rueckruf kam nie, und die Runde in den Listen stand bis zum Schliessen des Auktionshauses.
    if (ns.Buying and ns.Buying()) or (ah.IsThrottledMessageSystemReady and not ah.IsThrottledMessageSystemReady())
        or (ns.SellFrameBlocks and ns.SellFrameBlocks()) or B.pending then   -- ab 0.74: nicht waehrend eines Kaufs, ab 0.178.1 Verkaufsfenster
        if C_Timer then C_Timer.After(B.RETRY, function() if AHOpen() then B.Query(key, done) end end) end
        return true
    end
    local itemKey = B.ItemKeyFor(key)
    local commodity = ns.Data.IsCommodity(key) and true or false
    local p = { key = key, itemID = itemKey.itemID, itemKey = itemKey, done = done }
    B.pending = p
    local ok
    if B.way[key] ~= "search" and B.HasResults(commodity, itemKey) then
        local fn = commodity and ah.RefreshCommoditySearchResults or ah.RefreshItemSearchResults
        if type(fn) == "function" then ok = pcall(fn, commodity and itemKey.itemID or itemKey); p.refresh = ok end
    end
    B.way[key] = nil
    if not ok then
        local order = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0
        ok = pcall(ah.SendSearchQuery or ah.SendSellSearchQuery, itemKey, { { sortOrder = order, reverseSort = false } }, true)
    end
    mod:Dbg(("Einkaufen: Live %s gesendet %s%s"):format(tostring(key), tostring(ok), p.refresh and " (neu laden)" or ""))
    if C_Timer then
        C_Timer.After(B.LIVE_WAIT, function()
            if B.pending ~= p then return end
            B.pending = nil
            if p.refresh then B.way[key] = "search" end
            local got = B.FromCache(p)
            if p.done then p.done(got) end
            B.UpdateView()
        end)
    end
    B.UpdateView()
    return ok
end

-- Einzelgegenstaende: je Preisstufe die Auktionsnummern merken (zum Kaufen); nur passender Zusatz
function B.ReadItemRows(itemKey, key)
    local ah = AHApi()
    local rows, byPrice = { offers = {}, commodity = false }, {}   -- offers: einzelne Angebote fuer den Absatz (ab 0.23)
    local ok, n = pcall(ah.GetNumItemSearchResults, itemKey)
    local want = type(itemKey) == "table" and itemKey.itemID or nil
    for i = 1, (ok and tonumber(n) or 0) do
        local okr, r = pcall(ah.GetItemSearchResultInfo, itemKey, i)
        if okr and ns.Probe and ns.Probe.Field then ns.Probe.Field("item", r) end
        if okr and type(r) == "table" and ns.Live.Foreign(r, want) then
            rows.foreign = (rows.foreign or 0) + 1   -- Ergebnis eines anderen Gegenstands (ab 0.21.1)
        elseif okr and type(r) == "table" and not r.containsOwnerItem and Num(r.auctionID) and ns.Radar and ns.Radar.IsDead(r.auctionID) then
            rows.dead = (rows.dead or 0) + 1   -- ab 0.179: Auktion gibt es nicht mehr, das Spiel liefert noch die alte Liste
        elseif okr and type(r) == "table" and Num(r.buyoutAmount) then
            local k = r.itemLink and ns.Data.KeyFromLink(r.itemLink)
            if k ~= nil and type(r.itemKey) == "table" then B.LearnKey(k, r.itemKey) end   -- ab 0.28
            if k == key and ns.Data.IsVariantKey(key) then rows.link = rows.link or r.itemLink end
            if k == nil or k == key or type(key) ~= "string" then
                local qty = Num(r.quantity) and r.quantity > 0 and r.quantity or 1
                local row = byPrice[r.buyoutAmount]
                if not row then
                    row = { price = r.buyoutAmount, qty = 0, own = 0, ids = {} }
                    byPrice[r.buyoutAmount] = row
                    rows[#rows + 1] = row
                end
                row.qty = row.qty + qty
                if Num(r.auctionID) then
                    rows.offers[#rows.offers + 1] = { id = r.auctionID, q = qty, p = r.buyoutAmount / qty, secs = r.timeLeftSeconds, band = r.timeLeft }
                end
                if r.containsOwnerItem then row.own = row.own + qty
                elseif r.auctionID then row.ids[#row.ids + 1] = r.auctionID end
            end
        end
    end
    table.sort(rows, function(a, b) return a.price < b.price end)
    if not ns.Live.IsFull(false, itemKey) then rows.partial = true end
    return rows
end

local function OnResults(commodity, arg)
    local p = B.pending
    if not p then return end
    local id = commodity and arg or (type(arg) == "table" and arg.itemID)
    if id ~= p.itemID then return end
    local rows = commodity and ns.Live.ReadCommodity(p.itemID) or B.ReadItemRows(type(arg) == "table" and arg or p.itemKey, p.key)
    if #rows == 0 and (rows.partial or rows.foreign) then return end   -- Spiel laedt noch: weiter warten (ab 0.20.1)
    B.pending = nil
    B.way[p.key] = nil
    B.live[p.key] = { rows = rows, t = time(), commodity = commodity }
    ns.Data.ApplyLive(p.key, rows, time())   -- aktueller Stand in die Datenbank (ab 0.15)
    if p.done then p.done(true) end
    B.UpdateView()
end

-- ab 0.190: Reihenfolge einer Runde. Zuerst, was noch gar nicht abgefragt ist (Zeilen mit "Abfragen"), dann das
-- am laengsten nicht abgefragte. Jede Zutat nur einmal, frisch Abgefragtes (auch vom Radar, B.FRESH) faellt weg.
function B.RunOrder(rows, now)
    now = now or time()
    local out, seen = {}, {}
    for i, r in ipairs(rows) do
        local lv = B.live[r.key]
        local fresh = lv and not lv.cached and type(lv.t) == "number" and now - lv.t < B.FRESH
        if r.key ~= nil and not seen[r.key] and not fresh then
            seen[r.key] = true
            out[#out + 1] = { row = r, i = i, t = lv and (lv.cached and -1 or lv.t) or -2 }
        end
    end
    table.sort(out, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.i < b.i end)
    for i, x in ipairs(out) do out[i] = x.row end
    return out
end

-- Liste nacheinander live abfragen
function B.SearchList()
    local rows = B.OrdersOn() and B.OrderSearchRows() or B.ListRows()   -- ab 0.185: in Nach Rezept die Zutaten zum Kaufen
    if #rows == 0 or not AHOpen() or B.run then return end
    rows = B.RunOrder(rows)
    if #rows == 0 then   -- ab 0.190: alles frisch, naechste Runde nach der Pause
        B.nextScan = (GetTime and GetTime() or time()) + B.SCAN_PAUSE
        return
    end
    B.run = { rows = rows, i = 0 }
    B.NextSearch()
end

function B.NextSearch()
    local run = B.run
    if not run then return end
    run.i = run.i + 1
    local r = run.rows[run.i]
    if not r or not AHOpen() or not B.Shown() then
        B.run = nil
        -- ab 0.190 Pause nur nach einer ganzen Runde: Bis 0.189 galt sie auch nach einem Abbruch (Seite gewechselt),
        -- zurueck in den Listen startete die Abfrage dann erst nach bis zu 30 Sek.
        B.nextScan = (not r) and ((GetTime and GetTime() or time()) + B.SCAN_PAUSE) or 0
        B.Refresh()
        return
    end
    -- ab 0.190 nur fuer diese Runde: eine alte Antwort darf keine neue Runde weiterzaehlen
    B.Query(r.key, function() if B.run == run then B.NextSearch() end end)
end

-- ab 0.140 (KarloDerBaer 26.11.2026): Solange Listen am Auktionshaus offen ist, fragt Broker die offene Liste reihum
-- ab, jeden Gegenstand einmal, nach jeder Runde B.SCAN_PAUSE Sekunden Pause. Der Knopf "Liste durchsuchen" entfaellt.
B.SCAN_PAUSE = 30
B.TICK = 2
function B.Tick()
    B.ticking = false
    if not (B.view and B.Shown()) then return end
    local now = GetTime and GetTime() or time()
    if AHOpen() and not B.run and now >= (B.nextScan or 0) then B.SearchList() end
    B.StartTick()
end

function B.StartTick()
    if B.ticking or not (C_Timer and C_Timer.After) then return end
    B.ticking = true
    -- ab 0.190: steht eine Runde an, sofort (naechstes Bild) statt erst nach B.TICK Sekunden
    local now = GetTime and GetTime() or time()
    local soon = AHOpen() and not B.run and now >= (B.nextScan or 0)
    C_Timer.After(soon and 0 or B.TICK, function() mod:Call("Einkaufsliste", B.Tick) end)
end

-- ab 0.140: andere Liste gewaehlt: gleich die neue abfragen
function B.RescanSoon()
    B.run = nil
    B.nextScan = 0
end

---------------------------------------------------------------------------
-- Auswahl, Anzeige im Auktionshaus, Kaufplan
---------------------------------------------------------------------------
-- Gegenstand in Blizzards Markt zeigen (ab 0.64.1, Fehlerberichte 10 und 11 in peon-fehler).
-- Bis 0.64 rief Broker Blizzards SelectBrowseResult (und damit SetDisplayMode) auf und leerte Blizzards Liste. Danach
-- galt Blizzards Wert displayMode als von Broker beruehrt: Ein Rechtsklick auf einen nicht verkaufbaren Gegenstand in
-- der Tasche lief ueber IsListingAuctions und dann UseContainerItem, und das Spiel blockierte ihn
-- (ADDON_ACTION_FORBIDDEN, nachgelesen in ContainerFrame.lua, Zweig forever).
-- Jetzt fasst Broker nichts davon an: Der Name kommt als Text in Blizzards Suchfeld, die Suche geht ueber die
-- Spiel-API (C_AuctionHouse.SendBrowseQuery). Blizzards Liste fuellt sich mit dem Ergebnis selbst (eigenes Ereignis
-- AUCTION_HOUSE_BROWSE_RESULTS_UPDATED), ein Klick auf die Zeile zeigt die Angebote. Umschalten auf "Markt" darf nur
-- Blizzard selbst (Klick auf den Reiter), darum steht sonst ein Hinweis da.
-- row: { key, ... }. Rueckgabe: true = Suche geschickt
function B.SearchName(key)
    local id = ns.Data.ItemID(key)
    local name = id and ns.GetItemInfo(id)   -- Grundname ohne Zusatz findet alle Varianten
    if type(name) ~= "string" or Peon.IsSecret(name) or name == "" then name = ns.Data.ItemName(key, (ns.Data.Lookup(key))) end
    if type(name) ~= "string" or name == "" or name == tostring(key) then return nil end
    return name
end

-- Zeigt Blizzard gerade die Liste der Suchergebnisse (Ansicht Markt ohne gewaehlten Gegenstand)? Liest nur.
function B.InBrowse(f)
    local modes = rawget(_G, "AuctionHouseFrameDisplayMode")
    if type(f) ~= "table" or type(f.GetDisplayMode) ~= "function" or type(modes) ~= "table" then return true end
    local ok, m = pcall(f.GetDisplayMode, f)
    return ok and m == modes.Buy
end

-- Hinweis oben am Bildschirm: Die Treffer stehen im Markt, Umschalten per Klick
function B.HintMarket()
    local ef = rawget(_G, "UIErrorsFrame")
    if type(ef) == "table" and ef.AddMessage then pcall(ef.AddMessage, ef, L.GO_AH_HINT, 1, 0.82, 0) end
    mod:Print(L.GO_AH_HINT)
end

function B.ShowInAH(row)
    local f = rawget(_G, "AuctionHouseFrame")
    if not AHOpen() or type(f) ~= "table" or not row then return false end
    if not ns.AHTouch() then return false end   -- ab 0.41: "Blizzard pur"
    if ns.AHTabs and ns.AHTabs.current then return false end   -- Broker-Reiter offen: erst die Flaeche schliessen
    local name = B.SearchName(row.key)
    local ah = AHApi()
    if not name or not ah.SendBrowseQuery then return false end
    local bar = rawget(f, "SearchBar")
    local box = type(bar) == "table" and rawget(bar, "SearchBox") or nil
    if type(box) == "table" and box.SetText then pcall(box.SetText, box, name) end   -- nur sichtbarer Text
    local order = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0
    local ok = pcall(ah.SendBrowseQuery, { searchString = name, sorts = { { sortOrder = order, reverseSort = false } },
                                           filters = {}, itemClassFilters = {} })
    B.shown = { key = row.key, name = name, t = time and time() or 0 }
    if ok and not B.InBrowse(f) then B.HintMarket() end
    mod:Dbg("Im Markt gesucht: " .. tostring(row.key) .. " " .. tostring(ok))
    return ok and true or false
end

-- Laeuft gerade eine eigene Abfrage von Broker? (ab 0.21.1: Anzeige wartet, sonst ueberholen sich die Suchen)
function B.QueryBusy()
    local R, S, A = ns.Radar, ns.Live, ns.Auctions
    if R and R.pending and not R.pending.viaAH then return true end
    if B.pending or B.keyJob or (S and S.pending) then return true end
    if A and A.liveRun and A.liveRun.pending then return true end
    return false
end

-- Protokoll der Anzeige im Blizzard-Fenster (ab 0.21.1): PeonBrokerDB.showLog, die letzten 40 Zeilen
function B.ShowLog(text)
    mod:Dbg("Anzeige: " .. text)
    if not mod:IsDebug() then return end   -- ab 0.28 nur mit /broker debug
    local acc = mod.acc
    if type(acc.showLog) ~= "table" then acc.showLog = {} end
    local l = acc.showLog
    l[#l + 1] = (date and date("%H:%M:%S ") or "") .. text
    while #l > 40 do table.remove(l, 1) end
end

function B.Select(row)
    B.selected = row
    if row and row.kind ~= "order" then   -- ab 0.183: Kopfzeile eines Auftrags fragt nichts ab
        B.ShowInAH(row)
        B.Query(row.key, function() B.Refresh() end)
    end
    B.UpdateView()
end

-- Was wuerde "Kaufen" tun? { qty, cost, limit, commodity, auctionID, price }
function B.Plan(row)
    if not row then return nil end
    if row.kind == "mat" then return B.OrderPlan(row) end   -- ab 0.185: Zutat eines Auftrags, ab 0.189 ohne Preisgrenze
    local live = B.live[row.key]
    if not live then return nil end
    local limit = row.limit
    if not limit then return nil end
    local qty, cost = ns.Data.BelowLimit(live.rows, limit)
    if row.wish then
        local cur = B.CurrentList()
        local it = cur and cur.items[row.key] or { wish = row.wish }
        qty = math.min(qty, B.Need(it, row.key) or 0)   -- ab 0.136 mit unterwegs
        -- Kosten fuer die begrenzte Menge neu rechnen (guenstigste zuerst)
        cost = 0
        local left = qty
        for _, r in ipairs(live.rows) do
            local q = math.min(left, r.qty - math.min(r.own or 0, r.qty))
            if r.price <= limit and q > 0 then cost = cost + q * r.price; left = left - q end
        end
    end
    local plan = { qty = qty, cost = cost, limit = limit, commodity = live.commodity }
    if not live.commodity then
        for _, r in ipairs(live.rows) do
            if r.price <= limit and r.ids and r.ids[1] then plan.auctionID, plan.price, plan.qty, plan.cost = r.ids[1], r.price, 1, r.price; break end
        end
        if not plan.auctionID then plan.qty = 0 end
    end
    return plan
end

---------------------------------------------------------------------------
-- Kaufen
---------------------------------------------------------------------------
StaticPopupDialogs["PEON_BROKER_CONFIRM_BUY"] = {
    text = "%s",
    button1 = YES, button2 = NO,
    OnAccept = function(_, data) if type(data) == "table" and data.yes then data.yes() end end,
    OnCancel = function(_, data) if type(data) == "table" and data.no then data.no() end end,
    timeout = 0, whileDead = false, hideOnEscape = true, showAlert = true, preferredIndex = 3,
}

local function Ask(text, yes, no)
    if StaticPopup_Show then StaticPopup_Show("PEON_BROKER_CONFIRM_BUY", text, nil, { yes = yes, no = no }) end
end

-- plan (ab 0.189): fester Plan (Rest bei Twinks), sonst B.Plan. pre = im Fenster Rest bei Twinks schon bestaetigt:
-- Einzelstueck ohne zweite Frage, Massenware ohne zweite Frage, solange das Spiel nicht mehr verlangt als gezeigt.
function B.Buy(plan, pre)
    local row = B.selected
    if not row or B.buying or not AHOpen() then return end
    if Peon.InCombat and Peon.InCombat() then mod:Print(L.SELL_COMBAT); return end
    plan = plan or B.Plan(row)
    if not plan or plan.qty < 1 then mod:Print(L.BUY_NOTHING); return end
    local ah = AHApi()
    local id = ns.Data.ItemID(row.key)
    local name = row.plain or row.name   -- ab 0.185: Zutaten in Nach Rezept sind eingerueckt
    if plan.commodity then
        local ok = pcall(ah.StartCommoditiesPurchase, id, plan.qty)
        if not ok then mod:Print(L.BUY_FAILED); return end
        B.buying = { kind = "commodity", id = id, qty = plan.qty, limit = plan.limit, name = name, key = row.key, t = time(),
                     pre = pre and plan.cost or nil }
    elseif pre then
        B.buying = { kind = "item", auctionID = plan.auctionID, price = plan.price, name = name, key = row.key, t = time() }
        local ok = pcall(ah.PlaceBid, plan.auctionID, plan.price)
        if not ok then B.buying = nil; mod:Print(L.BUY_FAILED) end
    else
        B.buying = { kind = "item", auctionID = plan.auctionID, price = plan.price, name = name, key = row.key, t = time() }
        Ask(L.BUY_ASK_ITEM:format(name, Money(plan.price)), function()
            local ok = pcall(ah.PlaceBid, plan.auctionID, plan.price)
            if not ok then B.buying = nil; mod:Print(L.BUY_FAILED) end
        end, function() B.buying = nil; B.UpdateView() end)
    end
    B.UpdateView()
    if C_Timer then
        local job = B.buying
        C_Timer.After(30, function() if B.buying == job then B.buying = nil; B.UpdateView() end end)
    end
end

-- Massenware: das Spiel nennt den genauen Preis, dann Rueckfrage
function B.OnPriceUpdated(unitPrice, totalPrice)
    local job = B.buying
    if not job or job.kind ~= "commodity" or not Num(totalPrice) then return end
    local ah = AHApi()
    local text = L.BUY_ASK_COMMODITY:format(job.qty, job.name, Money(totalPrice), Money(unitPrice or 0))
    if Num(unitPrice) and job.limit and unitPrice > job.limit then
        text = text .. "\n" .. RED .. L.BUY_ABOVE_LIMIT:format(Money(job.limit)) .. "|r"
    end
    job.total = totalPrice
    -- ab 0.189: im Fenster Rest bei Twinks bestaetigt und nicht teurer als gezeigt: gleich kaufen
    if job.pre and totalPrice <= job.pre then
        local ok = pcall(ah.ConfirmCommoditiesPurchase, job.id, job.qty)
        if not ok then B.buying = nil; mod:Print(L.BUY_FAILED); B.UpdateView() end
        return
    end
    Ask(text, function()
        local ok = pcall(ah.ConfirmCommoditiesPurchase, job.id, job.qty)
        if not ok then B.buying = nil; mod:Print(L.BUY_FAILED); B.UpdateView() end
    end, function()
        pcall(ah.CancelCommoditiesPurchase)
        if ns.Radar then ns.Radar.buyUntil = nil end   -- ab 0.74: abgebrochen, Abfragen wieder frei
        B.buying = nil
        B.UpdateView()
    end)
end

function B.OnBought(ok)
    if ns.Radar then ns.Radar.buyUntil = nil end   -- ab 0.74: Kauf vorbei, Abfragen wieder frei (vor B.Query)
    local job = B.buying
    if not job then return end
    B.buying = nil
    if ok then
        local qty = job.qty or 1
        local cost = job.total or job.price
        ns.Say("buy", L.BUY_DONE:format(qty, job.name, cost and Money(cost) or "?"))
        B.live[job.key] = nil
        if B.selected and B.selected.key == job.key then B.Query(job.key, function() B.Refresh() end) end
    else
        mod:Print(L.BUY_FAILED)
    end
    B.Refresh()
end

---------------------------------------------------------------------------
-- Anzeige
---------------------------------------------------------------------------
function B.Refresh()
    if not B.view then return end
    local names = {}
    -- ab 0.192 (Nach Rezept 3): die Rezepte stehen in einer eigenen Liste unter den Listen
    local orders = B.OrdersOn()
    local orderRows = ns.Orders and B.OrderRows() or {}
    local sel = orders and B.OrderSel() or nil
    if orders and sel == nil then mod.char.listOrders, orders = nil, false end   -- keine Rezepte mehr
    for i, l in ipairs(B.Lists()) do
        local n = { index = i, name = l.name, count = 0, pos = i }
        for _ in pairs(l.items) do n.count = n.count + 1 end
        names[#names + 1] = n
    end
    B.listList.sortKey = "pos"
    B.listList:SetData(names)
    local _, ci = B.CurrentList()
    B.listList:Select(nil)
    if not orders then for _, n in ipairs(names) do if n.index == ci then B.listList:Select(n) end end end
    -- Rezepte links unten, gewaehlt ist nur eins, wenn Nach Rezept offen ist
    if B.recipeList then
        local recs = ns.Orders and B.RecipeRows(orderRows) or {}
        B.recipeList.sortKey = "pos"
        B.recipeList:SetData(recs)
        B.recipeList:Select(nil)
        if orders then for _, n in ipairs(recs) do if n.order == sel then B.recipeList:Select(n) end end end
    end
    -- rechts: bei einem Rezept der Bereich Rezept und die Zutaten (eigene Tabelle), sonst die Gegenstaende der Liste
    B.itemList = orders and B.orderList or B.listTable
    if B.orderPanel then B.orderPanel:SetShown(orders); B.recipeBar:SetShown(orders) end
    if B.listPanel then B.listPanel:SetShown(not orders) end
    if orders then
        B.itemList.sortKey, B.itemList.sortDesc = "pos", false   -- Zutaten bleiben in der Reihenfolge des Baums
        B.itemList:SetData(B.OrderViewRows(orderRows, sel))
        B.orderHead = B.OrderHead(orderRows, sel)
        B.orderProgress = { B.OrderProgress(orderRows, sel) }
    else
        B.orderHead, B.orderProgress = nil, nil
        if B.itemList.sortKey == "pos" then B.itemList.sortKey = "name" end
        B.itemList:SetData(B.ListRows())
    end
    B.UpdateBadge()
    if B.allChars then
        -- ab 0.189: gilt nicht fuer Nach Rezept (dort je Rezept der Haken Twinks beruecksichtigen)
        local has = ns.Stock.Ledger() ~= nil and not B.OrdersOn()
        B.allChars:SetShown(has)
        B.allChars:SetChecked(mod.db.keepAllChars == true)
    end
    -- Auswahl in der neuen Liste wiederfinden
    if B.selected then
        local found
        for _, r in ipairs(B.itemList:GetItems()) do
            if r.key == B.selected.key and r.order == B.selected.order and r.kind == B.selected.kind then found = r end
        end
        B.selected = found
        if found then B.itemList:Select(found) end
    end
    B.UpdateView()
end

function B.UpdateView()
    if not B.view then return end
    local cur = B.CurrentList()
    -- ab 0.91: nicht ueberschreiben, waehrend man tippt (Fehlerbericht 18)
    -- ab 0.192 (Nach Rezept 3): rechts unten die Einstellungen der gewaehlten Zeile, bei einem Rezept oben der
    -- Bereich Rezept mit Menge, Twinks und Fertig bis
    local row = B.selected
    local orders = B.OrdersOn()
    if B.itemBar then B.itemBar:SetShown(not orders) end   -- ab 0.194: bei Rezepten ohne Bereich Einstellungen
    if B.wishRow then B.wishRow:SetShown(false) end
    if B.wishBox then B.wishBox:SetShown(false) end
    if B.upRow then B.upRow:SetShown(false) end
    if B.upBox then B.upBox:SetShown(false) end
    if orders then B.FillRecipeBar() end
    local hint
    if B.renaming then
        B.SyncWishSlider(nil)
    elseif orders then
        B.SyncWishSlider(nil)
    elseif row then
        B.filling = true
        local it = cur and cur.items[row.key]
        local isWatch = cur and cur.watch and true or false
        B.wishBox:SetText(it and it.wish and tostring(it.wish) or "")
        if B.wishRow then B.wishRow:SetShown(not isWatch) end
        B.wishBox:SetShown(not isWatch)
        if B.upRow then B.upRow:SetShown(isWatch) end
        if B.upBox then
            B.upBox:SetShown(isWatch)
            B.upBox:SetText(isWatch and it and it.up and tostring(it.up / 10000) or "")
        end
        B.SyncWishSlider(it)
        B.filling = false
    else
        B.SyncWishSlider(nil)
        hint = cur and L.BUY_BAR_HINT or nil
    end
    if B.barHint then B.barHint:SetText(hint or ""); B.barHint:SetShown(hint ~= nil) end
    if B.allBtn then   -- ab 0.199
        local can = false
        if not orders and AHOpen() then
            for _, r in ipairs(B.listTable:GetItems()) do if r.act and (r.need or 0) > 0 then can = true end end
        end
        B.allBtn:SetShown(not orders)
        if can then B.allBtn:Enable() else B.allBtn:Disable() end
    end
    B.StartTick()   -- ab 0.140: laufende Abfrage statt Knopf
    if B.run then B.listStatus:SetText(GREY .. L.BUY_SEARCHING:format(B.run.i, #B.run.rows) .. "|r")
    else B.listStatus:SetText("") end
end

-- ab 0.192 (Nach Rezept 3): Bereich Rezept rechts oben. Name, wie viele Zutaten da sind, was noch fehlt, Gold-Knopf
-- Alle kaufen, darunter Menge, Twinks beruecksichtigen und Fertig bis (nur mit Abklingzeit).
function B.RecipeInfo(h, have, all)
    if not h then return "" end
    if h.fin then return GREY .. L.ORD_TIP_FIN .. "|r" end
    if h.zero then return "|cffff9933" .. L.ORD_TIP_ZERO .. "|r" end
    if h.done then return "|cff66e066" .. L.ORD_TIP_READY .. "|r" end
    local t = L.ORD_INFO_HAVE:format(have or 0, all or 0)
    if Num(h.sum) and h.sum > 0 then t = t .. ", " .. L.ORD_INFO_COST:format(Money(h.sum))
    elseif Num(h.cost) and h.cost > 0 then t = t .. ", " .. L.ORD_INFO_ABOUT:format(Money(h.cost)) end
    return GREY .. t .. "|r"
end

function B.FillRecipeBar()
    if not B.recipeBar then return end
    local h = B.orderHead
    local o = h and ns.Orders.Find(h.order)
    if B.recIcon then B.recIcon:Set(h and h.icon or nil, 1) end
    B.recName:SetText(o and o.name or (h and h.name) or "")
    local p = B.orderProgress or {}
    B.recInfo:SetText(B.RecipeInfo(h, p[1], p[2]))
    local act = h and h.act
    B.recBtn:SetText(act == "all" and h.btn == L.ORD_CELL_ASK and L.ORD_CELL_ASK or L.ORD_BTN_ALL_S)
    if act and AHOpen() then B.recBtn:Enable() else B.recBtn:Disable() end
    B.filling = true
    B.countRow:SetShown(o ~= nil); B.countBox:SetShown(o ~= nil)
    if not (B.countBox.HasFocus and B.countBox:HasFocus()) then B.countBox:SetText(o and tostring(o.count or 0) or "") end
    B.SyncWishSlider(o and { wish = math.max(1, tonumber(o.count) or 0) } or nil, B.countSlider)   -- ab 0.194
    -- ab 0.189 (7.3): Twinks beruecksichtigen je Rezept, nur mit Peon_Ledger
    if B.altCheck then
        B.altCheck:SetShown(o ~= nil and ns.Stock.Ledger() ~= nil)
        B.altCheck:SetChecked(o ~= nil and o.alts == true)
    end
    -- ab 0.191: Fertig bis, nur wenn ein Zwischenprodukt eine Abklingzeit hat
    local cd = o and B.OrderHasCd(o.id) or false
    if B.tillDrop then
        B.tillDrop:SetShown(cd); B.tillLabel:SetShown(cd)
        if cd then
            B.tillDrop.fallbackKey = ns.Orders.TillKey(o)
            if B.tillDrop.fallback then B.tillDrop:SetText(B.TillName(ns.Orders.TillKey(o))) end
            if B.tillDrop.GenerateMenu then pcall(B.tillDrop.GenerateMenu, B.tillDrop) end
        end
    end
    B.filling = false
end

-- ab 0.136 (U4): Regler fuer Brauche. Bereich 1 bis doppelt so viel wie jetzt, mindestens B.WISH_MIN_MAX
B.WISH_MIN_MAX = 20
function B.WishMax(wish)
    local v = math.max(B.WISH_MIN_MAX, (tonumber(wish) or 0) * 2)
    local step = v > 1000 and 100 or v > 200 and 20 or 10
    return math.ceil(v / step) * step
end

function B.SyncWishSlider(it, s)   -- ab 0.194 auch fuer den Regler der Menge eines Rezepts (s)
    s = s or B.wishSlider
    if not s then return end
    local wish = it and Num(it.wish) and it.wish or 1
    local hi = (s.peonMax and wish <= s.peonMax and s.peonMax >= B.WishMax(wish) / 2) and s.peonMax or B.WishMax(wish)
    if s.peonMax ~= hi or s.peonVal ~= wish then
        B.wishSync = true
        if type(s.Slider) == "table" and type(s.Init) == "function" then
            local mix = rawget(_G, "MinimalSliderWithSteppersMixin")
            local right = mix and mix.Label and mix.Label.Right
            pcall(s.Init, s, wish, 1, hi, math.max(1, hi - 1), right and { [right] = function() return "" end } or nil)
            if type(s.RightText) == "table" and s.RightText.Hide then s.RightText:Hide() end
        else
            if s.SetMinMaxValues then s:SetMinMaxValues(1, hi) end
            if s.SetValue then s:SetValue(wish) end
        end
        B.wishSync = false
        s.peonMax, s.peonVal = hi, wish
    end
    s:SetShown(it ~= nil)
end

-- Brauche setzen (Feld oder Regler). Ein neuer Wert macht eine erledigte Zeile wieder aktiv, wenn wieder etwas fehlt.
function B.SetWish(v)
    -- ab 0.183: in Nach Rezept setzt der Regler die Anzahl des gewaehlten Auftrags
    if B.OrdersOn() then
        local id = B.OrderSel()   -- ab 0.192: das gewaehlte Rezept links
        if B.filling or B.wishSync or id == nil then return end
        ns.Orders.SetCount(id, v)   -- ab 0.189 auch 0
        return
    end
    local cur = B.CurrentList()
    if B.filling or B.wishSync or not cur or not B.selected then return end
    local it = cur.items[B.selected.key]
    if not it then return end
    v = tonumber(v)
    if v then v = math.floor(v + 0.5) end
    if v and v < 1 then v = nil end
    if v ~= it.wish then it.wish = v; B.Touch(it, "wish") end
    B.Refresh()
end

-- ab 0.136: Zeile loeschen (x in der Liste)
function B.DeleteRow(r)
    if B.OrdersOn() then   -- ab 0.183: x an der Kopfzeile loescht den Auftrag
        if r and r.kind == "order" then
            if B.selected and B.selected.order == r.order then B.selected = nil end
            ns.Orders.Remove(r.order)
        end
        return
    end
    local cur = B.CurrentList()
    if not (cur and r and cur.items[r.key]) then return end
    B.RemoveItem(cur, r.key)
    if B.selected and B.selected.key == r.key then B.selected = nil end
    B.Refresh()
end

---------------------------------------------------------------------------
-- ab 0.140 (KarloDerBaer 26.11.2026): Listen nur ueber den Rechtsklick verwalten. Auf einer Liste: Neu, Umbenennen,
-- Loeschen. In der leeren Flaeche: Neu. Eine neue Liste beginnt gleich mit dem Umbenennen.
---------------------------------------------------------------------------
function B.ListMenu(r, owner)
    local mu = rawget(_G, "MenuUtil")
    if not (mu and mu.CreateContextMenu) then return false end
    mu.CreateContextMenu(owner, function(_, root)
        if r then root:CreateTitle(r.name or "") end
        root:CreateButton(L.BUY_MENU_NEW, function() mod:Call("Einkaufsliste", B.MenuNew) end)
        if r then
            root:CreateButton(L.BUY_MENU_RENAME, function() mod:Call("Einkaufsliste", B.StartRename, r.index) end)
            root:CreateButton(L.BUY_MENU_DELETE, function() mod:Call("Einkaufsliste", B.AskDelete, r.index) end)
        end
    end)
    return true
end

function B.MenuNew()
    mod.char.listOrders = nil
    B.NewList()
    B.selected = nil
    B.RescanSoon()
    B.Refresh()
    B.StartRename(mod.char.listSel)
end

function B.AskDelete(i)
    local l = B.Lists()[i]
    if not l then return end
    Peon.UI.Confirm(L.BUY_DELETE_ASK:format(l.name or ""), L.BUY_DELETE, CANCEL or "Cancel", function()
        mod:Call("Einkaufsliste", function()
            B.DeleteList(i); B.selected = nil; B.RescanSoon(); B.Refresh()
        end)
    end)
end

function B.ShowRename(on)
    if B.nameBox then B.nameBox:SetShown(on) end
    if B.nameRow and B.nameRow.SetShown then B.nameRow:SetShown(on) end
end

function B.StartRename(i)
    local l = B.Lists()[i]
    if not (l and B.nameBox) then return end
    B.renaming = l.id or i
    mod.char.listSel = i
    B.ShowRename(true)
    B.UpdateView()   -- ab 0.192: das Feld steht rechts unten, die Einstellungen weichen
    B.nameBox:SetText(l.name or "")
    if B.nameBox.SetFocus then B.nameBox:SetFocus() end
    if B.nameBox.HighlightText then B.nameBox:HighlightText() end
end

-- text = nil: abbrechen
function B.FinishRename(text)
    local id = B.renaming
    if id == nil then return end
    B.renaming = nil
    if text then
        text = tostring(text):gsub("^%s+", ""):gsub("%s+$", "")
        for i, l in ipairs(B.Lists()) do
            if (l.id or i) == id and text ~= "" and l.name ~= text then l.name = text; B.Touch(l, "name") end
        end
    end
    B.ShowRename(false)
    if B.nameBox and B.nameBox.ClearFocus then B.nameBox:ClearFocus() end
    B.Refresh()
end

-- ab 0.136: Doppelklick: im Einkaufen oeffnen, die Menge steht auf dem, was in dieser Liste noch fehlt
function B.ToShop(r)
    if B.OrdersOn() then   -- ab 0.183: Zutat eines Auftrags, Menge = was allen Auftraegen fehlt
        if not (r and r.kind == "mat") then return false end   -- ab 0.191 auch Herstellen (Kauffehler bis 0.189)
        local nm = ns.Data.ItemName(r.key, ns.Data.Lookup(r.key)) or ns.GetItemInfo(r.key)
        return ns.Go.Focus({ key = r.key, name = nm or r.name, from = "list", list = "orders" })
    end
    local cur = B.CurrentList()
    if not (r and cur) then return false end
    return ns.Go.Focus({ key = r.key, name = r.name, from = "list", list = cur.id })
end

-- Ueber der Spalte x? Die Tabelle meldet nur die Zeile, darum ueber den Spaltenkopf (wie Beobachten)
B.DEL_COL = 6
B.BUY_COL = 5   -- ab 0.185: Spalte Kaufen in Nach Rezept, ab 0.199 auch in den Listen
B.LIMIT_COL = 3   -- Spalte Hoechstpreis der Listen (ab 0.199 ohne eigene Spalte Brauche)
B.BEST_COL = 4    -- ab 0.199: Spalte Guenstigstes der Listen
B.FOLD_W = 44   -- ab 0.189: Symbol und Plus oder Minus vorn in der Rezeptzeile klappen auf und zu
function B.OverDelete() return B.OverColumn(B.DEL_COL) end
function B.OverColumn(col, width)
    if not GetCursorPosition then return false end
    local h = B.itemList and B.itemList.heads and B.itemList.heads[col]
    local left, right = h and h.GetLeft and h:GetLeft(), h and h.GetRight and h:GetRight()
    if left and width then right = left + width end
    local scale = h and h.GetEffectiveScale and h:GetEffectiveScale() or 1
    local x = GetCursorPosition()
    return left ~= nil and right ~= nil and x ~= nil and scale > 0 and x / scale >= left and x / scale <= right
end
function B.OverFold() return B.OverColumn(1, B.FOLD_W) end

-- ab 0.191: Plus oder Minus eines Zwischenprodukts steht nach der Einrueckung
B.INDENT_PX = 10
function B.OverFoldAt(depth) return B.OverColumn(1, B.FOLD_W + (tonumber(depth) or 1) * B.INDENT_PX) end

-- ab 0.189: Zutaten eines Rezepts auf- oder zuklappen, ab 0.191 auch eines Zwischenprodukts
function B.ToggleFold(r)
    if r and r.kind == "note" then return ns.Orders.SetFoldPath(r.order, r.path, not r.fold, true) end   -- ab 0.195
    if r and r.kind == "mat" and r.how == "craft" and r.path then return ns.Orders.SetFoldPath(r.order, r.path, not r.fold) end
    if not (r and r.kind == "order") then return false end
    return ns.Orders.SetFold(r.order, not r.fold)
end

B.DEL_ICON = "|TInterface\\Buttons\\UI-GroupLoot-Pass-Up:14:14|t"

-- ab 0.191: Dauer als Text ("1 Std.", "30 Min.", "2 Tage")
function B.DurText(sec)
    if not Num(sec) or sec <= 0 then return "?" end
    if sec >= 86400 and sec % 86400 == 0 then return L.ORD_DUR_DAYS:format(sec / 86400) end
    if sec >= 3600 then
        local h, m = math.floor(sec / 3600), math.floor((sec % 3600) / 60)
        return m > 0 and L.ORD_DUR_HM:format(h, m) or L.ORD_DUR_H:format(h)
    end
    return L.ORD_DUR_M:format(math.max(1, math.floor(sec / 60 + 0.5)))
end

function B.TillName(key)
    return L["ORD_TILL_" .. string.upper(key or "now")] or tostring(key)
end

-- Hat ein Auftrag ein Zwischenprodukt mit Abklingzeit?
function B.OrderHasCd(orderId)
    for _, r in ipairs(ns.Orders.Plan().rows) do
        if r.order == orderId and r.kind == "mat" and r.cd then return true end
    end
    return false
end

-- ab 0.191: Text unter "Selbst herstellen": Beruf mit Charakteren (ohne Regelsatz), Abklingzeit, Hinweis auf Kaufen
function B.CraftInfoText(r)
    local lines = {}
    local who = (type(r.names) == "table" and #r.names > 0) and table.concat(r.names, ", ") or table.concat(r.by or {}, ", ")
    lines[#lines + 1] = GREY .. (r.profName and L.ORD_BY_PROF:format(r.profName, who) or L.ORD_BY:format(who)) .. "|r"
    if r.cd then
        lines[#lines + 1] = GREY .. L.ORD_CD_LINE:format(B.DurText(r.cd)) .. "|r"
        if r.how == "craft" and Num(r.crafts) then
            lines[#lines + 1] = GREY .. L.ORD_CD_CAP:format(B.TillName(r.till), r.crafts) .. "|r"
        end
        if Num(r.nextReady) and r.nextReady > time() then
            lines[#lines + 1] = GREY .. L.ORD_CD_NEXT:format(date("%H:%M", r.nextReady)) .. "|r"
        end
    end
    if r.cheaper and (r.how == "craft" or r.cheapBuy) and Num(r.saveUnit) then
        local n = math.max(1, tonumber(r.craftQty) or tonumber(r.need) or 1)
        lines[#lines + 1] = GOLD .. L.ORD_CHEAPER:format(Money(r.saveUnit * n)) .. "|r"
    end
    return table.concat(lines, "\n")
end

-- ab 0.191: im Tooltip immer die Twinks: wer die Zutat herstellen kann (mit Abklingzeit) und wer sie im Vorrat hat.
-- Ob sie mitzaehlen, sagt der Haken Twinks beruecksichtigen des Rezepts.
function B.TwinkLines(r)
    local out = {}
    local me = rawget(_G, "UnitName") and UnitName("player")
    local function Mine(name) return type(me) == "string" and not Peon.IsSecret(me) and name == me end
    if r.canCraft then
        local cd = r.cd and ns.Orders.Cooldown(r.recipe)
        if cd then
            for _, c in ipairs(cd.chars or {}) do
                if not c.me then
                    local st
                    if not c.known then st = L.ORD_TW_CD_UNKNOWN
                    elseif Num(c.ready) and c.ready > time() then st = L.ORD_TW_CD_AT:format(date("%H:%M", c.ready))
                    else st = L.ORD_TW_CD_READY end
                    out[#out + 1] = { L.ORD_TW_CAN:format(c.name or "?") .. ", " .. st, 0.4, 0.9, 0.4 }
                end
            end
        else
            for _, name in ipairs(type(r.names) == "table" and r.names or r.by or {}) do
                if not Mine(name) then out[#out + 1] = { L.ORD_TW_CAN:format(name), 0.4, 0.9, 0.4 } end
            end
        end
    end
    for _, x in ipairs(ns.Stock.OthersList(r.key) or {}) do
        out[#out + 1] = { "  " .. (x.warband and L.ORD_TIP_WARBAND or x.name) .. ": " .. tostring(x.n), 0.85, 0.85, 0.85 }
    end
    return out
end

-- Tooltip einer Zeile: Gegenstand, darunter Vorrat, unterwegs, Haendler
function B.RowTooltip(row, r)
    if r.kind == "order" then   -- ab 0.183: Kopfzeile eines Auftrags
        W.ShowItemTooltip(row, r.key, function(GT)
            GT:AddLine(L.ORD_TIP_HEAD:format(r.wish or 0), 1, 0.82, 0, true)
            if r.fin then GT:AddLine(L.ORD_TIP_FIN, 0.7, 0.7, 0.7, true)   -- ab 0.186
            elseif r.zero then GT:AddLine(L.ORD_TIP_ZERO, 1, 0.6, 0.2, true)   -- ab 0.189
            elseif r.done then GT:AddLine(L.ORD_TIP_READY, 0.4, 0.9, 0.4, true)
            else GT:AddLine(L.ORD_TIP_MISSING:format(r.open or 0), 0.85, 0.85, 0.85, true) end
            if r.alts then GT:AddLine(L.ORD_TIP_ALTS, 0.6, 0.9, 1, true) end
            GT:AddLine(L.ORD_TIP_FOLD, 0.6, 0.6, 0.6, true)
            GT:AddLine(L.ORD_TIP_DEL, 0.6, 0.6, 0.6, true)
        end)
        return
    end
    W.ShowItemTooltip(row, r.key, function(GT)
        if Num(r.stock) then GT:AddLine((r.kind and L.ORD_TIP_STOCK or L.BUY_TIP_STOCK):format(r.stock), 0.85, 0.85, 0.85) end
        -- ab 0.189 (7.3): Rest bei Twinks, ab 0.191 die Twinks immer (Herstellen mit Abklingzeit, Vorrat)
        if r.kind == "mat" then
            if Num(r.alt) and r.alt > 0 then GT:AddLine(L.ORD_TIP_REST:format(r.alt), 0.4, 0.73, 1, true) end
            local tw = B.TwinkLines(r)
            if #tw > 0 then
                local o = ns.Orders.Find(r.order)
                if not (Num(r.alt) and r.alt > 0) then
                    GT:AddLine((o and o.alts) and L.ORD_TW_HEAD_ON or L.ORD_TW_HEAD_OFF, 0.6, 0.9, 1, true)
                end
                for _, l in ipairs(tw) do GT:AddLine(l[1], l[2], l[3], l[4]) end
            end
        end
        -- ab 0.189 (7.1): ueblicher Bereich zur Bewertung
        if r.kind == "mat" and type(r.band) == "table" then
            GT:AddLine(L.ORD_TIP_BAND:format(Money(r.band.low), Money(r.band.high)), 0.7, 0.7, 0.7, true)
        end
        -- ab 0.192: der Knopf traegt keinen Preis mehr, der Tooltip sagt, was ein Klick kauft und wie der Preis steht
        if r.kind == "mat" and r.status then GT:AddLine(L.ORD_TIP_STATUS:format(B.StatusText(r.status)), 0.85, 0.85, 0.85, true) end
        if r.act == "buy" and r.plan and r.plan.qty > 0 then
            GT:AddLine(L.ORD_TIP_BUYS:format(r.plan.qty, Money(r.plan.cost)), 1, 0.82, 0, true)
        end
        if Num(r.way) and r.way > 0 then
            GT:AddLine(L.BUY_TIP_WAY:format(r.way), 0.6, 0.9, 1, true)
            -- ab 0.195: wann gekauft (Kaeufe des Auktionshauses kommen per Post)
            local w = r.kind == "mat" and ns.Orders.Ways()[r.key]
            local t = type(w) == "table" and type(w.way) == "table" and tonumber(w.way.t)
            if t then GT:AddLine(L.ORD_TIP_WAY_AT:format(date("%d.%m. %H:%M", t)), 0.6, 0.9, 1, true) end
        end
        if r.vendorP then GT:AddLine(L.BUY_TIP_VENDOR:format(Money(r.vendorP)), 0.4, 0.73, 1) end
        if r.done then GT:AddLine(L.BUY_TIP_DONE, 0.7, 0.7, 0.7, true) end
        if r.kind == "mat" and Num(r.total) and r.total ~= r.wish then GT:AddLine(L.ORD_TIP_TOTAL:format(r.total), 0.85, 0.85, 0.85, true) end
        -- ab 0.184: Herstellen oder herstellbar
        -- ab 0.191: Beruf und Namen ohne Regelsatz, Abklingzeit, beide Preise, Rest kaufen
        local who = (type(r.names) == "table" and #r.names > 0) and table.concat(r.names, ", ") or table.concat(r.by or {}, ", ")
        local byText = r.profName and L.ORD_BY_PROF:format(r.profName, who) or L.ORD_BY:format(who)
        if r.how == "craft" then
            if Num(r.crafts) then GT:AddLine(L.ORD_TIP_CRAFT:format(r.crafts), 0.4, 0.9, 0.4, true) end
            if Num(r.buyQty) and r.buyQty > 0 then GT:AddLine(L.ORD_TIP_PART:format(r.craftQty or 0, r.need or 0, r.buyQty), 1, 0.6, 0.2, true) end
            -- ab 0.194: was frueher unter dem Haken stand (Beruf, Abklingzeit, Fertig bis, Kaufen ist guenstiger)
            for line in B.CraftInfoText(r):gmatch("[^\n]+") do GT:AddLine(line, 0.7, 0.7, 0.7, true) end
            if Num(r.buyUnit) and Num(r.craftUnit) then
                GT:AddLine(L.ORD_TIP_PRICES:format(Money(r.buyUnit), Money(r.craftUnit)), 0.85, 0.85, 0.85, true)
            end
            GT:AddLine(L.ORD_TIP_SELF_ON, 0.6, 0.6, 0.6, true)
            return
        end
        if r.canCraft and not r.part then
            if r.cheapBuy then   -- ab 0.195: Kauf statt Herstellen, Beruf und Abklingzeit wie bei Herstellen
                for line in B.CraftInfoText(r):gmatch("[^\n]+") do GT:AddLine(line, 0.7, 0.7, 0.7, true) end
                GT:AddLine(L.ORD_NOTE_TIP_CLOSED, 0.6, 0.6, 0.6, true)
            else
                GT:AddLine(L.ORD_TIP_CAN:format(who), 0.4, 0.9, 0.4, true)
                GT:AddLine(L.ORD_TIP_SELF_OFF, 0.6, 0.6, 0.6, true)   -- ab 0.194: Haken in der Spalte Selbst
            end
        end
        GT:AddLine(L.BUY_TIP_DOUBLE, 0.6, 0.6, 0.6, true)
    end)
end

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------
-- Neuaufbau N4 (ab 0.62, Konzept Peon_Broker_Neuaufbau.md, Abschnitt 4.3): Seite Einkaufen mit Peon.UI.
--   oben    Gegenstand hinzufuegen (Name oder Link, Eingabetaste), "Liste pruefen" (Live-Abfrage aller Gegenstaende)
--   links   die Listen (Beobachtung immer oben), darunter Einstellungen der Liste und des gewaehlten Gegenstands
--   rechts  Gegenstaende der Liste: Gegenstand, Ziel, Fehlt, Hoechstpreis, Guenstigstes, Rat
--   unten   Kaufzeile: was der Klick kauft, "Im Markt zeigen", Gold-Knopf "Kaufen"
-- Linksklick waehlt, Doppelklick zeigt im Markt, Rechtsklick oeffnet das Gegenstandsmenue (Go.Click).
B.LEFT_W = 240
B.LISTS_H = 110   -- ab 0.192: Feld der Listen fuer 4 Zeilen
B.RECIPE_H = 112  -- ab 0.192: Bereich Rezept rechts oben, ab 0.194 mit Regler (eine Zeile mehr)
B.BAR_H = 96      -- ab 0.192: Einstellungen der Zeile rechts unten
B.FORM_X = 30   -- ab 0.74: Formularzeilen etwas eingerueckt, damit die grauen Zusaetze nicht ueber den Rand ragen

-- Peon.UI-Tabelle mit den Aufrufen, die B.Refresh nutzt
local function Adapt(t)
    function t:GetItems() return self.items end
    function t:Select(item)
        self.selected = item
        self.list:Refresh()
    end
    return t
end

-- ab 0.197.1: Der Leertext einer Tabelle ist im Kern 420 breit. Die linken Spalten sind schmaler,
-- also dort auf die Spaltenbreite begrenzen und umbrechen, sonst ragt der Text aus dem Fenster.
function B.NarrowEmpty(t)
    if t and t.empty and t.empty.SetWidth then
        t.empty:SetWidth(B.LEFT_W - 20)
        if t.empty.SetWordWrap then t.empty:SetWordWrap(true) end
    end
    return t
end

-- ab 0.136: Text einer erledigten Zeile grau (grey = auch ohne erledigt grau, etwa ein alter Preis)
function B.Dim(text, r, grey)
    if (r and r.done) or grey then return GREY .. text .. "|r" end
    return text
end

local function Gold(text)
    local gold = tonumber((tostring(text or ""):gsub(",", ".")))
    if gold and gold > 0 then return math.floor(gold * 10000 + 0.5) end
    return nil
end

function B.Build(c)
    local UI = Peon.UI
    B.view = c
    B.listsView = c

    -- Obere Leiste (neben dem runden Bild): hinzufuegen und pruefen
    B.searchBox = UI.SearchBox(c, 240)
    B.searchBox:SetPoint("TOPLEFT", B.LEFT_W + 6, -4)
    B.searchBox:SetScript("OnEnterPressed", function(self)
        if B.AddByName(self:GetText()) then self:SetText("") end
        self:ClearFocus()
    end)
    UI.SetTooltip(B.searchBox, { L.BUY_ADD_TITLE, L.BUY_ADD_TIP })
    -- ab 0.140 ohne Knopf "Liste durchsuchen" (B.Tick fragt reihum ab), der Stand steht oben rechts
    B.listStatus = UI.Text(c, "small", "")
    -- ab 0.199: Knopf Alle kaufen fuer die offene Liste, bei Rezepten steht er im Bereich Rezept
    B.allBtn = UI.Button(c, L.ORD_BTN_ALL_S, 110, function() mod:Call("Einkaufen", B.BuyAll) end, "gold")
    B.allBtn:SetPoint("TOPRIGHT", -4, -4)
    UI.SetTooltip(B.allBtn, { L.ORD_BTN_ALL_S, L.BUY_ALL_TIP })
    B.listStatus:SetPoint("RIGHT", B.allBtn, "LEFT", -8, 0)

    -- ab 0.192 (Nach Rezept 3, KarloDerBaer 17.12.2026): links oben die Listen (4 Zeilen), darunter die Rezepte.
    -- Rechts bei einem Rezept oben der Bereich Rezept, darunter die Zutaten, unten die Einstellungen der Zeile.
    local lp = UI.Panel(c, "list", true)
    lp:SetPoint("TOPLEFT", 0, -34)
    lp:SetSize(B.LEFT_W, B.LISTS_H)
    B.listList = B.NarrowEmpty(Adapt(UI.Table(lp, {
        columns = { { key = "name", title = L.BUY_LISTS },
                    { key = "count", title = "", width = 44, align = "RIGHT" } },
        empty = L.BUY_NO_LISTS,
        -- ab 0.140 (KarloDerBaer 26.11.2026): Rechtsklick auf eine Liste: Neu, Umbenennen, Loeschen
        onClick = function(r, button)
            if button == "RightButton" then mod:Call("Einkaufsliste", B.ListMenu, r, lp); return end
            mod.char.listOrders = nil; mod.char.listSel = r.index
            B.selected = nil; B.RescanSoon(); B.Refresh()
        end,
    })))
    -- ab 0.140: Rechtsklick in die leere Flaeche der Listen: Neu
    if lp.EnableMouse then lp:EnableMouse(true) end
    local function EmptyClick(_, button)
        if button == "RightButton" then mod:Call("Einkaufsliste", B.ListMenu, nil, lp) end
    end
    lp:HookScript("OnMouseUp", EmptyClick)
    if B.listList.list and B.listList.list.box and B.listList.list.box.HookScript then
        B.listList.list.box:HookScript("OnMouseUp", EmptyClick)
    end

    -- Links unten: die Rezepte, nur mit Namen. Rechtsklick: Loeschen.
    local rp = UI.Panel(c, "list", true)
    rp:SetPoint("TOPLEFT", lp, "BOTTOMLEFT", 0, -2)
    rp:SetPoint("BOTTOMLEFT", 0, 0)
    rp:SetWidth(B.LEFT_W)
    B.recipePanel = rp
    B.recipeList = B.NarrowEmpty(Adapt(UI.Table(rp, {
        columns = { { key = "name", title = L.ORD_RECIPES, font = UI.FONT.text, nosort = true,
                      color = function(r)
                          if r.fin then return 0.5, 0.5, 0.5 end
                          if r.zero then return 1, 0.6, 0.2 end
                          if r.done then return 0.4, 0.9, 0.4 end
                          return 1, 0.82, 0
                      end } },
        sortKey = "pos", icon = true, empty = L.ORD_NO_RECIPES,
        onClick = function(r, button)
            if button == "RightButton" then mod:Call("Einkaufsliste", B.RecipeMenu, r, rp); return end
            mod:Call("Einkaufsliste", B.SelectOrder, r.order)
        end,
        onEnter = function(row, r) if r then B.RecipeTooltip(row, r) end end,
    })))

    -- Rechts oben (nur bei einem Rezept): Bereich Rezept
    local rb = UI.Panel(c, "left")
    rb:SetPoint("TOPLEFT", lp, "TOPRIGHT", 2, 0)
    rb:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, -34)
    rb:SetHeight(B.RECIPE_H)
    B.recipeBar = rb
    B.recIcon = UI.ItemIcon(rb, nil, 1, 26)
    B.recIcon:SetPoint("TOPLEFT", 10, -8)
    B.recName = UI.Text(rb, "heading", "")
    B.recName:SetPoint("TOPLEFT", 46, -8)
    B.recName:SetWidth(300)
    if B.recName.SetWordWrap then B.recName:SetWordWrap(false) end
    B.recInfo = UI.Text(rb, "small", "")
    B.recInfo:SetPoint("TOPLEFT", 46, -27)
    B.recInfo:SetWidth(320)
    B.recBtn = UI.Button(rb, L.ORD_BTN_ALL_S, 140, function()
        if B.orderHead then mod:Call("Einkaufen", B.OrderAct, B.orderHead) end
    end, "gold")
    B.recBtn:SetPoint("TOPRIGHT", -10, -8)
    UI.SetTooltip(B.recBtn, { L.ORD_BTN_ALL_S, L.ORD_TIP_ALLBTN })
    -- Menge mit Regler, darunter Twinks beruecksichtigen und Fertig bis (ab 0.194 zwei Zeilen)
    B.countRow = UI.Text(rb, "label", L.ORD_F_COUNT)
    B.countRow:SetPoint("TOPLEFT", 14, -58)
    B.countBox = UI.Input(rb, 50, { numeric = true })
    B.countBox:SetPoint("LEFT", B.countRow, "RIGHT", 12, 0)
    B.countBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    B.countBox:SetScript("OnEditFocusLost", function(self) B.SetWish(self:GetText() or "") end)
    -- ab 0.194 (KarloDerBaer 17.12.2026): Regler fuer die Menge wie Brauche in den Listen
    B.countSlider = UI.Slider(rb, 240, 1, B.WISH_MIN_MAX, 1, 1, function(v)
        if B.wishSync or B.filling or not Num(v) then return end
        B.SetWish(v)
    end)
    B.countSlider:SetPoint("LEFT", B.countBox, "RIGHT", 16, 0)
    UI.SetTooltip(B.countSlider, { L.ORD_F_COUNT, L.ORD_COUNT_TIP })
    -- ab 0.189 (7.3): Vorrat der Twinks fuer das gewaehlte Rezept
    B.altCheck = UI.Check(rb, L.ORD_F_ALTS, false, function(on)
        local id = B.OrderSel()
        if B.filling or not (B.OrdersOn() and id) then return end
        mod:Call("Einkaufsliste", ns.Orders.SetAlts, id, on)
    end, { L.ORD_F_ALTS, L.ORD_F_ALTS_TIP })
    B.altCheck:SetPoint("TOPLEFT", 10, -78)
    B.altCheck:SetShown(false)
    -- ab 0.191: Fertig bis (Abklingzeit) je Rezept, Vorgabe Jetzt
    B.tillLabel = UI.Text(rb, "label", L.ORD_F_TILL)
    B.tillLabel:SetPoint("TOPLEFT", 330, -86)
    local tillItems = {}
    for _, t in ipairs(ns.Orders.TILL) do tillItems[#tillItems + 1] = { t[1], B.TillName(t[1]) } end
    B.tillDrop = UI.Dropdown(rb, 110, tillItems, function()
        local o = B.OrderSel() and ns.Orders.Find(B.OrderSel())
        return o and ns.Orders.TillKey(o) or "now"
    end, function(key)
        local id = B.OrderSel()
        if id and not B.filling then mod:Call("Einkaufsliste", ns.Orders.SetTill, id, key) end
    end)
    B.tillDrop:SetPoint("LEFT", B.tillLabel, "RIGHT", 8, 0)
    if UI.SetTooltip then UI.SetTooltip(B.tillDrop, { L.ORD_F_TILL, L.ORD_F_TILL_TIP }) end
    B.tillLabel:SetShown(false); B.tillDrop:SetShown(false)

    -- Rechts unten: Einstellungen der gewaehlten Zeile (Gegenstand einer Liste oder Zutat eines Rezepts)
    local ib = UI.Panel(c, "left")
    ib:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", B.LEFT_W + 2, 0)
    ib:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)
    ib:SetHeight(B.BAR_H)
    B.itemBar = ib
    B.barHint = UI.Text(ib, "sub", "")
    B.barHint:SetPoint("TOPLEFT", 16, -14)
    B.barHint:SetWidth(480)
    -- Umbenennen (ab 0.140): Feld nur waehrend des Umbenennens, Eingabe speichert, Escape bricht ab
    B.nameBox = UI.Input(ib, 160)
    B.nameRow = UI.FormRow(ib, L.BUY_F_NAME, B.nameBox, B.FORM_X, -12)
    B.nameBox:SetScript("OnEnterPressed", function(self) B.FinishRename(self:GetText()) end)
    B.nameBox:SetScript("OnEscapePressed", function() B.FinishRename(nil) end)
    B.nameBox:SetScript("OnEditFocusLost", function(self) if B.renaming then B.FinishRename(self:GetText()) end end)
    B.ShowRename(false)
    -- Liste: Brauche mit Regler (ab 0.140 ohne Hoechstpreis, der kommt aus dem Einkaufen)
    B.wishBox = UI.Input(ib, 80, { numeric = true })
    B.wishRow = UI.FormRow(ib, L.BUY_F_WISH, B.wishBox, B.FORM_X, -16, L.BUY_F_WISH_SUB)
    B.wishBox:SetScript("OnEditFocusLost", function(self) B.SetWish(self:GetText() or "") end)
    -- ab 0.68 (H4, Konzept 6.6): Beobachtung mit Grenze nach oben ("verkaufen ab"), an der Stelle des Ziels
    B.upBox = UI.Input(ib, 80)
    B.upRow = UI.FormRow(ib, L.BUY_F_UP, B.upBox, B.FORM_X, -16, L.BUY_F_UP_SUB)
    B.upBox:SetScript("OnEditFocusLost", function(self)
        local cur = B.CurrentList()
        if B.filling or not cur or not cur.watch or not B.selected then return end
        ns.Watch.SetUp(B.selected.key, Gold(self:GetText()))
        B.Refresh()
    end)
    -- ab 0.136 (U4): Regler fuer Brauche statt Knopf Entfernen (Loeschen ueber das x in der Liste)
    B.wishSlider = UI.Slider(ib, 220, 1, B.WISH_MIN_MAX, 1, 1, function(v)
        if B.wishSync or not Num(v) then return end
        B.SetWish(v)
    end)
    B.wishSlider:SetPoint("TOPLEFT", 260, -26)
    UI.SetTooltip(B.wishSlider, { L.BUY_COL_WISH, L.BUY_WISH_TIP })
    -- ab 0.194: Selbst herstellen steht als Haken in der Liste der Zutaten, Beruf und Abklingzeit im Tooltip

    -- Vorrat aller Charaktere (nur mit Peon_Ledger)
    B.allChars = UI.Check(c, L.BUY_F_ALLCHARS, mod.db.keepAllChars == true, function(on)
        mod.db.keepAllChars = on
        mod:Call("Einkaufsliste", B.Refresh)
    end, { L.KEEP_ALL_CHARS, L.BUY_ALL_CHARS_HINT })
    -- ab 0.74 oben neben dem runden Bild (unten lag der Haken unter "Entfernen")
    B.allChars:SetPoint("TOPLEFT", c, "TOPLEFT", 66, 0)

    -- Rechts: Gegenstaende der Liste
    local right = UI.Panel(c, "list", true)
    right:SetPoint("TOPLEFT", lp, "TOPRIGHT", 2, 0)
    right:SetPoint("BOTTOMRIGHT", ib, "TOPRIGHT", 0, 2)
    B.panel = right   -- ab 0.189 ohne die Leiste Naechstes kaufen (0.185 bis 0.188)
    B.listPanel = right
    B.listTable = Adapt(UI.Table(right, {
        columns = {
            -- ab 0.136: erledigte Zeilen grau (bleiben stehen, bis man sie mit x loescht)
            { key = "name", title = L.COL_ITEM, sort = function(r) return W.Lower(r.name) end,
              color = function(r)
                  if r.done then return 0.5, 0.5, 0.5 end
                  return UI.QualityColor(r.quality or 1)
              end },
            -- ab 0.199: Brauche und Fehlt zusammen wie bei den Rezepten, das schafft Platz fuer den Knopf Kaufen
            { key = "need", title = L.BUY_COL_NEED, width = 76, align = "RIGHT",
              format = function(v, r)
                  if v == nil then return "–" end
                  local t = L.ORD_NEED_OF:format(v, r.wish or 0) .. ((Num(r.way) and r.way > 0) and "|cff66bbff+|r" or "")
                  return v == 0 and (GREY .. t .. "|r") or t
              end },
            { key = "limit", title = L.BUY_COL_LIMIT, width = 88, align = "RIGHT",
              format = function(v, r) return B.Dim(v and Money(v) or "–", r) end },
            { key = "best", title = L.BUY_COL_BEST, width = 116, align = "RIGHT",
              format = function(v, r)
                  if not v then return "–" end
                  if r.bestVendor then return "|cff66bbff" .. L.BUY_VENDOR_HINT .. "|r " .. Money(v) end
                  return B.Dim(Money(v), r, not r.live)
              end,
              sort = function(r) return r.best or math.huge end },
            -- ab 0.199: Knopf Kaufen oder Abfragen wie bei den Rezepten, gesperrt ausserhalb des Auktionshauses
            { key = "cell", title = "", width = 84, align = "CENTER", nosort = true,
              format = function(v) return v or "" end,
              button = function(r) if r and r.act and r.btn then return r.btn, AHOpen() end end,
              onButton = function(r) if r then B.clickKey = nil; mod:Call("Einkaufen", B.OrderAct, r) end end },
            { key = "del", title = "", width = 30, align = "CENTER", nosort = true,
              format = function() return B.DEL_ICON end },
        },
        sortKey = "name", icon = true, empty = L.BUY_LIST_EMPTY,
        -- ab 0.136: Klick waehlt, Klick auf x loescht, Doppelklick oeffnet das Einkaufen, Rechtsklick das Menue
        onClick = function(r, button) B.RowClick(r, button, right) end,
        onEnter = function(row, r) B.RowEnter(row, r) end,
    }))

    -- ab 0.192: Zutaten des gewaehlten Rezepts als Baum. Preis und Knopf getrennt, Status als Farbe des Preises,
    -- ohne Spalte Loeschen, Namen in Schrift 12 (Nach Rezept 3, Abschnitt 2)
    local op = UI.Panel(c, "list", true)
    op:SetPoint("TOPLEFT", rb, "BOTTOMLEFT", 0, -2)
    op:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)   -- ab 0.194 ohne Bereich Einstellungen darunter
    B.orderPanel = op
    B.orderList = Adapt(UI.Table(op, {
        columns = {
            { key = "name", title = L.ORD_COL_MATS, font = UI.FONT.text, nosort = true,
              color = function(r)
                  if r.done then return 0.5, 0.5, 0.5 end
                  return UI.QualityColor(r.quality or 1)
              end },
            -- ab 0.194 (KarloDerBaer 17.12.2026): Haken Selbst (herstellen) direkt in der Zeile (Kern-API 33)
            { key = "self", title = L.ORD_COL_SELF, width = 46, align = "CENTER", nosort = true,
              format = function() return "" end,
              check = function(r) return B.SelfCheck(r) end,
              onCheck = function(r, on) mod:Call("Einkaufsliste", B.SetSelf, r, on) end },
            -- ab 0.194: Brauche und Fehlt zusammen als "fehlt von gebraucht"
            { key = "need", title = L.BUY_COL_NEED, width = 72, align = "RIGHT", nosort = true,
              format = function(_, r) return B.NeedText(r) end },
            { key = "priceText", title = L.ORD_COL_PRICE, width = 98, align = "RIGHT", nosort = true,
              format = function(v) return v or "" end },
            { key = "best", title = "", width = 92, align = "CENTER", nosort = true,
              format = function() return "" end,
              -- ab 0.191 (Kern-API 32): echter Knopf, gesperrt ausserhalb des Auktionshauses
              button = function(r) if r and r.kind and r.act and r.btn then return r.btn, AHOpen() end end,
              onButton = function(r) if r then B.clickKey = nil; mod:Call("Einkaufen", B.OrderAct, r) end end },
        },
        sortKey = "pos", icon = true, empty = L.ORD_NO_MATS,
        rowBg = function(r)   -- ab 0.191: Zwischenprodukte leicht gruen, ab 0.194 jede zweite Gruppe hinterlegt
            if r and r.how == "craft" then return 0.4, 0.9, 0.4, 0.07 end
            if r and r.group and r.group % 2 == 0 then return 1, 1, 1, 0.045 end
            return nil
        end,
        rowLine = function(r) return r and r.groupTop == true end,   -- ab 0.194: Trennstrich vor jeder Zutat des Rezepts
        onClick = function(r, button) B.RowClick(r, button, op) end,
        onEnter = function(row, r) B.RowEnter(row, r) end,
    }))
    B.itemList = B.listTable

    B.Refresh()
end

-- Klick in eine Zeile rechts: waehlt, x loescht, Knopf kauft, Plus oder Minus klappt, Doppelklick oeffnet das
-- Einkaufen, Rechtsklick das Menue des Gegenstands
function B.RowClick(r, button, owner)
    if not r then return end
    if r.kind == "note" then   -- ab 0.195: Zeile Kauf guenstiger klappt bei jedem Klick
        if button ~= "RightButton" then B.clickKey = nil; mod:Call("Einkaufsliste", B.ToggleFold, r) end
        return
    end
    if button == "RightButton" then ns.Go.Menu(r, owner or B.panel); return end
    if not B.OrdersOn() and B.OverDelete() then B.clickKey = nil; mod:Call("Einkaufsliste", B.DeleteRow, r); return end
    if r.act and B.OverColumn(B.BUY_COL) then B.clickKey = nil; mod:Call("Einkaufen", B.OrderAct, r); return end   -- ab 0.185, 0.189
    if r.how == "craft" and r.path and B.OverFoldAt(r.depth) then B.clickKey = nil; mod:Call("Einkaufsliste", B.ToggleFold, r); return end   -- ab 0.191
    local now = GetTime and GetTime() or 0
    if B.clickKey == r.key and B.clickOrder == r.order and now - (B.clickT or 0) <= (ns.Go.DOUBLE or 0.4) then
        B.clickKey = nil
        mod:Call("Sprung", B.ToShop, r)
        return
    end
    B.clickKey, B.clickT, B.clickOrder = r.key, now, r.order
    mod:Call("Einkaufen", B.Select, r)
end

function B.RowEnter(row, r)
    if not r then return end
    if r.kind == "note" then
        if GameTooltip then
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            GameTooltip:SetText(L.ORD_NOTE_CHEAPER, 1, 0.82, 0)
            GameTooltip:AddLine(r.fold and L.ORD_NOTE_TIP_CLOSED or L.ORD_NOTE_TIP_OPEN, 1, 1, 1, true)
            GameTooltip:Show()
        end
        return
    end
    if not B.OrdersOn() and B.OverDelete() and GameTooltip then
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.BUY_DEL_TIP, 1, 0.82, 0)
        GameTooltip:Show()
        return
    end
    B.RowTooltip(row, r)
end

-- ab 0.192: Tooltip eines Rezepts in der linken Liste
function B.RecipeTooltip(row, r)
    W.ShowItemTooltip(row, r.key, function(GT)
        GT:AddLine(L.ORD_TIP_HEAD:format(r.wish or 0), 1, 0.82, 0, true)
        if r.fin then GT:AddLine(L.ORD_TIP_FIN, 0.7, 0.7, 0.7, true)
        elseif r.zero then GT:AddLine(L.ORD_TIP_ZERO, 1, 0.6, 0.2, true)
        elseif r.done then GT:AddLine(L.ORD_TIP_READY, 0.4, 0.9, 0.4, true)
        else GT:AddLine(L.ORD_TIP_OPEN:format(r.open or 0), 0.85, 0.85, 0.85, true) end
        GT:AddLine(L.ORD_TIP_RDEL, 0.6, 0.6, 0.6, true)
    end)
end

-- ab 0.192: Rechtsklick auf ein Rezept: Loeschen (mit Rueckfrage)
function B.RecipeMenu(r, owner)
    local mu = rawget(_G, "MenuUtil")
    if not (r and mu and mu.CreateContextMenu) then return false end
    mu.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(r.name or "")
        root:CreateButton(L.BUY_MENU_DELETE, function() mod:Call("Einkaufsliste", B.AskDeleteOrder, r.order) end)
    end)
    return true
end

function B.AskDeleteOrder(id)
    local o = ns.Orders.Find(id)
    if not o then return false end
    Peon.UI.Confirm(L.ORD_DELETE_ASK:format(o.name or ""), L.BUY_DELETE, CANCEL or "Cancel", function()
        mod:Call("Einkaufsliste", B.DeleteOrder, id)
    end)
    return true
end

function B.DeleteOrder(id)
    if B.selected and B.selected.order == id then B.selected = nil end
    if mod.char.orderSel == id then mod.char.orderSel = nil end
    ns.Orders.Remove(id)
    B.Refresh()
end

function B.Init()
    mod:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED", function(_, itemID) OnResults(true, itemID) end)
    mod:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED", function(_, itemKey) OnResults(false, itemKey) end)
    pcall(mod.RegisterEvent, mod, "COMMODITY_SEARCH_RESULTS_ADDED", function(_, itemID) OnResults(true, itemID) end)
    pcall(mod.RegisterEvent, mod, "ITEM_SEARCH_RESULTS_ADDED", function(_, itemKey) OnResults(false, itemKey) end)
    mod:RegisterEvent("COMMODITY_PRICE_UPDATED", function(_, unit, total) B.OnPriceUpdated(unit, total) end)
    mod:RegisterEvent("COMMODITY_PURCHASE_SUCCEEDED", function() B.OnBought(true) end)
    mod:RegisterEvent("COMMODITY_PURCHASE_FAILED", function() B.OnBought(false) end)
    mod:RegisterEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", function() B.OnBought(true) end)
    -- ab 0.136 (U4): jeder Kauf zaehlt sofort in den Einkaufslisten
    B.HookPurchases()
    mod:RegisterEvent("COMMODITY_PURCHASE_SUCCEEDED", function() mod:Call("Einkaufsliste", B.OnPurchaseEvent, "commodity") end)
    mod:RegisterEvent("COMMODITY_PURCHASE_FAILED", function() B.OnPurchaseEvent("failed") end)
    mod:RegisterEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", function(_, auctionID) mod:Call("Einkaufsliste", B.OnPurchaseEvent, "item", auctionID) end)
    mod:RegisterEvent("AUCTION_HOUSE_SHOW", function() B.HookPurchases() end)
    -- ab 0.197: "unterwegs" abbauen, sobald die Ware in Taschen oder Bank liegt oder der Briefkasten zeigt, dass nichts kommt
    pcall(mod.RegisterEvent, mod, "BAG_UPDATE_DELAYED", function() mod:Call("Einkaufsliste", B.OnStockChanged) end)
    pcall(mod.RegisterEvent, mod, "MAIL_INBOX_UPDATE", function() mod:Call("Einkaufsliste", B.OnStockChanged, B.MailCounts()) end)
    mod:RegisterEvent("AUCTION_HOUSE_CLOSED", function()
        B.run, B.pending, B.buying, B.keyJob = nil, nil, nil, nil
        B.nextScan = 0   -- ab 0.190: beim naechsten Besuch sofort abfragen
    end)
    -- ab 0.28: Suchschluessel der Varianten aus jedem Suchergebnis lernen (auch beim Stoebern im Blizzard-Fenster)
    mod:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED", function(_, itemKey) mod:Call("Schluessel", B.LearnFromResults, itemKey) end)
    pcall(mod.RegisterEvent, mod, "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function() B.OnBrowseResults() end)
    pcall(mod.RegisterEvent, mod, "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function() B.OnBrowseResults() end)
    mod:On("SCAN_DONE", function()
        if B.Shown() then B.Refresh() else mod:Call("Einkaufsliste", B.UpdateBadge) end
    end)
end

W.pages.buy = {
    build = B.Build,
    refresh = B.Refresh,
}
