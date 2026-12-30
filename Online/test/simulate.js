// Plays two real browsers against each other through a slowed-down, uneven, sometimes broken connection.
// Run with: node test/simulate.js   (needs Playwright)
const net = require('net'), path = require('path'), { spawn } = require('child_process');
const { chromium } = require(process.env.PLAYWRIGHT || 'playwright');
const shots = process.env.SHOTS, wait = ms => new Promise(r => setTimeout(r, ms));
let failed = 0;
const check = (ok, what) => { if (!ok) failed++; console.log((ok ? 'ok    ' : 'FAIL  ') + what); };

// A stand-in for the internet: passes everything on late, by an uneven amount, but in order
function internet(to, delay, jitter) {
  const lines = new Set(), late = { delay, jitter };
  const s = net.createServer(a => {
    const b = net.connect(to); lines.add(a); lines.add(b); a.setNoDelay(); b.setNoDelay();
    for (const [x, y] of [[a, b], [b, a]]) {
      let due = 0, busy = false; const queue = [];
      const run = () => { if (!queue.length) { busy = false; return; } busy = true; setTimeout(() => { while (queue.length && queue[0][0] <= performance.now() + .5) queue.shift()[1](); run(); }, Math.max(0, queue[0][0] - performance.now())); };
      const later = f => { due = Math.max(due, performance.now() + late.delay + Math.random() * late.jitter); queue.push([due, f]); if (!busy) run(); };
      x.on('data', d => later(() => y.destroyed || y.write(d)));
      x.on('end', () => later(() => y.end())); x.on('error', () => y.destroy()); x.on('close', () => { lines.delete(x); });
    }
  });
  return new Promise(r => s.listen(0, () => r({ port: s.address().port, late, cut: () => lines.forEach(l => l.destroy()), stop: () => { lines.forEach(l => l.destroy()); s.close(); } })));
}

async function room(browser, port, delay, jitter, sizes = [{ width: 852, height: 393 }, { width: 852, height: 393 }]) {
  const wires = await Promise.all([0, 1].map(() => internet(port, delay, jitter))), errors = [], pages = [];
  for (const i of [0, 1]) {
    const c = await browser.newContext({ viewport: sizes[i], deviceScaleFactor: shots ? 2 : 1 }), p = await c.newPage(); c.setDefaultTimeout(10000);
    p.on('pageerror', e => errors.push(e.message)); p.on('console', m => m.type() === 'error' && !/WebSocket/.test(m.text()) && errors.push(m.text()));
    pages.push(p);
  }
  const url = i => `http://localhost:${wires[i].port}/`;
  await pages[0].goto(url(0)); await pages[0].click('#friend'); await pages[0].click('button:text("Make a room")');
  await pages[0].waitForSelector('#online .code:visible');
  const code = await pages[0].textContent('#online .code');
  return { wires, errors, pages, code, url, state: () => Promise.all(pages.map(p => p.evaluate(() => playtest.net()))) };
}
async function fight(r, a, b, map) {
  const [p, q] = r.pages;
  await p.click(`#mapList button:nth-child(${map + 1})`); await p.click('#next');
  await q.waitForSelector('#me .tiles button:visible');
  await p.click(`#me .tiles button:nth-child(${a + 1})`); await q.click(`#me .tiles button:nth-child(${b + 1})`);
  await p.click('#go'); await q.click('#go');
  await Promise.all(r.pages.map(x => x.waitForFunction(() => playtest.net()?.match && playtest.net().info[0] > 5)));
}
// Real key presses, different for each person
async function mash(page, toward, ms, seed) {
  const end = Date.now() + ms, moves = ['KeyJ', 'KeyJ', 'KeyK', 'KeyU', 'KeyI', 'KeyL', 'ShiftLeft'], away = toward === 'KeyD' ? 'KeyA' : 'KeyD';
  const roll = n => (seed = seed * 48271 % 2147483647) % n;
  while (Date.now() < end) {
    const dir = [toward, toward, toward, away, 'KeyS', 'KeyW'][roll(6)], b = moves[roll(moves.length)];
    await page.keyboard.down(dir); await wait(30 + roll(60)); await page.keyboard.down(b); await wait(40 + roll(80)); await page.keyboard.up(b); await page.keyboard.up(dir);
  }
}
// The two browsers record a number for the whole fight once a second. Every one they share must match.
const compare = async pages => { const [a, b] = await Promise.all(pages.map(p => p.evaluate(() => [...playtest.checks]))), m = new Map(b); const both = a.filter(([f]) => m.has(f)); return { shared: both.length, same: both.filter(([f, v]) => m.get(f) === v).length }; };

