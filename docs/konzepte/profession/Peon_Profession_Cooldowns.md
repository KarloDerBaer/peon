# Peon_Profession: Abklingzeiten von Rezepten (Entwurf)

Stand: freigegeben von KarloDerBaer am 17.12.2026 mit den Entscheidungen in Abschnitt 10. Bauabschnitte 1 bis 5 ab Profession 0.12.0 und Broker 0.190.0, die Prüfung mit `/prof pruefen` im Spiel steht aus. Abschnitt 8.2 (Manager) ist vorgemerkt. Wunsch von KarloDerBaer aus der Obsidian-Canvas. Betrifft Peon_Profession, als Nutzer Peon_Broker (`Peon_Broker_Nach_Rezept_2.md`, Abschnitt 8), später vielleicht den Peon Manager.

Im deutschen Client heißt ein Cooldown **Abklingzeit**. Peon nutzt das Wort des Clients (Entscheidung von KarloDerBaer, 17.12.2026).

## 1. Ziel

- Profession kennt alle Rezepte mit Abklingzeit, auf allen eigenen Charakteren.
- Eine Übersicht zeigt je Charakter, wann jedes dieser Rezepte wieder bereit ist, auch für Twinks.
- Wird ein Rezept wieder bereit, meldet Profession es, auch wenn man gerade einen anderen Charakter spielt.
- Broker plant damit, wie viel man bis zu einem Zeitpunkt selbst herstellen kann. Den Rest kauft man.
- Später: Meldung über den Peon Manager, wenn das Spiel nicht läuft.

## 2. So ist es heute

- Profession liest beim Öffnen des Berufsfensters alle erlernten Rezepte (`Measure.ReadAll` über `C_TradeSkillUI.GetAllRecipeIDs`, `GetRecipeInfo`, `GetRecipeSchematic`) und merkt sie je Charakter (`known`) und für alle Charaktere im Codex (`recipes[Beruf][Rezept].by`).
- Herstellen meldet das Spiel mit `UNIT_SPELLCAST_SUCCEEDED`. Die Rezeptnummer ist zugleich die Nummer des Zaubers. Profession (`Measure.OnCast`) und Broker (`Orders.OnCraft`) hören schon mit.
- Abklingzeiten liest kein Modul. Es gibt keine Meldung und keine Übersicht.

## 3. Was das Spiel bietet (zu prüfen)

Forever hat bei Berufen nur die modernen Funktionen (`Peon_Ueberblick.md`). Aus Retail kommen in Frage:

| Funktion | Liefert | Wann |
|---|---|---|
| `C_TradeSkillUI.GetRecipeCooldown(recipeID)` | Restzeit in Sekunden, ob sie zum Tageswechsel endet, Ladungen, höchste Ladungen | wohl nur bei offenem Berufsfenster |
| `C_Spell.GetSpellCooldown(spellID)` oder `GetSpellCooldown` | Beginn und Dauer, gemessen in `GetTime()` | jederzeit für eigene Zauber |
| `GetSpellBaseCooldown(spellID)` | volle Dauer in Millisekunden | jederzeit |
| Tooltip des Rezepts | Zeile wie „Abklingzeit: 1 Std.“ | Rückfall, wenn nichts anderes geht |

Bauabschnitt 1 prüft, was davon in Forever wirklich geht (`/prof pruefen`, neuer Teil „Abklingzeit“). Erst danach steht fest, welcher Weg der Hauptweg ist.

Wichtig: Beginn und Dauer aus `GetSpellCooldown` zählen ab dem Start des Rechners. Profession rechnet sie beim Lesen in eine echte Uhrzeit um (`time()` plus Restzeit). Nur diese wird gespeichert, damit sie auf jedem Charakter und nach einem Neustart gilt.

## 4. Wo Profession Abklingzeiten erkennt

1. **Berufsfenster offen** (`Measure.ReadAll`): Für jedes erlernte Rezept einmal `GetRecipeCooldown`. Hat es eine Abklingzeit, merkt Profession das Rezept als „mit Abklingzeit“ und die Zeit, zu der es wieder bereit ist.
2. **Nach dem Herstellen** (`UNIT_SPELLCAST_SUCCEEDED`): Ist das Rezept als „mit Abklingzeit“ bekannt, liest Profession kurz danach die Abklingzeit dieses und aller anderen Rezepte mit Abklingzeit des Charakters. So fallen geteilte Abklingzeiten von selbst richtig aus (zum Beispiel, wenn alle Transmutationen eine gemeinsame haben).
3. **Beim Einloggen und nach `/reload`**: Für alle bekannten Rezepte mit Abklingzeit dieses Charakters einmal `GetSpellCooldown`, falls das ohne Berufsfenster geht.
4. **Dauer**: beim ersten Fund aus `GetSpellBaseCooldown`, sonst aus der Dauer direkt nach dem Herstellen. Einmal je Rezept für alle Charaktere gespeichert.

