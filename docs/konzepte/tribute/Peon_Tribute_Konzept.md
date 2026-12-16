# Peon_Tribute: Konzept (abgestimmt)

Stand: 16.12.2026, abgestimmt mit KarloDerBaer, T1 und T2 umgesetzt in Peon_Tribute 0.3.0, T3 und T4 in 0.4.0. Neues Modul, das viele Abgaben derselben wiederholbaren Quest an einem NPC schnell hintereinander erledigt, zum Beispiel für Ruf oder Währung. Beispiel: Marcy Baker (Warenaufnahme) der Azeroth Commerce Authority in Drei Ecken, Währung Merchant's Favor. Bei der Horde heißt die Fraktion Durotar Supply and Logistics.

## 1. Abgestimmt

- Name **Peon_Tribute** (KarloDerBaer, 02.12.2026).
- Vorschläge aus den Abschnitten 3 bis 8 angenommen (KarloDerBaer, 02.12.2026): Knopf und Taste als Standard, vollautomatisch nur als Schalter. Freigabe durch „Merken“, keine feste Liste.
- Gesprächsoptionen vor der Quest (Frage 3 unten) und weitere NPC (Frage 4) klären wir, sobald sie beim Test auftauchen.

## 1a. Ergebnis des ersten Tests bei Marcy Baker (02.12.2026)

- Die Abgabe geht ohne Tastendruck, ein Klick auf „Alle abgeben“ reicht für eine Abgabe.
- Marcy zeigt einen Gruß (kein Gesprächsmenü) mit der Quest als **verfügbar** (blaues „!“). Nach dem Wählen kommt direkt das Fenster mit der verlangten Ware.
- Nach jeder Abgabe **schließt das Fenster**. Ein Addon darf einen NPC nicht selbst ansprechen. Darum läuft eine **Serie**: Sie wartet bis zu 60 Sekunden auf das nächste Ansprechen und gibt dann von selbst ab. Die Tribute-Taste spricht in dieser Zeit das Ziel an (Blizzards „Mit Ziel interagieren“), so reicht eine Taste je Abgabe.
- Das Feld wird eine **Schublade** am rechten Rand des NPC-Fensters (KarloDerBaer). Eingefahren bleibt nur das Logo. Standard ist eingefahren (ab 0.3.0).

## 2. Ergebnis der Recherche

Es gibt schon Addons, die Quests abgeben:

- **Turn In** (auch für Forever): gibt fertige Quests ab, nimmt Quests an und wählt Gesprächsoptionen, vollautomatisch bei jedem Gespräch, Shift hält an.
- **ForeverAutoQuest** und **Forever NPC Assistant** (nur Forever): nehmen Quests allgemein an und geben sie ab, kein eigener Modus für viele Abgaben.
- **FastQuestTurnIn**: nur für viele Abgaben einer wiederholbaren Quest. Eine Taste, jeder Druck gibt eine Quest ab.

Keins zeigt, wie viele Abgaben die Taschen noch hergeben oder wie viel Ruf noch fehlt, und keins passt zu Peon. Peon_Tribute übernimmt keinen Code, nur die Idee.

## 3. Was das Modul tut

- Es kümmert sich **nur um freigegebene Quests**. Alle anderen Quests und Gespräche fasst es nicht an.
- Eine Quest wird freigegeben, sobald man sie einmal von Hand abgibt und im Hinweis „Merken“ wählt, oder über die Liste in den Einstellungen. Beim ersten Abgeben merkt sich das Modul, welche Gegenstände in welcher Menge die Quest verlangt.
- Am NPC erscheint am Gesprächsfenster ein kleines Peon-Feld:
  - freigegebene Quests dieses NPC
  - je Quest: möglich noch **N Abgaben** (aus den Taschen gerechnet)
  - Ruf der Fraktion, Stufe und was bis zur nächsten Stufe fehlt
  - Währung, die dabei herauskommt (falls bekannt)
  - Knopf **Alle abgeben** und Knopf **Stopp**

## 4. Bedienung

Vorschlag Claude: **Knopf oder Taste statt vollautomatisch.**

- **Alle abgeben** startet eine Reihe von Abgaben. Das Modul wählt die Quest, bestätigt die Abgabe, nimmt die Belohnung und spricht den NPC erneut an, bis eine Stopp-Regel greift.
- Shift hält immer sofort an.
- Optional eine eigene Taste (Tastenbelegung des Spiels): jeder Druck gibt eine Quest ab. Das ist der Rückweg, falls Forever die Abgabe nur nach einem Tastendruck zulässt.
- Ein Schalter in den Einstellungen erlaubt **Automatisch beim Ansprechen** für Leute, die gar nichts drücken wollen (Standard aus).

