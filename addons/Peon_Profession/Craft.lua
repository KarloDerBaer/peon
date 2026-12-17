-- Peon_Profession - Craft.lua
-- Kosten und Gewinn im Berufsfenster. Ab Peon_Profession 0.2.0 hier, vorher Peon_Broker Craft.lua (0.24 bis 0.94),
-- umgezogen auf Wunsch von KarloDerBaer (Konzept Peon_Profession_Konzept.md Abschnitt 8). Abgestimmt mit KarloDerBaer
-- 03.10.2026 (Box und Tooltip) und 08.11.2026 (Block unter den Reagenzien, Gewinn in der Rezeptliste).
--   Materialkosten = Summe (Kaufpreis je Stueck x Menge) bzw. Kosten laut Peon_Ledger fuer den Vorrat.
--   Wert          = Zeile 1 des Broker-Tooltips fuer das Ergebnis (broker:ItemValue).
--   Gewinn        = Wert - Materialkosten.
-- Preise kommen von Peon_Broker (BuyPrice, AhPrice, ItemValue), ohne Broker bleibt der Block leer. Die erlernten
-- Rezepte liest Measure.lua (mod.db.known). Ab 0.2.0 neu: das beste Rezept bekommt in der Rezeptliste eine
-- Goldmuenze vor dem Gewinn (statt des goldenen Strichs). Den gruenen Pfeil am Rezept des Guides gibt es ab 0.12.0
-- mit den Guides nicht mehr.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local C = {}
ns.Craft = C

local GREY, ORANGE, GREEN, RED = "|cff999999", "|cffff9933", "|cff60e060", "|cffff4040"
local function Money(v) return ns.Money(v) end
local function Num(v) return type(v) == "number" and not Peon.IsSecret(v) end
local function TS() return rawget(_G, "C_TradeSkillUI") end

C.TOP = 5   -- so viele beste Rezepte in der Box

function C.Broker() return ns.Prices and ns.Prices.Broker() end

-- Ab 0.8.1: Zwischenspeicher fuer eine Rechnung (C.Compute). Dasselbe Material steckt in vielen Rezepten (echte Daten
-- Ingenieurskunst: 218 Materialzeilen, 82 verschiedene), jede Abfrage geht an Broker oder Ledger. Ausserhalb einer
-- Rechnung ist C.memo nil, dann wird wie bisher jedes Mal gefragt.
local function Memo(kind, key, fn, ...)
    local mm = C.memo
    if not mm or key == nil then return fn(...) end
    local t = mm[kind]
    if not t then t = {}; mm[kind] = t end
    local hit = t[key]
    if not hit then hit = { fn(...) }; t[key] = hit end
    return unpack(hit, 1, 6)   -- hoechstens 6 Werte (C.BuyPrice)
end

