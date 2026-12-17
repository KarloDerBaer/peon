# Peon_Broker: Nach Rezept, zweite Runde (Entwurf)

Stand: freigegeben von KarloDerBaer am 17.12.2026 mit den Entscheidungen in Abschnitt 10. Alle Bauabschnitte ab Broker 0.191.0, Kern 0.32.0 (API 32) und Profession 0.12.0. Wünsche von KarloDerBaer aus der Obsidian-Canvas Broker nach der ersten Nutzung von Broker 0.189.0. Baut auf `Peon_Broker_Einkaufsliste_Rezept.md` auf (Abschnitte 3 und 7) und nutzt die Abklingzeiten aus `docs/konzepte/profession/Peon_Profession_Cooldowns.md`. Betrifft Peon_Broker, Peon_Profession und für echte Knöpfe den Kern.

## 1. Ziel

- Die Ansicht **Nach Rezept** im Reiter Listen wird übersichtlicher: Man sieht sofort, welche Zeile zum Rezept gehört, welche ein Zwischenprodukt ist und welche dessen Zutat.
- Was man kaufen kann, sieht aus wie ein Knopf.
- Selbst herstellen ist die Vorgabe. Unter dem Haken steht klar, wer es herstellen kann, in welchem Beruf und ob es eine Abklingzeit hat.
- Broker plant mit Abklingzeiten: Es wird nur so oft selbst hergestellt, wie es die Abklingzeit erlaubt. Den Rest kauft man.
- Kaufen geht immer, auch bei einer Zeile, die selbst hergestellt werden soll.

## 2. So ist es heute (Broker 0.189.0)

- `Orders.Plan` baut je Rezept eine Kopfzeile und darunter die Zutaten. Kann ein eigener Charakter eine Zutat herstellen (`mod:RecipeFor` aus Profession), entscheidet `how` je Zutat: eigene Wahl oder sonst der günstigere Weg (`auto`). Bei Herstellen kommen deren Zutaten eine Stufe tiefer dazu, höchstens drei Stufen.
- Die Stufen unterscheiden sich nur durch drei Leerzeichen Einrückung je Stufe (`B.ORD_INDENT`). Zwischenprodukte tragen grün „(herstellen)“. Nur die Kopfzeile lässt sich zuklappen.
- Die Spalte Kaufen ist eine Textspalte von `UI.Table`. Goldener Text wie „Alle für 14s 18c“, „2 für 8g 70s“ oder „Abfragen“ ist anklickbar, sieht aber nicht so aus.
- Wählt man eine herstellbare Zutat, steht links der Haken **Selbst herstellen** und darunter „Rezept bei: <Charakter>-<Regelsatz>“. Der Name kommt aus `Codex.Me()` in Profession und hängt den Regelsatz an (das Spiel nennt ihn Realm).
- Abklingzeiten kennt weder Profession noch Broker. Broker nimmt an, dass man jedes Zwischenprodukt sofort in jeder Menge herstellt.

## 3. Der Kauffehler (genau eingegrenzt)

**Was passiert:** Steht eine Zutat auf Herstellen (eigene Wahl oder `auto`), lässt sie sich auf keinem Weg kaufen. Beispiel: Echtsilberbarren für den Echtsilberumwandler. Broker plant Herstellen, die Transmutation geht aber nur einmal je Stunde. Die Barren müsste man kaufen, Broker bietet es nicht an.

**Ursache im Code:** Vier Stellen schließen Zeilen mit `how == "craft"` vom Kaufen aus, eine fünfte verhindert, dass ein Kauf außerhalb der Ansicht zählt.

| Stelle | Was sie tut | Folge |
|---|---|---|
| `Buy.lua`, `B.OrderRows` (Zweig `r.how == "craft"`) | setzt für Herstellen-Zeilen weder `r.cell` noch `r.act` | In der Spalte Kaufen steht nur der Preis der Zutaten, kein Knopf. Ein Klick tut nichts (`onClick` prüft `r.act`). |
| `Buy.lua`, `B.BuyRow` | bricht bei `r.how == "craft"` ab | Auch ein Aufruf von anderer Stelle kauft nicht. |
| `Buy.lua`, `B.ToShop` | gibt bei `r.how == "craft"` `false` zurück („Herstellen kauft nicht“) | Der Doppelklick öffnet das Einkaufen nicht. Das eigene Fenster zum Kaufen ist so nicht erreichbar. |
| `Buy.lua`, `B.OrderCell` und `B.BuyOrder` | zählen nur Zeilen zum Kaufen | Der Knopf des Rezepts kauft Zwischenprodukte nie. Das ist so gewollt und bleibt. |
| `Orders.lua`, `O.Plan` (Zweig `how == "craft"`) | trägt die Zeile nicht in `buy` und `total` ein | `O.Missing` liefert `nil`, das Einkaufen kennt keine Menge aus der Liste (`Quick.ListQty`). `O.OnPurchase` verbucht den Kauf nicht als unterwegs, die Zeile plant weiter Herstellen, bis die Barren im Vorrat sind. |

