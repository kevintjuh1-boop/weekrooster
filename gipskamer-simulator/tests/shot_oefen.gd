extends SceneTree
## Oefenen, wrijven en zwaaien in stappen.  -- <uitvoermap> <casus>
func _initialize() -> void:
	await process_frame; _run()
func _run() -> void:
	var o: PackedStringArray = OS.get_cmdline_user_args(); root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(480, 480); var w: Node3D = Node3D.new(); root.add_child(w)
	var env: WorldEnvironment = WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.6, 0.62); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.8, 0.85, 0.9); env.environment.ambient_light_energy = 0.45; w.add_child(env)
	var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation_degrees = Vector3(-45, 35, 0); l.shadow_enabled = true; w.add_child(l); var cam: Camera3D = Camera3D.new(); w.add_child(cam); cam.fov = 46
	var s: PatientState = PatientState.create(GameDatabase.patient_case(StringName(o[1])), 7); s.fracture.callus = 1.0; s.fracture.dorsal = 0.0; s.edema = 0.0; s.pain = 0.1; s.wrist_mobility = 0.75; s.finger_mobility = 0.8; s.joint_mobility = 0.7; s.thumb_mobility = 0.7; s.log_event("verwijderd", "x")
	var a: PatientActor = PatientActor.new(); w.add_child(a); a.setup(s); a.look_target = cam; a.set_process(false); var dt: float = 1.0 / 30.0; var side: float = 1.0 if s.profile.side == "L" else -1.0
	cam.look_at_from_position(Vector3(side * 0.95, 1.25, 1.75), Vector3(0, 0.78 if not s.profile.leg else 0.62, 0.35)); a.moves.practice(); var seen: Dictionary = {}; var n: int = 0
	while a.moves.practising() and n < 3000:
		a._process(dt); n += 1; var k: String = String(a.moves._now); var ph: float = (a.moves._t - 0.35) / lerpf(6.2, 3.6, a.moves.mobility(a.moves._now))
		for q: Array in [[1.25, "a"], [1.75, "b"], [1.5, "c"]]:
			if k != "" and absf(ph - float(q[0])) < 0.02 and not seen.has(k + q[1]) and seen.size() < 12: seen[k + q[1]] = 1; await snap(o[0] + "/%02d_%s_%s_%s.png" % [seen.size(), o[1].left(4), k, q[1]])
	for i: int in 60: a._process(dt)
	a.rub()
	for i: int in 70: a._process(dt)
	await snap(o[0] + "/20_%s_wrijven.png" % o[1].left(4)); a.stand(); a.moves.wave(); cam.look_at_from_position(Vector3(side * 0.4, 1.4, 2.4), Vector3(0, 1.05, 0))
	for i: int in 28: a._process(dt)
	await snap(o[0] + "/21_%s_zwaaien.png" % o[1].left(4)); quit()
func snap(p: String) -> void:
	await process_frame; await process_frame; await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(p)
