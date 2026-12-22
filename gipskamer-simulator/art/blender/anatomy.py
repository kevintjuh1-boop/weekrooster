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
LEGF = {}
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
    LEGF[sn] = (f2, f3, an, kn)
    for k in raw:
        if GR[k] == f"foot_{sn.lower()}": fitted[f"voet_{k}_{sn}"] = (f3(raw[k][0]), raw[k][1], f"foot.{sn}")
    # enkelgewricht sluiten: scheen- en kuitbeen zo ver verlengen dat de gewrichtsspleet 3,5 mm is
    ax_ = (AJ - KJ) / np.linalg.norm(AJ - KJ); tb_ = fitted[f"tibia_{sn}"][0]; ft_ = np.concatenate([v[0] for k_, v in fitted.items() if k_.startswith("voet_") and k_.endswith("_" + sn)])
    s_ = tb_ @ ax_; lo_ = tb_[s_ > s_.max() - .025]; gaps = []
    for q_ in ft_[(ft_ @ ax_) < np.quantile(ft_ @ ax_, .04)]:
        d_ = lo_ - q_; d_ = d_ - np.outer(d_ @ ax_, ax_); nr = np.linalg.norm(d_, axis=1) < .005
        if nr.any(): gaps.append(float(q_ @ ax_ - (lo_[nr] @ ax_).max()))
    if gaps:
        g_ = float(np.median(gaps)) - .0035; k0 = tb_ @ ax_; k0 = k0.min(); L_ = s_.max() - k0; print("PROFIEL spleet", sn, round((g_ + .0035) * 1000, 1), "mm", len(gaps))
        for t in ("tibia", "fibula"):
            v_, f_, b_ = fitted[f"{t}_{sn}"]; fitted[f"{t}_{sn}"] = (v_ + np.outer(np.clip((v_ @ ax_ - k0) / L_, 0, 2) * g_, ax_), f_, b_)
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
LEG = cfg.get("limb") == "leg"
if LEG: det = [n_ for n_ in fitted if n_.endswith("_" + side) and n_.split("_")[0] in ("tibia", "fibula", "voet")]
else: det = [n_ for n_ in fitted if n_.endswith("_" + side) and n_.split("_")[0].rstrip("12345") in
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

exec(open(os.path.join(mhlib.HERE, "leg.py" if LEG else "arm.py")).read())
# --- botten van het gewricht erboven: los, voor breuken bij elleboog en knie en voor de foto's daarvan
for nm_ in (("femur", "patella") if LEG else ("humerus",)):
    v, fc, bn = fitted[f"{nm_}_{side}"]; plain(nm_, v, fc, bone_mat, bn, .0011 if nm_ == "patella" else .0019); meta["bones"][nm_] = bn
_pt = {"scaphoid": fitted[f"scaphoid_{side}"][0].mean(0), "duim": fitted[f"metacarpaal1_{side}"][0].mean(0), "olecranon": end(fitted[f"ulna_{side}"][0], fitted[f"ulna_{side}"][0].mean(0) * 0 + np.array(jt(f"lowerarm01.{side}____head") - jt(f"wrist.{side}____head")), .02), "radiuskop": end(fitted[f"radius_{side}"][0], np.array(jt(f"lowerarm01.{side}____head") - jt(f"wrist.{side}____head")), .04)} if not LEG else {"knieschijf": fitted[f"patella_{side}"][0].mean(0)}
meta["points"] = {k_: G(v_) for k_, v_ in _pt.items()}; print("PUNTEN", meta["points"])
