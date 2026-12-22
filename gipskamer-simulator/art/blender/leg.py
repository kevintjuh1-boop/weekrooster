# Vervolg van anatomy.py voor een beenpatient: losse botten van onderbeen en voet, breukvlak in het kuitbeen, spieren en gebogen profiel.
bl = lambda v: B(np.asarray(v, float))   # Y-omhoog -> Blender
Bax, Bd, Blat, Bfw = bl(a_ax), bl(a_d), bl(a_lat), bl(a_fw)
fv, ff_, _ = fitted[f"fibula_{side}"]; tv = fitted[f"tibia_{side}"][0]
tip = end(fv, Bax, .02) @ Bax; fr_t = tip - .040; bone_t = {}; seen = {}
cen = fv[np.abs(fv @ Bax - fr_t) < .012].mean(0)
def side_of(p):   # schuin vlak: voor laag, achter hoog
    d = np.array(p) - cen; q_ = Vector(np.array(p) * 260); return d @ Bax - .95 * (d @ Bd) - (.0016 * noise.noise(q_) + .0010 * noise.noise(q_ * 2.7))
for n_ in det:
    v, fc, bn = fitted[n_]; big = not n_.startswith("voet"); ob = plain(n_, v, fc, bone_mat, bn, .0013 if big else .0010)
    if n_.startswith("fibula"):
        bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.triangulate(bm, faces=bm.faces)
        for tag, sg_ in (("fibula_proximaal", -1), ("fibula_distaal", 1)):
            b2 = bm.copy(); val = {vv.index: side_of(vv.co) * sg_ for vv in b2.verts}; b2.faces.ensure_lookup_table()
            bmesh.ops.delete(b2, geom=[f for f in b2.faces if sum(val[x.index] > 0 for x in f.verts) < 2], context="FACES")
            for vv in b2.verts:
                if vv.is_boundary: vv.co -= Vector(Bax) * side_of(vv.co) * .8
            r_ = bmesh.ops.triangle_fill(b2, edges=[e for e in b2.edges if e.is_boundary], use_beauty=True, use_dissolve=False)
            for g_ in r_["geom"]:
                if isinstance(g_, bmesh.types.BMFace): g_.material_index = 1; g_.smooth = False
            bmesh.ops.recalc_face_normals(b2, faces=b2.faces); m2 = bpy.data.meshes.new(tag); b2.to_mesh(m2); b2.free(); m2.materials.append(bone_mat); m2.materials.append(tendon)
            o2 = bpy.data.objects.new(tag, m2); bpy.context.scene.collection.objects.link(o2); bone_t[tag] = bn
        bm.free(); ob.name = "fibula_gaaf"; bone_t["fibula_gaaf"] = bn; continue
    if big: ob.name = "tibia"
    else:
        l = SK[n_[5:-2]]; kind = "metatars" if "metatars" in l else "teen" if "phalan" in l else "hielbeen" if "calcan" in l else "sprongbeen" if "talus" in l else "voetwortel"
        seen[kind] = seen.get(kind, 0) + 1; ob.name = f"{kind}{seen[kind]}" if kind in ("metatars", "teen", "voetwortel") else kind
    bone_t[ob.name] = bn
print("PROFIEL botten", sorted(bone_t)); meta["fracture_center"] = [float(x) for x in cen]; meta["bones"] = bone_t; meta["limb"] = "leg"
# spieren (opleidingslaag)
sl = side.lower(); f2_, f3_, an_, kn_ = LEGF[side]; mv, mf = [], []
for k, (v, fc) in rawm.items():
    if k in (f"calf_{sl}", f"shin_muscles_{sl}", f"foot_muscles_{sl}"):
        o_ = sum(len(x) for x in mv); mv.append(f3_(v) if k.startswith("foot") else f2_(v)); mf += [tuple(i + o_ for i in f) for f in fc]
