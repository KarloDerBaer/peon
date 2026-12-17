-- Peon_Warhorn - Placeholders.lua
-- Ab 0.5.0 (Wunsch KarloDerBaer): eigenes Fenster "Platzhalter" ueber den Knopf auf der Seite Einstellungen.
-- Ab 0.9.0 (Konzept Peon_Warhorn_Sprachen.md, Abschnitt 6, S3): Fenster "Platzhalter und Sprachen".
--   * Oben die Sprachen als Reiter (Standardsprache mit Stern). Rechtsklick: Standardsprache, Reihenfolge,
--     ausschalten, loeschen (nur eigene). "+" schaltet eine Sprache wieder ein oder legt eine neue an.
--   * Links die Bereiche: Uebersicht, Rollen, Klassen, Aktivitaeten, Fuellwoerter, Eigene.
--   * Unten ein Beispiel mit der Standardvorlage fuer Gruppen in der gewaehlten Sprache.
-- Jedes Feld zeigt leer grau den Wert, der gerade gilt. Leeren stellt die Vorgabe wieder her.
-- Gespeichert in PeonWarhornDB.whisper (words[Sprache], vars, langs, lang, langNames), Regeln in Languages.lua.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

local Ph = {}
ns.Placeholders = Ph

Ph.WIDTH, Ph.HEIGHT = 680, 520
Ph.MAX_TEXT = 120
Ph.AREAS = { { "overview", "PH_AREA_OVERVIEW" }, { "roles", "PH_AREA_ROLES" }, { "classes", "PH_AREA_CLASSES" },
    { "acts", "PH_AREA_ACTS" }, { "words", "PH_AREA_WORDS" }, { "own", "PH_AREA_OWN" } }
-- Bereich zu einem festen Platzhalter (Klick in der Uebersicht)
Ph.AREA_OF = { rolle = "roles", suchrolle = "roles", klasse = "classes", aktivitaet = "acts", kuerzel = "acts" }
Ph.OV_MAX_OWN = 4          -- so viele eigene Platzhalter zeigt die Uebersicht
Ph.ACT_ROW_H = 34
Ph.area = "overview"
Ph.actCat = 0
Ph.actFilter = ""
Ph.actMissing = false

local Lang
local function W() return mod.db.whisper end

---------------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------------
-- gewaehlte Sprache im Fenster (sonst Standardsprache)
function Ph.Lang()
    Lang = Lang or ns.Lang
    if not (Ph.lang and Lang.Has(Ph.lang)) then Ph.lang = Lang.Default() end
    return Ph.lang
end

function Ph.SetRoleWord(key, text)
    ns.Whisper.InitDefaults()
    text = type(text) == "string" and strtrim(text) or ""
    ns.Lang.SetOwn(Ph.Lang(), "roles", key, text)
end

-- freier Name eigenN
local function FreeName()
    local used = {}
    for _, v in ipairs(ns.Whisper.Vars()) do used[v.name] = true end
    local i = #ns.Whisper.Vars() + 1
    while used[ns.Whisper.CleanVarName(L.PH_NEW_NAME:format(i))] do i = i + 1 end
    return ns.Whisper.CleanVarName(L.PH_NEW_NAME:format(i))
end

