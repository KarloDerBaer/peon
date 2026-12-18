-- Peon_ClassBuddy - Presets_Probe.lua (ab 0.6.0)
-- Pruefbefehl fuer die Presets (Konzept docs/konzepte/classbuddy/Peon_ClassBuddy_Presets.md, Abschnitt 10).
-- Klaert im Spiel, bevor die Presets gebaut werden:
--   1. Geht der Spec-Wechsel per Befehl (mit Tastendruck) und ohne Tastendruck (aus einem Zeitgeber)?
--   2. Haben die zwei Talentgruppen getrennte Aktionsleisten?
--   3. Welche Felder gibt es, welche Knoepfe zeigen welche Felder?
--   4. Legt PlaceAction mit einer alten Zauber-ID den alten Rang oder den hoechsten?
-- Befehle:
--   /peon classbuddy presetpruefen               Ueberblick (Talentgruppen, Sets, Felder, Knoepfe)
--   /peon classbuddy presetpruefen wechsel       Talentgruppe wechseln, direkt aus dem Befehl
--   /peon classbuddy presetpruefen wechsel ohne  Talentgruppe wechseln, eine halbe Sekunde spaeter ohne Tastendruck
--   /peon classbuddy presetpruefen rang          niedrigen Rang auf ein leeres Feld legen, lesen, wieder entfernen
-- Ergebnisse stehen im Chat und in PeonClassBuddyDB.presetProbe (zum Auswerten nach /reload oder Logout).
-- Die Datei verschwindet, sobald die Felder ab 181 geklaert sind (ab 0.7.0 listet der Ueberblick ihren Inhalt).

local ADDON_NAME, ns = ...
local mod = ns.mod

local P = {}
ns.PresetProbe = P

P.MAX_SLOT = 200             -- weiter als noetig, gemeldet wird, welche Felder wirklich belegt sind
P.TIMEOUT = 20               -- Sekunden bis der Wechsel als gescheitert gilt

-- Knoepfe der Blizzard-Leisten (Name ohne Nummer, je 12)
P.BUTTONS = {
    "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
    "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button",
}

local de = (GetLocale() == "deDE")
local function T(d, e) return de and d or e end
local function Say(msg) mod:Print(msg) end

-- Wert lesbar machen: geheime Werte und nil als Text
local function V(v)
    if v == nil then return nil end
    if Peon.IsSecret(v) then return "secret" end
    return v
end

local function Try(fn, ...)
    if type(fn) ~= "function" then return false, "fehlt" end
    return pcall(fn, ...)
end

local function Store()
    local db = mod.db
    if not db then return {} end
    if type(db.presetProbe) ~= "table" then db.presetProbe = {} end
    local p = db.presetProbe
    p.when = date("%d.%m.%Y %H:%M")
    local ok, ver, build = Try(GetBuildInfo)
    if ok then p.build = tostring(ver) .. " " .. tostring(build) end
    p.class = ns.PlayerClass()
    return p
end

---------------------------------------------------------------------------
-- Talentgruppen
---------------------------------------------------------------------------
local function SI() return rawget(_G, "C_SpecializationInfo") or {} end

function P.NumGroups()
    local ok, n = Try(rawget(_G, "GetNumSpecGroups"))
    n = ok and V(n) or nil
    return type(n) == "number" and n or nil
end

function P.ActiveGroup()
    local ok, g = Try(SI().GetActiveSpecGroup)
    if not ok then ok, g = Try(rawget(_G, "GetActiveTalentGroup")) end
    g = ok and V(g) or nil
    return type(g) == "number" and g or nil
end

local function GroupName(g)
    local ok, cfg = Try(SI().GetCombatConfigIDForSpecGroup, g)
    cfg = ok and V(cfg) or nil
    if type(cfg) ~= "number" then return nil, nil end
    local tr = rawget(_G, "C_Traits")
    local ok2, info = Try(tr and tr.GetConfigInfo, cfg)
    local name = ok2 and type(info) == "table" and V(info.name) or nil
    return cfg, name
end

---------------------------------------------------------------------------
-- Felder
---------------------------------------------------------------------------
function P.Slot(slot)
    local ok, t, id, sub = Try(rawget(_G, "GetActionInfo"), slot)
    if not ok or t == nil then return nil end
    return { t = V(t), id = V(id), sub = V(sub) }
