# Peon_Bags: Verlauf der Versionen

Neueste Version oben. Den aktuellen Stand (Dateien, Einstellungen, Befehle) zeigt `docs/projekt/Peon_Stand.md`. Übernommen aus dem bisherigen `Peon_Stand.md` am 31.10.2026, Notizen zu Tests stehen bei der Version, zu der sie gehören.

## 0.21.0

Kurz: Die Reagenzientasche hat keinen eigenen Abschnitt mehr. Ihre Gegenstände werden wie die der anderen Taschen einsortiert. Wer sie getrennt sehen möchte, setzt im Fenster „Einstellen“ im Reiter Layout das Häkchen „Reagenzientasche extra zeigen“.

- 0.21.0 (02.12.2026):
  - **Geändert:** Die Reagenzientasche ist standardmäßig kein eigener Abschnitt mehr. Ihre Plätze gehören zu den Taschen, bei Klassisch stehen sie hinten, sonst kommen sie in die passenden Kategorien. Gilt auch für die Ansicht anderer Charaktere. Die Fußzeile zeigt weiter „Reagenzien“ mit freien Plätzen.
  - **Neu, Reiter Layout unter Anzeige:** Häkchen „Reagenzientasche extra zeigen“ (`bagReagentOwn`), nur im Taschenfenster und nur, wenn es eine Reagenzientasche gibt.
  - Tests: `test_bags.lua`.

## 0.20.0

Kurz: Das Taschenfenster wirkt ruhiger. Die Überschriften der Kategorien sind dezenter, das Minus zum Einklappen erscheint erst, wenn du mit der Maus darauf zeigst, und leere Plätze treten zurück.
Kurz: Im Fenster „Einstellen“ wählst du die Anordnung aus einer Liste. Was bei Klassisch nichts bewirkt, ist ausgeblendet, und Pfeile zum Verschieben erscheinen erst beim Darüberfahren.
Kurz: Profil und Zahnrad zu den Optionen stehen unten im Fenster „Einstellen“ und rollen nicht mehr mit.

- 0.20.0 (02.12.2026, Konzept `Peon_Bags_Einstellen.md`, Bauabschnitte E3 und E4):
  - **Geändert, Reiter Kategorien:** Anordnung als Auswahlliste mit einer Zeile Erklärung. Bei Klassisch sind die Kategorien ausgeblendet, eigene Kategorien nur bei Individuell, bei Nach Art steht ein kurzer Hinweis. Die lange Erklärung unten ist weg, ihr Inhalt steht im Tooltip der Überschriften.
  - **Geändert, Reiter Bereiche:** Bei Klassisch nur der kurze Hinweis statt einer ausgegrauten Liste.
  - **Geändert:** Pfeile, Löschen und Auflösen in den Listen erscheinen erst, wenn die Maus über der Zeile ist.
  - **Neu, feste Leiste unten im Fenster „Einstellen“:** links das Profil, rechts ein Zahnrad zu den Optionen.
  - **Geändert, Hauptfenster:** Überschriften der Kategorien in gedämpftem Gold, beim Darüberfahren hell. Plus und Minus sind ein eigenes Bild vor dem Text: Plus steht beim Eingeklappten immer da, Minus nur beim Darüberfahren, der Text bleibt dabei an seiner Stelle. Gilt auch für die Überschriften der Bereiche.
  - **Geändert, Hauptfenster:** Leere Plätze (schlicht) heller und mit blasserem Rahmen (`ns.SlotFrameAlpha`), volle Plätze bleiben voll.
  - Tests: `test_bags.lua`.

## 0.19.0

Kurz: Im Reiter Layout stehen oben nur noch Vorauswahl, Spalten und Anzeige. Alles Seltene liegt unter „Feinheiten“ zum Aufklappen.
Kurz: Einstellungen, die gerade nichts bewirken, verschwinden, statt ausgegraut dazustehen.
Kurz: Der zuletzt gewählte Reiter bleibt jetzt auch bei Bereiche und Aussehen nach /reload erhalten.

- 0.19.0 (02.12.2026, Konzept `Peon_Bags_Einstellen.md`, Bauabschnitt E2):
  - **Geändert, Reiter Layout neu geordnet:** oben Vorauswahl, Spalten (mit „Spaltenzahl automatisch“) und Anzeige (Überschriften der Kategorien, Gleiche Gegenstände zusammenfassen, Freie Plätze als ein Platz). Darunter die Zeile „Feinheiten“, anfangs zu (`setupFine`). Darin Abschnitte, leere eigene Kategorien und Breite je Abschnitt.
  - **Geändert, Ausblenden statt Ausgrauen:** Zeilen ausgleichen, Stapeln, Lücken füllen und Große Abschnitte schmaler erscheinen nur, wenn sie wirken.
  - **Geändert:** Leere eigene Kategorien als Auswahlliste statt drei Knöpfen. Die Erklärungen der Vorauswahl und der leeren Kategorien stehen im Tooltip, im Fenster bleibt nur ein kurzer Hinweis bei Individuell. Der Hinweis zur Breite je Abschnitt ist kürzer.
  - **Behoben:** Die Prüfung der gespeicherten Werte kannte seit 0.18.0 nur die Reiter Kategorien und Layout. Nach /reload sprang ein gemerkter Reiter Bereiche oder Aussehen zurück auf Kategorien.
  - Tests: `test_bags.lua`.

## 0.18.0

Kurz: „Einstellen“ ist jetzt ein Zahnrad neben der Suche. Das Fenster hat vier Reiter: Kategorien, Bereiche, Layout und Aussehen.
Kurz: Im Peon-Design sieht das Fenster „Einstellen“ aus wie das Taschenfenster, mit demselben Hintergrund und derselben Transparenz.
Kurz: Hintergrund, Transparenz, Design und Schnellfilter stellst du jetzt im Reiter Aussehen ein. Die Optionsseite zeigt nur noch, was es dort nicht gibt.

- 0.18.0 (02.12.2026, Konzept `Peon_Bags_Einstellen.md`, Bauabschnitt E1, Entscheidungen KarloDerBaer):
  - **Neu, Reiter als Taskleiste** (`ns.TaskTabs` in `Window.lua`, dieselben flachen Knöpfe wie die Reiter der Bereiche): Kategorien, Bereiche, Layout, Aussehen, gleich breit, mit Tooltip. In beiden Designs.
  - **Neu, Reiter Bereiche:** Die Bereiche stehen nicht mehr unten im Reiter Kategorien. Bei Klassisch steht dort ein kurzer Hinweis.
  - **Neu, Reiter Aussehen:** Design, Hintergrund, Transparenz (in Schritten von 5), Hintergrund der Plätze und Schnellfilter. Gilt für alle Fenster.
  - **Geändert, Peon-Design:** Das Fenster „Einstellen“ hat den Metallrahmen des Taschenfensters ohne rundes Bild und darin einen Bereich mit demselben Hintergrund (`ns.PaintBackground`) und derselben Transparenz (`ns.BgAlpha`). Im Blizzard-Design bleibt der graue Rahmen.
  - **Geändert:** Überschriften im Fenster „Einstellen“ haben eine feine Linie darunter. Die Bildlaufleiste erscheint nur, wenn der Inhalt nicht passt.
  - **Geändert:** „Einstellen“ ist ein Zahnrad rechts neben der Suche, die Suche rückt dafür nach links. Die Knöpfe Taschen, Bank und Gilde im Blizzard-Design reichen jetzt bis zum rechten Rand.
  - **Entfernt von der Optionsseite:** Spalten und Anordnung je Fenster, Profil, Design, Hintergrund, Transparenz, Hintergrund der Plätze und Schnellfilter. Alles steht im Fenster „Einstellen“.
  - Tests: `test_bags.lua`.

