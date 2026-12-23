'use strict';
// Peon Manager - Datenbanken (SQLite ueber node:sqlite) im Datenordner:
//   peon.db           Manager: Zustand (meta), Protokoll (log), Fehler (errors) und Rueckmeldungen (feedback)
//   broker-client.db  Modul Peon Broker Client: Maerkte, Momentaufnahmen, Verlauf, Absatz, Chancen
// Angebote einer Momentaufnahme liegen gepackt (zlib) in snapshots.rows, die Kennzahlen je Gegenstand
// in item_snap. So bleibt die Datei klein und alles laesst sich spaeter neu berechnen.

const path = require('node:path');
const fs = require('node:fs');
const { DatabaseSync } = require('node:sqlite');
const { sameMarket } = require('./markets');
const { lightMarkets, lightSnapCut, lightDayCut, dayHour } = require('./light');

const SCHEMA = 17;   // 17: Zahl statt Text je Gegenstand (item_ids) in den sechs groessten Tabellen (Endung _n), Ansichten unter den alten Namen, Gegenseite kurz (light.js), opp_snap und opp_scan entfernt; 16: Live-Abfragen je Gegenstand und Stunde (item_snap.low, live_ids); 15: Klasse, Unterklasse und Stapelbarkeit je Gegenstand (items.cls, sub, cls_name, sub_name, stack) fuer die Stabilitaet; 14: Kennzahlen kompakt (item_snap ohne rowid mit Zahl sid, item_hour als 3-Stunden-Werte mit med_lo/med_hi), Zwischenspeicher snap_cache; 13: Haendler-Vorschlaege entfernt (meta vendorKindGone), Muster in meta patterns:<Markt>; 12: Umstellungen bei Einzelgegenstaenden, Vergleiche neu (meta singlesRecheck, apiRedoMax); 11: Haendlerpreise neu aus dem Spiel (meta vendorRecheck); 10: Herkunft des Haendlerpreises (items.vendor_src); 9: Chancen und Prognosen (sale_px, sale_life, auc_first, item_level, chance_log, chance_rate, forecast_log); 8: Protokoll des Abgleichs und Geloeschtes (sync_log, sync_trash); 7: Favoriten, Werte aus dem Spiel, Zwischenspeicher der Liste, andere Namen eines Markts, Merkliste entfernt; 2: hist (Broker-Verlauf), item_hour, item_day (Verdichtung); 3: Absatz, Chancen, Haendlerpreis, Warenart; 4: Blizzard-API, AHledger entfernt; 5: item_info (Tooltip)

const DDL = `
CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT);
CREATE TABLE IF NOT EXISTS markets (
  id INTEGER PRIMARY KEY, key TEXT UNIQUE NOT NULL, realm TEXT, faction TEXT, region INTEGER, created INTEGER);
CREATE TABLE IF NOT EXISTS items (
  key TEXT PRIMARY KEY, item_id INTEGER NOT NULL, variant TEXT, name TEXT, quality INTEGER, updated INTEGER);
CREATE INDEX IF NOT EXISTS items_id ON items(item_id);
CREATE TABLE IF NOT EXISTS snapshots (
  id TEXT PRIMARY KEY, market_id INTEGER NOT NULL, source TEXT NOT NULL, art TEXT NOT NULL,
  t INTEGER NOT NULL, char TEXT, build TEXT, broker TEXT, region INTEGER, account TEXT,
  total INTEGER, offers INTEGER, lines INTEGER, items INTEGER, partial INTEGER, item_key TEXT, commodity INTEGER,
  rows BLOB, imported INTEGER, sid INTEGER);
CREATE INDEX IF NOT EXISTS snapshots_mt ON snapshots(market_id, source, t);
CREATE TABLE IF NOT EXISTS live_ids (
  id TEXT PRIMARY KEY, t INTEGER NOT NULL) WITHOUT ROWID;
CREATE TABLE IF NOT EXISTS hist (
  market_id INTEGER NOT NULL, item_key TEXT NOT NULL, source TEXT NOT NULL, period TEXT NOT NULL, num INTEGER NOT NULL,
  t INTEGER NOT NULL, min REAL, median REAL, qty REAL, n INTEGER,
  PRIMARY KEY (market_id, item_key, source, period, num));
CREATE INDEX IF NOT EXISTS hist_t ON hist(market_id, source, t);
CREATE TABLE IF NOT EXISTS snap_cache (market_id INTEGER PRIMARY KEY, data BLOB NOT NULL);
CREATE TABLE IF NOT EXISTS sales_pair (
  id INTEGER PRIMARY KEY AUTOINCREMENT, market_id INTEGER NOT NULL, a_id TEXT NOT NULL, b_id TEXT NOT NULL,
  ta INTEGER NOT NULL, tb INTEGER NOT NULL, src TEXT NOT NULL, item_key TEXT, folded INTEGER NOT NULL DEFAULT 0);
CREATE INDEX IF NOT EXISTS sales_pair_m ON sales_pair(market_id, src, tb);
CREATE TABLE IF NOT EXISTS sales_cmp (
  pair_id INTEGER NOT NULL, market_id INTEGER NOT NULL, item_key TEXT NOT NULL, day INTEGER NOT NULL, tb INTEGER NOT NULL,
  secs INTEGER NOT NULL, sold REAL, expired REAL, cancelled REAL, listed REAL, value REAL, max_sold REAL,
  PRIMARY KEY (pair_id, item_key));
CREATE INDEX IF NOT EXISTS sales_cmp_m ON sales_cmp(market_id, day, item_key);
CREATE TABLE IF NOT EXISTS variant_names (
  item_id INTEGER NOT NULL, bonus TEXT NOT NULL, name TEXT NOT NULL, PRIMARY KEY (item_id, bonus));
CREATE TABLE IF NOT EXISTS item_info (
  item_id INTEGER PRIMARY KEY, source TEXT NOT NULL, tip TEXT, t INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS favorites (
  item_key TEXT PRIMARY KEY, added INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS item_tip (
  key TEXT PRIMARY KEY, lines TEXT NOT NULL, t INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS list_cache (
  market_id INTEGER PRIMARY KEY, sig TEXT NOT NULL, data BLOB NOT NULL);
CREATE TABLE IF NOT EXISTS calc_cache (
  market_id INTEGER NOT NULL, name TEXT NOT NULL, dsig TEXT NOT NULL, rsig TEXT NOT NULL, t INTEGER NOT NULL, data BLOB NOT NULL,
  PRIMARY KEY (market_id, name)) WITHOUT ROWID;
CREATE TABLE IF NOT EXISTS market_alias (
  alias TEXT PRIMARY KEY, market_id INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS auc_first (
  market_id INTEGER NOT NULL, id INTEGER NOT NULL, t INTEGER NOT NULL, PRIMARY KEY (market_id, id)) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS auc_first_t ON auc_first(t);
CREATE TABLE IF NOT EXISTS item_level (
  item_id INTEGER PRIMARY KEY, req INTEGER, ilvl INTEGER, equip INTEGER, t INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS chance_log (
  id INTEGER PRIMARY KEY AUTOINCREMENT, market_id INTEGER NOT NULL, item_key TEXT NOT NULL, kind TEXT NOT NULL, day INTEGER NOT NULL,
  t INTEGER NOT NULL, shown INTEGER NOT NULL, buy REAL, target REAL, gain REAL, until INTEGER, data TEXT NOT NULL,
  outcome TEXT, checked INTEGER, UNIQUE (market_id, item_key, kind, day));
CREATE INDEX IF NOT EXISTS chance_log_t ON chance_log(market_id, t);
CREATE TABLE IF NOT EXISTS chance_rate (
  id INTEGER PRIMARY KEY AUTOINCREMENT, t INTEGER NOT NULL, origin TEXT NOT NULL, market TEXT, item_key TEXT NOT NULL, item_name TEXT,
  kind TEXT, up INTEGER, reason TEXT, note TEXT, say TEXT, data TEXT, log_id INTEGER, ext TEXT UNIQUE);
CREATE TABLE IF NOT EXISTS forecast_log (
  id INTEGER PRIMARY KEY AUTOINCREMENT, market_id INTEGER NOT NULL, item_key TEXT NOT NULL, day INTEGER NOT NULL, t INTEGER NOT NULL,
  dir INTEGER NOT NULL, days INTEGER NOT NULL, sure TEXT NOT NULL, signals TEXT NOT NULL, price REAL, expect REAL,
  outcome TEXT, checked INTEGER, UNIQUE (market_id, item_key, day));
CREATE TABLE IF NOT EXISTS log (
  id INTEGER PRIMARY KEY AUTOINCREMENT, t INTEGER NOT NULL, kind TEXT NOT NULL, ok INTEGER NOT NULL, text TEXT);
CREATE TABLE IF NOT EXISTS sync_log (
  id INTEGER PRIMARY KEY AUTOINCREMENT, t INTEGER NOT NULL, acct TEXT, area TEXT NOT NULL, origin TEXT NOT NULL, kind TEXT NOT NULL,
  list_id TEXT, list_name TEXT, item_key TEXT, item_name TEXT, field TEXT, old TEXT, new TEXT, extra TEXT);
CREATE INDEX IF NOT EXISTS sync_log_t ON sync_log(acct, t);
CREATE TABLE IF NOT EXISTS sync_trash (
  id INTEGER PRIMARY KEY AUTOINCREMENT, t INTEGER NOT NULL, acct TEXT, area TEXT NOT NULL, what TEXT NOT NULL, origin TEXT NOT NULL,
  list_id TEXT, list_name TEXT, item_key TEXT, item_name TEXT, data TEXT NOT NULL, restored INTEGER);
`;

