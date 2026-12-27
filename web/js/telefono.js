// La plancia sul telefono: manovra e fuoco dei propri caccia. Il tavolo resta sulla TV.
// Le regole stanno tutte su chi ospita: per la manovra arriva l'elenco dei piani validi, per il fuoco i bersagli con le soglie.
import { creaRete, RADICE, unisci } from './rete.js';
import { suona, sbloccaAudio } from './suoni.js';
const app = document.getElementById('app');
const q = new URLSearchParams(location.search);
const DIR = [[1, 0], [0, 1], [-1, 1], [-1, 0], [0, -1], [1, -1]], S3 = Math.sqrt(3), H = 17;
const COSTO = { A: 1, S: 1, D: 1, X: 2, Y: 2 }, GIRO = { A: 0, S: -1, D: 1, X: -2, Y: 2 };
const TIPI = { 1: ['Mk I', 3, 0, 2], 2: ['Mk II', 2, 2, 3], 3: ['Mk III', 1, 4, 4] };
const COL = { L: '#f0b443', C: '#ff4a3a' };
const ICO = { A: 'M23 40V14M14 20L23 8L32 20', S: 'M27 40V24L12 14M23 8L9 12L13 26', D: 'M19 40V24L34 14M23 8L37 12L33 26', X: 'M33 40V16L24 9L15 16V28M7 22L14 33L23 24', Y: 'M13 40V16L22 9L31 16V28M39 22L32 33L23 24' };
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
let rete, codice = (q.get('s') || '').toUpperCase(), S = null, fatte = new Set(), bers = {}, piani = {}, inviate = new Set(), chiave = '';
let sel = '', piano = '', turbo = false, mira = {}, ordine = [], fermo = 0, conn = true;

function entra(msg = '') {
  app.innerHTML = `<h1 class="g">Battlestar</h1><p class="t" style="text-align:center">La plancia del pilota</p>
  <input id="nome" maxlength="16" placeholder="Il tuo nome" value="${esc(leggi('battlestar_nome'))}"><input id="cod" maxlength="4" placeholder="Codice della stanza" value="${esc(codice)}" autocapitalize="characters">
  <button class="ok" id="entra">A bordo</button><p id="m" style="text-align:center">${esc(msg)}</p>`;
  document.getElementById('entra').onclick = vai;
}
function leggi(k) { try { return localStorage.getItem(k) || ''; } catch (e) { return ''; } }
async function vai() {
  sbloccaAudio();
  const nome = document.getElementById('nome').value.trim() || 'Pilota';
  codice = document.getElementById('cod').value.trim().toUpperCase();
  try { localStorage.setItem('battlestar_nome', nome); } catch (e) { /* ok */ }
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
  S = j.S; fatte = new Set(j.fatte); bers = j.bers || {}; piani = j.piani || {};
  // stessa fase e caccia ancora da comandare: non si ridisegna, così nessun tocco va perso
  if (k === chiave && sel && document.getElementById('cv') && daFare().some((n) => n.id === sel)) return;
  if (k !== chiave) {
    chiave = k; inviate = new Set(); sel = ''; azzera();
    // si guarda la TV: la plancia si riaccende a fine animazione
    if (vecchio && S.fase !== 'fine') { const d = S.fase === 'fuoco' ? 2700 : 1500; fermo = Date.now() + d; setTimeout(() => { disegna(); if (daFare().length) { suona('tocca'); navigator.vibrate?.(80); } }, d + 30); }
  }
  disegna();
}
function azzera() { piano = ''; turbo = false; mira = {}; ordine = []; }
const nave = (id) => S.navi.find((n) => n.id === id);
const mie = () => (S ? S.navi.filter((n) => n.uid === rete.uid) : []);
const daFare = () => (S.fase === 'fine' ? [] : mie().filter((n) => n.viva && !fatte.has(n.id) && !inviate.has(n.id) && (S.fase === 'manovra' ? !!piani[n.id] : (bers[n.id] || []).length)));
const elenco = (n) => { const p = piani[n.id] || { n: [], t: [] }; return (p.tubo || turbo ? p.t : p.n) || []; };
const valido = (n, s) => elenco(n).includes(s);
const prefisso = (n, s) => elenco(n).some((x) => x.startsWith(s));
function via(n, s) { // solo geometria: le regole le ha già controllate chi ospita
  let c = [n.q, n.r], d = n.prua; const out = [[...c, d]];
  if ((piani[n.id] || {}).caso) return out;
  for (const k of s) { c = [c[0] + DIR[d][0], c[1] + DIR[d][1]]; d = (d + GIRO[k] + 6) % 6; out.push([...c, d]); }
  return out;
}
const prob = (s) => { if (s > 12) return 0; let t = 0; for (let a = 1; a < 7; a++) for (let b = 1; b < 7; b++) if (a + b >= s) t++; return Math.round(t / 0.36); };
function attesa(t, s = '') { app.innerHTML = `<div class="att"><h1>${t}</h1><p>${s}</p>${conn ? '' : '<p class="t">Rete persa: provo a ricollegarmi.</p>'}</div>`; }
const lasers = (n) => n.laser.filter((x) => x).length, siluri = (n) => n.siluri.filter((x) => x).length;
const fus = (n) => n.fus.reduce((a, b) => a + b, 0);

