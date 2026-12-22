extends SceneTree
## Bediening van de werkbank met een onrustige muis, plus geluid en instellingen. Headless, zonder ziekenhuis.
var bad: int = 0
func ok(c: bool, t: String) -> void:
	print("  ", "ok   " if c else "FOUT ", t)
	if not c: bad += 1
func _initialize() -> void:
	await process_frame; await _run(); print("bediening: ", "GESLAAGD" if bad == 0 else "%d FOUTEN" % bad); quit(1 if bad else 0)
var b: Workbench
func at(t: float, off: Vector2 = Vector2.ZERO) -> Vector2:
	return b.cam.unproject_position(b.actor.limb.global_transform * b.state.profile.axis_point(t)) + off
func mouse(p: Vector2, press: int = -1) -> void:
	if press >= 0:
		var e: InputEventMouseButton = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = press == 1; e.position = p; b._unhandled_input(e)
	else:
		var m: InputEventMouseMotion = InputEventMouseMotion.new(); m.position = p; b._unhandled_input(m)
func roll(t_a: float, t_b: float, sec: float, jitter: float, rng: RandomNumberGenerator, fps: float = 60.0) -> void:
	mouse(at(t_a)); b._process(1.0 / fps); mouse(at(t_a), 1); var n: int = int(sec * fps)
	for i: int in n:
		if b._stroke == null: mouse(b._mouse, 1)
		mouse(at(lerpf(t_a, t_b, clampf(float(i) / n * 1.15, 0.0, 1.0)), Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * jitter)); b._process(1.0 / fps)
	mouse(b._mouse, 0)
