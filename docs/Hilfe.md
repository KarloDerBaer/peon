# Hilfe zu den Peon-Addons

Hier steht kurz, was jedes Addon tut, wie du es bedienst und wo du es einstellst. Der Peon Manager zeigt denselben Text unter **Hilfe**.

Alle Addons haben ihre Einstellungen im Spiel unter **Einstellungen > AddOns > Peon**. Tastenbelegungen stehen unter **Tastaturbelegung > AddOns**. Nach Änderungen an Addons reicht im Spiel `/reload`.

## Peon

Der gemeinsame Kern. Ohne ihn läuft kein anderes Peon-Addon.

- `/peon` öffnet die Einstellungen, `/peon list` zeigt die geladenen Addons.
- `/peon fehler` zeigt gespeicherte Fehler, `/peon fehler leeren` löscht sie.
- `/peon neu` zeigt die Hinweise der Addons noch einmal.
- **Gegenstandsmenü:** Strg und Rechtsklick auf einen Gegenstand öffnet ein Menü der Peon-Addons (einstellbar).
- **Daten teilen:** Peon tauscht still kleine Datenpakete mit anderen Peon-Nutzern aus, zum Beispiel für die Rezepte deiner Freunde. Im Chat erscheint nichts. `/peon teilen aus` schaltet es ab, `/peon teilen an` wieder ein.
- **Profile:** Alle Charaktere nutzen das Profil „Standard“. Unter **Peon > Profile** oder mit `/peon profil benutzen <Name>` bekommt ein Charakter ein eigenes Profil (ein neuer Name startet als Kopie der jetzigen Einstellungen). Was du einstellst, gilt dann für alle Charaktere mit diesem Profil. `/peon profil standard` wechselt zurück. Fensterpositionen und die Daten der Addons gelten immer für alle.

## Peon_Broker

Helfer fürs Auktionshaus mit eigenem Fenster und Reitern direkt im Auktionshaus.

- `/broker` öffnet und schließt das Broker-Fenster, `/broker optionen` die Einstellungen.
- **Komplettscan:** Knopf oben im Auktionshaus oder `/broker scan`. Danach kennt Broker die Preise des ganzen Markts.
- **Reiter:** Markt (Preise und Suche), Verkaufen (Rat zum Preis, erkennt Lockangebote), Auktionen, Einkaufen (Einkaufslisten), Fokus (ein Gegenstand genau beobachtet, Modi Aufkauf und Schnellkauf), Beobachten (Preisalarm), Chancen (vom Peon Manager und aus dem Radar-Scan, Unterreiter Markttausch mit der Auswahl des Managers für eigenes und neutrales Haus, einschalten in den Einstellungen der Chancen), Mehr (Gegenstand, Vergleich mit dem neutralen Haus mit Suche und anderes).
- **Tooltip:** zeigt Preise, Trend und Bestand. Die Teile stellst du unter Peon > Broker ein.
- **Beobachten und Seitenleiste:** je eine Liste für Limitkauf, Direktkauf und Aufkauf. Der Stern im Einkaufen setzt den Gegenstand in die Liste des offenen Tabs. Die Liste Aufkauf zeigt Kaufen bis, Zielpreis und den möglichen Gewinn.
- **Listen:** Der Knopf Kaufen in der Zeile kauft, was noch fehlt, aber nie über dem Höchstpreis. „Alle kaufen“ nimmt mit jedem Klick den nächsten fehlenden Gegenstand.
- **Nach Rezept** im Reiter Listen: deine Rezepte mit ihren Zutaten. Links stellst du die Menge ein und mit „Twinks berücksichtigen“, ob der Vorrat deiner anderen Charaktere mitzählt. Die Spalte Status sagt, ob der Preis gerade günstig, normal oder teuer ist. Der Knopf in der Spalte Kaufen kauft eine Zutat mit einem Klick, der Knopf in der Zeile des Rezepts kauft mit jedem Klick die nächste fehlende Zutat. Plus und Minus klappen die Zutaten auf und zu, auch bei Zwischenprodukten. Decken deine Twinks den Rest, kannst du ihn über „Rest bei Twinks“ trotzdem kaufen. Was ein eigener Charakter herstellen kann, steht auf „Selbst herstellen“. Ist Kaufen günstiger, zeigt eine Münze das an. Mit „Trotzdem kaufen“ kaufst du es trotzdem. Bei Rezepten mit Abklingzeit stellst du beim Rezept „Fertig bis“ ein, den Rest kauft Broker.
- **Tasten:** „Fokus: kaufen“ und „Fokus: nächster Treffer des Radars“.
- Mit dem Peon Manager und seinem Modul Peon Broker Client bekommt Broker zusätzlich Preise aus der Blizzard-API und Chancen.

