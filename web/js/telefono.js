// La plancia sul telefono: manovra e fuoco delle proprie navi. Il tavolo resta sulla TV.
import { creaRete, RADICE, unisci } from './rete.js';
import { suona, sbloccaAudio } from './suoni.js';
const app = document.getElementById('app');
const q = new URLSearchParams(location.search);
const DIR = [[1, 0], [0, 1], [-1, 1], [-1, 0], [0, -1], [1, -1]], S3 = Math.sqrt(3), W = 24, H = 17;
const COSTO = { A: 1, S: 1, D: 1, X: 2, Y: 2, L: 2, R: 2 };
const K = { cesello: ['Viper MK I', 9, 4], maglio: ['Viper MK II', 11, 3], trivella: ['Viper MK III', 13, 3], eco: ['Raider MK I', 9, 4], canone: ['Raider MK II', 11, 3], requiem: ['Raider MK III', 13, 3] };
const COL = { L: '#ee7d28', C: '#4fd6b4' };
const ICO = { A: 'M23 40V14M14 20L23 8L32 20', S: 'M27 40V24L12 14M23 8L9 12L13 26', D: 'M19 40V24L34 14M23 8L37 12L33 26', X: 'M33 40V16L24 9L15 16V28M7 22L14 33L23 24', Y: 'M13 40V16L22 9L31 16V28M39 22L32 33L23 24', L: 'M32 40V28L14 20V12M6 17L14 5L22 17', R: 'M14 40V28L32 20V12M24 17L32 5L40 17', V: 'M12 40V16L23 7L34 16V32M26 26L34 38L42 26' };
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
let rete, codice = (q.get('s') || '').toUpperCase(), S = null, fatte = new Set(), bers = {}, inviate = new Set(), chiave = '';
let sel = '', piano = '', boost = false, fuoco = { laser: '', missile: '' }, fermo = 0, conn = true;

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
function azzera() { piano = ''; boost = false; fuoco = { laser: '', missile: '' }; }
const nave = (id) => S.navi.find((n) => n.id === id);
const mie = () => (S ? S.navi.filter((n) => n.uid === rete.uid) : []);
const daFare = () => (S.fase === 'fine' ? [] : mie().filter((n) => n.viva && !fatte.has(n.id) && !inviate.has(n.id) && (S.fase === 'manovra' || (bers[n.id] || []).length)));
const spinta = (n) => Math.max(1, K[n.classe][2] - n.motori) + (boost ? 2 : 0);
const boostOk = (n) => n.calore <= 6 && !n.stordito && n.motori < 3 && !n.approdo;
const dentro = (c) => { if (c[1] < 0 || c[1] >= H) return false; const x = c[0] + (c[1] - (c[1] & 1)) / 2; return x >= 0 && x < W; };
const madreIn = (c) => S.madri.find((m) => m.viva && m.hex.some((h) => h[0] === c[0] && h[1] === c[1]));
function percorso(n, p) { // stesse regole di regole.gd; null se non valido
  let c = [n.q, n.r], d = n.prua, resto = spinta(n); const via = [[...c, d]];
  for (let i = 0; i < p.length; i++) {
    const k = p[i];
    if (p[i - 1] === 'V' || (i > 0 && madreIn(c))) return null;
    if (k === 'V') { if (i || n.approdo) return null; d = (d + 3) % 6; resto = 0; via.push([...c, d]); continue; }
    if (COSTO[k] > resto) return null;
    const v = DIR[(d + (k === 'L' ? 5 : k === 'R' ? 1 : 0)) % 6]; c = [c[0] + v[0], c[1] + v[1]];
    if (!dentro(c)) return null;
    const m = madreIn(c); if (m && (m.lato !== n.lato || !m.hangar.some((h) => h[0] === c[0] && h[1] === c[1]))) return null;
    d = (d + ({ S: 5, D: 1, X: 4, Y: 2 }[k] || 0)) % 6; resto -= COSTO[k]; via.push([...c, d]);
  }
  via.resto = resto; return via;
}
const prob = (s) => { let t = 0; for (let a = 1; a < 7; a++) for (let b = 1; b < 7; b++) if (a + b >= s) t++; return Math.round(t / 0.36); };
function attesa(t, s = '') { app.innerHTML = `<div class="att"><h1>${t}</h1><p>${s}</p>${conn ? '' : '<p class="t">Rete persa: provo a ricollegarmi.</p>'}</div>`; }

