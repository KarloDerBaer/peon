-- Peon_Broker - Buyout.lua
-- Stufe 2, H1 (ab 0.65, Konzept Peon_Broker_Neuaufbau.md, Abschnitt 6.1): Radar-Art "Aufkauf".
-- Vorgehen von KarloDerBaer: Massenware bis zu einer Preisstufe aufkaufen und zum Preis der naechsten Stufe wieder
-- einstellen. Bei gleichem Preis verkauft das Spiel die zuletzt eingestellte Ware zuerst, wer genau zum Preis der
-- naechsten Stufe einstellt, steht also vorn.
--
-- Fuer jede Stelle zwischen zwei Preisstufen: Kauf aller Stueck darunter (Menge, Einsatz), Zielpreis = Preis der
-- naechsten Stufe, Gewinn = Menge x Zielpreis nach Anteil des Hauses minus Einsatz. Eine Stelle zaehlt, wenn
--   1. aufkaufbar: Einsatz hoechstens Gold minus Goldreserve (radarReserve)
--   2. Gewinn mindestens dealMinMarket (Silber, Vorgabe 50s)
--   3. schnell wieder verkauft: Menge / Absatz je Stunde hoechstens buyoutHours (Vorgabe 2 Std.), ab 0.178 buyoutMinutes
--      (Vorgabe 10 Min., Obsidian KarloDerBaer 02.12.2026). Die eigene Ware steht zum Zielpreis als neueste vorn
--      (das Spiel verkauft bei gleichem Preis die zuletzt eingestellte zuerst), also zaehlt nur die eigene Menge.
--   4. kein anhaltender Trend nach unten (D.Band: aktueller und vorheriger Median unter dem ueblichen Bereich)
-- Je Gegenstand zaehlt die Stelle mit dem hoechsten Gewinn. Einen Mindestsprung in Prozent gibt es nicht, der
-- uebliche Bereich filtert nicht. Nur Massenware (Einzelgegenstaende haben keine Preisstufen in diesem Sinn).
--
-- Risiko als Ampel aus Punkten (Startwerte, Entscheidungen 12.11.2026, mit echten Daten nachzuschaerfen):
--   Verkaufsdauer ueber 75 % der Grenze                        +1
--   viel Ware knapp ueber dem Ziel (bis 5 %), mehr als der
--     Absatz in der hoechsten Verkaufsdauer                    +1
--   duenne naechste Stufe (unter 5 Stueck oder unter 10 % meiner Menge)  +1
--   Einsatz mehr als die Haelfte des verfuegbaren Golds         +1
--   Stand aelter als 30 Min. +1, aelter als 2 Std. +2
--   wenig Absatzdaten (Sicherheit rot) oder kein ueblicher Bereich  +1
--   0 Punkte gruen, 1 bis 2 gelb, ab 3 rot

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local B = {}
ns.Buyout = B

B.RISK_HOURS_PART = 0.75
B.RISK_NEAR_PCT   = 0.05
B.RISK_THIN_MIN   = 5
B.RISK_THIN_PART  = 0.10
B.RISK_GOLD_PART  = 0.5
B.RISK_OLD        = 1800
B.RISK_VERY_OLD   = 7200
B.RISK_MID, B.RISK_HIGH = 1, 3

function B.MaxHours()
    local m = tonumber(mod.db.buyoutMinutes)
    if m and m > 0 then return m / 60 end
    return 10 / 60
end
function B.MinGain() return (tonumber(mod.db.dealMinMarket) or 50) * 100 end

-- ab 0.71 (KarloDerBaer, 12.11.2026): Aufkauf nur fuer echte Massenware, weil nur dort der Preis gut abzuschaetzen
-- ist. Einzelne oder wenig angebotene Gegenstaende gehoeren spaeter zur Art "Spekulation".
function B.MinQty() return tonumber(mod.db.buyoutMinQty) or 200 end
function B.MinLevels() return tonumber(mod.db.buyoutMinLevels) or 5 end
function B.MinSales() return tonumber(mod.db.buyoutMinSales) or 50 end
-- ab 0.79 (KarloDerBaer 12.11.2026): Ziel hoechstens so viel Prozent ueber der oberen Grenze des ueblichen Bereichs
function B.TargetPct() return (tonumber(mod.db.buyoutTargetPct) or 20) / 100 end

