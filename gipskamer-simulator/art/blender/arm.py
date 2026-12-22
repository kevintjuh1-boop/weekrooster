# Vervolg van anatomy.py voor een armpatient: detailbotten, spieren en radiaal profiel van de onderarm.
# --- detailbotten van de aangedane arm: losse meshes, radius met echt fractuurvlak
rv, rf, _ = fitted[f"radius_{side}"]; Wj, Ej = jt(f"wrist.{side}____head"), jt(f"lowerarm01.{side}____head"); axs = (Wj - Ej) / np.linalg.norm(Wj - Ej)
rend = end(rv, axs, .03) @ axs; fr_t = rend - (.027 if cfg.get("child") else .024)
Hd = jt(f"metacarpal1.{side}____tail") - jt(f"metacarpal4.{side}____tail"); radial = Hd - axs * (Hd @ axs); radial /= np.linalg.norm(radial)
dors = np.cross(axs, radial); dors = dors if dors[2] > 0 else -dors   # rustpose: handrug boven
bone_t = {}
for n_ in det:
    v, fc, bn = fitted[n_]; big = n_.startswith(("radius", "ulna")); ob = plain(n_, v, fc, bone_mat, bn, .0011 if big else .00075)
    if n_.startswith("radius"):
        cen = v[np.abs(v @ axs - fr_t) < .01].mean(0); gr_t = rend - .0085   # groeischijf: tweede breukvlak bij kinderen
        cg_ = v[np.abs(v @ axs - gr_t) < .006].mean(0); cut_ = [cen, .10]
        def side_of(p):
            d = np.array(p) - cut_[0]; q_ = Vector(np.array(p) * 260)
            return d @ axs + cut_[1] * (d @ dors) - (.0018 * noise.noise(q_) + .0011 * noise.noise(q_ * 2.7))
        bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.triangulate(bm, faces=bm.faces)
        for tag, sg_ in (("radius_proximaal", -1), ("radius_distaal", 1)) + ((("radius_proximaal_groei", -1), ("radius_distaal_groei", 1)) if cfg.get("child") else ()):
            cut_[:] = [cg_, 0.] if tag.endswith("_groei") else [cen, .10]
            b2 = bm.copy(); val = {vv.index: side_of(vv.co) * sg_ for vv in b2.verts}
            b2.faces.ensure_lookup_table(); kill = [f for f in b2.faces if sum(val[x.index] > 0 for x in f.verts) < 2]
            bmesh.ops.delete(b2, geom=kill, context="FACES")
            for vv in b2.verts:
                if vv.is_boundary: vv.co -= Vector(axs) * side_of(vv.co) * .8
            be = [e for e in b2.edges if e.is_boundary]; r_ = bmesh.ops.triangle_fill(b2, edges=be, use_beauty=True, use_dissolve=False)
            for g_ in r_["geom"]:
                if isinstance(g_, bmesh.types.BMFace): g_.material_index = 1; g_.smooth = False
            bmesh.ops.recalc_face_normals(b2, faces=b2.faces)
            m2 = bpy.data.meshes.new(tag); b2.to_mesh(m2); b2.free(); m2.materials.append(bone_mat); m2.materials.append(tendon)
            o2 = bpy.data.objects.new(tag, m2); bpy.context.scene.collection.objects.link(o2); bone_t[tag] = bn
        bm.free(); ob.name = "radius_gaaf"; bone_t["radius_gaaf"] = bn; continue   # ongebroken variant, voor kneuzingen
    ob.name = n_.rsplit("_", 1)[0]; bone_t[ob.name] = bn
meta["bones"] = bone_t
# spieren van onderarm + hand (opleidingslaag)
sw = sd; elbs = end(raw[one(f"{sw} humerus")][0], -UP, .05)
mv, mf = [], []
for k, (v, fc) in rawm.items():
    if k in (f"forearm_muscles_{side.lower()}", f"hand_muscles_{side.lower()}"):
        o_ = sum(len(x) for x in mv); mv.append(v); mf += [tuple(i + o_ for i in f) for f in fc]
