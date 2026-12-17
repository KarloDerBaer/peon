-- Peon_Profession - CodexData.lua
-- Rezepte und Sammelgebiete fuer den Codex. Nur Nummern, Namen liefert das Spiel (C_Item, C_Spell, C_Map).
-- Ab 0.12.0 (KarloDerBaer, 17.12.2026): Die Guides zum Leveln sind entfernt. Aus ihren Routen (frueher Routes.lua)
-- bleiben nur die Daten, die der Codex zeigt, ohne Mengen und Reihenfolge zum Leveln.
--
-- Grundlage: "Profession Leveling Guide" 2.7.2 von icêheal (MIT-Lizenz, Text unten), einmal umgewandelt mit
-- tools/plg_convert.lua am 14.11.2026, danach von Hand gepflegt.
--
--   ns.CodexRecipes[Beruf] = { { skill, item, spell, mats } }
--       skill  Stufe, ab der das Rezept im frueheren Guide stand (Richtwert, wenn ns.Learn nichts weiss)
--       item   Ergebnis-Gegenstand (itemID), spell = Rezept (Zauber-ID, bei Verzauberungen ohne Gegenstand)
--       mats   Material je Herstellung { itemID, Menge, ... }
--   ns.CodexGather[Beruf] = { { skill, items, A, H } }   was man ab dieser Stufe sammelt, A / H = Gebiete (uiMapID)
--   ns.Learn[Zauber-ID] = { skill, src }                  Stufe zum Lernen, Quelle (t Lehrer, v Haendler, d Beute, q Quest, m Muster)
--
-- MIT License, Copyright (c) 2026 icêheal
-- Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
-- documentation files (the "Software"), to deal in the Software without restriction, including without limitation
-- the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to
-- permit persons to whom the Software is furnished to do so, subject to the following conditions:
-- The above copyright notice and this permission notice shall be included in all copies or substantial portions of
-- the Software.
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO
-- THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF
-- CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS
-- IN THE SOFTWARE.

local ADDON_NAME, ns = ...

