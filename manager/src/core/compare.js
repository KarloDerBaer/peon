'use strict';
// Peon Manager - Marktvergleich mit dem neutralen Auktionshaus (ab Manager 0.50.0, Konzept
// docs/konzepte/broker/Peon_Broker_Marktvergleich.md, Abschnitt 3). Je Paar Heimat und Neutral desselben Regelsatzes:
// in einem Haus kaufen, im anderen verkaufen. Grundlage sind die Stundenwerte (item_hour) und der Absatz je Tag (sales_day).
//
// Je Gegenstand und Richtung:
//   Kaufpreis      Median der Tageswerte des guenstigsten Preises in der Quelle
//   Verkaufspreis  Median der Verkaufspreise je Tag im Ziel, hoechstens der uebliche guenstigste Preis im Ziel
//   Netto          Verkaufspreis x (1 - Anteil Ziel) - Kaufpreis
//   Absatz         verkaufte Stueck je Tag im Ziel (Mittel ueber die Tage mit Absatzdaten im Markt)
//   Vorrat         Angebot im Ziel geteilt durch Absatz, also Tage bis alles weg ist
//   Bestaendigkeit Anteil der Tage, an denen Netto ueber null lag
//   Menge          eigener Anteil am Absatz x Haltedauer, hoechstens das uebliche Angebot in der Quelle
// Gewinn je Tag = Netto x Absatz x eigener Anteil, Bewertung = Gewinn je Tag x Bestaendigkeit x Abschlag fuer vollen Zielmarkt.

const DEFAULTS = {
  days: 7,          // Zeitraum (3, 7 oder 14)
  share: 0.1,       // eigener Anteil am Absatz (KarloDerBaer 20.11.2026: deutlich kleiner als ein Drittel)
  hold: 1,          // Haltedauer in Tagen (KarloDerBaer 20.11.2026: kuerzer als 3 Tage)
  minPct: 0.2,      // Spanne mindestens 20 %
  minNet: 1000,     // Netto mindestens 10 Silber je Stueck
  minSales: 1,      // Absatz im Ziel mindestens 1 Stueck am Tag
  minCons: 0.5,     // Bestaendigkeit mindestens 50 %
  cutN: 0.15,       // Anteil des neutralen Hauses, solange Broker ihn nicht gemessen hat (KarloDerBaer 20.11.2026)
  top: 10,          // ab 0.51.0: so viele Chancen gehen an Broker (KarloDerBaer 20.11.2026, einstellbar)
};
const CHOICES = { days: [3, 7, 14] };
const LIMITS = { share: [0.01, 1], hold: [0.25, 14], minPct: [0, 5], minNet: [0, 1e9], minSales: [0, 1e6], minCons: [0, 1], cutN: [0, 0.5], top: [1, 100] };   // ab 0.63.0 ohne Pakete
const CUT_HOME = 0.05;
const SUPPLY_OK = 3;       // bis 3 Tage Vorrat im Ziel kein Abschlag
const SUPPLY_MAX = 10;     // ab 10 Tagen Vorrat keine Chance
const GREEN_CONS = 0.7;    // gruen ab 70 % Bestaendigkeit und hoechstens SUPPLY_OK Tage Vorrat
const BROKER_MAX = 150;    // bis 0.50.x: so viele Chancen je Richtung gingen an Broker (ab 0.51.0 rules.top fuer beide zusammen)
// ab 0.51.0 (KarloDerBaer 20.11.2026): Langzeitwerte ueber 14 Tage fliessen in die Bewertung ein
const LONG = 14;           // Tage fuer die Langzeitwerte
const TREND_MIN = 0.6, TREND_MAX = 1.2;   // Faktor fuer einen schrumpfenden oder wachsenden Unterschied
// ab 0.52.0: Einstellgebuehr wie im Spiel (Broker Data.lua D.Deposit): 5 % vom Haendlerpreis je Stueck, abgerundet, mal 4
// fuer 8 Std. Im neutralen Haus gemessen gleich hoch (20.11.2026: 20 Seidenstoff 1s 50c, wie 17 Stueck 1s 27c im eigenen).
// Sie kommt beim Verkauf zurueck. Verloren ist sie fuer jedes abgelaufene Angebot: je Verkauf (1 / Absatzquote - 1) mal.
const DEP_PCT = 0.05, DEP_FACTOR = 4, RATE_MIN = 0.2;
// ab 0.52.0 (KarloDerBaer 20.11.2026): Luecke im Ziel. Der Gegenstand verkauft sich dort, steht aber gerade nicht im Angebot
// oder hatte im Zeitraum keinen Preis. Verkaufspreis = Median der echten Verkaufspreise ueber LONG Tage, mindestens GAP_DAYS
// Tage mit Verkaeufen.
const GAP_DAYS = 3;

