extends SceneTree
## Duurtest: speelt snel achter elkaar en kapt handelingen midden in het werk af, met echte achtergrondtaken.
## godot --headless -s tests/duurtest.gd -- niveau=0 achtergrond [zaad=1] [duur=45]
var g: Game
var b: Workbench
var r: RandomNumberGenerator = RandomNumberGenerator.new()
var last: int = 0
var worst: int = 0
var where: String = ""
var doing: String = "laden"
var rounds: int = 0
func _arg(n: String, d: int) -> int:
	for a: String in OS.get_cmdline_user_args(): if a.begins_with(n + "="): return int(a.get_slice("=", 1))
	return d
func _tick() -> void:
	var n: int = Time.get_ticks_msec()
	if n - last > worst and doing != "laden": worst = n - last; where = doing
	last = n
func mouse(p: Vector2, press: int = -1) -> void:
	if press >= 0: var e: InputEventMouseButton = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = press == 1; e.position = p; b._unhandled_input(e)
	else: var m: InputEventMouseMotion = InputEventMouseMotion.new(); m.position = p; b._unhandled_input(m)
func frames(n: int) -> void:
	for i: int in n: await process_frame
func _initialize() -> void:
	r.seed = _arg("zaad", 1); process_frame.connect(_tick); last = Time.get_ticks_msec()
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate(); root.add_child(g)
	while not g.ready_done: await process_frame
	b = g.bench; var stop: int = Time.get_ticks_msec() + _arg("duur", 45) * 1000
	while Time.get_ticks_msec() < stop:
		var m: int = r.randi_range(0, 3); doing = "nieuw spel %d" % m; g.new_game(m, m == Session.Mode.TRAINING and r.randf() < 0.7); await frames(r.randi_range(1, 4))
		if m == Session.Mode.CAREER: doing = "binnenroepen"; var w: Array[Session.Appointment] = g.session.waiting(); g.call_next(false, w[r.randi_range(0, w.size() - 1)]); await frames(2)
		var t: int = 0
		while g.actor == null and t < 600: await process_frame; t += 1
		if g.actor == null: print("DUUR FOUT geen patient, bezig=", g.busy, " spel=", m); quit(1); return
		g.seat_now(); await frames(1); doing = "werkplek %s" % g.state().case_def.id; g.open_bench(); await frames(2)
		var plan: StringName = [&"kunststof", &"kalkgips", &"softcast", &"spalk", &"zwachtel", &"brace"][r.randi_range(0, 5)]; b.with_thumb = r.randf() < 0.5; b.set_shape(r.randf() < 0.5); b.choose_plan(plan); await frames(2)
		for k: int in r.randi_range(1, 7):
			var tool: int = r.randi_range(0, Workbench.Tool.size() - 1); doing = "%s: gereedschap %s" % [plan, Workbench.Tool.keys()[tool]]
			if k < 4: b.go_step(["tricot", "watten", "gips", "gips"][k])
			else: b.set_tool(tool)
			await frames(1)
			var p: LimbProfile = g.state().profile; var at: Callable = func(q: float) -> Vector2: return b.cam.unproject_position(g.actor.limb.global_transform * p.axis_point(q))
			mouse(at.call(p.t_mcp - 0.02)); mouse(at.call(p.t_mcp - 0.02), 1)
			for i: int in r.randi_range(5, 45): mouse(at.call(lerpf(p.t_mcp - 0.02, p.t0 + 0.03, r.randf())) + Vector2(r.randf_range(-30, 30), r.randf_range(-30, 30))); await process_frame
			mouse(b._mouse, 0)
			if r.randf() < 0.3: b.undo()
			var ls: Array[int] = g.session.limbs(g.session.current)
			if ls.size() > 1 and r.randf() < 0.3: doing = "ander ledemaat"; g.switch_limb(ls[r.randi_range(0, ls.size() - 1)]); await frames(2)
		if r.randf() < 0.5:   # netjes afronden, anders midden in het werk weg
			doing = "afronden"; g.close_bench(); g.finish_visit(); t = 0
			while g.busy and t < 900: await process_frame; t += 1
			if g.busy: print("DUUR FOUT afronden blijft hangen"); quit(1); return
		rounds += 1
	print("DUUR ok: %d ronden, langste stilstand %d ms bij %s" % [rounds, worst, where]); quit()
