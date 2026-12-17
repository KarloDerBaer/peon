# Peon_Profession: Verlauf der Versionen

Neueste Version oben. Den aktuellen Stand (Dateien, Einstellungen, Befehle) zeigt `docs/projekt/Peon_Stand.md`.

## 0.20.0

Kurz: Kannst du eine Zutat selbst herstellen und ist das günstiger als kaufen, rechnet der Gewinn jetzt mit diesen Kosten. In der Materialliste steht dann als Quelle „Selbst“.
Kurz: Die Rezeptnamen in der Liste haben wieder ihre normale Farbe. Das Färben nach Gewinn kannst du im Zahnrad einschalten.

- 0.20.0 (17.12.2026, Wunsch KarloDerBaer):
  - **Behoben, selbst herstellbare Zutaten in der Rechnung** (`Craft.CraftUnit`): Bisher zählte für jede Zutat nur der Kaufpreis (Händler oder AH). Kann der Charakter die Zutat im offenen Beruf herstellen, rechnet Profession ihre Kosten aus den Kaufpreisen ihrer Zutaten, auch über mehrere Stufen (höchstens 3, Kreise werden abgebrochen). Ist das günstiger oder gibt es keinen Kaufpreis, zählt es, mit Quelle „Selbst“ und einer Zeile im Tooltip. Das gilt für Block, Rezeptliste und Goldmünze.
  - **Geändert, Rezeptnamen in normaler Farbe** (`craftListColor`, Standard aus): Seit der Spalte Gewinn ist das Färben eine Einstellung im Zahnrad („Rezeptnamen nach Gewinn färben“).
  - **Behoben, Überschriften weiter zweizeilig** (`Craft.CatLabel`): Die Schrift der Überschrift wird jetzt auch gefunden, wenn sie nicht `Label` heißt (längster Text der Zeile oder ihrer Teile). `/prof pruefen` zeigt dazu eine Zeile „Ueberschrift“.
  - Tests: normale Farbe, Herstellkosten, Quelle Selbst, Tooltip, teurer selbst hergestellt, Kreis (`test_profession.lua`).

## 0.19.0

Kurz: In der Rezeptliste steht der Gewinn wieder rechts in einer eigenen Spalte. Die Liste ist dafür etwas breiter, die Namen enden vor dem Betrag.
Kurz: Lange Überschriften in der Rezeptliste bleiben einzeilig. Passt eine nicht, wird ihre Schrift etwas kleiner, statt umzubrechen oder abgeschnitten zu werden.

- 0.19.0 (17.12.2026, Wunsch KarloDerBaer):
  - **Geändert, Spalte Gewinn** (`Craft.DecorateRow`): Der Betrag steht wieder immer rechts in der Zeile, nicht mehr nur beim Überfahren (so seit 0.12.0). Der Name bleibt nach Gewinn gefärbt und endet vor dem Betrag. Die Einstellung „Rezeptnamen nach Gewinn färben“ heißt jetzt „Spalte Gewinn in der Rezeptliste“.
  - **Neu, breitere Rezeptliste** (`Craft.WidenList`, `Craft.LIST_EXTRA` = 60): Liste und Berufsfenster werden um die Spalte breiter, das Formular rechts rückt mit. Setzt das Spiel die Breite neu (Reiterwechsel), stellt der Takt sie wieder her. Mit ausgeschalteter Spalte gelten die alten Breiten.
  - **Behoben, Überschriften der Rezeptliste** (`Craft.FitCategory`): Lange Namen brachen erst in zwei Zeilen um, die über den Rahmen ragten, und wurden kurz danach auf eine Zeile abgeschnitten. Jetzt sind sie immer einzeilig, passt der Name nicht, wird die Schrift kleiner (höchstens auf 70 %).
  - Tests: Betrag immer sichtbar, Name endet davor, Überschrift einzeilig und kleiner, Untergrenze, breitere Liste auch nach neuer Breite des Spiels, aus mit alten Breiten (`test_profession.lua`).

## 0.18.0

Kurz: Der Doppelklick zum Rezept geht jetzt auch auf die Bilder unter „Reagenzien“ oben im Berufsfenster.
Kurz: Nach dem Sprung bringt dich der Pfeil oben im Block „Peon Berufe“ neben dem Zahnrad zurück zum vorigen Rezept.

- 0.18.0 (17.12.2026, Wunsch KarloDerBaer):
  - **Neu, Doppelklick auf die Bilder unter Reagenzien** (`Craft.HookSlots`, `Craft.ReagentSlots`, `Craft.SlotItem`): Die Plätze aus `form.reagentSlots` (sonst Kinder des Reagenzien-Bereichs mit Bild) werden einmal eingehakt. Die Zutat wird beim Klick gelesen, weil das Spiel die Plätze für andere Rezepte wiederverwendet. Nur die linke Maustaste zählt, der Tooltip des Bildes nennt den Doppelklick.
  - **Neu, Knopf Zurück** (`Craft.Back`, `Craft.back`): Jeder Sprung merkt sich das bisherige Rezept (höchstens 20). Der Pfeil links vom Zahnrad erscheint nach einem Sprung, sein Tooltip nennt das Rezept. Mehrmals zurück geht Schritt für Schritt. Beim Schließen des Berufsfensters wird die Liste vergessen.
  - Tests: Zurück und wieder verschwinden, Bild eingehakt, Rechtsklick springt nicht, Doppelklick auf das Bild, Fenster zu (`test_profession.lua`).

## 0.17.0

Kurz: Im Berufsfenster springst du mit einem Doppelklick auf eine Zutat direkt zu ihrem Rezept, wenn du sie selbst herstellen kannst.

- 0.17.0 (17.12.2026, Wunsch KarloDerBaer):
  - **Neu, Sprung zum Rezept einer Zutat** (`Craft.RowClick`, `Craft.RecipeOf`, `Craft.JumpTo`): Doppelklick auf eine Zeile der Materialliste wählt das Rezept des offenen Berufs, das diese Zutat herstellt. Gewählt wird über die Rezeptliste mit Bildlauf dorthin, steht es dort nicht (Suche, Filter), über die Seite, zuletzt über `C_TradeSkillUI.OpenRecipe`. Der Tooltip der Zutat nennt den Doppelklick, wenn es ein Rezept gibt.
  - Tests: Rezept zur Zutat, Tooltip, kein Sprung ohne Rezept oder bei langsamen Klicks, Sprung über die Liste und über die Seite (`test_profession.lua`).

## 0.16.0

Kurz: Im Berufsfenster läuft der Block „Peon Berufe“ nicht mehr über die Knöpfe „Erstellen“. Alles unter der Zeile mit dem Titel scrollt jetzt gemeinsam, auch Kosten, Ertrag und Gewinn, die Scrollleiste nutzt die ganze Höhe.

- 0.16.0 (17.12.2026, Wunsch KarloDerBaer):
  - **Behoben, Block über den Knöpfen** (`Craft.FitBody`): Bisher lagen Ergebniszeile, Hinweis, Kopf der Materialliste und Spaltenköpfe fest über dem Bildlauf. Blieb darunter weniger Platz als drei Zeilen, galten trotzdem drei Zeilen, und der Block lief bei Rezepten mit vielen Reagenzien über „Alle erstellen“ und „Erstellen“. Jetzt endet der Block immer knapp über den Knöpfen.
  - **Geändert, Bildlauf über den ganzen Block** (`Craft.LayoutBody`, `Craft.BODY_TOP`): Kosten, Ertrag, Gewinn, Hinweis, „Material“, Spaltenköpfe, Zeilen und Gesamt liegen in einem Bereich mit Bildlauf direkt unter der Titelzeile. Fest bleibt nur die Titelzeile mit Einkaufsliste, Rezept listen und Zahnrad. Mit Scrollleiste wird der Inhalt schmaler gelegt, damit nichts unter der Leiste liegt.
  - Tests: alles unter der Titelzeile im Bildlauf, Block endet bei wenig Platz über den Knöpfen, schmalerer Inhalt mit Scrollleiste, zugeklappt (`test_profession.lua`).