Heute hilft nur, den Haken **Selbst herstellen** bei der Zeile abzunehmen. Dann gilt die Zeile als Kaufen. Das ist umständlich und nimmt die Herstellung ganz weg, auch wenn man einen Teil selbst herstellen könnte.

**Behebung (Bauabschnitt 1, Abschnitt 9):**

- `O.Plan` merkt sich für Herstellen-Zeilen, was ihnen fehlt, getrennt von den Zeilen zum Kaufen (neu `craftNeed[id]`). `O.Missing` liefert diese Menge, wenn der Gegenstand nur hergestellt wird. `O.OnPurchase` verbucht auch dafür einen Kauf als unterwegs. So sinkt Fehlt sofort, und Broker plant die Herstellung nur noch für den Rest.
- `B.OrderRows` gibt Herstellen-Zeilen einen Knopf mit `act = "craftbuy"`. Text am Auktionshaus mit Abfrage: „Trotzdem kaufen“. Ein Klick öffnet die Rückfrage wie bei „Rest bei Twinks“ (`B.AskRest`): ein kleines Fenster mit Menge, Preis und den Knöpfen **Kaufen** und **Abbrechen**.
- `B.BuyRow` lässt Herstellen-Zeilen zu, wenn der Kauf aus dieser Rückfrage kommt (`pre`).
- `B.ToShop` öffnet auch für Herstellen-Zeilen das Einkaufen, mit der fehlenden Menge aus `O.Missing`.
- Der Knopf des Rezepts bleibt bei den Zeilen zum Kaufen. Zwischenprodukte kauft er nicht mit.

## 4. Ebenen deutlicher zeigen

### 4.1 Varianten

**Variante A: Baum in der bisherigen Liste (Empfehlung)**

Alles bleibt eine Liste. Neu:

- Die Rezeptzeile ist abgesetzt: dunklerer Hintergrund über die ganze Breite (`rowBg`, ab API 19), Trennstrich darüber (`rowLine`, ab API 21), Name gold.
- Jedes Zwischenprodukt hat wie das Rezept ein Plus oder Minus und lässt sich einzeln auf- und zuklappen (`fold` je Zeile im Auftrag, Schlüssel ist der Weg, zum Beispiel `"12359"` oder `"12359/12360"`).
- Statt Leerzeichen zeigen Linien die Ebene: `├` und `└` vor der Zutat, `│` für die Ebene darüber. Grafik oder Zeichen, je nachdem, was die Schrift im Spiel zeigt.
- Zwischenprodukte stehen hellgrün mit dem Symbol des Berufs vorn, ihre Zutaten etwas grauer als die Zutaten des Rezepts.

```
▼ Echtsilberumwandler x1                    Status   [ Alle kaufen 14s 18c ]
│ ├ Stabiler Lederriemen      Brauche 2  Fehlt 2      Normal   [ 2 kaufen 8g 70s ]
│ ├ ▼ ⚗ Echtsilberbarren      Brauche 6  Fehlt 6               Herstellen 1, kaufen 5
│ │   ├ Mithrilbarren         Brauche 1  Fehlt 0               erledigt
│ │   └ (5 kaufen)                                    Günstig  [ 5 kaufen 2g 10s ]
│ └ Elementarfeuer            Brauche 1  Fehlt 1               [ Abfragen ]

▶ Schwerer Seidenverband x20                          fehlt etwa 4g 10s  [ Alle kaufen 4g 10s ]
```

Vorteil: Man sieht alle Rezepte auf einmal, wie heute. Wenig Umbau.
Nachteil: Viele Rezepte machen die Liste lang. Dagegen hilft Zuklappen.

