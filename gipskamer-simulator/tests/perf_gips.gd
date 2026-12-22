extends SceneTree
## Rekentijd per beeldje van kous tot gips (zonder tekenen): godot --headless -s tests/perf_gips.gd -- niveau=0
var g: Game
var b: Workbench
var ms: PackedFloat32Array
func at(t: float) -> Vector2: return b.cam.unproject_position(g.actor.limb.global_transform * g.state().profile.axis_point(t))
func mouse(p: Vector2, press: int = -1) -> void:
	var t: int = Time.get_ticks_usec()
	if press >= 0: var e: InputEventMouseButton = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = press == 1; e.position = p; b._unhandled_input(e)
	else: var m: InputEventMouseMotion = InputEventMouseMotion.new(); m.position = p; b._unhandled_input(m)
	ms.append((Time.get_ticks_usec() - t) / 1000.0)
func step() -> void:
	var t: int = Time.get_ticks_usec(); b._process(1.0 / 60.0); g.actor.cast_view._process(1.0 / 60.0); g.hud._process(1.0 / 60.0); ms.append((Time.get_ticks_usec() - t) / 1000.0); await process_frame
func report(n: String) -> void:
	var a: Array = Array(ms); a.sort(); var over: int = a.filter(func(x: float) -> bool: return x > 16.0).size(); print("PERF %-12s midden %.1f ms   95%% %.1f ms   ergst %.1f ms   haperingen %d van %d" % [n, a[a.size() / 2], a[int(a.size() * 0.95)], a[-1], over, a.size()]); ms.clear()
func _initialize() -> void:
	await process_frame; g = (load("res://scenes/main.tscn") as PackedScene).instantiate(); root.add_child(g)
	while not g.ready_done: await process_frame
	g.new_game(Session.Mode.TRAINING); await process_frame; g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 5); g.session.add_patient(&"henk_mulder", 5, 0.0, true); g.call_next(true); await process_frame; g.seat_now(); await process_frame
	var p: LimbProfile = g.state().profile; b = g.bench; g.open_bench(); b.set_process(false); g.hud.set_process(false); g.actor.cast_view.set_process(false); b.choose_plan(&"kunststof")
	for i: int in 30: await step()
	ms.clear(); mouse(at(p.t_mcp - 0.01)); await step(); mouse(at(p.t_mcp - 0.01), 1)
	for i: int in 50: mouse(at(lerpf(p.t_mcp, 0.03, i / 49.0))); await step()
	mouse(b._mouse, 0); await step(); report("kous")
	for st: String in ["watten", "gips"]:
		b.go_step(st); await step(); mouse(at(p.t_mcp - 0.02)); await step(); mouse(at(p.t_mcp - 0.02), 1)
		for i: int in 300: mouse(at(lerpf(p.t_mcp - 0.02, 0.05, minf(1.0, i / 200.0)))); await step()
		mouse(b._mouse, 0)
		for i: int in 60: await step()
		report(st)
	b.set_tool(Workbench.Tool.MOLD); await step(); mouse(at(p.t_fracture + 0.015)); await step(); mouse(at(p.t_fracture + 0.015), 1)
	for i: int in 60: await step()
	mouse(b._mouse, 0); report("aandrukken"); b.set_tool(Workbench.Tool.FOLD); await step(); mouse(at(0.15), 1); mouse(at(0.15), 0)
	for i: int in 90: await step()
	report("randen"); quit()
