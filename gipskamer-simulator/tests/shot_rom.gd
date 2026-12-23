extends SceneTree
## Walker en instelbare scharnierbraces van dichtbij, in verschillende standen.  -- <map> <walker|enkel|knie|elleboog>
func _initialize() -> void:
	await process_frame; _run()
func _run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args(); var out: String = a[0]; var part: String = a[1]
	var w: Node3D = Node3D.new(); root.add_child(w); root.size = Vector2i(760, 640)
	var env: WorldEnvironment = WorldEnvironment.new(); var e: Environment = Environment.new(); env.environment = e; e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.60, 0.64, 0.66); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.95, 0.97, 1.0); e.ambient_light_energy = 0.55; e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.ssao_enabled = true; w.add_child(env)
	var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation_degrees = Vector3(-48, 40, 0); l.light_energy = 1.3; l.shadow_enabled = true; l.directional_shadow_max_distance = 5.0; w.add_child(l)
	var cam: Camera3D = Camera3D.new(); w.add_child(cam); cam.fov = 34; cam.near = 0.02
	var arm: bool = part == "elleboog"; var s: PatientState = PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(&"ria_van_dijk" if arm else &"daan_visser"), 7, {"elleboog": "elleboog_stabiel", "knie": "knieschijf_stabiel"}.get(part, "breuk_stabiel")), 7); var p: LimbProfile = s.profile
	var ac: PatientActor = PatientActor.new(); w.add_child(ac); ac.setup(s)
	s.set_long(part in ["elleboog", "knie"]); ac.apply_profile(); p = s.profile
	if part == "walker": s.cast.place_splint(&"walker", 0.0, 1.0, p.t0 + 0.035, p.t_mcp - 0.004, 2.0); s.cast.state.cure = 1.0
	else:
		var k: StringName = StringName("rom_" + part); RomBrace.put(s, k); s.cast.state.rom = RomBrace.advice(k, 20.0)
	s.finish_cast(); ac.sync_state(); ac.set_arm(PatientActor.ArmPose.RAISED, true)
	var angs: Array = {"walker": [0.0], "enkel": [0.0, 35.0, -22.5], "knie": [20.0, 0.0, 90.0], "elleboog": [90.0, 20.0, 120.0]}[part]; var i: int = 0
	for ang: float in angs:
		if part != "walker": s.cast.state.rom = Vector2(ang, ang) if i > 0 else RomBrace.advice(StringName("rom_" + part), 20.0); (ac._walker as RomBraceView).set_limits(s.cast.state.rom)
		for q: int in 4: await process_frame
		if part != "walker": ac.rom_deg = ang; await process_frame; ac.rom_deg = ang
		var v: RomBraceView = ac._walker as RomBraceView; var c: Vector3 = ac.limb.global_transform * (v.face if v != null else p.axis_point(p.t_wrist * 0.85)); var d: Vector3 = (ac.limb.global_basis * (v.out if v != null else p.radial)).normalized()
		if i == 0: cam.look_at_from_position(c + d * 0.30 + Vector3(0, 0.05, 0.03), c); await _save("%s/%s_dicht.png" % [out, part])
		cam.look_at_from_position(c + d * 1.0 + Vector3(0, 0.30, 0.35), c); await _save("%s/%s_%d.png" % [out, part, i]); i += 1
	quit()
func _save(f: String) -> void:
	for q: int in 3: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(f)
