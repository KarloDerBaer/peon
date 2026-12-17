# Peon_Warhorn: Konzept Sprachen beim Flüstern

Stand: 17.12.2026, Entwurf von Claude. **KarloDerBaer hat Variante A gewählt** (17.12.2026), die Fragen 2 bis 5 in Abschnitt 7 sind noch offen. Grundlage ist Warhorn 0.6.4.

Wunsch von KarloDerBaer: Flüstertexte auch auf Englisch, weitere Sprachen einstellbar. Klassennamen und Aktivitäten (Dungeons, Raids) sollen in der jeweiligen Sprache erscheinen und anpassbar sein. Deutsch und Englisch sind schon vorbereitet. Beim Schnell-Flüstern wählt man Deutsch oder Englisch.

## 1. Ist-Stand (Warhorn 0.6.4)

- **Vorlagen** (`Whisper.lua`): `PeonWarhornDB.whisper.templates = { { name, text } }`, dazu `groupTpl` und `playerTpl` (Standardvorlage für Gruppen und für Mitspieler). Je Vorlage gibt es genau einen Text. Die mitgelieferten Vorlagen kommen aus `Locales.lua` in der Sprache des Spiels.
- **Platzhalter**: `{name}`, `{rolle}`, `{suchrolle}`, `{klasse}`, `{stufe}`, `{aktivitaet}`, jeweils auch mit englischem Namen (`{role}`, `{searchrole}`, `{class}`, `{level}`, `{activity}`). Dazu eigene Platzhalter `whisper.vars = { { name, text } }` mit einem Text.
- **Rollenwörter** (`Placeholders.lua`): `whisper.roleWords = { tank, healer, dps }`, leer heißt Wort des Spiels (bei Schaden „DD“).
- **Klassennamen**: `ns.Window.ClassName` liest `LOCALIZED_CLASS_NAMES_MALE`, also immer Sprache des Spiels und immer männliche Form (auf Deutsch heißt eine Kriegerin damit „Krieger“).
- **Aktivitäten**: `Search.ActivityName(id)` liest den Namen über `C_LFGList.GetActivityInfoTable` und `LFGUtil_GetActivityInfoName`, ebenfalls nur in Sprache des Spiels. Mehrere Aktivitäten werden mit `L.LIST_AND` („ und “) und `L.LIST_MORE` („%d weitere“) verbunden.
- **Schnell-Flüstern**: Untermenü „Schnell anflüstern“ im Rechtsklick (alle Vorlagen, bei `{suchrolle}` eine Ebene mit den Rollen) und Shift+Doppelklick (Standardvorlage sofort senden). Beide wissen nichts von Sprachen.
- **Einstellungen**: Alles zum Flüstern steht auf Warhorns eigener Seite Einstellungen (Vorlagen bearbeiten, Standardvorlagen, Knopf „Platzhalter“ für das gleichnamige Fenster). Die Optionsseite im Spielmenü zeigt nur den Hauptschalter.

Was fehlt: Ein Text je Sprache, Namen von Klassen, Rollen und Aktivitäten in einer anderen Sprache als der des Spiels und eine Wahl der Sprache beim Flüstern.

## 2. Was das Spiel liefert und was nicht

| Wert | Sprache des Spiels | Andere Sprache |
|---|---|---|
| Klassen | `LOCALIZED_CLASS_NAMES_MALE` und `_FEMALE` | nicht vom Spiel, wird mitgeliefert (nur zehn Namen, je Sprache fest) |
| Rollen | Blizzards Wörter (Tank, Heiler, Schaden) | mitgeliefert (Tank, Healer, DPS) |
| Aktivitäten | Name über die ID | nicht vom Spiel, wird mitgeliefert, Grundlage ist die ID der Aktivität |
| Kategorien | `GetLfgCategoryInfo` | im Text nicht nötig |
| Füllwörter („ und “, „%d weitere“) | `Locales.lua` | mitgeliefert |
| Vorlagen | `Locales.lua` | mitgeliefert für Deutsch und Englisch, je Sprache unabhängig von der Sprache des Spiels |

