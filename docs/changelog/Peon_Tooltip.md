# Peon_Tooltip: Verlauf der Versionen

Neueste Version oben. Den aktuellen Stand (Dateien, Einstellungen, Befehle) zeigt `docs/projekt/Peon_Stand.md`. Übernommen aus dem bisherigen `Peon_Stand.md` am 31.10.2026, Notizen zu Tests stehen bei der Version, zu der sie gehören.

## 0.8.8

Kurz: Der Tooltip eines Gegenstands flackert im Auktionshaus nicht mehr, wenn daneben Vergleichs-Tooltips offen sind.

- 0.8.8 (17.12.2026, Fehler von KarloDerBaer: seit 0.8.6 flackert der Tooltip in der Liste des Auktionshauses):
  - **Behoben, Folge von 0.8.6:** Viele Fenster frischen ihren Tooltip alle 0,2 Sekunden auf und rufen dabei `SetOwner` für denselben Besitzer erneut auf (`UpdateTooltip`, etwa im Auktionshaus). 0.8.6 hielt das für ein neues Öffnen und verbarg den Tooltip jedes Mal für zwei bis drei Bilder. Jetzt wird nur verborgen, wenn der Tooltip im Bild davor nicht zu sehen war oder einen anderen Besitzer hatte.
  - Tests: `test_tooltip_items.lua` Abschnitt 20 ergänzt.

## 0.8.7

Kurz: Der Tooltip eines Gegenstands bleibt im Berufsfenster beim Öffnen wirklich unsichtbar, bis er an seiner endgültigen Stelle steht.

- 0.8.7 (17.12.2026, Fehler von KarloDerBaer: mit 0.8.6 springt es weiter, die Aufnahme zeigt die erwartete Lage, die Vergleiche wechseln im zweiten oder dritten Bild die Seite):
  - **Behoben:** `Show` setzt die Alpha eines Tooltips wieder auf 1. Das Berufsfenster ruft `Show` in jedem Bild auf, darum wirkte das Verbergen aus 0.8.6 nur bis zum nächsten Neuaufbau. Jetzt wird die Alpha während des Wartens nach jedem `Show` und `SetShown` von Tooltip und Vergleichs-Tooltips neu auf 0 gesetzt.
  - Damit springt der Tooltip im Berufsfenster nicht mehr (bestätigt von KarloDerBaer, 17.12.2026).
  - **Geändert, `/ttp vergleich`:** schreibt zu jedem Tooltip auch die Alpha mit (`A0.0` bis `A1.0`).
  - Tests: `test_tooltip_items.lua` Abschnitt 20 ergänzt.

## 0.8.6

Kurz: Der Tooltip eines Gegenstands erscheint im Berufsfenster gleich an seiner endgültigen Stelle, die Vergleichs-Tooltips springen nicht mehr von einer Seite auf die andere.

- 0.8.6 (17.12.2026, Fehler von KarloDerBaer: mit 0.8.5 springt es weiter, neue Aufnahme mit `/ttp vergleich`):
  - **Behoben, Ursache gemessen:** Nicht nur die Breite stimmt im ersten Bild nicht. Blizzard setzt die Vergleichs-Tooltips beim Öffnen zuerst rechts neben den Tooltip und ein bis zwei Bilder später links davon, auch ohne vorigen Tooltip. Weil das Berufsfenster in jedem Bild neu aufbaut, sieht man diesen Seitenwechsel als Sprung. Jetzt bleiben Tooltip und Vergleichs-Tooltips nach dem Öffnen unsichtbar (Alpha 0), bis ihre Lage zwei Bilder lang gleich ist, höchstens 8 Bilder. Das sind meist zwei bis drei Bilder, kaum sichtbar. Geschlossene Tooltips bekommen ihre Alpha sofort zurück. Das Verbergen aus 0.8.5 (nur bei anderer Breite) ist darin aufgegangen.
  - Tests: `test_tooltip_items.lua` Abschnitt 20 neu gefasst.

## 0.8.5