ns.CodexRecipes = {
    [171] = {   -- Alchimie
        { skill = 1, spell = 1245246, mats = { 2447, 1, 3371, 1 } },
        { skill = 10, item = 5997, mats = { 765, 1, 2447, 1, 3371, 1 } },
        { skill = 55, item = 3382, spell = 3170, mats = { 2447, 1, 2449, 2, 3371, 1 } },
        { skill = 60, item = 2458, mats = { 2449, 2, 2447, 1, 3371, 1 } },
        { skill = 100, item = 3383, mats = { 785, 1, 2450, 2, 3371, 1 } },
        { skill = 135, spell = 3177, mats = { 3355, 1, 3820, 1, 3372, 1 } },
        { skill = 140, item = 3385, mats = { 785, 1, 3820, 1, 3371, 1 } },
        { skill = 185, item = 8949, mats = { 3820, 1, 3821, 1, 3372, 1 } },
        { skill = 210, item = 8951, spell = 17554, mats = { 3355, 1, 3821, 1, 3372, 1 } },
        { skill = 230, item = 9149, spell = 11459, mats = { 3575, 4, 9262, 1, 8831, 4, 4625, 4 } },
        { skill = 231, item = 9154, mats = { 8836, 1, 8925, 1 } },
        { skill = 250, item = 9187, mats = { 8838, 1, 3821, 1, 8925, 1 } },
        { skill = 265, item = 13443, mats = { 8838, 2, 8839, 2, 8925, 1 } },
    },
    [164] = {   -- Schmiedekunst
        { skill = 1, item = 2862, mats = { 2835, 1 } },
        { skill = 30, item = 3470, mats = { 2835, 2 } },
        { skill = 55, item = 2857, mats = { 2840, 10 } },
        { skill = 85, item = 2854, mats = { 2840, 10, 3470, 3 } },
        { skill = 90, item = 2865, mats = { 2841, 6 } },
        { skill = 125, spell = 9985 },
        { skill = 150, item = 11128, mats = { 3577, 1, 3478, 2 } },
        { skill = 155, item = 3842, mats = { 3575, 8, 3486, 1, 2605, 1 } },
        { skill = 165, item = 3835, mats = { 3575, 6, 2605, 1 } },
        { skill = 190, item = 6040, mats = { 3859, 5, 3486, 2 } },
        { skill = 200, item = 7966, mats = { 7912, 4 } },
        { skill = 210, item = 7919, mats = { 3860, 6, 4338, 4 } },
        { skill = 225, item = 7922, mats = { 3859, 14, 7966, 1 } },
        { skill = 235, item = 7931, mats = { 3860, 10, 4338, 6 } },
        { skill = 250, item = 12404, mats = { 12365, 1 } },
        { skill = 260, item = 12406, mats = { 12359, 12, 11186, 4 } },
        { skill = 270, item = 12408, mats = { 12359, 12, 11184, 4 } },
        { skill = 275, item = 12425, mats = { 12359, 20, 7910, 1 } },
        { skill = 290, item = 12409, mats = { 12359, 20, 8170, 8, 11185, 4 } },
    },
    [333] = {   -- Verzauberkunst
        { skill = 1, spell = 7418, mats = { 247786, 1 } },
        { skill = 24, spell = 7428, mats = { 10938, 1 } },
        { skill = 90, spell = 7771, mats = { 10940, 2 } },
        { skill = 110, spell = 7748, mats = { 10940, 1, 10938, 1 } },
        { skill = 120, spell = 7788, mats = { 10940, 1, 10938, 1, 10978, 1 } },
        { skill = 130, spell = 7745, mats = { 10940, 1, 10978, 1 } },
        { skill = 150, spell = 7861, mats = { 6371, 1, 10998, 1 } },
        { skill = 155, spell = 13501, mats = { 11083, 1 } },
        { skill = 170, spell = 13607, mats = { 11082, 1 } },
        { skill = 185, spell = 13642, mats = { 11134, 1 } },
        { skill = 200, spell = 13661, mats = { 11137, 1 } },
        { skill = 205, spell = 13663, mats = { 11134, 1 } },
        { skill = 225, spell = 13746, mats = { 11137, 1 } },
        { skill = 230, spell = 13822, mats = { 11174, 1 } },
        { skill = 250, spell = 13917, mats = { 11175, 1 } },
        { skill = 255, spell = 13935, mats = { 11175, 1 } },
        { skill = 285, spell = 13943, mats = { 11178, 1, 11175, 1 } },
        { skill = 297, spell = 20024, mats = { 16203, 2, 16202, 1 } },
    },
    [202] = {   -- Ingenieurskunst
        { skill = 1, item = 4357, mats = { 2835, 1 } },
        { skill = 30, item = 4359, mats = { 2840, 1 } },
        { skill = 50, item = 6219, mats = { 2840, 6 } },
        { skill = 51, item = 4360, mats = { 2840, 1, 4359, 1, 4357, 2, 2589, 1 } },
        { skill = 75, item = 4364, mats = { 2836, 1 } },
        { skill = 90, item = 4365, mats = { 4364, 3, 2589, 1 } },
        { skill = 100, item = 4404, mats = { 2842, 1 } },
        { skill = 105, item = 4371, mats = { 2841, 2, 2880, 1 } },
        { skill = 125, item = 4406, mats = { 4371, 1, 1206, 1 } },
        { skill = 135, item = 4377, mats = { 2838, 1 } },
        { skill = 140, item = 4375, mats = { 2841, 2, 2592, 1 } },
        { skill = 150, item = 4382, mats = { 2841, 2, 2319, 1, 2592, 1 } },
        { skill = 160, item = 4384, mats = { 4382, 1, 4375, 1, 4377, 2, 2592, 2 } },
        { skill = 175, item = 10498, mats = { 3859, 4 } },
        { skill = 176, item = 10505, mats = { 7912, 2 } },
        { skill = 195, item = 10559, mats = { 3860, 3 } },
        { skill = 200, item = 10560, mats = { 3860, 1, 4338, 1, 10505, 1 } },
        { skill = 215, item = 10561, mats = { 3860, 3 } },
        { skill = 238, item = 10562, mats = { 10561, 2, 10560, 1, 10505, 2 } },
        { skill = 250, item = 15992, mats = { 12365, 2 } },
        { skill = 260, item = 15994, mats = { 12359, 3, 14047, 1 } },
        { skill = 285, item = 15997, mats = { 12359, 2, 15992, 1 } },
    },
    [165] = {   -- Lederverarbeitung
        { skill = 1, item = 2318, mats = { 2934, 3 } },
        { skill = 30, item = 2304, mats = { 2318, 1 } },
        { skill = 45, item = 4231, mats = { 783, 1, 4289, 1 } },
        { skill = 55, item = 4239, mats = { 2318, 3, 2320, 2 } },
        { skill = 85, item = 4246, mats = { 2318, 6, 2320, 2 } },
        { skill = 100, item = 4249, mats = { 4246, 1, 4233, 1, 2321, 2, 4340, 1 } },
        { skill = 120, item = 4251, mats = { 2319, 4, 4233, 1, 2321, 1 } },
        { skill = 125, item = 4234, mats = { 2319, 5 } },
        { skill = 134, item = 4236, mats = { 4235, 1, 4289, 3 } },
        { skill = 137, item = 4265, mats = { 4234, 5, 2320, 1 } },
        { skill = 150, item = 5964, mats = { 4234, 8, 4236, 1, 2321, 2 } },
        { skill = 190, item = 5966, mats = { 4234, 4, 4236, 1, 4291, 1 } },
        { skill = 200, item = 8173, mats = { 4304, 5, 4291, 1 } },
        { skill = 220, item = 8176, mats = { 4304, 5, 4291, 2 } },
        { skill = 230, item = 8193, mats = { 4304, 14, 4291, 4 } },
        { skill = 250, item = 15564, mats = { 8170, 5 } },
        { skill = 260, item = 15083, mats = { 8170, 8, 2325, 1, 14341, 1 } },
        { skill = 290, item = 15086, mats = { 8170, 12, 2325, 1, 14341, 1 } },
    },
    [197] = {   -- Schneidern
        { skill = 1, item = 2996, mats = { 2589, 2 } },
        { skill = 45, item = 7026, mats = { 2996, 1, 2320, 1 } },
        { skill = 60, item = 2997, mats = { 2592, 3 } },
        { skill = 70, item = 2584, mats = { 2997, 1, 2321, 1 } },
        { skill = 85, item = 4314, mats = { 2997, 3, 2321, 2 } },
        { skill = 125, item = 4245 },
        { skill = 160, item = 7050, mats = { 4305, 3, 2321, 2 } },
        { skill = 170, item = 4334, mats = { 4305, 3, 2321, 1, 2324, 2 } },
        { skill = 175, item = 4339, mats = { 4338, 5 } },
        { skill = 185, item = 7058, mats = { 4305, 4, 2321, 2, 2604, 2 } },
        { skill = 205, item = 7062, mats = { 4305, 4, 4291, 2, 2604, 2 } },
        { skill = 215, item = 10056, mats = { 4339, 1, 8343, 1, 6261, 1 } },
        { skill = 220, item = 10003, mats = { 4339, 2, 8343, 2 } },
        { skill = 230, item = 10024, mats = { 4339, 3, 8343, 2 } },
        { skill = 250, item = 14048, mats = { 14047, 5 } },
        { skill = 260, item = 13856, mats = { 14048, 3, 14341, 1 } },
        { skill = 280, item = 13863, mats = { 14048, 4, 8170, 4, 14341, 1 } },
    },
    [185] = {   -- Kochkunst
        { skill = 1, item = 6290, mats = { 6291, 1 } },
        { skill = 50, item = 4592, mats = { 6289, 1 } },
        { skill = 110, item = 4593, mats = { 6308, 1 } },
        { skill = 150, item = 4593, mats = { 6308, 1 } },
        { skill = 175, item = 8364, mats = { 8365, 1 } },
        { skill = 225, item = 6887, mats = { 4603, 1 } },
        { skill = 275, item = 13934, mats = { 13893, 1, 2692, 1, 3713, 1 } },
    },
    [129] = {   -- Erste Hilfe
        { skill = 1, item = 1251, mats = { 2589, 1 } },
        { skill = 40, item = 2581, mats = { 2589, 2 } },
        { skill = 80, item = 3530, mats = { 2592, 1 } },
        { skill = 115, item = 3531, mats = { 2592, 2 } },
        { skill = 150, item = 6450, mats = { 4306, 1 } },
        { skill = 180, item = 6451, mats = { 4306, 2 } },
        { skill = 210, item = 8544, mats = { 4338, 1 } },
        { skill = 240, item = 8545, mats = { 4338, 2 } },
        { skill = 260, item = 14529, mats = { 14047, 1 } },
        { skill = 290, item = 14530, mats = { 14047, 2 } },
    },
    [186] = {   -- Bergbau (Verhuetten)
        { skill = 1, item = 2840, spell = 2657, mats = { 2770, 1 } },
        { skill = 65, item = 3576, spell = 3304, mats = { 2771, 1 } },
        { skill = 65, item = 2841, spell = 2659, mats = { 2840, 1, 3576, 1 } },
        { skill = 75, item = 2842, spell = 2658, mats = { 2775, 1 } },
        { skill = 125, item = 3575, spell = 3307, mats = { 2772, 1 } },
        { skill = 155, item = 3577, spell = 3308, mats = { 2776, 1 } },
        { skill = 175, item = 3860, spell = 10097, mats = { 3858, 1 } },
        { skill = 230, item = 6037, spell = 10098, mats = { 7911, 1 } },
        { skill = 250, item = 12359, spell = 16153, mats = { 10620, 1 } },
    },
}

