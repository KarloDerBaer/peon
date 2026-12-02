-- Peon_Bags - Setup.lua
-- Knopf "Einstellen" und Leiste neben dem Fenster (ab 0.5, Konzept Peon_Bags_Anordnung.md). Ab 0.7 mit zwei
-- Reitern (Konzept Peon_Bags_Layout.md):
--   Kategorien: oben die Anordnung (Klassisch, Nach Art, Individuell), darunter die automatischen Kategorien,
--               darunter die eigenen Bereiche, ganz unten eine Erklaerung.
--   Layout:     oben die Vorauswahl (Untereinander, Locker, Ausgewogen, Kompakt, Individuell), darunter die
--               einzelnen Einstellungen zum Platzsparen, die Spalten und die Breite je Abschnitt.
-- Die Leiste ist so hoch wie das Fenster und rollt, wenn die Listen laenger sind.
-- Ab 0.18 (Konzept Peon_Bags_Einstellen.md, E1): vier Reiter als Taskleiste (Kategorien, Bereiche, Layout,
-- Aussehen), im Peon-Design Metallrahmen und Hintergrund wie das Hauptfenster, Knopf "Einstellen" als Zahnrad
-- neben der Suche. Was hier einstellbar ist, steht nicht mehr auf der Optionsseite.
-- Je Fenster: Anordnung, angehakte Kategorien und Bereiche, Layout. Gemeinsam: Reihenfolge der Kategorien, Bereiche.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod
if not mod or not ns.Window then return end

local Window = ns.Window
local Refresh   -- weiter unten, der Reiter Layout braucht sie schon beim Aufklappen
local WIDTH, INNER, ROW = 270, 222, 22
local LAYOUTS = { { "classic", L.LAYOUT_CLASSIC }, { "type", L.LAYOUT_TYPE }, { "custom", L.LAYOUT_CUSTOM } }
local EMPTY = { { "hint", L.EMPTY_HINT }, { "slot", L.EMPTY_SLOT }, { "drag", L.EMPTY_DRAG } }
local TABS = { { "cats", L.TAB_CATS, L.TAB_CATS_TIP }, { "zones", L.TAB_ZONES, L.TAB_ZONES_TIP },
               { "layout", L.TAB_LAYOUT, L.TAB_LAYOUT_TIP }, { "look", L.TAB_LOOK, L.TAB_LOOK_TIP } }
local TAB_KEYS = { cats = true, zones = true, layout = true, look = true }
local MIN_COLS, MAX_COLS = 6, 24
local TAB_TOP, CONTENT_TOP = 28, 58   -- ab 0.18: Taskleiste unter dem Titel, Inhalt darunter
local FOOT_H = 34                     -- ab 0.20: feste Leiste unten mit Profil und Zahnrad

local function Tip(f, title, text)
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        if text then GameTooltip:AddLine(text, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function SetEnabled(b, on)
    if on then b:Enable() else b:Disable() end
end

-- kleiner Pfeil (hoch/runter) zum Verschieben
local function Arrow(parent, dir, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(16, 16)
    local base = "Interface\\ChatFrame\\UI-ChatIcon-Scroll" .. dir
    b:SetNormalTexture(base .. "-Up")
    b:SetPushedTexture(base .. "-Down")
    b:SetDisabledTexture(base .. "-Disabled")
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    b:SetScript("OnClick", function(self) mod:Call("Einstellen", onClick, self:GetParent()) end)
    Tip(b, dir == "Up" and L.SETUP_UP or L.SETUP_DOWN)
    return b
end

local function Check(parent, onClick)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(22, 22)
    c:SetPoint("LEFT", 0, 0)
    c:SetScript("OnClick", function(self) mod:Call("Einstellen", onClick, self:GetParent(), self:GetChecked() and true or false) end)
    return c
end

local function Text(parent, font)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    t:SetJustifyH("LEFT")
    return t
end

-- Ueberschrift eines Abschnitts: gold mit feiner Linie darunter (ab 0.18)
local function Heading(parent, text, tip)
    local t = Text(parent, "GameFontNormal")
    t:SetText(text)
    -- ab 0.20: Erklaerung als Tooltip ueber der Ueberschrift statt als langer Text im Fenster
    if tip then
        local hit = CreateFrame("Frame", nil, parent)
        hit:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 2)
        hit:SetSize(INNER, 18)
        hit:EnableMouse(true)
        Tip(hit, text, tip)
        t.hit = hit
    end
    local UI = rawget(Peon, "UI")
    local line
    if type(UI) == "table" and type(UI.Divider) == "function" then
        local ok, d = pcall(UI.Divider, parent, INNER)
        if ok then line = d end
    end
    if not line then
        line = parent:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(1, 0.82, 0, 0.25)
        line:SetSize(INNER, 1)
    end
    line:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3)
    t.line = line
    return t
end

-- Zeile mit Haken und Beschriftung (Reiter Layout)
local function CheckRow(parent, label, tip, onClick)
    local r = CreateFrame("Frame", nil, parent)
    r:SetSize(INNER, ROW)
    r.check = Check(r, function(_, on) onClick(on) end)
    r.label = Text(r, "GameFontNormalSmall")
    r.label:SetPoint("LEFT", r.check, "RIGHT", 2, 0)
    r.label:SetWidth(INNER - 26)
    r.label:SetText(label)
    Tip(r.check, label, tip)
    return r
end

-- Zeile mit Zahl: Beschriftung, "-", Wert, "+". get() liefert den Wert (nil = automatisch), step(delta) aendert,
-- reset() setzt auf automatisch (Klick auf den Wert, nur wenn reset angegeben)
local function NumberRow(parent, labelWidth)
    local r = CreateFrame("Frame", nil, parent)
    r:SetSize(INNER, ROW)
    r.label = Text(r)
    r.label:SetPoint("LEFT", 2, 0)
    r.label:SetWidth(labelWidth)
    r.plus = ns.SmallButton(r, "+", 22, nil, function(self) local row = self:GetParent() if row.step then row.step(1) end end)
    r.plus:SetPoint("RIGHT", 0, 0)
    r.value = CreateFrame("Button", nil, r)
    r.value:SetSize(36, ROW)
    r.value:SetPoint("RIGHT", r.plus, "LEFT", -2, 0)
    r.value.text = Text(r.value, "GameFontHighlightSmall")
    r.value.text:SetAllPoints()
    r.value.text:SetJustifyH("CENTER")
    r.value:SetScript("OnClick", function(self) local row = self:GetParent() if row.reset then mod:Call("Einstellen", row.reset) end end)
    r.minus = ns.SmallButton(r, "-", 22, nil, function(self) local row = self:GetParent() if row.step then row.step(-1) end end)
    r.minus:SetPoint("RIGHT", r.value, "LEFT", -2, 0)
    return r
