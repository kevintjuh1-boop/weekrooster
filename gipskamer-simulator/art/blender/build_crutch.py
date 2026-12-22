"""blender -b --factory-startup -P build_crutch.py -- <uitvoermap> : elleboogkruk in drie delen.
kruk_boven: buis + greep, oorsprong = knik bij de greep. kruk_manchet: schuin deel, zelfde oorsprong, eindigt in het scharnier (0, .052, .195).
kruk_beugel: manchet, oorsprong = midden van de onderarm; scharniert aan het schuine deel en gaat met de arm mee.
kruk_onder: onderbuis, oorsprong = punt op de vloer, zodat de lengte instelbaar is. Voorwaarts = -Y (Godot +Z)."""
import bpy, bmesh, sys, math, os
from mathutils import Vector
out = sys.argv[sys.argv.index("--") + 1]; bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, c, m, r):
    x = bpy.data.materials.new(n); x.use_nodes = True; b = x.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Metallic"].default_value = m; b.inputs["Roughness"].default_value = r; return x
alu, pl, soft, rb, hole, refl = mat("aluminium", (.72, .74, .77), 1, .32), mat("kunststof", (.055, .065, .075), 0, .5), mat("greep", (.09, .10, .11), 0, .8), mat("rubber", (.03, .03, .035), 0, .9), mat("gat", (.01, .01, .01), 0, .9), mat("reflector", (.75, .76, .74), .2, .3)
def loft(rings, m, cap=True, closed=True):
    """rings: lijst van ringen (punten); buizen met wisselende doorsnede."""
    me = bpy.data.meshes.new("l"); n = len(rings[0]); v = [p for r in rings for p in r]; f = []; uv = []
    for i in range(len(rings) - 1):
        for j in range(n if closed else n - 1): k = (j + 1) % n; f.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
    if cap: f += [tuple(reversed(range(n))), tuple(range((len(rings) - 1) * n, len(rings) * n))]
    me.from_pydata([tuple(p) for p in v], [], f); me.materials.append(m); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    L = [0]; c = [sum((Vector(p) for p in r), Vector()) / n for r in rings]
    for i in range(1, len(c)): L.append(L[-1] + max((c[i] - c[i - 1]).length, .0004))
    ul = me.uv_layers.new(name="UVMap")
    for p in me.polygons:   # u rondom, v in de lengte (meters)
        js = [me.loops[l].vertex_index % n for l in p.loop_indices]; wrap = max(js) - min(js) > n / 2
        for l, j in zip(p.loop_indices, js): ul.data[l].uv = (((j + n) if wrap and j < n / 2 else j) / n, L[me.loops[l].vertex_index // n] / .07)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("l", me); bpy.context.scene.collection.objects.link(o); return o
def tube(pts, r, m, n=28, sq=(1, 1)):
    P = [Vector(p) for p in pts]; R = r if isinstance(r, list) else [r] * len(P); rings = []; X = Vector((1, 0, 0))
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized(); x = X if abs(t.x) < .9 else Vector((0, 0, 1)); y = t.cross(x).normalized(); x = y.cross(t)
        rings.append([p + x * math.cos(a) * R[i] * sq[0] + y * math.sin(a) * R[i] * sq[1] for a in [2 * math.pi * j / n for j in range(n)]])
    return loft(rings, m)
def bend(a, b, c, k=8): return [Vector(a).lerp(b, t / k).lerp(Vector(b).lerp(c, t / k), t / k) for t in range(k + 1)]
def join(n, os_):
    bpy.ops.object.select_all(action="DESELECT")
    for o in os_: o.select_set(True)
    bpy.context.view_layer.objects.active = os_[0]; bpy.ops.object.join(); o = bpy.context.object; o.name = n; o.data.name = n
    e = o.modifiers.new("e", "EDGE_SPLIT"); e.split_angle = math.radians(42); bpy.ops.object.modifier_apply(modifier="e"); o.select_set(False); return o
# --- buis en greep
up = [tube([(0, 0, -.42), (0, 0, -.2), (0, 0, .018)], .0115, alu)]
g, gr = [], []
for i in range(41):   # greep met vingerholtes en een verdikking aan het eind
    t = i / 40; y = .010 - .128 * t; w = .0150 + .0011 * math.cos((y + .022) / .0235 * 2 * math.pi) + (.0045 * max(0, (t - .92) / .08) ** .6 if t > .92 else 0)
    if t > .985: w *= .82
    g.append((0, y, .002 + .003 * math.sin(t * math.pi))); gr.append(w)
up.append(tube(g, gr, soft, 32, (1.0, 1.12)))
up.append(tube([(0, 0, -.030), (0, 0, -.026), (0, 0, .022), (0, 0, .027)], [.0135, .0168, .0168, .0135], pl))
up.append(tube([(0, 0, -.436), (0, 0, -.432), (0, 0, -.400), (0, 0, -.396)], [.0128, .0148, .0148, .0125], pl))
for i in range(8): up.append(tube([(-.0118, 0, -.385 + i * .025), (.0118, 0, -.385 + i * .025)], .0027, hole, 12))
up.append(tube([(-.0128, 0, -.335), (-.0132, 0, -.335), (.0138, 0, -.335)], [.0018, .0025, .0025], alu, 12))
join("kruk_boven", up)
# --- schuin deel met manchet: loopt van de knik (0,0,0) naar het midden van de onderarm op 0,205 hoogte
D = .046; ZC = .205; cu = [tube(bend((0, .002, .012), (0, .012, .06), (0, .052, .195)) , .0108, alu)]
cu.append(tube([(0, .001, .004), (0, .002, .016), (0, .005, .030)], [.0155, .0150, .0118], pl))
RX, RY, TH, H = .058, .055, .0032, .058; A = [math.radians(-128 + 256 * j / 40) for j in range(41)]; rows = 10
def shell(off):
    r = []
    for i in range(rows + 1):
        z = -H / 2 + H * i / rows; row = []
        for a in A:   # opening naar voren (-Y); onderrand loopt aan de uiteinden omhoog
            cut = (abs(a) / A[-1]) ** 3; zz = z * (1 - .38 * cut) + .006 * cut - ZC; fl = 1 + .05 * (2 * i / rows - 1) ** 2
            row.append(Vector(((RX + off) * fl * math.sin(a), D * .0 + (RY + off) * fl * math.cos(a), ZC + zz)))
        r.append(row)
    return r
inn, ut = shell(0), shell(TH); ring = [ut[i] + list(reversed(inn[i])) for i in range(rows + 1)]; join("kruk_manchet", cu); cu = [loft(ring, pl)]
cu.append(tube([(0, .060, -.020), (0, .063, -.012), (0, .063, .012), (0, .060, .018)], [.009, .0125, .0125, .009], pl, 20, (1.2, .8)))
cu.append(tube([(-.017, .062, 0), (-.0165, .062, 0), (.0165, .062, 0), (.017, .062, 0)], [.004, .0055, .0055, .004], alu, 14))
cu.append(tube([(-.012, .0735, 0), (.012, .0735, 0)], .0045, refl, 12, (1, .5)))
join("kruk_beugel", cu)
# --- onderbuis met rubberen dop
lo = [tube([(0, 0, .02), (0, 0, .3), (0, 0, .62)], .0092, alu)]
z_, r_ = [0, .002, .006, .009, .012, .015, .018, .021, .030, .036, .052, .055], [.0185, .0208, .0212, .0195, .0208, .0190, .0200, .0165, .0142, .0135, .0130, .0112]
lo.append(tube([(0, 0, z) for z in z_], r_, rb))
join("kruk_onder", lo)
bpy.ops.object.select_all(action="SELECT"); bpy.ops.export_scene.gltf(filepath=os.path.join(out, "kruk.glb"), export_yup=True); print("KLAAR kruk")
