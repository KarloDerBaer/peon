'use strict';
// Peon Manager - Gegenseite (ab 0.66.0, KarloDerBaer 23.12.2026): Das Haus der anderen Fraktion braucht nur der Markttausch,
// und der liest dort den neuesten Stand und den guenstigsten Preis je Tag (compare.js, hoechstens 14 Tage). Absatz,
// Verkaufspreise, Chancen, Prognosen, Muster und Stabilitaet rechnet und speichert der Manager dafuer nicht mehr.
// Gegenseite ist ein Markt, aus dem das Spiel nie etwas geschickt hat, waehrend es aus dem Haus der eigenen Fraktion
// desselben internen Namens schon Daten geschickt hat. Kommt spaeter ein Scan von dort, zaehlt der Markt wieder voll.

const { parseKey } = require('./markets');

const OTHER = { Alliance: 'Horde', Horde: 'Alliance' };
const LIGHT_SNAP_S = 86400;   // Kennzahlen je Stand mindestens so lange, danach ein Wert je Tag (item_hour, Stunde = Beginn des Tages)
const LIGHT_DAYS = 14;        // so viele Tageswerte (compare.LONG)

// Set der Marktnummern
function lightMarkets(db) {
  const out = new Set();
  const all = db.prepare('SELECT id, key FROM markets').all();
  if (all.length < 2) return out;
  const m = db.prepare("SELECT value FROM meta WHERE key = 'gameMarkets'").get();
  const game = new Set((m && JSON.parse(m.value)) || []);
  const scan = db.prepare("SELECT 1 FROM snapshots WHERE market_id = ? AND art <> 'api' LIMIT 1");
  const hist = db.prepare('SELECT 1 FROM hist WHERE market_id = ? LIMIT 1');
  const played = (x) => game.has(x.key) || !!scan.get(x.id) || !!hist.get(x.id);
  const byKey = new Map(all.map((x) => [x.key, x]));
  for (const x of all) {
    const k = parseKey(x.key);
    if (!OTHER[k.faction]) continue;
    const home = byKey.get(`${k.realm} / ${OTHER[k.faction]}`);
    if (home && !played(x) && played(home)) out.add(x.id);
  }
  return out;
}

// Beginn des Tages in Ortszeit: Tage zaehlt der Manager so (broker.dayOf), sonst fiele die Zeit um Mitternacht in den falschen Tag
function dayStart(t) {
  const d = new Date(t * 1000);
  return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime() / 1000;
}
const dayHour = (t) => dayStart(t) / 3600;
const lightSnapCut = (now) => dayStart(now - LIGHT_SNAP_S);      // aeltere Staende werden zu Tageswerten
const lightDayCut = (now) => dayStart(now - LIGHT_DAYS * 86400);  // aeltere Tageswerte fallen weg

module.exports = { lightMarkets, lightSnapCut, lightDayCut, dayHour, LIGHT_DAYS };
