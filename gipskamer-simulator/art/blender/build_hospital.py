"""Bouwt hospital.glb en tools.glb. Naamconventie (door Godot gelezen, zie src/world/hospital.gd):
arch_ = statisch + trimesh-botsing, prop_ = doos-botsing, nc_ = geen botsing, door_ = schuifdeur,
int_<id> = interactief object, mk_/light_/sign_ = marker (empty)."""
import bpy, bmesh, math, sys, os, random
from mathutils import Vector, Matrix
out = sys.argv[sys.argv.index("--") + 1]; random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True); SC = bpy.context.scene.collection
COL = dict(wall=(.86,.87,.85), wall_accent=(.36,.56,.60), floor=(.55,.60,.60), ceiling=(.92,.92,.91), skirting=(.35,.40,.42), wood=(.62,.45,.28), white_lam=(.90,.91,.91), steel=(.72,.74,.76),
  dark_metal=(.12,.13,.14), vinyl=(.10,.30,.38), vinyl2=(.55,.20,.16), fabric=(.25,.35,.45), curtain=(.45,.62,.62), glass=(.75,.88,.9), screen=(.02,.03,.04), plastic_white=(.88,.88,.86), plastic_grey=(.45,.47,.49),
  plastic_blue=(.10,.28,.55), plastic_red=(.65,.08,.07), plastic_yellow=(.85,.65,.08), rubber=(.05,.05,.05), paper=(.93,.92,.88), cardboard=(.58,.42,.26), gauze=(.93,.91,.86), plaster=(.93,.93,.91), fiberglass=(.20,.45,.75),
  leaf=(.12,.30,.09), soil=(.10,.06,.04), ceramic=(.93,.94,.94), light_panel=(1,1,1), door=(.55,.68,.70), outside=(.45,.6,.35), poster_a=(.8,.85,.9), terrazzo=(.7,.68,.64), foam=(.35,.55,.75))
M = {}
def mat(n):
    if n not in M:
        m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*COL[n], 1)
        b.inputs["Roughness"].default_value = .3 if n in ("steel", "ceramic", "glass", "screen") else .7; b.inputs["Metallic"].default_value = 1. if n in ("steel", "dark_metal") else 0.
        M[n] = m
    return M[n]
class G:   # verzamelt primitieven met verschillende materialen in een object
    def __init__(s, name, at=(0, 0, 0), rot=0): s.bm = bmesh.new(); s.name = name; s.at = at; s.rot = rot; s.ms = []
    def _m(s, fs, m, smooth=False):
        if m not in s.ms: s.ms.append(m)
        for f in fs: f.material_index = s.ms.index(m); f.smooth = smooth
    def box(s, c, d, m, bev=.006, rot=None):
        t = bmesh.new(); bmesh.ops.create_cube(t, size=1); bmesh.ops.scale(t, vec=d, verts=t.verts)
        b = min(bev, min(d) * .45)
        if b > .0005: bmesh.ops.bevel(t, geom=t.edges[:], offset=b, segments=2 if b > .012 else 1, affect="EDGES", profile=.5)
        if rot: bmesh.ops.rotate(t, matrix=Matrix.Rotation(math.radians(rot[1]), 3, rot[0]), verts=t.verts)
        bmesh.ops.translate(t, vec=c, verts=t.verts); s._add(t, m, b > .012); return s
    def cyl(s, a, b, r, m, r2=None, seg=20, cap=True):
        a, b = Vector(a), Vector(b); t = bmesh.new(); L = (b - a).length
        bmesh.ops.create_cone(t, cap_ends=cap, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=L)
        bmesh.ops.transform(t, matrix=Matrix.Translation((a + b) / 2) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4(), verts=t.verts); s._add(t, m, None); return s
    def tube(s, pts, r, m, seg=10):
        for p, q in zip(pts, pts[1:]): s.cyl(p, q, r, m, seg=seg)
        for p in pts[1:-1]: s.ball(p, r, m, 8)
        return s
    def ball(s, c, r, m, seg=14, sc=(1, 1, 1)):
        t = bmesh.new(); bmesh.ops.create_uvsphere(t, u_segments=seg, v_segments=seg // 2 + 1, radius=r); bmesh.ops.scale(t, vec=sc, verts=t.verts); bmesh.ops.translate(t, vec=c, verts=t.verts); s._add(t, m, True); return s
    def lathe(s, prof, c, m, seg=28):
        t = bmesh.new(); rings = [[t.verts.new((r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg), z)) for i in range(seg)] for r, z in prof]
        for A, B in zip(rings, rings[1:]):
            for i in range(seg): t.faces.new((A[i], A[(i + 1) % seg], B[(i + 1) % seg], B[i]))
        bmesh.ops.translate(t, vec=c, verts=t.verts); s._add(t, m, True); return s
    def _add(s, t, m, smooth):
        me = bpy.data.meshes.new("t"); 
        for f in t.faces: f.smooth = bool(smooth) if smooth is not None else len(f.verts) == 4
        t.to_mesh(me); t.free(); n = len(s.bm.faces); s.bm.from_mesh(me); s.bm.faces.ensure_lookup_table(); bpy.data.meshes.remove(me)
        if m not in s.ms: s.ms.append(m)
        for f in s.bm.faces[n:]: f.material_index = s.ms.index(m)
    def done(s):
        me = bpy.data.meshes.new(s.name); s.bm.normal_update(); s.bm.to_mesh(me); s.bm.free()
        for m in s.ms: me.materials.append(mat(m))
        o = bpy.data.objects.new(s.name, me); o.location = s.at; o.rotation_euler.z = math.radians(s.rot); SC.objects.link(o); return o