// Verlust an Einstellgebuehren je verkauftem Stueck (Kupfer)
function depositLoss(vendor, rate) {
  if (!(vendor > 0) || rate == null) return 0;
  const dep = Math.floor(vendor * DEP_PCT) * DEP_FACTOR;
  return dep * (1 / Math.max(RATE_MIN, rate) - 1);
}

// Regeln aus den Einstellungen, auf erlaubte Werte gebracht
function rules(r) {
  const out = { ...DEFAULTS };
  for (const k of Object.keys(DEFAULTS)) {
    const v = r ? Number(r[k]) : NaN;
    if (!Number.isFinite(v)) continue;
    if (CHOICES[k]) { if (CHOICES[k].includes(v)) out[k] = v; continue; }
    const [lo, hi] = LIMITS[k];
    out[k] = Math.min(hi, Math.max(lo, v));
  }
  return out;
}

function median(list) {
  const a = list.filter((x) => Number.isFinite(x)).sort((x, y) => x - y);
  if (!a.length) return null;
  const m = a.length >> 1;
  return a.length % 2 ? a[m] : (a[m - 1] + a[m]) / 2;
}

// Tageswerte eines Markts ohne Zwischenspeicher (Tests, Notfall): Map key -> Map day -> { min, qty }
function dayPrices(db, mid, fromDay) {
  const out = new Map();
  const add = (k, d, min, qty) => {
    let m = out.get(k);
    if (!m) { m = new Map(); out.set(k, m); }
    const x = m.get(d) || { s: 0, n: 0, qty: 0, t: 0 };
    x.s += min; x.n++; x.qty = qty; m.set(d, x);
  };
  for (const r of db.prepare("SELECT item_key AS k, t, min, qty FROM item_snap WHERE market_id = ? AND t >= ? AND source = 'scan' AND min > 0 ORDER BY t").iterate(mid, fromDay * 86400)) {
    add(r.k, Math.floor(r.t / 86400), r.min, r.qty || 0);
  }
  for (const [, m] of out) for (const [d, x] of m) m.set(d, { min: x.s / x.n, qty: x.qty });
  return out;
}

// Angebot im letzten Stand ohne Zwischenspeicher: Map key -> { t, min, qty }
function lastStand(db, mid) {
  const out = new Map();
  const s = db.prepare("SELECT sid, t FROM snapshots WHERE market_id = ? AND source = 'scan' ORDER BY t DESC LIMIT 1").get(mid);
  if (!s) return out;
  for (const r of db.prepare('SELECT item_key AS k, min, qty FROM item_snap WHERE sid = ?').iterate(s.sid)) {
    if (r.min > 0 && r.qty > 0) out.set(r.k, { t: s.t, min: r.min, qty: r.qty });
  }
  return out;
}