## Peon_Ledger

Bestand aller Charaktere und ein Buch über Einnahmen und Ausgaben.

- `/ledger` öffnet das Fenster mit Übersicht, Bestand, Buch, Verlauf und Info.
- `/ledger <Name oder Link>` zeigt einen Gegenstand.
- **Peon Post:** eigenes Postfenster mit Eingang, Einsammeln und Senden (abschaltbar).
- **Tooltip:** zeigt, wie viel davon deine Charaktere haben und was es gekostet hat.
- **Markttausch:** Ledger merkt sich, ob du im eigenen oder im neutralen Auktionshaus gekauft und verkauft hast. Das Buch zeigt den Gewinn aus Tauschen zwischen den Häusern als „davon Markttausch“.
- **Taste:** „Gegenstand unter der Maus in Ledger zeigen“.
- Bank und Post kennt Ledger erst, wenn der Charakter sie einmal geöffnet hat.

## Peon_Bags

Taschen, Bank und Gildenbank in je einem eigenen Fenster.

- Die Taste B öffnet die Taschen wie gewohnt. `/peon bags` öffnet sie auch, `/peon bags optionen` die Einstellungen.
- **Suche** oben im Fenster, **Sortieren** per Knopf.
- **Einstellen:** Knopf im Fenster. Dort wählst du Kategorien, eigene Bereiche und das Layout.
- Eigene Bereiche: einen Gegenstand auf die Überschrift eines eigenen Bereichs ziehen, dann bleibt er dort.

## Peon_Profession

Hilfe beim Herstellen, Einkaufen, Ansehen und Finden von Rezepten.

- `/prof` öffnet das Fenster Peon Berufe mit dem Codex und den Abklingzeiten.
- **Berufsfenster:** zeigt Kosten und Gewinn je Rezept.
- **Abklingzeiten** (dritter Knopf im Codex): wann Rezepte wie Transmutationen auf deinen Charakteren wieder bereit sind. Ist eines bereit, meldet Profession es im Chat mit Ton (Einstellungen unter Peon > Profession).
- **Einkaufsliste** im Berufsfenster: Mit dem Haken kommt das Rezept in Broker auf die Einkaufsliste (Reiter Listen, „Nach Rezept“). Die Menge trägst du dort ein. Ohne Haken ist es wieder herunter.
- **Codex:** alle Rezepte mit Herkunft, Sammelgebiete für Erze, Kräuter und Fische, dazu die Rezepte deiner Freunde und Gilde (`/prof freunde`).
- `/prof vergessen` liest die Rezepte neu, wenn etwas falsch zugeordnet ist.

## Peon_Warhorn

Gruppensuche mit Filtern statt Blizzards Liste.

- `/warhorn` öffnet die Gruppensuche, `/warhorn suchen` sucht neu.
- **Filter** nach Rolle, Klasse und Stufe für Gruppen und Mitspieler.
- **Eintragen** und **Wer-Liste** als eigene Seiten. Rechtsklick auf einen Eintrag zum Anflüstern oder Einladen.
- **Flüstervorlagen** mit Platzhaltern unter Einstellungen, auf Deutsch und Englisch. Rechtsklick bietet „Schnell anflüstern“ je Sprache, Shift+Doppelklick flüstert in der Standardsprache, Alt+Shift+Doppelklick in der zweiten. Im Fenster „Platzhalter und Sprachen“ lassen sich Rollen, Klassen, Dungeons mit Kürzel und weitere Sprachen einstellen.
- **Taste:** „Gruppensuche: Suchen“. Eine neue Suche startet nur auf Knopfdruck oder per Taste, das verlangt das Spiel.
- Mit dem Addon ForeverDungeonJournal übernimmt Warhorn den gesuchten Dungeon.

## Peon_Fishing

Angeln mit einem Klick und automatischem Ausrüstungswechsel.

