extends "res://tests/play.gd"
## Scharnierbrace in het echte spel: omdoen, pennen met de muis verslepen, bewegen tussen de aanslagen, opslaan en gevolgen.
## godot --headless -s tests/test_rom.gd -- <map> <knie|enkel|elleboog|kern> niveau=0 vlug     (met xvfb en 'beeld' erbij: ook plaatjes)
var bad: int = 0
func ok(c: bool, t: String) -> void:
	print("  ok   " if c else "  FOUT: ", t)
	if not c: bad += 1
func done() -> void: print("rom: ", "GESLAAGD" if bad == 0 else "%d FOUTEN" % bad); quit(bad)
func part_knie() -> void: await _do(&"daan_visser", &"rom_knie", "knieschijf_stabiel", Vector2(0, 30))
func part_enkel() -> void: await _do(&"daan_visser", &"rom_enkel", "breuk_stabiel", Vector2(-7.5, 15))
func part_elleboog() -> void: await _do(&"ria_van_dijk", &"rom_elleboog", "elleboog_stabiel", Vector2(60, 90))
func pic(n: String) -> void:
	if OS.get_cmdline_user_args().has("beeld"): await shot(n, 2)
func _do(id: StringName, k: StringName, injury: String, want: Vector2) -> void:
	RenderingServer.render_loop_enabled = false; g.new_game(Session.Mode.TRAINING); await frames(3); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 4); g.session.add_patient(id, 7, 0.0); g.session.patients[0] = PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(id), 7, injury), 7); g.session.start_visit(g.session.next_appointment()); g._spawn_patient(); g.seat_now(); await frames(8)
	g.open_bench(); var b: Workbench = g.bench; await frames(4); b.choose_plan(k); await frames(2); ok(b.next_step() == "rom", "de stap heet brace omdoen"); var q: Vector2 = at(b.state.profile.t_wrist); mouse(q); mouse(q, 1); mouse(q, 0); await frames(2)
	ok(b.rom_kind() == k and b.rom_view() != null, "brace zit om (%s)" % k); ok(b.next_step() == "", "stap is klaar"); ok(b.state.cast.state.rom == RomBrace.full(k), "scharnier begint open")
	if b.rom_view() == null: done(); return
	for n: MeshInstance3D in g.actor.cast_view.nodes: ok(not n.visible, "rekenlaag is onzichtbaar")
	for i: int in 60: b._process(1.0 / 20.0); g.actor._process(1.0 / 20.0)
	await pic("%s_open" % k); var v: RomBraceView = b.rom_view()
	for i: int in [1, 0] as Array[int]:
		var a: Vector2 = b.cam.unproject_position(v.pins[i].global_position); var z: Vector2 = b.cam.unproject_position(g.actor.limb.global_transform * (v.face + v._ray(want[i]) * 0.022)); ok(Rect2(420, 60, 1060, 860).has_point(a), "pen %d is in beeld en vrij van de knoppen %s" % [i, a]); mouse(a); mouse(a, 1)
		var c: Vector2 = b.cam.unproject_position(g.actor.limb.global_transform * v.face); var r0: Vector2 = a - c; var r1: Vector2 = z - c
		for n: int in 13: mouse(c + r0.lerp(r1, n / 12.0).normalized() * lerpf(r0.length(), r1.length(), n / 12.0)); b._process(0.03)
		mouse(z, 0)
	ok(b.state.cast.state.rom.is_equal_approx(want), "pennen staan op %s (gevraagd %s)" % [b.state.cast.state.rom, want]); for i: int in 40: b._process(0.05); g.actor._process(0.05)
	await pic("%s_ingesteld" % k); b.nudge_rom(true, 1.0); b.nudge_rom(true, -1.0); ok(b.state.cast.state.rom.is_equal_approx(want), "knoppen − en + gaan een stap heen en terug")
	b.play_rom(); var lo: float = 999.0; var hi: float = -999.0; var bone: Array[float] = []
	for i: int in 160: g.actor._process(0.05); lo = minf(lo, g.actor.rom_deg); hi = maxf(hi, g.actor.rom_deg); bone.append(_joint(k))
	ok(lo > want.x - 0.6 and hi < want.y + 0.6 and hi - lo > (want.y - want.x) * 0.9, "beweegt van %.0f tot %.0f graden" % [lo, hi]); ok(absf((bone.max() - bone.min()) - (want.y - want.x)) < 4.0, "het bot zelf maakt diezelfde uitslag (%.1f)" % (bone.max() - bone.min()))
	var s2: PatientState = PatientState.from_dict(b.state.to_dict()); ok(s2.cast.state.rom.is_equal_approx(want) and RomBrace.kind_of(s2.cast.state) == k and s2.profile.long == b.state.profile.long, "opslaan en laden")
	b.set_rom(false, 999.0); ok(b.state.cast.state.rom.x == want.y, "op slot: grenzen kunnen elkaar niet passeren"); b.undo() if false else null; b._remove(); ok(b.rom_kind() == &"" and g.actor._walker == null, "brace gaat er weer af"); done()
func _joint(k: StringName) -> float:
	var p: PoseSolver = g.actor.pose; var s: String = g.state().profile.side; var n: Array = {&"rom_knie": ["upperleg01.", "lowerleg01.", "foot."], &"rom_enkel": ["lowerleg01.", "foot.", "toe2-1."], &"rom_elleboog": ["upperarm01.", "lowerarm01.", "wrist."]}[k]
	return rad_to_deg((p.pos(n[1] + s) - p.pos(n[0] + s)).angle_to(p.pos(n[2] + s) - p.pos(n[1] + s)))
## Rekenkern: zelfde patient, verschillende standen, zes weken later.
func part_kern() -> void:
	for x: Array in [[&"daan_visser", &"rom_knie", "knieschijf_stabiel"], [&"ria_van_dijk", &"rom_elleboog", "elleboog_stabiel"], [&"daan_visser", &"rom_enkel", "breuk_stabiel"]]:
		var res: Array[PatientState] = []
		for mode: int in 3:   # volgens afspraak, helemaal open, op slot
			var s: PatientState = PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(x[0]), 7, x[2]), 7); s.set_long(RomBrace.KINDS[x[1]]["lang"]); RomBrace.put(s, x[1]); s.finish_cast(); s.log_event("verband", "", {"keuze": String(x[1])})
			for w: int in 6:
				var a: Vector2 = RomBrace.advice(x[1], s.day()); s.cast.state.rom = a if mode == 0 else RomBrace.full(x[1]) if mode == 1 else Vector2(a.x, a.x); TimeSimulation.advance(s, 24.0 * 7.0, false)
			res.append(s)
		var m: Callable = func(s: PatientState) -> float: return s.wrist_mobility if x[1] == &"rom_enkel" else s.joint_mobility
		var j: Array = res.map(func(s: PatientState) -> float: return InjuryLibrary.judge(s)["score"]); print("KERN ", x[1], " beweging ", res.map(m), " genezing ", res.map(func(s: PatientState) -> float: return s.fracture.callus), " score ", j)
		ok(m.call(res[0]) > m.call(res[2]) + 0.05, "%s: op slot wordt stijver dan stap voor stap" % x[1]); ok(j[0] > 0.8 and j[1] < 0.6, "%s: volgens afspraak scoort beter dan meteen open" % x[1])
	done()
