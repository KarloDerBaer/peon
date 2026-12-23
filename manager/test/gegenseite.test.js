'use strict';
// Schema 17 (Manager 0.66.0): Zahl je Gegenstand, Ansichten unter den alten Namen, Gegenseite kurz, kuerzere Fristen
const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { openDb, keyIds, tx, SALES_KEEP_DAYS } = require('../src/core/db');
const { lightMarkets, lightDayCut, lightSnapCut, dayHour, LIGHT_DAYS } = require('../src/core/light');
const { open16 } = require('./alt-helper');
const compare = require('../src/core/compare');
const retention = require('../src/core/retention');
const sales = require('../src/core/sales');
const game = require('../src/core/game');
const { SnapIndex } = require('../src/core/snapindex');

const D = 86400, TODAY = 20800, NOW = TODAY * D + 15 * 3600;
const tmp = () => fs.mkdtempSync(path.join(os.tmpdir(), 'peon-gs-'));
const n = (db, sql, ...a) => Number(db.prepare(sql).get(...a).n);

// Allianz (gespielt, ein eigener Scan), Neutral und Horde (nur API). Staende alle 6 Std., Tage davor als 3-Stunden-Werte
function fill(db) {
  const mk = db.prepare('INSERT INTO markets(id, key) VALUES (?, ?)');
  mk.run(1, 'Test PvE / Alliance'); mk.run(2, 'Test PvE / Neutral'); mk.run(3, 'Test PvE / Horde');
  const snap = db.prepare("INSERT INTO snapshots(id, market_id, source, art, t, partial, rows, sid, items) VALUES (?, ?, 'scan', ?, ?, 0, x'00', ?, 2)");
  const row = db.prepare("INSERT INTO item_snap(sid, market_id, item_key, t, source, min, median, p25, p75, qty, auctions) VALUES (?, ?, ?, ?, 'scan', ?, ?, ?, ?, 7, 3)");
  const hour = db.prepare("INSERT INTO item_hour(market_id, hour, item_key, source, t, min, median, p25, p75, qty, auctions, n, med_lo, med_hi) VALUES (?, ?, ?, 'scan', ?, ?, ?, ?, ?, 7, 3, 3, ?, ?)");
  let sid = 0;
  for (const m of [1, 2, 3]) {
    if (m === 1) { snap.run('own', 1, 'moment', NOW - 3 * D - 60, ++sid); }
    for (let t = NOW - 6 * D + 7.5 * 3600; t <= NOW; t += 5 * 3600) {
      snap.run(`${m}-${t}`, m, 'api', t, ++sid);
      for (const [k, p] of [['2589', 100], ['3075:des Wolfs', 5000]]) { const v = p * m + ((t / 3600) % 24); row.run(sid, m, k, t, v, v * 1.2, v, v * 2); }
    }
    for (let d = 25; d > 7; d--) for (const h of [0, 12, 22, 23]) {
      const t = (TODAY - d) * D + h * 3600 + 1800, v = 100 * m + h * 9;
      hour.run(m, Math.floor(t / 3600), '2589', t, v, v, v, v, v - 1, v + 1);
    }
    db.prepare("INSERT INTO item_day(market_id, item_key, source, day, t, min, median, n) VALUES (?, '2589', 'scan', 20760, ?, 1, 1, 1)").run(m, 20760 * D);
    for (const d of [TODAY - 100, TODAY - 80, TODAY - 1]) db.prepare("INSERT INTO sales_day(market_id, item_key, day, secs, cmp, sold, expired, value, max_sold) VALUES (?, '2589', ?, 86400, 24, 10, 1, 1000, 100)").run(m, d);
    db.prepare("INSERT INTO sale_px(market_id, item_key, day, b, qty) VALUES (?, '2589', ?, 230, 4)").run(m, TODAY - 1);
    db.prepare("INSERT INTO sale_life(market_id, item_key, day, b, h, qty) VALUES (?, '2589', ?, 230, 2, 4)").run(m, TODAY - 1);
    db.prepare('INSERT INTO auc_first(market_id, id, t) VALUES (?, 5, ?)').run(m, NOW);
    const ch = db.prepare("INSERT INTO chance_log(market_id, item_key, kind, day, t, shown, data) VALUES (?, '2589', 's', ?, ?, ?, '{}')");
    ch.run(m, TODAY - 20, NOW - 20 * D, 0); ch.run(m, TODAY - 21, NOW - 21 * D, 1); ch.run(m, TODAY - 5, NOW - 5 * D, 0);
    const fc = db.prepare("INSERT INTO forecast_log(market_id, item_key, day, t, dir, days, sure, signals, checked) VALUES (?, '2589', ?, ?, 1, 3, 'low', '[]', ?)");
    fc.run(m, TODAY - 40, NOW - 40 * D, 1); fc.run(m, TODAY - 41, NOW - 41 * D, null); fc.run(m, TODAY - 10, NOW - 10 * D, 1);
  }
  db.prepare("INSERT INTO chance_rate(t, origin, market, item_key, up) VALUES (1, 'manager', 'Test PvE / Horde', '2589', 1)").run();
}

