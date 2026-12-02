-- Peon_Bags - Bags.lua
-- Modul, Einstellungen und gemeinsame Hilfen (Taschennummern, Gegenstandsdaten, Art, Suche,
-- Kampf-Warteschlange). Konzept: Peon_Bags_Konzept.md
--
-- Grundsaetze:
--   * Nichts von Blizzard ersetzen: nur hooksecurefunc / HookScript, Blizzard-Tabellen nur ergaenzen.
--   * Plaetze der Taschen und Bank sind Blizzards eigene Taschenknoepfe (ContainerFrameItemButtonTemplate).
--   * Solange Bagnon geladen ist, ersetzt Peon_Bags nichts (nur /peon bags).

local ADDON_NAME, ns = ...
local L = ns.L

if not Peon or (Peon.API or 0) < 7 then
    if Peon and Peon.Print then Peon.Print("Peon_Bags: " .. L.MSG_OLD_PEON) end
    return
end

-- Anordnungen (ab 0.5): Klassisch, Nach Art, Individuell. Ab 0.8 auch in der Gildenbank Individuell.
local LAYOUTS = { classic = true, type = true, custom = true }
-- Leere eigene Bereiche (ab 0.7): mit Hinweis in der Ueberschrift, mit einem Ablage-Platz, nur beim Ziehen
local EMPTY_MODES = { hint = true, slot = true, drag = true }

-- Vorauswahlen fuer den Reiter "Layout" (ab 0.7). Weicht eine Einstellung ab, heisst es "Individuell".
-- Spalten und die Breite je Abschnitt gehoeren nicht dazu.
-- Ab 0.11 gehoeren "Zeilen ausgleichen" (Balance) und "Stapeln" (Stack) dazu.
-- Ab 0.12 gehoert "Gleiche Gegenstaende zusammenfassen" (Merge) dazu, nur Kompakt schaltet es ein.
ns.PRESET_KEYS = { "Pack", "Fill", "Narrow", "Balance", "Stack", "FreeStack", "Empty", "AutoCols", "Merge" }
ns.PRESETS = {
    { key = "stacked",  Pack = false, Fill = false, Narrow = false, Balance = false, Stack = false, FreeStack = false, Empty = "hint", AutoCols = false, Merge = false },
    { key = "loose",    Pack = true,  Fill = false, Narrow = false, Balance = false, Stack = false, FreeStack = false, Empty = "hint", AutoCols = false, Merge = false },
    { key = "balanced", Pack = true,  Fill = true,  Narrow = true,  Balance = true,  Stack = true,  FreeStack = false, Empty = "drag", AutoCols = false, Merge = false },
    { key = "compact",  Pack = true,  Fill = true,  Narrow = true,  Balance = true,  Stack = true,  FreeStack = true,  Empty = "drag", AutoCols = true,  Merge = true },
}
-- Anordnung festhalten (ab 0.12): nie, solange die Maus im Fenster ist, bis zum Schliessen
local HOLD_MODES = { off = true, mouse = true, close = true }
local STYLES = { peon = true, blizzard = true }

-- Werte, die bei "Standardwerte" bleiben, aber zum Bags-Profil gehoeren (ab 0.12, Kern-API 30 keepInProfile).
-- Bis 0.11 standen sie in keepOnReset und galten damit fuer das ganze Konto.
local IN_PROFILE = { "groups", "groupItems", "catOrder", "zones", "zoneCats", "bagCatsOff", "bankCatsOff", "guildCatsOff",
                     "bagGroupsOff", "bankGroupsOff", "guildGroupsOff", "bagZonesOff", "bankZonesOff", "guildZonesOff",
                     "bagWidths", "bankWidths", "guildWidths", "generalAt" }

-- Automatische Kategorien in ihrer Standardreihenfolge (ab 0.5, Konzept Peon_Bags_Anordnung.md)
ns.CATS = { "new", "quest", "equip", "food", "potion", "bandage", "consumable", "trade", "reagent", "recipe",
            "gem", "ammo", "bag", "key", "misc", "junk", "free" }
-- bis 0.4: Kategorien von "Nach Art" (fuer die Uebernahme)
local OLD_CATS = { equip = true, consumable = true, food = true, potion = true, bandage = true, trade = true,
                   reagent = true, recipe = true, gem = true, ammo = true, bag = true, key = true,
                   quest = true, misc = true, junk = true, free = true }

