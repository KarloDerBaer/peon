-- Stub-Test fuer Peon + Peon_Tribute: nachgestellter NPC mit einer wiederholbaren Quest
-- (Gespraech, Gruss, Abgabe, Belohnung), Merken, Serie mit Stopp-Regeln, Taste, Schublade am NPC-Fenster.
-- Ausfuehren aus dem AddOns-Ordner (siehe tests/README.md).
local out = {}
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t+1] = tostring((select(i, ...))) end out[#out+1] = table.concat(t, " "); io.write("  > ", out[#out], "\n") end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function GetLocale() return os.getenv("LOC") or "deDE" end
function GetTime() return 1 end
date = os.date
function InCombatLockdown() return false end
function UnitAffectingCombat() return false end
SlashCmdList = {}
-- Metadaten (Version, Titel) direkt aus der TOC-Datei lesen, damit der Test immer die echte Version zeigt
local function TocMeta(dir) local m = {} local f = io.open(dir .. "/" .. dir .. ".toc") if f then for l in f:lines() do local k, v = l:match("^##%s*([%w%-]+):%s*(.-)%s*$") if k then m[k] = v end end f:close() end return m end
local meta = { Peon = TocMeta("Peon"), Peon_Tribute = TocMeta("Peon_Tribute") }
C_AddOns = { GetAddOnMetadata = function(a, f) return meta[a] and meta[a][f] end,
  IsAddOnLoaded = function() return true end, GetNumAddOns = function() return 2 end,
  GetAddOnInfo = function(i) return ({ "Peon", "Peon_Tribute" })[i] end }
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
  function m.SetText(s, t) s.text = t end
  function m.SetChecked(s, v) s.checked = v end
  function m.GetChecked(s) return s.checked end
  function m.SetValue(s, v) s.value = v; if s.scripts.OnValueChanged then s.scripts.OnValueChanged(s, v) end end
  function m.IsShown(s) return s.shown end
  function m.Show(s) s.shown = true end
  function m.Hide(s) s.shown = false end
  function m.SetAlpha(s, a) s.alpha = a end
  function m.SetColorTexture(s, ...) s.color = { ... } end
  function m.SetStatusBarColor(s, ...) s.color = { ... } end
  function m.SetPoint(s, ...) s.points[#s.points+1] = { ... } end
  function m.ClearAllPoints(s) s.points = {} end
  function m.RegisterEvent(s, e) s.events[e] = true end
  function m.RegisterUnitEvent(s, e) s.unitev[e] = true end
  function m.UnregisterAllEvents(s) s.events = {}; s.unitev = {} end
  function m.GetThumbTexture() return true end
  function m.CreateFontString() return W() end
  function m.CreateTexture() return W() end
  function m.CreateMaskTexture() return W() end
  function m.GetStatusBarTexture() return W() end
  return setmetatable(o, { __index = function(_, k) if m[k] then return m[k] end if type(k) == "string" and k:match("^%u") and k ~= "Low" and k ~= "High" and k ~= "Text" then return function() end end end })
end
function CreateFrame(kind) local f = W(); f.kind = kind; allFrames[#allFrames+1] = f; return f end
local cats = {}
Settings = { RegisterCanvasLayoutCategory = function(p, n) local c = { name = n, subs = {}, GetID = function() return n end } cats[n] = c return c end,
  RegisterCanvasLayoutSubcategory = function(par, p, n) table.insert(par.subs, n) return { GetID = function() return par.name .. "/" .. n end } end,
  RegisterAddOnCategory = function(c) c.registered = true end,
  OpenToCategory = function(id) print("OPEN " .. id) end }
-- Farbwaehler (neue API)
local pickerInfo
ColorPickerFrame = { SetupColorPickerAndShow = function(self, info) pickerInfo = info end,
  GetColorRGB = function() return 0.1, 0.2, 0.3 end, GetColorAlpha = function() return 0.5 end }
local CLASS = "WARRIOR"
function UnitClass() return "x", CLASS end
function UnitPowerMax() return 5 end
local timers = 0
local pending = {}
C_Timer = { After = function(_, fn) timers = timers + 1; pending[#pending + 1] = fn end }
local function runTimers(n) local p = pending; pending = {} for i, fn in ipairs(p) do if n and i > n then pending[#pending + 1] = fn else fn() end end end
local function fire(e, ...) for _, f in ipairs(allFrames) do if f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f, e, ...) end end end
local function load(dir, addon) local ns = {} for l in io.lines(dir .. "/" .. dir .. ".toc") do if l:match("%.lua$") then assert(loadfile(dir .. "/" .. l))(addon, ns) end end return ns end
local function check(c, m) if not c then error("FEHLER: " .. m, 2) end print("ok  " .. m) end

-- ===== Ab hier modulspezifisch =====

-- ===== Nachgestellter NPC =====
local QID, ITEM = 90001, 211000
local bag = { [ITEM] = 5 }                 -- 5 Kisten in den Taschen
local NEED = 1
local freeSlots = 10
local shift = false
local choicesN = 0
local npcOpen = true                       -- Fenster oeffnet sich nach der Abgabe wieder (wie bei vielen NPC)
local calls = {}
local function call(n) calls[#calls + 1] = n end
function IsShiftKeyDown() return shift end
function UnitName() return "Marcy" end
C_Item = { GetItemCount = function(id) return bag[id] or 0 end }
C_Container = { GetContainerNumFreeSlots = function(b) if b == 0 then return freeSlots, 0 end return 0, 0 end }
FACTION_STANDING_INCREASED = "Euer Ruf bei der Fraktion %s hat sich um %d verbessert."
local cur = 0       -- Quest im Questfenster
local state14 = false
GossipFrame = CreateFrame("Frame"); QuestFrame = CreateFrame("Frame")
GossipFrame.shown = false; QuestFrame.shown = false
local function show(s)
  GossipFrame.shown = (s == "gossip"); QuestFrame.shown = (s == "progress" or s == "complete")
end
local otherQuest = { questID = 123, title = "Fremde Quest", isComplete = true }
C_GossipInfo = {
  GetActiveQuests = function()
    local t = { otherQuest }
    t[#t + 1] = { questID = QID, title = "Kiste abgeben", isComplete = (bag[ITEM] or 0) >= NEED }
    return t
  end,
  SelectActiveQuest = function(id)
    call("select" .. id)
    show("progress"); cur = id
    fire("QUEST_PROGRESS")
    fire("GOSSIP_CLOSED")          -- kommt im Spiel womoeglich erst nach QUEST_PROGRESS
  end,
}
function GetQuestID() return cur end
function GetTitleText() return cur == QID and "Kiste abgeben" or "Fremde Quest" end
function GetNumQuestItems() return 1 end
function GetQuestItemInfo() return "Versiegelte Kiste", 1, NEED end
function GetQuestItemLink() return "|cffffffff|Hitem:" .. ITEM .. "::::|h[Versiegelte Kiste]|h|r" end
function IsQuestCompletable() return (bag[ITEM] or 0) >= NEED end
function CompleteQuest() call("complete"); show("complete"); fire("QUEST_COMPLETE") end
function GetNumQuestChoices() return choicesN end
function GetNumQuestRewards() return 0 end
function GetQuestReward(c)
  call("reward" .. c)
  bag[ITEM] = bag[ITEM] - NEED
  show(nil); cur = 0
  fire("QUEST_FINISHED")
  fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Euer Ruf bei der Fraktion Azeroth Commerce Authority hat sich um 250 verbessert.")
  if npcOpen then show("gossip"); fire("GOSSIP_SHOW") end
end
local function talk() show("gossip"); fire("GOSSIP_SHOW") end
local function close() show(nil); fire("GOSSIP_CLOSED"); fire("QUEST_FINISHED") end
local function count(prefix) local n = 0 for _, c in ipairs(calls) do if c:sub(1, #prefix) == prefix then n = n + 1 end end return n end
local function lastOut(pat) for i = #out, 1, -1 do if out[i]:find(pat, 1, true) then return out[i] end end end

load("Peon", "Peon")
fire("ADDON_LOADED", "Peon")
PeonTributeDB = { collapsed = false }   -- gespeichert von 0.2.0
local ns = load("Peon_Tribute", "Peon_Tribute")
fire("ADDON_LOADED", "Peon_Tribute")
local mod = ns.mod
check(mod.initialized and mod.page, "Modul + Optionsseite")
check(PeonTributeDB.enabled == true and PeonTributeDB.auto == false, "Standardwerte")
check(PeonTributeDB.collapsed == nil and PeonTributeDB.open == false, "alter Wert collapsed weg, Schublade startet eingefahren")
PeonTributeDB.open = true   -- fuer die Abschnitte 1 bis 13 ausgefahren
fire("PLAYER_LOGIN")
check(cats.Peon and cats.Peon.subs[1] == "Tribute", "Seite unter Peon > Tribute")

-- 1. Unbekannte Quest: nichts anfassen
talk()
check(ns.ctx == "gossip", "Gespraech erkannt")
check(ns.Current() == nil, "ohne gemerkte Quest keine aktuelle Quest im Gespraech")
check(ns.Start() == true and #calls == 0, "Runde ohne gemerkte Quest waehlt nichts")
check(not ns.IsRunning(), "Runde sofort beendet (nichts abzugeben)")
check(ns.PanelFrame() == nil or not ns.PanelFrame().shown, "kein Feld ohne gemerkte Quest im Gespraech")

-- 2. Von Hand bis zur Abgabe, dann Merken
C_GossipInfo.SelectActiveQuest(QID)
check(ns.ctx == "progress", "GOSSIP_CLOSED nach QUEST_PROGRESS laesst das Questfenster stehen")
local box = ns.PanelFrame()  -- Schublade
check(box and box.shown and box.mark.text == "Merken" and not box.all.shown, "Feld zeigt nur Merken")
check(ns.Remember() == true, "Merken")
local q = PeonTributeDB.quests[QID]
check(q and q.title == "Kiste abgeben" and q.npc == "Marcy", "Quest mit Titel und NPC gespeichert")
check(q.items[1] and q.items[1].id == ITEM and q.items[1].need == 1, "verlangte Ware gelesen")
check(ns.Possible(QID) == 5, "moeglich 5 Abgaben")
check(box.mark.text == "Vergessen" and box.all.shown and box.all.text == "Alle abgeben (5)", "Feld nach Merken")
close()
check(not box.shown, "Feld verschwindet mit dem Fenster")

-- 3. Fremde Quest im Questfenster wird nie angefasst
show("progress"); cur = 123; fire("QUEST_PROGRESS")
calls = {}
check(ns.Step(true) == false and #calls == 0, "fremde Quest: kein Schritt")
close()

-- 4. Runde: alle 5 Kisten abgeben
calls = {}
talk()
check(box.shown and box.title.text == "Kiste abgeben", "Feld im Gespraech zeigt gemerkte Quest")
ns.Start()
check(count("reward") == 5 and bag[ITEM] == 0, "5 Abgaben in einer Runde")
check(count("select123") == 0, "fremde Quest im Gespraech nicht gewaehlt")
check(not ns.IsRunning(), "Runde endet, wenn die Ware alle ist")
local sum = lastOut("Tribute|r: 5 Abgaben")
check(sum and sum:find("+1250 Ruf bei Azeroth Commerce Authority", 1, true) and not sum:find("Halt"), "Zusammenfassung mit Ruf, Ware alle ist kein Halt")
check(PeonTributeDB.quests[QID].n == 5 and PeonTributeDB.quests[QID].faction == "Azeroth Commerce Authority", "Zaehler und Fraktion gemerkt")
close()

-- 5. Shift haelt an
bag[ITEM] = 4; calls = {}
talk()
local origReward = GetQuestReward
GetQuestReward = function(c) shift = true; origReward(c) end
ns.Start()
check(count("reward") == 1 and not ns.IsRunning(), "Shift haelt nach der laufenden Abgabe an")
check(lastOut("Halt: Shift"), "Grund Shift im Chat")
GetQuestReward = origReward; shift = false
close()

-- 6. Taschen voll bei Belohnung mit Gegenstand
calls = {}; freeSlots = 0
local origRewards = GetNumQuestRewards
GetNumQuestRewards = function() return 1 end
talk(); ns.Start()
check(count("reward") == 0 and lastOut("Taschen voll"), "Taschen voll: keine Abgabe")
GetNumQuestRewards = origRewards; freeSlots = 10
close()

-- 7. Mehrere Belohnungen ohne feste Wahl
calls = {}; choicesN = 2
talk(); ns.Start()
check(count("reward") == 0 and lastOut("Belohnung w"), "mehrere Belohnungen: Halt")
close()
PeonTributeDB.quests[QID].choice = 2
calls = {}
talk(); ns.Start()
check(count("reward2") == 3, "feste Wahl 2 wird genommen")
choicesN = 0; PeonTributeDB.quests[QID].choice = nil
close()

-- 8. NPC oeffnet das Fenster nicht wieder: Runde endet nach kurzer Wartezeit
bag[ITEM] = 3; npcOpen = false; calls = {}
talk(); ns.Start()
check(count("reward") == 1 and ns.IsRunning(), "nach Abgabe wartet die Runde")
runTimers()
check(not ns.IsRunning() and lastOut("Tribute|r: 1 Abgabe,"), "Runde endet, wenn das Fenster zu bleibt")

-- 9. Taste: ohne Runde genau ein Schritt
calls = {}
talk()
PeonTribute_Step()
check(#calls == 1 and calls[1] == "select" .. QID, "Taste: Schritt 1 waehlt die Quest")
PeonTribute_Step()
check(calls[2] == "complete", "Taste: Schritt 2 gibt ab")
PeonTribute_Step()
check(calls[3] == "reward0", "Taste: Schritt 3 nimmt die Belohnung")
check(not ns.IsRunning(), "Taste startet keine Runde")
PeonTribute_Step()
check(lastOut("Sprich zuerst den NPC an"), "Taste ohne NPC: Hinweis")
npcOpen = true

-- 10. Automatisch beim Ansprechen
bag[ITEM] = 2; calls = {}
PeonTributeDB.auto = true
talk()
check(count("reward") == 2, "automatisch beim Ansprechen")
close()
bag[ITEM] = 2; calls = {}
shift = true; talk(); shift = false
check(#calls == 0, "Shift beim Ansprechen verhindert den Start")
close()
PeonTributeDB.auto = false

-- 11. Kampf haelt an
calls = {}
talk()
local origSel = C_GossipInfo.SelectActiveQuest
C_GossipInfo.SelectActiveQuest = function(id) call("select" .. id); fire("PLAYER_REGEN_DISABLED") end
ns.Start()
check(not ns.IsRunning() and lastOut("Halt: Kampf"), "Kampf beendet die Runde")
C_GossipInfo.SelectActiveQuest = origSel
fire("PLAYER_REGEN_ENABLED")
close()

-- 12. Liste, Vergessen, Reset behaelt Quests
SlashCmdList.PEON_TRIBUTE("liste")
check(lastOut("Kiste abgeben (ID 90001, Marcy)"), "/tribute liste")
mod:ResetDefaults()
check(PeonTributeDB.quests[QID] ~= nil, "Standardwerte behalten die gemerkten Quests")
SlashCmdList.PEON_TRIBUTE("vergessen 90001")
check(PeonTributeDB.quests[QID] == nil and lastOut("Vergessen: Kiste abgeben"), "/tribute vergessen")
SlashCmdList.PEON("tribute")
check(out[#out] == "OPEN Peon/Tribute", "/peon tribute oeffnet Seite")

-- 13. Ausgeschaltet: nichts
PeonTributeDB.quests[QID] = { title = "Kiste abgeben", items = { { id = ITEM, need = 1 } }, n = 0 }
PeonTributeDB.enabled = false; bag[ITEM] = 2; calls = {}
talk(); ns.Start(); PeonTribute_Step()
check(#calls == 0, "ausgeschaltet: nichts")

-- 14. Wie bei Marcy Baker: Gruss mit verfuegbarer Quest (blaues "!"), Fenster schliesst nach jeder Abgabe
PeonTributeDB.enabled = true; npcOpen = false; calls = {}; bag[ITEM] = 4
pending = {}   -- alte Zeitgeber aus den Abschnitten davor verwerfen
PeonTributeDB.open = false
local overrides = {}
function GetBindingKey(name) if name == "PEON_TRIBUTE_STEP" then return "F" end end
function GetBindingText(k) return k end
function SetOverrideBinding(owner, prio, key, cmd) overrides[key] = cmd end
function ClearOverrideBindings() overrides = {} end
function GetNumActiveQuests() return 0 end
function GetNumAvailableQuests() return (state14 and 1) or 0 end
function GetAvailableQuestInfo(i) return false, 0, true, false, QID end
function GetAvailableTitle(i) return "Eine ganz große Kiste" end
function SelectAvailableQuest(i) call("avail" .. i); QuestFrame.shown = true; cur = QID; fire("QUEST_PROGRESS") end
function GetActiveTitle() return nil end
function GetQuestID() return cur end
function GetTitleText() return cur == QID and "Eine ganz große Kiste" or "?" end
local function greet() state14 = true; GossipFrame.shown = false; QuestFrame.shown = true; cur = 0; fire("QUEST_GREETING") end
greet()
check(ns.ctx == "greeting", "Gruss erkannt")
local cur14 = ns.Current()
check(cur14 and cur14.id == QID and cur14.known, "verfuegbare gemerkte Quest im Gruss gefunden")
local drawer, tab = ns.PanelFrame()
check(not drawer.shown and tab.shown, "Standard: Schublade eingefahren, nur das Logo")
ns.ToggleDrawer()
check(drawer.shown and tab.shown and drawer.all.text == "Alle abgeben (4)", "Schublade mit Logo im Gruss")
ns.Start()
check(count("avail1") == 1 and count("reward") == 1, "erste Abgabe ueber die verfuegbare Quest")
check(ns.IsRunning() and ns.ctx == nil, "Serie laeuft weiter, obwohl das Fenster zu ist")
check(not drawer.shown and not tab.shown, "Schublade weg, solange kein Fenster offen ist")
runTimers(1)   -- erst nach kurzer Zeit gilt das Fenster als geschlossen (Wartezeit der Serie bleibt offen)
check(overrides.F == "INTERACTTARGET", "Tribute-Taste spricht jetzt das Ziel an")
check(lastOut("Nächste Abgabe: Marcy erneut ansprechen oder F drücken"), "Hinweis auf das naechste Ansprechen")
check(ns.IsRunning(), "Serie wartet")
greet()
check(count("reward") == 2 and overrides.F == nil, "erneut ansprechen: naechste Abgabe von selbst, Taste wieder normal")
greet()
check(count("reward") == 3, "dritte Abgabe")
-- anderer NPC beendet die Serie still
local oldName = UnitName
UnitName = function() return "Tamelyn" end
greet()
check(not ns.IsRunning() and count("reward") == 3, "anderer NPC: Serie endet, nichts abgegeben")
check(lastOut("Tribute|r: 3 Abgaben, +750 Ruf"), "Zusammenfassung beim Wechsel des NPC")
UnitName = oldName
close()
-- Serie endet nach Wartezeit ohne Ansprechen
calls = {}
greet(); ns.Start()
check(count("reward") == 1 and ns.IsRunning(), "neue Serie, eine Abgabe")
runTimers()
check(not ns.IsRunning() and lastOut("Tribute|r: 1 Abgabe,") and overrides.F == nil, "Serie endet nach der Wartezeit, Taste wieder normal")
-- Ware alle nach erneutem Ansprechen
bag[ITEM] = 1; calls = {}
greet(); ns.Start()
check(count("reward") == 1, "letzte Kiste")
greet()
check(not ns.IsRunning() and lastOut("Tribute|r: 1 Abgabe,"), "Ware alle: Serie endet beim naechsten Ansprechen")
-- QUEST_DETAIL einer gemerkten Quest wird angenommen, fremde nicht
bag[ITEM] = 2; calls = {}
function AcceptQuest() call("accept") end
greet(); ns.Start()
QuestFrame.shown = true; cur = QID; fire("QUEST_DETAIL")
check(count("accept") == 1, "Angebot einer gemerkten Quest wird angenommen")
ns.Stop("user")
cur = 123; fire("QUEST_DETAIL")
check(count("accept") == 1, "fremdes Angebot bleibt unberuehrt")
close()
-- Schublade einfahren: nur noch das Logo
bag[ITEM] = 2
greet()
ns.ToggleDrawer()
check(PeonTributeDB.open == false and not drawer.shown and tab.shown, "eingefahren: nur das Logo")
tab.scripts.OnMouseUp(tab)
check(PeonTributeDB.open == true and drawer.shown, "Klick auf das Logo faehrt aus")
mod:ResetDefaults()
check(PeonTributeDB.open == true, "Standardwerte behalten den Zustand der Schublade")
close()
state14 = false

-- 15. T3 und T4: Ruf und Waehrung in der Schublade, Rufgrenze, feste Belohnung, Liste in den Einstellungen
local FAC = "Azeroth Commerce Authority"
local repSt = { id = 2600, reaction = 5, low = 3000, high = 9000, cur = 8800 }
C_Reputation = {
  GetNumFactions = function() return 2 end,
  GetFactionDataByIndex = function(i) if i == 1 then return { name = "Allianz", isHeader = true } end return { name = FAC, factionID = repSt.id } end,
  GetFactionDataByID = function(id)
    if id ~= repSt.id then return nil end
    return { name = FAC, factionID = id, reaction = repSt.reaction, currentReactionThreshold = repSt.low,
             nextReactionThreshold = repSt.high, currentStanding = repSt.cur }
  end,
}
local favor = 40
C_CurrencyInfo = { GetCurrencyInfo = function(id) if id == 3001 then return { quantity = favor } end end }
function GetNumRewardCurrencies() return 1 end
function GetQuestCurrencyInfo() return "Merchant's Favor", 123, 5 end
function GetQuestCurrencyID() return 3001 end
local baseReward = GetQuestReward
GetQuestReward = function(c)
  favor = favor + 5
  repSt.cur = repSt.cur + 250
  if repSt.cur >= repSt.high then repSt.reaction, repSt.low, repSt.high = repSt.reaction + 1, repSt.high, repSt.high + 12000 end
  baseReward(c)
end
npcOpen = true; bag[ITEM] = 5; calls = {}; pending = {}
PeonTributeDB.quests[QID] = { title = "Kiste abgeben", npc = "Marcy", items = { { id = ITEM, need = 1, name = "Versiegelte Kiste" } }, n = 0 }
talk()
check(drawer.shown and drawer.info.text == "Möglich: 5", "Schublade: ohne bekannte Fraktion nur die moeglichen Abgaben")
check(drawer.h == 102, "Schublade mit einer Zeile so hoch wie bisher")
PeonTributeDB.repLimit[FAC] = 6
ns.Start()
local q15 = PeonTributeDB.quests[QID]
check(count("reward") == 1 and not ns.IsRunning(), "Rufgrenze Wohlwollend: Serie haelt nach dem Aufstieg an")
check(q15.faction == FAC and q15.factionID == 2600, "Fraktion und ID gelernt")
check(q15.rewards and q15.rewards[1].name == "Merchant's Favor" and q15.rewards[1].amount == 5, "Waehrung als Belohnung gelernt")
local sum15 = lastOut("Tribute|r: 1 Abgabe")
check(sum15 and sum15:find("+5 Merchant's Favor", 1, true) and sum15:find("Halt: Rufgrenze erreicht", 1, true), "Zusammenfassung mit Waehrung und Halt an der Rufgrenze")
talk()   -- im nachgestellten NPC schliesst das alte Gespraech erst nach dem neuen Gruss
check(drawer.info.text:find("Ruf: Wohlwollend 50/12000", 1, true) and drawer.info.text:find("(Grenze)", 1, true), "Schublade zeigt Ruf mit Grenze")
check(drawer.info.text:find("Lohn: |T123:12:12:0:0|t 45 (+5 je Abgabe)", 1, true), "Schublade zeigt Waehrung")
check(drawer.h == 130, "Schublade waechst mit den Zeilen")
local tip = ns.DrawerTip()
check(tip[2] == FAC .. ": Wohlwollend" and tip[3] == "Noch 11950 bis Respektvoll" and tip[4] == "Hält an bei Wohlwollend", "Tooltip mit Fraktion, Rest und Grenze")
calls = {}
ns.Start()
check(count("reward") == 0 and lastOut("Halt: Rufgrenze erreicht"), "an der Grenze keine weitere Abgabe")
close()

-- Einstellungen: Liste, Rufgrenze, feste Belohnung
local ctl = ns.optionsCtl
ctl.select(QID)
check(#ctl.list.data == 1 and ctl.list.data[1].title == "Kiste abgeben" and ctl.list.data[1].n == 1, "Liste der gemerkten Quests")
check(ctl.list:GetSelected() == ctl.list.data[1], "gewaehlte Quest markiert")
ctl.limit.Select(7)
check(PeonTributeDB.repLimit[FAC] == 7, "Rufgrenze in den Einstellungen geaendert")
-- mehrere Belohnungen: Namen lernen, dann fest einstellen
choicesN = 2; calls = {}
talk(); ns.Start()
check(count("reward") == 0 and lastOut("Halt: Belohnung w"), "mehrere Belohnungen ohne Wahl: Halt")
check(q15.choices and #q15.choices == 2 and q15.choices[1] == "Versiegelte Kiste", "Belohnungen zur Wahl gelernt")
close()
ctl.select(QID)
ctl.choice.Select(2)
check(q15.choice == 2, "feste Belohnung in den Einstellungen gewaehlt")
calls = {}
talk(); ns.Start()
check(count("reward2") == 4 and bag[ITEM] == 0, "mit fester Wahl alle Abgaben bis zur Grenze Respektvoll")
check(lastOut("+4 Versiegelte Kiste") and lastOut("+20 Merchant's Favor"), "Zusammenfassung mit gewaehlter Belohnung")
close()
ctl.choice.Select(0)
check(q15.choice == nil, "feste Belohnung wieder aus")
choicesN = 0
mod:ResetDefaults()
check(PeonTributeDB.repLimit[FAC] == 7, "Standardwerte behalten die Rufgrenzen")
ctl.select(QID)
ctl.forget.button.scripts.OnClick(ctl.forget.button)
check(PeonTributeDB.quests[QID] == nil and #ctl.list.data == 0, "Vergessen in den Einstellungen")
GetQuestReward = baseReward

local n = 0 for _, l in ipairs(out) do if l:find("Fehler") then n = n + 1 end end
check(n == 0, "keine Fehlermeldungen")
print("ALLE TESTS OK")
