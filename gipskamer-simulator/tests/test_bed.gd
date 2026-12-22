extends "res://tests/test_val.gd"
## Beenpatiënt: loopt binnen, gaat op het bed liggen, staat op voor de krukken, gaat weer liggen en vertrekt. Headless.
func _run() -> void:
	var g: Game = Game.new(); root.add_child(g)
	while not g.ready_done: await process_frame
	for id: StringName in [&"daan_visser", &"ria_van_dijk"] as Array[StringName]:
		var leg: bool = id == &"daan_visser"; g.new_game(Session.Mode.TRAINING, true); await idle(g); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 4); g.session.add_patient(id, 7, 0.0); g.call_next(true); await idle(g)
		var bed: Vector3 = g.hospital.marker("mk_bed"); var t: int = Time.get_ticks_msec(); var a: PatientActor = g.actor
		while Time.get_ticks_msec() - t < 25000 and not (a.sitting and a.lying == leg and a._trans >= 1.0 and a.position.distance_to(g._spot()) < 0.01): await process_frame
		ok(g._bed == leg and a.lying == leg and a.position.distance_to(bed if leg else g.hospital.marker("mk_patient")) < 0.02, "%s %s na %.1f s" % [id, "ligt" if leg else "zit", (Time.get_ticks_msec() - t) * 0.004])
		await wait(2.0); ok(g.hotspots().size() == 2 or g.hotspots().is_empty(), "aanwijspunten")
		if leg:
			var k: Vector3 = a.pose.pos("lowerleg01." + a.state.profile.side); var f: Vector3 = a.pose.pos("foot." + a.state.profile.side); ok(k.y > 0.86 and f.y > 0.86, "been vrij boven het bed (knie %.2f, enkel %.2f)" % [k.y, f.y]); ok(a.head_point().y > 1.25 and a.head_point().z < bed.z - 0.2, "hoofd bij de leuning (%.2f)" % a.head_point().y)
			g.open_bench(); await wait(1.0); Trajectories.apply_cast(g.state(), "A"); a.sync_state(); g.bench.start_aid(&"krukken"); await wait(2.5); ok(not a.sitting and a.position.x > bed.x + 0.7, "staat naast het bed voor de krukken"); g.bench.set_tool(Workbench.Tool.EXAM); await wait(3.0); ok(a.sitting and a.lying and a.position.distance_to(bed) < 0.02, "ligt weer"); g.close_bench()
		g.finish_visit(); await idle(g, 40.0); ok(g.actor == null, "vertrokken")
func wait(sec: float) -> void: await create_timer(sec).timeout