Rezepte, deren Abklingzeit zum Tageswechsel endet, bekommen ein Merkmal. Ihre nächste Bereitschaft ist der nächste Tageswechsel, nicht „jetzt plus Dauer“.

## 5. Wo Profession sie speichert

In `PeonProfessionDB` (für das ganze Konto), damit jeder Charakter alle sieht:

```
cdRecipes[recipeID] = { dur = Sekunden, day = true (Tageswechsel), prof = Beruf, out = Ergebnis, name }
cds[Charakter][recipeID] = { ready = Uhrzeit (time()), seen = wann gelesen }
cdWarn[Charakter .. "/" .. recipeID] = false            -- Glocke aus (Vorgabe an)
```

- `Charakter` ist derselbe Schlüssel wie im Codex (`Codex.Me()`), damit Broker beides zusammenbringt.
- `ready` fehlt oder liegt in der Vergangenheit: bereit.
- Kein Eintrag für einen Twink, der das Rezept kann (`recipes[…].by`): unbekannt, bis er sich einloggt. Die Übersicht zeigt dann „unbekannt“.
- `/prof vergessen` nimmt auch die Abklingzeiten des Charakters heraus.
- Größe: wenige Rezepte je Charakter, ohne Bedeutung für die Grenze der SavedVariables.

Varianten für den Ort:

- **A: Nur in Profession (Empfehlung).** Profession liest den Beruf, also gehören die Daten dorthin. Broker fragt über die Schnittstelle.
- **B: Zusätzlich in Broker gespiegelt.** Broker könnte ohne Profession rechnen. Doppelte Daten, kein echter Nutzen, weil Broker auch die Rezepte nur aus Profession kennt.

## 6. Schnittstelle für Broker

Nur neue Funktionen im Modul Profession, die Kern-API bleibt unberührt.

```
mod:Cooldown(recipeID)
  -> nil, wenn das Rezept keine Abklingzeit hat
  -> { dur = Sekunden, day = true/nil,
       chars = { { who = Schlüssel, name = Name ohne Regelsatz, ready = Uhrzeit oder 0, known = true/false } } }

mod:CraftsUntil(recipeID, bis)
  -> wie oft alle eigenen Charaktere das Rezept bis zur Uhrzeit bis herstellen können (nil = ohne Grenze),
     dazu die Liste je Charakter und die nächste Bereitschaft
```

`mod:RecipeFor` (heute für Broker) bekommt zusätzlich `cd` (Dauer oder nil), `profName` (Name des Berufs) und `names` (Namen ohne Regelsatz). Bestehende Felder bleiben gleich.

Rechnung in `CraftsUntil` je Charakter:

- Bereit um `ready` (jetzt, wenn schon vorbei oder unbekannt).
- Liegt `ready` nach `bis`: 0.
- Sonst 1 plus die Zahl voller Dauern zwischen `ready` und `bis`. Bei Tageswechsel 1 plus die Zahl der Tageswechsel dazwischen.

Unbekannte Twinks zählen als bereit, Broker zeigt das grau („vermutlich bereit“).

## 7. Übersicht

### 7.1 Varianten

**Variante A: Neuer Reiter „Abklingzeiten“ im Profession-Fenster (Empfehlung)**

```
Abklingzeiten                                           [x] Nur mit Abklingzeit bereit zeigen
Charakter    Beruf     Rezept                      Bereit           Glocke
<Charakter>  Alchemie  Transmutieren: Echtsilber   in 38 Min.       🔔
<Twink>      Alchemie  Transmutieren: Echtsilber   bereit           🔔
<Twink>      Schneider Mondstoff                   morgen 09:15     🔕
<Twink 2>    Alchemie  Transmutieren: Arkanit      unbekannt        🔔
```

- Sortiert nach „Bereit“, bereite oben und grün.
- Klick auf die Glocke schaltet die Meldung je Charakter und Rezept.
- Rechtsklick auf ein Rezept: „Auf die Einkaufsliste“ wie im Codex.

**Variante B: Spalte im Codex**

