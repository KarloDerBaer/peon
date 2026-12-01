-- Peon_Bags - Extras.lua
-- Ab 0.12 (Konzept Peon_Bags_Bereiche_und_Design.md):
--   * Fusszeile: Standard nur das Gold, per Rechtsklick freie Plaetze je Taschenart, Haendlerwert, Marktwert aus
--     Broker und Waehrungen (footParts, footCurrencies)
--   * Menue der Schnellfilter (welche Knoepfe erscheinen)
--   * Bags-Profil: eigenes Profil fuer Bags je Charakter (Kern-API 30, Peon.Profiles.UseFor)
--   * Rueckfragen mit Namen fuer Bereiche und Profile

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod
if not mod then return end

local function Parts()
    if type(mod.db.footParts) ~= "table" then mod.db.footParts = { gold = true } end
    return mod.db.footParts
end

local function Currencies()
    if type(mod.db.footCurrencies) ~= "table" then mod.db.footCurrencies = {} end
    return mod.db.footCurrencies
end

local function Broker()
    local b = Peon.GetModule and Peon:GetModule("broker") or nil
    return (type(b) == "table" and type(b.ItemValue) == "function") and b or nil
end

-- Name einer Taschenart (Bits wie GetItemFamily), sonst "Spezial"
local FAMILIES = { [1] = "FAM_QUIVER", [2] = "FAM_AMMO", [4] = "FAM_SOUL", [8] = "FAM_LEATHER", [16] = "FAM_INSCRIPTION",
                   [32] = "FAM_HERB", [64] = "FAM_ENCHANT", [128] = "FAM_ENGINEER", [256] = "FAM_KEY", [512] = "FAM_GEM",
                   [1024] = "FAM_MINING" }
local function FamilyName(fam)
    for bit, key in pairs(FAMILIES) do
        if fam == bit then return L[key] end
    end
    return L.FAM_SPECIAL
end

local function SellPrice(id)
    local CI = rawget(_G, "C_Item")
    local fn = CI and CI.GetItemInfo or rawget(_G, "GetItemInfo")
    local r = { ns.Try(fn, id) }
    return tonumber(r[11]) or 0
end

local function CurrencyText(id)
    local CI = rawget(_G, "C_CurrencyInfo")
    local info = CI and ns.Try(CI.GetCurrencyInfo, id)
    if type(info) ~= "table" then return nil end
    local icon = info.iconFileID and ("|T" .. tostring(info.iconFileID) .. ":12:12:0:0|t ") or ""
    return icon .. tostring(info.quantity or 0)
end

