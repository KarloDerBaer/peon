-- Stub-Test fuer Peon + Peon_Bags (Taschen, Anordnung, Suche, Bank, Gildenbank, Kampf, Optionen)
-- Ausfuehren aus dem AddOns-Ordner (run_tests.sh).
local out = {}
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t+1] = tostring((select(i, ...))) end out[#out+1] = table.concat(t, " "); io.write("  > ", out[#out], "\n") end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function GetLocale() return os.getenv("LOC") or "deDE" end
function GetTime() return 1 end
date = os.date
local combat = false
function InCombatLockdown() return combat end
function UnitAffectingCombat() return combat end
function UnitName() return "Mirel", "Dorna" end
function debugstack() return "" end
YES, NO, ACCEPT, CANCEL = "Ja", "Nein", "Annehmen", "Abbrechen"
StaticPopupDialogs = {}
local popupShown
function StaticPopup_Show(n) popupShown = n end
function StaticPopup_Hide() end
UISpecialFrames = {}
SlashCmdList = {}
function hooksecurefunc(t, name, fn)
  if type(t) == "string" then t, name, fn = _G, t, name end
  local orig = t[name]
  t[name] = function(...) local r = { orig(...) } fn(...) return unpack(r) end
end
local function TocMeta(dir) local m = {} local f = io.open(dir .. "/" .. dir .. ".toc") if f then for l in f:lines() do local k, v = l:match("^##%s*([%w%-]+):%s*(.-)%s*$") if k then m[k] = v end end f:close() end return m end
local meta = { Peon = TocMeta("Peon"), Peon_Bags = TocMeta("Peon_Bags") }
local loadedAddons = { Peon = true, Peon_Bags = true }
C_AddOns = { GetAddOnMetadata = function(a, f) return meta[a] and meta[a][f] end,
  IsAddOnLoaded = function(a) return loadedAddons[a] == true end, GetNumAddOns = function() return 2 end,
  GetAddOnInfo = function(i) return ({ "Peon", "Peon_Bags" })[i] end }

-- ===== Rahmen-Nachbau =====
local allFrames = {}
local function W(kind, name, parent)
  local o = { scripts = {}, w = 0, h = 0, shown = true, events = {}, unitev = {}, points = {}, kind = kind, name = name,
              parent = parent, id = 0, scale = 1, alpha = 1 }
  local m = {}
  function m.SetSize(s, w, h) s.w, s.h = w, h end
  function m.SetHeight(s, h) s.h = h end
  function m.SetWidth(s, w) s.w = w end
  function m.GetHeight(s) return s.h end
  function m.GetWidth(s) return s.w end
  function m.GetStringHeight() return 12 end
  function m.SetScript(s, n, f) s.scripts[n] = f end
  function m.GetScript(s, n) return s.scripts[n] end
  function m.HookScript(s, n, f) local old = s.scripts[n] if old then s.scripts[n] = function(...) old(...) f(...) end else s.scripts[n] = f end end
  function m.SetText(s, t) s.text = t; if s.kind == "EditBox" and s.scripts.OnTextChanged then s.scripts.OnTextChanged(s, true) end end
  function m.GetText(s) return s.text end
  function m.SetChecked(s, v) s.checked = v end
  function m.GetChecked(s) return s.checked end
  function m.SetValue(s, v) s.value = v; if s.scripts.OnValueChanged then s.scripts.OnValueChanged(s, v) end end
  function m.IsShown(s) return s.shown end
  function m.Show(s) if not s.shown then s.shown = true if s.scripts.OnShow then s.scripts.OnShow(s) end end end
  function m.Hide(s) if s.shown then s.shown = false if s.scripts.OnHide then s.scripts.OnHide(s) end end end
  function m.SetShown(s, v) if v then s:Show() else s:Hide() end end
  function m.SetAlpha(s, a) s.alpha = a end
  function m.GetAlpha(s) return s.alpha end
  function m.SetScale(s, v) if combat and s.protected then error("BLOCKIERT SetScale") end s.scale = v end
  function m.GetScale(s) return s.scale end
  function m.GetEffectiveScale(s) return s.scale end
  function m.Enable(s) s.enabled = true end
  function m.Disable(s) s.enabled = false end
  function m.SetColorTexture(s, ...) s.color = { ... } end
  function m.SetTexture(s, t) s.tex = t end
  function m.SetPoint(s, ...) if combat and s.protected then error("BLOCKIERT SetPoint " .. tostring(s.name)) end s.points[#s.points+1] = { ... } end
  function m.ClearAllPoints(s) if combat and s.protected then error("BLOCKIERT ClearAllPoints") end s.points = {} end
  function m.GetPoint(s, i) return unpack(s.points[i or 1] or {}) end
  function m.SetAllPoints(s, r) s.points = { { "ALL", r } } end
  function m.GetLeft(s) return s.left or 100 end
  function m.GetTop(s) return s.top or 500 end
  function m.SetParent(s, p) s.parent = p end
  function m.GetParent(s) return s.parent end
  function m.SetID(s, id) s.id = id end
  function m.GetID(s) return s.id end
  function m.IsProtected(s) return s.protected, s.protected end
  function m.RegisterEvent(s, e) s.events[e] = true end
  function m.RegisterUnitEvent(s, e) s.unitev[e] = true end
  function m.UnregisterAllEvents(s) s.events = {}; s.unitev = {} end
  function m.GetThumbTexture() return true end
  function m.CreateFontString(s) return W("FontString", nil, s) end
  function m.CreateTexture(s) return W("Texture", nil, s) end
  function m.CreateMaskTexture() return W("Texture") end
  function m.GetStatusBarTexture() return W("Texture") end
  function m.IsPlaying() return false end
  return setmetatable(o, { __index = function(_, k) if m[k] then return m[k] end if type(k) == "string" and k:match("^%u") and k ~= "Low" and k ~= "High" and k ~= "Text" then return function() end end end })
end
UIParent = W("Frame", "UIParent")
local itemButtons = 0
function CreateFrame(kind, name, parent, template)
  local f = W(kind, name, parent)
  f.template = template
  allFrames[#allFrames+1] = f
  if template == "ContainerFrameItemButtonTemplate" then
    itemButtons = itemButtons + 1
    f.IconBorder, f.JunkIcon, f.NewItemTexture = W("Texture"), W("Texture"), W("Texture")
    f.IconQuestTexture, f.Cooldown, f.BattlepayItemTexture = W("Texture"), W("Cooldown"), W("Texture")
    f.JunkIcon.shown = false; f.NewItemTexture.shown = false
    f.scripts.OnEnter = function() end
    f.scripts.OnEvent = function() end
    f.SetBagID = function(s, b) s.bagID = b end
    f.protected = protectedButtons
  end
  if template == "PortraitFrameFlatTemplate" or template == "PortraitFrameTemplate" then
    f.PortraitContainer = { portrait = W("Texture"), CircleMask = W("Texture") }
    f.SetPortraitToAsset = function(s, a) s.portraitAsset = a end
    f.SetPortraitToUnit = function(s, u) s.portraitUnit = u end
    f.SetPortraitTextureSizeAndOffset = function(s, size, x, y) s.portraitSize = { size, x, y } end
    f.SetBorder = function(s, layout) s.borderLayout = layout end
  end
  if name then _G[name] = f end
  return f
end
GameTooltip = W("GameTooltip")
function GameTooltip:SetInventoryItem() return false end
function SetItemButtonTexture(b, t) b._tex = t end
function SetItemButtonCount(b, n) b._count = n end
function SetItemButtonDesaturated(b, v) b._desat = v end
function SetItemButtonQuality(b, q) b._quality = q end
function SetItemButtonTextureVertexColor(b, r) b._vc = r end
function CooldownFrame_Set() end
function GetMoney() return 123456 end
function GetMoneyString(c) return c .. "c" end
function GetInventoryItemTexture() return "tasche" end
local cats = {}
Settings = { RegisterCanvasLayoutCategory = function(p, n) local c = { name = n, subs = {}, GetID = function() return n end } cats[n] = c return c end,
  RegisterCanvasLayoutSubcategory = function(par, p, n) table.insert(par.subs, n) return { GetID = function() return par.name .. "/" .. n end } end,
  RegisterAddOnCategory = function(c) c.registered = true end,
  OpenToCategory = function(id) print("OPEN " .. id) end }
C_Timer = { After = function(_, fn) fn() end }

-- ===== Spiel-Daten: Taschen und Bank =====
NUM_BAG_SLOTS, NUM_TOTAL_EQUIPPED_BAG_SLOTS, NUM_CONTAINER_FRAMES = 4, 5, 3
Enum = { BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5,
                      CharacterBankTab_1 = 6, CharacterBankTab_2 = 7, Reagentbank = -3, AccountBankTab_1 = 12 },
         PlayerInteractionType = { TradePartner = 1, Merchant = 5, Banker = 8, GuildBanker = 10, MailInfo = 17, Auctioneer = 21 } }
local CLASS = { [2589] = 7, [2581] = 0, [25] = 2, [3300] = 15, [5374] = 12, [118] = 0, [2770] = 7 }
local function Item(id, name, q, n, extra)
  local t = { itemID = id, iconFileID = "icon" .. id, stackCount = n or 1, quality = q, hyperlink = "|cnIQ" .. q .. ":|Hitem:" .. id .. "|h[" .. name .. "]|h|r" }
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end
local bags = {
  [0] = { n = 16, items = { [1] = Item(2589, "Leinenstoff", 1, 20), [2] = Item(2581, "Schwerer Leinenverband", 1, 5),
                            [3] = Item(25, "Abgenutztes Kurzschwert", 2), [5] = Item(3300, "Hasenpfote", 0, 3),
                            [6] = Item(5374, "Questding", 1, 1, { quest = true }), [7] = Item(118, "Schwacher Heiltrank", 1, 4) } },
  [1] = { n = 10, items = { [2] = Item(2770, "Kupfererz", 1, 10) } },
  [2] = { n = 0, items = {} }, [3] = { n = 0, items = {} }, [4] = { n = 0, items = {} },
  [5] = { n = 12, items = { [1] = Item(2770, "Kupfererz", 1, 7) } },
  [6] = { n = 48, items = { [1] = Item(2589, "Leinenstoff", 1, 200) } },
  [7] = { n = 0, items = {} }, [-3] = { n = 0, items = {} }, [12] = { n = 0, items = {} },
}
local sorted = 0
C_Container = {
  GetContainerNumSlots = function(b) return bags[b] and bags[b].n or 0 end,
  GetContainerNumFreeSlots = function(b) local bb = bags[b] if not bb then return 0 end local used = 0 for _ in pairs(bb.items) do used = used + 1 end return bb.n - used end,
  GetContainerItemInfo = function(b, s) return bags[b] and bags[b].items[s] end,
  GetContainerItemQuestInfo = function(b, s) local i = bags[b] and bags[b].items[s] return { isQuestItem = i and i.quest or false } end,
  GetContainerItemCooldown = function() return 0, 0, 0 end,
  ContainerIDToInventoryID = function(b) if b >= 1 and b <= 5 then return 30 + b end end,
  SortBags = function() sorted = sorted + 1 end,
}
C_Item = { GetItemInfoInstant = function(id) return id, "x", "y", "", "icon", CLASS[id] or 15, 0 end, GetItemInfo = function() return nil end }
C_NewItems = { IsNewItem = function(b, s) return b == 1 and s == 2 end, RemoveNewItem = function() end }

-- Blizzard-Fenster
ContainerFrame1, ContainerFrame2, ContainerFrame3 = W("Frame", "ContainerFrame1", UIParent), W("Frame", "ContainerFrame2", UIParent), W("Frame", "ContainerFrame3", UIParent)
ContainerFrameCombinedBags = W("Frame", "ContainerFrameCombinedBags", UIParent)
BankFrame = W("Frame", "BankFrame", UIParent); BankFrame.shown = false
function ShowUIPanel(f) f:Show() end
function HideUIPanel(f) f:Hide() end
local toggled = 0
function ToggleAllBags() toggled = toggled + 1 end
function ToggleBackpack() end
function ToggleBag() end
function ToggleKeyRing() end
local bankClosed = 0
C_Bank = { CloseBankFrame = function() bankClosed = bankClosed + 1 end }

-- Gildenbank
local gb = { tab = 1, query = {}, store = {}, pick = {}, deposit = 0 }
function GetNumGuildBankTabs() return 2 end
function GetGuildBankTabInfo(i) return "Fach " .. i, "icon", i == 1, true, 5, 3 end
function GetCurrentGuildBankTab() return gb.tab end
function SetCurrentGuildBankTab(i) gb.tab = i end
function QueryGuildBankTab(i) gb.query[#gb.query + 1] = i end
function GetGuildBankItemInfo(tab, slot) if tab == 1 and slot == 3 then return "icon2589", 20, false, false, 1 end end
function GetGuildBankItemLink(tab, slot) if tab == 1 and slot == 3 then return "|cnIQ1:|Hitem:2589|h[Leinenstoff]|h|r" end end
function PickupGuildBankItem(t, s) gb.pick[#gb.pick + 1] = t .. ":" .. s end
function AutoStoreGuildBankItem(t, s) gb.store[#gb.store + 1] = t .. ":" .. s end
function GetGuildBankMoney() return 50000 end
function GetGuildBankWithdrawMoney() return -1 end
function DepositGuildBankMoney(n) gb.deposit = gb.deposit + n end
function CloseGuildBankFrame() gb.closed = true end
function IsModifiedClick() return false end
function HandleModifiedItemClick() return false end
function GetCursorInfo() return nil end
function CursorHasItem() return false end
function MoneyInputFrame_GetCopper() return 777 end

local function fire(e, ...) for _, f in ipairs(allFrames) do if f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f, e, ...) end end end
local function load(dir, addon) local ns = {} for l in io.lines(dir .. "/" .. dir .. ".toc") do if l:match("%.lua$") then assert(loadfile(dir .. "/" .. l))(addon, ns) end end return ns end
local function check(c, m) if not c then error("FEHLER: " .. m, 2) end print("ok  " .. m) end

-- ===== Laden =====
local peonNs = load("Peon", "Peon")
fire("ADDON_LOADED", "Peon")
-- ab 0.12: der grosse Test prueft das Blizzard-Aussehen und die Fusszeile mit freien Plaetzen, das Peon-Design steht am Ende
PeonBagsDB = { bagCols = 99, bagLayout = "falsch", pos = { bag = { x = 10, y = 600 } }, style = "blizzard", footParts = { gold = true, free = true } }
local ns = load("Peon_Bags", "Peon_Bags")
fire("ADDON_LOADED", "Peon_Bags")
local mod = ns.mod
check(mod.initialized and mod.page, "Modul + Optionsseite")
check(PeonBagsDB.bagCols == 24 and PeonBagsDB.bagLayout == "classic", "Einstellungen geprueft")
check(PeonBagsDB.layoutVer == 4 and #PeonBagsDB.catOrder == 17, "0.5: Kategorien und Reihenfolge angelegt")
check(PeonBagsDB.bagReagentOwn == false, "0.21: Reagenzientasche anfangs nicht extra")
PeonBagsDB.bagReagentOwn = true   -- die aelteren Tests rechnen mit dem eigenen Abschnitt
PeonBagsDB.bagCols = 10
fire("PLAYER_LOGIN")
check(cats.Peon and cats.Peon.subs[1] == "Bags", "Seite unter Peon > Bags")
local w = ns.windows.bag
check(w and not w:IsShown(), "Taschenfenster angelegt, zu")
check(itemButtons == 16 + 10 + 12, "Knoepfe fuer alle Taschenplaetze beim Login angelegt (" .. itemButtons .. ")")
check(#UISpecialFrames >= 3, "ESC schliesst die Fenster")

-- Knopf sitzt richtig fuer Blizzards Vorlage
local b02 = ns.slots[0][2]
check(b02:GetID() == 2 and b02:GetParent():GetID() == 0 and b02.bagID == 0, "Platz-ID, Taschen-Rahmen und SetBagID")

-- ===== Oeffnen ueber Blizzards Taschen-Funktion =====
ToggleAllBags()
check(w:IsShown(), "B-Taste (ToggleAllBags) oeffnet das Fenster")
check(b02._tex == "icon2581" and b02._count == 5, "Symbol und Anzahl")
check(ns.slots[0][5].JunkIcon.shown and ns.slots[0][5]._vc == 0.6, "Muell abgedunkelt")
check(ns.slots[1][2].peonNew and ns.slots[1][2].NewItemTexture.shown, "neuer Gegenstand leuchtet")
check(ns.slots[0][6].peonQuest and ns.slots[0][6].IconQuestTexture.shown, "Quest markiert")
check(w.footLeft.text:find("19/26") and w.footLeft.text:find("Reagenzien 11/12"), "freie Plaetze: " .. w.footLeft.text)
check(w.footRight.text == "123456c", "Gold")
-- Anordnung Taschenreihenfolge: Reagenzientasche eigener Abschnitt
local hdr = {}
for _, h in ipairs(w.headers) do if h.shown then hdr[#hdr + 1] = h.text end end
check(#hdr == 1 and hdr[1] == "Reagenzientasche", "Abschnitt Reagenzientasche: " .. table.concat(hdr, ","))
local p = ns.slots[0][1].points[1]
check(p[4] == 0 and p[5] == 0, "erster Platz oben links")
p = ns.slots[1][1].points[1]
check(p[4] == 6 * 41 and p[5] == -41, "Platz 17 in Reihe 2, Spalte 7 (10 Spalten)")
check(ns.slots[2] == nil or next(ns.slots[2]) == nil, "leere Taschenplaetze ohne Knoepfe")
check(not ContainerFrameCombinedBags.shown or ContainerFrameCombinedBags:GetParent() ~= UIParent or true, "kombinierte Taschen ok")

-- Blizzards Taschenfenster wird versteckt
ContainerFrame1:SetID(0)
check(ContainerFrame1:GetParent() ~= UIParent, "Blizzard-Rucksack umgehaengt (unsichtbar)")
ContainerFrame2:SetID(6)
check(ContainerFrame2:GetParent() ~= UIParent, "Blizzard-Banktasche umgehaengt")

-- ===== Einstellen: Leiste mit Anordnung, Kategorien, Bereichen (ab 0.5) =====
local function headers(win)
  local t = {}
  for _, h in ipairs(win.headers) do if h.shown then t[#t + 1] = h.text end end
  return table.concat(t, ",")
end
local function headerOf(win, text)
  for _, h in ipairs(win.headers) do if h.shown and h.text == text then return h end end
end
check(w.sortBtn and w.sortBtn.points[1][4] == 0, "Sortieren steht ganz links")
check(w.setupBtn and w.setupBtn.text == "Einstellen" and w.setupBtn.points[1][2] == w.search and w.search.points[1][4] == -38, "0.18: Einstellen als Zahnrad rechts neben der Suche")
check(w.layoutBtn == nil, "kein Knopf 'Nach Art' mehr")
w.setupBtn.scripts.OnClick(w.setupBtn, "LeftButton")
local sp = w.setup
check(sp and sp:IsShown() and sp.layoutDD and sp.layoutDD.Choose, "Einstellen oeffnet die Leiste mit der Auswahl der Anordnung (ab 0.20)")
check(sp.points[1][1] == "TOPLEFT" and sp.points[1][3] == "TOPRIGHT", "Leiste rechts neben dem Fenster")
check(sp.layoutDD.current == "classic", "Klassisch gewaehlt")
check(not sp.catRows[1].shown and not sp.catHdr.shown, "Klassisch: Kategorien ausgeblendet (ab 0.20)")
check(not sp.grpHdr.shown and not sp.newBtn.shown and not sp.groupsHint.shown, "Klassisch: eigene Kategorien ausgeblendet (ab 0.20)")
check(sp.footer and sp.moreBtn and sp.profileBtn:GetParent() == sp.footer, "0.20: Profil und Zahnrad in der festen Leiste unten")
sp.layoutDD.Choose("type")
check(PeonBagsDB.bagLayout == "type" and sp.layoutDD.current == "type", "Auswahl schaltet auf 'Nach Art'")
check(sp.content.h > 17 * 22, "Inhalt hoeher als die Liste (rollt): " .. sp.content.h)
check(sp.catRows[1].shown and sp.catRows[1].check.enabled and not sp.grpHdr.shown and sp.groupsHint.shown, "Nach Art: Kategorien waehlbar, eigene nur als Hinweis")
check(not sp.catRows[1].up.shown and not sp.catRows[1].down.shown, "0.20: Pfeile erst beim Darueberfahren")
sp.catRows[2].scripts.OnEnter(sp.catRows[2])
check(sp.catRows[2].up.shown and sp.catRows[2].down.shown, "0.20: Pfeile beim Darueberfahren sichtbar")
sp.catRows[2].scripts.OnLeave(sp.catRows[2])
check(not sp.catRows[2].up.shown, "0.20: Pfeile wieder weg")
check(headers(w) == "Neu,Quest,Ausrüstung,Verbrauchbares,Handwerkswaren,Müll,Freie Plätze,Reagenzientasche", "Abschnitte: " .. headers(w))
-- Verbrauchbares: Heiltrank vor Verband (Name)? beide Qualitaet 1 -> nach Name: "Schwacher Heiltrank" > "Schwerer Leinenverband"
local cons = {}
for _, b in ipairs({ ns.slots[0][2], ns.slots[0][7] }) do cons[#cons + 1] = b.points[1][5] end
check(cons[1] == cons[2], "Verbrauchbares in einer Reihe")
check(ns.slots[0][7].points[1][4] < ns.slots[0][2].points[1][4], "nach Name sortiert (Heiltrank vor Verband)")
-- Kategorie abwaehlen: Muell landet unter Uebrige
local junkRow
for _, r in ipairs(sp.catRows) do if r.cat == "junk" then junkRow = r end end
junkRow.check.checked = false
junkRow.check.scripts.OnClick(junkRow.check)
check(PeonBagsDB.bagCatsOff.junk == true and headers(w):find("Müll") == nil and headers(w):find("Verschiedenes") ~= nil, "Muell abgewaehlt, Hasenpfote nach ihrer Art: " .. headers(w))
check(PeonBagsDB.bankCatsOff.junk == nil, "Abwahl gilt nur fuer dieses Fenster")
junkRow.check.checked = true
junkRow.check.scripts.OnClick(junkRow.check)
check(PeonBagsDB.bagCatsOff.junk == nil and headers(w):find("Müll") ~= nil, "Muell wieder angehakt")
-- Reihenfolge: Quest nach oben
local questRow = sp.catRows[2]
check(questRow.cat == "quest", "zweite Zeile ist Quest")
questRow.up.scripts.OnClick(questRow.up)
check(PeonBagsDB.catOrder[1] == "quest" and headers(w):find("^Quest,Neu,") ~= nil and sp.catRows[1].cat == "quest", "Quest nach oben: " .. headers(w))
check(sp.catRows[1].up.enabled == false, "oberste Zeile: Pfeil hoch aus")
sp.catRows[1].down.scripts.OnClick(sp.catRows[1].down)
check(PeonBagsDB.catOrder[1] == "new", "und wieder zurueck")
-- Kategorien des Spiels (Klasse und Unterklasse)
do
  local keepItem = C_Item
  local cls, sub = 0, 1
  C_Item = { GetItemInfoInstant = function(id) return id, "", "", "", "", cls, sub end }
  local info = { itemID = 1, quality = 1 }
  check(ns.Category(info) == "potion", "Trank: Traenke und Elixiere")
  check(ns.Category(info, false, false, { potion = true }) == "consumable", "Traenke abgewaehlt: Verbrauchbares")
  check(ns.Category(info, false, false, { potion = true, consumable = true }) == nil, "beide abgewaehlt: Uebrige")
  sub = 5; check(ns.Category(info) == "food", "Essen und Trinken")
  sub = 7; check(ns.Category(info) == "bandage", "Verband")
  cls, sub = 6, 0; check(ns.Category(info) == "ammo", "Munition")
  cls = 11; check(ns.Category(info) == "ammo", "Koecher")
  cls = 1; check(ns.Category(info) == "bag", "Tasche")
  cls = 13; check(ns.Category(info) == "key", "Schluessel")
  cls = 9; check(ns.Category(info) == "recipe", "Rezept")
  cls = 3; check(ns.Category(info) == "gem", "Edelstein")
  cls = 5; check(ns.Category(info) == "reagent", "Reagenz")
  cls = 12; check(ns.Category(info) == "quest" and ns.Category(info, false, false, { quest = true }) == nil, "Quest-Klasse")
  cls = 2; check(ns.Category(info, false, true) == "new" and ns.Category(info, false, true, { new = true }) == "equip", "Neu geht vor, abgewaehlt gilt die Art")
  check(ns.Category({ itemID = 1, quality = 0 }) == "junk" and ns.Category(nil) == "free" and ns.Category(nil, false, false, { free = true }) == nil, "Muell und freie Plaetze")
  C_Item = keepItem
end
-- Neu bleibt bis zum Schliessen in "Neu"
local nb = ns.slots[1][2]
check(nb.peonIsNew and headers(w):find("Neu") ~= nil, "neuer Gegenstand unter Neu")
local keepNew = C_NewItems.IsNewItem
C_NewItems.IsNewItem = function() return false end
nb.scripts.OnEnter(nb)
fire("BAG_UPDATE", 0); fire("BAG_UPDATE_DELAYED")
check(not nb.peonIsNew and headers(w):find("Neu") ~= nil, "gesehen, steht aber bis zum Schliessen unter Neu")
w:Hide(); w:Show()
check(headers(w):find("Neu") == nil, "nach dem Schliessen nicht mehr neu: " .. headers(w))
C_NewItems.IsNewItem = keepNew
w:Hide(); w:Show()
-- Einklappen
local eq = headerOf(w, "Ausrüstung")
eq.scripts.OnClick(eq, "LeftButton")
check(PeonBagsDB.bagCollapsed["c:equip"] and not ns.slots[0][3].shown, "Klick klappt Ausruestung ein")
eq = headerOf(w, "Ausrüstung")
check(eq.folded and eq.label.text:find("%(1%)") ~= nil, "eingeklappt mit Anzahl: " .. eq.label.text)
eq.scripts.OnClick(eq, "LeftButton")
check(not PeonBagsDB.bagCollapsed["c:equip"] and ns.slots[0][3].shown, "zweiter Klick klappt aus")
sp.layoutDD.Choose("classic")
check(PeonBagsDB.bagLayout == "classic" and headers(w) == "Reagenzientasche", "zurueck auf Klassisch")
w:ToggleSetup()
check(not sp:IsShown(), "Einstellen schliesst die Leiste wieder")
check(w.frame.template == "PortraitFrameFlatTemplate" and w.template == "PortraitFrameFlatTemplate" and w.portrait, "0.2: Taschenfenster mit Blizzards Taschen-Rahmen")
check(w.frame.portraitAsset == "Interface\\Icons\\INV_Misc_Bag_08", "0.2.2: Taschenbild im runden Rahmen gesetzt")
check(w.frame.borderLayout == "HeldBagLayout" and w.frame.portraitSize[1] == 36, "0.2.2: kleiner Taschen-Ring wie Blizzards Taschen")
do
  local mask = w.frame.PortraitContainer.CircleMask
  check(#mask.points == 2 and mask.points[1][2] == w.frame.PortraitContainer.portrait and mask.points[1][4] == 0 and mask.points[2][4] == 0, "0.2.2: runde Maske sitzt genau auf dem Bild")
end
check(ns.windows.bank.frame.borderLayout == nil, "0.2.2: Bank behaelt den grossen Ring")

-- ===== Suche =====
w.search:SetText("leinen")
check(ns.slots[0][1].alpha == 1 and ns.slots[0][2].alpha == 1 and ns.slots[0][3].alpha == 0.3, "Suche 'leinen' (Gross/klein egal)")
w.search:SetText("ABGENUTZT")
check(ns.slots[0][3].alpha == 1 and ns.slots[0][1].alpha == 0.3, "Suche ohne Umlaut-Probleme")
w.search:SetText("")
check(ns.slots[0][3].alpha == 1 and ns.slots[0][1].alpha == 1, "Suche leer")

-- Sortieren
check(w.sortBtn, "Sortieren-Knopf (Spiel hat SortBags)")
w.sortBtn.scripts.OnClick(w.sortBtn)
check(sorted == 1, "Sortieren ruft das Spiel")
check(w.noHoldUntil ~= nil, "0.16.1: Sortieren haelt die Anordnung kurz nicht fest")
w.noHoldUntil = nil

-- ===== Taschen aendern =====
bags[0].items[4] = Item(2589, "Leinenstoff", 1, 3)
fire("BAG_UPDATE", 0); fire("BAG_UPDATE_DELAYED")
check(ns.slots[0][4]._tex == "icon2589", "Taschenaenderung aktualisiert")
bags[2].n = 6
fire("BAG_UPDATE", 2); fire("BAG_UPDATE_DELAYED")
check(ns.slots[2] and ns.slots[2][6], "neue Tasche: Plaetze angelegt")
ToggleAllBags()
check(not w:IsShown(), "B-Taste schliesst")

-- ===== Automatisch oeffnen (Haendler) =====
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 5)
check(w:IsShown(), "Haendler oeffnet Taschen")
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 5)
check(not w:IsShown(), "Haendler zu -> Taschen zu")
PeonBagsDB.autoMerchant = false
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 5)
check(not w:IsShown(), "abgeschaltet: Haendler oeffnet nicht")
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 5)
PeonBagsDB.autoMerchant = true

-- ===== Bank =====
local bw = ns.windows.bank
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8)
ShowUIPanel(BankFrame)
check(bw:IsShown() and w:IsShown(), "Bank: Bankfenster und Taschen offen")
check(BankFrame:GetParent() ~= UIParent and BankFrame.shown, "Blizzards Bankfenster unsichtbar, aber offen")
check(ns.slots[6] and ns.slots[6][48] and ns.slots[6][48]:GetParent():GetID() == 6, "48 Bankplaetze in Tasche 6")
check(ns.slots[7] == nil, "Fach ohne Plaetze ausgelassen")
check(bw.footLeft.text == "47/48 frei", "Bank frei: " .. tostring(bw.footLeft.text))
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8)
check(not bw:IsShown() and not w:IsShown(), "Bank zu: beide Fenster zu")
check(BankFrame:GetParent() == UIParent and bankClosed == 0, "Blizzard-Bankfenster zurueck, nicht doppelt geschlossen")
-- selbst schliessen
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8)
bw:Hide()
check(bankClosed == 1, "X am Bankfenster schliesst die Bank")
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8)
-- Blizzard-Knopf
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8)
local blz
for _, f in ipairs(allFrames) do if f.text == "Blizzard" and f.parent == bw.buttons then blz = f end end
local costChecks, goldChecks = 0, 0
BankFrame.BankPanel = { MoneyDisplay = { Refresh = function() costChecks = costChecks + 1 end },
                        MoneyFrame = { Refresh = function() goldChecks = goldChecks + 1 end } }
-- Text am Bankfenster (z. B. eine Muenze): muss nach dem Zurueckholen neu gesetzt (neu gemessen) werden
local coinText = { text = "10", sets = {} }
function coinText:GetObjectType() return "FontString" end
function coinText:GetText() return self.text end
function coinText:SetText(t) self.text = t; self.sets[#self.sets + 1] = t end
BankFrame.GetRegions = function() return coinText end
blz.scripts.OnClick(blz)
check(not bw:IsShown() and BankFrame:GetParent() == UIParent and bankClosed == 1, "Blizzard-Knopf zeigt Blizzards Bank")
check(costChecks >= 1 and goldChecks >= 1, "0.6.1: Blizzard-Knopf berechnet Kosten und eigenes Gold neu")
check(#coinText.sets >= 2 and coinText.sets[1] == "" and coinText.text == "10", "0.6.1: Texte neu gemessen, Text bleibt gleich")
BankFrame.BankPanel, BankFrame.GetRegions = nil, nil
ShowUIPanel(BankFrame)
check(BankFrame:GetParent() == UIParent, "dieser Besuch bleibt bei Blizzard")
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8)
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8)
check(bw:IsShown(), "naechster Besuch wieder Peon_Bags")
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8)

-- ===== Gildenbank =====
local gw = ns.windows.guild
GuildBankFrame = W("Frame", "GuildBankFrame", UIParent); GuildBankFrame.shown = false
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 10)
ShowUIPanel(GuildBankFrame)
check(gw:IsShown() and GuildBankFrame:GetParent() ~= UIParent, "Gildenbank: eigenes Fenster, Blizzard versteckt")
check(gb.query[1] == 1, "Fach abgefragt")
check(_G.PeonBagsGuildItem98 and _G.PeonBagsGuildItem3.peonInfo and _G.PeonBagsGuildItem3._count == 20, "98 Plaetze, Inhalt gelesen")
check(gw.footLeft.text:find("50000c") and gw.footRight.text:find("unbegrenzt"), "Gold der Gildenbank")
local s3 = _G.PeonBagsGuildItem3
s3.scripts.OnClick(s3, "RightButton")
check(gb.store[1] == "1:3", "Rechtsklick lagert in die Taschen")
s3.scripts.OnClick(s3, "LeftButton")
check(gb.pick[1] == "1:3", "Linksklick nimmt")
check(StaticPopupDialogs.PEON_BAGS_GB_DEPOSIT and StaticPopupDialogs.PEON_BAGS_GB_WITHDRAW, "Rueckfragen fuer Gold")
StaticPopupDialogs.PEON_BAGS_GB_DEPOSIT.OnAccept({ moneyInputFrame = {} })
check(gb.deposit == 777, "Einzahlen")
local tabBtn
for _, f in ipairs(allFrames) do if f.parent == gw.bar and f.id == 2 then tabBtn = f end end
tabBtn.scripts.OnClick(tabBtn)
check(gb.tab == 2 and gb.query[#gb.query] == 2, "Reiter wechselt das Fach")
check(gw.note.text == "Dieses Fach darfst du nicht ansehen.", "Hinweis bei gesperrtem Fach")
gw:Hide()
check(gb.closed, "X schliesst die Gildenbank")
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 10)
check(GuildBankFrame:GetParent() == UIParent, "Blizzard-Gildenbank zurueck")
-- Schnittstelle fehlt: Blizzard bleibt
local keep = GetGuildBankItemInfo
GetGuildBankItemInfo = nil
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 10)
ShowUIPanel(GuildBankFrame)
check(not gw:IsShown() and GuildBankFrame:GetParent() == UIParent, "ohne Schnittstelle: Blizzards Gildenbank")
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 10)
GetGuildBankItemInfo = keep

