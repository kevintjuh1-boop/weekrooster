"""Haar uit losse plukjes (hair cards): wortels op de hoofdhuid, gekamd volgens een kapsel, botsend met hoofd en schouders.
Wordt uitgevoerd vanuit build_characters.py. Alles in decimeters, y omhoog, z naar voren (MakeHuman)."""
hc = cfg["kapsel"]; hr = np.random.default_rng(int(hc.get("seed", sum(map(ord, base_name)))))
ear_ = []
for q in "lr":   # alleen de oorschelp zelf, niet de huid eromheen
    i_, d_ = mh.target(f"ears/{q}-ear-wing-incr"); m_ = np.linalg.norm(d_, axis=1); ear_.append(i_[m_ > m_.max() * .22])
ear_ = np.concatenate(ear_)
V_ = P[:13380]; top_ = V_[:, 1].max(); eye_ = J["eye.L____head"][1] / S; ey_x = abs(J["eye.L____head"][0]) / S; hh_ = top_ - eye_      # ooghoogte tot kruin
hd_ = V_[(V_[:, 1] > eye_ - .2) & (abs(V_[:, 0]) < 1.2)]; back_ = hd_[:, 2].min(); front_ = hd_[:, 2].max(); cen_ = np.array([0, eye_ + .25 * hh_, back_ + (front_ - back_) * .46]); K = hh_ / 1.12     # schaal
isear_ = np.zeros(len(P), bool); isear_[ear_] = True
tri_ = np.concatenate([F[:, [0, 1, 2]], F[:, [0, 2, 3]]]); a_, b_, c_ = P[tri_[:, 0]], P[tri_[:, 1]], P[tri_[:, 2]]; m_ = (a_ + b_ + c_) / 3
def az(p): return np.arctan2(p[..., 0], p[..., 2] - cen_[2])
fh_ = float(hc.get("voorhoofd", .47))       # hoogte van de haargrens, deel van oog tot kruin
def hairline(p):   # laagste hoogte waarop haar groeit, per richting
    q = abs(az(p)); x = [0, .35, .70, .95, 1.10, 1.25, 1.48, 1.62, 1.95, 2.25, 2.6, 3.15]; r = float(hc.get("inham", .05))
    y = [fh_, fh_ + .01, fh_ + r, fh_ - .08, .16, -.10, -.12, .30, .32, -.05, -.62, -.72]; return eye_ + hh_ * np.interp(q, x, y)
ok_ = (m_[:, 1] > hairline(m_)) & ~isear_[tri_].any(1) & (abs(m_[:, 0]) < 1.1) & (m_[:, 1] > eye_ - 1.0) & (np.linalg.norm(m_[:, [0, 2]] - cen_[[0, 2]], axis=1) > .25 * K)
nt_ = np.cross(b_ - a_, c_ - a_); ar_ = np.linalg.norm(nt_, axis=1); out_ = ((m_ - cen_) * nt_).sum(1) > 0; ok_ &= out_
if hc.get("kaal"):   # kruin dunner
    dc_ = np.linalg.norm(m_ - np.array([0, top_, cen_[2] - .1]), axis=1); ar_ = ar_ * np.clip((dc_ - .45) / .5, .04, 1)
pr_ = ar_ * ok_; pr_ /= pr_.sum()
body_bvh = BVHTree.FromPolygons([Vector(v) for v in V_], [[int(i) for i in f] for f in F])
SM = .5 * K
def push(p, off):
    loc, nrm, _, d = body_bvh.find_nearest(Vector(p)); loc = np.array(loc); nrm = np.array(nrm); s = (p - loc) @ nrm
    if s < off: p = loc + nrm * off
    return p, nrm
def unit(v): return v / (np.linalg.norm(v) + 1e-9)
st_ = hc["stijl"]; part_ = float(hc.get("scheiding", .30)) * K; Lb = float(hc.get("lengte", .4)); tie_ = np.array([0, eye_ + float(hc.get("staart_h", .30)) * hh_, back_ - .10 * K])
def comb(p, n, root):   # kamrichting langs de hoofdhuid
    q = abs(az(p)); sg = 1. if p[0] >= 0 else -1.; high = np.clip((p[1] - eye_) / hh_, 0, 1)
    if st_ in ("staart", "knot"): d = tie_ - p
    elif st_ in ("bob", "lang"): sg = 1. if root[0] >= part_ else -1.; d = np.array([sg * 1.0, -.15 - 1.3 * (1 - high), -.75 if root[2] > cen_[2] else -.25])
    elif st_ in ("opzij", "golf"):
        sg = 1. if root[0] >= part_ else -1.; f = max(np.clip((high - .45) / .3, 0, 1), np.clip((1.15 - q) / .25, 0, 1)); d = f * np.array([sg * 1.0, .25, -.45]) + (1 - f) * np.array([0, -1., -.45])
    elif st_ == "kuif": f = max(np.clip((high - .45) / .3, 0, 1), np.clip((1.15 - q) / .25, 0, 1)); d = f * np.array([p[0] / K * .5, .5, -.9]) + (1 - f) * np.array([0, -1., -.45])
    else: f = np.clip((high - .5) / .3, 0, 1); d = f * np.array([.35, 0, .9 if p[2] > cen_[2] - .3 else -.2]) + (1 - f) * np.array([0, -1., .15 if q < 1.5 else -.1])   # kort naar voren
    d = d - n * (d @ n); return unit(d)
