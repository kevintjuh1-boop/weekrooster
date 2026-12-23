extends "res://tests/play.gd"
## Traplopen oefenen in het echte spel, met een fout erbij.   -- <map> trap niveau=0 vlug [beeld]
var bad: int = 0
func ok(c: bool, t: String) -> void:
	print("  ok   " if c else "  FOUT: ", t)
	if not c: bad += 1
func part_trap() -> void:
	RenderingServer.render_loop_enabled = false; g.new_game(Session.Mode.TRAINING); await frames(3); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 4); g.session.add_patient(&"daan_visser", 7, 0.0); g.session.patients[0] = PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(&"daan_visser"), 7, "breuk_stabiel"), 7); g.session.start_visit(g.session.next_appointment()); g._spawn_patient(); g.seat_now(); await frames(8)
	g.open_bench(); var b: Workbench = g.bench; await frames(4); b.start_aid(&"krukken"); ok(g.actor.crutches != null, "krukken gepakt"); b.state.crutch_cm = 9.0; g.stairs_begin(); ok(g.stair_set == null, "met verkeerde krukhoogte niet op de trap"); b.state.crutch_cm = 0.0; b.give_crutches()
	for i: int in 30: g.actor._process(0.05)
	g.stairs_begin(); while g.busy: await frames(2)
	ok(g.stair_set != null and g.actor.stairs != null, "staat bij de oefentrap"); await frames(20)
	for i: int in 30: b._process(0.05)
	if OS.get_cmdline_user_args().has("beeld"): await shot("trap_begin", 2)
	var trust: float = b.state.trust; var y0: float = g.actor.position.y; g.stair_set.choose("zeer"); _go(1.6); ok(g.stair_set.mistakes == 1 and is_equal_approx(g.actor.position.y, y0) and b.state.trust < trust, "verkeerd been: komt niet omhoog en doet pijn")
	for i: int in 6: g.stair_set.choose(g.stair_set.next()); _go(1.6)
	ok(absf(g.actor.position.y - 0.48) < 0.01, "boven na drie treden (%.2f)" % g.actor.position.y); _go(2.0); ok(g.stair_set.down and g.stair_set.next() == "zeer", "omgedraaid; omlaag begint het zere been")
	if OS.get_cmdline_user_args().has("beeld"): await shot("trap_boven", 2)
	for i: int in 6:
		g.stair_set.choose(g.stair_set.next()); var last: Vector3 = g.actor.position; var jump: float = 0.0
		for k: int in 90: g.actor._process(1.0 / 60.0); jump = maxf(jump, g.actor.position.distance_to(last)); last = g.actor.position
		ok(jump < 0.02, "vloeiend omlaag (grootste sprong %.1f mm)" % (jump * 1000.0))
	ok(g.stair_set.over and absf(g.actor.position.y) < 0.01 and b.state.stairs == 1.0, "weer beneden, geoefend"); ok(b.state.timeline.any(func(e: Dictionary) -> bool: return e["kind"] == "traplopen"), "staat in het dossier")
	g.stairs_end(); while g.busy: await frames(2)
	ok(g.stair_set == null and g.actor.stairs == null and g.actor.position.y < 0.01, "terug in de gipskamer"); g.stairs_begin(); while g.busy: await frames(2)
	g.close_bench(); ok(g.stair_set == null, "wegklikken ruimt de trap op"); print("trap: ", "GESLAAGD" if bad == 0 else "%d FOUTEN" % bad); quit(bad)
func _go(t: float) -> void:
	for i: int in int(t * 60.0): g.actor._process(1.0 / 60.0)
