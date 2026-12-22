extends SceneTree
## Visuele controle van breuken: -- <uitvoermap> foto|huid <casus:letsel:seed> ...
func _initialize() -> void:
	await process_frame
	var a: PackedStringArray = OS.get_cmdline_user_args(); var list: PackedStringArray = a.slice(2); root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(480 * list.size(), 1200)
	var env: WorldEnvironment = WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.6, 0.62); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.55; env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	var r: RadiologySystem = RadiologySystem.new(); root.add_child(r)
	if a[1] == "huid":
		root.add_child(env); var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation_degrees = Vector3(-50, 35, 0); l.shadow_enabled = true; root.add_child(l); root.size = Vector2i(560, 420)
	for i: int in list.size():
		var q: PackedStringArray = list[i].split(":"); var s: PatientState = PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(StringName(q[0])), int(q[2]), q[1]), int(q[2])); s.edema = 0.6; s.hours = float(q[3]) * 24.0 if q.size() > 3 else s.hours; if q.size() > 4 and q[4] == "op": s.fracture.operate(s.hours)
		s.hematoma = 0.5; print("MELD ", list[i], " ", s.case_def.fracture.display_name, " / ", s.case_def.fracture.pattern)
		if a[1] == "foto":
			for k: int in 2:
				var d: Dictionary = await r.acquire(s, ["PA", "LAT"][k], 0.0, q[5] if q.size() > 5 else ""); var c: ColorRect = ColorRect.new(); c.material = RadiologySystem.film_material(RadiologySystem.load_texture(d)); c.size = Vector2(478, 598); c.position = Vector2(i * 480, k * 600); root.add_child(c)
			continue
		var p: PatientActor = PatientActor.new(); root.add_child(p); p.setup(s); p.set_arm(PatientActor.ArmPose.REST_TABLE, true)
		var cam: Camera3D = Camera3D.new(); root.add_child(cam); cam.fov = 40; cam.current = true
		for lay: int in [0, 2]:
			p.set_layers(lay)
			for z: int in 40: await process_frame
			var at: Vector3 = p.limb.global_transform * s.profile.axis_point(s.profile.t_fracture); cam.look_at_from_position(at + (Vector3(0.12, 0.42, 0.42) if s.profile.leg else Vector3(0.10, 0.32, 0.30)), at)
			for z: int in 3: await process_frame
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/h_%d_%s_%d.png" % [a[0], i, q[1], lay])
		cam.queue_free(); p.queue_free(); await process_frame
	if a[1] == "foto":
		for i: int in 4: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/f_%s.png" % [a[0], list[0].replace(":", "_")])
	quit()
