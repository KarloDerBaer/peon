# Peon_Bags: Fenster „Einstellen“ übersichtlicher und im Peon-Design

Entwurf vom 02.12.2026 zu den Anmerkungen von KarloDerBaer (Bedienung einfacher und übersichtlicher, Fenster „Einstellen“ an das neue Design anpassen). Von KarloDerBaer am 02.12.2026 angenommen, Antworten in Abschnitt 6.

## 1. Wie es heute ist

- **Aussehen:** Das Fenster „Einstellen“ nutzt Blizzards grauen Rahmen (`BasicFrameTemplateWithInset`), Blizzard-Reiter, Blizzard-Häkchen und die Blizzard-Bildlaufleiste. Das Hauptfenster hat dagegen den Metallrahmen, den braunen Hintergrund und die Taskleiste mit goldener Linie. Beide wirken wie aus zwei Addons.
- **Reiter Kategorien** ist sehr lang: Anordnung (drei Knöpfe mit Erklärtext), 17 automatische Kategorien, eigene Kategorien, Bereiche, Profil, ein Hinweistext und der Knopf zu den Optionen. Man muss fast immer rollen.
- **Reiter Layout** zeigt alles auf einmal: Vorauswahl mit Erklärtext, fünf Häkchen zu Abschnitten, zwei zu Plätzen, drei gequetschte Knöpfe für leere eigene Kategorien, Spalten, Breite je Abschnitt.
- **Ausgegraut statt weg:** Einstellungen, die gerade nicht gelten, stehen ausgegraut da, teils mit gesetztem Häkchen. Man sieht nicht, ob sie wirken.
- **Doppelt:** Spalten und Anordnung gibt es im Fenster „Einstellen“ und auf der Optionsseite (Reiter Anzeige). Das Aussehen (Hintergrund, Transparenz, Plätze ohne Symbol) gibt es nur auf der Optionsseite.

## 2. Grundsätze

1. **Nur zeigen, was gerade wirkt.** Was bei der gewählten Anordnung nichts bewirkt, wird ausgeblendet, nicht ausgegraut.
2. **Häufiges oben, Seltenes eingeklappt.** Unter einer Zeile „Feinheiten“ stehen die Einstellungen, die man selten braucht. Sie ist anfangs zu.
3. **Kurze Beschriftung, Erklärung im Tooltip.** Erklärtexte im Fenster höchstens eine Zeile, der Rest beim Darüberfahren.
4. **Bedienelemente aus `Peon.UI`**, damit es aussieht wie das Hauptfenster und wie Broker.

## 3. Aufbau

Vier Reiter statt zwei, damit keiner lang wird: Kategorien, Bereiche, Layout, Aussehen.

### 3.1 Reiter „Kategorien“

- Oben die Anordnung als Auswahlliste (Klassisch, Nach Art, Individuell) statt drei Knöpfen. Darunter eine Zeile Erklärung.
- Bei Klassisch steht nur ein kurzer Satz da („Die Taschen stehen wie im Spiel. Kategorien gibt es bei Nach Art und Individuell.“), keine ausgegraute Liste.
- Die automatischen Kategorien als Liste mit Häkchen. Die Pfeile zum Verschieben erscheinen erst, wenn die Maus über der Zeile ist.
- Eigene Kategorien darunter (nur bei Individuell), mit dem Knopf „Neue Kategorie“.

### 3.2 Reiter „Bereiche“

- Die Bereiche mit Häkchen, Zahl der Kategorien und Knöpfen (Umbenennen, Auflösen, Verschieben bei Maus darüber).
- Knöpfe „Neuer Bereich“ und „Vorlage“.
- Bei Klassisch nur ein kurzer Satz.

### 3.3 Reiter „Layout“

Oben, immer offen:
- Vorauswahl (Auswahlliste wie heute)
- Spalten mit „−“ und „+“ und dem Häkchen „automatisch“
- Überschriften der Kategorien zeigen
- Gleiche Gegenstände zusammenfassen
- Freie Plätze als ein Platz

