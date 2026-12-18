# Peon_ClassBuddy: Presets (Spec, Ausrüstung, Aktionsleisten)

Stand: 18.12.2026, abgestimmt mit KarloDerBaer (alle Fragen in Abschnitt 12 beantwortet). Prüfbefehl ab ClassBuddy 0.6.0, Ergebnis aus dem Spiel in 10.1. Presets umgesetzt in ClassBuddy 0.7.0 (Abschnitt 11, Schritte 3 bis 5).

Anlass: Wunsch von KarloDerBaer, den Duelspec zu verbessern. Ein Klick soll Talentgruppe, Ausrüstung und alle Aktionsleisten passend zu einer Spielweise einstellen.

## 1. Idee

Ein **Preset** ist eine gespeicherte Spielweise eines Charakters, z. B. „Kampf 1“, „Kampf 2“ oder „Meucheln“. Es besteht aus drei Teilen:

| Teil | Inhalt | Pflicht |
|---|---|---|
| Talentgruppe | Primär oder Sekundär (die zwei Specs des Duelspecs) | ja |
| Ausrüstung | ein Set aus Blizzards Ausrüstungsmanager | nein („keins“ lässt die Ausrüstung, wie sie ist) |
| Aktionsleisten | die Belegung aller gewählten Leisten | nein (ohne Belegung bleiben die Leisten, wie sie sind) |

Wählt man ein Preset, stellt der Klassenbuddy alle drei Teile ein. Mehrere Presets dürfen dieselbe Talentgruppe nutzen. So unterscheiden sich „Kampf 1“ und „Kampf 2“ nur in Ausrüstung und Leisten.

Die Presets gelten für alle Klassen, nicht nur für Schurken. Sie sind ein eigener Teil des Klassenbuddys neben Combo-Punkten, Giften und Seelensplittern.

## 2. Was das Spiel erlaubt (nachgelesen im Blizzard-Code, Zweig `forever`)

- **Duelspec:** Forever hat zwei Talentgruppen. Blizzards Talentfenster (`Blizzard_PlayerSpells/Camelot`) zeigt dafür die Reiter Primär und Sekundär, die zweite erst nach dem Freischalten (`GetNumSpecGroups() > 1`). Gewechselt wird mit `C_SpecializationInfo.SetActiveSpecGroup(1 oder 2)`, aktiv ist `C_SpecializationInfo.GetActiveSpecGroup()`. Fertig ist der Wechsel mit dem Ereignis `ACTIVE_TALENT_GROUP_CHANGED`.
- **Ausrüstung:** `C_EquipmentSet.UseEquipmentSet(id)`, fertig mit `EQUIPMENT_SWAP_FINISHED`. Im Kampf gesperrt (bekannt aus Peon_Fishing). Blizzard kennt selbst eine Zuordnung von Set zu Spec (`AssignSpecToEquipmentSet`), siehe 6.4.
- **Aktionsleisten:** Jedes Feld lässt sich auslesen (`GetActionInfo(feld)`) und neu belegen: Zauber, Gegenstand, Makro oder Ausrüstungsset auf den Mauszeiger nehmen und mit `PlaceAction(feld)` ablegen, `PickupAction(feld)` und `ClearCursor()` zum Leeren. Das geht nur außerhalb des Kampfs.
- **Felder:** Forever nutzt die Leisten der heutigen Spielversion: Hauptleiste mit Seiten, Zusatzleisten, dazu Felder für Haltungen (beim Schurken die Leiste in Verstohlenheit). Es gibt Zauberränge (`IsHighestSpellRank`), siehe 5.3.
- **Gemeinsame Leisten:** Die API kennt `C_ClassTalents.SetUsesSharedActionBars`. Ob Forever beide Talentgruppen mit getrennten oder gemeinsamen Leisten führt, wird im Spiel geprüft (Abschnitt 10). Für die Presets ist es egal, weil sie die Leisten nach jedem Wechsel selbst schreiben.

## 3. Bedienung

### 3.1 Fenster „Presets“

Ein Fenster mit den Bausteinen aus `Peon.UI` (Regeln in `docs\konzepte\Peon_UI_Design.md`). Links die Liste, rechts das gewählte Preset.

**Links: Liste der Presets**
- Name, darunter klein Talentgruppe und Set, z. B. „Primär · Kampf-Set“.
- Das aktive Preset ist hervorgehoben.
- Knöpfe darunter: **Neu**, **Kopieren**, **Löschen** (mit Rückfrage).

