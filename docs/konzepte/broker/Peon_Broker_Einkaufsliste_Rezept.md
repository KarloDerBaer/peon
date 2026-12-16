# Peon_Broker: Einkaufsliste nach Rezept (Entwurf)

Stand: freigegeben von KarloDerBaer am 16.12.2026. Bauabschnitt 1 ab Broker 0.183.0 und Profession 0.9.0. Abschnitt 7 (Umbau) ab Broker 0.189.0 und Profession 0.11.0. Wunsch von KarloDerBaer aus der Obsidian-Canvas Broker vom 03.12.2026. Betrifft Peon_Broker und Peon_Profession, später vielleicht den Peon Manager.

## 1. Ziel

KarloDerBaer möchte für ein bestimmtes Rezept alles einkaufen, was er braucht, ohne die Zutaten in der Liste selbst zusammenzusuchen.

- Die Liste ist nach Rezepten gegliedert, nicht nur nach Gegenständen.
- Was ein eigener Charakter selbst herstellen kann, wird erkannt. Dann zählen die Zutaten dafür mit.
- Jede fehlende Zutat lässt sich mit einem Klick kaufen, ohne zwischen Reitern zu wechseln.

## 2. So ist es heute

- **Profession, Berufsfenster:** Der Knopf „Auf die Liste“ (1, 5, 10 oder 20 Mal) legt die fehlenden Zutaten des gewählten Rezepts auf die Liste „Material“ (`broker:AddToList`). Die Wunschmenge wird nie kleiner. Woher eine Zutat kam, merkt sich die Liste nicht.
- **Profession, Guide:** Fehlendes Material für den Guide kommt auf die Liste „Beruf: <Name>“.
- **Broker, Reiter Listen:** eine Zeile je Gegenstand mit Brauche, Fehlt, Höchstpreis und Günstigstes. Gekauftes zählt sofort (unterwegs, dann Vorrat). Ein Doppelklick öffnet das Einkaufen mit der fehlenden Menge. Gekauft wird also im Reiter Einkaufen, je Gegenstand einzeln.
- **Profession weiß schon:** die erlernten Rezepte des eingeloggten Charakters (`known`) und im Codex die Rezepte aller eigenen Charaktere (`recipes[Beruf][Rezept].by`). Dazu je Zutat Vorrat, Händlerpreis und AH-Preis (`C.CalcFull`).

Die Folge: Nach drei Rezepten stehen alle Zutaten gemischt in „Material“. Welche zu welchem Rezept gehört und ob man eine davon besser selbst herstellt, sieht man nicht.

## 3. Vorschlag

### 3.1 Aufträge

Ein **Auftrag** ist „Rezept mal Anzahl“, zum Beispiel „Schwerer Seidenverband x 20“. Aufträge werden accountweit in Broker gespeichert (`acc.orders`), damit jeder Charakter am Auktionshaus für sie einkaufen kann. Geändert ab Broker 0.187.0 (KarloDerBaer 16.12.2026): Jeder Charakter hat seine eigene Liste (`char.orders`, `char.orderWays`).

- Anlegen im Berufsfenster: Der Knopf „Auf die Liste“ legt einen Auftrag an statt einzelner Zutaten. Das Menü 1, 5, 10, 20 bleibt.
- Anlegen im Codex: Rechtsklick auf ein Rezept, „Als Auftrag“.
- Ein Auftrag nimmt das Rezept mit (Ergebnis, Menge je Herstellung, Zutaten), damit Broker auch ohne offenes Berufsfenster rechnen kann.

### 3.2 Bedarf ausrechnen

Broker rechnet aus allen Aufträgen den Bedarf:

1. Je Auftrag die Zutaten mal Anzahl.
2. Kann ein eigener Charakter eine Zutat selbst herstellen (Codex `by`), entscheidet die Zeile **Kaufen** oder **Herstellen**. Vorgabe ist der günstigere Weg (Kaufpreis gegen Kosten der Zutaten, wie Profession heute rechnet). Bei Herstellen kommen deren Zutaten dazu, höchstens drei Stufen tief.
3. Gleiche Zutaten aus mehreren Aufträgen werden zusammengezählt und nur einmal gegen den Vorrat gerechnet.
4. Fehlt = Bedarf minus Vorrat minus unterwegs, wie heute.

