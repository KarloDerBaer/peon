'use strict';
// Tests fuer Broker-Verlauf und C3 (Gegenstaende, Gegenstand, Aufbewahrung): node --test test/
const test = require('node:test');
const assert = require('node:assert/strict');
const { sidOf } = require('./snap-helper');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { Service } = require('../src/core/service');
const { toLua } = require('../src/core/lua');
const broker = require('../src/core/broker');
const retention = require('../src/core/retention');

function tmp() { return fs.mkdtempSync(path.join(os.tmpdir(), 'peon-')); }
function fakeWow() {
  const wow = tmp();
  const sv = path.join(wow, 'WTF', 'Account', '123456789#2', 'SavedVariables');
  fs.mkdirSync(sv, { recursive: true });
  const ad = path.join(wow, 'Interface', 'AddOns', 'Peon_Bridge');
  fs.mkdirSync(ad, { recursive: true });
  fs.writeFileSync(path.join(ad, 'Peon_Bridge.toc'), '## Interface: 16001\n');
  return { wow, sv };
}
const M = 'Classic Beta PvE / Alliance';

// lokale Zeit eines Tages (Broker-Tag) zu einer Uhrzeit
function at(day, hour) { return broker.dayTime(day) - 12 * 3600 + hour * 3600; }

test('Broker-Tag wie im Spiel und zurueck', () => {
  const t = 1792700225;   // 22.10.2026
  const d = broker.dayOf(t);
  assert.equal(d, 20748);
  assert.equal(broker.dayOf(broker.dayTime(d)), d);
  assert.deepEqual(broker.keyInfo('2770'), { key: '2770', item: 2770, variant: null });
  assert.deepEqual(broker.keyInfo('6611:Klinge des Bären'), { key: '6611:Klinge des Bären', item: 6611, variant: 'Klinge des Bären' });
  assert.deepEqual(broker.keyInfo('15000:1047'), { key: '15000:1047', item: 15000, variant: null });
  assert.equal(broker.keyInfo('x'), null);
});

test('Broker-Verlauf einlesen, ersetzen, Namen', () => {
  const { wow, sv } = fakeWow();
  const day = 20748;
  const write = (d) => fs.writeFileSync(path.join(sv, 'Peon_Broker.lua'), 'PeonBrokerDB = ' + toLua({ markets: { [M]: { items: d } }, debug: false }));
  write({
    2770: { d: `${day - 2}:240:320:200:2;${day - 1}:130:170:90:1`, w: `${Math.floor((day - 40) / 7)}:100:150:80:5`, nm: 'Kupfererz', ql: 1 },
    '6611:Klinge des Wolfs': { d: `${day - 1}:9000:9000:1:1`, ql: 2 },
    999: { q: 0 },   // ohne Verlauf
  });
  const svc = new Service({ enable: ['broker-client'], dbDir: tmp(), now: () => at(day, 20) });
  svc.saveSettings({ wowDir: wow });
  const r = svc.broker.importBroker();
  assert.equal(r.length, 1);
  assert.deepEqual(r[0].markets, [{ key: M, items: 2, rows: 4 }]);
  const h = svc.broker.db.prepare("SELECT * FROM hist WHERE item_key = '2770' AND period = 'day' ORDER BY num").all();
  assert.equal(h.length, 2);
  assert.equal(h[0].min, 120); assert.equal(h[0].median, 160); assert.equal(h[0].qty, 100); assert.equal(h[0].n, 2);
  assert.equal(broker.dayOf(h[0].t), day - 2);
  const w = svc.broker.db.prepare("SELECT * FROM hist WHERE period = 'week'").get();
  assert.equal(w.median, 150); assert.equal(w.n, 5);
  const it = svc.broker.db.prepare("SELECT * FROM items WHERE key = '6611:Klinge des Wolfs'").get();
  assert.equal(it.name, 'Klinge des Wolfs'); assert.equal(it.quality, 2); assert.equal(it.variant, 'Klinge des Wolfs');
  // unveraenderte Datei wird nicht nochmal gelesen
  assert.equal(svc.broker.importBroker().length, 0);
  // neue Datei ersetzt die Werte (Broker hat verdichtet)
  write({ 2770: { d: `${day}:110:140:50:1`, nm: 'Kupfererz', ql: 1 } });
  const t2 = new Date(Date.now() + 5000); fs.utimesSync(path.join(sv, 'Peon_Broker.lua'), t2, t2);
  svc.broker.importBroker();
  assert.equal(svc.broker.db.prepare("SELECT COUNT(*) AS n FROM hist").get().n, 1);
  // kaputte Datei: Fehler im Protokoll, nichts geloescht
  fs.writeFileSync(path.join(sv, 'Peon_Broker.lua'), 'PeonBrokerDB = { ["markets"] = ');
  const t3 = new Date(Date.now() + 9000); fs.utimesSync(path.join(sv, 'Peon_Broker.lua'), t3, t3);
  const r3 = svc.broker.importBroker();
  assert.ok(r3[0].error);
  assert.equal(svc.broker.db.prepare("SELECT COUNT(*) AS n FROM hist").get().n, 1);
  svc.close();
});