def mark(n, p, rz=0): e = bpy.data.objects.new(n, None); e.location = p; e.rotation_euler.z = math.radians(rz); SC.objects.link(e)

H, CW, D = 2.8, 1.3, 7.3
X1 = 28.0
rooms = [("gipskamer", 0, 8, 1, 4.2, 1.5, .0), ("opslag", 8, 11.5, 1, 9.7, 1.0, 0), ("behandel1", 11.5, 16, 1, 13.7, 1.1, 0), ("behandel2", 16, 20.5, 1, 18.2, 1.1, 0), ("rontgen", 20.5, 28, 1, 23.0, 1.4, 0),
         ("wachtkamer", 0, 10, -1, 4.5, 2.4, 1), ("artsenkamer", 10, 14.5, -1, 12.2, 1.0, 0), ("seh", 14.5, 28, -1, 20.5, 1.8, 0)]
# ---------------- schil
fl = G("arch_vloer"); fl.box((X1 / 2, 0, -.05), (X1 + .4, 2 * D + .4, .1), "floor", 0); fl.done()
pl = G("arch_plafond"); pl.box((X1 / 2, 0, H + .05), (X1 + .4, 2 * D + .4, .1), "ceiling", 0); pl.done()
grid = G("nc_plafondprofiel")
for i in range(int(X1 / 1.2) + 1): grid.box((i * 1.2, 0, H - .002), (.024, 2 * D, .006), "white_lam", 0)
for j in range(-12, 13): grid.box((X1 / 2, j * .6, H - .002), (X1, .024, .006), "white_lam", 0)
grid.done()
w = G("arch_wanden"); sk = G("nc_plinten"); rail = G("nc_leuning")
def wall_x(x0, x1, y, opens=(), th=.12, z0=0, z1=H, acc=None):   # opens: (centrum, breedte, onder, boven)
    c = x0
    for o, wd, zb, zt in sorted(opens):
        a, b = o - wd / 2, o + wd / 2
        if a > c: seg(c, a, y, th, z0, z1)
        if zb > z0: seg(a, b, y, th, z0, zb, zb > .3)
        if zt < z1: seg(a, b, y, th, zt, z1, False)
        c = b
    if c < x1: seg(c, x1, y, th, z0, z1)
def seg(a, b, y, th, z0, z1, plint=True):
    w.box(((a + b) / 2, y, (z0 + z1) / 2), (b - a, th, z1 - z0), "wall", 0)
    if plint and z0 == 0: sk.box(((a + b) / 2, y, .05), (b - a, th + .024, .1), "skirting", .003)
def wall_y(x, y0, y1, th=.12, m="wall"):
    w.box((x, (y0 + y1) / 2, H / 2), (th, y1 - y0, H), m, 0); sk.box((x, (y0 + y1) / 2, .05), (th + .024, y1 - y0, .1), "skirting", .003)
for s_ in (1, -1):
    rs = [r for r in rooms if r[3] == s_]
    wall_x(0, X1, s_ * CW, [(r[4], r[5], 0, 2.2) for r in rs])
    wins = []
    for r in rs:
        if r[0] in ("opslag", "rontgen"): continue
        k = max(1, int((r[2] - r[1]) / 2.6)); wins += [(r[1] + (r[2] - r[1]) * (i + .5) / k, 1.6, 1.15, 2.35) for i in range(k)]
    wall_x(0, X1, s_ * D, wins, .2)
    fr = G(f"nc_kozijnen_{s_}"); gl = G(f"nc_raam_{s_}")
    for (o, wd, zb, zt) in wins:
        for zz in (zb, zt): fr.box((o, s_ * D, zz), (wd + .06, .22, .05), "white_lam")
        for xx in (o - wd / 2, o, o + wd / 2): fr.box((xx, s_ * D, (zb + zt) / 2), (.05, .1, zt - zb), "white_lam")
        gl.box((o, s_ * D, (zb + zt) / 2), (wd, .01, zt - zb), "glass", 0); mark(f"light_raam_{o:.1f}_{s_}", (o, s_ * (D + .1), (zb + zt) / 2), 0 if s_ > 0 else 180)
        fr.box((o, s_ * (D - .16), zb - .03), (wd + .1, .22, .03), "white_lam", .008)
    fr.done(); gl.done()
    for r in rs:
        if r[1] > 0: wall_y(r[1], s_ * CW if s_ > 0 else -D, D if s_ > 0 else s_ * CW)
        # accentwand (zijwand) als dun paneel
        yy = s_ * (CW + D) / 2; ac = G(f"nc_accent_{r[0]}"); ac.box((r[2] - .066, yy, 1.0), (.012, D - CW - .14, 1.8), "wall_accent", .003); ac.done()
        # deur + kozijn
        dx, dw = r[4], r[5]; f = G(f"nc_deurkozijn_{r[0]}")
        for q in (-1, 1): f.box((dx + q * (dw / 2 + .02), s_ * CW, 1.1), (.05, .17, 2.2), "steel", .004)
        f.box((dx, s_ * CW, 2.22), (dw + .1, .17, .05), "steel", .004); f.done()
        if not r[6]:
            d = G(f"door_{r[0]}", (dx, s_ * (CW + .09), 0)); d.box((0, 0, 1.1), (dw + .06, .045, 2.18), "door", .004); d.box((-dw / 2 + .12, 0, 1.05), (.03, .11, .5), "steel", .01)
            d.box((dw * .18, 0, 1.55), (.22, .05, .7), "glass", .002); d.done()
            f = G(f"nc_rail_{r[0]}"); f.box((dx + dw / 2, s_ * (CW + .09), 2.26), (dw * 2 + .1, .07, .07), "steel", .004); f.done()
        mark(f"sign_{r[0]}", (dx, s_ * (CW - .075), 2.42), 0 if s_ > 0 else 180)
        # plafondarmaturen
        nx, ny = max(1, round((r[2] - r[1]) / 3)), 2
        for i in range(nx):
            for j in range(ny):
                px, py = r[1] + (r[2] - r[1]) * (i + .5) / nx, s_ * (CW + (D - CW) * (j + .5) / ny); lp = G(f"nc_armatuur_{r[0]}_{i}{j}", (px, py, H - .012)); lp.box((0, 0, 0), (1.16, .56, .02), "light_panel", .002); lp.done(); mark(f"light_{r[0]}_{i}{j}", (px, py, H - .06))