function migrated() {
  const dir = tmp();
  const old = open16(dir, NOW);
  fill(old);
  const before = {};
  for (const t of ['item_snap', 'item_hour', 'item_day', 'sale_px', 'sale_life']) before[t] = old.prepare(`SELECT * FROM ${t} WHERE market_id < 3 ORDER BY 1, 2, 3, 4, 5`).all();
  before.sales_day = old.prepare(`SELECT * FROM sales_day WHERE market_id < 3 AND day >= ${TODAY - SALES_KEEP_DAYS} ORDER BY 1, 2, 3`).all();
  const snaps = new SnapIndex(old);
  const cmp = compare.computePair(old, 1, 2, { now: NOW, enemyId: 3, snaps });
  const mins = snaps.dayMins(3, NOW, LIGHT_DAYS);
  old.close();
  return { dir, before, cmp, mins, db: openDb(dir, { now: NOW }) };
}

test('Schema 17: Umstellung behaelt alle Werte der eigenen Maerkte, zweites Oeffnen aendert nichts', () => {
  const { dir, before, db } = migrated();
  const check = (d) => {
    for (const [t, rows] of Object.entries(before)) {
      assert.ok(rows.length, t);
      const o = t === 'sales_day' ? '1, 2, 3' : '1, 2, 3, 4, 5';
      assert.deepEqual(d.prepare(`SELECT * FROM ${t} WHERE market_id < 3 ORDER BY ${o}`).all(), rows, t);
    }
  };
  check(db);
  assert.equal(n(db, "SELECT COUNT(*) AS n FROM sales_day WHERE market_id = 1 AND day = ?", TODAY - 100), 0, 'Absatz aelter als 90 Tage weg');
  assert.equal(db.prepare("SELECT value FROM meta WHERE key = 'schema'").get().value, '17');
  assert.equal(n(db, "SELECT COUNT(*) AS n FROM sqlite_master WHERE name LIKE 'opp_%'"), 0);
  assert.deepEqual(db.prepare('SELECT day, shown FROM chance_log WHERE market_id = 1 ORDER BY day').all().map((x) => [x.day, x.shown]), [[TODAY - 21, 1], [TODAY - 5, 0]]);
  assert.deepEqual(db.prepare('SELECT day FROM forecast_log WHERE market_id = 1 ORDER BY day').all().map((x) => x.day), [TODAY - 41, TODAY - 10], 'offene bleiben');
  db.close();
  const again = openDb(dir, { now: NOW });
  check(again);
  again.close();
});

test('Schema 17: Gegenseite behaelt neuesten Stand und 14 Tageswerte, der Markttausch rechnet damit gleich', () => {
  const { db, cmp, mins } = migrated();
  assert.deepEqual([...lightMarkets(db)], [3]);
  for (const t of ['item_day', 'sales_day', 'sale_px', 'sale_life', 'auc_first', 'chance_log', 'forecast_log']) {
    assert.equal(n(db, `SELECT COUNT(*) AS n FROM ${t} WHERE market_id = 3`), 0, t);
    assert.ok(n(db, `SELECT COUNT(*) AS n FROM ${t} WHERE market_id = 1`) > 0, t);
  }
  assert.equal(n(db, 'SELECT COUNT(*) AS n FROM chance_rate'), 1, 'Rueckmeldungen bleiben');
  assert.equal(n(db, 'SELECT COUNT(*) AS n FROM snapshots WHERE market_id = 3 AND rows IS NOT NULL'), 1);
  assert.equal(n(db, 'SELECT MIN(t) AS n FROM item_snap WHERE market_id = 3') >= lightSnapCut(NOW), true);
  const h = db.prepare("SELECT hour, n FROM item_hour WHERE market_id = 3 AND item_key = '2589' ORDER BY hour").all();
  assert.ok(h.every((x) => x.hour === dayHour(x.hour * 3600)) && h[0].hour * 3600 >= lightDayCut(NOW));
  assert.equal(new Set(h.map((x) => x.hour)).size, h.length);
  assert.ok(h.length >= LIGHT_DAYS - 3, `${h.length} Tageswerte`);
  // gleiche Tagespreise wie vorher, Tage in Ortszeit (gerechnet wie im Programm ueber den Zwischenspeicher)
  const snaps = new SnapIndex(db);
  const flat = (m) => [...m].flatMap(([k, d]) => [...d].map(([day, x]) => [`${k}|${day}`, Math.round(x.min * 1e6) / 1e6])).sort((a, b) => (a[0] < b[0] ? -1 : 1));
  assert.ok(mins.size === 2);
  assert.deepEqual(flat(snaps.dayMins(3, NOW, LIGHT_DAYS)), flat(mins));
  const now = compare.computePair(db, 1, 2, { now: NOW, enemyId: 3, snaps });
  assert.ok(cmp.items.length > 0);
  assert.deepEqual(now, cmp);
  db.close();
});

