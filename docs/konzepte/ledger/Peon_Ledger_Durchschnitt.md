# Peon_Ledger: Durchschnittskosten statt Posten

Abgestimmt mit KarloDerBaer am 16.12.2026 nach der Besprechung der Zahlen in Broker und Ledger (Obsidian-Canvas Broker und Ledger). Umgesetzt: Bauabschnitt 1 in Ledger 0.20.0, Bauabschnitt 2 in Ledger 0.21.0, Bauabschnitt 3 in Ledger 0.22.0, Bauabschnitt 4 in Broker 0.188.0 mit Ledger 0.23.0.

## 1. Ziel

Jede Zahl zu Kosten und Gewinn soll an jeder Stelle gleich gerechnet werden und sich in einem Satz erklären lassen. Bisher widersprachen sich Tooltip, Verkaufen, Post und Buch, weil sie verschiedene Grundlagen nutzten.

## 2. Was bisher nicht stimmte

Beispiel Unverwüstliches Leder (16.12.2026):

- Der Tooltip zeigte die Kosten des nächsten Stücks (10s 43c, neueste zuerst) und daneben den Durchschnitt (2s 42c).
- Verkaufen rechnete den Gewinn mit dem Durchschnitt des Charakters.
- Post und Buch nahmen die Stücke, die beim Verkauf tatsächlich abgingen. Stücke ohne bekannte Kosten zählten als Beute, ihr Erlös nicht als Gewinn. So zeigte die Post bei 37g 48s Erlös nur 14s 57c Gewinn.
- Bestand (Taschen, Bank, Post) und Kostenrechnung (Posten) liefen auseinander. Es gab Kosten bei Bestand 0, und die offene Gebühr je Stück wurde durch die Zahl der Posten geteilt statt durch den Bestand.
- Die Einzahlung einer laufenden Auktion stand als „offene Gebühr“ im Tooltip, obwohl sie mit dem Verkauf zurückkommt. Verkaufen zog sie deshalb nicht ab.

## 3. Entscheidungen (KarloDerBaer, 16.12.2026)

- **A. Durchschnittskosten je Charakter** statt Posten. Die Einstellung „Reihenfolge“ (neueste oder älteste zuerst) entfällt.
- **B. Bestand 0 heißt Kosten 0.** Liegt nichts mehr da, sind Kosten und offene Gebühren weg. Ein Rest wird als Verlust gebucht.
- **C. Gewinn heißt Erlös minus Kosten**, an jeder Stelle gleich. Beute kostet 0, ihr Erlös zählt voll als Gewinn. Handel und Beute werden nur noch im Buch getrennt gezeigt.
- **D. Einstellgebühren werden erst zu Kosten, wenn sie verloren sind**, also bei Ablauf oder Abbruch. Eine laufende Einzahlung steht als „in laufenden Auktionen“.
- **Verlorene Einstellgebühren gehen in die Kosten des Gegenstands** (Abschnitt 5). Die Zeile „Offene Gebühren“ entfällt.
- **Das Buch wird rückwirkend neu gerechnet** (Abschnitt 8).
- Nicht dabei: die Rechnung jeder Zahl im Tooltip (Vorschlag E).

## 4. Rechenmodell

Je Charakter und Gegenstand führt Ledger einen **Bestand mit Kosten**:

| Feld | Bedeutung |
|---|---|
| `n` | Stück |
| `k` | Kosten aller Stücke zusammen (Kupfer) |
| `b` | davon Beute in Stück (Beute, Quest, Startbestand, ohne Herkunft) |
| `a` | davon Kosten aus Käufen im Auktionshaus (für das Buch) |
| `hf`, `hn` | Stück aus Käufen im eigenen und im neutralen Haus (Markttausch) |
| `s` | Stück aus dem Startbestand |

**Durchschnitt** = `k / n`. Diese eine Zahl gilt überall als „Kosten je Stück“.

Gibt ein Vorgang `q` Stück ab, nimmt er von jedem Feld den Anteil `q / n` mit. Beispiel: Bestand 100 Stück, Kosten 5g, davon 40 Beute. Ein Verkauf von 10 Stück nimmt 50s Kosten und 4 Beutestücke mit.

### Vorgänge