**Variante B: Rezepte links, Zutaten rechts**

Links eine schmale Liste der Rezepte (Name, Menge, Ampel bereit oder fehlt). Rechts nur die Zutaten des gewählten Rezepts als Baum.

Vorteil: Ein Rezept ist klar von den anderen getrennt.
Nachteil: Der Platz links ist heute für Listen und Einstellungen der Zeile belegt. Man sieht nicht mehr alles auf einmal, und eine Zutat, die mehrere Rezepte brauchen, sieht man nur je Rezept. Größerer Umbau.

**Variante C: Baum und Einkaufszettel**

Wie A, dazu unten oder im Unterreiter ein flacher **Einkaufszettel**: jede Zutat zum Kaufen einmal, über alle Rezepte zusammengezählt.

Vorteil: Wer nur einkaufen will, hat eine kurze Liste.
Nachteil: Zwei Ansichten derselben Daten. Kann später zu A dazukommen.

### 4.2 Empfehlung

Variante A. Wenn die Liste später zu lang wird, kommt C dazu.

## 5. Echte Knöpfe in der Spalte Kaufen

### 5.1 Varianten

`UI.Table` im Kern kennt nur Text in den Zellen. Ein echter Knopf braucht einen dieser Wege:

**Variante A: Spalte mit Knopf im Kern (Empfehlung)**

Der Kern erweitert `UI.Table` um eine Spalte mit Knopf (neu, die bisherigen Spalten bleiben unberührt): `{ key, title, width, button = function(item) return text, aktiv, gold end, onButton = function(item) end }`. Jede sichtbare Zeile hat dann einen Knopf aus `UIPanelButtonTemplate`, 18 hoch, der beim Bildlauf mitwandert. Neue API-Version 32.

Vorteil: Sauber, auch andere Module können es nutzen (Ledger, Profession). Klick und Tooltip gehören zum Knopf, nicht zur Spalte.
Nachteil: Ein Kern-Release, Broker braucht dann API 32.

**Variante B: Knöpfe nur in Broker über der Tabelle**

Broker legt einen Satz Knöpfe über die sichtbaren Zeilen und setzt sie bei jedem Bildlauf neu.

Vorteil: Kein Kern-Release.
Nachteil: Bricht leicht, wenn die Tabelle sich ändert (Bildlauf, Größe). Nur für Broker.

**Variante C: Nur Aussehen eines Knopfs**

Die Zelle bekommt einen Rahmen und Hintergrund wie ein Knopf, bleibt aber Text.

Vorteil: Schnell.
Nachteil: Kein Drücken, kein Hervorheben unter der Maus. Wirkt nur halb wie ein Knopf.

### 5.2 Texte auf den Knöpfen

| Fall | Heute (goldener Text) | Neu (Knopf) |
|---|---|---|
| Zutat, abgefragt | 2 für 8g 70s | [ 2 kaufen 8g 70s ] |
| Zutat, ohne Abfrage | Abfragen | [ Abfragen ] (außerhalb des Auktionshauses grau) |
| Rezept | Alle für 14s 18c | [ Alle kaufen 14s 18c ] |
| Rest bei Twinks | Rest bei Twinks | [ Rest kaufen ] mit Rückfrage |
| Herstellen-Zeile | nichts | [ Trotzdem kaufen ] mit Rückfrage |
| erledigt, keine Angebote, bereit, Händler | grauer Text | bleibt Text, kein Knopf |

Kein Gold-Knopf in der Liste (Regel aus `Peon_UI_Design.md`: höchstens einer je Bereich).

### 5.3 Empfehlung

Variante A. Bis der Kern so weit ist, bleibt der heutige Text. Variante B lohnt den Aufwand nicht.

## 6. Selbst herstellen als Vorgabe

Heute gilt ohne eigene Wahl der günstigere Weg. Bei fehlenden Preisen oder bei knappen Preisen wechselt die Zeile dadurch zwischen Kaufen und Herstellen, je nach Marktlage.

Neu: Kann ein eigener Charakter eine Zutat herstellen, steht sie ohne eigene Wahl auf **Herstellen**. Das gilt für jedes neue Rezept auf der Liste und für alle Zeilen, bei denen man noch nichts gewählt hat. Eine eigene Wahl (Haken ab) bleibt wie heute je Rezept gespeichert (`how`).

