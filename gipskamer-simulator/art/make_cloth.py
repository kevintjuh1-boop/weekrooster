"""python3 -I art/make_cloth.py <map met Poly Haven-stoffen> : kledingtexturen.
stof/<naam>.png  = scan samengevat: R,G normaal, B relatieve helderheid (0,5 = gemiddeld), A ruwheid. Kleur kiest het spel zelf.
kleding/<model>.png = uit het 3D-model: R hoogte binnen het kledingstuk, G 1 = bovenstuk 0 = broek, B rondom (voor strepen/knopen), A bedekking.
kleding/maten.json = meters per uv-eenheid, zodat elke stof op ware grootte ligt."""
import sys, os, json, glob, numpy as np
from PIL import Image, ImageFilter
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.dirname(here); T = os.path.join(root, "assets/textures"); src = sys.argv[1]
STOF = {"jersey": "cotton_jersey", "melange": "jogging_melange", "tricotage": "knitted_fleece", "popeline": "stretch_poplin", "fleece": "polar_fleece", "ribfluweel": "ribbed_corduroy", "denim": "denim_fabric_06", "denim_licht": "denim_fabric_03", "linnen": "rough_linen", "neopreen": "scuba_suede"}
for n, a in STOF.items():
    d = os.path.join(src, a)
    if not os.path.exists(d + "/color.jpg"): print("overgeslagen", n); continue
    c = np.asarray(Image.open(d + "/color.jpg").convert("L"), float); nm = np.asarray(Image.open(d + "/normal.jpg").convert("RGB"), float); r = np.asarray(Image.open(d + "/roughness.jpg").convert("L"), float)
    lum = np.clip((c / 255) ** 2.2 / ((c / 255) ** 2.2).mean() * .5, 0, 1) * 255
    Image.fromarray(np.dstack([nm[..., 0], nm[..., 1], lum, r]).astype(np.uint8), "RGBA").save(f"{T}/stof/{n}.png", optimize=True)
exec(open(os.path.join(here, "gltf_read.py")).read())
maten = {}; looks = json.load(open(os.path.join(here, "blender/characters.json")))
for f in sorted(glob.glob(os.path.join(root, "assets/models/*.glb"))):
    n = os.path.basename(f)[:-4]; q = read_mesh(f, "kleding")
    if q is None: continue
    P, U, F = q; c = components(P, F); top = np.zeros(len(P), bool); hh = P[:, 1].max(); waist = P[:, 1].min() + (hh - P[:, 1].min()) * .652
    ks = np.unique(c)
    for k in ks: top[c == k] = P[c == k][:, 1].mean() > waist if len(ks) > 1 else P[c == k][:, 1] > waist
    N = 512; im = np.zeros((N, N, 4)); mu = {}
    for pc in (False, True):
        s = top == pc; lo, hi = P[s][:, 1].min(), P[s][:, 1].max(); fs = F[s[F].sum(1) >= 2]   # ook driehoeken op de grens, anders rafelt de zoom
        e1, e2 = P[fs[:, 1]] - P[fs[:, 0]], P[fs[:, 2]] - P[fs[:, 0]]; u1, u2 = U[fs[:, 1]] - U[fs[:, 0]], U[fs[:, 2]] - U[fs[:, 0]]
        mu["top" if pc else "broek"] = round(float(np.sqrt(np.linalg.norm(np.cross(e1, e2), axis=1).sum() / np.abs(u1[:, 0] * u2[:, 1] - u1[:, 1] * u2[:, 0]).sum())), 3)
        cx = P[s][:, 0].mean(); cz = P[s][:, 2].mean(); val = np.stack([(P[:, 1] - lo) / (hi - lo), np.full(len(P), float(pc)) if len(ks) > 1 else np.clip((P[:, 1] - waist) / .2 + .5, 0, 1), np.clip((P[:, 0] - cx) / .5 + .5, 0, 1)], 1)
        for t in fs:   # driehoek vullen in uv-ruimte
            uv = U[t] * N - .5; x0, y0 = np.floor(uv.min(0)).astype(int) - 1; x1, y1 = np.ceil(uv.max(0)).astype(int) + 1; xs, ys = np.meshgrid(np.arange(max(x0, 0), min(x1, N - 1) + 1), np.arange(max(y0, 0), min(y1, N - 1) + 1)); d = (uv[1, 0] - uv[0, 0]) * (uv[2, 1] - uv[0, 1]) - (uv[2, 0] - uv[0, 0]) * (uv[1, 1] - uv[0, 1])
            if abs(d) < 1e-9 or xs.size == 0: continue
            a = ((xs - uv[0, 0]) * (uv[2, 1] - uv[0, 1]) - (ys - uv[0, 1]) * (uv[2, 0] - uv[0, 0])) / d; b = ((ys - uv[0, 1]) * (uv[1, 0] - uv[0, 0]) - (xs - uv[0, 0]) * (uv[1, 1] - uv[0, 1])) / d; ok = (a > -.6) & (b > -.6) & (a + b < 1.6) & (np.minimum(np.minimum(a, b), 1 - a - b) > -.35)
            old = im[ys[ok], xs[ok], 3]; ins = np.minimum(np.minimum(a, b), 1 - a - b)[ok] > -.01; w = (old < .9) | ins; v = val[t[0]] + a[ok][:, None] * (val[t[1]] - val[t[0]]) + b[ok][:, None] * (val[t[2]] - val[t[0]]); im[ys[ok][w], xs[ok][w], :3] = v[w]; im[ys[ok][w], xs[ok][w], 3] = 1
    A = im[..., 3] > 0; g = im.copy()
    for _ in range(12):   # rand uitvloeien
        for ax, sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
            r_ = np.roll(g, sh, ax); m_ = (g[..., 3] == 0) & (r_[..., 3] > 0); g[m_] = r_[m_]
    Image.fromarray((np.clip(g[..., :3], 0, 1) * 255).astype(np.uint8), "RGB").save(f"{T}/kleding/{n}.png", optimize=True); mu["riem"] = len(ks) == 1; mu["plooi"] = "outfit_" + looks[n]["outfit"]; maten[n] = mu; print(n, mu)
json.dump(maten, open(f"{T}/kleding/maten.json", "w"), indent=1)
