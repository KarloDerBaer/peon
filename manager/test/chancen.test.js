'use strict';
// Tests fuer Chancen und Prognosen (ab Manager 0.35.0, docs/konzepte/manager/Peon_Manager_Chancen.md): node --test test/
const test = require('node:test');
const assert = require('node:assert/strict');
const { sidOf } = require('./snap-helper');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { openDb } = require('../src/core/db');
const proof = require('../src/core/proof');
const sales = require('../src/core/sales');
const spec = require('../src/core/spec');
const forecast = require('../src/core/forecast');
const book = require('../src/core/chancebook');
const { levelOf } = require('../src/core/chance-client');

const tmp = () => fs.mkdtempSync(path.join(os.tmpdir(), 'peon-ch-'));
const NOW = 1794000000;
const DAY = Math.floor(NOW / 86400);

test('D1 und D2: Verkaeufe mit Preisstufe und Standzeit, F56 belegter Preis, F58 Haltbarkeit', () => {
  const db = openDb(tmp());
  const t0 = NOW - 10 * 3600;
  // erster Stand nach dem Einbau: Standzeit dieser Angebote unbekannt
  proof.noteSeen(db, 1, [{ id: 1 }, { id: 2 }], t0);
  const start = proof.startOf(db, 1);
  proof.noteSeen(db, 1, [{ id: 3 }, { id: 4 }], t0 + 3600);
  assert.equal(start, t0);
  // Angebot 3 stand eine Stunde, bevor es verkauft wurde; Angebot 1 seit dem ersten Stand
  proof.record(db, 1, '2589', DAY, [{ p: 1000, q: 1, id: 3 }, { p: 1000, q: 2, id: 1 }, { p: 500, q: 1, id: 4 }], t0 + 3600, t0 + 3 * 3600, start);
  proof.record(db, 1, '2589', DAY, [{ p: 980, q: 2, id: 0 }], t0 + 3 * 3600, t0 + 4 * 3600, start);
  const pr = proof.soldPrices(db, 1, DAY).get('2589');
  assert.ok(pr && pr.n === 6 && Math.abs(pr.median - 1000) <= 20, 'Median der Verkaeufe in Stufen zu 2 %');
  assert.equal(db.prepare('SELECT SUM(qty) AS q FROM sale_life').get().q, 2, 'nur Angebote mit bekannter Standzeit');
  const h = proof.durability(db, 1, '2589', 1000, DAY);
  assert.ok(h && h.hours === 1 && h.n === 1, 'nur Verkaeufe unter 80 % des belegten Preises zaehlen');
  assert.equal(proof.durabilityAll(db, 1, new Map([['2589', 1000]]), DAY).get('2589').hours, 1);
  proof.prune(db, NOW + 40 * 86400, DAY + 40);
  assert.equal(db.prepare('SELECT COUNT(*) AS n FROM sale_px').get().n, 0, 'nach 30 Tagen weg');
  db.close();
});

test('Vergleich liefert jeden Verkauf mit Angebotsnummer', () => {
  const A = [{ id: 7, q: 1, p: 100, lo: 7200, hi: 43200 }, { id: 8, q: 5, p: 120, lo: 7200, hi: 43200 }];
  const B = [{ id: 8, q: 2, p: 120, lo: 0, hi: 0 }];
  const r = sales.compare(A, B, 0, 3600, { withIds: true, cancelPct: 0 });
  assert.deepEqual(r.soldList.map((x) => [x.id, x.q, x.p]).sort(), [[7, 1, 100], [8, 3, 120]]);
});

// 14 Tage gleicher Preis (ab 0.37.0 braucht Spekulation schnell 7 Tage Verlauf)
function flatDays(value = 100000) {
  const d = new Map();
  for (let a = 0; a <= 13; a++) d.set(DAY - a, { value });
  return d;
}

// Kontext wie chance-client.chanceCtx, nur was spec braucht
function ctx(over = {}) {
  const items = new Map([['2589', { name: 'Leinenstoff', quality: 1, item_id: 2589, vendor: 10 }]]);
  return {
    now: NOW, today: DAY, t: NOW - 600, age: 600, rows: [],
    offers: new Map([['2589', [{ p: 50000, q: 1 }, { p: 52000, q: 1 }, { p: 95000, q: 2 }, { p: 120000, q: 1 }]]]),
    stats: new Map([['2589', { perDay: 4, level: 3 }]]),
    bands: new Map([['2589', { lang: 100000, schw: 0.1 }]]), shifts: new Map(),
    proof: new Map([['2589', { median: 100000, n: 12 }]]), dur: new Map(), rules: spec.rulesOf(null), days: new Map([['2589', flatDays()]]),
    broker: { hours: 2, minGain: 5000, minQty: 500, minLevels: 4, minSales: 270, targetPct: 0.2 }, forecasts: new Map(),
    over: () => ({}), vendor: (k) => (items.get(k) || {}).vendor || null, isCommodity: () => false,
    info: (k) => items.get(k) || { item_id: Number(k) }, hold: () => ({ hours: 5, n: 3 }),
    ...over,
  };
}

