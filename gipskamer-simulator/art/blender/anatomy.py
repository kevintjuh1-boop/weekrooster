# Wordt uitgevoerd in de context van build_characters.py: botten passend maken + profiel meten.
import glob
SK = {x["key"]: x["label"].lower() for x in json.load(open(os.path.join(CACHE, "glb", "skeleton-catalog.json")))}
GR = {x["key"]: x["group"] for x in json.load(open(os.path.join(CACHE, "glb", "skeleton-catalog.json")))}
def import_glb(f):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(CACHE, "glb", f)); r = {}
    for o in set(bpy.data.objects) - before:
        if o.type == "MESH":
            v = np.array([o.matrix_world @ x.co for x in o.data.vertices]); r[o.name.split(".")[0]] = (v, [tuple(p.vertices) for p in o.data.polygons])
    for o in set(bpy.data.objects) - before: bpy.data.objects.remove(o)
    return r
raw = import_glb("skeleton.glb"); rawm = import_glb("anatomy.glb")
sd = "left" if side == "L" else "right"; sx = 1 if side == "L" else -1
def one(txt, grp=None):
    c = [k for k, l in SK.items() if txt in l and (grp is None or GR[k] == grp)]
    assert c, txt; return c[0]
def end(v, d, frac=.04):   # gemiddelde van het uiteinde in richting d
    t = v @ np.array(d); hi = t >= np.quantile(t, 1 - frac); return v[hi].mean(0)
class Frame:   # affiene afbeelding bron->doel: as a->b met referentierichting r
    def __init__(s, a, b, r, A, B_, R, rad=None):
        def fr(a, b, r):
            x = b - a; L = np.linalg.norm(x); x = x / L; y = r - x * (r @ x); y /= np.linalg.norm(y); return np.stack([x, y, np.cross(x, y)], 1), L
        s.a, s.A = np.array(a), np.array(A); s.f, l = fr(np.array(a), np.array(b), np.array(r)); s.g, L = fr(np.array(A), np.array(B_), np.array(R))
        k = L / l; s.s = np.array([k, rad or k, rad or k])
    def __call__(s, v): return ((v - s.a) @ s.f * s.s) @ s.g.T + s.A
