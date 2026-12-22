"""blender -b --factory-startup -P build_characters.py -- <naam> <uitvoermap>
Bouwt een gerigd personage (lichaam, kleding, haar, expressies) en, voor patienten,
anatomisch passende botten + een radiaal ledemaatprofiel voor de gipsengine."""
import bpy, bmesh, sys, os, json, math, shutil
import numpy as np
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mhlib
from mhlib import MH, load_pack, SRC, CACHE

name, out = sys.argv[sys.argv.index("--") + 1:][:2]
os.makedirs(out, exist_ok=True)
import re
_all = json.load(open(os.path.join(mhlib.HERE, "characters.json"))); base_name = name; TRAUMA = re.fullmatch(r"(patient_\w+)_(arm|been)_([LR])", name)
if TRAUMA:   # zware val: zelfde persoon, een ander ledemaat uitgewerkt; kleding is overal opengeknipt
    base_name = TRAUMA[1]; cfg = dict(_all[base_name]); cfg["limb"] = "leg" if TRAUMA[2] == "been" else "arm"; cfg["side"] = TRAUMA[3]
else: cfg = _all[name]
bpy.ops.wm.read_factory_settings(use_empty=True)
mh = MH()
S = 0.1  # decimeter -> meter
def B(v):  # MakeHuman Y-up -> Blender Z-up
    v = np.asarray(v, float); return np.stack([v[..., 0], -v[..., 2], v[..., 1]], -1)

# ---------------------------------------------------------------- lichaamsvorm
P = mh.base.copy()
sex, age, wt = cfg["sex"], cfg["age"], cfg["weight"]
race = "african" if "african" in cfg["skin"] else "asian" if "asian" in cfg["skin"] else "caucasian"
wy, wo = 1 - age, age
wname = "maxweight" if wt > 0 else "minweight"
hname = "maxheight" if cfg["height"] > 0 else "minheight"
for a, w in ((("child", 1.0),) if cfg.get("child") else (("young", wy), ("old", wo))):
    mh.apply(P, f"macrodetails/{race}-{sex}-{a}", w)
    mh.apply(P, f"macrodetails/universal-{sex}-{a}-averagemuscle-averageweight", w * (1 - abs(wt)))
    mh.apply(P, f"macrodetails/universal-{sex}-{a}-averagemuscle-{wname}", w * abs(wt))
    mh.apply(P, f"macrodetails/height/{sex}-{a}-averagemuscle-averageweight-{hname}", w * abs(cfg["height"]))
    mh.apply(P, f"macrodetails/proportions/{sex}-{a}-averagemuscle-averageweight-idealproportions", w * .5)
    if sex == "female":
        mh.apply(P, f"breast/female-{a}-averagemuscle-averageweight-averagecup-averagefirmness" if f"breast/female-{a}-averagemuscle-averageweight-averagecup-averagefirmness" in mh.tmeta["targets"] else "", 0)

# eigen gezicht: {"nose/nose-hump-incr": .4, ...}; "lr:" = links en rechts tegelijk
for t, w in cfg.get("gezicht", {}).items():
    for n_ in ([t[3:].replace("*", q) for q in "lr"] if t.startswith("lr:") else [t]): mh.apply(P, n_, w)
E = "expression/units/caucasian/"
EXPR = {
 "pijn": [("eye-left-slit", .8), ("eye-right-slit", .8), ("eye-left-closure", .35), ("eye-right-closure", .35), ("eyebrows-left-down", .9), ("eyebrows-right-down", .9),
          ("eyebrows-left-inner-up", .4), ("eyebrows-right-inner-up", .4), ("nose-left-elevation", .7), ("nose-right-elevation", .7), ("mouth-retraction", .7), ("mouth-upward-retraction", .35), ("mouth-compression", .3)],
 "zorgen": [("eyebrows-left-inner-up", 1), ("eyebrows-right-inner-up", 1), ("mouth-depression", .5), ("mouth-compression", .25)],
 "glimlach": [("mouth-corner-puller", .8), ("eye-left-slit", .3), ("eye-right-slit", .3)],
 "knipperen": [("eye-left-closure", 1), ("eye-right-closure", 1)],
 "praten": [("mouth-open", .45), ("mouth-part-later", .3)],
}
zmin = P[:13380, 1].min(); P[:, 1] -= zmin
KEYS = {}
for k, lst in EXPR.items():
    Q = P.copy()
    for t, w in lst: mh.apply(Q, E + t, w)
    KEYS[k] = Q
