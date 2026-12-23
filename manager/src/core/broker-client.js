'use strict';
// Peon Manager - Modul "Peon Broker Client" (bis Manager 0.6.0 der ganze Dienst).
// Einlesen aus dem Spiel, Blizzard-API, Rueckgabe an Broker, Daten fuer die Ansichten. Eigene Datenbank broker-client.db.
// Einstellungen, Version, Zeit und die Kanaele fuer Data.lua kommen vom Manager (service.js, host).

const fs = require('node:fs');
const path = require('node:path');
const { openDb, openReadDb, openWorkDb, log, dbSize, pruneLogs, tx } = require('./db');
const { lightMarkets } = require('./light');
const pattern = require('./pattern');
const stability = require('./stability');
const game = require('./game');
const { writeData, dataMatches, addonDir } = require('./datalua');
const broker = require('./broker');
const history = require('./history');
const retention = require('./retention');
const shopping = require('./shopping');
const watching = require('./watching');
const synclog = require('./synclog');
const zlib = require('node:zlib');
const { parseLua } = require('./lua');
const { parseRows, itemKey, unitPrice } = require('./stats');
const { marketLabel } = require('./markets');
const longterm = require('./longterm');
const sales = require('./sales');
const chances = require('./chances');
const { BlizzardImport } = require('./blizzard-import');
const { ItemInfo } = require('./item-info');
const { SnapIndex } = require('./snapindex');
const crypto = require('node:crypto');
const proof = require('./proof');
const chanceClient = require('./chance-client');
const compareClient = require('./compare-client');

const TIP_WANT_MAX = 1000;        // so viele genaue Werte je Laden im Spiel bestellen, der Rest kommt danach
const TIP_RETRY = 7 * 86400;      // Kennt das Spiel etwas nicht, so lange nicht erneut fragen
// Link wie im Spiel (Felder 9 und 10: Stufe und Spezialisierung, Feld 13: Anzahl der Boni). Im Spiel bestaetigt am 06.11.2026
const tipLink = (item, bonus) => { const b = String(bonus || '').split(',').filter(Boolean); return b.length ? `item:${item}::::::::20:1488:::${b.length}:${b.join(':')}` : `item:${item}`; };

const MOVES_MIN_BANDS = 20;   // ab so vielen Gegenstaenden mit ueblichem Bereich zaehlt der als Vergleich

class BrokerClient {
  constructor(host) {
    this.host = host;
    this.dbDir = host.dbDir;
    // ab 0.44.0 Rolle (broker-remote.js): 'all' = alles in einem (Tests, Rueckfall), 'write' = Einlesen, Eingaben, Data.lua,
    // 'calc' = Rechnen (Bereich, Absatz, Chancen, Liste, Muster), 'read' = Ansichten (ab 0.42.0, host.readOnly)
    this.role = host.role || (host.readOnly ? 'read' : 'all');
    this.readOnly = this.role === 'read';
    // Schreib- und Lese-Prozess rechnen nichts Abgeleitetes, sie nehmen die gespeicherten Ergebnisse des Rechen-Prozesses
    this.derivedOnly = this.role === 'write' || this.role === 'read';
    this.db = this.readOnly ? openReadDb(host.dbDir) : this.role === 'calc' ? openWorkDb(host.dbDir) : openDb(host.dbDir);
    this.lastImport = null;
    this.lastFiles = [];
    this.info = new ItemInfo(this.db, () => this.now());
    this.api = new BlizzardImport(this);
    this.snaps = new SnapIndex(this.db);   // ab 0.23.0: Verlauf einmal lesen, danach nur neue Staende
  }

  get settings() { return this.host.settings; }
  get version() { return this.host.version; }
  get fetchImpl() { return this.host.fetchImpl; }
  now() { return this.host.now(); }
  saveSettings(patch) { return this.host.saveSettings(patch); }

  meta(key, value) {
    if (value === undefined) {
      const r = this.db.prepare('SELECT value FROM meta WHERE key = ?').get(key);
      return r ? JSON.parse(r.value) : null;
    }
    this.db.prepare('INSERT INTO meta(key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value').run(key, JSON.stringify(value));
    return value;
  }

  // Alle Peon_Bridge.lua einlesen und die Bestaetigung (Data.lua) schreiben
  importGame() {
    const wow = this.settings.wowDir;
    const files = game.findFiles(wow);
    const sum = { t: this.now(), files: [], imported: 0, known: 0, failed: [], ack: null, error: null };
    const ids = [];
    for (const f of files) {
      try {
        const r = game.importFile(this.db, f.file, f.account, this.now());
        const st = fs.statSync(f.file);
        sum.files.push({ account: f.account, file: f.file, entries: r.ids.length + r.failed.length, mtime: Math.floor(st.mtimeMs / 1000) });
        sum.imported += r.imported; sum.known += r.known; sum.failed.push(...r.failed);
        ids.push(...r.ids);
        if (Array.isArray(r.gameErrors) && r.gameErrors.length) sum.gameErrors = r.gameErrors;
      } catch (e) {
        sum.failed.push({ file: f.file, error: e.message });
      }
    }
    if (files.length === 0) sum.error = 'Keine Peon_Bridge.lua gefunden';
    // Ab 0.34.0: Speichert das Spiel seine Bridge-Datei, hat es danach Data.lua geladen (bei /reload sofort, nach dem
    // Ausloggen beim naechsten Anmelden). Zweites Zeichen neben der Pruefung des Prozesses (noteGame), damit "wartet auf
    // /reload" auch dann verschwindet, wenn diese ein Laden nicht mitbekommt.
    const saved = sum.files.reduce((m, f) => Math.max(m, f.mtime || 0), 0);
    if (saved > (this.meta('gameLoadAt') || 0)) this.meta('gameLoadAt', saved);
    sum.broker = this.importBroker();
    this.noteAccounts(sum.broker);
    this.repairWatchTimes();   // ab 0.34.0, einmalig   // ab 0.29.0: Kennung je Kontoordner, beim ersten Konto die Umstellung
    if (sum.broker.some((b) => b.shop)) this.shopFromGame(sum.broker);
    if (sum.broker.some((b) => b.watch)) this.watchFromGame(sum.broker);
    if (sum.broker.some((b) => b.vendors)) this.vendorsFromGame(sum.broker);
    // ab 0.35.0 (Chancen): Feste, Einschaetzungen und Regeln des Aufkaufs aus Broker
    try { this.festsFromGame(sum.broker); this.ratingsFromGame(sum.broker); this.rulesFromGame(sum.broker); this.goneFromGame(sum.broker); this.cutFromGame(sum.broker); } catch (e) { log(this.db, 'chancen', false, `Aus Broker: ${e.message}`); }
    // ab 0.44.0: Im Schreib-Prozess rechnet der Rechen-Prozess danach (broker-remote importGame), Data.lua kommt dann aus
    // bridgeFromCalc. Hier gleich die Bestaetigung mit den Werten der letzten Rechnung.
    const markets = this.role === 'write' ? this.storedMarkets() : this.buildMarkets();
    // Bestaetigen nur, was sicher in der Datenbank ist
    const known = ids.filter((id) => game.knownId(this.db, id));
    this.writeAck(known, markets, sum);
    if (sum.imported > 0 || sum.failed.length > 0 || sum.error) {
      const text = sum.error || `${sum.imported} ${sum.imported === 1 ? 'neue Momentaufnahme' : 'neue Momentaufnahmen'}, ${sum.known} schon bekannt` + (sum.failed.length ? `, ${sum.failed.length} Fehler: ${sum.failed.map((x) => x.error).join('; ')}` : '');
      log(this.db, 'spiel', sum.failed.length === 0 && !sum.error, text);
    }
    this.lastImport = sum;
    this.lastFiles = sum.files;
    return sum;
  }

  // Data.lua mit Bestaetigung und Werten fuer Broker, nur wenn sich etwas geaendert hat
  writeAck(known, markets, sum = { failed: [] }) {
    const wow = this.settings.wowDir;
    const prev = this.meta('ack') || { ids: [] };
    const same = prev.ids.length === known.length && prev.ids.every((x, k) => x === known[k]);
    const accts = this.acctsForGame();
    const aliases = this.aliases();
    const tipWant = this.tipWants();
    const forGame = this.marketsForGame(markets.lua);
    const hash = crypto.createHash('md5').update(JSON.stringify([markets.values, accts, aliases, tipWant, Object.keys(forGame)])).digest('hex');
    const marks = this.host.reports.marks();
    if (same && prev.t && prev.hash === hash && dataMatches(wow, this.host.channels(), marks)) return false;
    try {
      const w = writeData(wow, { ack: known, markets: forGame, channels: this.host.channels(), version: this.version, now: this.now(), aliases, accts, tipWant, ...marks });
      sum.ack = { t: this.now(), count: known.length, file: w.file, items: markets.count, bytes: w.bytes };
      this.meta('ack', { ids: known, t: this.now(), file: w.file, hash, items: markets.count, sales: markets.salesCount, bytes: w.bytes, day: markets.day });
      return true;
    } catch (e) {
      sum.failed.push({ file: path.join(addonDir(wow), 'Data.lua'), error: e.message });
      return false;
    }
  }

  // ab 0.44.0: Werte fuer Broker aus der letzten Rechnung (calc_cache 'lua', geschrieben von buildMarkets)
  storedMarkets() {
    const lua = {}, values = {};
    let count = 0, salesCount = 0, day = broker.dayOf(this.now());
    for (const m of this.db.prepare('SELECT id, key FROM markets').all()) {
      const c = this.calcGet(m.id, 'lua');
      const v = c && c.value;
      if (!v || !v.day) continue;
      lua[m.key] = { t: v.t, day: v.day, items: v.items, sales: v.sales };
      values[m.key] = { day: v.day, items: v.items, sales: v.sales };
      if (v.cur) { lua[m.key].cur = v.cur; values[m.key].cur = v.cur; }
      // Kandidaten neu aus dem gespeicherten Ergebnis: Angeheftetes und Daumen runter gelten sofort, nicht erst nach der Rechnung
      const ch = this.chancesForBroker(m.id);
      if (ch) { lua[m.key].chances = ch; values[m.key].chances = ch.list; }
      const cm = this.compareForBroker(m.id);   // ab 0.50.0: Marktvergleich (Heimatmarkt)
      if (cm) { lua[m.key].cmp = cm; values[m.key].cmp = cm.list; }
      count += v.n || 0;
      salesCount += v.ns || 0;
      day = v.day;
    }
    this.lastLua = lua;
    return { lua, values, count, salesCount, day };
  }

  // ab 0.44.0: nach der Rechnung im Rechen-Prozess Data.lua mit den neuen Werten schreiben (Bestaetigung wie zuletzt)
  bridgeFromCalc() {
    const prev = this.meta('ack') || { ids: [] };
    const sum = { failed: [] };
    const done = this.writeAck(prev.ids, this.storedMarkets(), sum);
    if (sum.ack && this.lastImport) this.lastImport.ack = sum.ack;
    if (sum.failed.length) log(this.db, 'spiel', false, `Data.lua: ${sum.failed.map((x) => x.error).join('; ')}`);
    return done;
  }

  // ab 0.44.0 fuer den Rechen-Prozess: alles rechnen, nur eine kurze Antwort zurueck (die Werte liegen in calc_cache)
  calcMarkets() {
    const r = this.buildMarkets();
    return { count: r.count, salesCount: r.salesCount, day: r.day };
  }

