"""Uitzicht en kamertexturen.  python3 -I art/make_room_textures.py <quadrangle_sunny_4k.hdr> <assets/textures>
Uitzicht: Poly Haven quadrangle_sunny (CC0), van HDR naar een gewone foto. Plafondplaat en muurverf zijn zelf berekend en naadloos."""
import sys, os, numpy as np
from PIL import Image
src, dst = sys.argv[1:3]
def hdr(f):
    b = open(f, "rb").read(); i = b.index(b"\n\n") + 2; j = b.index(b"\n", i); h, w = [int(x) for x in b[i:j].split()[1::2]]; o = np.zeros((h, w, 4), np.uint8); p = j + 1
    for y in range(h):
        p += 4
        for c in range(4):
            x = 0; row = o[y, :, c]
            while x < w:
                n = b[p]; p += 1
                if n > 128: row[x:x + n - 128] = b[p]; p += 1; x += n - 128
                else: row[x:x + n] = np.frombuffer(b, np.uint8, n, p); p += n; x += n
    return o[..., :3] * np.ldexp(1.0, o[..., 3:].astype(int) - 136)
def save(d, k, a, q=90): os.makedirs(f"{dst}/{d}", exist_ok=True); Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")).save(f"{dst}/{d}/{k}.jpg", quality=q)
def blur(a, s): n = a.shape[0]; f = np.fft.fftfreq(n); return np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * (np.pi * s) ** 2 * (f[:, None] ** 2 + f[None] ** 2))).real
def normal(h, k): dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k; n = np.stack([-dx, dy, np.ones_like(h)], 2); return n / np.linalg.norm(n, axis=2, keepdims=True) * .5 + .5
a = hdr(src); a = a / np.median(a) * .30; a = a * (1 + a / 9) / (1 + a * .75); save("uitzicht", "campus", np.clip(a * 1.15, 0, 1) ** (1 / 2.2), 91)
g = np.random.default_rng(8); N = 1024; v = lambda s: (lambda b: b / b.std())(blur(g.normal(size=(N, N)), s))
# mineraalvezelplaat 60 x 60 cm: kleine speldengaatjes en onregelmatige groefjes
h = v(1.2) * .05 + v(9) * .04; hole = np.zeros((N, N)); yy, xx = np.mgrid[-9:10, -9:10]
for _ in range(5200):
    r = g.choice([.9, 1.3, 1.9, 3.0], p=[.45, .33, .17, .05]); e = g.uniform(1, 2.4 if r > 1.5 else 1.2); t = g.uniform(0, np.pi); x, y = g.integers(0, N, 2); u = xx * np.cos(t) + yy * np.sin(t); w = -xx * np.sin(t) + yy * np.cos(t)
    m = np.clip(1.6 - np.sqrt((u / e) ** 2 + w ** 2) / r, 0, 1); iy = (y + yy) % N; ix = (x + xx) % N; hole[iy, ix] = np.maximum(hole[iy, ix], m)
c = .95 + v(60) * .002 + h * .08 - hole * .30; save("ceiling", "color", np.repeat(c[..., None], 3, 2)); save("ceiling", "normal", normal(h - hole * 1.3, 1.1), 92); save("ceiling", "roughness", np.full((N, N), .95))
# muurverf met verfroller: fijne sinaasappelhuid en lichte banen
h = np.clip(v(3.2), -1.2, 2.4) * .5 + v(1.5) * .12; c = .93 + v(90) * .0015 + h * .006; save("wall", "color", np.repeat(c[..., None], 3, 2)); save("wall", "normal", normal(h, .55), 92); save("wall", "roughness", .68 + v(2.5) * .03 + v(90) * .006)