// Tabellen bis Schema 16, nur noch fuer die Umstellung alter Dateien (migrate17 baut sie um)
const DDL16 = `
CREATE TABLE IF NOT EXISTS item_snap (
  sid INTEGER NOT NULL, market_id INTEGER NOT NULL, item_key TEXT NOT NULL, t INTEGER NOT NULL, source TEXT NOT NULL,
  min REAL, median REAL, p25 REAL, p75 REAL, qty INTEGER, auctions INTEGER,
  PRIMARY KEY (sid, item_key)) WITHOUT ROWID;
CREATE TABLE IF NOT EXISTS item_hour (
  market_id INTEGER NOT NULL, hour INTEGER NOT NULL, item_key TEXT NOT NULL, source TEXT NOT NULL, t INTEGER NOT NULL,
  min REAL, median REAL, p25 REAL, p75 REAL, qty REAL, auctions REAL, n INTEGER NOT NULL, med_lo REAL, med_hi REAL,
  PRIMARY KEY (market_id, hour, item_key, source)) WITHOUT ROWID;
CREATE TABLE IF NOT EXISTS item_day (
  market_id INTEGER NOT NULL, item_key TEXT NOT NULL, source TEXT NOT NULL, day INTEGER NOT NULL, t INTEGER NOT NULL,
  min REAL, median REAL, p25 REAL, p75 REAL, qty REAL, auctions REAL, n INTEGER NOT NULL,
  PRIMARY KEY (market_id, item_key, source, day));
CREATE TABLE IF NOT EXISTS sales_day (
  market_id INTEGER NOT NULL, item_key TEXT NOT NULL, day INTEGER NOT NULL, secs INTEGER NOT NULL, cmp INTEGER NOT NULL,
  sold REAL, expired REAL, cancelled REAL, listed REAL, value REAL, max_sold REAL,
  PRIMARY KEY (market_id, day, item_key));
CREATE TABLE IF NOT EXISTS opp_snap (
  snapshot_id TEXT NOT NULL, market_id INTEGER NOT NULL, item_key TEXT NOT NULL, t INTEGER NOT NULL, kind TEXT NOT NULL,
  qty REAL NOT NULL, profit REAL NOT NULL, cost REAL NOT NULL, ref REAL,
  PRIMARY KEY (snapshot_id, item_key, kind));
CREATE TABLE IF NOT EXISTS opp_scan (
  snapshot_id TEXT PRIMARY KEY, market_id INTEGER NOT NULL, t INTEGER NOT NULL, vendor_n INTEGER);
CREATE TABLE IF NOT EXISTS sale_px (
  market_id INTEGER NOT NULL, item_key TEXT NOT NULL, day INTEGER NOT NULL, b INTEGER NOT NULL, qty REAL NOT NULL,
  PRIMARY KEY (market_id, item_key, day, b));
CREATE TABLE IF NOT EXISTS sale_life (
  market_id INTEGER NOT NULL, item_key TEXT NOT NULL, day INTEGER NOT NULL, b INTEGER NOT NULL, h INTEGER NOT NULL, qty REAL NOT NULL,
  PRIMARY KEY (market_id, item_key, day, b, h));
CREATE INDEX IF NOT EXISTS item_snap_mkt ON item_snap(market_id, item_key, t);
CREATE INDEX IF NOT EXISTS item_hour_mkt ON item_hour(market_id, item_key, t);
CREATE INDEX IF NOT EXISTS opp_snap_m ON opp_snap(market_id, kind, t);
`;