test('Broker-Verlauf gepackt (Broker 0.130.0, e.x)', () => {
  const day = 20748;
  assert.deepEqual(broker.unpackItem({ m: 5, x: `d=s${day}:1:2:3:1\nss=tcap=n0\ts=s1:2:3:4\tt=n99\tok=b1\nlk=s|Hitem:1|h[A=B]|h` }),
    { m: 5, d: `${day}:1:2:3:1`, ss: { cap: 0, s: '1:2:3:4', t: 99, ok: true }, lk: '|Hitem:1|h[A=B]|h' });
  assert.deepEqual(broker.unpackItem({ m: 1 }), { m: 1 });
  const { wow, sv } = fakeWow();
  fs.writeFileSync(path.join(sv, 'Peon_Broker.lua'), 'PeonBrokerDB = ' + toLua({ markets: { [M]: { items: {
    2770: { ql: 1, x: `d=s${day - 1}:130:170:90:1\nnm=sKupfererz` },
    '6611:Klinge des Wolfs': { ql: 2, x: `d=s${day - 1}:9000:9000:1:1\nw=s${Math.floor((day - 40) / 7)}:100:150:80:5` },
  } } } }));
  const svc = new Service({ enable: ['broker-client'], dbDir: tmp(), now: () => at(day, 20) });
  svc.saveSettings({ wowDir: wow });
  const r = svc.broker.importBroker();
  assert.deepEqual(r[0].markets, [{ key: M, items: 2, rows: 3 }]);
  assert.equal(svc.broker.db.prepare("SELECT name FROM items WHERE key = '2770'").get().name, 'Kupfererz');
  assert.equal(svc.broker.db.prepare("SELECT name FROM items WHERE key = '6611:Klinge des Wolfs'").get().name, 'Klinge des Wolfs');
  svc.close();
});

// Datenbank mit Broker-Verlauf und eigenen Scans an mehreren Tagen
function setup() {
  const { wow, sv } = fakeWow();
  const day = 20748;
  fs.writeFileSync(path.join(sv, 'Peon_Broker.lua'), 'PeonBrokerDB = ' + toLua({ markets: { [M]: { items: {
    2770: { d: `${day - 9}:100:100:100:1;${day - 3}:100:100:100:1;${day - 1}:400:440:200:2`, nm: 'Kupfererz', ql: 1 },
    2589: { d: `${day - 3}:20:22:10:1`, nm: 'Leinenstoff', ql: 1 },
  } } } }));
  const queue = [];
  let k = 1;
  const scan = (t, rows) => queue.push({ id: `${t}-${k++}`, kind: 'scan', market: M, t, rows: rows.join('\n'), names: { 2770: 'Kupfererz|1', 2589: 'Leinenstoff|1', 15: 'Seltenes|3' } });
  // Tag-1: eigener Scan (gilt statt Broker), heute zwei Scans morgens und abends
  scan(at(day - 1, 9), ['2770;;;10;2000;;;3;;1', '2770;;;10;2400;;;3;;1']);
  scan(at(day, 8), ['2770;;;10;1500;;;3;;1', '2770;;;5;1000;;;2;;2', '2589;;;20;400;;;4;;1', '15;;;1;900000;;;4;;1']);
  scan(at(day, 20), ['2770;;;10;1800;;;3;;1', '2770;;;30;6000;;;3;;1', '15;;;1;1000000;;;4;;1']);
  queue.push({ id: `${at(day, 21)}-${k++}`, kind: 'live', market: M, t: at(day, 21), key: '2770', commodity: true, rows: '2770;;;5;;190;;1;123;1' });
  fs.writeFileSync(path.join(sv, 'Peon_Bridge.lua'), 'PeonBridgeDB = ' + toLua({ queue, fmt: 1 }));
  const svc = new Service({ enable: ['broker-client'], dbDir: tmp(), now: () => at(day, 22) });
  svc.saveSettings({ wowDir: wow });
  svc.broker.importGame();
  return { svc, day };
}

