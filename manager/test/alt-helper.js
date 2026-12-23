'use strict';
// Hilfe fuer Tests: Datei mit dem Aufbau bis Manager 0.65 (Schema 16), wie sie die Umstellung auf Schema 17 vorfindet
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');
const { upgradeTo16 } = require('../src/core/db');
function open16(dir, now = Math.floor(Date.now() / 1000)) {
  const db = new DatabaseSync(path.join(dir, 'broker-client.db'));
  db.exec('PRAGMA auto_vacuum = INCREMENTAL; PRAGMA journal_mode = WAL;');
  upgradeTo16(db, now);
  return db;
}
module.exports = { open16 };