wall_y(0, -D, D, .2); wall_y(X1, -D, D, .2)
for i in range(9): lp = G(f"nc_armatuur_gang_{i}", (1.6 + i * 3.1, 0, H - .012)); lp.box((0, 0, 0), (1.16, .28, .02), "light_panel", .002); lp.done(); mark(f"light_gang_{i}", (1.6 + i * 3.1, 0, H - .06))
for s_ in (1, -1):
    c = .15
    for r in sorted([r for r in rooms if r[3] == s_], key=lambda r: r[4]) + [(0, 0, 0, s_, X1 + 1, 2.2)]:
        e = r[4] - r[5] / 2 - .15
        if e - c > .5: rail.box(((c + e) / 2, s_ * (CW - .10), .95), (e - c, .035, .09), "wood", .014); [rail.box((x, s_ * (CW - .08), .95), (.03, .08, .03), "steel") for x in (c + .15, e - .15)]
        c = r[4] + r[5] / 2 + .15
w.done(); sk.done(); rail.done()

# ---------------- meubels
def chair(n, x, y, rz, m="vinyl", arms=False):
    g = G(n, (x, y, 0), rz); g.box((0, 0, .45), (.46, .46, .07), m, .025); g.box((0, .24, .78), (.44, .06, .42), m, .025, ("X", -8))
    for a in (-.2, .2):
        for b in (-.19, .2): g.cyl((a, b, 0), (a, b, .43), .012, "steel", seg=10)
        g.cyl((a, .2, .4), (a, .27, .95), .012, "steel", seg=10)
        if arms: g.box((a * 1.25, 0, .66), (.05, .4, .03), "plastic_grey", .012); g.cyl((a * 1.25, -.17, .45), (a * 1.25, -.17, .65), .012, "steel", seg=8)
    return g.done()
def stool(n, x, y):
    g = G(n, (x, y, 0)); g.lathe([(0, .44), (.16, .44), (.18, .46), (.18, .50), (.17, .52), (0, .525)], (0, 0, 0), "vinyl"); g.cyl((0, 0, .12), (0, 0, .44), .025, "steel")
    for i in range(5): a = i * 2 * math.pi / 5; g.cyl((0, 0, .11), (.25 * math.cos(a), .25 * math.sin(a), .08), .016, "steel", seg=8); g.ball((.25 * math.cos(a), .25 * math.sin(a), .035), .034, "rubber", 10)
    return g.done()
def bench(n, x, y, rz=0):
    g = G(n, (x, y, 0), rz); g.box((0, -.2, .72), (.68, 1.5, .1), "vinyl", .035); g.box((0, .85, .83), (.68, .6, .1), "vinyl", .035, ("X", 22)); g.box((0, 0, .6), (.6, 1.7, .08), "plastic_grey", .01)
    g.box((0, -.2, .777), (.5, 1.48, .004), "paper", 0); g.box((0, 0, .3), (.3, .7, .55), "plastic_white", .02); g.box((0, 0, .06), (.6, 1.4, .08), "plastic_grey", .02)
    for a in (-.26, .26):
        for b in (-.6, .6): g.cyl((a - .02, b, .05), (a + .02, b, .05), .05, "rubber")
    return g.done()
def bed(n, x, y, a=50):   # behandelbed met de rugleuning omhoog en een kussen
    q = math.radians(a); c, s = math.cos(q), math.sin(q); g = G(n, (x, y, 0)); at = lambda d, h: (0, .55 + d * c - h * s, .72 + d * s + h * c)
    g.box((0, -.2, .72), (.70, 1.5, .1), "vinyl", .035); g.box(at(.33, 0), (.70, .68, .1), "vinyl", .035, ("X", a)); g.box((0, -.05, .635), (.62, 1.75, .07), "plastic_grey", .012)
    g.box((0, -.2, .777), (.56, 1.48, .004), "paper", 0); g.box(at(.32, .057), (.56, .62, .004), "paper", 0, ("X", a)); g.box(at(.54, .085), (.50, .30, .09), "paper", .042, ("X", a))
    g.box((0, 0, .33), (.30, .72, .52), "plastic_white", .03); g.box((0, 0, .08), (.62, 1.5, .08), "plastic_grey", .025)
    for a_ in (-.36, .36): g.tube([(a_, -.62, .66), (a_, -.62, .74), (a_, -.12, .74), (a_, -.12, .66)], .011, "steel")
    for a_ in (-.26, .26):
        for b in (-.65, .65): g.cyl((a_ - .02, b, .05), (a_ + .02, b, .05), .05, "rubber")
    return g.done()
