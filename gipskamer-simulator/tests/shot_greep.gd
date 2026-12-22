extends SceneTree
## Alleen de hand op de kruk, klein en snel.  -- <uitvoermap> <casus>
func _initialize() -> void:
	var a_: PackedStringArray = OS.get_cmdline_user_args(); root.size = Vector2i(560, 560); await process_frame
	var w: WorldEnvironment = WorldEnvironment.new(); var e: Environment = Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.60, 0.62); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.5; w.environment = e; root.add_child(w)
	var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 0.6, 0); root.add_child(l)
	var s: PatientState = PatientState.create(GameDatabase.patient_case(StringName(a_[1])), 3); s.aid = &"krukken"
	var a: PatientActor = PatientActor.new(); root.add_child(a); a.setup(s); a.set_process(false); a.stand(); a.grip_goal = 1.0; a.update_crutches(); a.crutches.set_process(false); a.set_layers(0)
	for i: int in 120: a.crutches._process(1.0 / 60.0); a._process(1.0 / 60.0)
	var c: Camera3D = Camera3D.new(); root.add_child(c); c.current = true; c.fov = 24.0; var h: Vector3 = a.global_transform * a.crutches.handle(0)
	for q: Array in [["voor", Vector3(0.15, 0.1, 1.0)], ["buiten", Vector3(1.0, 0.15, 0.2)], ["boven", Vector3(0.35, 0.9, 0.5)], ["binnen", Vector3(-0.5, -0.1, 0.9)]]:
		c.look_at_from_position(h + (q[1] as Vector3) * 0.9 + Vector3(0, 0.04, 0), h + Vector3(0, 0.04, 0))
		for i: int in 3: await process_frame
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [a_[0], a_[1], q[0]])
	quit()
