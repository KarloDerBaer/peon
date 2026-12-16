-- Peon_Tribute - Panel.lua
-- Schublade am rechten Rand des NPC-Fensters (GossipFrame oder QuestFrame):
--   eingefahren nur das Logo, ausgefahren Titel der Quest, moegliche Abgaben, Ruf der Fraktion und
--   Belohnung (ab 0.4.0), Knopf "Alle abgeben" / "Stopp" und Knopf "Merken" / "Vergessen".
-- Die Hoehe waechst mit der Zahl der Zeilen. Tooltip ueber der Schublade: Fraktion, Rest bis zur naechsten Stufe.
-- Klick auf das Logo faehrt die Schublade ein oder aus (gemerkt in db.open, Standard eingefahren).
-- Gebaut mit den Bausteinen aus Peon.UI.

local ADDON_NAME, ns = ...
local L = ns.L

local W = 186                  -- Breite der ausgefahrenen Schublade
local LINE = 14                -- Hoehe einer Infozeile
local TAB = 40                 -- Logo
local TOP = -58                -- Abstand zur Oberkante des NPC-Fensters (unter Titel und Bild)
local TUCK = 3                 -- so weit steckt die Schublade unter dem Rand des NPC-Fensters
local SLIDE = 0.15             -- Dauer des Ausfahrens in Sekunden
local ICON = "Interface\\Icons\\INV_Crate_04"

local drawer, tab

local function Anchor()
    if ns.ctx == "gossip" and GossipFrame and GossipFrame:IsShown() then return GossipFrame end
    if QuestFrame and QuestFrame:IsShown() then return QuestFrame end
    if GossipFrame and GossipFrame:IsShown() then return GossipFrame end
    return nil
end

-- Ausfahren: Breite waechst, der Inhalt wird am Rand abgeschnitten
local function Slide(f)
    f.slideStart = GetTime()
    f:SetWidth(1)
    f:SetScript("OnUpdate", function(self)
        local p = (GetTime() - self.slideStart) / SLIDE
        if p >= 1 then
            self:SetWidth(W)
            self:SetScript("OnUpdate", nil)
        else
            self:SetWidth(math.max(1, W * p))
        end
    end)
end

local function Create()
    local UI = Peon.UI
    if not UI then return false end

    drawer = UI.Panel(UIParent, "left")
    drawer:SetSize(W, 102)
    drawer:EnableMouse(true)
    if drawer.SetClipsChildren then drawer:SetClipsChildren(true) end
    drawer:Hide()

    drawer.title = UI.Text(drawer, "title", "", W - 24)
    drawer.title:SetPoint("TOPLEFT", 12, -10)
    if drawer.title.SetMaxLines then drawer.title:SetMaxLines(1) end

    drawer.info = UI.Text(drawer, "text", "", W - 24)
    drawer.info:SetPoint("TOPLEFT", 12, -30)

    drawer.all = UI.Button(drawer, L.BTN_ALL, W - 24, function()
        if ns.IsRunning() then ns.Stop("user") else ns.Start() end
    end)
    drawer.all:SetPoint("TOPLEFT", 12, -50)   -- endgueltig in Place()
    UI.SetTooltip(drawer.all, { L.TIP_ALL })

    drawer.mark = UI.Button(drawer, L.BTN_REMEMBER, W - 24, function()
        local cur = ns.Current()
        if not cur then return end
        if cur.known then ns.Forget(cur.id) else ns.Remember() end
    end)
    drawer.mark:SetPoint("TOPLEFT", 12, -74)
    UI.SetTooltip(drawer.mark, function()
        local cur = ns.Current()
        return { (cur and cur.known) and L.TIP_FORGET or L.TIP_REMEMBER }
    end)
    UI.SetTooltip(drawer, function() return ns.DrawerTip() end)

    -- Logo: Rahmen wie die Schublade, Bild der Kiste, Leuchten beim Ueberfahren
    tab = UI.Panel(UIParent, "left")
    tab:SetSize(TAB, TAB)
    tab:EnableMouse(true)
    tab:Hide()
    local icon = tab:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 5, -5)
    icon:SetPoint("BOTTOMRIGHT", -5, 5)
    icon:SetTexture(ICON)
    if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    tab.icon = icon
    local glow = tab:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints(icon)
    glow:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    if glow.SetBlendMode then glow:SetBlendMode("ADD") end
    tab:SetScript("OnMouseUp", function() ns.ToggleDrawer() end)
    UI.SetTooltip(tab, { L.TIP_TAB, L.TIP_TAB2 })
    return true
end

-- Zahl mit Tausenderpunkt (Spiel-Funktion, sonst schlicht)
local function Num(n)
    n = math.floor(tonumber(n) or 0)
    if BreakUpLargeNumbers then return BreakUpLargeNumbers(n) end
    return tostring(n)
end

