extends SceneTree
## Speelt de echte game via muisinvoer en maakt schermbeelden.  -- <map> <deel>
var g: Game
var out: String

func _initialize() -> void:
	_run()

func frames(n: int) -> void:
	for i: int in n: await process_frame

func shot(n: String, wait: int = 4) -> void:
	await frames(wait); RenderingServer.render_loop_enabled = true; await process_frame; await process_frame; await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/g_%s.png" % [out, n]); print("MELD beeld ", n, " ", Time.get_ticks_msec() / 1000, " s"); RenderingServer.render_loop_enabled = false   # tussen beelden niet tekenen: sneller

func mouse(p: Vector2, press: int = -1) -> void:
	if press >= 0:
		var b: InputEventMouseButton = InputEventMouseButton.new(); b.button_index = MOUSE_BUTTON_LEFT; b.pressed = press == 1; b.position = p; g.bench._unhandled_input(b)
	else:
		var m: InputEventMouseMotion = InputEventMouseMotion.new(); m.position = p; m.relative = p - g.bench._mouse; g.bench._unhandled_input(m)

func at(t: float, side: float = 0.0) -> Vector2:   ## schermpunt op de arm, side -1..1 = dwars
	var b: Workbench = g.bench; var p: LimbProfile = g.state().profile; var c: Vector3 = g.actor.limb.global_transform * p.axis_point(t); var ax: Vector3 = b._axis(); var up: Vector3 = ax.cross((b.cam.global_position - c).normalized()).normalized(); return b.cam.unproject_position(c + up * side * 0.036)

## Wikkelt met op-en-neergaande muisbewegingen van t_a naar t_b.
func step() -> void:   ## spelstap zonder te tekenen
	g.bench._process(1.0 / 15.0)
	for h: String in g.bench.hands: (g.bench.hands[h] as HandRig)._process(1.0 / 15.0)
	if g.bench.sling != null: g.bench.sling._process(1.0 / 60.0)

func roll(mat: StringName, w: float, t_a: float, t_b: float, strokes: int, tension: float) -> void:
	g.bench.material = mat; g.bench.width = w; g.bench.tension = tension; g.bench.set_tool(Workbench.Tool.WRAP); await frames(3)
	mouse(at(t_a)); await frames(1); mouse(at(t_a), 1); var n: int = strokes * 9
	for i: int in n:
		if g.bench._stroke == null: mouse(at(lerpf(t_a, t_b, float(i) / n)), 1)
		mouse(at(lerpf(t_a, t_b, float(i) / n), sin(float(i) / 9.0 * PI * 2.0) * 1.35)); step()
	mouse(g.bench._mouse, 0); await frames(1)

func _run() -> void:
	await process_frame; var a: PackedStringArray = OS.get_cmdline_user_args(); out = a[0]; root.size = Vector2i(1920, 1080) if not a.has("klein") else Vector2i(960, 540); root.content_scale_size = Vector2i(1920, 1080); root.disable_3d = a.has("alleen_ui")
	var t0: int = Time.get_ticks_msec(); g = (load("res://scenes/main.tscn") as PackedScene).instantiate(); root.add_child(g); print("MELD geladen ", Time.get_ticks_msec() - t0); var worst: int = 0; var last: int = Time.get_ticks_msec()
	while not g.ready_done:
		await process_frame; var now: int = Time.get_ticks_msec()
		if now - last > 1500: print("MELD haper ", now - last, " ms bij: ", g.loading._text.text)
		worst = maxi(worst, now - last); last = now
		if a[1] == "start" and g.loading._bar.value > 0.3 and not FileAccess.file_exists(out + "/g_laden.png"): await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(out + "/g_laden.png"); last = Time.get_ticks_msec()
	await frames(2); print("MELD klaar na ", Time.get_ticks_msec() - t0, " ms, langste stilstand ", worst, " ms")
	call("part_" + a[1])