func _run() -> void:
	root.size = Vector2i(1280, 720); var rng: RandomNumberGenerator = RandomNumberGenerator.new(); rng.seed = 5
	for id: StringName in [&"ria_van_dijk", &"henk_mulder", &"els_vermeer", &"daan_visser", &"noor_bakker"]:
		var s: PatientState = PatientState.create(GameDatabase.patient_case(id), 1001); var a: PatientActor = PatientActor.new(); root.add_child(a); a.setup(s); a.sit(); a.set_process(false); var ses: Session = Session.create(Session.Mode.TRAINING, 3); var fx: Sfx = Sfx.new(); root.add_child(fx); b = Workbench.new(); root.add_child(b); b.setup(a, ses, fx); b.set_process(false); b.open(); a.set_arm(PatientActor.ArmPose.RAISED, true); await process_frame
		var p: LimbProfile = s.profile; b.choose_plan(&"kunststof"); a.set_arm(PatientActor.ArmPose.RAISED, true)
		for i: int in 40: b._process(1.0 / 60.0)
		if p.leg: a._leg_k = 1.0; a._solve_leg()
		ok(b.tool == Workbench.Tool.TRICOT, "%s: eerste stap is tricot" % id)
		mouse(at(p.t_mcp - 0.01)); b._process(0.016); mouse(at(p.t_mcp - 0.01), 1)
		for i: int in 30: mouse(at(lerpf(p.t_mcp, 0.03, i / 29.0), Vector2(0, rng.randf_range(-60, 60)))); b._process(1.0 / 60.0)
		mouse(b._mouse, 0); ok(TreatmentPlan.next_step(&"kunststof", s.cast) == "watten", "daarna watten")
		var lo: float = 0.055
		b.go_step("watten"); roll(p.t_mcp, lo, 30.0 if p.leg else 16.0, 45.0, rng); ok(TreatmentPlan.next_step(&"kunststof", s.cast) == "gips", "daarna gips")
		b.go_step("gips"); roll(p.t_mcp + 0.03, lo + 0.012, 34.0 if p.leg else 18.0, 45.0, rng); var m: PressureSimulation.Summary = s.refresh_summary()
		print("     polstering %.2f  gips %.2f mm  cv %.2f  distaal %.4f  spanning %.2f lagen %d" % [m.pad_mean, m.rigid_mean, m.rigid_cv, m.distal_limit, m.tension_mean, s.cast.state.layers.size()])
		var holes: int = 0; var span: int = 0
		for i: int in p.nt:
			if p.row_t(i) > lo + (0.05 if p.leg else 0.03) and p.row_t(i) < p.t_mcp - 0.016:
				for j: int in p.na:
					if not p.thumb_hole[i * p.na + j]: span += 1; holes += 1 if s.cast.rigid_at(i * p.na + j) < 0.3 else 0
		ok(holes == 0, "geen gaten bij trillende muis (%d van %d)" % [holes, span]); ok(m.rigid_cv < 0.45, "gelijkmatige dikte"); ok(m.distal_limit <= 0.002, "blijft achter de knokkels"); ok(absf(m.tension_mean - 0.33) < 0.12, "spanning zoals ingesteld")
		var before: int = s.cast.state.layers.size(); b.undo(); ok(s.cast.state.layers.size() < before or s.cast.rigid_mean() < m.rigid_mean, "ongedaan maken"); 
		b.queue_free(); a.queue_free(); fx.queue_free()
	# geluid: aan/uit per frame mag niet herstarten
	var f: Sfx = Sfx.new(); root.add_child(f); f.set_process(false); f.loop("zaag", true); var pl: AudioStreamPlayer = (f._loops["zaag"] as Sfx.Loop).player; var low: float = 1.0
	for i: int in 120:
		f.loop("zaag", i % 3 != 0); f._process(1.0 / 60.0)
		if i > 40: low = minf(low, f.loop_level("zaag"))
	ok((f._loops["zaag"] as Sfx.Loop).player == pl and low > 0.9, "zaaggeluid blijft doorlopen bij hapering (laagste niveau %.2f)" % low)
	for i: int in 60: f.loop("zaag", false); f._process(1.0 / 60.0)
	ok(f.loop_level("zaag") < 0.01, "geluid sterft uit na loslaten"); for i: int in 50: f.play("pakken")
	ok(f.get_children().size() <= Sfx.POOL * 2 + 1, "geen stapeling van spelers")
	var g: GameSettings = GameSettings.new(); g.file = "user://test_instellingen.cfg"; g.v["geluid/effecten"] = 0.3; g.v["beeld/niveau"] = 1; g.v["besturing/hulp"] = false; g.save_file(); var h: GameSettings = GameSettings.new(); h.file = g.file; h.load_file(); ok(h.v == g.v, "instellingen bewaard en geladen"); h.apply_audio()
	ok(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Effecten")) - linear_to_db(0.09)) < 0.1, "volume per groep"); DirAccess.remove_absolute(ProjectSettings.globalize_path(g.file))
	var gu: StartGuard = StartGuard.new(); gu.active = true; gu.file = "user://test_bezig.txt"; gu.begin(); ok(not gu.crashed(), "eerste start is normaal"); gu.mark("Testen"); var gu2: StartGuard = StartGuard.new(); gu2.active = true; gu2.file = gu.file; gu2.begin()
	ok(gu2.crashed() and gu2.last_step == "Testen", "vastlopen wordt bij de volgende start herkend"); gu2.done(); gu.begin(); ok(not gu.crashed(), "netjes afsluiten telt niet als vastlopen"); gu.done()
	var aq: AutoQuality = AutoQuality.new(); var got: String = ""
	for i: int in 900: got += aq.tick(1.0 / 60.0, 2, 1.0)
	ok(got == "", "vloeiend beeld blijft zoals het is")
	for i: int in 200: got += aq.tick(1.0 / 20.0, 2, 1.0)
	ok(got == "niveau", "traag beeld gaat een stap omlaag"); var many: int = 0
	for f2: String in ResourceLoader.list_directory("res://assets/models"):
		if f2.get_extension() in ["jpg", "png"] and "compress/mode=0" in FileAccess.get_file_as_string("res://assets/models/%s.import" % f2): many += 1
	ok(many == 0, "alle plaatjes van personen zijn gecomprimeerd (%d niet)" % many)
	for w: String in ["deur_open", "deur_dicht", "stap0", "stap5", "veeg_zacht0", "veeg_stroef4", "veeg_nat2", "zaag", "zaag_gips", "water", "schaar", "klittenband", "stof", "spalk", "knop", "klik", "pakken", "rontgen", "melding", "telefoon", "pijn0", "pijn1", "ruimte"]: ok(ResourceLoader.exists("res://assets/audio/%s.wav" % w), "geluid %s bestaat" % w)
	for sd: String in ["L", "R"]:
		var hr: HandRig = HandRig.new(); root.add_child(hr); hr.setup(sd); hr.visible = true; var fw: Vector3 = (hr.pose.rest_pos("finger3-1." + sd) - hr.pose.rest_pos("wrist." + sd)).normalized(); var t0: Vector3 = hr.pose.pos("finger3-3." + sd); hr.curl_goal = 0.45
		for i: int in 40: hr._process(0.05)
		ok((hr.pose.pos("finger3-3." + sd) - t0).dot(hr._palm_rest(fw)) > 0.02, "vingers buigen naar de handpalm (%s)" % sd)
