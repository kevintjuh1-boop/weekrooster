extends SceneTree
## Visuele controle: xvfb-run godot -s tests/shot_patient.gd -- <uitvoermap>
func _initialize() -> void:
	await process_frame
	_run()
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var w: Node3D = Node3D.new(); root.add_child(w); root.size = Vector2i(825, 600)
	var env: WorldEnvironment = WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.6, 0.62); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.55; env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX; w.add_child(env)
	var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation_degrees = Vector3(-50, 35, 0); l.shadow_enabled = true; l.shadow_normal_bias = 2.0; l.directional_shadow_max_distance = 6.0; w.add_child(l)
	var cam: Camera3D = Camera3D.new(); w.add_child(cam); cam.fov = 40
	var a: PatientActor = PatientActor.new(); w.add_child(a); var s: PatientState = PatientState.create(GameDatabase.patient_case(StringName(OS.get_cmdline_user_args()[2]) if OS.get_cmdline_user_args().size() > 2 and OS.get_cmdline_user_args()[2].contains("_") else &"ria_van_dijk"), 1001); s.edema = 0.5
	a.setup(s); a.look_target = cam; a.set_arm(PatientActor.ArmPose.REST_TABLE, true)
	var shot: Callable = func(n: String, from: Vector3, to: Vector3) -> void:
		cam.look_at_from_position(from, to)
		for i: int in 5: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "/" + n + ".png")
	var wr: Vector3
	var part: String = OS.get_cmdline_user_args()[1]
	if part == "a":
		await shot.call("p1", Vector3(0.25, 1.25, 1.35), Vector3(0.0, 1.0, 0.1))
		wr = a.limb.global_transform * s.profile.axis_point(s.profile.t_wrist)
		await shot.call("p2", wr + Vector3(0.12, 0.3, 0.32), wr)
		a.set_layers(1); await shot.call("p3", wr + Vector3(0.12, 0.3, 0.32), wr)
	elif part == "b":
		s.fracture.reduce(0.9, 2.0); a.set_arm(PatientActor.ArmPose.RAISED, true); Trajectories.apply_cast(s, "A"); s.cast.fold_edges(0.0); a.sync_state()
		for i: int in 3: await process_frame
		wr = a.limb.global_transform * s.profile.axis_point(s.profile.t_wrist * 0.95)
		await shot.call("p4", wr + Vector3(-0.22, 0.3, 0.28), wr)
		a.set_arm(PatientActor.ArmPose.SLING, true); var sv: SlingView = SlingView.new(); sv.attach(a, &"mitella")
		await shot.call("p5", Vector3(0.35, 1.2, 1.45), Vector3(0.0, 0.95, 0.1))
		await shot.call("p6", Vector3(-0.5, 1.3, -1.2), Vector3(0.0, 1.0, 0.0))
	if part == "band":
		s.fracture.reduce(0.9, 2.0); Trajectories.apply_cast(s, "A"); s.cast.fold_edges(0.0); a.sync_state(); a.set_arm(PatientActor.ArmPose.SLING, true)
		for i: int in 3: await process_frame
		var fs: SlingView = SlingView.create(&"draagband"); fs.attach(a, &"draagband", false); await shot.call(a.state.case_def.id.left(2) + "_b0", Vector3(0.35, 1.2, 1.35), Vector3(0.0, 0.98, 0.1)); fs.queue_free()
		var t0: int = Time.get_ticks_usec(); fs = SlingView.create(&"draagband"); fs.attach(a, &"draagband"); print("MELD band ms ", (Time.get_ticks_usec() - t0) / 1000.0)
		await shot.call(a.state.case_def.id.left(2) + "_b1", Vector3(0.35, 1.2, 1.35), Vector3(0.0, 0.98, 0.1)); await shot.call(a.state.case_def.id.left(2) + "_b2", Vector3(-0.35, 1.45, -0.95), Vector3(0.0, 1.15, 0.0)); wr = a.limb.global_transform * s.profile.axis_point(s.profile.t_wrist); await shot.call(a.state.case_def.id.left(2) + "_b3", wr + Vector3(-0.15, 0.22, 0.42), wr + Vector3(0.03, 0.05, 0))
	quit()