Kurz: Der Tooltip eines Gegenstands springt im Berufsfenster auch dann nicht mehr kurz, wenn vorher ein anderer Tooltip offen war.

- 0.8.5 (17.12.2026, Fehler von KarloDerBaer, gemessen mit `/ttp vergleich`):
  - **Behoben:** War vorher ein schmalerer Tooltip offen (etwa der Hinweis zum Werkzeug, 238 statt 461 Punkte breit), liest Blizzard beim Anordnen der Vergleiche im ersten Bild noch die alte Breite. Der Versatz ist dann -50 statt -272 und die Vergleiche stehen auf der falschen Seite, ein Bild lang. Peon_Tooltip merkt sich die Breite beim Anordnen. Ist sie beim `Show` eine andere, bleiben Tooltip und Vergleichs-Tooltips für dieses Bild unsichtbar (Alpha 0). Im nächsten Bild ordnet Blizzard mit der richtigen Breite an, spätestens dann ist alles wieder sichtbar.
  - Tests: `test_tooltip_items.lua` Abschnitt 20.

## 0.8.4

Kurz: Die Aufnahme /ttp vergleich läuft jetzt 10 Sekunden und speichert nur Bilder, in denen sich etwas ändert.

- 0.8.4 (17.12.2026): Mit 0.8.3 springt der Tooltip im Berufsfenster nur noch selten einmal kurz. Die Aufnahme dazu war nach etwa 3 Sekunden mit 600 Einträgen voll, bevor es sprang.
  - **Geändert, `/ttp vergleich`** (`Debug.lua`): 10 Sekunden statt 3, höchstens 1500 statt 600 Einträge. Je Bild wird gesammelt und nur gespeichert, wenn es sich vom vorigen unterscheidet, gleiche Bilder ergeben eine Zeile „gleich wie vorher“. Jedes Bild enthält jetzt auch die Lage der beiden Vergleichs-Tooltips.

## 0.8.3

Kurz: Der Tooltip eines Gegenstands springt im Berufsfenster nicht mehr hin und her, wenn daneben Vergleichs-Tooltips offen sind.

- 0.8.3 (17.12.2026, Fehler von KarloDerBaer, ausgewertet mit der Aufnahme `/ttp vergleich`):
  - **Behoben, Ursache gemessen:** Passen die Vergleichs-Tooltips nicht neben den Gegenstands-Tooltip, schiebt Blizzard ihn mit `SetAnchorType(Art, Versatz)` zur Seite (`TooltipComparisonManager:AnchorShoppingTooltips`). Den Versatz rechnet Blizzard von der aktuellen Stelle aus, setzt ihn aber als neuen Gesamtversatz. Das Berufsfenster baut den Tooltip in jedem Bild neu auf, ohne ihn neu zu verankern. Die Aufnahme zeigt darum abwechselnd Versatz -272 (Tooltip 272 Punkte nach links) und im nächsten Bild fast 0 (wieder zurück), weil nach dem Verschieben ein Rest unter einem Punkt bleibt. Jetzt rechnet Peon_Tooltip während des Anordnens den Versatz zum bisherigen dazu, ein Rest unter einem Punkt ändert nichts. Andere Aufrufe von `SetAnchorType` bleiben unverändert, `SetOwner` beginnt wieder bei 0. Gilt für `GameTooltip` und `ItemRefTooltip`.
  - Die Änderung aus 0.8.1 (kein `Show` beim Anordnen) war nicht die Ursache, sie bleibt, weil Blizzard dort selbst auch kein `Show` aufruft. `/ttp vergleich` bleibt für die Fehlersuche.
  - Tests: `test_tooltip_items.lua` Abschnitt 19 (spielt das Hin und Her aus der Aufnahme nach).

## 0.8.2

Kurz: Neuer Befehl /ttp vergleich. Er zeichnet für die Fehlersuche 3 Sekunden lang auf, wo Gegenstands- und Vergleichs-Tooltips stehen.