## 5. Stopp-Regeln

Die Reihe hält an, wenn:

- die Ware für die Quest nicht mehr reicht
- die gewünschte Rufstufe erreicht ist (je Fraktion einstellbar, Standard: keine Grenze)
- eine gewünschte Menge Abgaben erreicht ist (optional)
- die Quest mehrere Belohnungen zur Auswahl hat und keine fest eingestellt ist
- die Taschen voll sind und die Belohnung ein Gegenstand ist
- das Gesprächsfenster geschlossen wird, man in den Kampf kommt oder Shift drückt

Am Ende steht eine Zeile im Chat, z. B. „Tribute: 14 Abgaben, +3.500 Ruf, +70 Merchant's Favor“.

## 6. Technik (Retail-Client wie bei Forever üblich)

- Gespräch: `GOSSIP_SHOW` mit `C_GossipInfo.GetActiveQuests()` und `C_GossipInfo.SelectActiveQuest(questID)`. NPC ohne Gesprächsmenü: `QUEST_GREETING` mit `GetNumActiveQuests()` und `SelectActiveQuest(index)`.
- Fortschritt: `QUEST_PROGRESS`, `IsQuestCompletable()`, dann `CompleteQuest()`. Hier liest das Modul die verlangten Gegenstände (`GetNumQuestItems`, `GetQuestItemInfo("required", i)`, `GetQuestItemLink`).
- Belohnung: `QUEST_COMPLETE`, `GetNumQuestChoices()`, dann `GetQuestReward(wahl)`.
- Nächste Runde: Nach `QUEST_FINISHED` öffnet sich das Fenster bei vielen NPC von selbst wieder, sonst erneutes Ansprechen. Ob das in Forever ohne Tastendruck geht, klärt der erste Test (Abschnitt 8).
- Menge aus den Taschen: `C_Item.GetItemCount`.
- Ruf: `C_Reputation` je Fraktion, Währung: `C_CurrencyInfo`.
- Ledger erfasst Quests schon als eigene Art. Die Abgaben landen dort von selbst im Buch, eine Schnittstelle ist nicht nötig.

## 7. Daten

- `PeonTributeDB` (accountweit): freigegebene Quests mit verlangten Gegenständen und Mengen, NPC, Fraktion, Einstellungen.
- Pro Charakter vorerst nichts. Ruf liest das Modul jedes Mal frisch aus dem Spiel.

## 8. Bauabschnitte

- **T1 Test am NPC:** kleinster Stand mit Taste, gibt eine freigegebene Quest ab. Klärt, ob Forever die Aufrufe ohne Tastendruck erlaubt und ob sich das Fenster nach der Abgabe wieder öffnet.
- **T2 Reihe und Stopp-Regeln:** Knopf Alle abgeben, Stopp, Chatzeile am Ende.
- **T3 Peon-Feld am Gesprächsfenster:** mögliche Abgaben, Ruf, Währung.
- **T4 Einstellungen:** Liste der Quests, Rufgrenze je Fraktion, feste Belohnung, Automatisch beim Ansprechen.

Umsetzung T3 und T4 (0.4.0): Die Fraktion kommt aus der Rufmeldung im Chat nach der ersten Abgabe, die ID dazu sucht Tribute einmal in der Ruf-Liste. Die Belohnung (Währung oder Gegenstand) liest es im Belohnungsfenster. Belohnungen zur Wahl kennt es erst nach dem ersten Halt „Belohnung wählen“, danach lassen sie sich in den Einstellungen fest einstellen. Die Rufgrenze gilt je Fraktion für alle ihre Quests. Die optionale Stopp-Regel „gewünschte Menge Abgaben“ aus Abschnitt 5 ist noch nicht gebaut.

## 9. Offene Fragen an KarloDerBaer

1. (geklärt) Knopf und Taste als Standard, vollautomatisch nur als Schalter.
2. (geklärt) Freigabe durch „Merken“ nach der ersten Abgabe von Hand.
3. Soll das Modul auch einfache Gesprächsoptionen vor der Quest wählen (z. B. „Ich habe Ware dabei“), falls ein NPC so etwas hat?
4. Gibt es außer Marcy Baker und Dokimi weitere NPC in Forever, die du damit nutzen willst?