mw = inside(np.concatenate(mv), .0015, 0); sp = plain("spieren_onderbeen", mw, mf, muscle_mat, None); bpy.context.view_layer.objects.active = sp
m_ = sp.modifiers.new("d", "DECIMATE"); m_.ratio = .3; bpy.ops.object.modifier_apply(modifier="d")
co_ = np.array([v.co for v in sp.data.vertices]); uw = np.clip(((co_ - bl(LA)) @ Bax) / .03 + .5, 0, 1)
for bn_, w_ in ((f"lowerleg01.{side}", 1 - uw), (f"foot.{side}", uw)):
    g_ = sp.vertex_groups.new(name=bn_); [g_.add([i], float(w_[i]), "REPLACE") for i in range(len(co_)) if w_[i] > .01]
sp.parent = rig; sp.modifiers.new("Armature", "ARMATURE").object = rig
# ---------------------------------------------------------------- profiel langs de gebogen hartlijn
NT, NA = 132, 72; T0, T1 = .022, TMTP + .006
bv = B(P[:13380] * S); near = (P[:13380, 0] * sg > 0) & (P[:13380, 1] * S < LK[1] + .12)
skin_t = BVHTree.FromPolygons([Vector(x) for x in bv], [tuple(int(i) for i in f) for f in F[near[F].all(1)]])
bonev, bonef = [], []
for n_ in det:
    v, fc, _b = fitted[n_]; o_ = len(bonev); bonev += [Vector(x) for x in v]; bonef += [tuple(int(i) + o_ for i in f) for f in fc]
bone_bvh = BVHTree.FromPolygons(bonev, bonef)
rows = np.linspace(T0, T1, NT); FR = [[bl(x) for x in leg_frame(t)] for t in rows]; Rm = np.full((NT, NA), np.nan); Dm = np.full((NT, NA), np.nan); cens = np.zeros((NT, 2))
for i, (c, x_, d_) in enumerate(FR):
    inb = TB - .015 < rows[i] < TB + BR * BA + .012; o_ = np.zeros(2)
    for _ in range(4):   # zwaartepunt van de doorsnede; herhalen omdat de voorvoet laag en plat is
        pts = []
        for j in range(36):
            th = 2 * math.pi * j / 36; d = d_ * math.cos(th) + Blat * math.sin(th); h_ = skin_t.ray_cast(Vector(c + d_ * o_[0] + Blat * o_[1]), Vector(d), .16)
            if h_[0]: pts.append(np.array(h_[0]) - c)
        if not pts: o_ *= .5; continue
        pts = np.array(pts); u_, w_ = pts @ d_, pts @ Blat; o_ = np.array([0 if inb else np.clip((u_.min() + u_.max()) / 2, -.026, .026), (w_.min() + w_.max()) / 2])
    cens[i] = o_
k_ = np.hanning(17); k_ /= k_.sum(); cens = np.stack([np.convolve(np.pad(cens[:, q], 8, mode="edge"), k_, "valid") for q in (0, 1)], 1)
for i, (c, x_, d_) in enumerate(FR):
    c = c + d_ * cens[i, 0] + Blat * cens[i, 1]
    for j in range(NA):
        th = 2 * math.pi * j / NA; d = d_ * math.cos(th) + Blat * math.sin(th); h_ = skin_t.ray_cast(Vector(c), Vector(d), .16)
        if h_[0]: Rm[i, j] = h_[3]; nb = bone_bvh.find_nearest(h_[0]); Dm[i, j] = nb[3] if nb[0] else .02
print("PROFIEL missers", int(np.isnan(Rm).sum()))
for M in (Rm, Dm):
    for i in range(NT):
        r = M[i]; ok = ~np.isnan(r)
        if ok.sum() > 8: x = np.arange(NA); M[i] = np.interp(x, np.concatenate([x[ok] - NA, x[ok], x[ok] + NA]), np.tile(r[ok], 3))
        elif i: M[i] = M[i - 1]
