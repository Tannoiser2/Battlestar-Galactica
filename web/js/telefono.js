// La plancia sul telefono: manovra e fuoco delle proprie navi. Il tavolo resta sulla TV.
import { creaRete, RADICE, unisci } from './rete.js';
import { suona, sbloccaAudio } from './suoni.js';
const app = document.getElementById('app');
const q = new URLSearchParams(location.search);
const DIR = [[1, 0], [0, 1], [-1, 1], [-1, 0], [0, -1], [1, -1]], S3 = Math.sqrt(3), H = 17;
// stesse tabelle di regole.gd
const COSTO = { A: 1, S: 1, D: 1, X: 2, Y: 2 }, GIRO = { A: 0, S: 5, D: 1, X: 4, Y: 2 };
const NORMALE = [3, 3, 2, 2, 1, 1, 0], TURBO = [6, 5, 4, 3, 2, 0, 0], VETTORI = [3, 2, 1];
const K = { cesello: ['Viper MK I', 2], maglio: ['Viper MK II', 3], trivella: ['Viper MK III', 4], eco: ['Raider MK I', 2], canone: ['Raider MK II', 3], requiem: ['Raider MK III', 4] };
const BLOCCHI = ['sterzo bloccato a sinistra', 'sterzo bloccato diritto', 'sterzo bloccato a destra', 'niente virate a sinistra', 'niente avanti diritto', 'niente virate a destra'];
const COL = { L: '#ee7d28', C: '#4fd6b4' };
const ICO = { A: 'M23 40V14M14 20L23 8L32 20', S: 'M27 40V24L12 14M23 8L9 12L13 26', D: 'M19 40V24L34 14M23 8L37 12L33 26', X: 'M33 40V16L24 9L15 16V28M7 22L14 33L23 24', Y: 'M13 40V16L22 9L31 16V28M39 22L32 33L23 24' };
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
let rete, codice = (q.get('s') || '').toUpperCase(), S = null, fatte = new Set(), bers = {}, inviate = new Set(), chiave = '';
let sel = '', piano = '', turbo = false, tiri = [], fermo = 0, conn = true;