  // Werte fuer Broker je Markt: Langzeit-Teil (Kapitel 8), Absatz (Kapitel 9) und ab 0.35.0 die Kandidatenliste der
  // Chancen (Peon_Manager_Chancen.md 9.1). Dabei Absatz-Vergleiche rechnen. values ohne Zeitstempel (fuer den Vergleich)
  buildMarkets() {
    const lua = {}, values = {};
    let count = 0, salesCount = 0;
    const now = this.now();
    const day = broker.dayOf(now);
    const light = lightMarkets(this.db);   // ab 0.66.0: Gegenseite ohne Absatz und Chancen
    for (const m of this.db.prepare('SELECT id, key FROM markets').all()) {
      if (!light.has(m.id)) try { sales.updateMarket(this.db, m.id, now); } catch (e) { log(this.db, 'absatz', false, `${m.key}: ${e.message}`); }
      const lt = this.bands(m.id);
      const st = this.statsOf(m.id);
      let ch = null;
      if (!light.has(m.id)) try { this.chanceRun(m.id); ch = this.chancesForBroker(m.id); } catch (e) { log(this.db, 'chancen', false, `${m.key}: ${e.message}`); }
      if (!light.has(m.id)) try { this.overviewOf(m.id); } catch (e) { log(this.db, 'chancen', false, `Marktübersicht ${m.key}: ${e.message}`); }   // ab 0.43.0 fuer den Lese-Prozess
      this.listOf(m.id, m.key, true);   // Liste fuer die Ansichten gleich mitrechnen, dann oeffnet sie sofort
      const dsig = this.dataSig(m.id);
      const last = this.db.prepare("SELECT id, t FROM snapshots WHERE market_id = ? AND source = 'scan' ORDER BY t DESC LIMIT 1").get(m.id);
      if (last) this.calcPut(m.id, 'moves', dsig, '', { id: last.id, value: this.computeMoves(m.id, last) });   // ab 0.44.0 fuer die Uebersicht
      // ab 0.41.0: Tageswerte hoechstens einmal je Stunde sichern, beim naechsten Start sind sie dann sofort da
      const si = this.snaps.markets.get(m.id);
      if (si && (!si.savedAt || Date.now() - si.savedAt > 3600 * 1000)) this.snaps.save(m.id);
      const cur = this.currentOf(m.id);
      if (!lt.items.size && !st.size && !cur) { this.calcPut(m.id, 'lua', dsig, '', null); continue; }
      const items = {}, sl = {};
      for (const [k, r] of lt.items) items[k] = longterm.encode(r);
      for (const [k, s] of st) sl[k] = sales.encode(s);
      lua[m.key] = { t: now, day: lt.day, items, sales: sl };
      values[m.key] = { day: lt.day, items, sales: sl };
      if (cur) { lua[m.key].cur = cur; values[m.key].cur = cur; }
      if (ch) { lua[m.key].chances = ch; values[m.key].chances = ch.list; }
      // ab 0.44.0: Werte fuer Data.lua ablegen, der Schreib-Prozess schreibt sie (bridgeFromCalc)
      this.calcPut(m.id, 'lua', dsig, '', { ...lua[m.key], n: lt.items.size, ns: st.size });
      count += lt.items.size;
      salesCount += st.size;
    }
    // ab 0.50.0: Marktvergleich Heimat und Neutral (nach dem Absatz aller Maerkte), Liste fuer Broker beim Heimatmarkt
    try { this.compareRunAll(); } catch (e) { log(this.db, 'marktvergleich', false, e.message); }
    for (const p of this.comparePairs()) {
      const cm = lua[p.home.key] && this.compareForBroker(p.home.id);
      if (cm) { lua[p.home.key].cmp = cm; values[p.home.key].cmp = cm.list; }
    }
    this.lastLua = lua;
    return { lua, values, count, salesCount, day };
  }

  // Aktueller Stand fuer Broker (ab Manager 0.18.0, Wunsch KarloDerBaer 07.11.2026): Preise des neuesten vollstaendigen
  // Stands, Blizzard-API oder Scan. Broker nimmt sie, wenn sie neuer sind als sein eigener Scan.
  // items[key] = "min:median:menge:angebote" (Kupfer je Stueck, gerundet), nur Gegenstaende mit Angeboten.
  currentOf(mid) {
    const last = this.db.prepare("SELECT id, t, art FROM snapshots WHERE market_id = ? AND source = 'scan' AND partial = 0 ORDER BY t DESC LIMIT 1").get(mid);
    if (!last) return null;
    const items = {};
    let n = 0;
    for (const r of this.db.prepare('SELECT item_key, min, median, qty, auctions FROM item_snap WHERE sid = (SELECT sid FROM snapshots WHERE id = ?) AND qty > 0 AND min > 0').iterate(last.id)) {
      items[r.item_key] = `${Math.round(r.min)}:${Math.round(r.median > 0 ? r.median : r.min)}:${r.qty}:${r.auctions || 0}`;
      n++;
    }
    if (!n) return null;
    return { t: last.t, src: last.art === 'api' ? 'api' : 'scan', items };
  }

  marketId(marketKey) {
    const m = this.db.prepare('SELECT id FROM markets WHERE key = ?').get(marketKey);
    return m ? m.id : null;
  }

  // Werte fuer einen Gegenstand (Anzeige im Manager)
  itemLongTerm(marketKey, key) {
    const m = this.db.prepare('SELECT id FROM markets WHERE key = ?').get(marketKey);
    if (!m) return null;
    const today = broker.dayOf(this.now());
    const days = longterm.dayValues(this.db, m.id, today, key).get(key);
    return days ? longterm.compute(days, today) : null;
  }

  // Broker-Verlauf (Peon_Broker.lua), nur wenn die Datei sich geaendert hat
  importBroker(force = false) {
    const out = [];
    const seen = this.meta('brokerFiles') || {};
    for (const f of broker.findFiles(this.settings.wowDir)) {
      let mt = 0;
      try { mt = Math.floor(fs.statSync(f.file).mtimeMs); } catch { continue; }
      if (!force && seen[f.file] === mt) continue;
      try {
        const r = broker.importFile(this.db, f.file);
        seen[f.file] = mt;
        out.push({ file: f.file, folder: f.account, mt: Math.floor(mt / 1000), acct: r.acct, markets: r.markets, shop: r.shop, watch: r.watch, vendors: r.vendors, ratings: r.ratings, feste: r.feste, rules: r.rules, chancesGone: r.chancesGone, cut: r.cut });
        const n = r.markets.reduce((a, m) => a + m.items, 0);
        log(this.db, 'broker', true, `Broker-Verlauf: ${n} Gegenstände in ${r.markets.length} ${r.markets.length === 1 ? 'Markt' : 'Märkten'}`);
      } catch (e) {
        out.push({ file: f.file, error: e.message });
        log(this.db, 'broker', false, `Broker-Verlauf: ${e.message}`);
      }
    }
    this.meta('brokerFiles', seen);
    return out;
  }

  // Aufbewahrung anwenden (beim Start, einmal am Tag, nach Aenderung der Einstellung)
  prune() {
    const res = { snaps: 0, hours: 0, blobs: 0 };
    for (const _ of this.pruneSteps(res)) { /* alle Schritte am Stueck */ }
    return res;
  }

  // Wie prune, aber zwischen den Schritten laeuft das Programm weiter. Laeuft es schon, gibt es keinen zweiten Lauf.
  // Kommt eine neue Einstellung waehrend eines Laufs, wird danach erneut aufgeraeumt.
  async pruneInBackground() {
    if (this.pruning) { this.pruneAgain = true; return null; }
    this.pruning = true;
    const res = { snaps: 0, hours: 0, blobs: 0 };
    try {
      do {
        this.pruneAgain = false;
        for (const _ of this.pruneSteps(res)) {
          await new Promise((done) => setImmediate(done));
          if (this.closed) return res;
        }
      } while (this.pruneAgain);
      return res;
    } catch (e) {
      if (!this.closed) log(this.db, 'aufbewahrung', false, `Aufräumen: ${e.message}`);
      return null;
    } finally {
      this.pruning = false;
    }
  }

  // ab 0.44.0: Mit Rechen-Prozess raeumt der Schreib-Prozess nur auf (Aufbewahrung, Protokolle). Vergleiche, Muster und das
  // neue Lesen der Tageswerte macht danach der Rechen-Prozess (maintainSteps, broker-remote pruneInBackground).
  * pruneSteps(res) {
    if (this.role !== 'write') { yield* this.redoApiSteps(res); yield* this.patternSteps(res); }
    const hourDays = this.settings.hourDays > 0 ? Math.max(retention.MIN_HOUR_DAYS, this.settings.hourDays) : 0;
    yield* retention.pruneSteps(this.db, { keepDays: this.settings.keepDays, hourDays, now: this.now() }, res);
    if (this.role !== 'write') yield* this.afterPruneSteps(res);
    pruneLogs(this.db, 30, this.now() * 1000);
    // ab 0.31.0: Protokoll des Abgleichs 90 Tage, Geloeschtes 30 Tage
    this.db.prepare('DELETE FROM sync_log WHERE t < ?').run(this.now() - synclog.LOG_DAYS * 86400);
    this.db.prepare('DELETE FROM sync_trash WHERE t < ?').run(this.now() - synclog.TRASH_DAYS * 86400);
    proof.prune(this.db, this.now(), broker.dayOf(this.now()));   // ab 0.35.0: belegte Verkaeufe 30 Tage
    if (res.snaps || res.hours) log(this.db, 'aufbewahrung', true, `${res.snaps} Kennzahlen zu Stundenwerten, ${res.hours} Stundenwerte zu Tageswerten verdichtet`);
    this.meta('pruneAt', this.now());
  }

  * afterPruneSteps(res) {
    res.pairs = sales.prune(this.db, this.now());
    // Zeilen sind verdichtet oder geloescht: Tageswerte neu lesen, ab 0.41.0 in Schritten (vorher beim naechsten Aufruf am Stueck)
    for (const m of this.db.prepare('SELECT id FROM markets').all()) yield* this.snaps.rebuildSteps(m.id, this.now());
  }

  // ab 0.44.0 im Rechen-Prozess nach dem Aufraeumen des Schreib-Prozesses
  * maintainSteps(res) {
    yield* this.redoApiSteps(res);
    yield* this.patternSteps(res);
    yield* this.afterPruneSteps(res);
  }

  async maintainInBackground() {
    if (this.pruning) return null;
    this.pruning = true;
    const res = {};
    try {
      for (const _ of this.maintainSteps(res)) {
        await new Promise((done) => setImmediate(done));
        if (this.closed) return res;
      }
      return res;
    } catch (e) {
      if (!this.closed) log(this.db, 'aufbewahrung', false, `Nach dem Aufräumen: ${e.message}`);
      return null;
    } finally { this.pruning = false; }
  }

  // ab 0.37.0 (Schema 12): Vergleiche der Blizzard-API bis zur Umstellung einzeln neu rechnen, neueste zuerst. Jeder Schritt
  // ist ein Paar (bei grossen Daten etwa 1 bis 2 Sek.), dazwischen bleibt der Manager bedienbar. Paare ohne Angebote
  // (schon verdichtet) bleiben, wie sie sind.
  * redoApiSteps(res = {}) {
    const max = Number(this.meta('apiRedoMax')) || 0;
    if (!max) return;
    const list = this.db.prepare(`SELECT p.id, p.market_id, p.a_id, p.b_id, p.ta, p.tb FROM sales_pair p
        JOIN snapshots a ON a.id = p.a_id JOIN snapshots b ON b.id = p.b_id
        WHERE p.src = 'api' AND p.id <= ? AND a.rows IS NOT NULL AND b.rows IS NOT NULL ORDER BY p.tb DESC`).all(max);
    let n = 0;
    for (const p of list) {
      tx(this.db, () => {
        this.db.prepare('DELETE FROM sales_cmp WHERE pair_id = ?').run(p.id);
        this.db.prepare('DELETE FROM sales_pair WHERE id = ?').run(p.id);
        sales.addPair(this.db, p.market_id, { id: p.a_id, t: p.ta }, { id: p.b_id, t: p.tb }, 'api');
      });
      n++;
      yield;
      if (this.closed) return;
    }
    this.meta('apiRedoMax', 0);
    this.statsCache = null;
    this.chanceCache = null;
    this.chanceRes = null;
    res.redone = n;
    if (n) log(this.db, 'aufbewahrung', true, `${n} Vergleiche der Blizzard-API neu gerechnet (umgestellte Angebote zählen nicht mehr als Verkauf)`);
  }