for _ in range(2): Rm = (np.roll(Rm, 1, 1) + 2 * Rm + np.roll(Rm, -1, 1)) / 4; Rm[1:-1] = (Rm[:-2] + 2 * Rm[1:-1] + Rm[2:]) / 4
bi = [i for i in range(NT) if TB <= rows[i] <= TB + BR * BA]; print("PROFIEL ruimte tot draaipunt (mm)", (BR - (Rm[bi, 0] + cens[bi, 0]).max()) * 1000, "hiel", Rm[bi, NA // 2].max() * 1000)
def G(v): return [float(v[0]), float(v[2]), float(-v[1])]
def tth(p):
    q = np.array([p[0], p[2], -p[1]]); t = float(leg_t(q)[0]); c, x_, d_ = leg_frame(t); i = int(np.clip((t - T0) / (T1 - T0) * (NT - 1), 0, NT - 1)); r = q - c - d_ * cens[i, 0] - a_lat * cens[i, 1]
    return [t, float(math.atan2(r @ a_lat, r @ d_))]
foot = np.concatenate([fitted[n_][0] for n_ in det if n_.startswith("voet")]); low = foot[(foot @ Bax) > np.quantile(foot @ Bax, .3)]
mal = tv[(tv @ Bax) > (tv @ Bax).max() - .02]
lm = {"buitenenkel": end(fv, Bax, .02), "binnenenkel": end(mal, -Blat, .1), "hiel": end(foot, -Bfw, .02), "buitenrand van de voet": end(foot[np.abs((foot - bl(LA)) @ Bfw - .05) < .02], Blat, .1), "knobbel onder de knie": end(fv, -Bax, .03), "plek van de breuk": cen}
meta["landmarks"] = {k: {"pos": G(v), "t_theta": tth(v)} for k, v in lm.items()}
meta["profile"] = {"nt": NT, "na": NA, "t0": T0, "t1": T1, "t_wrist": TW, "t_mcp": TMTP, "t_fracture": tth(cen)[0], "origin": list(map(float, LK)), "axis": list(map(float, a_ax)), "dorsal": list(map(float, a_d)), "radial": list(map(float, a_lat)),
  "bend_t": TB, "bend_r": BR, "bend_a": BA, "pivot": list(map(float, LP)), "center": np.round(cens, 5).ravel().tolist(), "radius": np.round(Rm, 5).ravel().tolist(), "bone_depth": np.round(Dm, 5).ravel().tolist(),
  "thumb_hole": [0] * (NT * NA), "swell": [float(leg_swell(t)) for t in rows], "bone": f"lowerleg01.{side}"}
meta["fracture_center"] = G(cen); meta["fracture_axes"] = {"axis": G(Bax), "dorsal": G(Blat), "radial": G(Bd)}
ca = body.data.color_attributes.new("Limb", "FLOAT_COLOR", "POINT"); bvv = np.array([v.co for v in body.data.vertices]); vy = np.stack([bvv[:, 0], bvv[:, 2], -bvv[:, 1]], 1)
tt = leg_t(vy); col = np.zeros((len(vy), 4), np.float32); th = np.zeros(len(vy)); on = (vy[:, 0] * sg > 0) & (vy[:, 1] < LK[1] + .05)
for i in np.nonzero(on)[0]:
    c, x_, d_ = leg_frame(tt[i]); k = int(np.clip((tt[i] - T0) / (T1 - T0) * (NT - 1), 0, NT - 1)); r = vy[i] - c - d_ * cens[k, 0] - a_lat * cens[k, 1]; th[i] = math.atan2(r @ a_lat, r @ d_)
span = TMTP + .12; col[:, 0] = np.clip(tt / span, 0, 1); col[:, 1] = np.cos(th) * .5 + .5; col[:, 2] = np.sin(th) * .5 + .5; col[:, 3] = 1; col[~on] = (0, .5, .5, 1)
ca.data.foreach_set("color", col.ravel()); meta["limb_span"] = span; meta["rest"] = {b["name"]: {"head": G(jt(b["head"])), "tail": G(jt(b["tail"]))} for b in kept}
print("PROFIEL R mm", Rm.min() * 1000, Rm.max() * 1000, "botdiepte", Dm.min() * 1000, Dm.max() * 1000)
exec(open(os.path.join(mhlib.HERE, "long.py")).read())