test('Gegenstandsliste: letzter Stand, weg, Mittel 7 Tage, Trend, Quellen', () => {
  const { svc } = setup();
  const l = svc.broker.itemList(M);
  assert.equal(l.items.length, 3);
  const cu = l.items.find((x) => x.key === '2770');
  assert.equal(cu.name, 'Kupfererz'); assert.equal(cu.inLast, true);
  assert.equal(cu.min, 180); assert.equal(cu.qty, 40); assert.equal(cu.auctions, 2);
  assert.equal(cu.median, 200);
  // Tagesmediane: Tag-3 Broker 100, Tag-1 eigener Scan 220 (statt Broker 220), heute Mittel der Scans
  assert.ok(cu.avg7 > 100 && cu.avg7 < 220);
  assert.deepEqual(cu.sources, { scan: 3, live: 1, broker: 3 });
  const le = l.items.find((x) => x.key === '2589');
  assert.equal(le.inLast, false, 'im letzten Scan nicht dabei');
  assert.equal(le.qty, 0);
  assert.equal(le.min, 20, 'letzter gesehener Wert');
  const s = l.items.find((x) => x.key === '15');
  assert.equal(s.quality, 3); assert.equal(s.min, 1000000);
  svc.close();
});

test('Gegenstand: Verlauf, Vorrang eigener Tage, aktueller Stand, Muster, Preisstufen', () => {
  const { svc, day } = setup();
  const d = svc.broker.itemDetail(M, '2770', 'all');
  assert.equal(d.name, 'Kupfererz');
  assert.equal(d.own.length, 4);
  assert.equal(d.counts.scan, 3); assert.equal(d.counts.live, 1);
  const bdays = d.broker.map((x) => broker.dayOf(x.t));
  assert.deepEqual(bdays, [day - 9, day - 3], 'Broker-Tag mit eigenem Scan entfaellt');
  assert.equal(d.current.source, 'live'); assert.equal(d.current.min, 190);
  assert.ok(d.median7 > 0 && d.days7 === 3);
  assert.equal(d.low14, 100);
  assert.ok(d.pattern && d.pattern.scans === 3);
  const mon = d.pattern.cells.flat().filter(Boolean);
  assert.equal(mon.length, 3);
  assert.equal(d.levels.t, at(day, 20));
  assert.deepEqual(d.levels.list, [{ price: 180, qty: 10, auctions: 1, cum: 10 }, { price: 200, qty: 30, auctions: 1, cum: 40 }]);
  // Zeitraum 1 Tag: nur heute
  const d1 = svc.broker.itemDetail(M, '2770', '1d');
  assert.equal(d1.own.length, 3);
  assert.equal(d1.broker.length, 0);
  // unbekannt
  assert.equal(svc.broker.itemDetail('X / Horde', '1', 'all'), null);
  const none = svc.broker.itemDetail(M, '424242', 'all');
  assert.equal(none.own.length, 0); assert.equal(none.levels, null);
  svc.close();
});