- 0.8.2 (17.12.2026, Fehler von KarloDerBaer: der Tooltip im Berufsfenster springt mit 0.8.1 weiter, zwei Screenshots zeigen ihn an zwei Stellen etwa 310 Punkte auseinander):
  - **Neu, `/ttp vergleich`** (`Debug.lua`): schreibt 3 Sekunden lang je Bild mit, wo `GameTooltip` und die Vergleichs-Tooltips stehen, dazu jeden Aufruf von `SetRecipeResultItem`, `Show`, `SetOwner`, `SetAnchorType` und `TooltipComparisonManager:AnchorShoppingTooltips` sowie das Ordnen durch Peon_Tooltip. Höchstens 600 Einträge in `vgLog`, gespeichert nach `/reload`. Die Haken werden erst beim ersten Aufruf gesetzt.

## 0.8.1

Kurz: Der Tooltip eines Gegenstands springt im Berufsfenster nicht mehr hin und her, wenn daneben Vergleichs-Tooltips offen sind.

- 0.8.1 (17.12.2026, Fehler von KarloDerBaer, Berufsfenster Ingenieurskunst, nur bei anlegbaren Gegenständen mit Vergleich und nur mit „Teile ordnen“):
  - **Behoben (vermutete Ursache):** Das Berufsfenster baut den Tooltip des hergestellten Gegenstands in jedem Bild neu auf (`OnUpdate` ruft `SetRecipeResultItem`), nicht nur alle 0,2 Sek. Dabei hängt Blizzard die Vergleichszeilen an und ruft dann mitten in `TooltipComparisonManager:AnchorShoppingTooltips` `SetShown` der Vergleichs-Tooltips auf. Gleich danach liest Blizzard ihre Breite und schiebt den Gegenstands-Tooltip bei Bedarf zur Seite. Peon_Tooltip ordnete an dieser Stelle die Vergleichszeilen ein und rief dabei `Show` auf, der Vergleichs-Tooltip bekam also mitten im Anordnen eine neue Größe. Blizzard selbst ruft dort kein `Show` auf. Jetzt ordnet Peon_Tooltip beim `SetShown` weiter sofort, aber ohne `Show`. Über `Show` (z. B. wenn Pawn Zeilen anhängt) bleibt es wie bisher.
  - Tests: `test_tooltip_items.lua` Abschnitt 18 (mit dem alten Code schlägt er fehl).

## 0.8.0

Kurz: Die Einstellungen haben jetzt die Reiter Allgemein, Anzeige und Erweitert. Beide Beispiele stehen zusammen unter Anzeige, Erklärungen im Tooltip.

- 0.8.0 (25.11.2026, Leitfaden für Einstellungen, Aufteilung von KarloDerBaer freigegeben):
  - **Geändert:** Statt Allgemein, Gegner und Gegenstände gibt es Allgemein (Ecke, am Rand umspringen, Tooltips im Kampf, Spielerinfos), Anzeige (Größe, Deckkraft, Rahmen für Gegner und Gegenstände, PvP- und Quest-Symbol, Symbolgröße, Zeilen umbrechen, Teile ordnen mit Liste, beide Beispiele) und Erweitert (Abstand zum Mauszeiger, Deckkraft im Kampf, Umschalttaste im Kampf, eigene Ausblendzeit, Höchstbreite). Gespeicherte Werte und ihre Namen bleiben gleich.
  - **Geändert:** Jeder Schalter hat einen Satz als Tooltip statt Text darunter (Kern-API 29). `ns.CreatePreview(page, art, reiter)` nimmt den Reiter mit.
  - Tests: `test_tooltip_items.lua` (drei Reiter, Beispiele unter Anzeige).

## 0.7.5

Kurz: In Dungeons kommt beim Rahmen des Tooltips keine Fehlermeldung mehr.