test('Spekulation schnell: belegter Preis, Zielpreis unter dem naechsten Angebot, Verkaufsdauer, Gewinn, Satz', () => {
  const x = spec.evalFast(ctx(), '2589');
  assert.ok(x.ok, 'Vorschlag');
  assert.equal(x.limit, 70000, 'Kaufen bis 30 % unter 10g');
  assert.equal(x.qty, 2);
  assert.equal(x.target, 94999, 'hoechstens knapp unter dem naechsten fremden Angebot');
  assert.equal(x.days, (0 + 2) / 4, 'keine Stueck dazwischen, 2 eigene bei 4 am Tag');
  assert.equal(x.gain, Math.floor(94999 * 0.95 * 2 - 102000));
  assert.ok(x.say.startsWith('Liegt 50 % unter dem, wofür er zuletzt verkauft wurde.'), x.say);
  assert.equal(x.risk, 'low');
  // zu wenige Belege: Warum nicht?
  const y = spec.evalFast(ctx({ proof: new Map([['2589', { median: 100000, n: 2 }]]) }), '2589');
  assert.ok(!y.ok && y.say === 'Kein Vorschlag, weil: Noch kein belegter Verkaufspreis.', y.say);
  // Uebersteuerung: Zielpreis selbst festgelegt
  const z = spec.evalFast(ctx({ over: () => ({ target: 80000 }) }), '2589');
  assert.ok(z.ok && z.target === 80000 && z.limit === 56000 && z.checks.find((k) => k.id === 'gap').user, 'von dir geaendert');
  const n = spec.evalFast(ctx({ over: () => ({ never: true }) }), '2589');
  assert.ok(!n.ok && n.checks.some((k) => k.id === 'never'));
});

test('ab 0.60.0: Spekulation nur Einzelstuecke, Mindestgewinn Aufkauf im Manager, alte Vorgabe gehoben', () => {
  const m = spec.evalFast(ctx({ isCommodity: () => true }), '2589');
  assert.ok(!m.ok && m.checks.find((k) => k.id === 'mass' && !k.ok), 'Massenware: keine Spekulation');
  assert.equal(spec.rulesOf(null).b.minGain, 20000, 'Aufkauf ab Werk 2 Gold');
  assert.equal(spec.rulesOf({ s: { minGain: 10000 } }).s.minGain, 20000, 'alte Vorgabe 1 Gold wird 2 Gold');
  assert.equal(spec.rulesOf({ ver: 2, s: { minGain: 10000 } }).s.minGain, 10000, 'danach bleibt die eigene Wahl');
  assert.equal(spec.rulesOf({ b: { minGain: 70000 } }).b.minGain, 70000);
  assert.ok(spec.passes('b', { gain: 30000 }, spec.rulesOf(null)) && !spec.passes('b', { gain: 10000 }, spec.rulesOf(null)), 'Probe Aufkauf');
});

test('ab 0.65.0: Verkaufsdauer hoechstens 1 Tag, Kaufen bis hoechstens 70 % des 7-Tage-Preises (Bericht 43)', () => {
  assert.equal(spec.rulesOf(null).s.maxDays, 1);
  assert.equal(spec.rulesOf({ ver: 2, s: { maxDays: 3 } }).s.maxDays, 1, 'alte Vorgabe 3 Tage wird 1 Tag');
  assert.equal(spec.rulesOf({ ver: 2, s: { maxDays: 2 } }).s.maxDays, 2, 'eigene Wahl bleibt');
  assert.equal(spec.rulesOf({ ver: 3, s: { maxDays: 3 } }).s.maxDays, 3, 'danach bleiben auch 3 Tage');
  const slow = spec.evalFast(ctx({ stats: new Map([['2589', { perDay: 1.5, level: 3 }]]) }), '2589');
  assert.ok(!slow.ok && !slow.checks.find((k) => k.id === 'days').ok, '2 Stueck bei 1,5 am Tag dauern zu lange');
  // Kaufen bis 7g: genau 70 % von 10g geht, bei 9g in den letzten 7 Tagen nicht mehr
  const week = (x) => x.checks.find((k) => k.id === 'week');
  assert.ok(week(spec.evalFast(ctx(), '2589')).ok);
  const lower = flatDays();
  for (let a = 0; a < 7; a++) lower.set(DAY - a, { value: 90000 });
  const c = { days: new Map([['2589', lower]]) };
  const x = spec.evalFast(ctx(c), '2589');
  assert.ok(!x.ok && x.checks.filter((k) => !k.ok).map((k) => k.id).join() === 'week', x.say);
  assert.ok(spec.moment(x).high && !spec.passes('s', spec.moment(x), spec.rulesOf(null)), 'auch die Probe laesst ihn weg');
  assert.ok(week(spec.evalFast(ctx({ ...c, over: () => ({ limit: 70000 }) }), '2589')).ok, 'eigenes Kaufen bis geht vor');
});

test('Regler: Grenzen, Standard, Probe mit Rueckmeldungen', () => {
  const r = spec.rulesOf({ s: { gap: 5, nProof: 0 }, f: { signals: { glut: false }, minSure: 'mid' } });
  assert.equal(r.s.gap, 0.8, 'auf den Regler geklemmt');
  assert.equal(r.s.nProof, 1);
  assert.equal(r.f.signals.glut, false);
  const db = openDb(tmp());
  const x = spec.evalFast(ctx(), '2589');
  const near = spec.evalFast(ctx({ offers: new Map([['2589', [{ p: 82000, q: 1 }, { p: 120000, q: 1 }]]]) }), '2589');
  book.log(db, 1, NOW - 86400, [x], []);
  book.log(db, 1, NOW - 2 * 86400, [], [near]);   // ein anderer Tag, je Gegenstand und Tag zaehlt ein Eintrag
  db.prepare("INSERT INTO chance_rate(t, origin, item_key, up, reason) VALUES (?, 'manager', '2589', 0, 'Scherzpreis')").run(NOW - 86400);
  // ab 0.60.0 Mindestgewinn ab Werk 2 Gold, der Beinahe-Vorschlag bringt 1g 30s
  const p = book.probe(db, 1, NOW, 's', spec.rulesOf(null), spec.rulesOf({ s: { gap: 0.15, minGain: 12000 } }));
  assert.equal(p.before.n, 1);
  assert.equal(p.after.n, 2, 'der Beinahe-Vorschlag kaeme dazu');
  assert.deepEqual(p.ratingsAdded, {}, 'Bewertung gilt dem Gegenstand, der schon vorher drin war');
  const q = book.probe(db, 1, NOW, 's', spec.rulesOf(null), spec.rulesOf({ s: { gap: 0.6 } }));
  assert.equal(q.after.n, 0);
  assert.deepEqual(q.ratingsRemoved, { Scherzpreis: 1 }, 'davon hattest du einen als Scherzpreis markiert');
  db.close();
});