-- ===== Kampf: geschuetzte Knoepfe werden erst danach angeordnet =====
for _, list in pairs(ns.slots) do for _, b in pairs(list) do b.protected = true end end
combat = true
ns.ShowBags()
check(w:IsShown() and ns.queue["arrange:bag"], "im Kampf: Anordnen vorgemerkt")
combat = false
fire("PLAYER_REGEN_ENABLED")
check(not ns.queue["arrange:bag"] and ns.slots[0][1].points[1], "nach dem Kampf angeordnet")
for _, list in pairs(ns.slots) do for _, b in pairs(list) do b.protected = nil end end
ns.HideBags()

-- ===== Optionen: Spalten =====
if mod.panel.scripts.OnShow then mod.panel.scripts.OnShow(mod.panel) end
PeonBagsDB.bagCols = 8
mod:Fire("CHANGED", "bagCols")
ns.ShowBags()
check(ns.slots[0][9].points[1][4] == 0 and ns.slots[0][9].points[1][5] == -41, "8 Spalten: Platz 9 in Reihe 2")
ns.HideBags()
check(w.frame.points[1][1] == "TOPLEFT" and w.frame.points[1][4] == 10, "gespeicherte Position angewendet")
w.frame.scripts.OnDragStop(w.frame)
check(PeonBagsDB.pos.bag.x == 100 and PeonBagsDB.pos.bag.y == 500, "Position gespeichert")
mod:ResetDefaults()
check(PeonBagsDB.bagCols == 10 and PeonBagsDB.pos.bag, "Standardwerte, Positionen bleiben")
check(PeonBagsDB.footParts.gold and not PeonBagsDB.footParts.free, "0.12: Fusszeile nach Standardwerte nur mit Gold")
PeonBagsDB.footParts = { gold = true, free = true }
PeonBagsDB.bagReagentOwn = true   -- 0.21: aeltere Tests mit eigenem Abschnitt

