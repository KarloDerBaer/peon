# Peon_Bags: Festhalten, Bereiche, Peon-Design und Komfort

Stand: 01.12.2026, mit KarloDerBaer abgestimmt. Baut auf `Peon_Bags_Anordnung.md` und `Peon_Bags_Layout.md` auf. Gebaut in Bags 0.12.0 und Peon 0.30.0, Abweichungen stehen im Entscheidungsprotokoll vom 01.12.2026.

## 0. Begriffe

| Begriff | Bedeutung |
|---|---|
| **Bereich** (neu) | Gliederung des Fensters. Enthält Kategorien, hat eine große Überschrift mit Pfeil zum Einklappen und ist durch eine dünne Linie von den anderen getrennt. Vorbild: Bereich „Crafting“ in Baganator. |
| **Kategorie** | Automatische Kategorie (Quest, Handwerkswaren, ...) oder eigene Kategorie. Enthält Gegenstände. |
| **Eigene Kategorie** | Heißt bisher „eigener Bereich“ (`Groups.lua`, `groups`, `groupItems`). Nur die Texte ändern sich, gespeicherte Daten bleiben. |

Damit gilt: Bereich enthält Kategorien, Kategorie enthält Gegenstände.

## 1. Anordnung bei großen Änderungen

**Ursache:** Seit 0.10 hält `ns.HoldLayout` jeden Abschnitt in seiner Breite fest, solange das Fenster offen ist. Ein Abschnitt mit 1 oder 2 Gegenständen ist nur 1 bis 2 Spalten breit. Kommen viele Stapel dazu (Post, Beute), wächst er nur nach unten und wird ein Turm. Beim Entnehmen rücken die Gegenstände innerhalb des Abschnitts trotzdem nach.

**Neu:**

1. **Festhalten nur, solange die Maus über dem Fenster ist.** Verlässt die Maus das Fenster, wird nach etwa 1 Sekunde neu geordnet. Beim Einlagern klickt man in der Tasche, also bleibt alles stehen. Beim Öffnen der Post ist die Maus im Postfenster, also ordnet Bags sofort neu.
2. **Lücken statt Nachrücken.** Ein entnommener Gegenstand hinterlässt bis zum Neu-Ordnen einen leeren Platz an seiner Stelle. So bleibt jeder einzelne Platz stehen, nicht nur der Abschnitt.
3. **Notbremse.** Würde ein festgehaltener Abschnitt mehr als 2 Reihen dazubekommen, wird trotzdem neu geordnet.
4. **Neu steht oben** statt unten.

Die Einstellung `holdLayout` wird eine Auswahl mit drei Stufen: **Nie**, **Solange die Maus im Fenster ist** (Standard), **Bis zum Schließen** (wie bisher, mit Notbremse). Bisher an wird zu „Solange die Maus im Fenster ist“, bisher aus zu „Nie“.

## 2. Bereiche

### 2.1 Aufbau

- Oben im Fenster stehen die Kategorien **ohne Bereich**, so platzsparend geplant wie heute.
- Darunter folgen die Bereiche in ihrer Reihenfolge. Jeder Bereich hat eine Überschrift mit Pfeil (▼ offen, ▶ eingeklappt) in größerer, goldener Schrift, darunter seine Kategorien mit ihren kleinen Überschriften.
- Zwischen den Blöcken liegt eine **dünne Trennlinie** über die volle Breite.
- Gebaut (0.12.0): Lose Kategorien stehen immer oben als ein Block, die Bereiche darunter. Wer eine Kategorie weiter unten haben will, legt sie in einen eigenen Bereich.
- Die Planung „Zeilen ausgleichen“ und „Stapeln“ läuft je Block über die volle Breite.
- Eingeklappt zeigt ein Bereich nur seine Überschrift mit der Zahl der Gegenstände.
- Leere Bereiche werden ausgeblendet, außer beim Ziehen einer Kategorie.

### 2.2 Bedienung

- **Kategorie in einen Bereich:** Überschrift der Kategorie auf die Überschrift des Bereichs oder auf eine Kategorie darin ziehen. Sie bleibt dort.
- **Kategorie aus dem Bereich:** auf eine lose Kategorie ziehen oder in „Einstellen“ den Bereich auf „ohne“ stellen.
- **Bereiche ordnen:** Überschrift eines Bereichs auf eine andere ziehen. In „Einstellen“ zusätzlich mit Pfeilen.
- **Anlegen, umbenennen, löschen** im Reiter „Kategorien“ unter „Einstellen“. Löschen gibt die Kategorien frei, sie werden lose.
- Klick auf die Überschrift klappt ein und aus. Mit gedrückter Umschalttaste alle Bereiche.