J = mh.joints(P)
J = {k: v * S for k, v in J.items()}

# ---------------------------------------------------------------- rig (gezichtsbotten -> hoofd)
drop = ("breast", "levator", "oculi", "orbicularis", "oris", "risorius", "special", "temporalis", "tongue", "jaw")
par = {b["name"]: b["parent"] for b in mh.bones}
def keep(b):
    while b and b.startswith(drop): b = par[b]
    if b in ("spine02",) : return b
    return b or "head"
kept = [b for b in mh.bones if not b["name"].startswith(drop)]
bone_idx = [b["name"] for b in mh.bones]
arm = bpy.data.armatures.new("Rig"); rig = bpy.data.objects.new(name, arm)
bpy.context.scene.collection.objects.link(rig); bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for b in kept:
    e = arm.edit_bones.new(b["name"]); e.head = B(J[b["head"]]); e.tail = B(J[b["tail"]])
    if (e.tail - e.head).length < 1e-3: e.tail = e.head + Vector((0, 0, .02))
for b in kept:
    p = keep(b["parent"]) if b["parent"] else None
    if p: arm.edit_bones[b["name"]].parent = arm.edit_bones[p]
bpy.ops.object.mode_set(mode="OBJECT")
W = np.zeros((len(P), len(kept)), np.float32); kidx = {b["name"]: i for i, b in enumerate(kept)}
for v in range(len(P)):
    for k in range(mh.wOff[v], mh.wOff[v + 1]):
        n_ = bone_idx[mh.wBone[k]]
        n_ = n_ if n_.startswith("eye") else keep(n_)
        W[v, kidx[n_]] += mh.wVal[k]

def image(fn):
    dst = os.path.join(out, "tex_" + name, os.path.basename(fn)); os.makedirs(os.path.dirname(dst), exist_ok=True)
    if not os.path.exists(dst): shutil.copy(os.path.join(SRC, "textures", fn), dst)
    im = bpy.data.images.load(dst)
    if cfg.get("hair_grey") and os.path.basename(fn).startswith(("hair_", "eyebrows_")):   # vergrijsd haar
        px = np.empty(len(im.pixels), np.float32); im.pixels.foreach_get(px); px = px.reshape(-1, 4); l = px[:, :3] @ np.array([.3, .59, .11], np.float32); g = cfg["hair_grey"]; l = np.maximum(l, .42) if os.path.basename(fn).startswith('eyebrows_') else l
        px[:, :3] = px[:, :3] * (1 - g) + (l[:, None] ** 1.25 * np.array([.92, .90, .88], np.float32)) * g; im.pixels.foreach_set(px.ravel()); im.save()
    return im
def material(nm, img, alpha=False, rough=.6, color=None):
    m = bpy.data.materials.new(nm); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes["Principled BSDF"]
    bs.inputs["Roughness"].default_value = rough
    if color: bs.inputs["Base Color"].default_value = (*color, 1)
    if img and not TRAUMA:   # de varianten lenen de texturen van het basismodel (Character._tex)
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = image(img); nt.links.new(t.outputs[0], bs.inputs["Base Color"])
        if alpha: nt.links.new(t.outputs[1], bs.inputs["Alpha"]); m.blend_method = "CLIP"; m.alpha_threshold = .4
    m.use_backface_culling = not alpha
    return m
