-- Peon_ClassBuddy - Presets_UI.lua (ab 0.7.0)
-- Fenster der Presets (Konzept Abschnitt 3.1), gebaut aus den Bausteinen Peon.UI, erst beim ersten Oeffnen.
-- Reiter unten:
--   Presets: links die Liste, rechts das gewaehlte Preset
--   Leisten: welche Leisten zu den Presets gehoeren (gilt fuer alle Presets des Charakters). Faehrt die Maus ueber
--            eine Leiste, leuchten ihre Knoepfe auf, der Tooltip zeigt Sichtbarkeit und Inhalt.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod
local P = ns.Presets

local U = {}
ns.PresetsUI = U

local W, H = 640, 420
local LEFT_W = 200
local TOP = 84          -- Abstand der Bereiche vom oberen Rand
local BOTTOM = 48       -- Platz fuer die Knoepfe unten

local win, tabs, list, sel
local pagePresets, pageBars
local nameBox, groupDD, setDD, info, activateBtn, upBtn, downBtn, copyBtn, delBtn
local checks = {}

local function Selected() return sel and P.Find(sel) or nil end

local function FormatTime(t)
    if type(t) ~= "number" then return "?" end
    return date(L.PR_TIME_FMT, t)
end

local function RefreshDropdown(dd)
    if dd and dd.GenerateMenu then pcall(dd.GenerateMenu, dd) end
end

---------------------------------------------------------------------------
-- Knoepfe einer Leiste finden und hervorheben
---------------------------------------------------------------------------
-- Blizzards Leisten und verbreitete Leisten-Addons. Gesucht wird nach dem Feld, das ein Knopf gerade zeigt.
U.BUTTONS = {
    { "ActionButton", 12 }, { "MultiBarBottomLeftButton", 12 }, { "MultiBarBottomRightButton", 12 },
    { "MultiBarRightButton", 12 }, { "MultiBarLeftButton", 12 }, { "MultiBar5Button", 12 },
    { "MultiBar6Button", 12 }, { "MultiBar7Button", 12 }, { "BT4Button", 180 }, { "DominosActionButton", 180 },
}

local function ButtonSlot(b)
    local a = b.action
    if (a == nil or Peon.IsSecret(a)) and b.GetAttribute then
        local ok, v = pcall(b.GetAttribute, b, "action")
        a = ok and v or nil
    end
    if a == nil or Peon.IsSecret(a) or type(a) ~= "number" then return nil end
    return a
end