def monitor(g, x, y, z, w_=.54, rz=1, m="screen"):
    g.box((x, y, z + .25), (w_, .03, .33), "dark_metal", .006); g.box((x, y - rz * .0165, z + .25), (w_ - .02, .003, .31), m, 0); g.box((x, y + rz * .02, z + .08), (.05, .02, .16), "dark_metal"); g.box((x, y + rz * .03, z + .006), (.22, .17, .012), "dark_metal", .004)
def desk(n, x, y, rz, wd=1.5, pc=True):
    g = G(n, (x, y, 0), rz); g.box((0, 0, .73), (wd, .75, .035), "wood", .005)
    for a in (-1, 1): g.box((a * (wd / 2 - .04), 0, .36), (.04, .65, .71), "white_lam")
    g.box((wd / 2 - .27, .02, .4), (.4, .6, .58), "white_lam")
    for k in range(3): g.box((wd / 2 - .27, -.285, .22 + k * .19), (.37, .012, .175), "white_lam", .003); g.box((wd / 2 - .27, -.298, .28 + k * .19), (.12, .014, .012), "steel", .003)
    if pc: g.box((-.1, -.2, .757), (.44, .14, .018), "dark_metal", .004); g.ball((.22, -.2, .762), .03, "dark_metal", 12, (1, 1.6, .6))
    return g.done()
def counter(n, x0, x1, y, rz_front=-1, sink=None, uppers=True):
    L = x1 - x0; g = G(n, ((x0 + x1) / 2, y, 0)); f = rz_front
    if sink is None: g.box((0, 0, .46), (L, .58, .76), "white_lam", .003); g.box((0, f * .01, .88), (L + .02, .64, .04), "terrazzo", .006)
    else:   # blad en kast rond een verzonken roestvrijstalen bak
        sy, a, b = f * .03, .23, .18; x0_, x1_ = -L / 2, L / 2
        for (p, q, r, s_), (z, h_), m_, e in (((x0_ - .01, x1_ + .01, f * .01 - .32, f * .01 + .32), (.88, .04), "terrazzo", .0), ((x0_, x1_, -.29, .29), (.46, .76), "white_lam", .0)):
            for u, v_, w_, x_ in ((p, sink - a, r, s_), (sink + a, q, r, s_), (sink - a, sink + a, r, sy - b), (sink - a, sink + a, sy + b, s_)): g.box(((u + v_) / 2, (w_ + x_) / 2, z), (v_ - u, x_ - w_, h_), m_, e)
        t = bmesh.new(); prof = [(.018, .9015), (.012, .9045), (.0, .9035), (-.006, .897), (-.012, .78), (-.03, .757), (-.06, .750)]; rings = []
        for o_, z in prof:
            w2, d2 = a + o_, b + o_; rr = .035 + max(o_, 0); ring = []
            for cx, cy, st in ((w2 - rr, d2 - rr, 0), (-w2 + rr, d2 - rr, 90), (-w2 + rr, -d2 + rr, 180), (w2 - rr, -d2 + rr, 270)):
                for k_ in range(7): q_ = math.radians(st + k_ * 15); ring.append(t.verts.new((sink + cx + rr * math.cos(q_), sy + cy + rr * math.sin(q_), z)))
            rings.append(ring)
        for A, B in zip(rings, rings[1:]):
            for i in range(28): t.faces.new((A[i], A[(i + 1) % 28], B[(i + 1) % 28], B[i]))
        bodem = t.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(t, faces=t.faces[:])
        if bodem.normal.z < 0: bmesh.ops.reverse_faces(t, faces=t.faces[:])
        g._add(t, "steel", True); g.cyl((sink, sy, .7495), (sink, sy, .7535), .036, "steel", seg=28); g.cyl((sink, sy, .7535), (sink, sy, .7545), .024, "dark_metal", seg=24)
    g.box((0, 0, .05), (L, .5, .1), "dark_metal", .002)
    k = max(1, round(L / .6))
    for i in range(k):
        cx = -L / 2 + L * (i + .5) / k; g.box((cx, f * .295, .47), (L / k - .008, .014, .72), "white_lam", .003); g.box((cx, f * .31, .77), (.16, .016, .014), "steel", .004)
        if uppers: g.box((cx, -f * .12, 1.78), (L / k - .008, .34, .62), "white_lam", .004); g.box((cx, f * .056, 1.52), (.16, .012, .012), "steel", .003)
    if sink is not None:
        yk = f * .03 - f * .225; g.cyl((sink, yk, .9), (sink, yk, .915), .026, "steel", .022, 28); g.tube([(sink, yk, .91), (sink, yk, 1.13)] + [(sink, yk + f * (.075 - .075 * math.cos(math.radians(q))), 1.13 + .075 * math.sin(math.radians(q))) for q in range(15, 181, 15)] + [(sink, yk + f * .15, 1.09)], .011, "steel", 16); g.cyl((sink, yk, .955), (sink + .06, yk, .975), .0055, "steel", seg=12); g.ball((sink + .062, yk, .976), .0075, "steel")
    return g.done()
def bin_(n, x, y, m="steel"): g = G(n, (x, y, 0)); g.lathe([(0, 0), (.15, 0), (.16, .02), (.17, .55), (.165, .58), (.12, .63), (0, .64)], (0, 0, 0), m); g.box((0, -.17, .03), (.09, .05, .02), "rubber"); g.done()
def shelf(n, x, y, rz, wd=1.2, h=2.0, fill=True):
    g = G(n, (x, y, 0), rz)
    for a in (-1, 1):
        for b in (-1, 1): g.box((a * wd / 2, b * .2, h / 2), (.03, .03, h), "steel", .002)
    cs = ["cardboard", "plastic_blue", "white_lam", "plastic_white", "paper", "plastic_grey"]
    for k in range(5):
        z = .12 + k * (h - .2) / 4; g.box((0, 0, z), (wd, .42, .025), "steel", .003)
        if fill and k < 4:
            c = -wd / 2 + .06
            while c < wd / 2 - .16:
                bw = random.uniform(.12, .3); bh = random.uniform(.14, .34)
                if c + bw > wd / 2 - .03: break
                if random.random() < .82: g.box((c + bw / 2, random.uniform(-.03, .03), z + .013 + bh / 2), (bw - .01, random.uniform(.26, .36), bh), random.choice(cs), .004); g.box((c + bw / 2, -.185, z + .013 + bh * .5), (bw * .5, .004, bh * .3), "paper", 0)
                c += bw
    return g.done()