- `/fp` öffnet die Einstellungen, `/fp toggle` schaltet den Angelmodus an oder aus.
- Im Angelmodus angelst du per Doppelklick oder mit der Angel-Taste (Auswerfen und Einholen auf einer Taste).
- Köder legt Peon Fishing selbst an, wenn du es einstellst. Ein Warnton meldet, wenn ein Fisch anbeißt.
- Einholen geht im Angelmodus auch mit der Taste „Mit Ziel interagieren“ des Spiels. Auf Wunsch klingt dabei der Interaktionston, sobald du den Schwimmer einholen kannst.
- **Tasten:** „Angelmodus an/aus“, „Angeln (Auswerfen / Einholen)“, „Waffen anlegen (auch im Kampf)“.
- `/fp fische` zeigt deine Fänge je Gebiet, `/fp statistik` eine Übersicht.

## Peon_ClassBuddy

Kleine Helfer je Klasse.

- `/peon classbuddy` öffnet die Einstellungen.
- **Schurke:** runde Combo-Punkte über dem Namensschild des Gegners, Größe und Farben einstellbar.
- **Schurke, Gifte:** Mit der Taste „Gift auftragen“ oder dem Makro `/click PeonClassBuddyPoison` legst du das nächste fehlende oder bald ablaufende Gift auf, zuerst auf die Haupthand, dann auf die Nebenhand. Welches Gift auf welche Hand kommt, stellst du im Reiter „Gifte“ ein. Der Klassenbuddy erinnert dich, wenn ein Gift fehlt oder knapp wird. `/peon classbuddy gifte` zeigt den Stand. Im Peon Panel gibt es den Eintrag „Gifte“: Linksklick trägt auf, Rechtsklick wählt das Gift je Waffe.
- Der Klassenbuddy zeigt nur die Helfer deiner Klasse.
- **Hexenmeister:** vernichtet überzählige Seelensplitter, wenn du einen Zauber wirkst. Dazu gibt es die Taste „Seelensplitter vernichten“ und das Makro `/click PeonClassBuddyShard`.
- **Alle Klassen, Presets:** Ein Preset wie „Kampf 1“ oder „Meucheln“ stellt mit einem Klick Talentgruppe, Ausrüstungsset und Aktionsleisten ein. `/peon classbuddy preset` öffnet das Fenster. „Neu“ übernimmt alles, wie es gerade ist. Das aktive Preset speichert jede Änderung an den Leisten sofort mit. Im Reiter „Leisten“ wählst du, welche Leisten zu den Presets gehören. Leisten ohne Haken sind gemeinsame Leisten, die kein Preset anfasst. Fährst du mit der Maus über eine Leiste, leuchten ihre Knöpfe auf. Wechseln geht über das Fenster, den Panel-Eintrag „Presets“ (Linksklick zeigt die Auswahl, Rechtsklick öffnet das Fenster), die Tasten „Preset 1“ bis „Preset 5“ und „Nächstes Preset“ oder `/peon classbuddy preset <Name>`. Wechselst du die Talentgruppe in Blizzards Talentfenster, lädt der Klassenbuddy das zuletzt genutzte Preset dieser Gruppe. Im Kampf wartet der Wechsel bis zum Kampfende.

## Peon_Tooltip

Ein besserer Tooltip.

- `/ttp` öffnet die Einstellungen.
- Der Tooltip folgt der Maus. Größe, Deckkraft, Rahmenfarbe und das Verhalten im Kampf sind einstellbar.
- Im Gegenstands-Tooltip kannst du Teile ausblenden und anders sortieren.

## Peon_Panel

Eine Leiste oben am Bildschirm und ein verschiebbares Panel für die Symbole der Peon-Addons.

- `/peon panel` öffnet die Einstellungen.
- Rechtsklick auf die Leiste oder einen Eintrag öffnet das Menü: anzeigen, verschieben, Text oder nur Symbol.
- Dazu gibt es Einträge wie XP, Zone, Koordinaten, Uhr, Haltbarkeit, Freunde und Gilde.

## Peon_Mover

Fenster von Blizzard und Peon verschieben und in der Größe ändern.

- Fenster an der Titelleiste ziehen, um sie zu verschieben. Strg und Mausrad ändert die Größe. Umschalt und Rechtsklick auf die Titelleiste setzt Position und Größe zurück.
- `/peon mover` öffnet die Einstellungen, `/peon mover zuruecksetzen` setzt alle Fenster zurück.

## Peon_Feedback

Fehler und Ideen direkt im Spiel aufschreiben.

- `/feedback` öffnet das Fenster. Schreib auf, was dir auffällt, und wähle Addon und Art.
- Der Knopf **An Manager** übergibt die Einträge an den Peon Manager. Dort siehst du sie unter **Rückmeldungen** und sendest sie mit einem Klick.

## Peon_Tribute

Viele Abgaben derselben wiederholbaren Quest an einem NPC hintereinander, für Ruf oder Währung.

