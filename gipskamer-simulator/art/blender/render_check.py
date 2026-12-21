import bpy,sys,math
from mathutils import Vector
a=sys.argv[sys.argv.index("--")+1:]; f,o,tx,ty,tz,d,az,el=a[0],a[1],*map(float,a[2:8]); hide=a[8].split(",") if len(a)>8 else []
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f); s=bpy.context.scene
for x in bpy.data.objects:
    if any(x.name.startswith(h) for h in hide if h) or x.name.startswith("Icosphere"): x.hide_render=True
c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); s.collection.objects.link(c); s.camera=c; t=Vector((tx,ty,tz)); az,el=math.radians(az),math.radians(el)
c.location=t+Vector((math.sin(az)*math.cos(el),-math.cos(az)*math.cos(el),math.sin(el)))*d; c.rotation_euler=(t-c.location).to_track_quat("-Z","Y").to_euler(); c.data.lens=50; c.data.clip_start=.01
s.render.engine="BLENDER_WORKBENCH"; s.display.shading.light="STUDIO"; s.display.shading.color_type="TEXTURE"; s.display.shading.show_cavity=True; s.render.resolution_x=900; s.render.resolution_y=900; s.render.filepath=o; s.view_settings.view_transform="Standard"
bpy.ops.render.render(write_still=True)