def jt(k): return B(J[k])
fitted = {}   # naam -> (verts, faces, rigbot)
UP = np.array([0, 0, 1.]); FW = np.array([0, -1., 0])
for sn, sw in (("L", "left"), ("R", "right")):
    q = 1 if sn == "L" else -1
    b = lambda t, g=None: raw[one(f"{sw} {t}", g)][0]
    hum, rad, ul = b("humerus"), b("radius"), b("ulna")
    sho = end(hum, UP, .12); elb = end(hum, -UP, .05); sca, lun, cap = b("scaphoid"), b("lunate"), b("capitate")
    wri = (end(rad, -UP, .04) * 2 + sca.mean(0) + lun.mean(0)) / 4
    mcs = {n_: raw[one(f"{sw} {n_} metacarpal", None)] for n_ in ("first", "second", "third", "fourth", "fifth")}
    heads = {n_: end(v[0], -UP, .12) for n_, v in mcs.items()}
    r_src = heads["second"] - heads["fifth"]
    E_, W_ = jt(f"lowerarm01.{sn}____head"), jt(f"wrist.{sn}____head")
    H = {n_: jt(f"metacarpal{i}.{sn}____tail") for i, n_ in ((1, "second"), (2, "third"), (3, "fourth"), (4, "fifth"))}
    r_dst = H["second"] - H["fifth"]
    kf = np.linalg.norm(W_ - E_) / np.linalg.norm(wri - elb)
    ff = Frame(elb, wri, r_src, E_, W_, r_dst, kf * .92)
    fitted[f"radius_{sn}"] = (ff(rad), raw[one(f"{sw} radius")][1], f"lowerarm01.{sn}"); fitted[f"ulna_{sn}"] = (ff(ul), raw[one(f"{sw} ulna")][1], f"lowerarm01.{sn}")
    fu = Frame(sho, elb, r_src * 0 + np.array([q, 0, 0]), jt(f"upperarm01.{sn}____head"), E_, np.array([q, 0, 1.])); fitted[f"humerus_{sn}"] = (fu(hum), raw[one(f"{sw} humerus")][1], f"upperarm01.{sn}")
    hs = np.linalg.norm(r_dst) / np.linalg.norm(r_src)
    fh = Frame(wri, heads["third"], r_src, W_, H["third"], r_dst, hs)
    for c in ("scaphoid", "lunate", "triquetral", "pisiform", "trapezium", "trapezoid", "capitate", "hamate"):
        k = one(f"{sw} {c}"); fitted[f"{c}_{sn}"] = (fh(raw[k][0]), raw[k][1], f"wrist.{sn}")
    MC = {}
    for i, n_ in enumerate(("first", "second", "third", "fourth", "fifth")):
        v, fc = mcs[n_]; ba = end(v, UP, .15)
        if n_ == "first": A_, D_, bn = fh(ba), jt(f"finger1-1.{sn}____tail"), f"finger1-1.{sn}"
        else: A_, D_, bn = fh(ba), H[n_], f"metacarpal{i}.{sn}"
        nrm_s = np.cross(heads["third"] - wri, r_src); nrm_d = np.cross(H["third"] - W_, r_dst)
        fm = Frame(ba, heads[n_], nrm_s, A_, D_, nrm_d, hs); fitted[f"metacarpaal{i+1}_{sn}"] = (fm(v), fc, bn)
    ph = [k for k, l in SK.items() if "phalanx" in l and GR[k] == f"hand_{sn.lower()}"]
    for k in ph:
        l = SK[k]; f_ = 1 + next(i for i, w in enumerate(("thumb", "index", "middle finger", "ring", "little")) if w in l)
        g_ = 1 if "proximal" in l else 2 if "middle" in l and not l.startswith("middle finger") and "middle phal" in l else 3
        seg = g_ + (1 if f_ == 1 and g_ == 1 else 0)
        v, fc = raw[k]; ax_ = end(v, -UP, .1) - end(v, UP, .1); a_, b_ = end(v, -ax_, .1), end(v, ax_, .1); bn = f"finger{f_}-{seg}.{sn}"
        tl = jt(bn + "____tail"); hd = jt(bn + "____head"); tl = hd + (tl - hd) * (.86 if g_ == 3 else 1.)
        fp = Frame(a_, b_, nrm_s, hd, tl, nrm_d, hs * .95); fitted[f"falanx{f_}_{g_}_{sn}"] = (fp(v), fc, bn)
    # benen
    fem, tib = b("femur"), b("tibia"); hip = end(fem, UP, .15); kn = end(fem, -UP, .05); an = end(tib, -UP, .05); X = np.array([q, 0, 0.])
    HJ, KJ, AJ = jt(f"upperleg01.{sn}____head"), jt(f"lowerleg01.{sn}____head"), jt(f"foot.{sn}____head")
    f1, f2 = Frame(hip, kn, X, HJ, KJ, X), Frame(kn, an, X, KJ, AJ, X)
    fitted[f"femur_{sn}"] = (f1(fem), raw[one(f"{sw} femur")][1], f"upperleg01.{sn}")
    for t in ("tibia", "fibula", "patella"): fitted[f"{t}_{sn}"] = (f2(b(t)), raw[one(f"{sw} {t}")][1], f"lowerleg01.{sn}")
    toe = end(np.concatenate([raw[k][0] for k in raw if GR[k] == f"foot_{sn.lower()}"]), FW, .02)
    f3 = Frame(an, toe, X, AJ, jt(f"toe2-3.{sn}____tail") * .97 + AJ * .03, X)
    for k in raw:
        if GR[k] == f"foot_{sn.lower()}": fitted[f"voet_{k}_{sn}"] = (f3(raw[k][0]), raw[k][1], f"foot.{sn}")