- **Merken:** Gib die Quest einmal von Hand ab und klicke in der Schublade am NPC-Fenster „Merken“. Alle anderen Quests fasst Tribute nie an.
- **Alle abgeben** gibt die Quest so oft ab, wie die Taschen hergeben. Schließt der NPC das Fenster nach jeder Abgabe, sprich ihn erneut an, dann geht es von selbst weiter.
- Die **Schublade** zeigt mögliche Abgaben, Ruf der Fraktion und die Belohnung je Abgabe. Ein Klick auf das Logo fährt sie aus oder ein.
- In den Einstellungen stehen alle gemerkten Quests mit **Rufgrenze** je Fraktion und **fester Belohnung**, wenn eine Quest mehrere zur Wahl hat.
- Shift, Kampf, volle Taschen oder die Rufgrenze halten die Serie an. Danach steht eine Zusammenfassung im Chat.
- **Taste:** „Nächster Schritt der Abgabe“. Wartet die Serie, spricht diese Taste den NPC an.
- `/tribute` öffnet die Einstellungen, `/tribute liste` zeigt die gemerkten Quests, `/tribute stopp` hält an.

## Peon_Bridge

Die Verbindung zwischen Spiel und Peon Manager. Sie wird mit dem Manager installiert und arbeitet unsichtbar.

- `/peon bridge status` zeigt, ob der Manager verbunden ist und wann er zuletzt Daten geschickt hat.

## Peon Manager

Das Programm für Windows installiert und aktualisiert die Addons. Die Seitenleiste hat sechs Einträge, ihre Unterreiter stehen oben auf der Seite. Der zuletzt gewählte Unterreiter bleibt gemerkt.

- **Heute:** die Startseite. Sie zeigt nur, was gerade zu tun ist: bereite Updates, wie frisch die Daten sind, nicht gesendete Rückmeldungen, was sich jetzt lohnt und den Stand deiner Listen.
- **Chancen:** Spekulation, Marktvergleich und Erfolg (wie oft Chancen aufgegangen sind).
- **Listen:** Einkaufslisten und Beobachten, mit denselben Namen wie in Broker. Änderungen gleicht der Manager mit Broker ab.
- **Markt:** Übersicht (Kennzahlen, Verlauf, Stabilität, Prognosen und mehr), Gegenstände (alle Gegenstände mit Suche) und Händler (was Broker bei Händlern gesehen hat, mit dem Preis im Auktionshaus).
- **Addons:** zeigt neue Versionen. Installiert wird nur, wenn du auf Aktualisieren klickst. Läuft WoW dabei, reicht danach `/reload`.
- **Mehr:** Datenlage, Rückmeldungen (Fehler der Addons und deine Rückmeldungen ansehen, ergänzen und senden), Hilfe und Einstellungen.
- **Einstellungen:** Unter Allgemein stehen WoW-Ordner, Kanal Stabil oder Test, Aussehen, Größe und die Meldungen. Unter Erweitert stehen Suche nach Updates, Zugang zur Blizzard-API, Datenordner und Sicherung, Spieldaten sichern, Aufbewahrung und Grenzen der Chancen.
- **Spieldaten sichern:** Der Manager sichert die Daten der Peon-Addons vor jedem Update und einmal am Tag. Unter Einstellungen, Erweitert holst du einen älteren Stand zurück, wenn WoW geschlossen ist.
- **Größe:** Strg und Plus oder Minus, Strg und Mausrad, Strg und 0 für 100 %.
- **Modul Peon Broker Client** (unter Addons einschaltbar): sammelt die Auktionsdaten von Broker und wertet sie aus. Ohne ihn zeigt die Seitenleiste nur Heute, Addons und Mehr.
- **Marktvergleich:** vergleicht dein Auktionshaus mit dem neutralen über die letzten Tage. Chancen sind Gegenstände, die sich im einen Haus günstig kaufen und im anderen mit Gewinn verkaufen lassen, bewertet nach Preisunterschied, Absatz im Zielhaus und wie beständig der Unterschied ist. Die besten 10 gehen nach jedem neuen Stand an Broker (Chancen, Markttausch), die Anzahl stellst du im Reiter Einstellen ein.

## Peon unterstützen

Peon ist kostenlos. Wenn es dir beim Spielen hilft, freut sich KarloDerBaer über einen Kaffee: https://buymeacoffee.com/karloderbaer. Im Peon Manager geht das auch über **☕ Peon unterstützen** unten in der Seitenleiste.