function entra(msg = '') {
  app.innerHTML = `<h1 class="g">Battlestar Galactica</h1><p class="t" style="text-align:center">La plancia del pilota</p>
  <input id="nome" maxlength="16" placeholder="Il tuo nome" value="${esc(leggi('orlonero_nome'))}"><input id="cod" maxlength="4" placeholder="Codice della stanza" value="${esc(codice)}" autocapitalize="characters">
  <button class="ok" id="entra">A bordo</button><p id="m" style="text-align:center">${esc(msg)}</p>`;
  document.getElementById('entra').onclick = vai;
}
function leggi(k) { try { return localStorage.getItem(k) || ''; } catch (e) { return ''; } }
async function vai() {
  sbloccaAudio();
  const nome = document.getElementById('nome').value.trim() || 'Pilota';
  codice = document.getElementById('cod').value.trim().toUpperCase();
  try { localStorage.setItem('orlonero_nome', nome); } catch (e) { /* ok */ }
  document.getElementById('m').textContent = 'Mi collego...';
  try {
    if (!rete) { const r = creaRete(); await r.init(); rete = r; }
    if (codice.length !== 4 || !(await rete.get(`${RADICE}/${codice}/host`))) { document.getElementById('m').textContent = 'Questa stanza non esiste: controlla il codice.'; return; }
    await rete.set(`${RADICE}/${codice}/seats/${rete.uid}`, { uid: rete.uid, name: nome });
    rete.onConnessione = (c) => { conn = c; disegna(); };
    rete.on(`${RADICE}/${codice}/game`, (v) => { const j = unisci(v); if (j) ricevi(JSON.parse(j)); });
    try { navigator.wakeLock?.request('screen').catch(() => {}); } catch (e) { /* ok */ }
    disegna();
  } catch (e) { rete = null; document.getElementById('m').textContent = 'Collegamento non riuscito: ' + (e.message || e); }
}
function ricevi(j) {
  const k = j.S.turno + j.S.fase, vecchio = S;
  S = j.S; fatte = new Set(j.fatte); bers = j.bers || {};
  // stessa fase e nave ancora da comandare: non si ridisegna, così nessun tocco va perso
  if (k === chiave && sel && document.getElementById('cv') && daFare().some((n) => n.id === sel)) return;
  if (k !== chiave) {
    chiave = k; inviate = new Set(); sel = ''; azzera();
    // si guarda la TV: la plancia si riaccende a fine animazione
    if (vecchio && S.fase !== 'fine') { const d = S.fase === 'fuoco' ? 2700 : 1500; fermo = Date.now() + d; setTimeout(() => { disegna(); if (daFare().length) { suona('tocca'); navigator.vibrate?.(80); } }, d + 30); }
  }
  disegna();
}
function azzera() { piano = ''; turbo = false; tiri = []; }
const nave = (id) => S.navi.find((n) => n.id === id);
const mie = () => (S ? S.navi.filter((n) => n.uid === rete.uid) : []);
const inGioco = (n) => n.viva && !n.fuori;
const cilone = (n, r) => n.cil.find((c) => c.ruolo === r && c.colpi < 2);
const senzaPilota = (n) => (n.lato === 'L' ? !!n.ora.svenuto : !cilone(n, 'P') || cilone(n, 'P').disturbo > 0);
const artConfuso = (n) => n.lato === 'C' && (cilone(n, 'G')?.disturbo || 0) > 0;
function serve(n) {
  if (S.fase === 'manovra') return n.terra === 'tubo' || (!n.terra && !senzaPilota(n) && !n.ora.stabile);
  return !artConfuso(n) && (bers[n.id] || []).length > 0;
}
const daFare = () => (S.fase === 'fine' ? [] : mie().filter((n) => inGioco(n) && !fatte.has(n.id) && !inviate.has(n.id) && serve(n)));
const veloTurbo = (n) => TURBO[Math.min(n.mot, 6)];
const puoTurbo = (n) => !n.turbo_via && !n.ora.turbo && veloTurbo(n) > 0 && n.carb >= K[n.classe][1] && !n.terra;
const maxVettori = (n) => VETTORI[Math.max(0, Math.min(2, Math.max(Math.floor(n.fus / 4) - 1, n.mot - 1)))];
function limiti(n) {
  const norm = NORMALE[Math.min(n.mot, 6)], meta = n.ora.meta || 0;
  let mx = turbo ? veloTurbo(n) : norm;
  if (meta === 1) mx = Math.min(mx, Math.max(1, Math.floor((norm + 1) / 2)));
  else if (meta === 2) mx = Math.min(mx, n.mosse >= 3 ? 1 : 0);
  else if (meta > 2) mx = 0;
  let mn = Math.min(1, mx);
  if (n.ora.velocita !== undefined && meta === 0) { mn = Math.min(n.ora.velocita, mx); mx = mn; }
  return [mn, mx];
}
const vietata = (n, k) => ({ 1: !'SX'.includes(k), 2: k !== 'A', 3: !'DY'.includes(k), 4: 'SX'.includes(k), 5: k === 'A', 6: 'DY'.includes(k) }[n.ora.sterzo] || false);
const colonna = (c) => c[0] + (c[1] - (c[1] & 1)) / 2;
const dentro = (c) => c[1] >= 0 && c[1] < H && colonna(c) >= 0 && colonna(c) < S.w;
const uguale = (h, c) => h[0] === c[0] && h[1] === c[1];
const madreIn = (c) => S.madri.find((m) => m.viva && m.hex.some((h) => uguale(h, c)));
function percorso(n, p, parziale) { // stesse regole di regole.gd; null se non valido
  let c = [n.q, n.r], d = n.prua, vir = 0; const via = [[...c, d]], [mn, mx] = limiti(n); let resto = mx;
  if (turbo && !puoTurbo(n)) return null;
  for (let i = 0; i < p.length; i++) {
    const k = p[i];
    if (vietata(n, k)) return null;
    if (k !== 'A' && ++vir > maxVettori(n) && !n.ora.sterzo) return null;
    if ((i > 0 && madreIn(c)) || COSTO[k] > resto) return null;
    const v = DIR[d]; c = [c[0] + v[0], c[1] + v[1]];
    const m = madreIn(c);
    if (m) { const b = m.baie.find((x) => x.hex.some((h) => uguale(h, c))); if (!b || m.lato !== n.lato || b.fuochi.length >= 3) return null; }
    d = (d + GIRO[k]) % 6; resto -= COSTO[k]; via.push([...c, d]);
    if (!dentro(c)) { if (i < p.length - 1) return null; via.resto = resto; return via; }
  }
  if (!parziale && mx - resto < mn && !madreIn(c)) return null;
  via.resto = resto; return via;
}
const prob = (s) => { if (s > 12) return 0; let t = 0; for (let a = 1; a < 7; a++) for (let b = 1; b < 7; b++) if (a + b >= s) t++; return Math.round(t / 0.36); };
function attesa(t, s = '') { app.innerHTML = `<div class="att"><h1>${t}</h1><p>${s}</p>${conn ? '' : '<p class="t">Rete persa: provo a ricollegarmi.</p>'}</div>`; }

