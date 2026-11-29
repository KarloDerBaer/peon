'use strict';
// Peon Manager - Rueckgabe ans Spiel: AddOns\Peon_Bridge\Data.lua (PeonBridgeData, Format 2).
// channels = Kanaele, die die Bridge nutzen darf (Peon_GitHub_Design.md 4.2, 4.3). Ohne Eintrag zeichnet sie nichts auf.
// ack = abgeholte Momentaufnahmen (die Bridge loescht sie beim naechsten Start aus der Warteschlange),
// markets = Preisbereiche und Absatz fuer Broker (Kanal broker),
// errorsClearBefore, feedbackClearBefore = das Spiel loescht bis zu diesem Zeitpunkt, was der Manager schon hat (reports.js),
// aliases = andere interne Namen eines Markts,
// accts = Einkaufslisten und Beobachtung je WoW-Konto: { [Kennung]: { shop, watch } } (ab Manager 0.29.0, vorher shop und watch oben fuer alle Konten),
// tipWant = Gegenstaende, deren genaue Werte der Manager noch nicht kennt: Schluessel -> Link (broker-client.js tipWants).
// Geschrieben wird in eine neue Datei, die dann die alte ersetzt, damit das Spiel nie eine halbe Datei laedt.

const fs = require('node:fs');
const path = require('node:path');
const { toLua, parseLua, luaKey } = require('./lua');

const FMT = 2;
const ADDON = 'Peon_Bridge';

// Ab 0.59.0: Lua 5.1 erlaubt je Funktion hoechstens 262143 verschiedene Werte (Texte, Zahlen). Eine Datei ist eine
// Funktion, mit vielen Maerkten wurde das zu viel ("constant table overflow", das Spiel lud Data.lua gar nicht).
// Grosse Tabellen (mehr als LIFT Eintraege) stehen darum leer in PeonBridgeData und werden danach in Teilen von
// hoechstens PART Eintraegen gefuellt, jeder Teil in einer eigenen Funktion. Die Teile brauchen keine globalen
// Funktionen (auch nicht pairs). parseLua (lua.js) liest diese Form auch.
const LIFT = 1000;
const PART = 20000;

// Kopie von v, in der grosse Tabellen leer sind. Sie landen mit ihrem Pfad in parts.
function lift(v, pathKeys, parts) {
  if (v === null || typeof v !== 'object' || Array.isArray(v)) return v;
  const keys = Object.keys(v);
  if (pathKeys.length && keys.length > LIFT) { parts.push({ path: pathKeys, obj: v }); return {}; }
  const out = {};
  for (const k of keys) out[k] = lift(v[k], [...pathKeys, k], parts);
  return out;
}

function addonDir(wowDir) {
  return path.join(wowDir, 'Interface', 'AddOns', ADDON);
}

function writeData(wowDir, { ack = [], markets = {}, channels = { broker: true }, version = '0.0.0', now = Math.floor(Date.now() / 1000), errorsClearBefore = 0, feedbackClearBefore = 0, aliases = null, accts = null, tipWant = null } = {}) {
  const dir = addonDir(wowDir);
  if (!fs.existsSync(path.join(dir, ADDON + '.toc'))) {
    throw new Error(`${ADDON} nicht gefunden: ${dir}`);
  }
  const ackObj = {};
  for (const id of ack) ackObj[String(id)] = true;
  const ch = {};
  for (const [k, v] of Object.entries(channels || {})) if (v) ch[k] = true;
  const data = { fmt: FMT, t: now, manager: version, channels: ch, ack: ackObj, markets };
  if (errorsClearBefore) data.errorsClearBefore = errorsClearBefore;
  if (feedbackClearBefore) data.feedbackClearBefore = feedbackClearBefore;
  if (aliases && Object.keys(aliases).length) data.aliases = aliases;
  if (accts) data.accts = accts;   // ab 0.29.0 je Konto (Peon_Manager_Angleichung.md 3.1)
  if (tipWant && Object.keys(tipWant).length) data.tipWant = tipWant;
  const parts = [];
  const main = lift(data, [], parts);
  let text = '-- Peon_Bridge - Data.lua\n'
    + '-- Geschrieben vom Peon Manager. Nicht von Hand aendern, nie mit ausliefern.\n'
    + 'PeonBridgeData = ' + toLua(main) + '\n';
  for (const p of parts) {
    const keys = Object.keys(p.obj);
    const at = 'PeonBridgeData' + p.path.map(luaKey).join('');
    for (let a = 0; a < keys.length; a += PART) {
      text += `do local t = ${at}; (function()\n`
        + keys.slice(a, a + PART).map((k) => `  t${luaKey(k)} = ${toLua(p.obj[k], '  ')}\n`).join('')
        + 'end)() end\n';
    }
  }
  const file = path.join(dir, 'Data.lua');
  const tmp = file + '.neu';
  fs.writeFileSync(tmp, text, 'utf8');
  fs.renameSync(tmp, file);
  return { file, bytes: Buffer.byteLength(text), ack: ack.length };
}

// Steht in der Datei auf der Platte das Format, die Kanaele und die Marken der Rueckmeldungen, die der Manager erwartet?
// Sie kann sich aendern, ohne dass der Manager es merkt: neu installierte Bridge, geloeschte Datei, anderes Programm.
function dataMatches(wowDir, channels = {}, { errorsClearBefore = 0, feedbackClearBefore = 0 } = {}) {
  try {
    const d = parseLua(fs.readFileSync(path.join(addonDir(wowDir), 'Data.lua'))).PeonBridgeData;
    if (!d || d.fmt !== FMT) return false;
    if ((d.errorsClearBefore || 0) !== errorsClearBefore || (d.feedbackClearBefore || 0) !== feedbackClearBefore) return false;
    const have = Object.keys(d.channels || {}).filter((k) => d.channels[k] === true).sort();
    const want = Object.keys(channels).filter((k) => channels[k]).sort();
    return have.join() === want.join();
  } catch { return false; }
}

module.exports = { writeData, dataMatches, addonDir, FMT, ADDON };