Ein Addon kann nur die Texte der Sprache lesen, in der das Spiel läuft. Englische Namen auf einem deutschen Spiel muss Warhorn also selbst mitbringen. Für Klassen, Rollen und Füllwörter ist das wenig und fest. Für Aktivitäten braucht es eine Liste aller IDs, die WoW Forever kennt. Diese Liste gibt es noch nicht (die Prüfung von 0.1.0 hat keine Namen gespeichert). Darum beginnt der Bau mit einem Befehl, der sie einmal sammelt (Abschnitt 8, S0).

Aktivitäten, die nach einem Patch neu dazukommen, haben in einer fremden Sprache zuerst keinen Namen. Dann nimmt Warhorn den Namen des Spiels und zeigt die Lücke im Fenster „Sprachen“, wo man sie selbst füllen kann.

## 3. Varianten für die Bedienung

### Variante A: Sprache beim Flüstern wählen (Menü und Fenster)

- **Rechtsklick:** Für jede eingeschaltete Sprache ein eigener Eintrag „Schnell anflüstern (Deutsch)“, „Schnell anflüstern (English)“. Darunter wie heute die Vorlagen, bei `{suchrolle}` die Rollen in der gewählten Sprache. Das Menü wird nicht tiefer als heute.
- **Shift+Doppelklick:** Standardvorlage in der Standardsprache. Alt+Shift+Doppelklick nimmt die zweite Sprache.
- **Flüsterfenster:** Neben der Vorlage eine Auswahl „Sprache“. Wechselt man sie, setzt Warhorn den Text der Vorlage in dieser Sprache neu ein.
- Vorteil: Man entscheidet bei jedem Spieler, ohne vorher etwas umzustellen. Nachteil: Ein Eintrag mehr im Rechtsklick je Sprache.

```
Rechtsklick auf einen Eintrag
  Anflüstern
  Schnell anflüstern (Deutsch)  >  Gruppe anfragen
                                   Mitspieler einladen  >  Tank / Heiler / DD
  Schnell anflüstern (English)  >  Ask a group
                                   Invite a player      >  Tank / Healer / DPS
  Einladen
```

### Variante B: Sprache je Empfänger merken

- Wie A, zusätzlich merkt sich Warhorn, in welcher Sprache man einen Spieler zuletzt angeflüstert hat (bei den gemerkten Anfragen in `contacts`, dieselbe Haltezeit wie heute).
- Shift+Doppelklick und das Flüsterfenster nehmen bei bekannten Spielern deren Sprache, sonst die Standardsprache.
- In den Listen zeigt ein kleines Kürzel (DE, EN) vor dem Namen, welche Sprache gemerkt ist.
- Vorteil: Antwortet jemand auf Englisch und man flüstert ihn erneut an, stimmt die Sprache von selbst. Nachteil: Mehr Daten je Kontakt, und Warhorn kann die Sprache eines Fremden nicht erkennen (weder Gruppensuche noch Wer-Liste nennen sie). Beim ersten Kontakt hilft B also nicht.

### Variante C: Eine Sprache für alles, schnell umschaltbar

- Ein Schalter „DE | EN“ oben in Warhorns Kopfzeile. Alle Flüstertexte (Fenster, Rechtsklick, Shift+Doppelklick) nehmen die eingestellte Sprache.
- Vorteil: Am einfachsten, das Menü bleibt wie heute. Nachteil: In einer gemischten Liste muss man vor jedem Spieler umschalten und vergisst es leicht.

## 4. Datenmodell

Alles bleibt in `PeonWarhornDB.whisper` (Konto). Sprachen haben ein kurzes Kürzel: `de`, `en`, eigene Sprachen zum Beispiel `fr`.

```lua
whisper = {
    langs = { "de", "en" },          -- eingeschaltete Sprachen in dieser Reihenfolge
    langNames = { fr = "Français" }, -- Anzeigename nur für eigene Sprachen
    lang = "de",                     -- Standardsprache (Shift+Doppelklick, Fenster)
    templates = {
        { name = "Gruppe anfragen", texts = { de = "Hallo {name}, ...", en = "Hi {name}, ..." } },
    },
    groupTpl = 1, playerTpl = 2,     -- unverändert, eine Vorlage hat alle Sprachen
    vars = { { name = "gilde", texts = { de = "...", en = "..." } } },
    words = {                        -- nur eigene Abweichungen, sonst gilt das Mitgelieferte
        de = { roles = { dps = "DD" } },
        en = { classes = { DEATHKNIGHT = "DK" }, acts = { [ID] = "WC" }, listAnd = " and " },
    },
}
```