## 0.17.0

Kurz: Unter „Einstellen“, Reiter Layout, kannst du die Überschriften der Kategorien ausblenden. Die Kategorien bleiben dabei getrennt an ihrem Platz.

- 0.17.0 (02.12.2026, Wunsch KarloDerBaer):
  - **Neu, Häkchen „Überschriften der Kategorien zeigen“** im Reiter Layout unter Abschnitte (`<Fenster>CatTitles`, Standard an). Aus: Die Kategorien stehen weiter für sich nebeneinander und untereinander, nur ohne Überschrift. Der Abstand zwischen den Zeilen ist dann so groß wie der zwischen Abschnitten nebeneinander (Planung mit `o.hdrH` und `o.secGap`). Einklappen geht ohne Überschrift nicht, eingeklappte Kategorien zeigen ihre Gegenstände. Hängt ein Gegenstand am Mauszeiger oder wird eine Überschrift gezogen, erscheinen die Überschriften als Ziele zum Ablegen. Das Häkchen erscheint nur, wenn das Fenster die Kategorien getrennt zeigt (nicht bei Klassisch und nicht ohne das Häkchen „Kategorien“).
  - **Geändert:** Der Hinweis zum Häkchen „Kategorien“ im Fenster sagt jetzt, dass es die Kategorien zusammenfasst.
  - Tests: `test_bags.lua`.

## 0.16.1

Kurz: Zusammengefasste Gegenstände bleiben beim Verkaufen an ihrer Stelle, und das Raster wird dabei nicht größer.
Kurz: Nach „Sortieren“ stehen die Gegenstände wieder ordentlich ohne Lücken.

- 0.16.1 (01.12.2026, Fehlermeldung KarloDerBaer):
  - **Behoben, zusammengefasste Gegenstände wanderten:** Mit „Gleiche Gegenstände zusammenfassen“ zeigt ein Platz alle Stapel eines Gegenstands. Wurde dieser Stapel verkauft, zeigte ein anderer Platz den Gegenstand, und das Festhalten der Anordnung hängte ihn hinten an. Jetzt erkennt das Festhalten den Gegenstand selbst (`peonHoldKey`, `ns.HoldKey`), er bleibt an seiner Stelle.
  - **Behoben, Raster wuchs beim Verkaufen:** Frei gewordene Plätze kamen während des Festhaltens hinten dazu. Jetzt erscheinen sie erst beim nächsten Neuordnen (Maus verlässt das Fenster), die Zahl der Plätze bleibt gleich.
  - **Behoben, „Sortieren“ sah zufällig aus:** Das Spiel tauscht beim Sortieren fast alle Plätze. Festgehalten blieben die alten Plätze stehen, mit Lücken und neuen Plätzen hinten. Jetzt setzt „Sortieren“ in Taschen und Bank das Festhalten aus, bis das Spiel fertig ist (`Window:SortStarted`), die Anzeige ordnet frisch und lückenlos.
  - Tests: `test_bags.lua`.

## 0.16.0

Kurz: Neben „Sortieren“ steht das Häkchen „Kategorien“. Nimmst du es heraus, stehen die Gegenstände jedes Bereichs ohne Überschriften hintereinander. Ziehst du einen Gegenstand, erscheinen die Kategorien wieder.

- 0.16.0 (01.12.2026, Wunsch KarloDerBaer):
  - **Neu, Häkchen „Kategorien“** (`<Fenster>ShowCats`, Standard an) in Taschen, Bank und Gildenbank hinter den Knöpfen links. Aus: Je Bereich ein Abschnitt ohne Überschrift mit allen Gegenständen in ihrer Reihenfolge. Hängt ein Gegenstand am Mauszeiger oder wird eine Überschrift gezogen, erscheinen die Kategorien. Bei Klassisch ausgegraut.
  - **Geändert:** Die Gildenbank ist mindestens 530 breit, damit das Häkchen neben ihre drei Knöpfe passt. Im Blizzard-Design stehen Taschen, Bank und Gilde mittig zwischen Häkchen und „Einstellen“.
  - Tests: `test_bags.lua`.

## 0.15.0

Kurz: Die Reiter der Bereiche sehen jetzt aus wie eine Taskleiste: ein dunkles Band mit flachen Knöpfen, darunter eine goldene Linie als Grenze zum Inhalt.

- 0.15.0 (01.12.2026, Anmerkung KarloDerBaer zu 0.14):
  - **Geändert, Reiter der Bereiche:** dunkles Band über die ganze Breite, flache Knöpfe statt Blizzards Reitergrafik. Der gewählte Knopf ist hell mit weißer Schrift und goldener Unterkante. Unter dem Band liegt eine goldene Linie, danach etwas Abstand zum Inhalt.
  - Tests: `test_bags.lua`.

## 0.14.0

Kurz: Oben im Fenster gibt es Reiter: „Alles“ zeigt alle Bereiche, daneben je ein Reiter für Allgemein und jeden Bereich. Die Leiste rollt mit dem Mausrad, wenn es viele sind.
Kurz: „Allgemein“ lässt sich jetzt wie die anderen Bereiche verschieben, und „Übrige“ kannst du in einen Bereich ziehen.
Kurz: Der Hintergrund ist jetzt braun wie in Broker. In den Optionen kannst du auch Hellgrau oder das bisherige Grau wählen.

- 0.14.0 (01.12.2026, Anmerkungen KarloDerBaer zu 0.13):
  - **Neu, Reiter der Bereiche:** oben im Inhalt „Alles“, „Allgemein“ und je Bereich ein Reiter in der Reihenfolge der Bereiche, sobald es Bereiche gibt. Ein Reiter zeigt nur seinen Bereich, ohne große Überschrift. Rechtsklick öffnet das Menü des Bereichs. Die Leiste rollt waagerecht mit Mausrad und Pfeilen. Beim Schließen wieder „Alles“. Nicht im Reiter Schlüsselbund.
  - **Geändert, „Allgemein“ verschiebbar:** Platz in der Reihenfolge (`generalAt`, gehört zum Profil), Ziehen auf eine andere Bereich-Überschrift tauscht, im Menü Nach oben und Nach unten. Andere Bereiche lassen sich auch auf Allgemein ziehen. Löst man einen Bereich auf, behält Allgemein seinen Platz.
  - **Geändert:** Feste Abschnitte (Übrige, Reagenzientasche, Schlüsselbund, Materiallager, Accountbank) lassen sich per Ziehen in einen Bereich legen. Bei Klassisch bewegt das Ziehen weiter das Fenster.
  - **Neu, Hintergrund** (`bgStyle`): „Braun (wie Broker)“ (Standard, die Grafik der linken Spalte in Broker, gleichmäßig vergrößert, bis sie die Fläche füllt), „Hellgrau“, „Grau“ (wie 0.13).
  - Tests: `test_bags.lua`.

