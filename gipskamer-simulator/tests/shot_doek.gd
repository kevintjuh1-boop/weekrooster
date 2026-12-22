extends SceneTree
## Draagdoeken van voren, van dichtbij en achter de nek.  -- <uitvoermap> [casus]
func _initialize() -> void:
	await process_frame; _run()
func _run() -> void:
	var a_: PackedStringArray = OS.get_cmdline_user_args(); root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(620, 620); var w: Node3D = Node3D.new(); root.add_child(w)
	var env: WorldEnvironment = WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.6, 0.62); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.8, 0.85, 0.9); env.environment.ambient_light_energy = 0.45; env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC; w.add_child(env)
	for r: float in [35.0, 170.0]:
		var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation_degrees = Vector3(-45, r, 0); l.shadow_enabled = true; l.light_energy = 0.9; w.add_child(l)
	var cam: Camera3D = Camera3D.new(); w.add_child(cam); cam.fov = 40; var a: PatientActor = PatientActor.new(); w.add_child(a); a.setup(PatientState.create(GameDatabase.patient_case(StringName(a_[1]) if a_.size() > 1 else &"ria_van_dijk"), 7)); a.look_target = cam; a.set_arm(PatientActor.ArmPose.SLING, true)
	for id: StringName in [&"mitella", &"sling", &"schouderimmobilizer", &"draagband"]:
		var v: SlingView = SlingView.create(id); v.attach(a, id, true)
		for i: int in 5: await process_frame
		var e: Vector3 = a.limb.global_transform * a.state.profile.axis_point(0.12); var n: Vector3 = a.skeleton.global_transform * a.pose.pos("neck01")
		for k: Array in [["voor", Vector3(0.25, 1.2, 1.1), e.lerp(n, 0.4)], ["dicht", e + Vector3(0.10, 0.12, 0.34), e], ["nek", n + Vector3(0.18, 0.16, -0.45), n]]:
			cam.look_at_from_position(k[1], k[2])
			for i: int in 2: await process_frame
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/%s_%s.png" % [a_[0], id, k[0]])
		v.queue_free()
	quit()