Der Codex zeigt hinter jedem Rezept mit Abklingzeit, wann es bei wem wieder bereit ist.
Vorteil: kein neuer Reiter. Nachteil: Die Zeiten stehen zwischen allen anderen Rezepten, eine schnelle Übersicht fehlt.

**Variante C: Nur im Tooltip des Minimap-Knopfs**

Kurze Liste beim Überfahren. Gut als Ergänzung, als einzige Stelle zu versteckt.

Empfehlung: A, dazu C als Ergänzung (wenn Profession einen Knopf im Kern-Launcher hat).

### 7.2 Im Berufsfenster

In der Leiste am Berufsfenster beim gewählten Rezept mit Abklingzeit eine Zeile: „Abklingzeit: bereit“ oder „wieder bereit um 15:40, bei <Twink> bereit“.

## 8. Meldung, wenn ein Rezept wieder bereit ist

### 8.1 Im Spiel

Profession prüft jede halbe Minute alle gespeicherten Zeiten (eine kleine Schleife, keine Abfrage ans Spiel). Wird ein Rezept bereit und ist die Glocke an:

- Chatzeile: „Transmutieren: Echtsilber ist wieder bereit (<Twink>, Alchemie).“
- Ton wie bei den Meldungen von Profession (`Measure.Alert`, Ton aus den Einstellungen).
- Varianten für mehr: **A** kurz in der Bildschirmmitte wie eine Schlachtzugwarnung (Empfehlung, abschaltbar), **B** nur Chat und Ton.

Weil die Zeiten für das ganze Konto gespeichert sind, kommt die Meldung auch für Twinks, egal welcher Charakter gerade spielt. Beim Einloggen fasst Profession alles zusammen, was in der Zwischenzeit bereit wurde („2 Rezepte sind wieder bereit, Details unter Abklingzeiten“), statt jede Meldung einzeln.

Einstellungen (Seite von Profession, Allgemein): Meldung an oder aus (Vorgabe an), auch für Twinks (Vorgabe an), Bildschirmmitte (Vorgabe aus, Entscheidung 17.12.2026).

### 8.2 Später: Peon Manager

Der Manager liest schon SavedVariables des Spiels (zum Beispiel `Peon_Bridge.lua`). Er könnte `cds` aus `Peon_Profession.lua` lesen und eine Windows-Meldung zeigen, wenn ein Rezept bereit wird, auch wenn das Spiel nicht läuft. Erst wenn die Meldung im Spiel gut läuft. Eigener Schritt im Manager, ohne Änderung im Addon, weil die Zeiten schon echte Uhrzeiten sind.

## 9. Bauabschnitte

1. **Prüfen** (Profession): `/prof pruefen` zeigt, welche Funktionen aus Abschnitt 3 es gibt und was sie für ein Rezept mit Abklingzeit liefern. KarloDerBaer startet die Prüfung einmal mit offenem Alchemie-Fenster. Danach steht der Hauptweg fest.
2. **Erkennen, speichern, Schnittstelle** (Profession): Abschnitt 4 bis 6. Mit Tests für Umrechnung, Tageswechsel, geteilte Abklingzeit und `CraftsUntil`.
3. **Übersicht** (Profession): Reiter Abklingzeiten, Zeile im Berufsfenster.
4. **Meldung** (Profession): Abschnitt 8.1.
5. **Broker nutzt es**: Bauabschnitt 5 im Konzept Nach Rezept 2.
6. **Später Manager**: Abschnitt 8.2.

## 10. Entscheidungen von KarloDerBaer (17.12.2026)

Gelten vor den Varianten oben, wo sie sich widersprechen.

1. **Übersicht:** eigener Reiter „Abklingzeiten“ im Profession-Fenster (Abschnitt 7.1, Variante A).
2. **Meldung:** einstellbar. Vorgabe Chat und Ton, die Bildschirmmitte lässt sich dazuschalten (Abschnitt 8.1).
3. **Meldung für Twinks:** ab Werk an.
4. **Peon Manager:** vorgemerkt für später (Abschnitt 8.2), erst wenn die Meldung im Spiel gut läuft.
5. Broker zählt die Abklingzeit der Twinks nur mit, wenn beim Rezept der Haken **Twinks berücksichtigen** gesetzt ist. Der Tooltip zeigt sie immer (Konzept Nach Rezept 2, Abschnitt 10). `mod:Cooldown` liefert darum immer alle Charaktere, Broker wählt aus.
