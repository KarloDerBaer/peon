-- Peon_Profession - Window.lua
-- Fenster "Peon Berufe" mit Peon.UI: links die Berufe (Haken "Alle Berufe" zeigt auch nicht gelernte), oben Beruf mit
-- Stufe, rechts der Codex (Codex.lua, Rezepte und Farming).
-- Ab 0.12.0 (KarloDerBaer, 17.12.2026) ohne die Reiter Guide, Route, Material und Verlauf, ohne Zielstufe und ohne
-- die Knoepfe fuer die Einkaufsliste. Der Codex ist der einzige Inhalt, darum gibt es keine Reiter mehr.
-- Oeffnen: /prof, Minimap-Button, Panel, Knopf im Berufsfenster. ESC schliesst.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local W = {}
ns.Window = W

local GREY = "|cff999999"
local function UI() return Peon.UI end

local function SavePosition(f)
    if not f.GetPoint then return end
    local point, _, rel, x, y = f:GetPoint(1)
    if type(point) ~= "string" or type(x) ~= "number" or type(y) ~= "number" then return end
    mod.db.windowPos = { point = point, rel = rel, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
end

function W.Create()
    if W.frame then return W.frame end
    local U = UI()
    local f = U.Window("PeonProfessionFrame", { title = ("|c%sPeon|r %s"):format(Peon.COLOR or "ff8ccf4d", L.TITLE),
        icon = ns.ICON })
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition(self) end)
    W.frame = f

    -- Kopf: Beruf mit Stufe und Fortschritt
    W.title = U.Text(f, "big", "")
    W.title:SetPoint("TOPLEFT", 70, -32)
    W.progress = U.Progress(f, 220)
    W.progress:SetPoint("TOPLEFT", 72, -54)

    -- links: Berufe, darunter der Haken "Alle Berufe"
    local left = U.Panel(f, "categories")
    left:SetPoint("TOPLEFT", U.EDGE, -U.TOP)
    left:SetPoint("BOTTOMLEFT", U.EDGE, U.BOTTOM)
    left:SetWidth(U.CAT_W)
    W.cats = U.CategoryList(left, {}, function(key)
        if key then W.key = key; mod.db.sel = key end
        W.Refresh()
    end)
    if W.cats.list and W.cats.list.box then W.cats.list.box:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -25, 30) end
    W.showAll = U.Check(left, L.SHOW_ALL, mod.db.showAll == true, function(on)
        mod.db.showAll = on and true or false
        W.Refresh()
    end, L.SHOW_ALL_HINT)
    W.showAll:SetPoint("BOTTOMLEFT", 6, 6)
    W.left = left
    W.x0 = U.EDGE + U.CAT_W + U.GAP

    W.status = U.StatusBar(f)
    W.content = CreateFrame("Frame", nil, f)
    W.content:SetAllPoints()
    W.BuildCodex(W.content)
    f:SetScript("OnShow", function() mod:Call("Fenster", W.Refresh) end)
    pcall(mod.RegisterEvent, mod, "GET_ITEM_INFO_RECEIVED", function() W.Later() end)
    pcall(mod.RegisterEvent, mod, "BAG_UPDATE_DELAYED", function() W.Later() end)
    return f
end

-- Namen kommen vom Spiel oft verzoegert: gesammelt einmal neu zeichnen
function W.Later()
    if not W.IsOpen() or W.pending then return end
    W.pending = true
    local function Run() W.pending = nil; mod:Call("Fenster", W.Refresh) end
    if C_Timer and C_Timer.After then C_Timer.After(0.3, Run) else Run() end
end

function W.ItemTip(row, item)
    if not (GameTooltip and item and item.id) then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, item.id) end
    GameTooltip:Show()
end

function W.Place()
    local f = W.frame
    f:ClearAllPoints()
    local p = mod.db.windowPos
    if type(p) == "table" and type(p.point) == "string" and type(p.x) == "number" and type(p.y) == "number" then
        f:SetPoint(p.point, UIParent, type(p.rel) == "string" and p.rel or p.point, p.x, p.y)
    else
        f:SetPoint("CENTER")
    end
end

function W.Open(key)
    if Peon.InCombat and Peon.InCombat() then mod:Print(L.MSG_COMBAT); return end
    if not Peon.UI then mod:Print(L.TOO_OLD); return end
    W.Create()
    W.Place()
    if key then W.key = key; mod.db.sel = key end
    W.frame:Show()
    W.Refresh()
end

function W.Toggle(key)
    if W.IsOpen() then W.frame:Hide() else W.Open(key) end
end

function W.IsOpen() return W.frame ~= nil and W.frame:IsShown() end

-- Berufe fuer die Liste: gelernte, mit "Alle Berufe" auch die uebrigen (Stufe 0, nicht gelernt)
function W.ProfList()
    local list = ns.ReadProfessions()
    for _, p in ipairs(list) do p.learned = true end
    if mod.db.showAll then
        local have = {}
        for _, p in ipairs(list) do have[p.key] = true end
        for _, key in ipairs(ns.ORDER) do
            if not have[key] then
                list[#list + 1] = { key = key, name = ns.ProfName(key), icon = ns.PROFS[key].icon, skill = 0, max = 0, learned = false }
            end
        end
    end
    return list
end

-- Gewaehlter Beruf: zuletzt gewaehlt, sonst der erste, der noch nicht fertig ist
function W.Current(profs)
    local pick
    for _, p in ipairs(profs) do if p.key == (W.key or mod.db.sel) then pick = p end end
    if not pick then for _, p in ipairs(profs) do if not pick and p.learned and p.skill < p.max then pick = p end end end
    return pick or profs[1]
end

function W.Refresh()
    if not W.frame then return end
    local profs = W.ProfList()
    local nodes = {}
    for _, p in ipairs(profs) do
        local text = p.learned and ("%s  %d/%d"):format(p.name, p.skill, p.max) or (GREY .. p.name .. "  –|r")
        nodes[#nodes + 1] = { key = p.key, text = text }
    end
    W.cats:SetNodes(nodes)
    local prof = W.Current(profs)
    W.prof = prof
    if not prof then
        W.title:SetText(L.NO_PROFS)
        W.progress:Set(0, "")
        W.FillCodex(nil)
        return
    end
    W.key = prof.key
    -- ab 0.2.2: der gezeigte Beruf ist der verfolgte, die Leiste von Peon_Panel zeigt ihn
    if mod.db.sel ~= prof.key then mod.db.sel = prof.key; ns.RefreshLauncher() end
    W.cats:Select(prof.key)
    if prof.learned then
        W.title:SetText(L.SKILL:format(prof.name, prof.skill, prof.max))
        W.progress:Set(prof.skill / math.max(1, prof.max), "")
    else
        W.title:SetText(prof.name .. "  " .. GREY .. L.NOT_LEARNED_P .. "|r")
        W.progress:Set(0, "")
    end
    W.FillCodex(prof)
end
