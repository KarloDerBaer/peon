'use strict';
// Peon Manager - Chancen (Konzept Peon_Manager_Chancen.md, Abschnitt 4 und 6, ab Manager 0.35.0).
// Eine Liste fuer alle Arten:
//   s  Spekulation schnell (4.2): unter dem belegten Verkaufspreis kaufen, zum belegten Preis wieder einstellen
//   l  Spekulation langfristig (4.3): kaufen, weil eine Prognose einen Anstieg erwartet
//   b  Aufkauf-Kandidat (4.4): wie Broker Buyout.lua, Regeln aus Brokers Einstellungen
//   m  Muster (ab 0.38.0, Peon_Chancen_Reiter_Muster.md 5): zur guenstigen Tageszeit oder am guenstigen Wochentag kaufen,
//      zur teuren verkaufen (pattern.js)
// Haendler (4.5) gibt es ab 0.38.0 nur noch im Radar von Broker, die Angebote sind meist nach Minuten weg (KarloDerBaer 15.11.2026).
// Jede Chance traegt ihre Pruefliste (checks): Bedingung, echter Wert, Grenze, erfuellt, knapp. Daraus entstehen der
// Satz fuer die Liste und fuer jeden anderen Gegenstand die Antwort auf „Warum nicht?“ (6.2).
// Wiederverkauf (F50) ist mit Manager 0.35.0 abgeloest (KarloDerBaer 13.11.2026).

const { buyout, low, high, UNSURE } = require('./chances');
const pattern = require('./pattern');
const MARGIN = 0.10;   // ab 0.37.0: nach der Gebuehr mindestens so viel Abstand zwischen Kaufen bis und Zielpreis

const CUT = 0.05;
const EG_24 = 12;   // Einstellgebuehr fuer 24 Std. = 12 x die Gebuehr fuer 2 Std. (Broker D.Deposit)
const KINDS = { s: 'Spekulation schnell', l: 'Spekulation langfristig', b: 'Aufkauf', m: 'Muster' };
const NEAR = 0.1;   // innerhalb 10 % der Grenze: knapp (gelb)

// Startwerte (Abschnitt 4, KarloDerBaer 13.11.2026: wie im Konzept). Je Art hoechstens 5 Regler.
const DEFAULTS = {
  // ab 0.65.0 (Bericht 43, KarloDerBaer 23.12.2026): maxDays 1 statt 3. Von 2.660 geprueften Vorschlaegen gingen bis 1 Tag 74 %
  // auf, mit 1 bis 2 Tagen 42 %, mit 2 bis 3 Tagen 12 %.
  s: { gap: 0.30, nProof: 5, maxDays: 1, minGain: 20000, minDays: 7, share: 0.25 },   // ab 0.37.0: minDays fest, share als Regler, ab 0.60.0 Mindestgewinn 2 Gold
  l: { rise: 0.25, maxDays: 14 },
  b: { minGain: 20000 },   // ab 0.60.0 (Obsidian KarloDerBaer 01.12.2026): Mindestgewinn des Aufkaufs im Manager, vorher aus Broker (dealMinMarket)
  f: { signals: { scarce: true, glut: true, level: true, fest: true, week: true }, minSure: 'low' },
};
const SLIDERS = {
  s: [
    { key: 'gap', label: 'So viel günstiger als verkauft', unit: '%', min: 0.05, max: 0.8, step: 0.05 },
    { key: 'nProof', label: 'Mindestens so viele Verkäufe gesehen', unit: 'Stück', min: 1, max: 30, step: 1 },
    { key: 'maxDays', label: 'Höchstens so lange bis zum Verkauf', unit: 'Tage', min: 0.5, max: 14, step: 0.5 },
    { key: 'minGain', label: 'Mindestgewinn', unit: 'gold', min: 0, max: 1000000, step: 1000 },
    { key: 'share', label: 'Höchstens so viel deines Golds je Chance', unit: '%', min: 0.05, max: 1, step: 0.05 },
  ],
  l: [
    { key: 'rise', label: 'Erwarteter Anstieg nach Gebühr mindestens', unit: '%', min: 0.05, max: 1, step: 0.05 },
    { key: 'maxDays', label: 'Zeitraum der Prognose höchstens', unit: 'Tage', min: 1, max: 30, step: 1 },
  ],
  b: [
    { key: 'minGain', label: 'Mindestgewinn', unit: 'gold', min: 0, max: 10000000, step: 1000 },
  ],
};
// Alte Vorgaben einmal auf die neuen heben: Stand 2 (0.60.0) Mindestgewinn 1 Gold, Stand 3 (0.65.0) Verkaufsdauer 3 Tage
const RULES_VER = 3;
const OLD_DEFAULTS = [{ ver: 2, key: 'minGain', value: 10000 }, { ver: 3, key: 'maxDays', value: 3 }];