test('Aufbewahrung: Verdichten zu Stunden- und Tageswerten, Schaetzung', () => {
  const { svc, day } = setup();
  const db = svc.broker.db;
  const before = db.prepare('SELECT COUNT(*) AS n FROM item_snap').get().n;
  // 0 = unbegrenzt: nichts passiert
  svc.saveSettings({ keepDays: 0 });
  assert.deepEqual(svc.broker.prune(), { snaps: 0, hours: 0, blobs: 0, pairs: 0 });
  // nur 1 Tag fein: der Scan von Tag-1 wird zu 3-Stunden-Werten, seine Angebote bleiben (eigene Scans 14 Tage, ab 0.40.0)
  svc.saveSettings({ keepDays: 1 });
  const r = svc.broker.prune();
  assert.equal(r.blobs, 0);
  assert.equal(r.snaps, 1);
  assert.equal(db.prepare('SELECT COUNT(*) AS n FROM item_snap').get().n, before - 1);
  const h = db.prepare("SELECT * FROM item_hour WHERE item_key = '2770'").get();
  assert.equal(h.n, 1); assert.equal(h.median, 220);
  assert.equal(h.hour, require('../src/core/db').slotHour(h.t), 'Abschnitt von 3 Std. in Ortszeit');
  assert.equal(h.med_lo, 220); assert.equal(h.med_hi, 220);
  // Verlauf zeigt den Stundenwert, Broker-Tag bleibt ausgeblendet
  const d = svc.broker.itemDetail(M, '2770', 'all');
  assert.equal(d.hours.length, 1);
  assert.deepEqual(d.broker.map((x) => broker.dayOf(x.t)), [day - 9, day - 3]);
  // Stundenwerte aelter als hourDays werden Tageswerte
  retention.prune(db, { keepDays: 1, hourDays: 0.5, now: at(day, 22) });
  assert.equal(db.prepare('SELECT COUNT(*) AS n FROM item_hour').get().n, 0);
  assert.equal(db.prepare("SELECT n FROM item_day WHERE item_key = '2770'").get().n, 1);
  // Zusammenfuehren: zweimal in denselben Abschnitt -> gewichtetes Mittel, tiefster und hoechster Median
  db.prepare("INSERT INTO item_snap(sid, market_id, item_key, t, source, min, median, qty, auctions) VALUES (?, 1, 'z', ?, 'scan', 10, 10, 1, 1)").run(sidOf(db, 'x', 1, at(day - 5, 10)), at(day - 5, 10));
  db.prepare("INSERT INTO item_snap(sid, market_id, item_key, t, source, min, median, qty, auctions) VALUES (?, 1, 'z', ?, 'scan', 40, 40, 1, 1)").run(sidOf(db, 'y', 1, at(day - 5, 10) + 60), at(day - 5, 10) + 60);
  retention.prune(db, { keepDays: 1, hourDays: 0, now: at(day, 22) });
  db.prepare("INSERT INTO item_snap(sid, market_id, item_key, t, source, min, median, qty, auctions) VALUES (?, 1, 'z', ?, 'scan', 100, 100, 1, 1)").run(sidOf(db, 'w', 1, at(day - 5, 10) + 120), at(day - 5, 10) + 120);
  retention.prune(db, { keepDays: 1, hourDays: 0, now: at(day, 22) });
  const z = db.prepare("SELECT * FROM item_hour WHERE item_key = 'z'").get();
  assert.equal(z.n, 3); assert.equal(z.median, 50);
  assert.equal(z.med_lo, 10); assert.equal(z.med_hi, 100);
  // Schaetzung
  const e30 = svc.broker.retention(30), e90 = svc.broker.retention(90);
  assert.ok(e30.measured);
  assert.ok(e30.perScan > 0 && e30.scansPerDay >= 1);
  assert.ok(e90.fine > e30.fine && e90.total > e30.total);
  assert.equal(svc.broker.retention(0).fine, 0);
  svc.close();
});

test('Echte Daten: Broker-Verlauf und Scan vom 22.10.2026', () => {
  const fb = path.join(__dirname, 'fixtures', 'Peon_Broker_echt.lua');
  const fc = path.join(__dirname, 'fixtures', 'Peon_Bridge_echt.lua');
  if (!fs.existsSync(fb) || !fs.existsSync(fc)) return;
  const { wow, sv } = fakeWow();
  fs.copyFileSync(fb, path.join(sv, 'Peon_Broker.lua'));
  fs.copyFileSync(fc, path.join(sv, 'Peon_Bridge.lua'));
  const svc = new Service({ enable: ['broker-client'], dbDir: tmp(), now: () => 1792700225 + 3600 });
  svc.saveSettings({ wowDir: wow });
  const t0 = Date.now();
  const r = svc.broker.importGame();
  const ms = Date.now() - t0;
  assert.equal(r.imported, 1);
  assert.equal(r.broker.length, 1);
  const bm = r.broker[0].markets.find((m) => m.key === M);
  assert.ok(bm.items > 2000);
  const t1 = Date.now();
  const l = svc.broker.itemList(M);
  const msList = Date.now() - t1;
  assert.ok(l.items.length >= 2773);
  const cu = l.items.find((x) => x.key === '2770');
  assert.equal(cu.name, 'Kupfererz');
  const t2 = Date.now();
  const d = svc.broker.itemDetail(M, '2770', 'all');
  const msItem = Date.now() - t2;
  // Broker-Tage 30.09. bis 03.10. bleiben, der 22.10. kommt aus dem eigenen Scan
  assert.deepEqual(d.broker.map((x) => x.num), [20726, 20727, 20728, 20729]);
  assert.equal(d.own.length, 1);
  assert.ok(d.levels.list.length > 0);
  const named = l.items.filter((x) => x.name).length;
  console.log(`  echt: ${l.items.length} Gegenstaende (${named} mit Namen), Einlesen ${ms} ms, Liste ${msList} ms, Gegenstand ${msItem} ms`);
  svc.close();
});

