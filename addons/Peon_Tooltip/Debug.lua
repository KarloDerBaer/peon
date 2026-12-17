-- Peon_Tooltip - Debug.lua
-- /ttp debug: zeigt, welche Infos der Client fuer die Einheit unter der Maus liefert.
-- Dient zur Klaerung, ob Quest- und PvP-Symbole machbar sind.

local ADDON_NAME, ns = ...
local IsSecret = ns.IsSecret

local function S(v)
    if IsSecret(v) then return "<geheim>" end
    return tostring(v)
end

local function Run()
    local p = ns.Print
    local version, build, _, iface = GetBuildInfo()
    p(("Client %s (%s), Interface %s"):format(S(version), S(build), S(iface)))

    local unit = "mouseover"
    if not UnitExists(unit) then
        p("Keine Einheit unter der Maus. Maus auf ein Ziel legen, dann /ttp debug per Enter abschicken.")
        return
    end
    p("Einheit: " .. S(UnitName(unit)))

    -- PvP
    p(("PvP: UnitIsPVP=%s, FFA=%s, Fraktion=%s"):format(
        S(UnitIsPVP and UnitIsPVP(unit)),
        S(UnitIsPVPFreeForAll and UnitIsPVPFreeForAll(unit)),
        S(UnitFactionGroup and UnitFactionGroup(unit))))

    -- Rahmenfarbe
    local _, ttUnit = GameTooltip:GetUnit()
    p("Tooltip-Einheit: " .. S(ttUnit) .. ", Spieler=" .. S(UnitIsPlayer(unit)) .. ", PlayerControlled=" .. S(UnitPlayerControlled and UnitPlayerControlled(unit)))
    local function Col(name, fn, ...)
        if not fn then p(name .. ": nicht vorhanden") return end
        local ok, r, g, b = pcall(fn, ...)
        if type(r) == "table" and not IsSecret(r) then r, g, b = r.r, r.g, r.b end
        p(("%s: ok=%s r=%s g=%s b=%s"):format(name, S(ok), S(r), S(g), S(b)))
    end
    Col("GameTooltip_UnitColor", GameTooltip_UnitColor, unit)
    Col("UnitSelectionColor", UnitSelectionColor, unit)
    Col("UnitSelectionColor (erweitert)", UnitSelectionColor, unit, true)
    local inInstance, instanceType = IsInInstance()
    p("Instanz: " .. S(inInstance) .. " (" .. S(instanceType) .. "), im Kampf: " .. S(UnitAffectingCombat("player")))
    if ns.GetUnitColor then Col("Peon_Tooltip-Farbe", ns.GetUnitColor, unit, ns.GetDB() and ns.GetDB().borderMode) end
    local nine = GameTooltip.NineSlice
    p("NineSlice: " .. S(nine ~= nil) .. (nine and nine.GetBorderColor and (", Rahmen jetzt: " .. S(select(1, nine:GetBorderColor())) .. " " .. S(select(2, nine:GetBorderColor())) .. " " .. S(select(3, nine:GetBorderColor()))) or ""))

    -- Quest
    local api = C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest
    p("C_QuestLog.UnitIsRelatedToActiveQuest: " .. (api and S(api(unit)) or "nicht vorhanden"))
    local questie = (C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded)("Questie")
    p("Questie geladen: " .. S(questie))

    -- Tooltip-Daten
    if C_TooltipInfo and C_TooltipInfo.GetUnit then
        local data = C_TooltipInfo.GetUnit(unit)
        local names = {}
        if Enum and Enum.TooltipDataLineType then
            for k, v in pairs(Enum.TooltipDataLineType) do names[v] = k end
        end
        if data and data.lines then
            for i, line in ipairs(data.lines) do
                p(("  Zeile %d [%s]: %s"):format(i, S(names[line.type] or line.type), S(line.leftText)))
            end
        else
            p("C_TooltipInfo.GetUnit lieferte keine Zeilen.")
        end
    else
        p("C_TooltipInfo nicht vorhanden.")
    end
end

function ns.Debug()
    local ok, err = pcall(Run)
    if not ok then ns.ReportError("Debug", err) end
end

---------------------------------------------------------------------------
-- /ttp vergleich (ab 0.8.2, Fehlersuche): schreibt 10 Sekunden lang mit, wo der Gegenstands-Tooltip und die
-- Vergleichs-Tooltips stehen und wer sie verschiebt. Gespeichert in PeonTooltipDB.vgLog (nach /reload in der
-- Datei der SavedVariables). Die Haken werden erst beim ersten Aufruf gesetzt und schreiben nur waehrend der
-- Aufnahme. Ab 0.8.4 sammelt die Aufnahme je Bild und speichert ein Bild nur, wenn es sich vom vorigen
-- unterscheidet. Gleiche Bilder ergeben nur eine Zeile "gleich wie vorher".
---------------------------------------------------------------------------
local VG_MAX, VG_TIME = 1500, 10
local vg = { on = false, frame = 0, hooked = false, buf = {}, last = nil, same = 0 }

