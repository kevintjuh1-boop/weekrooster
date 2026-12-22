# Vervolg van arm.py / leg.py: verlengd profiel over de elleboog of knie (bovenarm- en bovenbeengips) en de vorm van de duim.
# Het gewricht staat in gipsstand: elleboog haaks met de duim omhoog, knie licht gebogen. De huid wordt gebogen met dezelfde
# botgewichten als in het spel, zodat het gemeten oppervlak precies past.
if LEG: E3, ax3, d3, r3 = bl(LK), Bax, Bd, Blat; fold = -d3; ANG = math.radians(20); RB = .10; up_n, low_n = "upperleg", ("lowerleg", "foot", "toe"); far = jt(f"upperleg01.{side}____head"); frac = .52; low_, rmax = 0, .16
else: E3, ax3, d3, r3 = a0, xax, dz, radv; fold = radv; ANG = math.radians(90); RB = .052; up_n, low_n = "upperarm", ("lowerarm", "wrist", "metacarpal", "finger"); far = jt(f"upperarm01.{side}____head"); frac = .54; low_, rmax = 0, .12
hx = np.cross(ax3, -fold); hx /= np.linalg.norm(hx)                                       # scharnieras
def rot(v, a): v = np.asarray(v, float); c, s = math.cos(a), math.sin(a); return v * c + np.cross(hx, v) * s + np.outer(v @ hx, hx).reshape(v.shape) * (1 - c)
# hoek die het bovenstuk echt moet draaien: van de rustrichting naar de gipsstand
hum = (far - E3) / np.linalg.norm(far - E3); want = -rot(ax3, ANG); JQ = np.array(Vector(hum).rotation_difference(Vector(want)).to_matrix())
wl = W[:13380, [i for n_, i in kidx.items() if n_.startswith(low_n) and n_.endswith("." + side)]].sum(1)[:, None]
V3 = B(P[:13380] * S); V3 = V3 * wl + ((V3 - E3) @ JQ.T + E3) * (1 - wl)
wa = W[:13380, [i for n_, i in kidx.items() if n_.startswith(low_n + (up_n,)) and n_.endswith("." + side)]].sum(1); fk3 = (wa > .35)[F].all(1)
if not LEG: fk3 &= ~thumb[F].any(1)
skin3 = BVHTree.FromPolygons([Vector(x) for x in V3], [tuple(int(i) for i in f) for f in F[fk3]])
hb = [n_ for n_ in fitted if n_.endswith("_" + side) and n_.split("_")[0] in (("femur", "patella") if LEG else ("humerus",))]; hv, hf = list(bonev), list(bonef)
for n_ in hb:
    v, fc, _b = fitted[n_]; o_ = len(hv); v = v if n_.startswith("patella") else (v - E3) @ JQ.T + E3; hv += [Vector(x) for x in v]; hf += [tuple(int(i) + o_ for i in f) for f in fc]
bone3 = BVHTree.FromPolygons(hv, hf)
te = RB * math.tan(ANG / 2); ts = te - RB * ANG; C3 = E3 + ax3 * te + fold * RB           # bocht begint op te, eindigt op ts
def frame3(t):
    a = min(max((te - t) / RB, 0.), ANG); f_ = rot(fold, a); return C3 - f_ * RB - rot(ax3, a) * max(0., ts - t) - (ax3 * (te - t) if t > te else 0), rot(ax3, a), rot(d3, a), rot(r3, a)
dt3 = (T1 - T0) / (NT - 1); L3 = float(np.linalg.norm(far - E3)); t_up = ts - (L3 * frac - RB * math.tan(ANG / 2)); KX = int(math.ceil((T0 - t_up) / dt3)); T03 = T0 - KX * dt3
i_keep = int(math.ceil((te + (.02 if LEG else .012) - T0) / dt3)); n3 = KX + i_keep; R3 = np.full((n3, NA), np.nan); D3 = np.full((n3, NA), np.nan); c3_ = np.zeros((n3, 2))
def cast3(c, d):
    h_ = skin3.ray_cast(Vector(c), Vector(d), rmax); return h_
for i in range(n3):
    t = T03 + i * dt3; c, x_, d_, r_ = frame3(t); o_ = np.zeros(2); inb = ts < t < te
    for _ in range(3):
        pts = []
        for j in range(36):
            th = 2 * math.pi * j / 36; h_ = cast3(c + d_ * o_[0] + r_ * o_[1], d_ * math.cos(th) + r_ * math.sin(th))
            if h_[0]: pts.append(np.array(h_[0]) - c)
        if len(pts) < 12: break
        pts = np.array(pts); u_, w_ = pts @ d_, pts @ r_; o_ = np.array([(u_.min() + u_.max()) / 2, (w_.min() + w_.max()) / 2])
    c3_[i] = o_
# in de bocht blijft het midden dicht bij de hartlijn; vloeiend aansluiten op het gewone profiel
c3_ = np.clip(c3_, -.03, .03); tail_ = cens[i_keep:i_keep + 24]; q_ = np.concatenate([c3_, tail_]); k_ = np.hanning(15); k_ /= k_.sum()
q_ = np.stack([np.convolve(np.pad(q_[:, k], 7, mode="edge"), k_, "valid") for k in (0, 1)], 1); u_ = np.clip((np.arange(n3) - (n3 - 10)) / 10, 0, 1)[:, None]; c3_ = q_[:n3] * (1 - u_) + (cens[i_keep] + (np.arange(n3)[:, None] - n3) * (cens[i_keep + 1] - cens[i_keep])) * u_
for i in range(n3):
    t = T03 + i * dt3; c, x_, d_, r_ = frame3(t); c = c + d_ * c3_[i, 0] + r_ * c3_[i, 1]
    for j in range(NA):
        th = 2 * math.pi * j / NA; h_ = cast3(c, d_ * math.cos(th) + r_ * math.sin(th))
        if h_[0]:
            R3[i, j] = h_[3]; nb = bone3.find_nearest(h_[0]); D3[i, j] = nb[3] if nb[0] else .02