test('Aufraeumen: Gegenseite wird laufend verdichtet, eigene Maerkte bleiben bei ihren Stufen, zweiter Lauf aendert nichts', () => {
  const { db } = migrated();
  const later = NOW + 3 * D;
  for (let t = NOW + 6 * 3600; t <= later; t += 6 * 3600) for (const m of [1, 3]) {
    tx(db, () => game.importEntry(db, { id: `neu-${m}-${t}`, kind: 'scan', art: 'api', market: m === 1 ? 'Test PvE / Alliance' : 'Test PvE / Horde', t, rows: '2589;;;20;100;;;4;;1' }, null));
  }
  const own = n(db, 'SELECT COUNT(*) AS n FROM item_snap WHERE market_id = 1');
  retention.prune(db, { keepDays: 30, hourDays: 60, now: later });
  assert.equal(n(db, 'SELECT COUNT(*) AS n FROM item_snap WHERE market_id = 1'), own);
  assert.ok(n(db, 'SELECT MIN(t) AS n FROM item_snap WHERE market_id = 3') >= lightSnapCut(later));
  assert.ok(n(db, 'SELECT MIN(hour) AS n FROM item_hour WHERE market_id = 3') * 3600 >= lightDayCut(later));
  assert.equal(n(db, 'SELECT COUNT(*) AS n FROM snapshots WHERE market_id = 3 AND rows IS NOT NULL'), 1);
  const all = () => db.prepare('SELECT * FROM item_hour ORDER BY 1, 2, 3').all();
  const a = all();
  const r = retention.prune(db, { keepDays: 30, hourDays: 60, now: later });
  assert.deepEqual([r.snaps, r.hours], [0, 0]);
  assert.deepEqual(all(), a);
  db.close();
});

test('Gegenseite: nur ohne Daten aus dem Spiel und nur neben der gespielten Fraktion', () => {
  const db = openDb(tmp());
  const mk = (id, key) => db.prepare('INSERT INTO markets(id, key) VALUES (?, ?)').run(id, key);
  const stand = (id, mid, art) => db.prepare("INSERT INTO snapshots(id, market_id, source, art, t) VALUES (?, ?, 'scan', ?, 1)").run(id, mid, art);
  mk(1, 'R / Alliance'); mk(2, 'R / Horde'); mk(3, 'R / Neutral'); mk(4, 'Anders / Horde');
  for (const m of [1, 2, 3, 4]) stand(`a${m}`, m, 'api');
  assert.equal(lightMarkets(db).size, 0, 'alles nur aus der API: niemand weiss, welche Fraktion gespielt wird');
  stand('s1', 1, 'moment');
  assert.deepEqual([...lightMarkets(db)], [2]);
  stand('s2', 2, 'moment');
  assert.equal(lightMarkets(db).size, 0, 'beide Fraktionen gespielt');
  db.prepare("DELETE FROM snapshots WHERE id IN ('s1', 's2')").run();
  db.prepare("INSERT INTO meta(key, value) VALUES ('gameMarkets', '[\"R / Horde\"]')").run();
  assert.deepEqual([...lightMarkets(db)], [1], 'gemerkt, auch wenn die Scans weg sind');
  db.close();
});

test('Ansichten: Zahlen je Gegenstand bleiben, Abfragen nach Gegenstand nutzen die Suchhilfe', () => {
  const db = openDb(tmp());
  const a = tx(db, () => { const k = keyIds(db); return [k('x'), k('y'), k('x')]; });
  assert.equal(a[0], a[2]);
  assert.notEqual(a[0], a[1]);
  const ins = db.prepare("INSERT OR REPLACE INTO item_hour(market_id, hour, item_key, source, t, median, n) VALUES (1, 1, ?, 'scan', 3600, ?, 1)");
  ins.run('x', 5); ins.run('x', 6); ins.run('z', 7);
  assert.equal(keyIds(db)('x'), a[0]);
  assert.deepEqual(db.prepare('SELECT item_key, median FROM item_hour ORDER BY item_key').all().map((r) => [r.item_key, r.median]), [['x', 6], ['z', 7]]);
  const plan = (sql) => db.prepare(`EXPLAIN QUERY PLAN ${sql}`).all().map((x) => x.detail).join(' | ');
  assert.match(plan("SELECT t FROM item_snap WHERE market_id = 1 AND item_key = 'x' AND t > 5"), /item_snap_n_mkt \(market_id=\? AND kid=\? AND t>\?\)/);
  assert.match(plan("SELECT qty FROM sale_px WHERE market_id = 1 AND item_key = 'x' AND day > 5"), /PRIMARY KEY \(market_id=\? AND kid=\? AND day>\?\)/);
  assert.doesNotMatch(plan('SELECT SUM(qty) FROM item_snap WHERE sid = 1'), /item_ids/);
  db.close();
});

test('Absatz je Tag: 90 Tage', () => {
  const db = openDb(tmp());
  for (const d of [91, 89]) db.prepare("INSERT INTO sales_day(market_id, item_key, day, secs, cmp) VALUES (1, 'x', ?, 1, 1)").run(TODAY - d);
  sales.prune(db, NOW);
  assert.deepEqual(db.prepare('SELECT day FROM sales_day').all().map((x) => x.day), [TODAY - 89]);
  db.close();
});