test('Nachpruefung: Ziel erreicht, Kaufpreis wieder drin, nicht', () => {
  const db = openDb(tmp());
  const x = spec.evalFast(ctx(), '2589');
  const t = NOW - 5 * 86400, d = Math.floor(t / 86400);
  const proof = require('../src/core/proof');
  const again = () => { db.prepare('UPDATE chance_log SET outcome = NULL, checked = NULL').run(); book.check(db, 1, NOW); return db.prepare('SELECT outcome FROM chance_log').get().outcome; };
  book.log(db, 1, t, [x], []);
  // ab 0.55.0: ohne Vergleiche der Blizzard-API keine Daten, der Median der Angebote zaehlt nicht mehr
  db.prepare("INSERT INTO item_snap(sid, market_id, item_key, t, source, min, median, qty) VALUES (?, 1, '2589', ?, 'scan', 90000, 96000, 3)").run(sidOf(db, 's1', 1, NOW - 4 * 86400), NOW - 4 * 86400);
  assert.equal(again(), 'none');
  db.prepare("INSERT INTO sales_pair(market_id, a_id, b_id, ta, tb, src) VALUES (1, 'a', 'b', ?, ?, 'api')").run(t + 3600, t + 7200);
  assert.equal(again(), 'miss', 'nichts verkauft');
  // verkauft zum Zielpreis, aber weniger Stueck als vorgeschlagen
  const sell = db.prepare("INSERT INTO sale_px(market_id, item_key, day, b, qty) VALUES (1, '2589', ?, ?, ?)");
  sell.run(d + 1, proof.bucket(x.target), x.qty * 0.9 - 0.5);
  assert.equal(again(), 'miss', 'Menge nicht gedeckt');
  sell.run(d + 2, proof.bucket(x.target), 0.5);
  assert.equal(again(), 'hit', 'Menge gedeckt');
  // Tage vor dem Umstieg auf die strenge Erkennung zaehlen nicht
  db.prepare("UPDATE meta SET value = ? WHERE key = 'saleStrictDay'").run(JSON.stringify(d + 10));
  assert.equal(again(), 'none');
  db.prepare("UPDATE meta SET value = '0' WHERE key = 'saleStrictDay'").run();
  assert.equal(again(), 'hit');
  const rates = book.rates(db, 1, NOW);
  assert.ok(rates.s.n === 1 && rates.s.rate === 1);
  db.close();
});

test('0.55.0: gerade so, wenn die Verkaeufe nur Kaufpreis und Gebuehr decken', () => {
  const db = openDb(tmp());
  const proof = require('../src/core/proof');
  const x = spec.evalFast(ctx(), '2589');
  const t = NOW - 5 * 86400, d = Math.floor(t / 86400);
  book.log(db, 1, t, [x], []);
  db.prepare("INSERT INTO sales_pair(market_id, a_id, b_id, ta, tb, src) VALUES (1, 'a', 'b', ?, ?, 'api')").run(t + 3600, t + 7200);
  const between = Math.round((x.buy / 0.95 + x.target * 0.98) / 2);
  assert.ok(between > x.buy / 0.95 * 1.02 && between < x.target * 0.96, 'Preis liegt zwischen Kaufpreis mit Gebuehr und Ziel');
  db.prepare("INSERT INTO sale_px(market_id, item_key, day, b, qty) VALUES (1, '2589', ?, ?, ?)").run(d + 1, proof.bucket(between), x.qty);
  book.check(db, 1, NOW);
  assert.equal(db.prepare('SELECT outcome FROM chance_log').get().outcome, 'even');
  db.close();
});

test('0.55.0: gleich teuer oder billiger neu eingestellt zaehlt nicht als Verkauf', () => {
  const sales = require('../src/core/sales');
  const T = 3600, L = { lo: 7200, hi: 43200 };
  // Einzelgegenstand: zum gleichen Preis neu eingestellt
  const A = [{ id: 1, q: 1, p: 500, ...L }];
  const B = [{ id: 2, q: 1, p: 500, ...L }];
  assert.equal(sales.compare(A, B, 0, T, { withIds: true, singles: true }).sold, 0);
  // Massenware: gleiche Menge zum gleichen Preis neu, und ein billigeres Angebot anderer Menge neu
  const r = sales.compare([{ id: 1, q: 20, p: 100, ...L }], [{ id: 2, q: 20, p: 100, ...L }], 0, T, { withIds: true, singles: true, commodity: true });
  assert.equal(r.sold, 0);
  const r2 = sales.compare([{ id: 1, q: 20, p: 100, ...L }], [{ id: 2, q: 5, p: 90, ...L }], 0, T, { withIds: true, singles: true, commodity: true });
  assert.ok(r2.sold === 0 && r2.cancelled === 20, JSON.stringify(r2));
  // ohne billigeres neues Angebot: Verkauf
  const r3 = sales.compare([{ id: 1, q: 20, p: 100, ...L }], [{ id: 2, q: 5, p: 120, ...L }], 0, T, { withIds: true, singles: true, commodity: true });
  assert.equal(r3.sold, 20);
  // Teilkauf bleibt Verkauf
  const r4 = sales.compare([{ id: 1, q: 20, p: 100, ...L }], [{ id: 1, q: 15, p: 100, ...L }, { id: 2, q: 5, p: 90, ...L }], 0, T, { withIds: true, singles: true, commodity: true });
  assert.equal(r4.sold, 5);
});