func begin(m: int = 2) -> void:
	RenderingServer.render_loop_enabled = false; g.new_game(m as Session.Mode); await frames(3); g.seat_now(); g.actor.arrived.emit() if false else null; await frames(6)

func part_wereld() -> void:
	await shot("menu", 6); g.new_game(Session.Mode.TRAINING); await frames(30); await shot("lopen"); g.seat_now(); g.player.position = Vector3(4.9, 0.05, -2.4); g.player.face(0.35, -0.22); await shot("kamer", 12)
	g.player.position = Vector3(6.5, 0.05, 0.0); g.player.face(PI * 0.5, 0.0); await shot("gang", 6); g.player.position = Vector3(6.8, 0.05, 2.2); g.player.face(PI * 0.75, -0.1); await shot("wacht", 6)
	g.player.position = Vector3(22.0, 0.05, -2.2); g.player.face(-0.9, -0.1); await shot("rontgen", 6); g.player.position = Vector3(16.0, 0.05, 2.0); g.player.face(PI * 1.25, -0.1); await shot("seh", 6); quit()

func part_gips() -> void:
	await begin(); var s: PatientState = g.state(); g.open_bench(); await frames(14); g.bench.exam = "Palpatie"; g.bench.set_tool(Workbench.Tool.EXAM); mouse(at(s.profile.t_fracture)); await frames(2); mouse(at(s.profile.t_fracture), 1); await shot("onderzoek"); mouse(g.bench._mouse, 0)
	s.fracture.reduce(0.9, s.hours); g.bench.set_tool(Workbench.Tool.TRICOT); await frames(24); var p: LimbProfile = s.profile
	mouse(at(p.t_mcp - 0.01)); await frames(1); mouse(at(p.t_mcp - 0.01), 1)
	for i: int in 14: mouse(at(lerpf(p.t_mcp - 0.01, 0.045, i / 13.0))); step()
	mouse(g.bench._mouse, 0); await shot("tricot")
	await roll(&"watten", 7.5, 0.09, p.t_mcp - 0.032, 8, 0.3); await shot("watten")
	quit()

func part_gips2() -> void:
	await begin(); var s: PatientState = g.state(); var p: LimbProfile = s.profile; s.fracture.reduce(0.9, s.hours); s.cast.pull_stockinette(&"tricot", 0.045, p.t_mcp - 0.004, s.hours); Trajectories.wind(s.cast, &"watten", 7.5, 0.09, p.t_mcp - 0.03, 0.5, 0.25, s.hours); g.actor.sync_state(); g.open_bench(); g.bench.set_tool(Workbench.Tool.WRAP); await frames(18)
	await roll(&"kunststof", 7.5, 0.10, p.t_mcp - 0.036, 9, 0.35)
	mouse(at(0.15, 0.2)); await frames(1); mouse(at(0.15, 0.2), 1)
	for i: int in 9: mouse(at(0.15 + i * 0.002, sin(i * 0.45) * 1.3)); step()
	await shot("wikkelen", 0); mouse(g.bench._mouse, 0); g.bench.set_tool(Workbench.Tool.MOLD); await frames(3); mouse(at(p.t_fracture + 0.015)); await frames(2); mouse(at(p.t_fracture + 0.015), 1); await shot("modelleren", 8); mouse(g.bench._mouse, 0)
	g.bench.set_tool(Workbench.Tool.FOLD); await frames(2); mouse(at(0.15), 1); mouse(at(0.15), 0); await shot("klaar", 4)
	var m: PressureSimulation.Summary = s.refresh_summary(); print("MELD gips: watten %.2f mm, hard %.2f mm, spanning %.2f, circulair %s, model %.2f, lengte %.2f" % [m.pad_mean, m.rigid_mean, m.tension_mean, m.circular, m.mold_index, m.length_score]); quit()

