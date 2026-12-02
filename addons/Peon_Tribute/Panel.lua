-- Peon_Tribute - Panel.lua
-- Schublade am rechten Rand des NPC-Fensters (GossipFrame oder QuestFrame):
--   eingefahren nur das Logo, ausgefahren Titel der Quest, moegliche Abgaben,
--   Knopf "Alle abgeben" / "Stopp" und Knopf "Merken" / "Vergessen".
-- Klick auf das Logo faehrt die Schublade ein oder aus (gemerkt in db.open, Standard eingefahren).
-- Gebaut mit den Bausteinen aus Peon.UI.

local ADDON_NAME, ns = ...
local L = ns.L

local W, H = 186, 102          -- Groesse der ausgefahrenen Schublade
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
    drawer:SetSize(W, H)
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
    drawer.all:SetPoint("TOPLEFT", 12, -50)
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
        local n = ns.Possible(cur.id)
        if ns.IsRunning() then
            drawer.info:SetText(L.RUNNING:format(ns.RunCount()))
            drawer.all:SetText(L.BTN_STOP)
        else
            drawer.info:SetText(n and L.POSSIBLE:format(n) or L.POSSIBLE_UNK)
            drawer.all:SetText(n and L.BTN_ALL_N:format(n) or L.BTN_ALL)
        end
        drawer.all:Show()
        drawer.mark:SetText(L.BTN_FORGET)
    else
        drawer.info:SetText("")
        drawer.all:Hide()
        drawer.mark:SetText(L.BTN_REMEMBER)
    end
    drawer:Show()
    tab:Show()
end

function ns.PanelFrame() return drawer, tab end
