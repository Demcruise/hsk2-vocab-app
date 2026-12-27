// Reads each line of a clip back with Chrome's speech recognition and compares it with the
// script, because generated videos can mispronounce a word. A line marked CHECK needs a
// listener: numbers and homophones (100, 舞剑) are also reported.
// The clip's audio is sent to Google's speech service, so this needs internet access.
//
// Usage: serve the repo root over http, then
//   node tools/clip_speech.js <unit key> [baseUrl]
const puppeteer = require('puppeteer-core');

const KEY = process.argv[2];
const BASE = process.argv[3] || 'http://localhost:8734/';
const CHROME = process.env.CHROME_PATH || 'C:/Program Files/Google/Chrome/Application/chrome.exe';

(async () => {
  const browser = await puppeteer.launch({ executablePath: CHROME, headless: 'new', args: ['--no-sandbox'] });
  const page = await browser.newPage();
  await page.goto(BASE, { waitUntil: 'networkidle2' });
  const rows = await page.evaluate(async (key) => {
    const clip = (await (await fetch('assets/data/clips_hsk2.json')).json())[key];
    const ctx = new AudioContext(); await ctx.resume();
    const buf = await ctx.decodeAudioData(await (await fetch(clip.video)).arrayBuffer());
    const hear = ([from, to]) => new Promise((resolve) => {
      const out = ctx.createMediaStreamDestination(), src = ctx.createBufferSource(), rec = new webkitSpeechRecognition(), heard = [];
      src.buffer = buf; src.connect(out);
      rec.lang = 'zh-CN'; rec.continuous = true;
      rec.onresult = (e) => { heard.length = 0; for (const r of e.results) heard.push(r[0].transcript); };
      rec.onerror = (e) => heard.push('error: ' + e.error);
      rec.onend = () => resolve(heard.join(''));
      rec.start(out.stream.getAudioTracks()[0]);
      src.start(ctx.currentTime + 0.6, from, to - from);
      setTimeout(() => rec.stop(), (to - from + 1.6) * 1000);
    });
    const res = [];
    for (const l of clip.lines) res.push([l.w.map((w) => w[0]).join('').replace(/[，。！？]/g, ''), await hear(l.t)]);
    return res;
  }, KEY);
  rows.forEach(([want, got], i) => console.log(want === got.replace(/\s/g, '') ? 'ok   ' : 'CHECK', i + 1, want, '| heard:', got));
  await browser.close();
  process.exit(0);
})().catch((e) => { console.error(e); process.exit(1); });