miss3 = int(np.isnan(R3).sum())
for M in (R3, D3):
    for i in range(n3):
        r = M[i]; ok = ~np.isnan(r)
        if ok.sum() > 8: x = np.arange(NA); M[i] = np.interp(x, np.concatenate([x[ok] - NA, x[ok], x[ok] + NA]), np.tile(r[ok], 3))
        elif i: M[i] = M[i - 1]
if np.isnan(R3[0]).any(): g0 = int(np.argmax(~np.isnan(R3).any(1))); R3[:g0] = R3[g0]; D3[:g0] = D3[g0]
Rl = np.concatenate([R3, Rm[i_keep:]]); Dl = np.concatenate([D3, Dm[i_keep:]]); keep3 = Rl.copy()
for _ in range(4): Rl = (np.roll(Rl, 1, 1) + 2 * Rl + np.roll(Rl, -1, 1)) / 4; Rl[1:-1] = (Rl[:-2] + 2 * Rl[1:-1] + Rl[2:]) / 4
b_ = np.clip((np.arange(len(Rl)) - n3 - 4) / 8, 0, 1)[:, None]; Rl = Rl * (1 - b_) + keep3 * b_
bend_i = [i for i in range(n3) if ts <= T03 + i * dt3 <= te]; jf = NA // 2 if LEG else NA // 4; s_f = -c3_[bend_i, 0] if LEG else c3_[bend_i, 1]
print("LANG rijen", KX, "bocht", round(ts, 3), round(te, 3), "missers", miss3, "ruimte plooi mm", round(float((RB - (Rl[bend_i, jf] + s_f)).min()) * 1000, 1), "R mm", round(Rl.min() * 1000, 1), round(Rl.max() * 1000, 1))
Gq = lambda v: G(v); old = meta["profile"]
meta["long"] = {"nt": NT + KX, "t0": T03, "rows": KX, "te": te, "r": RB, "a": ANG, "pivot": Gq(C3), "fold": Gq(fold), "hinge": Gq(hx), "center": np.round(np.concatenate([c3_, cens[i_keep:]]), 5).ravel().tolist(),
  "radius": np.round(Rl, 5).ravel().tolist(), "bone_depth": np.round(Dl, 5).ravel().tolist(), "thumb_hole": [0] * (KX * NA) + list(old["thumb_hole"]), "swell": [float(old["swell"][0])] * KX + list(old["swell"]),
  "upper": [Gq(JQ @ np.array(e)) for e in ([1., 0, 0], [0, 0, 1.], [0, -1., 0])], "bone": f"{up_n}02.{side}" if f"{up_n}02.{side}" in kidx else f"{up_n}01.{side}"}
if not LEG:   # duim: ringen rond het middenhandsbeentje en het eerste kootje, tot vlak voor het bovenste gewricht
    q0, q1, q2 = jt(f"finger1-1.{side}____head"), jt(f"finger1-2.{side}____head"), jt(f"finger1-2.{side}____tail"); NR, NC = 18, 28
    fin = W[:13380, [i for n_, i in kidx.items() if n_.startswith("finger1-") and n_.endswith("." + side)]].sum(1); sk_t = BVHTree.FromPolygons([Vector(x) for x in bv], [tuple(int(i) for i in f) for f in F[(fin > .3)[F].all(1)]])
    pa, pb = q0 + (q1 - q0) * .55, q1 + (q2 - q1) * .92; C_, R_ = [], []; zref = dz
    for i in range(NR):
        k = i / (NR - 1); c = (1 - k) ** 2 * pa + 2 * k * (1 - k) * q1 + k * k * pb; tg = (1 - k) * (q1 - pa) + k * (pb - q1); tg /= np.linalg.norm(tg); e1 = zref - tg * (zref @ tg); e1 /= np.linalg.norm(e1); e2 = np.cross(tg, e1); rr = []
        for j in range(NC):
            th = 2 * math.pi * j / NC; h_ = sk_t.ray_cast(Vector(c), Vector(e1 * math.cos(th) + e2 * math.sin(th)), .03); rr.append(h_[3] if h_[0] else np.nan)
        rr = np.array(rr); C_.append((c, e1, e2)); med = np.nanmedian(rr) if (~np.isnan(rr)).any() else .011; rr = np.where(np.isnan(rr), med, np.clip(rr, med * .8, med * 1.3)); R_.append(rr)
    R_ = np.array(R_)
    for _ in range(3): R_ = (np.roll(R_, 1, 1) + 2 * R_ + np.roll(R_, -1, 1)) / 4; R_[1:-1] = (R_[:-2] + 2 * R_[1:-1] + R_[2:]) / 4
    meta["thumb"] = {"rows": NR, "cols": NC, "center": [G(c) for c, _a, _b in C_], "e1": [G(a) for _c, a, _b in C_], "e2": [G(b) for _c, _a, b in C_], "radius": np.round(R_, 5).ravel().tolist(), "bone": f"finger1-2.{side}"}
    print("LANG duim R mm", R_.min() * 1000, R_.max() * 1000)