  // ab 0.38.0: Muster nach Tageszeit und Wochentag einmal am Tag je Markt (pattern.js), in meta patterns:<Markt>.
  // Bei grossen Daten etwa 15 Sek. je Markt, davon der groesste Teil eine Abfrage am Stueck.
  * patternSteps(res = {}) {
    const today = broker.dayOf(this.now());
    const light = lightMarkets(this.db);
    for (const m of this.db.prepare('SELECT id FROM markets').all()) {
      if (light.has(m.id)) continue;
      const k = `patterns:${m.id}`;
      const old = this.meta(k);
      if (old && old.day === today) continue;
      const out = new Map();
      yield* pattern.marketPatternSteps(this.db, m.id, this.now(), out);
      if (this.closed) return;
      this.meta(k, { day: today, t: this.now(), list: [...out] });
      if (out.size) res.patterns = (res.patterns || 0) + out.size;
      this.chanceCache = null;
      this.chanceRes = null;
      yield;
    }
  }

  // ab 0.45.0: Stabilitaet je Gegenstand, Kategorie und Markt (stability.js), nach jedem neuen Stand im Hintergrund
  // (mit echten Daten etwa 13 Sek. fuer den grossen Markt). In calc_cache 'stability', dsig = letzter Stand,
  // dazu der Verlauf des Markts in calc_cache 'stabHist'.
  * stabilitySteps(res = {}) {
    const light = lightMarkets(this.db);
    for (const m of this.db.prepare('SELECT id FROM markets').all()) {
      if (light.has(m.id)) continue;
      const last = this.db.prepare("SELECT MAX(t) AS t FROM snapshots WHERE market_id = ? AND source = 'scan'").get(m.id).t;
      if (last == null) continue;
      const c = this.calcGet(m.id, 'stability');
      if (c && c.dsig === String(last)) continue;
      const out = {};
      yield* stability.marketSteps(this.db, m.id, this.now(), out);
      if (this.closed) return;
      const h = this.calcGet(m.id, 'stabHist');
      this.calcPut(m.id, 'stability', String(last), '', out.value);
      this.calcPut(m.id, 'stabHist', String(last), '', stability.addHistory(h && h.value, out.value));
      res.stability = (res.stability || 0) + Object.keys(out.value.items).length;
      yield;
    }
  }

  async stabilityInBackground() {
    if (this.readOnly || this.stabBusy) return null;
    this.stabBusy = true;
    const res = {};
    try {
      for (const _ of this.stabilitySteps(res)) {
        await new Promise((done) => setImmediate(done));
        if (this.closed) return res;
      }
      return res;
    } catch (e) {
      if (!this.closed) log(this.db, 'stabilitaet', false, e.message);
      return null;
    } finally { this.stabBusy = false; }
  }

  // Stabilitaet eines Gegenstands (oder null) aus der letzten Rechnung
  stabilityOf(mid, key) {
    const c = this.calcGet(mid, 'stability');
    return c && c.value && c.value.items ? stability.unpack(c.value.items[key]) : null;
  }

  // Seite Stabilitaet in der Marktuebersicht: Markt, Gruppen, Kategorien, Verlauf und die Gegenstaende mit Namen
  stabilityView(marketKey) {
    const mid = this.marketId(marketKey);
    if (mid == null) return null;
    const c = this.calcGet(mid, 'stability');
    if (!c || !c.value) return { market: marketKey, t: null };
    const v = c.value;
    const names = new Map(this.db.prepare('SELECT key, name, quality, item_id FROM items').all().map((x) => [x.key, x]));
    const items = [];
    for (const [key, a] of Object.entries(v.items)) {
      const x = stability.unpack(a);
      if (x.f) continue;   // wenig Angebote: nur auf der Seite des Gegenstands
      const i = names.get(key) || {};
      items.push({ key, name: i.name || null, quality: i.quality ?? null, item: i.item_id ?? Number(String(key).split(':')[0]), ...x });
    }
    const h = this.calcGet(mid, 'stabHist');
    return { market: marketKey, t: v.t, apiStands: v.apiStands, groups: v.groups, cats: v.cats, items, hist: (h && h.value) || [],
      limits: { hour: stability.HOUR_LIMITS, day: stability.DAY_LIMITS }, levels: stability.LEVELS, few: stability.FEW };
  }

  // ab 0.46.0: nur Gruppen und Verlauf fuer die Uebersicht, ohne die Liste der Gegenstaende
  stabilitySummary(marketKey) {
    const mid = this.marketId(marketKey);
    if (mid == null) return null;
    const c = this.calcGet(mid, 'stability');
    if (!c || !c.value) return { market: marketKey, t: null };
    const h = this.calcGet(mid, 'stabHist');
    return { market: marketKey, t: c.value.t, groups: c.value.groups, hist: (h && h.value) || [], levels: stability.LEVELS };
  }

  retention(keepDays, hourDays) {
    const k = keepDays == null ? this.settings.keepDays : keepDays;
    const h = hourDays == null ? this.settings.hourDays : hourDays;
    return retention.estimate(this.db, { keepDays: k, hourDays: h, now: this.now(), current: dbSize(this.db) });
  }

  // ab Manager 0.43.0: fertige Ergebnisse je Markt (Chancen, Marktuebersicht) in calc_cache. dsig = Datenstand (dataSig),
  // rsig = Regeln und Vorgaben (chance-client ruleSig). Der Lese-Prozess zeigt ein Ergebnis zu einem aelteren Datenstand,
  // solange die Neurechnung laeuft, aber nie eines zu alten Regeln.
  calcPut(mid, name, dsig, rsig, value) {
    if (this.readOnly) return false;
    this.db.prepare('INSERT OR REPLACE INTO calc_cache(market_id, name, dsig, rsig, t, data) VALUES (?, ?, ?, ?, ?, ?)')
      .run(mid, name, dsig, rsig, this.now(), zlib.deflateSync(Buffer.from(JSON.stringify(value), 'utf8')));
    return true;
  }

  calcGet(mid, name) {
    const r = this.db.prepare('SELECT dsig, rsig, t, data FROM calc_cache WHERE market_id = ? AND name = ?').get(mid, name);
    if (!r) return null;
    this.calcMem = this.calcMem || new Map();
    const k = `${mid}|${name}`;
    const m = this.calcMem.get(k);
    if (m && m.dsig === r.dsig && m.rsig === r.rsig && m.t === r.t) return m;
    const x = { dsig: r.dsig, rsig: r.rsig, t: r.t, value: JSON.parse(zlib.inflateSync(Buffer.from(r.data)).toString('utf8')) };
    this.calcMem.set(k, x);
    return x;
  }

  // Stand der Daten eines Markts: Aendert er sich, sind fertig gerechnete Listen und Bereiche alt.
  // ab 0.40.0: nur Scans und Staende der API zaehlen. Eine Live-Abfrage aus Broker loeste vorher die ganze Neurechnung beider
  // Maerkte aus (rund 20 Sek.), aenderte daran aber fast nichts. Ihr Preis zeigt sich auf der Gegenstandsseite sofort.
  dataSig(mid) {
    const last = this.db.prepare("SELECT id FROM snapshots WHERE market_id = ? AND source = 'scan' ORDER BY t DESC LIMIT 1").get(mid);
    const n = this.db.prepare("SELECT COUNT(*) AS n FROM snapshots WHERE market_id = ? AND source = 'scan'").get(mid).n;
    return `${broker.dayOf(this.now())}|${last ? last.id : ''}|${n}|${JSON.stringify(this.meta('brokerFiles') || {})}`;
  }

  // Absatz aller Gegenstaende eines Markts, einmal je Stand gerechnet (ab 0.23.0, vorher zweimal je Einlesen)
  statsOf(mid) {
    const sig = this.dataSig(mid);
    this.statsCache = this.statsCache || new Map();
    const c = this.statsCache.get(mid);
    if (c && c.sig === sig) return c.value;
    const value = sales.marketStats(this.db, mid, this.now());
    this.statsCache.set(mid, { sig, value });
    return value;
  }

  // Ueblicher Bereich aller Gegenstaende eines Markts, einmal je Stand gerechnet
  bands(mid) {
    const sig = this.dataSig(mid);
    this.bandCache = this.bandCache || new Map();
    const c = this.bandCache.get(mid);
    if (c && c.sig === sig) return c.value;
    const days = this.snaps.dayValues(mid, this.now(), longterm.DAYS);
    const value = { ...longterm.marketLongTerm(this.db, mid, this.now(), days), days };
    value.shifts = longterm.shifts(this.db, mid, this.now(), value.items);   // F54
    this.bandCache.set(mid, { sig, value });
    return value;
  }

  // Ganze Gegenstandsliste rechnen (teuer, ueber alle Momentaufnahmen)
  computeList(marketKey, mid) {
    const r = history.itemList(this.db, marketKey, this.now(), this.snaps.listParts(mid, this.now()));
    const st = this.statsOf(mid);
    const bd = this.bands(mid);
    const lt = bd.items;
    const comm = new Map(this.db.prepare('SELECT key, commodity, variant FROM items').all().map((x) => [x.key, x.variant ? 0 : x.commodity]));
    for (const it of r.items) {
      const s = st.get(it.key);
      it.sales = s ? { perDay: s.perDay, level: s.level, rate: s.rate } : null;
      const b = lt.get(it.key);
      it.band = b ? { low: Math.max(0, b.lang * (1 - b.schw)), high: b.lang * (1 + b.schw), lang: b.lang, days: b.days } : null;
      const sh = b && bd.shifts.get(it.key);   // F54: Bereich veraltet, Preis hat ein neues Niveau
      if (sh) it.band.shift = sh.dir;
      if (b && b.schw > chances.UNSURE) it.band.unsure = true;   // F50c: Bereich zu breit
      it.commodity = comm.has(it.key) ? comm.get(it.key) : null;
    }
    return r;
  }

  // Fertige Liste aus dem Speicher oder der Datenbank, nur bei neuen Daten neu gerechnet
  // fresh (ab 0.44.0): immer zum neuesten Stand rechnen, auch im Schreib-Prozess (buildMarkets)
  listOf(mid, marketKey, fresh = false) {
    const sig = this.dataSig(mid);
    this.listCache = this.listCache || new Map();
    const mem = this.listCache.get(mid);
    const stored = this.derivedOnly && !fresh;
    // ab 0.42.0: Der Lese-Prozess nimmt die gespeicherte Liste auch, wenn die Neurechnung nach einem neuen Stand noch laeuft.
    // ab 0.43.0 merkt er sie sich mit dem Stand der gespeicherten Liste. Vorher galt sie fuer den neuen Stand, und die
    // fertige neue Liste kam erst nach dem uebernaechsten Stand an.
    if (stored) {
      const r = this.db.prepare('SELECT sig FROM list_cache WHERE market_id = ?').get(mid);
      if (r && mem && mem.rowSig === r.sig) return mem.value;
      if (!r && mem && mem.sig === sig) return mem.value;
    } else if (mem && mem.sig === sig) return mem.value;
    const row = this.db.prepare('SELECT sig, data FROM list_cache WHERE market_id = ?').get(mid);
    let value;
    if (row && (row.sig === sig || stored)) {
      value = JSON.parse(zlib.inflateSync(Buffer.from(row.data)).toString('utf8'));
    } else {
      value = this.computeList(marketKey, mid);
      if (!this.readOnly) this.db.prepare('INSERT OR REPLACE INTO list_cache(market_id, sig, data) VALUES (?, ?, ?)').run(mid, sig, zlib.deflateSync(Buffer.from(JSON.stringify(value), 'utf8')));
    }
    this.listCache.set(mid, { sig, rowSig: row ? row.sig : null, value });
    return value;
  }

  itemList(marketKey) {
    const mid = this.marketId(marketKey);
    if (mid == null) return { market: marketKey, items: [], lastScan: null };
    const list = this.listOf(mid, marketKey);
    // ab 0.45.0: Stabilitaet aus der eigenen Rechnung dazu (laeuft nach der Liste, darum erst hier)
    const c = this.calcGet(mid, 'stability');
    const st = c && c.value && c.value.items;
    if (!st) return list;
    return { ...list, items: list.items.map((x) => {
      const a = st[x.key];
      return a ? { ...x, stab: { i: a[2], g: a[3], f: a[11] } } : x;
    }) };
  }