## 0.13.0

Kurz: Sobald du Bereiche anlegst, stehen alle übrigen Kategorien im Bereich „Allgemein“ ganz oben.
Kurz: Leere eigene Kategorien sind ausgeblendet. Hängt ein Gegenstand am Mauszeiger, erscheinen sie unten unter „Leere Kategorien“.
Kurz: Leere Plätze sind jetzt schlichte dunkle Flächen ohne Symbol. In den Optionen kannst du das alte Aussehen wählen.
Kurz: Der Hintergrund im Peon-Design ist heller, die Schnellfilter sind anfangs aus.

- 0.13.0 (01.12.2026, Anmerkungen KarloDerBaer zu 0.12):
  - **Neu, Bereich „Allgemein“:** Die Kategorien ohne Bereich bekommen eine Überschrift „Allgemein“, sobald es weitere Bereiche gibt. Er steht immer oben, lässt sich einklappen (`z:general`) und nimmt Kategorien per Ziehen auf, die damit ihren Bereich verlassen. Rechtsklick: Alles in die Bank, Neuer Bereich, Vorlagen. Nicht umbenennbar und nicht verschiebbar.
  - **Geändert, leere eigene Kategorien:** Standard ist jetzt „Beim Ziehen“ (auch in Ausgewogen). Sie erscheinen gesammelt unten unter „Leere Kategorien“, solange ein Gegenstand am Mauszeiger hängt. Das Aufnehmen eines Gegenstands ordnet dabei nichts anderes neu. Wer bisher „Als Platz“ hatte, bekommt einmal „Beim Ziehen“ (`layoutVer` 4).
  - **Geändert, Schnellfilter:** Standard aus, bisherige Einstellung einmal auf aus. In den Optionen unter Allgemein wieder einschaltbar.
  - **Geändert, Peon-Design:** hellerer Hintergrund hinter den Plätzen (Hintergrund der Formulare im Auktionshaus statt der Listen).
  - **Neu, Hintergrund der Plätze** (`slotBg`): „Schlicht, ohne Symbol“ (Standard) oder „Mit Symbol (wie Blizzard)“. Gilt für Taschen, Bank, Gildenbank, gespeicherte Ansicht und Ablage-Plätze.
  - Tests: `test_bags.lua`.

## 0.12.0

Kurz: Verschiebst du viele Gegenstände, zum Beispiel beim Öffnen der Post, ordnen sich die Taschen wieder sauber an. Nur solange die Maus im Fenster ist, bleiben Abschnitte und Plätze stehen, ein entnommener Gegenstand hinterlässt eine Lücke.
Kurz: Neu sind Bereiche. Sie gliedern das Fenster wie Überschriften, sind durch dünne Linien getrennt und lassen sich einklappen. Lege sie mit Rechtsklick auf eine Überschrift an oder ziehe eine Überschrift auf „+ Neuer Bereich“.
Kurz: Die bisherigen eigenen Bereiche heißen jetzt eigene Kategorien.
Kurz: Die Taschen sehen jetzt aus wie Broker, mit Reitern unten für Taschen, Bank, Gilde und Schlüsselbund. Die Transparenz stellst du in den Optionen ein, das alte Aussehen ist dort weiter wählbar.
Kurz: Neue Helfer: Schnellfilter unter der Suche, gleiche Gegenstände als ein Platz, „Alles in die Bank“ im Menü einer Überschrift und „Alles gesehen“ an der Kategorie Neu.
Kurz: Die Fußzeile zeigt anfangs nur dein Gold. Mit Rechtsklick wählst du freie Plätze, Händlerwert, Marktwert und Währungen dazu.
Kurz: Jeder Charakter kann für Bags ein eigenes Profil nutzen, mit eigenen Kategorien und Bereichen.

- 0.12.0 (01.12.2026, Konzept `docs/konzepte/bags/Peon_Bags_Bereiche_und_Design.md`, mit KarloDerBaer abgestimmt, braucht Peon 0.30 für das Profil):
  - **Geändert, Festhalten:** `holdLayout` ist eine Auswahl: „Solange die Maus im Fenster ist“ (Standard), „Bis zum Schließen“, „Nie“. Bisher an wird zur Maus, aus zu „Nie“. Verlässt die Maus das Fenster, nachdem umgeräumt wurde, ordnet Bags nach etwa einer Sekunde neu (nicht, solange ein Gegenstand am Mauszeiger hängt).
  - **Neu, Lücken:** Ein entnommener Gegenstand hinterlässt beim Festhalten eine Lücke an seinem Platz, ein zurückgelegter nimmt sie wieder ein. So rutscht beim Einlagern nichts unter die Maus.
  - **Neu, Notbremse:** Würde ein festgehaltener Abschnitt um mehr als zwei Reihen wachsen, wird neu angeordnet. Es entstehen keine hohen Türme mehr.
  - **Geändert:** Neue Abschnitte vor dem ersten festgehaltenen (wie „Neu“) kommen oben dazu statt unten.
  - **Neu, Bereiche** (`Zones.lua`, `zones`, `zoneCats`, `<Fenster>ZonesOff`): Kategorien ohne Bereich stehen oben, darunter die Bereiche mit großer Überschrift, getrennt durch eine dünne Linie. Anfangs gibt es keine. Anlegen über Rechtsklick auf eine Überschrift („In neuen Bereich“, die Überschrift wird gleich zum Eingabefeld), über das Feld „+ Neuer Bereich“ beim Ziehen einer Überschrift oder in „Einstellen“. Vorlagen Handwerk, Verbrauch und Sonstiges. Umbenennen per Doppelklick oder Menü, Reihenfolge per Ziehen, Menü oder Pfeilen, Auflösen ohne Rückfrage. Einklappen per Klick, mit Umschalttaste alle. Je Fenster abwählbar. Nicht bei Klassisch.
  - **Geändert:** Rechtsklick auf eine Überschrift öffnet ein Menü (Alles in die Bank, In neuen Bereich, Verschieben nach, Vorlagen, Einklappen). Ziehen einer Überschrift auf eine andere legt sie zusätzlich in deren Bereich.
  - **Geändert, Begriffe:** „Eigene Bereiche“ heißen jetzt „eigene Kategorien“. Gespeicherte Daten bleiben gleich.
  - **Neu, Peon-Design** (`style`, Standard für alle, wirkt nach /reload): Metallrahmen mit rundem Bild, dunkler Bereich hinter den Plätzen, Leiste hinter der Fußzeile, goldene Überschriften der Bereiche. Reiter unten Taschen, Bank, Gilde, Schlüsselbund statt der Knöpfe in der Mitte. Der Schlüsselbund ist dort ein Reiter, das eigene Fenster gibt es nur im Blizzard-Design. Transparenz des Hintergrunds 0 bis 90 Prozent (`transparency`).
  - **Neu, Schnellfilter** (`filterBar`, `filterOff`): Knöpfe Neu, Quest, Ausrüstung und je Bereich unter der Suche. Rechtsklick wählt die Knöpfe.
  - **Neu, Zusammenfassen** (`<Fenster>Merge`, in der Vorauswahl Kompakt): mehrere Stapel eines Gegenstands als ein Platz mit Gesamtzahl, der Tooltip nennt die Stapel.
  - **Neu, Alles in die Bank / in die Taschen:** im Menü einer Kategorie oder eines Bereichs bei offener Bank. Die Gegenstände wandern nacheinander, bei voller Bank oder im Kampf hört es mit einer Meldung auf.
  - **Neu, Alles gesehen:** Häkchen an der Überschrift „Neu“ und Eintrag im Menü.
  - **Geändert, Fußzeile** (`footParts`, `footCurrencies`): Standard nur Gold. Rechtsklick wählt freie Plätze (mit Angaben je Taschenart wie Kräuter), Händlerwert, Marktwert aus Broker (nur mit Broker) und Währungen.
  - **Neu, Bags-Profil:** Auswahl in den Optionen unter Allgemein und in „Einstellen“. Eigene Kategorien mit Zuordnungen, Bereiche, Reihenfolge und Auswahl je Fenster gehören ab jetzt zum Profil (Kern-API 30 `keepInProfile`). Andere vorhandene Profile bekommen beim ersten Laden eine Kopie. Fensterpositionen und gespeicherte Taschen bleiben für das ganze Konto.
  - Tests: `test_bags.lua`.