def plant(n, x, y, h=1.1):
    g = G(n, (x, y, 0)); g.lathe([(0, 0), (.13, 0), (.18, .32), (.19, .34), (.165, .34), (.16, .3), (0, .3)], (0, 0, 0), "ceramic"); g.lathe([(0, .305), (.16, .3)], (0, 0, 0), "soil")
    for i in range(26):
        a, r, z = random.uniform(0, 6.3), random.uniform(.1, .38), random.uniform(.5, h); p = Vector((r * math.cos(a), r * math.sin(a), z)); g.cyl((0, 0, .3), p, .004, "leaf", seg=5); g.ball(p, .1, "leaf", 8, (1.1, .55, .12))
    g.done()
def curtain(n, x, y0, y1):
    bm = bmesh.new(); k = 90; pv = None
    for i in range(k + 1):
        y = y0 + (y1 - y0) * i / k; dx = .035 * math.sin(i * .9) + .012 * math.sin(i * 2.3); a, b = bm.verts.new((x + dx, y, .35)), bm.verts.new((x + dx * .6, y, 2.35))
        if pv: bm.faces.new((pv[0], a, b, pv[1])).smooth = True
        pv = (a, b)
    me = bpy.data.meshes.new(n); bm.to_mesh(me); bm.free(); me.materials.append(mat("curtain")); SC.objects.link(bpy.data.objects.new(n, me))
    r = G(n + "_rail"); r.cyl((x, y0, 2.37), (x, y1, 2.37), .012, "steel", seg=8); r.done()
def iv(n, x, y):
    g = G(n, (x, y, 0)); g.cyl((0, 0, .08), (0, 0, 1.95), .012, "steel", seg=10); g.tube([(-.12, 0, 1.98), (0, 0, 1.94), (.12, 0, 1.98)], .006, "steel")
    for i in range(5): a = i * 1.2566; g.cyl((0, 0, .08), (.26 * math.cos(a), .26 * math.sin(a), .06), .011, "steel", seg=8); g.ball((.26 * math.cos(a), .26 * math.sin(a), .03), .028, "rubber", 8)
    g.box((-.12, 0, 1.82), (.1, .03, .2), "glass", .012); g.done()
def poster(n, x, y, z, rz, w_=.6, h=.85): g = G(n, (x, y, z), rz); g.box((0, 0, 0), (w_, .015, h), "poster_a", .002); g.done(); mark("mk_" + n, (x, y, z), rz)
def gel(n, x, y, rz): g = G(n, (x, y, 1.15), rz); g.box((0, 0, 0), (.11, .09, .24), "plastic_white", .012); g.box((0, -.05, -.1), (.08, .06, .02), "plastic_blue", .006); g.done()
def clock(x, y, rz): g = G("nc_klok", (x, y, 2.3), rz); g.cyl((0, 0, 0), (0, -.03, 0), .16, "dark_metal", seg=32); g.cyl((0, -.031, 0), (0, -.033, 0), .148, "paper", seg=32); g.done(); mark("mk_klok", (x, y, 2.3), rz)

# --- gipskamer (0..8 x 1.3..7.3)
bed("prop_onderzoeksbank", 1.95, 5.40); mark("mk_bed", (1.95, 5.76, 0), 0)
chair("prop_patientstoel", 4.0, 4.75, 0, "vinyl")
t = G("prop_gipstafel", (4.62, 4.12, 0)); t.box((0, 0, .70), (.62, .42, .03), "white_lam", .01); t.box((0, 0, .725), (.54, .30, .03), "vinyl", .014); t.cyl((0, 0, .08), (0, 0, .69), .035, "steel")
for a in range(4): q = math.radians(45 + 90 * a); t.cyl((0, 0, .08), (.26 * math.cos(q), .26 * math.sin(q), .06), .02, "steel"); t.ball((.26 * math.cos(q), .26 * math.sin(q), .035), .034, "rubber", 10)
t.done(); mark("mk_patient", (4.0, 4.72, 0), 0); mark("mk_armsteun", (4.62, 4.12, .74)); mark("mk_player_cast", (4.62, 3.1, 0), 0)
stool("prop_kruk", 3.35, 3.3)
counter("prop_aanrecht", .3, 5.6, 6.88, -1, sink=1.6)
desk("prop_bureau_gips", 7.45, 5.4, -90); g = G("int_pacs", (7.55, 5.55, .75), -90); monitor(g, 0, 0, 0); g.done(); g = G("int_epd", (7.55, 4.95, .75), -90); monitor(g, 0, 0, 0); g.done(); chair("prop_bureaustoel_g", 6.75, 5.3, -90, "fabric", True)
tr = G("prop_gipskar", (6.0, 3.0, 0), 0)
for z in (.18, .52, .88): tr.box((0, 0, z), (.95, .5, .02), "steel", .006); tr.box((0, .245, z + .03), (.95, .008, .05), "steel", .002); tr.box((0, -.245, z + .03), (.95, .008, .05), "steel", .002)
for a in (-.46, .46):
    for b in (-.23, .23): tr.cyl((a, b, .06), (a, b, .95), .014, "steel", seg=10); tr.ball((a, b, .035), .035, "rubber", 10)