**Rechts: das gewählte Preset**
- **Name** (Feld zum Umbenennen)
- **Talentgruppe:** Auswahl Primär oder Sekundär, mit dem Namen der Skillung dahinter, wenn das Spiel einen liefert. Ohne freigeschalteten Duelspec nur Primär.
- **Ausrüstung:** Auswahlliste mit allen Sets aus dem Ausrüstungsmanager und „keins“. Fehlt das Set (gelöscht oder umbenannt), steht der alte Name rot da.
- **Aktionsleisten:** Zeile „38 Felder, zuletzt gespeichert 18.12.2026 20:14“. Beim aktiven Preset steht dahinter „speichert laufend“ (5.5).
- Großer Knopf **Aktivieren**.
- **Neu** übernimmt Talentgruppe, angelegtes Set und Leisten, wie sie gerade sind. Ein eigener Knopf zum Übernehmen der Leisten entfällt, weil das aktive Preset laufend mitspeichert.

**Eigener Reiter „Leisten“: Gemeinsame Leisten** (Wunsch KarloDerBaer, 18.12.2026, eigener Reiter nach der ersten Prüfung, weil die Auswahl für alle Presets gilt)
- Je Leiste ein Haken „gehört zu den Presets“ (Vorgabe: alle). Leisten ohne Haken sind **gemeinsame Leisten**: Kein Preset speichert oder ändert sie. Dort liegt, was man in jeder Spec braucht (Reittier, Ruhestein, Tränke).
- Die Auswahl gilt für alle Presets des Charakters, nicht je Preset. So bleibt es übersichtlich und eine gemeinsame Leiste ist sicher in jedem Preset gleich.
- Die Leisten heißen wie in Blizzards Einstellungen (Hauptleiste, Leiste 2 bis 8, Haltungsleiste). Die Hauptleiste hat mehrere Seiten, jede Seite ist einzeln wählbar.
- Fährt die Maus über eine Leiste, leuchten ihre Knöpfe auf dem Bildschirm auf (gesucht werden Blizzards Knöpfe und die von Bartender und Dominos, je nach dem Feld, das ein Knopf gerade zeigt). Der Tooltip zeigt, ob die Leiste gerade sichtbar ist, und was darauf liegt. Ausgeblendete Leisten sind grau beschriftet.

**Leere Felder** (abgestimmt 18.12.2026): Auf den Leisten der Presets ist ein im Preset leeres Feld auch nach dem Wechsel leer. Die Leisten sehen nach dem Wechsel also genau so aus wie zuletzt in diesem Preset. Dafür gibt es keinen Schalter mehr.

### 3.2 Schnell wechseln

- **Panel:** Eintrag „Presets“ im Panel des Klassenbuddys. Text ist der Name des aktiven Presets. Linksklick öffnet das Menü des Panels direkt unter dem Panel mit allen Presets (ein Klick aktiviert), „Presets verwalten“ und wie gewohnt Leiste und Optionen. Rechtsklick öffnet das Fenster. Dafür kann ein Starter ab Kern-API 34 sein Menü mit `menuOnLeft` auf den Linksklick legen (Wunsch KarloDerBaer nach der ersten Prüfung, 18.12.2026, ab ClassBuddy 0.7.1, Panel 0.6.0).
- **Fenster:** Rechtsklick auf ein Preset in der Liste aktiviert es direkt.
- **Tastenbelegung:** „Nächstes Preset“ und „Preset 1“ bis „Preset 5“ (nach der Reihenfolge der Liste).
- **Befehl:** `/peon classbuddy preset <Name>`, ohne Namen öffnet er das Fenster. Dazu `preset <Nummer>`, `preset naechstes` und `preset liste`. Damit gehen auch eigene Makros.

### 3.3 Spec-Wechsel über Blizzards Talentfenster

Wechselt man die Talentgruppe nicht über ein Preset, sondern über Blizzards Fenster, sichert der Klassenbuddy zuerst das bisherige Preset und lädt dann das **zuletzt genutzte Preset dieser Talentgruppe** (Ausrüstung und Leisten). So bleibt der Wunsch „beim Wechsel wieder laden“ auch ohne Preset-Knopf erfüllt. Abschaltbar in den Einstellungen (Vorgabe an).

## 4. Ablauf beim Aktivieren