// Nur Angebote aus den letzten 3 Std. vor dem neuesten Stand zaehlen als aktuell
function freshOnly(last) {
  let top = 0;
  for (const x of last.values()) if (x.t > top) top = x.t;
  const out = new Map();
  for (const [k, x] of last) if (x.t >= top - 3 * 3600 && x.min > 0) out.set(k, x);
  return { t: top || null, items: out };
}

// Absatz eines Markts: { days (Tage mit Daten), items: Map key -> Map day -> { sold, expired, px } }
function daySales(db, mid, fromDay) {
  const items = new Map();
  const days = new Set();
  for (const r of db.prepare('SELECT item_key AS k, day AS d, sold, expired, value FROM sales_day WHERE market_id = ? AND day >= ?').iterate(mid, fromDay)) {
    days.add(r.d);
    let m = items.get(r.k);
    if (!m) { m = new Map(); items.set(r.k, m); }
    m.set(r.d, { sold: r.sold || 0, expired: r.expired || 0, px: r.sold > 0 && r.value > 0 ? r.value / r.sold : null });
  }
  return { days: days.size, daySet: days, items };
}

// Eine Richtung: kaufen in src, verkaufen in dst. Rueckgabe Werte oder null ohne genug Daten.
// Kurzfristig (Zeitraum der Regeln): Preise, Absatz, Bestaendigkeit. Langfristig (LONG Tage, ab 0.51.0): Bestaendigkeit ueber
// alle Tage (cons14), wie gleichmaessig im Ziel verkauft wird (even = Anteil der Tage mit Verkaeufen) und ob der Unterschied
// waechst oder schrumpft (trend = Gewinn der juengeren Haelfte geteilt durch die aeltere, begrenzt).
// ab 0.60.0 (Obsidian KarloDerBaer 01.12.2026): enemy = { prices, has } des gegnerischen Fraktionshauses. Im neutralen
// Haus kauft nur, wer es dort guenstiger bekommt als im eigenen Haus. Wer bei uns gekauft hat und neutral teurer
// einstellt, verkauft also nur an die andere Fraktion, und die zahlt hoechstens knapp unter ihrem eigenen Preis.
// Mit enemy deckelt direction den Verkaufspreis im Ziel bei (Median des guenstigsten Preises dort) - 1. Ohne Angebote
// des Gegenstands im gegnerischen Haus gibt es keinen Deckel (dort kann niemand kaufen).
function direction(key, src, dst, cutDst, ru, minDays, today, vendor = null, enemy = null) {
  const spAll = src.prices.get(key);
  const dpAll = dst.prices.get(key) || new Map();
  if (!spAll) return null;
  const from = today - ru.days;
  const recent = (m) => new Map([...m].filter(([d]) => d > from));
  const sp = recent(spAll), dp = recent(dpAll);
  if (!sp.size) return null;
  const buy = median([...sp.values()].map((x) => x.min));
  if (!(buy > 0)) return null;
  const dsAll = dst.sales.items.get(key);
  const last = dst.last.items.get(key);
  // ab 0.52.0: Luecke im Ziel (kein Preis im Zeitraum oder gerade kein Angebot), aber echte Verkaeufe ueber LONG Tage
  let gap = !dp.size || !last;
  const pxLong = [];
  if (dsAll) for (const x of dsAll.values()) if (x.px && x.sold >= 0.5) pxLong.push(x.px);
  if (!dp.size && pxLong.length < GAP_DAYS) return null;
  if (gap && pxLong.length < GAP_DAYS) gap = false;
  const dstMin = dp.size ? median([...dp.values()].map((x) => x.min)) : null;
  let sold = 0, expired = 0;
  const pxs = [];
  if (dsAll) for (const [d, x] of dsAll) if (d > from) { sold += x.sold; expired += x.expired; if (x.px) pxs.push(x.px); }
  const soldPx = gap ? median(pxLong) : median(pxs);
  let sell = soldPx ? (gap || !dstMin ? soldPx : Math.min(soldPx, dstMin)) : dstMin;
  // ab 0.64.0 (Obsidian KarloDerBaer 16.12.2026): Der Deckel ist der Median der Tage oder, wenn guenstiger, das juengste
  // Angebot im gegnerischen Haus. Die andere Fraktion vergleicht mit dem, was sie daheim jetzt bekommt. Bis 0.63 galt
  // nur der Median, und nach einem Preisfall dort lag der Verkaufspreis in Neutral weit ueber ihrem Preis.
  // Die Tage der Bestaendigkeit deckelt der Preis des jeweiligen Tages dort, ohne ihn der Median.
  let enemyMin = null, enemyCap = null, ep = null;
  if (enemy) {
    ep = enemy.prices.get(key);
    const er = ep ? [...ep].filter(([d]) => d > from).map(([, x]) => x.min) : [];
    const el = enemy.last && enemy.last.items ? enemy.last.items.get(key) : null;
    if (er.length) enemyMin = median(er);
    if (enemyMin != null) enemyCap = el && el.min > 0 ? Math.min(enemyMin, el.min) : enemyMin;
    if (enemyCap != null) sell = Math.min(sell, enemyCap - 1);
  }
  if (!(sell > 0)) return null;
  const salesDays = [...dst.sales.daySet].filter((d) => d > from).length;
  let perDay = salesDays ? sold / salesDays : 0;
  if (gap && !(perDay > 0)) {   // Luecke: Absatz ueber alle Tage mit Daten
    let s14 = 0;
    if (dsAll) for (const x of dsAll.values()) s14 += x.sold;
    perDay = dst.sales.daySet.size ? s14 / dst.sales.daySet.size : 0;
  }
  const rate = sold + expired > 0 ? sold / (sold + expired) : null;
  const depLoss = depositLoss(vendor, rate);   // ab 0.52.0
  const net = sell * (1 - cutDst) - buy - depLoss;
  // Gewinn je Tag nach Preisen beider Maerkte, Ziel = Verkaufspreis des Tages oder sein guenstigster Preis
  // (ab 0.52.0 ohne Preis im Ziel an diesem Tag der Verkaufspreis des Tages)
  const dayNet = new Map();
  for (const [d, s] of spAll) {
    const t = dpAll.get(d);
    const dx = dsAll && dsAll.get(d);
    let px = null;
    if (t) px = dx && dx.px ? Math.min(dx.px, t.min) : t.min;
    else if (dx && dx.px) px = dx.px;
    if (px == null) continue;
    if (enemyMin != null) {   // ab 0.60.0, ab 0.64.0 mit dem Preis des Tages dort
      const ed = ep && ep.get(d);
      px = Math.min(px, (ed && ed.min > 0 ? ed.min : enemyMin) - 1);
    }
    dayNet.set(d, (px * (1 - cutDst) - s.min - depLoss) / s.min);
  }
  let both = 0, plus = 0;
  for (const [d, v] of dayNet) if (d > from) { both++; if (v > 0) plus++; }
  if (both < minDays) return null;
  const cons = both ? plus / both : 0;
  // Langzeit
  let both14 = 0, plus14 = 0;
  for (const v of dayNet.values()) { both14++; if (v > 0) plus14++; }
  const cons14 = both14 ? plus14 / both14 : cons;
  const mDays = dst.sales.daySet.size;
  let soldDays = 0;
  if (dsAll) for (const x of dsAll.values()) if (x.sold >= 0.5) soldDays++;
  const even = mDays ? Math.min(1, soldDays / mDays) : 0;
  const ds = [...dayNet.keys()].sort((a, b) => a - b);
  let trend = 1;
  if (ds.length >= 4) {
    const half = Math.floor(ds.length / 2);
    const avg = (list) => list.reduce((a, d) => a + dayNet.get(d), 0) / list.length;
    const older = avg(ds.slice(0, half)), newer = avg(ds.slice(half));
    if (older > 0) trend = Math.min(TREND_MAX, Math.max(TREND_MIN, newer / older));
    else if (newer > 0) trend = TREND_MAX;
  }
  const longF = (0.5 + 0.5 * cons14) * (0.5 + 0.5 * even) * trend;
  const stock = last ? last.qty : 0;
  const supply = perDay > 0 ? stock / perDay : (stock > 0 ? Infinity : 0);
  const srcQty = median([...sp.values()].map((x) => x.qty)) || 0;
  const qty = Math.max(1, Math.min(Math.ceil(perDay * ru.share * ru.hold), Math.floor(srcQty) || 1));
  const gainDay = net > 0 ? net * perDay * ru.share : 0;
  const damp = supply <= SUPPLY_OK ? 1 : supply >= SUPPLY_MAX ? 0 : 1 - (supply - SUPPLY_OK) / (SUPPLY_MAX - SUPPLY_OK);
  const score = gainDay * cons * damp * longF;
  const pct = net / buy;
  const why = [];
  if (pct < ru.minPct) why.push('spanne');
  if (net < ru.minNet) why.push('netto');
  if (perDay < ru.minSales) why.push('absatz');
  if (cons < ru.minCons) why.push('bestaendig');
  if (supply >= SUPPLY_MAX) why.push('vorrat');
  const ok = !why.length;
  const light = !ok ? 'red' : cons >= GREEN_CONS && supply <= SUPPLY_OK ? 'green' : 'yellow';
  return { buy: Math.round(buy), sell: Math.round(sell), soldPx: soldPx ? Math.round(soldPx) : null, net: Math.round(net), pct,
    perDay, rate, stock, supply: Number.isFinite(supply) ? supply : null, cons, days: both, plus, qty, gainDay: Math.round(gainDay),
    cons14, days14: both14, plus14, even, trend, longF, gap, depLoss: Math.round(depLoss),
    enemyMin: enemyMin != null ? Math.round(enemyMin) : null, enemyCap: enemyCap != null ? Math.round(enemyCap) : null,
    score: Math.round(score), ok, light, why, dstMin: dstMin != null ? Math.round(dstMin) : null, srcNow: (src.last.items.get(key) || {}).min ?? null, dstNow: last ? last.min : null };
}