-- Zeilen der Schublade fuer eine gemerkte Quest
function ns.InfoLines(id)
    local q = ns.Known(id)
    local lines = {}
    if ns.IsRunning() then
        lines[1] = L.RUNNING:format(ns.RunCount())
    else
        local n = ns.Possible(id)
        lines[1] = n and L.POSSIBLE:format(n) or L.POSSIBLE_UNK
    end
    local rep = ns.RepInfo(q)
    if rep then
        local text = rep.span > 0 and L.REP_LINE:format(rep.label, Num(rep.value), Num(rep.span)) or L.REP_LINE_MAX:format(rep.label)
        if ns.RepReached(q) then text = text .. L.REP_LIMIT_MARK end
        lines[#lines + 1] = text
    end
    local r = q and q.rewards and q.rewards[1]
    if r then
        local icon = r.icon and ("|T" .. tostring(r.icon) .. ":12:12:0:0|t ") or ""
        local owned = ns.Owned(r)
        lines[#lines + 1] = owned and L.REWARD_LINE:format(icon, Num(owned), Num(r.amount)) or L.REWARD_LINE_UNK:format(icon, Num(r.amount))
    end
    return lines
end

function ns.DrawerTip()
    local cur = ns.ctx and ns.Current()
    local q = cur and ns.Known(cur.id)
    if not q then return nil end
    local tip = { q.title or cur.title or "" }
    local rep = ns.RepInfo(q)
    if rep then
        tip[#tip + 1] = L.TIP_REP:format(rep.name, rep.label)
        if rep.span > 0 then tip[#tip + 1] = L.TIP_REP_LEFT:format(Num(rep.span - rep.value), ns.StandingLabel((rep.reaction or 0) + 1)) end
    elseif q.faction then
        tip[#tip + 1] = L.TIP_REP:format(q.faction, "?")
    else
        tip[#tip + 1] = L.TIP_REP_UNK
    end
    local limit = q.faction and ns.mod.db.repLimit[q.faction]
    if limit and limit > 0 then tip[#tip + 1] = L.TIP_LIMIT:format(ns.StandingLabel(limit)) end
    for _, r in ipairs(q.rewards or {}) do tip[#tip + 1] = L.TIP_REWARD:format(r.name or "?", Num(r.amount)) end
    return tip
end

-- Knoepfe unter die Infozeilen setzen, Hoehe anpassen
local function Place(nLines)
    local y = -30 - nLines * LINE - 6
    drawer.all:ClearAllPoints(); drawer.all:SetPoint("TOPLEFT", 12, y)
    drawer.mark:ClearAllPoints(); drawer.mark:SetPoint("TOPLEFT", 12, y - 24)
    drawer:SetHeight(-(y - 24) + 28)
end

function ns.ToggleDrawer()
    local db = ns.mod.db
    if not db then return end
    db.open = not db.open
    ns.RefreshPanel(db.open)
end

-- slide = true: Schublade faehrt sichtbar aus (nur nach Klick auf das Logo)
function ns.RefreshPanel(slide)
    local db = ns.mod.db
    local anchor = Anchor()
    local cur = ns.ctx and ns.Current()
    if not (db and db.enabled and db.panel and anchor and cur) then
        if drawer then drawer:Hide(); tab:Hide() end
        return
    end
    if not drawer and not Create() then return end

    -- an das NPC-Fenster haengen, knapp darunter in der Ebene, damit der Rand das Ende verdeckt
    local strata = anchor.GetFrameStrata and anchor:GetFrameStrata() or "MEDIUM"
    local level = anchor.GetFrameLevel and anchor:GetFrameLevel() or 1
    drawer:SetFrameStrata(strata); tab:SetFrameStrata(strata)
    drawer:SetFrameLevel(math.max(1, level - 1)); tab:SetFrameLevel(math.max(1, level - 1))
    drawer:ClearAllPoints(); tab:ClearAllPoints()

    if not db.open then
        drawer:Hide()
        tab:SetPoint("TOPLEFT", anchor, "TOPRIGHT", -TUCK, TOP)
        tab:Show()
        return
    end
    drawer:SetPoint("TOPLEFT", anchor, "TOPRIGHT", -TUCK, TOP)
    tab:SetPoint("TOPLEFT", drawer, "TOPRIGHT", -TUCK, 0)
    if slide then Slide(drawer) elseif not drawer:GetScript("OnUpdate") then drawer:SetWidth(W) end

    drawer.title:SetText(cur.title or "")
    if cur.known then
        local lines = ns.InfoLines(cur.id)
        drawer.info:SetText(table.concat(lines, "\n"))
        drawer.lines = lines
        Place(#lines)
        if ns.IsRunning() then
            drawer.all:SetText(L.BTN_STOP)
        else
            local n = ns.Possible(cur.id)
            drawer.all:SetText(n and L.BTN_ALL_N:format(n) or L.BTN_ALL)
        end
        drawer.all:Show()
        drawer.mark:SetText(L.BTN_FORGET)
    else
        drawer.info:SetText("")
        drawer.lines = {}
        Place(1)
        drawer.all:Hide()
        drawer.mark:SetText(L.BTN_REMEMBER)
    end
    drawer:Show()
    tab:Show()
end

function ns.PanelFrame() return drawer, tab end