0. **Altes Preset sichern:** Der Stand des bisher aktiven Presets wird noch einmal gespeichert (Leisten und Set), damit auch die letzte Änderung sicher drin ist (5.5). Danach speichert nichts mehr mit, bis der Wechsel fertig ist.
1. **Prüfen:** nicht im Kampf, nicht tot, kein laufender Zauber. Im Kampf merkt sich der Klassenbuddy das Preset, meldet „Preset Kampf 2 nach dem Kampf“ und macht nach dem Kampf weiter (`PLAYER_REGEN_ENABLED`).
2. **Talentgruppe:** Ist eine andere aktiv, `SetActiveSpecGroup`. Der Wechsel ist ein Zauber mit Zauberzeit. Der Klassenbuddy wartet auf `ACTIVE_TALENT_GROUP_CHANGED`. Bricht der Zauber ab (Bewegung, Angriff), meldet er das und hört auf. Nach 15 Sekunden ohne Ergebnis ebenso.
3. **Ausrüstung:** `UseEquipmentSet`, dann warten auf `EQUIPMENT_SWAP_FINISHED`. Fehlen Teile (z. B. in der Bank), meldet er welche und macht trotzdem weiter.
4. **Aktionsleisten:** Feld für Feld vergleichen und nur abweichende Felder neu belegen (5.2). Mauszeiger vorher und nachher leeren.
5. **Melden:** „Klassenbuddy: Preset Kampf 2 aktiv.“ mit Hinweisen, was nicht ging (fehlender Zauber, fehlendes Makro, fehlendes Set).

Beginnt mitten im Ablauf ein Kampf, hört der Klassenbuddy sofort auf und macht nach dem Kampf an derselben Stelle weiter.

## 5. Aktionsleisten im Detail

### 5.1 Was gespeichert wird

Je Feld eine kleine Tabelle mit Art und Kennung. Gespeichert werden die Kennungen, die auch nach Änderungen gültig bleiben:

| Art | Gespeichert | Belegt mit |
|---|---|---|
| Zauber | Zauber-ID und Name | `C_Spell.PickupSpell` |
| Gegenstand | Gegenstands-ID | `C_Item.PickupItem` |
| Makro | **Name** (nicht die Nummer, die verschiebt sich beim Anlegen und Löschen) | `PickupMacro(name)` |
| Ausrüstungsset | Name des Sets | `C_EquipmentSet.PickupEquipmentSet` |
| Reittier, Begleiter, Sonstiges | Art und ID | wenn das Spiel es kann, sonst übersprungen und gemeldet |

### 5.2 Schreiben

- Nur Felder der Leisten, die zu den Presets gehören (3.1). Gemeinsame Leisten bleiben unberührt.
- Ist das Feld schon richtig belegt, passiert nichts. So bleibt der Wechsel schnell und flackert nicht.
- Ist das Feld im Preset leer, wird es geleert.
- Kennt der Charakter einen Zauber nicht (falsche Talentgruppe, noch nicht gelernt), bleibt das Feld leer und der Zauber steht in der Meldung.
- Fehlt ein Makro, bleibt das Feld leer, Meldung mit dem Namen.
- Gegenstände werden auch abgelegt, wenn gerade keiner in der Tasche ist (so macht es das Spiel selbst).

### 5.3 Zauberränge

Forever kennt Ränge. Wird ein Preset gespeichert und lernt der Charakter danach einen höheren Rang, soll das Preset nicht den alten Rang zurücklegen. Vorschlag: Beim Schreiben wird der höchste bekannte Rang desselben Zaubers gelegt, außer der gespeicherte Rang war schon damals bewusst nicht der höchste (gemerkt beim Übernehmen über `IsHighestSpellRank`). So bleiben absichtlich niedrige Ränge erhalten.

Nach der Prüfung (10.1) entfällt das vorerst: Auf den Leisten lag kein niedriger Rang, das Spiel ersetzt Ränge offenbar selbst. Gespeichert und gelegt wird einfach die Zauber-ID. Zeigt sich im Alltag doch ein alter Rang, kommt die Regel zurück.

### 5.4 Leisten anderer Addons

Bartender, Dominos und ähnliche zeigen dieselben Felder an. Die Presets arbeiten mit den Feldern, nicht mit den Knöpfen, und gehen deshalb auch mit diesen Leisten. Eigene Leisten mit eigenen Knöpfen ohne Spielfelder (selten) erreicht der Klassenbuddy nicht.