- 0.7.5 (07.11.2026, Fehlerbericht von KarloDerBaer über den Manager, 1796× nach dem Betreten eines Dungeons): `Style.lua:79: bad argument #1 to 'UnitSelectionColor' (... Secret values are only allowed during untainted execution for this argument.)`.
  - Ursache: In Instanzen liefert `GetUnit` die Einheit des Tooltips als geheimen Wert. Für die Rahmenfarbe wurde sie trotzdem an `UnitSelectionColor` weitergegeben, und das lehnt geheime Einheiten ab, wenn der Aufruf von einem Addon kommt.
  - Jetzt: Ist die Einheit geheim, bleibt der Rahmen in der Standardfarbe (wie schon bei Spielerinfos und Symbolen in `Units.lua` und `Icons.lua`). Außerhalb von Instanzen bleibt alles wie bisher.
  - Test: `test_tooltip_items.lua` Abschnitt 17 (mit dem alten Code schlägt er fehl).
  - **Im Spiel prüfen:** in einem Dungeon Gegner überfahren, keine neuen Meldungen „Border“, Rahmen dort in Standardfarbe.

## 0.7.4

Kurz: Der Tooltip von Objekten wie Briefkästen verschwindet jetzt sofort, wenn die Maus sie verlässt.

- 0.7.4 (05.11.2026, Wunsch von KarloDerBaer): Die Ausblendzeit gilt jetzt auch für Objekte in der Welt (z. B. Briefkasten), nicht nur für Einheiten. Standard also auch dort sofort. Erkannt über Blizzards Aufruf von `FadeOut` in `SetWorldCursor`, wenn die Maus das Objekt verlässt.
  - **Im Spiel prüfen:** Tooltip von Briefkasten oder Kräutern verschwindet sofort, kehrt beim erneuten Überfahren zurück und ist dann voll sichtbar.

## 0.7.3

- 0.7.3 (05.11.2026, Wünsche von KarloDerBaer aus dem ersten Test in Forever):
  - **Abstand zum Mauszeiger:** Standard 40 statt 20, für X und Y.
  - **Ausblenden:** Standardmäßig verschwindet der Tooltip von Einheiten in der Welt sofort, wenn die Maus sie verlässt (`fadeCustom` an, `fadeTime` 0). Einstellbar im Reiter „Gegner“ unter „Ausblenden“. Für Objekte ohne Einheit (z. B. Briefkasten) bleibt Blizzards Ausblenden.
  - **Umstellung:** Wer noch die alten Standardwerte gespeichert hat (Abstand 20/20, eigene Ausblendzeit aus mit 0,2 Sek.), bekommt einmalig die neuen. Selbst gewählte Werte bleiben.
  - **Im Spiel prüfen:** Tooltip verschwindet sofort beim Verlassen eines Gegners, kein Flackern beim Wechsel von Gegner zu Gegner.

## 0.7.2

- 0.7.2 (23.10.2026, Fehler von KarloDerBaer, 57× im BugGrabber): `Items.lua:297: attempt to index local 'st' (a secret string value, while execution tainted by 'Peon_Tooltip')`.
  - Ursache: Für jede neue Tooltip-Zeile liest Peon_Tooltip die Aufrufkette (`debugstack`), um das Addon zu erkennen. Forever liefert diesen Text in manchen Lagen (Kampf, Instanz, Tooltip mit geheimen Daten) als geheimen Wert. `type()` meldet dann trotzdem „string“, Durchsuchen (`gmatch`) bricht ab.
  - Jetzt: geheime Aufrufkette wird erkannt (`Peon.IsSecret`), die Herkunft gilt als unbekannt und dieser Tooltip wird nicht geordnet (bleibt so, wie Blizzard und die Addons ihn aufgebaut haben). Der nächste Tooltip wird wieder normal geordnet.
  - Test: `test_tooltip_items.lua` Abschnitt 16 (mit dem alten Code schlägt er fehl).
  - **Im Spiel prüfen:** keine neuen Meldungen im BugGrabber; Tooltips im Kampf/in Instanzen erscheinen ungeordnet, sonst wie gewohnt.

## 0.7.1

