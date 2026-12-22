extends SceneTree
## Lopen zonder schokken: krukken, handen en draagdoek moeten ieder beeld vloeiend meebewegen. Headless.
var bad: int = 0
func ok(c: bool, t: String) -> void:
	print(("  ok   " if c else "  FOUT ") + t); bad += 0 if c else 1
func _initialize() -> void:
	await process_frame
	var only: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	for k: Array in [[&"els_vermeer", &"krukken", 3], [&"daan_visser", &"krukken", 4, "geoefend"], [&"amir_rahimi", &"krukken", 5, "zool"], [&"daan_visser", &"krukken", 9, "zool"], [&"els_vermeer", &"krukken", 6, "geoefend"], [&"amir_rahimi", &"krukken", 7], [&"henk_mulder", &"mitella"], [&"henk_mulder", &"draagband"], [&"noor_bakker", &"mitella"]]:
		if only != "" and only != String(k[1]): continue
		var s: PatientState = PatientState.create(GameDatabase.patient_case(k[0]), k[2] if k.size() > 2 else 3); s.aid = k[1]; var a: PatientActor = PatientActor.new(); root.add_child(a); a.setup(s); a.stand(); a.set_process(false)
		if k.size() > 3:
			s.pain = 0.2; s.aid_hours = 200.0
			if k[3] == "zool": s.cast.state.sole = true
		if s.profile.leg: s.crutch_cm = 0.0; a.update_crutches(); a.crutches.set_process(false)
		var sl: SlingView = null
		if not s.profile.leg: sl = SlingView.create(k[1]); a.set_arm(PatientActor.ArmPose.SLING, true); sl.attach(a, k[1], true); sl.set_process(false)
		var dt: float = 1.0 / 60.0; var prev: Array[Vector3] = []; var vel: Array[Vector3] = []; var worst: float = 0.0; var hold: float = 0.0; var slip: float = 0.0; var when: int = 0; var rel0: Vector3
		var there: int = -1
		for f: int in 1500:
			if f == 60: a.walk([Vector3(0, 0, 1.0), Vector3(0.8, 0, 1.8)] as Array[Vector3])
			if f > 61 and not a.walking() and there < 0: there = f
			if there > 0 and f == there + 70: a.transition(a.sit)
			if there > 0 and f > there + 130: break
			if a.crutches != null: a.crutches._process(dt)
			a._process(dt)
			var now: Array[Vector3] = []; var wr: Vector3 = a.skeleton.global_transform * a.pose.pos("wrist." + s.profile.side)
			if sl != null:
				sl._process(dt); now.append(sl.global_transform * (sl.pts[SlingView.NU / 2 * SlingView.NV + SlingView.NV / 2] if not sl is FoamSlingView else (sl as FoamSlingView).path[(sl as FoamSlingView).path.size() - 4]))
				if f == 55: rel0 = a.global_basis.inverse() * (now[0] - wr)
				if f > 55 and (there < 0 or f < there + 65): slip = maxf(slip, (a.global_basis.inverse() * (now[0] - wr)).distance_to(rel0))
			else:
				for i: int in 2:
					now.append(a.crutches.top[i].global_position); now.append(a.crutches.low[i].global_position)
					if f > 100 and (there < 0 or f < there + 65): hold = maxf(hold, (a.skeleton.global_transform * ((a.pose.pos("wrist." + ("L" if i == 0 else "R")) + a.pose.pos("finger3-1." + ("L" if i == 0 else "R"))) * 0.5)).distance_to(a.crutches.global_transform * a.crutches.handle(i)))
			if prev.size() == now.size():
				var v: Array[Vector3] = []
				for i: int in now.size(): v.append((now[i] - prev[i]) / dt)
				if vel.size() == v.size() and f > 20:
					for i: int in v.size():
						var j: float = (v[i] - vel[i]).length() * dt
						if j > worst: worst = j; when = f
				vel = v
			prev = now
		ok(worst < 0.012, "%s met %s: grootste schok %.1f mm (beeld %d)" % [k[0], k[1], worst * 1000.0, when])
		if sl != null: ok(slip < 0.02, "%s: doek blijft bij de arm (%.1f mm)" % [k[1], slip * 1000.0])
		else:
			print("       manier: %s%s, stap %.2f m, tempo %.2f m/s, %.1f s onderweg" % [a.gait["soort"], " om en om" if a.gait["omenom"] else "", a.gait["stap"], a.gait["tempo"], (there - 60) / 60.0]); ok(there > 0, "komt aan"); ok(hold < 0.06, "%s: handen blijven aan de greep (%.0f mm)" % [k[0], hold * 1000.0])
		a.free()
	print("lopen: %s" % ("GESLAAGD" if bad == 0 else "MISLUKT")); quit(mini(bad, 1))
