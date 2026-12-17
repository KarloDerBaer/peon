<p align="center">
  <img src="manager/electron/icon.png" alt="Peon Logo" width="110">
</p>

<h1 align="center">Peon</h1>

<p align="center">
  <strong>Arbeit, Arbeit!</strong><br>
  Addons für World of Warcraft Forever, dazu ein kleines Windows-Programm, das sie für dich installiert und aktuell hält.
</p>

<p align="center">
  <a href="https://github.com/KarloDerBaer/peon/releases/latest"><img src="https://img.shields.io/github/v/release/KarloDerBaer/peon?label=Release&color=8ccf4d" alt="Neuestes Release"></a>
  <img src="https://img.shields.io/badge/WoW-Forever-1f6feb" alt="WoW Forever">
  <img src="https://img.shields.io/badge/Windows-0078D4?logo=windows&logoColor=white" alt="Windows">
  <a href="https://github.com/KarloDerBaer/peon/actions/workflows/tests.yml"><img src="https://github.com/KarloDerBaer/peon/actions/workflows/tests.yml/badge.svg" alt="Tests"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/Lizenz-MIT-blue" alt="Lizenz MIT"></a>
</p>

<p align="center">
  <a href="https://github.com/KarloDerBaer/peon/releases/latest"><strong>⬇️ Peon Manager herunterladen</strong></a>
  &nbsp;·&nbsp;
  <a href="#-installation">Installation</a>
  &nbsp;·&nbsp;
  <a href="#-feedback-und-fehler">Fehler melden</a>
  &nbsp;·&nbsp;
  <a href="https://buymeacoffee.com/karloderbaer">Kaffee spendieren</a>
</p>

<p align="center">
  <img src="docs/bilder/manager_module.png" alt="Der Peon Manager mit der Ansicht Module" width="800">
</p>

