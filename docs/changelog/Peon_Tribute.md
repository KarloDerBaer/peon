# Peon_Tribute: Verlauf der Versionen

Neueste Version oben. Den aktuellen Stand (Dateien, Einstellungen, Befehle) zeigt `docs/projekt/Peon_Stand.md`.

## 0.4.0

Kurz: Die Schublade am NPC zeigt jetzt Ruf und Belohnung. In den Einstellungen stehen alle gemerkten Quests mit Rufgrenze und fester Belohnung.

- 0.4.0 (16.12.2026, Bauabschnitte T3 und T4):
  - **Ruf in der Schublade:** Stufe und Stand in der Stufe, z. B. „Ruf: Wohlwollend 2.300/12.000“. Der Tooltip über der Schublade nennt die Fraktion, was bis zur nächsten Stufe fehlt und die Rufgrenze. Die Fraktion lernt Tribute bei der ersten Abgabe, auch bei einer Abgabe von Hand.
  - **Belohnung in der Schublade:** Währung oder Gegenstand, den die Quest gibt, mit dem aktuellen Bestand und der Menge je Abgabe.
  - **Zusammenfassung:** Die Chatzeile am Ende nennt auch die erhaltene Währung oder Belohnung.
  - **Liste in den Einstellungen:** alle gemerkten Quests mit NPC und Zahl der Abgaben. Für die gewählte Quest: verlangte Ware, Fraktion, feste Belohnung, Rufgrenze und Knopf „Vergessen“.
  - **Rufgrenze je Fraktion:** Freundlich bis Ehrfürchtig oder keine Grenze. Die Serie hält an, sobald die Stufe erreicht ist. „Standardwerte“ behält die Grenzen.
  - **Feste Belohnung:** Hat eine Quest mehrere Belohnungen zur Wahl, merkt sich Tribute die Namen beim ersten Halt. Danach lässt sich eine davon fest einstellen.

## 0.3.0

Kurz: Die Schublade am NPC-Fenster ist anfangs eingefahren, sichtbar ist nur das Logo.

- 0.3.0 (02.12.2026):
  - **Schublade eingefahren als Standard:** Ein Klick auf das Logo fährt sie aus, der Zustand bleibt gemerkt. Der Wert heißt jetzt `open`, der alte Wert `collapsed` wird beim Laden entfernt, damit die Schublade auch nach 0.2.0 eingefahren startet.

## 0.2.0

Kurz: Klappt jetzt bei Marcy Baker. Nach jeder Abgabe den NPC erneut ansprechen, dann geht es von selbst weiter. Das Feld ist eine Schublade am NPC-Fenster, eingefahren bleibt nur das Logo.

- 0.2.0 (02.12.2026, nach dem ersten Test am NPC):
  - **Verfügbare Quests:** Quests mit blauem „!“ im Gruß oder Gespräch (z. B. „Eine ganz große Kiste“) werden gewählt. Bietet der NPC eine gemerkte Quest erst an, nimmt Tribute sie an.
  - **Serie:** Schließt der NPC das Fenster nach der Abgabe, läuft die Serie weiter. Beim nächsten Ansprechen desselben NPC gibt Tribute ohne weiteren Klick ab. Ende bei Ware alle, Shift, Kampf, anderem NPC oder nach 60 Sekunden ohne Ansprechen.
  - **Taste:** Solange die Serie wartet, spricht die Tribute-Taste das Ziel an. Eine Taste genügt dann für jede Abgabe. Hinweis im Chat beim ersten Warten.
  - **Schublade:** am rechten Rand des NPC-Fensters unter dem Titel, fährt beim Klick auf das Logo aus oder ein (wird gemerkt). Während der Serie zeigt sie „Läuft: N abgegeben“.

## 0.1.0

Kurz: Neues Modul. Gibt dieselbe wiederholbare Quest an einem NPC so oft hintereinander ab, wie die Taschen hergeben.

- 0.1.0 (02.12.2026, Bauabschnitte T1 und T2):
  - **Merken:** Eine Quest einmal von Hand bis zum Abgeben öffnen und im Feld neben dem NPC-Fenster „Merken“ klicken. Peon merkt sich Titel, NPC und die verlangte Ware. Alle anderen Quests fasst das Modul nie an.
  - **Alle abgeben:** Knopf im Feld zeigt, wie viele Abgaben möglich sind. Eine Runde wählt die Quest, gibt ab und nimmt die Belohnung, solange sich das NPC-Fenster wieder öffnet.
  - **Stopp:** Ware alle, Shift, Kampf, Taschen voll (bei Belohnung mit Gegenstand), mehrere Belohnungen ohne feste Wahl, Fenster bleibt zu. Am Ende eine Zeile im Chat mit Abgaben und Ruf.
  - **Taste:** „Nächster Schritt der Abgabe“ in der Tastenbelegung, jeder Druck geht einen Schritt weiter.
  - **Optionen:** Eingeschaltet, beim Ansprechen automatisch starten (Standard aus), Zusammenfassung im Chat, Feld anzeigen.
  - Befehle `/tribute`, `/tribute liste`, `/tribute vergessen <ID>`, `/tribute stopp`.