-- Sichtbare Knoepfe, die gerade ein Feld der Leiste zeigen
function U.ButtonsOf(key)
    local res = {}
    for _, d in ipairs(U.BUTTONS) do
        for i = 1, d[2] do
            local b = rawget(_G, d[1] .. i)
            if type(b) == "table" then
                local slot = ButtonSlot(b)
                if slot and P.BarOf(slot) == key and b.IsVisible then
                    local ok, vis = pcall(b.IsVisible, b)
                    if ok and vis == true then res[#res + 1] = b end
                end
            end
        end
    end
    return res
end

local glows = {}
function U.Highlight(key)
    U.ClearHighlight()
    for i, b in ipairs(U.ButtonsOf(key)) do
        local g = glows[i]
        if not g then
            g = CreateFrame("Frame", nil, UIParent)
            g:SetFrameStrata("DIALOG")
            g.fill = g:CreateTexture(nil, "OVERLAY")
            g.fill:SetAllPoints()
            g.fill:SetColorTexture(0.2, 1, 0.3, 0.45)
            if g.fill.SetBlendMode then g.fill:SetBlendMode("ADD") end
            glows[i] = g
        end
        g:ClearAllPoints()
        g:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
        g:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
        g:Show()
    end
end

function U.ClearHighlight()
    for _, g in ipairs(glows) do g:Hide() end
end

-- Tooltip einer Leiste: sichtbar oder nicht, belegte Felder mit Namen
function U.BarLines(b)
    local lines = { L["PR_BAR_" .. b.key] .. " (" .. b.first .. "-" .. (b.first + 11) .. ")" }
    local shown = #U.ButtonsOf(b.key) > 0
    lines[#lines + 1] = shown and L.PR_BAR_SHOWN or L.PR_BAR_HIDDEN
    local names = {}
    for slot = b.first, b.first + 11 do
        local e = P.Read(slot)
        if e then names[#names + 1] = P.Label(e) end
    end
    if #names == 0 then
        lines[#lines + 1] = L.PR_BAR_EMPTY
    else
        lines[#lines + 1] = L.PR_BAR_USED:format(#names)
        local text = table.concat(names, ", ", 1, math.min(#names, 8))
        if #names > 8 then text = text .. ", ..." end
        lines[#lines + 1] = text
    end
    lines[#lines + 1] = P.IsShared(b.key) and L.PR_BAR_IS_SHARED or L.PR_BAR_IS_PRESET
    return lines
end

---------------------------------------------------------------------------
-- Anzeigen
---------------------------------------------------------------------------
function U.Refresh()
    if not win or not win:IsShown() then return end
    local items = {}
    local active = P.Char().active
    for _, p in ipairs(P.List()) do items[#items + 1] = { name = p.name, active = p.name == active } end
    if sel and not P.Find(sel) then sel = nil end
    if not sel then sel = active or (items[1] and items[1].name) end
    list:SetData(items)

    local p = Selected()
    local has = p ~= nil
    for _, c in ipairs({ nameBox, groupDD, setDD, activateBtn, upBtn, downBtn, copyBtn, delBtn }) do
        if c.SetEnabled then c:SetEnabled(has) end
        c:SetAlpha(has and 1 or 0.5)
    end
    if p then
        if not nameBox:HasFocus() then nameBox:SetText(p.name) end
        local n, miss = P.Count(p)
        local text = L.PR_INFO:format(n, FormatTime(p.saved))
        if miss > 0 then text = text .. "\n" .. L.PR_INFO_MISS:format(miss) end
        if p.name == active then text = text .. "\n" .. L.PR_INFO_ACTIVE end
        if p.set and not P.SetByName(p.set) then text = text .. "\n|cffff4040" .. L.PR_SET_GONE:format(p.set) .. "|r" end
        if (p.group or 1) > P.NumGroups() then text = text .. "\n" .. L.PR_INFO_NO_DUAL end
        info:SetText(text)
    else
        nameBox:SetText("")
        info:SetText(L.PR_EMPTY)
    end
    RefreshDropdown(groupDD)
    RefreshDropdown(setDD)
    activateBtn:SetText(P.IsRunning() and L.PR_BTN_RUNNING or L.PR_BTN_ACTIVATE)
    for _, b in ipairs(P.BARS) do
        local cb = checks[b.key]
        cb:SetChecked(not P.IsShared(b.key))
        -- ausgeblendete Leisten grau beschriften
        if cb.label and cb.label.SetTextColor then
            if #U.ButtonsOf(b.key) > 0 then cb.label:SetTextColor(1, 0.82, 0) else cb.label:SetTextColor(0.6, 0.6, 0.6) end
        end
    end
end

local function CommitName()
    local p = Selected()
    if not p then return end
    local new = P.Rename(p.name, nameBox:GetText())
    if new then
        sel = new
    else
        mod:Print(L.PR_NAME_TAKEN)
    end
    U.Refresh()
end

local function ShowPage(key)
    pagePresets:SetShown(key == "presets")
    pageBars:SetShown(key == "bars")
    U.ClearHighlight()
    U.Refresh()
end

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------
local function BuildPresets(UI)
    pagePresets = CreateFrame("Frame", nil, win)
    pagePresets:SetAllPoints()

    local left = UI.Panel(pagePresets, "list")
    left:SetPoint("TOPLEFT", 12, -TOP)
    left:SetSize(LEFT_W, H - TOP - BOTTOM)
    UI.SectionTab(left, L.PR_TITLE)
    list = UI.ScrollList(left, {
        extent = 34,
        create = function(row)
            row.name = UI.Text(row, "text")
            row.name:SetPoint("TOPLEFT", 8, -4)
            row.sub = UI.Text(row, "sub")
            row.sub:SetPoint("TOPLEFT", 8, -19)
            row.hl = row:CreateTexture(nil, "BACKGROUND")
            row.hl:SetAllPoints()
            row.hl:SetColorTexture(1, 0.82, 0, 0.15)
        end,
        init = function(row, data)
            local p = P.Find(data.name)
            row.name:SetText((data.active and "|cff8ccf4d" or "") .. data.name .. (data.active and "|r" or ""))
            row.sub:SetText(p and (P.GroupLabel(p.group) .. " · " .. (p.set or L.PR_SET_NONE)) or "")
            row.hl:SetShown(data.name == sel)
        end,
        onClick = function(data, button)
            sel = data.name
            if button == "RightButton" then P.Activate(data.name) end
            U.Refresh()
        end,
    })
    list.box:SetPoint("TOPLEFT", 4, -4)
    list.box:SetPoint("BOTTOMRIGHT", -24, 4)
    if list.bar then
        list.bar:SetPoint("TOPLEFT", list.box, "TOPRIGHT", 6, 0)
        list.bar:SetPoint("BOTTOMLEFT", list.box, "BOTTOMRIGHT", 6, 0)
    end

    local newBtn = UI.Button(pagePresets, L.PR_BTN_NEW, 64, function()
        local p = P.New(L.PR_NEW_NAME)
        if p then sel = p.name end
        U.Refresh()
    end)
    newBtn:SetPoint("BOTTOMLEFT", 12, 14)
    UI.SetTooltip(newBtn, { L.PR_BTN_NEW, L.PR_BTN_NEW_TIP })
    copyBtn = UI.Button(pagePresets, L.PR_BTN_COPY, 66, function()
        local p = Selected()
        local c = p and P.Copy(p.name)
        if c then sel = c.name end
        U.Refresh()
    end)
    copyBtn:SetPoint("LEFT", newBtn, "RIGHT", 4, 0)
    delBtn = UI.Button(pagePresets, L.PR_BTN_DELETE, 66, function()
        local p = Selected()
        if not p then return end
        local name = p.name
        UI.Confirm(L.PR_CONFIRM_DELETE:format(name), L.PR_BTN_DELETE, nil, function()
            P.Delete(name)
            sel = nil
            U.Refresh()
        end)
    end)
    delBtn:SetPoint("LEFT", copyBtn, "RIGHT", 4, 0)

    local right = UI.Panel(pagePresets, "right")
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 12, 0)
    right:SetPoint("BOTTOMRIGHT", -12, BOTTOM)
    UI.SectionTab(right, L.PR_SECTION_PRESET)

    nameBox = UI.Input(right, 200, { maxLetters = 32 })
    UI.FormRow(right, L.PR_NAME, nameBox, 8, -14)
    nameBox:HookScript("OnEnterPressed", CommitName)
    nameBox:HookScript("OnEditFocusLost", CommitName)

    groupDD = UI.Dropdown(right, 200, function()
        local items = { { 1, P.GroupLabel(1) } }
        if P.NumGroups() >= 2 then items[2] = { 2, P.GroupLabel(2) } end
        return items
    end, function() local p = Selected() return p and p.group or 1 end,
    function(v) local p = Selected() if p then P.SetGroup(p.name, v) end U.Refresh() end)
    UI.FormRow(right, L.PR_GROUP, groupDD, 8, -50)

    setDD = UI.Dropdown(right, 200, function()
        local items = { { "", L.PR_SET_NONE } }
        for _, s in ipairs(P.Sets()) do items[#items + 1] = { s.name, s.name } end
        local p = Selected()
        if p and p.set and not P.SetByName(p.set) then items[#items + 1] = { p.set, p.set .. " (?)" } end
        return items
    end, function() local p = Selected() return p and p.set or "" end,
    function(v) local p = Selected() if p then P.SetSet(p.name, v) end U.Refresh() end)
    UI.FormRow(right, L.PR_SET, setDD, 8, -84)

    info = UI.Text(right, "small", "", 370)
    info:SetPoint("TOPLEFT", 16, -122)

    activateBtn = UI.Button(right, L.PR_BTN_ACTIVATE, 150, function()
        local p = Selected()
        if p then P.Activate(p.name) end
        U.Refresh()
    end, "gold")
    activateBtn:SetPoint("BOTTOMLEFT", 14, 14)
    upBtn = UI.Button(right, L.PR_BTN_UP, 70, function()
        local p = Selected() if p then P.Move(p.name, -1) end U.Refresh()
    end)
    upBtn:SetPoint("LEFT", activateBtn, "RIGHT", 12, 0)
    UI.SetTooltip(upBtn, { L.PR_BTN_UP, L.PR_ORDER_TIP })
    downBtn = UI.Button(right, L.PR_BTN_DOWN, 70, function()
        local p = Selected() if p then P.Move(p.name, 1) end U.Refresh()
    end)
    downBtn:SetPoint("LEFT", upBtn, "RIGHT", 4, 0)
    UI.SetTooltip(downBtn, { L.PR_BTN_DOWN, L.PR_ORDER_TIP })
end

local function BuildBars(UI)
    pageBars = CreateFrame("Frame", nil, win)
    pageBars:SetAllPoints()
    local panel = UI.Panel(pageBars, "right")
    panel:SetPoint("TOPLEFT", 12, -TOP)
    panel:SetPoint("BOTTOMRIGHT", -12, 14)
    UI.SectionTab(panel, L.PR_BARS)
    local hint = UI.Text(panel, "small", L.PR_BARS_HINT, W - 60)
    hint:SetPoint("TOPLEFT", 16, -12)
    for i, b in ipairs(P.BARS) do
        local key = b.key
        local label = L["PR_BAR_" .. key] .. " (" .. b.first .. "-" .. (b.first + 11) .. ")"
        local cb = UI.Check(panel, label, not P.IsShared(key), function(on) P.SetShared(key, not on) U.Refresh() end,
            function() return U.BarLines(b) end)
        local col, rowN = (i <= 7) and 0 or 1, (i <= 7) and (i - 1) or (i - 8)
        cb:SetPoint("TOPLEFT", 12 + col * 290, -62 - rowN * 30)
        cb:HookScript("OnEnter", function() U.Highlight(key) end)
        cb:HookScript("OnLeave", U.ClearHighlight)
        checks[key] = cb
    end
end

local function Build()
    local UI = Peon.UI
    win = UI.Window("PeonClassBuddyPresetsFrame", { title = L.PR_WINDOW, icon = "Interface\\Icons\\INV_Misc_Book_11", width = W, height = H })
    BuildPresets(UI)
    BuildBars(UI)
    tabs = UI.BottomTabs(win, { { "presets", L.PR_TAB_PRESETS }, { "bars", L.PR_TAB_BARS } }, ShowPage)
    win:SetScript("OnShow", U.Refresh)
    win:HookScript("OnHide", U.ClearHighlight)
    mod:On("PRESETS", U.Refresh)
    tabs:Select("presets")
end

function U.Open(page)
    if not Peon.UI then return mod:Print(L.PR_NO_UI) end
    if not win then Build() end
    win:Show()
    if page then tabs:Select(page) end
    U.Refresh()
end

function U.Toggle()
    if win and win:IsShown() then win:Hide() else U.Open() end
end

-- fuer Tests
U._Parts = function() return { win = win, list = list, nameBox = nameBox, checks = checks, info = info, activate = activateBtn,
    tabs = tabs, pagePresets = pagePresets, pageBars = pageBars, glows = glows } end
U._Select = function(name) sel = name; U.Refresh() end