function rulesOf(saved) {
  const out = JSON.parse(JSON.stringify(DEFAULTS));
  const ver = (saved && saved.ver) || 1;
  for (const k of ['s', 'l', 'b']) {
    for (const sl of SLIDERS[k]) {
      const v = saved && saved[k] && saved[k][sl.key];
      if (k === 's' && OLD_DEFAULTS.some((o) => ver < o.ver && o.key === sl.key && o.value === v)) continue;   // alte Vorgabe: neue nehmen
      if (typeof v === 'number' && Number.isFinite(v)) out[k][sl.key] = Math.max(sl.min, Math.min(sl.max, v));
    }
  }
  out.ver = RULES_VER;
  if (saved && saved.f) {
    for (const id of Object.keys(out.f.signals)) {
      const v = saved.f.signals && saved.f.signals[id];
      if (v === false || v === true || v === 'force') out.f.signals[id] = v;
    }
    if (['low', 'mid', 'high'].includes(saved.f.minSure)) out.f.minSure = saved.f.minSure;
  }
  return out;
}

// Gold als Text wie im Spiel: 12g 50s, 30s 5c, 8c
function gold(c) {
  if (c == null || !Number.isFinite(c)) return '–';
  const neg = c < 0;
  const v = Math.round(Math.abs(c));
  const g = Math.floor(v / 10000), s = Math.floor((v % 10000) / 100), k = v % 100;
  const parts = [];
  if (g) parts.push(`${g.toLocaleString('de-DE')}g`);
  if (s) parts.push(`${s}s`);
  if (k && !g) parts.push(`${k}c`);
  return (neg ? '-' : '') + (parts.join(' ') || '0c');
}
const pctText = (x) => `${Math.round(x * 100)} %`;
const dec = (x) => (Math.round(x * 10) / 10).toLocaleString('de-DE');
function daysText(d) {
  if (d == null) return 'unbekannt';
  if (d < 1) return `etwa ${Math.max(1, Math.round(d * 24))} Std.`;
  return `etwa ${dec(d)} ${d < 1.05 ? 'Tag' : 'Tage'}`;
}
function hoursText(h) {
  if (h == null) return 'unbekannt';
  if (h < 1) return 'unter 1 Std.';
  return `etwa ${Math.round(h)} Std.`;
}

// Einstellgebuehr fuer 24 Std. (F18 wie Broker: 5 % des Haendlerwerts, abgerundet, mal 12)
const deposit = (hp, qty) => (hp > 0 ? Math.floor(hp * qty * 5 / 100) * EG_24 : 0);

// Pruefzeile. dirUp: Wert muss mindestens limit sein (sonst hoechstens)
function check(id, label, value, limit, ok, text, opts = {}) {
  let near = false;
  if (ok && typeof value === 'number' && typeof limit === 'number' && limit !== 0) near = Math.abs(value - limit) <= Math.abs(limit) * NEAR;
  return { id, label, value, limit, ok: !!ok, near, text, fixed: !!opts.fixed, user: !!opts.user, say: opts.say || null, weight: opts.weight || 0 };
}

// F59 Erwarteter Gewinn: Zielpreis x 0,95 x Menge - Einsatz - Einstellgebuehren fuer jedes weitere Einstellen nach 24 Std.
function profit(target, qty, cost, days, hp) {
  if (!(target > 0) || !(qty > 0)) return null;
  const relists = days != null ? Math.max(0, Math.ceil(days) - 1) : 0;
  const fees = deposit(hp, qty) * relists;
  return { gain: Math.floor(target * (1 - CUT) * qty - cost - fees), fees, relists };
}

// ab 0.37.0: Preisverlauf aus den Tageswerten, mit dem, was da ist (ab 2 Tagen). Ein fallender Preis schliesst
// Spekulation schnell aus (KarloDerBaer 14.11.2026). Der Preis faellt, wenn
//   heute 10 % oder mehr unter dem Median der 3 Tage davor liegt, oder
//   die letzten 3 Tage 15 % oder mehr unter den Tagen 7 bis 14 davor liegen, oder
//   er an 3 Tagen gefallen ist, ohne dazwischen zu steigen, zusammen um 10 % oder mehr.
// Rueckgabe { change, text } (change: -0,2 = 20 % gefallen), null ohne genug Tage oder wenn er nicht faellt.
const FALL_DAY = 0.10, FALL_WEEK = 0.15, FALL_RUN = 0.10;
const med = (xs) => { const v = [...xs].sort((a, b) => a - b); const m = v.length >> 1; return v.length % 2 ? v[m] : (v[m - 1] + v[m]) / 2; };
function trendOf(c, key) {
  const d = c.days && c.days.get(key);
  if (!d || c.today == null) return null;
  const by = new Map();
  for (const [day, x] of d) if (x && x.value > 0 && c.today - day >= 0 && c.today - day <= 14) by.set(c.today - day, x.value);
  if (by.size < 2) return null;
  const at = (lo, hi) => [...by].filter(([age]) => age >= lo && age <= hi).map(([, v]) => v);
  const now = by.has(0) ? by.get(0) : by.get(1);
  const before = by.has(0) ? at(1, 3) : at(2, 4);
  if (now != null && before.length) {
    const ch = now / med(before) - 1;
    if (ch <= -FALL_DAY) return { change: ch, text: `Der Preis fällt: heute ${pctText(-ch)} unter den Tagen davor` };
  }
  const recent = at(0, 2), older = at(7, 14);
  if (recent.length >= 2 && older.length >= 3) {
    const ch = med(recent) / med(older) - 1;
    if (ch <= -FALL_WEEK) return { change: ch, text: `Der Preis fällt: die letzten 3 Tage ${pctText(-ch)} unter den Tagen eine Woche davor` };
  }
  const ages = [...by.keys()].sort((x, y) => y - x);   // aelteste zuerst
  let run = 0, from = null;
  for (let i = 1; i < ages.length; i++) {
    const v = by.get(ages[i]), w = by.get(ages[i - 1]);
    if (v < w) { if (!run) from = w; run++; } else if (v > w) { run = 0; from = null; }   // gleich bleiben unterbricht nicht
  }
  if (run >= 3 && from) {
    const ch = by.get(ages[ages.length - 1]) / from - 1;
    if (ch <= -FALL_RUN) return { change: ch, text: `Der Preis fällt seit ${run} Tagen, zusammen ${pctText(-ch)}` };
  }
  return null;
}