Abgestimmt am 01.12.2026 (KarloDerBaer):

- **Anlegen:** Rechtsklick auf die Überschrift einer Kategorie, dann „In neuen Bereich“. Der Bereich entsteht mit dieser Kategorie, seine Überschrift wird gleich zum Eingabefeld für den Namen. Oder beim Ziehen einer Kategorie auf das gestrichelte Feld „+ Neuer Bereich“ unten im Fenster. Oder in „Einstellen“ mit dem Knopf „Neuer Bereich“ (leer). Ohne Bereiche steht in „Einstellen“ ein kurzer Satz dazu.
- **Vorlagen:** Im Menü „Neuer Bereich“ stehen Vorlagen wie Handwerk, Verbrauch und Sonstiges, die den Bereich gleich mit passenden Kategorien anlegen.
- **Umbenennen:** Doppelklick auf die Überschrift des Bereichs oder Rechtsklick und „Umbenennen“.
- **Verschieben:** Im Menü einer Kategorie „Verschieben nach“ mit allen Bereichen und „ohne Bereich“. Im Menü eines Bereichs „Nach oben“ und „Nach unten“.
- **Leer:** Ein Bereich ohne Kategorien bleibt bestehen, ist aber ausgeblendet. Er erscheint beim Ziehen als Ziel und in „Einstellen“.
- **Auflösen:** Rechtsklick und „Bereich auflösen“, ohne Rückfrage, mit kurzer Meldung. Die Kategorien werden lose und bleiben an ihrer Stelle.
- **Rechtsklick auf eine Überschrift öffnet immer ein Menü.** „Alles in die Bank“ (4.3) ist dort der oberste Eintrag, solange die Bank offen ist.

### 2.3 Vorgabe

Anfangs gibt es keine Bereiche. Alle Kategorien stehen lose wie heute. Bereiche legt jeder selbst an (Bedienung siehe 2.2).

### 2.4 Je Fenster und gemeinsam

- Gemeinsam: Bereiche mit Namen, Reihenfolge und Zuordnung der Kategorien.
- Je Fenster (Taschen, Bank, Gildenbank): abgewählte Bereiche (ihre Kategorien werden dann lose), eingeklappte Bereiche.
- Klassisch kennt keine Bereiche. Nach Art und Individuell nutzen sie.

### 2.5 Speichern

```lua
zones = { { id = 1, name = "Handwerk", cats = { "c:trade", "c:reagent", "c:recipe", "c:gem" } }, ... },
topOrder = { "c:new", "g:2", "c:quest", "z:1", "z:2" },   -- lose Kategorien und Bereiche
bagZonesOff = { [2] = true },                              -- je Fenster
bagCollapsed = { ["z:1"] = true },                         -- wie bisher, mit Schlüssel z:
```

Im Code heißen Bereiche `zones`, damit sie nicht mit `groups` (eigene Kategorien) verwechselt werden.

## 3. Peon-Design

- Neues Aussehen aus `Peon.UI` im Look von Broker: Metallrahmen mit rundem Bild, dunkle Fläche mit feinem Rahmen, goldene Überschriften, Haken mit gelbem Häkchen.
- **Standard für alle**, auch für bisherige Nutzer. Das alte Aussehen bleibt in den Optionen wählbar (`style = "peon" | "blizzard"`).
- **Transparenz** des Hintergrunds einstellbar (Schieberegler 0 bis 100 %, `alpha`). Plätze, Schrift und Rahmen bleiben voll sichtbar. Gilt in beiden Designs.
- **Reiter unten** nur im Peon-Design (vorerst): Taschen, Bank, Gilde, Schlüsselbund. Sie ersetzen die Knöpfe in der Mitte. Der Schlüsselbund ist dort ein Reiter im Taschenfenster statt eines eigenen Fensters (KarloDerBaer). Im Blizzard-Design bleibt es wie heute.
- Die Leiste „Einstellen“ nutzt im Peon-Design Haken, Auswahllisten und Schieberegler aus `Peon.UI`.
- **Ausnahme im UI-Design:** `Peon_UI_Design.md` sieht feste Fenstergrößen vor. Bags richtet die Höhe nach dem Inhalt und die Breite nach den Spalten. Die Ausnahme wird dort eingetragen.

## 4. Komfort

### 4.1 Gleiche Gegenstände zusammenfassen