tr.done(); mark("mk_gipskar", (6.0, 3.0, .89))
def roll(g, x, y, z, r, w_, m, core="cardboard", up=True):
    g.lathe([(r * .32, 0), (r * .94, 0), (r, w_ * .06), (r * 1.0, w_ * .94), (r * .94, w_), (r * .32, w_)], (x, y, z), m, 24); g.lathe([(r * .3, .0), (r * .32, w_), (r * .26, w_), (r * .26, 0)], (x, y, z), core, 14)
g = G("int_kar_materialen", (6.0, 3.0, 0))
for i, (m, r, w_) in enumerate((("gauze", .035, .10), ("gauze", .045, .10), ("plaster", .034, .10), ("fiberglass", .032, .075), ("plastic_yellow", .032, .075), ("gauze", .028, .08))):
    for k in range(2): roll(g, -.38 + i * .15, -.1 + k * .13, .892, r, w_, m)
for i in range(5): roll(g, -.36 + i * .17, 0, .532, .045, .12, ("gauze", "plaster", "fiberglass")[i % 3])
g.box((.2, .05, .21), (.4, .3, .04), "plaster", .01); g.box((-.22, 0, .28), (.4, .36, .17), "cardboard", .004); g.done()
sw = G("int_zaag", (5.2, 6.75, .91), 25); sw.cyl((-.1, 0, .035), (.09, 0, .035), .03, "plastic_blue"); sw.cyl((.09, 0, .035), (.13, 0, .035), .022, "steel"); sw.cyl((.13, 0, .03), (.13, 0, .036), .034, "steel", seg=36); sw.tube([(-.1, 0, .035), (-.2, .05, .02), (-.3, .02, .01)], .008, "rubber"); sw.done()
vac = G("prop_gipsstofzuiger", (5.95, 6.75, 0)); vac.box((0, 0, .32), (.36, .42, .5), "plastic_white", .05); vac.box((0, -.2, .45), (.28, .03, .12), "plastic_grey", .01); [vac.cyl((a - .02, b, .05), (a + .02, b, .05), .05, "rubber") for a in (-.15, .15) for b in (-.16, .16)]; vac.tube([(.1, 0, .57), (.12, 0, .8), (.02, 0, .95), (-.12, 0, .9)], .02, "dark_metal"); vac.done()
ms = G("int_hulpmiddelen", (.13, 3.0, 1.55), 90); ms.box((0, 0, 0), (1.3, .02, .75), "white_lam", .004)
for i in range(5): ms.cyl((-.52 + i * .26, 0, .25), (-.52 + i * .26, -.08, .27), .007, "steel", seg=8)
ms.box((-.52, -.05, .02), (.17, .03, .42), "plastic_blue", .014); ms.box((-.26, -.05, .03), (.15, .03, .38), "gauze", .014); ms.box((0, -.05, 0), (.13, .05, .36), "dark_metal", .02); ms.box((.26, -.05, .05), (.1, .05, .3), "foam", .02); ms.box((.52, -.05, .02), (.15, .03, .4), "vinyl", .014); ms.done()
cr = G("nc_krukken", (.22, 1.9, 0), 90)
for a in (-.12, .12): cr.cyl((a, .02, 0), (a, -.02, .95), .011, "steel", seg=10); cr.cyl((a, 0, .92), (a + .11, -.04, .93), .014, "rubber", seg=10); cr.cyl((a, -.02, .95), (a, .03, 1.2), .011, "steel", seg=10); cr.lathe([(.05, 0), (.052, .04)], (a, .0, 1.2), "plastic_grey", 14)
cr.done(); bin_("prop_afvalbak_g", 7.62, 2.35); poster("nc_poster_gips", 7.93, 3.2, 1.6, -90); gel("nc_handgel", 3.2, 1.41, 180); clock(4.2, 1.375, 180)
lb = G("nc_lichtbak", (6.6, 7.17, 1.65)); lb.box((0, 0, 0), (.9, .06, .55), "dark_metal", .008); lb.box((0, -.032, 0), (.86, .004, .5), "screen", 0); lb.done(); mark("mk_lichtbak", (6.6, 7.13, 1.65)); mark("mk_spawn", (4.4, 2.1, 0), 0)
mark("mk_arts", (5.5, 4.9, 0), 40)
# --- opslag
for i, y in enumerate((2.6, 3.9, 5.2, 6.4)): shelf(f"prop_stelling_a{i}", 8.36, y, 90)
for i, y in enumerate((3.2, 4.5, 5.8)): shelf(f"prop_stelling_b{i}", 11.14, y, -90)
g = G("int_voorraad", (9.75, 6.95, 1.35)); g.box((0, 0, 0), (.42, .03, .3), "dark_metal"); g.box((0, -.017, 0), (.4, .003, .28), "screen", 0); g.done(); shelf("prop_stelling_c", 9.75, 7.0, 0, 1.1, 1.0)
# --- behandelkamers
for i, x in enumerate((11.5, 16.0)):
    bench(f"prop_bank_b{i}", x + 1.0, 5.5); desk(f"prop_bureau_b{i}", x + 3.75, 4.6, -90); g = G(f"prop_scherm_b{i}", (x + 3.9, 4.7, .75), -90); monitor(g, 0, 0, 0); g.done()
    chair(f"prop_stoel_b{i}", x + 2.9, 4.7, 90, "fabric", True); chair(f"prop_stoel_b{i}b", x + 3.7, 3.2, 180); counter(f"prop_aanrecht_b{i}", x + 1.9, x + 4.2, 6.88, -1, sink=0.); bin_(f"prop_bin_b{i}", x + 1.7, 6.8); curtain(f"nc_gordijn_b{i}", x + 1.75, 3.9, 6.9); poster(f"nc_poster_b{i}", x + .075, 3.6, 1.6, 90)