## 0.11.0

Kurz: Die Taschen nutzen den Platz besser. Abschnitte brechen in mehrere Reihen um, damit mehr nebeneinander passen, und kleine Abschnitte stehen übereinander neben einem hohen.

- 0.11.0 (26.11.2026, Wunsch KarloDerBaer):
  - **Neu:** „Zeilen ausgleichen“ (`Balance` je Fenster). Die Abschnitte bleiben in ihrer Reihenfolge. Für alle Zeilen zusammen wird geplant, welche Abschnitte sich eine Zeile teilen und in wie vielen Reihen sie dort umbrechen, damit das Fenster am niedrigsten wird. Kein Abschnitt wird schmaler als 3 Spalten. Bleibt in einer Zeile Breite übrig, werden ihre Abschnitte wieder breiter, solange sie dadurch Reihen sparen. Ersetzt „Lücken füllen“ und „Große Abschnitte schmaler“, die dann ausgegraut sind.
  - **Neu:** „Abschnitte stapeln“ (`Stack` je Fenster, nur mit Zeilen ausgleichen). Ein kleiner Abschnitt kommt unter einen niedrigeren Abschnitt derselben Zeile, wenn er dort hineinpasst. Beim Festhalten der Anordnung rutscht ein Stapel nach unten, wenn ein Abschnitt darin wächst.
  - **Geändert:** Die Vorauswahlen Ausgewogen und Kompakt schalten beides ein. Wer bisher Ausgewogen oder Kompakt hatte, bekommt beides automatisch, bei Locker, Untereinander und Individuell ohne Lücken füllen und schmaler bleibt es aus.
  - Beispiel mit zehn Abschnitten wie im Taschenfenster bei 12 Spalten: 473 statt 580 Punkte hoch (Rechnung im Test).
  - Tests: `test_bags.lua`.

## 0.10.1

Kurz: Der Knopf Gildenbank im Taschenfenster heißt jetzt Gilde. In der Auswahl der Charaktere steht dein eingeloggter Charakter oben, die anderen folgen unter einem Trenner.

- 0.10.1 (26.11.2026, Wunsch KarloDerBaer):
  - **Geändert:** Knopf „Gildenbank“ heißt „Gilde“.
  - **Geändert:** Auswahl des Charakters ohne Zusatz „(eingeloggt)“. Der eingeloggte Charakter steht immer oben, darunter ein Trenner und die anderen Charaktere. Text `SAVED_ME` entfällt.
  - Tests: `test_bags.lua`.

## 0.10.0

Kurz: Der Schlüsselbund öffnet sich in einem eigenen kleinen Fenster. Wer ihn lieber im Taschenfenster hat, stellt das unter Anzeige ein.
Kurz: Verschiebst du Gegenstände, bleiben die Abschnitte an ihrem Platz. Platzsparend neu geordnet wird beim nächsten Öffnen.
Kurz: Die Knöpfe Taschen, Bank und Gildenbank sind jetzt immer da, auch für den eingeloggten Charakter. Die Auswahl des Charakters steht oben neben den Taschen.

- 0.10.0 (26.11.2026, Board Bags von KarloDerBaer):
  - **Behoben:** Für den eingeloggten Charakter fehlten die Knöpfe Bank und Gildenbank, bei einem anderen Charakter waren sie da. Sie erschienen nur in der gespeicherten Ansicht.
  - **Geändert:** Taschen, Bank und Gildenbank stehen immer mittig zwischen Sortieren und Einstellen. Mit dem eingeloggten Charakter zeigt Bank die zuletzt gesehene Bank, Taschen führt zurück zu den echten Taschen.
  - **Geändert:** Die Auswahl des Charakters steht rechts neben der Taschenleiste zwischen Taschen und Suche. Sie füllt den Platz bis zur Suche (100 bis 160 breit), das Suchfeld im Taschenfenster ist etwas schmaler. Das Fenster ist mindestens so breit, dass Leiste, Auswahl und Suche nebeneinander passen.
  - **Neu:** Schlüsselbund als eigenes kleines Fenster (`Keyring.lua`, 8 Spalten, Größe wie die Taschen, Position wird gemerkt). Der Knopf Schlüsselbund des Spiels und der Knopf in der Taschenleiste öffnen und schließen es. Einstellung „Schlüsselbund im Taschenfenster“ (`keyWithBags`, Standard aus) zeigt ihn wie bisher als Abschnitt der Taschen. Die gespeicherte Ansicht folgt der Einstellung.
  - **Neu:** „Abschnitte beim Umräumen nicht verschieben“ (`holdLayout`, Standard an, gilt für Taschen, Bank und Gildenbank). Solange ein Fenster offen ist, bleibt jeder Abschnitt in seiner Zeile an seiner Stelle und behält seine Breite. Wächst er, bekommt er weitere Reihen. Ein leerer Abschnitt lässt seinen Platz frei, neue Abschnitte kommen unten dazu. Neu geordnet wird beim nächsten Öffnen, beim Ändern einer Einstellung und beim Ein- oder Ausklappen. Das Zuordnen zu einem eigenen Bereich zählt als Umräumen.
  - **Behoben:** Der Knopf Schlüsselbund in der Taschenleiste hatte kein Bild (Pfad mit einfachem Rückstrich).
  - Tests: `test_bags.lua` (Schlüsselbund-Fenster, Einstellung, Ortknöpfe beim eigenen Charakter, Lage der Auswahl, Anordnung festhalten).

## 0.9.1

Kurz: Der alte Hinweis zum neuen Layout der Taschen erscheint nicht mehr.

- 0.9.1 (25.11.2026, Pflege, Zustimmung KarloDerBaer):
  - **Entfernt:** einmaliger Hinweis `bags:layout-2026-11` (ab 0.7) samt Texten in `Locales.lua`.
  - Tests: `test_bags.lua`.

## 0.9.0