  itemDetail(marketKey, key, range) {
    const days = { '1d': 1, '7d': 7, '30d': 30, '90d': 90 }[range];
    const from = days ? this.now() - days * 86400 : null;
    const d = history.itemDetail(this.db, marketKey, key, { from, now: this.now() });
    if (d) {
      d.longterm = this.itemLongTerm(marketKey, key);
      const mid = this.marketId(marketKey);
      d.shift = d.longterm ? longterm.shifts(this.db, mid, this.now(), new Map([[key, d.longterm]]), key).get(key) || null : null;   // F54
      const s = sales.marketStats(this.db, mid, this.now(), key).get(key) || null;
      d.sales = s;
      d.depth = d.longterm ? this.itemDepth(mid, key, d.longterm) : null;
      // Bereich und Absatz je Tag fuer das Diagramm, im gewaehlten Zeitraum (Alles: hoechstens ein Jahr, Absatz ab 0.66.0 nur 90 Tage)
      const today = broker.dayOf(this.now());
      const first = [...d.own, ...d.hours, ...d.days, ...d.broker].reduce((m, x) => Math.min(m, x.t), this.now());
      const fromDay = Math.max(today - 365, broker.dayOf(from != null ? from : first));
      d.bands = longterm.itemBandHistory(this.db, mid, key, fromDay, today).map((b) => ({ ...b, t: broker.dayTime(b.day) }));
      d.salesDays = sales.itemDays(this.db, mid, key, fromDay).filter((x) => x.secs > 0)
        .map((x) => ({ day: x.day, t: broker.dayTime(x.day), perDay: x.sold / x.secs * 86400, minutes: x.secs / 60 }));
      const v = this.db.prepare('SELECT vendor, commodity FROM items WHERE key = ?').get(key);
      d.vendor = v ? v.vendor : null;
      d.commodity = v ? v.commodity : null;
      d.others = this.otherMarkets(mid, key);
      // ab 0.45.0: Stabilitaet, dazu der Markt und die Kategorie zum Vergleich
      const sb = this.stabilityOf(mid, key);
      if (sb) {
        const c = this.calcGet(mid, 'stability').value;
        const cat = (k) => (k ? (c.cats || []).find((x) => x.key === k) || null : null);
        d.stability = { ...sb, t: c.t, levels: stability.LEVELS, limits: { hour: stability.HOUR_LIMITS, day: stability.DAY_LIMITS },
          market: c.groups.all, mass: c.groups.mass, cat: cat(sb.c != null ? `c${sb.c}` : null), sub: cat(sb.c != null && sb.s != null ? `c${sb.c}/s${sb.s}` : null) };
      } else d.stability = null;
    }
    return d;
  }

  // F50b fuer die Gegenstandsseite (Manager 0.22.0): wie viel Ware liegt im letzten Scan unter dem ueblichen Bereich?
  // Rueckgabe { below, t } oder null (kein Scan, nichts darunter)
  itemDepth(mid, key, b) {
    const last = this.db.prepare("SELECT id, t FROM snapshots WHERE market_id = ? AND source = 'scan' AND rows IS NOT NULL ORDER BY t DESC LIMIT 1").get(mid);
    if (!last) return null;
    const rows = chances.rowsOf(this.db, last.id);
    if (!rows) return null;
    const lo = chances.low(b);
    let below = 0;
    for (const r of rows) {
      if (itemKey(r) !== key || !(r.qty > 0)) continue;
      const p = unitPrice(r);
      if (p != null && p < lo) below += r.qty * r.n;
    }
    return below > 0 ? { below, t: last.t } : null;
  }

  // ---------- Daten fuer die Oberflaeche ----------
  overview() {
    const db = this.db;
    const markets = db.prepare('SELECT id, key, region FROM markets ORDER BY key').all().map((m) => this.marketInfoCached(m));
    const ack = this.meta('ack');
    return {
      dbSize: dbSize(db),
      tips: this.tipStats(),
      markets,
      game: { files: this.lastFiles, lastImport: this.lastImport },
      api: this.api.summary(),
      back: ack ? { t: ack.t, count: ack.ids.length, file: ack.file, items: ack.items || 0, sales: ack.sales || 0, bytes: ack.bytes || 0, day: ack.day || null } : null,
      log: db.prepare('SELECT t, kind, ok, text FROM log ORDER BY id DESC LIMIT 40').all(),
      brokerHist: db.prepare("SELECT COUNT(DISTINCT item_key) AS items, COUNT(DISTINCT num) AS days, MIN(t) AS t0, MAX(t) AS t1 FROM hist WHERE source = 'broker' AND period = 'day'").get(),
    };
  }

  marketInfo(m) {
    const db = this.db;
    const last = db.prepare("SELECT id, t, offers, items, char, art FROM snapshots WHERE market_id = ? AND source = 'scan' ORDER BY t DESC LIMIT 1").get(m.id);
    const scans = db.prepare("SELECT COUNT(*) AS n FROM snapshots WHERE market_id = ? AND source = 'scan' AND art <> 'api'").get(m.id).n;
    const stands = db.prepare("SELECT COUNT(*) AS n FROM snapshots WHERE market_id = ? AND art = 'api'").get(m.id).n;
    const lives = db.prepare("SELECT COUNT(*) AS n FROM snapshots WHERE market_id = ? AND source = 'live'").get(m.id).n;
    const items = db.prepare('SELECT COUNT(DISTINCT kid) AS n FROM item_snap_n WHERE market_id = ?').get(m.id).n;
    const since = (last ? last.t : this.now()) - 30 * 86400;
    const history = db.prepare("SELECT t, offers, items FROM snapshots WHERE market_id = ? AND source = 'scan' AND t >= ? ORDER BY t").all(m.id, since);
    return { key: m.key, label: marketLabel(m.key), light: lightMarkets(db).has(m.id), region: m.region, lastScan: last || null, scans, stands, lives, items, history, moves: last ? this.moves(m.id, last) : null };
  }

  // Marktdaten einmal je Stand, die Zaehlungen laufen sonst bei jedem Neuladen ueber alle Zeilen
  marketInfoCached(m) {
    const sig = this.dataSig(m.id);
    this.infoCache = this.infoCache || new Map();
    const c = this.infoCache.get(m.id);
    if (c && c.sig === sig) return c.value;
    const value = this.marketInfo(m);
    this.infoCache.set(m.id, { sig, value });
    return value;
  }

  // Derselbe Gegenstand in den anderen Maerkten, die der Manager kennt
  otherMarkets(mid, key) {
    const out = [];
    for (const m of this.db.prepare('SELECT id, key FROM markets WHERE id <> ? ORDER BY key').all(mid)) {
      const last = this.db.prepare("SELECT id, t FROM snapshots WHERE market_id = ? AND source = 'scan' ORDER BY t DESC LIMIT 1").get(m.id);
      const c = last && this.db.prepare('SELECT min, median, qty, auctions FROM item_snap WHERE sid = (SELECT sid FROM snapshots WHERE id = ?) AND item_key = ?').get(last.id, key);
      if (c && c.qty > 0) out.push({ market: m.key, label: marketLabel(m.key), t: last.t, min: c.min, median: c.median, qty: c.qty, auctions: c.auctions });
    }
    return out;
  }

  // ab 0.59.0: Maerkte, aus denen das Spiel je etwas geschickt hat (Scan oder Live-Abfrage, nicht die Blizzard-API).
  // Nur sie kommen in Data.lua. Die gegnerische Fraktion kennt der Manager oft nur aus der API, im Spiel braucht sie
  // niemand, und sie machte Data.lua um ein Drittel groesser. Gemerkt in meta.gameMarkets, damit ein Markt nicht
  // wieder verschwindet, wenn das Aufraeumen seine alten Scans loescht.
  gameMarketKeys() {
    const keep = new Set(this.meta('gameMarkets') || []);
    const n = keep.size;
    for (const m of this.db.prepare(`SELECT m.key FROM markets m WHERE EXISTS
        (SELECT 1 FROM snapshots s WHERE s.market_id = m.id AND s.art <> 'api')`).all()) keep.add(m.key);
    if (keep.size !== n) this.meta('gameMarkets', [...keep].sort());
    return keep;
  }

  // Nur die Maerkte aus dem Spiel (gameMarketKeys)
  marketsForGame(lua) {
    const keep = this.gameMarketKeys();
    const out = {};
    for (const [k, v] of Object.entries(lua || {})) if (keep.has(k)) out[k] = v;
    return out;
  }

  // Andere interne Namen eines Markts fuer Data.lua
  aliases() {
    const out = {};
    for (const a of this.db.prepare('SELECT a.alias, m.key FROM market_alias a JOIN markets m ON m.id = a.market_id').all()) out[a.alias] = a.key;
    return out;
  }

  // ---------- Konten (ab 0.29.0, Peon_Manager_Angleichung.md 3.1) ----------
  // Einkaufslisten und Beobachtung gelten je WoW-Konto, wie in den Addons. Broker legt dafuer eine Kennung an
  // (PeonBrokerDB.acct), weil das Spiel den Namen des Kontoordners nicht kennt.
  //   meta accts        = { [Kennung]: { name, since } }   eigener Name im Manager, seit wann bekannt
  //   meta acctFolders  = { [Ordner]: { id, mt } }          zuletzt gelesene Kennung je Kontoordner (id null: Broker ohne Kennung)
  //   meta acctSel      = gewaehltes Konto fuer Stern, Einkaufslisten und die Seiten
  //   meta acctMigrated = { t, acct }                       Umstellung: der fruehere gemischte Stand ging an dieses Konto
  // Solange noch kein Konto eine Kennung hat, gilt der fruehere gemischte Stand (Konto null, meta shop und watch).
  acctReg() { return this.meta('accts') || {}; }
  acctFolders() { return this.meta('acctFolders') || {}; }

  // Kontoordner, die es noch gibt und die zu dieser Kennung gehoeren, neuester zuerst
  acctFoldersOf(id, present = null) {
    const have = present || new Set(broker.findFiles(this.settings.wowDir).map((f) => f.account));
    return Object.entries(this.acctFolders()).filter(([f, x]) => x && x.id === id && have.has(f)).sort((a, b) => (b[1].mt || 0) - (a[1].mt || 0));
  }

  acctSel() {
    const reg = this.acctReg();
    const ids = Object.keys(reg);
    if (!ids.length) return null;
    const sel = this.meta('acctSel');
    if (sel && reg[sel]) return sel;
    // sonst das Konto, in dem zuletzt gespielt wurde
    let best = ids[0], bestMt = -1;
    for (const x of Object.values(this.acctFolders())) {
      if (x && x.id && reg[x.id] && (x.mt || 0) > bestMt) { best = x.id; bestMt = x.mt || 0; }
    }
    return best;
  }

  // Ergebnisse aus importBroker: Kennungen merken, neue Konten anlegen, beim ersten Konto den frueheren Stand uebergeben
  noteAccounts(results) {
    const folders = this.acctFolders();
    const reg = this.acctReg();
    const fresh = [];
    for (const r of [...results].sort((a, b) => (b.mt || 0) - (a.mt || 0))) {
      if (!r.folder || r.error) continue;
      folders[r.folder] = { id: r.acct || null, mt: r.mt || 0 };
      if (r.acct && !reg[r.acct]) { reg[r.acct] = { name: null, since: this.now() }; fresh.push(r.acct); }
    }
    this.meta('acctFolders', folders);
    this.meta('accts', reg);
    if (fresh.length && !this.meta('acctMigrated')) this.migrateLegacy(fresh[0]);
    return fresh;
  }

  // Umstellung (Konzept Abschnitt 6): Der bisherige gemischte Stand geht an das erste Konto mit Kennung, also an das
  // Konto, in dem nach dem Update zuerst gespielt wurde. Andere Konten beginnen mit dem, was ihr Spiel liefert.
  // Der fruehere Stand bleibt unveraendert in der Datenbank (meta shop und watch, Tabelle favorites).
  migrateLegacy(id) {
    const shop = this.shopDoc(null);
    const watch = this.watchDoc(null);
    this.meta(`shop:${id}`, shop);
    this.meta(`watch:${id}`, watch);
    this.meta('acctMigrated', { t: this.now(), acct: id });
    log(this.db, 'konten', true, `Erstes Konto mit Kennung: ${shop.lists.length} Einkaufslisten und ${Object.keys(watch.items).length} beobachtete Gegenstände übernommen`);
  }