# --- rontgen
b = G("prop_buckytafel", (24.6, 4.9, 0)); b.box((0, 0, .78), (2.1, .75, .06), "plastic_white", .02); b.box((0, 0, .42), (.9, .5, .7), "plastic_grey", .03); b.box((0, 0, .04), (1.2, .65, .08), "dark_metal", .02); b.done()
b = G("nc_rontgenbuis", (24.6, 4.9, 0)); b.box((0, 0, H - .04), (3.4, .12, .06), "steel"); b.box((0, 0, H - .1), (.3, .3, .08), "plastic_white", .02); [b.cyl((0, 0, z), (0, 0, z + .25), .05 + .012 * i, "steel") for i, z in enumerate((1.95, 2.15, 2.4))]; b.cyl((-.24, 0, 1.86), (.24, 0, 1.86), .1, "plastic_white", seg=28); b.box((0, 0, 1.7), (.24, .24, .14), "plastic_grey", .015); b.box((0, -.18, 1.86), (.3, .06, .16), "plastic_blue", .02); b.done()
b = G("prop_wandbucky", (27.6, 4.6, 0), -90); b.box((0, .15, 1.05), (.2, .1, 2.1), "steel"); b.box((0, .03, 1.35), (.55, .1, .6), "plastic_white", .02); b.done()
b = G("prop_bedieningspost", (21.9, 2.95, 0)); b.box((0, .0, .5), (2.5, .1, 1.0), "white_lam", .004); b.box((0, .0, 1.5), (2.5, .03, 1.0), "glass", .002); b.box((0, 0, 2.02), (2.5, .1, .06), "steel"); [b.box((a, 0, 1.0), (.06, .1, 2.0), "steel") for a in (-1.25, 1.25)]; b.done()
desk("prop_bureau_r", 21.6, 2.35, 180, 1.4); g = G("int_pacs_rontgen", (21.6, 2.5, .75), 180); monitor(g, 0, 0, 0); g.done(); chair("prop_stoel_r", 21.6, 1.75, 180, "fabric")
b = G("nc_loodschorten", (20.62, 5.8, 1.35), 90); b.box((0, 0, .32), (.9, .05, .04), "steel"); [b.box((a, -.06, 0), (.36, .05, .65), "plastic_blue", .02) for a in (-.22, .22)]; b.done(); mark("mk_rontgen", (24.6, 3.9, 0))
# --- wachtkamer + balie
for i in range(5): chair(f"prop_wacht_a{i}", .55, -6.2 + i * .62, -90 + 180, ("fabric", "vinyl")[i % 2], True)
for i in range(6): chair(f"prop_wacht_b{i}", 2.2 + i * .64, -6.75, 180, ("vinyl", "fabric")[i % 2], True)
g = G("prop_tafeltje", (2.4, -4.8, 0)); g.lathe([(0, .44), (.35, .44), (.36, .42), (.35, .40), (0, .40)], (0, 0, 0), "wood"); g.cyl((0, 0, 0), (0, 0, .4), .04, "steel"); g.lathe([(0, 0), (.2, 0), (.2, .02), (0, .03)], (0, 0, 0), "steel"); g.box((.08, .05, .447), (.21, .29, .008), "plastic_red", .002); g.box((-.1, -.06, .447), (.21, .29, .008), "poster_a", .002, ("Z", 25)); g.done()
g = G("prop_balie", (8.0, -4.2, 0)); g.box((0, .9, .55), (2.6, .12, 1.1), "wood", .01); g.box((-1.25, -.2, .55), (.12, 2.2, 1.1), "wood", .01); g.box((0, .85, 1.12), (2.8, .36, .04), "terrazzo", .01); g.box((-1.25, -.2, 1.12), (.36, 2.3, .04), "terrazzo", .01); g.box((.05, .5, .74), (2.4, .65, .03), "white_lam"); g.done()
g = G("int_balie", (8.2, -3.72, .755), 0); monitor(g, 0, 0, 0); g.done(); chair("prop_balie_stoel", 8.2, -4.5, 180, "fabric"); shelf("prop_dossierkast", 9.7, -6.1, -90, 1.2, 1.8); plant("prop_plant1", .55, -2.0); plant("prop_plant2", 6.4, -6.8, 1.3)
g = G("nc_infoscherm", (4.6, -1.42, 2.3), 0); 
g = G("nc_infoscherm", (9.92, -3.0, 1.9), -90); g.box((0, 0, 0), (1.1, .05, .64), "dark_metal", .008); g.box((0, -.027, 0), (1.07, .003, .61), "screen", 0); g.done(); mark("mk_infoscherm", (9.88, -3.0, 1.9), -90)
poster("nc_poster_wacht", .12, -4.2, 1.7, 90, .8, 1.1); mark("mk_bezoeker1", (.55, -4.96, 0), 90); mark("mk_bezoeker2", (3.48, -6.72, 0), 180)
# --- artsenkamer
desk("prop_bureau_a", 13.95, -4.0, -90); g = G("int_arts_pc", (14.05, -4.0, .75), -90); monitor(g, 0, 0, 0); g.done(); chair("prop_stoel_a", 13.2, -4.0, 90, "fabric", True)
b = G("prop_bank", (10.6, -5.0, 0), 90); b.box((0, 0, .3), (1.9, .8, .3), "fabric", .06); b.box((0, .33, .6), (1.9, .2, .5), "fabric", .07); [b.box((a, 0, .42), (.2, .8, .4), "fabric", .06) for a in (-.95, .95)]; [b.box((a, -.05, .48), (.82, .62, .14), "fabric", .05) for a in (-.42, .42)]; b.done()
counter("prop_keuken", 10.4, 12.6, -6.88, 1, sink=.6); g = G("nc_koffie", (10.8, -6.85, .91)); g.box((0, 0, .17), (.24, .3, .34), "dark_metal", .02); g.cyl((0, .1, .03), (0, .1, .11), .035, "ceramic"); g.done(); shelf("prop_boeken", 13.2, -6.95, 180, 1.2, 1.9); plant("prop_plant3", 10.4, -2.0)
# --- SEH
for i in range(4):
    x = 16.2 + i * 3.2; bench(f"prop_brancard{i}", x, -5.6, 180); iv(f"nc_infuus{i}", x + .75, -6.6); curtain(f"nc_gordijn_s{i}", x + 1.55, -6.9, -3.9)
    m_ = G(f"nc_monitor{i}", (x - .55, -7.1, 1.6), 180); m_.box((0, 0, 0), (.42, .12, .34), "plastic_white", .02); m_.box((0, -.062, .01), (.36, .004, .26), "screen", 0); m_.box((0, .06, 0), (.08, .1, .08), "steel"); m_.done(); mark(f"mk_monitor{i}", (x - .55, -7.035, 1.61), 180)
    r_ = G(f"nc_wandrail{i}", (x, -7.15, 1.25)); r_.box((0, 0, 0), (1.9, .05, .12), "white_lam", .01); [r_.cyl((a, .02, 0), (a, .07, 0), .022, c, seg=14) for a, c in ((-.3, "plastic_white"), (-.15, "plastic_yellow"), (0, "dark_metal"))]; r_.done()