ns.CodexGather = {
    [186] = {   -- Bergbau (Verhuetten)
        { skill = 1, items = { 2770 }, A = { 1429, 1426, 1436, 1432 }, H = { 1411, 1412, 1420, 1413 } },
        { skill = 65, items = { 2771, 2775 }, A = { 1440, 1437 }, H = { 1440, 1437 } },
        { skill = 125, items = { 2772, 2776 }, A = { 1418, 1445, 1446, 1444, 1427 }, H = { 1418, 1445, 1446, 1444, 1427 } },
        { skill = 175, items = { 3858, 7911, 11370 }, A = { 1444, 1449, 1452, 1447, 1428 }, H = { 1444, 1449, 1452, 1447, 1428 } },
        { skill = 245, items = { 10620 }, A = { 1451, 1449, 1452 }, H = { 1451, 1449, 1452 } },
    },
    [182] = {   -- Kraeuterkunde
        { skill = 1, items = { 2447, 765 }, A = { 1429, 1426, 1438 }, H = { 1411, 1412, 1420 } },
        { skill = 25, items = { 2449 }, A = { 1429, 1426, 1436, 1432 }, H = { 1411, 1412, 1420, 1413 } },
        { skill = 50, items = { 785, 2450, 3820 }, A = { 1436, 1432, 1439 }, H = { 1413, 1421 } },
        { skill = 100, items = { 2453, 3355, 3369, 3356 }, A = { 1433, 1437, 1431, 1440 }, H = { 1413, 1442, 1424, 1440 } },
        { skill = 150, items = { 3357, 3818, 3821, 3358, 3819 }, A = { 1417, 1434, 1445, 1435, 1416 }, H = { 1417, 1434, 1445, 1435, 1416 } },
        { skill = 205, items = { 4625, 8831, 8836, 8838, 8839, 8845 }, A = { 1427, 1418, 1446, 1444, 1425, 1448 }, H = { 1427, 1418, 1446, 1444, 1425, 1448 } },
        { skill = 250, items = { 8846, 13464, 13463, 13465, 13466, 13467 }, A = { 1449, 1448, 1447, 1423, 1422, 1452, 1451 }, H = { 1449, 1448, 1447, 1423, 1422, 1452, 1451 } },
    },
    [393] = {   -- Kuerschnerei
        { skill = 1, items = { 2318 }, A = { 1429, 1438 }, H = { 1412 } },
        { skill = 100, items = { 2319, 2318 }, A = { 1442, 1437 }, H = { 1434, 1417 } },
        { skill = 165, items = { 4234, 4304 }, A = { 1446, 1444 }, H = { 1446, 1444, 1448 } },
        { skill = 225, items = { 8170 }, A = { 1449, 1423, 1452 }, H = { 1449, 1423, 1452 } },
    },
}

