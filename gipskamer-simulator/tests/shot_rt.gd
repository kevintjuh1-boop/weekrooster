extends SceneTree
## Vergelijkt beeld zonder en met raytracing.  -- <map> <aan|uit>
func _initialize() -> void:
	await process_frame
	var a: PackedStringArray = OS.get_cmdline_user_args(); root.size = Vector2i(960, 540); var h: Hospital = Hospital.new(); root.add_child(h); h.build(); var e: WorldEnv = WorldEnv.new(); e.tier = 0; root.add_child(e); e.build(h)
	var c: Camera3D = Camera3D.new(); root.add_child(c); c.look_at_from_position(Vector3(2.1, 1.65, -2.0), Vector3(5.3, 0.75, -5.6))
	if a[1] != "uit":
		e.rt = RayTracing.new(); e.rt.gather(h.static_meshes, h.lights); var k: Compositor = Compositor.new(); k.compositor_effects = [e.rt] as Array[CompositorEffect]; e.we.compositor = k; e.rt.debug = float({"gi": 1, "spec": 2, "ruw": 3, "normaal": 4}.get(a[1], 0)); e.rt.set_enabled_rt(true)
	for i: int in 5: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/rt_%s.png" % [a[0], a[1]])
	if e.rt != null: print("MELD rt frames ", e.rt.frames_done, " fout '", e.rt.failed, "' driehoeken ", e.rt._count / 3, " beschikbaar ", e.rt_available())
	quit()
