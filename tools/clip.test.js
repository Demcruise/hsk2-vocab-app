// Tests for clips: clip data, intro buttons, words -> clip -> check -> test flow, path videos,
// stopping at the end of a line, line controls, a clip that fails to load, the Videos
// page, and units without a clip staying unchanged.
//
// Usage: serve the repo root over http, then
//   node tools/clip.test.js [baseUrl]
const puppeteer = require('puppeteer-core');

const BASE = process.argv[2] || 'http://localhost:8734/';
const CHROME = process.env.CHROME_PATH || 'C:/Program Files/Google/Chrome/Application/chrome.exe';

let pass = 0, fail = 0;
const ok = (n, c, x = '') => { if (c) { pass++; console.log('  PASS', n, x); } else { fail++; console.log('  FAIL', n, x); } };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  const browser = await puppeteer.launch({ executablePath: CHROME, headless: 'new', args: ['--no-sandbox'] });
  const page = await browser.newPage();
  const errors = []; page.on('pageerror', (e) => errors.push(e.message));
  await page.setViewport({ width: 360, height: 640 });
  await page.goto(BASE, { waitUntil: 'networkidle2' });
  await page.evaluate(() => { localStorage.clear(); localStorage.setItem('khsk2-onboarded', '1'); });
  await page.reload({ waitUntil: 'networkidle2' }); await sleep(800);

  const until = async (fn, ms = 15000) => { for (const t = Date.now(); Date.now() - t < ms; await sleep(50)) if (await page.evaluate(fn)) return true; return false; };
  const vid = () => page.evaluate(() => { const v = document.getElementById('clVideo'); return { t: v.currentTime, paused: v.paused, rate: v.playbackRate, i: CL && CL.i, line: CL && CL.c.lines[CL.i].t, dur: v.duration }; });
  const click = (sel) => page.evaluate((s) => document.querySelector(s).click(), sel);
  const text = (sel) => page.evaluate((s) => document.querySelector(s).textContent, sel);
  const noOverflow = () => page.evaluate(() => { const b = document.querySelector('#clipView .stv-body'); return b.scrollWidth <= b.clientWidth && document.documentElement.scrollWidth <= document.documentElement.clientWidth; });

  console.log('=== data ===');
  const bad = await page.evaluate(async () => {
    const out = [], clips = await loadClips();
    for (const [key, c] of Object.entries(clips)) {
      const [unit, after] = key.split('_'), ui = UNITS.findIndex((u) => u.key === unit);
      if (ui < 0) { out.push(key + ': no such unit'); continue; }
      if (after) {
        const taught = UNITS[ui].lessons.slice(0, +after).flat().map((i) => vocab[i].id);
        if (!UNITS[ui].lessons[after - 1] || c.words.some((id) => !taught.includes(id))) out.push(key + ': word from a later lesson');
      }
      const words = c.words.map((id) => unitWords(ui).find((v) => v.id === id));
      if (words.some((w) => !w)) out.push(key + ': word not in unit');
      const hz = words.filter(Boolean).map((w) => w.hanzi);
      const v = document.createElement('video'); v.src = c.video;
      const dur = await new Promise((r) => { v.onloadedmetadata = () => r(v.duration); v.onerror = () => r(0); });
      let prev = 0; const seen = new Set();
      c.lines.forEach((l, i) => {
        if (!(l.t[0] >= prev && l.t[1] > l.t[0] && l.t[1] <= dur)) out.push(key + ' line ' + (i + 1) + ': bad time');
        prev = l.t[1];
        if (!c.cast[l.who]) out.push(key + ' line ' + (i + 1) + ': unknown speaker');
        l.w.forEach((w) => {
          if (w[1] && w[1].split(' ').length !== [...w[0]].length) out.push(w[0] + ': pinyin count');
          if (!w[1] && /[一-鿿]/.test(w[0])) out.push(w[0] + ': no pinyin');
          if (w[2]) { seen.add(w[0]); if (!hz.includes(w[0])) out.push(w[0] + ': marked but not a clip word'); }
        });
      });
      hz.forEach((h) => { if (!seen.has(h)) out.push(h + ': never said'); });
      if (new Set(words.map((w) => shortMeaning(w.meaning))).size !== hz.length) out.push(key + ': two words share a meaning');
    }
    return { out, n: Object.keys(clips).length };
  });
  ok('clip data is consistent', bad.n > 0 && bad.out.length === 0, bad.out.join('; '));

  console.log('=== intro ===');
  const intro = async (kind, ui) => { await page.evaluate((k, u) => openExamIntro(k, u), kind, ui); await sleep(100); return page.evaluate(() => { const r = { clip: !document.getElementById('eiClip').classList.contains('hidden'), start: document.getElementById('eiStart').textContent, pri: document.getElementById('eiStart').classList.contains('pri') }; closeExamIntro(); return r; }); };
  const at = await page.evaluate(() => UNITS.findIndex((u) => CLIPS[u.key]));
  const other = await page.evaluate(() => UNITS.findIndex((u) => !CLIPS[u.key]));
  const a = await intro('cp', at), b = await intro('cp', other), c = await intro('jump', at);
  ok('unit with a clip offers clip and skip', a.clip && a.start === 'Skip to test' && !a.pri, JSON.stringify(a));
  ok('unit without a clip is unchanged', !b.clip && b.start === 'Start' && b.pri, JSON.stringify(b));
  ok('jump test is unchanged', !c.clip && c.start === 'Start' && c.pri, JSON.stringify(c));
  await page.evaluate((u) => openExamIntro('cp', u), at); await sleep(150);
  ok('focus lands on the main button', await page.evaluate(() => document.activeElement.id === 'eiClip'));
  await click('#eiStart'); await sleep(200);
  ok('skip goes straight to the test', await page.evaluate(() => S.qExam && S.qExam.kind === 'cp' && !CL));

  console.log('=== words and clip ===');
  const xp = await page.evaluate(() => S.xp);
  await page.evaluate((u) => { switchScreen('learn'); openExamIntro('cp', u); }, at); await sleep(100); await click('#eiClip');
  ok('words stage lists the clip words', await page.evaluate(() => document.querySelectorAll('#clBody .clp-row').length === CL.c.words.length));
  ok('no sideways scroll on words', await noOverflow());
  await until(() => !!CL.url); await click('#clNext');
  ok('clip starts on line 1', await until(() => !document.getElementById('clVideo').paused) && (await text('#clNum')) === '1 / 7');
  ok('no sideways scroll on clip', await noOverflow());
  await until(() => document.getElementById('clVideo').paused);
  let v = await vid();
  ok('stops at the end of the line', v.i === 0 && v.t >= v.line[1] - 0.05 && v.t < v.line[1] + 0.25, JSON.stringify(v));
  ok('button turns into Replay', /Replay/.test(await text('#clPlayBtn')) && await page.evaluate(() => document.getElementById('clPrev').disabled));
  await click('#clFwd'); await sleep(250); v = await vid();
  ok('next line starts at its own time', v.i === 1 && v.t >= v.line[0] - 0.05 && v.t < v.line[1], JSON.stringify(v));
  await click('#clPlayBtn'); await sleep(100); const held = await vid(); await sleep(200);
  ok('pause holds the position', held.paused && (await vid()).t === held.t);
  await click('#clPrev'); await sleep(150);
  ok('previous goes back', (await vid()).i === 0);
  await click('[data-k="slow"]');
  ok('slow plays at 0.6', (await vid()).rate === 0.6);
  await click('[data-k="slow"]'); await click('[data-k="loop"]'); await click('[data-i="2"]');
  await sleep(1800); v = await vid();
  ok('loop repeats the same line', v.i === 2 && !v.paused && v.t <= v.line[1] + 0.25, JSON.stringify(v));
  await click('[data-k="loop"]'); await click('[data-k="py"]'); await click('[data-k="en"]');
  ok('pinyin and English can be hidden', await page.evaluate(() => getComputedStyle(document.querySelector('#clHz rt')).visibility === 'hidden' && document.getElementById('clEn').textContent === ''));
  await click('[data-i="6"]'); await sleep(100);
  ok('last line has no next', await page.evaluate(() => document.getElementById('clFwd').disabled) && (await text('#clNum')) === '7 / 7');
  ok('touch targets are at least 44px', await page.evaluate(() => [...document.querySelectorAll('#clipView button')].filter((x) => x.offsetParent).every((x) => x.offsetHeight >= 44)));

  console.log('=== check ===');
  await click('#clNext'); await sleep(200);
  const kinds = [];
  for (let q = 0; q < 4; q++) {
    kinds.push(await text('#clBody .clp-meta span'));
    const r = await page.evaluate(() => {
      const cur = CL.qs[CL.q], btns = [...document.querySelectorAll('#clBody .stv-opt')], nx = document.getElementById('clNext');
      const leak = cur.li !== undefined && document.getElementById('clHz').textContent.includes(cur.ans);
      const before = nx.disabled; btns[cur.opts.findIndex((o) => o !== cur.ans)].click();
      const wrong = nx.disabled; btns[cur.opts.indexOf(cur.ans)].click();
      return { ok: before && wrong && !nx.disabled && !leak && new Set(cur.opts).size === cur.opts.length && cur.opts.length >= 2, opts: cur.opts };
    });
    ok('question ' + (q + 1) + ': only the right answer unlocks Next', r.ok && await noOverflow(), JSON.stringify(r));
    if (q < 3) { await click('#clNext'); await sleep(150); }
  }
  ok('two listening, one meaning, one true or false', kinds.join('|') === 'Listen and fill the gap|Listen and fill the gap|What does it mean?|True or false?', kinds.join('|'));
  ok('the check gives no XP', await page.evaluate((x) => S.xp === x, xp));
  await click('#clNext'); await sleep(300);
  ok('then the usual checkpoint test starts', await page.evaluate((u) => S.qExam && S.qExam.kind === 'cp' && S.qExam.ui === u && !CL && !document.getElementById('clipView').classList.contains('open') && document.body.style.overflow === '', at));

  console.log('=== path video ===');
  await page.evaluate(() => switchScreen('learn')); await sleep(100);
  const order = await page.evaluate(() => [...document.querySelectorAll('#learnPath .unit')].map((s) => [...s.querySelectorAll('.node-wrap button')].map((b) => b.dataset.cl || (b.dataset.lp ? 'lesson' : '')).join()).filter((s) => /_/.test(s)));
  const keys = await page.evaluate(() => Object.keys(CLIPS).filter((k) => k.includes('_')));
  ok('each path video follows its lesson', keys.length > 0 && keys.every((k) => { const row = order.map((s) => s.split(',')).find((s) => s.includes(k)); return row && row.slice(0, row.indexOf(k)).filter((x) => x === 'lesson').length === +k.split('_')[1]; }), order.join(' | '));
  ok('no sideways scroll on the path', await page.evaluate(() => document.documentElement.scrollWidth <= document.documentElement.clientWidth));
  const done = await page.evaluate(() => JSON.stringify([S.ld, S.xp]));
  await click('[data-cl]'); await sleep(100);
  ok('path video starts with its words and has no Test step', (await text('#clSteps')) === 'WordsClipCheck' && await page.evaluate(() => document.querySelectorAll('#clBody .clp-row').length === CL.c.words.length) && await noOverflow());
  await until(() => !!CL.url); await click('#clNext'); await sleep(150); ok('no sideways scroll on a long line', await page.evaluate(() => { clPlay(7); return true; }) && await noOverflow());
  await click('#clNext'); await sleep(150);
  for (let q = 0; q < 4; q++) {
    await page.evaluate(() => { const c = CL.qs[CL.q]; document.querySelectorAll('#clBody .stv-opt')[c.opts.indexOf(c.ans)].click(); });
    await click('#clNext'); await sleep(100);
  }
  ok('Finish marks only the video as watched', await page.evaluate((d) => !CL && document.querySelector('[data-cl]').classList.contains('passed') && JSON.stringify([S.ld, S.xp]) === d, done));
  await page.reload({ waitUntil: 'networkidle2' }); await sleep(600);
  ok('watched survives a reload', await until(() => { const b = document.querySelector('[data-cl]'); return !!b && b.classList.contains('passed'); }));

  console.log('=== videos page ===');
  await page.evaluate(() => switchScreen('quiz')); await sleep(100);
  await page.evaluate(() => [...document.querySelectorAll('#quizPicker .qp-tile')].find((t) => /Videos/.test(t.textContent)).click()); await sleep(200);
  ok('Exercises leads to the Videos page', await page.evaluate(() => document.getElementById('screenClips').classList.contains('active') && document.querySelector('.bottom-nav .active').dataset.screen === 'quiz' && document.querySelector('.sb-item.active').dataset.screen === 'clips'));
  ok('one tile per clip, each with a picture', await until(() => { const t = [...document.querySelectorAll('.vid-tile img')]; t.forEach((i) => { i.loading = 'eager'; }); return t.length === Object.keys(CLIPS).length && t.every((i) => i.complete && i.naturalWidth > 0); }));
  ok('no sideways scroll on Videos', await page.evaluate(() => document.documentElement.scrollWidth <= document.documentElement.clientWidth));
  await click('.vid-tile');
  ok('tile starts the clip directly, without a Test step', await until(() => !document.getElementById('clVideo').paused) && (await text('#clSteps')) === 'ClipCheck');
  await click('#clNext'); await sleep(150);
  for (let q = 0; q < 4; q++) {
    await page.evaluate(() => { const c = CL.qs[CL.q]; document.querySelectorAll('#clBody .stv-opt')[c.opts.indexOf(c.ans)].click(); });
    if (q === 3) ok('last button is Finish', (await text('#clNext')) === 'Finish');
    await click('#clNext'); await sleep(100);
  }
  ok('Finish returns to the Videos page, no test', await page.evaluate(() => !CL && S.screen === 'clips' && document.getElementById('screenClips').classList.contains('active')));
  await page.reload({ waitUntil: 'networkidle2' }); await sleep(600);
  ok('reload stays on the Videos page', await until(() => S.screen === 'clips' && !!document.querySelector('.vid-tile')));

  await page.evaluate(async () => { const c = await caches.open((await caches.keys())[0]); await c.put('assets/data/clips_hsk2.json', new Response('{}')); });
  await page.reload({ waitUntil: 'networkidle2' }); await sleep(600);
  ok('an old saved video list is not shown', await until(() => !!navigator.serviceWorker.controller && !!document.querySelector('.vid-tile'), 3000));

  console.log('=== clip fails to load, close ===');
  await page.evaluate((u) => { switchScreen('learn'); window._f = fetch; window.fetch = (x, o) => /\.mp4/.test(x) ? Promise.reject(new Error('offline')) : _f(x, o); openClip(u, UNITS[u].key); }, at);
  await sleep(100); await click('#clNext'); await sleep(100);
  ok('shows a message and a way to the test', /could not be loaded/.test(await text('#clBody')) && (await text('#clNext')) === 'Go to test');
  await page.evaluate(() => { window.fetch = _f; clRetry(); });
  ok('Try again recovers', await until(() => !!CL.url && !document.getElementById('clVideo').paused));
  await page.keyboard.press('Escape'); await sleep(100);
  ok('Escape closes and stops the clip', await page.evaluate(() => !CL && document.getElementById('clVideo').paused && !document.getElementById('clipView').classList.contains('open')));
  await page.evaluate(() => { LEVEL = 'hsk1'; }); // loadClips() reads only the level
  ok('HSK 1 has no clips', await page.evaluate(async () => Object.keys(await loadClips()).length === 0));
  await page.evaluate(() => { switchScreen('clips'); }); await sleep(100);
  ok('HSK 1 shows an empty Videos page', /No videos yet/.test(await text('#vidGrid')));

  ok('no page errors', errors.length === 0, errors.join(' | '));
  await browser.close();
  console.log(`\nRESULT: ${pass} passed, ${fail} failed`);
  process.exit(fail ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