// ab 0.65.0 (Bericht 43): mittlerer Preis der letzten 7 Tage (Median der Tageswerte). Kaufen bis darf hoechstens WEEK_MAX
// davon sein. Liegt der belegte Verkaufspreis ueber dem, was zuletzt verlangt wurde, ist er meist veraltet: Vorschlaege
// mit Kaufen bis bei 70 bis 90 % gingen nur zu 49 % auf, darunter zu etwa 70 %.
const WEEK_MAX = 0.70;
function weekPrice(c, key) {
  const d = c.days && c.days.get(key);
  if (!d || c.today == null) return null;
  const v = [];
  for (const [day, x] of d) if (x && x.value > 0 && c.today - day >= 0 && c.today - day < 7) v.push(x.value);
  return v.length ? med(v) : null;
}

// Tage mit Preisverlauf in den letzten 14 Tagen (ab 0.37.0)
function daysOf(c, key) {
  const d = c.days && c.days.get(key);
  if (!d || c.today == null) return 0;
  let n = 0;
  for (const [day, x] of d) if (x && x.value > 0 && c.today - day >= 0 && c.today - day <= 14) n++;
  return n;
}

// ab 0.37.0: Angebote bis zum Budget kaufen, guenstigste zuerst, Massenware auch teilweise. Rueckgabe { buy, qty, cost }
function takeBudget(list, budget) {
  const buy = [];
  let qty = 0, cost = 0;
  for (const o of list) {
    let q = o.q;
    if (budget != null && cost + o.q * o.p > budget) q = Math.floor((budget - cost) / o.p);
    if (q <= 0) break;
    buy.push(q === o.q ? o : { ...o, q });
    qty += q; cost += q * o.p;
    if (q < o.q) break;
  }
  return { buy, qty, cost };
}

