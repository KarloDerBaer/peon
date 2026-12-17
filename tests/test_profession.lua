-- Stub-Test fuer Peon + Peon_Profession: Lesen des Berufsfensters, Kosten und Gewinn ueber ein nachgebautes
-- Broker-Modul, Codex, Sammelstellen, Rezepte der Freunde, Alt + Klick, Fenster und Knopf ohne Fehler.
-- Ab 0.12.0 ohne die Guides zum Leveln (Routen, Plan, Reiter Guide, Route, Material, Verlauf, Leiste, Meilensteine).
local out = {}
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t+1] = tostring((select(i, ...))) end out[#out+1] = table.concat(t, " "); io.write("  > ", out[#out], "\n") end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function GetLocale() return os.getenv("LOC") or "deDE" end
local now = 100
function GetTime() return now end
date = os.date
function InCombatLockdown() return false end
function UnitAffectingCombat() return false end
function UnitFactionGroup() return "Horde" end
SlashCmdList = {}
UISpecialFrames = {}
local function TocMeta(dir) local m = {} local f = io.open(dir .. "/" .. dir .. ".toc") if f then for l in f:lines() do local k, v = l:match("^##%s*([%w%-]+):%s*(.-)%s*$") if k then m[k] = v end end f:close() end return m end
local meta = { Peon = TocMeta("Peon"), Peon_Profession = TocMeta("Peon_Profession") }
C_AddOns = { GetAddOnMetadata = function(a, f) return meta[a] and meta[a][f] end,
  IsAddOnLoaded = function() return true end, GetNumAddOns = function() return 2 end,
  GetAddOnInfo = function(i) return ({ "Peon", "Peon_Profession" })[i] end }
local allFrames = {}
local function W()
  local o = { scripts = {}, w = 0, h = 0, shown = true, events = {}, unitev = {}, points = {} }
  local m = {}
  function m.SetSize(s, w, h) s.w, s.h = w, h end
  function m.SetHeight(s, h) s.h = h end
  function m.SetWidth(s, w) s.w = w end
  function m.GetHeight(s) return s.h end
  function m.GetWidth(s) return s.w end
  function m.GetStringHeight() return 12 end
  function m.SetScript(s, n, f) s.scripts[n] = f end
  function m.HookScript(s, n, f) s.scripts[n] = f end
  function m.GetScript(s, n) return s.scripts[n] end
  function m.SetText(s, t) s.text = t end
  function m.GetText(s) return s.text end
  function m.SetChecked(s, v) s.checked = v end
  function m.GetChecked(s) return s.checked end
  function m.SetValue(s, v) s.value = v; if s.scripts.OnValueChanged then s.scripts.OnValueChanged(s, v) end end
  function m.IsShown(s) return s.shown end
  function m.Show(s) s.shown = true; if s.scripts.OnShow then s.scripts.OnShow(s) end end
  function m.Hide(s) s.shown = false end
  function m.SetShown(s, v) if v then s.shown = true else s.shown = false end end
  function m.SetEnabled(s, v) s.enabled = v end
  function m.SetAlpha(s, a) s.alpha = a end
  function m.SetTexture(s, t) s.tex = t end
  function m.SetColorTexture(s, ...) s.color = { ... } end
  function m.SetStatusBarColor(s, ...) s.color = { ... } end
  function m.SetPoint(s, ...) s.points[#s.points+1] = { ... } end
  function m.GetPoint(s) local p = s.points[1] if p then return p[1], nil, p[3], p[4], p[5] end end
  function m.ClearAllPoints(s) s.points = {} end
  function m.RegisterEvent(s, e) s.events[e] = true end
  function m.RegisterUnitEvent(s, e) s.unitev[e] = true end
  function m.UnregisterAllEvents(s) s.events = {}; s.unitev = {} end
  function m.GetThumbTexture() return true end
  function m.CreateFontString() return W() end
  function m.CreateTexture() return W() end
  function m.CreateMaskTexture() return W() end
  function m.GetStatusBarTexture() return W() end
  function m.GetFontString() return nil end
  return setmetatable(o, { __index = function(_, k) if m[k] then return m[k] end if type(k) == "string" and k:match("^%u") and k ~= "Low" and k ~= "High" and k ~= "Text" then return function() end end end })
end
function CreateFrame(kind) local f = W(); f.kind = kind; allFrames[#allFrames+1] = f; return f end
UIParent = W()
Minimap = W()
local cats = {}
Settings = { RegisterCanvasLayoutCategory = function(p, n) local c = { name = n, subs = {}, GetID = function() return n end } cats[n] = c return c end,
  RegisterCanvasLayoutSubcategory = function(par, p, n) table.insert(par.subs, n) return { GetID = function() return par.name .. "/" .. n end } end,
  RegisterAddOnCategory = function(c) c.registered = true end,
  OpenToCategory = function(id) print("OPEN " .. id) end }
C_Timer = { After = function(_, fn) fn() end }

-- Spieldaten: Gegenstaende, Berufe, Berufsfenster
local NAMES = { [2447] = "Friedensblume", [765] = "Silberblatt", [2449] = "Erdwurzel", [3371] = "Leere Phiole",
  [5997] = "Elixier der schwachen Verteidigung", [2458] = "Elixier der schwachen Seelenstaerke", [2770] = "Kupfererz" }
local bags = { [2447] = 30, [2449] = 14 }
C_Item = {
  GetItemInfo = function(id) if NAMES[id] then return NAMES[id], nil, 1 end end,
  GetItemIconByID = function(id) return 1000 + id end,
  GetItemCount = function(id) return bags[id] or 0 end,
  RequestLoadItemDataByID = function() end,
}
C_Spell = { GetSpellName = function(id) return "Zauber " .. id end, GetSpellTexture = function() return 1 end }
C_Map = { GetMapInfo = function(id) return { name = "Karte " .. id } end }
local profs = { { "Alchimie", 87, 150, 171 }, { "Bergbau", 40, 75, 186 } }
function GetProfessions() return 1, 2 end
function GetProfessionInfo(i) local p = profs[i] return p[1], "icon", p[2], p[3], 0, 0, p[4] end

local recipes = {
  [101] = { name = "Elixier der schwachen Verteidigung", out = 5997, c = 2, m = { { 765, 1 }, { 2447, 1 }, { 3371, 1 } } },
  [102] = { name = "Elixier der schwachen Seelenstaerke", out = 2458, c = 0, m = { { 2449, 2 }, { 2447, 1 }, { 3371, 1 } } },
  [103] = { name = "Teurer Trank", out = 9999, c = 0, m = { { 765, 5 } } },
  [104] = { name = "Gelber Trank", out = 9998, c = 1, m = { { 2447, 1 } } },
}
local tsSkill = 87
local opened
C_TradeSkillUI = {
  GetBaseProfessionInfo = function() return { professionID = 171, professionName = "Alchimie", skillLevel = tsSkill, maxSkillLevel = 150 } end,
  GetAllRecipeIDs = function() return { 101, 102, 103, 104, 105 } end,
  GetRecipeInfo = function(id)
    if id == 105 then return { recipeID = 105, learned = false, name = "Unbekannt" } end
    local r = recipes[id]
    return { recipeID = id, learned = true, name = r.name, relativeDifficulty = r.c }
  end,
  GetRecipeSchematic = function(id)
    local r = recipes[id]
    local slots = {}
    for _, m in ipairs(r.m) do slots[#slots + 1] = { reagentType = 1, required = true, quantityRequired = m[2], reagents = { { itemID = m[1] } } } end
    return { outputItemID = r.out, quantityMin = 1, quantityMax = 1, reagentSlotSchematics = slots, name = r.name }
  end,
  OpenRecipe = function(id) opened = id end,
}

local function fire(e, ...) for _, f in ipairs(allFrames) do if f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f, e, ...) end end end
local function load(dir, addon) local ns = {} for l in io.lines(dir .. "/" .. dir .. ".toc") do if l:match("%.lua$") then assert(loadfile(dir .. "/" .. l))(addon, ns) end end return ns end
local function check(c, m) if not c then error("FEHLER: " .. m, 2) end print("ok  " .. m) end

load("Peon", "Peon")
fire("ADDON_LOADED", "Peon")

-- Nachgebautes Broker-Modul mit der neuen Schnittstelle (ab Broker 0.94)
local listCalls = {}
local fb = Peon:NewModule("Peon_FakeBroker", { key = "broker", title = "Broker", db = "FakeBrokerDB", defaults = {} })
local PRICES = { [765] = 50, [2447] = 20, [2449] = 40, [3371] = 4 }
local AH = { [765] = 50, [2447] = 20, [2449] = 40, [3371] = 6, [3001] = 10, [3002] = 30 }
local VEND = { [3371] = 4 }
local VALUE = { [3100] = 500, [3200] = 20, [2458] = 100 }
function fb:BuyPrice(id)
  local ah, vp = AH[id], VEND[id]
  if vp and (not ah or vp <= ah) then return vp, "vendor", ah, vp, "seen", "Gretta" end
  if ah then return ah, "ah", ah, vp end
  return nil, "none", ah, vp
end
function fb:AhPrice(id) return AH[id] end
function fb:ItemValue(id, n) local v = VALUE[id] or AH[id] return v and math.floor(v * (n or 1) * 0.95) or nil end
function fb:AddToList(name, mats, keepMax) listCalls[#listCalls + 1] = { name = name, mats = mats, keepMax = keepMax } return #mats end
fire("ADDON_LOADED", "Peon_FakeBroker")
-- Einstellungen des Berufsfensters lagen bis Broker 0.94 in PeonBrokerDB
PeonBrokerDB = { craftListMode = "pct", craftHint = false, keepAllChars = true }
function hooksecurefunc() end

local ns = load("Peon_Profession", "Peon_Profession")
fire("ADDON_LOADED", "Peon_Profession")
local mod = ns.mod
check(mod.initialized and mod.page, "Modul + Optionsseite")
-- ab 0.12.0 (Guides entfernt): keine Reiter mehr, ein Knopf, vier Schalter mit Tooltip
do
  local p = mod.page
  local checks, buttons = 0, 0
  for _, c in ipairs(p.controls) do
    if c.button then buttons = buttons + 1 end
    if c.key == nil and c.label and not c.button and c.hint then checks = checks + 1 end
  end
  check(not (p.tabList and #p.tabList > 0) and buttons == 1 and checks == 7, "0.12.0: keine Reiter, ein Knopf, vier Schalter mit Tooltip, ab 0.15.0 drei fuer Abklingzeiten (" .. checks .. ")")
end
fire("PLAYER_LOGIN")
check(cats.Peon and cats.Peon.subs[#cats.Peon.subs - 1] == "Profession" and cats.Peon.subs[#cats.Peon.subs] == "Profile", "Seite unter Peon > Profession, danach die Profile des Kerns")
check(mod.db.craftListMode == "pct" and mod.db.craftHint == false and mod.db.craftTwinks == true and mod.db.craftMigrated == true
    and mod.db.craftBlock == true, "0.2.0: Einstellungen des Berufsfensters einmal von Broker uebernommen")
mod.db.craftListMode, mod.db.craftHint, mod.db.craftTwinks = "money", true, false

-- 0.12.0: Guides entfernt, Daten fuer den Codex bleiben
check(ns.Guide == nil and ns.Routes == nil and ns.Smelt == nil and ns.History == nil, "0.12.0: Guide, Routen, Verhuetten-Route und Verlauf entfernt")
check(mod:Step(171, 87) == nil, "0.12.0: mod:Step liefert nil")
check(mod.db.craftBar == nil and mod.db.stepSound == nil and mod.db.windowTab == nil and mod.db.histDays == nil
    and mod.db.craftGuideMark == nil and mod.db.target == nil, "0.12.0: Einstellungen der Guides werden nicht mehr angelegt")
check(type(ns.CodexRecipes[171]) == "table" and #ns.CodexRecipes[171] > 5 and #ns.CodexRecipes[186] == 9, "0.12.0: Rezeptliste fuer den Codex, Bergbau mit Verhuetten")
for key, list in pairs(ns.CodexRecipes) do
  for i, s in ipairs(list) do
    assert(ns.PROFS[key] and type(s.skill) == "number" and (s.item or s.spell) and s.n == nil and s.to == nil and s.from == nil,
        "Rezept " .. key .. "/" .. i .. " gueltig, ohne Mengen zum Leveln")
  end
end
for key, list in pairs(ns.CodexGather) do
  for i, s in ipairs(list) do assert(#s.items > 0 and s.A and s.H and type(s.skill) == "number", "Sammelgebiet " .. key .. "/" .. i) end
end
for _, s in ipairs(ns.CodexRecipes[186]) do assert(ns.Learn[s.spell], "Verhuetten mit Lernstufe") end
check(ns.CodexGather[186] and ns.CodexGather[182] and ns.CodexGather[393] and ns.CodexGather[356] == nil, "0.12.0: Sammelgebiete fuer Bergbau, Kraeuter, Kuerschnerei")
check(ns.RecipeName(5997) == "Elixier der schwachen Verteidigung" and ns.RecipeName(nil, 3170) == "Zauber 3170"
    and ns.RecipeIcon(5997) == 6997 and #ns.MatsOf({ m = { 765, 1, 2447, 2 } }) == 2 and ns.MatsOf({ m = { 765, 1 } })[1].q == 1,
    "0.12.0: Namen, Symbole und Material ohne Guide.lua")

-- Berufsfenster lesen (TRADE_SKILL_SHOW)
fire("TRADE_SKILL_SHOW")
local known = mod.db.known[171]
check(known and known[101] and known[101].out == 5997 and known[101].c == 2, "Rezept mit Ergebnis und Farbe gelesen")
check(known[105] == nil, "nicht erlerntes Rezept nicht gemerkt")
check(known[102].m[1] == 2449 and known[102].m[2] == 2, "Material aus dem Berufsfenster")
check(mod.db.colors == nil, "0.12.0: keine Farben mehr gemessen")
check(PeonProfessionCharDB.known ~= nil and ns.Known(171) == known and next(ns.Known(999)) == nil, "erlernte Rezepte je Charakter")

-- 0.12.0: keine Messung der Punkte mehr, eine neue Stufe zeichnet nur neu
now = 200
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 102)
profs[1][2] = 88
now = 205
fire("SKILL_LINES_CHANGED")
profs[1][2] = 89
fire("SKILL_LINES_CHANGED")
check(mod.db.ups == nil and ns.Measure.Report == nil and ns.Measure.OnCast == nil, "0.12.0: keine Messung der Punkte, kein /prof messungen")

-- Fenster: nur noch der Codex
ns.Window.Open()
check(ns.Window.IsOpen(), "Fenster offen")
check(ns.Window.prof and ns.Window.prof.key == 171, "erster nicht fertiger Beruf gewaehlt")
check(ns.Window.title.text:find("Alchimie", 1, true) and ns.Window.title.text:find("89", 1, true), "Kopf mit Beruf und Stufe")
check(ns.Window.tabs == nil and ns.Window.cxRecipes ~= nil and ns.Window.cxRecPanel.shown, "0.12.0: Fenster zeigt den Codex ohne Reiter")
check(ns.Window.target == nil and ns.Window.btnTarget == nil and ns.Window.btnStep == nil and ns.Window.plan == nil
    and ns.Window.Select == nil and ns.Window.ToList == nil, "0.12.0: kein Ziel, keine Knoepfe fuer die Einkaufsliste, kein Plan")
-- alle Berufe
mod.db.showAll = true
ns.Window.Refresh()
local all = ns.Window.ProfList()
check(#all == 12, "0.2.0: alle 12 Berufe")
ns.Window.Open(202)
check(ns.Window.prof.key == 202 and not ns.Window.prof.learned, "0.2.0: nicht gelernter Beruf")
mod.db.showAll = false
ns.Window.Open(186)
check(ns.Window.prof.key == 186, "Sammelberuf gewaehlt")

-- Knopf am Berufsfenster, keine Guide-Leiste mehr
ProfessionsFrame = W()
ProfessionsFrame.TitleContainer = { TitleText = W() }
ProfessionsFrame.CloseButton = W()
tsSkill = 40
ns.CraftBar.Update()
check(ns.CraftBar.frame == nil and ns.CraftBar.Select == nil and ns.CraftBar.Create == nil, "0.12.0: keine Guide-Leiste ueber dem Berufsfenster")
local tb = ns.CraftBar.title
check(tb and tb.shown and tb.points[1][2] == ProfessionsFrame.CloseButton and tb.points[1][1] == "RIGHT" and tb.text == "Peon Profession", "0.2.1: roter Knopf mit Text rechts in der Titelleiste")
local wasOpen0 = ns.Window.IsOpen()
tb.scripts.OnClick(tb)
check(ns.Window.IsOpen() ~= wasOpen0, "0.2.0: Knopf schaltet das Fenster")
mod.db.titleButton = false
ns.CraftBar.Update()
check(not tb.shown, "0.2.0: Knopf abschaltbar")
mod.db.titleButton = true

-- Berufsfenster: Kosten und Gewinn (ab 0.2.0 aus Broker), Goldmuenze
;(function()
  local Cr = ns.Craft
  local SCH = {
    [11] = { outputItemID = 3100, quantityMin = 1, quantityMax = 1, name = "Hemd",
             reagentSlotSchematics = { { reagents = { { itemID = 3002 } }, quantityRequired = 1, reagentType = 1, required = true },
                                       { reagents = { { itemID = 3001 } }, quantityRequired = 4, reagentType = 1, required = true },
                                       { reagents = { { itemID = 9999 } }, quantityRequired = 1, reagentType = 0, required = false } } },
    [12] = { outputItemID = 3200, quantityMin = 2, quantityMax = 2, name = "Lappen",
             reagentSlotSchematics = { { reagents = { { itemID = 3001 } }, quantityRequired = 5, reagentType = 1, required = true } } },
  }
  for id, s in pairs(SCH) do recipes[id] = { name = s.name, out = s.outputItemID, c = 3, m = {} } end   -- grau: kein Ersatz
  local keepSch = C_TradeSkillUI.GetRecipeSchematic
  C_TradeSkillUI.GetRecipeSchematic = function(id) return SCH[id] or keepSch(id) end
  C_TradeSkillUI.GetAllRecipeIDs = function() return { 101, 102, 103, 104, 11, 12 } end
  local MINE = { [3001] = { 2, 1 } }
  local keepCount = C_Item.GetItemCount
  C_Item.GetItemCount = function(id, bank) local s = MINE[id] if not s then return keepCount(id) end return bank and (s[1] + s[2]) or s[1] end
  local COST, OTH = { [3001] = 5 }, { [3001] = 10 }
  local ledger = { StockOthers = function(_, id) return OTH[id] or 0 end, Cost = function(_, id) return COST[id] end,
    Stock = function() return 15, { warband = 3, chars = { { name = "Borin Stein", places = { bank = 7 } } } } end }
  local savedGM = Peon.GetModule
  Peon.GetModule = function(self, k) if k == "ledger" then return ledger end return savedGM(self, k) end
  mod.db.craftTwinks = true
  local function Vis(f) f.IsVisible = function(s) return s.shown end return f end
  local form = Vis(CreateFrame("Frame"))
  form.Reagents = Vis(CreateFrame("Frame"))
  local selected = 11
  form.GetRecipeInfo = function() return { recipeID = selected } end
  local function RowFor(id)
    local r = CreateFrame("Button")
    r.Label = CreateFrame("FontString")
    r.Label.SetVertexColor = function(s, ...) s.color = { ... } end
    r.Label.GetVertexColor = function(s) return unpack(s.color or { 1, 0.82, 0 }) end
    r.GetElementData = function() return { GetData = function() return id and { recipeInfo = { recipeID = id } } or { categoryInfo = {} } end } end
    return r
  end
  local rows = { RowFor(nil), RowFor(11), RowFor(12), RowFor(102) }
  local sb = { ForEachFrame = function(_, fn) for _, r in ipairs(rows) do fn(r) end end }
  ProfessionsFrame = Vis(W())
  ProfessionsFrame.CraftingPage = { SchematicForm = form, RecipeList = { ScrollBox = sb } }
  tsSkill = 40
  fire("TRADE_SKILL_SHOW")
  Cr.dirty = true
  Cr.Tick()
  local c = Cr.calc[3100]
  check(c and c.cost == 50 and #c.lines == 2 and c.lines[1].src == "ah" and c.lines[1].cost == 30
      and c.lines[2].src == "stock" and c.lines[2].n == 4 and c.lines[2].cost == 20,
      "Hemd: Faden im AH 30c, 4 Stoff aus dem Vorrat zu Kosten laut Ledger 20c (" .. tostring(c and c.cost) .. ")")
  check(c.value == 475 and c.profit == 425 and c.mats[2].have == 13, "Hemd: Ertrag, Gewinn, Vorrat mit Twinks")
  check(Cr.calc[3200].sellBetter, "Lappen: Material verkaufen bringt mehr")
  -- Rezeptliste: Gewinn, Goldmuenze am besten Rezept (ab 0.12.0 ohne gruenen Pfeil)
  check(not Cr.deco[rows[1]], "Kategorie-Zeile bleibt leer")
  local d11, d12, dg = Cr.deco[rows[2]], Cr.deco[rows[3]], Cr.deco[rows[4]]
  -- ab 0.20.0: Namen in normaler Farbe, Faerben nur als Option
  check(mod.db.craftListColor == false and not rows[2].Label.color and Cr.deco[rows[2]].fs.shown, "0.20.0: Name in normaler Farbe, Spalte Gewinn steht")
  Cr.Set("craftListColor", true)
  -- ab 0.12.0: Name gefaerbt, ab 0.19.0 steht der Betrag wieder immer (Spalte Gewinn)
  check(d11 and d11.fs.shown and d11.fs.text:find("60e060", 1, true) and rows[2].Label.color[2] > 0.8 and rows[2].Label.color[1] < 0.5,
      "0.19.0: Name gruen, Betrag in der Spalte Gewinn")
  check(d12 and d12.fs.shown and rows[3].Label.color[1] == 1 and rows[3].Label.color[2] == 0.6, "0.12.0: Name orange, wenn Verkaufen mehr bringt")
  check(Cr.best == 3100 and d11.coin.shown and not d12.coin.shown, "0.2.0: Goldmuenze am besten Rezept")
  check(d11.coin.points[1][2] == d11.fs and d11.coin.points[1][3] == "LEFT", "0.2.0: Muenze direkt vor dem Gewinn")
  rows[2].scripts.OnEnter(rows[2])
  rows[2].scripts.OnLeave(rows[2])
  check(d11.fs.shown, "0.19.0: Betrag bleibt, wenn die Maus die Zeile verlaesst")
  -- ab 0.19.0: Name endet vor der Spalte
  rows[2].Label.w = 250
  rows[2].Label.GetRight = function(s) return 50 + s.w end
  rows[2].Label.GetWidth = function(s) return s.w or 250 end
  d11.fs.GetLeft = function() return 260 end
  Cr.DecorateRow(rows[2])
  check(rows[2].Label.w == 250 - 40 - 6, "0.19.0: Name endet vor dem Betrag (" .. tostring(rows[2].Label.w) .. ")")
  -- ab 0.19.0: Ueberschrift einzeilig, zu lange mit kleinerer Schrift
  local cl = rows[1].Label
  cl.GetFont = function(s) return "F", s.fs or 16, "" end
  cl.SetFont = function(s, _, n) s.fs = n end
  cl.SetWordWrap = function(s, v) s.wrap = v end
  cl.GetWidth = function() return 200 end
  cl.GetStringWidth = function(s) return 240 * (s.fs or 16) / 16 end
  cl.GetUnboundedStringWidth = cl.GetStringWidth
  Cr.DecorateRow(rows[1], true)
  check(cl.wrap == false and math.abs(cl.fs - 16 * 200 / 240) < 0.2, "0.19.0: lange Ueberschrift einzeilig mit kleinerer Schrift (" .. tostring(cl.fs) .. ")")
  cl.GetStringWidth = function(s) return 120 * (s.fs or 16) / 16 end
  cl.GetUnboundedStringWidth = cl.GetStringWidth
  Cr.DecorateRow(rows[1])
  check(cl.fs == 16, "0.19.0: kurze Ueberschrift wieder in voller Groesse")
  cl.GetStringWidth = function(s) return 900 * (s.fs or 16) / 16 end
  cl.GetUnboundedStringWidth = cl.GetStringWidth
  Cr.DecorateRow(rows[1])
  check(math.abs(cl.fs - 16 * Cr.CAT_MIN_SCALE) < 0.01, "0.19.0: Schrift hoechstens bis zur Untergrenze kleiner")
  cl.GetFont, cl.SetFont, cl.SetWordWrap, cl.GetWidth, cl.GetStringWidth, cl.GetUnboundedStringWidth = nil, nil, nil, nil, nil, nil
  -- ab 0.19.0: Liste und Fenster breiter, auch nachdem das Spiel die Breite neu setzt, aus: alte Breiten
  local rl = ProfessionsFrame.CraftingPage.RecipeList
  local fwid = 900
  rl.w, rl.shown, rl.IsVisible = 274, true, function() return true end
  rl.GetWidth = function(s) return s.w end
  rl.SetWidth = function(s, v) s.w = v end
  ProfessionsFrame.GetWidth = function() return fwid end
  ProfessionsFrame.SetWidth = function(_, v) fwid = v end
  Cr.Tick()
  check(rl.w == 274 + Cr.LIST_EXTRA and fwid == 900 + Cr.LIST_EXTRA, "0.19.0: Rezeptliste und Fenster breiter")
  Cr.Tick()
  check(rl.w == 274 + Cr.LIST_EXTRA and fwid == 900 + Cr.LIST_EXTRA, "0.19.0: nicht doppelt breiter")
  fwid = 900
  Cr.Tick()
  check(fwid == 900 + Cr.LIST_EXTRA, "0.19.0: setzt das Spiel die Breite neu, wieder breiter")
  Cr.Set("craftList", false)
  Cr.Tick()
  check(rl.w == 274 and fwid == 900, "0.19.0: Spalte aus, alte Breiten")
  Cr.Set("craftList", true)
  Cr.Tick()
  rl.GetWidth, rl.SetWidth, ProfessionsFrame.GetWidth, ProfessionsFrame.SetWidth = nil, nil, nil, nil
  check(not rows[1].Label.color, "0.12.0: Kategorie-Zeile behaelt ihre Farbe")
  check(Cr.guideID == nil and Cr.GuideRecipe == nil and d11.arrow == nil and (dg == nil or dg.arrow == nil), "0.12.0: kein gruener Pfeil am Rezept des Guides")
  Cr.Set("craftListBest", false)
  check(not d11.coin.shown, "Muenze abschaltbar")
  Cr.Set("craftListBest", true)
  Cr.Set("craftListMode", "pct")
  check(d11.fs.text:find("%%"), "Liste in Prozent vom Material")
  Cr.Set("craftListMode", "money")
  Cr.Set("craftList", false)
  check(rows[2].Label.color[1] == 1 and rows[2].Label.color[2] == 0.82, "0.12.0: ausgeschaltet bekommt der Name seine alte Farbe zurueck")
  Cr.Set("craftList", true)
  -- Block unter den Reagenzien
  local b = Cr.block
  check(b and b.shown and b.points[1][2] == form.Reagents, "Block unter den Reagenzien")
  -- ab 0.12.0: Materialliste zu Beginn zugeklappt, zu steht die Summe der Kosten, Hinweis ueber der Liste
  check(mod.db.craftMatOpen == false and b.matHead.shown and not b.head.shown and not b.total.shown and b.matHead.sum.text == "50c",
      "0.12.0: Materialliste zugeklappt mit Summe")
  check(b.hint.shown and b.hint.points[1][2] == b.body and b.hint.points[1][5] > b.matHead.points[1][5], "0.12.0: Hinweis ueber der Materialliste")
  local hClosed = b.h
  b.matHead.scripts.OnClick(b.matHead)
  check(mod.db.craftMatOpen == true and b.scroll.shown and b.head.shown and b.matHead.sum.text == "" and b.h > hClosed,
      "0.12.0: Klick klappt die Materialliste auf (gemerkt)")
  check(b.boxes[1].value.text == "50c" and b.rows[1].src.text == "AH" and b.rows[2].src.text == "Vorrat" and b.total.cost.text == "50c",
      "Block: Kosten, Quelle je Zeile, Gesamt")
  check(b.ck == nil and b.listButton == nil, "0.11.0: kein Haken Twinks und kein Knopf mehr am Block")
  -- ab 0.17.0: Doppelklick auf ein Material, das der Charakter herstellen kann, springt zu dessen Rezept
  recipes[13] = { name = "Faden", out = 3002, c = 3, m = { { 3001, 2 } } }
  Cr.byRecipe[13], Cr.known[13] = 3002, true
  check(Cr.RecipeOf(3002) == 13 and Cr.RecipeOf(3001) == nil, "0.17.0: Rezept zum Material im offenen Beruf")
  local tl = Cr.LineTipLines(b.rows[1].line)
  check(tl[#tl] == "Doppelklick: zum Rezept" and Cr.LineTipLines(b.rows[2].line)[#Cr.LineTipLines(b.rows[2].line)] ~= "Doppelklick: zum Rezept",
      "0.17.0: Tooltip nennt den Doppelklick nur bei herstellbarem Material")
  local picked
  ProfessionsFrame.CraftingPage.RecipeList.SelectRecipe = function(_, info, scroll) picked = scroll and info.recipeID; selected = info.recipeID end
  b.rows[2].scripts.OnMouseUp(b.rows[2])
  now = now + 0.1
  b.rows[2].scripts.OnMouseUp(b.rows[2])
  check(picked == nil and selected == 11, "0.17.0: Doppelklick auf Material ohne Rezept tut nichts")
  b.rows[1].scripts.OnMouseUp(b.rows[1])
  now = now + 1
  b.rows[1].scripts.OnMouseUp(b.rows[1])
  check(picked == nil, "0.17.0: zwei langsame Klicks sind kein Doppelklick")
  now = now + 0.2
  b.rows[1].hoverCost.scripts.OnMouseUp(b.rows[1].hoverCost)
  check(picked == 13 and selected == 13 and Cr.SelectedRecipe() == 13 and b.calc.r == 13, "0.17.0: Doppelklick springt zum Rezept in der Liste")
  -- ab 0.18.0: Knopf Zurueck nach dem Sprung, fuehrt zum vorigen Rezept und verschwindet
  check(b.back.shown and Cr.back[1] == 11, "0.18.0: Knopf Zurueck nach dem Sprung")
  b.back.scripts.OnClick(b.back)
  check(selected == 11 and b.calc.r == 11 and not b.back.shown and #Cr.back == 0, "0.18.0: Zurueck zum vorigen Rezept")
  -- ab 0.18.0: Doppelklick auf das Bild unter Reagenzien
  local slotBtn = CreateFrame("Button")
  local slot = { Button = slotBtn, GetReagentSlotSchematic = function() return { reagents = { { itemID = 3002 } } } end }
  form.reagentSlots = { [1] = { slot } }
  Cr.dirty = true
  Cr.Tick()
  now = now + 5
  check(slotBtn.scripts.OnMouseUp ~= nil and slotBtn.scripts.OnEnter ~= nil, "0.18.0: Bild unter Reagenzien eingehakt")
  slotBtn.scripts.OnMouseUp(slotBtn, "RightButton")
  slotBtn.scripts.OnMouseUp(slotBtn, "RightButton")
  check(selected == 11, "0.18.0: Rechtsklick springt nicht")
  slotBtn.scripts.OnMouseUp(slotBtn, "LeftButton")
  now = now + 0.2
  slotBtn.scripts.OnMouseUp(slotBtn, "LeftButton")
  check(selected == 13 and b.calc.r == 13 and b.back.shown, "0.18.0: Doppelklick auf das Bild springt zum Rezept")
  Cr.Back()
  check(selected == 11, "0.18.0: wieder zurueck")
  form.reagentSlots = nil
  fire("TRADE_SKILL_CLOSE")
  check(Cr.back == nil, "0.18.0: Fenster zu, Zurueck vergessen")
  -- steht es nicht in der Liste (Suche), waehlt die Seite es
  ProfessionsFrame.CraftingPage.RecipeList.SelectRecipe = function() end
  ProfessionsFrame.CraftingPage.SelectRecipe = function(_, info) selected = info.recipeID end
  check(Cr.JumpTo(11) and selected == 11 and b.calc.r == 11, "0.17.0: Rueckfall ueber die Seite")
  ProfessionsFrame.CraftingPage.RecipeList.SelectRecipe, ProfessionsFrame.CraftingPage.SelectRecipe = nil, nil
  -- ab 0.20.0: selbst herstellbares Material zaehlt mit seinen Herstellkosten, wenn sie guenstiger sind
  Cr.List()[3002] = { r = 13, n = 1, m = { [3001] = 2 }, o = { 3001 }, out = 3002 }
  check(Cr.CraftUnit(3002) == 20 and Cr.CraftUnit(3001) == nil, "0.20.0: Herstellkosten je Stueck aus den Kaufpreisen der Zutaten")
  local hc = Cr.CalcFull(Cr.ReadRecipe(11), 3100, {})
  local fl
  for _, l in ipairs(hc.lines) do if l.mat.id == 3002 then fl = l end end
  check(fl and fl.src == "craft" and fl.cost == 20 and hc.cost == 40 and Cr.SrcText(fl) == "Selbst",
      "0.20.0: Faden selbst hergestellt 20c statt 30c im AH (" .. tostring(fl and fl.src) .. ", " .. tostring(hc.cost) .. ")")
  local ft = Cr.LineTipLines(fl)
  local hasCraft = false
  for _, x in ipairs(ft) do if type(x) == "table" and x[1] == "Selbst hergestellt je Stück" and x[2] == "20c" then hasCraft = true end end
  check(hasCraft, "0.20.0: Tooltip nennt die Herstellkosten")
  AH[3001] = 20
  Cr.List()[3002].n = 1
  hc = Cr.CalcFull(Cr.ReadRecipe(11), 3100, {})
  for _, l in ipairs(hc.lines) do if l.mat.id == 3002 then fl = l end end
  check(fl.src == "ah" and fl.cost == 30, "0.20.0: teurer selbst hergestellt, dann der Kaufpreis")
  AH[3001] = 10
  Cr.List()[3002].m = { [3002] = 1 }
  check(Cr.CraftUnit(3002) == 30 and Cr.crafting[3002] == nil, "0.20.0: Kreis wird abgebrochen, die Zutat zum Kaufpreis")
  Cr.list = nil
  Cr.byRecipe[13], Cr.known[13], recipes[13] = nil, nil, nil
  now = now + 5
  -- ab 0.12.0: Zeilen im Bereich mit Bildlauf, Scrollbar erst, wenn der Platz bis zu den Knoepfen nicht reicht
  check(b.rows[1].points[1][2] == b.body and b.total.points[1][2] == b.body and b.scroll.points[1][2] == b,
      "0.12.0: Zeilen und Gesamt liegen im Bereich mit Bildlauf")
  -- ab 0.16.0: auch Ergebniszeile, Hinweis, Kopf der Materialliste und Spaltenkoepfe scrollen mit, die Titelzeile nicht
  check(b.boxes[1].points[1][2] == b.body and b.hint.points[1][2] == b.body and b.matHead.points[1][2] == b.body
      and b.head.points[1][2] == b.body and b.scroll.points[1][5] == -Cr.BODY_TOP and b.title.points[1][2] == b,
      "0.16.0: alles unter der Titelzeile liegt im Bereich mit Bildlauf")
  local function Box(f, l, r, t, bo) f.GetLeft = function() return l end f.GetRight = function() return r end
    f.GetTop = function() return t end f.GetBottom = function() return bo end return f end
  Box(form.Reagents, 100, 440, 500, 400)
  Box(form, 100, 500, 600, 100)
  local cbtn = Vis(Box(CreateFrame("Button"), 300, 420, 150, 128))
  ProfessionsFrame.CraftingPage.CreateButton = cbtn
  Cr.dirty = true
  Cr.Tick()
  check(not b.scrolls and Cr.BlockRoom(form, form.Reagents, 340) == 234, "0.12.0: genug Platz, keine Scrollbar (" .. tostring(Cr.BlockRoom(form, form.Reagents, 340)) .. ")")
  Box(cbtn, 300, 420, 300, 278)
  Cr.dirty = true
  Cr.Tick()
  -- ab 0.16.0: bis 0.15.0 galten hier drei Zeilen Mindesthoehe unter dem festen Kopf, der Block lief ueber die Knoepfe
  check(b.scrolls and b.scroll.h == 84 - Cr.BODY_TOP - 4 and b.h == 84 and b.h <= Cr.BlockRoom(form, form.Reagents, 340) and b.body.h > b.scroll.h,
      "0.16.0: zu wenig Platz, Bereich endet ueber den Knoepfen und scrollt (" .. tostring(b.scroll.h) .. ", " .. tostring(b.h) .. ")")
  check(b.body.w == 340 - Cr.BAR_W - 4 and b.boxes[1].w == math.floor((340 - Cr.BAR_W - 4 - 12) / 3) and b.hint.w == b.body.w,
      "0.16.0: mit Scrollbar wird der Inhalt schmaler gelegt")
  b.matHead.scripts.OnClick(b.matHead)
  check(not b.total.shown and b.h <= 84 and b.scroll.shown, "0.16.0: zugeklappt bleibt der Block ueber den Knoepfen")
  b.matHead.scripts.OnClick(b.matHead)
  Box(cbtn, 600, 700, 300, 278)
  check(Cr.BlockRoom(form, form.Reagents, 340) == 284, "0.12.0: Knopf neben dem Block zaehlt nicht, dann die Unterkante des Formulars")
  ProfessionsFrame.CraftingPage.CreateButton = nil
  -- ab 0.12.0: Forevers Haken "Rezept listen" rueckt in die Titelzeile des Blocks, ausgeschaltet zurueck
  local lbtn = Vis(Box(CreateFrame("CheckButton"), 300, 320, 140, 120))
  lbtn.GetObjectType = function() return "CheckButton" end
  lbtn.GetNumPoints = function(s) return #s.points end
  lbtn.GetPoint = function(s, i) local p = s.points[i or 1] if p then return unpack(p) end end
  lbtn:SetPoint("BOTTOMRIGHT", form, "BOTTOMRIGHT", -20, 10)
  form.GetChildren = function() return b, lbtn end
  -- ab 0.14.0: Aussehen wird uebernommen (Groesse, Kasten aus Atlas, Schrift und Farbe)
  lbtn.GetSize = function() return 16, 16 end
  local ltex = { GetAtlas = function() return "checkbox-minimal" end }
  lbtn.GetNormalTexture = function() return ltex end
  lbtn.Text = { GetFont = function() return "Fonts\\FRIZQT__.TTF", 10, "" end, GetFontObject = function() return "GameFontNormalSmall" end,
    GetTextColor = function() return 0.6, 0.6, 0.6, 1 end, GetPoint = function() return "LEFT", lbtn, "RIGHT", 2, 0 end }
  local myTex = { SetAtlas = function(s, a) s.atlas = a end, SetAllPoints = function() end }
  b.listCheck.SetNormalTexture = function(s) s.normal = myTex end
  b.listCheck.GetNormalTexture = function(s) return s.normal end
  b.listText.SetFontObject = function(s, f) s.fontObj = f end
  b.listText.SetFont = function(s, f, n) s.fontSize = n end
  b.listText.SetTextColor = function(s, r, g, bl) s.tc = { r, g, bl } end
  Cr.dirty = true
  Cr.Tick()
  check(b.listCheck.w == 16 and myTex.atlas == "checkbox-minimal" and b.listText.fontObj == "GameFontNormalSmall"
      and b.listText.fontSize == 10 and b.listText.tc[1] == 0.6 and b.listText.points[1][2] == b.listCheck and b.listText.points[1][4] == 2,
      "0.14.0: Haken Einkaufsliste sieht aus wie Rezept listen")
  check(Cr.listBtn == lbtn and lbtn.points[1][1] == "LEFT" and (lbtn.points[1][2] == b.title or lbtn.points[1][2] == b.listText),
      "0.12.0: Haken Rezept listen hinter Einkaufsliste")
  check(Cr.BlockRoom(form, form.Reagents, 340) == 284, "0.12.0: der versetzte Haken begrenzt den Block nicht")
  Cr.Set("craftBlock", false)
  check(#lbtn.points == 1 and lbtn.points[1][1] == "BOTTOMRIGHT" and lbtn.points[1][2] == form, "0.12.0: Block aus, Haken wieder am alten Platz")
  Cr.Set("craftBlock", true)
  check(lbtn.points[1][1] == "LEFT", "0.12.0: Block an, Haken wieder im Block")
  -- ab 0.12.0: Name eines Materials kommt nach, der Block zeigt ihn ohne neue Rechnung
  check(b.rows[1].name.text == "#3002", "0.12.0: unbekannter Name vorerst als Nummer")
  NAMES[3002] = "Grober Faden"
  local computes, keepCompute = 0, Cr.Compute
  Cr.Compute = function(...) computes = computes + 1 return keepCompute(...) end
  fire("GET_ITEM_INFO_RECEIVED", 4711, true)
  Cr.Tick()
  check(b.rows[1].name.text == "#3002", "0.12.0: fremder Gegenstand zeichnet nicht neu")
  fire("GET_ITEM_INFO_RECEIVED", 3002, true)
  Cr.Tick()
  check(b.rows[1].name.text == "Grober Faden" and computes == 0, "0.12.0: Name nachgeladen, Block neu gezeichnet ohne Neurechnung")
  Cr.Compute = keepCompute
  NAMES[3002] = nil
  Cr.Set("craftTwinks", false)
  check(Cr.calc[3100].mats[2].have == 3, "Twinks aus (Zahnrad): nur dieser Charakter")
  Cr.Set("craftTwinks", true)
  Cr.Set("craftBlock", false)
  check(not b.shown, "Block abschaltbar")
  Cr.Set("craftBlock", true)
  -- ab 0.11.0 (Broker 0.189): Haken Einkaufsliste statt Knopf, neue Rezepte mit Menge 0, abhaken nimmt sie herunter
  MINE[3001] = { 0, 0 }
  OTH[3001] = 0
  Cr.dirty = true
  Cr.Tick()
  check(not b.listCheck.shown, "0.11.0: ohne passenden Broker kein Haken Einkaufsliste")
  local orders = {}
  fb.AddOrder = function(_, x) orders[#orders + 1] = x return x.count or 0, true end
  fb.HasOrder = function(_, r, out) for _, o in ipairs(orders) do if o.r == r then return o.count or 0 end end return nil end
  fb.RemoveOrder = function(_, r) for i, o in ipairs(orders) do if o.r == r then table.remove(orders, i) return true end end return false end
  Cr.dirty = true
  Cr.Tick()
  check(b.listCheck.shown and not b.listCheck:GetChecked(), "0.11.0: Haken Einkaufsliste, Rezept noch nicht auf der Liste")
  b.listCheck:SetChecked(true)
  b.listCheck.scripts.OnClick(b.listCheck)
  local o = orders[#orders]
  local q3001
  for _, m in ipairs(o and o.mats or {}) do if m.id == 3001 then q3001 = m.q end end
  check(o and o.count == nil and o.out == 3100 and o.r ~= nil and q3001 == 4 and o.name, "0.11.0: Auftrag ohne Anzahl (Menge 0, nur in Broker)")
  check(b.listCheck:GetChecked(), "0.11.0: Haken zeigt, dass das Rezept auf der Liste steht")
  b.listCheck:SetChecked(false)
  b.listCheck.scripts.OnClick(b.listCheck)
  check(#orders == 0 and not b.listCheck:GetChecked(), "0.11.0: abhaken nimmt das Rezept herunter")
  check(Cr.ListMenu == nil and Cr.LIST_COUNTS == nil and Cr.ToList == nil, "0.11.0: Menue 1, 5, 10, 20 entfaellt")
  fb.AddOrder, fb.HasOrder, fb.RemoveOrder = nil, nil, nil
  -- Tooltip fuer Broker
  check(mod:CraftTooltip(3100) and mod:CraftTooltip(3100):find("Material") and mod:CraftTooltip(4711) == nil, "0.2.0: Zeile fuer Brokers Tooltip")
  -- Pruefbefehl
  form.Reagents.GetObjectType = function() return "Frame" end
  ns.Craft.Probe()
  local sawProbe, sawGuide = false, false
  for _, l in ipairs(out) do
    if l:find("Rezeptliste:", 1, true) then sawProbe = true end
    if l:find("Guide-Rezept", 1, true) then sawGuide = true end
  end
  check(sawProbe and not sawGuide, "/prof pruefen laeuft, ab 0.12.0 ohne Rezept des Guides")
  -- 0.28.1 (Broker): GetChildren nie ueber pcall
  local src = io.open("Peon_Profession/Craft.lua"):read("*a")
  check(not src:find("pcall%([^)]*GetChildren"), "GetChildren ohne pcall")
  -- 0.8.1: je Rechnung jedes Material nur einmal an Broker und Ledger (3001 steckt in beiden Rezepten)
  do
    local asked, own, keepBuy, keepCost = {}, {}, fb.BuyPrice, ledger.Cost
    fb.BuyPrice = function(self, id) asked[id] = (asked[id] or 0) + 1 return keepBuy(self, id) end
    ledger.Cost = function(self, id) own[id] = (own[id] or 0) + 1 return keepCost(self, id) end
    MINE[3001] = { 2, 1 }
    OTH[3001] = 10
    Cr.Compute()
    check(asked[3001] == 1 and asked[3002] == 1 and own[3001] == 1, "0.8.1: Kaufpreis und eigene Kosten je Material einmal je Rechnung")
    check(Cr.memo == nil and Cr.calc[3100].cost == 50, "0.8.1: Zwischenspeicher nur waehrend der Rechnung, Ergebnis wie vorher")
    Cr.BuyPrice(3001); Cr.BuyPrice(3001)
    check(asked[3001] == 3, "0.8.1: ausserhalb einer Rechnung wird jedes Mal gefragt")
    fb.BuyPrice, ledger.Cost = keepBuy, keepCost
  end
  -- 0.8.1: Rezept in der Liste, das das Spiel beim Lesen nicht meldet: nur einmal nachlesen, nicht alle 0,5 Sek.
  do
    local reads, keepRead = 0, Cr.ReadAll
    Cr.ReadAll = function(...) reads = reads + 1 return keepRead(...) end
    rows[#rows + 1] = RowFor(77)
    for _ = 1, 5 do now = now + 1; Cr.Tick() end
    check(reads == 1 and not Cr.needRead, "0.8.1: unbekanntes Rezept in der Liste wird einmal nachgelesen (" .. reads .. ")")
    fire("TRADE_SKILL_SHOW")
    reads = 0
    for _ = 1, 3 do now = now + 1; Cr.Tick() end
    check(reads == 1, "0.8.1: nach neuem Oeffnen wieder einmal")
    rows[#rows] = nil
    Cr.ReadAll = keepRead
  end
  -- 0.8.1: hat Measure den Beruf gerade gelesen, liest Craft nicht gleich noch einmal
  do
    local mreads, keepM = 0, ns.Measure.ReadAll
    ns.Measure.ReadAll = function(...) mreads = mreads + 1 return keepM(...) end
    now = now + 5
    keepM()
    Cr.ReadAll()
    check(mreads == 0 and Cr.known[11], "0.8.1: Craft.ReadAll nutzt das Lesen von Measure")
    now = now + 5
    Cr.ReadAll()
    check(mreads == 1, "0.8.1: spaeter liest Craft.ReadAll wieder selbst")
    ns.Measure.ReadAll = keepM
  end
  fire("TRADE_SKILL_CLOSE")
  Peon.GetModule = savedGM
  C_Item.GetItemCount = keepCount
  C_TradeSkillUI.GetRecipeSchematic = keepSch
  C_TradeSkillUI.GetAllRecipeIDs = function() return { 101, 102, 103, 104, 105 } end
  mod.db.craftTwinks = false
end)()

-- 0.2.1: Rezepte ohne Angabe "learned" zaehlen als erlernt, Beruf notfalls ueber den Titel des Berufsfensters
;(function()
  local keepInfo, keepBase = C_TradeSkillUI.GetRecipeInfo, C_TradeSkillUI.GetBaseProfessionInfo
  C_TradeSkillUI.GetRecipeInfo = function(id) local r = keepInfo(id) if r and id ~= 105 then r.learned = nil end return r end
  C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionName = "", skillLevel = 41, maxSkillLevel = 150 } end
  ProfessionsFrame = W()
  ProfessionsFrame.TitleContainer = { TitleText = W() }
  ProfessionsFrame.TitleContainer.TitleText.text = "Alchimie"
  local k, s, m = ns.Measure.OpenProfession()
  check(k == 171 and s == 41 and m == 150, "0.2.1: Beruf ueber den Titel erkannt, Stufe vom Spiel")
  mod.db.known[171] = nil
  ns.Measure.ReadAll()
  check(mod.db.known[171] and mod.db.known[171][102] and mod.db.known[171][105] == nil, "0.2.1: Rezepte ohne learned gemerkt, ausdruecklich nicht erlernte nicht")
  local lines = ns.Measure.ProbeLines()
  check(lines[#lines]:find("Beruf 171", 1, true), "0.2.1: /prof pruefen nennt den erkannten Beruf")
  C_TradeSkillUI.GetRecipeInfo, C_TradeSkillUI.GetBaseProfessionInfo = keepInfo, keepBase
end)()

-- 0.2.2: der im Fenster gezeigte Beruf ist der verfolgte, die Leiste von Peon_Panel wird neu gezeichnet
;(function()
  local refreshed = 0
  local keepL = mod.launcher
  mod.launcher = { Refresh = function() refreshed = refreshed + 1 end }
  mod.db.sel = 0
  ns.Window.key = nil
  ns.Window.Open()
  check(mod.db.sel == 171 and refreshed >= 1, "0.2.2: gezeigter Beruf wird verfolgt, Leiste neu gezeichnet")
  check(ns.LauncherText():find("^Alchimie"), "0.2.2: Leiste zeigt den verfolgten Beruf")
  mod.launcher = keepL
  check(ns.ICON == 8197101 and meta.Peon_Profession.IconTexture == "8197101", "0.2.2: Symbol Hammer und Spitzhacke")
end)()

-- 0.3.0: Wegpunkte (Books.lua), ab 0.12.0 ohne die Buecher fuer den Guide
;(function()
  local K = ns.Books
  check(K.For == nil and K.Mark == nil and K.Hint == nil and K.DATA == nil, "0.12.0: Buecher fuer den Rang Experte entfernt")
  local set, tracked
  C_Map.CanSetUserWaypointOnMap = function(map) return map ~= 9999 end
  C_Map.SetUserWaypoint = function(p) set = p end
  UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { map = map, x = x, y = y } end }
  C_SuperTrack = { SetSuperTrackedUserWaypoint = function(v) tracked = v end }
  local wulan = { name = "Wulan", map = 1443, x = 26.2, y = 69.8 }
  check(K.Place(wulan) == "Wulan, Karte 1443 (26.2, 69.8)", "0.3.0: Ort als Text")
  check(K.Waypoint(wulan) and set.map == 1443 and math.abs(set.x - 0.262) < 1e-9 and math.abs(set.y - 0.698) < 1e-9 and tracked == true,
      "0.3.0: Wegpunkt auf der Karte gesetzt und verfolgt")
  check(not K.Waypoint({ name = "X", map = 9999, x = 1, y = 1 }), "0.3.0: nicht markierbare Karte meldet sich")
end)()

-- 0.12.0: Verhuetten bleibt im Codex (Lernstufe und Erz)
;(function()
  local cu
  for _, r in ipairs(ns.Codex.Recipes(186)) do if r.item == 2840 then cu = r end end
  check(cu and cu.spell == 2657 and cu.skill == 1 and cu.learnSrc == "t" and cu.mats[1] == 2770, "0.12.0: Kupferbarren im Codex mit Lernstufe und Erz")
end)()

-- 0.4.1: Fremde Rezepte (Gifte beim Wechsel zu Kochkunst) nicht merken, Lesen erst nach Ruhe, /prof vergessen
;(function()
  local M = ns.Measure
  recipes[901] = { name = "Sofort wirkendes Gift", out = 6947, c = 0, m = { { 2928, 1 } } }
  mod.db.known[171][902] = { out = 6950, c = 0, name = "Altes Gift" }   -- frueher falsch gemerkt
  local keepIDs = C_TradeSkillUI.GetAllRecipeIDs
  C_TradeSkillUI.GetAllRecipeIDs = function() return { 101, 102, 103, 104, 105, 901 } end
  C_TradeSkillUI.GetTradeSkillLineForRecipe = function(id) if id >= 900 then return 40, "Gifte" end return 171, "Alchimie" end
  fire("TRADE_SKILL_SHOW")
  local k = mod.db.known[171]
  check(k[101] and k[102] and k[901] == nil and k[902] == nil and M.foreign >= 1, "0.4.1: Gifte unter Alchimie verworfen, alte entfernt")
  check(M.Belongs(101, 171) == true and M.Belongs(901, 171) == false and M.Belongs(901, 185) == false, "0.4.1: Rezept-Pruefung")
  C_TradeSkillUI.GetTradeSkillLineForRecipe = function() return 2550, "Kochkunst (Classic)" end
  check(M.Belongs(1, 185) == true, "0.4.1: Unterberuf mit Namen des Berufs gehoert dazu")
  C_TradeSkillUI.GetTradeSkillLineForRecipe = nil
  C_TradeSkillUI.GetProfessionInfoByRecipeID = function(id) return { professionID = 2550, parentProfessionID = 185 } end
  check(M.Belongs(1, 185) == true and M.Belongs(1, 171) == false, "0.4.1: Pruefung ueber den Grundberuf")
  C_TradeSkillUI.GetProfessionInfoByRecipeID = nil
  check(M.Belongs(901, 171) == nil, "0.4.1: ohne Schnittstelle unbekannt, nichts wird verworfen")
  local probe = M.ProbeLines()
  check(probe[#probe - 1]:find("Rezept-Pruefung", 1, true), "0.4.1: /prof pruefen nennt die Rezept-Pruefung")
  C_TradeSkillUI.GetAllRecipeIDs = keepIDs
  -- Lesen erst nach Ruhe: zwei Ereignisse kurz hintereinander, gelesen wird einmal am Ende
  local queue, reads = {}, 0
  local keepTimer, keepShow = C_Timer.After, M.OnShow
  C_Timer.After = function(_, fn) queue[#queue + 1] = fn end
  M.OnShow = function() reads = reads + 1 end
  fire("TRADE_SKILL_LIST_UPDATE")
  fire("TRADE_SKILL_LIST_UPDATE")
  for _, fn in ipairs(queue) do fn() end
  check(reads == 1, "0.4.1: nur das letzte Ereignis liest")
  C_Timer.After, M.OnShow = keepTimer, keepShow
  -- /prof vergessen
  SlashCmdList.PEON("profession vergessen")
  check(next(mod.db.known) == nil and out[#out - 0]:find("vergessen", 1, true), "0.4.1: /prof vergessen leert die gemerkten Rezepte")
  fire("TRADE_SKILL_SHOW")
  check(mod.db.known[171][102] ~= nil, "0.4.1: danach neu gelesen")
end)()

-- 0.12.0: keine Meilensteine des Guides mehr
check(ns.Measure.CheckMilestone == nil and ns.Measure.Alert == nil and ns.Measure.sig == nil and ns.Measure.InitMilestones == nil,
    "0.12.0: Ton und Chatzeile bei Meilensteinen entfernt")

-- 0.5.0: Sammelstellen mitschreiben (Gather.lua)
;(function()
  local A = ns.Gather
  local pos = { map = 1411, x = 0.5, y = 0.5 }
  C_Map.GetBestMapForUnit = function() return pos.map end
  C_Map.GetPlayerMapPosition = function() return { GetXY = function() return pos.x, pos.y end } end
  C_Map.GetMapWorldSize = function() return 1000, 1000 end
  local loot = { { "item:2770:0", 3 }, { "item:774", 1 } }
  GetNumLootItems = function() return #loot end
  GetLootSlotLink = function(i) return loot[i] and ("|cff|H" .. loot[i][1] .. "|h[x]|h|r") end
  GetLootSlotInfo = function(i) return 1, "x", loot[i][2] end
  local function Gather(spell, name)
    fire("UNIT_SPELLCAST_SENT", "player", name, "guid" .. now, spell)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid" .. now, spell)
    fire("LOOT_READY")
    fire("LOOT_OPENED")   -- kommt danach, darf nicht doppelt zaehlen
  end
  Gather(2575, "Kupferader")
  local list = mod.db.nodes[1411]
  check(list and #list == 1 and list[1].n == 1 and list[1].items[2770] == 3 and list[1].items[774] == 1
      and list[1].p == 186 and list[1].names["Kupferader"] == 1, "0.5.0: Sammelstelle mit Beute und Namen gemerkt")
  pos.x = 0.51   -- 10 Meter weiter: dieselbe Stelle
  Gather(2575, "Kupferader")
  check(#list == 1 and list[1].n == 2 and list[1].items[2770] == 6, "0.5.0: nahe Stelle zusammengefasst")
  pos.x = 0.6    -- 100 Meter weiter: neue Stelle
  Gather(2575, "Kupferader")
  check(#list == 2, "0.5.0: entfernte Stelle neu")
  pos.map, pos.x = 1412, 0.3
  loot = { { "item:2447", 2 } }
  Gather(2366, "Friedensblume")
  check(mod.db.nodes[1412] and mod.db.nodes[1412][1].p == 182, "0.5.0: Kraeutersammeln auf anderer Karte")
  -- fremder Zauber und Beute ohne Sammeln zaehlen nicht
  fire("UNIT_SPELLCAST_SENT", "player", "Wolf", "g", 12345)
  fire("LOOT_READY")
  check(#mod.db.nodes[1412] == 1 and A.pending == nil, "0.5.0: Beute ohne Sammelzauber nicht gemerkt")
  -- Zauber unter anderer Nummer, aber mit dem Namen des Bergbaus
  local keepName = C_Spell.GetSpellName
  C_Spell.GetSpellName = function(id) if id == 2575 or id == 99999 then return "Bergbau" end return "Zauber " .. id end
  A.spellNames = nil
  check(A.ProfOfSpell(99999) == 186, "0.5.0: Sammelzauber auch ueber den Namen")
  C_Spell.GetSpellName = keepName
  A.spellNames = nil
  -- in der Instanz ohne Ort nichts merken
  local keepPos = C_Map.GetPlayerMapPosition
  C_Map.GetPlayerMapPosition = function() return nil end
  local before = A.Count()
  Gather(2575, "Kupferader")
  check(A.Count() == before, "0.5.0: ohne Ort nichts gemerkt")
  C_Map.GetPlayerMapPosition = keepPos
  local z = A.Zones(2770)
  check(#z == 1 and z[1].map == 1411 and z[1].spots == 2 and z[1].n == 3, "0.5.0: Gebiete eines Erzes")
  check(A.ZonesText == nil, "0.12.0: Text fuer den Guide entfernt")
  check(select(1, A.Count()) == 3 and select(2, A.Count()) == 2, "0.5.0: Zahl der Stellen und Karten")
  SlashCmdList.PEON("profession stellen")
  check(out[#out]:find("3 auf 2 Karten", 1, true), "0.5.0: /prof stellen")
end)()

-- 0.5.0: Codex (Rezepte und Farming)
;(function()
  local C = ns.Codex
  UnitName = function(u) if u == "npc" then return "Lehrerin Ilsa" end return "Testchar" end
  GetRealmName = function() return "Welt" end
  local npcGuid = "Creature-0-1-0-1-3347-0001"
  UnitGUID = function(u) if u == "npc" then return npcGuid end end
  -- erlernte Rezepte landen in der gemeinsamen Liste
  fire("TRADE_SKILL_SHOW")
  local rec = mod.db.recipes[171]
  check(rec and rec[101] and rec[101].by["Testchar-Welt"] and rec[101].out == 5997, "0.5.0: Rezepte fuer alle Charaktere gemerkt")
  rec[777] = { out = 7777, name = "Twinktrank", by = { ["Twink-Welt"] = true } }
  -- Lehrer
  local services = {
    { "Elixier der schwachen Verteidigung", "available", 10, 50 },
    { "Heiltrank", "unavailable", 55, 300 },
    { "Alchimie", "header" },
  }
  GetNumTrainerServices = function() return #services end
  GetTrainerServiceInfo = function(i) local s = services[i] return s[1], "", s[2] end
  GetTrainerServiceSkillReq = function(i) return "Alchimie", services[i][3], true end
  GetTrainerServiceCost = function(i) return services[i][4] end
  GetTrainerServiceItemLink = function(i) if i == 2 then return "|Hitem:929|h" end end
  fire("TRAINER_SHOW")
  local t = mod.db.teach[171]
  check(t and t["heiltrank"] and t["heiltrank"].skill == 55 and t["heiltrank"].cost == 300 and t["heiltrank"].item == 929
      and t["heiltrank"].npcs[3347] and t["alchimie"] == nil, "0.5.0: Lehrer gelesen, Ueberschrift uebersprungen")
  check(mod.db.npcs[3347] and mod.db.npcs[3347].name == "Lehrerin Ilsa" and mod.db.npcs[3347].map == 1412
      and mod.db.npcs[3347].x == 30, "0.5.0: Ort des Lehrers")
  -- Haendler mit einem Rezept und einem anderen Gegenstand
  npcGuid = "Creature-0-1-0-1-4000-0002"
  UnitName = function(u) if u == "npc" then return "Haendler Bo" end return "Testchar" end
  local wares = { { 13477, "Rezept: Grosser Manatrank", 5000 }, { 3371, "Leere Phiole", 4 } }
  GetMerchantNumItems = function() return #wares end
  GetMerchantItemID = function(i) return wares[i][1] end
  GetMerchantItemInfo = function(i) return wares[i][2], 1, wares[i][3] end
  C_Item.GetItemInfoInstant = function(id) if id == 13477 then return id, "", "", "", 1, 9, 6 end return id, "", "", "", 1, 7, 0 end
  fire("MERCHANT_SHOW")
  local s = mod.db.sold[171]
  check(s and s[13477] and s[13477].price == 5000 and s[13477].npcs[4000] and mod.db.sold[0] == nil and s[3371] == nil,
      "0.5.0: Rezept beim Haendler gesehen, anderes uebersprungen")
  -- Rezepte zusammenstellen
  local rows = C.Recipes(171)
  local by = {}
  for _, r in ipairs(rows) do by[r.norm] = r end
  local def = by["elixier der schwachen verteidigung"]
  check(def and def.route and def.teach and def.mine and def.skill == 10, "0.5.0: Rezeptliste, Lehrer und erlernt in einer Zeile")
  check(by["heiltrank"] and by["heiltrank"].teach and not by["heiltrank"].mine, "0.5.0: Rezept nur vom Lehrer")
  check(by["grosser manatrank"] and by["grosser manatrank"].sold, "0.5.0: Rezept vom Haendler ohne Vorsatz")
  check(by["twinktrank"] and by["twinktrank"].by["Twink-Welt"] and C.KnownText(by["twinktrank"]):find("1 Twinks"), "0.5.0: Twink kennt ein Rezept")
  check(C.SourceText(by["heiltrank"]) == "Lehrer" and C.KnownText(def):find("du"), "0.5.0: Texte Quelle und Erlernt")
  local places = C.Places(by["heiltrank"])
  check(#places == 1 and places[1].name == "Lehrerin Ilsa", "0.5.0: Ort zur Quelle")
  local found = C.Search("manatrank")
  check(#found == 1 and found[1].key == 171, "0.5.0: Suche ueber alle Berufe")
  -- Fenster: Codex mit Rezepten
  mod.db.codexMode = "recipes"
  ns.Window.Open(171)
  check(#ns.Window.cxRecipes.items >= 4 and ns.Window.cxRecPanel.shown and not ns.Window.cxFarmPanel.shown, "0.5.0: Codex zeigt die Rezepte des Berufs")
  check(ns.Window.cxProfKey == 171 and ns.Window.cxProf.shown and not ns.Window.cxGroup.shown, "0.5.0: Dropdown der Rezepte springt auf den Beruf links")
  local choices = C.ProfChoices()
  local hasAlch = false
  for _, o in ipairs(choices) do if o[1] == 171 then hasAlch = true end end
  check(choices[1][1] == "all" and choices[1][2] == "Alle Berufe" and hasAlch, "0.5.0: Auswahl Alle Berufe und Berufe mit Rezepten")
  check(#C.Search("manatrank", 171) == 1 and #C.Search("manatrank", 164) == 0, "0.5.0: Suche nur im gewaehlten Beruf")
  ns.Window.cxText = "heiltrank"
  ns.Window.Refresh()
  check(#ns.Window.cxRecipes.items == 1, "0.5.0: Suche im Fenster")
  ns.Window.cxProfKey = "all"
  ns.Window.cxText = "manatrank"
  ns.Window.Refresh()
  check(ns.Window.cxProfKey == "all" and #ns.Window.cxRecipes.items == 1, "0.5.0: Alle Berufe bleibt, solange links nichts wechselt")
  ns.Window.cxText = nil
  ns.Window.cxProfKey = 171
  -- Klick setzt den Wegpunkt
  local wp
  C_Map.SetUserWaypoint = function(p) wp = p end
  C_Map.CanSetUserWaypointOnMap = function() return true end
  UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m = m, x = x, y = y } end }
  ns.Window.cxRecipes.o.onClick({ r = by["heiltrank"] }, "LeftButton")
  check(wp and wp.m == 1412 and math.abs(wp.x - 0.3) < 0.001, "0.5.0: Klick setzt Wegpunkt zum Lehrer")
  -- Farming mit Angeln aus Peon_Fishing
  local ff = Peon:NewModule("Peon_FakeFishing", { key = "fishing", title = "Fishing", db = "FakeFishingDB", defaults = {} })
  function ff:CatchZones()
    return { [6291] = { { zone = "Durotar", sub = "Klingenhuegel", count = 30, total = 60 } },
             [6643] = { { zone = "Durotar", count = 1, total = 60 } } },
           { [6291] = { name = "Roher Bratfisch", q = 1 }, [6643] = { name = "Muell", q = 0 } }
  end
  fire("ADDON_LOADED", "Peon_FakeFishing")
  local farm = C.Farm("all")
  local f = {}
  for _, e in ipairs(farm) do f[e.id] = e end
  check(f[2770] and f[2770].key == 186 and f[2770].spots == 2 and f[2770].zones >= 2, "0.5.0: Erz mit eigenen Stellen und Gebieten aus der Rezeptliste")
  check(f[774] and f[774].key == 186, "0.5.0: Nebenfund aus der Beute (Edelstein)")
  check(f[6291] and f[6291].key == 356 and f[6291].name == "Roher Bratfisch" and f[6643] == nil, "0.5.0: Fisch aus Peon_Fishing, Muell nicht")
  local herbs = C.Farm("herbs")
  for _, e in ipairs(herbs) do assert(e.key == 182, "nur Kraeuter") end
  check(#herbs > 0, "0.5.0: Gruppe Kraeuterkunde")
  check(#C.Farm("all", "kupfer") == 1, "0.5.0: Suche in Farming")
  local zones = C.ZonesOf(f[2770])
  check(zones[1].name == "Karte 1411" and zones[1].spots == 2 and zones[1].srcText:find("eigene Stellen", 1, true)
      and zones[1].srcText:find("ab Stufe 1", 1, true), "0.5.0: Gebiete eines Erzes mit Quelle")
  local fz = C.ZonesOf(f[6291])
  check(fz[1].name == "Durotar" and fz[1].pct == 0.5 and fz[1].sub == "Klingenhuegel", "0.5.0: Fanggebiet mit Anteil")
  mod.db.codexMode = "farm"
  ns.Window.Refresh()
  check(ns.Window.cxFarmPanel.shown and not ns.Window.cxRecPanel.shown and #ns.Window.cxFarm.items > 0, "0.5.0: Seite Farming")
  ns.Window.cxFarm.o.onClick({ id = 2770 }, "LeftButton")
  check(#ns.Window.cxZones.items >= 2, "0.5.0: Klick zeigt die Gebiete")
  check(ns.Window.status.text.text:find("3 eigene Sammelstellen", 1, true), "0.5.0: Statuszeile Farming")
  ns.Window.Open(186)
  check(mod.db.codexGroup == "mining" and ns.Window.cxGroup.shown and not ns.Window.cxProf.shown, "0.5.0: Auswahl Farming springt auf Bergbau")
  ns.Window.Open(171)
  check(mod.db.codexGroup == "mining" and ns.Window.cxProfKey == 171, "0.5.0: Beruf ohne Farming laesst die Auswahl stehen")
  mod.db.codexGroup = "all"
  -- /prof vergessen nimmt diesen Charakter aus der gemeinsamen Liste
  SlashCmdList.PEON("profession vergessen")
  check(mod.db.recipes[171][101] == nil and mod.db.recipes[171][777], "0.5.0: vergessen nimmt nur diesen Charakter heraus")
  fire("TRADE_SKILL_SHOW")
  check(mod.db.recipes[171][101].by["Testchar-Welt"], "0.5.0: danach neu gemerkt")
  -- 0.10.0: Rezept fuer einen Gegenstand (fuer Brokers Auftraege), alle eigenen Charaktere
  local r101 = mod:RecipeFor(5997)
  check(r101 and r101.r == 101 and r101.mine == true and r101.out == 5997 and next(r101.m) and #r101.o > 0, "0.10.0: Rezept des eingeloggten Charakters")
  check(mod:RecipeFor(7777) == nil and mod:RecipeFor(424242) == nil, "0.10.0: ohne Zutaten oder ohne Rezept nil")
  mod.db.recipes[171][778] = { out = 7778, n = 2, m = { 2449, 3, 2447, 1 }, by = { ["Twink-Welt"] = true } }
  ns.Codex.byOut = nil
  local r778 = mod:RecipeFor(7778)
  check(r778 and r778.mine == false and r778.n == 2 and r778.m[2449] == 3 and r778.o[1] == 2449 and r778.by[1] == "Twink-Welt", "0.10.0: Rezept eines Twinks mit Menge je Herstellung")
  mod.db.recipes[171][778] = nil
  ns.Codex.byOut = nil
  mod.db.codexMode = "recipes"
end)()

-- 0.6.0: Rezepte der Freunde (Friends.lua) ueber ein nachgebautes Peon.Comm
;(function()
  local F, Cx, PC = ns.Friends, ns.Codex, Peon.Comm
  local clock = 1800000000
  GetServerTime = function() return clock end
  check(F and Peon.API >= 24 and PC, "0.6.0: Rezepte der Freunde geladen, Kern-API 24")
  -- Senden abfangen
  local sent = {}
  local realSend = PC.Send
  PC.Send = function(svc, data, opts) sent[#sent + 1] = { svc = svc, d = data, to = opts and opts.to } return 1 end
  PC.channel = "PeonNet"
  -- Freundesliste, Battle.net und Gilde
  C_FriendList = { GetNumFriends = function() return 1 end, GetFriendInfoByIndex = function() return { name = "Bertha Stein" } end }
  BNGetNumFriends = function() return 1 end
  C_BattleNet = { GetFriendNumGameAccounts = function() return 1 end, GetFriendGameAccountInfo = function() return { characterName = "Bodo Netz" } end }
  IsInGuild = function() return true end
  GetNumGuildMembers = function() return 1 end
  GetGuildRosterInfo = function() return "Gildo Gast-Fremdrealm" end
  check(F.InCircle("Bertha Stein") and F.InCircle("Bodo Netz") and F.InCircle("Gildo Gast") and not F.InCircle("Fremd Ling"),
      "0.6.0: Freunde, Battle.net und Gilde erkannt, Fremde nicht")
  -- Eigener Stand: nur der eingeloggte Charakter
  local own = F.Own()
  check(own[171] and #own[171].ids >= 2 and own[171].ids[1] < own[171].ids[2] and #own[171].h == 6, "0.6.0: eigene Rezepte sortiert mit Pruefwert")
  check(F.Announce(true) and #sent == 1 and sent[1].svc == "recipes" and sent[1].to == nil and sent[1].d.k == "s"
      and sent[1].d.f == true and sent[1].d.p[171].c == #own[171].ids, "0.6.0: Stand an alle, erster mit f")
  check(F.Announce(true) == false and #sent == 1, "0.6.0: hoechstens einmal pro Minute")
  clock = clock + 61
  check(F.Announce(false) == false, "0.6.0: ohne Aenderung kein neuer Stand")
  check(F.Announce(true) and sent[2].d.f == nil, "0.6.0: spaeterer Stand ohne f")
  -- Stand eines Freundes: nachfragen und eigenen Stand zurueck
  local replies = {}
  local function Info(name) return { name = name, origin = "abc123", hops = 0, via = "c", reply = function(d) replies[#replies + 1] = d end } end
  F.OnReceive({ v = 1, k = "s", f = true, p = { [171] = { s = 120, c = 3, h = "f00f00" } } }, Info("Bertha Stein"))
  check(#replies == 2 and replies[1].k == "q" and replies[1].p[1] == 171 and replies[2].k == "s", "0.6.0: Freund gefragt und eigenen Stand zurueckgeschickt")
  check(mod.db.friends["bertha stein"] and mod.db.friends["bertha stein"].name == "Bertha Stein", "0.6.0: Freund gemerkt")
  F.OnReceive({ v = 1, k = "s", f = true, p = { [171] = { s = 120, c = 3, h = "f00f00" } } }, Info("Bertha Stein"))
  check(#replies == 2, "0.6.0: innerhalb von 10 Minuten nicht noch einmal")
  F.OnReceive({ v = 1, k = "s", f = true, p = { [171] = { s = 1, c = 1, h = "aaaaaa" } } }, Info("Fremd Ling"))
  check(#replies == 2 and mod.db.friends["fremd ling"] == nil, "0.6.0: Fremde werden nicht gefragt und nicht gemerkt")
  -- Liste in zwei Teilen (Basis 36)
  local function B36(n) local d, s = "0123456789abcdefghijklmnopqrstuvwxyz", "" repeat local r = n % 36 s = d:sub(r + 1, r + 1) .. s n = math.floor(n / 36) until n == 0 return s end
  F.OnReceive({ v = 1, k = "l", p = 171, s = 120, h = "f00f00", i = 1, n = 2, ids = B36(101) .. "," .. B36(999) }, Info("Bertha Stein"))
  check(mod.db.friends["bertha stein"].p[171] == nil, "0.6.0: erst nach allen Teilen gespeichert")
  F.OnReceive({ v = 1, k = "l", p = 171, s = 120, h = "f00f00", i = 2, n = 2, ids = B36(777) }, Info("Bertha Stein"))
  local fp = mod.db.friends["bertha stein"].p[171]
  check(fp and fp.ids[101] and fp.ids[999] and fp.ids[777] and fp.h == "f00f00" and fp.s == 120, "0.6.0: Liste vollstaendig gespeichert")
  -- Ungueltiges wird verworfen
  F.OnReceive({ v = 1, k = "l", p = 99999, s = 1, h = "x", i = 1, n = 1, ids = "1" }, Info("Bertha Stein"))
  F.OnReceive({ v = 1, k = "l", p = 171, s = 1, h = "x", i = 3, n = 2, ids = "1" }, Info("Bertha Stein"))
  F.OnReceive({ v = 1, k = "l", p = 171, s = 1, h = "y", i = 1, n = 1, ids = B36(5) }, Info("Fremd Ling"))
  F.OnReceive("kaputt", Info("Bertha Stein"))
  F.OnReceive({ v = 1, k = "l", p = 171 }, { name = nil })
  check(mod.db.friends["bertha stein"].p[99999] == nil and mod.db.friends["fremd ling"] == nil and fp.h == "f00f00", "0.6.0: ungueltige Daten verworfen")
  -- Codex: Freunde in Spalte und Tooltip, unbekanntes Rezept als eigene Zeile
  SpellNames = SpellNames or {}
  local rows = Cx.Recipes(171)
  local bySpell = {}
  for _, r in ipairs(rows) do if r.spell then bySpell[r.spell] = r end end
  check(bySpell[101] and bySpell[101].friends and bySpell[101].friends[1] == "Bertha Stein" and bySpell[101].mine, "0.6.0: eigenes Rezept, das auch der Freund kennt")
  check(bySpell[999] and bySpell[999].friends and not bySpell[999].mine, "0.6.0: Rezept nur vom Freund als eigene Zeile")
  check(Cx.KnownText(bySpell[101]):find("du") and Cx.KnownText(bySpell[101]):find("1 Freund"), "0.6.0: Spalte Erlernt mit Freund: " .. Cx.KnownText(bySpell[101]))
  check(Cx.KnownText(bySpell[777]):find("1 Twinks") and Cx.KnownText(bySpell[777]):find("1 Freund"), "0.6.0: Twink und Freund: " .. Cx.KnownText(bySpell[777]))
  local tip = {}
  GameTooltip = setmetatable({ AddLine = function(_, t) tip[#tip + 1] = t end, AddDoubleLine = function(_, t) tip[#tip + 1] = t end }, { __index = function() return function() end end })
  ns.Window.CodexRecipeTip({}, { r = bySpell[101] })
  check(table.concat(tip, "\n"):find("Freunde: Bertha Stein", 1, true), "0.6.0: Tooltip nennt den Freund")
  -- Frage eines anderen: Liste in Teilen, Rezeptnummern in Basis 36
  replies = {}
  F.PER_PART = 1
  F.OnReceive({ v = 1, k = "q", p = { 171, 99999 } }, Info("Fremd Ling"))
  check(#replies == #own[171].ids and replies[1].k == "l" and replies[1].p == 171 and replies[1].n == #own[171].ids
      and tonumber(replies[1].ids, 36) == own[171].ids[1], "0.6.0: Antwort mit Liste in Teilen")
  F.OnReceive({ v = 1, k = "q", p = { 171 } }, Info("Fremd Ling"))
  check(#replies == #own[171].ids, "0.6.0: auf Fragen hoechstens alle 10 Minuten")
  F.PER_PART = 150
  -- Anmelden beim Kern
  local reg
  local realReg = PC.Register
  PC.Register = function(name, o) reg = { name = name, o = o } return true end
  F.Init()
  check(reg and reg.name == "recipes" and type(reg.o.onReceive) == "function", "0.6.0: Dienst beim Kern angemeldet")
  PC.Register = realReg
  -- /prof freunde
  local before = #out
  SlashCmdList.PEON_PROFESSION("freunde")
  check(#out > before and table.concat(out, "\n", before + 1):find("Bertha Stein", 1, true), "0.6.0: /prof freunde zeigt den Freund")
  -- Nach 30 Tagen faellt der Freund weg
  clock = clock + 31 * 86400
  F.Purge()
  check(mod.db.friends["bertha stein"] == nil, "0.6.0: nach 30 Tagen entfernt")
  -- Kern zu alt: nichts tun
  local api = Peon.API
  Peon.API = 23
  check(F.Announce(true) == false, "0.6.0: ohne Kern-API 24 kein Austausch")
  Peon.API = api
  PC.Send = realSend
  PC.channel = nil
end)()

-- 0.7.0: Alt + Klick in der Tasche (Entzaubern, Schlossknacken)
;(function()
  local A = ns.AltClick
  check(A and A.Button(), "0.7.0: AltClick-Knopf beim Login angelegt")
  local spells = {}
  IsPlayerSpell = function(id) return spells[id] == true end
  local ITEMS = { [101] = { q = 2, c = 4, s = 2 }, [102] = { q = 1, c = 4, s = 2 }, [103] = { q = 3, c = 2, s = 20 },
    [104] = { q = 4, c = 2, s = 7 }, [105] = { q = 1, c = 15, s = 0 }, [106] = { q = 2, c = 0, s = 0 } }
  local slots = { [0] = { [1] = 101, [2] = 102, [3] = 103, [4] = 104, [5] = 105, [6] = 106 } }
  C_Container = { GetContainerItemInfo = function(b, sl) local id = slots[b] and slots[b][sl] if id then return { itemID = id, quality = ITEMS[id].q } end end }
  local keepInstant = C_Item.GetItemInfoInstant
  C_Item.GetItemInfoInstant = function(id) local it = ITEMS[id] if it then return id, "", "", "", 1, it.c, it.s end end
  local function Decide(sl, lines) return A.Decide(A.ReadItem(0, sl, lines)) end
  check(Decide(1) == nil, "0.7.0: ohne Verzauberkunst kein Entzaubern")
  spells[A.DISENCHANT] = true
  check(Decide(1) == "disenchant", "0.7.0: gruene Ruestung wird entzaubert")
  check(Decide(2) == nil, "0.7.0: weisse Ruestung nicht")
  check(Decide(3) == nil, "0.7.0: Angel nicht")
  check(Decide(4) == "disenchant", "0.7.0: epische Waffe wird entzaubert")
  check(Decide(6) == nil, "0.7.0: gruener Verbrauchsgegenstand nicht")
  check(Decide(5, { "Eiserne Kassette", "Verschlossen" }) == nil, "0.7.0: ohne Schlossknacken keine Kassette")
  spells[A.PICKLOCK] = true
  check(Decide(5, { "Eiserne Kassette", "Verschlossen", "Benötigt Schlossknacken (100)" }) == "picklock", "0.7.0: verschlossene Kassette wird geknackt")
  check(Decide(5, { "Eiserne Kassette", "<Rechtsklick zum Öffnen>" }) == nil, "0.7.0: geknackte Kassette nicht noch einmal")
  check(A.Macro("Entzaubern", 0, 4) == "/cast Entzaubern\n/use 0 4", "0.7.0: Makro mit Zauber und Platz")
  -- Tooltip: Hinweis immer, Knopf nur mit Alt
  local alt = false
  IsAltKeyDown = function() return alt end
  local tip = {}
  local slotBtn = CreateFrame("Button")
  slotBtn.GetLeft = function() return 300 end
  slotBtn.GetBottom = function() return 200 end
  slotBtn.GetWidth = function() return 37 end
  slotBtn.GetHeight = function() return 37 end
  slotBtn.GetEffectiveScale = function() return 0.5 end
  local tt = setmetatable({ AddLine = function(_, t) tip[#tip + 1] = t end, GetOwner = function() return slotBtn end,
    NumLines = function() return 0 end, GetName = function() return "PeonTestTip" end }, { __index = function() return function() end end })
  A.OnBagTooltip(tt, 0, 4)
  check(tip[1] == "Alt + Klick: Zauber 13262" and A.current == nil, "0.7.0: Hinweis im Tooltip, ohne Alt kein Knopf")
  alt = true
  A.OnBagTooltip(tt, 0, 4)
  check(A.current and A.current.kind == "disenchant" and A.current.macro == "/cast Zauber 13262\n/use 0 4", "0.7.0: mit Alt liegt der Knopf ueber dem Platz")
  local kb = A.Button()
  local pt = kb.points[1]
  check(#kb.points == 1 and pt[1] == "BOTTOMLEFT" and pt[2] == UIParent and pt[4] == 150 and pt[5] == 100 and kb.w == 18.5,
      "0.7.2: Knopf sitzt an der Stelle des Platzes, haengt aber an UIParent statt am Platz")
  local cleared = 0
  local keepClear = kb.ClearAllPoints
  kb.ClearAllPoints = function(s) cleared = cleared + 1; keepClear(s) end
  A.OnBagTooltip(tt, 0, 4)
  check(cleared == 0 and A.current and A.current.slot == 4 and #kb.points == 1,
      "0.7.3: Tooltip baut sich neu auf, der Knopf ueber demselben Platz bleibt unberuehrt")
  kb.ClearAllPoints = nil
  A.Hide()
  check(A.current == nil, "0.7.0: Knopf wieder weg")
  A.OnBagTooltip(tt, -1, 4)
  check(A.current == nil, "0.7.0: Bank wird nicht beachtet")
  mod.db.altClick = false
  tip = {}
  A.OnBagTooltip(tt, 0, 4)
  check(#tip == 0 and A.current == nil, "0.7.0: abgeschaltet tut nichts")
  mod.db.altClick = true
  local keepCombat = InCombatLockdown
  InCombatLockdown = function() return true end
  A.OnBagTooltip(tt, 0, 4)
  check(A.current == nil, "0.7.0: im Kampf kein Knopf")
  InCombatLockdown = keepCombat
  -- Handelsfenster: Feld "Wird nicht gehandelt" des anderen, nur Schlossknacken
  local tradeLines = { "Eiserne Kassette", "Verschlossen" }
  C_TooltipInfo = { GetTradeTargetItem = function(i) local l = {} for _, t in ipairs(tradeLines) do l[#l + 1] = { leftText = t } end return { lines = l } end }
  tip = {}
  A.OnTradeTooltip(tt, 3)
  check(#tip == 0 and A.current == nil, "0.7.0: Handel, andere Felder nicht")
  A.OnTradeTooltip(tt, 7)
  check(tip[1] == "Alt + Klick: Zauber 1804" and A.current and A.current.trade == 7 and A.current.kind == "picklock",
      "0.7.0: Handel, verschlossene Kassette im Feld 7 wird angeboten")
  local clicked
  SpellIsTargeting = function() return true end
  ClickTargetTradeButton = function(i) clicked = i end
  A.PostClick()
  check(clicked == 7 and A.current == nil, "0.7.0: Handel, nach dem Klick wird das Feld als Ziel gewaehlt")
  -- 0.8.2 (Fehlerbericht 89): Aufzeichnung
  local log = mod.db.altLog
  check(#log == 1 and log[1].what == "trade" and log[1].ok == true and log[1].targeting == true and log[1].lockdown == false,
      "0.8.2: Klick im Handel aufgezeichnet")
  fire("ADDON_ACTION_BLOCKED", "AnderesAddon", "Foo()")
  check(#log == 1, "0.8.2: Sperre anderer Addons zaehlt nicht")
  fire("ADDON_ACTION_BLOCKED", "Peon_Profession", "MainActionBar:SetPointBase()")
  check(#log == 2 and log[2].what == "blocked" and log[2].func == "MainActionBar:SetPointBase()" and log[2].near == true
      and log[2].sinceTrade == 0, "0.8.2: Sperre mit Abstand zum Klick im Handel")
  A.OnTradeTooltip(tt, 7)
  SpellIsTargeting = function() return false end
  clicked = nil
  A.PostClick()
  check(clicked == nil and log[3].targeting == false and log[3].ok == false, "0.8.2: Zauber wartet nicht, aufgezeichnet")
  SpellIsTargeting = function() return true end
  for i = 1, 25 do A.Record({ what = "trade", ok = true }) end
  check(#mod.db.altLog == A.LOG_MAX, "0.8.2: hoechstens 20 Eintraege")
  out = {}
  SlashCmdList.PEON_PROFESSION("altklick")
  check(#out >= 2 and out[1]:find("Alt + Klick im Handel", 1, true) and out[#out]:find("Handel: Ziel gewaehlt", 1, true),
      "0.8.2: /prof altklick zeigt die Aufzeichnung")
  tradeLines = { "Eiserne Kassette" }
  A.OnTradeTooltip(tt, 7)
  check(A.current == nil, "0.7.0: Handel, offene Kassette nicht")
  tradeLines = { "Eiserne Kassette", "Verschlossen" }
  spells[A.PICKLOCK] = nil
  A.OnTradeTooltip(tt, 7)
  check(A.current == nil, "0.7.0: Handel, ohne Schlossknacken nichts")
  C_TooltipInfo, SpellIsTargeting, ClickTargetTradeButton = nil, nil, nil
  C_Item.GetItemInfoInstant = keepInstant
  IsPlayerSpell, IsAltKeyDown, C_Container = nil, nil, nil
end)()

-- 0.15.0: Abklingzeiten (Cooldowns.lua, Konzept Peon_Profession_Cooldowns.md)
;(function()
  local CD = ns.Cooldowns
  local clock = 1800000000
  local keepTime, keepTS = time, C_TradeSkillUI.GetRecipeCooldown
  time = function() return clock end
  local REM = { [102] = 1200 }
  C_TradeSkillUI.GetRecipeCooldown = function(id) return REM[id] or 0, false, 0, 0 end
  GetSpellBaseCooldown = function(id) if id == 102 then return 3600000, 0 end return 0, 1500 end
  check(CD and mod.Cooldown and mod.CraftsUntil, "0.15.0: Cooldowns.lua und Schnittstelle")
  fire("TRADE_SKILL_SHOW")
  local me = ns.Codex.Me()
  local info = mod.db.cdRecipes[102]
  check(info and info.dur == 3600 and info.prof == 171 and info.out == 2458 and mod.db.cdRecipes[101] == nil, "0.15.0: Rezept mit Abklingzeit beim Lesen erkannt")
  check(mod.db.cds[me][102].ready == clock + 1200, "0.15.0: Bereitschaft als Uhrzeit gespeichert")
  -- Twink kann es auch, Zeit unbekannt
  mod.db.recipes[171][102].by["Twink-Welt"] = true
  local ci = mod:Cooldown(102)
  check(ci and ci.dur == 3600 and #ci.chars == 2, "0.15.0: alle Charaktere, die das Rezept koennen")
  local mine, twink
  for _, c in ipairs(ci.chars) do if c.me then mine = c else twink = c end end
  check(mine.known and mine.ready == clock + 1200 and twink.name == "Twink" and not twink.known, "0.15.0: eigener bekannt, Twink unbekannt, Name ohne Regelsatz")
  check(mod:Cooldown(101) == nil, "0.15.0: ohne Abklingzeit nil")
  -- Wie oft bis wann
  check(mod:CraftsUntil(102, clock, true) == 0, "0.15.0: jetzt noch nicht bereit")
  check(mod:CraftsUntil(102, clock + 1200, true) == 1, "0.15.0: einmal, wenn bereit")
  check(mod:CraftsUntil(102, clock + 1200 + 7200, true) == 3, "0.15.0: dazu einmal je volle Dauer")
  local n, list, nextR = mod:CraftsUntil(102, clock, false)
  check(n == 1 and #list == 2 and nextR == clock + 1200, "0.15.0: unbekannter Twink zaehlt als bereit, naechste Bereitschaft")
  check(mod:CraftsUntil(102, nil, false) == nil and mod:CraftsUntil(101, clock) == nil, "0.15.0: ohne Grenze oder ohne Abklingzeit nil")
  -- Rezept fuer Broker mit Abklingzeit, Namen und Beruf
  ns.Codex.byOut = nil
  local rf = mod:RecipeFor(2458)
  check(rf and rf.cd == 3600 and rf.profName == "Alchimie" and rf.names[1] == "Testchar" and rf.names[2] == "Twink", "0.15.0: RecipeFor mit Abklingzeit, Beruf und Namen")
  check(mod:RecipeFor(5997).cd == nil, "0.15.0: RecipeFor ohne Abklingzeit")
  -- Texte
  check(CD.When(clock + 600) == "in 10 Min." and CD.When(clock - 5) == "bereit" and CD.When(0, false) == "unbekannt", "0.15.0: Zeit als Text")
  check(CD.DurText(3600) == "1 Std." and CD.DurText(5400) == "1 Std. 30 Min." and CD.DurText(86400 * 3) == "3 Tag(e)" and CD.DurText(nil, true) == "Tageswechsel", "0.15.0: Dauer als Text")
  -- Meldung, wenn bereit
  local played = {}
  PlaySound = function(id) played[#played + 1] = id end
  out = {}
  check(CD.Check(false) == 0, "0.15.0: noch nichts bereit")
  clock = clock + 1300
  check(CD.Check(false) == 1 and out[#out]:find("ist wieder bereit", 1, true) and out[#out]:find("Testchar", 1, true) and #played == 1, "0.15.0: Meldung im Chat mit Ton")
  check(CD.Check(false) == 0, "0.15.0: nur einmal je Bereitschaft")
  -- Twink: Meldung fuer Twinks abschaltbar, Glocke je Rezept
  mod.db.cds["Twink-Welt"] = { [102] = { ready = clock - 10, seen = clock - 100 } }
  mod.db.cdWarnAlts = false
  check(CD.Check(false) == 0, "0.15.0: Twinks ohne Meldung, wenn abgeschaltet")
  mod.db.cdWarnAlts = true
  mod.db.cds["Twink-Welt"][102].ready = clock - 5
  CD.SetBell("Twink-Welt", 102, false)
  check(CD.Check(false) == 0 and mod.db.cdBell["Twink-Welt/102"] == false, "0.15.0: Glocke aus")
  CD.SetBell("Twink-Welt", 102, true)
  mod.db.cds["Twink-Welt"][102].ready = clock - 1
  mod.db.cds[me][102].ready = clock - 1
  out = {}
  check(CD.Check(true) == 2 and #out == 1 and out[1]:find("2 Rezepte", 1, true), "0.15.0: beim Einloggen zusammengefasst")
  -- Bildschirmmitte nur mit Haken
  local center
  UIErrorsFrame = { AddMessage = function(_, t) center = t end }
  mod.db.cdCenter = true
  mod.db.cds[me][102].ready = clock
  CD.Check(false)
  check(center and center:find("bereit", 1, true), "0.15.0: zusaetzlich in der Bildschirmmitte")
  mod.db.cdCenter, UIErrorsFrame, PlaySound = false, nil, nil
  -- Herstellen liest die Abklingzeit neu
  REM[102] = 3600
  CD.OnCast("player", 102)
  check(mod.db.cds[me][102].ready == clock + 3600, "0.15.0: nach dem Herstellen neu gelesen")
  REM[104] = 0
  CD.OnCast("player", 104)
  check(mod.db.cdRecipes[104] == nil, "0.15.0: Rezept ohne Abklingzeit bleibt draussen")
  -- Abklingzeiten im Codex (ab 0.15.0 dritter Knopf, das Fenster hat keine Reiter mehr)
  ns.Window.Open(171)
  check(ns.Window.cxCdBtn and not ns.Cooldowns.panel.shown, "0.15.0: Knopf Abklingzeiten in der Leiste des Codex")
  ns.Window.cxCdBtn.scripts.OnClick(ns.Window.cxCdBtn)
  local items = ns.Cooldowns.table.items
  check(mod.db.codexMode == "cooldowns" and ns.Cooldowns.panel.shown and not ns.Window.cxRecPanel.shown and not ns.Window.cxSearch.shown,
    "0.15.0: Abklingzeiten statt Rezepten")
  check(#items == 2 and ns.Window.status.text.text:find("2 Rezepte mit Abklingzeit", 1, true), "0.15.0: Abklingzeiten mit einer Zeile je Charakter")
  check(items[1].sort == 0 and items[1].whenT:find("bereit", 1, true), "0.15.0: bereite oben")
  local twRow
  for _, it in ipairs(items) do if it.who == "Twink-Welt" then twRow = it end end
  ns.Cooldowns.table.o.columns[6].onButton(twRow)
  check(mod.db.cdBell["Twink-Welt/102"] == false, "0.15.0: Knopf schaltet die Meldung")
  -- Pruefen
  local pl = table.concat(CD.ProbeLines(), "|")
  check(pl:find("GetRecipeCooldown da", 1, true) and pl:find("GetSpellBaseCooldown da", 1, true), "0.15.0: /prof pruefen nennt die Funktionen")
  -- vergessen
  CD.ForgetMe()
  check(mod.db.cds[me] == nil and mod.db.cds["Twink-Welt"], "0.15.0: vergessen nur fuer diesen Charakter")
  mod.db.recipes[171][102].by["Twink-Welt"] = nil
  mod.db.cds, mod.db.cdRecipes, mod.db.cdBell, mod.db.cdDone = {}, {}, {}, {}
  time, C_TradeSkillUI.GetRecipeCooldown, GetSpellBaseCooldown = keepTime, keepTS, nil
  ns.Window.cxRecBtn.scripts.OnClick(ns.Window.cxRecBtn)
  check(mod.db.codexMode == "recipes" and not ns.Cooldowns.panel.shown and ns.Window.cxRecPanel.shown, "0.15.0: zurueck zu den Rezepten")
end)()

-- Starter-Text und Slash
ns.Window.Open(186)
check(ns.LauncherText() == "Bergbau 40/75", "Text fuer Peon_Panel: gewaehlter Beruf")
mod.db.sel = 0
check(ns.LauncherText() == "Alchimie 89/150", "Text fuer Peon_Panel: erster nicht fertiger Beruf")
local wasOpen = ns.Window.IsOpen()
SlashCmdList.PEON("profession")
check(ns.Window.IsOpen() ~= wasOpen, "/peon profession schaltet das Fenster")
SlashCmdList.PEON("profession optionen")
check(out[#out] == "OPEN Peon/Profession", "/peon profession optionen oeffnet Seite")

local nerr = 0 for _, l in ipairs(out) do if l:find("Fehler") then nerr = nerr + 1 end end
check(nerr == 0, "keine Fehlermeldungen")
print("ALLE TESTS OK")
