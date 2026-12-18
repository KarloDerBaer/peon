-- Peon_ClassBuddy - Presets.lua (ab 0.7.0)
-- Presets fuer alle Klassen (Konzept docs/konzepte/classbuddy/Peon_ClassBuddy_Presets.md):
-- Ein Preset stellt Talentgruppe, Ausruestungsset und Aktionsleisten mit einem Klick ein.
--
-- Was die Pruefung aus 0.6.0 gezeigt hat (18.12.2026, Build 71542, Konzept 10.1):
--   * SetActiveSpecGroup geht ohne Tastendruck, auch aus einem Zeitgeber. Der Wechsel ist ein Zauber von 5 Sek.
--     (63645 Primaer, 63644 Sekundaer), danach ACTIVE_TALENT_GROUP_CHANGED.
--   * Beim Wechsel feuert das Spiel rund 310 Mal ACTIONBAR_SLOT_CHANGED. Das laufende Speichern ruht darum ab dem
--     Beginn des Wechselzaubers bis kurz nach dem Wechsel.
--   * Felder 1 bis 180 gehoeren zu den Leisten. Belegte Felder ab 181 sind ungeklaert und bleiben unberuehrt.
--   * Raenge ersetzt das Spiel selbst, gespeichert wird einfach die Zauber-ID.
--
-- Daten je Charakter in PeonClassBuddyCharDB (mod.char):
--   presets = { { name, group, set, slots = { [feld] = eintrag }, saved }, ... }   Reihenfolge der Liste
--   shared  = { [leiste] = true }   gemeinsame Leisten, die kein Preset anfasst
--   active  = Name des aktiven Presets (speichert laufend mit)
--   lastByGroup = { [1] = Name, [2] = Name }   zuletzt genutztes Preset je Talentgruppe
-- Eintrag eines Felds: { t = "spell"|"item"|"macro"|"set"|<andere>, id, name, miss = true (beim Laden fehlend) }

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local P = {}
ns.Presets = P

P.MAX_SLOT = 180
P.SETTLE = 1.5               -- Sekunden nach dem Wechsel, bis die Leisten des Spiels fertig sind
P.TIMEOUT = 15               -- Sekunden, bis ein Wechsel der Talentgruppe als gescheitert gilt
P.READY_DELAY = 3            -- Sekunden nach dem Betreten der Welt, bis das laufende Speichern beginnt
P.MAX_PRESETS = 20
P.SWITCH_SPELLS = { [63644] = true, [63645] = true }

-- Leisten: Schluessel, erstes Feld (je 12 Felder). Reihenfolge wie im Fenster.
P.BARS = {
    { key = "main1", first = 1 },     -- Hauptleiste, Seite 1
    { key = "main2", first = 13 },    -- Hauptleiste, Seite 2
    { key = "bar2", first = 61 },     -- Leiste 2 (unten links)
    { key = "bar3", first = 49 },     -- Leiste 3 (unten rechts)
    { key = "bar4", first = 25 },     -- Leiste 4 (rechts)
    { key = "bar5", first = 37 },     -- Leiste 5 (links)
    { key = "bar6", first = 145 },
    { key = "bar7", first = 157 },
    { key = "bar8", first = 169 },
    { key = "bonus1", first = 73 },   -- Haltung 1 (Schurke: Verstohlenheit)
    { key = "bonus2", first = 85 },
    { key = "bonus3", first = 97 },
    { key = "bonus4", first = 109 },
}
local barOf = {}
for _, b in ipairs(P.BARS) do
    for s = b.first, b.first + 11 do barOf[s] = b.key end
end

local frozen = 0             -- > 0: laufendes Speichern ruht (Wechsel laeuft)
local ready = false          -- laufendes Speichern aktiv (nach dem Betreten der Welt)
local run                    -- laufendes Aktivieren
local pending                -- Preset, das nach dem Kampf geladen wird
local follow                 -- Wechsel ueber Blizzard: { cast = spellID }