// Schema 17 (Manager 0.66.0, KarloDerBaer 23.12.2026): Mit drei Maerkten war die Datei 6,1 GB gross. Ein Schluessel wie
// "2589:Name des Zusatzes" ist im Schnitt 31 Zeichen lang und stand je Zeile bis zu viermal (Tabelle, Schluessel, Suchhilfe).
//   item_ids       Zahl je Schluessel (id), sie aendert sich nie
//   <Name>_n       Tabelle mit kid statt item_key, alle ohne rowid. Hierhin wird geschrieben (keyIds)
//   <Name>         Ansicht mit item_key wie bisher, zum Lesen. LEFT JOIN: Fragt niemand nach dem Schluessel, faellt der
//                  Nachschlag weg. INSERT geht auch (Trigger), INSERT ... ON CONFLICT, UPDATE und DELETE nur auf der Tabelle
const COMPACT = {
  item_snap: { cols: 'sid market_id kid t source min median p25 p75 qty auctions low', def: `sid INTEGER NOT NULL, market_id INTEGER NOT NULL, kid INTEGER NOT NULL,
    t INTEGER NOT NULL, source TEXT NOT NULL, min REAL, median REAL, p25 REAL, p75 REAL, qty INTEGER, auctions INTEGER, low REAL, PRIMARY KEY (sid, kid)`, index: 'market_id, kid, t' },
  item_hour: { cols: 'market_id hour kid source t min median p25 p75 qty auctions n med_lo med_hi', def: `market_id INTEGER NOT NULL, hour INTEGER NOT NULL, kid INTEGER NOT NULL,
    source TEXT NOT NULL, t INTEGER NOT NULL, min REAL, median REAL, p25 REAL, p75 REAL, qty REAL, auctions REAL, n INTEGER NOT NULL, med_lo REAL, med_hi REAL,
    PRIMARY KEY (market_id, hour, kid, source)`, index: 'market_id, kid, t' },
  item_day: { cols: 'market_id kid source day t min median p25 p75 qty auctions n', def: `market_id INTEGER NOT NULL, kid INTEGER NOT NULL, source TEXT NOT NULL,
    day INTEGER NOT NULL, t INTEGER NOT NULL, min REAL, median REAL, p25 REAL, p75 REAL, qty REAL, auctions REAL, n INTEGER NOT NULL,
    PRIMARY KEY (market_id, kid, source, day)` },
  sales_day: { cols: 'market_id kid day secs cmp sold expired cancelled listed value max_sold', def: `market_id INTEGER NOT NULL, kid INTEGER NOT NULL, day INTEGER NOT NULL,
    secs INTEGER NOT NULL, cmp INTEGER NOT NULL, sold REAL, expired REAL, cancelled REAL, listed REAL, value REAL, max_sold REAL,
    PRIMARY KEY (market_id, day, kid)`, order: 'market_id, day, item_key' },
  sale_px: { cols: 'market_id kid day b qty', def: `market_id INTEGER NOT NULL, kid INTEGER NOT NULL, day INTEGER NOT NULL, b INTEGER NOT NULL, qty REAL NOT NULL,
    PRIMARY KEY (market_id, kid, day, b)`, order: 'market_id, item_key, day, b' },
  sale_life: { cols: 'market_id kid day b h qty', def: `market_id INTEGER NOT NULL, kid INTEGER NOT NULL, day INTEGER NOT NULL, b INTEGER NOT NULL, h INTEGER NOT NULL,
    qty REAL NOT NULL, PRIMARY KEY (market_id, kid, day, b, h)`, order: 'market_id, item_key, day, b, h' },
};
const colsOf = (name) => COMPACT[name].cols.split(' ');
const DDL17_TABLES = 'CREATE TABLE IF NOT EXISTS item_ids (id INTEGER PRIMARY KEY, key TEXT NOT NULL UNIQUE);\n'
  + Object.entries(COMPACT).map(([name, x]) => `CREATE TABLE IF NOT EXISTS ${name}_n (${x.def}) WITHOUT ROWID;`).join('\n');
const DDL17_VIEWS = Object.entries(COMPACT).map(([name, x]) => {
  const cols = colsOf(name);
  return `${x.index ? `CREATE INDEX IF NOT EXISTS ${name}_n_mkt ON ${name}_n(${x.index});` : ''}
    CREATE VIEW IF NOT EXISTS ${name} AS SELECT ${cols.map((c) => (c === 'kid' ? 'k.key AS item_key' : `n.${c} AS ${c}`)).join(', ')}
      FROM ${name}_n n LEFT JOIN item_ids k ON k.id = n.kid;
    CREATE TRIGGER IF NOT EXISTS ${name}_ins INSTEAD OF INSERT ON ${name} BEGIN
      INSERT INTO item_ids(key) SELECT NEW.item_key WHERE NOT EXISTS (SELECT 1 FROM item_ids WHERE key = NEW.item_key);
      INSERT INTO ${name}_n(${cols.join(', ')}) VALUES (${cols.map((c) => (c === 'kid' ? '(SELECT id FROM item_ids WHERE key = NEW.item_key)' : `NEW.${c}`)).join(', ')});
    END;`;
}).join('\n');

// Zahl zu einem Schluessel, neue werden angelegt. Nur innerhalb einer Transaktion behalten: Nach ROLLBACK gelten die Zahlen nicht
function keyIds(db) {
  const get = db.prepare('SELECT id FROM item_ids WHERE key = ?');
  const put = db.prepare('INSERT INTO item_ids(key) VALUES (?)');
  const known = new Map();
  return (key) => {
    const k = String(key);
    let id = known.get(k);
    if (id === undefined) {
      const r = get.get(k);
      id = r ? Number(r.id) : Number(put.run(k).lastInsertRowid);
      known.set(k, id);
    }
    return id;
  };
}

const MANAGER_DDL = `
CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT);
CREATE TABLE IF NOT EXISTS log (
  id INTEGER PRIMARY KEY AUTOINCREMENT, t INTEGER NOT NULL, kind TEXT NOT NULL, ok INTEGER NOT NULL, text TEXT);
CREATE TABLE IF NOT EXISTS errors (
  key TEXT PRIMARY KEY, source TEXT NOT NULL, addon TEXT NOT NULL, version TEXT, build TEXT, place TEXT, msg TEXT NOT NULL, stack TEXT,
  first INTEGER NOT NULL, last INTEGER NOT NULL, n INTEGER NOT NULL,
  note TEXT NOT NULL DEFAULT '', base_first INTEGER, base_n INTEGER);
CREATE TABLE IF NOT EXISTS feedback (
  key TEXT PRIMARY KEY, origin TEXT NOT NULL, module TEXT NOT NULL, kind TEXT NOT NULL, area TEXT, prio TEXT NOT NULL, text TEXT NOT NULL,
  ver TEXT, zone TEXT, market TEXT, t INTEGER NOT NULL, edited INTEGER NOT NULL);
`;

// Fristen, die auch die Umstellung auf Schema 17 braucht (KarloDerBaer 23.12.2026)
const SALES_KEEP_DAYS = 90;      // Absatz je Tag, vorher 365. Gerechnet wird mit hoechstens 30 Tagen, laenger nur das Diagramm
const NEAR_KEEP_DAYS = 16;       // Beinahe-Vorschlaege (chance_log, shown = 0), vorher 45. Die Probe der Regler liest 14 Tage
const FORECAST_KEEP_DAYS = 32;   // nachgepruefte Prognosen, vorher 60. Die Trefferquote liest 30 Tage

const BROKER_FILE = 'broker-client.db';
const MANAGER_FILE = 'peon.db';