test('Prognosen: Knappheit, Sicherheit aus Signalen, neue Signale zaehlen nicht, schlechte schalten sich aus', () => {
  const qty = new Map(), sd = new Map();
  for (let i = 0; i < 14; i++) { qty.set(DAY - 13 + i, i < 8 ? 100 : 100 - (i - 7) * 14); sd.set(DAY - 13 + i, { sold: 10, listed: 10, expired: 0, secs: 86400 }); }
  const r = forecast.reachDays(qty, sd, DAY, 14, 10);
  const s = forecast.scarce(r, sd, DAY, { lang: 1000, schw: 0.2 }, 900);
  assert.ok(s && s.dir === 1 && s.expect > 0.3, 'Reichweite faellt, Absatz bleibt');
  const rates = new Map([['scarce', { n: 30, rate: 0.6 }], ['level', { n: 30, rate: 0.5 }], ['glut', { n: 25, rate: 0.2 }], ['fest', { n: 3, rate: 1 }]]);
  const a = forecast.combine([s], new Map([['scarce', { n: 5, rate: null }]]));
  assert.ok(a.sure === 'low' && a.signals[0].isNew, 'neu: niedrig');
  const b = forecast.combine([s, { id: 'level', dir: 1, days: 14, expect: 0.2 }], rates);
  assert.ok(b.sure === 'mid' && b.days === 14, 'zwei bewaehrte: mittel, Stufenbereich hoechstens mittel');
  assert.equal(forecast.combine([s, { id: 'glut', dir: -1, days: 7, expect: 0.2 }], new Map()), null, 'gegenlaeufig: heben sich auf');
  const c = forecast.combine([{ id: 'glut', dir: -1, days: 7, expect: 0.2 }], rates);
  assert.equal(c, null, 'unter 40 %: aus');
  assert.ok(forecast.combine([{ id: 'glut', dir: -1, days: 7, expect: 0.2 }], rates, { glut: 'force' }), 'von Hand wieder an');
  assert.equal(forecast.combine([s], rates, { scarce: false }), null, 'Schalter aus');
});

test('Stufenbereich: weniger eingestellt, verkauft kaum weniger', () => {
  const sd = new Map();
  for (const k of ['10', '11']) {
    const m = new Map();
    for (let i = 0; i < 14; i++) m.set(DAY - 13 + i, { sold: 5, listed: i < 7 ? 20 : 10, expired: 2, secs: 86400 });
    sd.set(k, m);
  }
  const levels = new Map([[10, { req: 25, equip: 1 }], [11, { req: 28, equip: 1 }]]);
  const idx = forecast.levelIndex(sd, levels, new Map(), new Map(), DAY);
  const x = idx.get('2:1');
  assert.ok(x && x.from === 21 && x.to === 30 && x.signal && Math.round(x.listedChange * 100) === -50 && x.soldChange === 0);
});

test('Prognose nachpruefen und Trefferquote je Signal', () => {
  const db = openDb(tmp());
  forecast.logForecasts(db, 1, new Map([['2589', { key: '2589', dir: 1, days: 3, sure: 'low', expect: 0.2, price: 1000, signals: [{ id: 'scarce' }] }]]), NOW - 5 * 86400);
  db.prepare("INSERT INTO item_hour(market_id, item_key, source, hour, t, median, n) VALUES (1, '2589', 'scan', 1, ?, 1150, 1)").run(NOW - 2 * 86400);
  forecast.checkForecasts(db, 1, NOW);
  assert.equal(db.prepare('SELECT outcome FROM forecast_log').get().outcome, 'hit', '15 % gestiegen, erwartet 20 %: mindestens die Haelfte');
  const r = forecast.signalRates(db, 1, NOW).get('scarce');
  assert.ok(r.n === 1 && r.rate === 1);
  db.close();
});

test('Stufe aus der Blizzard-API (D3)', () => {
  assert.deepEqual(levelOf({ level: 33, preview_item: { requirements: { level: { value: 28 } }, inventory_type: { type: 'CHEST' } } }), { req: 28, ilvl: 33, equip: 1 });
  assert.deepEqual(levelOf({ level: 5, preview_item: { inventory_type: { type: 'NON_EQUIP' } } }), { req: 0, ilvl: 5, equip: 0 });
});

test('Einschaetzungen aus Broker: einmal je Eintrag, Art aus dem Radar', () => {
  const db = openDb(tmp());
  const list = [{ key: 2589, name: 'Leinenstoff', t: NOW, rate: 'bad', note: 'Scherz', radar: { kind: 'spec', mk: 's' }, say: 'Satz' }, { key: 2590, t: NOW, rate: 'good', kind: 'v' }];
  assert.equal(book.importBroker(db, list), 2);
  assert.equal(book.importBroker(db, list), 0, 'kein zweites Mal');
  const r = book.ratings(db);
  assert.ok(r.find((x) => x.item_key === '2589' && x.kind === 's' && x.up === 0 && x.say === 'Satz'));
  assert.ok(r.find((x) => x.item_key === '2590' && x.kind === 'v' && x.up === 1));
  const text = book.exportText(db, spec.rulesOf(null), {}, NOW);
  assert.ok(text.includes('Leinenstoff') && !/Account|WTF/.test(text), 'Datei ohne Konto- und Charakternamen');
  db.close();
});