## 0.15.0

Kurz: Neu im Fenster Peon Berufe: Der Knopf „Abklingzeiten“ neben „Rezepte“ und „Farming“ zeigt für alle deine Charaktere, wann Rezepte mit Abklingzeit (zum Beispiel Transmutationen) wieder bereit sind.
Kurz: Wird ein Rezept wieder bereit, meldet Profession es im Chat mit Ton, auch für Twinks. In den Einstellungen geht die Meldung zusätzlich in der Bildschirmmitte.

- 0.15.0 (17.12.2026, Konzept `Peon_Profession_Cooldowns.md`, KarloDerBaer):
  - **Neu, Abklingzeiten erkennen** (`Cooldowns.lua`): beim Lesen des Berufsfensters (`C_TradeSkillUI.GetRecipeCooldown`, Dauer aus `GetSpellBaseCooldown`), nach dem Herstellen (alle Rezepte mit Abklingzeit des Charakters, so stimmen geteilte Abklingzeiten) und beim Einloggen (Abklingzeit des Zaubers). Gespeichert als Uhrzeit für das ganze Konto (`cdRecipes`, `cds`).
  - **Neu, Abklingzeiten im Fenster** (dritter Knopf in der Leiste des Codex, `codexMode` „cooldowns“, seit 0.12.0 hat das Fenster keine Reiter mehr): je Rezept und Charakter eine Zeile mit Beruf, Dauer, Bereit (bereit, in 38 Min., um 15:40, morgen 09:15, unbekannt) und einem Knopf für die Meldung (`cdBell`). Bereite oben.
  - **Neu, Meldung** (`Cooldowns.Check`, alle 30 Sek.): Chatzeile mit dem Ton der Bereitschaftsabfrage, auch für Twinks. Beim Einloggen fasst Profession mehrere zusammen. Einstellungen unter Allgemein: Meldung (an), Auch für Twinks (an), Zusätzlich in der Bildschirmmitte (aus).
  - **Neu, Schnittstelle für Broker:** `mod:Cooldown(r)`, `mod:CraftsUntil(r, bis, nurIch)`. `mod:RecipeFor` liefert zusätzlich `names` (ohne Regelsatz), `profName` und `cd`.
  - **Neu, `/prof pruefen`** nennt die Funktionen des Spiels für Abklingzeiten und die Werte der bekannten Rezepte. `/prof vergessen` nimmt auch die Abklingzeiten des Charakters heraus.
  - Tests: `test_profession.lua` (Erkennen, Uhrzeit, Twinks, CraftsUntil, Texte, Meldung mit Glocke und Twinks, Knopf im Codex, Prüfung, vergessen).

## 0.14.0

Kurz: Der Haken „Einkaufsliste“ im Berufsfenster sieht jetzt genauso aus wie „Rezept listen“ daneben.

- 0.14.0 (17.12.2026, Wunsch KarloDerBaer):
  - **Geändert, Aussehen des Hakens Einkaufsliste** (`Craft.StyleListCheck`): Größe, Bilder des Kastens und Schrift samt Farbe und Abstand der Beschriftung kommen einmal von Forevers Haken „Rezept listen“. Ohne diesen Haken bleibt das bisherige Aussehen.
  - Tests: Aussehen übernommen (`test_profession.lua`).

## 0.13.0

Kurz: Im Berufsfenster steht der Haken „Rezept listen“ jetzt oben neben „Einkaufsliste“. Der Hinweis „Herstellen bringt mehr“ steht über der Materialliste, und die Materialliste klappst du mit einem Klick auf und zu.

- 0.13.0 (17.12.2026, Wünsche von KarloDerBaer):
  - **Geändert, Haken „Rezept listen“ in der Titelzeile des Blocks** (`Craft.FindListButton`, `Craft.PlaceListButton`, `Craft.RestoreListButton`): Forevers Haken lag unten im Rezept und wurde von der Materialliste überdeckt. Er rückt hinter „Einkaufsliste“. Gefunden wird er als sichtbarer Haken unter den Reagenzien, nur sein Anker ändert sich. Ist der Block aus, kommt er an den alten Platz zurück. Die Scrollbar richtet sich nicht mehr nach ihm.
  - **Geändert, Hinweis über der Materialliste:** „Herstellen bringt mehr“ oder „Material verkaufen bringt mehr“ steht jetzt unter Kosten, Ertrag, Gewinn und scrollt nicht mit. Die Höhe richtet sich nach dem Umbruch, vorher konnte ein zweizeiliger Hinweis überstehen.
  - **Neu, Materialliste auf- und zuklappbar** (`craftMatOpen`, Standard zu): Kopfzeile „Material (Anzahl)“ mit Plus und Minus, zugeklappt steht rechts die Summe der Kosten. Die Wahl wird gemerkt.
  - Tests: zugeklappt mit Summe, Klick klappt auf, Hinweis über der Liste, Haken hinter Einkaufsliste und zurück (`test_profession.lua`).

## 0.12.0

Kurz: Die Guides zum Leveln der Berufe sind entfernt. Profession hilft jetzt beim Herstellen, Einkaufen, Ansehen und Finden von Rezepten. Das Fenster Peon Berufe zeigt den Codex.
Kurz: Im Berufsfenster scrollt die Materialliste jetzt, statt über die Knöpfe zu laufen. In der Rezeptliste sind die Namen nach Gewinn gefärbt, den Betrag siehst du, wenn du mit der Maus über das Rezept fährst.