test('C4: Langzeit-Teil wie Broker (Rechenmodell Kapitel 8, Beispiel Leinenstoff)', () => {
  const longterm = require('../src/core/longterm');
  // Leinenstoff 30.09./01.10./02.10.: 1s 10c / 99c / 79c (Rechenmodell 7.3)
  const r = longterm.compute(new Map([[20726, { value: 110, own: false }], [20727, { value: 99, own: false }], [20728, { value: 79, own: true }]]), 20728);
  assert.equal(r.mitte, 99);
  assert.ok(Math.abs(r.schw - 1.4826 * 11 / 99) < 1e-12);
  const w = [0.5 ** (2 / 3), 0.5 ** (1 / 3), 1];
  assert.ok(Math.abs(r.lang - (110 * w[0] + 99 * w[1] + 79 * w[2]) / (w[0] + w[1] + w[2])) < 1e-9);
  assert.equal(r.days, 3); assert.equal(r.src, 'eb');
  // Bereich wie im Rechenmodell: RW 89c -> 74c bis 1s 03c
  assert.equal(Math.floor(89 * (1 - r.schw)), 74); assert.equal(Math.floor(89 * (1 + r.schw)), 103);
  assert.equal(longterm.encode(r), `99:${Math.round(r.schw * 10000)}:${Math.round(r.lang)}:3:eb`);
  // weniger als 3 Tage: nichts; Schwankung mindestens 5 %; Ausreisser gekuerzt
  assert.equal(longterm.compute(new Map([[1, { value: 5 }], [2, { value: 5 }]]), 2), null);
  const flat = longterm.compute(new Map([[1, { value: 100 }], [2, { value: 100 }], [3, { value: 100 }], [4, { value: 100000 }]]), 4);
  assert.equal(flat.schw, 0.05);
  assert.equal(flat.mitte, 100);
  assert.ok(flat.lang <= 115, 'Ausreisser auf MITTE x (1 + 3 x SCHW) gekuerzt');
});

test('C4: Data.lua mit Langzeit-Teil, eigene Tage vor Broker, neu bei Aenderung', () => {
  const { parseLua } = require('../src/core/lua');
  const { svc, day } = setup();
  const ad = path.join(svc.settings.wowDir, 'Interface', 'AddOns', 'Peon_Bridge');
  const data = parseLua(fs.readFileSync(path.join(ad, 'Data.lua'))).PeonBridgeData;
  const mk = data.markets[M];
  assert.ok(mk && mk.day === day && mk.t > 0);
  // Kupfererz: Tag-9 Broker 100 (ausserhalb 14 Tage? nein, drin), Tag-3 Broker 100, Tag-1 eigener Scan 220 statt Broker, heute Mittel der zwei Scans
  const v = String(mk.items[2770]).split(':');
  assert.equal(v[3], '4'); assert.equal(v[4], 'eb');
  // Leinenstoff nur 2 Tage (Broker Tag-3, eigener Scan heute): nicht drin
  assert.equal(mk.items[2589], undefined);
  const detail = svc.broker.itemDetail(M, '2770', 'all');
  assert.equal(detail.longterm.days, 4);
  // unveraendert: Data.lua bleibt; neuer Tag aendert die Werte
  const t1 = fs.statSync(path.join(ad, 'Data.lua')).mtimeMs;
  assert.equal(svc.broker.importGame().ack, null);
  assert.equal(fs.statSync(path.join(ad, 'Data.lua')).mtimeMs, t1);
  svc.now = () => at(day + 1, 10);
  const r = svc.broker.importGame();
  assert.ok(r.ack && r.ack.items >= 1, 'neuer Tag: Data.lua neu geschrieben');
  assert.equal(parseLua(fs.readFileSync(path.join(ad, 'Data.lua'))).PeonBridgeData.markets[M].day, day + 1);
  svc.close();
});

// Stundenwert von Hand, damit die Tests ohne viele Scans auskommen
function addHour(db, key, t) {
  db.prepare("INSERT OR REPLACE INTO item_hour(market_id, item_key, source, hour, t, min, median, p25, p75, qty, auctions, n) VALUES (1, ?, 'scan', ?, ?, 10, 10, 10, 10, 1, 1, 1)")
    .run(key, require('../src/core/db').slotHour(t), t);
}