func part_zagen() -> void:
	await begin(); var s: PatientState = g.state(); s.fracture.reduce(0.9, s.hours); Trajectories.apply_cast(s, "A"); s.cast.fold_edges(0.0); g.actor.sync_state(); g.open_bench(); g.bench.set_tool(Workbench.Tool.SAW); await frames(18); mouse(at(0.05)); await frames(1); mouse(at(0.05), 1)
	for i: int in 52:
		mouse(at(lerpf(0.05, 0.27, i / 36.0)))
		step()
		if i == 24: await shot("zagen", 0)
	mouse(g.bench._mouse, 0); print("MELD gespleten: ", s.cast.is_split(), " ", s.cast.cut_progress()); g.bench.set_tool(Workbench.Tool.SPREAD); await frames(2); mouse(at(0.15), 1)
	for i: int in 8: mouse(at(0.15) + Vector2(i * 14, 0)); step()
	await shot("spreiden", 2); mouse(g.bench._mouse, 0); g.actor.set_heatmap(true); await shot("drukkaart", 3); quit()

func part_mitella() -> void:
	await begin(); var s: PatientState = g.state(); s.fracture.reduce(0.9, s.hours); Trajectories.apply_cast(s, "A"); s.cast.fold_edges(0.0); g.actor.sync_state(); g.open_bench(); g.bench.start_aid(&"mitella"); await frames(16); await shot("mitella1")
	for i: int in 2:
		var q: Vector2 = g.bench.cam.unproject_position(g.actor.skeleton.global_transform * g.bench.sling.corner[i]); var z: Vector2 = g.bench.cam.unproject_position(g.actor.skeleton.global_transform * g.bench.sling.neck_point(i)); mouse(q); mouse(q, 1)
		for k: int in 18: mouse(q.lerp(z, k / 17.0)); step()
		if i == 0: await shot("mitella2", 0)
		await frames(4); mouse(z, 0)
	print("MELD hulpmiddel: ", s.aid); await shot("mitella3", 14); quit()

func part_schermen() -> void:
	await begin(); var s: PatientState = g.state(); await g.take_image("PA"); await g.take_image("LAT"); g.open_view("pacs"); await shot("pacs", 6)
	s.fracture.reduce(0.9, s.hours); Trajectories.apply_cast(s, "A"); g.actor.sync_state(); g.open_view("praten"); await shot("praten", 6); g.open_view("arts"); await shot("arts"); g.open_view("voorraad"); await frames(2); g.session.book(0, 14.0 * 24.0, "gipswissel"); g.open_view("epd"); await shot("epd")
	g.session.book(0, 12.0 * 24.0, "functie") if false else null; g.finish_visit(); await create_timer(0.1).timeout
	while g.busy: await process_frame
	await shot("planning"); print("MELD na bezoek: scherm=", g.view_name, " open=", g.session.open_appointments().size()); g.call_next(); await frames(3)
	while g.busy: await process_frame
	g.seat_now(); await frames(3); print("MELD bezoek 2: ", g.session.visit.kind, " op ", Session.clock_text(g.session.now), " pijn ", snappedf(g.state().pain, 0.01)); g.save_game(); await frames(2); g.load_game(); await frames(4); print("MELD na laden: ", g.session.visit.kind, " ", g.state().case_def.patient_name)
	g.finish_visit()
	while g.busy: await process_frame
	await shot("nabespreking"); print("MELD einde: ", g.view_name); quit()

func part_nabespreking() -> void:
	await begin(); var s: PatientState = g.state(); Trajectories.apply_cast(s, "B"); TimeSimulation.advance(s, 48.0, false); g.actor.sync_state(); g.open_view("debrief", g.session.close_patient(0)); await shot("nabespreking", 5); quit()

func part_menus() -> void:
	await shot("menu", 3); g.open_view("instellingen"); await shot("beeld", 3); (g.view.find_children("*", "TabContainer", true, false)[0] as TabContainer).current_tab = 1; await shot("geluid", 3)
	await begin(); g.open_bench(); g.open_view("behandeling"); await shot("behandeling", 3); quit()