- 0.12.0 (17.12.2026, Entscheidung und Wünsche KarloDerBaer):
  - **Entfernt, Guides:** Reiter Guide und Route, Zielstufe und die Knöpfe „Auf Einkaufsliste: Schritt“ und „bis Ziel“ (`Guide.lua`, `Window.lua`). Das Fenster hat keine Reiter mehr und zeigt den Codex.
  - **Entfernt, Reiter Material und Verlauf** (`History.lua`, in `Prices.lua` Vorrat, Verlauf und Einkaufsliste). Beide rechneten über den Plan bis zur Zielstufe.
  - **Entfernt, Leiste über dem Berufsfenster** mit dem nächsten Rezept des Guides und die Einstellung dazu (`CraftBar.lua`). Der Knopf „Peon Profession“ in der Titelleiste bleibt.
  - **Entfernt, grüner Pfeil** am Rezept des Guides in der Rezeptliste mit Schalter im Zahnrad (`Craft.lua`, `Media\guide_arrow.tga`, `scripts/profession_media.js`).
  - **Entfernt, Ton und Chatzeile bei Meilensteinen** und damit der Reiter Anzeige der Einstellungen (`Measure.lua`, `Options.lua`).
  - **Entfernt, Messungen** von Farben und Punkten je Rezept und `/prof messungen` (`Measure.lua`).
  - **Entfernt, Hinweise auf Bücher für den Rang Experte** (`Books.lua`). Wegpunkte für den Codex bleiben.
  - **Geändert, Codex-Daten:** Rezepte mit Lernstufe und Material sowie Gebiete für Erze, Kräuter und Leder stehen jetzt in `CodexData.lua` (vorher `Routes.lua`), ohne Mengen zum Leveln. In Farming heißt die Quelle „ab Stufe …“ statt „Guide ab …“, im Rezept-Tooltip „Gibt Punkte ab etwa …“.
  - **Geändert:** `mod:Step` liefert immer nil. Gespeicherte Werte der Guides (Zielstufen, Messungen, Einstellungen) bleiben ungenutzt liegen.
  - **Behoben, Materialliste lief aus dem Fenster** (`Craft.BlockRoom`, `Craft.FitBody`): Bei Rezepten mit vielen Materialien schob der Block unter den Reagenzien seine Zeilen über die Knöpfe „Erstellen“ und „Alle erstellen“. Zeilen, Gesamt und Hinweis liegen jetzt in einem Bereich mit Bildlauf. Reicht der Platz bis zu den Knöpfen nicht, bekommt er eine Scrollbar. Ergebniszeile und Spaltenköpfe bleiben stehen.
  - **Behoben, Nummer statt Name beim Material** (`Craft.MatLabel`, `Craft.OnItemInfo`): Kannte das Spiel einen Gegenstand noch nicht, blieb „#Nummer“ stehen. Sobald das Spiel den Namen nachlädt (`GET_ITEM_INFO_RECEIVED`), zeichnet sich der Block neu, ohne alles neu zu rechnen.
  - **Geändert, Gewinn in der Rezeptliste** (`Craft.NameColor`, `Craft.DecorateRow`, Wahl KarloDerBaer): Der Betrag rechts überdeckte lange Rezeptnamen. Jetzt ist der Name gefärbt (grün Gewinn, rot Verlust, orange: Material zu verkaufen bringt mehr), der Betrag erscheint nur, solange die Maus über der Zeile ist, und der Name endet dann vor dem Betrag. Welche Rezepte gefärbt werden, bestimmen die Einstellungen wie bisher. Ausgeschaltet bekommt der Name seine Farbe vom Spiel zurück. Der Haken heißt jetzt „Rezeptnamen nach Gewinn färben“.
  - Tests: Guide, Leiste, Pfeil und Meilensteine sind weg, Codex-Daten gültig, Verhütten bleibt im Codex, Optionsseite ohne Reiter, Scrollbar nur bei zu wenig Platz, Knopf neben dem Block zählt nicht, Name nachgeladen ohne Neurechnung, Farbe, Betrag beim Überfahren, Farbe zurück beim Ausschalten (`test_profession.lua`).

## 0.11.0

Kurz: Im Berufsfenster steht jetzt ein Haken „Einkaufsliste“. Er zeigt, ob das Rezept auf deiner Einkaufsliste in Peon Broker steht. Die Menge stellst du in Broker ein.

- 0.11.0 (16.12.2026, Konzept `Peon_Broker_Einkaufsliste_Rezept.md` Abschnitt 7.4, KarloDerBaer):
  - **Geändert, Haken Einkaufsliste statt Knopf „Auf Einkaufsliste“** (`Craft.SetOnList`, `Craft.OnList`): Anhaken legt das Rezept mit Menge 0 in Broker an, abhaken nimmt es samt Menge wieder herunter. Braucht Broker ab 0.189 (`HasOrder`, `RemoveOrder`), sonst fehlt der Haken.
  - **Entfernt, Menü 1, 5, 10, 20** und der Rückfall auf die Liste „Material“ für ältere Broker (`Craft.ToList`, `Craft.ListMenu`).
  - **Entfernt, Haken Twinks am Block.** Für die Einkaufsliste gilt er je Rezept in Broker. Für die Rechnung im Berufsfenster bleibt „Twinks“ im Zahnrad.
  - Tests: Haken an und aus, Auftrag ohne Anzahl, ohne passenden Broker kein Haken (`test_profession.lua`).

## 0.10.0

Kurz: Peon Broker erfährt jetzt, welche Zutaten deine Charaktere selbst herstellen können.

- 0.10.0 (16.12.2026, Konzept `Peon_Broker_Einkaufsliste_Rezept.md` Bauabschnitt 2, KarloDerBaer):
  - **Neu, `mod:RecipeFor(itemID)` (`Codex.RecipeFor`):** Rezept für einen Gegenstand aus den erlernten Rezepten aller eigenen Charaktere (Codex), mit Zutaten, Menge je Herstellung und „Rezept bei“. Ein Rezept des eingeloggten Charakters geht vor. Verzeichnis nach Ergebnis (`Codex.byOut`), neu gebaut nach dem Lesen der Rezepte und nach `/prof vergessen`.
  - Tests: Rezept des Charakters, eines Twinks, ohne Zutaten (`test_profession.lua`).

## 0.9.0

Kurz: „Auf Einkaufsliste“ im Berufsfenster legt jetzt einen Auftrag in Peon Broker an. Du findest ihn dort im Reiter Listen unter „Nach Rezept“.

- 0.9.0 (16.12.2026, Konzept `Peon_Broker_Einkaufsliste_Rezept.md`, KarloDerBaer):
  - **Geändert, Auf Einkaufsliste (`Craft.ToList`, `Craft.ToOrder`):** Mit Broker ab 0.183 entsteht ein Auftrag (Rezept, Ergebnis, Zutaten je Herstellung, Anzahl 1, 5, 10 oder 20) über `broker:AddOrder`. Mit einem älteren Broker kommt das fehlende Material wie bisher auf die Liste „Material“.
  - Tests: Auftrag statt Liste (`test_profession.lua`).

## 0.8.2

Kurz: Profession zeichnet jetzt Alt + Klick im Handelsfenster auf. So lässt sich ein seltener Fehler an der Aktionsleiste auswerten, falls er wieder auftritt. `/prof altklick` zeigt die Aufzeichnung.

- 0.8.2 (13.12.2026, Fehlerbericht `ADDON_ACTION_BLOCKED` mit `MainActionBar:SetPointBase()`):
  - **Neu, Aufzeichnung (`AltClick.lua`):** Verdacht ist Alt + Klick auf das Feld „Wird nicht gehandelt“. Dort wählt Profession das Feld nach dem Zauber direkt über `ClickTargetTradeButton` als Ziel. Der Zauber beginnt dann im Namen von Profession, und im Kampf sperrt das Spiel danach Blizzards Aktionsleiste. Der Fehler trat bisher nur einmal auf, darum bleibt der Ablauf vorerst gleich (Entscheidung KarloDerBaer). Aufgezeichnet werden jeder Klick im Handel (Ziel gewählt, Zauber wartete auf ein Ziel, Kampf, Begleiter im Kampf) und jede Sperre für Profession mit dem Abstand zum letzten Klick im Handel. Höchstens 20 Einträge in `PeonProfessionDB.altLog`, Ausgabe mit `/prof altklick`.
  - Tests: `test_profession.lua` (Klick, Sperre, Zauber wartet nicht, Grenze, Befehl).

## 0.8.1

Kurz: Das Berufsfenster öffnet sich ohne Ruckeln, und das Spiel wird nicht mehr langsam, solange es offen ist.

