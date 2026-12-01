-- Peon_Bags - Zones.lua
-- Bereiche (ab 0.12, Konzept Peon_Bags_Bereiche_und_Design.md): Sie gliedern das Fenster. Ein Bereich hat eine grosse
-- Ueberschrift zum Einklappen und enthaelt Kategorien (automatische und eigene). Kategorien ohne Bereich stehen oben,
-- die Bereiche darunter in ihrer Reihenfolge, getrennt durch eine duenne Linie.
--   PeonBagsDB.zones    = { { id = 1, name = "Handwerk" }, ... }   Reihenfolge wie angezeigt
--   PeonBagsDB.zoneCats = { [Abschnitt] = Bereich-id }               Abschnitt: c:<Kategorie>, g<id>, other, reagent ...
--   PeonBagsDB.<Fenster>ZonesOff = { [id] = true }                   abgewaehlt je Fenster (Kategorien werden lose)
-- Dazu die Menues der Ueberschriften (Rechtsklick) und "Alles in die Bank" (ab 0.12).

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod
if not mod then return end

function ns.Zones()
    if type(mod.db.zones) ~= "table" then mod.db.zones = {} end
    return mod.db.zones
end

local function ZoneCats()
    if type(mod.db.zoneCats) ~= "table" then mod.db.zoneCats = {} end
    return mod.db.zoneCats
end

function ns.ZoneByID(id)
    for i, z in ipairs(ns.Zones()) do
        if z.id == id then return z, i end
    end
end

-- Bereich eines Abschnitts (nur, wenn es ihn gibt)
function ns.ZoneOf(secKey)
    if secKey == nil then return nil end
    local id = ZoneCats()[secKey]
    return id and ns.ZoneByID(id) and id or nil
end

-- Anzahl der Abschnitte eines Bereichs (fuer "Einstellen")
function ns.CountZone(id)
    local n = 0
    for _, z in pairs(ZoneCats()) do if z == id then n = n + 1 end end
    return n
end

local function Changed() mod:Fire("CHANGED", "zones") end

local function CleanName(name)
    return strtrim((tostring(name or ""):gsub("|", "")))
end

local function Taken(name, exceptID)
    local fold = ns.Fold(name)
    for _, z in ipairs(ns.Zones()) do
        if z.id ~= exceptID and ns.Fold(z.name) == fold then return true end
    end
    return false
end

-- freier Name: "Neuer Bereich", "Neuer Bereich 2" ...
local function FreeName(base)
    base = CleanName(base)
    if base == "" then base = L.ZONE_NEW_NAME end
    if not Taken(base) then return base end
    for i = 2, 99 do
        local n = base .. " " .. i
        if not Taken(n) then return n end
    end
    return base .. " " .. math.random(100, 999)
end

-- Rueckgabe: neuer Bereich. Ein belegter Name bekommt eine Zahl.
function ns.AddZone(name)
    local id = 0
    for _, z in ipairs(ns.Zones()) do id = math.max(id, z.id) end
    local z = { id = id + 1, name = FreeName(name) }
    table.insert(ns.Zones(), z)
    Changed()
    return z
end

function ns.RenameZone(id, name)
    local z = ns.ZoneByID(id)
    name = CleanName(name)
    if not z or name == "" then return false end
    if Taken(name, id) then mod:Print(L.MSG_ZONE_EXISTS:format(name)) return false end
    z.name = name
    Changed()
    return true
end