test('0.35.1: Haendlerpreis aus dem Spiel ersetzt den Wert der API, nie umgekehrt', () => {
  const game = require('../src/core/game');
  const { tx } = require('../src/core/db');
  const db = openDb(tmp());
  const M = 'Classic Beta PvE / Alliance';
  const entry = (art, t, names) => ({ id: `${art}-${t}`, kind: 'scan', art, market: M, realm: 'Classic Beta PvE', faction: 'Alliance', t, total: 1, offers: 1, lines: 1, partial: false, names, rows: '4306;;;5;300;;;4;;1' });
  tx(db, () => game.importEntry(db, entry('api', NOW - 7200, { 4306: 'Seidenstoff|1|9000|' }), null));
  assert.deepEqual({ ...db.prepare("SELECT vendor, vendor_src FROM items WHERE key = '4306'").get() }, { vendor: 9000, vendor_src: 'api' }, 'aus der API: nicht bestaetigt');
  tx(db, () => game.importEntry(db, entry('scan', NOW - 3600, { 4306: 'Seidenstoff|1|500|' }), null));
  assert.deepEqual({ ...db.prepare("SELECT vendor, vendor_src FROM items WHERE key = '4306'").get() }, { vendor: 500, vendor_src: 'game' }, 'aus dem Spiel ersetzt den Wert der API');
  tx(db, () => game.importEntry(db, entry('api', NOW, { 4306: 'Seidenstoff|1|9000|' }), null));
  assert.deepEqual({ ...db.prepare("SELECT vendor, vendor_src FROM items WHERE key = '4306'").get() }, { vendor: 500, vendor_src: 'game' }, 'die API ersetzt den Wert aus dem Spiel nicht');
  db.close();
});

test('0.35.1: Rueckmeldungen zu Chancen gehen einmal in den Reiter Rueckmeldungen, auch aeltere', () => {
  const text = book.feedbackText({ origin: 'manager', market: 'X / Alliance', key: '4306', name: 'Seidenstoff', kind: 'v', up: 0, reason: 'Zielpreis zu hoch', note: 'Händlerwert falsch',
    data: { buy: 8999, target: 9000, gain: 100000, checks: [{ id: 'vendor', ok: true, text: 'Händler zahlt 90g' }] } });
  assert.ok(text.includes('Seidenstoff (4306)') && text.includes('Art: Händler, Markt: Allianz') && text.includes('Daumen runter, Zielpreis zu hoch') && text.includes('Händler zahlt 90g'), text);
  assert.ok(!text.includes('Alliance'), 'Markt nur als Fraktion');
  // Weitergabe ueber einen Merker: jede Rueckmeldung einmal, auch die von vor 0.35.1
  const { install } = require('../src/core/chance-client');
  const db = openDb(tmp());
  const bc = { db, now: () => NOW, store: {}, meta(k, v) { if (v === undefined) return this.store[k] ?? null; this.store[k] = v; return v; } };
  install(bc);
  book.rate(db, NOW - 3600, { key: '4306', name: 'Seidenstoff', kind: 'v', up: false, note: 'alt' });
  assert.equal(bc.takeNewRatings().length, 1, 'aeltere Rueckmeldung geht mit');
  assert.equal(bc.takeNewRatings().length, 0, 'nur einmal');
  book.importBroker(db, [{ key: 2589, t: NOW, rate: 'bad', note: 'aus dem Spiel' }]);
  const n = bc.takeNewRatings();
  assert.ok(n.length === 1 && n[0].origin === 'broker' && n[0].note === 'aus dem Spiel', 'Einschaetzung aus Broker geht mit');
  db.close();
});

test('0.36.0: Zielpreis hoechstens am oberen Rand des ueblichen Bereichs', () => {
  // belegt 30g, ueblich 10g +- 10 %: gerechnet wird mit 11g
  const x = spec.evalFast(ctx({ proof: new Map([['2589', { median: 300000, n: 12 }]]) }), '2589');
  assert.equal(x.ref, 110000, 'gedeckelt');
  assert.equal(x.limit, 77000, 'Kaufen bis 30 % unter dem Deckel');
  assert.ok(x.target <= 110000);
  const gap = x.checks.find((k) => k.id === 'gap');
  assert.ok(gap.text.includes('gedeckelt') && gap.text.includes('oberen Rand'), gap.text);
  // eigener Zielpreis gilt weiter ohne Deckel
  const z = spec.evalFast(ctx({ proof: new Map([['2589', { median: 300000, n: 12 }]]), over: () => ({ target: 200000 }) }), '2589');
  assert.equal(z.ref, 200000);
});

test('0.36.0: fallender Preis ueber die letzten Tage verhindert Spekulation schnell', () => {
  const days = new Map();
  for (let a = 0; a <= 14; a++) days.set(DAY - a, { value: a <= 2 ? 80000 : 100000 });
  const x = spec.evalFast(ctx({ days: new Map([['2589', days]]) }), '2589');
  const sh = x.checks.find((k) => k.id === 'shift');
  assert.ok(!x.ok && !sh.ok && sh.text.includes('Der Preis fällt'), sh.text);
  // stabil: weiter ein Vorschlag
  const flat = new Map([...days].map(([d]) => [d, { value: 100000 }]));
  assert.ok(spec.evalFast(ctx({ days: new Map([['2589', flat]]) }), '2589').ok);
  // ein Tag: kein Urteil zum Verlauf, aber zu wenig Tage fuer einen Vorschlag
  const one = spec.evalFast(ctx({ days: new Map([['2589', new Map([[DAY, { value: 50000 }]])]]) }), '2589');
  assert.ok(one.checks.find((k) => k.id === 'shift').ok && !one.checks.find((k) => k.id === 'hist').ok && !one.ok);
});