# romp + schedel
C = lambda k: raw[one(k)][0].mean(0)
cX = np.array([1., 0, 0])
fsp = [("c7", C("seventh cervical vertebra"), jt("neck01____head")), ("l5", C("fifth lumbar vertebra"), jt("spine05____head"))]
ft = Frame(fsp[1][1], fsp[0][1], cX, fsp[1][2] - FW * -.0, fsp[0][2], cX)
sk_top = end(np.concatenate([raw[k][0] for k in raw if GR[k] == "skull"]), UP, .01); hv = B(P[:13380] * S); head_top = hv[hv[:, 2].argmax()] - np.array([0, 0, .012])
c3 = C("third cervical vertebra"); neckT = jt("head____head")
fhd = Frame(c3, sk_top, cX, neckT - np.array([0, 0, .03]), head_top, cX); fnk = Frame(fsp[0][1], c3, cX, fsp[0][2], neckT - np.array([0, 0, .03]), cX, ft.s[1])
for k, (v, fc) in raw.items():
    g = GR[k]
    if g in ("skull", "mandible", "teeth"): fitted["schedel_" + k] = (fhd(v), fc, "head")
    elif g == "spine_cervical": fitted["nek_" + k] = (fnk(v), fc, "neck01")
    elif g.startswith(("spine", "ribs", "sternum", "clavicle", "scapula")):
        w = ft(v); fitted["romp_" + k] = (w, fc, "spine02" if g != "spine_lumbar" else "spine04")
    elif g == "pelvis": fitted["bekken_" + k] = (ft(v), fc, "root")

# --- botten binnen de huid brengen: eerst per bot verschuiven, dan resterende uitsteeksels terugduwen
skin_full = BVHTree.FromPolygons([Vector(x) for x in B(P[:13380] * S)], [tuple(int(i) for i in f) for f in F])
def inside(V, depth, rigid=12):
    V = V.copy()
    def corr(V):
        D = np.zeros_like(V)
        for i, v in enumerate(V):
            c, n, _, d = skin_full.find_nearest(Vector(v)); s_ = (Vector(v) - c).dot(n)
            if s_ > -depth: D[i] = np.array(c - n * depth) - v
        return D
    for _ in range(rigid):
        D = corr(V); m_ = np.linalg.norm(D, axis=1) > 1e-6
        if m_.mean() < .02: break
        V += D[m_].mean(0) * min(1., m_.mean() * 2 + .3)
    return V + corr(V)
for n_ in list(fitted):
    v, fc, bn = fitted[n_]; k_ = n_.split("_")[0]
    small = k_.rstrip("12345") in ("scaphoid", "lunate", "triquetral", "pisiform", "trapezium", "trapezoid", "capitate", "hamate", "metacarpaal", "falanx") or n_.startswith("falanx")
    dp = .0022 if small else .003 if k_ in ("radius", "ulna") else .005
    fitted[n_] = (inside(v, dp, 12 if small or k_ in ("radius", "ulna", "humerus", "femur", "tibia", "fibula", "patella", "voet") else 0), fc, bn)

bone_mat = material("bot", None, False, .55, (.87, .80, .66)); muscle_mat = material("spier", None, False, .45, (.48, .09, .07)); tendon = material("merg", None, False, .8, (.55, .16, .12))
kset = {b["name"]: b for b in kept}
def plain(nm, V, Fc, mat, bone, remesh=None):
    me = bpy.data.meshes.new(nm); me.from_pydata([tuple(x) for x in V], [], [tuple(f) for f in Fc]); me.update()
    ob = bpy.data.objects.new(nm, me); bpy.context.scene.collection.objects.link(ob); me.materials.append(mat)
    bpy.context.view_layer.objects.active = ob
    def app(t, **kw):
        m = ob.modifiers.new("m", t); [setattr(m, a, b_) for a, b_ in kw.items()]; bpy.ops.object.modifier_apply(modifier="m")
    app("WELD", merge_threshold=1e-5)
    if remesh:
        app("SUBSURF", levels=2, render_levels=2); app("REMESH", mode="VOXEL", voxel_size=remesh); app("SMOOTH", factor=.5, iterations=6); app("DECIMATE", ratio=.4)
    me = ob.data; me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); return ob
def skin_rigid(ob, bone):
    g = ob.vertex_groups.new(name=bone); g.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE"); return ob
det = [n_ for n_ in fitted if n_.endswith("_" + side) and n_.split("_")[0].rstrip("12345") in
       ("radius", "ulna", "scaphoid", "lunate", "triquetral", "pisiform", "trapezium", "trapezoid", "capitate", "hamate", "metacarpaal", "falanx")]
# --- alle overige botten: een geskinde mesh
allv, allf, grp_ = [], [], {}
for n_, (v, fc, bn) in fitted.items():
    if n_ in det: continue
    o_ = sum(len(x) for x in allv); allv.append(v); allf += [tuple(int(i) + o_ for i in f) for f in fc]; grp_.setdefault(bn, []).extend(range(o_, o_ + len(v)))