Unter „Feinheiten“ (eingeklappt):
- Abschnitte nebeneinander, Zeilen ausgleichen, Abschnitte stapeln, Lücken füllen, Große Abschnitte schmaler. Es stehen nur die da, die gerade wirken.
- Leere eigene Kategorien als Auswahlliste (Mit Hinweis, Als Platz, Beim Ziehen) statt drei Knöpfen
- Breite je Abschnitt

### 3.4 Reiter „Aussehen“

- Design (Peon oder Blizzard, wirkt nach `/reload`)
- Hintergrund (braun, hell, grau) und Transparenz
- Leere Plätze (ohne Symbol, wie Blizzard)
- Schnellfilter unter der Suche

Diese Einstellungen gelten für alle Fenster, nicht je Fenster.

### 3.5 Unten fest im Fenster

Eine Leiste, die nicht mitrollt: links das Profil als Auswahlliste, rechts ein Zahnrad zu den Optionen. Der lange Hinweistext unten im Reiter Kategorien entfällt, sein Inhalt kommt in die Tooltips.

## 4. Aussehen

- Gleicher Rahmen und Hintergrund wie das Hauptfenster, mit derselben Wahl für Hintergrund (braun, hell, grau) und derselben Transparenz.
- Reiter oben wie die Taskleiste der Bereiche im Hauptfenster, mit goldener Linie unter dem gewählten Reiter.
- Überschriften golden mit feiner Linie darunter, Häkchen, Auswahllisten und Knöpfe aus `Peon.UI` (`UI.Check`, `UI.Dropdown`, `UI.Button`, `UI.Divider`).
- Schmale Bildlaufleiste, nur wenn der Inhalt nicht passt.
- Das Fenster bleibt so hoch wie das Hauptfenster und hängt daneben.
- Im Blizzard-Design bleibt das Fenster wie heute.

## 5. Hauptfenster

- Überschriften der Kategorien etwas zurückgenommen (kleiner, nicht ganz so hell), damit die Gegenstände im Vordergrund stehen.
- Die roten Minus-Knöpfe zum Einklappen erscheinen erst, wenn die Maus über der Überschrift ist.
- Leere Plätze etwas dezenter, damit volle Plätze besser ins Auge fallen.

## 6. Entscheidungen von KarloDerBaer (02.12.2026)

1. Drei Reiter für Kategorien, Bereiche und Layout, dazu der Reiter Aussehen (Punkt 2).
2. Das Aussehen kommt als eigener Reiter ins Fenster „Einstellen“.
3. **Auf der Optionsseite steht nichts, was sich im Fenster „Einstellen“ einstellen lässt.** Spalten, Anordnung, Profil, Design, Hintergrund, Transparenz, leere Plätze und Schnellfilter verschwinden dort. Auf der Optionsseite bleiben Ersetzen, automatisch Öffnen, Größe, Taschenleiste, Schlüsselbund, Festhalten, Markierungen der Plätze und Erweitert.
4. „Einstellen“ wird ein Zahnrad neben der Suche.
5. Die drei Punkte zum Hauptfenster gelten.

## 7. Bauabschnitte

1. **E1 Aussehen:** Rahmen, Hintergrund, Reiter und Bedienelemente aus `Peon.UI`, Reiter Aussehen, Zahnrad statt Knopf, Optionsseite bereinigt. Gebaut in Bags 0.18.0, dabei schon die Reiter Kategorien und Bereiche getrennt.
2. **E2 Reiter Layout:** Aufbau mit „Feinheiten“, Ausblenden statt Ausgrauen, Auswahlliste für leere eigene Kategorien. Gebaut in Bags 0.19.0.
3. **E3 Reiter Kategorien und Bereiche:** Aufteilung, Pfeile bei Maus darüber, feste Leiste unten. Gebaut in Bags 0.20.0.
4. **E4 Hauptfenster:** Überschriften, Minus-Knöpfe, leere Plätze. Gebaut in Bags 0.20.0.

Jeder Abschnitt wird eine eigene Version, damit KarloDerBaer dazwischen prüfen kann.
