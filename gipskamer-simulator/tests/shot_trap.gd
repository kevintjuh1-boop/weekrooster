extends SceneTree
## Traplopen met krukken, momenten omhoog en omlaag.  -- <uitvoermap> <casus>
func _initialize() -> void:
	var a_: PackedStringArray = OS.get_cmdline_user_args(); root.size = Vector2i(700, 900); await process_frame
	var w: WorldEnvironment = WorldEnvironment.new(); var e: Environment = Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.60, 0.62); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.80, 0.85); e.ambient_light_energy = 0.55; e.tonemap_mode = Environment.TONE_MAPPER_AGX; w.environment = e; root.add_child(w)
	var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 0.6, 0); l.shadow_enabled = true; l.light_energy = 1.3; root.add_child(l)
	var s: PatientState = PatientState.create(GameDatabase.patient_case(StringName(a_[1])), 3); s.aid = &"krukken"; s.crutch_cm = float(a_[2]) if a_.size() > 2 else 0.0
	var a: PatientActor = PatientActor.new(); root.add_child(a); a.setup(s); a.set_process(false); a.stand(); a.grip_goal = 1.0; a.update_crutches(); a.crutches.set_process(false); a.set_layers(0)
	var c: Camera3D = Camera3D.new(); root.add_child(c); c.current = true; c.fov = 40.0
	var t: StairPractice = StairPractice.new(); root.add_child(t); t.begin(a)
	var run: Callable = func(n: int) -> void:
		for i: int in n: a.crutches._process(1.0 / 60.0); a._process(1.0 / 60.0)
	run.call(60); var k: Array[int] = [0]
	var view: Callable = func(from: Vector3) -> void:
		var at: Vector3 = a.global_position + Vector3(0, 0.95, 0); c.look_at_from_position(at + from, at)
		for i: int in 3: await process_frame
		root.get_texture().get_image().save_png("%s/%s_%02d.png" % [a_[0], a_[1], k[0]])
	var side: Vector3 = Vector3(2.6, 0.5, -1.6)
	await view.call(side); k[0] += 1
	for step: int in 12:
		t.choose(t.next()); run.call(42)
		if step in [0, 1, 2, 6, 7, 8]: await view.call(side if step != 2 else Vector3(-2.6, 0.6, 1.8)); k[0] += 1
		run.call(60)
		if step == 5: run.call(20); await view.call(side); k[0] += 1; run.call(100)
	print("TRAP klaar=", t.over, " fouten=", t.mistakes); quit()
