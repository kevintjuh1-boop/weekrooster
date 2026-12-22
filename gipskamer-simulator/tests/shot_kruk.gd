extends SceneTree
## Krukken van dichtbij: staan, lopen (vijf momenten) en tegen de stoel.  -- <uitvoermap> <casus> [cm]
func _initialize() -> void:
	var a_: PackedStringArray = OS.get_cmdline_user_args(); root.size = Vector2i(700, 900); await process_frame
	var w: WorldEnvironment = WorldEnvironment.new(); var e: Environment = Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.60, 0.62); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.80, 0.85); e.ambient_light_energy = 0.55; e.tonemap_mode = Environment.TONE_MAPPER_AGX; w.environment = e; root.add_child(w)
	var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 0.6, 0); l.shadow_enabled = true; l.light_energy = 1.3; root.add_child(l)
	var s: PatientState = PatientState.create(GameDatabase.patient_case(StringName(a_[1])), 3); s.aid = &"krukken"; s.crutch_cm = float(a_[2]) if a_.size() > 2 else 0.0
	var a: PatientActor = PatientActor.new(); root.add_child(a); a.setup(s); a.set_process(false); a.stand(); a.grip_goal = 1.0; a.update_crutches(); a.crutches.set_process(false); a.set_layers(0)
	var c: Camera3D = Camera3D.new(); root.add_child(c); c.current = true; c.fov = 30.0
	var run: Callable = func(n: int) -> void:
		for i: int in n: a.crutches._process(1.0 / 60.0); a._process(1.0 / 60.0)
	run.call(120)
	var view: Callable = func(n: String, from: Vector3, at: Vector3) -> void:
		c.look_at_from_position(a.global_transform * from, a.global_transform * at)
		for i: int in 3: await process_frame
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [a_[0], a_[1], n])
	var h: float = a.grip_height()
	await view.call("1voor", Vector3(0.9, 1.1, 3.2), Vector3(0, 0.85, 0)); await view.call("2zij", Vector3(3.3, 1.1, 0.4), Vector3(0, 0.85, 0))
	await view.call("3hand", Vector3(1.05, h + 0.25, 0.75), Vector3(0.27, h + 0.09, 0.05)); await view.call("4hand_r", Vector3(-0.3, h + 0.45, 1.0), Vector3(-0.27, h + 0.06, 0.05))
	a.walk([Vector3(0, 0, 4.0)] as Array[Vector3]); run.call(90)
	for i: int in 4: run.call(18); await view.call("5loop%d" % i, Vector3(2.9, 1.1, 1.2), Vector3(0, 0.85, 0))
	a._path.clear(); a.stand(); a.sit(); run.call(90); await view.call("6stoel", Vector3(-1.6, 1.3, 2.6), Vector3(-0.2, 0.7, 0)); quit()