def mesh_object(nm, V, faces, uv=None, fuv=None, mat=None, weights=None, keys=None, sizes=None):
    me = bpy.data.meshes.new(nm)
    fl = [[int(i) for i in f] for f in faces]
    me.from_pydata([tuple(x) for x in B(V * S)], [], fl); me.update()
    if uv is not None:
        l = me.uv_layers.new(name="UVMap"); flat = [int(u) for f in fuv for u in f]
        l.data.foreach_set("uv", np.asarray(uv)[flat].astype(np.float32).ravel())
    if mat: me.materials.append(mat)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    ob = bpy.data.objects.new(nm, me); bpy.context.scene.collection.objects.link(ob)
    if keys:
        ob.shape_key_add(name="Basis")
        for k, Q in keys.items():
            sk = ob.shape_key_add(name=k); sk.data.foreach_set("co", B(Q * S).astype(np.float32).ravel())
    if weights is not None:
        for j, b in enumerate(kept):
            idx = np.nonzero(weights[:, j] > .01)[0]
            if len(idx):
                g = ob.vertex_groups.new(name=b["name"])
                for i in idx: g.add([int(i)], float(weights[i, j]), "REPLACE")
        ob.parent = rig; md = ob.modifiers.new("Armature", "ARMATURE"); md.object = rig
    return ob

# ---------------------------------------------------------------- proxies (kleding, haar, ogen, wenkbrauwen)
def quads(a):
    fs = a.get("faceSizes"); fv, fu = a["faceVerts"], a["faceUVs"]
    if fs is None: return fv.reshape(-1, 4), fu.reshape(-1, 4)
    F, U, o = [], [], 0
    st = 4 if len(fv) == 4 * len(fs) else None
    for s_ in fs:
        F.append(fv[o:o + s_]); U.append(fu[o:o + s_]); o += st or s_
    return F, U
def fit(meta, a, Q):
    r = a["refs"].reshape(-1, 3); w = a["weights"].reshape(-1, 3); d = a["offsets"].reshape(-1, 3).astype(float)
    sc = np.array([abs(Q[x][i] - Q[y][i]) / ref for i, (x, y, ref) in enumerate(meta["scale"])])
    return (Q[r] * w[..., None]).sum(1) + d * sc, r, w
deleted = np.zeros(len(P), bool); parts = []
if cfg.get("hands"):   # alleen gehandschoende handen + onderarm van de speler
    for sd_ in "LR":   # hand met onderarm en een stuk bovenarm; de shader trekt de handschoen aan tot voorbij de pols
        w_ = W[:, [i for n_, i in kidx.items() if n_.endswith("." + sd_) and n_.startswith(("wrist", "metacarpal", "finger", "lowerarm", "upperarm"))]].sum(1)
        # arm strekken en verlengen: de speler ziet dan nooit waar het model ophoudt
        eb_ = np.array(J[f"lowerarm01.{sd_}____head"]) / S; wb_ = np.array(J[f"wrist.{sd_}____head"]) / S; sb_ = np.array(J[f"upperarm01.{sd_}____head"]) / S; to_ = (eb_ - wb_) / np.linalg.norm(eb_ - wb_); fr_ = (sb_ - eb_) / np.linalg.norm(sb_ - eb_)
        uw_ = W[:, [i for n_, i in kidx.items() if n_.endswith("." + sd_) and n_.startswith("upperarm")]].sum(1); al_ = np.clip((P - eb_) @ (to_ + fr_) / np.linalg.norm(to_ + fr_) / (.05 / S), 0, 1) * np.clip(uw_ * 1.0, 0, 1)
        q_ = Vector(fr_).rotation_difference(Vector(to_)); P = P.copy()
        for i_ in np.nonzero(uw_ > .02)[0]:
            v_ = Vector(P[i_] - eb_); m_ = q_.copy(); m_ = Vector(fr_).rotation_difference(Vector(fr_).lerp(Vector(to_), float(al_[i_])).normalized()); r_ = np.array(m_ @ v_); d_ = max(0.0, float(r_ @ to_)); P[i_] = eb_ + r_ + to_ * d_ * 1.1 * float(al_[i_])
        kf_ = (w_[mh.faces] > .5).all(1); us = np.unique(mh.faces[kf_]); rm = -np.ones(len(P), int); rm[us] = np.arange(len(us))
        ob_ = mesh_object("hand_" + sd_, P[us], rm[mh.faces[kf_]], mh.uv, mh.fuv[kf_], material("handschoen", f"skin_{cfg['skin']}.jpg", False, .45), W[us])
        md_ = ob_.modifiers.new("s", "SUBSURF"); md_.levels = 1; bpy.context.view_layer.objects.active = ob_; bpy.ops.object.modifier_move_to_index(modifier="s", index=0); bpy.ops.object.modifier_apply(modifier="s")
        wr_ = np.array(J[f"wrist.{sd_}____head"]); el_ = np.array(J[f"lowerarm01.{sd_}____head"]); wr_ = np.array(B(wr_)); el_ = np.array(B(el_)); ln_ = np.linalg.norm(el_ - wr_); ax_ = (el_ - wr_) / ln_
        cl_ = np.zeros((len(ob_.data.vertices), 4), np.float32); cl_[:, 3] = 1
        for i_, v_ in enumerate(ob_.data.vertices): cl_[i_, 0] = min(1.0, max(0.0, float((np.array(v_.co) - wr_) @ ax_) / .4))
        ca_ = ob_.data.color_attributes.new("Limb", "FLOAT_COLOR", "POINT"); ca_.data.foreach_set("color", cl_.ravel()); print("ONDERARM", sd_, ln_, cl_[:, 0].max() * .4)
    for o in bpy.data.objects: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), export_skins=True, export_morph=False, export_animations=False, export_yup=True, export_colors=True, export_attributes=False)
    shutil.rmtree(os.path.join(out, "tex_" + name), ignore_errors=True); print("KLAAR", name); sys.exit(0)