test('Aufbewahrung: 3-Stunden-Werte bleiben mindestens 28 Tage, auch bei kleinerem Wert in den Einstellungen', () => {
  const { svc, day } = setup();
  const db = svc.broker.db;
  addHour(db, 'jung', at(day - 20, 12));
  addHour(db, 'alt', at(day - 40, 12));
  svc.saveSettings({ hourDays: 5 });
  svc.broker.prune();
  const keys = db.prepare('SELECT item_key FROM item_hour').all().map((r) => r.item_key);
  assert.ok(keys.includes('jung'), 'die Muster brauchen ihn noch');
  assert.ok(!keys.includes('alt'));
  assert.equal(db.prepare("SELECT n FROM item_day WHERE item_key = 'alt'").get().n, 1);
  svc.close();
});

test('Aufbewahrung im Hintergrund: gleiches Ergebnis wie am Stueck, anderes laeuft dazwischen, kein zweiter Lauf', async () => {
  const a = setup(), b = setup();
  for (const { svc, day } of [a, b]) {
    for (let d = 20; d < 50; d++) addHour(svc.broker.db, 'k', at(day - d, 12));
    svc.saveSettings({ hourDays: 30 });
  }
  const whole = a.svc.broker.prune();
  let ticks = 0;
  const timer = setInterval(() => { ticks++; }, 0);
  const run = b.svc.broker.pruneInBackground();
  assert.equal(b.svc.broker.pruning, true);
  assert.equal(b.svc.overview().pruning, true);
  assert.equal(await b.svc.broker.pruneInBackground(), null, 'laeuft schon');
  const bg = await run;
  clearInterval(timer);
  assert.ok(ticks > 0, 'dazwischen kommt das Programm dran');
  assert.equal(bg.hours, whole.hours);
  assert.equal(b.svc.broker.pruning, false);
  const days = (s) => s.broker.db.prepare("SELECT COUNT(*) AS n FROM item_day WHERE item_key = 'k'").get().n;
  assert.equal(days(b.svc), days(a.svc));
  assert.ok(days(b.svc) > 0);
  a.svc.close(); b.svc.close();
});

test('Aufbewahrung: Beenden waehrend des Aufraeumens ist sicher', async () => {
  const { svc, day } = setup();
  for (let d = 70; d < 200; d++) addHour(svc.broker.db, 'k', at(day - d, 12));
  const run = svc.broker.pruneInBackground();
  svc.close();
  await run;
  assert.equal(svc.broker.pruning, false);
});

test('Aufbewahrung: Die Datei schrumpft, auch wenn nur Stundenwerte wegfallen', () => {
  const { svc, day } = setup();
  const db = svc.broker.db;
  assert.equal(db.prepare('PRAGMA auto_vacuum').get().auto_vacuum, 2, 'neue Datenbank laesst sich schrittweise verkleinern');
  const t = at(day - 100, 12), hour = require('../src/core/db').slotHour(t), n = 250000;
  const ins = db.prepare("INSERT INTO item_hour_n(market_id, hour, kid, source, t, min, median, p25, p75, qty, auctions, n) VALUES (1, ?, ?, 'scan', ?, 10.5, 10.5, 10.5, 10.5, 1.5, 1.5, 1)");
  db.exec('BEGIN');
  for (let i = 0; i < n; i++) ins.run(hour, 1000 + i, t);
  db.exec('COMMIT');
  db.prepare('PRAGMA wal_checkpoint(TRUNCATE)').get();
  const before = fs.statSync(db.file).size;
  assert.ok(before > 20 * 1024 * 1024);
  const r = svc.broker.prune();
  assert.equal(r.snaps, 0);
  assert.equal(r.hours, n);
  // Es bleiben gleich viele Tageswerte, also einmal ganz weg, damit der Platz wirklich frei wird
  db.exec('DELETE FROM item_day_n');
  svc.broker.prune();
  assert.ok(fs.statSync(db.file).size < before / 2, 'Platz ist zurueck bei Windows');
  svc.close();
});

test('Alte Datenbank wird beim Oeffnen umgestellt, Daten bleiben', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'peon-av-'));
  const { DatabaseSync } = require('node:sqlite');
  const old = new DatabaseSync(path.join(dir, 'broker-client.db'));
  old.exec("PRAGMA journal_mode = WAL; CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT); INSERT INTO meta VALUES ('x', '1');");
  old.close();
  const db = require('../src/core/db').openDb(dir);
  assert.equal(db.prepare('PRAGMA auto_vacuum').get().auto_vacuum, 2);
  assert.equal(db.prepare("SELECT value FROM meta WHERE key = 'x'").get().value, '1');
  db.close();
  fs.rmSync(dir, { recursive: true, force: true });
});

