"""blender -b --factory-startup -P art/blender/build_chest.py -- <model.glb> <uit.glb>
Gesloten borstkas en schouderblad voor de schouderfoto: het gewone skelet heeft kiertjes, en daar gaat het optellen van botdikte mis."""
import bpy, sys
a = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=a[0])
o = next(x for x in bpy.data.objects if x.type == "MESH" and x.name.startswith("skelet"))
bpy.ops.object.select_all(action="DESELECT"); bpy.context.view_layer.objects.active = o; o.select_set(True)
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM"); [o.modifiers.remove(m) for m in list(o.modifiers)]
if o.data.shape_keys: o.shape_key_clear()
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for x in list(bpy.data.objects):
    if x != o: bpy.data.objects.remove(x)
top = max(v.co.z for v in o.data.vertices)
import bmesh
b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.remove_doubles(b, verts=b.verts, dist=0.0002)
bmesh.ops.delete(b, geom=[v for v in b.verts if v.co.z < top - 0.62], context="VERTS")
bmesh.ops.holes_fill(b, edges=[e for e in b.edges if len(e.link_faces) == 1], sides=60); b.to_mesh(o.data); b.free()
m = o.modifiers.new("v", "REMESH"); m.mode = "VOXEL"; m.voxel_size = 0.0016; m.use_smooth_shade = True
s = o.modifiers.new("s", "SMOOTH"); s.factor = 0.5; s.iterations = 2
d = o.modifiers.new("d", "DECIMATE"); d.ratio = 0.05
for x in ("v", "s", "d"): bpy.ops.object.modifier_apply(modifier=x)
o.data.materials.clear(); o.name = o.data.name = "borstkas"
print("KLAAR", len(o.data.vertices), top)
bpy.ops.export_scene.gltf(filepath=a[1], use_selection=True, export_normals=True, export_texcoords=False, export_materials="NONE", export_animations=False, export_skins=False)
