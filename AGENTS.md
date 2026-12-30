# Kunkwan HSK — dev notes

Single-file PWA (`index.html`) + Flutter app (`mobile/`). Vocab data is embedded in `index.html` (HSK1 `khsk1`, HSK2 `khsk2` storage buckets).

## Verify

- PWA: serve root over http, then run each `node tools/<name>.test.js <base url>` (needs `puppeteer-core` and Chrome).
- Flutter: `cd mobile && dart analyze lib test && flutter test`
- Layout stress: `tools/_break.js`-style scripts (write temp scripts outside `tools/_*` — that pattern is gitignored but read-blocked).

## Service worker

Bump `VERSION` in `sw.js` whenever the app shell or `index.html` behavior changes.

Bump it too when rebuilding `app/` (the deployed Flutter web build): the root service worker serves `/app/` cache-first, so returning visitors otherwise keep the old `main.dart.js`. Build with `flutter build web --release --base-href /hsk2-vocab-app/app/` and copy the output without `*.symbols`. In Git Bash, set `MSYS_NO_PATHCONV=1`.

## PWA UI

- Same look as the Flutter app. The CSS variables at the top of `index.html` mirror `mobile/lib/ui/theme.dart`; change both together. No raw colors in markup or JS.
- Icons and the mascot are one inline SVG sprite at the top of `<body>`. Render them with `ic('name')` and `bao('happy')`; a new icon needs a `<symbol id="i-name">` (Material Icons, rounded).
- Emoji only as content: story cast, podcast covers, badges.
- "Memorized" is a filter of the Words screen. `switchScreen('known')` still works for old saved state.
- `icons/icon-*.png` are copies of `mobile/web/icons`; copy them again after re-rendering the mascot.

## Checkpoint clips

- A unit with an entry in `assets/data/clips_hsk2.json` gets Words, Clip and Check stages before its checkpoint test. Units without one go straight to the test. PWA only.
- A key with a number, such as `waktu_3`, is a path video: it sits after lesson 3 of that unit, uses only words from the lessons before it, and ends after Check. It does not change the checkpoint. Watched path videos are kept in `S.cp`.
- The Videos page (`screenClips`, from Exercises or the sidebar) lists the same clips and skips the Words and Test stages.
- Videos are 16:9 720p H.264 in `assets/video/`, 15 to 45 seconds (Flow makes at most 15 at a time; join the parts), with no text in the picture, each with a 640px `.jpg` still of the same name. `t` is a line's start and end in seconds: put both in the pauses around the speech (`ffmpeg -af silencedetect=noise=-32dB:d=0.15`).
- Every group of 3 lessons gets a path video. New ones have 15 lines in three parts, at most 33 hanzi per part, on one topic: each line answers the line before it. Scripts are in `docs/clip_scripts_hsk2.md`.
- `words` are vocab ids from that unit, and each must be spoken and marked in a line. `UNITS[n].lessons` holds positions in `vocab`, not ids: read a lesson's words as `vocab[i]`. `node tools/clip.test.js <base url>` checks the data and the player.
- Check the spoken lines with `node tools/clip_speech.js <unit key> <base url>` before publishing: Flow says some words wrong (信用卡 failed in every take, even with pinyin in the prompt). Change the sentence rather than retrying the same one.
- New clips are made with Remotion in `video/` and cost no Flow credits. Start from the classroom picture in Flow (0 credits) and change only the surroundings, so both faces stay in the same place. Save the result as 1920x1080 JPG in `video/public/<key>/base.jpg` (not in git), plus `raise.jpg` if the panda needs a pose (the same picture with only the panda changed; the right half is shown).
- `python reuse_faces.py <key>` then makes the mouth, blink and worried pictures from `sekolah_3`, matched to the new light. It stops if a face moved. For other characters or positions, draw all seven pictures (`base`, `small`, `wide`, `blink`, `worry`, `raise`, `write`) and check the positions in `src/shader.js` and `SHOTS` in `src/Scene.jsx`.
- Then `cd video && npm install`, write `scenes/<key>.json`, run `python prepare.py <key> 0.95` (Windows voices, prints each line's times; these voices blur a lone first syllable such as 懂了 or 想，, so put 我 before it), add the key to `src/index.jsx`, and run `npx remotion render <key with a dash> ../assets/video/<file>.mp4`.
- The first five clips were made in Google Flow: 360p draft, then the 720p upscale, both from the same reference image so the characters stay the same.

## Mobile UI

- Tokens, radii, text styles and `motion(context, ms)` live in `mobile/lib/ui/theme.dart`; read colors with `context.c`. Shared widgets are in `kit.dart`. No raw colors or durations in screens.
- One coral accent, always with dark text on it (white on coral fails contrast). Material rounded icons in the chrome; emoji only as content (story cast, achievements).
- The mascot (`mascot.dart`) is drawn in code. After changing it, re-render the launcher and web icons: `cd mobile && flutter test tool/icons_test.dart`.
- Screens scroll behind the floating navigation bar: pad lists with `MediaQuery.paddingOf(context).bottom + 16`.
- Daily goal and onboarding flags are device-only prefs. Keep them out of `AppState.payload()`, which is shared with the PWA.
- `mobile/test/redesign_test.dart` renders every screen at 360x640 and 390x844, light and dark, text scale 1.0 and 1.3, and fails on overflow.

## Stickers (fun-isometric)

- Sources: `stickers/icons.ts` (4 icons: loupe, sprout, medal, tile) on the kit runtime `stickers/fun.ts` + `stickers/motions.ts`.
- Rebuild web bundle: `npx esbuild stickers/icons.ts --bundle --format=esm --outfile=stickers/stickers.js`
- Re-export Flutter sprite sheets: `node tools/fi/fiexport.js` → `mobile/assets/stickers/*.png` (160px cells, every 4th frame = 15fps). Update `frames`/`stillFrame` in `mobile/lib/ui/fi_sticker.dart` if icons change.
- Web usage: `<canvas class="fi" data-icon="loupe" aria-hidden="true">` + `FI.mount(root)`; `data-once="1"` for play-once. Flutter usage: `FiSticker.loupe()` / `.sprout()` / `.tile()` / `.medal()` (honors `disableAnimations`).
- Attribution required: "Made with fun-isometric by Kelvin Adithya (x.com/KelvinAdithya), heavily inspired by Slush (slush.app), more at skills.klvn.dev/fun-isometric."