Kurz: Die Einstellungen sind aufgeräumt und haben drei Reiter: Allgemein, Anzeige und Erweitert. Erklärungen stehen im Tooltip, wenn du mit der Maus auf eine Einstellung zeigst.
Kurz: Eigene Bereiche legst du nur noch im Taschenfenster über „Einstellen“ an, nicht mehr in den Einstellungen.

- 0.9.0 (25.11.2026, Leitfaden für Einstellungen, Aufteilung von KarloDerBaer freigegeben):
  - **Geändert:** Optionsseite mit den Reitern Allgemein (Taschen, Bank und Gildenbank ersetzen, Taschen automatisch öffnen als ein Block mit sechs kleinen Haken), Anzeige (Spalten, Größe und Anordnung je Fenster, Taschenleiste, Qualitätsrahmen, Leuchten, Müll abdunkeln) und Erweitert (Fensterpositionen zurücksetzen, gespeicherte Charaktere). Gespeicherte Werte und ihre Namen bleiben gleich.
  - **Geändert:** Jeder Schalter hat einen Satz als Tooltip statt Text darunter (Kern-API 29). Der Hinweis zu eigenen Bereichen steht im Tooltip der Anordnung.
  - **Entfernt:** Liste „Eigene Bereiche“ mit ihren Knöpfen auf der Optionsseite. Anlegen, Umbenennen, Löschen und Reihenfolge gehen weiter im Fenster über „Einstellen“. Die Bereiche bleiben gespeichert.
  - Tests: `test_bags.lua` (drei Reiter, keine Liste der Bereiche, Block automatisch öffnen).

## 0.8.0

Kurz: Im Taschenfenster wählst du oben einen Charakter und siehst seine Taschen und seine Bank so, wie sie zuletzt waren. Damit siehst du auch die eigene Bank unterwegs.
Kurz: Die Gildenbank sieht jetzt aus wie Taschen und Bank und kennt dieselben Einstellungen, auch eigene Bereiche.
Kurz: Der Schlüsselbund steht als eigener Abschnitt im Taschenfenster.

- 0.8.0 (25.11.2026, Konzept `docs/konzepte/ledger/Peon_Ledger_Schlank.md` Abschnitt 3.3 und Bauabschnitt S3, Wünsche KarloDerBaer):
  - **Gespeicherte Ansicht** (`Saved.lua`, neue SavedVariable `PeonBagsSaved`): Bags speichert Taschen (mit Reagenzientasche und Schlüsselbund) und Bank je Charakter platzgenau. Taschen kurz nach dem Einloggen, beim Schließen des Taschenfensters und beim Abmelden, die Bank beim Öffnen und bei jeder Änderung, solange sie offen ist. Ein Platz ist ein kurzer Text aus Gegenstand, Stückzahl und Qualität, bei Varianten („… des Affen“) mit Name. Freie Plätze zählen nur als Zahl je Tasche.
  - **Auswahl des Charakters** im Taschenfenster neben „Sortieren“: der eingeloggte Charakter oben mit den echten Taschen, darunter alle Charaktere des Realms mit gespeichertem Stand. Ein anderer Charakter zeigt seinen Stand nur zum Ansehen: Titel „Taschen von … · vor 3 Tg.“ (ab 7 Tagen gelb), Fußzeile mit belegten und freien Plätzen und Gold, Tooltip und Umschalt-Klick gehen, Ziehen und Ablegen nicht. Statt der Taschenleiste stehen dort die Knöpfe Taschen, Bank und Gildenbank. Ohne gespeicherten Stand sind sie grau, der Tooltip sagt, wie man ihn bekommt. Die Gildenbank bleibt grau, bis sie gespeichert wird (Bauabschnitt S6).
  - Die Ansicht ordnet wie das echte Fenster: dieselben Kategorien, eigenen Bereiche, eingeklappten Abschnitte und Layout-Einstellungen. Die Bank erscheint mit den Einstellungen des Bankfensters. Schließen des Fensters führt zurück zu den echten Taschen. Im Kampf wechselt die Ansicht erst danach.
  - **Bank unterwegs**: Mit dem eigenen Charakter zeigt der Knopf Bank die zuletzt gesehene Bank.
  - **Schnittstelle** für andere Module (Ledger, Reiter Charaktere): `bags:ShowSaved(name, ort)` mit `ort` = `"bags"`, `"bank"` oder `"guild"`, Rückgabe true, wenn gezeigt. Dazu `bags:HasSaved(name, ort)` und `bags:SavedChars()`. `name` ist der volle Name mit Nachname wie in Ledger.
  - **Optionen:** Liste „Gespeicherte Charaktere“ mit dem Alter von Taschen und Bank und Knopf „Gewählten löschen“ (mit Rückfrage). Sie kommt beim Umbau der Seite nach dem Leitfaden in den Reiter Erweitert. Kein neuer Schalter, gespeichert wird immer.
  - **Gildenbank wie Taschen und Bank** (KarloDerBaer, 24.11.2026): derselbe Rahmen wie die Bank mit rundem Bild (Symbol des gewählten Fachs), Titel „Gilde – Gildenbank“, Anordnung Klassisch, Nach Art oder Individuell mit den eigenen Bereichen, dazu „Leere eigene Bereiche“ im Reiter Layout. Die Vorauswahl zählt bei der Gildenbank jetzt alle Einstellungen mit (`guildGroupsOff` neu).
  - **Schlüsselbund (Fehler):** Er erschien in Blizzards eigenem kleinen Fenster, grau überlagert, der Schlüssel war nicht anklickbar und das Fenster nicht verschiebbar. Ursache: Forever führt ihn als Tasche −1 (`KEYRING_CONTAINER` = `Enum.BagIndex.Keyring` = −1, 32 Plätze, gesehen 25.11.2026). Peon_Bags kannte nur die Taschen 0 bis 5 und ließ Blizzards Fenster dafür stehen.
  - **Schlüsselbund (Behebung):** eigener Abschnitt „Schlüsselbund“ am Ende des Taschenfensters, Knopf in der Taschenleiste, „Schlüssel x/y“ in der Fußzeile. Der Knopf Schlüsselbund des Spiels öffnet das Taschenfenster. Blizzards Schlüsselbund-Fenster bleibt wie die übrigen Taschenfenster versteckt. Die Nummer kommt aus `KEYRING_CONTAINER` oder `Enum.BagIndex.Keyring`. Der Schlüsselbund gehört nie zur Bank (in anderen Spielversionen ist −1 das Hauptfach der Bank).

## 0.7.0

Kurz: Unter „Einstellen“ gibt es jetzt zwei Reiter. „Kategorien“ enthält die bisherigen Einstellungen, „Layout“ die neuen zum Platzsparen.
Kurz: Oben unter „Layout“ wählst du eine Vorauswahl: Untereinander, Locker, Ausgewogen oder Kompakt. Änderst du einzelne Einstellungen, heißt sie „Individuell“.
Kurz: Taschen, Bank und Gildenbank lassen weniger Plätze leer: Kleine Abschnitte füllen Lücken, große werden schmaler, freie Plätze können als ein Platz mit Zahl erscheinen.

