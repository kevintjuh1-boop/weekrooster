extends SceneTree
## Meet de scripttijd per frame zonder te tekenen: godot --headless -s tests/perf.gd -- niveau=0
func _initialize() -> void:
	await process_frame
	var g: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate(); root.add_child(g)
	while not g.ready_done: await process_frame
	g.new_game(Session.Mode.TRAINING); await process_frame; g.seat_now(); await process_frame
	var T: Callable = func(n: String, f: Callable, k: int = 20) -> void:
		var t: int = Time.get_ticks_usec()
		for i: int in k: f.call()
		print("PERF %-28s %.2f ms" % [n, (Time.get_ticks_usec() - t) / 1000.0 / k])
	var s: PatientState = g.state(); var b: Workbench = g.bench
	T.call("actor._process", func() -> void: g.actor._process(0.016)); T.call("arts._process", func() -> void: g.doctor._process(0.016)); T.call("game._process", func() -> void: g._process(0.016)); T.call("goals", g._goals); T.call("ziekenhuis", func() -> void: g.hospital._process(0.016))
	g.open_bench(); await process_frame; b._mouse = Vector2(900, 500); T.call("raycast", func() -> void: b._hit(b._mouse)); T.call("raycast mis", func() -> void: b._hit(Vector2(5, 5))); T.call("bench._process", func() -> void: b._process(0.016)); T.call("hand._process", func() -> void: (b.hands["R"] as HandRig)._process(0.016)); T.call("samenvatting", func() -> void: s.cast.revision += 1; s.refresh_summary(), 5)
	Trajectories.apply_cast(s, "A"); T.call("sync_state", g.actor.sync_state, 3); T.call("bedekking", g.actor.update_cover, 5); T.call("laag 32 rijen", func() -> void: g.actor.cast_view.refresh_layer(2, 40, 72), 5); T.call("laag 32 rijen x 5 kol", func() -> void: g.actor.cast_view.refresh_layer(2, 40, 72, 10, 15), 5); T.call("alles", g.actor.cast_view.rebuild_all, 3)
	b.start_aid(&"mitella"); T.call("mitella stap", func() -> void: b.sling._physics_process(0.016)); T.call("hud._process", func() -> void: g.hud._process(0.016))
	var t0: int = Time.get_ticks_usec(); for i: int in 20: await process_frame
	print("PERF heel frame headless ", (Time.get_ticks_usec() - t0) / 20000.0, " ms"); quit()