// The same menus on phones: everything on screen, nothing overlapping the buttons
async function phones(browser, port) {
  for (const [name, w, h] of [['phone', 852, 393], ['small', 667, 375], ['upright', 390, 844]]) {
    const c = await browser.newContext({ viewport: { width: w, height: h }, hasTouch: true, isMobile: true, deviceScaleFactor: 2 }), p = await c.newPage(), q = await c.newPage(), at = `http://localhost:${port}/`;
    c.setDefaultTimeout(10000);
    await p.goto(at); await p.waitForSelector('#friend:visible'); const snap = async (x, n) => { if (shots) await x.screenshot({ path: `${shots}/ph_${name}_${n}.png` }); };
    await snap(p, 0); await p.tap('#friend'); await snap(p, 1); await p.tap('button:text("Make a room")'); await p.waitForSelector('#online .code:visible');
    await q.goto(at + '?room=' + await p.textContent('#online .code')); await q.waitForSelector('text=your friend is choosing'); await snap(q, 2);
    await p.tap('#next'); await q.waitForSelector('#go:visible'); await snap(q, 3);
    const out = await q.evaluate(() => [...document.querySelectorAll('button')].filter(b => b.offsetWidth).filter(b => { const r = b.getBoundingClientRect(); return r.left < 0 || r.top < 0 || r.right > innerWidth + 1 || r.bottom > innerHeight + 1; }).map(b => b.textContent));
    check(!out.length, `${name} ${w}x${h}: every button is on screen ${out}`);
    await c.close();
  }
}

