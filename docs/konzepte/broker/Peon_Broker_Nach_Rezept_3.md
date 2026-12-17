# Peon_Broker: Nach Rezept, dritte Runde (Entwurf)

Stand: freigegeben von KarloDerBaer am 17.12.2026 mit eigener Aufteilung (Abschnitt 10, gilt vor den Varianten A bis C). Baut auf Broker 0.191.0 auf (Konzept `Peon_Broker_Nach_Rezept_2.md`). Wunsch von KarloDerBaer: „Die Einkaufsliste ist noch sehr unübersichtlich. Vielleicht wäre links doch eine Auflistung der Rezepte sinnvoll und rechts nur die Materialien.“ Betrifft nur Peon_Broker, Reiter Listen, Ansicht **Nach Rezept**. Die anderen Einkaufslisten bleiben, wie sie sind.

## 1. Was heute stört (Broker 0.191.0, gemessen am Code)

| Beobachtung | Ursache |
|---|---|
| Namen stark abgeschnitten | Die rechte Liste ist etwa 520 breit. Die festen Spalten (Brauche 64, Fehlt 60, Status 100, Kaufen 130, Löschen 30) belegen 384. Für Symbol und Namen bleiben etwa 145, davon gehen je Ebene noch drei Leerzeichen Einrückung und das Plus oder Minus ab. Auf der dritten Ebene bleiben etwa 100. |
| „Normal“, „Teuer“ und „Alle“ liegen unter den Knöpfen | Der Knopf ist 122 breit. Texte wie „3 kaufen 62s 7c“ oder „Alle kaufen 14s 18c“ mit Münzsymbolen sind breiter. Blizzards Knopf schneidet nicht ab, der Text ragt links über den Rand in die Spalte Status. |
| Rotes Löschsymbol überlappt | Die Spalte Löschen (30) folgt direkt auf den Knopf, der Knopf reicht fast bis an den Rand seiner Spalte. |
| Links viel leere Fläche | Oben stehen die Listen (meist nur „Nach Rezept“), unten erscheinen Einstellungen nur, wenn eine Zeile gewählt ist. |
| Schwer zu lesen, was zu tun ist | Rezept, Zwischenprodukt, dessen Zutaten und der Rest wegen Abklingzeit stehen alle in einer Liste. Gleiche Zutaten mehrerer Rezepte stehen mehrfach da. |

## 2. Gemeinsame Regeln für alle Varianten

Gelten unabhängig von der Wahl und beheben die Überlappungen:

1. **Preis und Knopf getrennt.** Eine Spalte **Preis** (rechtsbündig, Geld wie überall) und daneben ein schmaler Knopf mit kurzem Wort: **Kaufen**, **Abfragen**, **Trotzdem**, **Rest kaufen**. Der Knopf trägt keinen Preis mehr, darum passt der Text immer hinein.
2. **Status als Farbe des Preises** statt eigener Spalte: grün günstig, weiß normal, rot teuer. Der Tooltip nennt das Wort und den üblichen Bereich wie heute. Spart 100 Punkte.
3. **Löschen nicht mehr als Spalte rechts.** Ein Rezept löscht man dort, wo es steht (Rechtsklick oder × in der Rezeptliste), Zutaten löscht man ohnehin nicht.
4. **Namen in Schrift 12** (`GameFontHighlight`) statt Arial 14, wie Blizzard Namen in engen Listen zeigt. Passt etwa ein Drittel mehr Zeichen hinein. Reicht es trotzdem nicht, steht der volle Name im Tooltip (wie heute).
5. Kein Gold-Knopf in der Liste. Der Gold-Knopf gehört je Bereich höchstens einmal zur wichtigsten Aktion (`Peon_UI_Design.md`, Abschnitt 6).

Spalten rechts danach: Gegenstand (frei), Brauche 50, Fehlt 50, Preis 96, Knopf 84. Für den Namen bleiben so etwa 240 statt 145.

## 3. Variante A: Rezepte links, rechts Herstellen und Einkaufen getrennt (Empfehlung)

Links stehen die Rezepte. Rechts zwei Abschnitte untereinander: oben, was man **selbst herstellt** (die Zwischenprodukte), darunter, was man **einkauft**, flach und zusammengezählt. Kein Baum mehr.