function disegna() {
  if (!rete) return;
  if (!S) return attesa('A bordo', 'La battaglia comincia quando chi ospita preme «Si parte».');
  if (!mie().length) return attesa('Spettatore', 'In questa battaglia non hai navi: guarda il tavolo.');
  app.style.setProperty('--c', COL[mie()[0].lato]);
  if (S.fase === 'fine') return attesa(S.vincitore === 'P' ? 'Pareggio' : S.vincitore === mie()[0].lato ? 'Hai vinto' : 'Hai perso', esc(S.motivo));
  if (Date.now() < fermo) return attesa('Guarda il tavolo', S.fase === 'fuoco' ? 'Le navi si muovono.' : 'Si spara.');
  const df = daFare();
  if (!df.length) return attesa(mie().some((n) => n.viva) ? 'Ordini inviati' : 'Navi perdute', mie().some((n) => n.viva) ? 'Aspetto gli altri.' : 'Puoi seguire la battaglia sul tavolo.');
  if (!df.some((n) => n.id === sel)) { sel = df[0].id; azzera(); if (S.fase === 'fuoco') { const b = (bers[sel] || []).find((x) => x.laser <= 12); if (b) fuoco.laser = b.id; } }
  const n = nave(sel), k = K[n.classe];
  let h = `<div class="r"><h1>${esc(n.nome)}</h1><p class="t" style="text-align:right">Turno ${S.turno}<br>${k[0]}</p></div>`;
  if (df.length > 1) h += `<div class="r">${df.map((x) => `<button data-n="${x.id}" class="${x.id === sel ? 'on' : ''}">${esc(x.nome)}</button>`).join('')}</div>`;
  h += `<div class="barra">${Array.from({ length: k[1] }, (_, i) => `<b class="${i < n.pv ? 'p' : ''}"></b>`).join('')}</div><p class="t">Calore ${n.calore} di 10, missili ${n.miss}${n.motori ? ', motori -' + n.motori : ''}${n.stordito ? ', pilota stordito' : ''}</p><canvas id="cv" width="760" height="${S.fase === 'fuoco' ? 420 : 500}"></canvas>`;
  if (S.fase === 'manovra') {
    const v = percorso(n, piano);
    h += `<p><b>Spinta rimasta: ${v.resto ?? spinta(n)}</b></p><div class="pad">` + ['S', 'A', 'D', 'X', 'V', 'Y', 'L', '', 'R'].map((m) => (m ? `<button data-m="${m}" ${percorso(n, piano + m) ? '' : 'disabled'}><i>${COSTO[m] || ''}</i><svg viewBox="0 0 46 46" fill="none" stroke="currentColor" stroke-width="5"><path d="${ICO[m]}"/></svg></button>` : `<button id="via" ${piano ? '' : 'disabled'}>Annulla</button>`)).join('') + '</div>';
    h += `<div class="r"><button id="boost" class="${boost ? 'on' : ''}" ${boostOk(n) ? '' : 'disabled'}>Boost +2</button>${n.approdo ? '<button id="ripara">Ripara</button>' : ''}<button id="invia" class="ok" ${piano ? '' : 'disabled'}>Conferma</button></div>`;
  } else {
    h += bers[sel].slice(0, 5).map((b) => `<p><b>${esc(b.nome)}</b>, distanza ${b.dist}</p><div class="r">${['laser', 'missile'].map((a) => `<button data-a="${a}" data-b="${b.id}" class="${fuoco[a] === b.id ? 'on' : ''}" ${b[a] > 12 ? 'disabled' : ''}>${a === 'laser' ? 'Laser' : 'Missile'} ${b[a] > 12 ? 'no' : prob(b[a]) + '%'}</button>`).join('')}</div>`).join('');
    h += `<button id="invia" class="ok">${fuoco.laser || fuoco.missile ? 'Fuoco' : 'Non sparare'}</button>`;
  }
  app.innerHTML = h;
  radar(n);
  const su = (s, f) => app.querySelectorAll(s).forEach((e) => { e.onclick = () => { suona('clic'); f(e); disegna(); }; });
  su('[data-n]', (e) => { sel = e.dataset.n; azzera(); });
  su('[data-m]', (e) => { piano += e.dataset.m; });
  su('#via', () => { piano = piano.slice(0, -1); });
  su('#boost', () => { boost = !boost; piano = ''; });
  su('[data-a]', (e) => { const a = e.dataset.a; fuoco[a] = fuoco[a] === e.dataset.b ? '' : e.dataset.b; });
  su('#ripara', () => { piano = 'H'; boost = false; invia(); });
  su('#invia', invia);
}
function invia() {
  rete.push(`${RADICE}/${codice}/acts`, { s: rete.uid, k: 'ordine', v: JSON.stringify({ t: S.turno, f: S.fase, nave: sel, o: S.fase === 'manovra' ? { piano, boost } : { ...fuoco } }) });
  inviate.add(sel); sel = '';
}
function radar(n) { // solo i dintorni della nave, con la prua sempre in alto
  const cv = document.getElementById('cv'), x = cv.getContext('2d'), R = 34;
  const cen = (q1, r1) => [S3 * (q1 + r1 / 2) * R, 1.5 * r1 * R], [ox, oy] = cen(n.q, n.r), rot = -Math.PI / 2 - n.prua * Math.PI / 3;
  x.translate(cv.width / 2, cv.height * 0.72); x.rotate(rot); x.translate(-ox, -oy);
  const es = (q1, r1, r = R - 1) => { const [a, b] = cen(q1, r1); x.beginPath(); for (let k = 0; k < 6; k++) x.lineTo(a + r * Math.cos(Math.PI / 6 + k * Math.PI / 3), b + r * Math.sin(Math.PI / 6 + k * Math.PI / 3)); x.closePath(); };
  x.lineWidth = 1.5; x.strokeStyle = '#1d3a42';
  for (let r = 0; r < H; r++) for (let c = 0; c < W; c++) { es(c - (r - (r & 1)) / 2, r); x.stroke(); }
  for (const m of S.madri) if (m.viva) { for (const h of m.hex) { es(h[0], h[1]); x.fillStyle = COL[m.lato] + '44'; x.fill(); } for (const h of m.hangar) { es(h[0], h[1], R * 0.7); x.strokeStyle = '#f2c14e'; x.stroke(); } for (const u of m.nuclei) if (u.pv > 0) { es(u.q, u.r, R * 0.5); x.fillStyle = COL[m.lato]; x.fill(); } }
  for (const c of S.rocce) { es(c[0], c[1], R * 0.75); x.fillStyle = '#5c5650'; x.fill(); }
  const fr = (q1, r1, d, col, pieno) => { const [a, b] = cen(q1, r1), t = d * Math.PI / 3; x.beginPath(); for (const [u, l] of [[0, 0.8], [2.5, 0.7], [Math.PI, 0.25], [-2.5, 0.7]]) x.lineTo(a + Math.cos(t + u) * R * l, b + Math.sin(t + u) * R * l); x.closePath(); x.lineWidth = 3; if (pieno) { x.fillStyle = col; x.fill(); } else { x.strokeStyle = col; x.stroke(); } };
  for (const o of S.navi) if (o.viva) fr(o.q, o.r, o.prua, COL[o.lato], true);
  if (S.fase === 'manovra') {
    const v = percorso(n, piano); x.strokeStyle = '#f2c14e'; x.lineWidth = 5; x.beginPath(); for (const p of v) x.lineTo(...cen(p[0], p[1])); x.stroke();
    if (v.length > 1) fr(...v[v.length - 1], '#f2c14e', false);
  } else for (const id of new Set([fuoco.laser, fuoco.missile])) if (id) {
    const [m, u] = id.split(':'), o = u ? S.madri.find((y) => y.id === m)[u[0] === 'N' ? 'nuclei' : 'torrette'][+u.slice(1)] : nave(id);
    x.strokeStyle = '#e5503f'; x.lineWidth = 4; x.beginPath(); x.moveTo(ox, oy); x.lineTo(...cen(o.q, o.r)); x.stroke(); es(o.q, o.r); x.stroke();
  }
  es(n.q, n.r); x.strokeStyle = '#f2c14e'; x.lineWidth = 3; x.stroke();
}
entra();
