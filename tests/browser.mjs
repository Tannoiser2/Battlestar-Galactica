// Schermo che ospita + un telefono + un secondo computer, collegati con la rete "locale" (stesso browser).
// PW=.../playwright-core CHROME=/usr/bin/google-chrome node tests/browser.mjs build/web /tmp/web 150
import { createRequire } from 'module';
import http from 'http'; import fs from 'fs'; import path from 'path';
const { chromium } = createRequire(import.meta.url)(process.env.PW || 'playwright');
const dir = path.resolve(process.argv[2]), out = process.argv[3], DUR = +process.argv[4] * 1000; fs.mkdirSync(out, { recursive: true });
const tipi = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.css': 'text/css', '.ttf': 'font/ttf', '.png': 'image/png' };
http.createServer((q, r) => { const f = path.join(dir, q.url.split('?')[0]); if (!fs.existsSync(f)) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'Content-Type': tipi[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(r); }).listen(8765);
const b = await chromium.launch({ executablePath: process.env.CHROME, args: ['--no-sandbox', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const ctx = await b.newContext(), err = []; let codice = '', robot = 0;
const apri = async (n, w, h) => { const p = await ctx.newPage(); await p.setViewportSize({ width: w, height: h }); p.on('pageerror', (e) => err.push(n + ': ' + e)); p.on('console', (m) => { const t = m.text(); const k = /STANZA (\w{4})/.exec(t); if (k) codice = k[1]; if (/ROBOT/.test(t)) robot++; if (/SCRIPT ERROR|ERROR:/.test(t)) err.push(n + ': ' + t); }); return p; };
const U = 'http://localhost:8765/';
const tv = await apri('tv', 960, 540); await tv.goto(U + 'index.html?rete=locale&stanza=1');
for (let i = 0; i < 90 && !codice; i++) await tv.waitForTimeout(1000);
console.log('stanza', codice);
const tel = await apri('telefono', 390, 780); await tel.goto(U + `telefono.html?s=${codice}&rete=locale`);
await tel.fill('#nome', 'Marco'); await tel.click('#entra'); await tel.waitForTimeout(1500);
const osp = await apri('ospite', 960, 540); await osp.goto(U + `index.html?rete=locale&entra=${codice}&nome=Anna&robot=1`);
await osp.waitForTimeout(25000);
await tv.screenshot({ path: out + '/1_stanza.png' });
await tv.mouse.click(346, 202); await tv.waitForTimeout(1500);  // il caccia «Tu» passa a un altro comando
await tv.screenshot({ path: out + '/2_stanza.png' });
await tv.mouse.click(871, 511); await tv.waitForTimeout(4000);  // decollo
await tv.screenshot({ path: out + '/3_tv.png' });
const t0 = Date.now(); let man = 0, spari = 0, f1 = 0, f2 = 0;
while (Date.now() - t0 < DUR) try {
  await tel.waitForTimeout(700);
  const pad = await tel.$$('[data-m]:not([disabled])');
  if (await tel.$('.pad')) {
    if (pad.length) await pad[Math.min(1, pad.length - 1)].click();
    if (!f1++) await tel.screenshot({ path: out + '/4_tel_manovra.png' });
    const ok = await tel.$('#invia:not([disabled])'); if (ok) { await ok.click(); man++; }
  } else if (await tel.$('#invia')) { if (!f2++) await tel.screenshot({ path: out + '/5_tel_fuoco.png' }); await tel.click('#invia', { timeout: 3000 }); spari++; }
} catch (e) { if (!/not attached|Timeout/.test(e)) throw e; }
for (const [n, p] of [['6_tv', tv], ['7_ospite', osp], ['8_tel', tel]]) await p.screenshot({ path: `${out}/${n}.png` });
console.log('manovre', man, 'fuochi', spari, 'mosse ospite', robot, 'errori', err.length, err.slice(0, 8).join('\n'));
await b.close(); process.exit(0);
