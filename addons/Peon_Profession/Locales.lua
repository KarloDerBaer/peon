-- Peon_Profession - Locales.lua
-- Allgemeine Texte (Fehler, Standardwerte) liefert der Peon-Kern (Peon.L)
local ADDON_NAME, ns = ...

local L = Peon.NewLocale()
ns.L = L

-- enUS (Standard)
L.TITLE          = "Professions"
L.DESC           = "Help with crafting, shopping, viewing and finding recipes, with prices from Peon Broker. Changes apply immediately."
L.HDR_MAIN       = "General"
L.MINIMAP        = "Show minimap button"
L.OPEN           = "Open window"
L.SLASH_HINT     = "Chat: /prof opens the window, /prof optionen this page, /prof vergessen reads the recipes again, /prof stellen counts the gathering spots, /prof freunde lists the recipes of friends and guild."
L.TOO_OLD        = "Peon is too old. Peon_Profession needs Peon 0.18 or newer."
L.MSG_COMBAT     = "Not during combat."

L.NO_PROFS       = "No profession learned yet."
L.SKILL          = "%s  %d / %d"

L.COL_RECIPE     = "Recipe"

L.LIST_NO_BROKER = "Shopping list needs Peon Broker 0.94 or newer."

L.LAUNCH_SKILL   = "Profession and skill"
L.MM_HINT        = "Left click: window, right click: options"

L.AREAS          = { "Codex", "Gathering", "Prices and shopping list", "Profession window", "Options" }

if GetLocale() == "deDE" then
    L.TITLE          = "Berufe"
    L.DESC           = "Hilfe beim Herstellen, Einkaufen, Ansehen und Finden von Rezepten, mit Preisen von Peon Broker. Änderungen wirken sofort."
    L.HDR_MAIN       = "Allgemein"
    L.MINIMAP        = "Minimap-Button zeigen"
    L.OPEN           = "Fenster öffnen"
    L.SLASH_HINT     = "Chat: /prof öffnet das Fenster, /prof optionen diese Seite, /prof vergessen liest die Rezepte neu, /prof stellen zählt die Sammelstellen, /prof freunde zeigt die Rezepte von Freunden und Gilde."
    L.TOO_OLD        = "Peon ist zu alt. Peon_Profession braucht Peon 0.18 oder neuer."
    L.MSG_COMBAT     = "Nicht im Kampf."

    L.NO_PROFS       = "Noch kein Beruf erlernt."
    L.SKILL          = "%s  %d / %d"

    L.COL_RECIPE     = "Rezept"

    L.LIST_NO_BROKER = "Die Einkaufsliste braucht Peon Broker 0.94 oder neuer."

    L.LAUNCH_SKILL   = "Beruf und Stufe"
    L.MM_HINT        = "Linksklick: Fenster, Rechtsklick: Optionen"

    L.AREAS          = { "Codex", "Sammelberufe", "Preise und Einkaufsliste", "Berufsfenster", "Optionen" }
end

-- ab 0.2.0: alle Berufe, Knopf im Berufsfenster
L.SHOW_ALL       = "All professions"
L.SHOW_ALL_HINT  = "Also shows professions you have not learned, to look at their recipes."
L.NOT_LEARNED_P  = "not learned"
L.TITLE_BTN      = "Open Peon Professions"
L.TITLE_BTN_TEXT = "Peon Profession"
L.TITLE_BUTTON   = "Button in the profession window title"
L.HDR_CRAFT_WIN  = "Profession window"

if GetLocale() == "deDE" then
    L.SHOW_ALL       = "Alle Berufe"
    L.SHOW_ALL_HINT  = "Zeigt auch Berufe, die du nicht gelernt hast, um ihre Rezepte anzusehen."
    L.NOT_LEARNED_P  = "nicht gelernt"
    L.TITLE_BTN      = "Peon Berufe öffnen"
    L.TITLE_BUTTON   = "Knopf in der Titelleiste des Berufsfensters"
    L.HDR_CRAFT_WIN  = "Berufsfenster"
end

-- ab 0.3.0: Wegpunkte (Books.lua)
L.WAYPOINT_SET  = "Waypoint set: %s"
L.WAYPOINT_NONE = "This place cannot be marked on the map."

if GetLocale() == "deDE" then
    L.WAYPOINT_SET  = "Wegpunkt gesetzt: %s"
    L.WAYPOINT_NONE = "Diese Stelle lässt sich nicht auf der Karte markieren."
end

-- ab 0.4.1: /prof vergessen, ab 0.8.0 Hinweise der Optionsseite
L.OPEN_HINT        = "Opens the Peon Professions window with the codex (also /prof)."
L.MINIMAP_HINT     = "Shows the Peon Profession button at the minimap."
L.TITLE_BUTTON_HINT = "Shows a button in the title bar of the profession window that opens the Peon Professions window."
L.FORGET_DONE      = "%d stored recipes of this character forgotten. They are read again when you open the profession window."

if GetLocale() == "deDE" then
    L.OPEN_HINT        = "Öffnet das Fenster Peon Berufe mit dem Codex (auch /prof)."
    L.MINIMAP_HINT     = "Zeigt den Knopf von Peon Profession an der Minimap."
    L.TITLE_BUTTON_HINT = "Zeigt in der Titelleiste des Berufsfensters einen Knopf, der das Fenster Peon Berufe öffnet."
    L.FORGET_DONE      = "%d gemerkte Rezepte dieses Charakters vergessen. Sie werden beim nächsten Öffnen des Berufsfensters neu gelesen."
end

-- ab 0.7.0: Alt + Klick in der Tasche (AltClick.lua)
L.ALTCLICK         = "Alt + click in bags: disenchant and pick locks"
L.ALTCLICK_TIP     = "Hold Alt and click an item in your bags: weapons and armor from green quality are disenchanted (Enchanting), locked boxes are picked (rogue), also in the 'Will not be traded' slot of the trade window. The tooltip shows what the click does."
L.ALTCLICK_HINT    = "Alt + click: %s"
L.ALTLOG_NONE      = "No Alt + click in a trade and no blocked action recorded yet."
L.ALTLOG_HEAD      = "Alt + click in trades and blocked actions (%d saved, newest last):"

if GetLocale() == "deDE" then
    L.ALTCLICK         = "Alt + Klick in der Tasche: entzaubern und Schlösser knacken"
    L.ALTCLICK_TIP     = "Alt halten und einen Gegenstand in der Tasche anklicken: Waffen und Rüstung ab grün werden entzaubert (Verzauberkunst), verschlossene Kassetten geknackt (Schurke), auch im Feld „Wird nicht gehandelt“ des Handelsfensters. Der Tooltip zeigt, was der Klick tut."
    L.ALTCLICK_HINT    = "Alt + Klick: %s"
    L.ALTLOG_NONE      = "Noch kein Alt + Klick im Handel und keine Sperre aufgezeichnet."
    L.ALTLOG_HEAD      = "Alt + Klick im Handel und Sperren (%d gespeichert, neueste unten):"
end