end

local function Key(s) return s and (tostring(s.t) .. ":" .. tostring(s.id)) or "-" end

function P.Snapshot()
    local snap = {}
    for slot = 1, P.MAX_SLOT do
        local s = P.Slot(slot)
        if s then snap[slot] = Key(s) end
    end
    return snap
end

-- Belegte Felder je Block zu 12: { ["1-12"] = 9, ... }
function P.UsedBlocks(snap)
    local blocks, order, maxSlot, total = {}, {}, 0, 0
    for slot = 1, P.MAX_SLOT do
        if snap[slot] then
            local b = math.floor((slot - 1) / 12)
            local name = (b * 12 + 1) .. "-" .. (b * 12 + 12)
            if not blocks[name] then blocks[name] = 0; order[#order + 1] = name end
            blocks[name] = blocks[name] + 1
            total = total + 1
            if slot > maxSlot then maxSlot = slot end
        end
    end
    return blocks, order, maxSlot, total
end

function P.Diff(a, b)
    local n, list = 0, {}
    for slot = 1, P.MAX_SLOT do
        if a[slot] ~= b[slot] then
            n = n + 1
            if #list < 10 then list[#list + 1] = slot end
        end
    end
    return n, list
end

-- Welche Felder zeigen die Knoepfe der Blizzard-Leisten gerade?
function P.Buttons()
    local res = {}
    for _, prefix in ipairs(P.BUTTONS) do
        local first, last, shown = nil, nil, 0
        for i = 1, 12 do
            local b = rawget(_G, prefix .. i)
            if type(b) == "table" then
                local a = V(b.action)
                if a == nil and b.GetAttribute then
                    local ok, v = pcall(b.GetAttribute, b, "action")
                    if ok then a = V(v) end
                end
                if type(a) == "number" then
                    first = first and math.min(first, a) or a
                    last = last and math.max(last, a) or a
                end
                if b.IsVisible then
                    local ok, vis = pcall(b.IsVisible, b)
                    if ok and vis == true then shown = shown + 1 end
                end
            end
        end
        if first then res[#res + 1] = { name = prefix, first = first, last = last, shown = shown } end
    end
    return res
end

---------------------------------------------------------------------------
-- 1. Ueberblick
---------------------------------------------------------------------------
function P.Overview()
    local p = Store()
    local o = {}
    o.groups = P.NumGroups()
    o.active = P.ActiveGroup()
    o.cfg1, o.name1 = GroupName(1)
    o.cfg2, o.name2 = GroupName(2)
    local ok, off = Try(rawget(_G, "GetBonusBarOffset"))
    o.bonusOffset = ok and V(off) or nil
    local ok2, page = Try(rawget(_G, "GetActionBarPage"))
    o.page = ok2 and V(page) or nil
    local snap = P.Snapshot()
    local blocks, order, maxSlot, total = P.UsedBlocks(snap)
    o.blocks, o.blockOrder, o.maxSlot, o.used = blocks, order, maxSlot, total
    o.buttons = P.Buttons()
    -- ab 0.7.0: Inhalt der Felder ab 181 (ungeklaert, Konzept 10.1), mit Namen von Makros und Zaubern
    o.extra = {}
    for slot = 181, 240 do
        local s = P.Slot(slot)
        if s then
            local okT, text = Try(rawget(_G, "GetActionText"), slot)
            o.extra[#o.extra + 1] = slot .. " " .. tostring(s.t) .. ":" .. tostring(s.id) .. ":" .. tostring(s.sub)
                .. " " .. tostring(okT and V(text) or "")
        end
    end

    -- Zauber auf den Leisten, die nicht der hoechste Rang sind
    local ab = rawget(_G, "C_ActionBar") or {}
    local low, spells = 0, 0
    for slot = 1, P.MAX_SLOT do
        local s = snap[slot] and P.Slot(slot)
        if s and s.t == "spell" and type(s.id) == "number" then
            spells = spells + 1
            local okH, hi = Try(ab.IsHighestSpellRank, s.id)
            if okH and hi == false then low = low + 1 end
        end
    end
    o.spells, o.lowRank = spells, low

    -- Ausruestungssets und Blizzards Zuordnung zu einer Spec
    local E = rawget(_G, "C_EquipmentSet") or {}
    local okI, ids = Try(E.GetEquipmentSetIDs)
    o.sets = {}
    if okI and type(ids) == "table" then
        for _, id in ipairs(ids) do
            local okN, name = Try(E.GetEquipmentSetInfo, id)
            local okS, spec = Try(E.GetEquipmentSetAssignedSpec, id)
            o.sets[#o.sets + 1] = { id = V(id), name = okN and V(name) or "?", spec = okS and V(spec) or nil }
        end
    end
    p.overview = o

    Say(T("Presets prüfen: Überblick", "Preset check: overview"))
    Say(T("Talentgruppen: ", "Talent groups: ") .. tostring(o.groups) .. T(", aktiv: ", ", active: ") .. tostring(o.active)
        .. " (1: " .. tostring(o.name1 or o.cfg1) .. ", 2: " .. tostring(o.name2 or o.cfg2) .. ")")
    local parts = {}
    for _, name in ipairs(order) do parts[#parts + 1] = name .. "=" .. blocks[name] end
    Say(T("Belegte Felder: ", "Used slots: ") .. total .. T(", höchstes ", ", highest ") .. maxSlot
        .. T(", Seite ", ", page ") .. tostring(o.page) .. T(", Haltung ", ", bonus offset ") .. tostring(o.bonusOffset))
    Say("  " .. table.concat(parts, "  "))
    for _, b in ipairs(o.buttons) do
        Say("  " .. b.name .. ": " .. b.first .. "-" .. b.last .. T(", sichtbar ", ", visible ") .. b.shown)
    end
    for _, line in ipairs(o.extra) do Say(T("  Feld ", "  Slot ") .. line) end
    Say(T("Zauber auf Leisten: ", "Spells on bars: ") .. spells .. T(", davon nicht höchster Rang: ", ", not highest rank: ") .. low)
    for _, s in ipairs(o.sets) do
        Say(T("Set ", "Set ") .. tostring(s.name) .. " (" .. tostring(s.id) .. ")"
            .. (s.spec and (T(", Blizzard-Spec ", ", Blizzard spec ") .. tostring(s.spec)) or ""))
    end
    if #o.sets == 0 then Say(T("Keine Ausrüstungssets.", "No equipment sets.")) end
    Say(T("Weiter: /peon classbuddy presetpruefen wechsel  (oder: wechsel ohne, rang)",
          "Next: /peon classbuddy presetpruefen wechsel  (or: wechsel ohne, rang)"))
    return o
end

---------------------------------------------------------------------------
-- 2. Wechsel der Talentgruppe
---------------------------------------------------------------------------
local frame
local run                    -- laufender Wechsel

local WATCH = {
    "ACTIVE_TALENT_GROUP_CHANGED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN",
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_STOP", "PLAYER_EQUIPMENT_CHANGED", "EQUIPMENT_SWAP_FINISHED", "ACTIONBAR_SLOT_CHANGED",
}

local function Log(line)
    if not run then return end
    local t = (GetTime() or 0) - run.start
    run.log[#run.log + 1] = string.format("%.1f %s", t, line)
end

local function Finish(why)
    if not run then return end
    local r = run
    run = nil
    if frame then frame:UnregisterAllEvents() end
    r.result = why
    r.after = P.ActiveGroup()
    local snapAfter = P.Snapshot()
    r.diff, r.diffSlots = P.Diff(r.snapBefore, snapAfter)
    r.snapBefore = nil
    r.duration = string.format("%.1f", (GetTime() or 0) - r.start)
    local p = Store()
    p.switch = p.switch or {}
    p.switch[r.mode] = r

    Say(T("Wechsel (", "Switch (") .. r.mode .. "): " .. why .. ", " .. r.before .. " -> " .. tostring(r.after)
        .. T(" nach ", " after ") .. r.duration .. " s")
    if r.blocked then Say(T("Vom Spiel gesperrt: ", "Blocked by the game: ") .. tostring(r.blocked)) end
    if why == "ok" then
        if r.diff > 0 then
            Say(T("Leisten danach anders: ", "Bars differ afterwards: ") .. r.diff
                .. T(" Felder (getrennte Leisten je Talentgruppe)", " slots (separate bars per talent group)"))
        else
            Say(T("Leisten danach gleich (gemeinsame Leisten)", "Bars unchanged (shared bars)"))
        end
        Say(T("Ausrüstung gewechselt: ", "Equipment changed: ") .. r.equip .. T(" Plätze, Set von Blizzard: ", " slots, set by Blizzard: ")
            .. (r.setSwap and T("ja", "yes") or T("nein", "no")))
    end
    Say(T("Gespeichert in PeonClassBuddyDB.presetProbe.", "Saved in PeonClassBuddyDB.presetProbe."))
end
P.Finish = Finish

local function OnEvent(_, event, a1, a2, a3)
    if not run then return end
    if event == "ACTIONBAR_SLOT_CHANGED" then
        run.slotEvents = run.slotEvents + 1
        return
    end
    if event:match("^UNIT_SPELLCAST") then
        if a1 ~= "player" then return end
        Log(event .. " " .. tostring(V(a3)))
        if run.changed then return end
        if event == "UNIT_SPELLCAST_START" then run.cast = V(a3) end
        if (event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED") and run.cast and V(a3) == run.cast then
            Finish(T("abgebrochen", "interrupted"))
        end
        return
    end
    if event == "PLAYER_EQUIPMENT_CHANGED" then run.equip = run.equip + 1 return end
    if event == "EQUIPMENT_SWAP_FINISHED" then run.setSwap = true; Log(event .. " " .. tostring(V(a2))) return end
    Log(event .. " " .. tostring(V(a1)) .. " " .. tostring(V(a2)))
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if a1 == ADDON_NAME or a1 == "Peon" then
            run.blocked = tostring(V(a2))
            Finish(T("gesperrt", "blocked"))
        end
    elseif event == "ACTIVE_TALENT_GROUP_CHANGED" then
        run.changed = true
        -- Leisten und Ausruestung kurz nachlaufen lassen, dann vergleichen
        C_Timer.After(1.5, function() if run then Finish("ok") end end)
    end
end

function P.Switch(without)
    if Peon.InCombat() then return Say(T("Nicht im Kampf.", "Not in combat.")) end
    if run then return Say(T("Ein Wechsel läuft schon.", "A switch is already running.")) end
    local n, g = P.NumGroups(), P.ActiveGroup()
    if not g then return Say(T("Aktive Talentgruppe unbekannt.", "Active talent group unknown.")) end
    if not n or n < 2 then
        return Say(T("Nur eine Talentgruppe, der Duelspec ist nicht freigeschaltet.", "Only one talent group, dual spec is not unlocked."))
    end
    local target = (g == 1) and 2 or 1
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", OnEvent)
    end
    for _, e in ipairs(WATCH) do pcall(frame.RegisterEvent, frame, e) end
    run = {
        mode = without and "ohne" or "direkt", before = g, target = target, start = GetTime() or 0,
        log = {}, equip = 0, slotEvents = 0, snapBefore = P.Snapshot(),
    }
    local token = run
    local function Go()
        if run ~= token then return end
        local fn = SI().SetActiveSpecGroup or rawget(_G, "SetActiveTalentGroup")
        local ok, err = Try(fn, target)
        Log("SetActiveSpecGroup(" .. target .. ") -> " .. tostring(ok) .. " " .. tostring(V(err)))
        if not ok then
            run.error = tostring(V(err))
            Finish(T("Fehler: ", "error: ") .. run.error)
        end
    end
    Say(T("Wechsel auf Talentgruppe ", "Switching to talent group ") .. target
        .. (without and T(" ohne Tastendruck ...", " without key press ...") or " ..."))
    if without then C_Timer.After(0.5, Go) else Go() end
    C_Timer.After(P.TIMEOUT, function() if run == token then Finish(T("keine Antwort", "no answer")) end end)
end

---------------------------------------------------------------------------
-- 4. Zauberraenge
---------------------------------------------------------------------------
-- Ersten niedrigen Rang im Zauberbuch finden: index, spellID
function P.FindLowRank()
    local sb = rawget(_G, "C_SpellBook")
    if not sb then return nil end
    local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
    local ok, lines = Try(sb.GetNumSpellBookSkillLines)
    if not ok or type(lines) ~= "number" then return nil end
    for l = 1, lines do
        local okL, info = Try(sb.GetSkillLineInfo or sb.GetSpellBookSkillLineInfo, l)
        if okL and type(info) == "table" and type(info.itemIndexOffset) == "number" and type(info.numSpellBookItems) == "number" then
            for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                local okR, low = Try(sb.IsSpellBookItemLowRank, i, bank)
                local okP, passive = Try(sb.IsSpellBookItemPassive, i, bank)
                if okR and low == true and not (okP and passive == true) then
                    local okI, item = Try(sb.GetSpellBookItemInfo, i, bank)
                    local id = okI and type(item) == "table" and V(item.spellID) or nil
                    if type(id) == "number" then return i, id, bank end
                end
            end
        end
    end
    return nil
end

function P.FreeSlot()
    for slot = 72, 1, -1 do
        if not P.Slot(slot) then return slot end
    end
    return nil
end

local function PlaceAndRead(slot, pickup)
    ClearCursor()
    local ok, err = pcall(pickup)
    if not ok then ClearCursor() return "Fehler " .. tostring(err) end
    local okC, ct, cid = Try(rawget(_G, "GetCursorInfo"))
    local cursor = okC and (tostring(V(ct)) .. ":" .. tostring(V(cid))) or "?"
    local okP = pcall(PlaceAction, slot)
    ClearCursor()
    local s = P.Slot(slot)
    -- Feld wieder leeren
    if s then pcall(PickupAction, slot); ClearCursor() end
    return { cursor = cursor, placed = s and s.id or nil, ok = okP }
end

function P.Rank()
    if Peon.InCombat() then return Say(T("Nicht im Kampf.", "Not in combat.")) end
    local index, low, bank = P.FindLowRank()
    if not low then
        return Say(T("Kein niedriger Rang im Zauberbuch gefunden.", "No low rank found in the spell book."))
    end
    local slot = P.FreeSlot()
    if not slot then return Say(T("Kein leeres Feld zwischen 1 und 72.", "No empty slot between 1 and 72.")) end
    local r = { spell = low, slot = slot }
    local ab = rawget(_G, "C_ActionBar") or {}
    local okH, hi = Try(ab.IsHighestSpellRank, low)
    if okH then r.isHighest = V(hi) end   -- false muss false bleiben
    local sp = rawget(_G, "C_Spell") or {}
    local okN, name = Try(sp.GetSpellName, low)
    r.name = okN and V(name) or nil
    r.byId = PlaceAndRead(slot, function() sp.PickupSpell(low) end)
    r.byBook = PlaceAndRead(slot, function() C_SpellBook.PickupSpellBookItem(index, bank) end)
    local p = Store()
    p.rank = r

    Say(T("Rang prüfen mit ", "Rank check with ") .. tostring(r.name) .. " (" .. low .. T("), höchster Rang: ", "), highest rank: ") .. tostring(r.isHighest)
        .. T(", Feld ", ", slot ") .. slot)
    local function Line(label, x)
        if type(x) ~= "table" then return Say(label .. ": " .. tostring(x)) end
        local what = (x.placed == low) and T("alter Rang", "old rank")
            or (x.placed and T("anderer Rang ", "other rank ") .. tostring(x.placed)) or T("nichts", "nothing")
        Say(label .. ": " .. what .. T(" (Mauszeiger ", " (cursor ") .. x.cursor .. ")")
    end
    Line(T("Über die Zauber-ID", "By spell ID"), r.byId)
    Line(T("Über das Zauberbuch", "By spell book"), r.byBook)
    Say(T("Feld wieder geleert. Gespeichert in PeonClassBuddyDB.presetProbe.", "Slot cleared again. Saved in PeonClassBuddyDB.presetProbe."))
end

---------------------------------------------------------------------------
function P.Slash(rest)
    rest = (rest or ""):lower()
    local sub, arg = rest:match("^(%S*)%s*(.-)$")
    if sub == "wechsel" or sub == "switch" then
        P.Switch(arg == "ohne" or arg == "without")
    elseif sub == "rang" or sub == "rank" then
        P.Rank()
    else
        P.Overview()
    end
end
