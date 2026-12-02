-- Peon_Bags - Window.lua
-- Gemeinsames Fenster fuer Taschen, Bank und Gildenbank: Rahmen mit Titel und Schliessen-Knopf,
-- Leiste (Taschen/Faecher), Suchfeld, Knopfreihe, Schnellfilter (ab 0.12), Inhalt in Abschnitten
-- (Ueberschrift + Raster), ab 0.12 gegliedert in Bereiche, Fusszeile mit Menue (ab 0.12).
-- Position (Ziehen am Kopf) und Groesse je Fenster in PeonBagsDB.
-- Ab 0.12 im Peon-Design (wie Broker): Metallrahmen mit rundem Bild, dunkler Bereich mit feinem Rahmen,
-- goldene Ueberschriften, Transparenz einstellbar. Das alte Aussehen bleibt waehlbar (style = "blizzard").

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod
if not mod then return end

ns.windows = {}

local SLOT, GAP, PAD = 37, 4, 10
local HDR_H, SEC_GAP, PACK_GAP = 16, 6, 14
local TOP_H, FOOT_H, MIN_W = 84, 28, 330
local ZONE_H, SEG_GAP, NEWZONE_H, FILTER_H = 20, 13, 30, 22
local TAB_H = 26   -- ab 0.14 Reiter der Bereiche
ns.SLOT, ns.GAP = SLOT, GAP

local Window = {}
Window.__index = Window
ns.Window = Window   -- Setup.lua ergaenzt den Knopf "Einstellen"

local function Rel(f)
    local p = UIParent:GetEffectiveScale()
    local e = f:GetEffectiveScale()
    if not p or p <= 0 or not e or e <= 0 then return 1 end
    return e / p
end

local function UIKit()
    local UI = rawget(Peon, "UI")
    return type(UI) == "table" and UI or nil
end

local function SmallButton(parent, text, width, tip, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 20)
    b:SetText(text)
    b:SetScript("OnClick", function(self, button) mod:Call("Knopf", onClick, self, button) end)
    if tip then
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self:GetText() or text, 1, 1, 1)
            GameTooltip:AddLine(tip, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return b
end
ns.SmallButton = SmallButton

-- key: "bag" | "bank" | "guild" (Praefix der Einstellungen bagCols, bagScale, bagLayout ...)
-- opts: title, point = { Punkt, x, y } (Standardposition), onHide = fn(w), searchable = true,
--       searchWidth (Breite des Suchfelds), topH (Abstand des Inhalts von oben, ab 0.10 fuer den Schluesselbund)
function ns.NewWindow(key, opts)
    local peon = ns.PeonStyle and ns.PeonStyle() or false
    local w = setmetatable({ key = key, opts = opts, headers = {}, zoneHeaders = {}, dividers = {}, used = {}, keepNew = {},
                             minW = opts.minWidth or MIN_W, topH = opts.topH or TOP_H, peon = peon }, Window)
    w.baseTopH = w.topH
    local name = "PeonBags" .. key:gsub("^%l", string.upper) .. "Frame"
    -- Rahmen wie Blizzards Fenster (ab 0.2): Taschen = PortraitFrameFlatTemplate (wie Blizzards Taschen),
    -- Bank = PortraitFrameTemplate (wie Blizzards Bank), Gildenbank = BasicFrameTemplate (wie Blizzards
    -- Gildenbank). Rueckfall: BasicFrameTemplateWithInset, dann einfacher Rahmen.
    -- Ab 0.12 im Peon-Design immer der Metallrahmen mit grossem rundem Bild (PortraitFrameTemplate wie Peon.UI).
    local template, portraitSize = opts.template, opts.portraitSize
    if peon and template then template, portraitSize = "PortraitFrameTemplate", nil end
    local f
    local templates = { template, "BasicFrameTemplateWithInset" }
    for _, t in ipairs(templates) do
        if t then
            local ok, fr = pcall(CreateFrame, "Frame", name, UIParent, t)
            if ok and fr then f, w.template = fr, t break end
        end
    end
    if not f then
        f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
        if f.SetBackdrop then
            pcall(f.SetBackdrop, f, { bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 24,
                insets = { left = 6, right = 6, top = 6, bottom = 6 } })
        end
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -2, -2)
    end
    w.frame = f
    -- rundes Bild oben links (nur bei den Portrait-Vorlagen)
    w.portrait = (w.template == "PortraitFrameFlatTemplate" or w.template == "PortraitFrameTemplate")
        and (type(f.SetPortraitToAsset) == "function" or type(f.PortraitContainer) == "table" or type(f.portrait) == "table")
    if w.portrait then
        if portraitSize and type(f.SetPortraitTextureSizeAndOffset) == "function" then
            -- kleiner Ring wie Blizzards Taschen: Die Vorlage bringt sonst den grossen Ring mit, der
            -- nicht zum kleinen Bild passt und in die Taschenleiste ragt
            if opts.border and type(f.SetBorder) == "function" then pcall(f.SetBorder, f, opts.border) end
            pcall(f.SetPortraitTextureSizeAndOffset, f, portraitSize, -4, 1)
            if type(f.SetTitleOffsets) == "function" then pcall(f.SetTitleOffsets, f, portraitSize - 1) end
            -- runde Maske genau auf das kleine Bild legen (wie Blizzards Taschen in Forever)
            local pc = f.PortraitContainer
            if type(pc) == "table" and type(pc.CircleMask) == "table" and type(pc.portrait) == "table" then
                pc.CircleMask:ClearAllPoints()
                pc.CircleMask:SetPoint("TOPLEFT", pc.portrait, "TOPLEFT", 0, 0)
                pc.CircleMask:SetPoint("BOTTOMRIGHT", pc.portrait, "BOTTOMRIGHT", 0, 0)
            end
        end
        w:SetPortrait(opts.portrait)
    end
    f:Hide()
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        w:SavePosition()
        if w.OnMoved then w:OnMoved() end
    end)
    f:SetScript("OnHide", function()
        wipe(w.keepNew)   -- "Neu" gilt bis zum Schliessen
        w.frozen = nil    -- beim naechsten Oeffnen wieder platzsparend anordnen (ab 0.10)
        w.quickFilter = nil
        w.zoneTab, w.tabScrollX = nil, nil   -- ab 0.14: beim naechsten Oeffnen wieder "Alles"
        w.heldDirty, w.leftAt = nil, nil
        if w.zoneEdit then w.zoneEdit:Hide() end
        if opts.onHide then mod:Call("Schliessen", opts.onHide, w) end
        if ns.focusBag then ns.focusBag = nil end
    end)
    f:SetScript("OnShow", function()
        if opts.portrait == "npc" then w:SetPortrait("npc") end   -- Bank: Bild des Bankiers
        if opts.onShow then mod:Call("Oeffnen", opts.onShow, w) end
    end)
    -- ab 0.12: Maus verlaesst das Fenster -> nach kurzer Pause neu ordnen (Festhalten "solange die Maus im Fenster ist")
    f:HookScript("OnUpdate", function(_, elapsed) w:WatchMouse(elapsed) end)
    -- ESC schliesst (nur Eintrag hinzufuegen, Blizzard-Tabelle nicht neu zuweisen)
    local special = rawget(_G, "UISpecialFrames")
    if type(special) == "table" then table.insert(special, name) end

    local title = f.TitleText
    if type(title) ~= "table" and type(f.TitleContainer) == "table" then title = f.TitleContainer.TitleText end
    if type(title) ~= "table" then title = f.title end
    if type(title) ~= "table" then
        title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", 0, -6)
    end
    title:SetText(opts.title or "")
    w.title = title

    -- Leiste (Taschen/Faecher), links unter dem Titel
    w.bar = CreateFrame("Frame", nil, f)
    w.barX = w.portrait and (portraitSize and 42 or 58) or PAD
    w.bar:SetPoint("TOPLEFT", w.barX, -28)
    w.bar:SetSize(1, 24)

    -- Suchfeld rechts
    if opts.searchable ~= false then
        local sb
        local ok2 = pcall(function() sb = CreateFrame("EditBox", nil, f, "SearchBoxTemplate") end)
        if not ok2 or not sb then sb = CreateFrame("EditBox", nil, f, "InputBoxTemplate") end
        sb:SetSize(opts.searchWidth or 130, 20)
        sb:SetPoint("TOPRIGHT", -PAD - 2, -30)
        sb:SetAutoFocus(false)
        sb:HookScript("OnTextChanged", function(self) ns.SetSearch(self:GetText()) end)
        sb:HookScript("OnEscapePressed", function(self) self:ClearFocus() end)
        w.search = sb
    end

    -- Knopfreihe
    w.buttons = CreateFrame("Frame", nil, f)
    w.buttons:SetPoint("TOPLEFT", (w.portrait and not portraitSize) and 58 or PAD, -54)
    w.buttons:SetSize(1, 22)
    w.btnX = 0

    -- Schnellfilter (ab 0.12): Reihe kleiner Knoepfe unter der Knopfreihe
    if w.search then
        w.filterBar = CreateFrame("Frame", nil, f)
        w.filterBar:SetPoint("TOPLEFT", PAD, -(w.baseTopH - 2))
        w.filterBar:SetSize(1, FILTER_H - 4)
        w.filterBar:EnableMouse(true)
        w.filterBar:SetScript("OnMouseUp", function(_, button)
            if button == "RightButton" then ns.ShowMenu(w.filterBar, ns.FilterMenuItems(w)) end
        end)
        w.filterBtns = {}
        w.filterBar:Hide()
    end

    -- Reiter der Bereiche oben im Inhalt (ab 0.14): "Alles", "Allgemein", je Bereich einer, waagerecht rollbar
    if w.search then
        local sf = CreateFrame("ScrollFrame", nil, f)
        sf:SetHeight(TAB_H - 4)
        sf:EnableMouseWheel(true)
        local child = CreateFrame("Frame", nil, sf)
        child:SetSize(1, TAB_H - 4)
        sf:SetScrollChild(child)
        sf:SetScript("OnMouseWheel", function(self, delta) w:ScrollZoneTabs(-delta * 60) end)
        sf:Hide()
        w.tabScroll, w.tabChild, w.zoneTabBtns = sf, child, {}
        local function Arrow(dir, x)
            local b = CreateFrame("Button", nil, f)
            b:SetSize(18, 18)
            local base = dir < 0 and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage" or "Interface\\Buttons\\UI-SpellbookIcon-NextPage"
            b:SetNormalTexture(base .. "-Up")
            b:SetPushedTexture(base .. "-Down")
            b:SetDisabledTexture(base .. "-Disabled")
            b:SetScript("OnClick", function() w:ScrollZoneTabs(dir * 120) end)
            b:Hide()
            return b
        end
        w.tabLeft, w.tabRight = Arrow(-1), Arrow(1)
    end

    -- Peon-Design (ab 0.12): dunkler Bereich mit feinem Rahmen hinter dem Inhalt, Leiste hinter der Fusszeile
    if peon then
        local UI = UIKit()
        if UI and UI.Panel then
            -- ab 0.13 das hellere Grau des Designs (Hintergrund der Formulare im Auktionshaus)
            local ok, p = pcall(UI.Panel, f, "left")
            if ok and p then w.inset = p end
        end
        if w.inset then
            w.inset:SetFrameLevel(math.max(1, (f:GetFrameLevel() or 1) + 1))
        end
        local strip
        local ok3 = pcall(function() strip = CreateFrame("Frame", nil, f, "InsetFrameTemplate") end)
        if ok3 and strip then
            strip:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 6, 4)
            strip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 4)
            strip:SetHeight(FOOT_H - 6)
            w.footStrip = strip
        end
    end

    -- Inhalt
    w.content = CreateFrame("Frame", nil, f)
    w.content:SetPoint("TOPLEFT", PAD, -w.topH)
    w.content:SetSize(1, 1)

    -- Fusszeile
    w.footLeft = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    w.footLeft:SetPoint("BOTTOMLEFT", PAD + 2, 10)
    w.footLeft:SetJustifyH("LEFT")
    w.footRight = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    w.footRight:SetPoint("BOTTOMRIGHT", -PAD - 2, 10)
    w.footRight:SetJustifyH("RIGHT")
    -- Rechtsklick auf die Fusszeile: was sie zeigt (ab 0.12, nur wo das Fenster ein Menue anbietet)
    w.footBtn = CreateFrame("Button", nil, f)
    w.footBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 6, 4)
    w.footBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 4)
    w.footBtn:SetHeight(FOOT_H - 6)
    w.footBtn:RegisterForClicks("RightButtonUp")
    w.footBtn:SetScript("OnClick", function(self)
        if ns.FooterMenuItems and w.footerMenu then ns.ShowMenu(self, ns.FooterMenuItems(w)) end
    end)
    w.footBtn:SetScript("OnEnter", function(self)
        if not w.footerMenu then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.FOOT_TIP_TITLE, 1, 1, 1)
        GameTooltip:AddLine(L.FOOT_TIP, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    w.footBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    ns.windows[key] = w
    w:ApplyAlpha()
    return w
end

function Window:AddButton(text, width, tip, onClick)
    local b = SmallButton(self.buttons, text, width, tip, onClick)
    b:SetPoint("LEFT", self.buttons, "LEFT", self.btnX, 0)
    self.btnX = self.btnX + width + 4
    return b
end

-- Knopfreihe neu anordnen (sichtbare Knoepfe nebeneinander)
function Window:ArrangeButtons(list)
    local x = 0
    for _, b in ipairs(list) do
        if b:IsShown() then
            b:ClearAllPoints()
            b:SetPoint("LEFT", self.buttons, "LEFT", x, 0)
            x = x + (b:GetWidth() or 80) + 4
        end
    end
end

-- Schluessel der Einstellungen: sonst der des Fensters, in der gespeicherten Ansicht der Bank "bank" (ab 0.8)
function Window:SKey() return self.cfgKey or self.key end

function Window:Setting(name) return mod.db[self:SKey() .. name] end

function Window:Cols() return self:Setting("Cols") or 10 end
function Window:Layout() return self:Setting("Layout") or "classic" end

-- Einstellung des Fensters aendern und alle benachrichtigen (Fenster, Leiste "Einstellen", Optionsseite)
function Window:Set(name, value)
    local k = self:SKey() .. name
    mod.db[k] = value
    mod:Fire("CHANGED", k)
    if mod.page and mod.page.Refresh then pcall(mod.page.Refresh, mod.page) end
end

-- Tabelle des Fensters (CatsOff, GroupsOff, ZonesOff, Collapsed), fehlt sie, wird sie angelegt
function Window:Table(name)
    local k = self:SKey() .. name
    if type(mod.db[k]) ~= "table" then mod.db[k] = {} end
    return mod.db[k]
end

-- Bereiche gibt es mit Nach Art und Individuell (ab 0.12)
function Window:ZonesUsable()
    return self.key ~= "key" and self:Layout() ~= "classic"
end

-- Alles, was ns.BuildSections fuer dieses Fenster braucht (ab 0.5)
function Window:SectionConfig()
    local layout = self:Layout()
    local empty = self:Setting("Empty") or "slot"
    return { layout = layout, catsOff = self:Table("CatsOff"), groupsOff = self.useGroups and self:Table("GroupsOff") or {},
             collapsed = self:Table("Collapsed"), useGroups = self.useGroups, keepNew = self.keepNew,
             freeStack = self:Setting("FreeStack") and true or false, emptyMode = empty,
             dragging = empty == "drag" and ns.CursorItem() or false,
             merge = self:Setting("Merge") and true or false,                      -- ab 0.12
             useZones = self:ZonesUsable(), zonesOff = self:Table("ZonesOff") }    -- ab 0.12
end

-- Abschnitt ein- oder ausklappen (Klick auf die Ueberschrift ohne Gegenstand am Mauszeiger)
function Window:ToggleCollapse(key)
    local t = self:Table("Collapsed")
    t[key] = (not t[key]) or nil
    self.frozen = nil
    mod:Fire("CHANGED", self:SKey() .. "Collapsed")
end

-- Alle Bereiche ein- oder ausklappen (Umschalt-Klick auf eine Bereich-Ueberschrift)
function Window:CollapseAllZones(fold)
    local t = self:Table("Collapsed")
    for _, z in ipairs(ns.Zones()) do t["z:" .. z.id] = fold or nil end
    t["z:general"] = fold or nil   -- ab 0.13 auch Allgemein
    self.frozen = nil
    mod:Fire("CHANGED", self:SKey() .. "Collapsed")
end

-- Knopf als gewaehlt (farbig) oder nicht (grau) zeigen
function ns.SetButtonOn(b, on)
    if not b then return end
    b.peonOn = on and true or false
    local fo = on and rawget(_G, "GameFontNormal") or rawget(_G, "GameFontDisable")
    if fo and b.SetNormalFontObject then pcall(b.SetNormalFontObject, b, fo) end
    -- Knopf-Grafik grau bzw. farbig (nur wenige Teile, kein Risiko mit vielen Rueckgabewerten)
    for _, k in ipairs({ "Left", "Middle", "Right" }) do
        local t = b[k]
        if type(t) == "table" and t.SetDesaturated then t:SetDesaturated(not on) end
    end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture" }) do
        local t = type(b[get]) == "function" and b[get](b) or nil
        if type(t) == "table" and t.SetDesaturated then t:SetDesaturated(not on) end
    end
end

-- Bild oben links (Datei/Icon); nur bei Portrait-Rahmen
function Window:SetPortrait(asset)
    local f = self.frame
    if not self.portrait or not asset or not f then return end
    if asset == "npc" and type(f.SetPortraitToUnit) == "function" then
        pcall(f.SetPortraitToUnit, f, "npc")
    elseif type(f.SetPortraitToAsset) == "function" then
        pcall(f.SetPortraitToAsset, f, asset)
    end
end

-- Transparenz des Hintergrunds (ab 0.12): nur die Hintergruende, Plaetze, Schrift und Rahmen bleiben voll sichtbar
function Window:ApplyAlpha()
    local a = ns.BgAlpha()
    local f = self.frame
    local list = { rawget(f, "Bg"), rawget(f, "Background"), rawget(f, "TopTileStreaks"),
                   self.inset and rawget(self.inset, "Background"), self.inset and rawget(self.inset, "Bg"),
                   self.footStrip and rawget(self.footStrip, "Bg") }
    for i = 1, 6 do
        local tex = list[i]
        if type(tex) == "table" and type(tex.SetAlpha) == "function" then pcall(tex.SetAlpha, tex, a) end
    end
    self.bgAlpha = a
    self:ApplyBackground()
end

-- Hintergrund hinter den Plaetzen im Peon-Design (ab 0.14, Einstellung bgStyle):
--   brown: Grafik der linken Spalte in Broker, so vergroessert, dass sie die Flaeche fuellt, ohne verzerrt zu werden
--   light: helles Grau, grey: das Grau der Formulare im Auktionshaus (wie 0.13)
-- Ab 0.18 fuer jeden Bereich: owner merkt sich die Grafik (bgTex) und die Deckkraft (bgAlpha), p ist der Bereich.
local BROWN = { "auctionhouse-background-categories", 138, 433 }
function ns.PaintBackground(owner, p)
    if not p then return end
    local style = mod.db and mod.db.bgStyle or "brown"
    local tex = owner.bgTex
    if not tex then
        tex = p:CreateTexture(nil, "BACKGROUND", nil, 2)
        tex:SetPoint("TOPLEFT", 3, -3)
        tex:SetPoint("BOTTOMRIGHT", -3, 3)
        owner.bgTex = tex
        if p.HookScript then p:HookScript("OnSizeChanged", function() ns.PaintBackground(owner, p) end) end
    end
    tex:SetAlpha(owner.bgAlpha or 1)
    if style == "grey" then tex:Hide() return end
    tex:Show()
    if style == "light" then
        tex:SetTexture(nil)
        tex:SetColorTexture(0.27, 0.27, 0.28, 1)
        return
    end
    local CT = rawget(_G, "C_Texture")
    local info
    if CT and type(CT.GetAtlasInfo) == "function" then
        local ok, i = pcall(CT.GetAtlasInfo, BROWN[1])
        if ok and type(i) == "table" and i.file then info = i end
    end
    if not info or not pcall(tex.SetTexture, tex, info.file) then
        tex:SetColorTexture(0.17, 0.14, 0.11, 1)   -- Rueckfall: Braunton der Grafik
        return
    end
    local W = math.max(1, (p:GetWidth() or 0) - 6)
    local H = math.max(1, (p:GetHeight() or 0) - 6)
    local aw, ah = info.width or BROWN[2], info.height or BROWN[3]
    local scale = math.max(W / aw, H / ah)
    local cw, ch = math.min(1, W / scale / aw), math.min(1, H / scale / ah)
    local l, r, t, b = info.leftTexCoord or 0, info.rightTexCoord or 1, info.topTexCoord or 0, info.bottomTexCoord or 1
    local u0, v0 = (1 - cw) / 2, (1 - ch) / 2
    tex:SetTexCoord(l + (r - l) * u0, l + (r - l) * (u0 + cw), t + (b - t) * v0, t + (b - t) * (v0 + ch))
end

function Window:ApplyBackground()
    ns.PaintBackground(self, self.inset)
end

-- Deckkraft der Hintergruende nach der Einstellung transparency (ab 0.18 auch fuer das Fenster Einstellen)
function ns.BgAlpha()
    local t = tonumber(mod.db and mod.db.transparency) or 0
    return math.max(0.1, 1 - t / 100)
end

---------------------------------------------------------------------------
-- Position und Groesse
---------------------------------------------------------------------------
function Window:SavePosition()
    local f = self.frame
    local left, top = f:GetLeft(), f:GetTop()
    if not left or not top then return end
    local r = Rel(f)
    mod.db.pos[self.key] = { x = math.floor(left * r * 10 + 0.5) / 10, y = math.floor(top * r * 10 + 0.5) / 10 }
end

function Window:ApplyPosition()
    local f = self.frame
    if ns.Locked(f) then ns.Defer("pos:" .. self.key, function() self:ApplyPosition() end) return end
    local s = (self:Setting("Scale") or 100) / 100
    f:SetScale(s)
    f:ClearAllPoints()
    local p = mod.db.pos and mod.db.pos[self.key]
    if type(p) == "table" and ns.Num(p.x) and ns.Num(p.y) then
        local r = Rel(f)
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x / r, p.y / r)
    else
        local d = self.opts.point or { "CENTER", 0, 0 }
        f:SetPoint(d[1], UIParent, d[1], d[2], d[3])
    end
    self:ApplyAlpha()