function open(dir, name, ddl) {
  fs.mkdirSync(dir, { recursive: true });
  const file = path.join(dir, name);
  const db = new DatabaseSync(file);
  // ab 0.44.0: busy_timeout, seit Schreib- und Rechen-Prozess beide schreiben. Wer gerade nicht darf, wartet statt Fehler.
  db.exec('PRAGMA journal_mode = WAL; PRAGMA synchronous = NORMAL; PRAGMA foreign_keys = OFF; PRAGMA busy_timeout = 30000;');
  db.exec(ddl);
  db.file = file;
  db.logDir = path.join(dir, 'logs');
  return db;
}

// Datenbank des Moduls Peon Broker Client
function openDb(dir, { now = Math.floor(Date.now() / 1000) } = {}) {
  const db = open(dir, BROKER_FILE, '');
  try {
    if (!db.prepare("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'item_ids'").get()) {
      upgradeTo16(db, now);
      migrate17(db, now);
    }
    db.exec(DDL + DDL17_TABLES + DDL17_VIEWS);
    // Datei laesst sich schrittweise verkleinern, ohne das Programm anzuhalten. Einmalig umstellen, klappt es nicht, geht es ohne weiter
    if (db.prepare('PRAGMA auto_vacuum').get().auto_vacuum !== 2) {
      try { db.exec('PRAGMA auto_vacuum = INCREMENTAL; VACUUM;'); } catch { /* retention.js verkleinert dann im Ganzen */ }
    }
    db.prepare("INSERT INTO meta(key, value) VALUES ('schema', ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value").run(String(SCHEMA));
  } catch (e) {
    db.close();
    throw e;
  }
  return db;
}

// Neue und alte Dateien auf Schema 16 bringen, danach baut migrate17 um. Ab Schema 17 laeuft das nicht mehr.
function upgradeTo16(db, now) {
  db.exec(OLD_SAFE(DDL + DDL16));
  migrate14(db, now);
  db.exec(DDL + DDL16);
  // Schema 3: Haendlerpreis und Warenart je Gegenstand
  const cols = new Set(db.prepare('PRAGMA table_info(items)').all().map((c) => c.name));
  if (!cols.has('vendor')) db.exec('ALTER TABLE items ADD COLUMN vendor INTEGER');
  if (!cols.has('commodity')) db.exec('ALTER TABLE items ADD COLUMN commodity INTEGER');
  // Schema 15 (Manager 0.45.0): Klasse und Unterklasse aus der Blizzard-API (Kategorien wie im Auktionshaus) und ob der
  // Gegenstand stapelbar ist. cls = -1: Blizzard kennt ihn nicht, nicht erneut fragen.
  if (!cols.has('cls')) db.exec('ALTER TABLE items ADD COLUMN cls INTEGER; ALTER TABLE items ADD COLUMN sub INTEGER; ALTER TABLE items ADD COLUMN cls_name TEXT; ALTER TABLE items ADD COLUMN sub_name TEXT; ALTER TABLE items ADD COLUMN stack INTEGER;');
  // Schema 10 (Manager 0.35.1): Herkunft des Haendlerpreises, 'game' (aus dem Spiel, stimmt) oder 'api' (Blizzard-API, fuer
  // Forever oft Classic-Daten). Bisherige Werte gelten als aus dem Spiel, wenn der Gegenstand in einem eigenen Scan vorkam
  // (Kennzahlen eigener Scans oder Verlauf aus Broker): Nur dann kann die Bridge den Preis geschickt haben, und der Wert aus
  // dem Spiel ersetzte immer den aus der API. Jede Tabelle wird dabei nur einmal gelesen.
  if (!cols.has('vendor_src')) {
    db.exec(`ALTER TABLE items ADD COLUMN vendor_src TEXT;
      UPDATE items SET vendor_src = 'api' WHERE vendor IS NOT NULL;
      CREATE TEMP TABLE own_keys AS
        SELECT DISTINCT item_key AS k FROM item_snap WHERE sid IN (SELECT sid FROM snapshots WHERE art <> 'api')
        UNION SELECT DISTINCT item_key FROM hist WHERE source = 'broker';
      UPDATE items SET vendor_src = 'game' WHERE vendor IS NOT NULL AND key IN (SELECT k FROM own_keys);
      DROP TABLE own_keys;`);
  }
  // Schema 11 (Manager 0.36.0): Bis 0.35.0 haben Staende der Blizzard-API mit dem Namen auch ihren Haendlerpreis
  // weitergetragen und damit den Wert aus dem Spiel ueberschrieben. Schema 10 hat solche Werte als 'game' markiert
  // (Rueckmeldung zur Vorabversion: Eisengranate 5s statt 1s 85c). Einmalig gilt darum kein Wert mehr als bestaetigt.
  // Bridge 0.12 schickt alle Namen samt Haendlerpreis aus dem Spiel einmal neu, beim naechsten Scan stimmen sie wieder.
  const v11 = db.prepare("SELECT value FROM meta WHERE key = 'vendorRecheck'").get();
  if (!v11) {
    db.exec(`UPDATE items SET vendor_src = 'api' WHERE vendor_src = 'game';
      INSERT INTO meta(key, value) VALUES ('vendorRecheck', '1');`);
  }
  // Schema 12 (Manager 0.37.0): Bei Einzelgegenstaenden zaehlten umgestellte Angebote als Verkauf (sales.compare, singles).
  // Belegte Verkaeufe beginnen neu, die Vergleiche der Blizzard-API bis hierher rechnet das Aufraeumen im Hintergrund
  // neu (broker-client.redoApiSteps, meta apiRedoMax).
  const v12 = db.prepare("SELECT value FROM meta WHERE key = 'singlesRecheck'").get();
  if (!v12) {
    const mx = db.prepare("SELECT MAX(id) AS m FROM sales_pair WHERE src = 'api'").get().m;
    db.exec('DELETE FROM sale_px; DELETE FROM sale_life;');
    db.prepare("INSERT INTO meta(key, value) VALUES ('apiRedoMax', ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value").run(JSON.stringify(mx == null ? 0 : Number(mx)));
    db.exec("INSERT INTO meta(key, value) VALUES ('singlesRecheck', '1')");
  }
  // Manager 0.55.0: Verkaeufe werden streng erkannt (sales.compare). Die bisherigen belegten Verkaeufe bleiben und fallen nach
  // 30 Tagen von selbst weg, die Nachpruefung nutzt erst die Tage ab morgen (proof.strictDay). Neue Datenbank: alles streng.
  if (!db.prepare("SELECT value FROM meta WHERE key = 'saleStrictDay'").get()) {
    const had = db.prepare('SELECT 1 FROM sale_px LIMIT 1').get();
    db.prepare("INSERT INTO meta(key, value) VALUES ('saleStrictDay', ?)").run(JSON.stringify(had ? Math.floor(Date.now() / 86400000) + 1 : 0));
  }
  // Schema 13 (Manager 0.38.0): Haendler gibt es nur noch im Radar von Broker. Gespeicherte Haendler-Vorschlaege fallen weg
  // (KarloDerBaer 15.11.2026: loeschen), Rueckmeldungen dazu bleiben.
  if (!db.prepare("SELECT value FROM meta WHERE key = 'vendorKindGone'").get()) {
    db.exec(`DELETE FROM chance_log WHERE kind = 'v'; INSERT INTO meta(key, value) VALUES ('vendorKindGone', '1');`);
  }
  migrateLiveHourly(db, now);
  // Schema 4: AHledger ist entfernt (05.11.2026)
  db.exec('DROP TABLE IF EXISTS ext_ahledger; DROP TABLE IF EXISTS ext_fetch;');
  // Schema 7: Die Merkliste ist entfernt, die Einkaufsliste ersetzt sie (06.11.2026)
  db.exec('DROP TABLE IF EXISTS watchlist;');
}

