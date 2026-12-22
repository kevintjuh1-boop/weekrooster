extends SceneTree
## Drie manieren van lopen op krukken naast elkaar, zes momenten.  -- <uitvoermap>
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]; root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(960, 540); await process_frame
	var w: WorldEnvironment = WorldEnvironment.new(); var e: Environment = Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.60, 0.62); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.6; w.environment = e; root.add_child(w)
	var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 0.6, 0); l.light_energy = 1.1; root.add_child(l); var fl: MeshInstance3D = MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); (fl.mesh as PlaneMesh).size = Vector2(20, 20); root.add_child(fl)
	var as_: Array[PatientActor] = []
	for q: Array in [[&"els_vermeer", 3, false, 0.0], [&"daan_visser", 9, true, 1.5], [&"amir_rahimi", 9, false, 3.0]]:
		var s: PatientState = PatientState.create(GameDatabase.patient_case(q[0]), q[1]); s.aid = &"krukken"
		if q[2]: s.cast.state.sole = true; s.pain = 0.2
		if q[3] > 2.0: s.aid_hours = 300.0; s.pain = 0.05; s.anxiety = 0.05
		var a: PatientActor = PatientActor.new(); root.add_child(a); a.position.x = q[3]; a.setup(s); a.set_process(false); a.stand(); a.update_crutches(); a.crutches.set_process(false); as_.append(a)
		for i: int in 60: a.crutches._process(1.0 / 60.0); a._process(1.0 / 60.0)
		a.walk([a.position + Vector3(0, 0, 6)] as Array[Vector3]); print("MANIER ", q[0], " ", a.gait["soort"], " ", a.gait["omenom"])
		for i: int in 90: a.crutches._process(1.0 / 60.0); a._process(1.0 / 60.0)
	var c: Camera3D = Camera3D.new(); root.add_child(c); c.current = true; c.fov = 40.0
	for m: int in 6:
		for a: PatientActor in as_:
			for i: int in roundi(float(a.gait["stap"]) / float(a.gait["tempo"]) * 11.0): a.crutches._process(1.0 / 60.0); a._process(1.0 / 60.0)
			a.position.z = 0.0
		c.look_at_from_position(Vector3(4.6, 1.3, 3.8), Vector3(1.5, 0.8, 0))
		for i: int in 3: await process_frame
		root.get_texture().get_image().save_png("%s/%d.png" % [out, m])
	quit()