Neu ist die Datei `Languages.lua` mit den mitgelieferten Werten je Sprache, unabhängig von der Sprache des Spiels:

```lua
ns.Lang.BUILTIN = {
    de = { name = "Deutsch", classes = { WARRIOR = "Krieger", ... }, classesF = { WARRIOR = "Kriegerin", ... },
           roles = { tank = "Tank", healer = "Heiler", dps = "DD" }, listAnd = " und ", listMore = "%d weitere",
           templates = { ... } },
    en = { name = "English", classes = { WARRIOR = "Warrior", ... },
           roles = { tank = "Tank", healer = "Healer", dps = "DPS" }, listAnd = " and ", listMore = "%d more",
           templates = { ... }, acts = { [ID] = "Wailing Caverns", ... } },
}
```

**Welcher Wert gilt** (je Sprache, in dieser Reihenfolge):

1. eigener Eintrag in `words[lang]`
2. ist `lang` die Sprache des Spiels: Name aus dem Spiel (Klassen passend zum Geschlecht des eigenen Charakters, Aktivitäten über die ID)
3. mitgeliefert in `ns.Lang.BUILTIN[lang]`
4. Englisch (für eigene Sprachen wie Französisch, bis man sie füllt)
5. Name des Spiels

**Texte:** Fehlt einer Vorlage der Text in einer Sprache, ist sie dort grau und zeigt als Tooltip „Kein Text auf English“. Warhorn übersetzt nie von selbst.

**Platzhalter:** Die Namen bleiben wie heute (`{klasse}` und `{class}` meinen dasselbe). Neu ist nur, dass `Whisper.Fill(text, ctx, lang)` die Werte in der gewählten Sprache einsetzt: `{klasse}`, `{rolle}`, `{suchrolle}`, `{aktivitaet}` (mit „ und “ oder „ and “) und eigene Platzhalter. `{name}` und `{stufe}` hängen nicht von der Sprache ab.

**Übernahme alter Einstellungen** (einmal beim Laden, gespeicherte Namen bleiben):

- `text` jeder Vorlage wird zu `texts[Sprache des Spiels]`. Stimmt der Text mit einer mitgelieferten Vorlage überein, bekommt die Vorlage auch den mitgelieferten Text der anderen Sprache.
- `roleWords` wird zu `words[Sprache des Spiels].roles`.
- `text` eigener Platzhalter wird zu `texts[Sprache des Spiels]`.
- `langs` beginnt mit der Sprache des Spiels, dann Englisch (auf einem englischen Spiel: Englisch, Deutsch).

Grenzen: höchstens fünf Sprachen. Sprachen mit anderen Schriftzeichen (etwa Russisch oder Chinesisch) sind nicht vorgesehen, weil Eingabefelder und Schrift des Spiels sie nicht sicher anzeigen.

## 5. Einstellungen

Nach dem Leitfaden (`docs/konzepte/Peon_Einstellungen_Leitfaden.md`, Regel 5) bleibt alles, was im Fenster einstellbar ist, im Fenster. Die Optionsseite im Spielmenü ändert sich nicht.

**Warhorns Seite Einstellungen, Abschnitt Flüstervorlagen:**

- Neben der Auswahl der Vorlage eine Auswahl **Sprache**. Name der Vorlage gilt für alle Sprachen, das Textfeld zeigt den Text der gewählten Sprache.
- Neuer Knopf **Sprachen** neben „Platzhalter“, er öffnet das Fenster „Sprachen“.

**Fenster „Platzhalter“:** Oben eine Auswahl **Sprache**. Rollenwörter und Texte eigener Platzhalter gelten für die gewählte Sprache. Name eines eigenen Platzhalters gilt für alle Sprachen.

