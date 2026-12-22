extends SceneTree
## Meet of de blauwe sling door de arm of het gips heen steekt.  -- [casus...]
func _initialize() -> void: await process_frame; _run()
func _run() -> void:
	var ids: PackedStringArray = OS.get_cmdline_user_args(); var worst: int = 0
	if ids.is_empty(): ids = PackedStringArray(["ria_van_dijk", "henk_mulder", "sanne_de_wit", "noor_bakker", "sem_jansen"])
	for id: String in ids:
		if id == "waar": continue
		for cast: bool in [false, true]:
			var s: PatientState = PatientState.create(GameDatabase.patient_case(StringName(id)), 7)
			if cast: s.fracture.reduce(0.9, 2.0); Trajectories.apply_cast(s, "A"); s.finish_cast()
			var a: PatientActor = PatientActor.new(); root.add_child(a); a.setup(s); a.set_process(false); a.set_arm(PatientActor.ArmPose.SLING, true); a._process(0.016); var v: SlingView = SlingView.create(&"draagband"); v.attach(a, &"draagband", true)
			for i: int in 6: v._step(0.016)
			var h: BodyHull = BodyHull.build(a, false, s.profile.side); var sh0: Vector3 = a.pose.pos("upperarm01." + s.profile.side); var sd: Vector3 = a.pose.pos("lowerarm01." + s.profile.side) - sh0; var vs: PackedVector3Array = v.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var into: int = 0; var gips: int = 0; var deep: float = 0.0; var inv: Transform3D = a.limb_xf().affine_inverse()
			for q: Vector3 in vs:
				var d: Vector3 = Vector3(0.31, 0.02, 0.95).normalized(); var n: int = 0; var o: Vector3 = q   # oneven aantal wanden = binnenin
				while n < 12:
					var r: Dictionary = h.tri.intersect_ray(o, d)
					if r.is_empty(): break
					n += 1; o = (r["position"] as Vector3) + d * 0.0002
				var along: float = (q - sh0).dot(sd) / sd.length_squared()   # alleen de bovenarm: bij de schouder en pols is de vorm open
				if n % 2 == 1 and along > 0.35 and along < 1.0 and s.profile.to_limb(inv * q).x < s.profile.t_base:
					into += 1
					if "waar" in ids: var ua: Vector3 = a.pose.pos("upperarm01." + s.profile.side); var ud: Vector3 = a.pose.pos("lowerarm01." + s.profile.side) - ua; var ut: float = (q - ua).dot(ud) / ud.length_squared(); print("WAAR t=%.2f r=%.3f onderarm=%s" % [ut, (q - ua - ud * ut).length(), s.profile.to_limb(inv * q)])
				var l: Vector3 = s.profile.to_limb(inv * q)
				if l.x > s.profile.t_base and l.x < s.profile.t1:
					var x: float = a.cast_view.outer_radius(l.x, l.y) - l.z
					if x > 0.001: gips += 1; deep = maxf(deep, x)
			print("SLING %-13s gips=%s  punten %d  in de arm %d  in huid/gips onderarm %d  diepst %.1f mm" % [id, cast, vs.size(), into, gips, deep * 1000.0]); worst = maxi(worst, into + gips); a.free()
	for id: StringName in [&"daan_visser", &"els_vermeer", &"amir_rahimi"]:
		for m: int in 2:
			var s: PatientState = PatientState.create(GameDatabase.patient_case(id), 1001); var p: LimbProfile = s.profile
			if m == 0: s.cast.place_splint(&"walker", 0.0, 1.0, p.t0 + 0.035, p.t_mcp - 0.004, 2.0)
			else: s.cast.pull_stockinette(&"tricot", p.t0 + 0.01, p.t_mcp - 0.002, 2.0); Trajectories.wind(s.cast, &"kunststof", 10.0, p.t_mcp - 0.05, p.t0 + 0.09, 0.5, 0.33, 2.0); s.cast.state.sole = true
			s.cast.cure_step(60.0); s.finish_cast(); var a: PatientActor = PatientActor.new(); root.add_child(a); a.setup(s); var n: int = 0; var deep: float = 0.0
			for c: MeshInstance3D in a._walker.get_children():
				if not int((c.material_override as ShaderMaterial).get_shader_parameter("kind")) in [2, 5, 8]: continue
				for q: Vector3 in (c.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var l: Vector3 = p.to_limb(q)
					if l.x > p.t0 and l.x < p.t1: var x: float = a.cast_view.outer_radius(l.x, l.y) - l.z; n += 1 if x > 0.001 else 0; deep = maxf(deep, x)
			print("SLING %-13s %s: banden in het gips %d, diepst %.1f mm" % [id, ["walker", "gipsschoen"][m], n, deep * 1000.0]); worst = maxi(worst, n); a.free()
	print("SLING klaar, meeste punten erdoorheen: %d" % worst); quit(1 if worst > 0 else 0)
