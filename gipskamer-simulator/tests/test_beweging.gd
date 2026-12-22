extends SceneTree
## Oefenen na het gips: uitslag volgt de stijfheid, geen schokken, en de patient komt terug in de rusthouding.
var bad: int = 0
func ok(c: bool, t: String) -> void:
	if not c: bad += 1
	print(("ok   " if c else "FOUT ") + t)
func _initialize() -> void:
	await process_frame
	for c: Array in [[&"ria_van_dijk", &"pols"], [&"daan_visser", &"enkel"]]:
		var got: Array[float] = []
		for mob: float in [0.35, 0.95]:
			var s: PatientState = PatientState.create(GameDatabase.patient_case(c[0]), 7); s.fracture.callus = 1.0; s.fracture.dorsal = 0.0; s.edema = 0.0; s.pain = 0.05; s.wrist_mobility = mob; s.finger_mobility = mob; s.joint_mobility = mob; s.log_event("verwijderd", "x")
			var a: PatientActor = PatientActor.new(); root.add_child(a); a.setup(s); a.set_process(false); var dt: float = 1.0 / 30.0; var tip: String = "wrist." if not s.profile.leg else "foot."; var end: String = "finger3-1." if not s.profile.leg else "toe2-1."
			for i: int in 60: a._process(dt)
			var home: Vector3 = a.pose.pos(end + s.profile.side); var fin: Array[bool] = [false]
			ok(a.moves.practice(func() -> void: fin[0] = true), "%s: oefenen start" % c[0]); var best: float = 0.0; var jump: float = 0.0; var last: Vector3 = home; var n: int = 0
			while not fin[0] and n < 3000:
				a._process(dt); n += 1; var now: Vector3 = a.pose.pos(end + s.profile.side); jump = maxf(jump, now.distance_to(last)); last = now
				if a.moves._now == c[1]: best = maxf(best, a.moves.reach)
			for i: int in 90: a._process(dt)
			got.append(best); ok(fin[0], "%s: oefening komt klaar na %.0f s" % [c[0], n * dt]); ok(jump < 0.05, "%s: geen schok (%.1f cm per beeld)" % [c[0], jump * 100.0]); ok(a.pose.pos(end + s.profile.side).distance_to(home) < 0.03, "%s: terug in rust (%.1f cm)" % [c[0], a.pose.pos(end + s.profile.side).distance_to(home) * 100.0])
			ok(a.moves.program().has(&"elleboog" if not s.profile.leg else &"knie") == (mob < 0.9), "%s: programma past bij het stijve gewricht" % c[0]); a.free()
		ok(got[1] > got[0] * 1.5, "%s: soepel gewricht beweegt verder (%.0f° tegen %.0f°)" % [c[0], rad_to_deg(got[1]), rad_to_deg(got[0])])
	var s2: PatientState = PatientState.create(GameDatabase.patient_case(&"ria_van_dijk"), 7); s2.fracture.callus = 0.1; var pn: float = s2.pain
	if s2.fracture.is_fracture(): ok(not PhysiologyEngine.practise(s2)["ok"] and s2.pain > pn, "te vroeg oefenen doet pijn")
	s2.fracture.callus = 1.0; s2.timeline.clear(); s2.wrist_mobility = 0.5; PhysiologyEngine.practise(s2); var m: float = s2.wrist_mobility; PhysiologyEngine.practise(s2); ok(m > 0.5 and is_equal_approx(m, s2.wrist_mobility), "effect telt een keer per bezoek")
	print("beweging: ", "GESLAAGD" if bad == 0 else "%d FOUTEN" % bad); quit(bad)
