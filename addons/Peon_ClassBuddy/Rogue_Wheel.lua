-- Peon_ClassBuddy - Rogue_Wheel.lua (Schurke, ab 0.8.0)
-- Mausrad in Verstohlenheit: Taschendiebstahl und Kopfnuss auf den Gegner unter der Maus (Konzept Abschnitt 11).
--
-- Zwei unsichtbare sichere Knoepfe (Makrotext mit @mouseover), je Richtung des Mausrads einer. Ein sicherer Rahmen
-- belegt das Mausrad nur in Verstohlenheit (Zustand [stealth]) und gibt es danach wieder frei, auch im Kampf: Das
-- macht Blizzards eigener Code, ein Addon duerfte im Kampf keine Tasten umlegen. Ausserhalb der Verstohlenheit
-- zoomt das Rad wie gewohnt.
-- Strg + Mausrad zoomt in Verstohlenheit. Hat der Spieler dort schon selbst etwas belegt, bleibt seine Belegung.

local ADDON_NAME, ns = ...
local mod = ns.mod
local L = ns.L

local W = {}
ns.Wheel = W

-- Rang 1 genuegt: Gewirkt wird ueber den Namen, das Spiel nimmt den hoechsten Rang.
local SPELLS = { pick = 921, sap = 6770 }
local DIRS = {
    { key = "wheelUp",   bind = "MOUSEWHEELUP",   name = "PeonClassBuddyWheelUp",   zoom = "CAMERAZOOMIN",  id = "up" },
    { key = "wheelDown", bind = "MOUSEWHEELDOWN", name = "PeonClassBuddyWheelDown", id = "down" },
}

-- Laeuft in Blizzards geschuetzter Umgebung, darum ohne Zugriff auf unseren Code. Alles Noetige steht in Attributen.
local ON_STATE = [[
    self:ClearBindings()
    if newstate ~= "on" then return end
    local up, down = self:GetAttribute("wheel-up"), self:GetAttribute("wheel-down")
    if up then
        self:SetBindingClick(true, "MOUSEWHEELUP", up, "LeftButton")
        if self:GetAttribute("zoom-up") then self:SetBinding(true, "CTRL-MOUSEWHEELUP", "CAMERAZOOMIN") end
    end
    if down then
        self:SetBindingClick(true, "MOUSEWHEELDOWN", down, "LeftButton")
        if self:GetAttribute("zoom-down") then self:SetBinding(true, "CTRL-MOUSEWHEELDOWN", "CAMERAZOOMOUT") end
    end
]]

local active, waiting, missing = false, false, false
local frame
local buttons = {}

local function SpellName(id)
    local name
    if C_Spell and C_Spell.GetSpellName then
        name = C_Spell.GetSpellName(id)
    elseif rawget(_G, "GetSpellInfo") then
        name = GetSpellInfo(id)
    end
    if Peon.IsSecret(name) or type(name) ~= "string" or name == "" then return nil end
    return name
end

function W.Macro(kind)
    local name = SPELLS[kind] and SpellName(SPELLS[kind])
    return name and ("/cast [@mouseover,harm,nodead] " .. name) or nil
end

local function Create()
    if frame then return end
    frame = CreateFrame("Frame", "PeonClassBuddyWheel", UIParent, "SecureHandlerStateTemplate")
    frame:SetAttribute("_onstate-peonwheel", ON_STATE)
    for _, d in ipairs(DIRS) do
        local b = CreateFrame("Button", d.name, UIParent, "SecureActionButtonTemplate")
        b:RegisterForClicks("AnyUp", "AnyDown")
        b:SetAttribute("useOnKeyDown", false)
        buttons[d.id] = b
    end
end

-- Einstellungen uebernehmen. Im Kampf gesperrt, dann nach dem Kampf.
function W.Apply()
    if not active then return end
    if InCombatLockdown() then waiting = true return end
    waiting, missing = false, false
    Create()
    local db = mod.db
    UnregisterStateDriver(frame, "peonwheel")
    frame:SetAttribute("state-peonwheel", "off")   -- gibt das Mausrad frei
    local any = false
    for _, d in ipairs(DIRS) do
        local kind = db.wheelOn and db[d.key] or "none"
        local text = W.Macro(kind)
        if kind ~= "none" and not text then missing = true end
        local b = buttons[d.id]
        b:SetAttribute("type", text and "macro" or nil)
        b:SetAttribute("macrotext", text)
        frame:SetAttribute("wheel-" .. d.id, text and d.name or nil)
        local own = GetBindingAction and GetBindingAction("CTRL-" .. d.bind) or ""
        frame:SetAttribute("zoom-" .. d.id, (own == nil or own == "") and true or nil)
        any = any or text ~= nil
    end
    if any then RegisterStateDriver(frame, "peonwheel", "[stealth] on; off") end
end

-- /peon classbuddy mausrad
function W.Toggle()
    if not active then return mod:Print(L.PO_NOT_ROGUE) end
    mod.db.wheelOn = not mod.db.wheelOn
    mod:Fire("CHANGED", "wheelOn")
    if mod.page and mod.page.Refresh then mod.page:Refresh() end
    mod:Print(mod.db.wheelOn and L.WH_MSG_ON or L.WH_MSG_OFF)
end

mod:On("LOGIN", function()
    if ns.PlayerClass() ~= "ROGUE" then return end
    active = true
    W.Apply()
    mod:RegisterEvent("SPELLS_CHANGED", function() if missing then W.Apply() end end)
end)
mod:On("CHANGED", function(key)
    if key == nil or type(key) ~= "string" or key:find("^wheel") then W.Apply() end
end)
mod:On("RESET", function() W.Apply() end)
mod:On("COMBAT_END", function() if waiting then W.Apply() end end)