- 0.8.1 (13.12.2026, Fehlerberichte zu Ruckeln und „script ran too long“ im Berufsfenster):
  - **Behoben, Dauerrechnung bei offenem Berufsfenster (`Craft.DecorateRow`, `Craft.asked`):** Zeigte die Rezeptliste ein Rezept, das das Spiel beim Lesen nicht meldet, las Profession alle 0,5 Sekunden alle Rezepte neu und rechnete Kosten und Gewinn für den ganzen Beruf neu. Jetzt liest es je Rezept nur einmal nach, bis das Fenster neu aufgeht.
  - **Geändert, Zwischenspeicher je Rechnung (`Craft.Compute`, `Craft.memo`):** Kaufpreis, Wert und eigene Kosten eines Materials fragt Profession je Rechnung nur einmal bei Broker und Ledger ab. Echte Daten Ingenieurskunst (77 Rezepte, 218 Materialzeilen, 82 verschiedene): vorher 93 ms je Rechnung, mit Zwischenspeicher 39 ms, zusammen mit Ledger 0.19.2 noch 16 ms (gemessen außerhalb des Spiels). Ergebnis gleich für alle 185 Rezepte von sieben Berufen.
  - **Geändert, kein doppeltes Lesen (`Craft.ReadAll`, `Measure.readAt`):** Hat Measure denselben Beruf gerade gelesen, liest das Berufsfenster nicht gleich noch einmal.
  - Tests: einmal je Material und Rechnung, unbekanntes Rezept wird einmal nachgelesen, Lesen von Measure wird genutzt (`test_profession.lua`).

## 0.8.0

Kurz: Die Einstellungen sind aufgeräumt und haben zwei Reiter: Allgemein und Anzeige. Erklärungen stehen im Tooltip, wenn du mit der Maus auf eine Einstellung zeigst.
Kurz: Kosten und Gewinn im Berufsfenster stellst du nur noch über das Zahnrad am Berufsfenster ein. Beim Auswählen des Meilenstein-Tons hörst du ihn gleich.

- 0.8.0 (25.11.2026, Leitfaden für Einstellungen, Aufteilung von KarloDerBaer freigegeben):
  - **Geändert:** Optionsseite mit den Reitern Allgemein (Fenster öffnen, Minimap, alle Berufe, Alt + Klick, Ton bei Meilensteinen, Knopf in der Titelleiste, Guide-Leiste) und Anzeige (Ton für Meilensteine). Gespeicherte Werte und ihre Namen bleiben gleich.
  - **Geändert:** Jeder Schalter hat einen Satz als Tooltip statt Text darunter (Kern-API 29). Beim Wählen des Tons klingt er einmal.
  - **Entfernt:** Knopf „Probe“, Hinweis auf `/prof pruefen` und der Abschnitt „Berufe“ mit Kosten und Gewinn (13 Einträge, `C.AddOptions`) auf der Optionsseite. Alles davon bleibt im Zahnrad am Berufsfenster, die Werte bleiben gespeichert.
  - Tests: `test_profession.lua` (zwei Reiter, ein Knopf, sechs Schalter).

## 0.7.4

Kurz: Funktioniert auch, wenn das Spiel kurz keinen Realm-Namen liefert.

- 0.7.4 (20.11.2026): Codex nimmt den Realm-Namen mit Rückfall aus dem Kern (`Peon.RealmName`, API 27).

## 0.7.3

Kurz: Alt + Klick in der Tasche entzaubert und knackt Schlösser jetzt wirklich, auch mit Peon_Bags. Vorher passierte beim Klick nichts.

- 0.7.3 (20.11.2026, Meldung KarloDerBaer, im Spiel bestätigt): **Alt + Klick ohne Wirkung behoben.** Die Debug-Zeilen zeigten zwei Ursachen:
  - Der Tooltip des Spiels baut sich alle 0,2 Sekunden neu auf. Jedes Mal setzte AltClick den Knopf neu und löste ihn dabei kurz von seiner Stelle. Er verlor die Maus und verschwand. Jetzt bleibt ein Knopf, der schon über demselben Platz liegt, unberührt.
  - Das Taschenfenster von Peon_Bags ist `SetToplevel` und hebt sich samt Plätzen über alles in seiner Schicht. Der Knopf lag in derselben Schicht (MEDIUM) darunter und bekam die Maus nie. Jetzt liegt er in der Schicht DIALOG (`AltClick.STRATA`) und nimmt die Maus ausdrücklich an.
  - Neue Debug-Zeilen (`/peon debug profession`): Maus auf dem Knopf, Klick mit Makro, warum der Knopf verschwindet, und kurz nach dem Setzen, was unter der Maus liegt.
  - Tests: `test_profession.lua` (Knopf über demselben Platz bleibt beim Neuaufbau des Tooltips unberührt).

## 0.7.2

Kurz: Vorarbeit für Alt + Klick in der Tasche, der Klick wirkte damit noch nicht.

- 0.7.2 (20.11.2026, Meldung KarloDerBaer): **Alt + Klick, zweiter Versuch.** Mit 0.7.1 wurde der Knopf gesetzt (Debug-Zeile da), der Klick tat aber nichts. Die eigentliche Ursache fand erst 0.7.3. Der unsichtbare sichere Knopf hing am Taschenplatz (`SetAllPoints`). Ein sicherer Knopf, der an einem normalen Knopf hängt, kann vom Spiel gesperrt werden. Jetzt wird er nur an dieselbe Stelle des Bildschirms gesetzt (`AltClick.Place`, Position über `UIParent`), wie das Gifte-Symbol in Peon_ClassBuddy.
  - Der Knopf wirkt jetzt immer beim Loslassen der linken oder rechten Maustaste (`useOnKeyDown = false`), unabhängig von `ActionButtonUseKeyDown`. Die Unterscheidung aus 0.7.1 (`AltClick.Acts`) entfällt.
  - Tests: `test_profession.lua` (Knopf an der Stelle des Platzes, an `UIParent` statt am Platz).

## 0.7.1

Kurz: Vorarbeit für Alt + Klick in der Tasche, der Klick wirkte damit noch nicht.

- 0.7.1 (19.11.2026, Meldung KarloDerBaer): **Alt + Klick, erster Versuch.** Der unsichtbare Knopf war nur für das Loslassen der Maustaste angemeldet. Das Spiel führt Zauber über solche Knöpfe aber standardmäßig schon beim Drücken aus (Einstellung `ActionButtonUseKeyDown`). Der Knopf ist jetzt für beides angemeldet wie die Knöpfe in Broker, Fishing und ClassBuddy. Nach dem Klick verschwindet er erst nach dem Teil, der den Zauber wirkt (`AltClick.Acts`), sonst wäre er beim Loslassen schon weg.
  - Tests: `test_profession.lua` (Drücken oder Loslassen je nach Einstellung).

## 0.7.0

Kurz: Alt halten und einen Gegenstand in der Tasche anklicken: Waffen und Rüstung ab grün werden entzaubert, verschlossene Kassetten geknackt (Schurke).
Kurz: Im Handelsfenster knackst du so auch die Kassette eines anderen Spielers, wenn er sie in das Feld „Wird nicht gehandelt“ legt.
Kurz: Der Tooltip zeigt, was der Klick tut. Abschalten lässt es sich in den Optionen von Profession.

