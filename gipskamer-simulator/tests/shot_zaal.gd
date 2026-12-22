extends SceneTree
## Kamers van het ziekenhuis zonder patiënt.  -- <map> <gips|wacht|gang|seh>
func _initialize() -> void:
	await process_frame
	var a: PackedStringArray = OS.get_cmdline_user_args(); root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(960, 540); var h: Hospital = Hospital.new(); root.add_child(h); h.build(); var e: WorldEnv = WorldEnv.new(); e.tier = 1; root.add_child(e); e.build(h)
	var c: Camera3D = Camera3D.new(); root.add_child(c); c.fov = 62.0; c.current = true
	var v: Array = {"gips": [Vector3(2.1, 1.6, -2.0), Vector3(5.3, 0.75, -5.6)], "wacht": [Vector3(1.2, 1.6, 1.9), Vector3(6.5, 0.8, 5.6)], "gang": [Vector3(3.0, 1.6, 0.2), Vector3(14.0, 1.2, -0.3)], "seh": [Vector3(16.0, 1.6, 2.0), Vector3(22.0, 0.8, 5.5)], "tafel": [Vector3(4.4, 1.5, -5.7), Vector3(5.1, 0.9, -6.7)]}[a[1]]
	c.look_at_from_position(v[0], v[1])
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/zaal_%s.png" % [a[0], a[1]]); quit()