test('0.36.0: Daumen runter blendet die Chance aus, auch fuer Broker, ausser sie ist angeheftet', () => {
  const { install } = require('../src/core/chance-client');
  const db = openDb(tmp());
  const bc = { db, now: () => NOW, store: {}, meta(k, v) { if (v === undefined) return this.store[k] ?? null; this.store[k] = v; return v; } };
  install(bc);
  const ch = (key) => ({ key, kind: 's', buy: 100, target: 200, until: NOW + 3600, gain: 1000, risk: 'low', qty: 1, say: 'x' });
  bc.chanceResult = () => ({ list: [ch('1'), ch('2')], live: [] });
  bc.chanceCtx = () => ({ t: NOW });
  book.rate(db, NOW - 60, { key: '1', kind: 's', up: false, reason: 'zu riskant' });
  book.rate(db, NOW - 60, { key: '2', kind: 's', up: false });
  book.rate(db, NOW - 30, { key: '2', kind: 's', up: true });
  assert.deepEqual(Object.keys(bc.chancesForBroker(1).list), ['2'], 'zuletzt Daumen hoch zaehlt');
  bc.store.chancePinned = { 1: NOW };
  assert.deepEqual(Object.keys(bc.chancesForBroker(1).list).sort(), ['1', '2'], 'angeheftet geht trotzdem');
  db.close();
});

test('0.44.0: im Spiel weg (Broker 0.101) blendet die Chance bis zum naechsten Stand aus', () => {
  const { install, parseGone } = require('../src/core/chance-client');
  const broker = require('../src/core/broker');
  const { toLua } = require('../src/core/lua');
  const dir = tmp();
  const db = openDb(dir);
  const M = 'Realm / Alliance';
  const mid = Number(db.prepare('INSERT INTO markets(key, realm, faction, created) VALUES (?, ?, ?, ?)').run(M, 'Realm', 'Alliance', NOW).lastInsertRowid);
  db.prepare('INSERT INTO market_alias(alias, market_id) VALUES (?, ?)').run('Realm-Alt / Alliance', mid);
  const bc = { db, now: () => NOW, store: {}, meta(k, v) { if (v === undefined) return this.store[k] ?? null; this.store[k] = v; return v; } };
  install(bc);
  const T = NOW - 1800;
  const ch = (key) => ({ key, kind: 's', buy: 100, target: 200, until: NOW + 3600, gain: 1000, risk: 'low', qty: 1, say: 'x' });
  bc.chanceResult = () => ({ list: [ch('2770'), ch('2771'), ch('3:Name')], live: [] });
  bc.chanceCtx = () => ({ t: T });
  assert.deepEqual(parseGone('5:6:0'), { stand: 5, t: 6, offer: 0 });
  assert.equal(parseGone('x'), null);
  // Broker schreibt chancesGone, der Einleser reicht es durch
  const file = path.join(dir, 'Peon_Broker.lua');
  fs.writeFileSync(file, 'PeonBrokerDB = ' + toLua({ markets: {}, chancesGone: { [M]: { 2770: `${T}:${NOW - 60}:650` }, 'Realm-Alt / Alliance': { '3:Name': `${T}:${NOW - 30}:0`, 2999: 'kaputt' } } }));
  const r = broker.importFile(db, file);
  assert.ok(r.chancesGone && r.chancesGone[M]);
  assert.equal(bc.goneFromGame([{ folder: 'A', chancesGone: r.chancesGone }]), true);
  assert.equal(bc.goneFromGame([{ folder: 'A', chancesGone: r.chancesGone }]), false, 'gleicher Stand: nichts neu');
  const g = bc.goneFor(mid);
  assert.equal(g.size, 2, 'auch ueber den anderen Namen des Markts, Kaputtes nicht');
  assert.deepEqual(g.get('2770'), { stand: T, t: NOW - 60, offer: 650 });
  assert.deepEqual(Object.keys(bc.chancesForBroker(mid).list), ['2771'], 'weg geht nicht mehr an Broker');
  // ein zweiter Kontoordner zaehlt mit, eine neue Datei ohne Eintraege loescht nur ihren Teil
  bc.goneFromGame([{ folder: 'B', chancesGone: { [M]: { 2771: `${T}:${NOW - 10}:0` } } }]);
  assert.equal(bc.chancesForBroker(mid), null, 'alle weg: keine Liste');
  bc.goneFromGame([{ folder: 'B', chancesGone: {} }]);
  assert.deepEqual(Object.keys(bc.chancesForBroker(mid).list), ['2771']);
  // neuer Stand des Managers: die Chance kommt zurueck
  bc.chanceCtx = () => ({ t: NOW });
  assert.deepEqual(Object.keys(bc.chancesForBroker(mid).list).sort(), ['2770', '2771', '3:Name']);
  db.close();
});

