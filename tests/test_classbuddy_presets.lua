-- Stub-Test fuer Peon_ClassBuddy: Presets (ab 0.7.0) als Priester (andere Klasse): Leisten lesen und schreiben,
-- laufendes Speichern, gemeinsame Leisten, Wechsel der Talentgruppe, Kampfpause, Wechsel ueber Blizzard, Fenster, Optionen.
-- Ausfuehren aus dem AddOns-Ordner (siehe tests/README.md). Der Nachbau der Spielumgebung stammt aus test_classbuddy.lua.
local out = {}
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t+1] = tostring((select(i, ...))) end out[#out+1] = table.concat(t, " "); io.write("  > ", out[#out], "\n") end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function GetLocale() return os.getenv("LOC") or "deDE" end
function GetTime() return 1 end
function GetBuildInfo() return "1.60.1", "70938" end
date = os.date
time = os.time
local combat = false
function InCombatLockdown() return combat end
function UnitAffectingCombat() return combat end
SlashCmdList = {}
local function TocMeta(dir) local m = {} local f = io.open(dir .. "/" .. dir .. ".toc") if f then for l in f:lines() do local k, v = l:match("^##%s*([%w%-]+):%s*(.-)%s*$") if k then m[k] = v end end f:close() end return m end
local meta = { Peon = TocMeta("Peon"), Peon_ClassBuddy = TocMeta("Peon_ClassBuddy") }
C_AddOns = { GetAddOnMetadata = function(a, f) return meta[a] and meta[a][f] end,
  IsAddOnLoaded = function(a) return a == "Peon" or a == "Peon_ClassBuddy" end, GetNumAddOns = function() return 2 end,
  GetAddOnInfo = function(i) return ({ "Peon", "Peon_ClassBuddy" })[i] end }
Enum = { PowerType = { ComboPoints = 4 } }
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
  function m.GetScript(s, n) return s.scripts[n] end
  function m.HookScript(s, n, f) s.scripts[n] = f end
  function m.SetText(s, t) s.text = t end
  function m.GetText(s) return s.text end
  function m.SetChecked(s, v) s.checked = v end
  function m.GetChecked(s) return s.checked end
  function m.SetValue(s, v) s.value = v; if s.scripts.OnValueChanged then s.scripts.OnValueChanged(s, v) end end
  function m.IsShown(s) return s.shown end
  function m.Show(s) s.shown = true end
  function m.Hide(s) s.shown = false end
  function m.SetShown(s, v) s.shown = v and true or false end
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
  function m.Click(s) if s.scripts.OnClick then s.scripts.OnClick(s, "LeftButton") end end
  return setmetatable(o, { __index = function(_, k) if m[k] then return m[k] end if type(k) == "string" and k:match("^%u") and k ~= "Low" and k ~= "High" and k ~= "Text" then return function() end end end })
end
function CreateFrame(kind, name) local f = W(); f.kind = kind; f.name = name; allFrames[#allFrames+1] = f; if name then _G[name] = f end; return f end
UIParent = W()
local cats = {}
Settings = { RegisterCanvasLayoutCategory = function(p, n) local c = { name = n, subs = {}, GetID = function() return n end } cats[n] = c return c end,
  RegisterCanvasLayoutSubcategory = function(par, p, n) table.insert(par.subs, n) return { GetID = function() return par.name .. "/" .. n end } end,
  RegisterAddOnCategory = function(c) c.registered = true end,
  OpenToCategory = function(id) print("OPEN " .. id) end }
ColorPickerFrame = { SetupColorPickerAndShow = function() end, GetColorRGB = function() return 0.1, 0.2, 0.3 end, GetColorAlpha = function() return 0.5 end }
local CLASS = "PRIEST"
function UnitClass() return "x", CLASS end
function UnitPowerMax() return 5 end
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers+1] = fn end, NewTicker = function() end }