-- Alte Anordnung "Taschenreihenfolge" / "Nach Art" in die neuen drei uebernehmen (einmal, layoutVer = 2).
-- Mit eigenen Bereichen wird Individuell daraus, sonst Klassisch bzw. Nach Art. "Neu" bleibt anfangs aus.
local function CopyValue(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = CopyValue(x) end
    return t
end

local function Migrate(_, acc)
    -- ab 0.12: "Abschnitte nicht verschieben" wird eine Auswahl (an = solange die Maus im Fenster ist).
    -- Andere Profile bekommen die bisher kontoweiten Werte (eigene Kategorien, Reihenfolge ...) als Kopie.
    local function Hold(t)
        if t.holdLayout == true then t.holdLayout = "mouse" elseif t.holdLayout == false then t.holdLayout = "off" end
    end
    -- ab 0.13 (layoutVer 4): leere eigene Kategorien unten beim Ziehen statt als Platz, Schnellfilter aus
    local function V4(t)
        if (acc.layoutVer or 0) >= 4 then return end
        for _, k in ipairs({ "bag", "bank", "guild" }) do
            if t[k .. "Empty"] == "slot" then t[k .. "Empty"] = "drag" end
        end
        if t.filterBar ~= nil then t.filterBar = false end
    end
    Hold(acc)
    V4(acc)
    if type(acc._profiles) == "table" then
        for _, prof in pairs(acc._profiles) do
            if type(prof) == "table" then
                Hold(prof)
                V4(prof)
                if (acc.layoutVer or 0) < 3 and next(prof) ~= nil then
                    for _, k in ipairs(IN_PROFILE) do
                        if prof[k] == nil and acc[k] ~= nil then prof[k] = CopyValue(acc[k]) end
                    end
                end
            end
        end
    end
    -- ab 0.11: Zeilen ausgleichen und Stapeln nur dort einschalten, wo bisher Ausgewogen oder Kompakt galt
    -- (Luecken fuellen und schmaler beide an), sonst bliebe eine gewaehlte Vorauswahl nicht erhalten
    for _, k in ipairs({ "bag", "bank", "guild" }) do
        if acc[k .. "Balance"] == nil and acc[k .. "Pack"] ~= nil then
            local on = acc[k .. "Pack"] ~= false and acc[k .. "Fill"] == true and acc[k .. "Narrow"] == true
            acc[k .. "Balance"], acc[k .. "Stack"] = on, on
        end
    end
    if (acc.layoutVer or 0) >= 2 then acc.layoutVer = 4 return end
    local hasGroups = type(acc.groups) == "table" and #acc.groups > 0
    local function Off(keepOld)
        local t = {}
        for _, c in ipairs(ns.CATS) do
            if not (keepOld and OLD_CATS[c]) then t[c] = true end
        end
        return t
    end
    for _, k in ipairs({ "bag", "bank", "guild" }) do
        local key, old = k .. "Layout", acc[k .. "Layout"]
        local groups = hasGroups and k ~= "guild"
        if old == "bags" then
            acc[key] = groups and "custom" or "classic"
            if groups then acc[k .. "CatsOff"] = Off(false) end
        elseif old == "type" then
            acc[key] = groups and "custom" or "type"
            acc[k .. "CatsOff"] = Off(true)
        end
    end
    acc.layoutVer = 4
end

local function CatList() local t = {} for i, c in ipairs(ns.CATS) do t[i] = c end return t end

-- Ab Kern-API 30 wandern eigene Kategorien, Bereiche und Auswahl je Fenster mit dem Profil. Mit aelterem Kern
-- bleiben sie wie bis 0.11 in keepOnReset (sonst wuerde "Standardwerte" sie loeschen).
local function KeepOnReset()
    local t = { pos = true, layoutVer = true }
    if (Peon.API or 0) < 30 then for _, k in ipairs(IN_PROFILE) do t[k] = true end end
    return t
end
local function KeepInProfile()
    local t = {}
    for _, k in ipairs(IN_PROFILE) do t[k] = true end
    return t
end

local mod = Peon:NewModule(ADDON_NAME, {
    key      = "bags",
    title    = "Bags",
    db       = "PeonBagsDB",
    defaults = {
        replace      = true,      -- Blizzard-Taschen und Bank ersetzen
        replaceGuild = true,      -- Gildenbank ersetzen
        bagCols      = 10,
        bagScale     = 100,
        bagLayout    = "classic",
        bagBar       = true,
        bankCols     = 14,
        bankScale    = 100,
        bankLayout   = "classic",
        guildCols    = 14,
        guildScale   = 100,
        guildLayout  = "classic",
        quality      = true,
        newGlow      = true,
        junk         = true,
        autoMerchant = true,
        autoBank     = true,
        autoMail     = true,
        autoAuction  = true,
        autoTrade    = true,
        autoGuild    = true,
        pos          = {},        -- [Fenster] = { x, y } linke obere Ecke in UIParent-Einheiten
        groups       = {},        -- eigene Kategorien (bis 0.11 "eigene Bereiche"), siehe Groups.lua
        groupItems   = {},        -- [Gegenstand] = eigene Kategorie
        -- ab 0.12: Bereiche gliedern das Fenster (Zones.lua)
        zones        = {},        -- { { id, name } } in ihrer Reihenfolge
        zoneCats     = {},        -- [Abschnitt] = Bereich
        generalAt    = 0,         -- ab 0.14: Zahl der Bereiche vor "Allgemein"
        bagZonesOff  = {}, bankZonesOff = {}, guildZonesOff = {},
        -- ab 0.5: je Fenster abgewaehlte Kategorien und Bereiche, eingeklappte Abschnitte
        bagCatsOff   = {}, bankCatsOff = {}, guildCatsOff = {},
        bagGroupsOff = {}, bankGroupsOff = {}, guildGroupsOff = {},   -- Gildenbank ab 0.8
        bagCollapsed = {}, bankCollapsed = {}, guildCollapsed = {},
        catOrder     = CatList(), -- gemeinsame Reihenfolge der Kategorien
        bagPack      = true, bankPack = true, guildPack = true,   -- ab 0.6: Abschnitte nebeneinander
        -- ab 0.7: Platz sparen (Reiter "Layout" in Einstellen), Standard ist die Vorauswahl "Ausgewogen"
        bagFill      = true, bankFill = true, guildFill = true,           -- Luecken frueherer Zeilen fuellen
        bagNarrow    = true, bankNarrow = true, guildNarrow = true,       -- grosse Abschnitte schmaler
        bagBalance   = true, bankBalance = true, guildBalance = true,     -- ab 0.11: Zeilen ausgleichen
        bagStack     = true, bankStack = true, guildStack = true,         -- ab 0.11: Abschnitte stapeln
        bagFreeStack = false, bankFreeStack = false, guildFreeStack = false, -- freie Plaetze als ein Platz
        bagEmpty     = "drag", bankEmpty = "drag", guildEmpty = "drag",   -- leere eigene Kategorien (ab 0.13 Standard: unten beim Ziehen)
        bagAutoCols  = false, bankAutoCols = false, guildAutoCols = false, -- Spaltenzahl automatisch
        bagMerge     = false, bankMerge = false, guildMerge = false,      -- ab 0.12: gleiche Gegenstaende als ein Platz
        bagShowCats  = true, bankShowCats = true, guildShowCats = true,  -- ab 0.16: Kategorien getrennt (Haekchen im Fenster)
        bagCatTitles = true, bankCatTitles = true, guildCatTitles = true, -- ab 0.17: Ueberschriften der Kategorien
        bagReagentOwn = false,    -- ab 0.21: Reagenzientasche als eigener Abschnitt (vorher immer), sonst mit den Taschen
        bagWidths    = {}, bankWidths = {}, guildWidths = {},             -- [Abschnitt] = Spalten
        setupTab     = "cats",                                           -- zuletzt gewaehlter Reiter
        setupFine    = false,                                            -- ab 0.19: "Feinheiten" im Reiter Layout offen
        keyWithBags  = false,     -- ab 0.10: Schluesselbund als Abschnitt im Taschenfenster statt eigenem Fenster
        holdLayout   = "mouse",   -- ab 0.10 an/aus, ab 0.12 off | mouse (solange die Maus im Fenster ist) | close
        -- ab 0.12: Aussehen, Schnellfilter, Fusszeile
        style        = "peon",    -- peon (wie Broker) | blizzard (wie bis 0.11), wirkt nach /reload
        transparency = 0,         -- Transparenz des Hintergrunds in Prozent
        filterBar    = false,     -- Schnellfilter unter der Suche (ab 0.13 Standard aus)
        bgStyle      = "brown",   -- ab 0.14: Hintergrund im Peon-Design: brown (wie Broker) | light | grey
        slotBg       = "plain",   -- ab 0.13: Hintergrund leerer Plaetze: plain (ohne Symbol) | icon (wie Blizzard)
        filterOff    = {},        -- [Filter] = true: Knopf ausgeblendet (new, quest, equip, z:<id>)
        footParts    = { gold = true },   -- Teile der Fusszeile: gold, free, vendor, market
        footCurrencies = {},      -- Waehrungen in der Fusszeile (Nummern)
        layoutVer    = 4,
    },
    ranges = {
        bagCols = { 6, 24, 1 }, bankCols = { 6, 24, 1 }, guildCols = { 6, 24, 1 },
        bagScale = { 50, 200, 5 }, bankScale = { 50, 200, 5 }, guildScale = { 50, 200, 5 },
        transparency = { 0, 90, 5 },
    },
    choices  = { bagLayout = LAYOUTS, bankLayout = LAYOUTS, guildLayout = LAYOUTS,
                 bagEmpty = EMPTY_MODES, bankEmpty = EMPTY_MODES, guildEmpty = EMPTY_MODES,
                 setupTab = { cats = true, zones = true, layout = true, look = true },   -- ab 0.19 alle vier Reiter
 holdLayout = HOLD_MODES, style = STYLES,
                 slotBg = { plain = true, icon = true }, bgStyle = { brown = true, light = true, grey = true } },
    migrate  = Migrate,
    keepOnReset = KeepOnReset(),
    keepInProfile = KeepInProfile(),
    onSlash  = function(m, cmd)
        if cmd == "optionen" or cmd == "options" or cmd == "config" then
            m:OpenOptions()
        else
            ns.ToggleBags()
        end
    end,
})
ns.mod = mod

---------------------------------------------------------------------------
-- Kleine Hilfen
---------------------------------------------------------------------------
function ns.C() return rawget(_G, "C_Container") or {} end

function ns.Num(v) return type(v) == "number" and v == v end

-- sicherer Aufruf einer Funktion, die es vielleicht nicht gibt
function ns.Try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local r = { pcall(fn, ...) }
    if not r[1] then return nil end
    return unpack(r, 2, table.maxn(r))
end

function ns.NumSlots(bag)
    local n = ns.Try(ns.C().GetContainerNumSlots, bag)
    return ns.Num(n) and n or 0
end

function ns.FreeSlots(bag)
    local n = ns.Try(ns.C().GetContainerNumFreeSlots, bag)
    return ns.Num(n) and n or 0
end

-- Art einer Tasche (0 = normal, sonst z. B. Kraeutertasche): passt nicht jeder Gegenstand hinein (ab 0.7)
function ns.BagFamily(bag)
    local _, fam = ns.Try(ns.C().GetContainerNumFreeSlots, bag)
    return ns.Num(fam) and fam or 0
end

-- Gegenstand am Mauszeiger? (ab 0.7, fuer leere Bereiche "nur beim Ziehen")
function ns.CursorItem()
    local f = rawget(_G, "GetCursorInfo")
    if type(f) ~= "function" then return false end
    local ok, kind = pcall(f)
    return ok and kind == "item"
end

-- Taschen: 0 bis letzte normale Tasche; Reagenzientasche getrennt (Forever: 0-4 und 5)
function ns.BagIDs()
    local last = tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4
    local ids = {}
    for b = 0, last do ids[#ids + 1] = b end
    return ids
end

-- Reagenzientasche als eigener Abschnitt (ab 0.21, Wunsch KarloDerBaer: Standard aus, einstellbar im Reiter Layout)
function ns.ReagentSeparate()
    return mod.db and mod.db.bagReagentOwn == true or false
end

function ns.ReagentBagID()
    local E = rawget(_G, "Enum")
    local id = type(E) == "table" and type(E.BagIndex) == "table" and E.BagIndex.ReagentBag or nil
    if ns.Num(id) then return id end
    local total = tonumber(rawget(_G, "NUM_TOTAL_EQUIPPED_BAG_SLOTS"))
    local last = tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4
    if total and total > last then return total end
    return nil
end

-- Schluesselbund (ab 0.8): Forever meldet KEYRING_CONTAINER = Enum.BagIndex.Keyring = -1 mit 32 Plaetzen
-- (gesehen 25.11.2026), Classic -2. Bis 0.7 zaehlte er nicht zu den Taschen: Blizzards eigenes Schluesselbund-
-- Fenster blieb dann offen, grau ueberlagert, nicht anklickbar und nicht verschiebbar.
-- Gibt es weder die Konstante noch Enum.BagIndex.Keyring, hat das Spiel keinen Schluesselbund (nil).
function ns.KeyringID()
    local k = rawget(_G, "KEYRING_CONTAINER")
    if ns.Num(k) then return k end
    local E = rawget(_G, "Enum")
    local id = type(E) == "table" and type(E.BagIndex) == "table" and (E.BagIndex.Keyring or E.BagIndex.KeyRing) or nil
    return ns.Num(id) and id or nil
end

function ns.IsInventoryBag(bag)
    if not ns.Num(bag) then return false end
    local last = tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4
    if bag >= 0 and bag <= last then return true end
    return bag == ns.ReagentBagID() or bag == ns.KeyringID()
end

-- Bank: aus Enum.BagIndex (Namen mit "bank"), sonst die klassische Belegung.
-- Rueckgabe: Liste { id, kind = "bank" | "reagent" | "account" } (nach Nummer sortiert, ohne Pruefung der Plaetze)
function ns.BankBags()
    if ns.bankBags then return ns.bankBags end
    local res, seen = {}, {}
    local E = rawget(_G, "Enum")
    local bi = type(E) == "table" and E.BagIndex or nil
    if type(bi) == "table" then
        for name, id in pairs(bi) do
            if type(name) == "string" and ns.Num(id) and not seen[id] then
                local n = name:lower()
                if n:find("bank") then
                    seen[id] = true
                    local kind = "bank"
                    if n:find("account") or n:find("warband") then kind = "account"
                    elseif n:find("reagent") then kind = "reagent" end
                    res[#res + 1] = { id = id, kind = kind }
                end
            end
        end
    end
    if #res == 0 then
        res[1] = { id = -1, kind = "bank" }
        local first = (tonumber(rawget(_G, "NUM_TOTAL_EQUIPPED_BAG_SLOTS")) or 4) + 1
        for b = first, first + 6 do res[#res + 1] = { id = b, kind = "bank" } end
    end
    -- Der Schluesselbund gehoert nie zur Bank (ab 0.8): Er traegt in Forever die Nummer -1, die in anderen
    -- Spielversionen das Hauptfach der Bank hat (auch die klassische Belegung oben).
    local key = ns.KeyringID()
    if key then
        for i = #res, 1, -1 do if res[i].id == key then table.remove(res, i) end end
    end
    -- Hauptfach (-1) zuerst, dann nach Nummer
    table.sort(res, function(a, b)
        if (a.id < 0) ~= (b.id < 0) then return a.id < 0 end
        return math.abs(a.id) < math.abs(b.id)
    end)
    ns.bankBags = res
    return res
end

function ns.IsBankBag(bag)
    for _, b in ipairs(ns.BankBags()) do if b.id == bag then return true end end
    return false
end

-- Gegenstand in einem Platz (Tabelle wie C_Container.GetContainerItemInfo, nil = leer)
function ns.ItemInfo(bag, slot)
    local info = ns.Try(ns.C().GetContainerItemInfo, bag, slot)
    if type(info) == "table" and info.itemID then return info end
    return nil
end

-- Name aus dem Link ("[Name]"), sonst vom Spiel
function ns.ItemName(info)
    if not info then return nil end
    local link = info.hyperlink
    if type(link) == "string" then
        local n = link:match("%[(.-)%]")
        if n and n ~= "" then return n end
    end
    local CI = rawget(_G, "C_Item")
    local n = CI and ns.Try(CI.GetItemInfo, info.itemID)
    return n
end

---------------------------------------------------------------------------
-- Art eines Gegenstands (automatische Kategorien, ab 0.5)
---------------------------------------------------------------------------
ns.CAT_TITLE = {}
for _, c in ipairs(ns.CATS) do ns.CAT_TITLE[c] = L["CAT_" .. c:upper()] end

-- Klassen-Nummern des Spiels (Enum.ItemClass): 0 Verbrauch, 1 Behaelter, 2 Waffe, 3 Edelstein, 4 Ruestung,
-- 5 Reagenz, 6 Projektil, 7 Handwerkswaren, 8 Verbesserung, 9 Rezept, 11 Koecher, 12 Quest, 13 Schluessel,
-- 15 Verschiedenes, 19 Beruf
local CLASS_CAT = { [1] = "bag", [2] = "equip", [3] = "gem", [4] = "equip", [5] = "reagent", [6] = "ammo",
                    [7] = "trade", [8] = "trade", [9] = "recipe", [11] = "ammo", [13] = "key", [19] = "trade" }
-- Verbrauchbares (Klasse 0) nach Unterklasse: 1 Trank, 2 Elixier, 3 Flaeschchen, 5 Essen und Trinken, 7 Verband
local CONSUMABLE_SUB = { [1] = "potion", [2] = "potion", [3] = "potion", [5] = "food", [7] = "bandage" }

-- Rueckgabe: Klasse, Unterklasse
function ns.ItemClass(itemID)
    local CI = rawget(_G, "C_Item")
    local fn = CI and CI.GetItemInfoInstant or rawget(_G, "GetItemInfoInstant")
    local r = { ns.Try(fn, itemID) }
    return r[6], r[7]
end

-- Kategorie eines Platzes, off = abgewaehlte Kategorien, nil = keine (steht unter "Uebrige").
-- Reihenfolge: Neu, Quest, Muell, dann die Art. Ist eine Kategorie abgewaehlt, gilt die naechste passende,
-- ein Trank ohne "Traenke und Elixiere" zum Beispiel unter "Verbrauchbares".
-- quest = true, wenn das Spiel den Gegenstand als Quest-Gegenstand meldet. isNew = neu erhalten.
function ns.Category(info, quest, isNew, off)
    off = off or {}
    local function ok(c) return c ~= nil and not off[c] end
    if not info then return ok("free") and "free" or nil end
    if isNew and ok("new") then return "new" end
    local cls, sub = ns.ItemClass(info.itemID)
    if quest or cls == 12 then
        if ok("quest") then return "quest" end
    end
    if info.quality == 0 and not info.hasNoValue and ok("junk") then return "junk" end
    if cls == 12 then return nil end
    if cls == 0 then
        local c = CONSUMABLE_SUB[sub]
        if ok(c) then return c end
        return ok("consumable") and "consumable" or nil
    end
    local c = cls and CLASS_CAT[cls] or "misc"
    return ok(c) and c or nil
end

-- gemeinsame Reihenfolge der Kategorien: jede genau einmal, unbekannte fallen weg, neue kommen hinten an
function ns.CatOrder()
    local order, seen, res, known = mod.db.catOrder, {}, {}, {}
    for _, c in ipairs(ns.CATS) do known[c] = true end
    for _, c in ipairs(type(order) == "table" and order or {}) do
        if known[c] and not seen[c] then seen[c] = true; res[#res + 1] = c end
    end
    for _, c in ipairs(ns.CATS) do
        if not seen[c] then res[#res + 1] = c end
    end
    mod.db.catOrder = res
    return res
end

-- Element einer Liste an die Stelle eines anderen schieben: nach unten gezogen dahinter, nach oben davor (ab 0.6)
function ns.MoveInList(list, i, j)
    if not i or not j or i == j then return false end
    local v = table.remove(list, i)
    table.insert(list, j, v)
    return true
end

-- Kategorie per Ziehen an der Ueberschrift auf die Stelle einer anderen legen (ab 0.6)
function ns.MoveCatTo(cat, target)
    local list = ns.CatOrder()
    local i, j
    for k, c in ipairs(list) do
        if c == cat then i = k end
        if c == target then j = k end
    end
    if not ns.MoveInList(list, i, j) then return false end
    mod:Fire("CHANGED", "catOrder")
    return true
end

-- delta = -1 nach oben, 1 nach unten
function ns.MoveCat(cat, delta)
    local list = ns.CatOrder()
    for i, c in ipairs(list) do
        if c == cat then
            local j = i + delta
            if j < 1 or j > #list then return false end
            list[i], list[j] = list[j], list[i]
            mod:Fire("CHANGED", "catOrder")
            return true
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Suche: Namensteil, Gross/klein und Umlaute egal
---------------------------------------------------------------------------
local FOLD = { ["ä"] = "a", ["ö"] = "o", ["ü"] = "u", ["ß"] = "ss", ["Ä"] = "a", ["Ö"] = "o", ["Ü"] = "u",
               ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["á"] = "a", ["à"] = "a" }
function ns.Fold(s)
    if type(s) ~= "string" then return "" end
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    for k, v in pairs(FOLD) do s = s:gsub(k, v) end
    return s:lower()
end

ns.search, ns.searchRaw = "", ""
function ns.Matches(info)
    if ns.search == "" then return true end
    if not info then return false end
    local name = ns.ItemName(info)
    return ns.Fold(name):find(ns.search, 1, true) ~= nil
end

function ns.SetSearch(text)
    ns.searchRaw = text or ""
    text = ns.Fold(strtrim(text or ""))
    if text == ns.search then return end
    ns.search = text
    if ns.OnSearch then ns.OnSearch() end
end

---------------------------------------------------------------------------
-- Kampf: was im Kampf nicht geht, wird danach nachgeholt
---------------------------------------------------------------------------
ns.queue = {}
local combatHint = false
function ns.Locked(frame)
    if not InCombatLockdown() then return false end
    if not frame then return true end
    local ok, p = pcall(frame.IsProtected, frame)
    return ok and p and true or false
end

function ns.Defer(key, fn)
    ns.queue[key] = fn
    if not combatHint then combatHint = true; mod:Dbg("im Kampf vorgemerkt: " .. key) end
end

mod:On("COMBAT_END", function()
    combatHint = false
    local q = ns.queue
    ns.queue = {}
    for key, fn in pairs(q) do mod:Call("Nachholen " .. key, fn) end
end)

---------------------------------------------------------------------------
-- Fenster-Art des Spiels (PLAYER_INTERACTION_MANAGER_FRAME_SHOW/HIDE)
---------------------------------------------------------------------------
function ns.PIT(name, fallback)
    local E = rawget(_G, "Enum")
    local t = type(E) == "table" and E.PlayerInteractionType or nil
    local v = type(t) == "table" and t[name] or nil
    return ns.Num(v) and v or fallback
end

-- Bagnon (oder ein anderes Taschen-Addon) geladen? Dann ersetzt Peon_Bags nichts.
function ns.BagnonLoaded()
    return Peon.IsAddOnLoaded("Bagnon") and true or false
end

function ns.Replacing()
    return mod.db and mod.db.replace and not ns.BagnonLoaded()
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
mod:On("INIT", function()
    if ns.CreateOptions then mod:Call("Optionen", ns.CreateOptions) end
end)

mod:On("LOGIN", function()
    if ns.BagnonLoaded() and mod.db.replace then mod:Print(L.MSG_BAGNON) end
    if ns.InitInventory then mod:Call("Taschen", ns.InitInventory) end
    if ns.InitKeyring then mod:Call("Schluesselbund", ns.InitKeyring) end
    if ns.InitBank then mod:Call("Bank", ns.InitBank) end
    if ns.InitGuild then mod:Call("Gildenbank", ns.InitGuild) end
    -- Symbol fuer Peon_Panel (Bags hat keinen Minimap-Button)
    if mod.NewLauncher then
        local function Slots()
            local free, total = 0, 0
            for _, bag in ipairs(ns.BagIDs()) do
                free = free + ns.FreeSlots(bag)
                total = total + ns.NumSlots(bag)
            end
            return free, total
        end
        mod:NewLauncher({
            icon = "Interface\\Icons\\INV_Misc_Bag_08",
            onClick = function() ns.ToggleBags() end,
            onTooltip = function(_, tooltip) tooltip:AddLine(L.FREE:format(Slots()), 1, 1, 1) end,
            texts = {
                { key = "free", label = L.TEXT_FREE_LABEL, get = function() return L.TEXT_FREE:format((Slots())) end },
                { key = "used", label = L.TEXT_USED_LABEL, get = function()
                    local free, total = Slots()
                    return ("%d/%d"):format(total - free, total)
                end },
            },
            defaultText = "free",
        })
    end
end)

---------------------------------------------------------------------------
-- Vorauswahlen (ab 0.7)
---------------------------------------------------------------------------
-- Vorauswahl eines Fensters, "custom" = Individuell. Ab 0.8 gilt das fuer alle drei Fenster gleich.
function ns.CurrentPreset(key)
    local db = mod.db
    for _, p in ipairs(ns.PRESETS) do
        local same = true
        for _, k in ipairs(ns.PRESET_KEYS) do
            local v = db[key .. k]
            if type(p[k]) == "boolean" then v = v and true or false end
            if v ~= p[k] then same = false break end
        end
        if same then return p.key end
    end
    return "custom"
end

function ns.ApplyPreset(key, presetKey)
    for _, p in ipairs(ns.PRESETS) do
        if p.key == presetKey then
            for _, k in ipairs(ns.PRESET_KEYS) do mod.db[key .. k] = p[k] end
            mod:Fire("CHANGED", key .. "Preset")
            return true
        end
    end
    return false
end

-- Mauszeiger nimmt einen Gegenstand auf oder legt ihn ab: Fenster mit "nur beim Ziehen" neu anordnen
local cursorItem = false
local function OnCursor()
    local now = ns.CursorItem()
    if now == cursorItem then return end
    cursorItem = now
    for key, w in pairs(ns.windows or {}) do
        if w.useGroups and w.Refresh and w:IsShown() and (mod.db[key .. "Empty"] == "drag" or mod.db[key .. "ShowCats"] == false
                or mod.db[key .. "CatTitles"] == false) then
            mod:Call("Ziehen", w.Refresh)
        end
    end
end
mod:On("LOGIN", function()
    for _, e in ipairs({ "CURSOR_CHANGED", "CURSOR_UPDATE" }) do
        pcall(mod.RegisterEvent, mod, e, OnCursor)
    end
end)
ns.OnCursor = OnCursor

-- Anordnung festhalten (ab 0.12): "off", "mouse" oder "close"
function ns.HoldMode()
    local v = mod.db and mod.db.holdLayout
    if v == true or v == nil then return "mouse" end
    if v == false then return "off" end
    return HOLD_MODES[v] and v or "mouse"
end

-- Peon-Design (ab 0.12): gilt ab dem Laden, ein Wechsel wirkt nach /reload
function ns.PeonStyle()
    if ns.styleAtLoad == nil then ns.styleAtLoad = (mod.db and mod.db.style or "peon") ~= "blizzard" end
    return ns.styleAtLoad
end

-- Eine geaenderte Einstellung ordnet neu (ab 0.10). Nur das Zuordnen eines Gegenstands zu einer eigenen
-- Kategorie (groupItems) ist Umraeumen: Dabei bleibt die Anordnung fest, solange das Fenster offen ist.
local function ApplyAll(key)
    if key == "style" and ns.PeonStyle() ~= (mod.db.style ~= "blizzard") then mod:Print(L.MSG_STYLE_RELOAD) end
    for _, w in pairs(ns.windows or {}) do
        if key ~= "groupItems" then w.frozen = nil end
        if w.Apply then mod:Call("Anwenden", w.Apply, w) end
    end
    if ns.UpdateReplace then mod:Call("Ersetzen", ns.UpdateReplace) end
end
ns.ApplyAll = ApplyAll
mod:On("CHANGED", ApplyAll)
mod:On("RESET", ApplyAll)

if Peon.SetFeedbackAreas then
    Peon.SetFeedbackAreas(ADDON_NAME, { "Taschen", "Bank", "Gildenbank", "Anordnung", "Einstellen", "Kategorien", "Bereiche", "Suche", "Plätze",
        "Öffnen/Schließen", "Taschenleiste", "Optionen", "Schnellfilter", "Fußzeile", "Aussehen", "Profile" })
end
