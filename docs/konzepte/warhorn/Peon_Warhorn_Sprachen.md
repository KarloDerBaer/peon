# Peon_Warhorn: Konzept Sprachen beim Flüstern

Stand: 17.12.2026, Entwurf von Claude, **abgestimmt mit KarloDerBaer** (Antworten in Abschnitt 7): Variante A, Aktivitäten ausgeschrieben und als Kürzel, alle Platzhalter je Sprache einstellbar in einem eigenen Fenster, Klassen in männlicher und weiblicher Form, eigene Sprachen gleich mit. Grundlage ist Warhorn 0.6.4.

Wunsch von KarloDerBaer: Flüstertexte auch auf Englisch, weitere Sprachen einstellbar. Klassennamen und Aktivitäten (Dungeons, Raids) sollen in der jeweiligen Sprache erscheinen und anpassbar sein. Deutsch und Englisch sind schon vorbereitet. Beim Schnell-Flüstern wählt man Deutsch oder Englisch.

## 1. Ist-Stand (Warhorn 0.6.4)

- **Vorlagen** (`Whisper.lua`): `PeonWarhornDB.whisper.templates = { { name, text } }`, dazu `groupTpl` und `playerTpl` (Standardvorlage für Gruppen und für Mitspieler). Je Vorlage gibt es genau einen Text. Die mitgelieferten Vorlagen kommen aus `Locales.lua` in der Sprache des Spiels.
- **Platzhalter**: `{name}`, `{rolle}`, `{suchrolle}`, `{klasse}`, `{stufe}`, `{aktivitaet}`, jeweils auch mit englischem Namen (`{role}`, `{searchrole}`, `{class}`, `{level}`, `{activity}`). Dazu eigene Platzhalter `whisper.vars = { { name, text } }` mit einem Text.
- **Rollenwörter** (`Placeholders.lua`): `whisper.roleWords = { tank, healer, dps }`, leer heißt Wort des Spiels (bei Schaden „DD“).
- **Klassennamen**: `ns.Window.ClassName` liest `LOCALIZED_CLASS_NAMES_MALE`, also immer Sprache des Spiels und immer männliche Form (auf Deutsch heißt eine Kriegerin damit „Krieger“).
- **Aktivitäten**: `Search.ActivityName(id)` liest den Namen über `C_LFGList.GetActivityInfoTable` und `LFGUtil_GetActivityInfoName`, ebenfalls nur in Sprache des Spiels. Mehrere Aktivitäten werden mit `L.LIST_AND` („ und “) und `L.LIST_MORE` („%d weitere“) verbunden.
- **Schnell-Flüstern**: Untermenü „Schnell anflüstern“ im Rechtsklick (alle Vorlagen, bei `{suchrolle}` eine Ebene mit den Rollen) und Shift+Doppelklick (Standardvorlage sofort senden). Beide wissen nichts von Sprachen.
- **Einstellungen**: Alles zum Flüstern steht auf Warhorns eigener Seite Einstellungen (Vorlagen bearbeiten, Standardvorlagen, Knopf „Platzhalter“ für das gleichnamige Fenster). Die Optionsseite im Spielmenü zeigt nur den Hauptschalter.

Was fehlt: Ein Text je Sprache, Namen von Klassen, Rollen und Aktivitäten in einer anderen Sprache als der des Spiels, Kürzel für Aktivitäten, die weibliche Form der Klassen und eine Wahl der Sprache beim Flüstern.

## 2. Was das Spiel liefert und was nicht

| Wert | Sprache des Spiels | Andere Sprache |
|---|---|---|
| Klassen | `LOCALIZED_CLASS_NAMES_MALE` und `_FEMALE` | nicht vom Spiel, wird mitgeliefert (zehn Namen je Form) |
| Rollen | Blizzards Wörter (Tank, Heiler, Schaden) | mitgeliefert (Tank, Healer, DPS) |
| Aktivitäten ausgeschrieben | Name über die ID | nicht vom Spiel, wird mitgeliefert, Grundlage ist die ID der Aktivität |
| Aktivitäten als Kürzel | `shortName` ist meist leer oder gleich dem Namen | wird für beide Sprachen mitgeliefert |
| Füllwörter („ und “, „%d weitere“) | `Locales.lua` | mitgeliefert |
| Vorlagen | `Locales.lua` | mitgeliefert für Deutsch und Englisch, je Sprache unabhängig von der Sprache des Spiels |