function disegna() {
  if (!rete) return;
  if (!S) return attesa('A bordo', 'La battaglia comincia quando chi ospita preme «Si parte».');
  if (!mie().length) return attesa('Spettatore', 'In questa battaglia non hai navi: guarda il tavolo.');
  app.style.setProperty('--c', COL[mie()[0].lato]);
  if (S.fase === 'fine') return attesa(S.vincitore === 'P' ? 'Pareggio' : S.vincitore === mie()[0].lato ? 'Hai vinto' : 'Hai perso', esc(S.motivo));
  if (Date.now() < fermo) return attesa('Guarda il tavolo', S.fase === 'fuoco' ? 'Le navi si muovono.' : 'Si spara.');
  const df = daFare();
  if (!df.length) return attesa(mie().some(inGioco) ? 'Ordini inviati' : 'Navi perdute', mie().some(inGioco) ? 'Aspetto gli altri.' : 'Puoi seguire la battaglia sul tavolo.');
  if (!df.some((n) => n.id === sel)) {
    sel = df[0].id; azzera();
    if (S.fase === 'fuoco') { const b = (bers[sel] || []).find((x) => x.laser <= 12 && !x.id.startsWith('R:')); if (b) for (const l of nave(sel).laser) if (l) tiri.push([b.id, 'laser']); }
  }
  const n = nave(sel), k = K[n.classe];
  let h = `<div class="r"><h1>${esc(n.nome)}</h1><p class="t" style="text-align:right">Turno ${S.turno}<br>${k[0]}</p></div>`;
  if (df.length > 1) h += `<div class="r">${df.map((x) => `<button data-n="${x.id}" class="${x.id === sel ? 'on' : ''}">${esc(x.nome)}</button>`).join('')}</div>`;
  const guai = [];
  if (n.ora.sterzo) guai.push(BLOCCHI[n.ora.sterzo - 1]);
  if (n.ora.velocita !== undefined) guai.push('velocità bloccata');
  if (n.turbo_via || n.ora.turbo) guai.push('turbo fuori uso');
  if (n.ferite) guai.push(`pilota ferito (${n.ferite} di 6)`);
  if (n.ossigeno >= 0) guai.push(`aria per ${n.ossigeno} turni`);
  h += `<div class="barra">${Array.from({ length: 24 }, (_, i) => `<b class="${i < n.pv ? 'p' : ''}"></b>`).join('')}</div><p class="t">Carburante ${n.carb}, siluri ${n.miss}${guai.length ? ', ' + guai.join(', ') : ''}</p><canvas id="cv" width="760" height="${S.fase === 'fuoco' ? 420 : 500}"></canvas>`;
  if (S.fase === 'manovra' && n.terra === 'tubo') {
    h += '<p>Nel tubo di lancio: tre esagoni diritti, senza spendere carburante.</p><button id="decolla" class="ok">Decolla</button><button id="resta">Resta nel tubo</button>';
  } else if (S.fase === 'manovra') {
    const v = percorso(n, piano, true), [mn, mx] = limiti(n);
    h += `<p><b>Movimenti rimasti: ${v ? v.resto : mx}</b> (minimo ${mn})</p><div class="pad">` + ['S', 'A', 'D', 'X', '', 'Y'].map((m) => (m ? `<button data-m="${m}" ${percorso(n, piano + m, true) ? '' : 'disabled'}><i>${COSTO[m]}</i><svg viewBox="0 0 46 46" fill="none" stroke="currentColor" stroke-width="5"><path d="${ICO[m]}"/></svg></button>` : `<button id="via" ${piano ? '' : 'disabled'}>Annulla</button>`)).join('') + '</div>';
    h += `<div class="r"><button id="turbo" class="${turbo ? 'on' : ''}" ${puoTurbo(n) ? '' : 'disabled'}>Turbo (carb. ${k[1]})</button><button id="invia" class="ok" ${percorso(n, piano) ? '' : 'disabled'}>Conferma</button></div>`;
  } else {
    const lista = [...bers[sel]].sort((a, b) => a.id.startsWith('R:') - b.id.startsWith('R:')).slice(0, 5);
    const scelti = [...new Set(tiri.map((t) => t[0]))];
    h += lista.map((b) => `<p><b>${esc(b.nome)}</b>, distanza ${b.dist}</p><div class="r">${['laser', 'missile'].map((a) => {
      const q = quanti(b.id, a), piu = scelti.includes(b.id) ? scelti.indexOf(b.id) : scelti.length, no = b[a] > 12 || !armi(n, a);
      return `<button data-a="${a}" data-b="${b.id}" class="${q ? 'on' : ''}" ${no ? 'disabled' : ''}>${a === 'laser' ? 'Laser' : 'Siluro'} ${b[a] > 12 ? 'no' : prob(b[a] + piu) + '%'}${q ? ' ×' + q : ''}</button>`;
    }).join('')}</div>`).join('');
    h += `<div class="r"><button id="azzera">Azzera</button><button id="invia" class="ok">${tiri.length ? 'Fuoco' : 'Non sparare'}</button></div>`;
  }
  app.innerHTML = h;
  radar(n);
  const su = (s, f) => app.querySelectorAll(s).forEach((e) => { e.onclick = () => { suona('clic'); f(e); disegna(); }; });
  su('[data-n]', (e) => { sel = e.dataset.n; azzera(); });
  su('[data-m]', (e) => { piano += e.dataset.m; });
  su('#via', () => { piano = piano.slice(0, -1); });
  su('#turbo', () => { turbo = !turbo; piano = ''; });
  su('[data-a]', (e) => { punta(n, e.dataset.b, e.dataset.a); });
  su('#azzera', () => { tiri = []; });
  su('#decolla', () => { invia({ lancio: true }); });
  su('#resta', () => { invia({ lancio: false }); });
  su('#invia', () => { invia(S.fase === 'manovra' ? { piano, turbo } : { tiri }); });
}
const armi = (n, a) => (a === 'laser' ? n.laser.filter((x) => x).length : n.miss);
const quanti = (id, a) => tiri.filter((t) => t[0] === id && t[1] === a).length;
function punta(n, id, a) { // come _punta in gioco.gd
  if (tiri.filter((t) => t[1] === a).length < armi(n, a)) tiri.push([id, a]);
  else if (quanti(id, a)) tiri = tiri.filter((t) => !(t[0] === id && t[1] === a));
  else { const i = tiri.findIndex((t) => t[1] === a); if (i >= 0) tiri[i] = [id, a]; }
}
function invia(o) {
  rete.push(`${RADICE}/${codice}/acts`, { s: rete.uid, k: 'ordine', v: JSON.stringify({ t: S.turno, f: S.fase, nave: sel, o }) });
  inviate.add(sel); sel = '';
}
function radar(n) { // solo i dintorni della nave, con la prua sempre in alto
  const cv = document.getElementById('cv'), x = cv.getContext('2d'), R = 34;
  const cen = (q1, r1) => [S3 * (q1 + r1 / 2) * R, 1.5 * r1 * R], [ox, oy] = cen(n.q, n.r), rot = -Math.PI / 2 - n.prua * Math.PI / 3;
  x.translate(cv.width / 2, cv.height * 0.72); x.rotate(rot); x.translate(-ox, -oy);
  const es = (q1, r1, r = R - 1) => { const [a, b] = cen(q1, r1); x.beginPath(); for (let k = 0; k < 6; k++) x.lineTo(a + r * Math.cos(Math.PI / 6 + k * Math.PI / 3), b + r * Math.sin(Math.PI / 6 + k * Math.PI / 3)); x.closePath(); };
  x.lineWidth = 1.5; x.strokeStyle = '#1d3a42';
  for (let r = 0; r < H; r++) for (let c = 0; c < S.w; c++) { es(c - (r - (r & 1)) / 2, r); x.stroke(); }
  for (const m of S.madri) if (m.viva) {
    for (const h of m.hex) { es(h[0], h[1]); x.fillStyle = COL[m.lato] + '44'; x.fill(); }
    for (const b of m.baie) for (const h of b.hex) { es(h[0], h[1], R * 0.7); x.strokeStyle = b.fuochi.length ? '#e5503f' : '#59e680'; x.stroke(); }
    for (const t of m.torrette) if (t.pv > 0) { es(t.q, t.r, R * 0.45); x.fillStyle = COL[m.lato]; x.fill(); }
  }
  for (const c of S.rocce) { es(c[0], c[1], R * 0.75); x.fillStyle = '#5c5650'; x.fill(); }
  const fr = (q1, r1, d, col, pieno) => { const [a, b] = cen(q1, r1), t = d * Math.PI / 3; x.beginPath(); for (const [u, l] of [[0, 0.8], [2.5, 0.7], [Math.PI, 0.25], [-2.5, 0.7]]) x.lineTo(a + Math.cos(t + u) * R * l, b + Math.sin(t + u) * R * l); x.closePath(); x.lineWidth = 3; if (pieno) { x.fillStyle = col; x.fill(); } else { x.strokeStyle = col; x.stroke(); } };
  for (const o of S.navi) if (inGioco(o) && o.terra !== 'hangar') fr(o.q, o.r, o.prua, COL[o.lato], true);
  if (S.fase === 'manovra') {
    const v = percorso(n, piano, true) || []; x.strokeStyle = '#f2c14e'; x.lineWidth = 5; x.beginPath(); for (const p of v) x.lineTo(...cen(p[0], p[1])); x.stroke();
    if (v.length > 1) fr(...v[v.length - 1], '#f2c14e', false);
  } else for (const id of new Set(tiri.map((t) => t[0]))) {
    const b = (bers[n.id] || []).find((y) => y.id === id);
    if (b) { x.strokeStyle = '#e5503f'; x.lineWidth = 4; x.beginPath(); x.moveTo(ox, oy); x.lineTo(...cen(b.q, b.r)); x.stroke(); es(b.q, b.r); x.stroke(); }
  }
  es(n.q, n.r); x.strokeStyle = '#f2c14e'; x.lineWidth = 3; x.stroke();
}
entra();
