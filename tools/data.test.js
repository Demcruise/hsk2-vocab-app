// Checks the HSK 2 content: every copy in step, clean characters, usable sentences.
// Run: node tools/data.test.js
const fs = require('fs'), path = require('path'), { isDeepStrictEqual: eq } = require('util');
const read = p => fs.readFileSync(path.join(__dirname, '..', p), 'utf8');
const json = p => JSON.parse(read(p));
const html = read('index.html');
const embedded = n => JSON.parse(html.match(new RegExp(`^const ${n}\\s*=\\s*(.*?);?\\s*$`, 'm'))[1]);
const V = embedded('VOCAB_DATA'), H = embedded('HANZI_DATA'), R = embedded('RADICALS_DATA');
const noTopic = a => a.map(({ topic, ...w }) => w);
let failed = 0;
const check = (name, bad) => {
  if (bad.length) { failed++; console.log('  FAIL', name, JSON.stringify(bad.slice(0, 5))); }
  else console.log('  PASS', name);
};
const copies = [];
for (const d of ['mobile/assets/data', 'app/assets/assets/data']) {
  if (!eq(noTopic(json(`${d}/vocab.json`)), noTopic(V))) copies.push(`${d}/vocab.json`);
  if (!eq(json(`${d}/hanzi.json`), H)) copies.push(`${d}/hanzi.json`);
  if (!eq(json(`${d}/radicals.json`), R)) copies.push(`${d}/radicals.json`);
}
if (!eq(noTopic(json('vocab_data.json').vocab), noTopic(V))) copies.push('vocab_data.json');
check('all copies of the HSK 2 data are identical', copies);
check('each word has 3 different sentences that contain it', V.filter(w =>
  new Set(w.sentences.map(s => s[0])).size !== 3 || w.sentences.some(s => !s[0].includes(w.hanzi))).map(w => w.hanzi));
check('hanzi and pinyin sentences end with punctuation', V.filter(w =>
  w.sentences.some(s => !/[。！？]$/.test(s[0]) || !/[.!?]$/.test(s[1]))).map(w => w.hanzi));
check('no look-alike radical code points or ligatures',
  JSON.stringify([V, H, R]).match(/[\u2F00-\u2FDF\uFB00-\uFB06]/g) || []);
const used = V.flatMap(w => [w.hanzi, ...w.sentences.map(s => s[0])]).join('').match(/[\u4E00-\u9FFF]/g);
check('every character used has a complete entry', [...new Set(used)].filter(c => !H[c] || H[c].length !== 5 || !H[c].every(Boolean)));
process.exit(failed ? 1 : 0);