def add_proxy(file, nm, tex, alpha, rough, hide=False, keys=False, push=0.0, color=None):
    meta, a = load_pack(file); V, r, w = fit(meta, a, P); F, U = quads(a)
    ww = (W[r] * np.clip(w, 0, None)[..., None]).sum(1); ww /= np.maximum(ww.sum(1, keepdims=True), 1e-6)
    ks = {k: fit(meta, a, Q)[0] for k, Q in KEYS.items()} if keys else None
    if hide and "deleteVerts" in a: deleted[a["deleteVerts"]] = True
    ob = mesh_object(nm, V, F, a["uvs"].reshape(-1, 2), U, material("m_" + nm, tex, alpha, rough, color), ww, ks); parts.append(ob); return ob
cat = {k: {x["id"]: x for x in mh.catalog[k]} for k in ("outfits", "shoes", "hair", "eyebrows", "eyelashes", "skins", "eyes")}
outfit = add_proxy(f"proxies/outfit_{cfg['outfit']}.pack", "kleding", f"outfit_{cfg['outfit']}{cfg.get('variant','')}.jpg", False, .85, True, color=None)
shoes = add_proxy(f"proxies/shoes_{cfg['shoes']}.pack", "schoenen", f"outfit_{cfg['shoes']}.jpg", False, .6, True)
add_proxy(f"proxies/eyebrows_{cfg['brows']}.pack", "wenkbrauwen", f"eyebrows_{cfg['brows']}.png", True, .8, keys=True)
add_proxy("proxies/eyelashes_eyelashes01.pack", "wimpers", "eyelashes_eyelashes01.png", True, .8, keys=True)
F = mh.faces
exec(open(os.path.join(mhlib.HERE, "hair.py")).read())
add_proxy("proxies/eyes_high-poly.pack", "ogen", f"eyes_{cfg['eyes']}.png", False, .08)