function Ph.NewVar()
    ns.Whisper.InitDefaults()
    local vars = W().vars
    vars[#vars + 1] = { name = FreeName(), texts = {} }
    Ph.Select(#vars)
end

function Ph.DeleteVar()
    local vars = ns.Whisper.Vars()
    local i = Ph.sel or 0
    if not vars[i] then return end
    table.remove(vars, i)
    Ph.Select(math.min(i, #vars))
end

-- Name pruefen: nur a-z und Ziffern, nicht leer, nicht fest, nicht doppelt. Gibt den gespeicherten Namen zurueck.
function Ph.RenameVar(i, name)
    local vars = ns.Whisper.Vars()
    local v = vars[i]
    if not v then return nil end
    local n = ns.Whisper.CleanVarName(name)
    if not n or n == "" or ns.Whisper.FIXED[n] then return v.name end
    for j, o in ipairs(vars) do if j ~= i and o.name == n then return v.name end end
    v.name = n
    return n
end

function Ph.SetVarText(i, text)
    local v = ns.Whisper.Vars()[i]
    if v then ns.Whisper.SetText(v, Ph.Lang(), (type(text) == "string" and text or ""):sub(1, Ph.MAX_TEXT)) end
end

-- Werte fuer Beispiel und Uebersicht: gewaehlte Aktivitaeten des Charakters (hoechstens zwei)
function Ph.SampleCtx()
    local ids = {}
    for _, id in ipairs(type(mod.db.activities) == "table" and mod.db.activities or {}) do
        if type(id) == "number" and #ids < 2 then ids[#ids + 1] = id end
    end
    if #ids == 0 then ids = { 796 } end
    return { name = "Grimm", activityIDs = ids, searchRole = "healer" }
end

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------
-- Eingabefeld mit grauem Vorgabewert, solange es leer ist. onChange(text) nur bei Eingabe des Spielers.
local function Field(parent, width, maxLetters, onChange)
    local UI = Peon.UI
    local e = UI.Input(parent, width, { maxLetters = maxLetters or 40 })
    local hint = e:CreateFontString(nil, "ARTWORK", UI.FONT.sub)
    hint:SetPoint("LEFT", 10, 0)
    e.hintText = hint
    local function Upd() hint:SetShown((e:GetText() or "") == "") end
    e:HookScript("OnTextChanged", function(self, user)
        Upd()
        if user and onChange then onChange(self:GetText() or "") ; Ph.UpdateExample() end
    end)
    function e.SetHintText(_, t) hint:SetText(t or ""); Upd() end
    function e.SetFieldText(_, t) e:SetText(t or ""); Upd() end
    UI.SetTooltip(e, { L.PH_FIELD_TIP })
    Upd()
    return e
end
Ph.Field = Field

local function Regen(dd)
    if dd and dd.GenerateMenu then pcall(dd.GenerateMenu, dd) end
end

local function Label(parent, text, x, y, role)
    local t = Peon.UI.Text(parent, role or "label", text)
    t:SetPoint("TOPLEFT", x, y)
    return t
end

---------------------------------------------------------------------------
-- Sprachen oben
---------------------------------------------------------------------------
function Ph.LangMenu(lang)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(Ph.frame, function(_, root)
        root:CreateTitle(ns.Lang.Name(lang))
        local function Item(text, enabled, fn)
            local b = root:CreateButton(text, function() fn(); Ph.Refresh() end)
            if b.SetEnabled then b:SetEnabled(enabled and true or false) end
        end
        local list = ns.Lang.List()
        Item(L.PH_MENU_DEFAULT, lang ~= ns.Lang.Default(), function() ns.Lang.SetDefault(lang) end)
        Item(L.PH_MENU_LEFT, list[1] ~= lang, function() ns.Lang.Move(lang, -1) end)
        Item(L.PH_MENU_RIGHT, list[#list] ~= lang, function() ns.Lang.Move(lang, 1) end)
        Item(L.PH_MENU_OFF, #list > 1, function() ns.Lang.Disable(lang) end)
        Item(L.PH_MENU_DELETE, ns.Lang.IsOwn(lang) and #list > 1, function() Ph.AskDelete(lang) end)
    end)
end

function Ph.AskDelete(lang)
    local UI = Peon.UI
    if UI.Confirm then
        UI.Confirm(L.PH_DELETE_CONFIRM:format(ns.Lang.Name(lang)), L.PH_DELETE, L.PH_CANCEL, function()
            ns.Lang.Delete(lang)
            Ph.Refresh()
        end)
    end
end

function Ph.PlusMenu()
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(Ph.frame, function(_, root)
        local full = #ns.Lang.List() >= ns.Lang.MAX
        for _, k in ipairs(ns.Lang.Known()) do
            if not ns.Lang.Has(k) then
                local b = root:CreateButton(L.PH_MENU_ON:format(ns.Lang.Name(k)), function()
                    ns.Lang.Enable(k)
                    Ph.lang = k
                    Ph.Refresh()
                end)
                if b.SetEnabled then b:SetEnabled(not full) end
            end
        end
        local n = root:CreateButton(L.PH_MENU_NEW, function()
            Ph.ShowArea("overview")
            if Ph.newName and Ph.newName.SetFocus then Ph.newName:SetFocus() end
        end)
        if n.SetEnabled then n:SetEnabled(not full) end
    end)
end

function Ph.RefreshLangs()
    local f = Ph.frame
    if not f then return end
    local UI = Peon.UI
    Ph.langBtns = Ph.langBtns or {}
    local cur, def = Ph.Lang(), ns.Lang.Default()
    local prev
    for i, k in ipairs(ns.Lang.List()) do
        local b = Ph.langBtns[i]
        if not b then
            b = UI.Button(f, "", 96)
            if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
            b:SetScript("OnClick", function(self, button)
                if button == "RightButton" then Ph.LangMenu(self.lang) else Ph.SetLang(self.lang) end
            end)
            UI.SetTooltip(b, { L.PH_LANG, L.PH_LANG_TAB_TIP })
            Ph.langBtns[i] = b
        end
        b.lang = k
        b:SetText(ns.Lang.Name(k) .. (k == def and " *" or ""))
        b:ClearAllPoints()
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 62, -32) end
        if k == cur then
            if b.LockHighlight then b:LockHighlight() end
        elseif b.UnlockHighlight then b:UnlockHighlight() end
        b:Show()
        prev = b
    end
    for i = #ns.Lang.List() + 1, #Ph.langBtns do Ph.langBtns[i]:Hide() end
    if not Ph.plusBtn then
        Ph.plusBtn = UI.Button(f, "+", 30, function() Ph.PlusMenu() end)
        UI.SetTooltip(Ph.plusBtn, { L.PH_NEW_LANG, L.PH_LANG_ADD_TIP })
    end
    Ph.plusBtn:ClearAllPoints()
    Ph.plusBtn:SetPoint("LEFT", prev, "RIGHT", 4, 0)
end

---------------------------------------------------------------------------
-- Bereiche
---------------------------------------------------------------------------
local Build, Fill = {}, {}

-- Uebersicht: alle Platzhalter mit Beispielwert, Klick springt in den Bereich. Dazu neue Sprache und Name.
function Build.overview(p)
    local UI = Peon.UI
    Label(p, L.PH_COL_PH, 6, 0, "heading")
    Label(p, L.PH_COL_DESC, 120, 0, "heading")
    Label(p, L.PH_COL_VALUE, 300, 0, "heading")
    Ph.ovRows = {}
    for i = 1, #ns.Whisper.FIXED_LIST + Ph.OV_MAX_OWN do
        local r = CreateFrame("Button", nil, p)
        r:SetSize(480, 20)
        r:SetPoint("TOPLEFT", 0, -18 - i * 20)
        r.ph = UI.Text(r, "label", "")
        r.ph:SetPoint("LEFT", 6, 0)
        r.desc = UI.Text(r, "sub", "", 170)
        r.desc:SetPoint("LEFT", 120, 0)
        r.value = UI.Text(r, "text", "", 180)
        r.value:SetPoint("LEFT", 300, 0)
        r:SetScript("OnClick", function(self) if self.area then Ph.ShowArea(self.area); if self.var then Ph.Select(self.var) end end end)
        UI.SetTooltip(r, { L.PH_OV_TIP })
        Ph.ovRows[i] = r
    end
    local y = -40 - (#ns.Whisper.FIXED_LIST + Ph.OV_MAX_OWN) * 20
    -- Name einer eigenen Sprache
    Ph.renameLabel = Label(p, L.PH_LANG_NAME, 6, y - 8)
    Ph.renameInput = Field(p, 160, 20, function(t) ns.Lang.Rename(Ph.Lang(), t); Ph.RefreshLangs() end)
    Ph.renameInput:SetPoint("TOPLEFT", 150, y)
    -- neue Sprache
    y = y - 40
    Label(p, L.PH_NEW_LANG, 6, y - 8, "heading")
    Label(p, L.PH_NEW_LANG_NAME, 120, y - 8)
    Ph.newName = UI.Input(p, 120, { maxLetters = 20 })
    Ph.newName:SetPoint("TOPLEFT", 160, y)
    UI.SetTooltip(Ph.newName, { L.PH_NEW_LANG, L.PH_NEW_LANG_TIP })
    Label(p, L.PH_NEW_LANG_KEY, 292, y - 8)
    Ph.newKey = UI.Input(p, 60, { maxLetters = 5 })
    Ph.newKey:SetPoint("TOPLEFT", 342, y)
    UI.SetTooltip(Ph.newKey, { L.PH_NEW_LANG, L.PH_NEW_LANG_TIP })
    local add = UI.Button(p, L.PH_NEW_LANG_ADD, 80, function() Ph.AddLang(Ph.newKey:GetText(), Ph.newName:GetText()) end)
    add:SetPoint("TOPLEFT", 412, y - 6)
    Ph.addLangBtn = add
end

function Ph.AddLang(key, name)
    local k = ns.Lang.Add(key, name)
    if not k then
        mod:Print(L.PH_NEW_LANG_BAD)
        return nil
    end
    if Ph.newName then Ph.newName:SetText("") end
    if Ph.newKey then Ph.newKey:SetText("") end
    Ph.lang = k
    Ph.Refresh()
    return k
end

function Fill.overview()
    local lang, ctx = Ph.Lang(), Ph.SampleCtx()
    local items = {}
    for _, d in ipairs(ns.Whisper.FIXED_LIST) do items[#items + 1] = { d[1], L[d[2]], Ph.AREA_OF[d[1]] } end
    for i, v in ipairs(ns.Whisper.Vars()) do
        if i <= Ph.OV_MAX_OWN then items[#items + 1] = { v.name, ns.Whisper.VarText(v, lang), "own", i } end
    end
    for i, r in ipairs(Ph.ovRows or {}) do
        local it = items[i]
        if it then
            r.ph:SetText("{" .. it[1] .. "}")
            r.desc:SetText((it[2] or ""):sub(1, 40))
            local value = ns.Whisper.Fill("{" .. it[1] .. "}", ctx, lang)
            r.value:SetText(value:sub(1, 40))
            r.area, r.var = it[3], it[4]
            r:Show()
        else
            r:Hide()
        end
    end
    local own = ns.Lang.IsOwn(lang)
    if Ph.renameLabel then Ph.renameLabel:SetShown(own) end
    if Ph.renameInput then
        Ph.renameInput:SetShown(own)
        Ph.renameInput:SetFieldText(own and ns.Lang.Name(lang) or "")
    end
    local full = #ns.Lang.List() >= ns.Lang.MAX
    if Ph.addLangBtn then if full then Ph.addLangBtn:Disable() else Ph.addLangBtn:Enable() end end
end

-- Rollen: drei Felder
function Build.roles(p)
    Label(p, L.PH_ROLES, 6, 0, "heading")
    Ph.roleInputs = {}
    for n, key in ipairs(ns.Whisper.ROLE_KEYS) do
        Label(p, L[ns.Whisper.ROLE_LOCALE[key]], 6, -32 - (n - 1) * 36)
        local e = Field(p, 160, 20, function(t) Ph.SetRoleWord(key, t) end)
        e:SetPoint("TOPLEFT", 120, -24 - (n - 1) * 36)
        Ph.roleInputs[key] = e
    end
end

function Fill.roles()
    local lang = Ph.Lang()
    for key, e in pairs(Ph.roleInputs or {}) do
        e:SetFieldText(ns.Lang.OwnText(lang, "roles", key))
        e:SetHintText(ns.Lang.RoleDefault(lang, key))
    end
end

-- Klassen: Form bei {klasse}, je Klasse ein Feld maennlich und weiblich
function Build.classes(p)
    local UI = Peon.UI
    Label(p, L.PH_CLASS_FORM, 6, -6)
    local form = UI.Dropdown(p, 190, function()
        return { { "char", L.PH_FORM_CHAR }, { "male", L.PH_FORM_MALE }, { "female", L.PH_FORM_FEMALE } }
    end, function() return ns.Lang.ClassForm(Ph.Lang()) end, function(v)
        ns.Lang.SetClassForm(Ph.Lang(), v)
        Ph.UpdateExample()
    end)
    form:SetPoint("TOPLEFT", 150, 0)
    UI.SetTooltip(form, { L.PH_CLASS_FORM, L.PH_CLASS_FORM_TIP })
    Ph.formDD = form
    Label(p, L.PH_COL_CLASS, 6, -36, "heading")
    Label(p, L.PH_COL_MALE, 130, -36, "heading")
    Label(p, L.PH_COL_FEMALE, 300, -36, "heading")
    Ph.classRows = {}
    for i, token in ipairs(ns.Lang.CLASSES) do
        local y = -50 - (i - 1) * 28
        local lbl = Label(p, ns.Window.Colored(ns.Window.ClassName(token), token), 6, y - 8)
        local m = Field(p, 160, 30, function(t) ns.Lang.SetOwn(Ph.Lang(), "classM", token, t) end)
        m:SetPoint("TOPLEFT", 124, y)
        local fe = Field(p, 160, 30, function(t) ns.Lang.SetOwn(Ph.Lang(), "classF", token, t) end)
        fe:SetPoint("TOPLEFT", 294, y)
        Ph.classRows[token] = { label = lbl, male = m, female = fe }
    end
end

function Fill.classes()
    local lang = Ph.Lang()
    Regen(Ph.formDD)
    for token, r in pairs(Ph.classRows or {}) do
        r.male:SetFieldText(ns.Lang.OwnText(lang, "classM", token))
        r.male:SetHintText(ns.Lang.ClassDefault(lang, token, false))
        r.female:SetFieldText(ns.Lang.OwnText(lang, "classF", token))
        r.female:SetHintText(ns.Lang.ClassDefault(lang, token, true))
    end
end

-- Aktivitaeten: Kategorie, Suche, nur fehlende, Liste mit Name und Kuerzel
function Ph.ActItems()
    local lang = Ph.Lang()
    local needle = (Ph.actFilter or ""):lower()
    local out = {}
    for _, id in ipairs(ns.Lang.ActivityIDs(Ph.actCat)) do
        local game = ns.Search.ActivityName(id)
        local name = ns.Lang.ActivityName(lang, id)
        local short = ns.Lang.ActivityShort(lang, id)
        local hit = needle == "" or game:lower():find(needle, 1, true) or name:lower():find(needle, 1, true)
            or short:lower():find(needle, 1, true)
        if hit and (not Ph.actMissing or ns.Lang.ActivityMissing(lang, id)) then out[#out + 1] = { id = id, game = game } end
    end
    return out
end

function Build.acts(p)
    local UI = Peon.UI
    local cat = UI.Dropdown(p, 150, function()
        local out = { { 0, L.PH_ACT_ALL } }
        for _, c in ipairs(ns.Search.Categories()) do out[#out + 1] = c end
        return out
    end, function() return Ph.actCat end, function(v) Ph.actCat = v; Fill.acts() end)
    cat:SetPoint("TOPLEFT", 0, 0)
    UI.SetTooltip(cat, { L.PH_ACT_CAT })
    Ph.actCatDD = cat
    local search = UI.SearchBox(p, 140, function(text) Ph.actFilter = text; Fill.acts() end)
    search:SetPoint("LEFT", cat, "RIGHT", 14, 0)
    Ph.actSearch = search
    local miss = UI.Check(p, L.PH_ACT_MISSING, false, function(on) Ph.actMissing = on and true or false; Fill.acts() end)
    miss:SetPoint("LEFT", search, "RIGHT", 12, 0)
    UI.SetTooltip(miss, { L.PH_ACT_MISSING, L.PH_ACT_MISSING_TIP })
    Ph.actMissCheck = miss
    Label(p, L.PH_COL_GAME, 6, -34, "heading")
    Label(p, L.PH_COL_FULL, 196, -34, "heading")
    Label(p, L.PH_COL_SHORT, 366, -34, "heading")
    local list = UI.ScrollList(p, {
        extent = Ph.ACT_ROW_H,
        create = function(row)
            row.game = UI.Text(row, "label", "", 180)
            row.game:SetPoint("LEFT", 6, 0)
            row.full = Field(row, 160, 40, function(t) if row.data then ns.Lang.SetOwn(Ph.Lang(), "acts", row.data.id, t) end end)
            row.full:SetPoint("LEFT", 190, 0)
            row.short = Field(row, 90, 20, function(t) if row.data then ns.Lang.SetOwn(Ph.Lang(), "short", row.data.id, t) end end)
            row.short:SetPoint("LEFT", 360, 0)
        end,
        init = function(row, data)
            local lang = Ph.Lang()
            row.game:SetText(data.game)
            row.full:SetFieldText(ns.Lang.OwnText(lang, "acts", data.id))
            row.full:SetHintText(ns.Lang.ActivityDefault(lang, data.id))
            row.short:SetFieldText(ns.Lang.OwnText(lang, "short", data.id))
            row.short:SetHintText(ns.Lang.ShortDefault(lang, data.id) or "")
        end,
    })
    list.box:SetPoint("TOPLEFT", 0, -52)
    list.box:SetPoint("BOTTOMRIGHT", -24, 0)
    if list.bar then
        list.bar:SetPoint("TOPLEFT", list.box, "TOPRIGHT", 6, 0)
        list.bar:SetPoint("BOTTOMLEFT", list.box, "BOTTOMRIGHT", 6, 4)
    end
    Ph.actList = list
end

function Fill.acts()
    Regen(Ph.actCatDD)
    if Ph.actList then
        Ph.actItems = Ph.ActItems()
        Ph.actList:SetData(Ph.actItems)
    end
end

-- Fuellwoerter
Ph.WORDS = { { "listAnd", "PH_WORD_AND" }, { "listMore", "PH_WORD_MORE" }, { "roleSep", "PH_WORD_SEP" } }
function Build.words(p)
    Label(p, L.PH_AREA_WORDS, 6, 0, "heading")
    Ph.wordInputs = {}
    for n, d in ipairs(Ph.WORDS) do
        Label(p, L[d[2]], 6, -32 - (n - 1) * 36)
        local e = Field(p, 160, 30, function(t) ns.Lang.SetOwn(Ph.Lang(), nil, d[1], t) end)
        e:SetPoint("TOPLEFT", 150, -24 - (n - 1) * 36)
        Ph.wordInputs[d[1]] = e
    end
    local tip = Peon.UI.Text(p, "sub", L.PH_WORDS_TIP, 440)
    tip:SetPoint("TOPLEFT", 6, -24 - #Ph.WORDS * 36 - 8)
end

function Fill.words()
    local lang = Ph.Lang()
    for key, e in pairs(Ph.wordInputs or {}) do
        e:SetFieldText(ns.Lang.OwnText(lang, nil, key))
        e:SetHintText("\"" .. (ns.Lang.WordDefault(lang, key) or "") .. "\"")
    end
end

-- Eigene Platzhalter (wie bis 0.8, Text fuer die gewaehlte Sprache)
function Build.own(p)
    local UI = Peon.UI
    Label(p, L.PH_OWN, 6, 0, "heading")
    local dd = UI.Dropdown(p, 180, function()
        local out = {}
        for i, v in ipairs(ns.Whisper.Vars()) do out[#out + 1] = { i, "{" .. v.name .. "}" } end
        if #out == 0 then out[1] = { 0, L.PH_NONE } end
        return out
    end, function() return Ph.sel or 0 end, function(v) Ph.Select(v) end)
    dd:SetPoint("TOPLEFT", 6, -22)
    Ph.varDD = dd
    local new = UI.Button(p, L.PH_NEW, 80, Ph.NewVar)
    new:SetPoint("LEFT", dd, "RIGHT", 10, 0)
    local del = UI.Button(p, L.PH_DELETE, 80, Ph.DeleteVar)
    del:SetPoint("LEFT", new, "RIGHT", 4, 0)
    Ph.delBtn = del

    Label(p, L.PH_NAME, 6, -64)
    local name = UI.Input(p, 160, { maxLetters = 20 })
    name:SetPoint("TOPLEFT", 62, -56)
    -- Name erst beim Verlassen des Feldes pruefen, sonst springt er beim Tippen
    local function SaveName(self)
        local saved = Ph.RenameVar(Ph.sel or 0, self:GetText())
        if saved then self:SetText(saved) end
        Ph.SyncControls()
    end
    name:HookScript("OnEditFocusLost", SaveName)
    name:HookScript("OnEnterPressed", SaveName)
    Ph.nameInput = name

    Label(p, L.PH_TEXT, 6, -100)
    local text = Field(p, 400, Ph.MAX_TEXT, function(t) Ph.SetVarText(Ph.sel or 0, t) end)
    text:SetPoint("TOPLEFT", 62, -92)
    Ph.textInput = text

    local hint = UI.Text(p, "sub", L.PH_HINT, 440)
    hint:SetPoint("TOPLEFT", 6, -132)
end

function Fill.own()
    Ph.Select(Ph.sel or 1)
end

---------------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------------
function Ph.Select(i)
    local vars = ns.Whisper.Vars()
    if #vars == 0 then i = 0 else i = math.max(1, math.min(#vars, i or 1)) end
    Ph.sel = i
    local v = vars[i]
    local lang = Ph.Lang()
    if Ph.nameInput then Ph.nameInput:SetText(v and v.name or "") end
    if Ph.textInput then
        Ph.textInput:SetFieldText(v and ns.Whisper.TextOf(v, lang) or "")
        -- ohne Text in dieser Sprache gilt der in Sprache des Spiels
        Ph.textInput:SetHintText(v and lang ~= ns.Lang.Game() and ns.Whisper.TextOf(v, ns.Lang.Game()) or "")
    end
    Ph.SyncControls()
end

function Ph.SyncControls()
    Regen(Ph.varDD)
    local has = ns.Whisper.Vars()[Ph.sel or 0] ~= nil
    for _, c in ipairs({ Ph.delBtn, Ph.nameInput, Ph.textInput }) do
        if c and c.Enable then if has then c:Enable() else c:Disable() end end
    end
end

function Ph.ShowArea(key)
    Ph.area = key
    for k, page in pairs(Ph.pages or {}) do page:SetShown(k == key) end
    for _, b in ipairs(Ph.areaBtns or {}) do
        if b.key == key then
            if b.LockHighlight then b:LockHighlight() end
        elseif b.UnlockHighlight then b:UnlockHighlight() end
    end
    if Ph.resetBtn then Ph.resetBtn:SetShown(ns.Lang.AREA_KEYS[key] ~= nil) end
    if Fill[key] then Fill[key]() end
    Ph.UpdateExample()
end

-- Beispiel unten: Standardvorlage fuer Gruppen in der gewaehlten Sprache
function Ph.UpdateExample()
    if not Ph.example then return end
    local lang = Ph.Lang()
    local list = ns.Whisper.Templates()
    local t = list[W().groupTpl or 0] or list[1]
    local text = t and ns.Whisper.TextOf(t, lang)
    local out = text and ns.Whisper.Fill(text, Ph.SampleCtx(), lang) or ""
    if #out > 120 then out = out:sub(1, 117) .. "..." end
    Ph.example:SetText(L.PH_EXAMPLE:format(out))
    Ph.exampleText = out
end

function Ph.ResetArea()
    ns.Lang.ResetArea(Ph.Lang(), Ph.area)
    Ph.ShowArea(Ph.area)
end

-- alles neu: Sprachen oben, Bereich, Beispiel
function Ph.Refresh()
    if not Ph.frame then return end
    Ph.Lang()
    Ph.RefreshLangs()
    -- alle leichten Bereiche fuellen, die Liste der Aktivitaeten nur, wenn sie zu sehen ist
    for _, k in ipairs({ "roles", "classes", "words", "own" }) do Fill[k]() end
    Ph.ShowArea(Ph.area or "overview")
end

function Ph.SetLang(lang)
    Ph.lang = lang
    Ph.Refresh()
end

function Ph.Create()
    if Ph.frame then return Ph.frame end
    local UI = Peon.UI
    local f = UI.Window("PeonWarhornPlaceholders", { title = L.PH_TITLE, width = Ph.WIDTH, height = Ph.HEIGHT, icon = "Interface\\Icons\\INV_Misc_Horn_01" })
    Ph.frame = f

    -- Bereiche links
    Ph.areaBtns = {}
    for i, d in ipairs(Ph.AREAS) do
        local b = UI.Button(f, L[d[2]], 130, function() Ph.ShowArea(d[1]) end)
        b.key = d[1]
        b:SetPoint("TOPLEFT", 20, -78 - (i - 1) * 28)
        Ph.areaBtns[i] = b
    end
    -- Inhalt rechts
    Ph.pages = {}
    for _, d in ipairs(Ph.AREAS) do
        local p = CreateFrame("Frame", nil, f)
        p:SetPoint("TOPLEFT", 170, -78)
        p:SetPoint("BOTTOMRIGHT", -18, 56)
        Build[d[1]](p)
        p:Hide()
        Ph.pages[d[1]] = p
    end
    -- unten: Beispiel und Zuruecksetzen
    local ex = UI.Text(f, "sub", "", Ph.WIDTH - 220)
    ex:SetPoint("BOTTOMLEFT", 22, 22)
    if ex.SetJustifyH then ex:SetJustifyH("LEFT") end
    Ph.example = ex
    local reset = UI.Button(f, L.PH_RESET_AREA, 160, function() Ph.ResetArea() end)
    reset:SetPoint("BOTTOMRIGHT", -18, 16)
    UI.SetTooltip(reset, { L.PH_RESET_AREA, L.PH_RESET_AREA_TIP })
    Ph.resetBtn = reset
    return f
end

function Ph.Open(area)
    ns.Whisper.InitDefaults()
    Ph.Create()
    if area then Ph.area = area end
    Ph.Refresh()
    if ns.Overlay and ns.Overlay.AboveWarhorn then ns.Overlay.AboveWarhorn(Ph.frame) end
    Ph.frame:Show()
end