// Spekulation schnell (4.2) fuer einen Gegenstand. Liefert immer eine Bewertung mit Pruefliste, ok = Vorschlag.
function evalFast(c, key) {
  const R = c.rules.s;
  const ov = c.over(key);
  const offers = c.offers.get(key) || [];
  const pr = c.proof.get(key);
  const st = c.stats.get(key);
  const b = c.bands.get(key);
  const sh = c.shifts && c.shifts.get(key);
  const hp = c.vendor(key) || (c.vendorApi ? c.vendorApi(key) : null);   // nur fuer die Einstellgebuehr
  const n = pr ? pr.n : 0;
  const proven = pr && n >= R.nProof ? pr.median : null;
  // ab 0.36.0: Der belegte Verkaufspreis zaehlt hoechstens bis zum oberen Rand des ueblichen Bereichs. Belegte Verkaeufe
  // weit darueber sind oft zurueckgezogene Angebote, der Zielpreis lag dann weit ueber dem, was sonst bezahlt wird.
  const top = b ? Math.floor(high(b)) : null;
  const capped = ov.target == null && proven != null && top != null && top > 0 && proven > top;
  const ref = ov.target != null ? ov.target : capped ? top : proven;
  // ab 0.37.0: Zielpreis und Kaufen bis passen zueinander. Der Zielpreis liegt knapp unter dem naechsten fremden Angebot,
  // Kaufen bis hoechstens so, dass nach 5 % Gebuehr noch MARGIN Abstand bleibt. Sinkt dadurch die Grenze, kann das naechste
  // Angebot ein anderes sein, darum bis es sich nicht mehr aendert. Dazu hoechstens so viel Einsatz wie dein Budget.
  let limit = ov.limit != null ? ov.limit : ref != null ? Math.floor(ref * (1 - R.gap)) : null;
  let target = null, next = null;
  for (let i = 0; i < 6 && limit != null && ref != null; i++) {
    next = offers.find((o) => o.p > limit) || null;
    target = Math.max(1, Math.min(ref, next ? next.p - 1 : ref));
    const fit = Math.floor(target * (1 - CUT) * (1 - MARGIN));
    if (ov.limit != null || fit >= limit) break;
    limit = fit;
  }
  if (target == null && ref != null) target = ref;
  const budget = c.gold != null ? Math.floor(c.gold * R.share) : null;
  const under = limit != null ? offers.filter((o) => o.p <= limit) : [];
  const { buy, qty, cost } = takeBudget(under, budget);
  const ahead = target != null ? offers.filter((o) => o.p > (limit ?? 0) && o.p <= target).reduce((a, o) => a + o.q, 0) : 0;
  const pd = st && st.perDay > 0 ? st.perDay : null;
  const days = pd && qty > 0 ? (ahead + qty) / pd : pd && target != null ? (ahead + 1) / pd : null;
  const pf = profit(target, qty, cost, days, hp);
  const gain = pf ? pf.gain : null;
  // ab 0.37.0: Moeglicher Verlust, wenn du schnell verkaufen musst: zum unteren Rand des ueblichen Bereichs oder knapp unter
  // dem naechsten fremden Angebot, je nachdem, was niedriger ist (dort geht es ziemlich sicher weg)
  const sure = [b ? Math.floor(low(b)) : null, next ? next.p - 1 : null].filter((x) => x != null && x > 0);
  const surePrice = sure.length ? Math.min(...sure) : null;
  const loss = surePrice != null && qty > 0 ? Math.max(0, Math.floor(cost - surePrice * (1 - CUT) * qty)) : null;
  const histDays = daysOf(c, key);
  const unsure = !b || b.schw > UNSURE;
  const cheapest = offers.length ? offers[0].p : null;
  // Gewinn, wenn man nur das guenstigste Angebot kauft (fuer die Probe mit lockereren Reglern, 7.3)
  const t2 = ref != null ? Math.min(ref, offers[1] ? offers[1].p - 1 : ref) : null;
  const gainCheapest = cheapest != null && t2 != null ? Math.floor((t2 * (1 - CUT) - cheapest) * offers[0].q) : null;
  const disc = ref != null && cheapest != null ? 1 - cheapest / ref : null;
  const total = offers.reduce((a, o) => a + o.q, 0);
  // ab 0.60.0 (Obsidian KarloDerBaer 01.12.2026): Spekulation nur noch mit Einzelstuecken. Bei Massenware lief unter
  // Spekulation sonst ein versteckter Aufkauf ueber mehrere Preisstufen.
  const mass = c.isCommodity(key);
  const hold = c.hold(key, ref);
  const trend = trendOf(c, key);
  // eigene Preise (Uebersteuerung) gehen vor
  const own = ov.limit != null || ov.target != null;
  const week = weekPrice(c, key);
  const weekShare = week && limit != null ? limit / week : null;
  const checks = [
    check('mass', 'Nur Einzelstücke', total, null, !mass,
      mass ? `Massenware (${total.toLocaleString('de-DE')} Stück im Angebot), dafür sind Limitkauf und Aufkauf da` : 'Einzelstück', { fixed: true }),
    check('gap', 'So viel günstiger als verkauft', disc, R.gap, disc != null && disc >= R.gap && qty > 0,
      ref == null ? 'Noch kein belegter Verkaufspreis' : cheapest == null ? 'Gerade nicht im Angebot'
        : `Günstigstes Angebot ${gold(cheapest)}, ${disc >= 0 ? pctText(disc) + ' unter' : pctText(-disc) + ' über'} ${ov.target != null ? 'deinem Zielpreis' : capped ? 'dem oberen Rand des üblichen Bereichs' : 'dem belegten Verkaufspreis'} ${gold(ref)}${capped ? ` (belegt ${gold(proven)}, gedeckelt)` : ''} (nötig ${pctText(R.gap)})`,
      { user: ov.target != null || ov.limit != null, weight: 3, say: disc != null && disc > 0 ? (capped ? `Liegt ${pctText(disc)} unter dem üblichen Preis.` : `Liegt ${pctText(disc)} unter dem, wofür er zuletzt verkauft wurde.`) : null }),
    check('proof', 'Mindestens so viele Verkäufe gesehen', n, R.nProof, n >= R.nProof,
      `Belegte Verkäufe in 14 Tagen: ${dec(n)} (nötig ${R.nProof})`, { weight: 2, say: `${dec(n)} Verkäufe in 14 Tagen belegt.` }),
    check('days', 'Höchstens so lange bis zum Verkauf', days, R.maxDays, days != null && days <= R.maxDays,
      days == null ? 'Absatz unbekannt' : `Verkaufsdauer ${daysText(days)}: ${ahead.toLocaleString('de-DE')} Stück vor dir, Absatz ${dec(pd)} am Tag (höchstens ${dec(R.maxDays)} ${R.maxDays === 1 ? 'Tag' : 'Tage'})`,
      { weight: 1, say: pd ? `Verkauft sich etwa ${dec(pd)} Mal am Tag.` : null }),
    check('gain', 'Mindestgewinn', gain, R.minGain, gain != null && gain >= R.minGain,
      gain == null ? 'Kein Gewinn zu rechnen' : `Erwarteter Gewinn ${gold(gain)} (mindestens ${gold(R.minGain)})`, { weight: 1, say: gain > 0 ? `Bringt etwa ${gold(gain)}.` : null }),
    check('shift', 'Preis fällt nicht', null, null, !(sh && sh.dir === 'down') && !trend,
      sh && sh.dir === 'down' ? 'Der Preis fällt seit über 12 Std. unter den üblichen Bereich'
        : trend ? trend.text : 'Preis stabil oder steigend', { fixed: true }),
    check('band', 'Verlässlicher üblicher Preis', b ? b.schw : null, UNSURE, !unsure,
      !b ? 'Noch kein üblicher Bereich' : unsure ? `Der Preis schwankt um ${pctText(b.schw)} (höchstens ${pctText(UNSURE)})` : `Schwankung ${pctText(b.schw)}`, { fixed: true }),
    check('week', 'Deutlich unter dem Preis der letzten 7 Tage', weekShare, WEEK_MAX, own || weekShare == null || limit <= week * WEEK_MAX + 1e-6,
      week == null ? 'Kein Preis der letzten 7 Tage' : limit == null ? 'Kein Kaufen bis zu rechnen'
        : `Kaufen bis ${gold(limit)} ist ${pctText(weekShare)} des mittleren Preises der letzten 7 Tage (${gold(week)}, höchstens ${pctText(WEEK_MAX)}${own ? ', gilt nicht bei deinen eigenen Preisen' : ''})`, { fixed: true, user: own }),
    check('hist', 'Mindestens so viele Tage Preisverlauf', histDays, R.minDays, histDays >= R.minDays,
      `Preisverlauf an ${histDays} ${histDays === 1 ? 'Tag' : 'Tagen'} (nötig ${R.minDays}, bis dahin pendelt sich der Markt erst ein)`, { fixed: true }),
    check('budget', 'Einsatz passt zu deinem Gold', cost, budget, budget == null || qty > 0,
      budget == null ? 'Dein Gold ist unbekannt (Ledger fehlt), der Einsatz ist nicht begrenzt'
        : qty > 0 ? `Einsatz ${gold(cost)}, erlaubt ${gold(budget)} (${pctText(R.share)} von ${gold(c.gold)})${qty < under.reduce((a, o) => a + o.q, 0) ? `, darum nur ${qty.toLocaleString('de-DE')} Stück` : ''}`
          : `Schon ein Stück kostet mehr als ${gold(budget)} (${pctText(R.share)} von ${gold(c.gold)})`),
    check('loss', 'Möglicher Verlust kleiner als der Gewinn', loss, gain, loss == null || (gain != null && loss <= gain),
      loss == null ? 'Kein sicherer Verkaufspreis bekannt' : `Musst du schnell verkaufen (zu ${gold(surePrice)}), verlierst du bis ${gold(loss)}`),
  ];
  // Risiko als Ampel (4.2)
  const why = [];
  let pts = 0;
  if (days != null && days > R.maxDays * 0.75) { pts++; why.push('Der Verkauf dauert fast so lange wie die Grenze.'); }
  if (n < 2 * R.nProof) { pts++; why.push('Noch wenige belegte Verkäufe.'); }
  if (b && b.schw > 0.4) { pts++; why.push('Der Preis schwankt stark.'); }
  if (hold && hold.hours < 1) { pts++; why.push('Solche Angebote sind meist nach weniger als 1 Std. weg.'); }
  if (c.age > 7200) { pts++; why.push('Der Stand ist älter als 2 Std.'); }
  return finish(c, key, 's', checks, { buy: limit, limit, target, qty, cost, gain, days, hold, ref, proven, fees: pf ? pf.fees : 0, relists: pf ? pf.relists : 0,
    loss, surePrice, budget, perDay: pd, ahead, offers: buy.length, cheapest, gainCheapest, risk: pts >= 3 ? 'high' : pts >= 1 ? 'mid' : 'low', why, until: c.now + 6 * 3600 });
}

