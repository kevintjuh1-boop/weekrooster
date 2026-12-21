"""Maakt de texturesets in assets/textures uit CC0-scans van Poly Haven.  python3 -I art/make_textures.py <bronmap> <doelmap>
Bronmap: <set>/{color,normal,roughness}.jpg. Getinte sets worden neutraal grijs, zodat MaterialLibrary de ziekenhuiskleur bepaalt."""
import sys, os, numpy as np
from PIL import Image
src, dst = sys.argv[1:3]
SETS = {"wall": ("wall", 1024, 1, .7), "ceiling": ("wall", 1024, 1, .7), "floor": ("floor", 2048, 1, .55), "leather": ("leather", 1024, 1, .8), "fabric": ("fabric", 1024, 1, 1.0),
        "gauze": ("gauze", 1024, 1, 1.0), "wood": ("wood", 2048, 0, 1), "terrazzo": ("terrazzo", 2048, 1, .9), "jersey": ("jersey", 1024, 1, 1.0)}
for name, (s, n, grey, contrast) in SETS.items():
    o = f"{dst}/{name}"; os.makedirs(o, exist_ok=True)
    c = np.asarray(Image.open(f"{src}/{s}/color.jpg").convert("RGB").resize((n, n), 3)).astype(float) / 255
    if grey:
        l = c @ [.3, .59, .11]; l = .92 + (l / l.mean() - 1) * contrast * .92; c = np.repeat(l[..., None], 3, 2)
    Image.fromarray((np.clip(c, 0, 1) * 255).astype("uint8")).save(f"{o}/color.jpg", quality=90)
    Image.open(f"{src}/{s}/normal.jpg").convert("RGB").resize((n, n), 3).save(f"{o}/normal.jpg", quality=92)
    r = np.asarray(Image.open(f"{src}/{s}/roughness.jpg").convert("L").resize((n, n), 3)).astype(float); r = np.clip(170 * (1 + (r / r.mean() - 1) * .8), 40, 255)
    Image.fromarray(r.astype("uint8")).save(f"{o}/roughness.jpg", quality=88)
# geborsteld staal: eigen gegenereerde krasstructuur, naadloos
g = np.random.default_rng(4); n = 1024; f = np.fft.fftfreq(n)[None, :]
a = np.fft.ifft(np.fft.fft(g.normal(size=(n, n)), axis=1) * np.exp(-(f * 260) ** 2), axis=1).real; a /= a.std()
o = f"{dst}/metal"; os.makedirs(o, exist_ok=True); dy = np.roll(a, -1, 0) - a; nn = np.stack([np.zeros_like(a), -dy * .05, np.ones_like(a)], 2); nn /= np.linalg.norm(nn, axis=2, keepdims=True)
for k, im in (("color", np.repeat((.92 + a * .015)[..., None], 3, 2)), ("normal", nn * .5 + .5), ("roughness", np.clip(.667 + a * .05, 0, 1))): Image.fromarray((np.clip(im, 0, 1) * 255).astype("uint8")).save(f"{o}/{k}.jpg", quality=90)