-- Rezept aus mod.db.known (flache Liste m = { id, q, ... }) -> { r, name, n, m = { [itemID] = Stueck }, o = Reihenfolge }
function C.FromKnown(id, k)
    if type(k) ~= "table" or type(k.m) ~= "table" or not k.out then return nil end
    local m, o = {}, {}
    for i = 1, #k.m - 1, 2 do
        local rid, q = k.m[i], k.m[i + 1]
        if Num(rid) and Num(q) then
            if not m[rid] then o[#o + 1] = rid end
            m[rid] = (m[rid] or 0) + q
        end
    end
    if not next(m) then return nil end
    return { r = id, name = k.name, n = k.n or 1, m = m, o = o, out = k.out }
end

-- Alle erlernten Rezepte des Charakters, je Ergebnis-Gegenstand (zwischengespeichert bis zum naechsten Lesen)
function C.List()
    if C.list then return C.list end
    local list = {}
    for _, recs in pairs(type(mod.db.known) == "table" and mod.db.known or {}) do
        if type(recs) == "table" then
            for id, k in pairs(recs) do
                local r = C.FromKnown(id, k)
                if r then list[r.out] = r end
            end
        end
    end
    C.list = list
    return list
end

-- Ein Rezept direkt aus dem Spiel lesen (gewaehltes Rezept im Fenster)
function C.ReadRecipe(id)
    if not (ns.Measure and Num(id)) then return nil end
    local k = ns.Measure.ReadRecipe(id)
    return C.FromKnown(id, k)
end

-- Erlernte Rezepte des offenen Berufs lesen (Measure.lua merkt sie je Charakter) und fuer die Liste vorbereiten
function C.ReadAll()
    C.readAt = GetTime and GetTime() or 0
    C.needRead = false
    -- ab 0.8.1: hat Measure denselben Beruf gerade gelesen (eigenes Ereignis, kurz vorher), nicht noch einmal lesen.
    -- Jedes Lesen fragt das Spiel fuer alle Rezepte des Berufs ab.
    local M = ns.Measure
    if M then
        local key = M.OpenProfession()
        if not (key ~= nil and M.key == key and M.readAt and C.readAt - M.readAt < C.READ_GAP) then M.ReadAll() end
    end
    C.list = nil
    C.open, C.byRecipe, C.known = {}, {}, {}
    local ts = TS()
    if ts and ts.GetAllRecipeIDs then
        local ok, ids = pcall(ts.GetAllRecipeIDs)
        if ok and type(ids) == "table" then for _, id in ipairs(ids) do if Num(id) then C.known[id] = true end end end
    end
    local key = ns.Measure and ns.Measure.OpenProfession()
    local n = 0
    for id, k in pairs(key and type(mod.db.known[key]) == "table" and mod.db.known[key] or {}) do
        if k.out and type(k.m) == "table" then
            C.open[#C.open + 1] = k.out
            C.byRecipe[id] = k.out
            n = n + 1
        end
    end
    table.sort(C.open)
    mod:Dbg("Berufsfenster: " .. n .. " Rezepte mit Material")
    return n
end

-- Guenstigstes Angebot je Stueck im Heimatmarkt (Broker), nil = unbekannt
function C.UnitCost(id)
    local b = C.Broker()
    if not (b and b.AhPrice) then return nil end
    local ok, p = pcall(b.AhPrice, b, id)
    if ok and Num(p) then return p end
    return nil
end

-- Wert des Ergebnisses (Zeile 1 des Broker-Tooltips) fuer count Stueck
function C.ItemValueNow(id, count)
    local b = C.Broker()
    if not (b and b.ItemValue) then return nil end
    local ok, v = pcall(b.ItemValue, b, id, count)
    if ok and Num(v) then return v end
    return nil
end
function C.ItemValue(id, count)
    return Memo("value", id ~= nil and (tostring(id) .. ":" .. tostring(count)) or nil, C.ItemValueNow, id, count)
end

-- Rechnung fuer ein Rezept: { cost, missing (Anzahl Materialien ohne Preis), value, profit, n }
function C.Calc(rec, outID)
    if type(rec) ~= "table" or type(rec.m) ~= "table" then return nil end
    local cost, missing = 0, 0
    for id, q in pairs(rec.m) do
        local u = C.BuyPrice(id)
        if u then cost = cost + u * q else missing = missing + 1 end
    end
    local n = rec.n or 1
    local value = C.ItemValue(outID, math.max(1, math.floor(n + 0.5)))
    local profit = (value and missing == 0) and (value - cost) or nil
    return { cost = cost, missing = missing, value = value, profit = profit, n = n }
end

function C.ProfitText(c)
    if not c then return "" end
    if not c.profit then return GREY .. L.CRAFT_UNKNOWN .. "|r" end
    if c.profit > 0 then return GREEN .. "+" .. Money(c.profit) .. "|r" end
    if c.profit < 0 then return RED .. "-" .. Money(-c.profit) .. "|r" end
    return Money(0)
end

-- Text fuer den Broker-Tooltip (mit Umschalt): "Material 1g 20s · Gewinn +35s", nil ohne erlerntes Rezept
function C.TooltipText(id)
    if not Num(id) then return nil end
    local rec = C.List()[id]
    if not rec then return nil end
    local c = C.Calc(rec, id)
    if not c then return nil end
    local mat = Money(c.cost) .. (c.missing > 0 and (GREY .. " " .. L.CRAFT_MISSING:format(c.missing) .. "|r") or "")
    return L.CRAFT_TT:format(mat, C.ProfitText(c))
end


---------------------------------------------------------------------------
-- Box am Berufsfenster
---------------------------------------------------------------------------
-- Fenster des Berufs (Forever: modern wie Retail oder Classic-Rahmen)
function C.Frame()
    for _, name in ipairs({ "ProfessionsFrame", "TradeSkillFrame" }) do
        local f = rawget(_G, name)
        if type(f) == "table" and f.IsShown and f:IsShown() then return f end
    end
    return nil
end

-- Gewaehltes Rezept, soweit erkennbar
function C.SelectedRecipe()
    if C.selected then return C.selected end
    local f = rawget(_G, "ProfessionsFrame")
    local page = type(f) == "table" and rawget(f, "CraftingPage")
    local form = type(page) == "table" and rawget(page, "SchematicForm")
    if type(form) == "table" and form.GetRecipeInfo then
        local ok, info = pcall(form.GetRecipeInfo, form)
        if ok and type(info) == "table" and Num(info.recipeID) then return info.recipeID end
    end
    return nil
end

function C.Lines()
    local lines = {}
    local list = C.List(false) or {}
    local sel = C.SelectedRecipe()
    if sel then
        local rec = C.ReadRecipe(sel)
        if rec then
            local c = C.Calc(rec, rec.out)
            local name = ns.ItemName(rec.out) or rec.name or tostring(rec.out)
            lines[#lines + 1] = "|cffffffff" .. name .. (rec.n > 1 and (" ×" .. rec.n) or "") .. "|r"
            for id, q in pairs(rec.m) do
                local u = C.UnitCost(id)
                local mn = ns.ItemName(id) or ("#" .. id)
                lines[#lines + 1] = GREY .. "  " .. q .. "× " .. mn .. ": |r" .. (u and Money(u * q) or (ORANGE .. "?|r"))
            end
            lines[#lines + 1] = L.CRAFT_COST .. " " .. Money(c.cost) .. (c.missing > 0 and (ORANGE .. " " .. L.CRAFT_MISSING:format(c.missing) .. "|r") or "")
            lines[#lines + 1] = L.CRAFT_VALUE .. " " .. (c.value and Money(c.value) or (GREY .. "?|r"))
            lines[#lines + 1] = L.CRAFT_PROFIT .. " " .. C.ProfitText(c)
            if c.profit then
                lines[#lines + 1] = c.profit > 0 and (GREEN .. L.CRAFT_WORTH .. "|r") or (ORANGE .. L.CRAFT_NOT_WORTH .. "|r")
            end
            lines[#lines + 1] = " "
        end
    end
    -- beste Rezepte des offenen Berufs
    local best = {}
    for _, out in ipairs(C.open or {}) do
        local rec = list[out]
        local c = rec and C.Calc(rec, out)
        if c and c.profit and c.profit > 0 then best[#best + 1] = { out = out, rec = rec, c = c } end
    end
    table.sort(best, function(a, b) return a.c.profit > b.c.profit end)
    lines[#lines + 1] = "|cffffd100" .. L.CRAFT_BEST .. "|r"
    if #best == 0 then lines[#lines + 1] = GREY .. L.CRAFT_BEST_NONE .. "|r" end
    for i = 1, math.min(C.TOP, #best) do
        local b = best[i]
        lines[#lines + 1] = (ns.ItemName(b.out) or b.rec.name or tostring(b.out)) .. "  " .. C.ProfitText(b.c)
    end
    return lines
end

function C.CreateBox()
    if C.box then return C.box end
    local b = CreateFrame("Frame", "PeonProfessionCraftBox", UIParent, "BackdropTemplate")
    b:SetSize(230, 260)
    b:SetFrameStrata("HIGH")
    if b.SetBackdrop then
        b:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                        tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
        if b.SetBackdropColor then b:SetBackdropColor(0, 0, 0, 0.85) end
    end
    local title = b:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", 10, -8)
    title:SetText(("|c%sPeon|r %s"):format(Peon.COLOR, L.CRAFT_TITLE))
    local text = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", 10, -28)
    text:SetPoint("RIGHT", -10, 0)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    b.text = text
    b:Hide()
    C.box = b
    return b
end

-- Abstand rechts vom Berufsfenster (ab 0.25.2): Forever haengt rechts eine Leiste mit Berufs-Symbolen an das Fenster.
-- Die Box rueckt hinter alles, was rechts am Fenster klebt (sichtbare Rahmen, die links an der Fensterkante beginnen
-- und hoechstens C.SIDE_MAX breit sind); sonst C.SIDE_GAP.
C.SIDE_GAP, C.SIDE_MAX = 4, 140
-- Lage eines Rahmens in Bildschirm-Punkten (Massstab eingerechnet) oder nil
local function Rect(fr)
    if type(fr) ~= "table" or not fr.GetLeft then return nil end
    local ok, l, r, t, b, sc = pcall(function()
        return fr:GetLeft(), fr:GetRight(), fr:GetTop(), fr:GetBottom(), fr.GetEffectiveScale and fr:GetEffectiveScale() or 1
    end)
    if not ok or type(l) ~= "number" or type(r) ~= "number" or type(t) ~= "number" or type(b) ~= "number" or type(sc) ~= "number" then return nil end
    return l * sc, r * sc, t * sc, b * sc, sc
end

local function Visible(fr)
    local fn = fr.IsVisible or fr.IsShown
    if not fn then return false end
    local ok, v = pcall(fn, fr)
    return ok and v and true or false
end

function C.SideOffset(f)
    local fl, right, top, bottom, fsc = Rect(f)
    if not fl then return C.SIDE_GAP end
    local best = right
    local function Check(k)
        if k == C.box or not Visible(k) then return end
        local l, r, t, b, sc = Rect(k)
        if not l then return end
        local max = C.SIDE_MAX * sc
        if l >= right - 30 * fsc and l <= right + 20 * fsc and r > right and r - l <= max and t <= top + 10 * fsc and b >= bottom - 10 * fsc then
            if r > best then best = r end
        end
    end
    -- GetChildren direkt aufrufen, NIE ueber pcall: pcall mit sehr vielen Rueckgabewerten
    -- (UIParent hat Hunderte Kinder) laesst WoW abstuerzen (Assertion "L->top < L->ci->top",
    -- Broker 0.28.0 beim Oeffnen des Berufsfensters). Fehler faengt mod:Call um C.Update ab.
    local function Scan(parent, depth)
        if type(parent) ~= "table" or type(parent.GetChildren) ~= "function" then return end
        local kids = { parent:GetChildren() }
        for i = 1, #kids do
            Check(kids[i])
            if depth > 1 then Scan(kids[i], depth - 1) end
        end
    end
    Scan(f, 2)
    if UIParent then Scan(UIParent, 1) end
    if best <= right then return C.SIDE_GAP end
    local bsc = (C.box and C.box.GetEffectiveScale and C.box:GetEffectiveScale()) or (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
    -- Versatz gilt im Massstab der Box; Ankerpunkt ist die rechte Kante des Fensters
    return math.floor((best - right) / bsc + C.SIDE_GAP + 0.5)
end

-- Rueckfall: Box rechts neben dem Fenster (bis 0.38 die einzige Anzeige)
function C.UpdateBox()
    local f = C.Frame()
    if not f then if C.box then C.box:Hide() end return end
    local b = C.CreateBox()
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", f, "TOPRIGHT", C.SideOffset(f), 0)
    local lines = C.Lines()
    b.text:SetText(table.concat(lines, "\n"))
    b:SetHeight(40 + #lines * 13)
    b:Show()
end

-- Block unter den Reagenzien, sonst die Box
function C.Update()
    if C.UpdateBlock() then
        if C.box then C.box:Hide() end
        return
    end
    C.UpdateBox()
end

function C.OnShow()
    C.selected = nil
    C.back = nil
    C.asked = nil
    mod:Call("Berufe", C.ReadAll)
    C.dirty = true
    local function Start()
        mod:Call("Berufe", C.Driver)
        mod:Call("Berufe", C.Tick)
    end
    if C_Timer then C_Timer.After(0.3, Start) else Start() end
end

-- Rezepte neu lesen, sobald es geht. Das Ereignis kommt oft hintereinander: hoechstens alle
-- C.READ_GAP Sek. lesen, das letzte aber nie verschlucken (0.39, vorher fehlte die Liste bis zu einer Minute)
C.READ_GAP = 0.5
function C.ReadSoon()
    C.needRead = true
    C.dirty = true
    mod:Call("Berufe", C.Driver)
    if C.driver then return end   -- der Takt liest nach
    -- ohne Takt (altes Fenster): selbst nachlesen
    local function Read()
        C.timerOn = false
        if not C.needRead or not C.Frame() then return end
        C.needRead = false
        mod:Call("Berufe", C.ReadAll)
        C.Update()
    end
    if not C_Timer then return Read() end
    if C.timerOn then return end
    C.timerOn = true
    C_Timer.After(C.READ_GAP, Read)
end

function C.OnSelect(recipeID)
    if Num(recipeID) then C.selected = recipeID end
    mod:Call("Berufe", C.Update)
end

-- Ab 0.17.0 (Wunsch KarloDerBaer): Rezept des offenen Berufs, das den Gegenstand herstellt (nil = keins). Bei mehreren
-- die kleinste Rezeptnummer. Nur Rezepte, die der Charakter kann (C.known, sofern das Spiel sie meldet).
function C.RecipeOf(itemID)
    if not Num(itemID) then return nil end
    local known = C.known
    if type(known) == "table" and not next(known) then known = nil end
    local best
    for id, out in pairs(C.byRecipe or {}) do
        if out == itemID and (not known or known[id]) and (not best or id < best) then best = id end
    end
    return best
end

-- Rezept im Berufsfenster waehlen. Zuerst ueber die Rezeptliste (mit Bildlauf dorthin), steht es dort nicht (Suche,
-- Filter), ueber die Seite, zuletzt ueber das Spiel (C_TradeSkillUI.OpenRecipe). true = gewaehlt.
function C.FormRecipe()
    local f = rawget(_G, "ProfessionsFrame")
    local page = type(f) == "table" and rawget(f, "CraftingPage")
    local form = type(page) == "table" and rawget(page, "SchematicForm")
    if type(form) == "table" and form.GetRecipeInfo then
        local ok, info = pcall(form.GetRecipeInfo, form)
        if ok and type(info) == "table" then return info.recipeID end
    end
    return nil
end

-- Ab 0.18.0: noBack = true beim Zurueckgehen, sonst merkt sich der Sprung das bisherige Rezept (C.back, Knopf
-- Zurueck in der Titelzeile des Blocks). Die Liste gilt, bis das Berufsfenster zugeht.
C.BACK_MAX = 20
function C.JumpTo(recipeID, noBack)
    if not Num(recipeID) then return false end
    local cur = C.SelectedRecipe()
    if not noBack and Num(cur) and cur ~= recipeID then
        C.back = C.back or {}
        table.insert(C.back, cur)
        if #C.back > C.BACK_MAX then table.remove(C.back, 1) end
    end
    local f = rawget(_G, "ProfessionsFrame")
    local page = type(f) == "table" and rawget(f, "CraftingPage")
    local ts = TS()
    local info
    if ts and ts.GetRecipeInfo then
        local ok, i = pcall(ts.GetRecipeInfo, recipeID)
        if ok and type(i) == "table" then info = i end
    end
    local function Done() return C.FormRecipe() == recipeID end
    if info and type(page) == "table" then
        local list = rawget(page, "RecipeList")
        if type(list) == "table" and type(list.SelectRecipe) == "function" then pcall(list.SelectRecipe, list, info, true) end
        if not Done() and type(page.SelectRecipe) == "function" then pcall(page.SelectRecipe, page, info) end
    end
    if not Done() and ts and type(ts.OpenRecipe) == "function" then pcall(ts.OpenRecipe, recipeID) end
    local ok = Done()
    mod:Dbg("Berufsfenster: Sprung zu Rezept " .. tostring(recipeID) .. (ok and "" or " (noch nicht sichtbar)"))
    C.selected = recipeID
    C.dirty = true
    mod:Call("Berufe", C.Update)
    return ok
end

-- Zurueck zum Rezept vor dem letzten Sprung
function C.Back()
    local prev = C.back and table.remove(C.back)
    if prev then return C.JumpTo(prev, true) end
    return false
end

function C.ClearBack() C.back = nil end

-- Doppelklick auf eine Zutat (Zeile der Materialliste oder ab 0.18.0 Bild unter Reagenzien): zum Rezept der Zutat,
-- wenn der Charakter es herstellen kann. who = angeklicktes Element, itemID = Zutat zur Zeit des Klicks.
C.DBL = 0.4
function C.ItemClick(who, itemID, button)
    if button and button ~= "LeftButton" then return end
    local now = GetTime and GetTime() or 0
    local last = C.lastClick
    C.lastClick = { r = who, t = now }
    if not (last and last.r == who and now - last.t <= C.DBL) then return end
    C.lastClick = nil
    local id = C.RecipeOf(itemID)
    if id then C.JumpTo(id) end
end

function C.RowClick(r, button)
    local m = r.line and r.line.mat
    C.ItemClick(r, m and m.id, button)
end

function C.Init()
    pcall(mod.RegisterEvent, mod, "TRADE_SKILL_SHOW", function() C.OnShow() end)
    pcall(mod.RegisterEvent, mod, "TRADE_SKILL_LIST_UPDATE", function()
        if not C.Frame() then return end
        C.ReadSoon()
    end)
    -- Vorrat geaendert: neu rechnen (beim naechsten Takt, nur bei offenem Fenster)
    pcall(mod.RegisterEvent, mod, "BAG_UPDATE_DELAYED", function() if C.Frame() then C.dirty = true end end)
    pcall(mod.RegisterEvent, mod, "TRADE_SKILL_CLOSE", function() C.selected = nil; C.back = nil; if C.box then C.box:Hide() end end)
    -- ab 0.12.0: Name eines Materials nachgeladen (C.MatLabel)
    pcall(mod.RegisterEvent, mod, "GET_ITEM_INFO_RECEIVED", function(_, id, ok) C.OnItemInfo(id, ok) end)
    -- gewaehltes Rezept (Retail-Fenster): Ereignis der Rezeptliste
    local reg = rawget(_G, "EventRegistry")
    if type(reg) == "table" and reg.RegisterCallback then
        pcall(reg.RegisterCallback, reg, "ProfessionsRecipeListMixin.Event.OnRecipeSelected", function(_, info)
            C.OnSelect(type(info) == "table" and info.recipeID or nil)
        end, C)
    end
    -- Preise geaendert (Scan bei Broker): neu rechnen
    local b = C.Broker()
    if b and type(b.On) == "function" then
        pcall(b.On, b, "SCAN_DONE", function()
            if C.Frame() then C.dirty = true end
            if C.box and C.box:IsShown() then mod:Call("Berufe", C.Update) end
        end)
    end
end

---------------------------------------------------------------------------
-- Ab 0.39: Anzeige im Berufsfenster (Block unter den Reagenzien, Gewinn in der Rezeptliste)
---------------------------------------------------------------------------
local function DB() return mod.db or {} end
local function IsOn(key) return DB()[key] == true end

-- Peon_Ledger (wenn geladen, nur lesend)
function C.Ledger()
    if not Peon.GetModule then return nil end
    local ok, l = pcall(Peon.GetModule, Peon, "ledger")
    if ok and type(l) == "table" then return l end
    return nil
end

-- Eigene Kosten je Stueck laut Ledger (naechstes Stueck, aelteste zuerst), nil ohne Ledger oder ohne Posten
function C.OwnCostNow(id)
    local l = C.Ledger()
    if not l or type(l.Cost) ~= "function" then return nil end
    local ok, nxt = pcall(l.Cost, l, id)
    if ok and Num(nxt) and nxt >= 0 then return nxt end
    return nil
end
function C.OwnCost(id) return Memo("own", id, C.OwnCostNow, id) end

-- Vorrat wie im Reiter Behalten: gesamt, Taschen, Bank, andere Charaktere (nur mit Haken "Twinks mitzaehlen")
-- Haken "Twinks mitzaehlen" (craftTwinks, nur mit Ledger)
function C.AllChars()
    local l = C.Ledger()
    return mod.db.craftTwinks == true and l ~= nil and type(l.StockOthers) == "function"
end

function C.Stock(id)
    local CI = rawget(_G, "C_Item")
    local bags, all = 0, 0
    if CI and CI.GetItemCount and Num(id) then
        local ok, n = pcall(CI.GetItemCount, id)
        if ok and Num(n) then bags = n end
        local ok2, n2 = pcall(CI.GetItemCount, id, true, false, true)
        if ok2 and Num(n2) then all = n2 end
    end
    local bank = math.max(0, all - bags)
    local others = 0
    if C.AllChars() then
        local l = C.Ledger()
        local ok, n = pcall(l.StockOthers, l, id)
        if ok and Num(n) then others = n end
    end
    return bags + bank + others, bags, bank, others
end

-- Rechnung fuer das Berufsfenster (Tabelle mit KarloDerBaer abgestimmt 08.11.2026). Jedes Material kommt aus dem
-- Vorrat oder wird gekauft, beim Haendler oder im AH, je nachdem wo es guenstiger ist.
--   Vorrat: Kosten laut Ledger (naechstes Stueck, ohne Wert im Ledger der AH-Preis), dazu der Erloes, den das
--           Material im AH braechte (ns.ItemValue, nach Gebuehr).
--   Kaufen: Menge x guenstigster Kaufpreis (Haendler oder AH).
--   cost = Summe der Kosten, value = Ertrag des Ergebnisses, profit = value - cost.
--   craftNet = value - buy: was Herstellen bringt (der Vorrat ist schon da).
--   erl = Erloes des Vorrats. sellBetter = erl > craftNet: das Material zu verkaufen bringt mehr.
-- { cost, missing, value, profit, n, craftable, stockUsed, stockCost, buy, hasBuy, erl, craftNet, sellBetter,
--   allProfit, mats = { { id, q, have, bags, bank, others, own, ah, vendor, vsrc, vwho, unit, src, from, rest } },
--   lines = { { mat, n, src = "stock"|"vendor"|"ah"|"none", cost, guess, est, erl } } }

-- Kaufpreis je Stueck: Preis, Quelle ("vendor", "ah", "none"), AH-Preis, Haendlerpreis, Herkunft des Haendlerpreises, Haendler
-- (rechnet Broker, broker:BuyPrice ab 0.94)
function C.BuyPriceNow(id)
    local b = C.Broker()
    if not b then return nil, "none" end
    local ok, p, src, ah, vp, vsrc, vwho = pcall(b.BuyPrice, b, id)
    if not ok then return nil, "none" end
    if not Num(p) then p = nil end
    return p, src or "none", Num(ah) and ah or nil, Num(vp) and vp or nil, vsrc, vwho
end
function C.BuyPrice(id) return Memo("buy", id, C.BuyPriceNow, id) end

-- Ab 0.20.0 (Wunsch KarloDerBaer): Kosten je Stueck, wenn der Charakter das Material im offenen Beruf selbst herstellt
-- (C.RecipeOf). Gerechnet mit den Kaufpreisen der Zutaten, bei Zutaten, die er ebenfalls herstellen kann, mit dem
-- Guenstigeren (hoechstens C.CRAFT_DEPTH Stufen, Kreise werden abgebrochen). nil = nicht herstellbar oder ein Preis fehlt.
C.CRAFT_DEPTH = 3
function C.CraftUnitNow(id, depth)
    local rec = C.RecipeOf(id) and C.List()[id]
    if type(rec) ~= "table" or type(rec.m) ~= "table" then return nil end
    C.crafting = C.crafting or {}
    C.crafting[id] = true
    local sum = 0
    for sub, q in pairs(rec.m) do
        local p = C.BuyPrice(sub)
        local cu = C.CraftUnit(sub, depth + 1)
        if cu and (not p or cu < p) then p = cu end
        if not p then sum = nil; break end
        sum = sum + p * q
    end
    C.crafting[id] = nil
    local n = Num(rec.n) and rec.n > 0 and rec.n or 1
    return sum and sum / n or nil
end
function C.CraftUnit(id, depth)
    depth = depth or 0
    if depth >= C.CRAFT_DEPTH or (C.crafting and C.crafting[id]) then return nil end
    if depth > 0 then return C.CraftUnitNow(id, depth) end
    return Memo("craft", id, C.CraftUnitNow, id, depth)
end

function C.CalcFull(rec, outID, cache)
    if type(rec) ~= "table" or type(rec.m) ~= "table" then return nil end
    local order = rec.o
    if type(order) ~= "table" then
        order = {}
        for id in pairs(rec.m) do order[#order + 1] = id end
        table.sort(order)
    end
    local mats, lines, craftable, stockUsed, hasBuy = {}, {}, nil, false, false
    local cost, missing, stockCost, buy, buyMissing, erl, erlMissing, all, allMissing = 0, 0, 0, 0, false, 0, false, 0, false
    for _, id in ipairs(order) do
        local q = rec.m[id]
        if q then
            local st = cache and cache[id]
            if not st then
                st = { C.Stock(id) }
                if cache then cache[id] = st end
            end
            local have = st[1]
            local own = C.OwnCost(id)
            local unit, src, ah, vp, vsrc, vwho = C.BuyPrice(id)
            -- ab 0.20.0: selbst herstellen, wenn es guenstiger ist oder es keinen Kaufpreis gibt
            local cu = C.CraftUnit(id)
            if cu and (not unit or cu < unit) then unit, src = cu, "craft" end
            local from = math.max(0, math.min(q, have))
            local rest = q - from
            local m = { id = id, q = q, have = have, bags = st[2], bank = st[3], others = st[4], own = own, ah = ah,
                        vendor = vp, vsrc = vsrc, vwho = vwho, unit = unit, src = src, from = from, rest = rest, craft = cu }
            if from > 0 then
                stockUsed = true
                local sc = (own and own * from) or (ah and ah * from) or nil
                local sv = C.ItemValue(id, from)
                if not Num(sv) then sv = nil end
                m.sellV = sv
                lines[#lines + 1] = { mat = m, n = from, src = "stock", cost = sc, guess = own == nil, erl = sv }
                if sc then cost, stockCost = cost + sc, stockCost + sc else missing = missing + 1 end
                if sv then erl = erl + sv else erlMissing = true end
            end
            if rest > 0 then
                hasBuy = true
                local bc = unit and unit * rest or nil
                lines[#lines + 1] = { mat = m, n = rest, src = src, cost = bc, est = src == "vendor" and vsrc == "est" }
                if bc then cost, buy = cost + bc, buy + bc else missing, buyMissing = missing + 1, true end
            end
            if unit then all = all + unit * q else allMissing = true end
            local can = math.floor(have / q)
            craftable = craftable and math.min(craftable, can) or can
            mats[#mats + 1] = m
        end
    end
    local n = rec.n or 1
    local value = C.ItemValue(outID, math.max(1, math.floor(n + 0.5)))
    if not Num(value) then value = nil end
    local c = { cost = cost, missing = missing, value = value, n = n, mats = mats, lines = lines, craftable = craftable or 0,
                stockUsed = stockUsed, stockCost = stockCost, buy = buy, hasBuy = hasBuy }
    c.profit = (value and missing == 0) and (value - cost) or nil
    c.craftNet = (value and not buyMissing) and (value - buy) or nil
    c.erl = (stockUsed and not erlMissing) and erl or nil
    c.sellBetter = (c.erl and c.craftNet and c.erl > c.craftNet) and true or false
    c.allProfit = (value and not allMissing) and (value - all) or nil
    return c
end

-- Alle Rezepte des offenen Berufs rechnen. Der goldene Strich geht an das Rezept mit dem hoechsten Gewinn,
-- bei dem Herstellen mehr bringt als das Material zu verkaufen.
function C.Compute()
    C.memo = {}   -- ab 0.8.1: Preise und Kosten je Material nur einmal je Rechnung fragen
    local ok, err = pcall(C.ComputeNow)
    C.memo = nil
    if not ok then error(err, 0) end
end

function C.ComputeNow()
    local list = C.List(false) or {}
    local cache, res, ranked = {}, {}, {}
    for _, out in ipairs(C.open or {}) do
        local rec = list[out]
        local c = rec and C.CalcFull(rec, out, cache)
        if c then
            res[out] = c
            if c.profit and c.profit > 0 and not c.sellBetter then ranked[#ranked + 1] = out end
        end
    end
    table.sort(ranked, function(a, b) return res[a].profit > res[b].profit end)
    for i, out in ipairs(ranked) do res[out].rank = i end
    C.calc, C.best = res, ranked[1]
end

-- Text rechts in der Rezeptliste (nil = nichts zeigen). Orange: das Material zu verkaufen bringt mehr.
function C.ListText(c)
    local db = DB()
    if db.craftList ~= true or type(c) ~= "table" then return nil end
    local which = db.craftListWhich or "all"
    if not c.profit then
        if which ~= "all" or db.craftListUnknown ~= true then return nil end
        return GREY .. "?|r"
    end
    if which == "all" then
        if c.profit < 0 and db.craftListLoss ~= true then return nil end
    else
        if c.profit <= 0 then return nil end
        local top = tonumber(which:match("^top(%d+)$"))
        if top and not (c.rank and c.rank <= top) then return nil end
    end
    local p = c.profit
    if db.craftListMode == "pct" and c.cost > 0 then
        local pct = math.floor(p / c.cost * 100 + 0.5)
        local t = (pct > 0 and "+" or "") .. pct .. " %"
        if c.sellBetter then return ORANGE .. t .. "|r" end
        if pct > 0 then return GREEN .. t .. "|r" end
        if pct < 0 then return RED .. t .. "|r" end
        return t
    end
    if c.sellBetter then
        return ORANGE .. (p > 0 and "+" or (p < 0 and "-" or "")) .. Money(math.abs(p)) .. "|r"
    end
    return C.ProfitText(c)
end

---------------------------------------------------------------------------
-- Rezeptliste: Name nach Gewinn gefaerbt, Betrag beim Ueberfahren (ab 0.12.0), Goldmuenze am besten Rezept
---------------------------------------------------------------------------
C.deco = setmetatable({}, { __mode = "k" })   -- Zeile -> { fs, bar } (nichts in Blizzards Tabellen schreiben)

function C.ListBox()
    local f = rawget(_G, "ProfessionsFrame")
    local page = type(f) == "table" and rawget(f, "CraftingPage")
    local rl = type(page) == "table" and rawget(page, "RecipeList")
    local sb = type(rl) == "table" and rawget(rl, "ScrollBox")
    if type(sb) == "table" then return sb end
    return nil
end

local function RowRecipeID(row)
    if type(row) ~= "table" or type(row.GetElementData) ~= "function" then return nil end
    local ok, node = pcall(row.GetElementData, row)
    if not ok or type(node) ~= "table" then return nil end
    local d = node
    if type(node.GetData) == "function" then
        local ok2, x = pcall(node.GetData, node)
        if ok2 and type(x) == "table" then d = x end
    end
    local info = d.recipeInfo
    if type(info) == "table" and Num(info.recipeID) then return info.recipeID end
    return nil
end
C.RowRecipeID = RowRecipeID

-- Ab Peon_Profession 0.2.0 (Wahl KarloDerBaer 14.11.2026): bestes Rezept mit Goldmuenze direkt vor dem Gewinn
-- rechts in der Zeile. Der gruene Pfeil am Rezept des Guides ist ab 0.12.0 entfernt.
C.COIN = "Interface\\MoneyFrame\\UI-GoldIcon"
C.COIN_SIZE = 12

-- Ab 0.12.0 (Wahl KarloDerBaer 17.12.2026): Der Gewinn steht nicht mehr dauerhaft rechts in der Zeile, wo er lange
-- Namen ueberdeckte. Stattdessen ist der Rezeptname eingefaerbt (gruen Gewinn, rot Verlust, orange: Material zu
-- verkaufen bringt mehr), der Betrag erscheint nur, solange die Maus ueber der Zeile ist. Dann endet der Name vor dem
-- Betrag mit "...". Welche Rezepte Farbe und Betrag bekommen, bestimmen die Einstellungen wie bisher (C.ListText).
-- Ab 0.19.0 (Wunsch KarloDerBaer) steht der Betrag wieder immer da, als Spalte Gewinn. Dafuer wird die Liste breiter
-- (C.WidenList), der Name endet vor dem Betrag.
-- Farbe des Rezeptnamens oder nil (Blizzards Farbe bleibt)
function C.NameColor(c)
    if type(c) ~= "table" or not c.profit then return nil end
    if c.sellBetter then return 1, 0.6, 0.2 end
    if c.profit > 0 then return 0.38, 0.88, 0.38 end
    if c.profit < 0 then return 1, 0.25, 0.25 end
    return nil
end

local function Label(row)
    local l = rawget(row, "Label")
    if type(l) == "table" and (type(l.SetVertexColor) == "function" or type(l.SetTextColor) == "function") then return l end
    return nil
end

-- Blizzard faerbt den Namen ueber die Vertex-Farbe (SetLabelFontColors), darum hier genauso, sonst die Textfarbe
local function SetColor(l, r, g, b)
    if type(l.SetVertexColor) == "function" then l:SetVertexColor(r, g, b) else l:SetTextColor(r, g, b) end
end
local function GetColor(l)
    local fn = type(l.SetVertexColor) == "function" and l.GetVertexColor or l.GetTextColor
    if type(fn) ~= "function" then return nil end
    local ok, r, g, b = pcall(fn, l)
    if ok and type(r) == "number" then return { r, g, b } end
    return nil
end

-- Blizzards Farbe des Namens wiederherstellen (eigene Methode der Zeile, sonst die gemerkte Farbe)
local function ResetColor(row, d)
    local l = Label(row)
    if not (l and d.colored) then return end
    d.colored = false
    if type(row.SetLabelFontColors) == "function" and type(row.GetLabelColor) == "function" then
        local ok, col = pcall(row.GetLabelColor, row)
        if ok and type(col) == "table" and pcall(row.SetLabelFontColors, row, col) then return end
    end
    if d.orig then SetColor(l, d.orig[1], d.orig[2], d.orig[3]) end
end

local function ApplyColor(row, d)
    local l = Label(row)
    if not l then return end
    if d.r then
        if not d.colored then d.orig = GetColor(l) end
        SetColor(l, d.r, d.g, d.b)
        d.colored = true
    else
        ResetColor(row, d)
    end
end

-- Name vor dem Betrag enden lassen (ab 0.19.0 immer, wenn der Betrag steht), sonst die alte Breite zurueck
local function FitLabel(row, d)
    local l = Label(row)
    if not (l and l.GetRight and l.GetWidth and l.SetWidth and d.fs.GetLeft) then return end
    if d.fs:IsShown() then
        local ok, lr, fl, lw = pcall(function() return l:GetRight(), d.fs:GetLeft(), l:GetWidth() end)
        if ok and type(lr) == "number" and type(fl) == "number" and type(lw) == "number" and lr > fl - 4 then
            d.labelW = d.labelW or lw
            l:SetWidth(math.max(20, lw - (lr - fl) - 6))
        end
    elseif d.labelW then
        l:SetWidth(d.labelW)
        d.labelW = nil
    end
end

local function HoverHooks(row, d)
    if d.hooked or type(row.HookScript) ~= "function" then return end
    d.hooked = true
    -- HookScript laeuft nach Blizzards Skript, das die Farbe des Namens beim Ueberfahren selbst setzt
    row:HookScript("OnEnter", function(self) d.hover = true; mod:Call("Berufe", C.DecorateRow, self) end)
    row:HookScript("OnLeave", function(self) d.hover = false; mod:Call("Berufe", C.DecorateRow, self) end)
end

-- Ab 0.19.0 (Wunsch KarloDerBaer): Ueberschriften der Rezeptliste (Kategorien) bleiben einzeilig. Lange Namen wie
-- "Verzauberungen fuer verbrauchbare Gegenstaende" brachen erst in zwei Zeilen um, die ueber den Rahmen ragten, und
-- wurden spaeter abgeschnitten. Passt der Name nicht, wird die Schrift kleiner (hoechstens bis C.CAT_MIN_SCALE).
C.CAT_MIN_SCALE = 0.7
C.cats = setmetatable({}, { __mode = "k" })   -- Zeile -> { font, size, flags } (Schrift des Spiels)
-- Text der Ueberschrift: row.Label, sonst die Schrift mit dem laengsten Text in der Zeile oder ihren Kindern
local function TextOf(fs)
    if type(fs) ~= "table" or type(fs.GetObjectType) ~= "function" or type(fs.GetText) ~= "function" then return nil end
    local ok, kind = pcall(fs.GetObjectType, fs)
    if not ok or kind ~= "FontString" then return nil end
    local ok2, t = pcall(fs.GetText, fs)
    return ok2 and type(t) == "string" and t or nil
end
function C.CatLabel(row)
    local l = rawget(row, "Label")
    if type(l) == "table" and type(l.GetFont) == "function" then return l end
    local best, len = nil, 0
    local function Scan(fr)
        if type(fr) ~= "table" or type(fr.GetRegions) ~= "function" then return end
        local regs = { fr:GetRegions() }
        for i = 1, #regs do
            local t = TextOf(regs[i])
            if t and #t > len then best, len = regs[i], #t end
        end
    end
    Scan(row)
    -- GetChildren direkt, nie ueber pcall (siehe C.SideOffset)
    if type(row.GetChildren) == "function" then
        local kids = { row:GetChildren() }
        for i = 1, #kids do Scan(kids[i]) end
    end
    return best
end

function C.FitCategory(row)
    local l = C.CatLabel(row)
    if not (l and type(l.GetFont) == "function" and type(l.SetFont) == "function" and type(l.GetWidth) == "function") then return end
    -- Schrift des Spiels einmal je Zeile merken (das Spiel setzt sie beim Neubelegen nicht neu)
    local d = C.cats[row]
    if not d then
        local ok, font, size, flags = pcall(l.GetFont, l)
        if not (ok and font and Num(size) and size > 0) then return end
        d = { font = font, size = size, flags = flags, set = size }
        C.cats[row] = d
    end
    if l.SetWordWrap then l:SetWordWrap(false) end
    if l.SetMaxLines then pcall(l.SetMaxLines, l, 1) end
    local w = l:GetWidth()
    local measure = l.GetUnboundedStringWidth or l.GetStringWidth
    if not (Num(w) and w > 20 and type(measure) == "function") then return end
    if d.set ~= d.size then l:SetFont(d.font, d.size, d.flags); d.set = d.size end
    local ok, sw = pcall(measure, l)
    if not (ok and Num(sw) and sw > w) then return end
    local size = math.max(d.size * C.CAT_MIN_SCALE, math.floor(d.size * w / sw * 10) / 10)
    l:SetFont(d.font, size, d.flags)
    d.set = size
end

-- fresh = true: das Spiel hat die Zeile gerade neu belegt (Farbe und Breite des Namens sind wieder seine)
function C.DecorateRow(row, fresh)
    local id = RowRecipeID(row)
    if not id then return C.FitCategory(row) end
    -- Rezept in der Liste, das wir noch nicht gelesen haben (anderer Beruf, Liste kam spaeter): nachlesen.
    -- Ab 0.8.1 je Rezept nur einmal, bis das Fenster neu aufgeht (C.asked). Meldet das Spiel ein Rezept der Liste beim
    -- Lesen nicht, las Profession sonst alle 0,5 Sek. alles neu und rechnete alle Rezepte neu: Das Spiel ruckelte,
    -- solange das Berufsfenster offen war.
    if id and not (C.known and C.known[id]) then
        C.asked = C.asked or {}
        if not C.asked[id] then C.asked[id] = true; C.needRead = true end
    end
    local out = id and C.byRecipe and C.byRecipe[id]
    local c = out and C.calc and C.calc[out]
    local text = c and C.ListText(c) or nil
    local best = c ~= nil and out == C.best and IsOn("craftList") and IsOn("craftListBest")
    local d = C.deco[row]
    if not d then
        if not text and not best then return end
        d = {}
        d.fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.fs:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        d.fs:SetJustifyH("RIGHT")
        d.coin = row:CreateTexture(nil, "OVERLAY")
        d.coin:SetSize(C.COIN_SIZE, C.COIN_SIZE)
        d.coin:SetTexture(C.COIN)
        C.deco[row] = d
    end
    if fresh then d.colored, d.labelW = false, nil end
    HoverHooks(row, d)
    local show = text ~= nil   -- ab 0.19.0 wieder immer (Spalte Gewinn), bis 0.18.0 nur beim Ueberfahren
    d.fs:SetText(show and text or "")
    d.fs:SetShown(show)
    d.coin:ClearAllPoints()
    if show then d.coin:SetPoint("RIGHT", d.fs, "LEFT", -3, 0) else d.coin:SetPoint("RIGHT", row, "RIGHT", -8, 0) end
    d.coin:SetShown(best and true or false)
    d.r, d.g, d.b = nil, nil, nil
    if text ~= nil and IsOn("craftListColor") then d.r, d.g, d.b = C.NameColor(c) end   -- ab 0.20.0 nur als Option
    ApplyColor(row, d)
    FitLabel(row, d)
end

function C.DecorateList()
    local sb = C.ListBox()
    if not sb then return end
    if type(sb.ForEachFrame) == "function" then
        pcall(sb.ForEachFrame, sb, function(row) C.DecorateRow(row) end)
    elseif type(sb.GetFrames) == "function" then
        local ok, frames = pcall(sb.GetFrames, sb)
        if ok and type(frames) == "table" then
            for _, row in ipairs(frames) do C.DecorateRow(row) end
        end
    end
end

---------------------------------------------------------------------------
-- Block unter den Reagenzien
---------------------------------------------------------------------------
C.BLOCK_W, C.ROW_H, C.COL_SRC, C.COL_MONEY = 340, 15, 52, 66
C.HEAD_H = 18   -- ab 0.12.0: Zeile zum Auf- und Zuklappen der Materialliste

-- Rezeptformular des modernen Berufsfensters (nur wenn sichtbar)
function C.Form()
    local f = rawget(_G, "ProfessionsFrame")
    if type(f) ~= "table" or not (f.IsShown and f:IsShown()) then return nil end
    local page = rawget(f, "CraftingPage")
    local form = type(page) == "table" and rawget(page, "SchematicForm")
    if type(form) == "table" and Visible(form) then return form end
    return nil
end

-- Unterster sichtbarer Reagenzien-Bereich (Pflicht-Reagenzien, darunter evtl. wahlweise Zusaetze)
function C.ReagentAnchor(form)
    local best, low
    for _, k in ipairs({ "Reagents", "OptionalReagents" }) do
        local fr = rawget(form, k)
        if type(fr) == "table" and Visible(fr) then
            local _, _, _, b = Rect(fr)
            if not best or (b and low and b < low) then best, low = fr, b end
        end
    end
    return best
end

local function FS(parent, justify)
    local s = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s:SetJustifyH(justify or "LEFT")
    if s.SetWordWrap then s:SetWordWrap(false) end
    return s
end

local function Hint(owner, text)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(text, 1, 1, 1, true)
    GameTooltip:Show()
end
local function HideTip() if GameTooltip then GameTooltip:Hide() end end

-- Name des Charakters wie in Peon_Ledger ("Vorname" oder "Vorname Nachname")
local function CharName()
    if not UnitName then return nil end
    local first, last = UnitName("player")
    if type(first) ~= "string" or Peon.IsSecret(first) then return nil end
    if type(last) == "string" and last ~= "" and not Peon.IsSecret(last) then return first .. " " .. last end
    return first
end

local function Places(p)
    local parts = {}
    for _, k in ipairs({ "bags", "bank", "transit" }) do
        if Num(p[k]) and p[k] > 0 then parts[#parts + 1] = L["CRAFT_PL_" .. k:upper()] .. " " .. p[k] end
    end
    return table.concat(parts, ", ")
end

-- Zeilen fuer den Tooltip ueber dem Vorrat: wo liegt was
function C.StockLines(m)
    local lines = {}
    local mine = Places({ bags = m.bags, bank = m.bank })
    lines[#lines + 1] = L.CRAFT_ST_ME .. ": " .. (mine ~= "" and mine or "0")
    local l = C.Ledger()
    if not l or type(l.Stock) ~= "function" then return lines end
    local ok, _, c = pcall(l.Stock, l, m.id)
    if not ok or type(c) ~= "table" then return lines end
    local me, others, n = CharName(), {}, 0
    for _, ch in ipairs(type(c.chars) == "table" and c.chars or {}) do
        if ch.name ~= me and type(ch.places) == "table" then
            local t = Places(ch.places)
            if t ~= "" then
                others[#others + 1] = (tostring(ch.name):match("^(%S+)") or "?") .. ": " .. t
                for _, k in ipairs({ "bags", "bank", "transit" }) do n = n + (tonumber(ch.places[k]) or 0) end
            end
        end
    end
    if Num(c.warband) and c.warband > 0 then
        others[#others + 1] = L.CRAFT_ST_WARBAND .. ": " .. c.warband
        n = n + c.warband
    end
    if C.AllChars() then
        for _, t in ipairs(others) do lines[#lines + 1] = t end
    elseif n > 0 then
        lines[#lines + 1] = GREY .. L.CRAFT_ST_OFF:format(n) .. "|r"
    end
    return lines
end

-- Kasten der Ergebniszeile (Kosten, Ertrag, Gewinn), Maus darueber: wie er sich ergibt
local function NewBox(b)
    local x = CreateFrame("Frame", nil, b)
    x:SetHeight(32)
    x.bg = x:CreateTexture(nil, "BACKGROUND")
    x.bg:SetAllPoints(x)
    x.label = FS(x)
    x.label:SetPoint("TOPLEFT", x, "TOPLEFT", 6, -4)
    x.value = FS(x)
    x.value:SetPoint("TOPLEFT", x, "TOPLEFT", 6, -18)
    x.value:SetPoint("RIGHT", x, "RIGHT", -4, 0)
    if x.EnableMouse then x:EnableMouse(true) end
    x:SetScript("OnEnter", function(self) mod:Call("Berufe", C.BoxTooltip, self, self.index) end)
    x:SetScript("OnLeave", HideTip)
    return x
end

local function Row(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(C.ROW_H)
    r.name, r.src, r.cost, r.sell = FS(r), FS(r), FS(r, "RIGHT"), FS(r, "RIGHT")
    return r
end

-- Ab 0.18.0: Plaetze unter Reagenzien (die Bilder) im Formular. Blizzard legt sie in form.reagentSlots je Art ab,
-- sonst zaehlen Kinder des Reagenzien-Bereichs mit Bild (Button) oder Schema.
function C.ReagentSlots(form)
    local out = {}
    local rs = rawget(form, "reagentSlots")
    if type(rs) == "table" then
        for _, list in pairs(rs) do
            if type(list) == "table" then for _, s in ipairs(list) do if type(s) == "table" then out[#out + 1] = s end end end
        end
    end
    if #out == 0 then
        for _, k in ipairs({ "Reagents", "OptionalReagents" }) do
            local fr = rawget(form, k)
            -- GetChildren direkt, nie ueber pcall (siehe C.SideOffset)
            if type(fr) == "table" and type(fr.GetChildren) == "function" then
                local kids = { fr:GetChildren() }
                for i = 1, #kids do
                    local s = kids[i]
                    if type(s) == "table" and (type(s.GetReagentSlotSchematic) == "function" or type(rawget(s, "Button")) == "table") then
                        out[#out + 1] = s
                    end
                end
            end
        end
    end
    return out
end

-- Tooltip am Knopf Zurueck: Name des Rezepts
function C.BackTooltip(owner)
    local prev = C.back and C.back[#C.back]
    if not prev then return end
    local ts = TS()
    local name
    if ts and ts.GetRecipeInfo then
        local ok, info = pcall(ts.GetRecipeInfo, prev)
        if ok and type(info) == "table" and type(info.name) == "string" then name = info.name end
    end
    Hint(owner, L.CRAFT_BACK_HINT:format(name or ("#" .. prev)))
end

-- Zutat eines Platzes zur Zeit des Klicks (Plaetze werden fuer andere Rezepte wiederverwendet)
local function FirstItem(sch)
    local r = type(sch) == "table" and type(sch.reagents) == "table" and sch.reagents[1]
    return type(r) == "table" and Num(r.itemID) and r.itemID or nil
end
function C.SlotItem(slot)
    if type(slot.GetReagentSlotSchematic) == "function" then
        local ok, sch = pcall(slot.GetReagentSlotSchematic, slot)
        if ok and FirstItem(sch) then return FirstItem(sch) end
    end
    if FirstItem(rawget(slot, "reagentSlotSchematic")) then return FirstItem(rawget(slot, "reagentSlotSchematic")) end
    local btn = rawget(slot, "Button")
    if type(btn) == "table" and type(btn.GetItemID) == "function" then
        local ok, id = pcall(btn.GetItemID, btn)
        if ok and Num(id) then return id end
    end
    return nil
end

-- Jedes Bild einmal einhaken: Doppelklick springt, der Tooltip nennt den Doppelklick
function C.HookSlots(form)
    C.hookedSlots = C.hookedSlots or setmetatable({}, { __mode = "k" })
    for _, slot in ipairs(C.ReagentSlots(form)) do
        local btn = rawget(slot, "Button")
        local f = type(btn) == "table" and btn or slot
        if not C.hookedSlots[f] and type(f.HookScript) == "function" then
            C.hookedSlots[f] = true
            f:HookScript("OnMouseUp", function(self, button) mod:Call("Berufe", C.ItemClick, self, C.SlotItem(slot), button) end)
            f:HookScript("OnEnter", function(self)
                if not GameTooltip or not IsOn("craftBlock") then return end
                if GameTooltip.GetOwner and GameTooltip:GetOwner() ~= self then return end
                if C.RecipeOf(C.SlotItem(slot)) then
                    GameTooltip:AddLine(L.CRAFT_JUMP_HINT, 0.4, 0.8, 1, true)
                    GameTooltip:Show()
                end
            end)
        end
    end
end

function C.CreateBlock(form)
    local b = C.block
    if b then
        if b.GetParent and b.SetParent and b:GetParent() ~= form then b:SetParent(form) end
        return b
    end
    b = CreateFrame("Frame", "PeonProfessionCraftBlock", form)
    b:SetSize(C.BLOCK_W, 120)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetColorTexture(0.55, 0.45, 0.3, 0.6)
    b.line:SetHeight(1)
    b.line:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    b.line:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
    b.title = FS(b)
    b.title:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -9)
    b.title:SetText(("|c%sPeon|r %s"):format(Peon.COLOR, L.TITLE))
    -- Zahnrad: alle Einstellungen der Anzeige
    local g = CreateFrame("Button", nil, b)
    g:SetSize(16, 16)
    g:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -6)
    g:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    g:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    g:SetScript("OnClick", function(self) mod:Call("Berufe", C.ShowMenu, self) end)
    g:SetScript("OnEnter", function(self) Hint(self, L.CRAFT_MENU_HINT) end)
    g:SetScript("OnLeave", HideTip)
    b.gear = g
    -- ab 0.18.0: Zurueck zum Rezept vor dem letzten Sprung (Doppelklick auf eine Zutat), nur sichtbar nach einem Sprung
    local bk = CreateFrame("Button", nil, b)
    bk:SetSize(20, 20)
    bk:SetPoint("RIGHT", g, "LEFT", -4, 0)
    bk:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up")
    bk:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Down")
    bk:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    bk:SetScript("OnClick", function() mod:Call("Berufe", C.Back) end)
    bk:SetScript("OnEnter", function(self) mod:Call("Berufe", C.BackTooltip, self) end)
    bk:SetScript("OnLeave", HideTip)
    bk:Hide()
    b.back = bk
    -- ab 0.11.0 (Broker 0.189, Konzept Peon_Broker_Einkaufsliste_Rezept.md 7.4): Haken "Einkaufsliste" statt Knopf.
    -- Zeigt, ob das Rezept in Broker auf der Liste steht. Anhaken legt es mit Menge 0 an, abhaken nimmt es samt Menge
    -- herunter. Die Menge wird nur in Broker eingestellt. Der Haken "Twinks" am Block entfaellt (je Rezept in Broker),
    -- die Einstellung craftTwinks fuer die Rechnung bleibt im Zahnrad.
    local lc = CreateFrame("CheckButton", nil, b, "UICheckButtonTemplate")
    lc:SetSize(20, 20)
    lc:SetPoint("LEFT", b.title, "RIGHT", 8, 0)
    lc:SetScript("OnClick", function(self) mod:Call("Berufe", C.SetOnList, self:GetChecked() and true or false) end)
    lc:SetScript("OnEnter", function(self) Hint(self, L.CRAFT_LIST_CHECK_HINT) end)
    lc:SetScript("OnLeave", HideTip)
    b.listCheck = lc
    b.listText = FS(b)
    b.listText:SetPoint("LEFT", lc, "RIGHT", 0, 0)
    b.listText:SetText(L.CRAFT_LIST_CHECK)
    -- ab 0.16.0: alles unter der Titelzeile (Ergebniszeile, Hinweis, Kopf der Materialliste, Spaltenkoepfe, Zeilen,
    -- Gesamt) liegt in einem Bereich mit Bildlauf (b.body). Reicht der Platz bis zu den Knoepfen "Erstellen" nicht,
    -- bekommt er eine Scrollbar ueber die volle Hoehe (C.BlockRoom, C.FitBody), sonst ist er so hoch wie sein Inhalt.
    -- Die Titelzeile mit Zahnrad, Einkaufsliste und Rezept listen bleibt fest.
    local U = Peon.UI
    local sf = (U and U.TryFrame and (U.TryFrame("ScrollFrame", nil, b, "ScrollFrameTemplate")
        or U.TryFrame("ScrollFrame", nil, b, "UIPanelScrollFrameTemplate"))) or CreateFrame("ScrollFrame", nil, b)
    local body = CreateFrame("Frame", nil, sf)
    body:SetSize(C.BLOCK_W, 10)
    if sf.SetScrollChild then sf:SetScrollChild(body) end
    -- Scrollbar nur, wenn es etwas zu scrollen gibt (beide Vorlagen)
    sf.scrollBarHideable = true
    local bar = rawget(sf, "ScrollBar")
    if type(bar) == "table" and type(bar.SetHideIfUnscrollable) == "function" then pcall(bar.SetHideIfUnscrollable, bar, true) end
    if not bar and sf.EnableMouseWheel then
        -- Rueckfall ohne Vorlage: Mausrad selbst
        sf:EnableMouseWheel(true)
        sf:SetScript("OnMouseWheel", function(self, delta)
            local max = (self.GetVerticalScrollRange and self:GetVerticalScrollRange()) or 0
            local v = (self.GetVerticalScroll and self:GetVerticalScroll() or 0) - delta * C.ROW_H * 2
            if self.SetVerticalScroll then self:SetVerticalScroll(math.max(0, math.min(max, v))) end
        end)
    end
    b.scroll, b.body = sf, body
    -- Ergebniszeile
    b.boxes = { NewBox(body), NewBox(body), NewBox(body) }
    for i, x in ipairs(b.boxes) do x.index = i end
    -- Tabelle: Spaltenkoepfe, Zeilen je Material und Quelle, Gesamt
    b.head = Row(body)
    b.head.name:SetText(GREY .. L.CRAFT_COL_MAT .. "|r")
    b.head.src:SetText(GREY .. L.CRAFT_COL_SRC .. "|r")
    b.head.cost:SetText(GREY .. L.CRAFT_COL_COST .. "|r")
    b.head.sell:SetText(GREY .. L.CRAFT_COL_SELL .. "|r")
    b.rows = {}
    b.sep = body:CreateTexture(nil, "ARTWORK")
    b.sep:SetColorTexture(0.55, 0.45, 0.3, 0.4)
    b.sep:SetHeight(1)
    b.total = Row(body)
    -- ab 0.12.0: Hinweis ueber der Materialliste
    b.hint = FS(body)
    -- ab 0.12.0: Materialliste auf- und zuklappbar (craftMatOpen, Standard zu), zu steht rechts die Summe der Kosten
    local function Toggle(open) mod.db.craftMatOpen = open and true or false; mod:Call("Berufe", C.Update) end
    local mh = (U and U.Collapse and U.Collapse(body, "", DB().craftMatOpen == true, Toggle)) or nil
    if not mh then
        mh = CreateFrame("Button", nil, body)
        mh.open = DB().craftMatOpen == true
        mh.text = FS(mh)
        mh.text:SetPoint("LEFT", mh, "LEFT", 0, 0)
        mh:SetScript("OnClick", function(self) self.open = not self.open; Toggle(self.open) end)
    end
    mh:SetHeight(C.HEAD_H)
    mh.sum = FS(mh, "RIGHT")
    mh.sum:SetPoint("RIGHT", mh, "RIGHT", 0, 0)
    b.matHead = mh
    if b.hint.SetWordWrap then b.hint:SetWordWrap(true) end
    C.block = b
    return b
end

-- Tabellenzeile i (Maus ueber dem Namen: Gegenstand, ueber Quelle, Kosten, Erloes: wie sich die Zeile ergibt)
local function MatRow(b, i)
    local r = b.rows[i]
    if r then return r end
    r = Row(b.body or b)
    if r.EnableMouse then r:EnableMouse(true) end
    r:SetScript("OnEnter", function(self)
        local m = self.line and self.line.mat
        if not m or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, m.id) end
        if C.RecipeOf(m.id) then GameTooltip:AddLine(L.CRAFT_JUMP_HINT, 0.4, 0.8, 1, true) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", HideTip)
    -- ab 0.17.0: Doppelklick springt zum Rezept des Materials
    r:SetScript("OnMouseUp", function(self, button) mod:Call("Berufe", C.RowClick, self, button) end)
    r.hoverSrc, r.hoverCost, r.hoverSell = CreateFrame("Frame", nil, r), CreateFrame("Frame", nil, r), CreateFrame("Frame", nil, r)
    for _, h in ipairs({ r.hoverSrc, r.hoverCost, r.hoverSell }) do
        if h.EnableMouse then h:EnableMouse(true) end
        h:SetScript("OnEnter", function(self) mod:Call("Berufe", C.LineTooltip, self, r.line) end)
        h:SetScript("OnLeave", HideTip)
        h:SetScript("OnMouseUp", function(_, button) mod:Call("Berufe", C.RowClick, r, button) end)
    end
    b.rows[i] = r
    return r
end

-- Spalten von rechts nach links: Erloes, Kosten, Quelle; der Name bekommt den Rest
local COLS = { { "sell", "craftColSell", "COL_MONEY" }, { "cost", "craftColCost", "COL_MONEY" }, { "src", "craftColSrc", "COL_SRC" } }
local function Columns(r)
    local x = 0
    for _, k in ipairs(COLS) do
        local on = IsOn(k[2])
        local fs = r[k[1]]
        fs:ClearAllPoints()
        if on then
            local w = C[k[3]]
            fs:SetPoint("TOPRIGHT", r, "TOPRIGHT", -x, 0)
            fs:SetWidth(w)
            x = x + w + 6
        end
        fs:SetShown(on and true or false)
    end
    r.name:ClearAllPoints()
    r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
    r.name:SetPoint("TOPRIGHT", r, "TOPRIGHT", -x, 0)
end

local function Place(fr, b, y)
    fr:ClearAllPoints()
    fr:SetPoint("TOPLEFT", b, "TOPLEFT", 0, y)
    fr:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, y)
end

-- Betrag mit Minus, aber ohne Farbe
local function SMoney(v)
    if not v then return GREY .. "?|r" end
    if v < 0 then return "-" .. Money(-v) end
    return Money(v)
end

-- Hinweis unter der Tabelle: wofuer der Vorrat reicht (wenn nichts zu kaufen ist), darunter mit Material aus
-- dem Vorrat, was mehr bringt, mit beiden Betraegen. Gibt Text und Zahl der Zeilen zurueck.
function C.HintText(c)
    local lines = {}
    if not c.hasBuy then lines[1] = GREY .. L.CRAFT_ENOUGH:format(c.craftable) .. "|r" end
    if c.stockUsed and c.erl and c.craftNet and c.erl ~= c.craftNet then
        if c.sellBetter then lines[#lines + 1] = ORANGE .. L.CRAFT_SELL_BETTER:format(Money(c.erl), SMoney(c.craftNet)) .. "|r"
        else lines[#lines + 1] = GREY .. L.CRAFT_CRAFT_BETTER:format(SMoney(c.craftNet), Money(c.erl)) .. "|r" end
    end
    return table.concat(lines, "\n"), #lines
end

-- Unsichtbare Flaeche ueber einer Spalte fuer den Tooltip
function C.Cover(h, fs, on, w)
    h:ClearAllPoints()
    if on then
        h:SetPoint("TOPRIGHT", fs, "TOPRIGHT", 0, 0)
        h:SetSize(w, C.ROW_H)
        h:Show()
    else
        h:Hide()
    end
end

---------------------------------------------------------------------------
-- Tooltips im Block. Zeilen sind Tabellen { links, rechts } oder Texte ("#" vorne = Ueberschrift).
---------------------------------------------------------------------------
local function MatName(m, k) return (k and k > 1 and (k .. "× ") or "") .. (ns.ItemName(m.id) or ("#" .. m.id)) end
local function M(v) return v and Money(v) or (GREY .. "?|r") end
local SRC_KEY = { stock = "CRAFT_SRC_STOCK", vendor = "CRAFT_SRC_VENDOR", ah = "CRAFT_SRC_AH", none = "CRAFT_SRC_NONE",
    craft = "CRAFT_SRC_CRAFT" }

-- Text der Spalte Quelle
function C.SrcText(line)
    local t = L[SRC_KEY[line.src] or "CRAFT_SRC_NONE"]
    if line.src == "none" then return ORANGE .. t .. "|r" end
    if line.est then return GREY .. t .. "|r" end
    return t
end

-- Herkunft des Haendlerpreises
local function VendorNote(m)
    if m.vsrc == "seen" then return m.vwho and L.CRAFT_TT_V_SEEN:format(m.vwho) or L.CRAFT_TT_V_SEEN_ANY end
    if m.vsrc == "ledger" then return L.CRAFT_TT_V_LEDGER end
    if m.vsrc == "est" then return L.CRAFT_TT_V_EST end
    return nil
end

function C.LineTipLines(line)
    local m = line.mat
    local t = { "#" .. MatName(m, line.n) }
    t[#t + 1] = { L.CRAFT_COL_SRC, C.SrcText(line) }
    if line.src == "stock" then
        for _, s in ipairs(C.StockLines(m)) do t[#t + 1] = GREY .. s .. "|r" end
        t[#t + 1] = { L.CRAFT_TT_OWN, m.own and Money(m.own) or (GREY .. L.CRAFT_TT_NONE .. "|r") }
        t[#t + 1] = { L.CRAFT_TT_AH_UNIT, m.ah and Money(m.ah) or (GREY .. L.CRAFT_TT_NO_OFFER .. "|r") }
        t[#t + 1] = { L.CRAFT_TT_ERL:format(line.n), M(line.erl) }
        if line.guess then t[#t + 1] = L.CRAFT_TT_OWN_GUESS end
        t[#t + 1] = L.CRAFT_TT_ERL_NOTE
    else
        t[#t + 1] = { L.CRAFT_TT_AH_UNIT, m.ah and Money(m.ah) or (GREY .. L.CRAFT_TT_NO_OFFER .. "|r") }
        t[#t + 1] = { L.CRAFT_TT_VENDOR_UNIT, m.vendor and ((m.vsrc == "est" and "~" or "") .. Money(m.vendor)) or (GREY .. L.CRAFT_TT_NONE .. "|r") }
        if m.craft then t[#t + 1] = { L.CRAFT_TT_CRAFT_UNIT, Money(m.craft) } end
        t[#t + 1] = { L.CRAFT_TT_STOCK, tostring(m.have) }
        local note = VendorNote(m)
        if note then t[#t + 1] = note end
    end
    if C.RecipeOf(m.id) then t[#t + 1] = L.CRAFT_JUMP_HINT end
    return t
end

function C.BoxLines(c, i)
    local t = {}
    if i == 1 then
        t[1] = "#" .. L.CRAFT_TT_COST_HEAD
        if c.stockUsed then t[#t + 1] = { L.CRAFT_TT_COST_STOCK, Money(c.stockCost) } end
        if c.hasBuy then t[#t + 1] = { L.CRAFT_TT_COST_BUY, M(c.buy) .. (c.missing > 0 and (ORANGE .. " +?|r") or "") } end
        t[#t + 1] = L.CRAFT_TT_COST_NOTE
    elseif i == 2 then
        t[1] = "#" .. L.CRAFT_TT_VAL_HEAD
        t[#t + 1] = { L.CRAFT_TT_VAL_N, tostring(c.n) }
        t[#t + 1] = { L.CRAFT_TT_VAL_LOW, M(c.out and C.UnitCost(c.out)) }
        t[#t + 1] = L.CRAFT_TT_VAL_NOTE
    else
        t[1] = "#" .. L.CRAFT_TT_P_HEAD
        t[#t + 1] = { L.CRAFT_BOX_VALUE, M(c.value) }
        t[#t + 1] = { L.CRAFT_TT_P_MINUS, M(c.cost) .. (c.missing > 0 and (ORANGE .. " +?|r") or "") }
        t[#t + 1] = { L.CRAFT_BOX_PROFIT, C.ProfitText(c) }
        if c.stockUsed then
            t[#t + 1] = { " ", " " }
            t[#t + 1] = { L.CRAFT_TT_P_CRAFT, SMoney(c.craftNet) }
            t[#t + 1] = { L.CRAFT_TT_P_SELL, M(c.erl) }
        end
        t[#t + 1] = { GREY .. L.CRAFT_TT_P_ALL .. "|r", C.ProfitText({ profit = c.allProfit }) }
    end
    return t
end

local function ShowLines(owner, lines)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    for _, x in ipairs(lines) do
        if type(x) == "table" then GameTooltip:AddDoubleLine(x[1], x[2], 1, 1, 1, 1, 1, 1)
        elseif x:sub(1, 1) == "#" then GameTooltip:AddLine(x:sub(2), 1, 0.82, 0)
        else GameTooltip:AddLine(x, 0.7, 0.7, 0.7, true) end
    end
    GameTooltip:Show()
end

function C.LineTooltip(owner, line)
    if type(line) == "table" then ShowLines(owner, C.LineTipLines(line)) end
end

function C.BoxTooltip(owner, i)
    local c = C.block and C.block.calc
    if type(c) == "table" and i then ShowLines(owner, C.BoxLines(c, i)) end
end

-- Ab 0.12.0: Platz fuer den Block (in seinem Massstab) von der Unterkante der Reagenzien bis knapp ueber die Knoepfe
-- unten im Berufsfenster ("Erstellen", "Alle erstellen", in Forever auch "Rezept listen"). Gesucht werden sichtbare,
-- niedrige Rahmen der Seite unter den Reagenzien, die waagerecht mit dem Block ueberlappen. Ohne solche Knoepfe zaehlt
-- die Unterkante des Formulars. nil = unbekannt (dann waechst der Block wie bisher).
C.BLOCK_GAP, C.BTN_MAX_H = 6, 60
function C.BlockRoom(form, anchor, w)
    local al, _, _, ab, asc = Rect(anchor)
    if not al then return nil end
    local ar = al + w * asc
    local limit
    local _, _, _, fb = Rect(form)
    local page = rawget(rawget(_G, "ProfessionsFrame") or {}, "CraftingPage")
    local function Check(k)
        if type(k) ~= "table" or k == form or k == C.block or k == C.listBtn or not Visible(k) then return end
        local l, r, t, bo, sc = Rect(k)
        if not l or t >= ab or t - bo > C.BTN_MAX_H * sc or r <= al or l >= ar then return end
        if not limit or t > limit then limit = t end
    end
    if type(page) == "table" then
        for _, k in ipairs({ "CreateButton", "CreateAllButton", "CreateMultipleInputBox", "ViewGuildCraftersButton" }) do Check(rawget(page, k)) end
        -- GetChildren direkt, nie ueber pcall (siehe C.SideOffset)
        if type(page.GetChildren) == "function" then
            local kids = { page:GetChildren() }
            for i = 1, #kids do Check(kids[i]) end
        end
    end
    if not limit then limit = fb end
    if not limit or limit >= ab then return nil end
    return (ab - limit) / asc - 10 - C.BLOCK_GAP
end

-- Ab 0.12.0: Name eines Materials. Kennt das Spiel ihn noch nicht, steht vorerst "#Nummer" da. Das Spiel laedt den
-- Namen nach (ns.ItemName fragt ihn an) und meldet ihn mit GET_ITEM_INFO_RECEIVED, dann zeichnet C.Tick den Block neu.
function C.MatLabel(id)
    local n = ns.ItemName(id)
    if n then return n end
    C.pendingNames = C.pendingNames or {}
    C.pendingNames[id] = true
    return "#" .. tostring(id)
end

function C.OnItemInfo(id, ok)
    local p = C.pendingNames
    if not (p and id ~= nil and p[id]) then return end
    p[id] = nil
    if ok ~= false then C.redraw = true end
end

-- Block fuellen; true = Block zustaendig (auch wenn ausgeschaltet), false = Rueckfall auf die Box
function C.UpdateBlock()
    local form = C.Form()
    local anchor = form and C.ReagentAnchor(form)
    if not anchor then
        if C.block then C.block:Hide() end
        return false
    end
    local sel = C.SelectedRecipe()
    local rec = sel and C.ReadRecipe(sel)
    if not IsOn("craftBlock") or not rec then
        if C.block then C.block:Hide() end
        C.RestoreListButton()
        return true
    end
    local c = C.CalcFull(rec, rec.out, {})
    c.out = rec.out
    c.r, c.name, c.n = sel, rec.name, rec.n   -- ab 0.9.0 fuer den Auftrag in Broker (C.SetOnList)
    local b = C.CreateBlock(form)
    b.calc = c
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -10)
    local fw = form.GetWidth and form:GetWidth()
    local w = C.BLOCK_W
    if Num(fw) and fw > 100 then w = math.min(C.BLOCK_W, fw - 40) end
    b:SetWidth(w)
    -- ab 0.11.0: Haken Einkaufsliste, nur mit Broker ab 0.189 (broker:HasOrder)
    local on = C.OnList(c)
    b.listCheck:SetShown(on ~= nil)
    b.listText:SetShown(on ~= nil)
    b.listCheck:SetChecked(on == true)
    C.PlaceListButton(b, form, anchor, w)
    -- ab 0.18.0: Bilder unter Reagenzien fuer den Doppelklick, Knopf Zurueck
    C.HookSlots(form)
    b.back:SetShown(C.back ~= nil and #C.back > 0)

    C.FitBody(b, form, anchor, w, c)
    b:Show()
    return true
end

-- Ab 0.16.0: Inhalt unter der Titelzeile in b.body legen (Breite w). Gibt die Hoehe des Inhalts zurueck.
function C.LayoutBody(b, c, w)
    local body = b.body
    local y = 0
    -- Ergebniszeile: Kosten, Ertrag, Gewinn
    local boxes = IsOn("craftSummary")
    for _, x in ipairs(b.boxes) do x:ClearAllPoints(); x:SetShown(boxes) end
    if boxes then
        local bw = math.floor((w - 12) / 3)
        local vals = {
            { L.CRAFT_BOX_COST, Money(c.cost) .. (c.missing > 0 and (ORANGE .. " +?|r") or "") },
            { c.n > 1 and L.CRAFT_BOX_VALUE_N:format(tostring(c.n)) or L.CRAFT_BOX_VALUE, c.value and Money(c.value) or (GREY .. "?|r") },
            { L.CRAFT_BOX_PROFIT, C.ProfitText(c) },
        }
        for i, x in ipairs(b.boxes) do
            x:SetPoint("TOPLEFT", body, "TOPLEFT", (i - 1) * (bw + 6), y)
            x:SetSize(bw, 32)
            x.label:SetText(GREY .. vals[i][1] .. "|r")
            x.value:SetText(vals[i][2])
            if i == 3 and c.profit and c.profit > 0 then x.bg:SetColorTexture(0.12, 0.25, 0.1, 0.6)
            elseif i == 3 and c.profit and c.profit < 0 then x.bg:SetColorTexture(0.3, 0.08, 0.08, 0.6)
            else x.bg:SetColorTexture(0.14, 0.12, 0.09, 0.6) end
        end
        y = y - 32 - 8
    end
    -- ab 0.12.0: Hinweis ueber der Materialliste (Hoehe nach Umbruch)
    b.hint:ClearAllPoints()
    local text, lines = C.HintText(c)
    if IsOn("craftHint") and lines > 0 then
        b.hint:SetPoint("TOPLEFT", body, "TOPLEFT", 0, y)
        b.hint:SetWidth(w)
        b.hint:SetText(text)
        b.hint:Show()
        local hh = b.hint.GetStringHeight and b.hint:GetStringHeight()
        if not Num(hh) or hh < 14 * lines then hh = 14 * lines end
        y = y - hh - 6
    else
        b.hint:Hide()
    end
    -- ab 0.12.0: Kopf der Materialliste zum Auf- und Zuklappen
    local mh = b.matHead
    local open = DB().craftMatOpen == true
    mh.open = open
    if mh.icon and mh.icon.SetTexture then
        pcall(mh.icon.SetTexture, mh.icon, open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
    end
    mh.text:SetText(L.CRAFT_MAT_HEAD:format(#c.mats))
    mh.sum:SetText(open and "" or (Money(c.cost) .. (c.missing > 0 and (ORANGE .. " +?|r") or "")))
    Place(mh, body, y)
    y = y - C.HEAD_H - 2
    b.head:SetShown(open)
    if not open then
        for i = 1, #b.rows do b.rows[i]:Hide() end
        b.sep:Hide()
        b.total:Hide()
        return -y
    end
    -- Tabelle
    Place(b.head, body, y)
    Columns(b.head)
    y = y - C.ROW_H
    for i, line in ipairs(c.lines) do
        local r = MatRow(b, i)
        r.line = line
        Place(r, body, y)
        Columns(r)
        r.name:SetText((line.n > 1 and (GREY .. line.n .. "× |r") or "") .. C.MatLabel(line.mat.id))
        r.src:SetText(C.SrcText(line))
        local tilde = (line.guess or line.est) and (GREY .. "~|r") or ""
        r.cost:SetText(line.cost and (tilde .. Money(line.cost)) or (ORANGE .. "?|r"))
        if line.src == "stock" then r.sell:SetText(line.erl and Money(line.erl) or (GREY .. "?|r"))
        else r.sell:SetText(GREY .. "-|r") end
        C.Cover(r.hoverSrc, r.src, IsOn("craftColSrc"), C.COL_SRC)
        C.Cover(r.hoverCost, r.cost, IsOn("craftColCost"), C.COL_MONEY)
        C.Cover(r.hoverSell, r.sell, IsOn("craftColSell"), C.COL_MONEY)
        r:Show()
        y = y - C.ROW_H
    end
    for i = #c.lines + 1, #b.rows do b.rows[i]:Hide() end
    b.sep:Show()
    b.sep:ClearAllPoints()
    b.sep:SetPoint("TOPLEFT", body, "TOPLEFT", 0, y - 1)
    b.sep:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, y - 1)
    y = y - 3
    b.total:Show()
    Place(b.total, body, y)
    Columns(b.total)
    b.total.name:SetText(L.CRAFT_TOTAL)
    b.total.src:SetText("")
    b.total.cost:SetText(Money(c.cost) .. (c.missing > 0 and (ORANGE .. " +?|r") or ""))
    b.total.sell:SetText(c.stockUsed and M(c.erl) or (GREY .. "-|r"))
    y = y - C.ROW_H
    return -y
end

-- Ab 0.12.0 (Wunsch KarloDerBaer): Forevers Haken "Rezept listen" liegt unten im Formular und wurde von der
-- Materialliste ueberdeckt. Er rueckt in die Titelzeile des Blocks hinter "Einkaufsliste". Gefunden wird er als
-- sichtbarer Haken (CheckButton) des Formulars oder der Seite unter den Reagenzien, der waagerecht mit dem Block
-- ueberlappt (der Name des Rahmens ist nicht bekannt). Nur der Anker aendert sich, ist der Block aus, kommt der alte
-- Anker zurueck.
function C.FindListButton(form, anchor, w)
    if C.listBtn then return C.listBtn end
    local al, _, _, ab, asc = Rect(anchor)
    if not al then return nil end
    local ar = al + w * asc
    local found
    local function Check(k)
        if found or type(k) ~= "table" or type(k.GetObjectType) ~= "function" then return end
        if k.GetParent and C.block and k:GetParent() == C.block then return end
        local ok, kind = pcall(k.GetObjectType, k)
        if not ok or kind ~= "CheckButton" or not Visible(k) then return end
        local l, r, t = Rect(k)
        if l and t < ab and r > al and l < ar then found = k end
    end
    local page = rawget(rawget(_G, "ProfessionsFrame") or {}, "CraftingPage")
    for _, p in ipairs({ form, page }) do
        -- GetChildren direkt, nie ueber pcall (siehe C.SideOffset)
        if type(p) == "table" and type(p.GetChildren) == "function" then
            local kids = { p:GetChildren() }
            for i = 1, #kids do Check(kids[i]) end
        end
    end
    if not found then return nil end
    local pts = {}
    local n = found.GetNumPoints and found:GetNumPoints() or 0
    for i = 1, n do pts[i] = { found:GetPoint(i) } end
    C.listBtn, C.listBtnPts = found, pts
    mod:Dbg("Berufsfenster: Haken unten gefunden, rueckt in den Block")
    return found
end

-- Ab 0.14.0 (Wunsch KarloDerBaer): Haken "Einkaufsliste" sieht aus wie Forevers "Rezept listen". Groesse, Bilder des
-- Kastens (Atlas oder Datei) und Schrift samt Farbe der Beschriftung werden einmal vom gefundenen Haken uebernommen.
local TEX = { "Normal", "Pushed", "Highlight", "Checked", "DisabledChecked" }
local function CopyTex(from, to, n)
    local get = from["Get" .. n .. "Texture"]
    if type(get) ~= "function" then return end
    local ok, t = pcall(get, from)
    if not ok or type(t) ~= "table" then return end
    local atlas = t.GetAtlas and select(2, pcall(t.GetAtlas, t))
    local file = not atlas and t.GetTexture and select(2, pcall(t.GetTexture, t))
    if type(atlas) ~= "string" or atlas == "" then atlas = nil end
    if not atlas and file == nil then return end
    local set, getMine = to["Set" .. n .. "Texture"], to["Get" .. n .. "Texture"]
    if type(set) ~= "function" or type(getMine) ~= "function" then return end
    if atlas then
        pcall(set, to, "Interface\\Buttons\\WHITE8X8")
        local _, mine = pcall(getMine, to)
        if type(mine) == "table" and mine.SetAtlas then pcall(mine.SetAtlas, mine, atlas) end
    else
        pcall(set, to, file)
    end
    local _, mine = pcall(getMine, to)
    if type(mine) == "table" and mine.SetAllPoints then pcall(mine.SetAllPoints, mine, to) end
end

local function LabelOf(k)
    for _, key in ipairs({ "Text", "text", "Label", "label" }) do
        local fs = rawget(k, key)
        if type(fs) == "table" and type(fs.GetFont) == "function" then return fs end
    end
    if type(k.GetFontString) == "function" then
        local ok, fs = pcall(k.GetFontString, k)
        if ok and type(fs) == "table" and type(fs.GetFont) == "function" then return fs end
    end
    return nil
end

function C.StyleListCheck(b, k)
    if C.styledFrom == k then return end
    C.styledFrom = k
    local lc, lt = b.listCheck, b.listText
    if k.GetSize then
        local ok, w, h = pcall(k.GetSize, k)
        if ok and Num(w) and Num(h) and w > 0 and h > 0 then lc:SetSize(w, h) end
    end
    for _, n in ipairs(TEX) do CopyTex(k, lc, n) end
    local fs = LabelOf(k)
    if not fs then return end
    local ok, fo = pcall(fs.GetFontObject, fs)
    if ok and fo and lt.SetFontObject then pcall(lt.SetFontObject, lt, fo) end
    local okf, font, size, flags = pcall(fs.GetFont, fs)
    if okf and font and Num(size) and lt.SetFont then pcall(lt.SetFont, lt, font, size, flags) end
    local okc, r, g, bl, a = pcall(fs.GetTextColor, fs)
    if okc and Num(r) then lt:SetTextColor(r, g, bl, a or 1) end
    -- Abstand zwischen Kasten und Text wie beim Vorbild
    local okp, _, rel, _, x = pcall(fs.GetPoint, fs, 1)
    if okp and rel == k and Num(x) then
        lt:ClearAllPoints()
        lt:SetPoint("LEFT", lc, "RIGHT", x, 0)
    end
end

function C.PlaceListButton(b, form, anchor, w)
    local k = C.FindListButton(form, anchor, w)
    if not k then return end
    C.StyleListCheck(b, k)
    local to = (b.listText:IsShown() and b.listText) or b.title
    local _, rel = k:GetPoint(1)
    if rel == to and C.listBtnMoved then return end
    k:ClearAllPoints()
    k:SetPoint("LEFT", to, "RIGHT", 10, 0)
    C.listBtnMoved = true
end

function C.RestoreListButton()
    local k, pts = C.listBtn, C.listBtnPts
    if not (k and pts and C.listBtnMoved) then return end
    k:ClearAllPoints()
    for _, p in ipairs(pts) do k:SetPoint(unpack(p)) end
    C.listBtnMoved = false
end

-- Ab 0.12.0: Bereich mit Bildlauf einpassen. Ab 0.16.0 beginnt er direkt unter der Titelzeile (C.BODY_TOP) und
-- umfasst alles darunter. Passt der Inhalt nicht bis zu den Knoepfen, wird der Bereich so hoch wie der Platz, der
-- Inhalt wird mit Platz fuer die Scrollbar neu gelegt (der Hinweis bricht dann anders um) und scrollt.
-- Bis 0.15.0 lag der Kopf fest ueber dem Bereich. War der Platz darunter kleiner als drei Zeilen, galten trotzdem
-- drei Zeilen, und der Block lief ueber die Knoepfe.
C.BAR_W, C.BODY_TOP = 16, 28
function C.FitBody(b, form, anchor, w, c)
    local h = C.LayoutBody(b, c, w)
    local room = C.BlockRoom(form, anchor, w)
    local avail = room and (room - C.BODY_TOP - 4) or nil   -- Platz unter der Titelzeile
    if avail and avail < C.ROW_H * 2 then avail = C.ROW_H * 2 end
    local scroll = avail ~= nil and h > avail
    local bw = w
    if scroll then
        bw = w - C.BAR_W - 4
        h = C.LayoutBody(b, c, bw)
    end
    local vh = scroll and avail or h
    local sf, body = b.scroll, b.body
    sf:Show()
    sf:ClearAllPoints()
    sf:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -C.BODY_TOP)
    sf:SetSize(bw, vh)
    body:SetSize(bw, h)
    local bar = rawget(sf, "ScrollBar")
    if type(bar) == "table" and bar.SetShown then bar:SetShown(scroll) end
    -- anderes Rezept: wieder oben anfangen
    if b.scrollFor ~= c.r or not scroll then
        b.scrollFor = c.r
        if sf.SetVerticalScroll then sf:SetVerticalScroll(0) end
    end
    if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end
    b.scrolls = scroll
    b:SetHeight(C.BODY_TOP + vh + 4)
end

---------------------------------------------------------------------------
-- Einstellungen: Zahnrad-Menue im Block und Optionsseite (gleiche Liste)
---------------------------------------------------------------------------
function C.MenuSpec()
    local s = {}
    local function T(text) s[#s + 1] = { kind = "title", text = text } end
    local function Chk(key, text, hint) s[#s + 1] = { kind = "check", key = key, text = text, hint = hint } end
    local function Radio(key, text, opts, hint) s[#s + 1] = { kind = "radio", key = key, text = text, opts = opts, hint = hint } end
    T(L.CRAFT_M_LIST)
    Chk("craftList", L.CRAFT_O_LIST, L.CRAFT_O_LIST_HINT)
    Chk("craftListColor", L.CRAFT_O_COLOR, L.CRAFT_O_COLOR_HINT)
    Radio("craftListWhich", L.CRAFT_O_WHICH, { { "all", L.CRAFT_W_ALL }, { "profit", L.CRAFT_W_PROFIT },
        { "top3", L.CRAFT_W_TOP:format(3) }, { "top5", L.CRAFT_W_TOP:format(5) }, { "top10", L.CRAFT_W_TOP:format(10) } })
    Radio("craftListMode", L.CRAFT_O_MODE, { { "money", L.CRAFT_MODE_MONEY }, { "pct", L.CRAFT_MODE_PCT } })
    Chk("craftListBest", L.CRAFT_O_BEST)
    Chk("craftListLoss", L.CRAFT_O_LOSS)
    Chk("craftListUnknown", L.CRAFT_O_UNKNOWN)
    T(L.CRAFT_M_RECIPE)
    Chk("craftBlock", L.CRAFT_O_BLOCK)
    Chk("craftSummary", L.CRAFT_O_SUMMARY)
    Chk("craftColSrc", L.CRAFT_O_SRC)
    Chk("craftColCost", L.CRAFT_O_COST)
    Chk("craftColSell", L.CRAFT_O_SELL)
    Chk("craftHint", L.CRAFT_O_HINT)
    Chk("craftTwinks", L.CRAFT_TWINKS, L.CRAFT_TWINKS_HINT)
    return s
end

function C.Set(key, value)
    mod.db[key] = value
    C.dirty = true
    if C.Frame() or C.Form() then mod:Call("Berufe", C.Tick) end
end

local fallbackMenu

---------------------------------------------------------------------------
-- Einkaufsliste in Broker (ab 0.9.0 Auftrag, ab 0.11.0 Haken statt Knopf mit Menue 1, 5, 10, 20)
---------------------------------------------------------------------------
function C.MatsFor(c)
    local out = {}
    for _, m in ipairs(type(c) == "table" and c.mats or {}) do
        out[#out + 1] = { id = m.id, q = m.q, have = m.have, vendor = m.vendor, ah = m.ah }
    end
    return out
end

-- Broker mit Haken-Schnittstelle (HasOrder, RemoveOrder, ab Broker 0.189), sonst nil
function C.OrderBroker()
    local b = C.Broker()
    if b and type(b.AddOrder) == "function" and type(b.HasOrder) == "function" and type(b.RemoveOrder) == "function" then return b end
    return nil
end

-- Steht das Rezept auf der Einkaufsliste? true, false oder nil (ohne passenden Broker)
function C.OnList(c)
    local b = C.OrderBroker()
    if not (b and type(c) == "table" and (c.r or c.out)) then return nil end
    local ok, n = pcall(b.HasOrder, b, c.r, c.out)
    return ok and n ~= nil or false
end

-- Haken Einkaufsliste: an legt das Rezept mit Menge 0 an, aus nimmt es samt Menge herunter
function C.SetOnList(on)
    local c = C.block and C.block.calc
    local b = C.OrderBroker()
    if type(c) ~= "table" then return false end
    if not b then mod:Print(L.LIST_NO_BROKER); return false end
    local name = (c.out and ns.ItemName(c.out)) or c.name or tostring(c.out or c.r)
    if on then
        if C.ToOrder(b, c) == nil then return false end
    else
        local ok, done = pcall(b.RemoveOrder, b, c.r, c.out)
        if ok and done then mod:Print(L.CRAFT_ORDER_REMOVED:format(name)) end
    end
    C.dirty = true
    if C.Frame() or C.Form() then mod:Call("Berufe", C.Tick) end
    return true
end

-- Rezept als Auftrag an Broker (broker:AddOrder) ohne Anzahl, die Menge stellt man in Broker ein.
-- Rueckgabe: Anzahl in Broker (auch 0) oder nil
function C.ToOrder(b, c)
    local mats = {}
    for _, m in ipairs(C.MatsFor(c)) do
        if m.id and Num(m.q) then mats[#mats + 1] = { id = m.id, q = m.q } end
    end
    if #mats == 0 or not (c.r or c.out) then return nil end
    local name = (c.out and ns.ItemName(c.out)) or c.name or tostring(c.out or c.r)
    local ok, count = pcall(b.AddOrder, b, { r = c.r, out = c.out, name = name, n = c.n, mats = mats })
    count = ok and tonumber(count) or nil
    if not count then mod:Print(L.LIST_NO_BROKER); return nil end
    mod:Print(L.CRAFT_ORDER_ADDED:format(name))
    return count
end

function C.ShowMenu(owner)
    local db = mod.db
    local spec = C.MenuSpec()
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, root)
            for _, it in ipairs(spec) do
                if it.kind == "title" then root:CreateTitle(it.text)
                elseif it.kind == "check" then
                    root:CreateCheckbox(it.text, function() return db[it.key] == true end,
                        function() C.Set(it.key, not (db[it.key] == true)) end)
                elseif it.kind == "radio" then
                    local sub = root:CreateButton(it.text)
                    for _, o in ipairs(it.opts) do
                        sub:CreateRadio(o[2], function() return db[it.key] == o[1] end, function() C.Set(it.key, o[1]) end)
                    end
                end
            end
            root:CreateDivider()
            root:CreateButton(L.CRAFT_M_OPTIONS, function() mod:OpenOptions() end)
        end)
    elseif UIDropDownMenu_Initialize and ToggleDropDownMenu then
        if not fallbackMenu then
            fallbackMenu = CreateFrame("Frame", "PeonProfessionCraftMenu", UIParent, "UIDropDownMenuTemplate")
        end
        UIDropDownMenu_Initialize(fallbackMenu, function(_, level)
            local function Add(info) UIDropDownMenu_AddButton(info, level) end
            for _, it in ipairs(spec) do
                local info = UIDropDownMenu_CreateInfo()
                if it.kind == "title" then
                    info.text, info.isTitle, info.notCheckable = it.text, true, true
                    Add(info)
                elseif it.kind == "check" then
                    info.text, info.checked, info.isNotRadio, info.keepShownOnClick = it.text, db[it.key] == true, true, true
                    info.func = function() C.Set(it.key, not (db[it.key] == true)) end
                    Add(info)
                else
                    info.text, info.disabled, info.notCheckable = it.text .. ":", true, true
                    Add(info)
                    for _, o in ipairs(it.opts) do
                        local oi = UIDropDownMenu_CreateInfo()
                        oi.text, oi.checked = "   " .. o[2], db[it.key] == o[1]
                        oi.func = function() C.Set(it.key, o[1]) end
                        Add(oi)
                    end
                end
            end
            local info = UIDropDownMenu_CreateInfo()
            info.text, info.notCheckable, info.func = L.CRAFT_M_OPTIONS, true, function() mod:OpenOptions() end
            Add(info)
        end, "MENU")
        ToggleDropDownMenu(1, nil, fallbackMenu, owner, 0, 0)
    else
        mod:OpenOptions()
    end
end

-- Kennung der Einstellungen: aendert sich etwas (auch auf der Optionsseite), wird neu gerechnet
function C.Sig()
    local db, t = DB(), {}
    for _, it in ipairs(C.MenuSpec()) do
        if it.key then t[#t + 1] = tostring(db[it.key]) end
    end
    return table.concat(t, ",")
end

---------------------------------------------------------------------------
-- Takt, solange das Berufsfenster offen ist
---------------------------------------------------------------------------
function C.Tick()
    local sig = C.Sig()
    if sig ~= C.sig then C.sig = sig; C.dirty = true end
    local now = GetTime and GetTime() or 0
    if C.needRead and now - (C.readAt or -99) >= C.READ_GAP then
        C.ReadAll()
        C.dirty = true
    end
    if C.dirty then
        C.dirty = false
        C.Compute()
        C.Update()
    elseif C.redraw then
        -- ab 0.12.0: nur ein Name kam nach, Block neu zeichnen ohne alles neu zu rechnen
        C.Update()
    end
    C.redraw = false
    C.WidenList()
    C.DecorateList()
end

-- Ab 0.19.0 (Wunsch KarloDerBaer): Fuer die Spalte Gewinn wird die Rezeptliste um C.LIST_EXTRA breiter, das Fenster
-- ebenso, das Formular rechts rueckt mit. Das Spiel setzt die Breite des Fensters beim Wechsel der Reiter neu, darum
-- prueft der Takt sie. Ist die Spalte aus (craftList), kommen die alten Breiten zurueck.
C.LIST_EXTRA = 60
function C.WidenList()
    local f = rawget(_G, "ProfessionsFrame")
    local page = type(f) == "table" and rawget(f, "CraftingPage")
    local rl = type(page) == "table" and rawget(page, "RecipeList")
    if type(rl) ~= "table" or not (rl.GetWidth and rl.SetWidth and f.GetWidth and f.SetWidth) or not Visible(rl) then return end
    local on = IsOn("craftList")
    local ok, rw, fw = pcall(function() return rl:GetWidth(), f:GetWidth() end)
    if not (ok and Num(rw) and Num(fw) and rw > 0 and fw > 0) then return end
    if not C.listBase then C.listBase = rw end
    local want = C.listBase + (on and C.LIST_EXTRA or 0)
    if math.abs(rw - want) > 0.5 then rl:SetWidth(want) end
    -- Fenster: was das Spiel setzt, plus die Spalte (C.frameWide = Breite, die Profession zuletzt gesetzt hat)
    if on then
        if not (C.frameWide and math.abs(fw - C.frameWide) <= 0.5) then
            C.frameWide = fw + C.LIST_EXTRA
            f:SetWidth(C.frameWide)
        end
    elseif C.frameWide then
        if math.abs(fw - C.frameWide) <= 0.5 then f:SetWidth(fw - C.LIST_EXTRA) end
        C.frameWide = nil
    end
end

function C.Driver()
    local f = rawget(_G, "ProfessionsFrame")
    if C.driver or type(f) ~= "table" then return end
    local d = CreateFrame("Frame", nil, f)
    d.t = 0
    d:SetScript("OnUpdate", function(self, el)
        self.t = self.t + (tonumber(el) or 0)
        if self.t < 0.1 then return end
        self.t = 0
        mod:Call("Berufe", C.Tick)
    end)
    C.driver = d
    -- Zeilen der Rezeptliste sofort beschriften, wenn das Spiel sie (neu) belegt
    local sb = C.ListBox()
    if sb and ScrollUtil and type(ScrollUtil.AddInitializedFrameCallback) == "function" then
        pcall(ScrollUtil.AddInitializedFrameCallback, sb, function(_, row) mod:Call("Berufe", C.DecorateRow, row, true) end, C, false)
    end
end

-- /broker pruefen beruf: Aufbau des Berufsfensters (fuer die Anpassung an Forever)
function C.Probe()
    local out = {}
    local function Add(t) out[#out + 1] = t end
    local f = rawget(_G, "ProfessionsFrame")
    Add("ProfessionsFrame: " .. (type(f) == "table" and (Visible(f) and "sichtbar" or "versteckt") or "fehlt"))
    local page = type(f) == "table" and rawget(f, "CraftingPage")
    local form = type(page) == "table" and rawget(page, "SchematicForm")
    Add("SchematicForm: " .. (type(form) == "table" and (Visible(form) and "sichtbar" or "versteckt") or "fehlt"))
    if type(form) == "table" then
        local keys = {}
        for k, v in pairs(form) do
            if type(k) == "string" and type(v) == "table" and type(v.GetObjectType) == "function" then
                local _, _, t, bo = Rect(v)
                keys[#keys + 1] = k .. (Visible(v) and "" or "(aus)") .. (t and bo and ("@" .. math.floor(t) .. "/" .. math.floor(bo)) or "")
            end
        end
        table.sort(keys)
        Add("Teile: " .. table.concat(keys, " "))
        local a = C.ReagentAnchor(form)
        Add("Anker: " .. (a and (a == rawget(form, "Reagents") and "Reagents" or "OptionalReagents") or "keiner"))
    end
    local sb = C.ListBox()
    local n, hit = 0, 0
    if sb and type(sb.ForEachFrame) == "function" then
        pcall(sb.ForEachFrame, sb, function(row) n = n + 1; if RowRecipeID(row) then hit = hit + 1 end end)
    end
    Add("Rezeptliste: " .. (sb and (n .. " Zeilen, " .. hit .. " mit Rezept") or "fehlt"))
    -- ab 0.20.0: erste Ueberschrift der Liste (fuer einzeilige Ueberschriften, C.FitCategory)
    local cat
    if sb and type(sb.ForEachFrame) == "function" then
        pcall(sb.ForEachFrame, sb, function(row) if not cat and not RowRecipeID(row) then cat = row end end)
    end
    if cat then
        local l = C.CatLabel(cat)
        local parts = { "Ueberschrift: Label " .. (rawget(cat, "Label") and "ja" or "nein") }
        if l then
            local ok, font, size = pcall(l.GetFont, l)
            local function V(fn) local o, v = pcall(fn, l) return o and tostring(v) or "?" end
            parts[#parts + 1] = "Text \"" .. tostring(TextOf(l)) .. "\""
            parts[#parts + 1] = "Breite " .. (l.GetWidth and V(l.GetWidth) or "?")
            parts[#parts + 1] = "Textbreite " .. ((l.GetUnboundedStringWidth or l.GetStringWidth) and V(l.GetUnboundedStringWidth or l.GetStringWidth) or "?")
            parts[#parts + 1] = "Schrift " .. (ok and tostring(size) or "?")
            parts[#parts + 1] = "Umbruch " .. (l.CanWordWrap and V(l.CanWordWrap) or "?")
            parts[#parts + 1] = "Zeilen " .. (l.GetNumLines and V(l.GetNumLines) or "?")
            local d = C.cats[cat]
            parts[#parts + 1] = "gesetzt " .. tostring(d and d.set)
        else
            parts[#parts + 1] = "keine Schrift gefunden"
        end
        Add(table.concat(parts, ", "))
    end
    if ns.Measure and ns.Measure.ProbeLines then for _, l in ipairs(ns.Measure.ProbeLines()) do Add(l) end end
    if ns.Cooldowns then for _, l in ipairs(ns.Cooldowns.ProbeLines()) do Add(l) end end   -- ab 0.15.0
    Add("Gewaehlt: " .. tostring(C.SelectedRecipe()) .. ", Rezepte gelesen: " .. #(C.open or {}))
    if type(mod.acc) == "table" then mod.acc.craftProbe = out end
    for _, t in ipairs(out) do mod:Print(t) end
end