// Aufkauf-Kandidaten (4.4) fuer den ganzen Markt. Regeln aus Brokers Einstellungen (c.broker).
function buyoutList(c) {
  // ab 0.60.0: Mindestgewinn aus den Reglern des Managers (c.rules.b), die uebrigen Regeln weiter aus Broker
  const B = { ...c.broker, ...(c.rules && c.rules.b && Number.isFinite(c.rules.b.minGain) ? { minGain: c.rules.b.minGain } : {}) };
  const list = buyout(c.rows || [], { commodity: (k) => c.isCommodity(k), sales: c.stats, shifts: c.shifts, bands: c.bands, age: c.age, minGain: B.minGain, maxHours: B.hours,
    targetPct: B.targetPct, minQty: B.minQty, minLevels: B.minLevels, minSales: B.minSales });
  const out = [];
  for (const x of list) {
    const b = c.bands.get(x.key);
    const st = c.stats.get(x.key);
    const offers = c.offers.get(x.key) || [];
    const total = offers.reduce((a, o) => a + o.q, 0);
    const checks = [
      check('mass', 'Massenware mit genug Angebot', total, B.minQty, total >= B.minQty && offers.length >= Math.min(B.minLevels, 12),
        `${total.toLocaleString('de-DE')} Stück in ${offers.length} Preisstufen (nötig ${B.minQty} in ${B.minLevels})`, { fixed: true }),
      check('band', 'Nur im üblichen Bereich', x.limit, b ? high(b) : null, !!b && x.limit <= high(b) && x.target <= high(b) * (1 + B.targetPct),
        b ? `Kaufen bis ${gold(x.limit)}, Ziel ${gold(x.target)}, üblich bis ${gold(high(b))} (Ziel höchstens ${pctText(B.targetPct)} darüber)` : 'Noch kein üblicher Bereich', { fixed: true }),
      check('sales', 'Genug Absatz', st ? st.perDay : 0, B.minSales, !!st && st.perDay >= B.minSales, `Absatz ${dec(st ? st.perDay : 0)} am Tag (nötig ${B.minSales})`, { fixed: true, say: st ? `Verkauft sich etwa ${dec(st.perDay)} Mal am Tag.` : null }),
      check('hours', 'Schnell wieder verkauft', x.hours, B.hours, x.hours <= B.hours, `Verkauft in etwa ${dec(x.hours)} Std. (höchstens ${B.hours})`, { fixed: true, weight: 1 }),
      check('gain', 'Mindestgewinn', x.gain, B.minGain, x.gain >= B.minGain, `Gewinn ${gold(x.gain)} (mindestens ${gold(B.minGain)})`, { fixed: true, weight: 3, say: `Bis ${gold(x.limit)} aufkaufen bringt ${gold(x.gain)}.` }),
    ];
    // ab 0.37.0: wie bei Spekulation schnell kein fallender Preis, 7 Tage Verlauf und Einsatz hoechstens dein Anteil am Gold.
    // Ein Aufkauf wirkt nur ganz (alle Stufen bis Kaufen bis), darum kein Teilkauf: passt der Einsatz nicht, kein Vorschlag.
    const trend = trendOf(c, x.key);
    const histDays = daysOf(c, x.key);
    const budget = c.gold != null ? Math.floor(c.gold * c.rules.s.share) : null;
    checks.push(
      check('shift', 'Preis fällt nicht', null, null, !trend, trend ? trend.text : 'Preis stabil oder steigend', { fixed: true }),
      check('hist', 'Mindestens so viele Tage Preisverlauf', histDays, c.rules.s.minDays, histDays >= c.rules.s.minDays,
        `Preisverlauf an ${histDays} ${histDays === 1 ? 'Tag' : 'Tagen'} (nötig ${c.rules.s.minDays})`, { fixed: true }),
      check('budget', 'Einsatz passt zu deinem Gold', x.cost, budget, budget == null || x.cost <= budget,
        budget == null ? 'Dein Gold ist unbekannt (Ledger fehlt), der Einsatz ist nicht begrenzt'
          : `Einsatz ${gold(x.cost)}, erlaubt ${gold(budget)} (${pctText(c.rules.s.share)} von ${gold(c.gold)})`),
    );
    if (!checks.every((k) => k.ok)) continue;
    out.push(finish(c, x.key, 'b', checks, { buy: x.limit, limit: x.limit, target: x.target, qty: x.qty, cost: x.cost, gain: x.gain, days: x.hours / 24, hold: null,
      risk: x.risk, why: x.why, until: c.now + 2 * 3600 }));
  }
  return out;
}