// Satz zu einer Chance: "Fraktion kauft fuer 1g 20s, Neutral verkauft im Mittel fuer 2g 10s, 14 am Tag. Unterschied an 6 von 7 Tagen."
function money(c) {
  c = Math.round(c || 0);
  const g = Math.floor(c / 10000), s = Math.floor((c % 10000) / 100), k = c % 100;
  const p = [];
  if (g) p.push(`${g}g`);
  if (s) p.push(`${s}s`);
  if (k || !p.length) p.push(`${k}c`);
  return p.join(' ');
}
function num(v) { return v >= 10 ? String(Math.round(v)) : String(Math.round(v * 10) / 10).replace('.', ','); }
function say(dir, x) {
  const from = dir === 'n' ? 'Fraktion' : 'Neutral', to = dir === 'n' ? 'Neutral' : 'Fraktion';
  const sold = x.soldPx ? `verkauft im Mittel für ${money(x.sell)}` : `bietet ab ${money(x.sell)}`;
  let t = `${from} kauft für ${money(x.buy)}, ${to} ${sold}, ${num(x.perDay)} am Tag. Unterschied an ${x.plus} von ${x.days} Tagen`;
  if (x.days14 > x.days) t += `, über ${x.days14} Tage an ${x.plus14}`;
  if (x.trend != null && x.trend >= 1.1) t += ', wachsend';
  else if (x.trend != null && x.trend <= 0.8) t += ', schrumpfend';
  t += '.';
  if (x.gap) t += ` Im Ziel gerade kein Angebot.`;
  return t;
}