func part_hulp() -> void:   ## wikkelen met hulp en onrustige muis, via de keuze
	await begin(); var s: PatientState = g.state(); var p: LimbProfile = s.profile; s.cast.pull_stockinette(&"tricot", 0.035, p.t_mcp - 0.002, s.hours); Trajectories.wind(s.cast, &"watten", 7.5, 0.075, p.t_mcp - 0.036, 0.5, 0.25, s.hours); g.actor.sync_state(); g.open_bench(); g.bench.choose_plan(&"kunststof"); await frames(20)
	mouse(at(p.t_mcp)); step(); mouse(at(p.t_mcp), 1)
	for i: int in 95: mouse(at(lerpf(p.t_mcp, 0.05, i / 125.0)) + Vector2(sin(i * 2.1) * 25.0, cos(i * 1.7) * 30.0)); step()
	await shot("hulp1", 0)
	for i: int in 4: mouse(g.bench._mouse); step()
	await shot("hulp2", 0)
	for i: int in 4: mouse(g.bench._mouse); step()
	await shot("hulp3", 0); mouse(g.bench._mouse, 0); g.bench.go_step("randen"); await frames(2); g.hud.say("", 0.0); g.bench._fold(); g.bench._rebuild(); await shot("randen", 2); quit()

func part_letsel() -> void:   ## onbekend letsel: kneuzing, foto, conclusie, zwachtel, zes weken later nabespreking
	await begin(); var c: PatientCase = CaseGenerator.generate(GameDatabase.patient_case(g.state().case_def.id), 41, "kneuzing_licht"); var s: PatientState = PatientState.create(c, 41); s.generated = true; g.session.patients[0] = s; g._spawn_patient(); g.seat_now(); await frames(4)
	await g.take_image("PA"); await g.take_image("LAT"); g.open_view("pacs"); await shot("l_pacs", 6); g.open_view("arts"); await frames(2)
	for b: Node in g.view.find_children("*", "Button", true, false):
		if (b as Button).text == "Kneuzing": (b as Button).pressed.emit()
	await shot("l_arts"); g.open_view("epd"); await shot("l_epd"); g.finish_visit(); await create_timer(0.1).timeout
	while g.busy: await process_frame
	await shot("l_einde"); print("MELD einde ", g.view_name); quit()

func part_band() -> void:   ## blauwe draagband met de muis aanleggen
	await begin(); var s: PatientState = g.state(); s.fracture.reduce(0.9, s.hours); Trajectories.apply_cast(s, "A"); s.cast.fold_edges(0.0); g.actor.sync_state(); g.open_bench(); g.bench.start_aid(&"draagband"); await frames(16)
	for k: int in 20: g.actor._process(0.1); g.bench.sling._process(1.0 / 60.0)
	await frames(2); await shot("band1")
	for i: int in 2:
		var x: Transform3D = g.actor.skeleton.global_transform; var q: Vector2 = g.bench.cam.unproject_position(x * g.bench.sling.corner[i]); var z: Vector2 = g.bench.cam.unproject_position(x * g.bench.sling.target_point(i)); mouse(q); mouse(q, 1)
		for k: int in 18: mouse(q.lerp(z, k / 17.0)); step()
		if i == 0: await shot("band2", 0)
		await frames(3); mouse(z, 0)
		for k: int in 70: g.bench.sling._process(1.0 / 60.0)
	print("MELD hulpmiddel: ", s.aid); await shot("band3", 3); quit()

func part_start() -> void: await shot("start", 30); quit()

## Beenpatient in de echte omgeving: onderzoek, wikkelen, walker, krukken, röntgen.
func leg_begin(id: StringName) -> PatientState:
	RenderingServer.render_loop_enabled = false; g.new_game(Session.Mode.TRAINING); await frames(2); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 5); g.session.add_patient(id, 5, 0.0, true); g.call_next(true); await frames(3); g.seat_now(); await frames(20); return g.state()