- Einstellung je Fenster (`Merge`), in der Vorauswahl Kompakt an.
- Mehrere Stapel desselben Gegenstands erscheinen als **ein Platz mit der Gesamtzahl**. Der Tooltip nennt die Zahl der Stapel.
- Klick, Ziehen und Umschalt-Klick wirken auf den ersten Stapel. Ablegen auf den Platz legt in diesen Stapel.
- Ein eigenes Zusammenführen von Stapeln ist damit nicht nötig. Wer Plätze freimachen will, nutzt „Sortieren“, Blizzards Sortieren legt halbe Stapel zusammen.

### 4.2 Entfällt

Zusammenführen von Stapeln (siehe 4.1).

### 4.3 Ganze Kategorie oder ganzen Bereich einlagern

- Bei offener Bank: Im Menü einer Überschrift (Rechtsklick) legt „Alles in die Bank“ alles daraus in die Bank, im Bankfenster holt „Alles in die Taschen“ es zurück.
- Gegenstände werden nacheinander mit kurzer Pause verschoben, damit nichts gesperrt bleibt. Nicht im Kampf. Ist das Ziel voll, endet es mit einer Meldung.
- Vorerst nur Taschen und Bank, nicht die Gildenbank.

### 4.4 und 4.5 Entfallen

Müll verkaufen und Markierungen wie „besser als angelegt“ (dafür gibt es Pawn).

### 4.6 Schnellfilter

- Kleine Knöpfe unter der Suche: Neu, Quest, Ausrüstung und je ein Knopf für jeden Bereich.
- Ein Klick blendet alles andere aus, ein zweiter Klick hebt es auf. Zusammen mit der Suche wirken beide.
- Welche Knöpfe erscheinen, ist einstellbar.

### 4.7 Fußzeile

Standard ist nur das Gold des Charakters. Ein Rechtsklick auf die Fußzeile öffnet ein Menü mit Haken für weitere Teile (KarloDerBaer):

- Freie Plätze je Taschenart (normal, Kräuter, Munition, ...)
- Händlerwert aller Gegenstände
- Marktwert aus Broker, nur wenn Broker geladen ist. Das lockert die frühere Entscheidung „schlank, keine Broker-Werte in Bags“.
- Währungen, jede einzeln wählbar

### 4.8 Alles gesehen

Kleiner Knopf an der Überschrift von „Neu“. Er leert die Kategorie, ohne das Fenster zu schließen.

## 4a. Profile

Wunsch KarloDerBaer: unterschiedliche Bags-Einstellungen je Charakter, ohne die anderen Module umzustellen.

- **Kern (API 30, nur Erweiterung):**
  - **Profil je Modul:** Ein Charakter kann für ein einzelnes Modul ein anderes Profil wählen als für Peon. Ohne Wahl gilt das Peon-Profil wie bisher.
  - **`keepInProfile`:** Werte darin bleiben bei „Standardwerte“ erhalten, wandern aber mit dem Profil. Bisher regelte `keepOnReset` beides zugleich.
- **In Bags:** Auswahl „Profil“ oben in „Einstellen“ und in den Optionen unter Allgemein: „wie Peon“, die vorhandenen Profile, „Neues Profil…“. Ein neues Profil startet als Kopie der aktuellen Einstellungen.
- **Zum Profil gehören:** alle Einstellungen je Fenster (Spalten, Größe, Anordnung, Layout, abgewählte und eingeklappte Abschnitte, Breiten), Reihenfolge der Kategorien, **eigene Kategorien mit ihren Zuordnungen** (KarloDerBaer: der Schurke will Gifte in „Behalten“, andere nicht), Bereiche, Design, Transparenz, Fußzeile.
- **Für das ganze Konto:** gespeicherte Taschen und Banken (`PeonBagsSaved`), Fensterpositionen.

## 5. Bauabschnitte

| Abschnitt | Inhalt | Version |
|---|---|---|
| B1 | Festhalten neu (1) | 0.12 |
| B2 | Begriff „eigene Kategorie“, Bereiche (2), Alles gesehen (4.8) | 0.13 |
| B3 | Zusammenfassen (4.1), Schnellfilter (4.6) | 0.14 |
| B4 | Einlagern (4.3), Fußzeile (4.7) | 0.15 |
| B5 | Peon-Design, Transparenz, Reiter (3) | 0.16 |
| B6 | Profil je Modul im Kern (API 30), Bags-Profil (4a) | Peon 0.30, Bags 0.17 |

## 6. Offen

Nichts. Reihenfolge B1 bis B6 kann sich noch ändern, B6 hängt von keinem anderen Abschnitt ab.