  // Zu welchem Konto gehoert ein Ergebnis aus importBroker? undefined = nicht abgleichen
  acctOfResult(r) {
    const reg = this.acctReg();
    if (!r.acct) return Object.keys(reg).length ? undefined : null;   // Broker ohne Kennung: nur vor dem ersten Konto
    if (!reg[r.acct]) return undefined;
    const fs_ = this.acctFoldersOf(r.acct);
    if (fs_.length > 1 && r.folder && fs_[0][0] !== r.folder) return undefined;   // dieselbe Kennung in zwei Ordnern: nur der neuere
    return r.acct;
  }

  // Charaktere eines Kontoordners zum Erkennen (aus Peon_Ledger.lua), gelesen nur bei neuer Datei
  acctChars(folder) {
    if (!folder) return [];
    const f = path.join(this.settings.wowDir, 'WTF', 'Account', folder, 'SavedVariables', 'Peon_Ledger.lua');
    let mt = 0;
    try { mt = fs.statSync(f).mtimeMs; } catch { return []; }
    this.charCache = this.charCache || new Map();
    const c = this.charCache.get(f);
    if (c && c.mt === mt) return c.names;
    const names = [];
    try {
      const realms = (parseLua(fs.readFileSync(f)).PeonLedgerDB || {}).realms || {};
      for (const r of Object.values(realms)) for (const n of Object.keys((r && r.chars) || {})) names.push(n);
    } catch { /* Datei kaputt: dann ohne Namen */ }
    names.sort((a, b) => a.localeCompare(b, 'de'));
    this.charCache.set(f, { mt, names });
    return names;
  }

  // Fuer die Seite Datenlage: alle Konten mit Ordner, Charakteren und Zahlen, dazu Ordner mit Broker ohne Kennung
  accounts() {
    const present = new Set(broker.findFiles(this.settings.wowDir).map((f) => f.account));
    const sel = this.acctSel();
    const list = Object.entries(this.acctReg()).map(([id, a]) => {
      const fs_ = this.acctFoldersOf(id, present);
      const folder = fs_.length ? fs_[0][0] : null;
      return { id, name: a.name || null, folder, folders: fs_.map((x) => x[0]), dup: fs_.length > 1, mt: fs_.length ? fs_[0][1].mt : null,
        chars: this.acctChars(folder), selected: id === sel, lists: this.shopDoc(id).lists.length, watch: Object.keys(this.watchDoc(id).items).length };
    }).sort((a, b) => (b.mt || 0) - (a.mt || 0));
    const waiting = Object.entries(this.acctFolders()).filter(([f, x]) => x && !x.id && present.has(f)).map(([f]) => f).sort();
    return { list, waiting, selected: sel, migrated: this.meta('acctMigrated') };
  }

  selectAccount(id) {
    if (!this.acctReg()[id]) return false;
    this.meta('acctSel', id);
    return true;
  }

  nameAccount(id, name) {
    const reg = this.acctReg();
    if (!reg[id]) return false;
    const n = String(name || '').trim().slice(0, 40);
    reg[id] = { ...reg[id], name: n || null };
    this.meta('accts', reg);
    return true;
  }

  // Konten, fuer die etwas abgeglichen wird (vor dem ersten Konto nur der fruehere Stand)
  acctIds() {
    const ids = Object.keys(this.acctReg());
    return ids.length ? ids : [null];
  }

  // Fuer Data.lua: { [Kennung]: { shop, watch } } oder null, solange kein Konto eine Kennung hat
  acctsForGame() {
    const ids = Object.keys(this.acctReg());
    if (!ids.length) return null;
    const out = {};
    for (const id of ids) {
      const shop = this.shopForGame(id);
      const watch = this.watchForGame(id);
      if (shop || watch) out[id] = { ...(shop ? { shop } : {}), ...(watch ? { watch } : {}) };
    }
    return out;
  }

  // Data.lua sofort neu schreiben (nach Eingaben im Manager). Die Werte fuer Broker rechnet das nicht neu.
  // Ab 0.34.0 ohne Neuberechnung: Fehlen die Werte aus dem letzten Einlesen (Manager gerade gestartet), bleiben die Maerkte
  // aus der vorhandenen Data.lua. Vorher rechnete die erste Eingabe nach dem Start alle Maerkte neu (Sekunden).
  marketsForBridge() {
    if (this.lastLua) return this.lastLua;
    try {
      const d = parseLua(fs.readFileSync(path.join(addonDir(this.settings.wowDir), 'Data.lua'))).PeonBridgeData;
      if (d && d.markets && typeof d.markets === 'object') return d.markets;
    } catch { /* keine oder kaputte Datei: dann ohne Werte, das naechste Einlesen schreibt sie neu */ }
    return {};
  }

  writeBridge(area) {
    const ack = this.meta('ack');
    const lua = this.marketsForBridge();
    try {
      const marks = this.host.reports.marks();
      // Maerkte aus der vorhandenen Data.lua sind schon die fuers Spiel
      const w = writeData(this.settings.wowDir, { ack: ack ? ack.ids : [], markets: this.lastLua ? this.marketsForGame(lua) : lua, channels: this.host.channels(), version: this.version, now: this.now(), aliases: this.aliases(), accts: this.acctsForGame(), tipWant: this.lastWant, ...marks });
      // Der Vergleich beim naechsten Einlesen schreibt sonst noch einmal, das schadet nicht
      if (ack) this.meta('ack', { ...ack, t: this.now(), bytes: w.bytes, hash: null });
      return true;
    } catch (e) {
      log(this.db, area || 'konten', false, `Data.lua: ${e.message}`);
      return false;
    }
  }

  // Einmalige Reparatur (ab 0.34.0): Eintraege aus der Zeit ohne Grenzen (bis 0.29.0 nur "beobachtet") haben ihre Zeiten
  // je Wert aus u bekommen. Bei gleicher Zeit wie im Spiel kamen die Grenzen aus dem Spiel nie an, und ein leerer Wert
  // konnte im Spiel eine Grenze loeschen. Leere Werte ohne Eingabe im Manager (kein Eintrag im Protokoll) bekommen die
  // Zeit 0, dann gewinnt beim naechsten Einlesen die Grenze aus dem Spiel. Wartende leere Werte entfallen.
  repairWatchTimes() {
    if (this.meta('fixWatchT')) return 0;
    if (this.readOnly) throw new Error('Reparatur steht noch aus');   // ab 0.43.0: dann antwortet der erste Prozess
    let n = 0;
    const logged = this.db.prepare("SELECT 1 FROM sync_log WHERE acct IS ? AND area = 'watch' AND origin = 'manager' AND item_key = ? AND field = ? LIMIT 1");
    for (const acct of this.acctIds()) {
      const d = this.watchDoc(acct);
      const pend = this.pendOf(acct);
      let changed = false;
      for (const [k, w] of Object.entries(d.items)) {
        for (const f of ['buy', 'up']) {
          const empty = f === 'buy' ? w.lim == null && w.pct == null : w.up == null;
          if (!empty || !w.t || !(w.t[f] > 0) || logged.get(acct, k, f)) continue;
          w.t[f] = 0;
          delete pend[`w|${k}|${f}`];
          changed = true;
          n++;
        }
      }
      if (changed) { this.saveWatch(acct, d); this.savePend(acct, pend); }
    }
    this.meta('fixWatchT', { t: this.now(), n });
    if (n) log(this.db, 'beobachtung', true, `Reparatur: ${n} leere Grenzen übernehmen beim nächsten Einlesen die Werte aus dem Spiel`);
    return n;
  }

  // ---------- Beobachtung (bis 0.23 Favoriten) ----------
  // Je Konto in meta watch:<Kennung>, Aufbau und Regeln in watching.js (ab 0.30.0 mit Kaufen bis und Zielpreis).
  // Konto null: der fruehere gemischte Stand (meta watch, bis 0.28.0 Tabelle favorites und meta watchGone).
  watchDoc(acct = this.acctSel()) {
    const d = this.meta(acct ? `watch:${acct}` : 'watch');
    if (d) return watching.clean(d);
    if (acct) return watching.empty();
    const items = {};
    for (const r of this.db.prepare('SELECT item_key, added FROM favorites').all()) items[r.item_key] = r.added || 0;
    return watching.clean({ items, gone: this.meta('watchGone') || {} });
  }

  saveWatch(acct, d) { this.meta(acct ? `watch:${acct}` : 'watch', d); }

  favorites(acct = this.acctSel()) {
    return Object.entries(this.watchDoc(acct).items).sort((a, b) => a[1].u - b[1].u || (a[0] < b[0] ? -1 : 1)).map(([k]) => k);
  }

  watchGone(acct = this.acctSel()) { return this.watchDoc(acct).gone; }

  // Eingabe im Manager (gewaehltes Konto): speichern, ins Protokoll, als wartend merken und gleich fuer das Spiel bereitlegen.
  // as = andere Art im Protokoll (etwa "wiederhergestellt")
  watchEdit(fn, acct = this.acctSel(), as = null) {
    const d = this.watchDoc(acct);
    const before = synclog.clone(d);
    const changed = fn(d, this.now());
    if (changed) {
      this.saveWatch(acct, d);
      this.noteManager(acct, synclog.diffWatch(before, d), as);
      this.writeBridge('beobachtung');
    }
    return changed;
  }

  setFavorite(key, on) {
    const n = on ? this.db.prepare('SELECT name, quality FROM items WHERE key = ?').get(String(key)) : null;
    const removed = this.watchEdit((d, now) => (on ? watching.add(d, key, now, { name: n && n.name, quality: n && n.quality }) : watching.remove(d, key, now)));
    if (!on && removed) this.setWatchBell(key, null, false);   // ab 0.32.0: neue Eintraege beginnen ohne Glocken
    return this.favorites();
  }

  // ---------- Seite Beobachten und Meldungen (ab 0.32.0, Angleichung A4, Konzept 4.1 und 4.3) ----------
  // Glocken je Konto nur im Manager, nicht abgeglichen: meta bells:<Kennung> = { [Schluessel]: { buy, up } }, ohne Eintrag aus
  watchBells(acct = this.acctSel()) { return this.meta(acct ? `bells:${acct}` : 'bells') || {}; }

  // Glocke setzen: which "buy" (Kaufen bis) oder "up" (Zielpreis), null = beide
  setWatchBell(key, which, on) {
    const acct = this.acctSel();
    const b = this.watchBells(acct);
    const k = String(key);
    const cur = { ...(b[k] || {}) };
    for (const w of which ? [which] : ['buy', 'up']) { if (on) cur[w] = true; else delete cur[w]; }
    if (Object.keys(cur).length) b[k] = cur; else delete b[k];
    this.meta(acct ? `bells:${acct}` : 'bells', b);
    return true;
  }

  // Eine Zeile: Preis im letzten Stand, Kaufen bis (Betrag oder aus % gerechnet, Vergleichspreis wie bei der Einkaufsliste),
  // Zielpreis, Rat wie im Spiel: KAUFEN auf oder unter Kaufen bis, VERKAUFEN auf oder ueber dem Zielpreis
  watchRow(key, w, cur, bell, wait = []) {
    const ref = cur ? (cur.avg7 ?? cur.median ?? null) : null;
    const buyLimit = w.lim != null ? w.lim : w.pct != null && ref != null ? Math.floor(ref * (1 - w.pct / 100)) : null;
    const price = cur && cur.inLast && cur.min != null ? cur.min : null;
    const advice = price == null ? null : buyLimit != null && price <= buyLimit ? 'buy' : w.up != null && price >= w.up ? 'sell' : null;
    const info = cur ? null : this.db.prepare('SELECT name, quality FROM items WHERE key = ?').get(String(key));
    return { key, name: (cur && cur.name) || w.name || (info && info.name) || null, quality: cur ? cur.quality : (w.q ?? (info && info.quality) ?? null),
      price, qty: cur && cur.inLast ? cur.qty : 0, band: (cur && cur.band) || null, ref,
      buy: w.lim != null ? { lim: w.lim } : w.pct != null ? { pct: w.pct } : null, buyLimit, up: w.up ?? null, advice,
      bells: { buy: !!(bell && bell.buy), up: !!(bell && bell.up) }, wait: wait.some((p) => p.startsWith(`w|${key}|`)),
      // ab 0.51.0: Listen und Schnellkauf wie in Broker
      lists: { buyout: watching.inBuyout(w), quick: watching.inQuick(w), trade: watching.inTrade(w) },
      qlim: w.qlim ?? null, qgold: w.qgold ?? 0, quickHit: price != null && w.qlim != null && price <= w.qlim };
  }