### 5.5 Laufendes Speichern (Wunsch KarloDerBaer, 18.12.2026)

Das aktive Preset speichert von selbst mit. Was man ändert, ist beim nächsten Laden wieder da. Beispiel: In „Meucheln“ legt man einen Heiltrank auf ein freies Feld. Beim Wechsel zu „Kampf 1“ verschwindet er (dort war das Feld leer), beim Wechsel zurück zu „Meucheln“ ist er wieder da.

| Änderung | Was gespeichert wird |
|---|---|
| **Aktionsleiste** (`ACTIONBAR_SLOT_CHANGED`) | das geänderte Feld im aktiven Preset, nur auf Leisten der Presets |
| **Ausrüstungsset angelegt** (Set im Ausrüstungsmanager gewählt) | dieses Set wird das Set des aktiven Presets |
| **Talente geändert** | nichts nötig: Die Talente speichert das Spiel selbst in der Talentgruppe, das Preset merkt sich nur die Gruppe |
| **Talentgruppe über Blizzard gewechselt** | erst das bisherige Preset sichern, dann das letzte Preset der neuen Gruppe laden (3.3) |

Einzelne Teile der Ausrüstung von Hand zu tauschen ändert am Preset nichts. Der Klassenbuddy ändert nie von selbst ein Set im Ausrüstungsmanager. Wer die neue Ausrüstung im Preset haben will, speichert sie in Blizzards Ausrüstungsmanager im Set (dort ist das ein Klick).

Wichtig, damit das Speichern nichts kaputt macht:
- **Nicht während eines Wechsels:** Solange ein Preset geladen wird (Abschnitt 4), speichert nichts mit. Sonst würde das halb geladene Preset das alte überschreiben. Das gilt ab dem Beginn des Wechselzaubers (63644 oder 63645), auch beim Wechsel über Blizzards Fenster, bis kurz nach `ACTIVE_TALENT_GROUP_CHANGED` (das Spiel ändert dabei rund 310 Mal Felder, 10.1).
- **Fehlende Zauber bleiben erhalten:** Konnte ein Feld beim Laden nicht belegt werden (Zauber unbekannt, Makro fehlt), bleibt es im Preset gespeichert, obwohl es auf der Leiste leer ist. Erst wenn man selbst etwas auf dieses Feld legt, gilt das Neue.
- **Spiel ändert die Leiste selbst:** Ersetzt das Spiel nach dem Lernen einen Rang auf der Leiste, wird das wie eine eigene Änderung gespeichert. Das ist gewollt.
- **Nach dem Einloggen** wartet das Speichern, bis die Leisten geladen sind (erstes `ACTIONBAR_SLOT_CHANGED` nach dem Login nicht zählen, sondern einmal alles vergleichen und dann erst mitschreiben).
- **Ohne aktives Preset** (noch keins angelegt) speichert nichts.

## 6. Grenzen und Sonderfälle

### 6.1 Nur zwei Talentgruppen

Ein Preset wählt eine der zwei Talentgruppen, es verteilt keine Talentpunkte. Mehr als zwei echte Skillungen gehen damit nicht. Ob Forever das Umskillen ohne Lehrer und Kosten erlaubt (die API kennt Ladestände über `C_ClassTalents`), ist offen. Das wäre eine eigene, spätere Stufe (Abschnitt 9).

### 6.2 Nicht im Kampf

Spec-Wechsel, Ausrüstung und Leisten sind im Kampf gesperrt. Siehe Ablauf Schritt 1.

### 6.3 Spec-Wechsel von einem Addon aus

`SetActiveSpecGroup` geht laut Prüfung (10.1) ohne Tastendruck, auch aus einem Zeitgeber. Ein sicherer Knopf ist nicht nötig. Das Aktivieren läuft über Fenster, Panel, Tastenbelegung, Chatbefehl und nach dem Kampf von selbst.

### 6.4 Blizzards eigene Zuordnung von Set und Spec

Hat man im Ausrüstungsmanager ein Set einer Spec zugeordnet, wechselt Blizzard die Ausrüstung beim Spec-Wechsel selbst. Das stört nicht, kann aber ein anderes Set anlegen als das Preset will. Der Klassenbuddy legt danach das Set des Presets an und zeigt im Fenster einen Hinweis, wenn eine solche Zuordnung besteht.

### 6.5 Ohne Duelspec