sk = plain("skelet", np.concatenate(allv), allf, bone_mat, None) if False else None
me = bpy.data.meshes.new("skelet"); me.from_pydata([tuple(x) for x in np.concatenate(allv)], [], allf); me.materials.append(bone_mat); me.update()
me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); sko = bpy.data.objects.new("skelet", me); bpy.context.scene.collection.objects.link(sko)
for bn, ii in grp_.items(): sko.vertex_groups.new(name=bn).add(ii, 1.0, "REPLACE")
_md = sko.modifiers.new("d", "DECIMATE"); _md.ratio = .22; bpy.context.view_layer.objects.active = sko; bpy.ops.object.modifier_apply(modifier="d")
sko.parent = rig; sko.modifiers.new("Armature", "ARMATURE").object = rig

# --- detailbotten van de aangedane arm: losse meshes, radius met echt fractuurvlak
rv, rf, _ = fitted[f"radius_{side}"]; Wj, Ej = jt(f"wrist.{side}____head"), jt(f"lowerarm01.{side}____head"); axs = (Wj - Ej) / np.linalg.norm(Wj - Ej)
rend = end(rv, axs, .03) @ axs; fr_t = rend - .024
Hd = jt(f"metacarpal1.{side}____tail") - jt(f"metacarpal4.{side}____tail"); radial = Hd - axs * (Hd @ axs); radial /= np.linalg.norm(radial)
dors = np.cross(axs, radial); dors = dors if dors[2] > 0 else -dors   # rustpose: handrug boven
bone_t = {}
for n_ in det:
    v, fc, bn = fitted[n_]; big = n_.startswith(("radius", "ulna")); ob = plain(n_, v, fc, bone_mat, bn, .0011 if big else .00075)
    if n_.startswith("radius"):
        cen = v[np.abs(v @ axs - fr_t) < .01].mean(0)
        def side_of(p):
            d = np.array(p) - cen; q_ = Vector(np.array(p) * 260)
            return d @ axs + .10 * (d @ dors) - (.0018 * noise.noise(q_) + .0011 * noise.noise(q_ * 2.7))
        bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.triangulate(bm, faces=bm.faces)
        for tag, sg_ in (("radius_proximaal", -1), ("radius_distaal", 1)):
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
meta["fracture_center"] = [float(x) for x in cen]; meta["bones"] = bone_t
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
meta["fracture_center"] = G(cen); meta["fracture_axes"] = {"axis": G(axs), "dorsal": G(dors), "radial": G(radial)}
# vertexkleur: (t, cos, sin, masker) voor huid- en drukweergave in de shader
ca = body.data.color_attributes.new("Limb", "BYTE_COLOR" if False else "FLOAT_COLOR", "POINT"); bvv = np.array([v.co for v in body.data.vertices]); col = np.zeros((len(bvv), 4), np.float32)
rel = bvv - a0; tt = rel @ xax; idx = np.clip(((tt - T0) / (T1 - T0) * (NT - 1)).astype(int), 0, NT - 1)
r = rel - np.outer(tt, xax) - np.outer(cens[idx, 0], dz) - np.outer(cens[idx, 1], radv); th = np.arctan2(r @ radv, r @ dz)
on = (tt > -.05) & (np.linalg.norm(rel - np.outer(tt, xax), axis=1) < .16) & (bvv[:, 0] * sx > a0[0] * sx - .06)
span = Ltot + .13; col[:, 0] = np.clip(tt / span, 0, 1); col[:, 1] = np.cos(th) * .5 + .5; col[:, 2] = np.sin(th) * .5 + .5; col[:, 3] = 1; col[~on] = (0, .5, .5, 1)
fing_b = fing[used]; col[(fing_b > .25) | (np.linalg.norm(r, axis=1) > Rm[idx, (np.round(th / (2 * math.pi) * NA).astype(int)) % NA] + .006), 3] = 0   # duim en alles buiten het profiel wordt nooit door verband verborgen
ca.data.foreach_set("color", col.ravel()); meta["limb_span"] = span
meta["rest"] = {b["name"]: {"head": G(jt(b["head"])), "tail": G(jt(b["tail"]))} for b in kept}
print("PROFIEL R mm min/max", np.nanmin(Rm) * 1000, np.nanmax(Rm) * 1000, "botdiepte", Dm.min() * 1000, Dm.max() * 1000, "gat", hole.sum(), "pols t", tw, "L", Ltot)
