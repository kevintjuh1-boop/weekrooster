"""python3 art/make_cast_textures.py assets/textures/cast
Naadloze verbandweefsels, volledig procedureel. PNG: R,G = normaal (x,y), B = hoogte, A = garenmasker (0 = gaatje)."""
import sys, os, numpy as np
from PIL import Image
N = 1024; OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
Y, X = np.meshgrid((np.arange(N) + .5) / N, (np.arange(N) + .5) / N, indexing="ij")
P2 = 2 * np.pi
def pn(scale, seed, ax=1., ay=1.):
    r = np.random.default_rng(seed); f = np.fft.fftfreq(N) * N; fy, fx = np.meshgrid(f, f, indexing="ij")
    n = np.real(np.fft.ifft2(np.fft.fft2(r.normal(size=(N, N))) * np.exp(-((fx / (scale * ax)) ** 2 + (fy / (scale * ay)) ** 2)))); return (n - n.mean()) / n.std()
def wrap(d): return d - np.round(d)
def save(name, h, mask, tile_mm, relief_mm):
    s = relief_mm / (tile_mm / N) * .5; dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * s; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * s
    l = np.sqrt(dx ** 2 + dy ** 2 + 1); h = (h - h.min()) / (h.max() - h.min())
    im = np.stack([-dx / l * .5 + .5, -dy / l * .5 + .5, h, np.clip(mask, 0, 1)], -1); Image.fromarray((im.reshape(N // 2, 2, N // 2, 2, 4).mean((1, 3)) * 255).astype(np.uint8), "RGBA").save(f"{OUT}/{name}.png", optimize=True)

def yarn(f, df, y, rad, z, asp, fil=7., seed=0.):
    """Bundel filamenten met hartlijn y=f(x). Hoogte in eenheden van de garenstraal."""
    c = 1 / np.sqrt(1 + (df * asp) ** 2); d = wrap((y - f)) * c / rad
    body = np.sqrt(np.clip(1 - d ** 2, 0, 1)); lines = .07 * np.cos(d * fil * np.pi) * (np.abs(d) < 1)
    return np.where(np.abs(d) < 1, z + body + lines, -9.)

def raschel(wales, courses, r_chain, r_in, wob):
    """Kettingbreisel van gipstape: kettingen in de lengte (x), inlegdraden zigzaggen ertussen."""
    w1, w2 = pn(5, 1) * wob, pn(7, 2) * wob
    v = (Y + w1 / wales * .25) * wales; u = (X + w2 / courses * .2) * courses; asp = courses / wales
    fy = v - np.floor(v) - .5; h = np.full_like(X, -1.6); m = np.zeros_like(X)
    for ph in (0., .5):          # kettingsteek: twee gekruiste lussen
        a = P2 * (u * .5 + ph); f = .15 * np.sin(a); df = .15 * np.pi * np.cos(a)
        t = yarn(f, df, fy, r_chain, .55 * np.cos(a) + .75, 1., 5.); h = np.maximum(h, t); m = np.maximum(m, t > -5)
    for off in (0, 1):           # inlegdraad van ketting k naar k+1 en terug
        vv = v + off; k = np.floor(vv / 2.); loc = vv - k * 2. - 1.; q = u * .5 + .25 * (k % 2) + off * .25; tr = 2 * np.abs(2 * (q - np.floor(q)) - 1) - 1
        sm = np.sin(tr * np.pi * .5); f = .52 * sm; df = 1.35 * np.sign((q - np.floor(q)) - .5) * np.cos(tr * np.pi * .5)
        d = (loc - f) / np.sqrt(1 + df ** 2) / r_in; t = np.where(np.abs(d) < 1, -.35 + .8 * np.sqrt(np.clip(1 - d ** 2, 0, 1)) + .05 * np.cos(d * 4 * np.pi), -9.); h = np.maximum(h, t); m = np.maximum(m, t > -5)
    return h, m
h, m = raschel(20, 22, .225, .19, .16)
from numpy.fft import fft2, ifft2, fftfreq
def blur(a, s):
    f = fftfreq(N); fy, fx = np.meshgrid(f, f, indexing="ij"); return np.real(ifft2(fft2(a) * np.exp(-2 * (np.pi * s) ** 2 * (fx ** 2 + fy ** 2))))
res = blur(np.maximum(h, -1.25 + .25 * pn(40, 3)), 2.2)            # hars vult de hoeken licht op
save("kunststof", res + .05 * pn(90, 4), blur(m.astype(float), 2.), 36, .28)
h2 = blur(np.maximum(h, -.7), 3.5); save("softcast", h2 + .06 * pn(70, 5), blur(m.astype(float), 4.) * .6 + .4, 36, .20)
# kalk: gaas half verzonken in gipspap, met veegsporen en putjes
g = 52; wx, wy = X * g + pn(6, 6) * .10, Y * g + pn(6, 7) * .10
gx, gy = np.abs(wrap(wx)), np.abs(wrap(wy)); ga = np.exp(-(gx / .16) ** 2) * (.8 + .2 * np.cos(P2 * wy * .5)) + np.exp(-(gy / .16) ** 2) * (.8 + .2 * np.sin(P2 * wx * .5))
sm = pn(9, 8, .35, 2.2); bury = np.clip(.45 + .30 * pn(5, 9) + .15 * sm, 0, 1); pit = np.clip(pn(75, 10) - 2.4, 0, 1)
h = .34 * ga * bury + .28 * sm + .22 * pn(24, 11) + .08 * pn(110, 12) - 1.1 * pit; save("kalk", blur(h, 1.2), np.clip(.88 + .08 * sm - .5 * pit + .06 * ga * bury, 0, 1), 48, .16)
# tricot: rechte breisteken (V-lussen) in smalle ribben langs het ledemaat
def jersey(cols, rows, r):
    u = X * cols + pn(5, 13) * .06; v = Y * rows; c = u - np.floor(u) - .5; h = np.full_like(X, -1.); 
    for s in (-1, 1):
        q = v + 0.; f = s * (.24 + .15 * np.cos(P2 * q)); d = (c - f) / r; h = np.maximum(h, np.where(np.abs(d) < 1, np.sqrt(np.clip(1 - d ** 2, 0, 1)) + .35 * np.sin(P2 * q) + .06 * np.cos(d * 12), -1.))
    return h
h = blur(jersey(26, 34, .27), 1.8) + .55 * np.cos(P2 * X * 13); save("tricot", h + .10 * pn(120, 14) + .10 * pn(14, 21, .4, 2.), .72 + .28 * (h > -.4), 30, .30)
# elastische zwachtel: dwarsribbels (crepe) met lengtedraden
rip = Y * 34 + pn(9, 15, 1.5, .6) * .13; th_ = X * 88; h = .55 * np.sin(P2 * rip) + .22 * np.cos(P2 * th_ + np.pi * np.floor(rip * 2)) + .10 * pn(60, 16); save("zwachtel", blur(h, 1.3), .8 + .2 * (h > -.2), 30, .30)
# synthetische watten: vilt van losse vezels
rng = np.random.default_rng(17); acc = np.zeros((N, N)); n_ = 5200
for i in range(n_):
    x, y, a, c = rng.random(), rng.random(), rng.normal(0, .8), rng.normal(0, 5.); L = rng.uniform(.06, .22); s = np.linspace(0, L, 110); an = a + c * s
    px = ((x + np.cumsum(np.cos(an)) * (L / 110)) * N).astype(int) % N; py = ((y + np.cumsum(np.sin(an)) * (L / 110)) * N).astype(int) % N; np.maximum.at(acc, (py, px), i / n_)
h = blur(acc, 1.1) * 2.2 + .8 * blur(acc, 9) + .16 * pn(10, 18); save("watten", h, .86 + .14 * blur(acc, 1.5), 40, .45)
# schuimband met badstoflus (draagband)
h = blur(rng.normal(size=(N, N)), 2.6); h = h / h.std() * .4 + .25 * pn(40, 19); save("schuim", h, .85 + .1 * h, 24, .35)
# krukken: geborsteld aluminium (strepen in de lengte) en fijne korrel voor kunststof, greep en rubber
rng = np.random.default_rng(23); ln = fft2(rng.normal(size=(N, N))); f_ = fftfreq(N); fy, fx = np.meshgrid(f_, f_, indexing="ij"); ln = np.real(ifft2(ln * np.exp(-2 * (np.pi * .7 * fx) ** 2 - 2 * (np.pi * 90 * fy) ** 2))); save("geborsteld", ln / ln.std() * .4, .5 + 0 * X, 36, .05)
gr = blur(rng.normal(size=(N, N)), 3.2); gr = np.tanh(gr / gr.std() * 1.4); save("korrel", gr * .5, .5 + 0 * X, 24, .10)
# katoen (mitella): plat weefsel met onregelmatige draden; canvas (sling): dichter en grover
def weave(n, sl, seed, fuzz):
    u, v = X * n + pn(7, seed) * .16, Y * n + pn(7, seed + 1) * .16; du, dv = wrap(u), wrap(v); ck = np.where((np.round(u) + np.round(v)) % 2 == 0, 1., -1.)
    a = np.sqrt(np.clip(1 - (du / .5) ** 2, 0, 1)) * (1 + .22 * pn(n, seed + 2, 1, .1)) + sl * ck * np.cos(np.pi * dv); b = np.sqrt(np.clip(1 - (dv / .5) ** 2, 0, 1)) * (1 + .22 * pn(n, seed + 3, .1, 1)) - sl * ck * np.cos(np.pi * du)
    return np.maximum(a, b) + fuzz * pn(150, seed + 4), .5 + .5 * np.where(a > b, 1., .55)
h, m = weave(40, .45, 30, .10); save("katoen", blur(h, 1.0) - .8, blur(m, 1.), 24, .20)
h, m = weave(26, .5, 40, .06); save("canvas", blur(h, 1.2) - .8, blur(m, 1.), 24, .32)
print("texturen klaar")