function disegna() {
  if (!rete) return;
  if (!S) return attesa('A bordo', 'La battaglia comincia quando chi ospita preme «Decollo!».');
  if (!mie().length) return attesa('Spettatore', 'In questa battaglia non hai caccia: guarda il tavolo.');
  app.style.setProperty('--c', COL[mie()[0].lato]);
  if (S.fase === 'fine') return attesa(S.vincitore === 'P' ? 'Pareggio' : S.vincitore === mie()[0].lato ? 'Hai vinto' : 'Hai perso', esc(S.motivo));
  if (Date.now() < fermo) return attesa('Guarda il tavolo', S.fase === 'fuoco' ? 'I caccia si muovono.' : 'Si spara.');
  const df = daFare();
  if (!df.length) return attesa(mie().some((n) => n.viva) ? 'Ordini inviati' : 'Caccia perduti', mie().some((n) => n.viva) ? 'Aspetto gli altri.' : 'Puoi seguire la battaglia sul tavolo.');
  if (!df.some((n) => n.id === sel)) { sel = df[0].id; azzera(); if (nave(sel).dove === 'tubo') { piano = 'AAA'; turbo = true; } }
  const n = nave(sel), T = TIPI[n.mk], p = piani[n.id] || {};
  let h = `<div class="r"><h1>${esc(n.nome)}</h1><p class="t" style="text-align:right">Turno ${S.turno}<br>${n.lato === 'L' ? 'Viper' : 'Raider'} ${T[0]}</p></div>`;
  if (df.length > 1) h += `<div class="r">${df.map((x) => `<button data-n="${x.id}" class="${x.id === sel ? 'on' : ''}">${esc(x.nome)}</button>`).join('')}</div>`;
  h += `<div class="barra">${Array.from({ length: 24 }, (_, i) => `<b class="${i < fus(n) ? 'p' : ''}"></b>`).join('')}</div><p class="t">Fusoliera ${fus(n)} di 24, carburante ${n.carb}, laser ${lasers(n)}${n.siluri.length ? ', siluri ' + siluri(n) : ''}</p><canvas id="cv" width="760" height="${S.fase === 'fuoco' ? 420 : 480}"></canvas>`;
  if (S.fase === 'manovra') {
    if (p.caso === 'stab') {
      h += `<p><b>Stabilizzatore guasto</b>: scegli quanti movimenti, la direzione la decide il dado.</p><div class="r">${(p.n || []).map((s) => `<button data-k="${s}" class="${piano === s ? 'on' : ''}">${s.length}</button>`).join('')}</div>`;
    } else {
      let c = 0; for (const k of piano) c += COSTO[k];
      h += `<p><b>Movimenti ${c}${p.tubo ? ' (decollo: tre dritti)' : ''}</b></p><div class="pad">` + ['S', 'A', 'D', 'X', '', 'Y'].map((m) => (m ? `<button data-m="${m}" ${prefisso(n, piano + m) ? '' : 'disabled'}><i>${COSTO[m]}</i><svg viewBox="0 0 46 46" fill="none" stroke="currentColor" stroke-width="5"><path d="${ICO[m]}"/></svg></button>` : `<button id="via" ${piano && !(p.tubo && piano.length <= 3) ? '' : 'disabled'}>Annulla</button>`)).join('') + '</div>';
      if (!p.tubo) h += `<button id="turbo" class="${turbo ? 'on' : ''}" ${(p.t || []).length ? '' : 'disabled'}>Turbo: ${T[3]} di carburante</button>`;
    }
    h += `<div class="r">${p.tubo ? '<button id="resta">Resta sul tubo</button>' : ''}<button id="invia" class="ok" ${valido(n, piano) ? '' : 'disabled'}>Conferma</button></div>`;
  } else {
    const nl = lasers(n), ns = siluri(n);
    let ul = 0, us = 0; for (const k in mira) { ul += mira[k].laser; us += mira[k].siluro; }
    h += `<p><b>Laser ${ul} di ${nl}${ns ? `, siluri ${us} di ${ns}` : ''}</b></p>`;
    h += bers[sel].slice(0, 5).map((b) => { const div = ordine.includes(b.id) ? ordine.indexOf(b.id) : ordine.length; return `<p><b>${esc(b.nome)}</b>, a ${b.dist}</p><div class="r">${(ns ? ['laser', 'siluro'] : ['laser']).map((a) => { const s = b[a] > 12 ? 99 : b[a] + div, k = (mira[b.id] || {})[a] || 0, tot = a === 'laser' ? nl : ns, libero = tot - (a === 'laser' ? ul : us); return `<button data-a="${a}" data-b="${b.id}" class="${k ? 'on' : ''}" ${s > 12 || !tot || (!k && !libero) ? 'disabled' : ''}>${a === 'laser' ? 'Laser' : 'Siluro'} ${s > 12 ? 'no' : prob(s) + '%'}${k ? ' x' + k : ''}</button>`; }).join('')}</div>`; }).join('');
    h += `<button id="invia" class="ok">${Object.keys(mira).length ? 'Fuoco' : 'Non sparare'}</button>`;
  }
  app.innerHTML = h;
  radar(n);
  const su = (s, f) => app.querySelectorAll(s).forEach((e) => { e.onclick = () => { suona('clic'); f(e); disegna(); }; });
  su('[data-n]', (e) => { sel = e.dataset.n; azzera(); if (nave(sel).dove === 'tubo') { piano = 'AAA'; turbo = true; } });
  su('[data-m]', (e) => { piano += e.dataset.m; });
  su('[data-k]', (e) => { piano = e.dataset.k; });
  su('#via', () => { piano = piano.slice(0, -1); });
  su('#turbo', () => { turbo = !turbo; piano = ''; });
  su('#resta', () => { piano = ''; turbo = false; invia(); });
  su('[data-a]', (e) => assegna(e.dataset.b, e.dataset.a));
  su('#invia', invia);
}
function assegna(id, a) {
  const n = nave(sel), tot = a === 'laser' ? lasers(n) : siluri(n);
  let usati = 0; for (const k in mira) usati += mira[k][a];
  if (!mira[id]) { mira[id] = { laser: 0, siluro: 0 }; ordine.push(id); }
  if (usati < tot) mira[id][a]++; else mira[id][a] = 0;
  if (!mira[id].laser && !mira[id].siluro) { delete mira[id]; ordine = ordine.filter((x) => x !== id); }
}
function invia() {
  const n = nave(sel), tiri = [];
  for (const id of ordine) for (const a of ['laser', 'siluro']) for (let i = 0; i < mira[id][a]; i++) tiri.push({ a: id, arma: a });
  const o = S.fase === 'manovra' ? { piano, turbo: turbo || n.dove === 'tubo' } : { tiri };
  rete.push(`${RADICE}/${codice}/acts`, { s: rete.uid, k: 'ordine', v: JSON.stringify({ t: S.turno, f: S.fase, nave: sel, o }) });
  inviate.add(sel); sel = '';
}
function radar(n) { // solo i dintorni del caccia, con la prua sempre in alto
  const cv = document.getElementById('cv'), x = cv.getContext('2d'), R = 34, W = S.W || 21;
  const cen = (q1, r1) => [S3 * (q1 + r1 / 2) * R, 1.5 * r1 * R], [ox, oy] = cen(n.q, n.r), rot = -Math.PI / 2 - n.prua * Math.PI / 3;
  x.translate(cv.width / 2, cv.height * 0.72); x.rotate(rot); x.translate(-ox, -oy);
  const es = (q1, r1, r = R - 1) => { const [a, b] = cen(q1, r1); x.beginPath(); for (let k = 0; k < 6; k++) x.lineTo(a + r * Math.cos(Math.PI / 6 + k * Math.PI / 3), b + r * Math.sin(Math.PI / 6 + k * Math.PI / 3)); x.closePath(); };
  x.lineWidth = 1.5; x.strokeStyle = '#1f2a3d';
  for (let r = 0; r < H; r++) for (let c = 0; c < W; c++) { const q1 = c - (r - (r & 1)) / 2; if (Math.abs(q1 - n.q) + Math.abs(r - n.r) < 16) { es(q1, r); x.stroke(); } }
  for (const m of S.madri) if (m.viva) {
    for (const h of m.hex) { es(h[0], h[1]); x.fillStyle = COL[m.lato] + '33'; x.fill(); }
    for (const b of m.baie) for (const h of b.hex.slice(0, 3)) { es(h[0], h[1], R * 0.75); x.strokeStyle = '#7cc8ff'; x.lineWidth = 3; x.stroke(); }
    for (const t of m.torrette) if (t.laser > 0) { es(t.q, t.r, R * 0.4); x.fillStyle = COL[m.lato]; x.fill(); }
  }
  for (const c of S.rocce) { es(c[0], c[1], R * 0.75); x.fillStyle = '#6a6460'; x.fill(); }
  const fr = (q1, r1, d, col, pieno) => { const [a, b] = cen(q1, r1), t = d * Math.PI / 3; x.beginPath(); for (const [u, l] of [[0, 0.8], [2.5, 0.7], [Math.PI, 0.25], [-2.5, 0.7]]) x.lineTo(a + Math.cos(t + u) * R * l, b + Math.sin(t + u) * R * l); x.closePath(); x.lineWidth = 3; if (pieno) { x.fillStyle = col; x.fill(); } else { x.strokeStyle = col; x.stroke(); } };
  for (const o of S.navi) if (o.viva && o.dove !== 'hangar') fr(o.q, o.r, o.prua, COL[o.lato], true);
  if (S.fase === 'manovra') {
    const v = via(n, piano); x.strokeStyle = '#ffd166'; x.lineWidth = 5; x.beginPath(); for (const p of v) x.lineTo(...cen(p[0], p[1])); x.stroke();
    if (v.length > 1) fr(...v[v.length - 1], '#ffd166', false);
  } else {
    for (let d = 1; d < 12; d++) for (const l of [-1, 0, 1]) { const o = l ? DIR[(n.prua + l + 6) % 6] : [0, 0]; es(n.q + DIR[n.prua][0] * d + o[0], n.r + DIR[n.prua][1] * d + o[1], R * 0.95); x.fillStyle = '#ff5b4a14'; x.fill(); }
    for (const id of ordine) {
      const b = bers[sel].find((y) => y.id === id); if (!b) continue;
      const pq = posDi(id); x.strokeStyle = '#ff5b4a'; x.lineWidth = 4; x.beginPath(); x.moveTo(ox, oy); x.lineTo(...cen(pq[0], pq[1])); x.stroke(); es(pq[0], pq[1]); x.stroke();
    }
  }
  es(n.q, n.r); x.strokeStyle = '#ffd166'; x.lineWidth = 3; x.stroke();
}
function posDi(id) {
  if (id.startsWith('A:')) { const p = id.split(':'); return [+p[1], +p[2]]; }
  if (id.includes(':')) {
    const [m, u] = id.split(':'), md = S.madri.find((y) => y.id === m), i = +u.slice(1);
    if (u[0] === 'T') return [md.torrette[i].q, md.torrette[i].r];
    if (u[0] === 'U') return [md.tubi[i].q, md.tubi[i].r];
    return md.baie[i].hex[0];
  }
  const o = nave(id); return [o.q, o.r];
}
entra();