// Schema 14 (Manager 0.41.0, Stufe 2 der Beschleunigung, KarloDerBaer 15.11.2026). Mit echten Daten belegten die Kennzahlen je
// Stand 206 Byte je Zeile (Tabelle, Schluessel aus Text, zwei Suchhilfen). Neu:
//   snapshots.sid  Zahl je Stand (fest, aendert sich anders als rowid nie)
//   item_snap      ohne rowid, Schluessel (sid, item_key), eine Suchhilfe (Markt, Gegenstand, Zeit): 114 Byte je Zeile.
//                  Abfragen ueber eine Zeitspanne gehen ueber die Staende (sid IN ...), siehe SNAPS_IN
//   item_hour      3-Stunden-Werte in Ortszeit (wie die Muster), Schluessel (Markt, Abschnitt, Gegenstand, Quelle), dazu
//                  tiefster und hoechster Median des Abschnitts (med_lo, med_hi) fuer die Erfolgskontrolle
// Umstellung einmalig beim Oeffnen: Kennzahlen aelter als KEEP_DAYS gleich als 3-Stunden-Werte (wie das Aufraeumen),
// juengere in die neue Tabelle. Live-Abfragen aelter als 7 Tage fallen weg (retention.LIVE_DAYS).
const KEEP_DAYS = 7;
const SLOT_S = 3 * 3600;
// Beginn des 3-Stunden-Abschnitts in Ortszeit als Stunde seit 1970 (UTC). Gleich in SQL (SLOT_SQL) und in JS (slotHour).
const LOCAL_SQL = (t) => `CAST(strftime('%s', ${t}, 'unixepoch', 'localtime') AS INTEGER)`;
const SLOT_SQL = (t) => `((${LOCAL_SQL(t)} / ${SLOT_S}) * ${SLOT_S} - (${LOCAL_SQL(t)} - ${t})) / 3600`;
function slotHour(t) {
  const off = -new Date(t * 1000).getTimezoneOffset() * 60;
  return (Math.floor((t + off) / SLOT_S) * SLOT_S - off) / 3600;
}
// Bedingung "Zeilen der Staende eines Markts in [a, b)" fuer item_snap (Parameter: Markt, a, b)
const SNAPS_IN = 'sid IN (SELECT sid FROM snapshots WHERE market_id = ? AND t >= ? AND t < ?)';
// Erste Stunde (item_hour.hour), die Werte ab Zeit t enthalten kann: ein Abschnitt beginnt hoechstens 3 Std. vor t
const hourFrom = (t) => Math.floor(t / 3600) - 3;

// Alte Datei: die neuen Suchhilfen erst nach der Umstellung anlegen (die Spalten gibt es vorher nicht)
function OLD_SAFE(ddl) { return ddl.replace(/CREATE INDEX IF NOT EXISTS item_hour_mkt[^;]*;/, ''); }

function migrate14(db, now) {
  const scols = new Set(db.prepare('PRAGMA table_info(snapshots)').all().map((c) => c.name));
  if (!scols.has('sid')) db.exec('ALTER TABLE snapshots ADD COLUMN sid INTEGER; UPDATE snapshots SET sid = rowid;');
  db.exec('CREATE UNIQUE INDEX IF NOT EXISTS snapshots_sid ON snapshots(sid)');
  const icols = new Set(db.prepare('PRAGMA table_info(item_snap)').all().map((c) => c.name));
  // erstes Auftauchen je Angebot (4 Mio. Zeilen fuer 3 Tage) ohne rowid, spart die doppelte Ablage
  const auc = db.prepare("SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'auc_first'").get();
  if (auc && !/WITHOUT ROWID/i.test(auc.sql)) {
    db.exec(`BEGIN;
      CREATE TABLE auc_first_new (market_id INTEGER NOT NULL, id INTEGER NOT NULL, t INTEGER NOT NULL, PRIMARY KEY (market_id, id)) WITHOUT ROWID;
      INSERT INTO auc_first_new SELECT market_id, id, t FROM auc_first;
      DROP TABLE auc_first; ALTER TABLE auc_first_new RENAME TO auc_first;
      CREATE INDEX auc_first_t ON auc_first(t);
      COMMIT;`);
  }
  if (!icols.has('snapshot_id')) return false;   // schon umgestellt (oder neu)
  const cut = now - KEEP_DAYS * 86400;
  const liveCut = now - 7 * 86400;
  const w = (c) => `SUM(${c} * n) / SUM(CASE WHEN ${c} IS NULL THEN 0 ELSE n END)`;
  db.exec('BEGIN');
  try {
    db.exec(`
      DROP INDEX IF EXISTS item_snap_t; DROP INDEX IF EXISTS item_hour_t;
      CREATE TABLE item_hour_new (
        market_id INTEGER NOT NULL, hour INTEGER NOT NULL, item_key TEXT NOT NULL, source TEXT NOT NULL, t INTEGER NOT NULL,
        min REAL, median REAL, p25 REAL, p75 REAL, qty REAL, auctions REAL, n INTEGER NOT NULL, med_lo REAL, med_hi REAL,
        PRIMARY KEY (market_id, hour, item_key, source)) WITHOUT ROWID;
      INSERT INTO item_hour_new
        SELECT market_id, slot, item_key, source, CAST(SUM(t * n) / SUM(n) AS INTEGER),
          ${w('min')}, ${w('median')}, ${w('p25')}, ${w('p75')}, ${w('qty')}, ${w('auctions')}, SUM(n), MIN(median), MAX(median)
        FROM (SELECT market_id, item_key, source, t, ${SLOT_SQL('t')} AS slot, min, median, p25, p75, qty, auctions, n FROM item_hour WHERE source = 'scan'
              UNION ALL SELECT market_id, item_key, source, t, ${SLOT_SQL('t')}, min, median, p25, p75, qty, auctions, 1 FROM item_snap
                WHERE t < ${cut} AND source = 'scan')
        GROUP BY market_id, slot, item_key, source;
      CREATE TABLE item_snap_new (
        sid INTEGER NOT NULL, market_id INTEGER NOT NULL, item_key TEXT NOT NULL, t INTEGER NOT NULL, source TEXT NOT NULL,
        min REAL, median REAL, p25 REAL, p75 REAL, qty INTEGER, auctions INTEGER,
        PRIMARY KEY (sid, item_key)) WITHOUT ROWID;
      INSERT INTO item_snap_new
        SELECT s.sid, i.market_id, i.item_key, i.t, i.source, i.min, i.median, i.p25, i.p75, i.qty, i.auctions
        FROM item_snap i JOIN snapshots s ON s.id = i.snapshot_id
        WHERE (i.source = 'scan' AND i.t >= ${cut}) OR (i.source = 'live' AND i.t >= ${liveCut});
      DELETE FROM snapshots WHERE source = 'live' AND t < ${liveCut};
      DROP TABLE item_snap; DROP TABLE item_hour;
      ALTER TABLE item_snap_new RENAME TO item_snap; ALTER TABLE item_hour_new RENAME TO item_hour;
      CREATE INDEX item_snap_mkt ON item_snap(market_id, item_key, t);
      CREATE INDEX item_hour_mkt ON item_hour(market_id, item_key, t);
      DELETE FROM list_cache;`);
    db.exec('COMMIT');
  } catch (e) {
    db.exec('ROLLBACK');
    throw e;
  }
  return true;
}