- 0.7.0 (16.11.2026, Wunsch KarloDerBaer, Konzept `docs/konzepte/bags/Peon_Bags_Layout.md`):
  - **Reiter:** Die Leiste „Einstellen“ hat die Reiter „Kategorien“ (Anordnung, Kategorien, eigene Bereiche wie bisher) und „Layout“. Der zuletzt gewählte Reiter bleibt (`setupTab`). Der Haken „Abschnitte nebeneinander“ steht jetzt unter „Layout“. Titel der Leiste „Einstellen“ statt „Anordnung“.
  - **Vorauswahl:** Auswahlliste oben im Reiter Layout. Untereinander (jeder Abschnitt eine Zeile), Locker (wie bis 0.6), Ausgewogen (Standard), Kompakt. Weicht eine Einstellung ab, zeigt die Liste „Individuell“. Gespeichert werden nur die einzelnen Werte. Spalten und Breite je Abschnitt gehören nicht zur Vorauswahl.
  - **Lücken füllen** (`Fill`): Ein Abschnitt kommt in die erste Zeile, in der er Platz hat, nicht nur in die letzte.
  - **Große Abschnitte schmaler** (`Narrow`): Ein Abschnitt mit mehr Gegenständen als Spalten wird so schmal, wie es bei gleich vielen Reihen geht (12 Plätze bei 10 Spalten: 6 × 2). Daneben passen andere Abschnitte.
  - **Freie Plätze als ein Platz** (`FreeStack`): Statt aller leeren Plätze eines Abschnitts steht ein echter leerer Platz je Taschenart mit der Zahl der freien Plätze. Ablegen legt den Gegenstand genau dort hinein. Spezialtaschen (zum Beispiel Kräutertasche) bekommen ihren eigenen Platz.
  - **Leere eigene Bereiche** (`Empty`): „Mit Hinweis“ wie bisher, „Als Platz“ (Name und ein Ablage-Platz, Standard), „Beim Ziehen“ (ausgeblendet, erscheinen solange ein Gegenstand am Mauszeiger hängt). Gilt auch für „Übrige“.
  - **Spalten** stellbar in der Leiste, dazu **Spaltenzahl automatisch** (`AutoCols`): nimmt die Spaltenzahl bis zur eingestellten, bei der das Fenster am kleinsten ist.
  - **Breite je Abschnitt** (`Widths`): Spalten je Abschnitt mit „-“ und „+“, Klick auf den Wert stellt wieder „auto“ ein. Gilt je Fenster, bleibt bei „Standardwerte“, Löschen eines Bereichs entfernt seine Breite.
  - **Hinweis beim ersten Start** (Peon-Hinweisfenster, Kern-API 20, `bags:layout-2026-11`): erklärt die Überarbeitung und wo die Einstellungen sind (Knopf „Einstellen“, Reiter Kategorien und Layout, Vorauswahl). Erscheint einmal je Konto, `/peon neu` zeigt ihn wieder.
  - Die Planung der Zeilen ist eine eigene Rechnung (`ns.PlanLayout`), die Tests prüfen sie ohne Fenster.
  - **Im Spiel prüfen:** Aussehen der Reiter und der Auswahlliste in der Leiste. Vorauswahl wechseln und „Individuell“ nach einer Einzeländerung. Ablegen auf dem Platz mit der Zahl der freien Plätze und auf dem Ablage-Platz eines leeren Bereichs. „Beim Ziehen“: Bereiche erscheinen beim Aufnehmen eines Gegenstands und verschwinden beim Ablegen. Spaltenzahl automatisch bei wenigen und vielen Gegenständen. Bank mit Kompakt.

## 0.6.1

Kurz: Über den Knopf „Blizzard“ im Bankfenster kannst du wieder Bankfächer kaufen. Kosten und Kaufen-Knopf erscheinen wieder.

- 0.6.1 (12.11.2026, Fehlerbericht aus dem Spiel):
  - **Fehler:** Mit Peon_Bags fehlten in Blizzards Bankfenster unten die Kosten und der Knopf „Kaufen“, auch nach Klick auf „Blizzard“. Ohne Peon_Bags ging es.
  - **Befund im Spiel:** Laut Spiel waren Text „Kosten:“ und Kaufen-Knopf eingeblendet (`IsShown`), das Fenster hing wieder an `UIParent`, Bankart 0 (Charakter). Sie waren also da, aber nicht zu sehen. Ein Neuprüfen der Einblendung allein (erster Versuch) half nicht.
  - **Ursache (im Spiel gemessen):** Der Kaufen-Knopf lag bei x = 4878, das Bankfenster endet bei 496. Er hängt rechts am Betrag (`BankPanel.MoneyDisplay`), und dieser war riesig breit. Peon_Bags versteckt Blizzards Bankfenster in einem Rahmen mit Größe 0,001. Dort misst das Spiel Texte riesig breit, weil Schrift eine Mindestgröße hat. Blizzards Geldanzeigen setzen jede Münze auf die gemessene Textbreite (`MoneyFrame_Update`), und das Spiel behält die Messung, solange sich der Text nicht ändert. Dasselbe beim eigenen Gold unten rechts (`BankPanel.MoneyFrame`): Dort war nur „16“ zu sehen, Gold und Silber lagen außerhalb. „Kosten:“ selbst war richtig breit (Text vor dem Verstecken gesetzt).
  - **Behebung:** Beim Zurückholen eines versteckten Fensters (`ns.Untuck`, Bank und Gildenbank) setzt Peon_Bags alle Texte des Fensters einmal neu, damit das Spiel sie neu misst, und lässt beide Geldanzeigen der Bank neu berechnen (`Refresh`). Das passiert sofort und noch einmal einen Bildaufbau später. Gilt für den Knopf „Blizzard“ und für das Abschalten von „Taschen und Bank ersetzen“ bei offener Bank. Blizzards Kauf selbst bleibt unberührt.
  - **Hinweis zur Fehlersuche:** Die ersten beiden Fassungen wurden im Spiel nie geladen, Peon_Bags stand im AddOns-Ordner auf Manager (echter Ordner 0.6.0), nicht auf Entwicklung.
  - **Im Spiel geprüft (KarloDerBaer, 12.11.2026):** Bank öffnen, „Blizzard“ klicken: Kosten, Betrag und „Kaufen“ sind da. Gildenbank mit „Blizzard“ noch nicht geprüft.
  - Das Springen des Fensters nach rechts oben dabei kam von Peon_Mover, behoben in Mover 0.1.1.

## 0.6.0

Kurz: Kleine Abschnitte stehen jetzt nebeneinander, so bleiben weniger Plätze leer. Abschalten kannst du das unter „Einstellen“.
Kurz: Kategorien und eigene Bereiche sortierst du um, indem du eine Überschrift auf eine andere ziehst.

- 0.6.0 (07.11.2026, Wunsch KarloDerBaer nach dem ersten Test von 0.5.0):
  - **Nebeneinander:** Abschnitte mit weniger Gegenständen als Spalten teilen sich eine Zeile, wenn sie zusammen hineinpassen. Ein Abschnitt ist so breit wie seine Plätze, mindestens wie seine Überschrift. Volle Zeilen und Abschnitte ohne Überschrift stehen allein. Haken „Abschnitte nebeneinander“ in der Leiste, je Fenster (`bagPack`, `bankPack`, `guildPack`, Standard an).
  - **Ziehen an der Überschrift:** Eine Kategorie auf eine andere ziehen legt sie an deren Stelle, nach oben gezogen davor, nach unten gezogen dahinter. Dasselbe für eigene Bereiche. Beim Ziehen folgt der Name dem Mauszeiger. Andere Überschriften („Übrige“, Reagenzientasche) bewegen weiter das Fenster. Gegenstände auf eine Überschrift ziehen geht wie bisher.
  - **Im Spiel prüfen:** Abstände und Breiten nebeneinander (lange Namen wie „Tränke und Elixiere“), Ziehen einer Überschrift auf eine andere, Loslassen außerhalb (nichts passiert), Fenster weiter an „Übrige“ verschiebbar.