- 0.7.0 (19.11.2026, Wunsch KarloDerBaer): **Alt + Klick in der Tasche** (neue Datei `AltClick.lua`). Anregung war das Addon Molinari, übernommen ist nur die Idee.
  - Zeigt das Spiel den Tooltip eines Taschenplatzes, prüft Profession, ob es eine Aktion gibt: Entzaubern bei Waffen und Rüstung in Grün, Blau und Lila (keine Angeln), wenn Verzauberkunst gelernt ist. Schlossknacken bei Kassetten mit der Zeile „Verschlossen“, wenn der Charakter Schlossknacken kann. Eine schon geknackte Kassette wird nicht noch einmal angeboten.
  - Im Tooltip steht dann „Alt + Klick: Entzaubern“ oder „Alt + Klick: Schlossknacken“.
  - Mit gedrückter Alt-Taste legt sich ein unsichtbarer sicherer Knopf über den Platz. Er wirkt per Makro den Zauber auf genau diesen Gegenstand. Alt loslassen, Platz verlassen oder Kampfbeginn entfernt ihn. Nur eigene Taschen, nicht die Bank, nicht im Kampf. Funktioniert auch mit Peon_Bags (Blizzards Taschenknöpfe).
  - Handelsfenster: Liegt beim anderen im Feld „Wird nicht gehandelt“ eine verschlossene Kassette, zeigt der Tooltip den Hinweis und Alt + Klick knackt sie. Der Knopf wirkt dort Schlossknacken, im selben Klick wählt Profession das Feld als Ziel (`ClickTargetTradeButton`). Entzaubern gibt es dort nicht, fremde Gegenstände lassen sich nicht entzaubern. Schließt der Handel, verschwindet der Knopf.
  - Neue Einstellung `altClick` (an), Schalter in den Optionen unter „Allgemein“.
  - Tests: `test_profession.lua` (Entscheidung je Gegenstand, Hinweis, Knopf nur mit Alt, Bank, abgeschaltet, Kampf, Handelsfenster).

## 0.6.0

Kurz: Der Codex zeigt jetzt auch, welche Rezepte deine Freunde und Gildenmitglieder kennen, wenn sie Peon nutzen. Ihre Namen stehen im Tooltip.
Kurz: Peon teilt dafür still die Rezepte deines eingeloggten Charakters. Abschalten lässt es sich in den Peon-Einstellungen unter „Daten teilen“.

- 0.6.0 (18.11.2026, KarloDerBaer, Konzept `docs/konzepte/profession/Peon_Profession_Codex.md` Abschnitt 8): **Rezepte der Freunde** (neue Datei `Friends.lua`, Dienst `recipes` über `Peon.Comm`, braucht Kern-API 24). Anlass: Blizzards Berufslinks lassen sich in Forever derzeit nicht beim anderen öffnen.
  - Nach dem Einloggen und nach dem Lesen eines Berufsfensters (bei Änderung, höchstens einmal pro Minute) geht ein kurzer Stand an alle im Kanal: je Beruf Stufe, Zahl der Rezepte und Prüfwert. Nur der eingeloggte Charakter, Twinks bleiben unsichtbar.
  - Wer den Stand eines Freundes (Freundesliste, Battle.net) oder Gildenmitglieds bekommt und dessen Liste noch nicht oder veraltet hat, fragt per Flüstern nach. Die Antwort kommt per Flüstern in Teilen (bis 150 Rezeptnummern je Nachricht). Auf den ersten Stand nach dem Einloggen schickt man seinen eigenen Stand zurück. Fragen und Antworten je Spieler höchstens alle 10 Minuten.
  - Gespeichert in `friends` (accountweit) mit Name, höchstens 200 Spieler, 30 Tage ab dem letzten Mal gesehen. Ungültige Daten (unbekannter Beruf, zu viele Rezepte, fehlende Teile) werden verworfen.
  - Codex: Spalte „Erlernt“ zeigt zusätzlich die Zahl der Freunde (hellblau), der Tooltip ihre Namen. Rezepte, die nur ein Freund kennt, kommen als eigene Zeile dazu. Kennen Twinks ein Rezept, das man selbst kann, steht jetzt auch ihre Zahl neben „du“.
  - Neu: `/prof freunde` zeigt, von wem Rezepte gespeichert sind.
  - Tests: `test_profession.lua` mit nachgebautem `Peon.Comm` (Stand, Freunde und Gilde, Fragen, Listen in Teilen, ungültige Daten, Codex, Tooltip, 30 Tage, ohne API 24).
  - **Im Spiel prüfen:** Mit einem Freund, der Peon 0.24.0 und Profession 0.6.0 hat, beide einloggen, Berufsfenster einmal öffnen. Nach etwa einer Minute `/prof freunde`, dann im Codex die Spalte „Erlernt“ und den Tooltip ansehen. Mit Peon_Debug sieht man Stand, Frage und Liste.

## 0.5.0

Kurz: Neuer Reiter „Codex“: alle Rezepte je Beruf mit Quelle und wer sie kennt. Oben rechts wählst du den Beruf oder „Alle Berufe“.
Kurz: Im Codex unter „Farming“ stehen alle Erze, Kräuter und Fische mit den Gebieten, in denen du sie gefunden hast.
Kurz: Peon merkt sich ab jetzt beim Bergbau und Kräutersammeln jede Sammelstelle. Der Guide nennt dazu deine eigenen Fundorte.

- 0.5.0 (17.11.2026, Wunsch KarloDerBaer, Konzept `docs/konzepte/profession/Peon_Profession_Codex.md`): Codex und Sammelstellen. Daten nur aus dem, was Peon schon hat, und aus eigener Sammlung im Spiel. Anregung war das Addon Mastercraft, übernommen sind nur Ideen.
  - **Sammelstellen (neue Datei `Gather.lua`):** Beim Bergbau und Kräutersammeln merkt Profession Karte, Ort, Name des Vorkommens und die Beute (`nodes`, accountweit). Stellen näher als 25 Meter zählen als dieselbe, höchstens 1500 je Karte. Erkannt wird der Zauber über Nummer oder Namen, gespeichert erst mit der Beute. Ohne Ort (Instanz, geheime Werte) wird nichts gemerkt. `/prof stellen` zählt die Stellen. Eine Anzeige auf Welt- und Minikarte gibt es mit Absicht noch nicht.
  - **Guide:** Bei Sammelschritten steht unter den Gebieten des Guides „Eigene Sammelstellen: Gebiet (Zahl der Stellen)“.
  - **Reiter Codex, Seite Rezepte (neue Datei `Codex.lua`):** Rezepte aus der Route, den erlernten Rezepten aller Charaktere (`recipes`), vom Lehrer (`teach`) und vom Händler (`sold`). Spalten Stufe, Quelle, Erlernt (du, Zahl der Twinks). Oben rechts ein Dropdown mit „Alle Berufe“ und jedem Beruf, für den es Rezepte gibt. Die Suche filtert in der Auswahl. Wählt man links einen Beruf, springt das Dropdown mit, wenn es für ihn Rezepte gibt. Tooltip mit Material und Preis, Lehrer und Händler mit Ort, wer es kennt. Klick setzt einen Wegpunkt zum Lehrer oder Händler.
  - **Lehrer und Händler:** Beim Öffnen des Lehrerfensters merkt Profession die angebotenen Rezepte mit Stufe und Preis, beim Händler die Rezepte zum Kauf mit Preis. Dazu Name und Ort des NPC (`npcs`).
  - **Reiter Codex, Seite Farming:** Erze und Kräuter aus den Routen und den eigenen Stellen, auch Nebenfunde wie Edelsteine, dazu Fische aus Peon_Fishing (ab Fishing 1.7.0). Auswahl Alle, Bergbau, Kräuterkunde, Angeln und Suche. Links Bergbau, Kräuterkunde oder Angeln gewählt, springt die Auswahl mit. Spalten Stufe, Gebiete, Stellen, Preis. Ein Klick zeigt darunter die Gebiete mit Stellen, Anzahl, Anteil beim Angeln und Quelle (eigene Stellen, eigene Fänge, Guide ab Stufe).
  - `/prof vergessen` nimmt auch diesen Charakter aus der gemeinsamen Rezeptliste. Neue Einstellungen `codexMode`, `codexGroup`. Bei „Standardwerte“ bleiben alle gesammelten Daten.
  - Tests: Sammelstelle mit Beute, Zusammenfassen und neue Stelle, Kräuter, fremde Zauber, Zauber über den Namen, ohne Ort, Gebiete und Text für den Guide, `/prof stellen`, gemeinsame Rezeptliste, Lehrer und Händler lesen, Rezepte zusammenstellen, Suche, Wegpunkt, Farming mit Fischen, Gruppen, Gebiete mit Quelle, Reiter im Fenster, vergessen.
  - **Im Spiel prüfen:** Ein paar Erze und Kräuter sammeln, dann `/prof stellen` und im Codex unter Farming die Gebiete ansehen. Einen Lehrer und einen Rezepthändler öffnen: stehen die Rezepte im Codex mit Quelle, und setzt ein Klick den Wegpunkt? Mit `/peon debug profession` zeigt der Chat jede gemerkte Stelle.