- 0.7.1 (22.10.2026, Fehler und Wunsch von KarloDerBaer, Screenshot Auktionshaus):
  - **Maximale Breite mit Zeilenumbruch** für Gegenstands-Tooltips (Reiter Gegenstände): „Lange Zeilen umbrechen“ (Standard an) und „Maximale Breite“ (250–800 Punkte, Standard 450). Zu lange einfache Zeilen bekommen Zeilenumbrüche an Leerzeichen; Doppelzeilen und Zeilen mit Links bleiben unverändert, geheime Texte werden nicht angefasst. Gilt auch bei ausgeschaltetem „Teile ordnen“.
  - **Flackern im Auktionshaus behoben (vermutete Ursache):** Nach dem Umschreiben der Zeilen wurde ein langer Set-Bonus im Vergleichs-Tooltip nicht mehr umgebrochen (Tooltip über 1000 Punkte breit). Neben dem Gegenstands-Tooltip war dann kein Platz, Blizzard schiebt den Gegenstands-Tooltip deshalb nach links (`TooltipComparisonManager:AnchorShoppingTooltips`). Das Auktionshaus baut den Tooltip alle 0,2 Sek. neu auf (`GameTooltip_Hide` + `SetOwner`), dabei springt er kurz an die alte Stelle zurück. Mit normaler Breite passt der Vergleich daneben, es wird nichts verschoben.
  - Technik: `WrapLines` am Ende von `Arrange` (auch wenn nichts umzustellen ist), Messen mit einer unsichtbaren Schrift-Zeile in der Schrift der jeweiligen Zeile; neue Einstellungen `itemWrap`, `itemMaxWidth`. Tests in `test_tooltip_items.lua` (Abschnitt 15).
  - **Im Spiel prüfen:** kein Flackern mehr bei „Handschuhe des Riesenjäger“ im Auktionshaus; Vergleichs-Tooltip mit Defias-Handschuhen schmal und umgebrochen; Farbe der umgebrochenen Zeilen bleibt erhalten; Breite in den Optionen passend (Beispiel-Tooltip).

## 0.7.0

- 0.7.0 (07.10.2026, Wünsche und Fehler von KarloDerBaer, Tabs abgestimmt; braucht für die Reiter Kern API 11, sonst eine Seite wie bisher):
  - **Flackern bei ausrüstbaren Gegenständen behoben** (Vergleichs-Tooltip): Blizzard baut den Gegenstands- und den Vergleichs-Tooltip alle 0,2 Sek. neu auf (`GameTooltip_OnUpdate` → `UpdateTooltip`) und hängt die Vergleichszeilen („Wenn Ihr diesen Gegenstand ersetzt …“, `TooltipComparisonManager`) erst nach dem Gegenstands-Nachlauf an. Peon_Tooltip ordnete solche späten Zeilen erst im nächsten Bild – 5× je Sekunde war ein Bild lang die falsche Reihenfolge (mit Lücken) zu sehen. Jetzt: späte Zeilen werden sofort geordnet, sobald der Tooltip gezeigt wird (`Show`/`SetShown` mitgelesen; Rückfall weiter nächstes Bild). Späte Zeilen von Blizzard selbst sind ein eigener Teil „Blizzard: Vergleich“, immer ganz unten. Gefunden im Blizzard-Code der Forever-Version (siehe Überblick).
  - **Optionen mit Reitern** Allgemein (Position, Aussehen, Kampf) / Gegner (Rahmenfarbe, Spielerinfos, Ausblenden, Symbole) / Gegenstände (Rahmenfarbe, Teile).
  - **Beispiel-Tooltips** in den Reitern Gegner (dein Ziel, sonst du selbst; wechselt mit dem Ziel) und Gegenstände (eigene Gegenstände – angelegt, Waffe zuerst, dann Taschen – mit Pfeilen umschaltbar, „Neu laden“). Sie laufen durch dieselben Anpassungen wie der echte Tooltip (Größe, Hintergrund, Rahmen, Spielerinfos, Symbole, Teile) und werden bei jeder Änderung neu aufgebaut.
  - Technik: Beispiele sind eigene `GameTooltipTemplate`-Tooltips (`PeonTooltipPreviewUnit/Item`), `ns.IsMainTip(tt)` lässt Symbole und Spielerinfos auch dort wirken.
  - **Im Spiel prüfen:** kein Flackern mehr beim Vergleich (auch mit Umschalt), Vergleichszeilen unten; Reiter oben auf der Optionsseite; Beispiel-Tooltips sichtbar und nicht abgeschnitten.