  // Ansicht Beobachten fuer einen Markt (gewaehltes Konto). Rat zuerst, dann nach Name
  watchView(marketKey) {
    this.repairWatchTimes();
    const acct = this.acctSel();
    const d = this.watchDoc(acct);
    const mid = this.marketId(marketKey);
    const list = mid == null ? { items: [], lastScan: null } : this.listOf(mid, marketKey);
    const byKey = new Map(list.items.map((x) => [x.key, x]));
    const bells = this.watchBells(acct);
    const wait = this.waiting(acct);
    const order = { buy: 0, sell: 1 };
    const rows = Object.entries(d.items).map(([k, w]) => this.watchRow(k, w, byKey.get(k), bells[k], wait))
      .sort((a, b) => (order[a.advice] ?? 2) - (order[b.advice] ?? 2) || String(a.name || a.key).localeCompare(String(b.name || b.key), 'de'));
    // ab 0.51.0: Liste Markttausch mit den Werten des Marktvergleichs (beide Haeuser)
    let pair = null;
    try {
      const p = this.comparePairOf(marketKey);
      const c = p && this.calcGet(p.home.id, 'compare');
      if (c && c.value) {
        const byCmp = new Map(c.value.items.map((x) => [x.key, x]));
        pair = { home: marketLabel(p.home.key), neutral: marketLabel(p.neutral.key), cutSure: c.value.cutSure, cutN: c.value.cutN };
        for (const r of rows) if (r.lists.trade) r.cmp = byCmp.get(r.key) || null;
      }
    } catch { /* ohne Marktvergleich bleibt die Liste ohne Werte */ }
    return { rows, pair, lastScan: list.lastScan || null, running: !!(this.gameState && this.gameState.running) };
  }

  // Nach neuen Daten: Welche Grenze mit Glocke ist gerade erreicht? Gemeldet wird einmal und erst wieder, nachdem der
  // Preis auf der anderen Seite der Grenze lag. Ohne Preis im letzten Stand bleibt der Zustand. Alle Konten und Maerkte.
  watchCheck() {
    const was = this.meta('watchHits') || {};
    const next = {}, out = [];
    const reg = this.acctReg();
    const markets = this.db.prepare('SELECT id, key FROM markets').all();
    for (const acct of this.acctIds()) {
      const bells = this.watchBells(acct);
      const d = this.watchDoc(acct);
      const keys = Object.keys(bells).filter((k) => d.items[k]);
      if (!keys.length) continue;
      for (const m of markets) {
        const byKey = new Map(this.listOf(m.id, m.key).items.map((x) => [x.key, x]));
        for (const k of keys) {
          const row = this.watchRow(k, d.items[k], byKey.get(k), bells[k]);
          for (const which of ['buy', 'up']) {
            if (!row.bells[which]) continue;
            const limit = which === 'buy' ? row.buyLimit : row.up;
            if (limit == null) continue;
            const id = `${acct}|${m.id}|${k}|${which}`;
            const hit = row.price == null ? !!was[id] : which === 'buy' ? row.price <= limit : row.price >= limit;
            if (!hit) continue;
            next[id] = 1;
            if (!was[id] && row.price != null) {
              out.push({ acct, acctName: acct && reg[acct] ? reg[acct].name : null, market: m.key, label: marketLabel(m.key), key: k, name: row.name || k, which, price: row.price, limit });
            }
          }
        }
      }
    }
    this.meta('watchHits', next);
    return out;
  }

  // Kaufen bis: kind 'abs' (Kupfer) oder 'pct' (% unter dem Vergleichspreis), null = keine Grenze (ab 0.30.0)
  setWatchBuy(key, kind, value) { return this.watchEdit((d, now) => watching.setBuy(d, key, kind || null, value, now)); }
  // Zielpreis in Kupfer, leer = keine Grenze (ab 0.30.0)
  setWatchUp(key, value) { return this.watchEdit((d, now) => watching.setUp(d, key, value, now)); }
  // ab 0.51.0: Schnellkauf (Kaufen bis, Limit pro Kauf) und Haken der Listen wie in Broker
  setWatchQuick(key, qlim, qgold) { return this.watchEdit((d, now) => watching.setQuick(d, key, { qlim, qgold }, now)); }
  setWatchList(key, list, on) {
    const n = on ? this.db.prepare('SELECT name, quality FROM items WHERE key = ?').get(String(key)) : null;
    const r = this.watchEdit((d, now) => {
      const fresh = !d.items[String(key)];
      const x = watching.setList(d, key, list, on, now);
      const w = d.items[String(key)];
      if (fresh && w && n) { if (n.name) w.name = n.name; if (n.quality != null) w.q = n.quality; }
      return x;
    });
    if (r === 'removed') this.setWatchBell(key, null, false);
    return r;
  }

  // Beobachtung aus dem Spiel einmischen (ab 0.24, ab 0.29.0 je Konto, ab 0.30.0 je Wert). Rueckgabe: true bei Aenderung
  watchFromGame(results) {
    const docs = new Map();
    for (const r of results) {
      if (!r.watch) continue;
      const acct = this.acctOfResult(r);
      if (acct === undefined) continue;
      if (!docs.has(acct)) { const d = this.watchDoc(acct); docs.set(acct, { d, before: synclog.clone(d), changed: watching.purge(d, this.now()), pend: this.pendOf(acct), conflicts: [] }); }
      const x = docs.get(acct);
      x.conflicts.push(...synclog.checkPending(x.pend, 'watch', r.watch, this.now()));   // ab 0.31.0
      if (watching.merge(x.d, r.watch)) x.changed = true;
    }
    let any = false;
    for (const [acct, x] of docs) {
      if (x.changed) { this.saveWatch(acct, x.d); any = true; }
      this.savePend(acct, x.pend);
      this.record(acct, 'spiel', synclog.diffWatch(x.before, x.d), x.conflicts);
    }
    return any;
  }

  // Beobachtung fuer Data.lua oder null
  watchForGame(acct = this.acctSel()) { return watching.forGame(this.watchDoc(acct)); }

  // ---------- Haendler (ab 0.25, Umbau Broker U11) ----------
  // Aus Peon_Broker.lua: je NPC gewinnt der neuere Besuch (t). Gespeichert in meta "vendors".
  vendorsFromGame(results) {
    const st = this.meta('vendors') || {};
    let changed = false;
    for (const r of results) {
      for (const [npc, v] of Object.entries(r.vendors || {})) {
        if (!v || typeof v !== 'object') continue;
        const old = st[npc];
        if (!old || (Number(v.t) || 0) > (Number(old.t) || 0)) { st[npc] = v; changed = true; }
      }
    }
    if (changed) this.meta('vendors', st);
    return changed;
  }

  // Ansicht: eine Zeile je Haendler und Gegenstand, mit dem guenstigsten Angebot im Markt
  vendorView(marketKey) {
    const st = this.meta('vendors') || {};
    const mid = this.marketId(marketKey);
    const list = mid == null ? { items: [] } : this.listOf(mid, marketKey);
    const byKey = new Map(list.items.map((x) => [String(x.key), x]));
    const rows = [];
    let offers = 0, oldest = null;
    for (const [npc, v] of Object.entries(st)) {
      if (v.t && (!oldest || v.t < oldest)) oldest = v.t;
      for (const [id, e] of Object.entries(v.items || {})) {
        offers += 1;
        const cur = byKey.get(String(id));
        const info = this.db.prepare('SELECT name, quality FROM items WHERE key = ?').get(String(id));
        const ah = cur && cur.min != null ? cur.min : null;
        const price = e && e.p != null ? Number(e.p) : null;
        rows.push({ npc, key: String(id), name: (cur && cur.name) || (info && info.name) || `Gegenstand ${id}`, quality: (cur && cur.quality) ?? (info && info.quality),
          price, costs: Array.isArray(e && e.c) ? e.c : Object.values((e && e.c) || {}), req: e && e.req, lim: e && e.lim,
          vendor: v.n || '?', zone: v.z || '', x: v.x ?? null, y: v.y ?? null, ah, profit: ah != null && price != null && ah * 0.95 > price });
      }
    }
    rows.sort((a, b) => String(a.name).localeCompare(String(b.name), 'de'));
    return { rows, vendors: Object.keys(st).length, offers, oldest };
  }

  // ---------- Einkaufslisten ----------
  // Je Konto in meta shop:<Kennung>, Konto null: der fruehere gemischte Stand (meta shop)
  shopDoc(acct = this.acctSel()) { return shopping.clean(this.meta(acct ? `shop:${acct}` : 'shop') || shopping.empty()); }
  saveShop(acct, d) { this.meta(acct ? `shop:${acct}` : 'shop', d); }

  shopForGame(acct = this.acctSel()) {
    const d = this.shopDoc(acct);
    if (!d.lists.length && !Object.keys(d.gone.lists).length && !Object.keys(d.gone.items).length) return null;
    return shopping.forGame(d);
  }

  // Was das Spiel in Peon_Broker.lua geschrieben hat einmischen, je Konto
  shopFromGame(results) {
    const docs = new Map();
    for (const r of results) {
      if (!r.shop) continue;
      const acct = this.acctOfResult(r);
      if (acct === undefined) continue;
      if (!docs.has(acct)) { const d = this.shopDoc(acct); docs.set(acct, { d, before: synclog.clone(d), changed: shopping.purge(d, this.now()), pend: this.pendOf(acct), conflicts: [] }); }
      const x = docs.get(acct);
      x.conflicts.push(...synclog.checkPending(x.pend, 'shop', r.shop, this.now()));   // ab 0.31.0
      if (shopping.merge(x.d, r.shop)) x.changed = true;
    }
    let any = false;
    for (const [acct, x] of docs) {
      if (x.changed) { this.saveShop(acct, x.d); any = true; }
      this.savePend(acct, x.pend);
      this.record(acct, 'spiel', synclog.diffShop(x.before, x.d), x.conflicts);
    }
    return any;
  }

  // Eingabe im Manager (gewaehltes Konto): speichern, ins Protokoll, als wartend merken und gleich fuer das Spiel bereitlegen.
  // as = andere Art im Protokoll (etwa "wiederhergestellt")
  shopEdit(fn, acct = this.acctSel(), as = null) {
    const d = this.shopDoc(acct);
    const before = synclog.clone(d);
    const r = fn(d, this.now());
    this.saveShop(acct, d);
    this.noteManager(acct, synclog.diffShop(before, d), as);
    this.writeBridge('einkaufsliste');
    return r;
  }

  newShopList(name) { return this.shopEdit((d, now) => shopping.newList(d, name, now).id); }
  deleteShopList(id) { return this.shopEdit((d, now) => shopping.deleteList(d, String(id), now)); }
  updateShopList(id, patch) { return this.shopEdit((d, now) => !!shopping.updateList(d, String(id), patch, now)); }

  addShopItem(id, key) {
    const n = this.db.prepare('SELECT name, quality FROM items WHERE key = ?').get(String(key));
    return this.shopEdit((d, now) => !!shopping.addItem(d, String(id), String(key), { name: n && n.name, quality: n && n.quality }, now));
  }

  removeShopItem(id, key) { return this.shopEdit((d, now) => shopping.removeItem(d, String(id), String(key), now)); }
  setShopItem(id, key, patch) { return this.shopEdit((d, now) => !!shopping.setItem(d, String(id), String(key), patch, now)); }
  // In welchen Listen steht ein Gegenstand? Fuer den Knopf im Gegenstandsfenster
  shopLists(key) {
    return this.shopDoc().lists.map((l) => ({ id: l.id, name: l.name, on: !!(key != null && l.items[String(key)]) }));
  }

