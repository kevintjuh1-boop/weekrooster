extends SceneTree
## Lopen zonder schokken: krukken, handen en draagdoek moeten ieder beeld vloeiend meebewegen. Headless.
var bad: int = 0
var who: String = ""
func ok(c: bool, t: String) -> void:
	print(("  ok   " if c else "  FOUT ") + t); bad += 0 if c else 1
func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args(); var only: String = args[0] if not args.is_empty() else ""; who = args[1] if args.size() > 1 else ""   # hulpmiddel en eventueel een persoon, om delen naast elkaar te draaien
	for k: Array in [[&"els_vermeer", &"krukken", 3], [&"daan_visser", &"krukken", 4, "geoefend"], [&"amir_rahimi", &"krukken", 5, "zool"], [&"daan_visser", &"krukken", 9, "zool"], [&"els_vermeer", &"krukken", 6, "geoefend"], [&"amir_rahimi", &"krukken", 7], [&"henk_mulder", &"mitella"], [&"henk_mulder", &"draagband"], [&"noor_bakker", &"mitella"], [&"ria_van_dijk", &"sling"], [&"sanne_de_wit", &"schouderimmobilizer"], [&"ria_van_dijk", &"draagband"], [&"sem_jansen", &"draagband"]]:
		if only != "" and only != String(k[1]) or who != "" and who != String(k[0]): continue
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
	if only != "krukken": worn(only)
	print("lopen: %s" % ("GESLAAGD" if bad == 0 else "MISLUKT")); quit(mini(bad, 1))

## Zoals in het spel: gips om, hulpmiddel om, opstaan, weglopen, bochten en weer zitten. De doek moet de arm blijven dragen.
func worn(only: String) -> void:
	for k: Array in [[&"ria_van_dijk", &"mitella"], [&"sem_jansen", &"mitella"], [&"henk_mulder", &"sling"], [&"sanne_de_wit", &"schouderimmobilizer"], [&"ria_van_dijk", &"collar_cuff"], [&"sanne_de_wit", &"draagband"], [&"henk_mulder", &"draagband"]]:
		if only != "" and only != String(k[1]) or who != "" and who != String(k[0]): continue
		var s: PatientState = PatientState.create(GameDatabase.patient_case(k[0]), 3); s.fracture.reduce(0.9, 2.0); Trajectories.apply_cast(s, "A"); s.finish_cast(); s.aid = k[1]
		var a: PatientActor = PatientActor.new(); root.add_child(a); a.setup(s); a.set_process(false); var sl: SlingView = SlingView.create(k[1]); sl.attach(a, k[1], true); sl.set_process(false)
		var foam: bool = sl is FoamSlingView; var p: LimbProfile = s.profile; var dt: float = 1.0 / 60.0; var first: PackedVector3Array = PackedVector3Array(); var drift: float = 0.0; var sag: float = -1.0; var into: float = 0.0; var there: int = -1; var at: int = 0
		for f: int in 900:
			if f == 90: a.transition(a.stand)
			if f == 170: a.walk([Vector3(0, 0, 0.8), Vector3(0.9, 0, 1.2), Vector3(0.4, 0, 0.2)] as Array[Vector3])
			if f > 171 and not a.walking() and there < 0: there = f; a.transition(a.sit)
			if there > 0 and f > there + 110: break
			a._process(dt); sl._process(dt)
			if f < 80 or f % 3 != 0: continue
			var inv: Transform3D = a.limb_xf().affine_inverse() * sl.transform; var now: PackedVector3Array = PackedVector3Array()
			var src: PackedVector3Array = (sl as FoamSlingView).path if foam else sl.pts
			for i: int in range(0, src.size(), 3 if foam else 7): now.append(inv * src[i])
			if first.is_empty(): first = now
			var low: float = INF   # afstand van de doek tot de onderkant van de onderarm
			for i: int in now.size():
				var l: Vector3 = p.to_limb(now[i])
				if l.x > p.t_base + 0.01 and l.x < p.t_wrist: var g: float = l.z - a.cast_view.outer_radius(l.x, l.y); low = minf(low, g); into = maxf(into, -g)
				if l.x > p.t0 - 0.02 and l.x < p.t1 and l.z < 0.12: var d: float = now[i].distance_to(first[i]); at = f if d > drift else at; drift = maxf(drift, d)
			sag = maxf(sag, low)
		ok(drift < 0.018, "%s met %s: bij de arm hoogstens %.1f mm verschoven (beeld %d)" % [k[0], k[1], drift * 1000.0, at]); ok(sag < 0.03, "       draagt de arm (ruimte %.1f mm)" % (sag * 1000.0)); ok(into < 0.004, "       steekt niet door het gips (%.1f mm)" % (into * 1000.0)); a.free()