-- Reihenfolge aller Bereiche mit "Allgemein" (id 0, ab 0.14). generalAt = Zahl der Bereiche vor Allgemein.
function ns.ZoneOrder()
    local zones = ns.Zones()
    local at = math.max(0, math.min(tonumber(mod.db.generalAt) or 0, #zones))
    local list = {}
    for i, z in ipairs(zones) do
        if i - 1 == at then list[#list + 1] = 0 end
        list[#list + 1] = z.id
    end
    if at >= #zones then list[#list + 1] = 0 end
    return list
end

-- Reihenfolge uebernehmen: Bereiche neu sortieren, Platz von Allgemein merken. Fehlende ids fallen weg.
local function SetOrder(list)
    local zones, byId = ns.Zones(), {}
    for _, z in ipairs(zones) do byId[z.id] = z end
    local new, at = {}, 0
    for _, id in ipairs(list) do
        if id == 0 then at = #new elseif byId[id] then new[#new + 1] = byId[id] end
    end
    for i = #zones, 1, -1 do zones[i] = nil end
    for i, z in ipairs(new) do zones[i] = z end
    mod.db.generalAt = at
end

local function IndexIn(list, id)
    for i, v in ipairs(list) do if v == id then return i end end
end

-- delta = -1 nach oben, 1 nach unten (id 0 = Allgemein)
function ns.MoveZone(id, delta)
    local list = ns.ZoneOrder()
    local i = IndexIn(list, id)
    local j = i and i + delta
    if not j or j < 1 or j > #list then return false end
    list[i], list[j] = list[j], list[i]
    SetOrder(list)
    Changed()
    return true
end

function ns.MoveZoneTo(id, targetID)
    local list = ns.ZoneOrder()
    if not ns.MoveInList(list, IndexIn(list, id), IndexIn(list, targetID)) then return false end
    SetOrder(list)
    Changed()
    return true
end

-- Bereich aufloesen: ohne Rueckfrage, die Kategorien werden lose und bleiben, wo sie sind
function ns.DissolveZone(id)
    local z, i = ns.ZoneByID(id)
    if not i then return false end
    local order = ns.ZoneOrder()
    table.remove(order, IndexIn(order, id))
    SetOrder(order)   -- Allgemein behaelt seinen Platz
    local cats = ZoneCats()
    for k, v in pairs(cats) do if v == id then cats[k] = nil end end
    for _, w in ipairs({ "bag", "bank", "guild" }) do
        local off = mod.db[w .. "ZonesOff"]
        if type(off) == "table" then off[id] = nil end
        local col = mod.db[w .. "Collapsed"]
        if type(col) == "table" then col["z:" .. id] = nil end
    end
    mod:Print(L.MSG_ZONE_DISSOLVED:format(z.name))
    Changed()
    return true
end

-- Abschnitt in einen Bereich legen (id nil = ohne Bereich)
function ns.SetZone(secKey, id)
    if secKey == nil then return false end
    if id ~= nil and not ns.ZoneByID(id) then return false end
    if ZoneCats()[secKey] == id then return false end
    ZoneCats()[secKey] = id
    Changed()
    return true
end

-- Vorlagen (ab 0.12): fertige Bereiche mit passenden Kategorien
ns.ZONE_TEMPLATES = {
    { key = "craft",   cats = { "c:trade", "c:reagent", "c:recipe", "c:gem" } },
    { key = "consume", cats = { "c:food", "c:potion", "c:bandage", "c:consumable", "c:ammo" } },
    { key = "misc",    cats = { "c:bag", "c:key", "c:misc", "c:junk", "other", "c:free" } },
}

function ns.ApplyTemplate(key)
    for _, t in ipairs(ns.ZONE_TEMPLATES) do
        if t.key == key then
            local z = ns.AddZone(L["ZONE_TPL_" .. key:upper()] or key)
            local cats = ZoneCats()
            for _, c in ipairs(t.cats) do cats[c] = z.id end
            Changed()
            return z
        end
    end
    return nil
end

-- Neuer Bereich mit diesem Abschnitt, danach gleich umbenennen (Ueberschrift wird zum Eingabefeld)
function ns.NewZoneWith(w, secKey)
    local z = ns.AddZone(L.ZONE_NEW_NAME)
    if secKey then ZoneCats()[secKey] = z.id; Changed() end
    if w and w.StartZoneRename then w:StartZoneRename(z.id) end
    return z
end

---------------------------------------------------------------------------
-- Menues (neue Menue-API des Spiels). items: { text, fn } | { text, sub = { ... } } | { text, checked = fn, fn }
-- | { text, radio = fn, fn } | { divider = true } | { title = text }; disabled = true graut aus.
-- ns.lastMenu haelt die Eintraege fest (fuer Tests und als Rueckfall ohne Menue-API).
---------------------------------------------------------------------------
function ns.ShowMenu(owner, items)
    ns.lastMenu = items
    local MU = rawget(_G, "MenuUtil")
    if type(MU) ~= "table" or type(MU.CreateContextMenu) ~= "function" then return false end
    local function Fill(root, list)
        for _, it in ipairs(list) do
            local e
            if it.divider then
                if root.CreateDivider then root:CreateDivider() end
            elseif it.title then
                if root.CreateTitle then root:CreateTitle(it.title) end
            elseif it.sub then
                e = root:CreateButton(it.text)
                Fill(e, it.sub)
            elseif it.checked then
                e = root:CreateCheckbox(it.text, it.checked, function() mod:Call("Menue", it.fn) end)
            elseif it.radio then
                e = root:CreateRadio(it.text, it.radio, function() mod:Call("Menue", it.fn) end)
            else
                e = root:CreateButton(it.text, function() mod:Call("Menue", it.fn) end)
            end
            if e and it.disabled and e.SetEnabled then pcall(e.SetEnabled, e, false) end
        end
    end
    local ok = pcall(MU.CreateContextMenu, owner, function(_, root) Fill(root, items) end)
    return ok
end

-- Abschnitt verschieben: Untermenue mit allen Bereichen und "ohne Bereich"
local function MoveItems(secKey)
    local cur = ns.ZoneOf(secKey)
    local sub = { { text = L.ZONE_NONE, radio = function() return ns.ZoneOf(secKey) == nil end,
                    fn = function() ns.SetZone(secKey, nil) end } }
    for _, z in ipairs(ns.Zones()) do
        local id = z.id
        sub[#sub + 1] = { text = z.name, radio = function() return ns.ZoneOf(secKey) == id end,
                          fn = function() ns.SetZone(secKey, id) end }
    end
    return sub, cur
end

local function TemplateItems(after)
    local list = {}
    for _, t in ipairs(ns.ZONE_TEMPLATES) do
        local key = t.key
        list[#list + 1] = { text = L["ZONE_TPL_" .. key:upper()] or key, fn = function()
            local z = ns.ApplyTemplate(key)
            if after then after(z) end
        end }
    end
    return list
end
ns.TemplateItems = TemplateItems

-- Menue einer Kategorie-Ueberschrift (Rechtsklick)
function ns.SectionMenuItems(w, h)
    local items = {}
    local move = ns.MoveTargetText and ns.MoveTargetText(w)
    if move and h.key then
        items[#items + 1] = { text = move, fn = function() ns.MoveSection(w, { h.key }) end }
        items[#items + 1] = { divider = true }
    end
    if h.key == "c:new" then
        items[#items + 1] = { text = L.NEW_SEEN, fn = function() ns.MarkAllSeen(w) end }
    end
    if h.key and w:ZonesUsable() then
        items[#items + 1] = { text = L.ZONE_NEW_WITH, fn = function() ns.NewZoneWith(w, h.key) end }
        local sub = MoveItems(h.key)
        items[#items + 1] = { text = L.ZONE_MOVE_TO, sub = sub }
        items[#items + 1] = { text = L.ZONE_TEMPLATE, sub = TemplateItems() }
    end
    if h.key then
        items[#items + 1] = { text = h.folded and L.MENU_EXPAND or L.MENU_COLLAPSE, fn = function() w:ToggleCollapse(h.key) end }
    end
    return items
end

-- Menue einer Bereich-Ueberschrift (Rechtsklick)
function ns.ZoneMenuItems(w, id)
    -- ab 0.13: Allgemein (id 0) hat ein kleines Menue
    if id == 0 then
        local items = {}
        local move = ns.MoveTargetText and ns.MoveTargetText(w)
        if move then
            items[#items + 1] = { text = move, fn = function() ns.MoveSection(w, w:ZoneSectionKeys(0)) end }
            items[#items + 1] = { divider = true }
        end
        local order = ns.ZoneOrder()
        local at = IndexIn(order, 0) or 1
        items[#items + 1] = { text = L.SETUP_UP, disabled = at <= 1, fn = function() ns.MoveZone(0, -1) end }
        items[#items + 1] = { text = L.SETUP_DOWN, disabled = at >= #order, fn = function() ns.MoveZone(0, 1) end }
        items[#items + 1] = { text = L.ZONE_NEW, fn = function() ns.NewZoneWith(w, nil) end }
        items[#items + 1] = { text = L.ZONE_TEMPLATE, sub = TemplateItems() }
        return items
    end
    local z, i = ns.ZoneByID(id)
    if not z then return {} end
    local items = {}
    local move = ns.MoveTargetText and ns.MoveTargetText(w)
    if move then
        items[#items + 1] = { text = move, fn = function() ns.MoveSection(w, w:ZoneSectionKeys(id)) end }
        items[#items + 1] = { divider = true }
    end
    local order = ns.ZoneOrder()
    local at = IndexIn(order, id) or i
    items[#items + 1] = { text = L.ZONE_RENAME, fn = function() w:StartZoneRename(id) end }
    items[#items + 1] = { text = L.SETUP_UP, disabled = at <= 1, fn = function() ns.MoveZone(id, -1) end }
    items[#items + 1] = { text = L.SETUP_DOWN, disabled = at >= #order, fn = function() ns.MoveZone(id, 1) end }
    items[#items + 1] = { text = L.ZONE_DISSOLVE, fn = function() ns.DissolveZone(id) end }
    return items
end

---------------------------------------------------------------------------
-- Alles in die Bank / in die Taschen (ab 0.12, Konzept 4.3): Gegenstaende eines Abschnitts oder Bereichs nacheinander
-- mit kurzer Pause verschieben. Nur bei offener Bank, nicht im Kampf, nicht in der gespeicherten Ansicht.
---------------------------------------------------------------------------
local STEP = 0.15

-- Text des Menueeintrags oder nil, wenn es gerade nicht geht
function ns.MoveTargetText(w)
    if not ns.bankOpen or InCombatLockdown() then return nil end
    if w.key == "bag" and not (ns.SavedActive and ns.SavedActive()) then return L.MOVE_TO_BANK end
    if w.key == "bank" then return L.MOVE_TO_BAGS end
    return nil
end

local function FreeIn(list)
    local n = 0
    for _, bag in ipairs(list) do n = n + ns.FreeSlots(bag) end
    return n
end

local function TargetFree(toBank)
    if toBank then
        local ids = {}
        for _, b in ipairs(ns.BankBags()) do if b.kind == "bank" then ids[#ids + 1] = b.id end end
        return FreeIn(ids)
    end
    return FreeIn(ns.BagIDs())
end

local job
function ns.MoveSection(w, keys)
    if job then return false end
    local toBank = w.key == "bag"
    local list = {}
    for _, k in ipairs(keys or {}) do
        for _, b in ipairs((w.secItems or {})[k] or {}) do
            if b and b.peonInfo and b.peonBag and b.peonSlot and not b.peonView then list[#list + 1] = b end
            for _, extra in ipairs(b and b.peonMergedWith or {}) do list[#list + 1] = extra end
        end
    end
    if #list == 0 then return false end
    job = { list = list, i = 0, n = 0, toBank = toBank }
    local C = ns.C()
    local CT = rawget(_G, "C_Timer")
    local function Finish(msg)
        job = nil
        if msg then mod:Print(msg) end
    end
    local function Step()
        if not job then return end
        if not ns.bankOpen then return Finish(L.MSG_MOVE_STOP) end
        if InCombatLockdown() then return Finish(L.MSG_MOVE_STOP) end
        job.i = job.i + 1
        local b = job.list[job.i]
        if not b then return Finish(L.MSG_MOVE_DONE:format(job.n)) end
        local info = ns.ItemInfo(b.peonBag, b.peonSlot)
        if info and not info.isLocked then
            if TargetFree(job.toBank) <= 0 then return Finish(job.toBank and L.MSG_BANK_FULL or L.MSG_BAGS_FULL) end
            ns.Try(C.UseContainerItem, b.peonBag, b.peonSlot)
            job.n = job.n + 1
        end
        if CT and type(CT.After) == "function" then CT.After(STEP, function() mod:Call("Verschieben", Step) end)
        else Step() end
    end
    Step()
    return true
end

function ns.MoveRunning() return job ~= nil end

---------------------------------------------------------------------------
-- Alles gesehen (ab 0.12, Konzept 4.8): Kategorie Neu leeren, ohne das Fenster zu schliessen
---------------------------------------------------------------------------
function ns.MarkAllSeen(w)
    local CN = rawget(_G, "C_NewItems")
    if CN and type(CN.ClearAll) == "function" then
        pcall(CN.ClearAll)
    elseif CN and type(CN.RemoveNewItem) == "function" then
        for _, list in pairs(ns.slots) do
            for _, b in pairs(list) do
                if b.peonIsNew then pcall(CN.RemoveNewItem, b.peonBag, b.peonSlot) end
            end
        end
    end
    for _, win in pairs(ns.windows or {}) do
        if win.keepNew then wipe(win.keepNew) end
        win.frozen = nil
    end
    for _, list in pairs(ns.slots) do for _, b in pairs(list) do b.peonIsNew = false end end
    if w and w.Refresh then w.Refresh() end
end
