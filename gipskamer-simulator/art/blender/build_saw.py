"""blender -b --factory-startup -P build_saw.py -- <uitvoermap> : gipszaag met trillend zaagblad (gipszaag.glb).
Eigen vormgeving, niet naar een merk. z = van zaagblad naar snoer; het blad raakt het gips in de oorsprong."""
import os, sys, math
here = os.path.dirname(os.path.abspath(__file__)); src = open(os.path.join(here, "build_hospital.py")).read()
exec(src[:src.index("def mark(n")])
R = .0325; Y = .021   # straal zaagblad; hart van het motorhuis naast het blad
g = G("zaag")
# kop met haakse overbrenging
g.lathe([(0, .012), (.012, .012), (.0155, .015), (.0165, .022), (.0165, .058), (.0185, .066), (.0215, .071), (.0225, .078)], (0, Y, 0), "steel", 40)
g.cyl((0, Y - .017, R), (0, .003, R), .0095, "steel", .0075, 28); g.cyl((0, Y + .015, R), (0, Y + .0185, R), .009, "dark_metal", .0078, 28)
for a in range(4): q = a * math.pi / 2 + .78; g.cyl((.0055 * math.cos(q), Y + .0180, R + .0055 * math.sin(q)), (.0055 * math.cos(q), Y + .0192, R + .0055 * math.sin(q)), .0012, "steel", seg=10)
# huis: rubberen greep met ribbels, motorhuis, achterkap
g.lathe([(.0225, .078), (.0245, .080), (.0250, .084), (.0250, .090)], (0, Y, 0), "plastic_blue", 40)
rib = [(.0235, .090)]
for i in range(12): z = .092 + i * .0055; rib += [(.0236, z), (.0247, z + .001), (.0247, z + .0036), (.0236, z + .0046)]
g.lathe(rib + [(.0236, .160)], (0, Y, 0), "rubber", 40)
g.lathe([(.0240, .160), (.0262, .163), (.0278, .170), (.0284, .185), (.0284, .222), (.0274, .232)], (0, Y, 0), "plastic_white", 44)
g.lathe([(.0274, .232), (.0277, .2335), (.0277, .2365), (.0268, .238)], (0, Y, 0), "plastic_blue", 44)
g.lathe([(.0268, .238), (.0255, .247), (.0205, .254), (.0110, .257), (0, .2575)], (0, Y, 0), "plastic_grey", 44)
for k in range(10):   # koelsleuven
    a = k / 10 * 2 * math.pi + .31
    if abs(math.cos(a)) > .93 and math.cos(a) > 0: continue
    c = (.0279 * math.cos(a), Y + .0279 * math.sin(a), .206); t = bmesh.new(); bmesh.ops.create_cube(t, size=1); bmesh.ops.scale(t, vec=(.0018, .0034, .024), verts=t.verts); bmesh.ops.rotate(t, matrix=Matrix.Rotation(a, 3, "Z"), verts=t.verts); bmesh.ops.translate(t, vec=c, verts=t.verts); g._add(t, "dark_metal", False)
g.box((.0278, Y, .184), (.0040, .0125, .021), "dark_metal", .0016); g.box((.0302, Y, .187), (.0030, .0082, .0095), "plastic_red", .0012)   # schuifschakelaar
g.lathe([(.0085, .252), (.0085, .262), (.0072, .264), (.0072, .267), (.0080, .268), (.0062, .272), (.0062, .275), (.0070, .276), (.0050, .286)], (0, Y, 0), "rubber", 20)
P_ = [(0, Y, .284), (.001, Y + .003, .305), (.004, Y + .012, .328), (.010, Y + .028, .348), (.020, Y + .050, .362), (.034, Y + .078, .368)]; g.tube(P_, .0036, "rubber", 12); g.done()
# zaagblad: dun, gezet getand, met spangaten en klemmoer
b = G("zaag_blad"); N = 72; HH = .00045
t = bmesh.new(); rr = lambda i: R if i % 2 == 0 else R - .0017
hub, holes = .0125, 6
def ring(r, y, n=N * 2): return [t.verts.new(((r if not callable(r) else r(i)) * math.cos(2 * math.pi * i / n), y, (r if not callable(r) else r(i)) * math.sin(2 * math.pi * i / n))) for i in range(n)]
rs = [ring(hub * .3, -HH), ring(.0165, -HH), ring(.0225, -HH), ring(R - .0032, -HH), ring(rr, -HH), ring(rr, HH), ring(R - .0032, HH), ring(.0225, HH), ring(.0165, HH), ring(hub * .3, HH)]; n = N * 2
gap = lambda i: (i % (n // holes)) < (n // holes) * .36
for k, (A, B_) in enumerate(zip(rs, rs[1:])):
    for i in range(n):
        if k in (1, 7) and gap(i): continue
        t.faces.new((A[i], B_[i], B_[(i + 1) % n], A[(i + 1) % n]))
for i in range(n):   # randen van de gaten
    if gap(i):
        j = (i + 1) % n
        for q, w_ in ((1, 8), (2, 7)): t.faces.new((rs[q][i], rs[q][j], rs[w_][j], rs[w_][i]))
        if not gap(i - 1): t.faces.new((rs[1][i], rs[2][i], rs[7][i], rs[8][i]))
        if not gap(j): t.faces.new((rs[1][j], rs[2][j], rs[7][j], rs[8][j]))
for i in range(0, n, 2):   # tanden om en om naar buiten gezet
    for q in (4, 5): rs[q][i].co.y += .00035 * (1 if (i // 2) % 2 else -1)
bmesh.ops.recalc_face_normals(t, faces=t.faces[:]); b._add(t, "steel", False)
b.cyl((0, -.0016, 0), (0, -.0004, 0), .0105, "steel", seg=36); b.cyl((0, -.0052, 0), (0, -.0016, 0), .0062, "dark_metal", seg=6); b.cyl((0, -.0068, 0), (0, -.0052, 0), .0028, "steel", seg=16); b.cyl((0, .0004, 0), (0, .003, 0), .0095, "steel", seg=36); o = b.done(); o.location = (0, 0, R)
for o in SC.objects: m = o.modifiers.new("e", "EDGE_SPLIT"); m.split_angle = math.radians(38)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "gipszaag.glb"), export_apply=True, export_yup=True, export_texcoords=False); print("KLAAR zaag", [len(o.data.vertices) for o in SC.objects])