g = G("prop_crashcar", (15.0, -2.2, 0), 0); g.box((0, 0, .55), (.6, .5, .85), "plastic_red", .02); [g.box((0, .256, .25 + k * .17), (.54, .014, .15), "plastic_white", .004) for k in range(5)]; g.box((0, 0, 1.0), (.64, .54, .04), "plastic_grey", .012); g.box((0, -.05, 1.1), (.32, .26, .16), "plastic_yellow", .02); [g.ball((a, b_, .06), .055, "rubber", 10) for a in (-.24, .24) for b_ in (-.18, .18)]; g.done()
g = G("prop_seh_post", (20.5, -3.0, 0)); g.box((0, 0, .5), (2.2, .7, 1.0), "white_lam", .01); g.box((0, 0, 1.02), (2.3, .8, .04), "terrazzo", .01); g.done(); g = G("prop_seh_pc", (20.2, -3.0, 1.04), 180); monitor(g, 0, 0, 0); monitor(g, -.6, 0, 0); g.done()
for i, x in enumerate((6.9, 15.2, 25.5)): plant(f"prop_plant_g{i}", x, (1.0, -1.0, 1.0)[i] * .98, .9) if False else None
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "hospital.glb"), export_apply=True, export_yup=True, export_texcoords=False, export_cameras=False, export_lights=False)
print("KLAAR hospital objecten", len(bpy.data.objects), "tris", sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons))

# ================= los gereedschap in de hand
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for n, m, r, w_ in (("rol_tricot", "gauze", .034, .09), ("rol_watten", "gauze", .046, .10), ("rol_gips", "plaster", .036, .10), ("rol_kunststof", "fiberglass", .032, .075), ("rol_softcast", "plastic_yellow", .032, .075), ("rol_zwachtel", "gauze", .028, .08)):
    g = G(n); roll(g, 0, 0, -w_ / 2, r, w_, m); g.done()
g = G("zaag"); g.cyl((0, 0, .06), (0, 0, .24), .024, "plastic_blue", .028); g.cyl((0, 0, .035), (0, 0, .06), .017, "steel"); g.cyl((0, -.002, .02), (0, .002, .02), .024, "steel", seg=40); g.tube([(0, 0, .24), (0, .04, .30), (0, .12, .34)], .007, "rubber"); g.done()
g = G("schaar")
for q in (-1, 1): g.box((q * .006, 0, .05), (.009, .003, .10), "steel", .001, ("Y", q * 6)); g.cyl((q * .002, 0, .1), (-q * .018, 0, .16), .004, "steel", seg=8); g.lathe([(.013, -.003), (.017, 0), (.013, .003), (.011, 0), (.013, -.003)], (-q * .022, 0, .175), "steel", 20)
g.done()
g = G("spreider"); g.box((-.006, 0, .02), (.008, .014, .04), "steel", .002); g.box((.006, 0, .02), (.008, .014, .04), "steel", .002); g.tube([(-.006, 0, .04), (.01, 0, .06), (.03, 0, .19)], .005, "steel"); g.tube([(.006, 0, .04), (-.01, 0, .06), (-.03, 0, .19)], .005, "steel"); g.done()
g = G("spalk"); g.box((0, 0, 0), (.08, .005, .24), "plaster", .002); g.done()
g = G("microfilament"); g.cyl((0, 0, .04), (0, 0, .16), .006, "plastic_blue"); g.cyl((0, 0, 0), (0, 0, .04), .0006, "plastic_white", seg=6); g.done()
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "tools.glb"), export_apply=True, export_yup=True, export_texcoords=False)