local function Later(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

local function Num(v) if v == nil or Peon.IsSecret(v) or type(v) ~= "number" then return nil end return v end
local function Str(v) if v == nil or Peon.IsSecret(v) or type(v) ~= "string" then return nil end return v end

local function Say(msg) mod:Print(msg) end
local function Note(msg) if mod.db and mod.db.presetMsg then mod:Print(msg) end end

function P.IsOn() return mod.db and mod.db.presetOn and true or false end

---------------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------------
function P.Char()
    local c = mod.char
    if not c then
        c = {}
        mod.char = c
    end
    if type(c.presets) ~= "table" then c.presets = {} end
    if type(c.shared) ~= "table" then c.shared = {} end
    if type(c.lastByGroup) ~= "table" then c.lastByGroup = {} end
    return c
end

function P.List() return P.Char().presets end

function P.Find(name)
    if type(name) ~= "string" then return nil end
    local low = name:lower()
    for i, p in ipairs(P.List()) do
        if p.name == name then return p, i end
    end
    for i, p in ipairs(P.List()) do
        if p.name:lower() == low then return p, i end
    end
    return nil
end

function P.Active()
    local c = P.Char()
    return c.active and P.Find(c.active) or nil
end

function P.BarOf(slot) return barOf[slot] end

function P.IsShared(bar) return P.Char().shared[bar] and true or false end

function P.SetShared(bar, on)
    P.Char().shared[bar] = on and true or nil
    mod:Fire("PRESETS")
end

-- Feld gehoert zu den Presets (nicht gemeinsam, nicht ausserhalb der Leisten)
function P.Managed(slot)
    local b = barOf[slot]
    return b ~= nil and not P.Char().shared[b]
end

---------------------------------------------------------------------------
-- Felder lesen
---------------------------------------------------------------------------
-- Eintrag eines Felds, nil = leer, false = nicht lesbar (geheim)
function P.Read(slot)
    local ok, t, id = pcall(GetActionInfo, slot)
    if not ok then return false end
    if t == nil then return nil end
    if Peon.IsSecret(t) or Peon.IsSecret(id) then return false end
    if t == "spell" then
        local e = { t = "spell", id = id }
        local sp = rawget(_G, "C_Spell")
        if sp and sp.GetSpellName then
            local okN, name = pcall(sp.GetSpellName, id)
            e.name = okN and Str(name) or nil
        end
        return e
    elseif t == "item" then
        return { t = "item", id = id }
    elseif t == "macro" then
        local name
        local okT, text = pcall(rawget(_G, "GetActionText") or function() end, slot)
        name = okT and Str(text) or nil
        if not name and type(id) == "number" and GetMacroInfo then
            local okM, mname = pcall(GetMacroInfo, id)
            name = okM and Str(mname) or nil
        end
        if not name then return false end
        return { t = "macro", name = name }
    elseif t == "equipmentset" then
        return { t = "set", name = Str(id) or tostring(id) }
    end
    return { t = t, id = id }
end

function P.Key(e)
    if not e then return "-" end
    if e.t == "macro" or e.t == "set" then return e.t .. ":" .. tostring(e.name) end
    return tostring(e.t) .. ":" .. tostring(e.id)
end

local function Label(e)
    if not e then return "?" end
    if e.t == "macro" then return L.PR_KIND_MACRO:format(e.name or "?") end
    if e.t == "set" then return L.PR_KIND_SET:format(e.name or "?") end
    if e.t == "spell" then return e.name or ("#" .. tostring(e.id)) end
    if e.t == "item" then
        local name
        if C_Item and C_Item.GetItemNameByID then
            local ok, n = pcall(C_Item.GetItemNameByID, e.id)
            name = ok and Str(n) or nil
        end
        return name or ("#" .. tostring(e.id))
    end
    return tostring(e.t) .. " " .. tostring(e.id)
end
P.Label = Label

-- Aktuellen Stand der verwalteten Felder in ein Preset uebernehmen.
-- Fehlende Eintraege (miss) bleiben, solange das Feld leer ist. Gemeinsame Leisten bleiben, wie sie waren.
function P.Capture(p)
    if not p then return end
    local slots = type(p.slots) == "table" and p.slots or {}
    for slot = 1, P.MAX_SLOT do
        if P.Managed(slot) then
            local e = P.Read(slot)
            if e == nil then
                if not (slots[slot] and slots[slot].miss) then slots[slot] = nil end
            elseif e then
                slots[slot] = e
            end
        end
    end
    p.slots = slots
    p.saved = time()
end

function P.Count(p)
    local n, miss = 0, 0
    for slot, e in pairs(p and p.slots or {}) do
        if P.Managed(slot) then
            n = n + 1
            if e.miss then miss = miss + 1 end
        end
    end
    return n, miss
end

---------------------------------------------------------------------------
-- Felder schreiben
---------------------------------------------------------------------------
local function CursorEmpty()
    local ok, t = pcall(rawget(_G, "GetCursorInfo") or function() end)
    return ok and t == nil
end

local function Pickup(e)
    if e.t == "spell" then
        local sp = rawget(_G, "C_Spell")
        local fn = (sp and sp.PickupSpell) or rawget(_G, "PickupSpell")
        if fn then pcall(fn, e.id) end
    elseif e.t == "item" then
        local fn = (C_Item and C_Item.PickupItem) or rawget(_G, "PickupItem")
        if fn then pcall(fn, e.id) end
    elseif e.t == "macro" then
        local idx = GetMacroIndexByName and GetMacroIndexByName(e.name) or 0
        if idx and idx > 0 then pcall(PickupMacro, idx) end
    elseif e.t == "set" then
        local E = rawget(_G, "C_EquipmentSet")
        local id = E and E.GetEquipmentSetID and E.GetEquipmentSetID(e.name)
        if id and E.PickupEquipmentSet then pcall(E.PickupEquipmentSet, id) end
    elseif e.t == "summonmount" then
        -- Reittier ueber seinen Zauber (die Liste des Spiels braucht sonst eine Nummer, die sich verschiebt)
        local MJ = rawget(_G, "C_MountJournal")
        local sp = rawget(_G, "C_Spell")
        if MJ and MJ.GetMountInfoByID and sp and sp.PickupSpell then
            local ok, _, spellID = pcall(MJ.GetMountInfoByID, e.id)
            if ok and Num(spellID) then pcall(sp.PickupSpell, spellID) end
        end
    end
    return not CursorEmpty()
end

local function ClearSlot(slot)
    pcall(PickupAction, slot)
    ClearCursor()
end

-- Leisten des Presets schreiben: nur verwaltete Felder, nur abweichende. Liefert die Liste der fehlenden Eintraege.
function P.WriteBars(p)
    local missing = {}
    for slot = 1, P.MAX_SLOT do
        if P.Managed(slot) then
            local want = p.slots and p.slots[slot]
            local cur = P.Read(slot)
            if cur ~= false and P.Key(want) ~= P.Key(cur) then
                if not want then
                    ClearSlot(slot)
                else
                    ClearCursor()
                    local placed = false
                    if Pickup(want) then
                        pcall(PlaceAction, slot)
                        ClearCursor()
                        placed = P.Key(P.Read(slot)) == P.Key(want)
                    end
                    if placed then
                        want.miss = nil
                    else
                        -- Feld leer lassen, der Eintrag bleibt im Preset und wird beim naechsten Laden neu versucht
                        if P.Read(slot) then ClearSlot(slot) end
                        want.miss = true
                        missing[#missing + 1] = Label(want)
                    end
                end
            elseif want and want.miss and cur ~= false then
                want.miss = nil
            end
        end
    end
    return missing
end

---------------------------------------------------------------------------
-- Talentgruppe und Ausruestung
---------------------------------------------------------------------------
local function SI() return rawget(_G, "C_SpecializationInfo") or {} end

function P.NumGroups()
    local fn = rawget(_G, "GetNumSpecGroups")
    local ok, n = pcall(fn or function() return 1 end)
    return ok and Num(n) or 1
end

function P.ActiveGroup()
    local fn = SI().GetActiveSpecGroup or rawget(_G, "GetActiveTalentGroup")
    if not fn then return nil end
    local ok, g = pcall(fn)
    return ok and Num(g) or nil
end

function P.GroupName(g)
    local ok, cfg = pcall(SI().GetCombatConfigIDForSpecGroup or function() end, g)
    cfg = ok and Num(cfg) or nil
    local tr = rawget(_G, "C_Traits")
    if cfg and tr and tr.GetConfigInfo then
        local ok2, info = pcall(tr.GetConfigInfo, cfg)
        if ok2 and type(info) == "table" and Str(info.name) and info.name ~= "" then return info.name end
    end
    return nil
end

function P.GroupLabel(g)
    local base = (g == 2) and L.PR_GROUP2 or L.PR_GROUP1
    local name = P.GroupName(g)
    return name and (base .. " (" .. name .. ")") or base
end

-- Alle Sets: { { id, name, equipped } }
function P.Sets()
    local list = {}
    local E = rawget(_G, "C_EquipmentSet")
    if not (E and E.GetEquipmentSetIDs) then return list end
    local ok, ids = pcall(E.GetEquipmentSetIDs)
    if not ok or type(ids) ~= "table" then return list end
    for _, id in ipairs(ids) do
        local okI, name, _, _, equipped = pcall(E.GetEquipmentSetInfo, id)
        if okI and Str(name) then list[#list + 1] = { id = id, name = name, equipped = equipped == true } end
    end
    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end

function P.EquippedSet()
    for _, s in ipairs(P.Sets()) do if s.equipped then return s.name end end
    return nil
end

local function SetByName(name)
    for _, s in ipairs(P.Sets()) do if s.name == name then return s end end
    return nil
end
P.SetByName = SetByName

-- Set anlegen. Liefert Text fuer die Meldung, wenn es nicht geht.
local function Equip(p)
    if not p.set then return nil end
    local s = SetByName(p.set)
    if not s then return L.PR_SET_GONE:format(p.set) end
    if s.equipped then return nil end
    local ok, res = pcall(C_EquipmentSet.UseEquipmentSet, s.id)
    if not ok or res == false then return L.PR_SET_FAIL:format(p.set) end
    return nil
end

---------------------------------------------------------------------------
-- Laufendes Speichern
---------------------------------------------------------------------------
local function Freeze() frozen = frozen + 1 end
local function Thaw(sec)
    Later(sec or 0.5, function() if frozen > 0 then frozen = frozen - 1 end end)
end
function P.IsFrozen() return frozen > 0 end

function P.OnSlotChanged(slot)
    if not ready or frozen > 0 or run or not P.IsOn() then return end
    if Peon.InCombat() then return end
    local p = P.Active()
    if not p then return end
    slot = Num(slot)
    if not slot or slot < 1 then
        P.Capture(p)
        mod:Fire("PRESETS")
        return
    end
    if not P.Managed(slot) then return end
    local e = P.Read(slot)
    if e == false then return end
    p.slots = p.slots or {}
    local old = p.slots[slot]
    if P.Key(e) == P.Key(old) then return end
    if e == nil and old and old.miss then return end   -- fehlender Zauber bleibt im Preset
    p.slots[slot] = e
    p.saved = time()
    mod:Fire("PRESETS")
end

-- Set im Ausruestungsmanager gewaehlt: wird Set des aktiven Presets
function P.OnSetSwapped(ok, setID)
    if not ready or frozen > 0 or run or not P.IsOn() then return end
    if ok == false then return end
    local p = P.Active()
    setID = Num(setID)
    if not p or not setID then return end
    for _, s in ipairs(P.Sets()) do
        if s.id == setID then
            if p.set ~= s.name then
                p.set = s.name
                p.saved = time()
                mod:Fire("PRESETS")
            end
            return
        end
    end
end

---------------------------------------------------------------------------
-- Aktivieren
---------------------------------------------------------------------------
local function Finish(msgs)
    local r = run
    run = nil
    Thaw(0.5)
    if not r then return end
    local p = P.Find(r.name)
    if p then
        local c = P.Char()
        c.active = p.name
        local g = P.ActiveGroup()
        if g then c.lastByGroup[g] = p.name end
    end
    if msgs and #msgs > 0 then
        Say(L.PR_DONE_WITH:format(r.name, table.concat(msgs, ", ")))
    else
        Note(L.PR_DONE:format(r.name))
    end
    mod:Fire("PRESETS")
end

local function Abort(msg, keepPending)
    local r = run
    run = nil
    Thaw(0.5)
    if r and keepPending then pending = r.name end
    if msg then Say(msg) end
    mod:Fire("PRESETS")
end

-- Ausruestung und Leisten (nach dem Wechsel der Talentgruppe)
local function Rest(token)
    if run ~= token then return end
    if Peon.InCombat() then return Abort(L.PR_COMBAT_LATER:format(token.name), true) end
    local p = P.Find(token.name)
    if not p then return Abort() end
    local msgs = {}
    local m = Equip(p)
    if m then msgs[#msgs + 1] = m end
    if not CursorEmpty() then
        msgs[#msgs + 1] = L.PR_CURSOR
    else
        local missing = P.WriteBars(p)
        if #missing > 0 then msgs[#msgs + 1] = L.PR_MISSING:format(table.concat(missing, ", ")) end
    end
    Finish(msgs)
end

-- Preset laden. noGroup = true: Talentgruppe nicht wechseln (Wechsel ueber Blizzard ist schon passiert).
function P.Activate(name, noGroup)
    if not P.IsOn() then return Say(L.PR_OFF) end
    local p = P.Find(name)
    if not p then return Say(L.PR_UNKNOWN:format(tostring(name))) end
    if run then return Say(L.PR_BUSY) end
    if Peon.InCombat() then
        pending = p.name
        return Say(L.PR_COMBAT_LATER:format(p.name))
    end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return Say(L.PR_DEAD) end
    pending = nil
    -- Schritt 0: altes Preset sichern (nicht, wenn Blizzard schon gewechselt hat: das hat follow erledigt)
    local old = P.Active()
    if old and not noGroup and ready then P.Capture(old) end
    Freeze()
    local token = { name = p.name, start = GetTime and GetTime() or 0 }
    run = token
    local cur = P.ActiveGroup()
    local want = p.group
    if not noGroup and cur and want and want ~= cur and want <= P.NumGroups() then
        token.target = want
        Say(L.PR_SWITCHING:format(p.name, P.GroupLabel(want)))
        local fn = SI().SetActiveSpecGroup or rawget(_G, "SetActiveTalentGroup")
        local ok, err = pcall(fn, want)
        if not ok then return Abort(L.PR_SWITCH_FAIL:format(tostring(err))) end
        Later(P.TIMEOUT, function()
            if run == token and not token.changed then Abort(L.PR_SWITCH_TIMEOUT) end
        end)
        return
    end
    Rest(token)
end

function P.Next()
    local list = P.List()
    if #list == 0 then return Say(L.PR_NONE) end
    local _, i = P.Find(P.Char().active or "")
    local nxt = list[((i or 0) % #list) + 1]
    P.Activate(nxt.name)
end

function P.ByIndex(i)
    local p = P.List()[i]
    if not p then return Say(L.PR_NO_INDEX:format(i)) end
    P.Activate(p.name)
end

function P.IsRunning() return run ~= nil end
function P.Pending() return pending end

---------------------------------------------------------------------------
-- Verwalten
---------------------------------------------------------------------------
local function UniqueName(base)
    if not P.Find(base) then return base end
    for i = 2, 99 do
        local n = base .. " " .. i
        if not P.Find(n) then return n end
    end
    return base .. " " .. time()
end

-- Neues Preset aus dem aktuellen Stand. Es wird aktiv, das bisherige wird vorher gesichert.
function P.New(name)
    local list = P.List()
    if #list >= P.MAX_PRESETS then Say(L.PR_TOO_MANY:format(P.MAX_PRESETS)) return nil end
    name = (type(name) == "string" and name:match("^%s*(.-)%s*$")) or ""
    if name == "" then name = L.PR_NEW_NAME end
    name = UniqueName(name)
    local old = P.Active()
    if old and ready then P.Capture(old) end
    local p = { name = name, group = P.ActiveGroup() or 1, set = P.EquippedSet(), slots = {} }
    P.Capture(p)
    list[#list + 1] = p
    local c = P.Char()
    c.active = p.name
    c.lastByGroup[p.group] = p.name
    mod:Fire("PRESETS")
    return p
end

function P.Copy(name)
    local src = P.Find(name)
    if not src then return nil end
    local list = P.List()
    if #list >= P.MAX_PRESETS then Say(L.PR_TOO_MANY:format(P.MAX_PRESETS)) return nil end
    local p = Peon.CopyTable(src)
    p.name = UniqueName(L.PR_COPY_NAME:format(src.name))
    list[#list + 1] = p
    mod:Fire("PRESETS")
    return p
end

function P.Delete(name)
    local p, i = P.Find(name)
    if not p then return false end
    table.remove(P.List(), i)
    local c = P.Char()
    if c.active == p.name then c.active = nil end
    for g, n in pairs(c.lastByGroup) do if n == p.name then c.lastByGroup[g] = nil end end
    mod:Fire("PRESETS")
    return true
end

-- Umbenennen. Liefert den neuen Namen oder nil (leer oder schon vergeben).
function P.Rename(name, new)
    local p = P.Find(name)
    if not p then return nil end
    new = (type(new) == "string" and new:match("^%s*(.-)%s*$")) or ""
    if new == "" then return nil end
    if new == p.name then return new end
    local other = P.Find(new)
    if other and other ~= p then return nil end
    local c = P.Char()
    if c.active == p.name then c.active = new end
    for g, n in pairs(c.lastByGroup) do if n == p.name then c.lastByGroup[g] = new end end
    if pending == p.name then pending = new end
    p.name = new
    mod:Fire("PRESETS")
    return new
end

function P.SetGroup(name, g)
    local p = P.Find(name)
    if not p then return end
    p.group = (g == 2) and 2 or 1
    mod:Fire("PRESETS")
end

function P.SetSet(name, set)
    local p = P.Find(name)
    if not p then return end
    p.set = (type(set) == "string" and set ~= "") and set or nil
    mod:Fire("PRESETS")
end

-- Reihenfolge aendern (Tasten Preset 1 bis 5 folgen der Liste)
function P.Move(name, delta)
    local p, i = P.Find(name)
    if not p then return end
    local list = P.List()
    local j = i + delta
    if j < 1 or j > #list then return end
    list[i], list[j] = list[j], list[i]
    mod:Fire("PRESETS")
end

---------------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------------
local function OnTalentGroupChanged(_, newGroup)
    newGroup = Num(newGroup) or P.ActiveGroup()
    -- eigener Wechsel
    if run and run.target then
        run.changed = true
        local token = run
        Later(P.SETTLE, function() Rest(token) end)
        return
    end
    -- Wechsel ueber Blizzards Fenster
    if not follow then
        -- ohne gesehenen Zauberbeginn (z. B. Addon erst spaet geladen): nur kurz ruhen lassen
        Freeze()
        Thaw(P.SETTLE + 0.5)
        return
    end
    follow = nil
    local c = P.Char()
    local nextName = newGroup and c.lastByGroup[newGroup]
    if P.IsOn() and mod.db.presetFollow and nextName and P.Find(nextName) then
        Later(P.SETTLE, function()
            Thaw(0)
            P.Activate(nextName, true)
        end)
    else
        -- kein Preset fuer diese Gruppe: aktiv bleibt keins, sonst wuerde das alte die neuen Leisten speichern
        if P.IsOn() and c.active then
            local p = P.Active()
            if p and p.group ~= newGroup then c.active = nil end
        end
        Thaw(P.SETTLE + 0.5)
        mod:Fire("PRESETS")
    end
end

local function OnCast(event, unit, _, spellID)
    if unit ~= "player" then return end
    spellID = Num(spellID)
    if not spellID or not P.SWITCH_SPELLS[spellID] then return end
    if run then
        if (event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED") and not run.changed then
            Abort(L.PR_SWITCH_STOPPED)
        end
        return
    end
    if event == "UNIT_SPELLCAST_START" then
        if follow then return end
        -- Wechsel ueber Blizzard beginnt: altes Preset sichern, solange die Leisten noch stimmen
        local p = P.Active()
        if p and ready and P.IsOn() and frozen == 0 then P.Capture(p) end
        Freeze()
        follow = { cast = spellID }
    elseif (event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED") and follow then
        follow = nil
        Thaw(0)
    end
end

mod:On("LOGIN", function()
    P.Char()
    mod:RegisterEvent("ACTIONBAR_SLOT_CHANGED", function(_, slot) P.OnSlotChanged(slot) end)
    mod:RegisterEvent("EQUIPMENT_SWAP_FINISHED", function(_, ok, setID) P.OnSetSwapped(ok, setID) end)
    mod:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED", OnTalentGroupChanged)
    for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED" }) do
        mod:RegisterEvent(e, OnCast)
    end
    mod:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        ready = false
        Later(P.READY_DELAY, function() ready = true end)
    end)
    mod:RegisterEvent("PLAYER_LEAVING_WORLD", function() ready = false end)
end)

mod:On("COMBAT_START", function()
    if run then Abort(L.PR_COMBAT_LATER:format(run.name), true) end
end)
mod:On("COMBAT_END", function()
    if pending and P.IsOn() then
        local name = pending
        pending = nil
        Later(0.5, function() P.Activate(name) end)
    end
end)

---------------------------------------------------------------------------
-- Befehl, Tasten, Panel
---------------------------------------------------------------------------
function P.Slash(rest)
    rest = (rest or ""):match("^%s*(.-)%s*$")
    local low = rest:lower()
    if rest == "" then
        if ns.PresetsUI then ns.PresetsUI.Toggle() end
    elseif low == "naechstes" or low == "nächstes" or low == "next" then
        P.Next()
    elseif low == "liste" or low == "list" then
        local list = P.List()
        if #list == 0 then return Say(L.PR_NONE) end
        for i, p in ipairs(list) do
            Say(L.PR_LIST_LINE:format(i, p.name, P.GroupLabel(p.group), p.set or L.PR_SET_NONE)
                .. (P.Char().active == p.name and L.PR_LIST_ACTIVE or ""))
        end
    elseif tonumber(rest) then
        P.ByIndex(tonumber(rest))
    else
        P.Activate(rest)
    end
end

-- Tastenbelegungen (Bindings.xml)
function PeonClassBuddy_Preset(i) mod:Call("Presets", P.ByIndex, i) end
function PeonClassBuddy_PresetNext() mod:Call("Presets", P.Next) end

function P.LauncherText()
    local c = P.Char()
    if run then return run.name .. " ..." end
    return c.active or L.PR_TEXT_NONE
end

-- Auswahl der Presets (Linksklick im Panel, ab 0.7.0): alle Presets, dann "Presets verwalten"
function P.FillChooser(root)
    local active = P.Char().active
    for _, p in ipairs(P.List()) do
        local name = p.name
        root:CreateRadio(name, function() return active == name end, function() P.Activate(name) end, name)
    end
    if #P.List() == 0 then root:CreateTitle(L.PR_TEXT_NONE) end
    root:CreateDivider()
    root:CreateButton(L.PR_MENU_MANAGE, function() if ns.PresetsUI then ns.PresetsUI.Open() end end)
end

function P.OpenChooser(owner)
    local MU = rawget(_G, "MenuUtil")
    if MU and MU.CreateContextMenu and owner then
        local ok = pcall(MU.CreateContextMenu, owner, function(_, root) mod:Call("Presets", P.FillChooser, root) end)
        if ok then return true end
    end
    if ns.PresetsUI then ns.PresetsUI.Open() end
    return false
end

local function AddLauncher()
    if not mod.AddLauncher then return end
    P.launcher = mod:AddLauncher({
        key = "presets", title = L.PR_TITLE, icon = "Interface\\Icons\\INV_Misc_Book_11",
        texts = { { key = "active", label = L.PR_TEXT_ACTIVE, get = P.LauncherText } },
        defaultText = "active",
        -- Linksklick: Menue des Panels unter dem Panel mit der Auswahl (menuOnLeft, Kern-API 34, Panel ab 0.6.0).
        -- Rechtsklick: Fenster. Mit aelterem Kern oder Panel kommt der Linksklick hier an: dann eigene Auswahl.
        menuOnLeft = true,
        onClick = function(_, button, owner)
            if button == "RightButton" then
                if ns.PresetsUI then ns.PresetsUI.Toggle() end
            else
                P.OpenChooser(owner)
            end
        end,
        menu = function(_, root) P.FillChooser(root) end,
        onTooltip = function(_, tt)
            local p = P.Active()
            if p then
                tt:AddLine(L.PR_TIP_ACTIVE:format(p.name), 1, 1, 1)
                tt:AddLine(P.GroupLabel(p.group) .. ", " .. (p.set or L.PR_SET_NONE), 0.8, 0.8, 0.8)
            else
                tt:AddLine(L.PR_TEXT_NONE, 1, 1, 1)
            end
            tt:AddLine(L.PR_TIP_PANEL, 0.6, 0.6, 0.6, true)
        end,
    })
end

mod:On("INIT", AddLauncher)
mod:On("PRESETS", function() if P.launcher then P.launcher:Refresh() end end)

-- fuer Tests
P._State = function() return { frozen = frozen, ready = ready, run = run, pending = pending, follow = follow } end
P._SetReady = function(v) ready = v end