Ist die zweite Talentgruppe nicht freigeschaltet, gehen Presets trotzdem: dann nur mit Ausrüstung und Leisten, z. B. für „Solo“ und „Gruppe“.

## 7. Daten

Presets gehören zum Charakter. Dafür bekommt der Klassenbuddy zum ersten Mal Daten je Charakter: `PeonClassBuddyCharDB` (`charDB` bei `Peon:NewModule`, neu in der TOC als `SavedVariablesPerCharacter`).

```lua
PeonClassBuddyCharDB = {
    presets = {                       -- Reihenfolge der Liste
        {
            name  = "Kampf 1",
            group = 1,                -- Talentgruppe 1 = Primär, 2 = Sekundär
            set   = "Kampf",          -- Name des Ausrüstungssets oder nil
            slots = {                 -- nur belegte Felder der Leisten der Presets
                [1] = { t = "spell", id = 1752, name = "Finsterer Stoß", top = true },
                [13] = { t = "macro", name = "PeonGift" },
                [24] = { t = "item", id = 5512 },
            },
            saved = 1797600000,       -- Zeit der letzten Speicherung
        },
    },
    shared    = { [6] = true },       -- gemeinsame Leisten, von keinem Preset verwaltet (3.1)
    active    = "Kampf 1",            -- zuletzt aktiviertes Preset, speichert laufend mit (5.5)
    lastByGroup = { [1] = "Kampf 1", [2] = "Meucheln" },  -- für 3.3
}
```

Kontoweite Einstellungen in `PeonClassBuddyDB` (flach wie bisher, Namen mit `preset` vorne):

| Einstellung | Vorgabe | Bedeutung |
|---|---|---|
| `presetOn` | an | Hauptschalter für Presets |
| `presetFollow` | an | bei Spec-Wechsel über Blizzard das zuletzt genutzte Preset laden (3.3) |
| `presetMsg` | an | Meldung im Chat nach dem Wechsel |

Optionsseite: die drei Einstellungen unter Allgemein, für alle Klassen sichtbar, dazu ein Knopf „Presets öffnen“.

## 8. Tests

Reine Logik in `tests\test_classbuddy_presets.lua` mit nachgebauten Leisten, Zaubern und Makros:

- Übernehmen: alle Arten von Feldern, leere Felder werden nicht gespeichert, Makros mit Namen.
- Schreiben: nur abweichende Felder, gemeinsame Leisten bleiben unberührt, leere Felder werden geleert, unbekannter Zauber und fehlendes Makro bleiben leer und landen in der Meldung, höchster Rang nach 5.3.
- Laufendes Speichern: Änderung auf einer Leiste der Presets landet im aktiven Preset, auf gemeinsamen Leisten nicht. Während eines Wechsels und direkt nach dem Login wird nichts gespeichert. Fehlende Zauber bleiben im Preset, bis man das Feld selbst belegt. Gewähltes Set wird Set des aktiven Presets.
- Beispiel Heiltrank aus 5.5 als ganzer Ablauf: Meucheln, Trank ablegen, Kampf 1 (Feld leer), Meucheln (Trank wieder da).
- Ablauf: Reihenfolge Talentgruppe, Ausrüstung, Leisten. Warten auf die Ereignisse, Abbruch bei abgebrochenem Zauber und nach 15 Sekunden, Pause im Kampf und Weitermachen danach.
- Spec-Wechsel über Blizzard lädt das richtige Preset, bei `presetFollow` aus nichts.
- Umbenennen und Löschen halten `active` und `lastByGroup` stimmig.

## 9. Ideen für später (nur Vorschläge, nichts beschlossen)

- Talente je Preset, falls Forever freies Umskillen erlaubt (6.1).
- Makros mitspeichern (Text und Symbol) und fehlende beim Aktivieren neu anlegen.
- Tastenbelegungen je Preset.
- Presets zwischen Charakteren derselben Klasse kopieren.

## 10. Vorher im Spiel prüfen

Ein kleiner Prüfbefehl `/peon classbuddy presetpruefen` (wie damals bei den Seelensplittern) klärt:

1. Geht `SetActiveSpecGroup` aus dem Chatbefehl, oder braucht es einen Klick (6.3)?
2. Haben die zwei Talentgruppen heute schon getrennte Leisten?
3. Welche Felder nutzt Forever wirklich (Anzahl, Haltungsleiste des Schurken)?
4. Legt `PlaceAction` mit einer alten Zauber-ID den alten Rang oder den höchsten (5.3)?