mvv = np.concatenate(mv)
# bronframes van de juiste zijde opnieuw opbouwen
b = lambda t: raw[one(f"{sw} {t}")][0]
wri = (end(b("radius"), -UP, .04) * 2 + b("scaphoid").mean(0) + b("lunate").mean(0)) / 4
hh = {n_: end(raw[one(f"{sw} {n_} metacarpal")][0], -UP, .12) for n_ in ("second", "third", "fifth")}
H2, H3, H5 = (jt(f"metacarpal{i}.{side}____tail") for i in (1, 2, 4)); kf = np.linalg.norm(Wj - Ej) / np.linalg.norm(wri - elbs)
fa = Frame(elbs, wri, hh["second"] - hh["fifth"], Ej, Wj, H2 - H5, kf * .86); fb = Frame(wri, hh["third"], hh["second"] - hh["fifth"], Wj, H3, H2 - H5, np.linalg.norm(H2 - H5) / np.linalg.norm(hh["second"] - hh["fifth"]) * .92)
u = np.clip(((mvv - wri) @ ((wri - elbs) / np.linalg.norm(wri - elbs))) / .03 + .5, 0, 1)[:, None]
mw = inside(fa(mvv) * (1 - u) + fb(mvv) * u, .0012, 0); past = (mw - Wj) @ axs > np.linalg.norm(H3 - Wj) * 1.02; mf = [f for f in mf if not past[list(f)].any()]
sp = plain("spieren_onderarm", mw, mf, muscle_mat, None); bpy.context.view_layer.objects.active = sp
m_ = sp.modifiers.new("d", "DECIMATE"); m_.ratio = .3; bpy.ops.object.modifier_apply(modifier="d"); 
co_ = np.array([v.co for v in sp.data.vertices]); uw = np.clip(((co_ - Wj) @ axs) / .03 + .5, 0, 1)   # spieren buigen mee met de pols
for bn_, w_ in ((f"lowerarm01.{side}", 1 - uw), (f"wrist.{side}", uw)):
    g_ = sp.vertex_groups.new(name=bn_); [g_.add([i], float(w_[i]), "REPLACE") for i in range(len(co_)) if w_[i] > .01]
sp.parent = rig; sp.modifiers.new("Armature", "ARMATURE").object = rig

# ---------------------------------------------------------------- radiaal profiel voor de gipsengine
M3 = H3; a0 = Ej; xax = (M3 - a0); Ltot = float(np.linalg.norm(xax)); xax /= Ltot
dz = dors - xax * (dors @ xax); dz /= np.linalg.norm(dz); ry = np.cross(dz, xax)        # dz=dorsaal, ry: zijde
if ry @ radial < 0: rs = -1
else: rs = 1
radv = ry * rs                                                                            # radiale richting (duimzijde)
NT, NA = 112, 72; T0, T1 = 0.015, Ltot + .006
bv = B(P[:13380] * S); fing = W[:13380, [i for n_, i in kidx.items() if n_.startswith("finger1-") and n_.endswith("." + side) and not n_.startswith("finger1-1")]].sum(1); f11 = W[:13380, kidx[f"finger1-1.{side}"]]
near = ((bv - a0) @ xax > -.05) & (np.linalg.norm(np.cross(bv - a0, xax), axis=1) < .14) & (bv[:, 0] * sx > (a0[0] * sx - .06))
thumb = (fing > .4) | ((f11 > .85) & (np.linalg.norm(np.cross(bv - a0, xax), axis=1) > .045))
fk = near[F].all(1); skin_t = BVHTree.FromPolygons([Vector(x) for x in bv], [tuple(int(i) for i in f) for f in F[fk & ~thumb[F].any(1)]])
bonev = []; bonef = []
for n_ in det:
    v, fc, _b = fitted[n_]; o_ = len(bonev); bonev += [Vector(x) for x in v]; bonef += [tuple(int(i) + o_ for i in f) for f in fc]