// Spekulation langfristig (4.3) aus einer Prognose
function evalLong(c, key, fc) {
  const R = c.rules.l;
  const st = c.stats.get(key);
  const offers = c.offers.get(key) || [];
  const price = offers.length ? offers[0].p : fc ? fc.price : null;
  const rise = fc ? fc.expect * (1 - CUT) - CUT : null;
  const sureOk = fc && fc.dir > 0 && ['mid', 'high'].includes(fc.sure);
  const checks = [
    check('fc', 'Prognose „steigt“ mindestens mittel', null, null, !!sureOk,
      !fc ? 'Keine Prognose' : fc.dir < 0 ? 'Prognose: fällt' : `Prognose steigt, Sicherheit ${({ low: 'niedrig', mid: 'mittel', high: 'hoch' })[fc.sure]}`, { fixed: true, weight: 3,
        say: fc && fc.dir > 0 ? `Soll in ${fc.days} Tagen steigen (${fc.signals.map((s) => s.label).join(', ')}).` : null }),
    check('rise', 'Erwarteter Anstieg nach Gebühr mindestens', rise, R.rise, rise != null && rise >= R.rise, rise == null ? 'Kein Anstieg erwartet' : `Erwartet ${pctText(rise)} nach Gebühr (nötig ${pctText(R.rise)})`, { weight: 2 }),
    check('days', 'Zeitraum der Prognose höchstens', fc ? fc.days : null, R.maxDays, !!fc && fc.days <= R.maxDays, fc ? `${fc.days} Tage (höchstens ${R.maxDays})` : '–', {}),
    check('sales', 'Absatz vorhanden', st ? st.level : 0, 2, !!st && (st.level ?? 1) >= 2, st ? `Absatz ${dec(st.perDay)} am Tag` : 'Kein Absatz bekannt', { fixed: true, say: st ? `Verkauft sich etwa ${dec(st.perDay)} Mal am Tag.` : null }),
    check('offer', 'Im Angebot', price, null, price != null, price != null ? `Günstigstes Angebot ${gold(price)}` : 'Gerade nicht im Angebot', { fixed: true }),
  ];
  const target = price != null && fc ? Math.round(price * (1 + fc.expect)) : null;
  const qty = offers.length ? offers[0].q : 0;
  const gain = target != null && qty ? Math.floor(target * (1 - CUT) * qty - price * qty) : null;
  return finish(c, key, 'l', checks, { buy: price, limit: price, target, qty, cost: price * qty, gain, days: fc ? fc.days : null, hold: null,
    risk: fc && fc.sure === 'high' ? 'low' : 'mid', why: fc && fc.sure !== 'high' ? ['Prognose nur mit mittlerer Sicherheit.'] : [], until: c.now + (fc ? fc.days : 1) * 86400, outlook: fc || null });
}

