"""Turn scenes/<key>.json into public/<key>/voice.wav and timing.json.

usage: python prepare.py <key> [gap seconds]
Voices are the Mandarin ones built into Windows, so this runs on Windows only.
"""
import json, subprocess, sys, tempfile, wave
from pathlib import Path
import numpy as np

HERE, FPS, LEAD, TAIL = Path(__file__).parent, 24, 0.5, 0.8
VOICE = {"mei": ("Yaoyao", 0.8, 1.12), "lin": ("Kangkang", 0.8, 0.95)}  # name, rate, pitch

key, gap = sys.argv[1], float(sys.argv[2]) if len(sys.argv) > 2 else 0.6
lines = json.loads((HERE / f"scenes/{key}.json").read_text("utf8"))["lines"]
out = HERE / "public" / key
with tempfile.TemporaryDirectory() as tmp:
    jobs = [dict(id=f"{i:02}", text=l["text"], voice=VOICE[l["who"]][0], rate=VOICE[l["who"]][1], pitch=VOICE[l["who"]][2]) for i, l in enumerate(lines)]
    (Path(tmp) / "in.json").write_text(json.dumps(jobs, ensure_ascii=False), "utf8")
    subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(HERE / "voice.ps1"), "-Json", str(Path(tmp) / "in.json"), "-Out", tmp], check=True)
    clips = []
    for j in jobs:
        with wave.open(f"{tmp}/{j['id']}.wav") as w:
            rate, a = w.getframerate(), np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768
        loud = np.flatnonzero(np.abs(a) > 0.01)
        a = a[max(0, loud[0] - rate // 50): loud[-1] + rate // 12]
        clips.append(a * 0.15 / np.sqrt(np.mean(a[np.abs(a) > 0.01] ** 2)))  # same loudness for both voices

track, t, times = [np.zeros(int(LEAD * rate))], LEAD, []
for a in clips:
    times.append([round(t, 3), round(t + len(a) / rate, 3)])
    track += [a, np.zeros(int(gap * rate))]
    t = sum(map(len, track)) / rate
track.append(np.zeros(int(max(0, TAIL - gap) * rate)))
audio = np.clip(np.concatenate(track), -0.98, 0.98)
with wave.open(str(out / "voice.wav"), "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes((audio * 32767).astype("<i2").tobytes())

# Mouth shape per frame from loudness: 0 closed, 1 small, 2 wide.
n, mouth = int(np.ceil(len(audio) / rate * FPS)), []
for f in range(n):
    a = audio[int(f / FPS * rate): int((f + 1) / FPS * rate)]
    level = np.sqrt(np.mean(a ** 2)) if len(a) else 0
    mouth.append(0 if level < 0.03 else 1 if level < 0.142 else 2)
for f in range(1, n - 1):  # no single-frame flicker
    if mouth[f - 1] == mouth[f + 1] != mouth[f]:
        mouth[f] = mouth[f - 1]
(out / "timing.json").write_text(json.dumps(dict(fps=FPS, frames=n, times=times, mouth=mouth)), "utf8")
print(f"{key}: {n / FPS:.1f} s, mouth shapes {[mouth.count(i) for i in range(3)]}")
for l, s in zip(lines, times):
    print(s, l["who"], l["text"])