end

---------------------------------------------------------------------------
-- Maus im Fenster (ab 0.12, Festhalten "solange die Maus im Fenster ist")
---------------------------------------------------------------------------
function Window:MouseInside()
    local f = self.frame
    if type(f.IsMouseOver) ~= "function" then return false end
    local ok, v = pcall(f.IsMouseOver, f)
    return ok and v and true or false
end

-- Knopf Sortieren (ab 0.16.1): Das Spiel tauscht beim Sortieren fast alle Plaetze. Festgehalten wuerden die Plaetze an
-- ihrer alten Stelle bleiben, gegangene als Luecken, neue hinten, das sieht zufaellig aus. Darum wird bis kurz nach
-- dem letzten Umraeumen nicht festgehalten, jede Anzeige ordnet frisch.
function Window:SortStarted()
    self.frozen, self.heldDirty = nil, nil
    self.noHoldUntil = (GetTime and GetTime() or 0) + 2
end

-- Aus OnUpdate: Verlaesst die Maus das Fenster, nachdem waehrend des Festhaltens umgeraeumt wurde, wird nach etwa
-- einer Sekunde neu geordnet. Haengt ein Gegenstand am Mauszeiger, wird gewartet.
function Window:WatchMouse(elapsed)
    self.mouseT = (self.mouseT or 0) + (tonumber(elapsed) or 0)
    if self.mouseT < 0.2 then return end
    self.mouseT = 0
    if ns.HoldMode() ~= "mouse" or not self.heldDirty then self.leftAt = nil return end
    local now = GetTime and GetTime() or 0
    if self:MouseInside() or ns.CursorItem() then self.leftAt = nil return end
    if not self.leftAt then self.leftAt = now return end
    if now - self.leftAt >= 1 then
        self.leftAt, self.heldDirty = nil, nil
        self.frozen = nil
        if self.Refresh then mod:Call("Neu ordnen", self.Refresh) end
    end