### 3.1 Links

Oben die Listen wie heute. Ist **Nach Rezept** gewählt, klappt der Eintrag auf und zeigt darunter seine Rezepte (wie eine Kategorie im Auktionshaus). Ganz oben steht **Alle Rezepte**.

```
Listen
▼ Nach Rezept                         3
    Alle Rezepte                  32g 10s
    Echtsilberumwandler x1    2/5  14s 18c
    Elixier des Mungos x20    ✓   bereit
    Schwerer Seidenverband x20 0/3  4g 10s
  Erze                                  6
  Kräuter                               4
```

- Je Rezept: Name mit Menge, **Fortschritt** (Zutaten da von Zutaten gesamt, bei allem da ein grünes Häkchen), **Preis** der noch fehlenden Zutaten. Fertig hergestellt grau „fertig“, ohne Menge orange „Menge eintragen“ (wie heute).
- Rechtsklick auf ein Rezept: Menge ändern, Twinks berücksichtigen, Fertig bis, Löschen. Klick auf × am Ende der Zeile löscht (mit Rückfrage).

Unten links (heute leer, solange keine Zeile gewählt ist) steht das **gewählte Rezept**:

```
Echtsilberumwandler
Menge            [ 1 ]  ──●──────
[x] Twinks berücksichtigen
Fertig bis       [ Jetzt ▾ ]
────────────────────────────────
Zutaten da          2 von 5   ████░░░░
Fehlt noch etwa       14s 18c
Herstellen bereit   1 von 6 Echtsilberbarren
         [   Alle kaufen   ]   (Gold-Knopf)
```

Wählt man rechts eine Zeile, zeigt dieselbe Fläche die Zutat (Selbst herstellen, Beruf, Abklingzeit, Kaufen statt herstellen, wie heute). Ein Klick auf das Rezept links holt die Rezeptansicht zurück.

### 3.2 Rechts

```
Selbst herstellen                     Brauche  Fehlt   Abklingzeit      
⚗ Echtsilberbarren                       6      6     bereit, 1 von 6   [ Trotzdem ]
     für Echtsilberumwandler
⚗ Mithrilbarren                          2      0     erledigt

Einkaufen                             Brauche  Fehlt        Preis      
  Stabiler Lederriemen                   2      2          8g 70s     [ Kaufen ]
  Echtsilberbarren (Rest)                5      5          2g 10s     [ Kaufen ]
  Elementarerde                          4      1             26s     [ Kaufen ]
  Elementarfeuer                         1      1               ?     [ Abfragen ]
  Mithrilerz                            12      0                     erledigt
  Silberfaden                            3      0           Händler   
```

- **Selbst herstellen:** jedes Zwischenprodukt eine Zeile, gleich welche Ebene. Darunter klein und grau, wofür es gebraucht wird, wenn das nicht das gewählte Rezept selbst ist (bei Alle Rezepte immer). Spalte Abklingzeit statt Preis: „bereit“, „bereit, 1 von 6“, „ab 20:31“, leer ohne Abklingzeit. Knopf **Trotzdem** (kaufen, mit Rückfrage wie heute). Uhr hinter dem Namen bei Abklingzeit, Münze, wenn Kaufen günstiger ist (wie heute).
- **Einkaufen:** jede Zutat einmal, auch die Zutaten der Zwischenprodukte und der Rest wegen Abklingzeit („(Rest)“). Gleiche Zutaten mehrerer Zwischenprodukte zählen zusammen. Preis in der Farbe des Status. Knopf Kaufen, Abfragen oder Rest kaufen (Twinks). Erledigte Zeilen grau unten.
- **Alle Rezepte:** dieselben zwei Abschnitte über alle Rezepte zusammengezählt. Das ist der Einkaufszettel aus Variante C der zweiten Runde.
- Twinks: Hat ein Rezept den Haken, zählt ihr Vorrat wie heute. Die Zeile zeigt hinter Fehlt ein kleines blaues „+2 Twinks“, der Tooltip nennt sie.
- Tooltip einer Zeile wie heute, dazu „Gebraucht für: Echtsilberumwandler (2), Echtsilberbarren (3)“.