| Vorgang | Wirkung |
|---|---|
| Kauf (Auktionshaus, Händler, Nachnahme) | `n` und `k` steigen um Stück und Preis. Auktionshaus: `a` und `hf` oder `hn` |
| Beute, Quest, ohne Herkunft, Startbestand | `n` und `b` steigen, `k` bleibt |
| Herstellen | Die Zutaten geben ihren Anteil ab. Das Ergebnis bekommt deren Kosten. Beuteanteil nach Marktwert wie bisher |
| Post an eigenen Twink | Anteil wandert mit allen Feldern zum Empfänger, liegt bis zum Abholen bei ihm unter „Unterwegs“ |
| Verkauf | Anteil geht ab, Gewinn = Erlös − Anteil von `k` |
| Verbrauch, Zerstören, Post an andere, Handel | Anteil geht ab, Kosten zählen als Verbrauch |
| Abweichung der Kontrollrechnung | mehr: wie Beute. Weniger: Anteil geht ab |

### Bestand 0 (B)

Fällt `n` auf 0, setzt Ledger alle Felder des Gegenstands auf 0. Ein Rest von `k` (darin auch verlorene Gebühren) wird als Verlust gebucht (Handelsgewinn im Buch). Zusätzlich prüft die Kontrollrechnung beim Einloggen: Steht im Bestand des Charakters 0, die Kostenrechnung hat aber noch Stück, gleicht eine Abweichung das aus.

## 5. Gebühren (D)

- **Eingestellt:** Die Einzahlung ist bezahlt, gehört aber noch zur laufenden Auktion. Ledger merkt sie je Gegenstand als „in laufenden Auktionen“.
- **Verkauft:** Die Einzahlung kommt mit dem Erlös zurück. Sie ist weder Kosten noch Gewinn.
- **Abgelaufen oder abgebrochen:** Die Einzahlung und die Abbruchkosten sind verloren. Sie kommen in die Kosten `k` des Gegenstands, der Durchschnitt steigt. Ist kein Bestand mehr da, sind sie sofort Verlust. Eine eigene Zeile „Offene Gebühren“ gibt es nicht mehr.
- Abbruchkosten ohne bekannten Gegenstand bleiben eine Ausgabe im Buch.
- Der Anteil des Auktionshauses ist schon im Erlös abgezogen und bleibt eine eigene Zeile im Buch.

## 6. Gewinn überall gleich (C)

Gewinn eines Verkaufs = Erlös nach Anteil − Kosten der verkauften Stücke (Durchschnitt mal Stück). Verlorene Gebühren stecken schon in den Kosten.

| Ort | Bisher | Neu |
|---|---|---|
| Ledger-Tooltip | nächstes Stück und Ø, offene Gebühren | Kosten je Stück (Ø), Bestand. Einzahlung laufender Auktionen nur, wenn es eine gibt |
| Broker, Verkaufen | Ø des Charakters, offene Gebühren je Stück | Ø des Charakters, keine eigenen Gebühren mehr |
| Peon Post | nur Handelsteil | voller Gewinn |
| Broker, Auktionen „Heute“ | eigene Summe beim Verkauf | Summe der Gewinne aus Ledger, sonst wie bisher |
| Buch | Handelsgewinn und Verkauf Beute | Gewinn gesamt, darunter aufgeteilt in Handel und Beute |

## 7. Schnittstellen

- `mod:Cost(id, char)` bleibt mit vier Werten. Der erste Wert (bisher nächstes Stück) ist jetzt auch der Durchschnitt. So rechnen Broker und Profession ohne Änderung mit der neuen Zahl.
- `mod:OpenFee` liefert nichts mehr (nil), weil verlorene Gebühren in den Kosten stecken. Broker kommt damit schon heute zurecht.
- `mod:HouseLots` liefert `hf` und `hn` statt Summen über Posten.
- Die Kern-API von Peon ändert sich nicht.

## 8. Übergang

Ledger rechnet die Kosten durch Nachspielen aller gespeicherten Bewegungen (90 Tage, ältere als Wochensummen). Mit dem neuen Rechenmodell gilt der Durchschnitt also auch rückwirkend, ohne die Daten umzuschreiben. Die Zahlen im Buch für vergangene Tage ändern sich dadurch einmal (KarloDerBaer einverstanden). Der gespeicherte Stand älterer Wochen (`lotBase`) wird einmal in die neue Form umgerechnet: Posten zusammengezählt zu `n`, `k`, `b`, `a`, `hf`, `hn`, `s`.

## 9. Bauabschnitte

1. Rechenmodell in `Cost.lua` (Bestand mit Kosten statt Posten), Bestand 0, Übergang von `lotBase`, Tests mit dem Leder-Beispiel.
2. Gebühren nach D, verlorene Gebühren in die Kosten.
3. Gewinn überall gleich: Tooltip, Peon Post, Buch. Einstellung Reihenfolge entfernen.
4. Broker: Verkaufen und Auktionen „Heute“ mit dem Gewinn aus Ledger, `HouseLots` für den Markttausch prüfen.

## 10. Offene Fragen

Keine. Beide Fragen sind beantwortet (Abschnitt 3).