end

-- Einstellung fuer alle Fenster aendern (Reiter Aussehen)
local function SetGlobal(key, value)
    mod.db[key] = value
    mod:Fire("CHANGED", key)
    if mod.page and mod.page.Refresh then pcall(mod.page.Refresh, mod.page) end
end

-- Auswahlliste: neue Menue-API, sonst ein Knopf, der die Werte der Reihe nach durchgeht.
-- items = { { wert, text }, ... }, get() / set(wert). dd:Update() zeigt den aktuellen Wert.
local function Choice(c, items, get, set, tip)
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, c, "WowStyle1DropdownTemplate")
    if ok and dd and dd.SetupMenu then
        dd:SetWidth(INNER)
        dd:SetupMenu(function(_, root)
            for _, it in ipairs(type(items) == "function" and items() or items) do
                root:CreateRadio(it[2], function() return get() == it[1] end, function() mod:Call("Einstellen", set, it[1]) end)
            end
        end)
        dd.Update = function(self)
            self.current = get()
            if self.GenerateMenu then pcall(self.GenerateMenu, self) end
        end
    else
        dd = ns.SmallButton(c, "", INNER, tip, function()
            local list = type(items) == "function" and items() or items
            local cur, nextKey = get(), list[1][1]
            for i, it in ipairs(list) do if it[1] == cur then nextKey = list[i % #list + 1][1] end end
            mod:Call("Einstellen", set, nextKey)
        end)
        dd.Update = function(self)
            local cur = get()
            self.current = cur
            for _, it in ipairs(type(items) == "function" and items() or items) do if it[1] == cur then self:SetText(it[2]) end end
        end
    end
    dd.Choose = set
    return dd
end

-- Tooltip mit wechselndem Text (ab 0.19): text() liefert die Zeile darunter. Haengt sich an, statt zu ersetzen,
-- damit die Auswahllisten ihr eigenes Hervorheben behalten.
local function TipFn(f, title, text)
    local function On(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        local t = text()
        if t and t ~= "" then GameTooltip:AddLine(t, nil, nil, nil, true) end
        GameTooltip:Show()
    end
    local function Off() GameTooltip:Hide() end
    if f.HookScript then f:HookScript("OnEnter", On); f:HookScript("OnLeave", Off)
    else f:SetScript("OnEnter", On); f:SetScript("OnLeave", Off) end
end

-- Zeile zum Auf- und Zuklappen wie "Feinheiten" (ab 0.19): Zeichen, goldene Schrift, feine Linie darunter
local function FoldRow(parent, text, tip, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(INNER, 20)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(14, 14)
    b.icon:SetPoint("LEFT", 0, 0)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.label:SetPoint("LEFT", b.icon, "RIGHT", 4, 0)
    b.label:SetText(text)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetColorTexture(1, 0.82, 0, 0.25)
    b.line:SetSize(INNER, 1)
    b.line:SetPoint("BOTTOMLEFT", 0, 0)
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    b:SetScript("OnClick", function() mod:Call("Einstellen", onClick) end)
    Tip(b, text, tip)
    function b:SetOpen(open)
        self.open = open and true or false
        self.icon:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
    end
    b:SetOpen(false)
    return b
end

---------------------------------------------------------------------------
-- Zeilen (werden wiederverwendet)
---------------------------------------------------------------------------
-- Knoepfe einer Zeile erst zeigen, wenn die Maus ueber der Zeile ist (ab 0.20, Konzept Peon_Bags_Einstellen.md E3)
local function HoverButtons(r, list)
    r:EnableMouse(true)
    r.hoverBtns = list
    local function Over() return type(r.IsMouseOver) == "function" and r:IsMouseOver() or false end
    local function Set(on) for _, b in ipairs(list) do b:SetShown(on) end end
    local function Hook(f, ev, fn) if f.HookScript then f:HookScript(ev, fn) else f:SetScript(ev, fn) end end
    Hook(r, "OnEnter", function() Set(true) end)
    Hook(r, "OnLeave", function() if not Over() then Set(false) end end)
    for _, b in ipairs(list) do Hook(b, "OnLeave", function() if not Over() then Set(false) end end) end
    Set(false)
end
-- Rechtsklick auf eine Zeile: in einen Bereich legen (ab 0.12)
local function ZoneMenuOnRow(r, keyOf)
    r:EnableMouse(true)
    r:SetScript("OnMouseUp", function(self, button)
        if button ~= "RightButton" or not ns.ShowMenu then return end
        local key = keyOf(self)
        if not key then return end
        local items = { { title = L.ZONE_MOVE_TO } }
        items[#items + 1] = { text = L.ZONE_NONE, radio = function() return ns.ZoneOf(key) == nil end, fn = function() ns.SetZone(key, nil) end }
        for _, z in ipairs(ns.Zones()) do
            local id = z.id
            items[#items + 1] = { text = z.name, radio = function() return ns.ZoneOf(key) == id end, fn = function() ns.SetZone(key, id) end }
        end
        items[#items + 1] = { divider = true }
        items[#items + 1] = { text = L.ZONE_NEW_WITH, fn = function() ns.NewZoneWith(w, key) end }
        ns.ShowMenu(self, items)
    end)
end

-- Name eines Bereichs als grauer Zusatz hinter einer Kategorie
local function ZoneSuffix(key)
    local id = ns.ZoneOf and ns.ZoneOf(key)
    local z = id and ns.ZoneByID(id)
    return z and ("  |cff888888" .. z.name .. "|r") or ""
end

local function CatRow(w, i)
    local p = w.setup
    local r = p.catRows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, p.content)
    r:SetSize(INNER, ROW)
    r.check = Check(r, function(row, on)
        w:Table("CatsOff")[row.cat] = (not on) or nil
        mod:Fire("CHANGED", w.key .. "CatsOff")
    end)
    ZoneMenuOnRow(r, function(row) return row.cat and ("c:" .. row.cat) end)
    r.label = Text(r)
    r.label:SetPoint("LEFT", r.check, "RIGHT", 2, 0)
    r.down = Arrow(r, "Down", function(row) ns.MoveCat(row.cat, 1) end)
    r.down:SetPoint("RIGHT", 0, 0)
    r.up = Arrow(r, "Up", function(row) ns.MoveCat(row.cat, -1) end)
    r.up:SetPoint("RIGHT", r.down, "LEFT", -2, 0)
    HoverButtons(r, { r.up, r.down })
    p.catRows[i] = r
    return r
end

local function GroupRow(w, i)
    local p = w.setup
    local r = p.grpRows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, p.content)
    r:SetSize(INNER, ROW)
    r.check = Check(r, function(row, on)
        w:Table("GroupsOff")[row.id] = (not on) or nil
        mod:Fire("CHANGED", w.key .. "GroupsOff")
    end)
    ZoneMenuOnRow(r, function(row) return row.id and ("g" .. row.id) end)
    -- Name: Klick benennt um
    r.name = CreateFrame("Button", nil, r)
    r.name:SetSize(INNER - 22 - 2 - 30 - 36 - 22, ROW)
    r.name:SetPoint("LEFT", r.check, "RIGHT", 2, 0)
    r.name.text = Text(r.name)
    r.name.text:SetAllPoints()
    r.name:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    r.name:SetScript("OnClick", function(self)
        local row = self:GetParent()
        mod:Call("Einstellen", StaticPopup_Show, "PEON_BAGS_GROUP_RENAME", nil, nil, row.id)
    end)
    Tip(r.name, L.SETUP_RENAME, L.SETUP_RENAME_TIP)
    r.del = ns.SmallButton(r, "X", 20, L.SETUP_DELETE_TIP, function(self) ns.AskDeleteGroup(self:GetParent().id) end)
    r.del:SetPoint("RIGHT", 0, 0)
    r.down = Arrow(r, "Down", function(row) ns.MoveGroup(row.id, 1) end)
    r.down:SetPoint("RIGHT", r.del, "LEFT", -2, 0)
    r.up = Arrow(r, "Up", function(row) ns.MoveGroup(row.id, -1) end)
    r.up:SetPoint("RIGHT", r.down, "LEFT", -2, 0)
    r.count = Text(r)
    r.count:SetJustifyH("RIGHT")
    r.count:SetWidth(28)
    r.count:SetPoint("RIGHT", r.up, "LEFT", -2, 0)
    HoverButtons(r, { r.up, r.down, r.del })
    p.grpRows[i] = r
    return r
end

-- Bereich (ab 0.12): Haken je Fenster, Name (Klick benennt um), Zahl der Kategorien, Pfeile, X loest auf
local function ZoneRow(w, i)
    local p = w.setup
    local r = p.zoneRows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, p.zcontent)
    r:SetSize(INNER, ROW)
    r.check = Check(r, function(row, on)
        w:Table("ZonesOff")[row.id] = (not on) or nil
        mod:Fire("CHANGED", w.key .. "ZonesOff")
    end)
    r.name = CreateFrame("Button", nil, r)
    r.name:SetSize(INNER - 22 - 2 - 30 - 36 - 22, ROW)
    r.name:SetPoint("LEFT", r.check, "RIGHT", 2, 0)
    r.name.text = Text(r.name)
    r.name.text:SetAllPoints()
    r.name:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    r.name:SetScript("OnClick", function(self)
        mod:Call("Einstellen", StaticPopup_Show, "PEON_BAGS_ZONE_RENAME", nil, nil, self:GetParent().id)
    end)
    Tip(r.name, L.ZONE_RENAME, L.ZONE_RENAME_TIP)
    r.del = ns.SmallButton(r, "X", 20, L.ZONE_DISSOLVE_TIP, function(self) ns.DissolveZone(self:GetParent().id) end)
    r.del:SetPoint("RIGHT", 0, 0)
    r.down = Arrow(r, "Down", function(row) ns.MoveZone(row.id, 1) end)
    r.down:SetPoint("RIGHT", r.del, "LEFT", -2, 0)
    r.up = Arrow(r, "Up", function(row) ns.MoveZone(row.id, -1) end)
    r.up:SetPoint("RIGHT", r.down, "LEFT", -2, 0)
    r.count = Text(r)
    r.count:SetJustifyH("RIGHT")
    r.count:SetWidth(28)
    r.count:SetPoint("RIGHT", r.up, "LEFT", -2, 0)
    HoverButtons(r, { r.up, r.down, r.del })
    p.zoneRows[i] = r
    return r
end

-- Breite je Abschnitt (Reiter Layout): Name, "-", Spalten oder "auto", "+"
local function WidthRow(w, i)
    local p = w.setup
    local r = p.widthRows[i]
    if r then return r end
    r = NumberRow(p.lcontent, INNER - 90)
    r.step = function(delta)
        local t = w:Table("Widths")
        local cur = t[r.secKey] or r.auto or 1
        t[r.secKey] = math.max(1, math.min(MAX_COLS, cur + delta))
        mod:Fire("CHANGED", w.key .. "Widths")
    end
    r.reset = function()
        w:Table("Widths")[r.secKey] = nil
        mod:Fire("CHANGED", w.key .. "Widths")
    end
    Tip(r.value, L.WIDTH_VALUE, L.WIDTH_VALUE_TIP)
    p.widthRows[i] = r
    return r
end

---------------------------------------------------------------------------
-- Inhalt aufbauen
---------------------------------------------------------------------------
local function Place(parent, region, y, height)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
    return y - height
end

local function PresetLabel(key)
    return L["PRESET_" .. key:upper()] or key
end

-- Reiter Kategorien (ab 0.20, E3): Anordnung als Auswahlliste, bei Klassisch nur ein kurzer Satz, eigene Kategorien
-- nur bei Individuell. Profil und Zahnrad zu den Optionen stehen in der festen Leiste unten.
local function RefreshCats(w)
    local p = w.setup
    local c = p.content
    local layout = w:Layout()
    p.layoutDD:Update()
    local y = Place(c, p.layoutLbl, 0, 16)
    y = Place(c, p.layoutDD, y, 30)
    p.modeText:SetText(L["MODE_" .. layout:upper()] or "")
    y = Place(c, p.modeText, y, (p.modeText:GetStringHeight() or 12) + 10)

    -- automatische Kategorien: bei Klassisch ausgeblendet
    local catsOn = layout ~= "classic"
    p.catHdr:SetShown(catsOn)
    p.catHdr.line:SetShown(catsOn)
    if p.catHdr.hit then p.catHdr.hit:SetShown(catsOn) end
    local off, order = w:Table("CatsOff"), ns.CatOrder()
    if catsOn then y = Place(c, p.catHdr, y, 20) end
    for i, cat in ipairs(order) do
        local r = CatRow(w, i)
        r.cat = cat
        r.check:SetChecked(not off[cat])
        r.label:SetText((ns.CAT_TITLE[cat] or cat) .. ZoneSuffix("c:" .. cat))
        SetEnabled(r.check, catsOn)
        SetEnabled(r.up, catsOn and i > 1)
        SetEnabled(r.down, catsOn and i < #order)
        r:SetShown(catsOn)
        if catsOn then y = Place(c, r, y, ROW) end
    end
    for i = #order + 1, #p.catRows do p.catRows[i]:Hide() end
    if catsOn then y = y - 10 end

    -- eigene Kategorien: nur bei Individuell, bei Nach Art ein kurzer Hinweis
    if w.useGroups then
        local grpOn = layout == "custom"
        p.grpHdr:SetShown(grpOn)
        p.grpHdr.line:SetShown(grpOn)
        if p.grpHdr.hit then p.grpHdr.hit:SetShown(grpOn) end
        if grpOn then y = Place(c, p.grpHdr, y, 20) end
        local goff, groups = w:Table("GroupsOff"), ns.Groups()
        for i, g in ipairs(groups) do
            local r = GroupRow(w, i)
            r.id = g.id
            r.check:SetChecked(not goff[g.id])
            r.name.text:SetText(g.name .. ZoneSuffix("g" .. g.id))
            r.count:SetText(ns.CountGroup(g.id))
            SetEnabled(r.check, grpOn)
            SetEnabled(r.name, grpOn)
            SetEnabled(r.del, grpOn)
            SetEnabled(r.up, grpOn and i > 1)
            SetEnabled(r.down, grpOn and i < #groups)
            r:SetShown(grpOn)
            if grpOn then y = Place(c, r, y, ROW) end
        end
        for i = #groups + 1, #p.grpRows do p.grpRows[i]:Hide() end
        p.emptyGroups:SetShown(grpOn and #groups == 0)
        if grpOn and #groups == 0 then y = Place(c, p.emptyGroups, y, 18) end
        SetEnabled(p.newBtn, grpOn)
        p.newBtn:SetShown(grpOn)
        if grpOn then y = Place(c, p.newBtn, y - 4, 30) end
        p.groupsHint:SetShown(layout == "type")
        if layout == "type" then y = Place(c, p.groupsHint, y, (p.groupsHint:GetStringHeight() or 12) + 6) end
    end
    c:SetHeight(math.max(1, -y))
end

-- Reiter Bereiche (ab 0.18 eigener Reiter, vorher unten im Reiter Kategorien)
local function RefreshZones(w)
    local p = w.setup
    local c = p.zcontent
    local layout = w:Layout()
    local y = 0
    -- Bereiche (ab 0.12): mit Nach Art und Individuell, ab 0.20 bei Klassisch nur ein kurzer Satz
    local zonesOn = layout ~= "classic"
    p.zoneHdr:SetShown(zonesOn)
    p.zoneHdr.line:SetShown(zonesOn)
    if p.zoneHdr.hit then p.zoneHdr.hit:SetShown(zonesOn) end
    if zonesOn then y = Place(c, p.zoneHdr, y, 20) end
    local zoff, zones = w:Table("ZonesOff"), ns.Zones()
    for i, z in ipairs(zones) do
        local r = ZoneRow(w, i)
        r.id = z.id
        r.check:SetChecked(not zoff[z.id])
        r.name.text:SetText(z.name)
        r.count:SetText(ns.CountZone(z.id))
        SetEnabled(r.check, zonesOn)
        SetEnabled(r.name, zonesOn)
        SetEnabled(r.del, zonesOn)
        SetEnabled(r.up, zonesOn and i > 1)
        SetEnabled(r.down, zonesOn and i < #zones)
        r:SetShown(zonesOn)
        if zonesOn then y = Place(c, r, y, ROW) end
    end
    for i = #zones + 1, #p.zoneRows do p.zoneRows[i]:Hide() end
    p.zoneEmpty:SetShown(zonesOn and #zones == 0)
    if zonesOn and #zones == 0 then y = Place(c, p.zoneEmpty, y, (p.zoneEmpty:GetStringHeight() or 12) + 6) end
    SetEnabled(p.zoneNewBtn, zonesOn)
    SetEnabled(p.zoneTplBtn, zonesOn)
    p.zoneNewBtn:SetShown(zonesOn)
    p.zoneTplBtn:SetShown(zonesOn)
    p.zoneTplBtn:ClearAllPoints()
    p.zoneTplBtn:SetPoint("LEFT", p.zoneNewBtn, "RIGHT", 4, 0)
    if zonesOn then y = Place(c, p.zoneNewBtn, y - 4, 30) end
    p.zoneHint:SetShown(not zonesOn)
    if not zonesOn then y = Place(c, p.zoneHint, y, (p.zoneHint:GetStringHeight() or 12) + 6) end
    c:SetHeight(math.max(1, -y))
end

-- feste Leiste unten (ab 0.20): Profil links, Zahnrad zu den Optionen rechts
local function RefreshFooter(w)
    local p = w.setup
    local has = ns.ProfilesAvailable and ns.ProfilesAvailable()
    p.profileBtn:SetShown(has and true or false)
    if has then p.profileBtn:SetText(ns.ProfileLabel()) end
end

-- Reiter Aussehen (ab 0.18): gilt fuer alle Fenster, vorher nur auf der Optionsseite
local function RefreshLook(w)
    local p = w.setup
    local c = p.lookContent
    local y = 0
    for _, e in ipairs(p.lookRows) do
        if e.dd then
            y = Place(c, e.lbl, y, 16)
            e.dd:Update()
            y = Place(c, e.dd, y, 32)
        elseif e.num then
            local v = tonumber(mod.db.transparency) or 0
            e.num.value.text:SetText(v .. " %")
            SetEnabled(e.num.minus, v > 0)
            SetEnabled(e.num.plus, v < 90)
            y = Place(c, e.num, y, ROW + 8)
        else
            e.row.check:SetChecked(mod.db[e.key] and true or false)
            y = Place(c, e.row, y, ROW)
        end
    end
    y = Place(c, p.lookHint, y - 6, (p.lookHint:GetStringHeight() or 12) + 6)
    c:SetHeight(math.max(1, -y))
end

-- Reiter Layout (ab 0.19, Konzept Peon_Bags_Einstellen.md E2): oben das Haeufige (Vorauswahl, Spalten, Anzeige),
-- darunter eingeklappt die "Feinheiten". Was gerade nicht wirkt, wird ausgeblendet statt ausgegraut.
local function RefreshLayout(w)
    local p = w.setup
    local c = p.lcontent
    local preset = ns.CurrentPreset(w.key)
    if p.preset.Update then p.preset:Update(preset) end
    local y = Place(c, p.presetLbl, 0, 16)
    y = Place(c, p.preset, y, 30)
    -- Erklaerung der Vorauswahl im Tooltip, im Fenster nur der Hinweis zu Individuell
    local custom = preset == "custom"
    p.presetText:SetText(custom and L.PRESET_CUSTOM_SHORT or "")
    p.presetText:SetShown(custom)
    if custom then y = Place(c, p.presetText, y, (p.presetText:GetStringHeight() or 12) + 6) end
    y = y - 6

    -- Spalten
    y = Place(c, p.colsHdr, y, 20)
    local cols = w:Cols()
    p.colsRow.value.text:SetText(cols)
    SetEnabled(p.colsRow.minus, cols > MIN_COLS)
    SetEnabled(p.colsRow.plus, cols < MAX_COLS)
    y = Place(c, p.colsRow, y, ROW + 2)
    local auto = w:Setting("AutoCols") and true or false
    p.autoRow.check:SetChecked(auto)
    p.autoRow.label:SetText(auto and w.usedCols and w.usedCols ~= cols and L.AUTOCOLS_NOW:format(w.usedCols) or L.AUTOCOLS)
    y = Place(c, p.autoRow, y, ROW)
    y = y - 8

    -- Anzeige: Ueberschriften (ab 0.17, nur wenn das Fenster die Kategorien getrennt zeigt), zusammenfassen, freie Plaetze
    y = Place(c, p.showHdr, y, 20)
    if p.titlesRow then
        local can = w:Layout() ~= "classic" and w:Setting("ShowCats") ~= false
        p.titlesRow:SetShown(can)
        p.titlesRow.check:SetChecked(w:Setting("CatTitles") ~= false)
        if can then y = Place(c, p.titlesRow, y, ROW) end
    end
    p.mergeRow.check:SetChecked(w:Setting("Merge") and true or false)   -- ab 0.12
    y = Place(c, p.mergeRow, y, ROW)
    p.freeRow.check:SetChecked(w:Setting("FreeStack") and true or false)
    y = Place(c, p.freeRow, y, ROW)
    -- Reagenzientasche (ab 0.21): nur im Taschenfenster und nur, wenn es eine gibt
    if p.reagentRow then
        local has = ns.ReagentBagID() ~= nil
        p.reagentRow:SetShown(has)
        p.reagentRow.check:SetChecked(w:Setting("ReagentOwn") and true or false)
        if has then y = Place(c, p.reagentRow, y, ROW) end
    end
    y = y - 10

    -- Feinheiten (eingeklappt)
    local fine = mod.db.setupFine and true or false
    p.fineBtn:SetOpen(fine)
    y = Place(c, p.fineBtn, y, 24)
    local pack = w:Setting("Pack") ~= false
    local balance = w:Setting("Balance") and true or false
    p.packRow.check:SetChecked(pack)
    p.balanceRow.check:SetChecked(balance)
    p.stackRow.check:SetChecked(w:Setting("Stack") and true or false)
    p.fillRow.check:SetChecked(w:Setting("Fill") and true or false)
    p.narrowRow.check:SetChecked(w:Setting("Narrow") and true or false)
    -- ab 0.11: Zeilen ausgleichen ersetzt Luecken fuellen und schmaler, Stapeln geht nur damit
    local rows = { { p.packRow, true }, { p.balanceRow, pack }, { p.stackRow, pack and balance },
                   { p.fillRow, pack and not balance }, { p.narrowRow, pack and not balance } }
    p.arrHdr:SetShown(fine)
    p.arrHdr.line:SetShown(fine)
    if fine then y = Place(c, p.arrHdr, y - 4, 20) end
    for _, e in ipairs(rows) do
        local r, on = e[1], fine and e[2]
        r:SetShown(on)
        if on then y = Place(c, r, y, ROW) end
    end
    if p.emptyDD then
        p.emptyLbl:SetShown(fine)
        p.emptyDD:SetShown(fine)
        if fine then
            y = Place(c, p.emptyLbl, y - 4, 16)
            p.emptyDD:Update()
            y = Place(c, p.emptyDD, y, 32)
        end
    end

    -- Breite je Abschnitt (nur Abschnitte mit Ueberschrift, die das Fenster gerade zeigt)
    p.widthHdr:SetShown(fine)
    p.widthHdr.line:SetShown(fine)
    p.widthHint:SetShown(fine)
    local list = fine and w.lastSections or {}
    if fine then y = Place(c, p.widthHdr, y - 4, 20) end
    local widths = w:Table("Widths")
    for i, s in ipairs(list) do
        local r = WidthRow(w, i)
        r.secKey, r.auto = s.key, s.c
        r.label:SetText(s.title)
        local v = widths[s.key]
        r.value.text:SetText(v and tostring(v) or L.WIDTH_AUTO)
        SetEnabled(r.minus, (v or s.c or 2) > 1)
        SetEnabled(r.plus, (v or s.c or 0) < MAX_COLS)
        r:Show()
        y = Place(c, r, y, ROW)
    end
    for i = #list + 1, #p.widthRows do p.widthRows[i]:Hide() end
    p.widthEmpty:SetShown(fine and #list == 0)
    if fine then
        if #list == 0 then y = Place(c, p.widthEmpty, y, 18) end
        y = Place(c, p.widthHint, y - 4, (p.widthHint:GetStringHeight() or 12) + 12)
    end
    c:SetHeight(math.max(1, -y))
end

local function ShowTab(w, key)
    local p = w.setup
    p.tab = key
    p.catsScroll:SetShown(key == "cats")
    p.zonesScroll:SetShown(key == "zones")
    p.layoutScroll:SetShown(key == "layout")
    p.lookScroll:SetShown(key == "look")
    if p.tabs then
        if p.tabs.Select and p.tabs.selected ~= key then
            p.tabs.selecting = true
            p.tabs:Select(key)
            p.tabs.selecting = nil
        end
        for _, t in ipairs(p.tabs) do if t.peonFallback then ns.SetButtonOn(t, t.key == key) end end
    end
end

function Refresh(w)
    local p = w.setup
    if not p or not mod.db then return end
    RefreshCats(w)
    RefreshZones(w)
    RefreshFooter(w)
    RefreshLayout(w)
    RefreshLook(w)
    -- Bildlaufleiste nur, wenn der Inhalt nicht passt (ab 0.18)
    for _, sc in ipairs({ p.catsScroll, p.zonesScroll, p.layoutScroll, p.lookScroll }) do
        local bar = rawget(sc, "ScrollBar")
        local ch, sh = sc.child and sc.child:GetHeight(), sc:GetHeight()
        if type(bar) == "table" and bar.SetShown and ns.Num(ch) and ns.Num(sh) and sh > 0 then
            local need = ch > sh + 1
            bar:SetShown(need)
            if not need and sc.SetVerticalScroll then pcall(sc.SetVerticalScroll, sc, 0) end
        end
    end
    if p.ApplyLook then p.ApplyLook() end
end
ns.RefreshSetup = Refresh

-- Profil gewechselt (Extras.lua): offene Fenster "Einstellen" neu zeigen (ab 0.18, vorher die Optionsseite)
ns.OnProfileChanged = function()
    for _, w in pairs(ns.windows or {}) do
        if w.setup and w.setup:IsShown() then Refresh(w) end
    end
end

-- Neben das Fenster legen: rechts, oder links, wenn rechts kein Platz ist
local function Anchor(w)
    local p, f = w.setup, w.frame
    if not p then return end
    local right, scale = f:GetRight(), f:GetEffectiveScale()
    local screen = UIParent:GetRight()
    local uiScale = UIParent:GetEffectiveScale()
    local left = false
    if ns.Num(right) and ns.Num(screen) and ns.Num(scale) and ns.Num(uiScale) then
        left = (right + WIDTH) * scale > screen * uiScale
    end
    p:ClearAllPoints()
    if left then
        p:SetPoint("TOPRIGHT", f, "TOPLEFT", 0, 0)
        p:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", 0, 0)
    else
        p:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, 0)
        p:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", 0, 0)
    end
    p.onLeft = left
end

local function Scroll(p, top)
    local scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, top)
    scroll:SetPoint("BOTTOMRIGHT", -32, FOOT_H + 4)
    local c = CreateFrame("Frame", nil, scroll)
    c:SetSize(INNER, 1)
    scroll:SetScrollChild(c)
    scroll.child = c
    return scroll, c
end

-- Reiter oben (ab 0.18): Taskleiste wie die Reiter der Bereiche im Hauptfenster, in beiden Designs
local function BuildTabs(w, p)
    local function OnSelect(key)
        if p.tabs and p.tabs.selecting then return end
        mod.db.setupTab = key
        mod:Call("Einstellen", ShowTab, w, key)
    end
    local tabs = ns.TaskTabs(p, TABS, OnSelect)
    tabs.band:SetPoint("TOPLEFT", p, "TOPLEFT", 8, -TAB_TOP)
    tabs.band:SetPoint("TOPRIGHT", p, "TOPRIGHT", -8, -TAB_TOP)
    tabs.Layout()
    p.tabs = tabs
end

-- Auswahlliste der Vorauswahl: neue Menue-API, sonst ein Knopf, der die Vorauswahlen der Reihe nach durchgeht
local function BuildPreset(w, c)
    local function Choose(key) mod:Call("Einstellen", ns.ApplyPreset, w.key, key) end
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, c, "WowStyle1DropdownTemplate")
    if ok and dd and dd.SetupMenu then
        dd:SetWidth(INNER)
        dd:SetupMenu(function(_, root)
            for _, pr in ipairs(ns.PRESETS) do
                root:CreateRadio(PresetLabel(pr.key), function() return ns.CurrentPreset(w.key) == pr.key end,
                    function() Choose(pr.key) end)
            end
            -- Individuell: zeigt nur an, dass einzelne Einstellungen abweichen
            root:CreateRadio(PresetLabel("custom"), function() return ns.CurrentPreset(w.key) == "custom" end, function() end)
        end)
        dd.Update = function(self, key)
            self.current = key
            if self.GenerateMenu then pcall(self.GenerateMenu, self) end
        end
    else
        dd = ns.SmallButton(c, "", INNER, L.PRESET_TIP, function()
            local cur, list = ns.CurrentPreset(w.key), ns.PRESETS
            local nextKey = list[1].key
            for i, pr in ipairs(list) do
                if pr.key == cur then nextKey = list[i % #list + 1].key end
            end
            Choose(nextKey)
        end)
        dd.Update = function(self, key) self.current = key; self:SetText(PresetLabel(key)) end
    end
    dd.Choose = Choose
    return dd
end

local function BuildLayoutTab(w, p)
    local c = p.lcontent
    p.presetLbl = Text(c, "GameFontNormal")
    p.presetLbl:SetText(L.PRESET)
    p.preset = BuildPreset(w, c)
    TipFn(p.preset, L.PRESET, function() return L["PRESET_DESC_" .. ns.CurrentPreset(w.key):upper()] or "" end)
    p.presetText = Text(c)
    p.presetText:SetWidth(INNER)
    p.presetText:SetTextColor(0.8, 0.8, 0.8)

    p.colsHdr = Heading(c, L.COLS)
    p.colsRow = NumberRow(c, INNER - 90)
    p.colsRow.label:SetText(L.COLS_MAX)
    p.colsRow.step = function(delta)
        w:Set("Cols", math.max(MIN_COLS, math.min(MAX_COLS, w:Cols() + delta)))
    end
    p.autoRow = CheckRow(c, L.AUTOCOLS, L.AUTOCOLS_TIP, function(on) w:Set("AutoCols", on) end)

    p.showHdr = Heading(c, L.HDR_SHOW)
    if w.useGroups then   -- ab 0.17
        p.titlesRow = CheckRow(c, L.CAT_TITLES, L.CAT_TITLES_TIP, function(on) w:Set("CatTitles", on) end)
    end
    p.mergeRow = CheckRow(c, L.MERGE, L.MERGE_TIP, function(on) w:Set("Merge", on) end)
    p.freeRow = CheckRow(c, L.FREESTACK, L.FREESTACK_TIP, function(on) w:Set("FreeStack", on) end)
    if w.key == "bag" then   -- ab 0.21
        p.reagentRow = CheckRow(c, L.REAGENT_OWN, L.REAGENT_OWN_TIP, function(on) w:Set("ReagentOwn", on) end)
    end

    -- Feinheiten (ab 0.19)
    p.fineBtn = FoldRow(c, L.FINE, L.FINE_TIP, function()
        mod.db.setupFine = not mod.db.setupFine
        Refresh(w)
    end)
    p.arrHdr = Heading(c, L.HDR_ARRANGE)
    p.packRow = CheckRow(c, L.PACK, L.PACK_TIP, function(on) w:Set("Pack", on) end)
    p.balanceRow = CheckRow(c, L.BALANCE, L.BALANCE_TIP, function(on) w:Set("Balance", on) end)
    p.stackRow = CheckRow(c, L.STACK, L.STACK_TIP, function(on) w:Set("Stack", on) end)
    p.fillRow = CheckRow(c, L.FILL, L.FILL_TIP, function(on) w:Set("Fill", on) end)
    p.narrowRow = CheckRow(c, L.NARROW, L.NARROW_TIP, function(on) w:Set("Narrow", on) end)
    if w.useGroups then
        -- ab 0.19 Auswahlliste statt drei Knoepfen, die Erklaerung steht im Tooltip
        p.emptyLbl = Text(c, "GameFontNormalSmall")
        p.emptyLbl:SetText(L.EMPTY)
        p.emptyDD = Choice(c, EMPTY, function() return w:Setting("Empty") or "slot" end, function(v) w:Set("Empty", v) end)
        TipFn(p.emptyDD, L.EMPTY, function() return L["EMPTY_DESC_" .. (w:Setting("Empty") or "slot"):upper()] or "" end)
    end

    p.widthHdr = Heading(c, L.HDR_WIDTHS)
    p.widthRows = {}
    p.widthEmpty = Text(c, "GameFontDisableSmall")
    p.widthEmpty:SetText(L.WIDTH_NONE)
    p.widthHint = Text(c, "GameFontNormalSmall")
    p.widthHint:SetWidth(INNER)
    p.widthHint:SetTextColor(0.8, 0.8, 0.8)
    p.widthHint:SetText(L.WIDTH_HINT)
end

local function BuildCatsTab(w, p)
    local c = p.content
    -- Anordnung: ab 0.20 Auswahlliste (Gildenbank: ohne Individuell), Erklaerung im Tooltip und eine Zeile darunter
    local list = w.useGroups and LAYOUTS or { LAYOUTS[1], LAYOUTS[2] }
    p.layoutLbl = Text(c, "GameFontNormal")
    p.layoutLbl:SetText(L.LAYOUT)
    p.layoutDD = Choice(c, list, function() return w:Layout() end, function(v) w:Set("Layout", v) end)
    TipFn(p.layoutDD, L.LAYOUT, function() return L["MODE_" .. w:Layout():upper()] or "" end)
    p.modeText = Text(c)
    p.modeText:SetWidth(INNER)
    p.modeText:SetTextColor(0.8, 0.8, 0.8)

    p.catHdr = Heading(c, L.SETUP_CATS, w.useGroups and L.SETUP_CATS_TIP or L.SETUP_HINT_GUILD)
    p.catRows = {}
    if w.useGroups then
        p.grpHdr = Heading(c, L.SETUP_GROUPS, L.SETUP_HINT)
        p.grpRows = {}
        p.emptyGroups = Text(c, "GameFontDisableSmall")
        p.emptyGroups:SetText(L.GROUP_LIST_EMPTY)
        p.newBtn = ns.SmallButton(c, L.SETUP_NEW_GROUP, 130, nil, function() StaticPopup_Show("PEON_BAGS_GROUP_NEW") end)
        p.groupsHint = Text(c, "GameFontNormalSmall")
        p.groupsHint:SetWidth(INNER)
        p.groupsHint:SetTextColor(0.8, 0.8, 0.8)
        p.groupsHint:SetText(L.GROUPS_CUSTOM_ONLY)
    end
end

-- feste Leiste unten (ab 0.20): Profil und Zahnrad zu den Optionen, rollt nicht mit
local function BuildFooter(w, p)
    local f = CreateFrame("Frame", nil, p)
    f:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 10, 8)
    f:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -10, 8)
    f:SetHeight(FOOT_H - 8)
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 0, 3)
    line:SetPoint("TOPRIGHT", 0, 3)
    p.footer = f
    p.profileBtn = ns.SmallButton(f, "", WIDTH - 20 - 30, L.PROFILE_TIP, function(self)
        if ns.ShowMenu and ns.ProfileMenuItems then ns.ShowMenu(self, ns.ProfileMenuItems()) end
    end)
    p.profileBtn:SetPoint("LEFT", 0, 0)
    local g = CreateFrame("Button", nil, f)
    g:SetSize(22, 22)
    g:SetPoint("RIGHT", 0, 0)
    g:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    g:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    g:SetScript("OnClick", function() mod:OpenOptions() end)
    Tip(g, L.SETUP_MORE, L.SETUP_MORE_TIP)
    p.moreBtn = g
end

-- Reiter Bereiche (ab 0.18)
local function BuildZonesTab(w, p)
    local c = p.zcontent
    p.zoneHdr = Heading(c, L.SETUP_ZONES)
    p.zoneRows = {}
    p.zoneEmpty = Text(c, "GameFontDisableSmall")
    p.zoneEmpty:SetWidth(INNER)
    p.zoneEmpty:SetText(L.ZONE_LIST_EMPTY)
    p.zoneNewBtn = ns.SmallButton(c, L.ZONE_NEW, 110, nil, function() StaticPopup_Show("PEON_BAGS_ZONE_NEW") end)
    p.zoneTplBtn = ns.SmallButton(c, L.ZONE_TEMPLATE, 108, L.ZONE_TEMPLATE_TIP, function(self)
        if ns.ShowMenu and ns.TemplateItems then ns.ShowMenu(self, ns.TemplateItems()) end
    end)
    p.zoneHint = Text(c, "GameFontNormalSmall")
    p.zoneHint:SetWidth(INNER)
    p.zoneHint:SetTextColor(0.8, 0.8, 0.8)
    p.zoneHint:SetText(L.ZONES_CLASSIC)
end

-- Reiter Aussehen (ab 0.18): Design, Hintergrund, Transparenz, leere Plaetze, Schnellfilter
local function BuildLookTab(w, p)
    local c = p.lookContent
    p.lookRows = {}
    local function Drop(key, label, tip, items, fallback)
        local e = { key = key }
        e.lbl = Text(c, "GameFontNormalSmall")
        e.lbl:SetText(label)
        e.dd = Choice(c, items, function() return mod.db[key] or fallback end, function(v) SetGlobal(key, v) end, tip)
        if tip then Tip(e.dd, label, tip) end
        p.lookRows[#p.lookRows + 1] = e
        return e
    end
    p.styleDD = Drop("style", L.STYLE, L.STYLE_HINT, { { "peon", L.STYLE_PEON }, { "blizzard", L.STYLE_BLIZZARD } }, "peon").dd
    p.bgDD = Drop("bgStyle", L.BGSTYLE, L.BGSTYLE_HINT, { { "brown", L.BGSTYLE_BROWN }, { "light", L.BGSTYLE_LIGHT },
        { "grey", L.BGSTYLE_GREY } }, "brown").dd
    local num = NumberRow(c, INNER - 90)
    num.label:SetText(L.TRANSPARENCY)
    num.step = function(delta)
        local v = (tonumber(mod.db.transparency) or 0) + delta * 5
        SetGlobal("transparency", math.max(0, math.min(90, v)))
    end
    Tip(num.value, L.TRANSPARENCY, L.TRANSPARENCY_HINT)
    p.alphaRow = num
    p.lookRows[#p.lookRows + 1] = { num = num }
    p.slotDD = Drop("slotBg", L.SLOTBG, L.SLOTBG_HINT, { { "plain", L.SLOTBG_PLAIN }, { "icon", L.SLOTBG_ICON } }, "plain").dd
    p.filterRow = CheckRow(c, L.FILTERBAR, L.FILTERBAR_HINT, function(on) SetGlobal("filterBar", on) end)
    p.lookRows[#p.lookRows + 1] = { row = p.filterRow, key = "filterBar" }
    p.lookHint = Text(c, "GameFontNormalSmall")
    p.lookHint:SetWidth(INNER)
    p.lookHint:SetTextColor(0.8, 0.8, 0.8)
    p.lookHint:SetText(L.LOOK_HINT)
end

-- Rahmen (ab 0.18): im Peon-Design der Metallrahmen des Hauptfensters ohne rundes Bild, darin ein Bereich mit
-- demselben Hintergrund und derselben Transparenz. Im Blizzard-Design wie bisher.
local function NewFrame(w)
    local p
    if w.peon then
        local ok, f = pcall(CreateFrame, "Frame", nil, w.frame, "PortraitFrameTemplate")
        if ok and f then
            p = f
            local hide = rawget(_G, "ButtonFrameTemplate_HidePortrait")
            if type(hide) == "function" then pcall(hide, p) end
            local pc = rawget(p, "PortraitContainer")
            if type(pc) == "table" and pc.Hide then pc:Hide() end
            local pt = rawget(p, "portrait")
            if type(pt) == "table" and pt.Hide then pt:Hide() end
            p.peonLook = true
        end
    end
    if not p then
        local ok = pcall(function() p = CreateFrame("Frame", nil, w.frame, "BasicFrameTemplateWithInset") end)
        if not ok or not p then
            p = CreateFrame("Frame", nil, w.frame, "BackdropTemplate")
            if p.SetBackdrop then
                pcall(p.SetBackdrop, p, { bgFile = "Interface\DialogFrame\UI-DialogBox-Background",
                    edgeFile = "Interface\DialogFrame\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 24,
                    insets = { left = 6, right = 6, top = 6, bottom = 6 } })
            end
        end
    end
    if p.peonLook then
        local UI = rawget(Peon, "UI")
        if type(UI) == "table" and type(UI.Panel) == "function" then
            local ok, panel = pcall(UI.Panel, p, "left")
            if ok and panel then
                panel:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -(CONTENT_TOP - 4))
                panel:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -4, 4)
                panel:SetFrameLevel(math.max(1, (p:GetFrameLevel() or 1) + 1))
                p.inset = panel
            end
        end
        -- Hintergrund und Transparenz wie im Hauptfenster (Window:ApplyAlpha, ns.PaintBackground)
        p.ApplyLook = function()
            local a = ns.BgAlpha()
            local list = { rawget(p, "Bg"), rawget(p, "Background"), rawget(p, "TopTileStreaks"),
                           p.inset and rawget(p.inset, "Background") }
            for i = 1, 4 do
                local tex = list[i]
                if type(tex) == "table" and type(tex.SetAlpha) == "function" then pcall(tex.SetAlpha, tex, a) end
            end
            p.bgAlpha = a
            ns.PaintBackground(p, p.inset)
        end
        p.ApplyLook()
    end
    return p
end

local function Build(w)
    local p = NewFrame(w)
    w.setup = p
    p:SetWidth(WIDTH)
    p:EnableMouse(true)
    p:Hide()
    local title = p.TitleText
    if type(title) ~= "table" and type(p.TitleContainer) == "table" then title = p.TitleContainer.TitleText end
    if type(title) ~= "table" then
        title = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", 0, -6)
    end
    title:SetText(L.SETUP_TITLE)

    p.catsScroll, p.content = Scroll(p, -CONTENT_TOP)
    p.zonesScroll, p.zcontent = Scroll(p, -CONTENT_TOP)
    p.layoutScroll, p.lcontent = Scroll(p, -CONTENT_TOP)
    p.lookScroll, p.lookContent = Scroll(p, -CONTENT_TOP)
    BuildCatsTab(w, p)
    BuildZonesTab(w, p)
    BuildLayoutTab(w, p)
    BuildLookTab(w, p)
    BuildFooter(w, p)
    BuildTabs(w, p)

    p:SetScript("OnShow", function()
        Anchor(w)
        ShowTab(w, TAB_KEYS[mod.db.setupTab] and mod.db.setupTab or "cats")
        Refresh(w)
    end)
    local function Update() if p:IsShown() then mod:Call("Einstellen", Refresh, w) end end
    mod:On("CHANGED", Update)
    mod:On("RESET", Update)
    w.OnMoved = function() if p:IsShown() then Anchor(w) end end
    return p
end

---------------------------------------------------------------------------
-- Knopf "Einstellen": rechts in der Knopfreihe
---------------------------------------------------------------------------
-- Haekchen "Kategorien" hinter den Knoepfen links (ab 0.16, Wunsch KarloDerBaer): angekreuzt steht jede Kategorie fuer
-- sich, sonst laufen die Gegenstaende je Bereich ohne Abstand und Ueberschriften durch. Beim Ziehen immer mit.
-- Nur die Ueberschriften ausblenden geht ab 0.17 im Reiter Layout (CatTitles).
function Window:AddCatsCheck()
    local w = self
    local c = CreateFrame("CheckButton", nil, self.buttons, "UICheckButtonTemplate")
    c:SetSize(22, 22)
    c:SetPoint("LEFT", self.buttons, "LEFT", self.btnX, 0)
    c.label = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    c.label:SetPoint("LEFT", c, "RIGHT", 0, 1)
    c.label:SetText(L.CATS_CHECK)
    c:SetScript("OnClick", function(self) w:Set("ShowCats", self:GetChecked() and true or false) end)
    Tip(c, L.CATS_CHECK, L.CATS_CHECK_TIP)
    self.btnX = self.btnX + 22 + 70
    self.catsCheck = c
    return c
end

-- Ab 0.18 ein Zahnrad rechts neben der Suche (Wunsch KarloDerBaer), vorher ein Knopf rechts in der Knopfreihe
local GEAR = 22
function Window:AddSetupButton()
    local w = self
    self:AddCatsCheck()   -- ab 0.16
    local b = CreateFrame("Button", nil, self.frame)
    b:SetSize(GEAR, GEAR)
    b:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    b:SetScript("OnClick", function() w:ToggleSetup() end)
    b:SetScript("OnMouseDown", function(self) local t = self:GetNormalTexture() if t then t:SetPoint("TOPLEFT", 1, -1) t:SetPoint("BOTTOMRIGHT", 1, -1) end end)
    b:SetScript("OnMouseUp", function(self) local t = self:GetNormalTexture() if t then t:SetAllPoints() end end)
    Tip(b, L.BTN_SETUP, L.BTN_SETUP_TIP)
    b.text = L.BTN_SETUP
    if self.search then
        -- die Suche ruckt um das Zahnrad nach links
        self.search:ClearAllPoints()
        self.search:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -12 - GEAR - 4, -30)
        b:SetPoint("LEFT", self.search, "RIGHT", 4, 0)
        self.searchExtra = GEAR + 4
    else
        b:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -12, -29)
    end
    self.setupBtn = b
    return b
end

function Window:ToggleSetup()
    local p = self.setup or Build(self)
    if p:IsShown() then p:Hide() else p:Show() end
end

-- Reiter per Code waehlen (fuer Tests und spaetere Aufrufe)
function Window:SetupTab(key)
    if not self.setup then Build(self) end
    mod.db.setupTab = key
    ShowTab(self, key)
end
