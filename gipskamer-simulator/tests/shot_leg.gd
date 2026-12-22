extends SceneTree
## Beenpatient zonder ziekenhuis.  tests/shots.sh shot_leg <map> <deel>   delen: bloot gips spalk walker brace krukken loop foto kalk
func _initialize() -> void:
	await process_frame; _run()
func _run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args(); var out: String = a[0]; var part: String = a[1]; var id: StringName = StringName(a[2]) if a.size() > 2 and a[2].contains("_") else &"els_vermeer"
	var w: Node3D = Node3D.new(); root.add_child(w); root.size = Vector2i(900, 700)
	var env: WorldEnvironment = WorldEnvironment.new(); var e: Environment = Environment.new(); env.environment = e; e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.60, 0.64, 0.66); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.95, 0.97, 1.0); e.ambient_light_energy = 0.45; e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.ssao_enabled = true; w.add_child(env)
	var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation_degrees = Vector3(-52, 38, 0); l.light_energy = 1.25; l.shadow_enabled = true; l.directional_shadow_max_distance = 5.0; w.add_child(l)
	var cam: Camera3D = Camera3D.new(); w.add_child(cam); cam.fov = 34; cam.near = 0.02
	var s: PatientState = PatientState.create(GameDatabase.patient_case(id), 1001); var p: LimbProfile = s.profile
	var n: String = "l_%s_%s" % [String(id).left(3), part]
	if part == "foto":
		root.size = Vector2i(1600, 700); root.content_scale_size = root.size; var r: RadiologySystem = RadiologySystem.new(); root.add_child(r); var k: int = 0
		for v: Array in [["PA", 0], ["LAT", 0], ["PA", 1]]:
			if v[1]: s.fracture.reduce(0.9, 2.0); Trajectories.apply_cast(s, "A")
			var d: Dictionary = await r.acquire(s, v[0]); var c: ColorRect = ColorRect.new(); c.material = RadiologySystem.film_material(RadiologySystem.load_texture(d)); c.size = Vector2(530, 662); c.position = Vector2(k * 534, 0); root.add_child(c); k += 1
		for i: int in 4: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/%s.png" % [out, n]); quit(); return
	var ac: PatientActor = PatientActor.new(); w.add_child(ac); ac.setup(s); ac.look_target = cam; ac.set_arm(PatientActor.ArmPose.REST_TABLE, true); var x: float = 1.0 if p.side == "L" else -1.0
	var shot: Callable = func(m: String, from: Vector3, to: Vector3) -> void:
		cam.look_at_from_position(from, to)
		for i: int in 5: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, n, m])
	var a0: float = p.t0 + 0.03; var b0: float = p.t_mcp - 0.05
	if part in ["gips", "kalk", "softcast"]:
		s.fracture.reduce(0.95, 2.0); var m: StringName = {"gips": &"kunststof", "kalk": &"kalkgips", "softcast": &"softcast"}[part]
		s.cast.pull_stockinette(&"tricot", a0 - 0.02, p.t_mcp - 0.002, 2.0); Trajectories.wind(s.cast, &"watten", 10.0, a0 + 0.045, b0 + 0.012, 0.5, 0.25, 2.0); Trajectories.wind(s.cast, m, 10.0, b0, a0 + 0.06, 0.5, 0.33, 2.0, 0.05, 1); s.cast.mold(p.t_fracture + 0.03, p.theta0, 1.0, false); s.cast.fold_edges(2.0)
	elif part == "spalk":
		s.cast.pull_stockinette(&"tricot", a0 - 0.02, p.t_mcp - 0.002, 2.0); Trajectories.wind(s.cast, &"watten", 10.0, a0 + 0.045, b0 + 0.012, 0.5, 0.25, 2.0); s.cast.place_splint(&"spalk", PI, 0.13, a0, p.t_mcp - 0.01, 2.0); Trajectories.wind(s.cast, &"zwachtel", 10.0, a0 + 0.05, b0, 0.5, 0.3, 2.0)
	elif part == "walker": s.cast.place_splint(&"walker", 0.0, 1.0, p.t0 + 0.035, p.t_mcp - 0.004, 2.0)
	elif part == "brace": s.cast.place_splint(&"brace", 0.0, 1.0, p.t_wrist - 0.15, p.t_mcp - 0.055, 2.0)
	s.cast.cure_step(60.0); s.finish_cast(); ac.sync_state()
	for i: int in 3: await process_frame
	if part in ["krukken", "loop"]:
		s.aid = &"krukken"; ac.stand(); ac.update_crutches(); ac.grip = 0.0; ac.grip_goal = 0.0; s.cast.pull_stockinette(&"tricot", a0 - 0.02, p.t_mcp - 0.002, 2.0); Trajectories.wind(s.cast, &"kunststof", 10.0, b0, a0 + 0.06, 0.5, 0.33, 2.0); ac.sync_state()
		if part == "krukken":
			await shot.call("0", Vector3(0.7 * x, 1.1, 3.2), Vector3(0, 0.85, 0)); ac.grip = 1.0; ac.grip_goal = 1.0; await shot.call("1", Vector3(0.9 * x, 1.1, 3.1), Vector3(0, 0.85, 0)); quit(); return
		for k: int in 4:
			ac.walk([Vector3(0, 0, 9)] as Array[Vector3]); ac.position = Vector3.ZERO; ac.set_process(false); ac._phase = k * 0.25; ac._gait(); await shot.call(str(k), Vector3(3.0 * x, 1.0, 0.9), Vector3(0, 0.85, 0))
		quit(); return
	var c: Vector3 = ac.limb.global_transform * p.axis_point(p.t_wrist * 0.85)
	await shot.call("zij", c + Vector3(0.95 * x, 0.42, 0.42), c + Vector3(0, 0.02, 0)); await shot.call("voor", c + Vector3(0.45 * x, 0.45, 0.85), c)
	if part == "bloot": await shot.call("heel", Vector3(1.6 * x, 1.3, 2.0), Vector3(0, 0.7, 0.35))
	quit()