-- Schnelle Vorauswahl beim Laden aus der Datenbank: Massenware mit genug Preisstufen und Menge im Angebot
function B.Candidate(e, key)
    if type(e) ~= "table" or type(e.lv) ~= "string" or not e.lv:find(";", 1, true) then return false end
    if not ns.Data.IsCommodity(key) then return false end
    local _, seps = e.lv:gsub(";", "")
    if seps + 1 < math.min(B.MinLevels(), 12) then return false end
    if type(e.q) == "number" and e.q < B.MinQty() then return false end
    return true
end

-- Absatz und Trend eines Gegenstands (teuer): { sales, perHour, band }. Ab 0.69 je Gegenstand B.CTX_TIME Sekunden
-- gemerkt. Vorher rechnete jede Antwort im Fokus (alle paar Sekunden) den ganzen Verlauf neu.
B.CTX_TIME = 300
B.ctx = {}
function B.Context(e, key)
    local now = GetTime and GetTime() or time()
    local c = key ~= nil and B.ctx[key]
    if c and now - c.t < B.CTX_TIME then return c.ctx end
    if e == nil and key ~= nil then e = ns.Data.Lookup(key) end
    local sales = ns.Sales and ns.Sales.Stats(e, nil, key) or nil
    local band = type(e) == "table" and ns.Data.Band(e, e.md, e.pmd, nil, key) or nil
    local ctx = { sales = sales, perHour = sales and tonumber(sales.perHour) or 0, band = band }
    if key ~= nil then B.ctx[key] = { t = now, ctx = ctx } end
    return ctx
end

