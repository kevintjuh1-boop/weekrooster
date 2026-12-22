extends SceneTree
## Close-ups van het gips zonder ziekenhuis (snel).  tests/shots.sh shot_cast <map> kunststof kalkgips softcast spalk gespleten
func _initialize() -> void:
	await process_frame; _run()
func _run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args(); var out: String = a[0]; var part: String = a[1]
	var w: Node3D = Node3D.new(); root.add_child(w); root.size = Vector2i(1200, 800)
	var env: WorldEnvironment = WorldEnvironment.new(); var e: Environment = Environment.new(); env.environment = e; e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.60, 0.64, 0.66); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.95, 0.97, 1.0); e.ambient_light_energy = 0.42; e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.ssao_enabled = true; w.add_child(env)
	var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation_degrees = Vector3(-52, 38, 0); l.light_energy = 1.25; l.shadow_enabled = true; l.directional_shadow_max_distance = 3.0; w.add_child(l)
	var cam: Camera3D = Camera3D.new(); w.add_child(cam); cam.fov = 32; cam.near = 0.02
	var ac: PatientActor = PatientActor.new(); w.add_child(ac); var s: PatientState = PatientState.create(GameDatabase.patient_case(&"ria_van_dijk"), 1001); ac.setup(s); s.fracture.reduce(0.95, 2.0); ac.set_arm(PatientActor.ArmPose.RAISED, true); var p: LimbProfile = s.profile
	var mat: StringName = StringName(part) if part in ["kunststof", "kalkgips", "softcast"] else &"kunststof"; var lo: float = p.t_wrist * 0.30; var hi: float = p.t_mcp - 0.036
	s.cast.pull_stockinette(&"tricot", lo - 0.03, p.t_mcp - 0.002, 2.0); Trajectories.wind(s.cast, &"watten", 7.5, lo + 0.015, hi + 0.004, 0.5, 0.25, 2.0)
	if part == "spalk": s.cast.place_splint(&"spalk", 0.0, 0.085, lo, p.t_mcp - 0.012, 2.0); Trajectories.wind(s.cast, &"zwachtel", 8.0, lo + 0.03, hi - 0.004, 0.5, 0.3, 2.0)
	elif part != "watten":
		Trajectories.wind(s.cast, mat, 7.5, hi, lo + 0.03, 0.5, 0.33, 2.0, 0.05, {"gespleten": 1, "softcast": 5, "kunststof": 0}.get(part, 0)); s.cast.mold(p.t_fracture + 0.018, 0.0, 1.0, false); s.cast.fold_edges(2.0)
	s.cast.cure_step(60.0)
	if part == "gespleten": s.cast.saw(p.t0, p.t1, 0.5); s.cast.spread(5.0)
	s.finish_cast(); ac.sync_state()
	for i: int in 40: await process_frame if i < 2 else null
	var c: Vector3 = ac.limb.global_transform * p.axis_point(p.t_wrist * 0.95)
	for v: Array in [["boven", Vector3(0.10, 0.42, 0.30), Vector3.ZERO], ["dicht", Vector3(-0.10, 0.17, 0.16), Vector3(0, 0, 0.03)]]:
		cam.look_at_from_position(c + v[1], c + v[2])
		for i: int in 3: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/c_%s_%s.png" % [out, part, v[0]]); print("MELD ", part, " ", v[0])
	quit()