// Schema 16 (Manager 0.57.0, KarloDerBaer 28.11.2026): Live-Abfragen je Gegenstand und Stunde nur einmal. Im Limitkauf kamen
// Zehntausende Abfragen in der Woche, gebraucht werden nur der letzte Stand und der guenstigste Preis der Stunde.
//   item_snap.low  guenstigster Stueckpreis der Stunde (nur Live), min bleibt der letzte Stand
//   live_ids       Nummern zusammengefasster Abfragen: Sie gelten als bekannt und werden der Bridge weiter bestaetigt
// Zusammengefasst wird beim Aufraeumen (retention.pruneSteps), nicht beim Einlesen: Der Zwischenspeicher (snapindex.js) nimmt
// beim Einlesen nur neue Zeilen dazu. Weniger Zeilen liest er neu, das passt zum Aufraeumen, beim Einlesen waere es zu teuer.
// Einmalig beim Oeffnen: Spalte und vorhandene Abfragen.
function migrateLiveHourly(db, now = Math.floor(Date.now() / 1000)) {
  const icols = new Set(db.prepare('PRAGMA table_info(item_snap)').all().map((c) => c.name));   // Tabelle, ab Schema 17 Ansicht
  if (!icols.has('low')) db.exec('ALTER TABLE item_snap ADD COLUMN low REAL');
  if (db.prepare("SELECT value FROM meta WHERE key = 'liveHourly'").get()) return false;
  db.exec('BEGIN');
  try {
    mergeLiveHours(db, now);
    db.exec("INSERT INTO meta(key, value) VALUES ('liveHourly', '1')");
    db.exec('COMMIT');
  } catch (e) {
    db.exec('ROLLBACK');
    throw e;
  }
  return true;
}

// Live-Abfragen vor der Stunde von "before" je Markt, Gegenstand und Stunde auf die neueste zusammenfassen. Sie behaelt
// ihren Stand, low wird der guenstigste Preis aller Abfragen der Stunde. Ohne Transaktion. Rueckgabe: Zahl entfernter Abfragen
function mergeLiveHours(db, before) {
  // ab Schema 17 mit der Tabelle hinter der Ansicht, bei der Umstellung aelterer Dateien noch mit der alten
  const neu = !!db.prepare("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'item_snap_n'").get();
  const T = neu ? 'item_snap_n' : 'item_snap', K = neu ? 'kid' : 'item_key';
  const cut = Math.floor(before / 3600);
  const low = (a, b) => `CASE WHEN ${a} IS NULL THEN ${b} WHEN ${b} IS NULL THEN ${a} ELSE MIN(${a}, ${b}) END`;
  db.exec(`
    CREATE TEMP TABLE lg AS SELECT * FROM (
        SELECT sid, id, t, market_id, item_key, t / 3600 AS h,
          ROW_NUMBER() OVER (PARTITION BY market_id, item_key, t / 3600 ORDER BY t DESC, sid DESC) AS rn,
          COUNT(*) OVER (PARTITION BY market_id, item_key, t / 3600) AS cnt
        FROM snapshots WHERE source = 'live' AND item_key IS NOT NULL AND t / 3600 < ${cut})
      WHERE cnt > 1;
    CREATE TEMP TABLE lk AS SELECT g.sid, k.sid AS keep, g.id, g.t, g.rn FROM lg g
      JOIN lg k ON k.market_id = g.market_id AND k.item_key = g.item_key AND k.h = g.h AND k.rn = 1;
    CREATE TEMP TABLE lw AS SELECT lk.keep AS sid, i.${K}, MIN(${low('i.low', 'i.min')}) AS low
      FROM lk JOIN ${T} i ON i.sid = lk.sid GROUP BY lk.keep, i.${K};`);
  try {
    db.exec(`
      UPDATE ${T} SET low = (SELECT lw.low FROM lw WHERE lw.sid = ${T}.sid AND lw.${K} = ${T}.${K})
        WHERE sid IN (SELECT keep FROM lk WHERE rn = 1);
      INSERT OR IGNORE INTO live_ids(id, t) SELECT id, t FROM lk WHERE rn > 1;
      DELETE FROM ${T} WHERE sid IN (SELECT sid FROM lk WHERE rn > 1);
      DELETE FROM snapshots WHERE sid IN (SELECT sid FROM lk WHERE rn > 1);`);
    return Number(db.prepare('SELECT COUNT(*) AS n FROM lk WHERE rn > 1').get().n);
  } finally {
    db.exec('DROP TABLE temp.lg; DROP TABLE temp.lk; DROP TABLE temp.lw;');
  }
}