end

---------------------------------------------------------------------------
-- Ueberschrift ziehen: Reihenfolge von Kategorien, eigenen Kategorien und Bereichen (ab 0.6, Bereiche ab 0.12)
---------------------------------------------------------------------------
-- Art und Schluessel einer verschiebbaren Ueberschrift: "c:<Kategorie>", "g<id>", "z:<Bereich>", ab 0.14 "z:general"
-- und feste Abschnitte ("sec")
local FIXED_SECS = { other = true, reagent = true, keyring = true, reagentbank = true, account = true }
function ns.Movable(key)
    if type(key) ~= "string" then return nil end
    local cat = key:match("^c:(.+)$")
    if cat then return "cat", cat end
    local id = tonumber(key:match("^g(%d+)$") or "")
    if id then return "group", id end
    local zid = tonumber(key:match("^z:(%d+)$") or "")
    if zid then return "zone", zid end
    if key == "z:general" then return "zone", 0 end   -- ab 0.14 Allgemein verschiebbar
    -- ab 0.14: feste Abschnitte (Uebrige, Reagenzientasche ...) lassen sich in einen Bereich ziehen
    if FIXED_SECS[key] then return "sec", key end
    return nil
end

local ghost
local function Ghost()
    if ghost then return ghost end
    ghost = CreateFrame("Frame", nil, UIParent)
    ghost:SetFrameStrata("TOOLTIP")
    ghost:SetSize(200, 16)
    ghost.text = ghost:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ghost.text:SetPoint("LEFT", 0, 0)
    ghost:Hide()
    ghost:SetScript("OnUpdate", function(self)
        local gc = rawget(_G, "GetCursorPosition")
        if type(gc) ~= "function" then return end
        local cx, cy = gc()
        local sc = UIParent:GetEffectiveScale()
        if not ns.Num(cx) or not ns.Num(sc) or sc <= 0 then return end
        self:ClearAllPoints()
        self:SetPoint("LEFT", UIParent, "BOTTOMLEFT", cx / sc + 14, cy / sc)
    end)
    return ghost
end

-- Beim Ziehen erscheinen leere Bereiche und das Feld "+ Neuer Bereich" (ab 0.12). Dafuer wird neu angeordnet,
-- der gezogene Schluessel steht in w.dragKey (die Ueberschrift selbst kann dabei einen anderen Abschnitt bekommen).
function ns.StartHeaderDrag(w, h)
    w.dragHeader, w.dragKey = h, h.key
    h:SetAlpha(0.4)
    local g = Ghost()
    g.text:SetText(h.text or "")
    g:Show()
    if w:ZonesUsable() and w.Refresh then
        w.frozen = nil
        mod:Call("Ziehen", w.Refresh)
    end
end

local function Over(f)
    if not f or not f:IsShown() or type(f.IsMouseOver) ~= "function" then return false end
    local ok, v = pcall(f.IsMouseOver, f)
    return ok and v and true or false
end

-- Loslassen: auf "+ Neuer Bereich", auf einer Bereich-Ueberschrift (hineinlegen bzw. Bereiche ordnen) oder auf einer
-- Ueberschrift derselben Art (davor bzw. dahinter einsortieren, ab 0.12 auch in deren Bereich legen)
function ns.StopHeaderDrag(w, h)
    if ghost then ghost:Hide() end
    h:SetAlpha(1)
    local key = w.dragKey or h.key
    w.dragHeader, w.dragKey = nil, nil
    local kind, from = ns.Movable(key)
    local zones = w:ZonesUsable()
    if kind then
        local done = false
        if zones and kind ~= "zone" and Over(w.newZoneField) then
            ns.NewZoneWith(w, key)
            done = true
        end
        if not done and zones then
            for _, zh in ipairs(w.zoneHeaders) do
                if zh.zoneID ~= nil and Over(zh) then
                    if kind == "zone" then
                        if zh.zoneID ~= from then ns.MoveZoneTo(from, zh.zoneID) end
                    else
                        ns.SetZone(key, zh.zoneID > 0 and zh.zoneID or nil)   -- auf Allgemein: ohne Bereich
                    end
                    done = true
                    break
                end
            end
        end
        if not done then
            for _, other in ipairs(w.headers) do
                if other.key ~= key and Over(other) then
                    local k2, to = ns.Movable(other.key)
                    if kind ~= "zone" then
                        if zones and other.key then ns.SetZone(key, ns.ZoneOf(other.key)) end
                        if k2 == kind and (kind == "cat" or kind == "group") then
                            if kind == "cat" then ns.MoveCatTo(from, to) else ns.MoveGroupTo(from, to) end
                        end
                    end
                    break
                end
            end
        end
    end
    if zones and w.Refresh then
        w.frozen = nil
        mod:Call("Ziehen", w.Refresh)
    end
end

-- Plus und Minus vor den Ueberschriften (ab 0.20 eigenes Bild statt Zeichen im Text, Konzept Peon_Bags_Einstellen.md E4):
-- Plus steht immer da (eingeklappt), Minus nur, solange die Maus ueber der Ueberschrift ist. Der Text bleibt dabei stehen.
local PLUS_TEX, MINUS_TEX = "Interface\\Buttons\\UI-PlusButton-Up", "Interface\\Buttons\\UI-MinusButton-Up"
local HDR_COLOR = { 0.86, 0.74, 0.42 }   -- ab 0.20 Ueberschriften der Kategorien etwas zurueckgenommen

local function FoldIcon(h, size)
    h.icon = h:CreateTexture(nil, "OVERLAY")
    h.icon:SetSize(size, size)
    h.icon:Hide()
    h.iconW = size + 2
end

-- Bild und Abstand des Textes setzen. foldable: laesst sich einklappen, folded: ist eingeklappt
local function SetFold(h, foldable, folded)
    h.foldable, h.folded = foldable and true or false, folded and true or false
    h.icon:SetTexture(folded and PLUS_TEX or MINUS_TEX)
    h.icon:SetShown(foldable and (folded or h.hover) and true or false)
    h.label:ClearAllPoints()
    local x = foldable and h.iconW or 0
    if h.labelTop then
        h.label:SetPoint("TOPLEFT", x, 0)
        h.label:SetPoint("TOPRIGHT", 0, 0)
    else
        h.label:SetPoint("LEFT", x, 0)
        h.label:SetPoint("RIGHT", 0, 0)
    end
end

local function HoverFold(h, on)
    h.hover = on
    if h.icon and h.foldable then h.icon:SetShown(h.folded or on) end
end

local function CursorKind()
    local cursor = rawget(_G, "GetCursorInfo")
    return type(cursor) == "function" and cursor() or nil
end

local function Header(w, i)
    local h = w.headers[i]
    if not h then
        -- Rahmen statt reiner Schrift (ab 0.3), nicht geschuetzt: darf sich auch im Kampf bewegen
        h = CreateFrame("Button", nil, w.content)
        h:SetHeight(HDR_H)
        h.label = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h.label:SetPoint("TOPLEFT", 0, 0)
        h.label:SetPoint("TOPRIGHT", 0, 0)
        h.label:SetJustifyH("LEFT")
        h.label:SetTextColor(HDR_COLOR[1], HDR_COLOR[2], HDR_COLOR[3])
        h.labelTop = true
        FoldIcon(h, 12)
        h.icon:SetPoint("TOPLEFT", 0, 1)
        h:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        h:RegisterForDrag("LeftButton")
        local function Drop(self) if self.target ~= nil then mod:Call("Bereich", ns.DropOnHeader, self.target) end end
        -- Klick: mit Gegenstand am Mauszeiger ablegen, mit leerem Mauszeiger ein- oder ausklappen (ab 0.5),
        -- Rechtsklick: Menue (ab 0.12)
        h:SetScript("OnClick", function(self, button)
            local kind = CursorKind()
            if kind then
                if kind == "item" then Drop(self) end
                return
            end
            if button == "RightButton" then
                ns.ShowMenu(self, ns.SectionMenuItems(w, self))
                return
            end
            if self.key then w:ToggleCollapse(self.key) end
        end)
        h:SetScript("OnReceiveDrag", Drop)
        -- Ziehen an der Ueberschrift: Kategorien und eigene Kategorien umsortieren (ab 0.6), sonst das Fenster bewegen
        h:SetScript("OnDragStart", function(self)
            local kind = ns.Movable(self.key)
            if kind and (kind ~= "sec" or w:ZonesUsable()) then ns.StartHeaderDrag(w, self)
            else w.frame:StartMoving(); w.movingByHeader = true end
        end)
        h:SetScript("OnDragStop", function(self)
            if w.movingByHeader then
                w.movingByHeader = nil
                w.frame:StopMovingOrSizing()
                w:SavePosition()
                if w.OnMoved then w:OnMoved() end
            else
                ns.StopHeaderDrag(w, self)
            end
        end)
        h:SetScript("OnEnter", function(self)
            HoverFold(self, true)
            self.label:SetTextColor(1, 0.82, 0)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.text or "", 1, 1, 1)
            if self.target ~= nil then
                GameTooltip:AddLine(self.target == ns.GROUP_NONE and L.GROUP_TIP_OUT or L.GROUP_TIP_IN, nil, nil, nil, true)
            end
            if self.key then GameTooltip:AddLine(L.COLLAPSE_TIP, nil, nil, nil, true) end
            if ns.Movable(self.key) then GameTooltip:AddLine(L.DRAG_TIP, nil, nil, nil, true) end
            if self.key then GameTooltip:AddLine(L.MENU_TIP, nil, nil, nil, true) end
            GameTooltip:Show()
        end)
        h:SetScript("OnLeave", function(self)
            HoverFold(self, false)
            self.label:SetTextColor(HDR_COLOR[1], HDR_COLOR[2], HDR_COLOR[3])
            GameTooltip:Hide()
        end)
        w.headers[i] = h
    end
    return h
end