cards = []   # (punten, normalen, breedte, kolom, toon)
def grow(root, n, L, seg, lift, width, grav, wav=0., out=0., tone=None, stop=None, stiff=.0):
    pts, nr = [root - n * .02], [n]; p = root.copy(); d = unit(comb(p, n, root) + n * out); ph = hr.uniform(0, 6.28); ds = L / seg
    for i in range(seg):
        k = (i + 1) / seg; _, nn = push(p, 0); c = comb(p, nn, root) if grav < .5 or p[1] > hairline(p) - .1 else np.array([0, -1., 0]); g = grav * k
        d = unit(d * stiff + (1 - stiff) * (c * (1 - g) + np.array([0, -1., 0]) * g) + nn * out * (1 - k) * .8)
        if wav: s_ = unit(np.cross(d, nn)); d = unit(d + s_ * wav * np.sin(ph + k * 9) + nn * wav * .6 * np.cos(ph + k * 9))
        p, nn = push(p + d * ds, .012 + lift * np.sin(min(1., k * 1.35) * 1.571)); 
        if st_ in ("bob", "lang") and p[1] < eye_ + fh_ * hh_ + .05:   # gezicht vrij: haar valt ernaast
            f_ = np.clip((p[2] - (cen_[2] + .1 * K)) / (.35 * K), 0, 1); mn_ = f_ * .80 * K; sx_ = 1. if p[0] >= 0 else -1.
            if abs(p[0]) < mn_: p[0] = sx_ * mn_
            p[2] = min(p[2], cen_[2] + .52 * K)
        pts.append(p.copy()); nr.append(nn)
        if stop is not None and np.linalg.norm(p - stop) < .14 * K: break
    cards.append((np.array(pts), np.array(nr), width, int(hr.integers(4)), hr.uniform(0, 1) if tone is None else tone))
def roots(n):
    t = hr.choice(len(tri_), n, p=pr_); u, v = hr.random(n), hr.random(n); f = u + v > 1; u[f], v[f] = 1 - u[f], 1 - v[f]
    p = a_[t] + (b_[t] - a_[t]) * u[:, None] + (c_[t] - a_[t]) * v[:, None]; return p, nt_[t] / np.linalg.norm(nt_[t], axis=1)[:, None]
N_ = int(hc.get("aantal", 2600)); R_, RN_ = roots(N_); vol = float(hc.get("volume", .10))
for i, (r, n) in enumerate(zip(R_, RN_)):
    high = np.clip((r[1] - eye_) / hh_, 0, 1); edge = np.clip((r[1] - hairline(r)) / (.22 * K), 0, 1); lay = hr.random(); w = K * hr.uniform(.09, .16)
    if st_ in ("staart", "knot"): grow(r, n, np.linalg.norm(tie_ - r) * 1.25 + .1, 9, .02 + .05 * lay * vol * 10 * edge, w * 1.25, 0., stop=tie_)
    elif st_ == "krullen": 
        L = Lb * hr.uniform(.65, 1.1) * (.45 + .55 * edge); grow(r, n, L, 11, 0., w * 1.2, .12, wav=1.5, out=2.6 * (.4 + .6 * edge), stiff=.35)
    elif st_ in ("bob", "lang"):
        L = max(.3, (r[1] - (eye_ - Lb)) * hr.uniform(.90, 1.02) + .15); grow(r, n, L, 13, .03 + vol * (.25 + .75 * lay), w * 1.5, 1.0, wav=float(hc.get("golf", .06)))
    elif st_ == "golf": grow(r, n, Lb * hr.uniform(.7, 1.1) * (.5 + .5 * edge), 9, .03 + vol * lay, w * 1.2, .25, wav=.55, out=.5 * edge, stiff=.3)
    else:
        L = Lb * hr.uniform(.7, 1.1) * (.38 + .62 * high) * (.55 + .45 * edge); grow(r, n, L, 5, .015 + vol * lay * (.25 + .75 * high), w * .95, .1, wav=.10, out=(.55 if high > .5 else .18) * (.3 + .7 * edge), stiff=.35)