// Umstellung auf Schema 17, einmalig beim Oeffnen und ganz oder gar nicht (eine Transaktion). Die Zahlen folgen der Reihenfolge
// der Texte, so kommen die Zeilen schon sortiert an. Was die Aufbewahrung ab 0.66.0 nicht mehr behaelt, wird gar nicht erst
// kopiert. Danach schreibt VACUUM die Datei einmal neu: In Schritten (retention.shrink) dauerte das mit 5 GB Freiraum rund 25 Minuten.
function migrate17(db, now) {
  const size = fileSize(db.file);
  if (size > 200 * 1024 * 1024) {
    const st = fs.statfsSync(path.dirname(db.file));
    const need = Math.round(size * 0.7), free = st.bavail * st.bsize;
    if (free < need) throw new Error(`Umstellung der Datenbank: ${(need / 1e9).toFixed(1).replace('.', ',')} GB freier Platz nötig, frei sind ${(free / 1e9).toFixed(1).replace('.', ',')} GB`);
  }
  const t0 = Date.now();
  const light = [...lightMarkets(db)];
  const L = light.length ? light.join(',') : 'NULL';
  const today = Math.floor(now / 86400);
  const notLight = light.length ? `market_id NOT IN (${L})` : '1';
  const where = {
    item_snap: light.length ? `(${notLight} OR t >= ${lightSnapCut(now)})` : '1',
    item_hour: notLight, item_day: notLight, sale_px: notLight, sale_life: notLight,
    sales_day: `${notLight} AND day >= ${today - SALES_KEEP_DAYS}`,
  };
  // Mit dem kleinen Standard-Zwischenspeicher (2 MB) dauert das Kopieren ein Vielfaches
  const cache = db.prepare('PRAGMA cache_size').get().cache_size;
  db.exec('PRAGMA cache_size = -524288;');
  db.exec('BEGIN IMMEDIATE');
  try {
    db.exec(DDL17_TABLES);
    db.exec(`CREATE TEMP TABLE all_keys (key TEXT PRIMARY KEY) WITHOUT ROWID;
      INSERT INTO all_keys SELECT key FROM items;`);
    for (const name of Object.keys(COMPACT)) db.exec(`INSERT OR IGNORE INTO all_keys SELECT DISTINCT item_key FROM ${name};`);
    db.exec('INSERT INTO item_ids(key) SELECT key FROM all_keys ORDER BY key; DROP TABLE temp.all_keys;');
    for (const [name, x] of Object.entries(COMPACT)) {
      const cols = colsOf(name);
      db.exec(`INSERT INTO ${name}_n(${cols.join(', ')}) SELECT ${cols.map((c) => (c === 'kid' ? 'k.id' : `o.${c}`)).join(', ')}
        FROM (SELECT * FROM ${name} WHERE ${where[name]}${x.order ? ` ORDER BY ${x.order}` : ''}) o CROSS JOIN item_ids k ON k.key = o.item_key;`);
    }
    if (light.length) {
      // Gegenseite: ein Wert je Tag aus 3-Stunden-Werten und aelteren Staenden
      const days = db.prepare("SELECT DISTINCT hour * 3600 AS t FROM item_hour WHERE market_id IN (" + L + ") UNION SELECT t FROM snapshots WHERE market_id IN (" + L + ")").all();
      db.exec('CREATE TEMP TABLE light_day (t INTEGER PRIMARY KEY, h INTEGER)');
      const putDay = db.prepare('INSERT INTO light_day(t, h) VALUES (?, ?)');
      for (const x of days) putDay.run(x.t, dayHour(x.t));   // Tag in Ortszeit, je Zeitpunkt nur einmal gerechnet
      const w = (c) => `SUM(${c} * n) / SUM(CASE WHEN ${c} IS NULL THEN 0 ELSE n END)`;
      const f = 'market_id, item_key, source, t, min, median, p25, p75, qty, auctions';
      db.exec(`INSERT INTO item_hour_n(market_id, hour, kid, source, t, min, median, p25, p75, qty, auctions, n, med_lo, med_hi)
        SELECT market_id, d, k.id, source, t, min, median, p25, p75, qty, auctions, n, lo, hi FROM (
          SELECT market_id, d, item_key, source, CAST(SUM(t * n) / SUM(n) AS INTEGER) AS t, ${['min', 'median', 'p25', 'p75', 'qty', 'auctions'].map((c) => `${w(c)} AS ${c}`).join(', ')},
            SUM(n) AS n, MIN(lo) AS lo, MAX(hi) AS hi
          FROM (SELECT (SELECT h FROM light_day x WHERE x.t = i.hour * 3600) AS d, ${f}, n, COALESCE(med_lo, median) AS lo, COALESCE(med_hi, median) AS hi FROM item_hour i WHERE market_id IN (${L}) AND t >= ${lightDayCut(now)}
            UNION ALL SELECT (SELECT h FROM light_day x WHERE x.t = i.t), ${f}, 1, median, median FROM item_snap i WHERE market_id IN (${L}) AND source = 'scan' AND t >= ${lightDayCut(now)} AND t < ${lightSnapCut(now)})
          GROUP BY market_id, d, item_key, source) o JOIN item_ids k ON k.key = o.item_key;
        DROP TABLE temp.light_day;`);
      clearLight(db, light);
    }
    db.exec(`DELETE FROM chance_log WHERE shown = 0 AND t < ${now - NEAR_KEEP_DAYS * 86400};
      DELETE FROM forecast_log WHERE checked IS NOT NULL AND t < ${now - FORECAST_KEEP_DAYS * 86400};
      DROP TABLE IF EXISTS opp_snap; DROP TABLE IF EXISTS opp_scan;`);
    for (const name of Object.keys(COMPACT)) db.exec(`DROP TABLE ${name};`);
    db.exec(DDL17_VIEWS);
    db.exec('COMMIT');
  } catch (e) {
    db.exec('ROLLBACK');
    throw e;
  } finally {
    db.exec(`PRAGMA cache_size = ${cache};`);
  }
  if (size > 200 * 1024 * 1024) {
    let ok = true;
    try { db.prepare('PRAGMA wal_checkpoint(TRUNCATE)').get(); db.exec('VACUUM'); db.prepare('PRAGMA wal_checkpoint(TRUNCATE)').get(); } catch { ok = false; }   // z. B. zu wenig Platz: Das Aufraeumen macht es in Schritten
    const gb = (n) => `${(n / 1e9).toFixed(1).replace('.', ',')} GB`;
    log(db, 'aufbewahrung', true, `Datenbank umgestellt in ${Math.round((Date.now() - t0) / 1000)} Sek., ${gb(size)} vorher, ${ok ? `${gb(fileSize(db.file))} jetzt` : 'der freie Platz geht nach und nach an Windows zurück'}`);
  }
}

// Was der Manager fuer die Gegenseite nicht mehr braucht (light.js). Die Kennzahlen (item_snap, item_hour) verdichtet der
// Aufrufer, Rueckmeldungen (chance_rate) bleiben. Ohne Transaktion.
function clearLight(db, mids) {
  let n = 0;
  for (const mid of mids) {
    dropLightRows(db, mid);
    for (const t of ['sales_cmp', 'sales_pair', 'auc_first', 'chance_log', 'forecast_log', 'item_day_n', 'sales_day_n', 'sale_px_n', 'sale_life_n']) {
      n += Number(db.prepare(`DELETE FROM ${t} WHERE market_id = ?`).run(mid).changes);
    }
    if (!n) continue;
    db.prepare("DELETE FROM calc_cache WHERE market_id = ? AND name NOT IN ('lua', 'moves')").run(mid);
    db.prepare('DELETE FROM snap_cache WHERE market_id = ?').run(mid);
    db.prepare('DELETE FROM meta WHERE key IN (?, ?)').run(`patterns:${mid}`, `aucStart:${mid}`);
  }
  return n;
}