Varianten für die Vorgabe:

- **A: Immer Herstellen (Empfehlung, Wunsch von KarloDerBaer).** Einfach und vorhersehbar. Die Abklingzeit begrenzt die Menge (Abschnitt 8), den Rest kauft Broker.
- **B: Herstellen, außer Kaufen ist deutlich günstiger** (zum Beispiel um mehr als 20 %). Spart Gold, kippt aber wieder je nach Markt.
- **C: Wie heute der günstigere Weg.** Entfällt, weil es dem Wunsch widerspricht.

Der Tooltip der Zeile nennt weiter beide Preise (Kauf und Kosten der Zutaten), damit man selbst sieht, ob sich Kaufen lohnt.

## 7. Anzeige zum Herstellen

### 7.1 Links unter dem Haken

```
[x] Selbst herstellen
    Alchemie: <Charakter>, <Twink>
    Abklingzeit 1 Std.
    Jetzt bereit: 1, nächste um 15:40
```

- Der Name ohne Regelsatz (heute „<Charakter>-<Regelsatz>“). Den Regelsatz zeigt Broker nur, wenn zwei eigene Charaktere gleich heißen.
- Der Beruf aus dem Codex (`prof` in `mod:RecipeFor`), als Name in der Sprache des Spiels.
- Mehrere Berufe kommen kaum vor. Dann eine Zeile je Beruf.
- Ohne Abklingzeit entfallen die letzten zwei Zeilen.
- Ohne bekannte Abklingzeit eines Twinks (er war seit dem Bau nicht eingeloggt): „bei <Twink> unbekannt“.

### 7.2 Tooltip der Zeile

```
Echtsilberbarren
Herstellen: 1 von 6 (Abklingzeit)
Kaufen: 5
Alchemie: <Charakter>
Abklingzeit 1 Std., nächste um 15:40
Kauf je Stück 42s, selbst hergestellt etwa 18s
Doppelklick: im Einkaufen öffnen
```

### 7.3 In der Zeile

Hinter dem Namen ein kleines Uhrsymbol, wenn das Rezept eine Abklingzeit hat. Im Baum steht das Zwischenprodukt mit dem Symbol des Berufs vorn (Abschnitt 4).

## 8. Abklingzeit berücksichtigen

### 8.1 Rechnung

Profession liefert je Rezept die Dauer der Abklingzeit und je Charakter, wann sie wieder bereit ist (`mod:Cooldown`, Konzept Cooldowns Abschnitt 6). Broker rechnet für eine Herstellen-Zeile:

1. Je Charakter, der das Rezept kann: Wie oft geht es bis zum Zeitpunkt **Fertig bis**? Ist die Abklingzeit bis dahin vorbei, einmal, dazu einmal je weitere volle Dauer bis zum Zeitpunkt. Sonst 0.
2. Alle Charaktere zusammen, mal Stück je Herstellung, ergibt die Menge, die sich herstellen lässt.
3. **Herstellen** = kleinere Zahl aus Fehlt und dieser Menge. **Kaufen** = der Rest.
4. Nur der Teil zum Herstellen zieht Zutaten nach sich. Der Teil zum Kaufen zählt wie eine Zeile zum Kaufen (Knopf, Status, Knopf des Rezepts kauft ihn mit).

Rezepte ohne Abklingzeit rechnen wie heute ohne Grenze.

### 8.2 Bis wann? (echte Wahl)

**Variante A: Nur was jetzt bereit ist (Empfehlung als Vorgabe)**

Fertig bis = jetzt. Bei einer Stunde Abklingzeit stellt man einen Barren her, der Rest wird gekauft. Passt zu „ich will jetzt herstellen“.

**Variante B: Fester Zeitraum aus den Einstellungen**

Zum Beispiel 4 Stunden. Bei einer Stunde Abklingzeit plant Broker 5 Barren selbst (jetzt und vier weitere).

**Variante C: Je Rezept wählbar**

Links beim gewählten Rezept eine Auswahl **Fertig bis**: Jetzt, in 1 Std., in 4 Std., morgen, egal. Vorgabe aus A oder B. „Egal“ heißt wie heute ohne Grenze.

Empfehlung: C mit Vorgabe Jetzt. Wer warten kann, stellt das Rezept auf einen späteren Zeitpunkt.

### 8.3 Skizze