Ein Addon kann nur die Texte der Sprache lesen, in der das Spiel läuft. Englische Namen auf einem deutschen Spiel muss Warhorn also selbst mitbringen. Für Klassen, Rollen und Füllwörter ist das wenig und fest. Für Aktivitäten braucht es eine Liste aller IDs, die WoW Forever kennt. Diese Liste gibt es noch nicht (die Prüfung von 0.1.0 hat keine Namen gespeichert). Darum beginnt der Bau mit einem Befehl, der sie einmal sammelt (Abschnitt 8, S0).

Aktivitäten, die nach einem Patch neu dazukommen, haben in einer fremden Sprache zuerst keinen Namen und kein Kürzel. Dann nimmt Warhorn den Namen des Spiels und zeigt die Lücke im Fenster „Platzhalter und Sprachen“, wo man sie selbst füllen kann.

## 3. Bedienung (Variante A, gewählt)

Zur Wahl standen A (Sprache beim Flüstern wählen), B (wie A, dazu Sprache je Empfänger merken) und C (ein Umschalter für alles). KarloDerBaer hat A gewählt.

- **Rechtsklick:** Für jede eingeschaltete Sprache ein eigener Eintrag „Schnell anflüstern (Deutsch)“, „Schnell anflüstern (English)“. Darunter wie heute die Vorlagen, bei `{suchrolle}` die Rollen in der gewählten Sprache. Das Menü wird nicht tiefer als heute.
- **Shift+Doppelklick:** Standardvorlage in der Standardsprache.
- **Alt+Shift+Doppelklick:** Standardvorlage in der zweiten Sprache der Liste.
- **Flüsterfenster:** Neben der Vorlage eine Auswahl „Sprache“. Wechselt man sie, setzt Warhorn den Text der Vorlage in dieser Sprache neu ein.

```
Rechtsklick auf einen Eintrag
  Anflüstern
  Schnell anflüstern (Deutsch)  >  Gruppe anfragen
                                   Mitspieler einladen  >  Tank / Heiler / DD
  Schnell anflüstern (English)  >  Ask a group
                                   Invite a player      >  Tank / Healer / DPS
  Einladen
```

## 4. Platzhalter

Alle Platzhalter gelten in jeder Sprache. Ihre Namen sind fest und es gibt sie wie heute deutsch und englisch (`{klasse}` und `{class}` meinen dasselbe). Was eingesetzt wird, hängt von der gewählten Sprache ab und ist dort einstellbar.

| Platzhalter | Setzt ein | Einstellbar je Sprache |
|---|---|---|
| `{name}` | Name des Empfängers ohne Realm | nein, kommt vom Spiel |
| `{stufe}` / `{level}` | eigene Stufe | nein, kommt vom Spiel |
| `{klasse}` / `{class}` | eigene Klasse | Name je Klasse, männlich und weiblich, dazu welche Form gilt |
| `{rolle}` / `{role}` | eigene Rollen, mit „/“ verbunden | Wort je Rolle |
| `{suchrolle}` / `{searchrole}` | gesuchte Rolle | Wort je Rolle (dieselben wie bei `{rolle}`) |
| `{aktivitaet}` / `{activity}` | Aktivitäten ausgeschrieben | Name je Aktivität |
| `{kuerzel}` / `{short}` **neu** | Aktivitäten als Kürzel | Kürzel je Aktivität |
| eigene, z. B. `{gilde}` | eigener Text | Text je Sprache |

Dazu je Sprache die **Füllwörter** für Aufzählungen: „ und “, „%d weitere“ und das Trennzeichen zwischen Rollen („/“). Sie gelten für `{aktivitaet}`, `{kuerzel}` und `{rolle}`.

**Form der Klasse** (Einstellung je Sprache): „passend zum Charakter“ (Standard, eine Kriegerin schreibt „Kriegerin“), „immer männlich“ oder „immer weiblich“. Auf Englisch sind beide Formen gleich vorbelegt, sie lassen sich trotzdem getrennt ändern.

**Kürzel:** Mitgeliefert werden die gängigen Kürzel aus dem Chat (etwa „WC“, „RFC“, „BRD“). Deutsch und Englisch bekommen dieselben, englischen Kürzel, weil sie auch bei deutschen Spielern üblich sind (KarloDerBaer, 17.12.2026). Fehlt ein Kürzel, setzt `{kuerzel}` den ausgeschriebenen Namen ein. Die Liste steht in `Peon_Warhorn_Aktivitaeten.md`.

