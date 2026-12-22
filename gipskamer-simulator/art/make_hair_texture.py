"""Plukjes haar als textuur: 4 kolommen met elk een eigen dichtheid. R = toon per haar, A = dekking. python3 make_hair_texture.py <uit.png>"""
import numpy as np, sys
from PIL import Image
rng = np.random.default_rng(5); W, H, Q = 1024, 512, 2; tone = np.full((H * Q, W * Q), .5); al = np.zeros((H * Q, W * Q)); cw = W * Q // 4; v = np.arange(H * Q) / (H * Q)   # v = 0 punt, 1 wortel
for c, n in enumerate((58, 44, 34, 24)):
    for i in range(n):
        x0 = rng.normal(.5, .19); x1 = x0 + rng.normal(0, .10); top = rng.uniform(0, .38) ** 1.3; bend = rng.normal(0, .05); u = np.clip((v - top) / (1 - top), 0, 1); x = x1 + (x0 - x1) * u + bend * np.sin(u * 3.1)
        w = rng.uniform(2.6, 5.4) * Q / 2 * np.clip(u * 5, 0, 1) ** .6 * np.clip((1 - v) * 14 + .35, 0, 1); br = rng.uniform(.25, 1.0); xc = c * cw + np.clip(x, .05, .95) * cw
        for k in np.nonzero(v >= top)[0]:
            a, b = int(xc[k] - w[k] - 1), int(xc[k] + w[k] + 2); q = np.arange(a, b); cv = np.clip(w[k] + .5 - abs(q - xc[k]), 0, 1); m = cv > .02
            tone[k, q[m]] = tone[k, q[m]] * (1 - cv[m]) + br * cv[m] * (.75 + .25 * np.sqrt(np.clip(1 - ((q[m] - xc[k]) / (w[k] + .5)) ** 2, 0, 1))); al[k, q[m]] = np.maximum(al[k, q[m]], cv[m])
f = lambda a: a.reshape(H, Q, W, Q).mean((1, 3)); al = f(al); tone = f(tone)
Image.fromarray(np.stack([tone * 255] * 3 + [al * 255], -1).clip(0, 255).astype("uint8"), "RGBA").save(sys.argv[1])