# fijne babyhaartjes langs de haargrens, zodat de rand zacht oploopt
pe_ = pr_ * np.clip(1 - (m_[:, 1] - hairline(m_)) / (.10 * K), 0, 1); pe_ = pe_ / pe_.sum(); pr_, keep_ = pe_, pr_
for r, n in zip(*roots(900)): grow(r, n, K * hr.uniform(.10, .26), 4, .006, K * .055, 0., out=.10, stiff=.2)
pr_ = keep_
if st_ == "staart":
    for i in range(230):
        a = hr.uniform(0, 6.28); q = np.sqrt(hr.random()) * .13 * K; L = Lb * hr.uniform(.75, 1.05); p = tie_ + np.array([np.cos(a) * q, np.sin(a) * q, 0.]); d = unit(np.array([np.cos(a) * .25, .25 + .2 * np.sin(a), -1.])); pts, nr = [tie_ + (p - tie_) * .6 + np.array([0, 0, .06])], [np.array([0, 0, -1.])]; ph = hr.uniform(0, 6)
        for k in range(12):
            d = unit(d * .72 + np.array([0, -1., 0]) * .36 + np.array([np.sin(ph + k * .5), 0, np.cos(ph + k * .5)]) * .05); p = p + d * L / 12; p, _ = push(p, .05 + q * .8); ce = np.array([0, p[1], min(p[2], tie_[2])]); pts.append(p.copy()); nr.append(unit(p - np.array([0, p[1], p[2] + .12]) + np.array([np.cos(a), 0, -.5]) * .2))
        cards.append((np.array(pts), np.array(nr), K * .11, int(hr.integers(4)), hr.random()))
if st_ == "knot":
    bc = tie_ + np.array([0, .10, -.20]) * K
    for i in range(320):
        a0 = hr.uniform(0, 6.28); tl = hr.normal(0, .45); R0 = K * .30 * hr.uniform(.8, 1.0); ax_ = unit(np.array([np.sin(tl), np.sin(a0) * .3, -1.])); e1 = unit(np.cross(ax_, [0, 1., 0])); e2 = np.cross(ax_, e1); of = hr.uniform(-.8, .8); pts, nr = [], []
        for k in range(9): a = a0 + k * .26; v = (e1 * np.cos(a) + e2 * np.sin(a)) * np.sqrt(1 - (of * .75) ** 2) + ax_ * of * .75; pts.append(bc + v * R0); nr.append(v)
        cards.append((np.array(pts), np.array(nr), K * .10, int(hr.integers(4)), hr.random()))
HV, HF, HN, HU, HC = [], [], [], [], []
for pts, nr, w, col, tone in cards:
    m = len(pts); o = len(HV); T_ = np.gradient(pts, axis=0); lens = np.linspace(0, 1, m); tw = hr.normal(0, .35)
    for i in range(m):
        t = unit(T_[i]); n = unit(nr[i] - t * (nr[i] @ t)); s = np.cross(t, n); s = unit(s * np.cos(tw) + n * np.sin(tw)); ww = w * (.75 + .25 * np.sin(np.pi * min(1, lens[i] * 1.2))) * .5; sn = unit(nr[i] * .7 + unit(pts[i] - cen_) * .5)
        for e in (-1, 1): HV.append(pts[i] + s * ww * e); HN.append(unit(sn + s * e * .35)); HU.append(((col + .5 + .49 * e) / 4, lens[i])); HC.append((tone, lens[i], 0, 1))
        if i: k = o + 2 * i; HF.append((k - 2, k - 1, k + 1, k))
# dun laagje op de hoofdhuid zelf: verbergt de huid tussen de plukjes en vervaagt bij de haargrens (COLOR.b = 1, UV.x = dichtheid)
used_ = np.unique(tri_[ok_]); map_ = {int(v): len(HV) + i for i, v in enumerate(used_)}; dens_ = .55 if st_ in ("kort", "kuif", "opzij") else 1.
for v in used_:
    p, n = push(P[v], .006); e_ = np.clip((P[v][1] - hairline(P[v])) / (.20 * K), 0, 1); k_ = np.clip((np.linalg.norm(P[v] - np.array([0, top_, cen_[2] - .1])) - .5) / .4, .1, 1) if hc.get("kaal") else 1.
    HV.append(p); HN.append(n); HU.append((float(e_ * dens_ * k_), .5)); HC.append((.35, .3, 1, 1))
for t in tri_[ok_]: HF.append(tuple(map_[int(v)] for v in t))
HV = np.array(HV); hw_ = np.zeros((len(HV), len(kept)), np.float32); hw_[:, kidx["head"]] = 1
low_ = np.clip((eye_ - .75 - HV[:, 1]) / 1.2, 0, .85); hw_[:, kidx["head"]] = 1 - low_; hw_[:, kidx["neck01"]] = low_
hm_ = material("m_haar", None, False, .5, tuple(hc["kleur"]))
hair_ = mesh_object("haar", HV, HF, np.array(HU), HF, hm_, hw_); parts.append(hair_)
hc_ = hair_.data.color_attributes.new("Limb", "FLOAT_COLOR", "POINT"); hc_.data.foreach_set("color", np.array(HC, np.float32).ravel())
hair_.data.normals_split_custom_set_from_vertices([tuple(x) for x in B(np.array(HN))]); print("HAAR", st_, len(cards), len(HV))