// ab 0.52.0: Verlauf eines Gegenstands in beiden Haeusern fuer das Diagramm im Reiter Neutral.
// Rueckgabe { days: [Tag], home, neutral (guenstigster Preis je Tag, Mittel der Staende), homeSold, neutralSold
// (Mittel der Verkaufspreise je Tag) }, fehlende Werte null
function itemSeries(db, homeId, neutralId, key, now, span = 30) {
  const today = Math.floor((now || Math.floor(Date.now() / 1000)) / 86400);
  const from = today - span;
  const prices = (mid) => {
    const m = new Map();
    for (const r of db.prepare("SELECT t, min FROM item_snap WHERE market_id = ? AND item_key = ? AND t >= ? AND source = 'scan' AND min > 0").iterate(mid, String(key), (from + 1) * 86400)) {
      const d = Math.floor(r.t / 86400);
      const x = m.get(d) || { s: 0, n: 0 };
      x.s += r.min; x.n++; m.set(d, x);
    }
    for (const r of db.prepare("SELECT t, min, n FROM item_hour WHERE market_id = ? AND item_key = ? AND t >= ? AND source = 'scan' AND min > 0").iterate(mid, String(key), (from + 1) * 86400)) {
      const d = Math.floor(r.t / 86400);
      if (m.has(d) && !m.get(d).h) continue;   // Stand des Tages geht vor
      const x = m.get(d) || { s: 0, n: 0, h: true };
      x.s += r.min * (r.n || 1); x.n += r.n || 1; m.set(d, x);
    }
    return m;
  };
  const sold = (mid) => {
    const m = new Map();
    for (const r of db.prepare('SELECT day, sold, value FROM sales_day WHERE market_id = ? AND item_key = ? AND day > ?').iterate(mid, String(key), from)) {
      if (r.sold > 0 && r.value > 0) m.set(r.day, r.value / r.sold);
    }
    return m;
  };
  const hp = prices(homeId), np = prices(neutralId), hs = sold(homeId), ns = sold(neutralId);
  const out = { days: [], home: [], neutral: [], homeSold: [], neutralSold: [] };
  for (let d = from + 1; d <= today; d++) {
    const v = (m) => { const x = m.get(d); return x ? Math.round(x.s / x.n) : null; };
    const w = (m) => (m.has(d) ? Math.round(m.get(d)) : null);
    out.days.push(d); out.home.push(v(hp)); out.neutral.push(v(np)); out.homeSold.push(w(hs)); out.neutralSold.push(w(ns));
  }
  return out;
}