func part_been() -> void:
	var s: PatientState = await leg_begin(&"els_vermeer"); g.player.position = Vector3(5.3, 0.05, -3.0); g.player.face(0.6, -0.25); await shot("been_kamer", 8); g.open_bench(); await frames(20); g.bench.exam = "Palpatie"; g.bench.set_tool(Workbench.Tool.EXAM); mouse(at(s.profile.t_fracture)); await frames(2); mouse(at(s.profile.t_fracture), 1); await shot("been_onderzoek"); mouse(g.bench._mouse, 0)
	g.bench.choose_plan(&"kunststof"); await frames(20); var p: LimbProfile = s.profile; s.cast.pull_stockinette(&"tricot", p.t0 + 0.012, p.t_mcp - 0.002, s.hours); Trajectories.wind(s.cast, &"watten", 10.0, p.t0 + 0.075, p.t_mcp - 0.04, 0.5, 0.25, s.hours); g.actor.sync_state(); g.bench.go_step("gips"); await frames(4)
	mouse(at(p.t_mcp)); step(); mouse(at(p.t_mcp), 1)
	for i: int in 150: mouse(at(lerpf(p.t_mcp, 0.12, i / 150.0))); step()
	await shot("been_wikkelen", 0); quit()

func part_been2() -> void:
	var s: PatientState = await leg_begin(&"daan_visser"); g.open_bench(); g.bench.go_step("walker"); await frames(20); g.bench._put_brace(); await shot("been_walker", 4); g.bench.start_aid(&"krukken"); await frames(40); await shot("been_krukken"); s.crutch_cm = 0.0; g.bench.give_crutches(); await frames(20); await shot("been_krukken2"); g.close_bench(); await frames(30); g.finish_visit(); await frames(50); await shot("been_weg"); quit()

func part_been3() -> void:
	var s: PatientState = await leg_begin(&"amir_rahimi"); await g.take_image("PA"); await g.take_image("LAT"); g.open_view("pacs"); await shot("been_pacs", 6); g.open_view("arts"); await shot("been_arts"); g.open_view("behandeling"); await shot("been_keuze"); Trajectories.apply_cast(s, "B"); s.aid = &"krukken"; TimeSimulation.advance(s, 48.0, false); g.open_view("debrief", g.session.close_patient(0)); await shot("been_na", 5); quit()

## Beeldreeks van kous tot gips, om beweging en handen te beoordelen.  X2="klein henk_mulder"
func part_film() -> void:
	RenderingServer.render_loop_enabled = false; g.new_game(Session.Mode.TRAINING); await frames(2); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 5); var leg: bool = OS.get_cmdline_user_args().has("been"); g.session.add_patient(&"els_vermeer" if leg else &"henk_mulder", 5, 0.0, true); g.call_next(true); await frames(3); g.seat_now(); await frames(10)
	var s: PatientState = g.state(); var p: LimbProfile = s.profile; g.open_bench(); g.bench.choose_plan(&"kunststof"); await frames(14); mouse(at(p.t_mcp - 0.01)); step(); mouse(at(p.t_mcp - 0.01), 1); var lo: float = 0.05
	for i: int in 24:
		mouse(at(lerpf(p.t_mcp, lo, i / 23.0))); step()
		if i in [6, 14]: await shot("kous%d" % i, 0)
	mouse(g.bench._mouse, 0); await shot("kous_af", 2)
	for st: String in ["watten", "gips"]:
		g.bench.go_step(st); await frames(3); mouse(at(p.t_mcp - 0.02)); step(); await shot(st + "_voor", 0); mouse(at(p.t_mcp - 0.02), 1)
		for i: int in 90:
			if g.bench._stroke == null: mouse(g.bench._mouse, 1)
			mouse(at(lerpf(p.t_mcp - 0.02, lo, minf(1.0, i / 60.0)))); step()
			if i in [16, 18, 20, 22, 24, 26]: await shot("%s%d" % [st, i], 0)
		mouse(g.bench._mouse, 0); await shot(st + "_af", 2)
	quit()