  // Bestand aller Charaktere (Taschen und Bank) aus Peon_Ledger.lua, gelesen nur bei neuer Datei. Map itemID -> Stueck, null ohne Ledger
  // Ab 0.33.0 (A5) je Konto wie im Spiel: nur der Kontoordner des Kontos. Vor dem ersten Konto mit Kennung alle Ordner.
  ledgerStock(acct = this.acctSel()) {
    const base = path.join(this.settings.wowDir, 'WTF', 'Account');
    let accounts = [];
    if (acct) {
      const f = this.acctFoldersOf(acct);
      accounts = f.length ? [f[0][0]] : [];
    } else {
      try { accounts = fs.readdirSync(base); } catch { return null; }
    }
    const files = [];
    for (const a of accounts) {
      const f = path.join(base, a, 'SavedVariables', 'Peon_Ledger.lua');
      try { files.push({ f, mt: fs.statSync(f).mtimeMs }); } catch { /* kein Ledger */ }
    }
    if (!files.length) return null;
    const sig = JSON.stringify(files);
    if (this.stockCache && this.stockCache.sig === sig) return this.stockCache.value;
    const out = new Map();
    for (const { f } of files) {
      try {
        const realms = (parseLua(fs.readFileSync(f)).PeonLedgerDB || {}).realms || {};
        for (const r of Object.values(realms)) {
          for (const c of Object.values((r && r.chars) || {})) {
            for (const place of ['bags', 'bank']) {
              const items = c && c.places && c.places[place] && c.places[place].items;
              if (items) for (const [id, n] of Object.entries(items)) out.set(Number(id), (out.get(Number(id)) || 0) + (Number(n) || 0));
            }
          }
        }
      } catch { /* Datei kaputt: dann eben ohne */ }
    }
    this.stockCache = { sig, value: out };
    return out;
  }

  // Preisstufen des letzten Stands fuer wenige Gegenstaende: Map Schluessel -> [{ price, qty }]
  levelsOf(mid, keys) {
    const out = new Map();
    const last = this.db.prepare("SELECT rows FROM snapshots WHERE market_id = ? AND source = 'scan' AND rows IS NOT NULL ORDER BY t DESC LIMIT 1").get(mid);
    if (!last || !keys.size) return out;
    for (const r of parseRows(zlib.inflateSync(Buffer.from(last.rows)).toString('utf8'))) {
      const k = itemKey(r);
      if (!keys.has(k)) continue;
      const p = unitPrice(r);
      if (p == null) continue;
      if (!out.has(k)) out.set(k, []);
      out.get(k).push({ price: p, qty: r.qty * r.n });
    }
    return out;
  }

  // Zeile einer Einkaufsliste mit den Werten eines Markts (wie im Spiel, Broker F28 bis F30).
  // Hoechstpreis = eigene Vorgabe, sonst Vergleichspreis abzueglich des Rabatts der Liste.
  shopRow(key, it, list, cur, levels, stock) {
    const ref = cur ? (cur.avg7 ?? cur.median) : null;
    const rule = ref != null ? Math.floor(ref * (1 - (Number(list.pct) || 0) / 100)) : null;
    const limit = it.max != null ? it.max : rule;
    const lv = levels.get(key) || [];
    let hits = 0;
    if (limit != null) for (const l of lv) if (l.price <= limit) hits += l.qty;
    const item = cur ? cur.item : Number(String(key).split(':')[0]);
    return { key, item, name: (cur && cur.name) || it.name || null, quality: cur ? cur.quality : it.q ?? null, wish: it.wish ?? null, max: it.max ?? null, limit, rule,
      cheapest: cur && cur.inLast ? cur.min : null, median: cur && cur.inLast ? cur.median : null, qty: cur && cur.inLast ? cur.qty : 0, hits,
      stock: stock ? (stock.get(item) || 0) : null,
      need: it.wish != null && stock ? Math.max(0, it.wish - (stock.get(item) || 0)) : it.wish ?? null };   // ab 0.33.0: Fehlt wie im Spiel
  }

  // Ansicht Einkaufsliste fuer einen Markt
  shopView(marketKey) {
    const d = this.shopDoc();
    const mid = this.marketId(marketKey);
    const list = mid == null ? { items: [] } : this.listOf(mid, marketKey);
    const byKey = new Map(list.items.map((x) => [x.key, x]));
    const keys = new Set(d.lists.flatMap((l) => Object.keys(l.items)));
    const levels = mid == null ? new Map() : this.levelsOf(mid, keys);
    const stock = this.ledgerStock();
    const wait = this.waiting();   // ab 0.31.0: Zustand je Zeile
    const waits = (prefix) => wait.some((k) => k.startsWith(prefix));
    return { hasLedger: !!stock, running: !!(this.gameState && this.gameState.running), lists: d.lists.map((l) => ({ id: l.id, name: l.name, pct: l.pct, wait: waits(`l|${l.id}|`),
      items: Object.entries(l.items).map(([k, it]) => ({ ...this.shopRow(k, it, l, byKey.get(k), levels, stock), wait: waits(`i|${l.id}|${k}|`) }))
        .sort((a, b) => Number(b.hits > 0) - Number(a.hits > 0) || String(a.name || a.key).localeCompare(String(b.name || b.key), 'de')) })) };
  }

  // Fuer die Uebersicht: was ist gerade unter dem Hoechstpreis zu haben?
  shopBuyable(marketKey) {
    const seen = new Map();
    for (const l of this.shopView(marketKey).lists) {
      for (const r of l.items) {
        if (!(r.hits > 0) || (r.wish != null && r.stock != null && r.stock >= r.wish)) continue;
        const old = seen.get(r.key);
        if (!old || r.limit > old.limit) seen.set(r.key, { ...r, list: l.name });
      }
    }
    return [...seen.values()];
  }

  // Nach neuen Daten: Was liegt gerade unter dem Hoechstpreis? Gemeldet wird einmal und wieder, nachdem der Preis darueber lag.
  // Ab 0.29.0 ueber die Listen aller Konten
  shopCheck() {
    const lists = this.acctIds().flatMap((a) => this.shopDoc(a).lists);
    if (!lists.length) return [];
    const was = this.meta('shopHits') || {};
    const next = {}, out = [];
    for (const m of this.db.prepare('SELECT id, key FROM markets').all()) {
      const byKey = new Map(this.listOf(m.id, m.key).items.map((x) => [x.key, x]));
      for (const l of lists) {
        for (const [k, it] of Object.entries(l.items)) {
          const cur = byKey.get(k);
          if (!cur || !cur.inLast || cur.min == null) continue;
          const row = this.shopRow(k, it, l, cur, new Map(), null);
          if (row.limit == null || cur.min > row.limit) continue;
          const id = `${m.id}|${l.id}|${k}`;
          next[id] = 1;
          if (!was[id]) out.push({ market: m.key, label: marketLabel(m.key), key: k, name: row.name || k, min: cur.min, limit: row.limit, list: l.name });
        }
      }
    }
    this.meta('shopHits', next);
    return out;
  }

  // ---------- Abgleich nachvollziehen (ab 0.31.0, Angleichung A3, Konzept 3.3 bis 3.6) ----------
  // Wartende Eingaben je Konto in meta pend:<Kennung> (synclog.pendFrom), Protokoll in sync_log, Geloeschtes in sync_trash.
  pendOf(acct) { return this.meta(acct ? `pend:${acct}` : 'pend') || {}; }
  savePend(acct, p) { this.meta(acct ? `pend:${acct}` : 'pend', p); }

  // Schluessel (pkey) der Eingaben eines Kontos, die das Spiel seit dem letzten Laden noch nicht hat
  waiting(acct = this.acctSel()) {
    const since = this.meta('gameLoadAt') || 0;
    return Object.entries(this.pendOf(acct)).filter(([, p]) => p.t > since).map(([k]) => k);
  }

  // Eingabe im Manager: als wartend merken und ins Protokoll
  noteManager(acct, changes, as = null) {
    if (!changes.length) return;
    const pend = this.pendOf(acct);
    Object.assign(pend, synclog.pendFrom(changes));
    this.savePend(acct, pend);
    this.record(acct, 'manager', as ? changes.map((c) => (c.kind === 'neu' ? { ...c, kind: as } : c)) : changes);
  }

  // Aenderungen ins Protokoll, Geloeschtes in den Papierkorb. origin "spiel" oder "manager".
  // conflicts aus synclog.checkPending: Hat das Spiel gewonnen, ersetzt der Eintrag "beide geaendert" die normale Aenderung.
  record(acct, origin, changes, conflicts = []) {
    if (!changes.length && !conflicts.length) return;
    const now = this.now();
    const won = new Set(conflicts.filter((c) => c.wins === 'spiel').map((c) => c.pkey));
    const json = (v) => (v === undefined ? null : JSON.stringify(v));
    const nameOf = (key, name) => name || (key != null ? (this.db.prepare('SELECT name FROM items WHERE key = ?').get(String(key)) || {}).name || null : null);
    const ins = this.db.prepare(`INSERT INTO sync_log(t, acct, area, origin, kind, list_id, list_name, item_key, item_name, field, old, new, extra)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`);
    const trash = this.db.prepare(`INSERT INTO sync_trash(t, acct, area, what, origin, list_id, list_name, item_key, item_name, data)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`);
    tx(this.db, () => {
      for (const c of changes) {
        if (won.has(c.pkey)) continue;
        const name = nameOf(c.key, c.name);
        ins.run(now, acct, c.area, origin, c.kind, c.listId ?? null, c.listName ?? null, c.key ?? null, name, c.field, json(c.old ?? null), json(c.new ?? null), c.n != null ? JSON.stringify({ n: c.n }) : null);
        if (c.kind === 'gelöscht' && c.data) {
          const what = c.area === 'watch' ? 'watch' : c.key != null ? 'item' : 'list';
          trash.run(now, acct, c.area, what, origin, c.listId ?? null, c.listName ?? null, c.key ?? null, name, JSON.stringify(c.data));
        }
      }
      for (const c of conflicts) {
        const at = this.pkeyInfo(acct, c.pkey);
        ins.run(now, acct, at.area, 'beide', 'beide', at.listId, at.listName, at.key, nameOf(at.key, at.name), at.field, json(c.mv), json(c.gv), JSON.stringify({ wins: c.wins }));
      }
    });
  }

  // Liste, Gegenstand und Wert zu einem Schluessel (fuer das Protokoll)
  pkeyInfo(acct, pkey) {
    const parts = pkey.split('|');
    const field = parts[parts.length - 1];
    if (parts[0] === 'w') {
      const key = parts.slice(1, -1).join('|');
      const w = this.watchDoc(acct).items[key];
      return { area: 'watch', listId: null, listName: null, key, name: (w && w.name) || null, field };
    }
    const listId = parts[1];
    const l = this.shopDoc(acct).lists.find((x) => x.id === listId);
    const key = parts[0] === 'i' ? parts.slice(2, -1).join('|') : null;
    const it = l && key != null ? l.items[key] : null;
    return { area: 'shop', listId, listName: l ? l.name : null, key, name: (it && it.name) || null, field };
  }

  // Protokoll eines Kontos, neueste zuerst. area "shop" oder "watch", origin "spiel", "manager", "beide" oder leer
  syncLog({ area = null, origin = null, acct, limit = 300 } = {}) {
    const a = acct === undefined ? this.acctSel() : acct;
    const rows = this.db.prepare(`SELECT * FROM sync_log WHERE acct IS ? AND (? IS NULL OR area = ?) AND (? IS NULL OR origin = ?) ORDER BY t DESC, id DESC LIMIT ?`)
      .all(a, area, area, origin, origin, Math.max(1, Math.min(1000, Number(limit) || 300)));
    const parse = (v) => (v == null ? null : JSON.parse(v));
    return rows.map((r) => ({ id: r.id, t: r.t, area: r.area, origin: r.origin, kind: r.kind, listId: r.list_id, listName: r.list_name, key: r.item_key, name: r.item_name,
      field: r.field, old: parse(r.old), new: parse(r.new), extra: parse(r.extra) }));
  }

  // Geloeschtes eines Kontos, das sich noch wiederherstellen laesst, neueste zuerst
  syncTrash({ area = null, acct } = {}) {
    const a = acct === undefined ? this.acctSel() : acct;
    const rows = this.db.prepare(`SELECT id, t, area, what, origin, list_id, list_name, item_key, item_name, data FROM sync_trash
        WHERE acct IS ? AND restored IS NULL AND t >= ? AND (? IS NULL OR area = ?) ORDER BY t DESC, id DESC`)
      .all(a, this.now() - synclog.TRASH_DAYS * 86400, area, area);
    return rows.map((r) => {
      const d = JSON.parse(r.data);
      return { id: r.id, t: r.t, area: r.area, what: r.what, origin: r.origin, listId: r.list_id, listName: r.list_name, key: r.item_key, name: r.item_name,
        n: r.what === 'list' ? Object.keys(d.items || {}).length : null };
    });
  }