## 0.6.0

- 0.6.0 (06.10.2026, Konzept `Peon_Tooltip_Konzept.md`, mit KarloDerBaer abgestimmt; **WoW komplett neu starten** – neue Datei Items.lua):
  - **Teile im Gegenstands-Tooltip ordnen und ausblenden** (Abschnitt „Gegenstands-Tooltip“ in den Optionen): Liste aller Teile mit Haken „anzeigen“ (aus = ganz weg), Pfeilen hoch/runter, Klick wählt eine Zeile; „Name (immer oben)“ fest. Blizzard-Teile: Bindung/Typ/Werte, Haltbarkeit, Anforderungen, Effekte, Set, Beschreibung, Verkaufspreis (Münzanzeige wandert mit). Jedes Addon ist ein eigener Teil, auch jedes Peon-Modul; neue Addons erscheinen von selbst, sobald sie in einen Gegenstands-Tooltip schreiben, nicht geladene grau mit Entfernen-Knopf.
  - **Trennlinie / Leerraum** als eigene Einträge (unter der gewählten Zeile), verschiebbar und entfernbar; nur zwischen sichtbaren Teilen.
  - Hauptschalter „Teile ordnen“ (Standard an), „Reihenfolge zurücksetzen“. Ohne eigene Einstellungen bleibt der Tooltip wie bisher.
  - **Rahmenfarbe bei Gegenständen:** „Standard (Blizzard)“ oder „Qualität des Gegenstands“ (Qualität aus dem Link `|cnIQ…:`, sonst `C_Item`).
  - Gilt für Spiel-Tooltip, Chat-Link-Tooltip und Vergleichs-Tooltips; nach Umschalt (Broker/Ledger bauen neu auf) wird neu geordnet, spät geschriebene Zeilen werden nachträglich eingeordnet.
  - Technik: Herkunft jeder Zeile über die Aufrufkette (`debugstack`, erstes Addon ohne Peon_Tooltip und Blizzard_*), Blizzard-Zeilen und ihre Art über `TooltipDataProcessor.AddLinePostCall`; Ordnen im Gegenstands-Nachlauf, der beim Einloggen angemeldet wird (= nach allen anderen Addons); Texte, Farben, Schrift und Umbruch werden in die vorhandenen Zeilen umgeschrieben, überzählige geleert. Geheime Texte: nichts wird angefasst.
  - Neue Einstellungen: `itemParts`, `itemBorder`, `itemOrder`, `itemHidden`, `itemKnown` (bleibt bei „Standardwerte“), `itemSepId`. Bereiche für Peon_Feedback: zusätzlich „Gegenstands-Tooltip“ und „Rahmenfarbe“.
  - Ohne Prüfschritt vorab gebaut (KarloDerBaer: Forever verhält sich bei Tooltips wie Retail). **Im Spiel prüfen:** Stimmt die Einteilung (`/ttp teile`)? Erkennt es BagBrother, AtlasLoot, AtlasBIStooltips, ItemTooltipProfessionIcons, Broker, Ledger? Werden ausgeblendete Zeilen sauber entfernt (keine Lücken)? Verkaufspreis mit Münzen beim Verschieben? Trennlinie sichtbar?

## 0.5.3

- 0.5.3 (02.10.2026): meldet Bereiche für Peon_Feedback (Position, Aussehen, Spielerinfos, Kampfmodus, Symbole, Optionen); eine Zeile am Ende von Tooltip.lua, sonst unverändert.

## 0.5.2

- 0.5.2 (29.09.2026): Rahmenfarbe und Kampfmodus als Auswahllisten.