**Vorteil:** Kurz und klar. Was zu tun ist, steht in zwei Listen: herstellen und kaufen. Keine Einrückung, die Namen haben die ganze Breite. Gleiche Zutaten stehen einmal da. Die linke Fläche ist immer genutzt.
**Nachteil:** Man sieht nicht mehr auf einen Blick, welche Zutat zu welchem Zwischenprodukt gehört (nur grau darunter und im Tooltip). Größerer Umbau der Ansicht, die Rechnung in `Orders.Plan` bleibt.

## 4. Variante B: Rezepte links, rechts der Baum nur des gewählten Rezepts

Links wie Variante A (Rezepte mit Fortschritt und Preis, darunter das gewählte Rezept). Rechts der Baum wie heute, aber nur für ein Rezept. Die Rezeptzeile entfällt rechts, die Zutaten rücken eine Ebene nach links.

```
Gegenstand                            Brauche  Fehlt        Preis      
  Stabiler Lederriemen                   2      2          8g 70s     [ Kaufen ]
▼ ⚗ Echtsilberbarren   ⏱ bereit 1 von 6   6      6                     [ Trotzdem ]
  │  Mithrilbarren                       1      0                     erledigt
  │  Elementarerde                       2      1             26s     [ Kaufen ]
  └  Rest wegen Abklingzeit              5      5          2g 10s     [ Kaufen ]
  Elementarfeuer                         1      1               ?     [ Abfragen ]
```

- Zwischenprodukte als eigene Ebene: hellgrüner Hintergrund über die ganze Zeile, Symbol des Berufs vorn, Plus oder Minus. Ihre Zutaten mit einer feinen Linie davor, eine Einrückung von 14 Punkten statt Leerzeichen.
- Abklingzeit kurz hinter dem Namen des Zwischenprodukts, voll im Tooltip und links.
- Alle Rezepte: alle Bäume untereinander wie heute, je Rezept eine goldene Zwischenüberschrift ohne Knöpfe.

**Vorteil:** Der Baum bleibt, man sieht die Herkunft jeder Zutat. Weniger Umbau als A.
**Nachteil:** Bleibt bei drei Ebenen tiefer und unruhiger als A. Gleiche Zutaten stehen mehrfach da.

## 5. Variante C: Eine Liste wie heute, nur aufgeräumt

Links bleibt die Liste der Listen. Rechts der Baum wie heute mit allen Rezepten, aber mit den gemeinsamen Regeln aus Abschnitt 2 (Preis und Knopf getrennt, Status als Farbe, schmalere Spalten, Einrückung als Linie wie in B). Die leere Fläche unten links zeigt ohne gewählte Zeile eine Übersicht aller Rezepte (Rezepte bereit, Zutaten fehlen, Gesamtpreis, Gold-Knopf **Nächstes kaufen**).

**Vorteil:** Kleinster Umbau, alles bleibt an seinem Ort.
**Nachteil:** Die Liste bleibt lang und gemischt. Das eigentliche Problem (zu viel in einer Liste) bleibt.

## 6. Vergleich

| | A | B | C |
|---|---|---|---|
| Namen voll lesbar | ja, ohne Einrückung | meist, Einrückung klein | meist |
| Was kaufe ich? | eine flache Liste | im Baum suchen | im Baum suchen |
| Herkunft einer Zutat | grau darunter, Tooltip | im Baum | im Baum |
| Linke Fläche | Rezepte und Rezept | Rezepte und Rezept | Übersicht |
| Umbau | groß | mittel | klein |

## 7. Empfehlung

**Variante A.** Sie trennt, was man tun muss, in zwei kurze Listen und braucht keine Einrückung. Wer die Herkunft sehen will, hat sie im Tooltip. Die Rechnung (`Orders.Plan`, Abklingzeit, Twinks, Trotzdem kaufen) bleibt unverändert, nur die Anzeige wird neu gebaut.

## 8. Bauabschnitte (für Variante A)