## 0.4.1

Kurz: Die Guide-Leiste über dem Berufsfenster schlägt keine Rezepte aus anderen Berufen mehr vor, etwa Gifte beim Kochen.
Kurz: Neu ist ein Ton mit Chatzeile, wenn der Guide ein neues Rezept vorschlägt oder der Höchstwert erreicht ist. Ton und Klang lassen sich in den Optionen einstellen.

- 0.4.1 (16.11.2026, Fehler gemeldet von KarloDerBaer): Beim Kochen zeigte die Leiste „21x Sofort wirkendes Gift (bis 175)“.
  - **Ursache:** Beim Wechsel im Berufsfenster (etwa von Gifte zu Kochkunst) meldet das Spiel schon den neuen Beruf, die Rezeptliste ist aber noch die alte. Die Gifte landeten so unter Kochkunst. Weil das Rezept der Route grün war, schlug der Guide ein „oranges“ Gift als Ersatz vor. Die Sperre „höchstens einmal je Sekunde lesen“ verschluckte zudem das richtige Lesen danach.
  - **Rezept-Prüfung** (`Measure.Belongs`): Kennt das Spiel `GetProfessionInfoByRecipeID` oder `GetTradeSkillLineForRecipe`, wird jedes Rezept gegen den Beruf geprüft (Nummer des Berufs oder Grundberufs, Name). Fremde Rezepte werden nicht gemerkt, früher falsch gemerkte beim nächsten Öffnen entfernt. Ohne diese Schnittstellen bleibt alles wie bisher. `/prof pruefen` zeigt, ob es sie gibt und wie viele Rezepte verworfen wurden.
  - **Lesen erst nach Ruhe:** Auf `TRADE_SKILL_LIST_UPDATE` liest Profession jetzt 0,4 Sekunden nach dem letzten Ereignis statt höchstens einmal je Sekunde.
  - **`/prof vergessen`:** löscht die gemerkten Rezepte dieses Charakters, beim nächsten Öffnen des Berufsfensters werden sie neu gelesen.
  - **Ton bei Meilensteinen (Wunsch KarloDerBaer):** Wechselt das Rezept des Guides (Schritt fertig, Rezept nicht mehr orange oder gelb und ein Ersatz kommt, beim Bergbau Wechsel zwischen Verhütten und Sammeln) oder ist der Höchstwert erreicht, gibt es einen Ton auf dem Kanal „Master“ und eine Chatzeile mit dem nächsten Rezept. Höchstens eine Meldung je Stufe, gemessen ab dem Stand beim Einloggen. Optionen: neuer Abschnitt „Meilensteine“ mit `stepSound` (an), Klang `stepSoundKey` (Bereitschaftscheck, Schlachtzugswarnung, Flüstern, Stufenaufstieg) und Knopf „Probe“.
  - **Behoben:** Der Reiter Verlauf aus 0.4.0 fehlte in den erlaubten Werten von `windowTab` und wurde beim Laden auf Guide zurückgesetzt. `histDays` steht jetzt in den Standardwerten. Bergbau kennt die Namen „Verhütten“ und „Smelting“ für das Verhüttungsfenster.
  - Tests: Gifte unter einem anderen Beruf verworfen und entfernt, Prüfung über Unterberuf und Grundberuf, ohne Schnittstelle nichts verworfen, Lesen nur nach dem letzten Ereignis, `/prof vergessen`, Meilensteine mit Ton, Chatzeile, Ersatz wegen Farbe, Höchstwert, abschaltbar, Probe und über die Stufe des Spiels.
  - **Im Spiel prüfen:** `/prof pruefen` im Berufsfenster: steht bei der Rezept-Prüfung „da“? Zwischen Gifte und Kochkunst wechseln: bleibt die Leiste beim Kochrezept? Falls nicht, einmal `/prof vergessen`. Beim nächsten Rezeptwechsel kommt der Ton.

## 0.4.0

Kurz: Beim Bergbau zeigt der Guide jetzt auch das Verhütten von Erz zu Barren, mit Erz, Anzahl und Kosten.
Kurz: Neuer Reiter „Verlauf“: Wie haben sich die Kosten bis zum Ziel in den letzten Tagen verändert, und welches Material ist teurer oder billiger geworden?

- 0.4.0 (16.11.2026, Wunsch KarloDerBaer): Verhütten beim Bergbau und Reiter Verlauf.
  - **Verhütten:** Neue Liste `ns.Smelt[186]` in `Routes.lua` mit Kupfer-, Zinn-, Bronze-, Silber-, Eisen-, Gold-, Mithril-, Echtsilber- und Thoriumbarren (Lernstufe, Ende gelb, geschätzte Anzahl, Erz je Barren). Werte wie in Classic, für Forever noch nicht gemessen. Stahl und Dunkeleisen fehlen mit Absicht. Die Schritte stehen neben der Sammel-Route (`Guide.Steps`), Plan und Reiter Route ordnen sie nach Stufe ein und teilen sie an fehlenden Rängen.
  - **Jetzt:** Beim Sammeln nennt der Guide, welcher Barren bei dieser Stufe auch Punkte gibt. Ein Klick auf eine Zeile „Verhütten: …“ zeigt das Rezept mit Erz, Vorrat, Preis und Kosten. Bronze rechnet mit selbst verhüttetem Kupfer und Zinn. Die Knöpfe für die Einkaufsliste gibt es jetzt auch beim Bergbau.
  - **Verhüttungsfenster:** Leiste und grüner Pfeil zeigen dort den passenden Barren (`Guide.CraftStepAt`), `/prof messungen` vergleicht auch das Verhütten.
  - **Reiter Verlauf (neue Datei `History.lua`):** Diagramm mit den Kosten für alles Material von der Stufe bis zum Ziel je Tag (7, 14, 30 oder 90 Tage), ohne Vorrat gerechnet. Preis eines Tages: günstigstes Angebot im AH laut Broker (Tageswert, ältere Tage als Wochenwert), höchstens der Händlerpreis, heute der aktuelle Kaufpreis. Darunter je Material: Preis vorher und heute, Änderung in Prozent und Mehrkosten, sortiert nach den Mehrkosten. Mauszeiger über dem Diagramm zeigt Tag und Betrag. Neue Einstellung `histDays` (30).
  - Braucht für den Verlauf Broker mit `History` und `DayOf` (ab 0.27), ohne Broker steht ein Hinweis.
  - Tests: Schritte mit Verhütten, Wahl des Barrens, Plan mit Lehrerzeile, Bronze aus eigenem Kupfer und Zinn, Fenster mit Verhütten, Tagespreise mit Lücken, Wochenwerten und Händlerpreis, Reiter Verlauf.
  - **Im Spiel prüfen:** Bergbau öffnen: stehen die Zeilen „Verhütten“ im Plan, und stimmen die Stufen mit dem Verhüttungsfenster überein (`/prof messungen` nach ein paar Barren)? Reiter Verlauf bei einem Herstellberuf: Linie, Tooltip, Tabelle und die Knöpfe für die Tage.

