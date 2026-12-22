extends SceneTree
## Gipszaag los en in de hand tijdens het zagen.  -- <uitvoermap> [casus]
func _initialize() -> void:
	var g: PackedStringArray = OS.get_cmdline_user_args(); root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(900, 600); await process_frame
	var w: WorldEnvironment = WorldEnvironment.new(); var e: Environment = Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.60, 0.62); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.72, 0.76); e.ambient_light_energy = 0.7; e.tonemap_mode = Environment.TONE_MAPPER_AGX
	var sky: Sky = Sky.new(); sky.sky_material = ProceduralSkyMaterial.new(); e.sky = sky; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; w.environment = e; root.add_child(w)
	var l: DirectionalLight3D = DirectionalLight3D.new(); l.rotation = Vector3(-0.9, 0.6, 0); l.light_energy = 1.2; l.shadow_enabled = true; l.directional_shadow_max_distance = 3.0; root.add_child(l)
	var v: SawView = SawView.new(); root.add_child(v); v.position = Vector3(0, 5, 0); var c: Camera3D = Camera3D.new(); root.add_child(c); c.fov = 26.0; c.near = 0.01; c.current = true
	for k: int in 2 if g.size() < 3 else 0:
		c.look_at_from_position(v.position + [Vector3(0.42, 0.24, 0.50), Vector3(-0.09, 0.08, 0.24)][k], v.position + [Vector3(0.0, 0.17, -0.02), Vector3(0, 0.045, -0.01)][k]); v.running = k == 1
		for i: int in 6 if k == 1 else 3: await process_frame
		root.get_texture().get_image().save_png("%s/los%d.png" % [g[0], k])
	v.queue_free()
	var s: PatientState = PatientState.create(GameDatabase.patient_case(StringName(g[1] if g.size() > 1 else "ria_van_dijk")), 1001); s.fracture.reduce(0.95, 2.0); Trajectories.apply_cast(s, "A")
	var a: PatientActor = PatientActor.new(); root.add_child(a); a.setup(s); a.sit(); var b: Workbench = Workbench.new(); var fx: Sfx = Sfx.new(); root.add_child(fx); root.add_child(b); b.setup(a, Session.create(Session.Mode.TRAINING, 3), fx); b.open(); a.set_arm(PatientActor.ArmPose.RAISED, true)
	b.set_process(false); b.set_tool(Workbench.Tool.SAW); RenderingServer.render_loop_enabled = false
	for i: int in 30: b._process(1.0 / 60.0)
	var p: LimbProfile = s.profile; var hi: float = p.t_mcp - 0.05
	for i: int in 110:
		var q: Vector2 = b.cam.unproject_position(a.limb.global_transform * p.axis_point(lerpf(hi, hi - 0.14, i / 109.0)))
		if i == 20:
			var d: InputEventMouseButton = InputEventMouseButton.new(); d.button_index = MOUSE_BUTTON_LEFT; d.pressed = true; d.position = q; b._unhandled_input(d)
		else:
			var m: InputEventMouseMotion = InputEventMouseMotion.new(); m.position = q; b._unhandled_input(m)
		b._process(1.0 / 60.0); (b.hands["R"] as HandRig)._process(1.0 / 60.0); (b._tools["zaag"] as SawView)._process(1.0 / 60.0)
		if i in [18, 60, 109]:
			RenderingServer.render_loop_enabled = true
			for k: int in 2: await process_frame
			root.get_texture().get_image().save_png("%s/zagen%03d.png" % [g[0], i]); RenderingServer.render_loop_enabled = false
	quit()