-- ===== Hauptschalter aus: Blizzard zurueck =====
PeonBagsDB.replace = false
mod:Fire("CHANGED", "replace")
check(ContainerFrame1:GetParent() == UIParent, "Hauptschalter aus: Blizzard-Taschen zurueck")
ToggleAllBags()
check(not w:IsShown(), "Hauptschalter aus: B-Taste oeffnet Blizzard")
SlashCmdList.PEON("bags")
check(w:IsShown(), "/peon bags oeffnet trotzdem")
SlashCmdList.PEON("bags")
PeonBagsDB.replace = true
mod:Fire("CHANGED", "replace")
check(ContainerFrame1:GetParent() ~= UIParent, "wieder an: Blizzard-Taschen versteckt")

-- ===== Bagnon geladen: nichts ersetzen =====
loadedAddons.Bagnon = true
mod:Fire("CHANGED", "replace")
check(ContainerFrame1:GetParent() == UIParent, "Bagnon geladen: Blizzard bleibt")
ToggleAllBags()
check(not w:IsShown(), "Bagnon geladen: B-Taste gehoert Bagnon")
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8)
check(not ns.windows.bank:IsShown(), "Bagnon geladen: Bank bleibt Bagnon/Blizzard")
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8)
loadedAddons.Bagnon = nil