(async () => {
  const only = process.argv[2];      // 'lag' or 'menus' runs half of it
  const port = 20000 + process.pid % 20000;
  const server = spawn('node', [path.join(__dirname, '../server.js')], { env: { ...process.env, PORT: port, COMEBACK_MS: 6000 }, stdio: ['ignore', 'pipe', 'inherit'] });
  await new Promise(r => server.stdout.once('data', r));
  const browser = await chromium.launch();
  try {
    // One pair of browsers at a time, so a busy computer can't be mistaken for a slow connection
    for (const [name, delay, jitter, a, b, map] of only === 'menus' ? [] : [['same city, 20 ms each way', 10, 4, 0, 5, 3], ['across the country, 45 ms each way', 21, 10, 3, 8, 5], ['another continent, 100 ms each way', 46, 15, 6, 7, 1]]) {
      const r = await room(browser, port, delay, jitter), [p, q] = r.pages;
      await q.goto(r.url(1) + '?room=' + r.code);
      await q.waitForSelector('#maps:visible');
      await fight(r, a, b, map);
      const t0 = Date.now(), f0 = (await r.state())[0].info[0];
      await Promise.all([mash(p, 'KeyD', 9000, 17), mash(q, 'KeyA', 9000, 29)]);
      const s = await r.state(), rate = (s[0].info[0] - f0) / (Date.now() - t0) * 1000, c = await compare(r.pages);
      const hp = await p.evaluate(() => [playtest.hud(3), playtest.hud(0)]);
      if (shots) { await p.screenshot({ path: `${shots}/net_${a}_left.png` }); await q.screenshot({ path: `${shots}/net_${a}_right.png` }); }
      console.log(`      ${name}: ${rate.toFixed(1)} frames a second, replayed ${s.map(x => (x.info[4] / x.info[0] * 60).toFixed(0)).join(' and ')} a second, longest correction ${s.map(x => x.info[5]).join(' and ')} frames, health ${hp.map(h => (h * 100).toFixed(0)).join('/')}`);
      check(c.shared >= 6 && c.same === c.shared && !s.some(x => x.bad), `${name}: both screens show the same fight (${c.same} of ${c.shared} checks match)`);
      check(rate > 55, `${name}: runs at full speed`);
      check(!r.errors.length, `${name}: no page errors ${r.errors.slice(0, 2)}`);

      if (a === 3) {
        r.wires[1].cut(); await wait(250);
        check(await p.isVisible('text=Waiting for your friend'), 'dropped connection: the other side is told');
        if (shots) await p.screenshot({ path: shots + '/net_wait.png' });
        await Promise.all(r.pages.map(x => x.waitForFunction(() => !playtest.net().panel, null, { timeout: 8000 })));
        const before = (await r.state())[1].info[0];
        await Promise.all([mash(p, 'KeyD', 3500, 5), mash(q, 'KeyA', 3500, 7)]);
        const after = await r.state(), d = await compare(r.pages);
        check(after[1].info[0] - before > 150 && after[0].id === 1, 'dropped connection: the same fight carries on');
        check(d.shared > c.shared && d.same === d.shared, `dropped connection: still the same fight (${d.same} of ${d.shared})`);
        await q.mouse.click(426, 24);        // Leave match
        await p.waitForFunction(() => !playtest.net().match);
        check(await p.isVisible('#go') && await q.isVisible('#go'), 'leaving a match takes both back to the fighters');
        await p.click('#back'); await fight(r, 1, 1, 6);
        await Promise.all([mash(p, 'KeyD', 2500, 3), mash(q, 'KeyA', 2500, 4)]);
        const e = await compare(r.pages); check(e.shared && e.same === e.shared && (await r.state())[1].id === 2, 'a second match works, with the same fighter on both sides');
        await q.close(); await p.waitForSelector('text=Your friend left', { timeout: 9000 });
        check(true, 'closing the page ends the room for the other person');
        await p.click('button:text("OK")'); await p.click('#next'); await p.click('#go'); await wait(300);
        check(await p.evaluate(() => !playtest.net() && playtest.hud(5) > 100), 'the computer opponent still works afterwards');
      }
      check(!r.errors.length, `${name}: still no page errors ${r.errors.slice(0, 2)}`);
      r.wires.forEach(w => w.stop()); await Promise.all(r.pages.map(x => x.context().close()));
    }
    if (only !== 'lag') { await phones(browser, port);
    // A whole match to the end, then a rematch
    const r = await room(browser, port, 15, 6), [p, q] = r.pages;
    if (shots) await p.screenshot({ path: shots + '/net_room.png' });
    await q.goto(r.url(1)); await q.click('#friend'); if (shots) await q.screenshot({ path: shots + '/net_join.png' });
    await q.fill('#online input', 'zzzzz'); await q.click('button:text-is("Join")'); check(await q.waitForSelector('text=no room with that code').then(() => true), 'a wrong code says so');
    await q.click('button:text("OK")'); await q.click('#friend'); await q.fill('#online input', r.code.toLowerCase()); await q.click('button:text-is("Join")'); await q.waitForSelector('text=your friend is choosing');
    if (shots) { await q.screenshot({ path: shots + '/net_guest.png' }); }
    await p.click('#next'); await q.waitForSelector('#go:visible'); await p.click('#me .tiles button:nth-child(2)'); await p.click('#go'); await wait(200); if (shots) await p.screenshot({ path: shots + '/net_lobby.png' }); await q.click('#go');
    await p.waitForFunction(() => playtest.net()?.match);
    const stop = Date.now() + 75000; let over = false, n = 0;
    await p.keyboard.down('KeyD'); await q.keyboard.down('KeyA');
    while (!over && Date.now() < stop) { n++; await p.keyboard.press('KeyU', { delay: 40 }); await wait(150); if (n % 8 === 0) over = await p.evaluate(() => playtest.hud(6) >= 8); }
    await p.keyboard.up('KeyD'); await q.keyboard.up('KeyA'); await wait(400);
    const end = await Promise.all(r.pages.map(x => x.evaluate(() => [playtest.hud(7), playtest.hud(8), playtest.hud(6)])));
    check(over && end[0].join() === end[1].join() && end[0][0] === 2, 'a match finishes with the same result on both screens');
    if (shots) { await p.screenshot({ path: shots + '/net_won.png' }); await q.screenshot({ path: shots + '/net_lost.png' }); }
    await p.click('#rematch'); await wait(300); check((await q.textContent('#rematch')).includes('Friend wants'), 'the other person sees the rematch request'); await q.click('#rematch');
    await Promise.all(r.pages.map(x => x.waitForFunction(() => playtest.net().id === 2 && playtest.net().info[0] > 60)));
    check(!r.errors.length, 'a rematch starts for both ' + r.errors.slice(0, 2));
    r.wires.forEach(w => w.stop()); }
  } catch (e) { failed++; console.log('FAIL  ' + e.message.split('\n').slice(0, 4).join(' ')); }
  await browser.close(); server.kill();
  console.log(failed ? failed + ' failed' : 'Everything passed'); process.exit(failed ? 1 : 0);
})();