```
▼ Echtsilberumwandler x1                     Fertig bis: Jetzt
│ ├ ▼ ⚗ Echtsilberbarren   Brauche 6  Fehlt 6   Herstellen 1, kaufen 5
│ │   ├ Mithrilbarren      Brauche 1  Fehlt 0   erledigt
│ │   └ (5 kaufen)                              Günstig  [ 5 kaufen 2g 10s ]
```

Ist die Abklingzeit gerade nicht bereit: „Herstellen 0 (bereit um 15:40), kaufen 6“.

### 8.4 Welche Charaktere zählen?

- **A: Alle eigenen Charaktere, die das Rezept können (Empfehlung).** Wie die Entscheidung vom 16.12.2026 für Selbst herstellen. Die Zeile nennt, wer herstellt.
- **B: Nur der eingeloggte Charakter.** Einfacher zu verstehen, verschenkt aber die Abklingzeit der Twinks.

## 9. Bauabschnitte

1. **Kauffehler beheben** (Broker, klein, zuerst): Abschnitt 3. Herstellen-Zeilen bekommen den Knopf „Trotzdem kaufen“ mit Rückfrage, Doppelklick öffnet das Einkaufen, Käufe zählen als unterwegs. Mit Tests für `O.Plan`, `O.Missing`, `O.OnPurchase` und `B.OrderAct`.
2. **Selbst herstellen als Vorgabe und Anzeige** (Broker, Profession): Abschnitt 6 und 7 ohne Abklingzeit, mit dem Hinweis „Kaufen ist günstiger“ und dem Tooltip zu den Twinks (Abschnitt 10). Profession gibt in `mod:RecipeFor` zusätzlich die Namen ohne Regelsatz und den Namen des Berufs mit (nur erweitert).
3. **Ebenen** (Broker): Abschnitt 4, Variante A, mit Zuklappen je Zwischenprodukt.
4. **Echte Knöpfe** (Kern API 32, Broker): Abschnitt 5, Variante A.
5. **Abklingzeit** (Broker, braucht Profession mit Abklingzeiten aus Bauabschnitt 2 des Konzepts Cooldowns): Abschnitt 8.

1 und 2 lassen sich in einem Release bauen. 3 und 4 sind unabhängig voneinander. 5 kommt nach dem Profession-Teil.

## 10. Entscheidungen von KarloDerBaer (17.12.2026)

Gelten vor den Varianten oben, wo sie sich widersprechen.

1. **Ebenen:** Baum in der bisherigen Liste (Abschnitt 4, Variante A).
2. **Knöpfe:** im Kern (Abschnitt 5, Variante A). Knöpfe in Zeilen einer Tabelle gab es bisher nicht. Bis Broker 0.136.0 gab es nur einen einzelnen Gold-Knopf „Kaufen“ in einer Kaufzeile unter der Liste.
3. **Selbst herstellen:** immer an, solange man nichts anderes wählt. Ist Kaufen günstiger, schlägt Broker Kaufen vor, schaltet aber nicht selbst um. Der Vorschlag steht links unter dem Haken („Kaufen ist günstiger, spart etwa 1g 20s“, mit Knopf **Kaufen statt herstellen**) und im Tooltip der Zeile. Die Zeile trägt dann hinter dem Namen ein kleines Zeichen.
4. **Bis wann herstellen:** je Rezept wählbar (Abschnitt 8.2, Variante C) mit der Vorgabe **Jetzt**.
5. **Abklingzeit der Twinks:** zählt mit, wenn beim Rezept der Haken **Twinks berücksichtigen** gesetzt ist (wie der Vorrat der Twinks). Ohne Haken zählt nur der eingeloggte Charakter. Der Tooltip einer Zutat zeigt aber immer, welcher Twink sie herstellen kann oder im Vorrat hat und ob seine Abklingzeit für dieses Rezept gerade läuft, auch ohne Haken.
6. **Wort:** wie im Client, auf Deutsch also **Abklingzeit**.

Skizze des Tooltips zu 5:

```
Echtsilberbarren
Herstellen: 1 von 6 (Abklingzeit), kaufen 5
Alchemie: <Charakter> bereit
Twinks (zählen hier nicht mit):
  <Twink> kann es herstellen, Abklingzeit bis 15:40
  <Twink 2> hat 3 im Vorrat
Kauf je Stück 42s, selbst hergestellt etwa 18s
```