> [!NOTE]
> Peon ist noch jung, es kann noch zu Fehlern kommen. [Rückmeldungen](#-feedback-und-fehler) helfen sehr.

## 🧩 Die Addons

Alle Teile hängen an einem gemeinsamen Kern und haben ihre Einstellungen unter **Einstellungen > AddOns > Peon**. Sie sind für den deutschen Client gemacht (Interface 16001).

| Addon | Was es tut | Befehl |
|---|---|---|
| **Peon** | Gemeinsamer Kern. Wird von allen anderen gebraucht. | `/peon`, `/peon list` |
| **Peon_Tooltip** | Tooltip folgt der Maus, mit Größe, Transparenz, Rahmenfarbe, PvP- und Quest-Symbol und Kampfmodus. Teile im Gegenstands-Tooltip lassen sich sortieren und ausblenden. | `/ttp` |
| **Peon_Broker** | Helfer fürs Auktionshaus: Komplettscan, Preise je Markt, Preise im Tooltip, eigenes Fenster mit Markt, Verkaufen, Auktionen, Einkaufen, Beobachten, Radar, Fokus und Chancen. | `/broker` |
| **Peon_Ledger** | Bestand aller Charaktere (Taschen, Bank, Post, Auktionen, Gold) und Buchführung über Einnahmen und Ausgaben, dazu ein eigenes Postfenster. | `/ledger` |
| **Peon_Bags** | Taschen, Bank und Gildenbank in je einem Fenster mit Suche und Sortierung. | `/peon bags` |
| **Peon_Profession** | Hilfe beim Herstellen, Einkaufen, Ansehen und Finden von Rezepten: Kosten und Gewinn im Berufsfenster, Codex für Rezepte und Sammelgebiete, Rezepte deiner Freunde. | `/prof` |
| **Peon_Warhorn** | Gruppen, Dungeons und Raids: Gruppensuche mit Filtern nach Rolle, Klasse und Stufe, Eintragen, Wer-Liste und Flüstervorlagen. | `/warhorn` |
| **Peon_Tribute** | Viele Abgaben derselben wiederholbaren Quest an einem NPC hintereinander, für Ruf oder Währung. Zeigt am NPC-Fenster mögliche Abgaben, Ruf und Belohnung, mit Rufgrenze und fester Belohnung. | `/tribute` |
| **Peon_Fishing** | Angelmodus mit Ausrüstungswechsel, Angeln per Doppelklick oder Taste, Köder, Warnton. | `/fp` |
| **Peon_ClassBuddy** | Kleine Helfer je Klasse. Schurke: runde Combo-Punkte über dem Namensschild des Gegners. Hexenmeister: überzählige Seelensplitter vernichten. Hat Peon_ComboPoints abgelöst, der Manager entfernt es von selbst. | `/peon classbuddy` |
| **Peon_Panel** | Leiste oben am Bildschirm und verschiebbares Panel für die Symbole der Peon-Addons, mit kurzen Texten wie Gold oder freien Taschenplätzen. Dazu Einträge wie XP, Zone, Koordinaten, Uhr und Haltbarkeit. Beide lassen sich aufklappbar machen. | `/peon panel` |
| **Peon_Mover** | Fenster von Blizzard und Peon verschieben und in der Größe ändern. | `/peon mover` |
| **Peon_Feedback** | Fehler und Ideen direkt im Spiel festhalten, der Peon Manager sendet sie weiter. Optional. | `/feedback` |

Jedes Addon außer Peon ist freiwillig. Nimm nur, was du willst, aber **Peon selbst muss immer dabei sein**.

Wie du die Addons bedienst, steht kurz in der [Hilfe](docs/Hilfe.md). Der Peon Manager zeigt sie unter **Hilfe**.

Peon_Bridge (Verbindung zum Peon Manager) gehört zum Manager und wird mit ihm installiert. Ohne den Manager tut es nichts.

## 🚀 Installation

Am einfachsten geht es mit dem **Peon Manager**. Er installiert und aktualisiert die Addons und hält sich selbst aktuell.

1. Öffne die Seite [Releases](https://github.com/KarloDerBaer/peon/releases/latest) und lade `PeonManager-Setup-….exe`.
2. Starte die Datei. Administratorrechte brauchst du nicht.
3. Der Manager sucht deinen WoW-Ordner und schlägt die Addons vor. Wähle ab, was du nicht willst, und klicke auf **Installieren**. Findet er WoW nicht, wählst du den Ordner `_forever_` selbst aus.
4. Starte WoW. In der Addonliste stehen die Peon-Module eingerückt unter Peon. Im Chat zeigt `/peon list`, was geladen ist.

> [!IMPORTANT]
> **Windows warnt beim ersten Start** („Der Computer wurde durch Windows geschützt“), weil das Programm nicht digital signiert ist. Klicke auf **„Weitere Informationen“** und dann auf **„Trotzdem ausführen“**.

Neue Versionen zeigt der Manager unter **Module** an, installiert wird erst, wenn du auf **Aktualisieren** klickst. Läuft WoW dabei, reicht danach `/reload`.

### Peon Broker Client

Unter **Module** kannst du zusätzlich den **Peon Broker Client** installieren. Er sammelt die Auktionsdaten von Broker, wertet sie aus (Verlauf, Chancen, Absatz) und gibt Broker bessere Preise zurück. Broker funktioniert auch ohne ihn.

<details>
<summary><strong>Ohne den Manager installieren</strong></summary>

<br>

Die Addons gehen auch von Hand: Lade auf der Seite [Releases](https://github.com/KarloDerBaer/peon/releases/latest) die Zip-Dateien, die du möchtest (**Peon** brauchst du immer), schließe WoW und entpacke sie nach `<WoW>\_forever_\Interface\AddOns`. Danach liegt dort für jedes Addon ein eigener Ordner, z. B. `AddOns\Peon`. Zum Aktualisieren den alten Ordner löschen und neu entpacken, deine Einstellungen liegen in `WTF` und bleiben erhalten.

</details>

## 🐞 Feedback und Fehler

Fehler, Wünsche und Ideen meldest du am einfachsten im **Peon Manager** unter „Rückmeldungen“. Ein Konto brauchst du dafür nicht. Der Manager sammelt auch die Fehler der Addons, du kannst Notizen ergänzen und vor dem Senden alles ändern oder löschen. Im Spiel geht es zusätzlich mit dem Addon Peon_Feedback über `/feedback`.

## 🔒 Datenschutz

- **Daten teilen im Spiel:** Peon tauscht über einen versteckten Kanal und unsichtbares Addon-Flüstern kleine Datenpakete mit anderen Peon-Nutzern aus, zum Beispiel für die Rezepte deiner Freunde in Peon_Profession. Im Chat erscheint davon nichts, Charakternamen speichert Peon dabei nicht. Ausschalten geht unter **Einstellungen > AddOns > Peon** („Daten teilen“) oder mit `/peon teilen aus`.
- **Spieldaten:** Der Peon Manager sichert die Daten der Peon-Addons (zum Beispiel das Ledger-Buch) vor jedem Update und einmal am Tag auf deinem Rechner, im Datenordner unter „Spielsicherung“. Sie verlassen deinen Rechner nicht.
- **Rückmeldungen:** Jede Sendung trägt eine anonyme Kennung deines Peon Managers (8 zufällige Zeichen). Sie verrät nichts über dich und zeigt nur, ob mehrere Berichte vom selben Manager kommen. Im Sendedialog kannst du jederzeit eine neue erzeugen. Der Peon Manager sendet Fehler und Rückmeldungen nur, wenn du auf „Senden“ klickst. Vorher kannst du alles ansehen, ändern oder löschen. Die Berichte landen in einem privaten Repo, das nur KarloDerBaer sieht.
- **Peon Manager:** Er spricht nur mit GitHub (Updates), beim Senden von Rückmeldungen mit dem Dienst `peon-fehler` und, wenn du es einrichtest, mit der Blizzard-API (Auktionsdaten). Dein Zugang zur Blizzard-API liegt verschlüsselt auf deinem Rechner.

## 🤖 Peon und KI

Peon entsteht mit Hilfe von KI, und das möchte ich offen sagen. Die KI schreibt einen großen Teil des Codes, aber sie arbeitet nach meinen Vorgaben. Ich entscheide, welche Funktionen es gibt, wie die Fenster aussehen und wie sich alles bedienen lässt. Jede Version spiele ich selbst durch, melde Fehler zurück und lasse sie so lange nachbessern, bis sie passt. Dazu kommen über 5.000 automatische Prüfungen, die bei jedem Release laufen.

Für mich ist die KI ein Werkzeug wie ein guter Editor, nur mächtiger. Die Zeit für Ideen, Design und Testen steckt weiter in jedem Addon. Wenn dir etwas auffällt, melde es gern über den Peon Manager.

## ☕ Peon unterstützen

Peon ist kostenlos. Wenn es dir beim Spielen hilft, freue ich mich über einen Kaffee!

[![Buy Me A Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-ffdd00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/karloderbaer)

## 🛠️ Für Entwickler

Der Code liegt in `addons\`, die Tests in `tests\` (Lua 5.1 mit nachgebauter WoW-Schnittstelle), das Programm in `manager\` und die Doku in `docs\`. Einstieg: [docs/README.md](docs/README.md).

## 📄 Lizenz

MIT, siehe [LICENSE](LICENSE).
