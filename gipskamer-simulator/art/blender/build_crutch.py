"""blender -b --factory-startup -P build_crutch.py -- <uitvoermap> : elleboogkruk. Oorsprong = greep; onderbuis apart, zodat de lengte instelbaar is."""
import bpy, sys, math, os
from mathutils import Vector
out = sys.argv[sys.argv.index("--") + 1]; bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, c, m, r):
    x = bpy.data.materials.new(n); x.use_nodes = True; b = x.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Metallic"].default_value = m; b.inputs["Roughness"].default_value = r; return x
alu, pl, rb, hole = mat("aluminium", (.72, .74, .77), 1, .32), mat("kunststof_grijs", (.10, .12, .14), 0, .48), mat("rubber", (.03, .03, .035), 0, .85), mat("gat", (.01, .01, .01), 0, .9)
def tube(pts, r, m, res=20):
    c = bpy.data.curves.new("c", "CURVE"); c.dimensions = "3D"; s = c.splines.new("POLY"); s.points.add(len(pts) - 1)
    for p, q in zip(s.points, pts): p.co = (*q, 1)
    c.bevel_depth = r; c.bevel_resolution = res // 4; c.use_fill_caps = True; o = bpy.data.objects.new("c", c); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.convert(target="MESH"); o.data.materials.append(m); o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons)); o.select_set(False); return o
def join(n, os_):
    for o in os_: o.select_set(True)
    bpy.context.view_layer.objects.active = os_[0]; bpy.ops.object.join(); o = bpy.context.object; o.name = n; o.data.name = n
    e = o.modifiers.new("e", "EDGE_SPLIT"); e.split_angle = math.radians(50); bpy.ops.object.modifier_apply(modifier="e"); o.select_set(False); return o
# bovendeel: buis van -0.42 (onder greep) tot greep, dan schuin naar achteren naar de manchet; voorwaarts = -Y (Godot +Z)
up = [tube([(0, 0, -.42), (0, 0, .012), (0, .012, .045), (0, .05, .13), (0, .075, .215)], .0115, alu)]
up.append(tube([(0, .004, 0), (0, -.02, .002), (0, -.105, .004)], .0145, pl)); up.append(tube([(0, -.103, .004), (0, -.112, .004)], .017, pl)); up.append(tube([(0, 0, -.022), (0, 0, .02)], .0165, pl))
arc = [(.052 * math.sin(a), .032 - .052 * math.cos(a) + .052, .0) for a in [math.radians(x) for x in range(-125, 126, 10)]]
for k in range(9):   # manchet: open naar voren
    z = .205 + k * .007; s_ = 1 - .05 * abs(k - 4) / 4; up.append(tube([(x * s_, .052 + .052 * (1 - s_) + (y - .032) * s_ - .012 + (z - .205) * .3, z) for x, y, _ in [(p[0], .052 - p[1] + .032, 0) for p in arc]], .0042, pl, 12))
up.append(tube([(0, 0, -.43), (0, 0, -.405)], .0145, pl))
for i in range(7): up.append(tube([(-.0118, 0, -.38 + i * .025), (.0118, 0, -.38 + i * .025)], .0028, hole, 8))
join("kruk_boven", up)
lo = [tube([(0, 0, 0), (0, 0, .62)], .0092, alu), tube([(0, 0, -.002), (0, 0, .05)], .0135, rb), tube([(0, 0, -.004), (0, 0, .012)], .021, rb)]
join("kruk_onder", lo)   # oorsprong = punt op de vloer
bpy.ops.object.select_all(action="SELECT"); bpy.ops.export_scene.gltf(filepath=os.path.join(out, "kruk.glb"), export_yup=True); print("KLAAR kruk")
