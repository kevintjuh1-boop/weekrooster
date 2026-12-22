extends SceneTree
## Zware val in het hele spel: binnenkomen, wisselen van ledemaat, gipsen, afronden, laden. Headless.
var bad: int = 0
func ok(c: bool, t: String) -> void:
	print("  ", "ok   " if c else "FOUT ", t)
	if not c: bad += 1
func idle(g: Game, sec: float = 20.0) -> void:
	var t: int = Time.get_ticks_msec()
	while g.busy and Time.get_ticks_msec() - t < sec * 1000.0: await process_frame
func _initialize() -> void:
	Engine.time_scale = 4.0; await process_frame; await _run(); print("val: ", "GESLAAGD" if bad == 0 else "%d FOUTEN" % bad); quit(1 if bad else 0)
func _run() -> void:
	var g: Game = Game.new(); root.add_child(g)
	while not g.ready_done: await process_frame
	g.new_game(Session.Mode.TRAINING, true); await idle(g); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 4); g.session.add_fall(&"sanne_de_wit", 31, 0.0, PackedStringArray(["arm_R", "been_L", "arm_L", "been_R"])); g.call_next(true); await idle(g)
	ok(g.actor != null and g.actor.sitting and g.actor.mates.size() == 3, "patiënt zit, drie andere ledematen zichtbaar"); ok(g.hotspots().size() == 0 or g.hotspots().size() == 5, "aanwijspunten")
	g._place_lids(); ok(g._lids[0].global_position.distance_to(g.actor.global_position) < 1.5, "ledematen aanklikbaar")
	for i: int in [1, 2, 3, 0]:
		g._interact("lid_%d" % g._others.find(i), null); await process_frame; ok(g.session.current == i and g.in_bench and g.bench.state == g.session.patients[i], "wissel naar %s" % g.state().limb_key); ok(g.hud._limbs != null, "keuzebalk")
		for t: int in Workbench.Tool.values(): g.bench.set_tool(t); g.hud.options(); await process_frame
		g.bench.choose_plan(&"kunststof"); Trajectories.apply_cast(g.state(), "A"); g.actor.sync_state(); await process_frame
	g.bench.start_aid(&"krukken"); ok(g.state().aid != &"krukken" or not g.state().profile.leg, "arm krijgt geen krukken"); g.switch_limb(1); g.bench.start_aid(&"krukken"); ok(g.state().aid == &"", "geen krukken met twee gewonde benen"); g.bench.start_aid(&"rolstoel"); g.switch_limb(3); ok(g.state().aid == &"rolstoel", "rolstoel geldt voor beide benen")
	for v: String in ["epd", "arts", "behandeling", "praten", "pacs"]: g.open_view(v); await process_frame; ok(g.view != null, "scherm " + v)
	g.switch_limb(2); await process_frame; ok(g.view_name == "pacs" and g.session.current == 2, "wisselen in het fotoscherm")
	for q: String in ["PA", "LAT"]: g.radiology.acquire(g.state(), q, 0.0)
	g.close_view(); g.close_bench(); g.save_game(true); g.load_game(); await idle(g); for i: int in 20: await process_frame
	ok(g.actor != null and g.session.current == 2 and g.actor.mates.size() == 3 and not g.state().cast.state.is_empty(), "laden midden in het bezoek")
	g.finish_visit(); await idle(g, 40.0); ok(g.actor == null and g.view_name in ["debrief", "balie"], "afgerond: %s" % g.view_name)
	for r: int in 4:
		if g.session.next_appointment() == null or g.view_name == "debrief": break
		g.call_next(true); await idle(g)
		for p: PatientState in g.session.patients: p.cast.remove_all(); p.finish_cast()
		g.finish_visit(); await idle(g, 40.0)
	print("  eindscherm ", g.view_name); g.open_view("debrief", g.session.close_patient(0)); await process_frame; ok(g.view != null, "nabespreking met tabbladen"); g.close_view()