### 10.1 Ergebnis der Prüfung (18.12.2026, Build 1.60.1 71542, Schurke mit Duelspec)

1. **Spec-Wechsel geht auch ohne Tastendruck.** `SetActiveSpecGroup` lief direkt aus dem Befehl und ebenso eine halbe Sekunde später aus einem Zeitgeber, ohne Sperre. Das Spiel startet einen Zauber von 5 Sekunden (63645 für Primär, 63644 für Sekundär), danach kommt `ACTIVE_TALENT_GROUP_CHANGED`, im selben Augenblick `UNIT_SPELLCAST_SUCCEEDED`. Folge: Kein sicherer Knopf nötig, Presets gehen auch über den Chatbefehl, eigene Makros und nach dem Kampf von selbst (6.3).
2. **Leisten nach dem Wechsel fast gleich.** In beide Richtungen waren nur zwei Felder anders (59 und 76). Ob das Spiel getrennte Leisten führt, die bei KarloDerBaer fast gleich belegt sind, oder gemeinsame Leisten, aus denen es Talentzauber tauscht, lässt sich daraus nicht sicher sagen. Für die Presets ist es egal, weil sie die Leisten selbst schreiben.
3. **Das Spiel feuert beim Wechsel rund 310 Mal `ACTIONBAR_SLOT_CHANGED`.** Das laufende Speichern (5.5) muss deshalb schon ab dem Beginn des Wechselzaubers (63644 oder 63645) ruhen, nicht erst ab `ACTIVE_TALENT_GROUP_CHANGED`, und auch beim Wechsel über Blizzards Fenster. Danach zählen nur Felder, deren Inhalt sich wirklich geändert hat.
4. **Felder:** Hauptleiste 1 bis 12, Leisten 25 bis 72 sichtbar, Haltungsleiste in Verstohlenheit 73 bis 84 belegt, Leisten 5 bis 7 (145 bis 180) ausgeblendet. Unerwartet belegt sind auch Felder ab 181 (fünf Stück bis 200, geprüft wurde nur bis 200). Woher sie kommen, ist offen. Bis das geklärt ist, fassen die Presets nur Felder bis 180 an.
5. **Ränge:** Kein Zauber auf den Leisten lag in einem niedrigen Rang, und der Rangtest hat kein Ergebnis gespeichert. Vermutlich führt das Zauberbuch keine niedrigen Ränge. Das Spiel ersetzt Ränge auf den Leisten offenbar selbst. Die Sonderregel in 5.3 entfällt vorerst, gespeichert und gelegt wird einfach die Zauber-ID.
6. **Ausrüstung:** Keins der vier Sets ist bei Blizzard einer Spec zugeordnet, beim Wechsel hat sich keine Ausrüstung geändert.

## 11. Reihenfolge

1. Konzept abstimmen (dieses Dokument).
2. Prüfbefehl, Ergebnis mit KarloDerBaer ansehen, Konzept anpassen.
3. Leisten übernehmen und schreiben, Fenster, Befehl (ohne Spec-Wechsel).
4. Talentgruppe und Ausrüstung, Ablauf mit Warten und Kampfpause.
5. Panel, Tastenbelegungen, Folgen von Blizzards Spec-Wechsel (3.3).

## 12. Fragen an KarloDerBaer

1. Passt der Name „Presets“? **Ja** (KarloDerBaer, 18.12.2026).
2. Soll ein Spec-Wechsel über Blizzards Fenster das letzte Preset der Gruppe laden (3.3)? **Ja** (18.12.2026).
3. Leere Felder leeren (3.1), also Leisten genau wie gespeichert? **Ja**, dazu laufendes Speichern des aktiven Presets (5.5) und gemeinsame Leisten, die kein Preset anfasst (3.1) (18.12.2026).
4. Reichen fünf Tastenbelegungen für einzelne Presets? **Ja** (18.12.2026).
5. Gemeinsame Leisten für alle Presets eines Charakters gleich, nicht je Preset einstellbar (Vorschlag Claude, 3.1)? **Ja** (18.12.2026).
6. Ausrüstung: Preset übernimmt nur ein im Ausrüstungsmanager gewähltes Set, einzelne getauschte Teile ändern nichts und der Klassenbuddy ändert nie selbst ein Set (Vorschlag Claude, 5.5)? **Ja** (18.12.2026).