**Neues Fenster „Sprachen“** (gleicher Aufbau wie „Platzhalter“, Reiter oben):

| Reiter | Inhalt |
|---|---|
| Sprachen | Liste der Sprachen mit Haken (eingeschaltet), Reihenfolge, Standardsprache, Knöpfe „Neue Sprache“ (Kürzel und Name) und „Löschen“ (nur eigene Sprachen, Deutsch und Englisch lassen sich nur ausschalten) |
| Klassen | Sprache wählen, dann zehn Zeilen: Klasse in Sprache des Spiels, daneben Feld mit dem Namen in der gewählten Sprache (leer zeigt den mitgelieferten Namen grau) |
| Aktivitäten | Sprache wählen, Kategorie wählen, dann je Aktivität: Name des Spiels, Feld mit dem Namen in der gewählten Sprache. Haken „Nur fehlende“ zeigt die Lücken |

Jedes Feld hat einen Tooltip in einem Satz. Ein Feld leeren stellt den mitgelieferten Wert wieder her. „Standardwerte“ auf der Seite Einstellungen setzt wie heute alles zum Flüstern zurück, auch die Sprachen.

## 6. Empfehlung

**Variante A**, ohne B und C.

- A deckt den Wunsch direkt ab: Beim Schnell-Flüstern wählt man Deutsch oder Englisch, ohne etwas umzustellen.
- B hilft erst beim zweiten Kontakt und braucht mehr Daten. Es lässt sich später auf A setzen, falls sich zeigt, dass man dieselben Leute oft anflüstert.
- C ist schnell gebaut, führt in gemischten Listen aber leicht zu Nachrichten in der falschen Sprache.

Die Wahl der Sprache im Flüsterfenster gehört bei jeder Variante dazu.

## 7. Fragen an KarloDerBaer

1. Welche Variante: A (empfohlen), B oder C? **Antwort: A** (17.12.2026).
2. Shift+Doppelklick in der zweiten Sprache mit Alt+Shift+Doppelklick, oder reicht dafür das Menü?
3. Sollen auf Englisch gängige Kürzel als Name der Aktivität voreingestellt sein (etwa „WC“ statt „Wailing Caverns“), oder die vollen Namen?
4. Soll `{klasse}` auf Deutsch die weibliche Form nehmen, wenn der eigene Charakter weiblich ist (Kriegerin statt Krieger)? Das Spiel liefert beide Formen.
5. Eigene Sprachen (über Deutsch und Englisch hinaus) gleich mit bauen oder erst, wenn jemand eine braucht?

## 8. Bauabschnitte

- **S0: Aktivitäten sammeln.** Befehl `/warhorn aktivitaeten` schreibt alle Kategorien und Aktivitäten mit ID, vollem und kurzem Namen in `PeonWarhornDB.acts` (nur auf Befehl, wie `/peon warhorn pruefen`). KarloDerBaer führt ihn einmal aus, danach entsteht daraus die englische Liste in `Languages.lua`.
- **S1: Sprachen im Kern von Warhorn.** `Languages.lua` mit Deutsch und Englisch (Klassen, Rollen, Füllwörter, Vorlagen, Aktivitäten aus S0), Datenmodell und Übernahme aus Abschnitt 4, `Whisper.Fill` mit Sprache, Text je Sprache im Vorlagen-Editor und im Fenster „Platzhalter“. Tests für Übernahme, Reihenfolge der Werte und Platzhalter je Sprache.
- **S2: Bedienung nach Variante A.** ein Eintrag „Schnell anflüstern“ je Sprache in allen Rechtsklick-Menüs (Gruppen, Mitspieler, Wer-Liste), Sprache im Flüsterfenster, Standardsprache, gegebenenfalls Alt+Shift+Doppelklick.
- **S3: Fenster „Sprachen“** mit den Reitern Sprachen, Klassen und Aktivitäten, eigene Sprachen nach Antwort auf Frage 5.

S1 und S2 können zusammen in eine Version, S3 danach. Ohne S3 sind Deutsch und Englisch voll nutzbar, nur die Namen lassen sich noch nicht ändern.