// Ganze Rechnung fuer ein Paar. now in Sekunden. cutN: gemessener Anteil Neutral oder null (dann Annahme aus den Regeln)
function computePair(db, homeId, neutralId, opts = {}) {
  const ru = rules(opts.rules);
  const now = opts.now || Math.floor(Date.now() / 1000);
  const cutSure = Number.isFinite(opts.cutN) && opts.cutN > 0 && opts.cutN < 0.5;
  const cutN = cutSure ? opts.cutN : ru.cutN;
  const today = Math.floor(now / 86400);
  const span = Math.max(ru.days, LONG);
  const fromDay = today - span;
  const minDays = Math.min(3, Math.max(2, ru.days - 1));
  // opts.snaps (SnapIndex des Managers) liefert Tageswerte und letzten Stand aus dem Speicher, sonst aus der Datenbank
  const side = (mid) => {
    const prices = opts.snaps ? opts.snaps.dayMins(mid, now, span) : dayPrices(db, mid, fromDay + 1);
    const last = freshOnly(opts.snaps ? opts.snaps.lastSeen(mid, now) : lastStand(db, mid));
    return { prices, sales: daySales(db, mid, fromDay + 1), last };
  };
  const H = side(homeId), N = side(neutralId);
  // ab 0.60.0: Verkauf im neutralen Haus mit Preisen des gegnerischen Hauses (opts.enemyId) als Deckel.
  // ab 0.62.0 (Obsidian KarloDerBaer 03.12.2026): Fehlen sie, rechnet die Richtung wieder ohne Deckel mit dem neutralen
  // Preis (bis 0.61 gab es dann keine Chance dieser Richtung). Broker zeigt die Liste dann als "Nach Neutral".
  // Ohne opts.enemyId (undefined, Aufrufe in Tests und Werkzeugen) rechnet computePair wie bis 0.59.x.
  // ab 0.61.0 (Obsidian KarloDerBaer 02.12.2026): dazu der letzte Stand des gegnerischen Hauses (Preis und Zeit je
  // Gegenstand), damit Broker den Gegnerpreis und sein Alter zeigen kann
  const E = opts.enemyId != null ? { prices: opts.snaps ? opts.snaps.dayMins(opts.enemyId, now, span) : dayPrices(db, opts.enemyId, fromDay + 1),
    last: freshOnly(opts.snaps ? opts.snaps.lastSeen(opts.enemyId, now) : lastStand(db, opts.enemyId)) } : null;
  const enemyOk = opts.enemyId === undefined || !!(E && E.prices && E.prices.size);
  const vendor = opts.vendor || new Map();   // ab 0.52.0: Haendlerpreis je Gegenstand (Einstellgebuehr)
  const items = [], chances = [];
  let both = 0;
  // ab 0.52.0 auch Gegenstaende, die nur in einem Haus Preise haben, im anderen aber Absatz (Luecke)
  const keys = new Set([...H.prices.keys()].filter((k) => N.prices.has(k) || N.sales.items.has(k)));
  for (const k of N.prices.keys()) if (H.prices.has(k) || H.sales.items.has(k)) keys.add(k);
  for (const key of keys) {
    if (H.prices.has(key) && N.prices.has(key)) both++;
    const v = vendor.get(key) ?? vendor.get(String(key).split(':')[0]) ?? null;
    const n = direction(key, H, N, cutN, ru, minDays, today, v, enemyOk ? E : null);   // Fraktion kaufen, Neutral verkaufen
    const h = direction(key, N, H, CUT_HOME, ru, minDays, today, v); // Neutral kaufen, Fraktion verkaufen
    if (!n && !h) continue;
    let best = 'h';
    if (!h) best = 'n';
    else if (n && (n.ok !== h.ok ? n.ok : n.pct >= h.pct)) best = 'n';
    const b = best === 'n' ? n : h;
    const r1 = (v) => (v == null ? null : Math.round(v * 10) / 10);
    // Liste Alle (knapp): Preise und Absatz beider Seiten, bessere Richtung
    items.push({ key, hm: n ? n.buy : h.dstMin, nm: h ? h.buy : n.dstMin, sh: h ? r1(h.perDay) : null, sn: n ? r1(n.perDay) : null,
      dir: best, pct: Math.round(b.pct * 100), net: b.net, light: b.light, gap: b.gap || undefined });
    const el = E && E.last.items.get(key);   // ab 0.61.0: juengstes Angebot im gegnerischen Haus (beide Richtungen)
    for (const [dir, x] of [['n', n], ['h', h]]) if (x && x.ok) {
      chances.push({ key, dir, ...x, enemyNow: el ? el.min : null, enemyT: el ? el.t : null, say: say(dir, x) });
    }
  }
  chances.sort((a, b) => b.score - a.score);
  const sum = { both, items: items.length, n: 0, h: 0, green: 0, gainGreen: 0 };
  for (const c of chances) {
    sum[c.dir]++;
    if (c.light === 'green') { sum.green++; sum.gainGreen += c.gainDay; }
  }
  // ab 0.51.0: die besten rules.top (beide Richtungen zusammen, je Gegenstand die bessere) sind die Auswahl fuer Broker
  sum.picked = pickTop(chances, ru.top);
  return { t: now, rules: ru, cutN, cutSure, cutH: CUT_HOME, enemy: opts.enemyId === undefined ? null : enemyOk, days: { home: H.sales.days, neutral: N.sales.days },
    stand: { home: H.last.t, neutral: N.last.t, enemy: E ? E.last.t : null }, sum, chances, items };
}