## 0.5.0

Kurz: Neuer Knopf „Einstellen“ im Taschenfenster: Wähle Klassisch, Nach Art oder Individuell, hake die Kategorien an, die du sehen willst, und lege eigene Bereiche fest.
Kurz: Ein Klick auf eine Überschrift klappt den Abschnitt ein, und neue Gegenstände stehen auf Wunsch unter „Neu“.

- 0.5.0 (07.11.2026, Wunsch KarloDerBaer, Konzept `Peon_Bags_Anordnung.md`):
  - **Einstellen statt „Nach Art“:** „Sortieren“ steht links, „Einstellen“ rechts in der Knopfreihe (Taschen, Bank, Gildenbank). „Einstellen“ öffnet eine Leiste neben dem Fenster, rechts oder links, wenn rechts kein Platz ist. Sie ist so hoch wie das Fenster und rollt. Neue Datei `Setup.lua`.
  - **Drei Anordnungen:** Klassisch (alle Taschen zusammen, ohne Kategorien und Bereiche), Nach Art (angehakte Kategorien, darunter „Übrige“), Individuell (eigene Bereiche, dann Kategorien, dann „Übrige“). In der Leiste sind bei Klassisch Kategorien und Bereiche ausgegraut, bei Nach Art die Bereiche. Die Gildenbank kennt nur Klassisch und Nach Art.
  - **17 automatische Kategorien:** Neu, Quest, Ausrüstung, Essen und Trinken, Tränke und Elixiere, Verbände, Verbrauchbares, Handwerkswaren, Reagenzien, Rezepte, Edelsteine, Munition und Köcher, Taschen, Schlüssel, Verschiedenes, Müll, Freie Plätze. Je Fenster an- und abwählbar, die Reihenfolge gilt für alle Fenster. Ist eine Kategorie abgewählt, gilt die nächste passende (ein Trank ohne „Tränke und Elixiere“ steht unter „Verbrauchbares“), sonst „Übrige“.
  - **Eigene Bereiche je Fenster abwählbar:** So kann ein Bereich in den Taschen genutzt werden und in der Bank nicht. Dort wird der Gegenstand dann automatisch einsortiert. In der Leiste: anhaken, umbenennen (Klick auf den Namen), verschieben, löschen, neu.
  - **Einklappen:** Klick auf eine Überschrift ohne Gegenstand am Mauszeiger klappt den Abschnitt ein, eingeklappt steht die Anzahl dahinter. Mit Gegenstand am Mauszeiger bleibt der Klick das Ablegen.
  - **Neu:** Frisch erhaltene Gegenstände bleiben unter „Neu“, bis das Fenster geschlossen wird, auch wenn man sie schon mit der Maus überfahren hat.
  - **Übernahme:** Mit eigenen Bereichen wird aus „Taschenreihenfolge“ Individuell ohne Kategorien, aus „Nach Art“ Individuell mit Kategorien. Ohne Bereiche wird „Taschenreihenfolge“ zu Klassisch, „Nach Art“ bleibt. „Neu“ ist bei übernommenen Einstellungen anfangs aus.
  - **Im Spiel prüfen:** Leiste neben Taschen, Bank und Gildenbank (Lage, Rollen, Ausgrauen, Pfeile, Häkchen), Fenster an den rechten Rand ziehen (Leiste wechselt nach links), Einklappen auch im Kampf, Kategorien mit echten Gegenständen (Tränke, Essen, Munition, Schlüssel), Neu nach Beute und nach dem Schließen, Übernahme der bisherigen Anordnung.

## 0.4.0

Kurz: Mit Peon_Panel öffnest du die Taschen von der Leiste aus und siehst die freien Plätze.

- 0.4.0 (07.11.2026): Starter für Peon_Panel, ohne Minimap-Button: Klick öffnet und schließt die Taschen, Texte freie Plätze (Standard) sowie belegte und alle Plätze. Die Reagenzientasche zählt wie im Fuß des Fensters nicht mit.

## 0.3.0

Kurz: In Taschen und Bank kannst du jetzt eigene Bereiche anlegen und Gegenstände per Ziehen auf die Überschrift zuordnen, zum Beispiel alles, was du behalten willst.

- 0.3.0 (06.11.2026, Idee von KarloDerBaer, Konzept `Peon_Bags_Bereiche.md`, Bauabschnitte B1 bis B3):
  - **Eigene Bereiche:** frei benennbar, oben im Fenster von Taschen und Bank, in beiden Anordnungen, accountweit. Bei „Taschenreihenfolge“ steht der Rest unter „Übrige“. Ohne Bereiche sieht das Fenster aus wie bisher. Die Gildenbank bleibt unverändert.
  - **Zuordnen:** Gegenstand auf die Überschrift ziehen oder mit dem Gegenstand am Mauszeiger darauf klicken. Er geht zurück in seinen Platz und steht im Bereich, auch weitere Stapel und Stapel aus der Reagenzientasche. Auf „Übrige“ oder eine feste Überschrift gelegt, verlässt er den Bereich. Gegenstände mit Zusatz werden je Variante getrennt.
  - **Verwalten:** Abschnitt „Eigene Bereiche“ auf der Optionsseite: neu, umbenennen, löschen (Rückfrage, wenn Gegenstände zugeordnet sind), nach oben und unten. „Standardwerte“ lässt Bereiche und Zuordnung stehen.
  - Braucht jetzt Peon API 7 (Liste auf der Optionsseite). Neue Datei `Groups.lua`.
  - **Im Spiel prüfen:** Ablegen per Ziehen und per Klick (Gegenstand wieder im selben Platz, ohne Sperre und ohne Fehlermeldung), Teilstapel nach Umschalt+Klick, Zuordnen im Kampf (Plätze rücken danach, Tränke bleiben benutzbar), Bank, Reagenzientasche, Gegenstände mit Zusatz, Fenster ziehen an einer Überschrift, Eingabefelder der Rückfragen.

## 0.2.2

Kurz: Das Taschenbild wird wieder angezeigt und der Ring verdeckt die Taschenleiste nicht mehr.

- 0.2.2 (05.11.2026, Fehler von KarloDerBaer beim ersten Test in Forever):
  - **Taschenbild fehlte:** Das runde Feld oben links war leer und durchsichtig, weil das Bild gesetzt wurde, bevor das Fenster seinen Rahmen kannte. Die Bank war nicht betroffen, sie setzt ihr Bild beim Öffnen erneut.
  - **Ring zu groß:** Das Fenster hatte den großen Ring von Blizzards Vorlage, der in die erste Schaltfläche der Taschenleiste ragte. Jetzt der kleine Ring von Blizzards Taschen (`HeldBagLayout`), die runde Maske liegt genau auf dem Bild.
  - **Im Spiel prüfen:** Taschenbild rund und mittig im Ring, Taschenleiste frei.