1. **Spalten aufräumen** (gilt für jede Variante): Preis und Knopf getrennt, kurze Knopftexte, Status als Farbe, Spalte Löschen weg, Schrift 12 für Namen. Behebt die Überlappungen allein schon.
2. **Rezepte links:** Nach Rezept klappt in der Liste der Listen auf (Alle Rezepte, je Rezept Fortschritt und Preis, × und Rechtsklick). Merkt sich das gewählte Rezept (`char.orderSel`, neu).
3. **Rezept unten links:** Menge, Twinks, Fertig bis, Fortschritt (`UI.Progress`), Preis, Gold-Knopf **Alle kaufen**. Die Einstellungen der Zutat bleiben wie heute.
4. **Rechts zwei Abschnitte:** Selbst herstellen und Einkaufen aus den Zeilen von `Orders.Plan`, zusammengezählt je Gegenstand, mit Zwischenüberschriften, Tooltip „Gebraucht für“.

1 bis 4 passen in ein Release. Kern bleibt unverändert (Knöpfe in Zeilen gibt es seit API 32).

## 9. Offene Fragen an KarloDerBaer

1. Welche Variante (A, B oder C)?
2. Bei A: Sollen erledigte Zutaten unten grau stehen bleiben oder ganz verschwinden (mit Zahl „3 erledigt“ unter der Liste)?
3. Soll **Alle Rezepte** beim Öffnen gewählt sein oder das zuletzt gewählte Rezept?

## 10. Entscheidung von KarloDerBaer (17.12.2026): eigene Aufteilung

Gilt vor den Varianten A bis C. Die gemeinsamen Regeln aus Abschnitt 2 gelten weiter.

**Links zwei Listen übereinander, beide mit Bildlaufleiste:**

- Oben die klassischen Einkaufslisten für einzelne Gegenstände. Das Feld ist klein, höchstens 4 Listen sind gleichzeitig zu sehen. Rechtsklick wie bisher (Neu, Umbenennen, Löschen).
- Darunter die Rezepte, nur mit Namen (und Symbol). Fertig grau, ohne Menge orange, bereit grün. Rechtsklick: Löschen mit Rückfrage.
- Gewählt ist immer genau eins: eine Liste oder ein Rezept. Rechts steht immer nur ein Rezept, kein „Alle Rezepte“.

**Rechts drei Bereiche untereinander:**

1. **Rezept** (nur bei einem Rezept): Symbol und Name, darunter grau, wie viele Zutaten da sind und was noch fehlt. Rechts der Gold-Knopf **Alle kaufen** (ohne Abfrage **Abfragen**). Darunter Menge, Twinks berücksichtigen und Fertig bis (nur mit Abklingzeit).
2. **Zutaten** als Baum ohne Rezeptzeile, die Zutaten beginnen ganz links. Spalten Gegenstand, Brauche, Fehlt, Preis (Farbe = Status), Knopf (Kaufen, Abfragen, Trotzdem, Rest kaufen). Erledigte Zutaten bleiben grau stehen. Bei einer Liste die bisherigen Spalten.
3. **Einstellungen der gewählten Zeile:** bei einer Liste Brauche mit Regler (bei der Beobachtung verkaufen ab), bei einem Rezept je Zutat Selbst herstellen mit Beruf, Abklingzeit und Kaufen statt herstellen. Ohne gewählte Zeile ein Hinweis.

```
┌ Listen ──────────────┐ ┌ Rezept ─────────────────────────────────────────┐
│ Erze               6 │ │ [i] Echtsilberumwandler              [Alle kaufen]│
│ Kräuter            4 │ │     2 von 5 Zutaten da, fehlt etwa 14s 18c       │
│ Stoffe             2 │ │ Menge [1]  [x] Twinks berücksichtigen  Fertig bis│
├ Rezepte ─────────────┤ ├ Zutaten ────────────────────────────────────────┤
│ Echtsilberumwandler  │ │   Stabiler Lederriemen    2   2    8g 70s [Kaufen]│
│ Elixier des Mungos   │ │ ▼ Echtsilberbarren ⏱      6   6    bereit[Trotzdem]
│ Schwerer Seidenverb. │ │     Mithrilbarren         1   0  erledigt         │
│                      │ ├ Einstellungen ──────────────────────────────────┤
│                      │ │ [x] Selbst herstellen   Alchemie: <Charakter>    │
└──────────────────────┘ └─────────────────────────────────────────────────┘
```