// Satz aus der wichtigsten erfuellten Bedingung und der knappsten (6.1 Stufe 1), sonst „Warum nicht?“ (6.2)
function sentence(checks, ok) {
  if (!ok) {
    const first = checks.find((k) => !k.ok);
    return first ? `Kein Vorschlag, weil: ${first.text}.` : '';
  }
  const said = checks.filter((k) => k.ok && k.say);
  const main = [...said].sort((a, b) => b.weight - a.weight)[0];
  const tight = said.filter((k) => k !== main).sort((a, b) => (b.near - a.near) || (a.weight - b.weight))[0];
  return [main && main.say, tight && tight.say].filter(Boolean).join(' ');
}

function finish(c, key, kind, checks, x) {
  const ov = c.over(key);
  let ok = checks.every((k) => k.ok);
  if (ok && ov.never) { checks.push(check('never', 'Nie vorschlagen', null, null, false, 'Von dir auf „nie vorschlagen“ gesetzt', { user: true })); ok = false; }
  if (ok && ov.off && ov.off[kind]) { checks.push(check('off', 'Art für diesen Gegenstand aus', null, null, false, `Von dir ausgeschaltet: ${KINDS[kind]}`, { user: true })); ok = false; }
  const i = c.info(key);
  const fc = c.forecasts ? c.forecasts.get(key) : null;
  return { key, kind, kindLabel: KINDS[kind], name: i.name, quality: i.quality, item: i.item_id, ok, checks, say: sentence(checks, ok),
    outlook: x.outlook || (fc ? { dir: fc.dir, days: fc.days, sure: fc.sure, expect: fc.expect } : null), t: c.t, user: !!(ov.target != null || ov.limit != null), ...x };
}

// Muster (ab 0.38.0): zur guenstigen Zeit kaufen, zur teuren verkaufen. p aus pattern.marketPatterns.
// Kaufen bis = ueblicher Preis x Anteil im guenstigen Fenster, Zielpreis = ueblicher Preis x Anteil im teuren Fenster.
// Menge hoechstens ein Tagesabsatz und dein Gold.
function evalPattern(c, key, p) {
  const st = c.stats.get(key);
  const b = c.bands.get(key);
  const offers = c.offers.get(key) || [];
  const base = b ? b.lang : null;
  const limit = base && p ? Math.floor(base * p.rel.lo) : null;
  const target = base && p ? Math.floor(base * p.rel.hi) : null;
  const fit = target != null ? Math.floor(target * (1 - CUT) * (1 - MARGIN)) : null;
  const pd = st && st.perDay > 0 ? st.perDay : null;
  const budget = c.gold != null ? Math.floor(c.gold * c.rules.s.share) : null;
  let qty = pd ? Math.max(1, Math.floor(pd)) : 0;
  if (budget != null && limit) qty = Math.min(qty, Math.floor(budget / limit));
  const cost = limit != null ? qty * limit : 0;
  const gain = target != null && qty > 0 ? Math.floor(target * (1 - CUT) * qty - cost) : null;
  const trend = trendOf(c, key);
  const unsure = !b || b.schw > UNSURE;
  const win = p ? `${pattern.windowText(p.kind, p.lo)}` : null;
  const now = p ? pattern.inWindow(p.kind, p.lo, c.now) : false;
  const what = p && p.kind === 'tod' ? 'Tagen' : 'Wochen';
  const checks = [
    check('pattern', 'Festes Muster', p ? p.hits / p.n : null, p ? (p.kind === 'tod' ? pattern.P.todSure : pattern.P.wdSure) : null, !!p,
      p ? `Am günstigsten ${win}, am teuersten ${pattern.windowText(p.kind, p.hi)}, an ${p.hits} von ${p.n} ${what} so` : 'Kein festes Muster nach Tageszeit oder Wochentag',
      { fixed: true, weight: 3, say: p ? `Am günstigsten ${win}, am teuersten ${pattern.windowText(p.kind, p.hi)}, an ${p.hits} von ${p.n} ${what} so.` : null }),
    check('margin', 'Abstand nach Gebühr', limit, fit, limit != null && fit != null && limit <= fit,
      limit == null ? 'Kein üblicher Preis' : `Kaufen bis ${gold(limit)}, Zielpreis ${gold(target)}, nach Gebühr ${pctText(p.spread)} Abstand`, { fixed: true }),
    check('sales', 'Verkauft sich', pd, 1, pd != null && pd >= 1, `Absatz ${pd ? dec(pd) : 0} am Tag (nötig 1)`, { fixed: true }),
    check('shift', 'Preis fällt nicht', null, null, !trend, trend ? trend.text : 'Preis stabil oder steigend', { fixed: true }),
    check('band', 'Verlässlicher üblicher Preis', b ? b.schw : null, UNSURE, !unsure,
      !b ? 'Noch kein üblicher Bereich' : unsure ? `Der Preis schwankt um ${pctText(b.schw)} (höchstens ${pctText(UNSURE)})` : `Schwankung ${pctText(b.schw)}`, { fixed: true }),
    check('budget', 'Einsatz passt zu deinem Gold', cost, budget, budget == null || qty > 0,
      budget == null ? 'Dein Gold ist unbekannt (Ledger fehlt), der Einsatz ist nicht begrenzt'
        : qty > 0 ? `Einsatz ${gold(cost)}, erlaubt ${gold(budget)} (${pctText(c.rules.s.share)} von ${gold(c.gold)})` : `Schon ein Stück kostet mehr als ${gold(budget)}`),
  ];
  return finish(c, key, 'm', checks, { buy: limit, limit, target, qty, cost, gain, days: p && p.kind === 'wd' ? 7 : 1, hold: null, perDay: pd,
    cheapest: offers.length ? offers[0].p : null, pattern: p, window: p ? { buy: pattern.windowCode(p.kind, p.lo), sell: pattern.windowCode(p.kind, p.hi),
      buyText: win, sellText: pattern.windowText(p.kind, p.hi), now } : null,
    risk: p && p.hits / p.n >= 0.85 ? 'low' : 'mid', why: [], until: c.now + 2 * 86400 });
}