# ---------------------------------------------------------------- lichaam
anat = cfg.get("anatomy", False); side = cfg.get("side", "L")
def jv(k): return Vector(B(J[k]))
LEGP = anat and cfg.get("limb") == "leg"
def sleeve(side):   # onderarm vrij: mouw wordt opgerold tot boven de elleboog
    global el, wr, ax, sg, forearm
    el = np.array(J[f"lowerarm01.{side}____head"]) / S; wr = np.array(J[f"wrist.{side}____head"]) / S
    ax = (wr - el) / np.linalg.norm(wr - el); sg = 1 if side == "L" else -1
    def forearm(V): return ((V - el) @ ax > -0.45) & (V[:, 0] * sg > el[0] * sg - .6)
    sh_ = np.array(J[f"upperarm01.{side}____head"]) / S; ua_ = (sh_ - el) / np.linalg.norm(sh_ - el)
    deleted[forearm(P) & ((P - el) @ ua_ < np.linalg.norm(sh_ - el) * .80)] = False   # niet onder de mouw/schouder
    if TRAUMA:   # deze kleding dekt normaal de hele arm af: huid tot onder de afgeknipte mouw terughalen
        aw_ = W[:, [i for n_, i in kidx.items() if n_.endswith("." + side) and n_.startswith(("upperarm", "lowerarm", "wrist", "metacarpal", "finger"))]].sum(1)
        deleted[(aw_ > .5) & ((P - el) @ ua_ < np.linalg.norm(sh_ - el) * .80)] = False
    # korte mouw met een nette zoom: er moet ook bovenarmgips onder passen
    armg_ = {g.index for g in outfit.vertex_groups if g.name.replace("_", ".").endswith("." + side) and g.name.startswith(("upperarm", "lowerarm", "wrist", "metacarpal", "finger"))}
    isarm_ = np.array([sum(g.weight for g in v.groups if g.group in armg_) > .5 for v in outfit.data.vertices]); y2b = lambda v: Vector((v[0], -v[2], v[1]))
    bm = bmesh.new(); bm.from_mesh(outfit.data); bm.verts.ensure_lookup_table(); co_, no_ = y2b((el + (sh_ - el) * .66) * S), y2b(-ua_)
    fs_ = [f for f in bm.faces if all(isarm_[v.index] for v in f.verts)]; g_ = list({e for f in fs_ for e in f.edges} | {v for f in fs_ for v in f.verts}) + fs_
    r_ = bmesh.ops.bisect_plane(bm, geom=g_, plane_co=co_, plane_no=no_, clear_outer=True); ed_ = [e for e in r_["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
    if ed_:
        c_ = sum((v.co for e in ed_ for v in e.verts), Vector()) / (2 * len(ed_))
        for d_, up_ in ((.003, 0), (.002, .016)):
            x_ = bmesh.ops.extrude_edge_only(bm, edges=ed_)["geom"]; ed_ = [e for e in x_ if isinstance(e, bmesh.types.BMEdge)]
            for v in [v for v in x_ if isinstance(v, bmesh.types.BMVert)]: q_ = v.co - c_; q_ -= no_ * q_.dot(no_); v.co += q_.normalized() * d_ - no_ * up_
    bm.to_mesh(outfit.data); bm.free()
_order = [("arm" if not LEGP else "been", side)] if anat else []
if TRAUMA: _order = [x_ for x_ in (("been", "L"), ("been", "R"), ("arm", "L"), ("arm", "R")) if x_ != _order[0]] + _order   # het uitgewerkte ledemaat als laatste
_side = side
for k_, side in _order:
    if k_ == "been": exec(open(os.path.join(mhlib.HERE, "leg_setup.py")).read())
    else: sleeve(side)
side = _side
body_keys = dict(KEYS)
F = mh.faces; use = np.arange(13380)
keepF = ~deleted[F].all(1)
if anat:
    # zwelling: gladde radiale uitzetting rond pols/handrug, max ~7 mm bij waarde 1
    me0 = bpy.data.meshes.new("t"); me0.from_pydata([tuple(x) for x in B(P[:13380] * S)], [], F.tolist()); me0.update()
    N = np.array([v.normal for v in me0.vertices]); N = np.stack([N[:, 0], N[:, 2], -N[:, 1]], 1)
    if LEGP: t_, lat, swell = leg_t(P[:13380] * S), P[:13380, 0] * sg > 0, leg_swell
    else:
        t_ = ((P[:13380] - el) @ ax) * S; L_ = np.linalg.norm(wr - el) * S
        lat = (P[:13380, 0] * sg > el[0] * sg - .6)
        def swell(t, L_=L_): return 0.007 * np.exp(-((t - L_ * .97) / .055) ** 2) + .0028 * (t > L_ * .9) * np.exp(-((t - L_ - .09) / .07) ** 2)
    Q = P.copy(); Q[:13380] += N * (swell(t_) * lat)[:, None] / S; body_keys["zwelling"] = Q
# huid die onder kleding ligt verwijderen (rand van 1 ring blijft staan), anders prikt die er bij bewegen doorheen
bpy.context.view_layer.update(); _o = [np.array([v.co for v in outfit.data.vertices]), [tuple(p.vertices) for p in outfit.data.polygons]]
from mathutils.bvhtree import BVHTree as _BT
_bv = _BT.FromPolygons([Vector(x) for x in _o[0]], _o[1]); _m = bpy.data.meshes.new("n"); _m.from_pydata([tuple(x) for x in B(P[:13380] * S)], [], F.tolist()); _m.update()
cov_ = np.zeros(len(P), bool)
for i_, v_ in enumerate(_m.vertices):
    h_ = _bv.ray_cast(v_.co - v_.normal * .012, v_.normal, .05); cov_[i_] = h_[0] is not None
under_ = cov_.copy()
for _ in range(2):
    open_ = np.zeros(len(P), bool); open_[np.unique(F[~cov_[F].all(1)])] = True; cov_ &= ~open_
keepF &= ~cov_[F].all(1)
_n = np.array([v.normal for v in _m.vertices]); _n = np.stack([_n[:, 0], _n[:, 2], -_n[:, 1]], 1); _in = np.zeros((len(P), 3)); _in[:13380] = -_n * (.009 / S) * under_[:13380, None]
used = np.unique(F[keepF]); remap = -np.ones(len(P), int); remap[used] = np.arange(len(used))
body = mesh_object("lichaam", (P + _in)[used], remap[F[keepF]], mh.uv, mh.fuv[keepF],
                   material("huid", cat["skins"][cfg["skin"]]["material"].get("bare") or f"skin_{cfg['skin']}.jpg", False, .5), W[used], {k: (q + _in)[used] for k, q in body_keys.items()})

# doktersjas: opgeblazen kopie van romp/armen/bovenbenen
if cfg.get("coat"):
    n0 = np.zeros((len(P), 3)); tri = F
    nn = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]])
    for c in range(4): np.add.at(n0, tri[:, c], nn)
    n0 /= np.maximum(np.linalg.norm(n0, axis=1, keepdims=True), 1e-9)
    grp = lambda *ks: W[:, [i for n_, i in kidx.items() if n_.startswith(ks)]].sum(1)
    torso = grp("spine", "clavicle", "shoulder", "upperarm", "lowerarm", "pelvis", "root", "upperleg01")
    nz = J["neck01____head"][1] / S; hz = J["upperleg02.L____head"][1] / S if "upperleg02.L____head" in J else 0
    sel = (torso > .5) & (P[:, 1] < nz + .1) & (P[:, 1] > hz - .5) & (np.arange(len(P)) < 13380)
    fr = (P[:, 2] > 0) & (abs(P[:, 0]) < .28)
    keepc = sel[F].all(1) & ~fr[F].any(1)
    V = P + n0 * .22; us = np.unique(F[keepc]); rm = -np.ones(len(P), int); rm[us] = np.arange(len(us))
    coat = mesh_object("doktersjas", V[us], rm[F[keepc]], mh.uv, mh.fuv[keepc], material("m_doktersjas", None, False, .8, (.93, .94, .95)), W[us])
    md = coat.modifiers.new("s", "SMOOTH"); md.iterations = 6; md.factor = .6
    with bpy.context.temp_override(object=coat): bpy.ops.object.modifier_move_to_index(modifier="s", index=0); bpy.ops.object.modifier_apply(modifier="s")
    parts.append(coat)

meta = {"name": name, "height_m": float((P[:13380, 1].max()) * S), "side": side}
if anat:
    exec(open(os.path.join(mhlib.HERE, "anatomy.py")).read())

for o in bpy.data.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), export_apply=False, export_skins=True, export_morph=True, export_morph_normal=True,
    export_animations=False, export_yup=True, export_image_format="AUTO", export_colors=True, export_attributes=False)
json.dump(meta, open(os.path.join(out, name + ".json"), "w"))
shutil.rmtree(os.path.join(out, "tex_" + name), ignore_errors=True)
print("KLAAR", name, len(bpy.data.objects))