bone_bvh = BVHTree.FromPolygons(bonev, bonef)
Rm = np.full((NT, NA), np.nan); Dm = np.zeros((NT, NA)); hole = np.zeros((NT, NA), bool)
cens = np.zeros((NT, 2))
for i in range(NT):   # middellijn volgt het zwaartepunt van de doorsnede
    t = T0 + (T1 - T0) * i / (NT - 1); c = a0 + xax * t; pts = []
    for j in range(36):
        th = 2 * math.pi * j / 36; d = dz * math.cos(th) + radv * math.sin(th); h_ = skin_t.ray_cast(Vector(c), Vector(d), .12)
        if h_[0]: pts.append(np.array(h_[0]) - c)
    pm = np.mean(pts, 0) if pts else np.zeros(3); cens[i] = (pm @ dz, pm @ radv)
k_ = np.ones(9) / 9; cens = np.stack([np.convolve(np.pad(cens[:, q], 4, mode="edge"), k_, "valid") for q in (0, 1)], 1)
for i in range(NT):
    t = T0 + (T1 - T0) * i / (NT - 1); c = a0 + xax * t + dz * cens[i, 0] + radv * cens[i, 1]
    for j in range(NA):
        th = 2 * math.pi * j / NA; d = dz * math.cos(th) + radv * math.sin(th); h_ = skin_t.ray_cast(Vector(c), Vector(d), .12)
        if h_[0]:
            Rm[i, j] = h_[3]; nb = bone_bvh.find_nearest(h_[0]); Dm[i, j] = nb[3] if nb[0] else .02
        else: hole[i, j] = True
def fill(M):
    for i in range(NT):
        r = M[i]; ok = ~np.isnan(r)
        if ok.sum() > 8: x = np.arange(NA); M[i] = np.interp(x, np.concatenate([x[ok] - NA, x[ok], x[ok] + NA]), np.tile(r[ok], 3))
        elif i: M[i] = M[i - 1]
    return M
Dm[hole] = np.nan; Rm, Dm = fill(Rm), fill(Dm)
for i in range(NT):
    med = np.median(Rm[i]); r = Rm[i].copy(); r[r < med * .55] = np.nan; Rm[i] = r
Rm = fill(Rm)
# robuust gladstrijken (vingerspleten)
for _ in range(3): Rm = (np.roll(Rm, 1, 1) + 2 * Rm + np.roll(Rm, -1, 1)) / 4; Rm[1:-1] = (Rm[:-2] + 2 * Rm[1:-1] + Rm[2:]) / 4
# duimopening: daar waar de duim (MCP -> top) werkelijk door het verband naar buiten komt
thA, thB = jt(f"finger1-1.{side}____tail"), jt(f"finger1-3.{side}____tail"); thA = thA + (jt(f"finger1-1.{side}____head") - thA) * .30; hole[:] = False
for i in range(NT):
    c = a0 + xax * (T0 + (T1 - T0) * i / (NT - 1)) + dz * cens[i, 0] + radv * cens[i, 1]
    for j in range(NA):
        th = 2 * math.pi * j / NA; d = dz * math.cos(th) + radv * math.sin(th)
        q = c + d * (Rm[i, j] + .004 + np.array([0, .008, .016, .03, .045]))[:, None]; e_ = thB - thA; k = np.clip((q - thA) @ e_ / (e_ @ e_), 0, 1)
        hole[i, j] = np.linalg.norm(q - thA - k[:, None] * e_, axis=1).min() < .0145