## Enkele grote beelden tijdens het gipsen. X2="… been" voor een beenpatient
func part_dichtbij() -> void:
	RenderingServer.render_loop_enabled = false; g.new_game(Session.Mode.TRAINING); await frames(2); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 5); var leg: bool = OS.get_cmdline_user_args().has("been"); var n: String = "been" if leg else "arm"; g.session.add_patient(&"els_vermeer" if leg else &"henk_mulder", 5, 0.0, true); g.call_next(true); await frames(3); g.seat_now(); await frames(10)
	var s: PatientState = g.state(); var p: LimbProfile = s.profile; g.hud.root.visible = false; g.open_bench(); g.bench.choose_plan(&"kunststof"); await frames(14); mouse(at(p.t_mcp - 0.01)); step(); mouse(at(p.t_mcp - 0.01), 1)
	for i: int in 20: mouse(at(lerpf(p.t_mcp, 0.05, i / 34.0))); step(); g.actor._process(1.0 / 15.0)
	g.actor.cast_view.flush(); await shot(n + "_kous", 0); mouse(g.bench._mouse, 0); s.cast.remove_all(); s.cast.pull_stockinette(&"tricot", 0.045 if not leg else p.t0 + 0.012, p.t_mcp - 0.002, s.hours); Trajectories.wind(s.cast, &"watten", 10.0 if leg else 7.5, 0.09, p.t_mcp - 0.03, 0.5, 0.25, s.hours); g.actor.sync_state(); g.bench.go_step("gips"); await frames(3)
	mouse(at(p.t_mcp - 0.02)); step(); mouse(at(p.t_mcp - 0.02), 1); var last: String = ""
	for i: int in 200:
		mouse(at(lerpf(p.t_mcp - 0.02, 0.05, minf(1.0, i / 60.0)))); step(); if i < 24: continue
		var b: Workbench = g.bench; var c: Vector3 = b._axis_world(b._stroke.t); var k: float = b._normal(b._stroke.theta, b._stroke.t).dot((b.cam.global_position - c).normalized()); var fase: String = "voor" if k > 0.75 else "achter" if k < -0.7 else "zij"
		if fase != last and not FileAccess.file_exists("%s/g_%s_%s.png" % [out, n, fase]): last = fase; await shot("%s_%s" % [n, fase], 0)
		if FileAccess.file_exists("%s/g_%s_voor.png" % [out, n]) and FileAccess.file_exists("%s/g_%s_achter.png" % [out, n]) and FileAccess.file_exists("%s/g_%s_zij.png" % [out, n]): break
	quit()

func part_wachtkamer() -> void:
	RenderingServer.render_loop_enabled = false; g.new_game(Session.Mode.CAREER); await frames(2); g._drop_actor(); g.session = Session.create(Session.Mode.CAREER, 41); g.session.fill_day(); g._clear_seats(); g._fill_seats(6); g.open_view("balie"); await shot("w_lijst", 0)
	g.close_view(); g.player.active = false; g.hud.root.visible = false; var c: Vector3 = Vector3.ZERO
	for i: int in g.seats: c += (g.seats[i]["who"] as Node3D).global_position / g.seats.size(); (g.seats[i]["who"] as Node3D).visible = true
	print("MELD zitplaatsen ", c, g.seats.size()); g.player.cam.current = true; g.player.cam.global_position = Vector3(4.6, 1.55, 3.6); g.player.cam.look_at(Vector3(1.9, 0.75, 6.0)); await shot("w_kamer", 2); quit()

