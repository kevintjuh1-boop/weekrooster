extends SceneTree
## Gipskleuren, loopzool en waterdichte vulling, op verschillende mensen en kleding.  -- <map> <casus:kleur:mat:zool:water> ...
func _initialize() -> void:
	await process_frame; _run()
func _run() -> void:
	var o: PackedStringArray = OS.get_cmdline_user_args(); root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(560, 560); var w: Node3D = Node3D.new(); root.add_child(w)
	var env: WorldEnvironment = WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.6, 0.64, 0.66); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.9, 0.92, 0.95); env.environment.ambient_light_energy = 0.5; w.add_child(env)
	var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation_degrees = Vector3(-50, 38, 0); l.shadow_enabled = true; l.directional_shadow_max_distance = 5.0; w.add_child(l); var cam: Camera3D = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.near = 0.03
	for x: String in o.slice(1):
		var q: PackedStringArray = x.split(":"); var s: PatientState = PatientState.create(GameDatabase.patient_case(StringName(q[0])), 1000 + int(q[1])); var p: LimbProfile = s.profile; s.fracture.reduce(0.95, 2.0); s.cast.state.waterproof = q[4] == "1"
		var a0: float = p.t0 + 0.04; var b0: float = p.t_mcp - (0.05 if p.leg else 0.036); var wd: float = 10.0 if p.leg else 7.5
		s.cast.pull_stockinette(&"tricot", a0 - 0.02, p.t_mcp - 0.002, 2.0); Trajectories.wind(s.cast, &"watten", wd, a0 + 0.03, b0 + 0.012, 0.5, 0.25, 2.0); Trajectories.wind(s.cast, StringName(q[2]), wd, b0, a0 + 0.05, 0.5, 0.33, 2.0, 0.05, int(q[1])); s.cast.fold_edges(2.0); s.cast.cure_step(60.0); s.cast.state.sole = q[3] == "1"; s.finish_cast()
		var a: PatientActor = PatientActor.new(); w.add_child(a); a.setup(s); a.look_target = cam; a.set_arm(PatientActor.ArmPose.RAISED, true); var sx: float = 1.0 if p.side == "L" else -1.0
		for i: int in 4: await process_frame
		var c: Vector3 = a.limb.global_transform * p.axis_point(lerpf(p.t0, p.t_mcp, 0.6))
		for v: Array in [["heel", Vector3(sx * 0.9, 1.35, 1.9), Vector3(0, 0.75, 0.3)], ["dicht", c + Vector3(sx * 0.12, 0.30, 0.42), c]]:
			cam.look_at_from_position(v[1], v[2])
			for i: int in 2: await process_frame
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [o[0], q[0].left(5), q[1], v[0]])
		a.queue_free()
	quit()