Händlerware wird wie heute markiert und nicht im AH gekauft.

### 3.3 Ansicht „Nach Rezept“

Im Reiter Listen kommt neben den bisherigen Listen die Ansicht **Nach Rezept** dazu:

```
▼ Schwerer Seidenverband x 20                      fehlt noch: 3 Zutaten, etwa 4g 10s
    Seidenstoff            Brauche 40  Fehlt 12   [Kaufen 12 für 1g 80s]
▼ Mondstoffhose x 1                                 fehlt noch: 2 Zutaten
    Mondstoff              Brauche 4   Fehlt 4    [Kaufen 4 für 2g 30s]
  ▶ Bolzen aus Runenstoff  Brauche 2   Herstellen (Rezept bei <Charakter>)
        Runenstoff         Brauche 10  Fehlt 0    erledigt
    Faden                  Händler
                                         [Nächstes kaufen: Seidenstoff 12 für 1g 80s]
```

- Jeder Auftrag ist aufklappbar und zeigt, was noch fehlt und etwa kostet.
- Eine Zutat, die mehrere Aufträge brauchen, steht bei jedem Auftrag, gekauft wird sie aber nur einmal.
- Aufträge lassen sich löschen und in der Anzahl ändern (Regler wie bei Brauche).

### 3.4 Kaufen mit einem Klick

- Öffnet man die Ansicht am Auktionshaus, fragt Broker die fehlenden Zutaten nacheinander live ab (wie heute beim Anklicken einer Zeile).
- Danach trägt jede Zeile einen Knopf **Kaufen** mit Menge und Preis. Ein Klick kauft bis zur Preisgrenze. Einzelstücke fragen wie heute nach, Massenware nennt das Spiel vor dem Kauf.
- Unten steht ein Knopf **Nächstes kaufen**. Er arbeitet die Zeilen der Reihe nach ab, ein Klick je Kauf. So geht alles am Stück, ohne Reiterwechsel.
- Preisgrenze: der Höchstpreis der Zeile, wenn gesetzt, sonst das Kaufen bis aus dem Einkaufen, sonst der Richtpreis plus der Gewinnspanne aus den Einstellungen. Was darüber liegt, bleibt rot stehen und wird nicht gekauft.

### 3.5 Wann ein Auftrag fertig ist

- Sind alle Zutaten da, wird der Auftrag grün („bereit zum Herstellen“).
- Stellt der Charakter das Ergebnis her, zählt der Auftrag herunter. Bei 0 wird er grau und bleibt stehen, bis man ihn löscht.

### 3.6 Was bleibt

Die bisherigen Listen bleiben, auch „Material“ und „Beruf: <Name>“. Wer will, legt wie heute einzelne Gegenstände auf eine Liste. Der Abgleich mit dem Manager für Listen ändert sich nicht.

## 4. Manager

Vorschlag für den Anfang: Aufträge nur im Spiel. Der Manager sieht später die Aufträge und ihre Zutaten, wenn das im Spiel gut läuft.

## 5. Bauabschnitte

1. **Aufträge anlegen:** Profession übergibt Rezept und Anzahl an Broker (neue Schnittstelle `broker:AddOrder`, die Kern-API bleibt unberührt). Ansicht „Nach Rezept“ ohne Kaufknöpfe.
2. **Selbst herstellen:** Entscheidung Kaufen oder Herstellen je Zeile, Zutaten der Zwischenstufen.
3. **Kaufen mit einem Klick:** Live-Abfragen nacheinander, Knopf je Zeile, Nächstes kaufen.
4. **Fertig zählen:** Auftrag zählt beim Herstellen herunter.

## 6. Entscheidungen von KarloDerBaer (16.12.2026)