-- Text der Fusszeile. bagIDs = Taschen fuer die freien Plaetze, extra = weitere Texte zu freien Plaetzen
-- (Reagenzien, Schluessel), buttons = Plaetze fuer den Wert. Rueckgabe: links, rechts
function ns.FooterText(bagIDs, extra, buttons)
    local parts = Parts()
    local left = {}
    if parts.free then
        local free, total, byFam, order = 0, 0, {}, {}
        for _, bag in ipairs(bagIDs or {}) do
            local n = ns.NumSlots(bag)
            if n > 0 then
                local fam = ns.BagFamily(bag)
                if fam == 0 then
                    free, total = free + ns.FreeSlots(bag), total + n
                else
                    local e = byFam[fam]
                    if not e then e = { free = 0, total = 0 } byFam[fam] = e order[#order + 1] = fam end
                    e.free, e.total = e.free + ns.FreeSlots(bag), e.total + n
                end
            end
        end
        left[#left + 1] = L.FREE:format(free, total)
        table.sort(order)
        for _, fam in ipairs(order) do
            left[#left + 1] = L.FREE_FAMILY:format(FamilyName(fam), byFam[fam].free, byFam[fam].total)
        end
        for _, e in ipairs(extra or {}) do left[#left + 1] = e end
    end
    if parts.vendor or parts.market then
        local vendor, market = 0, 0
        local broker = parts.market and Broker() or nil
        for _, b in ipairs(buttons or {}) do
            local info = b.peonInfo
            if info and ns.Num(info.itemID) then
                local n = info.stackCount or 1
                if parts.vendor and not info.hasNoValue then vendor = vendor + SellPrice(info.itemID) * n end
                if broker then
                    local ok, v = pcall(broker.ItemValue, broker, info.itemID, n)
                    if ok and ns.Num(v) then market = market + v end
                end
            end
        end
        if parts.vendor then left[#left + 1] = L.FOOT_VENDOR:format(ns.Money(vendor)) end
        if broker then left[#left + 1] = L.FOOT_MARKET:format(ns.Money(market)) end
    end
    for _, id in ipairs(Currencies()) do
        local t = CurrencyText(id)
        if t then left[#left + 1] = t end
    end
    local right = parts.gold and ns.Money(GetMoney and GetMoney() or 0) or ""
    return table.concat(left, "   "), right
end

local function Toggle(key)
    local p = Parts()
    p[key] = (not p[key]) or nil
    mod:Fire("CHANGED", "footParts")
end

local function ToggleCurrency(id)
    local list = Currencies()
    for i, v in ipairs(list) do
        if v == id then table.remove(list, i) mod:Fire("CHANGED", "footCurrencies") return end
    end
    list[#list + 1] = id
    mod:Fire("CHANGED", "footCurrencies")
end

local function HasCurrency(id)
    for _, v in ipairs(Currencies()) do if v == id then return true end end
    return false
end

-- Waehrungen des Charakters: { { id, name } }
function ns.CurrencyList()
    local out = {}
    local CI = rawget(_G, "C_CurrencyInfo")
    if not CI then return out end
    local n = ns.Try(CI.GetCurrencyListSize) or 0
    for i = 1, n do
        local info = ns.Try(CI.GetCurrencyListInfo, i)
        if type(info) == "table" and not info.isHeader and info.name then
            local id = info.currencyID
            if not ns.Num(id) and CI.GetCurrencyListLink and CI.GetCurrencyIDFromLink then
                id = ns.Try(CI.GetCurrencyIDFromLink, ns.Try(CI.GetCurrencyListLink, i))
            end
            if ns.Num(id) then out[#out + 1] = { id = id, name = info.name } end
        end
    end
    return out
end

function ns.FooterMenuItems(w)
    local function Item(key, text, disabled)
        return { text = text, disabled = disabled, checked = function() return Parts()[key] and true or false end,
                 fn = function() Toggle(key) end }
    end
    local items = {
        { title = L.FOOT_MENU },
        Item("free", L.FOOT_FREE),
        Item("vendor", L.FOOT_VENDOR_NAME),
        Item("market", L.FOOT_MARKET_NAME, Broker() == nil),
        Item("gold", L.FOOT_GOLD),
    }
    local sub = {}
    for _, c in ipairs(ns.CurrencyList()) do
        local id = c.id
        sub[#sub + 1] = { text = c.name, checked = function() return HasCurrency(id) end, fn = function() ToggleCurrency(id) end }
    end
    if #sub == 0 then sub[1] = { text = L.FOOT_NO_CURRENCY, disabled = true, fn = function() end } end
    items[#items + 1] = { text = L.FOOT_CURRENCIES, sub = sub }
    return items
end

---------------------------------------------------------------------------
-- Schnellfilter: welche Knoepfe erscheinen (Rechtsklick auf die Leiste)
---------------------------------------------------------------------------
function ns.FilterMenuItems(w)
    if type(mod.db.filterOff) ~= "table" then mod.db.filterOff = {} end
    local off = mod.db.filterOff
    local items = { { title = L.FILTER_MENU } }
    for _, f in ipairs(w:FilterList(true)) do
        local k = f.key
        items[#items + 1] = { text = f.text, checked = function() return not off[k] end, fn = function()
            off[k] = (not off[k]) or nil
            mod:Fire("CHANGED", "filterOff")
        end }
    end
    items[#items + 1] = { divider = true }
    items[#items + 1] = { text = L.FILTER_HIDE, fn = function()
        mod.db.filterBar = false
        mod:Fire("CHANGED", "filterBar")
        mod:Print(L.MSG_FILTER_HIDDEN)
    end }
    return items
end

---------------------------------------------------------------------------
-- Bags-Profil (ab 0.12, Kern-API 30): Bags nutzt fuer diesen Charakter ein eigenes Profil oder das von Peon
---------------------------------------------------------------------------
local function Profiles()
    local P = rawget(Peon, "Profiles")
    return (type(P) == "table" and type(P.UseFor) == "function") and P or nil
end
ns.ProfilesAvailable = function() return Profiles() ~= nil end

-- Text fuer Knopf und Optionen: "wie Peon (Standard)" oder der Name des eigenen Profils
function ns.ProfileLabel()
    local P = Profiles()
    if not P then return "" end
    local own = P.Override(mod)
    if own then return own end
    return L.PROFILE_FOLLOW:format(P.Current())
end

function ns.UseProfile(name)
    local P = Profiles()
    if not P then return false end
    if InCombatLockdown() then mod:Print(L.MSG_COMBAT_PROFILE) return false end
    local ok, res = P.UseFor(mod, name)
    if ok then
        mod:Print(res and L.MSG_PROFILE_OWN:format(res) or L.MSG_PROFILE_PEON:format(P.Current()))
    else
        mod:Print(L.MSG_PROFILE_FAIL)
    end
    if ns.OnProfileChanged then mod:Call("Profil", ns.OnProfileChanged) end
    return ok
end

function ns.ProfileMenuItems()
    local P = Profiles()
    if not P then return {} end
    local items = { { title = L.PROFILE_MENU } }
    items[#items + 1] = { text = L.PROFILE_FOLLOW:format(P.Current()), radio = function() return P.Override(mod) == nil end,
                          fn = function() ns.UseProfile(nil) end }
    for _, p in ipairs(P.List()) do
        local name = p.name
        items[#items + 1] = { text = name, radio = function() return P.Override(mod) == name end,
                              fn = function() ns.UseProfile(name) end }
    end
    items[#items + 1] = { divider = true }
    items[#items + 1] = { text = L.PROFILE_NEW, fn = function()
        if StaticPopup_Show then StaticPopup_Show("PEON_BAGS_PROFILE_NEW") end
    end }
    return items
end

---------------------------------------------------------------------------
-- Rueckfragen mit Namen (nur Eintraege in StaticPopupDialogs hinzufuegen)
---------------------------------------------------------------------------
if ns.NamePopup and type(rawget(_G, "StaticPopupDialogs")) == "table" then
    ns.NamePopup("PEON_BAGS_ZONE_RENAME", L.ZONE_RENAME_Q, function(id)
        local z = ns.ZoneByID(id)
        return z and z.name or ""
    end, function(text, id) ns.RenameZone(id, text) end)
    ns.NamePopup("PEON_BAGS_ZONE_NEW", L.ZONE_NEW_Q, function() return "" end, function(text)
        ns.AddZone(text)
    end)
    ns.NamePopup("PEON_BAGS_PROFILE_NEW", L.PROFILE_NEW_Q, function() return "" end, function(text)
        if strtrim(text or "") ~= "" then ns.UseProfile(text) end
    end)
end