## 0.3.1

Kurz: Material, das du mit deinem Beruf selbst herstellst (zum Beispiel Wollstoffballen), steht nicht mehr zum Kauf da. Der Guide rechnet stattdessen das Grundmaterial (Wollstoff) und nutzt deinen Vorrat.

- 0.3.1 (15.11.2026, Fehler gemeldet von KarloDerBaer): Bei „Doppelt genähte Wollschultern“ standen Wollstoffballen mit AH-Preis im Material, obwohl die Route sie vorher selbst herstellt.
  - **Zwischenprodukte:** Stellt der Beruf ein Material selbst her (erlerntes Rezept oder Schritt der Route), löst der Guide es in sein Material auf (`Guide.Producer`, `Guide.Resolve`, bis vier Stufen tief). Zuerst zählt der Vorrat aller Charaktere, im Plan auch das, was frühere Schritte herstellen (etwa die Ballen aus 60–70).
  - **Jetzt:** Das Zwischenprodukt steht mit „selbst herstellen“ statt Preis in der Tabelle, sein Grundmaterial darunter mit Preis und Kosten. Reiter Material, Kosten im Plan, Statuszeile und beide Knöpfe für die Einkaufsliste rechnen genauso.
  - Tests: Erkennung, Auflösung mit Vorrat, Plan mit selbst hergestellten Ballen, Tabelle im Jetzt.
  - **Im Spiel prüfen:** Schneiderei, Schritt Wollschultern: steht Wollstoff statt Wollstoffballen auf der Einkaufsliste?

## 0.3.0

Kurz: Bei Erster Hilfe, Kochkunst und Angeln nennt der Guide das Buch für den Rang Experte mit Preis und Händler. Ein Klick markiert den Händler auf der Karte.