// Gegenseite: Angebote nur vom neuesten Stand
function dropLightRows(db, mid) {
  return Number(db.prepare(`UPDATE snapshots SET rows = NULL WHERE market_id = ? AND source = 'scan' AND rows IS NOT NULL
      AND sid <> (SELECT sid FROM snapshots WHERE market_id = ? AND source = 'scan' ORDER BY t DESC LIMIT 1)`).run(mid, mid).changes);
}

// ab Manager 0.44.0: Rechen-Prozess. Schreibt nur seine Ergebnisse, Umstellungen macht der Schreib-Prozess vorher.
function openWorkDb(dir) {
  const file = path.join(dir, BROKER_FILE);
  const db = new DatabaseSync(file);
  db.exec('PRAGMA journal_mode = WAL; PRAGMA synchronous = NORMAL; PRAGMA foreign_keys = OFF; PRAGMA busy_timeout = 30000;');
  db.file = file;
  db.logDir = path.join(dir, 'logs');
  return db;
}

// ab Manager 0.42.0: nur lesen (Arbeitsprozess fuer die Ansichten). Keine Umstellung, kein Anlegen, die macht der Hauptteil.
function openReadDb(dir) {
  const file = path.join(dir, BROKER_FILE);
  const db = new DatabaseSync(file, { readOnly: true });
  db.exec('PRAGMA busy_timeout = 30000;');
  db.file = file;
  db.logDir = path.join(dir, 'logs');
  db.readOnly = true;
  return db;
}

// Datenbank des Managers (Zustand, Protokoll)
function openManagerDb(dir) {
  return open(dir, MANAGER_FILE, MANAGER_DDL);
}

// Bis Manager 0.6.0 lag alles in peon.db. Liegen dort Daten des Broker Clients, wird die Datei einmalig
// zu broker-client.db (mit -wal und -shm). Rueckgabe: true, wenn umgezogen.
function migrateSplit(dir) {
  const old = path.join(dir, MANAGER_FILE), neu = path.join(dir, BROKER_FILE);
  if (!fs.existsSync(old) || fs.existsSync(neu)) return false;
  const db = new DatabaseSync(old);
  let broker = false;
  try { broker = !!db.prepare("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'snapshots'").get(); } finally { db.close(); }
  if (!broker) return false;
  for (const ext of ['', '-wal', '-shm']) {
    if (fs.existsSync(old + ext)) fs.renameSync(old + ext, neu + ext);
  }
  return true;
}

// Groesse einer Datenbankdatei samt -wal, auch wenn sie nicht offen ist
function fileSize(file) {
  let size = 0;
  for (const f of [file, file + '-wal']) {
    try { size += fs.statSync(f).size; } catch { /* fehlt */ }
  }
  return size;
}

// Datenbankdatei samt -wal und -shm loeschen (nur geschlossen)
function removeDb(file) {
  let n = 0;
  for (const ext of ['', '-wal', '-shm']) {
    try { fs.unlinkSync(file + ext); n++; } catch { /* fehlt */ }
  }
  return n;
}

// ab 0.44.0 BEGIN IMMEDIATE: Mit zwei schreibenden Prozessen scheitert eine Transaktion, die erst liest und dann schreiben will,
// sofort, wenn der andere dazwischen geschrieben hat. So wartet sie am Anfang, bis sie dran ist (busy_timeout).
function tx(db, fn) {
  db.exec('BEGIN IMMEDIATE');
  try {
    const r = fn();
    db.exec('COMMIT');
    return r;
  } catch (e) {
    db.exec('ROLLBACK');
    throw e;
  }
}

// Protokoll: in der Datenbank (Uebersicht) und als Datei je Tag in <Daten>\logs (Design Abschnitt 10)
function log(db, kind, ok, text) {
  const now = new Date();
  db.prepare('INSERT INTO log(t, kind, ok, text) VALUES (?, ?, ?, ?)').run(Math.floor(now.getTime() / 1000), kind, ok ? 1 : 0, String(text));
  if (db.logDir) {
    try {
      const p2 = (n) => String(n).padStart(2, '0');
      const day = `${now.getFullYear()}-${p2(now.getMonth() + 1)}-${p2(now.getDate())}`;
      const line = `${p2(now.getHours())}:${p2(now.getMinutes())}:${p2(now.getSeconds())} ${ok ? 'ok    ' : 'FEHLER'} ${kind}: ${String(text).replace(/\r?\n/g, ' ')}\r\n`;
      fs.mkdirSync(db.logDir, { recursive: true });
      fs.appendFileSync(path.join(db.logDir, `${day}.log`), line, 'utf8');
    } catch { /* Protokoll darf nie stoeren */ }
  }
  db.prepare('DELETE FROM log WHERE id < (SELECT MAX(id) - 500 FROM log)').run();
}

function marketId(db, key, info = {}) {
  const r = db.prepare('SELECT id FROM markets WHERE key = ?').get(key);
  if (r) {
    if (info.region != null) db.prepare('UPDATE markets SET region = ? WHERE id = ?').run(info.region, r.id);
    return r.id;
  }
  // Anderer interner Name fuer denselben Markt: kein zweiter Markt, Data.lua nennt den Namen als Verweis
  const al = db.prepare('SELECT market_id FROM market_alias WHERE alias = ?').get(key);
  if (al) return al.market_id;
  const twin = db.prepare('SELECT id, key, region FROM markets').all().find((m) => sameMarket(m.key, m.region, key, info.region));
  if (twin) {
    db.prepare('INSERT INTO market_alias(alias, market_id) VALUES (?, ?)').run(key, twin.id);
    return twin.id;
  }
  const res = db.prepare('INSERT INTO markets(key, realm, faction, region, created) VALUES (?, ?, ?, ?, ?)')
    .run(key, info.realm ?? null, info.faction ?? null, info.region ?? null, Math.floor(Date.now() / 1000));
  return Number(res.lastInsertRowid);
}

// Groesse der Datenbank inkl. WAL-Datei
function dbSize(db) {
  return fileSize(db.file);
}

// Logdateien aelter als `days` Tage loeschen
function pruneLogs(db, days = 30, now = Date.now()) {
  if (!db.logDir) return 0;
  let n = 0;
  let files = [];
  try { files = fs.readdirSync(db.logDir); } catch { return 0; }
  for (const f of files) {
    const m = /^(\d{4})-(\d{2})-(\d{2})\.log$/.exec(f);
    if (!m) continue;
    const t = new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3])).getTime();
    if (now - t > days * 86400000) { try { fs.unlinkSync(path.join(db.logDir, f)); n++; } catch { /* egal */ } }
  }
  return n;
}

module.exports = { upgradeTo16, keyIds, clearLight, dropLightRows, SALES_KEEP_DAYS, NEAR_KEEP_DAYS, FORECAST_KEEP_DAYS, openWorkDb, openReadDb, slotHour, SLOT_SQL, SNAPS_IN, hourFrom, migrate14, migrateLiveHourly, mergeLiveHours, openDb, openManagerDb, migrateSplit, fileSize, removeDb, BROKER_FILE, MANAGER_FILE, tx, log, marketId, dbSize, pruneLogs, SCHEMA };