test('Schaetzung: Stundenwerte zaehlen, Vorlagen, Warnung nur wenn wirklich Daten betroffen sind', () => {
  const { svc, day } = setup();
  const b = svc.broker;
  assert.ok(b.retention(14, 365).hour > b.retention(14, 60).hour);
  assert.equal(b.retention(60, 60).hour, 0);
  assert.ok(b.retention(14, 60).dayFirstYear > b.retention(14, 365).dayFirstYear);
  assert.equal(b.retention(14, 365).dayFirstYear, 0, 'im ersten Jahr noch keine Tageswerte');
  assert.ok(b.retention(14, 60).dayPerYear > 0);
  const e = b.retention(14, 60);
  assert.deepEqual(e.presets.map((p) => [p.key, p.keepDays, p.hourDays]), [['sparsam', 3, 28], ['ausgewogen', 7, 28], ['ausfuehrlich', 14, 90], ['alles', 30, 365]]);
  const totals = e.presets.map((p) => p.total);
  assert.deepEqual([...totals].sort((x, y) => x - y), totals, 'aufsteigend');
  assert.equal(b.retention(7, 28).total, totals[1], 'gleiche Rechnung wie die Vorlage');
  // Der aelteste Scan im Beispiel ist einen Tag alt
  assert.equal(b.retention(30, 60).wouldCompact, false);
  assert.equal(b.retention(0, 60).wouldCompact, false);
  addHour(b.db, 'alt', at(day - 100, 12));
  assert.equal(b.retention(30, 60).wouldCompact, true);
  assert.equal(b.retention(30, 180).wouldCompact, false);
  svc.close();
});

test('0.40.0: Angebote der API nach 2 Tagen, eigener Scans nach 14 Tagen weg, Live-Abfragen nach 7 Tagen ganz', () => {
  const { openDb } = require('../src/core/db');
  const game = require('../src/core/game');
  const db = openDb(tmp());
  const now = 1794000000, D = 86400;
  const put = (id, kind, art, t, extra = {}) => game.importEntry(db, { id, kind, art, market: M, t, rows: '2589;;;20;100;;;4;;1', ...extra }, null);
  put('api-a', 'scan', 'api', now - 3 * D);
  put('api-b', 'scan', 'api', now - 1 * D);
  put('own-a', 'scan', 'moment', now - 15 * D);
  put('own-b', 'scan', 'moment', now - 5 * D);
  put('live-a', 'live', 'moment', now - 8 * D, { key: '2589' });
  put('live-b', 'live', 'moment', now - 2 * D, { key: '2589' });
  const res = retention.prune(db, { keepDays: 30, hourDays: 60, now });
  const blob = (id) => db.prepare('SELECT rows IS NOT NULL AS b FROM snapshots WHERE id = ?').get(id);
  assert.equal(blob('api-a').b, 0, 'API aelter als 2 Tage: Angebote weg');
  assert.equal(blob('api-b').b, 1);
  assert.equal(blob('own-a').b, 0, 'eigener Scan aelter als 14 Tage');
  assert.equal(blob('own-b').b, 1);
  assert.equal(blob('live-a'), undefined, 'Live-Abfrage aelter als 7 Tage ganz weg');
  assert.equal(db.prepare("SELECT COUNT(*) AS n FROM item_snap WHERE sid = (SELECT sid FROM snapshots WHERE id = 'live-a')").get().n, 0);
  assert.equal(blob('live-b').b, 1);
  assert.equal(db.prepare("SELECT COUNT(*) AS n FROM item_snap WHERE sid = (SELECT sid FROM snapshots WHERE id = 'api-a')").get().n, 1, 'Kennzahlen bleiben');
  assert.ok(res.blobs === 2 && res.live === 1);
  db.close();
});