1. Aufträge stehen in einer eigenen Ansicht **Nach Rezept** im Reiter Listen.
2. Selbst herstellen: Vorgabe ist der günstigere Weg, je Zeile umschaltbar. Es zählen die Rezepte aller eigenen Charaktere (Codex).
3. Der Knopf „Auf die Liste“ im Berufsfenster legt künftig einen Auftrag an. Das Menü 1, 5, 10, 20 bleibt.
4. Preisgrenze beim Kaufen: die bestehenden Grenzen wie in 3.4.

5. Der Manager bleibt vorerst außen vor.

## 7. Umbau nach der ersten Nutzung (KarloDerBaer, 16.12.2026)

Wünsche aus der Obsidian-Canvas Broker und Ledger vom 16.12.2026. Ersetzt 3.3 und 3.4, wo es sich widerspricht.

### 7.1 Kein Höchstpreis, sondern eine Bewertung

- Nach Rezept blockiert keinen Kauf mehr wegen eines Preises. Es gibt keine Preisgrenze, gekauft werden die günstigsten Angebote bis zur fehlenden Menge.
- Die Spalte **Höchstpreis** entfällt. Dafür kommt die Spalte **Status** mit der Bewertung des jetzigen Preises gegen den üblichen Bereich aus den eigenen Preisdaten: **Günstig** (unter dem Bereich), **Normal** (im Bereich), **Teuer** (darüber). Ohne Bereich bleibt die Zelle leer.
- „zu teuer“ und „ohne Grenze“ fallen weg.

### 7.2 Knöpfe zum Kaufen

- In der Spalte **Kaufen** steht je Zutat ein Knopf mit dem Preis, den ein Klick zahlt, zum Beispiel „12 für 1g 80s“. Ohne Abfrage steht dort „Abfragen“, ein Klick fragt live ab.
- Auch die Zeile des Rezepts trägt einen Knopf. Er zeigt den Gesamtpreis aller noch fehlenden Zutaten dieses Rezepts und kauft sie mit jedem Klick nacheinander.
- Der Knopf **Nächstes kaufen** unten entfällt.
- Die Zutaten eines Rezepts lassen sich auf- und zuklappen.
- In der Zeile des Rezepts bleibt **Fehlt** leer. Bisher stand dort die Zahl der Zutaten, die noch fehlen, was wie eine Stückzahl aussah.

### 7.3 Vorrat der Twinks je Rezept

- Links unter der Menge des gewählten Rezepts steht das Häkchen **Twinks berücksichtigen** (Vorgabe aus). Mit Haken zählt für dieses Rezept auch der Vorrat der anderen Charaktere (Taschen, Bank, Post, Accountbank, aus Peon_Ledger), ohne Haken nur der eigene.
- Ist alles gekauft, was die Twinks nicht abdecken, zeigt der Knopf „Rest bei Twinks“. Der Tooltip nennt die Twinks mit Anzahl.
- Ein Klick darauf öffnet ein kleines Fenster mit dem Preis für den Rest und den Knöpfen **Kaufen** und **Abbrechen**. So lässt sich der Rest trotzdem kaufen.
- Das bisherige Häkchen „Twinks mitzählen“ oben links gilt für Nach Rezept nicht mehr, die anderen Listen behalten es.

### 7.4 Berufsfenster

- Der Knopf „Auf Einkaufsliste“ wird ein Häkchen **Einkaufsliste**. Es zeigt, ob das Rezept auf der Liste steht. Anhaken legt es an, abhaken nimmt es samt Menge wieder herunter.
- Neue Rezepte kommen mit der Menge 0 auf die Liste. Die Menge wird nur noch in Broker eingestellt. Das Menü 1, 5, 10, 20 entfällt.
- Ein Rezept mit Menge 0, das noch nie hergestellt wurde, zeigt „Menge eintragen“ statt „fertig“. Nur ein heruntergezähltes Rezept heißt „fertig“.
- Das Häkchen **Twinks** im Berufsfenster entfällt, die Einstellung liegt nun je Rezept in Broker.