local function N(v)
    if IsSecret(v) then return "?" end
    if type(v) == "number" then return ("%.0f"):format(v) end
    return tostring(v)
end

local function Geo(tt)
    if not tt then return "-" end
    local ok, l, r, t, w = pcall(function() return tt:GetLeft(), tt:GetRight(), tt:GetTop(), tt:GetWidth() end)
    if not ok then return "err" end
    local shown = tt.IsShown and tt:IsShown()
    local a = tt.GetAlpha and tt:GetAlpha()
    return ("%s L%s R%s T%s W%s n%s A%s"):format(shown and "an" or "aus", N(l), N(r), N(t), N(w), N(tt.NumLines and tt:NumLines()),
        type(a) == "number" and not IsSecret(a) and ("%.1f"):format(a) or N(a))
end

local function Anchor(tt)
    if not (tt and tt.GetAnchorType) then return "-" end
    local t = { pcall(tt.GetAnchorType, tt) }
    if not t[1] then return "err" end
    local out = {}
    for i = 2, #t do out[#out + 1] = N(t[i]) end
    return table.concat(out, ",")
end

function ns.VgNote(kind, tt, extra)
    if not vg.on then return end
    local name = tt and tt.GetName and tt:GetName() or "?"
    vg.buf[#vg.buf + 1] = ("%s %s %s a=%s%s"):format(kind, name, Geo(tt), Anchor(tt), extra and (" " .. extra) or "")
end

-- Ein Bild abschliessen: nur speichern, wenn es anders aussieht als das vorige
local function Flush(final)
    local log = ns.GetDB() and ns.GetDB().vgLog
    local buf = vg.buf
    vg.buf = {}
    if not log then return end
    local function Put(line) if #log < VG_MAX then log[#log + 1] = line end end
    local sig = table.concat(buf, "\n")
    local equal = sig == vg.last
    if equal then
        vg.same = vg.same + 1
        if not final then return end
    end
    -- vg.same Bilder vor diesem (oder bis einschliesslich diesem, wenn es gleich ist) waren gleich
    local upto = equal and vg.frame or vg.frame - 1
    if vg.same > 0 then Put(("%d bis %d gleich wie vorher"):format(upto - vg.same + 1, upto)) vg.same = 0 end
    if not equal then
        for _, l in ipairs(buf) do Put(vg.frame .. " " .. l) end
        vg.last = sig
    end
end

local function Hook()
    if vg.hooked then return end
    vg.hooked = true
    local f = CreateFrame("Frame")
    f:SetScript("OnUpdate", function()
        if not vg.on then return end
        Flush(false)
        vg.frame = vg.frame + 1
        ns.VgNote("Bild", GameTooltip, ("| 1: %s | 2: %s"):format(Geo(rawget(_G, "ShoppingTooltip1")), Geo(rawget(_G, "ShoppingTooltip2"))))
    end)
    hooksecurefunc(GameTooltip, "SetAnchorType", function(tt, a, x, y)
        ns.VgNote("SetAnchorType", tt, ("%s %s %s"):format(N(a), N(x), N(y)))
    end)
    hooksecurefunc(GameTooltip, "SetOwner", function(tt, o, a, x, y)
        ns.VgNote("SetOwner", tt, ("%s %s %s"):format(N(a), N(x), N(y)))
    end)
    hooksecurefunc(GameTooltip, "Show", function(tt) ns.VgNote("Show", tt) end)
    if GameTooltip.SetRecipeResultItem then
        hooksecurefunc(GameTooltip, "SetRecipeResultItem", function(tt) ns.VgNote("Rezept", tt) end)
    end
    local M = rawget(_G, "TooltipComparisonManager")
    if type(M) == "table" and type(M.AnchorShoppingTooltips) == "function" then
        hooksecurefunc(M, "AnchorShoppingTooltips", function(_, p, s)
            ns.VgNote("Vergleich", GameTooltip, ("p=%s s=%s Bild=%s | 1: %s | 2: %s"):format(N(p), N(s), N(GetScreenWidth and GetScreenWidth()),
                Geo(rawget(_G, "ShoppingTooltip1")), Geo(rawget(_G, "ShoppingTooltip2"))))
        end)
    end
end

function ns.VgStart()
    local db = ns.GetDB()
    if not db then return end
    local ok, err = pcall(Hook)
    if not ok then ns.ReportError("Vergleich", err) return end
    db.vgLog = {}
    vg.frame, vg.on, vg.buf, vg.last, vg.same = 0, true, {}, nil, 0
    ns.Print("Aufnahme läuft 10 Sekunden. Maus jetzt mehrmals auf den Gegenstand im Berufsfenster legen.")
    C_Timer.After(VG_TIME, function()
        Flush(true)
        vg.on = false
        ns.Print(("Aufnahme fertig, %d Einträge. Bitte /reload, dann wird sie gespeichert."):format(#db.vgLog))
    end)
end