-- Taschen: bags[bag] = { family = n, slots = { [slot] = itemID }, locked = { [slot] = true } }, je 4 Plaetze
local SHARD = 6265
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5   -- wie in Forever: Taschen 0 bis 5
local bags = {}
local cursor
local deleteAllowed = true
local deleted = 0
local targeting = false
C_Container = {
  GetContainerNumSlots = function(b) return bags[b] and 4 or 0 end,
  GetContainerNumFreeSlots = function(b)
    if not bags[b] then return 0, 0 end
    local free = 0 for s = 1, 4 do if not bags[b].slots[s] then free = free + 1 end end
    return free, bags[b].family or 0
  end,
  GetContainerItemID = function(b, s) return bags[b] and bags[b].slots[s] or nil end,
  GetContainerItemInfo = function(b, s) local id = bags[b] and bags[b].slots[s]; if not id then return nil end
    return { itemID = id, isLocked = (bags[b].locked and bags[b].locked[s]) or false } end,
  PickupContainerItem = function(b, s)
    local id = bags[b] and bags[b].slots[s]
    if not id then return end
    cursor = { b, s, id }
    bags[b].slots[s] = nil
  end,
}
function GetCursorInfo() if cursor then return "item", cursor[3] end end
function CursorHasItem() return cursor ~= nil end
function ClearCursor() if cursor then bags[cursor[1]].slots[cursor[2]] = cursor[3]; cursor = nil end end
function DeleteCursorItem() if deleteAllowed and cursor then deleted = deleted + 1; cursor = nil end end
function SpellIsTargeting() return targeting end
local hooks = {}
function hooksecurefunc(name, fn) if type(name) ~= "string" then return end local orig = _G[name]; _G[name] = function(...) local r = orig(...); fn(...); return r end; hooks[name] = true end
function UseAction() end
local macros, pickedMacro = {}, nil
function GetMacroIndexByName(n) for i, m in ipairs(macros) do if m.name == n then return i end end return 0 end
function CreateMacro(n, icon, body, perChar) macros[#macros+1] = { name = n, body = body, perChar = perChar } return #macros end
function PickupMacro(i) pickedMacro = i end

-- ===== Aktionsleisten, Zauber, Sets, Talentgruppen =====
local actions = {}            -- [feld] = { typ, id }
local cur                     -- Mauszeiger { typ, id }
local known = { [100] = true, [200] = true, [300] = true, [400] = true, [777] = true, [900] = true }
macros = { { name = "Heilen" }, { name = "Angriff" } }
function GetActionInfo(s) local a = actions[s] if a then return a[1], a[2] end end
function GetActionText(s) local a = actions[s] if a and a[1] == "macro" then return macros[a[2]] and macros[a[2]].name end end
function GetMacroIndexByName(n) for i, m in ipairs(macros) do if m.name == n then return i end end return 0 end
function GetCursorInfo() if cur then return cur[1], cur[2] end end
function ClearCursor() cur = nil end
function PickupMacro(i) if macros[i] then cur = { "macro", i } end end
function PlaceAction(s) local old = actions[s]; actions[s] = cur; cur = old end
function PickupAction(s) cur = actions[s]; actions[s] = nil end
C_Spell = { PickupSpell = function(id) if known[id] then cur = { "spell", id } end end, GetSpellName = function(id) return "Zauber" .. id end }
C_Item = { PickupItem = function(id) cur = { "item", id } end, GetItemNameByID = function(id) return "Ding" .. id end }
local sets = { { id = 1, name = "Combat", eq = true }, { id = 2, name = "Solo", eq = false } }
local used = {}
C_EquipmentSet = {
  GetEquipmentSetIDs = function() local t = {} for _, s in ipairs(sets) do t[#t+1] = s.id end return t end,
  GetEquipmentSetInfo = function(id) for _, s in ipairs(sets) do if s.id == id then return s.name, 0, s.id, s.eq end end end,
  GetEquipmentSetID = function(n) for _, s in ipairs(sets) do if s.name == n then return s.id end end end,
  UseEquipmentSet = function(id) used[#used+1] = id for _, s in ipairs(sets) do s.eq = (s.id == id) end return true end,
  PickupEquipmentSet = function(id) for _, s in ipairs(sets) do if s.id == id then cur = { "equipmentset", s.name } end end end,
}
local group, groups, setCalls = 1, 2, {}
function GetNumSpecGroups() return groups end
C_SpecializationInfo = { GetActiveSpecGroup = function() return group end, GetCombatConfigIDForSpecGroup = function(g) return g end,
  SetActiveSpecGroup = function(g) setCalls[#setCalls+1] = g end }
C_Traits = { GetConfigInfo = function(id) return { name = id == 1 and "Heilig" or "" } end }
function UnitIsDeadOrGhost() return false end
-- Zeitgeber mit Dauer merken: runTimers loest nur kurze aus (unter 10 Sek.), die Zeitgrenze von 15 Sek. nur auf Wunsch
local slow = {}
C_Timer.After = function(d, fn) if d >= 10 then slow[#slow+1] = fn else timers[#timers+1] = fn end end
local function runTimers() local n = 0 while #timers > 0 and n < 50 do local list = timers; timers = {}; for _, f in ipairs(list) do f() end n = n + 1 end end
local function runSlow() local list = slow; slow = {}; for _, f in ipairs(list) do f() end end

local function fire(e, ...) for _, f in ipairs(allFrames) do if f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f, e, ...) end end end
local function load(dir, addon) local ns = {} for l in io.lines(dir .. "/" .. dir .. ".toc") do if l:match("%.lua$") then assert(loadfile(dir .. "/" .. l))(addon, ns) end end return ns end
local function check(c, m) if not c then error("FEHLER: " .. m, 2) end print("ok  " .. m) end
local function lastMsg() for i = #out, 1, -1 do if not out[i]:match("^ok  ") then return out[i] end end return "" end
local function id(s) return actions[s] and actions[s][2] end

-- ===== Laden =====
load("Peon", "Peon")
fire("ADDON_LOADED", "Peon")
local ns = load("Peon_ClassBuddy", "Peon_ClassBuddy")
fire("ADDON_LOADED", "Peon_ClassBuddy")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
runTimers()
local mod, P = ns.mod, ns.Presets
check(mod.char == PeonClassBuddyCharDB and type(PeonClassBuddyCharDB) == "table", "Daten je Charakter in PeonClassBuddyCharDB")
check(PeonClassBuddyDB.presetOn and PeonClassBuddyDB.presetFollow and PeonClassBuddyDB.presetMsg, "Einstellungen ab Werk an")
check(P._State().ready, "laufendes Speichern bereit nach dem Betreten der Welt")
check(mod.page and mod.page.tabList == nil, "Priester: Optionsseite nur mit den Presets, ohne Reiter")
local keys = {}
for _, l in ipairs(Peon.GetLaunchers()) do keys[l.key] = l end
check(keys.presets and not keys.shards and not keys.poisons, "Panel: Presets fuer alle Klassen")
check(type(PeonClassBuddy_Preset) == "function" and type(PeonClassBuddy_PresetNext) == "function", "Funktionen fuer die Tastenbelegungen")
check(P.BarOf(1) == "main1" and P.BarOf(73) == "bonus1" and P.BarOf(180) == "bar8" and P.BarOf(121) == nil and P.BarOf(181) == nil, "Leisten und Felder")

-- ===== Neues Preset aus dem aktuellen Stand =====
actions[1] = { "spell", 100 }; actions[2] = { "macro", 1 }; actions[13] = { "item", 5512 }; actions[62] = { "equipmentset", "Solo" }
actions[37] = { "spell", 900 }; actions[181] = { "spell", 1 }
P.SetShared("bar5", true)   -- 37-48: gemeinsame Leiste
local k1 = P.New("Kampf 1")
check(k1 and k1.group == 1 and k1.set == "Combat" and PeonClassBuddyCharDB.active == "Kampf 1", "Neu: Talentgruppe, angelegtes Set, aktiv")
check(k1.slots[1].id == 100 and k1.slots[2].t == "macro" and k1.slots[2].name == "Heilen" and k1.slots[13].t == "item" and k1.slots[62].t == "set" and k1.slots[62].name == "Solo", "Neu: Zauber, Makro mit Namen, Gegenstand, Set")
check(k1.slots[37] == nil and k1.slots[181] == nil, "Neu: gemeinsame Leiste und Felder ab 181 nicht gespeichert")
check(PeonClassBuddyCharDB.lastByGroup[1] == "Kampf 1", "zuletzt genutzt je Talentgruppe")

-- ===== Laufendes Speichern =====
actions[5] = { "item", 929 }
P.OnSlotChanged(5)
check(k1.slots[5] and k1.slots[5].id == 929, "laufend: Heiltrank im aktiven Preset")
actions[38] = { "item", 1 }
P.OnSlotChanged(38)
check(k1.slots[38] == nil, "laufend: gemeinsame Leiste wird nicht gespeichert")
actions[2] = { "macro", 2 }
P.OnSlotChanged(2)
check(k1.slots[2].name == "Angriff", "laufend: Makro getauscht")
actions[2] = { "macro", 1 }
P.OnSlotChanged(2)

-- ===== Zweites Preset, Unterschiede =====
local m = P.New("Meucheln")
check(PeonClassBuddyCharDB.active == "Meucheln" and m.slots[5].id == 929, "zweites Preset aktiv, Kopie des Stands")
actions[5] = nil
P.OnSlotChanged(5)
actions[3] = { "spell", 300 }
P.OnSlotChanged(3)
check(m.slots[5] == nil and m.slots[3].id == 300 and k1.slots[5].id == 929 and k1.slots[3] == nil, "laufend: Aenderungen nur im aktiven Preset")
P.SetGroup("Meucheln", 2)
P.SetSet("Meucheln", "Solo")
actions[4] = { "spell", 400 }   -- ohne Ereignis: wird beim Wechsel noch gesichert

-- ===== Aktivieren ohne Wechsel der Talentgruppe =====
P.Activate("Kampf 1")
check(m.slots[4] and m.slots[4].id == 400, "Schritt 0: altes Preset vor dem Wechsel gesichert")
check(id(5) == 929 and actions[3] == nil and actions[4] == nil and id(1) == 100, "Leisten wie gespeichert, leere Felder geleert, Heiltrank wieder da")
check(id(37) == 900 and actions[38] and id(181) == 1, "gemeinsame Leiste und Felder ab 181 unberuehrt")
check(#setCalls == 0 and #used == 0, "gleiche Talentgruppe, Set schon angelegt: nichts gewechselt")
check(PeonClassBuddyCharDB.active == "Kampf 1" and lastMsg():find("Preset Kampf 1 aktiv"), "Kampf 1 aktiv, Meldung")
runTimers()

-- ===== Aktivieren mit Wechsel der Talentgruppe =====
m.slots[6] = { t = "spell", id = 666, name = "Unbekannt" }   -- z. B. Zauber der anderen Talentgruppe, nicht gelernt
P.Activate("Meucheln")
check(setCalls[1] == 2 and P.IsRunning() and P.IsFrozen(), "Wechsel auf Sekundaer, Speichern ruht")
fire("UNIT_SPELLCAST_START", "player", "x", 63644)
actions[1] = { "spell", 555 }   -- das Spiel aendert beim Wechsel Felder
P.OnSlotChanged(1)
check(k1.slots[1].id == 100, "waehrend des Wechsels nichts gespeichert")
group = 2
fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 63644)
runTimers()
check(not P.IsRunning() and not P.IsFrozen(), "Wechsel fertig, Speichern laeuft wieder")
check(used[1] == 2 and sets[2].eq, "Set Solo angelegt")
check(id(1) == 100 and id(3) == 300 and id(4) == 400 and actions[5] == nil, "Leisten von Meucheln geschrieben")
check(actions[6] == nil and m.slots[6].miss and lastMsg():find("nicht verfügbar: Unbekannt"), "unbekannter Zauber: Feld leer, Eintrag bleibt, Meldung")
P.OnSlotChanged(6)
check(m.slots[6] and m.slots[6].id == 666, "fehlender Zauber bleibt beim laufenden Speichern erhalten")
check(PeonClassBuddyCharDB.active == "Meucheln" and PeonClassBuddyCharDB.lastByGroup[2] == "Meucheln", "Meucheln aktiv, zuletzt fuer Sekundaer")
actions[6] = { "spell", 200 }
P.OnSlotChanged(6)
check(m.slots[6].id == 200 and not m.slots[6].miss, "eigene Belegung ersetzt den fehlenden Zauber")

-- ===== Kampf: spaeter laden, Abbruch des Wechselzaubers =====
combat = true
P.Activate("Kampf 1")
check(P.Pending() == "Kampf 1" and lastMsg():find("nach dem Kampf"), "im Kampf: nach dem Kampf")
combat = false
fire("PLAYER_REGEN_ENABLED")
runTimers()
check(setCalls[2] == 1 and P.IsRunning(), "nach dem Kampf: Wechsel auf Primaer")
fire("UNIT_SPELLCAST_START", "player", "x", 63645)
fire("UNIT_SPELLCAST_INTERRUPTED", "player", "x", 63645)
check(not P.IsRunning() and lastMsg():find("unterbrochen"), "Wechselzauber unterbrochen: Abbruch mit Meldung")
runTimers()
check(not P.IsFrozen() and PeonClassBuddyCharDB.active == "Meucheln", "nach dem Abbruch bleibt Meucheln aktiv")
-- Kampf beginnt mitten im Wechsel
P.Activate("Kampf 1")
combat = true
fire("PLAYER_REGEN_DISABLED")
check(not P.IsRunning() and P.Pending() == "Kampf 1", "Kampf im Wechsel: abgebrochen, wird nachgeholt")
combat = false
fire("PLAYER_REGEN_ENABLED")
runTimers()
check(P.IsRunning() and setCalls[#setCalls] == 1, "nach dem Kampf neu gestartet")
fire("UNIT_SPELLCAST_START", "player", "x", 63645)
fire("UNIT_SPELLCAST_INTERRUPTED", "player", "x", 63645)
runTimers()
check(not P.IsRunning(), "wieder abgebrochen (Spieler hat sich bewegt)")
-- Zeitgrenze: Wechsel startet, aber das Spiel meldet nichts
P.Activate("Kampf 1")
runSlow()
check(not P.IsRunning() and lastMsg():find("nicht fertig"), "Zeitgrenze: Abbruch mit Meldung")
runTimers()

-- ===== Wechsel ueber Blizzards Talentfenster =====
local before = #setCalls
actions[7] = { "spell", 777 }   -- ohne Ereignis
fire("UNIT_SPELLCAST_START", "player", "x", 63645)
check(m.slots[7] and m.slots[7].id == 777 and P.IsFrozen(), "Blizzard-Wechsel: altes Preset beim Zauberbeginn gesichert, Speichern ruht")
actions[1] = { "spell", 555 }
P.OnSlotChanged(1)
group = 1
fire("ACTIVE_TALENT_GROUP_CHANGED", 1, 2)
runTimers()
check(#setCalls == before and PeonClassBuddyCharDB.active == "Kampf 1" and id(1) == 100 and id(5) == 929, "Blizzard-Wechsel: letztes Preset der Gruppe geladen")
check(m.slots[1].id == 100 and actions[7] == nil, "Blizzard-Wechsel: Meucheln nicht verfaelscht, Leisten von Kampf 1")
-- ohne Folgen
PeonClassBuddyDB.presetFollow = false
fire("UNIT_SPELLCAST_START", "player", "x", 63644)
group = 2
fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
runTimers()
check(PeonClassBuddyCharDB.active == nil and not P.IsFrozen(), "ohne Folgen: kein Preset aktiv, damit nichts Falsches gespeichert wird")
PeonClassBuddyDB.presetFollow = true

-- ===== Mauszeiger belegt =====
cur = { "item", 5 }
P.Activate("Meucheln")
check(lastMsg():find("Mauszeiger") and cur and cur[2] == 5, "Mauszeiger belegt: Leisten unveraendert")
cur = nil
runTimers()

-- ===== Verwalten =====
check(P.Rename("Meucheln", "Kampf 1") == nil, "Umbenennen auf vergebenen Namen geht nicht")
check(P.Rename("Meucheln", "Assa") == "Assa" and PeonClassBuddyCharDB.active == "Assa" and PeonClassBuddyCharDB.lastByGroup[2] == "Assa", "Umbenennen haelt aktiv und zuletzt genutzt stimmig")
local c = P.Copy("Assa")
check(c and c.name == "Assa Kopie" and c.slots ~= P.Find("Assa").slots, "Kopieren, eigene Tabelle")
P.Move("Assa Kopie", -1)
check(P.List()[2].name == "Assa Kopie", "Reihenfolge aendern")
check(P.Delete("Assa") and PeonClassBuddyCharDB.active == nil and PeonClassBuddyCharDB.lastByGroup[2] == nil, "Loeschen raeumt aktiv und zuletzt genutzt auf")
check(P.Find("kampf 1") ~= nil, "Suche ohne Gross- und Kleinschreibung")
group = 1
SlashCmdList.PEON("classbuddy preset kampf 1")
check(PeonClassBuddyCharDB.active == "Kampf 1", "Befehl mit Namen aktiviert")
runTimers()
SlashCmdList.PEON("classbuddy preset liste")
check(lastMsg():find("Assa Kopie"), "Befehl liste")
PeonClassBuddy_Preset(9)
check(lastMsg():find("Nummer 9"), "Taste ohne Preset: Meldung")
PeonClassBuddy_PresetNext()
runTimers()
check(PeonClassBuddyCharDB.active == "Assa Kopie" or P.IsRunning(), "Taste naechstes Preset")
fire("UNIT_SPELLCAST_START", "player", "x", 63644)
group = 2
fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
runTimers()
check(PeonClassBuddyCharDB.active == "Assa Kopie", "naechstes Preset nach dem Wechsel aktiv")
check(keys.presets:GetText("active") == "Assa Kopie", "Panel zeigt das aktive Preset")
PeonClassBuddyDB.presetOn = false
P.Activate("Kampf 1")
check(lastMsg():find("ausgeschaltet"), "Presets aus: kein Laden")
actions[9] = { "item", 9 }
P.OnSlotChanged(9)
check(P.Find("Assa Kopie").slots[9] == nil, "Presets aus: kein laufendes Speichern")
PeonClassBuddyDB.presetOn = true

-- ===== Panel: Menue auf Linksklick (Kern-API 34), ohne doppelten Titel =====
check(keys.presets.menuOnLeft == true and keys.presets:MenuButton() == "LeftButton", "Panel-Eintrag: Menue auf Linksklick")
local menu = { items = {} }
function menu:CreateTitle(t) self.items[#self.items+1] = "title:" .. t end
function menu:CreateButton(t, fn) self.items[#self.items+1] = "button:" .. t; self.fn = fn; return self end
function menu:CreateRadio(t) self.items[#self.items+1] = "radio:" .. t end
function menu:CreateDivider() self.items[#self.items+1] = "divider" end
keys.presets:FillMenu(menu)
check(menu.items[1] == "radio:Kampf 1" and menu.items[#menu.items]:find("^button:Presets verwalten"), "Menue: alle Presets und Presets verwalten")
for _, it in ipairs(menu.items) do check(not it:find("^title:"), "Menue ohne eigenen Titel: " .. it) end
-- aelteres Panel: Linksklick kommt beim Modul an, eigene Auswahl am Mauszeiger
local chooser = setmetatable({ items = {} }, { __index = menu })
local opened
MenuUtil = { CreateContextMenu = function(owner, gen) opened = owner; gen(owner, chooser) end }
keys.presets:Click("LeftButton", "KNOPF")
check(opened == "KNOPF" and chooser.items[1] == "radio:Kampf 1", "aelteres Panel: Linksklick zeigt die eigene Auswahl")
MenuUtil = nil

-- ===== Fenster =====
ActionButton1 = CreateFrame("Button"); ActionButton1.action = 1
ActionButton2 = CreateFrame("Button"); ActionButton2.action = 2
MultiBar5Button1 = CreateFrame("Button"); MultiBar5Button1.action = 145
function ActionButton1:IsVisible() return true end
function ActionButton2:IsVisible() return true end
function MultiBar5Button1:IsVisible() return false end
keys.presets:Click("RightButton", "KNOPF")
local parts = ns.PresetsUI._Parts()
check(parts.win and parts.win:IsShown() and parts.pagePresets:IsShown() and not parts.pageBars:IsShown(), "Rechtsklick oeffnet das Fenster, Reiter Presets")
keys.presets:Click("RightButton", "KNOPF")
check(not parts.win:IsShown(), "Rechtsklick schliesst das Fenster wieder")
keys.presets:Click("LeftButton", "KNOPF")   -- ohne Blizzards Menue: Fenster als Rueckfall
check(parts.win:IsShown(), "Linksklick ohne Menue oeffnet das Fenster")
parts.win:Hide()
SlashCmdList.PEON("classbuddy preset")
check(parts.win:IsShown(), "Befehl oeffnet das Fenster")
parts.tabs:Select("bars")
check(parts.pageBars:IsShown() and not parts.pagePresets:IsShown(), "Reiter Leisten")
check(parts.checks.bar5 and parts.checks.bar5:GetChecked() == false and parts.checks.main1:GetChecked() == true, "Haken der Leisten")
check(#ns.PresetsUI.ButtonsOf("main1") == 2 and #ns.PresetsUI.ButtonsOf("bar6") == 0, "Knoepfe einer Leiste gefunden, ausgeblendete nicht")
parts.checks.main1.scripts.OnEnter(parts.checks.main1)
local lit = 0 for _, g in ipairs(parts.glows) do if g:IsShown() then lit = lit + 1 end end
check(lit == 2, "Maus ueber Hauptleiste: zwei Knoepfe leuchten")
parts.checks.main1.scripts.OnLeave(parts.checks.main1)
lit = 0 for _, g in ipairs(parts.glows) do if g:IsShown() then lit = lit + 1 end end
check(lit == 0, "Maus weg: nichts leuchtet")
local tip = ns.PresetsUI.BarLines(ns.Presets.BARS[1])
check(tip[2]:find("sichtbar") and tip[3]:find("Felder belegt") and tip[4]:find("Zauber100"), "Tooltip: sichtbar, belegte Felder mit Namen")
check(ns.PresetsUI.BarLines(ns.Presets.BARS[7])[2]:find("nicht sichtbar"), "Tooltip: ausgeblendete Leiste")
parts.tabs:Select("presets")
parts.checks.bar2:SetChecked(false)
parts.checks.bar2.scripts.OnClick(parts.checks.bar2)
check(P.IsShared("bar2"), "Haken weg: Leiste 2 gemeinsam")
ns.PresetsUI._Select("Kampf 1")
check(parts.info.text and parts.info.text:find("Felder"), "Infozeile des Presets")
parts.nameBox:SetText("Kampf Eins")
parts.nameBox.scripts.OnEditFocusLost(parts.nameBox)
check(P.Find("Kampf Eins") and not P.Find("Kampf 1"), "Fenster: Umbenennen")
SlashCmdList.PEON("classbuddy preset")
check(not parts.win:IsShown(), "Befehl schliesst das Fenster wieder")

local n = 0 for _, l in ipairs(out) do if l:find("/peon fehler") then n = n + 1 end end
check(n == 0, "keine Fehlermeldungen")
print("ALLE TESTS OK")