  // Geloeschtes wiederherstellen: neues Anlegen mit neuer Zeit, geht so auch ins Spiel. Rueckgabe { ok, error }
  restoreTrash(id) {
    const r = this.db.prepare('SELECT * FROM sync_trash WHERE id = ? AND restored IS NULL').get(Number(id));
    if (!r) return { ok: false, error: 'Der Eintrag ist nicht mehr da.' };
    const acct = r.acct || null;
    if (acct && !this.acctReg()[acct]) return { ok: false, error: 'Das Konto gibt es nicht mehr.' };
    const data = JSON.parse(r.data);
    let error = null;
    // Kopie ohne Zeiten und Merker, alle Werte mit der neuen Zeit u
    const fresh = (e, spec, u) => {
      const c = {};
      for (const [k, v] of Object.entries(e)) if (!['u', 't', 'm', 'hit', 'upHit', 'items'].includes(k)) c[k] = v;
      c.u = u; c.t = {}; c.m = 1;
      for (const x of spec) c.t[x.f] = u;
      return c;
    };
    if (r.area === 'watch') {
      this.watchEdit((d, now) => {
        if (d.items[r.item_key]) { error = 'Der Gegenstand wird schon wieder beobachtet.'; return false; }
        d.items[r.item_key] = fresh(data, watching.SPEC, shopping.nextU(now, d.gone[r.item_key]));
        delete d.gone[r.item_key];
        return true;
      }, acct, 'wiederhergestellt');
    } else {
      this.shopEdit((d, now) => {
        if (r.what === 'list') {
          if (d.lists.some((l) => l.id === r.list_id)) { error = 'Diese Liste gibt es schon wieder.'; return false; }
          const u = shopping.nextU(now, d.gone.lists[r.list_id]);
          const items = {};
          for (const [k, it] of Object.entries(data.items || {})) { items[k] = fresh(it, shopping.ITEM_SPEC, u); delete d.gone.items[`${r.list_id}|${k}`]; }
          d.lists.push({ ...fresh(data, shopping.LIST_SPEC, u), id: r.list_id, items });
          delete d.gone.lists[r.list_id];
          return true;
        }
        const l = d.lists.find((x) => x.id === r.list_id);
        if (!l) { error = 'Die Liste gibt es nicht mehr. Stelle zuerst die Liste wieder her.'; return false; }
        if (l.items[r.item_key]) { error = 'Der Gegenstand steht schon wieder auf der Liste.'; return false; }
        const gk = `${r.list_id}|${r.item_key}`;
        l.items[r.item_key] = fresh(data, shopping.ITEM_SPEC, shopping.nextU(now, d.gone.items[gk]));
        delete d.gone.items[gk];
        return true;
      }, acct, 'wiederhergestellt');
    }
    if (error) return { ok: false, error };
    this.db.prepare('UPDATE sync_trash SET restored = ? WHERE id = ?').run(this.now(), r.id);
    return { ok: true };
  }

  // ---------- Stand des Austauschs mit dem Spiel ----------
  // Der Hauptteil meldet regelmaessig, ob WoW laeuft. Ein Speichern von Peon_Bridge.lua bei laufendem WoW heisst Neuladen oder neuer Charakter,
  // danach hat das Spiel Data.lua gelesen. Ebenso beim Start von WoW.
  noteGame(running) {
    let mt = 0;
    for (const f of game.findFiles(this.settings.wowDir)) { try { mt = Math.max(mt, Math.floor(fs.statSync(f.file).mtimeMs / 1000)); } catch { /* weg */ } }
    const was = this.gameState;
    this.gameState = { running: !!running, mt };
    if (!was) return false;
    let load = null;
    if (running && !was.running) load = this.now();
    else if (running && mt > was.mt) load = mt;
    if (load) this.meta('gameLoadAt', load);
    return !!load || was.running !== !!running;
  }

  sync() {
    const since = this.meta('gameLoadAt') || 0;
    const ack = this.meta('ack');
    // ab 0.31.0: Eingaben, die das Spiel seit dem letzten Laden noch nicht hat (Zustand je Zeile)
    const inputs = this.acctIds().reduce((n, a) => n + Object.values(this.pendOf(a)).filter((p) => p.t > since).length, 0);
    return { inputs, running: !!(this.gameState && this.gameState.running), values: !!(ack && ack.t > since) };
  }

  // Genaue Werte, die der Manager noch nicht hat: Schluessel -> Link fuer das Spiel. Die Blizzard-API nennt je Angebot Gegenstand und Bonus,
  // daraus entsteht der Link, das Spiel liest den Tooltip im Hintergrund. Zuerst Favoriten und Einkaufslisten, dann Gegenstaende mit Zusatz.
  // Ausruestung ab Selten, Massenware und Einfaches nur, wenn es jemand gemerkt hat. Kennt das Spiel etwas nicht, wird es 7 Tage nicht erneut bestellt.
  tipWants() {
    const known = new Set();
    for (const r of this.db.prepare('SELECT key, lines, t FROM item_tip').iterate()) {
      if (r.lines !== '[]' || this.now() - r.t < TIP_RETRY) known.add(r.key);
    }
    const quality = new Map(this.db.prepare('SELECT key, quality FROM items').all().map((x) => [x.key, x.quality]));
    const first = new Set(this.acctIds().flatMap((a) => [...this.favorites(a), ...this.shopDoc(a).lists.flatMap((l) => Object.keys(l.items))]));
    const found = new Map();
    for (const m of this.db.prepare('SELECT id FROM markets').all()) {
      const last = this.db.prepare("SELECT rows FROM snapshots WHERE market_id = ? AND source = 'scan' AND rows IS NOT NULL ORDER BY t DESC LIMIT 1").get(m.id);
      if (!last) continue;
      for (const r of parseRows(zlib.inflateSync(Buffer.from(last.rows)).toString('utf8'))) {
        const k = itemKey(r);
        if (known.has(k) || found.has(k)) continue;
        if (r.name && !r.bonus) continue;   // Variante ohne Bonus-Nummer: daraus laesst sich kein Link bauen
        if (r.bonus || first.has(k) || (quality.get(k) ?? 0) >= 2) found.set(k, { rank: first.has(k) ? 0 : r.bonus ? 1 : 2, link: tipLink(r.item, r.bonus) });
      }
    }
    for (const k of first) {
      if (!known.has(k) && !found.has(k) && /^\d+$/.test(k)) found.set(k, { rank: 0, link: tipLink(k, '') });
    }
    const want = {};
    for (const [k, v] of [...found].sort((a, b) => a[1].rank - b[1].rank || (a[0] < b[0] ? -1 : 1)).slice(0, TIP_WANT_MAX)) want[k] = v.link;
    this.lastWant = want;
    this.lastWantTotal = found.size;
    return want;
  }

  tipStats() {
    return { known: this.db.prepare("SELECT COUNT(*) AS n FROM item_tip WHERE lines <> '[]'").get().n, open: this.lastWantTotal || 0 };
  }

  // Tooltip eines Gegenstands: genaue Werte aus dem Spiel, wenn vorhanden, dazu Haendlerpreis und Name von Blizzard
  async itemTip(key, client) {
    const k = String(key);
    const info = await this.info.get(parseInt(k, 10), client);
    const row = this.db.prepare("SELECT lines FROM item_tip WHERE key = ? AND lines <> '[]'").get(k);
    if (!row) return info;
    const base = (info && info.tip) || {};
    return { state: 'ok', tip: { name: base.name || null, quality: base.quality ?? null, sell: base.sell ?? null, source: 'game', exact: true, lines: JSON.parse(row.lines) } };
  }

  // Groesste Bewegungen gegenueber dem ueblichen Preis, gerechnet einmal je Stand. In den ersten Tagen gibt es den noch nicht,
  // dann gegen einen Scan etwa einen Tag vorher (sonst den vorigen).
  moves(marketId, last) {
    if (this.derivedOnly) {   // ab 0.44.0 aus der letzten Rechnung, die Bereiche rechnet nur der Rechen-Prozess
      const c = this.calcGet(marketId, 'moves');
      if (c && c.value) return c.value.value;
    }
    const key = `${marketId}:${last.id}`;
    if (!this.movesCache || this.movesCache.key !== key) this.movesCache = { key, value: this.computeMoves(marketId, last) };
    return this.movesCache.value;
  }

  computeMoves(marketId, last) {
    const db = this.db;
    const bands = this.bands(marketId).items;
    if (bands.size >= MOVES_MIN_BANDS) {
      const rows = [];
      for (const r of db.prepare(`SELECT a.item_key AS key, a.median AS now, a.qty AS qty, i.name AS name, i.quality AS quality, i.item_id AS item
          FROM item_snap a LEFT JOIN items i ON i.key = a.item_key WHERE a.sid = (SELECT sid FROM snapshots WHERE id = ?) AND a.median >= 100 AND a.qty >= 3`).iterate(last.id)) {
        const b = bands.get(r.key);
        if (!b || !(b.lang > 0) || b.schw > 0.5) continue;   // zu unruhig: kein verlaesslicher Vergleich
        rows.push({ ...r, before: b.lang, pct: r.now / b.lang - 1 });
      }
      return { mode: 'band', base: last.t, up: rows.filter((r) => r.pct > 0).sort((x, y) => y.pct - x.pct).slice(0, 6),
        down: rows.filter((r) => r.pct < 0).sort((x, y) => x.pct - y.pct).slice(0, 6) };
    }
    let base = db.prepare("SELECT id, t FROM snapshots WHERE market_id = ? AND source = 'scan' AND t <= ? ORDER BY t DESC LIMIT 1").get(marketId, last.t - 20 * 3600);
    if (!base) base = db.prepare("SELECT id, t FROM snapshots WHERE market_id = ? AND source = 'scan' AND t < ? ORDER BY t DESC LIMIT 1").get(marketId, last.t);
    if (!base) return { mode: 'scan', base: null, up: [], down: [] };
    const rows = db.prepare(`SELECT k.key AS key, a.median AS now, b.median AS before, a.qty AS qty, i.name AS name, i.quality AS quality, i.item_id AS item
        FROM item_snap_n a JOIN item_snap_n b ON b.sid = (SELECT sid FROM snapshots WHERE id = ?) AND b.kid = a.kid
        JOIN item_ids k ON k.id = a.kid LEFT JOIN items i ON i.key = k.key
        WHERE a.sid = (SELECT sid FROM snapshots WHERE id = ?) AND a.median >= 100 AND b.median >= 100 AND a.qty >= 3 AND b.qty >= 3`).all(base.id, last.id);
    for (const r of rows) r.pct = (r.now - r.before) / r.before;
    const up = rows.filter((r) => r.pct > 0).sort((x, y) => y.pct - x.pct).slice(0, 6);
    const down = rows.filter((r) => r.pct < 0).sort((x, y) => x.pct - y.pct).slice(0, 6);
    return { mode: 'scan', base: base.t, up, down };
  }

  // Wert eines Felds, auch verschachtelt ("api.busy"). Gleich wie beim Arbeitsprozess (broker-remote.js), dort als Nachricht.
  get(name) {
    return String(name).split('.').reduce((o, k) => (o == null ? undefined : o[k]), this);
  }

  // Sicherung der offenen Datenbank (ab Manager 0.23.0 auch aus dem Arbeitsprozess)
  async backupTo(file) {
    const sqlite = require('node:sqlite');
    if (typeof sqlite.backup === 'function') await sqlite.backup(this.db, file);
    else this.db.prepare('VACUUM INTO ?').run(file);
    return true;
  }

  close() { this.closed = true; try { this.db.close(); } catch { /* schon zu */ } }
}

chanceClient.install(BrokerClient.prototype);
compareClient.install(BrokerClient.prototype);   // ab 0.50.0: Marktvergleich mit dem neutralen Haus (compare-client.js)   // ab 0.35.0: Chancen und Prognosen (chance-client.js)

module.exports = { BrokerClient };