- 0.3.0 (14.11.2026, Wunsch KarloDerBaer): Buchhändler für den Rang Experte.
  - **Neue Datei `Books.lua`:** Bücher „Erste Hilfe für Experten“ (16084), „Expertenkochbuch“ (16072) und „Expertenangeln“ (16083) mit Preis, nötiger Stufe und fünf Händlern (Deneb Walker, Balai Lok'Wein, Shandrina, Wulan, Old Man Heming) samt Karte und Koordinaten. Daten aus Profession Leveling Guide 2.7.2 (MIT), dort im Spiel auf dem Forever-Client gesammelt. Der Guide zeigt den Händler der eigenen Fraktion, Old Man Heming für beide.
  - **Hinweis im Jetzt** ab 25 Punkten vor dem Höchstwert 150: Buch, Preis, Händler, Gebiet mit Koordinaten, nötige Stufe. Dazu der Knopf „Auf Karte“.
  - **Plan:** Die Zeile für den nächsten Rang heißt bei diesen Berufen „Bei 150: Experte als Buch (Klick: Karte)“, ein Klick setzt den Wegpunkt. Die Zeile für den nächsten Rang steht jetzt auch, wenn das Ziel genau der Höchstwert ist.
  - **Wegpunkt** mit Blizzards Kartenmarkierung (`C_Map.SetUserWaypoint`, verfolgt über `C_SuperTrack`), Meldung im Chat. Lässt sich die Karte nicht markieren, sagt der Chat das.
  - Tests: Buch je Beruf und Rang, Händler je Fraktion, Hinweis, Wegpunkt, Buchzeile im Plan, Knopf „Auf Karte“.
  - **Im Spiel prüfen:** Kochkunst 131/150: steht Wulan bzw. Shandrina im Jetzt, und setzt „Auf Karte“ einen Wegpunkt am richtigen Ort mit Pfeil am Kompass?

## 0.2.2

Kurz: Neues Symbol mit Hammer und Spitzhacke wie Blizzards Berufe.
Kurz: Die Leiste von Peon Panel zeigt den Beruf, den du zuletzt im Fenster von Peon Berufe gewählt hast, und aktualisiert sich sofort.

- 0.2.2 (14.11.2026, Wünsche KarloDerBaer):
  - **Symbol:** Hammer und Spitzhacke wie Blizzards Reiter Übersicht am Berufsfenster in Forever (Datei-Nummer 8197101, `ns.ICON`), für Minimap-Button, Starter, Fenster und Addon-Liste. Vorher dasselbe Symbol wie Peon_Feedback.
  - **Verfolgter Beruf:** Der Beruf, den das Fenster zeigt, ist der verfolgte (`sel`), auch wenn er ohne Klick gewählt wurde. Die Leiste von Peon_Panel wird bei jedem Wechsel und jedem Punkt neu gezeichnet (`ns.RefreshLauncher`). Vorher blieb der Text bis zum nächsten Laden stehen.
  - Tests: Wechsel im Fenster zeichnet die Leiste neu, Symbol in der TOC.
  - **Im Spiel prüfen:** Symbol in der Addon-Liste (die TOC nutzt die Datei-Nummer), am Minimap-Button und im Panel. Anderen Beruf im Fenster wählen: wechselt die Leiste sofort?

## 0.2.1

Kurz: Der Guide erkennt deine erlernten Rezepte jetzt richtig, dadurch erscheinen der grüne Pfeil, die Goldmünze und der Gewinn in der Rezeptliste.
Kurz: Im Berufsfenster öffnet ein roter Knopf „Peon Profession“ rechts in der Titelleiste das Fenster.

- 0.2.1 (14.11.2026): Rückmeldung von KarloDerBaer zum Test von 0.2.0 im Spiel.
  - **Behoben: keine Rezepte gemerkt.** Nach dem Öffnen des Berufsfensters blieb `known` leer (gesehen in den SavedVariables). Darum fehlten Pfeil, Münze und Gewinn in der Rezeptliste, und der Guide meldete erlernte Rezepte als „noch nicht erlernt“. Zwei Ursachen sind behoben: Ein Rezept zählt jetzt wie bei Broker als erlernt, solange das Spiel nicht ausdrücklich „nicht erlernt“ meldet (vorher nur bei ausdrücklichem „erlernt“). Der offene Beruf wird aus jeder Angabe des Spiels einzeln gesucht, als Rückfall über den Titel des Berufsfensters, die Stufe notfalls aus `GetProfessions`.
  - `/prof pruefen` nennt zusätzlich, was das Spiel zum offenen Beruf meldet, den Titel und wie viele Rezepte gemerkt sind.
  - **Knopf in der Titelleiste** jetzt rot mit Text „Peon Profession“ rechts in der Leiste, links neben dem Schließen-Knopf (Wunsch KarloDerBaer).
  - **Haken im Block** heißt nur noch „Twinks“ und rutscht damit nicht mehr über den Knopf „Auf Einkaufsliste“. Was er tut, steht im Tooltip.
  - Tests: Rezepte ohne Angabe „erlernt“, Beruf über den Titel, Prüfbefehl, Knopf rechts in der Titelleiste.
  - **Im Spiel prüfen:** Pfeil links neben dem Rezept des Guides, Goldmünze vor dem Gewinn des besten Rezepts, Gewinn in der Rezeptliste. Steht im Guide bei Kochkunst jetzt die Farbe statt „noch nicht erlernt“? Falls nicht: `/prof pruefen` im offenen Berufsfenster und den Chat schicken.

## 0.2.0

Kurz: Kosten und Gewinn im Berufsfenster gehören jetzt zu Peon Berufe. Das Rezept des Guides hat in der Rezeptliste einen grünen Pfeil, das beste Rezept eine Goldmünze vor dem Gewinn.
Kurz: Du kannst eine Zielstufe eingeben und siehst alles Material bis dahin, auch für Berufe, die du noch nicht gelernt hast. Neue Reiter zeigen die ganze Route bis 300 und das Material.
Kurz: In der Titelleiste des Berufsfensters öffnet ein Knopf das Fenster von Peon Berufe.

- 0.2.0 (14.11.2026): Wünsche von KarloDerBaer nach dem ersten Test im Spiel, dazu Bauabschnitt S6. Braucht Broker 0.95 für Kosten und Gewinn im Berufsfenster.
  - **Berufsfenster aus Broker (S6, neue Dateien `Craft.lua`, `LocalesCraft.lua`):** Block unter den Reagenzien, Gewinn in der Rezeptliste, Zahnrad-Menü, Knopf „Auf Einkaufsliste“ (Liste „Material“), Box als Rückfall, Prüfbefehl jetzt `/prof pruefen`. Rechnung wie bisher, Preise über `broker:BuyPrice`, `AhPrice`, `ItemValue`, Vorrat aus dem Spiel und Ledger. Einstellungen gleich benannt, beim ersten Start einmal aus `PeonBrokerDB` übernommen (`craftMigrated`), „Twinks mitzählen“ heißt hier `craftTwinks` (aus Brokers `keepAllChars`). Abschnitt auf der Optionsseite rechts.
  - **Markierungen in der Rezeptliste (Wahl KarloDerBaer):** Rezept des Guides mit grünem Pfeil links neben der Zeile im Einzug der Liste (`Media\guide_arrow.tga`, erzeugt mit `scripts/profession_media.js`, Schalter `craftGuideMark`), bestes Rezept mit Goldmünze direkt vor dem Gewinn statt des goldenen Strichs. Blizzards Pfeile für Punkte bleiben frei. `/prof pruefen` misst den Einzug.
  - **Knopf in der Titelleiste** des Berufsfensters rechts neben dem Namen des Berufs, öffnet das Fenster (`titleButton`).
  - **Alle Berufe:** Haken unter der Liste (`showAll`), nicht gelernte Berufe stehen grau mit „–“ und planen ab Stufe 1 mit „Zuerst Lehrling lernen“.
  - **Zielstufe** im Kopf des Fensters (je Charakter und Beruf in `target`, ohne Eingabe der Höchstwert bzw. der nächste Rang, nicht gelernt 75). Plan, Material, Kosten und Einkaufsliste rechnen bis zum Ziel, an jeder fehlenden Ranggrenze steht eine Lehrerzeile, Schritte werden dort geteilt.
  - **Reiter unten:** Guide (wie bisher), Route (alle Schritte 1-300 mit Stand: Farbe, „lernen ab …“, aktueller Schritt grün hinterlegt, Klick zeigt den Schritt im Guide) und Material (alles von der Stufe bis zum Ziel mit Vorrat, Fehlt, Preis, Kosten). Gewählter Reiter in `windowTab`.
  - Tests: Übernahme der Einstellungen, Plan mit Ziel und Lehrerzeilen, Ziel speichern, Reiter, alle Berufe, Titelknopf, Berufsfenster mit Rechnung, Rezeptliste, Pfeil und Münze, Block, Einkaufsliste, Tooltip-Zeile, Prüfbefehl.
  - **Im Spiel prüfen:** Steht der grüne Pfeil links neben dem richtigen Rezept, ohne Blizzards Pfeile zu verdecken? Wird er abgeschnitten, nennt `/prof pruefen` den Einzug. Sitzt die Goldmünze vor dem Gewinn? Sitzt der Knopf neben dem Titel und bleibt er bei langen Namen im Rahmen? Sind die alten Einstellungen aus Broker übernommen? Zeigt „Alle Berufe“ einen nicht gelernten Beruf mit Material bis zum Ziel?

## 0.1.0

Kurz: Neues Modul Berufe: Es zeigt für jeden Beruf, was du jetzt herstellen oder sammeln sollst, wie oft und was es kostet, dazu die weiteren Schritte bis zum Höchstwert.
Kurz: Mit einem Klick kommt das fehlende Material auf eine Einkaufsliste von Broker. Über dem Berufsfenster zeigt eine schmale Leiste das nächste Rezept.

- 0.1.0 (14.11.2026): Erste Fassung, Bauabschnitte S1 bis S5 (Konzept `docs/konzepte/profession/Peon_Profession_Konzept.md`, freigegeben 14.11.2026). Braucht Peon API 18, für Preise und Einkaufsliste Broker 0.94, für den Vorrat der Twinks Ledger.
  - **Routen (S1):** `Routes.lua`, einmal umgewandelt aus Profession Leveling Guide 2.7.2 (MIT-Lizenz, Hinweis im Dateikopf) mit `tools/plg_convert.lua`. Nur Nummern, alle 12 Berufe, 147 Schritte. Ingenieurskunst und Kürschnerei folgen der Classic-Route, weil PLG für Forever keine eigene hat. Schritte ohne festes Rezept (z. B. Alchimie 155 bis 185) zeigen „ein beliebiges oranges Rezept“ mit Vorschlag.
  - **Fenster (S2):** links die Berufe des Charakters, oben Beruf mit Stufe und Fortschritt, „Jetzt“ mit Rezept, Anzahl, Farbe laut Berufsfenster oder „noch nicht erlernt“ mit Lernstufe, Material mit Je, Gesamt, Vorrat, Fehlt, Preis und Kosten, darunter „Weiter bis …“ mit Kosten je Schritt und einer Zeile für den nächsten Rang. Klick auf einen Schritt zeigt ihn oben. Sammelberufe und Angeln zeigen, was man sammelt und die Gebiete der eigenen Fraktion.
  - **Preise und Einkaufsliste (S3):** Kaufpreis über `broker:BuyPrice`, Vorrat aus Taschen, Bank und Ledger (`StockOthers`). Knöpfe „Auf Einkaufsliste: Schritt“ und „bis …“ füllen die Liste „Beruf: <Name>“ über `broker:AddToList`, nur Material, das fehlt, die Wunschmenge ist der ganze Bedarf. Statuszeile mit Kosten bis zum Höchstwert.
  - **Berufsfenster (S4):** Leiste über dem Berufsfenster mit dem nächsten Rezept, „Auswählen“ (`C_TradeSkillUI.OpenRecipe`) und „Guide“. Ersatzrezept, wenn das Rezept des Schritts grün oder grau ist: das günstigste orange, sonst gelbe. Messungen je Rezept (Farbe je Stufe in `colors`, Punkte nach einer Herstellung in `ups`), `/prof messungen` nennt Abweichungen von den Routen.
  - **Rest (S5):** Minimap-Button, Starter für Peon_Panel („Alchimie 87/150“), Optionsseite, Bereiche für Rückmeldungen, Eintrag in `scripts/release.json`.
  - Tests: `test_profession.lua` (Routen gültig, Schrittwahl, Anzahl, Plan mit Lehrerzeile, Lesen des Berufsfensters, Ersatzrezept, Preise und Einkaufsliste mit nachgebautem Broker, Messung der Punkte, Fenster, Leiste, Starter, Befehle).
  - **Im Spiel prüfen:** Erkennt das Fenster alle Berufe mit Stufe (`GetProfessions` in Forever)? Stimmen Rezepte, Anzahl und Kosten für einen Beruf, den du gerade levelst? Erscheint die Leiste über dem Berufsfenster an der richtigen Stelle, ohne etwas zu verdecken, und wählt „Auswählen“ das Rezept aus? Kommt die Liste „Beruf: …“ in Broker an? Zeigen Sammelberufe die richtigen Gebiete? Nach ein paar Herstellungen: Was meldet `/prof messungen`?