-- Beste Stelle fuer einen Aufkauf. rows = Preisstufen { price, qty, own } (Scan oder live), budget = Gold, das
-- ausgegeben werden darf (nil = unbekannt, dann ohne Grenze), commodity = Warenart (nil = aus der Datenbank),
-- ctx = B.Context (optional). Rueckgabe: Chance oder nil, Grund ("item", "levels", "mass", "band", "gain", "gold", "sales",
-- "trend", "slow")
function B.Find(e, rows, key, budget, commodity, ctx)
    local D = ns.Data
    if commodity == false or (commodity == nil and not D.IsCommodity(key)) then return nil, "item" end
    local lv = D.Available(rows)
    if #lv < 2 then return nil, "levels" end
    -- ab 0.71: genug Menge im Angebot und genug Preisstufen (Massenware). Gespeichert sind hoechstens 12 Stufen.
    local total = 0
    for _, l in ipairs(lv) do total = total + l.qty end
    if type(e) == "table" and type(e.q) == "number" and e.q > total then total = e.q end   -- Scan: alle Stueck, nicht nur 12 Stufen
    if total < B.MinQty() or #lv < math.min(B.MinLevels(), 12) then return nil, "mass" end
    -- ab 0.79: ueblicher Bereich ist Pflicht. Kaufen bis nie ueber seiner oberen Grenze, das Ziel hoechstens
    -- B.TargetPct darueber. Vorher rechnete der Aufkauf gegen einzelne ueberteuerte Angebote (Ziel 1s 8c bei ueblich
    -- 7c bis 10c, 687 Stueck samt der Stufen zu 40c bis 1s 5c).
    ctx = ctx or B.Context(e, key)
    local band = ctx.band
    if type(band) ~= "table" or type(band.high) ~= "number" or band.high <= 0 then return nil, "band" end
    local maxBuy, maxTarget = band.high, band.high * (1 + B.TargetPct())
    local cut, minGain = D.Cut(), B.MinGain()
    local cands, qty, cost, poor = {}, 0, 0, false
    for i = 1, #lv - 1 do
        if lv[i].price > maxBuy then break end                    -- ueberteuert: nicht mitkaufen
        if lv[i + 1].price > maxTarget then break end             -- Ziel waere ueberteuert, weiter oben nur noch teurer
        qty, cost = qty + lv[i].qty, cost + lv[i].qty * lv[i].price
        if budget and cost > budget then poor = true; break end   -- teurer wird es nur noch
        local target = lv[i + 1].price
        local gain = math.floor(qty * target * (1 - cut) - cost)
        if gain >= minGain then cands[#cands + 1] = { i = i, qty = qty, cost = cost, target = target, gain = gain } end
    end
    if #cands == 0 then return nil, poor and "gold" or "gain" end
    if not ctx.perHour or ctx.perHour <= 0 then return nil, "sales" end
    if ctx.perHour * 24 < B.MinSales() then return nil, "mass" end   -- ab 0.71: zu wenig Absatz je Tag
    if ctx.band and ctx.band.trend == "down" then return nil, "trend" end
    local maxH, best = B.MaxHours(), nil
    for _, c in ipairs(cands) do
        c.hours = c.qty / ctx.perHour
        if c.hours <= maxH and (not best or c.gain > best.gain) then best = c end
    end
    if not best then return nil, "slow" end
    local near = 0
    for j = best.i + 1, #lv do
        if lv[j].price <= best.target * (1 + B.RISK_NEAR_PCT) then near = near + lv[j].qty end
    end
    return {
        kind = "buyout", gain = best.gain, qty = best.qty, cost = best.cost, offer = lv[1].price,
        limit = lv[best.i].price, ref = best.target, net = best.target * (1 - cut), hours = best.hours,
        perHour = ctx.perHour, sales = ctx.sales, band = ctx.band, nextQty = lv[best.i + 1].qty, nearQty = near,
        level = best.i, unitGain = best.gain / best.qty,
    }
end

-- Chance mit neuem Gold neu rechnen (Preisstufen, Absatz und Trend bleiben). Rueckgabe: true = gilt noch
function B.Refit(d, budget)
    local nd = B.Find(ns.Data.Lookup(d.key), d.rows, d.key, budget, d.commodity, { sales = d.sales, perHour = d.perHour, band = d.band })
    if not nd then return false end
    for _, k in ipairs({ "gain", "qty", "cost", "offer", "limit", "ref", "net", "hours", "nextQty", "nearQty", "level", "unitGain" }) do
        d[k] = nd[k]
    end
    return true
end

-- Risiko einer Aufkauf-Chance: "low", "mid" oder "high", Gruende (Texte), Punkte
-- age = Sekunden seit dem Stand der Preisstufen, budget = Gold, das ausgegeben werden darf
function B.Risk(d, age, budget)
    local pts, why = 0, {}
    local function Add(n, text) pts = pts + n; why[#why + 1] = text end
    local maxH = B.MaxHours()
    if d.hours and d.hours > maxH * B.RISK_HOURS_PART then Add(1, L.RISK_W_SLOW) end
    if d.perHour and d.nearQty and d.nearQty > d.perHour * maxH then Add(1, L.RISK_W_NEAR) end
    if d.nextQty and (d.nextQty < B.RISK_THIN_MIN or d.nextQty < (d.qty or 0) * B.RISK_THIN_PART) then Add(1, L.RISK_W_THIN) end
    if budget and budget > 0 and (d.cost or 0) > budget * B.RISK_GOLD_PART then Add(1, L.RISK_W_GOLD) end
    if age and age > B.RISK_VERY_OLD then Add(2, L.RISK_W_OLD)
    elseif age and age > B.RISK_OLD then Add(1, L.RISK_W_OLD) end
    if not d.sales or (d.sales.level or 1) < 2 or not d.band then Add(1, L.RISK_W_DATA) end
    local level = (pts >= B.RISK_HIGH and "high") or (pts >= B.RISK_MID and "mid") or "low"
    return level, why, pts
end

-- "etwa 40 Min.", "etwa 2 Std."
function B.HoursText(h)
    if type(h) ~= "number" or h ~= h or h == math.huge then return "?" end
    if h < 1 then return L.BUYOUT_MIN:format(math.max(1, math.floor(h * 60 + 0.5))) end
    local t = tostring(math.floor(h * 10 + 0.5) / 10):gsub("%.", L.DEC_SEP or ".")
    return L.BUYOUT_HOURS:format(t)
end
