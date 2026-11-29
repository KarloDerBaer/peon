'use strict';
// Data.lua in Teilen (ab 0.59.0): Lua 5.1 erlaubt je Funktion hoechstens 262143 verschiedene Werte.
// Viele Maerkte lagen darueber, das Spiel meldete "constant table overflow" und lud Data.lua nicht.
const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { writeData } = require('../src/core/datalua');
const { parseLua } = require('../src/core/lua');

function wowDir() {
  const w = fs.mkdtempSync(path.join(os.tmpdir(), 'peon-teile-'));
  const ad = path.join(w, 'Interface', 'AddOns', 'Peon_Bridge');
  fs.mkdirSync(ad, { recursive: true });
  fs.writeFileSync(path.join(ad, 'Peon_Bridge.toc'), '## Interface: 11500\n');
  return w;
}

function lua51() {
  const exe = path.join(__dirname, '..', '..', 'tools', process.platform === 'win32' ? 'lua5.1.exe' : 'lua5.1-linux');
  if (!fs.existsSync(exe)) return null;
  try { fs.chmodSync(exe, 0o755); } catch { /* nur lesbar: dann eben ohne */ }
  return exe;
}

test('grosse Maerkte: Data.lua in Teilen, Lua 5.1 laedt sie, parseLua liest alles zurueck', () => {
  const w = wowDir();
  const items = {};
  for (let id = 1; id <= 150000; id++) items[id] = `${id}:${id * 7}:${id * 3}:14:e`;
  const markets = {
    'Welt / Alliance': { t: 5, day: 20786, items },
    'Welt / Horde': { t: 6, day: 20786, items: { ...items } },
    'Klein / Neutral': { t: 7, day: 20786, items: { 25: '1:2:3:4:e' } },
  };
  const r = writeData(w, { ack: ['a-1'], markets, version: '0.59.0', now: 42, aliases: { 'x': 'Welt / Horde' } });
  const text = fs.readFileSync(r.file, 'utf8');
  assert.ok(text.includes('\ndo local t = PeonBridgeData["markets"]["Welt / Alliance"]["items"]; (function()\n  t[1] = "1:7:3:14:e"\n'), 'grosse Tabellen stehen in Teilen');
  assert.ok(!/pairs|next/.test(text.slice(text.indexOf('\ndo local'))), 'Teile brauchen keine globalen Funktionen');
  assert.ok(!text.includes('PeonBridgeData["markets"]["Klein / Neutral"]["items"]'), 'kleine Tabellen bleiben im Ganzen');

  const d = parseLua(fs.readFileSync(r.file)).PeonBridgeData;
  assert.deepEqual(d.markets, JSON.parse(JSON.stringify(markets)));
  assert.equal(d.t, 42);
  assert.deepEqual(d.aliases, { x: 'Welt / Horde' });

  const exe = lua51();
  if (exe) {
    const probe = path.join(w, 'probe.lua');
    // wie test_bridge.lua: in einer leeren Umgebung laden, ohne pairs und andere globale Funktionen
    fs.writeFileSync(probe, 'local f = assert(io.open(arg[1])) local txt = f:read("*a") f:close() '
      + 'local env = {} local fn = assert(loadstring(txt)) setfenv(fn, env) fn() local D = env.PeonBridgeData '
      + 'local n = 0 for _, m in pairs(D.markets) do for _ in pairs(m.items) do n = n + 1 end end '
      + 'print(n, D.markets["Welt / Horde"].items[149999], D.ack["a-1"])\n');
    const out = execFileSync(exe, [probe, r.file], { encoding: 'utf8' }).trim();
    assert.equal(out, '300001\t149999:1049993:449997:14:e\ttrue');
  }
  fs.rmSync(w, { recursive: true, force: true });
});

test('nur Maerkte aus dem Spiel kommen in Data.lua, die Fraktion nur aus der Blizzard-API nicht', () => {
  const { Service } = require('../src/core/service');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'peon-teile-db-'));
  const w = wowDir();
  const svc = new Service({ enable: ['broker-client'], dbDir: dir, version: '0.59.0', now: () => 1794000000 });
  svc.saveSettings({ wowDir: w });
  const b = svc.broker;
  const mk = (key) => b.db.prepare('INSERT INTO markets(key, realm, faction) VALUES (?, ?, ?)').run(key, 'R', key.split(' / ')[1]).lastInsertRowid;
  const snap = (id, m, source, art) => b.db.prepare('INSERT INTO snapshots(id, market_id, source, art, t) VALUES (?, ?, ?, ?, 1)').run(id, m, source, art);
  const a = mk('R / Alliance'), h = mk('R / Horde'), n = mk('R / Neutral');
  snap('a1', a, 'scan', 'api'); snap('a2', a, 'scan', 'moment');
  snap('h1', h, 'scan', 'api');
  snap('n1', n, 'live', 'moment');
  const v = { t: 1, day: 1, items: { 5: '1:2:3:4:e' }, sales: {} };
  b.lastLua = { 'R / Alliance': v, 'R / Horde': v, 'R / Neutral': v };
  assert.ok(b.writeBridge());
  const d = parseLua(fs.readFileSync(path.join(w, 'Interface', 'AddOns', 'Peon_Bridge', 'Data.lua'))).PeonBridgeData;
  assert.deepEqual(Object.keys(d.markets).sort(), ['R / Alliance', 'R / Neutral']);
  // gemerkt: auch ohne die alten Scans bleibt der Markt dabei
  b.db.prepare("DELETE FROM snapshots WHERE id IN ('a2', 'n1')").run();
  assert.deepEqual([...b.gameMarketKeys()].sort(), ['R / Alliance', 'R / Neutral']);
  // spielt man spaeter die Horde und scannt dort, kommt sie dazu
  snap('h2', h, 'scan', 'moment');
  assert.deepEqual([...b.gameMarketKeys()].sort(), ['R / Alliance', 'R / Horde', 'R / Neutral']);
  svc.close();
  fs.rmSync(w, { recursive: true, force: true });
});