test('0.36.0: Haendlerpreise gelten einmal wieder als unbestaetigt (Schema 11)', () => {
  const dir = tmp();
  let db = require('./alt-helper').open16(dir);
  db.prepare("INSERT INTO items(key, item_id, name, vendor, vendor_src) VALUES ('4390', 4390, 'Eisengranate', 500, 'game')").run();
  db.prepare("DELETE FROM meta WHERE key = 'vendorRecheck'").run();   // Stand vor 0.36.0
  db.close();
  db = openDb(dir);
  assert.equal(db.prepare("SELECT vendor_src FROM items WHERE key = '4390'").get().vendor_src, 'api');
  db.prepare("UPDATE items SET vendor = 185, vendor_src = 'game' WHERE key = '4390'").run();   // neu aus dem Spiel
  db.close();
  db = openDb(dir);
  assert.equal(db.prepare("SELECT vendor_src FROM items WHERE key = '4390'").get().vendor_src, 'game', 'nur einmal');
  db.close();
});

test('0.36.0: Kauf aus der Erfolgskontrolle nehmen', () => {
  const { install } = require('../src/core/chance-client');
  const bc = { now: () => NOW, store: {}, meta(k, v) { if (v === undefined) return this.store[k] ?? null; this.store[k] = v; return v; } };
  install(bc);
  bc.setOwnUse('2589', NOW - 100, true);
  bc.setOwnUse('2590', NOW - 70 * 86400, true);
  assert.deepEqual(Object.keys(bc.store.ownUse), [`2589|${NOW - 100}`], 'alte Eintraege fallen weg');
  bc.setOwnUse('2589', NOW - 100, false);
  assert.deepEqual(bc.store.ownUse, {});
});

test('0.37.0: Preis faellt schon mit wenigen Tagen (Flammenauge), in Folge, 7 Tage Verlauf noetig', () => {
  // wie Flammenauge: 439g, 288g, 139g, 70g
  const fl = new Map([[DAY - 3, { value: 4390000 }], [DAY - 2, { value: 2880000 }], [DAY - 1, { value: 1390000 }], [DAY, { value: 700000 }]]);
  const x = spec.evalFast(ctx({ days: new Map([['2589', fl]]) }), '2589');
  const sh = x.checks.find((k) => k.id === 'shift');
  assert.ok(!x.ok && !sh.ok && sh.text.includes('heute'), sh.text);
  // langsam, aber jeden Tag ein wenig: 100, 97, 94, 91, 88 (heute gleich wie gestern)
  const slow = new Map();
  [100000, 100000, 100000, 97000, 94000, 91000, 88000, 88000].forEach((v, i, all) => slow.set(DAY - (all.length - 1 - i), { value: v }));
  const y = spec.evalFast(ctx({ days: new Map([['2589', slow]]) }), '2589');
  assert.ok(!y.checks.find((k) => k.id === 'shift').ok, y.checks.find((k) => k.id === 'shift').text);
  // 5 Tage gleich: Preis faellt nicht, aber zu wenige Tage
  const five = new Map();
  for (let a = 0; a < 5; a++) five.set(DAY - a, { value: 100000 });
  const z = spec.evalFast(ctx({ days: new Map([['2589', five]]) }), '2589');
  assert.ok(z.checks.find((k) => k.id === 'shift').ok && !z.checks.find((k) => k.id === 'hist').ok && !z.ok);
});

test('0.37.0: unsicherer Bereich, Kaufen bis passt zum Zielpreis, Gold begrenzt, moeglicher Verlust', () => {
  // Schwankung ueber 40 %: kein Vorschlag
  const u = spec.evalFast(ctx({ bands: new Map([['2589', { lang: 100000, schw: 0.6 }]]) }), '2589');
  assert.ok(!u.ok && !u.checks.find((k) => k.id === 'band').ok);
  // naechstes Angebot knapp ueber Kaufen bis (72000): Kaufen bis sinkt, dann ist 69000 das naechste fremde Angebot
  const offers = new Map([['2589', [{ p: 50000, q: 1 }, { p: 69000, q: 1 }, { p: 72000, q: 1 }]]]);
  const k = spec.evalFast(ctx({ offers }), '2589');
  assert.equal(k.target, 68999);
  assert.equal(k.limit, Math.floor(68999 * 0.95 * 0.9));
  assert.equal(k.qty, 1, 'das Angebot zu 69000 bringt nach Gebuehr nichts mehr');
  // Gold: 25 % von 2g = 50s, also nur das erste Stueck zu 5g? Nein: schon eins kostet mehr
  const poor = spec.evalFast(ctx({ gold: 20000 }), '2589');
  assert.ok(!poor.ok && !poor.checks.find((x) => x.id === 'budget').ok);
  const some = spec.evalFast(ctx({ gold: 240000 }), '2589');   // 25 % = 6g: nur das Stueck zu 5g
  assert.ok(some.qty === 1 && some.cost === 50000 && some.checks.find((x) => x.id === 'budget').text.includes('darum nur 1 Stück'), some.checks.find((x) => x.id === 'budget').text);
  // moeglicher Verlust: unterer Rand 9g, gekauft fuer 10g 20s im Schnitt, bei hohem unteren Rand kein Verlust
  const x = spec.evalFast(ctx(), '2589');
  assert.equal(x.loss, 0);
  const low = spec.evalFast(ctx({ bands: new Map([['2589', { lang: 60000, schw: 0.3 }]]), proof: new Map([['2589', { median: 100000, n: 12 }]]) }), '2589');
  assert.ok(low.loss > 0 && low.checks.find((c) => c.id === 'loss').text.includes('verlierst du'), JSON.stringify(low.checks.find((c) => c.id === 'loss')));
});