// Alle Chancen eines Markts: { list (ok), near (fast erfuellt, fuer die Probe) }
function marketChances(c) {
  const list = [], near = [];
  for (const key of c.offers.keys()) {
    const s = evalFast(c, key);
    if (s.ok) list.push(s);
    else if (s.cheapest != null && s.proven != null && s.checks.find((k) => k.id === 'gap').value >= c.rules.s.gap / 2 && !c.over(key).never) near.push(s);
  }
  for (const b of buyoutList(c)) if (b.ok) list.push(b);
  for (const [key, p] of c.patterns || []) {
    const m = evalPattern(c, key, p);
    if (m.ok) list.push(m);
  }
  if (c.forecasts) {
    for (const [key, fc] of c.forecasts) {
      if (fc.dir < 0) continue;
      const l = evalLong(c, key, fc);
      if (l.ok) list.push(l);
    }
  }
  list.sort((a, b) => (b.gain ?? 0) - (a.gain ?? 0));
  return { list, near };
}

// Pruefliste fuer einen Gegenstand mit allen Arten (Warum nicht?, 6.2)
function itemChecks(c, key) {
  const out = [evalFast(c, key)];
  const p = c.patterns && c.patterns.get(key);
  if (p) out.push(evalPattern(c, key, p));
  const b = buyoutList(c).find((x) => x.key === key);
  if (b) out.push(b);
  if (c.forecasts && c.forecasts.get(key)) out.push(evalLong(c, key, c.forecasts.get(key)));
  return out;
}

// Werte einer gespeicherten Chance (D5) gegen andere Regeln pruefen (Probe, 7.3)
function passes(kind, d, R) {
  if (kind === 's') {
    const gain = d.gain != null && d.gain > 0 ? d.gain : d.gainCheapest;
    return d.disc != null && d.disc >= R.s.gap && d.n >= R.s.nProof && d.days != null && d.days <= R.s.maxDays && gain != null && gain >= R.s.minGain && !d.shift && !d.mass && !d.high;
  }
  if (kind === 'l') return d.rise != null && d.rise >= R.l.rise && d.fcDays != null && d.fcDays <= R.l.maxDays && d.sure;
  if (kind === 'b') return d.gain == null || !R.b || d.gain >= R.b.minGain;   // ab 0.60.0
  return true;
}

// Werte des Moments fuer D5 (alle Bedingungen)
function moment(x) {
  const v = (id) => { const k = x.checks.find((y) => y.id === id); return k ? k.value : null; };
  const ok = (id) => { const k = x.checks.find((y) => y.id === id); return k ? k.ok : null; };
  return { disc: v('gap'), n: v('proof'), days: x.days ?? null, gain: x.gain ?? null, gainCheapest: x.gainCheapest ?? null, shift: ok('shift') === false, mass: ok('mass') === false && x.kind === 's', high: ok('week') === false,
    rise: v('rise'), fcDays: x.outlook ? x.outlook.days : null, sure: ok('fc'), qty: x.qty, cost: x.cost, ref: x.ref ?? null, hold: x.hold ? x.hold.hours : null, risk: x.risk, say: x.say };
}

module.exports = { KINDS, DEFAULTS, SLIDERS, rulesOf, gold, daysText, hoursText, deposit, profit, evalFast, evalPattern, evalLong, buyoutList, sentence,
  marketChances, itemChecks, passes, moment, CUT, low };
