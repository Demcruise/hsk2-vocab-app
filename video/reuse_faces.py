"""Make the face pictures of a new scene from an earlier scene's, so only its background is drawn anew.

usage: python reuse_faces.py <new key> [from key, default sekolah_3]
Needs public/<new key>/base.jpg: the earlier base picture with only the surroundings edited,
so both faces are in the same place. Writes small, wide, blink and worry; copies base for a missing raise or write.
"""
import shutil, sys
from pathlib import Path
import numpy as np
from PIL import Image

PUB = Path(__file__).parent / "public"
new, old = PUB / sys.argv[1], PUB / (sys.argv[2] if len(sys.argv) > 2 else "sekolah_3")
FACES = [(345, 270, 560, 425), (705, 195, 930, 385)]  # rabbit, panda, in 1280x720 pixels

load = lambda p: np.asarray(Image.open(p).convert("RGB")).astype(float)
def soft(a):  # blur by shrinking and enlarging
    planes = [Image.fromarray(a[..., c].astype("f4")).resize((48, 27), Image.BOX).resize((1920, 1080), Image.BICUBIC) for c in range(3)]
    return np.dstack([np.asarray(p) for p in planes])

A, B = load(old / "base.jpg"), load(new / "base.jpg")
assert A.shape == B.shape == (1080, 1920, 3), "pictures must be 1920x1080"

fits = []
for box in FACES:
    x0, y0, x1, y1 = (int(v * 1.5) for v in box)
    a, b = A[y0:y1, x0:x1], B[y0:y1, x0:x1]
    match = np.corrcoef(a.mean(2).ravel(), b.mean(2).ravel())[0, 1]
    print(f"{new.name}: face match {match:.3f}")
    assert match > 0.9, "a face moved: draw this scene's face pictures instead"
    fits.append([np.polyfit(a[..., c].ravel(), b[..., c].ravel(), 1) for c in range(3)])

def relight(img):  # the new scene's colours, each face with its own light
    out = np.empty_like(img)
    for part, fit in zip((slice(0, 900), slice(900, 1920)), fits):  # 900 = the gap between the heads
        for c in range(3):
            out[:, part, c] = np.polyval(fit[c], img[:, part, c])
    return out

light = soft(B - relight(A))
for name in ("small", "wide", "blink", "worry"):
    out = np.clip(relight(load(old / f"{name}.jpg")) + light, 0, 255).astype("u1")
    Image.fromarray(out).save(new / f"{name}.jpg", quality=95)
for name in ("raise", "write"):
    if not (new / f"{name}.jpg").exists():
        shutil.copy(new / "base.jpg", new / f"{name}.jpg")
