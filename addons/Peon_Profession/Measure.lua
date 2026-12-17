-- Peon_Profession - Measure.lua
-- Liest beim Oeffnen des Berufsfensters die erlernten Rezepte mit Farbe und Material (je Charakter in mod.db.known).
-- Bis 0.11.0 mass es dazu Farben und Punkte je Rezept (colors, ups), verglich sie mit den Routen (/prof messungen)
-- und meldete Meilensteine des Guides mit Ton. Das ist ab 0.12.0 mit den Guides entfernt (KarloDerBaer, 17.12.2026),
-- die gemessenen Werte bleiben ungenutzt gespeichert.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local M = {}
ns.Measure = M

M.SETTLE = 0.4     -- ab 0.4.1: Sekunden Ruhe im Berufsfenster, bevor die Rezepte gelesen werden

local function Num(v) return type(v) == "number" and not Peon.IsSecret(v) end
local function TS() return rawget(_G, "C_TradeSkillUI") end

-- Offener Beruf: Schluessel (Skill-Linie), Stufe, Hoechstwert. nil bei fremden, Gilden- oder NPC-Berufen.
function M.OpenProfession()
    local ts = TS()
    if not ts then return nil end
    for _, f in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsNPCCrafting" }) do
        if ts[f] then
            local ok, v = pcall(ts[f])
            if ok and v then return nil end
        end
    end
    -- Ab 0.2.1: jede Quelle einzeln versuchen (eine leere Angabe des Kind-Berufs verdeckte sonst den Grundberuf),
    -- als Rueckfall der Titel des Berufsfensters ("Kochkunst"). Stufe notfalls aus GetProfessions.
    local key, info, any
    for _, f in ipairs({ "GetChildProfessionInfo", "GetBaseProfessionInfo" }) do
        if not key and ts[f] then
            local ok, i = pcall(ts[f])
            if ok and type(i) == "table" then
                if not any and Num(i.skillLevel) then any = i end
                key = (ns.PROFS[i.professionID] and i.professionID) or (ns.PROFS[i.parentProfessionID] and i.parentProfessionID)
                    or ns.KeyForName(i.professionName) or ns.KeyForName(i.parentProfessionName)
                if key then info = i end
            end
        end
    end
    if not key then key = ns.KeyForName(M.WindowTitle()) end
    if not key then return nil end
    info = info or any or {}
    local skill = Num(info.skillLevel) and info.skillLevel or nil
    local max = Num(info.maxSkillLevel) and info.maxSkillLevel or nil
    if not skill or not max then
        ns.ReadProfessions()
        local cur = ns.current and ns.current[key]
        if cur then skill, max = skill or cur.skill, max or cur.max end
    end
    return key, skill, max
end

-- Titel des Berufsfensters (Name des Berufs), nil ohne Fenster
function M.WindowTitle()
    local f = rawget(_G, "ProfessionsFrame")
    local tc = type(f) == "table" and rawget(f, "TitleContainer")
    local t = type(tc) == "table" and rawget(tc, "TitleText")
    if type(t) == "table" and t.GetText then
        local ok, s = pcall(t.GetText, t)
        if ok and type(s) == "string" and not Peon.IsSecret(s) then return s end
    end
    return nil
end