-- Forever-Rezepte: Stufe zum Lernen, Quelle (t Lehrer, v Haendler, d Beute, q Quest, m Muster)
ns.Learn = {
    [3170] = { skill = 15, src = "t" },
    [3177] = { skill = 130, src = "t" },
    [7418] = { skill = 20, src = "t" },
    [7428] = { skill = 24, src = "t" },
    [7745] = { skill = 100, src = "t" },
    [7748] = { skill = 60, src = "t" },
    [7771] = { skill = 70, src = "t" },
    [7861] = { skill = 125, src = "t" },
    [11459] = { skill = 225, src = "v" },
    [13501] = { skill = 130, src = "t" },
    [13607] = { skill = 145, src = "t" },
    [13642] = { skill = 165, src = "t" },
    [13661] = { skill = 180, src = "t" },
    [13663] = { skill = 185, src = "t" },
    [13746] = { skill = 205, src = "t" },
    [13822] = { skill = 210, src = "t" },
    [13917] = { skill = 230, src = "t" },
    [17554] = { skill = 265, src = "t" },
    [1245246] = { skill = 10, src = "t" },
    -- ab 0.4.0: Verhuetten
    [2657] = { skill = 1, src = "t" },
    [3304] = { skill = 65, src = "t" },
    [2659] = { skill = 65, src = "t" },
    [2658] = { skill = 75, src = "t" },
    [3307] = { skill = 125, src = "t" },
    [3308] = { skill = 155, src = "t" },
    [10097] = { skill = 175, src = "t" },
    [10098] = { skill = 230, src = "t" },
    [16153] = { skill = 250, src = "t" },
}