-- Ueberschrift eines Bereichs (ab 0.12): groesser, mit Plus und Minus, Rechtsklick fuer das Menue
local function ZoneHeader(w, i)
    local h = w.zoneHeaders[i]
    if h then return h end
    h = CreateFrame("Button", nil, w.content)
    h:SetHeight(ZONE_H)
    h.label = h:CreateFontString(nil, "OVERLAY", w.peon and "GameFontNormalMed2" or "GameFontNormal")
    h.label:SetPoint("LEFT", 0, 0)
    h.label:SetPoint("RIGHT", 0, 0)
    h.label:SetJustifyH("LEFT")
    FoldIcon(h, 14)
    h.icon:SetPoint("LEFT", 0, 0)
    h:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    h:RegisterForDrag("LeftButton")
    -- zoneID 0 = Allgemein (ab 0.13, nicht umbenennbar, nicht verschiebbar), nil = leere Kategorien (nur Schrift)
    h:SetScript("OnClick", function(self, button)
        if CursorKind() or self.zoneID == nil then return end
        if button == "RightButton" then
            ns.ShowMenu(self, ns.ZoneMenuItems(w, self.zoneID))
            return
        end
        if IsShiftKeyDown and IsShiftKeyDown() then w:CollapseAllZones(not self.folded) return end
        w:ToggleCollapse(self.key)
    end)
    h:SetScript("OnDoubleClick", function(self)
        if self.zoneID and self.zoneID > 0 then w:StartZoneRename(self.zoneID) end
    end)
    h:SetScript("OnDragStart", function(self)
        if self.zoneID then ns.StartHeaderDrag(w, self) end   -- ab 0.14 auch Allgemein
    end)
    h:SetScript("OnDragStop", function(self)
        if w.dragKey then ns.StopHeaderDrag(w, self) end
    end)
    h:SetScript("OnEnter", function(self)
        HoverFold(self, true)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.text or "", 1, 1, 1)
        local tip = (self.zoneID == nil and L.EMPTY_CATS_TIP) or (self.zoneID == 0 and L.ZONE_GENERAL_TIP) or L.ZONE_TIP
        GameTooltip:AddLine(tip, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    h:SetScript("OnLeave", function(self) HoverFold(self, false); GameTooltip:Hide() end)
    w.zoneHeaders[i] = h
    return h
end

local function Divider(w, i)
    local d = w.dividers[i]
    if d then return d end
    d = w.content:CreateTexture(nil, "ARTWORK")
    d:SetColorTexture(1, 1, 1, w.peon and 0.18 or 0.12)
    d:SetHeight(1)
    w.dividers[i] = d
    return d
end

-- Feld "+ Neuer Bereich" (ab 0.12): erscheint unten, solange eine Ueberschrift gezogen wird
local function NewZoneField(w)
    if w.newZoneField then return w.newZoneField end
    local b = CreateFrame("Button", nil, w.content)
    b:SetHeight(NEWZONE_H - 6)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(1, 0.82, 0, 0.08)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("CENTER", 0, 0)
    b.text:SetText(L.ZONE_NEW_FIELD)
    b:Hide()
    w.newZoneField = b
    return b
end

-- Knopf "Alles gesehen" an der Ueberschrift von Neu (ab 0.12)
local function SeenButton(w)
    if w.seenBtn then return w.seenBtn end
    local b = CreateFrame("Button", nil, w.content)
    b:SetSize(14, 14)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    b:SetScript("OnClick", function() mod:Call("Alles gesehen", ns.MarkAllSeen, w) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.NEW_SEEN, 1, 1, 1)
        GameTooltip:AddLine(L.NEW_SEEN_TIP, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    w.seenBtn = b
    return b
end

-- Breite einer Ueberschrift in Pixeln (Text plus etwas Luft), 0, wenn das Spiel sie nicht misst
local function TextWidth(h)
    local ok, wdt = pcall(h.label.GetStringWidth, h.label)
    return (ok and ns.Num(wdt)) and math.ceil(wdt) + 4 or 0
end

-- Ablage-Platz fuer eine leere eigene Kategorie (ab 0.7, Einstellung <Fenster>Empty = "slot" oder "drag"):
-- ein leerer Platz statt des langen Hinweises in der Ueberschrift. Kein Taschenknopf, nimmt nur Zuordnungen an.
local function DropSlot(w, i)
    w.dropSlots = w.dropSlots or {}
    local b = w.dropSlots[i]
    if b then return b end
    b = CreateFrame("Button", nil, w.content)
    b:SetSize(SLOT, SLOT)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:RegisterForClicks("LeftButtonUp")
    local function Drop(self)
        if self.target ~= nil and ns.CursorItem() then mod:Call("Bereich", ns.DropOnHeader, self.target) end
    end
    b:SetScript("OnClick", Drop)
    b:SetScript("OnReceiveDrag", Drop)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.text or "", 1, 1, 1)
        GameTooltip:AddLine(L.DROP_SLOT_TIP, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    w.dropSlots[i] = b
    return b
end

---------------------------------------------------------------------------
-- Bereich umbenennen: die Ueberschrift wird zum Eingabefeld (ab 0.12)
---------------------------------------------------------------------------
local function ZoneEdit(w)
    if w.zoneEdit then return w.zoneEdit end
    local e
    local ok = pcall(function() e = CreateFrame("EditBox", nil, w.content, "InputBoxTemplate") end)
    if not ok or not e then e = CreateFrame("EditBox", nil, w.content) end
    e:SetHeight(ZONE_H)
    e:SetAutoFocus(false)
    if e.SetMaxLetters then e:SetMaxLetters(30) end
    e:SetScript("OnEnterPressed", function(self)
        local id = self.zoneID
        self:Hide()
        if id then mod:Call("Bereich", ns.RenameZone, id, self:GetText() or "") end
    end)
    e:SetScript("OnEscapePressed", function(self) self:Hide() end)
    e:SetScript("OnEditFocusLost", function(self) self:Hide() end)
    e:Hide()
    w.zoneEdit = e
    return e
end

function Window:StartZoneRename(id)
    local z = ns.ZoneByID(id)
    if not z then return false end
    for _, h in ipairs(self.zoneHeaders) do
        if h:IsShown() and h.zoneID == id then
            local e = ZoneEdit(self)
            e.zoneID = id
            e:ClearAllPoints()
            e:SetPoint("TOPLEFT", h, "TOPLEFT", 6, 0)
            e:SetWidth(math.max(120, math.min(240, (h:GetWidth() or 200) - 10)))
            e:SetText(z.name)
            e:Show()
            if e.HighlightText then e:HighlightText() end
            if e.SetFocus then e:SetFocus() end
            return true
        end
    end
    -- Bereich gerade nicht zu sehen (leer): Rueckfrage mit Eingabefeld
    if StaticPopup_Show then StaticPopup_Show("PEON_BAGS_ZONE_RENAME", nil, nil, id) end
    return true
end

-- Schluessel der Abschnitte eines Bereichs, wie zuletzt angeordnet (fuer "Alles in die Bank")
function Window:ZoneSectionKeys(id)
    return (self.zoneKeys or {})[id] or {}
end

---------------------------------------------------------------------------
-- Schnellfilter (ab 0.12, Konzept 4.6): Neu, Quest, Ausruestung und je ein Knopf fuer jeden Bereich.
-- Ein Klick blendet alles andere aus, ein zweiter hebt es auf.
---------------------------------------------------------------------------
local FILTERS = { { "new", "CAT_NEW" }, { "quest", "CAT_QUEST" }, { "equip", "CAT_EQUIP" } }
ns.FILTERS = FILTERS

-- passt der Platz zum Filter?
function ns.QuickMatch(key, b, w)
    local info = b.peonInfo
    if not info then return false end
    if key == "new" then
        return ns.IsNewSlot and ns.IsNewSlot(b, w and w.keepNew) or (b.peonIsNew and true or false)
    end
    local cls = ns.ItemClass(info.itemID)
    if key == "quest" then return b.peonQuest or cls == 12 end
    if key == "equip" then return cls == 2 or cls == 4 end
    return false
end

-- verfuegbare Filter dieses Fensters: { { key, text } }
function Window:FilterList(all)
    local list = {}
    local off = type(mod.db.filterOff) == "table" and mod.db.filterOff or {}
    for _, f in ipairs(FILTERS) do
        if all or not off[f[1]] then list[#list + 1] = { key = f[1], text = L[f[2]] } end
    end
    if self:ZonesUsable() then
        local zoff = self:Table("ZonesOff")
        for _, z in ipairs(ns.Zones()) do
            local k = "z:" .. z.id
            if not zoff[z.id] and (all or not off[k]) then list[#list + 1] = { key = k, text = z.name } end
        end
    end
    return list
end

function Window:SetQuickFilter(key)
    if self.quickFilter == key then key = nil end
    self.quickFilter = key
    self.frozen = nil
    if self.Refresh then mod:Call("Filter", self.Refresh) end
end

local function FilterButton(w, i)
    local b = w.filterBtns[i]
    if b then return b end
    b = CreateFrame("Button", nil, w.filterBar, "UIPanelButtonTemplate")
    b:SetHeight(FILTER_H - 4)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" then ns.ShowMenu(self, ns.FilterMenuItems(w)) return end
        mod:Call("Filter", w.SetQuickFilter, w, self.fkey)
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.ftext or "", 1, 1, 1)
        GameTooltip:AddLine(L.FILTER_TIP, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    w.filterBtns[i] = b
    return b
end

-- Leiste der Schnellfilter aufbauen. Rueckgabe: sichtbar?
function Window:UpdateFilterBar()
    local bar = self.filterBar
    if not bar then return false end
    local list = mod.db.filterBar and self:FilterList() or {}
    local valid = false
    for _, f in ipairs(list) do if f.key == self.quickFilter then valid = true end end
    if not valid then self.quickFilter = nil end
    local x, maxW = 0, (self.frame:GetWidth() or MIN_W) - 2 * PAD
    for i, f in ipairs(list) do
        local b = FilterButton(self, i)
        b.fkey, b.ftext = f.key, f.text
        b:SetText(f.text)
        local fs = b.GetFontString and b:GetFontString()
        local tw = fs and fs.GetStringWidth and fs:GetStringWidth()
        local bw = math.max(40, (ns.Num(tw) and tw or (#f.text * 6)) + 16)
        b:SetWidth(bw)
        b:ClearAllPoints()
        b:SetPoint("LEFT", bar, "LEFT", x, 0)
        b:SetShown(x + bw <= maxW or i == 1)
        ns.SetButtonOn(b, self.quickFilter == nil or self.quickFilter == f.key)
        x = x + bw + 3
    end
    for i = #list + 1, #self.filterBtns do self.filterBtns[i]:Hide() end
    bar:SetWidth(math.max(1, x))
    local on = #list > 0
    bar:SetShown(on)
    return on
end

-- Kategorien ausblenden (ab 0.16, Haekchen "Kategorien"): Je Bereich ein Abschnitt ohne Ueberschrift mit allen
-- Gegenstaenden in ihrer Reihenfolge. Haengt ein Gegenstand am Mauszeiger oder wird eine Ueberschrift gezogen,
-- bleiben die Kategorien sichtbar (Ziele zum Ablegen). Leere Kategorien gibt es dann ohnehin nur beim Ziehen.
function Window:CatsShown()
    return self:Setting("ShowCats") ~= false or self:Layout() == "classic"
end

-- Ueberschriften der Kategorien ausblenden (ab 0.17, Einstellung CatTitles im Reiter Layout): Die Kategorien bleiben
-- getrennt an ihrem Platz, nur ohne Ueberschrift. Beim Ziehen erscheinen die Ueberschriften wieder (Ziele zum Ablegen).
function Window:CatTitlesHidden()
    return self.useGroups and self:Setting("CatTitles") == false and self:Layout() ~= "classic"
        and not ns.CursorItem() and not self.dragKey
end

function Window:HideCatHeaders(sections)
    if self.catsCheck then
        local classic = self:Layout() == "classic"
        self.catsCheck:SetChecked(self:Setting("ShowCats") ~= false)
        if classic then self.catsCheck:Disable() else self.catsCheck:Enable() end
        self.catsCheck:SetAlpha(classic and 0.45 or 1)
    end
    if self:CatsShown() or ns.CursorItem() or self.dragKey then return sections end
    local out, byZone = {}, {}
    for _, sec in ipairs(sections) do
        if sec.title and not sec.emptyBottom then
            local zk = sec.zone or 0
            local m = byZone[zk]
            if not m then
                m = { items = {}, key = "m:" .. zk, zone = sec.zone, merged = true }
                byZone[zk] = m
                out[#out + 1] = m
            end
            for _, b in ipairs(sec.items) do m.items[#m.items + 1] = b end
        elseif not sec.title then
            out[#out + 1] = sec
        end
    end
    return out
end

-- Abschnitte nach dem gewaehlten Filter
function Window:FilterSections(sections)
    local fk = self.quickFilter
    if not fk then return sections end
    local zid = tonumber(fk:match("^z:(%d+)$") or "")
    local out = {}
    for _, sec in ipairs(sections) do
        if zid then
            if sec.zone == zid then out[#out + 1] = sec end
        else
            local items = {}
            for _, b in ipairs(sec.items) do
                if ns.QuickMatch(fk, b, self) then items[#items + 1] = b end
            end
            if #items > 0 then
                local s2 = {}
                for k, v in pairs(sec) do s2[k] = v end
                s2.items, s2.keepEmpty, s2.dropSlot = items, nil, nil
                out[#out + 1] = s2
            end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Reiter der Bereiche (ab 0.14, Wunsch KarloDerBaer): oben im Inhalt "Alles", dann "Allgemein" und die Bereiche in
-- ihrer Reihenfolge. Ein Reiter zeigt nur seinen Bereich. Die Leiste rollt waagerecht (Mausrad, Pfeile).
---------------------------------------------------------------------------
-- Reiter dieses Fensters: { { key = nil | 0 | id, text } } oder nil, wenn es keine Bereiche gibt
function Window:ZoneTabList()
    if not self.tabScroll or self.hideZoneTabs or not self:ZonesUsable() then return nil end
    local off = self:Table("ZonesOff")
    local list, any = { { key = nil, text = L.TAB_ALL } }, false
    for _, id in ipairs(ns.ZoneOrder()) do
        if id == 0 then
            list[#list + 1] = { key = 0, text = L.ZONE_GENERAL }
        else
            local z = ns.ZoneByID(id)
            if z and not off[id] then list[#list + 1] = { key = id, text = z.name } any = true end
        end
    end
    return any and list or nil
end

function Window:SetZoneTab(key)
    self.zoneTab = key
    self.frozen = nil
    if self.Refresh then mod:Call("Reiter", self.Refresh) end
end

function Window:ScrollZoneTabs(dx)
    local sf = self.tabScroll
    if not sf then return end
    local hs = self.tabScrollX or sf:GetHorizontalScroll()
    local cur = type(hs) == "number" and hs or 0
    local max = math.max(0, (self.tabChild:GetWidth() or 0) - (sf:GetWidth() or 0))
    local v = math.max(0, math.min(max, cur + (tonumber(dx) or 0)))
    sf:SetHorizontalScroll(v)
    self.tabScrollX = v
    if self.tabLeft then if v > 0 then self.tabLeft:Enable() else self.tabLeft:Disable() end end
    if self.tabRight then if v < max then self.tabRight:Enable() else self.tabRight:Disable() end end
end

-- Ab 0.15 wie eine Taskleiste (Wunsch KarloDerBaer): dunkles Band ueber die ganze Breite, darin flache Knoepfe,
-- der gewaehlte hell mit goldener Unterkante, unter dem Band eine goldene Linie als Grenze zum Bereich.
local BAR_H = TAB_H - 4   -- Hoehe des Bands, darunter 4 Punkte Abstand zum Inhalt

-- Band der Taskleiste (ab 0.18 auch fuer das Fenster Einstellen)
local function NewBand(parent)
    local band = CreateFrame("Frame", nil, parent)
    band:SetHeight(BAR_H)
    band.bg = band:CreateTexture(nil, "BACKGROUND")
    band.bg:SetAllPoints()
    band.bg:SetColorTexture(0, 0, 0, 0.5)
    band.top = band:CreateTexture(nil, "BORDER")
    band.top:SetPoint("TOPLEFT", 0, 0)
    band.top:SetPoint("TOPRIGHT", 0, 0)
    band.top:SetHeight(1)
    band.top:SetColorTexture(1, 1, 1, 0.08)
    band.line = band:CreateTexture(nil, "BORDER")
    band.line:SetPoint("BOTTOMLEFT", 0, 0)
    band.line:SetPoint("BOTTOMRIGHT", 0, 0)
    band.line:SetHeight(1)
    band.line:SetColorTexture(1, 0.82, 0, 0.55)
    return band
end

local function TabBand(w)
    if w.tabBand then return w.tabBand end
    local band = NewBand(w.frame)
    band:Hide()
    w.tabBand = band
    return band
end

-- flacher Knopf der Taskleiste (ab 0.18 auch fuer das Fenster Einstellen)
local function FlatTab(parent)
    local t = CreateFrame("Button", nil, parent)
    t:SetHeight(BAR_H - 4)
    t.bg = t:CreateTexture(nil, "BACKGROUND")
    t.bg:SetAllPoints()
    t.sel = t:CreateTexture(nil, "BORDER")
    t.sel:SetPoint("BOTTOMLEFT", 0, 0)
    t.sel:SetPoint("BOTTOMRIGHT", 0, 0)
    t.sel:SetHeight(2)
    t.sel:SetColorTexture(1, 0.82, 0, 1)
    t.label = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    t.label:SetPoint("CENTER", 0, 1)
    local hl = t:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.1)
    return t
end

local function ZoneTabButton(w, i)
    local t = w.zoneTabBtns[i]
    if t then return t end
    t = FlatTab(w.tabChild)
    t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    t:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if self.zkey ~= nil then ns.ShowMenu(self, ns.ZoneMenuItems(w, self.zkey)) end
            return
        end
        mod:Call("Reiter", w.SetZoneTab, w, self.zkey)
    end)
    t:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.ztext or "", 1, 1, 1)
        GameTooltip:AddLine(self.zkey == nil and L.TAB_ALL_TIP or L.TAB_ZONE_TIP, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    w.zoneTabBtns[i] = t
    return t
end

local function TabLook(t, sel)
    if sel then
        t.bg:SetColorTexture(1, 0.82, 0, 0.22)
        t.label:SetTextColor(1, 1, 1)
    else
        t.bg:SetColorTexture(1, 1, 1, 0.05)
        t.label:SetTextColor(1, 0.82, 0)
    end
    t.sel:SetShown(sel)
    t.peonSel = sel
end

-- Reiter als Taskleiste fuer andere Fenster (ab 0.18, Fenster Einstellen, Konzept Peon_Bags_Einstellen.md):
-- Band ueber die volle Breite, darin gleich breite Knoepfe. defs = { { key, text, tip }, ... }
-- Rueckgabe wie Peon.UI.TopTabs: Liste der Knoepfe, tabs:Select(key), tabs.selected, dazu tabs.band
function ns.TaskTabs(parent, defs, onSelect)
    local band = NewBand(parent)
    local tabs = { band = band }
    local function Select(key)
        for _, t in ipairs(tabs) do TabLook(t, t.key == key) end
        tabs.selected = key
        if onSelect then onSelect(key) end
    end
    for i, d in ipairs(defs) do
        local t = FlatTab(band)
        t.key = d[1]
        t.label:SetText(d[2])
        t:SetScript("OnClick", function() Select(d[1]) end)
        if d[3] then
            t:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(d[2], 1, 1, 1)
                GameTooltip:AddLine(d[3], nil, nil, nil, true)
                GameTooltip:Show()
            end)
            t:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        TabLook(t, false)
        tabs[i] = t
    end
    function tabs.Layout()
        local w = band:GetWidth()
        if not ns.Num(w) or w <= 0 then return end
        local n = #tabs
        local bw = math.floor((w - 4 - 3 * (n - 1)) / n)
        for i, t in ipairs(tabs) do
            t:ClearAllPoints()
            t:SetPoint("LEFT", band, "LEFT", 2 + (i - 1) * (bw + 3), 0)
            t:SetWidth(bw)
        end
    end
    if band.HookScript then band:HookScript("OnSizeChanged", tabs.Layout) end
    tabs.Select = function(_, key) Select(key) end
    return tabs
end

-- Reiter anordnen. top = Abstand von oben im Fenster, full = Breite des Inhalts. Rueckgabe: sichtbar?
function Window:LayoutZoneTabs(list, top, full)
    local sf = self.tabScroll
    if not sf then return false end
    local band = TabBand(self)
    if not list then
        sf:Hide()
        band:Hide()
        self.tabLeft:Hide(); self.tabRight:Hide()
        return false
    end
    local f = self.frame
    local x, selX, selW = 2, 0, 0
    for i, d in ipairs(list) do
        local t = ZoneTabButton(self, i)
        t.zkey, t.ztext = d.key, d.text
        t.label:SetText(d.text)
        local tw = t.label:GetStringWidth()
        local bw = math.max(44, (ns.Num(tw) and tw or #d.text * 6) + 20)
        t:SetWidth(bw)
        t:ClearAllPoints()
        t:SetPoint("LEFT", self.tabChild, "LEFT", x, 0)
        t:Show()
        local sel = d.key == self.zoneTab
        TabLook(t, sel)
        if sel then selX, selW = x, bw end
        x = x + bw + 3
    end
    for i = #list + 1, #self.zoneTabBtns do self.zoneTabBtns[i]:Hide() end
    self.tabChild:SetSize(math.max(1, x), BAR_H)
    -- Band ueber die volle Breite des Inhalts
    local lv = f:GetFrameLevel()
    local lvl = (type(lv) == "number" and lv or 1) + 5
    band:ClearAllPoints()
    band:SetPoint("TOPLEFT", f, "TOPLEFT", PAD - 4, -top)
    band:SetWidth(full + 8)
    band:SetFrameLevel(lvl - 1)
    band:Show()
    local over = x > full
    local view = over and (full - 40) or full
    sf:ClearAllPoints()
    sf:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + (over and 20 or 0), -top)
    sf:SetSize(math.max(1, view), BAR_H)
    sf:SetFrameLevel(lvl)
    self.tabLeft:SetFrameLevel(lvl)
    self.tabRight:SetFrameLevel(lvl)
    sf:Show()
    self.tabLeft:SetShown(over)
    self.tabRight:SetShown(over)
    if over then
        self.tabLeft:ClearAllPoints()
        self.tabLeft:SetPoint("RIGHT", sf, "LEFT", -1, 0)
        self.tabRight:ClearAllPoints()
        self.tabRight:SetPoint("LEFT", sf, "RIGHT", 1, 0)
    end
    -- gewaehlten Reiter sichtbar halten
    local cur = self.tabScrollX or 0
    if selX < cur then cur = selX elseif selX + selW > cur + view then cur = selX + selW - view end
    self.tabScrollX = cur
    self:ScrollZoneTabs(0)
    return true
end

---------------------------------------------------------------------------
-- Planung
---------------------------------------------------------------------------
-- Abschnitte auf Zeilen verteilen, rein rechnerisch (ab 0.7, vorher Teil von Arrange).
-- blocks: { n = Plaetze, titled = mit Ueberschrift, headerW = Breite der Ueberschrift, folded, width = eigene Spalten }
-- o: { cols, pack, fill, narrow, hdrH, secGap }
--   pack:   kleine Abschnitte teilen sich eine Zeile (ab 0.6). Ohne Ueberschrift oder volle Breite: allein.
--   hdrH, secGap (ab 0.17): Hoehe der Ueberschrift und Abstand der Zeilen. Ohne Ueberschriften der Kategorien
--           (Einstellung CatTitles) ist die Ueberschrift 0 hoch und der Abstand so gross wie nebeneinander.
--   fill:   ein Abschnitt kommt in die erste Zeile, in der er noch Platz hat, nicht nur in die letzte.
--   narrow: ein grosser Abschnitt (mehr Plaetze als Spalten) wird so schmal, wie es bei gleich vielen Reihen geht.
--   width:  eigene Spaltenzahl des Abschnitts (Breite je Abschnitt), gilt vor narrow.
-- Rueckgabe: { [i] = { x, y, c = Spalten der Plaetze, width, height } }, Hoehe
function ns.PlanLayout(blocks, o)
    if o.balance and o.pack then return ns.PlanBalanced(blocks, o) end
    local HDR_H, SEC_GAP = o.hdrH or HDR_H, o.secGap or SEC_GAP
    local cols = o.cols
    local step = SLOT + GAP
    local full = cols * step - GAP
    local res, lines = {}, {}
    for i, bl in ipairs(blocks) do
        local n = bl.folded and 0 or bl.n
        local alone = not o.pack or not bl.titled
        local c
        if ns.Num(bl.width) and bl.width > 0 then c = math.min(bl.width, cols)
        elseif alone then c = cols
        elseif n <= cols then c = math.max(1, n)
        elseif o.narrow then c = math.ceil(n / math.ceil(n / cols))
        else c = cols end
        local rows = n > 0 and math.ceil(n / c) or 0
        local width = n > 0 and math.min(n, c) * step - GAP or 0
        width = math.min(full, math.max(width, bl.headerW or 0, 1))
        if alone or width >= full then alone, width = true, full end
        local p = { c = c, width = width, alone = alone,
                    height = (bl.titled and HDR_H or 0) + rows * step }
        res[i] = p
        -- Zeile suchen: ohne fill nur die letzte, mit fill die erste mit genug Platz
        local line
        if not alone then
            local first = o.fill and 1 or #lines
            for k = math.max(1, first), #lines do
                local l = lines[k]
                if not l.alone and l.used + PACK_GAP + width <= full then line = l break end
            end
        end
        if line then
            p.x = line.used + PACK_GAP
            line.used = p.x + width
            line.h = math.max(line.h, p.height)
        else
            line = { alone = alone, used = width, h = p.height }
            p.x = 0
            lines[#lines + 1] = line
        end
        line[#line + 1] = p
    end
    local y = 0
    for k, l in ipairs(lines) do
        if k > 1 then y = y + SEC_GAP end
        for _, p in ipairs(l) do p.y, p.line = y, k end
        y = y + l.h
    end
    return res, y
end

-- Zeilen ausgleichen (ab 0.11, o.balance): Die Abschnitte bleiben in ihrer Reihenfolge. Fuer alle Zeilen zusammen
-- wird geplant, welche Abschnitte sich eine Zeile teilen und in wie vielen Reihen sie dort umbrechen, so dass das
-- Fenster am niedrigsten wird. Kein Abschnitt wird schmaler als MIN_C Spalten (ausser er hat weniger Plaetze).
-- Bleibt in einer Zeile Breite uebrig, werden ihre Abschnitte wieder breiter, solange sie dadurch Reihen sparen.
-- Stapeln (o.stack): Ist ein Abschnitt niedriger als seine Zeile, kommt ein spaeterer Abschnitt derselben Zeile
-- darunter, wenn er in die Hoehe passt und die Zeile dadurch schmaler bleibt als mit einer weiteren Spalte.
-- Abschnitte eines Stapels stehen an derselben Stelle x, p.dy ist der Abstand zur Oberkante der Zeile.
local MIN_C = 3
function ns.PlanBalanced(blocks, o)
    local HDR_H, SEC_GAP = o.hdrH or HDR_H, o.secGap or SEC_GAP
    local cols = o.cols
    local step = SLOT + GAP
    local full = cols * step - GAP
    local N = #blocks
    local function Count(bl) return bl.folded and 0 or bl.n end
    local function Size(bl, c)
        local n = Count(bl)
        local rows = n > 0 and math.ceil(n / c) or 0
        local width = math.min(full, math.max(n > 0 and c * step - GAP or 0, bl.headerW or 0, 1))
        return width, (bl.titled and HDR_H or 0) + rows * step
    end
    -- Form bei hoechstens maxRows Reihen, so schmal wie moeglich: Spalten, Breite, Hoehe (nil = passt nicht)
    local function Shape(bl, maxRows)
        local n = Count(bl)
        local c
        if n == 0 then c = 1
        elseif ns.Num(bl.width) and bl.width > 0 then c = math.min(bl.width, cols)
        else c = math.min(cols, math.max(math.ceil(n / maxRows), math.min(n, MIN_C))) end
        if n > 0 and math.ceil(n / c) > maxRows then return nil end
        local w, h = Size(bl, c)
        return c, w, h
    end
    -- Zeile aus den Abschnitten i..j, Zeilenhoehe hoechstens H (R Reihen). Rueckgabe: Hoehe, Plan je Abschnitt
    local function Line(i, j, H, R)
        local stacks, used = {}, -PACK_GAP
        local plan = {}
        for k = i, j do
            local bl = blocks[k]
            local n = Count(bl)
            local c2, w2, h2 = Shape(bl, R)
            if not c2 then return nil end
            local best, bc, bw, bh, grow
            if o.stack then
                for _, s in ipairs(stacks) do
                    local rest = H - s.h - SEC_GAP
                    local rows = math.floor((rest - HDR_H) / step)
                    if rest >= HDR_H and (rows >= 1 or n == 0) then
                        local c, w, h = Shape(bl, math.max(rows, 1))
                        if c and s.h + SEC_GAP + h <= H then
                            local g = math.max(s.w, w) - s.w
                            if not best or g < grow then best, bc, bw, bh, grow = s, c, w, h, g end
                        end
                    end
                end
            end
            local p
            if best and grow < PACK_GAP + w2 then
                p = { c = bc, width = bw, height = bh, bl = bl }
                used = used + grow
                best.w, best.h = best.w + grow, best.h + SEC_GAP + bh
                best[#best + 1] = p
            else
                p = { c = c2, width = w2, height = h2, bl = bl }
                local s = { w = w2, h = h2, p }
                stacks[#stacks + 1] = s
                used = used + PACK_GAP + w2
            end
            plan[k] = p
            if used > full then return nil end
        end
        -- uebrige Breite: Abschnitte breiter machen, solange das Reihen spart (im Stapel bis zu dessen Breite)
        local left = full - used
        for _, s in ipairs(stacks) do
            local add = 0
            for _, p in ipairs(s) do
                local bl = p.bl
                local n = Count(bl)
                if n > 0 and not (ns.Num(bl.width) and bl.width > 0) then
                    local rows = math.ceil(n / p.c)
                    for c = math.min(n, cols), p.c + 1, -1 do
                        local w, h = Size(bl, c)
                        local g = math.max(0, w - s.w - add)
                        if math.ceil(n / c) < rows and g <= left - add then
                            p.c, p.width, p.height, add = c, w, h, add + g
                            break
                        end
                    end
                end
            end
            -- nur so viel nehmen, wie der breiteste Abschnitt des Stapels braucht
            local w = 0
            for _, p in ipairs(s) do w = math.max(w, p.width) end
            add = math.max(0, w - s.w)
            s.w, left = s.w + add, left - add
        end
        local x, top = 0, 0
        for _, s in ipairs(stacks) do
            local dy = 0
            for _, p in ipairs(s) do
                p.x, p.dy, p.bl = x, dy, nil
                dy = dy + p.height + SEC_GAP
            end
            top = math.max(top, dy - SEC_GAP)
            x = x + s.w + PACK_GAP
        end
        return top, plan
    end
    -- beste Aufteilung in Zeilen, von hinten geplant: best[i] = niedrigste Hoehe ab Abschnitt i
    local best = { [N + 1] = { h = 0 } }
    for i = N, 1, -1 do
        local bl = blocks[i]
        if not bl.titled then
            -- ohne Ueberschrift: allein, volle Breite
            local n = Count(bl)
            local p = { c = cols, width = full, height = (n > 0 and math.ceil(n / cols) or 0) * step, x = 0, dy = 0, alone = true }
            best[i] = { h = p.height + (i < N and SEC_GAP or 0) + best[i + 1].h, j = i, lh = p.height, plan = { [i] = p } }
        else
            local maxR = 1
            for j = i, N do
                if not blocks[j].titled then break end
                local bj, n = blocks[j], Count(blocks[j])
                local cmin = ns.Num(bj.width) and bj.width > 0 and math.min(bj.width, cols) or math.min(n, MIN_C)
                maxR = math.max(maxR, math.ceil(n / math.max(1, cmin)))
                local lh, plan
                for R = 1, maxR do
                    local h, p = Line(i, j, HDR_H + R * step, R)
                    if h and (not lh or h < lh) then lh, plan = h, p end
                end
                if not lh then break end   -- passt schon so nicht, mit weiteren Abschnitten erst recht nicht
                local total = lh + (j < N and SEC_GAP or 0) + best[j + 1].h
                if not best[i] or total < best[i].h then best[i] = { h = total, j = j, lh = lh, plan = plan } end
            end
            if not best[i] then   -- Sicherheitsnetz: allein, so breit wie moeglich
                local c = ns.Num(bl.width) and bl.width > 0 and math.min(bl.width, cols) or cols
                local w, h = Size(bl, c)
                local p = { c = c, width = w, height = h, x = 0, dy = 0, alone = true }
                best[i] = { h = h + (i < N and SEC_GAP or 0) + best[i + 1].h, j = i, lh = h, plan = { [i] = p } }
            end
        end
    end
    local res, y, line, i = {}, 0, 0, 1
    while i <= N do
        local b = best[i]
        line = line + 1
        for k = i, b.j do
            local p = b.plan[k]
            p.y, p.line = y + p.dy, line
            if not p.alone then p.alone = p.x == 0 and p.dy == 0 and p.width >= full and i == b.j end
            res[k] = p
        end
        y = y + b.lh + (b.j < N and SEC_GAP or 0)
        i = b.j + 1
    end
    return res, y
end

-- Anordnung festhalten (ab 0.10, Einstellung holdLayout): Jeder Abschnitt bleibt in seiner Zeile an seiner Stelle und
-- behaelt seine Breite. Waechst er, bekommt er weitere Reihen, statt dass die anderen Abschnitte springen. Leere
-- Abschnitte lassen ihren Platz frei, ganz leere Zeilen fallen weg. Beim naechsten Oeffnen wird wieder neu geplant.
-- Ab 0.12:
--   * Luecken statt Nachruecken: Wer einen Abschnitt verlaesst, hinterlaesst eine Luecke (false in bl.items), damit
--     der naechste Gegenstand nicht unter die Maus rutscht. Neue Gegenstaende kommen hinten an.
--   * Notbremse: Wuerde ein Abschnitt mehr als 2 Reihen dazubekommen, gibt HoldLayout nil zurueck (neu planen).
--   * Neue Abschnitte vor dem ersten festgehaltenen (zum Beispiel "Neu") kommen oben dazu, die anderen unten.
-- frozen = { cols, n = Zahl der Zeilen, blocks = { [Schluessel] = { line, x, c, width, alone, dy, rows, items } } }
local MAX_GROW = 2
function ns.FreezePlan(blocks, plan, cols)
    local fr = { cols = cols, n = 0, blocks = {} }
    for i, bl in ipairs(blocks) do
        local p = plan[i]
        if bl.key and p then
            local n = bl.folded and 0 or (bl.n or 0)
            local items, ids
            if type(bl.items) == "table" then
                items, ids = {}, {}
                for k, b in ipairs(bl.items) do items[k], ids[k] = b, ns.HoldKey(b) end
            end
            fr.blocks[bl.key] = { line = p.line, x = p.x, c = p.c, width = p.width, alone = p.alone, dy = p.dy or 0,
                                  rows = n > 0 and math.ceil(n / math.max(1, p.c)) or 0, items = items, ids = ids }
        end
        if p and p.line and p.line > fr.n then fr.n = p.line end
    end
    return fr
end

-- Kennung eines Platzes fuers Festhalten (ab 0.16.1): Ein zusammengefasster Gegenstand (ns.MergeSame setzt peonHoldKey)
-- wird ueber den Gegenstand erkannt, nicht ueber den Platz. Verschwindet der sichtbare Stapel (verkauft, verbraucht),
-- zeigt ein anderer Platz denselben Gegenstand und bleibt an derselben Stelle. Sonst false (Erkennung ueber den Platz).
function ns.HoldKey(b)
    if type(b) == "table" and b.peonHoldKey ~= nil then return b.peonHoldKey end
    return false
end

-- Neu hinzugekommener leerer Taschenplatz (ab 0.16.1): Waehrend des Festhaltens nicht hinten anhaengen, sonst waechst
-- das Raster bei jedem Verkauf aus einem zusammengefassten Stapel oder aus einem anderen Abschnitt. Beim naechsten
-- Neuordnen erscheint er wieder. Ablage-Plaetze und zusammengefasste freie Plaetze (peonFree) bleiben sichtbar.
local function NewEmptySlot(b)
    return type(b) == "table" and b.peonBag ~= nil and b.peonInfo == nil and not b.peonFree
end

-- Luecken einsetzen: Reihenfolge wie festgehalten, Gegangene als false, Neue hinten.
-- old = festgehaltene Plaetze, now = Plaetze jetzt, ids = Kennungen zu old (ns.HoldKey beim Festhalten)
-- Rueckgabe: Liste mit Luecken, Reihenfolge fuer das naechste Mal (ohne Luecken: Wer zurueckkommt, nimmt seinen
-- Platz) und die Kennungen dazu
local function WithGaps(old, now, ids)
    ids = ids or {}
    local present, used, byKey, pick = {}, {}, {}, {}
    for _, b in ipairs(now) do
        if b then
            present[b] = true
            local k = ns.HoldKey(b)
            if k ~= false and byKey[k] == nil then byKey[k] = b end
        end
    end
    -- 1. zusammengefasste Gegenstaende ueber ihre Kennung
    for i in ipairs(old) do
        local k = ids[i]
        local b = k ~= nil and k ~= false and byKey[k] or nil
        if b and not used[b] then pick[i], used[b] = b, true end
    end
    -- 2. alle anderen ueber den Platz
    for i, b in ipairs(old) do
        if not pick[i] and b and present[b] and not used[b] then pick[i], used[b] = b, true end
    end
    local list, order, orderIds = {}, {}, {}
    for i, b in ipairs(old) do
        local cur = pick[i]
        list[#list + 1] = cur or false
        if cur then
            order[#order + 1] = cur
            orderIds[#order] = ns.HoldKey(cur)
        elseif b then
            order[#order + 1] = b
            orderIds[#order] = ids[i] or false
        end
    end
    for _, b in ipairs(now) do
        if b and not used[b] and not NewEmptySlot(b) then
            list[#list + 1] = b
            order[#order + 1] = b
            orderIds[#order] = ns.HoldKey(b)
        end
    end
    while #list > 0 and list[#list] == false do list[#list] = nil end
    return list, order, orderIds
end
ns.WithGaps = WithGaps

function ns.HoldLayout(blocks, frozen, o)
    local HDR_H, SEC_GAP = o.hdrH or HDR_H, o.secGap or SEC_GAP
    local step = SLOT + GAP
    local res, lines, rest = {}, {}, {}
    local firstFrozen
    local gapped = {}
    for i, bl in ipairs(blocks) do
        local f = bl.key and frozen.blocks[bl.key]
        if f then
            firstFrozen = firstFrozen or i
            local items, n, order, orderIds = bl.items, bl.folded and 0 or bl.n, nil, nil
            if f.items and type(bl.items) == "table" and not bl.folded then
                items, order, orderIds = WithGaps(f.items, bl.items, f.ids)
                n = #items
            end
            -- in die festgehaltene Breite hinein wachsen (sie kann wegen der Ueberschrift breiter sein)
            local c = f.alone and f.c or math.max(f.c, math.floor((f.width + GAP) / step))
            c = math.max(1, math.min(c, o.cols))
            local rows = n > 0 and math.ceil(n / c) or 0
            if f.rows and rows > f.rows + MAX_GROW then return nil end   -- Notbremse (ab 0.12)
            gapped[i] = { items, order, orderIds }
            local p = { c = c, x = f.x, width = f.width, alone = f.alone, line = f.line, order = f.dy or 0,
                        height = (bl.titled and HDR_H or 0) + rows * step }
            res[i] = p
            local l = lines[f.line]
            if not l then l = { h = 0 } lines[f.line] = l end
            l[#l + 1] = p
        else
            rest[#rest + 1] = i
        end
    end
    -- erst jetzt (ohne Notbremse) die Luecken uebernehmen
    for i, g in pairs(gapped) do
        local bl = blocks[i]
        if g[2] then
            bl.items, bl.n = g[1], #g[1]
            frozen.blocks[bl.key].items, frozen.blocks[bl.key].ids = g[2], g[3]
        end
    end
    local top, bottom = {}, {}
    for _, i in ipairs(rest) do
        if firstFrozen and i < firstFrozen then top[#top + 1] = i else bottom[#bottom + 1] = i end
    end
    local y, first = 0, true
    local function PlanRest(list)
        if #list == 0 then return end
        local sub = {}
        for k, i in ipairs(list) do sub[k] = blocks[i] end
        local p2, h2 = ns.PlanLayout(sub, o)
        if not first then y = y + SEC_GAP end
        first = false
        for k, i in ipairs(list) do
            p2[k].y = p2[k].y + y
            res[i] = p2[k]
        end
        y = y + h2
    end
    PlanRest(top)
    for k = 1, frozen.n do
        local l = lines[k]
        if l then
            if not first then y = y + SEC_GAP end
            first = false
            -- gestapelte Abschnitte (gleiches x, ab 0.11) neu untereinander setzen, falls einer gewachsen ist
            table.sort(l, function(a, b) if a.x ~= b.x then return a.x < b.x end return a.order < b.order end)
            local lastX, dy = nil, 0
            for _, p in ipairs(l) do
                if p.x ~= lastX then lastX, dy = p.x, 0 end
                p.y, p.dy, p.order = y + dy, dy, nil
                dy = dy + p.height + SEC_GAP
                l.h = math.max(l.h, dy - SEC_GAP)
            end
            y = y + l.h
        end
    end
    PlanRest(bottom)
    return res, y
end

---------------------------------------------------------------------------
-- Bereiche (ab 0.12): Abschnitte ohne Bereich oben, dann je Bereich ein eigener Teil mit Ueberschrift.
-- Jeder Teil wird fuer sich ueber die volle Breite geplant, dazwischen eine duenne Linie.
-- seg = { key = "loose" | "z:<id>" | "new", zone, list = { Nummern der Bloecke }, folded, count }
---------------------------------------------------------------------------
-- Ab 0.13: Der lose Teil heisst "Allgemein" und bekommt eine Ueberschrift, sobald es Bereiche gibt (zoneID 0).
-- Leere Kategorien (nur beim Ziehen eines Gegenstands vorhanden) stehen gesammelt unten ("empty").
function Window:BuildSegments(blocks)
    local zonesOn = self:ZonesUsable()
    local col = self:Table("Collapsed")
    local loose = { key = "loose", list = {}, count = 0 }
    local segs, byZone = {}, {}
    if zonesOn then
        -- ab 0.14 in der Reihenfolge mit "Allgemein" (id 0)
        local off = self:Table("ZonesOff")
        for _, id in ipairs(ns.ZoneOrder()) do
            local z = id ~= 0 and ns.ZoneByID(id) or nil
            if id == 0 then
                segs[#segs + 1] = loose
            elseif z and not off[id] then
                local s = { key = "z:" .. id, zone = z, list = {}, folded = col["z:" .. id] and true or false, count = 0 }
                byZone[id] = s
                segs[#segs + 1] = s
            end
        end
    else
        segs[1] = loose
    end
    local anyZone = next(byZone) ~= nil
    local empty = { key = "empty", emptySeg = true, list = {}, title = L.EMPTY_CATS }
    for i, bl in ipairs(blocks) do
        local s = (bl.emptyBottom and empty) or (bl.zone and byZone[bl.zone]) or loose
        s.list[#s.list + 1] = i
        if s.count then
            for _, b in ipairs(bl.sec.items) do if b and b.peonInfo then s.count = s.count + 1 end end
        end
    end
    -- Reiter oben (ab 0.14): nur ein Bereich, ohne grosse Ueberschrift (der Reiter nennt ihn)
    local tab = zonesOn and self.zoneTab or nil
    local out, zonesShown = {}, 0
    for _, s in ipairs(segs) do
        local show = #s.list > 0 or (s.zone and self.dragKey) or (s == loose and self.dragKey and anyZone)
        if tab ~= nil then show = show and ((tab == 0 and s == loose) or (s.zone ~= nil and s.zone.id == tab)) end
        if show then
            out[#out + 1] = s
            if s.zone then zonesShown = zonesShown + 1 end
        end
    end
    if tab ~= nil then
        for _, s in ipairs(out) do s.noHeader, s.folded = true, false end
    elseif zonesOn and (zonesShown > 0 or (self.dragKey and anyZone)) then
        -- Ueberschrift "Allgemein", wenn ausser ihm noch ein Bereich zu sehen ist
        loose.general = true
        loose.title = L.ZONE_GENERAL
        loose.folded = col["z:general"] and true or false
    end
    if #empty.list > 0 then out[#out + 1] = empty end
    local kind = self.dragKey and ns.Movable(self.dragKey)
    if zonesOn and kind and kind ~= "zone" then out[#out + 1] = { key = "new", newZone = true, list = {} } end
    return out
end

-- Kennung der festgehaltenen Teile. Teile, die nur beim Ziehen dazukommen (leere Kategorien, "+ Neuer Bereich"),
-- zaehlen nicht: Sonst wuerde das Aufnehmen eines Gegenstands alles neu ordnen.
local function SegSig(segs)
    local t = {}
    for _, s in ipairs(segs) do
        if not s.emptySeg and not s.newZone then t[#t + 1] = s.key .. (s.folded and "-" or "+") end
    end
    return table.concat(t, "|")
end

-- Teil mit grosser Ueberschrift (Bereich, Allgemein, leere Kategorien)
local function HasHeader(s) return (s.zone ~= nil or s.general or s.emptySeg) and not s.noHeader end

local function SubBlocks(blocks, s)
    local sub = {}
    for j, i in ipairs(s.list) do sub[j] = blocks[i] end
    return sub
end

-- Hoehe aller Teile (ohne die Plaene zu veraendern)
local function TotalHeight(segs, heights)
    local y = 0
    for k, s in ipairs(segs) do
        if k > 1 then y = y + SEG_GAP end
        if HasHeader(s) then y = y + ZONE_H end
        if s.newZone then y = y + NEWZONE_H end
        if not s.folded then y = y + (heights[k] or 0) end
    end
    return y
end

-- Lage der Teile festlegen und die Plaene um ihren Anfang verschieben. Rueckgabe: Gesamthoehe
local function Compose(segs, plans, heights)
    local y = 0
    for k, s in ipairs(segs) do
        s.divY = nil
        if k > 1 then
            s.divY = y + math.floor(SEG_GAP / 2)
            y = y + SEG_GAP
        end
        s.y = y
        if HasHeader(s) then y = y + ZONE_H end
        if s.newZone then y = y + NEWZONE_H end
        s.by = y
        local plan = plans[k]
        if plan and not s.folded then
            for j = 1, #s.list do if plan[j] then plan[j].y = plan[j].y + y end end
            y = y + (heights[k] or 0)
        end
    end
    return y
end

local function PlanSegments(segs, blocks, o)
    local plans, heights = {}, {}
    for k, s in ipairs(segs) do
        if not s.folded and #s.list > 0 then
            plans[k], heights[k] = ns.PlanLayout(SubBlocks(blocks, s), o)
        else
            heights[k] = 0
        end
    end
    return plans, heights
end

-- Zeilen neu planen, bei "Spaltenzahl automatisch" mit der Spaltenzahl der kleinsten Flaeche.
-- Rueckgabe: Spalten, Plaene je Teil, Hoehen je Teil
function Window:PlanFresh(segs, blocks, opts)
    local cols = self:Cols()
    opts.cols = cols
    local plans, heights = PlanSegments(segs, blocks, opts)
    if self:Setting("AutoCols") then
        local minW = self.minW or MIN_W
        local function Area(c, h) return math.max(minW, PAD * 2 + c * (SLOT + GAP) - GAP) * math.max(h, SLOT) end
        local best = Area(cols, TotalHeight(segs, heights))
        for c = cols - 1, 6, -1 do
            local o2 = { cols = c, pack = opts.pack, fill = opts.fill, narrow = opts.narrow,
                         balance = opts.balance, stack = opts.stack, hdrH = opts.hdrH, secGap = opts.secGap }
            local p2, h2 = PlanSegments(segs, blocks, o2)
            local a = Area(c, TotalHeight(segs, h2))
            if a < best then best, cols, plans, heights = a, c, p2, h2 end
        end
    end
    opts.cols = cols
    return cols, plans, heights
end

local function FreezeSegments(segs, blocks, plans, cols)
    local fr = { cols = cols, segs = {} }
    for k, s in ipairs(segs) do
        if plans[k] then fr.segs[s.key] = ns.FreezePlan(SubBlocks(blocks, s), plans[k], cols) end
    end
    return fr
end

-- festgehaltene Teile planen. Rueckgabe: Plaene, Hoehen oder nil (Notbremse, neu planen)
local function HoldSegments(segs, blocks, frozen, o)
    local plans, heights = {}, {}
    for k, s in ipairs(segs) do
        if not s.folded and #s.list > 0 then
            local sub = SubBlocks(blocks, s)
            local fz = frozen.segs[s.key]
            if fz then
                local p, h = ns.HoldLayout(sub, fz, o)
                if not p then return nil end
                plans[k], heights[k] = p, h
            else
                plans[k], heights[k] = ns.PlanLayout(sub, o)
            end
        else
            heights[k] = 0
        end
    end
    return plans, heights
end

---------------------------------------------------------------------------
-- Abschnitte anordnen.
-- sections = { { title = Text oder nil, items = { Knopf, ... }, keepEmpty, target, key, zone }, ... }
-- keepEmpty = Ueberschrift auch ohne Gegenstaende zeigen
-- target = nimmt abgelegte Gegenstaende an (Kategorie-id oder ns.GROUP_NONE, siehe Groups.lua), nil = reine Schrift
-- Mit "nebeneinander" (ab 0.6, Einstellung <Fenster>Pack) teilen sich kleine Abschnitte eine Zeile, wenn sie
-- zusammen in die Breite passen. Ab 0.7: Luecken fuellen, grosse Abschnitte schmaler, Breite je Abschnitt,
-- Spaltenzahl automatisch, Ablage-Platz leerer eigener Kategorien. Ab 0.12: Bereiche, Schnellfilter, Luecken.
---------------------------------------------------------------------------
function Window:Arrange(sections, allButtons)
    local f = self.frame
    -- im Kampf: geschuetzte Knoepfe nicht bewegen, spaeter nachholen
    for _, sec in ipairs(sections) do
        for _, b in ipairs(sec.items) do
            if ns.Locked(b) then
                ns.Defer("arrange:" .. self.key, function() self:Arrange(sections, allButtons) end)
                return false
            end
        end
    end
    local pack = self:Setting("Pack") ~= false
    local opts = { pack = pack, fill = pack and self:Setting("Fill") and true or false,
                   narrow = pack and self:Setting("Narrow") and true or false,
                   balance = pack and self:Setting("Balance") and true or false }
    opts.stack = opts.balance and self:Setting("Stack") and true or false
    local widths = self:Table("Widths")
    local hi, di, zi, dvi = 0, 0, 0, 0
    local shown = {}
    local list = {}

    -- 0. Schnellfilter (ab 0.12), Reiter der Bereiche (ab 0.14) und Abstand des Inhalts von oben
    local filterOn = self:UpdateFilterBar()
    local tabList = self:ZoneTabList()
    if not tabList then self.zoneTab = nil end
    if self.zoneTab ~= nil then
        local found = false
        for _, d in ipairs(tabList) do if d.key == self.zoneTab then found = true end end
        if not found then self.zoneTab = nil end
    end
    local panelTop = self.baseTopH + (filterOn and FILTER_H or 0)
    self.topH = panelTop + (tabList and TAB_H or 0)
    self.content:ClearAllPoints()
    self.content:SetPoint("TOPLEFT", PAD, -self.topH)
    sections = self:FilterSections(sections)
    sections = self:HideCatHeaders(sections)   -- ab 0.16
    local noTitles = self:CatTitlesHidden()   -- ab 0.17
    if noTitles then opts.hdrH, opts.secGap = 0, PACK_GAP end

    -- 1. Bloecke: Ueberschrift beschriften, Breite der Ueberschrift messen
    local blocks = {}
    self.secItems = {}
    local seen
    for _, sec in ipairs(sections) do
        local items = sec.items
        if sec.key then self.secItems[sec.key] = items end
        if #items == 0 and sec.dropSlot and sec.target ~= nil then
            di = di + 1
            local d = DropSlot(self, di)
            ns.EmptyLook(d, d.icon)   -- ab 0.13 wie die leeren Plaetze
            d.target, d.text = sec.target, sec.name or sec.title
            items = { d }
        end
        local n = #items
        if n > 0 or sec.keepEmpty then
            -- ohne Ueberschriften (ab 0.17) laesst sich nichts einklappen, der Abschnitt bleibt aber fuer sich
            local folded = sec.collapsed and sec.title ~= nil and not noTitles
            local wc = sec.key and widths[sec.key]
            local bl = { sec = sec, items = items, n = n, folded = folded, titled = sec.title ~= nil, key = sec.key,
                         width = ns.Num(wc) and wc or nil, headerW = 0, zone = sec.zone,
                         emptyBottom = sec.emptyBottom and #sec.items == 0 or nil }
            if sec.title and noTitles then
                if sec.key then
                    bl.entry = { key = sec.key, title = sec.name or sec.title }
                    list[#list + 1] = bl.entry
                end
            elseif sec.title then
                hi = hi + 1
                local h = Header(self, hi)
                -- Zeichen vor dem Namen zeigt, dass sich der Abschnitt einklappen laesst (ab 0.5)
                local label = sec.title
                if folded then label = label .. " (" .. #sec.items .. ")" end
                h.label:SetText(label)
                SetFold(h, sec.key ~= nil, folded)
                h.text, h.target, h.key, h.folded = sec.title, sec.target, sec.key, folded
                h:EnableMouse(sec.target ~= nil or sec.key ~= nil)
                h:SetAlpha((self.dragKey and self.dragKey == sec.key) and 0.4 or 1)
                bl.header = h
                bl.headerW = TextWidth(h) + (h.foldable and h.iconW or 0)
                -- Alles gesehen: kleiner Knopf hinter "Neu" (ab 0.12)
                if sec.key == "c:new" and not folded and not (ns.SavedActive and ns.SavedActive()) then
                    seen = h
                    bl.headerW = bl.headerW + 18
                end
                if sec.key then
                    bl.entry = { key = sec.key, title = sec.name or sec.title }
                    list[#list + 1] = bl.entry
                end
            end
            blocks[#blocks + 1] = bl
        end
    end
    self.lastSections = list

    -- 1b. Teile: lose Abschnitte, dann die Bereiche (ab 0.12)
    local segs = self:BuildSegments(blocks)
    self.zoneKeys = {}
    for _, s in ipairs(segs) do
        if s.zone or s.general then
            local keys = {}
            for _, i in ipairs(s.list) do if blocks[i].key then keys[#keys + 1] = blocks[i].key end end
            self.zoneKeys[s.zone and s.zone.id or 0] = keys
        end
    end

    -- 2. Zeilen planen, bei "Spaltenzahl automatisch" die Spaltenzahl mit der kleinsten Flaeche waehlen
    -- Ab 0.10 bleibt die Anordnung beim Umraeumen fest, ab 0.12 nur solange die Maus im Fenster ist (Standard).
    local mode = ns.HoldMode()
    local useHold = mode == "close" or (mode == "mouse" and self:MouseInside())
    -- ab 0.16.1: waehrend das Spiel sortiert, nicht festhalten (siehe Window:SortStarted)
    if self.noHoldUntil then
        local now = GetTime and GetTime() or 0
        if now < self.noHoldUntil then
            useHold = false
            self.noHoldUntil = math.max(self.noHoldUntil, now + 1)
        else
            self.noHoldUntil = nil
        end
    end
    local frozen = useHold and self.frozen or nil
    local sig = SegSig(segs)
    if frozen and (frozen.skey ~= self:SKey() or frozen.sig ~= sig or not frozen.segs) then frozen = nil end
    local cols, plans, heights
    if frozen then
        cols = frozen.cols
        opts.cols = cols
        plans, heights = HoldSegments(segs, blocks, frozen, opts)
        if plans then
            self.heldDirty = true
        else
            frozen = nil
            -- Luecken aus einem abgebrochenen Festhalten entfernen
            for _, bl in ipairs(blocks) do
                if type(bl.items) == "table" then
                    local clean = {}
                    for _, b in ipairs(bl.items) do if b then clean[#clean + 1] = b end end
                    bl.items, bl.n = clean, #clean
                end
            end
        end
    end
    if not frozen then
        cols, plans, heights = self:PlanFresh(segs, blocks, opts)
        if mode ~= "off" and f:IsShown() then
            local keep = self.frozen
            local fr = FreezeSegments(segs, blocks, plans, cols)
            fr.skey, fr.sig = self:SKey(), sig
            -- dieselbe Tabelle behalten, wenn es sie schon gibt (andere halten sie fest)
            if keep and keep.skey == fr.skey then
                wipe(keep)
                for k, v in pairs(fr) do keep[k] = v end
                self.frozen = keep
            else
                self.frozen = fr
            end
        else
            self.frozen = nil
        end
    end
    local height = Compose(segs, plans, heights)
    self.usedCols = cols
    local step = SLOT + GAP
    local full = cols * step - GAP

    -- Plan je Block
    local plan = {}
    for k, s in ipairs(segs) do
        if plans[k] and not s.folded then
            for j, i in ipairs(s.list) do plan[i] = plans[k][j] end
        end
    end
    for i, bl in ipairs(blocks) do
        if bl.entry then bl.entry.c = plan[i] and plan[i].c or nil end   -- Spalten fuer "Breite je Abschnitt" in Einstellen
    end

    -- 3. setzen
    local hiddenHeaders = {}
    for i, bl in ipairs(blocks) do
        local p = plan[i]
        if p then
            local top = p.y
            if bl.header then
                local h = bl.header
                h:ClearAllPoints()
                h:SetPoint("TOPLEFT", self.content, "TOPLEFT", p.x, -top)
                h:SetWidth(p.width)
                h:Show()
                top = top + HDR_H
            end
            for j, b in ipairs(bl.folded and {} or bl.items) do
                if b then
                    local row, col = math.floor((j - 1) / p.c), (j - 1) % p.c
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", self.content, "TOPLEFT", p.x + col * step, -(top + row * step))
                    b:Show()
                    shown[b] = true
                end
            end
        elseif bl.header then
            hiddenHeaders[bl.header] = true   -- Abschnitt in einem eingeklappten Bereich
        end
    end
    for h in pairs(hiddenHeaders) do h:Hide() end
    -- Bereich-Ueberschriften, Linien, Feld "+ Neuer Bereich"
    local field = self.newZoneField
    if field then field:Hide() end
    for _, s in ipairs(segs) do
        if s.divY then
            dvi = dvi + 1
            local d = Divider(self, dvi)
            d:ClearAllPoints()
            d:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -s.divY)
            d:SetWidth(full)
            d:Show()
        end
        if HasHeader(s) then
            zi = zi + 1
            local h = ZoneHeader(self, zi)
            local name = s.zone and s.zone.name or s.title
            -- zoneID: Bereich, 0 = Allgemein, nil = leere Kategorien (ohne Bedienung)
            h.zoneID = s.zone and s.zone.id or (s.general and 0) or nil
            h.key = s.general and "z:general" or (s.zone and s.key) or nil
            h.text, h.folded = name, s.folded
            local label = name
            if s.count and (s.folded or #s.list == 0) then label = label .. " (" .. s.count .. ")" end
            h.label:SetText(label)
            SetFold(h, not s.emptySeg, s.folded)
            h:SetAlpha((self.dragKey and self.dragKey == s.key) and 0.4 or 1)
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -s.y)
            h:SetWidth(full)
            h:Show()
        end
        if s.newZone then
            field = NewZoneField(self)
            field:ClearAllPoints()
            field:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -s.y - 3)
            field:SetWidth(full)
            field:Show()
        end
    end

    for i = hi + 1, #self.headers do self.headers[i]:Hide() end
    for i = zi + 1, #self.zoneHeaders do self.zoneHeaders[i]:Hide() end
    for i = dvi + 1, #self.dividers do self.dividers[i]:Hide() end
    for _, d in ipairs(self.dropSlots or {}) do
        if not shown[d] then d:Hide() end
    end
    for _, b in ipairs(allButtons or {}) do
        if not shown[b] then b:Hide() end
    end
    -- Knopf "Alles gesehen"
    if seen and seen:IsShown() then
        local sb = SeenButton(self)
        sb:ClearAllPoints()
        sb:SetPoint("LEFT", seen, "LEFT", TextWidth(seen), 0)
        sb:Show()
    elseif self.seenBtn then
        self.seenBtn:Hide()
    end
    local width = math.max(self.minW or MIN_W, PAD * 2 + full)
    local frameH = self.topH + math.max(height, SLOT) + FOOT_H + 6
    self.content:SetSize(full, math.max(1, height))
    if not ns.Locked(f) then f:SetSize(width, frameH) end
    self:LayoutZoneTabs(tabList, panelTop - 2, full)
    if self.inset then
        self.inset:ClearAllPoints()
        self.inset:SetPoint("TOPLEFT", f, "TOPLEFT", PAD - 6, -(panelTop - 6))
        self.inset:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(PAD - 6), FOOT_H - 2)
    end
    if self.OnLayout then self:OnLayout(width) end
    -- neuer Bereich: Ueberschrift gleich zum Umbenennen oeffnen
    if self.renameAfter then
        local id = self.renameAfter
        self.renameAfter = nil
        self:StartZoneRename(id)
    end
    return true
end

function Window:SetFooter(left, right)
    self.footLeft:SetText(left or "")
    self.footRight:SetText(right or "")
end

function Window:Show() if not self.frame:IsShown() then self.frame:Show() end end
function Window:Hide() if self.frame:IsShown() then self.frame:Hide() end end
function Window:IsShown() return self.frame:IsShown() end
function Window:Toggle() if self:IsShown() then self:Hide() else self:Show() end end

-- Geld als Text mit Muenzsymbolen
function ns.Money(copper)
    copper = tonumber(copper) or 0
    local f = rawget(_G, "GetMoneyString") or rawget(_G, "GetCoinTextureString")
    if f then
        local ok, s = pcall(f, copper, true)
        if ok and s then return s end
    end
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    return ("%dg %ds %dc"):format(g, s, c)
end

-- Suchfeld aller Fenster gleich halten und Plaetze neu einfaerben
function ns.OnSearch()
    for _, w in pairs(ns.windows) do
        if w.OnSearch then mod:Call("Suche", w.OnSearch, w) end
    end
end