test('0.37.0: umgestellte Einzelgegenstaende zaehlen nicht als Verkauf', () => {
  const sales = require('../src/core/sales');
  const T = 3600;
  // zwei Angebote verschwinden, zwei billigere mit gleicher Menge kommen: Umstellung
  const A = [{ id: 1, q: 1, p: 1090000, lo: 7200, hi: 43200 }, { id: 2, q: 1, p: 990000, lo: 7200, hi: 43200 }, { id: 3, q: 1, p: 1230000, lo: 7200, hi: 43200 }];
  const B = [{ id: 4, q: 1, p: 690000, lo: 43200, hi: 172800 }, { id: 5, q: 1, p: 690000, lo: 43200, hi: 172800 }, { id: 3, q: 1, p: 1230000, lo: 0, hi: 0 }];
  const r = sales.compare(A, B, 0, T, { withIds: true, singles: true });
  assert.equal(r.sold, 0);
  assert.equal(r.soldList.length, 0);
  // ohne singles (wie bisher): 90 % Verkauf
  assert.ok(sales.compare(A, B, 0, T, { withIds: true }).sold > 1.7);
  // verschwunden ueber einem stehenden billigeren Angebot: abgebrochen, darunter: verkauft
  const A2 = [{ id: 1, q: 1, p: 500, lo: 7200, hi: 43200 }, { id: 2, q: 1, p: 900, lo: 7200, hi: 43200 }, { id: 3, q: 1, p: 300, lo: 7200, hi: 43200 }];
  const B2 = [{ id: 1, q: 1, p: 500, lo: 0, hi: 0 }];
  const r2 = sales.compare(A2, B2, 0, T, { withIds: true, singles: true });
  assert.ok(Math.abs(r2.sold - 0.9) < 1e-9 && r2.soldList.length === 1 && r2.soldList[0].p === 300, JSON.stringify(r2));
});

test('0.37.0: Vergleiche der API werden im Hintergrund neu gerechnet (Schema 12)', () => {
  const dir = tmp();
  let db = require('./alt-helper').open16(dir);
  db.prepare("INSERT INTO sale_px(market_id, item_key, day, b, qty) VALUES (1, '3075', ?, 663, 0.9)").run(DAY);
  db.prepare("INSERT INTO sales_pair(market_id, a_id, b_id, ta, tb, src) VALUES (1, 'a', 'b', 1, 2, 'api')").run();
  db.prepare("DELETE FROM meta WHERE key IN ('singlesRecheck', 'apiRedoMax')").run();   // Stand vor 0.37.0
  db.close();
  db = openDb(dir);
  assert.equal(db.prepare('SELECT COUNT(*) AS n FROM sale_px').get().n, 0, 'belegte Verkaeufe beginnen neu');
  assert.ok(JSON.parse(db.prepare("SELECT value FROM meta WHERE key = 'apiRedoMax'").get().value) >= 1, 'Paare bis hier vorgemerkt');
  db.close();
});

test('0.39.1: Feste-Signale mit Zeitindex, gleiches letztes Fest nur einmal gelesen, je Stunde zwischengespeichert', () => {
  const db = openDb(tmp());
  const prev = NOW - 2 * 86400;
  const ins = db.prepare("INSERT INTO item_snap(sid, market_id, item_key, t, source, median, qty) VALUES (?, ?, '2589', ?, 'scan', ?, 10)");
  // vor dem letzten Fest 1000, waehrenddessen 1500 (+50 %), im anderen Markt nichts
  for (let i = 0; i < 6; i++) ins.run(sidOf(db, `a${i}`, 1, prev - 10 * 86400 + i * 3600), 1, prev - 10 * 86400 + i * 3600, 1000);
  for (let i = 0; i < 6; i++) ins.run(sidOf(db, `b${i}`, 1, prev + i * 3600), 1, prev + i * 3600, 1500);
  ins.run(sidOf(db, 'c0', 2, prev + 3600), 2, prev + 3600, 1500);
  const fests = [{ n: 'Angeln', s: prev, e: prev + 7200 }, { n: 'Angeln', s: NOW + 5 * 86400 }, { n: 'Angeln', s: NOW + 12 * 86400 }];
  const { SNAPS_IN } = require('../src/core/db');
  const plan = db.prepare(`EXPLAIN QUERY PLAN SELECT item_key FROM item_snap WHERE ${SNAPS_IN} AND source = 'scan' GROUP BY item_key`).all(1, 0, 1).map((x) => x.detail).join(' ');
  assert.match(plan, /snapshots_mt|snapshots/, 'ab Schema 14 ueber die Staende der Zeitspanne');
  assert.doesNotMatch(plan, /SCAN item_snap/, 'nicht alle Zeilen');
  const out = forecast.festSignals(db, 1, fests, NOW);
  const l = out.get('2589');
  assert.ok(l && l.length === 2 && Math.abs(l[0].change - 0.5) < 1e-9, 'beide kommenden Feste mit +50 %');
  assert.equal(forecast.festSignals(db, 2, fests, NOW).size, 0, 'nur der eigene Markt');
  // Zwischenspeicher je Stunde (chance-client festSignalsOf)
  const cc = require('../src/core/chance-client');
  let now = NOW, calls = 0;
  const self = { db, now: () => now, fests: () => fests };
  const orig = forecast.festSignals;
  forecast.festSignals = (...a) => { calls++; return orig(...a); };
  try {
    const proto = {};
    cc.install(proto);
    const of = proto.festSignalsOf;
    assert.ok(of, 'festSignalsOf vorhanden');
    of.call(self, 1); of.call(self, 1);
    assert.equal(calls, 1, 'in derselben Stunde nur einmal');
    now += 3600;
    of.call(self, 1);
    assert.equal(calls, 2, 'naechste Stunde neu');
  } finally { forecast.festSignals = orig; }
  db.close();
});