test('Schema 14: alte Datenbank umstellen, Kennzahlen aelter als 7 Tage als 3-Stunden-Werte, juengere mit Zahl je Stand', () => {
  const { DatabaseSync } = require('node:sqlite');
  const { openDb, slotHour } = require('../src/core/db');
  const dir = tmp();
  const now = 1794000000, D = 86400;
  const old = new DatabaseSync(path.join(dir, 'broker-client.db'));
  old.exec(`CREATE TABLE snapshots (id TEXT PRIMARY KEY, market_id INTEGER NOT NULL, source TEXT NOT NULL, art TEXT NOT NULL, t INTEGER NOT NULL,
      char TEXT, build TEXT, broker TEXT, region INTEGER, account TEXT, total INTEGER, offers INTEGER, lines INTEGER, items INTEGER, partial INTEGER,
      item_key TEXT, commodity INTEGER, rows BLOB, imported INTEGER);
    CREATE TABLE item_snap (snapshot_id TEXT NOT NULL, market_id INTEGER NOT NULL, item_key TEXT NOT NULL, t INTEGER NOT NULL, source TEXT NOT NULL,
      min REAL, median REAL, p25 REAL, p75 REAL, qty INTEGER, auctions INTEGER, PRIMARY KEY (snapshot_id, item_key));
    CREATE INDEX item_snap_mkt ON item_snap(market_id, item_key, t); CREATE INDEX item_snap_t ON item_snap(t);
    CREATE TABLE item_hour (market_id INTEGER NOT NULL, item_key TEXT NOT NULL, source TEXT NOT NULL, hour INTEGER NOT NULL, t INTEGER NOT NULL,
      min REAL, median REAL, p25 REAL, p75 REAL, qty REAL, auctions REAL, n INTEGER NOT NULL, PRIMARY KEY (market_id, item_key, source, hour));
    CREATE INDEX item_hour_t ON item_hour(t);
    CREATE TABLE list_cache (market_id INTEGER PRIMARY KEY, sig TEXT, data BLOB);`);
  const snap = old.prepare("INSERT INTO snapshots(id, market_id, source, art, t) VALUES (?, 1, ?, 'api', ?)");
  const row = old.prepare("INSERT INTO item_snap VALUES (?, 1, 'k', ?, ?, ?, ?, ?, ?, 5, 5)");
  // zwei Staende im selben alten Abschnitt (10 und 30), ein junger Stand, eine alte und eine junge Live-Abfrage
  const t0 = now - 10 * D;
  const base = slotHour(t0) * 3600;
  snap.run('a', 'scan', base + 600); row.run('a', base + 600, 'scan', 10, 10, 10, 10);
  snap.run('b', 'scan', base + 4200); row.run('b', base + 4200, 'scan', 30, 30, 30, 30);
  snap.run('c', 'scan', now - D); row.run('c', now - D, 'scan', 50, 50, 50, 50);
  snap.run('la', 'live', now - 9 * D); row.run('la', now - 9 * D, 'live', 1, 1, 1, 1);
  snap.run('lb', 'live', now - 2 * D); row.run('lb', now - 2 * D, 'live', 2, 2, 2, 2);
  old.prepare("INSERT INTO item_hour VALUES (1, 'k', 'scan', ?, ?, 20, 20, 20, 20, 5, 5, 2)").run(Math.floor((base + 7000) / 3600), base + 7000);
  old.close();
  const db = openDb(dir, { now });
  const cols = db.prepare('PRAGMA table_info(item_snap)').all().map((c) => c.name);
  assert.ok(cols.includes('sid') && !cols.includes('snapshot_id'), 'neue Spalte sid');
  const young = db.prepare("SELECT i.median FROM item_snap i JOIN snapshots s ON s.sid = i.sid WHERE s.id = 'c'").get();
  assert.equal(young.median, 50, 'junger Stand bleibt je Stand');
  assert.ok(db.prepare("SELECT 1 FROM item_snap i JOIN snapshots s ON s.sid = i.sid WHERE s.id = 'lb'").get(), 'junge Live-Abfrage bleibt');
  assert.equal(db.prepare("SELECT COUNT(*) AS n FROM snapshots WHERE id = 'la'").get().n, 0, 'alte Live-Abfrage weg');
  const h = db.prepare("SELECT * FROM item_hour WHERE item_key = 'k'").all();
  assert.equal(h.length, 1, 'alter Abschnitt: ein 3-Stunden-Wert');
  assert.equal(h[0].hour, slotHour(base));
  assert.equal(h[0].n, 4, 'zwei Staende und ein Stundenwert mit 2');
  assert.ok(Math.abs(h[0].median - (10 + 30 + 20 * 2) / 4) < 1e-9, 'gewichtetes Mittel');
  assert.equal(h[0].med_lo, 10); assert.equal(h[0].med_hi, 30);
  assert.equal(db.prepare("SELECT COUNT(*) AS n FROM sqlite_master WHERE name IN ('item_snap_t', 'item_hour_t')").get().n, 0, 'alte Suchhilfen weg');
  db.close();
  // zweites Oeffnen: nichts mehr zu tun
  const again = openDb(dir, { now });
  assert.equal(again.prepare("SELECT COUNT(*) AS n FROM item_hour").get().n, 1);
  again.close();
});