func part_kind() -> void:
	RenderingServer.render_loop_enabled = false; g.new_game(Session.Mode.TRAINING); await frames(2); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 5); g.session.add_patient(&"noor_bakker", 6, 0.0, true, "kind_deuk"); g.call_next(true); await frames(3); g.seat_now(); await frames(10); g.hud.root.visible = false; g.player.active = false
	var p: Vector3 = g.actor.global_position; g.player.cam.current = true; g.player.cam.global_position = p + Vector3(0.7, 1.45, 2.0); g.player.cam.look_at(p + Vector3(-0.1, 0.8, 0.0)); await shot("k_stoel", 0)
	g.open_bench(); g.bench.choose_plan(&"zwachtel"); var s: PatientState = g.state(); Trajectories.wind(s.cast, &"watten", 7.5, 0.07, s.profile.t_mcp - 0.03, 0.5, 0.25, s.hours); g.actor.sync_state(); await frames(24); await shot("k_arm", 0); g.close_bench(); s.cast.remove_all(); g.actor.sync_state()
	await g.take_image("PA"); await g.take_image("LAT"); g.hud.root.visible = true; g.open_view("pacs"); await shot("k_foto", 2); quit()

## Richtpunt, gesprek met keuzes, aanwijzen en een vraag tijdens het werk.
func part_gesprek() -> void:
	await begin(); g.close_view(); g.player.global_position = g.actor.global_position + Vector3(0.5, 0.0, 2.3); g.player.face(0.25, -0.16); for i: int in 14: await physics_frame
	await shot("ge_stippen", 12); g.player.face(atan2(g.player.cam.global_position.x - g.actor.head_point().x, g.player.cam.global_position.z - g.actor.head_point().z), -0.22); for i: int in 14: await physics_frame
	await shot("ge_richt", 12); g._interact("praten", null); await frames(14); var t: Dictionary = g.topics().filter(func(x: Dictionary) -> bool: return x["id"] == "zorgen")[0]
	var bs: Array = g.view.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return (b as Button).text.ends_with(t["say"])); (bs[0] as Button).pressed.emit(); await shot("ge_keuze", 10)
	bs = g.view.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return (b as Button).text.begins_with("Laat aanwijzen")); (bs[0] as Button).pressed.emit(); await shot("ge_wijst", 22)
	g.close_view(); g.open_bench(); g.bench.choose_plan(&"kunststof"); await frames(10); g._remark_t = 0.0; mouse(at(0.15)); await shot("ge_vraag", 10); quit()

## Lopen met krukken en doek.
func part_lopen() -> void:
	for k: Array in [["els_vermeer", &"krukken"], ["henk_mulder", &"mitella"]]:
		RenderingServer.render_loop_enabled = false; g.new_game(Session.Mode.SANDBOX); await frames(3)
		for i: int in g.session.patients.size():
			if String(g.session.patients[i].case_def.id) == k[0]: g.session.current = i; g.session.visit = g.session.open_appointments().filter(func(a: Session.Appointment) -> bool: return a.patient == i)[0]
		g.state().aid = k[1]; g._spawn_patient(); g.close_view(); var a: PatientActor = g.actor
		if k[1] == &"mitella" and g.bench.sling == null: a.set_arm(PatientActor.ArmPose.SLING, true); g.bench.sling = SlingView.create(k[1]); g.bench.sling.attach(a, k[1], true)
		for i: int in 5:
			await frames(9); var c: Camera3D = g.player.cam; g.player.global_position = a.global_position + Vector3(2.1, 0, 1.2).rotated(Vector3.UP, a.rotation.y); c.look_at(a.global_position + Vector3(0, 0.85, 0)); await shot("lo_%s%d" % [k[1], i], 0)
	quit()

