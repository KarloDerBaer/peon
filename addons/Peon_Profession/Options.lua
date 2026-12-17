-- Peon_Profession - Options.lua
-- Optionsseite unter Einstellungen > AddOns > Peon > Profession (Kern-Bausteine). Ab 0.8.0 nach dem Leitfaden fuer
-- Einstellungen. Kosten und Gewinn im Berufsfenster stellt man nur im Zahnrad am Block ein (Craft.lua), die Pruefung
-- laeuft ueber /prof pruefen.
-- Ab 0.12.0 (Guides entfernt, KarloDerBaer 17.12.2026) ohne Ton bei Meilensteinen und ohne Guide-Leiste. Damit fiel
-- der Reiter Anzeige weg, die Seite hat keine Reiter mehr.

local ADDON_NAME, ns = ...
local L = ns.L
local mod = ns.mod

function ns.CreateOptions()
    local page = mod:NewOptionsPage({ desc = L.DESC, tipHints = true })   -- Hinweise als Tooltip (Kern-API 29)

    local left = page:Column(16, -60)
    page:Add(left, page:Button(L.OPEN, function() ns.Window.Open() end, L.OPEN_HINT), 16)
    page:Add(left, page:Header(L.HDR_MAIN), 6)
    page:Add(left, page:Check("minimapShow", L.MINIMAP, L.MINIMAP_HINT), 4)
    page:Add(left, page:Check("showAll", L.SHOW_ALL, L.SHOW_ALL_HINT), 4)
    page:Add(left, page:Check("altClick", L.ALTCLICK, L.ALTCLICK_TIP))   -- ab 0.7.0

    local right = page:Column(330, -60)
    page:Add(right, page:Header(L.HDR_CRAFT_WIN), 6)
    page:Add(right, page:Check("titleButton", L.TITLE_BUTTON, L.TITLE_BUTTON_HINT), 16)
    -- ab 0.15.0: Abklingzeiten (Cooldowns.lua)
    page:Add(right, page:Header(L.HDR_CD), 6)
    page:Add(right, page:Check("cdWarn", L.CD_WARN, L.CD_WARN_HINT), 4)
    page:Add(right, page:Check("cdWarnAlts", L.CD_WARN_ALTS, L.CD_WARN_ALTS_HINT), 4)
    page:Add(right, page:Check("cdCenter", L.CD_CENTER, L.CD_CENTER_HINT))

    page:AddResetButton(L.SLASH_HINT, left, right)
    page:Register()
    return page
end
