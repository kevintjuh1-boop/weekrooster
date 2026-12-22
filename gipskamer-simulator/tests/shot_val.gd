extends SceneTree
## Zware val: per persoon vier ledematen, met en zonder gips.  -- <uitvoermap> <casus>
func _initialize() -> void:
	var g: PackedStringArray = OS.get_cmdline_user_args(); root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(800, 900); await process_frame
	var w: WorldEnvironment = WorldEnvironment.new(); var e: Environment = Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.60, 0.62); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.72, 0.76); e.ambient_light_energy = 0.7; e.tonemap_mode = Environment.TONE_MAPPER_AGX; w.environment = e; root.add_child(w)
	var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 0.6, 0); l.light_energy = 1.1; root.add_child(l)
	var c: Camera3D = Camera3D.new(); root.add_child(c); c.current = true; c.fov = 40.0
	var x: Session = Session.create(Session.Mode.TRAINING, 1); x.add_fall(StringName(g[1]), 77, 0.0, HeavyFall.LIMBS); x.start_visit(x.next_appointment())
	for k: int in 3:
		if k == 1:
			for p: PatientState in x.patients: p.fracture.reduce(0.95, p.hours); Trajectories.apply_cast(p, "A")
		if k == 2: x.switch_limb(3)
		var a: PatientActor = PatientActor.new(); root.add_child(a); a.setup(x.patients[x.current]); var o: Array[PatientState] = []
		for i: int in 4:
			if i != x.current: o.append(x.patients[i])
		a.set_mates(o); a.set_process(false); a.sit(); a.set_arm(PatientActor.ArmPose.REST_TABLE, true)
		for i: int in 90: a._process(1.0 / 60.0)
		for v: int in 2:
			c.look_at_from_position(Vector3([0.9, -1.0][v], 1.35, 1.9), Vector3(0, 0.62, 0.15))
			for i: int in 3: await process_frame
			root.get_texture().get_image().save_png("%s/%s_%d%d.png" % [g[0], g[1], k, v])
		a.queue_free(); await process_frame
	quit()