## 0.2.1

- 0.2.1 (23.10.2026, vorbeugend nach dem Tooltip-Fehler): Beim Öffnen der Taschen liest Peon_Bags die Aufrufkette (`debugstack`), um interne Weiterleitungen von Blizzard zu erkennen. Ist sie geheim, wird sie nicht mehr durchsucht (sonst derselbe Lua-Fehler wie in Tooltip 0.7.1), sondern als leer behandelt.

## 0.2.0

- 0.2.0 (07.10.2026, Wünsche KarloDerBaer nach dem ersten Test):
  - **Knopf „Nach Art“** als Umschalter statt „Anordnung: Taschenreihenfolge“ (Text war zu lang): grau = Taschenreihenfolge, farbig = nach Art. Taschen, Bank und Gildenbank.
  - **Rahmen wie Blizzards Fenster:** Taschen mit Blizzards Taschen-Vorlage (`PortraitFrameFlatTemplate`, brauner Rahmen, kleines rundes Taschenbild wie Blizzards kombinierte Taschen), Bank mit Blizzards Bank-Vorlage (`PortraitFrameTemplate`, Bild des Bankiers), Gildenbank wie bisher (`BasicFrameTemplateWithInset`, Blizzards Gildenbank ist ebenfalls schlicht). Rückfall wie bisher. Taschenleiste und Knöpfe rücken neben das runde Bild.
  - **Im Spiel prüfen:** Aussehen (Titel, Bild, Abstände), Knopf grau/farbig gut unterscheidbar.

## 0.1.0

- 0.1.0 (07.10.2026, Bauabschnitte T1–T4):
  - **Taschenfenster:** alle Taschen (0–4) in einem Raster, **Reagenzientasche als eigener Abschnitt**; Kopf mit Name, Taschenleiste (Taschen tauschen per Klick/Ziehen, Überfahren hebt die Plätze der Tasche hervor), Suchfeld; Knöpfe „Anordnung: …“ und „Sortieren“ (nur wenn das Spiel `C_Container.SortBags` hat); Fuß mit freien Plätzen („19/26 frei   Reagenzien 11/12“) und Gold. Ziehen am Fenster verschiebt, Position gemerkt; ESC schließt.
  - **Anordnung** per Knopf umschaltbar (gemerkt): Taschenreihenfolge oder **nach Art** mit Abschnitten Ausrüstung, Verbrauchbares, Handwerk, Quest, Sonstiges, Müll, Frei (Art aus `C_Item.GetItemInfoInstant`, darin nach Qualität, Name, Anzahl). Die Reagenzientasche bleibt eigener Abschnitt.
  - **Plätze** = Blizzards Taschenknöpfe (`ContainerFrameItemButtonTemplate`, Rahmen-ID = Tasche, Knopf-ID = Platz, dazu `SetBagID`): Benutzen, Ziehen, Stapel teilen, Verkaufen am Händler, Tooltip macht Blizzards Code. Angezeigt: Symbol, Anzahl, Qualitätsrahmen, Questgegenstände, neue Gegenstände leuchten (bis Überfahren), Müll abgedunkelt mit Münzsymbol, Abklingzeit, gesperrt grau. Alle Knöpfe werden beim Einloggen angelegt; im Kampf neu dazugekommene Plätze und Anordnen geschützter Knöpfe werden nach dem Kampf nachgeholt.
  - **Suche:** Namensteil, Groß/klein und Umlaute egal; Treffer hell, Rest blass; gilt in allen drei Fenstern.
  - **Öffnen:** B-Taste und Taschenknöpfe (Blizzards `ToggleAllBags`/`ToggleBackpack`/`ToggleBag` nur mitgelesen), automatisch an Händler, Bank, Briefkasten, Auktionshaus, Handel, Gildenbank (je abschaltbar; schließt mit dem Fenster des Spiels, wenn es automatisch aufging). Blizzards Taschenfenster werden in einen versteckten Rahmen umgehängt.
  - **Bank:** eigenes Fenster mit der Bank; Blizzards Bankfenster wird in einen winzigen, unsichtbaren Rahmen umgehängt (bleibt offen, damit die Bank nicht schließt). Bank-Taschen aus `Enum.BagIndex` (Namen mit „bank“), nur Taschen mit Plätzen; Materiallager und Accountbank als eigene Abschnitte, falls sie Plätze haben. Knöpfe Anordnung, Sortieren (`SortBankBags`), „Blizzard“ (zeigt für diesen Besuch Blizzards Fenster, z. B. zum Kaufen von Plätzen). X/ESC schließt die Bank (`C_Bank.CloseBankFrame`).
  - **Gildenbank (vorbereitet, ungetestet):** Reiter je Fach (Symbol, grau ohne Rechte, Tooltip mit übrigen Abhebungen), 98 Plätze, Linksklick/Ziehen nimmt bzw. legt ab, Rechtsklick in die Taschen, Umschalt teilt Stapel, Gold und „heute noch abhebbar“, Einzahlen/Abheben mit eigener Rückfrage (Geld-Eingabe), Knopf „Blizzard“ (Protokoll, Rechte, Fächer kaufen). Nur wenn alle nötigen Funktionen da sind und Bagnon_GuildBank nicht geladen ist.
  - **Bagnon geladen:** Peon_Bags ersetzt nichts (Hinweis im Chat und in den Optionen), `/peon bags` öffnet trotzdem.
  - **Optionsseite:** Hauptschalter, Gildenbank ersetzen, Status; je Fenster Spalten, Größe, Anordnung; Taschenleiste; Qualitätsrahmen, Neu-Leuchten, Müll; automatisch öffnen (6 Haken); „Fensterpositionen zurücksetzen“, „Standardwerte“.
  - Bereiche für Peon_Feedback: Taschen, Bank, Gildenbank, Anordnung, Suche, Plätze, Öffnen/Schließen, Taschenleiste, Optionen.
- **Nächster Schritt:** Test im Spiel (**WoW komplett neu starten** – neuer Addon-Ordner). Dafür **Bagnon und BagBrother in der Addonliste abschalten** (sonst bleibt Peon_Bags passiv). Prüfen:
  - Benutzen, Ziehen, Stapel teilen, Anlegen, Verkaufen am Händler aus dem Fenster – auch im Kampf (Tränke), in beiden Anordnungen; keine Meldung „Aktion wegen AddOn blockiert“.
  - B-Taste, Taschenknöpfe, ESC; Blizzards Taschen bleiben weg; Taschenleiste (Tasche tauschen).
  - Bank: Rechtsklick legt in die Bank bzw. holt heraus; Bank schließt mit X; Knopf „Blizzard“; Was sind Taschen 7–14? Gibt es `SortBags`/`SortBankBags`?
  - Alt+Klick öffnet Ledger; Tooltip-Teile (Peon_Tooltip) unverändert.
  - Später Gildenbank: Fächer, Nehmen/Ablegen, Gold, Rechte, Blizzard-Knopf. Bagnon hat bei 12.1 eine Besonderheit beim Verstecken des Gildenbank-Fensters – falls das Fenster zuckt oder schließt, hier ansetzen.