Bauabschnitte: alles in einem Release (Broker 0.192.0). Gemerkt wird das gewählte Rezept je Charakter (`char.orderSel`).

## 11. Vierte Runde nach dem ersten Blick im Spiel (KarloDerBaer 17.12.2026)

Gebaut ab Broker 0.194.0 mit Kern 0.33.0 (API 33).

1. **Selbst herstellen in der Liste:** Der Bereich Einstellungen unter den Zutaten betraf nur „Selbst herstellen“ und entfällt bei Rezepten. Stattdessen eine schmale Spalte **Selbst** mit Blizzards Haken bei jeder Zutat, die ein eigener Charakter herstellen kann. Haken an herstellen, Haken aus kaufen. Beruf, Abklingzeit und Hinweise stehen im Tooltip. Dafür bekommt `UI.Table` im Kern eine Spalte mit Haken (API 33).
2. **Blöcke je Zutat:** Trennstrich vor jeder Zutat, die direkt zum Rezept gehört, jeder zweite Block leicht hinterlegt. Eine halbe Leerzeile geht in der Tabelle nicht (alle Zeilen gleich hoch).
3. **Spalte Fehlt** statt Brauche und Fehlt: „10 von 12“ heißt 10 fehlen von 12 gebrauchten. Gewählt, weil man hier sehen will, was zu kaufen ist.
4. **Regler bei der Menge** im Bereich Rezept, Twinks berücksichtigen und Fertig bis eine Zeile tiefer.

```
│ [i] Extrem sicherer Transporter: Gadgetzan             [Alle kaufen] │
│     0 von 8 Zutaten da, fehlt 7g 34s 52c                             │
│ Menge [ 1 ]  ◀──●──────────▶                                         │
│ [ ] Twinks berücksichtigen                    Fertig bis [Jetzt ▾]   │
├ Zutaten ───────────────────── Selbst ── Fehlt ────── Preis ──────────┤
│ Mithrilbarren                          10 von 12 1g 18s 80c [Kaufen] │
│ ──────────────────────────────────────────────────────────────────── │
│ ⊟ Echtsilberumwandler          [x]     2 von 2               [Trotzdem]
│   ⊟ Echtsilberbarren ⏱         [x]     3 von 4   bereit 20:31        │
│       Echtsilberbarren (Rest)          3 von 3          60s [Kaufen] │
```

## 12. Fünfte Runde (KarloDerBaer 17.12.2026)

Gebaut ab Broker 0.195.0.

1. **Unterwegs bei Mithrilbarren:** kein Fehler. Am 17.12.2026 um 20:49 und 20:50 kaufte der Knopf „Alle kaufen“ nacheinander 2 Elementarluft, 4 Elementarerde und 11 Mithrilbarren (Gold des Charakters sank in der Zeit um etwa 6g 74s). Käufe im Auktionshaus kommen per Post. Bis die Ware in Taschen oder Bank liegt, zählt sie als unterwegs. Der Tooltip nennt jetzt die Zeit des Kaufs.
2. **Reihenfolge:** Zutaten, die ein eigener Charakter herstellen kann, stehen auf jeder Ebene unten.
3. **Selbst an, Herstellen günstiger:** kein Knopf. Kaufen geht über den Haken.
4. **Selbst an, Kaufen günstiger:** Knopf **Kaufen**, darunter die Zeile „Kauf günstiger als Herstellung“ mit der Ersparnis, Vorgabe zugeklappt.
   - Zugeklappt: Broker plant Kaufen. Das Produkt zählt bei Fehlt und Alle kaufen, seine Zutaten nicht (Entscheidung KarloDerBaer).
   - Aufgeklappt: Broker plant Herstellen, die Zutaten stehen darunter und zählen bei Alle kaufen. Der Knopf Kaufen fragt nach.

```
│ Echtsilberumwandler            [x]     2 von 2      1g 20s  [Kaufen] │
│    ⊞ Kauf günstiger als Herstellung (spart etwa 40s)                 │
```