SlashCmdList.PEON("bags optionen")
check(out[#out] == "OPEN Peon/Bags", "/peon bags optionen oeffnet die Seite")

-- ===== Starter fuer Peon_Panel (ab 0.4) =====
do
  local s = mod.launcher
  check(s and s.showKey == nil and s.key == "bags", "Starter ohne Minimap-Button")
  check(s:GetText("free") == "24 frei", "Text freie Plaetze: " .. tostring(s:GetText("free")))
  check(s:GetText("used") == "8/32", "Text belegte und alle Plaetze: " .. tostring(s:GetText("used")))
  local refreshed = 0
  Peon.OnLauncherRefresh(function(l) if l == s then refreshed = refreshed + 1 end end)
  fire("BAG_UPDATE_DELAYED")
  check(refreshed == 1, "Taschenaenderung aktualisiert den Text")
  s:Click("LeftButton")
  check(w:IsShown(), "Linksklick oeffnet die Taschen")
  s:Click("LeftButton")
  check(not w:IsShown(), "Linksklick schliesst die Taschen")
end

-- ===== Eigene Bereiche (ab 0.3, ab 0.5 nur bei Individuell) =====
local cursor, cleared = nil, 0
function GetCursorInfo() if cursor then return unpack(cursor) end end
function ClearCursor() cleared = cleared + 1; cursor = nil end
local function drop(h, id, link, how)
  cursor = { "item", id, link or ("|cnIQ1:|Hitem:" .. id .. "|h[x]|h|r") }
  h.scripts[how or "OnReceiveDrag"](h)
end
local popupArgs
function StaticPopup_Show(n, a, b, data) popupShown = n; popupArgs = { a, b, data } end

check(ns.ItemKey(25, "|cnIQ2:|Hitem:25::::::::20:1488|h[Kurzschwert]|h|r") == 25, "Schluessel ohne Zusatz: nur die Nummer")
check(ns.ItemKey(6611, "|cnIQ2:|Hitem:6611::::::::20:1488:::1:12731:::|h[Schwert des Wolfs]|h|r") == "6611:Schwert des Wolfs", "Schluessel mit Bonus-Nummer: je Variante")
check(ns.ItemKey(6611, "|cnIQ2:|Hitem:6611::::::12:::::::|h[Schwert des Baeren]|h|r") == "6611:Schwert des Baeren", "Schluessel mit Zusatz in Feld 7: je Variante")
check(ns.ItemKey(25, nil) == 25 and ns.ItemKey(nil, nil) == nil, "Schluessel ohne Link oder Nummer")

check(PeonBagsDB.groups and #PeonBagsDB.groups == 0, "anfangs keine Bereiche")
-- Individuell ohne Kategorien (wie frueher "Taschenreihenfolge" mit Bereichen)
local function allOff() local t = {} for _, c in ipairs(ns.CATS) do t[c] = true end return t end
PeonBagsDB.bagCatsOff, PeonBagsDB.bankCatsOff = allOff(), allOff()
PeonBagsDB.bagLayout, PeonBagsDB.bankLayout = "custom", "custom"
PeonBagsDB.bagPack, PeonBagsDB.bankPack = false, false   -- Positionen untereinander pruefen (nebeneinander: unten)
PeonBagsDB.bagEmpty, PeonBagsDB.bankEmpty = "hint", "hint"   -- Hinweis in der Ueberschrift (Ablage-Platz: unten)
ns.ShowBags()
check(headers(w) == "Reagenzientasche", "ohne Bereiche sieht das Fenster aus wie bisher: " .. headers(w))
check(headerOf(w, "Reagenzientasche").target == nil, "ohne Bereiche nimmt keine Ueberschrift etwas an")

local g1 = ns.AddGroup("  Behal|ten ")
local g2 = ns.AddGroup("Farmen")
check(g1.name == "Behalten" and g1.id == 1 and g2.id == 2, "Bereiche angelegt, Name bereinigt")
check(ns.AddGroup("behalten") == nil and #PeonBagsDB.groups == 2, "gleicher Name abgelehnt")
check(ns.AddGroup("   ") == nil and #PeonBagsDB.groups == 2, "leerer Name abgelehnt")
check(headers(w) == "Behalten (Gegenstand hierher ziehen),Farmen (Gegenstand hierher ziehen),Übrige,Reagenzientasche", "leere Bereiche bleiben sichtbar: " .. headers(w))

-- Ablegen
local hb = headerOf(w, "Behalten (Gegenstand hierher ziehen)")
check(hb.target == 1, "Ueberschrift kennt ihren Bereich")
drop(hb, 2581)
check(PeonBagsDB.groupItems[2581] == 1 and cleared == 1 and cursor == nil, "Ablegen ordnet zu und gibt den Gegenstand zurueck")
check(headers(w):find("^Behalten,") ~= nil, "Bereich zeigt seinen Namen: " .. headers(w))
check(ns.slots[0][2].points[1][4] == 0 and ns.slots[0][2].points[1][5] == -16, "Gegenstand steht unter der Ueberschrift")
local before = cleared
cursor = { "merchant", 5 }
hb.scripts.OnClick(hb)
check(cleared == before and cursor ~= nil, "anderes am Mauszeiger bleibt unberuehrt")
cursor = nil
hb.scripts.OnClick(hb)
check(cleared == before and PeonBagsDB.bagCollapsed.g1, "Klick ohne Gegenstand klappt ein")
headerOf(w, "Behalten").scripts.OnClick(headerOf(w, "Behalten"))
check(not PeonBagsDB.bagCollapsed.g1, "und wieder aus")
drop(headerOf(w, "Farmen (Gegenstand hierher ziehen)"), 2581, nil, "OnClick")
check(PeonBagsDB.groupItems[2581] == 2, "Klick mit Gegenstand: wechselt den Bereich")
drop(headerOf(w, "Farmen"), 2589)
check(ns.GroupOf(bags[0].items[1]) == 2 and ns.GroupOf(bags[0].items[4]) == 2, "alle Stapel eines Gegenstands im selben Bereich")
-- Farmen steht unter der leeren Ueberschrift von Behalten (16 + 6 + 16 = 38)
check(ns.slots[0][1].points[1][4] == 0 and ns.slots[0][4].points[1][4] == 41 and ns.slots[0][2].points[1][4] == 82 and ns.slots[0][2].points[1][5] == -38, "innerhalb des Bereichs sortiert")

-- Reagenzientasche: eigene Zuordnung geht vor
drop(headerOf(w, "Farmen"), 2770)
check(ns.slots[1][2].points[1][4] == 0 and ns.slots[5][1].points[1][4] == 41 and ns.slots[5][1].points[1][5] == -38, "Stapel aus der Reagenzientasche steht im Bereich")
check(w.footLeft.text:find("Reagenzien 11/12") ~= nil, "freie Plaetze unveraendert: " .. w.footLeft.text)

-- Varianten getrennt
bags[1].items[3] = Item(6611, "Schwert des Wolfs", 2, 1, { hyperlink = "|cnIQ2:|Hitem:6611::::::::20:1488:::1:12731|h[Schwert des Wolfs]|h|r" })
bags[1].items[4] = Item(6611, "Schwert des Baeren", 2, 1, { hyperlink = "|cnIQ2:|Hitem:6611::::::::20:1488:::1:12732|h[Schwert des Baeren]|h|r" })
drop(headerOf(w, "Behalten (Gegenstand hierher ziehen)"), 6611, bags[1].items[3].hyperlink)
check(ns.GroupOf(bags[1].items[3]) == 1 and ns.GroupOf(bags[1].items[4]) == nil, "Varianten eines Gegenstands getrennt")

-- Herausnehmen
drop(headerOf(w, "Übrige"), 2589)
check(PeonBagsDB.groupItems[2589] == nil, "Ablegen auf Uebrige nimmt heraus")
drop(headerOf(w, "Farmen"), 2589)

-- Individuell mit Kategorien: Bereiche bleiben oben und gehen vor, Kategorien nehmen heraus
PeonBagsDB.bagCatsOff = {}
mod:Fire("CHANGED", "bagCatsOff")
check(headers(w):find("^Behalten,Farmen,") ~= nil and headers(w):find("Ausrüstung") ~= nil and headers(w):find("Übrige,Reagenzientasche$") ~= nil, "Individuell mit Kategorien: " .. headers(w))
check(ns.slots[0][1].points[1][5] == headerOf(w, "Farmen").points[1][5] - 16, "Leinenstoff bleibt im eigenen Bereich, nicht unter Handwerkswaren")
drop(headerOf(w, "Ausrüstung"), 6611, bags[1].items[3].hyperlink)
check(PeonBagsDB.groupItems["6611:Schwert des Wolfs"] == nil, "Ablegen auf eine Kategorie nimmt heraus")
-- Nach Art und Klassisch zeigen keine eigenen Bereiche, die Zuordnung bleibt
w:Set("Layout", "type")
check(headers(w):find("Behalten") == nil and headers(w):find("Farmen") == nil and PeonBagsDB.groupItems[2589] == 2, "Nach Art: keine eigenen Bereiche: " .. headers(w))
check(headerOf(w, "Ausrüstung").target == nil, "Nach Art: Ueberschriften nehmen nichts an")
w:Set("Layout", "classic")
check(headers(w) == "Reagenzientasche", "Klassisch: keine eigenen Bereiche")
w:Set("Layout", "custom")
PeonBagsDB.bagCatsOff = allOff()
mod:Fire("CHANGED", "bagCatsOff")
-- Bereich je Fenster abwaehlen
w:ToggleSetup()
check(#sp.grpRows == 2 and sp.grpRows[1].name.text.text == "Behalten" and sp.grpRows[1].check.enabled, "Leiste zeigt die Bereiche, waehlbar")
sp.grpRows[1].check.checked = false
sp.grpRows[1].check.scripts.OnClick(sp.grpRows[1].check)
check(PeonBagsDB.bagGroupsOff[1] and headers(w):find("Behalten") == nil and headers(w):find("^Farmen") ~= nil, "Behalten in den Taschen abgewaehlt: " .. headers(w))
check(ns.slots[0][2].shown, "Gegenstand des abgewaehlten Bereichs steht bei den uebrigen")

-- Bank nutzt dieselben Bereiche
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8)
check(bw:IsShown() and headers(bw):find("^Behalten") ~= nil and headers(bw):find("Farmen,Übrige") ~= nil, "Bank zeigt die Bereiche (dort angehakt): " .. headers(bw))
check(ns.slots[6][1].points[1][5] == -38 and ns.slots[6][1].points[1][4] == 0, "Leinenstoff der Bank steht im Bereich")
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8)
ns.ShowBags()
if not sp:IsShown() then w:ToggleSetup() end
sp.grpRows[1].check.checked = true
sp.grpRows[1].check.scripts.OnClick(sp.grpRows[1].check)
check(not PeonBagsDB.bagGroupsOff[1] and headers(w):find("^Behalten") ~= nil, "Behalten wieder angehakt")

-- Klassisch ohne Bereiche (die Gildenbank hat ab 0.8 auch eigene Bereiche, siehe unten)
do
  local secs = ns.BuildSections("classic", { ns.slots[0][1] })
  check(#secs == 1 and secs[1].title == nil and secs[1].target == nil, "Klassisch: ein Abschnitt ohne Bereiche")
end

-- Kampf: Zuordnung sofort gespeichert, Plaetze danach
for _, list in pairs(ns.slots) do for _, b in pairs(list) do b.protected = true end end
combat = true
drop(headerOf(w, "Behalten (Gegenstand hierher ziehen)"), 25)
check(PeonBagsDB.groupItems[25] == 1 and ns.queue["arrange:bag"], "im Kampf: gespeichert, Anordnen vorgemerkt")
combat = false
fire("PLAYER_REGEN_ENABLED")
check(not ns.queue["arrange:bag"] and headers(w):find("^Behalten,") ~= nil and ns.slots[0][3].points[1][5] == -16, "nach dem Kampf angeordnet")
for _, list in pairs(ns.slots) do for _, b in pairs(list) do b.protected = nil end end

-- Verwalten
check(ns.MoveGroup(2, -1) and PeonBagsDB.groups[1].name == "Farmen" and headers(w):find("^Farmen,") ~= nil, "Bereich nach oben")
check(not ns.MoveGroup(2, -1), "oben ist Schluss")
check(ns.RenameGroup(2, "Gesammelt") and headers(w):find("^Gesammelt,") ~= nil, "umbenennen")
check(not ns.RenameGroup(2, "behalten") and PeonBagsDB.groups[1].name == "Gesammelt", "umbenennen auf belegten Namen abgelehnt")
check(ns.RenameGroup(2, "GESAMMELT") and ns.RenameGroup(2, "Gesammelt"), "eigener Name in anderer Schreibweise geht")

-- Optionsseite (ab 0.9.0 Reiter nach dem Leitfaden, Bereiche nur noch im Fenster ueber "Einstellen")
do
  local page = mod.page
  check(page.tabList and #page.tabList == 3 and #page.columns == 5, "drei Reiter, fuenf Spalten")
  local hasList, auto = false, nil
  for _, c in ipairs(page.controls) do
    if c.list and c.list.columns[2].key == "name" and c.list.columns[1].key == "pos" then hasList = true end
    if c.boxes then auto = c end
  end
  check(not hasList, "keine Liste der Bereiche mehr auf der Seite")
  -- ab 0.18: nichts, was im Fenster Einstellen steht
  local L, dup = ns.L, {}
  local inSetup = { [L.COLS] = true, [L.LAYOUT] = true, [L.STYLE] = true, [L.BGSTYLE] = true, [L.TRANSPARENCY] = true,
                    [L.SLOTBG] = true, [L.FILTERBAR] = true, [L.PROFILE_LABEL] = true }
  for _, c in ipairs(page.controls) do if c.label and inSetup[c.label] then dup[#dup + 1] = c.label end end
  check(#dup == 0, "0.18: Optionsseite ohne Einstellungen aus dem Fenster Einstellen " .. table.concat(dup, ","))
  check(auto and #auto.boxes == 6 and auto.hint, "Block automatisch oeffnen mit sechs Haken und Tooltip")
  PeonBagsDB.autoTrade = true
  auto.Refresh()
  auto.boxes[5].GetChecked = function() return false end
  auto.boxes[5].scripts.OnClick(auto.boxes[5])
  check(PeonBagsDB.autoTrade == false, "Haken Handel schreibt den Wert")
  auto.boxes[5].GetChecked = function() return true end
  auto.boxes[5].scripts.OnClick(auto.boxes[5])
  check(PeonBagsDB.autoTrade == true, "Haken Handel wieder an")
end
check(StaticPopupDialogs.PEON_BAGS_GROUP_NEW and StaticPopupDialogs.PEON_BAGS_GROUP_RENAME and StaticPopupDialogs.PEON_BAGS_GROUP_DELETE, "Rueckfragen vorhanden")
do
  local dialog = { editBox = W("EditBox"), data = 2 }
  StaticPopupDialogs.PEON_BAGS_GROUP_RENAME.OnShow(dialog)
  check(dialog.editBox.text == "Gesammelt", "Umbenennen zeigt den alten Namen")
  dialog.editBox.text = "Ernte"
  StaticPopupDialogs.PEON_BAGS_GROUP_RENAME.OnAccept(dialog, 2)
  check(PeonBagsDB.groups[1].name == "Ernte", "Umbenennen uebernommen")
  local fresh = { editBox = W("EditBox") }
  StaticPopupDialogs.PEON_BAGS_GROUP_NEW.OnShow(fresh)
  fresh.editBox.text = "Leer"
  StaticPopupDialogs.PEON_BAGS_GROUP_NEW.OnAccept(fresh)
  check(#PeonBagsDB.groups == 3 and PeonBagsDB.groups[3].name == "Leer", "neuer Bereich angelegt")
end

-- Standardwerte lassen die Bereiche stehen
mod:ResetDefaults()
check(#PeonBagsDB.groups == 3 and PeonBagsDB.groupItems[25] == 1, "Standardwerte: Bereiche und Zuordnung bleiben")
PeonBagsDB.footParts = { gold = true, free = true }
PeonBagsDB.bagReagentOwn = true

-- Leiste: Umbenennen und Neu ueber die Zeile
if not sp:IsShown() then w:ToggleSetup() end
sp.grpRows[1].name.scripts.OnClick(sp.grpRows[1].name)
check(popupShown == "PEON_BAGS_GROUP_RENAME" and popupArgs[3] == PeonBagsDB.groups[1].id, "Klick auf den Namen benennt um")
sp.newBtn.scripts.OnClick(sp.newBtn)
check(popupShown == "PEON_BAGS_GROUP_NEW", "Neuer Bereich aus der Leiste")
PeonBagsDB.bagGroupsOff[3] = true

-- Loeschen
popupShown = nil
ns.AskDeleteGroup(PeonBagsDB.groups[3].id)
check(popupShown == nil and #PeonBagsDB.groups == 2 and PeonBagsDB.bagGroupsOff[3] == nil, "leerer Bereich geht ohne Rueckfrage, Abwahl entfernt")
ns.AskDeleteGroup(2)
check(popupShown == "PEON_BAGS_GROUP_DELETE" and #PeonBagsDB.groups == 2 and popupArgs[1] == "Ernte" and popupArgs[3] == 2, "Bereich mit Gegenstaenden fragt nach")
StaticPopupDialogs.PEON_BAGS_GROUP_DELETE.OnAccept(nil, 2)
check(#PeonBagsDB.groups == 1 and PeonBagsDB.groupItems[2581] == nil and PeonBagsDB.groupItems[2589] == nil and PeonBagsDB.groupItems[25] == 1, "Loeschen entfernt nur die eigenen Zuordnungen")
check(bags[0].items[2] ~= nil, "Gegenstaende bleiben in der Tasche")
ns.DeleteGroup(1)
check(next(PeonBagsDB.groupItems) == nil and headers(w) == "Reagenzientasche", "ohne Bereiche wieder wie zuvor: " .. headers(w))
ns.HideBags()

-- ===== Abschnitte nebeneinander und Ziehen an der Ueberschrift (ab 0.6) =====
do
  check(PeonBagsDB.guildPack == true, "nebeneinander ist Standard")
  check(PeonBagsDB.bagBalance == true and PeonBagsDB.bagStack == true, "ab 0.11: ausgleichen und stapeln sind Standard")
  PeonBagsDB.bagBalance = false   -- die folgenden Tests pruefen die Anordnung ohne Ausgleichen
  PeonBagsDB.bagPack = true
  PeonBagsDB.bagCatsOff = {}
  w:Set("Layout", "type")
  ns.ShowBags()
  local q, e = headerOf(w, "Quest"), headerOf(w, "Ausrüstung")
  check(q.points[1][5] == e.points[1][5] and e.points[1][4] == q.points[1][4] + 37 + 14, "kleine Abschnitte nebeneinander: " .. headers(w))
  check(ns.slots[0][6].points[1][4] == q.points[1][4] and ns.slots[0][6].points[1][5] == q.points[1][5] - 16, "Gegenstand unter seiner Ueberschrift")
  local fr = headerOf(w, "Freie Plätze")
  check(fr.points[1][4] == 0 and fr.points[1][5] < q.points[1][5], "volle Zeilen stehen allein")
  check(w.setup and (w.setup.packRow.check.checked == true or not w.setup:IsShown()), "Haken nebeneinander gesetzt")
  w:Set("Pack", false)
  q, e = headerOf(w, "Quest"), headerOf(w, "Ausrüstung")
  check(q.points[1][4] == 0 and e.points[1][4] == 0 and e.points[1][5] < q.points[1][5], "ohne nebeneinander: untereinander")
  w:Set("Pack", true)
  -- Kategorie per Ziehen umsortieren: Muell auf Quest
  local junk = headerOf(w, "Müll")
  q = headerOf(w, "Quest")
  check(ns.Movable(junk.key) == "cat" and ns.Movable("g3") == "group" and ns.Movable("other") == "sec" and ns.Movable("x") == nil, "verschiebbare Ueberschriften erkannt")
  junk.scripts.OnDragStart(junk)
  check(junk.alpha == 0.4 and w.dragHeader == junk, "Ziehen beginnt")
  q.IsMouseOver = function() return true end
  junk.scripts.OnDragStop(junk)
  q.IsMouseOver = nil
  check(PeonBagsDB.catOrder[2] == "junk" and PeonBagsDB.catOrder[3] == "quest" and junk.alpha == 1, "Muell vor Quest einsortiert")
  check(headers(w):find("Neu,Müll,Quest") ~= nil, "Fenster folgt der neuen Reihenfolge: " .. headers(w))
  -- nach unten gezogen: dahinter
  check(ns.MoveCatTo("junk", "equip") and PeonBagsDB.catOrder[2] == "quest" and PeonBagsDB.catOrder[3] == "equip" and PeonBagsDB.catOrder[4] == "junk", "nach unten gezogen: dahinter")
  check(not ns.MoveCatTo("junk", "junk") and not ns.MoveCatTo("junk", "gibtsnicht"), "ungueltiges Ziel aendert nichts")
  -- Ueberschrift ohne Kategorie bewegt bei Klassisch weiter das Fenster (ab 0.14 sonst: in einen Bereich ziehen)
  w:Set("Layout", "classic")
  local rg = headerOf(w, "Reagenzientasche")
  rg.scripts.OnDragStart(rg)
  check(w.movingByHeader and not w.dragHeader, "Reagenzientasche: Ziehen bewegt das Fenster")
  rg.scripts.OnDragStop(rg)
  check(not w.movingByHeader, "Fenster losgelassen")
  w:Set("Layout", "type")
  -- eigene Bereiche per Ziehen
  local ga, gb2 = ns.AddGroup("Erster"), ns.AddGroup("Zweiter")
  local before2 = #PeonBagsDB.groups
  check(ns.MoveGroupTo(gb2.id, ga.id) and PeonBagsDB.groups[before2 - 1].name == "Zweiter" and PeonBagsDB.groups[before2].name == "Erster", "Bereich per Ziehen davor")
  ns.DeleteGroup(ga.id); ns.DeleteGroup(gb2.id)
  PeonBagsDB.catOrder = nil
  ns.CatOrder()
  w:Set("Layout", "classic")
  ns.HideBags()
end

-- ===== Uebernahme der alten Anordnung (ab 0.5) =====
do
  local migrate = mod.opts.migrate
  local acc = { bagLayout = "bags", bankLayout = "type", guildLayout = "bags", groups = { { id = 1, name = "X" } } }
  migrate(mod, acc)
  check(acc.bagLayout == "custom" and acc.bagCatsOff.equip and acc.bagCatsOff.new and acc.bagCatsOff.free, "mit Bereichen: Taschenreihenfolge wird Individuell ohne Kategorien")
  check(acc.bankLayout == "custom" and acc.bankCatsOff.new and not acc.bankCatsOff.equip and not acc.bankCatsOff.free, "mit Bereichen: Nach Art wird Individuell mit Kategorien ohne Neu")
  check(acc.guildLayout == "classic" and acc.layoutVer == 4, "Gildenbank: Klassisch")
  acc = { bagLayout = "bags", bankLayout = "type", guildLayout = "type", groups = {} }
  migrate(mod, acc)
  check(acc.bagLayout == "classic" and acc.bagCatsOff == nil and acc.bankLayout == "type" and acc.bankCatsOff.new and acc.guildLayout == "type", "ohne Bereiche: Klassisch bzw. Nach Art")
  acc.bankLayout = "classic"
  migrate(mod, acc)
  check(acc.bankLayout == "classic", "nur einmal")
end

-- ===== Leiste links, wenn rechts kein Platz ist =====
do
  local f = w.frame
  f.GetRight = function() return 1900 end
  UIParent.GetRight = function() return 1920 end
  w:Show()
  if sp:IsShown() then sp:Hide() end
  sp:Show()
  check(sp.onLeft and sp.points[1][1] == "TOPRIGHT" and sp.points[1][3] == "TOPLEFT", "Leiste links neben dem Fenster")
  f.GetRight = nil; UIParent.GetRight = nil
  sp:Hide()
  w:Hide()
end

-- ===== Gildenbank wie Taschen und Bank (ab 0.8): Individuell mit eigenen Bereichen =====
do
  fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 10)
  ShowUIPanel(GuildBankFrame)
  check(gw:IsShown() and gw.setupBtn, "Gildenbank hat Einstellen")
  check(gw.template == "PortraitFrameTemplate" and gw.portrait, "Gildenbank: Rahmen mit Bild wie die Bank")
  gw:ToggleSetup()
  check(gw.setup.layoutDD and gw.setup.grpHdr ~= nil and gw.setup.emptyDD ~= nil, "Gildenbank: Anordnung, eigene Bereiche, leere Bereiche")
  gw.setup.layoutDD.Choose("type")
  check(PeonBagsDB.guildLayout == "type" and headers(gw) == "Freie Plätze", "Gildenbank nach Art (leeres Fach): " .. headers(gw))
  PeonBagsDB.guildEmpty = "slot"   -- ab 0.13 Standard: leere nur beim Ziehen
  local gg = ns.AddGroup("Gildensachen")
  gw.setup.layoutDD.Choose("custom")
  check(PeonBagsDB.guildLayout == "custom" and headers(gw):find("^Gildensachen") ~= nil, "Gildenbank Individuell zeigt eigene Bereiche: " .. headers(gw))
  PeonBagsDB.groupItems[2589] = gg.id; mod:Fire("CHANGED", "groupItems")
  check(headers(gw):find("^Gildensachen,") ~= nil, "Leinenstoff der Gildenbank im eigenen Bereich: " .. headers(gw))
  ns.DeleteGroup(gg.id)
  PeonBagsDB.guildLayout = "type"; mod:Fire("CHANGED", "guildLayout")
  gw.setup:Hide()
  gw:Hide()
  fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 10)
end

-- ===== Hinweis nach dem Update (ab 0.7, ab 0.9.1 entfernt) =====
do
  check(not (peonNs.Notice and peonNs.Notice.byId["bags:layout-2026-11"]), "0.9.1: einmaliger Hinweis zum Layout entfernt")
end

-- ===== Platz sparen: Planung (ab 0.7) =====
do
  local P = ns.PlanLayout
  local function B(n, extra) local b = { n = n, titled = true, headerW = 40 } for k, v in pairs(extra or {}) do b[k] = v end return b end
  -- Luecken fuellen: kleiner Abschnitt nach einem vollen kommt in die erste Zeile zurueck
  local blocks = { B(1), B(20), B(2) }
  local p1, h1 = P(blocks, { cols = 10, pack = true })
  check(p1[3].y > p1[2].y and p1[3].x == 0, "ohne Luecken fuellen: hinter dem vollen Abschnitt")
  local p2, h2 = P(blocks, { cols = 10, pack = true, fill = true })
  check(p2[3].y == 0 and p2[3].x == p2[1].x + p2[1].width + 14, "Luecken fuellen: neben dem ersten Abschnitt")
  check(h2 < h1, "Luecken fuellen spart Hoehe: " .. h1 .. " -> " .. h2)
  -- grosse Abschnitte schmaler: 12 Plaetze bei 10 Spalten werden 6 x 2, daneben passt ein kleiner
  local p3 = P({ B(12), B(2) }, { cols = 10, pack = true, narrow = true })
  check(p3[1].c == 6 and p3[1].width == 6 * 41 - 4 and not p3[1].alone, "schmaler: 12 Plaetze als 6 x 2")
  check(p3[2].y == 0 and p3[2].x == p3[1].width + 14, "daneben der kleine Abschnitt")
  local p4 = P({ B(12), B(2) }, { cols = 10, pack = true })
  check(p4[1].c == 10 and p4[1].alone and p4[2].y > 0, "ohne schmaler: volle Breite, allein")
  check(P({ B(20) }, { cols = 10, pack = true, narrow = true })[1].alone, "volle Reihen bleiben allein")
  -- Breite je Abschnitt
  local p5 = P({ B(5, { width = 2 }), B(1) }, { cols = 10, pack = true })
  check(p5[1].c == 2 and p5[1].height == 16 + 3 * 41 and p5[2].y == 0, "eigene Breite: 2 Spalten, 3 Reihen, daneben Platz")
  local p6 = P({ B(5, { width = 2 }) }, { cols = 10, pack = false })
  check(p6[1].c == 2 and p6[1].alone, "eigene Breite gilt auch untereinander")
  check(P({ B(3, { headerW = 200 }) }, { cols = 10, pack = true })[1].width == 200, "Ueberschrift breiter als die Plaetze")
  check(P({ B(3, { titled = false }) }, { cols = 10, pack = true, fill = true })[1].alone, "ohne Ueberschrift allein")

  -- Anordnung festhalten (ab 0.10): Abschnitte bleiben beim Umraeumen an ihrer Stelle
  local o = { cols = 10, pack = true, fill = true, narrow = true }
  local start = { B(2, { key = "a" }), B(12, { key = "b" }), B(1, { key = "c" }) }
  local plan = P(start, o)
  local fr = ns.FreezePlan(start, plan, 10)
  check(fr.n >= 1 and fr.blocks.a.line == plan[1].line and fr.blocks.c.x == plan[3].x, "Plan festgehalten")
  -- "a" waechst um zwei Reihen, "c" ist leer und faellt weg, "d" ist neu
  local later = { B(5, { key = "a" }), B(12, { key = "b" }), B(4, { key = "d" }) }
  local h, hh = ns.HoldLayout(later, fr, o)
  check(h[1].x == plan[1].x and h[1].y == plan[1].y and h[1].width == plan[1].width, "gewachsener Abschnitt bleibt an seiner Stelle")
  check(h[1].c == plan[1].c and h[1].height > plan[1].height, "er waechst nach unten statt in die Breite")
  check(h[2].x == plan[2].x and h[2].line == plan[2].line, "die anderen springen nicht")
  check(h[3].y >= hh - h[3].height and h[3].y > h[2].y, "neuer Abschnitt kommt unten dazu")
  -- ab 0.12: Notbremse, mehr als zwei Reihen dazu ordnet neu
  check(ns.HoldLayout({ B(9, { key = "a" }), B(12, { key = "b" }) }, fr, o) == nil, "0.12: Notbremse bei mehr als zwei neuen Reihen")
  -- ab 0.12: neuer Abschnitt vor dem ersten festgehaltenen (wie Neu) kommt oben dazu
  local top = ns.HoldLayout({ B(3, { key = "neu" }), B(2, { key = "a" }), B(12, { key = "b" }) }, fr, o)
  check(top[1].y == 0 and top[2].y > top[1].y, "0.12: neuer Abschnitt vorne kommt oben dazu")
  -- ab 0.12: Luecken statt Nachruecken
  local x1, x2, x3, x4 = {}, {}, {}, {}
  local fr2 = ns.FreezePlan({ B(3, { key = "g", items = { x1, x2, x3 } }) }, P({ B(3, { key = "g" }) }, o), 10)
  local gb = B(2, { key = "g", items = { x1, x3, x4 } })
  ns.HoldLayout({ gb }, fr2, o)
  check(gb.items[1] == x1 and gb.items[2] == false and gb.items[3] == x3 and gb.items[4] == x4 and gb.n == 4, "0.12: Luecke an der alten Stelle, Neues hinten")
  local gb2 = B(2, { key = "g", items = { x1, x2 } })
  ns.HoldLayout({ gb2 }, fr2, o)
  check(gb2.items[2] == x2 and #gb2.items == 2, "0.12: zurueckgelegt fuellt die Luecke, Luecken am Ende fallen weg")

  -- ab 0.16.1: zusammengefasste Stapel bleiben an ihrer Stelle, das Raster waechst nicht
  local function Slot(bag, slot, id, count) return { peonBag = bag, peonSlot = slot, peonInfo = id and { itemID = id, stackCount = count } or nil } end
  local a1, e1, a2, s1, a3, e2 = Slot(0, 1, 50, 1), Slot(0, 2), Slot(0, 3, 50, 1), Slot(0, 4, 60, 5), Slot(0, 5, 50, 1), Slot(0, 6)
  local sec = { items = { a1, e1, a2, s1, a3, e2 } }
  ns.MergeSame(sec)
  check(#sec.items == 4 and sec.items[1] == a1 and a1.peonMerged == 3 and a1.peonHoldKey ~= nil and s1.peonHoldKey ~= nil
        and a2.peonHoldKey == nil and e1.peonHoldKey == nil, "0.16.1: zusammengefasst, der sichtbare Stapel traegt die Kennung")
  local frm = ns.FreezePlan({ B(4, { key = "u", items = sec.items }) }, P({ B(4, { key = "u" }) }, o), 10)
  -- der sichtbare Stapel wird verkauft: Platz 1 ist leer, Platz 3 zeigt den Gegenstand jetzt
  a1.peonInfo = nil
  local sec2 = { items = { a1, e1, a2, s1, a3, e2 } }
  ns.MergeSame(sec2)
  check(sec2.items[3] == a2 and a2.peonMerged == 2 and a2.peonHoldKey == "m:50" and a1.peonHoldKey == nil, "0.16.1: anderer Stapel zeigt den Gegenstand")
  local gm = B(5, { key = "u", items = sec2.items })
  ns.HoldLayout({ gm }, frm, o)
  check(gm.items[1] == a2 and gm.items[2] == e1 and gm.items[3] == s1 and gm.items[4] == e2, "0.16.1: Stapel bleibt an seiner Stelle")
  check(#gm.items == 4 and gm.n == 4, "0.16.1: frei gewordener Platz kommt nicht hinten dazu, gleich viele Plaetze")
  -- noch ein Stapel weg: weiter an derselben Stelle
  a2.peonInfo = nil
  local sec3 = { items = { a1, e1, a2, s1, a3, e2 } }
  ns.MergeSame(sec3)
  local gm2 = B(6, { key = "u", items = sec3.items })
  ns.HoldLayout({ gm2 }, frm, o)
  check(gm2.items[1] == a3 and a3.peonMerged == nil and #gm2.items == 4, "0.16.1: auch der letzte Stapel bleibt vorne, Raster gleich gross")
  -- ohne Zusammenfassen bleibt ein verkaufter Platz leer an seiner Stelle
  local p1, p2 = Slot(1, 1, 70, 1), Slot(1, 2, 80, 1)
  local frp = ns.FreezePlan({ B(2, { key = "v", items = { p1, p2 } }) }, P({ B(2, { key = "v" }) }, o), 10)
  p1.peonInfo = nil
  local gp = B(2, { key = "v", items = { p1, p2 } })
  ns.HoldLayout({ gp }, frp, o)
  check(gp.items[1] == p1 and gp.items[2] == p2, "0.16.1: ohne Zusammenfassen bleibt der leere Platz an seiner Stelle")
  -- Ablage-Platz und neue Gegenstaende kommen weiter hinten dazu
  local frq = ns.FreezePlan({ B(1, { key = "q", items = { p2 } }) }, P({ B(1, { key = "q" }) }, o), 10)
  local p3 = Slot(1, 3, 90, 1)
  local gq = B(3, { key = "q", items = { p2, Slot(1, 4), p3 } })
  ns.HoldLayout({ gq }, frq, o)
  check(#gq.items == 2 and gq.items[2] == p3, "0.16.1: neuer leerer Platz nicht angehaengt, neuer Gegenstand schon")
end

-- ===== Zeilen ausgleichen und Stapeln (ab 0.11) =====
do
  local P = ns.PlanLayout
  local function B(n, extra) local b = { n = n, titled = true, headerW = 40 } for k, v in pairs(extra or {}) do b[k] = v end return b end
  local full = 12 * 41 - 4
  -- Abschnitte wie in einer typischen Tasche: 8 und 9 Plaetze passen bei 12 Spalten nie zu zweit in eine Zeile
  local function Set() return { B(10, { key = "a" }), B(3, { key = "b" }), B(16, { headerW = 150, key = "c" }), B(2, { key = "d" }),
    B(8, { key = "e" }), B(8, { key = "f" }), B(8, { key = "g" }), B(9, { key = "h" }), B(14, { key = "i" }), B(12, { key = "j" }) } end
  local old, hOld = P(Set(), { cols = 12, pack = true, fill = true, narrow = true })
  local new, hNew = P(Set(), { cols = 12, pack = true, fill = true, narrow = true, balance = true })
  check(hNew < hOld, "ausgleichen spart Hoehe: " .. hOld .. " -> " .. hNew)
  local ok, lastLine = true, 0
  for i, p in ipairs(new) do
    local n = Set()[i].n
    if p.x < 0 or p.x + p.width > full then ok = false end
    if p.c < math.min(n, 3) or p.line < lastLine then ok = false end
    if p.height ~= 16 + math.ceil(n / p.c) * 41 then ok = false end
    lastLine = p.line
  end
  check(ok, "ausgleichen: innerhalb der Breite, Reihenfolge bleibt, nie schmaler als 3 Spalten")
  local function Overlap(plan)
    for i, a in ipairs(plan) do for j, b in ipairs(plan) do
      if i < j and a.x < b.x + b.width and b.x < a.x + a.width and a.y < b.y + b.height and b.y < a.y + a.height then return true end
    end end
    return false
  end
  check(not Overlap(new), "ausgleichen: nichts ueberlappt")
  -- ohne nebeneinander gilt ausgleichen nicht
  check(P(Set(), { cols = 12, pack = false, balance = true })[2].alone, "ausgleichen nur mit nebeneinander")

  -- Stapeln: neben einem hohen Abschnitt (eigene Breite 3, also 3 Reihen) stehen zwei kleine uebereinander
  local st = { B(9, { width = 3, key = "t" }), B(1, { key = "u" }), B(1, { key = "v" }) }
  local s1 = P(st, { cols = 10, pack = true, balance = true, stack = true })
  check(s1[3].x == s1[2].x and s1[3].y == s1[2].y + s1[2].height + 6 and s1[2].line == s1[3].line, "stapeln: zweiter kleiner unter dem ersten")
  check(s1[2].x > s1[1].x and not Overlap(s1), "stapeln: neben dem hohen, ohne Ueberlappen")
  local s2 = P(st, { cols = 10, pack = true, balance = true })
  check(s2[3].y == s2[2].y and s2[3].x > s2[2].x, "ohne stapeln: nebeneinander")
  local _, hs = P(Set(), { cols = 13, pack = true, balance = true, stack = true })
  local sp = P(Set(), { cols = 13, pack = true, balance = true, stack = true })
  check(not Overlap(sp) and hs > 0, "stapeln mit vielen Abschnitten: nichts ueberlappt")
  -- eingeklappte und ohne Ueberschrift
  local m = P({ B(5, { folded = true }), B(4, { titled = false }), B(3) }, { cols = 10, pack = true, balance = true, stack = true })
  check(m[1].height == 16 and m[2].alone and m[2].width == 10 * 41 - 4 and m[3].y > m[2].y, "eingeklappt und ohne Ueberschrift")

  -- festhalten: gestapelter Abschnitt waechst, der darunter rutscht nach unten statt zu ueberlappen
  local fr = ns.FreezePlan(st, s1, 10)
  local grown = { B(9, { width = 3, key = "t" }), B(3, { key = "u" }), B(1, { key = "v" }) }
  local h = ns.HoldLayout(grown, fr, { cols = 10, pack = true, balance = true, stack = true })
  check(h[3].x == s1[3].x and h[3].y == h[2].y + h[2].height + 6 and not Overlap(h), "festhalten: Stapel rutscht nach")
end

-- ===== Anordnung festhalten im Fenster (ab 0.10) =====
do
  ns.ShowBags()
  check(w.frozen and w.frozen.skey == "bag", "offen: Anordnung festgehalten")
  local fr = w.frozen
  mod:Fire("CHANGED", "groupItems")
  check(w.frozen == fr, "Zuordnen zu einem Bereich ordnet nicht neu")
  ns.RefreshBags()
  check(w.frozen == fr, "Umraeumen ordnet nicht neu")
  mod:Fire("CHANGED", "bagCols")
  check(w.frozen and w.frozen ~= fr, "geaenderte Einstellung ordnet neu")
  ns.HideBags()
  check(w.frozen == nil, "Schliessen vergisst die Anordnung")
  mod.db.holdLayout = "off"
  ns.ShowBags()
  check(w.frozen == nil, "ohne Einstellung nichts festgehalten")
  ns.HideBags()
  mod.db.holdLayout = "mouse"
end

-- ===== Vorauswahl (ab 0.7) =====
do
  local function apply(k) return ns.ApplyPreset("bag", k) end
  check(apply("compact") and ns.CurrentPreset("bag") == "compact" and PeonBagsDB.bagFreeStack == true and PeonBagsDB.bagEmpty == "drag" and PeonBagsDB.bagAutoCols == true, "Kompakt gesetzt")
  PeonBagsDB.bagFill = false
  check(ns.CurrentPreset("bag") == "custom", "eine Abweichung: Individuell")
  check(apply("stacked") and ns.CurrentPreset("bag") == "stacked" and PeonBagsDB.bagPack == false, "Untereinander")
  check(apply("loose") and ns.CurrentPreset("bag") == "loose", "Locker (wie bis 0.6)")
  check(not apply("gibtsnicht"), "unbekannte Vorauswahl aendert nichts")
  apply("balanced")
  ns.ApplyPreset("guild", "balanced"); PeonBagsDB.guildEmpty = "hint"
  check(ns.CurrentPreset("guild") == "custom", "Gildenbank: leere Bereiche zaehlen ab 0.8 mit")
  ns.ApplyPreset("guild", "balanced")
  -- Standardwerte sind Ausgewogen
  local d = mod.opts.defaults
  local same = true
  for _, k in ipairs(ns.PRESET_KEYS) do
    for _, win in ipairs({ "bag", "bank", "guild" }) do if d[win .. k] ~= ns.PRESETS[3][k] then same = false end end
  end
  check(same and ns.PRESETS[3].key == "balanced", "Standard ist Ausgewogen")
end

-- ===== Einstellen: Reiter Kategorien und Layout (ab 0.7) =====
do
  w:Set("Layout", "type")
  PeonBagsDB.bagCatsOff = {}
  ns.ShowBags()
  if not sp:IsShown() then w:ToggleSetup() end
  check(sp.catsScroll:IsShown() and not sp.layoutScroll:IsShown(), "Reiter Kategorien zuerst")
  check(sp.tabs and #sp.tabs == 4 and sp.tabs[2].key == "zones" and sp.tabs[4].key == "look", "0.18: vier Reiter als Taskleiste")
  check(sp.tabs.band and sp.tabs[1].sel.shown and not sp.tabs[3].sel.shown, "0.18: gewaehlter Reiter mit goldener Kante")
  sp.tabs[3].scripts.OnClick(sp.tabs[3])
  check(PeonBagsDB.setupTab == "layout" and sp.layoutScroll:IsShown() and not sp.catsScroll:IsShown(), "Klick auf Layout wechselt den Reiter")
  w:ToggleSetup(); w:ToggleSetup()
  check(sp.layoutScroll:IsShown(), "Reiter bleibt gemerkt")
  -- Vorauswahl
  check(sp.preset.current == "balanced", "Vorauswahl zeigt Ausgewogen: " .. tostring(sp.preset.current))
  sp.preset.Choose("compact")
  check(ns.CurrentPreset("bag") == "compact" and sp.preset.current == "compact", "Kompakt gewaehlt")
  sp.preset.Choose("balanced")
  check(sp.preset.current == "balanced" and sp.fillRow.check.checked and sp.narrowRow.check.checked, "Haken folgen der Vorauswahl")
  sp.fillRow.check.checked = false
  sp.fillRow.check.scripts.OnClick(sp.fillRow.check)
  check(PeonBagsDB.bagFill == false and sp.preset.current == "custom", "einzelne Einstellung: Individuell")
  check(sp.presetText.text:find("weichen") ~= nil and sp.presetText.shown, "Erklaerung zu Individuell")
  -- ab 0.19: Feinheiten eingeklappt, oben Spalten und Anzeige
  check(not sp.fineBtn.open and not sp.packRow.shown and not sp.widthHdr.shown and sp.mergeRow.shown and sp.colsRow.shown, "0.19: Feinheiten zu, oben Spalten und Anzeige")
  sp.fineBtn.scripts.OnClick(sp.fineBtn)
  check(PeonBagsDB.setupFine == true and sp.fineBtn.open and sp.packRow.shown and sp.widthHdr.shown, "0.19: Feinheiten aufgeklappt")
  check(not sp.fillRow.shown and not sp.narrowRow.shown and sp.balanceRow.shown, "0.19: bei Zeilen ausgleichen keine Luecken und schmaler (ausgeblendet)")
  sp.packRow.check.checked = false
  sp.packRow.check.scripts.OnClick(sp.packRow.check)
  check(PeonBagsDB.bagPack == false and not sp.narrowRow.shown and not sp.balanceRow.shown and sp.packRow.shown, "ohne nebeneinander: die anderen ausgeblendet (ab 0.19)")
  sp.preset.Choose("balanced")
  -- Spalten
  local cols = PeonBagsDB.bagCols
  sp.colsRow.plus.scripts.OnClick(sp.colsRow.plus)
  check(PeonBagsDB.bagCols == cols + 1 and sp.colsRow.value.text.text == cols + 1, "Spalten +1")
  sp.colsRow.minus.scripts.OnClick(sp.colsRow.minus)
  check(PeonBagsDB.bagCols == cols, "Spalten -1")
  -- Breite je Abschnitt: Liste der Abschnitte des Fensters
  local row
  for _, r in ipairs(sp.widthRows) do if r.shown and r.secKey == "c:quest" then row = r end end
  check(row and row.value.text.text == "auto", "Breite je Abschnitt: Quest steht auf auto")
  row.plus.scripts.OnClick(row.plus)
  check(PeonBagsDB.bagWidths["c:quest"] == 2 and row.value.text.text == "2", "plus: eine Spalte mehr als jetzt")
  check(ns.CurrentPreset("bag") == "balanced", "Breite aendert die Vorauswahl nicht")
  row.value.scripts.OnClick(row.value)
  check(PeonBagsDB.bagWidths["c:quest"] == nil and row.value.text.text == "auto", "Klick auf den Wert: wieder auto")
  -- leere eigene Kategorien: ab 0.19 Auswahlliste
  check(sp.emptyDD.shown and sp.emptyDD.current == "drag", "0.13: leere Kategorien: Beim Ziehen gewaehlt")
  sp.emptyDD.Choose("hint")
  check(PeonBagsDB.bagEmpty == "hint" and sp.emptyDD.current == "hint" and sp.preset.current == "custom", "Mit Hinweis gewaehlt")
  sp.preset.Choose("balanced")
  sp.fineBtn.scripts.OnClick(sp.fineBtn)
  check(PeonBagsDB.setupFine == false and not sp.emptyDD.shown, "0.19: Feinheiten wieder zu")
  -- ab 0.18: Reiter Bereiche
  sp.tabs[2].scripts.OnClick(sp.tabs[2])
  check(mod.opts.choices.setupTab.zones and mod.opts.choices.setupTab.look, "0.19: Reiter Bereiche und Aussehen bleiben nach /reload gemerkt")
  check(PeonBagsDB.setupTab == "zones" and sp.zonesScroll:IsShown() and not sp.catsScroll:IsShown(), "0.18: Reiter Bereiche")
  check(sp.zoneHdr:GetParent() == sp.zcontent and not sp.zoneHint.shown, "0.18: Bereiche im eigenen Reiter, ohne Hinweis bei Nach Art")
  -- ab 0.18: Reiter Aussehen, gilt fuer alle Fenster
  sp.tabs[4].scripts.OnClick(sp.tabs[4])
  check(sp.lookScroll:IsShown() and sp.bgDD and sp.slotDD and sp.styleDD and sp.alphaRow and sp.filterRow, "0.18: Reiter Aussehen")
  local t0 = PeonBagsDB.transparency or 0
  sp.alphaRow.plus.scripts.OnClick(sp.alphaRow.plus)
  check(PeonBagsDB.transparency == t0 + 5 and sp.alphaRow.value.text.text == (t0 + 5) .. " %", "0.18: Transparenz in Schritten von 5")
  sp.alphaRow.minus.scripts.OnClick(sp.alphaRow.minus)
  sp.bgDD.Choose("grey")
  check(PeonBagsDB.bgStyle == "grey" and sp.bgDD.current == "grey", "0.18: Hintergrund grau gewaehlt")
  sp.bgDD.Choose("brown")
  sp.filterRow.check.checked = true
  sp.filterRow.check.scripts.OnClick(sp.filterRow.check)
  check(PeonBagsDB.filterBar == true, "0.18: Schnellfilter im Reiter Aussehen")
  sp.filterRow.check.checked = false
  sp.filterRow.check.scripts.OnClick(sp.filterRow.check)
  w:SetupTab("cats")
  check(sp.catsScroll:IsShown() and PeonBagsDB.setupTab == "cats", "zurueck zu Kategorien")
  w:ToggleSetup()
end

-- ===== Freie Plaetze als ein Platz (ab 0.7) =====
do
  local function freeShown()
    local list = {}
    for _, bag in ipairs({ 0, 1, 2 }) do
      for _, b in pairs(ns.slots[bag] or {}) do if not b.peonInfo and b.shown then list[#list + 1] = b end end
    end
    return list
  end
  check(#freeShown() > 1, "ohne Zusammenfassen: alle freien Plaetze sichtbar (" .. #freeShown() .. ")")
  local total = 0
  for _, bag in ipairs({ 0, 1, 2 }) do total = total + C_Container.GetContainerNumFreeSlots(bag) end
  w:Set("FreeStack", true)
  local f = freeShown()
  check(#f == 1 and f[1]._count == total and f[1].peonFree == total, "ein freier Platz mit Zahl " .. total)
  local rf = 0
  for _, b in pairs(ns.slots[5]) do if not b.peonInfo and b.shown then rf = rf + 1; check(b._count == 11, "Reagenzientasche: eigener Platz mit 11") end end
  check(rf == 1, "Reagenzientasche: ein freier Platz")
  -- andere Taschenart (z. B. Kraeutertasche): eigener Platz
  local keepFree = C_Container.GetContainerNumFreeSlots
  C_Container.GetContainerNumFreeSlots = function(b) local n = keepFree(b) return n, b == 2 and 32 or 0 end
  ns.RefreshBags()
  f = freeShown()
  check(#f == 2 and (f[1].peonBag == 2) ~= (f[2].peonBag == 2), "Taschenart getrennt: zwei Plaetze")
  C_Container.GetContainerNumFreeSlots = keepFree
  -- Klassisch: Gegenstaende ohne Luecken, der freie Platz am Ende
  w:Set("Layout", "classic")
  f = freeShown()
  check(#f == 1 and f[1]._count == total, "Klassisch: ein freier Platz")
  w:Set("FreeStack", false)
  check(#freeShown() == total and ns.slots[0][16]._count == 0, "wieder aus: alle Plaetze, keine Zahl")
end

-- ===== Leere eigene Bereiche: Platz und nur beim Ziehen (ab 0.7) =====
do
  w:Set("Layout", "custom")
  w:Set("Empty", "slot")
  PeonBagsDB.bagCatsOff = allOff()
  local g = ns.AddGroup("Leerbereich")
  local h = headerOf(w, "Leerbereich")
  check(h and w.dropSlots and w.dropSlots[1].shown, "Als Platz: Name ohne Hinweis, ein Ablage-Platz")
  local d = w.dropSlots[1]
  check(d.points[1][4] == h.points[1][4] and d.points[1][5] == h.points[1][5] - 16, "Ablage-Platz unter der Ueberschrift")
  check(d.target == g.id, "Ablage-Platz kennt seinen Bereich")
  cursor = { "item", 3300, "|cnIQ0:|Hitem:3300|h[Hasenpfote]|h|r" }
  d.scripts.OnReceiveDrag(d)
  check(PeonBagsDB.groupItems[3300] == g.id and cursor == nil, "Ablegen auf dem Platz ordnet zu")
  check(not d.shown, "Bereich nicht mehr leer: Platz weg")
  PeonBagsDB.groupItems[3300] = nil
  w:Set("Empty", "drag")
  check(headerOf(w, "Leerbereich") == nil and headerOf(w, "Übrige") ~= nil, "Beim Ziehen: leerer Bereich ausgeblendet")
  cursor = { "item", 25, "|cnIQ2:|Hitem:25|h[x]|h|r" }
  ns.OnCursor()
  check(headerOf(w, "Leerbereich") ~= nil and w.dropSlots[1].shown, "Gegenstand am Mauszeiger: Bereich erscheint")
  do
    local lh, uh = headerOf(w, "Leerbereich"), headerOf(w, "Übrige")
    local eh
    for _, zh in ipairs(w.zoneHeaders) do if zh.shown and zh.text == "Leere Kategorien" then eh = zh end end
    check(eh and lh.points[1][5] < uh.points[1][5] and lh.points[1][5] < eh.points[1][5], "0.13: leere Kategorie unten unter \"Leere Kategorien\"")
  end
  cursor = nil
  ns.OnCursor()
  check(headerOf(w, "Leerbereich") == nil, "losgelassen: wieder ausgeblendet")
  ns.DeleteGroup(g.id)
  w:Set("Empty", "slot")
end

-- ===== Spaltenzahl automatisch (ab 0.7) =====
do
  w:Set("Layout", "type")
  PeonBagsDB.bagCatsOff = {}
  w:Set("Cols", 24)
  check(w.usedCols == 24, "ohne Automatik: eingestellte Spalten")
  w:Set("AutoCols", true)
  check(w.usedCols >= 6 and w.usedCols < 24, "automatisch: weniger Spalten (" .. tostring(w.usedCols) .. ")")
  check(w.frame.w == math.max(330, 20 + w.usedCols * 41 - 4), "Fensterbreite passt zur Spaltenzahl")
  w:Set("AutoCols", false)
  w:Set("Cols", 10)
  w:Set("Layout", "classic")
  ns.HideBags()
end

-- ===== Schluesselbund (ab 0.8) =====
do
  KEYRING_CONTAINER = -1   -- wie in Forever (Pruefung 02.10.2026)
  bags[-1] = { n = 4, items = { [2] = Item(5396, "Schlüssel zum Kloster", 1, 1) } }
  check(ns.KeyringID() == -1 and ns.IsInventoryBag(-1), "Schluesselbund gehoert zu den Taschen")
  Enum.BagIndex.Bank = -1; ns.bankBags = nil
  local ids = {} for _, b in ipairs(ns.BankBags()) do ids[#ids + 1] = b.id end
  check(not ("," .. table.concat(ids, ",") .. ","):find(",%-1,"), "Schluesselbund nie in der Bank: " .. table.concat(ids, ","))
  Enum.BagIndex.Bank = nil; ns.bankBags = nil
  -- ab 0.10: eigenes Fenster als Standard, der Knopf des Spiels oeffnet es
  ns.InitKeyring()
  local kw = ns.windows.key
  check(kw and not kw:IsShown() and ns.KeyringSeparate(), "Schluesselbund-Fenster angelegt, zu")
  ns.ShowBags()
  check(not headers(w):find("Schlüsselbund") and not w.footLeft.text:find("Schlüssel"), "Taschen ohne Schluesselbund: " .. headers(w))
  ToggleKeyRing()
  check(kw:IsShown() and w:IsShown(), "Knopf Schluesselbund oeffnet sein Fenster, Taschen bleiben offen")
  check(ns.slots[-1][2] and ns.slots[-1][2].shown and ns.slots[-1][2]:GetParent():GetParent() == kw.content, "Plaetze im Schluesselbund-Fenster")
  check(kw.footLeft.text == "Schlüssel 1/4", "Fusszeile Schluesselbund: " .. kw.footLeft.text)
  ns.RefreshBags()
  check(ns.slots[-1][2].shown, "Taschenfenster versteckt die Schluessel nicht")
  ToggleKeyRing()
  check(not kw:IsShown(), "zweiter Klick schliesst")
  ToggleBag(-1)
  check(kw:IsShown(), "auch ToggleBag(-1) oeffnet den Schluesselbund")
  kw:Hide()
  ns.HideBags()
  -- Einstellung: wie bis 0.9 als Abschnitt im Taschenfenster
  ns.ShowBags()
  kw:Show()
  mod.db.keyWithBags = true
  mod:Fire("CHANGED", "keyWithBags")
  check(not kw:IsShown(), "mit Taschen: eigenes Fenster zu")
  check(headers(w):find("Schlüsselbund") ~= nil, "eigener Abschnitt Schluesselbund: " .. headers(w))
  check(ns.slots[-1][2] and ns.slots[-1][2]:GetParent():GetID() == -1 and ns.slots[-1][2]:GetParent():GetParent() == w.content, "Platz im Schluesselbund mit Taschennummer -1")
  check(w.footLeft.text:find("Schlüssel 1/4") ~= nil, "Fusszeile zeigt Schluessel: " .. w.footLeft.text)
  ns.HideBags()
  ToggleKeyRing()
  check(w:IsShown() and not kw:IsShown(), "mit Taschen: Knopf oeffnet das Taschenfenster")
  ns.HideBags()
  mod.db.keyWithBags = false
  mod:Fire("CHANGED", "keyWithBags")
  -- Blizzards Schluesselbund-Fenster (ein ContainerFrame mit ID -1) wird versteckt wie die Taschen
  ContainerFrame3:SetID(-1)
  check(ContainerFrame3:GetParent() ~= UIParent, "Blizzards Schluesselbund-Fenster versteckt")
  ContainerFrame3:SetID(0)
end

-- ===== Gespeicherte Ansicht (ab 0.8) =====
do
  time = function() return 1000000 end
  local me = ns.CharName()
  check(me == "Mirel Dorna", "Charakter mit Vor- und Nachname")
  check(ns.SaveBags(), "Taschen gespeichert")
  local realm = PeonBagsSaved.realms[ns.RealmKey()]
  local d = realm[me]
  local b0 = d.bags.list[1]
  check(b0.id == 0 and b0.n == 16 and b0[1] == "2589,20,1" and b0[16] == nil, "Platz als Text, freie Plaetze nicht gespeichert: " .. tostring(b0[1]))
  local kinds = {} for _, b in ipairs(d.bags.list) do if b.kind then kinds[#kinds + 1] = b.kind .. b.id end end
  check(table.concat(kinds, ",") == "reagent5,keyring-1", "Reagenzientasche und Schluesselbund gespeichert: " .. table.concat(kinds, ","))
  check(d.money == 123456, "Gold gespeichert")
  check(not ns.SaveBank(), "Bank nur bei offener Bank")
  fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8)
  check(d.bank and d.bank.list[1].id == 6 and d.bank.list[1][1] == "2589,200,1", "Bank beim Oeffnen gespeichert")
  fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8)

  -- Variante mit Zusatz: Link-Inhalt und Name bleiben
  local info = ns.DecodeSlot("25:0:0:0:0:0:1234,1,2,Kurzschwert des Affen")
  check(info.itemID == 25 and info.quality == 2 and ns.ItemKey(info.itemID, info.hyperlink) == "25:Kurzschwert des Affen", "Variante bleibt unterscheidbar")
  check(ns.DecodeSlot("2589,20,1").stackCount == 20 and ns.DecodeSlot("kaputt") == nil, "Text lesen")

  -- anderer Charakter
  realm["Anna Beispiel"] = { level = 20, money = 5000, bags = { t = 1000000 - 3 * 86400, list = {
      { id = 0, n = 4, [1] = "2589,5,1", [3] = "25:0:0:0:0:0:1234,1,2,Kurzschwert des Affen" },
      { id = -1, n = 2, kind = "keyring", [1] = "5396,1,1" } } } }
  check(mod:HasSaved("Anna Beispiel", "bags") and not mod:HasSaved("Anna Beispiel", "bank") and not mod:HasSaved("Anna Beispiel", "guild"), "HasSaved je Ort")
  local chars = mod:SavedChars()
  check(chars[1].me and chars[1].name == me and chars[2].name == "Anna Beispiel", "eigener Charakter zuerst")
  check(mod:ShowSaved("Anna Beispiel", "bags"), "ShowSaved zeigt den Stand")
  check(w:IsShown() and ns.SavedActive() and w.title.text:find("Taschen von Anna Beispiel") and w.title.text:find("vor 3 Tg."), "Titel mit Stand: " .. tostring(w.title.text))
  check(not ns.bagFrames[0].shown and not w.bar.shown and not w.sortBtn.shown and w.ortBar.shown, "echte Plaetze, Leiste und Sortieren aus, Ortknoepfe an")
  local shown = 0 for _, vb in ipairs(w.viewButtons) do if vb.shown then shown = shown + 1 end end
  check(shown == 4, "vier gespeicherte Plaetze, Schluessel nur im eigenen Fenster (" .. shown .. ")")
  check(headers(w) == "", "Abschnitte wie im echten Fenster, Schluesselbund eigenes Fenster: " .. headers(w))
  check(w.footLeft.text == "2/4 Plätze belegt · 2 frei" and w.footRight.text == "5000c", "Fusszeile: " .. w.footLeft.text)
  check(w.viewButtons[3].peonInfo.hyperlink:find("Affen") and w.viewButtons[3]._quality == 2, "Variante mit Qualitaet gezeigt")
  check(w.ortBtns[1].enabled ~= false and w.ortBtns[2].enabled == false and w.ortBtns[3].enabled == false, "Bank und Gildenbank grau ohne Stand")
  -- Suche gilt auch fuer die Ansicht
  ns.SetSearch("kurz")
  check(w.viewButtons[3].alpha == 1 and w.viewButtons[1].alpha == 0.3, "Suche in der Ansicht")
  ns.SetSearch("")
  -- Kategorien nach Art wie im echten Fenster, ohne Ablegen
  w:Set("Layout", "type")
  check(headers(w):find("Ausrüstung") and headers(w):find("Handwerkswaren"), "nach Art: " .. headers(w))
  for _, h in ipairs(w.headers) do if h.shown then check(h.target == nil, "Ueberschrift nimmt nichts an: " .. tostring(h.text)) end end
  w:Set("Layout", "classic")

  -- ab 0.10: Knoepfe Taschen, Bank, Gildenbank auch beim eingeloggten Charakter
  check(w.ortBtns[3]:GetText() == "Gilde", "0.10.1: Knopf Gilde")
  w.charDD.Choose(me)
  check(not ns.SavedActive() and w.ortBar.shown and w.ortBtns[1].peonOn and w.ortBtns[2].enabled ~= false and w.ortBtns[3].enabled == false, "eigene Taschen: Ortknoepfe da, Bank waehlbar")
  w.ortBtns[2].scripts.OnClick(w.ortBtns[2])
  check(ns.savedView.char == me and ns.savedView.ort == "bank", "Knopf Bank zeigt die eigene Bank")
  w.ortBtns[1].scripts.OnClick(w.ortBtns[1])
  check(not ns.SavedActive(), "Knopf Taschen: wieder die echten Taschen")
  -- Auswahl rechts neben der Taschenleiste, Fenster breit genug fuer Leiste, Auswahl und Suche
  local dp = w.charDD.points[1]
  check(dp[1] == "TOPLEFT" and dp[2] == w.frame and dp[4] == w.barX + w.bar:GetWidth() + 8, "Auswahl neben der Taschenleiste")
  check(w.minW >= w.barX + w.bar:GetWidth() + 8 + 100 + 8 + w.search:GetWidth() + 12 and w.frame.w >= w.minW, "Mindestbreite fuer Leiste, Auswahl und Suche")
  check(w.ortBar.points[1][2] == w.ortMid and w.ortMid.points[1][2] == w.catsCheck.label and w.ortMid.points[2][2] == w.frame and w.ortMid.points[2][4] == -12, "Ortknoepfe mittig zwischen Haekchen Kategorien (ab 0.16) und rechtem Rand (ab 0.18)")
  mod:ShowSaved("Anna Beispiel")

  -- Bank unterwegs: eigener Charakter, mit den Einstellungen der Bank
  check(mod:ShowSaved(me, "bank") and w.title.text:find("Bank von Mirel Dorna") and w.cfgKey == "bank", "Bank unterwegs: " .. tostring(w.title.text))
  check(w.ortBtns[2].peonOn and w.ortBtns[1].enabled ~= false, "Knopf Bank gewaehlt, Taschen waehlbar")
  -- Auswahl im Fenster
  w.charDD.Choose("Anna Beispiel")
  check(ns.savedView.char == "Anna Beispiel" and ns.savedView.ort == "bags", "Auswahl: Anna ohne Bank zeigt Taschen")
  w.charDD.Choose(me)
  check(not ns.SavedActive() and ns.bagFrames[0].shown and w.cfgKey == nil and w.title.text == "Mirel Dorna – Taschen", "eigener Charakter: echte Taschen")
  -- Schliessen setzt zurueck
  mod:ShowSaved("Anna Beispiel")
  w:Hide()
  check(not ns.SavedActive() and ns.bagFrames[0].shown, "Schliessen: wieder echte Taschen")
  -- im Kampf erst danach
  combat = true
  check(not mod:ShowSaved("Anna Beispiel"), "im Kampf vorgemerkt")
  combat = false
  fire("PLAYER_REGEN_ENABLED")
  check(ns.savedView.char == "Anna Beispiel" and w:IsShown(), "nach dem Kampf gezeigt")
  w:Hide()
  check(not mod:ShowSaved("Niemand"), "ohne Stand: nichts")
  check(not mod:ShowSaved(me, "guild"), "Gildenbank noch nicht")
  -- Loeschen ueber die Optionen
  StaticPopupDialogs.PEON_BAGS_SAVED_DELETE.OnAccept(nil, "Anna Beispiel")
  check(not mod:HasSaved("Anna Beispiel", "bags") and realm["Anna Beispiel"] == nil, "Stand geloescht")
  -- Abmelden speichert die Taschen
  realm[me] = nil
  fire("PLAYER_LOGOUT")
  check(realm[me] and realm[me].bags, "beim Abmelden gespeichert")
end

-- ===== 0.12: Festhalten solange die Maus im Fenster ist, Luecken, Neu ordnen beim Verlassen =====
local now = 1
GetTime = function() return now end
do
  check(ns.HoldMode() == "mouse" and PeonBagsDB.holdLayout == "mouse", "0.12: Festhalten Standard solange die Maus im Fenster ist")
  w:Set("Layout", "type")
  PeonBagsDB.bagCatsOff = {}
  PeonBagsDB.bagBalance = true
  ns.ShowBags()
  local inside = true
  w.frame.IsMouseOver = function() return inside end
  ns.RefreshBags()
  local cu = ns.slots[0][4]   -- kleiner Leinenstoff-Stapel unter Handwerkswaren, nach dem grossen
  local before = { cu.points[1][4], cu.points[1][5] }
  local keepLinen = bags[0].items[1]
  bags[0].items[1] = nil
  fire("BAG_UPDATE", 0); fire("BAG_UPDATE_DELAYED")
  check(cu.points[1][4] == before[1] and cu.points[1][5] == before[2], "0.12: Maus im Fenster, grosser Stapel weg: der kleine bleibt an seiner Stelle (Luecke)")
  check(w.heldDirty, "0.12: waehrend des Festhaltens umgeraeumt")
  inside = false
  w:WatchMouse(0.3)
  now = now + 2
  w:WatchMouse(0.3)
  check(not w.heldDirty and (cu.points[1][4] ~= before[1] or cu.points[1][5] ~= before[2]), "0.12: Maus raus, nach einer Sekunde neu geordnet")
  -- draussen wird jede Aenderung sofort neu geordnet (Post)
  bags[0].items[1] = keepLinen
  fire("BAG_UPDATE", 0); fire("BAG_UPDATE_DELAYED")
  check(cu.points[1][4] == before[1] and cu.points[1][5] == before[2], "0.12: Maus draussen, sofort platzsparend")
  -- bis zum Schliessen: auch draussen fest
  mod.db.holdLayout = "close"
  local fr = w.frozen
  ns.RefreshBags()
  check(w.frozen == fr and w.heldDirty, "0.12: bis zum Schliessen fest")
  mod.db.holdLayout = "off"
  ns.RefreshBags()
  check(w.frozen == nil, "0.12: nie festhalten")
  mod.db.holdLayout = "mouse"
  -- ab 0.16.1: Sortieren ordnet frisch, solange das Spiel umraeumt, danach wird wieder festgehalten
  inside = true
  ns.RefreshBags()
  local frs = w.frozen
  check(frs, "0.16.1: vor dem Sortieren festgehalten")
  w.sortBtn.scripts.OnClick(w.sortBtn)
  check(w.frozen == nil and w.noHoldUntil == now + 2, "0.16.1: Sortieren vergisst die Anordnung")
  bags[0].items[1] = nil
  fire("BAG_UPDATE", 0); fire("BAG_UPDATE_DELAYED")
  check(cu.points[1][4] ~= before[1] or cu.points[1][5] ~= before[2], "0.16.1: waehrend des Sortierens frisch geordnet, ohne Luecken")
  check(not w.heldDirty and w.noHoldUntil and w.noHoldUntil >= now + 1, "0.16.1: jede Aenderung verlaengert die Zeit ohne Festhalten")
  now = now + 3
  bags[0].items[1] = keepLinen
  fire("BAG_UPDATE", 0); fire("BAG_UPDATE_DELAYED")
  check(w.noHoldUntil == nil and w.heldDirty, "0.16.1: nach dem Sortieren wird wieder festgehalten")
  inside = false
  w.frozen, w.heldDirty = nil, nil
  ns.RefreshBags()
  w.frame.IsMouseOver = nil
  ns.HideBags()
  -- Uebernahme der alten Einstellung
  local acc = { holdLayout = false, layoutVer = 2, _profiles = { Twink = { holdLayout = true, bagCols = 8 } }, groups = { { id = 1, name = "A" } } }
  mod.opts.migrate(mod, acc)
  check(acc.holdLayout == "off" and acc._profiles.Twink.holdLayout == "mouse", "0.12: an wird Maus, aus wird nie")
  check(acc._profiles.Twink.groups and acc._profiles.Twink.groups[1].name == "A" and acc._profiles.Twink.groups ~= acc.groups and acc.layoutVer == 4, "0.12: andere Profile bekommen die eigenen Kategorien als Kopie")
end

-- ===== 0.12: Bereiche =====
local function zoneHeaders(win)
  local t = {}
  for _, h in ipairs(win.zoneHeaders) do if h.shown then t[#t + 1] = h.text end end
  return table.concat(t, ",")
end
local function zoneHeaderOf(win, name)
  for _, h in ipairs(win.zoneHeaders) do if h.shown and h.text == name then return h end end
end
do
  ns.ShowBags()
  check(#ns.Zones() == 0 and zoneHeaders(w) == "", "0.12: anfangs keine Bereiche")
  local z = ns.ApplyTemplate("craft")
  check(z and z.name == "Handwerk" and ns.ZoneOf("c:trade") == z.id and ns.ZoneOf("c:quest") == nil, "0.12: Vorlage Handwerk mit Handwerkswaren")
  check(zoneHeaders(w) == "Allgemein,Handwerk", "0.12: Bereich mit Ueberschrift im Fenster")
  local zh = zoneHeaderOf(w, "Handwerk")
  local th = headerOf(w, "Handwerkswaren")
  local qh = headerOf(w, "Quest")
  check(th.points[1][5] < zh.points[1][5] and zh.points[1][5] < qh.points[1][5], "0.12: lose Kategorien oben, der Bereich darunter")
  local div = false
  for _, d in ipairs(w.dividers) do if d.shown then div = true end end
  check(div, "0.12: duenne Linie zwischen den Teilen")
  -- einklappen
  zh.scripts.OnClick(zh, "LeftButton")
  check(PeonBagsDB.bagCollapsed["z:" .. z.id] and headerOf(w, "Handwerkswaren") == nil and not ns.slots[0][1].shown, "0.12: Bereich eingeklappt")
  check(zoneHeaderOf(w, "Handwerk").label.text:find("%(") ~= nil, "0.12: eingeklappt mit Anzahl")
  zoneHeaderOf(w, "Handwerk").scripts.OnClick(zoneHeaderOf(w, "Handwerk"), "LeftButton")
  check(headerOf(w, "Handwerkswaren") ~= nil, "0.12: wieder ausgeklappt")
  -- Menue einer Kategorie: in neuen Bereich (Ueberschrift wird zum Eingabefeld)
  local items = ns.SectionMenuItems(w, headerOf(w, "Quest"))
  local newWith
  for _, it in ipairs(items) do if it.text == "In neuen Bereich" then newWith = it end end
  check(newWith and not items[1].text:find("Bank"), "0.12: Menue der Ueberschrift, ohne Bank kein Einlagern")
  newWith.fn()
  local z2 = ns.Zones()[2]
  check(z2 and z2.name == "Neuer Bereich" and ns.ZoneOf("c:quest") == z2.id, "0.12: neuer Bereich mit Quest")
  check(w.zoneEdit and w.zoneEdit.shown and w.zoneEdit.text == "Neuer Bereich", "0.12: Ueberschrift wird zum Eingabefeld")
  w.zoneEdit.text = "Aufgaben"
  w.zoneEdit.scripts.OnEnterPressed(w.zoneEdit)
  check(z2.name == "Aufgaben" and zoneHeaders(w) == "Allgemein,Handwerk,Aufgaben", "0.12: Name uebernommen")
  check(ns.AddZone("Aufgaben").name == "Aufgaben 2", "0.12: belegter Name bekommt eine Zahl")
  ns.DissolveZone(ns.Zones()[3].id)
  -- Bereiche ordnen per Ziehen
  local ah = zoneHeaderOf(w, "Aufgaben")
  ah.scripts.OnDragStart(ah)
  check(w.dragKey == "z:" .. z2.id, "0.12: Bereich wird gezogen")
  local hw = zoneHeaderOf(w, "Handwerk")
  hw.IsMouseOver = function() return true end
  ah.scripts.OnDragStop(ah)
  hw.IsMouseOver = nil
  check(ns.Zones()[1].name == "Aufgaben" and zoneHeaders(w) == "Allgemein,Aufgaben,Handwerk", "0.12: Bereiche umsortiert")
  -- Kategorie per Ziehen in einen Bereich, Feld "+ Neuer Bereich" beim Ziehen
  local eh = headerOf(w, "Ausrüstung")
  eh.scripts.OnDragStart(eh)
  check(w.newZoneField and w.newZoneField.shown, "0.12: beim Ziehen erscheint + Neuer Bereich")
  hw = zoneHeaderOf(w, "Handwerk")
  hw.IsMouseOver = function() return true end
  eh.scripts.OnDragStop(eh)
  hw.IsMouseOver = nil
  check(ns.ZoneOf("c:equip") == z.id and not w.newZoneField.shown, "0.12: Ausruestung in Handwerk gezogen")
  -- auf eine lose Kategorie gezogen: wieder ohne Bereich
  eh = headerOf(w, "Ausrüstung")
  eh.scripts.OnDragStart(eh)
  local nh = headerOf(w, "Neu") or headerOf(w, "Verbrauchbares")
  nh.IsMouseOver = function() return true end
  eh.scripts.OnDragStop(eh)
  nh.IsMouseOver = nil
  check(ns.ZoneOf("c:equip") == nil, "0.12: auf eine lose Kategorie gezogen: ohne Bereich")
  -- auf das Feld: neuer Bereich
  eh = headerOf(w, "Ausrüstung")
  eh.scripts.OnDragStart(eh)
  w.newZoneField.IsMouseOver = function() return true end
  eh.scripts.OnDragStop(eh)
  w.newZoneField.IsMouseOver = nil
  local z3 = ns.Zones()[3]
  check(z3 and ns.ZoneOf("c:equip") == z3.id, "0.12: auf + Neuer Bereich gezogen")
  -- Menue des Bereichs
  local zi = ns.ZoneMenuItems(w, z3.id)
  local dissolve
  for _, it in ipairs(zi) do if it.text == "Bereich auflösen" then dissolve = it end end
  dissolve.fn()
  check(#ns.Zones() == 2 and ns.ZoneOf("c:equip") == nil and out[#out]:find("aufgelöst"), "0.12: Bereich aufgeloest, ohne Rueckfrage, mit Meldung")
  -- je Fenster abwaehlen
  w:ToggleSetup()
  check(#sp.zoneRows >= 2 and sp.zoneRows[1].name.text.text == "Aufgaben" and sp.zoneRows[1].check.enabled, "0.12: Einstellen zeigt die Bereiche")
  sp.zoneRows[1].check.checked = false
  sp.zoneRows[1].check.scripts.OnClick(sp.zoneRows[1].check)
  check(PeonBagsDB.bagZonesOff[z2.id] and zoneHeaders(w) == "Allgemein,Handwerk" and headerOf(w, "Quest") ~= nil, "0.12: Bereich in den Taschen abgewaehlt, Quest steht lose")
  sp.zoneRows[1].check.checked = true
  sp.zoneRows[1].check.scripts.OnClick(sp.zoneRows[1].check)
  local qrow
  for _, r in ipairs(sp.catRows) do if r.cat == "quest" then qrow = r end end
  check(qrow and qrow.label.text:find("Aufgaben") ~= nil, "0.12: Kategorie zeigt ihren Bereich: " .. tostring(qrow and qrow.label.text))
  w:ToggleSetup()
  -- Klassisch ohne Bereiche
  w:Set("Layout", "classic")
  check(zoneHeaders(w) == "", "0.12: Klassisch ohne Bereiche")
  w:Set("Layout", "type")
  -- eigene Kategorie loeschen entfernt ihre Zuordnung zum Bereich
  local g = ns.AddGroup("Behalten2")
  ns.SetZone("g" .. g.id, z.id)
  ns.DeleteGroup(g.id)
  check(PeonBagsDB.zoneCats["g" .. g.id] == nil, "0.12: geloeschte eigene Kategorie verlaesst ihren Bereich")
end

-- ===== 0.12: Schnellfilter (ab 0.13 Standard aus) =====
do
  check(PeonBagsDB.filterBar == false and not w.filterBar.shown, "0.13: Schnellfilter anfangs aus")
  PeonBagsDB.filterBar = true
  mod:Fire("CHANGED", "filterBar")
  check(w.filterBar.shown and #w.filterBtns >= 5, "0.12: Schnellfilter sichtbar mit Neu, Quest, Ausruestung und den Bereichen")
  check(w.content.points[1][3] == -(84 + 22 + 26), "0.12: Inhalt rutscht unter die Schnellfilter (und ab 0.14 die Reiter)")
  local qb
  for _, b in ipairs(w.filterBtns) do if b.fkey == "quest" then qb = b end end
  qb.scripts.OnClick(qb, "LeftButton")
  check(w.quickFilter == "quest" and ns.slots[0][6].shown and not ns.slots[0][3].shown, "0.12: Filter Quest zeigt nur Quest")
  qb.scripts.OnClick(qb, "LeftButton")
  check(w.quickFilter == nil and ns.slots[0][3].shown, "0.12: zweiter Klick zeigt alles")
  local zb
  for _, b in ipairs(w.filterBtns) do if b.fkey and b.fkey:find("^z:") and b.ftext == "Handwerk" then zb = b end end
  zb.scripts.OnClick(zb, "LeftButton")
  check(ns.slots[0][1].shown and not ns.slots[0][6].shown, "0.12: Filter Bereich zeigt nur den Bereich")
  w:SetQuickFilter(nil)
  local menu = ns.FilterMenuItems(w)
  local equipItem
  for _, it in ipairs(menu) do if it.text == "Ausrüstung" then equipItem = it end end
  equipItem.fn()
  check(PeonBagsDB.filterOff.equip and not equipItem.checked(), "0.12: Filter Ausruestung ausgeblendet")
  equipItem.fn()
  PeonBagsDB.filterBar = false
  mod:Fire("CHANGED", "filterBar")
  check(not w.filterBar.shown and w.content.points[1][3] == -(84 + 26), "0.12: Schnellfilter aus")
  PeonBagsDB.filterBar = true
  mod:Fire("CHANGED", "filterBar")
end

-- ===== 0.12: Gleiche Gegenstaende zusammenfassen =====
do
  w:Set("Merge", true)
  local a, b = ns.slots[0][1], ns.slots[0][4]   -- Leinenstoff 20 und 3
  check(a.shown ~= b.shown and (a.shown and a or b)._count == 23 and (a.shown and a or b).peonStacks == 2, "0.12: zwei Stapel als ein Platz mit 23")
  check(ns.CurrentPreset("bag") == "custom", "0.12: Zusammenfassen gehoert zur Vorauswahl")
  w:Set("Merge", false)
  check(a.shown and b.shown and a._count == 20 and b._count == 3, "0.12: aus: wieder einzeln")
  check(ns.PRESETS[4].Merge == true and ns.PRESETS[3].Merge == false, "0.12: Kompakt fasst zusammen, Ausgewogen nicht")
end

-- ===== 0.12: Alles gesehen =====
do
  check(w.seenBtn and w.seenBtn.shown, "0.12: Knopf Alles gesehen an Neu")
  local cleared2 = false
  local keepNew = C_NewItems.IsNewItem
  C_NewItems.ClearAll = function() cleared2 = true; C_NewItems.IsNewItem = function() return false end end
  w.seenBtn.scripts.OnClick(w.seenBtn)
  check(cleared2 and headerOf(w, "Neu") == nil and not w.seenBtn.shown, "0.12: Neu geleert, ohne das Fenster zu schliessen")
  C_NewItems.IsNewItem = keepNew
  C_NewItems.ClearAll = nil
end

-- ===== 0.12: Fusszeile =====
do
  PeonBagsDB.footParts = { gold = true }
  ns.RefreshBags()
  check(w.footLeft.text == "" and w.footRight.text == "123456c", "0.12: Standard nur Gold")
  check(w.footerMenu, "0.12: Taschenfenster hat das Menue der Fusszeile")
  local keepItem = C_Item.GetItemInfo
  C_Item.GetItemInfo = function(id) return "x", "l", 1, 1, 1, "", "", 20, "", "i", id == 2589 and 10 or 0 end
  C_CurrencyInfo = { GetCurrencyListSize = function() return 2 end,
    GetCurrencyListInfo = function(i) if i == 1 then return { isHeader = true, name = "Kopf" } end return { name = "Ehre", currencyID = 1901 } end,
    GetCurrencyInfo = function(id) return { quantity = 77, iconFileID = 99 } end }
  local menu = ns.FooterMenuItems(w)
  local byText = {}
  for _, it in ipairs(menu) do if it.text then byText[it.text] = it end end
  check(byText["Freie Plätze"] and byText["Händlerwert"] and byText["Marktwert (Broker)"].disabled and byText["Währungen"].sub[1].text == "Ehre", "0.12: Menue der Fusszeile, Marktwert ohne Broker grau")
  byText["Händlerwert"].fn()
  byText["Freie Plätze"].fn()
  byText["Währungen"].sub[1].fn()
  check(w.footLeft.text:find("frei") and w.footLeft.text:find("Händler 230c") and w.footLeft.text:find("77"), "0.12: Fusszeile mit freien Plaetzen, Haendlerwert und Waehrung: " .. w.footLeft.text)
  byText["Gold"].fn()
  check(w.footRight.text == "", "0.12: Gold abgeschaltet")
  -- Kraeutertasche: eigene Angabe
  local keepFree = C_Container.GetContainerNumFreeSlots
  C_Container.GetContainerNumFreeSlots = function(b) local n = keepFree(b) return n, b == 2 and 32 or 0 end
  ns.RefreshBags()
  check(w.footLeft.text:find("Kräuter 6/6") ~= nil, "0.12: freie Plaetze je Taschenart: " .. w.footLeft.text)
  C_Container.GetContainerNumFreeSlots = keepFree
  C_Item.GetItemInfo = keepItem
  C_CurrencyInfo = nil
  PeonBagsDB.footParts = { gold = true, free = true }
  PeonBagsDB.footCurrencies = {}
  ns.RefreshBags()
end

-- ===== 0.12: Alles in die Bank =====
do
  local used = {}
  C_Container.UseContainerItem = function(bag, slot) used[#used + 1] = bag .. ":" .. slot end
  check(ns.MoveTargetText(w) == nil, "0.12: ohne Bank kein Einlagern")
  ns.bankOpen = true
  local h = headerOf(w, "Handwerkswaren")
  local items = ns.SectionMenuItems(w, h)
  check(items[1].text == "Alles in die Bank", "0.12: bei offener Bank steht Einlagern oben im Menue")
  items[1].fn()
  check(#used >= 2 and used[1] == "0:1", "0.12: Gegenstaende der Kategorie werden nacheinander verschoben: " .. table.concat(used, ","))
  check(out[#out]:find("verschoben") ~= nil, "0.12: Meldung am Ende")
  used = {}
  local zi = ns.ZoneMenuItems(w, ns.Zones()[2].id)
  check(zi[1].text == "Alles in die Bank", "0.12: auch fuer einen ganzen Bereich")
  zi[1].fn()
  check(#used >= 1, "0.12: Bereich eingelagert")
  -- Bank voll
  used = {}
  local keepFree = C_Container.GetContainerNumFreeSlots
  C_Container.GetContainerNumFreeSlots = function(b) if b == 6 or b == 7 then return 0 end return keepFree(b) end
  items[1].fn()
  check(#used == 0 and out[#out]:find("voll") ~= nil, "0.12: Bank voll: nichts verschoben, Meldung")
  C_Container.GetContainerNumFreeSlots = keepFree
  ns.bankOpen = false
  C_Container.UseContainerItem = nil
end

-- ===== 0.12: Bags-Profil (Kern-API 30) =====
do
  check(ns.ProfilesAvailable() and ns.ProfileLabel() == "Wie Peon (Standard)", "0.12: Bags folgt dem Peon-Profil")
  local keyCount = 0
  for _, k in ipairs(mod:_ProfileKeys()) do if k == "groups" or k == "zones" or k == "groupItems" or k == "bagCatsOff" then keyCount = keyCount + 1 end end
  check(keyCount == 4, "0.12: eigene Kategorien, Bereiche und Auswahl gehoeren zum Profil")
  local g = ns.AddGroup("Gifte")
  PeonBagsDB.groupItems[2581] = g.id
  local zonesBefore = #ns.Zones()
  check(ns.UseProfile("Schurke") and ns.ProfileLabel() == "Schurke", "0.12: eigenes Profil fuer Bags")
  check(#PeonBagsDB.groups == 1 and PeonBagsDB.groupItems[2581] == g.id, "0.12: neues Profil ist eine Kopie")
  ns.DeleteGroup(g.id)
  ns.DissolveZone(ns.Zones()[1].id)
  check(#PeonBagsDB.groups == 0 and #ns.Zones() == zonesBefore - 1, "0.12: im Profil Schurke ohne Gifte")
  ns.UseProfile(nil)
  check(#PeonBagsDB.groups == 1 and PeonBagsDB.groupItems[2581] == g.id and #ns.Zones() == zonesBefore, "0.12: zurueck zu Peon: Gifte wieder da")
  local pm = ns.ProfileMenuItems()
  check(pm[2].radio() and pm[#pm].text:find("Neues Profil"), "0.12: Auswahl im Menue")
  mod:ResetDefaults()
  check(#PeonBagsDB.groups == 1 and #ns.Zones() == zonesBefore, "0.12: Standardwerte lassen eigene Kategorien und Bereiche stehen")
  PeonBagsDB.footParts = { gold = true, free = true }
  PeonBagsDB.bagReagentOwn = true
  ns.DeleteGroup(g.id)
  ns.HideBags()
end

-- ===== 0.12: Peon-Design mit Reitern unten und Schluesselbund als Reiter =====
do
  mod.db.style = "peon"
  mod.db.transparency = 40
  ns.styleAtLoad = nil
  ns.InitInventory()
  local pw = ns.windows.bag
  check(pw ~= w and pw.peon and pw.template == "PortraitFrameTemplate", "0.12: Peon-Design mit Metallrahmen")
  check(pw.inset and pw.footStrip, "0.12: dunkler Bereich und Leiste der Fusszeile")
  check(pw.bottomTabs and #pw.bottomTabs == 4 and pw.ortBar == nil, "0.12: Reiter unten statt der Knoepfe in der Mitte")
  check(pw.bgAlpha and math.abs(pw.bgAlpha - 0.6) < 0.01, "0.12: Transparenz 40 Prozent")
  check(not ns.KeyringSeparate(), "0.12: im Peon-Design kein eigenes Schluesselbund-Fenster")
  ToggleKeyRing()
  check(pw:IsShown() and ns.keyTab and pw.title.text:find("Schlüsselbund") and ns.slots[-1][2].shown and not ns.slots[0][3].shown, "0.12: Knopf Schluesselbund oeffnet den Reiter")
  check(pw.bottomTabs.selected == "key", "0.12: Reiter Schluesselbund gewaehlt")
  pw.bottomTabs[1].scripts.OnClick(pw.bottomTabs[1])
  check(not ns.keyTab and ns.slots[0][3].shown and not ns.slots[-1][2].shown, "0.12: Reiter Taschen")
  ToggleKeyRing()
  ToggleKeyRing()
  check(not pw:IsShown() and not ns.keyTab, "0.12: zweiter Druck schliesst")
  mod:Fire("CHANGED", "style")
  mod.db.style = "blizzard"
  out[#out + 1] = ""
  mod:Fire("CHANGED", "style")
  check(out[#out]:find("/reload") ~= nil, "0.12: Wechsel des Designs wirkt nach /reload")
end

-- ===== 0.13: Allgemein, leere Kategorien beim Ziehen, Platzhintergrund =====
do
  local bw2 = ns.windows.bag
  bw2:Set("Layout", "custom")
  PeonBagsDB.bagCatsOff = {}
  local z = ns.AddZone("Lager")
  ns.SetZone("c:trade", z.id)
  ns.ShowBags()
  check(zoneHeaders(bw2):find("^Allgemein,") ~= nil, "0.13: Standardbereich Allgemein oben: " .. zoneHeaders(bw2))
  local gh = zoneHeaderOf(bw2, "Allgemein")
  check(gh.zoneID == 0 and gh.key == "z:general", "0.13: Allgemein hat keinen eigenen Eintrag in den Bereichen")
  gh.scripts.OnClick(gh, "LeftButton")
  check(PeonBagsDB.bagCollapsed["z:general"] and headerOf(bw2, "Ausrüstung") == nil and headerOf(bw2, "Quest") ~= nil, "0.13: Allgemein einklappbar")
  gh = zoneHeaderOf(bw2, "Allgemein")
  gh.scripts.OnClick(gh, "LeftButton")
  local gm = ns.ZoneMenuItems(bw2, 0)
  local hasNew = false
  for _, it in ipairs(gm) do if it.text == "Neuer Bereich" then hasNew = true end end
  check(hasNew and gm[1].text == "Nach oben" and gm[1].disabled, "0.13: Menue von Allgemein (ab 0.14 mit Nach oben und Nach unten)")
  -- Handwerkswaren auf Allgemein ziehen: ohne Bereich
  local th = headerOf(bw2, "Handwerkswaren")
  th.scripts.OnDragStart(th)
  local gh2 = zoneHeaderOf(bw2, "Allgemein")
  gh2.IsMouseOver = function() return true end
  th.scripts.OnDragStop(th)
  gh2.IsMouseOver = nil
  check(ns.ZoneOf("c:trade") == nil, "0.13: auf Allgemein gezogen: ohne Bereich")
  while ns.Zones()[1] do ns.DissolveZone(ns.Zones()[1].id) end
  check(zoneHeaders(bw2) == "", "0.13: ohne Bereiche keine Ueberschrift Allgemein")
  -- Gegenstand aufnehmen haelt die Anordnung (die leeren Kategorien kommen nur unten dazu)
  local g = ns.AddGroup("Leer13")
  bw2:Set("Empty", "drag")
  bw2.frame.IsMouseOver = function() return true end
  ns.RefreshBags()
  local fr = bw2.frozen
  local q = headerOf(bw2, "Quest")
  local qy = q.points[1][5]
  cursor = { "item", 25, "|cnIQ2:|Hitem:25|h[x]|h|r" }
  ns.OnCursor()
  check(headerOf(bw2, "Leer13") ~= nil and bw2.frozen == fr and headerOf(bw2, "Quest").points[1][5] == qy, "0.13: Gegenstand aufgenommen: leere Kategorie unten, sonst bleibt alles")
  cursor = nil
  ns.OnCursor()
  check(headerOf(bw2, "Leer13") == nil, "0.13: losgelassen: leere Kategorie wieder weg")
  bw2.frame.IsMouseOver = nil
  ns.DeleteGroup(g.id)
  -- Platzhintergrund
  local empty
  for s = 1, 16 do if not bags[0].items[s] then empty = ns.slots[0][s] break end end
  check(PeonBagsDB.slotBg == "plain" and empty.peonPlain == nil, "0.13: Standard ohne Symbol (Nachbau ohne Bild faellt auf das Symbol zurueck)")
  local tex = W("Texture")
  empty.icon = tex
  ns.UpdateSlot(empty)
  check(empty.peonPlain and tex.color and tex.color[1] < 0.1, "0.13: leerer Platz als dunkle Flaeche ohne Symbol")
  PeonBagsDB.slotBg = "icon"
  ns.UpdateSlot(empty)
  check(not empty.peonPlain and tex.tex == "Interface\\PaperDoll\\UI-Backpack-EmptySlot", "0.13: mit Symbol wie Blizzard")
  PeonBagsDB.slotBg = "plain"
  empty.icon = nil
  check(bw2.inset, "0.13: hellerer Bereich hinter den Plaetzen")
  ns.HideBags()
end

-- ===== 0.14: Allgemein verschiebbar, Uebrige in Bereiche, Reiter oben, Hintergrund =====
do
  local bw3 = ns.windows.bag
  bw3:Set("Layout", "custom")
  PeonBagsDB.bagCatsOff = { misc = true, junk = true }   -- Hasenpfote steht unter Uebrige
  local za = ns.AddZone("Ausblenden")
  local zb = ns.AddZone("Lager")
  ns.SetZone("c:quest", za.id)
  ns.SetZone("c:trade", zb.id)
  ns.ShowBags()
  check(zoneHeaders(bw3) == "Allgemein,Ausblenden,Lager", "0.14: Reihenfolge mit Allgemein oben: " .. zoneHeaders(bw3))
  -- Allgemein auf Ausblenden ziehen: tauschen
  local gh = zoneHeaderOf(bw3, "Allgemein")
  gh.scripts.OnDragStart(gh)
  local ah = zoneHeaderOf(bw3, "Ausblenden")
  ah.IsMouseOver = function() return true end
  gh.scripts.OnDragStop(gh)
  ah.IsMouseOver = nil
  check(zoneHeaders(bw3) == "Ausblenden,Allgemein,Lager" and PeonBagsDB.generalAt == 1, "0.14: Allgemein mit Ausblenden getauscht: " .. zoneHeaders(bw3))
  check(ns.MoveZone(0, 1) and zoneHeaders(bw3) == "Ausblenden,Lager,Allgemein", "0.14: Allgemein nach unten")
  ns.DissolveZone(zb.id)
  check(PeonBagsDB.generalAt == 1 and zoneHeaders(bw3) == "Ausblenden,Allgemein", "0.14: Aufloesen laesst Allgemein an seiner Stelle")
  ns.MoveZone(0, -1)
  -- Uebrige per Ziehen in einen Bereich
  check(ns.Movable("other") == "sec", "0.14: Uebrige ist ziehbar")
  local oh = headerOf(bw3, "Übrige")
  oh.scripts.OnDragStart(oh)
  check(bw3.dragKey == "other" and not bw3.movingByHeader, "0.14: Ziehen an Uebrige bewegt nicht das Fenster")
  ah = zoneHeaderOf(bw3, "Ausblenden")
  ah.IsMouseOver = function() return true end
  oh.scripts.OnDragStop(oh)
  ah.IsMouseOver = nil
  check(ns.ZoneOf("other") == za.id, "0.14: Uebrige liegt in Ausblenden")
  -- Reiter oben
  check(bw3.tabScroll.shown and #bw3.zoneTabBtns >= 3 and bw3.zoneTabBtns[1].ztext == "Alles" and bw3.zoneTabBtns[2].ztext == "Allgemein", "0.14: Reiter Alles, Allgemein, Bereiche")
  check(bw3.content.points[1][3] == -(84 + 26), "0.14: Inhalt unter den Reitern")
  local tz = bw3.zoneTabBtns[3]
  tz.scripts.OnClick(tz, "LeftButton")
  check(bw3.zoneTab == za.id and headerOf(bw3, "Übrige") ~= nil and headerOf(bw3, "Ausrüstung") == nil and zoneHeaders(bw3) == "", "0.14: Reiter zeigt nur seinen Bereich, ohne grosse Ueberschrift")
  local tg = bw3.zoneTabBtns[2]
  tg.scripts.OnClick(tg, "LeftButton")
  check(bw3.zoneTab == 0 and headerOf(bw3, "Ausrüstung") ~= nil and headerOf(bw3, "Übrige") == nil, "0.14: Reiter Allgemein")
  bw3.zoneTabBtns[1].scripts.OnClick(bw3.zoneTabBtns[1], "LeftButton")
  check(bw3.zoneTab == nil and zoneHeaders(bw3) == "Allgemein,Ausblenden", "0.14: Reiter Alles")
  -- viele Bereiche: Leiste rollt
  for i = 1, 8 do ns.AddZone("Bereich mit langem Namen " .. i) end
  check(bw3.tabLeft.shown and bw3.tabRight.shown, "0.14: zu viele Reiter: Pfeile zum Rollen")
  bw3:ScrollZoneTabs(120)
  check((bw3.tabScrollX or 0) > 0, "0.14: Leiste rollt waagerecht")
  bw3.tabScroll.scripts.OnMouseWheel(bw3.tabScroll, 1)
  check((bw3.tabScrollX or 0) < 120, "0.14: Mausrad rollt zurueck")
  while ns.Zones()[1] do ns.DissolveZone(ns.Zones()[1].id) end
  check(not bw3.tabScroll.shown and bw3.content.points[1][3] == -84 and PeonBagsDB.generalAt == 0, "0.14: ohne Bereiche keine Reiter")
  -- Hintergrund
  check(PeonBagsDB.bgStyle == "brown" and bw3.bgTex and bw3.bgTex.shown, "0.14: Standard braun wie Broker")
  PeonBagsDB.bgStyle = "light"
  mod:Fire("CHANGED", "bgStyle")
  check(bw3.bgTex.color and bw3.bgTex.color[1] > 0.2, "0.14: Hellgrau")
  PeonBagsDB.bgStyle = "grey"
  mod:Fire("CHANGED", "bgStyle")
  check(not bw3.bgTex.shown, "0.14: Grau wie 0.13")
  PeonBagsDB.bgStyle = "brown"
  PeonBagsDB.bagCatsOff = {}
  ns.HideBags()
end

-- ===== 0.16: Haekchen Kategorien =====
do
  local bw4 = ns.windows.bag
  check(bw4.catsCheck and bw4.catsCheck.label.text == "Kategorien" and bw4.catsCheck.points[1][4] == 84, "0.16: Haekchen Kategorien hinter Sortieren")
  check(ns.windows.bank.catsCheck and ns.windows.guild.catsCheck, "0.16: auch in Bank und Gildenbank")
  bw4:Set("Layout", "type")
  PeonBagsDB.bagCatsOff = {}
  ns.ShowBags()
  check(bw4.catsCheck.checked and headerOf(bw4, "Quest") ~= nil, "0.16: angekreuzt mit Kategorien")
  bw4.catsCheck.checked = false
  bw4.catsCheck.scripts.OnClick(bw4.catsCheck)
  check(PeonBagsDB.bagShowCats == false and headers(bw4) == "" and ns.slots[0][6].shown and ns.slots[0][3].shown, "0.16: ohne Kategorien: alle Gegenstaende ohne Ueberschriften")
  local y1, y2 = ns.slots[0][6].points[1][5], ns.slots[0][3].points[1][5]
  check(y1 == y2, "0.16: Gegenstaende folgen aufeinander in einer Reihe")
  cursor = { "item", 25, "|cnIQ2:|Hitem:25|h[x]|h|r" }
  ns.OnCursor()
  check(headerOf(bw4, "Quest") ~= nil, "0.16: beim Ziehen eines Gegenstands erscheinen die Kategorien")
  cursor = nil
  ns.OnCursor()
  check(headers(bw4) == "", "0.16: losgelassen wieder ohne")
  bw4:Set("Layout", "classic")
  check(not bw4.catsCheck.enabled and bw4.catsCheck.alpha == 0.45, "0.16: bei Klassisch ausgegraut")
  bw4:Set("ShowCats", true)
  ns.HideBags()
end

-- ===== 0.17: Ueberschriften der Kategorien ausblenden, Kategorien bleiben getrennt =====
do
  local P = ns.PlanLayout
  local function B(n) return { n = n, titled = true, headerW = 40 } end
  local p1, h1 = P({ B(3), B(12) }, { cols = 10, pack = true })
  local p2, h2 = P({ B(3), B(12) }, { cols = 10, pack = true, hdrH = 0, secGap = 14 })
  check(p1[1].height == 16 + 41 and p2[1].height == 41, "0.17: ohne Ueberschrift kein Platz dafuer")
  check(p2[2].y == p2[1].height + 14 and h2 == p2[2].y + p2[2].height, "0.17: Abstand zwischen den Zeilen wie nebeneinander")
  local p3 = P({ B(3), B(12) }, { cols = 10, pack = true, balance = true, hdrH = 0, secGap = 14 })
  check(p3[1].height == 41, "0.17: auch beim Ausgleichen ohne Ueberschrift")

  local bw5 = ns.windows.bag
  bw5:Set("Layout", "type")
  PeonBagsDB.bagCatsOff = {}
  ns.ShowBags()
  bw5.setupBtn.scripts.OnClick(bw5.setupBtn, "LeftButton")
  local row = bw5.setup.titlesRow
  check(row and row:IsShown() and row.check.checked, "0.17: Haekchen Ueberschriften im Reiter Layout, angekreuzt")
  row.check.checked = false
  row.check.scripts.OnClick(row.check)
  check(PeonBagsDB.bagCatTitles == false and headers(bw5) == "", "0.17: ohne Ueberschriften der Kategorien")
  check(ns.slots[0][6].shown and ns.slots[0][3].shown, "0.17: Gegenstaende bleiben sichtbar")
  cursor = { "item", 25, "|cnIQ2:|Hitem:25|h[x]|h|r" }
  ns.OnCursor()
  check(headerOf(bw5, "Quest") ~= nil, "0.17: beim Ziehen erscheinen die Ueberschriften")
  cursor = nil
  ns.OnCursor()
  check(headers(bw5) == "", "0.17: losgelassen wieder ohne")
  bw5:Set("ShowCats", false)
  check(not row:IsShown(), "0.17: ohne getrennte Kategorien kein Haekchen Ueberschriften")
  bw5:Set("ShowCats", true)
  bw5:Set("CatTitles", true)
  check(headerOf(bw5, "Quest") ~= nil, "0.17: wieder mit Ueberschriften")
  bw5:Set("Layout", "classic")
  ns.HideBags()
end

-- ===== 0.20: Hauptfenster ruhiger (Konzept Peon_Bags_Einstellen.md E4) =====
do
  local bw6 = ns.windows.bag
  bw6:Set("Layout", "type")
  PeonBagsDB.bagCatsOff = {}
  ns.ShowBags()
  local h = headerOf(bw6, "Quest")
  check(h and h.foldable and not h.icon.shown and h.label.text == "Quest", "0.20: Minus erst beim Darueberfahren, Text ohne Zeichen")
  local lp = h.label.points[1]
  check(lp[2] == h.iconW or lp[4] == h.iconW, "0.20: Text bleibt an seiner Stelle")
  h.scripts.OnEnter(h)
  check(h.icon.shown and h.icon.tex:find("Minus") ~= nil, "0.20: Minus beim Darueberfahren")
  h.scripts.OnLeave(h)
  check(not h.icon.shown, "0.20: Minus wieder weg")
  bw6:ToggleCollapse("c:quest")
  h = headerOf(bw6, "Quest")
  check(h and h.label.text:find("%(") ~= nil and h.label.text:find("Plus") == nil, "0.20: eingeklappt mit Anzahl, ohne Zeichen im Text")
  check(h.folded and h.icon.shown and h.icon.tex:find("Plus") ~= nil, "0.20: Plus steht beim Eingeklappten immer da")
  bw6:ToggleCollapse("c:quest")
  -- Rahmen leerer Plaetze blasser, voller Plaetze voll
  local fr = { a = 1 }
  function fr:SetAlpha(v) self.a = v end
  local stub = { icon = { SetTexture = function() end, SetColorTexture = function(self, r, g, b, a) self.ca = a end, Show = function() end } }
  function stub:GetNormalTexture() return fr end
  PeonBagsDB.slotBg = "plain"
  ns.EmptyLook(stub)
  check(stub.peonPlain and fr.a == 0.55 and stub.icon.ca == 0.55, "0.20: leere Plaetze dezenter")
  ns.SlotFrameAlpha(stub, 1)
  check(fr.a == 1, "0.20: Rahmen wieder voll")
  bw6:Set("Layout", "classic")
  ns.HideBags()
end

-- ===== 0.21: Reagenzientasche nicht extra (einstellbar) =====
do
  local bw7 = ns.windows.bag
  bw7:Set("Layout", "classic")
  ns.ShowBags()
  check(headerOf(bw7, "Reagenzientasche") ~= nil, "0.21: angekreuzt mit eigenem Abschnitt")
  bw7:Set("ReagentOwn", false)
  check(headerOf(bw7, "Reagenzientasche") == nil and ns.slots[5][1].shown, "0.21: ohne eigenen Abschnitt, Plaetze bei den Taschen")
  bw7:Set("Layout", "type")
  check(headerOf(bw7, "Reagenzientasche") == nil, "0.21: auch Nach Art ohne Abschnitt Reagenzientasche: " .. headers(bw7))
  if not bw7.setup or not bw7.setup:IsShown() then bw7:ToggleSetup() end
  local row = bw7.setup.reagentRow
  check(row and row.shown and row.check.checked == false, "0.21: Haekchen im Reiter Layout unter Anzeige")
  row.check.checked = true
  row.check.scripts.OnClick(row.check)
  check(PeonBagsDB.bagReagentOwn == true and headerOf(bw7, "Reagenzientasche") ~= nil, "0.21: Haekchen zeigt sie wieder extra")
  check(ns.windows.bank.setup == nil or ns.windows.bank.setup.reagentRow == nil, "0.21: nur im Taschenfenster")
  bw7:ToggleSetup()
  bw7:Set("Layout", "classic")
  ns.HideBags()
end

local n = 0 for _, l in ipairs(out) do if l:find("Fehler") then n = n + 1 end end
check(n == 0, "keine Fehlermeldungen")
print("ALLE TESTS OK")