## 5. Datenmodell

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
        de = { roles = { dps = "DD" }, classForm = "char" },
        en = { classM = { DEATHKNIGHT = "DK" }, classF = {}, acts = { [ID] = "Wailing Caverns" },
               short = { [ID] = "WC" }, listAnd = " and ", listMore = "%d more", roleSep = "/" },
    },
}
```

Neu ist die Datei `Languages.lua` mit den mitgelieferten Werten je Sprache, unabhängig von der Sprache des Spiels (`ns.Lang.BUILTIN.de`, `ns.Lang.BUILTIN.en`, je mit `name`, `classM`, `classF`, `roles`, `acts`, `short`, Füllwörtern und `templates`). Eine eigene Sprache beginnt leer.

**Welcher Wert gilt** (je Sprache, in dieser Reihenfolge):

1. eigener Eintrag in `words[lang]`
2. ist `lang` die Sprache des Spiels: Name aus dem Spiel (Klassen in der gewählten Form, Aktivitäten über die ID)
3. mitgeliefert in `ns.Lang.BUILTIN[lang]`
4. Englisch (für eigene Sprachen, bis man sie füllt)
5. Name des Spiels

Das Fenster zeigt bei jedem leeren Feld grau, welcher Wert gerade gilt.

**Texte:** Fehlt einer Vorlage der Text in einer Sprache, ist sie dort grau und zeigt als Tooltip „Kein Text auf English“. Warhorn übersetzt nie von selbst.

**Übernahme alter Einstellungen** (einmal beim Laden):

- `text` jeder Vorlage wird zu `texts[Sprache des Spiels]`. Stimmt der Text mit einer mitgelieferten Vorlage überein, bekommt die Vorlage auch den mitgelieferten Text der anderen Sprache.
- `roleWords` wird zu `words[Sprache des Spiels].roles`.
- `text` eigener Platzhalter wird zu `texts[Sprache des Spiels]`.
- `langs` beginnt mit der Sprache des Spiels, dann Englisch (auf einem englischen Spiel: Englisch, Deutsch).

Grenzen: höchstens fünf Sprachen. Sprachen mit anderen Schriftzeichen (etwa Russisch oder Chinesisch) sind nicht vorgesehen, weil Eingabefelder und Schrift des Spiels sie nicht sicher anzeigen.

## 6. Fenster „Platzhalter und Sprachen“

Nach dem Leitfaden (`docs/konzepte/Peon_Einstellungen_Leitfaden.md`, Regel 5) bleibt alles, was im Fenster einstellbar ist, im Fenster. Die Optionsseite im Spielmenü ändert sich nicht.

Das heutige Fenster „Platzhalter“ wird zu einem größeren Fenster **„Platzhalter und Sprachen“** (etwa 620 × 460, `Peon.UI.Window`, über Warhorn wie heute). Es öffnet sich über den Knopf „Platzhalter“ auf Warhorns Seite Einstellungen und über das Menü „Platzhalter“ im Flüsterfenster (unterster Eintrag „Bearbeiten …“).

**Aufbau:** Oben die Sprachen als Reiter, links die Bereiche als Liste, rechts der Inhalt. So sieht man immer, welche Sprache und welchen Bereich man gerade ändert.

```
+--------------------------------------------------------------------------+
| (Horn) Platzhalter und Sprachen                                      [x] |
| [Deutsch*] [English] [+]                     Standardsprache: Deutsch v  |
|--------------------------------------------------------------------------|
| > Übersicht    |  Klassen                 Form: passend zum Charakter v  |
|   Rollen       |                                                          |
|   Klassen      |  Klasse          männlich            weiblich            |
|   Aktivitäten  |  Krieger         [Krieger       ]    [Kriegerin     ]    |
|   Füllwörter   |  Magier          [Magier        ]    [Magierin      ]    |
|   Eigene       |  Schurke         [Schurke       ]    [Schurkin      ]    |
|                |  ...                                                     |
|                |                                                          |
|                |  Leeres Feld = Name aus dem Spiel (grau)                 |
|--------------------------------------------------------------------------|
| Beispiel: Hallo Grimm, ich würde gern als Heiler mit in HdW kommen ...    |
+--------------------------------------------------------------------------+
```

**Sprachen oben:** Ein Reiter je Sprache, die Standardsprache mit Stern. Rechtsklick auf einen Reiter: Standardsprache, nach links, nach rechts, aus- oder einschalten, umbenennen und löschen (Löschen nur bei eigenen Sprachen, Deutsch und Englisch lassen sich nur ausschalten). Der Reiter „+“ legt eine neue Sprache an (Name und Kürzel).

**Bereiche links:**

| Bereich | Inhalt |
|---|---|
| Übersicht | alle Platzhalter in einer Tabelle: Platzhalter, was er einsetzt, Wert für den eigenen Charakter in dieser Sprache. Ein Klick auf eine Zeile springt in den passenden Bereich |
| Rollen | drei Felder (Tank, Heiler, Schaden) |
| Klassen | Form der Klasse, dann je Klasse ein Feld männlich und ein Feld weiblich |
| Aktivitäten | Auswahl der Kategorie, Suchfeld, Haken „Nur fehlende“, dann je Aktivität: Name im Spiel, Feld ausgeschrieben, Feld Kürzel. Rollt bei vielen Einträgen |
| Füllwörter | „ und “, „%d weitere“, Trennzeichen zwischen Rollen |
| Eigene | eigene Platzhalter wie heute (Auswahl, Neu, Löschen, Name), Text für die gewählte Sprache |

**Unten** steht immer ein Beispiel: die Standardvorlage für Gruppen in der gewählten Sprache, mit den Werten des eigenen Charakters und der ersten gewählten Aktivität. So sieht man sofort, wie sich eine Änderung auswirkt.

**Regeln für alle Felder:** Leeres Feld zeigt grau den Wert, der gerade gilt. Ein Feld leeren stellt den mitgelieferten Wert wieder her. Jedes Feld hat einen Tooltip in einem Satz. Gespeichert wird beim Tippen wie heute. Je Bereich ein Knopf „Bereich zurücksetzen“ für die gewählte Sprache. „Standardwerte“ auf Warhorns Seite Einstellungen setzt wie heute alles zum Flüstern zurück, auch die Sprachen.

**Vorlagen** bleiben auf Warhorns Seite Einstellungen. Dort kommen über das Textfeld Reiter je Sprache dazu (gleiche Reihenfolge wie im Fenster). Der Name einer Vorlage gilt für alle Sprachen. Ein Reiter ohne Text ist grau beschriftet.

## 7. Fragen an KarloDerBaer

Alle beantwortet am 17.12.2026:

1. Variante: **A**, Sprache beim Flüstern wählen.
2. Zweite Sprache per Tastenklick: **ja**, Alt+Shift+Doppelklick.
3. Aktivitäten: **beides**, ausgeschrieben (`{aktivitaet}`) und als Kürzel (`{kuerzel}`), auf Deutsch und Englisch mitgeliefert und je Sprache einstellbar. **Alle Platzhalter einstellbar** in einem übersichtlichen Fenster (Abschnitt 6).
4. Weibliche Form: **einstellbar**, Klassennamen in jeder Form anpassbar.
5. Eigene Sprachen: **gleich mit bauen**.

## 8. Bauabschnitte

- **S0: Aktivitäten sammeln** (gebaut in Warhorn 0.7.1, Liste zur Durchsicht in `Peon_Warhorn_Aktivitaeten.md`). Befehl `/warhorn aktivitaeten` schreibt alle Kategorien und Aktivitäten mit ID, vollem und kurzem Namen in `PeonWarhornDB.acts` (nur auf Befehl, wie `/peon warhorn pruefen`). KarloDerBaer führt ihn einmal aus. Danach schreibt Claude die englischen Namen und die Kürzel beider Sprachen als Liste, KarloDerBaer sieht sie durch.
- **S1: Sprachen und Platzhalter** (gebaut in Warhorn 0.8.0). `Languages.lua` mit Deutsch und Englisch, Datenmodell und Übernahme aus Abschnitt 5, `Whisper.Fill(text, ctx, lang)` mit `{kuerzel}`, Form der Klasse und Füllwörtern je Sprache, Texte je Sprache bei Vorlagen und eigenen Platzhaltern. Tests für Übernahme, Reihenfolge der Werte und jeden Platzhalter je Sprache.
- **S2: Bedienung nach Variante A** (gebaut in Warhorn 0.8.0). Ein Eintrag „Schnell anflüstern“ je Sprache in allen Rechtsklick-Menüs (Gruppen, Mitspieler, Wer-Liste), Sprache im Flüsterfenster, Standardsprache, Alt+Shift+Doppelklick, Reiter je Sprache im Vorlagen-Editor.
- **S3: Fenster „Platzhalter und Sprachen“** (gebaut in Warhorn 0.9.0) nach Abschnitt 6, mit eigenen Sprachen. Ersetzt das heutige Fenster „Platzhalter“.

S1 und S2 können zusammen in eine Version, S3 danach. Bis S3 fertig ist, bleibt das heutige Fenster „Platzhalter“ für die Sprache des Spiels nutzbar.