## Bovenarm-, duim- en bovenbeengips: kiezen, half gewikkeld, klaar, zittend en lopend.  X2="klein been"
func part_vormen() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args(); var leg: bool = a.has("been"); var s: PatientState = await leg_begin(&"daan_visser" if leg else &"henk_mulder" if a.has("henk") else &"ria_van_dijk"); g.open_bench(); await frames(10)
	g.bench.with_thumb = not leg; g.bench.set_shape(true); g.open_view("behandeling"); if not a.has("staat"): await shot("v0_keuze")
	g.close_view(); g.bench.choose_plan(&"kunststof"); await frames(12 if a.has("staat") else 30)
	if not a.has("staat"): await shot("v1_houding")
	var p: LimbProfile = s.profile; Trajectories.apply_cast(s, "A"); if not leg: s.cast.state.take_thumb()
	s.cast.fold_edges(s.hours); g.actor.sync_state()
	if not a.has("staat"): await frames(8); await shot("v2_klaar"); g.bench._dist = 0.40; g.bench._yaw -= 1.0; await frames(12); await shot("v4_dicht"); quit(); return
	if leg: s.aid = &"krukken"; g.actor.update_crutches()
	g.close_bench(); g.player.position = g.actor.global_position + Vector3(0.6, 0.05, 1.9).rotated(Vector3.UP, g.actor.rotation.y); g.player.face(g.actor.rotation.y + 0.3, -0.25); await frames(30); await shot("v5_zit")
	g.actor.transition(g.actor.stand); await frames(75); await shot("v6_staat"); quit()

## Gips met duim, echt aangelegd met de muis: kous, watten, gips, randen.  X2="lang" = tot boven de elleboog
func part_duim() -> void:
	await begin(); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 4); g.session.add_patient(&"sanne_de_wit", 7, 0.0); g.call_next(true); await frames(3)
	while g.busy: await process_frame
	g.seat_now(); await frames(6); var s: PatientState = g.state(); s.fracture.reduce(0.9, s.hours); var b: Workbench = g.bench; b.with_thumb = true; b.set_shape(OS.get_cmdline_user_args().has("lang")); b.choose_plan(&"kunststof"); g.open_bench(); await frames(10); var p: LimbProfile = s.profile; print("MELD stappen ", TreatmentPlan.steps(b.plan, true))
	b.set_tool(Workbench.Tool.TRICOT); await frames(6); mouse(at(p.t_mcp - 0.01)); await frames(1); mouse(at(p.t_mcp - 0.01), 1)
	for i: int in 34: mouse(at(lerpf(p.t_mcp - 0.01, p.t0 + 0.02, minf(1.0, i / 24.0)))); step()
	mouse(b._mouse, 0); await frames(3); await shot("d1_kous", 0); print("MELD kous duim ", s.cast.state.layers[-1].thumb, " volgende ", b.next_step())
	for m: StringName in [&"watten", &"kunststof"] as Array[StringName]:
		b.go_step("watten" if m == &"watten" else "gips"); await frames(3); var t: float = p.t_mcp - 0.045; mouse(at(t)); await frames(1); mouse(at(t), 1); var n: int = 0; var seen: bool = false
		while n < 900 and b.material == m and b.tool == Workbench.Tool.WRAP and b.covered < 0.97:
			var l: CastState.Layer = s.cast.state.layers[-1]; t = p.t_mcp - 0.045 if l.thumb < 1.0 else move_toward(t, p.t0 + 0.02, 0.0016); mouse(at(t)); step(); n += 1
			if b._stroke == null: mouse(at(t), 1)
			if n % 40 == 0: b.covered = b.coverage()
			if not seen and l.thumb > 0.6: seen = true; await shot("d2_%s_half" % m, 0)
		mouse(b._mouse, 0); print("MELD ", m, " duim ", s.cast.state.layers[-1].thumb, " dekking ", snappedf(b.coverage(), 0.01), " na ", n, " stappen, volgende ", b.next_step()); await shot("d3_%s" % m, 3)
	b._fold(); await create_timer(1.5).timeout; await shot("d4_klaar", 6); g.close_bench(); g.player.position = g.actor.position + Vector3(0.35, 0.05, 1.15); g.player.face(0.25, -0.45); await shot("d5_afstand", 6); quit()