-- Fuer /prof pruefen: was das Spiel zum offenen Beruf sagt
function M.ProbeLines()
    local out = {}
    local ts = TS()
    for _, f in ipairs({ "GetChildProfessionInfo", "GetBaseProfessionInfo" }) do
        local s = f .. ": fehlt"
        if ts and ts[f] then
            local ok, i = pcall(ts[f])
            if ok and type(i) == "table" then
                s = ("%s: id=%s name=%s parent=%s/%s Stufe=%s/%s"):format(f, tostring(i.professionID), tostring(i.professionName),
                    tostring(i.parentProfessionID), tostring(i.parentProfessionName), tostring(i.skillLevel), tostring(i.maxSkillLevel))
            else
                s = f .. ": nichts"
            end
        end
        out[#out + 1] = s
    end
    out[#out + 1] = "Titel: " .. tostring(M.WindowTitle())
    local key, skill, max = M.OpenProfession()
    local n = 0
    for _ in pairs(key and mod.db.known[key] or {}) do n = n + 1 end
    -- ab 0.4.1: kann das Spiel sagen, zu welchem Beruf ein Rezept gehoert?
    out[#out + 1] = ("Rezept-Pruefung: GetProfessionInfoByRecipeID %s, GetTradeSkillLineForRecipe %s, zuletzt %s fremde verworfen")
        :format(ts and ts.GetProfessionInfoByRecipeID and "da" or "fehlt", ts and ts.GetTradeSkillLineForRecipe and "da" or "fehlt",
            tostring(M.foreign or 0))
    out[#out + 1] = ("Erkannt: Beruf %s, Stufe %s/%s, gemerkte Rezepte %d"):format(tostring(key), tostring(skill), tostring(max), n)
    return out
end

-- Ein Rezept lesen: { out, n, m = { id, q, ... }, c, name } (nur Pflicht-Grundmaterial)
function M.ReadRecipe(id, info)
    local ts = TS()
    local rec = { c = info and Num(info.relativeDifficulty) and info.relativeDifficulty or nil, name = info and info.name }
    if ts and ts.GetRecipeSchematic then
        local ok, s = pcall(ts.GetRecipeSchematic, id, false)
        if ok and type(s) == "table" then
            if Num(s.outputItemID) and s.outputItemID > 0 then rec.out = s.outputItemID end
            local n = Num(s.quantityMin) and s.quantityMin > 0 and s.quantityMin or 1
            if Num(s.quantityMax) and s.quantityMax > n then n = (n + s.quantityMax) / 2 end
            rec.n = n
            local m = {}
            for _, slot in ipairs(type(s.reagentSlotSchematics) == "table" and s.reagentSlotSchematics or {}) do
                local basic = slot.reagentType == nil or slot.reagentType == 1
                    or (Enum and Enum.CraftingReagentType and slot.reagentType == Enum.CraftingReagentType.Basic)
                local r = type(slot.reagents) == "table" and slot.reagents[1]
                if slot.required ~= false and basic and r and Num(r.itemID) then
                    m[#m + 1] = r.itemID
                    m[#m + 1] = tonumber(slot.quantityRequired) or 1
                end
            end
            if #m > 0 then rec.m = m end
        end
    end
    return rec
end

-- ab 0.4.1: Gehoert das Rezept zum Beruf? Beim Wechsel im Berufsfenster (etwa von Gifte zu Kochkunst) meldet das Spiel
-- schon den neuen Beruf, die Rezeptliste ist aber noch die alte. So landeten Gifte unter Kochkunst. Rueckgabe: true, false (sicher ein anderer Beruf) oder nil (unbekannt).
local function Matches(key, id, name)
    if Num(id) and id == key then return true end
    if type(name) == "string" and not Peon.IsSecret(name) and name ~= "" then
        if ns.KeyForName(name) == key then return true end
        local p, low = ns.PROFS[key], name:lower()
        if p and (low:find(p.de:lower(), 1, true) or low:find(p.en:lower(), 1, true)) then return true end
    end
    return false
end

function M.Belongs(recipeID, key)
    local ts = TS()
    if not ts then return nil end
    local seen = false
    if ts.GetProfessionInfoByRecipeID then
        local ok, i = pcall(ts.GetProfessionInfoByRecipeID, recipeID)
        if ok and type(i) == "table" and (Num(i.professionID) or Num(i.parentProfessionID)) then
            seen = true
            if Matches(key, i.professionID, i.professionName) or Matches(key, i.parentProfessionID, i.parentProfessionName) then
                return true
            end
        end
    end
    if ts.GetTradeSkillLineForRecipe then
        local ok, line, name, parent = pcall(ts.GetTradeSkillLineForRecipe, recipeID)
        if ok and (Num(line) or Num(parent)) then
            seen = true
            if Matches(key, line, name) or Matches(key, parent) then return true end
        end
    end
    if seen then return false end
    return nil
end

-- Alle erlernten Rezepte des offenen Berufs lesen
function M.ReadAll()
    local ts = TS()
    if not (ts and ts.GetAllRecipeIDs and ts.GetRecipeInfo) then return 0 end
    local key, skill = M.OpenProfession()
    if not key then return 0 end
    local ok, ids = pcall(ts.GetAllRecipeIDs)
    if not ok or type(ids) ~= "table" then return 0 end
    local known = mod.db.known
    known[key] = type(known[key]) == "table" and known[key] or {}
    local list, n = known[key], 0
    -- ab 0.4.1: fremde Rezepte, die frueher hier gelandet sind, wieder entfernen
    M.foreign = 0
    for id in pairs(list) do
        if M.Belongs(id, key) == false then list[id] = nil; M.foreign = M.foreign + 1 end
    end
    for _, id in ipairs(ids) do
        if Num(id) and M.Belongs(id, key) == false then
            M.foreign = M.foreign + 1
            id = nil
        end
        if Num(id) then
            local oki, info = pcall(ts.GetRecipeInfo, id)
            -- ab 0.2.1 wie Broker: erlernt, solange das Spiel nicht ausdruecklich "nicht erlernt" meldet
            if oki and type(info) == "table" and info.learned ~= false and not info.isDummyRecipe and not info.isRecraft then
                local rec = M.ReadRecipe(id, info)
                list[id] = rec
                n = n + 1
            end
        end
    end
    if ns.Codex then ns.Codex.Learned(key, list) end   -- ab 0.5.0: fuer den Codex, alle Charaktere
    if ns.Cooldowns then mod:Call("Abklingzeiten", ns.Cooldowns.Scan, key, list) end   -- ab 0.15.0
    if ns.Friends then ns.Friends.OwnChanged() end      -- ab 0.6.0: neuer Stand fuer Freunde
    M.key, M.skill = key, skill
    M.readAt = GetTime and GetTime() or 0   -- ab 0.8.1: Craft.ReadAll liest nicht gleich noch einmal
    mod:Dbg(("Berufe: %d Rezepte gelesen (%s, Stufe %s, %d fremde verworfen)"):format(n, tostring(key), tostring(skill), M.foreign))
    return n
end

-- ab 0.4.1: /prof vergessen: gemerkte Rezepte dieses Charakters loeschen, beim naechsten Oeffnen neu lesen
function M.Forget()
    local n = 0
    for _, list in pairs(mod.db.known) do
        if type(list) == "table" then for _ in pairs(list) do n = n + 1 end end
    end
    wipe(mod.db.known)
    if ns.Codex then ns.Codex.ForgetMe() end   -- ab 0.5.0
    if ns.Cooldowns then ns.Cooldowns.ForgetMe() end   -- ab 0.15.0
    mod:Print(L.FORGET_DONE:format(n))
    if ns.Window and ns.Window.IsOpen() then ns.Window.Refresh() end
    return n
end

-- Stufe geaendert: Fenster und Leiste von Peon_Panel neu zeichnen
function M.OnSkills()
    if ns.Window and ns.Window.IsOpen() then ns.Window.Refresh() end
    if ns.RefreshLauncher then ns.RefreshLauncher() end   -- Stufe in der Leiste von Peon_Panel
end

function M.OnShow()
    mod:Call("Berufsfenster lesen", M.ReadAll)
    if ns.CraftBar then ns.CraftBar.Update() end
    if ns.Window and ns.Window.IsOpen() then ns.Window.Refresh() end
end

function M.Init()
    pcall(mod.RegisterEvent, mod, "TRADE_SKILL_SHOW", function() M.OnShow() end)
    pcall(mod.RegisterEvent, mod, "TRADE_SKILL_LIST_UPDATE", function()
        -- kommt oft hintereinander. Ab 0.4.1 erst lesen, wenn eine Weile Ruhe ist: Vorher las die Sperre "einmal je
        -- Sekunde" beim Wechsel des Berufs mitten im Umbau und verschluckte das Lesen danach.
        M.token = (M.token or 0) + 1
        local token = M.token
        local function Run() if token == M.token then M.OnShow() end end
        if C_Timer and C_Timer.After then C_Timer.After(M.SETTLE, Run) else Run() end
    end)
    pcall(mod.RegisterEvent, mod, "SKILL_LINES_CHANGED", function() mod:Call("Stufen", M.OnSkills) end)
end