ii_, jj_ = np.nonzero(hole); print("PROFIEL duimgat", hole.sum(), "rijen", ii_.min(), ii_.max(), "hoek", np.unique(jj_) * 360 // NA)
tw = float((Wj - a0) @ xax)
def G(v): return [float(v[0]), float(v[2]), float(-v[1])]   # naar glTF/Godot-assen
def tth(p):
    p = np.array(p); t = float((p - a0) @ xax); i = int(np.clip((t - T0) / (T1 - T0) * (NT - 1), 0, NT - 1)); r = p - a0 - xax * t - dz * cens[i, 0] - radv * cens[i, 1]
    return [t, float(math.atan2(r @ radv, r @ dz))]
ulv = fitted[f"ulna_{side}"][0]; lm = {
 "processus styloideus ulnae": end(ulv, axs, .01), "processus styloideus radii": end(rv[(rv - cen) @ radial > .006], axs, .03), "tuberculum van Lister": rv[np.argmax((rv @ dors) - 40 * (np.abs(rv @ axs - rend + .012) > .008))],
 "snuifdoos (scaphoid)": fitted[f"scaphoid_{side}"][0].mean(0) + radial * .008, "basis duim (CMC1)": end(fitted[f"metacarpaal1_{side}"][0], -axs, .1),
 "MCP wijsvinger": H2, "MCP pink": H5, "olecranon": end(ulv, -axs, .03), "fractuurzone radius": cen}
meta["landmarks"] = {k: {"pos": G(v), "t_theta": tth(v)} for k, v in lm.items()}
meta["profile"] = {"nt": NT, "na": NA, "t0": T0, "t1": T1, "t_wrist": tw, "t_mcp": Ltot, "t_fracture": float((cen - a0) @ xax), "origin": G(a0), "axis": G(xax), "dorsal": G(dz), "radial": G(radv),
  "center": np.round(cens, 5).ravel().tolist(), "radius": np.round(Rm, 5).ravel().tolist(), "bone_depth": np.round(Dm, 5).ravel().tolist(), "thumb_hole": hole.astype(int).ravel().tolist(),
  "swell": [float(swell(T0 + (T1 - T0) * i / (NT - 1))) for i in range(NT)], "bone": f"lowerarm01.{side}"}
meta["fracture_center"] = G(cen); meta["growth_center"] = G(cg_) if cfg.get("child") else []; meta["fracture_axes"] = {"axis": G(axs), "dorsal": G(dors), "radial": G(radial)}
# vertexkleur: (t, cos, sin, masker) voor huid- en drukweergave in de shader
ca = body.data.color_attributes.new("Limb", "BYTE_COLOR" if False else "FLOAT_COLOR", "POINT"); bvv = np.array([v.co for v in body.data.vertices]); col = np.zeros((len(bvv), 4), np.float32)
rel = bvv - a0; tt = rel @ xax; idx = np.clip(((tt - T0) / (T1 - T0) * (NT - 1)).astype(int), 0, NT - 1)
r = rel - np.outer(tt, xax) - np.outer(cens[idx, 0], dz) - np.outer(cens[idx, 1], radv); th = np.arctan2(r @ radv, r @ dz)
on = (tt > -.05) & (np.linalg.norm(rel - np.outer(tt, xax), axis=1) < .16) & (bvv[:, 0] * sx > a0[0] * sx - .06)
span = Ltot + .13; col[:, 0] = np.clip(tt / span, 0, 1); col[:, 1] = np.cos(th) * .5 + .5; col[:, 2] = np.sin(th) * .5 + .5; col[:, 3] = 1; col[~on] = (0, .5, .5, 1)
fing_b = fing[used]; exc = np.linalg.norm(r, axis=1) - Rm[idx, (np.round(th / (2 * math.pi) * NA).astype(int)) % NA]   # duim en alles buiten het profiel wordt nooit door verband verborgen
msk = np.minimum(np.clip(.5 + (.0025 - exc) / .006, 0, 1), np.clip(.5 + (.25 - fing_b) * 1.6, 0, 1)); ed_ = np.array([e.vertices[:] for e in body.data.edges]); deg_ = np.maximum(np.bincount(ed_.ravel(), minlength=len(msk)), 1)
for _ in range(3): msk = .5 * msk + .5 * (np.bincount(ed_[:, 0], msk[ed_[:, 1]], len(msk)) + np.bincount(ed_[:, 1], msk[ed_[:, 0]], len(msk))) / deg_   # vloeiende overgang: geen rafels langs de driehoeken
col[on, 3] = msk[on]
ca.data.foreach_set("color", col.ravel()); meta["limb_span"] = span
meta["rest"] = {b["name"]: {"head": G(jt(b["head"])), "tail": G(jt(b["tail"]))} for b in kept}
print("PROFIEL R mm min/max", np.nanmin(Rm) * 1000, np.nanmax(Rm) * 1000, "botdiepte", Dm.min() * 1000, Dm.max() * 1000, "gat", hole.sum(), "pols t", tw, "L", Ltot)
exec(open(os.path.join(mhlib.HERE, "long.py")).read())