// Auswahl: die ersten top Chancen (Liste nach Bewertung sortiert), je Gegenstand nur eine Richtung. Setzt c.pick, Rueckgabe Anzahl
function pickTop(chances, top) {
  const keys = new Set();
  for (const c of chances) {
    c.pick = keys.size < top && !keys.has(c.key);
    if (c.pick) keys.add(c.key);
  }
  return keys.size;
}

// Kandidaten fuer Broker (Data.lua, Konzept Abschnitt 5 und 10.2): ab 0.51.0 die Auswahl (pick, die besten rules.top) und
// alle angehefteten, je Gegenstand eine Richtung. Dazu die Grenzen, nach denen Broker eine Chance mit neuen Preisen entfernt.
// list[Schluessel] = "Richtung:KaufenBis:Verkaufspreis:Netto:Absatz x10:Menge:Vorrat x10:Bestaendigkeit %:Bewertung:Ampel"
// ab 0.61.0 (Obsidian KarloDerBaer 02.12.2026) eigene Tabellen, damit aeltere Broker die Liste weiter lesen:
// enemy[Schluessel] = "Deckel:Jetzt:Zeit" (Median des gegnerischen Preises, der den Verkauf in Neutral deckelt, juengstes
// Angebot dort und dessen Zeit, je 0 ohne Wert), stand = { h, n, e } Zeit des letzten Stands je Haus (0 ohne Stand)
function forBroker(res, pinned = new Set()) {
  if (!res || !res.chances) return null;
  const list = {}, say = {}, enemy = {};
  const hasPick = res.chances.some((c) => c.pick !== undefined);
  let n = 0;
  const top = (res.rules && res.rules.top) || DEFAULTS.top;
  for (const c of res.chances) {
    if (list[c.key]) continue;   // je Gegenstand nur die bessere Richtung
    const want = hasPick ? c.pick : n < top;
    if (!want && !pinned.has(c.key)) continue;
    n++;
    const sup = c.supply == null ? 9999 : Math.min(9999, Math.round(c.supply * 10));
    list[c.key] = [c.dir, c.buy, c.sell, c.net, Math.round(c.perDay * 10), c.qty, sup, Math.round(c.cons * 100), c.score,
      c.light === 'green' ? 'g' : 'y'].join(':');
    say[c.key] = c.say;
    const r0 = (v) => (Number.isFinite(v) && v > 0 ? Math.round(v) : 0);
    // ab 0.64.0 der wirksame Deckel (enemyCap), aeltere Rechnungen im Zwischenspeicher haben nur enemyMin
    const cap = c.enemyCap != null ? c.enemyCap : c.enemyMin;
    if (r0(cap) || r0(c.enemyNow)) enemy[c.key] = [r0(cap), r0(c.enemyNow), r0(c.enemyT)].join(':');
  }
  const ru = res.rules || DEFAULTS;
  const st = res.stand || {};
  const t0 = (v) => (Number.isFinite(v) && v > 0 ? Math.round(v) : 0);
  return { t: res.t, cutN: Math.round(res.cutN * 10000), cutSure: !!res.cutSure, minPct: Math.round(ru.minPct * 100), minNet: Math.round(ru.minNet), list, say,
    enemy, stand: { h: t0(st.home), n: t0(st.neutral), e: res.enemy === false ? 0 : t0(st.enemy) } };   // ab 0.62.0 e = 0 ohne Gegnerpreise
}

module.exports = { DEFAULTS, CHOICES, rules, median, computePair, itemSeries, forBroker, pickTop, depositLoss, GAP_DAYS, say, money, BROKER_MAX, SUPPLY_OK, SUPPLY_MAX, LONG };
